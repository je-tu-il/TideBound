--!strict
-- ReplicatedStorage/Config/FishCatalog.luau
-- 20 Espèces de Poissons (5 par biome) sur 7 raretés (Common -> Secret)

export type FishRarity = "Common" | "Uncommon" | "Rare" | "Epic" | "Legendary" | "Mythic" | "Secret"

export type FishDef = {
	Id: string,
	BiomeId: string,
	NameFR: string,
	NameEN: string,
	Rarity: FishRarity,
	Weight: number,
	MinKg: number,
	MaxKg: number,
	BaseValue: number,
	Pearls: number,
	Difficulty: number, -- 0.22 (calme) -> 0.92 (nerveux)
	Color: Color3,
	AccentColor: Color3,
}

local FishCatalog = {}

FishCatalog.RARITY_COLORS = {
	Common = Color3.fromRGB(148, 163, 184),
	Uncommon = Color3.fromRGB(74, 222, 128),
	Rare = Color3.fromRGB(56, 189, 248),
	Epic = Color3.fromRGB(168, 85, 247),
	Legendary = Color3.fromRGB(250, 204, 21),
	Mythic = Color3.fromRGB(244, 63, 94),
	Secret = Color3.fromRGB(34, 211, 238),
}

FishCatalog.LIST = {
	-- === BIOME 1 : SUNLIT PIER ===
	{ Id = "sardine", BiomeId = "sunlit_pier", NameFR = "Sardine Argentée", NameEN = "Silver Sardine", Rarity = "Common", Weight = 42, MinKg = 0.4, MaxKg = 1.6, BaseValue = 28, Pearls = 1, Difficulty = 0.22, Color = Color3.fromRGB(186, 230, 253), AccentColor = Color3.fromRGB(255, 255, 255) },
	{ Id = "clownfish", BiomeId = "sunlit_pier", NameFR = "Poisson-Clown", NameEN = "Tropical Clownfish", Rarity = "Common", Weight = 30, MinKg = 0.6, MaxKg = 2.2, BaseValue = 42, Pearls = 2, Difficulty = 0.26, Color = Color3.fromRGB(249, 115, 22), AccentColor = Color3.fromRGB(255, 255, 255) },
	{ Id = "sun_bream", BiomeId = "sunlit_pier", NameFR = "Dorade Solaire", NameEN = "Sunburst Bream", Rarity = "Uncommon", Weight = 16, MinKg = 1.8, MaxKg = 6.5, BaseValue = 78, Pearls = 4, Difficulty = 0.34, Color = Color3.fromRGB(250, 204, 21), AccentColor = Color3.fromRGB(254, 249, 195) },
	{ Id = "azure_marlin", BiomeId = "sunlit_pier", NameFR = "Marlin Azur", NameEN = "Azure Marlin", Rarity = "Rare", Weight = 9, MinKg = 8.0, MaxKg = 28.0, BaseValue = 165, Pearls = 8, Difficulty = 0.46, Color = Color3.fromRGB(56, 189, 248), AccentColor = Color3.fromRGB(125, 211, 252) },
	{ Id = "pearl_whale", BiomeId = "sunlit_pier", NameFR = "Béluga des Perles", NameEN = "Pearl Beluga", Rarity = "Epic", Weight = 3, MinKg = 35.0, MaxKg = 95.0, BaseValue = 390, Pearls = 22, Difficulty = 0.58, Color = Color3.fromRGB(248, 250, 252), AccentColor = Color3.fromRGB(56, 189, 248) },

	-- === BIOME 2 : CORAL LAGOON ===
	{ Id = "parrotfish", BiomeId = "coral_lagoon", NameFR = "Poisson-Perroquet", NameEN = "Reef Parrotfish", Rarity = "Common", Weight = 38, MinKg = 1.2, MaxKg = 4.5, BaseValue = 110, Pearls = 5, Difficulty = 0.32, Color = Color3.fromRGB(45, 212, 191), AccentColor = Color3.fromRGB(244, 114, 182) },
	{ Id = "coral_koi", BiomeId = "coral_lagoon", NameFR = "Koï de Corail", NameEN = "Coral Koi", Rarity = "Uncommon", Weight = 28, MinKg = 2.5, MaxKg = 9.0, BaseValue = 175, Pearls = 8, Difficulty = 0.38, Color = Color3.fromRGB(244, 114, 182), AccentColor = Color3.fromRGB(250, 204, 21) },
	{ Id = "manta_ray", BiomeId = "coral_lagoon", NameFR = "Raie Manta Prismatique", NameEN = "Prism Manta Ray", Rarity = "Rare", Weight = 18, MinKg = 18.0, MaxKg = 65.0, BaseValue = 330, Pearls = 15, Difficulty = 0.50, Color = Color3.fromRGB(96, 165, 250), AccentColor = Color3.fromRGB(192, 132, 252) },
	{ Id = "reef_shark", BiomeId = "coral_lagoon", NameFR = "Requin des Récifs", NameEN = "Coral Reef Shark", Rarity = "Epic", Weight = 11, MinKg = 40.0, MaxKg = 130.0, BaseValue = 680, Pearls = 28, Difficulty = 0.62, Color = Color3.fromRGB(148, 163, 184), AccentColor = Color3.fromRGB(56, 189, 248) },
	{ Id = "golden_seahorse", BiomeId = "coral_lagoon", NameFR = "Hippocampe Royal Doré", NameEN = "Royal Golden Seahorse", Rarity = "Legendary", Weight = 5, MinKg = 4.0, MaxKg = 14.0, BaseValue = 1450, Pearls = 65, Difficulty = 0.72, Color = Color3.fromRGB(250, 204, 21), AccentColor = Color3.fromRGB(254, 240, 138) },

	-- === BIOME 3 : VOLCANIC COVE ===
	{ Id = "ember_snapper", BiomeId = "volcanic_cove", NameFR = "Vivaneau Braise", NameEN = "Ember Snapper", Rarity = "Uncommon", Weight = 36, MinKg = 3.0, MaxKg = 12.0, BaseValue = 410, Pearls = 16, Difficulty = 0.44, Color = Color3.fromRGB(239, 68, 68), AccentColor = Color3.fromRGB(251, 146, 60) },
	{ Id = "magma_eel", BiomeId = "volcanic_cove", NameFR = "Anguille de Magma", NameEN = "Magma Eel", Rarity = "Rare", Weight = 28, MinKg = 9.0, MaxKg = 32.0, BaseValue = 690, Pearls = 26, Difficulty = 0.54, Color = Color3.fromRGB(249, 115, 22), AccentColor = Color3.fromRGB(250, 204, 21) },
	{ Id = "obsidian_tuna", BiomeId = "volcanic_cove", NameFR = "Thon d'Obsidienne", NameEN = "Obsidian Tuna", Rarity = "Epic", Weight = 20, MinKg = 45.0, MaxKg = 150.0, BaseValue = 1280, Pearls = 48, Difficulty = 0.65, Color = Color3.fromRGB(124, 58, 237), AccentColor = Color3.fromRGB(249, 115, 22) },
	{ Id = "phoenix_koi", BiomeId = "volcanic_cove", NameFR = "Koï Phénix", NameEN = "Phoenix Koi", Rarity = "Legendary", Weight = 11, MinKg = 14.0, MaxKg = 42.0, BaseValue = 2650, Pearls = 95, Difficulty = 0.76, Color = Color3.fromRGB(251, 113, 133), AccentColor = Color3.fromRGB(250, 204, 21) },
	{ Id = "caldera_whale", BiomeId = "volcanic_cove", NameFR = "Baleine de Caldeira", NameEN = "Caldera Whale", Rarity = "Mythic", Weight = 5, MinKg = 180.0, MaxKg = 380.0, BaseValue = 5400, Pearls = 210, Difficulty = 0.84, Color = Color3.fromRGB(244, 63, 94), AccentColor = Color3.fromRGB(253, 186, 116) },

	-- === BIOME 4 : ABYSSAL TRENCH ===
	{ Id = "lantern_fish", BiomeId = "abyssal_trench", NameFR = "Poisson-Lanterne Néon", NameEN = "Neon Lanternfish", Rarity = "Rare", Weight = 36, MinKg = 5.0, MaxKg = 18.0, BaseValue = 1450, Pearls = 50, Difficulty = 0.56, Color = Color3.fromRGB(99, 102, 241), AccentColor = Color3.fromRGB(56, 189, 248) },
	{ Id = "abyss_angler", BiomeId = "abyssal_trench", NameFR = "Baudroie Abyssale", NameEN = "Abyssal Angler", Rarity = "Epic", Weight = 29, MinKg = 24.0, MaxKg = 85.0, BaseValue = 2600, Pearls = 90, Difficulty = 0.68, Color = Color3.fromRGB(168, 85, 247), AccentColor = Color3.fromRGB(74, 222, 128) },
	{ Id = "starlight_oarfish", BiomeId = "abyssal_trench", NameFR = "Régalec Stellaire", NameEN = "Starlight Oarfish", Rarity = "Legendary", Weight = 20, MinKg = 60.0, MaxKg = 190.0, BaseValue = 5200, Pearls = 180, Difficulty = 0.78, Color = Color3.fromRGB(250, 204, 21), AccentColor = Color3.fromRGB(192, 132, 252) },
	{ Id = "void_kraken", BiomeId = "abyssal_trench", NameFR = "Kraken du Néant", NameEN = "Void Kraken", Rarity = "Mythic", Weight = 12, MinKg = 140.0, MaxKg = 340.0, BaseValue = 11500, Pearls = 380, Difficulty = 0.86, Color = Color3.fromRGB(244, 63, 94), AccentColor = Color3.fromRGB(56, 189, 248) },
	{ Id = "astral_leviathan", BiomeId = "abyssal_trench", NameFR = "Léviathan Astral SECRET", NameEN = "SECRET Astral Leviathan", Rarity = "Secret", Weight = 3, MinKg = 260.0, MaxKg = 520.0, BaseValue = 28000, Pearls = 950, Difficulty = 0.92, Color = Color3.fromRGB(34, 211, 238), AccentColor = Color3.fromRGB(244, 63, 94) },
} :: { FishDef }

FishCatalog.BY_ID = {} :: { [string]: FishDef }
FishCatalog.BY_BIOME = {} :: { [string]: { FishDef } }
for _, f in ipairs(FishCatalog.LIST) do
	FishCatalog.BY_ID[f.Id] = f
	if not FishCatalog.BY_BIOME[f.BiomeId] then
		FishCatalog.BY_BIOME[f.BiomeId] = {}
	end
	table.insert(FishCatalog.BY_BIOME[f.BiomeId], f)
end

return FishCatalog
