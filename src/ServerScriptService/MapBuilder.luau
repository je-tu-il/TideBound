--!strict
-- ServerScriptService/MapBuilder.luau
-- Construit l'archipel chaleureux de TideBound : vraie eau turquoise (Workspace.Terrain:FillBlock),
-- 2 iles (Baie Ensoleillee & Lagon de Corail), plages en pente, pontons en planches,
-- Cabane du Marchand, Echoppe des Cannes, Phare, palmiers, barques, rochers et ilots d'horizon.
-- Compatible mode Edit via MapBuilder.Build(parent) sans dependance d'execution.
-- Au lancement, si Workspace.Map existe deja, le serveur le reutilise sans le reconstruire.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)

local MapBuilder = {}

local WATER_Y = GameConfig.WATER_SURFACE_Y -- 0
local DECK_Y = 4.4

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Transparency: number?,
	Reflectance: number?,
	Parent: Instance?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then
		p.Shape = props.Shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	p.Transparency = props.Transparency or 0
	if props.Reflectance then
		p.Reflectance = props.Reflectance
	end
	if props.CFrame then
		p.CFrame = props.CFrame
	end
	if props.Parent then
		p.Parent = props.Parent
	end
	return p
end

local function makeWedge(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	CFrame: CFrame?,
	CanCollide: boolean?,
	CastShadow: boolean?,
	Parent: Instance?,
}): WedgePart
	local w = Instance.new("WedgePart")
	w.Name = props.Name
	w.Size = props.Size
	w.Color = props.Color
	w.Material = props.Material or Enum.Material.SmoothPlastic
	w.TopSurface = Enum.SurfaceType.Smooth
	w.BottomSurface = Enum.SurfaceType.Smooth
	w.Anchored = true
	w.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	w.CastShadow = if props.CastShadow ~= nil then props.CastShadow else true
	if props.CFrame then
		w.CFrame = props.CFrame
	end
	if props.Parent then
		w.Parent = props.Parent
	end
	return w
end

-- Panneau de station clair, style simulateur (un seul par station, MaxDistance <= 38, sans emojis)
local function addStationSign(model: Model, title: string, subtitle: string, accent: Color3, extraY: number?)
	local parent = model.PrimaryPart
	if not parent then
		return
	end
	local bboxCF, bboxSize = model:GetBoundingBox()
	local topY = bboxCF.Position.Y + bboxSize.Y * 0.5
	local offsetY = math.max(4.0, (topY - parent.Position.Y) + (extraY or 2.6))

	local gui = Instance.new("BillboardGui")
	gui.Name = "StationSign"
	gui.Size = UDim2.new(0, 192, 0, 64)
	gui.StudsOffset = Vector3.new(0, offsetY, 0)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 38
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(252, 253, 255)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(32, 38, 54)
	stroke.Thickness = 3
	stroke.Parent = bg

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0.56, 0)
	header.BackgroundColor3 = accent
	header.BorderSizePixel = 0
	header.Parent = bg

	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0, 12)
	headerCorner.Parent = header

	local titleLbl = Instance.new("TextLabel")
	titleLbl.Size = UDim2.new(1, -10, 1, 0)
	titleLbl.Position = UDim2.new(0, 5, 0, 0)
	titleLbl.BackgroundTransparency = 1
	titleLbl.Font = Enum.Font.FredokaOne
	titleLbl.Text = title
	titleLbl.TextColor3 = Color3.new(1, 1, 1)
	titleLbl.TextStrokeColor3 = Color3.fromRGB(30, 36, 52)
	titleLbl.TextStrokeTransparency = 0.2
	titleLbl.TextScaled = true
	titleLbl.Parent = header

	local subLbl = Instance.new("TextLabel")
	subLbl.Size = UDim2.new(1, -12, 0.40, 0)
	subLbl.Position = UDim2.new(0, 6, 0.58, 0)
	subLbl.BackgroundTransparency = 1
	subLbl.Font = Enum.Font.FredokaOne
	subLbl.Text = subtitle
	subLbl.TextColor3 = Color3.fromRGB(48, 58, 78)
	subLbl.TextScaled = true
	subLbl.Parent = bg
end

-- Eclairage lumineux et doux conforme a REGLES_QUALITE.md
local function configureLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2
	Lighting.Ambient = Color3.fromRGB(140, 140, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 155, 165)
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.65
	Lighting.EnvironmentSpecularScale = 0.45

	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atmo then
		atmo = Instance.new("Atmosphere")
		atmo.Parent = Lighting
	end
	atmo.Density = 0.20
	atmo.Offset = 0.25
	atmo.Color = Color3.fromRGB(194, 232, 255)
	atmo.Decay = Color3.fromRGB(240, 246, 255)
	atmo.Glare = 0.14
	atmo.Haze = 0.85

	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if not bloom then
		bloom = Instance.new("BloomEffect")
		bloom.Parent = Lighting
	end
	bloom.Intensity = 0.22
	bloom.Size = 18
	bloom.Threshold = 1.85

	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect")
	if not cc then
		cc = Instance.new("ColorCorrectionEffect")
		cc.Parent = Lighting
	end
	cc.Brightness = 0.02
	cc.Contrast = 0.06
	cc.Saturation = 0.08
	cc.TintColor = Color3.fromRGB(255, 253, 246)
end

-- Vraie eau tropicale via Workspace.Terrain:FillBlock
local function configureOceanTerrain(fillBlocks: boolean)
	local terrain = Workspace.Terrain
	terrain.WaterColor = Color3.fromRGB(40, 150, 175)
	terrain.WaterTransparency = 0.6
	terrain.WaterReflectance = 0.30
	terrain.WaterWaveSize = 0.08
	terrain.WaterWaveSpeed = 7

	if fillBlocks then
		terrain:Clear()
		-- Eau de Y = -16 a Y = 0 couvrant largement les 3 iles (Baie, Lagon et Abysses)
		terrain:FillBlock(
			CFrame.new(-100, WATER_Y - 8, -190),
			Vector3.new(1280, 16, 1280),
			Enum.Material.Water
		)
	end
end

-- Helper : chemin dalle clair
local function buildPath(parent: Instance, fromPos: Vector3, toPos: Vector3, width: number, pathColor: Color3)
	local delta = toPos - fromPos
	local len = delta.Magnitude
	if len < 1 then
		return
	end
	local mid = (fromPos + toPos) * 0.5
	local cf = CFrame.lookAt(mid, toPos)
	makePart({
		Name = "PathSegment",
		Size = Vector3.new(width, 0.24, len),
		Color = pathColor,
		CFrame = cf * CFrame.new(0, 0.12, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
end

-- Helper : cloture rustique en bois
local function buildFenceRun(parent: Instance, fromPos: Vector3, toPos: Vector3)
	local wood = Color3.fromRGB(152, 106, 66)
	local woodLight = Color3.fromRGB(178, 132, 86)
	local len = (toPos - fromPos).Magnitude
	if len < 2 then
		return
	end
	local cf = CFrame.lookAt((fromPos + toPos) * 0.5, toPos)
	local postCount = math.max(2, math.floor(len / 5.5) + 1)

	for i = 0, postCount - 1 do
		local p = fromPos:Lerp(toPos, i / (postCount - 1))
		makePart({
			Name = "FencePost",
			Size = Vector3.new(0.55, 2.5, 0.55),
			Color = wood,
			CFrame = CFrame.new(p + Vector3.new(0, 1.25, 0)),
			CastShadow = false,
			Parent = parent,
		})
	end

	for _, railY in ipairs({ 0.9, 1.9 }) do
		makePart({
			Name = "FenceRail",
			Size = Vector3.new(0.28, 0.30, len),
			Color = woodLight,
			CFrame = cf * CFrame.new(0, railY, 0),
			CastShadow = false,
			Parent = parent,
		})
	end
end

-- Helper : buisson tropical fleuri (petit decor leger)
local function buildTropicalBush(parent: Instance, pos: Vector3, scale: number, flowerColor: Color3)
	local base = makePart({
		Name = "Bush",
		Size = Vector3.new(3.2, 2.2, 3.0) * scale,
		Color = Color3.fromRGB(84, 178, 76),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(pos + Vector3.new(0, 1.0 * scale, 0)),
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	makePart({
		Name = "BushSide",
		Size = Vector3.new(2.2, 1.7, 2.2) * scale,
		Color = Color3.fromRGB(106, 198, 86),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(pos + Vector3.new(1.1 * scale, 0.8 * scale, 0.4 * scale)),
		CanCollide = false,
		CastShadow = false,
		Parent = parent,
	})
	for i = 1, 3 do
		local ang = math.rad(i * 120)
		makePart({
			Name = "Flower",
			Size = Vector3.new(0.55, 0.55, 0.55) * scale,
			Color = if i == 2 then Color3.fromRGB(255, 224, 92) else flowerColor,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(pos + Vector3.new(math.cos(ang) * 0.9 * scale, 1.85 * scale, math.sin(ang) * 0.9 * scale)),
			CanCollide = false,
			CastShadow = false,
			Parent = parent,
		})
	end
	return base
end

-- Helper : ponton en planches (planches visibles, pilotis dans l'eau, bollards, lanterne)
local function buildWoodenPier(parent: Instance, biome: GameConfig.BiomeDef): BasePart
	local pierFolder = Instance.new("Folder")
	pierFolder.Name = "Pier_" .. biome.Id
	pierFolder.Parent = parent

	local startPos = biome.DockStart
	local endPos = biome.DockEnd
	local delta = endPos - startPos
	local len = delta.Magnitude
	local mid = (startPos + endPos) * 0.5
	local cf = CFrame.lookAt(mid, endPos)
	local width = 12.0

	local woodDark = Color3.fromRGB(118, 78, 46)
	local woodPlankA = Color3.fromRGB(150, 105, 65)
	local woodPlankB = Color3.fromRGB(138, 95, 58)
	local woodRail = Color3.fromRGB(172, 126, 82)

	-- Structure porteuse invisible/sous-tablier pour marche fluide sans accroc
	local deckBase = makePart({
		Name = "PierDeck_" .. biome.Id,
		Size = Vector3.new(width, 0.9, len),
		Color = woodDark,
		CFrame = cf * CFrame.new(0, -0.45, 0),
		Parent = pierFolder,
	})
	deckBase:SetAttribute("BiomeId", biome.Id)

	-- Planches transversales visibles sur le dessus
	local plankStep = 2.6
	local plankCount = math.floor(len / plankStep)
	for i = 0, plankCount do
		local zOff = -len * 0.5 + 1.3 + i * plankStep
		if zOff > len * 0.5 - 0.6 then
			break
		end
		makePart({
			Name = "Plank",
			Size = Vector3.new(width + 0.3, 0.32, 2.2),
			Color = if i % 2 == 0 then woodPlankA else woodPlankB,
			CFrame = cf * CFrame.new(0, 0.16, zOff),
			CanCollide = false,
			CastShadow = false,
			Parent = pierFolder,
		})
	end

	-- Poutres laterales
	for _, side in ipairs({ -width * 0.5 + 0.4, width * 0.5 - 0.4 }) do
		makePart({
			Name = "BeamStringer",
			Size = Vector3.new(0.7, 0.85, len),
			Color = woodDark,
			CFrame = cf * CFrame.new(side, -0.45, 0),
			CastShadow = false,
			Parent = pierFolder,
		})
	end

	-- Pilotis enfonces dans l'eau + bollards sur les bords
	local pilingSteps = math.max(4, math.floor(len / 10))
	for i = 0, pilingSteps do
		local t = i / pilingSteps
		local p = startPos:Lerp(endPos, t)
		local pCF = CFrame.lookAt(p, endPos)
		for _, side in ipairs({ -width * 0.5 + 0.2, width * 0.5 - 0.2 }) do
			makePart({
				Name = "Piling",
				Size = Vector3.new(15.5, 1.35, 1.35),
				Color = woodDark,
				Shape = Enum.PartType.Cylinder,
				CFrame = pCF * CFrame.new(side, -5.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
				CastShadow = false,
				Parent = pierFolder,
			})
		end
	end

	-- Cordes laterales entre les bollards (sauf le dernier troncon pour pecher librement)
	for _, side in ipairs({ -width * 0.5 + 0.2, width * 0.5 - 0.2 }) do
		makePart({
			Name = "PierRope",
			Size = Vector3.new(0.28, 0.28, len - 8),
			Color = woodRail,
			CFrame = cf * CFrame.new(side, 2.0, 4),
			CanCollide = false,
			CastShadow = false,
			Parent = pierFolder,
		})
	end

	-- Petite plateforme elargie au bout du ponton pour pecher confortablement
	local tipDeck = makePart({
		Name = "PierTip_" .. biome.Id,
		Size = Vector3.new(16.5, 1.1, 10.0),
		Color = woodPlankA,
		CFrame = CFrame.new(endPos + Vector3.new(0, -0.35, 0)),
		Parent = pierFolder,
	})
	tipDeck:SetAttribute("BiomeId", biome.Id)

	-- 2 lanternes chaleureuses aux coins arriere du bout de ponton (< 1.3 stud Neon)
	for _, side in ipairs({ -7.4, 7.4 }) do
		makePart({
			Name = "LanternPost",
			Size = Vector3.new(0.8, 5.2, 0.8),
			Color = woodDark,
			CFrame = CFrame.new(endPos + Vector3.new(side, 2.4, 4.0)),
			CastShadow = false,
			Parent = pierFolder,
		})
		makePart({
			Name = "LanternCap",
			Size = Vector3.new(1.5, 0.5, 1.5),
			Color = Color3.fromRGB(68, 78, 96),
			CFrame = CFrame.new(endPos + Vector3.new(side, 5.4, 4.0)),
			CanCollide = false,
			CastShadow = false,
			Parent = pierFolder,
		})
		local bulb = makePart({
			Name = "LanternBulb",
			Size = Vector3.new(1.0, 1.1, 1.0),
			Color = Color3.fromRGB(255, 224, 128),
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(endPos + Vector3.new(side, 4.7, 4.0)),
			CanCollide = false,
			CastShadow = false,
			Parent = pierFolder,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 220, 138)
		light.Brightness = 1.4
		light.Range = 18
		light.Parent = bulb
	end

	return tipDeck
end

-- Helper : plage en pente douce vers l'eau + terrasse herbeuse arrondie
local function buildSlopedBeachIsland(parent: Instance, biome: GameConfig.BiomeDef)
	local c = biome.Center
	local r = biome.Radius
	local earthColor = Color3.fromRGB(150, 104, 66)

	-- Socle sous-marin de sable qui soutient toute l'ile
	makePart({
		Name = "SubmergedSandBase",
		Size = Vector3.new(12, r * 2.25, r * 2.10),
		Color = biome.SandColor:Lerp(Color3.fromRGB(196, 174, 126), 0.25),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, -8.5, 10)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = parent,
	})

	-- Banc de sable doux juste sous la surface (Y = -2.2) donnant un bord turquoise lumineux
	makePart({
		Name = "ShallowSandShelf",
		Size = Vector3.new(2.4, r * 2.15, r * 2.00),
		Color = biome.SandColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, -3.4, 4)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = parent,
	})

	-- Grande plage en pente douce (WedgePart non tourne : haut a +Z Y=4.4, bas sous l'eau a -Z Y=-2.0)
	makeWedge({
		Name = "MainBeachSlope",
		Size = Vector3.new(66, 6.4, 24),
		Color = biome.SandColor,
		CFrame = CFrame.new(c + Vector3.new(0, 1.2, -16)),
		Parent = parent,
	})

	-- Pentes de plage laterales (ouest et est) descendant doucement dans l'eau
	makeWedge({
		Name = "WestBeachSlope",
		Size = Vector3.new(30, 6.2, 22),
		Color = biome.SandColor,
		CFrame = CFrame.new(c + Vector3.new(-35, 1.1, -2)) * CFrame.Angles(0, math.rad(-48), 0),
		Parent = parent,
	})
	makeWedge({
		Name = "EastBeachSlope",
		Size = Vector3.new(30, 6.2, 22),
		Color = biome.SandColor,
		CFrame = CFrame.new(c + Vector3.new(35, 1.1, -2)) * CFrame.Angles(0, math.rad(48), 0),
		Parent = parent,
	})

	-- Bande de sable plat reliant le haut de la plage (Z = -4) a la terrasse herbeuse (Z = +12)
	makePart({
		Name = "UpperBeachDeck",
		Size = Vector3.new(76, 5.0, 16),
		Color = biome.SandColor,
		CFrame = CFrame.new(c + Vector3.new(0, 1.9, 4)),
		Parent = parent,
	})

	-- Terrasse principale d'herbe chaleureuse (au sud et sur les cotes, Z = +4 a +48)
	makePart({
		Name = "GrassTerrace",
		Size = Vector3.new(5.0, r * 1.48, r * 0.96),
		Color = biome.GrassColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, 2.0, 26)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = parent,
	})

	-- Bordure de terre sous l'herbe a l'arriere
	makePart({
		Name = "EarthRim",
		Size = Vector3.new(5.2, r * 1.52, r * 1.00),
		Color = earthColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, -1.8, 28)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = parent,
	})

	-- Collines douces a l'arriere pour casser la ligne d'horizon
	makePart({
		Name = "BackHillWest",
		Size = Vector3.new(26, 11, 22),
		Color = biome.GrassColor:Lerp(Color3.fromRGB(98, 174, 68), 0.15),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(c + Vector3.new(-26, 3.2, 42)),
		Parent = parent,
	})
	makePart({
		Name = "BackHillEast",
		Size = Vector3.new(28, 12, 24),
		Color = biome.GrassColor:Lerp(Color3.fromRGB(142, 212, 92), 0.12),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(c + Vector3.new(24, 3.4, 42)),
		Parent = parent,
	})
end

-- === ILE 1 : BAIE ENSOLEILLEE ===
local function buildSunlitBay(mapFolder: Folder, stationsFolder: Folder)
	local biome = GameConfig.BIOMES_BY_ID.sunlit_bay
	local c = biome.Center

	local island = Instance.new("Folder")
	island.Name = "Island_sunlit_bay"
	island.Parent = mapFolder

	buildSlopedBeachIsland(island, biome)

	-- Place pavee centrale autour du spawn (visible et accueillante)
	local pathColor = Color3.fromRGB(232, 205, 150)
	makePart({
		Name = "SpawnPlaza",
		Size = Vector3.new(0.32, 22, 22),
		Color = pathColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, 4.58, 22)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = island,
	})
	for i = 1, 10 do
		local ang = math.rad(i * 36)
		makePart({
			Name = "PlazaCurb",
			Size = Vector3.new(2.4, 0.42, 1.1),
			Color = Color3.fromRGB(196, 190, 178),
			CFrame = CFrame.new(c + Vector3.new(math.cos(ang) * 11.4, 4.66, 22 + math.sin(ang) * 11.4))
				* CFrame.Angles(0, -ang + math.rad(90), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = island,
		})
	end

	-- Chemins clairs reliant la place du spawn au ponton, au Marchand et aux Cannes
	buildPath(island, c + Vector3.new(0, 4.52, 22), c + Vector3.new(0, 4.52, 0), 7.5, pathColor)
	buildPath(island, c + Vector3.new(-6, 4.52, 18), c + Vector3.new(-22, 4.52, 12), 5.5, pathColor)
	buildPath(island, c + Vector3.new(6, 4.52, 18), c + Vector3.new(22, 4.52, 12), 5.5, pathColor)

	-- SpawnLocation INVISIBLE pose sur la place (oriente vers -Z, droit sur le ponton et la 2e ile)
	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "TideBoundSpawn"
	spawnPad.Size = Vector3.new(8, 1, 8)
	spawnPad.CFrame = CFrame.new(biome.SpawnPos)
	spawnPad.Anchored = true
	spawnPad.CanCollide = false
	spawnPad.Transparency = 1
	spawnPad.CastShadow = false
	spawnPad.Duration = 0
	spawnPad.Parent = stationsFolder
	for _, child in ipairs(spawnPad:GetChildren()) do
		if child:IsA("Decal") then
			child:Destroy()
		end
	end

	-- Ponton en planches avancant au-dessus de la plage et de l'eau turquoise
	local pierTip = buildWoodenPier(island, biome)
	local pierMarker = makePart({
		Name = "PierGuideTarget",
		Size = Vector3.new(1, 1, 1),
		Color = Color3.new(1, 1, 1),
		CFrame = CFrame.new(biome.DockEnd + Vector3.new(0, 1.5, 0)),
		CanCollide = false,
		CastShadow = false,
		Transparency = 1,
		Parent = stationsFolder,
	})
	pierMarker:SetAttribute("BiomeId", biome.Id)
	local _ = pierTip

	-- Station 1 : Cabane du Marchand (gauche du spawn, tres reconnaissable)
	local fishHut = AssetLoader.CreateFishHut()
	fishHut.Name = "FishHutStation"
	fishHut:PivotTo(CFrame.new(c + Vector3.new(-24, 4.4, 12)) * CFrame.Angles(0, math.rad(42), 0))
	fishHut.Parent = stationsFolder
	if fishHut.PrimaryPart then
		addStationSign(fishHut, "MARCHAND", "Vendre tes poissons", Color3.fromRGB(246, 152, 48), 2.4)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "OpenBagPrompt"
		prompt.ActionText = "Vendre les poissons"
		prompt.ObjectText = "Cabane du Marchand"
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenBag")
		prompt.Parent = fishHut.PrimaryPart
	end

	-- Station 2 : Echoppe des Cannes (droite du spawn)
	local rodStall = AssetLoader.CreateRodStall()
	rodStall.Name = "RodStallStation"
	rodStall:PivotTo(CFrame.new(c + Vector3.new(24, 4.4, 12)) * CFrame.Angles(0, math.rad(-42), 0))
	rodStall.Parent = stationsFolder
	if rodStall.PrimaryPart then
		addStationSign(rodStall, "CANNES", "Acheter & équiper", Color3.fromRGB(54, 166, 246), 2.4)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "OpenRodsPrompt"
		prompt.ActionText = "Voir les cannes"
		prompt.ObjectText = "Échoppe des Cannes"
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenRods")
		prompt.Parent = rodStall.PrimaryPart
	end

	-- Panneau 3D de Classement pres de l'entree du ponton de l'ile 1
	local lbBoard = AssetLoader.CreateLeaderboardBoard()
	lbBoard.Name = "LeaderboardBoardStation"
	lbBoard:PivotTo(CFrame.new(c + Vector3.new(14.5, 4.4, -3.5)) * CFrame.Angles(0, math.rad(-28), 0))
	lbBoard.Parent = stationsFolder
	if lbBoard.PrimaryPart then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "OpenLeaderboardPrompt"
		prompt.ActionText = "Voir les classements"
		prompt.ObjectText = "Panneau des Records"
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenLeaderboard")
		prompt.Parent = lbBoard.PrimaryPart
	end

	-- Station 3 : Barque passeur amarree au ponton vers le Lagon de Corail
	local ferryBoat = AssetLoader.CreateBoat(1.08)
	ferryBoat.Name = "BoatFerryStation"
	ferryBoat:PivotTo(CFrame.new(c + Vector3.new(-12, WATER_Y + 0.1, -34)) * CFrame.Angles(0, math.rad(16), 0))
	ferryBoat.Parent = stationsFolder
	if ferryBoat.PrimaryPart then
		local coral = GameConfig.BIOMES_BY_ID.coral_lagoon
		addStationSign(
			ferryBoat,
			"LAGON DE CORAIL",
			FormatNumber.Abbreviate(coral.UnlockCost) .. " Pièces",
			Color3.fromRGB(72, 198, 94),
			3.2
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "OpenIslandsPrompt"
		prompt.ActionText = "Explorer les îles"
		prompt.ObjectText = "Barque du Lagon"
		prompt.MaxActivationDistance = 18
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenIslands")
		prompt.Parent = ferryBoat.PrimaryPart
	end

	-- Barque decorative tiree sur la plage en pente a droite
	local beachBoat = AssetLoader.CreateBoat(0.95)
	beachBoat.Name = "BeachBoat"
	beachBoat:PivotTo(CFrame.new(c + Vector3.new(20, 1.3, -15)) * CFrame.Angles(math.rad(14), math.rad(-25), 0))
	beachBoat.Parent = island

	-- Promontoire rocheux + Phare rouge et blanc a droite de la baie
	makePart({
		Name = "LighthouseCliff",
		Size = Vector3.new(12, 24, 24),
		Color = biome.RockColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(40, 2.0, -8)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = island,
	})
	local lighthouse = AssetLoader.CreateLighthouse()
	lighthouse.Name = "BayLighthouse"
	lighthouse:PivotTo(CFrame.new(c + Vector3.new(40, 7.8, -8)) * CFrame.Angles(0, math.rad(-30), 0))
	lighthouse.Parent = island

	-- Caisses de poissons pres de la cabane, de l'echoppe et sur le ponton
	local crateSpots = {
		{ Pos = Vector3.new(-15, 4.4, 10), Scale = 0.95, Rot = 22 },
		{ Pos = Vector3.new(-18, 4.4, 4), Scale = 0.85, Rot = -18 },
		{ Pos = Vector3.new(16, 4.4, 10), Scale = 0.92, Rot = 38 },
		{ Pos = Vector3.new(5.5, DECK_Y, -44), Scale = 0.88, Rot = 14 },
		{ Pos = Vector3.new(-5.5, DECK_Y, -18), Scale = 0.85, Rot = -26 },
	}
	for _, cs in ipairs(crateSpots) do
		local cr = AssetLoader.CreateCrate(cs.Scale)
		cr:PivotTo(CFrame.new(c + cs.Pos) * CFrame.Angles(0, math.rad(cs.Rot), 0))
		cr.Parent = island
	end

	-- Palmiers varies en taille (0.85 a 1.25) et rotation, degages devant le spawn
	local palmSpots = {
		{ Pos = Vector3.new(-36, 4.3, 18), Scale = 1.15, Rot = 30 },
		{ Pos = Vector3.new(-38, 3.8, 0), Scale = 0.96, Rot = 120 },
		{ Pos = Vector3.new(-35, 4.0, 27), Scale = 0.9, Rot = 75 },
		{ Pos = Vector3.new(35, 4.0, 27), Scale = 0.95, Rot = 145 },
		{ Pos = Vector3.new(38, 4.2, 16), Scale = 0.92, Rot = 310 },
		{ Pos = Vector3.new(-24, 2.2, -12), Scale = 0.88, Rot = 50 },
	}
	for _, ps in ipairs(palmSpots) do
		local palm = AssetLoader.CreatePalmTree(ps.Scale)
		palm:PivotTo(CFrame.new(c + ps.Pos) * CFrame.Angles(0, math.rad(ps.Rot), 0))
		palm.Parent = island
	end

	-- Rochers cotiers sur les bords de la plage et autour du phare
	local rockSpots = {
		{ Pos = Vector3.new(-34, 1.0, -14), Scale = 1.15, Rot = 25 },
		{ Pos = Vector3.new(-42, 0.2, -4), Scale = 0.90, Rot = 110 },
		{ Pos = Vector3.new(30, 0.5, -18), Scale = 1.05, Rot = 65 },
		{ Pos = Vector3.new(46, 0.0, 4), Scale = 1.25, Rot = 200 },
		{ Pos = Vector3.new(-38, 4.2, 30), Scale = 0.95, Rot = 155 },
		{ Pos = Vector3.new(36, 4.2, 28), Scale = 1.00, Rot = 40 },
	}
	for _, rs in ipairs(rockSpots) do
		local rock = AssetLoader.CreateRockLarge(rs.Scale, biome.RockColor)
		rock:PivotTo(CFrame.new(c + rs.Pos) * CFrame.Angles(0, math.rad(rs.Rot), 0))
		rock.Parent = island
	end

	-- Clotures rustiques et buissons fleuris
	buildFenceRun(island, c + Vector3.new(-14, 4.5, 34), c + Vector3.new(-30, 4.5, 26))
	buildFenceRun(island, c + Vector3.new(14, 4.5, 34), c + Vector3.new(30, 4.5, 26))

	local bushSpots = {
		{ Pos = Vector3.new(-13, 4.5, 24), Scale = 0.95, Col = Color3.fromRGB(252, 118, 168) },
		{ Pos = Vector3.new(13, 4.5, 24), Scale = 1.02, Col = Color3.fromRGB(255, 198, 64) },
		{ Pos = Vector3.new(-18, 4.5, 22), Scale = 0.88, Col = Color3.fromRGB(92, 192, 252) },
		{ Pos = Vector3.new(18, 4.5, 22), Scale = 0.92, Col = Color3.fromRGB(252, 118, 168) },
		{ Pos = Vector3.new(0, 4.6, 36), Scale = 1.12, Col = Color3.fromRGB(255, 198, 64) },
	}
	for _, bs in ipairs(bushSpots) do
		buildTropicalBush(island, c + bs.Pos, bs.Scale, bs.Col)
	end
end

-- === ILE 2 : LAGON DE CORAIL (visible depuis le spawn et le ponton de l'ile 1) ===
local function buildCoralLagoon(mapFolder: Folder, stationsFolder: Folder)
	local biome = GameConfig.BIOMES_BY_ID.coral_lagoon
	local c = biome.Center

	local island = Instance.new("Folder")
	island.Name = "Island_coral_lagoon"
	island.Parent = mapFolder

	buildSlopedBeachIsland(island, biome)

	-- Place d'arrivee et chemins vers le ponton et le marchand local
	local pathColor = Color3.fromRGB(244, 222, 184)
	makePart({
		Name = "CoralPlaza",
		Size = Vector3.new(0.32, 20, 20),
		Color = pathColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, 4.58, 18)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = island,
	})
	buildPath(island, c + Vector3.new(0, 4.52, 18), c + Vector3.new(0, 4.52, -4), 7.5, pathColor)
	buildPath(island, c + Vector3.new(-6, 4.52, 16), c + Vector3.new(-22, 4.52, 10), 5.5, pathColor)

	-- Ponton en planches du Lagon de Corail
	buildWoodenPier(island, biome)

	-- Cabane du Marchand locale (pratique pour vendre sur l'ile 2 sans revenir)
	local coralHut = AssetLoader.CreateFishHut()
	coralHut.Name = "CoralFishHutStation"
	coralHut:PivotTo(CFrame.new(c + Vector3.new(-23, 4.4, 10)) * CFrame.Angles(0, math.rad(45), 0))
	coralHut.Parent = stationsFolder
	if coralHut.PrimaryPart then
		addStationSign(coralHut, "MARCHAND", "Vendre tes poissons", Color3.fromRGB(246, 152, 48), 2.4)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CoralOpenBagPrompt"
		prompt.ActionText = "Vendre les poissons"
		prompt.ObjectText = "Marchand du Lagon"
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenBag")
		prompt.Parent = coralHut.PrimaryPart
	end

	-- Barque de retour vers la Baie Ensoleillee
	local returnBoat = AssetLoader.CreateBoat(1.05)
	returnBoat.Name = "CoralReturnBoat"
	returnBoat:PivotTo(CFrame.new(c + Vector3.new(12, WATER_Y + 0.1, -30)) * CFrame.Angles(0, math.rad(-20), 0))
	returnBoat.Parent = stationsFolder
	if returnBoat.PrimaryPart then
		addStationSign(returnBoat, "BAIE ENSOLEILLÉE", "Retour à l'île 1", Color3.fromRGB(54, 166, 246), 3.2)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CoralReturnPrompt"
		prompt.ActionText = "Changer d'île"
		prompt.ObjectText = "Barque de retour"
		prompt.MaxActivationDistance = 18
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenIslands")
		prompt.Parent = returnBoat.PrimaryPart
	end

	-- Recifs de corail colore sur les bords (SmoothPlastic rose/corail/turquoise, zero gros Neon)
	local coralColors = {
		Color3.fromRGB(246, 108, 146),
		Color3.fromRGB(252, 164, 78),
		Color3.fromRGB(162, 118, 238),
	}
	local coralSpots = {
		{ Pos = Vector3.new(24, 2.2, 8), Scale = 1.15 },
		{ Pos = Vector3.new(30, 1.0, -8), Scale = 1.3 },
		{ Pos = Vector3.new(-30, 1.0, -10), Scale = 1.2 },
		{ Pos = Vector3.new(20, 4.4, 24), Scale = 1.0 },
		{ Pos = Vector3.new(-22, 4.4, 28), Scale = 1.05 },
	}
	for i, cs in ipairs(coralSpots) do
		local col = coralColors[(i - 1) % #coralColors + 1]
		makePart({
			Name = "CoralBranchA_" .. tostring(i),
			Size = Vector3.new(2.2, 6.2, 2.2) * cs.Scale,
			Color = col,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(c + cs.Pos + Vector3.new(0, 2.8 * cs.Scale, 0)) * CFrame.Angles(math.rad(12), math.rad(i * 45), math.rad(82)),
			CastShadow = false,
			Parent = island,
		})
		makePart({
			Name = "CoralBranchB_" .. tostring(i),
			Size = Vector3.new(1.8, 4.6, 1.8) * cs.Scale,
			Color = col:Lerp(Color3.new(1, 1, 1), 0.2),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(c + cs.Pos + Vector3.new(1.6 * cs.Scale, 2.2 * cs.Scale, 0.8 * cs.Scale)) * CFrame.Angles(math.rad(-14), math.rad(i * 60), math.rad(104)),
			CanCollide = false,
			CastShadow = false,
			Parent = island,
		})
	end

	-- Palmiers bien visibles depuis l'ile 1 pour une silhouette tropicale claire a l'horizon
	local palmSpots = {
		{ Pos = Vector3.new(-32, 4.2, 16), Scale = 1.22, Rot = 25 },
		{ Pos = Vector3.new(34, 4.0, 18), Scale = 1.0, Rot = 310 },
		{ Pos = Vector3.new(34, 3.8, 4), Scale = 1.05, Rot = 60 },
		{ Pos = Vector3.new(-28, 2.6, -6), Scale = 0.94, Rot = 175 },
	}
	for _, ps in ipairs(palmSpots) do
		local palm = AssetLoader.CreatePalmTree(ps.Scale)
		palm:PivotTo(CFrame.new(c + ps.Pos) * CFrame.Angles(0, math.rad(ps.Rot), 0))
		palm.Parent = island
	end

	-- Rochers et caisses
	local rockSpots = {
		{ Pos = Vector3.new(36, 0.5, -14), Scale = 1.2, Rot = 40 },
		{ Pos = Vector3.new(-36, 0.4, -12), Scale = 1.1, Rot = 155 },
		{ Pos = Vector3.new(0, 4.4, 38), Scale = 1.3, Rot = 85 },
	}
	for _, rs in ipairs(rockSpots) do
		local rock = AssetLoader.CreateRockLarge(rs.Scale, biome.RockColor)
		rock:PivotTo(CFrame.new(c + rs.Pos) * CFrame.Angles(0, math.rad(rs.Rot), 0))
		rock.Parent = island
	end

	for i, off in ipairs({ Vector3.new(-14, 4.4, 8), Vector3.new(5.5, DECK_Y, -34) }) do
		local cr = AssetLoader.CreateCrate(0.9)
		cr:PivotTo(CFrame.new(c + off) * CFrame.Angles(0, math.rad(i * 35), 0))
		cr.Parent = island
	end
end

-- === ILE 3 : ABYSSES (sombre mais lisible, loin au nord-ouest sans couper la vue des 2 premieres iles) ===
local function buildAbyssTrench(mapFolder: Folder, stationsFolder: Folder)
	local biome = GameConfig.BIOMES_BY_ID.abyss_trench
	if not biome then
		return
	end
	local c = biome.Center

	local island = Instance.new("Folder")
	island.Name = "Island_abyss_trench"
	island.Parent = mapFolder

	buildSlopedBeachIsland(island, biome)

	-- Place de basalte claire pour garder un contraste fort avec le joueur
	local pathColor = Color3.fromRGB(118, 126, 152)
	makePart({
		Name = "AbyssPlaza",
		Size = Vector3.new(0.32, 22, 22),
		Color = pathColor,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(c + Vector3.new(0, 4.58, 20)) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = island,
	})
	buildPath(island, c + Vector3.new(0, 4.52, 20), c + Vector3.new(0, 4.52, -4), 7.5, pathColor)
	buildPath(island, c + Vector3.new(-6, 4.52, 18), c + Vector3.new(-22, 4.52, 12), 5.5, pathColor)
	buildPath(island, c + Vector3.new(6, 4.52, 18), c + Vector3.new(22, 4.52, 12), 5.5, pathColor)

	-- Ponton en bois sombre des Abysses
	buildWoodenPier(island, biome)
	local pierFolder = island:FindFirstChild("Pier_abyss_trench")
	if pierFolder then
		for _, desc in ipairs(pierFolder:GetDescendants()) do
			if desc:IsA("BasePart") then
				if desc.Name == "Plank" or string.sub(desc.Name, 1, 8) == "PierTip_" then
					desc.Color = Color3.fromRGB(88, 76, 106)
				elseif desc.Name == "LanternBulb" then
					desc.Color = Color3.fromRGB(168, 134, 255)
					local pl = desc:FindFirstChildOfClass("PointLight")
					if pl then
						pl.Color = Color3.fromRGB(178, 146, 255)
						pl.Brightness = 2.0
						pl.Range = 26
					end
				end
			end
		end
	end

	-- Arche rocheuse bioluminescente a l'entree du ponton (point d'interet central)
	local arch = AssetLoader.CreateAbyssArch(1.05)
	arch.Name = "AbyssEntranceArch"
	arch:PivotTo(CFrame.new(c + Vector3.new(0, 4.4, -4)))
	arch.Parent = island

	-- Cabane du Marchand locale
	local abyssHut = AssetLoader.CreateFishHut()
	abyssHut.Name = "AbyssFishHutStation"
	abyssHut:PivotTo(CFrame.new(c + Vector3.new(-23, 4.4, 12)) * CFrame.Angles(0, math.rad(42), 0))
	abyssHut.Parent = stationsFolder
	if abyssHut.PrimaryPart then
		addStationSign(abyssHut, "MARCHAND", "Vendre tes poissons", Color3.fromRGB(152, 98, 238), 2.4)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AbyssOpenBagPrompt"
		prompt.ActionText = "Vendre les poissons"
		prompt.ObjectText = "Marchand des Abysses"
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenBag")
		prompt.Parent = abyssHut.PrimaryPart
	end

	-- Autel de la Nouvelle Maree (Renaissance) a droite de la place
	local altar = AssetLoader.CreateRebirthAltar()
	altar.Name = "RebirthAltarStation"
	altar:PivotTo(CFrame.new(c + Vector3.new(23, 4.4, 12)))
	altar.Parent = stationsFolder
	if altar.PrimaryPart then
		addStationSign(altar, "NOUVELLE MARÉE", "Renaissance & Perles", Color3.fromRGB(132, 96, 238), 3.0)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "OpenRebirthPrompt"
		prompt.ActionText = "Ouvrir Nouvelle Marée"
		prompt.ObjectText = "Autel des Marées"
		prompt.MaxActivationDistance = 16
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenRebirth")
		prompt.Parent = altar.PrimaryPart
	end

	-- Barque de retour vers l'archipel
	local returnBoat = AssetLoader.CreateBoat(1.08)
	returnBoat.Name = "AbyssReturnBoat"
	returnBoat:PivotTo(CFrame.new(c + Vector3.new(-13, WATER_Y + 0.1, -34)) * CFrame.Angles(0, math.rad(18), 0))
	returnBoat.Parent = stationsFolder
	if returnBoat.PrimaryPart then
		addStationSign(returnBoat, "ARCHIPEL", "Retour aux îles", Color3.fromRGB(64, 178, 248), 3.2)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "AbyssReturnPrompt"
		prompt.ActionText = "Changer d'île"
		prompt.ObjectText = "Barque des Abysses"
		prompt.MaxActivationDistance = 18
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("StationAction", "OpenIslands")
		prompt.Parent = returnBoat.PrimaryPart
	end

	-- Coraux et cristaux bioluminescents des profondeurs (petites pointes lumineuses < 1.8 studs)
	local deepGlowColors = {
		Color3.fromRGB(168, 118, 252),
		Color3.fromRGB(92, 206, 246),
		Color3.fromRGB(248, 134, 186),
	}
	local clusterSpots = {
		{ Pos = Vector3.new(28, 2.2, -10), Scale = 1.2 },
		{ Pos = Vector3.new(-30, 1.8, -10), Scale = 1.15 },
		{ Pos = Vector3.new(34, 4.3, 22), Scale = 1.05 },
		{ Pos = Vector3.new(-34, 4.3, 24), Scale = 1.10 },
		{ Pos = Vector3.new(0, 4.4, 38), Scale = 1.30 },
	}
	for i, cs in ipairs(clusterSpots) do
		local glow = deepGlowColors[(i - 1) % #deepGlowColors + 1]
		local rock = AssetLoader.CreateRockLarge(cs.Scale, biome.RockColor)
		rock:PivotTo(CFrame.new(c + cs.Pos) * CFrame.Angles(0, math.rad(i * 55), 0))
		rock.Parent = island

		local crystal = makePart({
			Name = "AbyssCrystal_" .. tostring(i),
			Size = Vector3.new(1.1, 2.2, 1.1) * cs.Scale,
			Color = glow,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(c + cs.Pos + Vector3.new(0, 4.2 * cs.Scale, 0)) * CFrame.Angles(math.rad(14), math.rad(i * 40), math.rad(-10)),
			CanCollide = false,
			CastShadow = false,
			Parent = island,
		})
		if i <= 3 then
			local pl = Instance.new("PointLight")
			pl.Color = glow
			pl.Brightness = 1.4
			pl.Range = 22
			pl.Parent = crystal
		end
	end

	-- Arches secondaires sur les bords et caisses
	local sideArch = AssetLoader.CreateAbyssArch(0.85)
	sideArch.Name = "AbyssSideArch"
	sideArch:PivotTo(CFrame.new(c + Vector3.new(-36, 4.0, 6)) * CFrame.Angles(0, math.rad(68), 0))
	sideArch.Parent = island

	for i, off in ipairs({ Vector3.new(-15, 4.4, 10), Vector3.new(5.5, DECK_Y, -38) }) do
		local cr = AssetLoader.CreateCrate(0.92)
		cr:PivotTo(CFrame.new(c + off) * CFrame.Angles(0, math.rad(i * 42), 0))
		cr.Parent = island
	end
end

-- === ILOTS DECORATIFS A L'HORIZON (profondeur et cadre chaleureux) ===
local function buildHorizonIslets(mapFolder: Folder)
	local horizon = Instance.new("Folder")
	horizon.Name = "HorizonIslets"
	horizon.Parent = mapFolder

	local islets = {
		{ Pos = Vector3.new(-145, 0, -115), Radius = 24, Palms = 2 },
		{ Pos = Vector3.new(178, 0, -95), Radius = 26, Palms = 2 },
		{ Pos = Vector3.new(-110, 0, -295), Radius = 28, Palms = 3 },
	}

	for i, isl in ipairs(islets) do
		makePart({
			Name = "HorizonSand_" .. tostring(i),
			Size = Vector3.new(7.5, isl.Radius * 2, isl.Radius * 2),
			Color = Color3.fromRGB(236, 210, 154),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(isl.Pos + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = horizon,
		})
		makePart({
			Name = "HorizonGrass_" .. tostring(i),
			Size = Vector3.new(3.6, isl.Radius * 1.4, isl.Radius * 1.4),
			Color = Color3.fromRGB(118, 190, 82),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(isl.Pos + Vector3.new(0, 3.8, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = horizon,
		})
		local rk = AssetLoader.CreateRockLarge(1.3, Color3.fromRGB(168, 162, 150))
		rk:PivotTo(CFrame.new(isl.Pos + Vector3.new(isl.Radius * 0.45, 1.5, 4)) * CFrame.Angles(0, math.rad(i * 65), 0))
		rk.Parent = horizon

		for p = 1, isl.Palms do
			local ang = math.rad(p * 130 + i * 40)
			local palm = AssetLoader.CreatePalmTree(1.0 + (p % 2) * 0.2)
			palm:PivotTo(CFrame.new(isl.Pos + Vector3.new(math.cos(ang) * 7, 5.2, math.sin(ang) * 7)) * CFrame.Angles(0, ang, 0))
			palm.Parent = horizon
		end
	end
end

local function populateMapFolder(mapFolder: Folder)
	for _, child in ipairs(Workspace:GetChildren()) do
		if child:IsA("SpawnLocation") or child.Name == "Baseplate" or child.Name == "TideBoundMap" then
			child:Destroy()
		end
	end

	-- Fond marin sable lumineux sous l'eau turquoise (couvre les 3 iles)
	makePart({
		Name = "OceanSeabed",
		Size = Vector3.new(1280, 2, 1280),
		Color = Color3.fromRGB(186, 174, 134),
		CFrame = CFrame.new(-100, WATER_Y - 17, -190),
		CastShadow = false,
		Parent = mapFolder,
	})

	local stationsFolder = Instance.new("Folder")
	stationsFolder.Name = "Stations"
	stationsFolder.Parent = mapFolder

	buildSunlitBay(mapFolder, stationsFolder)
	buildCoralLagoon(mapFolder, stationsFolder)
	buildAbyssTrench(mapFolder, stationsFolder)
	buildHorizonIslets(mapFolder)
end

-- Applique les retouches de teintes (bois du ponton, herbe) et d'accents sur Workspace.Map charge depuis Map.rbxm
local function applyRuntimeMapPatches(mapFolder: Instance)
	local grassCol = Color3.fromRGB(118, 190, 82)
	local woodPlankA = Color3.fromRGB(150, 105, 65)
	local woodPlankB = Color3.fromRGB(138, 95, 58)
	local woodDark = Color3.fromRGB(118, 78, 46)
	local woodRail = Color3.fromRGB(172, 126, 82)

	local function patchText(txt: string): string
		local out = txt
		out = string.gsub(out, "equiper", "équiper")
		out = string.gsub(out, "Pieces", "Pièces")
		out = string.gsub(out, "Echoppe", "Échoppe")
		out = string.gsub(out, "Explorer les iles", "Explorer les îles")
		out = string.gsub(out, "BAIE ENSOLEILLEE", "BAIE ENSOLEILLÉE")
		out = string.gsub(out, "Retour a l'ile 1", "Retour à l'île 1")
		out = string.gsub(out, "Changer d'ile", "Changer d'île")
		return out
	end

	local abyssFolder = mapFolder:FindFirstChild("Island_abyss_trench")
	local plankIdx = 0
	for _, desc in ipairs(mapFolder:GetDescendants()) do
		if desc:IsA("BasePart") then
			if abyssFolder and desc:IsDescendantOf(abyssFolder) then
				continue
			end
			local n = desc.Name
			if n == "GrassTerrace" or string.sub(n, 1, 13) == "HorizonGrass_" then
				desc.Color = grassCol
			elseif n == "BackHillWest" then
				desc.Color = grassCol:Lerp(Color3.fromRGB(98, 174, 68), 0.15)
			elseif n == "BackHillEast" then
				desc.Color = grassCol:Lerp(Color3.fromRGB(142, 212, 92), 0.12)
			elseif n == "Plank" then
				plankIdx += 1
				desc.Color = if plankIdx % 2 == 1 then woodPlankA else woodPlankB
			elseif string.sub(n, 1, 8) == "PierTip_" then
				desc.Color = woodPlankA
			elseif string.sub(n, 1, 9) == "PierDeck_" or n == "BeamStringer" or n == "Piling" or n == "LanternPost" then
				desc.Color = woodDark
			elseif n == "PierRope" then
				desc.Color = woodRail
			end
		elseif desc:IsA("TextLabel") then
			desc.Text = patchText(desc.Text)
		elseif desc:IsA("ProximityPrompt") then
			desc.ActionText = patchText(desc.ActionText)
			desc.ObjectText = patchText(desc.ObjectText)
		end
	end

	-- Ajoute la 3e ile Abysses et le Panneau 3D de Classement si le Map.rbxm charge est plus ancien
	if mapFolder:IsA("Folder") then
		local seabed = mapFolder:FindFirstChild("OceanSeabed")
		if seabed and seabed:IsA("BasePart") then
			seabed.Size = Vector3.new(1280, 2, 1280)
			seabed.CFrame = CFrame.new(-100, WATER_Y - 17, -190)
		end

		local stationsFolder = mapFolder:FindFirstChild("Stations")
		if not stationsFolder or not stationsFolder:IsA("Folder") then
			stationsFolder = Instance.new("Folder")
			stationsFolder.Name = "Stations"
			stationsFolder.Parent = mapFolder
		end

		if not mapFolder:FindFirstChild("Island_abyss_trench") then
			buildAbyssTrench(mapFolder, stationsFolder :: Folder)
		end

		if not stationsFolder:FindFirstChild("LeaderboardBoardStation") then
			local bay = GameConfig.BIOMES_BY_ID.sunlit_bay
			local lbBoard = AssetLoader.CreateLeaderboardBoard()
			lbBoard.Name = "LeaderboardBoardStation"
			lbBoard:PivotTo(CFrame.new(bay.Center + Vector3.new(14.5, 4.4, -3.5)) * CFrame.Angles(0, math.rad(-28), 0))
			lbBoard.Parent = stationsFolder
			if lbBoard.PrimaryPart then
				local prompt = Instance.new("ProximityPrompt")
				prompt.Name = "OpenLeaderboardPrompt"
				prompt.ActionText = "Voir les classements"
				prompt.ObjectText = "Panneau des Records"
				prompt.MaxActivationDistance = 16
				prompt.RequiresLineOfSight = false
				prompt:SetAttribute("StationAction", "OpenLeaderboard")
				prompt.Parent = lbBoard.PrimaryPart
			end
		end
	end
end

-- Point d'entree Edit-mode et Runtime :
-- Cree un Folder nomme "Map". Si Workspace.Map existe deja au lancement, on le reutilise.
function MapBuilder.Build(parent: Instance?): Instance
	configureLighting()

	local isRunning = RunService:IsRunning()

	if parent == nil or parent == Workspace then
		local existing = Workspace:FindFirstChild("Map")
		if existing and #existing:GetChildren() > 0 then
			if isRunning then
				configureOceanTerrain(true) -- le terrain n'est pas contenu dans Map.rbxm
				applyRuntimeMapPatches(existing)
				return existing
			end
			existing:Destroy()
		elseif existing then
			existing:Destroy()
		end

		configureOceanTerrain(true)
		local mapFolder = Instance.new("Folder")
		mapFolder.Name = "Map"
		mapFolder.Parent = Workspace
		populateMapFolder(mapFolder)
		return mapFolder
	end

	if isRunning and #parent:GetChildren() > 0 then
		configureOceanTerrain(false)
		return parent
	end

	configureOceanTerrain(true)

	local targetFolder: Folder
	if parent:IsA("Folder") then
		parent:ClearAllChildren()
		targetFolder = parent
	else
		local existing = parent:FindFirstChild("Map")
		if existing then
			existing:Destroy()
		end
		targetFolder = Instance.new("Folder")
		targetFolder.Name = "Map"
		targetFolder.Parent = parent
	end

	populateMapFolder(targetFolder)
	return targetFolder
end

return MapBuilder
