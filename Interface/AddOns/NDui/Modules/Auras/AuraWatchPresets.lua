local _, ns = ...
local B = unpack(ns)
local A = B:GetModule("Auras")

-- Use Bloodlust for the editor icon. The container displays the active variant.
A.raidBloodlust = {
	spellID = 2825,
	auraIDs = {
		[2825] = true, -- Bloodlust
		[32182] = true, -- Heroism
		[80353] = true, -- Time Warp
		[264667] = true, -- Primal Rage
		[390386] = true, -- Fury of the Aspects
		[466904] = true, -- Harrier's Cry
		[90355] = true, -- Ancient Hysteria
		[160452] = true, -- Netherwinds
		[146555] = true, -- Drums of Rage
		[178207] = true, -- Drums of Fury
		[230935] = true, -- Drums of the Mountain
		[256740] = true, -- Drums of the Maelstrom
		[292686] = true, -- Mallet of Thunderous Skins
		[309658] = true, -- Drums of Deathly Ferocity
		[381301] = true, -- Feral Hide Drums
		[441076] = true, -- Timeless Drums
		[444257] = true, -- Thunderous Drums
		[1243972] = true, -- Void-Touched Drums
	},
}
local raidAuras = {A.raidBloodlust.spellID, 1022, 6940, 1044, 29166, 10060, 33206}

-- Retail 12.1.7.71263 SpellEffect and SimulationCraft. List applied auras in display order.
local specializationAuras = {
	-- Death Knight
	[250] = {buffs = {195181, 55233, 48707, 48792}, debuffs = {55078}}, -- Blood
	[251] = {buffs = {51271, 59052, 51124}, debuffs = {55095}}, -- Frost
	[252] = {buffs = {81340, 458123, 1241077, 48707}, debuffs = {191587, 1240996, 1241521}}, -- Unholy
	-- Demon Hunter
	[577] = {buffs = {162264, 212800}, debuffs = {1490, 179057}}, -- Havoc
	[581] = {buffs = {187827, 203819}, debuffs = {207744, 204598, 1490}}, -- Vengeance
	[1480] = {buffs = {1217607, 1225789}, debuffs = {1241532, 1490}}, -- Devourer
	-- Druid
	[102] = {buffs = {48517, 48518, 194223}, debuffs = {164812, 164815, 202347}}, -- Balance
	[103] = {buffs = {5217, 106951, 69369}, debuffs = {1079, 155722, 405233}}, -- Feral
	[104] = {buffs = {192081, 22812, 61336}, debuffs = {192090, 164812}}, -- Guardian
	[105] = {buffs = {16870, 102342, 22812}, debuffs = {164812, 164815}}, -- Restoration
	-- Evoker
	[1467] = {buffs = {375087, 359618}, debuffs = {357209}}, -- Devastation
	[1468] = {buffs = {369299, 358267}, debuffs = {357209}}, -- Preservation
	[1473] = {buffs = {395296, 392268}, debuffs = {409560, 357209}}, -- Augmentation
	-- Hunter
	[253] = {buffs = {19574}, debuffs = {217200, 257284}}, -- Beast Mastery
	[254] = {buffs = {288613, 257622}, debuffs = {257284}}, -- Marksmanship
	[255] = {buffs = {1250646}, debuffs = {269747, 257284}}, -- Survival
	-- Mage
	[62] = {buffs = {365362, 263725}, debuffs = {210824}}, -- Arcane
	[63] = {buffs = {190319, 48108, 48107}, debuffs = {12654}}, -- Fire
	[64] = {buffs = {190446, 44544}, debuffs = {1221389}}, -- Frost
	-- Monk
	[268] = {buffs = {215479, 120954, 322507, 228563}, debuffs = {123725, 113746}}, -- Brewmaster
	[270] = {buffs = {116680, 116849}, debuffs = {113746, 119381}}, -- Mistweaver
	[269] = {buffs = {202090, 325202}, debuffs = {113746, 119381}}, -- Windwalker
	-- Paladin
	[65] = {buffs = {31884, 31821, 54149}, debuffs = {197277}}, -- Holy
	[66] = {buffs = {132403, 31850, 86659}, debuffs = {197277}}, -- Protection
	[70] = {buffs = {31884, 454351, 231895, 406975, 223819}, debuffs = {197277, 383346, 431380}}, -- Retribution
	-- Priest
	[256] = {buffs = {198069, 194384, 10060}, debuffs = {204213, 589}}, -- Discipline
	[257] = {buffs = {114255, 64844, 10060}, debuffs = {589, 14914}}, -- Holy
	[258] = {buffs = {194249, 10060}, debuffs = {34914, 589, 335467}}, -- Shadow
	-- Rogue
	[259] = {buffs = {32645, 394095, 1249810, 31224}, debuffs = {703, 1943, 2818, 360194}}, -- Assassination
	[260] = {buffs = {13750, 315341, 195627, 1214933, 1214934, 1214935, 1214937}, debuffs = {1776, 408}}, -- Outlaw
	[261] = {buffs = {185422, 121471, 212283}, debuffs = {1943, 408}}, -- Subtlety
	-- Shaman
	[262] = {buffs = {77762, 191877}, debuffs = {188389}}, -- Elemental
	[263] = {buffs = {344179, 466772, 201846}, debuffs = {188389}}, -- Enhancement
	[264] = {buffs = {53390, 79206, 108271}, debuffs = {188389}}, -- Restoration
	-- Warlock
	[265] = {buffs = {264571, 108416, 104773}, debuffs = {980, 146739, 445474, 1259790, 48181}}, -- Affliction
	[266] = {buffs = {264173, 108416, 104773}, debuffs = {460553}}, -- Demonology
	[267] = {buffs = {117828, 108416}, debuffs = {157736, 445474, 80240}}, -- Destruction
	-- Warrior
	[71] = {buffs = {107574}, debuffs = {208086, 262115, 115804, 388539}}, -- Arms
	[72] = {buffs = {184362, 1719}, debuffs = {385042, 388539}}, -- Fury
	[73] = {buffs = {132404, 871, 12975}, debuffs = {388539}}, -- Protection
}

-- Item ID to player aura IDs. Include auras from both on-use effects and procs.
local trinketAuras = {
	[158367] = {267402}, -- Merektha's Fang
	[159617] = {271107}, -- Lustrous Golden Plumage
	[159618] = {265946}, -- Mchimba's Ritual Bandages
	[193701] = {383781}, -- Algeth'ar Puzzle Box
	[193743] = {383941}, -- Irideus Fragment
	[193757] = {383813, 389820}, -- Ruby Whelp Shell
	[193762] = {383926}, -- Blazebinder's Hoof
	[249343] = {1266686, 1266687}, -- Gaze of the Alnseer
	[250215] = {1250533}, -- Freightrunner's Flask
	[250225] = {1250557}, -- Void Execution Mandate
	[250228] = {1254180}, -- Resonant Bellowstone
	[250229] = {1258223}, -- Idol of the War Loa
	[250243] = {1250587}, -- Manaheart's Binding Flame
	[270160] = {1295328}, -- First Mate's Shellward
	[270163] = {1307361}, -- Sszorak's Ferocity
	[270165] = {1295582}, -- Keeper's Seething Core
	[270166] = {1303479}, -- Vashnik's Sanguine Rancor
	[270169] = {1307470, 1295885}, -- Hex Lord's Dooming Idol
	[270174] = {1295649}, -- Idol of the Howling Nexus
	[270175] = {1297761}, -- Voracious Heart of Ula'tek
	[273796] = {1293316}, -- Vile Vial of Volatile Venom
	[273797] = {1295735}, -- Tattered Amani War Banner
	[281215] = {1310414}, -- Twisted Horror's Tendril
}

function A:GetAuraWatchPresetSpells()
	local spec = C_SpecializationInfo.GetSpecialization()
	local specID = spec and C_SpecializationInfo.GetSpecializationInfo(spec)
	local auras = specializationAuras[specID] or {}
	local equippedAuras, seen = {}, {}
	for slot = INVSLOT_TRINKET1, INVSLOT_TRINKET2 do
		local itemID = GetInventoryItemID("player", slot)
		for _, auraID in ipairs(trinketAuras[itemID] or {}) do
			if not seen[auraID] and #equippedAuras < self.watchLimit then
				seen[auraID] = true
				equippedAuras[#equippedAuras + 1] = auraID
			end
		end
	end

	return {
		PresetTarget = auras.debuffs or {},
		PresetPlayer = auras.buffs or {},
		PresetTrinket = equippedAuras,
		PresetRaid = raidAuras,
	}
end
