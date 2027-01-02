"""Draws the Mote3D wordmark and lockup from Rubik 900. The o is the creature's eye.

Usage: Blender -b --factory-startup --python make_wordmark.py
"""

import re
from pathlib import Path

import bpy

FOLDER = Path(__file__).resolve().parent
CAP = 100
INK, WHITE = "#15121f", "#ffffff"
# The gap before each letter, in hundredths of the capital height.
LETTERS = (("M", 0), ("o", 5), ("t", 1.5), ("e", 2), ("3", 4.5), ("D", 5.5))

font = bpy.data.fonts.load(str(FOLDER / "rubik-latin-900-normal.woff2"))


def outline(letter):
    """Returns the letter's closed curves as lists of (handle, point, handle)."""
    text = bpy.data.curves.new(letter, "FONT")
    text.body, text.font, text.fill_mode = letter, font, "NONE"
    holder = bpy.data.objects.new(letter, text)
    bpy.context.scene.collection.objects.link(holder)
    bpy.context.view_layer.update()
    curve = holder.to_curve(bpy.context.evaluated_depsgraph_get())
    return [[(p.handle_left.copy(), p.co.copy(), p.handle_right.copy()) for p in spline.bezier_points] for spline in curve.splines]


def bounds(splines):
    points = [point for spline in splines for _, point, _ in spline]
    return min(p.x for p in points), max(p.x for p in points), min(p.y for p in points), max(p.y for p in points)


def path(splines, scale, shift):
    def spot(vector):
        return f"{vector.x * scale + shift:.1f} {CAP - vector.y * scale:.1f}"

    parts = []
    for spline in splines:
        parts.append(f"M{spot(spline[0][1])}")
        for start, end in zip(spline, spline[1:] + spline[:1]):
            parts.append(f"C{spot(start[2])} {spot(end[0])} {spot(end[1])}")
        parts.append("Z")
    return "".join(parts)


_, _, _, cap_height = bounds(outline("M"))
scale = CAP / cap_height
letters, eye, x = [], None, 0
for letter, gap in LETTERS:
    splines = outline(letter)
    left, right, bottom, top = bounds(splines)
    x += gap
    if letter == "o":
        radius = (top - bottom) * scale / 2
        eye = (x + radius, CAP - (top + bottom) * scale / 2, radius)
        x += 2 * radius
        continue
    letters.append(path(splines, scale, x - left * scale))
    x += (right - left) * scale
width = x


def wordmark(color):
    center_x, center_y, radius = eye
    # In white letters the ring and the eyeball are one shape, so the pupil has to be larger to read as an eye.
    pupil = 0.56 if color == WHITE else 0.44
    return (f'<path fill="{color}" d="{"".join(letters)}"/>'
            f'<circle cx="{center_x:.1f}" cy="{center_y:.1f}" r="{radius:.1f}" fill="{color}"/>'
            f'<circle cx="{center_x:.1f}" cy="{center_y:.1f}" r="{radius * 0.74:.1f}" fill="{WHITE}"/>'
            f'<circle cx="{center_x + radius * 0.16:.1f}" cy="{center_y - radius * 0.06:.1f}" r="{radius * pupil:.1f}" fill="{INK}"/>'
            f'<circle cx="{center_x + radius * 0.02:.1f}" cy="{center_y - radius * 0.22:.1f}" r="{radius * 0.13:.1f}" fill="{WHITE}"/>')


def save(name, box, body):
    size = " ".join(f"{value:.1f}".removesuffix(".0") for value in box)
    (FOLDER / name).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{size}" role="img" aria-label="Mote3D">{body}</svg>\n')


save("wordmark.svg", (0, -2, width, 104), wordmark(INK))
save("wordmark-light.svg", (0, -2, width, 104), wordmark(WHITE))
mark = re.search(r"<svg[^>]*>(.*)</svg>", (FOLDER.parent / "icon/mark.svg").read_text(), re.S)[1].strip()
save("lockup.svg", (0, 0, 176 + width, 148), f'<g transform="scale(2.3125)">{mark}</g><g transform="translate(176 24)">{wordmark(INK)}</g>')
