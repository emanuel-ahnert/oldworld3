"""Find where the grass shows inside a house model, and fit a plank panel behind each opening.

The generated house meshes have no floor and their faces are one-sided: through a doorway left
open, a missing window or a torn piece of wall the eye goes into the empty house and sees the
grass it stands on. This looks at each house as the game's camera does (orthographic rays from
VIEWS sides, PITCH from above, back faces passed through as the game culls them) and marks
the rays that reach the ground at a spot walled in on most sides (inside the house, not under
the eaves). Per view those rays, joined where they touch, are the openings; the wall round one
(the hits of the rays at its rim) gives its plane; the opening grows by the rays that go in
behind that plane (the upper part of a doorway, where the eye meets the far wall's inside); its
panel stands INSET behind the plane, as wide and high as the opening plus a margin, and is kept
only where the wall round the opening hides its edges. The same opening seen from several sides
is one panel.

    blender -b -P tools/pipeline/house_holes.py -- OUT.json MODEL.glb [MODEL.glb ...]

OUT.json: {"name.glb": {"panels": [{"c": [x, y, z], "n": [x, y, z], "w": w, "h": h}, ...],
"floor": {"y": y, "xz": [[x, z], ...]}, "size": s}} in the model's own frame (glTF: y up): a panel's middle,
outward normal (level) and size; the floor's height and outline (floor() below; none for houses
not walled in); size: the model's breadth (the planks' scale).
Used by world/placement.gd (add_planks) for the houses' planks.
"""
import bpy, bmesh, sys, json, math, os
from mathutils import Vector
from mathutils.bvhtree import BVHTree

VIEWS = 8
PITCH = 0.5         # the view's rise (tan): about 27 degrees from above, the game's camera
RES = 180           # rays across a view
ENCLOSED = 6        # of 8 level directions from a ground spot hitting the house: inside it
MIN_PX = 14         # smaller openings (cracks) are left
BEHIND = 0.035      # of the model's size: a hit this far behind the opening's plane went in
INSET = 0.02        # of the model's size: the panel this far behind the wall's plane
MARGIN = 0.02       # of the model's size: the panel this much bigger than the opening all round
MAX_W = 0.45        # of the model's size: wider is no opening but the open side of a shelter
MAX_H = 0.6         # of its height
BASE = 0.08        # of its height: an opening's foot (its width taken from above it)
SUNK = 0.025       # of its height: the ground this far up the model (Placement sinks it, adds a footing)
FLOOR_RAYS = 64
FLOOR_UPS = (0.005, 0.02, 0.05, 0.09)   # of its height: the floor's outline found at these heights over the ground
FLOOR_IN = 0.025    # of its size: the floor this far in from the walls
SAME = 0.06         # of the model's size: panels this close (and facing alike) are one


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    bm = bmesh.new()
    dg = bpy.context.evaluated_depsgraph_get()
    for o in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
        e = o.evaluated_get(dg)
        m = e.to_mesh()
        m.transform(o.matrix_world)
        bm.from_mesh(m)
        e.to_mesh_clear()
    bm.normal_update()
    return bm


class House:
    def __init__(self, bm):
        self.tree = BVHTree.FromBMesh(bm)
        xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
        self.lo = Vector((min(xs), min(ys), min(zs))); self.hi = Vector((max(xs), max(ys), max(zs)))
        self.mid = (self.lo + self.hi) / 2
        self.size = max(self.hi.x - self.lo.x, self.hi.y - self.lo.y)
        self.ext = max(self.hi - self.lo)
        # (the game sinks a house a little into the land and gives it a footing: Placement)
        self.ground = self.lo.z + SUNK * (self.hi.z - self.lo.z)
        self._enc = {}

    def front(self, o, d, far):
        """The first face the eye sees along the ray (faces met from behind are passed)."""
        p = o
        left = far
        while left > 0:
            loc, nrm, i, dist = self.tree.ray_cast(p, d, left)
            if loc is None:
                return None
            if nrm.dot(d) < 0:
                return loc
            p = loc + d * 1e-4 * self.ext
            left -= dist + 1e-4 * self.ext
        return None

    def enclosed(self, g):
        key = (round(g.x / self.ext * 60), round(g.y / self.ext * 60))
        if key not in self._enc:
            p = Vector((g.x, g.y, self.ground + 0.05 * (self.hi.z - self.lo.z)))
            n = 0
            for k in range(8):
                t = k * math.tau / 8
                loc, nrm, i, dist = self.tree.ray_cast(p, Vector((math.cos(t), math.sin(t), 0)), self.size)
                n += loc is not None
            self._enc[key] = n >= ENCLOSED
        return self._enc[key]

    def view(self, k):
        t = k * math.tau / VIEWS
        d = -Vector((math.cos(t), math.sin(t), PITCH)).normalized()
        right = d.cross(Vector((0, 0, 1))).normalized()
        up = right.cross(d)
        span = self.ext * 1.2
        far = self.ext * 6
        o0 = self.mid - d * self.ext * 3
        rays = {}
        for j in range(RES):
            for i in range(RES):
                o = o0 + right * ((i + 0.5) / RES - 0.5) * span + up * ((j + 0.5) / RES - 0.5) * span
                loc = self.front(o, d, far)
                tg = (self.ground - o.z) / d.z          # (where it meets the ground plane: the grass)
                grass = False
                if loc is None or (loc - o).length >= tg:
                    grass = self.enclosed(o + d * tg)
                    loc = None
                rays[(i, j)] = (o, loc, grass)
        return d, rays


def openings(h, d, rays):
    """The view's openings: the grass rays joined, their rim's wall, grown by the rays behind it."""
    out = []
    seen = set()
    for key, r in rays.items():
        if not r[2] or key in seen:
            continue
        todo = [key]; seen.add(key); px = []
        while todo:
            c = todo.pop(); px.append(c)
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                n = (c[0] + di, c[1] + dj)
                if n in rays and n not in seen and rays[n][2]:
                    seen.add(n); todo.append(n)
        if len(px) < MIN_PX:
            continue
        region = set(px)
        plane = rim_plane(d, rays, region)
        if plane is None:
            continue
        p0, n = plane
        # Grow by the rays (next to it) that hit behind the plane: into the house. Up the
        # opening's own columns only, to twice its height (a doorway's upper part, not the house).
        i0 = min(c[0] for c in px) - 2; i1 = max(c[0] for c in px) + 2
        j0 = min(c[1] for c in px) - 2; j1 = max(c[1] for c in px) + 2 + (max(c[1] for c in px) - min(c[1] for c in px) + 1) * 2
        todo = list(region)
        while todo:
            c = todo.pop()
            for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nb = (c[0] + di, c[1] + dj)
                if nb in region or nb not in rays or not (i0 <= nb[0] <= i1 and j0 <= nb[1] <= j1):
                    continue
                loc = rays[nb][1]
                if loc is not None and (loc - p0).dot(n) < -BEHIND * h.size:
                    region.add(nb); todo.append(nb)
        out.append((region, p0, n))
    return out


def rim_plane(d, rays, region):
    pts = []
    for c in region:
        for di in range(-2, 3):
            for dj in range(-2, 3):
                nb = (c[0] + di, c[1] + dj)
                if nb in rays and nb not in region and rays[nb][1] is not None:
                    pts.append(rays[nb][1])
    if len(pts) < 6:
        return None
    p0 = sum(pts, Vector()) / len(pts)
    # The wall's level line through the rim (the main way of its points seen from above).
    sxx = sum((p.x - p0.x) ** 2 for p in pts); syy = sum((p.y - p0.y) ** 2 for p in pts)
    sxy = sum((p.x - p0.x) * (p.y - p0.y) for p in pts)
    ang = 0.5 * math.atan2(2 * sxy, sxx - syy)
    n = Vector((math.sin(ang), -math.cos(ang), 0))
    toward = Vector((-d.x, -d.y, 0)).normalized()
    if n.dot(toward) < 0:
        n = -n
    if n.dot(toward) < 0.45:
        return None          # (a wall seen nearly edge-on: another view has it better)
    # The plane at the rim's outer face (most of its points behind it: a buttress or an eave
    # beside the opening not counted).
    ds = sorted((p - p0).dot(n) for p in pts)
    p0 = p0 + n * ds[int(len(ds) * 0.75)]
    return p0, n


def panel(h, d, region, p0, n, rays):
    side = Vector((-n.y, n.x, 0))
    us = []; zs = []
    den = d.dot(n)
    for c in region:
        o = rays[c][0]
        p = o + d * ((p0 - o).dot(n) / den)
        us.append((p - p0).dot(side)); zs.append(p.z)
    m = MARGIN * h.size
    # The width from the opening above its foot (the grass seen in a low gap under a wall's
    # wavy lower edge, joined to a doorway, would stretch the panel along the ground).
    base = h.lo.z + BASE * (h.hi.z - h.lo.z)
    tall = [u for u, z in zip(us, zs) if z > base]
    if len(tall) >= MIN_PX // 2:
        us = tall
    u0, u1 = min(us) - m, max(us) + m
    z0, z1 = max(min(zs), h.lo.z) - m, max(zs) + m
    w, hh = u1 - u0, z1 - z0
    if w > MAX_W * h.size or hh > MAX_H * (h.hi.z - h.lo.z):
        return None, "too big %.2f x %.2f" % (w / h.size, hh / (h.hi.z - h.lo.z))
    c = p0 + side * (u0 + u1) / 2 - n * INSET * h.size
    c.z = (z0 + z1) / 2
    door = min(zs) <= h.lo.z + 0.04 * (h.hi.z - h.lo.z)
    if not fits(h, c, n, side, w, hh, door):
        return None, "edges show"
    return {"c": c, "n": n, "w": w, "h": hh}, ""


def fits(h, c, n, side, w, hh, door):
    """Its edges hidden behind the wall round the opening (a doorway's bottom edge on the ground)."""
    reach = 0.2 * h.size
    def wall(p):
        loc, nrm, i, dist = h.tree.ray_cast(p, n, reach)
        return loc is not None       # (met from behind: the edge is in the wall's thickness, hidden too)
    edge = [(-1, 1), (1, 1), (-1, 0), (1, 0), (0, 1), (-1, -1), (1, -1), (0, -1)]
    if door:
        edge = edge[:5]
    hidden = sum(wall(c + side * u * w / 2 * 0.92 + Vector((0, 0, v * hh / 2 * 0.92))) for u, v in edge)
    return hidden >= len(edge) - 1


def merge(h, ps):
    out = []
    for p in sorted(ps, key=lambda q: -q["w"] * q["h"]):
        for q in out:
            if (p["c"] - q["c"]).length < SAME * h.size + max(q["w"], q["h"]) / 2 and p["n"].dot(q["n"]) > 0.8:
                # One opening: the bigger panel, grown to hold both.
                side = Vector((-q["n"].y, q["n"].x, 0))
                bu = (p["c"] - q["c"]).dot(side)
                lo_u = min(-q["w"] / 2, bu - p["w"] / 2); hi_u = max(q["w"] / 2, bu + p["w"] / 2)
                lo_z = min(q["c"].z - q["h"] / 2, p["c"].z - p["h"] / 2)
                hi_z = max(q["c"].z + q["h"] / 2, p["c"].z + p["h"] / 2)
                if hi_u - lo_u <= MAX_W * h.size:
                    q["c"] = q["c"] + side * (lo_u + hi_u) / 2
                    q["c"].z = (lo_z + hi_z) / 2
                    q["w"], q["h"] = hi_u - lo_u, hi_z - lo_z
                break
        else:
            out.append(dict(p))
    return out


def floor(h):
    """A plank floor inside the walls (so what shows through an opening, or down through an open
    roof, is a wooden floor, not the grass): from the house's middle, rays all round to the
    walls at a few heights near the ground; the nearest wall each way, pulled a little in, is
    its outline (so it never reaches out under a wall leaning in at its foot). None when the
    middle is not walled in (an open shelter, a temple's columns) or not inside at all."""
    hh = h.hi.z - h.lo.z
    best = [None] * FLOOR_RAYS
    for up in FLOOR_UPS:
        c = Vector((h.mid.x, h.mid.y, h.ground + up * hh))
        miss = 0
        for k in range(FLOOR_RAYS):
            t = k * math.tau / FLOOR_RAYS
            d = Vector((math.cos(t), math.sin(t), 0))
            loc, nrm, i, dist = h.tree.ray_cast(c, d, h.size)
            if loc is None or nrm.dot(d) > 0:      # (out into the open, or the inside of no wall)
                miss += 1
                continue
            if best[k] is None or dist < best[k]:
                best[k] = dist
        if miss > FLOOR_RAYS // 10:
            return None
    if sum(b is None for b in best) > FLOOR_RAYS // 10:
        return None
    pts = []
    for k, b in enumerate(best):
        if b is None:
            continue
        t = k * math.tau / FLOOR_RAYS
        r = max(b - FLOOR_IN * h.size, 0.0)
        pts.append((h.mid.x + math.cos(t) * r, h.mid.y + math.sin(t) * r))
    return [[round(x, 4), round(-y, 4)] for x, y in pts], round(h.ground + 0.002 * h.ext, 4)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out, models = argv[0], argv[1:]
    data = json.load(open(out)) if os.path.exists(out) else {}
    for m in models:
        h = House(load(m))
        found = []; notes = []
        for k in range(VIEWS):
            d, rays = h.view(k)
            for region, p0, n in openings(h, d, rays):
                p, why = panel(h, d, region, p0, n, rays)
                if p:
                    found.append(p)
                else:
                    notes.append("v%d %dpx %s" % (k, len(region), why))
        ps = merge(h, found)
        name = os.path.basename(m)
        # glTF frame: (x, z, -y)
        fl = floor(h)
        data[name] = {"size": round(h.size, 4), "panels": [{"c": [round(p["c"].x, 4), round(p["c"].z, 4), round(-p["c"].y, 4)],
                                  "n": [round(p["n"].x, 4), 0.0, round(-p["n"].y, 4)],
                                  "w": round(p["w"], 4), "h": round(p["h"], 4)} for p in ps]}
        if fl:
            data[name]["floor"] = {"y": fl[1], "xz": fl[0]}
        print("HOLES %-20s panels %d (of %d) floor %s  %s" % (name, len(ps), len(found), "yes" if fl else "no", "; ".join(notes[:4])))
        sys.stdout.flush()
    json.dump(data, open(out, "w"), indent=1)


main()
