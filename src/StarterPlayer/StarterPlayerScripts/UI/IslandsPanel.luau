--!strict
-- StarterPlayerScripts/UI/IslandsPanel.luau
-- Panneau regroupe Monde :
-- Onglet 1 : Iles (3 iles : Baie Ensoleillee, Lagon de Corail, Abysses)
-- Onglet 2 : Nouvelle Maree (Renaissance : ce qu'on perd/garde/gagne + Arbre de Perles)
-- Onglet 3 : Tournoi (direct 90s, score normalise, rivaux IA etiquetes, dernier podium)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local ProgressionLogic = require(ModulesFolder:WaitForChild("ProgressionLogic"))
local Components = require(script.Parent:WaitForChild("Components"))

local IslandsPanel = {}

local function renderIslandsTab(
	content: ScrollingFrame,
	state: any,
	onAction: (action: string, payload: any) -> (),
	onCloseModal: () -> ()
)
	local coins = state.Coins or 0

	for _, biome in ipairs(GameConfig.BIOMES) do
		local unlocked = state.UnlockedBiomes[biome.Id] == true
		local affordable = coins >= biome.UnlockCost

		local card = Components.CreateItemCard(content, 86, biome.AccentColor)

		local swatch = Instance.new("Frame")
		swatch.Size = UDim2.new(0, 52, 0, 52)
		swatch.Position = UDim2.new(0, 22, 0.5, 0)
		swatch.AnchorPoint = Vector2.new(0, 0.5)
		swatch.BackgroundColor3 = biome.GrassColor
		swatch.BorderSizePixel = 0
		swatch.Parent = card
		Components.AddCorner(swatch, UDim.new(0, 12))
		Components.AddStroke(swatch, 2.2)
		Components.CreateIcon(swatch, "Islands", UDim2.fromScale(0.78, 0.78))

		local title = Instance.new("TextLabel")
		title.Size = UDim2.new(0.46, 0, 0, 26)
		title.Position = UDim2.new(0, 86, 0, 12)
		title.BackgroundTransparency = 1
		title.Font = Enum.Font.FredokaOne
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.Text = string.format("%d. %s", biome.Order, biome.NameFR)
		title.TextColor3 = Components.COLORS.TextDark
		title.TextScaled = true
		title.Parent = card

		local desc = Instance.new("TextLabel")
		desc.Size = UDim2.new(0.46, 0, 0, 36)
		desc.Position = UDim2.new(0, 86, 0, 40)
		desc.BackgroundTransparency = 1
		desc.Font = Enum.Font.FredokaOne
		desc.TextXAlignment = Enum.TextXAlignment.Left
		desc.TextWrapped = true
		desc.Text = biome.DescFR
		desc.TextColor3 = Components.COLORS.TextMuted
		desc.TextSize = 12
		desc.Parent = card

		if unlocked then
			Components.CreateActionButton(
				card,
				if state.CurrentBiome == biome.Id then "Ici" else "Y aller",
				if state.CurrentBiome == biome.Id then "Equipped" else "Equip",
				UDim2.new(0.28, 0, 0, 44),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					onAction("TeleportBiome", biome.Id)
					onCloseModal()
				end
			)
		else
			local priceText = FormatNumber.Abbreviate(biome.UnlockCost) .. " Pièces"
			Components.CreateActionButton(
				card,
				priceText,
				if affordable then "Buy" else "Disabled",
				UDim2.new(0.30, 0, 0, 44),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					onAction("UnlockBiome", biome.Id)
				end
			)
		end
	end
end

local function renderRebirthTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	local coins = state.Coins or 0
	local pearls = state.Pearls or 0
	local rebirths = state.Rebirths or 0
	local bestiaryCount = state.BestiaryCount or 0
	local talents = if typeof(state.Talents) == "table" then state.Talents else {}

	local canDo, cost, minSpecies = ProgressionLogic.CanRebirth(coins, bestiaryCount, rebirths)
	local curValPct = math.floor((ProgressionLogic.GetRebirthValueMult(rebirths) - 1) * 100)
	local curLuckPct = math.floor((ProgressionLogic.GetRebirthLuckMult(rebirths) - 1) * 100)

	-- Carte de recapitulation transparente avant validation (Perdu / Garde / Gagne)
	local infoCard = Components.CreateItemCard(content, 172, Color3.fromRGB(142, 92, 236))

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(0.62, 0, 0, 26)
	title.Position = UDim2.new(0, 22, 0, 8)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = string.format("Nouvelle Marée #%d  |  Perles : %d", rebirths, pearls)
	title.TextColor3 = Components.COLORS.TextDark
	title.TextScaled = true
	title.Parent = infoCard

	local bonusLbl = Instance.new("TextLabel")
	bonusLbl.Size = UDim2.new(0.62, 0, 0, 20)
	bonusLbl.Position = UDim2.new(0, 22, 0, 34)
	bonusLbl.BackgroundTransparency = 1
	bonusLbl.Font = Enum.Font.FredokaOne
	bonusLbl.TextXAlignment = Enum.TextXAlignment.Left
	bonusLbl.Text = string.format("Bonus actuels : +%d%% Valeur | +%d%% Chance", curValPct, curLuckPct)
	bonusLbl.TextColor3 = Color3.fromRGB(122, 74, 214)
	bonusLbl.TextScaled = true
	bonusLbl.Parent = infoCard

	local detail = Instance.new("TextLabel")
	detail.Size = UDim2.new(0.62, 0, 0, 108)
	detail.Position = UDim2.new(0, 22, 0, 56)
	detail.BackgroundTransparency = 1
	detail.Font = Enum.Font.FredokaOne
	detail.TextXAlignment = Enum.TextXAlignment.Left
	detail.TextYAlignment = Enum.TextYAlignment.Top
	detail.TextWrapped = true
	detail.Text = string.format(
		"PERDU : Pièces, cannes normales, îles et sac.\nGARDÉ : Bestiaire, mutations, records, aquarium, appâts, Perles.\nGAGNÉ : +50%% Valeur, +35%% Chance, +1 Perle !\nRequis : %s Pièces & %d espèces (%d/%d).",
		FormatNumber.Abbreviate(cost),
		minSpecies,
		bestiaryCount,
		minSpecies
	)
	detail.TextColor3 = Components.COLORS.TextMuted
	detail.TextSize = 11
	detail.Parent = infoCard

	Components.CreateActionButton(
		infoCard,
		if canDo then "Nouvelle Marée !" else (FormatNumber.Abbreviate(cost) .. " P."),
		if canDo then "Buy" else "Disabled",
		UDim2.new(0.32, 0, 0, 50),
		UDim2.new(1, -12, 0.5, 0),
		Vector2.new(1, 0.5),
		function()
			if canDo then
				onAction("PerformRebirth", nil)
			end
		end
	)

	-- Arbre des Perles (5 talents)
	for _, tal in ipairs(GameConfig.TALENTS) do
		local lvl = talents[tal.Id] or 0
		local maxed = lvl >= tal.MaxLevel
		local affordable = pearls >= tal.CostPearls and not maxed

		local card = Components.CreateItemCard(content, 72, if maxed then Components.COLORS.GoldBot else Color3.fromRGB(152, 102, 238))

		local tTitle = Instance.new("TextLabel")
		tTitle.Size = UDim2.new(0.62, 0, 0, 24)
		tTitle.Position = UDim2.new(0, 22, 0, 10)
		tTitle.BackgroundTransparency = 1
		tTitle.Font = Enum.Font.FredokaOne
		tTitle.TextXAlignment = Enum.TextXAlignment.Left
		tTitle.Text = string.format("%s  (%d/%d)", tal.NameFR, lvl, tal.MaxLevel)
		tTitle.TextColor3 = Components.COLORS.TextDark
		tTitle.TextScaled = true
		tTitle.Parent = card

		local tDesc = Instance.new("TextLabel")
		tDesc.Size = UDim2.new(0.62, 0, 0, 26)
		tDesc.Position = UDim2.new(0, 22, 0, 38)
		tDesc.BackgroundTransparency = 1
		tDesc.Font = Enum.Font.FredokaOne
		tDesc.TextXAlignment = Enum.TextXAlignment.Left
		tDesc.TextWrapped = true
		tDesc.Text = tal.DescFR
		tDesc.TextColor3 = Components.COLORS.TextMuted
		tDesc.TextSize = 12
		tDesc.Parent = card

		if maxed then
			Components.CreateActionButton(card, "MAX", "Equipped", UDim2.new(0.26, 0, 0, 40), UDim2.new(1, -12, 0.5, 0), Vector2.new(1, 0.5), nil)
		else
			Components.CreateActionButton(
				card,
				string.format("%d Perle", tal.CostPearls),
				if affordable then "Buy" else "Disabled",
				UDim2.new(0.26, 0, 0, 40),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					if affordable then
						onAction("BuyTalent", tal.Id)
					end
				end
			)
		end
	end
end

local function renderTournamentTab(content: ScrollingFrame, worldData: any?)
	local tData = if worldData and typeof(worldData.Tournament) == "table" then worldData.Tournament else nil

	local banner = Components.CreateItemCard(
		content,
		74,
		if tData and tData.Active then Components.COLORS.GoldBot else Components.COLORS.BlueBot
	)

	local bTitle = Instance.new("TextLabel")
	bTitle.Size = UDim2.new(0.92, 0, 0, 26)
	bTitle.Position = UDim2.new(0, 22, 0, 8)
	bTitle.BackgroundTransparency = 1
	bTitle.Font = Enum.Font.FredokaOne
	bTitle.TextXAlignment = Enum.TextXAlignment.Left
	if tData and tData.Active then
		bTitle.Text = string.format(
			"TOURNOI EN COURS : %s  (%s)",
			tData.ThemeNameFR or "",
			FormatNumber.FormatTime(tData.TimeLeft or 0)
		)
	else
		local nextIn = if tData then (tData.NextStartIn or 0) else 0
		bTitle.Text = "Prochain tournoi (90 s) dans : " .. FormatNumber.FormatTime(nextIn)
	end
	bTitle.TextColor3 = Components.COLORS.TextDark
	bTitle.TextScaled = true
	bTitle.Parent = banner

	local bSub = Instance.new("TextLabel")
	bSub.Size = UDim2.new(0.92, 0, 0, 28)
	bSub.Position = UDim2.new(0, 22, 0, 38)
	bSub.BackgroundTransparency = 1
	bSub.Font = Enum.Font.FredokaOne
	bSub.TextXAlignment = Enum.TextXAlignment.Left
	bSub.TextWrapped = true
	bSub.Text = if tData and tData.Active
		then ((tData.ThemeDescFR or "") .. " Pêche n'importe où, score normalisé !")
		else "Un tournoi de 90 s se lance toutes les 6 min. Pêche pour participer — récompense pour tous !"
	bSub.TextColor3 = Components.COLORS.TextMuted
	bSub.TextSize = 12
	bSub.Parent = banner

	if tData and tData.Active and typeof(tData.Board) == "table" then
		for _, row in ipairs(tData.Board) do
			local accent = if row.Rank == 1
				then Components.COLORS.GoldBot
				elseif row.Rank == 2 then Components.COLORS.BlueBot
				elseif row.Rank == 3 then Components.COLORS.OrangeBot
				else Components.COLORS.GreyBot
			local card = Components.CreateItemCard(content, 48, accent)

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.65, 0, 0, 26)
			lbl.Position = UDim2.new(0, 22, 0.5, 0)
			lbl.AnchorPoint = Vector2.new(0, 0.5)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = string.format("#%d  %s", row.Rank or 1, row.Name or "")
			lbl.TextColor3 = Components.COLORS.TextDark
			lbl.TextScaled = true
			lbl.Parent = card

			local scoreLbl = Instance.new("TextLabel")
			scoreLbl.Size = UDim2.new(0.28, 0, 0, 26)
			scoreLbl.Position = UDim2.new(1, -14, 0.5, 0)
			scoreLbl.AnchorPoint = Vector2.new(1, 0.5)
			scoreLbl.BackgroundTransparency = 1
			scoreLbl.Font = Enum.Font.FredokaOne
			scoreLbl.TextXAlignment = Enum.TextXAlignment.Right
			scoreLbl.Text = string.format("%s pts", FormatNumber.Abbreviate(row.Score or 0))
			scoreLbl.TextColor3 = accent
			scoreLbl.TextScaled = true
			scoreLbl.Parent = card
		end
	elseif tData and typeof(tData.LastPodium) == "table" and #tData.LastPodium > 0 then
		local podTitle = Instance.new("TextLabel")
		podTitle.Size = UDim2.new(1, -24, 0, 28)
		podTitle.BackgroundTransparency = 1
		podTitle.Font = Enum.Font.FredokaOne
		podTitle.TextXAlignment = Enum.TextXAlignment.Left
		podTitle.Text = "Dernier podium (" .. tostring(tData.LastThemeName or "") .. ")"
		podTitle.TextColor3 = Components.COLORS.TextDark
		podTitle.TextSize = 16
		podTitle.Parent = content

		for _, row in ipairs(tData.LastPodium) do
			local card = Components.CreateItemCard(content, 52, Components.COLORS.GoldBot)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.56, 0, 0, 26)
			lbl.Position = UDim2.new(0, 22, 0.5, 0)
			lbl.AnchorPoint = Vector2.new(0, 0.5)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = string.format("#%d  %s (%s pts)", row.Rank, row.Name, FormatNumber.Abbreviate(row.Score or 0))
			lbl.TextColor3 = Components.COLORS.TextDark
			lbl.TextScaled = true
			lbl.Parent = card

			local rwLbl = Instance.new("TextLabel")
			rwLbl.Size = UDim2.new(0.36, 0, 0, 22)
			rwLbl.Position = UDim2.new(1, -14, 0.5, 0)
			rwLbl.AnchorPoint = Vector2.new(1, 0.5)
			rwLbl.BackgroundTransparency = 1
			rwLbl.Font = Enum.Font.FredokaOne
			rwLbl.TextXAlignment = Enum.TextXAlignment.Right
			rwLbl.Text = row.RewardText or ""
			rwLbl.TextColor3 = Components.COLORS.GreenBot
			rwLbl.TextScaled = true
			rwLbl.Parent = card
		end
	end
end

function IslandsPanel.Render(
	content: ScrollingFrame,
	state: any,
	worldData: any?,
	activeTab: string,
	onSelectTab: (tabId: string) -> (),
	onAction: (action: string, payload: any) -> (),
	onCloseModal: () -> ()
)
	local tab = if activeTab == "Rebirth" or activeTab == "Tournament" then activeTab else "Islands"

	local canRebirth = ProgressionLogic.CanRebirth(state.Coins or 0, state.BestiaryCount or 0, state.Rebirths or 0)
	local rebirthDot = canRebirth or (state.Pearls or 0) >= 1
	local tourneyDot = worldData ~= nil and worldData.Tournament ~= nil and worldData.Tournament.Active == true

	Components.CreateTabBar(content, {
		{ Id = "Islands", Label = "Îles (3)" },
		{ Id = "Rebirth", Label = "Marée", HasDot = rebirthDot },
		{ Id = "Tournament", Label = "Tournoi", HasDot = tourneyDot },
	}, tab, onSelectTab)

	if tab == "Rebirth" then
		renderRebirthTab(content, state, onAction)
	elseif tab == "Tournament" then
		renderTournamentTab(content, worldData)
	else
		renderIslandsTab(content, state, onAction, onCloseModal)
	end
end

return IslandsPanel
