local _, ns = ...
local B, C, L, DB = unpack(ns)
local cr, cg, cb = DB.r, DB.g, DB.b

-- Collapse buttons
local oldAtlas = {
	["Options_ListExpand_Right"] = 1,
	["Options_ListExpand_Right_Expanded"] = 2,
}
local function updateCollapse(texture, atlas)
	if oldAtlas[atlas] == 1 then
		texture:SetAtlas("Soulbinds_Collection_CategoryHeader_Expand")
	elseif oldAtlas[atlas] == 2 then
		texture:SetAtlas("Soulbinds_Collection_CategoryHeader_Collapse")
	end
end

local function updateButtons(frame)
	for button in frame.itemPool:EnumerateActive() do
		if not button.styled then
			B.ReskinIcon(button.Icon)
			button.Highlight:SetColorTexture(1, 1, 1, .25)
			button.styled = true
		end
	end

	local header = frame.Header
	if header and not header.styled then
		B.StripTextures(header)

		if header.Right then
			hooksecurefunc(header.Right, "SetAtlas", updateCollapse)
			hooksecurefunc(header.HighlightRight, "SetAtlas", updateCollapse)
			updateCollapse(header.Right, header.Right:GetAtlas())
			updateCollapse(header.HighlightRight, header.HighlightRight:GetAtlas())
			B.CreateBDFrame(header, .25):SetInside(nil, 2, 2)
		end
		header.styled = true
	end
end

C.themes["Blizzard_CooldownViewer"] = function()
	local frame = CooldownViewerSettings
	if frame then
		B.ReskinPortraitFrame(frame)
		B.ReskinEditBox(frame.SearchBox)
		B.ReskinTrimScroll(frame.CooldownScroll.ScrollBar)
		B.ReskinDropDown(frame.LayoutDropdown)
		B.Reskin(frame.UndoButton)

		-- Side tabs
		for _, tab in ipairs(frame.TabButtons) do
			B.ReskinSideTab(tab)
		end

		hooksecurefunc(frame, "RefreshLayout", function(self)
			for categoryDisplay in self.categoryPool:EnumerateActive() do
				if not categoryDisplay.styled then
					updateButtons(categoryDisplay)
					hooksecurefunc(categoryDisplay, "RefreshLayout", updateButtons)
					categoryDisplay.styled = true
				end
			end
		end)
	end

	if not C.db["Skins"]["CooldownMgr"] then return end

	local function reskinCooldownItem(self)
		for itemFrame in self.itemFramePool:EnumerateActive() do
			-- Keep the static NDui square border instead of Blizzard's rounded border.
			if not itemFrame.styled and itemFrame.DebuffBorder then
				itemFrame.DebuffBorder:SetAlpha(0)
			end

			if itemFrame.Bar then
				if not itemFrame.styled then
					local iconFrame = itemFrame.Icon
					if iconFrame then
						local icon, mask, overlay = iconFrame:GetRegions()
						mask:Hide()
						overlay:Hide()
						iconFrame.bg = B.ReskinIcon(icon, true)
						icon:SetInside(iconFrame, 5, 5)
					end

					local barFrame = itemFrame.Bar
					if barFrame then
						B.StripTextures(barFrame)
						barFrame.BarBG:SetAlpha(0)
						barFrame:SetStatusBarTexture(DB.normTex)
						B.SetBD(barFrame)
						barFrame:GetStatusBarTexture():ClearTextureSlice()
					end

					itemFrame.styled = true
				end
			elseif itemFrame.Icon then
				if not itemFrame.styled then
					local icon = itemFrame.Icon
					local mask = icon:GetMaskTexture(1)
					local outOfRange = itemFrame.OutOfRange
					mask:Hide()
					-- Only inspect the static decoration, not the spell icon or range texture.
					for _, region in ipairs({itemFrame:GetRegions()}) do
						if region ~= icon and region ~= mask and region ~= outOfRange and region:IsObjectType("Texture")
							and region:GetAtlas() == "UI-HUD-CoolDownManager-IconOverlay" then
							region:Hide()
						end
					end
					icon.bg = B.ReskinIcon(icon, true)
					icon:SetInside(itemFrame, 2, 2)

					local cooldown = itemFrame.Cooldown
					if cooldown then
						cooldown:SetInside(icon.bg)
						cooldown:SetDrawEdge(false)
						cooldown:SetDrawSwipe(true)
						cooldown:SetSwipeTexture(DB.flatTex)
					end

					if outOfRange then
						outOfRange:SetInside(icon.bg)
						outOfRange:SetColorTexture(.8, .1, .1, .25)
					end

					itemFrame.styled = true
				end
			end
		end
	end
	for _, viewer in ipairs({UtilityCooldownViewer, EssentialCooldownViewer, BuffIconCooldownViewer, BuffBarCooldownViewer}) do
		hooksecurefunc(viewer, "RefreshLayout", reskinCooldownItem)
		reskinCooldownItem(viewer)
	end
end
