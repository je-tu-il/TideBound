--!strict
-- StarterPlayerScripts/UI/BagPanel.luau
-- Panneau regroupe Sac / Marchand :
-- Onglet 1 : Sac (vendre tout, favoris, vente auto communs, exposer a l'aquarium)
-- Onglet 2 : Aquarium (6 emplacements 3D, revenus/h et hors ligne plafonnes a 4h)
-- Onglet 3 : Commandes du marchand (2 commandes renouvelees toutes les 10 minutes)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FishCatalog = require(ConfigFolder:WaitForChild("FishCatalog"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))
local Localization = require(ConfigFolder:WaitForChild("Localization"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local ProgressionLogic = require(ModulesFolder:WaitForChild("ProgressionLogic"))
local Components = require(script.Parent:WaitForChild("Components"))

local BagPanel = {}

local function renderBagTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local inventory = if typeof(state.Inventory) == "table" then state.Inventory else {}
	local aquarium = if typeof(state.Aquarium) == "table" then state.Aquarium else {}
	local aqHasRoom = #aquarium < GameConfig.AQUARIUM.MaxSlots

	local sellableTotal = 0
	local sellableCount = 0
	for _, item in ipairs(inventory) do
		if not item.Favorite then
			sellableTotal += (item.ValueCoins or 0)
			sellableCount += 1
		end
	end

	local summaryCard = Components.CreateItemCard(content, 68, Components.COLORS.GoldBot)

	local summaryTitle = Instance.new("TextLabel")
	summaryTitle.Size = UDim2.new(0.50, 0, 0, 26)
	summaryTitle.Position = UDim2.new(0, 22, 0, 8)
	summaryTitle.BackgroundTransparency = 1
	summaryTitle.Font = Enum.Font.FredokaOne
	summaryTitle.TextXAlignment = Enum.TextXAlignment.Left
	summaryTitle.Text = string.format("Poissons à vendre : %d", sellableCount)
	summaryTitle.TextColor3 = Components.COLORS.TextDark
	summaryTitle.TextScaled = true
	summaryTitle.Parent = summaryCard

	local summarySub = Instance.new("TextLabel")
	summarySub.Size = UDim2.new(0.50, 0, 0, 20)
	summarySub.Position = UDim2.new(0, 22, 0, 38)
	summarySub.BackgroundTransparency = 1
	summarySub.Font = Enum.Font.FredokaOne
	summarySub.TextXAlignment = Enum.TextXAlignment.Left
	summarySub.Text = "Valeur : " .. FormatNumber.Abbreviate(sellableTotal) .. " Pièces"
	summarySub.TextColor3 = Components.COLORS.TextMuted
	summarySub.TextScaled = true
	summarySub.Parent = summaryCard

	local sellAllText = if sellableCount > 0
		then "Tout vendre (+" .. FormatNumber.Abbreviate(sellableTotal) .. ")"
		else "Rien à vendre"
	Components.CreateActionButton(
		summaryCard,
		sellAllText,
		if sellableCount > 0 then "Buy" else "Disabled",
		UDim2.new(0.42, 0, 0, 44),
		UDim2.new(1, -12, 0.5, 0),
		Vector2.new(1, 0.5),
		function()
			if sellableCount > 0 then
				onAction("SellAllFish", nil)
			end
		end
	)

	-- Option Vente Auto Communs si le talent de Perle est debloque
	if state.Talents and (state.Talents.auto_sell_common or 0) >= 1 then
		local autoCard = Components.CreateItemCard(content, 48, Components.COLORS.BlueBot)
		local autoLbl = Instance.new("TextLabel")
		autoLbl.Size = UDim2.new(0.62, 0, 0, 28)
		autoLbl.Position = UDim2.new(0, 22, 0.5, 0)
		autoLbl.AnchorPoint = Vector2.new(0, 0.5)
		autoLbl.BackgroundTransparency = 1
		autoLbl.Font = Enum.Font.FredokaOne
		autoLbl.TextXAlignment = Enum.TextXAlignment.Left
		autoLbl.Text = "Vente auto des Communs normaux"
		autoLbl.TextColor3 = Components.COLORS.TextDark
		autoLbl.TextScaled = true
		autoLbl.Parent = autoCard

		local enabled = state.AutoSellCommonEnabled == true
		Components.CreateActionButton(
			autoCard,
			if enabled then "ACTIF" else "INACTIF",
			if enabled then "Buy" else "Disabled",
			UDim2.new(0.28, 0, 0, 34),
			UDim2.new(1, -12, 0.5, 0),
			Vector2.new(1, 0.5),
			function()
				onAction("ToggleAutoSellCommon", nil)
			end
		)
	end

	if #inventory == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -24, 0, 80)
		empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.FredokaOne
		empty.Text = Localization.Get("FR", "BagEmpty")
		empty.TextColor3 = Components.COLORS.TextMuted
		empty.TextSize = 18
		empty.TextWrapped = true
		empty.Parent = content
		return
	end

	for _, item in ipairs(inventory) do
		local def = FishCatalog.BY_ID[item.FishId]
		if not def then
			continue
		end
		local mutId = if typeof(item.Mutation) == "string" then item.Mutation else "Normal"
		local mutDef = GameConfig.MUTATIONS_BY_ID[mutId]
		local rarCol = FishCatalog.RARITY_COLORS[def.Rarity] or Components.COLORS.BlueBot
		local barCol = if mutId ~= "Normal" and mutDef then mutDef.Color else rarCol
		local card = Components.CreateItemCard(content, 74, barCol)

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.new(0, 46, 0, 46)
		swatch.Position = UDim2.new(0, 20, 0.5, 0)
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.BackgroundColor3 = barCol
		swatch.BorderSizePixel = 0
		swatch.Parent = card
		Components.AddCorner(swatch, UDim.new(0, 12))
		Components.AddStroke(swatch, 2.2)
		Components.CreateIcon(swatch, "Fish", UDim2.fromScale(0.80, 0.80), nil, nil, def.Color)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(0.42, 0, 0, 26)
		title.Position = UDim2.new(0, 74, 0, 10)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = FishCatalog.GetFullName(def, mutId)
		title.TextColor3 = Components.COLORS.TextDark
		title.TextScaled = true
		title.Parent = card

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(0.42, 0, 0, 20)
		sub.Position = UDim2.new(0, 74, 0, 40)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.FredokaOne
		sub.TextXAlignment = Enum.TextXAlignment.Left
		sub.Text = string.format(
			"%s | %s | %s P.",
			Localization.GetRarity("FR", def.Rarity),
			FormatNumber.FormatWeight(item.WeightKg or 1),
			FormatNumber.Abbreviate(item.ValueCoins or 10)
		)
		sub.TextColor3 = barCol
		sub.TextScaled = true
		sub.Parent = card

		if aqHasRoom then
			Components.CreateActionButton(
				card,
				"Aqua",
				"Equip",
				UDim2.new(0.13, 0, 0, 36),
				UDim2.new(0.67, 0, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					onAction("AquariumAdd", item.Uid)
				end
			)
		end

		Components.CreateActionButton(
			card,
			if item.Favorite then "Gardé" else "Garder",
			if item.Favorite then "Equipped" else "Equip",
			UDim2.new(0.14, 0, 0, 36),
			UDim2.new(0.83, 0, 0.5, 0),
			Vector2.new(1, 0.5),
			function()
				onAction("ToggleFavorite", item.Uid)
			end
		)

		Components.CreateActionButton(
			card,
			"Vendre",
			if item.Favorite then "Disabled" else "Buy",
			UDim2.new(0.15, 0, 0, 36),
			UDim2.new(1, -8, 0.5, 0),
			Vector2.new(1, 0.5),
			function()
				if not item.Favorite then
					onAction("SellOneFish", item.Uid)
				end
			end
		)
	end
end

local function renderAquariumTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local aquarium = if typeof(state.Aquarium) == "table" then state.Aquarium else {}
	local pending = state.AquariumPending or 0
	local hourly = state.AquariumHourlyRate or 0
	local elapsed = state.AquariumElapsedSec or 0

	local headerCard = Components.CreateItemCard(content, 76, Components.COLORS.BlueBot)

	local hTitle = Instance.new("TextLabel")
	hTitle.Size = UDim2.new(0.56, 0, 0, 26)
	hTitle.Position = UDim2.new(0, 22, 0, 8)
	hTitle.BackgroundTransparency = 1
	hTitle.Font = Enum.Font.FredokaOne
	hTitle.TextXAlignment = Enum.TextXAlignment.Left
	hTitle.Text = string.format("Aquarium (%d/%d) — %s Pièces/h", #aquarium, GameConfig.AQUARIUM.MaxSlots, FormatNumber.Abbreviate(hourly))
	hTitle.TextColor3 = Components.COLORS.TextDark
	hTitle.TextScaled = true
	hTitle.Parent = headerCard

	local hSub = Instance.new("TextLabel")
	hSub.Size = UDim2.new(0.56, 0, 0, 24)
	hSub.Position = UDim2.new(0, 22, 0, 40)
	hSub.BackgroundTransparency = 1
	hSub.Font = Enum.Font.FredokaOne
	hSub.TextXAlignment = Enum.TextXAlignment.Left
	hSub.Text = string.format(
		"Gains hors ligne (plafond 4h) : %s écoulé",
		FormatNumber.FormatTime(elapsed)
	)
	hSub.TextColor3 = Components.COLORS.TextMuted
	hSub.TextSize = 12
	hSub.Parent = headerCard

	Components.CreateActionButton(
		headerCard,
		if pending > 0 then ("Récolter +" .. FormatNumber.Abbreviate(pending)) else "0 Pièce prête",
		if pending > 0 then "Buy" else "Disabled",
		UDim2.new(0.36, 0, 0, 46),
		UDim2.new(1, -12, 0.5, 0),
		Vector2.new(1, 0.5),
		function()
			if pending > 0 then
				onAction("AquariumCollect", nil)
			end
		end
	)

	if #aquarium == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, -24, 0, 64)
		empty.BackgroundTransparency = 1
		empty.Font = Enum.Font.FredokaOne
		empty.Text = "Expose jusqu'à 6 poissons depuis ton Sac (bouton Aqua) pour gagner des Pièces même hors ligne !"
		empty.TextColor3 = Components.COLORS.TextMuted
		empty.TextSize = 16
		empty.TextWrapped = true
		empty.Parent = content
		return
	end

	for _, item in ipairs(aquarium) do
		local def = FishCatalog.BY_ID[item.FishId]
		if not def then
			continue
		end
		local mutId = if typeof(item.Mutation) == "string" then item.Mutation else "Normal"
		local rarCol = FishCatalog.RARITY_COLORS[def.Rarity] or Components.COLORS.BlueBot
		local perHour = math.max(
			GameConfig.AQUARIUM.MinCoinsPerHourPerFish,
			math.floor((item.ValueCoins or 10) * GameConfig.AQUARIUM.HourlyValueRate + 0.5)
		)

		local card = Components.CreateItemCard(content, 76, rarCol)

		Components.CreateFishViewport(
			card,
			def,
			UDim2.new(0, 56, 0, 56),
			UDim2.new(0, 20, 0.5, 0),
			Vector2.new(0, 0.5),
			rarCol:Lerp(Color3.new(1, 1, 1), 0.72),
			{ Rotate = true, Mutation = mutId, CornerRadius = UDim.new(0, 12), StrokeThickness = 2 }
		)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.50, 0, 0, 26)
		nameLbl.Position = UDim2.new(0, 86, 0, 12)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = FishCatalog.GetFullName(def, mutId)
		nameLbl.TextColor3 = Components.COLORS.TextDark
		nameLbl.TextScaled = true
		nameLbl.Parent = card

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(0.50, 0, 0, 22)
		subLbl.Position = UDim2.new(0, 86, 0, 42)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.FredokaOne
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.Text = string.format(
			"%s  |  +%s Pièces/h",
			FormatNumber.FormatWeight(item.WeightKg or 1),
			FormatNumber.Abbreviate(perHour)
		)
		subLbl.TextColor3 = Components.COLORS.GreenBot
		subLbl.TextScaled = true
		subLbl.Parent = card

		Components.CreateActionButton(
			card,
			"Retirer",
			"Danger",
			UDim2.new(0.24, 0, 0, 40),
			UDim2.new(1, -12, 0.5, 0),
			Vector2.new(1, 0.5),
			function()
				onAction("AquariumRemove", item.Uid)
			end
		)
	end
end

local function renderOrdersTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local orders = if typeof(state.MerchantOrders) == "table" then state.MerchantOrders else {}
	local doneMap = if typeof(state.MerchantOrdersDone) == "table" then state.MerchantOrdersDone else {}
	local inventory = if typeof(state.Inventory) == "table" then state.Inventory else {}
	local refreshSec = state.MerchantOrderRefreshSec or 300

	local infoCard = Components.CreateItemCard(content, 52, Components.COLORS.OrangeBot)
	local infoLbl = Instance.new("TextLabel")
	infoLbl.Size = UDim2.new(1, -28, 1, -8)
	infoLbl.Position = UDim2.new(0, 20, 0, 4)
	infoLbl.BackgroundTransparency = 1
	infoLbl.Font = Enum.Font.FredokaOne
	infoLbl.TextXAlignment = Enum.TextXAlignment.Left
	infoLbl.Text = "Commandes spéciales du Marchand  |  Renouvellement dans " .. FormatNumber.FormatTime(refreshSec)
	infoLbl.TextColor3 = Components.COLORS.TextDark
	infoLbl.TextScaled = true
	infoLbl.Parent = infoCard

	for _, ord in ipairs(orders) do
		local isDone = doneMap[ord.Id] == true
		local hasMatch = false
		if not isDone then
			for _, fish in ipairs(inventory) do
				local fDef = FishCatalog.BY_ID[fish.FishId]
				if ProgressionLogic.DoesFishMatchOrder(fish, fDef, ord) then
					hasMatch = true
					break
				end
			end
		end

		local baitDef = Gear.BAITS_BY_ID[ord.RewardBaitId]
		local baitLabel = if baitDef then (tostring(ord.RewardBaitQty) .. " " .. baitDef.NameFR) else ""

		local card = Components.CreateItemCard(content, 86, if isDone then Components.COLORS.GreyBot else Components.COLORS.GoldBot)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(0.62, 0, 0, 26)
		title.Position = UDim2.new(0, 22, 0, 8)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = ord.TitleFR
		title.TextColor3 = Components.COLORS.TextDark
		title.TextScaled = true
		title.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.new(0.62, 0, 0, 20)
		desc.Position = UDim2.new(0, 22, 0, 36)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.FredokaOne
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.Text = ord.DescFR
		desc.TextColor3 = Components.COLORS.TextMuted
		desc.TextSize = 12
		desc.Parent = card

		local reward = Instance.new("TextLabel")
		reward.Size = UDim2.new(0.62, 0, 0, 20)
		reward.Position = UDim2.new(0, 22, 0, 58)
		reward.BackgroundTransparency = 1
		reward.Font = Enum.Font.FredokaOne
		reward.TextXAlignment = Enum.TextXAlignment.Left
		reward.Text = string.format(
			"Prime : x%.1f valeur + %s Pièces + %s",
			ord.ValueMult or 2.0,
			FormatNumber.Abbreviate(ord.BonusCoins or 100),
			baitLabel
		)
		reward.TextColor3 = Components.COLORS.GreenBot
		reward.TextScaled = true
		reward.Parent = card

		if isDone then
			Components.CreateActionButton(card, "Livrée", "Equipped", UDim2.new(0.28, 0, 0, 42), UDim2.new(1, -12, 0.5, 0), Vector2.new(1, 0.5), nil)
		else
			Components.CreateActionButton(
				card,
				if hasMatch then "Livrer !" else "Manquant",
				if hasMatch then "Buy" else "Disabled",
				UDim2.new(0.28, 0, 0, 42),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					if hasMatch then
						onAction("FulfillMerchantOrder", ord.Id)
					end
				end
			)
		end
	end
end

function BagPanel.Render(
	content: ScrollingFrame,
	state: any,
	activeTab: string,
	onSelectTab: (tabId: string) -> (),
	onAction: (action: string, payload: any) -> ()
)
	local tab = if activeTab == "Aquarium" or activeTab == "Orders" then activeTab else "Bag"

	local aqDot = (state.AquariumPending or 0) >= 25
	local orderDot = false
	if typeof(state.MerchantOrders) == "table" and typeof(state.Inventory) == "table" then
		local doneMap = state.MerchantOrdersDone or {}
		for _, ord in ipairs(state.MerchantOrders) do
			if not doneMap[ord.Id] then
				for _, fish in ipairs(state.Inventory) do
					if ProgressionLogic.DoesFishMatchOrder(fish, FishCatalog.BY_ID[fish.FishId], ord) then
						orderDot = true
						break
					end
				end
			end
		end
	end

	Components.CreateTabBar(content, {
		{ Id = "Bag", Label = "Sac" },
		{ Id = "Aquarium", Label = "Aquarium", HasDot = aqDot },
		{ Id = "Orders", Label = "Commandes", HasDot = orderDot },
	}, tab, onSelectTab)

	if tab == "Aquarium" then
		renderAquariumTab(content, state, onAction)
	elseif tab == "Orders" then
		renderOrdersTab(content, state, onAction)
	else
		renderBagTab(content, state, onAction)
	end
end

return BagPanel
