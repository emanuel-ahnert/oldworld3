#!/usr/bin/env bash
# Builds the release: one self-contained executable per platform, the game data embedded
# (Godot export, game/export_presets.cfg): dist/oldworld3-<version>-windows-x86_64.exe and
# dist/oldworld3-<version>-linux-x86_64. Download and run; nothing to unpack. Needs the Godot 4.7.2 export templates
# (Editor → Manage Export Templates, or the official templates .tpz unpacked into
# ~/.local/share/godot/export_templates/4.7.2.stable/).
#   tools/release.sh            # version from game/project.godot (config/version)
# The Linux template with debug symbols: tools/build_template.sh (once per engine version).
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
cd "$root"
version=$(sed -nE 's/^config\/version="([^"]+)"/\1/p' game/project.godot)
[ -n "$version" ] || { echo "no config/version in game/project.godot" >&2; exit 1; }
"$root/tools/import.sh"
rm -rf dist
mkdir -p dist
godot --headless --path game --export-release "Linux" "../dist/oldworld3-$version-linux-x86_64"
godot --headless --path game --export-release "Windows" "../dist/oldworld3-$version-windows-x86_64.exe"
chmod +x "dist/oldworld3-$version-linux-x86_64"
# The Linux build's debug symbols (tools/build_template.sh): beside the binary in dist/, under
# the name the binary looks for (its gnu_debuglink), and kept per version in the cache, to read
# a crash's core dump (copy it next to the game, then coredumpctl debug). Not uploaded.
tpl=$HOME/.local/share/godot/export_templates/$(godot --version | sed -E 's/^([0-9.]+)\.stable.*/\1/').stable
if [ -f "$tpl/linux_release.x86_64.debugsymbols" ]; then
  cp "$tpl/linux_release.x86_64.debugsymbols" dist/godot.linuxbsd.template_release.x86_64.debugsymbols
  mkdir -p "$HOME/.cache/oldworld3/symbols/$version"
  cp "$tpl/linux_release.x86_64.debugsymbols" "$HOME/.cache/oldworld3/symbols/$version/godot.linuxbsd.template_release.x86_64.debugsymbols"
else
  echo "warning: the official Linux template (no debug symbols): run tools/build_template.sh" >&2
fi
ls -lh dist/oldworld3-*
