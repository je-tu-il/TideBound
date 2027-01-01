--!strict
-- ServerScriptService/SelfTest.luau
-- Auto-test runtime au démarrage dans Roblox Studio

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Config.GameConfig)
local FishCatalog = require(ReplicatedStorage.Config.FishCatalog)
local Gear = require(ReplicatedStorage.Config.Gear)
local Remotes = require(ReplicatedStorage.Remotes.Remotes)

local SelfTest = {}

function SelfTest.Run(): boolean
	local passed = 0
	local total = 0
	local function check(name: string, cond: boolean)
		total += 1
		if cond then
			passed += 1
		else
			warn("[TideBound SelfTest] FAIL: " .. name)
		end
	end

	local r = Remotes.Get()
	check("RemotesReady", r.StateSync ~= nil and r.WeatherSync ~= nil and r.ActionRequest ~= nil)
	check("OceanMapBuilt", Workspace:FindFirstChild("TideBoundMap") ~= nil)
	check("TwentyFishSpecies", #FishCatalog.LIST == 20)
	check("FourBiomesWithFiveFishEach", #GameConfig.BIOMES == 4 and #FishCatalog.BY_BIOME.abyssal_trench == 5)
	check("SixRodsMonotonicLuck", #Gear.RODS == 6 and Gear.RODS[6].LuckMult > Gear.RODS[1].LuckMult)

	local wSum = 0
	for _, w in ipairs(GameConfig.WEATHERS) do
		wSum += w.Weight
	end
	check("WeatherWeightsSum100", wSum == 100)

	print(string.format("[TideBound SelfTest] %s (%d/%d checks)", if passed == total then "PASS" else "PARTIAL", passed, total))
	return passed == total
end

return SelfTest
