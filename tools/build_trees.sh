#!/usr/bin/env bash
# Builds the procedural trees (tools/pipeline/tree.py) into the game: the grassland's beech,
# linden, birch and oak, the Mediterranean's olive, cypress and lavender, the oases' date palm and broad palm, the Unholy lands' other bushes. Generated tree models had leaves
# floating without twigs (the old ones: git history at v0.2.0).
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
for sp in beech linden birch oak olive cypress bush lavender palm broadpalm gloomshrub thornbush bloodbush; do
  blender -b --python tools/pipeline/tree.py -- $sp game/assets/nature/$sp.glb 2>&1 | grep -E "Error|Traceback|TREE" || true
done
