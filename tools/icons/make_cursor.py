#!/usr/bin/env python3
"""The mouse cursor: a leather gauntlet pointing its index finger up and to the left, the
fingertip exactly on the hotspot (game/assets/ui/cursor.png; its hotspot in game/project.godot, display/mouse_cursor).

Drawn as SVG (the hand upright, the fingertip at the origin, then turned 35 degrees and moved
so the tip lands on the hotspot) and rendered with rsvg-convert at SIZE px. Prints the
hotspot: the fingertip's outline edge, where the click lands.
    python3 tools/icons/make_cursor.py
"""
import os
import subprocess

SIZE = 36                 # px (rendered)
VIEW = 144                # SVG units across: 4 per pixel
TIP = (4.0, 4.0)          # where the fingertip's outline edge goes, in SVG units
ANGLE = -35.0             # degrees: the finger from straight up toward the upper left
SCALE = 1.08              # the hand's size in the view
OUTLINE = 4.0             # SVG units (1 px)

root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
out = os.path.join(root, "game", "assets", "ui", "cursor.png")

# The hand upright, the fingertip's outline edge at (0, -OUTLINE/2): the finger runs down from
# the origin, the back of the hand below it, curled fingers to its right, the thumb to its
# left, a flared cuff at the bottom.
ink = "#1a0f08"
hand = f"""
  <defs>
    <linearGradient id="lea" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#a06a3c"/><stop offset="0.45" stop-color="#7c4e2a"/>
      <stop offset="1" stop-color="#55341b"/>
    </linearGradient>
    <linearGradient id="cuff" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="#4a3322"/><stop offset="1" stop-color="#2c1d12"/>
    </linearGradient>
  </defs>
  <g stroke="{ink}" stroke-width="{OUTLINE}" stroke-linejoin="round">
    <path d="M -20 92 L 46 92 L 55 124 Q 17 132 -29 124 Z" fill="url(#cuff)"/>
    <rect x="-17" y="46" width="60" height="52" rx="13" fill="url(#lea)"/>
    <ellipse cx="-17" cy="72" rx="9" ry="17" transform="rotate(18 -17 72)" fill="url(#lea)"/>
    <rect x="10" y="44" width="12" height="27" rx="6" fill="url(#lea)"/>
    <rect x="21" y="46" width="12" height="25" rx="6" fill="url(#lea)"/>
    <rect x="32" y="49" width="11" height="22" rx="5.5" fill="url(#lea)"/>
    <rect x="-10" y="0" width="20" height="66" rx="10" fill="url(#lea)"/>
  </g>
  <g fill="none" stroke-linecap="round">
    <path d="M -6 30 Q 0 33 6 30" stroke="#3d2412" stroke-width="2.2"/>
    <path d="M -6 46 Q 0 49 6 46" stroke="#3d2412" stroke-width="2.2"/>
    <path d="M -5 8 L -5 24" stroke="#c99566" stroke-width="2.6" opacity="0.55"/>
    <path d="M -24 99 L 50 99" stroke="#c9a14a" stroke-width="2.4"/>
    <path d="M -26 119 Q 17 126 52 119" stroke="#c9a14a" stroke-width="2.4"/>
  </g>
  <g fill="#e0c070" stroke="{ink}" stroke-width="1.2">
    <circle cx="-14" cy="109" r="2.6"/><circle cx="12" cy="111" r="2.6"/><circle cx="38" cy="109" r="2.6"/>
  </g>
"""

svg = f"""<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" viewBox="0 0 {VIEW} {VIEW}">
  <g transform="translate({TIP[0]} {TIP[1]}) rotate({ANGLE}) scale({SCALE}) translate(0 {OUTLINE / 2 / SCALE})">
{hand}
  </g>
</svg>"""

tmp = out + ".svg"
with open(tmp, "w") as f:
    f.write(svg)
subprocess.run(["rsvg-convert", "-w", str(SIZE), "-h", str(SIZE), "-o", out, tmp], check=True)
os.remove(tmp)
px = VIEW / SIZE
print(f"{out}: {SIZE} px, hotspot ({TIP[0] / px:.2f}, {TIP[1] / px:.2f}) -> Vector2({round(TIP[0] / px)}, {round(TIP[1] / px)})")
