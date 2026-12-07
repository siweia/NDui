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

local defaults = G.DefaultSettings.AuraWatch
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

function A:ParseAuraWatchSpells(text)
	if type(text) ~= "string" or #text > 999 then return end
	text = text:gsub("，", ",")

	local spellIDs, ordered = {}, {}
	for value in text:gmatch("[^,%s]+") do
		if not value:match("^%d+$") then return end
		local spellID = tonumber(value)
		if spellID < 1 or spellID > 2147483647 then return end
		if not spellIDs[spellID] then
			spellIDs[spellID] = true
			ordered[#ordered + 1] = tostring(spellID)
		end
	end
	return spellIDs, table.concat(ordered, ","), ordered
end

function A:IsAuraWatchGroupKey(key)
	return legacyGroups[key] ~= nil or type(key) == "string" and key:match("^Custom%d+$") ~= nil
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
	for _, group in pairs(groups) do
		group.spacing = group.spacing or DEFAULT_SPACING
		ordered[#ordered + 1] = group
	end
	table.sort(ordered, function(a, b)
		local left, right = tonumber(a.key:match("^Custom(%d+)$")), tonumber(b.key:match("^Custom(%d+)$"))
		if left and right then return left < right end
		return a.key < b.key
	end)
	return ordered
end

function A:GetAuraWatchPosition(group, index)
	local direction = directions[group.direction]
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
	}
end

function A:SaveAuraWatchRule(groupKey, spellID, rule)
	local rules = C.db.AuraWatchRules
	rules[groupKey] = rules[groupKey] or {}
	rules[groupKey][spellID] = rule
end

local function CreateGlowAnimation(button)
	local glow = button:CreateTexture(nil, "OVERLAY")
	glow:SetAtlas("UI-HUD-RotationHelper-ProcAltGlow")
	glow:SetPoint("TOPLEFT", button, "TOPLEFT", -4, 4)
	glow:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 4, -4)

	local group = glow:CreateAnimationGroup()
	group:SetLooping("BOUNCE")
	local pulse = group:CreateAnimation("Alpha")
	pulse:SetFromAlpha(.45)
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
	if appearance.text ~= "" then
		local label = B.CreateFS(textFrame, 13, appearance.text, false, "TOP", 0, 5)
		label:SetWidth(size)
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

local function CreateWatchGroup(group, index, spellIDs)
	local name = "NDuiAuraWatch"..group.key
	local direction = directions[group.direction]
	local size = group.size
	local spacing = group.spacing
	local holder = CreateFrame("Frame", name, A.watchDisplay)
	holder:SetSize(size, size)
	local position = A:GetAuraWatchPosition(group, index)
	local mover = B.Mover(holder, group.name, name, position, A:GetAuraWatchMoverWidth(group), size)
	holder:ClearAllPoints()
	holder:SetAllPoints(mover)

	if group.kind == COOLDOWN_TYPE then
		for i, id in ipairs(spellIDs) do
			local spellID = tonumber(id)
			local button = CreateFrame("Frame", nil, holder)
			local offset = (i - 1) * (size + spacing)
			button:SetPoint(direction.anchor, holder, direction.anchor, direction.x * offset, direction.y * offset)
			local cooldown = CreateWatchButton(button, group, A:GetAuraWatchRule(group.key, spellID))
			button.Icon:SetTexture(C_Spell.GetSpellTexture(spellID) or 134400)
			button:SetScript("OnEnter", function(self)
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:SetSpellByID(spellID)
				GameTooltip:Show()
			end)
			button:SetScript("OnLeave", B.HideTooltip)
			A.watchCooldowns[#A.watchCooldowns + 1] = {frame = cooldown, spellID = spellID}
		end
		return
	end

	local container = CreateFrame("AuraContainer", nil, holder, "CustomAuraContainerTemplate")
	container:SetEnabled(false)
	container:SetPoint(direction.anchor, holder, direction.anchor)
	local vertical = direction.y ~= 0
	container:SetFlowLayoutAxis(vertical and AnchorUtil.FlowLayoutAxis.Vertical or AnchorUtil.FlowLayoutAxis.Horizontal)
	container:SetFlowLayoutAnchorPoint(direction.anchor)
	container:SetFlowLayoutGrowthDirection(
		direction.x < 0 and AnchorUtil.FlowDirection.Left or AnchorUtil.FlowDirection.Right,
		direction.y > 0 and AnchorUtil.FlowDirection.Up or AnchorUtil.FlowDirection.Down
	)
	container:SetFlowLayoutPadding(0, 0, 0, 0)
	container:SetFlowLayoutMaximumLineSize(#spellIDs * (size + spacing) - spacing)

	local filter = filters[group.kind]
	if group.mine then filter = filter.."|PLAYER" end
	for i, id in ipairs(spellIDs) do
		local spellID = tonumber(id)
		local appearance = A:GetAuraWatchRule(group.key, spellID)
		container:AddAuraGroup("Spell"..id, filter, {
			maxFrameCount = 1,
			initializeFrame = function(button) CreateWatchButton(button, group, appearance, true) end,
			candidateFilters = {includeSpellIDs = {[spellID] = true}},
			layout = {layoutIndex = i, elementWidth = size, elementHeight = size, groupSpacing = spacing},
		})
	end
	container:SetUnit(units[group.unit])
	container:SetEnabled(true)
end

local function UpdateCooldowns()
	for _, watch in ipairs(A.watchCooldowns) do
		local spellID = C_Spell.GetOverrideSpell(watch.spellID) or watch.spellID
		local duration = C_Spell.GetSpellChargeDuration(spellID) or C_Spell.GetSpellCooldownDuration(spellID, true)
		if duration then
			watch.frame:SetCooldownFromDurationObject(duration, true)
		else
			watch.frame:Clear()
		end
	end
end

function A.BuildAuraWatch(event)
	B:UnregisterEvent(event, A.BuildAuraWatch)
	local groups = A:GetAuraWatchGroups()
	if not C.db.AuraWatch.Enable then return end

	A.watchDisplay = CreateFrame("Frame", nil, UIParent)
	A.watchDisplay:SetAllPoints()
	RegisterStateDriver(A.watchDisplay, "visibility", "[petbattle] hide; show")
	A.watchCooldowns = {}
	for i, group in ipairs(groups) do
		local _, _, ids = A:ParseAuraWatchSpells(group.spells)
		if ids and #ids > 0 then CreateWatchGroup(group, i, ids) end
	end
	if #A.watchCooldowns > 0 then
		UpdateCooldowns()
		B:RegisterEvent("SPELL_UPDATE_COOLDOWN", UpdateCooldowns)
		B:RegisterEvent("SPELL_UPDATE_CHARGES", UpdateCooldowns)
		B:RegisterEvent("SPELLS_CHANGED", UpdateCooldowns)
	end
end
