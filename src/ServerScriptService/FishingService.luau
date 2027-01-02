--!strict
-- ServerScriptService/FishingService.luau
-- Moteur serveur autoritaire de peche complet :
-- 37 especes par ile/meteo/jour-nuit, mutations (x2/x5/x15/x40), capacites de cannes,
-- appats (consommation, conservation, trouvaille aleatoire), enchantements, talents Perles,
-- bancs de poissons, combat multi-phases du Leviathan, annonces rares, quetes du jour,
-- tournoi normalise et mise a jour classements.

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local ProgressionLogic = require(ReplicatedStorage.Modules.ProgressionLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local WorldEventsService = require(script.Parent.WorldEventsService)
local TournamentService = require(script.Parent.TournamentService)
local LeaderboardService = require(script.Parent.LeaderboardService)

type PendingCatch = {
	FishId: string,
	BiomeId: string,
	WeightKg: number,
	BaseValue: number,
	Mutation: string,
	StartedAt: number,
	BiteDelay: number,
	BobberPos: Vector3,
	IsTutorial: boolean,
	InSchool: boolean,
	NearLeviathan: boolean,
	UsedBaitId: string,
	WeatherId: string,
	RodId: string,
}

local FishingService = {}

local activeSessions: { [number]: PendingCatch } = {}
local lastCastAt: { [number]: number } = {}

local CAST_COOLDOWN = 0.85

local function detectPlayerBiome(player: Player, d: DataManager.PlayerData): (string, Vector3?)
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
		return bestId, root.Position
	end
	return d.CurrentBiome, nil
end

local function buildWaterRaycastParams(): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	local excluded: { Instance } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(excluded, p.Character)
		end
	end
	params.FilterDescendantsInstances = excluded
	return params
end

local function isPointOverDryTerrace(pos: Vector3, biome: GameConfig.BiomeDef): boolean
	local dx = pos.X - biome.Center.X
	local dz = pos.Z - biome.Center.Z
	return dz > -16 and dz < 52 and math.abs(dx) < 42
end

local function isPointInOpenWater(pos: Vector3, biome: GameConfig.BiomeDef, rayParams: RaycastParams): boolean
	local origin = Vector3.new(pos.X, 26, pos.Z)
	local result = Workspace:Raycast(origin, Vector3.new(0, -36, 0), rayParams)
	if result then
		return result.Instance == Workspace.Terrain and result.Material == Enum.Material.Water
	end
	return not isPointOverDryTerrace(pos, biome)
end

local function isNearWaterEdge(rootPos: Vector3, biome: GameConfig.BiomeDef, rayParams: RaycastParams): boolean
	local dxDock = math.abs(rootPos.X - biome.DockStart.X)
	if dxDock <= 10 and rootPos.Z <= biome.DockStart.Z - 4 and rootPos.Z >= biome.DockEnd.Z - 8 then
		return true
	end
	if isPointInOpenWater(rootPos, biome, rayParams) then
		return true
	end
	for _, radius in ipairs({ 8, 14, 18 }) do
		for i = 0, 7 do
			local ang = math.rad(i * 45)
			local probe = Vector3.new(rootPos.X + math.cos(ang) * radius, 0, rootPos.Z + math.sin(ang) * radius)
			if isPointInOpenWater(probe, biome, rayParams) then
				return true
			end
		end
	end
	return false
end

local function isPathBlocked(fromPos: Vector3, toPos: Vector3, rayParams: RaycastParams): boolean
	local startP = Vector3.new(fromPos.X, fromPos.Y + 1.8, fromPos.Z)
	local endP = Vector3.new(toPos.X, fromPos.Y + 1.2, toPos.Z)
	local delta = endP - startP
	if delta.Magnitude < 2 then
		return false
	end
	local hit = Workspace:Raycast(startP, delta, rayParams)
	if hit and hit.Instance ~= Workspace.Terrain then
		return true
	end
	return false
end

local function computeWaterLandingPos(
	player: Player,
	biome: GameConfig.BiomeDef,
	castPower: number,
	rawAimDir: any
): (boolean, Vector3, Vector3)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	local castDist = 14 + math.clamp(castPower, 0.1, 1.0) * 24

	if not root or not root:IsA("BasePart") then
		local fallback = biome.DockEnd + biome.DockDir * castDist
		return true, Vector3.new(fallback.X, GameConfig.WATER_SURFACE_Y + 0.15, fallback.Z), biome.DockDir
	end

	local distToPier = (root.Position - biome.DockEnd).Magnitude
	local distToCenter = (root.Position - biome.Center).Magnitude
	if distToPier > 115 and distToCenter > 115 then
		return false, Vector3.zero, Vector3.zero
	end

	local rayParams = buildWaterRaycastParams()
	if not isNearWaterEdge(root.Position, biome, rayParams) then
		return false, Vector3.zero, Vector3.zero
	end

	local desiredDir = biome.DockDir
	if typeof(rawAimDir) == "Vector3" then
		local flatAim = Vector3.new(rawAimDir.X, 0, rawAimDir.Z)
		if flatAim.Magnitude > 0.05 then
			desiredDir = flatAim.Unit
		end
	else
		local look = root.CFrame.LookVector
		local flatLook = Vector3.new(look.X, 0, look.Z)
		if flatLook.Magnitude > 0.05 then
			desiredDir = flatLook.Unit
		end
	end

	local angleOffsets = { 0, 18, -18, 36, -36, 55, -55, 75, -75, 95, -95, 115, -115, 135, -135, 158, -158, 180 }
	local distCandidates = { castDist, castDist + 6, math.max(10, castDist - 5), castDist + 12 }

	for _, deg in ipairs(angleOffsets) do
		local dir = (CFrame.Angles(0, math.rad(deg), 0):VectorToWorldSpace(desiredDir)).Unit
		for _, dist in ipairs(distCandidates) do
			local candidate = Vector3.new(
				root.Position.X + dir.X * dist,
				GameConfig.WATER_SURFACE_Y + 0.15,
				root.Position.Z + dir.Z * dist
			)
			if isPointInOpenWater(candidate, biome, rayParams) and not isPathBlocked(root.Position, candidate, rayParams) then
				local mid = root.Position:Lerp(candidate, 0.55)
				if not isPointOverDryTerrace(mid, biome) then
					return true, candidate, dir
				end
			end
		end
	end

	local seaTarget = biome.DockEnd + biome.DockDir * castDist
	local landing = Vector3.new(seaTarget.X, GameConfig.WATER_SURFACE_Y + 0.15, seaTarget.Z)
	local toLanding = Vector3.new(landing.X - root.Position.X, 0, landing.Z - root.Position.Z)
	local finalDir = if toLanding.Magnitude > 0.05 then toLanding.Unit else biome.DockDir
	return true, landing, finalDir
end

local TUTORIAL_BAY_ORDER = { "sardine", "tropical_tang", "sun_puffer" }

local function rollFish(
	biomeId: string,
	totalLuck: number,
	isTutorial: boolean,
	d: DataManager.PlayerData,
	weather: GameConfig.WeatherDef,
	inSchool: boolean
): FishCatalog.FishDef
	local pool = FishCatalog.BY_BIOME[biomeId] or FishCatalog.BY_BIOME.sunlit_bay
	if isTutorial then
		if biomeId == "sunlit_bay" then
			local idx = (d.TotalCaught % #TUTORIAL_BAY_ORDER) + 1
			local preferredId = TUTORIAL_BAY_ORDER[idx]
			local preferred = FishCatalog.BY_ID[preferredId]
			if preferred and not d.Bestiary[preferred.Id] then
				return preferred
			end
			for _, fid in ipairs(TUTORIAL_BAY_ORDER) do
				local def = FishCatalog.BY_ID[fid]
				if def and not d.Bestiary[fid] then
					return def
				end
			end
		end
		local unseenPool: { FishCatalog.FishDef } = {}
		local easyPool: { FishCatalog.FishDef } = {}
		for _, f in ipairs(pool) do
			if f.Rarity == "Common" or f.Rarity == "Uncommon" or f.Rarity == "Rare" then
				table.insert(easyPool, f)
				if not d.Bestiary[f.Id] then
					table.insert(unseenPool, f)
				end
			end
		end
		if #unseenPool > 0 then
			return unseenPool[math.random(1, #unseenPool)]
		end
		if #easyPool > 0 then
			return easyPool[math.random(1, #easyPool)]
		end
	end

	local weighted: { { Fish: FishCatalog.FishDef, W: number } } = {}
	local total = 0
	for _, f in ipairs(pool) do
		local w = f.Weight
		if w <= 0 then
			continue
		end

		-- Filtre et bonus de meteo (les especes meteo preferees ressortent nettement par leur meteo)
		if f.WeatherPref ~= "Any" then
			if f.WeatherPref == weather.Id then
				w = w * 2.8
			else
				w = w * 0.22
			end
		end

		-- Moment (jour / nuit)
		if f.TimePref == "Night" then
			w = w * (if weather.IsNight then 2.6 else 0.18)
		elseif f.TimePref == "Day" then
			w = w * (if weather.IsNight then 0.45 else 1.25)
		end

		-- Bonus de chance sur les raretes elevees (+ banc de poissons)
		if f.Rarity == "Rare" or f.Rarity == "Epic" or f.Rarity == "Legendary" then
			local luckFactor = totalLuck * (if inSchool then 1.85 else 1.0)
			w = w * luckFactor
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

local function registerFishCatchForPlayer(
	player: Player,
	d: DataManager.PlayerData,
	fishDef: FishCatalog.FishDef,
	weightKg: number,
	mutationId: string,
	rod: Gear.RodDef,
	enchant: Gear.EnchantDef?,
	inSchool: boolean,
	weatherId: string,
	allowAutoSell: boolean
): (DataManager.CaughtFish, boolean, boolean)
	local finalValue = ProgressionLogic.ComputeFishValue({
		BaseValue = fishDef.BaseValue,
		WeightKg = weightKg,
		MinKg = fishDef.MinKg,
		MaxKg = fishDef.MaxKg,
		MutationId = mutationId,
		BestiaryValueBonus = DataManager.GetBestiaryValueBonus(d),
		RebirthCount = d.Rebirths,
		RodValueBonus = rod.ValueBonus,
		EnchantValueBonus = if enchant then enchant.ValueAdd else 0,
	})

	local caught: DataManager.CaughtFish = {
		Uid = HttpService:GenerateGUID(false),
		FishId = fishDef.Id,
		WeightKg = weightKg,
		ValueCoins = finalValue,
		Favorite = false,
		Mutation = mutationId,
	}

	-- Talent "Vente Auto Communs" : vend automatiquement les poissons Communs normaux
	local autoSold = false
	if
		allowAutoSell
		and (d.Talents.auto_sell_common or 0) >= 1
		and d.AutoSellCommonEnabled
		and fishDef.Rarity == "Common"
		and mutationId == "Normal"
	then
		autoSold = true
		d.Coins += finalValue
		d.TotalSold += 1
		DataManager.IncrementDailyProgress(player, "DailySold", 1)
	else
		local bagCap = ProgressionLogic.GetBagCapacity(d.Talents)
		if #d.Inventory < bagCap then
			table.insert(d.Inventory, caught)
		else
			-- Si double prise alors que le sac atteint la limite, vend automatiquement le surplus
			autoSold = true
			d.Coins += finalValue
			d.TotalSold += 1
		end
	end

	d.TotalCaught += 1

	local prevBest = d.Bestiary[fishDef.Id] or 0
	local isNewRecord = prevBest > 0 and weightKg > prevBest
	if weightKg > prevBest then
		d.Bestiary[fishDef.Id] = weightKg
	end
	if mutationId ~= "Normal" then
		if not d.BestiaryMutations[fishDef.Id] then
			d.BestiaryMutations[fishDef.Id] = {}
		end
		d.BestiaryMutations[fishDef.Id][mutationId] = true
	end

	if weightKg > d.BiggestCatchKg then
		d.BiggestCatchKg = weightKg
	end
	if weightKg > d.DailyHeaviestKg then
		d.DailyHeaviestKg = weightKg
	end
	if finalValue > d.BestCatchValue then
		d.BestCatchValue = finalValue
	end

	-- Quetes du jour
	DataManager.IncrementDailyProgress(player, "DailyCaught", 1)
	if weightKg >= 8 then
		DataManager.IncrementDailyProgress(player, "DailyHeavy8", 1)
	end
	if weightKg >= 20 then
		DataManager.IncrementDailyProgress(player, "DailyHeavy20", 1)
	end
	if
		fishDef.Rarity == "Rare"
		or fishDef.Rarity == "Epic"
		or fishDef.Rarity == "Legendary"
		or fishDef.Rarity == "Mythic"
	then
		DataManager.IncrementDailyProgress(player, "DailyRare", 1)
	end
	if mutationId ~= "Normal" then
		DataManager.IncrementDailyProgress(player, "DailyMutated", 1)
	end
	if weatherId ~= "Clear" then
		DataManager.IncrementDailyProgress(player, "DailySpecialWeather", 1)
	end
	if inSchool then
		DataManager.IncrementDailyProgress(player, "DailySchool", 1)
	end

	-- Tournoi & Classements
	TournamentService.RecordCatch(player, fishDef, weightKg, mutationId, rod.WeightBonus, inSchool)
	LeaderboardService.UpdateMemoryForPlayer(player)

	-- Annonce globale pour toute prise rare ou mutation rare
	local isVeryRare = fishDef.Rarity == "Epic"
		or fishDef.Rarity == "Legendary"
		or fishDef.Rarity == "Mythic"
		or mutationId == "Rainbow"
		or mutationId == "Abyssal"
	if isVeryRare then
		Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
			Title = "PRISE RARE !",
			Body = string.format(
				"%s a pêché : %s (%s, %s Pièces) !",
				player.DisplayName,
				FishCatalog.GetFullName(fishDef, mutationId),
				FormatNumber.FormatWeight(weightKg),
				FormatNumber.Abbreviate(finalValue)
			),
			Kind = "RareCatch",
		})
	end

	return caught, isNewRecord, autoSold
end

function FishingService.StartCast(player: Player, rawPower: any, rawAimDir: any): (boolean, string, any?)
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	DataManager.EnsureTimeRollovers(d)

	local bagCap = ProgressionLogic.GetBagCapacity(d.Talents)
	if #d.Inventory >= bagCap then
		return false, "BagFull", nil
	end

	local now = os.clock()
	local prev = lastCastAt[player.UserId] or 0
	if now - prev < CAST_COOLDOWN then
		return false, "TooFast", nil
	end

	local castPower = if typeof(rawPower) == "number" then math.clamp(rawPower, 0.15, 1.0) else 0.65
	local biomeId = detectPlayerBiome(player, d)
	local biomeDef = GameConfig.BIOMES_BY_ID[biomeId] or GameConfig.BIOMES[1]

	local canCast, bobberPos, aimDir = computeWaterLandingPos(player, biomeDef, castPower, rawAimDir)
	if not canCast then
		return false, "TooFarWater", nil
	end

	lastCastAt[player.UserId] = now

	local rod = Gear.RODS_BY_ID[d.EquippedRod] or Gear.RODS[1]
	local enchantId = d.RodEnchants[rod.Id]
	local enchant = if enchantId then Gear.ENCHANTS_BY_ID[enchantId] else nil

	local baitId = ""
	local bait: Gear.BaitDef? = nil
	if d.EquippedBait ~= "" and (d.Baits[d.EquippedBait] or 0) > 0 then
		bait = Gear.BAITS_BY_ID[d.EquippedBait]
		if bait then
			baitId = bait.Id
		end
	end

	local weather = WorldEventsService.GetCurrentWeather()
	local inSchool = WorldEventsService.IsPositionInSchool(bobberPos)
	local nearLeviathan = WorldEventsService.IsPositionNearLeviathan(bobberPos, biomeId)
	local isTutorial = d.TotalCaught < GameConfig.TUTORIAL_EASY_CATCHES

	-- Cumul des multiplicateurs (Canne + Appat + Enchantement + Meteo + Renaissance + Talents + Lancer optimal)
	local powerLuckBonus = if castPower >= 0.78 then 1.15 else 1.0
	local rebirthLuck = ProgressionLogic.GetRebirthLuckMult(d.Rebirths)
	local talentLuck = ProgressionLogic.GetTalentLuckMult(d.Talents)
	local totalLuck = (rod.LuckMult + (if enchant then enchant.LuckAdd else 0))
		* powerLuckBonus
		* weather.LuckMult
		* rebirthLuck
		* talentLuck
		* (if bait then bait.LuckMult else 1.0)

	local fish = rollFish(biomeId, totalLuck, isTutorial, d, weather, inSchool)

	local totalWeightMult = (rod.WeightBonus + (if enchant then enchant.WeightAdd else 0))
		* weather.WeightMult
		* (if bait then bait.WeightMult else 1.0)
	local tRand = (math.random() + math.random()) * 0.5
	local kg = (fish.MinKg + (fish.MaxKg - fish.MinKg) * tRand) * totalWeightMult
	kg = math.floor(kg * 10 + 0.5) / 10

	local mutMult = (rod.MutationMult or 1.0)
		* weather.MutationMult
		* talentLuck
		* (if bait then bait.MutationMult else 1.0)
		* (if enchant then enchant.MutationMult else 1.0)
	local mutation = if isTutorial
		then "Normal"
		else ProgressionLogic.RollMutation(mutMult, biomeId, weather.Id, inSchool, rod.AbyssalAnywhere == true)

	local hookSpeedMult = ProgressionLogic.GetHookSpeedMult(d.Talents)
		* (if bait then bait.BiteSpeedMult else 1.0)
		* (1 + (rod.CombatSpeedBonus or 0))
		* (if inSchool then 1.25 else 1.0)

	local baseBite = if isTutorial then (1.05 + math.random() * 0.40) else (1.45 + math.random() * 1.25)
	local biteDelay = math.max(0.55, baseBite / hookSpeedMult)

	local difficulty = if isTutorial then 0.12 else fish.Difficulty
	if nearLeviathan then
		difficulty = math.min(0.82, math.max(difficulty, 0.58))
	end
	local controlSize = if isTutorial then 0.48 else rod.ControlSize
	local reelSpeed = if isTutorial
		then 1.45
		else (rod.ReelSpeed + (if enchant then enchant.ReelSpeedAdd else 0))
			* ProgressionLogic.GetHookSpeedMult(d.Talents)
			* (1 + (rod.CombatSpeedBonus or 0))

	activeSessions[player.UserId] = {
		FishId = fish.Id,
		BiomeId = biomeId,
		WeightKg = kg,
		BaseValue = fish.BaseValue,
		Mutation = mutation,
		StartedAt = now,
		BiteDelay = biteDelay,
		BobberPos = bobberPos,
		IsTutorial = isTutorial,
		InSchool = inSchool,
		NearLeviathan = nearLeviathan,
		UsedBaitId = baitId,
		WeatherId = weather.Id,
		RodId = rod.Id,
	}

	Remotes.Get().EffectBroadcast:FireAllClients("CastSplash", {
		PlayerUserId = player.UserId,
		Position = bobberPos,
		CastPower = castPower,
	})

	return true, "CastStarted", {
		FishId = fish.Id,
		ModelName = fish.ModelName,
		Rarity = fish.Rarity,
		Mutation = mutation,
		Difficulty = difficulty,
		BiteDelay = biteDelay,
		ControlSize = controlSize,
		ReelSpeed = reelSpeed,
		BobberPos = bobberPos,
		AimDir = aimDir,
		CastPower = castPower,
		IsTutorial = isTutorial,
		InSchool = inSchool,
		NearLeviathan = nearLeviathan,
	}
end

function FishingService.CompleteCatch(player: Player, success: boolean): (boolean, string, any?)
	local session = activeSessions[player.UserId]
	activeSessions[player.UserId] = nil
	if not session then
		return false, "NoSession", nil
	end
	local d = DataManager.Get(player)
	if not d then
		return false, "NoData", nil
	end
	DataManager.EnsureTimeRollovers(d)

	if not success then
		return true, "Escaped", nil
	end

	local elapsed = os.clock() - session.StartedAt
	if elapsed < (session.BiteDelay * 0.60) then
		return false, "TooFast", nil
	end

	local fishDef = FishCatalog.BY_ID[session.FishId]
	if not fishDef then
		return false, "InvalidFish", nil
	end

	local rod = Gear.RODS_BY_ID[session.RodId] or Gear.RODS_BY_ID[d.EquippedRod] or Gear.RODS[1]
	local enchantId = d.RodEnchants[rod.Id]
	local enchant = if enchantId then Gear.ENCHANTS_BY_ID[enchantId] else nil

	-- Consommation / conservation de l'appat
	local baitPreserved = false
	if session.UsedBaitId ~= "" and (d.Baits[session.UsedBaitId] or 0) > 0 then
		DataManager.IncrementDailyProgress(player, "DailyBaitUsed", 1)
		local keepChance = (rod.BaitKeepChance or 0) + (if enchant then enchant.BaitKeepAdd else 0)
		if math.random() < math.min(0.85, keepChance) then
			baitPreserved = true
		else
			d.Baits[session.UsedBaitId] -= 1
			if d.Baits[session.UsedBaitId] <= 0 then
				d.Baits[session.UsedBaitId] = nil
				if d.EquippedBait == session.UsedBaitId then
					d.EquippedBait = ""
				end
			end
		end
	end

	-- Enregistre la prise principale
	local caught, isNewRecord, autoSold = registerFishCatchForPlayer(
		player,
		d,
		fishDef,
		session.WeightKg,
		session.Mutation,
		rod,
		enchant,
		session.InSchool,
		session.WeatherId,
		true
	)

	-- Capacite Double Prise (Canne Double-Maree)
	local bonusFish: DataManager.CaughtFish? = nil
	if rod.DoubleCatchChance and rod.DoubleCatchChance > 0 and math.random() < rod.DoubleCatchChance then
		local weather = WorldEventsService.GetCurrentWeather()
		local f2 = rollFish(session.BiomeId, rod.LuckMult, false, d, weather, session.InSchool)
		local kg2 = math.floor(((f2.MinKg + f2.MaxKg) * 0.5 * rod.WeightBonus) * 10 + 0.5) / 10
		local mut2 = ProgressionLogic.RollMutation(rod.MutationMult or 1.0, session.BiomeId, session.WeatherId, session.InSchool, rod.AbyssalAnywhere == true)
		local c2 = registerFishCatchForPlayer(player, d, f2, kg2, mut2, rod, enchant, session.InSchool, session.WeatherId, true)
		bonusFish = c2
	end

	-- Trouvaille aleatoire d'appat en pechant (~16%)
	local foundBaitName: string? = nil
	if not session.IsTutorial and math.random() < 0.16 then
		local baitIdx = if session.BiomeId == "abyss_trench"
			then math.random(2, 4)
			elseif session.BiomeId == "coral_lagoon" then math.random(1, 3)
			else math.random(1, 2)
		local foundDef = Gear.BAITS[baitIdx] or Gear.BAITS[1]
		d.Baits[foundDef.Id] = (d.Baits[foundDef.Id] or 0) + 1
		foundBaitName = foundDef.NameFR
	end

	-- Interaction multi-phases avec le Leviathan si present a portee
	local leviathanHit = false
	local leviathanDefeated = false
	if session.NearLeviathan then
		local dmg = 1 + (rod.LeviathanBonus or 0)
		local hit, defeated, contributors = WorldEventsService.RecordLeviathanHit(player, dmg)
		leviathanHit = hit
		leviathanDefeated = defeated
		if hit then
			d.Coins += 150
		end
		if defeated then
			local levDef = FishCatalog.BY_ID.tide_leviathan
			for _, uid in ipairs(contributors) do
				local cp = Players:GetPlayerByUserId(uid)
				if cp then
					local cd = DataManager.Get(cp)
					if cd and levDef then
						local levKg = math.floor((levDef.MinKg + math.random() * (levDef.MaxKg - levDef.MinKg)) * 10 + 0.5) / 10
						local cRod = Gear.RODS_BY_ID[cd.EquippedRod] or Gear.RODS[1]
						local levCaught = registerFishCatchForPlayer(cp, cd, levDef, levKg, "Shiny", cRod, nil, false, session.WeatherId, false)
						cd.Coins += 500
						cd.Baits.kraken_chum = (cd.Baits.kraken_chum or 0) + 2
						DataManager.MarkDirty(cp)
						DataManager.SyncClient(cp)
						if cp == player then
							caught = levCaught
							fishDef = levDef
						end
					end
				end
			end
			Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
				Title = "LÉVIATHAN VAINCU !",
				Body = "Tous les pêcheurs participants remportent le Léviathan des Marées + 500 Pièces !",
				Kind = "Leviathan",
			})
		end
	end

	DataManager.MarkDirty(player)
	DataManager.SyncClient(player)

	Remotes.Get().EffectBroadcast:FireAllClients("FishCaught", {
		PlayerUserId = player.UserId,
		Position = session.BobberPos,
		FishId = fishDef.Id,
		ModelName = fishDef.ModelName,
		Rarity = fishDef.Rarity,
		Mutation = caught.Mutation,
		Accessory = fishDef.Accessory,
		ScaleFactor = fishDef.ScaleFactor,
		Color = fishDef.Color,
		AccentColor = fishDef.AccentColor,
		WeightKg = caught.WeightKg,
		ValueCoins = caught.ValueCoins,
	})

	return true, "Caught", {
		Fish = caught,
		FullName = FishCatalog.GetFullName(fishDef, caught.Mutation),
		IsNewRecord = isNewRecord,
		AutoSold = autoSold,
		BonusFish = bonusFish,
		FoundBaitName = foundBaitName,
		BaitPreserved = baitPreserved,
		LeviathanHit = leviathanHit,
		LeviathanDefeated = leviathanDefeated,
	}
end

function FishingService.CleanupPlayer(player: Player)
	activeSessions[player.UserId] = nil
	lastCastAt[player.UserId] = nil
end

function FishingService.Init()
	-- Pret pour les sessions de peche autoritaires
end

return FishingService
