--!strict
-- StarterPlayerScripts/UI/HUD.luau
-- HUD permanent epure conforme a REGLES_QUALITE.md et REJOUABILITE.md :
-- - Monnaies a gauche au milieu (Pieces + Perles + Sac)
-- - 4 gros boutons carres arrondis MAX (Sac, Materiel, Monde, Journal) avec point rouge de notif
-- - 1 objectif en cours en haut a droite (sous la barre Roblox, loin du chat) + pastille Meteo/Evenement/Tournoi
-- - Bouton LANCER + jauge de force + badge appat equipe a droite au milieu
-- - Adaptatif en 1563x858 et 844x390 via Scale + UIAspectRatioConstraint + UISizeConstraint.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FishCatalog = require(ConfigFolder:WaitForChild("FishCatalog"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local ProgressionLogic = require(ModulesFolder:WaitForChild("ProgressionLogic"))
local Components = require(script.Parent:WaitForChild("Components"))

local HUD = {}

export type HUDRefs = {
	UpdateState: (state: any) -> (),
	UpdateWorld: (world: any?, tournament: any?) -> (),
	ShowToast: (message: string, topColor: Color3?, botColor: Color3?) -> (),
	ShowAnnouncement: (title: string, body: string, kind: string?) -> (),
	SetCastButtonVisible: (visible: boolean) -> (),
	SetCastButtonText: (label: string, charging: boolean?) -> (),
	SetCastPower: (visible: boolean, ratio: number) -> (),
}

local function getActiveQuest(state: any): (GameConfig.QuestDef?, number)
	if not state then
		return nil, 0
	end
	for _, q in ipairs(GameConfig.QUESTS) do
		if not state.ClaimedQuests[q.Id] then
			local progress = 0
			if q.StatKey == "TotalCaught" then
				progress = state.TotalCaught or 0
			elseif q.StatKey == "TotalSold" then
				progress = state.TotalSold or 0
			elseif q.StatKey == "RodsOwnedCount" then
				progress = state.RodsOwnedCount or 1
			elseif q.StatKey == "BiomesUnlockedCount" then
				progress = state.BiomesUnlockedCount or 1
			elseif q.StatKey == "BestiaryCount" then
				progress = state.BestiaryCount or 0
			elseif q.StatKey == "Rebirths" then
				progress = state.Rebirths or 0
			end
			return q, progress
		end
	end
	return nil, 0
end

local function makeCurrencyPill(
	parent: Instance,
	name: string,
	iconKind: string,
	topCol: Color3,
	botCol: Color3
): TextLabel
	local pill = Instance.new("Frame")
	pill.Name = name
	pill.Size = UDim2.fromScale(1, 0.30)
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.BorderSizePixel = 0
	pill.Parent = parent
	Components.AddCorner(pill, UDim.new(0.32, 0))
	Components.AddGradient(pill, topCol, botCol)
	Components.AddStroke(pill, 3)

	Components.CreateIcon(pill, iconKind, UDim2.fromScale(0.76, 0.76), UDim2.fromScale(0.16, 0.5))

	local val = Components.MakeOutlinedLabel(
		pill,
		"0",
		UDim2.fromScale(0.64, 0.76),
		UDim2.fromScale(0.31, 0.12),
		Enum.TextXAlignment.Left
	)
	return val
end

function HUD.Create(
	screenGui: ScreenGui,
	onOpenMenu: (menuId: string, subTab: string?) -> (),
	onClaimQuest: (questId: string) -> (),
	onCastDown: () -> (),
	onCastUp: () -> ()
): HUDRefs
	local currentQuestId: string? = nil
	local lastState: any = nil
	local lastTournament: any = nil

	-- === 1. MONNAIES A GAUCHE, MILIEU (Pieces + Perles + Sac) ===
	local currencyBox = Instance.new("Frame")
	currencyBox.Name = "CurrencyPanel"
	currencyBox.Size = UDim2.fromScale(0.15, 0.21)
	currencyBox.Position = UDim2.fromScale(0.015, 0.48)
	currencyBox.AnchorPoint = Vector2.new(0, 0.5)
	currencyBox.BackgroundTransparency = 1
	currencyBox.Parent = screenGui

	local curSize = Instance.new("UISizeConstraint")
	curSize.MinSize = Vector2.new(122, 92)
	curSize.MaxSize = Vector2.new(196, 146)
	curSize.Parent = currencyBox

	local curLayout = Instance.new("UIListLayout")
	curLayout.Padding = UDim.new(0.05, 0)
	curLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	curLayout.Parent = currencyBox

	local coinsLabel = makeCurrencyPill(currencyBox, "CoinsPill", "Coin", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
	local pearlsLabel = makeCurrencyPill(currencyBox, "PearlsPill", "Pearl", Color3.fromRGB(186, 128, 255), Color3.fromRGB(122, 68, 214))
	local bagLabel = makeCurrencyPill(currencyBox, "BagPill", "Fish", Components.COLORS.BlueTop, Components.COLORS.BlueBot)
	bagLabel.Text = "0/" .. tostring(GameConfig.MAX_INVENTORY)

	-- === 2. OBJECTIF EN COURS + PASTILLE METEO/TOURNOI (haut droite, sous barre Roblox, loin du chat) ===
	local topLeftInset = GuiService:GetGuiInset()
	local questTopOffset = math.max(topLeftInset.Y, 54) + 8

	local rightTopStack = Instance.new("Frame")
	rightTopStack.Name = "RightTopStack"
	rightTopStack.Size = UDim2.fromScale(0.24, 0.175)
	rightTopStack.Position = UDim2.new(0.985, 0, 0, questTopOffset)
	rightTopStack.AnchorPoint = Vector2.new(1, 0)
	rightTopStack.BackgroundTransparency = 1
	rightTopStack.Parent = screenGui

	local rightTopSize = Instance.new("UISizeConstraint")
	rightTopSize.MinSize = Vector2.new(198, 84)
	rightTopSize.MaxSize = Vector2.new(315, 118)
	rightTopSize.Parent = rightTopStack

	local rightTopLayout = Instance.new("UIListLayout")
	rightTopLayout.Padding = UDim.new(0, 6)
	rightTopLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	rightTopLayout.Parent = rightTopStack

	local questBox = Instance.new("Frame")
	questBox.Name = "ObjectiveCard"
	questBox.Size = UDim2.new(1, 0, 0.56, 0)
	questBox.BackgroundColor3 = Components.COLORS.PanelBg
	questBox.BorderSizePixel = 0
	questBox.Parent = rightTopStack
	Components.AddCorner(questBox, UDim.new(0, 14))
	Components.AddStroke(questBox, 3)

	local questTitle = Instance.new("TextLabel")
	questTitle.Name = "ObjectiveTitle"
	questTitle.Size = UDim2.fromScale(0.92, 0.42)
	questTitle.Position = UDim2.fromScale(0.04, 0.06)
	questTitle.BackgroundTransparency = 1
	questTitle.Font = Enum.Font.FredokaOne
	questTitle.Text = "Attrape ton premier poisson"
	questTitle.TextColor3 = Components.COLORS.TextDark
	questTitle.TextScaled = true
	questTitle.Parent = questBox

	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.fromScale(0.92, 0.38)
	progBg.Position = UDim2.fromScale(0.04, 0.54)
	progBg.BackgroundColor3 = Color3.fromRGB(214, 224, 238)
	progBg.BorderSizePixel = 0
	progBg.Parent = questBox
	Components.AddCorner(progBg, UDim.new(0.4, 0))
	Components.AddStroke(progBg, 2)

	local progFill = Instance.new("Frame")
	progFill.Size = UDim2.fromScale(0, 1)
	progFill.BackgroundColor3 = Color3.new(1, 1, 1)
	progFill.BorderSizePixel = 0
	progFill.Parent = progBg
	Components.AddCorner(progFill, UDim.new(0.4, 0))
	Components.AddGradient(progFill, Components.COLORS.GreenTop, Components.COLORS.GreenBot)

	local progText = Components.MakeOutlinedLabel(progBg, "0 / 1", UDim2.fromScale(1, 0.9), UDim2.fromScale(0, 0.05))
	progText.ZIndex = 3

	local claimBtn = Components.CreateActionButton(
		questBox,
		"Réclamer",
		"Buy",
		UDim2.fromScale(0.92, 0.44),
		UDim2.fromScale(0.5, 0.74),
		Vector2.new(0.5, 0.5),
		function()
			if currentQuestId then
				onClaimQuest(currentQuestId)
			end
		end
	)
	claimBtn.Name = "ClaimObjectiveBtn"
	claimBtn.Visible = false
	claimBtn.ZIndex = 5

	-- Pastille Meteo + Evenement / Tournoi (cliquable vers Tournoi)
	local statusBtn = Instance.new("TextButton")
	statusBtn.Name = "WorldStatusPill"
	statusBtn.Size = UDim2.new(1, 0, 0.36, 0)
	statusBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	statusBtn.AutoButtonColor = false
	statusBtn.Text = ""
	statusBtn.BorderSizePixel = 0
	statusBtn.Parent = rightTopStack
	Components.AddCorner(statusBtn, UDim.new(0, 12))
	local statusGrad = Components.AddGradient(statusBtn, Components.COLORS.BlueTop, Components.COLORS.BlueBot)
	Components.AddStroke(statusBtn, 2.5)

	local statusLbl = Components.MakeOutlinedLabel(
		statusBtn,
		"Ciel Radieux  |  Tournoi bientôt",
		UDim2.fromScale(0.94, 0.78),
		UDim2.fromScale(0.03, 0.11)
	)
	statusBtn.MouseButton1Click:Connect(function()
		onOpenMenu("World", "Tournament")
	end)

	-- === 3. 4 BOUTONS DE MENU CARRES ARRONDIS MAX (bas centre) ===
	local menuDock = Instance.new("Frame")
	menuDock.Name = "MenuDock"
	menuDock.Size = UDim2.fromScale(0.36, 0.135)
	menuDock.Position = UDim2.fromScale(0.5, 0.968)
	menuDock.AnchorPoint = Vector2.new(0.5, 1)
	menuDock.BackgroundTransparency = 1
	menuDock.Parent = screenGui

	local dockSize = Instance.new("UISizeConstraint")
	dockSize.MinSize = Vector2.new(224, 52)
	dockSize.MaxSize = Vector2.new(390, 86)
	dockSize.Parent = menuDock

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	dockLayout.Padding = UDim.new(0.035, 0)
	dockLayout.Parent = menuDock

	local btnBag = Components.CreateSquareMenuButton(
		menuDock,
		"Btn_Bag",
		"Sac",
		Components.COLORS.OrangeTop,
		Components.COLORS.OrangeBot,
		"Fish",
		function()
			onOpenMenu("Bag", nil)
		end
	)
	local btnGear = Components.CreateSquareMenuButton(
		menuDock,
		"Btn_Rods",
		"Matériel",
		Components.COLORS.BlueTop,
		Components.COLORS.BlueBot,
		"Rod",
		function()
			onOpenMenu("Gear", nil)
		end
	)
	local btnWorld = Components.CreateSquareMenuButton(
		menuDock,
		"Btn_Islands",
		"Monde",
		Components.COLORS.GreenTop,
		Components.COLORS.GreenBot,
		"Islands",
		function()
			onOpenMenu("World", nil)
		end
	)
	local btnJournal = Components.CreateSquareMenuButton(
		menuDock,
		"Btn_Bestiary",
		"Journal",
		Components.COLORS.PinkTop,
		Components.COLORS.PinkBot,
		"Book",
		function()
			onOpenMenu("Journal", nil)
		end
	)

	-- === 4. BOUTON LANCER + JAUGE DE FORCE + BADGE APPAT (droite milieu) ===
	local castHolder = Instance.new("Frame")
	castHolder.Name = "CastControls"
	castHolder.Size = UDim2.fromScale(0.14, 0.26)
	castHolder.Position = UDim2.fromScale(0.98, 0.54)
	castHolder.AnchorPoint = Vector2.new(1, 0.5)
	castHolder.BackgroundTransparency = 1
	castHolder.Parent = screenGui

	local castSize = Instance.new("UISizeConstraint")
	castSize.MinSize = Vector2.new(96, 134)
	castSize.MaxSize = Vector2.new(146, 210)
	castSize.Parent = castHolder

	local castBtn = Instance.new("TextButton")
	castBtn.Name = "CastButton"
	castBtn.Size = UDim2.fromScale(0.76, 0.54)
	castBtn.Position = UDim2.fromScale(1, 0.44)
	castBtn.AnchorPoint = Vector2.new(1, 0.5)
	castBtn.BackgroundColor3 = Color3.new(1, 1, 1)
	castBtn.AutoButtonColor = false
	castBtn.Text = ""
	castBtn.BorderSizePixel = 0
	castBtn.Parent = castHolder

	local castAR = Instance.new("UIAspectRatioConstraint")
	castAR.AspectRatio = 1
	castAR.Parent = castBtn

	Components.AddCorner(castBtn, UDim.new(0.26, 0))
	local castGrad = Components.AddGradient(castBtn, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
	Components.AddStroke(castBtn, 3.2)

	local castShine = Instance.new("Frame")
	castShine.Size = UDim2.fromScale(0.82, 0.22)
	castShine.Position = UDim2.fromScale(0.5, 0.08)
	castShine.AnchorPoint = Vector2.new(0.5, 0)
	castShine.BackgroundColor3 = Color3.new(1, 1, 1)
	castShine.BackgroundTransparency = 0.72
	castShine.BorderSizePixel = 0
	castShine.Parent = castBtn
	Components.AddCorner(castShine, UDim.new(0.5, 0))

	Components.CreateIcon(castBtn, "Rod", UDim2.fromScale(0.50, 0.50), UDim2.fromScale(0.5, 0.37))
	local castLabel = Components.MakeOutlinedLabel(castBtn, "LANCER", UDim2.fromScale(0.92, 0.26), UDim2.fromScale(0.04, 0.68))
	castLabel.ZIndex = 3

	castBtn.MouseButton1Down:Connect(function()
		TweenService:Create(castBtn, TweenInfo.new(0.07), { Size = UDim2.fromScale(0.70, 0.50) }):Play()
		onCastDown()
	end)
	castBtn.MouseButton1Up:Connect(function()
		TweenService:Create(castBtn, TweenInfo.new(0.10, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.76, 0.54) }):Play()
		onCastUp()
	end)
	castBtn.MouseLeave:Connect(function()
		TweenService:Create(castBtn, TweenInfo.new(0.10), { Size = UDim2.fromScale(0.76, 0.54) }):Play()
	end)

	-- Mini badge appat equipe sous le bouton LANCER
	local baitPill = Instance.new("TextButton")
	baitPill.Name = "EquippedBaitPill"
	baitPill.Size = UDim2.fromScale(0.92, 0.16)
	baitPill.Position = UDim2.fromScale(1, 0.86)
	baitPill.AnchorPoint = Vector2.new(1, 0.5)
	baitPill.BackgroundColor3 = Components.COLORS.PanelBg
	baitPill.AutoButtonColor = false
	baitPill.Text = ""
	baitPill.BorderSizePixel = 0
	baitPill.Visible = false
	baitPill.Parent = castHolder
	Components.AddCorner(baitPill, UDim.new(0, 10))
	Components.AddStroke(baitPill, 2)

	local baitPillLbl = Instance.new("TextLabel")
	baitPillLbl.Size = UDim2.fromScale(0.92, 0.80)
	baitPillLbl.Position = UDim2.fromScale(0.04, 0.10)
	baitPillLbl.BackgroundTransparency = 1
	baitPillLbl.Font = Enum.Font.FredokaOne
	baitPillLbl.TextColor3 = Components.COLORS.TextDark
	baitPillLbl.TextScaled = true
	baitPillLbl.Parent = baitPill
	baitPill.MouseButton1Click:Connect(function()
		onOpenMenu("Gear", "Baits")
	end)

	-- Jauge verticale de force a gauche du bouton LANCER
	local powerBarBg = Instance.new("Frame")
	powerBarBg.Name = "CastPowerBar"
	powerBarBg.Size = UDim2.fromScale(0.18, 0.78)
	powerBarBg.Position = UDim2.fromScale(0.02, 0.44)
	powerBarBg.AnchorPoint = Vector2.new(0, 0.5)
	powerBarBg.BackgroundColor3 = Components.COLORS.PanelBg
	powerBarBg.BorderSizePixel = 0
	powerBarBg.Visible = false
	powerBarBg.Parent = castHolder
	Components.AddCorner(powerBarBg, UDim.new(0.5, 0))
	Components.AddStroke(powerBarBg, 2.8)

	local powerTrack = Instance.new("Frame")
	powerTrack.Size = UDim2.fromScale(0.72, 0.92)
	powerTrack.Position = UDim2.fromScale(0.5, 0.5)
	powerTrack.AnchorPoint = Vector2.new(0.5, 0.5)
	powerTrack.BackgroundColor3 = Color3.fromRGB(214, 224, 238)
	powerTrack.BorderSizePixel = 0
	powerTrack.ClipsDescendants = true
	powerTrack.Parent = powerBarBg
	Components.AddCorner(powerTrack, UDim.new(0.5, 0))

	local powerFill = Instance.new("Frame")
	powerFill.Size = UDim2.fromScale(1, 0)
	powerFill.Position = UDim2.fromScale(0.5, 1)
	powerFill.AnchorPoint = Vector2.new(0.5, 1)
	powerFill.BackgroundColor3 = Color3.new(1, 1, 1)
	powerFill.BorderSizePixel = 0
	powerFill.Parent = powerTrack
	Components.AddCorner(powerFill, UDim.new(0.5, 0))
	Components.AddGradient(powerFill, Components.COLORS.GoldTop, Components.COLORS.GreenBot)

	local sweetSpot = Instance.new("Frame")
	sweetSpot.Size = UDim2.fromScale(1, 0.16)
	sweetSpot.Position = UDim2.fromScale(0, 0.06)
	sweetSpot.BackgroundColor3 = Color3.fromRGB(255, 220, 72)
	sweetSpot.BackgroundTransparency = 0.55
	sweetSpot.BorderSizePixel = 0
	sweetSpot.ZIndex = 2
	sweetSpot.Parent = powerTrack

	-- === 5. TOASTS & ANNONCES GLOBALES EN HAUT AU CENTRE ===
	local toastContainer = Instance.new("Frame")
	toastContainer.Name = "ToastContainer"
	toastContainer.Size = UDim2.new(0.36, 0, 0, 96)
	toastContainer.Position = UDim2.new(0.5, 0, 0, questTopOffset)
	toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	toastContainer.BackgroundTransparency = 1
	toastContainer.ZIndex = 40
	toastContainer.Parent = screenGui

	local toastSize = Instance.new("UISizeConstraint")
	toastSize.MinSize = Vector2.new(230, 36)
	toastSize.MaxSize = Vector2.new(430, 96)
	toastSize.Parent = toastContainer

	local toastLayout = Instance.new("UIListLayout")
	toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	toastLayout.Padding = UDim.new(0, 6)
	toastLayout.Parent = toastContainer

	local function showToast(message: string, topCol: Color3?, botCol: Color3?)
		local toast = Instance.new("Frame")
		toast.Size = UDim2.new(0.95, 0, 0, 36)
		toast.BackgroundColor3 = Color3.new(1, 1, 1)
		toast.BorderSizePixel = 0
		toast.Parent = toastContainer
		Components.AddCorner(toast, UDim.new(0, 12))
		Components.AddGradient(toast, topCol or Components.COLORS.GreenTop, botCol or Components.COLORS.GreenBot)
		Components.AddStroke(toast, 2.5)

		local lbl = Components.MakeOutlinedLabel(toast, message, UDim2.fromScale(0.92, 0.78), UDim2.fromScale(0.04, 0.11))

		task.delay(2.4, function()
			if toast.Parent then
				TweenService:Create(toast, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
				TweenService:Create(lbl, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
				task.delay(0.34, function()
					if toast.Parent then
						toast:Destroy()
					end
				end)
			end
		end)
	end

	local function showAnnouncement(title: string, body: string, kind: string?)
		local topCol = Components.COLORS.GoldTop
		local botCol = Components.COLORS.GoldBot
		if kind == "Leviathan" then
			topCol = Components.COLORS.RedTop
			botCol = Components.COLORS.RedBot
		elseif kind == "Tournament" then
			topCol = Components.COLORS.GreenTop
			botCol = Components.COLORS.GreenBot
		elseif kind == "Weather" or kind == "Event" then
			topCol = Components.COLORS.BlueTop
			botCol = Components.COLORS.BlueBot
		elseif kind == "Rebirth" then
			topCol = Components.COLORS.PinkTop
			botCol = Components.COLORS.PinkBot
		end
		showToast(title .. "  " .. body, topCol, botCol)
	end

	local function refreshNotificationDots()
		local st = lastState
		if not st then
			return
		end

		-- Dot sur SAC : gains aquarium prets (>= 25 pieces) OU commande livrable
		local bagDot = (st.AquariumPending or 0) >= 25
		if not bagDot and typeof(st.MerchantOrders) == "table" and typeof(st.Inventory) == "table" then
			local doneMap = st.MerchantOrdersDone or {}
			for _, ord in ipairs(st.MerchantOrders) do
				if not doneMap[ord.Id] then
					for _, fish in ipairs(st.Inventory) do
						local fDef = FishCatalog.BY_ID[fish.FishId]
						if ProgressionLogic.DoesFishMatchOrder(fish, fDef, ord) then
							bagDot = true
							break
						end
					end
				end
				if bagDot then
					break
				end
			end
		end
		Components.SetMenuButtonDot(btnBag, bagDot)

		-- Dot sur MATERIEL : une nouvelle canne achetable
		local gearDot = false
		local coins = st.Coins or 0
		for _, rod in ipairs(Gear.RODS) do
			if not st.OwnedRods[rod.Id] and coins >= rod.CostCoins then
				gearDot = true
				break
			end
		end
		Components.SetMenuButtonDot(btnGear, gearDot)

		-- Dot sur MONDE : Tournoi actif OU Nouvelle Maree prete OU Perle a depenser
		local canRebirth = ProgressionLogic.CanRebirth(coins, st.BestiaryCount or 0, st.Rebirths or 0)
		local tourneyActive = lastTournament ~= nil and lastTournament.Active == true
		local hasPearlsToSpend = (st.Pearls or 0) >= 1
		Components.SetMenuButtonDot(btnWorld, canRebirth or tourneyActive or hasPearlsToSpend)

		-- Dot sur JOURNAL : Serie du jour reclamable OU quete du jour prete
		local journalDot = st.CanClaimStreak == true
		if not journalDot and typeof(st.DailyQuests) == "table" then
			local dProg = st.DailyProgress or {}
			local dClaim = st.DailyClaimed or {}
			for _, dq in ipairs(st.DailyQuests) do
				if not dClaim[dq.Id] and (dProg[dq.StatKey] or 0) >= dq.Target then
					journalDot = true
					break
				end
			end
		end
		Components.SetMenuButtonDot(btnJournal, journalDot)
	end

	local function updateWorld(world: any?, tournament: any?)
		if tournament then
			lastTournament = tournament
		end
		local wName = if world and typeof(world.WeatherNameFR) == "string" then world.WeatherNameFR else "Ciel Radieux"
		local rightText = ""
		local topCol = Components.COLORS.BlueTop
		local botCol = Components.COLORS.BlueBot

		if world and world.Leviathan and world.Leviathan.Active then
			rightText = string.format("LÉVIATHAN %d/%d", world.Leviathan.HP or 1, world.Leviathan.MaxHP or 3)
			topCol = Components.COLORS.RedTop
			botCol = Components.COLORS.RedBot
		elseif lastTournament and lastTournament.Active then
			rightText = string.format("Tournoi %s", FormatNumber.FormatTime(lastTournament.TimeLeft or 0))
			-- Pendant le tournoi : sa place et le prochain rival a battre remplacent la meteo
			local board = lastTournament.Board
			if typeof(board) == "table" then
				for i, row in ipairs(board) do
					if row.UserId == Players.LocalPlayer.UserId then
						local above = board[i - 1]
						wName = if above
							then string.format("#%d, %d pts derrière", i, above.Score - row.Score + 1)
							else "Tu es #1 !"
						break
					end
				end
			end
			topCol = Components.COLORS.GoldTop
			botCol = Components.COLORS.GoldBot
		elseif world and world.School and world.School.Active then
			rightText = "Banc de poissons x2 !"
			topCol = Components.COLORS.GreenTop
			botCol = Components.COLORS.GreenBot
		elseif lastTournament and typeof(lastTournament.NextStartIn) == "number" then
			rightText = "Tournoi " .. FormatNumber.FormatTime(lastTournament.NextStartIn)
		end

		statusLbl.Text = if rightText ~= "" then (wName .. "  |  " .. rightText) else wName
		statusGrad.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, topCol),
			ColorSequenceKeypoint.new(1, botCol),
		})
		refreshNotificationDots()
	end

	local function updateState(state: any)
		if not state then
			return
		end
		lastState = state
		coinsLabel.Text = FormatNumber.Abbreviate(state.Coins or 0)
		pearlsLabel.Text = FormatNumber.Abbreviate(state.Pearls or 0)
		local invCount = if typeof(state.Inventory) == "table" then #state.Inventory else 0
		local cap = state.BagCapacity or GameConfig.MAX_INVENTORY
		bagLabel.Text = string.format("%d/%d", invCount, cap)

		-- Badge appat equipe
		local eqBait = state.EquippedBait
		local baitCount = if typeof(state.Baits) == "table" and typeof(eqBait) == "string" then (state.Baits[eqBait] or 0) else 0
		local baitDef = if typeof(eqBait) == "string" then Gear.BAITS_BY_ID[eqBait] else nil
		if baitDef and baitCount > 0 then
			baitPill.Visible = true
			baitPillLbl.Text = string.format("%s (x%d)", baitDef.NameFR, baitCount)
		else
			baitPill.Visible = false
		end

		local q, progress = getActiveQuest(state)
		if q then
			currentQuestId = q.Id
			local clamped = math.min(progress, q.Target)
			local ratio = math.clamp(clamped / math.max(1, q.Target), 0, 1)
			questTitle.Text = q.TitleFR
			progText.Text = string.format("%d / %d", clamped, q.Target)
			TweenService:Create(progFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(ratio, 1) }):Play()

			local done = progress >= q.Target
			claimBtn.Visible = done
			progBg.Visible = not done
			if done then
				Components.SetActionButtonText(claimBtn, "Réclamer (+" .. FormatNumber.Abbreviate(q.RewardCoins) .. ")")
			end
		else
			currentQuestId = nil
			questTitle.Text = "Maître pêcheur des Abysses !"
			progBg.Visible = true
			progFill.Size = UDim2.fromScale(1, 1)
			progText.Text = "Complet"
			claimBtn.Visible = false
		end

		refreshNotificationDots()
	end

	return {
		UpdateState = updateState,
		UpdateWorld = updateWorld,
		ShowToast = showToast,
		ShowAnnouncement = showAnnouncement,
		SetCastButtonVisible = function(visible: boolean)
			castHolder.Visible = visible
		end,
		SetCastButtonText = function(label: string, charging: boolean?)
			castLabel.Text = label
			if charging then
				castGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Components.COLORS.OrangeTop),
					ColorSequenceKeypoint.new(1, Components.COLORS.OrangeBot),
				})
			else
				castGrad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Components.COLORS.GreenTop),
					ColorSequenceKeypoint.new(1, Components.COLORS.GreenBot),
				})
			end
		end,
		SetCastPower = function(visible: boolean, ratio: number)
			powerBarBg.Visible = visible
			powerFill.Size = UDim2.fromScale(1, math.clamp(ratio, 0, 1))
		end,
	}
end

return HUD
