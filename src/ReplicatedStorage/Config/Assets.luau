--!strict
-- ReplicatedStorage/Config/Assets.luau
-- Liste des modeles 3D attendus dans ReplicatedStorage.Assets (voir tmp/liste_TideBound.json).
-- Pivot au sol. Si un modele manque, AssetLoader fournit un repli procedural en SmoothPlastic.

local Assets = {}

Assets.FOLDER_NAME = "Assets"

Assets.EXPECTED_MODELS = {
	"PalmTree",
	"FishHut",
	"RodStall",
	"Lighthouse",
	"Boat",
	"RockLarge",
	"Crate",
	"FishingRod",
	"FishSmall",
	"FishBlue",
	"FishPuffer",
	"FishShark",
	"FishGolden",
}

return Assets
