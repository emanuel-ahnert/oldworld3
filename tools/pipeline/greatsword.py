"""The two-handed sword: the one-handed one (assets/characters/warrior/sword.glb) with a grip long
enough for both hands (scaled up alone, its pommel stuck out through the left one).

blender -b --python tools/pipeline/greatsword.py
"""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import common  # noqa: E402

ROOT = Path(__file__).parents[2]
LONGER = 0.075          # m (the game shows it 1.2 times as large)

common.reset()
sword = common.import_glb(ROOT / "game/assets/characters/warrior/sword.glb", "Greatsword")
down = sword.matrix_world.inverted().to_3x3() @ common.Vector((0, 0, -LONGER))
for v in sword.data.vertices:
    if (sword.matrix_world @ v.co).z < 0.0:      # the grip's lower end and the pommel (the hand holds it at 0)
        v.co += down
common.export_glb([sword], ROOT / "game/assets/weapons/greatsword.glb")
