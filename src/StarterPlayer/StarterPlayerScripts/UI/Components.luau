--!strict
-- StarterPlayerScripts/UI/Components.luau
-- Composants UI style simulateur Roblox (repris de la reference CrystalRush et adaptes a TideBound) :
-- formes arrondies genereuses, couleurs vives et claires, UIStroke 3, degrade leger,
-- texte blanc FredokaOne avec contour sombre, icones vectorielles propres (zero emoji).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local AssetLoader = require(ModulesFolder:WaitForChild("AssetLoader"))

local Components = {}

type RotatingViewportEntry = {
	Viewport: ViewportFrame,
	Camera: Camera,
	Distance: number,
	HeightOffset: number,
	Phase: number,
}

local rotatingViewports: { RotatingViewportEntry } = {}
local viewportLoopStarted = false

local function ensureViewportLoop()
	if viewportLoopStarted then
		return
	end
	viewportLoopStarted = true
	RunService.RenderStepped:Connect(function()
		local t = os.clock()
		for i = #rotatingViewports, 1, -1 do
			local entry = rotatingViewports[i]
			if not entry.Viewport.Parent or not entry.Viewport:IsDescendantOf(game) then
				table.remove(rotatingViewports, i)
			elseif entry.Viewport.Visible then
				local ang = t * 1.15 + entry.Phase
				local camPos = Vector3.new(math.cos(ang) * entry.Distance, entry.HeightOffset, math.sin(ang) * entry.Distance)
				entry.Camera.CFrame = CFrame.lookAt(camPos, Vector3.zero)
			end
		end
	end)
end

Components.COLORS = {
	Outline = Color3.fromRGB(32, 38, 54),
	PanelBg = Color3.fromRGB(248, 251, 255),
	CardBg = Color3.fromRGB(232, 241, 252),
	TextDark = Color3.fromRGB(42, 50, 68),
	TextMuted = Color3.fromRGB(98, 110, 132),

	BlueTop = Color3.fromRGB(82, 192, 255),
	BlueBot = Color3.fromRGB(36, 136, 232),

	GreenTop = Color3.fromRGB(102, 224, 108),
	GreenBot = Color3.fromRGB(48, 174, 68),

	OrangeTop = Color3.fromRGB(255, 184, 64),
	OrangeBot = Color3.fromRGB(236, 126, 28),

	PinkTop = Color3.fromRGB(255, 116, 178),
	PinkBot = Color3.fromRGB(224, 62, 134),

	GoldTop = Color3.fromRGB(255, 222, 76),
	GoldBot = Color3.fromRGB(238, 168, 24),

	RedTop = Color3.fromRGB(252, 98, 98),
	RedBot = Color3.fromRGB(214, 48, 56),

	GreyTop = Color3.fromRGB(182, 190, 204),
	GreyBot = Color3.fromRGB(142, 150, 166),
}

function Components.AddCorner(parent: GuiObject, radius: UDim): UICorner
	local c = Instance.new("UICorner")
	c.CornerRadius = radius
	c.Parent = parent
	return c
end

function Components.AddStroke(parent: GuiObject, thickness: number?, color: Color3?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = color or Components.COLORS.Outline
	s.Thickness = thickness or 3
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

function Components.AddTextStroke(parent: TextLabel | TextButton, thickness: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = Components.COLORS.Outline
	s.Thickness = math.min(thickness or 1.8, 2)
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

function Components.AddGradient(parent: GuiObject, topColor: Color3, bottomColor: Color3): UIGradient
	local g = Instance.new("UIGradient")
	g.Rotation = 90
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, topColor),
		ColorSequenceKeypoint.new(1, bottomColor),
	})
	g.Parent = parent
	return g
end

function Components.MakeOutlinedLabel(
	parent: Instance,
	text: string,
	size: UDim2,
	pos: UDim2?,
	alignX: Enum.TextXAlignment?
): TextLabel
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos or UDim2.fromScale(0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Center
	lbl.Parent = parent
	Components.AddTextStroke(lbl, 1.8)
	return lbl
end

-- Apercu 3D d'un vrai modele de poisson (FishSmall, FishBlue, FishPuffer, FishShark, FishGolden) dans un ViewportFrame
function Components.CreateFishViewport(
	parent: Instance,
	fishDef: any,
	size: UDim2,
	pos: UDim2,
	anchor: Vector2,
	bgColor: Color3?,
	options: { Rotate: boolean?, Silhouette: boolean?, CornerRadius: UDim?, StrokeThickness: number?, Mutation: string?, Accessory: string? }?
): ViewportFrame
	local opts = options or {}
	local isSilhouette = opts.Silhouette == true
	local shouldRotate = opts.Rotate == true

	local vp = Instance.new("ViewportFrame")
	vp.Name = "FishViewport_" .. tostring(fishDef.Id or fishDef.ModelName or "Fish")
	vp.Size = size
	vp.Position = pos
	vp.AnchorPoint = anchor
	vp.BackgroundColor3 = bgColor or Color3.fromRGB(232, 244, 255)
	vp.BorderSizePixel = 0
	vp.Ambient = if isSilhouette then Color3.fromRGB(54, 62, 78) else Color3.fromRGB(218, 226, 238)
	vp.LightColor = if isSilhouette then Color3.fromRGB(82, 92, 112) else Color3.fromRGB(255, 252, 244)
	vp.LightDirection = Vector3.new(-1, -1.2, -1).Unit
	if isSilhouette then
		vp.ImageColor3 = Color3.fromRGB(48, 56, 74)
	end
	vp.Parent = parent

	Components.AddCorner(vp, opts.CornerRadius or UDim.new(0, 14))
	Components.AddStroke(vp, opts.StrokeThickness or 2.5)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = vp

	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = vp

	local modelName = if typeof(fishDef.ModelName) == "string" then fishDef.ModelName else "FishSmall"
	local col = if typeof(fishDef.Color) == "Color3" then fishDef.Color else Color3.fromRGB(246, 154, 62)
	local acc = if typeof(fishDef.AccentColor) == "Color3" then fishDef.AccentColor else Color3.fromRGB(255, 226, 168)

	local model = AssetLoader.CreateFishModel(modelName, col, acc, 1.0, {
		Mutation = if isSilhouette then "Normal" else (opts.Mutation or "Normal"),
		Accessory = opts.Accessory or fishDef.Accessory or "None",
	})
	model.Parent = worldModel

	local bboxCF, bboxSize = model:GetBoundingBox()
	local curPivot = model:GetPivot()
	model:PivotTo(CFrame.new(curPivot.Position - bboxCF.Position) * (curPivot - curPivot.Position))

	local maxDim = math.max(bboxSize.X, bboxSize.Y, bboxSize.Z, 1)
	local dist = maxDim * 1.62
	local heightOffset = maxDim * 0.22

	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	-- Angle 3/4 de profil pour bien reconnaitre la silhouette du poisson meme sans rotation
	local startAngle = math.rad(34)
	cam.CFrame = CFrame.lookAt(
		Vector3.new(math.cos(startAngle) * dist, heightOffset, math.sin(startAngle) * dist),
		Vector3.zero
	)
	cam.Parent = vp
	vp.CurrentCamera = cam

	if shouldRotate then
		ensureViewportLoop()
		table.insert(rotatingViewports, {
			Viewport = vp,
			Camera = cam,
			Distance = dist,
			HeightOffset = heightOffset,
			Phase = startAngle + (#rotatingViewports * 0.6) % (math.pi * 2),
		})
	end

	return vp
end

-- Icones geometriques propres construites en Frames (zero emoji)
function Components.CreateIcon(
	parent: Instance,
	kind: string,
	size: UDim2,
	pos: UDim2?,
	anchor: Vector2?,
	tintColor: Color3?
): Frame
	local holder = Instance.new("Frame")
	holder.Name = "Icon_" .. kind
	holder.Size = size
	holder.Position = pos or UDim2.fromScale(0.5, 0.5)
	holder.AnchorPoint = anchor or Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.Parent = parent

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.Parent = holder

	if kind == "Coin" then
		local outer = Instance.new("Frame")
		outer.Size = UDim2.fromScale(0.86, 0.86)
		outer.Position = UDim2.fromScale(0.5, 0.5)
		outer.AnchorPoint = Vector2.new(0.5, 0.5)
		outer.BackgroundColor3 = Color3.new(1, 1, 1)
		outer.BorderSizePixel = 0
		outer.Parent = holder
		Components.AddCorner(outer, UDim.new(1, 0))
		Components.AddGradient(outer, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		Components.AddStroke(outer, 2.4)

		local inner = Instance.new("Frame")
		inner.Size = UDim2.fromScale(0.56, 0.56)
		inner.Position = UDim2.fromScale(0.5, 0.5)
		inner.AnchorPoint = Vector2.new(0.5, 0.5)
		inner.BackgroundColor3 = Color3.fromRGB(255, 240, 148)
		inner.BorderSizePixel = 0
		inner.Parent = outer
		Components.AddCorner(inner, UDim.new(1, 0))

	elseif kind == "Fish" then
		local col = tintColor or Color3.fromRGB(255, 168, 66)
		-- Queue losange a gauche
		local tail = Instance.new("Frame")
		tail.Size = UDim2.fromScale(0.32, 0.32)
		tail.Position = UDim2.fromScale(0.22, 0.52)
		tail.AnchorPoint = Vector2.new(0.5, 0.5)
		tail.Rotation = 45
		tail.BackgroundColor3 = col:Lerp(Color3.fromRGB(255, 232, 132), 0.25)
		tail.BorderSizePixel = 0
		tail.Parent = holder
		Components.AddCorner(tail, UDim.new(0.2, 0))
		Components.AddStroke(tail, 2)

		-- Corps rond-ovale du poisson
		local body = Instance.new("Frame")
		body.Size = UDim2.fromScale(0.66, 0.48)
		body.Position = UDim2.fromScale(0.57, 0.52)
		body.AnchorPoint = Vector2.new(0.5, 0.5)
		body.BackgroundColor3 = col
		body.BorderSizePixel = 0
		body.ZIndex = 2
		body.Parent = holder
		Components.AddCorner(body, UDim.new(1, 0))
		Components.AddStroke(body, 2.2)

		-- Oeil blanc + pupille sombre
		local eye = Instance.new("Frame")
		eye.Size = UDim2.fromScale(0.22, 0.30)
		eye.Position = UDim2.fromScale(0.76, 0.42)
		eye.AnchorPoint = Vector2.new(0.5, 0.5)
		eye.BackgroundColor3 = Color3.new(1, 1, 1)
		eye.BorderSizePixel = 0
		eye.ZIndex = 3
		eye.Parent = body
		Components.AddCorner(eye, UDim.new(1, 0))
		Components.AddStroke(eye, 1.5)

		local pupil = Instance.new("Frame")
		pupil.Size = UDim2.fromScale(0.52, 0.52)
		pupil.Position = UDim2.fromScale(0.60, 0.52)
		pupil.AnchorPoint = Vector2.new(0.5, 0.5)
		pupil.BackgroundColor3 = Components.COLORS.Outline
		pupil.BorderSizePixel = 0
		pupil.ZIndex = 4
		pupil.Parent = eye
		Components.AddCorner(pupil, UDim.new(1, 0))

	elseif kind == "Rod" then
		-- Brin diagonal de canne a peche
		local pole = Instance.new("Frame")
		pole.Size = UDim2.fromScale(0.14, 0.88)
		pole.Position = UDim2.fromScale(0.46, 0.50)
		pole.AnchorPoint = Vector2.new(0.5, 0.5)
		pole.Rotation = 38
		pole.BackgroundColor3 = tintColor or Color3.fromRGB(246, 214, 152)
		pole.BorderSizePixel = 0
		pole.ZIndex = 2
		pole.Parent = holder
		Components.AddCorner(pole, UDim.new(0.4, 0))
		Components.AddStroke(pole, 2)

		-- Moulinet rouge rond
		local reel = Instance.new("Frame")
		reel.Size = UDim2.fromScale(0.28, 0.28)
		reel.Position = UDim2.fromScale(0.32, 0.68)
		reel.AnchorPoint = Vector2.new(0.5, 0.5)
		reel.BackgroundColor3 = Color3.fromRGB(242, 82, 82)
		reel.BorderSizePixel = 0
		reel.ZIndex = 3
		reel.Parent = holder
		Components.AddCorner(reel, UDim.new(1, 0))
		Components.AddStroke(reel, 2)

		-- Fil qui descend + bouchon
		local line = Instance.new("Frame")
		line.Size = UDim2.fromScale(0.06, 0.44)
		line.Position = UDim2.fromScale(0.75, 0.40)
		line.AnchorPoint = Vector2.new(0.5, 0)
		line.BackgroundColor3 = Color3.new(1, 1, 1)
		line.BorderSizePixel = 0
		line.Parent = holder

		local bobber = Instance.new("Frame")
		bobber.Size = UDim2.fromScale(0.22, 0.22)
		bobber.Position = UDim2.fromScale(0.75, 0.80)
		bobber.AnchorPoint = Vector2.new(0.5, 0.5)
		bobber.BackgroundColor3 = Color3.fromRGB(252, 92, 92)
		bobber.BorderSizePixel = 0
		bobber.ZIndex = 3
		bobber.Parent = holder
		Components.AddCorner(bobber, UDim.new(1, 0))
		Components.AddStroke(bobber, 1.8)

	elseif kind == "Islands" then
		-- Eau turquoise en bas
		local water = Instance.new("Frame")
		water.Size = UDim2.fromScale(0.88, 0.24)
		water.Position = UDim2.fromScale(0.5, 0.78)
		water.AnchorPoint = Vector2.new(0.5, 0.5)
		water.BackgroundColor3 = Color3.fromRGB(74, 206, 232)
		water.BorderSizePixel = 0
		water.Parent = holder
		Components.AddCorner(water, UDim.new(0.5, 0))
		Components.AddStroke(water, 2)

		-- Plage doree
		local sand = Instance.new("Frame")
		sand.Size = UDim2.fromScale(0.72, 0.30)
		sand.Position = UDim2.fromScale(0.5, 0.62)
		sand.AnchorPoint = Vector2.new(0.5, 0.5)
		sand.BackgroundColor3 = Color3.fromRGB(246, 214, 134)
		sand.BorderSizePixel = 0
		sand.ZIndex = 2
		sand.Parent = holder
		Components.AddCorner(sand, UDim.new(0.5, 0))
		Components.AddStroke(sand, 2)

		-- Palmier simple (tronc + touffe verte)
		local trunk = Instance.new("Frame")
		trunk.Size = UDim2.fromScale(0.14, 0.38)
		trunk.Position = UDim2.fromScale(0.52, 0.44)
		trunk.AnchorPoint = Vector2.new(0.5, 0.5)
		trunk.Rotation = 12
		trunk.BackgroundColor3 = Color3.fromRGB(162, 108, 66)
		trunk.BorderSizePixel = 0
		trunk.ZIndex = 3
		trunk.Parent = holder
		Components.AddCorner(trunk, UDim.new(0.3, 0))
		Components.AddStroke(trunk, 1.8)

		local leaves = Instance.new("Frame")
		leaves.Size = UDim2.fromScale(0.46, 0.24)
		leaves.Position = UDim2.fromScale(0.56, 0.24)
		leaves.AnchorPoint = Vector2.new(0.5, 0.5)
		leaves.BackgroundColor3 = Color3.fromRGB(96, 204, 82)
		leaves.BorderSizePixel = 0
		leaves.ZIndex = 4
		leaves.Parent = holder
		Components.AddCorner(leaves, UDim.new(1, 0))
		Components.AddStroke(leaves, 2)

	elseif kind == "Pearl" then
		local orb = Instance.new("Frame")
		orb.Size = UDim2.fromScale(0.84, 0.84)
		orb.Position = UDim2.fromScale(0.5, 0.5)
		orb.AnchorPoint = Vector2.new(0.5, 0.5)
		orb.BackgroundColor3 = Color3.new(1, 1, 1)
		orb.BorderSizePixel = 0
		orb.Parent = holder
		Components.AddCorner(orb, UDim.new(1, 0))
		Components.AddGradient(orb, Color3.fromRGB(238, 220, 255), Color3.fromRGB(148, 108, 238))
		Components.AddStroke(orb, 2.4)

		local glint = Instance.new("Frame")
		glint.Size = UDim2.fromScale(0.32, 0.32)
		glint.Position = UDim2.fromScale(0.34, 0.32)
		glint.AnchorPoint = Vector2.new(0.5, 0.5)
		glint.BackgroundColor3 = Color3.new(1, 1, 1)
		glint.BorderSizePixel = 0
		glint.Parent = orb
		Components.AddCorner(glint, UDim.new(1, 0))

	elseif kind == "Trophy" then
		local cup = Instance.new("Frame")
		cup.Size = UDim2.fromScale(0.58, 0.48)
		cup.Position = UDim2.fromScale(0.5, 0.34)
		cup.AnchorPoint = Vector2.new(0.5, 0.5)
		cup.BackgroundColor3 = Color3.new(1, 1, 1)
		cup.BorderSizePixel = 0
		cup.Parent = holder
		Components.AddCorner(cup, UDim.new(0.28, 0))
		Components.AddGradient(cup, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		Components.AddStroke(cup, 2.2)

		local stem = Instance.new("Frame")
		stem.Size = UDim2.fromScale(0.18, 0.24)
		stem.Position = UDim2.fromScale(0.5, 0.66)
		stem.AnchorPoint = Vector2.new(0.5, 0.5)
		stem.BackgroundColor3 = Components.COLORS.GoldBot
		stem.BorderSizePixel = 0
		stem.Parent = holder
		Components.AddStroke(stem, 2)

		local base = Instance.new("Frame")
		base.Size = UDim2.fromScale(0.54, 0.16)
		base.Position = UDim2.fromScale(0.5, 0.84)
		base.AnchorPoint = Vector2.new(0.5, 0.5)
		base.BackgroundColor3 = Color3.fromRGB(142, 96, 56)
		base.BorderSizePixel = 0
		base.Parent = holder
		Components.AddCorner(base, UDim.new(0.3, 0))
		Components.AddStroke(base, 2)

	elseif kind == "Book" then
		local cover = Instance.new("Frame")
		cover.Size = UDim2.fromScale(0.76, 0.80)
		cover.Position = UDim2.fromScale(0.5, 0.52)
		cover.AnchorPoint = Vector2.new(0.5, 0.5)
		cover.BackgroundColor3 = Color3.fromRGB(252, 246, 232)
		cover.BorderSizePixel = 0
		cover.Parent = holder
		Components.AddCorner(cover, UDim.new(0.18, 0))
		Components.AddStroke(cover, 2.2)

		local spine = Instance.new("Frame")
		spine.Size = UDim2.fromScale(0.20, 1)
		spine.BackgroundColor3 = Color3.fromRGB(246, 178, 52)
		spine.BorderSizePixel = 0
		spine.Parent = cover
		Components.AddCorner(spine, UDim.new(0.25, 0))
		Components.AddStroke(spine, 1.8)

		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromScale(0.38, 0.28)
		dot.Position = UDim2.fromScale(0.60, 0.48)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.BackgroundColor3 = Color3.fromRGB(64, 182, 248)
		dot.BorderSizePixel = 0
		dot.Parent = cover
		Components.AddCorner(dot, UDim.new(1, 0))
		Components.AddStroke(dot, 1.6)
	end

	return holder
end

-- Gros bouton carre arrondi de menu HUD (UIStroke 3, degrade, FredokaOne, UIAspectRatioConstraint)
function Components.CreateSquareMenuButton(
	parent: Instance,
	name: string,
	label: string,
	topColor: Color3,
	bottomColor: Color3,
	iconKind: string,
	onClick: () -> ()
): TextButton
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.fromScale(0.23, 1)
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BorderSizePixel = 0
	btn.Parent = parent

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1
	ar.DominantAxis = Enum.DominantAxis.Height
	ar.Parent = btn

	Components.AddCorner(btn, UDim.new(0.22, 0))
	Components.AddGradient(btn, topColor, bottomColor)
	Components.AddStroke(btn, 3)

	local shine = Instance.new("Frame")
	shine.Size = UDim2.fromScale(0.84, 0.24)
	shine.Position = UDim2.fromScale(0.5, 0.08)
	shine.AnchorPoint = Vector2.new(0.5, 0)
	shine.BackgroundColor3 = Color3.new(1, 1, 1)
	shine.BackgroundTransparency = 0.72
	shine.BorderSizePixel = 0
	shine.Parent = btn
	Components.AddCorner(shine, UDim.new(0.5, 0))

	Components.CreateIcon(btn, iconKind, UDim2.fromScale(0.52, 0.52), UDim2.fromScale(0.5, 0.39))

	local txt = Components.MakeOutlinedLabel(btn, label, UDim2.fromScale(0.92, 0.26), UDim2.fromScale(0.04, 0.70))
	txt.ZIndex = 3

	-- Point rouge de notification (masque par defaut)
	local dot = Instance.new("Frame")
	dot.Name = "NotifDot"
	dot.Size = UDim2.fromScale(0.26, 0.26)
	dot.Position = UDim2.fromScale(0.92, 0.08)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	dot.BackgroundColor3 = Color3.fromRGB(242, 54, 62)
	dot.BorderSizePixel = 0
	dot.Visible = false
	dot.ZIndex = 6
	dot.Parent = btn
	Components.AddCorner(dot, UDim.new(1, 0))
	Components.AddStroke(dot, 2, Color3.new(1, 1, 1))

	btn.MouseButton1Down:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.07), { Size = UDim2.fromScale(0.21, 0.92) }):Play()
	end)
	btn.MouseButton1Up:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.10, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.23, 1) }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.10), { Size = UDim2.fromScale(0.23, 1) }):Play()
	end)
	btn.MouseButton1Click:Connect(onClick)

	return btn
end

-- Affiche ou masque le point rouge de notification sur un bouton carre de menu
function Components.SetMenuButtonDot(btn: TextButton?, visible: boolean)
	if not btn then
		return
	end
	local dot = btn:FindFirstChild("NotifDot")
	if dot and dot:IsA("GuiObject") then
		dot.Visible = visible
	end
end

-- Barre d'onglets propre en haut d'une fenetre modale regroupee
function Components.CreateTabBar(
	parent: Instance,
	tabs: { { Id: string, Label: string, HasDot: boolean? } },
	activeId: string,
	onSelect: (tabId: string) -> ()
): Frame
	local bar = Instance.new("Frame")
	bar.Name = "SubTabBar"
	bar.Size = UDim2.new(1, -8, 0, 42)
	bar.BackgroundTransparency = 1
	bar.Parent = parent

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = bar

	local count = math.max(1, #tabs)
	local frac = (1 / count) - 0.02

	for _, tab in ipairs(tabs) do
		local isActive = tab.Id == activeId
		local btn = Components.CreateActionButton(
			bar,
			tab.Label,
			if isActive then "Equip" else "Disabled",
			UDim2.new(frac, 0, 0, 36),
			UDim2.fromScale(0, 0),
			Vector2.new(0, 0),
			function()
				onSelect(tab.Id)
			end
		)
		if tab.HasDot then
			local dot = Instance.new("Frame")
			dot.Size = UDim2.new(0, 12, 0, 12)
			dot.Position = UDim2.new(1, -4, 0, 4)
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.BackgroundColor3 = Color3.fromRGB(242, 54, 62)
			dot.BorderSizePixel = 0
			dot.ZIndex = 5
			dot.Parent = btn
			Components.AddCorner(dot, UDim.new(1, 0))
			Components.AddStroke(dot, 1.8, Color3.new(1, 1, 1))
		end
	end

	return bar
end

-- Met a jour le texte blanc pur d'un bouton d'action cree par CreateActionButton
function Components.SetActionButtonText(btn: TextButton, newText: string)
	local lbl = btn:FindFirstChild("ButtonLabel")
	if lbl and lbl:IsA("TextLabel") then
		lbl.Text = newText
	else
		btn.Text = newText
	end
end

-- Bouton d'action dans les panneaux : Vert = achetable/action, Gris = trop cher, Bleu = equiper/aller, Or = equipe, Rouge = fermer
-- Texte blanc pur dans un TextLabel enfant (non teinte par le UIGradient du fond) avec contour fin (<= 2) en Contextual.
function Components.CreateActionButton(
	parent: Instance,
	text: string,
	style: "Buy" | "Disabled" | "Equipped" | "Equip" | "Danger",
	size: UDim2,
	pos: UDim2,
	anchor: Vector2,
	onClick: (() -> ())?
): TextButton
	local topCol = Components.COLORS.GreenTop
	local botCol = Components.COLORS.GreenBot
	if style == "Disabled" then
		topCol = Components.COLORS.GreyTop
		botCol = Components.COLORS.GreyBot
	elseif style == "Equip" then
		topCol = Components.COLORS.BlueTop
		botCol = Components.COLORS.BlueBot
	elseif style == "Equipped" then
		topCol = Components.COLORS.GoldTop
		botCol = Components.COLORS.GoldBot
	elseif style == "Danger" then
		topCol = Components.COLORS.RedTop
		botCol = Components.COLORS.RedBot
	end

	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.AnchorPoint = anchor
	btn.BackgroundColor3 = Color3.new(1, 1, 1)
	btn.AutoButtonColor = false
	btn.Text = ""
	btn.BorderSizePixel = 0
	btn.Parent = parent

	Components.AddCorner(btn, UDim.new(0.24, 0))
	Components.AddGradient(btn, topCol, botCol)
	Components.AddStroke(btn, 2.6)

	local lbl = Instance.new("TextLabel")
	lbl.Name = "ButtonLabel"
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.FredokaOne
	lbl.Text = text
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.ZIndex = 2
	lbl.Parent = btn
	Components.AddTextStroke(lbl, 1.8)

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.08, 0)
	pad.PaddingRight = UDim.new(0.08, 0)
	pad.PaddingTop = UDim.new(0.12, 0)
	pad.PaddingBottom = UDim.new(0.12, 0)
	pad.Parent = lbl

	if onClick then
		btn.MouseButton1Click:Connect(onClick)
	end

	return btn
end

-- Carte d'element claire dans un panneau defilant
function Components.CreateItemCard(parent: Instance, heightPx: number, accentColor: Color3?): Frame
	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, -8, 0, heightPx)
	card.BackgroundColor3 = Components.COLORS.CardBg
	card.BorderSizePixel = 0
	card.Parent = parent
	Components.AddCorner(card, UDim.new(0, 14))
	Components.AddStroke(card, 2.5, Components.COLORS.Outline)

	if accentColor then
		local bar = Instance.new("Frame")
		bar.Size = UDim2.new(0, 8, 0.72, 0)
		bar.Position = UDim2.new(0, 6, 0.5, 0)
		bar.AnchorPoint = Vector2.new(0, 0.5)
		bar.BackgroundColor3 = accentColor
		bar.BorderSizePixel = 0
		bar.Parent = card
		Components.AddCorner(bar, UDim.new(1, 0))
	end

	return card
end

-- Coque de panneau modal centre avec gros X rouge et animation Back (0.25s)
export type ModalShell = {
	Backdrop: Frame,
	Window: Frame,
	Header: Frame,
	TitleLabel: TextLabel,
	Content: ScrollingFrame,
	Open: (title: string, headerTop: Color3, headerBot: Color3) -> (),
	Close: () -> (),
	ClearContent: () -> (),
}

function Components.CreateModalShell(screenGui: ScreenGui, onClose: () -> ()): ModalShell
	local backdrop = Instance.new("Frame")
	backdrop.Name = "ModalBackdrop"
	backdrop.Size = UDim2.fromScale(1, 1)
	backdrop.Position = UDim2.fromScale(0, 0)
	backdrop.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	backdrop.BackgroundTransparency = 0.45
	backdrop.Active = true
	backdrop.Visible = false
	backdrop.ZIndex = 10
	backdrop.Parent = screenGui

	local window = Instance.new("Frame")
	window.Name = "ModalWindow"
	window.Size = UDim2.fromScale(0.62, 0.74)
	window.Position = UDim2.fromScale(0.5, 0.5)
	window.AnchorPoint = Vector2.new(0.5, 0.5)
	window.BackgroundColor3 = Components.COLORS.PanelBg
	window.BorderSizePixel = 0
	window.ZIndex = 11
	window.Parent = backdrop
	Components.AddCorner(window, UDim.new(0, 22))
	Components.AddStroke(window, 3.5)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 1.38
	ar.AspectType = Enum.AspectType.FitWithinMaxSize
	ar.Parent = window

	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(340, 250)
	sc.MaxSize = Vector2.new(720, 520)
	sc.Parent = window

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = window

	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.16, 0)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.BorderSizePixel = 0
	header.ZIndex = 12
	header.Parent = window
	Components.AddCorner(header, UDim.new(0, 20))
	local headerGrad = Components.AddGradient(header, Components.COLORS.BlueTop, Components.COLORS.BlueBot)
	Components.AddStroke(header, 3)

	local titleLabel = Components.MakeOutlinedLabel(
		header,
		"MENU",
		UDim2.fromScale(0.76, 0.70),
		UDim2.fromScale(0.05, 0.15),
		Enum.TextXAlignment.Left
	)
	titleLabel.ZIndex = 13

	local closeBtn = Components.CreateActionButton(
		header,
		"X",
		"Danger",
		UDim2.fromScale(0.11, 0.76),
		UDim2.fromScale(0.97, 0.5),
		Vector2.new(1, 0.5),
		onClose
	)
	closeBtn.Name = "CloseBtn"
	closeBtn.ZIndex = 14
	local closeAR = Instance.new("UIAspectRatioConstraint")
	closeAR.AspectRatio = 1
	closeAR.Parent = closeBtn

	local content = Instance.new("ScrollingFrame")
	content.Name = "ModalContent"
	content.Size = UDim2.new(1, -24, 0.80, -14)
	content.Position = UDim2.new(0, 12, 0.18, 6)
	content.BackgroundTransparency = 1
	content.BorderSizePixel = 0
	content.ScrollBarThickness = 6
	content.ScrollBarImageColor3 = Color3.fromRGB(120, 134, 158)
	content.AutomaticCanvasSize = Enum.AutomaticSize.Y
	content.CanvasSize = UDim2.new(0, 0, 0, 0)
	content.ZIndex = 12
	content.Parent = window

	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 8)
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.Parent = content

	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 12)
	pad.Parent = content

	local shell: ModalShell = {
		Backdrop = backdrop,
		Window = window,
		Header = header,
		TitleLabel = titleLabel,
		Content = content,
		Open = function(title: string, headerTop: Color3, headerBot: Color3)
			titleLabel.Text = title
			headerGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, headerTop),
				ColorSequenceKeypoint.new(1, headerBot),
			})
			backdrop.Visible = true
			uiScale.Scale = 0.78
			TweenService:Create(
				uiScale,
				TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()
		end,
		Close = function()
			backdrop.Visible = false
			for _, child in ipairs(content:GetChildren()) do
				if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
					child:Destroy()
				end
			end
		end,
		ClearContent = function()
			for _, child in ipairs(content:GetChildren()) do
				if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
					child:Destroy()
				end
			end
		end,
	}

	return shell
end

return Components
