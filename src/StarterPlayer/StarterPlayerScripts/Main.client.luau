--!strict
-- StarterPlayerScripts/Main.client.luau
-- Point d'entree client de TideBound (WaitForChild systematique sur tous les modules).

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")
local Remotes = require(RemotesFolder:WaitForChild("Remotes"))

local EffectsController = require(script.Parent:WaitForChild("EffectsController"))
local GuideController = require(script.Parent:WaitForChild("GuideController"))
local UIController = require(script.Parent:WaitForChild("UIController"))

local localPlayer = Players.LocalPlayer
local remotes = Remotes.Get()

-- 1. Initialise les controleurs client
EffectsController.Init()
UIController.Init()
GuideController.Init()

local function applyState(newState: any)
	if typeof(newState) ~= "table" then
		return
	end
	GuideController.SetState(newState)
	UIController.UpdateState(newState)
end

-- 2. Ecoute les mises a jour serveur (etat, effets, meteo, tournoi, annonces globales)
remotes.StateSync.OnClientEvent:Connect(applyState)

remotes.EffectBroadcast.OnClientEvent:Connect(function(eventType: string, payload: any)
	EffectsController.HandleBroadcast(eventType, payload)
	if eventType == "WorldStateSync" then
		UIController.UpdateWorldState(payload)
	elseif eventType == "TournamentSync" then
		UIController.UpdateTournamentState(payload)
	elseif eventType == "GlobalAnnouncement" and typeof(payload) == "table" then
		UIController.ShowAnnouncement(
			tostring(payload.Title or "INFO"),
			tostring(payload.Body or ""),
			if typeof(payload.Kind) == "string" then payload.Kind else nil
		)
	end
end)

-- 3. Declencheurs ProximityPrompt des stations du monde (Marchand, Cannes, Barques, Panneau 3D, Autel Maree)
ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	if player ~= localPlayer then
		return
	end
	local action = prompt:GetAttribute("StationAction")
	if typeof(action) == "string" then
		UIController.HandleStationTrigger(action)
	end
end)

-- 4. Synchronisation initiale explicite
task.spawn(function()
	local ok, res = pcall(function()
		return remotes.ActionRequest:InvokeServer("GetState")
	end)
	if ok and typeof(res) == "table" and res.Ok and res.Data then
		applyState(res.Data)
	end
end)
