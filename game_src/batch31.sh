#!/usr/bin/env bash
# Batch 31 (2026-12-21): textures for the blacksmith's open smithy (its model since replaced: tools/pipeline/smithy_houses.py; its stonewall is the farmhouses' now).
cd "$(dirname "$0")/raw"
mkdir -p smithy
F="flat even lighting, no shadows, stylized game texture, seamless tileable"
img(){ gen3d image "$2" --negative "${3:-}" --seed $4 -o $1.png -q >/dev/null 2>&1 && echo "ok $1" || echo "FAIL $1"; }
img smithy/stonewall "front view of a wall of rough grey fieldstones of different sizes set in pale mortar, $F" "text, objects, grass, windows, perspective" 3101
img smithy/shingles "front view of a roof of overlapping weathered brown wooden shingles in even rows, $F" "text, objects, sky, perspective" 3102
img smithy/flagstones "seen from directly above, floor of large worn grey flagstones with dark soot and dirt in the joints, $F" "text, objects, grass, perspective" 3103
