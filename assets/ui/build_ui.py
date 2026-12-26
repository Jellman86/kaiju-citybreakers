#!/usr/bin/env python3
"""Draws the two picture sheets the interface is made of, and the table that says
where each picture is on them (src/client/LookSheet.luau).

    python3 assets/ui/build_ui.py <path to a Chrome or chrome-headless-shell>

Everything is drawn white on nothing, with the ink baked in, so the game can tint
it: ink stays ink whatever it is multiplied by. Shapes are at twice their size."""

import math
import pathlib
import re
import subprocess
import sys
import tempfile

from shapes import burst, cham, claws, disc, path, rough, teeth

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
INK = "#15100e"
LIP = "#a9a9a9"
SIZE = 1024
CELL = 128

# Our name for it: the file it comes from. In this order on the sheet.
ICONS = {
    "Smash": "lorc_quake-stomp", "Charge": "delapouite_charging-bull",
    "Car": "delapouite_city-car", "Beam": "lorc_lightning-shout",
    "Rocks": "delapouite_falling-rocks", "Leap": "lorc_burning-meteor",
    "Clap": "lorc_heavy-lightning", "Quake": "lorc_earth-crack",
    "Whirlpool": "lorc_whirlwind", "Pack": "lorc_egg-clutch",
    "Evolve": "lorc_dna2", "Jump": "delapouite_jump-across",
    "Hide": "lorc_layered-armor", "Feast": "lorc_gluttony",
    "Stride": "lorc_wingfoot", "Pulse": "lorc_thunder-struck",
    "City": "delapouite_modern-city", "Core": "sbed_reactor",
    "Power": "lorc_power-lightning", "Kaiju": "delapouite_horned-reptile",
    "Factory": "delapouite_factory", "Crate": "delapouite_cargo-crate",
    "Drop": "lorc_parachute", "Eye": "lorc_beast-eye",
    "MachineGun": "lorc_sentry-gun", "Minigun": "lorc_minigun",
    "Cannon": "quoting_field-gun", "Rocket": "delapouite_missile-launcher",
    "Tank": "lorc_battle-tank", "Gunship": "delapouite_helicopter",
    "Buggy": "skoll_jeep", "Submarine": "delapouite_submarine",
    "Jetpack": "sbed_jet-pack", "Strike": "lorc_bombing-run",
    "Repair": "lorc_auto-repair", "Upgrade": "delapouite_upgrade",
    "Money": "delapouite_coins", "Person": "delapouite_person",
    "Clock": "lorc_hourglass", "Cog": "lorc_cog",
    "Trophy": "lorc_trophy", "Map": "lorc_treasure-map",
    "Run": "lorc_sprint", "Exit": "delapouite_exit-door",
    "Flag": "delapouite_tower-flag", "Look": "delapouite_binoculars",
    "Claw": "lorc_triple-claws", "Tower": "lorc_tower-fall",
    "Boom": "lorc_spiky-explosion", "Roar": "lorc_croc-jaws",
    "Star": "lorc_barbed-star", "Shield": "lorc_energy-shield",
    "Throw": "delapouite_throwing-ball", "Sound": "delapouite_sound-on",
    "Fire": "lorc_bright-explosion", "Swipe": "lorc_claw-slashes",
    "Shark": "lorc_shark-jaws", "Golem": "delapouite_rock-golem",
    "Lift": "delapouite_floating-platforms", "Fist": "lorc_fist",
    "Nest": "delapouite_nest-eggs", "Meteor": "lorc_meteor-impact",
    "Volcano": "lorc_shouting", "Dash": "lorc_fire-dash",
}


def poly(points, fill, extra=""):
    return f'<path d="{path(points)}" fill="{fill}" {extra}/>'


def plate(w, h, lip, cut, screws=False):
    """A painted metal plate with its corners cut off and an edge to it."""
    s = poly(cham(w, h, cut), INK)
    s += poly(cham(w, h, cut - 1, 6), LIP)
    s += poly(cham(w, h - lip, cut - 1, 6), "#fff")
    if screws:
        for x in (26, w - 26):
            for y in (26, h - lip - 26):
                s += f'<circle cx="{x}" cy="{y}" r="7" fill="{LIP}"/>'
                s += f'<path d="M{x-4} {y-4}l8 8" stroke="{INK}" stroke-width="2.6"/>'
    return s


def torn(w, h, seed, edge, fill, j=9):
    s = poly(rough(w, h, seed, j, 30, 9, 8), INK)
    if fill:
        e = edge
        s += f'<g transform="translate({e} {e})">' + poly(rough(w - 2 * e, h - 2 * e, seed + 3, j * .7, 33, 6, 8), fill) + "</g>"
    return s


def torn_disc(r, seed, inner=.85):
    return poly(disc(r, r, r, seed), INK) + poly(disc(r * inner, r, r, seed + 9), "#fff")


def bolt_disc(r):
    """The commanders' round button: eight sides and a lip."""
    def ring(q, dy=0):
        return [(r + math.cos((i + .5) * math.pi / 4) * q, r + dy + math.sin((i + .5) * math.pi / 4) * q) for i in range(8)]
    return poly(ring(r), INK) + poly(ring(r * .91, 0), LIP) + poly(ring(r * .91, -r * .07), "#fff")


def rays(w, h, cx, cy):
    s = '<g fill="#fff" opacity=".2">'
    for k in range(18):
        a = k * math.pi / 9
        s += f'<path d="M{cx} {cy}L{cx+math.cos(a)*900} {cy+math.sin(a)*900}L{cx+math.cos(a+.15)*900} {cy+math.sin(a+.15)*900}Z"/>'
    return s + "</g>"


def poster(w, h, foot):
    """A card torn off a film poster: a picture on top and ink below for the words."""
    s = poly(rough(w, h, 90, 13, 34, 11), INK)
    s += '<g transform="translate(18 18)">' + poly(rough(w - 36, h - foot + 8, 95, 10, 36, 7), "#fff") + "</g>"
    s += f'<g transform="translate(12 {h-foot-12})">' + poly(rough(w - 24, foot, 99, 16, 34, 10), INK) + "</g>"
    return s


def pin_round(w, h):
    r = w / 2
    return (f'<path d="M{r} {h-2}L{r-26} {w-10}A{r-2} {r-2} 0 1 1 {r+26} {w-10}Z" fill="{INK}"/>'
            f'<circle cx="{r}" cy="{r}" r="{r-12}" fill="#fff"/>')


def pin_square(w, h):
    return (poly([(w / 2, h - 2), (w / 2 - 22, w - 6), (0, w - 6), (0, 0), (w, 0), (w, w - 6), (w / 2 + 22, w - 6)], INK)
            + f'<rect x="9" y="9" width="{w-18}" height="{w-24}" fill="#fff"/>')


def stripes(w, h):
    s = f'<rect width="{w}" height="{h}" fill="{INK}"/>'
    for x in range(-h, w, 44):
        s += f'<path d="M{x} {h}L{x+h} 0H{x+h+22}L{x+22} {h}Z" fill="#fff"/>'
    return s


def fang_ring(r):
    s = f'<path fill-rule="evenodd" d="{path(disc(r, r, r, 5, 40, .05))}M{r-r*.84} {r}a{r*.84} {r*.84} 0 1 0 {r*1.68} 0a{r*.84} {r*.84} 0 1 0 {-r*1.68} 0Z" fill="{INK}"/>'
    return s + f'<path d="{teeth(r, r, r*.87, r*.63, 18, 4)}" fill="#fff" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>'


def vignette(w, h):
    return (f'<defs><radialGradient id="v"><stop offset=".55" stop-color="#fff" stop-opacity="0"/>'
            f'<stop offset="1" stop-color="#fff"/></radialGradient></defs><rect width="{w}" height="{h}" fill="url(#v)"/>')


def chevron(w):
    return poly([(w * .5, 4), (w - 4, w * .62), (w * .68, w - 6), (w * .5, w * .74), (w * .32, w - 6), (4, w * .62)], "#fff", f'stroke="{INK}" stroke-width="8" stroke-linejoin="round"')


# name: (width, height, drawing, the border that is not stretched: left top right bottom)
SHAPES = [
    ("Poster", 260, 360, poster(260, 360, 150), (60, 60, 60, 164)),
    ("Rays", 224, 200, rays(224, 200, 112, 100), None),
    ("Fangs", 280, 280, fang_ring(140), None),
    ("Vignette", 128, 128, vignette(128, 128), None),
    ("Torn", 288, 176, torn(288, 176, 77, 0, None), (56, 48, 56, 48)),
    ("TornPaint", 288, 176, torn(288, 176, 71, 10, "#fff"), (56, 48, 56, 48)),
    ("Burst", 320, 250, f'<path d="{burst(160, 125, 158, 118, 15, 3)}" fill="{INK}"/><path d="{burst(160, 125, 136, 100, 15, 3)}" fill="#fff"/>', None),
    ("Disc", 176, 176, torn_disc(88, 51), None),
    ("Bolt", 176, 176, bolt_disc(88), None),
    ("Plate", 128, 128, plate(128, 128, 12, 20), (34, 34, 34, 44)),
    ("PlateScrews", 160, 160, plate(160, 160, 12, 22, True), (52, 52, 52, 64)),
    ("PlateFlat", 96, 96, poly(cham(96, 96, 16), "#fff"), (28, 28, 28, 28)),
    ("PinRound", 100, 122, pin_round(100, 122), None),
    ("PinSquare", 92, 112, pin_square(92, 112), None),
    ("Chevron", 72, 72, chevron(72), None),
    ("Scratches", 560, 170, f'<path d="{claws(560, 170, 3, 8)}" fill="#fff"/>', None),
    ("BarTorn", 400, 68, torn(400, 68, 11, 0, None, 7), (40, 20, 40, 20)),
    ("BarFill", 400, 52, poly(rough(400, 52, 14, 5, 34, 5, 8), "#fff"), (30, 16, 30, 16)),
    ("Stripes", 440, 40, stripes(440, 40), None),
]


def place():
    """Fills the sheet a shelf at a time, the tallest first."""
    spots, x, y, shelf = {}, 4, 4, 0
    for name, w, h, _, _ in sorted(SHAPES, key=lambda s: (-s[2], -s[1])):
        if x + w + 4 > SIZE:
            x, y, shelf = 4, y + shelf + 6, 0
        assert y + h + 4 <= SIZE, f"no room for {name}"
        spots[name] = (x, y)
        x, shelf = x + w + 6, max(shelf, h)
    return spots


def icon(file):
    text = (HERE / "icons" / f"{file}.svg").read_text()
    text = text.replace('<path d="M0 0h512v512H0z"/>', "")
    return re.sub(r"^.*?<svg[^>]*>", "", text, flags=re.S).replace("</svg>", "")


def render(chrome, body, target):
    page = f'<body style="margin:0"><svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}">{body}</svg>'
    with tempfile.TemporaryDirectory() as folder:
        html = pathlib.Path(folder) / "sheet.html"
        html.write_text(page)
        subprocess.run([chrome, "--headless", f"--screenshot={target}", f"--window-size={SIZE},{SIZE}",
                        "--default-background-color=00000000", "--hide-scrollbars", f"file://{html}"],
                       check=True, capture_output=True)


def main():
    chrome = sys.argv[1]
    spots = place()
    body = ""
    for name, w, h, drawing, _ in SHAPES:
        x, y = spots[name]
        # Kept inside its own spot, so that nothing bleeds into its neighbour.
        body += f'<svg x="{x}" y="{y}" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{drawing}</svg>'
    render(chrome, body, HERE / "shapes.png")
    body, lines = "", []
    names = list(ICONS)
    assert len(names) <= (SIZE // CELL) ** 2
    for index, name in enumerate(names):
        x, y = index % 8 * CELL, index // 8 * CELL
        body += f'<svg x="{x+8}" y="{y+8}" width="{CELL-16}" height="{CELL-16}" viewBox="0 0 512 512" fill="#fff">{icon(ICONS[name])}</svg>'
    render(chrome, body, HERE / "icons.png")

    lines = ["--!strict", "", "-- Written by assets/ui/build_ui.py. Where each picture is on the two sheets.",
             "local LookSheet = {}", "", "export type Spot = { at: Vector2, size: Vector2, slice: Rect? }", "",
             f"LookSheet.IconCell = {CELL}", "LookSheet.Icons = table.freeze({"]
    lines += [f"\t{name} = {index}," for index, name in enumerate(names)]
    lines += ["}) :: { [string]: number }", "", "LookSheet.Shapes = table.freeze({"]
    for name, w, h, _, border in SHAPES:
        x, y = spots[name]
        cut = "nil" if not border else f"Rect.new({border[0]}, {border[1]}, {w-border[2]}, {h-border[3]})"
        lines += [f"\t{name} = {{", f"\t\tat = Vector2.new({x}, {y}),", f"\t\tsize = Vector2.new({w}, {h}),", f"\t\tslice = {cut},", "\t},"]
    lines += ["} :: { [string]: Spot })", "", "return table.freeze(LookSheet)", ""]
    (ROOT / "src/client/LookSheet.luau").write_text("\n".join(lines))


main()
