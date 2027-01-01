# Assets Manifest — TideBound

Ce document recense les **4 Hero Assets 3D** générés sur GPU Kaggle (**≤ 8 000 triangles**, pivot `Y = 0`) et les **assets UI** du jeu **TideBound**.

---

## 1. Hero Assets 3D (`assets/3d/`)

> **Import en 30 secondes dans Roblox Studio :**
> 1. Ouvre `TideBound.rbxl` dans Roblox Studio.
> 2. Clique sur **Import 3D** et sélectionne les fichiers `*_roblox.glb` (ou `.obj`) dans `assets/3d/`.
> 3. Renomme chaque modèle selon la colonne **Nom dans CustomModels** et glisse-le dans **`ReplicatedStorage → CustomModels`**.
> 4. Lance **Play (`F5`)** : `AssetLoader.luau` active automatiquement tes modèles 3D !

| Asset | Fichiers (`assets/3d/`) | Nom dans `ReplicatedStorage/CustomModels` | Dimensions cibles (studs) | Rôle & Emplacement |
|---|---|---|---|---|
| **Fishing Rod** | `fishing_rod_roblox.glb` / `.obj` | `FishingRod` | `5.5` studs | Canne à pêche équipée par le joueur (`Economy.luau`) |
| **Wooden Boat** | `wooden_boat_roblox.glb` / `.obj` | `WoodenBoat` | `11.0` studs | Barques amarrées aux quais des 4 biomes (`MapBuilder.luau`) |
| **Treasure Anchor** | `treasure_anchor_roblox.glb` / `.obj` | `TreasureAnchor` | `6.5` studs | Ancre dorée repère près du Marchand (`MapBuilder.luau`) |
| **Abyssal Leviathan** | `abyssal_leviathan_roblox.glb` / `.obj` | `AbyssalLeviathan` | `13.0` studs | Statue trophée du Léviathan sur la Fosse Abyssale (`MapBuilder.luau`) |

---

## 2. Assets UI (`assets/ui/`)

| Fichier | Dimensions | Rôle |
|---|---|---|
| `thumbnail.png` | 1280 × 720 | Miniature officielle du jeu (Roblox Creator Hub & README) |
| `icon_rod.png` | 512 × 512 | Icône Cannes & Boutique |
| `icon_fish.png` | 512 × 512 | Icône Sac & Poissons |
| `icon_pearl.png` | 512 × 512 | Icône Perles |
| `icon_aurora.png` | 512 × 512 | Icône Météo Aurore Boréale |
| `icon_island.png` | 512 × 512 | Icône Biomes Maritimes |
