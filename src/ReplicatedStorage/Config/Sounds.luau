--!strict
-- ReplicatedStorage/Config/Sounds.luau
-- Table centralisée des SFX de TideBound

export type SoundEntry = {
	Id: string,
	Volume: number,
	Pitch: number,
}

local Sounds: { [string]: SoundEntry } = {
	CastSplash = { Id = "rbxassetid://9114221735", Volume = 0.48, Pitch = 0.92 },
	BiteAlert = { Id = "rbxassetid://9114222045", Volume = 0.68, Pitch = 1.35 },
	CatchSuccess = { Id = "rbxassetid://9114224810", Volume = 0.70, Pitch = 1.10 },
	CatchMythic = { Id = "rbxassetid://9114224899", Volume = 0.85, Pitch = 1.0 },
	FishEscape = { Id = "rbxassetid://9114221580", Volume = 0.50, Pitch = 0.80 },
	SellCoins = { Id = "rbxassetid://9114224721", Volume = 0.60, Pitch = 1.12 },
	WeatherShift = { Id = "rbxassetid://9114224609", Volume = 0.50, Pitch = 0.90 },
	UIClick = { Id = "rbxassetid://6895079853", Volume = 0.35, Pitch = 1.1 },
	Error = { Id = "rbxassetid://9114221580", Volume = 0.45, Pitch = 0.85 },
}

return Sounds
