--!strict
-- ServerScriptService/Economy.luau
-- Gestionnaire autoritaire des ActionRequest & équipement de la Canne à Pêche 3D

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local Gear = require(ReplicatedStorage.Config.Gear)
local AssetLoader = require(ReplicatedStorage.Modules.AssetLoader)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)
local DataManager = require(script.Parent.DataManager)
local FishingService = require(script.Parent.FishingService)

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

	if action == "GetState" then
		return {
			Ok = true,
			Code = "OK",
			Data = {
				Player = DataManager.BuildClientPayload(player),
				Weather = FishingService.GetWeatherPayload(),
			},
		}

	elseif action == "StartCast" then
		local ok, code, data = FishingService.StartCast(player)
		return { Ok = ok, Code = code, Data = data }

	elseif action == "CompleteCatch" and typeof(payload) == "table" then
		local ok, code, data = FishingService.CompleteCatch(player, payload.Success == true, payload.IsPerfect == true)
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
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "SoldAll", Data = { Coins = totalCoins, Count = soldCount } }

	elseif action == "SellOneFish" then
		local uid = if typeof(payload) == "string" then payload else ""
		for i, item in ipairs(d.Inventory) do
			if item.Uid == uid and not item.Favorite then
				table.remove(d.Inventory, i)
				d.Coins += item.ValueCoins
				d.TotalSold += 1
				DataManager.MarkDirty(player)
				DataManager.SyncClient(player)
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
		if d.Pearls < bait.CostPearls then
			return { Ok = false, Code = "NotEnoughPearls" }
		end
		d.Pearls -= bait.CostPearls
		d.Baits[baitId] = (d.Baits[baitId] or 0) + bait.PackQty
		d.EquippedBait = baitId
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "Purchased" }

	elseif action == "EquipBait" then
		local baitId = if typeof(payload) == "string" then payload else ""
		if baitId == "" then
			d.EquippedBait = ""
		elseif Gear.BAITS_BY_ID[baitId] and (d.Baits[baitId] or 0) > 0 then
			d.EquippedBait = baitId
		else
			return { Ok = false, Code = "NoBait" }
		end
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "Equipped" }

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
		return { Ok = true, Code = "BiomeUnlocked" }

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
			root.CFrame = CFrame.new(biome.DockEnd + Vector3.new(0, 6, 8))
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
		if qDef.StatKey == "TotalCaught" then prog = d.TotalCaught
		elseif qDef.StatKey == "PerfectCatches" then prog = d.PerfectCatches
		elseif qDef.StatKey == "TotalSold" then prog = d.TotalSold
		elseif qDef.StatKey == "BiomesUnlockedCount" then prog = DataManager.GetBiomesUnlockedCount(d)
		elseif qDef.StatKey == "BestiaryCount" then prog = DataManager.GetBestiaryCount(d)
		end
		if prog < qDef.Target then
			return { Ok = false, Code = "NotCompleted" }
		end
		d.ClaimedQuests[qId] = true
		d.Coins += qDef.RewardCoins
		d.Pearls += qDef.RewardPearls
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "QuestClaimed" }

	elseif action == "ClaimGift" then
		local gId = if typeof(payload) == "string" then payload else ""
		local gDef: GameConfig.GiftDef? = nil
		for _, g in ipairs(GameConfig.PLAYTIME_GIFTS) do
			if g.Id == gId then gDef = g break end
		end
		if not gDef or d.ClaimedGiftsSession[gId] then
			return { Ok = false, Code = "InvalidGift" }
		end
		if (os.clock() - d.SessionStartTime) < gDef.RequiredSeconds then
			return { Ok = false, Code = "NotReady" }
		end
		d.ClaimedGiftsSession[gId] = true
		d.Coins += gDef.RewardCoins
		d.Pearls += gDef.RewardPearls
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "GiftClaimed" }

	elseif action == "RedeemCode" then
		local raw = if typeof(payload) == "string" then payload else ""
		local code = string.upper((string.gsub(raw, "^%s*(.-)%s*$", "%1")))
		local cDef = GameConfig.PROMO_CODES[code]
		if not cDef then
			return { Ok = false, Code = "CodeInvalid" }
		end
		if d.RedeemedCodes[code] then
			return { Ok = false, Code = "CodeUsed" }
		end
		d.RedeemedCodes[code] = true
		d.Coins += cDef.Coins
		d.Pearls += cDef.Pearls
		if cDef.BaitId and cDef.BaitQty then
			d.Baits[cDef.BaitId] = (d.Baits[cDef.BaitId] or 0) + cDef.BaitQty
			d.EquippedBait = cDef.BaitId
		end
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "CodeRedeemed", Data = { DescFR = cDef.DescFR, DescEN = cDef.DescEN } }

	elseif action == "SetLanguage" then
		d.Language = if payload == "EN" then "EN" else "FR"
		DataManager.MarkDirty(player)
		DataManager.SyncClient(player)
		return { Ok = true, Code = "LangUpdated" }
	end

	return { Ok = false, Code = "UnknownAction" }
end

function Economy.Init()
	Remotes.Get().ActionRequest.OnServerInvoke = handleAction
end

return Economy
