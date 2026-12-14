#!/usr/bin/env bash
# A short video clip of a scripted test run (as tools/shot.sh: a hidden workspace, silent): the
# game's clock runs at a fixed FPS (Godot's --fixed-fps), so saving every frame (slow, about a
# second each at full size) doesn't stretch time and the motion plays at its real speed.
#   tools/clip.sh out.mp4 [frames] [game args...]      FPS=24 by default, START=300 (the frame
#                                                        the clip ends on, after the world loads)
#   tools/clip.sh /tmp/wind.mp4 96 --wind 12 --zoom 12
# Needs ffmpeg. One game at a time (never in parallel with another test run).
set -euo pipefail
out=$(realpath -m "${1:?usage: clip.sh out.mp4 [frames] [game args...]}")
frames=${2:-96}
shift $(( $# < 2 ? $# : 2 ))
fps=${FPS:-24}
end=${START:-300}
root=$(cd "$(dirname "$0")/.." && pwd)
game=$root/game
"$root/tools/import.sh"

tmp=$(mktemp -d)
trap 'rm -f "$game/override.cfg"; rm -rf "${tmp:?}"' EXIT
printf '[application]\nconfig/name="Oldworld3 test"\n[display]\nwindow/size/mode=0\n' > "$game/override.cfg"
if command -v hyprctl >/dev/null; then
  hyprctl eval 'hl.window_rule({ name = "oldworld3-test", match = { class = "^Oldworld3 test$" }, workspace = "special:oldworld silent", no_initial_focus = true })' >/dev/null
fi
case " $* " in *" --quality "*) ;; *) set -- "$@" --quality Medium ;; esac
timeout ${SHOT_TIMEOUT:-900} godot --audio-driver Dummy --fixed-fps "$fps" --path "$game" -- \
  --shot "$tmp/f.png" --frame "$end" --burst "$frames" --burst-step 1 --mute "$@" 2>&1 \
  | grep -vE '^(Godot Engine|Vulkan|$)' || true
ffmpeg -loglevel error -y -framerate "$fps" -start_number 0 -i "$tmp/f_%d.png" -vf "scale=960:-2" \
  -c:v libx264 -pix_fmt yuv420p -crf 27 "$out"
echo "ok: $out"
