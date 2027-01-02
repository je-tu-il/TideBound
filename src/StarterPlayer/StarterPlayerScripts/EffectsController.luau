--!strict
-- StarterPlayerScripts/EffectsController.luau
-- Effets visuels et sonores reactifs (< 0.1s) de TideBound :
-- - Bouchon + ligne de peche (Beam) en arc, splash d'eau, alerte "!"
-- - Poisson 3D avec variations (teinte, taille, accessoires, mutations)
-- - Meteo visible (Pluie, Brume, Nuit Etoilee lisible), Banc de poissons bouillonnant,
--   et Leviathan 3D nageant en cercle devant le ponton.

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local Sounds = require(ConfigFolder:WaitForChild("Sounds"))
local AssetLoader = require(ModulesFolder:WaitForChild("AssetLoader"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))

local localPlayer = Players.LocalPlayer

local EffectsController = {}

local shakeAmt = 0
local activeBobber: Model? = nil
local activeBobberPart: Part? = nil
local activeLineBeam: Beam? = nil
local activeFallbackAtt: Attachment? = nil
local activeBiteGui: BillboardGui? = nil
local bobberState: "None" | "Flying" | "Floating" | "Biting" = "None"
local bobberWaterPos = Vector3.zero
local biteDipOffset = 0

-- Etat visuel meteo & evenements
local currentWeatherId = "Clear"
local rainPart: Part? = nil
local rainEmitter: ParticleEmitter? = nil

local schoolVisual: Folder? = nil
local schoolCenter = Vector3.zero
local schoolActive = false
local schoolSplashTimer = 0

local leviathanModel: Model? = nil
local leviathanCenter = Vector3.zero
local leviathanRadius = 26
local leviathanActive = false
local leviathanLabel: TextLabel? = nil

-- Joue un son UNIQUEMENT s'il existe avec un ID non vide dans Config/Sounds.luau
function EffectsController.PlaySound(soundName: string, pitchOffset: number?)
	local def = Sounds[soundName]
	if not def or typeof(def.Id) ~= "string" or def.Id == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = def.Id
	s.Volume = def.Volume or 0.5
	s.PlaybackSpeed = math.clamp((def.Pitch or 1) + (pitchOffset or 0), 0.5, 2.0)
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function()
		s:Destroy()
	end)
	task.delay(5, function()
		if s.Parent then
			s:Destroy()
		end
	end)
end

local function tryStartMusic()
	local def = Sounds.Musique
	if not def or typeof(def.Id) ~= "string" or def.Id == "" then
		return
	end
	if SoundService:FindFirstChild("TideBoundMusic") then
		return
	end
	local m = Instance.new("Sound")
	m.Name = "TideBoundMusic"
	m.SoundId = def.Id
	m.Volume = math.min(0.35, def.Volume or 0.25)
	m.Looped = true
	m.Parent = SoundService
	m:Play()
end

function EffectsController.AddShake(v: number)
	shakeAmt = math.min(0.75, math.max(shakeAmt, v))
end

function EffectsController.SpawnFloatingText(worldPos: Vector3, text: string, color: Color3, isBig: boolean?)
	local anchor = Instance.new("Part")
	anchor.Name = "FloatingTextAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Position = worldPos + Vector3.new((math.random() - 0.5) * 2.0, 3.2, (math.random() - 0.5) * 2.0)
	anchor.Parent = Workspace

	local gui = Instance.new("BillboardGui")
	gui.Size = if isBig then UDim2.new(0, 175, 0, 44) else UDim2.new(0, 120, 0, 32)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 40
	gui.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(0.5, 0.5)
	lbl.AnchorPoint = Vector2.new(0.5, 0.5)
	lbl.Position = UDim2.fromScale(0.5, 0.5)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = color
	lbl.TextStrokeColor3 = Color3.fromRGB(28, 34, 48)
	lbl.TextStrokeTransparency = 0.1
	lbl.TextScaled = true
	lbl.Parent = gui

	TweenService:Create(lbl, TweenInfo.new(0.14, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(1, 1) }):Play()
	TweenService:Create(anchor, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = anchor.Position + Vector3.new(0, 3.8, 0) }):Play()

	task.delay(0.45, function()
		if lbl.Parent then
			TweenService:Create(lbl, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
	task.delay(0.9, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

function EffectsController.SpawnWaterSplash(pos: Vector3, accentColor: Color3?, ringSize: number?, dropCount: number?)
	local waterPos = Vector3.new(pos.X, 0.18, pos.Z)
	local col = accentColor or Color3.fromRGB(236, 250, 255)
	local maxDia = ringSize or 7.5

	local ring = Instance.new("Part")
	ring.Name = "WaterFoamRing"
	ring.Shape = Enum.PartType.Cylinder
	ring.Material = Enum.Material.SmoothPlastic
	ring.Color = col
	ring.Transparency = 0.25
	ring.Anchored = true
	ring.CanCollide = false
	ring.CastShadow = false
	ring.Size = Vector3.new(0.16, 1.2, 1.2)
	ring.CFrame = CFrame.new(waterPos) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = Workspace

	TweenService:Create(ring, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, maxDia, maxDia),
		Transparency = 1,
	}):Play()

	local emitterPart = Instance.new("Part")
	emitterPart.Name = "SplashDrops"
	emitterPart.Anchored = true
	emitterPart.CanCollide = false
	emitterPart.CastShadow = false
	emitterPart.Transparency = 1
	emitterPart.Size = Vector3.new(1, 1, 1)
	emitterPart.Position = waterPos + Vector3.new(0, 0.3, 0)
	emitterPart.Parent = Workspace

	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(168, 232, 248))
	pe.Lifetime = NumberRange.new(0.32, 0.62)
	pe.Speed = NumberRange.new(8, 16)
	pe.SpreadAngle = Vector2.new(48, 48)
	pe.EmissionDirection = Enum.NormalId.Top
	pe.Acceleration = Vector3.new(0, -36, 0)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Rate = 0
	pe.Parent = emitterPart
	pe:Emit(dropCount or 16)

	task.delay(0.75, function()
		if ring.Parent then
			ring:Destroy()
		end
		if emitterPart.Parent then
			emitterPart:Destroy()
		end
	end)
end

-- === METEO VISIBLE (respect strict REGLES_QUALITE : Density <= 0.3, Bloom <= 0.3, Saturation <= 0.1) ===
local function ensureRainEmitter()
	if rainPart and rainPart.Parent then
		return
	end
	local p = Instance.new("Part")
	p.Name = "ClientRainCloud"
	p.Size = Vector3.new(75, 1, 75)
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Transparency = 1
	p.Parent = Workspace
	rainPart = p

	local pe = Instance.new("ParticleEmitter")
	pe.Name = "RainDrops"
	pe.Color = ColorSequence.new(Color3.fromRGB(205, 232, 255))
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	pe.Size = NumberSequence.new(0.14)
	pe.Squash = NumberSequence.new(2.8)
	pe.Lifetime = NumberRange.new(0.7, 1.1)
	pe.Speed = NumberRange.new(42, 54)
	pe.EmissionDirection = Enum.NormalId.Bottom
	pe.Rate = 0
	pe.Parent = p
	rainEmitter = pe
end

local function applyWeatherVisuals(weatherId: string)
	currentWeatherId = weatherId
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	local ti = TweenInfo.new(2.0, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)

	ensureRainEmitter()
	if rainEmitter then
		rainEmitter.Rate = if weatherId == "Rain" then 140 else 0
	end

	if weatherId == "Clear" then
		TweenService:Create(Lighting, ti, {
			ClockTime = 14,
			Brightness = 2,
			Ambient = Color3.fromRGB(140, 140, 150),
			OutdoorAmbient = Color3.fromRGB(150, 155, 165),
		}):Play()
		if atmo then
			TweenService:Create(atmo, ti, {
				Density = 0.20,
				Haze = 0.85,
				Color = Color3.fromRGB(194, 232, 255),
			}):Play()
		end
		if cc then
			TweenService:Create(cc, ti, {
				Saturation = 0.08,
				TintColor = Color3.fromRGB(255, 253, 246),
			}):Play()
		end
	elseif weatherId == "Rain" then
		TweenService:Create(Lighting, ti, {
			ClockTime = 15.5,
			Brightness = 1.65,
			Ambient = Color3.fromRGB(122, 134, 152),
			OutdoorAmbient = Color3.fromRGB(132, 146, 166),
		}):Play()
		if atmo then
			TweenService:Create(atmo, ti, {
				Density = 0.26,
				Haze = 1.3,
				Color = Color3.fromRGB(168, 196, 224),
			}):Play()
		end
		if cc then
			TweenService:Create(cc, ti, {
				Saturation = 0.02,
				TintColor = Color3.fromRGB(236, 244, 255),
			}):Play()
		end
	elseif weatherId == "Fog" then
		TweenService:Create(Lighting, ti, {
			ClockTime = 17.0,
			Brightness = 1.75,
			Ambient = Color3.fromRGB(146, 154, 168),
			OutdoorAmbient = Color3.fromRGB(162, 170, 184),
		}):Play()
		if atmo then
			TweenService:Create(atmo, ti, {
				Density = 0.30, -- plafond REGLES_QUALITE <= 0.3
				Haze = 1.9,
				Color = Color3.fromRGB(208, 222, 236),
			}):Play()
		end
		if cc then
			TweenService:Create(cc, ti, {
				Saturation = 0.0,
				TintColor = Color3.fromRGB(242, 248, 255),
			}):Play()
		end
	elseif weatherId == "StarryNight" then
		-- Nuit etoilee lisible (ambient clair bleu nuit pour voir parfaitement l'ile et le bouchon)
		TweenService:Create(Lighting, ti, {
			ClockTime = 21.6,
			Brightness = 1.55,
			Ambient = Color3.fromRGB(108, 118, 148),
			OutdoorAmbient = Color3.fromRGB(124, 138, 174),
		}):Play()
		if atmo then
			TweenService:Create(atmo, ti, {
				Density = 0.22,
				Haze = 0.9,
				Color = Color3.fromRGB(98, 116, 174),
			}):Play()
		end
		if cc then
			TweenService:Create(cc, ti, {
				Saturation = 0.08,
				TintColor = Color3.fromRGB(230, 238, 255),
			}):Play()
		end
	end
end

-- === BANC DE POISSONS VISIBLE (zone bouillonnante) ===
local function updateSchoolVisual(info: any)
	if typeof(info) ~= "table" or not info.Active or typeof(info.Position) ~= "Vector3" then
		schoolActive = false
		if schoolVisual then
			schoolVisual:Destroy()
			schoolVisual = nil
		end
		return
	end

	schoolActive = true
	schoolCenter = Vector3.new(info.Position.X, 0.2, info.Position.Z)

	if not schoolVisual or not schoolVisual.Parent then
		local folder = Instance.new("Folder")
		folder.Name = "ClientFishSchool"
		folder.Parent = Workspace
		schoolVisual = folder

		local foam = Instance.new("Part")
		foam.Name = "SchoolFoam"
		foam.Shape = Enum.PartType.Cylinder
		foam.Material = Enum.Material.SmoothPlastic
		foam.Color = Color3.fromRGB(228, 248, 255)
		foam.Transparency = 0.45
		foam.Anchored = true
		foam.CanCollide = false
		foam.CastShadow = false
		foam.Size = Vector3.new(0.22, 18, 18)
		foam.CFrame = CFrame.new(schoolCenter) * CFrame.Angles(0, 0, math.rad(90))
		foam.Parent = folder

		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(142, 224, 248))
		pe.Lifetime = NumberRange.new(0.5, 1.0)
		pe.Speed = NumberRange.new(4, 9)
		pe.SpreadAngle = Vector2.new(35, 35)
		pe.EmissionDirection = Enum.NormalId.Top
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Rate = 22
		pe.Parent = foam

		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.new(0, 175, 0, 44)
		gui.StudsOffset = Vector3.new(0, 4.5, 0)
		gui.MaxDistance = 40
		gui.AlwaysOnTop = false
		gui.Parent = foam

		local pill = Instance.new("Frame")
		pill.Size = UDim2.fromScale(1, 1)
		pill.BackgroundColor3 = Color3.fromRGB(54, 174, 246)
		pill.BorderSizePixel = 0
		pill.Parent = gui
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 12)
		c.Parent = pill
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(32, 38, 54)
		st.Thickness = 3
		st.Parent = pill

		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.fromScale(0.92, 0.80)
		lbl.Position = UDim2.fromScale(0.04, 0.10)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.FredokaOne
		lbl.Text = "BANC DE POISSONS (x2)"
		lbl.TextColor3 = Color3.new(1, 1, 1)
		lbl.TextStrokeColor3 = Color3.fromRGB(28, 36, 52)
		lbl.TextStrokeTransparency = 0.2
		lbl.TextScaled = true
		lbl.Parent = pill
	else
		local foam = schoolVisual:FindFirstChild("SchoolFoam")
		if foam and foam:IsA("BasePart") then
			foam.CFrame = CFrame.new(schoolCenter) * CFrame.Angles(0, 0, math.rad(90))
		end
	end
end

-- === LEVIATHAN 3D VISIBLE (nage en cercle, affiche sa phase) ===
local function updateLeviathanVisual(info: any)
	if typeof(info) ~= "table" or not info.Active or typeof(info.Center) ~= "Vector3" then
		leviathanActive = false
		leviathanLabel = nil
		if leviathanModel then
			leviathanModel:Destroy()
			leviathanModel = nil
		end
		return
	end

	leviathanActive = true
	leviathanCenter = Vector3.new(info.Center.X, 0.2, info.Center.Z)
	leviathanRadius = if typeof(info.Radius) == "number" then math.min(26, info.Radius * 0.72) else 22

	if not leviathanModel or not leviathanModel.Parent then
		local m = AssetLoader.CreateLeviathanModel()
		m.Parent = Workspace
		leviathanModel = m

		if m.PrimaryPart then
			local gui = Instance.new("BillboardGui")
			gui.Size = UDim2.new(0, 210, 0, 50)
			gui.StudsOffset = Vector3.new(0, 7.2, 0)
			gui.MaxDistance = 40
			gui.AlwaysOnTop = false
			gui.Parent = m.PrimaryPart

			local bg = Instance.new("Frame")
			bg.Size = UDim2.fromScale(1, 1)
			bg.BackgroundColor3 = Color3.fromRGB(224, 58, 92)
			bg.BorderSizePixel = 0
			bg.Parent = gui
			local c = Instance.new("UICorner")
			c.CornerRadius = UDim.new(0, 12)
			c.Parent = bg
			local st = Instance.new("UIStroke")
			st.Color = Color3.fromRGB(32, 38, 54)
			st.Thickness = 3
			st.Parent = bg

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(0.92, 0.84)
			lbl.Position = UDim2.fromScale(0.04, 0.08)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.TextStrokeColor3 = Color3.fromRGB(28, 36, 52)
			lbl.TextStrokeTransparency = 0.2
			lbl.TextScaled = true
			lbl.Parent = bg
			leviathanLabel = lbl
		end
	end

	if leviathanLabel then
		leviathanLabel.Text = string.format(
			"LÉVIATHAN — Phase %d/%d (%d/%d)",
			info.CurrentPhase or 1,
			info.MaxPhases or 3,
			info.HP or 1,
			info.MaxHP or 3
		)
	end
end

function EffectsController.ApplyWorldState(snapshot: any)
	if typeof(snapshot) ~= "table" then
		return
	end
	if typeof(snapshot.WeatherId) == "string" and snapshot.WeatherId ~= currentWeatherId then
		applyWeatherVisuals(snapshot.WeatherId)
	end
	updateSchoolVisual(snapshot.School)
	updateLeviathanVisual(snapshot.Leviathan)
end

local function findRodTipAttachment(): (Attachment?, Vector3)
	local char = localPlayer.Character
	if not char then
		return nil, Vector3.zero
	end
	for _, child in ipairs(char:GetChildren()) do
		if child:IsA("Tool") then
			local att = child:FindFirstChild("RodTipAttachment", true)
			if att and att:IsA("Attachment") then
				return att, att.WorldPosition
			end
		end
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		if activeFallbackAtt and activeFallbackAtt.Parent == root then
			return activeFallbackAtt, activeFallbackAtt.WorldPosition
		end
		if activeFallbackAtt then
			activeFallbackAtt:Destroy()
		end
		local att = Instance.new("Attachment")
		att.Name = "FallbackRodTip"
		att.Position = Vector3.new(1.2, 3.2, -3.5)
		att.Parent = root
		activeFallbackAtt = att
		return att, att.WorldPosition
	end
	return nil, Vector3.zero
end

function EffectsController.ClearBobber()
	bobberState = "None"
	biteDipOffset = 0
	if activeBiteGui then
		activeBiteGui:Destroy()
		activeBiteGui = nil
	end
	if activeLineBeam then
		activeLineBeam:Destroy()
		activeLineBeam = nil
	end
	if activeBobber then
		activeBobber:Destroy()
		activeBobber = nil
	end
	activeBobberPart = nil
end

function EffectsController.LaunchBobberArc(targetPos: Vector3, onLanded: (() -> ())?)
	EffectsController.ClearBobber()

	local rodAtt, startPos = findRodTipAttachment()
	if not rodAtt then
		startPos = targetPos + Vector3.new(0, 6, 10)
	end

	local endPos = Vector3.new(targetPos.X, 0.15, targetPos.Z)
	bobberWaterPos = endPos
	bobberState = "Flying"

	local bobberModel = Instance.new("Model")
	bobberModel.Name = "FishingBobber"

	local topHalf = Instance.new("Part")
	topHalf.Name = "BobberTop"
	topHalf.Shape = Enum.PartType.Ball
	topHalf.Material = Enum.Material.SmoothPlastic
	topHalf.Color = Color3.fromRGB(238, 66, 66)
	topHalf.Size = Vector3.new(1.05, 1.05, 1.05)
	topHalf.Anchored = true
	topHalf.CanCollide = false
	topHalf.CastShadow = false
	topHalf.Position = startPos
	topHalf.Parent = bobberModel
	bobberModel.PrimaryPart = topHalf

	local botHalf = Instance.new("Part")
	botHalf.Name = "BobberBottom"
	botHalf.Shape = Enum.PartType.Ball
	botHalf.Material = Enum.Material.SmoothPlastic
	botHalf.Color = Color3.fromRGB(250, 250, 252)
	botHalf.Size = Vector3.new(0.96, 0.96, 0.96)
	botHalf.Anchored = true
	botHalf.CanCollide = false
	botHalf.CastShadow = false
	botHalf.Position = startPos - Vector3.new(0, 0.25, 0)
	botHalf.Parent = bobberModel

	local bobberAtt = Instance.new("Attachment")
	bobberAtt.Name = "BobberLineAttachment"
	bobberAtt.Position = Vector3.new(0, 0.5, 0)
	bobberAtt.Parent = topHalf

	bobberModel.WorldPivot = CFrame.new(startPos)
	bobberModel.Parent = Workspace
	activeBobber = bobberModel
	activeBobberPart = topHalf

	if rodAtt then
		local beam = Instance.new("Beam")
		beam.Name = "FishingLineBeam"
		beam.Attachment0 = rodAtt
		beam.Attachment1 = bobberAtt
		beam.FaceCamera = true
		beam.Width0 = 0.06
		beam.Width1 = 0.05
		beam.Segments = 10
		beam.CurveSize0 = 0
		beam.CurveSize1 = 0
		beam.Color = ColorSequence.new(Color3.fromRGB(246, 250, 255))
		beam.Transparency = NumberSequence.new(0.12)
		beam.Parent = topHalf
		activeLineBeam = beam
	end

	task.spawn(function()
		RunService.RenderStepped:Wait()
		local launchStart = if rodAtt and rodAtt.Parent then rodAtt.WorldPosition else startPos
		topHalf.Position = launchStart
		botHalf.Position = launchStart - Vector3.new(0, 0.22, 0)

		local duration = 0.44
		local peakHeight = math.clamp((endPos - launchStart).Magnitude * 0.26, 4.5, 11.0)
		local elapsed = 0

		while elapsed < duration and bobberModel.Parent and bobberState == "Flying" do
			local dt = RunService.RenderStepped:Wait()
			elapsed += dt
			local t = math.clamp(elapsed / duration, 0, 1)
			local arcY = 4 * peakHeight * t * (1 - t)
			local p = launchStart:Lerp(endPos, t) + Vector3.new(0, arcY, 0)
			topHalf.Position = p
			botHalf.Position = p - Vector3.new(0, 0.22, 0)
		end

		if bobberModel.Parent and bobberState == "Flying" then
			bobberState = "Floating"
			topHalf.Position = endPos
			botHalf.Position = endPos - Vector3.new(0, 0.22, 0)
			EffectsController.SpawnWaterSplash(endPos, Color3.fromRGB(238, 250, 255), 8.0, 18)
			EffectsController.PlaySound("Splash", 0)
			if onLanded then
				onLanded()
			end
		end
	end)
end

function EffectsController.ShowBiteAlert()
	if not activeBobberPart or not activeBobberPart.Parent then
		return
	end
	bobberState = "Biting"
	biteDipOffset = -0.85
	EffectsController.SpawnWaterSplash(bobberWaterPos, Color3.fromRGB(255, 224, 96), 9.5, 22)
	EffectsController.PlaySound("Bite", 0)
	EffectsController.AddShake(0.24)

	if activeBiteGui then
		activeBiteGui:Destroy()
	end

	local gui = Instance.new("BillboardGui")
	gui.Name = "BiteExclamation"
	gui.Size = UDim2.new(0, 68, 0, 68)
	gui.StudsOffset = Vector3.new(0, 3.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 40
	gui.Parent = activeBobberPart
	activeBiteGui = gui

	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromScale(0.3, 0.3)
	badge.Position = UDim2.fromScale(0.5, 0.5)
	badge.AnchorPoint = Vector2.new(0.5, 0.5)
	badge.BackgroundColor3 = Color3.fromRGB(255, 214, 58)
	badge.BorderSizePixel = 0
	badge.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(32, 38, 54)
	stroke.Thickness = 3.5
	stroke.Parent = badge

	local bang = Instance.new("TextLabel")
	bang.Size = UDim2.fromScale(1, 0.92)
	bang.Position = UDim2.fromScale(0, 0.04)
	bang.BackgroundTransparency = 1
	bang.Font = Enum.Font.FredokaOne
	bang.Text = "!"
	bang.TextColor3 = Color3.fromRGB(224, 46, 52)
	bang.TextStrokeColor3 = Color3.new(1, 1, 1)
	bang.TextStrokeTransparency = 0
	bang.TextScaled = true
	bang.Parent = badge

	TweenService:Create(badge, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.95, 0.95) }):Play()
end

function EffectsController.SpawnJumpingFish(
	modelName: string,
	color: Color3,
	accentColor: Color3,
	startPos: Vector3,
	targetPlayerId: number,
	scaleFactor: number?,
	mutation: string?,
	accessory: string?
)
	task.spawn(function()
		local fishModel = AssetLoader.CreateFishModel(modelName, color, accentColor, scaleFactor or 1.0, {
			Mutation = mutation,
			Accessory = accessory,
		})
		fishModel.Name = "JumpingCaughtFish"
		fishModel.Parent = Workspace

		local startP = Vector3.new(startPos.X, 0.2, startPos.Z)
		local targetP = startP + Vector3.new(0, 2.5, 10)
		for _, p in ipairs(Players:GetPlayers()) do
			if p.UserId == targetPlayerId and p.Character then
				local r = p.Character:FindFirstChild("HumanoidRootPart")
				if r and r:IsA("BasePart") then
					targetP = r.Position + r.CFrame.LookVector * 4.5 + Vector3.new(0, 2.8, 0)
				end
				break
			end
		end

		EffectsController.SpawnWaterSplash(startP, color, 11.0, 24)

		local duration = 0.72
		local peakHeight = 9.5
		local elapsed = 0

		while elapsed < duration and fishModel.Parent do
			local dt = RunService.RenderStepped:Wait()
			elapsed += dt
			local t = math.clamp(elapsed / duration, 0, 1)
			local arcY = 4 * peakHeight * t * (1 - t)
			local pos = startP:Lerp(targetP, t) + Vector3.new(0, arcY, 0)
			local tNext = math.min(1, t + 0.08)
			local lookTarget = startP:Lerp(targetP, tNext) + Vector3.new(0, 4 * peakHeight * tNext * (1 - tNext), 0)
			local wiggle = math.sin(t * 22) * math.rad(16)
			local cf = if (lookTarget - pos).Magnitude > 0.05
				then CFrame.lookAt(pos, lookTarget) * CFrame.Angles(0, wiggle, 0)
				else CFrame.new(pos)
			fishModel:PivotTo(cf)
		end

		local sparklePart = Instance.new("Part")
		sparklePart.Anchored = true
		sparklePart.CanCollide = false
		sparklePart.CastShadow = false
		sparklePart.Transparency = 1
		sparklePart.Size = Vector3.new(1, 1, 1)
		sparklePart.Position = targetP
		sparklePart.Parent = Workspace

		local pe = Instance.new("ParticleEmitter")
		pe.Color = ColorSequence.new(color, Color3.fromRGB(255, 226, 92))
		pe.Lifetime = NumberRange.new(0.35, 0.65)
		pe.Speed = NumberRange.new(7, 15)
		pe.SpreadAngle = Vector2.new(180, 180)
		pe.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		})
		pe.Rate = 0
		pe.Parent = sparklePart
		pe:Emit(18)

		if fishModel.Parent then
			fishModel:Destroy()
		end
		task.delay(0.75, function()
			if sparklePart.Parent then
				sparklePart:Destroy()
			end
		end)
	end)
end

function EffectsController.HandleBroadcast(eventType: string, payload: any)
	if eventType == "WorldStateSync" then
		EffectsController.ApplyWorldState(payload)

	elseif eventType == "CastSplash" and typeof(payload) == "table" then
		if payload.PlayerUserId ~= localPlayer.UserId and typeof(payload.Position) == "Vector3" then
			task.delay(0.42, function()
				EffectsController.SpawnWaterSplash(payload.Position, Color3.fromRGB(238, 250, 255), 7.0, 12)
			end)
		end

	elseif eventType == "FishCaught" and typeof(payload) == "table" then
		local pos = if typeof(payload.Position) == "Vector3" then payload.Position else Vector3.new(0, 0.2, -30)
		local col = if typeof(payload.Color) == "Color3" then payload.Color else Color3.fromRGB(64, 182, 248)
		local acc = if typeof(payload.AccentColor) == "Color3" then payload.AccentColor else Color3.fromRGB(255, 224, 96)
		local modelName = if typeof(payload.ModelName) == "string" then payload.ModelName else "FishSmall"

		EffectsController.SpawnJumpingFish(
			modelName,
			col,
			acc,
			pos,
			payload.PlayerUserId or 0,
			if typeof(payload.ScaleFactor) == "number" then payload.ScaleFactor else 1.0,
			if typeof(payload.Mutation) == "string" then payload.Mutation else "Normal",
			if typeof(payload.Accessory) == "string" then payload.Accessory else "None"
		)

		if payload.PlayerUserId == localPlayer.UserId then
			local isRare = payload.Rarity == "Rare"
				or payload.Rarity == "Epic"
				or payload.Rarity == "Legendary"
				or payload.Rarity == "Mythic"
				or (payload.Mutation ~= nil and payload.Mutation ~= "Normal")
			EffectsController.PlaySound(if isRare then "Rare" else "Catch", 0)
			EffectsController.AddShake(if isRare then 0.42 else 0.18)
		end

	elseif eventType == "FishSold" and typeof(payload) == "table" then
		if payload.PlayerUserId == localPlayer.UserId then
			EffectsController.PlaySound("Coin", 0)
			local char = localPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				EffectsController.SpawnFloatingText(
					root.Position,
					"+" .. FormatNumber.Abbreviate(payload.Coins or 0) .. " Pièces",
					Color3.fromRGB(255, 214, 58),
					true
				)
			end
		end
	end
end

function EffectsController.Init()
	tryStartMusic()

	RunService.RenderStepped:Connect(function(dt: number)
		local now = os.clock()

		if shakeAmt > 0.005 then
			local cam = Workspace.CurrentCamera
			if cam then
				cam.CFrame = cam.CFrame
					* CFrame.new((math.random() - 0.5) * shakeAmt * 0.5, (math.random() - 0.5) * shakeAmt * 0.5, 0)
			end
			shakeAmt = math.max(0, shakeAmt - dt * 2.8)
		end

		-- Nuage de pluie suit doucement le joueur
		if rainPart and rainPart.Parent and currentWeatherId == "Rain" then
			local char = localPlayer.Character
			local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				rainPart.Position = root.Position + Vector3.new(0, 38, 0)
			end
		end

		-- Bouillonnement regulier du Banc de poissons
		if schoolActive then
			schoolSplashTimer -= dt
			if schoolSplashTimer <= 0 then
				schoolSplashTimer = 1.15
				local off = Vector3.new((math.random() - 0.5) * 14, 0, (math.random() - 0.5) * 14)
				EffectsController.SpawnWaterSplash(schoolCenter + off, Color3.fromRGB(218, 246, 255), 5.5, 8)
			end
		end

		-- Nage circulaire du Leviathan
		if leviathanActive and leviathanModel and leviathanModel.Parent then
			local ang = now * 0.42
			local pos = leviathanCenter + Vector3.new(math.cos(ang) * leviathanRadius, math.sin(now * 2.2) * 0.7 - 0.4, math.sin(ang) * leviathanRadius)
			local nextAng = ang + 0.14
			local lookAt = leviathanCenter + Vector3.new(math.cos(nextAng) * leviathanRadius, 0, math.sin(nextAng) * leviathanRadius)
			leviathanModel:PivotTo(CFrame.lookAt(pos, lookAt))
		end

		if activeBobber and activeBobber.Parent and activeBobberPart and (bobberState == "Floating" or bobberState == "Biting") then
			local speed = if bobberState == "Biting" then 14 else 3.8
			local amp = if bobberState == "Biting" then 0.34 else 0.18
			biteDipOffset = biteDipOffset * math.max(0, 1 - dt * 4)
			local bobY = math.sin(now * speed) * amp + biteDipOffset
			local p = bobberWaterPos + Vector3.new(0, bobY, 0)
			activeBobberPart.Position = p
			local bot = activeBobber:FindFirstChild("BobberBottom")
			if bot and bot:IsA("BasePart") then
				bot.Position = p - Vector3.new(0, 0.22, 0)
			end
		end
	end)
end

return EffectsController
