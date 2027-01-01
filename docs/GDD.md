# Game Design Document (GDD) — TideBound

> **Genre** : Stylized Fishing, Ocean Discovery & Dynamic Weather RPG (inspiré du phénomène Roblox *Fisch*).
> **Plateformes** : PC (souris/clavier) + Mobile (tactile + mini-jeu de pêche 1 doigt).
> **Langues** : Français 🇫🇷 & Anglais 🇬🇧 (commutable à chaud).

---

## 1. Core Loop (Boucle de 30 secondes)

```
Lancer la ligne sur un Quai (Clic / Espace / Bouton Lancer) → Flotteur 3D + ondulations d'eau
        │
        ▼
Morsure (❗ BITE!) → Mini-jeu interactif de barre de tension (maintenir/relâcher pour suivre le poisson)
        │
        ▼
Capture (Poids aléatoire en kg + Mutation Shiny/Golden/Aurora/Abyssal + Bonus Capture Parfaite ×1.5)
        │
        ▼
Vendre au Marchand (verrouiller ses Favoris) → Acheter Cannes & Appâts → Débloquer les 4 Biomes & Compléter le Bestiaire
```

---

## 2. Systèmes de Rejouabilité & Rétention

- **20 Espèces de Poissons sur 6 Raretés** (*Common*, *Uncommon*, *Rare*, *Epic*, *Legendary*, *Mythic*, *Secret*) avec poids dynamique (`0.8 kg` → `450 kg`) et **5 Mutations** (*Normal ×1*, *Shiny ×1.6*, *Golden ×2.2*, *Aurora ×3.2*, *Abyssal ×4.0*).
- **4 Biomes Maritimes interconnectés (avec téléportation & quais 3D)** :
  1. **Jetée Ensoleillée (`sunlit_pier`)** *(Gratuit)* — Poissons tropicaux & dorades.
  2. **Lagon de Corail (`coral_lagoon`)** *(400 Pièces)* — Raies Manta, Requins Corail, Koï Dorés.
  3. **Crique Volcanique (`volcanic_cove`)** *(2 200 Pièces)* — Anguilles Magma, Vivaneaux Obsidienne, Baleines Braise.
  4. **Fosse Abyssale (`abyssal_trench`)** *(12 000 Pièces)* — Baudroies Géantes, Kraken du Néant & **Léviathan Astral Secret**.
- **Météo Dynamique Serveur (toutes les 75s)** :
  - ☀️ *Ciel Radieux* (×1.0)
  - 🌧️ *Orage Tropical* (+25% Poissons Rares)
  - ✨ *Marée Dorée* (+40% Valeur de vente)
  - 🌌 *Aurore Boréale* (**×2.5 Chance** + chance de **Mutation Aurora ×3.2** + ciel teinté émeraude/violet !)
- **6 Cannes à Pêche & 4 Appâts consommables** : chaque canne améliore la **Chance**, la **Taille de la barre de contrôle** (facilite les Mythiques/Secrets !), la **Vitesse de pêche** et le **Bonus de poids**.
- **Bestiaire & Records en kg** : enregistre chaque espèce découverte + le plus gros spécimen pêché, avec bonus permanents à 5 / 10 / 15 / 20 espèces (+15% à +150% valeur de vente !).
- **10 Quêtes guidées, 4 Cadeaux chronométrés, 5 Codes Promo (`TIDE2026`, `FISCH`, `AURORA`, `KRAKEN`, `PEARL`) & Panneau Classement 3D**.

---

## 3. Hero Assets 3D IA (`assets/3d/`)

Générés sur GPU Kaggle (≤ 8 000 tris, pivot `Y = 0`), chargés automatiquement par `AssetLoader.luau` depuis `ReplicatedStorage/CustomModels` :
1. `fishing_rod` — Canne à pêche stylisée en bois/or avec cristal lumineux.
2. `wooden_boat` — Barque stylisée amarrée aux quais de l'archipel.
3. `treasure_anchor` — Ancre marine dorée ornée de gemmes (repère du Marchand & décor).
4. `abyssal_leviathan` — Statue/Trophée du Léviathan Abyssal sur la Fosse Abyssale.

---

## 4. Architecture Client / Serveur & Anti-Cheat

- **Serveur autoritaire** : le serveur tire le poisson (espèce, poids, mutation) lors de `StartCast` et conserve le `CatchSession` en mémoire ; le client joue le mini-jeu de tension et soumet `CompleteCatch` (vérification serveur du délai minimum + session active + calcul final de la valeur et des récompenses).
- **Sauvegarde robuste (`DataStoreService`)** : `pcall` + retry + fallback Studio + `BindToClose` + auto-save 90s.
