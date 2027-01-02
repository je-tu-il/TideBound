# Rapport — TideBound (Passe Rejouabilité & Compétition)

## Ce qui est fait

### 1. Poissons (37 espèces), Mutations & Bestiaire de collection
- `src/ReplicatedStorage/Config/FishCatalog.luau` :
  - **37 espèces** (12 à la Baie Ensoleillée, 12 au Lagon de Corail, 12 aux Abysses + 1 **Léviathan des Marées** Mythique pour l'événement boss), tout en conservant les **12 IDs d'origine** pour la compatibilité des sauvegardes.
  - Répartition par **île** (`BiomeId`), **météo** (`WeatherPref` : `Any`, `Clear`, `Rain`, `Fog`, `StarryNight`) et **moment** (`TimePref` : `Any`, `Day`, `Night`).
  - Variations visuelles des modèles existants dans `src/ReplicatedStorage/Modules/AssetLoader.luau` : teinte, échelle (`ScaleFactor`), **accessoires 3D** (`Crown`, `Horns`, `GlowOrb`, `Spikes`, `Whiskers`, `FinCrest`, `Pearl`) et petits accents de mutation (`< 0.45 stud`).
- **Mutations cumulées à la taille** (`GameConfig.luau` + `ProgressionLogic.luau`) :
  - **Brillant** (x2), **Doré** (x5), **Arc-en-ciel** (x15), **Abyssal** (x40).
  - Chaque prise dispose d'un nom complet (`FishCatalog.GetFullName`), d'un poids (kg), d'un prix calculé côté serveur et déclenche une **annonce globale** en cas de prise rare (`Epic`+, `Rainbow` ou `Abyssal`).
- **Bestiaire amélioré** (`BestiaryPanel.luau`) : filtres par île, aperçus 3D `ViewportFrame`, suivi des records de poids et des mutations collectées par espèce, et paliers de bonus permanent (+15% à +175% + 2% par mutation unique).

### 2. Tournois automatiques (toutes les 6 min, durée 90 s)
- `src/ServerScriptService/TournamentService.luau` & `ProgressionLogic.ComputeTournamentCatchPoints` :
  - Tournoi automatique toutes les 6 minutes (premier démarrage rapide à 45 s), durée 90 s, sans téléportation : on participe simplement en pêchant.
  - 4 thèmes tirés au sort : *Le plus lourd*, *Le plus de prises*, *Le plus de valeur*, *Espèce cible*.
  - **Score normalisé** (retire l'avantage brut de la canne) pour que les débutants puissent rivaliser.
  - Si moins de 4 humains sont présents, ajout de **3 rivaux IA étiquetés `(IA)`** aux scores simulés plausibles (battables environ une fois sur deux).
  - Podium Top 3 affiché et **récompense pour tous** les participants (Pièces + Appâts).

### 3. Météo cyclique & Événements maritimes visibles
- `src/ServerScriptService/WorldEventsService.luau` & `src/StarterPlayer/StarterPlayerScripts/EffectsController.luau` :
  - **4 météos visibles** : *Ciel Radieux*, *Pluie Tropicale* (particules de pluie autour du joueur), *Brume Marine* (`Atmosphere.Density <= 0.30`), *Nuit Étoilée* (éclairage nocturne doux et parfaitement lisible), modifiant les espèces et les probabilités.
  - **Banc de poissons** : zone bouillonnante visible devant le ponton (écume, éclaboussures, chance x2, mutations +50%, morsure plus rapide).
  - **Passage du Léviathan** : modèle 3D nageant en cercle devant le ponton avec combat en **3 phases** (faisable seul en 3 ferrages, plus rapide à plusieurs grâce aux PV partagés), récompensant tous les participants avec le **Léviathan des Marées** + Pièces + Appâts.
  - État météo, événement actif et compte à rebours tournoi affichés dans la pastille compacte du HUD.

### 4. 9 Cannes à capacité unique, 4 Appâts & 6 Enchantements
- `src/ReplicatedStorage/Config/Gear.luau`, `FishingService.luau`, `Economy.luau`, `RodsPanel.luau` :
  - **4 cannes d'origine conservées** + **5 nouvelles cannes** chacune dotée d'une vraie capacité :
    - *Canne Double-Marée* (28% Double Prise), *Canne Prismatique* (x2.5 Mutations), *Canne Harpon Éclair* (-35% durée de combat / morsure plus rapide), *Canne Nacrée Économe* (60% conservation d'appât), *Trident des Abysses* (mutation Abyssal possible partout + bonus dégâts Léviathan).
  - **4 Appâts** (*Ver Marin*, *Crevette Corail*, *Leurre Lumineux*, *Appât du Kraken*) achetables par lots de 5 ou repêchables aléatoirement (~16% par prise).
  - **6 Enchantements de canne** tirés en Pièces (300 Pièces) avec **chances exactes affichées** (somme = 100%) : *Chanceux (28%)*, *Vif (24%)*, *Colossal (18%)*, *Économe (14%)*, *Doré (10%)*, *Prismatique (6%)*.

### 5. Troisième île « Abysses » & Panneau 3D de Classement
- `src/ServerScriptService/MapBuilder.luau` :
  - **Île 3 « Abysses »** construite en `(-320, 0, -340)` (loin au nord-ouest, sans couper la vue entre la Baie et le Lagon) : basalte sombre mais lisible, arches bioluminescentes, petits cristaux lumineux (`< 2.2 studs`), ponton sombre, Marchand local, Barque de retour et **Autel Nouvelle Marée**.
  - **Panneau 3D des Records** (`LeaderboardBoardStation` avec `SurfaceGui` + `ProximityPrompt`) placé près de l'entrée du ponton de la Baie Ensoleillée.
  - Compatibilité runtime dans `applyRuntimeMapPatches` : ajoute automatiquement les Abysses et le Panneau 3D si `Workspace.Map` provient d'un `Map.rbxm` antérieur.

### 6. Renaissance « Nouvelle marée » & Arbre de Perles
- `Economy.luau` (`PerformRebirth`, `BuyTalent`), `ProgressionLogic.luau`, `IslandsPanel.luau` :
  - Récapitulatif clair avant validation (**Perdu** / **Gardé** / **Gagné**).
  - Remet à zéro Pièces, cannes normales, îles et sac ; conserve Bestiaire, mutations, records, aquarium, appâts, série et Perles.
  - Gains permanents cumulatifs sans plafond : **+50% valeur**, **+35% chance** et **+1 Perle** par renaissance.
  - **Arbre de Perles (5 talents)** : *Ferrage Rapide*, *Grand Sac (+20/rang)*, *Chance des Marées*, *Vente Auto Communs*, *Départ Bambou*.

### 7. Classements mondiaux, rivaux IA & Panneau 3D
- `src/ServerScriptService/LeaderboardService.luau` :
  - 3 classements via `OrderedDataStore` (`DailyHeaviest` remis à zéro à 0 h UTC, `AllTimeBestValue`, `AllTimeBestiary`) avec `pcall`, `UpdateAsync` max, throttling `>= 120 s` en lecture/écriture, et fallback mémoire complet en Studio.
  - Complété jusqu'à 10 par des rivaux fixes **étiquetés `(IA)`** (jamais écrits en DataStore) + affichage du **prochain rival à battre** + classement du serveur en direct + mise à jour périodique du **panneau 3D**.

### 8. Quêtes du jour, Série de 7 jours & Commandes du marchand
- **Quêtes du jour** : 3 tirées chaque jour (`os.time() // 86400`) parmi 12, +1 Perle bonus si les 3 sont complétées.
- **Série de 7 jours** : récompenses croissantes (Pièces, Appâts, +1 Perle au Jour 7), réclamable 1 fois par jour côté serveur.
- **Commandes du marchand** : 2 commandes renouvelées toutes les 10 minutes (`os.time() // 600`), livraison serveur-autoritaire (x2.0-2.3 valeur + prime + appâts).

### 9. Aquarium (6 poissons, gains hors ligne plafonnés à 4 h)
- Exposition de 6 poissons avec aperçus 3D `ViewportFrame`, revenus continus y compris hors ligne **strictement plafonnés à 4 heures (14 400 s)** via `ProgressionLogic.ComputeAquariumPending`.

### 10. Interface regroupée en 4 boutons de menu max
- `HUD.luau`, `UIController.luau`, `Components.luau` :
  - **4 boutons carrés arrondis** (`Sac`, `Matériel`, `Monde`, `Journal`) avec **points rouges de notification** lorsqu'une récompense/action est prête.
  - Sous-onglets propres dans chaque fenêtre modale (`ScrollingFrame` avec `AutomaticCanvasSize`, `ZIndexBehavior.Sibling`).
  - `src/ReplicatedStorage/Config/Sounds.luau` non modifié (aucun ID inventé).

---

## Liste exacte des champs de données ajoutés (`DataManager.luau`)
Tous les champs existants (`Coins`, `OwnedRods`, `EquippedRod`, `UnlockedBiomes`, `CurrentBiome`, `Inventory`, `Bestiary`, `BiggestCatchKg`, `TotalCaught`, `TotalSold`, `ClaimedQuests`) sont conservés et rétro-compatibles dans `reconcile`. En cas d'échec de lecture DataStore (`loadFailed`), le profil n'est jamais sauvegardé afin de ne jamais écraser une vraie sauvegarde.

Nouveaux champs dans `PlayerData` :
- `Pearls: number` (défaut `0`)
- `Rebirths: number` (défaut `0`)
- `Talents: { [string]: number }` (défaut `{}`)
- `RodEnchants: { [string]: string }` (défaut `{}`)
- `Baits: { [string]: number }` (défaut `{ worm_bait = 3 }`)
- `EquippedBait: string` (défaut `""`)
- `Aquarium: { CaughtFish }` (défaut `{}`)
- `AquariumLastCollectAt: number` (défaut `os.time()`)
- `BestiaryMutations: { [string]: { [string]: boolean } }` (défaut `{}`)
- `BestCatchValue: number` (défaut `0`)
- `DailyHeaviestKg: number` (défaut `0`)
- `DailyHeaviestDay: number` (défaut `os.time() // 86400`)
- `DailyDayKey: number` (défaut `os.time() // 86400`)
- `DailyProgress: { [string]: number }` (défaut `{}`)
- `DailyClaimed: { [string]: boolean }` (défaut `{}`)
- `StreakDay: number` (défaut `0`)
- `StreakLastClaimDay: number` (défaut `-1`)
- `MerchantOrderWindow: number` (défaut `os.time() // 600`)
- `MerchantOrdersDone: { [string]: boolean }` (défaut `{}`)
- `AutoSellCommonEnabled: boolean` (défaut `true`)

Champ ajouté dans `CaughtFish` :
- `Mutation: string` (défaut `"Normal"`)

---

## À supprimer
- Aucun fichier à supprimer.

## Ce qui n'a pas pu être vérifié
- Aucune commande terminal, compilation Rojo ni exécution Roblox Studio (Edit / Play) n'a été lancée (contrainte outils de fichiers uniquement).
- À vérifier lors de la prochaine passe Studio :
  - Exécution de `[TideBound SelfTest] PASS (14/14 checks)` dans la sortie serveur.
  - Rendu visuel de la 3e île *Abysses* (`-320, 0, -340`), du Panneau 3D de classement près du ponton de l'île 1, de la pluie / brume / nuit étoilée, du banc de poissons bouillonnant et du Léviathan 3D.
  - Lisibilité et absence de chevauchement du HUD et des 4 fenêtres à onglets en `1563x858` et `844x390`.
  - Flux complet de pêche avec appâts, mutations, double prise, aquarium, commandes, tournoi et Nouvelle Marée.
