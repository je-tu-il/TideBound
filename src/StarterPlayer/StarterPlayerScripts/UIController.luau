--!strict
-- StarterPlayerScripts/UIController.luau
-- Coordinateur d'interface TideBound :
-- - HUD style simulateur (Pieces, Perles, Sac, 1 Objectif, Meteo/Tournoi, 4 menus avec points rouges, LANCER + jauge)
-- - Flux de peche complet avec variations 3D, mutations, double prise, appats trouves, Leviathan
-- - 4 panneaux regroupes (Sac, Materiel, Monde, Journal) avec sous-onglets, gros X rouge et animation Back (0.25s).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")
local RemotesFolder = ReplicatedStorage:WaitForChild("Remotes")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FishCatalog = require(ConfigFolder:WaitForChild("FishCatalog"))
local Localization = require(ConfigFolder:WaitForChild("Localization"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local Remotes = require(RemotesFolder:WaitForChild("Remotes"))

local EffectsController = require(script.Parent:WaitForChild("EffectsController"))
local GuideController = require(script.Parent:WaitForChild("GuideController"))

local UIFolder = script.Parent:WaitForChild("UI")
local Components = require(UIFolder:WaitForChild("Components"))
local HUD = require(UIFolder:WaitForChild("HUD"))
local ModalRefresher = require(UIFolder:WaitForChild("ModalRefresher"))
local FishingMinigame = require(UIFolder:WaitForChild("FishingMinigame"))
local BagPanel = require(UIFolder:WaitForChild("BagPanel"))
local RodsPanel = require(UIFolder:WaitForChild("RodsPanel"))
local IslandsPanel = require(UIFolder:WaitForChild("IslandsPanel"))
local BestiaryPanel = require(UIFolder:WaitForChild("BestiaryPanel"))

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local UIController = {}

local state: any = nil
local worldData: { World: any?, Tournament: any?, Leaderboards: any? } = {}
local activeModal: string? = nil -- "Bag" | "Gear" | "World" | "Journal" | nil
local activeSubTabs: { [string]: string } = {
	Bag = "Bag",
	Gear = "Rods",
	World = "Islands",
	Journal = "Bestiary",
}

local hudRefs: HUD.HUDRefs? = nil
local modalShell: Components.ModalShell? = nil
local minigame: FishingMinigame.MinigameController? = nil
local catchOverlay: Frame? = nil

local fishingPhase: "Idle" | "Charging" | "Casting" | "Waiting" | "Biting" | "Reeling" = "Idle"
local castPower = 0.25
local castChargeDir = 1
local pendingBiteData: any = nil
local pendingCastToken = 0

local MODAL_HEADERS: { [string]: { Title: string, Top: Color3, Bot: Color3 } } = {
	Bag = { Title = "SAC, AQUARIUM & COMMANDES", Top = Components.COLORS.OrangeTop, Bot = Components.COLORS.OrangeBot },
	Gear = { Title = "MATÉRIEL & ENCHANTEMENTS", Top = Components.COLORS.BlueTop, Bot = Components.COLORS.BlueBot },
	World = { Title = "ARCHIPEL, MARÉE & TOURNOI", Top = Components.COLORS.GreenTop, Bot = Components.COLORS.GreenBot },
	Journal = { Title = "BESTIAIRE, QUÊTES & RECORDS", Top = Components.COLORS.PinkTop, Bot = Components.COLORS.PinkBot },
}

local function t(key: string): string
	return Localization.Get("FR", key)
end

local function closeCatchCard()
	if catchOverlay then
		catchOverlay.Visible = false
		catchOverlay:ClearAllChildren()
	end
end

local function getCameraFlatLook(): Vector3
	local cam = Workspace.CurrentCamera
	if cam then
		local look = Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z)
		if look.Magnitude > 0.05 then
			return look.Unit
		end
	end
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		local look = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
		if look.Magnitude > 0.05 then
			return look.Unit
		end
	end
	return Vector3.new(0, 0, -1)
end

local function faceDirection(dir: Vector3)
	local char = localPlayer.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then
		return
	end
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.05 then
		return
	end
	flat = flat.Unit
	root.CFrame = CFrame.lookAt(root.Position, root.Position + flat)
end

function UIController.ShowToast(message: string, topColor: Color3?, botColor: Color3?)
	if hudRefs then
		hudRefs.ShowToast(message, topColor, botColor)
	end
end

function UIController.ShowAnnouncement(title: string, body: string, kind: string?)
	if hudRefs then
		hudRefs.ShowAnnouncement(title, body, kind)
	end
end

-- Carte de resultat lumineuse apres capture (nom complet, mutation, poids kg, valeur, bonus)
local function showCatchCard(data: any)
	if not catchOverlay or typeof(data) ~= "table" or not data.Fish then
		return
	end
	local caught = data.Fish
	local def = FishCatalog.BY_ID[caught.FishId]
	if not def then
		return
	end
	local mutId = if typeof(caught.Mutation) == "string" then caught.Mutation else "Normal"
	local mutDef = GameConfig.MUTATIONS_BY_ID[mutId]

	catchOverlay:ClearAllChildren()
	catchOverlay.Visible = true

	local rarCol = FishCatalog.RARITY_COLORS[def.Rarity] or Components.COLORS.BlueBot
	local headerCol = if mutId ~= "Normal" and mutDef then mutDef.Color else rarCol

	local card = Instance.new("Frame")
	card.Name = "CatchResultCard"
	card.Size = UDim2.fromScale(0.40, 0.58)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.BackgroundColor3 = Components.COLORS.PanelBg
	card.BorderSizePixel = 0
	card.Parent = catchOverlay
	Components.AddCorner(card, UDim.new(0, 22))
	Components.AddStroke(card, 3.5)

	local ar = Instance.new("UIAspectRatioConstraint")
	ar.AspectRatio = 0.96
	ar.Parent = card

	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(270, 278)
	sc.MaxSize = Vector2.new(400, 415)
	sc.Parent = card

	local uiScale = Instance.new("UIScale")
	uiScale.Scale = 0.72
	uiScale.Parent = card
	TweenService:Create(uiScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()

	local header = Instance.new("Frame")
	header.Size = UDim2.fromScale(1, 0.17)
	header.BackgroundColor3 = headerCol
	header.BorderSizePixel = 0
	header.Parent = card
	Components.AddCorner(header, UDim.new(0, 20))
	Components.AddStroke(header, 3)

	local titleStr = if data.LeviathanDefeated
		then "LÉVIATHAN VAINCU !"
		elseif data.IsNewRecord then t("NewRecord")
		else t("FishCaught")
	Components.MakeOutlinedLabel(header, titleStr, UDim2.fromScale(0.9, 0.72), UDim2.fromScale(0.05, 0.14))

	Components.CreateFishViewport(
		card,
		def,
		UDim2.fromScale(0.40, 0.33),
		UDim2.fromScale(0.5, 0.36),
		Vector2.new(0.5, 0.5),
		headerCol:Lerp(Color3.new(1, 1, 1), 0.72),
		{
			Rotate = true,
			Mutation = mutId,
			CornerRadius = UDim.new(0, 18),
			StrokeThickness = 3,
		}
	)

	local fishName = Instance.new("TextLabel")
	fishName.Size = UDim2.fromScale(0.90, 0.09)
	fishName.Position = UDim2.fromScale(0.05, 0.54)
	fishName.BackgroundTransparency = 1
	fishName.Font = Enum.Font.FredokaOne
	fishName.Text = FishCatalog.GetFullName(def, mutId)
	fishName.TextColor3 = Components.COLORS.TextDark
	fishName.TextScaled = true
	fishName.Parent = card

	local infoBar = Instance.new("Frame")
	infoBar.Size = UDim2.fromScale(0.90, 0.10)
	infoBar.Position = UDim2.fromScale(0.05, 0.64)
	infoBar.BackgroundColor3 = Components.COLORS.CardBg
	infoBar.BorderSizePixel = 0
	infoBar.Parent = card
	Components.AddCorner(infoBar, UDim.new(0, 12))
	Components.AddStroke(infoBar, 2)

	local infoLbl = Instance.new("TextLabel")
	infoLbl.Size = UDim2.fromScale(0.94, 0.80)
	infoLbl.Position = UDim2.fromScale(0.03, 0.10)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Font = Enum.Font.FredokaOne
	infoLbl.Text = string.format(
		"%s  |  %s  |  %s Pièces",
		Localization.GetRarity("FR", def.Rarity),
		FormatNumber.FormatWeight(caught.WeightKg or 1),
		FormatNumber.Abbreviate(caught.ValueCoins or 10)
	)
	infoLbl.TextColor3 = headerCol
	infoLbl.TextScaled = true
	infoLbl.Parent = infoBar

	-- Ligne de bonus (Double prise, Appat trouve, Auto-vente, Leviathan)
	local extras = {}
	if data.AutoSold then
		table.insert(extras, "Vendu auto !")
	end
	if data.BonusFish then
		table.insert(extras, "Double prise !")
	end
	if typeof(data.FoundBaitName) == "string" then
		table.insert(extras, "+1 " .. data.FoundBaitName)
	end
	if data.BaitPreserved then
		table.insert(extras, "Appât préservé")
	end
	if data.LeviathanHit and not data.LeviathanDefeated then
		table.insert(extras, "Léviathan touché (+150 P.)")
	end
	if #extras > 0 then
		local extraLbl = Instance.new("TextLabel")
		extraLbl.Size = UDim2.fromScale(0.90, 0.07)
		extraLbl.Position = UDim2.fromScale(0.05, 0.755)
		extraLbl.BackgroundTransparency = 1
		extraLbl.Font = Enum.Font.FredokaOne
		extraLbl.Text = table.concat(extras, "  |  ")
		extraLbl.TextColor3 = Components.COLORS.GreenBot
		extraLbl.TextScaled = true
		extraLbl.Parent = card
	end

	Components.CreateActionButton(
		card,
		t("Continue"),
		"Buy",
		UDim2.fromScale(0.54, 0.13),
		UDim2.fromScale(0.5, 0.96),
		Vector2.new(0.5, 1),
		function()
			EffectsController.PlaySound("Click")
			closeCatchCard()
		end
	)
end

local renderActiveModal: () -> ()

local function fetchWorldAndLeaderboards()
	task.spawn(function()
		local ok, res = pcall(function()
			return Remotes.Get().ActionRequest:InvokeServer("GetWorldSnapshot")
		end)
		if ok and typeof(res) == "table" and res.Ok and typeof(res.Data) == "table" then
			worldData.World = res.Data.World or worldData.World
			worldData.Tournament = res.Data.Tournament or worldData.Tournament
			worldData.Leaderboards = res.Data.Leaderboards or worldData.Leaderboards
			if hudRefs then
				hudRefs.UpdateWorld(worldData.World, worldData.Tournament)
			end
			if activeModal == "World" or activeModal == "Journal" then
				renderActiveModal()
			end
		end
	end)
end

local function invokeAction(action: string, payload: any): any
	if action ~= "StartCast" and action ~= "CompleteCatch" then
		EffectsController.PlaySound("Click")
	end
	local ok, res = pcall(function()
		return Remotes.Get().ActionRequest:InvokeServer(action, payload)
	end)
	if not ok or typeof(res) ~= "table" then
		return nil
	end

	if res.Ok then
		if res.Code == "SoldAll" and res.Data then
			UIController.ShowToast(t("ToastSold") .. FormatNumber.Abbreviate(res.Data.Coins or 0) .. " Pièces", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "Purchased" then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(t("ToastPurchased"), Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		elseif res.Code == "Equipped" then
			UIController.ShowToast(t("ToastEquipped"), Components.COLORS.BlueTop, Components.COLORS.BlueBot)
		elseif res.Code == "BiomeUnlocked" then
			EffectsController.PlaySound("Rare")
			local bName = if res.Data and res.Data.NameFR then (res.Data.NameFR .. " débloqué !") else t("ToastBiomeUnlocked")
			UIController.ShowToast(bName, Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		elseif res.Code == "QuestClaimed" and res.Data then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(t("ToastQuestClaimed") .. " +" .. FormatNumber.Abbreviate(res.Data.Coins or 0) .. " Pièces", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "BaitBought" then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(t("ToastBaitBought"), Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		elseif res.Code == "BaitEquipped" then
			UIController.ShowToast(t("ToastBaitEquipped"), Components.COLORS.BlueTop, Components.COLORS.BlueBot)
		elseif res.Code == "EnchantRolled" and res.Data then
			EffectsController.PlaySound("Rare")
			UIController.ShowToast(t("ToastEnchantRolled") .. tostring(res.Data.NameFR or ""), Components.COLORS.PinkTop, Components.COLORS.PinkBot)
		elseif res.Code == "RebirthDone" then
			EffectsController.PlaySound("Rare")
			UIController.ShowToast(t("ToastRebirthDone"), Components.COLORS.PinkTop, Components.COLORS.PinkBot)
		elseif res.Code == "TalentBought" then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(t("ToastTalentBought"), Components.COLORS.GreenTop, Components.COLORS.GreenBot)
		elseif res.Code == "AquariumCollected" and res.Data then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(t("ToastAquariumCollected") .. FormatNumber.Abbreviate(res.Data.Coins or 0) .. " Pièces", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "OrderDelivered" and res.Data then
			EffectsController.PlaySound("Coin")
			UIController.ShowToast(t("ToastOrderDelivered") .. FormatNumber.Abbreviate(res.Data.Coins or 0) .. " Pièces", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "DailyClaimed" and res.Data then
			EffectsController.PlaySound("Coin")
			local msg = t("ToastDailyClaimed") .. " +" .. FormatNumber.Abbreviate(res.Data.Coins or 0) .. " Pièces"
			if (res.Data.BonusPearl or 0) > 0 then
				msg ..= " + 1 Perle !"
			end
			UIController.ShowToast(msg, Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		elseif res.Code == "StreakClaimed" and res.Data then
			EffectsController.PlaySound("Rare")
			UIController.ShowToast(t("ToastStreakClaimed") .. " +" .. FormatNumber.Abbreviate(res.Data.Coins or 0) .. " Pièces", Components.COLORS.GoldTop, Components.COLORS.GoldBot)
		end
	else
		EffectsController.PlaySound("Error")
		if res.Code == "NotEnoughCoins" then
			UIController.ShowToast(t("ToastNotEnoughCoins"), Components.COLORS.RedTop, Components.COLORS.RedBot)
		elseif res.Code == "NotEnoughPearls" then
			UIController.ShowToast(t("ToastNotEnoughPearls"), Components.COLORS.RedTop, Components.COLORS.RedBot)
		elseif res.Code == "NothingToSell" then
			UIController.ShowToast(t("ToastNothingToSell"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "BagFull" then
			UIController.ShowToast(t("ToastBagFull"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		elseif res.Code == "TooFarWater" then
			GuideController.PointToPier(8)
			UIController.ShowToast(t("ToastTooFarWater"), Components.COLORS.OrangeTop, Components.COLORS.OrangeBot)
		end
	end
	return res
end

local function resetToIdle()
	fishingPhase = "Idle"
	pendingBiteData = nil
	EffectsController.ClearBobber()
	if minigame then
		minigame.Stop()
	end
	if hudRefs then
		hudRefs.SetCastPower(false, 0)
		hudRefs.SetCastButtonText(t("CastHold"), false)
		hudRefs.SetCastButtonVisible(true)
	end
end

local function launchVerticalMinigame()
	if fishingPhase ~= "Biting" or not pendingBiteData or not minigame then
		return
	end
	local d = pendingBiteData
	pendingBiteData = nil
	fishingPhase = "Reeling"
	if hudRefs then
		hudRefs.SetCastButtonVisible(false)
	end

	local fishDef = FishCatalog.BY_ID[d.FishId]
	minigame.Start({
		Difficulty = d.Difficulty or 0.25,
		ControlSize = d.ControlSize or 0.34,
		ReelSpeed = d.ReelSpeed or 1.0,
		IsTutorial = d.IsTutorial == true,
		FishColor = if fishDef then fishDef.Color else nil,
	}, function(success: boolean)
		resetToIdle()
		local res = invokeAction("CompleteCatch", { Success = success })
		if success and res and res.Ok and res.Data then
			task.delay(0.58, function()
				showCatchCard(res.Data)
			end)
		elseif not success then
			EffectsController.PlaySound("Escape")
			UIController.ShowToast(t("FishEscaped"), Components.COLORS.RedTop, Components.COLORS.RedBot)
		end
	end)
end

local function beginCastCharge()
	if activeModal ~= nil or (catchOverlay and catchOverlay.Visible) then
		return
	end
	if fishingPhase == "Biting" then
		launchVerticalMinigame()
		return
	end
	if fishingPhase ~= "Idle" then
		return
	end
	faceDirection(getCameraFlatLook())
	fishingPhase = "Charging"
	castPower = 0.35
	castChargeDir = 1
	if hudRefs then
		hudRefs.SetCastButtonText(t("CastCharging"), true)
		hudRefs.SetCastPower(true, castPower)
	end
end

local function releaseCastCharge()
	if fishingPhase ~= "Charging" then
		return
	end
	local power = math.clamp(castPower, 0.42, 1.0)
	local aimDir = getCameraFlatLook()
	faceDirection(aimDir)
	fishingPhase = "Casting"
	pendingCastToken += 1
	local myToken = pendingCastToken

	if hudRefs then
		hudRefs.SetCastPower(false, 0)
		hudRefs.SetCastButtonText(t("CastingWait"), false)
	end

	EffectsController.PlaySound("Cast", (power - 0.5) * 0.16)

	local res = invokeAction("StartCast", { Power = power, AimDir = aimDir })
	if myToken ~= pendingCastToken then
		return
	end
	if not res or not res.Ok or not res.Data then
		resetToIdle()
		return
	end

	local d = res.Data
	local bobberPos = if typeof(d.BobberPos) == "Vector3" then d.BobberPos else Vector3.new(0, 0.15, -40)
	if typeof(d.AimDir) == "Vector3" then
		faceDirection(d.AimDir)
	else
		local char = localPlayer.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			faceDirection(bobberPos - root.Position)
		end
	end

	EffectsController.LaunchBobberArc(bobberPos, function()
		if myToken ~= pendingCastToken then
			return
		end
		fishingPhase = "Waiting"

		task.delay(d.BiteDelay or 1.4, function()
			if myToken ~= pendingCastToken or fishingPhase ~= "Waiting" then
				return
			end
			fishingPhase = "Biting"
			pendingBiteData = d
			EffectsController.ShowBiteAlert()
			if hudRefs then
				hudRefs.SetCastButtonText(t("BiteNow"), true)
			end

			task.delay(0.52, function()
				if myToken == pendingCastToken and fishingPhase == "Biting" then
					launchVerticalMinigame()
				end
			end)
		end)
	end)
end

renderActiveModal = function()
	if not activeModal or not state or not modalShell then
		return
	end
	modalShell.ClearContent()
	local sub = activeSubTabs[activeModal] or ""

	if activeModal == "Bag" then
		BagPanel.Render(modalShell.Content, state, sub, function(newTab: string)
			EffectsController.PlaySound("Click")
			activeSubTabs.Bag = newTab
			renderActiveModal()
		end, invokeAction)
	elseif activeModal == "Gear" then
		RodsPanel.Render(modalShell.Content, state, sub, function(newTab: string)
			EffectsController.PlaySound("Click")
			activeSubTabs.Gear = newTab
			renderActiveModal()
		end, invokeAction)
	elseif activeModal == "World" then
		IslandsPanel.Render(modalShell.Content, state, worldData, sub, function(newTab: string)
			EffectsController.PlaySound("Click")
			activeSubTabs.World = newTab
			if newTab == "Tournament" then
				fetchWorldAndLeaderboards()
			end
			renderActiveModal()
		end, invokeAction, UIController.CloseModal)
	elseif activeModal == "Journal" then
		BestiaryPanel.Render(modalShell.Content, state, worldData, sub, function(newTab: string)
			EffectsController.PlaySound("Click")
			activeSubTabs.Journal = newTab
			if newTab == "Leaderboard" then
				fetchWorldAndLeaderboards()
			end
			renderActiveModal()
		end, invokeAction, renderActiveModal)
	end
end

-- Rafraichissement passif (donnees serveur) : ne detruit jamais un bouton sous le doigt
local refresher = ModalRefresher.Create(function(): ScrollingFrame?
	return if modalShell then modalShell.Content :: any else nil
end, function()
	renderActiveModal()
end, 3)
local VOLATILE_KEYS = { Coins = true, Pearls = true, AquariumPending = true, AquariumElapsedSec = true, MerchantOrderRefreshSec = true }

function UIController.CloseModal()
	refresher.Cancel()
	activeModal = nil
	if modalShell then
		modalShell.Close()
	end
end

function UIController.OpenModal(menuId: string, subTab: string?)
	if fishingPhase == "Reeling" then
		return
	end
	closeCatchCard()

	-- Compatibilite avec anciens noms de menus
	local normalized = menuId
	if menuId == "Rods" then
		normalized = "Gear"
	elseif menuId == "Islands" then
		normalized = "World"
	elseif menuId == "Bestiary" then
		normalized = "Journal"
	end

	if subTab and subTab ~= "" then
		activeSubTabs[normalized] = subTab
	elseif activeModal == normalized then
		UIController.CloseModal()
		return
	end

	local header = MODAL_HEADERS[normalized]
	if not header or not modalShell then
		return
	end
	activeModal = normalized
	modalShell.Open(header.Title, header.Top, header.Bot)
	renderActiveModal()

	if normalized == "World" or normalized == "Journal" then
		fetchWorldAndLeaderboards()
	end
end

function UIController.UpdateState(newState: any)
	state = newState
	if hudRefs then
		hudRefs.UpdateState(newState)
	end
	if activeModal then
		refresher.RequestForState(newState, VOLATILE_KEYS)
	end
end

function UIController.UpdateWorldState(world: any?)
	if world then
		worldData.World = world
	end
	if hudRefs then
		hudRefs.UpdateWorld(worldData.World, worldData.Tournament)
	end
end

function UIController.UpdateTournamentState(tournament: any?)
	if tournament then
		worldData.Tournament = tournament
	end
	if hudRefs then
		hudRefs.UpdateWorld(worldData.World, worldData.Tournament)
	end
	if activeModal == "World" and activeSubTabs.World == "Tournament" then
		refresher.Request(false)
	end
end

function UIController.HandleStationTrigger(action: string)
	if action == "OpenBag" then
		UIController.OpenModal("Bag", "Bag")
	elseif action == "OpenRods" then
		UIController.OpenModal("Gear", "Rods")
	elseif action == "OpenIslands" then
		UIController.OpenModal("World", "Islands")
	elseif action == "OpenRebirth" then
		UIController.OpenModal("World", "Rebirth")
	elseif action == "OpenLeaderboard" then
		UIController.OpenModal("Journal", "Leaderboard")
	end
end

function UIController.Init()
	local existing = playerGui:FindFirstChild("TideBoundHUD")
	if existing then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TideBoundHUD"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Parent = playerGui

	hudRefs = HUD.Create(
		screenGui,
		function(menuId: string, subTab: string?)
			EffectsController.PlaySound("Click")
			UIController.OpenModal(menuId, subTab)
		end,
		function(questId: string)
			invokeAction("ClaimQuest", questId)
		end,
		beginCastCharge,
		releaseCastCharge
	)

	minigame = FishingMinigame.Create(screenGui, function()
		EffectsController.PlaySound("Reel", (math.random() - 0.5) * 0.14)
	end)

	modalShell = Components.CreateModalShell(screenGui, function()
		EffectsController.PlaySound("Click")
		UIController.CloseModal()
	end)

	local overlay = Instance.new("Frame")
	overlay.Name = "CatchOverlay"
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Position = UDim2.fromScale(0, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(20, 26, 40)
	overlay.BackgroundTransparency = 0.45
	overlay.Active = true
	overlay.Visible = false
	overlay.ZIndex = 30
	overlay.Parent = screenGui
	catchOverlay = overlay

	-- Animation fluide de la jauge de force
	RunService.RenderStepped:Connect(function(dt: number)
		if fishingPhase == "Charging" and hudRefs then
			castPower += castChargeDir * dt * 1.15
			if castPower >= 1.0 then
				castPower = 1.0
				castChargeDir = -1
			elseif castPower <= 0.22 then
				castPower = 0.22
				castChargeDir = 1
			end
			hudRefs.SetCastPower(true, castPower)
		end
	end)

	-- Decompte local chaque seconde pour l'affichage tournoi dans le HUD
	task.spawn(function()
		while true do
			task.wait(1)
			local tData = worldData.Tournament
			if tData then
				if tData.Active and (tData.TimeLeft or 0) > 0 then
					tData.TimeLeft -= 1
					if hudRefs then
						hudRefs.UpdateWorld(worldData.World, tData)
					end
				elseif not tData.Active and (tData.NextStartIn or 0) > 0 then
					tData.NextStartIn -= 1
					if hudRefs then
						hudRefs.UpdateWorld(worldData.World, tData)
					end
				end
			end
		end
	end)

	UserInputService.InputBegan:Connect(function(input: InputObject, gameProcessed: boolean)
		local isActionInput = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space

		if not isActionInput then
			return
		end

		if minigame and minigame.IsActive() then
			minigame.SetHolding(true)
			return
		end

		if fishingPhase == "Biting" then
			launchVerticalMinigame()
			return
		end

		if not gameProcessed and input.KeyCode == Enum.KeyCode.Space then
			if catchOverlay and catchOverlay.Visible then
				EffectsController.PlaySound("Click")
				closeCatchCard()
			elseif fishingPhase == "Idle" then
				beginCastCharge()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		local isActionInput = input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space

		if not isActionInput then
			return
		end

		if minigame and minigame.IsActive() then
			minigame.SetHolding(false)
		end

		if fishingPhase == "Charging" then
			releaseCastCharge()
		end
	end)

	-- Recuperation initiale meteo + tournoi + classements
	fetchWorldAndLeaderboards()
end

return UIController
