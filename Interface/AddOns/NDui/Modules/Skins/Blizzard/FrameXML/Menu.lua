local _, ns = ...
local B, C, L, DB = unpack(ns)
local r, g, b = DB.r, DB.g, DB.b

local checkboxes = {}
local function skinMenuAttachments(compositor)
	local attachments = compositor.attachments
	if not attachments then return end

	for _, texture in next, attachments do
		if texture:IsObjectType("Texture") and texture:GetTexture() == 130940 and texture:GetRotation() == 0 then
			B.SetupArrow(texture, "right")
		end
	end
end

local function skinMenuSlider(compositor, _, template)
	if template ~= "MinimalSliderWithSteppersTemplate" then return end

	local attachments = compositor.attachments
	local slider = attachments[#attachments]
	-- The compositor resets the wrapper when pooling it, but keeps its children.
	if slider and not slider.Slider.styled then
		B.ReskinStepperSlider(slider, true)
		slider.Slider.styled = true
	end
end

local function skinMenuDivider(frame)
	-- Keep the original texture's height for layout. Both textures are pooled with the row.
	local divider = frame:GetRegions()
	if not divider or not divider:IsObjectType("Texture") then return end

	divider:SetTexture(nil)
	local line = frame:AttachTexture()
	line:SetPoint("LEFT", divider)
	line:SetPoint("RIGHT", divider)
	line:SetHeight(C.mult)
	line:SetColorTexture(1, 1, 1, .2)
end

local function hideCheckbox(compositor)
	local box = checkboxes[compositor.target]
	if box then box:Hide() end
end

-- MenuVariants passes the label first and the menu row second.
local function skinCheckbox(_, button)
	local texture = button.leftTexture1
	if not texture then return end

	local box = checkboxes[button]
	if not box then
		box = CreateFrame("Frame", nil, button, "BackdropTemplate")
		box:SetSize(12, 12)
		B.CreateBD(box, .25)

		local mark = box:CreateTexture(nil, "ARTWORK")
		mark:SetColorTexture(r, g, b, .6)
		mark:SetInside()
		box.mark = mark
		checkboxes[button] = box
	end

	box:SetFrameLevel(button:GetFrameLevel() + 2)
	box.mark:SetShown(button.leftTexture2 ~= nil)
	texture:SetTexture(nil)
	if button.leftTexture2 then button.leftTexture2:SetTexture(nil) end
	box:ClearAllPoints()
	box:SetPoint("CENTER", texture)
	box:Show()
end

local function hideInactiveCheckbox(button)
	local box = checkboxes[button]
	if box and box:IsShown() and not button.leftTexture1:IsShown() then
		box:Hide()
	end
end

tinsert(C.defaultThemes, function()
	if not C.db["Skins"]["BlizzardSkins"] then return end

	if not Menu then return end

	local menuManagerProxy = Menu.GetManager()

	local backdrops = {}

	local function skinMenu(menuFrame)
		B.StripTextures(menuFrame)

		if backdrops[menuFrame] then
			menuFrame.bg = backdrops[menuFrame]
		else
			menuFrame.bg = B.SetBD(menuFrame)
			backdrops[menuFrame] = menuFrame.bg
		end

		local framelevel = menuFrame:GetFrameLevel() - 1
		menuFrame.bg:SetFrameLevel(framelevel < 0 and 0 or framelevel)

		if not menuFrame.ScrollBar.styled then
			B.ReskinTrimScroll(menuFrame.ScrollBar)
			menuFrame.ScrollBar.styled = true
		end

		for i = 1, menuFrame:GetNumChildren() do
			local child = select(i, menuFrame:GetChildren())

			local minLevel = child.MinLevel
			if minLevel and not minLevel.styled then
				B.ReskinEditBox(minLevel)
				minLevel.styled = true
			end

			local maxLevel = child.MaxLevel
			if maxLevel and not maxLevel.styled then
				B.ReskinEditBox(maxLevel)
				maxLevel.styled = true
			end
		end
	end

	local function setupMenu(manager, _, menuDescription)
		local menuFrame = manager:GetOpenMenu()
		if menuFrame then
			skinMenu(menuFrame)
			menuDescription:AddMenuAcquiredCallback(skinMenu)
		end
	end

	hooksecurefunc(menuManagerProxy, "OpenMenu", setupMenu)
	hooksecurefunc(menuManagerProxy, "OpenContextMenu", setupMenu)
	hooksecurefunc(CompositorMixin, "AttachTexture", skinMenuAttachments)
	hooksecurefunc(CompositorMixin, "AttachTemplate", skinMenuSlider)
	hooksecurefunc(CompositorMixin, "Detach", hideCheckbox)
	hooksecurefunc(MenuVariants, "CreateDivider", skinMenuDivider)
	hooksecurefunc(MenuVariants, "CreateCheckbox", skinCheckbox)
	hooksecurefunc(MenuVariants, "CreateRadio", skinCheckbox)
	hooksecurefunc(MenuTemplates, "SetHierarchyEnabled", hideInactiveCheckbox)
end)
