--!strict
-- StarterPlayerScripts/UI/RodsPanel.luau
-- Panneau regroupe Materiel :
-- Onglet 1 : Cannes (9 cannes avec capacite unique affichee)
-- Onglet 2 : Appats (4 appats a acheter par lots de 5 ou equiper)
-- Onglet 3 : Enchantements (tirage en Pieces sur la canne equipee, chances % affichees)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local Gear = require(ConfigFolder:WaitForChild("Gear"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local Components = require(script.Parent:WaitForChild("Components"))

local RodsPanel = {}

local function renderRodsTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local coins = state.Coins or 0
	local enchants = if typeof(state.RodEnchants) == "table" then state.RodEnchants else {}

	for _, rod in ipairs(Gear.RODS) do
		local owned = state.OwnedRods[rod.Id] == true
		local equipped = state.EquippedRod == rod.Id
		local affordable = coins >= rod.CostCoins
		local enchId = enchants[rod.Id]
		local enchDef = if enchId then Gear.ENCHANTS_BY_ID[enchId] else nil

		local card = Components.CreateItemCard(content, 88, rod.RodColor)

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.new(0, 50, 0, 50)
		swatch.Position = UDim2.new(0, 20, 0.5, 0)
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.BackgroundColor3 = rod.RodColor
		swatch.BorderSizePixel = 0
		swatch.Parent = card
		Components.AddCorner(swatch, UDim.new(0, 12))
		Components.AddStroke(swatch, 2.2)
		Components.CreateIcon(swatch, "Rod", UDim2.fromScale(0.78, 0.78), nil, nil, rod.AccentColor)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(0.48, 0, 0, 24)
		title.Position = UDim2.new(0, 80, 0, 8)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = if enchDef then (rod.NameFR .. " [" .. enchDef.NameFR .. "]") else rod.NameFR
		title.TextColor3 = Components.COLORS.TextDark
		title.TextScaled = true
		title.Parent = card

		local stats = Instance.new("TextLabel")
		stats.Size = UDim2.new(0.48, 0, 0, 18)
		stats.Position = UDim2.new(0, 80, 0, 35)
		stats.BackgroundTransparency = 1
		stats.Font = Enum.Font.FredokaOne
		stats.TextXAlignment = Enum.TextXAlignment.Left
		stats.Text = string.format(
			"Chance x%.1f | Zone %d%% | Poids x%.1f",
			rod.LuckMult,
			math.floor(rod.ControlSize * 100),
			rod.WeightBonus
		)
		stats.TextColor3 = Components.COLORS.TextMuted
		stats.TextScaled = true
		stats.Parent = card

		local abLbl = Instance.new("TextLabel")
		abLbl.Size = UDim2.new(0.50, 0, 0, 22)
		abLbl.Position = UDim2.new(0, 80, 0, 56)
		abLbl.BackgroundTransparency = 1
		abLbl.Font = Enum.Font.FredokaOne
		abLbl.TextXAlignment = Enum.TextXAlignment.Left
		abLbl.TextWrapped = true
		abLbl.Text = rod.AbilityTitleFR .. " : " .. rod.AbilityDescFR
		abLbl.TextColor3 = Components.COLORS.BlueBot
		abLbl.TextSize = 11
		abLbl.Parent = card

		if equipped then
			Components.CreateActionButton(card, "Équipée", "Equipped", UDim2.new(0.26, 0, 0, 42), UDim2.new(1, -12, 0.5, 0), Vector2.new(1, 0.5), nil)
		elseif owned then
			Components.CreateActionButton(
				card,
				"Équiper",
				"Equip",
				UDim2.new(0.26, 0, 0, 42),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					onAction("BuyOrEquipRod", rod.Id)
				end
			)
		else
			local priceText = FormatNumber.Abbreviate(rod.CostCoins) .. " Pièces"
			Components.CreateActionButton(
				card,
				priceText,
				if affordable then "Buy" else "Disabled",
				UDim2.new(0.28, 0, 0, 42),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					onAction("BuyOrEquipRod", rod.Id)
				end
			)
		end
	end
end

local function renderBaitsTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local coins = state.Coins or 0
	local baits = if typeof(state.Baits) == "table" then state.Baits else {}
	local eqBait = if typeof(state.EquippedBait) == "string" then state.EquippedBait else ""

	local tip = Components.CreateItemCard(content, 46, Components.COLORS.BlueBot)
	local tipLbl = Instance.new("TextLabel")
	tipLbl.Size = UDim2.new(1, -28, 1, -8)
	tipLbl.Position = UDim2.new(0, 18, 0, 4)
	tipLbl.BackgroundTransparency = 1
	tipLbl.Font = Enum.Font.FredokaOne
	tipLbl.TextXAlignment = Enum.TextXAlignment.Left
	tipLbl.Text = "Astuce : tu peux acheter des appâts ou en repêcher gratuitement !"
	tipLbl.TextColor3 = Components.COLORS.TextDark
	tipLbl.TextScaled = true
	tipLbl.Parent = tip

	for _, bait in ipairs(Gear.BAITS) do
		local qty = baits[bait.Id] or 0
		local isEq = eqBait == bait.Id and qty > 0
		local affordable = coins >= bait.CostCoins

		local card = Components.CreateItemCard(content, 82, bait.Color)

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(0.48, 0, 0, 26)
		title.Position = UDim2.new(0, 22, 0, 10)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = string.format("%s  (Stock : %d)", bait.NameFR, qty)
		title.TextColor3 = Components.COLORS.TextDark
		title.TextScaled = true
		title.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.new(0.48, 0, 0, 28)
		desc.Position = UDim2.new(0, 22, 0, 42)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.FredokaOne
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextWrapped = true
		desc.Text = bait.DescFR
		desc.TextColor3 = Components.COLORS.TextMuted
		desc.TextSize = 12
		desc.Parent = card

		Components.CreateActionButton(
			card,
			if isEq then "Retirer" elseif qty > 0 then "Équiper" else "Vide",
			if isEq then "Equipped" elseif qty > 0 then "Equip" else "Disabled",
			UDim2.new(0.20, 0, 0, 40),
			UDim2.new(0.74, 0, 0.5, 0),
			Vector2.new(1, 0.5),
			function()
				if qty > 0 then
					onAction("EquipBait", bait.Id)
				end
			end
		)

		Components.CreateActionButton(
			card,
			string.format("x%d (%s P.)", bait.PackSize, FormatNumber.Abbreviate(bait.CostCoins)),
			if affordable then "Buy" else "Disabled",
			UDim2.new(0.24, 0, 0, 40),
			UDim2.new(1, -10, 0.5, 0),
			Vector2.new(1, 0.5),
			function()
				onAction("BuyBait", bait.Id)
			end
		)
	end
end

local function renderEnchantsTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local coins = state.Coins or 0
	local rod = Gear.RODS_BY_ID[state.EquippedRod] or Gear.RODS[1]
	local enchId = if typeof(state.RodEnchants) == "table" then state.RodEnchants[rod.Id] else nil
	local curEnch = if enchId then Gear.ENCHANTS_BY_ID[enchId] else nil
	local affordable = coins >= Gear.ENCHANT_COST

	local rollCard = Components.CreateItemCard(content, 82, if curEnch then curEnch.Color else Components.COLORS.PinkBot)

	local rTitle = Instance.new("TextLabel")
	rTitle.Size = UDim2.new(0.58, 0, 0, 26)
	rTitle.Position = UDim2.new(0, 22, 0, 10)
	rTitle.BackgroundTransparency = 1
	rTitle.Font = Enum.Font.FredokaOne
	rTitle.TextXAlignment = Enum.TextXAlignment.Left
	rTitle.Text = "Canne équipée : " .. rod.NameFR
	rTitle.TextColor3 = Components.COLORS.TextDark
	rTitle.TextScaled = true
	rTitle.Parent = rollCard

	local rSub = Instance.new("TextLabel")
	rSub.Size = UDim2.new(0.58, 0, 0, 26)
	rSub.Position = UDim2.new(0, 22, 0, 42)
	rSub.BackgroundTransparency = 1
	rSub.Font = Enum.Font.FredokaOne
	rSub.TextXAlignment = Enum.TextXAlignment.Left
	rSub.Text = if curEnch
		then ("Enchantement actuel : " .. curEnch.NameFR .. " (" .. curEnch.DescFR .. ")")
		else "Aucun enchantement actif sur cette canne"
	rSub.TextColor3 = if curEnch then curEnch.Color else Components.COLORS.TextMuted
	rSub.TextScaled = true
	rSub.Parent = rollCard

	Components.CreateActionButton(
		rollCard,
		"Enchanter (" .. FormatNumber.Abbreviate(Gear.ENCHANT_COST) .. " P.)",
		if affordable then "Buy" else "Disabled",
		UDim2.new(0.34, 0, 0, 46),
		UDim2.new(1, -12, 0.5, 0),
		Vector2.new(1, 0.5),
		function()
			onAction("RollEnchant", nil)
		end
	)

	-- Table transparente des chances de tirage (%)
	for _, ench in ipairs(Gear.ENCHANTS) do
		local row = Components.CreateItemCard(content, 52, ench.Color)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.30, 0, 0, 26)
		nameLbl.Position = UDim2.new(0, 22, 0.5, 0)
		nameLbl.AnchorPoint = Vector2.new(0, 0.5)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = ench.NameFR
		nameLbl.TextColor3 = ench.Color
		nameLbl.TextScaled = true
		nameLbl.Parent = row

		local descLbl = Instance.new("TextLabel")
		descLbl.Size = UDim2.new(0.46, 0, 0, 24)
		descLbl.Position = UDim2.new(0.34, 0, 0.5, 0)
		descLbl.AnchorPoint = Vector2.new(0, 0.5)
		descLbl.BackgroundTransparency = 1
		descLbl.Font = Enum.Font.FredokaOne
		descLbl.TextXAlignment = Enum.TextXAlignment.Left
		descLbl.Text = ench.DescFR
		descLbl.TextColor3 = Components.COLORS.TextDark
		descLbl.TextSize = 13
		descLbl.Parent = row

		local pctLbl = Instance.new("TextLabel")
		pctLbl.Size = UDim2.new(0.16, 0, 0, 26)
		pctLbl.Position = UDim2.new(1, -14, 0.5, 0)
		pctLbl.AnchorPoint = Vector2.new(1, 0.5)
		pctLbl.BackgroundTransparency = 1
		pctLbl.Font = Enum.Font.FredokaOne
		pctLbl.TextXAlignment = Enum.TextXAlignment.Right
		pctLbl.Text = string.format("%d%%", ench.ChancePct)
		pctLbl.TextColor3 = Components.COLORS.TextDark
		pctLbl.TextScaled = true
		pctLbl.Parent = row
	end
end

function RodsPanel.Render(
	content: ScrollingFrame,
	state: any,
	activeTab: string,
	onSelectTab: (tabId: string) -> (),
	onAction: (action: string, payload: any) -> ()
)
	local tab = if activeTab == "Baits" or activeTab == "Enchants" then activeTab else "Rods"

	Components.CreateTabBar(content, {
		{ Id = "Rods", Label = "Cannes (9)" },
		{ Id = "Baits", Label = "Appâts" },
		{ Id = "Enchants", Label = "Enchant." },
	}, tab, onSelectTab)

	if tab == "Baits" then
		renderBaitsTab(content, state, onAction)
	elseif tab == "Enchants" then
		renderEnchantsTab(content, state, onAction)
	else
		renderRodsTab(content, state, onAction)
	end
end

return RodsPanel
