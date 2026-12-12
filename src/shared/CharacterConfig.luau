--!strict
local CharacterConfig = {}

CharacterConfig.Characters = {
	Asta = {
		Name = "Asta",
		MaxHP = 120,
		MaxStamina = 100,
		MaxUlt = 100,
		Class = "Melee/Anti-Magic",
		SkillSounds = {
			HeavySlash = "rbxassetid://9113077334",
		},
	},
	Yuno = {
		Name = "Yuno",
		MaxHP = 90,
		MaxStamina = 120,
		MaxUlt = 100,
		Class = "Ranged/Wind",
		SkillSounds = {
			WindGust = "rbxassetid://9120769331",
		},
	},
	Magna = {
		Name = "Magna",
		MaxHP = 100,
		MaxStamina = 110,
		MaxUlt = 100,
		Class = "Brawler/Fire",
		SkillSounds = {},
	},
	Zora = {
		Name = "Zora",
		MaxHP = 85,
		MaxStamina = 130,
		MaxUlt = 100,
		Class = "Trap/Support",
		SkillSounds = {},
	},
}

CharacterConfig.ComboSynergies = {
	Asta_Yuno = {
		Char1 = "Asta",
		Char2 = "Yuno",
		Cooldown = 360,
		DamageMultiplier = 3.5,
		AnimationId = "rbxassetid://0",
		Sounds = {
			AstaSlash = "rbxassetid://9113077334",
			YunoWind = "rbxassetid://9120769331",
			ImpactExplosion = "rbxassetid://9126102254",
		},
	},
	Magna_Zora = {
		Char1 = "Magna",
		Char2 = "Zora",
		Cooldown = 450,
		SkillName = "Soul Chain Deathmatch",
		IsBossEqualizer = true,
		CutsceneDuration = 15,
		Sounds = {},
	},
}

return CharacterConfig
