--!strict
-- ServerScriptService/MapBuilder.luau
-- Construit l'archipel océanique de TideBound (océan lumineux, 4 îles & quais en bois,
-- phare, Marchand de poissons + Ancre dorée, barques, statue Léviathan, Classement 3D et météo dynamique).

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)

local MapBuilder = {}

local leaderboardRows: { TextLabel } = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	CanCollide: boolean?,
	Transparency: number?,
	Parent: Instance?,
}): Part
	local p = Instance.new("Part")
	p.Name = props.Name
	p.Size = props.Size
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	if props.Shape then p.Shape = props.Shape end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = true
	p.CanCollide = if props.CanCollide ~= nil then props.CanCollide else true
	p.Transparency = props.Transparency or 0
	if props.CFrame then p.CFrame = props.CFrame end
	if props.Parent then p.Parent = props.Parent end
	return p
end

local function addSign(parent: BasePart, title: string, sub: string, accent: Color3, yOff: number)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 210, 0, 70)
	gui.StudsOffset = Vector3.new(0, yOff, 0)
	gui.MaxDistance = 90
	gui.Parent = parent

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	bg.BackgroundTransparency = 0.16
	bg.Parent = gui
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 12)
	c.Parent = bg
	local st = Instance.new("UIStroke")
	st.Color = accent
	st.Thickness = 2.4
	st.Parent = bg

	local l1 = Instance.new("TextLabel")
	l1.Size = UDim2.new(1, -10, 0.56, 0)
	l1.Position = UDim2.new(0, 5, 0, 4)
	l1.BackgroundTransparency = 1
	l1.Font = Enum.Font.FredokaOne
	l1.Text = title
	l1.TextColor3 = Color3.new(1, 1, 1)
	l1.TextScaled = true
	l1.Parent = bg

	local l2 = Instance.new("TextLabel")
	l2.Size = UDim2.new(1, -10, 0.36, 0)
	l2.Position = UDim2.new(0, 5, 0.58, 0)
	l2.BackgroundTransparency = 1
	l2.Font = Enum.Font.GothamBold
	l2.Text = sub
	l2.TextColor3 = accent
	l2.TextScaled = true
	l2.Parent = bg
end

function MapBuilder.ApplyWeather(weather: GameConfig.WeatherDef)
	TweenService:Create(Lighting, TweenInfo.new(2.5), { ClockTime = weather.ClockTime }):Play()
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo then
		TweenService:Create(atmo, TweenInfo.new(2.5), {
			Color = weather.AtmoColor,
			Decay = weather.AtmoDecay,
		}):Play()
	end
end

local function configureLighting()
	Lighting.ClockTime = 14.5
	Lighting.Brightness = 2.3
	Lighting.GlobalShadows = true

	if not Lighting:FindFirstChildOfClass("Atmosphere") then
		local atmo = Instance.new("Atmosphere")
		atmo.Density = 0.24
		atmo.Offset = 0.25
		atmo.Color = Color3.fromRGB(175, 232, 255)
		atmo.Decay = Color3.fromRGB(253, 224, 171)
		atmo.Glare = 0.35
		atmo.Haze = 1.4
		atmo.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("BloomEffect") then
		local bloom = Instance.new("BloomEffect")
		bloom.Intensity = 0.5
		bloom.Size = 20
		bloom.Threshold = 1.25
		bloom.Parent = Lighting
	end
	if not Lighting:FindFirstChildOfClass("ColorCorrectionEffect") then
		local cc = Instance.new("ColorCorrectionEffect")
		cc.Brightness = 0.04
		cc.Contrast = 0.1
		cc.Saturation = 0.22
		cc.Parent = Lighting
	end
end

function MapBuilder.UpdateLeaderboard(entries: { { Name: string, BiggestKg: number, TotalCaught: number } })
	for i, lbl in ipairs(leaderboardRows) do
		if lbl and lbl.Parent then
			local e = entries[i]
			if e then
				lbl.Text = string.format("  #%d  %s  •  🏆 %s  •  🐟 %d", i, e.Name, FormatNumber.FormatWeight(e.BiggestKg), e.TotalCaught)
			else
				lbl.Text = string.format("  #%d  —", i)
			end
		end
	end
end

local function buildBiomeIsland(parent: Folder, biome: GameConfig.BiomeDef)
	local f = Instance.new("Folder")
	f.Name = "Biome_" .. biome.Id
	f.Parent = parent

	-- Île sablonneuse / volcanique / abyssale
	makePart({
		Name = "IslandBase",
		Size = Vector3.new(8, biome.Radius * 2, biome.Radius * 2),
		Color = biome.LandColor,
		Material = if biome.Id == "sunlit_pier" then Enum.Material.Sand else Enum.Material.Slate,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(biome.Center - Vector3.new(0, 2, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = f,
	})

	-- Jetée en bois qui avance au-dessus de l'océan pour pêcher
	local dockStart = biome.Center + Vector3.new(0, 0, -(biome.Radius - 6))
	local dockLen = (biome.DockEnd - dockStart).Magnitude + 10
	local dockMid = (dockStart + biome.DockEnd) * 0.5
	local dock = makePart({
		Name = "FishingDock_" .. biome.Id,
		Size = Vector3.new(12, 1.4, dockLen),
		Color = Color3.fromRGB(146, 98, 62),
		Material = Enum.Material.WoodPlanks,
		CFrame = CFrame.lookAt(dockMid + Vector3.new(0, 2.2, 0), biome.DockEnd + Vector3.new(0, 2.2, 0)),
		Parent = f,
	})
	dock:SetAttribute("BiomeId", biome.Id)

	-- Lanternes de quai
	for _, side in ipairs({ -5.2, 5.2 }) do
		local post = makePart({
			Name = "DockPost",
			Size = Vector3.new(0.9, 5.5, 0.9),
			Color = Color3.fromRGB(110, 72, 46),
			Material = Enum.Material.Wood,
			CFrame = CFrame.new(biome.DockEnd + Vector3.new(side, 4.5, 2)),
			Parent = f,
		})
		local lamp = makePart({
			Name = "DockLamp",
			Size = Vector3.new(1.3, 1.3, 1.3),
			Color = biome.AccentColor,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = post.CFrame * CFrame.new(0, 3.2, 0),
			CanCollide = false,
			Parent = f,
		})
		local light = Instance.new("PointLight")
		light.Color = biome.AccentColor
		light.Brightness = 1.8
		light.Range = 20
		light.Parent = lamp
	end

	-- Barque amarrée à côté du quai (utilise WoodenBoat si importé)
	local boat = AssetLoader.CreateBoatModel(biome.AccentColor)
	boat:PivotTo(CFrame.new(biome.DockEnd + Vector3.new(12, 1.8, 8)) * CFrame.Angles(0, math.rad(20), 0))
	boat.Parent = f

	-- Panneau de Biome
	local signPost = makePart({
		Name = "BiomeSignPost",
		Size = Vector3.new(1.5, 7, 1.5),
		Color = Color3.fromRGB(30, 41, 59),
		CFrame = CFrame.new(biome.Center + Vector3.new(0, 5.5, -18)),
		Parent = f,
	})
	addSign(signPost, "🏝️ " .. biome.NameFR, biome.NameEN, biome.AccentColor, 5.5)

	-- Statue du Léviathan sur la Fosse Abyssale
	if biome.Id == "abyssal_trench" then
		local statue = AssetLoader.CreateLeviathanStatue()
		statue:PivotTo(CFrame.new(biome.Center + Vector3.new(0, 2, 16)))
		statue.Parent = f
	end
end

function MapBuilder.Build(): Folder
	configureLighting()
	table.clear(leaderboardRows)

	for _, ch in ipairs(Workspace:GetChildren()) do
		if ch:IsA("SpawnLocation") or ch.Name == "Baseplate" or ch.Name == "TideBoundMap" then
			ch:Destroy()
		end
	end

	local mapFolder = Instance.new("Folder")
	mapFolder.Name = "TideBoundMap"
	mapFolder.Parent = Workspace

	-- Océan immense translucide + fond marin profond
	makePart({
		Name = "OceanFloor",
		Size = Vector3.new(900, 2, 900),
		Color = Color3.fromRGB(12, 42, 72),
		Material = Enum.Material.Sand,
		CFrame = CFrame.new(0, -10, -100),
		Parent = mapFolder,
	})
	makePart({
		Name = "OceanSurface",
		Size = Vector3.new(900, 1.2, 900),
		Color = Color3.fromRGB(20, 165, 205),
		Material = Enum.Material.Glass,
		Transparency = 0.25,
		CanCollide = false,
		CFrame = CFrame.new(0, 2.8, -100),
		Parent = mapFolder,
	})

	for _, biome in ipairs(GameConfig.BIOMES) do
		buildBiomeIsland(mapFolder, biome)
	end

	-- Hub sur Sunlit Pier (Spawn, Phare, Marchand + Ancre, Boutique Cannes, Classement 3D)
	local hub = GameConfig.BIOMES_BY_ID.sunlit_pier.Center

	local spawnPad = Instance.new("SpawnLocation")
	spawnPad.Name = "TideBoundSpawn"
	spawnPad.Size = Vector3.new(12, 1, 12)
	spawnPad.CFrame = CFrame.new(hub + Vector3.new(0, 2.5, 16))
	spawnPad.Anchored = true
	spawnPad.Color = Color3.fromRGB(34, 211, 238)
	spawnPad.Duration = 0
	spawnPad.Parent = mapFolder

	-- Stand Marchand de Poissons (vendre ses prises) + Ancre Dorée
	local merchantBase = makePart({
		Name = "MerchantStation",
		Size = Vector3.new(10, 2.4, 6),
		Color = Color3.fromRGB(30, 41, 59),
		CFrame = CFrame.new(hub + Vector3.new(-22, 3.2, 6)) * CFrame.Angles(0, math.rad(35), 0),
		Parent = mapFolder,
	})
	addSign(merchantBase, "🐟 MARCHAND / MERCHANT", "Vendre tes poissons", Color3.fromRGB(250, 204, 21), 7.0)
	local merchPrompt = Instance.new("ProximityPrompt")
	merchPrompt.ActionText = "Vendre / Sell Fish"
	merchPrompt.ObjectText = "Fish Merchant"
	merchPrompt.MaxActivationDistance = 14
	merchPrompt.RequiresLineOfSight = false
	merchPrompt:SetAttribute("StationAction", "OpenBag")
	merchPrompt.Parent = merchantBase

	local anchor = AssetLoader.CreateAnchorModel()
	anchor:PivotTo(CFrame.new(hub + Vector3.new(-30, 2.0, 2)))
	anchor.Parent = mapFolder

	-- Stand Boutique Cannes & Appâts
	local shopBase = makePart({
		Name = "RodShopStation",
		Size = Vector3.new(10, 2.4, 6),
		Color = Color3.fromRGB(30, 41, 59),
		CFrame = CFrame.new(hub + Vector3.new(22, 3.2, 6)) * CFrame.Angles(0, math.rad(-35), 0),
		Parent = mapFolder,
	})
	addSign(shopBase, "🎣 CANNES & APPÂTS", "Rods & Baits Shop", Color3.fromRGB(56, 189, 248), 7.0)
	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.ActionText = "Boutique / Shop"
	shopPrompt.ObjectText = "Angler Shop"
	shopPrompt.MaxActivationDistance = 14
	shopPrompt.RequiresLineOfSight = false
	shopPrompt:SetAttribute("StationAction", "OpenShop")
	shopPrompt.Parent = shopBase

	-- Phare lumineux sur la colline sud
	makePart({
		Name = "LighthouseTower",
		Size = Vector3.new(24, 9, 9),
		Color = Color3.fromRGB(248, 250, 252),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(hub + Vector3.new(28, 14, 24)) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = mapFolder,
	})
	local beacon = makePart({
		Name = "LighthouseBeacon",
		Size = Vector3.new(6, 6, 6),
		Color = Color3.fromRGB(250, 204, 21),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(hub + Vector3.new(28, 28, 24)),
		CanCollide = false,
		Parent = mapFolder,
	})
	local bLight = Instance.new("PointLight")
	bLight.Color = Color3.fromRGB(250, 204, 21)
	bLight.Brightness = 3.0
	bLight.Range = 45
	bLight.Parent = beacon

	-- Panneau 3D des Plus Grosses Prises du serveur
	local board = makePart({
		Name = "LeaderboardBoard",
		Size = Vector3.new(14, 9.5, 1.2),
		Color = Color3.fromRGB(15, 23, 42),
		CFrame = CFrame.new(hub + Vector3.new(0, 7.5, 32)) * CFrame.Angles(0, math.rad(180), 0),
		Parent = mapFolder,
	})
	local sgui = Instance.new("SurfaceGui")
	sgui.Face = Enum.NormalId.Front
	sgui.CanvasSize = Vector2.new(620, 420)
	sgui.Parent = board

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	bg.Parent = sgui

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -20, 0, 68)
	hdr.Position = UDim2.new(0, 10, 0, 12)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.FredokaOne
	hdr.Text = "🏆 PLUS GROSSES PRISES DU SERVEUR"
	hdr.TextColor3 = Color3.fromRGB(250, 204, 21)
	hdr.TextScaled = true
	hdr.Parent = bg

	for i = 1, 5 do
		local row = Instance.new("TextLabel")
		row.Size = UDim2.new(1, -36, 0, 54)
		row.Position = UDim2.new(0, 18, 0, 86 + (i - 1) * 62)
		row.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
		row.Font = Enum.Font.GothamBold
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.Text = string.format("  #%d  —", i)
		row.TextColor3 = if i == 1 then Color3.fromRGB(250, 204, 21) else Color3.new(1, 1, 1)
		row.TextSize = 24
		row.Parent = bg
		local rc = Instance.new("UICorner")
		rc.CornerRadius = UDim.new(0, 10)
		rc.Parent = row
		table.insert(leaderboardRows, row)
	end

	return mapFolder
end

return MapBuilder
