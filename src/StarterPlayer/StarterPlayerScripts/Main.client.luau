--!strict
-- StarterPlayerScripts/Main.client.luau
-- Point d'entrée client de TideBound

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local EffectsController = require(script.Parent.EffectsController)
local UIController = require(script.Parent.UIController)

local localPlayer = Players.LocalPlayer
local remotes = Remotes.Get()

EffectsController.Init()
UIController.Init()

remotes.StateSync.OnClientEvent:Connect(function(pState: any)
	if typeof(pState) == "table" then
		UIController.UpdateState(pState)
	end
end)

remotes.WeatherSync.OnClientEvent:Connect(function(w: any)
	UIController.UpdateWeather(w)
end)

remotes.EffectBroadcast.OnClientEvent:Connect(function(eventType: string, payload: any)
	EffectsController.HandleBroadcast(eventType, payload)
	if eventType == "WeatherChanged" and typeof(payload) == "table" then
		UIController.ShowToast((payload.Icon or "🌊") .. " " .. (payload.NameFR or ""), Color3.fromRGB(168, 85, 247))
	end
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt: ProximityPrompt, player: Player)
	if player ~= localPlayer then
		return
	end
	local action = prompt:GetAttribute("StationAction")
	if action == "OpenBag" then
		UIController.OpenModal("Bag")
	elseif action == "OpenShop" then
		UIController.OpenModal("Shop")
	end
end)

-- Synchronisation initiale explicite (zéro race condition)
task.spawn(function()
	local ok, res = pcall(function()
		return remotes.ActionRequest:InvokeServer("GetState")
	end)
	if ok and typeof(res) == "table" and res.Ok and res.Data then
		if res.Data.Player then UIController.UpdateState(res.Data.Player) end
		if res.Data.Weather then UIController.UpdateWeather(res.Data.Weather) end
	end
end)

print("[TideBound] Client initialisé — bonne pêche !")
