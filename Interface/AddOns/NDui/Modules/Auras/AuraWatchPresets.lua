local _, ns = ...
local B, _, _, DB = unpack(ns)
local A = B:GetModule("Auras")

-- Forever uses talent trees. Keep the same preset slots when changing talents.
local classAuras = {
	DRUID = {buffs = {16870, 22812, 22842, 5229}, debuffs = {1079, 339, 5211, 6795}},
	HUNTER = {buffs = {3045, 6150}, debuffs = {1130, 1978, 5116, 13810, 24394}},
	MAGE = {buffs = {11129, 12042, 12472}, debuffs = {12654, 118, 122, 11366}},
	PALADIN = {buffs = {498, 642, 25780}, debuffs = {853}},
	PRIEST = {buffs = {17, 139, 6346, 27827}, debuffs = {589, 15487, 8122}},
	ROGUE = {buffs = {5171, 2983, 5277, 13750, 13877}, debuffs = {408, 703, 1943, 1833, 2094}},
	SHAMAN = {buffs = {16166, 16188, 324}, debuffs = {8050, 8056}},
	WARLOCK = {buffs = {17941, 6229}, debuffs = {172, 980, 348, 710, 5782, 6358}},
	WARRIOR = {buffs = {871, 1719, 12975, 18499}, debuffs = {355, 772, 1715, 1160, 6343}},
}

A.raidBloodlust = {
	spellID = 2825,
	auraIDs = {[2825] = true, [32182] = true},
}
local raidAuras = {A.raidBloodlust.spellID, 1022, 6940, 1044, 29166, 10060, 13159}

-- Only preset slots combine ranks. Custom groups always match the exact ID.
local ranks = {
	[1079] = {9492, 9493, 9752, 9894, 9896}, -- Rip
	[339] = {1062, 5195, 5196, 9852, 9853}, -- Entangling Roots
	[5211] = {6798, 8983}, -- Bash
	[22842] = {22895, 22896}, -- Frenzied Regeneration
	[1130] = {14323, 14324, 14325}, -- Hunter's Mark
	[1978] = {13549, 13550, 13551, 13552, 13553, 13554, 13555, 25295}, -- Serpent Sting
	[118] = {12824, 12825, 12826}, -- Polymorph
	[122] = {865, 6131, 10230}, -- Frost Nova
	[11366] = {12505, 12522, 12523, 12524, 12525, 12526, 18809}, -- Pyroblast
	[498] = {5573}, -- Divine Protection
	[642] = {1020}, -- Divine Shield
	[853] = {5588, 5589, 10308}, -- Hammer of Justice
	[17] = {592, 600, 3747, 6065, 6066, 10898, 10899, 10900, 10901}, -- Power Word: Shield
	[139] = {6074, 6075, 6076, 6077, 6078, 10927, 10928, 10929, 25315}, -- Renew
	[589] = {594, 970, 992, 2767, 10892, 10893, 10894}, -- Shadow Word: Pain
	[8122] = {8124, 10888, 10890}, -- Psychic Scream
	[5171] = {6774}, -- Slice and Dice
	[2983] = {8696, 11305}, -- Sprint
	[408] = {8643}, -- Kidney Shot
	[703] = {8631, 8632, 8633, 11289, 11290}, -- Garrote
	[1943] = {8639, 8640, 11273, 11274, 11275}, -- Rupture
	[324] = {325, 905, 945, 8134, 10431, 10432}, -- Lightning Shield
	[8050] = {8052, 8053, 10447, 10448, 29228}, -- Flame Shock
	[8056] = {8058, 10472, 10473}, -- Frost Shock
	[6229] = {11739, 11740, 28610}, -- Shadow Ward
	[172] = {6222, 6223, 7648, 11671, 11672, 25311}, -- Corruption
	[980] = {1014, 6217, 11711, 11712, 11713}, -- Curse of Agony
	[348] = {707, 1094, 2941, 11665, 11667, 11668, 25309}, -- Immolate
	[710] = {18647}, -- Banish
	[5782] = {6213, 6215}, -- Fear
	[772] = {6546, 6547, 6548, 11572, 11573, 11574}, -- Rend
	[1715] = {7372, 7373}, -- Hamstring
	[1160] = {6190, 11554, 11555, 11556}, -- Demoralizing Shout
	[6343] = {8198, 8204, 8205, 11580, 11581}, -- Thunder Clap
	[1022] = {5599, 10278}, -- Blessing of Protection
	[6940] = {20729}, -- Blessing of Sacrifice
}

local auras = classAuras[DB.MyClass] or {}
local function PresetIDs(ids)
	local result = {}
	for _, id in ipairs(ids or {}) do
		if C_Spell.GetSpellName(id) then result[#result + 1] = id end
	end
	return result
end

local presetIDs = {
	PresetPlayer = PresetIDs(auras.buffs),
	PresetTarget = PresetIDs(auras.debuffs),
	PresetRaid = PresetIDs(raidAuras),
}
A.watchPresetFilters = {}
for key, ids in pairs(presetIDs) do
	local filters = {}
	A.watchPresetFilters[key] = filters
	for _, id in ipairs(ids) do
		if id == A.raidBloodlust.spellID then
			filters[id] = A.raidBloodlust.auraIDs
		elseif ranks[id] then
			local filter = {[id] = true}
			local name = C_Spell.GetSpellName(id)
			for _, rank in ipairs(ranks[id]) do
				if C_Spell.GetSpellName(rank) == name then filter[rank] = true end
			end
			filters[id] = filter
		end
	end
end

local function RefreshTrinkets()
	A:RefreshAuraWatch()
end

function A:GetAuraWatchPresetSpells()
	local equippedAuras, seen = {}, {}
	for slot = INVSLOT_TRINKET1, INVSLOT_TRINKET2 do
		local itemID = GetInventoryItemID("player", slot)
		if itemID and not C_Item.IsItemDataCachedByID(itemID) then
			Item:CreateFromItemID(itemID):ContinueOnItemLoad(RefreshTrinkets)
		elseif itemID then
			local _, spellID = C_Item.GetItemSpell(itemID)
			if spellID and spellID > 0 and not seen[spellID] then
				seen[spellID] = true
				equippedAuras[#equippedAuras + 1] = spellID
			end
		end
	end
	presetIDs.PresetTrinket = equippedAuras
	return presetIDs
end
