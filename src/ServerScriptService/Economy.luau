--!strict
-- ServerScriptService/Economy.luau
-- Gestionnaire serveur autoritaire de toutes les actions :
-- peche, vente, cannes, appats, enchantements, iles, aquarium (plafond 4h),
-- renaissance « Nouvelle maree », arbre de Perles, quetes, serie 7 jours,
-- commandes du marchand, monde/tournoi et classements.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local ProgressionLogic = require(ReplicatedStorage.Modules.ProgressionLogic)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local FishingService = require(script.Parent.FishingService)
local WorldEventsService = require(script.Parent.WorldEventsService)
local TournamentService = require(script.Parent.TournamentService)
local LeaderboardService = require(script.Parent.LeaderboardService)

local Economy = {}

function Economy.ApplyRodVisual(player: Player)
	local d = DataManager.Get(player)
	local char = player.Character
	if not d or not char then
		return
	end
	local humanoid = char:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")

	for _, cont in ipairs({ char, backpack }) do
		if cont then
			for _, ch in ipairs(cont:GetChildren()) do
				if ch:IsA("Tool") and ch:GetAttribute("IsTideRod") then
					ch:Destroy()
				end
			end
		end
	end

	local rod = Gear.RODS_BY_ID[d.EquippedRod] or Gear.RODS[1]
	local tool = AssetLoader.CreateFishingRodTool(rod.NameFR, rod.RodColor, rod.AccentColor)
	tool:SetAttribute("IsTideRod", true)
	if backpack then
		tool.Parent = backpack
		if humanoid then
			pcall(function()
				humanoid:EquipTool(tool)
			end)
		end
	end
end

local function handleAction(player: Player, action: string, payload: any): { Ok: boolean, Code: string, Data: any? }
	local d = DataManager.Get(player)
	if not d then
		return { Ok = false, Code = "NoData" }
	end
	if typeof(action) ~= "string" then
		return { Ok = false, Code = "InvalidAction" }
	end
	DataManager.EnsureTimeRollovers(d)

	if action == "GetState" then
		return {
			Ok = true,
			Code = "OK",
			Data = DataManager.BuildClientPayload(player),
		}

	elseif action == "GetWorldSnapshot" then
		return {
			Ok = true,
			Code = "OK",
			Data = {
				World = WorldEventsService.GetSnapshot(),
				Tournament = TournamentService.GetSnapshot(),
				Leaderboards = LeaderboardService.GetSnapshotForPlayer(player),
			},
		}

	elseif action == "StartCast" then
		local power = if typeof(payload) == "table" then payload.Power else payload
		local aimDir = if typeof(payload) == "table" then payload.AimDir else nil
		local ok, code, data = FishingService.StartCast(player, power, aimDir)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "CompleteCatch" and typeof(payload) == "table" then
		local ok, code, data = FishingService.CompleteCatch(player, payload.Success == true)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "SellAllFish" then
		local totalCoins = 0
		local soldCount = 0
		local kept: { DataManager.CaughtFish } = {}
		for _, item in ipairs(d.Inventory) do
			if item.Favorite then
				table.insert(kept, item)
			else
				totalCoins += item.ValueCoins
				soldCount += 1
			end
		end
		if soldCount == 0 then
			return { Ok = false, Code = "NothingToSell" }
		end
		d.Inventory = kept
		d.Coins += totalCoins
		d.TotalSold += soldCount
		DataManager.IncrementDailyProgress(player, "DailySold", soldCount)
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		Remotes.Get().EffectBroadcast:FireAllClients("FishSold", {
			PlayerUserId = player.UserId,
			Coins = totalCoins,
		})
		return { Ok = true, Code = "SoldAll", Data = { Coins = totalCoins, Count = soldCount } }

	elseif action == "SellOneFish" then
		local uid = if typeof(payload) == "string" then payload else ""
		for i, item in ipairs(d.Inventory) do
			if item.Uid == uid and not item.Favorite then
				table.remove(d.Inventory, i)
				d.Coins += item.ValueCoins
				d.TotalSold += 1
				DataManager.IncrementDailyProgress(player, "DailySold", 1)
				DataManager.MarkDirty(player)
				DataManager.SyncClient(player)
				Remotes.Get().EffectBroadcast:FireAllClients("FishSold", {
					PlayerUserId = player.UserId,
					Coins = item.ValueCoins,
				})
				return { Ok = true, Code = "SoldAll", Data = { Coins = item.ValueCoins, Count = 1 } }
			end
		end
		return { Ok = false, Code = "NothingToSell" }

	elseif action == "ToggleFavorite" then
		local uid = if typeof(payload) == "string" then payload else ""
		for _, item in ipairs(d.Inventory) do
			if item.Uid == uid then
				item.Favorite = not item.Favorite
				DataManager.MarkDirty(player)
				DataManager.SyncClient(player)
				return { Ok = true, Code = "FavToggled" }
			end
		end
		return { Ok = false, Code = "NotFound" }

	elseif action == "ToggleAutoSellCommon" then
		if (d.Talents.auto_sell_common or 0) < 1 then
			return { Ok = false, Code = "Locked" }
		end
		d.AutoSellCommonEnabled = not d.AutoSellCommonEnabled
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "Toggled", Data = { Enabled = d.AutoSellCommonEnabled } }

	elseif action == "BuyOrEquipRod" then
		local rodId = if typeof(payload) == "string" then payload else ""
		local rod = Gear.RODS_BY_ID[rodId]
		if not rod then
			return { Ok = false, Code = "InvalidRod" }
		end
		if d.OwnedRods[rodId] then
			d.EquippedRod = rodId
			DataManager.MarkDirty(player)
			Economy.ApplyRodVisual(player)
			DataManager.SyncClient(player)
			return { Ok = true, Code = "Equipped" }
		end
		if d.Coins < rod.CostCoins then
			return { Ok = false, Code = "NotEnoughCoins" }
		end
		d.Coins -= rod.CostCoins
		d.OwnedRods[rodId] = true
		d.EquippedRod = rodId
		DataManager.MarkDirty(player)
		Economy.ApplyRodVisual(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "Purchased" }

	elseif action == "BuyBait" then
		local baitId = if typeof(payload) == "string" then payload else ""
		local bait = Gear.BAITS_BY_ID[baitId]
		if not bait then
			return { Ok = false, Code = "InvalidBait" }
		end
		if d.Coins < bait.CostCoins then
			return { Ok = false, Code = "NotEnoughCoins" }
		end
		d.Coins -= bait.CostCoins
		d.Baits[baitId] = (d.Baits[baitId] or 0) + bait.PackSize
		if d.EquippedBait == "" then
			d.EquippedBait = baitId
		end
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "BaitBought", Data = { BaitId = baitId, Qty = bait.PackSize } }

	elseif action == "EquipBait" then
		local baitId = if typeof(payload) == "string" then payload else ""
		if baitId == "" or d.EquippedBait == baitId then
			d.EquippedBait = ""
			DataManager.MarkDirty(player)
			DataManager.SyncClient(player)
			return { Ok = true, Code = "BaitEquipped", Data = { BaitId = "" } }
		end
		if not Gear.BAITS_BY_ID[baitId] or (d.Baits[baitId] or 0) <= 0 then
			return { Ok = false, Code = "NoBait" }
		end
		d.EquippedBait = baitId
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "BaitEquipped", Data = { BaitId = baitId } }

	elseif action == "RollEnchant" then
		if d.Coins < Gear.ENCHANT_COST then
			return { Ok = false, Code = "NotEnoughCoins" }
		end
		local rodId = d.EquippedRod
		if not Gear.RODS_BY_ID[rodId] then
			return { Ok = false, Code = "InvalidRod" }
		end
		d.Coins -= Gear.ENCHANT_COST
		local rolled = ProgressionLogic.RollEnchant()
		d.RodEnchants[rodId] = rolled.Id
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "EnchantRolled", Data = { EnchantId = rolled.Id, NameFR = rolled.NameFR } }

	elseif action == "UnlockBiome" then
		local biomeId = if typeof(payload) == "string" then payload else ""
		local biome = GameConfig.BIOMES_BY_ID[biomeId]
		if not biome then
			return { Ok = false, Code = "InvalidBiome" }
		end
		if d.UnlockedBiomes[biomeId] then
			return { Ok = true, Code = "AlreadyUnlocked" }
		end
		if d.Coins < biome.UnlockCost then
			return { Ok = false, Code = "NotEnoughCoins" }
		end
		d.Coins -= biome.UnlockCost
		d.UnlockedBiomes[biomeId] = true
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "BiomeUnlocked", Data = { NameFR = biome.NameFR } }

	elseif action == "TeleportBiome" then
		local biomeId = if typeof(payload) == "string" then payload else ""
		local biome = GameConfig.BIOMES_BY_ID[biomeId]
		if not biome or not d.UnlockedBiomes[biomeId] then
			return { Ok = false, Code = "LockedBiome" }
		end
		d.CurrentBiome = biomeId
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(biome.SpawnPos + Vector3.new(0, 1.5, 0))
		end
		DataManager.SyncClient(player)
		return { Ok = true, Code = "Teleported" }

	elseif action == "ClaimQuest" then
		local qId = if typeof(payload) == "string" then payload else ""
		local qDef: GameConfig.QuestDef? = nil
		for _, q in ipairs(GameConfig.QUESTS) do
			if q.Id == qId then
				qDef = q
				break
			end
		end
		if not qDef or d.ClaimedQuests[qId] then
			return { Ok = false, Code = "InvalidQuest" }
		end
		local prog = 0
		if qDef.StatKey == "TotalCaught" then
			prog = d.TotalCaught
		elseif qDef.StatKey == "TotalSold" then
			prog = d.TotalSold
		elseif qDef.StatKey == "RodsOwnedCount" then
			prog = DataManager.GetRodsOwnedCount(d)
		elseif qDef.StatKey == "BiomesUnlockedCount" then
			prog = DataManager.GetBiomesUnlockedCount(d)
		elseif qDef.StatKey == "BestiaryCount" then
			prog = DataManager.GetBestiaryCount(d)
		elseif qDef.StatKey == "Rebirths" then
			prog = d.Rebirths
		end
		if prog < qDef.Target then
			return { Ok = false, Code = "NotCompleted" }
		end
		d.ClaimedQuests[qId] = true
		d.Coins += qDef.RewardCoins
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "QuestClaimed", Data = { Coins = qDef.RewardCoins } }

	elseif action == "ClaimDailyQuest" then
		local dqId = if typeof(payload) == "string" then payload else ""
		local today = ProgressionLogic.GetDayKey()
		local activeDaily = ProgressionLogic.GenerateDailyQuests(today)
		local qDef: GameConfig.DailyQuestTemplate? = nil
		for _, q in ipairs(activeDaily) do
			if q.Id == dqId then
				qDef = q
				break
			end
		end
		if not qDef or d.DailyClaimed[dqId] then
			return { Ok = false, Code = "InvalidQuest" }
		end
		local prog = d.DailyProgress[qDef.StatKey] or 0
		if prog < qDef.Target then
			return { Ok = false, Code = "NotCompleted" }
		end
		d.DailyClaimed[dqId] = true
		local mult = ProgressionLogic.GetRebirthValueMult(d.Rebirths)
		local coinsWon = math.floor(qDef.RewardCoins * mult)
		d.Coins += coinsWon
		if Gear.BAITS_BY_ID[qDef.RewardBaitId] then
			d.Baits[qDef.RewardBaitId] = (d.Baits[qDef.RewardBaitId] or 0) + qDef.RewardBaitQty
		end

		-- Bonus 1 Perle si les 3 quetes du jour sont toutes reclamees !
		local allDone = true
		for _, q in ipairs(activeDaily) do
			if not d.DailyClaimed[q.Id] then
				allDone = false
				break
			end
		end
		local bonusPearl = 0
		if allDone then
			d.Pearls += 1
			bonusPearl = 1
		end

		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "DailyClaimed", Data = { Coins = coinsWon, BonusPearl = bonusPearl } }

	elseif action == "ClaimDailyStreak" then
		local today = ProgressionLogic.GetDayKey()
		if d.StreakLastClaimDay >= today then
			return { Ok = false, Code = "AlreadyClaimed" }
		end
		if d.StreakLastClaimDay == today - 1 then
			d.StreakDay = (d.StreakDay % 7) + 1
		else
			d.StreakDay = 1
		end
		d.StreakLastClaimDay = today

		local rw = GameConfig.STREAK_REWARDS[d.StreakDay] or GameConfig.STREAK_REWARDS[1]
		local coinsWon = math.floor(rw.Coins * ProgressionLogic.GetRebirthValueMult(d.Rebirths))
		d.Coins += coinsWon
		if rw.BaitId and Gear.BAITS_BY_ID[rw.BaitId] and rw.BaitQty > 0 then
			d.Baits[rw.BaitId] = (d.Baits[rw.BaitId] or 0) + rw.BaitQty
		end
		if rw.Pearls > 0 then
			d.Pearls += rw.Pearls
		end

		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "StreakClaimed", Data = { Day = d.StreakDay, Coins = coinsWon, Pearls = rw.Pearls } }

	elseif action == "FulfillMerchantOrder" then
		local orderId = if typeof(payload) == "string" then payload else ""
		local win = ProgressionLogic.GetOrderWindowKey()
		local orders = ProgressionLogic.GenerateMerchantOrders(win)
		local orderDef: ProgressionLogic.MerchantOrder? = nil
		for _, o in ipairs(orders) do
			if o.Id == orderId then
				orderDef = o
				break
			end
		end
		if not orderDef or d.MerchantOrdersDone[orderId] then
			return { Ok = false, Code = "InvalidOrder" }
		end

		-- Cherche le premier poisson compatible (non favori) le moins cher dans le sac pour ne pas sacrifier le plus rare
		local bestIdx: number? = nil
		local bestVal = math.huge
		for idx, item in ipairs(d.Inventory) do
			local fDef = FishCatalog.BY_ID[item.FishId]
			if ProgressionLogic.DoesFishMatchOrder(item, fDef, orderDef) and item.ValueCoins < bestVal then
				bestVal = item.ValueCoins
				bestIdx = idx
			end
		end
		if not bestIdx then
			return { Ok = false, Code = "NoMatchingFish" }
		end

		local delivered = table.remove(d.Inventory, bestIdx) :: DataManager.CaughtFish
		local payout = math.floor(delivered.ValueCoins * orderDef.ValueMult + orderDef.BonusCoins + 0.5)
		d.Coins += payout
		d.TotalSold += 1
		d.MerchantOrdersDone[orderId] = true
		if Gear.BAITS_BY_ID[orderDef.RewardBaitId] then
			d.Baits[orderDef.RewardBaitId] = (d.Baits[orderDef.RewardBaitId] or 0) + orderDef.RewardBaitQty
		end
		DataManager.IncrementDailyProgress(player, "DailyOrders", 1)
		DataManager.IncrementDailyProgress(player, "DailySold", 1)
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		Remotes.Get().EffectBroadcast:FireAllClients("FishSold", {
			PlayerUserId = player.UserId,
			Coins = payout,
		})
		return { Ok = true, Code = "OrderDelivered", Data = { Coins = payout } }

	elseif action == "AquariumAdd" then
		local uid = if typeof(payload) == "string" then payload else ""
		if #d.Aquarium >= GameConfig.AQUARIUM.MaxSlots then
			return { Ok = false, Code = "AquariumFull" }
		end
		-- Recolte d'abord les gains accumules avant de modifier les poissons exposes
		local now = os.time()
		local pending = ProgressionLogic.ComputeAquariumPending(d.Aquarium, d.AquariumLastCollectAt, now)
		if pending > 0 then
			d.Coins += pending
		end
		d.AquariumLastCollectAt = now

		for i, item in ipairs(d.Inventory) do
			if item.Uid == uid then
				table.remove(d.Inventory, i)
				table.insert(d.Aquarium, item)
				DataManager.MarkDirty(player)
				DataManager.SyncClient(player)
				return { Ok = true, Code = "AquariumUpdated" }
			end
		end
		return { Ok = false, Code = "NotFound" }

	elseif action == "AquariumRemove" then
		local uid = if typeof(payload) == "string" then payload else ""
		local bagCap = ProgressionLogic.GetBagCapacity(d.Talents)
		if #d.Inventory >= bagCap then
			return { Ok = false, Code = "BagFull" }
		end
		local now = os.time()
		local pending = ProgressionLogic.ComputeAquariumPending(d.Aquarium, d.AquariumLastCollectAt, now)
		if pending > 0 then
			d.Coins += pending
		end
		d.AquariumLastCollectAt = now

		for i, item in ipairs(d.Aquarium) do
			if item.Uid == uid then
				table.remove(d.Aquarium, i)
				table.insert(d.Inventory, item)
				DataManager.MarkDirty(player)
				DataManager.SyncClient(player)
				return { Ok = true, Code = "AquariumUpdated" }
			end
		end
		return { Ok = false, Code = "NotFound" }

	elseif action == "AquariumCollect" then
		local now = os.time()
		local pending = ProgressionLogic.ComputeAquariumPending(d.Aquarium, d.AquariumLastCollectAt, now)
		if pending <= 0 then
			return { Ok = false, Code = "NothingToCollect" }
		end
		d.Coins += pending
		d.AquariumLastCollectAt = now
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		Remotes.Get().EffectBroadcast:FireAllClients("FishSold", {
			PlayerUserId = player.UserId,
			Coins = pending,
		})
		return { Ok = true, Code = "AquariumCollected", Data = { Coins = pending } }

	elseif action == "PerformRebirth" then
		local bestiaryCount = DataManager.GetBestiaryCount(d)
		local canDo, cost = ProgressionLogic.CanRebirth(d.Coins, bestiaryCount, d.Rebirths)
		if not canDo then
			return { Ok = false, Code = "RebirthRequirementsNotMet", Data = { Cost = cost } }
		end

		-- Reset : pieces, cannes normales, iles et sac ; Garde : bestiaire, mutations, records, perles, talents, aquarium, appats, serie
		d.Rebirths += 1
		d.Pearls += GameConfig.REBIRTH.PearlsPerRebirth
		d.Coins = 0
		d.Inventory = {}
		d.OwnedRods = { wooden_rod = true }
		d.EquippedRod = "wooden_rod"
		if (d.Talents.starter_rod_2 or 0) >= 1 then
			d.OwnedRods.bamboo_rod = true
			d.EquippedRod = "bamboo_rod"
		end
		d.UnlockedBiomes = { sunlit_bay = true }
		d.CurrentBiome = "sunlit_bay"

		local bay = GameConfig.BIOMES_BY_ID.sunlit_bay
		local char = player.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(bay.SpawnPos + Vector3.new(0, 1.5, 0))
		end

		Economy.ApplyRodVisual(player)
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		Remotes.Get().EffectBroadcast:FireAllClients("GlobalAnnouncement", {
			Title = "NOUVELLE MARÉE !",
			Body = string.format("%s vient d'accomplir sa Renaissance #%d !", player.DisplayName, d.Rebirths),
			Kind = "Rebirth",
		})
		return { Ok = true, Code = "RebirthDone", Data = { Rebirths = d.Rebirths, Pearls = d.Pearls } }

	elseif action == "BuyTalent" then
		local talId = if typeof(payload) == "string" then payload else ""
		local tal = GameConfig.TALENTS_BY_ID[talId]
		if not tal then
			return { Ok = false, Code = "InvalidTalent" }
		end
		local curLvl = d.Talents[talId] or 0
		if curLvl >= tal.MaxLevel then
			return { Ok = false, Code = "MaxLevel" }
		end
		if d.Pearls < tal.CostPearls then
			return { Ok = false, Code = "NotEnoughPearls" }
		end
		d.Pearls -= tal.CostPearls
		d.Talents[talId] = curLvl + 1
		if talId == "starter_rod_2" and not d.OwnedRods.bamboo_rod then
			d.OwnedRods.bamboo_rod = true
		end
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "TalentBought", Data = { TalentId = talId, Level = d.Talents[talId] } }
	end

	return { Ok = false, Code = "UnknownAction" }
end

function Economy.Init()
	Remotes.Get().ActionRequest.OnServerInvoke = handleAction
end

return Economy
