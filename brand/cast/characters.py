"""The Mote3D cast, as specs for tools/agent_modeling (see its AGENT_GUIDE.md).

Y is up, +Z is the front and +X is the character's left. Each body is a group of node chains under one Wrap
modifier, which gives it a single smooth skin. Eyes, smiles and other small parts are separate.

A part with "stick" rests on the skin: build_cast.py measures the surface and adds its depth to Z.
"each" measures at every node. [x, y] measures once and moves the whole part.
"""

import math

LIME, ORANGE, INK, WHITE = "#b4ea3c", "#ff6a1a", "#15121f", "#ffffff"
SAND, HUMP, MUZZLE = "#e9b76d", "#cf8d47", "#8a5a2b"
FEATHER, YELLOW, SLATE, SKY, PEACH = "#fff8ea", "#ffcb1f", "#4b4f63", "#9fcdf0", "#ffb98a"
PINK, DEEP_PINK, BLUSH, HORN, VIOLET = "#ff7fbf", "#ee1f8a", "#ffc4de", "#fff0cf", "#7b57f0"


def circle(sides):
    return [[math.cos(2 * math.pi * k / sides), math.sin(2 * math.pi * k / sides)] for k in range(sides)]


ROUND = circle(14)


def tube(name, nodes, bones, **options):
    return {"name": name, "nodes": nodes, "bones": bones, **options}


def detail(name, nodes, bones, color, **options):
    """A small separate part that overlaps the body."""
    return tube(name, nodes, bones, color=color, combine="Uncombined", **{"cutFace": ROUND, "subdivided": False, **options})


def skin(parts, faces=1800, smoothness=0.03, name="skin", **options):
    return {"name": name, "wrap": {"mode": "creature", "smoothness": smoothness, "faces": faces}, "group": parts, **options}


def ball(name, center, radius, color, bones="Head", **options):
    """A smooth ball, turned like a lathe along Z."""
    x, y, z = center
    steps = [math.radians(a) for a in (-80, -60, -40, -20, 0, 20, 40, 60, 80)]
    nodes = [[x, y, round(z + math.sin(a) * radius, 4), round(math.cos(a) * radius, 4)] for a in steps]
    return detail(name, nodes, bones, color, cutFace=circle(28 if radius > 0.03 else 14), interpolate=False, rounded=False,
                  smooth=180, mirror=True, **options)


def eyes(x, y, radius, pupil=0.6, z=0.0, stick=None):
    options = {"stick": stick} if stick else {}
    return [
        ball("eye", (x, y, z), radius, WHITE, **options),
        ball("pupil", (x + radius * 0.06, y, z + radius * 0.6), radius * pupil, INK, **options),
        ball("glint", (x - radius * 0.1, y + radius * 0.26, z + radius * 1.13), radius * 0.16, WHITE, **options),
    ]


def smile(y, half_width, drop, thickness, bone):
    nodes = []
    for step in range(9):
        t = step / 4 - 1
        nodes.append([round(t * half_width, 4), round(y - drop * (1 - t * t), 4), 0.0, thickness])
    return detail("smile", nodes, bone, INK, stick="each")


def wing_line(points, thickness, bones):
    return {"nodes": [[*point, width] for point, width in zip(points, thickness)], "bones": bones}


def alien():
    """The creature from the Mote3D icon, with arms and feet."""
    return {"name": "alien", "rig": "Biped", "smoothWeights": 3, "defaults": {"color": LIME, "smooth": 180}, "parts": [
        skin([
            tube("body", [[0, 0.17, 0, 0.21], [0, 0.23, 0, 0.285], [0, 0.30, 0, 0.325], [0, 0.37, 0, 0.325], [0, 0.44, 0, 0.30],
                          [0, 0.52, 0, 0.25], [0, 0.59, 0, 0.19], [0, 0.64, 0, 0.13]],
                 ["Hips", "Hips", "Spine", "Spine", "Chest", "Neck", "Head"], cutFace=ROUND, subdivided=False, interpolate=False),
            tube("eye stalk", [[0.15, 0.56, 0, 0.12], [0.19, 0.68, 0, 0.09], [0.215, 0.78, 0, 0.09],
                               [0.23, 0.88, 0, 0.135], [0.235, 0.93, -0.01, 0.12]], "Head", mirror=True),
            tube("leg", [[0.14, 0.20, 0, 0.11], [0.15, 0.12, 0.01, 0.10], [0.155, 0.07, 0.03, 0.085],
                         [0.16, 0.065, 0.16, 0.08]], ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], mirror=True),
        ]),
        detail("arm", [[0.20, 0.41, 0, 0.07], [0.30, 0.41, 0, 0.072], [0.39, 0.345, 0.02, 0.064],
                       [0.445, 0.265, 0.04, 0.062], [0.465, 0.215, 0.05, 0.05]],
               ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"], LIME, mirror=True),
        *eyes(0.24, 0.905, 0.112, z=0.085),
        smile(0.43, 0.14, 0.09, 0.022, "Chest"),
    ], "animations": [{"type": "BipedIdle", "name": "idle"}, {"type": "BipedCheer", "name": "cheer"}]}


def camel():
    def leg(name, z, side):
        return tube(name, [[0.095, 0.40, z, 0.095], [0.105, 0.26, z, 0.07], [0.105, 0.10, z, 0.058]],
                    [f"{side}UpperLeg", f"{side}LowerLeg"], mirror=True)

    def hoof(name, z, side):
        return detail(name, [[0.105, 0.11, z, 0.06], [0.105, 0.055, z + 0.01, 0.07], [0.105, 0.05, z + 0.05, 0.062]],
                      f"{side}Foot", HUMP, mirror=True)

    return {"name": "camel", "rig": "Quadruped", "defaults": {"color": SAND, "smooth": 180}, "parts": [
        skin([
            tube("body", [[0, 0.45, -0.25, 0.155], [0, 0.46, -0.14, 0.195], [0, 0.46, 0.04, 0.195], [0, 0.46, 0.17, 0.16]],
                 ["Pelvis", "Spine", "Chest"]),
            tube("neck", [[0, 0.46, 0.17, 0.13], [0, 0.47, 0.29, 0.105], [0, 0.56, 0.37, 0.09], [0, 0.69, 0.39, 0.088],
                          [0, 0.80, 0.39, 0.10]], "Neck"),
            tube("head", [[0, 0.84, 0.37, 0.13], [0, 0.84, 0.45, 0.13], [0, 0.795, 0.56, 0.11], [0, 0.785, 0.62, 0.105]], "Head"),
            tube("ear", [[0.085, 0.93, 0.35, 0.045], [0.14, 0.985, 0.335, 0.042], [0.175, 1.02, 0.33, 0.018]], "Head", mirror=True),
            leg("front leg", 0.14, "FrontLeft"),
            leg("back leg", -0.24, "BackLeft"),
            tube("tail", [[0, 0.50, -0.34, 0.05], [0, 0.47, -0.46, 0.032], [0, 0.38, -0.50, 0.027], [0, 0.31, -0.50, 0.027]],
                 ["TailBase", "TailMid", "TailTip"]),
        ], faces=2200, smoothness=0.025),
        skin([tube("back hump", [[0, 0.52, -0.16, 0.15], [0, 0.66, -0.16, 0.125], [0, 0.75, -0.16, 0.08]], "Pelvis")],
             faces=260, name="back hump skin", color=HUMP, combine="Uncombined"),
        skin([tube("front hump", [[0, 0.52, 0.08, 0.145], [0, 0.65, 0.08, 0.12], [0, 0.735, 0.08, 0.075]], "Chest")],
             faces=260, name="front hump skin", color=HUMP, combine="Uncombined"),
        hoof("front hoof", 0.14, "FrontLeft"),
        hoof("back hoof", -0.24, "BackLeft"),
        detail("tail tuft", [[0, 0.33, -0.50, 0.035], [0, 0.27, -0.505, 0.055], [0, 0.21, -0.505, 0.04], [0, 0.17, -0.50, 0.012]],
               "TailTip", ORANGE),
        detail("topknot", [[0, 0.94, 0.37, 0.055], [0, 0.99, 0.39, 0.052], [0, 1.025, 0.425, 0.036], [0, 1.035, 0.465, 0.010]], "Head", ORANGE),
        *eyes(0.088, 0.885, 0.05, stick=[0.088, 0.885], z=-0.012),
        ball("eyelid", (0.09, 0.906, -0.014), 0.055, HUMP, stick=[0.088, 0.885]),
        ball("nostril", (0.04, 0.825, -0.004), 0.013, MUZZLE, stick=[0.04, 0.825]),
        smile(0.765, 0.065, 0.008, 0.011, "Head"),
    ], "animations": [{"type": "QuadrupedIdle", "name": "idle"}, {"type": "QuadrupedWalk", "name": "walk"}]}


def cockatoo():
    """A showy white bird, wings up and crest raised."""
    bones = ["LeftWingShoulder", "LeftWingElbow", "LeftWingHand"]
    thick = (0.030, 0.026, 0.020, 0.012)
    lead = [[0.11, 0.62, 0.09], [0.27, 0.74, 0.09], [0.43, 0.85, 0.02], [0.56, 0.90, -0.10]]
    upper = [[0.11, 0.56, 0.02], [0.26, 0.65, 0.0], [0.43, 0.76, -0.05], [0.60, 0.83, -0.14]]
    lower = [[0.11, 0.49, -0.05], [0.24, 0.55, -0.08], [0.41, 0.66, -0.12], [0.585, 0.73, -0.18]]
    trail = [[0.10, 0.42, -0.11], [0.21, 0.45, -0.15], [0.36, 0.55, -0.19], [0.52, 0.63, -0.21]]
    crown_y, crown_z = 0.90, 0.07

    def crest_feather(index, angle, length):
        """A feather that rises from the crown and curls forward at its tip. Angle 0 is straight up, back is positive."""
        back, up = math.sin(math.radians(angle)), math.cos(math.radians(angle))
        nodes = [[0, round(crown_y + up * length * t, 4), round(crown_z - back * length * t + curl, 4), r]
                 for t, curl, r in ((0, 0, 0.034), (0.35, -0.01, 0.040), (0.7, 0, 0.038), (0.92, 0.022, 0.026), (1, 0.042, 0.010))]
        return detail(f"crest feather {index}", nodes, "Head", YELLOW, flatten={"x": 0.6})

    return {"name": "cockatoo", "rig": "Bird", "smoothWeights": 2, "defaults": {"color": FEATHER, "smooth": 180}, "parts": [
        skin([
            tube("body", [[0, 0.33, -0.15, 0.10], [0, 0.39, -0.08, 0.165], [0, 0.48, 0.0, 0.195], [0, 0.58, 0.04, 0.17],
                          [0, 0.67, 0.06, 0.135]], ["Pelvis", "Spine", "Chest", "Neck"], cutFace=ROUND, subdivided=False),
            tube("head", [[0, 0.72, 0.06, 0.145], [0, 0.77, 0.07, 0.175], [0, 0.82, 0.075, 0.18], [0, 0.865, 0.07, 0.15]], "Head",
                 cutFace=ROUND, subdivided=False),
            tube("thigh", [[0.085, 0.37, -0.03, 0.09], [0.09, 0.28, -0.02, 0.06]], "LeftUpperLeg", mirror=True),
        ], faces=1400),
        *[crest_feather(k + 1, angle, length) for k, (angle, length) in
          enumerate(((-14, 0.25), (8, 0.31), (30, 0.33), (52, 0.31), (74, 0.26)))],
        detail("beak", [[0, 0.80, 0.215, 0.070], [0, 0.80, 0.275, 0.066], [0, 0.765, 0.325, 0.050], [0, 0.715, 0.34, 0.028],
                        [0, 0.68, 0.325, 0.008]], "Beak", SLATE),
        detail("lower beak", [[0, 0.745, 0.20, 0.045], [0, 0.725, 0.265, 0.035], [0, 0.712, 0.295, 0.015]], "Beak", SLATE),
        ball("eye ring", (0.105, 0.835, -0.012), 0.046, SKY, stick=[0.105, 0.835]),
        ball("pupil", (0.108, 0.835, 0.008), 0.037, INK, stick=[0.105, 0.835]),
        ball("glint", (0.098, 0.848, 0.041), 0.009, WHITE, stick=[0.105, 0.835]),
        ball("cheek", (0.118, 0.755, -0.032), 0.044, PEACH, stick=[0.118, 0.755]),
        {"name": "wing", "stitch": "lines", "mirror": True, "combine": "Uncombined", "color": FEATHER, "smooth": 180,
         "lines": [wing_line(line, thick, bones) for line in (lead, upper, lower)]},
        {"name": "wing feathers", "stitch": "lines", "mirror": True, "combine": "Uncombined", "color": YELLOW, "smooth": 180,
         "lines": [wing_line(line, [t * 0.9 for t in thick], bones) for line in (lower, trail)]},
        detail("tail", [[0, 0.33, -0.18, 0.08], [0, 0.28, -0.31, 0.095], [0, 0.225, -0.45, 0.105], [0, 0.21, -0.49, 0.085]],
               ["TailBase", "TailFeathers", "TailFeathers"], FEATHER, flatten={"y": 0.45}),
        detail("tail underside", [[0, 0.30, -0.19, 0.06], [0, 0.25, -0.31, 0.075], [0, 0.192, -0.455, 0.085], [0, 0.175, -0.495, 0.065]],
               ["TailBase", "TailFeathers", "TailFeathers"], YELLOW, flatten={"y": 0.45}),
        detail("foot", [[0.09, 0.27, -0.02, 0.035], [0.092, 0.21, -0.01, 0.028], [0.094, 0.15, 0.0, 0.030], [0.096, 0.12, 0.02, 0.036],
                        [0.10, 0.107, 0.10, 0.032], [0.102, 0.10, 0.14, 0.018]],
               ["LeftUpperLeg", "LeftLowerLeg", "LeftLowerLeg", "LeftFoot", "LeftFoot"], SLATE, mirror=True),
    ], "animations": [{"type": "BirdIdle", "name": "idle"}, {"type": "BirdFly", "name": "fly"}]}


def dragon():
    def rib(start, end):
        nodes = []
        for t, thickness in ((0, 0.024), (0.33, 0.020), (0.67, 0.016), (1, 0.010)):
            x, y, z = (start[i] + (end[i] - start[i]) * t for i in range(3))
            nodes.append([round(x, 4), round(y + 0.035 * math.sin(math.pi * t), 4), round(z, 4), thickness])
        return {"nodes": nodes, "bones": "Chest"}

    spines = ((0.93, -0.07, 0.055, 0.07, -0.05, "Head"), (0.80, -0.19, 0.055, 0.045, -0.085, "Head"),
              (0.43, -0.15, 0.05, 0.035, -0.085, "Chest"), (0.29, -0.18, 0.05, 0.05, -0.075, "Spine"))
    return {"name": "dragon", "rig": "Biped", "smoothWeights": 3, "defaults": {"color": PINK, "smooth": 180}, "parts": [
        skin([
            tube("body", [[0, 0.19, 0, 0.18], [0, 0.27, 0.01, 0.215], [0, 0.37, 0.005, 0.19], [0, 0.45, 0, 0.145], [0, 0.52, 0, 0.12]],
                 ["Hips", "Spine", "Chest", "Neck"]),
            tube("head", [[0, 0.62, 0, 0.19], [0, 0.71, 0.01, 0.235], [0, 0.78, 0.005, 0.205]], "Head"),
            tube("snout", [[0, 0.65, 0.12, 0.15], [0, 0.64, 0.21, 0.13], [0, 0.64, 0.26, 0.11]], "Head"),
            tube("leg", [[0.105, 0.19, 0, 0.115], [0.125, 0.12, 0.01, 0.10], [0.13, 0.07, 0.03, 0.082], [0.135, 0.065, 0.14, 0.076]],
                 ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], mirror=True),
            tube("tail", [[0, 0.20, -0.12, 0.125], [0, 0.13, -0.27, 0.095], [0.06, 0.10, -0.40, 0.07], [0.17, 0.12, -0.45, 0.052],
                          [0.24, 0.20, -0.43, 0.04], [0.235, 0.27, -0.40, 0.03]], ["TailBase", "TailMid", "TailMid", "TailTip", "TailTip"]),
        ], faces=2400, smoothness=0.025),
        detail("arm", [[0.11, 0.41, 0.02, 0.07], [0.19, 0.385, 0.04, 0.062], [0.245, 0.32, 0.08, 0.054], [0.265, 0.27, 0.12, 0.052],
                       [0.265, 0.25, 0.145, 0.044]], ["LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand"], PINK, mirror=True),
        detail("tail heart", [[0.235, 0.27, -0.40, 0.025], [0.235, 0.325, -0.39, 0.065], [0.235, 0.375, -0.38, 0.045], [0.235, 0.41, -0.375, 0.01]],
               "TailTip", DEEP_PINK),
        detail("belly", [[0, 0.16, -0.045, 0.05], [0, 0.20, -0.06, 0.082], [0, 0.27, -0.075, 0.105], [0, 0.34, -0.07, 0.098],
                         [0, 0.40, -0.045, 0.07], [0, 0.43, -0.03, 0.04]],
               ["Hips", "Hips", "Spine", "Chest", "Chest"], BLUSH, stick="each"),
        detail("horn", [[0.10, 0.88, -0.01, 0.055], [0.135, 0.97, -0.03, 0.043], [0.15, 1.05, -0.07, 0.016]], "Head", HORN, mirror=True),
        detail("ear", [[0.19, 0.74, -0.03, 0.05], [0.28, 0.79, -0.06, 0.065], [0.36, 0.85, -0.09, 0.012]], "Head", VIOLET, mirror=True,
               flatten={"z": 0.4}),
        {"name": "wing", "stitch": "lines", "mirror": True, "combine": "Uncombined", "color": VIOLET, "smooth": 180,
         "lines": [rib((0.05, 0.44, -0.10), (0.47, 0.64, -0.26)), rib((0.05, 0.41, -0.11), (0.41, 0.48, -0.27)),
                   rib((0.05, 0.38, -0.12), (0.33, 0.35, -0.26)), rib((0.05, 0.34, -0.13), (0.19, 0.24, -0.22))]},
        *[detail(f"spine {i + 1}", [[0, y, z, r], [0, y + up, z + back, 0.012]], bone, DEEP_PINK, flatten={"x": 0.45})
          for i, (y, z, r, up, back, bone) in enumerate(spines)],
        *eyes(0.11, 0.775, 0.066, 0.66, stick=[0.11, 0.775], z=-0.02),
        ball("nostril", (0.045, 0.70, -0.003), 0.014, DEEP_PINK, stick=[0.045, 0.70]),
        smile(0.625, 0.085, 0.035, 0.014, "Head"),
    ], "animations": [{"type": "BipedIdle", "name": "idle"}, {"type": "BipedDance", "name": "dance"}]}


CAST = {"alien": alien, "camel": camel, "cockatoo": cockatoo, "dragon": dragon}
