--!strict
-- ServerScriptService/LeaderboardService.luau
-- Classements mondiaux par OrderedDataStore (plus lourd du jour remis a 0h UTC,
-- plus belle prise en valeur, especes decouvertes) avec throttle >= 120s,
-- UpdateAsync gardant le max, fallback memoire Studio, rivaux IA etiquetes (IA),
-- prochain rival a battre et mise a jour du panneau 3D pres du ponton de l'ile 1.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local ProgressionLogic = require(ReplicatedStorage.Modules.ProgressionLogic)
local DataManager = require(script.Parent.DataManager)

local LeaderboardService = {}

local READ_INTERVAL = 120
local WRITE_INTERVAL = 120

local cachedReal: { [string]: { { UserId: number, Name: string, Score: number } } } = {
	DailyHeaviest = {},
	AllTimeBestValue = {},
	AllTimeBestiary = {},
}
local memoryStores: { [string]: { [number]: { Name: string, Score: number } } } = {
	DailyHeaviest = {},
	AllTimeBestValue = {},
	AllTimeBestiary = {},
}
local lastWritten: { [number]: { [string]: number } } = {}
local lastWriteTime: { [number]: number } = {}
local userNameCache: { [number]: string } = {}
local boardRotateIndex = 1
local dailyStoreDay = ProgressionLogic.GetDayKey()

local function getOrderedStore(category: string): OrderedDataStore?
	local dsName = ""
	if category == "DailyHeaviest" then
		dsName = "TideBound_DailyHeaviest_" .. tostring(ProgressionLogic.GetDayKey())
	elseif category == "AllTimeBestValue" then
		dsName = "TideBound_BestValue_v1"
	elseif category == "AllTimeBestiary" then
		dsName = "TideBound_Bestiary_v1"
	else
		return nil
	end
	local ok, res = pcall(function()
		return DataStoreService:GetOrderedDataStore(dsName)
	end)
	if ok and res then
		return res
	end
	return nil
end

local function resolveUserName(uid: number): string
	if userNameCache[uid] then
		return userNameCache[uid]
	end
	local p = Players:GetPlayerByUserId(uid)
	if p then
		userNameCache[uid] = p.DisplayName
		return p.DisplayName
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(uid)
	end)
	if ok and typeof(name) == "string" and name ~= "" then
		userNameCache[uid] = name
		return name
	end
	return "Pêcheur #" .. tostring(uid)
end

local function checkDailyReset()
	local today = ProgressionLogic.GetDayKey()
	if today ~= dailyStoreDay then
		dailyStoreDay = today
		memoryStores.DailyHeaviest = {}
		cachedReal.DailyHeaviest = {}
		for _, map in pairs(lastWritten) do
			map.DailyHeaviest = 0
		end
	end
end

local function getPlayerScores(player: Player): { [string]: number }
	local d = DataManager.Get(player)
	if not d then
		return { DailyHeaviest = 0, AllTimeBestValue = 0, AllTimeBestiary = 0 }
	end
	DataManager.EnsureTimeRollovers(d)
	return {
		DailyHeaviest = math.floor(d.DailyHeaviestKg * 10 + 0.5), -- dixiemes de kg (entier pour OrderedDataStore)
		AllTimeBestValue = math.floor(d.BestCatchValue),
		AllTimeBestiary = DataManager.GetBestiaryCount(d),
	}
end

function LeaderboardService.UpdateMemoryForPlayer(player: Player)
	checkDailyReset()
	userNameCache[player.UserId] = player.DisplayName
	local scores = getPlayerScores(player)
	for cat, score in pairs(scores) do
		if score > 0 then
			local prev = memoryStores[cat][player.UserId]
			if not prev or score > prev.Score then
				memoryStores[cat][player.UserId] = { Name = player.DisplayName, Score = score }
			end
		end
	end
end

function LeaderboardService.FlushPlayerScores(player: Player, force: boolean?)
	checkDailyReset()
	if DataManager.IsLoadFailed(player) then
		return
	end
	local uid = player.UserId
	local now = os.clock()
	if not force and (now - (lastWriteTime[uid] or 0)) < WRITE_INTERVAL then
		return
	end
	LeaderboardService.UpdateMemoryForPlayer(player)

	local scores = getPlayerScores(player)
	if not lastWritten[uid] then
		lastWritten[uid] = {}
	end
	local didWrite = false

	for cat, score in pairs(scores) do
		if score > (lastWritten[uid][cat] or 0) then
			local ods = getOrderedStore(cat)
			if ods then
				local ok = pcall(function()
					ods:UpdateAsync(tostring(uid), function(oldVal)
						local prev = if typeof(oldVal) == "number" then oldVal else 0
						return math.max(prev, score)
					end)
				end)
				if ok then
					lastWritten[uid][cat] = score
					didWrite = true
				end
			else
				lastWritten[uid][cat] = score
			end
		end
	end

	if didWrite or force then
		lastWriteTime[uid] = now
	end
end

local function refreshFromDataStores()
	checkDailyReset()
	for _, cat in ipairs({ "DailyHeaviest", "AllTimeBestValue", "AllTimeBestiary" }) do
		local mergedByUid: { [number]: { UserId: number, Name: string, Score: number } } = {}

		-- Ajoute d'abord les scores locaux en memoire
		for uid, entry in pairs(memoryStores[cat]) do
			mergedByUid[uid] = { UserId = uid, Name = entry.Name, Score = entry.Score }
		end

		-- Lit l'OrderedDataStore si disponible (throttle 120s)
		local ods = getOrderedStore(cat)
		if ods then
			local ok, pages = pcall(function()
				return ods:GetSortedAsync(false, 12)
			end)
			if ok and pages then
				local okPage, items = pcall(function()
					return pages:GetCurrentPage()
				end)
				if okPage and typeof(items) == "table" then
					for _, item in ipairs(items) do
						local uid = tonumber(item.key)
						local score = if typeof(item.value) == "number" then item.value else 0
						if uid and score > 0 then
							local prev = mergedByUid[uid]
							if not prev or score > prev.Score then
								mergedByUid[uid] = {
									UserId = uid,
									Name = resolveUserName(uid),
									Score = score,
								}
							end
						end
					end
				end
			end
		end

		local list: { { UserId: number, Name: string, Score: number } } = {}
		for _, v in pairs(mergedByUid) do
			table.insert(list, v)
		end
		cachedReal[cat] = list
	end
end

local function formatCategoryScore(category: string, score: number): string
	if category == "DailyHeaviest" then
		return FormatNumber.FormatWeight(score / 10)
	elseif category == "AllTimeBestValue" then
		return FormatNumber.Abbreviate(score) .. " Pièces"
	else
		return tostring(math.floor(score)) .. " esp."
	end
end

-- Met a jour le panneau 3D pres du ponton de l'ile 1
local function updateWorldBoard()
	local mapFolder = Workspace:FindFirstChild("Map")
	local stations = if mapFolder then mapFolder:FindFirstChild("Stations") else nil
	local board = if stations then stations:FindFirstChild("LeaderboardBoardStation") else nil
	if not board then
		return
	end
	local sgui = board:FindFirstChild("LeaderboardSurface", true)
	if not sgui or not sgui:IsA("SurfaceGui") then
		return
	end
	local bg = sgui:FindFirstChild("Bg")
	if not bg then
		return
	end

	local cats = {
		{ Id = "DailyHeaviest", Title = "CLASSEMENT — PLUS LOURD DU JOUR" },
		{ Id = "AllTimeBestValue", Title = "CLASSEMENT — PLUS BELLE PRISE" },
		{ Id = "AllTimeBestiary", Title = "CLASSEMENT — BESTIAIRE" },
	}
	local info = cats[boardRotateIndex] or cats[1]
	boardRotateIndex = (boardRotateIndex % #cats) + 1

	local header = bg:FindFirstChild("Header")
	local title = if header then header:FindFirstChild("Title") else nil
	if title and title:IsA("TextLabel") then
		title.Text = info.Title
	end

	local rowsFolder = bg:FindFirstChild("Rows")
	if not rowsFolder then
		return
	end

	local top10 = ProgressionLogic.BuildLeaderboardWithAI(cachedReal[info.Id] or {}, info.Id, nil, 0)
	for i = 1, 5 do
		local rowLbl = rowsFolder:FindFirstChild("Row" .. tostring(i))
		if rowLbl and rowLbl:IsA("TextLabel") then
			local entry = top10[i]
			if entry then
				rowLbl.Text = string.format("#%d  %s  —  %s", entry.Rank, entry.Name, formatCategoryScore(info.Id, entry.Score))
			else
				rowLbl.Text = string.format("#%d  —", i)
			end
		end
	end
end

function LeaderboardService.GetSnapshotForPlayer(player: Player): { [string]: any }
	checkDailyReset()
	LeaderboardService.UpdateMemoryForPlayer(player)

	-- Synchronise les joueurs en ligne dans cachedReal (sans ecrire ni relire DataStore)
	for _, p in ipairs(Players:GetPlayers()) do
		LeaderboardService.UpdateMemoryForPlayer(p)
	end

	local myScores = getPlayerScores(player)
	local categories: { [string]: any } = {}

	for _, cat in ipairs({ "DailyHeaviest", "AllTimeBestValue", "AllTimeBestiary" }) do
		-- Fusionne cachedReal + memoire en direct des joueurs du serveur
		local byUid: { [number]: { UserId: number, Name: string, Score: number } } = {}
		for _, e in ipairs(cachedReal[cat] or {}) do
			byUid[e.UserId] = e
		end
		for uid, mem in pairs(memoryStores[cat]) do
			local prev = byUid[uid]
			if not prev or mem.Score > prev.Score then
				byUid[uid] = { UserId = uid, Name = mem.Name, Score = mem.Score }
			end
		end
		local realList: { { UserId: number, Name: string, Score: number } } = {}
		for _, v in pairs(byUid) do
			table.insert(realList, v)
		end

		local top10, nextTarget = ProgressionLogic.BuildLeaderboardWithAI(
			realList,
			cat,
			player.UserId,
			myScores[cat] or 0
		)

		-- Classement en direct du serveur
		local serverList: { { Rank: number, UserId: number, Name: string, Score: number } } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local ps = getPlayerScores(p)
			table.insert(serverList, {
				Rank = 0,
				UserId = p.UserId,
				Name = p.DisplayName,
				Score = ps[cat] or 0,
			})
		end
		table.sort(serverList, function(a, b)
			if a.Score ~= b.Score then
				return a.Score > b.Score
			end
			return a.Name < b.Name
		end)
		for i, r in ipairs(serverList) do
			r.Rank = i
		end

		categories[cat] = {
			Top10 = top10,
			MyScore = myScores[cat] or 0,
			NextToBeat = nextTarget,
			ServerBoard = serverList,
		}
	end

	return categories
end

function LeaderboardService.CleanupPlayer(player: Player)
	LeaderboardService.FlushPlayerScores(player, true)
	lastWritten[player.UserId] = nil
	lastWriteTime[player.UserId] = nil
end

function LeaderboardService.Init()
	-- Lecture initiale puis toutes les 120 s (respect strict du quota OrderedDataStore)
	task.spawn(function()
		refreshFromDataStores()
		updateWorldBoard()

		local lastRead = os.clock()
		local lastBoardTick = os.clock()
		while true do
			task.wait(10)
			local now = os.clock()

			if now - lastRead >= READ_INTERVAL then
				lastRead = now
				for _, p in ipairs(Players:GetPlayers()) do
					LeaderboardService.FlushPlayerScores(p, false)
				end
				refreshFromDataStores()
			end

			if now - lastBoardTick >= 15 then
				lastBoardTick = now
				for _, p in ipairs(Players:GetPlayers()) do
					LeaderboardService.UpdateMemoryForPlayer(p)
				end
				updateWorldBoard()
			end
		end
	end)
end

return LeaderboardService
