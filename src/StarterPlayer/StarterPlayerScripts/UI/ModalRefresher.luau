--!strict
-- UI/ModalRefresher.luau
-- Redessine un menu ouvert quand les donnees serveur changent, SANS avaler les clics :
-- regroupe les demandes, attend que le doigt/la souris soit relache, conserve le defilement.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ModalRefresher = {}

export type Refresher = {
	Request: (urgent: boolean) -> (),
	RequestForState: (state: any, volatileKeys: { [string]: boolean }) -> (),
	Cancel: () -> (),
}

local function describe(value: any, skip: { [string]: boolean }?): string
	if typeof(value) ~= "table" then
		return tostring(value)
	end
	local parts: { string } = {}
	for k, v in pairs(value) do
		if not (skip and skip[tostring(k)]) then
			table.insert(parts, tostring(k) .. "=" .. describe(v, nil))
		end
	end
	table.sort(parts)
	return "{" .. table.concat(parts, ",") .. "}"
end

-- slowSeconds : delai mini entre deux redessins quand seules des valeurs volatiles ont bouge (monnaies, chronos)
function ModalRefresher.Create(getContent: () -> ScrollingFrame?, render: () -> (), slowSeconds: number): Refresher
	local dueAt: number? = nil
	local lastRender = 0
	local lastSignature = ""
	local pressed = 0
	local lastRelease = 0

	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch
	end
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if isPointer(input) then
			pressed += 1
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if isPointer(input) then
			pressed = math.max(0, pressed - 1)
			lastRelease = os.clock()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		pressed = 0
	end)

	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if not dueAt or now < dueAt or pressed > 0 or now - lastRelease < 0.15 then
			return
		end
		dueAt = nil
		lastRender = now
		local content = getContent()
		local scroll = if content then content.CanvasPosition else Vector2.zero
		render()
		if content then
			content.CanvasPosition = scroll
			task.defer(function()
				RunService.Heartbeat:Wait()
				if content.Parent and content.CanvasPosition.Y < scroll.Y then
					content.CanvasPosition = scroll
				end
			end)
		end
	end)

	local function request(urgent: boolean)
		local due = if urgent then os.clock() + 0.05 else math.max(os.clock() + 0.05, lastRender + slowSeconds)
		dueAt = if dueAt then math.min(dueAt, due) else due
	end

	return {
		Request = request,
		RequestForState = function(state: any, volatileKeys: { [string]: boolean })
			local signature = describe(state, volatileKeys)
			local changed = signature ~= lastSignature
			lastSignature = signature
			request(changed)
		end,
		Cancel = function()
			dueAt = nil
		end,
	}
end

return ModalRefresher
