local _, ns = ...
local B, C, L, DB = unpack(ns)

local function replaceHighlight(button)
	button.highlightTexture:SetColorTexture(1, 1, 1, .25)
end

local function handleSkillButton(button)
	if not button then return end
	button:SetCheckedTexture(0)
	button:SetPushedTexture(0)
	button.IconTexture:SetInside()
	button.bg = B.ReskinIcon(button.IconTexture)
	button.highlightTexture:SetInside(button.bg)
	hooksecurefunc(button, "UpdateButton", replaceHighlight)
end

C.themes["Blizzard_ProfessionsBook"] = function()
	if not C.db["Skins"]["BlizzardSkins"] then return end

	B.ReskinPortraitFrame(ProfessionsBookFrame)

	-- Professions

	local content = ProfessionsBookFrame.ProfessionsContentFrame
	local professions = {"PrimaryProfession1", "PrimaryProfession2", "SecondaryProfession1", "SecondaryProfession2", "SecondaryProfession3"}

	for i, button in pairs(professions) do
		local bu = content[button]
		bu.ProfessionName:SetTextColor(1, 1, 1)
		bu.missingHeader:SetTextColor(1, 1, 1)
		bu.missingText:SetTextColor(1, 1, 1)

		B.StripTextures(bu.StatusBar)
		bu.StatusBar:SetHeight(10)
		bu.StatusBar:SetStatusBarTexture(DB.bdTex)
		bu.StatusBar:GetStatusBarTexture():SetGradient("VERTICAL", CreateColor(0, .6, 0, 1), CreateColor(0, .8, 0, 1))
		bu.StatusBar.rankText:SetPoint("CENTER")
		B.CreateBDFrame(bu.StatusBar, .25)
		if i > 2 then
			bu.StatusBar:ClearAllPoints()
			bu.StatusBar:SetPoint("BOTTOMLEFT", 16, 3)
		end

		handleSkillButton(bu.SpellButton1)
		handleSkillButton(bu.SpellButton2)
	end

	for i = 1, 2 do
		local bu = content["PrimaryProfession"..i]
		bu.IconBorder:Hide()

		bu.ProfessionName:ClearAllPoints()
		bu.ProfessionName:SetPoint("TOPLEFT", 100, -4)
		bu.icon:SetAlpha(1)
		bu.icon:SetDesaturated(false)
		B.ReskinIcon(bu.icon)

		local bg = B.CreateBDFrame(bu, .25)
		bg:SetPoint("TOPLEFT")
		bg:SetPoint("BOTTOMRIGHT", 0, -5)
	end

	hooksecurefunc(ProfessionsBookFrame, "FormatProfession", function(_, frame, index)
		if index then
			local _, texture = GetProfessionInfo(index)

			if frame.icon and texture then
				frame.icon:SetTexture(texture)
			end
		end
	end)

	B.CreateBDFrame(content.SecondaryProfession1, .25)
	B.CreateBDFrame(content.SecondaryProfession2, .25)
	B.CreateBDFrame(content.SecondaryProfession3, .25)
end