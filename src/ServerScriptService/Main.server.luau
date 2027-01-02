--!strict
-- ServerScriptService/Main.server.luau
-- Point d'entree serveur de TideBound

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local MapBuilder = require(script.Parent.MapBuilder)
local DataManager = require(script.Parent.DataManager)
local WorldEventsService = require(script.Parent.WorldEventsService)
local TournamentService = require(script.Parent.TournamentService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local FishingService = require(script.Parent.FishingService)
local Economy = require(script.Parent.Economy)
local SelfTest = require(script.Parent.SelfTest)

Remotes.Get()
MapBuilder.Build(Workspace)
DataManager.Init()
WorldEventsService.Init()
TournamentService.Init()
LeaderboardService.Init()
FishingService.Init()
Economy.Init()
SelfTest.Run()

-- Garde-fou si un joueur tombe tres loin sous l'eau
task.spawn(function()
	while true do
		task.wait(1.5)
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") and root.Position.Y < -14 then
				local d = DataManager.Get(p)
				local biomeId = if d then d.CurrentBiome else "sunlit_bay"
				local biome = GameConfig.BIOMES_BY_ID[biomeId] or GameConfig.BIOMES[1]
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = CFrame.new(biome.SpawnPos + Vector3.new(0, 1.5, 0))
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	DataManager.LoadPlayer(player)
	LeaderboardService.UpdateMemoryForPlayer(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.15)
		Economy.ApplyRodVisual(player)
	end)
	task.defer(function()
		DataManager.SyncClient(player)
		local r = Remotes.Get()
		r.EffectBroadcast:FireClient(player, "WorldStateSync", WorldEventsService.GetSnapshot())
		r.EffectBroadcast:FireClient(player, "TournamentSync", TournamentService.GetSnapshot())
		if player.Character then
			Economy.ApplyRodVisual(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	FishingService.CleanupPlayer(player)
	LeaderboardService.CleanupPlayer(player)
	DataManager.UnloadPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end
