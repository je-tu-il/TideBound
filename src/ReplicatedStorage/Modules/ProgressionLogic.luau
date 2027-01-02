--!strict
-- ReplicatedStorage/Modules/ProgressionLogic.luau
-- Logique pure testable (sans dependance Roblox DataStore/Workspace) :
-- valeurs & mutations, tirage d'enchantements, quetes du jour (3/12),
-- commandes du marchand (10 min), aquarium hors-ligne (plafond 4h),
-- renaissance, score normalise de tournoi et fusion classements + rivaux IA.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FishCatalog = require(ConfigFolder:WaitForChild("FishCatalog"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))

export type MerchantOrder = {
	Id: string,
	TitleFR: string,
	DescFR: string,
	Kind: "MinKg" | "MinRarity" | "Mutated" | "Biome",
	MinKg: number?,
	MinRarityOrder: number?,
	BiomeId: string?,
	BonusCoins: number,
	ValueMult: number,
	RewardBaitId: string,
	RewardBaitQty: number,
}

export type LeaderboardRow = {
	Rank: number,
	UserId: number,
	Name: string,
	Score: number,
	IsAI: boolean,
}

export type NextToBeatInfo = {
	Name: string,
	Score: number,
	Delta: number,
	IsAI: boolean,
}

local ProgressionLogic = {}

local RARITY_ORDER: { [string]: number } = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
}

-- === JOUR SERVEUR & FENETRE COMMANDES ===
function ProgressionLogic.GetDayKey(nowUnix: number?): number
	local ts = nowUnix or os.time()
	return math.floor(ts // 86400)
end

function ProgressionLogic.GetOrderWindowKey(nowUnix: number?): number
	local ts = nowUnix or os.time()
	return math.floor(ts // GameConfig.MERCHANT_ORDER_INTERVAL)
end

function ProgressionLogic.GetSecondsUntilNextOrderWindow(nowUnix: number?): number
	local ts = nowUnix or os.time()
	local rem = GameConfig.MERCHANT_ORDER_INTERVAL - (ts % GameConfig.MERCHANT_ORDER_INTERVAL)
	return math.max(1, math.floor(rem))
end

-- === CAPACITE DU SAC & TALENTS ===
function ProgressionLogic.GetBagCapacity(talents: { [string]: number }?): number
	local lvl = if talents and typeof(talents.bag_space) == "number" then math.clamp(math.floor(talents.bag_space), 0, 3) else 0
	return GameConfig.MAX_INVENTORY + lvl * 20
end

function ProgressionLogic.GetHookSpeedMult(talents: { [string]: number }?): number
	local lvl = if talents and typeof(talents.hook_speed) == "number" then math.clamp(math.floor(talents.hook_speed), 0, 3) else 0
	return 1 + lvl * 0.20
end

function ProgressionLogic.GetTalentLuckMult(talents: { [string]: number }?): number
	local lvl = if talents and typeof(talents.tide_luck) == "number" then math.clamp(math.floor(talents.tide_luck), 0, 3) else 0
	return 1 + lvl * 0.25
end

-- === RENAISSANCE « NOUVELLE MAREE » ===
function ProgressionLogic.GetRebirthCoinCost(rebirthCount: number): number
	local r = math.max(0, math.floor(rebirthCount))
	return math.floor(GameConfig.REBIRTH.BaseCoinCost * (2 ^ r))
end

function ProgressionLogic.GetRebirthValueMult(rebirthCount: number): number
	local r = math.max(0, math.floor(rebirthCount))
	return 1 + r * GameConfig.REBIRTH.ValueBonusPerRebirth
end

function ProgressionLogic.GetRebirthLuckMult(rebirthCount: number): number
	local r = math.max(0, math.floor(rebirthCount))
	return 1 + r * GameConfig.REBIRTH.LuckBonusPerRebirth
end

function ProgressionLogic.CanRebirth(coins: number, bestiaryCount: number, rebirthCount: number): (boolean, number, number)
	local cost = ProgressionLogic.GetRebirthCoinCost(rebirthCount)
	local minSpecies = GameConfig.REBIRTH.MinBestiarySpecies
	return coins >= cost and bestiaryCount >= minSpecies, cost, minSpecies
end

-- === MUTATIONS & VALEUR FINALE CUMULEE A LA TAILLE ===
function ProgressionLogic.RollMutation(
	mutationMult: number,
	biomeId: string,
	weatherId: string,
	inSchool: boolean,
	abyssalAnywhere: boolean,
	rollFn: (() -> number)?
): string
	local rand = rollFn or math.random
	local mult = math.max(0.5, mutationMult)
	if inSchool then
		mult = mult * 1.5
	end

	-- Abyssal (x40) : disponible dans les Abysses, pendant Nuit Etoilee, ou avec le Trident
	local canAbyssal = biomeId == "abyss_trench" or weatherId == "StarryNight" or abyssalAnywhere
	if canAbyssal then
		local abChance = GameConfig.MUTATIONS_BY_ID.Abyssal.BaseChance * mult
		if biomeId == "abyss_trench" then
			abChance = abChance * 2.2
		end
		if rand() < math.min(0.18, abChance) then
			return "Abyssal"
		end
	end

	-- Arc-en-ciel (x15)
	local rbChance = GameConfig.MUTATIONS_BY_ID.Rainbow.BaseChance * mult
	if rand() < math.min(0.28, rbChance) then
		return "Rainbow"
	end

	-- Dore (x5)
	local gChance = GameConfig.MUTATIONS_BY_ID.Golden.BaseChance * mult
	if rand() < math.min(0.42, gChance) then
		return "Golden"
	end

	-- Brillant (x2)
	local sChance = GameConfig.MUTATIONS_BY_ID.Shiny.BaseChance * mult
	if rand() < math.min(0.65, sChance) then
		return "Shiny"
	end

	return "Normal"
end

function ProgressionLogic.ComputeFishValue(params: {
	BaseValue: number,
	WeightKg: number,
	MinKg: number,
	MaxKg: number,
	MutationId: string?,
	BestiaryValueBonus: number?,
	RebirthCount: number?,
	RodValueBonus: number?,
	EnchantValueBonus: number?,
}): number
	local mutDef = GameConfig.MUTATIONS_BY_ID[params.MutationId or "Normal"] or GameConfig.MUTATIONS_BY_ID.Normal
	local span = math.max(0.1, params.MaxKg - params.MinKg)
	local weightRatio = math.clamp((params.WeightKg - params.MinKg) / span, 0, 2.0)
	local weightMult = 0.85 + weightRatio * 0.45

	local bestiaryMult = 1 + math.max(0, params.BestiaryValueBonus or 0)
	local rebirthMult = ProgressionLogic.GetRebirthValueMult(params.RebirthCount or 0)
	local gearMult = 1 + math.max(0, params.RodValueBonus or 0) + math.max(0, params.EnchantValueBonus or 0)

	local raw = params.BaseValue * weightMult * mutDef.Multiplier * bestiaryMult * rebirthMult * gearMult
	return math.max(10, math.floor(raw + 0.5))
end

-- === TIRAGE D'ENCHANTEMENT (respecte exactement les % affiches) ===
function ProgressionLogic.RollEnchant(rollPct0to100: number?): Gear.EnchantDef
	local r = if rollPct0to100 ~= nil then math.clamp(rollPct0to100, 0, 99.9999) else (math.random() * 100)
	local acc = 0
	for _, ench in ipairs(Gear.ENCHANTS) do
		acc += ench.ChancePct
		if r < acc then
			return ench
		end
	end
	return Gear.ENCHANTS[#Gear.ENCHANTS]
end

-- === 3 QUETES DU JOUR PARMI 12 (deterministe par jour UTC) ===
function ProgressionLogic.GenerateDailyQuests(dayKey: number): { GameConfig.DailyQuestTemplate }
	local pool = GameConfig.DAILY_QUEST_POOL
	local indices: { number } = {}
	for i = 1, #pool do
		table.insert(indices, i)
	end

	-- Melange deterministe LCG base sur dayKey
	local seed = math.max(1, (dayKey * 48271 + 12345) % 2147483647)
	local function nextInt(maxVal: number): number
		seed = (seed * 48271) % 2147483647
		return math.floor(seed / 2147483647 * maxVal) + 1
	end

	for i = #indices, 2, -1 do
		local j = nextInt(i)
		indices[i], indices[j] = indices[j], indices[i]
	end

	local chosen: { GameConfig.DailyQuestTemplate } = {}
	for k = 1, math.min(3, #indices) do
		table.insert(chosen, pool[indices[k]])
	end
	return chosen
end

-- === COMMANDES DU MARCHAND (2 commandes renouvelees toutes les 10 minutes) ===
local ORDER_TEMPLATES: { MerchantOrder } = {
	{
		Id = "ord_heavy_8",
		TitleFR = "Gros poisson (8 kg+)",
		DescFR = "Livre un poisson pesant au moins 8 kg.",
		Kind = "MinKg",
		MinKg = 8,
		BonusCoins = 120,
		ValueMult = 2.0,
		RewardBaitId = "shrimp_bait",
		RewardBaitQty = 2,
	},
	{
		Id = "ord_heavy_20",
		TitleFR = "Prise massive (20 kg+)",
		DescFR = "Livre un poisson pesant au moins 20 kg.",
		Kind = "MinKg",
		MinKg = 20,
		BonusCoins = 260,
		ValueMult = 2.2,
		RewardBaitId = "glow_lure",
		RewardBaitQty = 2,
	},
	{
		Id = "ord_rare_plus",
		TitleFR = "Spécimen Rare+",
		DescFR = "Livre un poisson de rareté Rare ou supérieure.",
		Kind = "MinRarity",
		MinRarityOrder = 3,
		BonusCoins = 180,
		ValueMult = 2.1,
		RewardBaitId = "shrimp_bait",
		RewardBaitQty = 3,
	},
	{
		Id = "ord_epic_plus",
		TitleFR = "Trésor Épique+",
		DescFR = "Livre un poisson Épique, Légendaire ou Mythique.",
		Kind = "MinRarity",
		MinRarityOrder = 4,
		BonusCoins = 380,
		ValueMult = 2.3,
		RewardBaitId = "kraken_chum",
		RewardBaitQty = 2,
	},
	{
		Id = "ord_mutated",
		TitleFR = "Poisson Muté",
		DescFR = "Livre n'importe quel poisson avec une mutation.",
		Kind = "Mutated",
		BonusCoins = 220,
		ValueMult = 2.2,
		RewardBaitId = "glow_lure",
		RewardBaitQty = 2,
	},
	{
		Id = "ord_bay_4",
		TitleFR = "Spécialité de la Baie (4 kg+)",
		DescFR = "Livre un poisson de la Baie Ensoleillée >= 4 kg.",
		Kind = "Biome",
		BiomeId = "sunlit_bay",
		MinKg = 4,
		BonusCoins = 140,
		ValueMult = 2.2,
		RewardBaitId = "worm_bait",
		RewardBaitQty = 4,
	},
	{
		Id = "ord_lagoon",
		TitleFR = "Prise du Lagon",
		DescFR = "Livre un poisson pêché au Lagon de Corail.",
		Kind = "Biome",
		BiomeId = "coral_lagoon",
		MinKg = 3,
		BonusCoins = 200,
		ValueMult = 2.1,
		RewardBaitId = "shrimp_bait",
		RewardBaitQty = 3,
	},
	{
		Id = "ord_abyss",
		TitleFR = "Relique des Abysses",
		DescFR = "Livre un poisson pêché dans les Abysses.",
		Kind = "Biome",
		BiomeId = "abyss_trench",
		MinKg = 6,
		BonusCoins = 420,
		ValueMult = 2.3,
		RewardBaitId = "kraken_chum",
		RewardBaitQty = 2,
	},
}

function ProgressionLogic.GenerateMerchantOrders(windowKey: number): { MerchantOrder }
	local idx1 = (windowKey % #ORDER_TEMPLATES) + 1
	local idx2 = ((windowKey * 3 + 2) % #ORDER_TEMPLATES) + 1
	if idx2 == idx1 then
		idx2 = (idx1 % #ORDER_TEMPLATES) + 1
	end
	return { ORDER_TEMPLATES[idx1], ORDER_TEMPLATES[idx2] }
end

function ProgressionLogic.DoesFishMatchOrder(fishItem: any, fishDef: FishCatalog.FishDef?, order: MerchantOrder): boolean
	if typeof(fishItem) ~= "table" or not fishDef or fishItem.Favorite then
		return false
	end
	local kg = if typeof(fishItem.WeightKg) == "number" then fishItem.WeightKg else 0
	if order.Kind == "MinKg" then
		return kg >= (order.MinKg or 0)
	elseif order.Kind == "MinRarity" then
		local rOrd = RARITY_ORDER[fishDef.Rarity] or 1
		return rOrd >= (order.MinRarityOrder or 3)
	elseif order.Kind == "Mutated" then
		local m = fishItem.Mutation
		return typeof(m) == "string" and m ~= "" and m ~= "Normal"
	elseif order.Kind == "Biome" then
		return fishDef.BiomeId == order.BiomeId and kg >= (order.MinKg or 0)
	end
	return false
end

-- === AQUARIUM (6 poissons, gains hors ligne plafonnes a 4 heures exactes) ===
function ProgressionLogic.ComputeAquariumHourlyRate(aquariumSlots: { any }): number
	local totalPerHour = 0
	for _, fish in ipairs(aquariumSlots) do
		if typeof(fish) == "table" and typeof(fish.ValueCoins) == "number" then
			local perFish = math.max(
				GameConfig.AQUARIUM.MinCoinsPerHourPerFish,
				math.floor(fish.ValueCoins * GameConfig.AQUARIUM.HourlyValueRate + 0.5)
			)
			totalPerHour += perFish
		end
	end
	return totalPerHour
end

function ProgressionLogic.ComputeAquariumPending(
	aquariumSlots: { any },
	lastCollectAt: number,
	nowUnix: number?
): (number, number, number)
	local now = nowUnix or os.time()
	local hourly = ProgressionLogic.ComputeAquariumHourlyRate(aquariumSlots)
	if #aquariumSlots == 0 or hourly <= 0 then
		return 0, 0, hourly
	end
	local elapsed = math.max(0, now - lastCollectAt)
	local capped = math.min(elapsed, GameConfig.AQUARIUM.OfflineCapSeconds)
	local pending = math.floor(hourly * (capped / 3600))
	return pending, capped, hourly
end

-- === SCORE NORMALISE DE TOURNOI (la canne ne fait pas tout) ===
function ProgressionLogic.ComputeTournamentCatchPoints(
	themeId: string,
	targetSpeciesId: string?,
	fishDef: FishCatalog.FishDef,
	weightKg: number,
	mutationId: string,
	rodWeightBonus: number,
	inSchool: boolean
): number
	-- Normalise le poids en retirant l'avantage brut de la canne
	local normWeight = weightKg / math.max(1, rodWeightBonus)
	local span = math.max(0.1, fishDef.MaxKg - fishDef.MinKg)
	local sizeRatio = math.clamp((normWeight - fishDef.MinKg) / span, 0, 1.45)

	if themeId == "heaviest" then
		-- 50 a 210 pts bases sur le % de la taille max de l'espece + petit bonus rarete
		local rarityPts = (RARITY_ORDER[fishDef.Rarity] or 1) * 14
		return math.floor(50 + sizeRatio * 140 + rarityPts + 0.5)
	elseif themeId == "most_catches" then
		-- 100 pts par prise (+25 dans un banc)
		return if inSchool then 125 else 100
	elseif themeId == "highest_value" then
		local rarityScore = FishCatalog.RARITY_SCORE[fishDef.Rarity] or 10
		local mutBonus: { [string]: number } = {
			Normal = 1.0,
			Shiny = 1.6,
			Golden = 2.3,
			Rainbow = 3.2,
			Abyssal = 4.5,
		}
		local m = mutBonus[mutationId] or 1.0
		return math.floor(rarityScore * m * (0.85 + sizeRatio * 0.45) + 0.5)
	elseif themeId == "target_species" then
		if targetSpeciesId and fishDef.Id == targetSpeciesId then
			return math.floor(220 + sizeRatio * 100 + 0.5)
		end
		return 35
	end
	return 50
end

-- === RIVAUX IA FIXES POUR CLASSEMENTS (etiquetes "IA", jamais ecrits en DataStore) ===
local AI_LEADERBOARD_SEEDS: { [string]: { { Name: string, Score: number } } } = {
	DailyHeaviest = {
		{ Name = "Mousse Léo (IA)", Score = 65 }, -- 6.5 kg (stocke en dixiemes de kg)
		{ Name = "Clémence (IA)", Score = 142 }, -- 14.2 kg
		{ Name = "Matelot Tom (IA)", Score = 285 }, -- 28.5 kg
		{ Name = "Coralie (IA)", Score = 490 }, -- 49.0 kg
		{ Name = "Capitaine Orso (IA)", Score = 780 }, -- 78.0 kg
		{ Name = "Nérée (IA)", Score = 1180 }, -- 118.0 kg
		{ Name = "Barbe-Azur (IA)", Score = 1650 }, -- 165.0 kg
		{ Name = "Sirène Lyra (IA)", Score = 2240 }, -- 224.0 kg
		{ Name = "Amiral Kael (IA)", Score = 3100 }, -- 310.0 kg
		{ Name = "Gardien Abyss (IA)", Score = 4400 }, -- 440.0 kg
	},
	AllTimeBestValue = {
		{ Name = "Mousse Léo (IA)", Score = 180 },
		{ Name = "Clémence (IA)", Score = 460 },
		{ Name = "Matelot Tom (IA)", Score = 1200 },
		{ Name = "Coralie (IA)", Score = 3200 },
		{ Name = "Capitaine Orso (IA)", Score = 7800 },
		{ Name = "Nérée (IA)", Score = 18500 },
		{ Name = "Barbe-Azur (IA)", Score = 42000 },
		{ Name = "Sirène Lyra (IA)", Score = 95000 },
		{ Name = "Amiral Kael (IA)", Score = 210000 },
		{ Name = "Gardien Abyss (IA)", Score = 480000 },
	},
	AllTimeBestiary = {
		{ Name = "Mousse Léo (IA)", Score = 3 },
		{ Name = "Clémence (IA)", Score = 6 },
		{ Name = "Matelot Tom (IA)", Score = 10 },
		{ Name = "Coralie (IA)", Score = 14 },
		{ Name = "Capitaine Orso (IA)", Score = 18 },
		{ Name = "Nérée (IA)", Score = 22 },
		{ Name = "Barbe-Azur (IA)", Score = 26 },
		{ Name = "Sirène Lyra (IA)", Score = 30 },
		{ Name = "Amiral Kael (IA)", Score = 33 },
		{ Name = "Gardien Abyss (IA)", Score = 36 },
	},
}

function ProgressionLogic.BuildLeaderboardWithAI(
	realEntries: { { UserId: number, Name: string, Score: number } },
	category: string,
	playerUserId: number?,
	playerScore: number?
): ({ LeaderboardRow }, NextToBeatInfo?)
	local combined: { LeaderboardRow } = {}
	local realCount = 0

	for _, e in ipairs(realEntries) do
		if typeof(e.Score) == "number" and e.Score > 0 then
			realCount += 1
			table.insert(combined, {
				Rank = 0,
				UserId = e.UserId,
				Name = e.Name,
				Score = e.Score,
				IsAI = false,
			})
		end
	end

	-- Complete jusqu'a 10 entrees avec des rivaux IA clairement etiquetes "(IA)"
	local aiList = AI_LEADERBOARD_SEEDS[category] or AI_LEADERBOARD_SEEDS.AllTimeBestValue
	local need = math.max(0, 10 - realCount)
	if need > 0 then
		-- Prend un echantillon bien echelonne du debutant a l'expert
		for i = 1, math.min(need, #aiList) do
			local ai = aiList[i]
			table.insert(combined, {
				Rank = 0,
				UserId = -i,
				Name = ai.Name,
				Score = ai.Score,
				IsAI = true,
			})
		end
	end

	table.sort(combined, function(a, b)
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return a.Name < b.Name
	end)

	local top10: { LeaderboardRow } = {}
	for i = 1, math.min(10, #combined) do
		local row = combined[i]
		row.Rank = i
		table.insert(top10, row)
	end

	-- Prochain rival a battre au-dessus du score du joueur
	local myScore = playerScore or 0
	local nextTarget: NextToBeatInfo? = nil
	for i = #combined, 1, -1 do
		local row = combined[i]
		if row.UserId ~= playerUserId and row.Score > myScore then
			nextTarget = {
				Name = row.Name,
				Score = row.Score,
				Delta = row.Score - myScore,
				IsAI = row.IsAI,
			}
			break
		end
	end

	return top10, nextTarget
end

return ProgressionLogic
