--!strict
-- ReplicatedStorage/Config/Localization.luau
-- Textes FR propres de TideBound (sans emojis)

local Localization = {}

local STRINGS: { [string]: string } = {
	GameTitle = "TIDEBOUND",
	Coins = "Pièces",
	Pearls = "Perles",
	Bag = "Sac",
	Gear = "Matériel",
	World = "Monde",
	Journal = "Journal",
	Rods = "Cannes",
	Islands = "Îles",
	Bestiary = "Bestiaire",
	CastHold = "LANCER",
	CastCharging = "RELÂCHE !",
	CastingWait = "En attente...",
	BiteNow = "ÇA MORD !",
	ReelHint = "Maintiens pour garder le poisson dans le vert !",
	FishCaught = "BELLE PRISE !",
	NewRecord = "NOUVEAU RECORD !",
	FishEscaped = "Le poisson s'est échappé !",
	SellAll = "Tout vendre",
	SellOne = "Vendre",
	Favorite = "Gardé",
	Unfavorite = "Garder",
	BagEmpty = "Ton sac est vide ! Va sur le ponton et maintiens Lancer.",
	Equip = "Équiper",
	Equipped = "Équipée",
	Unlock = "Débloquer",
	GoThere = "Y aller",
	BestiaryBonus = "Bonus de vente",
	Undiscovered = "???",
	Continue = "Continuer",
	ToastSold = "Poissons vendus : +",
	ToastNothingToSell = "Aucun poisson à vendre !",
	ToastNotEnoughCoins = "Pas assez de Pièces !",
	ToastNotEnoughPearls = "Pas assez de Perles !",
	ToastBagFull = "Ton sac est plein ! Vends tes poissons au Marchand.",
	ToastPurchased = "Nouvelle canne achetée !",
	ToastEquipped = "Canne équipée !",
	ToastBiomeUnlocked = "Nouvelle île débloquée !",
	ToastQuestClaimed = "Objectif terminé !",
	ToastTooFarWater = "Avance au bord de l'eau ou sur le ponton pour pêcher !",
	ToastBaitBought = "Appâts achetés !",
	ToastBaitEquipped = "Appât équipé !",
	ToastEnchantRolled = "Canne enchantée : ",
	ToastRebirthDone = "Nouvelle Marée accomplie !",
	ToastTalentBought = "Talent des Marées débloqué !",
	ToastAquariumCollected = "Gains de l'aquarium : +",
	ToastOrderDelivered = "Commande livrée : +",
	ToastStreakClaimed = "Série du jour réclamée !",
	ToastDailyClaimed = "Quête du jour réclamée !",
	RarityCommon = "Commun",
	RarityUncommon = "Peu Commun",
	RarityRare = "Rare",
	RarityEpic = "Épique",
	RarityLegendary = "Légendaire",
	RarityMythic = "Mythique",
}

function Localization.Get(_lang: string?, key: string): string
	return STRINGS[key] or key
end

function Localization.GetRarity(_lang: string?, rarity: string): string
	return STRINGS["Rarity" .. rarity] or rarity
end

return Localization
