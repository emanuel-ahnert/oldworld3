"""The kit the towns' houses are modelled with (med_houses.py and the others: a house is a function
that fills a Kit): walls with openings, roofs of tiles, shingles, thatch, turf or snow, timber frames,
logs, boards, domes, columns, small things. See med_houses.py for the conventions."""
import bpy, bmesh, sys, math, random
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import tessellate_polygon

ARGS = sys.argv[sys.argv.index("--") + 1:]
DEEP = 1.7
TILE = {"wall": 2.8, "white": 2.8, "dome": 2.8, "stone": 2.8, "rubble": 2.3, "tile": 1.3, "timber": 1.1, "paint": 1.1, "clay": 0.7,
        "field": 3.0, "ashlar": 2.9, "mud": 3.4, "thatch": 2.4, "shingle": 1.1, "slate": 0.9, "board": 1.3, "log": 1.2, "weave": 1.3, "turf": 1.6, "snow": 3.0, "dark": 1.0}
CARDS = {"leaf", "flower", "grass"}                                    # (no shadow of theirs baked, seen from both sides)
R = random.uniform
V = Vector


def rgb(*c):
    """A colour as one sees it (sRGB) -> the vertex colours' linear one."""
    return tuple(round(x ** 2.2, 4) for x in c)


class Kit:
    def __init__(self):
        self.vs, self.fs = [], []          # faces: (indices, material, colour, uvs or None, smooth, normal or None)
        self.solids = []
        self.ground = -0.35                # (the ground's height, for the baked shadow)

    def poly(self, verts, faces, key, col=(1, 1, 1), uvs=None, smooth=False, normal=None):
        o = len(self.vs)
        self.vs += [V(v) for v in verts]
        for i, f in enumerate(faces):
            self.fs.append((tuple(o + j for j in f), key, col, uvs[i] if uvs else None, smooth, normal))

    def box(self, lo, hi, key, col=(1, 1, 1)):
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        self.poly([(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)],
                  [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], key, col)

    def solid(self, lo, hi):
        (x0, y0, z0), (x1, y1, z1) = lo, hi
        self.solids.append([(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)])

    def block(self, lo, hi, key, col=(1, 1, 1), solid=True):
        self.box(lo, hi, key, col)
        if solid:
            self.solid(lo, hi)

    def beam(self, a, b, w, h, key="timber", n=0, col=(1, 1, 1), w2=None):
        """A bar a..b, w wide (level) and h high, its edges knocked off, the grain along it;
        n: a round one of n sides; w2: the width at b (tapered)."""
        a, b = V(a), V(b)
        ax = (b - a).normalized()
        side = V((0, 0, 1)).cross(ax)
        side = side.normalized() if side.length > 0.01 else V((1, 0, 0))
        up = ax.cross(side)
        if n:
            p = [(math.cos(math.tau * (i + 0.5) / n) * w / 2, math.sin(math.tau * (i + 0.5) / n) * h / 2) for i in range(n)]
        elif min(w, h) < 0.045:
            p = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
        else:
            e = min(w, h) * 0.14
            p = [(-w / 2 + e, -h / 2), (w / 2 - e, -h / 2), (w / 2, -h / 2 + e), (w / 2, h / 2 - e), (w / 2 - e, h / 2), (-w / 2 + e, h / 2), (-w / 2, h / 2 - e), (-w / 2, -h / 2 + e)]
        c, k = len(p), (w2 / w if w2 else 1.0)
        run = [0.0]
        for i in range(c):
            run.append(run[-1] + math.dist(p[i], p[(i + 1) % c]))
        t, ln, ou, ov = TILE.get(key, 1.0), (b - a).length, random.random(), random.random()
        vs = [a + side * x + up * y for x, y in p] + [b + side * x * k + up * y * k for x, y in p]
        fs = [(i, (i + 1) % c, c + (i + 1) % c, c + i) for i in range(c)]
        us = [[(ou + run[i] / t, ov), (ou + run[i + 1] / t, ov), (ou + run[i + 1] / t, ov + ln / t), (ou + run[i] / t, ov + ln / t)] for i in range(c)]
        self.poly(vs, fs, key, col, us, smooth=n > 6)
        ends = [tuple(range(c))[::-1], tuple(range(c, 2 * c))]
        self.poly(vs, ends, key, col, [[(ou + p[i % c][0] / t, ov + p[i % c][1] / t) for i in f] for f in ends])

    def lathe(self, at, prof, key, n=12, col=(1, 1, 1), a0=0.0, a1=math.tau, smooth=True):
        """prof: (radius, height) from the bottom up, turned round the upright axis at `at`."""
        at = V(at)
        full = a1 - a0 > math.tau - 0.01
        m = n if full else n + 1
        vs = [at + V((r * math.cos(a0 + (a1 - a0) * i / n), r * math.sin(a0 + (a1 - a0) * i / n), z)) for r, z in prof for i in range(m)]
        fs, us, t, run = [], [], TILE.get(key, 1.0), 0.0
        big = max(r for r, _ in prof) * (a1 - a0) / t
        for k in range(len(prof) - 1):
            step = math.dist(prof[k], prof[k + 1]) / t
            for i in range(n):
                j = (i + 1) % m
                fs.append((k * m + i, k * m + j, (k + 1) * m + j, (k + 1) * m + i))
                us.append([(big * i / n, run), (big * (i + 1) / n, run), (big * (i + 1) / n, run + step), (big * i / n, run + step)])
            run += step
        self.poly(vs, fs, key, col, us, smooth=smooth)

    # --- walls with openings ------------------------------------------------------------------
    def wall(self, a, b, z0, z1, key, holes=(), thick=0.3, both=False, top=None, cell=None, broken=False, ends=True):
        """An upright wall whose outer face runs from a to b (plan points; its outside on the right
        hand going a -> b). holes: Hole. top: the outline's own points above z0 [(u, z)...] from b's
        end back to a's (a gable), else level at z1. both: an inner face too (one sees behind it); broken: the top's
        own edge has the wall's thickness; ends: closed at both ends (not where walls meet at a
        corner: an end lies in the next wall's face there, and the two flicker)."""
        a, b = V((*a, 0)), V((*b, 0))
        ln = (b - a).length
        d = (b - a) / ln
        out = V((d.y, -d.x, 0))
        W = Frame(self, a, d, out, ln, key)
        outer = [(0, z0), (ln, z0)] + (top or [(ln, z1), (0, z1)])
        for h in holes:                                               # (such a hole isn't cut: a walled-up door)
            if not top and h.z + h.h >= z1:
                raise ValueError("a %s %.2f m high reaches over its wall (%.2f)" % (h.kind, h.z + h.h, z1))
        rings = [[V((u, z, 0)) for u, z in outer]] + [[V((u, z, 0)) for u, z in h.outline()] for h in holes]
        flat = [p for r in rings for p in r]
        bm = bmesh.new()
        vs = [bm.verts.new(p) for p in flat]
        for t in tessellate_polygon(rings):
            if len(set(t)) == 3:
                try:
                    bm.faces.new([vs[i] for i in t])
                except ValueError:
                    pass
        hi = max(z for _, z in outer)
        cell = cell or (0.4 if both else 0.6)
        for ax, lo, up in ((0, 0.0, ln), (1, z0, hi)):               # diced, for the baked shadow
            n = max(1, round((up - lo) / cell))
            for i in range(1, n):
                co, no = V((0, 0, 0)), V((0, 0, 0))
                co[ax], no[ax] = lo + (up - lo) * i / n, 1.0
                bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, dist=1e-4)
        bm.verts.index_update()
        pts = [v.co.copy() for v in bm.verts]
        tris = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        for side in ((0.0, 1), (thick, -1)) if both else ((0.0, 1),):
            fs = []
            for t in tris:
                p = [pts[i] for i in t]
                turn = sum(p[i].x * p[(i + 1) % len(p)].y - p[(i + 1) % len(p)].x * p[i].y for i in range(len(p)))
                fs.append(tuple(t) if turn * side[1] > 0 else tuple(t[::-1]))
            self.poly([W.at(p.x, -side[0], p.y) for p in pts], fs, key)
        for h in holes:                                               # the reveals
            o = h.outline()
            dep = thick if both else h.deep
            for i in range(len(o)):
                p, q = o[i], o[(i + 1) % len(o)]
                self.poly([W.at(p[0], 0, p[1]), W.at(p[0], -dep, p[1]), W.at(q[0], -dep, q[1]), W.at(q[0], 0, q[1])], [(0, 1, 2, 3)], h.reveal or key)
        if both and not top:                                          # its top and its two ends
            self.poly([W.at(0, 0, z1), W.at(ln, 0, z1), W.at(ln, -thick, z1), W.at(0, -thick, z1)], [(0, 1, 2, 3)], key)
        if both and broken:
            q = [(ln, z0)] + top + [(0, z0)]
            for p, r in zip(q, q[1:]):
                self.poly([W.at(p[0], 0, p[1]), W.at(r[0], 0, r[1]), W.at(r[0], -thick, r[1]), W.at(p[0], -thick, p[1])], [(0, 1, 2, 3)], key, (0.85, 0.85, 0.85))
        elif both and ends:
            for u, f in ((0, (0, 3, 2, 1)), (ln, (0, 1, 2, 3))):
                self.poly([W.at(u, 0, z0), W.at(u, -thick, z0), W.at(u, -thick, z1), W.at(u, 0, z1)], [f], key)
        for h in holes:
            h.fill(W)
        return W

    def body(self, x0, y0, x1, y1, z0, z1, key, front=(), back=(), left=(), right=(), round_=0.0, base=None, solid=True):
        """Four walls; round_: the upright corners' radius."""
        r = round_
        P = {"front": ((x0 + r, y0), (x1 - r, y0), front), "right": ((x1, y0 + r), (x1, y1 - r), right),
             "back": ((x1 - r, y1), (x0 + r, y1), back), "left": ((x0, y1 - r), (x0, y0 + r), left)}
        W = {n: self.wall(a, b, z0, z1, key, h) for n, (a, b, h) in P.items()}
        if r:
            n = max(1, round((z1 - z0) / 0.75))
            for cx, cy, a in ((x0 + r, y0 + r, math.pi), (x1 - r, y0 + r, 1.5 * math.pi), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 0.5 * math.pi)):
                self.lathe((cx, cy, 0), [(r, z0 + (z1 - z0) * i / n) for i in range(n + 1)], key, 4, a0=a, a1=a + math.pi / 2)
        if base:                                                      # the foundation, a little out
            o, up, bk = base
            self.foundation(x0, y0, x1, y1, o, up, bk, W, {"front": front, "right": right, "back": back, "left": left}, r)
        if solid:
            self.solid((x0, y0, -DEEP), (x1, y1, z1))
        return W

    def foundation(self, x0, y0, x1, y1, o, up, key, W, holes, r=0.0):
        """A foundation `o` out from the walls, `up` high over the floor; open where a door stands on
        the floor (it ran on before them and hid their feet: the steps ended far under the door)."""
        doors = {n: [h for h in hs if h.kind in ("door", "open") and h.z < up - 0.02] for n, hs in holes.items()}
        if not any(doors.values()):
            self.box((x0 - o, y0 - o, -DEEP), (x1 + o, y1 + o, up), key)
            return
        sill = min(h.z for hs in doors.values() for h in hs)
        self.box((x0 - o, y0 - o, -DEEP), (x1 + o, y1 + o, sill), key)
        for n, hs in doors.items():
            f = W[n]
            u = -r - (o if n in ("front", "back") else 0.0)                  # (the corners are the front's and the back's)
            end = f.len - u
            for h in sorted(hs, key=lambda h: h.u):
                g = h.w / 2 + (h.tw if h.trim else 0.02)
                if h.u - g > u:
                    f.box(u, h.u - g, -0.02, o, sill, up, key)
                if h.z > sill + 0.01:
                    f.box(h.u - g, h.u + g, -0.02, o, sill, h.z, key)
                u = h.u + g
            if end > u:
                f.box(u, end, -0.02, o, sill, up, key)

    def coping(self, x0, y0, x1, y1, z, w, h, key, gaps=()):
        """A parapet's rounded top along the rectangle's edges; gaps: sides left out."""
        c = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
        for i, n in enumerate(("front", "right", "back", "left")):
            if n not in gaps:
                a, b = c[i], c[(i + 1) % 4]
                self.beam((*a, z), (*b, z), w, h, key, 10)
        for x, y in c:
            self.lathe((x, y, z), [(0.001, -h / 2), (w / 2 * 0.72, -h / 2 * 0.7), (w / 2, 0), (w / 2 * 0.72, h / 2 * 0.7), (0.001, h / 2)], key, 10)

    # --- roofs of clay tiles --------------------------------------------------------------------
    def tiles(self, eave, along, up, width, reach, pitch=0.27, row=0.46):
        """One slope: from `eave` (its left end seen from outside) `along` (unit) for `width` m,
        rising by `up` (unit, along the slope); reach(u): how far up the slope goes at u.
        Rows of half-round cover tiles over a darker bed (the channels between them)."""
        E, A, U = V(eave), V(along), V(up)
        nrm = A.cross(U).normalized()
        n = max(1, round(width / pitch))
        p = width / n
        us = [width * i / n for i in range(n + 1)]
        bed = [E + A * u + nrm * 0.0 for u in us] + [E + A * u + U * max(reach(u), 0.0) for u in us]
        self.poly(bed, [(i, i + 1, n + 2 + i, n + 1 + i) for i in range(n)], "tile", (0.55, 0.5, 0.48))
        seg = 4
        for i in range(n):
            u = (us[i] + us[i + 1]) / 2
            top = min(reach(u), max(reach(us[i]), reach(us[i + 1])))
            if top < 0.12:
                continue
            m = max(1, round(top / row))
            for k in range(m):
                s0, s1 = top * k / m - (0.05 if k == 0 else 0.06), top * (k + 1) / m
                shade = R(0.78, 1.12)
                warm = R(-0.05, 0.05)
                col = (shade * (1 + warm), shade, shade * (1 - warm))
                if random.random() < 0.07:
                    col = (shade * 0.8, shade * 0.86, shade * 0.9)      # an old, greyed one
                du, dv = R(-0.012, 0.012), R(-0.02, 0.02)
                r0, r1 = p * 0.4, p * 0.34                              # wider at its lower end, over the next one's top
                l0, l1 = 0.035, 0.0
                vs = []
                for s, r, l in ((s0 + dv, r0, l0), (s1, r1, l1)):
                    for j in range(seg + 1):
                        a = math.pi * j / seg
                        vs.append(E + A * (u + du * (1 if s == s1 else 0) - r * math.cos(a)) + U * s + nrm * (l + r * 0.85 * math.sin(a)))
                fs = [(j, j + 1, seg + 2 + j, seg + 1 + j) for j in range(seg)]
                ou, ov = random.random(), random.random()
                ln = (s1 - s0) / 1.3
                uv = [[(ou + j * 0.07, ov), (ou + (j + 1) * 0.07, ov), (ou + (j + 1) * 0.07, ov + ln), (ou + j * 0.07, ov + ln)] for j in range(seg)]
                self.poly(vs, fs, "tile", col, uv, smooth=True)
                low = [vs[j] for j in range(seg + 1)]
                self.poly(low, [tuple(range(seg + 1))[::-1]], "tile", tuple(c * (0.32 if k == 0 else 0.6) for c in col))

    def ridge(self, a, b, r=0.15, lift=0.03, slope=0.0):
        """Half-round tiles end to end along a ridge or hip, from its low end a.  slope: a
        steep roof's: their sides reach down onto it (standing over it, they let the sky through)."""
        a, b = V(a), V(b)
        ln = (b - a).length
        m = max(1, round(ln / 0.45))
        ax = (b - a) / ln
        side = V((0, 0, 1)).cross(ax).normalized()
        up = ax.cross(side)
        seg = 5
        for k in range(m):
            s = R(0.8, 1.1)
            p0, p1 = a + ax * (ln * k / m - 0.04), a + ax * (ln * (k + 1) / m)
            vs = []
            for p, rr, l in ((p0, r * 1.08, 0.03), (p1, r * 0.94, 0.0)):
                for j in range(seg + 1):
                    t = math.pi * (j / seg) * 1.16 - 0.08 * math.pi
                    vs.append(p + side * rr * math.cos(t) + up * (rr * 0.85 * math.sin(t) + l + lift))
                if slope:
                    n = seg + 1
                    vs[-n:] = [p + side * rr * 1.15 - up * rr * 1.15 * slope] + vs[-n:] + [p - side * rr * 1.15 - up * rr * 1.15 * slope]
            n = len(vs) // 2
            self.poly(vs, [(j + 1, j, n + j, n + 1 + j)[::-1] for j in range(n - 1)], "tile", (s, s, s), [[(j * 0.07, 0), (j * 0.07 + 0.07, 0), (j * 0.07 + 0.07, 0.35), (j * 0.07, 0.35)] for j in range(n - 1)], smooth=True)
            self.poly(vs[:n], [tuple(range(n))[::-1]], "tile", (s * 0.6,) * 3)

    def hip(self, x0, y0, x1, y1, z, slope, over=0.45, cornice="stone"):
        """A hipped roof on walls that end at z; returns the ridge's height."""
        X0, Y0, X1, Y1 = x0 - over, y0 - over, x1 + over, y1 + over
        w, d = X1 - X0, Y1 - Y0
        half = min(w, d) / 2
        c = 1 / math.hypot(1, slope)
        zt = z + 0.16
        for e, a, u, wid in (((X0, Y0), (1, 0), (0, 1), w), ((X1, Y0), (0, 1), (-1, 0), d), ((X1, Y1), (-1, 0), (0, -1), w), ((X0, Y1), (0, -1), (1, 0), d)):
            self.tiles((*e, zt), (*a, 0), V((*u, slope)).normalized(), wid, lambda s, wid=wid: max(0.0, min(s, wid - s, half)) / c)
        top = zt + half * slope
        ins = half
        if w >= d:
            r0, r1 = V((X0 + ins, (Y0 + Y1) / 2, top)), V((X1 - ins, (Y0 + Y1) / 2, top))
            ends = ((X0, Y0, r0), (X0, Y1, r0), (X1, Y0, r1), (X1, Y1, r1))
        else:
            r0, r1 = V(((X0 + X1) / 2, Y0 + ins, top)), V(((X0 + X1) / 2, Y1 - ins, top))
            ends = ((X0, Y0, r0), (X1, Y0, r0), (X0, Y1, r1), (X1, Y1, r1))
        for x, y, r in ends:
            self.ridge((x, y, zt), r)
        if (r1 - r0).length > 0.2:
            self.ridge(r0, r1, 0.17, 0.05)
        self.box((X0 + 0.04, Y0 + 0.04, zt - 0.07), (X1 - 0.04, Y1 - 0.04, zt + 0.015), "timber")       # the soffit
        self.rafters(x0, y0, x1, y1, zt - 0.14, over)
        if cornice:
            for k, o in ((0, 0.05), (1, 0.12)):
                self.box((x0 - o, y0 - o, z - 0.2 + 0.1 * k), (x1 + o, y1 + o, z - 0.1 + 0.1 * k), cornice)
        self.solids.append([(X0, Y0, zt), (X1, Y0, zt), (X1, Y1, zt), (X0, Y1, zt), tuple(r0), tuple(r1)])
        return top

    def rafters(self, x0, y0, x1, y1, z, over):
        for a, b, y, s in ((x0, x1, y0, -1), (x0, x1, y1, 1)):
            n = round((b - a) / 0.6)
            for i in range(n + 1):
                x = a + (b - a) * i / n
                self.beam((x, y, z), (x, y + s * (over - 0.1), z), 0.1, 0.12)
        for a, b, x, s in ((y0, y1, x0, -1), (y0, y1, x1, 1)):
            n = round((b - a) / 0.6)
            for i in range(n + 1):
                y = a + (b - a) * i / n
                self.beam((x, y, z), (x + s * (over - 0.1), y, z), 0.1, 0.12)

    def gable(self, x0, y0, x1, y1, z, slope, key, over=0.4, side=0.3, holes=((), ()), open_=()):
        """A gabled roof, the ridge along x, with its gable walls; open_: "left"/"right" gables left
        out (they stand against another wall)."""
        half = (y1 - y0) / 2
        ym = (y0 + y1) / 2
        ridge = z + half * slope
        for n, a, b, hs in (("left", (x0, y1), (x0, y0), holes[0]), ("right", (x1, y0), (x1, y1), holes[1])):
            if n not in open_:
                self.wall(a, b, z, ridge, key, hs, top=[(half, ridge)])
        X0, X1 = x0 - (0 if "left" in open_ else side), x1 + (0 if "right" in open_ else side)
        U = math.hypot(1, slope)
        zt = z - over * slope + 0.1
        ln = (half + over) * U
        self.tiles((X0, y0 - over, zt), (1, 0, 0), V((0, 1, slope)).normalized(), X1 - X0, lambda s: ln)
        self.tiles((X1, y1 + over, zt), (-1, 0, 0), V((0, -1, slope)).normalized(), X1 - X0, lambda s: ln)
        top = ridge + 0.1
        self.ridge((X0 - 0.02, ym, top), (X1 + 0.02, ym, top), 0.17, 0.04)
        for s, ye in ((-1, y0 - over), (1, y1 + over)):
            n = round((x1 - x0) / 0.6)
            for i in range(n + 1):
                x = x0 + 0.06 + (x1 - x0 - 0.12) * i / n
                self.beam((x, ye + s * -0.1, zt - 0.1 + 0.1 * slope), (x, (y0 if s < 0 else y1) - s * 0.1, zt - 0.1 + (over + 0.1) * slope), 0.1, 0.12)
            vs = [(X0, ye, zt - 0.02), (X1, ye, zt - 0.02), (X1, ym, top - 0.02), (X0, ym, top - 0.02)]
            self.poly([(x, y, w - 0.05) for x, y, w in vs], [(0, 3, 2, 1) if s < 0 else (0, 1, 2, 3)], "timber")
            for x, sx in ((X0, -1), (X1, 1)):                             # the verge
                if (sx < 0 and "left" in open_) or (sx > 0 and "right" in open_):
                    continue
                self.beam((x - sx * 0.03, ye, zt - 0.03), (x - sx * 0.03, ym, top - 0.03), 0.06, 0.13, "timber")
                self.ridge((x - sx * 0.06, ye, zt), (x - sx * 0.06, ym, top), 0.11, 0.0)
        self.solids.append([(x, y, w) for x in (X0, X1) for y, w in ((y0 - over, zt), (ym, top), (y1 + over, zt))])
        return ridge

    # --- things ---------------------------------------------------------------------------------
    def steps(self, x0, x1, y, n, key, run=0.32, rise=0.17, land=0.0, sides=False):
        """Steps going down from the floor's level in front of y (toward -y); a ramp to walk on."""
        for k in range(n):
            w = 0.0 if not sides else run * k
            self.box((x0 - w, y - land - run * (k + 1), -DEEP), (x1 + w, y - (land + run * k if k else 0), -0.02 - rise * k), key)
        f = y - land - run * n
        self.solids.append([(x, *q) for x in (x0, x1) for q in ((y, -0.02), (y - land - 0.01, -0.02), (f, -0.02 - rise * n), (f, -DEEP), (y, -DEEP))])

    def pot(self, at, r, h, plant=None, col=(1, 1, 1)):
        self.lathe(at, [(r * 0.6, 0), (r * 0.95, h * 0.45), (r, h * 0.75), (r * 0.86, h * 0.88), (r * 1.08, h * 0.92), (r * 1.08, h), (r * 0.85, h), (r * 0.8, h * 0.86), (0.001, h * 0.86)], "clay", 12, col)
        if plant:
            self.bush(V(at) + V((0, 0, h * 1.02 + r * 0.8)), (r * 1.7, r * 1.7, r * 1.5), int(90 * (r / 0.25)), plant)

    def amphora(self, at, h, tip=(0, 0)):
        p = [(0.05, 0), (0.12, 0.12), (0.25, 0.42), (0.27, 0.6), (0.17, 0.78), (0.08, 0.86), (0.08, 0.96), (0.115, 1.0), (0.07, 1.0)]
        self.lathe(at, [(r * h, z * h) for r, z in p], "clay", 12, (1.0, 0.96, 0.9))
        for s in (-1, 1):
            pts = [V((s * 0.085, 0, 0.93)), V((s * 0.19, 0, 0.92)), V((s * 0.2, 0, 0.8)), V((s * 0.18, 0, 0.75))]
            for a, b in zip(pts, pts[1:]):
                self.beam(V(at) + a * h, V(at) + b * h, 0.04 * h, 0.04 * h, "clay", 5)

    def bush(self, at, size, n, flower=0.0, leaf=0.1):
        """Leaves (and, `flower` of them, petals) over an egg shape, shaded as one round body."""
        at = V(at)
        for i in range(n):
            d = V((random.gauss(0, 1), random.gauss(0, 1), random.gauss(0, 1))).normalized()
            q = at + V(d[k] * size[k] * R(0.6, 1.0) for k in range(3))
            self.leaf(q, d, leaf * R(0.7, 1.3), random.random() < flower)

    def leaf(self, q, d, s, petal, dark=1.0):
        t = d.cross(V((R(-1, 1), R(-1, 1), R(-0.3, 1)))).normalized()
        b = (d + V((R(-0.6, 0.6), R(-0.6, 0.6), R(-0.6, 0.6)))).normalized().cross(t).normalized()
        k = R(0.65, 1.15) * dark
        col = (k, k * R(0.9, 1.05), k * R(0.8, 1.1))
        w = 0.75 if petal else 0.45
        s *= 0.72 if petal else 1.0
        self.poly([q - t * s, q + b * s * w, q + t * s, q - b * s * w], [(0, 1, 2, 3)], "flower" if petal else "leaf", col, smooth=True, normal=(d + V((0, 0, 0.35))).normalized())

    def climber(self, path, spread, n, flower, out, leaf=0.085):
        """A climbing plant up a wall: path points, `spread` m either side, `out` the wall's outside."""
        path, out = [V(p) for p in path], V(out)
        for a, b in zip(path, path[1:]):
            self.beam(a + out * 0.03, b + out * 0.03, 0.06, 0.06, "timber", 5, (0.6, 0.55, 0.5))
        tot = [0.0]
        for a, b in zip(path, path[1:]):
            tot.append(tot[-1] + (b - a).length)
        side = V((0, 0, 1)).cross(out)
        for i in range(n):
            f = random.random() ** 0.75
            s = f * tot[-1]
            k = max(j for j in range(len(path) - 1) if tot[j] <= s)
            c = path[k].lerp(path[k + 1], (s - tot[k]) / max(1e-6, tot[k + 1] - tot[k]))
            g = spread * (0.35 + 0.65 * f)
            q = c + side * random.gauss(0, 0.45) * g + V((0, 0, random.gauss(0, 0.4))) * g + out * abs(random.gauss(0.05, 0.13)) * (0.6 + f)
            d = (out + side * R(-0.7, 0.7) + V((0, 0, R(-0.3, 0.8)))).normalized()
            self.leaf(q, d, leaf * R(0.7, 1.3), random.random() < flower * (0.3 + 0.9 * f))

    def pergola(self, x0, y0, x1, y1, z, posts, key="timber", vine=500, flower=0.0, legs=True, post_w=0.16):
        """Posts (plan points), beams along x, rafters along y, vines on top."""
        if legs:
            for x, y in posts:
                self.beam((x, y, -DEEP if z < 3.6 else z - 2.4), (x, y, z), post_w, post_w, key)
                self.solid((x - 0.1, y - 0.1, 0 if z < 3.6 else z - 2.4), (x + 0.1, y + 0.1, z))
        for y in (y0 + 0.2, y1 - 0.2):
            self.beam((x0, y, z + 0.07), (x1, y, z + 0.07), 0.14, 0.16, key)
        n = max(2, round((x1 - x0) / 0.5))
        for i in range(n + 1):
            x = x0 + 0.1 + (x1 - x0 - 0.2) * i / n
            self.beam((x, y0 - 0.1, z + 0.2), (x, y1 + 0.1, z + 0.2), 0.08, 0.11, key)
        for i in range(vine):
            x, y = R(x0 - 0.1, x1 + 0.1), R(y0 - 0.2, y1 + 0.2)
            hang = -abs(random.gauss(0, 0.16)) if random.random() < 0.35 else R(0, 0.16)
            self.leaf(V((x, y, z + 0.28 + hang)), V((R(-0.5, 0.5), R(-0.5, 0.5), 1 if hang > 0 else 0.2)).normalized(), 0.13 * R(0.7, 1.3), random.random() < flower)

    def railing(self, a, b, z, h=0.95):
        """Wrought iron: a rail, a foot rail, bars with a knob."""
        a, b = V((*a, z)), V((*b, z))
        n = max(1, round((b - a).length / 0.15))
        for q, w in ((h, 0.05), (0.1, 0.035)):
            self.beam(a + V((0, 0, q)), b + V((0, 0, q)), w, 0.035, "iron")
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            big = i in (0, n)
            self.beam(p, p + V((0, 0, h + (0.05 if big else 0))), 0.045 if big else 0.022, 0.045 if big else 0.022, "iron")
            if not big and i % 2 == 0:
                self.lathe(p + V((0, 0, h * 0.55)), [(0.011, -0.05), (0.035, 0), (0.011, 0.05)], "iron", 5)

    def balustrade(self, a, b, z, key="stone"):
        a, b = V((*a, z)), V((*b, z))
        ln = (b - a).length
        ax = (b - a) / ln
        self.beam(a + V((0, 0, 0.06)), b + V((0, 0, 0.06)), 0.26, 0.12, key)
        self.beam(a + V((0, 0, 0.88)), b + V((0, 0, 0.88)), 0.3, 0.14, key)
        n = max(1, round(ln / 0.27))
        for i in range(n):
            p = a + ax * ln * (i + 0.5) / n
            self.lathe(p, [(0.075, 0.12), (0.075, 0.16), (0.045, 0.2), (0.09, 0.36), (0.05, 0.62), (0.04, 0.7), (0.075, 0.76), (0.075, 0.82)], key, 8)

    def chimney(self, x, y, z0, z1, key, s=0.34):
        self.box((x - s, y - s, z0), (x + s, y + s, z1), key)
        self.box((x - s - 0.06, y - s - 0.06, z1), (x + s + 0.06, y + s + 0.06, z1 + 0.09), "stone")
        for a in (-1, 1):
            for b in (-1, 1):
                self.box((x + a * s * 0.8 - 0.07, y + b * s * 0.8 - 0.07, z1 + 0.09), (x + a * s * 0.8 + 0.07, y + b * s * 0.8 + 0.07, z1 + 0.36), key)
        self.box((x - s * 0.7, y - s * 0.7, z1 + 0.09), (x + s * 0.7, y + s * 0.7, z1 + 0.12), "iron")
        z, e, h = z1 + 0.36, s + 0.12, (s + 0.12) * 0.55                # two rows of tiles leaning together
        vs = [(x + a * e, y + b, z + c) for a in (-1, 1) for b, c in ((-e, 0), (e, 0), (e, 0.06), (0, h + 0.06), (-e, 0.06))]
        self.poly(vs, [(4, 3, 2, 1, 0), (5, 6, 7, 8, 9), (0, 1, 6, 5), (3, 4, 9, 8), (2, 3, 8, 7), (0, 5, 9, 4), (1, 2, 7, 6)], "tile", (0.9, 0.9, 0.9))
        self.ridge((x - e - 0.03, y, z + h + 0.03), (x + e + 0.03, y, z + h + 0.03), 0.09)

    def lantern(self, at):
        at = V(at)
        self.beam(at, at + V((0, 0, 0.35)), 0.02, 0.02, "iron")
        self.lathe(at - V((0, 0, 0.32)), [(0.05, 0), (0.1, 0.03), (0.12, 0.26), (0.15, 0.27), (0.02, 0.36)], "iron", 6, smooth=False)
        self.lathe(at - V((0, 0, 0.32)), [(0.106, 0.05), (0.124, 0.25)], "glow", 6, smooth=False)

    def bench(self, x, y, w, along_x=True):
        a = (w / 2, 0.19) if along_x else (0.19, w / 2)
        e = 1 if along_x else 0
        for s in (-1, 1):
            self.beam((x + s * (a[0] - 0.15) * e, y + s * (a[1] - 0.15) * (1 - e), 0), (x + s * (a[0] - 0.15) * e, y + s * (a[1] - 0.15) * (1 - e), 0.42), *((0.08, 0.32) if e else (0.32, 0.08)))
        self.box((x - a[0], y - a[1], 0.42), (x + a[0], y + a[1], 0.48), "timber")

    def table(self, x, y, w, d):
        self.box((x - w / 2, y - d / 2, 0.72), (x + w / 2, y + d / 2, 0.78), "timber")
        for sx in (-1, 1):
            for sy in (-1, 1):
                self.beam((x + sx * (w / 2 - 0.08), y + sy * (d / 2 - 0.08), 0), (x + sx * (w / 2 - 0.08), y + sy * (d / 2 - 0.08), 0.72), 0.08, 0.08)
        self.solid((x - w / 2, y - d / 2, 0), (x + w / 2, y + d / 2, 0.8))

    def awning(self, x0, x1, y, z, out=1.1, drop=0.55, cols=((0.93, 0.9, 0.82), (0.72, 0.2, 0.14))):
        n = max(2, round((x1 - x0) / 0.28))
        for i in range(n):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
            c = cols[i % 2]
            rows = [(y, z), (y - out * 0.5, z - drop * 0.42), (y - out, z - drop)]
            for (ya, za), (yb, zb) in zip(rows, rows[1:]):
                self.poly([(a, yb, zb), (b, yb, zb), (b, ya, za), (a, ya, za)], [(0, 1, 2, 3)], "cloth", c)
            m = (a + b) / 2
            self.poly([(a, y - out, z - drop), (a, y - out - 0.01, z - drop - 0.16), (m, y - out - 0.01, z - drop - 0.24), (b, y - out - 0.01, z - drop - 0.16), (b, y - out, z - drop)], [(0, 1, 2, 3, 4)], "cloth", c)
        for x in (x0 + 0.04, x1 - 0.04):
            self.beam((x, y, z - drop - 0.35), (x, y - out, z - drop - 0.02), 0.03, 0.03, "iron")
        self.beam((x0, y - out, z - drop - 0.01), (x1, y - out, z - drop - 0.01), 0.035, 0.035, "iron")

    def shift(self, dx):
        self.vs = [v + V((dx, 0, 0)) for v in self.vs]
        self.solids = [[(x + dx, y, z) for x, y, z in q] for q in self.solids]

    # --- shapes bent, leaned and turned ---------------------------------------------------------
    def mark(self):
        return len(self.vs), len(self.solids)

    def bend(self, mark, fn):
        """fn(Vector) -> its new place, for all that was made since `mark`."""
        for i in range(mark[0], len(self.vs)):
            self.vs[i] = V(fn(self.vs[i]))
        for i in range(mark[1], len(self.solids)):
            self.solids[i] = [tuple(fn(V(q))) for q in self.solids[i]]

    def batter(self, mark, cx, cy, k, z0=0.0):
        """Walls leaning in: k of the breadth lost per metre up."""
        self.bend(mark, lambda p: V((cx + (p.x - cx) * (1 - k * (p.z - z0)), cy + (p.y - cy) * (1 - k * (p.z - z0)), p.z)) if p.z > z0 else p)

    def turn(self, mark, quarters, cx=0.0, cy=0.0, ang=None):
        a = ang if ang is not None else quarters * math.pi / 2
        c, s = round(math.cos(a), 9), round(math.sin(a), 9)
        self.bend(mark, lambda p: V((cx + (p.x - cx) * c - (p.y - cy) * s, cy + (p.x - cx) * s + (p.y - cy) * c, p.z)))

    # --- roofs of anything ------------------------------------------------------------------------
    def _grid(self, P, W, L, span, us, ss, off, key, uvt=None, flip=False, col=None):
        """A sheet over P(u, s): us, ss: shares 0..1 across and up; off(u share, s share): its height."""
        def nrm(u, s):
            e = 0.02
            d = (P(min(u + e, W), s) - P(max(u - e, 0), s)).cross(P(u, min(s + e, L)) - P(u, max(s - e, 0)))
            return d.normalized() if d.length > 1e-9 else V((0, 0, 1))
        vs, uv = [], []
        t = uvt or TILE.get(key, 1.0)
        ou, ov = random.random(), random.random()
        for b in ss:
            s = L * b
            a0, a1 = span(s)
            for a in us:
                u = a0 + (a1 - a0) * a
                vs.append(P(u, s) + nrm(u, s) * off(a, b, u, s))
                uv.append((ou + u / t, ov + s / t))
        m = len(us)
        fs = [(j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i) for j in range(len(ss) - 1) for i in range(m - 1)]
        if flip:
            fs = [f[::-1] for f in fs]
        o = len(self.vs)
        self.vs += vs
        for f in fs:
            p = [vs[i] for i in f]
            if (p[2] - p[0]).cross(p[3] - p[1]).length < 1e-7:
                continue
            self.fs.append((tuple(o + i for i in f), key, col or (1, 1, 1), [uv[i] for i in f], True, None))
        return vs

    def cover(self, P, W, L, kind, span=None, **o):
        """One slope's covering over the surface P(u, s), u along the eave (0..W, left to right seen
        from outside), s up the slope (0..L); span(s): from where to where it goes (a hip)."""
        span = span or (lambda s: (0.0, W))
        o = {**self.roofing.get(kind, {}), **o}
        nu, ns = max(2, round(W / 0.55)), max(2, round(L / 0.5))
        even = lambda n: [i / n for i in range(n + 1)]
        def nrm(u, s):
            e = 0.03
            d = (P(min(u + e, W), s) - P(max(u - e, 0), s)).cross(P(u, min(s + e, L)) - P(u, max(s - e, 0)))
            return d.normalized() if d.length > 1e-9 else V((0, 0, 1))
        self._grid(P, W, L, span, even(nu), even(ns), lambda *_: -0.05, "timber", flip=True, col=(0.7, 0.7, 0.7))      # (its underside)
        if kind in ("shingle", "slate", "flat"):                       # (flat: plain clay tiles)
            tiles, kind = kind == "flat", "tile" if kind == "flat" else kind
            holes = o.get("holes", ())                                 # [(u, s, r)]: gone, the battens bare
            if holes:                                                  # (the attic's dark behind them)
                # (over the eaves and the verge right under the tiles: lower, it showed below the overhang)
                us = sorted({*(a for a in even(nu) if 0.6 < a * W < W - 0.6), 0.0, 0.48 / W, 0.55 / W, 1 - 0.55 / W, 1 - 0.48 / W, 1.0})
                ss = sorted({*(b for b in even(ns) if b * L > 0.95), 0.0, 0.8 / L, 0.88 / L})
                self._grid(P, W, L, span, us, ss, lambda a, b, u, s: -0.4 if 0.5 < a * W < W - 0.5 and b * L > 0.84 else -0.02, "dark")
            else:
                self._grid(P, W, L, span, even(nu), even(ns), lambda *_: 0.0, kind, col=(0.35, 0.33, 0.32))
            row, wid, th = o.get("row", 0.3), o.get("wid", 0.26), o.get("thick", 0.035)
            rag, miss, tone, rnd = o.get("rag", 0.02), o.get("miss", 0.0), o.get("tone", (0.72, 1.1)), o.get("round", False)
            m = max(1, round(L / row))
            row = L / m
            for k in range(m):
                s0, s1 = row * k - (0.05 if k == 0 else 0.0), min(row * (k + 1) + 0.03, L)
                a0, a1 = span(max(s0, 0))
                b0, b1 = span(s1)
                u = a0 - random.random() * wid * 0.6
                while u < a1:
                    w = wid * R(0.7, 1.35)
                    u0, u1 = max(u, a0), min(u + w, a1)
                    u += w
                    mid = (u0 + u1) / 2
                    gone = any(math.hypot(mid - h[0], s0 - h[1]) < h[2] * R(0.8, 1.15) for h in holes)
                    if u1 - u0 < 0.03 or gone or random.random() < miss:
                        continue
                    t0, t1 = min(max(u0, b0), b1), max(min(u1, b1), b0)
                    n = nrm(mid, max(s0, 0.0))
                    lift = th * R(0.85, 1.3) + 0.012
                    d0, d1 = R(-rag, rag), R(-rag, rag)
                    g = 0.006
                    low = [(u0 + g, s0 + d0), (u1 - g, s0 + d1)]
                    if rnd:
                        h, q = (u1 - u0) * 0.28, (u1 - u0)
                        low = [(u0 + g, s0 + h), (u0 + q * 0.27, s0), (u1 - q * 0.27, s0), (u1 - g, s0 + h)]
                    pt = lambda a, b, l: P(min(max(a, 0), W), min(max(b, 0), L)) + (P(a, 0.05) - P(a, 0.0)) / 0.05 * min(b, 0) + n * l
                    top = [pt(a, b, lift) for a, b in low] + [pt(max(t1 - g, t0), s1, 0.008), pt(min(t0 + g, t1), s1, 0.008)]
                    c = R(*tone)
                    col = (c * R(0.96, 1.04), c, c * R(0.94, 1.03))
                    t, ou, ov = TILE[kind], random.random(), random.random()
                    # (shakes: the grain runs up the slope, as the wood's texture does)
                    uv = [(ou + a / t, ov + b / t) for a, b in low] + [(ou + t1 / t, ov + s1 / t), (ou + t0 / t, ov + s1 / t)]
                    self.poly(top, [tuple(range(len(top)))], kind, col, [uv])
                    q = len(low)
                    butt = [v for v in top[:q]] + [v - n * lift for v in top[:q]]
                    dark = tuple(x * 0.62 for x in col)
                    self.poly(butt, [(i, q + i, q + i + 1, i + 1) for i in ((1,) if rnd else range(q - 1))], kind, dark)
                    if lift > 0.05 or rag > 0.03:
                        self.poly([top[0], top[-1], top[-1] - n * 0.01, top[0] - n * lift], [(0, 1, 2, 3)], kind, dark)
                        self.poly([top[q - 1], top[q], top[q] - n * 0.01, top[q - 1] - n * lift], [(3, 2, 1, 0)], kind, dark)
            for h in holes:                                             # battens over the hole
                for k in range(m):
                    s = row * (k + 0.5)
                    r = h[2] ** 2 - (s - h[1]) ** 2
                    if r > 0:
                        r = math.sqrt(r) + 0.25
                        a, b = max(h[0] - r, 0.02), min(h[0] + r, W - 0.02)
                        for c, d in ((a, h[0] - R(0.0, 0.25)), (h[0] + R(-0.1, 0.3), b)) if k % 2 else ((a, b),):
                            if d - c > 0.15:
                                self.beam(P(c, s) - nrm(c, s) * 0.02, P(d, s) - nrm(d, s) * R(0.02, 0.09), 0.06, 0.04)
        elif kind in ("thatch", "turf", "snow"):
            th, lump = o.get("thick", {"thatch": 0.3, "turf": 0.24, "snow": 0.2}[kind]), o.get("lump", {"thatch": 0.035, "turf": 0.05, "snow": 0.06}[kind])
            edge = {"thatch": 0.16, "turf": 0.12, "snow": 0.2}[kind]
            nu, ns = max(3, round(W / 0.42)), max(3, round(L / 0.36))
            prof = [(0.0, 0.0), (0.0, 0.5), (0.25, 0.8), (0.65, 0.96), (1.0, 1.0)]   # round at the edge
            left, right = o.get("ends", (True, True))
            el, eb = min(edge / W, 0.2), min(edge / L, 0.2)
            us = ([(a * el, f) for a, f in prof] if left else [(0.0, 1.0)]) + [(i / nu, 1.0) for i in range(1, nu) if el * 1.3 < i / nu < 1 - el * 1.3] + ([(1 - a * el, f) for a, f in prof[::-1]] if right else [(1.0, 1.0)])
            ss = [(a * eb, f) for a, f in prof] + [(i / ns, 1.0) for i in range(1, ns + 1) if i / ns > eb * 1.3]
            ph = [R(0, 6.28) for _ in range(6)]
            wob = lambda u, s: lump * (math.sin(u * 2.1 + ph[0]) * math.sin(s * 1.9 + ph[1]) + 0.6 * math.sin(u * 4.7 + s * 1.3 + ph[2]) + 0.4 * math.sin(s * 5.3 - u * 2.2 + ph[3]))
            low = o.get("wavy", 0.0)                                    # a snow blanket's ragged lower edge
            Q = P
            if low:
                Q = lambda u, s: P(u, min(L, s + (1 - s / L) * low * (0.5 + 0.5 * math.sin(u * 1.7 + ph[4]) * math.sin(u * 0.63 + ph[5]) + 0.12 * math.sin(u * 3.3 + ph[2]))))
            fu, fs_ = [a for a, _ in us], [a for a, _ in ss]
            hu, hs = {a: f for a, f in us}, {a: f for a, f in ss}
            iu, js = [f for _, f in us], [f for _, f in ss]
            # (the rounded edge repeats a share: heights go by index, not by place)
            cnt = [0]
            def off(a, b, u, s):
                j, i = divmod(cnt[0], len(us))
                cnt[0] += 1
                f = min(iu[i], js[j])
                return f * th + (wob(u, s) if f > 0.7 else 0.0) + 0.004
            self._grid(Q, W, L, span, fu, fs_, off, kind)
            if kind == "thatch":                                        # the straws' ends hanging over the eave
                for i in range(int(W * o.get("fringe", 26))):
                    u = R(0.02, W - 0.02)
                    n = nrm(u, 0.0)
                    dn = (P(u, 0.0) - P(u, 0.1)).normalized()
                    q = P(u, 0.0) + n * R(0.02, th * 0.7) + dn * R(-0.05, 0.0)
                    e = (P(min(u + 0.05, W), 0) - P(max(u - 0.05, 0), 0)).normalized()
                    ln, w = R(0.06, 0.17), R(0.012, 0.03)
                    c = R(0.55, 1.05)
                    self.poly([q - e * w, q + e * w, q + dn * ln + e * (w * 0.3 + R(-0.03, 0.03)) + V((0, 0, -0.03))], [(0, 1, 2)], "straw", (c, c * 0.95, c * 0.85), [[(0, 0), (0.02, 0), (0.01, 0.1)]], normal=(n * 0.4 + dn).normalized())
            if kind == "turf":
                for i in range(int(W * L * o.get("blades", 26))):
                    s = L * random.random()
                    a0, a1 = span(s)
                    if a1 - a0 < 0.3:
                        continue
                    u = R(a0 + 0.04, a1 - 0.04)
                    n = nrm(u, s)
                    self.blade(P(u, s) + n * (th * (0.9 if s > 0.15 else 0.6) - 0.02), (n * 0.5 + V((0, 0, 0.8))).normalized(), R(0.12, 0.3) * o.get("tall", 1.0), o.get("grass", "grass"))
        elif kind == "plank":                                          # boards up the slope, one over the next
            n = max(1, round(W / o.get("wid", 0.24)))
            m = max(1, round(L / 0.9))
            for i in range(n):
                if random.random() < o.get("miss", 0.0):
                    continue
                a, b = W * i / n + 0.004, W * (i + 1) / n - 0.004
                c, l, d = R(0.7, 1.1), 0.03 + 0.03 * (i % 2), R(-0.07, 0.07)
                short = 1.0 if random.random() > o.get("broken", 0.0) else R(0.5, 0.85)
                ou, ov = random.random(), random.random()
                rows = []
                for k in range(m + 1):
                    s = L * (1 - short) + L * short * k / m
                    x0, x1 = span(s)
                    p, q = min(max(a, x0), x1), max(min(b, x1), x0)
                    nn = nrm((a + b) / 2, s)
                    dn = V((0, 0, 0)) if k else (P(a, 0.0) - P(a, 0.1)).normalized() * (0.05 + d)
                    rows.append([P(p, s) + nn * l + dn, P(q, s) + nn * l + dn, P(q, s) + dn, P(p, s) + dn])
                t = TILE["board"]
                for k in range(m):
                    r0, r1 = rows[k], rows[k + 1]
                    v0, v1 = ov + L * k / m / t, ov + L * (k + 1) / m / t
                    self.poly(r0 + r1, [(0, 1, 5, 4)], "board", (c, c, c), [[(ou, v0), (ou + 0.2, v0), (ou + 0.2, v1), (ou, v1)]])
                    self.poly(r0 + r1, [(3, 0, 4, 7), (1, 2, 6, 5)], "board", (c * 0.6,) * 3)
                self.poly(rows[0], [(3, 2, 1, 0)], "board", (c * 0.55,) * 3)
        elif kind == "bare":
            pass

    roofing = {}                                                       # kind -> options (a house's own way)

    def snowcap(self, sf, x0, x1, ym, lift, axis="x", w=0.75):
        """Snow over a ridge along x (axis "y": along y, sf from a roof of that axis), where two
        snow covers laid `lift` over the surface sf meet: it closes their upper ends."""
        m, prof = max(4, round((x1 - x0) / 0.3)), [-1, -0.85, -0.6, -0.35, -0.12, 0.12, 0.35, 0.6, 0.85, 1]
        k, vs, t = len(prof), [], TILE["snow"]
        peak = sf((x0 + x1) / 2, ym) - sf((x0 + x1) / 2, ym + 0.5)
        for i in range(m + 1):
            x = x0 + (x1 - x0) * i / m
            ww = w * (1 + 0.12 * math.sin(i * 1.9) + 0.07 * math.sin(i * 0.8 + 1))
            end = 0.07 if i in (0, m) else 0.0
            for g in prof:
                y = ym + g * (ww if g * g > 0.5 else w)
                rnd = peak * 0.5 * max(0.0, 1 - abs(y - ym) / 0.3) ** 2      # the peak rounded off
                up = 0.27 * math.sqrt(max(0.0, 1 - g * g)) - 0.05 - end
                vs.append(V((x, y, sf(x, y) + lift + 0.06 + up - rnd)))
        fs = [(i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1, i * k + j + 1) for i in range(m) for j in range(k - 1)]
        uv = [[(vs[a].x / t, vs[a].y / t) for a in f] for f in fs]
        mk = self.mark()
        self.poly(vs, fs, "snow", uvs=uv, smooth=True)
        for i in (0, m):                                              # its ends, down to the roof
            e = vs[i * k:(i + 1) * k]
            low = [V((p.x, p.y, sf(p.x, p.y))) for p in e]
            q = [(j, j + 1, k + j + 1, k + j) for j in range(k - 1)]
            self.poly(e + low, q if i == 0 else [f[::-1] for f in q], "snow")
        if axis == "y":
            self.turn(mk, 1)

    def blade(self, q, up, h, key="grass"):
        a = R(0, 6.28)
        side = V((math.cos(a), math.sin(a), 0)) * h * R(0.07, 0.12)
        tip = q + up * h + V((R(-0.3, 0.3), R(-0.3, 0.3), 0)) * h
        c = R(0.6, 1.15)
        self.poly([q - side, q + side, tip], [(0, 1, 2)], key, (c * R(0.9, 1.15), c, c * 0.85), normal=(up + V((0, 0, 0.5))).normalized())

    def slab(self, pts, w, h, key, n=0, col=(1, 1, 1), up=None):
        """A beam along several points (a curved board or log)."""
        for a, b in zip(pts, pts[1:]):
            self.beam(a, b, w, h, key, n, col)

    def roof(self, x0, y0, x1, y1, z, slope, kind, over=0.4, side=0.35, flare=0.0, sag=0.0, hips=(0.0, 0.0), key="wall", holes=((), ()), open_=(), axis="x",
             cap=None, verge="timber", rafters=True, solid=True, opts=({}, {}), walls=True, only=None, snow=None):
        """A gabled roof over the rectangle, walls ending at z; axis: its ridge's.  axis "y": "left"
        is its front gable (toward -y), slope 0 looks to +x.  flare: how far (m) the slope hangs in
        below a straight line; sag: the ridge's middle; hips: how much of each gable's upper end is
        hipped (0..1); cap: the ridge's covering; opts: each slope's own options for cover();
        returns (the ridge's height, surface(x, y) in local axes)."""
        mk = self.mark()
        if axis == "y":
            x0, y0, x1, y1 = y0, -x1, y1, -x0
        half, ym, xm, hw = (y1 - y0) / 2, (y0 + y1) / 2, (x0 + x1) / 2, (x1 - x0) / 2
        X0, X1 = x0 - (0 if "left" in open_ else side), x1 + (0 if "right" in open_ else side)
        run = half + over
        H = run * slope
        tw = over / run
        zt = z + 0.08 - (tw * H - flare * 4 * tw * (1 - tw))
        def surf(x, y):
            t = max(0.0, 1 - abs(y - ym) / run)
            return zt + t * H - flare * 4 * t * (1 - t) - sag * t * (1 - ((x - xm) / (X1 - X0) * 2) ** 2)
        L = math.hypot(run, H)
        wid = X1 - X0
        inset = lambda t, h: max(0.0, t - (1 - h)) * run * 0.95
        def span(s, l=hips[0], r=hips[1]):
            return inset(s / L, l), wid - inset(s / L, r)
        front = lambda u, s: V((X0 + u, y0 - over + run * s / L, surf(X0 + u, y0 - over + run * s / L)))
        back = lambda u, s: V((X1 - u, y1 + over - run * s / L, surf(X1 - u, y1 + over - run * s / L)))
        if only != 1:
            self.cover(front, wid, L, kind, span, **opts[0])
        if only != 0:
            self.cover(back, wid, L, kind, lambda s: span(s, hips[1], hips[0]), **opts[1])
        for i, (h, xe, sx) in enumerate(((hips[0], X0, 1), (hips[1], X1, -1))):       # the hipped ends
            if h > 0:
                t0 = 1 - h
                w = run * h * 2
                HL = math.hypot(run * h * 0.95, H * h)
                def P(u, s, xe=xe, sx=sx, t0=t0, h=h, w=w, HL=HL):
                    k = s / HL
                    t = t0 + h * k
                    x = xe + sx * run * h * 0.95 * k
                    y = ym + (-1 if sx < 0 else 1) * (w / 2 - u)
                    tt = min(t, 1 - abs(y - ym) / run) if False else t
                    return V((x, y, zt + tt * H - flare * 4 * tt * (1 - tt) - sag * tt * (1 - ((x - xm) / (X1 - X0) * 2) ** 2)))
                self.cover(P, w, HL, kind, lambda s, w=w, HL=HL: (w / 2 * s / HL, w - w / 2 * s / HL), **({"ends": (False, False)} if kind in ("thatch", "turf", "snow") else {}))
                if kind in ("thatch", "turf", "snow") or snow is not None:
                    k = kind if snow is None else "snow"
                    th = self.roofing.get(k, {}).get("thick", {"thatch": 0.3, "turf": 0.24, "snow": 0.2}.get(k, 0.2))
                    for a in (0, 1):
                        q = [P(w * a + (0.5 - a) * w * j / 6, HL * j / 6) + V((0, 0, th * 0.35)) for j in range(7)]
                        self.slab(q, th * 2.3, th * 2.1, k, 8)
        if snow is not None:
            o = {"wavy": snow, "thick": 0.17}
            if only != 1:
                self.cover(front, wid, L, "snow", span, **o)
            if only != 0:
                self.cover(back, wid, L, "snow", lambda s: span(s, hips[1], hips[0]), **o)
        # Gable walls under it.
        for n, a, b, x, hs, h in (("left", (x0, y1), (x0, y0), x0, holes[0], hips[0]), ("right", (x1, y0), (x1, y1), x1, holes[1], hips[1])):
            if n in open_ or not walls:
                continue
            w = y1 - y0
            top = []
            hi = zt + (1 - h) * H - 0.12 if h else 1e9
            for i in range(17):
                u = w * (1 - i / 16)
                y = (y1 - u) if n == "left" else (y0 + u)
                top.append((u, max(z + 0.001, min(hi, surf(x, y) - 0.05))))
            self.wall(a, b, z - 0.02, 0, key, hs, top=top)
        # Boards along the verge, beams' ends under the eaves.
        nseg = 1 if not flare else 6
        for x, sx, n, h in ((X0, 1, "left", hips[0]), (X1, -1, "right", hips[1])):
            if n in open_ or not verge or h >= 1:
                continue
            for y_, sy in ((y0 - over, 1), (y1 + over, -1)):
                pts = [V((x + sx * 0.03, y_ + sy * run * (1 - h) * i / nseg, 0)) for i in range(nseg + 1)]
                pts = [V((p.x, p.y, surf(p.x, p.y) - 0.05)) for p in pts]
                self.slab(pts, 0.06, 0.2, verge)
        if rafters:
            for y_, w_, sy in ((y0 - over, y0, 1), (y1 + over, y1, -1)):
                n = max(1, round((x1 - x0) / 0.65))
                for i in range(n + 1):
                    x = x0 + 0.06 + (x1 - x0 - 0.12) * i / n
                    a, b = y_ + sy * 0.08, w_ + sy * 0.05
                    self.beam((x, a, surf(x, a) - 0.12), (x, b, surf(x, b) - 0.12), 0.1, 0.12)
        # The ridge.
        rx0, rx1 = X0 + run * hips[0] * 0.95, X1 - run * hips[1] * 0.95
        top = surf(xm, ym)
        if rx1 - rx0 > 0.3 and cap != "none":
            m = max(2, round((rx1 - rx0) / 0.7)) if sag else 2
            pts = [V((rx0 + (rx1 - rx0) * i / m, ym, 0)) for i in range(m + 1)]
            pts = [V((p.x, p.y, surf(p.x, ym))) for p in pts]
            cap = cap or {"shingle": "board", "slate": "slate", "thatch": "thatch", "turf": "turf", "snow": "snow", "plank": "board", "flat": "tile"}.get(kind if snow is None else "snow")
            sl = max(0.3, slope - (4 * flare / run if flare else 0) * -1)
            if cap == "tile":
                for p, q in zip(pts, pts[1:]):
                    self.ridge(p, q, 0.16, 0.02, sl)
            elif cap in ("board", "slate"):
                k = "timber" if cap == "board" else "slate"
                a = math.atan(sl)
                for sy in (-1, 1):
                    d = V((0, sy * math.cos(a), -math.sin(a)))
                    nn = V((0, sy * math.sin(a), math.cos(a)))
                    for p, q in zip(pts, pts[1:]):
                        e = [p + nn * 0.05 + d * -0.02, q + nn * 0.05 + d * -0.02, q + nn * 0.05 + d * 0.2, p + nn * 0.05 + d * 0.2]
                        f = [v + nn * 0.035 for v in e]
                        self.poly(e + f, [g if sy > 0 else g[::-1] for g in [(4, 5, 6, 7), (3, 7, 6, 2), (0, 4, 7, 3), (1, 2, 6, 5)]], k, (0.8, 0.8, 0.8))
            elif cap in ("thatch", "turf", "snow"):
                th = self.roofing.get(cap, {}).get("thick", {"thatch": 0.3, "turf": 0.24, "snow": 0.18}.get(cap, 0.2))
                a = math.atan(sl)
                m = max(4, round((rx1 - rx0) / 0.3))
                hipped = hips[0] > 0, hips[1] > 0
                w = 0.62 if cap == "thatch" else 0.4
                vs = []
                prof = [(-1, 0.0), (-0.98, 0.09), (-0.6, 0.12), (-0.2, 0.13), (0, 0.1), (0.2, 0.13), (0.6, 0.12), (0.98, 0.09), (1, 0.0)]
                for i in range(m + 1):
                    x = rx0 + (rx1 - rx0) * i / m
                    zr = surf(x, ym) + th / math.cos(a) * 0.9 - 0.03
                    ww = w * (1 + (0.16 if cap == "thatch" and i % 3 == 0 else 0.0))        # scalloped
                    for g, hgt in prof:
                        end = (i in (0, m)) * 0.05
                        yy = g * ww * math.cos(a)
                        zz = zr - math.sqrt((g * ww) ** 2 + 0.02) * math.sin(a) + (hgt - end) * (0.75 if cap == "snow" else 1.0) / 1.0
                        vs.append(V((x, ym + yy, zz)))
                k = len(prof)
                key_ = "thatch" if cap == "thatch" else cap
                t = TILE[key_]
                uv = lambda i, j: (i * (rx1 - rx0) / m / t, j * 0.16 / t)
                fs = [(i * k + j, (i + 1) * k + j, (i + 1) * k + j + 1, i * k + j + 1) for i in range(m) for j in range(k - 1)]
                self.poly(vs, fs, key_, (0.86, 0.84, 0.8) if cap == "thatch" else (1, 1, 1), [[(uv(i, j)[1], uv(i, j)[0]), (uv(i + 1, j)[1], uv(i + 1, j)[0]), (uv(i + 1, j + 1)[1], uv(i + 1, j + 1)[0]), (uv(i, j + 1)[1], uv(i, j + 1)[0])] for i in range(m) for j in range(k - 1)], smooth=True)
                for i in (0, m):
                    e = vs[i * k:(i + 1) * k]
                    self.poly(e, [tuple(range(k)) if i == 0 else tuple(range(k))[::-1]], key_, (0.7, 0.68, 0.62) if cap == "thatch" else (1, 1, 1))
                if cap == "thatch":                                     # hazel rods crossed over it
                    for sy in (-1, 1):
                        for i in range(m):
                            for a_, b_ in ((1, 3), (3, 1)):
                                j0, j1 = (4 - a_, 4 - b_) if sy < 0 else (4 + a_, 4 + b_)
                                if i % 2 == 0 and i + 2 <= m:
                                    p, q = vs[i * k + j0], vs[(i + 2) * k + j1]
                                    self.beam(p + V((0, 0, 0.012)), q + V((0, 0, 0.012)), 0.025, 0.025, "timber", 0, (0.8, 0.7, 0.55))
        if solid:
            ends = ((X0, rx0), (X1, rx1))
            pts = []
            for xe, xr in ends:
                pts += [(xe, y0 - over, surf(xe, y0 - over)), (xe, y1 + over, surf(xe, y1 + over)), (xr, ym, surf(xr, ym) + 0.05)]
                h = hips[0] if xe == X0 else hips[1]
                if 0 < h < 1:
                    pts += [(xe, ym - run * h, surf(xe, ym - run * h)), (xe, ym + run * h, surf(xe, ym + run * h))]
            self.solids.append(pts)
        if axis == "y":
            self.turn(mk, 1)
        return top, surf

    def lean(self, x0, x1, y, ylow, z, zlow, kind, side=0.2, face="front", verge="timber", **o):
        """A lean-to roof: from (y, z) at the wall down to ylow, zlow; face: which way it looks
        (x0..x1 and y, ylow as if it were the front: ylow < y)."""
        mk = self.mark()
        X0, W = x0 - side, x1 - x0 + 2 * side
        L = math.hypot(y - ylow, z - zlow)
        sag, snow = o.pop("sag", 0.0), o.pop("snow", None)
        P = lambda u, s: V((X0 + u, ylow + (y - ylow) * s / L, zlow + (z - zlow) * s / L - sag * math.sin(math.pi * u / W) * (0.4 + 0.6 * math.sin(math.pi * s / L))))
        self.cover(P, W, L, kind, **o)
        if snow is not None:
            self.cover(P, W, L, "snow", wavy=snow, thick=0.15)
        if verge:
            for x in (X0 + 0.03, X0 + W - 0.03):
                self.beam((x, ylow, zlow - 0.05), (x, y, z - 0.05), 0.06, 0.16, verge)
        n = max(1, round((x1 - x0) / 0.65))
        for i in range(n + 1):
            x = x0 + (x1 - x0) * i / n
            self.beam((x, ylow + 0.08, zlow - 0.1 + 0.08 * (z - zlow) / (y - ylow)), (x, y, z - 0.12), 0.09, 0.11)
        self.solids.append([(x, *q) for x in (X0, X0 + W) for q in ((ylow, zlow), (y, z), (y, zlow))])
        self.turn(mk, {"front": 0, "right": 1, "back": 2, "left": 3}[face])

    def spire(self, cx, cy, r, z, h, kind, n=4, flare=0.0, turn=None, finial="iron", over=0.0, solid=True, **o):
        """A pointed roof of n sides; r: to the middle of a side."""
        turn = math.pi / n if turn is None else turn
        R0 = r / math.cos(math.pi / n)
        zz = lambda k: z + h * k - flare * 4 * k * (1 - k)
        for i in range(n):
            a, b = -math.pi / 2 - math.pi / n + math.tau * i / n, -math.pi / 2 + math.pi / n + math.tau * i / n
            A, B = V((cx + R0 * math.cos(a), cy + R0 * math.sin(a), 0)), V((cx + R0 * math.cos(b), cy + R0 * math.sin(b), 0))
            w, L = (B - A).length, math.hypot(r, h)
            C = V((cx, cy, 0))
            M = (A + B) / 2
            ax = (B - A) / w
            def P(u, s, M=M, ax=ax, w=w, L=L):
                p = M.lerp(C, s / L) + ax * (u - w / 2)
                p.z = zz(s / L)
                return p
            self.cover(P, w, L, kind, lambda s, w=w, L=L: (w / 2 * s / L, w - w / 2 * s / L), **{**({"ends": (False, False)} if kind in ("thatch", "snow", "turf") else {}), **o})
            if kind not in ("thatch", "snow", "turf") and n < 12:
                m = 5 if flare else 1
                pts = [A.lerp(C, k / m) for k in range(m + 1)]
                for k, p in enumerate(pts):
                    p.z = zz(k / m) + 0.04
                self.slab(pts, 0.1, 0.07, "slate" if kind == "slate" else "timber", 5, (0.75, 0.75, 0.75))
        if finial == "iron":
            self.lathe((cx, cy, z + h - 0.12), [(0.12, 0), (0.05, 0.14), (0.04, 0.3), (0.1, 0.38), (0.1, 0.44), (0.035, 0.52), (0.02, 0.8), (0.001, 1.25)], "iron", 8)
        if solid:
            self.solids.append([(cx + r * math.cos(math.tau * i / 8), cy + r * math.sin(math.tau * i / 8), z) for i in range(8)] + [(cx, cy, z + h)])

    def cone(self, cx, cy, r, z, h, kind="thatch", thick=0.32, n=36, flare=0.0, key=None):
        """A round thatched (or snowed) roof."""
        mk = self.mark()
        L = math.hypot(r, h)
        c, d = r / L, h / L
        pr = [(r - 0.25, z - 0.02 + 0.25 * h / r), (r, z)] + [(r + d * thick * a, z + c * thick * a - 0.02) for a in (0.5, 0.9)] + [(r * (1 - 0.03) + d * thick, z + h * 0.03 + c * thick)]
        pr += [(max(0.02, r * (1 - k / 9) + d * thick * (1 - k / 9)), z + h * k / 9 + c * thick - flare * 4 * (k / 9) * (1 - k / 9)) for k in range(1, 10)]
        self.lathe((cx, cy, 0), pr, kind, n)
        ph = [R(0, 6.28) for _ in range(3)]
        def fn(p):
            a = math.atan2(p.y - cy, p.x - cx)
            return p + V((0, 0, 0.05 * math.sin(a * 5 + ph[0]) + 0.04 * math.sin(a * 9 + p.z * 3 + ph[1])))
        self.bend(mk, fn)
        if kind == "thatch":
            for i in range(int(math.tau * r * 26)):
                a = R(0, math.tau)
                e, t = V((math.cos(a), math.sin(a), 0)), V((-math.sin(a), math.cos(a), 0))
                q = V((cx, cy, z)) + e * (r + d * thick * R(0.1, 0.8)) + V((0, 0, c * thick * R(0, 0.7) + 0.05 * math.sin(a * 5 + ph[0]) - 0.02))
                dn = V((e.x * c, e.y * c, -d))
                ln, w, k = R(0.06, 0.17), R(0.012, 0.03), R(0.55, 1.05)
                self.poly([q - t * w, q + t * w, q + dn * ln + t * R(-0.03, 0.03)], [(0, 1, 2)], "straw", (k, k * 0.95, k * 0.85), normal=e)
        self.solids.append([(cx + r * math.cos(math.tau * i / 10), cy + r * math.sin(math.tau * i / 10), z) for i in range(10)] + [(cx, cy, z + h + 0.3)])

    # --- walls of wood -------------------------------------------------------------------------------
    def frame(self, W, z0, z1, holes=(), posts=None, brace="x", w=0.17, o=0.025, key="timber", gap=1.25, mid=True, skew=0.0):
        """Half-timbering on a wall: sill, plate, posts (beside each opening, at the ends, and not
        more than `gap` apart), rails and braces ("k": one slanting, "x": crossed, "v", "": none)."""
        ln = W.len
        def bar(u0, za, u1, zb, ww=w, oo=o):
            j = lambda: R(-skew, skew)
            a, b = W.at(u0 + j(), oo, za), W.at(u1 + j(), oo, zb)
            up = abs(u1 - u0) < 0.02 and not skew
            c = R(0.85, 1.1)
            if up and abs(W.d.x) > 0.5:
                self.beam(a, b, ww, 0.13, key, 0, (c, c, c))
            else:
                self.beam(a, b, 0.13, ww, key, 0, (c, c, c))
        us = [w / 2, ln - w / 2]
        hs = sorted((h for h in holes if h.z < z1 and h.z + h.h > z0), key=lambda h: h.u)
        for h in hs:
            us += [h.u - h.w / 2 - w / 2, h.u + h.w / 2 + w / 2]
        us = sorted(posts if posts is not None else us)
        full = [us[0]]
        for u in us[1:]:
            if u - full[-1] < w * 0.8:
                if u != us[-1]:
                    continue
                full.pop()
                full.append(u)
                continue
            inside = any(h.u - h.w / 2 < (u + full[-1]) / 2 < h.u + h.w / 2 for h in hs)
            n = 1 if inside or posts is not None else max(1, math.ceil((u - full[-1]) / gap))
            full += [full[-1] + (u - full[-1]) * i / n for i in range(1, n)] + [u]
        bar(0, z0 + w / 2, ln, z0 + w / 2, w * 1.1, o + 0.012)
        bar(0, z1 - w / 2, ln, z1 - w / 2, w * 1.1, o + 0.012)
        for u in full:
            bar(u, z0, u, z1)
        zm = z0 + (z1 - z0) * 0.5
        left = True
        for a, b in zip(full, full[1:]):
            h = next((h for h in hs if h.u - h.w / 2 < (a + b) / 2 < h.u + h.w / 2), None)
            a, b = a + w / 2, b - w / 2
            if h:
                if h.z > z0 + 0.3:
                    bar(a, h.z - w * 0.4, b, h.z - w * 0.4)
                    if h.z - z0 > 0.75 and brace:
                        bar(a, z0 + w, b, h.z - w, w * 0.7, o - 0.01)
                if h.z + h.h < z1 - 0.3:
                    bar(a, h.z + h.h + w * 0.4, b, h.z + h.h + w * 0.4)
                continue
            if mid:
                bar(a, zm, b, zm, w * 0.85)
            if brace and b - a > 0.45:
                if brace == "k":
                    bar(*((a, z0 + w, b, z1 - w) if left else (b, z0 + w, a, z1 - w)), w * 0.85, o - 0.01)
                elif brace == "x":
                    lo = zm if mid else z0
                    bar(a, z0 + w, b, zm - w * 0.4, w * 0.75, o - 0.01)
                    bar(b, z0 + w, a, zm - w * 0.4, w * 0.75, o - 0.018)
                elif brace == "v":
                    bar(a, z1 - w, (a + b) / 2, zm, w * 0.75, o - 0.01)
                    bar(b, z1 - w, (a + b) / 2, zm, w * 0.75, o - 0.01)
                left = not left
        return full

    def gable_frame(self, x, y0, y1, z, surf, out=1, holes=(), key="timber", w=0.15, axis="x", posts=5, drop=0.12, rail=True):
        """Timbers on a gable wall under surf(x, y) (roof()'s, in the roof's own axes)."""
        mk = self.mark()
        ym = (y0 + y1) / 2
        o = x + out * 0.03
        def bar(ya, za, yb, zb, ww=w):
            c = R(0.85, 1.1)
            self.beam((o, ya, za), (o, yb, zb), 0.12, ww, key, 0, (c, c, c))
        bar(y0, z + w / 2, y1, z + w / 2, w * 1.2)
        cut = [h for h in holes]
        for i in range(1, posts + 1):
            y = y0 + (y1 - y0) * i / (posts + 1)
            zt = surf(x, y) - drop
            for h in cut:
                hy = (y1 - h.u) if out < 0 else (y0 + h.u)
                if abs(y - hy) < h.w / 2 + w / 2:
                    bar(y, z + w, y, h.z - 0.05)
                    y = None
                    break
            if y is not None and zt - z > 0.3:
                bar(y, z + w, y, zt)
        for h in cut:
            hy = (y1 - h.u) if out < 0 else (y0 + h.u)
            for s in (-1, 1):
                y = hy + s * (h.w / 2 + w / 2)
                bar(y, z + w, y, surf(x, y) - drop)
            bar(hy - h.w / 2, h.z - w * 0.4, hy + h.w / 2, h.z - w * 0.4)
            bar(hy - h.w / 2, h.z + h.h + w * 0.4, hy + h.w / 2, h.z + h.h + w * 0.4)
        top = surf(x, ym)
        if rail:
            for f in (0.36, 0.68):
                zz = z + (top - z) * f
                if any(h.z - 0.1 < zz < h.z + h.h + 0.1 for h in cut):
                    continue
                e = y0
                while surf(x, e) - drop < zz and e < ym:
                    e += 0.03
                bar(e, zz, y0 + y1 - e, zz)
        n = 8
        for s in (0, 1):                                              # along the roof's edge
            q = [(y0 + (ym - y0) * i / n) if s == 0 else (y1 - (y1 - ym) * i / n) for i in range(n + 1)]
            for a, b in zip(q, q[1:]):
                za, zb = surf(x, a) - drop, surf(x, b) - drop
                if zb > z + w:
                    bar(a, max(za, z + w * 0.5), b, zb)
        if axis == "y":
            self.turn(mk, 1)

    def _free(self, lo, hi, z, holes, m=0.0):
        """The stretches of lo..hi at the height z that no opening takes."""
        out, a = [], lo
        for h in sorted(holes, key=lambda h: h.u):
            if h.z - m < z < h.z + h.h + m:
                if h.u - h.w / 2 - m > a:
                    out.append((a, h.u - h.w / 2 - m))
                a = max(a, h.u + h.w / 2 + m)
        if hi > a:
            out.append((a, hi))
        return out

    def logs(self, x0, y0, x1, y1, z0, z1, front=(), back=(), left=(), right=(), d=0.3, ext=0.34, key="log", daub="mud", n=8, base=None, deep=0.3):
        """A log house's walls: logs laid crosswise at the corners, their ends standing out."""
        i = d * 0.32
        W = self.body(x0 + i, y0 + i, x1 - i, y1 - i, z0, z1, daub, front=[self._in(h, -i) for h in front], back=[self._in(h, -i) for h in back], left=[self._in(h, -i) for h in left], right=[self._in(h, -i) for h in right], base=base)
        m = max(1, round((z1 - z0) / d))
        dd = (z1 - z0) / m
        for name, a, dr, ln, hs, odd in (("front", V((x0, y0, 0)), V((1, 0, 0)), x1 - x0, front, 0), ("back", V((x1, y1, 0)), V((-1, 0, 0)), x1 - x0, back, 0),
                                    ("right", V((x1, y0, 0)), V((0, 1, 0)), y1 - y0, right, 1), ("left", V((x0, y1, 0)), V((0, -1, 0)), y1 - y0, left, 1)):
            inn = V((-dr.y, dr.x, 0)) * (d * 0.5)
            for k in range(m + (0 if odd else 1)):
                z = z0 + dd * (k + (0.5 if odd else 0.0))
                if z > z1 - dd * 0.2 and not odd and False:
                    continue
                for u0, u1 in self._free(-ext * R(0.8, 1.15), ln + ext * R(0.8, 1.15), z, hs, 0.02):
                    if u1 - u0 < 0.05:
                        continue
                    c, r = R(0.78, 1.1), d * R(0.96, 1.12)
                    self.beam(a + dr * u0 + inn + V((0, 0, z)), a + dr * u1 + inn + V((0, 0, z + R(-0.01, 0.01))), r, r, key, n, (c, c * R(0.96, 1.02), c * R(0.9, 1.0)))
        self.solids.pop()
        self.solid((x0, y0, -DEEP), (x1, y1, z1))
        return W

    def _in(self, h, du):
        import copy
        h = copy.copy(h)
        h.u += du
        return h

    def clad(self, W, z0, z1, holes=(), up=False, step=0.2, key="board", o=0.0, miss=0.0, rag=0.0, tone=(0.72, 1.08), col=(1, 1, 1), u0=0.0, u1=None):
        """Boards on a wall: lapped, lying (or `up`right with battens); z1: a height or a function of u."""
        u1 = W.len if u1 is None else u1
        top = z1 if callable(z1) else (lambda u: z1)
        hi = max(top(u0 + (u1 - u0) * i / 24) for i in range(25))
        t = TILE[key]
        if up:
            n = max(1, round((u1 - u0) / step))
            for i in range(n):
                a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
                m = (a + b) / 2
                if random.random() < miss:
                    continue
                stops = [z0, min(top(a + 0.01), top(b - 0.01))]
                parts = [(stops[0], stops[1])]
                for h in holes:
                    if h.u - h.w / 2 - 0.02 < m < h.u + h.w / 2 + 0.02:
                        parts = [q for p in parts for q in ((p[0], min(p[1], h.z)), (max(p[0], h.z + h.h), p[1])) if q[1] - q[0] > 0.05]
                for p, q in parts:
                    c = R(*tone)
                    cc = tuple(x * c for x in col)
                    e = R(-rag, rag)
                    th = 0.02 + 0.012 * (i % 2) + o
                    ou, ov = random.random(), random.random()
                    L = q - p
                    P = [W.at(a + 0.005, th, p - abs(e) * (p == z0)), W.at(b - 0.005, th, p + e), W.at(b - 0.005 + e * 0.3, th, q), W.at(a + 0.005 + e * 0.3, th, q)]
                    self.poly(P, [(0, 1, 2, 3)], key, cc, [[(ou, ov), (ou + (b - a) / t, ov), (ou + (b - a) / t, ov + L / t), (ou, ov + L / t)]])
                    B = [W.at(a + 0.005, 0, p), W.at(b - 0.005, 0, p), W.at(b - 0.005, 0, q), W.at(a + 0.005, 0, q)]
                    self.poly(P + B, [(3, 7, 4, 0), (1, 5, 6, 2), (0, 4, 5, 1)], key, tuple(x * 0.55 for x in cc))
            return
        m = max(1, round((hi - z0) / step))
        for k in range(m):
            za, zb = z0 + (hi - z0) * k / m, z0 + (hi - z0) * (k + 1) / m
            lo, up_ = u0, u1
            if callable(z1):                                           # under a gable: as far as it reaches at this height
                us = [u0 + (u1 - u0) * i / 60 for i in range(61) if top(u0 + (u1 - u0) * i / 60) > zb - 0.02]
                if not us:
                    continue
                lo, up_ = us[0], us[-1]
            for a, b in self._free(lo, up_, (za + zb) / 2, holes):
                x = a
                while x < b - 0.02:
                    e = min(b, x + R(1.6, 3.6)) if b - x > 2.2 else b
                    if random.random() >= miss:
                        c = R(*tone)
                        cc = tuple(q * c for q in col)
                        d0, d1 = R(-rag, rag), R(-rag, rag)
                        ou, ov = random.random(), random.random()
                        P = [W.at(x + 0.004, 0.045 + o, za - 0.02 + d0), W.at(e - 0.004, 0.045 + o, za - 0.02 + d1), W.at(e - 0.004, 0.012 + o, zb + d1), W.at(x + 0.004, 0.012 + o, zb + d0)]
                        self.poly(P, [(0, 1, 2, 3)], key, cc, [[(ou, ov), (ou, ov + (e - x) / t), (ou + step / t, ov + (e - x) / t), (ou + step / t, ov)]])
                        B = [W.at(x + 0.004, 0, za + d0), W.at(e - 0.004, 0, za + d1), W.at(e - 0.004, 0, zb + d1), W.at(x + 0.004, 0, zb + d0)]
                        self.poly(P + B, [(0, 4, 5, 1), (0, 3, 7, 4), (1, 5, 6, 2)], key, tuple(q * 0.5 for q in cc))
                    x = e

    # --- the south ------------------------------------------------------------------------------------
    def parapet(self, x0, y0, x1, y1, z, h, t, key, gaps=(), solid=True):
        """A low wall round a flat roof, seen from both sides."""
        for n, a, b in (("front", (x0, y0), (x1, y0)), ("right", (x1, y0), (x1, y1)), ("back", (x1, y1), (x0, y1)), ("left", (x0, y1), (x0, y0))):
            if n in gaps:
                continue
            self.wall(a, b, z, z + h, key, (), t, both=True)
            if solid:
                xs, ys = sorted((a[0], b[0])), sorted((a[1], b[1]))
                dx, dy = (0, t) if n == "front" else (0, -t) if n == "back" else (t, 0) if n == "left" else (-t, 0)
                self.solid((min(xs[0], xs[0] + dx), min(ys[0], ys[0] + dy), z - 0.3), (max(xs[1], xs[1] + dx), max(ys[1], ys[1] + dy), z + h))

    def merlons(self, x0, y0, x1, y1, z, w=0.5, h=0.5, t=0.25, key="mud", kind="step", gaps=()):
        for n, a, b, dr in (("front", V((x0, y0, z)), V((x1, y0, z)), 0), ("right", V((x1, y0, z)), V((x1, y1, z)), 1), ("back", V((x1, y1, z)), V((x0, y1, z)), 2), ("left", V((x0, y1, z)), V((x0, y0, z)), 3)):
            if n in gaps:
                continue
            d = (b - a).normalized()
            inn = V((-d.y, d.x, 0)) * t
            L = (b - a).length
            m = max(1, round((L + w * 0.75) / (w * 1.75)))
            g = (L - m * w) / max(1, m - 1)
            shape = {"step": [(0, 0), (1, 0), (1, 0.45), (0.75, 0.45), (0.75, 0.75), (0.6, 0.75), (0.6, 1), (0.4, 1), (0.4, 0.75), (0.25, 0.75), (0.25, 0.45), (0, 0.45)],
                     "point": [(0, 0), (1, 0), (1, 0.45), (0.92, 0.65), (0.5, 1), (0.08, 0.65), (0, 0.45)],
                     "round": [(0, 0), (1, 0), (1, 0.6), (0.9, 0.82), (0.7, 0.96), (0.5, 1), (0.3, 0.96), (0.1, 0.82), (0, 0.6)]}[kind]
            for i in range(m):
                o = a + d * i * (w + g)
                f = [o + d * u * w + V((0, 0, v * h)) for u, v in shape]
                k = len(f)
                self.poly(f + [p + inn for p in f], [tuple(range(k)), tuple(range(k, 2 * k))[::-1]] + [((j + 1) % k, j, k + j, k + (j + 1) % k) for j in range(1, k)], key)

    def dome(self, at, r, h, key="white", n=32, kind="round", col=(1, 1, 1), ribs=0):
        """kind: round, point (a little pointed), onion."""
        if kind == "onion":
            p = [(0.86, 0), (0.97, 0.12), (1.0, 0.24), (0.95, 0.38), (0.82, 0.52), (0.62, 0.66), (0.4, 0.78), (0.2, 0.88), (0.07, 0.96), (0.001, 1.0)]
        elif kind == "point":
            p = [(math.cos(math.pi / 2 * i / 12) ** 0.9, math.sin(math.pi / 2 * i / 12) ** 1.12) for i in range(12)] + [(0.001, 1.0)]
        else:
            p = [(math.cos(math.pi / 2 * i / 12), math.sin(math.pi / 2 * i / 12)) for i in range(12)] + [(0.001, 1.0)]
        mk = self.mark()
        self.lathe(at, [(a * r, b * h) for a, b in p], key, n if not ribs else ribs * 4, col)
        if ribs:
            at = V(at)
            def fn(q):
                d = q - at
                a = math.atan2(d.y, d.x)
                k = 1 + 0.055 * abs(math.sin(a * ribs / 2)) * (1 - max(0, d.z / h) ** 3)
                return V((at.x + d.x * k, at.y + d.y * k, q.z))
            self.bend(mk, fn)
        self.solids.append([(at[0] + r * f * math.cos(math.tau * i / 10), at[1] + r * f * math.sin(math.tau * i / 10), at[2] + z * h) for i in range(10) for f, z in ((1, 0), (0.82, 0.55), (0.25, 0.97))])

    def vigas(self, x0, x1, y, z, n, out=0.35, d=0.15, key="timber", s=-1, along_x=True):
        """Roof beams' ends standing out of a wall."""
        for i in range(n):
            x = x0 + (x1 - x0) * (i + 0.5) / n + R(-0.03, 0.03)
            a, b = (x, y - s * 0.05, z), (x, y + s * (out + R(-0.06, 0.06)), z - 0.01)
            if not along_x:
                a, b = (a[1], a[0], a[2]), (b[1], b[0], b[2])
            c = R(0.75, 1.05)
            self.beam(a, b, d, d, key, 8, (c, c, c))

    def lattice(self, W, u, z, w, h, out=0.45, key="timber", roof=True):
        """A bay of turned lattice on brackets before a window."""
        a, b = u - w / 2, u + w / 2
        W.box(a, b, 0, out, z - 0.1, z, key)
        W.box(a - 0.04, b + 0.04, 0, out + 0.04, z + h, z + h + 0.08, key)
        W.box(a + 0.03, b - 0.03, 0.02, out - 0.05, z, z + h, "dark")
        for x, y in ((a + 0.035, out - 0.035), (b - 0.035, out - 0.035), (a + 0.035, 0.03), (b - 0.035, 0.03)):
            self.beam(W.at(x, y, z), W.at(x, y, z + h), 0.07, 0.07, key)
        for zz in (z + 0.03, z + h * 0.42, z + h - 0.03):
            W.box(a, b, out - 0.06, out, zz - 0.03, zz + 0.03, key)
            for x in (a, b - 0.06):
                W.box(x, x + 0.06, 0, out, zz - 0.03, zz + 0.03, key)
        n, m = max(3, round(w / 0.1)), max(4, round(h / 0.1))
        for i in range(1, n):
            x = a + w * i / n
            self.beam(W.at(x, out - 0.02, z), W.at(x, out - 0.02, z + h), 0.025, 0.025, key)
        for i in range(1, m):
            zz = z + h * i / m
            self.beam(W.at(a, out - 0.02, zz), W.at(b, out - 0.02, zz), 0.022, 0.022, key)
            for x in (a + 0.02, b - 0.02):
                self.beam(W.at(x, 0, zz), W.at(x, out, zz), 0.022, 0.022, key)
        for x in (a + 0.12, b - 0.12):
            for j, (e, dz) in enumerate(((0.8, 0.1), (0.5, 0.24), (0.25, 0.38))):
                W.box(x - 0.05, x + 0.05, 0, out * e, z - 0.1 - dz, z - 0.1 - dz + 0.15, key)
        if roof:
            p = [W.at(a - 0.06, 0, z + h + 0.4), W.at(b + 0.06, 0, z + h + 0.4), W.at(b + 0.06, out + 0.1, z + h + 0.08), W.at(a - 0.06, out + 0.1, z + h + 0.08), W.at(a - 0.06, 0, z + h + 0.08), W.at(b + 0.06, 0, z + h + 0.08)]
            self.poly(p, [(0, 3, 2, 1), (0, 4, 3), (1, 2, 5)], key, (0.85, 0.85, 0.85))

    def cavetto(self, x0, y0, x1, y1, z, h=0.55, out=0.38, key="ashlar", cols=None, top=0.14, roll=True):
        """An Egyptian cornice round a flat roof: a round moulding, a hollow curve out, a flat band.
        cols: painted leaves in turn along the hollow."""
        prof = [(0.0, 0.0), (0.015, 0.3), (0.12, 0.6), (0.4, 0.85), (1.0, 1.0)]
        c = [V((x0, y0, 0)), V((x1, y0, 0)), V((x1, y1, 0)), V((x0, y1, 0))]
        dg = [V((-1, -1, 0)), V((1, -1, 0)), V((1, 1, 0)), V((-1, 1, 0))]
        for i in range(4):
            a, b, da, db = c[i], c[(i + 1) % 4], dg[i], dg[(i + 1) % 4]
            n = max(2, round((b - a).length / 0.24))
            for (o0, h0), (o1, h1) in zip(prof, prof[1:]):
                for k in range(n):
                    q = lambda f, o, hh: (a + da * o * out).lerp(b + db * o * out, f) + V((0, 0, z + hh * h))
                    col = cols[k % len(cols)] if cols else (1, 1, 1)
                    self.poly([q(k / n, o0, h0), q((k + 1) / n, o0, h0), q((k + 1) / n, o1, h1), q(k / n, o1, h1)], [(0, 1, 2, 3)], "white" if cols else key, col)
            if roll:
                self.beam(a + V((0, 0, z)), b + V((0, 0, z)), 0.16, 0.16, "white" if cols else key, 8, (0.95, 0.85, 0.62) if cols else (1, 1, 1))
        self.box((x0 - out, y0 - out, z + h), (x1 + out, y1 + out, z + h + top), key)

    def column(self, x, y, z0, z1, r, kind="papyrus", key="white", cols=None, n=20):
        """papyrus: a bundle's shaft swelling at its foot, an open bell on top; bud: a closed one;
        plain: a round pillar on a disc with a square block."""
        h = z1 - z0
        A = [rgb(1.0, 0.94, 0.80), rgb(0.72, 0.28, 0.17), rgb(0.20, 0.45, 0.60), rgb(0.30, 0.50, 0.32), rgb(0.90, 0.68, 0.30)]
        self.lathe((x, y, z0), [(0.001, 0.16), (r * 1.45, 0.16), (r * 1.5, 0.1), (r * 1.5, 0.0)][::-1], key, n, A[0], smooth=False)
        cap = min(1.0, h * 0.24)
        s = z0 + 0.16
        t = z1 - 0.2 - cap
        self.lathe((x, y, 0), [(r * 0.82, s), (r * 1.0, s + 0.3), (r * 1.02, s + 0.7), (r * 0.97, s + (t - s) * 0.5), (r * 0.84, t - 0.35)], key, n, A[0])
        for i in range(5):                                             # bands under the capital
            self.lathe((x, y, 0), [(r * 0.86, t - 0.35 + 0.07 * i), (r * 0.9, t - 0.35 + 0.07 * i + 0.012), (r * 0.9, t - 0.35 + 0.07 * i + 0.058), (r * 0.86, t - 0.35 + 0.07 * (i + 1))], key, n, A[1 + i % 4] if cols else A[0])
        if kind == "bud":
            pr = [(0.86, 0), (1.18, 0.1), (1.3, 0.25), (1.2, 0.55), (1.0, 0.85), (0.92, 1.0)]
        elif kind == "plain":
            pr = [(0.86, 0), (0.88, 0.7), (1.15, 0.8), (1.25, 1.0)]
        else:
            pr = [(0.86, 0), (0.88, 0.25), (0.98, 0.5), (1.25, 0.75), (1.7, 0.94), (1.75, 1.0), (0.8, 1.0)]
        m = 16
        for i in range(m):
            a0, a1 = math.tau * i / m, math.tau * (i + 1) / m
            self.lathe((x, y, t), [(a * r, b * cap) for a, b in pr], key, 2, (A[3 if i % 2 else 2] if cols else A[0]), a0, a1)
        self.box((x - r * 0.85, y - r * 0.85, z1 - 0.2), (x + r * 0.85, y + r * 0.85, z1), key, A[0])
        self.solid((x - r * 0.9, y - r * 0.9, z0 - 0.5), (x + r * 0.9, y + r * 0.9, z1))

    def band(self, W, z, h, cols, key="white", step=0.24, u0=0.0, u1=None, o=0.012):
        """Painted blocks in turn along a wall."""
        u1 = W.len if u1 is None else u1
        n = max(1, round((u1 - u0) / step))
        for i in range(n):
            a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
            self.poly([W.at(a, o, z), W.at(b, o, z), W.at(b, o, z + h), W.at(a, o, z + h)], [(0, 1, 2, 3)], key, cols[i % len(cols)])

    def sheet(self, a, b, c, d, sag=0.3, key="cloth", cols=((1, 1, 1),), n=10):
        """A cloth stretched between four corners (a-b its one edge, d-c the other), hanging through."""
        a, b, c, d = V(a), V(b), V(c), V(d)
        P = lambda u, v: a.lerp(b, u).lerp(d.lerp(c, u), v) - V((0, 0, sag * 16 * u * (1 - u) * v * (1 - v) * 0.5 + sag * 2 * (u * (1 - u) + v * (1 - v)) * 0.5))
        for i in range(n):
            vs = [P((i + e) / n, j / 8) for j in range(9) for e in (0, 1)]
            self.poly(vs, [(2 * j, 2 * j + 1, 2 * j + 3, 2 * j + 2) for j in range(8)], key, cols[i % len(cols)], smooth=True)

    # --- small things --------------------------------------------------------------------------------
    def barrel(self, at, r=0.3, h=0.8, lying=False):
        mk = self.mark()
        self.lathe((0, 0, 0), [(r * 0.8, 0), (r * 0.93, h * 0.2), (r, h * 0.5), (r * 0.93, h * 0.8), (r * 0.8, h), (r * 0.74, h), (r * 0.74, h - 0.04), (0.001, h - 0.04)], "timber", 14)
        for z in (0.1, 0.3, 0.7, 0.9):
            rr = r * (1 - 0.2 * (abs(z - 0.5) * 2) ** 2) + 0.008
            self.lathe((0, 0, 0), [(rr - 0.02, h * z - 0.03), (rr, h * z - 0.025), (rr, h * z + 0.025), (rr - 0.02, h * z + 0.03)], "iron", 14)
        if lying:
            self.bend(mk, lambda p: V((p.x, -p.z + h / 2, p.y + r)))
        at = V(at)
        self.bend(mk, lambda p: p + at)
        self.solid((at.x - r * 0.8, at.y - r * 0.8, at.z), (at.x + r * 0.8, at.y + r * 0.8, at.z + (2 * r if lying else h)))

    def crate(self, x, y, z, s, a=0.0):
        mk = self.mark()
        self.box((-s / 2 + 0.03, -s / 2 + 0.03, 0.02), (s / 2 - 0.03, s / 2 - 0.03, s - 0.02), "board")
        for u in (-1, 1):
            for v in (-1, 1):
                self.box((u * s / 2 - 0.035, v * s / 2 - 0.035, 0), (u * s / 2 + 0.035, v * s / 2 + 0.035, s), "timber")
                self.box((-s / 2, v * s / 2 - 0.03, (u + 1) / 2 * (s - 0.07)), (s / 2, v * s / 2 + 0.03, (u + 1) / 2 * (s - 0.07) + 0.07), "timber")
                self.box((v * s / 2 - 0.03, -s / 2, (u + 1) / 2 * (s - 0.07)), (v * s / 2 + 0.03, s / 2, (u + 1) / 2 * (s - 0.07) + 0.07), "timber")
        self.bend(mk, lambda p: V((x + p.x * math.cos(a) - p.y * math.sin(a), y + p.x * math.sin(a) + p.y * math.cos(a), z + p.z)))
        self.solid((x - s / 2, y - s / 2, z), (x + s / 2, y + s / 2, z + s))

    def woodpile(self, x0, x1, y, z=0.0, rows=5, d=0.17, dep=0.45, axis_y=True):
        for k in range(rows):
            n = int((x1 - x0) / d) - k % 2
            for i in range(n):
                x = x0 + d * (i + 0.5 + 0.5 * (k % 2))
                c = R(0.75, 1.2)
                a, b = V((x, y - dep / 2 + R(-0.03, 0.03), z + d * (k + 0.5) * 0.88)), V((x, y + dep / 2, z + d * (k + 0.5) * 0.88))
                if not axis_y:
                    a, b = V((a.y, a.x, a.z)), V((b.y, b.x, b.z))
                self.beam(a, b, d, d, "log", 7, (c, c, c))
        lo, hi = ((x0, y - dep / 2, z), (x1, y + dep / 2, z + rows * d * 0.88))
        if not axis_y:
            lo, hi = (lo[1], lo[0], lo[2]), (hi[1], hi[0], hi[2])
        self.solid(lo, hi)

    def flowerbox(self, W, u, z, w, flower=0.5, plant=True):
        W.box(u - w / 2, u + w / 2, 0.03, 0.27, z - 0.24, z - 0.02, "timber")
        if plant:
            c = W.at(u, 0.16, z + 0.02)
            s = (w * 0.5, 0.13, 0.15) if abs(W.d.x) > 0.5 else (0.13, w * 0.5, 0.15)
            self.bush(c, s, int(110 * w), flower, 0.075)

    def stack(self, x, y, z0, z1, key="field", s=0.36, pots=2, taper=0.0, cap="stone"):
        """A chimney stack with a corbelled head and clay pots."""
        mk = self.mark()
        self.box((x - s, y - s, z0), (x + s, y + s, z1), key)
        self.batter(mk, x, y, taper, z0)
        for i, o in enumerate((0.05, 0.1)):
            self.box((x - s - o, y - s - o, z1 - 0.2 + i * 0.1), (x + s + o, y + s + o, z1 - 0.1 + i * 0.1), cap)
        for i in range(pots):
            px = x + (i - (pots - 1) / 2) * s * 0.95
            self.lathe((px, y, z1), [(0.13, 0), (0.12, 0.05), (0.1, 0.32), (0.13, 0.34), (0.13, 0.4), (0.09, 0.4), (0.085, 0.1), (0.001, 0.1)], "clay", 10)
        self.solid((x - s, y - s, z0), (x + s, y + s, z1))

    def porch(self, x0, x1, y, ylow, z, zlow, kind, posts=2, floor=0.0, brace=True, key="timber", w=0.17, side=0.2, plat="timber", rail=False, sag=0.0, **o):
        """A roof on posts before a door, with its floor."""
        self.lean(x0, x1, y, ylow, z, zlow, kind, side, sag=sag, **o)
        yb = ylow + 0.3
        zb = zlow + 0.3 * (z - zlow) / (y - ylow) - 0.2
        self.beam((x0 - 0.05, yb, zb), (x1 + 0.05, yb, zb), 0.15, 0.17, key)
        for i in range(posts):
            x = x0 + 0.1 + (x1 - x0 - 0.2) * i / max(1, posts - 1)
            self.beam((x, yb, floor - (0.0 if plat else DEEP)), (x, yb, zb), w, w, key)
            self.solid((x - w / 2, yb - w / 2, floor - 0.5), (x + w / 2, yb + w / 2, zb))
            if brace:
                for s in (-1, 1):
                    if x0 < x + s * 0.5 < x1:
                        self.beam((x, yb, zb - 0.55), (x + s * 0.5, yb, zb - 0.05), 0.09, 0.1, key)
        if plat:
            n = max(1, round((x1 - x0) / 0.24)) if plat == "timber" else 0
            for i in range(n):
                a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n
                c = R(0.75, 1.08)
                self.beam(((a + b) / 2, ylow + 0.12, floor - 0.04), ((a + b) / 2, y, floor - 0.04), b - a - 0.012, 0.08, "board", 0, (c, c, c))
            self.box((x0 + 0.05, ylow + 0.2, -DEEP), (x1 - 0.05, y, floor - 0.08), "timber" if plat == "timber" else plat, (0.6, 0.6, 0.6) if plat == "timber" else (1, 1, 1))
            self.solid((x0, ylow + 0.12, -DEEP), (x1, y, floor))
        return yb, zb

    def stoop(self, x0, x1, y, n=4, key="stone", rise=0.17, run=0.32, land=0.4, sides=False):
        self.steps(x0, x1, y, n, key, run, rise, land, sides)

    def bone(self, a, b, r, col=(1, 1, 1), n=7):
        a, b = V(a), V(b)
        d = (b - a).normalized()
        self.beam(a, a.lerp(b, 0.5), r * 2, r * 2, "bone", n, col, r * 1.5)
        self.beam(a.lerp(b, 0.5), b, r * 1.5, r * 1.5, "bone", n, col, r * 2)
        s = d.orthogonal().normalized()
        for p in (a, b):
            for k in (-1, 1):
                self.ball(p + s * k * r * 0.8, r * 1.35, "bone", col, 7, 5)

    def ball(self, c, r, key, col=(1, 1, 1), n=10, m=6, sq=(1, 1, 1)):
        c = V(c)
        mk = self.mark()
        self.lathe((0, 0, 0), [(max(0.001, math.sin(math.pi * i / m)) * r, -math.cos(math.pi * i / m) * r) for i in range(m + 1)], key, n, col)
        self.bend(mk, lambda p: c + V((p.x * sq[0], p.y * sq[1], p.z * sq[2])))

    def skull(self, at, s, yaw=0.0, col=(1, 1, 1), horns=0.0):
        """A skull s high, looking toward -y (turned by yaw)."""
        mk = self.mark()
        self.ball((0, 0.06, 0.62), 0.4, "bone", col, 14, 9, (0.86, 1.05, 0.95))
        self.beam((0, -0.24, 0.5), (0, -0.2, 0.16), 0.42, 0.34, "bone", 8, col, 0.32)
        self.beam((0, -0.2, 0.1), (0, -0.22, 0.0), 0.36, 0.3, "bone", 8, col, 0.28)
        for k in (-1, 1):
            self.ball((k * 0.15, -0.31, 0.56), 0.12, "dark", (1, 1, 1), 8, 6, (1, 0.6, 1))
            self.ball((k * 0.27, -0.2, 0.42), 0.09, "bone", col, 7, 5, (1, 1.4, 0.7))
            if horns:
                p = [V((k * 0.28, 0.0, 0.85)), V((k * (0.28 + 0.35 * horns), 0.0, 0.95)), V((k * (0.28 + 0.6 * horns), -0.08, 1.15)), V((k * (0.28 + 0.62 * horns), -0.16, 1.45))]
                for i, (a, b) in enumerate(zip(p, p[1:])):
                    self.beam(a, b, 0.17 - 0.05 * i, 0.17 - 0.05 * i, "bone", 7, (0.75, 0.68, 0.55), 0.12 - 0.05 * i + 0.005)
        self.poly([(-0.04, -0.43, 0.36), (0.04, -0.43, 0.36), (0, -0.44, 0.46)], [(0, 1, 2)], "dark")
        for i in range(6):
            x = -0.13 + 0.052 * i
            self.box((x - 0.021, -0.39, 0.1), (x + 0.021, -0.33, 0.2), "bone", col)
        at, c, q = V(at), math.cos(yaw), math.sin(yaw)
        self.bend(mk, lambda p: at + V((p.x * c - p.y * q, p.x * q + p.y * c, p.z)) * s)

    def shroom(self, at, h, r, col=(1, 1, 1), shelf=False):
        self.lathe(at, [(h * 0.12, 0), (h * 0.08, h * 0.5), (h * 0.09, h * 0.85)], "bone", 7, (0.85, 0.9, 0.7))
        self.lathe(V(at) + V((0, 0, h * 0.75)), [(h * 0.05, 0.06 * r), (r, 0.0), (r * 0.95, r * 0.25), (r * 0.6, r * 0.55), (0.001, r * 0.68)], "fungus", 10, col)

    def shield(self, at, r, cols, out=(0, -1, 0)):
        """A round shield hung on a wall facing `out`."""
        mk = self.mark()
        n = 16
        for i in range(n):
            a0, a1 = math.tau * i / n, math.tau * (i + 1) / n
            self.poly([(0, 0, 0.07), (r * math.cos(a0), r * math.sin(a0), 0.0), (r * math.cos(a1), r * math.sin(a1), 0.0)], [(0, 1, 2)], "white", cols[(i * len(cols) * 2 // n) % len(cols)])
        self.lathe((0, 0, 0), [(r + 0.012, -0.03), (r + 0.015, 0.012), (r - 0.03, 0.03)], "iron", n)
        self.lathe((0, 0, 0.055), [(r * 0.27, 0), (r * 0.24, 0.03), (r * 0.12, 0.08), (0.001, 0.09)], "iron", 10)
        out = V(out)
        t = V((0, 0, 1)).cross(out).normalized()
        at = V(at)
        self.bend(mk, lambda p: at + t * p.x + V((0, 0, 1)) * p.y + out * (p.z + 0.04))

    def dragon(self, at, d, s=1.0, key="timber"):
        """A carved dragon's neck and head rising from a gable's top; d: the way it looks."""
        d = V(d).normalized()
        at, z = V(at), V((0, 0, 1))
        pt = lambda a, b: at + d * a * s + z * b * s
        neck = [(-0.1, -0.2), (0.12, 0.25), (0.42, 0.6), (0.6, 0.95), (0.58, 1.25), (0.7, 1.5)]
        for i, (a, b) in enumerate(zip(neck, neck[1:])):
            w = (0.38 - 0.03 * i) * s
            self.beam(pt(*a), pt(*b), 0.17 * s, w, key, 6, (1, 1, 1), 0.16 * s)
            m = pt((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)                     # the mane's points
            self.beam(m, m - d * 0.26 * s + z * 0.14 * s, 0.05 * s, 0.12 * s, key, 0, (0.9, 0.9, 0.9), 0.01)
        self.beam(pt(0.62, 1.46), pt(1.2, 1.38), 0.24 * s, 0.3 * s, key, 6, (1, 1, 1), 0.12 * s)      # skull and snout
        self.beam(pt(0.68, 1.33), pt(1.08, 1.17), 0.1 * s, 0.07 * s, key, 0, (0.9, 0.9, 0.9), 0.05 * s)
        self.beam(pt(1.16, 1.42), pt(1.26, 1.58), 0.06 * s, 0.07 * s, key, 5, (1, 1, 1), 0.02 * s)
        for a in (0.62, 0.78):
            self.beam(pt(a, 1.54), pt(a - 0.3, 1.82), 0.05 * s, 0.08 * s, key, 5, (1, 1, 1), 0.012 * s)
        for i in range(3):
            self.beam(pt(0.86 + 0.1 * i, 1.32), pt(0.87 + 0.1 * i, 1.24), 0.03 * s, 0.03 * s, "bone", 4, (1, 1, 1), 0.006)

    def drip(self, a, b, n, key="ice", ln=(0.15, 0.6), r=0.03):
        """Icicles (or slime) hanging from a line."""
        a, b = V(a), V(b)
        for i in range(n):
            p = a.lerp(b, random.random())
            l = R(*ln) * R(0.4, 1)
            self.lathe(p - V((0, 0, l)), [(0.001, 0), (r * 0.5, l * 0.5), (r * R(0.8, 1.3), l)], key, 5, smooth=True)

    def cresting(self, a, b, h=0.35):
        """Wrought iron points along a ridge."""
        a, b = V(a), V(b)
        n = max(1, round((b - a).length / 0.28))
        self.beam(a + V((0, 0, h * 0.35)), b + V((0, 0, h * 0.35)), 0.025, 0.025, "iron")
        for i in range(n + 1):
            p = a.lerp(b, i / n)
            k = 1.35 if i % 3 == 0 else 1.0
            self.lathe(p, [(0.02, 0), (0.016, h * 0.7 * k), (0.045, h * 0.78 * k), (0.001, h * 1.1 * k)], "iron", 5)

    def sign(self, x, y, z, out=0.9, kind=None):
        """A bracket out from a wall (toward -y) with a hanging board."""
        self.beam((x, y, z), (x, y - out, z), 0.05, 0.05, "iron")
        self.beam((x, y, z - 0.4), (x, y - out * 0.6, z), 0.035, 0.035, "iron")
        for s in (0.25, 0.8):
            self.beam((x, y - out * s, z), (x, y - out * s, z - 0.15), 0.02, 0.02, "iron")
        self.box((x - 0.03, y - out * 0.95, z - 0.65), (x + 0.03, y - out * 0.1, z - 0.15), "board")

    # --- out ------------------------------------------------------------------------------------
    def export(self, path):
        me = bpy.data.meshes.new("house")
        keys = []
        for f in self.fs:
            if f[1] not in keys:
                keys.append(f[1])
        me.from_pydata([tuple(v) for v in self.vs], [], [f[0] for f in self.fs])
        for k in keys:
            m = bpy.data.materials.new(k)
            m.use_backface_culling = k not in CARDS | {"cloth"}
            me.materials.append(m)
        uv = me.uv_layers.new(name="UVMap")
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        me.color_attributes.active_color = col
        me.color_attributes.render_color_index = 0
        # Smooth normals within one shape (its vertices are shared), flat ones elsewhere.
        vn = {}
        for i, f in enumerate(self.fs):
            if f[4] and f[5] is None:
                p = me.polygons[i]
                for v in f[0]:
                    vn[v] = vn.get(v, V((0, 0, 0))) + p.normal * p.area
        g = self.ground
        ground = [V((-40, -40, g)), V((40, -40, g)), V((40, 40, g)), V((-40, 40, g))]
        n0 = len(self.vs)
        hard = [f[0] for f in self.fs if f[1] not in CARDS]
        tree = BVHTree.FromPolygons(self.vs + ground, hard + [(n0, n0 + 1, n0 + 2, n0 + 3)])
        rays = []
        for i in range(24):                                           # over the half ball, by the cosine
            z = math.sqrt(1 - (i + 0.5) / 24)
            a = i * 2.399963
            rays.append(V((math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)))
        seen, normals = {}, []
        for i, f in enumerate(self.fs):
            p = me.polygons[i]
            p.material_index = keys.index(f[1])
            p.use_smooth = True
            t = TILE.get(f[1], 1.0)
            ax = max(range(3), key=lambda k: abs(p.normal[k]))
            for j, li in enumerate(p.loop_indices):
                v = f[0][j]
                c = self.vs[v]
                n = f[5] or (vn[v].normalized() if f[4] and vn[v].length > 1e-9 else p.normal.copy())
                normals.append(n)
                uv.data[li].uv = f[3][j] if f[3] else [(c.y / t, c.z / t), (c.x / t, c.z / t), (c.x / t, c.y / t)][ax]
                k = (*(round(q, 2) for q in c), *(round(q, 1) for q in n))
                if k not in seen:
                    # (a little in from the corner: right on it the ray starts inside the neighbour)
                    o = c.lerp(p.center, 0.03) + n * 0.02
                    for _ in range(3):                                # (under a trim, a band or a timber: from its outside, else
                        q = tree.ray_cast(o, n, 0.14)                 #  the dark under it runs out over the whole wall)
                        if q[0] is None:
                            break
                        o = q[0] + n * 0.02
                    s1 = n.orthogonal().normalized()
                    s2 = n.cross(s1)
                    hit = 0.0
                    for r in rays:
                        q = tree.ray_cast(o, s1 * r.x + s2 * r.y + n * r.z, 2.6)
                        if q[0] is not None:
                            hit += 1.0 - (q[3] / 2.6) ** 1.0
                    seen[k] = 1.0 - 0.78 * min(1.0, hit / len(rays) * 1.15)
                s = seen[k]
                col.data[li].color = (f[2][0] * s, f[2][1] * s * (0.985 + 0.015 * s), f[2][2] * s * (0.96 + 0.04 * s), 1)
        me.normals_split_custom_set(normals)
        ob = bpy.data.objects.new("house", me)
        bpy.context.scene.collection.objects.link(ob)
        for i, pts in enumerate(self.solids):
            bm = bmesh.new()
            for q in {tuple(round(c, 4) for c in q) for q in pts}:
                bm.verts.new(q)
            bmesh.ops.convex_hull(bm, input=bm.verts)
            sm = bpy.data.meshes.new("solid%d" % i)
            bm.to_mesh(sm)
            bm.free()
            bpy.context.scene.collection.objects.link(bpy.data.objects.new("solid%d-convcolonly" % i, sm))
        xs, ys, zs = ([v[k] for v in self.vs] for k in range(3))
        print("HOUSE", path.split("/")[-1], "tris", sum(len(f[0]) - 2 for f in self.fs), "x %.1f..%.1f y %.1f..%.1f z ..%.1f" % (min(xs), max(xs), min(ys), max(ys), max(zs)))
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True, export_vertex_color="ACTIVE")


class Frame:
    """A wall's own frame: at(u along it, o out from its face, z)."""
    def __init__(self, kit, a, d, out, ln, key):
        self.kit, self.a, self.d, self.out, self.len, self.key = kit, a, d, out, ln, key

    def at(self, u, o, z):
        p = self.a + self.d * u + self.out * o
        return V((p.x, p.y, z))

    def box(self, u0, u1, o0, o1, z0, z1, key, col=(1, 1, 1)):
        a, b = self.at(u0, o0, z0), self.at(u1, o1, z1)
        self.kit.box([min(p, q) for p, q in zip(a, b)], [max(p, q) for p, q in zip(a, b)], key, col)

    def bar(self, u0, z0, u1, z1, o, w, t, key, col=(1, 1, 1)):
        """A flat bar on the wall: w across it, t thick (out)."""
        a, b = self.at(u0, o, z0), self.at(u1, o, z1)
        upright = abs(z1 - z0) > abs(u1 - u0)
        lies_x = abs(self.d.x) > 0.5
        self.kit.beam(a, b, *((w, t) if upright and lies_x else (t, w)), key, 0, col)


class Hole:
    """An opening round u (its middle) from z, w wide and h high; arch: how high its round top is
    (None: a half circle; 0: square). kind: "open", "window", "door"."""
    def __init__(self, u, z, w, h, kind="window", arch=0.0, deep=0.24, trim=None, sill=True, shutters=False, reveal=None, paint=(1, 1, 1), bars=False, tw=0.13, pointed=False, proud=0.05, lead=False):
        self.u, self.z, self.w, self.h, self.kind, self.deep = u, z, w, h, kind, deep
        self.arch = w / 2 if arch is None else arch
        self.trim, self.sill, self.shutters, self.reveal, self.paint, self.bars, self.tw = trim, sill, shutters, reveal, paint, bars, tw
        self.pointed, self.proud, self.lead = pointed, proud, lead

    def outline(self, g=0.0):
        """From its lower left round over the top to its lower right (reversed: a hole), grown by g."""
        a, b, t = self.u - self.w / 2 - g, self.u + self.w / 2 + g, self.z + self.h
        if not self.arch:
            return [(a, self.z), (a, t + g), (b, t + g), (b, self.z)]
        s = t - self.arch
        n = 12
        if self.pointed:                                              # two arcs, each round the other's foot
            k = [math.pi / 3 * i / 6 for i in range(7)]
            f, r = (self.arch + g * 1.35) / 0.866, self.w / 2 + g
            half = [(r - 2 * r * math.cos(c), s + f * math.sin(c)) for c in k]
            return [(a, self.z)] + [(self.u + x, z) for x, z in half] + [(self.u - x, z) for x, z in half[-2::-1]] + [(b, self.z)]
        return [(a, self.z)] + [(self.u - math.cos(math.pi * i / n) * (self.w / 2 + g), s + math.sin(math.pi * i / n) * (self.arch + g)) for i in range(n + 1)] + [(b, self.z)]

    def fill(self, W):
        K, u, w, z, h = W.kit, self.u, self.w, self.z, self.h
        a, b, t = u - w / 2, u + w / 2, z + h
        if self.trim:                                                 # a band round it, a little proud
            i, o = self.outline(0.0), self.outline(self.tw)
            e = self.proud
            for k in range(len(i) - 1):
                p, q, r, s = i[k], i[k + 1], o[k + 1], o[k]
                K.poly([W.at(*(x[0], e, x[1])) for x in (p, q, r, s)], [(0, 3, 2, 1)[::-1]], self.trim)
                K.poly([W.at(s[0], e, s[1]), W.at(r[0], e, r[1]), W.at(r[0], 0, r[1]), W.at(s[0], 0, s[1])], [(3, 2, 1, 0)], self.trim)
                K.poly([W.at(p[0], e, p[1]), W.at(q[0], e, q[1]), W.at(q[0], 0, q[1]), W.at(p[0], 0, p[1])], [(0, 1, 2, 3)], self.trim)
        if self.kind == "open":
            return
        d = -self.deep
        if self.kind == "door":
            n = max(3, round(w / 0.2))
            for k in range(n):
                x = a + w * (k + 0.5) / n
                shade = R(0.88, 1.08)
                W.bar(x, z, x, t, d + 0.03, w / n - 0.008, 0.06, "paint", tuple(c * shade for c in self.paint))
            W.box(a, b, d - 0.02, d, z, t, "iron")
            for zz in (z + h * 0.18, z + h * 0.72):
                W.bar(a + 0.03, zz, b - 0.03, zz, d + 0.075, 0.07, 0.02, "iron")
            for k in range(5):
                for zz in (z + h * 0.18, z + h * 0.72):
                    c = W.at(a + w * (k + 0.5) / 5, d + 0.09, zz)
                    K.box(c - V((0.018,) * 3), c + V((0.018,) * 3), "iron")
            W.box(u - 0.012 + w * 0.32, u + 0.022 + w * 0.32, d + 0.06, d + 0.12, z + 1.0, z + 1.16, "iron")
            if self.arch:                                             # the transom, where the round top begins
                s = t - self.arch
                W.bar(a, s, b, s, d + 0.08, 0.09, 0.05, "paint", self.paint)
            W.box(a, b, d, 0.05, z - 0.05, z + 0.01, "stone")
            return
        W.box(a, b, d - 0.02, d, z, t, "glass")
        if self.lead:                                                 # small panes in lead, a lattice
            n, m = max(2, round(w / 0.2)), max(2, round(h / 0.24))
            for k in range(-m, n):
                p = [(k + j, j) for j in range(m + 1)], [(k + m - j, j) for j in range(m + 1)]
                for line in p:
                    q = [(x, y) for x, y in line if 0 <= x <= n]
                    if len(q) > 1:
                        W.kit.beam(W.at(a + w * q[0][0] / n, d + 0.012, z + h * q[0][1] / m), W.at(a + w * q[-1][0] / n, d + 0.012, z + h * q[-1][1] / m), 0.018, 0.018, "iron")
        f = 0.06
        for x in (a + f / 2, b - f / 2, u):
            W.bar(x, z, x, t, d + 0.03, f if x != u else 0.05, 0.05, "paint", self.paint)
        for zz in (z + f / 2, t - f / 2 if not self.arch else t - self.arch, z + (h - self.arch) * 0.5):
            W.bar(a, zz, b, zz, d + 0.03, f if zz != z + (h - self.arch) * 0.5 else 0.04, 0.05, "paint", self.paint)
        if self.bars:                                                 # an iron grille
            for k in range(1, 5):
                W.bar(a + w * k / 5, z, a + w * k / 5, t, -0.05, 0.025, 0.025, "iron")
            for k in range(1, 4):
                W.bar(a, z + h * k / 4, b, z + h * k / 4, -0.05, 0.025, 0.025, "iron")
        if self.sill:
            W.box(a - 0.1, b + 0.1, -0.02, 0.11, z - 0.1, z, "stone")
        if self.shutters:
            sh = h - (self.arch if self.arch else 0)
            sw = w / 2
            off = self.tw + 0.02 if self.trim else 0.03
            for x0 in (a - sw - off, b + off):
                o = 0.055 if not self.trim else 0.05
                for x in (x0 + 0.035, x0 + sw - 0.035):
                    W.bar(x, z + 0.01, x, z + sh, o, 0.07, 0.045, "paint", self.paint)
                for zz in (z + 0.05, z + sh / 2, z + sh - 0.04):
                    W.bar(x0 + 0.05, zz, x0 + sw - 0.05, zz, o, 0.08, 0.04, "paint", self.paint)
                n = round(sh / 0.095)
                for k in range(n):
                    zz = z + 0.06 + (sh - 0.1) * (k + 0.5) / n
                    p = [W.at(x0 + 0.06, o + 0.012, zz - 0.035), W.at(x0 + sw - 0.06, o + 0.012, zz - 0.035), W.at(x0 + sw - 0.06, o - 0.02, zz + 0.03), W.at(x0 + 0.06, o - 0.02, zz + 0.03)]
                    g = R(0.8, 1.0)
                    K.poly(p, [(0, 1, 2, 3)], "paint", tuple(c * g for c in self.paint))


def quoins(K, x0, y0, x1, y1, z0, z1, key="stone"):
    """Dressed stones up the corners, long and short in turn."""
    n = round((z1 - z0) / 0.36)
    h = (z1 - z0) / n
    for cx, sx in ((x0, 1), (x1, -1)):
        for cy, sy in ((y0, 1), (y1, -1)):
            for i in range(n):
                a, b = (0.46, 0.26) if i % 2 else (0.26, 0.46)
                s = R(0.9, 1.05)
                xs, ys = sorted((cx - sx * 0.035, cx + sx * a)), sorted((cy - sy * 0.035, cy + sy * b))
                K.box((xs[0], ys[0], z0 + h * i + 0.012), (xs[1], ys[1], z0 + h * (i + 1) - 0.012), key, (s, s, s))



def storey(K, x0, y0, x1, y1, z0, z1, front=(), back=(), left=(), right=(), key="wall", base=None, solid=True, sides=("front", "back", "left", "right"), **o):
    """Four walls with half-timbering (o: Kit.frame's)."""
    H = dict(front=front, back=back, left=left, right=right)
    W = K.body(x0, y0, x1, y1, z0, z1, key, base=base, solid=solid, **H)
    for n in sides:
        K.frame(W[n], z0, z1, H[n], **o)
    return W


def jetty(K, x0, y0, x1, y1, z, out, sides=("front",), d=0.17, key="timber", step=0.62):
    """Joists' ends under an upper floor that stands out by `out`; the floor's edge."""
    for s in sides:
        ax = s in ("front", "back")
        a, b = (x0, x1) if ax else (y0, y1)
        n = max(2, round((b - a) / step))
        for i in range(n + 1):
            u = a + 0.09 + (b - a - 0.18) * i / n
            e = {"front": ((u, y0 + 0.1, z), (u, y0 - out, z)), "back": ((u, y1 - 0.1, z), (u, y1 + out, z)), "left": ((x0 + 0.1, u, z), (x0 - out, u, z)), "right": ((x1 - 0.1, u, z), (x1 + out, u, z))}[s]
            c = R(0.8, 1.05)
            K.beam(*e, d, d, key, 0, (c, c, c))


def swap(K, a, b):
    """All that is of one material in another."""
    K.fs = [(f[0], b if f[1] == a else f[1], *f[2:]) for f in K.fs]


def build(houses):
    if next(iter(houses.values())).__module__ != "__main__":           # (another script takes a piece from this one)
        return
    for kind in ARGS[1:] or houses:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        random.seed(kind)
        houses[kind]().export(f"{ARGS[0]}/{kind}.glb")
