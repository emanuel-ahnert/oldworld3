#!/usr/bin/env bash
# Imports new or changed game assets (Godot doesn't import when running the game). Normal maps
# (*_normal.png) get Godot's normal-map compression, then are imported again.
set -euo pipefail
game=$(cd "$(dirname "$0")/../game" && pwd)
stamp=$game/.godot/.last_import
if [ -f "$stamp" ] && [ -z "$(find "$game/assets" "$game/shaders" "$game/scripts" -newer "$stamp" -print -quit)" ]; then
  exit 0
fi
godot --headless --path "$game" --import >/dev/null 2>&1 || true
changed=0
for f in $(find "$game/assets" -name '*_normal.png.import'); do
  if grep -q '^compress/normal_map=0' "$f"; then
    sed -i 's/^compress\/normal_map=0/compress\/normal_map=1/' "$f"
    changed=1
  fi
done
# Textures loaded from scripts (terrain, outfits) are never seen in a 3D material by the
# importer, so they stay uncompressed without mipmaps (distant ground: the full 1024 px texture
# per pixel, slow and shimmering). All 3D textures (not the UI's): VRAM compressed, mipmaps.
# The head map (*_head.png, positions on the head) stays lossless, and beadwork.png (four separate
# masks: block compression mixed them up).
for f in $(find "$game/assets" -name '*.png.import' -not -path '*/ui/*' -not -name '*_head.png.import' -not -name 'beadwork.png.import'); do
  if grep -q '^mipmaps/generate=false' "$f"; then
    sed -i -e 's/^mipmaps\/generate=false/mipmaps\/generate=true/' -e 's/^compress\/mode=[0-9]/compress\/mode=2/' "$f"
    changed=1
  fi
done
# Size of the release (it was 810 MB, mostly textures):
# - every 3D texture VRAM compressed, the models' extracted ones (<model>_0.png ...) too: they
#   were stored lossless, 170 MB;
# - the characters' surface and normal maps (*_mr, *_normal) at most 1024 px (the colour stays
#   2048): -230 MB, not to be seen at the game's camera distance;
# - the title paintings lossy (WebP 0.85) instead of lossless: 90 -> ~15 MB.
for f in $(find "$game/assets" -name '*.png.import' -not -path '*/ui/*' -not -name '*_head.png.import' -not -name 'beadwork.png.import'); do
  if grep -q '^compress/mode=0' "$f"; then
    sed -i 's/^compress\/mode=0/compress\/mode=2/' "$f"
    changed=1
  fi
done
for f in $(find "$game/assets/characters" -name '*_mr.png.import' -o -name '*_normal.png.import'); do
  if grep -q '^process/size_limit=0' "$f"; then
    sed -i 's/^process\/size_limit=0/process\/size_limit=1024/' "$f"
    changed=1
  fi
done
for f in $(find "$game/assets/ui/title" -name '*.import'); do
  if grep -q '^compress/mode=0' "$f"; then
    sed -i -e 's/^compress\/mode=0/compress\/mode=1/' -e 's/^compress\/lossy_quality=.*/compress\/lossy_quality=0.85/' "$f"
    changed=1
  fi
done
[ $changed = 1 ] && godot --headless --path "$game" --import >/dev/null 2>&1 || true
mkdir -p "$game/.godot" && touch "$stamp"
