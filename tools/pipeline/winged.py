"""The clips of the winged quads (creature_rig.py style=gryphon and style=dragon, with hock=1 wings=1
tail4=1): idle, walk, run, leap, attacks, breath, hit and both deaths. The feet stand where they are
put (creature_rig.on_paws) while the body moves over them, and the wings have postures of their own:
folded along the body standing and walking, half open and beating in the gallop, flung open to strike,
fallen open on the ground in death.

A posture gives where the wing's two halves point (arm) and where their feathers or skin hang from the
arm (chord), as (outward, backward, up) for either side; blended by rotation (Wings.mix).
"""
import math

import numpy as np
from mathutils import Matrix, Quaternion, Vector

X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)

# (arm of the inner half, its chord, arm of the outer half, its chord)
POSTURES = {
    "gryphon": {
        "fold": ((0.24, 0.84, 0.26), (0.30, 0.10, -1.0), (0.02, 0.96, -0.27), (0.16, -0.10, -1.0)),
        "half": ((0.62, 0.42, 0.62), (0.15, 0.80, -0.60), (0.55, 0.80, 0.30), (0.05, 0.60, -0.80)),
        "open": ((0.80, 0.12, 0.56), (-0.05, 1.0, -0.20), (0.88, 0.22, 0.42), (-0.10, 1.0, -0.15)),
        "down": ((0.92, 0.10, -0.12), (0.0, 1.0, 0.10), (0.85, 0.25, -0.42), (0.0, 1.0, 0.0)),
        "limp": ((0.86, 0.40, -0.30), (-0.35, 0.95, -0.12), (0.78, 0.60, -0.06), (-0.55, 0.80, -0.04)),
    },
    "dragon": {
        "fold": ((0.42, 0.72, 0.52), (0.35, 0.25, -1.0), (0.10, 0.80, 0.58), (0.22, 0.62, -0.80)),
        "half": ((0.60, 0.45, 0.62), (0.15, 0.70, -0.70), (0.42, 0.42, 0.78), (0.10, 0.85, -0.40)),
        "open": ((0.76, 0.18, 0.60), (0.0, 0.85, -0.50), (0.72, -0.02, 0.68), (0.05, 0.95, -0.20)),
        "down": ((0.90, 0.20, 0.05), (0.0, 0.95, -0.25), (0.90, 0.05, -0.05), (0.0, 1.0, -0.10)),
        "limp": ((0.80, 0.45, -0.38), (-0.30, 0.95, -0.10), (0.92, 0.30, -0.16), (-0.25, 0.95, -0.05)),
    },
}


class Wings:
    def __init__(self, g, rig, kind):
        self.rig = rig
        W, names = g["SKIN"]
        dom = np.array(names)[np.argmax(W, axis=1)]
        bones = rig.data.bones
        self.q = {}
        self.arm = {}
        for side, sx in (("L", 1), ("R", -1)):
            fr = []
            for i in (1, 2):
                b = bones[f"Wing{side}{i}"]
                h, t = np.array(b.head_local), np.array(b.tail_local)
                arm = (t - h) / np.linalg.norm(t - h)
                off = g["WCO"][dom == b.name] - h
                off = off - (off @ arm)[:, None] * arm
                fr.append(self._frame(arm, off.mean(axis=0)))
                self.arm[b.name] = np.linalg.norm(t - h)
            for name, (a1, c1, a2, c2) in POSTURES[kind].items():
                to = [self._frame(np.array(a_) * (sx, 1, 1), np.array(c_) * (sx, 1, 1)) for a_, c_ in ((a1, c1), (a2, c2))]
                r1, r2 = (to[i] @ fr[i].T for i in (0, 1))
                self.q.setdefault(name, {})[side] = (self._quat(r1), self._quat(r2))

    @staticmethod
    def _frame(a, c):
        a = np.asarray(a, float) / np.linalg.norm(a)
        c = np.asarray(c, float) - (np.asarray(c, float) @ a) * a
        c = c / np.linalg.norm(c)
        return np.stack([a, c, np.cross(a, c)], axis=1)

    @staticmethod
    def _quat(r):
        return Matrix([[float(v) for v in row] for row in r]).to_quaternion()

    def mix(self, a, b="fold", k=0.0, beat=0.0, lag=None, only=None, body=None):
        """The pose of both wings: from posture a, k of the way to b; beat: degrees raised (lag: the
        outer half's own); body: the chest's own turn taken out (a posture meant against the ground)."""
        p = {}
        for side, sx in (("L", 1), ("R", -1)):
            if only and side != only:
                continue
            q1, q2 = (self.q[a][side][i].slerp(self.q[b][side][i], k) for i in (0, 1))
            q1 = Quaternion(Y, math.radians(-beat * sx)) @ q1
            q2 = Quaternion(Y, math.radians(-(beat if lag is None else lag) * sx)) @ q2
            if body is not None:
                q1, q2 = body.inverted() @ q1, body.inverted() @ q2
            for i, q in ((1, q1), (2, q1.inverted() @ q2)):
                ax, an = q.to_axis_angle()
                p[f"Wing{side}{i}"] = [(tuple(ax), math.degrees(an))]
        return p


def clips(g, rig, kind):
    """g: creature_rig's globals. Returns the walk's and run's speeds."""
    merge, on_paws, clip, set_pose, lbs = (g[n] for n in ("merge", "on_paws", "clip", "set_pose", "lbs"))
    LEN, H, NW = g["LEN"], g["BODY_H"], g["NW"]
    dragon = kind == "dragon"
    wings = Wings(g, rig, kind)
    B = rig.data.bones
    has_jaw = "Jaw" in B
    necks = [n for n in ("Neck", "Neck2", "Neck3") if n in B]
    flat = (0.0, 0.0, 0.0)
    # Steps in shares of the length: the dragon's legs are short for it.
    leg = B["HL_up"].head_local.z / LEN / 0.30

    def neck(*xs, z=0.0):
        """The neck's bend: one angle a bone (a single one shared out along a long neck)."""
        if len(xs) == 1 and len(necks) > 1:
            xs = [xs[0] * k for k in (0.4, 0.35, 0.25)]
        return {n: [(X, xs[i] if i < len(xs) else 0.0), (Z, z / len(necks))] for i, n in enumerate(necks)}

    def tail(side, up=0.0):
        """The tail swung to a side and lifted, a little more toward its tip."""
        return {f"Tail{i + 1}": [(Z, side * k), (X, up * u)] for i, (k, u) in enumerate(((0.6, 1.0), (0.8, 0.5), (1.0, 0.4), (1.2, 0.3)))}

    def pose(hips=0.0, chest=0.0, nk=(0.0,), head=0.0, jaw=0.0, turn=0.0, roll=0.0, look=0.0, tl=(0.0, 0.0), wing=None):
        p = {"Hips": [(X, hips), (Y, roll), (Z, -0.4 * turn)], "Chest": [(X, chest), (Z, turn)], "Head": [(X, head), (Z, 0.5 * look)]}
        if has_jaw:
            p["Jaw"] = [(X, jaw)]
        return merge(p, neck(*nk, z=0.5 * look), tail(*tl), wing or wings.mix("fold"))

    def at(f, y, z, feet=None, swing=None, **kw):
        """A key: the body y (share of the length, - forward) and z (share of its height) from where it
        stands, the feet where `feet` says (on_paws), swing: {leg: degrees out to its own side}."""
        loc = (0, y * LEN, z * H)
        p = on_paws(rig, pose(**kw), loc, feet or {})
        for n, d in (swing or {}).items():
            p[n + "_up"] = p[n + "_up"] + [(Y, -d if n[1] == "L" else d)]
        return (f, p, loc)

    # --- standing ---------------------------------------------------------------------------
    n_idle = 97 if dragon else 73
    keys = []
    for f in range(0, n_idle, 4):
        t = f / (n_idle - 1) * 2 * math.pi
        s, s2 = math.sin(t), math.sin(2 * t - 0.6)
        br = math.sin(2 * t)
        kw = dict(chest=1.0 * br, look=(9 if dragon else 14) * math.sin(t + 0.8), head=-1.5 * br,
                  tl=((7 if dragon else 11) * math.sin(t - 0.5), 1.5 * s2),
                  wing=wings.mix("fold", "half", 0.05 + 0.04 * br, 0.8 * br))
        k = at(f, 0, 0.006 * br, **kw)
        if dragon:
            k = (k[0], merge(k[1], {"Neck": [(X, 2.0 * math.sin(2 * t - 0.4))], "Neck2": [(X, 2.0 * math.sin(2 * t - 1.0))],
                                    "Neck3": [(X, -3.0 * math.sin(2 * t - 1.3))]}), k[2])
        keys.append(k)
    keys[-1] = (keys[-1][0], keys[0][1], keys[0][2])
    clip(rig, "idle", keys, ground=None)

    # --- walking and running ----------------------------------------------------------------
    def walk_wings(ph):
        t = ph * 2 * math.pi
        p = wings.mix("fold", "half", 0.06 + 0.03 * math.sin(2 * t), 1.5 * math.sin(2 * t - 0.5))
        if dragon:
            p = merge(p, {"Neck2": [(Z, 3 * math.sin(t - 0.5)), (X, 2.5 * math.sin(2 * t - 0.8))],
                          "Neck3": [(Z, 3 * math.sin(t - 1.0)), (X, -2.5 * math.sin(2 * t - 1.2))]})
        p = merge(p, {"Tail1": [(X, 10 if dragon else 7)]})         # (standing it lies on the ground: walking it is carried)
        return merge(p, {f"Tail{i}": [(Z, (3 if dragon else 1) * math.sin(t - 0.6 * i))] for i in (2, 3, 4)})

    def run_wings(ph):
        # One beat a bound: down as the hind legs push off, up as it gathers.
        t = ph * 2 * math.pi
        up = math.cos(t - 0.3)
        p = wings.mix("fold", "half", (0.62 if not dragon else 0.5) + 0.18 * up, 11 * up, 16 * math.cos(t - 1.1))
        p = merge(p, {"Tail1": [(X, 10 if dragon else 16)]})
        if dragon:
            p = merge(p, {"Neck2": [(X, 5 * math.cos(t - 0.9))], "Neck3": [(X, -5 * math.cos(t - 1.3))]})
        return p
    k = leg
    gait = g["paw_gait"]
    if dragon:
        walk = gait(rig, "walk", 32, {"HL": 0.0, "FL": 0.75, "HR": 0.5, "FR": 0.25}, 0.66, (0.17 * k, 0.15 * k), (0.17 * k, 0.16 * k),
                    (0.09, 0.10), 20, 1.2, 0.006, 0.02, 3.0, 3.0, 4.5, True, beats=2, neck=4.0, face=0.0, tail=8.0, extra=walk_wings)
        run = gait(rig, "run", 24, {"FL": 0.14, "FR": 0.0, "HL": 0.50, "HR": 0.62}, 0.50, (0.24 * k, 0.22 * k), (0.26 * k, 0.26 * k),
                   (0.13, 0.12), 34, 6.0, 0.03, 0.05, 6.0, 2.0, 2.5, True, gather=0.28, neck=14.0, face=2.0, tail=6.0, extra=run_wings)
    else:
        walk = gait(rig, "walk", 26, {"HL": 0.0, "FL": 0.75, "HR": 0.5, "FR": 0.25}, 0.62, (0.15, 0.12), (0.13, 0.14),
                    (0.05, 0.07), 22, 1.0, 0.006, 0.015, 4.0, 2.0, 3.0, True, beats=2, neck=5.0, face=1.0, tail=7.0, extra=walk_wings)
        run = gait(rig, "run", 17, {"FL": 0.15, "FR": 0.03, "HL": 0.52, "HR": 0.60}, 0.32, (0.24, 0.19), (0.22, 0.25),
                   (0.06, 0.08), 46, 8.0, 0.02, 0.04, 8.0, 1.0, 2.0, True, gather=0.28, neck=12.0, face=2.0, tail=9.0, extra=run_wings)
    # In the air: gliding, the wings open, the legs trailing.
    keys = []
    for f in range(0, 25, 3):
        t = f / 24 * 2 * math.pi
        p = pose(hips=-3, chest=-2 + math.sin(t), nk=(8,), head=-4, tl=(3 * math.sin(t), 6), wing=wings.mix("open", "half", 0.15, 4 * math.sin(t), 7 * math.sin(t - 0.7)))
        for n, d in (("FL", 0), ("FR", 7), ("HL", 0), ("HR", -7)):
            if n[0] == "F":
                p[n + "_up"], p[n + "_lo"], p[n + "_pw"] = [(X, -34 + d)], [(X, 34 + d)], [(X, 30)]
            else:
                p[n + "_up"], p[n + "_sh"], p[n + "_lo"] = [(X, 34 + d)], [(X, 10)], [(X, 14)]
        keys.append((f, p, (0, 0, 0)))
    clip(rig, "leap", keys, ground=None)

    if dragon:
        _dragon(g, rig, wings, at, pose, merge, clip, set_pose, leg, neck, necks)
    else:
        _gryphon(rig, wings, at, clip)
    _hit(rig, wings, at, clip, dragon)
    for name, s in (("death", 1), ("death2", -1)):
        _death(g, rig, name, s, wings, pose, dragon, necks)
    return {"walk": walk, "run": run}


STILL = {n: (0.0, 0.0, 0.0) for n in ("FL", "FR", "HL", "HR")}


def _gryphon(rig, w, at, clip):
    m = w.mix
    end = lambda f: at(f, 0, 0)       # noqa: E731
    # The beak: drawn up and back with the wings lifting, a step into it, driven down and in.
    clip(rig, "attack", [
        end(0),
        at(5, 0.05, -0.06, hips=-1, chest=-6, nk=(-20,), head=8, jaw=-4, tl=(6, 6), wing=m("fold", "half", 0.7, 6)),
        at(8, 0.03, -0.05, {"FL": (-0.05, 0.10, 30)}, hips=-5, chest=-9, nk=(-24,), head=2, jaw=10, tl=(8, 12), wing=m("half", "open", 0.6, 12, 18)),
        at(11, -0.15, -0.07, {"FL": (-0.20, 0.03, 6), "HR": (0, 0, 14)}, hips=2, chest=4, nk=(10,), head=-8, jaw=14, tl=(2, 8), wing=m("half", "open", 0.9, 4, 14)),
        at(13, -0.23, -0.10, {"FL": (-0.22, 0, 0), "HR": (0, 0, 26), "HL": (0, 0, 10)}, hips=5, chest=9, nk=(26,), head=12, jaw=-8, tl=(-4, -4), wing=m("open", "down", 0.35, 0, 8)),
        at(16, -0.22, -0.10, {"FL": (-0.22, 0, 0), "HR": (0, 0, 24), "HL": (0, 0, 9)}, hips=5, chest=8, nk=(24,), head=10, jaw=-8, look=14, tl=(-8, -4), wing=m("open", "down", 0.45, -4, 0)),
        at(21, -0.10, -0.05, {"FL": (-0.16, 0.05, 20), "HR": (-0.02, 0.04, 20)}, hips=0, chest=-1, nk=(-6,), head=0, tl=(4, 4), wing=m("half", "fold", 0.2, 2)),
        at(26, -0.02, -0.02, chest=0, nk=(-2,), head=0, tl=(2, 1), wing=m("half", "fold", 0.75)),
        end(31)], ground=None)
    # Both talons: it rears up with the wings flung open and comes down on them, the wings beating.
    clip(rig, "attack2", [
        end(0),
        at(5, 0.05, -0.13, hips=1, chest=4, nk=(-6,), head=2, tl=(0, 4), wing=m("fold", "half", 0.6)),
        at(10, 0.03, -0.02, {"FL": (-0.05, 0.42, 60), "FR": (-0.02, 0.36, 70), "HL": (0.0, 0, 0), "HR": (0.02, 0, 0)}, hips=-27, chest=-10, nk=(16,), head=12, jaw=8,
           tl=(0, 14), wing=m("open", "half", 0.0, 16, 24)),
        at(13, -0.02, -0.02, {"FL": (-0.17, 0.62, 20), "FR": (-0.13, 0.56, 28)}, hips=-32, chest=-10, nk=(20,), head=14, jaw=14,
           tl=(0, 18), wing=m("open", "half", 0.0, 24, 30)),
        at(16, -0.20, -0.08, {"FL": (-0.34, 0.0, -6), "FR": (-0.30, 0.0, -6), "HL": (0, 0, 26), "HR": (0, 0, 20)}, hips=2, chest=5, nk=(10,), head=4, jaw=14,
           tl=(0, -6), wing=m("open", "down", 0.9, 0, 14)),
        at(19, -0.21, -0.12, {"FL": (-0.34, 0.0, 0), "FR": (-0.30, 0.0, 0), "HL": (0, 0, 24), "HR": (0, 0, 18)}, hips=3, chest=7, nk=(14,), head=4, jaw=6,
           tl=(0, -4), wing=m("down", "open", 0.0, -4, -10)),
        at(25, -0.12, -0.05, {"FL": (-0.18, 0.06, 24), "FR": (-0.28, 0.0, 6), "HL": (-0.04, 0.03, 14)}, chest=1, nk=(0,), head=0, tl=(4, 2), wing=m("half", "fold", 0.1)),
        at(30, -0.03, -0.02, {"FR": (-0.10, 0.06, 24)}, nk=(-2,), tl=(3, 1), wing=m("half", "fold", 0.7)),
        end(36)], ground=None)
    # One talon raked across, high to low, the shoulders turning after it.
    clip(rig, "attack3", [
        end(0),
        at(5, 0.05, -0.06, {"FR": (0.0, 0.14, 40)}, hips=-3, chest=-3, nk=(-8,), head=4, turn=-8, look=12, tl=(-8, 4), wing=m("fold", "half", 0.6)),
        at(9, 0.02, -0.04, {"FR": (-0.14, 0.60, 30)}, swing={"FR": 26}, hips=-12, chest=-8, nk=(4,), head=6, jaw=10, turn=-14, look=16, tl=(-12, 10),
           wing=m("half", "open", 0.8, 10, 16)),
        at(12, -0.15, -0.06, {"FR": (-0.38, 0.30, -10), "HL": (0, 0, 14), "HR": (0, 0, 8)}, swing={"FR": 6}, hips=-3, chest=0, nk=(6,), head=2, jaw=14, turn=4, look=2, tl=(0, 6),
           wing=m("open", "down", 0.4, 4, 12)),
        at(14, -0.20, -0.09, {"FR": (-0.34, 0.03, -14), "HL": (0, 0, 24), "HR": (0, 0, 10)}, swing={"FR": -16}, hips=3, chest=5, nk=(8,), head=2, jaw=6, turn=14, look=-10, tl=(12, -2),
           wing=m("open", "down", 0.6, 0, 6)),
        at(18, -0.17, -0.09, {"FR": (-0.24, 0.0, 0), "HL": (0, 0, 18)}, swing={"FR": -10}, hips=2, chest=3, nk=(4,), head=0, turn=12, look=-8, tl=(12, 0), wing=m("half", "down", 0.3)),
        at(24, -0.05, -0.04, {"FR": (-0.12, 0.05, 20)}, nk=(-2,), turn=3, tl=(4, 2), wing=m("half", "fold", 0.5)),
        end(30)], ground=None)


def _hit(rig, w, at, clip, dragon):
    k = 0.6 if dragon else 1.0
    clip(rig, "hit", [
        at(0, 0, 0),
        at(3, 0.035 * k, -0.05, hips=-2 * k, chest=-5 * k, nk=(-14 * k,), head=-6, jaw=10, turn=5 * k, look=-14 * k, tl=(-10 * k, 4),
           wing=w.mix("fold", "half", 0.45 * k + 0.1, 6)),
        at(6, 0.02 * k, -0.04, chest=1, nk=(4 * k,), head=2, jaw=3, turn=2, look=-5, tl=(4, 1), wing=w.mix("fold", "half", 0.3)),
        at(12, 0, 0)], ground=None)


def _solve(rig, set_pose, build, knobs, cost, seed=5, tries=()):
    """Knob values [(lo, hi)] with the least cost(pose set by build(values)): spread starts, then
    each value moved by smaller and smaller steps. tries: guesses to start from too."""
    rng = np.random.default_rng(seed)

    def val(v):
        p, loc = build(v)
        set_pose(rig, p, loc)
        return cost(v)
    starts = [np.array([0.5 * (a + b) for a, b in knobs])] + [np.array([rng.uniform(a, b) for a, b in knobs]) for _ in range(24)] + [np.array(t, float) for t in tries]
    best = min(((val(v), tuple(v)) for v in starts))
    e, v = best[0], list(best[1])
    for step in (12.0, 6.0, 3.0, 1.5, 0.7):
        for _ in range(6):
            moved = False
            for i, (a, b) in enumerate(knobs):
                for d in (-step, step):
                    t = list(v)
                    t[i] = min(b, max(a, t[i] + d))
                    c = val(t)
                    if c < e - 1e-5:
                        e, v, moved = c, t, True
            if not moved:
                break
    return v, e


def _dragon(g, rig, w, at, pose, merge, clip, set_pose, leg, neck, necks):
    m = w.mix
    L = g["LEN"]
    ahead = float(g["OPT"].get("strike", 0.34)) * L          # where a fighter stands before its middle
    k = leg
    end = lambda f: at(f, 0, 0)       # noqa: E731

    def snout():
        return rig.pose.bones["Snout"].head.copy()

    def looks():
        return (snout() - rig.pose.bones["Head"].head).normalized()

    def reach(label, y, z, target, face, feet=None, **kw):
        """The long neck bent so that the snout is at `target`, the head pointing along `face`, in one
        even arc (no joint far more than its neighbours: folded, it looked like a knot)."""
        base = at(0, y, z, feet, **kw)
        want, face = Vector(target), Vector(face).normalized()

        def build(v):
            return merge(base[1], {n: [(X, float(a))] for n, a in zip([*necks, "Head"], v)}), base[2]

        def cost(v):
            return (snout() - want).length / L * 12 + 0.8 * (1 - looks().dot(face)) \
                + 0.00012 * sum(a * a for a in v[:-1]) + 0.0002 * sum((a - b) ** 2 for a, b in zip(v[:-1], v[1:-1]))
        v, e = _solve(rig, set_pose, build, [(-45, 45), (-40, 45), (-35, 50), (-30, 60)], cost)
        p, loc = build(v)
        set_pose(rig, p, loc)
        print(f"REACH {label}: {[round(a) for a in v]} snout {tuple(round(c, 2) for c in snout())} for {tuple(round(c, 2) for c in want)}")
        return p, loc
    # The bite: drawn up tall on its neck, the wings lifting, then struck down like a heron.
    down, dl = reach("bite", 0.035, -0.10, (0, -ahead - 0.02 * L, 0.10 * L), (0, -0.55, -0.83), chest=6, hips=1, tl=(-5, 2),
                     wing=m("half", "open", 0.5, -4, 4))
    side = lambda p, d: merge(p, {"Neck2": [(Z, d)], "Neck3": [(Z, d)], "Head": [(Z, 1.4 * d), (Y, 1.5 * d)]})     # noqa: E731
    clip(rig, "attack", [
        end(0),
        at(6, 0.02, -0.03, chest=-4, nk=(-8, -6, 0), head=6, tl=(5, 2), wing=m("fold", "half", 0.7)),
        at(12, 0.035, 0.0, hips=-3, chest=-8, nk=(-15, -9, 4), head=12, tl=(9, 6), wing=m("half", "open", 0.6, 6, 10)),
        (16, down, dl), (18, side(down, 5), dl), (21, side(down, -5), dl),
        at(28, 0.015, -0.04, chest=-1, nk=(-6, -2, 4), head=8, tl=(-4, 2), wing=m("half", "fold", 0.35)),
        end(38)], ground=None)

    # The foreclaw (s 1 the left, -1 the right): the head drawn up out of the way, the foreleg lifted out to
    # its side, brought down before it and through, the body coming forward over the planted feet.
    def claw(s):
        c, o = ("FL", "FR") if s > 0 else ("FR", "FL")
        near = -0.075
        return [
            end(0),
            at(6, 0.02, -0.03, {c: (-0.02 * k, 0.12, 25)}, hips=-1, chest=-4, nk=(-8, -5, 4), head=6, turn=5 * s, look=-10 * s, tl=(6 * s, 2), wing=m("fold", "half", 0.7)),
            at(11, 0.005, 0.02, {c: (-0.12 * k, 0.52, 25)}, swing={c: 34}, hips=-6, chest=-10, nk=(-10, -4, 10), head=14, turn=12 * s, look=-16 * s,
               tl=(12 * s, 5), wing=m("half", "open", 0.7, 8, 12)),
            at(15, 0.7 * near, -0.02, {c: (-0.32 * k, 0.32, -8), "HL": (0, 0, 8), "HR": (0, 0, 8)}, swing={c: 14}, hips=-2, chest=-3, nk=(-10, 0, 12), head=14,
               turn=-1 * s, look=-4 * s, tl=(2 * s, 4), wing=m("open", "down", 0.35, 2, 8)),
            at(18, near, -0.08, {c: (-0.32 * k, 0.03, -10), "HL": (0, 0, 14), "HR": (0, 0, 14)}, swing={c: -14}, hips=1, chest=3, nk=(-10, 2, 14), head=12,
               turn=-13 * s, look=10 * s, tl=(-12 * s, 0), wing=m("open", "down", 0.55, 0, 4)),
            at(23, 0.8 * near, -0.08, {c: (-0.24 * k, 0.0, 0)}, swing={c: -10}, hips=1, chest=2, nk=(-8, 0, 8), head=8, turn=-11 * s, look=8 * s, tl=(-10 * s, 0),
               wing=m("half", "down", 0.2)),
            at(31, 0.2 * near, -0.03, {c: (-0.10 * k, 0.07, 16)}, chest=0, nk=(-3, 0, 3), head=3, turn=-3 * s, tl=(-3 * s, 1), wing=m("half", "fold", 0.5)),
            end(41)]
    clip(rig, "attack2", claw(1), ground=None)
    clip(rig, "attack3", claw(-1), ground=None)

    # The breath (the stream from 0.7 s on, 2.4 s: DragonBreath): the breath drawn in with neck and wings
    # rising, then the neck thrown out over the ground, sweeping slowly from side to side.
    inhale = [end(0),
              at(8, 0.03, 0.0, hips=-2, chest=-6, nk=(-12, -8, 2), head=4, tl=(-5, 3), wing=m("fold", "half", 0.8)),
              at(14, 0.05, 0.01, hips=-4, chest=-10, nk=(-20, -13, 2), head=6, tl=(-8, 6), wing=m("half", "open", 0.75, 8, 12))]

    def stream(label, target, face, y, sweep):
        p0, loc = reach(label, y, -0.07, target, face, hips=1, chest=4, tl=(4, 3), wing=m("half", "open", 0.55, -2, 2))
        keys = list(inhale)
        for i, f in enumerate(range(17, 17 + 58, 4)):
            t = i / 14 * 2 * math.pi
            a, r = sweep * math.sin(t), math.sin(5 * t)            # (r: the strain of it)
            keys.append((f, merge(p0, {"Neck": [(Z, 0.8 * a)], "Neck2": [(Z, 0.7 * a), (X, 0.8 * r)], "Neck3": [(Z, 0.5 * a), (X, -0.8 * r)], "Head": [(Z, 0.4 * a)],
                                       "WingL1": [(Y, -1.5 * r)], "WingR1": [(Y, 1.5 * r)]}), loc))
        keys += [at(81, 0.01, -0.03, chest=1, nk=(2, 0, 2), head=4, tl=(2, 1), wing=m("half", "fold", 0.4)), end(92)]
        return keys
    clip(rig, "breath", stream("breath", (0, -0.56 * L, 0.26 * L), (0, -0.95, -0.30), -0.02, 9.0), ground=None)
    clip(rig, "breath_low", stream("breath low", (0, -0.86 * ahead, 0.25 * L), (0, -0.35, -0.94), 0.03, 6.0), ground=None)


def _death(g, rig, name, s, w, pose, dragon, necks):
    """It rears, the wings flung up; the forelegs give way, then the hind legs; it comes down on its belly
    and slumps to one side (s: +1 its left), the wings falling open on the ground, the neck and head last."""
    merge, clip, set_pose, lbs, on_paws = (g[n] for n in ("merge", "clip", "set_pose", "lbs", "on_paws"))
    L, H, NW = g["LEN"], g["BODY_H"], g["NW"]
    Wn, names = g["SKIN"]
    dom = np.array(names)[np.argmax(Wn, axis=1)]
    sub = np.arange(NW)[::max(1, NW // 6000)]
    part = lambda *bs: sub[np.isin(dom[sub], bs)]       # noqa: E731
    core, head, neck_v = part("Hips", "Chest"), part("Head", "Jaw"), part(*necks)
    tails = [n for n in names if n.startswith("Tail")]
    k = rig.data.bones["HL_up"].head_local.z / L / 0.30
    low = "L" if s > 0 else "R"

    def low_of(idx, q=0.01):
        return float(np.quantile(lbs(rig, idx)[:, 2], q))

    def rest_on(p, loc, idx, sink=0.0):
        loc = Vector(loc)
        set_pose(rig, p, loc)
        loc.z -= low_of(idx) + sink
        return loc

    # Lying: the trunk slumped over, the legs folded where they gave way.
    roll = 13.0 if dragon else 20.0
    trunk = dict(hips=0.0, chest=0.0, roll=roll * s, turn=5.0 * s)
    base = pose(**trunk)
    loc = rest_on(base, (0, 0.0, 0), core, 0.03 * H)
    out = lambda n: 24 if n[1] == low else 40          # noqa: E731

    def legs(p, loc_, k_):
        """The feet slid out from under it (k_: how far gone)."""
        f = {"FL": (-0.24 * k * k_, 0, 0), "FR": (-0.17 * k * k_, 0, 0), "HL": (-0.10 * k * k_, 0, -72 * k_), "HR": (-0.14 * k * k_, 0, -72 * k_)}
        q = on_paws(rig, p, tuple(loc_), f)
        for n in ("FL", "FR", "HL", "HR"):
            sx = 1 if n[1] == "L" else -1
            q[n + "_up"] = q[n + "_up"] + [(Y, -sx * out(n) * k_ * (0.5 if n[0] == "F" else 1.0) - roll * s * k_)]
        return q

    def chest_turn(p, loc_):
        set_pose(rig, p, loc_)
        pb = rig.pose.bones["Chest"]
        return (pb.matrix.to_3x3() @ rig.data.bones["Chest"].matrix_local.to_3x3().inverted()).to_quaternion()
    lie = legs(base, loc, 1.0)

    # Neck, head and tail laid down: as low as they go without sinking in, the neck in one long curve.
    chain = [*necks, "Head"]

    def lay(p, bones, idx, lim, extra=None, free=1.0, tries=()):
        def build(v):
            return merge(p, {b: [(X, float(a))] for b, a in zip(bones, v)}, extra or {}), loc

        def cost(v):
            c = 0.0
            for i_ in idx:
                h = lbs(rig, i_)[:, 2]
                c += float(np.maximum(h, 0.0).mean() + 10.0 * np.maximum(-h - 0.012 * L, 0.0).mean() + 1.5 * max(0.0, -float(np.quantile(h, 0.02)) - 0.02 * L)) / L * 10
            return c + free * 0.00004 * sum(a * a for a in v) + free * 0.00006 * sum((a - b) ** 2 for a, b in zip(v, v[1:]))
        v, _e = _solve(rig, set_pose, build, lim, cost, tries=tries)
        print(f"LAY {name} {bones}: {[round(a) for a in v]} ({_e:.2f})")
        return build(v)[0]
    bend = {n: [(Z, (16.0 if dragon else 22.0) * s / len(necks))] for n in necks}
    bend["Head"] = [(Y, (30.0 if dragon else 38.0) * s), (Z, 8.0 * s)]
    # (the dragon's rises steeply from its chest: down at the base and then stretched out; free to curl it humped up over a tucked head)
    lie = lay(merge(lie, bend), chain, [neck_v, head], [(-20, 105 if dragon else 75)] + [(-45, 4)] * (len(necks) - 1) + [(-60, 15 if dragon else 60)], free=0.1 if dragon else 1.0,
              tries=[(60, -10, -10, -30), (70, -25, -25, -20)] if dragon else ())
    curl = {n: [(Z, a * s)] for n, a in zip(tails, (-6, -10, -12, -14))}
    lie = lay(merge(lie, curl), tails, [part(*tails)], [(-35, 80)] + [(-45, 45)] * (len(tails) - 1))
    turn = chest_turn(lie, loc)
    no_wings = {b: v for b, v in lie.items() if not b.startswith("Wing")}

    # The wings fallen open: lowered on either side until they lie on the ground (against the ground,
    # not the slumped body; each half by itself).
    limp = {}
    for side in "LR":
        idx1, idx2 = part(f"Wing{side}1"), part(f"Wing{side}2")

        def build(v, side=side):
            return merge(no_wings, limp, w.mix("limp", "limp", 0, float(v[0]), float(v[1]), only=side, body=turn)), loc

        def cost(v, idx1=idx1, idx2=idx2):
            c = 0.0
            for i_, we in ((idx1, 0.6), (idx2, 1.0)):
                h = lbs(rig, i_)[:, 2]
                c += we * float(np.maximum(h, 0.0).mean() + 9.0 * np.maximum(-h - 0.01 * L, 0.0).mean()) / L * 10
            return c + 0.00002 * (v[0] - v[1]) ** 2
        v, e = _solve(rig, set_pose, build, [(-50, 50), (-50, 50)], cost)
        print(f"LAY {name} wing {side}: {[round(a) for a in v]} ({e:.2f})")
        limp.update(w.mix("limp", "limp", 0, float(v[0]), float(v[1]), only=side, body=turn))
    lie = merge(no_wings, limp)
    set_pose(rig, lie, loc)
    for lab, idx in (("trunk", core), ("neck", neck_v), ("head", head), ("tail", part(*tails)), ("wings", part("WingL1", "WingL2", "WingR1", "WingR2")),
                     ("legs", part(*[n for n in names if n[:2] in ("FL", "FR", "HL", "HR")]))):
        h = lbs(rig, idx)[:, 2]
        print(f"DEATH {name} {lab}: lowest {h.min():.2f} mean {h.mean():.2f} top {np.quantile(h, 0.98):.2f} m")

    def between(a, b, k_):
        """Each bone's own turn, k_ of the way from pose a to pose b."""
        o = {}
        for n in set(a) | set(b):
            qs = []
            for p in (a, b):
                q = Quaternion()
                for ax, d in p.get(n, []):
                    q = Quaternion(Vector(ax).normalized(), math.radians(d)) @ q
                qs.append(q)
            ax, an = qs[0].slerp(qs[1], k_).to_axis_angle()
            o[n] = [(tuple(ax), math.degrees(an))]
        return o
    T = 1.35 if dragon else 1.0                             # (heavier: it takes longer to come down)
    fr = lambda f: round(f * T)       # noqa: E731
    d = 0.6 if dragon else 1.0
    feet0 = {"FL": (-0.03 * k, 0.10, 24), "FR": (-0.01 * k, 0.05, 16)}
    l1 = (0, 0.03 * L, 0.0)
    rear = on_paws(rig, pose(hips=-12 * d, chest=-9 * d, nk=(-20 * d,), head=-14, jaw=14, turn=-4 * s, look=-14 * s, tl=(-10 * s, 8), wing=w.mix("open", "half", 0.0, 14, 20)), l1, feet0)
    l2 = (0.0, 0.02 * L, -0.12 * H)
    reel = on_paws(rig, pose(hips=5 * d, chest=2, roll=5 * s, nk=(6 * d,), head=8, jaw=8, turn=5 * s, look=10 * s, tl=(8 * s, 4), wing=w.mix("open", "half", 0.45, 4, 12)), l2,
                   {"FL": (-0.08 * k, 0, 0), "FR": (-0.02 * k, 0, 0)})
    # Down in front first, the hindquarters still up.
    kneel_loc = Vector((0.01 * L * s, -0.01 * L, loc.z * 0.62))
    kneel = legs(pose(hips=12 * d, chest=3, roll=8 * s, nk=(-8 * d,), head=-4, jaw=6, turn=5 * s, look=8 * s, tl=(8 * s, 8), wing=w.mix("half", "down", 0.35, 6, 18)), kneel_loc, 0.55)
    x = 0.02 * L * s
    there = Vector((x, loc.y, loc.z))
    sit = lambda p, idx, sink: rest_on(p, there, idx, sink)       # noqa: E731
    thud = between(kneel, lie, 0.80)
    for n in thud:
        if n[:3] in ("FL_", "FR_", "HL_", "HR_"):
            thud[n] = lie[n]                                 # (the legs flat as it lands: half way there they stood in the ground)
    up_neck = {n: [(X, -(9.0 if dragon else 16.0))] for n in necks}
    thud = merge(thud, up_neck)
    for n in ("WingL1", "WingR1"):
        thud[n] = thud[n] + [(Y, -20 if n[4] == "L" else 20)]
    flat_ = merge(lie, {n: [(X, -3.0)] for n in necks}, {"WingL1": [(Y, -6)], "WingR1": [(Y, 6)]})
    clip(rig, name, [(0, pose(wing=w.mix("fold", "half", 0.05)), (0, 0, 0)), (fr(5), rear, l1), (fr(11), reel, l2), (fr(17), kneel, tuple(kneel_loc)),
                     (fr(23), thud, tuple(sit(thud, core, 0.03 * H))), (fr(27), flat_, tuple(there)), (fr(29), merge(lie, {n: [(X, -1.5)] for n in necks}), tuple(there + Vector((0, 0, 0.012 * H)))),
                     (fr(33), lie, tuple(there)), (fr(33) + 12, lie, tuple(there))], ground=None)
