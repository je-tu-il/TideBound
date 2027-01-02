--!strict
-- ServerScriptService/TournamentService.luau
-- Tournoi toutes les 6 minutes, duree 90 s : theme tire au sort, score normalise,
-- 3 rivaux IA etiquetes (IA) quand moins de 4 humains, battables ~1 fois sur 2,
-- participation directe en pechant sans teleportation, podium et recompense pour tous.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local ProgressionLogic = require(ReplicatedStorage.Modules.ProgressionLogic)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)

export type TournamentEntry = {
	UserId: number,
	Name: string,
	Score: number,
	Catches: number,
	IsAI: boolean,
	TargetFinalScore: number?,
}

local TournamentService = {}

local active = false
local tournamentId = 0
local currentTheme = GameConfig.TOURNAMENT.Themes[1]
local targetSpeciesId: string? = nil
local targetSpeciesName: string? = nil
local endsAt = 0
local nextStartAt = os.clock() + GameConfig.TOURNAMENT.FirstStartDelay
local entries: { [string]: TournamentEntry } = {}
local lastPodium: { { Rank: number, Name: string, Score: number, IsAI: boolean, RewardText: string } } = {}
local lastThemeName = ""
-- Niveau des rivaux IA par theme, ajuste apres chaque tournoi selon le meilleur vrai joueur
local rivalScale: { [string]: number } = {}
local currentTopTarget = 1

local AI_RIVAL_NAMES = {
	"Capitaine Corail (IA)",
	"Mousse Léo (IA)",
	"Nérée (IA)",
}

local function buildSortedBoard(): { { Rank: number, UserId: number, Name: string, Score: number, Catches: number, IsAI: boolean } }
	local list: { { Rank: number, UserId: number, Name: string, Score: number, Catches: number, IsAI: boolean } } = {}
	for _, e in pairs(entries) do
		table.insert(list, {
			Rank = 0,
			UserId = e.UserId,
			Name = e.Name,
			Score = math.floor(e.Score + 0.5),
			Catches = e.Catches,
			IsAI = e.IsAI,
		})
	end
	table.sort(list, function(a, b)
		if a.Score ~= b.Score then
			return a.Score > b.Score
		end
		return a.Name < b.Name
	end)
	for i, row in ipairs(list) do
		row.Rank = i
	end
	return list
end

function TournamentService.GetSnapshot(): { [string]: any }
	local now = os.clock()
	return {
		Active = active,
		TournamentId = tournamentId,
		ThemeId = currentTheme.Id,
		ThemeNameFR = currentTheme.NameFR,
		ThemeDescFR = if currentTheme.Id == "target_species" and targetSpeciesName
			then ("Attrape des " .. targetSpeciesName .. " pour un gros bonus !")
			else currentTheme.DescFR,
		TargetSpeciesId = targetSpeciesId,
		TargetSpeciesName = targetSpeciesName,
		TimeLeft = if active then math.max(0, math.floor(endsAt - now)) else 0,
		NextStartIn = if not active then math.max(0, math.floor(nextStartAt - now)) else 0,
		Board = buildSortedBoard(),
		LastPodium = lastPodium,
		LastThemeName = lastThemeName,
	}
end

local function broadcastTournament()
	Remotes.Get().EffectBroadcast:FireAllClients("TournamentSync", TournamentService.GetSnapshot())
end

local function pickTargetSpecies(): (string, string)
	-- Choisit une espece commune/peu commune de la Baie pour qu'un debutant puisse toujours jouer
	local pool = { "sardine", "clownfish", "silver_mackerel", "tropical_tang", "sun_puffer" }
	local chosenId = pool[math.random(1, #pool)]
	local def = FishCatalog.BY_ID[chosenId]
	return chosenId, if def then def.NameFR else "Sardine Dorée"
end

local function startTournament()
	tournamentId += 1
	active = true
	entries = {}

	local themes = GameConfig.TOURNAMENT.Themes
	currentTheme = themes[math.random(1, #themes)]
	if currentTheme.Id == "target_species" then
		targetSpeciesId, targetSpeciesName = pickTargetSpecies()
	else
		targetSpeciesId = nil
		targetSpeciesName = nil
	end

	endsAt = os.clock() + GameConfig.TOURNAMENT.DurationSeconds

	local humans = Players:GetPlayers()
	for _, p in ipairs(humans) do
		entries["P_" .. tostring(p.UserId)] = {
			UserId = p.UserId,
			Name = p.DisplayName,
			Score = 0,
			Catches = 0,
			IsAI = false,
		}
	end

	-- Si moins de 4 humains, ajoute 3 rivaux IA etiquetes aux scores plausibles (battables ~1 fois sur 2)
	if #humans < GameConfig.TOURNAMENT.MinHumansBeforeAI then
		local baseRange: { number }
		if currentTheme.Id == "heaviest" then
			baseRange = { 135, 175, 220 }
		elseif currentTheme.Id == "most_catches" then
			baseRange = { 400, 600, 850 }
		elseif currentTheme.Id == "highest_value" then
			baseRange = { 90, 155, 240 }
		else
			baseRange = { 180, 310, 460 }
		end

		local scale = rivalScale[currentTheme.Id] or 1
		currentTopTarget = baseRange[3]
		for i = 1, GameConfig.TOURNAMENT.AIRivalCount do
			local jitter = 0.85 + math.random() * 0.30
			entries["AI_" .. tostring(i)] = {
				UserId = -i,
				Name = AI_RIVAL_NAMES[i],
				Score = 0,
				Catches = 0,
				IsAI = true,
				TargetFinalScore = math.floor(baseRange[i] * scale * jitter),
			}
		end
	end

	broadcastTournament()
	Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
		Title = "TOURNOI EN COURS (90 s) !",
		Body = "Thème : " .. currentTheme.NameFR .. " — Pêche pour participer !",
		Kind = "Tournament",
	})
end

local function finishTournament()
	active = false
	nextStartAt = os.clock() + GameConfig.TOURNAMENT.IntervalSeconds
	local board = buildSortedBoard()
	lastThemeName = currentTheme.NameFR
	lastPodium = {}

	-- Les prochains rivaux se calent sur le niveau reel des joueurs presents
	local bestReal = 0
	for _, row in ipairs(board) do
		if not row.IsAI and row.Catches > 0 then
			bestReal = math.max(bestReal, row.Score)
		end
	end
	if bestReal > 0 and currentTopTarget > 1 then
		local previous = rivalScale[currentTheme.Id] or 1
		rivalScale[currentTheme.Id] = math.clamp(previous * 0.4 + (bestReal / currentTopTarget) * 0.6, 0.6, 2.5)
	end

	local rankRewards = {
		[1] = { Coins = 450, BaitId = "glow_lure", BaitQty = 3, Label = "450 Pièces + 3 Leurres" },
		[2] = { Coins = 280, BaitId = "shrimp_bait", BaitQty = 3, Label = "280 Pièces + 3 Crevettes" },
		[3] = { Coins = 180, BaitId = "shrimp_bait", BaitQty = 2, Label = "180 Pièces + 2 Crevettes" },
	}
	local participationReward = { Coins = 110, BaitId = "worm_bait", BaitQty = 3, Label = "110 Pièces + 3 Vers" }

	for idx, row in ipairs(board) do
		local rw = rankRewards[idx] or participationReward
		if idx <= 3 then
			table.insert(lastPodium, {
				Rank = idx,
				Name = row.Name,
				Score = row.Score,
				IsAI = row.IsAI,
				RewardText = rw.Label,
			})
		end

		if not row.IsAI and row.Catches > 0 then
			local player = Players:GetPlayerByUserId(row.UserId)
			if player then
				local d = DataManager.Get(player)
				if d then
					-- Recompense pour tous les participants !
					local rebirthScale = ProgressionLogic.GetRebirthValueMult(d.Rebirths)
					local coinsWon = math.floor(rw.Coins * rebirthScale)
					d.Coins += coinsWon
					d.Baits[rw.BaitId] = (d.Baits[rw.BaitId] or 0) + rw.BaitQty
					DataManager.MarkDirty(player)
					DataManager.SyncClient(player)
					Remotes.Get().EffectBroadcast:FireClient(player, "GlobalAnnouncement", {
						Title = string.format("TOURNOI : TU FINIS #%d !", idx),
						Body = string.format("+%d Pièces et %d appâts", coinsWon, rw.BaitQty),
						Kind = "Tournament",
					})
				end
			end
		end
	end

	broadcastTournament()
	local winnerName = if lastPodium[1] then lastPodium[1].Name else "Personne"
	Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
		Title = "FIN DU TOURNOI !",
		Body = "Vainqueur : " .. winnerName .. " — Récompenses distribuées !",
		Kind = "Tournament",
	})
end

function TournamentService.RecordCatch(
	player: Player,
	fishDef: FishCatalog.FishDef,
	weightKg: number,
	mutationId: string,
	rodWeightBonus: number,
	inSchool: boolean
)
	if not active then
		return
	end
	local key = "P_" .. tostring(player.UserId)
	local e = entries[key]
	if not e then
		e = {
			UserId = player.UserId,
			Name = player.DisplayName,
			Score = 0,
			Catches = 0,
			IsAI = false,
		}
		entries[key] = e
	end

	local pts = ProgressionLogic.ComputeTournamentCatchPoints(
		currentTheme.Id,
		targetSpeciesId,
		fishDef,
		weightKg,
		mutationId,
		rodWeightBonus,
		inSchool
	)

	if e.Catches == 0 then
		DataManager.IncrementDailyProgress(player, "DailyTournament", 1)
	end
	e.Catches += 1

	if currentTheme.Id == "heaviest" or currentTheme.Id == "highest_value" then
		-- Meilleure prise normalisee du tournoi
		if pts > e.Score then
			e.Score = pts
		end
	else
		-- Cumul (le plus de prises / espece cible)
		e.Score += pts
	end

	broadcastTournament()
end

function TournamentService.Init()
	nextStartAt = os.clock() + GameConfig.TOURNAMENT.FirstStartDelay

	task.spawn(function()
		while true do
			task.wait(3)
			local now = os.clock()

			if not active then
				if now >= nextStartAt then
					startTournament()
				end
			else
				-- Fait progresser de facon plausible les rivaux IA pendant les 90 s
				local elapsed = GameConfig.TOURNAMENT.DurationSeconds - math.max(0, endsAt - now)
				local frac = math.clamp(elapsed / GameConfig.TOURNAMENT.DurationSeconds, 0, 1)
				local dirtyBoard = false

				for _, e in pairs(entries) do
					if e.IsAI and e.TargetFinalScore then
						if math.random() < 0.42 then
							if currentTheme.Id == "heaviest" or currentTheme.Id == "highest_value" then
								local candidate = math.floor(e.TargetFinalScore * (0.45 + frac * 0.58 * (0.85 + math.random() * 0.25)))
								if candidate > e.Score then
									e.Score = candidate
									e.Catches += 1
									dirtyBoard = true
								end
							else
								local targetNow = math.floor(e.TargetFinalScore * frac)
								if targetNow > e.Score then
									e.Score = targetNow
									e.Catches += 1
									dirtyBoard = true
								end
							end
						end
					end
				end

				if now >= endsAt then
					finishTournament()
				elseif dirtyBoard then
					broadcastTournament()
				end
			end
		end
	end)
end

return TournamentService
