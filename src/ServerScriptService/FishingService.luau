--!strict
-- ServerScriptService/FishingService.luau
-- Moteur serveur autoritaire de pêche (tirage poisson/poids/mutation, anti-cheat session) & Météo Dynamique.

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local MapBuilder = require(script.Parent.MapBuilder)

type PendingCatch = {
	FishId: string,
	BiomeId: string,
	WeightKg: number,
	Mutation: string,
	BaseValue: number,
	Pearls: number,
	StartedAt: number,
	BiteDelay: number,
	BobberPos: Vector3,
}

local FishingService = {}

local activeSessions: { [number]: PendingCatch } = {}
local currentWeather: GameConfig.WeatherDef = GameConfig.WEATHERS[1]
local weatherEndsAt = 0

function FishingService.GetWeather(): GameConfig.WeatherDef
	return currentWeather
end

function FishingService.GetWeatherPayload(): { [string]: any }
	return {
		Id = currentWeather.Id,
		NameFR = currentWeather.NameFR,
		NameEN = currentWeather.NameEN,
		Icon = currentWeather.Icon,
		LuckMult = currentWeather.LuckMult,
		ValueMult = currentWeather.ValueMult,
		Remaining = math.max(0, math.ceil(weatherEndsAt - os.clock())),
	}
end

local function pickWeightedWeather(): GameConfig.WeatherDef
	local total = 0
	for _, w in ipairs(GameConfig.WEATHERS) do
		total += w.Weight
	end
	local roll = math.random() * total
	local acc = 0
	for _, w in ipairs(GameConfig.WEATHERS) do
		acc += w.Weight
		if roll <= acc then
			return w
		end
	end
	return GameConfig.WEATHERS[1]
end

local function detectPlayerBiome(player: Player, d: DataManager.PlayerData): string
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local bestId = d.CurrentBiome
		local bestDist = math.huge
		for _, b in ipairs(GameConfig.BIOMES) do
			if d.UnlockedBiomes[b.Id] then
				local dist = (root.Position - b.Center).Magnitude
				if dist < bestDist then
					bestDist = dist
					bestId = b.Id
				end
			end
		end
		d.CurrentBiome = bestId
		return bestId
	end
	return d.CurrentBiome
end

local function rollFish(biomeId: string, totalLuck: number): FishCatalog.FishDef
	local pool = FishCatalog.BY_BIOME[biomeId] or FishCatalog.BY_BIOME.sunlit_pier
	local weighted: { { Fish: FishCatalog.FishDef, W: number } } = {}
	local total = 0

	for _, f in ipairs(pool) do
		local w = f.Weight
		if f.Rarity == "Rare" or f.Rarity == "Epic" or f.Rarity == "Legendary" or f.Rarity == "Mythic" or f.Rarity == "Secret" then
			w = w * totalLuck
		end
		total += w
		table.insert(weighted, { Fish = f, W = w })
	end

	local roll = math.random() * total
	local acc = 0
	for _, entry in ipairs(weighted) do
		acc += entry.W
		if roll <= acc then
			return entry.Fish
		end
	end
	return pool[1]
end

local function rollMutation(biomeId: string, baitBonus: number): string
	local r = math.random()
	local auroraChance = (if currentWeather.Id == "aurora" then 0.22 else 0.02) + baitBonus * 0.2
	local abyssChance = (if biomeId == "abyssal_trench" then 0.14 else 0.01) + baitBonus * 0.15
	local goldChance = (if currentWeather.Id == "golden_tide" then 0.18 else 0.05) + baitBonus * 0.25
	local shinyChance = 0.09 + baitBonus * 0.3

	if r < abyssChance then
		return "Abyssal"
	elseif r < abyssChance + auroraChance then
		return "Aurora"
	elseif r < abyssChance + auroraChance + goldChance then
		return "Golden"
	elseif r < abyssChance + auroraChance + goldChance + shinyChance then
		return "Shiny"
	end
	return "Normal"
end

function FishingService.StartCast(player: Player): (boolean, string, any?)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	if #d.Inventory >= GameConfig.MAX_INVENTORY then
		return false, "BagFull", nil
	end

	local biomeId = detectPlayerBiome(player, d)
	local rod = Gear.RODS_BY_ID[d.EquippedRod] or Gear.RODS[1]
	local baitDef: Gear.BaitDef? = nil
	if d.EquippedBait ~= "" and (d.Baits[d.EquippedBait] or 0) > 0 then
		baitDef = Gear.BAITS_BY_ID[d.EquippedBait]
		if baitDef then
			d.Baits[d.EquippedBait] -= 1
			if d.Baits[d.EquippedBait] <= 0 then
				d.Baits[d.EquippedBait] = 0
				d.EquippedBait = ""
			end
		end
	end

	local baitLuck = if baitDef then baitDef.LuckBonus else 0
	local baitSpeed = if baitDef then baitDef.BiteSpeedMult else 1.0
	local baitMut = if baitDef then baitDef.MutationBonus else 0

	local totalLuck = (rod.LuckMult + baitLuck) * currentWeather.LuckMult
	local fish = rollFish(biomeId, totalLuck)
	local mut = rollMutation(biomeId, baitMut)

	-- Poids aléatoire (légèrement biaisé vers la médiane, amplifié par la canne)
	local tRand = (math.random() + math.random()) * 0.5
	local kg = (fish.MinKg + (fish.MaxKg - fish.MinKg) * tRand) * rod.WeightBonus
	kg = math.floor(kg * 10 + 0.5) / 10

	local biteDelay = math.clamp((1.4 + math.random() * 1.4) / baitSpeed, 0.7, 3.0)

	-- Position visuelle du flotteur devant le joueur sur la surface de l'océan (Y = 3.2)
	local biomeDef = GameConfig.BIOMES_BY_ID[biomeId] or GameConfig.BIOMES[1]
	local bobberPos = biomeDef.DockEnd + Vector3.new((math.random() - 0.5) * 14, -2.8, -14 - math.random() * 10)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local ahead = root.Position + root.CFrame.LookVector * 18
		bobberPos = Vector3.new(ahead.X, 3.2, ahead.Z)
	end

	activeSessions[player.UserId] = {
		FishId = fish.Id,
		BiomeId = biomeId,
		WeightKg = kg,
		Mutation = mut,
		BaseValue = fish.BaseValue,
		Pearls = fish.Pearls,
		StartedAt = os.clock(),
		BiteDelay = biteDelay,
		BobberPos = bobberPos,
	}

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)

	Remotes.Get().EffectBroadcast:FireAllClients("CastSplash", {
		PlayerUserId = player.UserId,
		Position = bobberPos,
	})

	return true, "CastStarted", {
		FishId = fish.Id,
		Rarity = fish.Rarity,
		Difficulty = fish.Difficulty,
		BiteDelay = biteDelay,
		ControlSize = rod.ControlSize,
		ReelSpeed = rod.ReelSpeed,
		BobberPos = bobberPos,
	}
end

function FishingService.CompleteCatch(player: Player, success: boolean, isPerfect: boolean): (boolean, string, any?)
	local session = activeSessions[player.UserId]
	activeSessions[player.UserId] = nil
	if not session then
		return false, "NoSession", nil
	end
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end

	if not success then
		return true, "Escaped", nil
	end

	-- Anti-cheat : vérifie qu'au moins le temps de morsure s'est écoulé
	local elapsed = os.clock() - session.StartedAt
	if elapsed < (session.BiteDelay * 0.7) then
		return false, "TooFast", nil
	end

	local perfectMult = if isPerfect then GameConfig.PERFECT_CATCH_MULT else 1.0
	local mutDef = GameConfig.MUTATIONS[session.Mutation] or GameConfig.MUTATIONS.Normal
	local bestiaryMult = 1 + DataManager.GetBestiaryValueBonus(d)
	local finalKg = math.floor(session.WeightKg * (if isPerfect then 1.2 else 1.0) * 10 + 0.5) / 10
	local finalValue = math.max(5, math.floor(session.BaseValue * mutDef.ValueMult * currentWeather.ValueMult * bestiaryMult * perfectMult))
	local earnedPearls = math.max(1, math.floor(session.Pearls * (if isPerfect then 1.5 else 1.0)))

	local caught: DataManager.CaughtFish = {
		Uid = HttpService:GenerateGUID(false),
		FishId = session.FishId,
		WeightKg = finalKg,
		Mutation = session.Mutation,
		ValueCoins = finalValue,
		Favorite = false,
	}
	table.insert(d.Inventory, caught)
	d.Pearls += earnedPearls
	d.TotalCaught += 1
	if isPerfect then
		d.PerfectCatches += 1
	end

	local prevBest = d.Bestiary[session.FishId] or 0
	local isNewRecord = finalKg > prevBest
	if isNewRecord then
		d.Bestiary[session.FishId] = finalKg
	end
	if finalKg > d.BiggestCatchKg then
		d.BiggestCatchKg = finalKg
	end

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)

	local fishDef = FishCatalog.BY_ID[session.FishId]
	Remotes.Get().EffectBroadcast:FireAllClients("FishCaught", {
		PlayerUserId = player.UserId,
		Position = session.BobberPos,
		Rarity = if fishDef then fishDef.Rarity else "Common",
		Color = if fishDef then fishDef.Color else Color3.fromRGB(56, 189, 248),
	})

	return true, "Caught", {
		Fish = caught,
		PearlsEarned = earnedPearls,
		IsPerfect = isPerfect,
		IsNewRecord = isNewRecord,
	}
end

function FishingService.CleanupPlayer(player: Player)
	activeSessions[player.UserId] = nil
end

function FishingService.Init()
	weatherEndsAt = os.clock() + GameConfig.WEATHER_DURATION
	MapBuilder.ApplyWeather(currentWeather)

	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.clock()
			if now >= weatherEndsAt then
				currentWeather = pickWeightedWeather()
				weatherEndsAt = now + GameConfig.WEATHER_DURATION
				MapBuilder.ApplyWeather(currentWeather)
				Remotes.Get().EffectBroadcast:FireAllClients("WeatherChanged", FishingService.GetWeatherPayload())
			end
			Remotes.Get().WeatherSync:FireAllClients(FishingService.GetWeatherPayload())
		end
	end)
end

return FishingService
