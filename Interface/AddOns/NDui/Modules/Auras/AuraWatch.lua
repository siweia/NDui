local _, ns = ...
local B, C, L, DB = unpack(ns)
local A = B:GetModule("Auras")
local G = B:GetModule("GUI")

local Cooldown = B:GetModule("Cooldown")
local DEFAULT_SPACING = 5
local MAX_SPELLS = 8
local COOLDOWN_TYPE = 3
local directions = {
	{anchor = "TOPRIGHT", x = -1, y = 0},
	{anchor = "TOPLEFT", x = 1, y = 0},
	{anchor = "BOTTOMLEFT", x = 0, y = 1},
	{anchor = "TOPLEFT", x = 0, y = -1},
}
A.watchDirections = directions
A.watchDefaultSpacing = DEFAULT_SPACING
A.watchMaxSpacing = 30
A.watchLimit = MAX_SPELLS
local COUNT_FORMATTER = C_StringUtil.CreateNumericRuleFormatter()
COUNT_FORMATTER:SetBreakpoints({
	{threshold = 0, format = ""},
	{threshold = 2, format = "%d", step = 1, rounding = Enum.NumericRuleFormatRounding.Down},
})
local filters = {"HELPFUL", "HARMFUL"}
local units = {"player", "target", "focus", "pet"}
local watchGroups = {
	{key = "Player", label = "Player Aura", frame = "oUF_Player", unit = "player", size = 22, filter = 1, reverse = true,
		position = {"TOPRIGHT", UIParent, "BOTTOM", -200, 237}},
	{key = "Target", label = "Target Aura", frame = "oUF_Target", unit = "target", size = 36, filter = 2, mine = true,
		position = {"TOPLEFT", UIParent, "BOTTOM", 200, 237}},
	{key = "Special", label = "Special Aura", unit = "player", size = 36, filter = 1, reverse = true,
		position = {"BOTTOMRIGHT", UIParent, "BOTTOM", -200, 369}},
	{key = "Focus", label = "Focus Aura", frame = "oUF_Focus", unit = "focus", size = 35, filter = 2,
		position = {"BOTTOMLEFT", UIParent, "LEFT", 5, -130}},
	{key = "Enchant", label = "Enchant Aura", unit = "player", size = 36, filter = 1, reverse = true,
		position = {"BOTTOMRIGHT", UIParent, "BOTTOM", -200, 429}},
}
local legacyGroups = {}
local presetGroups = {
	{key = "PresetTarget", label = "AuraWatch Target Debuffs", unit = 2, kind = 2, mine = true,
		direction = 2, frame = "oUF_Target", x = 200, y = 350, offset = 8},
	{key = "PresetPlayer", label = "AuraWatch Player Buffs", unit = 1, kind = 1, mine = false,
		direction = 1, frame = "oUF_Player", x = -200, y = 350, offset = 8},
	{key = "PresetTrinket", label = "AuraWatch Trinket Buffs", unit = 1, kind = 1, mine = false,
		direction = 1, frame = "oUF_Player", x = -200, y = 426, offset = 84},
	{key = "PresetRaid", label = "AuraWatch Raid Buffs", unit = 1, kind = 1, mine = false,
		direction = 1, frame = "oUF_Player", x = -200, y = 502, offset = 160},
}
local presetsByKey = {}
local activeWatches = {}
local targetContainers = {}
local watchCooldowns = {}
local presetSpells

local defaults = G.DefaultSettings.AuraWatch
for _, preset in ipairs(presetGroups) do
	presetsByKey[preset.key] = preset
	defaults[preset.key] = true
end
for _, group in ipairs(watchGroups) do
	local key = group.key
	legacyGroups[key] = group
	defaults[key.."Spells"] = ""
	defaults[key.."Size"] = group.size
	defaults[key.."Filter"] = group.filter
	defaults[key.."Mine"] = group.mine or false
	defaults[key.."Reverse"] = group.reverse or false
	defaults[key.."Glow"] = false
	for index, unit in ipairs(units) do
		if unit == group.unit then
			defaults[key.."Unit"] = index
			break
		end
	end
end

function A:ParseAuraWatchSpells(text, groupKey)
	if type(text) ~= "string" or #text > 999 then return end
	text = text:gsub("，", ",")

	local presetFilters = self.watchPresetFilters[groupKey]
	local spellIDs, ordered = {}, {}
	for value in text:gmatch("[^,%s]+") do
		if not value:match("^%d+$") then return end
		local spellID = tonumber(value)
		if spellID < 1 or spellID > 2147483647 then return end
		if presetFilters then
			for id, variants in pairs(presetFilters) do
				if variants[spellID] then
					spellID = id
					break
				end
			end
		end
		if not spellIDs[spellID] then
			spellIDs[spellID] = true
			ordered[#ordered + 1] = tostring(spellID)
		end
	end
	return spellIDs, table.concat(ordered, ","), ordered
end

function A:IsAuraWatchGroupKey(key)
	return legacyGroups[key] ~= nil or self:IsAuraWatchPreset(key) or type(key) == "string" and key:match("^Custom%d+$") ~= nil
end

function A:IsAuraWatchPreset(key)
	return presetsByKey[key] ~= nil
end

function A:GetAuraWatchSpellIDs(group, includeHidden)
	local manual, _, manualIDs = self:ParseAuraWatchSpells(group.spells, group.key)
	if not self:IsAuraWatchPreset(group.key) then return manualIDs end
	manual, manualIDs = manual or {}, manualIDs or {}

	local presetIDs = (presetSpells or self:GetAuraWatchPresetSpells())[group.key]
	local rules = C.db.AuraWatchRules[group.key]
	-- Reserve space for manual spells, including IDs also supplied by the preset.
	local presetLimit = MAX_SPELLS - #manualIDs
	local selected, count = {}, 0
	for _, id in ipairs(presetIDs) do
		if count >= presetLimit then break end
		local rule = rules and rules[id]
		if not manual[id] and not (rule and rule.hidden == true) then
			selected[id] = true
			count = count + 1
		end
	end

	local ids, overflow = {}, {}
	for _, id in ipairs(presetIDs) do
		if selected[id] then
			ids[#ids + 1] = id
		elseif includeHidden and not manual[id] then
			if count < presetLimit then
				ids[#ids + 1] = id
				count = count + 1
			else
				overflow[#overflow + 1] = id
			end
		end
	end
	for _, id in ipairs(manualIDs) do ids[#ids + 1] = tonumber(id) end
	return ids, overflow, manual
end

local function NewGroup(key, index)
	return {
		key = key, name = format(L["AuraWatch Group Name"], index), unit = 1,
		kind = 1, mine = false, direction = 2, size = 32, fontSize = 16, spacing = DEFAULT_SPACING, spells = "",
	}
end

function A:NewAuraWatchGroup()
	local groups = C.db.AuraWatchGroups
	local index = 1
	while groups["Custom"..index] do index = index + 1 end
	local group = NewGroup("Custom"..index, index)
	groups[group.key] = group
	return group
end

function A:GetAuraWatchGroups()
	local groups, settings = C.db.AuraWatchGroups, C.db.AuraWatch
	local raidRules = C.db.AuraWatchRules.PresetRaid
	if raidRules and raidRules[178207] then
		-- Keep the Bloodlust rule when both previously separate slots were customized.
		local bloodlustID = self.raidBloodlust.spellID
		raidRules[bloodlustID] = raidRules[bloodlustID] or raidRules[178207]
		raidRules[178207] = nil
	end
	if not settings.CustomGroups then
		for _, legacy in ipairs(watchGroups) do
			local key = legacy.key
			local _, _, ids = A:ParseAuraWatchSpells(settings[key.."Spells"])
			for start = 1, #(ids or {}), MAX_SPELLS do
				local group = start == 1 and NewGroup(key, 1) or A:NewAuraWatchGroup()
				local stop = math.min(start + MAX_SPELLS - 1, #ids)
				group.name = L[legacy.label]..(start == 1 and "" or " "..(math.floor(start / MAX_SPELLS) + 1))
				group.unit, group.kind, group.mine = settings[key.."Unit"], settings[key.."Filter"], settings[key.."Mine"]
				group.direction = settings[key.."Reverse"] and 1 or 2
				group.size, group.spells = settings[key.."Size"], table.concat(ids, ",", start, stop)
				groups[group.key] = group
				for i = start, stop do
					local id = tonumber(ids[i])
					local style = A:GetAuraWatchRule(key, id)
					if style.glow or style.text ~= "" then A:SaveAuraWatchRule(group.key, id, style) end
				end
			end
		end
		settings.CustomGroups = true
	end

	local ordered = {}
	for key, group in pairs(groups) do
		group.spacing = group.spacing or DEFAULT_SPACING
		if not presetsByKey[key] then ordered[#ordered + 1] = group end
	end
	table.sort(ordered, function(a, b)
		local left, right = tonumber(a.key:match("^Custom(%d+)$")), tonumber(b.key:match("^Custom(%d+)$"))
		if left and right then return left < right end
		return a.key < b.key
	end)
	for _, preset in ipairs(presetGroups) do
		local key = preset.key
		local group = groups[key]
		if not group then
			group = NewGroup(key, 1)
			group.name, group.direction = L[preset.label], preset.direction
			groups[key] = group
		end
		group.unit, group.kind, group.mine = preset.unit, preset.kind, preset.mine
		group.spells = group.spells or ""
		ordered[#ordered + 1] = group
	end
	return ordered
end

function A:GetAuraWatchPosition(group, index)
	local direction = directions[group.direction]
	local preset = presetsByKey[group.key]
	if preset then
		local frame = _G[preset.frame]
		if frame then
			local side = direction.x < 0 and "RIGHT" or "LEFT"
			return {direction.anchor, frame, "TOP"..side, 0, preset.offset + group.size}
		end
		return {direction.anchor, UIParent, "BOTTOM", preset.x, preset.y}
	end
	local legacy = legacyGroups[group.key]
	local unitFrame = legacy and legacy.frame and _G[legacy.frame]
	if unitFrame then
		local side = direction.x < 0 and "RIGHT" or "LEFT"
		return {direction.anchor, unitFrame, "BOTTOM"..side, 0, -8}
	end
	if legacy then return legacy.position end

	local player = _G.oUF_Player
	local x = math.floor((index - 1) / 6) * 150
	local y = -((index - 1) % 6) * 74
	if player then return {direction.anchor, player, "BOTTOMLEFT", x, y - 8} end
	return {direction.anchor, UIParent, "CENTER", x - 180, y}
end

function A:GetAuraWatchMoverWidth(group)
	return legacyGroups[group.key] and group.size * 3 or group.size
end

function A:GetAuraWatchRule(key, spellID)
	local rules = C.db.AuraWatchRules[key]
	local rule = rules and rules[spellID]
	return {
		glow = rule and rule.glow == true or not rule and C.db.AuraWatch[key.."Glow"] == true,
		text = rule and rule.text or "",
		hidden = rule and rule.hidden == true or false,
	}
end

function A:SaveAuraWatchRule(groupKey, spellID, rule)
	local rules = C.db.AuraWatchRules
	rules[groupKey] = rules[groupKey] or {}
	rules[groupKey][spellID] = rule
end

local function CreateGlowAnimation(button)
	local glow = button:CreateTexture(nil, "OVERLAY")
	if C_Texture.GetAtlasInfo("UI-HUD-RotationHelper-ProcAltGlow") then
		glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow")
	else
		glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
		glow:SetBlendMode("ADD")
		glow:SetVertexColor(1, .8, 0)
		glow:SetTexCoord(.15, .85, .15, .85)
	end
	glow:SetPoint("TOPLEFT", button, "TOPLEFT", -5, 5)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 5, -5)

	local group = glow:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	local pulse = group:CreateAnimation("Alpha")
	pulse:SetFromAlpha(.6)
	pulse:SetToAlpha(1)
	pulse:SetDuration(.6)
	pulse:SetSmoothing("IN_OUT")
	return glow, group
end

function A:SetAuraWatchGlow(button, enabled)
	local glow = button.watchGlow
	if not glow then
		if not enabled then return end
		local animation
		glow, animation = CreateGlowAnimation(button)
		glow.animation = animation
		button.watchGlow = glow
		button:HookScript("OnShow", function()
			if glow:IsShown() then animation:Play() end
		end)
		button:HookScript("OnHide", function() animation:Stop() end)
	end

	glow:SetShown(enabled)
	local animation = glow.animation
	if enabled and button:IsVisible() then
		if not animation:IsPlaying() then animation:Play() end
	else
		animation:Stop()
	end
end

local function CreateWatchButton(button, group, appearance, isAura)
	local size = group.size
	button:SetSize(size, size)
	button:EnableMouse(true)
	if isAura then
		button:SetTooltipAnchorPoint("ANCHOR_RIGHT", 0, 3)
		button:SetHideTooltipInCombat(false)
	end

	local bg = B.CreateBDFrame(button, .25)
	bg:ClearAllPoints()
	bg:SetAllPoints(button)
	bg:SetBackdropBorderColor(0, 0, 0)
	B.CreateSD(button)
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetInside(bg)
	icon:SetTexCoord(unpack(DB.TexCoord))
	button.Icon = icon

	local cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
	cooldown:SetInside(bg)
	cooldown:SetReverse(true)
	cooldown:SetDrawBling(false)
	Cooldown:IgnoreCooldown(cooldown)
	local timer = cooldown:GetCountdownFontString()
	if timer then B.SetFontSize(timer, group.fontSize) end

	local textFrame = CreateFrame("Frame", nil, button)
	textFrame:SetAllPoints()
	textFrame:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	local count = B.CreateFS(textFrame, size * .55, "", false, "BOTTOMRIGHT", 6, -3)
	if not isAura or appearance.text ~= "" then
		button.watchLabel = B.CreateFS(textFrame, 13, appearance.text, false, "TOP", 0, 5)
		button.watchLabel:SetWidth(size)
	end

	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints(icon)
	highlight:SetColorTexture(1, 1, 1, .25)
	if isAura then
		if appearance.glow then
			local _, animation = CreateGlowAnimation(button)
			button:AddAuraShownAnimation(animation)
		end
		button:SetIcon(icon)
		button:SetDurationCooldown(cooldown)
		button:SetApplicationCount(count, {formatter = COUNT_FORMATTER})
	elseif appearance.glow then
		A:SetAuraWatchGlow(button, true)
	end
	return cooldown
end

local function SetWatchAuraSpells(container, group, spellIDs)
	local spellList = table.concat(spellIDs, ",")
	if container.watchSpellList == spellList then return end
	container.watchSpellList = spellList

	local size, spacing = group.size, group.spacing
	local previous = container.watchAuraOrder
	local order = {}
	local filter = filters[group.kind]
	if group.mine then filter = filter.."|PLAYER" end
	local presetFilters = A.watchPresetFilters[group.key]
	for i, id in ipairs(spellIDs) do
		local spellID = tonumber(id)
		local key = "Spell"..id
		local layout = {layoutIndex = i, elementWidth = size, elementHeight = size, groupSpacing = spacing}
		order[key] = i
		if container.watchAuraGroups[key] then
			if previous[key] ~= i then container:SetAuraGroupLayout(key, layout) end
			if not previous[key] then container:SetAuraGroupMaxFrameCount(key, 1) end
		else
			local appearance = A:GetAuraWatchRule(group.key, spellID)
			local spellFilter = presetFilters and presetFilters[spellID] or {[spellID] = true}
			container:AddAuraGroup(key, filter, {
				maxFrameCount = 1,
				initializeFrame = function(button) CreateWatchButton(button, group, appearance, true) end,
				candidateFilters = {includeSpellIDs = spellFilter},
				layout = layout,
			})
			container.watchAuraGroups[key] = appearance
		end
	end
	for key in pairs(previous) do
		if not order[key] then container:SetAuraGroupMaxFrameCount(key, 0) end
	end
	container.watchAuraOrder = order
	if #spellIDs > 0 then
		container:SetFlowLayoutMaximumLineSize(#spellIDs * (size + spacing) - spacing)
		container:SetEnabled(true)
		container:UpdateAllAuras()
	else
		container:SetEnabled(false)
	end
end

local function UpdateWatchCooldownGroup(watch, group, spellIDs)
	local direction = directions[group.direction]
	local size = group.size
	local buttons = watch.cooldownButtons
	for i, id in ipairs(spellIDs) do
		local spellID = tonumber(id)
		local appearance = A:GetAuraWatchRule(group.key, spellID)
		local button = buttons[i]
		if not button then
			button = CreateFrame("Frame", nil, watch.holder)
			button.cooldown = CreateWatchButton(button, group, appearance)
			button:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetSpellByID(self.spellID)
				GameTooltip:Show()
			end)
			button:SetScript("OnLeave", B.HideTooltip)
			button:SetScript("OnHide", function(self)
				if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
			end)
			buttons[i] = button
		end
		if button.spellID ~= spellID then button.cooldown:Clear() end
		button.spellID = spellID
		button.Icon:SetTexture(C_Spell.GetSpellTexture(spellID) or 134400)
		button:SetSize(size, size)
		button.watchLabel:SetText(appearance.text)
		button.watchLabel:SetWidth(size)
		local timer = button.cooldown:GetCountdownFontString()
		if timer then B.SetFontSize(timer, group.fontSize) end
		local offset = (i - 1) * (size + group.spacing)
		button:ClearAllPoints()
		button:SetPoint(direction.anchor, watch.holder, direction.anchor, direction.x * offset, direction.y * offset)
		button:Show()
		A:SetAuraWatchGlow(button, appearance.glow)
		watchCooldowns[#watchCooldowns + 1] = button
	end
	for i = #spellIDs + 1, #buttons do buttons[i]:Hide() end
end

local function CreateWatchAuraContainer(holder, group)
	local direction = directions[group.direction]
	local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	container:SetEnabled(false)
	container.watchAuraGroups = {}
	container.watchAuraOrder = {}
	container:SetPoint(direction.anchor, holder, direction.anchor)
	local vertical = direction.y ~= 0
	container:SetFlowLayoutAxis(vertical and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal)
	container:SetFlowLayoutAnchorPoint(direction.anchor)
	container:SetFlowLayoutGrowthDirection(
		direction.x < 0 and AnchorUtil.FlowDirection.Left or AnchorUtil.FlowDirection.Right,
		direction.y > 0 and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down
	)
	container:SetFlowLayoutPadding(0, 0, 0, 0)
	container:SetUnit(units[group.unit])
	return container
end

local function CanReuseAuraContainer(watch, group, spellIDs)
	local old = watch.auraGroup
	if not old or old.unit ~= group.unit or old.kind ~= group.kind or old.mine ~= group.mine
		or old.direction ~= group.direction or old.size ~= group.size or old.fontSize ~= group.fontSize
		or old.spacing ~= group.spacing then
		return false
	end
	for _, id in ipairs(spellIDs) do
		local saved = watch.container.watchAuraGroups["Spell"..id]
		if saved then
			local appearance = A:GetAuraWatchRule(group.key, tonumber(id))
			if saved.glow ~= appearance.glow or saved.text ~= appearance.text then return false end
		end
	end
	return true
end

local function DisableWatchAuraContainer(container)
	if not container then return end
	container:SetEnabled(false)
	container:Hide()
	container.watchSpellList = nil
end

local function UpdateWatchGroup(group, index, spellIDs)
	local key = group.key
	local name = "NDuiAuraWatch"..key
	local position = A:GetAuraWatchPosition(group, index)
	local width, height = A:GetAuraWatchMoverWidth(group), group.size
	local watch = activeWatches[key]
	if not watch then
		local holder = CreateFrame("Frame", name, A.watchDisplay)
		holder:SetSize(height, height)
		local mover = B.Mover(holder, group.name, name, position, width, height)
		holder:ClearAllPoints()
		holder:SetAllPoints(mover)
		watch = {holder = holder, mover = mover, cooldownButtons = {}}
		activeWatches[key] = watch
	end

	local mover = watch.mover
	mover.isDisable = false
	mover.__anchor = position
	mover.text:SetText(group.name)
	mover:SetSize(width, height)
	mover:ClearAllPoints()
	mover:SetPoint(unpack(C.db.Mover[name] or position))
	watch.holder:Show()
	if group.kind == COOLDOWN_TYPE then
		DisableWatchAuraContainer(watch.container)
		UpdateWatchCooldownGroup(watch, group, spellIDs)
	else
		for _, button in ipairs(watch.cooldownButtons) do button:Hide() end
		if not CanReuseAuraContainer(watch, group, spellIDs) then
			DisableWatchAuraContainer(watch.container)
			-- Aura buttons initialize their layout and appearance when the container creates them.
			watch.auraGroup = CopyTable(group)
			watch.container = CreateWatchAuraContainer(watch.holder, watch.auraGroup)
		end
		watch.container:Show()
		SetWatchAuraSpells(watch.container, watch.auraGroup, spellIDs)
		if units[group.unit] == "target" and #spellIDs > 0 then
			targetContainers[#targetContainers + 1] = watch.container
		end
	end
end

-- The target can change or disappear without firing UNIT_AURA.
local function UpdateTargetAuras()
	for _, container in ipairs(targetContainers) do
		container:UpdateAllAuras()
	end
end

local function UpdateCooldowns()
	for _, button in ipairs(watchCooldowns) do
		local spellID = C_Spell.GetOverrideSpell and C_Spell.GetOverrideSpell(button.spellID) or button.spellID
		local duration = C_Spell.GetSpellChargeDuration and C_Spell.GetSpellChargeDuration(spellID)
		if not duration then duration = C_Spell.GetSpellCooldownDuration(spellID, true) end
		if duration then
			button.cooldown:SetCooldownFromDurationObject(duration, true)
		else
			button.cooldown:Clear()
		end
	end
end

local function RefreshWatchDisplay(event, slot)
	if event == "PLAYER_EQUIPMENT_CHANGED" and slot ~= INVSLOT_TRINKET1 and slot ~= INVSLOT_TRINKET2 then return end
	if InCombatLockdown() then
		B:RegisterEvent("PLAYER_REGEN_ENABLED", RefreshWatchDisplay)
		return
	end
	B:UnregisterEvent("PLAYER_REGEN_ENABLED", RefreshWatchDisplay)
	presetSpells = A:GetAuraWatchPresetSpells()
	if A.watchEditing then
		A:RefreshAuraWatchEditor()
		return
	end
	local settings = C.db.AuraWatch
	local active = {}
	wipe(targetContainers)
	wipe(watchCooldowns)
	if settings.Enable then
		for i, group in ipairs(A:GetAuraWatchGroups()) do
			local ids = A:GetAuraWatchSpellIDs(group) or {}
			local enabled = settings[group.key]
			if not A:IsAuraWatchPreset(group.key) then enabled = #ids > 0 end
			if enabled then
				active[group.key] = true
				UpdateWatchGroup(group, i, ids)
			end
		end
	end
	for key, watch in pairs(activeWatches) do
		if not active[key] and not watch.mover.isDisable then
			watch.mover.isDisable = true
			watch.mover:Hide()
			watch.holder:Hide()
			DisableWatchAuraContainer(watch.container)
		end
	end
	if #targetContainers > 0 then
		B:RegisterEvent("PLAYER_TARGET_CHANGED", UpdateTargetAuras)
	else
		B:UnregisterEvent("PLAYER_TARGET_CHANGED", UpdateTargetAuras)
	end
	if #watchCooldowns > 0 then
		UpdateCooldowns()
		B:RegisterEvent("SPELL_UPDATE_COOLDOWN", UpdateCooldowns)
		B:RegisterEvent("SPELL_UPDATE_CHARGES", UpdateCooldowns)
		B:RegisterEvent("SPELLS_CHANGED", UpdateCooldowns)
	else
		B:UnregisterEvent("SPELL_UPDATE_COOLDOWN", UpdateCooldowns)
		B:UnregisterEvent("SPELL_UPDATE_CHARGES", UpdateCooldowns)
		B:UnregisterEvent("SPELLS_CHANGED", UpdateCooldowns)
	end
end

function A:RefreshAuraWatch()
	if self.watchDisplay then RefreshWatchDisplay() end
end

function A.BuildAuraWatch(event)
	B:UnregisterEvent(event, A.BuildAuraWatch)
	local settings = C.db.AuraWatch
	if not settings.PresetsInitialized then
		settings.Enable, settings.PresetsInitialized = true, true
	end
	A:GetAuraWatchGroups()
	A.watchDisplay = CreateFrame("Frame", nil, UIParent)
	A.watchDisplay:SetAllPoints()
	RegisterStateDriver(A.watchDisplay, "visibility", "[petbattle] hide; show")
	B:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED", RefreshWatchDisplay)
	B:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", RefreshWatchDisplay)
	RefreshWatchDisplay()
end
