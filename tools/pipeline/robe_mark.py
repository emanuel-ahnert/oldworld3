#!/usr/bin/env python3
"""Marks the sleeves of the long robes: the simulated skirt (robe_sim.py, shaders/cloth) takes every
vertex by its height in COLOR.b, and the sleeves hang down beside it. Whatever follows an arm gets
COLOR.b = 1 (2 m up: above the skirt). Run after mh_body.py or mh_robe.py wrote a robe:

  python3 tools/pipeline/robe_mark.py game/assets/characters/mh/*/gear/*_robe.glb
"""
import json
import struct
import sys

import numpy as np

TYPES = {5121: np.uint8, 5123: np.uint16, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

for path in sys.argv[1:]:
    data = bytearray(open(path, "rb").read())
    n = struct.unpack_from("<I", data, 12)[0]
    js = json.loads(data[20:20 + n])
    base = 20 + n + 8

    def view(i):
        """An accessor's values, in place."""
        a = js["accessors"][i]
        v = js["bufferViews"][a["bufferView"]]
        t, w = np.dtype(TYPES[a["componentType"]]), WIDE[a["type"]]
        return np.ndarray((a["count"], w), t, data, base + v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", t.itemsize * w), t.itemsize))

    assert "EXT_meshopt_compression" not in js.get("extensionsUsed", []), path + ": compressed"
    done = 0
    for node in js["nodes"]:
        if "mesh" not in node or "skin" not in node:
            continue
        names = [js["nodes"][j].get("name", "") for j in js["skins"][node["skin"]]["joints"]]
        arm = np.array([any(k in x for k in ("Arm", "Hand", "Shoulder")) for x in names])
        for pr in js["meshes"][node["mesh"]]["primitives"]:
            at = pr["attributes"]
            w = view(at["WEIGHTS_0"]).astype(float)
            share = (w * arm[view(at["JOINTS_0"])]).sum(1) / np.maximum(w.sum(1), 1e-9)
            c = view(at["COLOR_0"])
            top = {np.dtype(np.uint8): 255, np.dtype(np.uint16): 65535}.get(c.dtype, 1.0)
            c[share > 0.25, 2] = top
            done += int((share > 0.25).sum())
    open(path, "wb").write(data)
    print("SLEEVES", path, done)
