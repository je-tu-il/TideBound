--!strict
-- ServerScriptService/Main.server.luau
-- Point d'entrée serveur de TideBound

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local MapBuilder = require(script.Parent.MapBuilder)
local DataManager = require(script.Parent.DataManager)
local FishingService = require(script.Parent.FishingService)
local Economy = require(script.Parent.Economy)
local SelfTest = require(script.Parent.SelfTest)

Remotes.Get()
MapBuilder.Build()
DataManager.Init()
FishingService.Init()
Economy.Init()
SelfTest.Run()

-- Mise à jour live du classement 3D toutes les 5s
task.spawn(function()
	while true do
		task.wait(5)
		local board: { { Name: string, BiggestKg: number, TotalCaught: number } } = {}
		for _, p in ipairs(Players:GetPlayers()) do
			local d = DataManager.Get(p)
			if d then
				table.insert(board, {
					Name = p.DisplayName,
					BiggestKg = d.BiggestCatchKg,
					TotalCaught = d.TotalCaught,
				})
			end
		end
		table.sort(board, function(a, b)
			return a.BiggestKg > b.BiggestKg
		end)
		MapBuilder.UpdateLeaderboard(board)
	end
end)

-- Garde-fou si le joueur nage trop loin sous la surface
task.spawn(function()
	local safePos = GameConfig.BIOMES_BY_ID.sunlit_pier.Center + Vector3.new(0, 6, 14)
	while true do
		task.wait(1.5)
		for _, p in ipairs(Players:GetPlayers()) do
			local char = p.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") and root.Position.Y < -6 then
				root.AssemblyLinearVelocity = Vector3.zero
				root.CFrame = CFrame.new(safePos)
			end
		end
	end
end)

local function onPlayerAdded(player: Player)
	DataManager.LoadPlayer(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.15)
		Economy.ApplyRodVisual(player)
	end)
	task.defer(function()
		DataManager.SyncClient(player)
		if player.Character then
			Economy.ApplyRodVisual(player)
		end
	end)
end

local function onPlayerRemoving(player: Player)
	FishingService.CleanupPlayer(player)
	DataManager.UnloadPlayer(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, p in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, p)
end

print("[TideBound] Serveur prêt — 4 biomes maritimes, 20 poissons, météo dynamique & mini-jeu de pêche actifs !")
