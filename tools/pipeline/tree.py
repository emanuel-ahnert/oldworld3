"""A procedural tree: trunk, limbs and branches as tubes, leaves as sprig cards rooted on the
branches, bark and leaf textures drawn here. Replaces generated tree models whose leaves floated
in the air (a generated tree is a cloud of leaf flakes without the twigs holding them).

blender -b --python tools/pipeline/tree.py -- <species> <out.glb> [seed]
species: beech, linden, birch, oak, olive, lavender, cypress, bush, pine, snowpine, darkpine, deadtree, thicket,
gloomshrub, thornbush, bloodbush, palm, broadpalm
(SPECIES below)

- The skeleton: the trunk grows up (a leader into the crown for most species), limbs leave it
  in a spiral (137.5 degrees apart) at the species' angle, as long as the crown's outline
  allows at that height (`profile`), branches leave the limbs. Every segment bends a little at
  random, toward the light (`up`) or under its weight (`droop`).
- Leaves: cards with a sprig texture (a twig with leaves on it, four variants in a 2x2 atlas),
  their base on a branch, pointing away from it. Each card is two quads back to back (single
  sided, so both faces get the same normal); the normals are bent out of the crown's middle, so
  the crown shades like one volume instead of a thousand flat cards. Cards deep inside the crown
  take the darker atlas cells (cheap ambient occlusion).
- Two materials: bark (opaque, a tiling texture) and leaves (alpha clip, glTF MASK via a Round
  node). One mesh, two surfaces: what scatter.gd expects.
Sizes are in meters for a full-grown tree; the game scales trees to their height anyway.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import common  # noqa: E402

a = common.args()
SPECIES_NAME, OUT = a[0], Path(a[1])
SEED = int(a[2]) if len(a) > 2 else 1

# height m; trunk: share of the height bare / where the leader ends / radius at the base;
# limbs: count, angle from vertical (deg), spread of it, crown radius (m), outline profile;
# branches per limb, their angle, length share; card size m, cards per branch;
# leaf: shape, colors; bark: kind, color.
# fine: the finer textures (fine_atlas, fine_bark): leaves of `leaf_m` m, bark with its height in alpha.
SPECIES = {
    "beech": dict(height=14.0, bare=0.3, leader=0.82, trunk_r=0.32, flare=1.5, wiggle=0.12,
                  limbs=16, limb_angle=55, limb_spread=14, crown_r=5.6, profile=(0.7, 0.8),
                  up=0.10, droop=0.02, branches=10, branch_angle=48, branch_len=0.42,
                  card=1.3, cards=10, limb_cards=6,
                  leaf="oval", leaf_rgb=(0.25, 0.43, 0.12), leaf_var=0.12,
                  fine=True, leaf_m=0.15,
                  bark="smooth", bark_rgb=(0.50, 0.49, 0.45)),
    "linden": dict(height=12.0, bare=0.25, leader=0.7, trunk_r=0.36, flare=1.6, wiggle=0.14,
                   limbs=14, limb_angle=58, limb_spread=14, crown_r=5.6, profile=(0.6, 0.95),
                   up=0.08, droop=0.03, branches=9, branch_angle=50, branch_len=0.45,
                   card=1.35, cards=9, limb_cards=6,
                   leaf="heart", leaf_rgb=(0.29, 0.46, 0.13), leaf_var=0.12,
                   fine=True, leaf_m=0.155, plates=(4, 15),
                  bark="furrowed", bark_rgb=(0.33, 0.29, 0.25)),
    "birch": dict(height=13.0, bare=0.22, leader=0.97, trunk_r=0.18, flare=1.3, wiggle=0.08,
                  limbs=20, limb_angle=42, limb_spread=10, crown_r=2.9, profile=(0.45, 0.7),
                  up=0.12, droop=0.14, branches=7, branch_angle=40, branch_len=0.5,
                  card=1.0, cards=8, limb_cards=5,
                  leaf="birch", leaf_rgb=(0.33, 0.49, 0.16), leaf_var=0.14,
                  fine=True, leaf_m=0.115,
                  bark="birch", bark_rgb=(0.86, 0.85, 0.80)),
    "olive": dict(height=6.0, bare=0.3, leader=0.0, trunk_r=0.36, flare=1.7, wiggle=0.22,
                  leaders=3, limbs=13, limb_angle=62, limb_spread=14, crown_r=3.6, profile=(0.5, 0.7),
                  up=0.03, droop=0.06, branches=9, branch_angle=55, branch_len=0.5,
                  card=0.85, cards=12, limb_cards=7,
                  leaf="lance", leaf_rgb=(0.40, 0.47, 0.30), leaf_var=0.10, leaf_under=(0.62, 0.66, 0.56),
                  bark="gnarled", bark_rgb=(0.42, 0.40, 0.36), gnarl=0.22),
    "bush": dict(height=1.8, bare=0.04, leader=0.0, trunk_r=0.05, flare=1.2, wiggle=0.2,
                 leaders=6, leader_angle=(30, 55), leader_len=(0.45, 0.6), limbs=12, limb_angle=60,
                 limb_spread=15, crown_r=1.25, profile=(0.35, 0.6),
                 up=0.08, droop=0.05, branches=5, branch_angle=50, branch_len=0.6,
                 card=0.55, cards=8, limb_cards=6,
                 leaf="oval", leaf_rgb=(0.22, 0.40, 0.12), leaf_var=0.14,
                 fine=True, leaf_m=0.085, side_twigs=7,
                  bark="smooth", bark_rgb=(0.32, 0.27, 0.22)),
    "cypress": dict(height=13.0, bare=0.04, leader=1.0, trunk_r=0.22, flare=1.25, wiggle=0.03,
                    limbs=60, limb_angle=24, limb_spread=6, crown_r=1.05, profile=(1.0, 0.35),
                    up=0.25, droop=0.0, branches=4, branch_angle=30, branch_len=0.55,
                    card=0.95, cards=5, limb_cards=4, column=True,
                    leaf="spray", leaf_rgb=(0.15, 0.27, 0.11), leaf_var=0.08,
                    bark="furrowed", bark_rgb=(0.36, 0.27, 0.21)),
    # Conifers (the North's pines, replacing generated models with floating parts): a straight
    # leader, many limbs nearly level in a cone (`cone`: the outline's power), sagging, twigs
    # hanging off them, needle sprigs. The game's leaf shader lays snow on what faces up.
    # `planar`: twigs and sprigs spread to the limb's sides in its (nearly level) plane, as on a
    # real conifer, instead of all round it.
    "pine": dict(planar=True, height=15.0, bare=0.1, leader=1.0, trunk_r=0.3, flare=1.35, wiggle=0.04,
                 limbs=58, limb_angle=80, limb_spread=8, crown_r=3.4, profile=(1.0, 1.0), cone=0.95,
                 up=0.02, droop=0.05, branches=8, branch_angle=55, branch_len=0.42,
                 card=1.05, cards=11, limb_cards=12,
                 leaf="needle", leaf_rgb=(0.13, 0.25, 0.12), leaf_var=0.08,
                 bark="furrowed", bark_rgb=(0.36, 0.26, 0.2)),
    "snowpine": dict(planar=True, height=11.0, bare=0.08, leader=1.0, trunk_r=0.24, flare=1.3, wiggle=0.05,
                     limbs=48, limb_angle=84, limb_spread=8, crown_r=3.0, profile=(1.0, 1.0), cone=0.8,
                     up=0.01, droop=0.07, branches=8, branch_angle=55, branch_len=0.45,
                     card=1.0, cards=12, limb_cards=12,
                     leaf="needle", leaf_rgb=(0.11, 0.22, 0.13), leaf_var=0.08,
                     bark="furrowed", bark_rgb=(0.33, 0.25, 0.2)),
    # The Unholy lands' pine: black-green, ragged, sagging heavily, a twisted trunk.
    "darkpine": dict(planar=True, height=14.0, bare=0.12, leader=1.0, trunk_r=0.32, flare=1.6, wiggle=0.08,
                     limbs=50, limb_angle=82, limb_spread=14, crown_r=3.8, profile=(1.0, 1.0), cone=0.75,
                     up=0.0, droop=0.11, branches=7, branch_angle=60, branch_len=0.45,
                     card=0.9, cards=8, limb_cards=8, leafy=0.8,
                     leaf="needle", leaf_rgb=(0.1, 0.15, 0.09), leaf_var=0.12,
                     bark="gnarled", bark_rgb=(0.21, 0.18, 0.16), gnarl=0.12),
    # A dead tree: gnarled, leafless but for a few withered leaves, its branches ending in fine
    # twiglets (`twiglets` per twig) against the sky.
    "deadtree": dict(height=9.0, bare=0.28, leader=0.55, trunk_r=0.34, flare=1.8, wiggle=0.2,
                     limbs=12, limb_angle=50, limb_spread=18, crown_r=4.2, profile=(0.6, 0.8),
                     up=0.07, droop=0.03, branches=9, branch_angle=45, branch_len=0.5, twiglets=5,
                     card=0.45, cards=1, limb_cards=0, leafy=0.15,
                     leaf="oval", leaf_rgb=(0.34, 0.25, 0.14), leaf_var=0.2,
                     bark="gnarled", bark_rgb=(0.24, 0.21, 0.19), gnarl=0.3),
    # The gnarled oak (the grassland's rare big tree; replaced a generated model whose crown was
    # a few solid slabs): a short, thick trunk forking low into heavy limbs that spread wide
    # (`taper`: the trunk's top radius share, thicker than the olive's), a broad dome of lobed
    # leaves.
    "oak": dict(height=12.0, bare=0.34, leader=0.0, trunk_r=0.74, flare=1.9, wiggle=0.15, taper=0.72,
                leaders=4, leader_angle=(30, 46), leader_len=(0.5, 0.6), limb_from=0.45, limbs=26, limb_angle=60,
                limb_spread=12, crown_r=7.0, profile=(0.55, 0.5), leafy=0.9,
                up=0.09, droop=0.02, branches=10, branch_angle=50, branch_len=0.45,
                card=1.35, cards=11, limb_cards=7,
                leaf="oak", leaf_rgb=(0.22, 0.37, 0.11), leaf_var=0.12,
                fine=True, leaf_m=0.17, plates=(5, 11),
                  bark="furrowed", bark_rgb=(0.35, 0.32, 0.28), gnarl=0.14),
    # Lavender (the Mediterranean's bushes and fields; replaced a generated model, a few solid
    # purple slabs): a low, round tuft of thin stems rising from the ground, each card a few
    # stems ending in spikes of purple florets (`card_up`: the cards stand up, not out).
    "lavender": dict(height=0.85, bare=0.02, leader=0.0, trunk_r=0.025, flare=1.1, wiggle=0.12,
                     leaders=14, leader_angle=(20, 68), leader_len=(0.32, 0.5), limbs=24, limb_angle=22,
                     limb_spread=12, crown_r=0.8, profile=(0.4, 0.5),
                     up=0.25, droop=0.0, branches=3, branch_angle=22, branch_len=0.55,
                     card=0.5, cards=4, limb_cards=4, limb_t0=0.3, leader_cards=3, card_up=0.55,
                     leaf="lavender", leaf_rgb=(0.44, 0.22, 0.8), leaf_var=0.1, leaf_under=(0.42, 0.5, 0.36),
                     bark="smooth", bark_rgb=(0.36, 0.42, 0.3)),
    # The date palm (the Desert's oases; replaced a generated model with solid fronds standing
    # off its trunk): a tall, slightly leaning ringed trunk, no limbs; a crown of `fronds`
    # arching out of its top (`frond_len` m, `card` m wide), young ones up, old ones hanging,
    # the lowest dry. Each frond one bent strip folded along its rachis (shapes: the leaflets).
    "palm": dict(palm=True, height=9.0, bare=0.82, leader=1.0, trunk_r=0.22, flare=1.45, wiggle=0.02, taper=0.8,
                 lean=0.16, limbs=0, limb_angle=0, limb_spread=0, crown_r=4.0, profile=(0.5, 0.5),
                 up=0.05, droop=0.0, branches=0, branch_angle=0, branch_len=0,
                 card=1.35, cards=0, limb_cards=0, fronds=22, frond_len=(3.8, 4.9), dry=3,
                 leaf="frond", leaf_rgb=(0.25, 0.39, 0.13), leaf_var=0.1,
                 bark="palm", bark_rgb=(0.44, 0.37, 0.29)),
    # The broad palm (the Ancient Desert's oases): stockier, a fuller crown of more, wider
    # fronds with broad, close leaflets (`leaflet`: half-width m, gap m, angle deg from the
    # rachis's side), folded down more (`fold` deg), a brighter green.
    "broadpalm": dict(palm=True, height=7.5, bare=0.78, leader=1.0, trunk_r=0.27, flare=1.5, wiggle=0.03, taper=0.85,
                      lean=0.1, limbs=0, limb_angle=0, limb_spread=0, crown_r=4.0, profile=(0.5, 0.5),
                      up=0.05, droop=0.0, branches=0, branch_angle=0, branch_len=0,
                      card=1.75, cards=0, limb_cards=0, fronds=28, frond_len=(3.4, 4.4), dry=2,
                      leaflet=(0.085, (0.1, 0.125), (48, 60)), fold=(30, 42),
                      leaf="frond", leaf_rgb=(0.3, 0.47, 0.14), leaf_var=0.1,
                      bark="palm", bark_rgb=(0.47, 0.4, 0.31)),
    # The Unholy thicket: a dense, sickly mound of leaves down to the ground.
    "thicket": dict(height=1.6, bare=0.02, leader=0.0, trunk_r=0.05, flare=1.2, wiggle=0.22,
                    leaders=11, leader_angle=(45, 75), leader_len=(0.42, 0.62), limbs=22, limb_angle=70,
                    limb_spread=18, crown_r=1.5, profile=(0.25, 0.4),
                    up=0.0, droop=0.14, branches=7, branch_angle=50, branch_len=0.6,
                    card=0.45, cards=16, limb_cards=12, limb_t0=0.05, leader_cards=10,
                    leaf="heart", leaf_rgb=(0.19, 0.27, 0.12), leaf_var=0.16,
                    bark="smooth", bark_rgb=(0.22, 0.2, 0.18)),
    # Others among the thickets (scatter.gd MIX): a tall shrub of many bare-footed stems, its dull
    # leaves in patches.
    "gloomshrub": dict(height=3.0, bare=0.06, leader=0.0, trunk_r=0.06, flare=1.3, wiggle=0.2,
                       leaders=8, leader_angle=(12, 38), leader_len=(0.6, 0.85), limb_from=0.3, limbs=22, limb_angle=42,
                       limb_spread=16, crown_r=1.45, profile=(0.55, 0.6),
                       up=0.08, droop=0.06, branches=5, branch_angle=48, branch_len=0.55,
                       card=0.55, cards=8, limb_cards=5, leafy=0.72,
                       leaf="oval", leaf_rgb=(0.15, 0.2, 0.11), leaf_var=0.18,
                       bark="gnarled", bark_rgb=(0.2, 0.17, 0.15)),
    # A tangle of thorny, all but leafless canes, arching over to the ground.
    "thornbush": dict(height=1.9, bare=0.03, leader=0.0, trunk_r=0.05, flare=1.2, wiggle=0.34,
                      leaders=10, leader_angle=(18, 66), leader_len=(0.55, 0.85), limbs=20, limb_angle=52,
                      limb_spread=22, crown_r=1.6, profile=(0.35, 0.5),
                      up=0.0, droop=0.16, branches=5, branch_angle=55, branch_len=0.55, twiglets=3,
                      card=0.17, cards=1, limb_cards=0, leafy=0.3,
                      leaf="lance", leaf_rgb=(0.2, 0.1, 0.07), leaf_var=0.2,
                      bark="gnarled", bark_rgb=(0.19, 0.15, 0.14)),
    # A low, spreading bush with leaves the colour of old wine.
    "bloodbush": dict(height=1.1, bare=0.02, leader=0.0, trunk_r=0.04, flare=1.2, wiggle=0.24,
                      leaders=10, leader_angle=(40, 74), leader_len=(0.5, 0.75), limbs=18, limb_angle=58,
                      limb_spread=18, crown_r=1.2, profile=(0.3, 0.45),
                      up=0.06, droop=0.06, branches=5, branch_angle=50, branch_len=0.6,
                      card=0.38, cards=10, limb_cards=8, limb_t0=0.1, leader_cards=8, leafy=0.9,
                      leaf="birch", leaf_rgb=(0.23, 0.085, 0.095), leaf_var=0.2, leaf_under=(0.2, 0.16, 0.11),
                      bark="smooth", bark_rgb=(0.2, 0.15, 0.14)),
}
S = SPECIES[SPECIES_NAME]
rng = random.Random(SEED)
nrng = np.random.default_rng(SEED)
H = S["height"]
UP = Vector((0, 0, 1))


def rnd(a, b):
    return rng.uniform(a, b)


def perp(d):
    p = d.cross(Vector((1, 0, 0)) if abs(d.x) < 0.9 else Vector((0, 1, 0)))
    return p.normalized()


def turned(d, angle, azimuth):
    """`d` tipped by `angle` (rad) toward the azimuth (rad) around it."""
    p = perp(d)
    p = Matrix.Rotation(azimuth, 3, d) @ p
    return (d * math.cos(angle) + p * math.sin(angle)).normalized()


def flat_frame(d):
    """A branch's level plane: its sideways direction and the plane's normal (pointing up)."""
    side = d.cross(UP)
    if side.length < 1e-3:
        side = perp(d)
    side.normalize()
    return side, side.cross(d).normalized()


def in_plane(d, angle, sgn, tilt=0.08):
    """`d` turned by `angle` (rad) to one side (sgn) within its level plane, tilted a little."""
    side, nrm = flat_frame(d)
    return (d * math.cos(angle) + side * sgn * math.sin(angle) + nrm * rnd(-tilt, tilt)).normalized()


# --- the skeleton -----------------------------------------------------------------------------
class Branch:
    def __init__(self, pts, radii, level):
        self.pts, self.radii, self.level = pts, radii, level

    def at(self, t):
        f = t * (len(self.pts) - 1)
        i = min(int(f), len(self.pts) - 2)
        k = f - i
        return self.pts[i].lerp(self.pts[i + 1], k), self.radii[i] + (self.radii[i + 1] - self.radii[i]) * k, \
            (self.pts[i + 1] - self.pts[i]).normalized()


def grow(start, d, length, r0, r1, level, seg=None, wiggle=None, up=None, droop=None):
    seg = seg or max(0.25, length / (10 if level == 0 else 6))
    n = max(2, int(round(length / seg)))
    step = length / n
    pts, radii = [start.copy()], [r0]
    p, d = start.copy(), d.normalized()
    wig = S["wiggle"] if wiggle is None else wiggle
    for i in range(n):
        d = (d + Vector((rnd(-1, 1), rnd(-1, 1), rnd(-1, 1))) * wig
             + UP * (S["up"] if up is None else up) * (0.3 if level == 0 else 1.0)
             - UP * (S["droop"] if droop is None else droop) * (level * level) * (i / n)).normalized()
        p = p + d * step
        pts.append(p.copy())
        radii.append(r0 + (r1 - r0) * ((i + 1) / n) ** 0.8)
    return Branch(pts, radii, level)


branches = []
crown_base = S["bare"] * H
crown_top = H
crown_mid = Vector((0, 0, (crown_base + crown_top) / 2))


def outline(t):
    """The crown's radius share at height share t (0 at its base, 1 at the top)."""
    peak, fullness = S["profile"]
    if S.get("cone"):
        return max(0.05, (1 - min(max(t, 0.0), 1.0)) ** S["cone"])
    if S.get("column"):
        return max(0.08, (1 - t) ** 0.45 * min(1.0, 0.75 + t * 2.5)) * (0.9 + 0.1 * fullness)
    x = min(max(t, 0.0), 1.0) ** (1.0 / max(peak, 0.05) * 0.5)
    return max(0.12, math.sin(math.pi * x) ** fullness)


trunk_len = H * (S["leader"] if S["leader"] > 0 else S["bare"] * 1.15)
trunk = grow(Vector((0, 0, 0)), turned(UP, S.get("lean", 0.0), rnd(0, 6.28)), trunk_len, S["trunk_r"],
             S["trunk_r"] * S.get("taper", 0.12 if S["leader"] > 0.9 else 0.45), 0, wiggle=S["wiggle"] * 0.5)
branches.append(trunk)
# The root flare: the first ring wider.
trunk.radii[0] *= S["flare"]
trunk.radii[1] *= 1 + (S["flare"] - 1) * 0.35

sources = []      # (branch, t from, t to) limbs come from
if S["leader"] > 0:
    sources.append((trunk, S["bare"] / S["leader"], 0.97))
else:
    # Olive: the trunk forks into a few leaders spreading out, limbs come from them.
    top, rt, dt = trunk.at(1.0)
    for k in range(S["leaders"]):
        az = k * 2 * math.pi / S["leaders"] + rnd(-0.25, 0.25)
        la0, la1 = S.get("leader_angle", (24, 34))
        ll0, ll1 = S.get("leader_len", (0.4, 0.5))
        d = turned(UP, math.radians(rnd(la0, la1)), az)
        ld = grow(top, d, H * rnd(ll0, ll1), rt * 0.72, rt * 0.2, 0, wiggle=S["wiggle"])
        branches.append(ld)
        sources.append((ld, S.get("limb_from", 0.25), 0.95))

limbs = []
az = rnd(0, 6.28)
for src, t0, t1 in sources:
    count = S["limbs"] // len(sources) + (1 if S["leader"] <= 0 else 0)
    for i in range(count):
        t = t0 + (t1 - t0) * (i + rnd(0.1, 0.9)) / count
        p, r, d = src.at(t)
        az += math.radians(137.5) + rnd(-0.3, 0.3)
        ht = (p.z - crown_base) / (crown_top - crown_base)
        ang = math.radians(S["limb_angle"] + rnd(-1, 1) * S["limb_spread"] - 14 * max(ht - 0.5, 0))
        dd = turned(UP if src is trunk else d, ang, az)
        reach = S["crown_r"] * outline(ht) * rnd(0.85, 1.1)
        length = reach / max(math.sin(ang), 0.35) * (1.0 if S.get("column") else 0.95)
        if length < 0.3:
            continue
        lb = grow(p, dd, length, min(r * 0.62, S["trunk_r"] * 0.5) * (0.6 if S.get("column") else 1.0), 0.02, 1)
        branches.append(lb)
        limbs.append(lb)

twigs = []
for lb in limbs:
    length = sum((lb.pts[i + 1] - lb.pts[i]).length for i in range(len(lb.pts) - 1))
    n = max(2, int(S["branches"] * min(1.3, length / (S["crown_r"] * 0.9))))
    baz = rnd(0, 6.28)
    for i in range(n):
        t = 0.25 + 0.72 * (i + rnd(0.2, 0.8)) / n
        p, r, d = lb.at(t)
        baz += math.radians(137.5) + rnd(-0.4, 0.4)
        if S.get("planar"):
            dd = in_plane(d, math.radians(S["branch_angle"] + rnd(-12, 12)), 1 if i % 2 else -1)
        else:
            dd = turned(d, math.radians(S["branch_angle"] + rnd(-12, 12)), baz)
            dd = (dd + UP * 0.15).normalized()
        tw = grow(p, dd, length * S["branch_len"] * (1.1 - 0.6 * t) * rnd(0.7, 1.1), max(r * 0.6, 0.015), 0.008, 2)
        branches.append(tw)
        twigs.append(tw)

# Twiglets (the dead tree): fine forks off every twig.
for tw in list(twigs) if S.get("twiglets") else []:
    tl = sum((tw.pts[i + 1] - tw.pts[i]).length for i in range(len(tw.pts) - 1))
    taz = rnd(0, 6.28)
    for i in range(S["twiglets"]):
        t = 0.3 + 0.65 * (i + rnd(0.2, 0.8)) / S["twiglets"]
        p, r, d = tw.at(t)
        taz += math.radians(137.5) + rnd(-0.4, 0.4)
        dd = (turned(d, math.radians(rnd(30, 55)), taz) + UP * 0.2).normalized()
        branches.append(grow(p, dd, tl * rnd(0.25, 0.4), max(r * 0.6, 0.006), 0.003, 3, droop=0.01))

# --- tubes --------------------------------------------------------------------------------------
V, N, UV, F, MAT = [], [], [], [], []      # positions, normals, uvs, faces (vertex index lists), material
SIDES = {0: 14, 1: 7, 2: 3, 3: 3} if S.get("fine") else {0: 9, 1: 5, 2: 3, 3: 3}
## Every how many points of a branch's path its tube takes a ring: twigs (inside the crown,
## hardly seen) every other one. The path itself stays (the leaves sit on it): the same tree,
## a third of its branch triangles (they were half of the model's).
RING_EVERY = {0: 1, 1: 1, 2: 2, 3: 2}


def tube(b):
    sides = SIDES[b.level]
    base = len(V)
    keep = list(range(0, len(b.pts), RING_EVERY[b.level]))
    if keep[-1] != len(b.pts) - 1:
        keep.append(len(b.pts) - 1)
    b = Branch([b.pts[i] for i in keep], [b.radii[i] for i in keep], b.level)
    # Frames along the branch (parallel transport, so the tube doesn't twist).
    d0 = (b.pts[1] - b.pts[0]).normalized()
    nrm = perp(d0)
    along = 0.0
    circ0 = 2 * math.pi * max(b.radii[0], 0.02)
    for i, p in enumerate(b.pts):
        d = (b.pts[min(i + 1, len(b.pts) - 1)] - b.pts[max(i - 1, 0)]).normalized()
        nrm = (nrm - d * nrm.dot(d)).normalized()
        bin_ = d.cross(nrm)
        if i:
            along += (b.pts[i] - b.pts[i - 1]).length
        for k in range(sides + 1):
            ang = 2 * math.pi * k / sides
            out = nrm * math.cos(ang) + bin_ * math.sin(ang)
            # Bark bulges: a little noise in the radius (trunks and limbs).
            bump = 1.0 + (0.06 * math.sin(3 * ang + i * 1.7) if b.level == 0 else 0.0)
            if b.level == 0 and S.get("gnarl"):
                # Gnarled (olive): twisted ridges spiralling up and knobbly swellings.
                g = S["gnarl"]
                bump += g * math.sin(2 * ang + i * 0.9) * 0.7 + g * 0.5 * math.sin(5 * ang - i * 1.3) * (1 - i / len(b.pts))
            V.append(p + out * b.radii[i] * bump)
            N.append(out)
            UV.append((k / sides * (2 if b.level == 0 else 1), along / circ0 * (2 if b.level == 0 else 1)))
    ring = sides + 1
    for i in range(len(b.pts) - 1):
        for k in range(sides):
            a0 = base + i * ring + k
            F.append((a0, a0 + 1, a0 + ring + 1, a0 + ring))
            MAT.append(0)


for b in branches:
    tube(b)

# --- leaf cards --------------------------------------------------------------------------------
crown_r = S["crown_r"]


def card(p, out, size, inner, plane=None):
    """A sprig card from p along `out`, two quads back to back; normals bent out of the crown.
    plane: the normal of the level plane it lies in (a conifer's spray), else turned at random."""
    side = out.cross(plane if plane is not None else Vector((rnd(-1, 1), rnd(-1, 1), rnd(-1, 1))).normalized())
    if side.length < 1e-3:
        side = perp(out)
    side.normalize()
    face = side.cross(out).normalized()
    if face.z < 0:
        face = -face
        side = -side
    w = size * rnd(0.8, 1.1)
    h = size * rnd(0.85, 1.15)
    rel = p + out * h * 0.5 - crown_mid
    rel.z *= crown_r / max((crown_top - crown_base) / 2, 0.1)
    sph = rel.normalized() if rel.length > 1e-3 else UP
    # Atlas cell: 0..3, darker inside the crown.
    cell = 3 if inner > 0.75 else (2 if inner > 0.5 else rng.choice((0, 1)))
    cu, cv = (cell % 2) * 0.5, (cell // 2) * 0.5
    corners = [p - side * w / 2, p + side * w / 2, p + side * w / 2 + out * h, p - side * w / 2 + out * h]
    if min(c.z for c in corners) < 0.03 * H:
        return                    # under the ground: the model's bottom must be the trunk's foot
    uvs = [(cu, cv), (cu + 0.5, cv), (cu + 0.5, cv + 0.5), (cu, cv + 0.5)]
    # One quad (the leaf material is double-sided; the game's leaf shader keeps this normal on
    # both sides: two quads back to back were half of a tree's triangles).
    for flip in (False,):
        base = len(V)
        n = (sph * 0.75 + (face if not flip else -face) * 0.25).normalized()
        for c, uv in zip(corners, uvs):
            V.append(c)
            N.append(n)
            UV.append(uv)
        F.append((base, base + 1, base + 2, base + 3) if not flip else (base + 3, base + 2, base + 1, base))
        MAT.append(1)


def place_cards(b, count, t0):
    for i in range(count):
        t = t0 + (1 - t0) * (i + rnd(0.1, 0.9)) / count
        p, r, d = b.at(t)
        rel = p - crown_mid
        rel.z *= crown_r / max((crown_top - crown_base) / 2, 0.1)
        inner = 1.0 - min(rel.length / crown_r, 1.0)
        if S.get("planar"):
            # In the branch's level plane, to either side in turn, lying flat (facing up).
            side, nrm = flat_frame(d)
            out = in_plane(d, math.radians(rnd(30, 75)), 1 if i % 2 else -1, tilt=0.15)
            tipped = (nrm + side * rnd(-0.35, 0.35) + d * rnd(-0.2, 0.2)).normalized()   # (not all dead flat: edge-on they vanished)
            card(p, out, S["card"] * 1.15, inner, plane=tipped)
            continue
        out = turned(d, math.radians(rnd(25, 70)), rnd(0, 6.28))
        card(p, (out + rel.normalized() * 0.4 + UP * S.get("card_up", 0.15)).normalized(), S["card"], inner)
    # The tip: a sprig continuing the branch.
    p, r, d = b.at(1.0)
    card(p - d * S["card"] * 0.15, d, S["card"], 0.0, plane=flat_frame(d)[1] if S.get("planar") else None)


for tw in twigs:
    if rng.random() < S.get("leafy", 1.0):      # (the dead tree: a few twigs keep a leaf)
        place_cards(tw, S["cards"], 0.2)
for lb in limbs:
    if S["limb_cards"]:
        place_cards(lb, S["limb_cards"], S.get("limb_t0", 0.55))
for src, _, _ in sources:
    if S.get("leader_cards") and src is not trunk:
        place_cards(src, S["leader_cards"], 0.05)     # (the thicket: leafy down to the ground)
if S["leader"] > 0.9 and not S.get("palm"):
    place_cards(trunk, S["limb_cards"] * 2, 0.85)


def frond(top, az, elev, length, cell, nseg=9):
    """A palm frond from inside the trunk's top: its rachis arching out and down under its
    weight, the strip folded along it (the leaflets hang to both sides: seen from the side it
    is not a line). Three vertices a row (left edge, rachis, right edge), the atlas cell's
    width across, its height along."""
    horiz = Vector((math.cos(az), math.sin(az), 0))
    d = (horiz * math.cos(elev) + UP * math.sin(elev)).normalized()
    p = top - UP * 0.15 + horiz * 0.05
    sag = rnd(0.11, 0.17) * (1.4 - math.sin(elev))        # the flatter it starts, the more it sags
    fold = math.radians(rnd(*S.get("fold", (22, 34))))
    cu, cv = (cell % 2) * 0.5, (cell // 2) * 0.5
    step = length / nseg
    base = len(V)
    for i in range(nseg + 1):
        t = i / nseg
        side = d.cross(UP)
        side = side.normalized() if side.length > 1e-3 else perp(d)
        up = side.cross(d).normalized()
        w = S["card"] / 2 * rnd(0.95, 1.05)
        sph = (p - Vector((0, 0, H))).normalized()
        for k, off in enumerate((-(side * math.cos(fold)) - up * math.sin(fold), Vector(), side * math.cos(fold) - up * math.sin(fold))):
            V.append(p + off * w)
            N.append((sph * 0.45 + up * 0.55).normalized())
            UV.append((cu + 0.25 * k, cv + 0.5 * t))
        if i < nseg:
            d = (d - UP * sag * (0.4 + t)).normalized()
            p = p + d * step
    for i in range(nseg):
        r0, r1 = base + i * 3, base + (i + 1) * 3
        for k in range(2):
            F.append((r0 + k, r0 + k + 1, r1 + k + 1, r1 + k))
            MAT.append(1)


if S.get("palm"):
    top, _, _ = trunk.at(1.0)
    n = S["fronds"]
    az = rnd(0, 6.28)
    for k in range(n):
        az += math.radians(137.5) + rnd(-0.15, 0.15)
        old = k / (n - 1)                                  # 0 the youngest (up) .. 1 the oldest (hanging)
        dry = k >= n - S["dry"]
        elev = math.radians(62 - 95 * old + rnd(-6, 6)) if not dry else math.radians(rnd(-75, -60))
        lo, hi = S["frond_len"]
        frond(top, az, elev, rnd(lo, hi) * (0.75 if k < 3 else 1.0) * (0.8 if dry else 1.0),
              3 if dry else rng.choice((0, 1, 2)))

print(f"TREE {SPECIES_NAME}: {len(branches)} branches ({len(limbs)} limbs, {len(twigs)} twigs), "
      f"{sum(1 for m in MAT if m == 1)} leaf cards, {len(F)} faces, {len(V)} vertices")


# --- textures ---------------------------------------------------------------------------------
def periodic_noise(h, w, fy, fx, power=2.0, seed=0):
    """Tileable noise: random spectrum, falloff 1/f^power, anisotropic by (fy, fx) cutoffs."""
    g = np.random.default_rng(seed)
    ky = np.fft.fftfreq(h)[:, None] * h / fy
    kx = np.fft.fftfreq(w)[None, :] * w / fx
    k = np.sqrt(ky * ky + kx * kx)
    k[0, 0] = 1
    spec = (g.normal(size=(h, w)) + 1j * g.normal(size=(h, w))) / k ** power
    spec[0, 0] = 0
    n = np.real(np.fft.ifft2(spec))
    return (n - n.mean()) / (n.std() + 1e-9)


def bark_image():
    h, w = 512, 256
    c = np.array(S["bark_rgb"])
    kind = S["bark"]
    if kind == "smooth":          # beech: smooth grey with soft lichen patches
        n = periodic_noise(h, w, 30, 30, 1.6, 1) * 0.05 + periodic_noise(h, w, 4, 8, 2.0, 2) * 0.04
        img = c[None, None, :] * (1 + n[..., None])
        lich = np.clip(periodic_noise(h, w, 10, 10, 1.8, 3) - 1.1, 0, 1)[..., None]
        img = img * (1 - lich * 0.5) + np.array([0.45, 0.5, 0.35]) * lich * 0.5
    elif kind == "birch":         # white with black horizontal lenticels and dark patches
        n = periodic_noise(h, w, 40, 20, 1.5, 1) * 0.04
        img = c[None, None, :] * (1 + n[..., None])
        dash = periodic_noise(h, w, 2.5, 40, 1.2, 4)
        mark = np.clip((dash - 1.6) * 1.5, 0, 1)
        patch = np.clip((periodic_noise(h, w, 12, 10, 2.2, 5) - 1.3) * 1.2, 0, 1)
        dark = np.clip(mark + patch, 0, 1)[..., None]
        img = img * (1 - dark) + np.array([0.08, 0.07, 0.07]) * dark
    elif kind == "palm":          # a palm's stem: rings of old leaf bases, staggered round it
        y = np.arange(h)[:, None] / h
        x = np.arange(w)[None, :] / w
        col = np.floor(x * 6)
        ph = (y * 9 + 0.5 * (col % 2)) % 1.0
        ring = np.clip(1 - np.abs(ph - 0.15) / 0.12, 0, 1) ** 1.5
        n = periodic_noise(h, w, 30, 20, 1.5, 8) * 0.06 + periodic_noise(h, w, 6, 30, 1.8, 9) * 0.05
        shade = (0.88 + 0.22 * ph) * (1 - 0.45 * ring) + n
        img = c[None, None, :] * shade[..., None]
    else:                         # furrowed / gnarled: vertical ridges and cracks
        ridges = periodic_noise(h, w, 3 if kind == "furrowed" else 8, 26, 1.8, 6)
        cracks = np.clip(-ridges - 0.4, 0, 2)
        n = periodic_noise(h, w, 40, 40, 1.4, 7) * 0.05
        shade = 1 + 0.12 * ridges - 0.35 * cracks + n
        img = c[None, None, :] * shade[..., None]
    return np.clip(img, 0, 1)


def leaf_mask(u, wv, shape):
    """Leaf outline in leaf coordinates: u 0..1 base to tip, wv across (signed)."""
    u = np.clip(u, 0, 1)
    if shape == "oval":
        half = 0.42 * np.sin(np.pi * u) ** 0.85 * (1 - 0.25 * u)
    elif shape == "heart":
        half = 0.55 * np.sin(np.pi * u ** 0.75) ** 0.8 * (1 - 0.3 * u) + 0.08 * np.exp(-((u - 0.05) / 0.05) ** 2)
    elif shape == "birch":
        half = 0.5 * u ** 0.35 * (1 - u) ** 0.9 * 1.4
        half *= 1 + 0.08 * np.sin(u * 60)          # serrated edge
    elif shape == "oak":                           # rounded lobes, four or five a side
        half = 0.4 * np.sin(np.pi * u) ** 0.7 * (1 - 0.2 * u) * (0.7 + 0.3 * np.abs(np.sin(u * np.pi * 4.5)))
    elif shape == "needle":
        half = 0.05 * np.sin(np.pi * u) ** 0.3
    elif shape == "lance":
        half = 0.14 * np.sin(np.pi * u) ** 0.6
    else:                                          # spray: scale foliage, a narrow frond
        half = 0.3 * np.sin(np.pi * u) ** 0.5 * (1 + 0.25 * np.sin(u * 40))
    return np.abs(wv) < half, half


def leaf_atlas():
    """Four sprigs (2x2) on 1024x1024, drawn at 2x and filtered down: a twig from the bottom of
    each cell, leaves alternating along it; cells 2 and 3 darker (inner crown)."""
    R = 1024
    SS = 2
    big = R * SS
    rgb = np.zeros((big, big, 3))
    alpha = np.zeros((big, big))
    shape = S["leaf"]
    base = np.array(S["leaf_rgb"])
    under = np.array(S.get("leaf_under", S["leaf_rgb"]))
    cell = big // 2
    yy, xx = np.mgrid[0:cell, 0:cell] / cell        # y down in the image
    for ci in range(4):
        r = random.Random(SEED * 10 + ci)
        tone = (1.08, 1.0, 0.86, 0.74)[ci]
        crgb = np.zeros((cell, cell, 3))
        ca = np.zeros((cell, cell))
        if shape == "frond":
            # A palm frond along the cell (v 0 its base .. 1 its tip, across x 0..1 its width,
            # drawn in meters of a 3.8 x 1.35 m frond): a pale rachis, narrow leaflets angled
            # toward the tip, longest at its middle; cell 3 a dead one, brown and ragged.
            L, W = 3.8, S["card"]
            lhalf, lgap, lang = S.get("leaflet", (0.03, (0.075, 0.095), (32, 46)))
            dead = ci == 3
            X = (xx - 0.5) * W
            Y = (1 - yy) * L
            rach = np.array((0.55, 0.52, 0.3)) if not dead else np.array((0.42, 0.33, 0.2))
            on = (np.abs(X) < 0.022 * (1.25 - Y / L)) & (Y < L * 0.98)
            crgb[on] = rach * tone
            ca[on] = 1
            col0 = base if not dead else np.array((0.42, 0.31, 0.17))
            k = 0
            yv = 0.3
            while yv < L * 0.97:
                t = yv / L
                for sgn in (-1, 1):
                    if dead and r.random() < 0.3:
                        continue
                    a = math.radians(r.uniform(*lang) + 18 * t * (46 - lang[0]) / 14)          # swept toward the tip
                    ll = W * 0.5 * 1.08 * min(1.0, math.sin(math.pi * min(t * 1.25, 1.0)) ** 0.5 + 0.12) * (1 - 0.35 * t) * r.uniform(0.85, 1.05)
                    dx, dy = sgn * math.cos(a), math.sin(a)
                    px, py = X - sgn * 0.01, Y - yv
                    lu = (px * dx + py * dy) / ll
                    lw = (px * -dy + py * dx)
                    half = lhalf * np.sin(np.pi * np.clip(lu, 0, 1)) ** 0.55
                    inside = (lu > 0) & (lu < 1) & (np.abs(lw) < half)
                    c = col0 * r.uniform(1 - S["leaf_var"], 1 + S["leaf_var"]) * tone
                    shade = 0.85 + 0.2 * np.clip(1 - np.abs(lw) / np.maximum(half, 1e-3), 0, 1)
                    crgb[inside] = (c[None, None, :] * shade[..., None])[inside]
                    ca[inside] = 1
                yv += r.uniform(*lgap)
                k += 1
            y0, x0 = (ci // 2) * cell, (ci % 2) * cell
            y0 = big - y0 - cell
            rgb[y0:y0 + cell, x0:x0 + cell] = crgb
            alpha[y0:y0 + cell, x0:x0 + cell] = ca
            continue
        if shape == "lavender":
            # A few stems fanning up from the bottom middle: grey-green, narrow leaves low down,
            # a spike of purple florets on the top third of each.
            stem_c = np.array(S["leaf_under"]) * tone
            for si in range(r.randint(4, 6)):
                lean = r.uniform(-0.28, 0.28)
                top = r.uniform(0.72, 0.95)
                v = 1 - yy
                sx = 0.5 + lean * v + r.uniform(-0.04, 0.04)
                on = (np.abs(xx - sx) < 0.008 + 0.004 * (1 - v)) & (v < top)
                crgb[on] = stem_c * 0.85
                ca[on] = 1
                for li in range(9):                       # narrow leaves up the stem
                    lv = r.uniform(0.04, 0.55)
                    side = 1 if li % 2 else -1
                    ang = side * math.radians(r.uniform(20, 40))
                    L = r.uniform(0.12, 0.2)
                    dx, dy = math.sin(ang), -math.cos(ang)
                    px, py = xx - (0.5 + lean * lv), yy - (1 - lv)
                    lu = (px * dx + py * dy) / L
                    lw = (px * -dy + py * dx) / L
                    inside = (lu > 0) & (lu < 1) & (np.abs(lw) < 0.08 * np.sin(np.pi * np.clip(lu, 0, 1)))
                    crgb[inside] = stem_c
                    ca[inside] = 1
                n_fl = 11
                for fi in range(n_fl):                    # the spike: florets in whorls, smaller up
                    fv = top - 0.24 + 0.24 * fi / n_fl
                    for sgn in (-1, 1):
                        fx = 0.5 + lean * fv + sgn * r.uniform(0.008, 0.022) * (1.2 - 0.5 * fi / n_fl)
                        rad = 0.016 * (1.15 - 0.5 * fi / n_fl)
                        inside = ((xx - fx) / rad) ** 2 + ((yy - (1 - fv)) / (rad * 1.3)) ** 2 < 1
                        col = base * r.uniform(1 - S["leaf_var"], 1 + S["leaf_var"]) * tone * r.uniform(0.85, 1.1)
                        crgb[inside] = col
                        ca[inside] = 1
            y0, x0 = (ci // 2) * cell, (ci % 2) * cell
            y0 = big - y0 - cell
            rgb[y0:y0 + cell, x0:x0 + cell] = crgb
            alpha[y0:y0 + cell, x0:x0 + cell] = ca
            continue
        # Twig: from the bottom middle up, a gentle curve.
        bend = r.uniform(-0.12, 0.12)
        stem_x = lambda v: 0.5 + bend * (1 - v) ** 2 - bend
        v = 1 - yy
        twig_w = 0.012 * (1.2 - v)
        on_twig = (np.abs(xx - stem_x(v)) < twig_w) & (v < 0.88)
        crgb[on_twig] = np.array(S["bark_rgb"]) * 0.7
        ca[on_twig] = 1
        nleaves = {"oak": 8, "oval": 9, "heart": 7, "birch": 11, "lance": 16, "spray": 22, "needle": 44}[shape]
        size = {"oak": 0.36, "oval": 0.34, "heart": 0.4, "birch": 0.26, "lance": 0.36, "spray": 0.3, "needle": 0.2}[shape]
        order = list(range(nleaves))
        for li in order:
            tv = 0.08 + 0.8 * li / nleaves
            side = 1 if li % 2 else -1
            ang = side * math.radians(r.uniform(35, 70)) * (1 - 0.6 * tv)
            if li == nleaves - 1:
                ang = 0.0
                tv = 0.85
            sx, sy = stem_x(tv), 1 - tv
            L = size * r.uniform(0.8, 1.1) * (1 - 0.35 * tv)
            dx, dy = math.sin(ang), -math.cos(ang)       # leaf axis in image coords (up = -y)
            px, py = xx - sx, yy - sy
            lu = (px * dx + py * dy) / L
            lw = (px * -dy + py * dx) / L
            inside, half = leaf_mask(lu, lw, shape)
            inside &= (lu > 0) & (lu < 1)
            col = base * r.uniform(1 - S["leaf_var"], 1 + S["leaf_var"]) * tone
            # Lighter on one side of the midrib, a darker midrib and edge, the underside tone on
            # the olive's curled-up half.
            side_light = np.where(lw > 0, 1.08, 0.92)
            edge = np.clip(1 - np.abs(lw) / np.maximum(half, 1e-3), 0, 1)
            shade = side_light * (0.82 + 0.18 * edge ** 0.5) * (1 - 0.25 * np.exp(-(lw / 0.02) ** 2))
            leafc = col[None, None, :] * shade[..., None]
            if "leaf_under" in S:
                leafc = np.where((lw < 0)[..., None], under[None, None, :] * tone * shade[..., None], leafc)
            crgb[inside] = leafc[inside]
            ca[inside] = 1
        y0, x0 = (ci // 2) * cell, (ci % 2) * cell
        # Cell rows: v 0 at the bottom of the image in glTF/Blender UVs; row 0 (cells 0,1) is
        # the bottom half.
        y0 = big - y0 - cell
        rgb[y0:y0 + cell, x0:x0 + cell] = crgb
        alpha[y0:y0 + cell, x0:x0 + cell] = ca
    rgb = rgb.reshape(R, SS, R, SS, 3).mean((1, 3))
    alpha = alpha.reshape(R, SS, R, SS).mean((1, 3))
    # Transparent texels take the leaf color (no dark fringe when filtered).
    mean = (rgb * alpha[..., None]).sum((0, 1)) / max(alpha.sum(), 1)
    rgb = np.where(alpha[..., None] > 0.01, rgb / np.maximum(alpha[..., None], 1e-3), mean)
    return np.clip(rgb, 0, 1), alpha


# --- the finer textures (the grassland's trees: "fine" in SPECIES) ------------------------------
def rock_noise(n, fy, fx, power, seed):
    """Tileable noise n x n of features about 1/fy, 1/fx of the picture in size (y, x)."""
    g = np.random.default_rng(seed)
    k = np.sqrt((np.fft.fftfreq(n)[:, None] * n / fy) ** 2 + (np.fft.fftfreq(n)[None, :] * n / fx) ** 2)
    spec = np.fft.fft2(g.normal(size=(n, n))) / (1 + k ** 2) ** (power / 2)
    spec[0, 0] = 0
    r = np.real(np.fft.ifft2(spec))
    return r / (r.std() + 1e-9)


def plates(n, ny, nx, warp_y, warp_x, seed):
    """Bark plates: tileable cells, ny x nx of them; returns the way to the nearest crack
    (0 in it, ~1 in a plate's middle) and a random value per plate."""
    g = np.random.default_rng(seed)
    jy, jx, val = g.uniform(0.1, 0.9, (ny, nx)), g.uniform(0.15, 0.85, (ny, nx)), g.uniform(0, 1, (ny, nx))
    y = np.arange(n)[:, None] / n * ny + warp_y
    x = np.arange(n)[None, :] / n * nx + warp_x
    iy, ix = np.floor(y).astype(int), np.floor(x).astype(int)
    d1 = np.full((n, n), 9.0)
    d2 = np.full((n, n), 9.0)
    who = np.zeros((n, n))
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cy, cx = (iy + oy) % ny, (ix + ox) % nx
            # (rows shifted by half a plate, so cracks don't line up all the way)
            d = np.hypot(iy + oy + jy[cy, cx] - y, ix + ox + jx[cy, cx] - x)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d))
            who = np.where(near, val[cy, cx], who)
            d1 = np.where(near, d, d1)
    return np.clip((d2 - d1) * 1.6, 0, 1), who


def fine_bark():
    """1024 x 1024 bark: rgb its colour, alpha its height (shaders/bark makes the relief of it)."""
    n = 1024
    c = np.array(S["bark_rgb"])
    grain = rock_noise(n, 160, 160, 2.0, 11)
    soft = rock_noise(n, 5, 5, 3.0, 12)
    if S["bark"] == "smooth":          # beech: grey skin, faint wrinkles round it, lichen
        wrinkle = rock_noise(n, 70, 14, 2.6, 13)
        height = 0.6 + 0.07 * wrinkle + 0.03 * grain + 0.05 * soft
        shade = 1 + 0.07 * soft + 0.035 * wrinkle + 0.05 * grain
        img = c * shade[..., None]
        blot = rock_noise(n, 9, 9, 2.6, 14) + 0.5 * rock_noise(n, 60, 60, 2.0, 15)
        pale = np.clip((blot - 1.0) * 2.5, 0, 1)[..., None]
        img = img * (1 - 0.45 * pale) + np.array([0.66, 0.68, 0.6]) * 0.45 * pale
        moss = np.clip((-blot - 1.5) * 0.9, 0, 1)[..., None]
        img = img * (1 - 0.4 * moss) + np.array([0.33, 0.37, 0.24]) * 0.4 * moss
    elif S["bark"] == "birch":         # white paper, dark dashes across it, rough black scars
        band = rock_noise(n, 40, 2.5, 2.4, 13)
        img = c * (1 + 0.035 * band + 0.03 * soft + 0.02 * grain)[..., None]
        blush = np.clip(rock_noise(n, 14, 4, 2.6, 16) - 0.6, 0, 1)[..., None]
        img = img * (1 - 0.35 * blush) + np.array([0.80, 0.68, 0.55]) * 0.35 * blush
        dark = np.zeros((n, n))
        g = np.random.default_rng(17)
        yy, xx = np.mgrid[0:n, 0:n] / n
        for i in range(150):           # lenticels: thin, up to a fifth of the way round
            cy, cx, w, h = g.uniform(0, 1), g.uniform(0, 1), g.uniform(0.012, 0.075) * g.uniform(0.6, 1), g.uniform(0.0013, 0.0034)
            dy = (yy - cy + 0.5) % 1 - 0.5
            dx = (xx - cx + 0.5) % 1 - 0.5
            dark = np.maximum(dark, np.clip(1.6 - 1.6 * ((dx / w) ** 2 + (dy / h) ** 2), 0, 0.85))
        rough = rock_noise(n, 45, 45, 2.0, 18)
        for i in range(7):             # scars where boughs were: lens shapes, cracked
            cy, cx, w, h = (i + g.uniform(0.2, 0.8)) / 7, g.uniform(0, 1), g.uniform(0.05, 0.11), g.uniform(0.018, 0.045)
            dy = (yy - cy + 0.5) % 1 - 0.5
            dx = (xx - cx + 0.5) % 1 - 0.5
            dark = np.maximum(dark, np.clip((1 - np.abs(dx / w) - (dy / h) ** 2 + 0.28 * rough) * 3, 0, 1))
        img = img * (1 - dark[..., None]) + np.array([0.10, 0.09, 0.085]) * (1 + 0.25 * rough[..., None]) * dark[..., None]
        height = 0.7 + 0.03 * band - 0.35 * dark + 0.08 * dark * rough + 0.015 * grain
    else:                              # linden, oak: ridges with deep cracks between them
        ny, nx = S.get("plates", (5, 13))
        wy, wx = rock_noise(n, 6, 6, 3.0, 13), rock_noise(n, 9, 5, 3.0, 14)
        fine = rock_noise(n, 60, 60, 2.2, 16)
        d, who = plates(n, ny, nx, 0.10 * wy, 0.20 * wx + 0.035 * fine, 15)
        d2, _ = plates(n, ny * 5, nx * 2, 0.12 * wy, 0.40 * wx + 0.09 * fine, 19)    # (each ridge split again, shallower)
        ridge = np.clip(d * 2.0, 0, 1) ** 0.7
        split = np.clip(d2 * 3.0, 0, 1) ** 0.7
        streak = rock_noise(n, 12, 130, 2.0, 17)
        height = np.clip(0.12 + 0.62 * ridge * (0.72 + 0.28 * split) + 0.12 * who * ridge + 0.035 * streak + 0.03 * fine, 0, 1)
        shade = (0.42 + 0.66 * ridge) * (0.84 + 0.16 * split) * (0.9 + 0.2 * who) * (1 + 0.05 * streak + 0.05 * grain + 0.04 * soft)
        img = c * 1.12 * shade[..., None]
        grey = np.clip(rock_noise(n, 8, 8, 2.8, 18) * 0.5, 0, 0.6)[..., None] * ridge[..., None]
        img = img * (1 - 0.5 * grey) + np.array([0.46, 0.47, 0.42]) * 0.5 * grey
        moss = np.clip(rock_noise(n, 5, 6, 2.8, 21) - 1.0, 0, 0.8)[..., None]
        img = img * (1 - 0.25 * moss) + np.array([0.22, 0.29, 0.11]) * (0.6 + 0.5 * ridge[..., None]) * 0.25 * moss
    return np.clip(img, 0, 1), np.clip(height, 0.02, 1)


def fine_leaf(u, w, shape):
    """Half the width of a leaf at u (0 its foot .. 1 its tip), in lengths."""
    u = np.clip(u, 0, 1)
    if shape == "oval":            # beech, bush
        return 0.31 * np.sin(np.pi * u ** 0.9) ** 0.8 * (1 - 0.15 * u)
    if shape == "heart":           # linden
        return 0.47 * np.clip(1 - u, 0, 1) ** 0.62 * np.clip(u / 0.2, 0, 1) ** 0.45 * (1 + 0.03 * np.sin(u * 70))
    if shape == "birch":           # a toothed triangle
        return 0.44 * np.clip(1 - u, 0, 1) ** 0.85 * np.clip(u / 0.24, 0, 1) ** 0.6 * (1 + 0.09 * np.sin(u * 62))
    return 0.31 * np.sin(np.pi * u ** 1.15) ** 0.6 * (0.74 + 0.26 * np.cos((u - 0.12) * 2 * np.pi * 4.2))     # oak: lobes


def fine_atlas():
    """Four sprays (2 x 2) on 2048 x 2048: a twig from the bottom middle of each cell with side
    twigs, small leaves along them (`leaf_m` m long on a card of `card` m). Each leaf has its own
    turn to the light, a midrib, side veins, and shades what lies under it. Cells 2, 3 darker."""
    R, SS = 2048, 2
    big = R * SS
    cell = big // 2
    rgb = np.zeros((big, big, 3), np.float32)
    alpha = np.zeros((big, big), np.float32)
    base = np.array(S["leaf_rgb"])
    shape = S["leaf"]
    size = S["leaf_m"] / S["card"]
    for ci in range(4):
        r = random.Random(SEED * 10 + ci)
        tone = (1.08, 1.0, 0.86, 0.74)[ci]
        crgb = np.zeros((cell, cell, 3), np.float32)
        ca = np.zeros((cell, cell), np.float32)

        def box(x0, x1, y0, y1):
            i0, i1 = max(0, int(x0 * cell)), min(cell, int(x1 * cell) + 2)
            j0, j1 = max(0, int(y0 * cell)), min(cell, int(y1 * cell) + 2)
            yy, xx = np.mgrid[j0:j1, i0:i1] / cell
            return slice(j0, j1), slice(i0, i1), yy, xx

        def stem(p0, p1, w0, w1):
            m = 0.012
            sy, sx, yy, xx = box(min(p0[0], p1[0]) - m, max(p0[0], p1[0]) + m, min(p0[1], p1[1]) - m, max(p0[1], p1[1]) + m)
            dx, dy = p1[0] - p0[0], p1[1] - p0[1]
            t = np.clip(((xx - p0[0]) * dx + (yy - p0[1]) * dy) / (dx * dx + dy * dy), 0, 1)
            on = np.hypot(xx - p0[0] - t * dx, yy - p0[1] - t * dy) < (w0 + (w1 - w0) * t)
            crgb[sy, sx][on] = np.array(S.get("twig_rgb", (0.27, 0.2, 0.13))) * tone
            ca[sy, sx][on] = 1

        def leaf(p, ang, L, lit):
            dx, dy = math.sin(ang), -math.cos(ang)
            tip = (p[0] + dx * L, p[1] + dy * L)
            if not (0.02 < tip[0] < 0.98 and 0.02 < tip[1] < 0.985):
                return
            m = L * 0.62
            sy, sx, yy, xx = box(min(p[0], tip[0]) - m, max(p[0], tip[0]) + m, min(p[1], tip[1]) - m, max(p[1], tip[1]) + m)
            px, py = xx - p[0], yy - p[1]
            # A short stalk, a tip bent to one side, seen a little from the side (narrower).
            bend, narrow = r.uniform(-0.18, 0.18), r.uniform(0.72, 1.0)
            u = ((px * dx + py * dy) / L - 0.1) / 0.9
            w = (px * -dy + py * dx) / L / narrow - bend * u * u
            half = fine_leaf(u, w, shape)
            inside = (u > 0) & (u < 1) & (np.abs(w) < half)
            inside |= (u > -0.12) & (u <= 0.02) & (np.abs(w) < 0.022)
            # Its shadow on the leaves under it.
            sh = np.roll(np.roll(inside, int(L * cell * 0.10), 0), int(L * cell * 0.05), 1)
            crgb[sy, sx][sh] *= 0.72
            hue = r.uniform(-1, 1) * S["leaf_var"]
            col = base * tone * lit * np.array([1 + 1.1 * hue, 1 + 0.35 * hue, 1 - 0.3 * hue])
            veins = 0.5 + 0.5 * np.cos((u - np.abs(w) * 0.75) * 2 * np.pi * 7)
            shade = np.where(w > 0, 1.09, 0.91) * (0.92 + 0.13 * veins) * (0.9 + 0.16 * np.clip(u, 0, 1))
            shade = shade * (1 - 0.18 * np.clip(np.abs(w) / np.maximum(half, 1e-3) - 0.8, 0, 0.2) * 5)
            c = col[None, None, :] * shade[..., None]
            rib = np.exp(-(w / 0.014) ** 2)[..., None] * 0.55
            c = c * (1 - rib) + col * np.array([1.5, 1.35, 1.35]) * rib
            crgb[sy, sx][inside] = c[inside]
            ca[sy, sx][inside] = 1

        bend = r.uniform(-0.05, 0.05)
        at = lambda t: (0.5 + bend * math.sin(t * 3.0), 1 - 0.86 * t)
        for i in range(12):
            stem(at(i / 12), at((i + 1) / 12), 0.0065 * (1.1 - i / 12), 0.0065 * (1.1 - (i + 1) / 12))
        leaves = []
        n = S.get("side_twigs", 9)
        for k in range(n):
            t = 0.1 + 0.8 * (k + r.uniform(0.2, 0.8)) / n
            sgn = 1 if k % 2 else -1
            ang = sgn * math.radians(r.uniform(42, 62) * (1 - 0.35 * t))
            L = 0.5 * math.sin(math.pi * (0.2 + 0.68 * t)) ** 0.8 * r.uniform(0.85, 1.1)
            p = at(t)
            L = min(L, (p[1] - 0.05) / max(math.cos(ang), 0.2))      # (not out of the card's top)
            turn = -sgn * r.uniform(0.0, 0.35)          # (curving up toward the light)
            q = p
            steps = max(2, int(L / (size * 0.42)))
            for i in range(steps):
                a1 = ang + turn * i / steps
                q2 = (q[0] + math.sin(a1) * L / steps, q[1] - math.cos(a1) * L / steps)
                stem(q, q2, 0.0035, 0.0025)
                s2 = 1 if i % 2 else -1
                leaves.append((q2, a1 + s2 * math.radians(r.uniform(30, 68))))
                if r.random() < 0.45:
                    leaves.append((q2, a1 - s2 * math.radians(r.uniform(35, 75))))
                q = q2
            leaves.append((q, ang + turn))
        for i in range(8):                               # leaves on the twig itself
            t = 0.2 + 0.78 * i / 8
            leaves.append((at(t), (1 if i % 2 else -1) * math.radians(r.uniform(25, 60))))
        leaves.append((at(0.98), bend))
        r.shuffle(leaves)
        for i, (p, ang) in enumerate(leaves):
            lit = r.uniform(0.74, 1.0) + 0.24 * i / len(leaves)      # (those on top catch more light)
            leaf(p, ang, size * r.uniform(0.75, 1.15), lit)
        print(f"  spray {ci}: {len(leaves)} leaves, {ca.mean() * 100:.0f}% of the card")
        y0, x0 = big - (ci // 2) * cell - cell, (ci % 2) * cell
        rgb[y0:y0 + cell, x0:x0 + cell] = crgb
        alpha[y0:y0 + cell, x0:x0 + cell] = ca
    rgb = (rgb * alpha[..., None]).reshape(R, SS, R, SS, 3).mean((1, 3))
    alpha = alpha.reshape(R, SS, R, SS).mean((1, 3))
    mean = rgb.sum((0, 1)) / max(alpha.sum(), 1)
    rgb = np.where(alpha[..., None] > 0.01, rgb / np.maximum(alpha[..., None], 1e-3), mean)
    return np.clip(rgb, 0, 1), alpha


def to_image(name, rgb, alpha=None):
    h, w = rgb.shape[:2]
    img = bpy.data.images.new(name, w, h, alpha=alpha is not None)
    px = np.ones((h, w, 4))
    px[..., :3] = rgb
    if alpha is not None:
        px[..., 3] = alpha
    # Blender images are bottom row first; the arrays here are top row first.
    img.pixels.foreach_set(px[::-1].ravel().astype(np.float32))
    img.file_format = "PNG"
    img.pack()
    return img


common.reset()
bark_img = to_image(f"{SPECIES_NAME}_bark", *(fine_bark() if S.get("fine") else (bark_image(),)))
lrgb, la = fine_atlas() if S.get("fine") else leaf_atlas()
leaf_img = to_image(f"{SPECIES_NAME}_leaves", lrgb, la)


def material(name, img, clip):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85 if clip else 0.95
    bsdf.inputs["Metallic"].default_value = 0.0
    if clip:
        rnd_ = nt.nodes.new("ShaderNodeMath")
        rnd_.operation = "ROUND"
        nt.links.new(tex.outputs["Alpha"], rnd_.inputs[0])
        nt.links.new(rnd_.outputs[0], bsdf.inputs["Alpha"])
    m.use_backface_culling = not clip         # leaves: double-sided cards
    return m


# --- the mesh ---------------------------------------------------------------------------------
me = bpy.data.meshes.new(SPECIES_NAME)
me.from_pydata([tuple(v) for v in V], [], F)
uv = me.uv_layers.new(name="UVMap")
loop_uv = []
loop_n = []
for poly in me.polygons:
    for li in poly.loop_indices:
        vi = me.loops[li].vertex_index
        loop_uv.extend(UV[vi])
        loop_n.append(tuple(N[vi]))
uv.data.foreach_set("uv", loop_uv)
for poly, m in zip(me.polygons, MAT):
    poly.material_index = m
    poly.use_smooth = True
me.materials.append(material(f"{SPECIES_NAME}_bark", bark_img, False))
me.materials.append(material(f"{SPECIES_NAME}_leaves", leaf_img, True))
me.normals_split_custom_set(loop_n)
me.update()
obj = bpy.data.objects.new(SPECIES_NAME, me)
bpy.context.scene.collection.objects.link(obj)
OUT.parent.mkdir(parents=True, exist_ok=True)
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", use_selection=True,
                          export_normals=True, export_materials="EXPORT")
print("wrote", OUT)
