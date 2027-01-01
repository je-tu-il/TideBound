--!strict
-- ReplicatedStorage/Config/Gear.luau
-- 6 Cannes à Pêche & 4 Appâts consommables

export type RodDef = {
	Id: string,
	Order: number,
	NameFR: string,
	NameEN: string,
	CostCoins: number,
	LuckMult: number, -- Multiplicateur de poissons rares
	ControlSize: number, -- Taille relative de la barre verte (0.24 -> 0.48)
	ReelSpeed: number, -- Rapidité du remplissage de la jauge de capture
	WeightBonus: number, -- Bonus de poids moyen
	RodColor: Color3,
	AccentColor: Color3,
}

export type BaitDef = {
	Id: string,
	NameFR: string,
	NameEN: string,
	PackQty: number,
	CostPearls: number,
	LuckBonus: number,
	BiteSpeedMult: number,
	MutationBonus: number,
	Color: Color3,
}

local Gear = {}

Gear.RODS = {
	{
		Id = "driftwood_rod",
		Order = 1,
		NameFR = "Canne en Bois Flotté",
		NameEN = "Driftwood Rod",
		CostCoins = 0,
		LuckMult = 1.0,
		ControlSize = 0.28,
		ReelSpeed = 1.0,
		WeightBonus = 1.0,
		RodColor = Color3.fromRGB(160, 112, 70),
		AccentColor = Color3.fromRGB(226, 232, 240),
	},
	{
		Id = "coral_rod",
		Order = 2,
		NameFR = "Canne de Corail",
		NameEN = "Coral Rod",
		CostCoins = 320,
		LuckMult = 1.35,
		ControlSize = 0.32,
		ReelSpeed = 1.15,
		WeightBonus = 1.12,
		RodColor = Color3.fromRGB(244, 114, 182),
		AccentColor = Color3.fromRGB(45, 212, 191),
	},
	{
		Id = "carbon_rod",
		Order = 3,
		NameFR = "Canne Carbone Pro",
		NameEN = "Carbon Pro Rod",
		CostCoins = 1400,
		LuckMult = 1.85,
		ControlSize = 0.36,
		ReelSpeed = 1.32,
		WeightBonus = 1.25,
		RodColor = Color3.fromRGB(51, 65, 85),
		AccentColor = Color3.fromRGB(56, 189, 248),
	},
	{
		Id = "storm_rod",
		Order = 4,
		NameFR = "Canne Tempête",
		NameEN = "Stormcaller Rod",
		CostCoins = 5800,
		LuckMult = 2.6,
		ControlSize = 0.40,
		ReelSpeed = 1.50,
		WeightBonus = 1.40,
		RodColor = Color3.fromRGB(96, 165, 250),
		AccentColor = Color3.fromRGB(250, 204, 21),
	},
	{
		Id = "aurora_rod",
		Order = 5,
		NameFR = "Canne Aurore Boréale",
		NameEN = "Aurora Rod",
		CostCoins = 22000,
		LuckMult = 3.8,
		ControlSize = 0.44,
		ReelSpeed = 1.72,
		WeightBonus = 1.65,
		RodColor = Color3.fromRGB(74, 222, 128),
		AccentColor = Color3.fromRGB(168, 85, 247),
	},
	{
		Id = "abyssal_trident",
		Order = 6,
		NameFR = "Trident des Abysses",
		NameEN = "Abyssal Trident Rod",
		CostCoins = 75000,
		LuckMult = 5.5,
		ControlSize = 0.50,
		ReelSpeed = 2.0,
		WeightBonus = 2.0,
		RodColor = Color3.fromRGB(168, 85, 247),
		AccentColor = Color3.fromRGB(34, 211, 238),
	},
} :: { RodDef }

Gear.RODS_BY_ID = {} :: { [string]: RodDef }
for _, r in ipairs(Gear.RODS) do
	Gear.RODS_BY_ID[r.Id] = r
end

Gear.BAITS = {
	{
		Id = "worm",
		NameFR = "Ver Marin (×5)",
		NameEN = "Sea Worm (×5)",
		PackQty = 5,
		CostPearls = 12,
		LuckBonus = 0.25,
		BiteSpeedMult = 1.25,
		MutationBonus = 0.05,
		Color = Color3.fromRGB(244, 114, 182),
	},
	{
		Id = "shrimp",
		NameFR = "Crevette Dorée (×5)",
		NameEN = "Golden Shrimp (×5)",
		PackQty = 5,
		CostPearls = 30,
		LuckBonus = 0.65,
		BiteSpeedMult = 1.45,
		MutationBonus = 0.12,
		Color = Color3.fromRGB(251, 146, 60),
	},
	{
		Id = "glow_squid",
		NameFR = "Calmar Lumineux (×5)",
		NameEN = "Glow Squid (×5)",
		PackQty = 5,
		CostPearls = 70,
		LuckBonus = 1.4,
		BiteSpeedMult = 1.70,
		MutationBonus = 0.24,
		Color = Color3.fromRGB(56, 189, 248),
	},
	{
		Id = "starlight_lure",
		NameFR = "Leurre Stellaire (×5)",
		NameEN = "Starlight Lure (×5)",
		PackQty = 5,
		CostPearls = 160,
		LuckBonus = 2.8,
		BiteSpeedMult = 2.0,
		MutationBonus = 0.40,
		Color = Color3.fromRGB(168, 85, 247),
	},
} :: { BaitDef }

Gear.BAITS_BY_ID = {} :: { [string]: BaitDef }
for _, b in ipairs(Gear.BAITS) do
	Gear.BAITS_BY_ID[b.Id] = b
end

return Gear
