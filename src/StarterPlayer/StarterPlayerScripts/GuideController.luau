--!strict
-- StarterPlayerScripts/GuideController.luau
-- Guidage du nouveau joueur par faisceau (Beam) des les 5 premieres secondes :
-- 1) vers le bout du ponton pour attraper ses premiers poissons
-- 2) vers la Cabane du Marchand pour vendre ses prises
-- 3) vers l'Echoppe des Cannes des qu'il peut acheter la 2e canne (120 Pieces)
-- puis se masque automatiquement une fois la boucle maitrisee.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))

local localPlayer = Players.LocalPlayer

local GuideController = {}

local currentState: any = nil
local guideBeam: Beam? = nil
local startAttachment: Attachment? = nil
local endPart: Part? = nil
local endAttachment: Attachment? = nil
local targetRing: Part? = nil
local forcePierUntil = 0

local secondRodCost = if Gear.RODS[2] then Gear.RODS[2].CostCoins else 120

function GuideController.SetState(state: any)
	currentState = state
end

-- Active temporairement le faisceau vers le ponton de l'ile courante (ex: lancer hors du bord de l'eau)
function GuideController.PointToPier(durationSeconds: number?)
	forcePierUntil = math.max(forcePierUntil, os.clock() + (durationSeconds or 8))
end

local function ensureGuideObjects(): boolean
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return false
	end

	if not startAttachment or startAttachment.Parent ~= root then
		if startAttachment then
			startAttachment:Destroy()
		end
		local att = Instance.new("Attachment")
		att.Name = "GuideStartAttachment"
		att.Position = Vector3.new(0, 0.4, 0)
		att.Parent = root
		startAttachment = att
	end

	if not endPart or not endPart.Parent then
		local p = Instance.new("Part")
		p.Name = "GuideBeamTarget"
		p.Anchored = true
		p.CanCollide = false
		p.CastShadow = false
		p.Transparency = 1
		p.Size = Vector3.new(0.5, 0.5, 0.5)
		p.Parent = Workspace
		endPart = p

		local att = Instance.new("Attachment")
		att.Name = "GuideEndAttachment"
		att.Parent = p
		endAttachment = att

		local ring = Instance.new("Part")
		ring.Name = "GuideTargetBeacon"
		ring.Shape = Enum.PartType.Cylinder
		ring.Material = Enum.Material.Neon
		ring.Color = Color3.fromRGB(255, 214, 64)
		ring.Size = Vector3.new(0.24, 2.4, 2.4)
		ring.Anchored = true
		ring.CanCollide = false
		ring.CastShadow = false
		ring.Transparency = 0.2
		ring.Parent = p
		targetRing = ring
	end

	if not guideBeam or guideBeam.Parent ~= root then
		if guideBeam then
			guideBeam:Destroy()
		end
		local beam = Instance.new("Beam")
		beam.Name = "NewPlayerGuideBeam"
		beam.Attachment0 = startAttachment
		beam.Attachment1 = endAttachment
		beam.FaceCamera = true
		beam.Width0 = 0.52
		beam.Width1 = 0.52
		beam.Segments = 10
		beam.LightEmission = 0.6
		beam.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 232, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 178, 42)),
		})
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(0.5, 0.10),
			NumberSequenceKeypoint.new(1, 0.20),
		})
		beam.Enabled = false
		beam.Parent = root
		guideBeam = beam
	end

	return true
end

local function findStationPos(stationName: string): Vector3?
	local mapFolder = Workspace:FindFirstChild("Map")
	local stations = if mapFolder then mapFolder:FindFirstChild("Stations") else nil
	local target = if stations then stations:FindFirstChild(stationName) else nil
	if not target then
		return nil
	end
	if target:IsA("Model") then
		return target:GetPivot().Position + Vector3.new(0, 2.6, 0)
	elseif target:IsA("BasePart") then
		return target.Position + Vector3.new(0, 1.4, 0)
	end
	return nil
end

local function findCurrentPierPos(): Vector3?
	local biomeId = if currentState and typeof(currentState.CurrentBiome) == "string"
		then currentState.CurrentBiome
		else "sunlit_bay"
	if biomeId == "sunlit_bay" then
		local marker = findStationPos("PierGuideTarget")
		if marker then
			return marker
		end
	end
	local biome = GameConfig.BIOMES_BY_ID[biomeId] or GameConfig.BIOMES[1]
	return biome.DockEnd + Vector3.new(0, 1.8, 0)
end

local function computeGuideTarget(): Vector3?
	if os.clock() < forcePierUntil then
		return findCurrentPierPos()
	end

	if not currentState then
		return findCurrentPierPos()
	end

	local rodsOwned = currentState.RodsOwnedCount or 1
	if rodsOwned >= 2 then
		return nil
	end

	local coins = currentState.Coins or 0
	local invCount = if typeof(currentState.Inventory) == "table" then #currentState.Inventory else 0
	local totalSold = currentState.TotalSold or 0

	-- Des que la 2e canne est achetable -> Echoppe des Cannes
	if coins >= secondRodCost then
		return findStationPos("RodStallStation")
	end

	-- Si le joueur a au moins 2 prises (ou 1 prise et n'a encore jamais vendu) -> Cabane du Marchand
	if (totalSold == 0 and invCount >= 2) or invCount >= 4 then
		return findStationPos("FishHutStation")
	end

	-- Sinon -> bout du ponton pour pecher
	return findCurrentPierPos()
end

function GuideController.Init()
	localPlayer.CharacterAdded:Connect(function()
		task.wait(0.3)
		ensureGuideObjects()
	end)

	task.spawn(function()
		while true do
			task.wait(0.35)
			if not ensureGuideObjects() then
				continue
			end
			local char = localPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if not root or not root:IsA("BasePart") or not guideBeam or not endPart then
				continue
			end

			local targetPos = computeGuideTarget()
			if targetPos then
				-- Masque discretement si le joueur est deja au point vise (< 7 studs)
				if (targetPos - root.Position).Magnitude < 7.0 then
					guideBeam.Enabled = false
					if targetRing then
						targetRing.Transparency = 1
					end
				else
					endPart.Position = targetPos
					if targetRing then
						targetRing.CFrame = CFrame.new(targetPos.X, targetPos.Y - 1.4, targetPos.Z) * CFrame.Angles(0, 0, math.rad(90))
						targetRing.Transparency = 0.25
					end
					guideBeam.Enabled = true
				end
			else
				guideBeam.Enabled = false
				if targetRing then
					targetRing.Transparency = 1
				end
			end
		end
	end)
end

return GuideController
