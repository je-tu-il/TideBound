--!strict
-- ReplicatedStorage/Modules/FormatNumber.luau

local FormatNumber = {}

local SUFFIXES = { "", "K", "M", "B", "T" }

function FormatNumber.Abbreviate(value: number): string
	if value ~= value then
		return "0"
	end
	local absVal = math.abs(value)
	local sign = if value < 0 then "-" else ""
	if absVal < 1000 then
		return sign .. tostring(math.floor(absVal + 0.5))
	end
	local tier = math.clamp(math.floor(math.log10(absVal) / 3), 1, #SUFFIXES - 1)
	local scaled = absVal / (1000 ^ tier)
	local formatted = if scaled >= 100 then string.format("%.0f", scaled) elseif scaled >= 10 then string.format("%.1f", scaled) else string.format("%.2f", scaled)
	formatted = string.gsub(formatted, "%.0+$", "")
	formatted = string.gsub(formatted, "(%.%d-)0+$", "%1")
	return sign .. formatted .. SUFFIXES[tier + 1]
end

function FormatNumber.FormatWeight(kg: number): string
	if kg >= 100 then
		return string.format("%.0f kg", kg)
	end
	return string.format("%.1f kg", kg)
end

function FormatNumber.FormatTime(totalSeconds: number): string
	local secs = math.max(0, math.floor(totalSeconds + 0.5))
	if secs >= 3600 then
		local h = math.floor(secs / 3600)
		local m = math.floor((secs % 3600) / 60)
		return string.format("%dh %02dm", h, m)
	end
	return string.format("%02d:%02d", math.floor(secs / 60), secs % 60)
end

return FormatNumber
