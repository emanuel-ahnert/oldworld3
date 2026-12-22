#!/usr/bin/env bash
# Batch 32 (2026-12-22): a road shrine for every land (Settlement.SHRINES) and the textures of the
# farmhouses (tools/pipeline/farmhouse.py). Pictures first, looked at; then `batch32.sh models`.
cd "$(dirname "$0")/raw"
mkdir -p shrines farmhouse
S3="single object, whole object in view, three-quarter front view from slightly above, plain light background, stylized fantasy game asset, hand-painted texture style, soft studio light"
N3="flat, 2D, sketch, multiple objects, people, character, landscape, grass field, cropped, text"
F="flat even lighting, no shadows, stylized game texture, seamless tileable"
img(){ gen3d image "$2" --negative "$3" --seed $4 ${5:-} -o $1.png -q >/dev/null 2>&1 && echo "ok $1" || echo "FAIL $1"; }
shr(){ img shrines/$1 "3D render of $2, $S3" "$N3" $3 --object; }
mdl(){ gen3d model --image shrines/$1.png --seed 7 --faces 8000 --texture 1024 -o shrines/$1.glb -q > shrines/$1.json 2>&1 && echo "ok model $1" || echo "FAIL model $1"; }
if [ "${1:-}" = models ]; then
  for n in ${2:-grassland north desert ancient mediterranean unholy undead}; do mdl $n; done
  echo BATCH32 MODELS DONE; exit
fi
shr grassland "a small wayside shrine: a mossy fieldstone pillar with an arched niche holding a lit candle and wild flowers, under a little oak shingle gable roof, ivy growing on it" 3201
shr north "a norse wayside shrine: a tall standing rune stone carved with knotwork and blue glowing runes, framed by two carved wooden dragon head posts under a small steep wooden roof, a little snow on top" 3202
shr desert "a small desert wayside shrine: a sand coloured mud brick pedestal with a small turquoise tiled dome on four slender columns, a brass oil lamp burning under the dome" 3203
shr ancient "a small ancient egyptian wayside shrine: a sandstone naos with a cavetto cornice and painted hieroglyphs, a golden winged sun disc over the opening and a seated black cat statue inside" 3204
shr mediterranean "a small ancient greek wayside shrine: a white marble aedicula with two fluted columns and a triangular pediment, a small marble goddess statue inside, an amphora and olive branches at its foot" 3205
shr unholy "a small gothic wayside shrine: a black stone pointed arch with iron spikes and a stone gargoyle on top, a red glowing lantern hanging inside, dripping red candles on its steps" 3206
shr undead "a small ruined necropolis wayside shrine: a cracked grey stone altar with a stack of skulls and bones under a broken stone arch, sickly green glowing candles, dead roots growing around it" 3207
T="text, objects, sky, grass, windows, perspective"
img farmhouse/thatch "front view of a thatched roof, dense layered golden brown straw in even rows, $F" "$T" 3211
img farmhouse/plaster "front view of a wall of old cream lime plaster with subtle stains and hairline cracks, $F" "$T" 3212
img farmhouse/terracotta "front view of a roof of overlapping terracotta barrel roof tiles in even rows, $F" "$T" 3213
img farmhouse/slate "front view of a roof of overlapping dark blue grey slate tiles in even rows, $F" "$T" 3214
img farmhouse/turf "front view of a roof of old weathered grey wooden shakes with patches of moss and snow, in even rows, $F" "$T" 3215
img farmhouse/darkplaster "front view of a wall of dirty grey crumbling plaster with damp stains and patches of old brick, $F" "$T" 3216
echo BATCH32 IMAGES DONE
