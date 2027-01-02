--!strict
-- StarterPlayerScripts/UI/FishingMinigame.luau
-- Mini-jeu de peche a barre VERTICALE claire et large, curseur poisson et zone verte.
-- Les 3 premieres prises sont tres faciles (zone verte large, poisson calme, remplissage rapide).

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Components = require(script.Parent:WaitForChild("Components"))

local FishingMinigame = {}

export type StartParams = {
	Difficulty: number,
	ControlSize: number,
	ReelSpeed: number,
	IsTutorial: boolean,
	FishColor: Color3?,
}

export type MinigameController = {
	Start: (params: StartParams, onFinished: (success: boolean) -> ()) -> (),
	Stop: () -> (),
	SetHolding: (holding: boolean) -> (),
	IsActive: () -> boolean,
}

function FishingMinigame.Create(
	screenGui: ScreenGui,
	onReelTick: () -> ()
): MinigameController
	local active = false
	local holding = false
	local finishCallback: ((boolean) -> ())? = nil

	-- Coordonnees normalisees : 0 = BAS de la barre, 1 = HAUT de la barre
	local fishPos = 0.45
	local fishTarget = 0.50
	local fishTimer = 0.5
	local zonePos = 0.45
	local zoneVel = 0
	local zoneHeight = 0.34
	local difficulty = 0.25
	local reelSpeed = 1.0
	local isTutorial = false
	local progress = 0.35
	local reelSoundTimer = 0

	-- === CONTENEUR PRINCIPAL VERTICAL (droite centre, adaptatif 1563x858 et 844x390) ===
	local panel = Instance.new("Frame")
	panel.Name = "VerticalFishingMinigame"
	panel.Size = UDim2.fromScale(0.14, 0.50)
	panel.Position = UDim2.fromScale(0.87, 0.56)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = Components.COLORS.PanelBg
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 16
	panel.Parent = screenGui
	Components.AddCorner(panel, UDim.new(0, 20))
	Components.AddStroke(panel, 3.5)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 0.44
	ar.AspectType = Enum.AspectType.FitWithinMaxSize
	ar.Parent = panel

	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(98, 200)
	sc.MaxSize = Vector2.new(158, 345)
	sc.Parent = panel

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 1
	uiScale.Parent = panel

	-- Bandeau haut clair
	local header = Instance.new("Frame")
	header.Size = UDim2.fromScale(1, 0.12)
	header.BackgroundColor3 = Color3.new(1, 1, 1)
	header.BorderSizePixel = 0
	header.ZIndex = 17
	header.Parent = panel
	Components.AddCorner(header, UDim.new(0, 18))
	Components.AddGradient(header, Components.COLORS.BlueTop, Components.COLORS.BlueBot)
	Components.AddStroke(header, 2.6)

	local hintLbl = Components.MakeOutlinedLabel(
		header,
		"MAINTIENS !",
		UDim2.fromScale(0.92, 0.78),
		UDim2.fromScale(0.04, 0.11)
	)
	hintLbl.ZIndex = 18

	-- Piste d'eau verticale large (gauche, 62% de largeur)
	local waterTrack = Instance.new("Frame")
	waterTrack.Name = "WaterTrack"
	waterTrack.Size = UDim2.fromScale(0.58, 0.80)
	waterTrack.Position = UDim2.fromScale(0.10, 0.16)
	waterTrack.BackgroundColor3 = Color3.fromRGB(186, 232, 250)
	waterTrack.BorderSizePixel = 0
	waterTrack.ClipsDescendants = true
	waterTrack.ZIndex = 17
	waterTrack.Parent = panel
	Components.AddCorner(waterTrack, UDim.new(0, 14))
	Components.AddStroke(waterTrack, 2.8)

	-- Zone verte controlee par le joueur
	local greenZone = Instance.new("Frame")
	greenZone.Name = "GreenZone"
	greenZone.Size = UDim2.fromScale(0.92, 0.34)
	greenZone.Position = UDim2.fromScale(0.5, 0.55)
	greenZone.AnchorPoint = Vector2.new(0.5, 0.5)
	greenZone.BackgroundColor3 = Color3.new(1, 1, 1)
	greenZone.BorderSizePixel = 0
	greenZone.ZIndex = 18
	greenZone.Parent = waterTrack
	Components.AddCorner(greenZone, UDim.new(0, 10))
	local zoneGrad = Components.AddGradient(greenZone, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
	Components.AddStroke(greenZone, 2.4)

	-- Curseur poisson clair et lisible au premier plan
	local fishCursor = Instance.new("Frame")
	fishCursor.Name = "FishCursor"
	fishCursor.Size = UDim2.fromScale(0.84, 0.14)
	fishCursor.Position = UDim2.fromScale(0.5, 0.55)
	fishCursor.AnchorPoint = Vector2.new(0.5, 0.5)
	fishCursor.BackgroundColor3 = Components.COLORS.PanelBg
	fishCursor.BorderSizePixel = 0
	fishCursor.ZIndex = 20
	fishCursor.Parent = waterTrack
	Components.AddCorner(fishCursor, UDim.new(0.5, 0))
	Components.AddStroke(fishCursor, 2.4)

	local fishCursorAR = Instance.new("UIAspectRatioConstraint")
	fishCursorAR.AspectRatio = 1.25
	fishCursorAR.Parent = fishCursor

	local fishIconHolder: Frame? = Components.CreateIcon(
		fishCursor,
		"Fish",
		UDim2.fromScale(0.88, 0.88),
		UDim2.fromScale(0.5, 0.5),
		Vector2.new(0.5, 0.5),
		Color3.fromRGB(252, 166, 48)
	)
	if fishIconHolder then
		fishIconHolder.ZIndex = 21
	end

	-- Jauge verticale de progression de capture (droite)
	local progBg = Instance.new("Frame")
	progBg.Name = "CaptureProgressBg"
	progBg.Size = UDim2.fromScale(0.18, 0.80)
	progBg.Position = UDim2.fromScale(0.75, 0.16)
	progBg.BackgroundColor3 = Color3.fromRGB(214, 224, 238)
	progBg.BorderSizePixel = 0
	progBg.ClipsDescendants = true
	progBg.ZIndex = 17
	progBg.Parent = panel
	Components.AddCorner(progBg, UDim.new(0.5, 0))
	Components.AddStroke(progBg, 2.6)

	local progFill = Instance.new("Frame")
	progFill.Name = "CaptureProgressFill"
	progFill.Size = UDim2.fromScale(1, 0.35)
	progFill.Position = UDim2.fromScale(0.5, 1)
	progFill.AnchorPoint = Vector2.new(0.5, 1)
	progFill.BackgroundColor3 = Color3.new(1, 1, 1)
	progFill.BorderSizePixel = 0
	progFill.ZIndex = 18
	progFill.Parent = progBg
	Components.AddCorner(progFill, UDim.new(0.5, 0))
	Components.AddGradient(progFill, Components.COLORS.GoldTop, Components.COLORS.OrangeBot)

	-- Mise a jour 60 FPS du mini-jeu
	RunService.RenderStepped:Connect(function(dt: number)
		if not active then
			return
		end
		local step = math.min(dt, 0.05)

		-- 1. Deplacement vertical du poisson (calme sur les 3 premieres prises)
		fishTimer -= step
		if fishTimer <= 0 then
			if isTutorial then
				fishTimer = 0.95 + math.random() * 0.45
				fishTarget = math.clamp(fishPos + (math.random() * 2 - 1) * 0.24, 0.22, 0.78)
			else
				fishTimer = math.max(0.32, 1.05 - difficulty * 0.62)
				local maxJump = 0.24 + difficulty * 0.52
				fishTarget = math.clamp(fishPos + (math.random() * 2 - 1) * maxJump, 0.08, 0.92)
			end
		end

		local fishSpeed = if isTutorial then 0.24 else (0.34 + difficulty * 0.78)
		local diff = fishTarget - fishPos
		fishPos += math.clamp(diff, -fishSpeed * step, fishSpeed * step)

		-- 2. Physique souple de la zone verte (maintenir = monte, relacher = descend)
		local accel = if holding then 2.45 else -2.10
		zoneVel = math.clamp(zoneVel + accel * step, -0.95, 1.05)
		-- Amortissement doux pour eviter les rebonds nerveux
		zoneVel = zoneVel * (1 - math.min(1, step * 2.6))
		zonePos += zoneVel * step

		local halfH = zoneHeight * 0.5
		if zonePos < halfH then
			zonePos = halfH
			zoneVel = math.max(0, -zoneVel * 0.2)
		elseif zonePos > 1 - halfH then
			zonePos = 1 - halfH
			zoneVel = math.min(0, -zoneVel * 0.2)
		end

		-- 3. Verification de chevauchement poisson / zone verte
		local inside = math.abs(fishPos - zonePos) <= (halfH + 0.04)
		if inside then
			local gainRate = if isTutorial then 0.42 else (0.29 * reelSpeed)
			progress += gainRate * step
			zoneGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Components.COLORS.GreenTop),
				ColorSequenceKeypoint.new(1, Components.COLORS.GreenBot),
			})
			reelSoundTimer -= step
			if reelSoundTimer <= 0 then
				reelSoundTimer = 0.28
				onReelTick()
			end
		else
			local drainRate = if isTutorial then 0.055 else (0.14 + difficulty * 0.12)
			progress -= drainRate * step
			zoneGrad.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Components.COLORS.OrangeTop),
				ColorSequenceKeypoint.new(1, Components.COLORS.OrangeBot),
			})
		end

		-- 4. Rendu visuel (Y UI = 1 - coordVerticale car 0 est en haut en UI)
		greenZone.Position = UDim2.fromScale(0.5, 1 - zonePos)
		fishCursor.Position = UDim2.fromScale(0.5, 1 - fishPos)
		progFill.Size = UDim2.fromScale(1, math.clamp(progress, 0, 1))

		if progress >= 1.0 then
			local cb = finishCallback
			active = false
			holding = false
			finishCallback = nil
			panel.Visible = false
			if cb then
				cb(true)
			end
		elseif progress <= 0 then
			local cb = finishCallback
			active = false
			holding = false
			finishCallback = nil
			panel.Visible = false
			if cb then
				cb(false)
			end
		end
	end)

	return {
		Start = function(params: StartParams, onFinished: (success: boolean) -> ())
			difficulty = params.Difficulty
			zoneHeight = math.clamp(params.ControlSize, 0.24, 0.54)
			reelSpeed = params.ReelSpeed
			isTutorial = params.IsTutorial
			finishCallback = onFinished

			fishPos = 0.45
			fishTarget = 0.50
			fishTimer = 0.55
			zonePos = 0.45
			zoneVel = 0
			progress = if isTutorial then 0.38 else 0.30
			holding = false
			reelSoundTimer = 0.1

			if fishIconHolder then
				fishIconHolder:Destroy()
			end
			fishIconHolder = Components.CreateIcon(
				fishCursor,
				"Fish",
				UDim2.fromScale(0.88, 0.88),
				UDim2.fromScale(0.5, 0.5),
				Vector2.new(0.5, 0.5),
				params.FishColor or Color3.fromRGB(252, 166, 48)
			)
			if fishIconHolder then
				fishIconHolder.ZIndex = 21
			end

			greenZone.Size = UDim2.fromScale(0.92, zoneHeight)
			greenZone.Position = UDim2.fromScale(0.5, 1 - zonePos)
			fishCursor.Position = UDim2.fromScale(0.5, 1 - fishPos)
			progFill.Size = UDim2.fromScale(1, progress)
			hintLbl.Text = if isTutorial then "FACILE !" else "MAINTIENS !"

			panel.Visible = true
			uiScale.Scale = 0.78
			TweenService:Create(
				uiScale,
				TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Scale = 1 }
			):Play()

			active = true
		end,
		Stop = function()
			active = false
			holding = false
			finishCallback = nil
			panel.Visible = false
		end,
		SetHolding = function(isDown: boolean)
			holding = isDown
		end,
		IsActive = function(): boolean
			return active
		end,
	}
end

return FishingMinigame
