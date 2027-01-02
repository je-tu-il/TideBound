--!strict
-- ServerScriptService/SelfTest.luau
-- Verifications techniques serveur au demarrage :
-- carte (3 iles, panneau 3D, autel renaissance), 36+ poissons, 9 cannes, appats,
-- enchantements (somme = 100%) et tests unitaires sur ProgressionLogic.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local ProgressionLogic = require(ReplicatedStorage.Modules.ProgressionLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

local SelfTest = {}

function SelfTest.Run(): boolean
	local passed = 0
	local total = 0
	local function check(name: string, cond: boolean)
		total += 1
		if cond then
			passed += 1
		else
			warn("[TideBound SelfTest] FAIL: " .. name)
		end
	end

	-- 1. Remotes & Carte (3 iles + stations + panneau 3D + autel)
	local r = Remotes.Get()
	check("RemotesReady", r.StateSync ~= nil and r.EffectBroadcast ~= nil and r.ActionRequest ~= nil)

	local mapFolder = Workspace:FindFirstChild("Map")
	local stations = if mapFolder then mapFolder:FindFirstChild("Stations") else nil
	check("MapAndStationsReady", mapFolder ~= nil and stations ~= nil)
	check(
		"BayStationsAnd3DBoardPresent",
		stations ~= nil
			and stations:FindFirstChild("FishHutStation") ~= nil
			and stations:FindFirstChild("RodStallStation") ~= nil
			and stations:FindFirstChild("BoatFerryStation") ~= nil
			and stations:FindFirstChild("LeaderboardBoardStation") ~= nil
	)
	check(
		"AbyssIslandAndRebirthAltarPresent",
		mapFolder ~= nil
			and mapFolder:FindFirstChild("Island_abyss_trench") ~= nil
			and stations ~= nil
			and stations:FindFirstChild("RebirthAltarStation") ~= nil
	)

	-- 2. Contenu (3 iles, >= 36 poissons dont les 12 originaux, 9 cannes, 4 appats, 6 enchantements = 100%)
	check("ThreeBiomesConfigured", #GameConfig.BIOMES == 3 and GameConfig.BIOMES_BY_ID.abyss_trench ~= nil)
	check(
		"ThirtySixPlusFishTwelvePerBiome",
		#FishCatalog.LIST >= 36
			and #FishCatalog.BY_BIOME.sunlit_bay == 12
			and #FishCatalog.BY_BIOME.coral_lagoon == 12
			and #FishCatalog.BY_BIOME.abyss_trench == 12
			and FishCatalog.BY_ID.sardine ~= nil
			and FishCatalog.BY_ID.emperor_koi ~= nil
			and FishCatalog.BY_ID.tide_leviathan ~= nil
	)
	check("NineRodsWithMonotonicLuck", #Gear.RODS == 9 and Gear.RODS[9].LuckMult > Gear.RODS[4].LuckMult)
	check("FourBaitsConfigured", #Gear.BAITS == 4)

	local enchSum = 0
	for _, e in ipairs(Gear.ENCHANTS) do
		enchSum += e.ChancePct
	end
	check("EnchantsSumTo100Pct", #Gear.ENCHANTS == 6 and enchSum == 100)
	check(
		"EnchantRollBoundariesValid",
		ProgressionLogic.RollEnchant(0) ~= nil
			and ProgressionLogic.RollEnchant(50) ~= nil
			and ProgressionLogic.RollEnchant(99.9) ~= nil
	)

	-- 3. Logique pure : mutations cumulees a la taille
	local vNormal = ProgressionLogic.ComputeFishValue({
		BaseValue = 100,
		WeightKg = 5,
		MinKg = 2,
		MaxKg = 10,
		MutationId = "Normal",
	})
	local vAbyssal = ProgressionLogic.ComputeFishValue({
		BaseValue = 100,
		WeightKg = 5,
		MinKg = 2,
		MaxKg = 10,
		MutationId = "Abyssal",
	})
	local vBigger = ProgressionLogic.ComputeFishValue({
		BaseValue = 100,
		WeightKg = 10,
		MinKg = 2,
		MaxKg = 10,
		MutationId = "Normal",
	})
	check("MutationAndWeightValueScaling", math.abs(vAbyssal / vNormal - 40) < 0.5 and vBigger > vNormal)

	-- 4. Logique pure : 3 quetes du jour distinctes parmi 12
	local dq = ProgressionLogic.GenerateDailyQuests(20800)
	check("DailyQuestsThreeDistinct", #dq == 3 and dq[1].Id ~= dq[2].Id and dq[2].Id ~= dq[3].Id and dq[1].Id ~= dq[3].Id)

	-- 5. Logique pure : commandes du marchand (2 distinctes, favori refuse)
	local orders = ProgressionLogic.GenerateMerchantOrders(1234)
	check("MerchantOrdersTwoDistinct", #orders == 2 and orders[1].Id ~= orders[2].Id)
	local heavyOrd: ProgressionLogic.MerchantOrder = {
		Id = "test_ord",
		TitleFR = "8 kg+",
		DescFR = "",
		Kind = "MinKg",
		MinKg = 8,
		BonusCoins = 100,
		ValueMult = 2.0,
		RewardBaitId = "worm_bait",
		RewardBaitQty = 1,
	}
	local sardine = FishCatalog.BY_ID.sardine
	check(
		"MerchantOrderMatchingAndFavoriteGuard",
		ProgressionLogic.DoesFishMatchOrder({ WeightKg = 9, Favorite = false, Mutation = "Normal" }, sardine, heavyOrd) == true
			and ProgressionLogic.DoesFishMatchOrder({ WeightKg = 9, Favorite = true, Mutation = "Normal" }, sardine, heavyOrd) == false
			and ProgressionLogic.DoesFishMatchOrder({ WeightKg = 5, Favorite = false, Mutation = "Normal" }, sardine, heavyOrd) == false
	)

	-- 6. Logique pure : Aquarium hors ligne strictement plafonne a 4 heures (14400 s)
	local aqSlots = { { ValueCoins = 200 }, { ValueCoins = 500 } }
	local p4h, cap4h = ProgressionLogic.ComputeAquariumPending(aqSlots, 10000, 10000 + 4 * 3600)
	local p8h, cap8h = ProgressionLogic.ComputeAquariumPending(aqSlots, 10000, 10000 + 8 * 3600)
	check("AquariumOfflineCap4Hours", p4h > 0 and p4h == p8h and cap4h == 14400 and cap8h == 14400)

	-- 7. Logique pure : Renaissance & score normalise de tournoi
	local canR0 = ProgressionLogic.CanRebirth(1000, 12, 0)
	local canR1 = ProgressionLogic.CanRebirth(4000, 12, 0)
	check(
		"RebirthLogicAndMultipliers",
		not canR0
			and canR1
			and ProgressionLogic.GetRebirthValueMult(1) > 1.0
			and ProgressionLogic.GetRebirthCoinCost(1) > ProgressionLogic.GetRebirthCoinCost(0)
	)
	local tPtsSmallRod = ProgressionLogic.ComputeTournamentCatchPoints("heaviest", nil, sardine, 1.8, "Normal", 1.0, false)
	local tPtsBigRod = ProgressionLogic.ComputeTournamentCatchPoints("heaviest", nil, sardine, 3.6, "Normal", 2.0, false)
	check("TournamentNormalizedScoreFair", math.abs(tPtsSmallRod - tPtsBigRod) <= 2)

	-- 8. Logique pure : Classement complete par rivaux IA etiquetes + Prochain a battre
	local top10, nextTarget = ProgressionLogic.BuildLeaderboardWithAI(
		{ { UserId = 42, Name = "JoueurTest", Score = 500 } },
		"AllTimeBestValue",
		42,
		500
	)
	local allAILabeled = true
	for _, row in ipairs(top10) do
		if row.IsAI and not string.find(row.Name, "%(IA%)") then
			allAILabeled = false
			break
		end
	end
	check(
		"LeaderboardAIFillLabeledAndNextToBeat",
		#top10 == 10 and allAILabeled and nextTarget ~= nil and nextTarget.Score > 500 and nextTarget.Delta == (nextTarget.Score - 500)
	)

	print(string.format("[TideBound SelfTest] %s (%d/%d checks)", if passed == total then "PASS" else "PARTIAL", passed, total))
	return passed == total
end

return SelfTest
