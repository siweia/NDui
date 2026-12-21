local _, ns = ...
local B, C, L, DB = unpack(ns)
local UF = B:GetModule("UnitFrames")


-- Channel tick counts from the classic castbar, indexed by spell rank ID.
UF.DefaultChannelTicks = {
	--First Aid
	[23567] = 8, --Warsong Gulch Runecloth Bandage
	[23696] = 8, --Alterac Heavy Runecloth Bandage
	[24414] = 8, --Arathi Basin Runecloth Bandage
	[18610] = 8, --Heavy Runecloth Bandage
	[18608] = 8, --Runecloth Bandage
	[10839] = 8, --Heavy Mageweave Bandage
	[10838] = 8, --Mageweave Bandage
	[7927] = 8, --Heavy Silk Bandage
	[7926] = 8, --Silk Bandage
	[3268] = 7, --Heavy Wool Bandage
	[3267] = 7, --Wool Bandage
	[1159] = 6, --Heavy Linen Bandage
	[746] = 6, --Linen Bandage
	-- Warlock
	[1120] = 5, -- Drain Soul(Rank 1)
	[8288] = 5, -- Drain Soul(Rank 2)
	[8289] = 5, -- Drain Soul(Rank 3)
	[11675] = 5, -- Drain Soul(Rank 4)
	[27217] = 5, -- Drain Soul(Rank 5)
	[755] = 10, -- Health Funnel(Rank 1)
	[3698] = 10, -- Health Funnel(Rank 2)
	[3699] = 10, -- Health Funnel(Rank 3)
	[3700] = 10, -- Health Funnel(Rank 4)
	[11693] = 10, -- Health Funnel(Rank 5)
	[11694] = 10, -- Health Funnel(Rank 6)
	[11695] = 10, -- Health Funnel(Rank 7)
	[27259] = 10, -- Health Funnel(Rank 8)
	[689] = 5, -- Drain Life(Rank 1)
	[699] = 5, -- Drain Life(Rank 2)
	[709] = 5, -- Drain Life(Rank 3)
	[7651] = 5, -- Drain Life(Rank 4)
	[11699] = 5, -- Drain Life(Rank 5)
	[11700] = 5, -- Drain Life(Rank 6)
	[27219] = 5, -- Drain Life(Rank 7)
	[27220] = 5, -- Drain Life(Rank 8)
	[5740] =  4, --Rain of Fire(Rank 1)
	[6219] =  4, --Rain of Fire(Rank 2)
	[11677] =  4, --Rain of Fire(Rank 3)
	[11678] =  4, --Rain of Fire(Rank 4)
	[27212] =  4, --Rain of Fire(Rank 5)
	[1949] = 15, --Hellfire(Rank 1)
	[11683] = 15, --Hellfire(Rank 2)
	[11684] = 15, --Hellfire(Rank 3)
	[27213] = 15, --Hellfire(Rank 4)
	[5138] = 5, --Drain Mana(Rank 1)
	[6226] = 5, --Drain Mana(Rank 2)
	[11703] = 5, --Drain Mana(Rank 3)
	[11704] = 5, --Drain Mana(Rank 4)
	[27221] = 5, --Drain Mana(Rank 5)
	[30908] = 5, --Drain Mana(Rank 6)
	-- Priest
	[15407] = 3, -- Mind Flay(Rank 1)
	[17311] = 3, -- Mind Flay(Rank 2)
	[17312] = 3, -- Mind Flay(Rank 3)
	[17313] = 3, -- Mind Flay(Rank 4)
	[17314] = 3, -- Mind Flay(Rank 5)
	[18807] = 3, -- Mind Flay(Rank 6)
	[25387] = 3, -- Mind Flay(Rank 7)
	-- Mage
	[10] = 8, --Blizzard(Rank 1)
	[6141] = 8, --Blizzard(Rank 2)
	[8427] = 8, --Blizzard(Rank 3)
	[10185] = 8, --Blizzard(Rank 4)
	[10186] = 8, --Blizzard(Rank 5)
	[10187] = 8, --Blizzard(Rank 6)
	[27085] = 8, --Blizzard(Rank 7)
	[5143] = 3, -- Arcane Missiles(Rank 1)
	[5144] = 4, -- Arcane Missiles(Rank 2)
	[5145] = 5, -- Arcane Missiles(Rank 3)
	[8416] = 5, -- Arcane Missiles(Rank 4)
	[8417] = 5, -- Arcane Missiles(Rank 5)
	[10211] = 5, -- Arcane Missiles(Rank 6)
	[10212] = 5, -- Arcane Missiles(Rank 7)
	[25345] = 5, -- Arcane Missiles(Rank 8)
	[27075] = 5, -- Arcane Missiles(Rank 9)
	[38699] = 5, -- Arcane Missiles(Rank 10)
	[12051] = 4, -- Evocation
	--Druid
	[740] = 5, -- Tranquility(Rank 1)
	[8918] = 5, --Tranquility(Rank 2)
	[9862] = 5, --Tranquility(Rank 3)
	[9863] = 5, --Tranquility(Rank 4)
	[26983] = 5, --Tranquility(Rank 5)
	[16914] = 10, --Hurricane(Rank 1)
	[17401] = 10, --Hurricane(Rank 2)
	[17402] = 10, --Hurricane(Rank 3)
	[27012] = 10, --Hurricane(Rank 4)
	--Hunter
	[1510] = 6, --Volley(Rank 1)
	[14294] = 6, --Volley(Rank 2)
	[14295] = 6, --Volley(Rank 3)
	[27022] = 6, --Volley(Rank 4)
}

function UF:GetChannelTickCount(spellID)
	return C.db["ChannelTicks"][spellID] or self.DefaultChannelTicks[spellID]
end

function UF:Castbar_Start(unit, spellID, notInterruptible)
	UF.UpdateCastBarColor(self, unit, spellID, notInterruptible)
	if unit ~= "player" then return end

	self.channelTicks = self.channelTicks or {}
	local numTicks = 0
	if not B:IsSecretValue(spellID) and spellID then
		numTicks = UF:GetChannelTickCount(spellID) or 0
	end
	B:CreateAndUpdateBarTicks(self, self.channelTicks, numTicks)
end

function UF:Castbar_Global()
	UF.ResumeCastbarTime(self)
	if self.channelTicks then
		B:CreateAndUpdateBarTicks(self, self.channelTicks, 0)
	end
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
	self:SetStatusBarColor(1, .1, 0)
	-- Cast ended (failed, interrupted or finished): stop the countdown so the held
	-- bar shows a frozen/blank timer instead of keeping on counting through timeToHold.
	UF.StopCastbarTime(self)
end

function UF:Castbar_UpdateInterrupted(unit, spellID, interruptedBy)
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

