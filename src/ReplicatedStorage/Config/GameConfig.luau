--!strict
-- ReplicatedStorage/Config/GameConfig.luau
-- Configuration globale de TideBound : 3 iles, meteo, mutations, renaissance, aquarium,
-- quetes du jour, serie 7 jours, tournoi et paliers Bestiaire.

export type BiomeDef = {
	Id: string,
	Order: number,
	NameFR: string,
	DescFR: string,
	UnlockCost: number,
	Center: Vector3,
	Radius: number,
	SpawnPos: Vector3,
	DockStart: Vector3,
	DockEnd: Vector3,
	DockDir: Vector3,
	SandColor: Color3,
	GrassColor: Color3,
	RockColor: Color3,
	AccentColor: Color3,
}

export type BestiaryMilestoneDef = {
	Count: number,
	ValueBonus: number,
}

export type QuestDef = {
	Id: string,
	TitleFR: string,
	StatKey: string,
	Target: number,
	RewardCoins: number,
}

export type MutationDef = {
	Id: string,
	Order: number,
	NameFR: string,
	Multiplier: number,
	BaseChance: number,
	Color: Color3,
	AccentColor: Color3,
}

export type WeatherDef = {
	Id: string,
	NameFR: string,
	DescFR: string,
	LuckMult: number,
	WeightMult: number,
	MutationMult: number,
	DurationSec: number,
	ClockTime: number,
	IsNight: boolean,
	BadgeColor: Color3,
}

export type TalentDef = {
	Id: string,
	Order: number,
	NameFR: string,
	DescFR: string,
	CostPearls: number,
	MaxLevel: number,
}

export type DailyQuestTemplate = {
	Id: string,
	TitleFR: string,
	StatKey: string,
	Target: number,
	RewardCoins: number,
	RewardBaitId: string,
	RewardBaitQty: number,
}

export type StreakRewardDef = {
	Day: number,
	Coins: number,
	BaitId: string?,
	BaitQty: number,
	Pearls: number,
	LabelFR: string,
}

export type TournamentThemeDef = {
	Id: string,
	NameFR: string,
	DescFR: string,
}

local GameConfig = {}

GameConfig.GAME_NAME = "TideBound"
GameConfig.GAME_VERSION = "3.0.0"
GameConfig.DATASTORE_NAME = "TideBound_PlayerData_v2"
GameConfig.AUTOSAVE_INTERVAL = 90
GameConfig.MAX_INVENTORY = 40
GameConfig.WATER_SURFACE_Y = 0
GameConfig.TUTORIAL_EASY_CATCHES = 3

-- === 3 ILES (Baie Ensoleillee, Lagon de Corail, Abysses) ===
GameConfig.BIOMES = {
	{
		Id = "sunlit_bay",
		Order = 1,
		NameFR = "Baie Ensoleillée",
		DescFR = "Plage dorée, ponton en bois et poissons côtiers (12 espèces).",
		UnlockCost = 0,
		Center = Vector3.new(0, 0, 0),
		Radius = 52,
		SpawnPos = Vector3.new(0, 5.2, 24),
		DockStart = Vector3.new(0, 4.4, -2),
		DockEnd = Vector3.new(0, 4.4, -58),
		DockDir = Vector3.new(0, 0, -1),
		SandColor = Color3.fromRGB(238, 212, 152),
		GrassColor = Color3.fromRGB(118, 190, 82),
		RockColor = Color3.fromRGB(168, 162, 150),
		AccentColor = Color3.fromRGB(246, 168, 46),
	},
	{
		Id = "coral_lagoon",
		Order = 2,
		NameFR = "Lagon de Corail",
		DescFR = "Récifs tropicaux lumineux et grands poissons rares (12 espèces).",
		UnlockCost = 350,
		Center = Vector3.new(64, 0, -215),
		Radius = 48,
		SpawnPos = Vector3.new(64, 5.2, -196),
		DockStart = Vector3.new(64, 4.4, -220),
		DockEnd = Vector3.new(64, 4.4, -274),
		DockDir = Vector3.new(0, 0, -1),
		SandColor = Color3.fromRGB(246, 224, 186),
		GrassColor = Color3.fromRGB(118, 190, 82),
		RockColor = Color3.fromRGB(178, 166, 158),
		AccentColor = Color3.fromRGB(246, 112, 156),
	},
	{
		Id = "abyss_trench",
		Order = 3,
		NameFR = "Abysses",
		DescFR = "Fosse volcanique bioluminescente et créatures profondes exclusives (12 espèces).",
		UnlockCost = 2500,
		Center = Vector3.new(-320, 0, -340),
		Radius = 50,
		SpawnPos = Vector3.new(-320, 5.2, -318),
		DockStart = Vector3.new(-320, 4.4, -344),
		DockEnd = Vector3.new(-320, 4.4, -400),
		DockDir = Vector3.new(0, 0, -1),
		SandColor = Color3.fromRGB(76, 82, 102),
		GrassColor = Color3.fromRGB(64, 86, 108),
		RockColor = Color3.fromRGB(58, 64, 84),
		AccentColor = Color3.fromRGB(132, 96, 218),
	},
} :: { BiomeDef }

GameConfig.BIOMES_BY_ID = {} :: { [string]: BiomeDef }
for _, b in ipairs(GameConfig.BIOMES) do
	GameConfig.BIOMES_BY_ID[b.Id] = b
end

-- === MUTATIONS (cumulees a la taille) ===
GameConfig.MUTATIONS = {
	{
		Id = "Normal",
		Order = 0,
		NameFR = "Normal",
		Multiplier = 1,
		BaseChance = 0,
		Color = Color3.fromRGB(132, 146, 168),
		AccentColor = Color3.fromRGB(220, 228, 240),
	},
	{
		Id = "Shiny",
		Order = 1,
		NameFR = "Brillant",
		Multiplier = 2,
		BaseChance = 0.10,
		Color = Color3.fromRGB(92, 206, 255),
		AccentColor = Color3.fromRGB(220, 248, 255),
	},
	{
		Id = "Golden",
		Order = 2,
		NameFR = "Doré",
		Multiplier = 5,
		BaseChance = 0.04,
		Color = Color3.fromRGB(248, 194, 38),
		AccentColor = Color3.fromRGB(255, 242, 164),
	},
	{
		Id = "Rainbow",
		Order = 3,
		NameFR = "Arc-en-ciel",
		Multiplier = 15,
		BaseChance = 0.012,
		Color = Color3.fromRGB(246, 98, 184),
		AccentColor = Color3.fromRGB(112, 232, 168),
	},
	{
		Id = "Abyssal",
		Order = 4,
		NameFR = "Abyssal",
		Multiplier = 40,
		BaseChance = 0.004,
		Color = Color3.fromRGB(142, 86, 246),
		AccentColor = Color3.fromRGB(184, 142, 255),
	},
} :: { MutationDef }

GameConfig.MUTATIONS_BY_ID = {} :: { [string]: MutationDef }
for _, m in ipairs(GameConfig.MUTATIONS) do
	GameConfig.MUTATIONS_BY_ID[m.Id] = m
end

-- === METEO CYCLIQUE ===
GameConfig.WEATHERS = {
	{
		Id = "Clear",
		NameFR = "Ciel Radieux",
		DescFR = "Mer calme et poissons de jour.",
		LuckMult = 1.0,
		WeightMult = 1.0,
		MutationMult = 1.0,
		DurationSec = 165,
		ClockTime = 14.0,
		IsNight = false,
		BadgeColor = Color3.fromRGB(64, 178, 248),
	},
	{
		Id = "Rain",
		NameFR = "Pluie Tropicale",
		DescFR = "Espèces de pluie actives, poids +25% et chance +25%.",
		LuckMult = 1.25,
		WeightMult = 1.25,
		MutationMult = 1.15,
		DurationSec = 135,
		ClockTime = 15.5,
		IsNight = false,
		BadgeColor = Color3.fromRGB(58, 134, 218),
	},
	{
		Id = "Fog",
		NameFR = "Brume Marine",
		DescFR = "Espèces brumeuses actives, mutations x1.5.",
		LuckMult = 1.20,
		WeightMult = 1.10,
		MutationMult = 1.50,
		DurationSec = 120,
		ClockTime = 17.2,
		IsNight = false,
		BadgeColor = Color3.fromRGB(134, 152, 178),
	},
	{
		Id = "StarryNight",
		NameFR = "Nuit Étoilée",
		DescFR = "Poissons nocturnes actifs, chance +35% et mutations x1.8.",
		LuckMult = 1.35,
		WeightMult = 1.15,
		MutationMult = 1.80,
		DurationSec = 135,
		ClockTime = 21.5,
		IsNight = true,
		BadgeColor = Color3.fromRGB(118, 86, 206),
	},
} :: { WeatherDef }

GameConfig.WEATHERS_BY_ID = {} :: { [string]: WeatherDef }
for _, w in ipairs(GameConfig.WEATHERS) do
	GameConfig.WEATHERS_BY_ID[w.Id] = w
end

-- === PALIERS BESTIAIRE (36 especes + bonus mutations) ===
GameConfig.BESTIARY_MILESTONES = {
	{ Count = 6, ValueBonus = 0.15 },
	{ Count = 12, ValueBonus = 0.35 },
	{ Count = 18, ValueBonus = 0.60 },
	{ Count = 24, ValueBonus = 0.90 },
	{ Count = 30, ValueBonus = 1.25 },
	{ Count = 36, ValueBonus = 1.75 },
} :: { BestiaryMilestoneDef }

GameConfig.BESTIARY_MUTATION_BONUS_EACH = 0.02 -- +2% valeur par mutation unique decouverte (plafond +100%)
GameConfig.BESTIARY_MUTATION_BONUS_CAP = 1.00

-- === RENAISSANCE « NOUVELLE MAREE » ===
GameConfig.REBIRTH = {
	BaseCoinCost = 3500,
	MinBestiarySpecies = 10,
	ValueBonusPerRebirth = 0.50, -- +50% valeur permanente par renaissance
	LuckBonusPerRebirth = 0.35, -- +35% chance permanente par renaissance
	PearlsPerRebirth = 1,
}

GameConfig.TALENTS = {
	{
		Id = "hook_speed",
		Order = 1,
		NameFR = "Ferrage Rapide",
		DescFR = "+20% vitesse de morsure et de capture par rang.",
		CostPearls = 1,
		MaxLevel = 3,
	},
	{
		Id = "bag_space",
		Order = 2,
		NameFR = "Grand Sac",
		DescFR = "+20 places dans le sac par rang (jusqu'à 100).",
		CostPearls = 1,
		MaxLevel = 3,
	},
	{
		Id = "tide_luck",
		Order = 3,
		NameFR = "Chance des Marées",
		DescFR = "+25% chance de rareté et de mutations par rang.",
		CostPearls = 1,
		MaxLevel = 3,
	},
	{
		Id = "auto_sell_common",
		Order = 4,
		NameFR = "Vente Auto Communs",
		DescFR = "Vend automatiquement les poissons Communs normaux dès la prise.",
		CostPearls = 1,
		MaxLevel = 1,
	},
	{
		Id = "starter_rod_2",
		Order = 5,
		NameFR = "Départ Bambou",
		DescFR = "Commence chaque Nouvelle Marée avec la Canne en Bambou.",
		CostPearls = 1,
		MaxLevel = 1,
	},
} :: { TalentDef }

GameConfig.TALENTS_BY_ID = {} :: { [string]: TalentDef }
for _, tal in ipairs(GameConfig.TALENTS) do
	GameConfig.TALENTS_BY_ID[tal.Id] = tal
end

-- === AQUARIUM (6 places, gains hors ligne plafonnes a 4h) ===
GameConfig.AQUARIUM = {
	MaxSlots = 6,
	OfflineCapSeconds = 4 * 3600, -- 4 heures exactes
	HourlyValueRate = 0.60, -- chaque poisson rapporte 60% de sa valeur par heure (1%/min)
	MinCoinsPerHourPerFish = 12,
}

-- === TOURNOI (toutes les 6 minutes, duree 90 s) ===
GameConfig.TOURNAMENT = {
	IntervalSeconds = 360, -- 6 minutes
	DurationSeconds = 90,
	FirstStartDelay = 45, -- premier tournoi rapide pour les sessions fraiches
	MinHumansBeforeAI = 4,
	AIRivalCount = 3,
	Themes = {
		{ Id = "heaviest", NameFR = "Le plus lourd", DescFR = "Score basé sur la taille relative de ta plus belle prise." },
		{ Id = "most_catches", NameFR = "Le plus de prises", DescFR = "Attrape un maximum de poissons en 90 s." },
		{ Id = "highest_value", NameFR = "Le plus de valeur", DescFR = "Score de rareté et mutation normalisé." },
		{ Id = "target_species", NameFR = "Espèce cible", DescFR = "Chasse l'espèce vedette pour marquer gros !" },
	} :: { TournamentThemeDef },
}

-- === OBJECTIFS PRINCIPAUX (fil conducteur HUD) ===
GameConfig.QUESTS = {
	{ Id = "q1_catch_1", TitleFR = "Attrape ton premier poisson", StatKey = "TotalCaught", Target = 1, RewardCoins = 40 },
	{ Id = "q2_catch_3", TitleFR = "Attrape 3 poissons", StatKey = "TotalCaught", Target = 3, RewardCoins = 80 },
	{ Id = "q3_sell_3", TitleFR = "Vends 3 poissons au Marchand", StatKey = "TotalSold", Target = 3, RewardCoins = 100 },
	{ Id = "q4_buy_rod", TitleFR = "Achète une meilleure canne", StatKey = "RodsOwnedCount", Target = 2, RewardCoins = 140 },
	{ Id = "q5_unlock_coral", TitleFR = "Débloque le Lagon de Corail", StatKey = "BiomesUnlockedCount", Target = 2, RewardCoins = 240 },
	{ Id = "q6_bestiary_8", TitleFR = "Découvre 8 espèces de poissons", StatKey = "BestiaryCount", Target = 8, RewardCoins = 420 },
	{ Id = "q7_bestiary_12", TitleFR = "Découvre 12 espèces de poissons", StatKey = "BestiaryCount", Target = 12, RewardCoins = 750 },
	{ Id = "q8_unlock_abyss", TitleFR = "Débloque les Abysses", StatKey = "BiomesUnlockedCount", Target = 3, RewardCoins = 1400 },
	{ Id = "q9_rebirth_1", TitleFR = "Accomplis une Nouvelle Marée", StatKey = "Rebirths", Target = 1, RewardCoins = 1800 },
	{ Id = "q10_bestiary_36", TitleFR = "Découvre 36 espèces de poissons", StatKey = "BestiaryCount", Target = 36, RewardCoins = 6000 },
} :: { QuestDef }

-- === 12 QUETES DU JOUR (3 tirees chaque jour) ===
GameConfig.DAILY_QUEST_POOL = {
	{ Id = "dq_catch_5", TitleFR = "Attrape 5 poissons", StatKey = "DailyCaught", Target = 5, RewardCoins = 160, RewardBaitId = "worm_bait", RewardBaitQty = 3 },
	{ Id = "dq_catch_12", TitleFR = "Attrape 12 poissons", StatKey = "DailyCaught", Target = 12, RewardCoins = 340, RewardBaitId = "shrimp_bait", RewardBaitQty = 3 },
	{ Id = "dq_sell_8", TitleFR = "Vends 8 poissons", StatKey = "DailySold", Target = 8, RewardCoins = 220, RewardBaitId = "worm_bait", RewardBaitQty = 4 },
	{ Id = "dq_heavy_8", TitleFR = "Attrape un poisson de 8 kg+", StatKey = "DailyHeavy8", Target = 1, RewardCoins = 280, RewardBaitId = "shrimp_bait", RewardBaitQty = 3 },
	{ Id = "dq_heavy_20", TitleFR = "Attrape un poisson de 20 kg+", StatKey = "DailyHeavy20", Target = 1, RewardCoins = 460, RewardBaitId = "glow_lure", RewardBaitQty = 2 },
	{ Id = "dq_rare_2", TitleFR = "Attrape 2 poissons Rare ou +", StatKey = "DailyRare", Target = 2, RewardCoins = 380, RewardBaitId = "shrimp_bait", RewardBaitQty = 4 },
	{ Id = "dq_mutated_1", TitleFR = "Attrape 1 poisson muté", StatKey = "DailyMutated", Target = 1, RewardCoins = 420, RewardBaitId = "glow_lure", RewardBaitQty = 3 },
	{ Id = "dq_bait_3", TitleFR = "Pêche 3 fois avec un appât", StatKey = "DailyBaitUsed", Target = 3, RewardCoins = 250, RewardBaitId = "shrimp_bait", RewardBaitQty = 3 },
	{ Id = "dq_weather_3", TitleFR = "Pêche 3 poissons sous météo spéciale", StatKey = "DailySpecialWeather", Target = 3, RewardCoins = 360, RewardBaitId = "glow_lure", RewardBaitQty = 2 },
	{ Id = "dq_school_2", TitleFR = "Pêche 2 poissons dans un banc", StatKey = "DailySchool", Target = 2, RewardCoins = 400, RewardBaitId = "glow_lure", RewardBaitQty = 3 },
	{ Id = "dq_tournament_1", TitleFR = "Participe à 1 tournoi", StatKey = "DailyTournament", Target = 1, RewardCoins = 320, RewardBaitId = "shrimp_bait", RewardBaitQty = 3 },
	{ Id = "dq_order_1", TitleFR = "Livre 1 commande du marchand", StatKey = "DailyOrders", Target = 1, RewardCoins = 380, RewardBaitId = "kraken_chum", RewardBaitQty = 2 },
} :: { DailyQuestTemplate }

GameConfig.DAILY_QUESTS_BY_ID = {} :: { [string]: DailyQuestTemplate }
for _, dq in ipairs(GameConfig.DAILY_QUEST_POOL) do
	GameConfig.DAILY_QUESTS_BY_ID[dq.Id] = dq
end

-- === SERIE DE 7 JOURS ===
GameConfig.STREAK_REWARDS = {
	{ Day = 1, Coins = 120, BaitId = "worm_bait", BaitQty = 3, Pearls = 0, LabelFR = "120 Pièces + 3 Vers" },
	{ Day = 2, Coins = 220, BaitId = "shrimp_bait", BaitQty = 3, Pearls = 0, LabelFR = "220 Pièces + 3 Crevettes" },
	{ Day = 3, Coins = 360, BaitId = "glow_lure", BaitQty = 2, Pearls = 0, LabelFR = "360 Pièces + 2 Leurres" },
	{ Day = 4, Coins = 520, BaitId = "shrimp_bait", BaitQty = 5, Pearls = 0, LabelFR = "520 Pièces + 5 Crevettes" },
	{ Day = 5, Coins = 750, BaitId = "glow_lure", BaitQty = 4, Pearls = 0, LabelFR = "750 Pièces + 4 Leurres" },
	{ Day = 6, Coins = 1100, BaitId = "kraken_chum", BaitQty = 3, Pearls = 0, LabelFR = "1,1K Pièces + 3 Kraken" },
	{ Day = 7, Coins = 2000, BaitId = "kraken_chum", BaitQty = 5, Pearls = 1, LabelFR = "2K Pièces + 1 Perle !" },
} :: { StreakRewardDef }

-- === COMMANDES DU MARCHAND (toutes les 10 minutes) ===
GameConfig.MERCHANT_ORDER_INTERVAL = 600 -- 10 minutes

return GameConfig
