--!strict
-- ReplicatedStorage/Remotes/Remotes.luau

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

export type RemoteSet = {
	Folder: Folder,
	StateSync: RemoteEvent,
	WeatherSync: RemoteEvent,
	EffectBroadcast: RemoteEvent,
	ActionRequest: RemoteFunction,
}

local Remotes = {}
local cached: RemoteSet? = nil

local function ensureEvent(parent: Folder, name: string): RemoteEvent
	local e = parent:FindFirstChild(name)
	if e and e:IsA("RemoteEvent") then
		return e
	end
	local n = Instance.new("RemoteEvent")
	n.Name = name
	n.Parent = parent
	return n
end

local function ensureFunction(parent: Folder, name: string): RemoteFunction
	local f = parent:FindFirstChild(name)
	if f and f:IsA("RemoteFunction") then
		return f
	end
	local n = Instance.new("RemoteFunction")
	n.Name = name
	n.Parent = parent
	return n
end

function Remotes.Get(): RemoteSet
	if cached then
		return cached
	end
	if RunService:IsServer() then
		local folder = ReplicatedStorage:FindFirstChild("RemoteEvents")
		if not folder or not folder:IsA("Folder") then
			folder = Instance.new("Folder")
			folder.Name = "RemoteEvents"
			folder.Parent = ReplicatedStorage
		end
		cached = {
			Folder = folder :: Folder,
			StateSync = ensureEvent(folder :: Folder, "StateSync"),
			WeatherSync = ensureEvent(folder :: Folder, "WeatherSync"),
			EffectBroadcast = ensureEvent(folder :: Folder, "EffectBroadcast"),
			ActionRequest = ensureFunction(folder :: Folder, "ActionRequest"),
		}
		return cached :: RemoteSet
	else
		local folder = ReplicatedStorage:WaitForChild("RemoteEvents") :: Folder
		cached = {
			Folder = folder,
			StateSync = folder:WaitForChild("StateSync") :: RemoteEvent,
			WeatherSync = folder:WaitForChild("WeatherSync") :: RemoteEvent,
			EffectBroadcast = folder:WaitForChild("EffectBroadcast") :: RemoteEvent,
			ActionRequest = folder:WaitForChild("ActionRequest") :: RemoteFunction,
		}
		return cached :: RemoteSet
	end
end

return Remotes
