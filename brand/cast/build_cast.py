"""Builds the Mote3D cast: each character in characters.py becomes models/NAME.ds3 and models/NAME.glb.

Usage: DUST3D_BIN=.../Mote3D.app/Contents/MacOS/Mote3D PYTHON build_cast.py WORK_DIR [NAME...]
PYTHON needs numpy. Blender's bundled Python has it.
"""

import copy
import json
import os
import shutil
import struct
import subprocess
import sys
import types
from pathlib import Path

import numpy as np

from characters import CAST

CAST_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(CAST_DIR.parents[1] / "tools/agent_modeling"))

try:
    import PIL  # noqa: F401
except ImportError:
    # The modeling tool uses Pillow only to draw previews, which preview_cast.py renders in Blender instead.
    for module in ("PIL", "PIL.Image", "PIL.ImageDraw"):
        sys.modules[module] = types.ModuleType(module)
    sys.modules["PIL"].Image = sys.modules["PIL.Image"]
    sys.modules["PIL"].ImageDraw = sys.modules["PIL.ImageDraw"]

from dust3d_agent import ds3, gamekit, glb as glb_reader, metrics, seams, spec  # noqa: E402


def export(model, binary, work_dir, name):
    """Writes NAME.ds3 and NAME.glb. Returns the export result."""
    document, glb = Path(work_dir) / f"{name}.ds3", Path(work_dir) / f"{name}.glb"
    xml, assets, _ = ds3.build_document(model)
    ds3.write_ds3(str(document), xml, assets)
    exported = seams.export_with_seams(str(document), [str(glb)], binary)
    if not exported["ok"]:
        raise RuntimeError(f"Mote3D could not export {name}: {exported['log_highlights'] or exported['log_tail']}")
    return exported


def front_depth(triangles, x, y):
    """Returns the greatest Z where a line along Z through (x, y) meets the triangles."""
    a, b, c = (triangles[:, i] for i in range(3))
    area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
    usable = np.abs(area) > 1e-12
    a, b, c, area = a[usable], b[usable], c[usable], area[usable]
    u = ((x - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (y - a[:, 1])) / area
    v = ((b[:, 0] - a[:, 0]) * (y - a[:, 1]) - (x - a[:, 0]) * (b[:, 1] - a[:, 1])) / area
    hit = (u >= 0) & (v >= 0) & (u + v <= 1)
    if not hit.any():
        raise ValueError(f"no surface at x {x}, y {y}")
    return float((a[:, 2] + u * (b[:, 2] - a[:, 2]) + v * (c[:, 2] - a[:, 2]))[hit].max())


def place_on_skin(character, binary, work_dir):
    """Exports the skin alone, without its rig, and moves the "stick" parts onto it."""
    placed = copy.deepcopy(character)
    sticking = [part for part in placed["parts"] if "stick" in part]
    if not sticking:
        return placed
    bare = {"name": character["name"], "defaults": character["defaults"],
            "parts": [copy.deepcopy(part) for part in character["parts"] if "wrap" in part]}
    for group in bare["parts"]:
        for part in group["group"]:
            del part["bones"]
    name = f"{character['name']}_skin"
    export(spec.parse_spec(bare), binary, work_dir, name)
    loaded = glb_reader.load(str(Path(work_dir) / f"{name}.glb"))
    triangles = np.concatenate([p.positions[p.indices] for p in loaded.primitives])
    for part in sticking:
        stick = part.pop("stick")
        for node in part["nodes"]:
            x, y = node[:2] if stick == "each" else stick
            node[2] = round(node[2] + front_depth(triangles, x, y), 4)
    return placed


PACKED_TYPES = {"POSITION": np.float32, "NORMAL": np.int8, "TEXCOORD_0": np.uint16, "JOINTS_0": np.uint8, "WEIGHTS_0": np.uint8}


def pack_vertices(primitive, read, add):
    """Merges repeated vertices, stores them in smaller types and adds an index."""
    columns = {name: read(primitive["attributes"][name]) for name in PACKED_TYPES}
    packed = {}
    for name, kind in PACKED_TYPES.items():
        values = columns[name]
        if name in ("NORMAL", "TEXCOORD_0", "WEIGHTS_0"):
            values = np.round(np.clip(values, -1, 1) * np.iinfo(kind).max)
        packed[name] = values.astype(kind)
    # Rounded weights must still add up to one. The largest weight takes the difference.
    weights = packed["WEIGHTS_0"].astype(int)
    weights[np.arange(len(weights)), weights.argmax(axis=1)] += 255 - weights.sum(axis=1)
    packed["WEIGHTS_0"] = weights.astype(np.uint8)
    rows = np.concatenate([values.reshape(len(values), -1).copy().view(np.uint8).reshape(len(values), -1)
                           for values in packed.values()], axis=1)
    _, first, index = np.unique(rows, axis=0, return_index=True, return_inverse=True)
    index = index.reshape(-1)
    if "indices" in primitive:
        index = index[read(primitive["indices"]).reshape(-1)]
    primitive["attributes"] = {name: add(values[first], normalized=name in ("NORMAL", "TEXCOORD_0", "WEIGHTS_0"), target=34962)
                               for name, values in packed.items()}
    primitive["indices"] = add(index.astype(np.uint16 if len(first) < 65536 else np.uint32).reshape(-1, 1), target=34963)


def compact_for_web(glb, texture_pixels=1024):
    """Rewrites a GLB in place: shared small vertices, and textures no larger than texture_pixels. Uses macOS's sips."""
    data = Path(glb).read_bytes()
    json_length = struct.unpack_from("<I", data, 12)[0]
    content = json.loads(data[20 : 20 + json_length])
    binary = data[28 + json_length :]
    old_accessors, old_views = content["accessors"], content["bufferViews"]
    content["accessors"], content["bufferViews"] = [], []
    kinds = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    codes = {kind: code for code, kind in kinds.items()}
    widths = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}
    packed, moved = bytearray(), {}

    def read(number):
        accessor = old_accessors[number]
        view, width = old_views[accessor["bufferView"]], widths[accessor["type"]]
        kind = np.dtype(kinds[accessor["componentType"]])
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stride = view.get("byteStride", kind.itemsize * width)
        return np.ndarray((accessor["count"], width), kind, binary, start, (stride, kind.itemsize)).copy()

    def add_view(chunk, **fields):
        packed.extend(b"\0" * (-len(packed) % 4))
        content["bufferViews"].append({"buffer": 0, "byteOffset": len(packed), "byteLength": len(chunk), **fields})
        packed.extend(chunk)
        return len(content["bufferViews"]) - 1

    def add(values, normalized=False, target=None):
        # glTF needs every vertex to start on a multiple of four bytes.
        size = values.dtype.itemsize * values.shape[1]
        stride = -(-size // 4) * 4
        rows = np.zeros((len(values), stride), np.uint8)
        rows[:, :size] = values.copy().view(np.uint8).reshape(len(values), size)
        is_vertex = target == 34962
        view = add_view(rows.tobytes() if is_vertex else values.tobytes(), target=target, **({"byteStride": stride} if is_vertex else {}))
        kind = next(name for name, width in widths.items() if width == values.shape[1])
        accessor = {"bufferView": view, "componentType": codes[values.dtype.type], "count": len(values), "type": kind,
                    "min": values.min(axis=0).tolist(), "max": values.max(axis=0).tolist()}
        if normalized:
            accessor["normalized"] = True
        content["accessors"].append(accessor)
        return len(content["accessors"]) - 1

    def move(number):
        """Copies an accessor that stays as it is."""
        if number not in moved:
            accessor = {key: value for key, value in old_accessors[number].items() if key != "byteOffset"}
            accessor["bufferView"] = add_view(read(number).tobytes())
            content["accessors"].append(accessor)
            moved[number] = len(content["accessors"]) - 1
        return moved[number]

    for mesh in content["meshes"]:
        for primitive in mesh["primitives"]:
            pack_vertices(primitive, read, add)
    for skin in content.get("skins", []):
        skin["inverseBindMatrices"] = move(skin["inverseBindMatrices"])
    for animation in content.get("animations", []):
        for sampler in animation["samplers"]:
            sampler["input"], sampler["output"] = move(sampler["input"]), move(sampler["output"])
    for image in content.get("images", []):
        view = old_views[image["bufferView"]]
        picture = Path(glb).with_suffix(".texture.png")
        picture.write_bytes(binary[view.get("byteOffset", 0) : view.get("byteOffset", 0) + view["byteLength"]])
        subprocess.run(["sips", "-Z", str(texture_pixels), str(picture)], check=True, capture_output=True)
        image["bufferView"] = add_view(picture.read_bytes())
        picture.unlink()
    for name in ("extensionsUsed", "extensionsRequired"):
        content[name] = sorted({*content.get(name, []), "KHR_mesh_quantization"})
    packed.extend(b"\0" * (-len(packed) % 4))
    content["buffers"] = [{"byteLength": len(packed)}]
    text = json.dumps(content, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    Path(glb).write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(packed))
                          + struct.pack("<II", len(text), 0x4E4F534A) + text
                          + struct.pack("<II", len(packed), 0x004E4942) + bytes(packed))


def build(name, binary, work_dir):
    """Compiles, exports and checks one character. Returns the report."""
    model = spec.parse_spec(place_on_skin(CAST[name](), binary, work_dir))
    exported = export(model, binary, work_dir, name)
    glb = Path(work_dir) / f"{name}.glb"
    joins = seams.seams_from_log(exported["log"], [group.name for group in model.groups() if group.stitch])
    clips = []
    for clip in model.animations:
        duration, frames = spec.animation_timing(clip)
        clips.append({"name": clip.name, "type": clip.type, "durationSeconds": duration, "frameCount": frames,
                      "loop": clip.type in spec.LOOPING_ANIMATIONS})
    gamekit.finish(str(glb), model, clips)
    report = {"lint": [line for line in spec.lint_spec(model) if not line.startswith(("info:", "advisory:"))],
              "bad_seams": [f"{seam['part']}: {'; '.join(seam['problems'])}" for seam in joins["bad"]],
              "metrics": metrics.analyze(str(glb), clips)}
    compact_for_web(glb)
    (Path(work_dir) / f"{name}_report.json").write_text(json.dumps(report, indent=2, default=str))
    return report


def main():
    work_dir, names = Path(sys.argv[1]), sys.argv[2:] or CAST
    work_dir.mkdir(parents=True, exist_ok=True)
    (CAST_DIR / "models").mkdir(exist_ok=True)
    for name in names:
        report = build(name, os.environ["DUST3D_BIN"], work_dir)
        for suffix in ("ds3", "glb"):
            shutil.copyfile(work_dir / f"{name}.{suffix}", CAST_DIR / "models" / f"{name}.{suffix}")
        measured = report["metrics"]
        print(f"{name}: size {measured.get('size_xyz')}, {measured.get('triangles')} triangles")
        for line in report["lint"] + report["bad_seams"] + measured.get("warnings", []):
            print(f"  {line}")


if __name__ == "__main__":
    main()
