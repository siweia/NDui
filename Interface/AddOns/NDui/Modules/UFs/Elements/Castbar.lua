local _, ns = ...
local B, C, L, DB = unpack(ns)
local UF = B:GetModule("UnitFrames")

-- Tick counts for the player channel spells previously supported by the castbar.
UF.DefaultChannelTicks = {
	[740] = 4,		-- 宁静
	[755] = 5,		-- 生命通道
	[5143] = 4, 	-- 奥术飞弹
	[12051] = 6, 	-- 唤醒
	[15407] = 6,	-- 精神鞭笞
	[47757] = 3,	-- 苦修
	[47758] = 3,	-- 苦修
	[48045] = 6,	-- 精神灼烧
	[64843] = 4,	-- 神圣赞美诗
	[120360] = 15,	-- 弹幕射击
	[198013] = 10,	-- 眼棱
	[198590] = 5,	-- 吸取灵魂
	[205021] = 5,	-- 冰霜射线
	[205065] = 6,	-- 虚空洪流
	[206931] = 3,	-- 饮血者
	[212084] = 10,	-- 邪能毁灭
	[234153] = 5,	-- 吸取生命
	[257044] = 7,	-- 急速射击
	[291944] = 6,	-- 再生，赞达拉巨魔
	[314791] = 4,	-- 变易幻能
	[324631] = 8,	-- 血肉铸造，盟约
	[356995] = 3,	-- 裂解，龙希尔
}

function UF:GetChannelTickCount(spellID)
	return C.db["ChannelTicks"][spellID] or self.DefaultChannelTicks[spellID]
end

function UF:Castbar_Start(unit, spellID, notInterruptible)
	UF.UpdateCastBarColor(self, unit, spellID, notInterruptible)
	if unit ~= "player" then return end
	local count = 0
	if not B:IsSecretValue(spellID) and spellID then
		count = UF:GetChannelTickCount(spellID) or 0
	end
	B:CreateAndUpdateBarTicks(self, self.castTicks, count)
end

function UF:ClearChannelTicks()
	B:CreateAndUpdateBarTicks(self, self.castTicks, 0)
end

function UF:Castbar_Global()
	UF.ResumeCastbarTime(self)
	UF.ClearChannelTicks(self)
end

local castTimeFormatter = C_StringUtil.CreateSecondsFormatter()
castTimeFormatter:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
-- Minutes interval keeps the "elapsed | total" pair compact and symmetric on long
-- casts: "5m | 10m" instead of the long/asymmetric "5m 35s | 10m". Sub-minute casts
-- still show seconds (e.g. "3.2s | 8.5s").
castTimeFormatter:SetMinInterval(Enum.SecondsFormatterInterval.Minutes)
castTimeFormatter:SetMillisecondsThreshold(60)

function UF.CreateCastbarTimeBinding()
	local binding = C_DurationUtil.CreateDurationTextBinding()
	binding:SetTextFormat("{} | {}", {
		{
			property = Enum.DurationTextBindingProperty.ElapsedDuration,
			formatter = castTimeFormatter,
		},
		{
			property = Enum.DurationTextBindingProperty.TotalDuration,
			formatter = castTimeFormatter,
		},
	})
	return binding
end

-- Freeze the cast time countdown: the DurationTextBinding keeps ticking on its own,
-- so while the castbar is held after an interrupted/failed cast we disable it and
-- blank the text, otherwise the "elapsed | total" timer would keep counting through
-- the whole timeToHold. Resumed by UF:ResumeCastbarTime on the next cast start.
function UF:StopCastbarTime()
	if self.Time and self.Time.binding then
		self.Time.binding:SetEnabled(false)
	end
	if self.Time then self.Time:SetText("") end
end

function UF:ResumeCastbarTime()
	if self.Time and self.Time.binding then
		self.Time.binding:SetEnabled(true)
	end
end

function UF:UpdateCastbarGlow(spellID)
	if self.barGlow then
		local isImportant = C.db["Nameplate"]["CastbarGlow"] and C_Spell.IsSpellImportant(spellID)
		self.barGlow:SetAlphaFromBoolean(isImportant, .7, 0)
	end
end

function UF:UpdateSpellTarget(unit)
	if not C.db["Nameplate"]["CastTarget"] then return end
	if self.spellTarget then
		local isTargetingYou = UnitIsSpellTarget(unit, "player")
		if self.isYou then
			self.isYou:SetAlphaFromBoolean(isTargetingYou, 1, 0)
		end
		self.spellTarget:SetAlphaFromBoolean(isTargetingYou, 0, 1)

		if UnitShouldDisplaySpellTargetName(unit) then
			self.spellTarget:SetText(UnitSpellTargetName(unit))
			local targetClass = UnitSpellTargetClass(unit)
			local classColor = type(targetClass) ~= "nil" and C_ClassColor.GetClassColor(targetClass)
			if classColor then
				self.spellTarget:SetTextColor(classColor:GetRGB())
			else
				self.spellTarget:SetTextColor(1, 1, 1)
			end
		else
			self.spellTarget:SetText("")
			self.spellTarget:SetTextColor(1, 1, 1)
		end
	end
end

function UF:UpdateCastBarColors()
	local castingColor = C.db["UFs"]["CastingColor"]
	local ownCastColor = C.db["UFs"]["OwnCastColor"]
	local notInterruptColor = C.db["UFs"]["NotInterruptColor"]

	UF.CastingColor = UF.CastingColor or CreateColor(0, 0, 0)
	UF.OwnCastColor = UF.OwnCastColor or CreateColor(0, 0, 0)
	UF.NotInterruptColor = UF.NotInterruptColor or CreateColor(0, 0, 0)

	UF.CastingColor:SetRGB(castingColor.r, castingColor.g, castingColor.b)
	UF.OwnCastColor:SetRGB(ownCastColor.r, ownCastColor.g, ownCastColor.b)
	UF.NotInterruptColor:SetRGB(notInterruptColor.r, notInterruptColor.g, notInterruptColor.b)
end

function UF:UpdateCastBarColor(unit, spellID, notInterruptible)
	-- A new cast is starting: re-enable the countdown binding that StopCastbarTime
	-- disabled while the previous cast's bar was held.
	UF.ResumeCastbarTime(self)
	if unit == "player" then
		self:SetStatusBarColor(UF.OwnCastColor:GetRGB())
	elseif not UnitIsUnit(unit, "player") then
		self:GetStatusBarTexture():SetVertexColorFromBoolean(notInterruptible, UF.NotInterruptColor, UF.CastingColor)
	else
		self:SetStatusBarColor(UF.CastingColor:GetRGB())
	end
	UF.UpdateSpellTarget(self, unit)
	UF.UpdateCastbarGlow(self, spellID)
end

function UF:Castbar_FailedColor(unit)
	UF.ClearChannelTicks(self)
	self:SetStatusBarColor(1, .1, 0)
	-- Cast ended (failed, interrupted or finished): stop the countdown so the held
	-- bar shows a frozen/blank timer instead of keeping on counting through timeToHold.
	UF.StopCastbarTime(self)
end

function UF:Castbar_UpdateInterrupted(unit, spellID, interruptedBy)
	UF.ClearChannelTicks(self)
	self:SetStatusBarColor(1, .1, 0)
	UF.StopCastbarTime(self)

	if not C.db["Nameplate"]["Interruptor"] or not self.spellTarget then return end

	local interrupterName, interrupterClass
	if type(interruptedBy) ~= "nil" then
		local _, class, _, _, _, name = GetPlayerInfoByGUID(interruptedBy)
		interrupterClass = class
		interrupterName = name
		if type(interrupterName) == "nil" then
			local token = UnitTokenFromGUID(interruptedBy)
			if type(token) ~= "nil" then
				interrupterName = UnitName(token)
			end
		end
	end

	if type(interrupterName) ~= "nil" then
		local interrupterColor = C_ClassColor.GetClassColor(type(interrupterClass) ~= "nil" and interrupterClass or "PRIEST")
		self.Text:SetText(INTERRUPTED.." > "..interrupterColor:WrapTextInColorCode(interrupterName))
		self.Time:SetText("")
	end
end

-- Empower Pips
UF.PipColors = {
	[1] = {.08, 1, 0, .5},
	[2] = {1, .1, .1, .5},
	[3] = {1, .5, 0, .5},
	[4] = {.1, .7, .7, .5},
	[5] = {0, 1, 1, .5},
	[6] = {0,.5, 1, .5},
}

function UF:CreatePip(stage)
	local _, height = self:GetSize()

	local pip = CreateFrame("Frame", nil, self, "CastingBarFrameStagePipTemplate")
	pip.BasePip:SetTexture(DB.bdTex)
	pip.BasePip:SetVertexColor(0, 0, 0)
	pip.BasePip:SetWidth(C.mult)
	pip.BasePip:SetHeight(height)
	pip.tex = pip:CreateTexture(nil, "ARTWORK", nil, 2)
	pip.tex:SetTexture(DB.normTex)
	pip.tex:SetVertexColor(unpack(UF.PipColors[stage]))

	return pip
end

function UF:PostUpdatePips(numStages)
	if not numStages then return end

	local pips = self.Pips
	local num = #numStages

	for stage = 1, num do
		local pip = pips[stage]
		if stage == num then
			local firstPip = pips[1]
			local anchor = pips[num]
			firstPip.tex:SetPoint("BOTTOMRIGHT", self)
			firstPip.tex:SetPoint("TOPLEFT", anchor.BasePip, "TOPRIGHT")
		end

		if stage ~= 1 then
			local anchor = pips[stage-1]
			pip.tex:SetPoint("BOTTOMRIGHT", pip.BasePip, "BOTTOMLEFT")
			pip.tex:SetPoint("TOPLEFT", anchor.BasePip, "TOPRIGHT")
		end
	end
end

