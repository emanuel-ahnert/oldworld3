#!/usr/bin/env bash
# Builds the Linux release export template from the Godot source at the engine's own tag, with
# debug symbols in a separate file, and installs it in place of the official one (which has
# none: a crash's core dump showed nothing but addresses). The game binary stays as small as
# before (symbols stripped into the .debug file); gdb and coredumpctl find the .debug file
# when it lies next to the binary (gnu_debuglink), whatever the binary is called.
#   tools/build_template.sh      # once per engine version (an hour or so); then tools/release.sh
# The engine gets our fixes first (tools/godot/*.patch: shadows' edges that keep still far from
# the world's origin). The Windows build uses the official template, without them.
# The source and the build stay in ~/.cache/oldworld3/godot; scons comes in a venv there.
set -euo pipefail
ver=$(godot --version | sed -E 's/^([0-9.]+)\.stable.*/\1/')          # e.g. 4.7.2
cache=${OLDWORLD3_CACHE:-$HOME/.cache/oldworld3}
src=$cache/godot-$ver
tpl=$HOME/.local/share/godot/export_templates/$ver.stable
mkdir -p "$cache"
if [ ! -x "$cache/scons-venv/bin/scons" ]; then
  python3 -m venv "$cache/scons-venv"
  "$cache/scons-venv/bin/pip" install --quiet scons
fi
if [ ! -d "$src" ]; then
  git clone --depth 1 --branch "$ver-stable" https://github.com/godotengine/godot.git "$src"
fi
patches=$(cd "$(dirname "$0")/godot" && pwd)
cd "$src"
# Our own fixes to the engine (tools/godot/*.patch), each put on once.
for p in "$patches"/*.patch; do
  git apply --reverse --check "$p" 2>/dev/null || git apply "$p"
done
# production: the official builds' settings (no LTO: an hour less, a few % at most)
"$cache/scons-venv/bin/scons" platform=linuxbsd target=template_release arch=x86_64 \
  production=yes lto=none debug_symbols=yes separate_debug_symbols=yes -j"$(nproc)"
bin=bin/godot.linuxbsd.template_release.x86_64
[ -f "$bin" ] && [ -f "$bin.debugsymbols" ] || { echo "build left no $bin(.debugsymbols)" >&2; exit 1; }
mkdir -p "$tpl"
[ -f "$tpl/linux_release.x86_64.official" ] || cp "$tpl/linux_release.x86_64" "$tpl/linux_release.x86_64.official"
cp "$bin" "$tpl/linux_release.x86_64"
cp "$bin.debugsymbols" "$tpl/linux_release.x86_64.debugsymbols"
echo "installed $tpl/linux_release.x86_64 (+ .debugsymbols)"
