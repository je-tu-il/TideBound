--!strict
-- ReplicatedStorage/Modules/AssetLoader.luau
-- Charge les modeles 3D depuis ReplicatedStorage.Assets.<Nom> (pivot au sol)
-- avec replis proceduraux chaleureux en SmoothPlastic (sans grandes surfaces Neon) et warn unique par modele absent.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetLoader = {}

local warnedMissing: { [string]: boolean } = {}

local function getAssetsFolder(): Folder?
	local folder = ReplicatedStorage:FindFirstChild("Assets")
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	Anchored: boolean?,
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
	p.Anchored = if props.Anchored ~= nil then props.Anchored else true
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
	Anchored: boolean?,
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
	w.Anchored = if props.Anchored ~= nil then props.Anchored else true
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

local function wrapClonedAsset(template: Instance, targetHeight: number, anchored: boolean, canCollide: boolean): Model
	local model = Instance.new("Model")
	model.Name = template.Name

	local clone = template:Clone()
	if clone:IsA("Model") then
		for _, child in ipairs(clone:GetChildren()) do
			child.Parent = model
		end
		clone:Destroy()
	else
		clone.Parent = model
	end

	local hasPart = false
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = anchored
			desc.CanCollide = canCollide
			if desc:IsA("MeshPart") then
				if desc.TextureID ~= "" or desc:FindFirstChildOfClass("SurfaceAppearance") ~= nil then
					desc.Color = Color3.new(1, 1, 1)
				end
			end
			hasPart = true
		end
	end

	if hasPart then
		local _, bboxSize = model:GetBoundingBox()
		local height = math.max(bboxSize.Y, 0.01)
		if targetHeight > 0 then
			model:ScaleTo(targetHeight / height)
		end
		local pivotCF, newSize = model:GetBoundingBox()
		local anchor = makePart({
			Name = "RootAnchor",
			Size = Vector3.new(math.max(1.2, newSize.X), math.max(1.2, newSize.Y), math.max(1.2, newSize.Z)),
			Color = Color3.new(1, 1, 1),
			CFrame = pivotCF,
			Anchored = anchored,
			CanCollide = false,
			CastShadow = false,
			Transparency = 1,
			Parent = model,
		})
		model.PrimaryPart = anchor
		model.WorldPivot = CFrame.new(pivotCF.Position.X, pivotCF.Position.Y - newSize.Y * 0.5, pivotCF.Position.Z)
	end

	return model
end

function AssetLoader.TryCloneAsset(
	modelName: string?,
	targetHeight: number,
	anchored: boolean?,
	canCollide: boolean?
): Model?
	if not modelName or modelName == "" then
		return nil
	end
	local folder = getAssetsFolder()
	local template = if folder then folder:FindFirstChild(modelName) else nil
	if template then
		return wrapClonedAsset(
			template,
			targetHeight,
			if anchored ~= nil then anchored else true,
			if canCollide ~= nil then canCollide else true
		)
	end
	if not warnedMissing[modelName] then
		warnedMissing[modelName] = true
		warn("[AssetLoader] Modele absent dans ReplicatedStorage.Assets : " .. modelName .. " (repli procedural utilise)")
	end
	return nil
end

-- === PALMIER (PalmTree : 12x18x12) ===
function AssetLoader.CreatePalmTree(scale: number): Model
	local custom = AssetLoader.TryCloneAsset("PalmTree", 18.0 * scale, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "PalmTree"

	local trunkColA = Color3.fromRGB(164, 114, 72)
	local trunkColB = Color3.fromRGB(146, 98, 60)

	local segments = {
		{ Pos = Vector3.new(0, 1.8, 0), Size = Vector3.new(3.8, 2.2, 2.2), Tilt = 5 },
		{ Pos = Vector3.new(0.4, 5.2, 0), Size = Vector3.new(3.8, 1.95, 1.95), Tilt = 11 },
		{ Pos = Vector3.new(1.1, 8.5, 0), Size = Vector3.new(3.8, 1.72, 1.72), Tilt = 15 },
		{ Pos = Vector3.new(2.0, 11.7, 0), Size = Vector3.new(3.6, 1.50, 1.50), Tilt = 12 },
		{ Pos = Vector3.new(2.6, 14.7, 0), Size = Vector3.new(3.2, 1.32, 1.32), Tilt = 6 },
	}
	for i, seg in ipairs(segments) do
		local p = makePart({
			Name = "TrunkSeg" .. tostring(i),
			Size = seg.Size * scale,
			Color = if i % 2 == 1 then trunkColA else trunkColB,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(seg.Pos * scale) * CFrame.Angles(0, 0, math.rad(90 - seg.Tilt)),
			CanCollide = i <= 2,
			CastShadow = i <= 3,
			Parent = model,
		})
		if i == 1 then
			model.PrimaryPart = p
		end
	end

	local crownPos = Vector3.new(2.8, 16.0, 0) * scale

	-- Noix de coco sous la couronne
	for i = 1, 3 do
		local ang = math.rad(i * 120)
		makePart({
			Name = "Coconut" .. tostring(i),
			Size = Vector3.new(1.25, 1.25, 1.25) * scale,
			Color = Color3.fromRGB(116, 74, 44),
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(crownPos + Vector3.new(math.cos(ang) * 0.9 * scale, -0.7 * scale, math.sin(ang) * 0.9 * scale)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- 6 grandes palmes courbees en 2 segments
	local frondColA = Color3.fromRGB(88, 186, 74)
	local frondColB = Color3.fromRGB(108, 206, 86)
	for i = 1, 6 do
		local yaw = math.rad(i * 60 + 15)
		local dirCF = CFrame.new(crownPos) * CFrame.Angles(0, yaw, 0)
		makePart({
			Name = "FrondBase" .. tostring(i),
			Size = Vector3.new(2.3, 0.45, 4.6) * scale,
			Color = if i % 2 == 0 then frondColA else frondColB,
			CFrame = dirCF * CFrame.Angles(math.rad(16), 0, 0) * CFrame.new(0, 0, 2.3 * scale),
			CanCollide = false,
			CastShadow = i % 2 == 1,
			Parent = model,
		})
		makePart({
			Name = "FrondTip" .. tostring(i),
			Size = Vector3.new(1.75, 0.36, 4.0) * scale,
			Color = frondColB,
			CFrame = dirCF * CFrame.new(0, 0.7 * scale, 4.3 * scale) * CFrame.Angles(math.rad(-26), 0, 0) * CFrame.new(0, 0, 1.8 * scale),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === CABANE DU MARCHAND (FishHut : 16x15x14) ===
function AssetLoader.CreateFishHut(): Model
	local custom = AssetLoader.TryCloneAsset("FishHut", 15.0, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "FishHut"

	local woodDark = Color3.fromRGB(132, 88, 54)
	local woodWall = Color3.fromRGB(198, 154, 104)
	local woodDeck = Color3.fromRGB(172, 126, 78)
	local roofBlue = Color3.fromRGB(62, 148, 218)
	local roofBlueDark = Color3.fromRGB(48, 122, 188)

	-- Pilotis courts + plancher bois
	for _, x in ipairs({ -6.8, 6.8 }) do
		for _, z in ipairs({ -5.6, 5.6 }) do
			makePart({
				Name = "Stilt",
				Size = Vector3.new(1.1, 2.4, 1.1),
				Color = woodDark,
				CFrame = CFrame.new(x, 1.2, z),
				Parent = model,
			})
		end
	end

	local deck = makePart({
		Name = "HutDeck",
		Size = Vector3.new(15.6, 0.9, 13.4),
		Color = woodDeck,
		CFrame = CFrame.new(0, 2.2, 0),
		Parent = model,
	})
	model.PrimaryPart = deck

	-- Marche d'entree a l'avant (+Z)
	makePart({
		Name = "FrontStep",
		Size = Vector3.new(6.4, 1.1, 2.0),
		Color = woodDark,
		CFrame = CFrame.new(0, 0.95, 7.2),
		CastShadow = false,
		Parent = model,
	})

	-- Corps de la cabane (arriere) + comptoir accueillant (avant)
	makePart({
		Name = "CabinBody",
		Size = Vector3.new(13.2, 6.8, 7.6),
		Color = woodWall,
		CFrame = CFrame.new(0, 6.0, -2.0),
		Parent = model,
	})
	makePart({
		Name = "FrontCounter",
		Size = Vector3.new(10.6, 2.8, 2.4),
		Color = woodDark,
		CFrame = CFrame.new(0, 4.0, 3.8),
		Parent = model,
	})
	makePart({
		Name = "CounterTop",
		Size = Vector3.new(11.4, 0.45, 3.0),
		Color = Color3.fromRGB(228, 190, 138),
		CFrame = CFrame.new(0, 5.6, 3.8),
		Parent = model,
	})

	-- Poteaux de veranda
	for _, x in ipairs({ -6.0, 6.0 }) do
		makePart({
			Name = "PorchPost",
			Size = Vector3.new(0.85, 7.2, 0.85),
			Color = woodDark,
			CFrame = CFrame.new(x, 6.2, 5.6),
			Parent = model,
		})
	end

	-- Toit bleu double pente
	makePart({
		Name = "RoofFront",
		Size = Vector3.new(16.6, 0.75, 8.6),
		Color = roofBlue,
		CFrame = CFrame.new(0, 11.4, 3.2) * CFrame.Angles(math.rad(24), 0, 0),
		Parent = model,
	})
	makePart({
		Name = "RoofBack",
		Size = Vector3.new(16.6, 0.75, 8.6),
		Color = roofBlueDark,
		CFrame = CFrame.new(0, 11.4, -3.2) * CFrame.Angles(math.rad(-24), 0, 0),
		Parent = model,
	})
	makePart({
		Name = "RoofRidge",
		Size = Vector3.new(16.8, 0.9, 1.1),
		Color = Color3.fromRGB(246, 244, 236),
		CFrame = CFrame.new(0, 13.3, 0),
		CastShadow = false,
		Parent = model,
	})

	-- Enseigne poisson en bois sur le fronton
	makePart({
		Name = "FishSignBoard",
		Size = Vector3.new(4.2, 2.0, 0.45),
		Color = Color3.fromRGB(248, 190, 54),
		CFrame = CFrame.new(0, 10.2, 6.3),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	makePart({
		Name = "FishSignEmblem",
		Size = Vector3.new(2.2, 1.1, 0.55),
		Color = Color3.fromRGB(58, 166, 238),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(-0.3, 10.2, 6.45),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Petite lanterne chaude (< 1.2 stud Neon)
	makePart({
		Name = "HutLantern",
		Size = Vector3.new(0.85, 1.0, 0.85),
		Color = Color3.fromRGB(255, 224, 132),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(6.0, 8.4, 6.2),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === ECHOPPE DES CANNES (RodStall : 13x12x9) ===
function AssetLoader.CreateRodStall(): Model
	local custom = AssetLoader.TryCloneAsset("RodStall", 12.0, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "RodStall"

	local woodDark = Color3.fromRGB(136, 92, 56)
	local woodWarm = Color3.fromRGB(184, 136, 86)
	local stripeBlue = Color3.fromRGB(56, 154, 228)
	local stripeWhite = Color3.fromRGB(250, 248, 242)

	local deck = makePart({
		Name = "StallDeck",
		Size = Vector3.new(13.0, 0.85, 8.8),
		Color = woodDark,
		CFrame = CFrame.new(0, 0.42, 0),
		Parent = model,
	})
	model.PrimaryPart = deck

	makePart({
		Name = "StallCounter",
		Size = Vector3.new(11.4, 2.8, 2.3),
		Color = woodWarm,
		CFrame = CFrame.new(0, 2.2, 2.5),
		Parent = model,
	})
	makePart({
		Name = "StallTop",
		Size = Vector3.new(12.0, 0.42, 2.9),
		Color = Color3.fromRGB(224, 182, 126),
		CFrame = CFrame.new(0, 3.8, 2.5),
		Parent = model,
	})

	for _, x in ipairs({ -5.6, 5.6 }) do
		for _, z in ipairs({ -3.6, 3.6 }) do
			makePart({
				Name = "Post",
				Size = Vector3.new(0.8, 8.4, 0.8),
				Color = woodDark,
				CFrame = CFrame.new(x, 5.0, z),
				Parent = model,
			})
		end
	end

	-- Auvent raye bleu et blanc
	local stripes = 7
	local totalW = 13.4
	local sw = totalW / stripes
	for i = 1, stripes do
		local x = -totalW * 0.5 + (i - 0.5) * sw
		makePart({
			Name = "Awning" .. tostring(i),
			Size = Vector3.new(sw + 0.04, 0.55, 10.0),
			Color = if i % 2 == 1 then stripeBlue else stripeWhite,
			CFrame = CFrame.new(x, 9.4, 0.2) * CFrame.Angles(math.rad(12), 0, 0),
			CastShadow = true,
			Parent = model,
		})
	end

	-- Ratelier de 3 cannes colorees a l'arriere
	makePart({
		Name = "RodRack",
		Size = Vector3.new(7.4, 0.7, 1.0),
		Color = woodDark,
		CFrame = CFrame.new(-1.0, 2.2, -2.8),
		CastShadow = false,
		Parent = model,
	})
	for i, col in ipairs({ Color3.fromRGB(118, 196, 86), Color3.fromRGB(246, 108, 152), Color3.fromRGB(248, 192, 42) }) do
		makePart({
			Name = "DisplayRod" .. tostring(i),
			Size = Vector3.new(0.24, 5.8, 0.24),
			Color = col,
			CFrame = CFrame.new(-3.2 + (i - 1) * 2.2, 4.4, -2.6) * CFrame.Angles(math.rad(-10), 0, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Tonneau de pecheur a droite
	makePart({
		Name = "Barrel",
		Size = Vector3.new(2.8, 2.2, 2.2),
		Color = woodWarm,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(4.4, 2.2, -1.6) * CFrame.Angles(0, 0, math.rad(90)),
		CastShadow = false,
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === PHARE (Lighthouse : 12x34x12) ===
function AssetLoader.CreateLighthouse(): Model
	local custom = AssetLoader.TryCloneAsset("Lighthouse", 34.0, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "Lighthouse"

	local red = Color3.fromRGB(224, 68, 68)
	local white = Color3.fromRGB(248, 246, 240)
	local stone = Color3.fromRGB(142, 148, 160)

	local base = makePart({
		Name = "LighthouseBase",
		Size = Vector3.new(3.2, 12.6, 12.6),
		Color = stone,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 1.6, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	model.PrimaryPart = base

	-- 5 anneaux rayes rouge et blanc qui s'affinent vers le haut
	local rings = {
		{ Y = 5.6, H = 4.8, D = 10.6, Col = white },
		{ Y = 10.4, H = 4.8, D = 9.8, Col = red },
		{ Y = 15.2, H = 4.8, D = 9.0, Col = white },
		{ Y = 20.0, H = 4.8, D = 8.2, Col = red },
		{ Y = 24.4, H = 4.0, D = 7.5, Col = white },
	}
	for i, r in ipairs(rings) do
		makePart({
			Name = "TowerRing" .. tostring(i),
			Size = Vector3.new(r.H, r.D, r.D),
			Color = r.Col,
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(0, r.Y, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Parent = model,
		})
	end

	-- Balcon + lanterne jaune (accent Neon < 2.8 studs a l'interieur de la verriere)
	makePart({
		Name = "Gallery",
		Size = Vector3.new(1.1, 9.4, 9.4),
		Color = Color3.fromRGB(72, 82, 98),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 26.8, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	makePart({
		Name = "GlassRoom",
		Size = Vector3.new(3.8, 5.8, 5.8),
		Color = Color3.fromRGB(224, 242, 255),
		Material = Enum.Material.Glass,
		Transparency = 0.42,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 29.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	makePart({
		Name = "LampCore",
		Size = Vector3.new(2.4, 2.4, 2.4),
		Color = Color3.fromRGB(255, 224, 96),
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 29.2, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Coupole rouge au sommet
	makePart({
		Name = "RoofDome",
		Size = Vector3.new(6.8, 3.6, 6.8),
		Color = red,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 32.0, 0),
		CastShadow = false,
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === BARQUE EN BOIS (Boat : 7x4x13) ===
function AssetLoader.CreateBoat(scale: number?): Model
	local s = scale or 1
	local custom = AssetLoader.TryCloneAsset("Boat", 4.0 * s, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "Boat"

	local woodHull = Color3.fromRGB(168, 114, 68)
	local woodDark = Color3.fromRGB(126, 82, 48)
	local redStripe = Color3.fromRGB(224, 72, 72)

	local bottom = makePart({
		Name = "HullBottom",
		Size = Vector3.new(5.6, 1.3, 9.6) * s,
		Color = woodDark,
		CFrame = CFrame.new(0, 0.65 * s, 0),
		Parent = model,
	})
	model.PrimaryPart = bottom

	-- Proue effilee
	makeWedge({
		Name = "Bow",
		Size = Vector3.new(5.4, 1.9, 3.2) * s,
		Color = woodHull,
		CFrame = CFrame.new(0, 1.2 * s, -6.2 * s) * CFrame.Angles(0, 0, math.rad(180)),
		Parent = model,
	})

	-- Flancs + bande rouge
	for _, side in ipairs({ -2.7, 2.7 }) do
		makePart({
			Name = "Gunwale",
			Size = Vector3.new(0.65, 1.6, 9.8) * s,
			Color = woodHull,
			CFrame = CFrame.new(side * s, 1.8 * s, 0),
			Parent = model,
		})
		makePart({
			Name = "RedStripe",
			Size = Vector3.new(0.72, 0.55, 9.9) * s,
			Color = redStripe,
			CFrame = CFrame.new(side * s, 2.1 * s, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Bancs transversaux
	for _, z in ipairs({ -2.0, 2.0 }) do
		makePart({
			Name = "Bench",
			Size = Vector3.new(5.2, 0.45, 1.4) * s,
			Color = Color3.fromRGB(204, 158, 104),
			CFrame = CFrame.new(0, 1.85 * s, z * s),
			CastShadow = false,
			Parent = model,
		})
	end

	-- Arriere
	makePart({
		Name = "Stern",
		Size = Vector3.new(5.6, 1.7, 0.7) * s,
		Color = woodHull,
		CFrame = CFrame.new(0, 1.8 * s, 4.8 * s),
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === ROCHER COTIER (RockLarge : 9x7x8) ===
function AssetLoader.CreateRockLarge(scale: number, rockColor: Color3?): Model
	local custom = AssetLoader.TryCloneAsset("RockLarge", 7.0 * scale, true, true)
	if custom then
		return custom
	end

	local col = rockColor or Color3.fromRGB(168, 162, 150)
	local model = Instance.new("Model")
	model.Name = "RockLarge"

	local main = makePart({
		Name = "MainRock",
		Size = Vector3.new(7.4, 5.4, 6.4) * scale,
		Color = col,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 2.4 * scale, 0),
		Parent = model,
	})
	model.PrimaryPart = main

	makePart({
		Name = "SideRockA",
		Size = Vector3.new(4.8, 3.6, 4.6) * scale,
		Color = col:Lerp(Color3.fromRGB(122, 118, 112), 0.22),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(3.1 * scale, 1.6 * scale, 1.2 * scale),
		CastShadow = false,
		Parent = model,
	})

	makePart({
		Name = "SideRockB",
		Size = Vector3.new(3.8, 2.8, 3.8) * scale,
		Color = col:Lerp(Color3.new(1, 1, 1), 0.12),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(-2.8 * scale, 1.2 * scale, -1.1 * scale),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === CAISSE DE POISSONS (Crate : 4x4x4) ===
function AssetLoader.CreateCrate(scale: number?): Model
	local s = scale or 1
	local custom = AssetLoader.TryCloneAsset("Crate", 4.0 * s, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "Crate"

	local box = makePart({
		Name = "CrateBox",
		Size = Vector3.new(3.4, 2.8, 3.4) * s,
		Color = Color3.fromRGB(178, 130, 80),
		CFrame = CFrame.new(0, 1.4 * s, 0),
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = box

	makePart({
		Name = "CrateRim",
		Size = Vector3.new(3.7, 0.5, 3.7) * s,
		Color = Color3.fromRGB(142, 96, 56),
		CFrame = CFrame.new(0, 2.75 * s, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Petits poissons colores qui depassent de la caisse
	for i, col in ipairs({ Color3.fromRGB(58, 174, 242), Color3.fromRGB(246, 148, 56), Color3.fromRGB(248, 206, 68) }) do
		makePart({
			Name = "CrateFish" .. tostring(i),
			Size = Vector3.new(1.3, 0.65, 0.65) * s,
			Color = col,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new((-0.8 + (i - 1) * 0.8) * s, 3.05 * s, ((i % 2) * 0.4 - 0.2) * s)
				* CFrame.Angles(0, math.rad(i * 35), math.rad(16)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === POISSON 3D POUR L'ANIMATION DE CAPTURE ET LES VIEWPORTS ===
-- Varie les modeles existants selon teinte, taille, accessoires et mutations (Brillant, Dore, Arc-en-ciel, Abyssal).
local function applyFishVariations(
	model: Model,
	color: Color3,
	accentColor: Color3,
	scale: number,
	options: { Mutation: string?, Accessory: string?, TintExisting: boolean? }?
)
	local opts = options or {}
	local mutation = opts.Mutation or "Normal"
	local accessory = opts.Accessory or "None"
	local bboxCF, bboxSize = model:GetBoundingBox()

	-- Variation de teinte et reflets selon espece / mutation
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") and desc.Name ~= "RootAnchor" then
			local isTexturedMesh = desc:IsA("MeshPart")
				and (desc.TextureID ~= "" or desc:FindFirstChildOfClass("SurfaceAppearance") ~= nil)

			if mutation == "Golden" then
				desc.Color = Color3.fromRGB(252, 204, 52)
				desc.Reflectance = 0.28
				if not isTexturedMesh then
					desc.Material = Enum.Material.SmoothPlastic
				end
			elseif mutation == "Abyssal" then
				desc.Color = Color3.fromRGB(118, 72, 214)
				desc.Reflectance = 0.16
			elseif mutation == "Rainbow" then
				desc.Color = Color3.fromRGB(246, 118, 198):Lerp(color, 0.35)
				desc.Reflectance = 0.20
			elseif mutation == "Shiny" then
				desc.Color = desc.Color:Lerp(Color3.fromRGB(205, 242, 255), 0.30)
				desc.Reflectance = 0.24
			elseif opts.TintExisting and not isTexturedMesh then
				desc.Color = desc.Color:Lerp(color, 0.55)
			end
		end
	end

	-- Accessoires legers en SmoothPlastic (+ petits accents < 1 stud Neon autorises)
	local topPos = bboxCF.Position + Vector3.new(0, bboxSize.Y * 0.52, 0)
	local frontPos = bboxCF.Position + Vector3.new(0, bboxSize.Y * 0.10, -bboxSize.Z * 0.48)
	local accCol = if mutation == "Golden"
		then Color3.fromRGB(255, 224, 92)
		elseif mutation == "Abyssal" then Color3.fromRGB(172, 116, 255)
		else accentColor

	if accessory == "Crown" then
		makePart({
			Name = "AccCrownBase",
			Size = Vector3.new(0.75, 0.28, 0.75) * scale,
			Color = Color3.fromRGB(250, 196, 42),
			Shape = Enum.PartType.Cylinder,
			CFrame = CFrame.new(topPos + Vector3.new(0, 0.18 * scale, -0.15 * scale)) * CFrame.Angles(0, 0, math.rad(90)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		for i = 1, 3 do
			local ang = math.rad(i * 120)
			makePart({
				Name = "AccCrownGem" .. tostring(i),
				Size = Vector3.new(0.24, 0.38, 0.24) * scale,
				Color = Color3.fromRGB(246, 86, 132),
				CFrame = CFrame.new(topPos + Vector3.new(math.cos(ang) * 0.26 * scale, 0.36 * scale, -0.15 * scale + math.sin(ang) * 0.26 * scale)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	elseif accessory == "Horns" then
		for _, side in ipairs({ -1, 1 }) do
			makeWedge({
				Name = "AccHorn" .. tostring(side),
				Size = Vector3.new(0.22, 0.72, 0.36) * scale,
				Color = accCol,
				CFrame = CFrame.new(topPos + Vector3.new(side * 0.38 * scale, 0.12 * scale, -0.35 * scale))
					* CFrame.Angles(math.rad(-25), 0, math.rad(-side * 22)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	elseif accessory == "GlowOrb" then
		makePart({
			Name = "AccGlowStem",
			Size = Vector3.new(0.10, 0.65, 0.10) * scale,
			Color = Color3.fromRGB(72, 82, 108),
			CFrame = CFrame.new(topPos + Vector3.new(0, 0.25 * scale, -0.45 * scale)) * CFrame.Angles(math.rad(38), 0, 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makePart({
			Name = "AccGlowOrb",
			Size = Vector3.new(0.42, 0.42, 0.42) * scale,
			Color = accCol,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(topPos + Vector3.new(0, 0.45 * scale, -0.78 * scale)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	elseif accessory == "Spikes" then
		for i = -1, 1 do
			makeWedge({
				Name = "AccSpike" .. tostring(i),
				Size = Vector3.new(0.20, 0.42, 0.28) * scale,
				Color = accCol,
				CFrame = CFrame.new(topPos + Vector3.new(0, 0.14 * scale, i * 0.55 * scale)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	elseif accessory == "Whiskers" then
		for _, side in ipairs({ -1, 1 }) do
			makePart({
				Name = "AccWhisker" .. tostring(side),
				Size = Vector3.new(0.95, 0.09, 0.09) * scale,
				Color = accCol,
				CFrame = CFrame.new(frontPos + Vector3.new(side * 0.55 * scale, -0.05 * scale, 0.15 * scale))
					* CFrame.Angles(0, math.rad(side * 24), math.rad(-side * 12)),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	elseif accessory == "FinCrest" then
		makeWedge({
			Name = "AccCrest",
			Size = Vector3.new(0.18, 0.68, 1.15) * scale,
			Color = accCol,
			CFrame = CFrame.new(topPos + Vector3.new(0, 0.20 * scale, 0.1 * scale)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	elseif accessory == "Pearl" then
		makePart({
			Name = "AccPearl",
			Size = Vector3.new(0.56, 0.56, 0.56) * scale,
			Color = Color3.fromRGB(252, 246, 236),
			Reflectance = 0.25,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(topPos + Vector3.new(0, 0.22 * scale, -0.1 * scale)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Petit halo d'accents pour les mutations (< 0.45 stud chacun, zero grande surface Neon)
	if mutation ~= "Normal" then
		local orbColors = if mutation == "Rainbow"
			then { Color3.fromRGB(255, 108, 148), Color3.fromRGB(255, 224, 76), Color3.fromRGB(92, 226, 248) }
			elseif mutation == "Golden" then { Color3.fromRGB(255, 218, 72), Color3.fromRGB(255, 242, 168) }
			elseif mutation == "Abyssal" then { Color3.fromRGB(162, 92, 255), Color3.fromRGB(108, 186, 255) }
			else { Color3.fromRGB(184, 240, 255), Color3.new(1, 1, 1) }

		for i, oc in ipairs(orbColors) do
			local ang = math.rad(i * (360 / #orbColors))
			makePart({
				Name = "MutOrb_" .. tostring(i),
				Size = Vector3.new(0.32, 0.32, 0.32) * scale,
				Color = oc,
				Material = Enum.Material.Neon,
				Shape = Enum.PartType.Ball,
				CFrame = CFrame.new(
					bboxCF.Position
						+ Vector3.new(math.cos(ang) * (bboxSize.X * 0.62 + 0.25), bboxSize.Y * 0.28, math.sin(ang) * (bboxSize.Z * 0.42))
				),
				CanCollide = false,
				CastShadow = false,
				Parent = model,
			})
		end
	end
end

function AssetLoader.CreateFishModel(
	modelName: string,
	color: Color3,
	accentColor: Color3,
	scale: number?,
	options: { Mutation: string?, Accessory: string? }?
): Model
	local s = scale or 1
	local targetHeights: { [string]: number } = {
		FishSmall = 2.0,
		FishBlue = 2.5,
		FishPuffer = 3.0,
		FishShark = 3.0,
		FishGolden = 3.0,
	}
	local custom = AssetLoader.TryCloneAsset(modelName, (targetHeights[modelName] or 2.4) * s, true, false)
	if custom then
		applyFishVariations(custom, color, accentColor, s, {
			Mutation = if options then options.Mutation else nil,
			Accessory = if options then options.Accessory else nil,
			TintExisting = false,
		})
		return custom
	end

	local model = Instance.new("Model")
	model.Name = modelName

	local bodySize = Vector3.new(1.1, 1.4, 2.8) * s
	if modelName == "FishPuffer" then
		bodySize = Vector3.new(2.2, 2.2, 2.4) * s
	elseif modelName == "FishShark" then
		bodySize = Vector3.new(1.6, 1.7, 4.4) * s
	elseif modelName == "FishGolden" then
		bodySize = Vector3.new(1.3, 1.6, 3.3) * s
	end

	local body = makePart({
		Name = "FishBody",
		Size = bodySize,
		Color = color,
		Shape = Enum.PartType.Ball,
		Reflectance = if modelName == "FishGolden" then 0.22 else 0.05,
		CFrame = CFrame.new(0, bodySize.Y * 0.5, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = body

	-- Queue
	makeWedge({
		Name = "TailFin",
		Size = Vector3.new(0.32 * s, bodySize.Y * 0.85, 1.15 * s),
		Color = accentColor,
		CFrame = CFrame.new(0, bodySize.Y * 0.5, bodySize.Z * 0.58),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Nageoire dorsale
	makeWedge({
		Name = "DorsalFin",
		Size = Vector3.new(0.28 * s, 0.9 * s, 1.2 * s),
		Color = accentColor,
		CFrame = CFrame.new(0, bodySize.Y * 0.95, 0.1 * s),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	-- Yeux mignons
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "Eye" .. tostring(side),
			Size = Vector3.new(0.28, 0.28, 0.28) * s,
			Color = Color3.fromRGB(28, 34, 48),
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(side * bodySize.X * 0.42, bodySize.Y * 0.62, -bodySize.Z * 0.30),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	applyFishVariations(model, color, accentColor, s, {
		Mutation = if options then options.Mutation else nil,
		Accessory = if options then options.Accessory else nil,
		TintExisting = false,
	})
	return model
end

-- === LEVIATHAN DES MAREES (boss d'evenement maritime, SmoothPlastic + petits accents < 2.2 studs) ===
function AssetLoader.CreateLeviathanModel(): Model
	local model = Instance.new("Model")
	model.Name = "WorldLeviathan"

	local bodyDark = Color3.fromRGB(52, 92, 168)
	local bodyLight = Color3.fromRGB(84, 146, 218)
	local goldAccent = Color3.fromRGB(252, 204, 68)

	local head = makePart({
		Name = "LeviathanHead",
		Size = Vector3.new(6.8, 5.2, 8.2),
		Color = bodyDark,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 2.2, -9.5),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	model.PrimaryPart = head

	-- Yeux lumineux (< 1.2 studs)
	for _, side in ipairs({ -1, 1 }) do
		makePart({
			Name = "LeviathanEye_" .. tostring(side),
			Size = Vector3.new(1.1, 1.1, 1.1),
			Color = goldAccent,
			Material = Enum.Material.Neon,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(side * 2.7, 3.2, -12.0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makeWedge({
			Name = "LeviathanHorn_" .. tostring(side),
			Size = Vector3.new(1.1, 3.4, 2.0),
			Color = goldAccent,
			CFrame = CFrame.new(side * 2.4, 5.0, -8.2) * CFrame.Angles(math.rad(-25), 0, math.rad(-side * 18)),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Anneaux du corps sinueux emergent de l'eau
	local segs = {
		{ Z = -2.0, Y = 3.2, Size = Vector3.new(6.2, 5.6, 8.0), Col = bodyLight },
		{ Z = 5.5, Y = 2.0, Size = Vector3.new(5.4, 4.8, 7.6), Col = bodyDark },
		{ Z = 12.2, Y = 3.0, Size = Vector3.new(4.4, 4.2, 7.0), Col = bodyLight },
		{ Z = 18.2, Y = 1.6, Size = Vector3.new(3.2, 3.4, 6.2), Col = bodyDark },
	}
	for i, seg in ipairs(segs) do
		makePart({
			Name = "LeviathanSeg_" .. tostring(i),
			Size = seg.Size,
			Color = seg.Col,
			Shape = Enum.PartType.Ball,
			CFrame = CFrame.new(0, seg.Y, seg.Z),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		makeWedge({
			Name = "LeviathanFin_" .. tostring(i),
			Size = Vector3.new(0.8, 3.2 - i * 0.35, 3.2),
			Color = goldAccent,
			CFrame = CFrame.new(0, seg.Y + seg.Size.Y * 0.52, seg.Z),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
	end

	-- Nageoire caudale
	makeWedge({
		Name = "LeviathanTail",
		Size = Vector3.new(1.0, 5.8, 4.6),
		Color = goldAccent,
		CFrame = CFrame.new(0, 2.8, 22.8),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === PANNEAU 3D DE CLASSEMENT PRES DU PONTON DE L'ILE 1 ===
function AssetLoader.CreateLeaderboardBoard(): Model
	local model = Instance.new("Model")
	model.Name = "LeaderboardBoard"

	local woodDark = Color3.fromRGB(118, 78, 46)
	local woodWarm = Color3.fromRGB(154, 108, 66)
	local goldTrim = Color3.fromRGB(246, 190, 48)

	local base = makePart({
		Name = "BoardBase",
		Size = Vector3.new(14.0, 1.0, 3.4),
		Color = Color3.fromRGB(156, 154, 148),
		CFrame = CFrame.new(0, 0.5, 0),
		Parent = model,
	})
	model.PrimaryPart = base

	for _, x in ipairs({ -5.8, 5.8 }) do
		makePart({
			Name = "Post",
			Size = Vector3.new(1.1, 10.6, 1.1),
			Color = woodDark,
			CFrame = CFrame.new(x, 5.6, 0),
			Parent = model,
		})
	end

	local panel = makePart({
		Name = "BoardPanel",
		Size = Vector3.new(12.2, 8.2, 0.8),
		Color = woodWarm,
		CFrame = CFrame.new(0, 6.2, 0),
		Parent = model,
	})

	makePart({
		Name = "BoardRoof",
		Size = Vector3.new(13.8, 0.9, 2.6),
		Color = goldTrim,
		CFrame = CFrame.new(0, 10.8, 0),
		CastShadow = false,
		Parent = model,
	})

	-- SurfaceGui claire et lisible sur la face avant (+Z)
	local sgui = Instance.new("SurfaceGui")
	sgui.Name = "LeaderboardSurface"
	sgui.Face = Enum.NormalId.Back
	sgui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sgui.PixelsPerStud = 42
	sgui.Parent = panel

	local bg = Instance.new("Frame")
	bg.Name = "Bg"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(248, 251, 255)
	bg.BorderSizePixel = 0
	bg.Parent = sgui

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.fromScale(1, 0.22)
	header.BackgroundColor3 = Color3.fromRGB(54, 156, 236)
	header.BorderSizePixel = 0
	header.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.fromScale(0.94, 0.82)
	title.Position = UDim2.fromScale(0.03, 0.09)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.Text = "CLASSEMENT — PLUS LOURD DU JOUR"
	title.TextColor3 = Color3.new(1, 1, 1)
	title.TextStrokeColor3 = Color3.fromRGB(28, 36, 52)
	title.TextStrokeTransparency = 0.2
	title.TextScaled = true
	title.Parent = header

	local list = Instance.new("Frame")
	list.Name = "Rows"
	list.Size = UDim2.fromScale(0.94, 0.72)
	list.Position = UDim2.fromScale(0.03, 0.25)
	list.BackgroundTransparency = 1
	list.Parent = bg

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0.03, 0)
	layout.Parent = list

	for i = 1, 5 do
		local row = Instance.new("TextLabel")
		row.Name = "Row" .. tostring(i)
		row.Size = UDim2.fromScale(1, 0.175)
		row.BackgroundColor3 = if i == 1 then Color3.fromRGB(255, 240, 186) else Color3.fromRGB(232, 241, 252)
		row.BorderSizePixel = 0
		row.Font = Enum.Font.FredokaOne
		row.Text = string.format("#%d  —", i)
		row.TextColor3 = Color3.fromRGB(36, 44, 62)
		row.TextXAlignment = Enum.TextXAlignment.Left
		row.TextScaled = true
		row.Parent = list

		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.04, 0)
		pad.PaddingRight = UDim.new(0.04, 0)
		pad.Parent = row
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === ARCHE ROCHEUSE & LANTERNE BIOLUMINESCENTE DES ABYSSES ===
function AssetLoader.CreateAbyssArch(scale: number?): Model
	local s = scale or 1
	local model = Instance.new("Model")
	model.Name = "AbyssArch"

	local stoneDark = Color3.fromRGB(64, 70, 92)
	local stoneMid = Color3.fromRGB(82, 90, 118)
	local violetGlow = Color3.fromRGB(168, 122, 252)

	local leftPillar = makePart({
		Name = "ArchLeft",
		Size = Vector3.new(4.2, 13.5, 4.2) * s,
		Color = stoneDark,
		CFrame = CFrame.new(-6.2 * s, 6.2 * s, 0) * CFrame.Angles(0, 0, math.rad(-14)),
		Parent = model,
	})
	model.PrimaryPart = leftPillar

	makePart({
		Name = "ArchRight",
		Size = Vector3.new(4.2, 13.5, 4.2) * s,
		Color = stoneDark,
		CFrame = CFrame.new(6.2 * s, 6.2 * s, 0) * CFrame.Angles(0, 0, math.rad(14)),
		Parent = model,
	})

	makePart({
		Name = "ArchTop",
		Size = Vector3.new(12.4, 3.6, 4.4) * s,
		Color = stoneMid,
		CFrame = CFrame.new(0, 12.6 * s, 0),
		Parent = model,
	})

	-- Petits cristaux bioluminescents (< 1.8 studs chacun) pour lisibilite
	for _, x in ipairs({ -4.6, 0, 4.6 }) do
		local gem = makePart({
			Name = "AbyssGem",
			Size = Vector3.new(1.1, 1.6, 1.1) * s,
			Color = violetGlow,
			Material = Enum.Material.Neon,
			CFrame = CFrame.new(x * s, 11.2 * s, 1.6 * s) * CFrame.Angles(math.rad(18), math.rad(25), 0),
			CanCollide = false,
			CastShadow = false,
			Parent = model,
		})
		if x == 0 then
			local l = Instance.new("PointLight")
			l.Color = violetGlow
			l.Brightness = 1.6
			l.Range = 26
			l.Parent = gem
		end
	end

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === AUTEL DE LA NOUVELLE MAREE (RENAISSANCE) ===
function AssetLoader.CreateRebirthAltar(): Model
	local model = Instance.new("Model")
	model.Name = "RebirthAltarStation"

	local stone = Color3.fromRGB(84, 94, 124)
	local gold = Color3.fromRGB(246, 192, 54)
	local pearlCol = Color3.fromRGB(168, 224, 255)

	local base = makePart({
		Name = "AltarBase",
		Size = Vector3.new(1.8, 12.0, 12.0),
		Color = stone,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 0.9, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	model.PrimaryPart = base

	makePart({
		Name = "AltarStep",
		Size = Vector3.new(1.4, 8.2, 8.2),
		Color = gold,
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 2.2, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})

	makePart({
		Name = "AltarPedestal",
		Size = Vector3.new(3.6, 3.0, 3.0),
		Color = stone:Lerp(Color3.new(1, 1, 1), 0.14),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 4.4, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})

	-- Perle lumineuse centrale (< 2.4 studs)
	local orb = makePart({
		Name = "TidePearlOrb",
		Size = Vector3.new(2.2, 2.2, 2.2),
		Color = pearlCol,
		Material = Enum.Material.Neon,
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(0, 7.6, 0),
		CanCollide = false,
		CastShadow = false,
		Parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = pearlCol
	light.Brightness = 1.8
	light.Range = 24
	light.Parent = orb

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

-- === CANNE A PECHE EQUIPEE (longueur 5 studs, inclinee a 45 degres vers l'avant, petit moulinet) ===
function AssetLoader.CreateFishingRodTool(rodName: string, rodColor: Color3, accentColor: Color3): Tool
	local tool = Instance.new("Tool")
	tool.Name = rodName
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, 0, 0)

	local handle = makePart({
		Name = "Handle",
		Size = Vector3.new(0.24, 0.24, 0.24),
		Color = Color3.fromRGB(150, 105, 65),
		Anchored = false,
		CanCollide = false,
		CastShadow = false,
		Transparency = 1,
		Parent = tool,
	})

	-- Inclinaison de 45 degres vers l'avant (-Z = devant le personnage, +Y = haut)
	local rodAxis = handle.CFrame * CFrame.Angles(math.rad(-45), 0, 0)

	local function addRodPart(props: {
		Name: string,
		Size: Vector3,
		Color: Color3,
		Shape: Enum.PartType?,
		Offset: CFrame,
	}): Part
		local p = makePart({
			Name = props.Name,
			Size = props.Size,
			Color = props.Color,
			Shape = props.Shape,
			Anchored = false,
			CanCollide = false,
			CastShadow = false,
			CFrame = rodAxis * props.Offset,
			Parent = tool,
		})
		p.Massless = true
		local w = Instance.new("WeldConstraint")
		w.Part0 = handle
		w.Part1 = p
		w.Parent = p
		return p
	end

	-- Pommeau arriere (y = -0.34, bas a -0.40) + poignee en bois/liege (centree dans la main)
	addRodPart({
		Name = "ButtCap",
		Size = Vector3.new(0.12, 0.24, 0.24),
		Color = accentColor,
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, -0.34, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})
	addRodPart({
		Name = "Grip",
		Size = Vector3.new(0.84, 0.22, 0.22),
		Color = Color3.fromRGB(150, 105, 65),
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 0.08, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})
	addRodPart({
		Name = "ReelSeat",
		Size = Vector3.new(0.20, 0.24, 0.24),
		Color = Color3.fromRGB(68, 76, 92),
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 0.56, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})

	-- Petit moulinet proportionne sous la canne (+Z = dessous de la canne inclinee vers l'avant)
	addRodPart({
		Name = "ReelStem",
		Size = Vector3.new(0.08, 0.08, 0.16),
		Color = Color3.fromRGB(68, 76, 92),
		Offset = CFrame.new(0, 0.56, 0.14),
	})
	addRodPart({
		Name = "ReelBody",
		Size = Vector3.new(0.22, 0.34, 0.34),
		Color = accentColor,
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 0.56, 0.25),
	})
	addRodPart({
		Name = "ReelSpool",
		Size = Vector3.new(0.26, 0.22, 0.22),
		Color = Color3.fromRGB(232, 238, 246),
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 0.56, 0.25),
	})
	addRodPart({
		Name = "ReelCrank",
		Size = Vector3.new(0.06, 0.18, 0.06),
		Color = Color3.fromRGB(58, 66, 82),
		Offset = CFrame.new(0.16, 0.52, 0.25),
	})

	-- Brin inferieur + bague + scion affine (longueur totale exacte : 5.0 studs de -0.40 a +4.60)
	addRodPart({
		Name = "LowerPole",
		Size = Vector3.new(2.16, 0.15, 0.15),
		Color = rodColor,
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 1.72, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})
	addRodPart({
		Name = "Ferrule",
		Size = Vector3.new(0.14, 0.17, 0.17),
		Color = accentColor,
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 2.80, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})
	addRodPart({
		Name = "UpperPole",
		Size = Vector3.new(1.72, 0.10, 0.10),
		Color = rodColor:Lerp(Color3.new(1, 1, 1), 0.12),
		Shape = Enum.PartType.Cylinder,
		Offset = CFrame.new(0, 3.68, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})

	-- Petits anneaux de fil sous le brin
	for i, guideY in ipairs({ 1.65, 2.85, 3.85 }) do
		addRodPart({
			Name = "GuideRing" .. tostring(i),
			Size = Vector3.new(0.09, 0.09, 0.12),
			Color = Color3.fromRGB(72, 80, 96),
			Offset = CFrame.new(0, guideY, 0.10),
		})
	end

	-- Anneau de pointe et Attachment exactement au bout de la canne (y = 4.60)
	local tip = addRodPart({
		Name = "RodTip",
		Size = Vector3.new(0.16, 0.16, 0.16),
		Color = accentColor,
		Shape = Enum.PartType.Ball,
		Offset = CFrame.new(0, 4.52, 0),
	})

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "RodTipAttachment"
	tipAtt.Position = Vector3.new(0, 0.08, 0)
	tipAtt.Parent = tip

	return tool
end

return AssetLoader
