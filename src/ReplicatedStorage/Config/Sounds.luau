--!strict
-- Sons verifies dans Studio (chargement et duree). Genere par ROBLOX_ATELIER/integrer.py
export type SoundEntry = { Id: string, Volume: number, Pitch: number }

local Sounds: { [string]: SoundEntry } = {
	Cast = { Id = "rbxassetid://135315310485417", Volume = 0.5, Pitch = 1 },
	Splash = { Id = "rbxassetid://126105529228330", Volume = 0.5, Pitch = 1 },
	Bite = { Id = "rbxassetid://107978604605265", Volume = 0.5, Pitch = 1 },
	Reel = { Id = "rbxassetid://79404754846319", Volume = 0.5, Pitch = 1 },
	Catch = { Id = "rbxassetid://112485797063762", Volume = 0.5, Pitch = 1 },
	Rare = { Id = "rbxassetid://1848281810", Volume = 0.5, Pitch = 1 },
	Escape = { Id = "rbxassetid://2390695935", Volume = 0.5, Pitch = 1 },
	Coin = { Id = "rbxassetid://135483737426662", Volume = 0.5, Pitch = 1 },
	Click = { Id = "rbxassetid://88442833509532", Volume = 0.5, Pitch = 1 },
	Error = { Id = "rbxassetid://91501650514390", Volume = 0.5, Pitch = 1 },
	Musique = { Id = "rbxassetid://1839886740", Volume = 0.18, Pitch = 1 },
}

return Sounds
