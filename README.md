# TideBound — Stylized Roblox Fishing & Ocean Discovery RPG

![TideBound Thumbnail](assets/ui/thumbnail.png)

> **Un jeu Roblox de pêche & d'exploration maritime complet, testé automatiquement et 100% jouable dès l'ouverture dans Roblox Studio** (inspiré de *Fisch*) : mini-jeu interactif de barre de tension à 60 FPS, **20 espèces de poissons** (*Common* → *Secret Astral Leviathan*), **poids en kg**, **5 Mutations** (*Shiny*, *Golden*, *Aurora*, *Abyssal*), **4 biomes maritimes**, **Météo Dynamique Live** (dont **🌌 Aurore Boréale ×2.5 Chance**), **6 Cannes**, **4 Appâts**, **Bestiaire & records**, **Panneau 3D**, **10 Quêtes**, **Cadeaux**, **Codes Promo** et HUD **FR / EN**.

---

## Concept & Core Loop

1. **Lancer & Ferrage** : Appuie sur **Lancer la ligne** (ou `Espace`) depuis un quai — ton flotteur 3D rebondit sur l'océan. Dès que ça mord (`❗ BITE!`), maintiens Clic / Espace / Doigt pour garder le poisson dans la barre verte jusqu'à 100% (avec bonus **Capture Parfaite ×1.5** !).
2. **Collectionner & Vendre** : Verrouille tes prises rares en **Favoris ★**, vends le reste au **Marchand** pour des **Pièces** et collecte des **Perles**. Chaque nouvelle espèce ou record en kg remplit ton **Bestiaire** (jusqu'à **+150% valeur permanente**).
3. **Explorer l'Archipel & Profiter de la Météo** : Achète les **6 Cannes** (jusqu'au *Trident des Abysses*), équipe des **Appâts**, débloque *Lagon de Corail*, *Crique Volcanique* et *Fosse Abyssale*, et guette les **Aurores Boréales** qui teintent le ciel et multiplient la chance par **×2.5** !

---

## Tester en 2 clics

### Option 1 — Ouvrir le fichier compilé (immédiat)
1. Double-clique sur **`TideBound.rbxl`** pour l'ouvrir dans **Roblox Studio**.
2. Appuie sur **Play (`F5`)** — vérifie `[TideBound SelfTest] PASS (6/6 checks)` dans *Output*, avance sur la jetée et clique sur **Lancer la ligne** !

### Option 2 — Live-Sync Rojo
```powershell
rojo serve
```

### Lancer les tests automatisés
```powershell
python tests/run_tests.py
```

---

## Importer les 4 Hero Assets 3D IA (30 secondes)

Importe `fishing_rod_roblox.glb`, `wooden_boat_roblox.glb`, `treasure_anchor_roblox.glb` et `abyssal_leviathan_roblox.glb` depuis `assets/3d/`, renomme-les **`FishingRod`**, **`WoodenBoat`**, **`TreasureAnchor`** et **`AbyssalLeviathan`**, puis glisse-les dans **`ReplicatedStorage → CustomModels`** (voir [`assets/ASSETS_MANIFEST.md`](assets/ASSETS_MANIFEST.md)).
