#!/usr/bin/env bash
# Pictures of enemies' real models, without the game's world (a few seconds; hidden and silent like
# tools/shot.sh; never beside another Godot):
#   tools/foe_look.sh out.png goblin:1,goblin_king [front,three,side,back,face] [idle|run|walk|attack...]
set -euo pipefail
out=$(realpath -m "${1:?usage: foe_look.sh out.png kind,kind [views] [pose]}")
shift
root=$(cd "$(dirname "$0")/.." && pwd)
pgrep -x godot && { echo "a Godot is running already"; exit 1; }
"$root/tools/import.sh"
printf '[application]\nconfig/name="Oldworld3 test"\n[display]\nwindow/size/mode=0\nwindow/size/viewport_width=320\nwindow/size/viewport_height=180\nwindow/vsync/vsync_mode=0\n' > "$root/game/override.cfg"
trap 'rm -f "$root/game/override.cfg"' EXIT
if command -v hyprctl >/dev/null; then
  hyprctl eval 'hl.window_rule({ name = "oldworld3-test", match = { class = "^Oldworld3 test$" }, workspace = "special:oldworld silent", no_initial_focus = true })' >/dev/null
fi
timeout 80 godot --audio-driver Dummy --disable-vsync --fixed-fps 60 --path "$root/game" -s "$root/tools/foe_look.gd" -- "$out" "$@" 2>&1 | grep -vE '^(Godot Engine|Vulkan|$)' || true
