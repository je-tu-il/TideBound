--!strict
-- ReplicatedStorage/Config/Assets.luau
-- Registre des 4 Hero Assets 3D IA de TideBound

export type ModelRegistryEntry = {
	FolderName: string,
	SourceFile: string,
	TargetStudSize: number,
	Role: string,
}

local Assets = {}

Assets.CUSTOM_MODELS_FOLDER = "CustomModels"

Assets.HERO_MODELS = {
	FishingRod = {
		FolderName = "FishingRod",
		SourceFile = "assets/3d/fishing_rod_roblox.glb",
		TargetStudSize = 5.5,
		Role = "Canne à pêche équipée par le joueur",
	},
	WoodenBoat = {
		FolderName = "WoodenBoat",
		SourceFile = "assets/3d/wooden_boat_roblox.glb",
		TargetStudSize = 11.0,
		Role = "Barques de pêche amarrées aux quais des 4 biomes",
	},
	TreasureAnchor = {
		FolderName = "TreasureAnchor",
		SourceFile = "assets/3d/treasure_anchor_roblox.glb",
		TargetStudSize = 6.5,
		Role = "Ancre dorée emblématique près du Marchand de Poissons",
	},
	AbyssalLeviathan = {
		FolderName = "AbyssalLeviathan",
		SourceFile = "assets/3d/abyssal_leviathan_roblox.glb",
		TargetStudSize = 13.0,
		Role = "Statue du Léviathan Abyssal sur la Fosse Abyssale",
	},
} :: { [string]: ModelRegistryEntry }

return Assets
