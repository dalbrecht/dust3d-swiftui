"""Checks the built cast in models/. Run with a Python that has numpy, such as Blender's:

PYTHON -m unittest brand/cast/test_cast.py
"""

import json
import struct
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from build_cast import CAST, CAST_DIR, front_depth, metrics, spec  # noqa: E402
from dust3d_agent import decompile  # noqa: E402

import numpy as np  # noqa: E402

CLIPS = {"alien": ("Biped", ["idle", "cheer"]), "camel": ("Quadruped", ["idle", "walk"]),
         "cockatoo": ("Bird", ["idle", "fly"]), "dragon": ("Biped", ["idle", "dance"])}


def count_parts(elements):
    """Counts node chains. A mirrored wing is stored as two sets of lines."""
    total = 0
    for element in elements:
        children = element.get("group") or element.get("lines")
        total += count_parts(children) * (2 if "lines" in element and element.get("mirror") else 1) if children else 1
    return total


class CastTests(unittest.TestCase):
    def setUp(self):
        self.models = CAST_DIR / "models"

    def test_every_character_has_its_rig_and_clips(self):
        for name, (rig, clips) in CLIPS.items():
            with self.subTest(name):
                self.assertEqual(CAST[name]()["rig"], rig)
                measured = metrics.analyze(str(self.models / f"{name}.glb"))
                self.assertEqual(sorted(clip["name"] for clip in measured["animations"]), sorted(clips))
                self.assertEqual(measured["unweighted_vertices"], 0)
                for clip in measured["animations"]:
                    self.assertGreater(clip["max_vertex_motion_rel"], 0.01, clip["name"])
                    self.assertLess(clip["max_vertex_motion_rel"], 1, clip["name"])

    def test_files_fit_the_website(self):
        self.assertEqual({file.stem for file in self.models.glob("*.glb")}, set(CAST))
        sizes = [(self.models / f"{name}.glb").stat().st_size for name in CAST]
        self.assertLess(sum(sizes), 2_000_000)

    def test_textures_are_at_most_1024_pixels(self):
        for name in CAST:
            data = (self.models / f"{name}.glb").read_bytes()
            length = struct.unpack_from("<I", data, 12)[0]
            content = json.loads(data[20 : 20 + length])
            self.assertTrue(content["images"], name)
            for image in content["images"]:
                start = 28 + length + content["bufferViews"][image["bufferView"]]["byteOffset"]
                self.assertEqual(data[start + 1 : start + 4], b"PNG")
                self.assertLessEqual(max(struct.unpack_from(">II", data, start + 16)), 1024)

    def test_editable_files_open_with_every_part(self):
        for name in CAST:
            with self.subTest(name):
                reopened, _ = decompile.decompile_file(str(self.models / f"{name}.ds3"), asset_dir="/tmp")
                self.assertEqual(reopened["rig"], CAST[name]()["rig"])
                self.assertEqual(count_parts(reopened["parts"]), count_parts(CAST[name]()["parts"]))

    def test_readers_build_each_body_in_at_most_ten_steps(self):
        for name in CAST:
            chains = sum(len(part["group"]) for part in CAST[name]()["parts"] if "wrap" in part)
            self.assertLessEqual(chains, 10, name)

    def test_specs_have_no_mistakes(self):
        for name in CAST:
            character = CAST[name]()
            for part in character["parts"]:
                part.pop("stick", None)
            lint = spec.lint_spec(spec.parse_spec(character))
            self.assertEqual([line for line in lint if not line.startswith(("info:", "advisory:"))], [], name)

    def test_front_depth_finds_the_nearest_surface_to_the_viewer(self):
        square = np.array([[[0, 0, 1], [2, 0, 1], [0, 2, 1]], [[0, 0, 3], [2, 0, 3], [0, 2, 3]]], float)
        self.assertEqual(front_depth(square, 0.5, 0.5), 3)
        with self.assertRaises(ValueError):
            front_depth(square, 5, 5)


if __name__ == "__main__":
    unittest.main()
