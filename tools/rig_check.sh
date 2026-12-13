#!/usr/bin/env bash
# Checks a rigged creature (tools/pipeline/rig_check.py) and builds its pose sheet: per clip the
# worst frame from the side and three-quarters front, stretched or crushed spots painted red.
#   tools/rig_check.sh <rig.glb> <outdir>     -> <outdir>/report.json, <outdir>/sheet.png
set -uo pipefail
glb="${1:?rig.glb}"
out="${2:?outdir}"
mkdir -p "$out"
blender -b --python "$(dirname "$0")/pipeline/rig_check.py" -- "$glb" "$out" 2>&1 | grep -E "^RIGCHECK|Error|Traceback" 
status=${PIPESTATUS[0]}
tiles=()
for f in "$out"/*_side.png; do
  [ -e "$f" ] || continue
  clip=$(basename "$f" _side.png)
  tiles+=(-label "$clip side" "$f" -label "$clip 3/4" "$out/${clip}_front34.png")
done
if [ ${#tiles[@]} -gt 0 ]; then
  font=$(fc-match -f '%{file}' sans 2>/dev/null)
  magick montage -font "$font" -pointsize 18 -background '#2a2a2a' -fill white "${tiles[@]}" -tile 4x -geometry +4+4 \
    -title "$(basename "$glb")" "$out/sheet.png"
  echo "sheet: $out/sheet.png"
fi
exit "$status"
