--!strict
-- StarterPlayerScripts/UIController.luau
-- HUD complet TideBound + Mini-jeu interactif de barre de tension (PC + Mobile) + Bestiaire + Biomes + Boutique + FR/EN

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local Localization = require(ReplicatedStorage.Config.Localization)
local FormatNumber = require(ReplicatedStorage.Modules.FormatNumber)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

local EffectsController = require(script.Parent.EffectsController)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local UIController = {}

local state: any = nil
local weather: any = nil
local currentLang = "FR"
local activeModal: string? = nil -- "Bag" | "Shop" | "Biomes" | "Bestiary" | "Quests" | "Gifts" | nil
local shopTab = "Rods" -- "Rods" | "Baits"
local giftsTab = "Session" -- "Session" | "Codes"
local stateAnchor = os.clock()
local sessionBase = 0

-- État du mini-jeu de pêche
local fishingPhase = "Idle" -- "Idle" | "Waiting" | "Reeling"
local isHoldingReel = false
local reelFishPos = 0.5
local reelFishTarget = 0.5
local reelFishTimer = 0
local reelBarPos = 0.5
local reelBarWidth = 0.28
local reelSpeed = 1.0
local reelDifficulty = 0.3
local reelProgress = 0.32
local reelPerfect = true

-- Références UI
local screenGui: ScreenGui = nil :: any
local coinsLbl: TextLabel = nil :: any
local pearlsLbl: TextLabel = nil :: any
local biomeLbl: TextLabel = nil :: any
local weatherBanner: Frame = nil :: any
local weatherLbl: TextLabel = nil :: any
local langBtn: TextButton = nil :: any
local muteBtn: TextButton = nil :: any
local castBtn: TextButton = nil :: any
local baitInfoLbl: TextLabel = nil :: any
local dockButtons: { [string]: TextButton } = {}

local minigamePanel: Frame = nil :: any
local mgHintLbl: TextLabel = nil :: any
local mgBarZone: Frame = nil :: any
local mgFishDot: Frame = nil :: any
local mgProgFill: Frame = nil :: any

local catchOverlay: Frame = nil :: any
local modalBackdrop: Frame = nil :: any
local modalTitle: TextLabel = nil :: any
local modalTabBar: Frame = nil :: any
local modalContent: ScrollingFrame = nil :: any
local toastContainer: Frame = nil :: any

local function t(key: string): string
	return Localization.Get(currentLang, key)
end

local function addCorner(p: GuiObject, r: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = p
end

local function addStroke(p: GuiObject, col: Color3, thick: number, tr: number?)
	local s = Instance.new("UIStroke")
	s.Color = col
	s.Thickness = thick
	s.Transparency = tr or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = p
end

function UIController.ShowToast(msg: string, accent: Color3?)
	if not toastContainer then return end
	local toast = Instance.new("Frame")
	toast.Size = UDim2.new(0, 380, 0, 40)
	toast.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	toast.BackgroundTransparency = 0.1
	toast.Parent = toastContainer
	addCorner(toast, 10)
	addStroke(toast, accent or Color3.fromRGB(56, 189, 248), 2)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -18, 1, 0)
	lbl.Position = UDim2.new(0, 9, 0, 0)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBold
	lbl.Text = msg
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextScaled = true
	lbl.Parent = toast

	task.delay(2.4, function()
		if toast.Parent then
			TweenService:Create(toast, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
			TweenService:Create(lbl, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			task.delay(0.35, function()
				if toast.Parent then toast:Destroy() end
			end)
		end
	end)
end

local function showCatchPopup(data: any)
	if not catchOverlay or typeof(data) ~= "table" or not data.Fish then return end
	local caught = data.Fish
	local def = FishCatalog.BY_ID[caught.FishId]
	if not def then return end

	catchOverlay:ClearAllChildren()
	catchOverlay.Visible = true
	local rarCol = FishCatalog.RARITY_COLORS[def.Rarity] or Color3.fromRGB(56, 189, 248)
	local mutDef = GameConfig.MUTATIONS[caught.Mutation] or GameConfig.MUTATIONS.Normal

	local card = Instance.new("Frame")
	card.Size = UDim2.new(0, 340, 0, 275)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	card.Parent = catchOverlay
	addCorner(card, 22)
	addStroke(card, rarCol, 4)

	local hdr = Instance.new("TextLabel")
	hdr.Size = UDim2.new(1, -20, 0, 34)
	hdr.Position = UDim2.new(0, 10, 0, 12)
	hdr.BackgroundTransparency = 1
	hdr.Font = Enum.Font.FredokaOne
	hdr.Text = if data.IsPerfect then t("PerfectCatch") else t("FishCaught")
	hdr.TextColor3 = if data.IsPerfect then Color3.fromRGB(250, 204, 21) else rarCol
	hdr.TextScaled = true
	hdr.Parent = card

	local badge = Instance.new("Frame")
	badge.Size = UDim2.new(0, 84, 0, 84)
	badge.AnchorPoint = Vector2.new(0.5, 0)
	badge.Position = UDim2.new(0.5, 0, 0, 52)
	badge.BackgroundColor3 = def.Color
	badge.Parent = card
	addCorner(badge, 22)
	addStroke(badge, def.AccentColor, 3.5)

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.fromScale(1, 1)
	icon.BackgroundTransparency = 1
	icon.Font = Enum.Font.FredokaOne
	icon.Text = "🐟"
	icon.TextScaled = true
	icon.Parent = badge

	local mutPrefix = if caught.Mutation ~= "Normal" then "[" .. (if currentLang == "EN" then mutDef.NameEN else mutDef.NameFR) .. "] " else ""
	local nameL = Instance.new("TextLabel")
	nameL.Size = UDim2.new(1, -20, 0, 30)
	nameL.Position = UDim2.new(0, 10, 0, 144)
	nameL.BackgroundTransparency = 1
	nameL.Font = Enum.Font.FredokaOne
	nameL.Text = mutPrefix .. (if currentLang == "EN" then def.NameEN else def.NameFR)
	nameL.TextColor3 = Color3.new(1, 1, 1)
	nameL.TextScaled = true
	nameL.Parent = card

	local details = Instance.new("TextLabel")
	details.Size = UDim2.new(1, -20, 0, 34)
	details.Position = UDim2.new(0, 10, 0, 178)
	details.BackgroundTransparency = 1
	details.Font = Enum.Font.GothamBold
	details.Text = string.format(
		"%s  •  ⚖️ %s%s\n💰 %s   •   🦪 +%d",
		Localization.GetRarity(currentLang, def.Rarity),
		FormatNumber.FormatWeight(caught.WeightKg),
		if data.IsNewRecord then "  🏆 NEW!" else "",
		FormatNumber.Abbreviate(caught.ValueCoins),
		data.PearlsEarned or 1
	)
	details.TextColor3 = rarCol
	details.TextSize = 13
	details.Parent = card

	local okBtn = Instance.new("TextButton")
	okBtn.Size = UDim2.new(0, 160, 0, 40)
	okBtn.AnchorPoint = Vector2.new(0.5, 1)
	okBtn.Position = UDim2.new(0.5, 0, 1, -14)
	okBtn.BackgroundColor3 = rarCol
	okBtn.Font = Enum.Font.FredokaOne
	okBtn.Text = t("ClosePopup")
	okBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
	okBtn.TextScaled = true
	okBtn.Parent = card
	addCorner(okBtn, 12)
	okBtn.MouseButton1Click:Connect(function()
		EffectsController.PlaySound("UIClick")
		catchOverlay.Visible = false
	end)

	card.Size = UDim2.new(0, 90, 0, 70)
	TweenService:Create(card, TweenInfo.new(0.26, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.new(0, 340, 0, 275) }):Play()
end

local function invokeAction(action: string, payload: any): any
	EffectsController.PlaySound("UIClick")
	local ok, res = pcall(function()
		return Remotes.Get().ActionRequest:InvokeServer(action, payload)
	end)
	if not ok or typeof(res) ~= "table" then
		return nil
	end
	if res.Ok then
		if res.Code == "SoldAll" and res.Data then
			EffectsController.PlaySound("SellCoins")
			UIController.ShowToast(t("ToastSoldAll") .. FormatNumber.Abbreviate(res.Data.Coins) .. " 💰", Color3.fromRGB(250, 204, 21))
		elseif res.Code == "Purchased" then
			EffectsController.PlaySound("SellCoins")
			UIController.ShowToast(t("ToastPurchased"), Color3.fromRGB(74, 222, 128))
		elseif res.Code == "BiomeUnlocked" then
			EffectsController.PlaySound("CatchMythic")
			UIController.ShowToast(t("ToastBiomeUnlocked"), Color3.fromRGB(56, 189, 248))
		elseif res.Code == "QuestClaimed" then
			EffectsController.PlaySound("SellCoins")
			UIController.ShowToast(t("ToastQuestClaimed"), Color3.fromRGB(250, 204, 21))
		elseif res.Code == "GiftClaimed" then
			EffectsController.PlaySound("SellCoins")
			UIController.ShowToast(t("ToastGiftClaimed"), Color3.fromRGB(250, 204, 21))
		elseif res.Code == "CodeRedeemed" and res.Data then
			EffectsController.PlaySound("CatchMythic")
			UIController.ShowToast("🎁 " .. (if currentLang == "EN" then res.Data.DescEN else res.Data.DescFR), Color3.fromRGB(74, 222, 128))
		end
	else
		EffectsController.PlaySound("Error")
		if res.Code == "NotEnoughCoins" then UIController.ShowToast(t("ToastNotEnoughCoins"), Color3.fromRGB(239, 68, 68))
		elseif res.Code == "NotEnoughPearls" then UIController.ShowToast(t("ToastNotEnoughPearls"), Color3.fromRGB(239, 68, 68))
		elseif res.Code == "NothingToSell" then UIController.ShowToast(t("ToastNothingToSell"), Color3.fromRGB(249, 115, 22))
		elseif res.Code == "CodeInvalid" then UIController.ShowToast(t("ToastCodeInvalid"), Color3.fromRGB(239, 68, 68))
		elseif res.Code == "CodeUsed" then UIController.ShowToast(t("ToastCodeUsed"), Color3.fromRGB(249, 115, 22))
		end
	end
	return res
end

local function finishReeling(success: boolean)
	fishingPhase = "Idle"
	isHoldingReel = false
	minigamePanel.Visible = false
	EffectsController.ClearBobber()
	castBtn.Text = t("CastBtn")
	castBtn.BackgroundColor3 = Color3.fromRGB(34, 211, 238)

	local res = invokeAction("CompleteCatch", { Success = success, IsPerfect = success and reelPerfect })
	if success and res and res.Ok and res.Data then
		showCatchPopup(res.Data)
	elseif not success then
		EffectsController.PlaySound("FishEscape")
		UIController.ShowToast(t("FishEscaped"), Color3.fromRGB(239, 68, 68))
	end
end

local function startFishingCast()
	if fishingPhase ~= "Idle" then
		return
	end
	fishingPhase = "Waiting"
	castBtn.Text = t("CastingWait")
	castBtn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)

	local res = invokeAction("StartCast", nil)
	if not res or not res.Ok or not res.Data then
		fishingPhase = "Idle"
		castBtn.Text = t("CastBtn")
		castBtn.BackgroundColor3 = Color3.fromRGB(34, 211, 238)
		return
	end

	local d = res.Data
	if typeof(d.BobberPos) == "Vector3" then
		EffectsController.ShowBobber(d.BobberPos)
	end

	task.delay(d.BiteDelay or 1.6, function()
		if fishingPhase ~= "Waiting" then
			return
		end
		EffectsController.PlaySound("BiteAlert")
		EffectsController.AddShake(0.28)
		fishingPhase = "Reeling"
		reelFishPos = 0.5
		reelFishTarget = 0.5
		reelFishTimer = 0.4
		reelBarPos = 0.5
		reelBarWidth = math.clamp(d.ControlSize or 0.28, 0.22, 0.55)
		reelSpeed = d.ReelSpeed or 1.0
		reelDifficulty = d.Difficulty or 0.35
		reelProgress = 0.30
		reelPerfect = true

		mgHintLbl.Text = t("BiteNow") .. "  —  " .. t("ReelHoldHint")
		mgBarZone.Size = UDim2.fromScale(reelBarWidth, 1)
		minigamePanel.Visible = true
	end)
end

local function createRow(parent: Instance, h: number, accent: Color3): Frame
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, -8, 0, h)
	r.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	r.BorderSizePixel = 0
	r.Parent = parent
	addCorner(r, 12)
	addStroke(r, accent, 1.8, 0.2)
	return r
end

local function makeTabs(tabs: { { Id: string, Label: string } }, activeId: string, onSelect: (string) -> ())
	modalTabBar:ClearAllChildren()
	local l = Instance.new("UIListLayout")
	l.FillDirection = Enum.FillDirection.Horizontal
	l.HorizontalAlignment = Enum.HorizontalAlignment.Center
	l.Padding = UDim.new(0, 8)
	l.Parent = modalTabBar
	for _, tb in ipairs(tabs) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(0, 180, 0, 32)
		b.BackgroundColor3 = if activeId == tb.Id then Color3.fromRGB(56, 189, 248) else Color3.fromRGB(30, 41, 59)
		b.Font = Enum.Font.FredokaOne
		b.Text = tb.Label
		b.TextColor3 = if activeId == tb.Id then Color3.fromRGB(15, 23, 42) else Color3.new(1, 1, 1)
		b.TextSize = 15
		b.Parent = modalTabBar
		addCorner(b, 10)
		b.MouseButton1Click:Connect(function()
			EffectsController.PlaySound("UIClick")
			onSelect(tb.Id)
		end)
	end
end

local function renderModal()
	if not activeModal or not state or not modalContent then return end
	for _, c in ipairs(modalContent:GetChildren()) do
		if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
	end
	modalTabBar:ClearAllChildren()

	if activeModal == "Bag" then
		modalTitle.Text = string.format("🎒 %s (%d / %d)", t("Bag"), #state.Inventory, GameConfig.MAX_INVENTORY)
		modalTabBar.Visible = false

		local sellAllBtn = Instance.new("TextButton")
		sellAllBtn.Size = UDim2.new(1, -8, 0, 42)
		sellAllBtn.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
		sellAllBtn.Font = Enum.Font.FredokaOne
		sellAllBtn.Text = t("SellAll")
		sellAllBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
		sellAllBtn.TextSize = 16
		sellAllBtn.Parent = modalContent
		addCorner(sellAllBtn, 12)
		sellAllBtn.MouseButton1Click:Connect(function()
			invokeAction("SellAllFish", nil)
		end)

		if #state.Inventory == 0 then
			local empty = Instance.new("TextLabel")
			empty.Size = UDim2.new(1, -16, 0, 80)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.FredokaOne
			empty.Text = t("BagEmpty")
			empty.TextColor3 = Color3.fromRGB(148, 163, 184)
			empty.TextSize = 17
			empty.TextWrapped = true
			empty.Parent = modalContent
		else
			for _, item in ipairs(state.Inventory) do
				local def = FishCatalog.BY_ID[item.FishId]
				if not def then continue end
				local rCol = FishCatalog.RARITY_COLORS[def.Rarity] or Color3.new(1, 1, 1)
				local mutDef = GameConfig.MUTATIONS[item.Mutation] or GameConfig.MUTATIONS.Normal
				local row = createRow(modalContent, 64, rCol)

				local mutTag = if item.Mutation ~= "Normal" then "[" .. (if currentLang == "EN" then mutDef.NameEN else mutDef.NameFR) .. "] " else ""
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(0.56, 0, 0, 26)
				lbl.Position = UDim2.new(0, 14, 0, 8)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = mutTag .. (if currentLang == "EN" then def.NameEN else def.NameFR)
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.TextSize = 15
				lbl.Parent = row

				local sub = Instance.new("TextLabel")
				sub.Size = UDim2.new(0.56, 0, 0, 20)
				sub.Position = UDim2.new(0, 14, 0, 36)
				sub.BackgroundTransparency = 1
				sub.Font = Enum.Font.GothamBold
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.Text = string.format("%s  •  %s  •  💰 %s", Localization.GetRarity(currentLang, def.Rarity), FormatNumber.FormatWeight(item.WeightKg), FormatNumber.Abbreviate(item.ValueCoins))
				sub.TextColor3 = rCol
				sub.TextSize = 12
				sub.Parent = row

				local favBtn = Instance.new("TextButton")
				favBtn.Size = UDim2.new(0, 68, 0, 34)
				favBtn.AnchorPoint = Vector2.new(1, 0.5)
				favBtn.Position = UDim2.new(1, -92, 0.5, 0)
				favBtn.BackgroundColor3 = if item.Favorite then Color3.fromRGB(250, 204, 21) else Color3.fromRGB(51, 65, 85)
				favBtn.Font = Enum.Font.FredokaOne
				favBtn.Text = if item.Favorite then t("Favorite") else t("Unfavorite")
				favBtn.TextColor3 = if item.Favorite then Color3.fromRGB(15, 23, 42) else Color3.new(1, 1, 1)
				favBtn.TextSize = 12
				favBtn.Parent = row
				addCorner(favBtn, 8)
				favBtn.MouseButton1Click:Connect(function()
					invokeAction("ToggleFavorite", item.Uid)
				end)

				local sellBtn = Instance.new("TextButton")
				sellBtn.Size = UDim2.new(0, 74, 0, 34)
				sellBtn.AnchorPoint = Vector2.new(1, 0.5)
				sellBtn.Position = UDim2.new(1, -12, 0.5, 0)
				sellBtn.BackgroundColor3 = if item.Favorite then Color3.fromRGB(71, 85, 105) else Color3.fromRGB(74, 222, 128)
				sellBtn.Font = Enum.Font.FredokaOne
				sellBtn.Text = t("SellOne")
				sellBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
				sellBtn.TextSize = 13
				sellBtn.Parent = row
				addCorner(sellBtn, 8)
				if not item.Favorite then
					sellBtn.MouseButton1Click:Connect(function()
						invokeAction("SellOneFish", item.Uid)
					end)
				end
			end
		end

	elseif activeModal == "Shop" then
		modalTitle.Text = "🎣 " .. t("Shop")
		modalTabBar.Visible = true
		makeTabs({ { Id = "Rods", Label = t("RodsTab") }, { Id = "Baits", Label = t("BaitsTab") } }, shopTab, function(id)
			shopTab = id
			renderModal()
		end)

		if shopTab == "Rods" then
			for _, rod in ipairs(Gear.RODS) do
				local owned = state.OwnedRods[rod.Id] == true
				local eq = state.EquippedRod == rod.Id
				local row = createRow(modalContent, 68, rod.AccentColor)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(0.6, 0, 0, 26)
				lbl.Position = UDim2.new(0, 14, 0, 8)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = if currentLang == "EN" then rod.NameEN else rod.NameFR
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.TextSize = 17
				lbl.Parent = row

				local sub = Instance.new("TextLabel")
				sub.Size = UDim2.new(0.6, 0, 0, 20)
				sub.Position = UDim2.new(0, 14, 0, 38)
				sub.BackgroundTransparency = 1
				sub.Font = Enum.Font.GothamBold
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.Text = string.format("🍀 ×%.2f  •  🎯 %d%% Bar  •  ⚖️ ×%.1f", rod.LuckMult, math.floor(rod.ControlSize * 100), rod.WeightBonus)
				sub.TextColor3 = rod.AccentColor
				sub.TextSize = 12
				sub.Parent = row

				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(0, 130, 0, 38)
				btn.AnchorPoint = Vector2.new(1, 0.5)
				btn.Position = UDim2.new(1, -12, 0.5, 0)
				btn.Font = Enum.Font.FredokaOne
				btn.TextSize = 14
				btn.Parent = row
				addCorner(btn, 10)
				if eq then
					btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
					btn.TextColor3 = Color3.fromRGB(15, 23, 42)
					btn.Text = "✓ " .. t("Equipped")
				elseif owned then
					btn.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
					btn.TextColor3 = Color3.fromRGB(15, 23, 42)
					btn.Text = t("Equip")
				else
					btn.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
					btn.TextColor3 = Color3.fromRGB(15, 23, 42)
					btn.Text = "💰 " .. FormatNumber.Abbreviate(rod.CostCoins)
				end
				btn.MouseButton1Click:Connect(function()
					invokeAction("BuyOrEquipRod", rod.Id)
				end)
			end
		else
			for _, bait in ipairs(Gear.BAITS) do
				local qty = state.Baits[bait.Id] or 0
				local eq = state.EquippedBait == bait.Id
				local row = createRow(modalContent, 68, bait.Color)

				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(0.54, 0, 0, 26)
				lbl.Position = UDim2.new(0, 14, 0, 8)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = string.format("%s  [×%d]", if currentLang == "EN" then bait.NameEN else bait.NameFR, qty)
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.TextSize = 16
				lbl.Parent = row

				local sub = Instance.new("TextLabel")
				sub.Size = UDim2.new(0.54, 0, 0, 20)
				sub.Position = UDim2.new(0, 14, 0, 38)
				sub.BackgroundTransparency = 1
				sub.Font = Enum.Font.GothamBold
				sub.TextXAlignment = Enum.TextXAlignment.Left
				sub.Text = string.format("🍀 +%.0f%%  •  ⚡ ×%.2f Bite", bait.LuckBonus * 100, bait.BiteSpeedMult)
				sub.TextColor3 = bait.Color
				sub.TextSize = 12
				sub.Parent = row

				if qty > 0 then
					local eqB = Instance.new("TextButton")
					eqB.Size = UDim2.new(0, 82, 0, 36)
					eqB.AnchorPoint = Vector2.new(1, 0.5)
					eqB.Position = UDim2.new(1, -114, 0.5, 0)
					eqB.BackgroundColor3 = if eq then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(56, 189, 248)
					eqB.Font = Enum.Font.FredokaOne
					eqB.Text = if eq then "✓" else t("Equip")
					eqB.TextColor3 = Color3.fromRGB(15, 23, 42)
					eqB.TextSize = 13
					eqB.Parent = row
					addCorner(eqB, 8)
					eqB.MouseButton1Click:Connect(function()
						invokeAction("EquipBait", bait.Id)
					end)
				end

				local buyB = Instance.new("TextButton")
				buyB.Size = UDim2.new(0, 96, 0, 36)
				buyB.AnchorPoint = Vector2.new(1, 0.5)
				buyB.Position = UDim2.new(1, -12, 0.5, 0)
				buyB.BackgroundColor3 = Color3.fromRGB(168, 85, 247)
				buyB.Font = Enum.Font.FredokaOne
				buyB.Text = "🦪 " .. tostring(bait.CostPearls)
				buyB.TextColor3 = Color3.new(1, 1, 1)
				buyB.TextSize = 14
				buyB.Parent = row
				addCorner(buyB, 8)
				buyB.MouseButton1Click:Connect(function()
					invokeAction("BuyBait", bait.Id)
				end)
			end
		end

	elseif activeModal == "Biomes" then
		modalTitle.Text = "🏝️ " .. t("Biomes")
		modalTabBar.Visible = false
		for _, b in ipairs(GameConfig.BIOMES) do
			local unlocked = state.UnlockedBiomes[b.Id] == true
			local row = createRow(modalContent, 68, b.AccentColor)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.6, 0, 0, 28)
			lbl.Position = UDim2.new(0, 14, 0, 8)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = string.format("#%d  %s", b.Order, if currentLang == "EN" then b.NameEN else b.NameFR)
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.TextSize = 18
			lbl.Parent = row

			local sub = Instance.new("TextLabel")
			sub.Size = UDim2.new(0.6, 0, 0, 20)
			sub.Position = UDim2.new(0, 14, 0, 40)
			sub.BackgroundTransparency = 1
			sub.Font = Enum.Font.GothamBold
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.Text = if unlocked then "✅ " .. t("Unlocked") else "🔒 💰 " .. FormatNumber.Abbreviate(b.UnlockCost)
			sub.TextColor3 = b.AccentColor
			sub.TextSize = 13
			sub.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 126, 0, 38)
			btn.AnchorPoint = Vector2.new(1, 0.5)
			btn.Position = UDim2.new(1, -12, 0.5, 0)
			btn.Font = Enum.Font.FredokaOne
			btn.TextSize = 15
			btn.Parent = row
			addCorner(btn, 10)
			if unlocked then
				btn.BackgroundColor3 = Color3.fromRGB(56, 189, 248)
				btn.TextColor3 = Color3.fromRGB(15, 23, 42)
				btn.Text = t("Teleport")
				btn.MouseButton1Click:Connect(function()
					invokeAction("TeleportBiome", b.Id)
					UIController.CloseModal()
				end)
			else
				btn.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
				btn.TextColor3 = Color3.fromRGB(15, 23, 42)
				btn.Text = t("Unlock")
				btn.MouseButton1Click:Connect(function()
					invokeAction("UnlockBiome", b.Id)
				end)
			end
		end

	elseif activeModal == "Bestiary" then
		modalTitle.Text = string.format("📖 %s (%d / %d)", t("Bestiary"), state.BestiaryCount or 0, #FishCatalog.LIST)
		modalTabBar.Visible = false

		local bonusRow = createRow(modalContent, 46, Color3.fromRGB(56, 189, 248))
		local bl = Instance.new("TextLabel")
		bl.Size = UDim2.fromScale(1, 1)
		bl.BackgroundTransparency = 1
		bl.Font = Enum.Font.FredokaOne
		bl.Text = string.format("✨ %s : +%d%% 💰", t("BestiaryBonus"), math.floor((state.BestiaryValueBonus or 0) * 100))
		bl.TextColor3 = Color3.fromRGB(56, 189, 248)
		bl.TextSize = 16
		bl.Parent = bonusRow

		for _, f in ipairs(FishCatalog.LIST) do
			local rec = if state.Bestiary then state.Bestiary[f.Id] else nil
			local seen = typeof(rec) == "number" and rec > 0
			local rCol = FishCatalog.RARITY_COLORS[f.Rarity] or Color3.new(1, 1, 1)
			local row = createRow(modalContent, 52, if seen then rCol else Color3.fromRGB(51, 65, 85))

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.6, 0, 1, 0)
			lbl.Position = UDim2.new(0, 14, 0, 0)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = if seen then (if currentLang == "EN" then f.NameEN else f.NameFR) else t("Undiscovered")
			lbl.TextColor3 = if seen then Color3.new(1, 1, 1) else Color3.fromRGB(100, 116, 139)
			lbl.TextSize = 15
			lbl.Parent = row

			local recL = Instance.new("TextLabel")
			recL.Size = UDim2.new(0.34, 0, 1, 0)
			recL.AnchorPoint = Vector2.new(1, 0)
			recL.Position = UDim2.new(1, -12, 0, 0)
			recL.BackgroundTransparency = 1
			recL.Font = Enum.Font.GothamBold
			recL.TextXAlignment = Enum.TextXAlignment.Right
			recL.Text = if seen then string.format("%s • %s", Localization.GetRarity(currentLang, f.Rarity), FormatNumber.FormatWeight(rec)) else Localization.GetRarity(currentLang, f.Rarity)
			recL.TextColor3 = rCol
			recL.TextSize = 12
			recL.Parent = row
		end

	elseif activeModal == "Quests" then
		modalTitle.Text = "🎯 " .. t("Quests")
		modalTabBar.Visible = false
		for _, q in ipairs(GameConfig.QUESTS) do
			local claimed = state.ClaimedQuests[q.Id] == true
			local prog = 0
			if q.StatKey == "TotalCaught" then prog = state.TotalCaught or 0
			elseif q.StatKey == "PerfectCatches" then prog = state.PerfectCatches or 0
			elseif q.StatKey == "TotalSold" then prog = state.TotalSold or 0
			elseif q.StatKey == "BiomesUnlockedCount" then prog = state.BiomesUnlockedCount or 1
			elseif q.StatKey == "BestiaryCount" then prog = state.BestiaryCount or 0
			end
			local done = prog >= q.Target
			local row = createRow(modalContent, 64, if done and not claimed then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(56, 189, 248))

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.62, 0, 0, 26)
			lbl.Position = UDim2.new(0, 14, 0, 8)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = if currentLang == "EN" then q.TitleEN else q.TitleFR
			lbl.TextColor3 = Color3.new(1, 1, 1)
			lbl.TextSize = 16
			lbl.Parent = row

			local sub = Instance.new("TextLabel")
			sub.Size = UDim2.new(0.62, 0, 0, 20)
			sub.Position = UDim2.new(0, 14, 0, 36)
			sub.BackgroundTransparency = 1
			sub.Font = Enum.Font.GothamBold
			sub.TextXAlignment = Enum.TextXAlignment.Left
			sub.Text = string.format("%d/%d  •  💰+%s  🦪+%d", math.min(prog, q.Target), q.Target, FormatNumber.Abbreviate(q.RewardCoins), q.RewardPearls)
			sub.TextColor3 = Color3.fromRGB(250, 204, 21)
			sub.TextSize = 12
			sub.Parent = row

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 118, 0, 36)
			btn.AnchorPoint = Vector2.new(1, 0.5)
			btn.Position = UDim2.new(1, -12, 0.5, 0)
			btn.Font = Enum.Font.FredokaOne
			btn.TextSize = 14
			btn.Parent = row
			addCorner(btn, 10)
			if claimed then
				btn.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
				btn.TextColor3 = Color3.fromRGB(203, 213, 225)
				btn.Text = t("Claimed")
			elseif done then
				btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
				btn.TextColor3 = Color3.fromRGB(15, 23, 42)
				btn.Text = t("Claim")
				btn.MouseButton1Click:Connect(function() invokeAction("ClaimQuest", q.Id) end)
			else
				btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
				btn.TextColor3 = Color3.fromRGB(148, 163, 184)
				btn.Text = string.format("%d%%", math.floor((prog / math.max(1, q.Target)) * 100))
			end
		end

	elseif activeModal == "Gifts" then
		modalTitle.Text = "🎁 " .. t("Gifts")
		modalTabBar.Visible = true
		makeTabs({ { Id = "Session", Label = t("GiftsTab") }, { Id = "Codes", Label = t("CodesTab") } }, giftsTab, function(id)
			giftsTab = id
			renderModal()
		end)
		if giftsTab == "Session" then
			local elapsed = sessionBase + math.floor(os.clock() - stateAnchor)
			for _, g in ipairs(GameConfig.PLAYTIME_GIFTS) do
				local claimed = state.ClaimedGiftsSession[g.Id] == true
				local ready = (not claimed) and (elapsed >= g.RequiredSeconds)
				local row = createRow(modalContent, 64, if ready then Color3.fromRGB(74, 222, 128) else Color3.fromRGB(168, 85, 247))
				local lbl = Instance.new("TextLabel")
				lbl.Size = UDim2.new(0.6, 0, 1, 0)
				lbl.Position = UDim2.new(0, 14, 0, 0)
				lbl.BackgroundTransparency = 1
				lbl.Font = Enum.Font.FredokaOne
				lbl.TextXAlignment = Enum.TextXAlignment.Left
				lbl.Text = string.format("🎁 #%d (%s)  •  💰+%s 🦪+%d", g.Index, if currentLang == "EN" then g.LabelEN else g.LabelFR, FormatNumber.Abbreviate(g.RewardCoins), g.RewardPearls)
				lbl.TextColor3 = Color3.new(1, 1, 1)
				lbl.TextSize = 14
				lbl.Parent = row

				local btn = Instance.new("TextButton")
				btn.Size = UDim2.new(0, 122, 0, 36)
				btn.AnchorPoint = Vector2.new(1, 0.5)
				btn.Position = UDim2.new(1, -12, 0.5, 0)
				btn.Font = Enum.Font.FredokaOne
				btn.TextSize = 14
				btn.Parent = row
				addCorner(btn, 10)
				if claimed then
					btn.BackgroundColor3 = Color3.fromRGB(71, 85, 105)
					btn.TextColor3 = Color3.fromRGB(203, 213, 225)
					btn.Text = t("Claimed")
				elseif ready then
					btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
					btn.TextColor3 = Color3.fromRGB(15, 23, 42)
					btn.Text = t("Claim")
					btn.MouseButton1Click:Connect(function() invokeAction("ClaimGift", g.Id) end)
				else
					btn.BackgroundColor3 = Color3.fromRGB(51, 65, 85)
					btn.TextColor3 = Color3.fromRGB(148, 163, 184)
					btn.Text = "⏱ " .. FormatNumber.FormatTime(g.RequiredSeconds - elapsed)
				end
			end
		else
			local card = createRow(modalContent, 170, Color3.fromRGB(56, 189, 248))
			local box = Instance.new("TextBox")
			box.Size = UDim2.new(1, -28, 0, 44)
			box.Position = UDim2.new(0, 14, 0, 16)
			box.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
			box.Font = Enum.Font.FredokaOne
			box.PlaceholderText = t("CodePlaceholder")
			box.Text = ""
			box.TextColor3 = Color3.new(1, 1, 1)
			box.TextSize = 16
			box.ClearTextOnFocus = false
			box.Parent = card
			addCorner(box, 10)
			addStroke(box, Color3.fromRGB(56, 189, 248), 2)

			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(0, 190, 0, 42)
			btn.AnchorPoint = Vector2.new(0.5, 0)
			btn.Position = UDim2.new(0.5, 0, 0, 72)
			btn.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
			btn.Font = Enum.Font.FredokaOne
			btn.Text = "🔑 " .. t("CodeRedeem")
			btn.TextColor3 = Color3.fromRGB(15, 23, 42)
			btn.TextSize = 17
			btn.Parent = card
			addCorner(btn, 10)
			btn.MouseButton1Click:Connect(function()
				if box.Text ~= "" then
					invokeAction("RedeemCode", box.Text)
					box.Text = ""
				end
			end)

			local hint = Instance.new("TextLabel")
			hint.Size = UDim2.new(1, -20, 0, 32)
			hint.Position = UDim2.new(0, 10, 1, -40)
			hint.BackgroundTransparency = 1
			hint.Font = Enum.Font.GothamBold
			hint.TextWrapped = true
			hint.Text = t("CodeHint")
			hint.TextColor3 = Color3.fromRGB(250, 204, 21)
			hint.TextSize = 12
			hint.Parent = card
		end
	end
end

function UIController.OpenModal(name: string)
	if activeModal == name then
		UIController.CloseModal()
		return
	end
	activeModal = name
	modalBackdrop.Visible = true
	renderModal()
end

function UIController.CloseModal()
	activeModal = nil
	if modalBackdrop then modalBackdrop.Visible = false end
end

local function refreshHUD()
	if not screenGui or not state then return end
	currentLang = if state.Language == "EN" then "EN" else "FR"
	coinsLbl.Text = "💰 " .. FormatNumber.Abbreviate(state.Coins or 0)
	pearlsLbl.Text = "🦪 " .. FormatNumber.Abbreviate(state.Pearls or 0)
	local bDef = GameConfig.BIOMES_BY_ID[state.CurrentBiome or "sunlit_pier"] or GameConfig.BIOMES[1]
	biomeLbl.Text = "🏝️ " .. (if currentLang == "EN" then bDef.NameEN else bDef.NameFR)
	langBtn.Text = if currentLang == "FR" then "🇫🇷 FR" else "🇬🇧 EN"
	muteBtn.Text = if EffectsController.IsMuted() then "🔇" else "🔊"

	if dockButtons.Bag then dockButtons.Bag.Text = string.format("🎒 %s (%d)", t("Bag"), #state.Inventory) end
	if dockButtons.Shop then dockButtons.Shop.Text = "🎣 " .. t("Shop") end
	if dockButtons.Biomes then dockButtons.Biomes.Text = "🏝️ " .. t("Biomes") end
	if dockButtons.Bestiary then dockButtons.Bestiary.Text = "📖 " .. t("Bestiary") end
	if dockButtons.Quests then dockButtons.Quests.Text = "🎯 " .. t("Quests") end
	if dockButtons.Gifts then dockButtons.Gifts.Text = "🎁 " .. t("Gifts") end

	if fishingPhase == "Idle" then
		castBtn.Text = t("CastBtn")
	end

	local eqBait = state.EquippedBait or ""
	if eqBait ~= "" and Gear.BAITS_BY_ID[eqBait] then
		local bd = Gear.BAITS_BY_ID[eqBait]
		baitInfoLbl.Text = string.format("🪱 %s (×%d)", if currentLang == "EN" then bd.NameEN else bd.NameFR, state.Baits[eqBait] or 0)
	else
		baitInfoLbl.Text = "🪱 " .. t("BaitNone")
	end

	if activeModal then renderModal() end
end

function UIController.UpdateState(newState: any)
	state = newState
	stateAnchor = os.clock()
	sessionBase = newState.SessionElapsed or 0
	refreshHUD()
end

function UIController.UpdateWeather(w: any)
	weather = w
	if not weatherBanner or not weatherLbl or typeof(w) ~= "table" then return end
	local wDef = GameConfig.WEATHERS_BY_ID[w.Id] or GameConfig.WEATHERS[1]
	weatherBanner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	local name = if currentLang == "EN" then w.NameEN else w.NameFR
	weatherLbl.Text = string.format("%s %s  (%s)", w.Icon or "☀️", name or "", FormatNumber.FormatTime(w.Remaining or 0))
	weatherLbl.TextColor3 = wDef.BannerColor
end

local function makePill(parent: Instance, color: Color3, w: number): TextLabel
	local p = Instance.new("Frame")
	p.Size = UDim2.new(0, w, 0, 38)
	p.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	p.BackgroundTransparency = 0.1
	p.Parent = parent
	addCorner(p, 12)
	addStroke(p, color, 2)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -12, 1, 0)
	l.Position = UDim2.new(0, 6, 0, 0)
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.Text = "..."
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Parent = p
	return l
end

function UIController.Init()
	local old = playerGui:FindFirstChild("TideBoundHUD")
	if old then old:Destroy() end

	screenGui = Instance.new("ScreenGui")
	screenGui.Name = "TideBoundHUD"
	screenGui.ResetOnSpawn = false
	screenGui.Parent = playerGui

	-- === TOP BAR ===
	local topBar = Instance.new("Frame")
	topBar.Size = UDim2.new(1, -24, 0, 44)
	topBar.Position = UDim2.new(0, 12, 0, 10)
	topBar.BackgroundTransparency = 1
	topBar.Parent = screenGui
	local tl = Instance.new("UIListLayout")
	tl.FillDirection = Enum.FillDirection.Horizontal
	tl.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tl.VerticalAlignment = Enum.VerticalAlignment.Center
	tl.Padding = UDim.new(0, 8)
	tl.Parent = topBar

	coinsLbl = makePill(topBar, Color3.fromRGB(250, 204, 21), 130)
	pearlsLbl = makePill(topBar, Color3.fromRGB(192, 132, 252), 118)
	biomeLbl = makePill(topBar, Color3.fromRGB(34, 211, 238), 185)

	langBtn = Instance.new("TextButton")
	langBtn.Size = UDim2.new(0, 74, 0, 38)
	langBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	langBtn.Font = Enum.Font.FredokaOne
	langBtn.Text = "🇫🇷 FR"
	langBtn.TextColor3 = Color3.new(1, 1, 1)
	langBtn.TextSize = 14
	langBtn.Parent = topBar
	addCorner(langBtn, 12)
	addStroke(langBtn, Color3.fromRGB(148, 163, 184), 2)
	langBtn.MouseButton1Click:Connect(function()
		invokeAction("SetLanguage", if currentLang == "FR" then "EN" else "FR")
	end)

	muteBtn = Instance.new("TextButton")
	muteBtn.Size = UDim2.new(0, 42, 0, 38)
	muteBtn.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	muteBtn.Font = Enum.Font.FredokaOne
	muteBtn.Text = "🔊"
	muteBtn.TextColor3 = Color3.new(1, 1, 1)
	muteBtn.TextSize = 18
	muteBtn.Parent = topBar
	addCorner(muteBtn, 12)
	addStroke(muteBtn, Color3.fromRGB(148, 163, 184), 2)
	muteBtn.MouseButton1Click:Connect(function()
		EffectsController.SetMuted(not EffectsController.IsMuted())
		muteBtn.Text = if EffectsController.IsMuted() then "🔇" else "🔊"
	end)

	-- === BANNIÈRE MÉTÉO DYNAMIQUE ===
	weatherBanner = Instance.new("Frame")
	weatherBanner.Size = UDim2.new(0, 360, 0, 30)
	weatherBanner.AnchorPoint = Vector2.new(0.5, 0)
	weatherBanner.Position = UDim2.new(0.5, 0, 0, 58)
	weatherBanner.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	weatherBanner.BackgroundTransparency = 0.14
	weatherBanner.Parent = screenGui
	addCorner(weatherBanner, 10)
	addStroke(weatherBanner, Color3.fromRGB(56, 189, 248), 1.8)

	weatherLbl = Instance.new("TextLabel")
	weatherLbl.Size = UDim2.new(1, -14, 1, 0)
	weatherLbl.Position = UDim2.new(0, 7, 0, 0)
	weatherLbl.BackgroundTransparency = 1
	weatherLbl.Font = Enum.Font.GothamBold
	weatherLbl.Text = "☀️ Sunny Skies"
	weatherLbl.TextColor3 = Color3.fromRGB(56, 189, 248)
	weatherLbl.TextScaled = true
	weatherLbl.Parent = weatherBanner

	-- === LEFT DOCK ===
	local leftDock = Instance.new("Frame")
	leftDock.Size = UDim2.new(0, 134, 0, 315)
	leftDock.AnchorPoint = Vector2.new(0, 0.5)
	leftDock.Position = UDim2.new(0, 12, 0.5, 10)
	leftDock.BackgroundTransparency = 1
	leftDock.Parent = screenGui
	local dl = Instance.new("UIListLayout")
	dl.Padding = UDim.new(0, 7)
	dl.Parent = leftDock

	for _, d in ipairs({
		{ Id = "Bag", Col = Color3.fromRGB(250, 204, 21), Lbl = "🎒 Sac" },
		{ Id = "Shop", Col = Color3.fromRGB(56, 189, 248), Lbl = "🎣 Boutique" },
		{ Id = "Biomes", Col = Color3.fromRGB(45, 212, 191), Lbl = "🏝️ Îles" },
		{ Id = "Bestiary", Col = Color3.fromRGB(168, 85, 247), Lbl = "📖 Bestiaire" },
		{ Id = "Quests", Col = Color3.fromRGB(74, 222, 128), Lbl = "🎯 Quêtes" },
		{ Id = "Gifts", Col = Color3.fromRGB(244, 114, 182), Lbl = "🎁 Cadeaux" },
	}) do
		local b = Instance.new("TextButton")
		b.Size = UDim2.new(1, 0, 0, 42)
		b.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
		b.Font = Enum.Font.FredokaOne
		b.Text = d.Lbl
		b.TextColor3 = Color3.new(1, 1, 1)
		b.TextSize = 14
		b.Parent = leftDock
		addCorner(b, 12)
		addStroke(b, d.Col, 2.2)
		b.MouseButton1Click:Connect(function()
			EffectsController.PlaySound("UIClick")
			UIController.OpenModal(d.Id)
		end)
		dockButtons[d.Id] = b
	end

	-- === ZONE DE PÊCHE BASSE (CAST + APPÂT) ===
	baitInfoLbl = Instance.new("TextLabel")
	baitInfoLbl.Size = UDim2.new(0, 260, 0, 22)
	baitInfoLbl.AnchorPoint = Vector2.new(0.5, 1)
	baitInfoLbl.Position = UDim2.new(0.5, 0, 1, -72)
	baitInfoLbl.BackgroundTransparency = 1
	baitInfoLbl.Font = Enum.Font.GothamBold
	baitInfoLbl.Text = "🪱 ..."
	baitInfoLbl.TextColor3 = Color3.fromRGB(224, 242, 254)
	baitInfoLbl.TextStrokeTransparency = 0.25
	baitInfoLbl.TextSize = 14
	baitInfoLbl.Parent = screenGui

	castBtn = Instance.new("TextButton")
	castBtn.Size = UDim2.new(0, 260, 0, 52)
	castBtn.AnchorPoint = Vector2.new(0.5, 1)
	castBtn.Position = UDim2.new(0.5, 0, 1, -14)
	castBtn.BackgroundColor3 = Color3.fromRGB(34, 211, 238)
	castBtn.Font = Enum.Font.FredokaOne
	castBtn.Text = "🎣 LANCER LA LIGNE"
	castBtn.TextColor3 = Color3.fromRGB(15, 23, 42)
	castBtn.TextSize = 20
	castBtn.Parent = screenGui
	addCorner(castBtn, 16)
	addStroke(castBtn, Color3.new(1, 1, 1), 2.5)
	castBtn.MouseButton1Click:Connect(function()
		startFishingCast()
	end)

	-- === MINI-JEU BARRE DE TENSION (FISCH-STYLE) ===
	minigamePanel = Instance.new("Frame")
	minigamePanel.Name = "FishingMinigame"
	minigamePanel.Size = UDim2.new(0, 440, 0, 114)
	minigamePanel.AnchorPoint = Vector2.new(0.5, 1)
	minigamePanel.Position = UDim2.new(0.5, 0, 1, -104)
	minigamePanel.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	minigamePanel.Visible = false
	minigamePanel.ZIndex = 14
	minigamePanel.Parent = screenGui
	addCorner(minigamePanel, 16)
	addStroke(minigamePanel, Color3.fromRGB(34, 211, 238), 3)

	mgHintLbl = Instance.new("TextLabel")
	mgHintLbl.Size = UDim2.new(1, -20, 0, 24)
	mgHintLbl.Position = UDim2.new(0, 10, 0, 8)
	mgHintLbl.BackgroundTransparency = 1
	mgHintLbl.Font = Enum.Font.FredokaOne
	mgHintLbl.Text = t("ReelHoldHint")
	mgHintLbl.TextColor3 = Color3.fromRGB(250, 204, 21)
	mgHintLbl.TextScaled = true
	mgHintLbl.ZIndex = 15
	mgHintLbl.Parent = minigamePanel

	local track = Instance.new("Frame")
	track.Size = UDim2.new(1, -28, 0, 34)
	track.Position = UDim2.new(0, 14, 0, 38)
	track.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	track.ClipsDescendants = true
	track.ZIndex = 15
	track.Parent = minigamePanel
	addCorner(track, 10)

	mgBarZone = Instance.new("Frame")
	mgBarZone.Size = UDim2.fromScale(0.28, 1)
	mgBarZone.AnchorPoint = Vector2.new(0.5, 0.5)
	mgBarZone.Position = UDim2.fromScale(0.5, 0.5)
	mgBarZone.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
	mgBarZone.BackgroundTransparency = 0.25
	mgBarZone.ZIndex = 16
	mgBarZone.Parent = track
	addCorner(mgBarZone, 8)

	mgFishDot = Instance.new("Frame")
	mgFishDot.Size = UDim2.new(0, 22, 0, 28)
	mgFishDot.AnchorPoint = Vector2.new(0.5, 0.5)
	mgFishDot.Position = UDim2.fromScale(0.5, 0.5)
	mgFishDot.BackgroundColor3 = Color3.fromRGB(250, 204, 21)
	mgFishDot.ZIndex = 17
	mgFishDot.Parent = track
	addCorner(mgFishDot, 8)

	local progBg = Instance.new("Frame")
	progBg.Size = UDim2.new(1, -28, 0, 18)
	progBg.Position = UDim2.new(0, 14, 0, 82)
	progBg.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
	progBg.ZIndex = 15
	progBg.Parent = minigamePanel
	addCorner(progBg, 8)

	mgProgFill = Instance.new("Frame")
	mgProgFill.Size = UDim2.fromScale(0.3, 1)
	mgProgFill.BackgroundColor3 = Color3.fromRGB(34, 211, 238)
	mgProgFill.ZIndex = 16
	mgProgFill.Parent = progBg
	addCorner(mgProgFill, 8)

	-- === MODAL UNIFIÉ ===
	modalBackdrop = Instance.new("Frame")
	modalBackdrop.Size = UDim2.fromScale(1, 1)
	modalBackdrop.BackgroundColor3 = Color3.fromRGB(2, 6, 23)
	modalBackdrop.BackgroundTransparency = 0.45
	modalBackdrop.Visible = false
	modalBackdrop.ZIndex = 10
	modalBackdrop.Parent = screenGui

	local win = Instance.new("Frame")
	win.Size = UDim2.new(0, 520, 0, 420)
	win.AnchorPoint = Vector2.new(0.5, 0.5)
	win.Position = UDim2.fromScale(0.5, 0.5)
	win.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
	win.ZIndex = 11
	win.Parent = modalBackdrop
	addCorner(win, 20)
	addStroke(win, Color3.fromRGB(34, 211, 238), 3)

	modalTitle = Instance.new("TextLabel")
	modalTitle.Size = UDim2.new(1, -70, 0, 42)
	modalTitle.Position = UDim2.new(0, 16, 0, 10)
	modalTitle.BackgroundTransparency = 1
	modalTitle.Font = Enum.Font.FredokaOne
	modalTitle.TextXAlignment = Enum.TextXAlignment.Left
	modalTitle.Text = "Modal"
	modalTitle.TextColor3 = Color3.new(1, 1, 1)
	modalTitle.TextSize = 24
	modalTitle.ZIndex = 12
	modalTitle.Parent = win

	local closeM = Instance.new("TextButton")
	closeM.Size = UDim2.new(0, 36, 0, 36)
	closeM.AnchorPoint = Vector2.new(1, 0)
	closeM.Position = UDim2.new(1, -12, 0, 12)
	closeM.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
	closeM.Font = Enum.Font.FredokaOne
	closeM.Text = "✕"
	closeM.TextColor3 = Color3.new(1, 1, 1)
	closeM.TextSize = 18
	closeM.ZIndex = 12
	closeM.Parent = win
	addCorner(closeM, 10)
	closeM.MouseButton1Click:Connect(UIController.CloseModal)

	modalTabBar = Instance.new("Frame")
	modalTabBar.Size = UDim2.new(1, -24, 0, 36)
	modalTabBar.Position = UDim2.new(0, 12, 0, 56)
	modalTabBar.BackgroundTransparency = 1
	modalTabBar.ZIndex = 12
	modalTabBar.Parent = win

	modalContent = Instance.new("ScrollingFrame")
	modalContent.Size = UDim2.new(1, -24, 1, -108)
	modalContent.Position = UDim2.new(0, 12, 0, 96)
	modalContent.BackgroundTransparency = 1
	modalContent.BorderSizePixel = 0
	modalContent.ScrollBarThickness = 6
	modalContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
	modalContent.CanvasSize = UDim2.new(0, 0, 0, 0)
	modalContent.ZIndex = 12
	modalContent.Parent = win
	local ml = Instance.new("UIListLayout")
	ml.Padding = UDim.new(0, 8)
	ml.Parent = modalContent

	catchOverlay = Instance.new("Frame")
	catchOverlay.Size = UDim2.fromScale(1, 1)
	catchOverlay.BackgroundColor3 = Color3.fromRGB(2, 6, 23)
	catchOverlay.BackgroundTransparency = 0.38
	catchOverlay.Visible = false
	catchOverlay.ZIndex = 20
	catchOverlay.Parent = screenGui

	toastContainer = Instance.new("Frame")
	toastContainer.Size = UDim2.new(0, 400, 0, 150)
	toastContainer.AnchorPoint = Vector2.new(0.5, 0)
	toastContainer.Position = UDim2.new(0.5, 0, 0, 94)
	toastContainer.BackgroundTransparency = 1
	toastContainer.ZIndex = 25
	toastContainer.Parent = screenGui
	local tLay = Instance.new("UIListLayout")
	tLay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	tLay.Padding = UDim.new(0, 6)
	tLay.Parent = toastContainer

	-- Contrôles du mini-jeu (Clic, Toucher, Espace)
	UserInputService.InputBegan:Connect(function(input: InputObject, gp: boolean)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
		then
			if fishingPhase == "Reeling" then
				isHoldingReel = true
			elseif not gp and input.KeyCode == Enum.KeyCode.Space and fishingPhase == "Idle" then
				startFishingCast()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
			or input.KeyCode == Enum.KeyCode.Space
		then
			isHoldingReel = false
		end
	end)

	-- Simulation 60 FPS du mini-jeu de barre de tension
	RunService.RenderStepped:Connect(function(dt: number)
		if fishingPhase ~= "Reeling" then
			return
		end

		-- Déplacement du poisson selon la difficulté
		reelFishTimer -= dt
		if reelFishTimer <= 0 then
			reelFishTimer = math.max(0.28, 1.05 - reelDifficulty * 0.65)
			local maxJump = 0.25 + reelDifficulty * 0.55
			reelFishTarget = math.clamp(reelFishPos + (math.random() * 2 - 1) * maxJump, 0.06, 0.94)
		end
		local fishSpeed = 0.35 + reelDifficulty * 0.85
		local diff = reelFishTarget - reelFishPos
		reelFishPos += math.clamp(diff, -fishSpeed * dt, fishSpeed * dt)

		-- Déplacement de la barre verte contrôlée par le joueur
		local barMoveSpeed = 0.78
		if isHoldingReel then
			reelBarPos += barMoveSpeed * dt
		else
			reelBarPos -= barMoveSpeed * 0.82 * dt
		end
		local halfW = reelBarWidth * 0.5
		reelBarPos = math.clamp(reelBarPos, halfW, 1 - halfW)

		local inside = math.abs(reelFishPos - reelBarPos) <= (halfW + 0.025)
		if inside then
			reelProgress += (0.28 * reelSpeed) * dt
			mgBarZone.BackgroundColor3 = Color3.fromRGB(74, 222, 128)
		else
			reelProgress -= (0.16 + reelDifficulty * 0.14) * dt
			reelPerfect = false
			mgBarZone.BackgroundColor3 = Color3.fromRGB(249, 115, 22)
		end

		mgBarZone.Position = UDim2.fromScale(reelBarPos, 0.5)
		mgFishDot.Position = UDim2.fromScale(reelFishPos, 0.5)
		mgProgFill.Size = UDim2.fromScale(math.clamp(reelProgress, 0, 1), 1)

		if reelProgress >= 1.0 then
			finishReeling(true)
		elseif reelProgress <= 0 then
			finishReeling(false)
		end
	end)
end

return UIController
