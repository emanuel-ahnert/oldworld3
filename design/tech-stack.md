# Tech Stack

> Part of the [Oldworld3 design docs](game-design.md).

## 1. Engine and Language

- **Godot 4.7.2** (stable, official build), on the PATH as `godot`. Chosen because it brings
  terrain collision, shadows, animation blending, physics, navigation, LOD and a UI system.
  The Linux release runs on our own build of it (`tools/build_template.sh`) with `tools/godot/*.patch`:
  shadow edges that keep still far from the world's origin.
- **Typed GDScript.** No extra toolchain, the best documentation, runs headless without setup.
  If generation or simulation code becomes too slow, only that part moves to C# or a
  GDExtension.
- **Renderer:** Forward+ (the Mobile renderer was slower on the laptop's Vega 8, section 7).

## 2. Project Layout

```
oldworld3/
├── design/              design docs (this folder); prompts/ holds the briefs
├── docs/screenshots/    the README's pictures
├── game/                the Godot project (project.godot)
│   ├── assets/          imported game assets, made by tools/
│   ├── scenes/          title.tscn, main.tscn
│   ├── scripts/
│   │   ├── main.gd      the game's scene, and the test switches
│   │   ├── world/       terrain, zones, towns, dungeons, spawning, weather
│   │   ├── player/      the hero: classes, abilities, input, camera
│   │   ├── enemies/     enemy kinds and behaviour
│   │   ├── character/   humanoid bodies, gear, animation
│   │   ├── combat/      rules: stats, damage (no rendering)
│   │   ├── items/       items, quests, mail
│   │   └── ui/          HUD, menus
│   └── shaders/
├── tools/
│   ├── pipeline/        Blender scripts: bodies, gear, weapons, buildings, creatures
│   ├── audio/, icons/, title/, textures/   sounds and music, icons, loading pictures
│   ├── run.sh           start the game (desktop 9, fullscreen) — used by VS Code
│   ├── shot.sh          scripted test run with a screenshot on a hidden workspace
│   ├── bench.sh         frame-rate benchmark
│   ├── castle_look.sh   castles of several seeds side by side
│   └── release.sh       the Linux and Windows builds, into dist/
├── game_src/            generated sources before processing (gen3d outputs, manifests)
└── spike/               work files of the pipeline (mostly not in git)
```

## 3. Conventions

- Scenes and resources as text (`.tscn`, `.tres`); everything editable without the editor.
- Gameplay rules (damage, abilities, XP, world generation) are plain GDScript classes without
  nodes where possible, deterministic with seeded RNG, testable headless.
- Content as data: abilities, enemies, items and zone types are constant tables in the scripts
  (`Player.ABILITIES_<CLASS>`, `EnemyData`, `Items`, `ZoneTypes.TYPES`).
- Generated assets keep a manifest entry (prompt, seed, job id, post-processing), see
  [asset-pipeline.md](asset-pipeline.md#5-asset-manifest).
- **Threads:** worker threads compute data only (arrays, noise, positions). Anything that makes
  rendering or physics objects (meshes, materials, multimeshes, shapes, `load()` of models)
  happens on the main thread. Doing that on a worker deadlocked against the renderer. Zones are the exception: one at a time, a zone is built whole on a worker
  (`Zone.compute`, then its `build_step`s, outside the scene tree, pausing for frames) and
  attached on the main thread a little per frame (`ZoneManager`). The main thread never blocks
  in `WorkerThreadPool.wait_for_task_completion` on a builder that is still running: a
  rendering call that needs an answer (a ShaderMaterial's `duplicate()`, say) waits for the
  main thread to run the rendering server's queue, so the two waited for each other (0.58.0
  froze for good on "save and back to the title"). `ZoneManager._wait_for` polls and calls
  `RenderingServer.force_sync()` meanwhile.

## 4. Running

- **VS Code:** Run and Debug → **"Oldworld3 (desktop 9, fullscreen)"**. It runs
  `tools/launch.js` (Node, from mise), which starts `tools/run.sh` and exits when the game
  exits, so the debug session ends with the game; the stop button stops the game. `run.sh`
  imports changed assets, sets a Hyprland window rule (window class `Oldworld3`, the project
  name) so the game opens fullscreen on workspace 9 (`OLDWORLD3_WORKSPACE` overrides it), then
  starts Godot. The Godot boot splash is off; the game shows its own loading text while the
  world is generated.
- **Terminal:** `tools/run.sh` (same thing), or `godot --path game` for a plain window.
- **Test runs:** `tools/shot.sh out.png [frames] [game args]` runs the game on a hidden
  workspace (`special:oldworld`), waits the given number of frames, saves a screenshot and quits.
  It renames the window class to `Oldworld3 test` for the run (through `game/override.cfg`), so
  test runs never land on workspace 9 or take focus.
- Game command line arguments (after `--`): `--seed N`, `--shot <png>`, `--frame N`,
  `--class C`, `--level N`, `--start LAND`, `--pos X,Z`, `--time 0..1`, `--quality Low|Medium|High`,
  `--autowalk`, `--cam-yaw DEG`, `--zoom M`, `--bench SECONDS`, and many tests of single features
  (`main.gd`; the other documents name theirs).
- **Benchmark:** `tools/bench.sh [seconds] [forward_plus|mobile] [game args]`; `MSAA=1` or
  `FXAA=1` in the environment test those settings.

## 5. Testing

- There are no unit tests. Features are checked by scripted runs of the game itself: a test switch in
  `main.gd` sets the scene up and prints what happened.
- Visual checks: `tools/shot.sh`, screenshots looked at after every visible change.

## 6. Saving

One JSON file per hero in `user://save/` (Godot's user data directory for the project; test runs have
one of their own), written whole by `Game.write_save` (see
[game-design.md](game-design.md#8-save-system)), and `mail.json` for the letters between heroes. Writes
go to a temp file that is renamed over the old one, so a crash can't corrupt a save. A save carries a
`version` and the `zone_size` it was made with; older ones are brought up to date on loading
(`Game._rezone`, `_rescale`, `_reslot`).

## 7. Performance (target: 60 FPS at 1080p on Vega 8)

The laptop is limited by pixels (fill rate), not by geometry or shadows. Quality levels
(`GameMenu.QUALITY`, chosen in the options; a release starts on High, a run from the source on Low):

| Quality | Render scale | Smooth edges (MSAA) | Sun shadows | Contact shade (SSAO) | Vegetation seen to |
|---------|---:|---|---|---|---:|
| Low | 0.6 | off | none (blobs under the figures) | no | 100 m |
| Medium | 0.75 | off | to 45 m, 2 zones | yes | 160 m |
| High | 1.0 | 4x | to 70 m, 4 zones, soft edges | yes | 160 m |

The zones are the shadow map's (`GameMenu.shadow_zones`): with two, everything from 7 m off lies in cells of
8 cm, and the edges jump in stairs whenever the sun moves on (every 1.2 s); four cost 22.4 to 21.6 FPS.

"Smooth edges" in the options (off, 2x, 4x) overrides the quality's. FXAA is always on, but it only sees the finished
picture: details finer than a pixel (roof tiles, palisades some way off) flicker with every step. Measured with
`--aa-test` on a tiled roof 45 m off, the camera moved by less than a pixel, as the share of its pixels that jump and
the GPU's time for a frame on the Vega 8: FXAA alone 22.8% (52.6 ms), MSAA 2x 10.2% (67.3), 4x 6.0% (82.4), TAA 1.8%
(83.5; not used: it smears what moves), FSR 2 7.2% (80.4).

Below 1.0 the picture is scaled up with FSR. `--scale`, `--shadow-dist` and `--view` override single
values. Measure with `tools/bench.sh 12` (hidden window, vsync off, the hero runs through the start area).

What the first measurements taught (2026-11-13; the game has grown since, so only the
comparison counts): MSAA is expensive (off: 20.5 to 23.4 FPS), FXAA is cheap (36.1 to 34.3), a render
scale of 0.75 instead of 1.0 gave a third more, sampling rock and dirt in the terrain shader only where
they show gave half again as much, shorter shadows and view distances next to nothing, and the Mobile
renderer was slower than Forward+.
