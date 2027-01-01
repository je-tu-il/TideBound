"""
Suite de tests automatisés complète pour TideBound (Rojo / Luau / Contrats / Économie Pêche / 3D / UI).
Exécution :
    python tests/run_tests.py
"""
from __future__ import annotations

import json
import math
import pathlib
import re
import subprocess
import tempfile
import unittest
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
ASSETS_3D = ROOT / "assets" / "3d"
ASSETS_UI = ROOT / "assets" / "ui"


def read_text(rel_path: str) -> str:
    return (ROOT / rel_path).read_text(encoding="utf-8")


def strip_luau(src: str) -> str:
    s = re.sub(r"--\[\[.*?\]\]", "", src, flags=re.S)
    s = re.sub(r"--[^\n]*", "", s)
    s = re.sub(r'"(?:\\.|[^"\\])*"', '""', s)
    s = re.sub(r"'(?:\\.|[^'\\])*'", "''", s)
    return s


class TestRojoBuild(unittest.TestCase):
    def test_project_json_and_build_dom(self):
        proj = json.loads(read_text("default.project.json"))
        self.assertEqual(proj["name"], "TideBound")

        rbxl = ROOT / "TideBound.rbxl"
        p = subprocess.run(["rojo", "build", "-o", str(rbxl)], cwd=str(ROOT), capture_output=True, text=True)
        self.assertEqual(p.returncode, 0, f"rojo build failed: {p.stderr}")
        self.assertTrue(rbxl.read_bytes().startswith(b"<roblox!"))

        with tempfile.TemporaryDirectory() as tmp:
            xml_path = pathlib.Path(tmp) / "TideBound.rbxlx"
            p2 = subprocess.run(["rojo", "build", "-o", str(xml_path)], cwd=str(ROOT), capture_output=True, text=True)
            self.assertEqual(p2.returncode, 0, p2.stderr)
            tree = ET.parse(xml_path)
            names = {el.text for el in tree.findall(".//Item/Properties/string[@name='Name']") if el.text}
            for mod in [
                "GameConfig", "FishCatalog", "Gear", "Localization", "Sounds", "Assets",
                "AssetLoader", "FormatNumber", "Remotes", "CustomModels",
                "DataManager", "MapBuilder", "FishingService", "Economy", "SelfTest",
                "UIController", "EffectsController",
            ]:
                self.assertIn(mod, names, f"{mod} missing from compiled Rojo DOM")


class TestLuauContracts(unittest.TestCase):
    def test_strict_and_balanced_syntax(self):
        files = sorted(SRC.rglob("*.luau"))
        self.assertGreaterEqual(len(files), 17)
        for f in files:
            txt = f.read_text(encoding="utf-8")
            self.assertTrue(txt.startswith("--!strict"), f"{f.name} missing --!strict")
            cleaned = strip_luau(txt)
            for op, cl in [("(", ")"), ("{", "}"), ("[", "]")]:
                self.assertEqual(cleaned.count(op), cleaned.count(cl), f"{f.name}: unbalanced {op}/{cl}")
            self.assertNotIn("!=", cleaned, f"{f.name}: uses !=")
            self.assertNotIn("&&", cleaned, f"{f.name}: uses &&")
            self.assertNotIn("||", cleaned, f"{f.name}: uses ||")

    def test_localization_parity_and_usage(self):
        loc = read_text("src/ReplicatedStorage/Config/Localization.luau")
        fr = re.search(r"FR = \{(.*?)\n\t\},", loc, re.S).group(1)
        en = re.search(r"EN = \{(.*?)\n\t\},", loc, re.S).group(1)
        fr_keys = set(re.findall(r"^\s*(\w+)\s*=", fr, re.M))
        en_keys = set(re.findall(r"^\s*(\w+)\s*=", en, re.M))
        self.assertEqual(fr_keys, en_keys, f"FR/EN mismatch: {fr_keys ^ en_keys}")

        used = set()
        for f in SRC.rglob("*.luau"):
            txt = f.read_text(encoding="utf-8")
            used |= set(re.findall(r'\bt\("(\w+)"\)', txt))
            used |= set(re.findall(r'Localization\.Get\([^,]+,\s*"(\w+)"\)', txt))
        self.assertEqual(used - fr_keys, set(), f"Missing i18n keys: {used - fr_keys}")

    def test_client_server_actions_and_sounds(self):
        econ = read_text("src/ServerScriptService/Economy.luau")
        server_actions = set(re.findall(r'action == "(\w+)"', econ))
        client_actions = set()
        for f in (SRC / "StarterPlayer").rglob("*.luau"):
            txt = f.read_text(encoding="utf-8")
            client_actions |= set(re.findall(r'invokeAction\("(\w+)"', txt))
            client_actions |= set(re.findall(r'ActionRequest:InvokeServer\("(\w+)"', txt))
        self.assertTrue(client_actions.issubset(server_actions), f"Unhandled actions: {client_actions - server_actions}")

        snd = read_text("src/ReplicatedStorage/Config/Sounds.luau")
        def_sounds = set(re.findall(r"^\t(\w+)\s*=", snd, re.M))
        used_sounds = set()
        for f in (SRC / "StarterPlayer").rglob("*.luau"):
            used_sounds |= set(re.findall(r'PlaySound\("(\w+)"', f.read_text(encoding="utf-8")))
        self.assertTrue(used_sounds.issubset(def_sounds), f"Missing sounds: {used_sounds - def_sounds}")

    def test_quest_statkeys_parity(self):
        cfg = read_text("src/ReplicatedStorage/Config/GameConfig.luau")
        econ = read_text("src/ServerScriptService/Economy.luau")
        ui = read_text("src/StarterPlayer/StarterPlayerScripts/UIController.luau")
        for k in set(re.findall(r'StatKey = "(\w+)"', cfg)):
            self.assertIn(f'"{k}"', econ)
            self.assertIn(f'"{k}"', ui)


class TestFishingDesignMath(unittest.TestCase):
    def test_biomes_fish_rods_and_weather(self):
        cfg = read_text("src/ReplicatedStorage/Config/GameConfig.luau")
        fish = read_text("src/ReplicatedStorage/Config/FishCatalog.luau")
        gear = read_text("src/ReplicatedStorage/Config/Gear.luau")

        # 4 Biomes sans chevauchement
        biomes_blk = re.search(r"GameConfig\.BIOMES = \{(.*?)\n\} ::", cfg, re.S).group(1)
        biome_ids = re.findall(r'\bId = "(\w+)"', biomes_blk)
        self.assertEqual(len(biome_ids), 4)
        centers = [tuple(float(v) for v in m) for m in re.findall(r"Center = Vector3\.new\(([-\d.]+),\s*([-\d.]+),\s*([-\d.]+)\)", biomes_blk)]
        for i in range(len(centers)):
            for j in range(i + 1, len(centers)):
                self.assertGreater(math.dist(centers[i], centers[j]), 100.0)

        # 20 espèces de poissons (5 par biome)
        fish_ids = re.findall(r'\bId = "(\w+)"', fish)
        self.assertEqual(len(fish_ids), 20)
        for bid in biome_ids:
            cnt = len(re.findall(rf'BiomeId = "{bid}"', fish))
            self.assertEqual(cnt, 5, f"Biome {bid} should have 5 fish, found {cnt}")

        # 6 Cannes strictement croissantes
        rods_blk = re.search(r"Gear\.RODS = \{(.*?)\n\} ::", gear, re.S).group(1)
        lucks = [float(x) for x in re.findall(r"LuckMult = ([\d.]+)", rods_blk)]
        costs = [int(x) for x in re.findall(r"CostCoins = (\d+)", rods_blk)]
        self.assertEqual(len(lucks), 6)
        self.assertEqual(costs[0], 0)
        for i in range(1, 6):
            self.assertGreater(lucks[i], lucks[i - 1])
            self.assertGreater(costs[i], costs[i - 1])

        # Poids Météo = 100
        w_blk = re.search(r"GameConfig\.WEATHERS = \{(.*?)\n\} ::", cfg, re.S).group(1)
        self.assertEqual(sum(int(x) for x in re.findall(r"Weight = (\d+)", w_blk)), 100)


class TestAssets3DAndUI(unittest.TestCase):
    def test_ui_assets_exist(self):
        from PIL import Image

        for fname, dims in [
            ("thumbnail.png", (1280, 720)),
            ("icon_rod.png", (512, 512)),
            ("icon_fish.png", (512, 512)),
            ("icon_pearl.png", (512, 512)),
            ("icon_aurora.png", (512, 512)),
            ("icon_island.png", (512, 512)),
        ]:
            p = ASSETS_UI / fname
            self.assertTrue(p.exists(), f"Missing {p}")
            with Image.open(p) as im:
                self.assertEqual(im.size, dims)

    def test_hero_3d_assets_roblox_ready(self):
        import trimesh

        for name in ["fishing_rod", "wooden_boat", "treasure_anchor", "abyssal_leviathan"]:
            glb = ASSETS_3D / f"{name}_roblox.glb"
            obj = ASSETS_3D / f"{name}_roblox.obj"
            self.assertTrue(glb.exists(), f"Missing {glb}")
            self.assertTrue(obj.exists(), f"Missing {obj}")
            mesh = trimesh.load(str(glb), force="mesh")
            self.assertGreater(len(mesh.faces), 100)
            self.assertLessEqual(len(mesh.faces), 10_000)
            self.assertLess(abs(float(mesh.bounds[0][1])), 0.05)


if __name__ == "__main__":
    unittest.main(verbosity=2)
