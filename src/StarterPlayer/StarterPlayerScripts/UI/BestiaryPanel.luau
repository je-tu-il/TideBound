--!strict
-- StarterPlayerScripts/UI/BestiaryPanel.luau
-- Panneau regroupe Journal :
-- Onglet 1 : Bestiaire (37 especes filtrables par ile, 3D ViewportFrame, records, mutations, paliers)
-- Onglet 2 : Quetes & Serie 7 jours (3 quetes du jour + bonus Perle + serie 7 jours)
-- Onglet 3 : Classements (Plus lourd du jour, Plus belle prise, Especes, prochain rival a battre, serveur en direct)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Config")
local ModulesFolder = ReplicatedStorage:WaitForChild("Modules")

local GameConfig = require(ConfigFolder:WaitForChild("GameConfig"))
local FishCatalog = require(ConfigFolder:WaitForChild("FishCatalog"))
local Gear = require(ConfigFolder:WaitForChild("Gear"))
local Localization = require(ConfigFolder:WaitForChild("Localization"))
local FormatNumber = require(ModulesFolder:WaitForChild("FormatNumber"))
local Components = require(script.Parent:WaitForChild("Components"))

local BestiaryPanel = {}

local bestiaryBiomeFilter = "all"
local leaderboardCategory = "DailyHeaviest"

local WEATHER_LABEL: { [string]: string } = {
	Any = "Toute météo",
	Clear = "Soleil",
	Rain = "Pluie",
	Fog = "Brume",
	StarryNight = "Nuit",
}

local function formatLbScore(cat: string, score: number): string
	if cat == "DailyHeaviest" then
		return FormatNumber.FormatWeight(score / 10)
	elseif cat == "AllTimeBestValue" then
		return FormatNumber.Abbreviate(score) .. " Pièces"
	else
		return tostring(math.floor(score)) .. " esp."
	end
end

local function renderBestiaryTab(content: ScrollingFrame, state: any, onRefresh: () -> ())
	local count = state.BestiaryCount or 0
	local mutCount = state.BestiaryMutationCount or 0
	local bonusPct = math.floor((state.BestiaryValueBonus or 0) * 100)

	local headerCard = Components.CreateItemCard(content, 56, Components.COLORS.PinkBot)
	local summary = Instance.new("TextLabel")
	summary.Size = UDim2.new(1, -28, 1, -10)
	summary.Position = UDim2.new(0, 18, 0, 5)
	summary.BackgroundTransparency = 1
	summary.Font = Enum.Font.FredokaOne
	summary.Text = string.format(
		"Espèces : %d/%d  |  Mutations : %d  |  Bonus vente : +%d%%",
		count,
		#FishCatalog.LIST,
		mutCount,
		bonusPct
	)
	summary.TextColor3 = Components.COLORS.TextDark
	summary.TextScaled = true
	summary.Parent = headerCard

	-- Filtres par ile pour parcourir les 37 poissons sans lourdeur
	Components.CreateTabBar(content, {
		{ Id = "all", Label = "Toutes" },
		{ Id = "sunlit_bay", Label = "Baie" },
		{ Id = "coral_lagoon", Label = "Lagon" },
		{ Id = "abyss_trench", Label = "Abysses" },
	}, bestiaryBiomeFilter, function(newFilter: string)
		bestiaryBiomeFilter = newFilter
		onRefresh()
	end)

	local bestiary = if typeof(state.Bestiary) == "table" then state.Bestiary else {}
	local bestiaryMuts = if typeof(state.BestiaryMutations) == "table" then state.BestiaryMutations else {}

	for _, fish in ipairs(FishCatalog.LIST) do
		if bestiaryBiomeFilter ~= "all" and fish.BiomeId ~= bestiaryBiomeFilter then
			continue
		end
		local rec = bestiary[fish.Id]
		local seen = typeof(rec) == "number" and rec > 0
		local rarCol = FishCatalog.RARITY_COLORS[fish.Rarity] or Components.COLORS.BlueBot
		local biomeDef = GameConfig.BIOMES_BY_ID[fish.BiomeId]
		local biomeName = if biomeDef then biomeDef.NameFR else ""
		local mutMap = if typeof(bestiaryMuts[fish.Id]) == "table" then bestiaryMuts[fish.Id] else {}

		-- Construit la liste compacte des mutations decouvertes sur cette espece
		local mutBadges = {}
		for _, mDef in ipairs(GameConfig.MUTATIONS) do
			if mDef.Id ~= "Normal" and mutMap[mDef.Id] then
				table.insert(mutBadges, mDef.NameFR)
			end
		end
		local mutText = if #mutBadges > 0 then ("Mut.: " .. table.concat(mutBadges, ", ")) else (WEATHER_LABEL[fish.WeatherPref] or "Toute météo")

		local card = Components.CreateItemCard(content, 76, if seen then rarCol else Components.COLORS.GreyBot)

		Components.CreateFishViewport(
			card,
			fish,
			UDim2.new(0, 54, 0, 54),
			UDim2.new(0, 20, 0.5, 0),
			Vector2.new(0, 0.5),
			if seen then rarCol:Lerp(Color3.new(1, 1, 1), 0.72) else Components.COLORS.GreyTop,
			{
				Rotate = false, -- economie GPU sur 37 cartes
				Silhouette = not seen,
				CornerRadius = UDim.new(0, 12),
				StrokeThickness = 2,
			}
		)

		local nameLbl = Instance.new("TextLabel")
		nameLbl.Size = UDim2.new(0.46, 0, 0, 24)
		nameLbl.Position = UDim2.new(0, 84, 0, 8)
		nameLbl.BackgroundTransparency = 1
		nameLbl.Font = Enum.Font.FredokaOne
		nameLbl.TextXAlignment = Enum.TextXAlignment.Left
		nameLbl.Text = if seen then fish.NameFR else "???"
		nameLbl.TextColor3 = if seen then Components.COLORS.TextDark else Components.COLORS.TextMuted
		nameLbl.TextScaled = true
		nameLbl.Parent = card

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(0.48, 0, 0, 18)
		subLbl.Position = UDim2.new(0, 84, 0, 34)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.FredokaOne
		subLbl.TextXAlignment = Enum.TextXAlignment.Left
		subLbl.Text = string.format("%s | %s", biomeName, Localization.GetRarity("FR", fish.Rarity))
		subLbl.TextColor3 = if seen then rarCol else Components.COLORS.TextMuted
		subLbl.TextSize = 11
		subLbl.Parent = card

		local mutLbl = Instance.new("TextLabel")
		mutLbl.Size = UDim2.new(0.48, 0, 0, 18)
		mutLbl.Position = UDim2.new(0, 84, 0, 52)
		mutLbl.BackgroundTransparency = 1
		mutLbl.Font = Enum.Font.FredokaOne
		mutLbl.TextXAlignment = Enum.TextXAlignment.Left
		mutLbl.Text = mutText
		mutLbl.TextColor3 = if #mutBadges > 0 then Color3.fromRGB(168, 78, 224) else Components.COLORS.TextMuted
		mutLbl.TextSize = 11
		mutLbl.Parent = card

		local recLbl = Instance.new("TextLabel")
		recLbl.Size = UDim2.new(0.26, 0, 0, 26)
		recLbl.Position = UDim2.new(1, -14, 0.5, 0)
		recLbl.AnchorPoint = Vector2.new(1, 0.5)
		recLbl.BackgroundTransparency = 1
		recLbl.Font = Enum.Font.FredokaOne
		recLbl.TextXAlignment = Enum.TextXAlignment.Right
		recLbl.Text = if seen then FormatNumber.FormatWeight(rec) else "À pêcher"
		recLbl.TextColor3 = if seen then Components.COLORS.TextDark else Components.COLORS.TextMuted
		recLbl.TextScaled = true
		recLbl.Parent = card
	end
end

local function renderQuestsTab(content: ScrollingFrame, state: any, onAction: (action: string, payload: any) -> ())
	-- === SERIE DE 7 JOURS ===
	local streakDay = state.StreakDay or 0
	local nextDay = state.NextStreakDay or 1
	local canClaimStreak = state.CanClaimStreak == true
	local nextReward = GameConfig.STREAK_REWARDS[nextDay] or GameConfig.STREAK_REWARDS[1]

	local streakCard = Components.CreateItemCard(content, 82, Components.COLORS.GoldBot)

	local sTitle = Instance.new("TextLabel")
	sTitle.Size = UDim2.new(0.60, 0, 0, 26)
	sTitle.Position = UDim2.new(0, 22, 0, 10)
	sTitle.BackgroundTransparency = 1
	sTitle.Font = Enum.Font.FredokaOne
	sTitle.TextXAlignment = Enum.TextXAlignment.Left
	sTitle.Text = string.format("Série de 7 jours (Jour %d/7)", nextDay)
	sTitle.TextColor3 = Components.COLORS.TextDark
	sTitle.TextScaled = true
	sTitle.Parent = streakCard

	local sSub = Instance.new("TextLabel")
	sSub.Size = UDim2.new(0.60, 0, 0, 28)
	sSub.Position = UDim2.new(0, 22, 0, 40)
	sSub.BackgroundTransparency = 1
	sSub.Font = Enum.Font.FredokaOne
	sSub.TextXAlignment = Enum.TextXAlignment.Left
	sSub.TextWrapped = true
	sSub.Text = string.format(
		"Jour %d : %s  (Jour 7 = 1 Perle ! Série actuelle : %d j.)",
		nextDay,
		nextReward.LabelFR,
		streakDay
	)
	sSub.TextColor3 = Components.COLORS.TextMuted
	sSub.TextSize = 12
	sSub.Parent = streakCard

	Components.CreateActionButton(
		streakCard,
		if canClaimStreak then "Réclamer !" else "Demain",
		if canClaimStreak then "Buy" else "Equipped",
		UDim2.new(0.28, 0, 0, 44),
		UDim2.new(1, -12, 0.5, 0),
		Vector2.new(1, 0.5),
		function()
			if canClaimStreak then
				onAction("ClaimDailyStreak", nil)
			end
		end
	)

	-- === 3 QUETES DU JOUR (bonus +1 Perle si les 3 sont terminees) ===
	local dailyQuests = if typeof(state.DailyQuests) == "table" then state.DailyQuests else {}
	local dProg = if typeof(state.DailyProgress) == "table" then state.DailyProgress else {}
	local dClaim = if typeof(state.DailyClaimed) == "table" then state.DailyClaimed else {}

	local dHeader = Instance.new("TextLabel")
	dHeader.Size = UDim2.new(1, -24, 0, 24)
	dHeader.BackgroundTransparency = 1
	dHeader.Font = Enum.Font.FredokaOne
	dHeader.TextXAlignment = Enum.TextXAlignment.Left
	dHeader.Text = "Quêtes du jour (3/12 — finis les 3 pour +1 Perle !)"
	dHeader.TextColor3 = Components.COLORS.TextDark
	dHeader.TextSize = 15
	dHeader.Parent = content

	for _, dq in ipairs(dailyQuests) do
		local prog = math.min(dq.Target, dProg[dq.StatKey] or 0)
		local claimed = dClaim[dq.Id] == true
		local ready = not claimed and prog >= dq.Target
		local baitDef = Gear.BAITS_BY_ID[dq.RewardBaitId]
		local baitName = if baitDef then baitDef.NameFR else ""

		local card = Components.CreateItemCard(content, 72, if ready then Components.COLORS.GreenBot else Components.COLORS.BlueBot)

		local qTitle = Instance.new("TextLabel")
		qTitle.Size = UDim2.new(0.62, 0, 0, 24)
		qTitle.Position = UDim2.new(0, 22, 0, 10)
		qTitle.BackgroundTransparency = 1
		qTitle.Font = Enum.Font.FredokaOne
		qTitle.TextXAlignment = Enum.TextXAlignment.Left
		qTitle.Text = string.format("%s  (%d/%d)", dq.TitleFR, prog, dq.Target)
		qTitle.TextColor3 = Components.COLORS.TextDark
		qTitle.TextScaled = true
		qTitle.Parent = card

		local qSub = Instance.new("TextLabel")
		qSub.Size = UDim2.new(0.62, 0, 0, 22)
		qSub.Position = UDim2.new(0, 22, 0, 38)
		qSub.BackgroundTransparency = 1
		qSub.Font = Enum.Font.FredokaOne
		qSub.TextXAlignment = Enum.TextXAlignment.Left
		qSub.Text = string.format("Récompense : %s Pièces + %d %s", FormatNumber.Abbreviate(dq.RewardCoins), dq.RewardBaitQty, baitName)
		qSub.TextColor3 = Components.COLORS.TextMuted
		qSub.TextSize = 12
		qSub.Parent = card

		if claimed then
			Components.CreateActionButton(card, "Reçue", "Equipped", UDim2.new(0.26, 0, 0, 40), UDim2.new(1, -12, 0.5, 0), Vector2.new(1, 0.5), nil)
		else
			Components.CreateActionButton(
				card,
				if ready then "Réclamer" else string.format("%d/%d", prog, dq.Target),
				if ready then "Buy" else "Disabled",
				UDim2.new(0.26, 0, 0, 40),
				UDim2.new(1, -12, 0.5, 0),
				Vector2.new(1, 0.5),
				function()
					if ready then
						onAction("ClaimDailyQuest", dq.Id)
					end
				end
			)
		end
	end
end

local function renderLeaderboardTab(content: ScrollingFrame, worldData: any?, onRefresh: () -> ())
	Components.CreateTabBar(content, {
		{ Id = "DailyHeaviest", Label = "Lourd (Jour)" },
		{ Id = "AllTimeBestValue", Label = "Belle Prise" },
		{ Id = "AllTimeBestiary", Label = "Espèces" },
	}, leaderboardCategory, function(catId: string)
		leaderboardCategory = catId
		onRefresh()
	end)

	local lbs = if worldData and typeof(worldData.Leaderboards) == "table" then worldData.Leaderboards else nil
	local catData = if lbs then lbs[leaderboardCategory] else nil

	-- Bandeau "Prochain rival a battre" (REJOUABILITE.md)
	local nextCard = Components.CreateItemCard(content, 58, Components.COLORS.GoldBot)
	local nextLbl = Instance.new("TextLabel")
	nextLbl.Size = UDim2.new(1, -28, 1, -10)
	nextLbl.Position = UDim2.new(0, 18, 0, 5)
	nextLbl.BackgroundTransparency = 1
	nextLbl.Font = Enum.Font.FredokaOne
	nextLbl.TextXAlignment = Enum.TextXAlignment.Left
	if catData and catData.NextToBeat then
		local nt = catData.NextToBeat
		nextLbl.Text = string.format(
			"Prochain à battre : encore %s pour dépasser %s !",
			formatLbScore(leaderboardCategory, nt.Delta),
			nt.Name
		)
	elseif catData then
		nextLbl.Text = "Tu es #1 mondial dans cette catégorie ! Ton score : " .. formatLbScore(leaderboardCategory, catData.MyScore or 0)
	else
		nextLbl.Text = "Chargement du classement mondial..."
	end
	nextLbl.TextColor3 = Components.COLORS.TextDark
	nextLbl.TextScaled = true
	nextLbl.Parent = nextCard

	if not catData then
		return
	end

	-- Top 10 Mondial (+ rivaux IA etiquetes)
	if typeof(catData.Top10) == "table" then
		for _, row in ipairs(catData.Top10) do
			local accent = if row.Rank == 1
				then Components.COLORS.GoldBot
				elseif row.Rank == 2 then Components.COLORS.BlueBot
				elseif row.Rank == 3 then Components.COLORS.OrangeBot
				else Components.COLORS.GreyBot
			local card = Components.CreateItemCard(content, 44, accent)

			local nameLbl = Instance.new("TextLabel")
			nameLbl.Size = UDim2.new(0.62, 0, 0, 24)
			nameLbl.Position = UDim2.new(0, 22, 0.5, 0)
			nameLbl.AnchorPoint = Vector2.new(0, 0.5)
			nameLbl.BackgroundTransparency = 1
			nameLbl.Font = Enum.Font.FredokaOne
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.Text = string.format("#%d  %s", row.Rank, row.Name)
			nameLbl.TextColor3 = if row.IsAI then Components.COLORS.TextMuted else Components.COLORS.TextDark
			nameLbl.TextScaled = true
			nameLbl.Parent = card

			local scoreLbl = Instance.new("TextLabel")
			scoreLbl.Size = UDim2.new(0.30, 0, 0, 24)
			scoreLbl.Position = UDim2.new(1, -14, 0.5, 0)
			scoreLbl.AnchorPoint = Vector2.new(1, 0.5)
			scoreLbl.BackgroundTransparency = 1
			scoreLbl.Font = Enum.Font.FredokaOne
			scoreLbl.TextXAlignment = Enum.TextXAlignment.Right
			scoreLbl.Text = formatLbScore(leaderboardCategory, row.Score or 0)
			scoreLbl.TextColor3 = accent
			scoreLbl.TextScaled = true
			scoreLbl.Parent = card
		end
	end

	-- Classement du serveur en direct (si plusieurs joueurs presents)
	if typeof(catData.ServerBoard) == "table" and #catData.ServerBoard > 1 then
		local srvTitle = Instance.new("TextLabel")
		srvTitle.Size = UDim2.new(1, -24, 0, 24)
		srvTitle.BackgroundTransparency = 1
		srvTitle.Font = Enum.Font.FredokaOne
		srvTitle.TextXAlignment = Enum.TextXAlignment.Left
		srvTitle.Text = "Classement du serveur en direct"
		srvTitle.TextColor3 = Components.COLORS.TextDark
		srvTitle.TextSize = 15
		srvTitle.Parent = content

		for _, sRow in ipairs(catData.ServerBoard) do
			local card = Components.CreateItemCard(content, 40, Components.COLORS.GreenBot)
			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.new(0.65, 0, 0, 22)
			lbl.Position = UDim2.new(0, 22, 0.5, 0)
			lbl.AnchorPoint = Vector2.new(0, 0.5)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.FredokaOne
			lbl.TextXAlignment = Enum.TextXAlignment.Left
			lbl.Text = string.format("#%d  %s", sRow.Rank, sRow.Name)
			lbl.TextColor3 = Components.COLORS.TextDark
			lbl.TextScaled = true
			lbl.Parent = card

			local sc = Instance.new("TextLabel")
			sc.Size = UDim2.new(0.28, 0, 0, 22)
			sc.Position = UDim2.new(1, -14, 0.5, 0)
			sc.AnchorPoint = Vector2.new(1, 0.5)
			sc.BackgroundTransparency = 1
			sc.Font = Enum.Font.FredokaOne
			sc.TextXAlignment = Enum.TextXAlignment.Right
			sc.Text = formatLbScore(leaderboardCategory, sRow.Score or 0)
			sc.TextColor3 = Components.COLORS.GreenBot
			sc.TextScaled = true
			sc.Parent = card
		end
	end
end

function BestiaryPanel.Render(
	content: ScrollingFrame,
	state: any,
	worldData: any?,
	activeTab: string,
	onSelectTab: (tabId: string) -> (),
	onAction: (action: string, payload: any) -> (),
	onRefresh: () -> ()
)
	local tab = if activeTab == "Quests" or activeTab == "Leaderboard" then activeTab else "Bestiary"

	local questDot = state.CanClaimStreak == true
	if not questDot and typeof(state.DailyQuests) == "table" then
		local dProg = state.DailyProgress or {}
		local dClaim = state.DailyClaimed or {}
		for _, dq in ipairs(state.DailyQuests) do
			if not dClaim[dq.Id] and (dProg[dq.StatKey] or 0) >= dq.Target then
				questDot = true
				break
			end
		end
	end

	Components.CreateTabBar(content, {
		{ Id = "Bestiary", Label = "Bestiaire" },
		{ Id = "Quests", Label = "Quêtes", HasDot = questDot },
		{ Id = "Leaderboard", Label = "Classement" },
	}, tab, onSelectTab)

	if tab == "Quests" then
		renderQuestsTab(content, state, onAction)
	elseif tab == "Leaderboard" then
		renderLeaderboardTab(content, worldData, onRefresh)
	else
		renderBestiaryTab(content, state, onRefresh)
	end
end

return BestiaryPanel
