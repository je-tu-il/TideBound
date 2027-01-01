--!strict
-- ReplicatedStorage/Modules/AssetLoader.luau
-- Charge les modèles 3D importés depuis ReplicatedStorage/CustomModels/<Nom>
-- avec fallbacks procéduraux maritimes stylisés (Canne, Barque, Ancre, Léviathan).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetLoader = {}

local function makePart(props: {
	Name: string,
	Size: Vector3,
	Color: Color3,
	Material: Enum.Material?,
	Shape: Enum.PartType?,
	CFrame: CFrame?,
	Anchored: boolean?,
	CanCollide: boolean?,
	Transparency: number?,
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
	p.Transparency = props.Transparency or 0
	if props.CFrame then
		p.CFrame = props.CFrame
	end
	if props.Parent then
		p.Parent = props.Parent
	end
	return p
end

function AssetLoader.TryLoadCustomModel(modelName: string?, targetHeight: number, anchored: boolean?, canCollide: boolean?): Model?
	if not modelName or modelName == "" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild("CustomModels")
	if not folder or not folder:IsA("Folder") then
		return nil
	end
	local template = folder:FindFirstChild(modelName)
	if not template then
		return nil
	end

	local model = Instance.new("Model")
	model.Name = modelName
	local clone = template:Clone()
	local anc = if anchored ~= nil then anchored else true
	local col = if canCollide ~= nil then canCollide else true

	if clone:IsA("BasePart") then
		clone.Anchored = anc
		clone.CanCollide = col
		clone.Parent = model
	elseif clone:IsA("Model") then
		for _, ch in ipairs(clone:GetChildren()) do
			ch.Parent = model
		end
		clone:Destroy()
	else
		clone.Parent = model
	end

	local hasParts = false
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = anc
			d.CanCollide = col
			hasParts = true
		end
	end
	if not hasParts then
		model:Destroy()
		return nil
	end

	local _, bbox = model:GetBoundingBox()
	local maxDim = math.max(bbox.X, bbox.Y, bbox.Z)
	if maxDim > 0.01 and targetHeight > 0 then
		model:ScaleTo(targetHeight / maxDim)
	end
	local newCF, newSize = model:GetBoundingBox()
	local anchor = makePart({
		Name = "RootAnchor",
		Size = Vector3.new(math.max(2, newSize.X), math.max(2, newSize.Y), math.max(2, newSize.Z)),
		Color = Color3.new(1, 1, 1),
		CFrame = newCF,
		Anchored = anc,
		CanCollide = false,
		Transparency = 1,
		Parent = model,
	})
	model.PrimaryPart = anchor
	model.WorldPivot = CFrame.new(newCF.Position.X, newCF.Position.Y - newSize.Y * 0.5, newCF.Position.Z)
	return model
end

function AssetLoader.CreateBoatModel(accentColor: Color3): Model
	local custom = AssetLoader.TryLoadCustomModel("WoodenBoat", 10.5, true, true)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "WoodenBoat"

	local hull = makePart({
		Name = "Hull",
		Size = Vector3.new(5.5, 1.8, 11.0),
		Color = Color3.fromRGB(134, 86, 52),
		Material = Enum.Material.WoodPlanks,
		CFrame = CFrame.new(0, 0.9, 0),
		Parent = model,
	})
	model.PrimaryPart = hull

	makePart({
		Name = "Bench",
		Size = Vector3.new(4.8, 0.5, 1.4),
		Color = Color3.fromRGB(168, 114, 72),
		Material = Enum.Material.Wood,
		CFrame = CFrame.new(0, 1.9, 0),
		Parent = model,
	})

	local lantern = makePart({
		Name = "BowLantern",
		Size = Vector3.new(1.1, 1.5, 1.1),
		Color = accentColor,
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, 2.7, -4.6),
		CanCollide = false,
		Parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = accentColor
	light.Brightness = 1.8
	light.Range = 16
	light.Parent = lantern

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function AssetLoader.CreateAnchorModel(): Model
	local custom = AssetLoader.TryLoadCustomModel("TreasureAnchor", 6.5, true, false)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "TreasureAnchor"

	local shaft = makePart({
		Name = "Shaft",
		Size = Vector3.new(1.0, 5.5, 1.0),
		Color = Color3.fromRGB(250, 204, 21),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, 2.8, 0),
		Parent = model,
	})
	model.PrimaryPart = shaft

	makePart({
		Name = "Crossbar",
		Size = Vector3.new(3.6, 0.8, 0.8),
		Color = Color3.fromRGB(250, 204, 21),
		Material = Enum.Material.Metal,
		CFrame = CFrame.new(0, 4.6, 0),
		Parent = model,
	})
	makePart({
		Name = "Fluke",
		Size = Vector3.new(4.4, 1.0, 1.0),
		Color = Color3.fromRGB(34, 211, 238),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, 0.8, 0),
		Parent = model,
	})

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function AssetLoader.CreateLeviathanStatue(): Model
	local custom = AssetLoader.TryLoadCustomModel("AbyssalLeviathan", 13.0, true, false)
	if custom then
		return custom
	end

	local model = Instance.new("Model")
	model.Name = "AbyssalLeviathanStatue"

	local plinth = makePart({
		Name = "Plinth",
		Size = Vector3.new(2.5, 10, 10),
		Color = Color3.fromRGB(30, 27, 75),
		Shape = Enum.PartType.Cylinder,
		CFrame = CFrame.new(0, 1.25, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Parent = model,
	})
	model.PrimaryPart = plinth

	local body = makePart({
		Name = "SerpentArch",
		Size = Vector3.new(2.8, 9.5, 3.2),
		Color = Color3.fromRGB(34, 211, 238),
		Material = Enum.Material.Neon,
		CFrame = CFrame.new(0, 6.8, 0) * CFrame.Angles(math.rad(18), 0, math.rad(12)),
		CanCollide = false,
		Parent = model,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(34, 211, 238)
	light.Brightness = 2.6
	light.Range = 26
	light.Parent = body

	model.WorldPivot = CFrame.new(0, 0, 0)
	return model
end

function AssetLoader.CreateFishingRodTool(rodName: string, rodColor: Color3, accentColor: Color3): Tool
	local tool = Instance.new("Tool")
	tool.Name = rodName
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool.GripPos = Vector3.new(0, -1.0, 0)

	local handle = makePart({
		Name = "Handle",
		Size = Vector3.new(0.28, 2.2, 0.28),
		Color = rodColor,
		Material = Enum.Material.Wood,
		Anchored = false,
		CanCollide = false,
		Parent = tool,
	})

	local custom = AssetLoader.TryLoadCustomModel("FishingRod", 5.2, false, false)
	if custom and custom.PrimaryPart then
		handle.Transparency = 1
		local parts: { BasePart } = {}
		for _, d in ipairs(custom:GetDescendants()) do
			if d:IsA("BasePart") and d.Name ~= "RootAnchor" then
				table.insert(parts, d)
			end
		end
		for _, p in ipairs(parts) do
			p.Anchored = false
			p.CanCollide = false
			p.Massless = true
			p.CFrame = handle.CFrame * (custom.PrimaryPart.CFrame:ToObjectSpace(p.CFrame))
			p.Parent = tool
			local w = Instance.new("WeldConstraint")
			w.Part0 = handle
			w.Part1 = p
			w.Parent = p
		end
		custom:Destroy()
	else
		local pole = makePart({
			Name = "RodPole",
			Size = Vector3.new(0.16, 4.6, 0.16),
			Color = rodColor,
			Material = Enum.Material.SmoothPlastic,
			Anchored = false,
			CanCollide = false,
			CFrame = handle.CFrame * CFrame.new(0, 3.1, -0.45) * CFrame.Angles(math.rad(-14), 0, 0),
			Parent = tool,
		})
		pole.Massless = true
		local w1 = Instance.new("WeldConstraint")
		w1.Part0 = handle
		w1.Part1 = pole
		w1.Parent = pole

		local tip = makePart({
			Name = "RodTipGlow",
			Size = Vector3.new(0.32, 0.45, 0.32),
			Color = accentColor,
			Material = Enum.Material.Neon,
			Anchored = false,
			CanCollide = false,
			CFrame = pole.CFrame * CFrame.new(0, 2.3, 0),
			Parent = tool,
		})
		tip.Massless = true
		local w2 = Instance.new("WeldConstraint")
		w2.Part0 = pole
		w2.Part1 = tip
		w2.Parent = tip
	end

	return tool
end

return AssetLoader
