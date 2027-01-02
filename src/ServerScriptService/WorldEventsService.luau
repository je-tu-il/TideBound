--!strict
-- ServerScriptService/WorldEventsService.luau
-- Gere la meteo cyclique (Ciel Radieux, Pluie, Brume, Nuit Etoilee),
-- les Bancs de poissons bouillonnants et le passage du Leviathan en plusieurs phases
-- (solo possible, plus rapide a plusieurs).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

export type SchoolState = {
	Active: boolean,
	BiomeId: string,
	Position: Vector3,
	Radius: number,
	EndsAt: number,
}

export type LeviathanState = {
	Active: boolean,
	BiomeId: string,
	Center: Vector3,
	Radius: number,
	CurrentPhase: number,
	MaxPhases: number,
	HP: number,
	MaxHP: number,
	EndsAt: number,
	Contributors: { [number]: boolean },
}

local WorldEventsService = {}

local weatherIndex = 1
local weatherEndsAt = os.clock() + GameConfig.WEATHERS[1].DurationSec

local school: SchoolState = {
	Active = false,
	BiomeId = "sunlit_bay",
	Position = Vector3.new(0, 0.2, -78),
	Radius = 24,
	EndsAt = 0,
}

local leviathan: LeviathanState = {
	Active = false,
	BiomeId = "sunlit_bay",
	Center = Vector3.new(0, 0.2, -84),
	Radius = 32,
	CurrentPhase = 1,
	MaxPhases = 3,
	HP = 3,
	MaxHP = 3,
	EndsAt = 0,
	Contributors = {},
}

local nextEventAt = os.clock() + 30
local eventToggle = 0

function WorldEventsService.GetCurrentWeather(): GameConfig.WeatherDef
	return GameConfig.WEATHERS[weatherIndex] or GameConfig.WEATHERS[1]
end

function WorldEventsService.IsPositionInSchool(pos: Vector3): boolean
	if not school.Active then
		return false
	end
	local dx = pos.X - school.Position.X
	local dz = pos.Z - school.Position.Z
	return (dx * dx + dz * dz) <= (school.Radius * school.Radius)
end

function WorldEventsService.IsPositionNearLeviathan(pos: Vector3, biomeId: string): boolean
	if not leviathan.Active or leviathan.BiomeId ~= biomeId then
		return false
	end
	local dx = pos.X - leviathan.Center.X
	local dz = pos.Z - leviathan.Center.Z
	return (dx * dx + dz * dz) <= ((leviathan.Radius + 16) * (leviathan.Radius + 16))
end

function WorldEventsService.GetSnapshot(): { [string]: any }
	local w = WorldEventsService.GetCurrentWeather()
	local now = os.clock()
	return {
		WeatherId = w.Id,
		WeatherNameFR = w.NameFR,
		WeatherDescFR = w.DescFR,
		WeatherTimeLeft = math.max(0, math.floor(weatherEndsAt - now)),
		IsNight = w.IsNight,
		School = {
			Active = school.Active,
			BiomeId = school.BiomeId,
			Position = school.Position,
			Radius = school.Radius,
			TimeLeft = if school.Active then math.max(0, math.floor(school.EndsAt - now)) else 0,
		},
		Leviathan = {
			Active = leviathan.Active,
			BiomeId = leviathan.BiomeId,
			Center = leviathan.Center,
			Radius = leviathan.Radius,
			CurrentPhase = leviathan.CurrentPhase,
			MaxPhases = leviathan.MaxPhases,
			HP = leviathan.HP,
			MaxHP = leviathan.MaxHP,
			TimeLeft = if leviathan.Active then math.max(0, math.floor(leviathan.EndsAt - now)) else 0,
		},
	}
end

local function broadcastWorldState()
	Remotes.Get().EffectBroadcast:FireAllClients("WorldStateSync", WorldEventsService.GetSnapshot())
end

local function spawnSchool()
	-- Place le banc devant le ponton d'une ile occupee (ou Baie Ensoleillee par defaut)
	local biome = GameConfig.BIOMES_BY_ID.sunlit_bay
	local playerCount = #Players:GetPlayers()
	if playerCount > 0 then
		local chosen = GameConfig.BIOMES[math.random(1, 2)]
		if chosen then
			biome = chosen
		end
	end
	local sideOffset = (math.random() - 0.5) * 26
	school.Active = true
	school.BiomeId = biome.Id
	school.Position = biome.DockEnd + biome.DockDir * 20 + Vector3.new(sideOffset, 0.2, 0)
	school.Radius = 24
	school.EndsAt = os.clock() + 80
	broadcastWorldState()
	Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
		Title = "BANC DE POISSONS !",
		Body = "Un banc bouillonnant apparaît devant " .. biome.NameFR .. " (chance x2) !",
		Kind = "Event",
	})
end

local function spawnLeviathan()
	local biome = GameConfig.BIOMES_BY_ID.sunlit_bay
	local humans = #Players:GetPlayers()
	-- Seul possible (3 ferrages), plus facile a plusieurs (progression partagee, PV adaptes)
	local maxHP = if humans <= 1 then 3 else math.min(6, 2 + humans)
	leviathan.Active = true
	leviathan.BiomeId = biome.Id
	leviathan.Center = biome.DockEnd + biome.DockDir * 26
	leviathan.Radius = 32
	leviathan.MaxPhases = 3
	leviathan.CurrentPhase = 1
	leviathan.MaxHP = maxHP
	leviathan.HP = maxHP
	leviathan.EndsAt = os.clock() + 135
	leviathan.Contributors = {}
	broadcastWorldState()
	Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
		Title = "PASSAGE DU LÉVIATHAN !",
		Body = "Un Léviathan rôde devant " .. biome.NameFR .. " ! Pêche vers lui (3 phases).",
		Kind = "Leviathan",
	})
end

-- Appele par FishingService quand un joueur reussit un ferrage a portee du Leviathan.
-- Retourne (hitLeviathan, defeated, contributorUserIds)
function WorldEventsService.RecordLeviathanHit(player: Player, damage: number?): (boolean, boolean, { number })
	if not leviathan.Active then
		return false, false, {}
	end
	local dmg = math.max(1, damage or 1)
	leviathan.Contributors[player.UserId] = true
	leviathan.HP = math.max(0, leviathan.HP - dmg)

	local progressRatio = 1 - (leviathan.HP / math.max(1, leviathan.MaxHP))
	leviathan.CurrentPhase = math.clamp(math.floor(progressRatio * leviathan.MaxPhases) + 1, 1, leviathan.MaxPhases)

	if leviathan.HP <= 0 then
		leviathan.Active = false
		local ids: { number } = {}
		for uid in pairs(leviathan.Contributors) do
			table.insert(ids, uid)
		end
		leviathan.Contributors = {}
		nextEventAt = os.clock() + 65
		broadcastWorldState()
		return true, true, ids
	end

	broadcastWorldState()
	return true, false, {}
end

function WorldEventsService.Init()
	weatherIndex = 1
	weatherEndsAt = os.clock() + GameConfig.WEATHERS[1].DurationSec
	nextEventAt = os.clock() + 30

	task.spawn(function()
		while true do
			task.wait(2)
			local now = os.clock()
			local changed = false

			-- Cycle meteo
			if now >= weatherEndsAt then
				weatherIndex = (weatherIndex % #GameConfig.WEATHERS) + 1
				local w = GameConfig.WEATHERS[weatherIndex]
				weatherEndsAt = now + w.DurationSec
				changed = true
				Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
					Title = "MÉTÉO : " .. w.NameFR,
					Body = w.DescFR,
					Kind = "Weather",
				})
			end

			-- Fin banc / Leviathan
			if school.Active and now >= school.EndsAt then
				school.Active = false
				nextEventAt = now + 45
				changed = true
			end
			if leviathan.Active and now >= leviathan.EndsAt then
				leviathan.Active = false
				leviathan.Contributors = {}
				nextEventAt = now + 45
				changed = true
			end

			-- Demarrage du prochain evenement maritime (alternance Banc / Leviathan)
			if not school.Active and not leviathan.Active and now >= nextEventAt then
				eventToggle += 1
				if eventToggle % 2 == 1 then
					spawnSchool()
				else
					spawnLeviathan()
				end
				changed = false -- deja diffuse
			end

			if changed then
				broadcastWorldState()
			end
		end
	end)
end

return WorldEventsService
