#!/usr/bin/env bash
# Generates the ability, passive and effect icons with SDXL on the GPU box (gen3d image) from
# tools/icons/prompts.txt, three jobs at a time, into game/assets/ui/icons/<id>.png (128 px).
# The full-size images stay in tools/icons/out/ (not in git) for picking and redoing.
# LOCAL=1 makes them on this machine instead, for when the GPU box is out of reach: SDXL-Lightning
# (4 steps) with stable-diffusion.cpp over Vulkan, installed in SDLOCAL (bin/, models/), one at a
# time and never beside a running game (they share the graphics chip).
# Usage: tools/icons/make_icons.sh [id ...]   (default: all; existing ones are skipped unless named)
set -uo pipefail
root=$(cd "$(dirname "$0")/../.." && pwd)
cd "$root"
out=tools/icons/out
dst=game/assets/ui/icons
mkdir -p "$out" "$dst"
# The subject comes first ("game icon of ...") and the style after, kept short: with the long
# style first SDXL drew the style and lost the subject (Battle Horn without a horn).
STYLE="hand-painted fantasy game icon, comic-book style with thick dark outlines, vivid saturated colors, soft radial glow behind the subject, high contrast"
# ICON_NEG=… replaces the negative prompt (an icon that must show a face or a body).
NEG="${ICON_NEG:-person, people, character, man, woman, figure, face, body, hands, armor, ornament, ornate frame, medallion, emblem, circular frame, border, frame, text, letters, words, watermark, signature, multiple icons, grid, collage, photo, photorealistic, blurry, plain grey background, white background, low quality}"
sdlocal="${SDLOCAL:-$HOME/.local/share/sdlocal}"
max_jobs=3
if [ -n "${LOCAL:-}" ]; then
  max_jobs=1
  [ -x "$sdlocal/bin/sd-cli" ] || { echo "no local image generator in $sdlocal"; exit 1; }
fi
# paint <prompt> <seed> <file.png>
paint() {
  if [ -z "${LOCAL:-}" ]; then
    gen3d image "$1" --negative "$NEG" --seed "$2" -o "$3"
    return
  fi
  if pgrep -x godot > /dev/null; then echo "the game is running: close it first"; return 1; fi
  LD_LIBRARY_PATH="$sdlocal/bin" timeout 600 "$sdlocal/bin/sd-cli" -m "$sdlocal/models/sdxl_lightning_4step.safetensors" \
    --vae "$sdlocal/models/vae.safetensors" --vae-tiling --steps 4 --cfg-scale "${CFG:-1.8}" --sampling-method euler \
    --scheduler sgm_uniform -W 768 -H 768 -s "$2" -p "$1" -n "$NEG" -o "$3" < /dev/null
}
want=("$@")
jobs_running=0
while IFS='|' read -r id motif; do
  # Trimmed with bash (xargs choked on the apostrophe in "hunter's").
  id="${id#"${id%%[![:space:]]*}"}"; id="${id%"${id##*[![:space:]]}"}"
  motif="${motif#"${motif%%[![:space:]]*}"}"; motif="${motif%"${motif##*[![:space:]]}"}"
  if [ ${#want[@]} -gt 0 ]; then
    [[ " ${want[*]} " =~ " $id " ]] || continue
  elif [ -f "$dst/$id.png" ]; then
    continue
  fi
  (
    seed=$(( ($(echo -n "$id" | cksum | cut -d' ' -f1) + ${SEED_SHIFT:-0}) % 100000 ))
    if [ -n "${VARIANT:-}" ]; then
      # A variant to compare (VARIANT=b SEED_SHIFT=…): only the full-size image, nothing installed.
      paint "game icon of $motif, $STYLE" "$seed" "$out/${id}_$VARIANT.png" > "$out/${id}_$VARIANT.log" 2>&1 \
        && echo "VARIANT $id $VARIANT" || echo "FAIL $id"
    else
      paint "game icon of $motif, $STYLE" "$seed" "$out/$id.png" > "$out/$id.log" 2>&1 \
        && magick "$out/$id.png" -resize 128x128 "$dst/$id.png" && echo "ICON $id" || echo "FAIL $id"
    fi
  ) &
  jobs_running=$((jobs_running + 1))
  if [ $jobs_running -ge $max_jobs ]; then wait -n; jobs_running=$((jobs_running - 1)); fi
done < <(grep -v '^#' tools/icons/prompts.txt | grep '|')     # (no pipe: wait must see the jobs)
wait
