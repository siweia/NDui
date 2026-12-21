local _, ns = ...
local B, C, L, DB = unpack(ns)
local A = B:GetModule("Auras")

local editor
local views = {}
local RefreshEditor
local WATCH_INPUT = "NDUI_AURAWATCH_INPUT"
local DELETE_GROUP = "NDUI_AURAWATCH_DELETE_GROUP"

StaticPopupDialogs[WATCH_INPUT] = {
	text = "%s",
	button1 = OKAY,
	button2 = CANCEL,
	hasEditBox = true,
	editBoxWidth = 270,
	whileDead = true,
	timeout = 0,
	hideOnEscape = true,
	OnShow = function(self, input)
		self.EditBox:SetMaxLetters(input.limit)
		self.EditBox:SetText(input.value or "")
		self.EditBox:HighlightText()
		self.EditBox:SetFocus()
	end,
	OnAccept = function(self, input)
		if editor:IsShown() then input.save(self.EditBox:GetText()) end
	end,
	enterClicksFirstButton = true,
}

StaticPopupDialogs[DELETE_GROUP] = {
	text = L["AuraWatch Confirm Delete Group"],
	button1 = DELETE,
	button2 = CANCEL,
	whileDead = true,
	timeout = 0,
	hideOnEscape = true,
	OnAccept = function(_, group)
		local groups = C.db.AuraWatchGroups
		if not editor:IsShown() or groups[group.key] ~= group then return end

		groups[group.key] = nil
		C.db.AuraWatchRules[group.key] = nil
		C.db.Mover["NDuiAuraWatch"..group.key] = nil
		RefreshEditor()
	end,
}

local function OpenInput(title, value, limit, save)
	StaticPopup_Show(WATCH_INPUT, title, nil, {value = value, limit = limit, save = save})
end

local function AddSpells(group)
	OpenInput(L["AuraWatch Add Spells"], "", 255, function(text)
		local _, _, added = A:ParseAuraWatchSpells(text)
		if not added or #added == 0 then
			UIErrorsFrame:AddMessage(L["AuraWatch Invalid IDs"])
			return
		end
		local _, _, merged = A:ParseAuraWatchSpells(group.spells..","..table.concat(added, ","), group.key)
		if not merged or #merged > A.watchLimit then
			UIErrorsFrame:AddMessage(L["AuraWatch Spell Limit"])
			return
		end
		group.spells = table.concat(merged, ",")
		RefreshEditor()
	end)
end

local function CreateValueButton(menu, label, getValue)
	local function GetText()
		return format("%s (%s)", label, tostring(getValue()))
	end

	local entry = menu:CreateButton(GetText())
	local fontString
	local function UpdateValue()
		local text = GetText()
		MenuUtil.SetElementText(entry, text)
		if fontString then fontString:SetTextToFit(text) end
	end
	entry:AddInitializer(function(frame)
		fontString = frame.fontString
		UpdateValue()
	end)
	entry:AddResetter(function() fontString = nil end)
	return entry, UpdateValue
end

local function SelectGroupField(menu, label, group, key, options)
	local submenu, update = CreateValueButton(menu, label, function()
		return options[group[key]]
	end)
	for value, text in ipairs(options) do
		submenu:CreateRadio(text, function(index) return group[key] == index end, function(index)
			group[key] = index
			update()
			RefreshEditor()
		end, value)
	end
end

local function AddSlider(menu, label, group, key, low, high)
	menu:CreateTitle(label)
	local row = menu:CreateFrame()
	row:AddInitializer(function(frame)
		local slider = frame:AttachTemplate("MinimalSliderWithSteppersTemplate")
		slider:SetPoint("LEFT")
		slider:SetSize(150, 25)
		slider:Init(group[key], low, high, high - low, {
			[MinimalSliderWithSteppersMixin.Label.Right] = function(value) return tostring(B:Round(value)) end,
		})
		slider:RegisterCallback("OnValueChanged", function(_, value)
			value = B:Round(value)
			if group[key] == value then return end
			group[key] = value
			RefreshEditor()
		end, frame)
		frame.watchSlider = slider
		return 185, 25
	end)
	row:AddResetter(function(frame)
		local slider = frame.watchSlider
		slider:UnregisterCallback("OnValueChanged", frame)
		slider:Release()
		frame.watchSlider = nil
	end)
end

local function AddHideSpellOption(menu, label, group, spellID, style)
	menu:CreateCheckbox(label, function() return style.hidden end, function()
		style.hidden = not style.hidden
		A:SaveAuraWatchRule(group.key, spellID, style)
		RefreshEditor()
	end)
end

local function GetWatchSpellName(group, spellID)
	if group.key == "PresetRaid" and spellID == A.raidBloodlust.spellID then
		return L["AuraWatch Bloodlust"]
	end
	return C_Spell.GetSpellName(spellID) or tostring(spellID)
end

local function OpenGroupMenu(button, group)
	MenuUtil.CreateContextMenu(button, function(_, menu)
		local isPreset = A:IsAuraWatchPreset(group.key)
		menu:CreateTitle(group.name)
		menu:CreateButton(L["AuraWatch Rename"], function()
			OpenInput(L["AuraWatch Rename"], group.name, 60, function(text)
				text = strtrim(text)
				if text ~= "" then
					group.name = text
					RefreshEditor()
				end
			end)
		end)
		if isPreset then
			local settings, key = C.db.AuraWatch, group.key
			menu:CreateCheckbox(L["AuraWatch Show Preset"], function() return settings[key] end, function()
				settings[key] = not settings[key]
			end)
			local _, overflow = A:GetAuraWatchSpellIDs(group, true)
			if #overflow > 0 then
				local submenu = menu:CreateButton(L["AuraWatch Hide Other Preset Spells"])
				for _, id in ipairs(overflow) do
					local name = GetWatchSpellName(group, id)
					AddHideSpellOption(submenu, name, group, id, A:GetAuraWatchRule(key, id))
				end
			end
		else
			if group.kind ~= 3 then
				SelectGroupField(menu, L["AuraWatch Unit"], group, "unit", {PLAYER, TARGET, L["AuraWatch Focus Unit"], PET})
			end
			SelectGroupField(menu, L["AuraWatch Aura Type"], group, "kind",
				{L["AuraWatch Buff"], L["AuraWatch Debuff"], L["AuraWatch Cooldown"]})
			if group.kind ~= 3 then
				local mine = L["AuraWatch Mine"]
				local source, update = CreateValueButton(menu, L["AuraWatch Source"], function()
					return group.mine and mine or ALL
				end)
				source:CreateRadio(ALL, function() return not group.mine end, function()
					group.mine = false
					update()
				end)
				source:CreateRadio(mine, function() return group.mine end, function()
					group.mine = true
					update()
				end)
			end
		end
		SelectGroupField(menu, L["GrowthDirection"], group, "direction",
			{L["LEFT"], L["RIGHT"], L["TOP"], L["BOTTOM"]})
		AddSlider(menu, L["Auras Size"], group, "size", 16, 60)
		AddSlider(menu, L["Spacing"], group, "spacing", 0, A.watchMaxSpacing)
		AddSlider(menu, L["CDFontSize"], group, "fontSize", 8, 40)
		menu:CreateDivider()
		menu:CreateButton(GREEN_FONT_COLOR:WrapTextInColorCode(L["AuraWatch New Group"]), function()
			A:NewAuraWatchGroup()
			RefreshEditor()
		end)
		if not isPreset then
			menu:CreateButton(RED_FONT_COLOR:WrapTextInColorCode(L["AuraWatch Remove Group"]), function()
				StaticPopup_Show(DELETE_GROUP, group.name, nil, group)
			end)
		end
	end)
end

local function ShowSpellTooltip(icon)
	GameTooltip:SetOwner(icon, "ANCHOR_RIGHT")
	GameTooltip:SetSpellByID(icon.spellID)
	if icon.group.key == "PresetRaid" and icon.spellID == A.raidBloodlust.spellID then
		GameTooltip:AddLine(L["AuraWatch Bloodlust"], 1, .8, 0)
	end
	GameTooltip:Show()
end

local function HideTooltip(icon)
	if GameTooltip:IsOwned(icon) then GameTooltip:Hide() end
end

local function OpenSpellMenu(button)
	local group, spellID = button.group, button.spellID
	local style = A:GetAuraWatchRule(group.key, spellID)
	MenuUtil.CreateContextMenu(button, function(_, menu)
		menu:CreateTitle(GetWatchSpellName(group, spellID))
		menu:CreateCheckbox(L["AuraWatch Highlight"], function() return style.glow end, function()
			style.glow = not style.glow
			A:SaveAuraWatchRule(group.key, spellID, style)
			RefreshEditor()
		end)
		menu:CreateButton(L["AuraWatch Label"], function()
			OpenInput(L["AuraWatch Label"], style.text, 60, function(text)
				style.text = text
				A:SaveAuraWatchRule(group.key, spellID, style)
				RefreshEditor()
			end)
		end)
		if button.isBuiltIn then
			AddHideSpellOption(menu, L["AuraWatch Hide Spell"], group, spellID, style)
			return
		end
		menu:CreateButton(RED_FONT_COLOR:WrapTextInColorCode(L["AuraWatch Remove Spell"]), function()
			local _, _, ids = A:ParseAuraWatchSpells(group.spells, group.key)
			for index, id in ipairs(ids) do
				if tonumber(id) == spellID then
					table.remove(ids, index)
					break
				end
			end
			group.spells = table.concat(ids, ",")
			local rules = C.db.AuraWatchRules[group.key]
			if rules and not A:IsAuraWatchPreset(group.key) then rules[spellID] = nil end
			RefreshEditor()
		end)
	end)
end

local function CreateView()
	local view = CreateFrame("Frame", nil, editor)
	view:SetMovable(true)
	view:SetClampedToScreen(true)
	view.icons = {}
	view.addButton = B.CreateButton(view, 32, 32, "")
	local horizontal = view.addButton:CreateTexture(nil, "ARTWORK")
	horizontal:SetColorTexture(DB.r, DB.g, DB.b, 1)
	horizontal:SetPoint("CENTER")
	view.addButton.horizontal = horizontal
	local vertical = view.addButton:CreateTexture(nil, "ARTWORK")
	vertical:SetColorTexture(DB.r, DB.g, DB.b, 1)
	vertical:SetPoint("CENTER")
	view.addButton.vertical = vertical
	view.addButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	view.addButton:RegisterForDrag("LeftButton")
	view.addButton:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			OpenGroupMenu(self, view.group)
		else
			AddSpells(view.group)
		end
	end)
	view.addButton:SetScript("OnDragStart", function() view:StartMoving() end)
	view.addButton:SetScript("OnDragStop", function()
		view:StopMovingOrSizing()
		local point, _, relative, x, y = view:GetPoint()
		local position = {point, "UIParent", relative, B:Round(x), B:Round(y)}
		C.db.Mover["NDuiAuraWatch"..view.group.key] = position
		view:ClearAllPoints()
		view:SetPoint(unpack(position))
	end)
	view.addButton:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(view.group.name, 1, .8, 0)
		GameTooltip:AddLine(L["AuraWatch Add Button Tip"], .6, .8, 1, true)
		GameTooltip:Show()
	end)
	view.addButton:SetScript("OnLeave", HideTooltip)
	view.addButton:SetScript("OnHide", HideTooltip)
	return view
end

RefreshEditor = function()
	local groups = A:GetAuraWatchGroups()
	for index, group in ipairs(groups) do
		local view = views[index] or CreateView()
		views[index] = view
		view.group = group
		local size = group.size
		local direction = A.watchDirections[group.direction]
		view:SetSize(A:GetAuraWatchMoverWidth(group), size)
		view:ClearAllPoints()
		local position = C.db.Mover["NDuiAuraWatch"..group.key] or A:GetAuraWatchPosition(group, index)
		view:SetPoint(unpack(position))

		local step = size + group.spacing
		local buttonOffset = size + A.watchDefaultSpacing
		view.addButton:SetSize(size, size)
		local length = B:Round(size * .55)
		local thickness = math.max(2, B:Round(size * .14))
		view.addButton.horizontal:SetSize(length, thickness)
		view.addButton.vertical:SetSize(thickness, length)
		view.addButton:ClearAllPoints()
		view.addButton:SetPoint(direction.anchor, view, direction.anchor, -direction.x * buttonOffset, -direction.y * buttonOffset)
		local ids, _, manual = A:GetAuraWatchSpellIDs(group, true)
		ids = ids or {}
		for i, id in ipairs(ids) do
			local icon = view.icons[i]
			if not icon then
				icon = B.CreateButton(view, size, size, "")
				B.CreateSD(icon)
				icon.Icon = icon:CreateTexture(nil, "ARTWORK")
				icon.Icon:SetInside(icon)
				icon.Icon:SetTexCoord(unpack(DB.TexCoord))
				icon.label = B.CreateFS(icon, 11, "", false, "TOP", 0, 4)
				icon.timer = B.CreateFS(icon, 16, "12", false, "CENTER", 0, 0)
				icon:SetScript("OnClick", OpenSpellMenu)
				icon:HookScript("OnEnter", ShowSpellTooltip)
				icon:HookScript("OnLeave", HideTooltip)
				icon:HookScript("OnHide", HideTooltip)
				view.icons[i] = icon
			end
			icon.group, icon.spellID = group, tonumber(id)
			icon.isBuiltIn = manual and not manual[icon.spellID]
			local style = A:GetAuraWatchRule(group.key, icon.spellID)
			local hidden = icon.isBuiltIn and style.hidden
			icon.Icon:SetTexture(C_Spell.GetSpellTexture(icon.spellID) or 134400)
			icon:SetAlpha(hidden and .45 or 1)
			icon:SetSize(size, size)
			icon:ClearAllPoints()
			icon:SetPoint(direction.anchor, view, direction.anchor, direction.x * (i - 1) * step, direction.y * (i - 1) * step)
			icon.label:SetWidth(size)
			icon.label:SetText(style.text)
			B.SetFontSize(icon.timer, group.fontSize)
			icon.timer:SetShown(i == 1)
			icon:Show()
			A:SetAuraWatchGlow(icon, style.glow and not hidden)
		end
		for i = #ids + 1, #view.icons do view.icons[i]:Hide() end
		view:Show()
	end
	for i = #groups + 1, #views do views[i]:Hide() end
end

function A:RefreshAuraWatchEditor()
	if editor and editor:IsShown() then RefreshEditor() end
end

local function CloseEditor()
	StaticPopup_Hide(WATCH_INPUT)
	StaticPopup_Hide(DELETE_GROUP)
	A.watchEditing = nil
	if A.watchDisplay then A.watchDisplay:SetAlpha(1) end
	A:RefreshAuraWatch()
end

function A:ToggleAuraWatchEditor()
	if InCombatLockdown() then
		UIErrorsFrame:AddMessage(ERR_NOT_IN_COMBAT)
		return
	end
	if editor and editor:IsShown() then
		editor:Hide()
		return
	end
	if not editor then
		editor = CreateFrame("Frame", "NDuiAuraWatchEditor", UIParent)
		editor:SetAllPoints()
		editor:SetFrameStrata("DIALOG")
		editor:SetScript("OnHide", CloseEditor)
		editor:RegisterEvent("PLAYER_REGEN_DISABLED")
		editor:SetScript("OnEvent", function(self) self:Hide() end)
		tinsert(UISpecialFrames, editor:GetName())
		local done = B.CreateButton(editor, 180, 28, L["AuraWatch Exit"])
		done:SetPoint("TOP", 0, -70)
		done:SetScript("OnClick", function() editor:Hide() end)
	end

	RefreshEditor()
	A.watchEditing = true
	if A.watchDisplay then A.watchDisplay:SetAlpha(0) end
	editor:Show()
end

SLASH_NDUI_AURAWATCH1 = "/ww"
SlashCmdList.NDUI_AURAWATCH = function() A:ToggleAuraWatchEditor() end
