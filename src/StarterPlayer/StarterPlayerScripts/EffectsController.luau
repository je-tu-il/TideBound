--!strict
-- StarterPlayerScripts/EffectsController.luau
-- Flotteur 3D + fil de pêche tendu, éclaboussures/ondulations d'eau, sons + Mute et camera shake.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage.Config.Sounds)

local localPlayer = Players.LocalPlayer

local EffectsController = {}

local isMuted = false
local shakeAmt = 0
local activeBobber: Part? = nil
local activeLine: Part? = nil
local bobberBasePos = Vector3.zero

function EffectsController.SetMuted(muted: boolean)
	isMuted = muted
end

function EffectsController.IsMuted(): boolean
	return isMuted
end

function EffectsController.PlaySound(name: string, pitchOffset: number?)
	if isMuted then
		return
	end
	local def = Sounds[name]
	if not def or def.Id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume
	s.PlaybackSpeed = math.clamp(def.Pitch + (pitchOffset or 0), 0.5, 2.2)
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(4, function()
		if s.Parent then s:Destroy() end
	end)
end

function EffectsController.AddShake(v: number)
	shakeAmt = math.min(1.0, math.max(shakeAmt, v))
end

function EffectsController.SpawnWaterRipple(pos: Vector3, color: Color3, maxDiameter: number)
	local ring = Instance.new("Part")
	ring.Name = "WaterRipple"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Anchored = true
	ring.CanCollide = false
	ring.Size = Vector3.new(0.25, 1.5, 1.5)
	ring.CFrame = CFrame.new(pos.X, 3.5, pos.Z) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(
		ring,
		TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.15, maxDiameter, maxDiameter), Transparency = 1 }
	):Play()
	task.delay(0.7, function()
		if ring.Parent then ring:Destroy() end
	end)
end

function EffectsController.ShowBobber(pos: Vector3)
	EffectsController.ClearBobber()
	bobberBasePos = Vector3.new(pos.X, 3.5, pos.Z)

	local b = Instance.new("Part")
	b.Name = "FishingBobber"
	b.Shape = Enum.PartType.Ball
	b.Material = Enum.Material.Neon
	b.Color = Color3.fromRGB(244, 63, 94)
	b.Size = Vector3.new(1.2, 1.2, 1.2)
	b.Anchored = true
	b.CanCollide = false
	b.Position = bobberBasePos
	b.Parent = Workspace
	activeBobber = b

	local line = Instance.new("Part")
	line.Name = "FishingLine"
	line.Material = Enum.Material.Neon
	line.Color = Color3.fromRGB(224, 242, 254)
	line.Transparency = 0.35
	line.Anchored = true
	line.CanCollide = false
	line.Size = Vector3.new(0.08, 0.08, 4)
	line.Parent = Workspace
	activeLine = line

	EffectsController.SpawnWaterRipple(bobberBasePos, Color3.fromRGB(186, 230, 253), 10)
end

function EffectsController.ClearBobber()
	if activeBobber then
		activeBobber:Destroy()
		activeBobber = nil
	end
	if activeLine then
		activeLine:Destroy()
		activeLine = nil
	end
end

function EffectsController.HandleBroadcast(eventType: string, payload: any)
	if eventType == "CastSplash" and typeof(payload) == "table" then
		if typeof(payload.Position) == "Vector3" then
			EffectsController.SpawnWaterRipple(payload.Position, Color3.fromRGB(186, 230, 253), 9)
		end
		if payload.PlayerUserId == localPlayer.UserId then
			EffectsController.PlaySound("CastSplash")
		end
	elseif eventType == "FishCaught" and typeof(payload) == "table" then
		local col = payload.Color or Color3.fromRGB(56, 189, 248)
		if typeof(payload.Position) == "Vector3" then
			EffectsController.SpawnWaterRipple(payload.Position, col, 16)
		end
		if payload.PlayerUserId == localPlayer.UserId then
			local big = payload.Rarity == "Legendary" or payload.Rarity == "Mythic" or payload.Rarity == "Secret"
			EffectsController.PlaySound(if big then "CatchMythic" else "CatchSuccess")
			EffectsController.AddShake(if big then 0.55 else 0.22)
		end
	elseif eventType == "WeatherChanged" then
		EffectsController.PlaySound("WeatherShift")
	end
end

function EffectsController.Init()
	RunService.RenderStepped:Connect(function(dt: number)
		if shakeAmt > 0.005 then
			local cam = Workspace.CurrentCamera
			if cam then
				cam.CFrame = cam.CFrame * CFrame.new((math.random() - 0.5) * shakeAmt * 0.55, (math.random() - 0.5) * shakeAmt * 0.55, 0)
			end
			shakeAmt = math.max(0, shakeAmt - dt * 2.5)
		end

		if activeBobber and activeBobber.Parent then
			local bobY = math.sin(os.clock() * 4.5) * 0.3
			local bPos = bobberBasePos + Vector3.new(0, bobY, 0)
			activeBobber.Position = bPos

			if activeLine and activeLine.Parent then
				local char = localPlayer.Character
				local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
				if root and root:IsA("BasePart") then
					local startP = root.Position + root.CFrame.LookVector * 3 + Vector3.new(0, 2.5, 0)
					local d = (bPos - startP).Magnitude
					if d > 0.2 then
						activeLine.Size = Vector3.new(0.08, 0.08, d)
						activeLine.CFrame = CFrame.lookAt((startP + bPos) * 0.5, bPos)
					end
				end
			end
		end
	end)
end

return EffectsController
