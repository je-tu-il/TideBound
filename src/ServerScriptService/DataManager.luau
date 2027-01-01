--!strict
-- ServerScriptService/DataManager.luau
-- Persistance DataStoreService pour TideBound (Pièces, Perles, Cannes, Appâts, Inventaire poissons + Favoris,
-- Bestiaire + Records en kg, Biomes débloqués, Quêtes, Codes Promo, Cadeaux de session & Langue).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

export type CaughtFish = {
	Uid: string,
	FishId: string,
	WeightKg: number,
	Mutation: string,
	ValueCoins: number,
	Favorite: boolean,
}

export type PlayerData = {
	Coins: number,
	Pearls: number,
	OwnedRods: { [string]: boolean },
	EquippedRod: string,
	Baits: { [string]: number },
	EquippedBait: string, -- "" si aucun
	UnlockedBiomes: { [string]: boolean },
	CurrentBiome: string,
	Inventory: { CaughtFish },
	Bestiary: { [string]: number }, -- [fishId] = record max kg
	BiggestCatchKg: number,
	TotalCaught: number,
	PerfectCatches: number,
	TotalSold: number,
	ClaimedQuests: { [string]: boolean },
	RedeemedCodes: { [string]: boolean },
	Language: string,
	ClaimedGiftsSession: { [string]: boolean },
	SessionStartTime: number,
}

local DataManager = {}

local profiles: { [number]: PlayerData } = {}
local dirty: { [number]: boolean } = {}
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
		warn("[TideBound DataManager] DataStore indisponible en Studio sans API Services — fallback mémoire actif.")
	end
	return nil
end

local function createDefault(): PlayerData
	return {
		Coins = 50,
		Pearls = 20,
		OwnedRods = { driftwood_rod = true },
		EquippedRod = "driftwood_rod",
		Baits = { worm = 5 },
		EquippedBait = "worm",
		UnlockedBiomes = { sunlit_pier = true },
		CurrentBiome = "sunlit_pier",
		Inventory = {},
		Bestiary = {},
		BiggestCatchKg = 0,
		TotalCaught = 0,
		PerfectCatches = 0,
		TotalSold = 0,
		ClaimedQuests = {},
		RedeemedCodes = {},
		Language = "FR",
		ClaimedGiftsSession = {},
		SessionStartTime = os.clock(),
	}
end

local function reconcile(raw: any): PlayerData
	local d = createDefault()
	if typeof(raw) ~= "table" then
		return d
	end
	d.Coins = if typeof(raw.Coins) == "number" then math.max(0, math.floor(raw.Coins)) else d.Coins
	d.Pearls = if typeof(raw.Pearls) == "number" then math.max(0, math.floor(raw.Pearls)) else d.Pearls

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
	if typeof(raw.Baits) == "table" then
		for k, qty in pairs(raw.Baits) do
			if typeof(k) == "string" and typeof(qty) == "number" and Gear.BAITS_BY_ID[k] then
				d.Baits[k] = math.max(0, math.floor(qty))
			end
		end
	end
	if typeof(raw.EquippedBait) == "string" and (raw.EquippedBait == "" or Gear.BAITS_BY_ID[raw.EquippedBait]) then
		d.EquippedBait = raw.EquippedBait
	end
	if typeof(raw.UnlockedBiomes) == "table" then
		for k, v in pairs(raw.UnlockedBiomes) do
			if typeof(k) == "string" and v == true and GameConfig.BIOMES_BY_ID[k] then
				d.UnlockedBiomes[k] = true
			end
		end
	end
	if typeof(raw.Inventory) == "table" then
		for _, item in ipairs(raw.Inventory) do
			if typeof(item) == "table" and typeof(item.Uid) == "string" and typeof(item.FishId) == "string" and FishCatalog.BY_ID[item.FishId] then
				table.insert(d.Inventory, {
					Uid = item.Uid,
					FishId = item.FishId,
					WeightKg = if typeof(item.WeightKg) == "number" then item.WeightKg else 1.0,
					Mutation = if typeof(item.Mutation) == "string" and GameConfig.MUTATIONS[item.Mutation] then item.Mutation else "Normal",
					ValueCoins = if typeof(item.ValueCoins) == "number" then math.max(1, math.floor(item.ValueCoins)) else 10,
					Favorite = item.Favorite == true,
				})
			end
		end
	end
	if typeof(raw.Bestiary) == "table" then
		for fid, kg in pairs(raw.Bestiary) do
			if typeof(fid) == "string" and typeof(kg) == "number" and FishCatalog.BY_ID[fid] then
				d.Bestiary[fid] = kg
			end
		end
	end
	d.BiggestCatchKg = if typeof(raw.BiggestCatchKg) == "number" then raw.BiggestCatchKg else 0
	d.TotalCaught = if typeof(raw.TotalCaught) == "number" then math.floor(raw.TotalCaught) else 0
	d.PerfectCatches = if typeof(raw.PerfectCatches) == "number" then math.floor(raw.PerfectCatches) else 0
	d.TotalSold = if typeof(raw.TotalSold) == "number" then math.floor(raw.TotalSold) else 0
	if typeof(raw.ClaimedQuests) == "table" then
		for k, v in pairs(raw.ClaimedQuests) do
			if typeof(k) == "string" and v == true then d.ClaimedQuests[k] = true end
		end
	end
	if typeof(raw.RedeemedCodes) == "table" then
		for k, v in pairs(raw.RedeemedCodes) do
			if typeof(k) == "string" and v == true then d.RedeemedCodes[k] = true end
		end
	end
	if raw.Language == "EN" or raw.Language == "FR" then
		d.Language = raw.Language
	end
	return d
end

local function updateLeaderstats(player: Player, d: PlayerData)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player

		local c = Instance.new("NumberValue")
		c.Name = "Coins"
		c.Parent = ls
		local p = Instance.new("NumberValue")
		p.Name = "Pearls"
		p.Parent = ls
		local tc = Instance.new("IntValue")
		tc.Name = "Caught"
		tc.Parent = ls
	end
	local c = ls:FindFirstChild("Coins")
	if c and c:IsA("NumberValue") then c.Value = d.Coins end
	local p = ls:FindFirstChild("Pearls")
	if p and p:IsA("NumberValue") then p.Value = d.Pearls end
	local tc = ls:FindFirstChild("Caught")
	if tc and tc:IsA("IntValue") then tc.Value = d.TotalCaught end
end

function DataManager.Get(player: Player): PlayerData?
	return profiles[player.UserId]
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

function DataManager.GetBestiaryValueBonus(d: PlayerData): number
	local cnt = DataManager.GetBestiaryCount(d)
	local bonus = 0
	for _, m in ipairs(GameConfig.BESTIARY_MILESTONES) do
		if cnt >= m.Count then
			bonus = m.ValueBonus
		end
	end
	return bonus
end

function DataManager.GetBiomesUnlockedCount(d: PlayerData): number
	local n = 0
	for _, ok in pairs(d.UnlockedBiomes) do
		if ok then n += 1 end
	end
	return n
end

function DataManager.BuildClientPayload(player: Player): { [string]: any }?
	local d = profiles[player.UserId]
	if not d then
		return nil
	end
	updateLeaderstats(player, d)
	return {
		Coins = d.Coins,
		Pearls = d.Pearls,
		OwnedRods = d.OwnedRods,
		EquippedRod = d.EquippedRod,
		Baits = d.Baits,
		EquippedBait = d.EquippedBait,
		UnlockedBiomes = d.UnlockedBiomes,
		BiomesUnlockedCount = DataManager.GetBiomesUnlockedCount(d),
		CurrentBiome = d.CurrentBiome,
		Inventory = d.Inventory,
		Bestiary = d.Bestiary,
		BestiaryCount = DataManager.GetBestiaryCount(d),
		BestiaryValueBonus = DataManager.GetBestiaryValueBonus(d),
		BiggestCatchKg = d.BiggestCatchKg,
		TotalCaught = d.TotalCaught,
		PerfectCatches = d.PerfectCatches,
		TotalSold = d.TotalSold,
		ClaimedQuests = d.ClaimedQuests,
		RedeemedCodes = d.RedeemedCodes,
		ClaimedGiftsSession = d.ClaimedGiftsSession,
		SessionElapsed = math.floor(os.clock() - d.SessionStartTime),
		Language = d.Language,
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
	if ds then
		for i = 1, 3 do
			local ok, res = pcall(function()
				return ds:GetAsync("Player_" .. tostring(player.UserId))
			end)
			if ok then
				raw = res
				break
			end
			task.wait(0.5 * i)
		end
	end
	local d = reconcile(raw)
	profiles[player.UserId] = d
	dirty[player.UserId] = false
	updateLeaderstats(player, d)
	return d
end

function DataManager.SavePlayer(player: Player, force: boolean?)
	local uid = player.UserId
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
		OwnedRods = d.OwnedRods,
		EquippedRod = d.EquippedRod,
		Baits = d.Baits,
		EquippedBait = d.EquippedBait,
		UnlockedBiomes = d.UnlockedBiomes,
		Inventory = d.Inventory,
		Bestiary = d.Bestiary,
		BiggestCatchKg = d.BiggestCatchKg,
		TotalCaught = d.TotalCaught,
		PerfectCatches = d.PerfectCatches,
		TotalSold = d.TotalSold,
		ClaimedQuests = d.ClaimedQuests,
		RedeemedCodes = d.RedeemedCodes,
		Language = d.Language,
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
		if RunService:IsStudio() then task.wait(0.2) end
		for _, p in ipairs(Players:GetPlayers()) do
			DataManager.SavePlayer(p, true)
		end
	end)
end

return DataManager
