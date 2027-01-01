--!strict
-- ReplicatedStorage/Config/GameConfig.luau
-- Configuration globale de TideBound (4 biomes, météo dynamique, mutations, bestiaire, quêtes, codes, cadeaux)

export type BiomeDef = {
	Id: string,
	Order: number,
	NameFR: string,
	NameEN: string,
	UnlockCost: number,
	Center: Vector3,
	Radius: number,
	DockEnd: Vector3,
	LandColor: Color3,
	WaterColor: Color3,
	AccentColor: Color3,
}

export type WeatherDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	Weight: number,
	LuckMult: number,
	ValueMult: number,
	ClockTime: number,
	AtmoColor: Color3,
	AtmoDecay: Color3,
	BannerColor: Color3,
	Icon: string,
}

export type MutationDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	ValueMult: number,
	Color: Color3,
}

export type BestiaryMilestoneDef = {
	Count: number,
	ValueBonus: number,
}

export type QuestDef = {
	Id: string,
	TitleFR: string,
	TitleEN: string,
	StatKey: string,
	Target: number,
	RewardCoins: number,
	RewardPearls: number,
}

export type GiftDef = {
	Id: string,
	Index: number,
	RequiredSeconds: number,
	RewardCoins: number,
	RewardPearls: number,
	LabelFR: string,
	LabelEN: string,
}

export type PromoCodeDef = {
	Code: string,
	Coins: number,
	Pearls: number,
	BaitId: string?,
	BaitQty: number?,
	DescFR: string,
	DescEN: string,
}

local GameConfig = {}

GameConfig.GAME_NAME = "TideBound"
GameConfig.GAME_VERSION = "1.0.0"
GameConfig.DATASTORE_NAME = "TideBound_PlayerData_v1"
GameConfig.AUTOSAVE_INTERVAL = 90
GameConfig.WEATHER_DURATION = 75
GameConfig.PERFECT_CATCH_MULT = 1.5
GameConfig.MAX_INVENTORY = 80

GameConfig.BIOMES = {
	{
		Id = "sunlit_pier",
		Order = 1,
		NameFR = "Jetée Ensoleillée",
		NameEN = "Sunlit Pier",
		UnlockCost = 0,
		Center = Vector3.new(0, 6, 0),
		Radius = 46,
		DockEnd = Vector3.new(0, 6, -54),
		LandColor = Color3.fromRGB(245, 218, 152),
		WaterColor = Color3.fromRGB(34, 211, 238),
		AccentColor = Color3.fromRGB(250, 204, 21),
	},
	{
		Id = "coral_lagoon",
		Order = 2,
		NameFR = "Lagon de Corail",
		NameEN = "Coral Lagoon",
		UnlockCost = 400,
		Center = Vector3.new(135, 6, -40),
		Radius = 42,
		DockEnd = Vector3.new(135, 6, -90),
		LandColor = Color3.fromRGB(251, 182, 206),
		WaterColor = Color3.fromRGB(45, 212, 191),
		AccentColor = Color3.fromRGB(244, 114, 182),
	},
	{
		Id = "volcanic_cove",
		Order = 3,
		NameFR = "Crique Volcanique",
		NameEN = "Volcanic Cove",
		UnlockCost = 2200,
		Center = Vector3.new(-135, 6, -55),
		Radius = 44,
		DockEnd = Vector3.new(-135, 6, -106),
		LandColor = Color3.fromRGB(58, 48, 56),
		WaterColor = Color3.fromRGB(249, 115, 22),
		AccentColor = Color3.fromRGB(239, 68, 68),
	},
	{
		Id = "abyssal_trench",
		Order = 4,
		NameFR = "Fosse Abyssale",
		NameEN = "Abyssal Trench",
		UnlockCost = 12000,
		Center = Vector3.new(0, 6, -175),
		Radius = 46,
		DockEnd = Vector3.new(0, 6, -228),
		LandColor = Color3.fromRGB(30, 27, 75),
		WaterColor = Color3.fromRGB(99, 102, 241),
		AccentColor = Color3.fromRGB(168, 85, 247),
	},
} :: { BiomeDef }

GameConfig.BIOMES_BY_ID = {} :: { [string]: BiomeDef }
for _, b in ipairs(GameConfig.BIOMES) do
	GameConfig.BIOMES_BY_ID[b.Id] = b
end

GameConfig.WEATHERS = {
	{
		Id = "sunny",
		NameFR = "Ciel Radieux",
		NameEN = "Sunny Skies",
		Weight = 40,
		LuckMult = 1.0,
		ValueMult = 1.0,
		ClockTime = 14.5,
		AtmoColor = Color3.fromRGB(175, 232, 255),
		AtmoDecay = Color3.fromRGB(253, 224, 171),
		BannerColor = Color3.fromRGB(56, 189, 248),
		Icon = "☀️",
	},
	{
		Id = "rainstorm",
		NameFR = "Orage Tropical (+25% Chance)",
		NameEN = "Rainstorm (+25% Luck)",
		Weight = 25,
		LuckMult = 1.25,
		ValueMult = 1.1,
		ClockTime = 17.5,
		AtmoColor = Color3.fromRGB(100, 128, 165),
		AtmoDecay = Color3.fromRGB(51, 65, 85),
		BannerColor = Color3.fromRGB(96, 165, 250),
		Icon = "🌧️",
	},
	{
		Id = "golden_tide",
		NameFR = "Marée Dorée (+40% Valeur)",
		NameEN = "Golden Tide (+40% Value)",
		Weight = 20,
		LuckMult = 1.15,
		ValueMult = 1.4,
		ClockTime = 16.8,
		AtmoColor = Color3.fromRGB(254, 215, 130),
		AtmoDecay = Color3.fromRGB(251, 146, 60),
		BannerColor = Color3.fromRGB(250, 204, 21),
		Icon = "✨",
	},
	{
		Id = "aurora",
		NameFR = "Aurore Boréale (×2.5 Chance!)",
		NameEN = "Aurora Borealis (2.5x Luck!)",
		Weight = 15,
		LuckMult = 2.5,
		ValueMult = 1.5,
		ClockTime = 21.5,
		AtmoColor = Color3.fromRGB(74, 222, 128),
		AtmoDecay = Color3.fromRGB(168, 85, 247),
		BannerColor = Color3.fromRGB(168, 85, 247),
		Icon = "🌌",
	},
} :: { WeatherDef }

GameConfig.WEATHERS_BY_ID = {} :: { [string]: WeatherDef }
for _, w in ipairs(GameConfig.WEATHERS) do
	GameConfig.WEATHERS_BY_ID[w.Id] = w
end

GameConfig.MUTATIONS = {
	Normal = { Id = "Normal", NameFR = "Normal", NameEN = "Normal", ValueMult = 1.0, Color = Color3.fromRGB(226, 232, 240) },
	Shiny = { Id = "Shiny", NameFR = "Shiny ★", NameEN = "Shiny ★", ValueMult = 1.6, Color = Color3.fromRGB(254, 240, 138) },
	Golden = { Id = "Golden", NameFR = "Doré", NameEN = "Golden", ValueMult = 2.2, Color = Color3.fromRGB(250, 204, 21) },
	Aurora = { Id = "Aurora", NameFR = "Aurore 🌌", NameEN = "Aurora 🌌", ValueMult = 3.2, Color = Color3.fromRGB(74, 222, 128) },
	Abyssal = { Id = "Abyssal", NameFR = "Abyssal 🟣", NameEN = "Abyssal 🟣", ValueMult = 4.0, Color = Color3.fromRGB(168, 85, 247) },
} :: { [string]: MutationDef }

GameConfig.BESTIARY_MILESTONES = {
	{ Count = 5, ValueBonus = 0.15 },
	{ Count = 10, ValueBonus = 0.40 },
	{ Count = 15, ValueBonus = 0.80 },
	{ Count = 20, ValueBonus = 1.50 },
} :: { BestiaryMilestoneDef }

GameConfig.QUESTS = {
	{ Id = "q1_catch_3", TitleFR = "Attrape 3 poissons", TitleEN = "Catch 3 fish", StatKey = "TotalCaught", Target = 3, RewardCoins = 140, RewardPearls = 10 },
	{ Id = "q2_perfect_2", TitleFR = "Réussis 2 Captures Parfaites", TitleEN = "Land 2 Perfect Catches", StatKey = "PerfectCatches", Target = 2, RewardCoins = 220, RewardPearls = 18 },
	{ Id = "q3_sell_1", TitleFR = "Vends tes poissons au Marchand", TitleEN = "Sell fish at the Merchant", StatKey = "TotalSold", Target = 3, RewardCoins = 260, RewardPearls = 20 },
	{ Id = "q4_unlock_coral", TitleFR = "Débloque le Lagon de Corail", TitleEN = "Unlock Coral Lagoon", StatKey = "BiomesUnlockedCount", Target = 2, RewardCoins = 450, RewardPearls = 35 },
	{ Id = "q5_bestiary_6", TitleFR = "Découvre 6 espèces du Bestiaire", TitleEN = "Discover 6 Bestiary species", StatKey = "BestiaryCount", Target = 6, RewardCoins = 900, RewardPearls = 55 },
	{ Id = "q6_catch_20", TitleFR = "Attrape 20 poissons", TitleEN = "Catch 20 fish", StatKey = "TotalCaught", Target = 20, RewardCoins = 1500, RewardPearls = 85 },
	{ Id = "q7_unlock_volcanic", TitleFR = "Débloque la Crique Volcanique", TitleEN = "Unlock Volcanic Cove", StatKey = "BiomesUnlockedCount", Target = 3, RewardCoins = 2800, RewardPearls = 120 },
	{ Id = "q8_bestiary_12", TitleFR = "Découvre 12 espèces du Bestiaire", TitleEN = "Discover 12 Bestiary species", StatKey = "BestiaryCount", Target = 12, RewardCoins = 5500, RewardPearls = 220 },
	{ Id = "q9_unlock_abyss", TitleFR = "Débloque la Fosse Abyssale", TitleEN = "Unlock Abyssal Trench", StatKey = "BiomesUnlockedCount", Target = 4, RewardCoins = 12000, RewardPearls = 360 },
	{ Id = "q10_master_50", TitleFR = "Attrape 50 poissons au total", TitleEN = "Catch 50 total fish", StatKey = "TotalCaught", Target = 50, RewardCoins = 25000, RewardPearls = 600 },
} :: { QuestDef }

GameConfig.PLAYTIME_GIFTS = {
	{ Id = "gift_1", Index = 1, RequiredSeconds = 60, RewardCoins = 180, RewardPearls = 15, LabelFR = "1 min", LabelEN = "1 min" },
	{ Id = "gift_2", Index = 2, RequiredSeconds = 180, RewardCoins = 650, RewardPearls = 45, LabelFR = "3 min", LabelEN = "3 min" },
	{ Id = "gift_3", Index = 3, RequiredSeconds = 360, RewardCoins = 2200, RewardPearls = 110, LabelFR = "6 min", LabelEN = "6 min" },
	{ Id = "gift_4", Index = 4, RequiredSeconds = 600, RewardCoins = 7500, RewardPearls = 280, LabelFR = "10 min", LabelEN = "10 min" },
} :: { GiftDef }

GameConfig.PROMO_CODES = {
	TIDE2026 = { Code = "TIDE2026", Coins = 450, Pearls = 35, DescFR = "+450 Pièces & +35 Perles !", DescEN = "+450 Coins & +35 Pearls!" },
	FISCH = { Code = "FISCH", Coins = 300, Pearls = 25, BaitId = "glow_squid", BaitQty = 5, DescFR = "+300 Pièces & 5× Calmar Lumineux !", DescEN = "+300 Coins & 5x Glow Squid!" },
	AURORA = { Code = "AURORA", Coins = 500, Pearls = 50, BaitId = "starlight_lure", BaitQty = 3, DescFR = "+50 Perles & 3× Leurre Stellaire !", DescEN = "+50 Pearls & 3x Starlight Lure!" },
	KRAKEN = { Code = "KRAKEN", Coins = 1500, Pearls = 75, DescFR = "+1.5K Pièces & +75 Perles !", DescEN = "+1.5K Coins & +75 Pearls!" },
	PEARL = { Code = "PEARL", Coins = 250, Pearls = 90, DescFR = "+90 Perles Royales !", DescEN = "+90 Royal Pearls!" },
} :: { [string]: PromoCodeDef }

return GameConfig
