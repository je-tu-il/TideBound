--!strict
-- ServerScriptService/DataManager.luau
-- Persistance DataStoreService securisee de TideBound :
-- Compatibilite ascendante 100% avec les anciennes sauvegardes (reconcile),
-- protection contre l'ecrasement en cas d'echec de lecture (loadFailed),
-- fallback memoire complet en Studio, et champs de rejouabilite complets.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local ProgressionLogic = require(ReplicatedStorage.Modules.ProgressionLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

export type CaughtFish = {
	Uid: string,
	FishId: string,
	WeightKg: number,
	ValueCoins: number,
	Favorite: boolean,
	Mutation: string,
}

export type PlayerData = {
	Coins: number,
	Pearls: number,
	Rebirths: number,
	Talents: { [string]: number },
	OwnedRods: { [string]: boolean },
	EquippedRod: string,
	RodEnchants: { [string]: string },
	Baits: { [string]: number },
	EquippedBait: string,
	UnlockedBiomes: { [string]: boolean },
	CurrentBiome: string,
	Inventory: { CaughtFish },
	Aquarium: { CaughtFish },
	AquariumLastCollectAt: number,
	Bestiary: { [string]: number }, -- [fishId] = record max kg
	BestiaryMutations: { [string]: { [string]: boolean } }, -- [fishId][mutationId] = true
	BiggestCatchKg: number,
	BestCatchValue: number,
	DailyHeaviestKg: number,
	DailyHeaviestDay: number,
	TotalCaught: number,
	TotalSold: number,
	ClaimedQuests: { [string]: boolean },
	DailyDayKey: number,
	DailyProgress: { [string]: number },
	DailyClaimed: { [string]: boolean },
	StreakDay: number,
	StreakLastClaimDay: number,
	MerchantOrderWindow: number,
	MerchantOrdersDone: { [string]: boolean },
	AutoSellCommonEnabled: boolean,
}

local DataManager = {}

local profiles: { [number]: PlayerData } = {}
local dirty: { [number]: boolean } = {}
local loadFailed: { [number]: boolean } = {}
local store: DataStore? = nil
local warned = false

local function getStore(): DataStore?
	if store then
		return store
	end
	local ok, res = pcall(function()
		return DataStoreService:GetDataStore(GameConfig.DATASTORE_NAME)
	end)
	if ok and res then
		store = res
		return store
	end
	if not warned then
		warned = true
		warn("[TideBound DataManager] DataStore indisponible en Studio sans API Services — fallback memoire actif.")
	end
	return nil
end

local function createDefault(): PlayerData
	local today = ProgressionLogic.GetDayKey()
	local orderWin = ProgressionLogic.GetOrderWindowKey()
	return {
		Coins = 0,
		Pearls = 0,
		Rebirths = 0,
		Talents = {},
		OwnedRods = { wooden_rod = true },
		EquippedRod = "wooden_rod",
		RodEnchants = {},
		Baits = { worm_bait = 3 },
		EquippedBait = "",
		UnlockedBiomes = { sunlit_bay = true },
		CurrentBiome = "sunlit_bay",
		Inventory = {},
		Aquarium = {},
		AquariumLastCollectAt = os.time(),
		Bestiary = {},
		BestiaryMutations = {},
		BiggestCatchKg = 0,
		BestCatchValue = 0,
		DailyHeaviestKg = 0,
		DailyHeaviestDay = today,
		TotalCaught = 0,
		TotalSold = 0,
		ClaimedQuests = {},
		DailyDayKey = today,
		DailyProgress = {},
		DailyClaimed = {},
		StreakDay = 0,
		StreakLastClaimDay = -1,
		MerchantOrderWindow = orderWin,
		MerchantOrdersDone = {},
		AutoSellCommonEnabled = true,
	}
end

local function reconcileFishList(rawList: any, maxItems: number): { CaughtFish }
	local out: { CaughtFish } = {}
	if typeof(rawList) ~= "table" then
		return out
	end
	for _, item in ipairs(rawList) do
		if #out >= maxItems then
			break
		end
		if
			typeof(item) == "table"
			and typeof(item.Uid) == "string"
			and typeof(item.FishId) == "string"
			and FishCatalog.BY_ID[item.FishId]
		then
			local mut = if typeof(item.Mutation) == "string" and GameConfig.MUTATIONS_BY_ID[item.Mutation]
				then item.Mutation
				else "Normal"
			table.insert(out, {
				Uid = item.Uid,
				FishId = item.FishId,
				WeightKg = if typeof(item.WeightKg) == "number" then math.max(0.1, item.WeightKg) else 1.0,
				ValueCoins = if typeof(item.ValueCoins) == "number" then math.max(1, math.floor(item.ValueCoins)) else 15,
				Favorite = item.Favorite == true,
				Mutation = mut,
			})
		end
	end
	return out
end

local function reconcile(raw: any): PlayerData
	local d = createDefault()
	if typeof(raw) ~= "table" then
		return d
	end

	d.Coins = if typeof(raw.Coins) == "number" then math.max(0, math.floor(raw.Coins)) else d.Coins
	d.Pearls = if typeof(raw.Pearls) == "number" then math.max(0, math.floor(raw.Pearls)) else 0
	d.Rebirths = if typeof(raw.Rebirths) == "number" then math.max(0, math.floor(raw.Rebirths)) else 0

	if typeof(raw.Talents) == "table" then
		for k, v in pairs(raw.Talents) do
			local tDef = GameConfig.TALENTS_BY_ID[k]
			if typeof(k) == "string" and tDef and typeof(v) == "number" then
				d.Talents[k] = math.clamp(math.floor(v), 0, tDef.MaxLevel)
			end
		end
	end

	if typeof(raw.OwnedRods) == "table" then
		for k, v in pairs(raw.OwnedRods) do
			if typeof(k) == "string" and v == true and Gear.RODS_BY_ID[k] then
				d.OwnedRods[k] = true
			end
		end
	end
	if typeof(raw.EquippedRod) == "string" and d.OwnedRods[raw.EquippedRod] then
		d.EquippedRod = raw.EquippedRod
	end

	if typeof(raw.RodEnchants) == "table" then
		for rodId, enchId in pairs(raw.RodEnchants) do
			if typeof(rodId) == "string" and typeof(enchId) == "string" and Gear.RODS_BY_ID[rodId] and Gear.ENCHANTS_BY_ID[enchId] then
				d.RodEnchants[rodId] = enchId
			end
		end
	end

	if typeof(raw.Baits) == "table" then
		d.Baits = {}
		for baitId, qty in pairs(raw.Baits) do
			if typeof(baitId) == "string" and Gear.BAITS_BY_ID[baitId] and typeof(qty) == "number" then
				local q = math.max(0, math.floor(qty))
				if q > 0 then
					d.Baits[baitId] = q
				end
			end
		end
	end
	if typeof(raw.EquippedBait) == "string" and Gear.BAITS_BY_ID[raw.EquippedBait] and (d.Baits[raw.EquippedBait] or 0) > 0 then
		d.EquippedBait = raw.EquippedBait
	else
		d.EquippedBait = ""
	end

	if typeof(raw.UnlockedBiomes) == "table" then
		for k, v in pairs(raw.UnlockedBiomes) do
			if typeof(k) == "string" and v == true and GameConfig.BIOMES_BY_ID[k] then
				d.UnlockedBiomes[k] = true
			end
		end
	end

	local bagCap = ProgressionLogic.GetBagCapacity(d.Talents)
	d.Inventory = reconcileFishList(raw.Inventory, bagCap)
	d.Aquarium = reconcileFishList(raw.Aquarium, GameConfig.AQUARIUM.MaxSlots)
	d.AquariumLastCollectAt = if typeof(raw.AquariumLastCollectAt) == "number" and raw.AquariumLastCollectAt > 0
		then math.floor(raw.AquariumLastCollectAt)
		else os.time()

	if typeof(raw.Bestiary) == "table" then
		for fid, kg in pairs(raw.Bestiary) do
			if typeof(fid) == "string" and typeof(kg) == "number" and FishCatalog.BY_ID[fid] then
				d.Bestiary[fid] = kg
			end
		end
	end
	if typeof(raw.BestiaryMutations) == "table" then
		for fid, mTable in pairs(raw.BestiaryMutations) do
			if typeof(fid) == "string" and FishCatalog.BY_ID[fid] and typeof(mTable) == "table" then
				local clean: { [string]: boolean } = {}
				for mid, ok in pairs(mTable) do
					if typeof(mid) == "string" and ok == true and GameConfig.MUTATIONS_BY_ID[mid] and mid ~= "Normal" then
						clean[mid] = true
					end
				end
				d.BestiaryMutations[fid] = clean
			end
		end
	end

	d.BiggestCatchKg = if typeof(raw.BiggestCatchKg) == "number" then math.max(0, raw.BiggestCatchKg) else 0
	d.BestCatchValue = if typeof(raw.BestCatchValue) == "number" then math.max(0, math.floor(raw.BestCatchValue)) else 0
	d.DailyHeaviestKg = if typeof(raw.DailyHeaviestKg) == "number" then math.max(0, raw.DailyHeaviestKg) else 0
	d.DailyHeaviestDay = if typeof(raw.DailyHeaviestDay) == "number" then math.floor(raw.DailyHeaviestDay) else ProgressionLogic.GetDayKey()
	d.TotalCaught = if typeof(raw.TotalCaught) == "number" then math.max(0, math.floor(raw.TotalCaught)) else 0
	d.TotalSold = if typeof(raw.TotalSold) == "number" then math.max(0, math.floor(raw.TotalSold)) else 0

	if typeof(raw.ClaimedQuests) == "table" then
		for k, v in pairs(raw.ClaimedQuests) do
			if typeof(k) == "string" and v == true then
				d.ClaimedQuests[k] = true
			end
		end
	end

	d.DailyDayKey = if typeof(raw.DailyDayKey) == "number" then math.floor(raw.DailyDayKey) else ProgressionLogic.GetDayKey()
	if typeof(raw.DailyProgress) == "table" then
		for k, v in pairs(raw.DailyProgress) do
			if typeof(k) == "string" and typeof(v) == "number" then
				d.DailyProgress[k] = math.max(0, math.floor(v))
			end
		end
	end
	if typeof(raw.DailyClaimed) == "table" then
		for k, v in pairs(raw.DailyClaimed) do
			if typeof(k) == "string" and v == true then
				d.DailyClaimed[k] = true
			end
		end
	end

	d.StreakDay = if typeof(raw.StreakDay) == "number" then math.clamp(math.floor(raw.StreakDay), 0, 7) else 0
	d.StreakLastClaimDay = if typeof(raw.StreakLastClaimDay) == "number" then math.floor(raw.StreakLastClaimDay) else -1

	d.MerchantOrderWindow = if typeof(raw.MerchantOrderWindow) == "number"
		then math.floor(raw.MerchantOrderWindow)
		else ProgressionLogic.GetOrderWindowKey()
	if typeof(raw.MerchantOrdersDone) == "table" then
		for k, v in pairs(raw.MerchantOrdersDone) do
			if typeof(k) == "string" and v == true then
				d.MerchantOrdersDone[k] = true
			end
		end
	end

	d.AutoSellCommonEnabled = if typeof(raw.AutoSellCommonEnabled) == "boolean" then raw.AutoSellCommonEnabled else true

	return d
end

function DataManager.EnsureTimeRollovers(d: PlayerData)
	local today = ProgressionLogic.GetDayKey()
	if d.DailyDayKey ~= today then
		d.DailyDayKey = today
		d.DailyProgress = {}
		d.DailyClaimed = {}
	end
	if d.DailyHeaviestDay ~= today then
		d.DailyHeaviestDay = today
		d.DailyHeaviestKg = 0
	end
	local orderWin = ProgressionLogic.GetOrderWindowKey()
	if d.MerchantOrderWindow ~= orderWin then
		d.MerchantOrderWindow = orderWin
		d.MerchantOrdersDone = {}
	end
end

local function updateLeaderstats(player: Player, d: PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local c = Instance.new("NumberValue")
		c.Name = "Pièces"
		c.Parent = ls
		local tc = Instance.new("IntValue")
		tc.Name = "Poissons"
		tc.Parent = ls
	end
	local c = ls:FindFirstChild("Pièces")
	if c and c:IsA("NumberValue") then
		c.Value = d.Coins
	end
	local tc = ls:FindFirstChild("Poissons")
	if tc and tc:IsA("IntValue") then
		tc.Value = d.TotalCaught
	end
end

function DataManager.Get(player: Player): PlayerData?
	return profiles[player.UserId]
end

function DataManager.IsLoadFailed(player: Player): boolean
	return loadFailed[player.UserId] == true
end

function DataManager.MarkDirty(player: Player)
	dirty[player.UserId] = true
end

function DataManager.GetBestiaryCount(d: PlayerData): number
	local n = 0
	for _ in pairs(d.Bestiary) do
		n += 1
	end
	return n
end

function DataManager.GetBestiaryMutationCount(d: PlayerData): number
	local n = 0
	for _, mutMap in pairs(d.BestiaryMutations) do
		for _, ok in pairs(mutMap) do
			if ok then
				n += 1
			end
		end
	end
	return n
end

function DataManager.GetBestiaryValueBonus(d: PlayerData): number
	local cnt = DataManager.GetBestiaryCount(d)
	local bonus = 0
	for _, m in ipairs(GameConfig.BESTIARY_MILESTONES) do
		if cnt >= m.Count then
			bonus = m.ValueBonus
		end
	end
	local mutBonus = math.min(
		GameConfig.BESTIARY_MUTATION_BONUS_CAP,
		DataManager.GetBestiaryMutationCount(d) * GameConfig.BESTIARY_MUTATION_BONUS_EACH
	)
	return bonus + mutBonus
end

function DataManager.GetBiomesUnlockedCount(d: PlayerData): number
	local n = 0
	for _, ok in pairs(d.UnlockedBiomes) do
		if ok then
			n += 1
		end
	end
	return n
end

function DataManager.GetRodsOwnedCount(d: PlayerData): number
	local n = 0
	for _, ok in pairs(d.OwnedRods) do
		if ok then
			n += 1
		end
	end
	return n
end

function DataManager.IncrementDailyProgress(player: Player, statKey: string, amount: number)
	local d = profiles[player.UserId]
	if not d then
		return
	end
	DataManager.EnsureTimeRollovers(d)
	d.DailyProgress[statKey] = (d.DailyProgress[statKey] or 0) + amount
	dirty[player.UserId] = true
end

function DataManager.BuildClientPayload(player: Player): { [string]: any }?
	local d = profiles[player.UserId]
	if not d then
		return nil
	end
	DataManager.EnsureTimeRollovers(d)
	updateLeaderstats(player, d)

	local now = os.time()
	local today = ProgressionLogic.GetDayKey(now)
	local aqPending, aqElapsed, aqHourly = ProgressionLogic.ComputeAquariumPending(d.Aquarium, d.AquariumLastCollectAt, now)
	local dailyQuests = ProgressionLogic.GenerateDailyQuests(today)
	local orderWin = ProgressionLogic.GetOrderWindowKey(now)
	local merchantOrders = ProgressionLogic.GenerateMerchantOrders(orderWin)
	local canStreakToday = d.StreakLastClaimDay < today
	local nextStreakDay = if d.StreakLastClaimDay == today - 1
		then (d.StreakDay % 7) + 1
		elseif d.StreakLastClaimDay == today then math.max(1, d.StreakDay)
		else 1

	return {
		Coins = d.Coins,
		Pearls = d.Pearls,
		Rebirths = d.Rebirths,
		Talents = d.Talents,
		BagCapacity = ProgressionLogic.GetBagCapacity(d.Talents),
		OwnedRods = d.OwnedRods,
		RodsOwnedCount = DataManager.GetRodsOwnedCount(d),
		EquippedRod = d.EquippedRod,
		RodEnchants = d.RodEnchants,
		Baits = d.Baits,
		EquippedBait = d.EquippedBait,
		UnlockedBiomes = d.UnlockedBiomes,
		BiomesUnlockedCount = DataManager.GetBiomesUnlockedCount(d),
		CurrentBiome = d.CurrentBiome,
		Inventory = d.Inventory,
		Aquarium = d.Aquarium,
		AquariumPending = aqPending,
		AquariumElapsedSec = aqElapsed,
		AquariumHourlyRate = aqHourly,
		Bestiary = d.Bestiary,
		BestiaryMutations = d.BestiaryMutations,
		BestiaryCount = DataManager.GetBestiaryCount(d),
		BestiaryMutationCount = DataManager.GetBestiaryMutationCount(d),
		BestiaryValueBonus = DataManager.GetBestiaryValueBonus(d),
		BiggestCatchKg = d.BiggestCatchKg,
		BestCatchValue = d.BestCatchValue,
		DailyHeaviestKg = d.DailyHeaviestKg,
		TotalCaught = d.TotalCaught,
		TotalSold = d.TotalSold,
		ClaimedQuests = d.ClaimedQuests,
		DailyQuests = dailyQuests,
		DailyProgress = d.DailyProgress,
		DailyClaimed = d.DailyClaimed,
		StreakDay = d.StreakDay,
		NextStreakDay = nextStreakDay,
		CanClaimStreak = canStreakToday,
		MerchantOrders = merchantOrders,
		MerchantOrdersDone = d.MerchantOrdersDone,
		MerchantOrderRefreshSec = ProgressionLogic.GetSecondsUntilNextOrderWindow(now),
		AutoSellCommonEnabled = d.AutoSellCommonEnabled,
		LoadFailed = loadFailed[player.UserId] == true,
	}
end

function DataManager.SyncClient(player: Player)
	local payload = DataManager.BuildClientPayload(player)
	if payload then
		Remotes.Get().StateSync:FireClient(player, payload)
	end
end

function DataManager.LoadPlayer(player: Player): PlayerData
	local ds = getStore()
	local raw: any = nil
	local failed = false

	if ds then
		local loaded = false
		for i = 1, 3 do
			local ok, res = pcall(function()
				return ds:GetAsync("Player_" .. tostring(player.UserId))
			end)
			if ok then
				raw = res
				loaded = true
				break
			end
			task.wait(0.5 * i)
		end
		if not loaded then
			failed = true
			warn("[TideBound DataManager] Echec lecture DataStore pour UserId=" .. tostring(player.UserId) .. " — profil marque non charge (aucune sauvegarde ne sera ecrasee).")
		end
	end

	local d = reconcile(raw)
	DataManager.EnsureTimeRollovers(d)
	profiles[player.UserId] = d
	dirty[player.UserId] = false
	loadFailed[player.UserId] = failed
	updateLeaderstats(player, d)
	return d
end

function DataManager.SavePlayer(player: Player, force: boolean?)
	local uid = player.UserId
	-- REJOUABILITE.md : NE JAMAIS ecraser une vraie sauvegarde si la lecture a echoue
	if loadFailed[uid] then
		return
	end
	local d = profiles[uid]
	if not d or (not force and not dirty[uid]) then
		return
	end
	local ds = getStore()
	if not ds then
		return
	end
	local toSave = {
		Coins = d.Coins,
		Pearls = d.Pearls,
		Rebirths = d.Rebirths,
		Talents = d.Talents,
		OwnedRods = d.OwnedRods,
		EquippedRod = d.EquippedRod,
		RodEnchants = d.RodEnchants,
		Baits = d.Baits,
		EquippedBait = d.EquippedBait,
		UnlockedBiomes = d.UnlockedBiomes,
		Inventory = d.Inventory,
		Aquarium = d.Aquarium,
		AquariumLastCollectAt = d.AquariumLastCollectAt,
		Bestiary = d.Bestiary,
		BestiaryMutations = d.BestiaryMutations,
		BiggestCatchKg = d.BiggestCatchKg,
		BestCatchValue = d.BestCatchValue,
		DailyHeaviestKg = d.DailyHeaviestKg,
		DailyHeaviestDay = d.DailyHeaviestDay,
		TotalCaught = d.TotalCaught,
		TotalSold = d.TotalSold,
		ClaimedQuests = d.ClaimedQuests,
		DailyDayKey = d.DailyDayKey,
		DailyProgress = d.DailyProgress,
		DailyClaimed = d.DailyClaimed,
		StreakDay = d.StreakDay,
		StreakLastClaimDay = d.StreakLastClaimDay,
		MerchantOrderWindow = d.MerchantOrderWindow,
		MerchantOrdersDone = d.MerchantOrdersDone,
		AutoSellCommonEnabled = d.AutoSellCommonEnabled,
	}
	for i = 1, 3 do
		local ok = pcall(function()
			ds:SetAsync("Player_" .. tostring(uid), toSave)
		end)
		if ok then
			dirty[uid] = false
			return
		end
		task.wait(0.5 * i)
	end
end

function DataManager.UnloadPlayer(player: Player)
	DataManager.SavePlayer(player, true)
	profiles[player.UserId] = nil
	dirty[player.UserId] = nil
	loadFailed[player.UserId] = nil
end

function DataManager.Init()
	task.spawn(function()
		while true do
			task.wait(GameConfig.AUTOSAVE_INTERVAL)
			for _, p in ipairs(Players:GetPlayers()) do
				DataManager.SavePlayer(p, false)
			end
		end
	end)
	game:BindToClose(function()
		if RunService:IsStudio() then
			task.wait(0.2)
		end
		for _, p in ipairs(Players:GetPlayers()) do
			DataManager.SavePlayer(p, true)
		end
	end)
end

return DataManager
