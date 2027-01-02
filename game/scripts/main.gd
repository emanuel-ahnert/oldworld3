extends Node3D
## Builds the v1 world: environment, Grassland terrain, vegetation, the hero and the HUD.
##
## Command line (after `--`):
##   --seed N          world seed (default 1)
##   --shot <png>      save a screenshot after --frame frames (default 120), then quit
##   --frame N
##   --autowalk        the hero runs forward (test runs)
##   --pos-log         test: the hero's position every 30 frames (stuck on steps?)
##   --dnd-test        test (Necropolis, --dungeon): a death knight boss's Death and Decay under the hero
##   --river-swim      test: in the start zone's river where it's deepest
##   --swim-log        test: every second how far out to sea he is and the water's drag on him
##   --sprint          ... and sprints (test runs)
##   --cam-yaw DEG     camera angle around the hero (test runs)
##   --zoom M          camera distance (2–15, default 6)
##   --class C         warrior (default), mage, rogue, priest, paladin, warlock, hunter, shaman, druid
##   --level N         start at level N (test the warrior's later abilities)
##   --no-enemies      an empty world
##   --mute            no sound
##   --lineup          test: all classes side by side
##   --kill-at F       test: the nearest enemy dies at frame F
##   --swing CLIP      test: play a one-shot (attack1, strike, hit, cast...) every 50 frames
##   --burst N         test: also save N pictures every --burst-step frames before the shot
##   --view-sweep DEG  test (with --burst): the camera DEG further round every third picture; of the
##                     three one with everything, one without SSAO, one without shadows
##   --gamble-test     test: five gambles on weapon bases (printed)
##   --press-id ID     test: ability ID on key 1, pressed from --press-at N (default 450) until it goes
##   --fight KIND      test: start next to the nearest group of KIND and fight automatically
##                     (dragon: any dragon; with --rare-all one is in every Grassland zone)
##   --breath-at F     test: at frame F the nearest dragon breathes (DragonBreath)
##   --strip           test: no armor worn (the plain clothes under it)
##   --nohelp          the HUD without the controls list (screenshots)
##   --slot6 ID        test: put ability ID on key 6 (with --press 6)
##   --walk-at F       test: walk forward from frame F on (after a cast)
##   --eye-go          test: the Eye of Kilrog driven forward till it is gone ("EYEGO"; --eye-jump: it jumps on the spot instead)
##   --eye-log         test: the Eye of Kilrog's, the hero's and the camera's positions each second
##   --casts ID@F,...  test: use ability ID (on key 1) at frame F, for each in turn (screenshots)
##   --nobot           test (--fight): target the group but don't fight (use --press)
##   --load-log        test: the frame rate every half second, with what the zones' loader is at ("LOAD")
##   --hold M          test (--fight): the group stands stunned, the hero M m away
##   --gear RARITY     test: wear a full set of generated gear of the hero's level
##   --class-head      test: wear the class's own headgear (the Ranger's Hood, ...)
##   --whirl           test: Whirlwind at frame --press-at (default 100), full rage (--level 12)
##   --walk-to X,Z     test (with --champion-log): the way the champions' reach map found from the
##                     village to the zone-local spot X,Z (~ through water), every 6th step
##   --walk-png PATH   test (with --champion-log): the reach map as a picture (red: out of reach)
##   --kite            test (Labyrinth, with --dungeon): the hero runs from cell to far cell on
##                     the route grid (looking back 2 s in every 10), the nearest 4 monsters
##                     chasing; prints STUCK for a chaser free to move that made under 0.5 m a
##                     second for 3 s running, KITE every 5 s (--maze-rock-only: the monsters'
##                     maze way as before, round the rock only)
##   --chase-from X,Z  test: the nearest enemy starts at X,Z and chases the hero (pathfinding;
##                     --chase-kind K: the nearest of kind K; in a dungeon X,Z are its own)
##   --strafe-at F     test: from frame F strafe left (ending a Whirlwind first)
##   --pos X,Z         start position (default: in front of the plaza)
##   --hill-chase      test: on a slope near the start the nearest enemy chases the hero up it
##                     (--hill-min/--hill-max: the slope as normal.y; --hill-charge: the hero
##                     below charges the enemy up the hill); prints distance and heights
##   --cam-pitch DEG   test: camera pitch (positive looks up; the moon: --time 0.02 --cam-pitch 35)
##   --wind S          test: the wind at S m/s, held (--wind-dir DEG: its way, 0 toward +x)
##   --lineup-cuisses  test (--armor-lineup): a sixth man in plate legs without the skirt
##   --lineup-move S   test (--lineup): every class plays gait S (run, walk) on the spot, side-on
##   --to-north        test: run through the start zone's north crossing
##   --zone X,Z        start in that zone of the grid (e.g. 0,-1: north of the start)
##   --harbor          test: on the pier of the nearest harbour town, facing out along it
##   --beach           test: on the beach of the nearest sea zone beside land, facing the sea
##                     (with --start ocean: the waves, the wash and the wet sand)
##   --river           test: on the start zone's river bank, looking downstream (--feature river)
##   --river-mouth     test: the same near its end, where it runs into its lake or the sea
##   --birds           test: birds with short rests, that go for the hero at every chance ("BIRD"); with
##                     --birds-test hit in the woods, then cleaned each way ("BIRDS"); --birds-show: all
##                     kinds side by side; --soiled: hit already
##   --worm            test: in the start zone (--start north puts the hero elsewhere: give a desert), at the
##                     sandworm's hunting ground (--worm-dist M from its middle, 12); --worm-now: it hunts at once
##                     anywhere; --worm-show: it shows itself; --worm-bot: the hero dodges and fights it;
##                     --worm-stand: he just stands; --worm-hp K: it starts with that share of its health; --worm-out DIR: a picture every --worm-every N frames
##                     (from the first strike's warning on); --worm-log
##   --bench SECONDS   run forward with vsync off and print the average FPS, then quit
##   --at-lair         test: start 14 m in front of the start zone's dungeon entrance, facing it
##   --dungeon         test: go into the start zone's first dungeon (--dungeon-at X,Z: then to
##                     that spot inside; --dungeon-boss N: in front of boss N's chamber, or
##                     --boss-dist D m in front of the boss himself; --no-ward: the king unwarded)
##   --crypt-view K    test (with --dungeon): in front of the Mausoleum's or the pyramid tomb's first niche of
##                     kind K (loculi, ossuary, tomb; sarcophagus, false_door, canopic, statue,
##                     chest) or number K, facing it (--crypt-side, --crypt-yaw; --crypt-back M:
##                     that far in front of it, default 1.1)
##   --dungeon-calm    test (with --dungeon): the dungeon's monsters stand still (stunned)
##   --rush-dodge      test (with --dungeon): the hero steps aside before each Bull Rush
##   --thread-test     test (Labyrinth): walks 10 m in and back, prints the thread's length
##   --dungeon-log     test (with --dungeon): the hero's health and the nearest monster, every 100 frames
##   --dungeon-mob K   test (with --dungeon): all the dungeon's monsters (not the bosses) of kind K
##   --no-hero         test: the hero unseen (screenshots of a place)
##   --grass M         test: dense short grass out to M m (0: none; default by the quality)
##   --no-ssao         test: no contact shade (before/after shots)
##   --water-debug N   test: the water drawn as a diagnostic (shaders/water debug_view: 1 chunk, 2 depth, 3 foam, 4 shore, 5 bed)
##   --storm [L]       test: the zone's weather at once (sandstorm, rain; level L, default 1), and it stays
##   --no-storm        test: no weather (no sandstorms, no rain)
##   --pet-log         test (hunter): the beast's level, health, stats, distance and foe every 2 s;
##                     --pet-die: it falls once, after about 12 s; --pet-attack: Pet Attack on the nearest
##                     bystander, once, after about 7 s; --pet-switch: the hero targets the enemy in the
##                     fight farthest from the beast (moved 25 m off it), once the beast fights (the beast stays on its foe)
##   --no-quests       test: drop every quest after 3 s (the minimap's dots in their own colours)
##   --town-tour       test: a camera going round the zone's town houses, a new one every 12 frames,
##                     no HUD (with --frame 46+12N --burst N --burst-step 12: a picture each);
##                     --tour-from I, --tour-yaw DEG, --tour-dist F,  --tour-h M, --tour-look M (the camera, the point looked at), --tour-only grave/crypt,barn/north
##   --weather-demo    test: the zone's weather round quickly, over and over (calm 25 s, rising
##                     8 s, 25 s at its height, clearing 8 s; soaking 12 s, drying 20 s)
##   --dungeon-empty   test (with --dungeon --dungeon-bosses): no bosses either
##   --step-test CM,.. test (with --autowalk): low boxes that high in his way, 5 m apart, and how high he gets ("STEP")
##   --nav-png PATH    test (with --dungeon): the monsters' route grid as a picture (white open, grey
##                     rock clear of a body's width but a prop in the way, black rock; red the
##                     --nav-mark X,Z spot, local), 4 px a cell
##   --lair-quest      test: the start zone's lair quest is on
##   --keys-test DEG   test: facing DEG degrees, he walks each way in turn (forward, back, left,
##                     right, then a jump) 40 frames from where he stands; "KEYS" how far he got
##                     (--exact-pos X,Y,Z: put exactly there first, not dropped onto the ground)
##   --farm-test N     test: the hero by the nearest farm, time 4×; at frame N how close its
##                     farmers came ("FARM ...": least distance, share under 0.8 m)
##   --dr-test         test (with --dungeon): crowd control on the nearest boss and a monster,
##                     the times each got ("DR ...": diminishing returns on bosses only)
##   --pig-first, --raid-first  test: every farm has that trouble first (else they take turns)
##   --farm-quest      test (with --at-farm --print-speech): the farmer's quest: the hero by the farmer (frame 100),
##                     a wrong pig killed (300), the quest's pig (420); the farmers and the quest printed
##   --library-test    test (with --dungeon --library): the hero in front of the library's bookshelf
##                     (frame 45); "BOOKQ" the quests after (--print-speech: what he says)
##   --book-wizard     test: a book's quest at frame 30, the hero by the start town's wizard (frame
##                     60); "BOOKQ" the quests and money after
##   --story ID        test: every zone has this story (Stories; "none": none)
##   --name-report     test: the start zone's named people and names borne twice ("NAMES"), then quits
##   --story-log       test: each step's place, level and distance
##   --story-test      test: plays the main story to its end by itself (story_test.gd): "STORYTEST DONE" or "STUCK"
##     --story-at N    from step N on; --story-to N: goes to step N's place (--story-off M beside it) and stays
##     --story-see M   after the end stays M beside the last step's place, or "gate", "fountain" (pictures)
##     --story-drop    drops each step once in its middle
##   --world-map N     test: the world map open, every zone up to N from the start one visited
##   --hub X,Z         start at X,Z from the middle of the zone's first settlement
##   --at-lamp         test (--start desert): start 14 m from the zone's golden lamp, facing it
##   --at-house X,Z    test: before the start zone's first farmhouse, X,Z in its frame; --house-open: door open
##   --raid-kill F     test (with --side-test raid): the raiders die at frame F; --raid-away: he goes far off at 100; --raid-pay N: the farmer's pay
##   --children-log    test: what the town's children do; --children-close: the hero beside them
##   --child-lineup    test: the boy and the girl beside a grown-up
##   --shrine-front    test (with --at-shrine): before the shrine's front
##   --stealth-time    test: how long the first frames in stealth take; --no-warm-up: without the shaders' warm-up
##   --mail-test       test: at the mailbox, things sent and received; --mail-look: only a look at it
##   --staff-test      test: a staff's stats against a one-handed weapon's and an orb's
##   --cc-icons A,B   test: these abilities on an enemy in front of him, one every 150 frames; "CCICON" what it shows
##   --hunt-order      test: the zone's hunts in their order ("HUNTS": elites +1000)
##   --round-test X,Z  test: a bandit chases the hero round what stands at X,Z, from all sides ("ROUND")
##   --stab-test T    test: the off hand's strikes (thrust, chop, chop,both), one every 60 frames
##   --watch-near M    test: the enemies within M m each second ("NEAR"), and the solid bodies there
##   --doll-drag PX    test (with --bags): the paper doll dragged PX pixels to the right at frame 90 ("DOLL")
##   --shimmer-test    test (with --shot): how much the hero's clothes flicker, the camera creeping round the
##                     hero at six distances ("SHIMMER", less is calmer); a picture of each beside the shot
##   --totem-spots     test (with --dungeon): where totems would rise from 150 places in there: how many in the rock
##                     or a prop, or out of his sight ("SPOTS")
##   --bloodlust-test  test (a shaman, level 16): Bloodlust's speeds, its cooldown after kills, Stormbringer's chain of kills ("LUST")
##   --strikes CLIPS   test (with --enemy-lineup, --lineup-dist, --strikes-out DIR): pictures of an enemy's blows
##   --birds-run still|on|stop   test (with --birds): he stands, runs on, or stops when one lets go ("BIRD hit", "missed")
##   --birds-log       test: the birds about, every 60 frames ("BIRDS here")
##   --shade-test [fall]   test (a priest): Shadow Form's black through the close camera's fade, or a real fall ("SHADE")
##   --suffer-test [look]  test (a priest, level 10 or more): Suffering's damage, cost and cooldown ("SUFFER"; look: cast at frame 100 only, for pictures)
##   --reflect-test    test (a paladin, --dmg-log): 100 hits taken under Retribution Aura, Holy Shield and a reflecting ward,
##                     then 100 blows with Holy Seal, for each orb's enchantment ("REFLECT", "PROC")
##   --resist-test     test (a priest, level 12 or more): what enemies' types do to his Dark spells, in and out of Shadow Form ("RESIST")
##   --dark-ward [look] test (the same): Ward of Darkness ("DARKWARD"; look: cast at frame 160, hit at --ward-hit F, for pictures)
##   --rot-test        test (a priest, level 12 or more): Mind Rot's stacks and what they add ("ROT")
##   --daze-test       test: which hits from behind daze the hero, without and with Aspect of the Cheetah ("DAZE")
##   --buff-left ID@S@F,... test: from frame F on the hero's buff ID has S seconds left
##   --fire-kill-test  test (a mage, level 12): Firestarter's seconds off Blastwave ("FIREKILL")
##   --cast-death KIND test: three of KIND killed at frame 60 on, in the middle of a cast, lie as the dead do ("CASTDEATH")
##   --command-test    test (a priest, level 20): Dark Command ("COMMAND")
##   --overload-test   test (a shaman, level 16): Elemental Focus and Elemental Overload ("OVERLOAD")
##   --storm-test      test (a shaman, level 16): Lord of Thunder and Stormbringer over 500 blows, the shields ("STORM")
##   --cast-test KINDS test: foes "kind[:champion|:boss],..." before a hero who doesn't die; with --cast-log their
##                     spells and mana ("CAST"); --cast-break: the last one's casts broken off three ways; --cast-sum DEF,RES:
##                     the foes at the hero's level against that much Defense and Resistance, what each did to him so far
##   --weapon-test     test (a shaman, level 16): Windfury and Flametongue Weapon, one at a time, their procs over many
##                     blows and spells ("WEAPON"; --weapon-look windfury|flametongue|proc: only the look, from frame 90)
##   --autorun-test    test: autorun switched on with Shift held, Shift let go, tapped again ("AUTORUN")
##   --aura-up M       test (--aura): set M m higher (onto the bridge over him)
##   --aura ID         test (a paladin): that aura on, his speed and stamina every 30 frames ("SEAL aura")
##   --on-road         test: the hero on the straightest stretch of road near, looking along it ("ROAD")
##   --far M           test: how far the world is drawn, instead of the quality setting's
##   --crate-test      test (with --pos X,Z by a camp): can the hero get out from every spot round its crates ("CRATES")
##   --slope-look      test: a dying soldier, a chest, a crate and a targeted bandit on the steepest hillside near
##   --text-test       test: bursts of combat text over three spots before the hero and over him; how much of it
##                     lies on other text ("TEXT", every 60 frames)
##   --presence-test   test (a paladin): Commanding Presence's extra strikes, Judgment of Justice ("PRESENCE"; with --dmg-log; --wrath: under Holy Wrath, "WRATH")
##   --consecration-test [slope]  test (a paladin): Consecration, on a hillside ("CONSECRATION")
##   --wrath-look      test (a paladin, level 16): Holy Wrath cast at frame 80, no fight (--wrath-end F: over at frame F)
##   --exorcism-test   test (a paladin): Exorcism (or ID absolution, judgment_hammer, divine_shield; --foe-at M; --dodger: it dodges all it can; --kill: one that kills; --foe-kind KIND: the nearest of that kind) at a monster 9 m off ("EXORCISM")
##                     (--envoy: with Envoy of Light; --procs: from frame 90 cast 60 times over, a Storm Orb's enchantment on the weapon;
##                     --sealed: 600 blows each with Holy Seal, Seal of Wisdom, none instead;
##                     with --dmg-log "PROC storm" each time it goes off)
##   --seal-look       test (a paladin): the seals cast and a blow, for pictures ("SEAL look")
##   --seal-test       test (a paladin): the seals, one at a time, their mana; a Flash of Light ("SEAL")
##   --travel-test X,Z test: teleported to that zone, with the loading picture; --by-death: waking there
##   --side-test T     test: side quest T (bottle, soldier, idol, wrappings, hides, ore, caravan, raid,
##                     kidnap) in the start zone, driven through; "SIDEQ" the quests, bags, money
##   --lamp-test       test (--start desert): the zone's golden lamp: its djinn woken, slain, the
##                     lamp sold to the merchant; "LAMPQ" the quests and bags (--lamp-log: where it lies;
##                     --lamp-close: the djinn beaten, the camera close over the lamp)
##   --figure-test     test: the hero 4 m from the zone's golden figure, facing it (frame 40), on it
##                     (frame 100), then by the merchant (frame 200); "FIGUREQ" the quests and bags
##                     (--figure-calm: the camp's people stunned; --figure-full: the bags full first;
##                     --figure-close: 2 m off, the camera close)
##   --rock-test       test (with --pos): the hero pressed against the nearest boulders and trunks from every side,
##                     how often he then can't move at all ("ROCK"; World.BODY_MARGIN)
##   --stance-test     test (warrior): auto-attack on at a monster 15-35 m off, all stunned (no fight)
##                     (frame 60); "STANCE" the two-handed hold at frame 200 (0: carried in one hand)
##   --loot-log N      test: N different items looted at frame 30 (the loot window), and money
##   --rain-title-test N  test: Hellfire Rain 8 m ahead at frame N, back to the title 20 frames
##                     later while its meteors fall; "RAIN-TEST alive" 4 s after
##   --title-test N    test: at frame N the zone across the nearest border starts building, and
##                     as soon as its terrain is going in (--title-step S: after S build steps)
##                     the game goes back to the title screen; "TITLE-TEST alive" 2 s later
##   --shadow-steps "BIAS,NORMAL_BIAS,BLUR,SPLITS,DIST,QUALITY;..." test (with --burst): the sun's shadow settings, another every 3 pictures
##   --aa NAME         test: msaa2, msaa4, msaa8, smaa, taa, fsr2 or ss2 (twice the resolution each way) in place of FXAA alone
##   --aa-test DIR    test (with --eyes): each of them in turn, 8 pictures a view in DIR with the camera moved by
##                     less than a pixel, and what a frame costs the GPU ("AA")
##                     (--aa-list NAME,...; --aa-from-hero: the views from the hero's feet, in his axes)
##   --eyes "EX,EY,EZ,LX,LY,LZ;..." test (with --burst): picture i from world point E looking at L
##   --river-info      test: the hero's zone's river, its last 22 points (level, width, ground),
##                     and the lakes within 200 m (--ground-map: the ground round its end, cm over
##                     the lake's level, * outside the lake's water)
##   --mouth-survey R  test: every river mouth in the zones within R of the start (terrain data
##                     only): its strip over the lake, its last 60 m, holes in the water by it
## Quality (defaults tuned for the Vega 8 laptop, see design/tech-stack.md):
##   --scale F         3D render scale with FSR upscaling (default 0.75; 1.0 = native)
##   --shadow-dist M   sun shadow distance (default 45)
##   --view M          view range of trees, bushes and rocks (default 160)

var args := {}
var player: Player
var hud: Hud
var _frame := 0
var _farm: Farm                      ## --farm-test
var _farm_min := INF
var _farm_frames := 0
var _farm_close := 0
var _fighting := false
var _maze_chaser: Node = null         ## test (--maze-chase)
var _lineup_e: Array = []              ## test (--enemy-lineup)
var _boulder := Vector3.INF            ## test (--boulder-test)
var _min_hp := 1.0            ## test fights: the hero's lowest health (fraction)
var _chaser: Enemy                ## test (--chase-from)
var _kite_goal := Vector3.INF     ## test (--kite): the far cell the hero runs to
var _kite_seen := {}              ## test (--kite): each chaser's position a second ago
var _kite_stuck := 0
var _kite_frozen := 0
var _kite_false := 0
var _chase_start := 0.0
var _taken := {}              ## test fights: source -> [damage, hits, biggest hit]; "healed"
var zones: ZoneManager
var _env: Environment
var _menu: GameMenu
var _sky: ProceduralSkyMaterial
var _daynight: DayNight
var _bags: Inventory
var _sun: DirectionalLight3D
var _last_save := 0.0
var _saved_pos := Vector3.ZERO
var _bench_start := -1.0
var _tour_i := 0
var _rupture_evis := 1.0
var _rupture_hp := 0
var _guard_test_e: Enemy
var _tour_next := 150
var _bench_frames := 0


func _ready() -> void:
	Game.use_cursor(true)
	# Closing the window: Game.quit (_notification). Set here too: a start with arguments skips
	# the title, and the engine then quit on its own at once, waiting at exit for a zone still
	# being built (the window hung after closing).
	get_tree().auto_accept_quit = false
	_parse_args()
	_setup_input()
	Enemy.steering = not args.has("no-steer")
	Enemy.pathing = not args.has("no-path")
	if args.has("staff-grip"):          # test: "x,y,z,rx,ry,rz" (the staff's hold)
		var g: PackedStringArray = String(args["staff-grip"]).split(",")
		Humanoid.STAFF_GRIP = Vector3(float(g[0]), float(g[1]), float(g[2]))
		Humanoid.STAFF_TILT = Vector3(float(g[3]), float(g[4]), float(g[5]))
	if args.has("whirl-at"):
		CharAnimator.WHIRL_AT = float(args["whirl-at"])     # test: the Whirlwind pose's frame
	if args.has("zone-info"):
		# Test: "x,y,seed;..." -> each cell's region, name and difficulty for that world seed.
		for spec in String(args["zone-info"]).split(";"):
			var f := spec.split(",")
			var zc := Vector2i(int(f[0]), int(f[1]))
			var zt := ZoneTypes.type_at(zc, int(f[2]))
			var zn := ZoneNames.make(ZoneTypes.TYPES[zt].names, hash([int(f[2]), zc.x, zc.y]), String(Stories.person(Stories.of(zc, int(f[2])), zc, int(f[2])).get("full", "")))
			print("ZONEINFO %s|%s|%s|%d|town %s" % [spec, zt, zn, ZoneTypes.difficulty(zc), ZoneNames.town(ZoneTypes.TYPES[zt].names, hash([int(f[2]), zc.x, zc.y]), zn)])
	if args.has("champions"):
		# Test: "x,y;x,y;..." -> each cell's champion (the zone built off-screen), then quit.
		for spec in String(args.champions).split(";"):
			var f := spec.split(",")
			var z := Zone.new()
			z.build(Vector2i(int(f[0]), int(f[1])), int(args.get("seed", Game.seed)))
			var champs := z.enemies.filter(func(e): return e.champion != "").map(func(e): return e.champion)
			var kinds := {}
			for e in z.enemies:
				kinds[e.kind] = int(kinds.get(e.kind, 0)) + 1
			print("CHAMPION %s %s %s %s" % [spec, z.type, champs, kinds])
			z.free()
		get_tree().quit()
		return
	if args.has("water-debug"):
		Terrain.water_debug = int(str(args["water-debug"]))
	if args.has("feature"):
		Terrain.force_feature = str(args.feature)       # test: this landscape feature in every zone
	var seed := int(args.get("seed", Game.seed))
	Game.seed = seed
	_setup_environment()
	_setup_quality()
	if args.has("border"):
		ZoneBorder.force = str(args.border)             # test: every border that can be is this (river|forest|gorge|pass|gate|arch)
	if args.has("border-check"):
		_border_check(int(str(args["border-check"])) if str(args["border-check"]).is_valid_int() else 1, seed)
		get_tree().quit()
		return
	var audio := Audio.new()
	audio.name = "Audio"
	add_child(audio)
	if args.has("shot") or args.has("bench") or args.has("mute"):
		AudioServer.set_bus_mute(0, true)     # test runs are silent

	World.root = self
	Stories.force = String(args.get("story", ""))         # (test: --story ID | none)
	World.enemies.clear()
	var vq: Dictionary = GameMenu.QUALITY[String(args.get("quality", GameMenu.load_quality()))]
	World.view_range = float(args.get("view", vq.view))
	zones = ZoneManager.new()
	zones.name = "Zones"
	zones.world_seed = seed
	zones.with_enemies = not args.has("no-enemies")
	add_child(zones)
	World.zones = zones

	# The start zone: chosen on the title screen (a new game), from the save, or a test's --start.
	if args.has("start"):
		Game.home = ZoneTypes.nearest(String(args.start), seed)
	var hm: Array = Game.loaded.get("home", [])
	if args.has("start"):
		pass                               # (test, with --continue: the saved hero in that land instead)
	elif hm.size() == 2:
		Game.home = Vector2i(int(hm[0]), int(hm[1]))
	elif not Game.loaded.is_empty():
		Game.home = Vector2i.ZERO          # saves from before start zones existed
	if args.has("home"):                   # (test: the start zone's cell, X,Z)
		var hc: PackedStringArray = String(args.home).split(",")
		Game.home = Vector2i(int(hc[0]), int(hc[1]))
	ZoneTypes.home = Game.home
	var border_face := NAN
	# Where the hero starts: in front of the start zone's inn, a saved position, or a test spot.
	var start := Vector3(Game.home.x * Terrain.SIZE, 0, Game.home.y * Terrain.SIZE - 16)
	if args.has("zone"):
		var zc: PackedStringArray = String(args.zone).split(",")
		start += Vector3(float(zc[0]) * Terrain.SIZE, 0, float(zc[1]) * Terrain.SIZE)
	var moved: Array = Game.loaded.get("cell", [])
	if moved.size() == 2 and not args.has("start"):
		start = Vector3(int(moved[0]) * Terrain.SIZE, 0, int(moved[1]) * Terrain.SIZE - 16)      # (a save from an older world: Game._reworld)
	var inn := start                       # (moved to its inn once the zone is there: a hub isn't in the middle)
	if args.has("pos"):
		var p: PackedStringArray = String(args.pos).split(",")
		start = Vector3(float(p[0]), 0, float(p[1]))
	var sp: Array = Game.loaded.get("pos", [])
	if sp.size() == 3 and not args.has("start"):
		start = Vector3(sp[0], 0, sp[2])
	if args.has("beach"):
		# Test: the nearest sea zone beside land (its shore runs 60-280 m in from that side).
		var found := false
		for r in 13:
			for c: Vector2i in ZoneTypes._ring(r):
				var cell: Vector2i = Game.home + c
				if ZoneTypes.type_at(cell, seed) != "ocean":
					continue
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var lt := ZoneTypes.type_at(cell + d, seed)
					if lt != "ocean" and (not args.has("start") or lt == String(args.start)):
						start = Vector3(cell.x * Terrain.SIZE + d.x * (Terrain.HALF + 150.0), 0, cell.y * Terrain.SIZE + d.y * (Terrain.HALF + 150.0))
						found = true
						break
				if found:
					break
			if found:
				break
	if args.has("at-border"):
		# Test: --at-border STYLE[,DIST[,ASIDE[,LAND]]]: DIST m (60) short of the nearest crossing of
		# that style (ZoneBorder.style), ASIDE m along the border from it, looking at the border.
		var want: PackedStringArray = str(args["at-border"]).split(",")
		var found := false
		for r in 13:
			for c: Vector2i in ZoneTypes._ring(r):
				for d: Vector2i in Terrain.SIDES:
					var cell: Vector2i = ZoneTypes.home + c
					if found or ZoneTypes.is_ocean(cell, seed) or ZoneTypes.is_ocean(cell + d, seed) \
							or (want.size() > 3 and ZoneTypes.type_at(cell, seed) != want[3]):
						continue
					var bd := ZoneBorder.between(cell, cell + d, seed)
					if bd.style != want[0]:
						continue
					found = true
					var in_ := float(want[1]) if want.size() > 1 else 60.0
					var aside := bd.cross + (float(want[2]) if want.size() > 2 else 0.0)
					var at := Vector2(cell) * Terrain.SIZE + Vector2(d) * (Terrain.HALF - in_) + Vector2(absi(d.y), absi(d.x)) * aside
					start = Vector3(at.x, 0, at.y)
					border_face = atan2(-d.x, -d.y)
					_border_at = [cell, d, bd]
					print("AT-BORDER %s %s-%s %s, corners %s, crossing at %.0f, %s" % [bd.style, cell, cell + d, bd.lands, bd.ends, bd.cross, start.snapped(Vector3.ONE)])
	if args.has("harbor"):
		# Test: the nearest harbour town (its pier, Terrain._plan_harbor; on it, below).
		var found := false
		for r in 13:
			for c: Vector2i in ZoneTypes._ring(r):
				if ZoneTypes.harbor_town(Game.home + c, seed):
					start = Vector3((Game.home + c).x * Terrain.SIZE, 0, (Game.home + c).y * Terrain.SIZE)
					found = true
					break
			if found:
				break
	# Our own loading screen first (world generation blocks for a second or two): the picture of
	# the zone that is loading, and "Loading...".
	var loading := LoadingScreen.make(ZoneTypes.type_at(Vector2i(roundi(start.x / Terrain.SIZE), roundi(start.z / Terrain.SIZE)), seed),
		String(args.get("class", Game.cls)))
	add_child(loading)
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	var first := zones.ensure(zones.cell_of(start))
	if start == inn:
		start += Vector3(first.terrain.hub().x, 0, first.terrain.hub().y)
	if args.has("hub"):                    # (test: --hub X,Z: this far from the hub's middle)
		var hq: PackedStringArray = String(args.hub).split(",")
		start = first.position + Vector3(first.terrain.hub().x + float(hq[0]), 0, first.terrain.hub().y + float(hq[1]))
	print("world generated in %d ms: %s, %d lakes" % [Time.get_ticks_msec() - t0, first.scatter.counts if first.scatter else {}, first.terrain.lakes.size()])
	if args.has("lake") and not first.terrain.lakes.is_empty():
		var l: Dictionary = first.terrain.lakes[0]
		var q: Vector2 = l.center + Vector2(float(l.radius) + 8.0, 0)
		start = Vector3(q.x + first.position.x, 0, q.y + first.position.z)

	var face := PI if is_nan(border_face) else border_face
	if (args.has("river") or args.has("river-mouth")) and not first.terrain.rivers.is_empty():
		# Test: on a river's bank halfway along it, looking across and downstream (--river-mouth:
		# a little before its end, where it runs into its lake or the sea).
		var pts: PackedVector2Array = first.terrain.rivers[0].pts
		var m := pts.size() / 2 if args.has("river") else maxi(pts.size() - 12, 1)
		var along := (pts[m + 1] - pts[m - 1]).normalized()
		var q: Vector2 = pts[m] + along.orthogonal() * (float(first.terrain.rivers[0].width) * 1.6 + 4.0)
		start = Vector3(q.x + first.position.x, 0, q.y + first.position.z)
		var look := (pts[m] + along * (12.0 if args.has("river") else 40.0) - q).normalized()
		face = atan2(-look.x, -look.y)
	if args.has("river-swim") and not first.terrain.rivers.is_empty():
		# Test: in the river where it's deepest (the current carries him off: --swim-log).
		var tr: Terrain = first.terrain
		var best := Vector2.ZERO
		var deep := -INF
		for p: Vector2 in tr.rivers[0].pts:
			var d := tr.water_level(p.x, p.y) - tr.height_at(p.x, p.y)
			if d > deep:
				deep = d
				best = p
		start = Vector3(best.x + first.position.x, 0, best.y + first.position.z)
		print("RIVER-SWIM depth %.2f" % deep)
	if args.has("lake"):
		face = PI / 2                 # facing -X, toward the lake
	if args.has("harbor") and not first.terrain.harbor.is_empty():
		# On the pier's land end, facing out along it.
		var hb: Dictionary = first.terrain.harbor
		var at: Vector2 = (hb.root as Vector2).lerp(hb.tip, 0.12)
		start = Vector3(at.x + first.position.x, 0, at.y + first.position.z)
		face = atan2(-(hb.dir as Vector2).x, -(hb.dir as Vector2).y)
	if args.has("beach"):
		# Test: on the nearest beach of the start zone (sand a few metres up from the sea),
		# facing out to sea.
		var tr: Terrain = first.terrain
		var lp := Vector2(start.x - first.position.x, start.z - first.position.z)
		var best := -1
		var bd := INF
		for k in tr._coast.size():
			var c := tr._coast[k]
			if c > 4.0 and c < 8.0 and tr.heights[k] < Terrain.SEA_LEVEL + 2.0:
				var p := Vector2(-Terrain.HALF + (k % Terrain.N) * Terrain.STEP, -Terrain.HALF + (k / Terrain.N) * Terrain.STEP)
				if p.distance_to(lp) < bd:
					bd = p.distance_to(lp)
					best = k
		if best >= 0:
			var i := best % Terrain.N
			var j := best / Terrain.N
			var gx := tr._coast[j * Terrain.N + mini(i + 2, Terrain.N - 1)] - tr._coast[j * Terrain.N + maxi(i - 2, 0)]
			var gz := tr._coast[mini(j + 2, Terrain.N - 1) * Terrain.N + i] - tr._coast[maxi(j - 2, 0) * Terrain.N + i]
			start = Vector3(-Terrain.HALF + i * Terrain.STEP + first.position.x, 0, -Terrain.HALF + j * Terrain.STEP + first.position.z)
			face = atan2(gx, gz)         # (its back to the land: the shore distance rises inland)
	if args.has("landmark") and not first.landmarks.is_empty():
		# Test: 75 m in front of the zone's first pyramid group, looking at it.
		var c: Vector3 = first.landmarks[0]
		var dir := Vector3(-c.x, 0, -c.z).normalized()
		var at := c + dir * 75.0
		start = Vector3(at.x + first.position.x, 0, at.z + first.position.z)
		face = atan2(dir.x, dir.z)
	if args.has("at-farm") and not first.farms.is_empty():
		# Test: --farm-dist m (default 30) in front of the zone's first farm (its town side),
		# looking at it.
		var ff: Dictionary = first.farms[0]
		var fwd := Basis(Vector3.UP, float(ff.yaw)) * Vector3(0, 0, 1)
		var at: Vector3 = Vector3(ff.pos) + fwd * float(args.get("farm-dist", 30.0))
		start = Vector3(at.x + first.position.x, 0, at.z + first.position.z)
		face = float(ff.yaw)
		print("FARM at %s, %d in this zone" % [Vector3(ff.pos).snapped(Vector3.ONE), first.farms.size()])
	if args.has("chest") and not first.chests.is_empty():
		var cp := first.chests[clampi(int(args.chest) if args.chest is String else 0, 0, first.chests.size() - 1)].position + Vector3(5, 0, 0)
		start = Vector3(cp.x + first.position.x, 0, cp.z + first.position.z)
		face = PI / 2                 # facing -X, toward the chest
	if args.has("to-border"):
		# Test: 60 m in front of the north border, 150 m beside its crossing, running north into
		# the mountains (the border's wall should stop the hero).
		for c in first.terrain.crossings:
			if c.y < -100.0:
				var bx := c.x + (150.0 if c.x < 0.0 else -150.0)
				start = Vector3(bx + first.position.x, 0, c.y + 60.0 + first.position.z)
				face = 0.0
				args["autowalk"] = true
	if args.has("at-lair") and not first.dungeons.is_empty():
		var dg: Dictionary = first.dungeons[0]
		var fwd := Basis(Vector3.UP, float(dg.yaw)) * Vector3(0, 0, 1)
		var at: Vector3 = Vector3(dg.pos) + fwd * float(args.get("lair-dist", 14.0))
		at += Basis(Vector3.UP, float(dg.yaw)) * Vector3(float(args.get("lair-side", 0.0)), 0, 0)    # test: off to the side
		start = Vector3(at.x + first.position.x, 0, at.z + first.position.z)
		face = float(dg.yaw)                 # facing the entrance (units face -Z)
	if args.has("at-camp") and first.spawner:
		# Test: --camp-dist m (default 14) beyond a camp (the fire between, crates and tent on
		# its far side: the bandits come round them).
		for gr: Dictionary in first.spawner.groups:
			if gr.kind in ["bandit", "berserker", "nomad", "corsair", "cultist", "cultist_zealot"]:
				var at: Vector3 = Vector3(gr.pos) + Vector3(4.0, 0, -2.0).normalized() * float(args.get("camp-dist", 14.0))
				start = Vector3(at.x + first.position.x, 0, at.z + first.position.z)
				print("CAMP %s at %s" % [gr.kind, Vector3(gr.pos).snapped(Vector3.ONE)])
				break
	if args.has("at-graveyard"):
		# Test: beside the Mausoleum's big graveyard, outside its fence (the zombies inside must
		# go out by the gate); --gy-side x,z local (+Z the gate).
		for dg: Dictionary in first.dungeons:
			if Dungeon.in_graveyard(dg.kind):
				var gs: PackedStringArray = String(args.get("gy-side", "27,4")).split(",")
				var at: Vector3 = Vector3(dg.pos) + Basis(Vector3.UP, float(dg.yaw)) * Vector3(float(gs[0]), 0, float(gs[1]))
				start = Vector3(at.x + first.position.x, 0, at.z + first.position.z)
				face = float(dg.yaw) - PI / 2
				print("GRAVEYARD at %s" % Vector3(dg.pos).snapped(Vector3.ONE))
				break
	if args.has("at-bridge"):
		# Test: on the road short of the nearest timber bridge (the start zone's, else a zone
		# round it: built now), looking along it.
		var bz: Zone = null
		var c0 := zones.cell_of(start)
		for r in 3:
			for dx in range(-r, r + 1):
				for dz in range(-r, r + 1):
					if bz == null and maxi(absi(dx), absi(dz)) == r:
						var zz := zones.ensure(c0 + Vector2i(dx, dz))
						if not zz.terrain.bridges.is_empty() and zz.type not in Waterfront.STONE_LANDS:
							bz = zz
		if bz == null:
			print("AT-BRIDGE: none near")
		else:
			first = bz
			var bd: Dictionary = first.terrain.bridges[0]
			var bpath: PackedVector2Array = bd.path
			var bp: Vector2 = bd.pos
			var dir := (bpath[bpath.size() - 1] - bpath[0]).normalized()
			var off := float(str(args["at-bridge"])) if str(args["at-bridge"]).is_valid_float() else 4.0
			var s0 := bpath[0] - dir * off        # (on the road, short of its first end)
			start = Vector3(s0.x + first.position.x, 0, s0.y + first.position.z)
			face = atan2(-dir.x, -dir.y)          # (units face -Z)
			print("BRIDGE at %s, %d bridges" % [bp, first.terrain.bridges.size()])
	if args.has("to-north"):
		# Test: 40 m in front of the start zone's north crossing, running north through it.
		for c in first.terrain.crossings:
			if c.y < -100.0:
				start = Vector3(c.x + first.position.x, 0, c.y + 40.0 + first.position.z)
				face = 0.0
				args["autowalk"] = true

	player = Player.new()
	player.name = "Player"
	player.cls = String(args.get("class", Game.cls))
	if Game.slot == "" or Game.class_of(Game.slot) != player.cls:
		Game.slot = player.cls                   # (a test run)
	add_child(player)
	World.player = player
	# Ground clutter, amount by the graphics quality (test runs: --quality Low|Medium|High).
	var cqd: Dictionary = GameMenu.QUALITY[String(args.get("quality", GameMenu.load_quality()))]
	var cq: Array = cqd.clutter
	Clutter.radius = float(cq[0])
	Clutter.density = float(cq[1])
	Clutter.grass_radius = float(args.get("grass", cqd.get("grass", 0.0)))
	add_child(Clutter.new())
	if args.has("level"):
		player.set_level(int(args.level))
	if args.has("gear"):
		# Test: a full set of generated gear of the hero's level and this rarity.
		var gr := RandomNumberGenerator.new()
		if args.has("gear-seed"):
			gr.seed = int(args["gear-seed"])      # test: the same set every run
		for slot in ["head", "chest", "legs", "hands", "feet", "main", "off", "neck", "ring"]:
			var it := Items.make(slot, player.stats.level, String(args.gear), player.cls, gr)
			if Items.problem(it, player.cls, player.stats.level) == "":
				player.add_item(it)
				player.equip(player.bag.size() - 1)
				if args.has("gear-log"):
					print("GEAR %s %s %s %s" % [slot, it.name, it.get("kind", ""), Items.chest_style(it) if slot == "chest" else ""])     # test
	if args.has("class-head"):
		# Test: the class's own headgear on (Items.CLASS_HEADS).
		player.add_item({"name": Items.CLASS_HEADS[player.cls], "slot": "head", "kind": Items.CLASS_ARMOR[player.cls], "ilvl": 1,
			"rarity": "common", "stats": {}, "class": player.cls})
		player.equip(player.bag.size() - 1)
	if args.has("wear"):
		# Test: wear an item of this armour type in a slot, e.g. --wear legs:leather,feet:plate.
		var wr := RandomNumberGenerator.new()
		for spec in String(args.wear).split(","):
			var sk := spec.split(":")
			var it := Items.make(sk[0], player.stats.level, "common", player.cls, wr, true)
			it.kind = sk[1]
			it.erase("class")
			if sk.size() > 3:
				it["dye"] = sk[3]         # (its dye, e.g. feet:cloth::crimson)
			if sk.size() > 2 and sk[2] != "":
				it["style"] = sk[2]       # (a cut of it, e.g. head:plate:barbute)
				if sk[0] == "head" and sk[1] == "plate":
					Items.name_plate_helm(it)
			player.add_item(it)
			player.equip(player.bag.size() - 1)
	player.global_position = Vector3(start.x, World.height_at(start.x, start.z) + 0.2, start.z)
	player.checkpoint = player.global_position
	player.rotation.y = face          # facing the plaza (south)
	player.hero_name = String(Game.loaded.get("name", "")) if not Game.loaded.is_empty() else Game.hero_name
	if player.hero_name == "":
		player.hero_name = HeroNames.roll(player.cls)        # (saves from before names, test runs)
	_apply_save(Game.loaded)
	if args.has("strip"):
		# Test: all armor off (the plain clothes under it); weapons stay.
		for slot in ["head", "chest", "legs", "hands", "feet"]:
			player.equipped.erase(slot)
		player.apply_gear()
	player.leveled_up.connect(func(_l): Game.write_save(player))
	player.saved_point.connect(func(): Game.write_save(player))
	print("enemies: %d" % World.enemies.size())
	if args.has("pet") and EnemyData.KINDS.has(String(args.pet)):
		player.pet_kind = String(args.pet)           # test: a hunter's beast of this kind, out
		player.pet_state = "out"
		player.pet_hp = 1.0
	player.auto_forward = args.has("autowalk")
	Enemy.plates_all = args.has("plates-all")
	player.auto_sprint = args.has("sprint")
	if args.has("cam-yaw"):
		player.cam_follow = false
		player.cam_yaw = deg_to_rad(float(args["cam-yaw"]))
	if args.has("zoom"):
		player.zoom = float(args.zoom)
	if args.has("cam-pitch"):
		player.cam_pitch = deg_to_rad(float(args["cam-pitch"]))     # test: positive looks up
	player.camera.current = true
	World.set_view(World.view_range, float(args.get("far", vq.far)))      # (--far M: test)
	_daynight.apply()

	hud = Hud.new()
	add_child(hud)
	hud.player = player
	if args.has("hp"):
		player.stats.test_hp = int(args.hp)     # test: that much health (watching a long fight)
		player.stats.recompute()
		player.stats.hp = player.stats.max_hp
	if args.has("stealth-on"):
		player.stealthed = true          # test: unseen from the start (the look follows at frame 40; set
		                                 # only then, a monster beside the hero noticed him first)
	if args.has("fight"):
		_setup_fight(String(args.fight))
	if args.has("serpents"):
		_serpents()
	if args.has("creatures"):
		_creature_lineup(String(args.creatures), float(args.get("creature-t", -1)))
	if args.has("lineup"):
		_lineup()
	if args.has("child-lineup"):
		# Test: a grown-up woman, two boys and two girls side by side facing the camera, then both running, side-on.
		for i in 7:
			var h := Humanoid.new()
			add_child(h)
			var rng := RandomNumberGenerator.new()
			rng.seed = [1, 3, 9, 2, 8, 5, 6][i]
			h.build(Villager.farmer_look(rng, "female") if i == 0 else Villager.child_look(rng, "boy" if i in [1, 2, 5] else "girl"))
			var hp := player.global_position + Vector3((i - 3) * 0.95, 0, 0)
			h.global_position = Vector3(hp.x, World.height_at(hp.x, hp.z), hp.z)
			h.rotation.y = PI if i < 5 else PI / 2
			if i >= 5:
				h.anim.set_move("run", 1.2)
		player.visible = false
	if args.has("heads"):
		_heads()
	if args.has("class-heads"):
		_class_heads()
	player.message.connect(hud.show_message)
	player.refused.connect(hud.show_refusal)
	player.looted.connect(hud.show_loot)
	player.heard.connect(func(who: String, t: String): hud.message_log.add("%s: \"%s\"" % [who, t], MessageLog.SPEECH))
	player.speech.connect(func(t: String): hud.show_message(t, 2.5 + 2.0, MessageLog.SPEECH))     # NPCs' words stay 2 s longer
	if args.has("dungeon") or args.has("lair-quest") or args.has("quests-done") or args.has("continue"):
		player.message.connect(func(t): print("MSG ", t))          # test: what the hero is told
		player.speech.connect(func(t): print("MSG ", t))
	if not args.has("nohelp"):
		player.hint.connect(hud.show_hint)     # (screenshots: no tips over the picture)
	if args.has("nohud"):
		hud.visible = false            # test: clean pictures (title background)
	player.help_hidden = bool(Game.loaded.get("help_hidden", false))
	if player.help_hidden:
		hud._help.visible = false      # put away with H in an earlier session
	if args.has("nohelp"):
		hud._help.visible = false      # test: screenshots with the HUD but not the controls
		hud._info.visible = false      # nor the frame rate and position
	_bags = Inventory.new()
	_bags.player = player
	add_child(_bags)
	if args.has("loot"):
		# Test: fill the bag with random drops of the hero's level.
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for i in int(args.loot):
			player.add_item(Items.generate(player.stats.level, Items.roll_rarity("elite", rng), player.cls, rng))
		if args.has("equip"):
			for i in range(player.bag.size() - 1, -1, -1):
				if player.bag[i].slot != "potion" and not player.equipped.has(player.bag[i].slot):
					player.equip(i)
	if args.has("head"):
		# Test: equip a generated head item of this armor type.
		var hr := RandomNumberGenerator.new()
		for i in 300:
			var h := Items.make("head", player.stats.level, "common", "", hr)
			if h.kind == args.head:
				player.add_item(h)
				player.bag.back().ilvl = 1
				player.equip(player.bag.size() - 1)
				break
	if args.has("weapon"):
		# Test: equip a generated main-hand weapon of this kind.
		var wr := RandomNumberGenerator.new()
		for i in 200:
			var w := Items.make("main", player.stats.level, "uncommon", player.cls, wr)
			if w.kind == args.weapon:
				player.add_item(w)
				player.equip(player.bag.size() - 1)
				break
	if args.has("enchant"):
		# Test: an enchantment orb of this kind (flame, lightning, poison) used on the main weapon;
		# --orbs: all three in the bags instead.
		for k in (Items.ENCHANTS.keys() if args.has("orbs") else [String(args.enchant)]):
			player.add_item(Items.orb(k, player.stats.level))
		if not args.has("orbs"):
			player.equip(player.bag.size() - 1)
	if args.has("dye"):
		# Test: the armour worn in this dye or finish, where its kind has it (Items.dyes_for:
		# leather "black", plate "steel"); --plain: no patterns either.
		for slot in Items.ARMOR_SLOTS:
			var it: Dictionary = player.equipped.get(slot, {})
			if not it.is_empty() and String(args.dye) in Items.dyes_for(Items.dye_kind(it)) \
					and not (slot == "head" and Items.dye_kind(it) == "leather"):      # (a leather head keeps its two colours)
				it["dye"] = String(args.dye)
				if args.has("plain"):
					it.erase("pattern")
		player.apply_gear()
	if args.has("bags"):
		_bags.toggle()
	var book := SpellBook.new()
	book.player = player
	add_child(book)
	if args.has("spellbook"):
		book.visible = true            # test: show the abilities menu (not paused, so the shot runs)
		book._refresh()
	if args.has("book-clicks"):
		_book_clicks(book)
	var wmap := WorldMap.new()
	wmap.player = player
	wmap.seed = Game.seed
	add_child(wmap)
	if args.has("time"):
		_daynight.time = float(args.time)     # test: time of day 0..1 (0.5 noon)
		_daynight.enabled = true
	elif args.has("shot") or args.has("bench"):
		_daynight.enabled = false             # tests: the fixed morning light, comparable shots
	if args.has("map"):
		wmap.visible = true          # test: open the map with the cells around the start explored
		for dz in range(-2, 3):
			for dx in range(-1, 3):
				player.visited[Quests.key_of(Vector2i(dx, dz))] = true
	if args.has("merchant"):
		player.merchant_until = 1e9
	if args.has("lair-quest"):
		var lz := zones.zone_at(player.global_position)
		if lz and not lz.dungeons.is_empty():
			player.quests.lair_offered[Quests.key_of(lz.cell)] = 0
			player.quests.visit_inn(lz)
	if args.has("take-quests"):
		player.quests.visit_inn(zones.zone_at(Vector3.ZERO))     # test: the start inn's quests, wherever he starts
	if args.has("no-quests"):
		# Test: drop every quest once the zone's inn has handed them out (minimap dots unmarked).
		get_tree().create_timer(3.0).timeout.connect(func(): player.quests.active.clear())
	if args.has("quests-done"):
		# Test: take on the start inn's quests and finish them; the inn visit hands them in.
		player.quests.visit_inn(zones.zone_at(Vector3.ZERO))
		for q in player.quests.active:
			q.have = q.need
	_menu = GameMenu.new()
	_menu.player = player
	_menu.sun = _sun
	_menu.daynight = _daynight
	add_child(_menu)
	if args.has("menu"):
		_menu.visible = true          # test: show the menu (not paused, so the screenshot runs)
		_menu._options = String(args.menu) == "options"
		_menu._refresh()
	zones.streaming = not args.has("no-stream")
	zones.entered_zone.connect(_on_entered_zone)
	zones.loading.connect(hud.show_message)
	zones.update(player.global_position)
	if not args.has("loading"):   # test: --loading keeps the loading screen up for a screenshot
		await _warm_up()
		loading.queue_free()


## The hero's see-through (stealth, the camera close up) or shadowed look drawn for a few frames behind the loading picture: its
## shaders are compiled the first time it is drawn (once per driver, then cached), and going into
## stealth stood the game still for up to 5 s.
func _warm_up() -> void:
	var m := player.model
	if m == null or args.has("no-warm-up"):
		return
	m.set_fade(0.5)
	if player.cls == "rogue":
		m.set_smoke(true)
	for i in 5:
		await get_tree().process_frame
	m.set_fade(player._shown_fade)
	if not player.stealthed:
		m.end_smoke()
	if player.cls == "priest" and not player.stats.has_buff("shadowform"):
		player.stats.add_buff("shadowform", 60.0, {})
		var fx := SpellFx.ShadowForm.start(player, player.stats)
		for i in 5:
			await get_tree().process_frame
		player.stats.buffs.erase("shadowform")
		for i in 90:                              # (it fades out in half a second, giving him his own look back)
			if not is_instance_valid(fx) or fx.is_queued_for_deletion():
				break
			await get_tree().process_frame


## Test: all classes side by side in front of the hero, facing the camera.
## Test: the headgear in a row facing the camera (hood over a robe, hood, coif, leather cap,
## plate helm); --heads-turn DEG turns them (90: from the side).
func _heads() -> void:
	var looks := [["mage", "hood"], ["rogue", "hood"], ["paladin", "coif"], ["hunter", "cowl"], ["warrior", "helmet"]]
	for i in looks.size():
		var h := Humanoid.new()
		add_child(h)
		var look := Player.look_of(looks[i][0])
		look.erase("helmet")
		h.build(look)
		var hp: String = Player.HEADGEAR.get({"hood": "cloth", "coif": "mail", "cowl": "leather", "helmet": "plate"}[looks[i][1]])
		h.equip_model("helmet", hp)
		var x := (i - (looks.size() - 1) / 2.0) * 0.9
		var p := player.global_position + Vector3(x, 0, 2.2)
		h.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
		h.rotation.y = PI + deg_to_rad(float(args.get("heads-turn", 0)))
	player.visible = false


## Test (--nav-test, in a dungeon): one monster after another (up to 6) pulled from a spot
## 12-24 m off, round a corner from it (no straight way), the hero immune and still: whether and
## how soon it reaches him (Dungeon.way_to on the route grid), else where it got stuck.
var _nav_e: Enemy
var _nav_t0 := 0.0
var _nav_done: Array = []
var _nav_last := Vector3.ZERO
func _nav_test() -> void:
	var dg := World.dungeon
	var t := Combatant.now()
	player.stats.immune_until = t + 100.0
	if _nav_e and is_instance_valid(_nav_e):
		var d := _nav_e.global_position.distance_to(player.global_position)
		if d < 3.5 or t - _nav_t0 > 25.0 or _nav_e.stats.dead:
			print("NAVTEST %s %s in %.1f s (dist %.1f) at %s" % [_nav_e.kind, "ARRIVED" if d < 3.5 else "FAILED", t - _nav_t0, d, _nav_e.global_position.snapped(Vector3.ONE * 0.1)])
			_nav_e.set_physics_process(false)
			_nav_e.visible = false
			_nav_e = null
		elif _frame % 60 == 0:
			print("  nav %s %.1f s dist %.1f moved %.1f state %d" % [_nav_e.kind, t - _nav_t0, d, _nav_e.global_position.distance_to(_nav_last), _nav_e.state])
			_nav_last = _nav_e.global_position
		return
	var boss_test := args.has("nav-boss")       # test: the bosses only, pulled again and again from round their chamber
	if _nav_done.size() >= (12 if boss_test else 6):
		return
	if dg._nav == null:
		dg._nav_build()
	for e: Enemy in dg.enemies:
		if not is_instance_valid(e) or e.stats.dead or (e.rank == "boss") != boss_test or (_nav_done.has(e) and not boss_test):
			continue
		if boss_test:
			e.state = Enemy.State.IDLE
			e.global_position = e.home
			e.velocity = Vector3.ZERO
			if _nav_done.size() % 2 == 1:
				# Every other pull from a tight spot: open floor the route grid leaves out (between
				# the coffin's dais and the wall, by a cross), where fear or a knockback can put him.
				var lh := dg.to_local(e.home)
				for k in 600:
					var q := Vector2(lh.x, lh.z) + Vector2.from_angle(randf() * TAU) * randf_range(1.0, 7.0)
					var free := true                 # (not inside a prop: his body must fit there)
					for o: Vector2 in [Vector2.ZERO, Vector2(0.46, 0), Vector2(-0.46, 0), Vector2(0, 0.46), Vector2(0, -0.46)]:
						var pq := PhysicsPointQueryParameters3D.new()
						pq.position = dg.to_global(Vector3(q.x + o.x, 0.6, q.y + o.y))
						pq.collision_mask = 1
						for hit in get_world_3d().direct_space_state.intersect_point(pq, 4):
							if hit.collider != dg and not (hit.collider is Enemy):
								free = false
					if free and dg.sdf(q) < -0.5 and dg._nav.is_point_solid(dg._nav_id(q)):
						e.global_position = dg.to_global(Vector3(q.x, 0.0, q.y))
						break
		elif e.state != Enemy.State.IDLE:
			continue
		var le := dg.to_local(e.global_position)
		var here := Vector2(le.x, le.z)
		var best := Vector2.INF
		for k in 400:
			var q := here + Vector2.from_angle(randf() * TAU) * (randf_range(3.0, 9.0) if boss_test else randf_range(12.0, 24.0))
			var c := dg._nav_id(q)
			if dg._nav.is_in_boundsv(c) and not dg._nav.is_point_solid(c) and not dg._nav_line(here, q) \
					and dg._nav.get_id_path(dg._nav_open_near(here), c).size() > 0:
				best = q
				break
		_nav_done.append(e)
		if best == Vector2.INF:
			continue
		for o: Enemy in dg.enemies:              # (the others stay out of it)
			if o != e and is_instance_valid(o):
				o.set_physics_process(false)
				o.visible = not boss_test
		player.global_position = dg.to_global(Vector3(best.x, 0.1, best.y))
		_nav_e = e
		_nav_t0 = Combatant.now()
		_nav_last = e.global_position
		e.set_physics_process(true)
		e.engage(false)
		print("NAVTEST start %s from %s to %s" % [e.kind, here.snapped(Vector2.ONE * 0.1), best.snapped(Vector2.ONE * 0.1)])
		return


## Test: every class's hero bareheaded in a row (hair, beards), turned --heads-turn degrees,
## raised --heads-goblin-lift m (the faces at the camera's height).
func _class_heads() -> void:
	var classes := ["warrior", "mage", "rogue", "priest", "paladin", "warlock", "hunter", "shaman", "druid"]
	if str(args["class-heads"]) in classes:
		classes = [str(args["class-heads"])]          # one, close up
	if args.has("heads-series"):
		_heads_series(String(args["class-heads"]).split(","))
		return
	for i in classes.size():
		var h := Humanoid.new()
		add_child(h)
		var look := Player.look_of(classes[i])
		look.erase("helmet")
		if args.has("no-hair"):
			look.erase("hair_style")             # test: the bald head itself
			look.erase("beard")
		h.build(look)
		var p := player.global_position + (Vector3((i - 4) * 0.55, 0, 2.0) if classes.size() > 1 else Vector3(0, 0, float(args.get("heads-dist", 1.2))))
		h.global_position = Vector3(p.x, World.height_at(p.x, p.z) + float(args.get("heads-goblin-lift", 0.0)), p.z)
		h.rotation.y = PI + deg_to_rad(float(args.get("heads-turn", 0)))
		if args.has("cap"):
			# Test: each class in the merchant's jelly bag cap (or --cap hood: the hood), its colors.
			h.equip_model("helmet", {"hood": "res://assets/gear/hood.glb", "mask": "res://assets/gear/head_mask.glb"}.get(str(args.cap), "res://assets/gear/head_jellycap.glb"))
			var cc: Array = Items.CLASS_CLOTH[classes[i]]
			h.set_hood_color([Color.html(cc[0]), Color.html(cc[1])])
		if args.has("panic"):
			h.anim.set_move("run", 0.5)           # test: Fear's panic (arms up) on a run
			h.set_panic(true)
		if args.has("heads-fade"):
			h.set_fade(float(args["heads-fade"]))      # test: see-through like a rogue in stealth
	player.visible = false


## Test: --heads-series DIR --class-heads warrior,rogue...: each class's hero bareheaded, close up,
## one after the other in one run, a picture of each from every angle in --heads-turns (degrees,
## 180 the face) as DIR/<class>_<distance>_<turn>.png. --heads-dists M,M: from each of these
## distances. --heads-folk male|female: as townsfolk (their hair).
## --heads-chest KIND: with it, a chest piece of this armour type.
## --heads-own [style]: in the class's own headgear (Items.CLASS_HEADS, CLASS_HEADS_TOO).
func _heads_series(classes: PackedStringArray) -> void:
	player.visible = false
	for i in 40:
		await get_tree().process_frame
	for c in classes:
		var h := Humanoid.new()
		add_child(h)
		var look := Player.look_of(c)
		look.erase("helmet")
		for part: String in (look.get("dress", {}) as Dictionary).keys():
			if "head" in part or "mantle" in part or "horns" in part or "veil" in part or "trim" in part or part in ["gear/shaman_band", "gear/shaman_brow", "gear/shaman_feathers"]:
				look.dress.erase(part)
		if args.has("heads-own"):
			var kit := Items.starter_kit(c)
			kit["head"] = {"name": "x", "slot": "head", "kind": Items.CLASS_ARMOR[c], "class": c, "ilvl": 1, "rarity": "common", "stats": {}, "style": str(args["heads-own"])}
			if args.has("heads-chest"):          # (his own leggings under another armour's chest piece)
				kit["chest"] = {"name": "x", "slot": "chest", "kind": str(args["heads-chest"]), "ilvl": 1, "rarity": "common", "stats": {}}
			look.dress = Player.mh_dress(c, kit)
		if args.has("heads-folk"):
			look.mh = String(args["heads-folk"])
			look.dress = {"hair": Color(0.35, 0.2, 0.1), "gear/cloth_robe": Color(0.3, 0.35, 0.3)}
		h.build(look)
		for dist in String(args.get("heads-dists", "0.7")).split(","):
			var p := player.global_position + Vector3(0, 0, float(dist))
			h.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
			for turn in String(args.get("heads-turns", "180,125,90")).split(","):
				h.rotation.y = PI + deg_to_rad(float(turn))
				for i in 8:
					await get_tree().process_frame
				get_viewport().get_texture().get_image().save_png("%s/%s_%s_%s.png" % [args["heads-series"], c, dist, turn])
		h.queue_free()
	get_tree().quit()


## The ground's normal at x, z from height differences (tests).
func _ground_normal(x: float, z: float) -> Vector3:
	var e := 0.5
	var dx := World.height_at(x + e, z) - World.height_at(x - e, z)
	var dz := World.height_at(x, z + e) - World.height_at(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


func _lineup() -> void:
	var names := Player.CLASSES.keys()
	for i in names.size():
		var c: Dictionary = Player.CLASSES[names[i]]
		var h := Humanoid.new()
		add_child(h)
		var look := {"outfit": c.outfit, "pick": c.pick}
		for k in ["weapon", "offhand", "shield", "bow", "weapon_rot"]:
			if c.has(k):
				look[k] = c[k]
		if c.helmet:
			look["helmet"] = "res://assets/characters/warrior/helmet.glb"
		h.build(look)
		var x := (i - (names.size() - 1) / 2.0) * 1.3
		var p := player.global_position + Vector3(x, 0, 0)
		h.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
		h.rotation.y = PI       # facing south, toward the camera in front of the hero
		if args.has("lineup-move"):
			# Test: a gait on the spot, side-on (the sword arm toward the camera).
			h.anim.set_move(String(args["lineup-move"]))
			h.rotation.y = PI / 2
	player.visible = false


## Test: the code-built serpents side by side in front of the hero, their heads toward the
## camera (--serpents; --serpents strike: striking, the jaws open).
func _serpents() -> void:
	var fwd := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	for i in 2:
		var sn := Serpent.new()
		if i == 1:
			sn.band = Color(0.74, 0.6, 0.38)
			sn.dark_band = Color(0.5, 0.36, 0.2)
			sn.belly = Color(0.88, 0.8, 0.62)
			sn.hooded = false
			sn.pattern = 1
			sn.slit = true
			sn.rear_height = 0.12
		add_child(sn)
		var p := player.global_position + fwd * float(args.get("serpents-dist", 3.2)) + right * (i - 0.5) * 1.1
		sn.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
		sn.scale = Vector3.ONE * (1.4 if i == 0 else 1.1)
		sn.look_at(sn.global_position + fwd, Vector3.UP)         # (+Z, its head, toward the camera)
		sn.dead = str(args.serpents) == "dead"                    # (test: --serpents dead, lying dead)
		var lunge := 0.5 if str(args.serpents) == "strike" else 0.0
		get_tree().process_frame.connect(func(): sn.animate(get_process_delta_time(), 0.0, lunge, 0.0))
	player.visible = false


## Test: every rigged creature in a row in front of the hero playing `clip` (held at time t
## when t >= 0); "walkattack" walks them on the spot through the AnimationTree and attacks.
func _creature_lineup(clip: String, t: float) -> void:
	var names := ["wolf", "direwolf", "snowwolf", "boar", "bear", "crab", "spider", "scorpion", "scarab", "cobra", "sandsnake"]
	if args.has("creature-only"):
		names = String(args["creature-only"]).split(",")
	var fwd := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	for i in names.size():
		var path := "res://assets/creatures/%s_rig.glb" % names[i]
		if not ResourceLoader.exists(path):
			continue
		var n: Node3D = load(path).instantiate()
		Enemy._matte(n, path)
		add_child(n)
		var p := player.global_position + fwd * ((9.0 + (i % 2) * 3.0) if names.size() > 3 else 5.0) + right * (i - (names.size() - 1) / 2.0) * 2.2
		n.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
		n.rotation.y = player.rotation.y + PI * 0.75   # three-quarter view, facing the camera's left
		var ca := CreatureAnim.attach(n, path, clip == "walkattack")
		if ca == null:
			continue
		if clip == "walkattack":
			# Walking on the spot and attacking every 1.6 s: the legs must keep stepping.
			ca.tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
			ca.move(float(ca.speeds.walk))
			var tm := Timer.new()
			tm.wait_time = 1.6
			tm.autostart = true
			tm.timeout.connect(ca.shot.bind("attack"))
			n.add_child(tm)
			continue
		ca.player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
		ca.player.play(clip)
		if args.has("creature-repeat"):
			# Test: a one-shot clip (a death) played again every that many seconds, to watch it.
			var rt := Timer.new()
			rt.wait_time = float(args["creature-repeat"])
			rt.autostart = true
			rt.timeout.connect(func(): ca.player.stop(); ca.player.play(clip))
			n.add_child(rt)
		if t >= 0.0:
			ca.player.seek(minf(t, ca.player.current_animation_length), true)
			ca.player.pause()
	player.visible = false


## --enemy-lineup KIND --lineup-dist M --strikes CLIP,CLIP..: the first of them plays each clip, a picture (small,
## <dir>/<clip>_<n>.png, --strikes-out DIR) every 0.1 s of the first 1.6 (for a sheet of the blow).
var _strike_clip := -1
var _strike_at := 0.0
var _strike_n := 0


func _strikes_test() -> void:
	var ca: CreatureAnim = _lineup_e[0]._canim
	var clips := String(args["strikes"]).split(",")
	if _frame < 60 or ca == null or _strike_clip >= clips.size():
		return
	if _strike_clip < 0 or _strike_n > 16:
		_strike_clip += 1
		_strike_n = 0
		if _strike_clip == clips.size():
			print("STRIKES done")
			return
		_strike_at = Combatant.now()
		if clips[_strike_clip].begins_with("death"):
			ca._set_state(clips[_strike_clip], 0.1)
			ca.dead = true
			ca._dead_until = CreatureAnim._now() + 5.0
		else:
			ca._shot = clips[_strike_clip]
			for w in ["pick", "pick_full"]:
				ca.tree.set("parameters/%s/transition_request" % w, clips[_strike_clip])
			ca.tree.set("parameters/full/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		print("STRIKES %s lands at %.2f s" % [clips[_strike_clip], ca.impact(clips[_strike_clip])])
	if Combatant.now() - _strike_at >= _strike_n * 0.1:
		var im := get_viewport().get_texture().get_image()
		im.resize(960, 540)
		im.save_png("%s/%s_%d.png" % [args["strikes-out"], clips[_strike_clip], _strike_n])
		_strike_n += 1


## Test scenario: put the hero 7 m from the group of `kind` nearest to it and let it fight.
func _setup_fight(kind: String) -> void:
	var best: Enemy = null
	for e in World.enemies:
		if (e.kind == kind or (kind == "champion" and e.champion != "") or (kind == "dragon" and e.data.get("dragon", false))) and (best == null or e.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
			best = e
	if best == null:
		var kinds := {}
		for e in World.enemies:
			kinds[e.kind] = true
		print("FIGHT no %s here; kinds: %s" % [kind, kinds.keys()])
		return
	var p := best.global_position + Vector3(float(args.get("hold", args.get("near", 7.0))), 0, 0)    # --near: that close, not stunned
	if args.has("hold"):
		# Test: the group stays put (stunned) with the hero --hold m away (arrows in flight).
		for e in World.enemies:
			if e.kind == best.kind and e.global_position.distance_to(best.global_position) < 8.0:
				e.stats.stun_until = Combatant.now() + 120.0
	player.global_position = Vector3(p.x, World.height_at(p.x, p.z) + 0.2, p.z)
	player.look_at(Vector3(best.global_position.x, player.global_position.y, best.global_position.z))
	player.rotation.x = 0
	if args.has("hold-face"):
		# Test: the one held turned to face the hero (its head toward the camera).
		best.look_at(Vector3(p.x, best.global_position.y, p.z))
		best.rotation.x = 0
	if args.has("notarget"):
		return              # test: the hero just stands there; does it target the attacker?
	player.set_target(best)
	if args.has("nobot"):
		return              # test: targeted, but the hero only does what --press says
	_fighting = true
	player.stats.damaged.connect(func(amount: int, _crit: bool, src: Combatant) -> void:
		var k := src.display_name if src else "ticks"
		_taken[k] = _taken.get(k, [0, 0, 0])
		_taken[k][0] += amount
		_taken[k][1] += 1
		_taken[k][2] = maxi(_taken[k][2], amount))
	player.stats.healed.connect(func(amount: int) -> void: _taken["healed"] = int(_taken.get("healed", 0)) + amount)
	var group := World.enemies.filter(func(e): return e.kind == best.kind and e.global_position.distance_to(best.global_position) < 8.0)
	print("FIGHT %s levels %s, hero level %d hp %d def %.0f" % [best.kind, group.map(func(e): return e.stats.level), player.stats.level, player.stats.max_hp, player.stats.defense])


var _worm_n := 0
var _worm_ended := false


## Test: the sandworm (--worm).
func _worm_test() -> void:
	if player == null or not player.is_inside_tree():
		return
	var z := zones.zone_at(player.global_position)
	var worm: Sandworm = z.spawner.worm if z and z.spawner else null
	if worm == null:
		return
	if _frame == 60 and worm.ground != Vector3.INF:
		var at := worm.ground + Vector3(float(args.get("worm-dist", 12.0)), 0, 0)
		at.y = World.height_at(at.x, at.z) + 0.2
		player.global_position = at
		player.rotation.y = PI / 2
		_fighting = args.has("worm-bot")
		if args.has("worm-hp"):
			worm.stats.hp = roundi(worm.stats.max_hp * float(args["worm-hp"]))
		player.stats.damaged.connect(func(amount: int, _crit: bool, _src: Combatant) -> void: print("WORM took %d (%d/%d)" % [amount, player.stats.hp, player.stats.max_hp]))
	if _frame == 64 and args.has("worm-quest"):
		player.quests.active = player.quests.active.filter(func(q): return not Quests.is_hunt(q))
		for k in ["hides", "ore", "caravan", "kidnap"]:
			player.quests.set_find(k, Quests.key_of(z.cell), "done")
		player.stats.last_combat = -100.0
		print("WORM wizard's mark '%s', asked: %s, mark '%s', quests %s" % [SideQuests.mark_of(z.settlement, player, "wizard"), SideQuests.greet(z.settlement, player, "wizard", "Wiz"), SideQuests.mark_of(z.settlement, player, "wizard"), player.quests.active])
	if args.has("worm-flee") and worm.phase == Sandworm.Phase.STALK and not _worm_ended:
		# Onto the nearest point of a road.
		_worm_ended = true
		var here := z.to_local2(player.global_position)
		var best := Vector2.INF
		for road in z.terrain.roads:
			for q in road:
				if best == Vector2.INF or q.distance_to(here) < best.distance_to(here):
					best = q
		player.global_position = Vector3(z.position.x + best.x, World.height_at(z.position.x + best.x, z.position.z + best.y) + 0.2, z.position.z + best.y)
		worm._at = player.global_position + Vector3(30, 0, 0)
		print("WORM hero onto the road, deep sand there: %s" % worm.deep_sand(player.global_position.x, player.global_position.z))
	if _frame > 60 and args.has("worm-bot"):
		player.auto_forward = player.auto_forward and worm.visible
		if worm.phase in [Sandworm.Phase.WARN, Sandworm.Phase.STALK]:
			# Out of the circle, straight away from its middle.
			var d := player.global_position - worm._at
			if worm.phase == Sandworm.Phase.WARN and Vector2(d.x, d.z).length() < Sandworm.STRIKE_R + 1.5:
				player.rotation.y = atan2(-d.x, -d.z)
				player.auto_forward = true
			else:
				player.auto_forward = false
		elif worm._act == "slam" and worm._act_step == 1:
			player.rotation.y = atan2(-worm._dir.z, worm._dir.x)
			player.auto_forward = true
		if worm.stats.dead and not _worm_ended:
			_worm_ended = true
			print("WORM beaten at %.0f s, hero %d/%d, minhp %d%%, bag %s, quests %s" % [Time.get_ticks_msec() / 1000.0, player.stats.hp, player.stats.max_hp, roundi(_min_hp * 100), player.bag.map(func(i): return "%s (%s)" % [i.name, i.rarity]), player.quests.active.map(func(q): return q.title)])
			_fighting = false
			if args.has("worm-quest"):
				var xp := player.xp
				print("WORM wizard's mark '%s', brought: %s, mark '%s'; bag %s, xp +%d, state '%s'" % [SideQuests.mark_of(z.settlement, player, "wizard"), SideQuests.greet(z.settlement, player, "wizard", "Wiz"), SideQuests.mark_of(z.settlement, player, "wizard"), player.bag.map(func(i): return "%s (%s)" % [i.name, i.rarity]), player.xp - xp, player.quests.find_state("worm", Quests.key_of(z.cell))])
	if args.has("worm-out") and worm.phase >= (Sandworm.Phase.SHOW if args.has("worm-show") else Sandworm.Phase.STALK) and _frame % int(args.get("worm-every", 10)) == 0 and _worm_n < 60:
		var im := get_viewport().get_texture().get_image()
		im.resize(960, 540)
		im.save_png("%s/%02d.png" % [args["worm-out"], _worm_n])
		_worm_n += 1


func _fight_bot() -> void:
	if not _fighting or player.stats.dead:
		return
	_min_hp = minf(_min_hp, float(player.stats.hp) / player.stats.max_hp)
	if player.stats.hp < player.stats.max_hp * 0.35 and player.potion_count() > 0 and Combatant.now() >= player.potion_ready:
		player.use_potion()
	if player.target == null:
		player._tab_target()
	if player.target:
		var d := player.target.global_position - player.global_position
		player.rotation.y = atan2(-d.x, -d.z)
		var casters: Array = Player.CASTERS + ["hunter"]
		# (melee: just inside its reach, which grows with the target's size: under a dragon's chest
		# was 2.2 m from its middle)
		var reach := 24.0 if (player.cls in casters and not player.bear) else maxf(2.2, Player.MELEE_RANGE + float(player.target.data.radius) - 0.6)
		player.auto_forward = Vector2(d.x, d.z).length() > reach and player.casting.is_empty()
		var orders := {"warrior": [5, 2, 6, 3, 4, 1], "mage": [3, 4, 5, 2, 1], "rogue": [5, 4, 6, 1],
			"priest": [4, 5, 6, 1], "paladin": [6, 4, 2, 3, 1], "warlock": [3, 2, 5, 6, 4, 1],
			"hunter": [3, 4, 2, 5, 1], "shaman": [2, 5, 6, 3, 1], "druid": [6, 3, 4, 2, 5, 1]}
		var order: Array = [] if args.has("autos-only") else orders.get(player.cls, [1])
		if args.has("circle") and d.length() < 4.0:
			Input.action_press("strafe_right")           # test: circling the target while fighting
		for key in order:
			if player.bear and key == 6:
				continue
			if player.target is Sandworm and player.ability_by_key(key).get("id", "") == "polymorph":
				continue                     # (immune: he cast nothing else)
			if player.ability_problem(player.ability_by_key(key)) == "":
				if (player.cls == "mage" and key != 3) or key != (6 if player.cls == "warrior" else 3) or World.enemies.filter(func(e): return not e.stats.dead and e.global_position.distance_to(player.global_position) < 8.0).size() >= 2:
					player.use_ability(key)
					break
		player.auto_attacking = not (player.cls in Player.CASTERS) or player.bear
	else:
		player.auto_forward = false


func _on_entered_zone(z: Zone) -> void:
	player.visited[Quests.key_of(z.cell)] = true
	# Quests belong to their zone: leaving it drops them (its board posts them again on return).
	var key := Quests.key_of(z.cell)
	var gone: Array = player.quests.active.filter(func(q): return q.zone != key and not q.has("book") and not q.has("figure") and not q.has("lamp") and not q.get("carry", false))      # (a book, the figure, the lamp, a side quest's find go along)
	if not gone.is_empty():
		for q in gone:
			player.quests.active.erase(q)
		player.message.emit("Left %s: %d quest%s dropped." % [String(gone[0].get("zone_name", "the zone")), gone.size(), "" if gone.size() == 1 else "s"])
		player.quests_changed.emit()
	player.quests.sync_champion(z)
	for q in player.quests.sync_lairs(z):
		player.message.emit("%s: complete! Ready to turn in." % q.title)
	player.quests_changed.emit()
	if Combatant.now() - player.respawned_at > 3.0:          # (not when waking at a checkpoint after a death)
		hud.show_zone(z.zone_name, z.subtitle())
	_daynight.set_zone(z.info)
	if Audio.instance:
		Audio.instance.zone_music = z.info.music
		Audio.instance.village_music = z.info.village_music


func _apply_save(d: Dictionary) -> void:
	if d.is_empty():
		var start := Items.POTION.duplicate(true)
		start.count = 1
		player.add_item(start)
		player.give_starter_kit()
		return
	player.set_level(int(d.get("level", 1)))
	var bag = d.get("bag", [])
	player.bag = bag if bag is Array else []
	var eq = d.get("equipped", {})
	player.equipped = eq if eq is Dictionary else {}
	for it: Variant in player.bag + player.equipped.values():
		# (a class's own gear found while it was still of the class's armour type)
		if it is Dictionary and it.has("class"):
			it["kind"] = Items.CLASS_ARMOR[String(it["class"])]
			it["name"] = String(it.name).replace("Grove Cowl", "Antlered Wreath")
	if String(player.equipped.get("off", {}).get("slot", "off")) == "main":
		player.equipped["off"] = Items.as_offhand(player.equipped.off)      # (a main-hand weapon held there for a while)
	for slot: String in player.equipped.keys():
		# (worn while the class could still use it, a shaman's mail or greataxe: into the bags)
		if Items.problem(player.equipped[slot], player.cls, 999) != "":
			player.bag.append(player.equipped[slot])
			player.equipped.erase(slot)
			if slot == "main":
				player.equipped["main"] = Items.starter_kit(player.cls).main      # (a druid's staff: not left bare-handed)
	if player.equipped.has("off") and Items.two_handed(String(player.equipped.get("main", {}).get("kind", ""))):
		player.bag.append(player.equipped.off)              # (an orb held beside a staff, before it took both hands)
		player.equipped.erase("off")
	# Tips seen; a save from before tips counts as seen them all (it's no new player).
	var tips = d.get("tips", ["camp"])
	for k in (tips if tips is Array else []):
		player.tips_shown[String(k)] = true
	var kit = d.get("kit", 0)
	player.kit_given = (1 if kit else 0) if kit is bool else int(kit)
	player.give_starter_kit()          # saves from before the starting items: into empty slots
	player.apply_gear()
	_daynight.time = float(d.get("time", 0.3))
	var oc = d.get("chests", [])
	if oc is Array:
		for k in oc:
			player.opened_chests[String(k)] = true
	var pet = d.get("pet", {})
	if pet is Dictionary and String(pet.get("kind", "")) != "" and EnemyData.KINDS.has(String(pet.kind)):
		player.pet_kind = String(pet.kind)        # (the hunter's beast: out again by him once he stands: _pet_process)
		player.pet_state = String(pet.get("state", "dismissed"))
		player.pet_hp = clampf(float(pet.get("hp", 1.0)), 0.0, 1.0)
	var ps = d.get("potion_stock", {})
	if ps is Dictionary:
		player.potion_stock = ps
	var vis = d.get("visited", [])
	if vis is Array:
		for k in vis:
			player.visited[String(k)] = true
	var pl_ = d.get("played", {})
	if pl_ is Dictionary:
		player.played = pl_
	var qs = d.get("quests", {})
	if qs is Dictionary:
		player.quests.load_save(qs)
	var lo = d.get("loadout", [])
	if lo is Array:
		var known = d.get("known", null)
		if player.cls == "paladin":
			lo = Player.renamed_heals(lo, known)
			if known is Array:
				known = Player.renamed_heals(known, known)
		player.set_loadout(lo)
		player.slot_new_abilities(known)
	var pl = d.get("passives", null)
	if pl is Array:
		player.set_passive_loadout(pl, true, d.get("known_passives", null))
	var tl = d.get("totems", pl)              # (a save from when the totems were passives has them among those)
	if tl is Array and player.cls == "shaman":
		player.load_totems(tl, d.get("known_totems", null))
	player.aura = String(d.get("aura", ""))
	player.weapon_enchant = String(d.get("weapon_enchant", ""))
	if d.get("soiled", false):
		player.soil(true)                 # (a bird's, not washed off yet)
	if d.get("shadowform", false) and player.ability_by_id("shadowform").size() > 0 and player.stats.level >= 6:
		player.shadowform_on.call_deferred()      # (saved in Shadow Form: back in it, once he is in the world)
	player.xp = int(d.get("xp", 0))
	player.money = int(d.get("money", 0))
	player.stats.hp = clampi(int(d.get("hp", player.stats.max_hp)), 1, player.stats.max_hp)
	var p: Array = d.get("pos", [])
	if p.size() == 3:
		# Never under the ground (a save from an older version, whose terrain was different).
		player.global_position = Vector3(p[0], maxf(p[1], World.height_at(p[0], p[2])) + 0.3, p[2])
	player.rotation.y = float(d.get("yaw", PI))
	var c: Array = d.get("checkpoint", [])
	if c.size() == 3:
		player.checkpoint = Vector3(c[0], c[1], c[2])


func _exit_tree() -> void:
	RisingSoul.cool()
	Game.use_cursor(false)              # (its texture freed before the engine shuts down)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if player and not args.has("shot") and not args.has("bench"):
			Game.write_save(player)
		Game.quit(get_tree())


func _parse_args() -> void:
	var a := OS.get_cmdline_user_args()
	if World.diag_flag("--hitch-log"):
		a.append("--hitch-log")          # (also without the bare `--` before it)
	var i := 0
	while i < a.size():
		var k: String = a[i].trim_prefix("--")
		if i + 1 < a.size() and not a[i + 1].begins_with("--"):
			args[k] = a[i + 1]
			i += 2
		else:
			args[k] = true
			i += 1


var _ll := {"t": 0.0, "n": 0, "worst": 0.0, "proc": 0.0, "phys": 0.0, "gpu": 0.0, "cpu": 0.0}

## Test (--load-log): every half second the frame rate, the worst frame, and what the zones' loader is at.
func _load_log(dt: float) -> void:
	var vp := get_viewport().get_viewport_rid()
	if _ll.n == 0 and _ll.t == 0.0:
		RenderingServer.viewport_set_measure_render_time(vp, true)
	_ll.t += dt
	_ll.n += 1
	_ll.worst = maxf(_ll.worst, dt)
	_ll.proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	_ll.phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	_ll.gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_ll.cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	if _ll.t < 0.5:
		return
	var n := float(_ll.n)
	var at := ", ".join(zones._pending.keys().map(func(c): return "%s %s" % [c, zones._pending[c].zone.at]))
	print("LOAD %.1f s x %.0f z %.0f: %.0f fps, worst %.0f ms | process %.1f physics %.1f draw cpu %.1f gpu %.1f | building [%s] to add %d, to free %d, models waiting %d, enemies %d (%d made, %d after him), draws %d, prims %dk, video mem %d MB" % [Time.get_ticks_msec() / 1000.0,
		player.global_position.x, player.global_position.z, n / _ll.t, _ll.worst * 1000.0, _ll.proc / n, _ll.phys / n, _ll.cpu / n, _ll.gpu / n, at, zones._staging.size(), zones._retiring.size(), Enemy._wait.size(), World.enemies.size(),
		World.enemies.filter(func(e): return e._prepared).size(), World.enemies.filter(func(e): return e.state == Enemy.State.CHASE).size(),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	_ll = {"t": 0.0001, "n": 0, "worst": 0.0, "proc": 0.0, "phys": 0.0, "gpu": 0.0, "cpu": 0.0}


var _wall_zone: Zone                  # test (--wall-test)
var _flip_chest: Chest                # test (--chest-flip)
var _slope_corpse: Enemy              # test (--slope-kill)


func _setup_input() -> void:
	if DisplayServer.get_name() == "X11":
		# With input gathered up per frame, the engine takes a key let go and pressed again within
		# one frame for a held key repeating (a slow frame, a key smashed): the press was lost.
		Input.use_accumulated_input = false
	var keys := {
		"move_forward": [KEY_W, KEY_UP], "move_back": [KEY_S, KEY_DOWN],
		"turn_left": [KEY_A, KEY_LEFT], "turn_right": [KEY_D, KEY_RIGHT],
		"strafe_left": [KEY_Q], "strafe_right": [KEY_E],
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "menu": [KEY_ESCAPE], "help": [KEY_H],
		"target_next": [KEY_TAB], "auto_attack": [KEY_T], "bags": [KEY_B, KEY_I], "map": [KEY_M], "spellbook": [KEY_N], "camp": [KEY_C], "autorun": [KEY_NUMLOCK],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)


func _setup_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.32, 0.5, 0.78)
	sm.sky_horizon_color = Color(0.7, 0.78, 0.86)
	sm.ground_bottom_color = Color(0.25, 0.3, 0.2)
	sm.ground_horizon_color = Color(0.6, 0.66, 0.6)
	sky.sky_material = sm
	_sky = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.76, 0.85)
	env.fog_density = 0.002
	env.fog_aerial_perspective = 0.35
	# Color grade: generated textures and the filmic curve come out greyish; a little more
	# saturation and contrast gives the brighter, painted look of the older MMOs.
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	# Contact shade where things meet the ground (bushes, tufts, the hero's feet): Medium and
	# High (GameMenu.apply_quality).
	env.ssao_radius = 1.2
	env.ssao_intensity = 1.6
	env.ssao_power = 1.4
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	_env = env
	var we := WorldEnvironment.new()
	we.environment = env
	var mend := SoundPixels.new()
	we.compositor = Compositor.new()
	we.compositor.compositor_effects = [mend]
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.45
	sun.light_color = Color(1.0, 0.96, 0.88)
	var quality: Dictionary = GameMenu.QUALITY[String(args.get("quality", GameMenu.load_quality()))]
	env.ssao_enabled = bool(quality.get("ssao", false)) and not args.has("no-ssao")
	sun.shadow_enabled = quality.get("shadows", true)   # Low: none, blob shadows under units instead
	BlobShadow.enabled = not sun.shadow_enabled
	GameMenu.shadow_zones(sun, {"splits": int(args["splits"])} if args.has("splits") else quality)    # (--splits: test)
	# A small depth bias and no normal bias: Godot's default normal bias (2 texels) pushed a
	# low sun's shadows half a metre off the feet, and the heroes looked like they floated.
	# (A depth bias of 0.05 still keeps the grass free of shadow stripes.)
	sun.shadow_bias = float(args.get("shadow-bias", 0.05))
	sun.shadow_normal_bias = float(args.get("shadow-nbias", 0.0))
	sun.directional_shadow_max_distance = float(args.get("shadow-dist", GameMenu.QUALITY[String(args.get("quality", GameMenu.load_quality()))].shadow))
	_sun = sun
	_daynight = DayNight.new()
	_daynight.name = "DayNight"
	_daynight.sun = sun
	_daynight.env = env
	_daynight.mend = mend
	_daynight.sky = _sky
	_daynight.enabled = GameMenu.load_daynight()
	add_child(_daynight)
	add_child(sun)
	var weather := Weather.new()
	weather.name = "Weather"
	weather.daynight = _daynight
	if args.has("storm"):
		weather.forced = clampf(float(str(args.storm)) if str(args.storm).is_valid_float() else 1.0, 0.0, 1.0)   # test
	elif args.has("no-storm"):
		weather.forced = 0.0
	weather.demo = args.has("weather-demo")    # test: the weather's round quickly, over and over
	add_child(weather)
	var wind := Wind.new()
	wind.name = "Wind"
	if args.has("wind"):
		wind.forced_speed = float(args.wind)       # test: m/s, held
	if args.has("wind-dir"):
		wind.forced_dir = deg_to_rad(float(args["wind-dir"]))   # test: its way (0 toward +x), held
	add_child(wind)


## Test (cost of each effect, tools/bench.sh ... --off shadows,clutter): turns parts of the
## rendering off; repeated every half second so zones loaded later are covered too.
func _effects_off(what: PackedStringArray) -> void:
	for w in what:
		match w:
			"shadows":
				_sun.shadow_enabled = false
			"clutter":
				Clutter.set_quality(0.1, 0.0, 0.0)
			"grass":
				Clutter.set_quality(Clutter.radius, Clutter.density, 0.0)
			"ssao":
				_env.ssao_enabled = false
			"clutter-draw":
				if Clutter.instance:
					Clutter.instance.visible = false       # still built, not drawn
			"fxaa":
				get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			"fog":
				_env.fog_enabled = false
			"grade":
				_env.adjustment_enabled = false
			"sky":
				_daynight.set_process(false)
	for z: Zone in zones.zones.values():
		for w in what:
			match w:
				"scatter":
					if z.scatter:
						z.scatter.visible = false
				"buildings":
					if z.settlement:
						z.settlement.visible = false
				"terrain":
					if z.terrain and not z.terrain.has_meta("plain"):
						z.terrain.set_meta("plain", true)
						var m := StandardMaterial3D.new()
						m.albedo_color = Color(0.3, 0.45, 0.2)
						for mi: MeshInstance3D in z.terrain.find_children("*", "MeshInstance3D", false, false):
							if mi.name != "Lake":
								mi.material_override = m
				"terrain-shadow":
					for mi: MeshInstance3D in z.terrain.find_children("Chunk*", "MeshInstance3D", false, false):
						mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				"water":
					for mi: Node3D in z.terrain.find_children("Lake*", "MeshInstance3D", false, false):
						mi.visible = false


## Test (--recall-test, a shaman from level 10): Ancestral Recall 150 m from the checkpoint, first
## broken by a fight, then cast to its end ("RECALL").
func _recall_test() -> void:
	var p := player
	var off := Vector2(p.global_position.x - p.checkpoint.x, p.global_position.z - p.checkpoint.z).length()
	if _frame == 60:
		var at := p.checkpoint + Vector3(150, 0, 0)
		p.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
	if _frame in [90, 130]:
		p.stats.last_combat = -100.0
		p.gcd_until = 0.0
		p.loadout[0] = "ancestral_recall"
		p.use_ability(1)
		_st_at = Combatant.now()
		print("RECALL cast: %s, %.0f m from the save spot" % [p.casting.get("a", {}).get("name", "nothing"), off])
	if _frame == 110:
		p.stats.mark_combat()
	if _frame == 114:
		print("RECALL in combat: casting %s, '%s'" % [not p.casting.is_empty(), p.ability_problem(p.ability_by_id("ancestral_recall"))])
	if _frame > 130 and off < 5.0 and _st_at > 0.0:
		print("RECALL home after %.1f s, %.1f m from the save spot" % [Combatant.now() - _st_at, off])
		_st_at = 0.0


## Test (--shield-test, a shaman or druid): a Thorned champion's blow and the Lightning Shield (one
## orb a blow) or the druid's Thorns; then the Water Shield's mana over some seconds.
func _shield_test() -> void:
	var p := player
	if _frame == 60:
		_st_foe = World.enemies.filter(func(e): return not e.stats.dead and (e.kind == args["foe-kind"] if args.has("foe-kind") else not e.data.has("ranged"))).reduce(
			func(a, b): return a if a.global_position.distance_to(p.global_position) < b.global_position.distance_to(p.global_position) else b)
		_st_foe.modifier = "Thorned"
		_st_foe.stats.max_hp = 100000
		_st_foe.stats.hp = 100000
		p.stats.max_hp = 100000
		p.stats.hp = 100000
		if p.cls == "shaman":
			p._raise_shield("lightning_shield", {})
	elif _frame in [90, 120]:
		_st_foe.stats.stun_until = Combatant.now() + 60.0
		_st_foe.global_position = p.global_position + Vector3(1.5, 0.1, 0)
		var orbs := int(p.stats.buffs.get("lightning_shield", {}).get("charges", 0))
		var hp := [p.stats.hp, _st_foe.stats.hp]
		p.stats.take_damage(50, false, _st_foe.stats)
		print("SHIELDTEST a blow by the Thorned %s: orbs %d -> %d; he lost %d, it lost %d" % [_st_foe.kind, orbs, int(p.stats.buffs.get("lightning_shield", {}).get("charges", 0)),
			hp[0] - p.stats.hp, hp[1] - _st_foe.stats.hp])
	elif p.cls == "shaman":
		if _frame == 150:
			p.stats.mana = 10.0
			_st_at = Combatant.now()
			p.stats.mark_combat()
			p._raise_shield("water_shield", {"spell": Player.WATER_SPELL})
			p.stats.take_damage(50, false, _st_foe.stats)
		print("SHIELDTEST water: mana %.1f of %.0f after %.1f s (cost %.0f)" % [p.stats.mana, p.stats.max_mana, Combatant.now() - _st_at, p._base_mana(p.ability_by_id("water_shield"))])


## Test (--weapon-test): see the switch above.
func _weapon_test() -> void:
	var p := player
	var press := func(id: String) -> void:
		p.gcd_until = 0.0
		p.loadout[0] = id
		p.use_ability(1)
	if _frame == 60:
		_shield_test()
		p.stats.buffs.erase("lightning_shield")
		_st_foe.modifier = ""
		_st_foe.stats.max_hp = 100000000
		_st_foe.stats.hp = 100000000
		_st_foe.stats.stun_until = Combatant.now() + 60.0
		p.stats.mana = p.stats.max_mana
		var m := p.stats.mana
		press.call("windfury_weapon")
		print("WEAPON first %s, mana -%d, cooldowns %s, looks %s" % [p.stats.buffs.keys(), m - p.stats.mana, p.cooldowns, _weapon_looks()])
	elif _frame == 90:
		_st_foe.global_position = p.global_position - p.global_transform.basis.z * 1.5
		p.set_target(_st_foe)
		for i in 500:
			p._melee_land(_st_foe, 25.0, "attack1" if i % 2 == 0 else "offhand", 1.0, true, 0.0, "Physical", Callable())
		print("WEAPON 500 blows struck: the extra attacks follow")
	elif _frame == 200:
		print("WEAPON left before the change: %.1f s" % (float(p.stats.buffs.get("windfury_weapon", {}).get("until", 0.0)) - Combatant.now()))
		press.call("flametongue_weapon")
		print("WEAPON second %s, spells x%.2f, looks %s" % [p.stats.buffs.keys(), p.stats.buff_mult("spell"), _weapon_looks()])
	elif _frame == 230:
		for i in 500:
			p._cast_enchant(_st_foe)
		p.stats.buffs.clear()                    # (as death does)
		print("WEAPON 500 spells cast: the bolts follow")
	elif _frame == 360:
		print("WEAPON after the buffs were cleared %s, spells x%.2f, looks %s" % [p.stats.buffs.keys(), p.stats.buff_mult("spell"), _weapon_looks()])
		print("WEAPON saved as %s" % _weapon_saved())


## Test (--cast-test KINDS): see the switch above.
var _ct_foes: Array = []
var _ct_step := 0
var _ct_sum := {}
var _ct_start := 0.0


func _cast_test(kinds: String) -> void:
	var p := player
	if _frame == 60:
		for e in World.enemies:
			e.stats.stun_until = Combatant.now() + 600.0
		p.stats.max_hp = 10000000
		p.stats.hp = 10000000
		var list := kinds.split(",")
		for i in list.size():
			var spec := list[i].split(":")
			var r := spec[1] if spec.size() > 1 else ""
			var at := p.global_position - p.global_basis.z * 8.0 + p.global_basis.x * (i - (list.size() - 1) * 0.5) * 3.6
			at.y = World.height_at(at.x, at.z)
			var e := Enemy.new()
			e.setup(spec[0], p.stats.level if args.has("cast-sum") else 12, at, "Test Champion" if r == "champion" else "", "", "boss" if r == "boss" else "")
			e.no_respawn = true
			e.prepare()
			p.get_parent().add_child(e)
			e.global_position = at
			e.engage()
			_ct_foes.append(e)
		if args.has("cast-sum"):
			var armour := String(args["cast-sum"]).split(",")
			p.stats.defense = float(armour[0])
			p.stats.resistance = float(armour[1])
			_ct_start = Combatant.now()
			p.stats.damaged.connect(func(amount: int, _crit: bool, source: Combatant):
				var what: String = "%s %s" % [source.display_name if source else "?", "over time" if p.stats.ticking else ("white" if source and source.auto_hit else "hit")]
				_ct_sum[what] = _ct_sum.get(what, []) + [amount])
		print("CAST foes: %s" % [_ct_foes.map(func(e): return "%s %s mana %d" % [e.kind, e.stats.tier, e.stats.max_mana])])
	var last: Enemy = _ct_foes.back()
	if args.has("cast-break") and not last._cast.is_empty() and Combatant.now() - float(last._cast.start) > 0.5 and _ct_step < 3:
		_ct_step += 1
		print("CAST break %d (%s)" % [_ct_step, ["stun", "interrupt", "fear"][_ct_step - 1]])
		match _ct_step:
			1: last.stats.stun(1.0)
			2:
				last.interrupt(4.0, "Stone Shock")
				last.stats.hp = int(last.stats.max_hp * 0.4)      # (hurt: a warden's Sacred Ward, of another school, may still come)
			3: last.stats.add_buff("fear", 1.0, {})
	if args.has("cast-sum") and _frame % 300 == 0:
		var all := 0
		for k: String in _ct_sum:
			var n := 0
			for a: int in _ct_sum[k]:
				n += a
			all += n
			print("CAST sum %3.0f s: %s: %d in %d, about %d each" % [Combatant.now() - _ct_start, k, n, _ct_sum[k].size(), n / _ct_sum[k].size()])
		print("CAST sum %3.0f s: all %d, %.0f a second, his health %d" % [Combatant.now() - _ct_start, all, all / maxf(1.0, Combatant.now() - _ct_start), Rules.grow(float(p.stats.base.hp), p.stats.level, true)])
	if _frame % 300 == 0:
		print("CAST now: %s" % [_ct_foes.map(func(e): return "%s %d m, mana %d, shoots %s, raised %d, standing %d" % [e.stats.tier, e.global_position.distance_to(p.global_position), e.stats.mana, e.shoots(),
			e._raised, e._minions.filter(func(m): return is_instance_valid(m) and not m.stats.dead).size()])])


## Test (--storm-test): see the switch above.
func _storm_test() -> void:
	var p := player
	var state := func() -> String:
		return "shields %s, orbs %s" % [p.stats.buffs.keys().filter(func(k): return k.ends_with("_shield")), p.stats.buffs.get("lightning_shield", {}).get("charges", 0)]
	var wait := func(sec: float) -> void:            # (by the orbs' clock, not the frames')
		var t0 := Combatant.now()
		while Combatant.now() < t0 + sec:
			await get_tree().process_frame
	if _frame == 60:
		for e in World.enemies:
			e.stats.stun_until = Combatant.now() + 600.0
		p.stats.max_hp = 1000000
		p.stats.hp = 1000000
		for i in 4:
			# in melee reach, in melee reach, 8 m off, 14 m off
			var at: Vector3 = p.global_position + [Vector3(0, 0, -1.5), Vector3(1.5, 0, 0), Vector3(-8, 0, 0), Vector3(0, 0, 14)][i]
			at.y = World.height_at(at.x, at.z)
			var e := Enemy.new()
			e.setup("bandit", 16, at)
			e.no_respawn = true
			e.prepare()
			p.get_parent().add_child(e)
			e.global_position = at
			e.stats.max_hp = 100000000
			e.stats.hp = 100000000
			e.engage()
			e.stats.stun_until = Combatant.now() + 600.0
			_ct_foes.append(e)
			World.enemies.append(e)
		p.set_target(_ct_foes[0])
		p._raise_shield("water_shield", {"spell": Player.WATER_SPELL})
		p._enchant_weapons("windfury_weapon")
		print("STORM passives %s, %s" % [p.passive_loadout, state.call()])
	elif _frame == 65:
		# Windfury's own blows set off nothing: no weapon enchantment (venom), no orb made or spent, no more Windfury.
		p.equipped.main["enchant"] = "poison"
		p._raise_shield("lightning_shield", {})
		p.stats.buffs.lightning_shield.charges = 2
		var was: String = state.call()
		var made: Array = p.passive_loadout.duplicate()
		p.passive_loadout.assign(["Stormbringer", "Lord of Thunder"])
		p._fury_blow = true
		for i in 500:
			p._melee_land(_ct_foes[0], 25.0, "attack1", 1.0, true, 0.0, "Physical", Callable())
		p._fury_blow = false
		p.passive_loadout.assign(made)
		print("STORM 500 Windfury blows: %s, before %s; venom %s; the foe 8 m off lost %d" % [state.call(), was, _ct_foes[0].stats.dots.has("venom"), _ct_foes[2].stats.max_hp - _ct_foes[2].stats.hp])
	elif _frame == 160:
		print("STORM 95 frames on: the second foe in reach lost %d (Windfury from Windfury)" % (_ct_foes[1].stats.max_hp - _ct_foes[1].stats.hp))
		p._raise_shield("water_shield", {"spell": Player.WATER_SPELL})
		# The bolts (only they reach the foe 8 m off) are Lord of Thunder's, not Stormbringer's.
		var both: Array = p.passive_loadout.duplicate()
		p._make_orb()
		for only in ["Stormbringer", "Lord of Thunder"]:
			p.passive_loadout.assign([only])
			var before: int = _ct_foes[2].stats.hp
			for i in 500:
				p._melee_land(_ct_foes[0], 25.0, "attack1", 1.0, true, 0.0, "Physical", Callable())
			print("STORM only %s, 500 blows: the foe 8 m off lost %d; %s" % [only, before - _ct_foes[2].stats.hp, state.call()])
		p.passive_loadout.assign(both)
		for i in 500:
			p._melee_land(_ct_foes[0], 25.0, "attack1", 1.0, true, 0.0, "Physical", Callable())
		print("STORM 500 blows on the first: %s; venom %s" % [state.call(), _ct_foes[0].stats.dots.has("venom")])
	elif _frame == 220:
		print("STORM hp lost, by foe (melee, melee, 8 m, 14 m): %s; aimed at the first still: %s" % [_ct_foes.map(func(e): return e.stats.max_hp - e.stats.hp), p.target == _ct_foes[0]])
		p.stats.buffs.erase("lightning_shield")
		p._make_orb()
		p._raise_shield("water_shield", {"spell": Player.WATER_SPELL})
		print("STORM water cast over a made orb: %s" % state.call())
		p._raise_shield("lightning_shield", {})
		print("STORM lightning cast: %s" % state.call())
		p._raise_shield("water_shield", {"spell": Player.WATER_SPELL})
		print("STORM water cast over it: %s" % state.call())
		for i in 3:
			p._make_orb()
	elif _frame == 310:
		print("STORM look: %s, orbs shown %d" % [state.call(), p.get_node("LightningShieldFx")._orbs.size()])
		# From none, with no blow struck: one every 5 s, no fourth; one spent comes back after 5 s.
		p.stats.buffs.erase("lightning_shield")
		p._raise_shield("water_shield", {"spell": Player.WATER_SPELL})
		print("STORM none left at %.1f: %s" % [Combatant.now(), state.call()])
		await wait.call(18.0)
		print("STORM 18 s on: %s" % state.call())
		p._lightning_orb(_ct_foes[0], "test")
		print("STORM one spent at %.1f: %s" % [Combatant.now(), state.call()])
		await wait.call(6.0)
		print("STORM 6 s on: %s, orbs shown %d" % [state.call(), p.get_node("LightningShieldFx")._orbs.size()])
		# No Windfury Weapon: the one 8 m off killed, Windfury fells one beside him, that kill the other (--dmg-log: two "WINDFURY").
		p.passive_loadout.assign(["Stormbringer"])           # (Elemental Overload and the orbs kill too)
		p.stats.buffs.erase("lightning_shield")
		p.stats.buffs.erase("windfury_weapon")
		p.auto_attacking = false
		_ct_foes[0].stats.hp = 1
		_ct_foes[1].stats.hp = 1
		_ct_foes[2].stats.take_damage(200000000, false, p.stats)
		print("STORM kill: dead %s" % [_ct_foes.map(func(e): return e.stats.dead)])
		await wait.call(4.0)
		print("STORM 4 s after the kill: dead %s" % [_ct_foes.map(func(e): return not is_instance_valid(e) or e.stats.dead)])


class SlowToFree extends Node:
	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			OS.delay_msec(5)


## Test (--leave-test): the merchant's goods listed ("LEAVE shop"), then the next zone built, attached
## and left again at once, its nodes still waiting to be added and its ground freed first (that crashed the game).
func _leave_test() -> void:
	player.global_position = zones.zone_at(player.global_position).settlement.to_global(Settlement.MERCHANT_AT + Vector3(2.0, 0.5, 1.0))
	await get_tree().create_timer(1.0, false).timeout
	if not _bags.visible:
		_bags.toggle()
	await get_tree().create_timer(1.0, false).timeout
	print("LEAVE shop: %d goods, listed: %s" % [_bags._shop.size(), ", ".join(_bags._shop_list.get_children().map(func(b): return String(b.get("text"))))])
	var cell := Vector2i(1, 0)
	zones.request(cell)
	while not zones.zones.has(cell):
		await get_tree().process_frame
	var z: Zone = zones.zones[cell]
	print("LEAVE zone attached, %d nodes waiting, %d enemies known" % [zones._staging.size(), World.enemies.size()])
	var ground := z.terrain
	var folk := z.settlement.get_children().filter(func(n): return n is Villager).size()
	zones._retire(z)
	zones.zones.erase(cell)
	# (the ground freed before the town's people are in: what a slow frame or two brings about)
	while is_instance_valid(ground):
		var n = zones._retiring.pop_front()
		if is_instance_valid(n):
			n.free()
	for i in 60:
		zones._retiring.push_front(SlowToFree.new())       # (each takes a frame's time for freeing, as big ground does)
	print("LEAVE ground freed; town still there %s, %d people in it, %d nodes waiting" % [is_instance_valid(z) and is_instance_valid(z.settlement), folk, zones._staging.size()])
	while not zones._staging.is_empty() or not zones._retiring.is_empty():
		for i in 8:
			zones._free_some()
		await get_tree().process_frame
	print("LEAVE done: zone freed %s, %d enemies known, all valid %s" % [not is_instance_valid(z), World.enemies.size(), World.enemies.all(func(e): return is_instance_valid(e))])


## Test (--bloodlust-test): see the switch above.
func _bloodlust_test() -> void:
	var p := player
	for e in World.enemies:
		e.stats.stun_until = Combatant.now() + 600.0
	p.stats.max_hp = 1000000
	p.stats.hp = 1000000
	for i in 3:
		var at: Vector3 = p.global_position + [Vector3(0, 0, -1.5), Vector3(1.5, 0, 0), Vector3(-8, 0, 0)][i]
		at.y = World.height_at(at.x, at.z)
		var e := Enemy.new()
		e.setup("bandit", 16, at)
		e.no_respawn = true
		e.prepare()
		p.get_parent().add_child(e)
		e.global_position = at
		e.stats.max_hp = 100000000
		e.stats.hp = 100000000
		e.engage()
		e.stats.stun_until = Combatant.now() + 600.0
		_ct_foes.append(e)
		World.enemies.append(e)
	p.set_target(_ct_foes[0])
	p.auto_attacking = false
	var bolt: Dictionary = p.ability_by_id("storm_bolt")
	var cast := func() -> String:
		p.gcd_until = 0.0
		p.loadout[0] = "storm_bolt"
		p.rotation.y = 0.0                       # (toward the first foe)
		var why := p.ability_problem(bolt)
		p.use_ability(1)
		if p.casting.is_empty():
			return "no cast: '%s'" % why
		var t0 := Combatant.now()
		while not p.casting.is_empty() and Combatant.now() - t0 < 4.0:
			await get_tree().physics_frame
		return "a bolt cast in %.2f s (listed %.2f, now %.2f)" % [Combatant.now() - t0, bolt.cast, p.cast_time(bolt)]
	print("LUST before: swing %.2f s, %s" % [p._swing(), await cast.call()])
	p.gcd_until = 0.0
	p.loadout[1] = "bloodlust"
	print("LUST problem '%s'" % p.ability_problem(p.ability_by_id("bloodlust")))
	p.use_ability(2)
	var t1 := Combatant.now()
	print("LUST on: buff %s for %.1f s, cooldown %.1f s, swing %.2f s, %s" % [p.stats.has_buff("bloodlust"), float(p.stats.buffs.bloodlust.until) - t1, float(p.cooldowns.bloodlust) - t1, p._swing(), await cast.call()])
	# The one 8 m off killed (no Windfury Weapon): Stormbringer fells one beside him, that kill the other. 3 kills, 15 s.
	p.auto_attacking = false
	p.passive_loadout.assign(["Stormbringer", "", ""])
	_ct_foes[0].stats.hp = 1
	_ct_foes[1].stats.hp = 1
	var was := float(p.cooldowns.bloodlust)
	var until := float(p.stats.buffs.bloodlust.until)
	_ct_foes[2].stats.take_damage(200000000, false, p.stats)
	await get_tree().create_timer(3.0, false).timeout
	print("LUST kills: dead %s, cooldown shorter by %.1f s, lasts %.1f s longer" % [_ct_foes.map(func(e): return not is_instance_valid(e) or e.stats.dead), was - float(p.cooldowns.bloodlust), float(p.stats.buffs.bloodlust.until) - until])
	p.stats.buffs.bloodlust.until = Combatant.now() + 0.5
	await get_tree().create_timer(2.5, false).timeout
	print("LUST over: swing %.2f s, cast %.2f s, effect gone %s" % [p._swing(), p.cast_time(bolt), not p.has_node("BloodlustFx") and not p.has_node("BloodlustOld") and p.model.find_children("*", "MeshInstance3D", true, false).all(func(g): return g.material_overlay == null)])


## Test (--suffer-test): see the switch above.
func _suffer_test() -> void:
	var p := player
	p.set_passive_loadout(["", "", ""])
	var e := Enemy.new()
	var at := p.global_position - p.global_transform.basis.z * 7.0
	at.y = World.height_at(at.x, at.z)
	e.setup("bandit", p.stats.level, at)
	e.no_respawn = true
	e.prepare()
	p.get_parent().add_child(e)
	e.global_position = at
	e.stats.max_hp = 10000000
	e.stats.hp = e.stats.max_hp
	World.enemies.push_front(e)
	e.stats.stun(600.0)
	p.set_target(e)
	p.loadout[0] = "suffering"
	if String(args["suffer-test"]) == "look":
		while _frame < 100:
			await get_tree().process_frame
		p.use_ability(1)
		return
	p.stats.mana = p.stats.max_mana
	var cast := func(share: float) -> int:
		e.stats.hp = int(e.stats.max_hp * share)
		p.cooldowns.erase("suffering")
		p.gcd_until = 0.0
		p.stats.mana = p.stats.max_mana
		var hp := e.stats.hp
		p.use_ability(1)
		return hp - e.stats.hp                              # (in the same frame: no missile)
	print("SUFFER one cast: %d damage at once, %.0f mana, cooldown %.1f s" % [cast.call(1.0), p.stats.max_mana - p.stats.mana, float(p.cooldowns.get("suffering", 0.0)) - Combatant.now()])
	p.gcd_until = 0.0
	print("SUFFER again: '%s'" % p.ability_problem(p.ability_by_id("suffering")))
	p.stats.rng.seed = 5
	var sums := {}
	for share: float in [1.0, 0.31, 0.29]:
		sums[share] = 0
		for i in 300:
			sums[share] += int(cast.call(share))
	print("SUFFER mean of 300: %.1f at full health, %.1f at 31%%, %.1f at 29%%: x%.2f" % [sums[1.0] / 300.0, sums[0.31] / 300.0, sums[0.29] / 300.0, float(sums[0.29]) / sums[1.0]])
	cast.call(1.0)
	e.stats.hp = 3
	p.cooldowns["mind_blast"] = Combatant.now() + 9.0
	e.stats.take_damage(100, false, p.stats)
	print("SUFFER after another kill: dead %s, on cooldown %s (Mind Blast %s)" % [e.stats.dead, p.cooldowns.has("suffering"), p.cooldowns.has("mind_blast")])
	get_tree().quit()


## A bandit standing still 7 m before the hero, stunned, with a great deal of health (tests).
func _dummy() -> Enemy:
	var p := player
	var e := Enemy.new()
	var at := p.global_position - p.global_transform.basis.z * 7.0
	at.y = World.height_at(at.x, at.z)
	e.setup("bandit", p.stats.level, at)
	e.no_respawn = true
	e.prepare()
	p.get_parent().add_child(e)
	e.global_position = at
	e.stats.max_hp = 100000000
	e.stats.hp = e.stats.max_hp
	World.enemies.push_front(e)
	e.stats.stun(600.0)
	p.set_target(e)
	return e


## Test (--resist-test): see the switch above.
func _resist_test() -> void:
	var p := player
	p.set_passive_loadout(["", "", ""])
	var e := _dummy()
	p.stats.crit_chance = -5.0                               # (none: the means settle sooner)
	var ab := {}
	for id in ["mind_blast", "suffering", "mind_flay", "mind_pain"]:
		ab[id] = p.ability_by_id(id)
	var mean := func(id: String) -> float:
		var sum := 0
		p.stats.rng.seed = 7
		for i in 50:
			e.stats.hp = e.stats.max_hp
			e.stats.dots.clear()
			if id == "mind_flay":
				p.casting = {"a": ab[id], "target": e, "channel": true}
				p._channel_tick(ab[id], e.global_position)
				p.casting = {}
			else:
				p._execute(ab[id])
			sum += int(e.stats.dots.mind_pain.amount) if id == "mind_pain" else e.stats.max_hp - e.stats.hp
		return sum / 50.0
	for form in [false, true]:
		if form:
			p.shadowform_on()
		var plain := {}
		e.stats.types = ["Physical"]
		for id in ab:
			plain[id] = mean.call(id)
		for types: Array in [["Physical", "Dark"], ["Dark"], ["Dark", "Fire"], ["Dark", "Holy"], ["Physical", "Holy"]]:
			e.stats.types = types
			var out := []
			for id in ab:
				out.append("%s x%.2f" % [id, float(mean.call(id)) / float(plain[id])])
			print("RESIST Shadow Form %s, %s: %s" % [form, types, ", ".join(out)])
	e.stats.types = ["Physical"]
	for form in [true, false]:
		if not form:
			p.stats.buffs.erase("shadowform")
		var by := []
		for r: float in [5.0, 8.0, 14.0, 16.0]:                # (a pig's, an ordinary one's, a boss's, a dragon's)
			e.stats.resistance = Rules.grow(r, e.stats.level)
			by.append("%d: %.0f" % [r, float(mean.call("mind_blast"))])
		print("RESIST Shadow Form %s, Mind Blast by Resistance: %s" % [form, ", ".join(by)])
	get_tree().quit()


## Test (--reflect-test, a paladin, with --dmg-log): see the switch above.
func _reflect_test() -> void:
	var p := player
	var s := p.stats
	var e := _dummy()
	e.global_position = p.global_position - p.global_transform.basis.z * 2.0
	s.max_hp = 100000000
	p.equipped["off"] = {"kind": "shield", "name": "Test shield", "ilvl": 1}
	for en: String in Items.ENCHANTS:
		p.equipped.main["enchant"] = en
		p.equipped.main["enchant_lvl"] = 10
		for part in ["struck", "blows"]:
			s.buffs.clear()
			s.add_buff("retribution_aura", 600.0, {})
			s.add_buff("holy_shield" if part == "struck" else "holy_seal", 600.0, {})
			print("REFLECT %s %s" % [en, part])
			var had := e.stats.hp
			for i in 100:
				s.hp = s.max_hp
				if part == "struck":
					s.absorb = 20
					s.absorb_reflect = 1.0
					s.take_damage(p.holy_block(100, e), false, e.stats)
				else:
					p._melee_land(e, 25.0, "attack1", 1.0, true, 0.0, "Physical", Callable())
			print("REFLECT end, %d dealt" % (had - e.stats.hp))
			e.stats.dots.clear()
			e.stats.hp = e.stats.max_hp
	get_tree().quit()


## Test (--dark-ward): see the switch above.
func _dark_ward_test() -> void:
	var p := player
	p.set_passive_loadout(["", "", ""])
	var e := _dummy()
	var s := p.stats
	var ward := p.ability_by_id("ward_of_darkness")
	var light := p.ability_by_id("ward_of_light")
	if str(args["dark-ward"]) == "look":
		p.shadowform_on()
		while _frame < 160:
			await get_tree().process_frame
		s.mana = s.max_mana
		p.loadout[0] = "ward_of_darkness"
		p.use_ability(1)
		while _frame < int(args.get("ward-hit", "100000")):
			await get_tree().process_frame
		s.take_damage(maxi(1, s.absorb / 3), false, e.stats)
		return
	var use := func(id: String) -> void:
		p.loadout[0] = id
		p.gcd_until = 0.0
		s.mana = s.max_mana
		p.use_ability(1)
	print("DARKWARD without the form: '%s'" % p.ability_problem(ward))
	use.call("ward_of_light")
	var much := s.absorb
	s.absorb = 0
	p.cooldowns.clear()
	p.shadowform_on()
	s.max_hp = 1000000
	s.hp = 500000
	use.call("ward_of_darkness")
	var left := func(a: Dictionary) -> float: return maxf(0.0, float(p.cooldowns.get(a.id, 0.0)) - Combatant.now())
	print("DARKWARD up: absorbs %d (Ward of Light %d), mana -%d, cooldowns %.0f and %.0f s, form %s, damage taken x%.3f" % [s.absorb, much, s.max_mana - s.mana, left.call(ward), left.call(light), s.has_buff("shadowform"), s.buff_mult("dmg_taken")])
	var hp := e.stats.hp
	var own := s.hp
	var had := s.absorb
	s.take_damage(100, false, e.stats)
	print("DARKWARD a blow of 100: soaked %d, dealt back %d, he heals %d" % [had - s.absorb, hp - e.stats.hp, s.hp - own])
	hp = e.stats.hp
	had = s.absorb
	s.ticking = true
	s.take_damage(100, false, e.stats)
	s.ticking = false
	print("DARKWARD a tick of 100: soaked %d, dealt back %d" % [had - s.absorb, hp - e.stats.hp])
	e.stats.add_buff("mind_rot", 15.0, {"dark_taken": 1.3, "charges": 10, "debuff": true})
	hp = e.stats.hp
	had = s.absorb
	s.take_damage(100, false, e.stats)
	print("DARKWARD with 10 Mind Rot on it: soaked %d, dealt back %d" % [had - s.absorb, hp - e.stats.hp])
	e.stats.buffs.erase("mind_rot")
	had = s.absorb
	hp = e.stats.hp
	own = s.hp
	s.take_damage(had * 3, false, e.stats)
	print("DARKWARD broken by %d: %d were left, dealt back %d, lost %d health; buff %s, damage taken x%.3f" % [had * 3, had, hp - e.stats.hp, own - s.hp, s.has_buff("ward_of_darkness"), s.buff_mult("dmg_taken")])
	p.cooldowns.clear()
	use.call("ward_of_darkness")
	use.call("shadowform")
	print("DARKWARD the form left: absorbs %d, reflects %.0f%%, buffs %s" % [s.absorb, s.absorb_reflect * 100.0, s.buffs.keys()])
	p.cooldowns.clear()
	p.shadowform_on()
	use.call("ward_of_darkness")
	p.cooldowns.clear()
	use.call("ward_of_light")
	print("DARKWARD Ward of Light over it: absorbs %d, reflects %.0f%%, buffs %s" % [s.absorb, s.absorb_reflect * 100.0, s.buffs.keys()])
	p.shadowform_on()
	p.cooldowns.clear()
	use.call("ward_of_darkness")
	await get_tree().create_timer(0.5, false).timeout
	print("DARKWARD effect there %s" % p.has_node("DarkWardFx"))
	use.call("shadowform")
	await get_tree().create_timer(2.5, false).timeout
	print("DARKWARD effect gone %s" % (not p.has_node("DarkWardFx")))
	get_tree().quit()


## Test (--rot-test): see the switch above.
func _rot_test() -> void:
	var p := player
	p.set_passive_loadout(["Mind Rot", "", "", ""].slice(0, Player.PASSIVE_SLOTS) + Array(range(maxi(0, Player.PASSIVE_SLOTS - 4))).map(func(_i): return ""))
	var e := Enemy.new()
	var at := p.global_position - p.global_transform.basis.z * 9.0
	e.setup("bandit", p.stats.level, at)
	e.no_respawn = true
	e.prepare()
	p.get_parent().add_child(e)
	e.global_position = at
	e.stats.max_hp = 10000000
	e.stats.hp = e.stats.max_hp
	World.enemies.push_front(e)
	e.stats.stun(600.0)
	p.set_target(e)
	var mean := func() -> float:
		var sum := 0.0
		for i in 3000:
			sum += p.stats.roll_spell(e.stats, 100.0, "Dark").amount
		return sum / 3000.0
	var holy := func() -> float:
		var sum := 0.0
		for i in 3000:
			sum += p.stats.roll_spell(e.stats, 100.0, "Holy").amount
		return sum / 3000.0
	var dark0: float = mean.call()
	var holy0: float = holy.call()
	p._spell_hit(e, 10.0, "Holy", false)
	print("ROT passive %s; after a Holy hit: %s" % [p.has_passive("Mind Rot"), e.stats.buffs.has("mind_rot")])
	for i in 101:
		p._spell_hit(e, 10.0, "Dark", false)
		print("ROT hit %d: %d stacks, Dark x%.3f (measured), %.1f s left" % [i + 1, e.stats.buffs.mind_rot.charges, float(mean.call()) / dark0, float(e.stats.buffs.mind_rot.until) - Combatant.now()])
	print("ROT Holy x%.3f; aura %s" % [float(holy.call()) / holy0, e.stats.auras().filter(func(x): return x.id == "mind_rot")])
	p.stats.mana = p.stats.max_mana
	e.stats.buffs.erase("mind_rot")
	p.mind_pain(e)
	print("ROT Dark Domain's Mind Pain adds none: %s" % not e.stats.buffs.has("mind_rot"))
	p.loadout[0] = "mind_pain"
	p.gcd_until = 0.0
	p.use_ability(1)
	print("ROT Mind Pain cast: stacks %s" % e.stats.buffs.get("mind_rot", {}).get("charges", 0))
	e.stats.dots.mind_pain.amount = 1000
	var hp := e.stats.hp
	var t0 := Combatant.now()                          # (the clock of the buffs, not the frames')
	while Combatant.now() < t0 + 3.3:
		await get_tree().process_frame
	print("ROT a tick of 1000 at 1 stack: %d; stacks after it %d" % [hp - e.stats.hp, e.stats.buffs.mind_rot.charges])
	while Combatant.now() < t0 + 15.8:
		await get_tree().process_frame
	print("ROT after 15.8 s: %s" % ["still there" if e.stats.buffs.has("mind_rot") else "gone"])
	get_tree().quit()


## Test (--aa): another anti-aliasing than the game's own.
func _anti_alias(how: String) -> void:
	var v := get_viewport()
	v.msaa_3d = {"msaa2": Viewport.MSAA_2X, "msaa4": Viewport.MSAA_4X, "msaa8": Viewport.MSAA_8X}.get(how, Viewport.MSAA_DISABLED)
	v.screen_space_aa = {"smaa": Viewport.SCREEN_SPACE_AA_SMAA, "off": Viewport.SCREEN_SPACE_AA_DISABLED}.get(how, Viewport.SCREEN_SPACE_AA_FXAA)
	v.use_taa = how == "taa"
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2 if how == "fsr2" else Viewport.SCALING_3D_MODE_BILINEAR
	v.scaling_3d_scale = 2.0 if how == "ss2" else 1.0


## Test (--aa-test): see the switch above.
func _aa_test() -> void:
	var cam := Camera3D.new()
	add_child(cam)
	var old := get_viewport().get_camera_3d()
	cam.fov = old.fov
	cam.near = old.near
	cam.far = old.far
	cam.current = true
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for tree: AnimationTree in get_tree().root.find_children("*", "AnimationTree", true, false):
		tree.active = false              # (everybody still: what changes is flicker)
	var views := String(args.eyes).split(";")
	for how in String(args.get("aa-list", "fxaa,off,smaa,msaa2,msaa4,taa,fsr2,ss2")).split(","):
		_anti_alias(how)
		for vi in views.size():
			var c := views[vi].split_floats(",")
			var eye := Vector3(c[0], c[1], c[2])
			var to := Vector3(c[3], c[4], c[5])
			if args.has("aa-from-hero"):         # (the view in the hero's own axes, from his feet)
				eye = player.global_transform * eye
				to = player.global_transform * to
			cam.look_at_from_position(eye, to)
			var rng := RandomNumberGenerator.new()
			rng.seed = 4
			var px := eye.distance_to(to) * 0.00033           # (under half a pixel there)
			for i in 10:
				await get_tree().process_frame
			var ms := 0.0
			for i in 20:
				await get_tree().process_frame
				ms += RenderingServer.viewport_get_measured_render_time_gpu(vp)
			print("AA %s, view %d: %.1f ms a frame on the GPU, %d MB of video memory" % [how, vi, ms / 20.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
			for k in 8:
				cam.global_position = eye + cam.global_basis * Vector3(rng.randf_range(-px, px), rng.randf_range(-px, px), 0)
				for i in 4:
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().get_region(Rect2i(600, 280, 720, 520)).save_png("%s/aa_%s_v%d_%d.png" % [args["aa-test"], how, vi, k])
	get_tree().quit()


## Test (--daze-test): see the switch above.
func _daze_test() -> void:
	var p := player
	var e := Enemy.new()
	var at := p.global_position + p.global_transform.basis.z * 2.0
	e.setup("bandit", p.stats.level, at)
	e.no_respawn = true
	e.prepare()
	p.get_parent().add_child(e)
	e.global_position = at
	e.stats.stun(600.0)
	p.stats.max_hp = 100000000
	var hits := {
		"melee": func(): e._hit_player(10.0, "Bite"),
		"shot (physical, not melee)": func(): e._hit_player(10.0, "pistol_shot", false),
		"spell": func(): p.stats.take_damage(10, false, e.stats),
		"ground effect": func(): p.stats.take_periodic(10, false, e.stats)}
	for cheetah in [false, true]:
		if cheetah:
			p.stats.add_buff("aspect_cheetah", 600.0, {})
		for what in hits:
			var n := 0
			for i in 500:
				p.stats.hp = p.stats.max_hp
				p.stats.slow_until = 0.0
				hits[what].call()
				if p.stats.slow_name == "Dazed" and Combatant.now() < p.stats.slow_until:
					n += 1
			print("DAZE %s%s: %d of 500" % [what, ", Cheetah" if cheetah else "", n])
	get_tree().quit()


## Test (--fire-kill-test): see the switch above.
func _fire_kill_test() -> void:
	var p := player
	var foe := func(ahead: float) -> Enemy:
		var e := Enemy.new()
		var at := p.global_position - p.global_transform.basis.z * ahead
		e.setup("bandit", p.stats.level, at)
		e.no_respawn = true
		e.prepare()
		p.get_parent().add_child(e)
		e.global_position = at
		e.stats.stun(600.0)
		World.enemies.append(e)
		return e
	var left := func() -> float: return float(p.cooldowns.get("blastwave", 0.0)) - Combatant.now()
	for worn in [["Firestarter"], []]:
		p.passive_loadout.assign(worn)
		p.cooldowns["blastwave"] = Combatant.now() + 12.0
		for i in 3:
			(foe.call(20.0) as Enemy).stats.take_damage(10000000, false, p.stats)
			print("FIREKILL %s, kill %d: %.1f s left of 12" % [worn, i + 1, left.call()])
	# Two killed by the blast itself.
	p.passive_loadout.assign(["Firestarter"])
	p.cooldowns.erase("blastwave")
	for i in 2:
		(foe.call(2.0 + i) as Enemy).stats.hp = 1
	p.stats.mana = p.stats.max_mana
	p.gcd_until = 0.0
	p.loadout[0] = "blastwave"
	p.use_ability(1)
	print("FIREKILL Blastwave killing two: %.1f s left" % left.call())
	get_tree().quit()


## Test (--cast-death): see the switch above.
func _cast_death() -> void:
	var foes: Array[Enemy] = []
	for i in 3:
		var e := Enemy.new()
		var b := player.global_transform.basis
		var at := player.global_position - b.z * 5.0 + b.x * (i - 1) * 2.2
		e.setup(String(args["cast-death"]), player.stats.level, at)
		e.no_respawn = true
		e.prepare()
		player.get_parent().add_child(e)
		e.global_position = at
		World.enemies.push_front(e)
		foes.append(e)
	var wait := func(s: float) -> void:
		var t0 := Combatant.now()
		while Combatant.now() < t0 + s:
			await get_tree().process_frame
	await wait.call(0.5)
	for e in foes:
		e.engage()
		e._begin_cast("bolt", 5.0, 5.0)
	await wait.call(0.6)
	for e in foes:
		print("CASTDEATH %s casting %s, pose %.2f" % [e.kind, not e._cast.is_empty(), e.humanoid.anim._cast])
		e.stats.take_damage(10000000, false, player.stats)
	await wait.call(4.0)
	for e in foes:
		var p := e.humanoid.bone_global("Head")
		var h := e.humanoid.bone_global("Hips")
		print("CASTDEATH dead %s: head %.2f m, hips %.2f m over the ground, body sunk %.2f m, pose %.2f" % [e.stats.dead,
			p.y - World.height_at(p.x, p.z), h.y - World.height_at(h.x, h.z), -e._model.position.y, e.humanoid.anim._cast])


## Test (--command-test): see the switch above.
func _command_test() -> void:
	var p := player
	for e in World.enemies:
		e.stats.stun_until = Combatant.now() + 600.0
	p.stats.max_hp = 1000000
	p.stats.hp = 1000000
	p.passive_loadout.assign(["", "", ""])
	# Out in the open: the way round from the hero with nothing between the spots used below.
	var turn := 0.0
	var spot := func(off: Vector3, y: float) -> Vector3:
		var v := p.global_position + off.rotated(Vector3.UP, turn)
		return Vector3(v.x, World.height_at(v.x, v.z) + y, v.z)
	var space := get_viewport().world_3d.direct_space_state
	var open := false
	while not open and turn < TAU:
		open = true
		for w: Array in [[Vector3.ZERO, Vector3(0, 0, -9)], [Vector3.ZERO, Vector3(-4, 0, -11)], [Vector3(0, 0, -9), Vector3(3, 0, -11)], [Vector3(-3, 0, -9), Vector3(-4, 0, -11)], [Vector3(-3, 0, -9), Vector3(0, 0, -9)], [Vector3(-4, 0, -11), Vector3(3, 0, -11)]]:
			for y: float in [0.7, 1.2]:
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot.call(w[0], y), spot.call(w[1], y), 1, [p.get_rid()]))
				if open and not hit.is_empty():
					open = false
					print("COMMAND turned %.1f: %s in the way at %s" % [turn, (hit.collider as Node).name, hit.position])
		if not open:
			turn += 0.3
	print("COMMAND open ground %s, turned %.1f" % [open, turn])
	var foe := func(off: Vector3) -> Enemy:
		var at: Vector3 = spot.call(off, 0.0)
		var e := Enemy.new()
		e.setup("bandit", 20, at)
		e.no_respawn = true
		e.prepare()
		p.get_parent().add_child(e)
		e.global_position = at
		e.stats.max_hp = 1000000
		e.stats.hp = 1000000
		World.enemies.push_front(e)
		return e
	var told := [""]
	p.message.connect(func(m: String) -> void: told[0] = m)
	p.refused.connect(func(m: String) -> void: told[0] = m)
	var press := func() -> String:
		told[0] = ""
		p.stats.mana = p.stats.max_mana
		p.gcd_until = 0.0
		p.look_at(Vector3(p.target.global_position.x, p.global_position.y, p.target.global_position.z))
		p.loadout[0] = "dark_command"
		p.use_ability(1)
		return told[0]
	var wait := func(s: float) -> void: await get_tree().create_timer(s, false).timeout
	var a: Enemy = foe.call(Vector3(0, 0, -9))
	p.set_target(a)
	print("COMMAND alone: '%s', commanded %s, cooldown %s" % [press.call(), a.commander != null, p.cooldowns.has("dark_command")])
	var b: Enemy = foe.call(Vector3(3, 0, -11))
	var far: Enemy = foe.call(Vector3(0, 0, -24))
	print("COMMAND with one idle 3.6 m from it: '%s', commanded %s, its foe the near one %s, cooldown %.1f s, auto-attack %s" % [press.call(), a.commander == p, a._foe == b, float(p.cooldowns.get("dark_command", 0.0)) - Combatant.now(), p.auto_attacking])
	await wait.call(4.5)
	print("COMMAND 4.5 s later: still %s, the near one lost %d and fights back %s, the far one %d, the hero %d; aura %s" % [a.commander == p, b.stats.max_hp - b.stats.hp, b.guard_foe == a, far.stats.max_hp - far.stats.hp,
		p.stats.max_hp - p.stats.hp, a.stats.auras().filter(func(x): return x.id == "dark_command")])
	p.set_target(b)
	var kills := p.kills
	b.stats.hp = 1
	for i in 40:
		if b.stats.dead or a.commander == null: break
		await wait.call(0.1)
	await wait.call(0.2)
	print("COMMAND its foe dead %s: the hero's kills +%d; no one left near: over %s" % [b.stats.dead, p.kills - kills, a.commander == null])
	var c: Enemy = foe.call(Vector3(-3, 0, -9))
	p.cooldowns.clear()
	p.set_target(a)
	press.call()
	a.stats.take_damage(200000000, false, p.stats)
	print("COMMAND it dies under it: dead %s, cooldown left %s (without Mass Psychosis: true)" % [a.stats.dead, p.cooldowns.has("dark_command")])
	var a2: Enemy = foe.call(Vector3(0, 0, -9))
	p.passive_loadout[0] = "Mass Psychosis"
	p.cooldowns.clear()
	p.set_target(a2)
	press.call()
	p.mind_pain(a2)
	print("COMMAND with it: commanded %s, on cooldown %s" % [a2.commander != null, p.cooldowns.has("dark_command")])
	a2.stats.take_damage(200000000, false, p.stats)
	await wait.call(0.2)
	print("COMMAND dead under it %s: on cooldown %s, Mind Pain spread to %d" % [a2.stats.dead, p.cooldowns.has("dark_command"),
		World.enemies.filter(func(o): return is_instance_valid(o) and not o.stats.dead and o.stats.dots.has("mind_pain")).size()])
	p.passive_loadout[0] = ""
	p.cooldowns.clear()
	p.set_target(c)
	# One under Mind Control beside another: that one is set on it; the controlled one can't be commanded.
	c.mind_control(p)
	p.controlled.append(c)
	var d: Enemy = foe.call(Vector3(-4, 0, -11))
	p.set_target(d)
	print("COMMAND beside a mind controlled one: '%s', its foe that one %s" % [press.call(), d._foe == c])
	d.rank = "boss"
	p.cooldowns.clear()
	print("COMMAND a boss: '%s'" % p.ability_problem(p.ability_by_id("dark_command")))
	d.rank = ""
	d._end_command()
	# How long it lasts: 4000 rolls of the clock.
	var ends := {}
	var sum := 0.0
	for i in 4000:
		var s := 1
		while s < 20 and randf() >= Enemy.command_break(s):
			s += 1
		ends[s] = int(ends.get(s, 0)) + 1
		sum += s
	var keys := ends.keys()
	keys.sort()
	print("COMMAND lasts %.1f s on average; ended at: %s" % [sum / 4000.0, ", ".join(keys.map(func(k): return "%d s %.1f%%" % [k, ends[k] / 40.0]))])
	for i in 3:
		p.cooldowns.clear()
		d.stats.dead = false
		var t0 := Combatant.now()
		d.dark_command(p, c)
		d._command_from -= 4.0
		d._command_beat = 4
		while d.commander != null:
			await get_tree().process_frame
		print("COMMAND run %d in the game: over after %.1f s" % [i, 4.0 + Combatant.now() - t0])


## Test (--overload-test): see the switch above.
func _overload_test() -> void:
	var p := player
	if _frame == 60:
		for e in World.enemies:
			e.stats.stun_until = Combatant.now() + 600.0
		p.stats.max_hp = 1000000
		p.stats.hp = 1000000
		for i in 5:
			# the target 6 m off, two near it, one 14 m from it, one near it that hasn't noticed him
			var at: Vector3 = p.global_position + [Vector3(0, 0, -6), Vector3(3, 0, -7), Vector3(-3, 0, -7), Vector3(0, 0, 8), Vector3(0, 0, -11)][i]
			at.y = World.height_at(at.x, at.z)
			var e := Enemy.new()
			e.setup("bandit", 16, at)
			e.no_respawn = true
			e.prepare()
			p.get_parent().add_child(e)
			e.global_position = at
			e.stats.max_hp = 100000000
			e.stats.hp = 100000000
			if i < 4:
				e.engage()
			e.stats.stun_until = Combatant.now() + 600.0
			_ct_foes.append(e)
			World.enemies.push_front(e)
		p.set_target(_ct_foes[0])
		return
	var lost := func() -> Array: return _ct_foes.map(func(e): return e.stats.max_hp - e.stats.hp)
	var wait := func(s: float) -> void: await get_tree().create_timer(s, false).timeout
	print("OVERLOAD base crit %.3f, states %s" % [p.stats._crit_vs(_ct_foes[0].stats), _ct_foes.map(func(e): return p._fighting(e))])
	for on in [[], ["Elemental Focus"]]:
		p.passive_loadout.assign((on + ["", "", ""]).slice(0, 3))
		for kind: String in ["shock", "cast", ""]:
			var crits := 0
			var gain := 0.0
			for i in 1000:
				p.stats.mana = 0.0
				var hp0: int = _ct_foes[0].stats.hp
				p._elemental = kind
				p._spell_hit(_ct_foes[0], 25.0, "Air", true, 1.0, false)
				p._elemental = ""
				if p.stats.mana > 0.0:
					crits += 1
					gain = p.stats.mana / p.stats.max_mana
			print("OVERLOAD %s, 1000 hits of kind '%s': %d crits gave mana, %.2f of the max each" % [on, kind, crits, gain])
			await get_tree().process_frame
	p.passive_loadout.assign(["Elemental Overload", "", ""])
	for id: String in ["flame_shock", "stone_shock", "storm_bolt", "chain_lightning", "stormstrike"]:
		p.overloads = 0
		var a: Dictionary = p.ability_by_id(id)
		for i in 200:
			p.set_target(_ct_foes[0])
			p._execute(a)
			if i % 20 == 19:
				await get_tree().process_frame
		await wait.call(1.5)
		print("OVERLOAD 200 x %s: %d extra; hp lost %s" % [id, p.overloads, lost.call()])
	# Kills: the target dead by a shock, a burn, a bolt; by none of them (a bare hit): nothing.
	for how: String in ["shock", "burn", "storm_bolt", "bare"]:
		p.passive_loadout.assign(["Elemental Overload", "", ""])
		var e: Enemy = _ct_foes[0]
		e.stats.dead = false
		e.stats.dots.clear()
		e.stats.hp = 1
		p.overloads = 0
		for o in _ct_foes.slice(1): o.stats.hp = o.stats.max_hp
		p.set_target(e)
		for id: String in Player.SHOCKS:
			p.cooldowns[id] = Combatant.now() + 60.0
		match how:
			"shock": p._elemental_hit(e, 25.0, "Fire", "shock")
			"burn":
				e.stats.hp = 1000000
				p._execute(p.ability_by_id("flame_shock"))
				e.stats.hp = 1
				await wait.call(3.2)
			"storm_bolt": p._elemental_hit(e, 25.0, "Air", "cast")
			"bare": p._spell_hit(e, 25.0, "Air")
		await wait.call(1.2)
		print("OVERLOAD kill by %s: dead %s, %d extra; hp lost by the others %s; shocks on cooldown: %s" % [how, e.stats.dead, p.overloads, lost.call().slice(1),
			Player.SHOCKS.filter(func(id): return float(p.cooldowns.get(id, 0.0)) > Combatant.now())])


func _weapon_saved() -> String:
	Game.write_save(player)
	return String(Game.read_save(player.cls).get("weapon_enchant", "-"))


func _weapon_looks() -> Array:
	return ["weapon", "offhand"].map(func(k):
		var fx = player.model._held[k].get_node_or_null("Enchant") if player.model._held.has(k) else null
		return "%s %s" % [k, fx.kind if fx else "-"])


## Test (--on-road): the middle of the straightest 50 m of road within 450 m, the camera along it.
func _on_road() -> void:
	var z := World.zones.zone_at(player.global_position)
	var best := INF
	var at := Vector3.ZERO
	var way := Vector2.RIGHT
	for i in 6000:
		var q := z.to_local(player.global_position) + Vector3(sin(i * 12.9898), 0, cos(i * 78.233)) * (60.0 + i * 0.065)
		if absf(q.x) > 640.0 or absf(q.z) > 640.0 or z.terrain.road_distance(q.x, q.z) > 0.5:
			continue
		for k in 24:
			var d := Vector2.from_angle(k * PI / 24.0)
			var off := 0.0
			for m: float in [-25.0, -16.0, -8.0, 8.0, 16.0, 25.0]:
				off += z.terrain.road_distance(q.x + d.x * m, q.z + d.y * m) + absf(z.terrain.height_at(q.x + d.x * m, q.z + d.y * m) - z.terrain.height_at(q.x, q.z)) * 0.2
			if off < best:
				best = off
				at = z.to_global(q)
				way = d
	print("ROAD at %s, along %s, off the line %.1f m" % [at.snapped(Vector3.ONE), way, best])
	player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.1, at.z)
	player.cam_follow = false
	player.cam_yaw = atan2(-way.x, -way.y)


## Test (--retri-test --dmg-log): which attacks Retribution Aura adds to, with the Holy Seal up as well.
func _retri_test() -> void:
	var p := player
	if _frame == 60:
		_shield_test()
		_st_foe.stats.max_hp = 1000000
		_st_foe.stats.hp = 1000000
		p.stats.add_buff("holy_seal", 600.0, {})
		p.aura = "retribution_aura"
		p.stats.buffs.erase("devotion")
		return
	_st_foe.stats.stun_until = Combatant.now() + 600.0
	_st_foe.global_position = p.global_position - p.global_transform.basis.z * 1.5
	p.set_target(_st_foe)
	p.stats.mana = p.stats.max_mana
	p.gcd_until = 0.0
	p.cooldowns.clear()
	var id := String({100: "righteous_strike", 130: "exorcism", 280: "judgment_hammer"}.get(_frame, ""))
	print("RETRI f%d %s; buffs %s" % [_frame, id if id != "" else ("white swing" if _frame == 70 else "end"), p.stats.buffs.keys()])
	if _frame == 70:
		p.stats.auto_hit = true
		p._melee_land(_st_foe, 25.0, "attack", 1.0, true, 0.0, "Physical", Callable())
		p.stats.auto_hit = false
	elif id != "":
		p.loadout[0] = id
		p.use_ability(1)


## Test (--tree-look): the nearest beech, linden, birch and oak, seen from the sunny side.
var _tree_at := {}
var _tree_cam: Camera3D

func _tree_look(v: int) -> void:
	if _tree_cam == null:
		_tree_cam = Camera3D.new()
		_tree_cam.far = 1400.0
		add_child(_tree_cam)
		for n in get_tree().root.find_children("*", "MultiMeshInstance3D", true, false):
			var mmi := n as MultiMeshInstance3D
			var m := mmi.multimesh.mesh.surface_get_material(0) as ShaderMaterial if mmi.multimesh and mmi.multimesh.mesh else null
			var tex := m.get_shader_parameter("albedo_tex") as Texture2D if m else null
			for kind: String in ["beech", "linden", "birch", "oak"]:
				if tex and tex.resource_path.get_file().begins_with(kind + "_"):
					for i in mmi.multimesh.instance_count:
						var x := mmi.global_transform * mmi.multimesh.get_instance_transform(i)
						var h := mmi.multimesh.mesh.get_aabb().size.y * x.basis.get_scale().y
						if not _tree_at.has(kind) or x.origin.distance_to(player.global_position) < _tree_at[kind][0].distance_to(player.global_position):
							_tree_at[kind] = [x.origin, h]
		print("TREES ", _tree_at)
	_tree_cam.current = true
	var t: Array = _tree_at.get(["beech", "linden", "birch", "oak"][v % 4], [player.global_position, 12.0])
	var sun: Node3D = get_tree().root.find_children("*", "DirectionalLight3D", true, false)[0]
	var side := Vector3(sun.global_basis.z.x, 0, sun.global_basis.z.z).normalized().rotated(Vector3.UP, 0.5)
	var from: Vector3 = t[0] + side * (float(t[1]) * 1.05 if v < 4 else 4.6)
	from.y = World.height_at(from.x, from.z) + 1.9
	_tree_cam.look_at_from_position(from, t[0] + Vector3(0, float(t[1]) * 0.5 if v < 4 else 2.4, 0))


## Test (--slope-look): what lies on the ground, on a hillside of about 25 to 30 degrees within 250 m.
func _slope_look() -> void:
	var best := player.global_position
	var steep := 0.0
	for i in 4000:
		var q := player.global_position + Vector3(sin(i * 1.7), 0, cos(i * 2.3)) * (20.0 + i * 0.055)
		var g := World.ground_normal(q.x, q.z, 4.0).angle_to(Vector3.UP)
		if g > steep and g < 0.52 and World.ground_normal(q.x, q.z, 1.5).angle_to(Vector3.UP) < 0.6 and World.height_at(q.x, q.z) > 3.0:
			steep = g
			best = q
	var n := World.ground_normal(best.x, best.z, 4.0)
	var down := Vector3(n.x, 0, n.z).normalized()
	var side := down.cross(Vector3.UP)
	var zone := World.zones.zone_at(best)
	var at := func(s: float, d: float) -> Vector3:
		var q := best + side * s + down * d
		return Vector3(q.x, World.height_at(q.x, q.z), q.z)
	print("SLOPE %.0f degrees at %s" % [rad_to_deg(steep), best.snapped(Vector3.ONE)])
	player.global_position = at.call(3.0, -6.0)
	player.stats.max_hp = 1000000
	player.stats.hp = 1000000
	_slope_cam = Camera3D.new()
	add_child(_slope_cam)
	_slope_cam.make_current()
	_slope_side = side
	_slope_at = [at.call(0.6, 2.2), at.call(-1.5, -0.6), at.call(-1.0, 4.4), at.call(-4.5, 2.0)]
	var rng := RandomNumberGenerator.new()
	var so := SideQuests.Soldier.new()
	so.setup(zone, rng)
	add_child(so)
	so.global_position = at.call(0.6, 2.2)
	so.global_rotation.y = atan2(side.x, side.z)
	var ch := Chest.new()
	ch.setup("test:slope", 1, zone.terrain)
	add_child(ch)
	ch.global_position = at.call(-1.5, -0.6)
	ch.global_rotation.y = atan2(side.x, side.z)
	var cr: Node3D = load("res://assets/props/crate.glb").instantiate()
	zone.add_child(cr)
	Placement.lay_on_ground(cr, zone.terrain, zone.to_local(at.call(-1.0, 4.4)), 0.8, 0.6)
	var e := SideQuests.spawn(zone, "bandit", 1, at.call(-4.5, 2.0), "test")
	e.stats.stun_until = Combatant.now() + 600.0
	player.set_target(e)
	_slope_things = [so, ch, cr]


var _slope_cam: Camera3D
var _slope_side := Vector3.RIGHT
var _slope_at: Array = []
var _slope_things: Array = []


## Where the soldier's body lies in his own frame, and how high the ground under each thing really is
## (a ray) next to World.height_at.
func _slope_report() -> void:
	var so: SideQuests.Soldier = _slope_things[0]
	for b in ["Hips", "Head", "LeftFoot", "RightFoot"]:
		print("SLOPE soldier's %s at %s, %.2f m over the ground" % [b, so._lie.to_local(so._model.bone_global(b)), so._model.bone_global(b).y - World.height_at(so._model.bone_global(b).x, so._model.bone_global(b).z)])
	for n: Node3D in _slope_things:
		var p := n.global_position
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3, 0), p - Vector3(0, 5, 0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		print("SLOPE %s at %.2f, height_at %.2f, ray %s; tilted %.0f degrees" % [n.name, p.y, World.height_at(p.x, p.z), hit.get("position", Vector3.ZERO).y, rad_to_deg((n.get("_lie") if n.get("_lie") else n).global_basis.y.angle_to(Vector3.UP))])
	print("SLOPE target at %s, hero at %s, ring shown %s at %s, size %s" % [player.target.global_position if player.target else Vector3.ZERO, player.global_position, player._ring.visible, player._ring.global_position, player._ring.size])


## Test (--text-test): a paladin's blows landing together, twice a second, on three spots; counts the
## pairs of texts lying on each other (their letters' boxes, both still well visible).
var _tt_spots: Array[Node3D] = []
var _tt_next := 0.0
var _tt_queue: Array = []
var _tt_sum := Vector3.ZERO          ## frames, pairs overlapping, texts


func _text_test() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _tt_spots.is_empty():
		for x: float in [0.0, 1.6, -4.0]:
			var n := Node3D.new()
			add_child(n)
			n.global_position = player.global_position + player.global_transform.basis * Vector3(x, 0, -4.0 - absf(x) * 0.5)
			_tt_spots.append(n)
	if now >= _tt_next:
		_tt_next = now + 0.5
		var hits := [[0, "212", 48, false], [0, "38", 48, false], [0, "64", 48, false], [0, "431", 70, true], [0, "150", 48, false],
			[1, "64", 48, false], [1, "150", 48, false], [2, "88", 48, false], [3, "+12 mana", 32, false], [3, "+80", 40, false], [0, "Dodge", 36, false]]
		for i in hits.size():
			_tt_queue.append([now + (i % 5) * 0.03] + hits[i])
	for q: Array in _tt_queue.filter(func(x): return x[0] <= now):
		_tt_queue.erase(q)
		var n: Node3D = player if q[1] == 3 else _tt_spots[q[1]]
		World.float_text(World.text_point(n), q[2], Color(0.45, 0.7, 1.0) if q[1] == 3 else Color(1, 0.86, 0.15), q[3], n, q[4])
	var cam := get_viewport().get_camera_3d()
	var k := 0.0012 * get_viewport().get_visible_rect().size.y / (2.0 * tan(deg_to_rad(cam.fov) * 0.5))
	var boxes: Array[Rect2] = []
	for l: Variant in World._live:
		if is_instance_valid(l) and l.modulate.a > 0.3 and not cam.is_position_behind(l.global_position):
			var h := Vector2(l.text.length() * l.font_size * 0.28, l.font_size * 0.36) * k
			boxes.append(Rect2(cam.unproject_position(l.global_position) + Vector2(l.offset.x, -l.offset.y) * k - h, h * 2.0))
	_tt_sum += Vector3(1, 0, boxes.size())
	for i in boxes.size():
		for j in i:
			if boxes[i].intersects(boxes[j]):
				_tt_sum.y += 1
	if _frame % 60 == 0 and _tt_sum.x > 1:
		print("TEXT f%d: %.1f texts, %.2f pairs overlapping a frame, %.0f fps" % [_frame, _tt_sum.z / _tt_sum.x, _tt_sum.y / _tt_sum.x, Engine.get_frames_per_second()])
		_tt_sum = Vector3.ZERO


## Test (--presence-test, a paladin): Commanding Presence: Righteous Strikes at the first of three
## monsters set round him, the last ones with it (330) and the next (370) at one health.
func _presence_test() -> void:
	var p := player
	if _frame == 60:
		_shield_test()
		p.passive_loadout.assign(["Commanding Presence", "Judgment of Justice", "Righteous Crusade"])
		p.stats.hp = 50000
		p._raise_seal("holy_seal")
		_pt_foes = [_st_foe]
		for e in World.enemies:
			if _pt_foes.size() < 3 and e != _st_foe and not e.stats.dead and not e.data.has("ranged") and not e.is_flying():
				_pt_foes.append(e)
	var place := 0                               # (the first one alive before him, the others beside)
	for i in 3:
		var e := _pt_foes[i]
		if not is_instance_valid(e) or e.stats.dead:
			continue
		e.stats.max_hp = 100000
		e.stats.hp = 1 if (_frame == 330 and i == 0) or _frame == 370 else 100000
		e.stats.stun_until = Combatant.now() + 600.0
		e.global_position = p.global_position + Vector3(0, 0.1, -1.8).rotated(Vector3.UP, p.rotation.y + [0.0, 1.2, -1.2][place])
		place += 1
		e.home = e.global_position            # (else it walks off, too far from home)
		e.engage()
	p.gcd_until = 0.0
	p.stats.mana = p.stats.max_mana
	p.target = null
	for e in _pt_foes:
		if is_instance_valid(e) and not e.stats.dead:
			p.set_target(e)
			break
	if args.has("wrath") and _frame == 90:
		var dmg := p.stats.buff_mult("damage")
		p.loadout[1] = "holy_wrath"
		var cant := p.ability_problem(p.ability_by_id("holy_wrath"), true)
		p.use_ability(2)
		p.gcd_until = 0.0
		print("WRATH cast ('%s'): damage x%.2f -> x%.2f, %.1f s" % [cant, dmg, p.stats.buff_mult("damage"), float(p.stats.buffs.get("holy_wrath", {}).get("until", 0.0)) - Combatant.now()])
	if args.has("wrath") and p.cooldowns.has("holy_wrath"):
		print("WRATH f%d cooldown %.1f s, %.1f s left, kills %d" % [_frame, float(p.cooldowns.holy_wrath) - Combatant.now(), float(p.stats.buffs.get("holy_wrath", {}).get("until", 0.0)) - Combatant.now(), p.kills])
	p.loadout[0] = "righteous_strike"
	var why := p.ability_problem(p.ability_by_id("righteous_strike"), true)
	p.use_ability(1)
	if _frame == 90:
		var ready := 0
		for k in 300:                          # auto-attacks landing, the hammer on its cooldown each time
			p.cooldowns["judgment_hammer"] = Combatant.now() + 25.0
			p.stats.auto_hit = true
			p._melee_land(p.target, 5.0, "attack1", 1.0, true, 0.0, "Physical", Callable())
			ready += 0 if p.cooldowns.has("judgment_hammer") else 1
		p.stats.auto_hit = false
		print("PRESENCE 300 swings: the hammer ready again %d times" % ready)
	if _frame == 290:
		p.cooldowns["judgment_hammer"] = Combatant.now() + 25.0
	print("PRESENCE attack speeds: %s" % [_pt_foes.map(func(e): return snappedf(e.stats.buff_mult("attack_speed"), 0.01) if is_instance_valid(e) else 0.0)])
	print("PRESENCE hammer on cooldown: %s" % (float(p.cooldowns.get("judgment_hammer", 0.0)) > Combatant.now()))
	print("PRESENCE frame %d: kills %d, mana %.0f, target %d, problem '%s', fighting %s" % [_frame, p.kills, p.stats.mana, World.enemies.find(p.target), why,
		_pt_foes.map(func(e): return p._fighting(e))])


var _pt_foes: Array[Enemy] = []


## Test (--consecration-test [slope], a paladin): Consecration cast at frame 80 with three stunned monsters on it and
## one 13 m off; "slope": on the steepest walkable hillside near. "CONSECRATION" every tick (--dmg-log), at 460 the sums.
var _con_foes: Array = []
var _con_ms := [[], [], []]


func _consecration_test() -> void:
	var p := player
	if _frame == 55 and str(args["consecration-test"]) == "slope":
		var best := Vector3.ZERO
		var steep := 0.0
		for i in 1500:
			var q := p.global_position + Vector3(randf_range(-250, 250), 0, randf_range(-250, 250))
			var hs := [World.height_at(q.x - 8, q.z), World.height_at(q.x + 8, q.z), World.height_at(q.x, q.z - 8), World.height_at(q.x, q.z + 8)]
			var g := Vector2(hs[1] - hs[0], hs[3] - hs[2]).length() / 16.0
			# (An even hillside, no crag: the ground all over it near the slope's plane.)
			var mid := World.height_at(q.x, q.z)
			for k in 24:
				var o := Vector2.from_angle(k * TAU / 8.0) * (4.0 + 3.0 * (k / 8))
				if absf(World.height_at(q.x + o.x, q.z + o.y) - mid - (o.x * (hs[1] - hs[0]) + o.y * (hs[3] - hs[2])) / 16.0) > 1.2:
					g = 0.0
			if g > steep and g < 0.45:
				steep = g
				best = Vector3(q.x, World.height_at(q.x, q.z) + 0.1, q.z)
		p.global_position = best
		print("CONSECRATION slope %.2f at %s" % [steep, best])
	elif _frame == 60:
		p.stats.max_hp = 100000
		p.stats.hp = 50000
		p.stats.mana = p.stats.max_mana
		_con_foes = World.enemies.filter(func(e): return not e.stats.dead and e.rank == "" and not e.is_flying() and e.data.behavior != "defensive")
		_con_foes.sort_custom(func(a, b): return a.global_position.distance_to(p.global_position) < b.global_position.distance_to(p.global_position))
		_con_foes = _con_foes.slice(0, 4)
	elif _frame == 75:
		for i in _con_foes.size():
			var e: Enemy = _con_foes[i]
			var at := p.global_position + Vector3([4.0, -5.0, 1.0, 13.0][i], 0, [-3.0, -4.0, 7.0, 0.0][i])
			e.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.05, at.z)
			e.home = e.global_position
			e.stats.max_hp = 100000
			e.stats.hp = 100000
			e.stats.stun_until = Combatant.now() + 600.0
	elif _frame == 80:
		p.loadout[0] = "consecration"
		p.gcd_until = 0.0
		p.use_ability(1)
		print("CONSECRATION cast, mana %d of %d, on it %s" % [p.stats.mana, p.stats.max_mana, World.root.find_children("*", "Consecration", false, false).size()])
	else:
		print("CONSECRATION damage taken %s, his health +%d, still there %d" % [_con_foes.map(func(e): return 100000 - e.stats.hp), p.stats.hp - 50000,
			World.root.get_children().filter(func(c): return c is Consecration).size()])


## Test (--exorcism-test, a paladin): Exorcism cast at frame 80 at a stunned monster 9 m before him; "EXORCISM"
## the mana, the damage and when it came, his health (Righteous Crusade).
var _exo_hp := 0
var _exo_t := 0.0


var _exo_casts := 0


func _exorcism_test() -> void:
	var p := player
	if _frame == 60:
		_shield_test()
		_st_foe.modifier = ""
		_st_foe.stats.stun_until = Combatant.now() + 600.0
		p.stats.mana = p.stats.max_mana
		if args.has("envoy"):
			p.passive_loadout.assign(["Envoy of Light", "", ""])
		return
	if _frame == 80:
		_st_foe.global_position = p.global_position - p.global_transform.basis.z * float(args.get("foe-at", 9.0))
		if args.has("dodger"):
			_st_foe.stats.dodge_chance = 1.0
		_st_foe.global_position.y = World.height_at(_st_foe.global_position.x, _st_foe.global_position.z)
		p.set_target(_st_foe)
		p.gcd_until = 0.0
		p.stats.hp = 50000
		var id := String(args["exorcism-test"]) if String(args["exorcism-test"]) in ["absolution", "judgment_hammer", "divine_shield"] else "exorcism"
		p.loadout[0] = id
		if id == "absolution":
			print("EXORCISM at full health: '%s'" % p.ability_problem(p.ability_by_id(id)))
			_st_foe.stats.hp = 19000 if not args.has("kill") else 30
		if _st_foe._visual is BatSwarm:
			# Test: aimed at with 0..5 of its bats fallen (measured anew each time): m over the ground.
			for n in [6, 5, 3, 1]:
				(_st_foe._visual as BatSwarm).set_alive(n)
				_st_foe._aim_h = -1.0
				print("EXORCISM %d bats flying: aimed at %.2f m over the ground, which is at %.1f m" % [n, _st_foe.aim_point().y - _st_foe.global_position.y, _st_foe.global_position.y])
		_exo_hp = _st_foe.stats.hp
		_exo_t = Combatant.now()
		print("EXORCISM problem '%s', mana %d, slot %d" % [p.ability_problem(p.ability_by_id(id)), p.stats.mana, p.loadout.rfind(id)])
		_exo_hp = _st_foe.stats.hp
		_st_foe.stats.stun_until = Combatant.now() + (0.0 if id == "judgment_hammer" else 600.0)
		if args.has("self-stun"):
			# Test: held and weakened in every way as he casts it, his own aura on.
			p.stats.stun(4.0, "Terrified")
			p.stats.root(6.0, "Webbed")
			p.stats.slow(6.0, 0.5, "Chilled")
			SpellFx.bind_feet(p, 6.0, "web")
			p.stats.add_buff("chill", 20.0, {"speed": 0.5})
			p.stats.add_dot("disease", 15.0, 0.02, _st_foe.stats)
			p.stats.add_buff("devotion_aura", 600.0, {"dmg_taken": 0.9})
			print("EXORCISM before: %s, pace %.2f" % [p.stats.auras().map(func(x): return x.id), p.stats.move_factor()])
		p.use_ability(1)
		print("EXORCISM after: %s, pace %.2f, dots %s" % [p.stats.auras().map(func(x): return x.id), p.stats.move_factor(), p.stats.dots.keys()])
		print("EXORCISM stunned %s, immune for %.1f s" % [p.stats.stunned(), p.stats.immune_until - Combatant.now()])
	elif String(args["exorcism-test"]) == "divine_shield":
		if _frame in [130, 150, 270, 340]:
			var was := p.stats.hp
			p.stats.take_damage(1000, false, _st_foe.stats)
			print("EXORCISM a blow %.1f s into Divine Shield took %d; bubble %s" % [Combatant.now() - _exo_t, was - p.stats.hp, p.has_node("DivineShieldFx")])
			if args.has("self-stun"):
				# Test: everything harmful tried on him; a helpful buff and a heal over time must take.
				p.stats.stun(0.5, "Terrified")
				p.stats.root(0.5, "Webbed")
				p.stats.slow(0.5, 0.5, "Chilled")
				p.stats.add_buff("chill", 0.5, {"speed": 0.5})
				p.stats.add_dot("disease", 3.0, 0.02, _st_foe.stats)
				p.stats.add_dot_amount("poison", 1, 5, _st_foe.stats)
				p.stats.add_stack_dot("venom", 3.0, 5, _st_foe.stats, 5)
				p.stats.add_wound(500, _st_foe.stats)
				p.stats.add_buff("good", 0.5, {"attack": 1.1})
				p.stats.add_dot("renew", 3.0, 0.02, p.stats, true)
				SpellFx.bind_feet(p, 0.5, "web")
				p.knockback(Vector3(6, 0, 0))
				print("EXORCISM tried all: %s, stunned %s, pace %.2f, pushed %s, feet bound %s" % [p.stats.auras().map(func(x): return x.id), p.stats.stunned(),
					p.stats.move_factor(), p._knock != Vector3.ZERO, p.get_children().any(func(c): return c.is_in_group("bound_feet") and not c.is_queued_for_deletion())])
	elif args.has("procs"):
		if args.has("sealed"):
			_seal_procs()
			return
		if _frame < 90 or _exo_casts >= 60:
			return
		if not p.casting.is_empty():
			p.casting.end = 0.0                 # (its cast time skipped)
			return
		if _frame % 4 == 0:
			p.equipped.main["enchant"] = "storm"
			_st_foe.stats.hp = 19000
			p.cooldowns.clear()
			p.gcd_until = 0.0
			p.stats.mana = p.stats.max_mana
			p.use_ability(1)
			_exo_casts += 1
			if _exo_casts == 60:
				print("EXORCISM cast 60 times")
	elif _st_foe.stats.hp < _exo_hp:
		print("EXORCISM stunned %s, dead %s" % [_st_foe.stats.stunned(), _st_foe.stats.dead])
		print("EXORCISM hit for %d after %.2f s, mana %d, health %d, cooldowns %s" % [_exo_hp - _st_foe.stats.hp, Combatant.now() - _exo_t, p.stats.mana, p.stats.hp, p.cooldowns])
		_exo_hp = 0
		print("EXORCISM global cooldown %.2f s, casting %s" % [p.gcd_until - Combatant.now(), not p.casting.is_empty()])
		p._raise_seal("seal_of_wisdom")
		p.stats.mana = 0.0
		_st_foe.global_position = p.global_position - p.global_transform.basis.z * 1.7
		p._melee_land(_st_foe, 25.0, "attack1", 1.0, true, 0.0, "Physical", Callable())
		print("EXORCISM a blow with Seal of Wisdom: %.1f%% of the mana" % (100.0 * p.stats.mana / p.stats.max_mana))
		var st := _st_foe.stats
		var left := float(st.buffs.get("absolution", {"until": Combatant.now()}).until) - Combatant.now()
		var h := st.hp
		st.take_damage(1000, false, null)
		print("EXORCISM mark: %.1f s, damage x%.2f, attack speed x%.2f; a hit of 1000 took %d; shown %s" % [left, st.buff_mult("damage"), st.buff_mult("attack_speed"), h - st.hp, st.auras().map(func(a): return [a.id, a.debuff])])


## Test (--sealed): 600 blows each with Holy Seal, Seal of Wisdom and no seal, 10 a frame, the
## weapon under a Storm Orb's enchantment.
func _seal_procs() -> void:
	if _frame < 90 or _frame > 270:
		return
	var p := player
	var on: String = ["holy_seal", "seal_of_wisdom", ""][mini((_frame - 90) / 60, 2)]
	if (_frame - 90) % 60 == 0:
		print("EXORCISM 600 blows with '%s'" % on if _frame < 270 else "EXORCISM blows done")
	if _frame == 270:
		return
	p.equipped.main["enchant"] = "storm"
	p.stats.buffs.erase("holy_seal")
	p.stats.buffs.erase("seal_of_wisdom")
	if on != "":
		p._raise_seal(on)
	_st_foe.global_position = p.global_position - p.global_transform.basis.z * 1.7
	for i in 10:
		_st_foe.stats.hp = 19000
		p._melee_land(_st_foe, 25.0, "attack1", 1.0, true, 0.0, "Physical", Callable())


## Test (--seal-look, a paladin): the seals as they look: at frame 80 Holy Seal is cast, at 130 Seal
## of Wisdom, at 180 a blow with Holy Seal on lands on the monster set before him,
## (--seal-alone: the monster out of the picture for the casts) at 200 Holy Shield, at 235 a blow taken with it, at 245 one without a shield.
func _seal_look() -> void:
	var p := player
	p.gcd_until = 0.0
	if _frame == 60:
		_shield_test()
		_st_foe.modifier = ""
		_st_foe.stats.stun_until = Combatant.now() + 600.0
	elif _frame == 180:
		p._raise_seal("holy_seal")
		p.model.anim.play_shot("attack1")
		p._melee_land(_st_foe, 25.0, "attack", 1.0, true, 0.0, "Physical", Callable())
	elif _frame == 200:
		p.loadout[0] = "holy_shield"
		p.use_ability(1)
	elif _frame >= 235:
		if _frame == 245:
			p.equipped.erase("off")              # (no shield: nothing blocked, not to be cast)
		var had := p.stats.hp
		_st_foe._hit_player(40.0, "")
		print("SEAL shield worn %s: a blow cost %d; castable: '%s'" % [p.holds_shield(), had - p.stats.hp, p.ability_problem(p.ability_by_id("holy_shield"), true)])
	else:
		p.loadout[0] = "holy_seal" if _frame == 80 else "seal_of_wisdom"
		p.stats.mana = p.stats.max_mana
		p.use_ability(1)
		_st_foe.global_position = p.global_position - p.global_transform.basis.z * (1.7 if not args.has("seal-alone") else -14.0)
	print("SEAL look %d: %s; the foe %s at %.1f m" % [_frame, p.stats.buffs.keys(), _st_foe.kind, _st_foe.global_position.distance_to(p.global_position)])


## Test (--seal-test, a paladin): the Holy Seal, then the Seal of Wisdom over it, its mana with no
## blow struck and with blows; the Holy Seal over that; the auras; a Flash of Light cast at half health.
func _seal_test() -> void:
	var p := player
	var press := func(id: String) -> void:
		p.gcd_until = 0.0
		p.loadout[0] = id
		p.use_ability(1)
	if _frame == 60:
		_shield_test()
		_st_foe.stats.stun_until = Combatant.now() + 60.0
		press.call("holy_seal")
	elif _frame == 90:
		print("SEAL first: %s" % [p.stats.buffs.keys()])
		p.stats.mana = 0.0
		press.call("seal_of_wisdom")
		print("SEAL second: %s, mana %.1f of %.0f" % [p.stats.buffs.keys(), p.stats.mana, p.stats.max_mana])
	elif _frame == 330:
		_st_foe.global_position = p.global_position - p.global_transform.basis.z * 1.5
		for i in 3:
			p._melee_land(_st_foe, 25.0, "attack", 1.0, true, 0.0, "Physical", Callable())
	elif _frame == 345:
		press.call("holy_seal")
		print("SEAL third: %s" % [p.stats.buffs.keys()])
		press.call("seal_of_wisdom")
		print("SEAL back at once: %s" % [p.stats.buffs.keys()])
		press.call("holy_seal")
		print("SEAL and again: %s; cooldowns %s" % [p.stats.buffs.keys(), p.cooldowns])
		p.stats.hp = p.stats.max_hp / 2
		p.stats.mana = p.stats.max_mana
		p.stats.last_combat = -100.0
		p.stats.auto_hit = true                    # (as an auto-attack does)
		p._melee_land(_st_foe, 25.0, "attack", 1.0, true, 0.0, "Physical", Callable())
		p.stats.auto_hit = false
		p.stats.last_combat = -100.0
		var blow := func(what: String) -> void:
			var h := p.stats.hp
			p.stats.immune_until = 0.0
			p.stats.take_damage(1000, false, _st_foe.stats)
			print("AURA %s: a blow of 1000 costs %d; buffs %s" % [what, h - p.stats.hp, p.stats.buffs.keys()])
		blow.call("none")
		press.call("devotion")
		blow.call("devotion")
		press.call("retribution_aura")
		blow.call("retribution")
		press.call("devotion")
		print("AURA back at once: %s" % [p.stats.buffs.keys()])
		press.call("retribution_aura")
		p._melee_land(_st_foe, 25.0, "attack", 1.0, true, 0.0, "Physical", Callable())
		Game.write_save(p)
		print("AURA saved as '%s'; attack %.1f magic %.1f (%.1f without Holy Strength)" % [Game.read_save(p.cls).get("aura"),
			p.stats.attack, p.stats.magic, p.stats.magic - p.stats.attack * p.stats.attack_to_magic])
		p.stats.revive()
		p._combat_process(0.0)
		print("AURA after death: %s" % [p.stats.buffs.keys()])
		p.stats.hp = p.stats.max_hp / 2
		p.stats.last_combat = -100.0
	elif _frame == 350:
		press.call("flash_of_light")
		_st_at = Combatant.now()
		print("SEAL light cast: %s, hp %d of %d" % [p.casting.get("a", {}).get("name", "nothing"), p.stats.hp, p.stats.max_hp])
		p.stats.healed.connect(func(n: int) -> void: print("SEAL light healed %d after %.1f s, mana %.0f of %.0f" % [n, Combatant.now() - _st_at, p.stats.mana, p.stats.max_mana]))


var _st_foe: Enemy
var _st_at := 0.0


## Test (--log-test): fills the message log, scrolls it back with the wheel over it, adds more.
func _log_test() -> void:
	var ml := hud.message_log
	var bar := ml._text.get_v_scroll_bar()
	if _frame == 100:
		for i in 30:
			hud.show_message("Test message %d, long enough to go over more than one line of the log" % i)
		for i in 3:
			hud.show_message("Not enough mana")
		hud.show_loot("Wolf Pelt", Color(0.3, 0.9, 0.3), 0)
		hud.show_loot("", Color.WHITE, 123)
		player.npc_say("nobody here", "Good day to you.")
		player.say("Here it is!")
		# Keys that can't do anything: told on the screen, nothing new in the log.
		var lines := ml._text.get_parsed_text()
		player.stats.mana = 0.0
		for i in 15:
			player.gcd_until = 0.0
			player.use_ability(i + 1)
			print("LOG key %d: on the screen \"%s\"" % [i + 1, hud._msg.text])
		player.bag.clear()
		player.use_potion()
		print("LOG potion key: on the screen \"%s\"; new in the log: \"%s\"" % [hud._msg.text, ml._text.get_parsed_text().trim_prefix(lines)])
	else:
		print("LOG f%d rect %s camp %s frame %s scroll %.0f of %.0f end %s newer %s zoom %.2f" % [_frame, ml.get_global_rect(), hud._camp.get_global_rect(),
			(hud._hero.root as Control).get_global_rect(), bar.value, bar.max_value - bar.page, ml.at_end(), ml._newer.visible, player.zoom])
	if _frame in [130, 160] and not (_frame == 160 and args.has("log-back")):
		for i in 4 if _frame == 130 else 40:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_WHEEL_UP if _frame == 130 else MOUSE_BUTTON_WHEEL_DOWN
			ev.pressed = true
			ev.position = ml.get_global_rect().get_center()
			ev.global_position = ev.position
			get_viewport().push_input(ev)
	if _frame == 131:
		hud.show_message("Something new below")


## Test (--at-farm --pig-slope [--pig-dead]): the farm's pigs on the steepest ground near it,
## each facing another way; "PIGSLOPE" how far their lowest points are off the ground.
func _pig_slope() -> void:
	var pigs: Array = World.enemies.filter(func(e): return e.kind == "pig" and e.global_position.distance_to(player.global_position) < 120.0)
	if pigs.is_empty():
		return
	if _frame == 100:
		var best := player.global_position
		var steep := 0.0
		for i in 1500:
			var p := player.global_position + Vector3(randf_range(-70, 70), 0, randf_range(-70, 70))
			var a := World.ground_normal(p.x, p.z, 2.0).angle_to(Vector3.UP)
			if a > steep and a < 0.45:
				steep = a
				best = p
		var n := World.ground_normal(best.x, best.z, 2.0)
		var across := Vector3(-n.z, 0, n.x).normalized()
		print("PIGSLOPE %d pigs at %s, %.0f degrees" % [pigs.size(), best.snapped(Vector3.ONE), rad_to_deg(steep)])
		for i in pigs.size():
			var e: Enemy = pigs[i]
			var p := best + across * (i - 1) * 1.7
			e.home = Vector3(p.x, World.height_at(p.x, p.z), p.z)
			e.global_position = e.home + Vector3(0, 0.1, 0)
			e.rotation.y = atan2(-across.x, -across.z) + i * PI / 4.0
			e._wander_at = INF
		var h := best + Vector3(n.x, 0, n.z).normalized() * 2.6
		player.global_position = Vector3(h.x, World.height_at(h.x, h.z) + 0.2, h.z)
		player.rotation.y = atan2(n.x, n.z)
	if _frame == 160 and args.has("pig-dead"):
		for e: Enemy in pigs:
			e.stats.take_damage(99999, false, player.stats)
	if _frame == 150:
		for e: Enemy in pigs:
			var bb := e._visual_bounds()
			var off := []
			for c in [Vector2(-0.6, -0.7), Vector2(0.6, -0.7), Vector2(-0.6, 0.7), Vector2(0.6, 0.7)]:
				var l := bb.get_center() + Vector3(bb.size.x * 0.5 * c.x, 0, bb.size.z * 0.5 * c.y)
				l.y = bb.position.y
				var w: Vector3 = e._model.global_transform * l
				off.append("%.2f" % (w.y - World.height_at(w.x, w.z)))
			print("PIGSLOPE %s feet off the ground %s m; lean %.2f roll %.2f; body %.2f %.2f" % [e.pet_name, off, e._model.rotation.x, e._model.rotation.z, e.rotation.x, e.rotation.z])


func _setup_quality() -> void:
	GameMenu.quality = String(args.get("quality", GameMenu.load_quality()))
	var vp := get_viewport()
	var scale := float(args.get("scale", GameMenu.QUALITY[String(args.get("quality", GameMenu.load_quality()))].scale))
	vp.scaling_3d_scale = scale
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.anisotropic_filtering_level = int(GameMenu.QUALITY[String(args.get("quality", GameMenu.load_quality()))].get("aniso", 2)) as Viewport.AnisotropicFiltering
	vp.msaa_3d = GameMenu.EDGES[GameMenu.load_edges(GameMenu.quality)]
	if args.has("bench") or args.has("shot"):
		# Hidden test windows get no frame callbacks; without vsync they run at full speed.
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if args.has("bench"):
		args["autowalk"] = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("menu"):
		if player.eye:
			player.end_eye()             # Esc: the Eye of Kilrog gone, the view back on the warlock
		elif player.stop_dance():
			pass                         # Esc: the Rain Dance ended
		elif player.target:
			player.set_target(null)
		elif args.has("shot") or args.has("bench"):
			get_tree().quit()
		elif not _menu.visible:
			_menu.open()


## Test (--class shaman --level 6 --fight KIND --totem-log): the totem slots, one a
## school, a second weapon put on, Mental Strength, then the fight: what the totems give (frame
## 70 on, every 60), the damage with and without them (500 rolls), one destroyed (frame 190: back 5 s later).
func _totem_test() -> void:
	var st := player.stats
	if _frame == 62:
		print("TOTEMTEST slots at first %s, passives %s" % [player.totem_loadout, player.passive_loadout])
		player.load_totems(["Grace of Air Totem", "Healing Stream Totem", "Strength of Earth Totem"])
		print("TOTEMTEST a save from before the totem slots: %s" % [player.totem_loadout])
		player.load_totems(["", "Wrath of Air Totem", "", ""], player.totems().map(func(tt): return tt[1]))
		print("TOTEMTEST a save with three slots emptied: %s" % [player.totem_loadout])
		for n: String in String(args.get("totems", "Grace of Air Totem,Strength of Earth Totem,Flame Totem,Mana Spring Totem")).split(","):
			player.set_totem(n)
		player.equipped.erase("off")
		for k: Array in [["main", "mace"], ["off", "offaxe"], ["main", "axe"], ["main", "mace"]]:      # (the last two only change the main hand)
			player.bag.append(Items.make(k[0], st.level, "common", "shaman", RandomNumberGenerator.new(), false, k[1]))
			player.equip(player.bag.size() - 1)
		print("TOTEMTEST main %s, off %s, dual wield %s, bags %s" % [player.equipped.main.name, player.equipped.get("off", {}).get("name", "-"), player._dual_wield(), player.bag.map(func(i): return i.name)])
		print("TOTEMTEST attack %.1f magic %.1f (%.1f without Mental Strength)" % [st.attack, st.magic, st.magic - st.attack * st.attack_to_magic])
	if args.has("melee") and _frame > 64 and player.target:
		player.auto_attacking = true                  # test: only the weapons
	if _frame < 70 or _frame % 60 != 10:
		return
	var up := player._totems.filter(func(n): return is_instance_valid(n))
	print("TOTEMTEST f%d t=%.1f combat %s totems %s buffs %s hp %d/%d mana %d swing %.2f (weapon %.2f)" % [_frame, Combatant.now(), st.in_combat(), up.map(func(n): return "%s %d" % [n.kind, n.stats.hp]), st.buffs.keys(), st.hp, st.max_hp, int(st.mana), player._swing(), st.swing_time])
	var e := player.target
	if e:
		print("TOTEMTEST   target %s hp %d/%d move x%.2f attack speed x%.2f on %s" % [e.kind, e.stats.hp, e.stats.max_hp, e.stats.move_factor(), e.stats.buff_mult("attack_speed"), e.guard_foe])
		if st.has_buff("wrath_of_air_totem"):
			var keep: Dictionary = st.buffs.duplicate()
			var sum := [0, 0]
			for k in 2:
				for i in 500:
					sum[k] += int(st.roll_spell(e.stats, 45.0, "Air").amount)
				st.buffs.erase("wrath_of_air_totem")
			st.buffs = keep
			print("TOTEMTEST   spell damage with the totem x%.2f" % [float(sum[0]) / sum[1]])
	if _frame == 190 and not up.is_empty():
		up[0].stats.take_damage(100000, false, e.stats if e else null)
		print("TOTEMTEST destroyed %s: buffs %s" % [up[0].kind, st.buffs.keys()])


## Test (--spellbook --book-clicks, shaman level 6): clicks on the abilities menu's rows, sent
## through the rows' own input handler; the bars after each.
func _book_clicks(book: SpellBook) -> void:
	var find := func(side: int, i: int) -> Control:
		var rows: Array = []
		for r: Node in (book._left if side == 0 else book._right).find_children("*", "HBoxContainer", true, false):
			if not r.is_queued_for_deletion() and not r.get_parent().is_queued_for_deletion() and not r.get_parent().get_parent().is_queued_for_deletion() \
					and (r as Control).gui_input.get_connections().size() > 0:
				rows.append(r)
		return rows[i]
	var click := func(what: String, side: int, i: int, button := MOUSE_BUTTON_LEFT) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = true
		(find.call(side, i) as Control).gui_input.emit(ev)
		print("BOOK %s -> held '%s' bar %s passives %s totems %s | %s" % [what, book._pending, player.loadout.slice(0, 8), player.passive_loadout, player.totem_loadout, book._status.text])
	print("BOOK start bar %s passives %s" % [player.loadout.slice(0, 8), player.passive_loadout])
	click.call("left slot 1", 0, 0)
	click.call("left slot 3 (swap)", 0, 2)
	click.call("right slot 2 (off)", 0, 1, MOUSE_BUTTON_RIGHT)
	click.call("left list 3 (Chain Lightning)", 1, 1)
	click.call("left slot 2 (put)", 0, 1)
	click.call("left slot 5", 0, 4)
	click.call("right (drop)", 0, 0, MOUSE_BUTTON_RIGHT)
	var row := func(name: String) -> int:
		for k in book._entries().size():
			if book._entries()[k][0] == "totem" and book._entries()[k][1][1] == name:
				return k
		return -1
	click.call("right water totem (off)", 0, 24, MOUSE_BUTTON_RIGHT)
	click.call("left list Wrath of Air", 1, row.call("Wrath of Air Totem"))
	click.call("left earth slot (wrong school)", 0, 21)
	click.call("left passive 1 (not a totem's)", 0, 18)
	click.call("left air slot (replaces Grace of Air)", 0, 22)
	click.call("left list Healing Stream", 1, row.call("Healing Stream Totem"))
	click.call("left water slot (empty)", 0, 24)
	book._side = 1
	book._row[1] = row.call("Earthbind Totem")
	book._select()
	print("BOOK Space on Earthbind: totems %s | %s" % [player.totem_loadout, book._status.text])
	book._refresh()
	click.call("left slot 6 (picked up for the picture)", 0, 5)


var _wedge := {}

## Test (--wedge-test X,Y,Z, with --pos there): what stands at that spot (a trunk, a crate) tried from
## all round: the hero set against it in 48 places, from touching it to 9 cm in, walking on at it for
## 24 frames, then away. The first place is X,Y,Z itself. WEDGE lines: does he get away, how fast does
## he "fall" meanwhile.
func _wedge_test() -> void:
	for e in World.enemies:
		e.process_mode = Node.PROCESS_MODE_DISABLED         # (nobody to fight him meanwhile)
	if not _wedge.has("mid") and player.stats.dead:
		return
	var v := String(args["wedge-test"]).split_floats(",")
	var spot := Vector3(v[0], v[1], v[2])
	if not _wedge.has("mid"):
		var sq := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.6
		sq.shape = ball
		sq.transform.origin = spot + Vector3(0, 0.7, 0)
		sq.exclude = [player.get_rid()]
		for h in player.get_world_3d().direct_space_state.intersect_shape(sq, 8):
			if h.collider is Node and not (h.collider is Terrain) and not (h.collider is CharacterBody3D):
				var st := PhysicsServer3D.body_get_state(h.rid, PhysicsServer3D.BODY_STATE_TRANSFORM) as Transform3D
				var m := st * PhysicsServer3D.body_get_shape_transform(h.rid, h.shape)
				if Vector2(m.origin.x - spot.x, m.origin.z - spot.z).length() < 3.0:
					_wedge = {"mid": m.origin, "rid": h.rid, "f0": _frame, "bad": 0}
					print("WEDGE at %s, %s, frame %d" % [m.origin, h.collider.name, _frame])
		return
	var f: int = _frame - int(_wedge.f0) - 1
	var k := f / 45
	if f % 45 == 0:
		if k > 0:
			var d: float = _wedge.way
			if (d < 0.7 and player._boxed_in()) or _wedge.fall > 6.0 or player.stats.dead:
				_wedge.bad += 1
			print("WEDGE %d: walked %.2f m of 2.4 back, fell at up to %.1f m/s, freed %d, dead %s, held %s" % [k - 1, d, _wedge.fall, player.unsunk, player.stats.dead, player._boxed_in()])
		if k > 48:
			print("WEDGE done, bad: %d of 49" % _wedge.bad)
			args.erase("wedge-test")
			return
		var mid: Vector3 = _wedge.mid
		mid.y = spot.y + 0.8
		var at := spot
		if k > 0:
			var o := Vector3(cos(TAU * k / 12.0), 0, sin(TAU * k / 12.0))
			var rq := PhysicsRayQueryParameters3D.create(mid + o * 3.0, mid)
			rq.exclude = [player.get_rid()]
			var hit := player.get_world_3d().direct_space_state.intersect_ray(rq)
			if not hit.is_empty() and hit.rid == _wedge.rid:
				at = (hit.position as Vector3) + o * (0.36 - 0.03 * (k / 12))
				at.y = World.height_at(at.x, at.z) + 0.02
		player.global_position = at
		player.velocity = Vector3.ZERO
		player._good_pos = at                                # (as in the game: he had stood right there)
		player.rotation.y = atan2(at.x - mid.x, at.z - mid.z) + [0.0, 0.7, -0.7][k % 3]
		player.auto_forward = true
		_wedge.from = at
		_wedge.fall = 0.0
		_wedge.way = 0.0
	elif f % 45 == 24:
		player.rotation.y += PI
	elif f % 45 > 24:
		_wedge.way += Vector2(player.global_position.x - _wedge.last.x, player.global_position.z - _wedge.last.z).length()
	_wedge.last = player.global_position
	_wedge.fall = maxf(_wedge.fall, -player.velocity.y)


var _around := {}

## Test (--around-test R, with --pos X,Z): he walks 0.4 s in each of 8 directions from places 1 m apart
## within R m of the spot. AROUND lines: where he got less than half as far as he should have, the slope
## there (of the triangle he meets) and what he touched. Fast headless.
func _around_test() -> void:
	const STEPS := 24
	if player.stats.dead or not player.is_on_floor() and not _around.has("at"):
		return
	if not _around.has("at"):
		var r := int(args["around-test"])
		var c := player.global_position
		_around = {"at": [], "k": -1, "left": 0, "bad": 0}
		for x in range(-r, r + 1):
			for z in range(-r, r + 1):
				for a in 8:
					_around.at.append([Vector3(c.x + x, 0, c.z + z), TAU * a / 8.0])
	if _around.left > 0:
		_around.left -= 1
		for i in player.get_slide_collision_count():
			var col := player.get_slide_collision(i)
			var deg := roundi(rad_to_deg(col.get_normal().angle_to(Vector3.UP)))
			if deg > 30:
				_around.met["%s %d°" % [col.get_collider().name if col.get_collider() else "?", deg]] = true
		return
	if _around.k >= 0:
		var w: Array = _around.at[_around.k]
		var far := Vector2(player.global_position.x - w[0].x, player.global_position.z - w[0].z).length()
		if far < 1.4:
			_around.bad += 1
			print("AROUND %.0f,%.0f heading %d°: %.2f m of 2.8, height %.2f -> %.2f, met %s" % [w[0].x, w[0].z, roundi(rad_to_deg(w[1])), far, World.height_at(w[0].x, w[0].z), player.global_position.y, _around.met.keys()])
	_around.k += 1
	if _around.k >= _around.at.size():
		print("AROUND done: %d of %d held up, freed %d times" % [_around.bad, _around.at.size(), player.unsunk])
		args.erase("around-test")
		player.auto_forward = false
		return
	var s: Array = _around.at[_around.k]
	player.global_position = Vector3(s[0].x, World.height_at(s[0].x, s[0].z) + 0.03, s[0].z)
	player.velocity = Vector3.ZERO
	player._good_pos = player.global_position
	player.rotation.y = s[1]
	player.auto_forward = true
	_around.left = STEPS
	_around.met = {}


var _crates := {}

## Test (--crate-test, with --pos X,Z by a camp): the hero set in every free spot (24 cm apart) round the
## crates there, on the ground and let fall from 1 m, walks up to 1.1 s in each of 8 directions.
## CRATES lines: where none of them took him 0.8 m away, and what he touched. Fast headless.
func _crate_test() -> void:
	const STEPS := 66
	if _crates.is_empty():
		var c := player.global_position
		var at: Array[Vector3] = []
		for e in World.enemies:
			e.process_mode = Node.PROCESS_MODE_DISABLED
		var boxes := find_children("*", "Node3D", true, false).filter(func(n: Node3D) -> bool:
			return n.scene_file_path.ends_with("crate.glb") and n.global_position.distance_to(c) < 25.0)
		var sq := PhysicsShapeQueryParameters3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.3
		cap.height = 1.6
		sq.shape = cap
		sq.exclude = [player.get_rid()]
		var seen := {}
		for b: Node3D in boxes:
			print("CRATES one at %s" % b.global_position)
			for x in range(-5, 6):
				for z in range(-5, 6):
					var q := Vector2i(roundi(b.global_position.x / 0.24) + x, roundi(b.global_position.z / 0.24) + z)
					for up: float in [0.05, 1.0]:
						if seen.has([q, up]):
							continue
						seen[[q, up]] = true
						var p := Vector3(q.x * 0.24, 0, q.y * 0.24)
						p.y = World.height_at(p.x, p.z) + up
						sq.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.1, 0))
						if player.get_world_3d().direct_space_state.intersect_shape(sq, 1).is_empty():
							at.append(p)
		_crates = {"at": at, "k": 0, "dir": -1, "left": 0, "bad": 0, "n0": player.unsunk}
		print("CRATES %d of them, %d spots" % [boxes.size(), at.size()])
	if _crates.k >= _crates.at.size():
		print("CRATES done: held in %d of %d, freed %d times" % [_crates.bad, _crates.at.size(), player.unsunk - int(_crates.n0)])
		args.erase("crate-test")
		player.auto_forward = false
		return
	var from: Vector3 = _crates.at[_crates.k]
	if _crates.dir < 0:
		# (first let him come to rest there)
		if _crates.left == 0:
			player.global_position = from
			player.velocity = Vector3.ZERO
			player.auto_forward = false
			_crates.left = 20
			return
		_crates.left -= 1
		if _crates.left == 0:
			_crates.dir = 0
			_crates.rest = player.global_position
		return
	if _crates.left == 0:
		if _crates.dir == 8:
			_crates.bad += 1
			var met := {}
			for i in player.get_slide_collision_count():
				met["%s %s" % [player.get_slide_collision(i).get_collider().name, player.get_slide_collision(i).get_normal().snapped(Vector3.ONE * 0.01)]] = true
			print("CRATES held: set at %s, rests at %s, now %s, floor %s, boxed in %s, met %s" % [from, _crates.rest, player.global_position, player.is_on_floor(), player._boxed_in(), met.keys()])
			_crates.k += 1
			_crates.dir = -1
			return
		player.rotation.y = TAU * _crates.dir / 8.0
		player.auto_forward = true
		_crates.dir += 1
		_crates.left = STEPS
		return
	_crates.left -= 1
	var rest: Vector3 = _crates.rest
	if Vector2(player.global_position.x - rest.x, player.global_position.z - rest.z).length() > 0.8:
		_crates.k += 1
		_crates.dir = -1
		_crates.left = 0


func _physics_process(_dt: float) -> void:
	if args.has("crate-test") and player and _frame > 60:
		_crate_test()
	if args.has("around-test") and player and _frame > 60:
		_around_test()


func _process(_dt: float) -> void:
	if args.has("leave-test") and player and _frame == 60:
		_leave_test()
	if args.has("unload-test") and _frame == int(args["unload-test"]):
		for k in zones.zones.keys():               # test: every zone but the hero's own unloaded at once (as on leaving them behind)
			if k != zones.cell_of(player.global_position):
				print("UNLOAD-TEST zone %s at frame %d" % [k, _frame])
				zones._retire(zones.zones[k])
				zones.zones.erase(k)
	if args.has("load-log") and player:
		_load_log(_dt)
	if args.has("hitch-log") and _frame == 1:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if args.has("hitch-log") and _dt > 0.1:
		# (process: scripts' _process; physics: the physics step(s); the rest the rendering, and
		# the queued calls from the zone-building thread run on the main thread.)
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		print("HITCH frame %d: %.0f ms at x %.0f z %.0f (process %.0f, physics %.0f, render setup %.0f, draw cpu %.0f gpu %.0f)" % [_frame, _dt * 1000.0, player.global_position.x if player else 0.0, player.global_position.z if player else 0.0,
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
			RenderingServer.get_frame_setup_time_cpu(), RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp)])     # test
	_frame += 1
	if args.has("story-test"):
		StoryTest.tick(self, _frame)
	if args.has("dungeon") and _frame == 8:
		var dz := zones.zone_at(player.global_position)
		if dz and not dz.dungeons.is_empty():
			Dungeon.enter(dz, 0)
	if args.has("nav-png") and _frame == 30 and World.dungeon:
		World.dungeon.nav_png(String(args["nav-png"]), String(args.get("nav-mark", "")))     # test
	if args.has("dungeon") and _frame == 40 and World.dungeon and (args.has("dungeon-at") or args.has("dungeon-boss")):
		var dl := Vector3(0, 0.1, 0)
		if args.has("dungeon-boss"):
			var bc: Dictionary = World.dungeon.plan.bosses[clampi(int(args["dungeon-boss"]), 0, World.dungeon.plan.bosses.size() - 1)]
			var q: Vector2 = bc.c - bc.dir * (float(args["boss-dist"]) if args.has("boss-dist") else float(bc.get("r", Dungeon.BOSS_R)) + 2.5)
			dl = Vector3(q.x, 0.1, q.y)
			player.rotation.y = atan2(-bc.dir.x, -bc.dir.y)
		else:
			var xz: PackedStringArray = String(args["dungeon-at"]).split(",")
			dl = Vector3(float(xz[0]), 0.1, float(xz[1]))
		player.global_position = World.dungeon.to_global(dl)
		if args.has("dungeon-face"):
			player.rotation.y = deg_to_rad(float(args["dungeon-face"]))     # test: 180 faces the daylight
		if args.has("cam-yaw"):
			player.cam_yaw = deg_to_rad(float(args["cam-yaw"]))          # (entering set it back to 0)
	var deco: CryptDecor = (World.dungeon.decor if World.dungeon.decor else (World.dungeon.tomb_decor if World.dungeon.tomb_decor else World.dungeon.hall_decor)) if World.dungeon else null
	if args.has("crypt-view") and _frame == 41 and deco:
		# Test: in front of the crypt's facade N (or the first of a kind), the camera facing it.
		var sp: Array = deco.spots
		var v := String(args["crypt-view"])
		var pick: Array = sp[0]
		for f in sp:
			if f[0] == v:
				pick = f
				break
		if v.is_valid_int():
			pick = sp[clampi(int(v), 0, sp.size() - 1)]
		var fy: float = pick[2]
		var fw := Vector3(sin(fy), 0, cos(fy))
		var side := Vector3(cos(fy), 0, -sin(fy))
		var at: Vector3 = pick[1] + fw * float(args.get("crypt-back", "1.1")) + side * float(args.get("crypt-side", "1.7"))
		player.global_position = World.dungeon.to_global(Vector3(at.x, 0.1, at.z))
		player.rotation.y = fy + World.dungeon.global_rotation.y
		player.cam_yaw = deg_to_rad(float(args.get("crypt-yaw", "0")))
		print("CRYPT VIEW %s of %d at %s; kinds %s" % [pick[0], sp.size(), pick[1], sp.map(func(f): return f[0])])
	if args.has("nav-test") and World.dungeon and _frame >= 60:
		_nav_test()
	if args.has("statue-log") and World.dungeon:
		# Test: the nearest living statue brought 4 m before the hero (in view), then its state.
		var st: Enemy = null
		for e in World.dungeon.enemies:
			if is_instance_valid(e) and not e.stats.dead and e.kind == "living_statue" and (st == null or e.global_position.distance_to(player.global_position) < st.global_position.distance_to(player.global_position)):
				st = e
		if st and _frame == 60:
			var fw := -player.global_basis.z
			st.global_position = player.global_position + fw * float(args.get("statue-dist", 4.0))
		if st and _frame >= 60 and _frame % 20 == 0:
			print("STATUE f%d state %d still %s watched %s dist %.2f tree %s hp %d/%d hero %d" % [_frame, st.state, st._statue_still, st._watched(), st.global_position.distance_to(player.global_position),
				st.humanoid.anim.tree.active if st.humanoid else null, st.stats.hp, st.stats.max_hp, player.stats.hp])
	if args.has("dungeon-log") and World.dungeon and _frame % 100 == 0:
		# Test: the hero's health and the nearest monster's distance, every 100 frames.
		var near := 1e9
		var ne: Enemy = null
		for e in World.dungeon.enemies:
			if is_instance_valid(e) and not e.stats.dead and e.global_position.distance_to(player.global_position) < near:
				near = e.global_position.distance_to(player.global_position)
				ne = e
		print("LOG frame %d hp %d nearest %.1f %s state %d still %s" % [_frame, player.stats.hp, near, ne.kind if ne else "", ne.state if ne else -1, ne._statue_still if ne else false])
	if args.has("dungeon-near") and World.dungeon and _frame >= 41 and _frame % 30 == 0 and _frame <= 600:
		# Test: who is near the hero, and who is after him, while he stands at the way in.
		var lst: Array = []
		for e in World.dungeon.enemies:
			if is_instance_valid(e) and not e.stats.dead:
				var dd := e.global_position.distance_to(player.global_position)
				if dd < 30.0 or e.state == Enemy.State.CHASE:
					lst.append("%s %.0fm s%d%s" % [e.kind, dd, e.state, "*" if e.state == Enemy.State.CHASE else ""])
		print("NEAR f%d hp %d: %s" % [_frame, player.stats.hp, ", ".join(lst)])
	if args.has("teleport-test") and _frame == 60:
		# Test: at the wizard with 2g, a visited zone next door picked: where he lands, what it cost.
		var to := Vector2i(int(String(args["teleport-test"]).split(",")[0]), int(String(args["teleport-test"]).split(",")[1]))
		player.visited[Quests.key_of(to)] = true
		player.money = 20000
		player.wizard_until = Combatant.now() + 5.0
		player.wizard_name = "Test"
		player.teleport_to(to)
		print("TELEPORT to %s: at %s (zone %s), money %s" % [to, player.global_position.snapped(Vector3.ONE * 0.1), World.zones.cell_of(player.global_position), Items.money_text(player.money)])
	if args.has("world-map") and _frame == 62 and WorldMap.instance:
		for x in range(-int(args["world-map"]), int(args["world-map"]) + 1):
			for y in range(-int(args["world-map"]), int(args["world-map"]) + 1):
				player.visited[Quests.key_of(ZoneTypes.home + Vector2i(x, y))] = true
		WorldMap.instance._show(true)
	if args.has("teleport-test") and _frame == 62 and WorldMap.instance:
		WorldMap.instance.pick(func(c): print("PICKED ", c))      # test: the map in pick mode (screenshot)
	if args.has("farm-test") and player:
		# Test: the hero 20 m from the nearest farm, time at 4×; the farmers' distance apart,
		# their least and the share of the time under 0.8 m ("FARM ..." at frame N).
		var n := int(args["farm-test"])
		if _frame == 40:
			var best: Farm = null
			var at := Vector3.ZERO
			for f in get_tree().root.find_children("*", "Farm", true, false):
				var vs: Array = f.get_children().filter(func(c): return c is Villager)
				if vs.size() < 2:
					continue
				var p: Vector3 = (vs[0] as Villager).global_position
				if best == null or p.distance_to(player.global_position) < at.distance_to(player.global_position):
					best = f
					at = p
			if best:
				_farm = best
				player.global_position = at + Vector3(20, 2, 0)
				player.global_position.y = World.height_at(player.global_position.x, player.global_position.z) + 0.5
				Engine.time_scale = 4.0
				print("FARM farmers at %s" % at.snapped(Vector3.ONE))
		elif _frame > 120 and _farm and is_instance_valid(_farm):
			var fs: Array = _farm.get_children().filter(func(c): return c is Villager)
			if fs.size() >= 2:
				var d: float = (fs[0] as Villager).global_position.distance_to((fs[1] as Villager).global_position)
				_farm_min = minf(_farm_min, d)
				_farm_frames += 1
				if d < 0.8:
					_farm_close += 1
			if _frame == n:
				print("FARM over %d frames: least %.2f m apart, under 0.8 m %.1f%% of the time" % [_farm_frames, _farm_min, 100.0 * _farm_close / maxf(1.0, _farm_frames)])
				get_tree().quit()
	if args.has("dr-test") and _frame == 60 and World.dungeon:
		# Test (with --dungeon): crowd control on the nearest boss and on another monster, the
		# times it got ("DR ..."): diminishing returns on bosses only (Combatant.diminish).
		var boss: Enemy = null
		var mob: Enemy = null
		for e in World.enemies:
			if e.stats.dead:
				continue
			if e.rank == "boss" and (boss == null or e.global_position.distance_to(player.global_position) < boss.global_position.distance_to(player.global_position)):
				boss = e
			elif e.rank != "boss" and mob == null:
				mob = e
		for e: Enemy in [boss, mob]:
			if e == null:
				continue
			var t := Combatant.now()
			var got := []
			for i in 4:
				e.stats.stun_until = 0.0
				player._stun(e, 4.0)
				got.append("%.1f" % maxf(0.0, e.stats.stun_until - t))
			e.stats.stun_until = 0.0
			e.polymorph(30.0)
			var sheep := e.stats.buffs.get("polymorph", {}).get("until", t) as float - t
			e.stats.buffs.erase("polymorph")
			e._sheep_until = 0.0
			e.fear(30.0)
			var feared := e.stats.buffs.get("fear", {}).get("until", t) as float - t
			e.stats.buffs.erase("fear")
			e.stats.slow(20.0, 0.5, "Crippled")
			print("DR %s (%s): stuns %s s, polymorph %.1f s, fear %.1f s, slow %.1f s" % [e.stats.display_name, e.rank if e.rank != "" else "monster", ", ".join(got), sheep, feared, e.stats.slow_until - t])
	if args.has("farm-quest") and player and _frame in [100, 250, 300, 420, 560, 700]:
		var farms := get_tree().get_nodes_in_group("farms")
		if not farms.is_empty():
			var fm: Farm = farms.reduce(func(a, b): return a if a.to_global(a._center).distance_to(player.global_position) < b.to_global(b._center).distance_to(player.global_position) else b)
			var pigs: Array = fm._pigs()
			if _frame == 100:
				print("FARMQ %s: %s and %s; pigs %s" % [fm.farm_name, fm._man.title, fm._wife.title, pigs.map(func(e): return e.pet_name)])
				player.global_position = fm._man.global_position + Vector3(2.0, 0.5, 0.0)
			var q := player.quests.farm_quest(fm._key(), fm.index)
			if _frame == 250:
				var gate := fm._man.stay
				print("FARMQ quest %s; farmers %.1f m and %.1f m from their places by the pen" % [q.get("title", "none"),
					Vector2(fm._man.position.x - gate.x, fm._man.position.z - gate.z).length() if gate != Vector3.INF else -1.0,
					Vector2(fm._wife.position.x - fm._wife.stay.x, fm._wife.position.z - fm._wife.stay.z).length() if fm._wife.stay != Vector3.INF else -1.0])
			if _frame == 300 and not q.is_empty():
				for e: Enemy in pigs:
					if e.pet_name != String(q.pig):
						print("FARMQ killing the wrong pig, %s" % e.pet_name)
						e.stats.take_damage(e.stats.hp + 10, false, player.stats)
						break
			if _frame == 420 and not q.is_empty():
				for e: Enemy in pigs:
					if e.pet_name == String(q.pig):
						print("FARMQ killing %s" % e.pet_name)
						player.global_position = fm._man.global_position + Vector3(2.0, 0.5, 0.0)
						e.stats.take_damage(e.stats.hp + 10, false, player.stats)
			if _frame in [560, 700]:
				if _frame == 560:
					print("FARMQ still on the farm, raid %s; now off and back" % player.quests.find_state("raid", "%s:%d" % [fm._key(), fm.index]))
					player.global_position += Vector3(60, 1, 0)
					get_tree().create_timer(1.0).timeout.connect(func(): player.global_position = fm._man.global_position + Vector3(2.0, 0.5, 0.0))
				else:
					print("FARMQ active now: %s" % [player.quests.active.map(func(x): return x.title)])
				print("FARMQ quest now %s; done %s; pigs chasing %d" % [q.get("title", "none"), player.quests.farm_done(fm._key(), fm.index),
					pigs.filter(func(e): return e.state == Enemy.State.CHASE).size()])
	if args.has("library-test") and World.dungeon and World.dungeon.shelf and _frame in [45, 46, 120]:
		var sh: BookShelf = World.dungeon.shelf
		if _frame == 45:
			player.global_position = sh.to_global(Vector3(0, 0.3, 1.6))
			player.rotation.y = sh.global_rotation.y        # (facing it: the shelf's front is +Z, the hero's -Z)
			player.cam_yaw = 0.0
		if _frame == 120:
			print("BOOKQ %s; shelf taken %s" % [player.quests.active.map(func(q): return q.title), sh.taken])
	if args.has("book-wizard") and player and _frame in [30, 60, 200]:
		var z := zones.zone_at(player.global_position)
		if _frame == 30:
			player.quests.take_book("test", BookShelf.title_of(7), 5)
		if _frame == 60 and z and z.settlement:
			player.global_position = z.settlement.to_global(Settlement.WIZARD_AT + Vector3(2.0, 0.5, 1.0))
		if _frame in [30, 200]:
			print("BOOKQ %s; money %d, bag %d" % [player.quests.active.map(func(q): return q.title), player.money, player.bag.size()])
	if args.has("figure-test") and player and _frame in [40, 100, 160, 200, 320]:
		var z := zones.zone_at(player.global_position)
		var fg: GoldenFigure = z.spawner.figure if z and z.spawner and is_instance_valid(z.spawner.figure) else null
		if _frame == 40 and fg:
			if args.has("figure-full"):
				while player.bag.size() < Items.BAG_SIZE:
					player.bag.append(Items.POTION.duplicate(true).merged({"slot": "misc", "name": "Junk"}, true))
			if args.has("figure-calm"):
				for e in z.spawner.get_children():
					if e is Enemy and e.global_position.distance_to(fg.global_position) < 15.0:
						e.stats.stun(600.0)
			var back := fg.global_position + (Vector3(1.4, 0.5, 1.3) if args.has("figure-close") else Vector3(3.0, 0.5, 2.5))
			if args.has("figure-close"):
				player.zoom = 1.6                 # test: the camera close over it
			player.global_position = back
			player.rotation.y = atan2(back.x - fg.global_position.x, back.z - fg.global_position.z)
			player.cam_yaw = 0.0
		if _frame == 100 and fg:
			player.global_position = fg.global_position + Vector3(0.8, 0.5, 0.0)
		if _frame == 160 and args.has("figure-full"):
			player.bag.pop_back()
		if _frame == 200 and z and z.settlement:
			player.global_position = z.settlement.to_global(Settlement.MERCHANT_AT + Vector3(2.0, 0.5, 1.0))
		print("FIGUREQ %d: figure %s; quests %s; bag %s; money %d" % [_frame, "there" if fg else "gone", player.quests.active.filter(func(q): return q.has("figure")).map(func(q): return q.title),
			player.bag.map(func(it): return it.name), player.money])
	if args.has("at-lamp") and player and _frame == 30:
		# Test (--start desert): the hero 14 m from the zone's golden lamp, facing it.
		var z := zones.zone_at(player.global_position)
		var lp: GoldenLamp = z.spawner.lamp if z and z.spawner and is_instance_valid(z.spawner.lamp) else null
		if lp:
			var back := lp.global_position + Vector3(1.0, 0, 0.6).normalized() * 14.0
			back.y = World.height_at(back.x, back.z) + 0.5
			player.global_position = back
			player.rotation.y = atan2(back.x - lp.global_position.x, back.z - lp.global_position.z)
			player.cam_yaw = 0.0
	if args.has("lamp-test") and player and _frame in [40, 70, 160, 220, 300, 380]:
		# Test (--start desert): the hero 10 m from the zone's golden lamp (frame 40), 4 m (70: the
		# djinn wakes), the djinn struck down by him (160), the lamp picked up, by the merchant (300).
		var z := zones.zone_at(player.global_position)
		var lp: GoldenLamp = z.spawner.lamp if z and z.spawner and is_instance_valid(z.spawner.lamp) else null
		if _frame == 40 and lp and args.has("lamp-close"):
			player.quests.lamps[Quests.key_of(z.cell)] = "freed"      # test: the camera close over it (no djinn)
			player.zoom = 1.2
			player.cam_pitch = deg_to_rad(-40.0)
		if _frame in [40, 70] and lp and not (_frame == 70 and args.has("lamp-close")):
			var back := lp.global_position + Vector3(1.0, 0, 0.6).normalized() * ((2.1 if args.has("lamp-close") else 10.0) if _frame == 40 else 4.0)
			back.y = World.height_at(back.x, back.z) + 0.5
			player.global_position = back
			player.rotation.y = atan2(back.x - lp.global_position.x, back.z - lp.global_position.z)
			player.cam_yaw = 1.1 if args.has("lamp-close") else 0.0
		if _frame == 160 and lp and lp.djinn:
			lp.djinn.stats.take_damage(1000000, false, player.stats)
		if _frame == 300 and z and z.settlement:
			player.global_position = z.settlement.to_global(Settlement.MERCHANT_AT + Vector3(2.0, 0.5, 1.0))
		print("LAMPQ %d: lamp %s; djinn %s; quests %s; bag %s; money %d" % [_frame, "there" if lp else "gone",
			("hp %d" % lp.djinn.stats.hp) if lp and lp.djinn else "none", player.quests.active.filter(func(q): return q.has("lamp")).map(func(q): return q.title),
			player.bag.map(func(it): return it.name), player.money])
	if args.has("nbias-steps") and _frame >= 100:      # (test: the sun's normal bias, another every 20 frames)
		var nb: PackedStringArray = String(args["nbias-steps"]).split(",")
		_sun.shadow_normal_bias = float(nb[clampi((_frame - 100) / 20, 0, nb.size() - 1)])
	if args.has("shadow-steps") and args.has("burst"):
		# (test, with --burst: the sun's "bias,normal bias,blur,splits,distance,quality[,split ends x3]", another every 3 pictures)
		var sv: PackedStringArray = String(args["shadow-steps"]).split(";")
		var sk := int(args.get("burst-step", 3))
		var si := (_frame - int(args.get("frame", 120)) + int(args.burst) * sk + sk - 1) / sk / 3
		var sw := String(sv[clampi(si, 0, sv.size() - 1)]).split(",")
		_sun.shadow_bias = float(sw[0])
		_sun.shadow_normal_bias = float(sw[1])
		_sun.shadow_blur = float(sw[2])
		_sun.directional_shadow_mode = {1: DirectionalLight3D.SHADOW_ORTHOGONAL, 2: DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, 4: DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS}[int(sw[3])]
		_sun.directional_shadow_max_distance = float(sw[4])
		RenderingServer.directional_soft_shadow_filter_set_quality(int(sw[5]) as RenderingServer.ShadowQuality)
		if sw.size() > 8:                                  # (and its splits' ends, shares of the distance)
			_sun.directional_shadow_split_1 = float(sw[6])
			_sun.directional_shadow_split_2 = float(sw[7])
			_sun.directional_shadow_split_3 = float(sw[8])
	if args.has("side-test") and player:
		_side_test(String(args["side-test"]))
	if args.has("stance-test") and player and _frame in [60, 200]:
		if _frame == 60:
			for e in World.enemies:
				if e.global_position.distance_to(player.global_position) < 60.0:
					e.stats.stun(600.0)                  # (nobody comes: no fight)
			for e in World.enemies:
				var d := e.global_position.distance_to(player.global_position)
				if d > 15.0 and d < 35.0 and not e.stats.dead:
					player.set_target(e)
					player.auto_attacking = true
					break
		print("STANCE %d: auto %s, target %s, in combat %s, hold %.2f" % [_frame, player.auto_attacking, player.target != null, player.stats.in_combat(), player.model._stance])
	if args.has("loot-log") and _frame == 30 and hud:
		# Test: the loot window full of lines (it must stop short of the action bars).
		hud.show_loot("", Color.WHITE, 1234)
		for i in int(args["loot-log"]):
			hud.show_loot("Looted Thing %d" % (i + 1), Items.RARITY.values()[i % 4].color, 0)
	if args.has("rain-title-test") and not Engine.has_meta("title_test") and player:
		# Test: Hellfire Rain coming down 8 m ahead, and back to the title while its meteors fall
		# (0.59.0 crashed: their timers outlived the world and added to its freed root).
		var f0 := int(args["rain-title-test"])
		if _frame == f0:
			for ab: Dictionary in Player.ABILITIES_WARLOCK:
				if ab.id == "hellfire_rain":
					player._hellfire_at(player.global_position - player.global_transform.basis.z * 8.0, ab)
			print("RAIN-TEST rain at frame %d" % _frame)
		elif _frame == f0 + 20:
			Engine.set_meta("title_test", true)
			var tree := get_tree()
			print("RAIN-TEST to the title at frame %d" % _frame)
			tree.create_timer(4.0, true, false, true).timeout.connect(func():
				print("RAIN-TEST alive on the title screen")
				tree.quit())
			tree.change_scene_to_file("res://scenes/title.tscn")
			return
	if args.has("title-test") and not Engine.has_meta("title_test") and _frame >= int(args["title-test"]) and player:
		# Test: back to the title screen while the next zone builds (0.58.0 froze there for good:
		# zones' _exit_tree waited for the builder, which waited for the main thread).
		var hc := zones.cell_of(player.global_position)
		var lo := Vector2(player.global_position.x, player.global_position.z) - Vector2(hc) * Terrain.SIZE
		var nc := hc + (Vector2i(signi(int(lo.x)), 0) if absf(lo.x) > absf(lo.y) else Vector2i(0, signi(int(lo.y))))
		if _frame == int(args["title-test"]):
			zones.request(nc)
			print("TITLE-TEST building zone %s at frame %d" % [nc, _frame])
		elif _frame > int(args["title-test"]) and zones._pending.has(nc):
			var bz: Zone = zones._pending[nc].zone
			if bz.terrain and bz.terrain.get_parent() == bz and bz.steps_done >= int(args.get("title-step", "0")):
				Engine.set_meta("title_test", true)        # (the title then stays: no new world)
				var tree := get_tree()
				print("TITLE-TEST to the title at frame %d, zone %s at its step %d" % [_frame, nc, bz.steps_done])
				var t0 := Time.get_ticks_msec()
				tree.create_timer(2.0, true, false, true).timeout.connect(func():
					print("TITLE-TEST alive on the title screen, %d ms after leaving" % (Time.get_ticks_msec() - t0))
					tree.quit())
				tree.change_scene_to_file("res://scenes/title.tscn")
				return
	if args.has("eyes") and player:
		# Test: a camera at world points looking at others ("ex,ey,ez,lx,ly,lz;..."), one view per
		# --burst picture (each set a few frames before it is taken).
		var views: PackedStringArray = String(args["eyes"]).split(";")
		var ek := int(args.get("burst-step", 3))
		var f0 := int(args.get("frame", 120)) - int(args.get("burst", 0)) * ek
		for vi in views.size():
			if _frame == maxi(25, f0 + vi * ek - 4):
				var v: Array = Array(views[vi].split(",")).map(func(s: String) -> float: return float(s))
				var cam: Camera3D = get_node_or_null("EyeCam")
				if cam == null:
					cam = Camera3D.new()
					cam.name = "EyeCam"
					add_child(cam)
				cam.global_position = Vector3(v[0], v[1], v[2])
				var to := Vector3(v[3], v[4], v[5])
				cam.look_at(to, Vector3.UP if absf((to - cam.global_position).normalized().y) < 0.98 else Vector3.FORWARD)
				cam.make_current()
				print("EYE %d at %s looking at %s" % [vi, cam.global_position, to])
	if args.has("mouth-survey") and _frame == 30:
		# Test: the river mouths (a river ending in its lake) of the zones round the start, terrain
		# data only: how high its strip of water runs over the lake where it reaches the lake's
		# water, how far its last 60 m come down, and holes in the water by it (bare ground under
		# the level of the water beside it: that water's edge seen from under it).
		var rad := int(args["mouth-survey"])
		Terrain.mouths_only = true
		for cy in range(-rad, rad + 1):
			for cx in range(-rad, rad + 1):
				var c := Vector2i(cx, cy)
				var sz := Zone.new()
				sz.cell = c
				sz.type = ZoneTypes.type_at(c, Game.seed)
				sz.info = ZoneTypes.TYPES[sz.type]
				sz.position = Vector3(c.x * Terrain.SIZE, 0, c.y * Terrain.SIZE)
				if sz.type != "ocean":
					var t := Terrain.new()
					t.compute(hash([Game.seed, c.x, c.y]), sz, Game.seed)
					for rv in t.rivers:
						if rv.get("lake", false) and rv.has("lake_i"):
							var l: Dictionary = t.lakes[int(rv.lake_i)]
							var lc: Vector2 = l.center
							var lvl := float(l.level)
							var rw := float(l.radius) * Terrain.LAKE_WATER
							var pts: PackedVector2Array = rv.pts
							var lv: PackedFloat32Array = rv.levels
							var ed: Array = t.river_edges(rv)
							var lefts: PackedVector2Array = ed[0]
							var rights: PackedVector2Array = ed[1]
							var over := 0.0
							for i in pts.size():
								if Geometry2D.get_closest_point_to_segment(lc, lefts[i], rights[i]).distance_to(lc) < rw:
									over = maxf(over, lv[i] - lvl)
							# (the water over each sample round it: the lake's disc, the river's strip over that)
							var ext := rw + 70.0
							var o0 := Vector2(floorf((lc.x - ext) / 2.0) * 2.0, floorf((lc.y - ext) / 2.0) * 2.0)
							var nb := int(ext) + 2
							var wl := PackedFloat32Array()
							wl.resize(nb * nb)
							wl.fill(NAN)
							for j in nb:
								for i in nb:
									if (o0 + Vector2(i, j) * 2.0).distance_to(lc) < rw:
										wl[j * nb + i] = lvl
							for s in range(maxi(0, pts.size() - 60), pts.size() - 1):
								var quad := PackedVector2Array([lefts[s], rights[s], rights[s + 1], lefts[s + 1]])
								var lo := quad[0].min(quad[1]).min(quad[2].min(quad[3]))
								var hi := quad[0].max(quad[1]).max(quad[2].max(quad[3]))
								for j in range(clampi(int((lo.y - o0.y) / 2.0), 0, nb - 1), clampi(int((hi.y - o0.y) / 2.0) + 1, 0, nb - 1) + 1):
									for i in range(clampi(int((lo.x - o0.x) / 2.0), 0, nb - 1), clampi(int((hi.x - o0.x) / 2.0) + 1, 0, nb - 1) + 1):
										if Geometry2D.is_point_in_polygon(o0 + Vector2(i, j) * 2.0, quad):
											wl[j * nb + i] = (lv[s] + lv[s + 1]) * 0.5
							var holes := 0
							var deepest := 0.0
							var at := Vector2.ZERO
							var dry := 0                # (water seen over it, but the game's water level (wading, swimming) none)
							var dry_deep := 0.0
							var dry_at := Vector2.ZERO
							for j in range(1, nb - 1):
								for i in range(1, nb - 1):
									var q := o0 + Vector2(i, j) * 2.0
									var h := t.height_at(q.x, q.y)
									if not is_nan(wl[j * nb + i]):
										if not t.frozen and wl[j * nb + i] - h > 0.1 and is_nan(t.water_level(q.x, q.y)):
											dry += 1
											if wl[j * nb + i] - h > dry_deep:
												dry_deep = wl[j * nb + i] - h
												dry_at = q
										continue
									var worst := 0.0
									for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
										var w2 := wl[(j + o.y) * nb + i + o.x]
										if not is_nan(w2) and t.height_at(q.x + o.x * 2.0, q.y + o.y * 2.0) < w2:
											worst = maxf(worst, w2 - h)
									if worst > 0.05:
										holes += 1
										if worst > deepest:
											deepest = worst
											at = q
							var zo := Vector2(sz.position.x, sz.position.z)
							print("MOUTH %s %s: lake %.2f, its strip over it %.2f m, 60 m back %.2f over it, ends %.1f m in its water; %d holes by it, deepest %.2f m at %s; %d dry under water, deepest %.2f m at %s" % [c, sz.type, lvl, over,
								lv[maxi(0, lv.size() - 16)] - lvl, rw - pts[pts.size() - 1].distance_to(lc), holes, deepest, (at + zo).snapped(Vector2.ONE),
								dry, dry_deep, (dry_at + zo).snapped(Vector2.ONE)])
					t.free()
				sz.free()
		Terrain.mouths_only = false
	if args.has("river-info") and player and _frame == 20:
		var zn: Zone = zones.zone_at(player.global_position)
		var tr: Terrain = zn.terrain
		for rv in tr.rivers:
			var pts: PackedVector2Array = rv.pts
			print("RIVER lake %s lake_i %s, %d points" % [rv.get("lake", false), rv.get("lake_i", -1), pts.size()])
			for i in range(maxi(0, pts.size() - 22), pts.size()):
				var q := pts[i]
				print("  pt %d local %s world %s level %.2f wid %.1f ground %.2f" % [i, q.snapped(Vector2.ONE * 0.1), (q + Vector2(zn.position.x, zn.position.z)).snapped(Vector2.ONE * 0.1),
					rv.levels[i], rv.wids[i], tr.height_at(q.x, q.y)])
		for l in tr.lakes:
			var c: Vector2 = l.center
			if c.distance_to(Vector2(player.global_position.x - zn.position.x, player.global_position.z - zn.position.z)) < 200.0:
				print("LAKE centre local %s world %s radius %.1f level %.2f" % [c.snapped(Vector2.ONE * 0.1), (c + Vector2(zn.position.x, zn.position.z)).snapped(Vector2.ONE * 0.1), l.radius, l.level])
				if args.has("ground-map"):
					# (the ground round the river's end, cm over the lake's water, row by row north to south)
					var rv0: Dictionary = tr.rivers[0]
					var e: Vector2 = rv0.pts[rv0.pts.size() - 1]
					var gx := int(e.x / 2.0) * 2
					var gz := int(e.y / 2.0) * 2
					print("GROUND from local x %d z %d, 2 m steps (world x %d z %d)" % [gx - 24, gz - 24, gx - 24 + int(zn.position.x), gz - 24 + int(zn.position.z)])
					for zz in range(gz - 24, gz + 26, 2):
						var row := "%5d " % (zz + int(zn.position.z))
						for xx in range(gx - 24, gx + 26, 2):
							var hh := tr.height_at(xx, zz) - float(l.level)
							var mark := "*" if Vector2(xx, zz).distance_to(c) > float(l.radius) * 1.45 else " "
							row += "%5d%s" % [roundi(hh * 100.0), mark]
						print(row)
	if args.has("keys-test") and player and _frame >= 50:
		# Test: from where he stands (facing --keys-test degrees), each way in turn for 40 frames:
		# forward, back, left, right, then a jump; where he got to after each.
		var acts := ["move_forward", "move_back", "strafe_left", "strafe_right", "jump"]
		var k := (_frame - 60) / 40
		if _frame == 50:
			player.rotation.y = deg_to_rad(float(args["keys-test"]))
			if args.has("exact-pos"):                       # (--exact-pos X,Y,Z: put there exactly, not dropped onto the ground)
				var ep: PackedStringArray = String(args["exact-pos"]).split(",")
				player.global_position = Vector3(float(ep[0]), float(ep[1]), float(ep[2]))
				player.velocity = Vector3.ZERO
			set_meta("keys_from", player.global_position)
		elif _frame >= 60 and _frame <= 260 and (_frame - 60) % 40 == 0:
			if k > 0:
				Input.action_release(acts[k - 1])
				var was: Vector3 = get_meta("keys_from")
				print("KEYS %s: moved %.2f m to %s, floor %s, velocity %s, %d contacts" % [acts[k - 1], Vector2(was.x, was.z).distance_to(Vector2(player.global_position.x, player.global_position.z)),
					player.global_position.snapped(Vector3.ONE * 0.01), player.is_on_floor(), player.velocity.snapped(Vector3.ONE * 0.01), player.get_slide_collision_count()])
				player.global_position = was                # (back to the spot for the next way)
				player.velocity = Vector3.ZERO
			if k < acts.size():
				Input.action_press(acts[k])
		elif _frame == 232:
			print("KEYS 12 frames into the jump: %.2f m up" % (player.global_position.y - (get_meta("keys_from") as Vector3).y))
	if args.has("stuck-test") and _frame == 60:
		# Test: the hero put 0.3 m into the ground, walking: the watchdog has to free him.
		var g := World.height_at(player.global_position.x, player.global_position.z)
		player.global_position.y = g - float(args["stuck-test"])
		player.auto_forward = true
	if args.has("stuck-test") and _frame == 100:
		player._stuck_log("TEST", 0.0, World.height_at(player.global_position.x, player.global_position.z), Vector3.INF)
	if args.has("stuck-test") and _frame in [61, 90, 150, 240]:
		print("STUCK-TEST f%d y %.2f ground %.2f unsunk %d pos %s" % [_frame, player.global_position.y, World.height_at(player.global_position.x, player.global_position.z), player.unsunk, player.global_position.snapped(Vector3.ONE * 0.1)])
	if args.has("wedge-test") and _frame >= 100:
		_wedge_test()
	if args.has("slope-test") and _frame >= 60:
		_slope_test()
	if args.has("dungeon-tour") and World.dungeon and _frame >= 60:
		_dungeon_tour()
	if args.has("thread-test") and World.dungeon and World.dungeon.thread and _frame >= 60 and _frame <= 262:
		# Test: the hero walks 10 m in along the entry and back; the thread grows, then winds up.
		var k := _frame - 60
		var z := -2.5 - (k if k <= 100 else 200 - k) * 0.1
		player.global_position = World.dungeon.to_global(Vector3(0.3, 0.1, z))
		if k == 100 or k == 202:
			print("THREAD frame %d: %d points" % [_frame, World.dungeon.thread.points.size()])
	if args.has("rush-dodge") and World.dungeon:
		# Test: the hero steps aside just before a Bull Rush starts running.
		for e in World.dungeon.enemies:
			if is_instance_valid(e) and e._rush == 1 and e._rush_t - Combatant.now() < 0.25 and float(e.get_meta("dodged", -1.0)) != e._rush_t:
				e.set_meta("dodged", e._rush_t)
				player.global_position += Vector3(-e._rush_dir.z, 0, e._rush_dir.x) * 2.4
				print("DODGE at frame %d" % _frame)
	if args.has("dungeon-calm") and World.dungeon and _frame >= 41 and _frame <= 43:
		for e in World.dungeon.enemies:
			e.stats.stun_until = Combatant.now() + 300.0     # test: they stand (screenshots)
	if args.has("no-hero") and _frame == 42:
		player.visible = false                        # test: screenshots of the place alone
	if args.has("ray-test") and World.dungeon and _frame == 60:
		var sp := player.get_world_3d().direct_space_state
		var from := player.global_position + Vector3(0, 1.6, 0)
		for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(0, 0, 1), Vector3(0, 0.17, 0.98).normalized()]:
			var q := PhysicsRayQueryParameters3D.create(from, from + d * 20.0, 1)
			var hit := sp.intersect_ray(q)
			print("RAY ", d, " -> ", (hit.position - from).length() if hit else -1.0, " ", hit.get("collider"))
			var sh := PhysicsShapeQueryParameters3D.new()
			var ball := SphereShape3D.new()
			ball.radius = 0.4
			sh.shape = ball
			sh.transform = Transform3D(Basis(), from)
			sh.motion = d * 20.0
			sh.collision_mask = 1
			print("CAST ", d, " -> ", sp.cast_motion(sh))
	if args.has("cam-sweep") and World.dungeon and _frame == 60:
		# Test: from points along the tunnels (middle and near the walls), the camera's spring arm
		# cast like SpringArm3D at many angles; counts cameras that end up outside the rock.
		var dg: Dungeon = World.dungeon
		var sp := player.get_world_3d().direct_space_state
		var ball := SphereShape3D.new()
		ball.radius = 0.4
		var total := 0
		var bad := 0
		var worst := {}
		for t in dg.plan.tunnels + [{"pts": dg.plan.caves.map(func(c): return c.c)}]:
			for q: Vector2 in Dungeon._densify(t.pts).slice(0, -1, 2):
				for off in [Vector2.ZERO, Vector2(1.4, 0), Vector2(-1.4, 0), Vector2(0, 1.4), Vector2(0, -1.4), Vector2(1.9, 0), Vector2(-1.9, 0), Vector2(0, 1.9), Vector2(0, -1.9)]:
					var at: Vector2 = q + off
					if dg.sdf(at) > 0.0:
						continue
					# Only where the hero fits (his capsule, 0.35 m, free of rock up to his head).
					var fits := true
					for hy in [0.5, 1.0, 1.45]:
						var cap := PhysicsShapeQueryParameters3D.new()
						var cs := SphereShape3D.new()
						cs.radius = 0.35
						cap.shape = cs
						cap.transform = Transform3D(Basis(), dg.to_global(Vector3(at.x, hy, at.y)))
						cap.collision_mask = 1
						if not sp.intersect_shape(cap, 1).is_empty():
							fits = false
					if not fits:
						continue
					var pivot := dg.to_global(Vector3(at.x, 1.6, at.y))
					for yaw in range(0, 360, 30):
						for pitch in [-10.0, -30.0, -55.0]:
							for zoom in [4.0, 8.0, 15.0]:
								var dir := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0)) * Vector3(0, 0, 1)
								var sh := PhysicsShapeQueryParameters3D.new()
								sh.shape = ball
								sh.transform = Transform3D(Basis(), pivot)
								sh.motion = dir * zoom
								sh.collision_mask = 1 | 8
								var f: float = sp.cast_motion(sh)[0]
								var length: float = f * zoom
								if not args.has("old-cam"):
									var rq := PhysicsRayQueryParameters3D.create(pivot, pivot + dir * (zoom + 0.5), 1 | 8)
									var rh := sp.intersect_ray(rq)
									if not rh.is_empty():
										length = minf(length, maxf(0.3, pivot.distance_to(rh.position) - 0.35))
								var cam := pivot + dir * maxf(0.0, length - 0.1)
								var l := dg.to_local(cam)
								var d := dg.sdf(Vector2(l.x, l.z))
								var out := d > 0.05 or l.y > dg._ceil_y(Vector2(l.x, l.z), d) + 0.05 or l.y < -0.1
								total += 1
								if out:
									if bad < 6:
										print("CAMOUT at %s yaw %d pitch %d zoom %d frac %.2f cam %s d %.2f ceil %.2f" % [at, yaw, pitch, zoom, f, l.snapped(Vector3.ONE * 0.01), d, dg._ceil_y(Vector2(l.x, l.z), d)])
									bad += 1
									var key := "%s" % at.snapped(Vector2.ONE)
									worst[key] = int(worst.get(key, 0)) + 1
		print("CAMSWEEP %d of %d cameras outside the rock; spots %s" % [bad, total, worst])
	if args.has("dungeon") and args.has("cam-yaw") and _frame == 45 and World.dungeon:
		player.cam_yaw = deg_to_rad(float(args["cam-yaw"]))     # (going in turned the camera behind the hero)
	if args.has("hold-combat") and player and _frame > 40:
		player.stats.mark_combat()                    # test: stays in combat (leaving is refused)
	if args.has("dungeon") and _frame % 60 == 0 and World.dungeon:
		print("INSIDE z %.2f" % World.dungeon.to_local(player.global_position).z)
	if args.has("jump") and _frame == 30 and player.is_on_floor():
		player.velocity.y = Player.JUMP_VELOCITY      # test: a jump (screenshot it mid-air)
	if args.has("jump-test") and player:
		_jump_test()
	BushEyes.test = args.has("eyes")
	Birds.test = args.has("birds")          # (birds that fly often and never miss a chance)
	if args.has("birds-log") and player and _frame % 60 == 0:
		# How many birds there are about, drawn, how far off, which are in the picture.
		var fl := zones.zone_at(player.global_position).scatter.get_node_or_null("Birds") as Birds
		var eye := get_viewport().get_camera_3d()
		print("BIRDS here: none in this land" if fl == null else "BIRDS here: %d of %d (%d trees); drawn %d; m off (h: hidden, f: flying, *x,y: where in the picture, o: open to him): %s" % [fl._birds.size(), fl.count, fl.trees.size(),
			fl._birds.filter(func(b): return b.node.visible).size(), ", ".join(fl._birds.map(func(b): return "%s %.0f%s%s%s" % [b.node.kind, b.node.global_position.distance_to(player.global_position),
				"" if b.node.visible else "h", "f" if b.has("way") else "", ("*%d,%d" % [eye.unproject_position(b.node.global_position).x, eye.unproject_position(b.node.global_position).y] if eye.is_position_in_frustum(b.node.global_position) else "") + ("" if b.has("way") or fl._between(b.tree) > 0 or not Perches.seen_from(fl.trees[b.tree][0], fl.trees[b.tree][1][b.fits][b.perch], fl.to_local(player.global_position)) else "o")]))])
	if args.has("birds-test") and player:
		_birds_test()
	if args.has("birds-run") and player and _frame > 60:
		# Test: he stands (still), runs in wide rings (on), or runs and stops short once one is on its way (stop).
		var bs := zones.zone_at(player.global_position).scatter.get_node_or_null("Birds") as Birds if zones.zone_at(player.global_position) else null
		var stop: bool = args["birds-run"] == "still" or (args["birds-run"] == "stop" and bs and not bs._drops.is_empty())
		player.auto_forward = not stop
		player.rotation.y += 0.004
		if player.soiled and _frame % 20 == 0:
			player.clean_head()
	if args.has("soiled") and player and _frame == 30:
		player.soil(true)
	if args.has("birds-look") and player and _frame >= 45:
		# The hero before a bird sitting low, looking up at it.
		var bs := zones.zone_at(player.global_position).scatter.get_node("Birds") as Birds
		if _frame == 45 or _frame == 60:
			var low: Dictionary = {}
			for b: Dictionary in bs._birds:
				b.rest = 60.0
				if not b.has("way") and (low.is_empty() or b.node.position.y - bs.trees[b.tree][2].y < low.node.position.y - bs.trees[low.tree][2].y):
					low = b
			if _frame == 45 and String(args["birds-look"]).contains(":"):      # (--birds-look KIND:N: on the N-th perch of the nearest tree of that kind)
				var want := String(args["birds-look"]).split(":")
				var near := -1
				for i in bs.trees.size():
					if String(bs.trees[i][5].name).begins_with(want[0] + "_") and not (bs.trees[i][1][low.fits] as Array).is_empty() \
							and (near < 0 or bs.trees[i][2].distance_to(bs.to_local(player.global_position)) < bs.trees[near][2].distance_to(bs.to_local(player.global_position))):
						near = i
				bs._perch(low, near, int(want[1]) % (bs.trees[near][1][low.fits] as Array).size())
				low.node.rotation.y = bs._facing(low)
				low.rest = 60.0
				print("BIRD %s on %s, perch %d of %d" % [low.node.kind, want[0], low.perch, (bs.trees[near][1][low.fits] as Array).size()])
			set_meta("low", low.node if _frame == 45 else get_meta("low"))
			var n := get_meta("low") as Bird
			var out := (n.global_position - bs.position_of(bs.trees[low.tree][2])) if _frame == 45 else n.global_position - player.global_position
			if _frame == 45:
				var w := n.global_position + Vector3(out.x, 0, out.z).normalized() * 5.0
				w.y = World.height_at(w.x, w.z) + 0.2
				player.global_position = w
			var d := n.global_position - player.global_position
			player.rotation.y = atan2(-d.x, -d.z)
			player.cam_yaw = 0.0
			player.cam_pitch = atan2(d.y - 2.0, Vector2(d.x, d.z).length() + 1.5)
			if _frame == 60:
				var cam := Camera3D.new()        # (its own, past the hero)
				World.root.add_child(cam)
				cam.fov = 30.0
				cam.global_position = n.global_position - Vector3(d.x, 0, d.z).normalized() * 4.5 - Vector3(0, 1.2, 0)
				cam.look_at(n.global_position)
				cam.make_current()
			print("BIRDS look at a %s, %.1f m up, %.1f m off" % [n.kind, d.y, d.length()])
	if args.has("birds-show") and player and _frame >= 30:
		var kinds: Array = Array(String(args["birds-show"]).split(",")) if String(args["birds-show"]).split(",")[0] in Bird.KINDS else Bird.KINDS.keys()
		# Every kind beside each other in front of the hero: sitting, and flying (over them).
		if _frame == 30:
			var row := []
			for i in kinds.size() * 2:
				var n := Bird.new()
				World.root.add_child(n)
				n.setup(kinds[i % kinds.size()])
				var side := (i % kinds.size() - (kinds.size() - 1) * 0.5) * (0.75 if kinds.size() > 3 else 2.4)
				n.global_position = player.global_position + player.global_basis * Vector3(side, 1.1 if i < kinds.size() else 1.9, -2.2)
				n.rotation.y = player.rotation.y + 2.2
				row.append(n)
			set_meta("bird_row", row)
			if args.has("birds-close"):          # (a camera of its own on the last kind, sitting and flying)
				var cam := Camera3D.new()
				World.root.add_child(cam)
				cam.fov = 40.0
				var mid := (row[kinds.size() - 1] as Bird).global_position.lerp((row[-1] as Bird).global_position, 0.55) + Vector3(0, 0.1, 0)
				cam.global_position = mid + player.global_basis * (Vector3(-1.3, 0.3, 0.9) if String(args["birds-close"]) != "top" else Vector3(-0.6, 2.0, 1.4)) if String(args["birds-close"]) != "profile" else (row[0] as Bird).to_global(Vector3(-0.95, 0.5, -0.75))
				cam.look_at({"top": (row[-1] as Bird).global_position, "profile": (row[0] as Bird).to_global(Vector3(0, 0.33, -0.05))}.get(String(args["birds-close"]), mid))
				cam.make_current()
		for i in kinds.size() * 2:
			var n := get_meta("bird_row")[i] as Bird
			if i < kinds.size():
				n.idle(get_process_delta_time())
			else:
				n.fly(get_process_delta_time(), player.global_basis * Vector3(-3.0, 0.2, 5.0 - i), 0.0, 0.0)
	if args.has("keys") and _frame >= 40 and (_frame - 40) % 4 == 0:
		# Test: press keys one after another (--keys down,down,space; --keys k,alt+3).
		var list: PackedStringArray = String(args["keys"]).split(",")
		var i := (_frame - 40) / 4
		if i < list.size():
			# (Modifiers before the key: "shift+1", "alt+f2"; a letter or digit by itself.)
			var ev := InputEventKey.new()
			var parts := list[i].split("+")
			var key := parts[parts.size() - 1]
			ev.shift_pressed = "shift" in parts
			ev.ctrl_pressed = "ctrl" in parts
			ev.alt_pressed = "alt" in parts
			ev.keycode = {"up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "space": KEY_SPACE,
				"esc": KEY_ESCAPE}.get(key, OS.find_keycode_from_string(key.to_upper()) if key.length() <= 3 else KEY_NONE)
			ev.physical_keycode = ev.keycode
			ev.pressed = true
			Input.parse_input_event(ev)
	if args.has("kite") and player and World.dungeon and World.dungeon.plan.has("links"):
		_kite_test()
	if args.has("chase-from") and player:
		# Test: an enemy starts at X,Z (behind an obstacle) and chases the hero standing still;
		# prints when it arrives (pathfinding).
		if _frame == 60:
			var c: PackedStringArray = String(args["chase-from"]).split(",")
			var near: Enemy = null
			for e in World.enemies:
				if args.has("chase-kind") and e.kind != String(args["chase-kind"]):
					continue
				if near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
					near = e
			_chaser = near
			var at := Vector3(float(c[0]), 0, float(c[1]))
			if World.dungeon:
				at = World.dungeon.to_global(at)
			near.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
			near.home = near.global_position
			near.stats.slow_until = 0.0
			near.stats.stun_until = 0.0              # (--dungeon-calm stood them all still)
			near.engage()
			_chase_start = Time.get_ticks_msec() / 1000.0
		elif _chaser and _chase_start > 0.0 and _chaser.global_position.distance_to(player.global_position) < 3.0:
			print("CHASE reached in %.1f s" % (Time.get_ticks_msec() / 1000.0 - _chase_start))
			_chase_start = -1.0
		elif _chaser and _chase_start > 0.0 and _frame % 60 == 0:
			var lp := World.dungeon.to_local(_chaser.global_position) if World.dungeon else _chaser.global_position
			print("CHASE %s at %s, %.1f m to go, state %d" % [_chaser.kind, Vector2(lp.x, lp.z).snapped(Vector2.ONE * 0.1), _chaser.global_position.distance_to(player.global_position), _chaser.state])      # test
	if args.has("hill-chase") and player:
		# Test: on a slope near the start (25-35 degrees), the hero up the hill, the nearest enemy
		# below it chasing; prints distance and heights each second (enemies climbing hills).
		if _frame == 40:
			var best := Vector3.INF
			for r in range(20, 160, 4):
				for k in 24:
					var q := player.global_position + Vector3(cos(TAU * k / 24), 0, sin(TAU * k / 24)) * r
					var nrm := _ground_normal(q.x, q.z)
					if nrm.y > float(args.get("hill-min", 0.82)) and nrm.y < float(args.get("hill-max", 0.9)):
						best = q
						break
				if best != Vector3.INF:
					break
			if best == Vector3.INF:
				print("HILL none found")
			else:
				var n := _ground_normal(best.x, best.z)
				var downhill := Vector3(n.x, 0, n.z).normalized()
				var top := best - downhill * 7.0
				var low := best + downhill * 7.0
				if args.has("hill-charge"):
					var tmp := top
					top = low + downhill * 6.0          # the hero below, the enemy up the hill (charge)
					low = tmp
				player.global_position = Vector3(top.x, World.height_at(top.x, top.z) + 0.3, top.z)
				var near: Enemy = null
				for e in World.enemies:
					if near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
						near = e
				_chaser = near
				near.global_position = Vector3(low.x, World.height_at(low.x, low.z) + 0.3, low.z)
				near.home = near.global_position
				if args.has("hill-charge"):
					near.stats.stun_until = Combatant.now() + 1.0
					player.set_target(near)
					player.rotation.y = atan2(-(near.global_position.x - player.global_position.x), -(near.global_position.z - player.global_position.z))
				else:
					near.engage()
				print("HILL slope %.0f deg, hero %.1f m above the enemy" % [rad_to_deg(acos(n.y)), player.global_position.y - near.global_position.y])
		elif args.has("hill-charge") and _chaser and _frame == 45:
			print("HILL charge: ", player.ability_problem(player.ability_by_id("charge")))
			player.use_ability(player.slot_of("charge") + 1)
		elif _chaser and _frame > 40 and _frame % 25 == 0:
			print("HILL f%d dist %.1f enemy y %.2f hero y %.2f" % [_frame, _chaser.global_position.distance_to(player.global_position), _chaser.global_position.y, player.global_position.y])
	if args.has("strafe-at") and player and _frame >= int(args["strafe-at"]):
		# Test: Whirlwind (if on) ends, then the hero strafes left.
		if _frame == int(args["strafe-at"]):
			player._stop_whirl()
		Input.action_press("strafe_left")
	if args.has("cam-world-yaw") and player:
		player.cam_yaw = deg_to_rad(float(args["cam-world-yaw"])) - player.rotation.y     # test: the camera looks one way in the world, whichever way he faces
	if args.has("whirl-move") and player and _frame >= int(args.get("press-at", 100)):
		Input.action_press(String(args["whirl-move"]))      # test: moving while Whirlwind spins (e.g. strafe_left)
	if args.has("turn") and player:
		player.rotation.y += 0.05                   # test: turning on the spot
	if args.has("flee") and _frame == 200:
		_fighting = false                  # test: run away so the enemy evades (leash)
		var away := player.global_position + Vector3(70, 0, 0)
		player.global_position = Vector3(away.x, World.height_at(away.x, away.z) + 0.3, away.z)
	if args.has("click-enemy") and player and _frame == int(args.get("click-at", 200)):
		# Test: a left click on the nearest enemy's chest on screen; who is targeted after.
		var best: Enemy = null
		for e in World.enemies:
			if not e.stats.dead and e.visible and (best == null or e.global_position.distance_to(player.global_position) < best.global_position.distance_to(player.global_position)):
				best = e
		if best:
			var sp := player.camera.unproject_position(best.global_position + Vector3(0, 0.8, 0))
			for down in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = down
				ev.position = sp
				ev.global_position = sp
				Input.parse_input_event(ev)
			get_tree().create_timer(0.3).timeout.connect(func(): print("CLICK on %s at %s -> target %s" % [best.plate_name(), sp, player.target.plate_name() if player.target else "none"]))
	if args.has("drop") and player and _frame == 60:
		# Test: the hero lifted --drop m into the air (a fall).
		player.global_position.y += float(args.drop)
		player.velocity = Vector3.ZERO
	if args.has("pull-all") and player and _frame == 150:
		# Test: every enemy within 40 m comes for the hero.
		for e: Enemy in World.enemies:
			if is_instance_valid(e) and e.global_position.distance_to(player.global_position) < 40.0:
				e.engage()
	if args.has("chase-log") and player and _frame % 60 == 0:
		# Test: how far each chasing enemy is from the hero.
		var ds: Array = []
		for e: Enemy in World.enemies:
			if is_instance_valid(e) and e.state == Enemy.State.CHASE:
				ds.append("%s %.1f" % [e.kind, e.global_position.distance_to(player.global_position)])
		print("CHASE f%d: %s" % [_frame, ", ".join(ds)])
	if args.has("sprint-log") and player and _frame % (5 if args.has("fly-fine") else 30) == 0:
		print("SPRINT stamina %.2f sprinting %s hp %d/%d fly_y %.3f" % [player.stamina, player.sprinting, player.stats.hp, player.stats.max_hp, player.model.position.y])     # test
	if args.has("clicks"):
		# Test: left clicks at X,Y;X,Y;... one every 20 frames from frame 150; the loadout printed.
		var pts: PackedStringArray = String(args.clicks).split(";")
		var k := (_frame - 150) / 20
		if _frame >= 150 and (_frame - 150) % 20 == 0 and k < pts.size():
			var right := pts[k].begins_with("r")           # "rX,Y": a right click
			var xy := pts[k].trim_prefix("r").split(",")
			for down in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
				ev.pressed = down
				ev.position = Vector2(float(xy[0]), float(xy[1]))
				ev.global_position = ev.position
				get_viewport().push_input(ev)
			print("CLICK ", pts[k], " -> ", player.loadout, " bag ", player.bag.map(func(it): return "%s x%d" % [it.name, int(it.get("count", 1))]))
	if args.has("menu-click") and _frame == int(args["menu-click"]):
		# Test: a click at 30% of the music bar (the second volume bar).
		var bars := _menu.find_children("*", "Control", true, false).filter(func(c): return c.custom_minimum_size.x == GameMenu.BAR_W)
		if bars.size() >= 2:
			var r: Rect2 = bars[1].get_global_rect()
			print("MUSIC before ", GameMenu.load_volume("music"))
			for down in [true, false]:
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = down
				ev.position = r.position + r.size * Vector2(0.3, 0.5)
				ev.global_position = ev.position
				get_viewport().push_input(ev)
			print("MUSIC after ", GameMenu.load_volume("music"))
	if args.has("sink-at") and player and _frame == int(args["sink-at"]):
		player.global_position.y -= 20.0           # test: under the ground (an old save)
	if args.has("strikes") and player and not _lineup_e.is_empty():
		_strikes_test()
	if args.has("sink-at") and player and _frame == int(args["sink-at"]) + 30:
		print("SINK above ground: ", player.global_position.y >= World.height_at(player.global_position.x, player.global_position.z) - 0.1)
	if args.has("kill-at") and player and _frame == int(args["kill-at"]):
		# Test: the nearest enemy dies (death animations).
		var near: Enemy = null
		for e in World.enemies:
			if not e.stats.dead and (near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position)):
				near = e
		if near:
			near.stats.take_damage(near.stats.hp + 1, false, player.stats)
	if args.has("armor-lineup") and player and _frame == 30:
		# Test: the MakeHuman bodies in the four armour types (cloth, leather, mail, plate), men
		# on the left, women on the right.
		player.rotation.y += deg_to_rad(float(args.get("lineup-turn", 0.0)))     # (the sun in front of them)
		var steel := Color(0.52, 0.52, 0.51)
		var rings := Color(0.42, 0.41, 0.4)
		var hide := Color(0.36, 0.22, 0.12)
		var belt := Color(0.2, 0.12, 0.06)
		var robe := Color(0.2, 0.24, 0.38)
		var leather := {"gear/leather_legs": Color(0.25, 0.17, 0.1), "gear/leather_hands": hide.darkened(0.2), "gear/leather_feet": hide.darkened(0.25), "gear/belt": belt}
		var mail := {"gear/scale_chest": Color(0.58, 0.47, 0.3), "gear/mail_legs": rings, "gear/mail_hands": rings, "gear/mail_feet": Color(0.3, 0.2, 0.12), "gear/belt_outer": belt}
		var plate := {"gear/mail_chest": rings, "gear/mail_legs": rings, "gear/plate_shoulders": steel, "gear/plate_arms": steel,
			"gear/plate_legs": steel, "gear/plate_skirt": steel, "gear/plate_hands": steel, "gear/plate_feet": steel, "gear/belt_plate": belt}
		# Men only (no female heroes for now): cloth, a robe, leather, mail, plate.
		var sets := [
			{"gear/cloth_chest": Color(0.42, 0.18, 0.12), "trousers": Color(0.25, 0.2, 0.14), "shoes": Color(0.25, 0.15, 0.08), "gear/belt": belt},
			{"gear/cloth_robe": robe, "trousers": robe.darkened(0.15), "shoes": Color(0.25, 0.15, 0.08), "gear/belt": Color(0.55, 0.45, 0.2)}]
		for kind in [["leather", leather, hide], ["mail", mail, rings], ["plate", plate, steel]]:
			var d2: Dictionary = (kind[1] as Dictionary).duplicate()
			d2["gear/" + String(kind[0]) + "_chest"] = kind[2]
			sets.append(d2)
		if args.has("lineup-cuisses"):
			# Test: the plate legs without the skirt, beside the skirted (the last two).
			var d3: Dictionary = (sets[sets.size() - 1] as Dictionary).duplicate()
			d3.erase("gear/plate_skirt")
			d3["gear/plate_thighs"] = steel
			sets.append(d3)
		if args.has("lineup-helms"):
			# The plate helmets: great helm, barbute, kettle hat, conical with a nasal.
			sets = []
			for hv in ["plate_head", "plate_head_barbute", "plate_head_kettle", "plate_head_nasal", "plate_head_visor"]:
				var d3: Dictionary = plate.duplicate()
				d3["gear/plate_chest"] = steel
				d3["gear/" + hv] = steel
				sets.append(d3)
		elif args.has("lineup-heads"):
			# With headgear: a hood, a jelly bag cap, a leather mask, a mail coif, a helmet.
			var heads := [["gear/cloth_head", Color(0.42, 0.18, 0.12)], ["gear/cloth_cap", Color(0.55, 0.45, 0.2)],
				["gear/leather_head", hide.darkened(0.45)], ["gear/mail_head", rings], ["gear/plate_head", steel]]
			for k in sets.size():
				sets[k][heads[k][0]] = heads[k][1]
		if args.has("lineup-mail"):
			# Test: all in mail from head to foot: steel, bright, blackened, russet.
			sets = []
			for col: Color in [rings, Color(0.62, 0.62, 0.6), Color(0.13, 0.13, 0.14), Color(0.3, 0.17, 0.1)]:
				sets.append({"gear/mail_chest": col, "gear/mail_legs": col, "gear/mail_hands": col, "gear/mail_head": col,
					"gear/mail_feet": Color(0.3, 0.2, 0.12), "gear/belt_outer": belt})
		if args.has("lineup-looks"):
			# Test: five heroes in random found armour (cuts, dyes, patterns: Items.make), cloth,
			# leather, mail, plate and one more; --lineup-looks SEED.
			sets = []
			var lr := RandomNumberGenerator.new()
			lr.seed = int(args["lineup-looks"]) if str(args["lineup-looks"]).is_valid_int() else 1
			var lk := ["cloth", "leather", "mail", "plate", ["cloth", "leather", "mail", "plate"][lr.randi() % 4]]
			# --lineup-kind K: all of armour type K, each cut in turn (Items.CHEST_STYLES).
			var only := String(args.get("lineup-kind", ""))
			var n := 5
			if only != "":
				lk = []
				for k in 5:
					lk.append(only)
			for k in n:
				var kit := {}
				for slot in ["head", "chest", "legs", "hands", "feet"]:
					kit[slot] = Items.make(slot, 12, "epic" if lr.randf() < 0.5 else "rare", "", lr, false, lk[k])
				if only != "":
					var styles: Array = Items.CHEST_STYLES[only]
					Items.restyle(kit.chest, String(styles[k % styles.size()][0]))
					if kit.chest.style == "brigandine":
						kit.chest["pattern"] = "studded"
				print("LOOK %d %s" % [k, ", ".join(kit.values().map(func(it): return "%s [%s %s %s]" % [it.name, it.get("style", ""), it.get("dye", ""), it.get("pattern", "")]))])
				sets.append(Player.mh_dress("warrior", kit))
		var classes := args.has("lineup-class")
		var eyes: Array = []                     # (the classes' eyes)
		if classes:
			# The nine classes in their starting gear and their class headgear (Items.CLASS_HEADS);
			# --lineup-class N: from the Nth class on (five at a time fit the view).
			sets = []
			var names: Array = Player.CLASSES.keys()
			var from := int(args["lineup-class"]) if str(args["lineup-class"]).is_valid_int() else 0
			for cls: String in names.slice(from, from + 5):
				var kit := Items.starter_kit(cls)
				if not args.has("lineup-bare"):          # (--lineup-bare: no headgear, the hair and beard seen)
					kit["head"] = {"name": "x", "slot": "head", "kind": Items.CLASS_ARMOR[cls], "class": cls, "ilvl": 1, "rarity": "common", "stats": {}}
				if args.has("lineup-dyed"):
					# Test: the class headgear dyed (the --lineup-dyed'th dye of its palette).
					var ds := Items.dyes_for(Items.dye_kind(kit.head))
					Items.dye(kit.head, String(ds[int(args["lineup-dyed"]) % ds.size()]))
				sets.append(Player.mh_dress(cls, kit))
				eyes.append(Player.eyes_of(cls))
		var fwd := -player.global_basis.z
		var right := player.global_basis.x
		for i in sets.size():
			var h := Humanoid.new()
			add_child(h)
			var d: Dictionary = (sets[i] as Dictionary).duplicate()
			if not classes:
				d["hair"] = Color(0.2, 0.12, 0.07)
			var lk := {"mh": "male", "dress": d}
			if i < eyes.size():
				lk.merge(eyes[i])
			h.build(lk)
			var p := player.global_position + fwd * float(args.get("townsfolk-dist", 3.0)) + right * (i - (sets.size() - 1) / 2.0) * 0.85
			h.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
			h.rotation.y = player.rotation.y + PI + 0.25
			h.anim.set_move("walk" if args.has("lineup-walk") else "idle")
		player.visible = false
	if args.has("townsfolk") and player and _frame == 30:
		# Test: six townsfolk (MakeHuman bodies) in a row before the hero, every other walking.
		var rng := RandomNumberGenerator.new()
		rng.seed = int(args.get("townsfolk-seed", 3)) if str(args.get("townsfolk-seed", "")).is_valid_int() else 3
		var fwd := -player.global_basis.z
		var right := player.global_basis.x
		for i in 6:
			var h := Humanoid.new()
			add_child(h)
			var lk := Villager.townsfolk_look(rng)
			lk.mh = "male" if i % 2 == 0 else "female"
			h.build(lk)
			var p := player.global_position + fwd * float(args.get("townsfolk-dist", 4.0)) + right * (i - 2.5) * 0.9
			h.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
			h.rotation.y = player.rotation.y + PI + float(args.get("townsfolk-turn", 0.35))
			h.anim.set_move("walk" if i >= 3 else "idle")
		player.visible = false
	if args.has("models") and player and _frame == 30:
		# Test: glb files (any path, comma separated) side by side in front of the hero, e.g. a
		# model and its reduced version (tools/pipeline/reduce.py).
		var paths: PackedStringArray = String(args.models).split(",")
		var fwd := -player.global_basis.z
		var right := player.global_basis.x
		var gap := float(args.get("models-gap", 2.5))
		for i in paths.size():
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(paths[i], st) != OK:
				continue
			var n: Node3D = doc.generate_scene(st)
			add_child(n)
			var p := player.global_position + fwd * float(args.get("models-dist", 4.0)) + right * (i - (paths.size() - 1) / 2.0) * gap
			n.global_position = Vector3(p.x, World.height_at(p.x, p.z), p.z)
			n.rotation.y = player.rotation.y + deg_to_rad(float(args.get("models-yaw", 200.0)))
		player.model.visible = false
	if args.has("off") and _frame >= 5 and _frame % 30 == 5:
		_effects_off(String(args.off).split(","))
	if args.has("scale3d") and _frame == 5:
		get_viewport().scaling_3d_scale = float(args.scale3d)    # test: 3D resolution scale
	if args.has("aa") and _frame == 5:
		_anti_alias(String(args.aa))
	if args.has("aa-test") and player and _frame == 90:
		_aa_test()
	if args.has("lod") and _frame == 5:
		get_viewport().mesh_lod_threshold = float(args.lod)      # test: coarser LODs (default 1)
	if args.has("perf") and _frame == int(args.perf):
		# Test: what one frame costs (rendering monitors).
		print("PERF fps %d  triangles %d  draw calls %d  objects %d  video mem %d MB" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	if args.has("quest-one-done") and player and _frame == 60 and not player.quests.active.is_empty():
		player.quests.active[0].have = player.quests.active[0].need     # test: one quest done
		player.quests_changed.emit()
	if args.has("hover") and _frame >= int(args.get("hover-at", 200)):
		# Test: the mouse resting at X,Y (screen pixels): tooltips.
		var hp: PackedStringArray = String(args.hover).split(",")
		var mm := InputEventMouseMotion.new()
		mm.position = Vector2(float(hp[0]), float(hp[1]))
		mm.global_position = mm.position
		get_viewport().warp_mouse(mm.position)
		get_viewport().push_input(mm)
	if args.has("web-test") and player and _frame == 60:
		# Test: a web shot at the hero from 9 m ahead-left, the root's web on landing.
		var from := player.global_position - player.global_basis.z * 9.0 + player.global_basis.x * 3.0 + Vector3(0, 0.5, 0)
		SpellFx.web_shot(from, player, func() -> void:
			player.stats.root_until = Combatant.now() + 3.0
			SpellFx.bind_feet(player, 3.0, "web"))
	if args.has("gate-view") and player and _frame == 40:
		# Test: the hero 9 m outside the start village's first gate, looking in.
		var hz: Zone = zones.zone_at(player.global_position)
		var pal: Palisade = hz.settlement.get_node_or_null("Palisade") if hz and hz.settlement else null
		if pal and not pal.gates().is_empty():
			var g: Dictionary = pal.gates()[mini(int(args.get("gate-view", 0)) if str(args["gate-view"]).is_valid_int() else 0, pal.gates().size() - 1)]
			var out: Vector3 = g.out
			var at: Vector3 = hz.position + out * (Palisade.RADIUS + 9.0)
			player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
			player.rotation.y = atan2(out.x, out.z)
	if args.has("near-log") and player and _frame in [2, 30, 200]:
		# Test: the enemies within 25 m of the hero, how high over the ground they stand.
		for e in World.enemies:
			var d := e.global_position.distance_to(player.global_position)
			if d < 25.0:
				print("NEAR f%d %s at %s, %.1f m, %.2f over the ground, state %d" % [_frame, e.kind, e.global_position.snapped(Vector3.ONE * 0.1), d, e.global_position.y - World.height_at(e.global_position.x, e.global_position.z), e.state])
		for e in World.enemies:
			var under := e.global_position.y - World.height_at(e.global_position.x, e.global_position.z)
			if under < -1.0:
				print("UNDERGROUND f%d %s at %s, %.1f under, home %s" % [_frame, e.kind, e.global_position.snapped(Vector3.ONE * 0.1), -under, e.home.snapped(Vector3.ONE * 0.1)])
	if args.has("arc-test") and player and _frame % 20 == 0:
		# Test: the Storm Orb's lightning from the hero's weapon to 6 m ahead, every 20 frames.
		SpellFx.lightning_arc(player._weapon_tip(), player.global_position - player.global_basis.z * 6.0 + Vector3(0, 1.0, 0))
	if args.has("gamble-test") and player and _frame == 60:
		# Test: five gambles on a weapon base (money given, the gambler near).
		player.money = 10000000
		player.gambler_until = 1e9
		player.gambler_name = "Test"
		var grng := RandomNumberGenerator.new()
		for i in (12 if args.has("gamble-heads") else 5):
			var base := Items.gamble_base("head" if args.has("gamble-heads") else "main", player.stats.level, player.cls, grng)
			player.gamble(base)
			var it: Dictionary = player.bag[player.bag.size() - 1]
			print("GAMBLE %s (%s) for %s -> %s, %s, %s" % [base.name, base.kind, Items.money_text(Items.gamble_price(base)), it.name, it.rarity, it.stats])
	if args.has("sight-log") and player and _frame == 60:
		# Test: which enemies within 30 m the hero has a clear line to (spells need one).
		for off in [Vector3(25, 0, 0), Vector3(-25, 0, 0), Vector3(0, 0, 25), Vector3(0, 0, -25)]:
			var probe := Node3D.new()
			World.root.add_child(probe)
			probe.global_position = player.global_position + off
			var lp := World.dungeon.to_local(probe.global_position) if World.dungeon else Vector3.ZERO
			print("SIGHT probe %s: %s (in rock: %s)" % [off, "clear" if player.in_sight(player.global_position, probe) else "blocked", World.dungeon.sdf(Vector2(lp.x, lp.z)) > 0.0 if World.dungeon else false])
			probe.queue_free()
		for e in World.enemies:
			var d := e.global_position.distance_to(player.global_position)
			if d < 200.0 and not e.stats.dead:
				print("SIGHT %s %.1f m: %s" % [e.kind, d, "clear" if player.in_sight(player.global_position, e) else "blocked"])
	if args.has("boulder-test") and player:
		# Test: the hero 4 m from the nearest boulder of the start zone, walking into it; does it
		# stop him, and does it block the line of sight to a point behind it?
		var bz: Zone = zones.zone_at(player.global_position)
		if _frame == 40 and bz and bz.scatter:
			var best := Vector3.INF
			for key in bz.scatter._placed.get("boulder", {}):
				for it: Array in bz.scatter._placed.boulder[key]:
					var o: Vector3 = (it[0] as Transform3D).origin + bz.position
					if float(it[1]) > 1.8 and (best == Vector3.INF or o.length() < best.length()):
						best = o
			_boulder = best
			var at := best + Vector3(4.0, 0, 0)
			player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
			player.rotation.y = PI / 2          # facing -X, toward it
			player.auto_forward = true
			var probe := Node3D.new()
			World.root.add_child(probe)
			probe.global_position = best - Vector3(3.0, 0, 0)
			probe.global_position.y = World.height_at(probe.global_position.x, probe.global_position.z)
			print("BOULDER at %s; sight through it: %s" % [best.snapped(Vector3.ONE * 0.1), "clear" if player.in_sight(player.global_position, probe) else "blocked"])
		if _frame == 160 and _boulder != Vector3.INF:
			print("BOULDER hero now %.2f m from its middle (started 4 m off)" % Vector2(player.global_position.x - _boulder.x, player.global_position.z - _boulder.z).length())
	if args.has("chest-report") and player and _frame == 30:
		# Test: every chest of the start zone, the nearest monster to it.
		var cz: Zone = zones.zone_at(player.global_position)
		for ch in cz.chests:
			var near := INF
			for e in cz.enemies:
				near = minf(near, Vector2(e.global_position.x - ch.global_position.x, e.global_position.z - ch.global_position.z).length())
			print("CHEST at %s: nearest monster %.1f m" % [ch.global_position.snapped(Vector3.ONE), near])
	if args.has("grave-test") and player and _frame == 40:
		# Test: a gravestone of the start zone's graveyard: across it the line of sight is clear,
		# walking into it is blocked (its collider on Terrain.LOW_LAYER).
		var gz: Zone = zones.zone_at(player.global_position)
		for gy in gz.find_children("*", "Graveyard", true, false):
			for body: StaticBody3D in gy.find_children("*", "StaticBody3D", true, false):
				if body.collision_layer != Terrain.LOW_LAYER or body.get_child_count() != 1:
					continue
				var c := body.global_position
				var a3 := c + Vector3(-3, 0.4, 0)
				var b3 := c + Vector3(3, 0.4, 0)
				var sp := get_world_3d().direct_space_state
				var sight := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a3, b3, 1)).is_empty()
				var walk := not sp.intersect_ray(PhysicsRayQueryParameters3D.create(a3, b3, player.collision_mask)).is_empty()
				print("GRAVE at %s: sight across it %s, blocks walking %s" % [c.snapped(Vector3.ONE * 0.1), "clear" if sight else "blocked", walk])
				return
	if args.has("rock-test") and player and _frame == 200:
		_rock_test()
	if args.has("patrol-log") and player and _frame < 5:
		player.stealthed = true                           # test: unnoticed, the patrols go on
	if args.has("patrol-log") and player and World.dungeon and _frame % 120 == 0:
		# Test: the dungeon's patrols, where each is and how far from the nearest boss.
		for e in World.dungeon.enemies:
			if not e.patrol.is_empty():
				var nb := INF
				for b in World.dungeon.bosses:
					if b:
						nb = minf(nb, b.global_position.distance_to(e.global_position))
				var lp := World.dungeon.to_local(e.global_position)
				print("PATROL f%d %s state %d parked %s stunned %s at %s, %.1f m from the boss, leg %d, %.1f m from its goal" % [_frame, e.kind, e.state, e._parked, e.stats.stunned(), Vector2(lp.x, lp.z).snapped(Vector2.ONE), nb, e._patrol_i, (e.patrol[e._patrol_i] as Vector3).distance_to(e.global_position)])
	if args.has("chest-flip") and player:
		# Test: a chest 3 m in front of the hero, its front toward him, opened at --chest-flip F
		# (closed and open look the same way: Chest._show).
		if _frame == 40:
			_flip_chest = Chest.new()
			_flip_chest.setup("test:flip", 1, World.zones.zone_at(player.global_position).terrain)
			add_child(_flip_chest)
			var fwd := -get_viewport().get_camera_3d().global_basis.z
			fwd = Vector3(fwd.x, 0, fwd.z).normalized()
			var at := player.global_position + fwd * 5.0
			_flip_chest.global_position = Vector3(at.x, World.height_at(at.x, at.z), at.z)
			_flip_chest.rotation.y = atan2(-fwd.x, -fwd.z)
		if _flip_chest and _frame == int(args["chest-flip"]):
			_flip_chest.opened = true
			_flip_chest._show()
	if args.has("cc-test") and player and _frame == int(args.get("cc-at", 60)) + 20:
		print("CC after %s: stunned %s" % [args.get("press-id", "nothing"), player.stats.stunned()])
	if args.has("cc-drag") and player and _frame - int(args.get("cc-at", 60)) in [-20, -10, 20, 30, 40, 150, 160]:
		# Test (--cc-test NAME --cc-drag): the right button pressed 20 frames before the stun and held,
		# dragged before, twice during and once after it; the potion key and camp during it ("CCDRAG").
		var step := _frame - int(args.get("cc-at", 60))
		if step == -20:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_RIGHT
			mb.pressed = true
			player._unhandled_input(mb)
		elif step == 40:
			player.use_potion()
			player.toggle_camp()
		elif step != 150:
			var mm := InputEventMouseMotion.new()
			mm.relative = Vector2(100, 0)
			player._unhandled_input(mm)
		print("CCDRAG f%+d stunned %s: he faces %.1f, the camera %.1f; potion ready %s, camp %s" % [step, player.stats.stunned(), rad_to_deg(player.rotation.y),
			rad_to_deg(player.rotation.y + player.cam_yaw), player.potion_ready <= Combatant.now(), player.camp != null])
	if args.has("cc-test") and player and _frame == int(args.get("cc-at", 60)):
		player.stats.stun(4.0, String(args["cc-test"]))      # test: the warning over the hero's head
	if args.has("lineup-kill") and _frame == int(args["lineup-kill"]):
		for e in _lineup_e:
			e.stats.stun_until = 0.0
			e.stats.take_damage(e.stats.hp, false, player.stats)      # test: they die (spirits fall to pieces)
	if args.has("aggro-sweep") and player and World.dungeon and _frame >= 60 and _frame % 25 == 0:
		# Test: the hero stepping from cell to cell of the dungeon's first rows (every 25 frames):
		# how many monsters are after him by the end.
		var nodes: Array = World.dungeon.plan.get("nodes", [])
		var k := (_frame - 60) / 25
		if k < mini(nodes.size(), int(args.get("aggro-cells", 8))):
			var q: Vector2 = nodes[k]
			player.global_position = World.dungeon.to_global(Vector3(q.x, 0.3, q.y))
			player.stats.hp = player.stats.max_hp
		else:
			var n := World.dungeon.enemies.filter(func(e): return is_instance_valid(e) and e.state == Enemy.State.CHASE and e.controller == null).size()
			print("AGGRO after %d cells: %d of %d monsters after the hero" % [k, n, World.dungeon.enemies.size()])
			var off_floor := World.dungeon.enemies.filter(func(e): return is_instance_valid(e) and not e.stats.dead and absf(e.global_position.y - World.dungeon.floor_at(e.global_position.x, e.global_position.z)) > 0.15)
			print("FLOOR %d monsters more than 15 cm off the floor" % off_floor.size())
			get_tree().quit()
	if args.has("maze-chase") and player and World.dungeon:
		# Test: a monster of the maze set chasing the hero from a few cells off; how close it gets.
		if _frame == 60:
			var far: Enemy = null
			for e in World.dungeon.enemies:
				if e.rank != "boss" and not e.data.get("statue", false) and (far == null or e.global_position.distance_to(player.global_position) > far.global_position.distance_to(player.global_position)):
					far = e
			_maze_chaser = far
			if far:
				far.engage()
				print("CHASE start %s %.1f m off (path), open line %s" % [far.kind, far.global_position.distance_to(player.global_position), World.dungeon.open_between(far.global_position, player.global_position)])
				var hl := World.dungeon.to_local(player.global_position)
				print("CHASE hero's cell %d" % World.dungeon._near_cell(Vector2(hl.x, hl.z)))
		if _maze_chaser and _frame % 40 == 0 and _frame > 600:
			player.stats.hp = player.stats.max_hp
			var mc := _maze_chaser as Enemy
			var rq := PhysicsRayQueryParameters3D.create(mc.global_position + Vector3(0, 0.6, 0), player.global_position + Vector3(0, 0.6, 0), 1, [mc.get_rid()])
			var rh := get_world_3d().direct_space_state.intersect_ray(rq)
			if not rh.is_empty():
				var hl2 := World.dungeon.to_local(rh.position)
				print("CHASE blocked by %s at %s" % [rh.collider.name, Vector2(hl2.x, hl2.z).snapped(Vector2.ONE * 0.1)])
			var ml := World.dungeon.to_local(mc.global_position)
			var pl2 := World.dungeon.to_local(player.global_position)
			var samples := []
			for k in 9:
				var q2 := Vector2(ml.x, ml.z).lerp(Vector2(pl2.x, pl2.z), k / 8.0)
				samples.append(snappedf(World.dungeon.sdf(q2), 0.1))
			print("CHASE open2 %s way %s sdf along %s links %s" % [World.dungeon._open2(Vector2(ml.x, ml.z), Vector2(pl2.x, pl2.z), 0.7), World.dungeon.to_local(World.dungeon.way_to(mc.global_position, player.global_position)), samples, World.dungeon.plan.has("links")])
			var wl := World.dungeon.to_local(mc._way)
			print("CHASE f%d state %d patrol %s %.1f m off, at %s heading %s, cell %d" % [_frame, mc.state, mc.patrol.size(), mc.global_position.distance_to(player.global_position), Vector2(ml.x, ml.z).snapped(Vector2.ONE * 0.1), Vector2(wl.x, wl.z).snapped(Vector2.ONE * 0.1), World.dungeon._near_cell(Vector2(ml.x, ml.z))])
	if args.has("pyramid-walk") and player:
		# Test: the hero 25 m from the first group's small pyramid (16 m), walking straight at its
		# middle: where he stops.
		var pz: Zone = zones.zone_at(player.global_position)
		if not pz.landmarks.is_empty():
			var c: Vector3 = pz.landmarks[0]
			var yaw := atan2(-c.x, -c.z)
			var fwd := Vector3(sin(yaw), 0, cos(yaw))
			var side := Vector3(fwd.z, 0, -fwd.x)
			var sp := pz.position + c + side * 31.0 - fwd * 6.0
			if _frame == 40:
				var at := sp + side * 25.0
				player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
				player.rotation.y = atan2(side.x, side.z)       # facing -side: toward it
				player.auto_forward = true
			if _frame == 360:
				print("PYRAMID hero stopped %.1f m from the small pyramid's middle" % Vector2(player.global_position.x - sp.x, player.global_position.z - sp.z).length())
	if args.has("guard-test") and player and _frame == 60:
		# Test: the hero just inside the start village's first gate, a monster chasing it from
		# 14 m outside: the gate guards go for it.
		var gz: Zone = zones.zone_at(player.global_position)
		var gp: Palisade = gz.settlement.get_node_or_null("Palisade") if gz and gz.settlement else null
		if gp and not gp.gates().is_empty():
			var g: Dictionary = gp.gates()[0]
			var out: Vector3 = g.out
			var at: Vector3 = gz.position + out * (Palisade.RADIUS - 6.0)
			player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
			player.rotation.y = atan2(out.x, out.z) + PI
			var near: Enemy = null
			for e in World.enemies:
				if not e.stats.dead and (near == null or e.global_position.distance_to(at) < near.global_position.distance_to(at)):
					near = e
			if near:
				var m: Vector3 = gz.position + out * (Palisade.RADIUS + 14.0)
				near.global_position = Vector3(m.x, World.height_at(m.x, m.z) + 0.5, m.z)
				near.home = near.global_position
				near.engage()
				print("GUARD-TEST ", near.kind, " hp ", near.stats.hp)
				_guard_test_e = near
	if args.has("guard-test") and is_instance_valid(_guard_test_e) and _frame > 60 and _frame % (5 if args.has("fly-fine") else 30) == 0:
		var ge: Enemy = _guard_test_e
		print("GUARD f%d %s hp %d dead %s fighting guard %s, %.1f m from the hero, hero hp %d" % [_frame, ge.kind, ge.stats.hp, ge.stats.dead, ge.guard_foe != null, ge.global_position.distance_to(player.global_position), player.stats.hp])
	if args.has("to-lava") and player:
		# Test: the hero at the start zone's lava lake's edge; health every half second.
		var lz: Zone = zones.zone_at(player.global_position)
		if _frame == 40 and lz and lz.terrain.volcano.has("lake"):
			var lk: Dictionary = lz.terrain.volcano.lake
			var at: Vector2 = lk.center + Vector2(float(lk.radius) - 0.5, 0)
			player.global_position = lz.position + Vector3(at.x, lz.terrain.height_at(at.x, at.y) + 0.3, at.y)
		if _frame > 40 and _frame % (5 if args.has("fly-fine") else 30) == 0:
			print("LAVA hp %d/%d dead %s" % [player.stats.hp, player.stats.max_hp, player.stats.dead])
	if args.has("look-volcano") and player and _frame == 25:
		# Test: a camera 380 m from the start zone's volcano, a little above, looking at it.
		var vz: Zone = zones.zone_at(player.global_position)
		var feat_c := Vector2.INF
		if vz and not vz.terrain.volcano.is_empty():
			feat_c = vz.terrain.volcano.center
		elif vz and not vz.terrain.rivers.is_empty():
			var rp: PackedVector2Array = vz.terrain.rivers[0].pts
			feat_c = rp[rp.size() / 2]                  # (also: the middle of a river or a ridge)
		elif vz and not vz.terrain.ridges.is_empty():
			var gp: PackedVector2Array = vz.terrain.ridges[0].pts
			feat_c = gp[gp.size() / 2]
		if feat_c != Vector2.INF:
			var vc: Vector2 = feat_c
			var dir := (Vector2.ZERO - vc).normalized().rotated(deg_to_rad(float(args.get("look-rot", 0.0))))
			var at := vc + dir * float(args.get("look-dist", 380.0))
			var vcam := Camera3D.new()
			vcam.far = 4000.0
			add_child(vcam)
			vcam.global_position = vz.position + Vector3(at.x, vz.terrain.height_at(at.x, at.y) + float(args.get("look-up", 40.0)), at.y)
			vcam.look_at(vz.position + Vector3(vc.x, vz.terrain.height_at(vc.x, vc.y) + 40.0, vc.y))
			vcam.current = true
			World.set_view(1500.0, 1500.0)
			for we in find_children("*", "WorldEnvironment", true, false):
				(we as WorldEnvironment).environment.fog_enabled = false
	if args.has("town-tour") and player and _frame >= 40 and (_frame - 40) % 12 == 0:
		# Test: a camera going round the zone's town houses (the inn first), a new one every 12
		# frames (with --frame 50 --burst N --burst-step 12: one picture each).
		var tz: Zone = zones.zone_at(player.global_position)
		var hs := tz.find_children("*", "Node3D", true, false).filter(func(h): return (TownHouse.is_one(h.scene_file_path) or "/smithy/" in h.scene_file_path) and (not args.has("tour-only") or String(args["tour-only"]).split(",").has(TownHouse.key_of(h.scene_file_path))))
		var i := (_frame - 40) / 12 + int(args.get("tour-from", 0))
		if i < hs.size():
			var h: Node3D = hs[i]
			var key := TownHouse.key_of(h.scene_file_path)
			var cam := get_node_or_null("TourCam") as Camera3D
			if cam == null:
				cam = Camera3D.new()
				cam.name = "TourCam"
				cam.fov = 60.0
				add_child(cam)
				for cl in get_tree().root.find_children("*", "CanvasLayer", true, false):
					cl.visible = false
			var d := float(args.get("tour-dist", 1.0)) * (6.0 + (TownHouse.size_of(h.scene_file_path) if TownHouse.is_one(h.scene_file_path) else 7.0) * 1.05)
			var a := deg_to_rad(float(args.get("tour-yaw", 28.0)) * (1 if i % 2 == 0 else -1))
			cam.global_position = h.global_transform * Vector3(sin(a) * d, float(args.get("tour-h", 3.2)), cos(a) * d)
			cam.global_position.y = maxf(cam.global_position.y, World.height_at(cam.global_position.x, cam.global_position.z) + 1.7)
			cam.look_at(h.global_position + Vector3(0, float(args.get("tour-look", 3.4)), 0))
			cam.current = true
			print("TOUR %d %s at %s" % [i, key, h.global_position.snapped(Vector3.ONE * 0.1)])
	if args.has("town-aerial") and player and _frame == 20:
		# Test: straight down on the start zone's town (the plaza, the roads, the houses).
		var tz: Zone = zones.zone_at(player.global_position)
		var tcam := Camera3D.new()
		tcam.projection = Camera3D.PROJECTION_ORTHOGONAL
		tcam.size = float(args.get("aerial-size", 95.0))
		tcam.far = 500.0
		add_child(tcam)
		tcam.global_position = tz.position + Vector3(0, 200, 0)
		tcam.rotation_degrees = Vector3(-90, 0, 0)
		var we := get_tree().root.find_children("*", "WorldEnvironment", true, false)
		if not we.is_empty() and (we[0] as WorldEnvironment).environment:
			var env := (we[0] as WorldEnvironment).environment.duplicate() as Environment
			env.fog_enabled = false
			env.volumetric_fog_enabled = false
			tcam.environment = env                  # (from 200 m up the fog hid the town)
		tcam.make_current()
	if args.has("overview") and player and _frame == 20:
		# Test: a camera high over the hero's zone looking down (the whole zone's landscape).
		var oz: Zone = zones.zone_at(player.global_position)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = float(args.get("overview-size", 1150.0))
		cam.far = 3000.0
		add_child(cam)
		cam.global_position = oz.position + Vector3(0, 900, 300)
		cam.look_at(oz.position, Vector3.FORWARD)
		cam.rotation_degrees.x = -70.0
		var oc := oz.position
		if args.has("overview-volcano") and not oz.terrain.volcano.is_empty():
			oc += Vector3(oz.terrain.volcano.center.x, 0, oz.terrain.volcano.center.y)     # test: centered on the volcano
		if args.has("overview-river") and not oz.terrain.rivers.is_empty():
			var rp: PackedVector2Array = oz.terrain.rivers[0].pts
			var at := rp[maxi(rp.size() - int(args.get("overview-back", 8)), 0)]
			oc += Vector3(at.x, 0, at.y)     # test: centered near the river's mouth (--overview-back points up it)
		cam.global_position = oc + Vector3(0, 900, 900.0 / tan(deg_to_rad(70.0)))
		cam.current = true
		World.set_view(4000.0, 4000.0)
		var env := get_viewport().world_3d.environment if get_viewport().world_3d else null
		for we in find_children("*", "WorldEnvironment", true, false):
			env = (we as WorldEnvironment).environment
		if env:
			env.fog_enabled = false
			env.volumetric_fog_enabled = false
	if args.has("wall-test") and player and _frame == 40:
		# Test: the hero 5 m inside the start village's wall, between two gates, walking out at it.
		var wz: Zone = zones.zone_at(player.global_position)
		var wp: Palisade = wz.settlement.get_node_or_null("Palisade") if wz and wz.settlement else null
		if wp and wp.gates().size() >= 1:
			var ga: float = float(wp.gates()[0].yaw) + (float(args["wall-test"]) if str(args["wall-test"]).is_valid_float() else 0.6)
			var out := Vector3(sin(ga), 0, cos(ga))
			var at: Vector3 = wz.position + out * (Palisade.RADIUS - 5.0)
			player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
			player.rotation.y = atan2(out.x, out.z) + PI
			player.auto_forward = true
			_wall_zone = wz
	if args.has("to-border") and player and _frame % 60 == 0:
		var bz: Zone = zones.zone_at(player.global_position)
		print("BORDER z=%.1f (local %.1f) y=%.1f" % [player.global_position.z, player.global_position.z - (bz.position.z if bz else 0.0), player.global_position.y])
	if args.has("wall-test") and _wall_zone and _frame % 60 == 0:
		print("WALL r=%.1f" % Vector2(player.global_position.x - _wall_zone.position.x, player.global_position.z - _wall_zone.position.z).length())
	if args.has("outfits") and player and _frame == 60:
		# Test: outfits (characters/<name>) side by side in front of the hero.
		var names: PackedStringArray = String(args.outfits).split(",")
		for i in names.size():
			var h := Humanoid.new()
			add_child(h)
			h.build({"outfit": "res://assets/characters/%s/%s" % [names[i], names[i]], "pick": [1, 1, 1, 1, 1]})
			var q := player.global_position - player.global_basis.z * 4.0 + player.global_basis.x * (i - (names.size() - 1) / 2.0) * 1.1
			h.global_position = Vector3(q.x, World.height_at(q.x, q.z), q.z)
			h.rotation.y = player.rotation.y + PI
		player.model.visible = false
	if args.has("sheep-test") and player and _frame == 60:
		# Test: two sheep (Polymorph's) in front of the hero, one walking.
		for i in 2:
			var sh := Sheep.new()
			add_child(sh)
			var q := player.global_position - player.global_basis.z * 3.0 + player.global_basis.x * (i - 0.5) * 1.6
			sh.global_position = Vector3(q.x, World.height_at(q.x, q.z), q.z)
			sh.rotation.y = player.rotation.y + PI * (0.65 + 0.5 * i)
			sh.walking = i == 1
		player.model.visible = false
	if args.has("plate-log") and _frame % 30 == 0:
		# Test: the nameplates shown and how far each is raised to keep clear of the others.
		var pl := []
		for e in World.enemies:
			if e.nameplate and e.nameplate.visible:
				pl.append("%s %.2f" % [e.kind, e._plate_lift])
		print("PLATES f%d %s" % [_frame, pl])
	if args.has("walk-at") and player and _frame == int(args["walk-at"]):
		player.auto_forward = true                   # test: he sets off from standing (the beast's delay)
	if args.has("pet-rage") and player and is_instance_valid(player.pet) and _frame == int(args["pet-rage"]):
		# Test: the beast's enrage at this frame (Beast Master's proc), its look.
		player.pet._rage_fx_on()
		player.pet.stats.add_buff("beast_enrage", float(args.get("rage-time", 12.0)), {"damage": 2.0, "attack_speed": 1.5})
		print("PET RAGE f%d scale %s" % [_frame, player.pet._model.scale])
	if args.has("heel-log") and player and is_instance_valid(player.pet) and _frame % 15 == 0:
		# Test: the beast at heel: how far from him, its speed and his, which side.
		var pv: Vector3 = player.pet.velocity
		var rel := player.global_basis.inverse() * (player.pet.global_position - player.global_position)
		print("HEEL f%d dist %.2f side %.2f back %.2f pet %.2f hero %.2f" % [_frame, rel.length(), rel.x, rel.z, Vector2(pv.x, pv.z).length(), Vector2(player.velocity.x, player.velocity.z).length()])
	if args.has("ward-test") and World.dungeon and player and _frame in [150, 170, 190, 210]:
		# Test: the Necropolis's bosses struck one by one (the king last); the king's ward and health.
		var ki: int = World.dungeon.king_index()
		var order: Array = range(World.dungeon.bosses.size()).filter(func(i): return i != ki) + [ki]
		var step: int = [150, 170, 190, 210].find(_frame)
		if step < order.size() and World.dungeon.bosses[order[step]] != null:
			var b: Enemy = World.dungeon.bosses[order[step]]
			var king: Enemy = World.dungeon.bosses[ki]
			var before := king.stats.hp
			king.stats.take_damage(100, false, player.stats)
			print("WARD f%d king immune %s, hit for 100: hp %d -> %d" % [_frame, king.stats.immune_until > Combatant.now(), before, king.stats.hp])
			if b != king:
				b.stats.take_damage(b.stats.hp + 1000, false, player.stats)
				print("WARD killed %s" % b.stats.display_name)
	if args.has("dnd-test") and World.dungeon and player and _frame in [120, 200, 260, 320]:
		# Test: a death knight boss's Death and Decay under the hero; his health after it.
		if _frame == 120:
			for b: Enemy in World.dungeon.bosses:
				if b and b.data.name == "Death Knight":
					DeathAndDecay.spawn(b, player.global_position)
					break
		print("DND f%d hero hp %d" % [_frame, player.stats.hp])
	if args.has("swarm-test") and player and _frame == 60:
		# Test: a bat swarm 4 m in front of the hero; at frame 150 half of the bats drop.
		var sw := BatSwarm.new()
		add_child(sw)
		var p := player.global_position - player.global_basis.z * 4.0
		sw.global_position = Vector3(p.x, World.height_at(p.x, p.z) + 1.6, p.z)
		set_meta("swarm", sw)
		player.model.visible = false
	if args.has("swarm-test") and _frame == 150 and has_meta("swarm"):
		(get_meta("swarm") as BatSwarm).set_alive(int(args["swarm-test"]))
	if args.has("kill-at") and player and _frame == int(args["kill-at"]) + 110:
		for e in World.enemies:
			if e.stats.dead and e.global_position.distance_to(player.global_position) < 30.0:
				print("CORPSE %s visible %s scale %s in view %s" % [e.kind, e.visible, e._model.scale, Enemy._in_view(e.global_position)])
	if args.has("swing") and player and _frame >= 60 and _frame % 50 == 10:
		player.model.anim.play_shot(String(args.swing))   # test: a one-shot clip on the spot
	if args.has("whirl") and player and _frame == int(args.get("press-at", 100)):
		# Test: Whirlwind on slot 6 with full rage.
		player.loadout[5] = "whirlwind"
		player.loadout_changed.emit()
		player.stats.rage = 100.0
		player.gcd_until = 0.0
		player.use_ability(6)
	if args.has("slot6") and _frame == 50:
		player.loadout[5] = String(args.slot6)       # test: an ability on key 6 (--press 6)
		player.loadout_changed.emit()
	if args.has("presses"):
		# Test: ability keys "frame:key,frame:key" (e.g. stealth, then sap, then a stab).
		for pk in String(args.presses).split(","):
			var fk := pk.split(":")
			if _frame == int(fk[0]):
				player.use_ability(int(fk[1]))
				print("PRESS %s -> stealthed %s target %s" % [fk[1], player.stealthed, player.target.stats.auras().map(func(x): return x.id) if player.target else []])
	if args.has("stealth-time") and player and _frame >= 100 and _frame < 260:
		# Test (--class rogue): into stealth and out and in again; "STEALTHT" the frames over 25 ms and what the calls took.
		var now := Time.get_ticks_usec()
		if _frame > 100 and now - int(get_meta("st_us")) > 25000:
			print("STEALTHT frame %d took %.1f ms" % [_frame - 1, (now - int(get_meta("st_us"))) / 1000.0])
		if _frame in [140, 180, 220]:
			player._set_stealth(_frame != 180)
			print("STEALTHT %s at frame %d: the call %.1f ms" % ["in" if _frame != 180 else "out", _frame, (Time.get_ticks_usec() - now) / 1000.0])
			now = Time.get_ticks_usec()
		set_meta("st_us", Time.get_ticks_usec())
	if args.has("children-log") and player and _frame % 30 == 0 and _frame > 30:
		# Test: the start town's children: where they are, who is it, how close they come to the well.
		for n in get_tree().root.find_children("Children", "Node3D", true, false):
			var ch := n as Children
			if ch and ch.global_position.distance_to(player.global_position) < 90.0:
				print("KIDS f%d %s it %d: %s" % [_frame, "rest" if ch._resting else "play", ch._it, ch.kids.map(func(k): return "%s (%.1f, %.1f) %.1f m/s well %.1f" % [k.look.mh, k.position.x, k.position.z, ch._vel[ch.kids.find(k)].length(), Vector2(k.position.x - 6, k.position.z + 6).length()])])
				if args.has("children-close") and _frame == 90:
					player.global_position = ch.kids[0].global_position + Vector3(0, 0.2, 3.2)
					player.rotation.y = 0.0
	if args.has("at-house") and player and _frame == 40:
		# Test: the hero before the start zone's first farmhouse, --at-house x,z in its frame (default 3,9);
		# --house-open: its door standing open.
		for n in get_tree().get_nodes_in_group("farms"):
			var hf := n as Farm
			if hf and hf.index == 0 and hf._zone() == zones.zone_at(player.global_position):
				var xz: PackedStringArray = (String(args["at-house"]) if args["at-house"] is String else "3,9").split(",")
				var hp: Vector3 = hf.to_global(hf.house.at(float(xz[0]), float(xz[1])))
				player.global_position = Vector3(hp.x, World.height_at(hp.x, hp.z) + 0.3, hp.z)
				player.rotation.y = hf.global_rotation.y + hf.house.rotation.y
				hf.house.open = args.has("house-open")
				print("ATHOUSE floor %.2f over the ground at the door" % (hf.house.position.y - hf.terrain.height_at(hf.house.at(0.4, 4).x, hf.house.at(0.4, 4).z)))
	if args.has("at-shrine") and player and _frame == 40:
		# Test: the hero by the start town's first road shrine; the messages printed.
		var sz: Zone = zones.zone_at(player.global_position)
		if sz and sz.works and not sz.works._shrines.is_empty():
			var sg: Vector3 = sz.works.to_global(sz.works._shrines[0]) + Vector3(2.0, 0, 0)
			if args.has("shrine-front"):              # (before it, on its road's side, looking at it)
				var tr: Terrain = sz.terrain
				var sp: Vector3 = sz.works._shrines[0]
				var fr := range(16).map(func(k): return Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)))
				fr.sort_custom(func(p, q): return tr.road_distance(sp.x + p.x * 5.0, sp.z + p.z * 5.0) < tr.road_distance(sp.x + q.x * 5.0, sp.z + q.z * 5.0))
				sg = sz.works.to_global(sp + fr[0] * 3.6 + fr[0].cross(Vector3.UP) * 1.6)
				player.rotation.y = atan2(fr[0].x, fr[0].z)
			player.global_position = Vector3(sg.x, World.height_at(sg.x, sg.z) + 0.3, sg.z)
			player.message.connect(func(m: String): print("MSG f%d: %s" % [_frame, m]))
			player.refused.connect(func(m: String): print("MSG f%d: %s" % [_frame, m]))
		else:
			print("AT-SHRINE: no shrine here")
	if args.has("back-turned") and player and _frame == int(args["back-turned"]):
		if player.target == null:
			var near: Enemy = null
			for e in World.enemies:
				if not e.stats.dead and (near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position)):
					near = e
			player.set_target(near)
		var away := player.global_position - player.target.global_position
		player.rotation.y = atan2(-away.x, -away.z)       # test: the back to the target (units face -Z)
		print("BACK TURNED, facing the target: %s" % player._facing_target(90.0))
	if args.has("swim-log") and player and _frame % 60 == 0 and World.zones.zone_at(player.global_position):
		# test: how far out he is and the water's drag on him (the sea's pull, a river's flow)
		var zn: Zone = World.zones.zone_at(player.global_position)
		var lp := player.global_position - zn.position
		print("SWIM f%d %s at %s y %.2f water %.2f ground %.2f swimming %s out %.1f river %s drag %s" % [_frame, zn.cell, Vector2(player.global_position.x, player.global_position.z).snapped(Vector2.ONE), player.global_position.y,
			World.zones.water_level(player.global_position.x, player.global_position.z), World.zones.height_at(player.global_position.x, player.global_position.z),
			player.swimming, -zn.terrain.sea_distance(lp.x, lp.z),
			zn.terrain.river_current(lp.x, lp.z), World.zones.water_current(player.global_position.x, player.global_position.z, 2.0)])
	if args.has("pos-log") and player and _frame % 30 == 0:
		print("POS f%d %s floor %s dungeon %s" % [_frame, player.global_position, player.is_on_floor(), World.dungeon != null])      # test
	if args.has("stop-at") and player and _frame == int(args["stop-at"]):
		player.auto_forward = false                  # test: stop running (over the water: he drops in)
		player.auto_sprint = false
	if args.has("stop-at") and player and _frame > int(args["stop-at"]) and _frame % 20 == 0:
		print("STOPPED f%d y %.2f flying %s swimming %s" % [_frame, player.global_position.y, player.flying(), player.swimming])     # test
	if args.has("walk-at") and player and _frame == int(args["walk-at"]):
		player.auto_forward = true                   # test: walk on from frame F (after a cast)
	if args.has("eye-go") and player and _frame % 10 == 0:
		# Test (--eye-go): the Eye, once out, driven forward; "EYEGO" till it is gone.
		if player.eye:
			Input.action_press("move_forward")
			if args.has("eye-jump"):
				Input.action_release("move_forward")
				if _frame % 60 == 0:
					Input.action_press("jump")
				else:
					Input.action_release("jump")
			print("EYEGO f%d at %.0f %.0f, %.2f m up, zone %s; he %.2f m up; the map round %s" % [_frame, player.eye.global_position.x, player.eye.global_position.z,
				player.eye.global_position.y - World.height_at(player.eye.global_position.x, player.eye.global_position.z), zones.cell_of(player.eye.global_position),
				player.global_position.y - World.height_at(player.global_position.x, player.global_position.z), hud.find_children("*", "Minimap", true, false).map(func(m): return m._center.round())])
		elif Input.is_action_pressed("move_forward"):
			Input.action_release("move_forward")
			print("EYEGO f%d gone; on the screen \"%s\"; the camera %.1f m from him at %.0f %.0f" % [_frame, hud._msg.text, player.camera.global_position.distance_to(player.global_position), player.global_position.x, player.global_position.z])
	if args.has("eye-log") and player and player.eye and _frame % 60 == 0:
		print("EYE f%d at %s, hero at %s, cam %s" % [_frame, player.eye.global_position.snapped(Vector3.ONE * 0.1), player.global_position.snapped(Vector3.ONE * 0.1), player.camera.global_position.snapped(Vector3.ONE * 0.1)])     # test
	if args.has("recall-test") and player and _frame >= 60:
		_recall_test()
	if args.has("hunt-order") and player and _frame == 60:
		var hz := zones.zone_at(player.global_position)
		var hk: Array = hz.info.enemies.keys()
		hk.sort_custom(func(a, b): return Quests._hardness(hz, a) < Quests._hardness(hz, b))
		print("HUNTS %s: %s; on the board: %s" % [hz.type, ", ".join(hk.map(func(k): return "%s %.1f" % [k, Quests._hardness(hz, k)])), player.quests.active.map(func(q): return q.title)])
		# What the town has for a hero with nothing open, by his level.
		player.quests.active.clear()
		var was := player.stats.level
		for l in [1, 2, 3, 4, 5, 7, 9]:
			player.stats.level = l
			print("PLAN %s level %d: %s" % [hz.type, l, player.quests.town_plan(hz)])
		player.stats.level = was
	if args.has("doll-drag") and _frame == 90:
		var df: Control = _bags._doll_vp.get_parent().get_parent()
		var dp := df.get_global_rect().get_center()
		var cam_was := get_viewport().get_camera_3d().global_basis
		for k in 12:
			var dev: InputEvent
			if k == 0 or k == 11:
				dev = InputEventMouseButton.new()
				dev.button_index = MOUSE_BUTTON_LEFT
				dev.pressed = k == 0
			else:
				dev = InputEventMouseMotion.new()
				dev.relative = Vector2(float(args["doll-drag"]) / 10.0, 0)
				dp += dev.relative
			dev.button_mask = MOUSE_BUTTON_MASK_LEFT if k < 11 else 0
			dev.position = dp
			dev.global_position = dp
			get_viewport().push_input(dev, true)
			await get_tree().process_frame
		print("DOLL yaw=%.2f mouse=%d world camera turned %.3f" % [_bags._doll_yaw, Input.mouse_mode, cam_was.get_rotation_quaternion().angle_to(get_viewport().get_camera_3d().global_basis.get_rotation_quaternion())])
	if args.has("weapon-look") and player and _frame == 90:
		if String(args["weapon-look"]) == "proc":
			WhirlFx.gust(player, false)
		else:
			player.gcd_until = 0.0
			player.loadout[0] = String(args["weapon-look"]) + "_weapon"
			player.use_ability(1)
	if args.has("camp-clear") and player and _frame > 10:
		player.visible = false                       # test (--at-camp): the camp alone, nobody in the picture
		for e in World.enemies:
			e.visible = false
			e.stats.stun_until = Combatant.now() + 60.0
	if args.has("stance-test") and player and _frame > 60:
		# Test (with --weapon greatsword): held in combat ("fight"), else with auto-attack just switched on.
		if String(args["stance-test"]) == "fight":
			player.stats.mark_combat()
		player.auto_attacking = true
	if args.has("weapon-test") and player and _frame in [60, 90, 200, 230, 360]:
		_weapon_test()
	if args.has("cast-test") and player and _frame >= 60:
		_cast_test(String(args["cast-test"]))
	if args.has("bloodlust-test") and player and _frame == 60:
		_bloodlust_test()
	if String(args.get("shade-test", "")) == "fall" and player:
		# Test (--shade-test fall): a real fall of 11 m in Shadow Form.
		if _frame == 60:
			player.shadowform_on()
		elif _frame == 90:
			player.global_position.y += 11.0
			var cliff := StaticBody3D.new()             # (a cliff at his back: it pushes the camera up to him)
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = Vector3(20, 40, 1)
			cliff.add_child(cs)
			add_child(cliff)
			cliff.global_transform = Transform3D(player.global_basis, player.global_position + player.global_basis.z * 1.0)
		elif _frame == 160:
			player.global_position -= player.global_basis.z * 6.0        # (and away from it)
		if _frame == 250:
			Game.write_save(player)
			print("SHADE saved in Shadow Form: %s" % Game.read_save("priest").get("shadowform"))
		if _frame >= 60 and (_frame % 20 == 0 or player._shown_fade > 0.0):
			var black := 0
			for g in player.model.find_children("*", "MeshInstance3D", true, false):
				var sm := (g as MeshInstance3D).material_override as ShaderMaterial
				black += 1 if sm and sm.shader and sm.shader.resource_path.ends_with("shadow_form.gdshader") else 0
			print("SHADE fall frame %d: %d parts black, faded %.1f, health %d of %d" % [_frame, black, player._shown_fade, player.stats.hp, player.stats.max_hp])
	elif args.has("shade-test") and player and _frame in [60, 90, 110, 130, 150]:
		# Test (--shade-test, a priest): Shadow Form with the camera's see-through look coming and going.
		if _frame == 60:
			player.shadowform_on()
		elif _frame < 150:
			player.model.set_fade({90: 0.5, 110: 0.0, 130: 0.0}[_frame])
		else:
			player.stats.buffs.erase("shadowform")
		var seen := {}
		for g in player.model.find_children("*", "MeshInstance3D", true, false):
			var sm := (g as MeshInstance3D).material_override as ShaderMaterial
			var nm: String = sm.shader.resource_path.get_file() if sm and sm.shader else "own"
			seen[nm] = int(seen.get(nm, 0)) + 1
		print("SHADE frame %d: %s" % [_frame, seen])
	if args.has("suffer-test") and player and _frame == 60:
		_suffer_test()
	if args.has("resist-test") and player and _frame == 60:
		_resist_test()
	if args.has("dark-ward") and player and _frame == 60:
		_dark_ward_test()
	if args.has("reflect-test") and player and _frame == 60:
		_reflect_test()
	if args.has("rot-test") and player and _frame == 60:
		_rot_test()
	if args.has("daze-test") and player and _frame == 60:
		_daze_test()
	if args.has("fire-kill-test") and player and _frame == 60:
		_fire_kill_test()
	# Test: --mana-shield-test (mage, level 3+): Mana Shield on, a hit, off, on again; the bears' hunt.
	if args.has("mana-shield-test") and player and _frame in [60, 90, 120, 1500]:
		var st := player.stats
		if _frame == 90:
			st.take_damage(40, false, null)
		else:
			player.use_ability(12)
		print("MSHIELD f%d ('%s') on %s, bubble %s, mana %.0f, hp %d, aura %s" % [_frame, player.ability_problem(player.ability_by_id("mana_shield")), st.has_buff("mana_shield"), player.get_node_or_null("ManaShieldFx") != null, st.mana, st.hp, st.auras().filter(func(x): return x.id == "mana_shield")])
		if _frame == 60:
			var q := Quests.new()
			q._post(zones.current if zones.get("current") else zones.zone_at(player.global_position), ["bear", "wolf"])
			print("HUNTS %s" % [q.active.map(func(x): return [x.kind, x.need])])
			q.load_save({"active": [{"zone": "0,0", "kind": "bear", "need": 9, "have": 6, "level": 3}, {"zone": "0,0", "kind": "bear", "need": 9, "have": 2, "level": 3}]})
			print("HUNTS from a save %s" % [q.active.map(func(x): return [x.kind, x.have, x.need])])
	if args.has("cast-death") and player and _frame == 60:
		_cast_death()
	if args.has("command-test") and player and _frame == 60:
		_command_test()
	if args.has("overload-test") and player and _frame in [60, 90]:
		_overload_test()
	if args.has("storm-test") and player and _frame in [60, 65, 160, 220, 310]:
		_storm_test()
	if args.has("shimmer-test") and player and _frame == 90:
		_shimmer_test()
	if args.has("totem-spots") and player and World.dungeon and _frame == 90:
		var dg = World.dungeon
		dg.open_spot_near(player.global_position)              # (builds the route grid)
		var cells: Array[Vector2i] = []
		for cx in dg._nav.region.size.x:
			for cz in dg._nav.region.size.y:
				if not dg._nav.is_point_solid(Vector2i(cx, cz)):
					cells.append(Vector2i(cx, cz))
		var bad := [0, 0, 0, 0, 0]
		for k in 150:
			var cq2: Vector2 = dg._nav_org + Vector2(cells.pick_random()) * dg.NAV_CELL
			var cp: Vector3 = dg.to_global(Vector3(cq2.x, 0, cq2.y))
			cp.y = dg.floor_at(cp.x, cp.z) + 0.05
			player.global_position = cp
			for j in 8:
				var sp: Vector3 = player._totem_spot()
				var sl: Vector3 = dg.to_local(sp)
				var sd: float = dg.sdf(Vector2(sl.x, sl.z))
				bad[0] += 1
				bad[1] += int(sd > 0.0)
				bad[2] += int(sd > -0.35)
				bad[3] += int(dg._nav.is_point_solid(dg._nav_id(Vector2(sl.x, sl.z))))
				bad[4] += int(sp.distance_to(cp) < 0.7)
		print("SPOTS %d: in the rock %d, within 35 cm of it %d, on a blocked cell %d, at his feet %d" % bad)
	if args.has("stab-test") and player and _frame >= 90 and (_frame - 90) % 60 == 0:
		# Test: the off hand's strikes by themselves (chop: an axe's), one every 60 frames; with "both"
		# the main hand's swing half a swing before.
		if String(args["stab-test"]).contains("both"):
			player.model.anim.play_shot("attack1")
			await get_tree().create_timer(0.55).timeout
		player.model.offhand_stab(String(args["stab-test"]).contains("chop"))
	if args.has("round-test") and player and _frame >= 60:
		# Test: a bandit chases the hero across the point X,Z from 12 sides (--round-test X,Z), the hero
		# 4 m, then 1.8 m behind it; "ROUND" where it still stood out of reach after 3 s.
		var rc: PackedStringArray = String(args["round-test"]).split(",")
		var step2 := (_frame - 60) / 100
		var ang := TAU * (step2 % 12) / 12.0
		var far := 4.0 if step2 < 12 else 1.8
		var mid := Vector2(float(rc[0]), float(rc[1]))
		var hp2 := mid + Vector2.from_angle(ang) * far
		if _frame == 60:
			_st_foe = World.enemies.filter(func(e): return e.kind == "bandit" and not e.stats.dead).reduce(func(a, b): return a if a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position) else b)
			for e: Enemy in World.enemies:
				if e != _st_foe:
					e.stats.stun_until = Combatant.now() + 9999.0
					e.global_position += Vector3(0, 0, 60)
			_st_foe.stats.max_hp = 1000000
			player.stats.max_hp = 1000000
		if step2 < 24:
			player.auto_attacking = false
			player.global_position = Vector3(hp2.x, World.height_at(hp2.x, hp2.y) + 0.05, hp2.y)
			player.stats.hp = player.stats.max_hp
			_st_foe.stats.hp = _st_foe.stats.max_hp
			if (_frame - 60) % 100 == 0:
				var fp := mid - Vector2.from_angle(ang) * 4.0
				_st_foe.global_position = Vector3(fp.x, World.height_at(fp.x, fp.y) + 0.05, fp.y)
				_st_foe.velocity = Vector3.ZERO
				_st_foe._path.clear()
				_st_foe.engage()
			if (_frame - 60) % 100 == 99:
				var gap := Vector2(_st_foe.global_position.x - hp2.x, _st_foe.global_position.z - hp2.y).length()
				print("ROUND %.0f m %3.0f deg: %s, %.1f m off at %s, state %s" % [far, rad_to_deg(ang), "ok" if gap < 2.6 else "STUCK", gap, _st_foe.global_position.snapped(Vector3.ONE * 0.1), Enemy.State.keys()[_st_foe.state]])
	if args.has("watch-near") and player and _frame >= 60 and _frame % 60 == 0:
		if _frame == 60:
			for b: Node in get_tree().root.find_children("*", "StaticBody3D", true, false):
				if (b as Node3D).global_position.distance_to(player.global_position) < float(args["watch-near"]):
					print("NEAR body %s of %s at %s" % [b.name, b.get_parent().name if b.get_parent() else "-", (b as Node3D).global_position.snapped(Vector3.ONE * 0.1)])
		for e: Enemy in World.enemies:
			if e.global_position.distance_to(player.global_position) < float(args["watch-near"]):
				print("NEAR f%d %s %s at %s home %s v %.1f anim %s on %s" % [_frame, e.get_instance_id() % 10007, e.kind, e.global_position.snapped(Vector3.ONE * 0.1), e.home.snapped(Vector3.ONE * 0.1),
					Vector2(e.velocity.x, e.velocity.z).length(), Enemy.State.keys()[e.state], range(e.get_slide_collision_count()).map(func(i): return String((e.get_slide_collision(i).get_collider() as Node).get_parent().name) if e.get_slide_collision(i).get_collider() else "?")])
	if args.has("autorun-test") and player:
		var key := func(code: Key, down: bool) -> void:
			var k := InputEventKey.new()
			k.physical_keycode = code
			k.keycode = code
			k.pressed = down
			k.shift_pressed = Input.is_action_pressed("sprint") and code != KEY_SHIFT
			Input.parse_input_event(k)
		match _frame:
			60, 180: key.call(KEY_SHIFT, true)
			80, 240: key.call(KEY_NUMLOCK, true)
			82, 242: key.call(KEY_NUMLOCK, false)
			100, 190: key.call(KEY_SHIFT, false)
		if _frame in [70, 95, 170, 185, 230, 260]:
			print("AUTORUN f%d: shift %s, autorun %s, sprinting %s, %.1f m/s, stamina %.2f" % [_frame, Input.is_action_pressed("sprint"), player.autorun, player.sprinting,
				Vector2(player.velocity.x, player.velocity.z).length(), player.stamina])
	if args.has("cc-icons") and player and _frame >= 60:
		var ids := String(args["cc-icons"]).split(",")
		var step := _frame - 60
		if step == 0:
			_st_foe = World.enemies.filter(func(e): return not e.stats.dead and not e.is_flying())[0]
			_st_foe.stats.max_hp = 1000000
			_st_foe.stats.hp = 1000000
			player.stats.max_hp = 1000000
			player.stats.hp = 1000000
		if step % 150 == 0 and step / 150 < ids.size():
			for u: Combatant in [_st_foe.stats]:
				u.stun_until = 0.0
				u.root_until = 0.0
				u.slow_until = 0.0
				u.dots.clear()
			_st_foe.global_position = player.global_position - player.global_transform.basis.z * 2.0
			player.set_target(_st_foe)
			player.stats.mana = player.stats.max_mana
			player.stats.energy = 100.0
			player.gcd_until = 0.0
			player.cooldowns.clear()
			player.casting = {}
			player.auto_attacking = false
			player.stealthed = ids[step / 150] == "cheap_shot"
			player.loadout[0] = ids[step / 150]
			player.use_ability(1)
			print("CCICON %s: problem '%s'" % [ids[step / 150], player.ability_problem(player.ability_by_id(ids[step / 150]), true)])
		elif step % 150 in [60, 140] and step / 150 < ids.size():
			print("CCICON %s +%d: %s" % [ids[step / 150], step % 150, _st_foe.stats.auras().map(func(x): return "%s=%s%s" % [x.name, x.id, " (big)" if x.get("cc", false) else ""])])
	if args.has("seal-test") and player and _frame in [60, 90, 330, 345, 350]:
		_seal_test()
	if args.has("aura") and player and _frame == 40:
		var at := player.global_position
		print("SEAL water at %s: %.2f m over the ground" % [at, World.zones.water_level(at.x, at.z) - World.height_at(at.x, at.z)])
		if args.has("aura-up"):
			player.global_position.y += float(args["aura-up"])
		player.aura = String(args.aura)
		player._keep_aura()
	if args.has("aura") and player and _frame % 30 == 0:
		print("SEAL aura %s: %.1f m/s, sprinting %s, stamina %.3f, on the floor %s, %.2f m over the ground" % [player.stats.buffs.keys(), Vector2(player.velocity.x, player.velocity.z).length(),
			player.sprinting, player.stamina, player.is_on_floor(), player.global_position.y - World.height_at(player.global_position.x, player.global_position.z)])
	if args.has("wrath-look") and player and _frame == 80:
		player.loadout[1] = "holy_wrath"
		player.use_ability(2)
	if args.has("step-test") and player:
		# Test: low boxes in his way (with --autowalk, he walks +z), each on the ground, its top CM over
		# it; and how high he got ("STEP").
		if _frame == 40:
			var k := 0
			for cm in String(args["step-test"]).split(","):
				k += 1
				var at := player.global_position - player.global_basis.z * 5.0 * k
				var h := float(cm) / 100.0
				var sb := StaticBody3D.new()
				var cs := CollisionShape3D.new()
				var bx := BoxShape3D.new()
				bx.size = Vector3(8.0, 0.6, 2.0)
				cs.shape = bx
				sb.add_child(cs)
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = bx.size
				mi.mesh = bm
				sb.add_child(mi)
				add_child(sb)
				sb.global_position = Vector3(at.x, World.height_at(at.x, at.z) + h - 0.3, at.z)
				sb.global_rotation.y = player.global_rotation.y
				print("STEP box %s cm at %.1f %.1f" % [cm, at.x, at.z])
		if _frame > 40 and _frame % 4 == 0:
			print("STEP f%d at %.1f %.1f, %.2f m over the ground, floor %s, picture %.2f lower" % [_frame, player.global_position.x, player.global_position.z,
				player.global_position.y - World.height_at(player.global_position.x, player.global_position.z), player.is_on_floor(), player._step_ease])
	if args.has("wrath-end") and player and _frame == int(args["wrath-end"]):
		player.stats.buffs.erase("holy_wrath")
	if args.has("slope-look") and player and _frame <= 60:
		player.stats.max_hp = 1000000
		player.stats.hp = 1000000
	if args.has("slope-look") and player and _frame == 60:
		_slope_look()
	elif args.has("slope-look") and player and _frame > 60:
		# (one view per --burst picture: soldier, chest, crate, target)
		var v := clampi((_frame - int(args.get("frame", 120)) + int(args.get("burst", 0)) * int(args.get("burst-step", 3)) + 4) / int(args.get("burst-step", 3)), 0, 3)
		var l: Vector3 = _slope_at[v]
		_slope_cam.look_at_from_position(l + _slope_side * 3.2 + Vector3(0, 1.1, 0), l + Vector3(0, 0.3, 0))
		if _frame == int(args.get("frame", 120)) - 1:
			_slope_report()
	if args.has("retri-test") and player and _frame in [60, 70, 100, 130, 280, 400]:
		_retri_test()
	if args.has("tree-look") and player and _frame >= 60:
		# (one view per --burst picture: the four kinds whole, then their trunks close by)
		_tree_look(clampi((_frame - int(args.get("frame", 120)) + int(args.get("burst", 0)) * int(args.get("burst-step", 3)) + 4) / int(args.get("burst-step", 3)), 0, 7))
	if args.has("on-road") and player and _frame == 12:
		_on_road()
	if args.has("text-test") and player and _frame >= 60:
		_text_test()
	if args.has("presence-test") and player and _frame in [60, 90, 130, 170, 210, 250, 290, 330, 370]:
		_presence_test()
	if args.has("seal-look") and player and _frame in [60, 80, 130, 180, 200, 235, 245]:
		_seal_look()
	if args.has("consecration-test") and player and _frame >= 62 and _frame <= 160:
		# (What it costs the graphics chip: ms a frame before and with it.)
		var vp := get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(vp, true)
		if _frame >= 66:
			var part := 0 if _frame < 80 else (1 if _frame >= 100 else 2)
			_con_ms[part].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		if _frame == 158:
			print("CONSECRATION gpu ms a frame: before %.2f, with it %.2f" % _con_ms.slice(0, 2).map(func(l): l.sort(); return l[l.size() / 2]))
	if args.has("consecration-test") and player and _frame in [55, 60, 75, 80, 460]:
		_consecration_test()
	if args.has("exorcism-test") and player and (_frame in [60, 80] or _exo_hp > 0 or args.has("procs")):
		_exorcism_test()
	if args.has("shield-test") and player and _frame in [60, 90, 120, 150, 400]:
		_shield_test()
	if args.has("log-test") and player and _frame in [100, 130, 131, 160, 161]:
		_log_test()
	if args.has("pig-slope") and player and _frame >= 100:
		_pig_slope()
	if args.has("buff-left") and player:
		for c in String(args["buff-left"]).split(","):
			var bl := c.split("@")
			if _frame == int(bl[2]) and player.stats.has_buff(bl[0]):
				player.stats.buffs[bl[0]].until = Combatant.now() + float(bl[1])
	if args.has("casts") and player:
		# test: abilities by id at set frames, one after another (Arcane Power, then Blizzard)
		for c in String(args.casts).split(","):
			var at := c.split("@")
			if at.size() == 2 and _frame == int(at[1]):
				player.loadout[0] = at[0]
				if args.has("rage"):
					player.stats.rage = float(args.rage)     # test: rage for the cast
				if at[0] == "evocation":
					player.stats.mana = 0                    # (full, it would refuse)
				if player.target:
					var tdir: Vector3 = player.target.global_position - player.global_position
					player.rotation.y = atan2(-tdir.x, -tdir.z)   # test: turn to the target first
				player.use_ability(1)
				print("CAST %s at f%d: '%s' energy %d gcd %.2f" % [at[0], _frame, player.ability_problem(player.ability_by_id(at[0])), player.stats.energy, player.gcd_until - Combatant.now()], " damage x%.3f spell x%.2f mana %d, his buffs %s, orbs %s" % [player.stats.buff_mult("damage"), player.stats.buff_mult("spell"), player.stats.mana, player.stats.buffs.keys(), player.find_children("*ShieldFx*", "", false, false).map(func(o): return String(o.name))])
				if player.target:
					var ts: Combatant = player.target.stats
					print("CAST target %s: slow %s x%.2f for %.1f s, buffs %s" % [player.target.name, ts.slow_name, ts.slow_factor, ts.slow_until - Combatant.now(), ts.buffs.keys()])
	if args.has("shock-log") and _frame >= 90 and _frame % 15 == 0:
		print("SHOCKS t=%.1f %s" % [Combatant.now(), Player.SHOCKS.map(func(id): return "%s %.1f of %.0f '%s'" % [id, maxf(0.0, float(player.cooldowns.get(id, 0.0)) - Combatant.now()),
			player.cooldown_running(player.ability_by_id(id)), player.ability_problem(player.ability_by_id(id), true)])])     # test
	if args.has("shock-log") and _frame == 85 and player.target:
		for l in [1, 4, 6, 10, 20]:
			player.set_level(l)
			var sums := [0, 0]
			for i in 2000:
				sums[0] += int(player.stats.roll_spell(player.target.stats, 28.0, "Fire").amount)
				sums[1] += int(player.stats.roll_spell(player.target.stats, 25.0, "Fire").amount)
			print("BURN level %d: %.1f a tick, the hit %.1f" % [l, sums[0] / 2000.0 / Player.SHOCK_BURN_TICKS, sums[1] / 2000.0])     # test
	if args.has("shock-log") and _frame % 60 == 0 and player.target:
		print("BURNING t=%.1f %s hp %d" % [Combatant.now(), player.target.stats.dots.get("burn", {}).get("amount", 0), player.target.stats.hp])     # test
	if args.has("combat-at") and _frame == int(args["combat-at"]):
		player.stats.mark_combat()                    # test: a fight starting now (it ends Rain Dance)
		print("COMBAT-AT f%d t=%.1f, casting %s" % [_frame, Combatant.now(), player.casting.get("a", {}).get("id", "-")])
	if args.has("again-at") and _frame in Array(String(args["again-at"]).split(",")).map(func(x): return int(x)):
		player.use_ability(1)                         # test: --press-id's key once more (Rain Dance off, on...)
		print("AGAIN f%d t=%.1f casting '%s'" % [_frame, Combatant.now(), player.casting.get("a", {}).get("id", "-")])
	if args.has("esc-at") and _frame == int(args["esc-at"]):
		var esc := InputEventKey.new()                # test: Esc pressed (it ends the Rain Dance)
		esc.keycode = KEY_ESCAPE
		esc.physical_keycode = KEY_ESCAPE
		esc.pressed = true
		Input.parse_input_event(esc)
	if args.has("esc-at") and _frame in [int(args["esc-at"]) - 1, int(args["esc-at"]) + 3]:
		print("ESC f%d casting '%s', menu open %s" % [_frame, player.casting.get("a", {}).get("id", "-"), _menu.visible])
	if args.has("press") and _frame == int(args.get("press-at", 450)):
		player.use_ability(int(args.press))           # test: press an ability key
	if args.has("press-id") and _frame >= int(args.get("press-at", 450)) and _frame < int(args.get("press-at", 450)) + 120 \
			and player.casting.get("a", {}).get("id", "") != String(args["press-id"]) \
			and float(player.cooldowns.get(String(args["press-id"]), 0.0)) <= Combatant.now():
		if args.has("no-mana"):
			player.stats.mana = 0.0                      # test: out of mana first (Evocation)
		if args.has("low-hp"):
			player.stats.hp = maxi(1, player.stats.max_hp / 20)      # test: hurt first (Rain Dance)
		if player.target == null and not _lineup_e.is_empty():
			player.set_target(_lineup_e[0])              # test: the line-up's first as the target
		player.loadout[0] = String(args["press-id"])     # test: this ability on key 1, pressed (until it goes)
		player.use_ability(1)
		print("PRESS-ID problem: '%s', target %s, f%d, global cooldown %.2f of %.2f s" % [player.ability_problem(player.ability_by_id(String(args["press-id"]))), player.target,
			_frame, maxf(0.0, player.gcd_until - Combatant.now()), player.gcd_len])      # test
		print("PRESS-ID %s -> stealthed %s, in combat %s, chasing %d, auras %s" % [args["press-id"], player.stealthed, player.stats.in_combat(),
			World.enemies.filter(func(e): return e.state == Enemy.State.CHASE and not e.stats.dead).size(), player.stats.auras().map(func(x): return x.id)])     # test
	if args.has("breath-at") and player and _frame == int(args["breath-at"]):
		# Test: the nearest dragon breathes now (its element), wherever it faces.
		var near: Enemy = null
		for e in World.enemies + _lineup_e:
			if e.data.get("dragon", false) and (near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position)):
				near = e
		if near:
			near.stats.stun_until = 0.0              # (one held in a lineup: free to breathe)
			near._breath_until = Combatant.now() + DragonBreath.TIME
			DragonBreath.start(near, String(args.get("breath-element", near.data.breath)))      # (--breath-element E: another)
			print("BREATH %s at %.1f m" % [near.stats.display_name, near.global_position.distance_to(player.global_position)])
	if args.has("enemy-lineup") and player and _frame == 20:
		# Test: these enemy kinds in a row in front of the hero, facing him, held still.
		var kinds := String(args["enemy-lineup"]).split(",")
		var fwd := -player.global_transform.basis.z
		var right := player.global_transform.basis.x
		for i in kinds.size():
			var e := Enemy.new()
			var at := player.global_position + fwd * float(args.get("lineup-dist", 4.5)) + right * (i - (kinds.size() - 1) / 2.0) * 1.6     # (--lineup-dist M: test)
			at.y = World.height_at(at.x, at.z)
			var kd: Dictionary = EnemyData.get_kind(kinds[i])
			if kd.get("dragon", false):
				# A dragon as it stands out in the world: a boss with a name (and a boss's size).
				e.setup(kinds[i], 13, at, "%s %s" % [Spawner.DRAGON_NAMES[i], Spawner.DRAGON_TITLES[kinds[i]][0]], "", "boss")
			elif kinds[i] == "gryphon":
				e.setup(kinds[i], 6, at, "", "", "champion")
			else:
				e.setup(kinds[i], 5, at)
			e.prepare()
			add_child(e)
			e.global_position = at
			e.look_at(Vector3(player.global_position.x, at.y, player.global_position.z))
			e.stats.stun_until = 1e9
			if args.has("lineup-sap"):
				e.sap(60.0)                          # test: sapped (swaying)
			if args.has("lineup-plates"):
				e.state = Enemy.State.CHASE          # test: their nameplates shown (in a fight)
			_lineup_e.append(e)
		if args.has("lineup-near"):
			# Test: the hero out of the picture, the camera close in front of them (heads).
			player.visible = false
			player.global_position += -player.global_transform.basis.z * float(args["lineup-near"])
			if args.has("lineup-side"):
				player.global_position += player.global_transform.basis.x * float(args["lineup-side"])     # test: off to the side (a breath seen side-on)
	if args.has("sea-probe") and _frame == 150:
		# Test: "x,z0,z1" -> along x from z0 to z1 every 2 m: the ground, the shore distance, and
		# which sea chunk (if any) covers it.
		var f := String(args["sea-probe"]).split(",")
		var x := float(f[0])
		var z := float(f[1])
		while z <= float(f[2]):
			var cell := World.zones.cell_of(Vector3(x, 0, z))
			var zn: Zone = World.zones.zones.get(cell)
			var line := "SEAPROBE x %.0f z %.0f ground %.2f" % [x, z, World.height_at(x, z)]
			if zn:
				var lx := x - zn.position.x
				var lz := z - zn.position.z
				line += " coast %.1f" % zn.terrain.sea_distance(lx, lz)
				var hit := "-"
				for c in zn.terrain.get_children():
					if c is MeshInstance3D and c.name.begins_with("Sea_"):
						var o: Vector3 = (c as Node3D).position
						if lx >= o.x and lx <= o.x + 64.0 and lz >= o.z and lz <= o.z + 64.0:
							hit = c.name
				line += " chunk " + hit
			print(line)
			z += 2.0
	if args.has("stealth-on") and player and _frame == 40:
		player._set_stealth(true)                     # test: see-through (the ears, the mouth)
	if args.has("stealth-test") and player:
		# Test: a target and auto-attack on, then Stealth (key 2): auto-attack must go off and stay off.
		if _frame == 100:
			var near: Enemy = null
			for e in World.enemies:
				if near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
					near = e
			player.set_target(near)
			player.auto_attacking = true
		if _frame == 110:
			player.use_ability(2)
		if _frame == 140:
			print("STEALTHTEST stealthed %s auto %s target %s" % [player.stealthed, player.auto_attacking, player.target != null])
	if args.has("social-test") and World.dungeon and _frame == 90:
		# Test (with --dungeon): a monster with others of another group close by; one of those
		# sapped; the first pulled: who comes along.
		for e: Enemy in World.dungeon.enemies:
			var others: Array = World.dungeon.enemies.filter(func(o): return o != e and not e.group.has(o) and o.global_position.distance_to(e.global_position) < Enemy.SOCIAL)
			if others.size() < 2:
				continue
			var sapped: Enemy = others[0]
			sapped.sap(60.0)
			e.engage()
			var chasing: Array = World.dungeon.enemies.filter(func(o): return o.state == Enemy.State.CHASE)
			print("SOCIAL pulled %s; near it, other groups: %s; chasing now: %s; the sapped %s is %s" % [e.kind, others.map(func(o): return o.kind), chasing.map(func(o): return o.kind), sapped.kind, Enemy.State.keys()[sapped.state]])
			break
	if args.has("farm-aerial") and _frame == 30:
		# Test (with --at-farm): a camera above the farm, looking down at it from its town side.
		var fz: Zone = zones.zone_at(player.global_position)
		if fz and not fz.farms.is_empty():
			var ff: Dictionary = fz.farms[0]
			var c: Vector3 = fz.position + Vector3(ff.pos) + Basis(Vector3.UP, float(ff.yaw)) * (Vector3(-19, 0, 6) if args.has("aerial-pen") else (Vector3(19, 0, 10) if args.has("aerial-barn") else Vector3(0, 0, 6)))
			var cam := Camera3D.new()
			add_child(cam)
			var far := 0.25 if args.has("aerial-pen") else 1.0
			cam.global_position = c + Basis(Vector3.UP, float(ff.yaw)) * Vector3(float(args.get("aerial-side", 0.0)), 0, 30 * far) + Vector3(0, 24 * far, 0)
			if args.has("aerial-barn"):
				cam.global_position = c + Basis(Vector3.UP, float(ff.yaw)) * Vector3(-16, 0, 2) + Vector3(0, 5, 0)
			c.y = World.height_at(c.x, c.z)
			cam.look_at(c, Vector3.UP)
			cam.current = true
	if args.has("pig-test") and player and _frame == 120:
		# Test (with --at-farm): the hero strikes one of the farm's pigs: does the pen come?
		var pigs: Array = World.enemies.filter(func(e): return e.kind == "pig")
		if not pigs.is_empty():
			var pg: Enemy = pigs.reduce(func(a, b): return a if a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position) else b)
			print("PIGS %d near the hero; levels %s; animated %s" % [pigs.size(), pigs.map(func(e): return e.stats.level), pg._canim != null])
			pg.stats.take_damage(5, false, player.stats)
			pg.engage()
	if args.has("pig-test") and player and _frame == 160:
		var pigs2: Array = World.enemies.filter(func(e): return e.kind == "pig" and e.global_position.distance_to(player.global_position) < 80.0)
		print("PIGS chasing: %d of %d" % [pigs2.filter(func(e): return e.state == Enemy.State.CHASE).size(), pigs2.size()])
	if args.has("walk-out") and World.dungeon:
		# Test (with --dungeon): from 10 m in, the hero runs back out to the daylight.
		if _frame == 60:
			player.global_position = World.dungeon.to_global(Vector3(0, 0.1, -10.0))
			player.rotation.y = World.dungeon.global_rotation.y + PI
			player.auto_forward = true
	if args.has("walk-out") and _frame == 420:
		print("WALKOUT outside: %s%s" % [World.dungeon == null, "" if World.dungeon == null else " at local %s, in combat %s, leaving %s, busy %s, chasing %s, hp %d/%d" % [World.dungeon.to_local(player.global_position).snapped(Vector3.ONE * 0.1), player.stats.in_combat(), World.dungeon._leaving, World.dungeon._busy, World.dungeon.enemies.filter(func(e): return e.state == Enemy.State.CHASE).map(func(e): return e.kind), player.stats.hp, player.stats.max_hp]])
	if args.has("reenter") and _frame == 220:
		# Test: after leaving the lair, back to its opening (going in a second time).
		var rz := zones.zone_at(player.global_position)
		var dg: Dictionary = rz.dungeons[0]
		var mouth: Vector3 = rz.position + Vector3(dg.pos) + Basis(Vector3.UP, float(dg.yaw)) * Vector3(0, 0, 3.0)
		player.global_position = Vector3(mouth.x, World.height_at(mouth.x, mouth.z) + 0.2, mouth.z)
		player.rotation.y = float(dg.yaw)
		player.auto_forward = true
		print("REENTER walking in, dungeon now ", World.dungeon != null)
	if args.has("reenter") and _frame == 330:
		print("REENTER inside again: ", World.dungeon != null)
	if args.has("lair-plan") and _frame == 20:
		var lz := zones.zone_at(player.global_position)
		var now := Dungeon.plan_of(Dungeon.seed_of(lz, 0, 0))
		var old := Dungeon.plan_of(hash([lz.cell.x, lz.cell.y, 0, 0, 911]))
		print("LAIRPLAN now %d bosses, old seeding %d bosses" % [now.bosses.size(), old.bosses.size()])
		# The layouts by difficulty: ways, side chambers, grottos, length of all tunnels (40 seeds).
		for d in [1, 2, 3, 4, 6, 8]:
			var tot := [0.0, 0.0, 0.0, 0.0, 0.0]
			for sd in 40:
				var p := Dungeon.plan_of(hash([sd, 77]), "goblin_lair", d)
				var length := 0.0
				for t in p.tunnels:
					for i in range(1, t.pts.size()):
						length += (t.pts[i] as Vector2).distance_to(t.pts[i - 1])
				tot[0] += p.bosses.size()
				tot[1] += p.sides.filter(func(c): return not c.get("grotto", false)).size()
				tot[2] += p.sides.filter(func(c): return c.get("grotto", false)).size()
				tot[3] += length
				var far := 0.0
				for c in p.caves:
					far = maxf(far, (c.c as Vector2).length())
				tot[4] += far
			if args.has("plan-dump"):
				for sd in 3:
					var pd := Dungeon.plan_of(hash([sd, 77]), "goblin_lair", d)
					print("PLANJSON ", JSON.stringify({"d": d, "sd": sd, "tunnels": pd.tunnels.map(func(t): return t.pts.map(func(q): return [q.x, q.y])), "caves": pd.caves.map(func(c): return [c.c.x, c.c.y, c.r, int(c.get("side", false)) + int(c.get("grotto", false))])}))
			print("LAIRSIZE d%d: %.1f ways, %.1f side chambers, %.1f grottos, %.0f m of tunnel, %.0f m deep" % [d, tot[0] / 40, tot[1] / 40, tot[2] / 40, tot[3] / 40, tot[4] / 40])
	if args.has("slope") and _frame == 25:
		# Test: to the nearest hillside (25-35 degrees), facing across the slope; with --slope-kill
		# the nearest enemy is brought along and dies there (corpses on hills).
		var best := Vector3.INF
		for r in range(10, 200, 3):
			for k in 24:
				var q := player.global_position + Vector3(cos(TAU * k / 24), 0, sin(TAU * k / 24)) * r
				var nq := World.ground_normal(q.x, q.z, 0.7)
				if nq.y > cos(deg_to_rad(35.0)) and nq.y < cos(deg_to_rad(25.0)):
					best = q
					break
			if best != Vector3.INF:
				break
		if best != Vector3.INF:
			var nb := World.ground_normal(best.x, best.z, 0.7)
			player.global_position = Vector3(best.x, World.height_at(best.x, best.z) + 0.2, best.z)
			var across := Vector3(nb.x, 0, nb.z).normalized().cross(Vector3.UP)
			player.rotation.y = atan2(-across.x, -across.z)
			print("SLOPE at %s, %.0f degrees" % [best.snapped(Vector3.ONE), rad_to_deg(acos(nb.y))])
			if args.has("slope-kill"):
				var near: Enemy = null
				for e in World.enemies:
					if near == null or e.global_position.distance_to(player.global_position) < near.global_position.distance_to(player.global_position):
						near = e
				var at := best - across * 2.5
				near.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.1, at.z)
				near.home = near.global_position
				if not near._prepared:
					near.prepare()
					near.visible = true
				if args.has("slope-kind"):
					for e in World.enemies:
						if e.kind == String(args["slope-kind"]) and not e.stats.dead:
							near = e
							break
					near.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.1, at.z)
					if not near._prepared:
						near.prepare()
						near.visible = true
				near.stats.take_damage(near.stats.hp + 1, false, null)
				print("SLOPE killed ", near.kind)
				_slope_corpse = near
	if args.has("slope-kill") and _slope_corpse and _frame == 210:
		# Test: how the corpse lies 3 s on: its up against the ground's up there.
		var c := _slope_corpse
		var n := World.ground_normal(c.global_position.x, c.global_position.z, 1.0)
		var up := c.global_basis.y.normalized()
		print("CORPSE %s: slope %.0f deg, body tilt %.0f deg, off the slope by %.0f deg, rot %s" % [c.kind,
			rad_to_deg(acos(n.y)), rad_to_deg(acos(up.y)), rad_to_deg(acos(clampf(up.dot(n), -1, 1))), c.rotation.snapped(Vector3.ONE * 0.01)])
	if args.has("bags-close") and _frame == int(args["bags-close"]):
		_bags.toggle()                     # test: the bags shut again (with --bags)
	if args.has("travel-test") and player and _frame == 60:
		# Test: the wizard's teleport to the zone X,Z (--travel-test X,Z); a picture of the loading
		# screen as <shot>_load.png; "TELEPORT" the times. With --by-death: waking there instead.
		var tc: PackedStringArray = String(args["travel-test"]).split(",")
		var cell := Vector2i(int(tc[0]), int(tc[1]))
		player.visited[Quests.key_of(cell)] = true
		player.money = 1000000
		player.wizard_until = Combatant.now() + 5.0
		var t0 := Time.get_ticks_msec()
		RenderingServer.frame_post_draw.connect(func():
			for c in get_tree().root.get_children():
				if c is LoadingScreen and not c.has_meta("seen"):
					c.set_meta("seen", true)
					print("TELEPORT picture after %d ms" % (Time.get_ticks_msec() - t0))
					get_viewport().get_texture().get_image().save_png(String(args.shot).get_basename() + "_load.png"))
		if args.has("by-death"):
			player.checkpoint = Vector3(cell.x, 0, cell.y) * Terrain.SIZE + Vector3(0, 0, -16)
			await player._respawn()
		else:
			await player.teleport_to(cell)
		print("TELEPORT done after %d ms: at %s in %s, money %d; screens left %d" % [Time.get_ticks_msec() - t0, player.global_position.round(), zones.cell_of(player.global_position), player.money,
			get_tree().root.get_children().filter(func(c): return c is LoadingScreen).size()])
	if args.has("mail-test") and player:
		# Test: the hero at the start town's mailbox (--mail-look: in front of it, the bags shut); "MAIL"
		# six things sent to the first other hero (the sixth refused), one refused quest item, three
		# letters come in, one taken out, and what the mail file says read anew.
		var mst: Settlement = zones.zone_at(player.global_position).settlement if zones.zone_at(player.global_position) else null
		if _frame == 40 and mst:
			var out := (-Settlement.MAILBOX_AT).normalized()
			var mp := mst.to_global(Settlement.MAILBOX_AT + out * (1.6 if args.has("mail-look") else 2.2) + (Vector3(out.z, 0, -out.x) * 1.1 if args.has("mail-look") else Vector3.ZERO))
			player.global_position = Vector3(mp.x, World.height_at(mp.x, mp.z) + 0.1, mp.z)
			player.rotation.y = atan2(out.x, out.z)
		if _frame == 60 and not args.has("mail-look"):
			_bags.toggle()
		if _frame == 80:
			var mrng := RandomNumberGenerator.new()
			mrng.seed = 5
			player.bag.clear()
			for k in 9:
				player.bag.append(Items.make(["main", "head", "ring", "off", "chest"][k % 5], 12, "rare", player.cls if k < 4 else "mage", mrng))
			player.bag.append(Items.golden_figure(3, "0,0"))
			var tos := Mail.others(Game.slot)
			print("MAIL others %s, near %s" % [tos.map(func(o): return "%s (%s %d)" % [o.name, o["class"], o.level]), player.near_mailbox()])
			player.send_mail(9, tos[0])
			for k in 6:
				player.send_mail(0, tos[0])
			print("MAIL sent: %d in %s's box, %d left in the bags" % [Mail.waiting(tos[0].id).size(), tos[0].name, player.bag.size()])
			for k in 3:
				Mail.send(Items.make("main", 10 + k, "epic", player.cls, mrng), Game.slot, "Brannoc", "warrior")
			var sword := {"name": "Test Sword", "slot": "main", "kind": "sword", "ilvl": 12, "rarity": "rare", "stats": {"damage": 9}}
			var charmed := sword.merged({"enchant": "flame", "enchant_lvl": 30})
			print("MAIL levels: item 12 at 6 '%s', at 7 '%s'; with a level 30 enchantment at 24 '%s', at 25 '%s'; orb 30 at 24 '%s', at 25 '%s'" % [Items.problem(sword, "warrior", 6), Items.problem(sword, "warrior", 7),
				Items.problem(charmed, "warrior", 24), Items.problem(charmed, "warrior", 25), Items.problem(Items.orb("flame", 30), "warrior", 24), Items.problem(Items.orb("flame", 30), "warrior", 25)])
		if _frame == 90:
			Mail._read = false
			print("MAIL read anew: %s" % [Mail.waiting(Game.slot).map(func(l): return "%s from %s" % [l.item.name, l.from])])
			player.take_mail(0)
			print("MAIL taken: %s; %d left; bags %d" % [player.bag[-1].name, Mail.waiting(Game.slot).size(), player.bag.size()])
	if args.has("staff-test") and _frame == 30:
		# Test: "STAFF" a staff's stats against a dagger's and an orb's together, for every rarity; an
		# old staff grown; who may use one.
		for rr: String in Items.RARITY:
			for lv: int in [5, 20, 45]:
				var sums := [{}, {}]
				for n in 300:
					var srng := RandomNumberGenerator.new()
					srng.seed = n
					for part: Array in [[0, "main", "staff"], [1, "main", "dagger"], [1, "off", "orb"]]:
						var made := Items.make(part[1], lv, rr, "mage", srng, false, part[2])
						for k: String in made.stats:
							sums[part[0]][k] = float(sums[part[0]].get(k, 0.0)) + float(made.stats[k]) / 300.0
				for d: Dictionary in sums:
					for k: String in d:
						d[k] = snappedf(d[k], 0.1)
				print("STAFF %s %d: staff %s | dagger+orb %s" % [rr, lv, sums[0], sums[1]])
		var old := {"kind": "staff", "slot": "main", "ilvl": 20, "rarity": "rare", "stats": {"damage": 17.0, "magic": 15.0, "mana": 32.0, "crit": 2.0}}
		Items.grow_staff(old)
		print("STAFF grown %s; users %s" % [old.stats, Player.CLASSES.keys().filter(func(c): return Items.problem(old, c, 99) == "")])
		player.bag.clear()
		player.equipped["main"] = Items.make("main", 1, "rare", "mage", RandomNumberGenerator.new(), false, "dagger")
		player.equipped["off"] = Items.make("off", 1, "rare", "mage", RandomNumberGenerator.new(), false, "orb")
		player.bag.append(Items.make("main", 1, "rare", "mage", RandomNumberGenerator.new(), false, "staff"))
		print("STAFF instead: %s" % [_bags._instead(player.bag[0])])
		player.equip(0)
		print("STAFF equipped %s, off %s, bags %s" % [player.equipped.main.name, player.equipped.has("off"), player.bag.map(func(i): return i.name)])
	if args.has("preview-test") and _bags:
		_bags._pv_test = int(args["preview-test"])      # test (with --crafter-test, --tanner-test): as if the mouse were on the picked piece's Nth look or dye
	if args.has("tanner-test") and player:
		# Test: the hero by the start town's tanner (facing him), money, the bags open; at frame 90
		# the chest piece (or --tanner-slot's) picked, at 120 its parts --tanner-part (dye, dye2 a
		# robe's mantle, sash or trim, dye3 its belt; several: dye2,dye3) dyed --tanner-dye (as many,
		# with commas; else the second of its dyes, the other parts ivory); "TANNER" the colours of
		# its mantle, sash and belt before and after; with --tanner-front at 150 the bags shut and
		# the camera in front of him.
		var st: Settlement = zones.zone_at(player.global_position).settlement if zones.zone_at(player.global_position) else null
		if _frame == 40 and st:
			var tp := st.to_global(Settlement.TANNER_AT + Vector3(1.5, 0, -2.6))
			player.global_position = Vector3(tp.x, World.height_at(tp.x, tp.z) + 0.1, tp.z)
			player.rotation.y = atan2(-(st.to_global(Settlement.TANNER_AT).x - tp.x), -(st.to_global(Settlement.TANNER_AT).z - tp.z))
			player.money = 100000
		if _frame == 60:
			_bags.toggle()
		var trims := func() -> String:
			var dr := Player.mh_dress(player.cls, player.equipped)
			return ", ".join(["gear/cloth_mantle", "gear/sash", "gear/belt"].filter(func(k): return dr.has(k)).map(func(k): return "%s #%s" % [k.trim_prefix("gear/"), (dr[k] as Color).to_html(false)]))
		var parts: PackedStringArray = String(args.get("tanner-part", "dye")).split(",")
		if _frame == 90:
			_bags._tan_pick = player.equipped.get(String(args.get("tanner-slot", "chest")), {})
			_bags._tan_part = parts[0]
			_bags._dirty = true
			print("TANNER near %s name %s, chest %s dye '%s' cost %d, parts %s; %s" % [player.near_tanner(), player.tanner_name, _bags._tan_pick.get("name", ""), _bags._tan_pick.get("dye", ""), Items.dye_cost(_bags._tan_pick) if not _bags._tan_pick.is_empty() else -1,
				Items.dye_parts(_bags._tan_pick).map(func(p): return p[1]), trims.call()])
		if _frame == 120 and not _bags._tan_pick.is_empty():
			var before := player.money
			var dyes: PackedStringArray = String(args.get("tanner-dye", "")).split(",", false)
			for i in parts.size():
				var dy: String = dyes[i] if i < dyes.size() else (String(Items.dyes_for(String(_bags._tan_pick.kind))[1]) if parts[i] == "dye" else "ivory")
				player.dye_item(_bags._tan_pick, dy, parts[i])
				print("TANNER %s %s: %s" % [parts[i], dy, trims.call()])
			_bags._tan_part = parts[parts.size() - 1]
			_bags._dirty = true
			print("TANNER after: dye '%s' dye2 '%s' dye3 '%s' paid %d; %s" % [_bags._tan_pick.get("dye", ""), _bags._tan_pick.get("dye2", ""), _bags._tan_pick.get("dye3", ""), before - player.money, trims.call()])
		if _frame == 150 and args.has("tanner-front"):
			_bags.toggle()
			player.cam_yaw = PI
	if args.has("name-report") and player and _frame == 90:
		# Test (--name-report): everybody with a name in the start zone, man or woman, names borne twice; quits.
		var nz := zones.zone_at(player.global_position)
		var borne := {}
		for v: Villager in nz.find_children("*", "Node3D", true, false).filter(func(n): return n is Villager and n.title != ""):
			print("NAME %s <%s> %s" % [v.title, v.role, v.look.get("mh", "?")])
			borne[v.title] = borne.get(v.title, 0) + 1
		for sd in nz.spawner.side.values() if nz.spawner else []:
			for k in ["soldier_name", "wife_name", "mother_name", "child_name", "fisher_name"]:
				if is_instance_valid(sd) and sd is Node and sd.get(k):
					print("NAME %s (%s)" % [sd.get(k), k])
					borne[sd.get(k)] = maxi(1, borne.get(sd.get(k), 0))      # (the mother may stand there already)
		for pl: Dictionary in nz.tale.places if nz.tale else []:
			if pl.has("name"):
				print("NAME %s (story)" % pl.name)
		print("NAMES %s: %d, twice: %s" % [nz.type, borne.size(), borne.keys().filter(func(n): return borne[n] > 1)])
		get_tree().quit()
	if args.has("street-test") and player and _frame == 60:
		# Test: every house of the towns about (their boxes, a little smaller) against the roads through them: "STREETS".
		for zn: Zone in zones.zones.values():
			for tw: TownWorks in zn.find_children("Town", "TownWorks", true, false):
				var on := []
				for h: Array in tw.houses:
					var hr := TownWorks.rect(Vector2(h[0].x, h[0].z), h[3], float(h[1]), TownHouse.front_of(h[4]) * 2.0)
					for d in tw._dirs:
						if not Geometry2D.intersect_polygons(hr, TownWorks.rect(d * 66.0, atan2(d.x, d.y), TownWorks.STREET, 100.0)).is_empty():
							on.append(tw.to_global(h[0]).snapped(Vector3.ONE))
				for u: Dictionary in tw.ups:
					var gap := INF                  # (m between the steps and the nearest house)
					for h: Array in tw.houses:
						for c in TownWorks.rect(Vector2(h[0].x, h[0].z), h[3], float(h[1]), TownHouse.front_of(h[4]) * 2.0):
							gap = minf(gap, c.distance_to(Geometry2D.get_closest_point_to_segment(c, u.foot - u.dir * 1.5, u.foot + u.dir * u.run)) - Fortress.STEPS_W * 0.5)
					print("STEPS at %s, nearest house %.1f m" % [tw.to_global(Fortress._v3(u.foot)).snapped(Vector3.ONE), gap])
				print("STREETS %s: %d houses, %d on a road %s" % [zn.zone_name, tw.houses.size(), on.size(), on])
	if args.has("quest-hover") and player and hud and hud._quests and _frame > 60:
		# Test (--quest-hover Y): the mouse Y px down the quest tracker; what lies under it there.
		hud._quest_test = Vector2(40, float(args["quest-hover"]))
		if _frame % 100 == 0:
			var mm := InputEventMouseMotion.new()
			mm.position = hud._quests.global_position + hud._quest_test
			get_viewport().push_input(mm, true)
			print("QUESTHOVER over %s, %s" % [get_viewport().gui_get_hovered_control(), player.quests.active.map(func(q): return "%s: %s" % [q.title, Quests.words(q)])])
	if args.has("town-look") and player and _frame in [40, 41]:
		# Test (--town-look X,Z,YAW with --cam-pitch, --zoom): the hero at a spot of the start town
		# (its own coordinates), looking YAW degrees (0: toward the town's middle).
		var tl := String(args["town-look"]).split(",")
		var town: Settlement = zones.zone_at(player.global_position).settlement
		var ta := town.to_global(Vector3(float(tl[0]), 0, float(tl[1])))
		player.global_position = Vector3(ta.x, World.height_at(ta.x, ta.z) + 0.1, ta.z)
		var tm := town.to_global(Vector3.ZERO) - ta
		player.rotation.y = atan2(-tm.x, -tm.z) + deg_to_rad(float(tl[2]))
	if args.has("crafter-test") and player:
		# Test: the hero by the start town's crafter --crafter-test T (blacksmith, leatherworker,
		# tailor; facing him), money, the bags open; at frame 90 the --crafter-slot piece (chest)
		# picked, at 120 reforged to --crafter-style (else its next look); "CRAFTER" before and
		# after. --crafter-view: the bags shut at 150 and the camera on the workshop from the plaza
		# (--crafter-hide: the hero hidden then; --crafter-inside: he stands inside it facing
		# out, --crafter-pitch DEG the camera's pitch).
		var st: Settlement = zones.zone_at(player.global_position).settlement if zones.zone_at(player.global_position) else null
		var cr: Dictionary = {}
		if st:
			for c: Dictionary in st.crafters:
				if c.trade == String(args["crafter-test"]):
					cr = c
		if _frame == 40 and not cr.is_empty():
			var cg := st.to_global(cr.at)
			var c0 := st.to_global(Vector3.ZERO)
			var out := Vector3(c0.x - cg.x, 0, c0.z - cg.z).normalized()
			var tp := cg + out * 2.6
			player.global_position = Vector3(tp.x, World.height_at(tp.x, tp.z) + 0.1, tp.z)
			player.rotation.y = atan2(-(cg.x - tp.x), -(cg.z - tp.z))
			player.cam_yaw = 0.0
			player.money = 100000
			print("CRAFTER %s %s at %s; all: %s" % [cr.trade, cr.name, cg.snapped(Vector3.ONE * 0.1), st.crafters.map(func(c): return "%s %s" % [c.trade, c.name])])
		if _frame == 50 and args.has("crafter-mask"):
			player.equipped["head"] = {"name": "Hide Mask of the Boar", "slot": "head", "kind": "leather", "ilvl": 5, "rarity": "uncommon",
				"stats": {"defense": 3, "attack": 2}, "color": ["5a3a20", "2a1a10"], "dye": Items.dyes_for("leather")[1]}     # test: a found mask, to be recut
			player.apply_gear()
		if _frame == 50 and args.has("crafter-kind"):
			# Test: --crafter-kind K: found chest, legs, hands and feet of armour type K worn.
			for sl: String in ["chest", "legs", "hands", "feet"]:
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(sl)
				player.equipped[sl] = Items.make(sl, 6, "epic", "", rng, false, String(args["crafter-kind"]))
			player.apply_gear()
		if _frame == 60:
			_bags.toggle()
		if _frame == 90:
			_bags._cr_pick = player.equipped.get(String(args.get("crafter-slot", "chest")), {})
			_bags._dirty = true
			print("CRAFTER near '%s' (%s), %s look '%s' of %s, cost %d" % [player.near_crafter(), player.crafter_name, _bags._cr_pick.get("name", ""), Items.look(_bags._cr_pick, player.cls),
				Items.looks(_bags._cr_pick, player.cls, player.near_crafter()).map(func(l): return l[0]), Items.reforge_cost(_bags._cr_pick) if not _bags._cr_pick.is_empty() else -1])
		if _frame == 120 and not _bags._cr_pick.is_empty():
			var before := player.money
			var lks := Items.looks(_bags._cr_pick, player.cls, player.near_crafter()).map(func(l): return String(l[0]))
			var want := String(args.get("crafter-style", ""))
			if want == "" and not lks.is_empty():
				want = lks[(lks.find(Items.look(_bags._cr_pick, player.cls)) + 1) % lks.size()]
			player.reforge_item(_bags._cr_pick, want)
			_bags._dirty = true
			print("CRAFTER after: %s look '%s' style '%s' pattern '%s', paid %d" % [_bags._cr_pick.get("name", ""), Items.look(_bags._cr_pick, player.cls), _bags._cr_pick.get("style", ""), _bags._cr_pick.get("pattern", ""), before - player.money])
		if _frame == 130 and args.has("crafter-all"):
			# Test: every piece worn cut to the class's own, to each other look and back; the stats stay.
			for sl: String in ["head", "chest", "legs", "hands", "feet"]:
				var it: Dictionary = player.equipped.get(sl, {})
				var had := str(it.get("stats", {}))
				for lk: Array in Items.looks(it, player.cls, player.near_crafter()) + [["own", ""]]:
					player.reforge_item(it, String(lk[0]))
					print("CRAFTER %s -> %s: %s (%s, class %s, dye %s, pattern %s) look %s, stats %s" % [sl, lk[0], it.get("name", ""), it.get("kind", ""), it.get("class", "-"),
						it.get("dye", "-"), it.get("pattern", "-"), Items.look(it, player.cls) == lk[0], "same" if str(it.stats) == had else "CHANGED"])
		if _frame == 150 and args.has("crafter-view"):
			_bags.toggle()
			if args.has("crafter-hide"):
				player.model.visible = false        # test: the hero not in the way of the crafter
		if _frame == 150 and args.has("crafter-inside") and not cr.is_empty():
			# Test: the hero inside the workshop beside the crafter, facing out of it, the camera
			# behind him (toward its back wall and roof).
			var cg := st.to_global(cr.at)
			var c0 := st.to_global(Vector3.ZERO)
			var out := Vector3(c0.x - cg.x, 0, c0.z - cg.z).normalized()
			var ip := cg + out * 1.2 + out.cross(Vector3.UP) * 0.9
			player.global_position = Vector3(ip.x, cg.y + 0.1, ip.z)
			player.rotation.y = atan2(-out.x, -out.z)
			player.cam_yaw = float(args.get("cam-yaw", 0.0)) * PI / 180.0
			player.cam_pitch = deg_to_rad(float(args.get("crafter-pitch", -18.0)))
	if args.has("wizard-test") and player:
		# Test (with --enchant K, --pos by the start town's wizard): money, the bags open, at
		# frame 100 the main weapon's enchantment drawn out.
		if _frame == 60:
			player.money = 100000
			_bags.toggle()
			print("WIZARD near %s name %s, weapon %s enchant %s ilvl %s cost %d (orb sells %d)" % [player.near_wizard(), player.wizard_name, player.equipped.main.name, player.equipped.main.get("enchant", ""), player.equipped.main.ilvl, Items.extract_cost(player.equipped.main), Items.sell_price(Items.orb(String(player.equipped.main.get("enchant", "flame")), int(player.equipped.main.ilvl)))])
		if _frame == 100:
			var before := player.money
			player.extract_enchant(-1)
			print("WIZARD after: enchant '%s', paid %d, bag %s" % [player.equipped.main.get("enchant", ""), before - player.money, player.bag.map(func(x): return x.name)])
	if args.has("wander-test") and World.dungeon and _frame % 300 == 0 and _frame > 0:
		# Test (with --dungeon, --no-ai-aggro kept far): idle monsters' wandering: the farthest a
		# boss has got from his spot, how many stand against a wall.
		var boss_far := 0.0
		var walled := 0
		var moving := 0
		for e: Enemy in World.dungeon.enemies:
			if e.stats.dead:
				continue
			var q := World.dungeon.to_local(e.global_position)
			if World.dungeon.sdf(Vector2(q.x, q.z)) > -0.5:
				walled += 1
			if e.rank == "boss":
				boss_far = maxf(boss_far, Vector2(e.global_position.x - e.home.x, e.global_position.z - e.home.z).length())
			if e._wander_to.distance_to(e.global_position) > 0.8:
				moving += 1
		print("WANDER f%d: %d monsters, %d walking, %d against a wall, bosses at most %.1f m from their spot" % [_frame, World.dungeon.enemies.size(), moving, walled, boss_far])
	if args.has("passives") and (_frame == 5 or _frame == 60):        # (again later: the level setup slots its defaults)
		# Test: "Name,Name,Name" slotted.
		player.set_passive_loadout(Array(String(args.passives).split(",")))
	if args.has("rogue-test") and player and _frame % 120 == 0 and _frame > 0:
		# Test (rogue, --passives ...): Killing Spree's buff, Blade Flurry's extra hits so far,
		# Cheat Death: a lethal blow at frame 600, then hits in the 3 s after it.
		print("ROGUE f%d energy %d spree %s speed x%.2f dmg x%.2f flurries %d kills %d" % [_frame, int(player.stats.energy), player.stats.has_buff("killing_spree"), player.stats.buff_mult("speed"), player.stats.buff_mult("damage"), player.flurries, player.kills])
	if args.has("rogue-test") and player and _frame == 600 and not World.enemies.is_empty():
		var ce: Enemy = World.enemies.reduce(func(a, b): return a if a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position) else b)
		player.stats.take_damage(player.stats.hp + 50, false, ce.stats)
		var hp0 := player.stats.hp
		for i in 3:
			player.stats.take_damage(40, false, ce.stats)
		print("CHEAT DEATH: alive %s hp %d -> after 3 hits %d, dodging %s" % [not player.stats.dead, hp0, player.stats.hp, player.stats.has_buff("cheat_death")])
	if args.has("totem-test") and player:
		_totem_test()
	if args.has("rupture-test") and player and _frame == 85 and not World.enemies.is_empty():
		player.set_target(World.enemies.reduce(func(a, b): return a if a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position) else b))
	if args.has("rupture-test") and player and player.target:
		# Test (rogue level 10+, --fight KIND --nobot): 5 combo points into Rupture; its whole bleed
		# against Eviscerate's average hit with the same points (500 rolls, not dealt).
		var rt: Enemy = player.target
		if _frame == 90:
			var sum := 0
			for i in 500:
				sum += int(player.stats.roll_damage(rt.stats, 27.0 * 5, false).amount)
			_rupture_evis = sum / 500.0
			player.loadout[5] = "rupture"
			player.combo = 5
			player.stats.energy = 100.0
			_rupture_hp = rt.stats.hp
			player.use_ability(6)
			player.auto_attacking = false
			var rsum := 0
			for i in 500:
				rsum += ceili(float(player.stats.roll_damage(rt.stats, 27.0 * 5, false).amount) * Player.RUPTURE_MULT / Player.RUPTURE_TICKS) * Player.RUPTURE_TICKS
			print("RUPTURE on %s (hp %d): %s per tick; on average %.0f in all vs eviscerate's %.0f = x%.2f" % [rt.kind, rt.stats.max_hp, rt.stats.dots.get("rupture", {}).get("amount", "none"), rsum / 500.0, _rupture_evis, rsum / 500.0 / _rupture_evis])
		if _frame == 90 + 16 * 60:
			print("RUPTURE dealt %d over 15 s = %.2f x eviscerate's average; still bleeding %s" % [_rupture_hp - rt.stats.hp, (_rupture_hp - rt.stats.hp) / _rupture_evis, rt.stats.dots.has("rupture")])
	if args.has("drink") and _frame == int(args.get("drink", 60)):
		player.stats.hp = player.stats.max_hp / 2
		player.use_potion()                              # test: a potion drunk (its cooldown on the HUD)
	if args.has("potion-test") and _frame == 60:
		player.merchant_until = 1e9
		player.merchant_key = "0,0"
		player.money = 100000
		for i in 3:
			print("POTION buy %d -> %s, merchant has %s" % [i, player.buy(Items.POTION.duplicate(true)), player.merchant_potions()])
	if args.has("slay-test") and _frame == 60 and not World.enemies.is_empty():
		var se: Enemy = World.enemies.reduce(func(a, b): return a if a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position) else b)
		player.stats.take_damage(player.stats.hp + 5, false, se.stats)
		print("SLAIN by '%s' (%s)" % [player.slain_by, se.kind])
	if args.has("camp-hit") and _frame == 60 and not World.enemies.is_empty():
		# Test (with --camp): the nearest enemy strikes the resting hero: always a crit, he gets up.
		var e: Enemy = World.enemies.reduce(func(a, b): return a if a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position) else b)
		for i in 3:
			var sitting := player.stats.sitting
			var r := e.stats.roll_damage(player.stats, 30.0, true)
			player.stats.take_damage(r.amount, r.crit, e.stats)
			print("CAMPHIT %d sitting %s -> crit %s amount %d, camping after %s" % [i, sitting, r.crit, r.amount, player.camp != null])
			if i == 0:
				player.toggle_camp()
				print("CAMPHIT relight at once -> camping %s, ready in %.0f s" % [player.camp != null, player.camp_ready_at - Combatant.now()])
	if args.has("camp") and _frame == 180:
		# Test: how high the sitting body is above the ground (its lowest bones).
		var g := World.height_at(player.global_position.x, player.global_position.z)
		for sk: Skeleton3D in player.model.find_children("*", "Skeleton3D", true, false):
			var low := 1e9
			var lows := ""
			for b in sk.get_bone_count():
				var y := (sk.global_transform * sk.get_bone_global_pose(b)).origin.y - g
				if y < low:
					low = y
					lows = sk.get_bone_name(b)
			var hips := sk.find_bone("Hips")
			for bn in ["LeftFoot", "RightFoot", "LeftToeBase", "RightToeBase", "LeftLowerLeg", "RightLowerLeg"]:
				var bi := sk.find_bone(bn)
				if bi >= 0:
					print("SIT bone %s %.3f" % [bn, (sk.global_transform * sk.get_bone_global_pose(bi)).origin.y - g])
			print("SIT %s: lowest %s %.3f m above ground, hips %.3f, hero %.3f" % [sk.name, lows, low, (sk.global_transform * sk.get_bone_global_pose(hips)).origin.y - g if hips >= 0 else -1.0, player.global_position.y - g])
	if args.has("clearcast") and _frame == 30:
		player.stats.add_buff("clearcasting", Player.CLEARCAST_TIME, {})     # test: Clearcasting's icon
	if args.has("camp") and _frame == (40 if args.has("slope") else 30):
		player.stats.hp = player.stats.max_hp / 4                 # test: rest at a fire
		player.toggle_camp()
		player.stats.energy = 0.0                                   # test: energy refilling at camp
		if args.has("dot"):
			player.stats.add_dot("poison", 8.0, 1.0 / 64.0, null)   # test: poisoned while resting
	_fight_bot()
	if args.has("worm"):
		_worm_test()
	if _frame % 20 == 0 and Audio.instance:
		Audio.instance.update_music(player)
	if _frame % (10 if player and player.eye else 30) == 0 and zones and player:
		zones.update(World.view_pos(), player.global_position)       # (the Eye of Kilrog flies fast: more often)
	# Autosave the position at most every 30 s, and only when the hero moved.
	if player and not args.has("shot") and not args.has("bench"):
		var t := Time.get_ticks_msec() / 1000.0
		if t - _last_save > 30.0 and player.global_position.distance_to(_saved_pos) > 2.0 and not player.stats.dead:
			_last_save = t
			_saved_pos = player.global_position
			Game.write_save(player)
	if args.has("trace") and player and _frame % 10 == 0:
		print("trace f%d pos %s vel %s floor %s" % [_frame, player.global_position.snapped(Vector3(0.1, 0.1, 0.1)), player.velocity.snapped(Vector3(0.1, 0.1, 0.1)), player.is_on_floor()])
	# Test: --tour X,Z;X,Z;... puts the hero at each point in turn, 150 frames apart (with --perf:
	# zones loading and unloading, enemies coming near and going far behind).
	if args.has("both-zones") and player and _frame == 5 and not _border_at.is_empty():
		zones.ensure(_border_at[0] + _border_at[1])        # test: the zone behind the border right away
	if args.has("border-tour") and player and _frame == 20 and not _border_at.is_empty():
		_border_tour(str(args["border-tour"]))
	if args.has("view-tour") and player and _frame == 20:
		_view_tour(str(args["view-tour"]), str(args.get("views", "")))
	if args.has("tour") and player and _frame >= _tour_next:
		var pts: PackedStringArray = String(args.tour).split(";")
		if _tour_i < pts.size():
			var xz := pts[_tour_i].split(",")
			var at := Vector3(float(xz[0]), 0, float(xz[1]))
			if zones.ensure_here(at):          # (else still building: again next frame)
				_tour_next = _frame + 150
				at.y = World.height_at(at.x, at.z) + 0.5
				player.global_position = at
				player.velocity = Vector3.ZERO
				print("TOUR %d -> %s" % [_tour_i, at.snapped(Vector3.ONE)])
				_tour_i += 1
	# Test: --perf prints the frame rate and what's alive every 60 frames (leak hunting).
	if args.has("perf") and _frame % 60 == 0 and player:
		var cnt := {}
		for n in get_tree().root.find_children("*", "", true, false):
			var k := n.get_class() if n.get_script() == null else String(n.get_script().resource_path.get_file())
			cnt[k] = int(cnt.get(k, 0)) + 1
		var top := cnt.keys()
		top.sort_custom(func(a, b): return cnt[a] > cnt[b])
		var prep := World.enemies.filter(func(e): return e._prepared)
		var awake := prep.filter(func(e): return not e._parked)
		print("PERF f%d proc %.1f ms phys %.1f ms fps %d nodes %d objects %d enemies %d (models %d, awake %d) zones %s draws %d prims %dk pos %s | %s" % [_frame, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Engine.get_frames_per_second(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), World.enemies.size(), prep.size(), awake.size(), zones.zones.keys() if zones else [], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000), player.global_position.snapped(Vector3.ONE), ", ".join(top.slice(0, 8).map(func(k): return "%s %d" % [k, cnt[k]]))])
	if args.has("bench") and player != null:
		var now := Time.get_ticks_msec() / 1000.0
		if _bench_start < 0.0 and _frame > 30:
			_bench_start = now
			_bench_frames = 0
		elif _bench_start >= 0.0:
			_bench_frames += 1
			if now - _bench_start >= float(args.bench):
				print("BENCH avg_fps=%.1f frames=%d seconds=%.1f renderer=%s" % [_bench_frames / (now - _bench_start), _bench_frames, now - _bench_start, ProjectSettings.get_setting("rendering/renderer/rendering_method")])
				get_tree().quit()
	# Test: --burst N --burst-step K also saves N pictures every K frames before the shot
	# (out_0.png ...), for checking animations in the game.
	if args.has("shot") and args.has("burst"):
		var k := int(args.get("burst-step", 3))
		var i := (_frame - int(args.get("frame", 120))) / k + int(args.burst)
		if i >= 0 and i < int(args.burst) and (_frame - int(args.get("frame", 120))) % k == 0:
			get_viewport().get_texture().get_image().save_png(String(args.shot).replace(".png", "_%d.png" % i))
		if args.has("view-sweep") and (_frame - int(args.get("frame", 120))) % k == 0 and i >= -1:
			var n := i + 1                                      # (the next picture's look)
			player.cam_yaw = deg_to_rad(float(args.get("cam-yaw", 0.0)) + float(args["view-sweep"]) * (n / 3))
			_env.ssao_enabled = n % 3 != 1
			_sun.shadow_enabled = n % 3 != 2
	if args.has("shot") and _frame == int(args.get("frame", 120)):
		var img := get_viewport().get_texture().get_image()
		img.save_png(String(args.shot))
		if args.has("save-on-exit"):
			Game.write_save(player)      # test: leave a save behind (test runs use their own user dir)
		print("screenshot: %s  fps: %d" % [args.shot, Engine.get_frames_per_second()])
		if args.has("lair-quest") or args.has("quests-done") or args.has("continue"):
			for q in player.quests.active:
				print("QUEST %s %d/%d" % [q.title, int(q.have), int(q.need)])
			print("LAIRS ", player.quests.lairs, " dungeon ", World.dungeon != null, " enemies ", World.enemies.size())
		if args.has("enchant") and player.target:
			print("ENCHANT %s on %s: target auras %s" % [player.equipped.get("main", {}).get("enchant", ""), player.equipped.get("main", {}).get("name", ""), player.target.stats.auras().map(func(x): return x.name)])
		print("STATE time %.0fs hero %s level %d hp %d/%d xp %d kills %d dead %s deaths %d pos %s target %s auto %s camp %s minhp %d%% auras %s" % [Time.get_ticks_msec() / 1000.0, player.cls, player.stats.level, player.stats.hp, player.stats.max_hp, player.xp, player.kills, player.stats.dead, player.deaths, player.global_position.snapped(Vector3.ONE), player.target.kind if player.target else "none", player.auto_attacking, player.camp != null, roundi(_min_hp * 100.0), player.stats.auras().map(func(x): return x.id)])
		if not _taken.is_empty():
			print("TAKEN %s" % _taken)
		var under := World.enemies.filter(func(e): return e.global_position.y < World.height_at(e.global_position.x, e.global_position.z) - 3.0)
		print("UNDER %d of %d enemies below the ground%s" % [under.size(), World.enemies.size(), (": " + ", ".join(under.map(func(e): return "%s %s" % [e.kind, e.global_position.snapped(Vector3.ONE)]))) if not under.is_empty() else ""])
		print("BAG money %s items %s" % [Items.money_text(player.money), ", ".join(player.bag.map(func(it): return "%s (%s)" % [it.name, it.rarity]))])
		get_tree().quit()


## Test (--dungeon-tour): the hero runs along every tunnel of the plan, start to end, waypoint by
## waypoint; where he makes no headway for 1.5 s it prints STUCK and goes on with the next tunnel.
var _tour := {}


func _dungeon_tour() -> void:
	var dg := World.dungeon
	var tunnels: Array = dg.plan.tunnels
	if _tour.is_empty():
		_tour = {"t": 1, "i": 0, "last": Vector3.ZERO, "since": 0.0, "stuck": 0, "start": true}
	if int(_tour.t) >= tunnels.size():
		if not _tour.has("done"):
			_tour["done"] = true
			player.auto_forward = false
			print("TOUR done: %d tunnels, %d stuck, %d trapped" % [tunnels.size(), int(_tour.stuck), int(_tour.get("trapped", 0))])
		return
	var pts: Array = tunnels[int(_tour.t)].pts
	if _tour.has("back"):
		# After a stall: turned round, a second's walk back; trapped if he can't get away.
		var bk: Array = _tour.back
		player.rotation.y = float(bk[1])
		player.auto_forward = true
		if Combatant.now() - float(bk[2]) > 1.0:
			var away := (player.global_position - (bk[0] as Vector3)).length()
			print("  back out: %.2f m%s" % [away, "  TRAPPED" if away < 0.5 else ""])
			if away < 0.5:
				_tour.trapped = int(_tour.get("trapped", 0)) + 1
			_tour.erase("back")
			_tour.t = int(_tour.t) + 1
			_tour.start = true
		return
	if bool(_tour.start):
		var p0: Vector2 = pts[0] + (Vector2(-(pts[1] - pts[0]).normalized().y, (pts[1] - pts[0]).normalized().x) * float(args.get("tour-side", 0.0)) if pts.size() > 1 else Vector2.ZERO)
		player.global_position = dg.to_global(Vector3(p0.x, 0.3, p0.y))
		_tour.start = false
		_tour.i = 1
		_tour.last = player.global_position
		_tour.since = Combatant.now()
	var goal2: Vector2 = pts[int(_tour.i)]
	# --tour-side X: X m to the right of the middle line (grazing the walls and the corners).
	var sd := float(args.get("tour-side", 0.0))
	if sd != 0.0:
		var pa: Vector2 = pts[maxi(0, int(_tour.i) - 1)]
		var along := (goal2 - pa).normalized()
		goal2 += Vector2(-along.y, along.x) * sd
	var goal := dg.to_global(Vector3(goal2.x, 0, goal2.y))
	var to := goal - player.global_position
	to.y = 0
	player.rotation.y = atan2(-to.x, -to.z)
	player.auto_forward = true
	if _frame % 120 == 0:
		print("TOUR f%d tunnel %d point %d/%d dist %.1f pos %s" % [_frame, _tour.t, _tour.i, pts.size(), to.length(), player.global_position.snapped(Vector3.ONE * 0.1)])
	if to.length() < 1.2:
		_tour.i = int(_tour.i) + 1
		if int(_tour.i) >= pts.size():
			print("TOUR tunnel %d done (frame %d)" % [_tour.t, _frame])
			_tour.t = int(_tour.t) + 1
			_tour.start = true
		return
	if Combatant.now() - float(_tour.since) > 1.5:
		var moved := (player.global_position - (_tour.last as Vector3)).length()
		if moved < 0.8:
			var l := dg.to_local(player.global_position)
			print("STUCK tunnel %d point %d at local %s (sdf %.2f, y %.2f floor %.2f)" % [_tour.t, _tour.i, Vector2(l.x, l.z).snapped(Vector2.ONE * 0.1), dg.sdf(Vector2(l.x, l.z)), player.global_position.y, dg.floor_at(player.global_position.x, player.global_position.z)])
			var hits := []
			for ci in player.get_slide_collision_count():
				var c := player.get_slide_collision(ci)
				var col := c.get_collider() as Node
				hits.append("%s/%s n%s" % [col.get_parent().name if col and col.get_parent() else "?", col.name if col else "?", c.get_normal().snapped(Vector3.ONE * 0.1)])
			print("  hits: %s; floor %s wall %s" % [", ".join(hits), player.is_on_floor(), player.is_on_wall()])
			_tour.stuck = int(_tour.stuck) + 1
			_tour.back = [player.global_position, player.rotation.y + PI, Combatant.now()]
			return
		_tour.last = player.global_position
		_tour.since = Combatant.now()


## Test (--slope-test N): creases at the feet of slopes in the hero's zone: boulders standing
## on a slope (a cylinder against rising ground). For each of N, the hero comes from 4 m below,
## aimed at the boulder's uphill flank, walks into the gap for 2 s, then turns and walks away for
## 1 s. Prints how deep his feet got under the ground and how far he got away.
var _sl := {}


func _slope_test() -> void:
	if _sl.has("done"):
		return
	if _sl.is_empty():
		var spots := []
		var here := zones.cell_of(player.global_position)
		for z in zones.zones.values():
			if z.scatter == null or z.cell != here:
				continue
			var cyls := []
			for body: StaticBody3D in z.scatter.find_children("TreeCollision*", "StaticBody3D", true, false):
				for o in body.get_shape_owners():
					cyls.append([body.shape_owner_get_shape(o, 0), (body.global_transform * body.shape_owner_get_transform(o)).origin])
			for cs: Array in cyls:
				if not (cs[0] is CylinderShape3D) or (cs[0] as CylinderShape3D).height > 3.5:
					continue                       # (tree trunks are 4 m tall)
				var p: Vector3 = cs[1]
				if Vector2(p.x - player.global_position.x, p.z - player.global_position.z).length() > 220.0:
					continue                       # (in the zone that is loaded round him)
				var g := Vector2(World.height_at(p.x + 1.0, p.z) - World.height_at(p.x - 1.0, p.z), World.height_at(p.x, p.z + 1.0) - World.height_at(p.x, p.z - 1.0)) / 2.0
				var ang := rad_to_deg(atan(g.length()))
				if ang > 20.0:
					spots.append([p, -g.normalized(), (cs[0] as CylinderShape3D).radius, ang])
		spots.sort_custom(func(a, b): return a[3] > b[3])
		_sl = {"spots": spots.slice(0, int(args["slope-test"]) if str(args["slope-test"]).is_valid_int() else 12), "k": -1, "t": 0.0, "phase": 0, "trapped": 0, "deep_n": 0}
		print("SLOPE %d boulders on slopes, steepest %s" % [spots.size(), spots.slice(0, 5).map(func(x): return snappedf(x[3], 1))])
	var t := Combatant.now()
	if int(_sl.k) < 0 or (int(_sl.phase) == 2 and t - float(_sl.t) > 1.0):
		if int(_sl.k) >= 0:
			var away := Vector2(player.global_position.x - (_sl.mark as Vector3).x, player.global_position.z - (_sl.mark as Vector3).z).length()
			print("SLOPE %d (%.0f deg): deepest %.2f m under, away %.2f m, unsunk %d%s" % [_sl.k, _sl.spots[_sl.k][3], _sl.deep, away, player.unsunk, "  TRAPPED" if away < 0.4 else ""])
			if away < 1.2:
				var hits := []
				for ci in player.get_slide_collision_count():
					var c := player.get_slide_collision(ci)
					var col := c.get_collider() as Node
					hits.append("%s:%s n%s at%s" % [col.name if col else "?", (c.get_collider_shape() as CollisionShape3D).shape.get_class() if c.get_collider_shape() is CollisionShape3D else "?", c.get_normal().snapped(Vector3.ONE * 0.01), (c.get_position() - player.global_position).snapped(Vector3.ONE * 0.01)])
				var sp0: Array = _sl.spots[_sl.k]
				print("   floor %s wall %s ceil %s vel %s; boulder at %s r %.2f; hero %s ground %.2f; hits %s" % [player.is_on_floor(), player.is_on_wall(), player.is_on_ceiling(), player.velocity.snapped(Vector3.ONE * 0.1),
					(sp0[0] - player.global_position).snapped(Vector3.ONE * 0.01), sp0[2], player.global_position.snapped(Vector3.ONE * 0.01), World.height_at(player.global_position.x, player.global_position.z), ", ".join(hits)])
			if away < 0.4:
				_sl.trapped = int(_sl.trapped) + 1
			if float(_sl.deep) > 0.1:
				_sl.deep_n = int(_sl.deep_n) + 1
		_sl.k = int(_sl.k) + 1
		if int(_sl.k) >= (_sl.spots as Array).size():
			player.auto_forward = false
			_sl["done"] = true
			print("SLOPE done: %d sunk, %d trapped of %d; unsunk %d" % [_sl.deep_n, _sl.trapped, (_sl.spots as Array).size(), player.unsunk])
			return
		var sp: Array = _sl.spots[_sl.k]
		var dn: Vector2 = sp[1]
		var side := Vector2(-dn.y, dn.x) * (float(sp[2]) + 0.3) * (1.0 if int(_sl.k) % 2 == 0 else -1.0)
		var goal: Vector3 = sp[0] + Vector3(side.x - dn.x * 0.5, 0, side.y - dn.y * 0.5)
		var at: Vector3 = sp[0] + Vector3(dn.x, 0, dn.y) * 4.0
		at.y = World.height_at(at.x, at.z) + 0.2
		player.global_position = at
		player.velocity = Vector3.ZERO
		var to := goal - at
		player.rotation.y = atan2(-to.x, -to.z)
		player.auto_forward = true
		_sl.phase = 1
		_sl.t = t
		_sl.deep = 0.0
		return
	_sl.deep = maxf(float(_sl.deep), World.height_at(player.global_position.x, player.global_position.z) - player.global_position.y)
	if int(_sl.phase) == 1 and t - float(_sl.t) > 2.0:
		_sl.phase = 2
		_sl.t = t
		_sl.mark = player.global_position
		player.rotation.y += PI


## Test (--kite): the hero runs through the maze to a far cell, then another; the nearest
## monsters chase. A chaser free to move (not frozen, not in reach) that made under 0.5 m in a
## second is reported STUCK with where it stands and where its way leads.
func _kite_test() -> void:
	var dg: Dungeon = World.dungeon
	var nodes: Array = dg.plan.nodes
	var cells := mini(nodes.size(), (dg.plan.links as Array).size())
	if _frame == 60:
		var near := World.enemies.filter(func(e): return is_instance_valid(e) and not e.stats.dead and e.rank != "boss")
		near.sort_custom(func(a, b): return a.global_position.distance_to(player.global_position) < b.global_position.distance_to(player.global_position))
		for e: Enemy in near.slice(0, 4):
			e.engage()
	if _frame < 60:
		return
	var hp := player.global_position
	if not _kite_goal.is_finite() or Vector2(hp.x - _kite_goal.x, hp.z - _kite_goal.z).length() < 2.0:
		var best := -1
		var bd := 0.0
		for i in cells:
			var g := dg.to_global(Vector3(nodes[i].x, 0, nodes[i].y))
			var d := g.distance_to(hp) * randf_range(0.6, 1.0)
			if d > bd:
				bd = d
				best = i
		_kite_goal = dg.to_global(Vector3(nodes[best].x, 0, nodes[best].y))
	var w := dg._grid_way(dg.to_local(hp), dg.to_local(_kite_goal), _kite_goal) - hp     # (the grid: the same with --maze-rock-only)
	w.y = 0.0
	# Every 8 s it stops and looks back for 2 s (kiting: the statues freeze while seen).
	var back := (_frame / 60) % 10 >= 8
	if back:
		var near: Enemy = null
		for e: Enemy in World.enemies:
			if is_instance_valid(e) and e.state == Enemy.State.CHASE and (near == null or e.global_position.distance_to(hp) < near.global_position.distance_to(hp)):
				near = e
		if near:
			var d := near.global_position - hp
			player.rotation.y = atan2(-d.x, -d.z)
	elif w.length() > 0.1:
		player.rotation.y = atan2(-w.x, -w.z)
	player.auto_forward = not back
	player.stats.hp = player.stats.max_hp              # (kiting, not dying)
	if _frame % 60 != 0:
		return
	var chasing := 0
	for e: Enemy in World.enemies:
		if not is_instance_valid(e) or e.stats.dead or e.state != Enemy.State.CHASE:
			continue
		chasing += 1
		var was: Vector3 = _kite_seen.get(e, Vector3.INF)
		_kite_seen[e] = e.global_position
		var dist := e.global_position.distance_to(hp)
		var run: int = _kite_seen.get(str(e.get_instance_id()), 0)
		if was.is_finite() and not e._statue_still and dist > 3.5 and e.global_position.distance_to(was) < 0.5 and not e.stats.stunned():
			run += 1
		else:
			run = 0
		_kite_seen[str(e.get_instance_id())] = run
		if run >= 3:
			_kite_stuck += 1
			var hits := []
			for i in e.get_slide_collision_count():
				var c := e.get_slide_collision(i)
				hits.append("%s" % (c.get_collider() as Node).name if c.get_collider() is Node else "?")
			print("  pushing %s, velocity %s" % [hits, Vector2(e.velocity.x, e.velocity.z).snapped(Vector2.ONE * 0.1)])
			var way := dg.way_to(e.global_position, hp)
			print("STUCK %ds f%d %s at %s dist %.1f way %s (%.1f m) sdf %.2f" % [run, _frame, e.kind, dg.to_local(e.global_position).snapped(Vector3.ONE * 0.1),
				dist, dg.to_local(way).snapped(Vector3.ONE * 0.1), way.distance_to(e.global_position), dg.sdf(Vector2(dg.to_local(e.global_position).x, dg.to_local(e.global_position).z))])
	# Frozen statues the camera can't see (a ray from the camera to its chest and head hits rock).
	var cam := get_viewport().get_camera_3d()
	var space := get_world_3d().direct_space_state
	for e: Enemy in World.enemies:
		if not is_instance_valid(e) or e.stats.dead or e.state != Enemy.State.CHASE or not e._statue_still:
			continue
		_kite_frozen += 1
		var seen := false
		for h in [1.0, 1.6]:
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, e.global_position + Vector3(0, h, 0), 1, [e.get_rid(), player.get_rid()])
			if space.intersect_ray(q).is_empty():
				seen = true
		if not seen:
			_kite_false += 1
			print("UNSEEN-FROZEN f%d at %s dist %.1f" % [_frame, dg.to_local(e.global_position).snapped(Vector3.ONE * 0.1), e.global_position.distance_to(hp)])
	if _frame % 300 == 0:
		print("KITE f%d chasing %d stuck %d hero %s frozen %d of them unseen %d" % [_frame, chasing, _kite_stuck, dg.to_local(hp).snapped(Vector3.ONE), _kite_frozen, _kite_false])


var _jt := {}


## Test (--jump-test): running jumps with the keys pressed for real: how high, how long, how far,
## the way kept with other keys pressed in the air, a jump asked for just before landing, the
## camera back behind him.
func _jump_test() -> void:
	var p := player
	if _frame == 40:
		_jt = {"n": 0, "up": false, "cam0": 1.5}
		p.cam_follow = true
		p.cam_yaw = 1.5
		Input.action_press("move_forward")
		if args.has("jump-sprint"):
			Input.action_press("sprint")           # (the shaman: as the wolf, seen from the side)
			p.cam_follow = false
	if _frame < 60 or _frame > 400:
		return
	if _frame == 60 or (_jt.n == 2 and not _jt.up and _frame == 260):
		if _jt.n == 2:
			Input.action_release("move_forward")
			Input.action_release("strafe_left")
		print("JUMPTEST camera %.2f -> %.2f rad" % [_jt.cam0, p.cam_yaw])
	if (_frame == 62 or _frame == 330) and not _jt.up:
		Input.action_press("jump")
	if _frame == 65 or _frame == 333:
		Input.action_release("jump")
	if args.has("jump-sprint") and p._wolf and _frame % 4 == 0 and _frame < 130:
		print("JUMPTEST f%d wolf %s, on the floor %s, speed %.1f" % [_frame, p._wolf.anim._state, p.is_on_floor(), Vector2(p.velocity.x, p.velocity.z).length()])
	var floor_ := p.is_on_floor()
	if not floor_ and not _jt.up and p.velocity.y > 1.0:
		_jt.merge({"up": true, "t": Combatant.now(), "y": p.global_position.y, "top": 0.0, "at": p.global_position, "v": p.velocity, "again": false}, true)
		if _jt.n == 0 and not args.has("jump-sprint"):
			Input.action_release("move_forward")
			Input.action_press("strafe_left")        # (must not change his way)
	if _jt.up:
		_jt.top = maxf(_jt.top, p.global_position.y - _jt.y)
		if _jt.n == 0 and p.velocity.y < -6.3 and not _jt.again:
			_jt.again = true
			Input.action_press("jump")
		if floor_ or (_jt.again and p.velocity.y > 1.0):
			var d: Vector3 = p.global_position - _jt.at
			var v: Vector3 = _jt.v
			print("JUMPTEST jump %d: %.2f m high, %.2f s, %.1f m far, off its way by %.0f deg%s" % [_jt.n, _jt.top, Combatant.now() - _jt.t, Vector2(d.x, d.z).length(),
				rad_to_deg(Vector2(d.x, d.z).angle_to(Vector2(v.x, v.z))) if Vector2(d.x, d.z).length() > 0.3 else 0.0, ", straight into the next" if not floor_ else ""])
			_jt.up = false
			_jt.n += 1
			Input.action_release("jump")


## Test (--side-test T): drives a side quest through in the start zone (SideQuests).
## --birds --birds-test: into the woods, hit by a bird, then the three ways to be clean again ("BIRDS").
var _bt := 0
var _bt_at := 0
func _birds_test() -> void:
	var z := zones.zone_at(player.global_position)
	if z == null or _frame < 40:
		return
	var b := z.scatter.get_node_or_null("Birds") as Birds
	var go := func(w: Vector3) -> void:
		w.y = World.height_at(w.x, w.z) + 0.3
		player.global_position = w
		player.velocity = Vector3.ZERO
	match _bt:
		0:
			# A clearing among trees: the spot with the most of them between 12 and 45 m, none within 7.
			var best := Vector3.ZERO
			var most := -1
			for i in range(0, b.trees.size(), maxi(1, b.trees.size() / 60)):
				var c: Vector3 = b.trees[i][2] + Vector3(11, 0, 0)
				var n := 0
				for t: Array in b.trees:
					var d := (t[2] as Vector3).distance_to(c)
					if d < 7.0:
						n = -999
					elif d > 12.0 and d < 45.0:
						n += 1
				if n > most and z.terrain.normal_at(c.x, c.z).y > 0.97 and is_nan(World.zones.water_level(c.x + z.position.x, c.z + z.position.z)):
					most = n
					best = c
			print("BIRDS %d trees, %d about the spot; perches %s" % [b.trees.size(), most, b.trees[0][1].size()])
			go.call(b.position_of(best))
			_bt = 1
			_bt_at = _frame
		1:
			if player.soiled:
				print("BIRDS soiled after %d frames; head %.2f m over its bone; worn %s" % [_frame - _bt_at, player.model.head_height(), player.equipped.get("head", {}).get("name", "nothing")])
				_bt = 2
				_bt_at = _frame
		2:
			if _frame == _bt_at + int(args.get("birds-hold", 5)):
				if player.equipped.has("head"):
					var i := player.bag.size()
					player.unequip("head")
					var off := player.soiled
					player.soil(true)
					player.equip(i)
					print("BIRDS head gear off: soiled %s; dirty bareheaded, then on: soiled %s" % [off, player.soiled])
				player.soil(true)
				# Along the shore of the nearest water: 0.6 m deep, then 1.2 m.
				var at := {}
				for r in range(5, 600, 3):
					for a in 24:
						var w := player.global_position + Vector3(cos(a * TAU / 24.0), 0, sin(a * TAU / 24.0)) * r
						var l := World.zones.water_level(w.x, w.z)
						if is_nan(l):
							continue
						var deep := l - World.height_at(w.x, w.z)
						for want: float in [0.6, 1.2]:
							if absf(deep - want) < 0.12 and not at.has(want):
								at[want] = w
					if at.size() == 2:
						break
				set_meta("bt", at)
				print("BIRDS water at %s" % at)
				_bt = 3
				_bt_at = _frame
		3:
			var at: Dictionary = get_meta("bt")
			if _frame == _bt_at + 1 and at.has(0.6): go.call(at[0.6])
			if _frame == _bt_at + 20:
				print("BIRDS in %.2f m of water: soiled %s" % [World.zones.water_level(player.global_position.x, player.global_position.z) - player.global_position.y, player.soiled])
				if at.has(1.2): go.call(at[1.2])
			if _frame == _bt_at + 40:
				print("BIRDS in %.2f m of water: soiled %s" % [World.zones.water_level(player.global_position.x, player.global_position.z) - player.global_position.y, player.soiled])
				_bt = 4


func _side_test(t: String) -> void:
	var z := zones.zone_at(Vector3(Game.home.x * Terrain.SIZE, 0, Game.home.y * Terrain.SIZE))
	if z == null or z.spawner == null:
		return
	var sp := z.spawner
	var st := z.settlement
	var tp := func(w: Vector3) -> void:
		w.y = World.height_at(w.x, w.z) + 0.5
		player.global_position = w
	var kill := func(tag: String) -> void:
		for e in World.enemies:
			if is_instance_valid(e) and e.quest_tag == tag and not e.stats.dead:
				e.stats.take_damage(10000000, false, player.stats)
	var key := Quests.key_of(z.cell)
	var node := func(n: String) -> Node3D: return sp.side.get(n) as Node3D
	var f := _frame
	match t:
		"bottle":
			if f == 40: tp.call(node.call("bottle").global_position + Vector3(0.3, 0, 0))
			if f == 90: tp.call(node.call("treasure").global_position + Vector3(1.5, 0, 1.5))
			if f == 170 and (node.call("treasure") as SideQuests.Treasure).chest: tp.call((node.call("treasure") as SideQuests.Treasure).chest.global_position + Vector3(0, 0, 1.6))
		"soldier":
			if f == 40: tp.call(node.call("soldier").global_position + Vector3(2.0, 0, 0))
			if f == 110: tp.call(st.to_global(Vector3(9.5, 0, -1.0)))
		"idol":
			if f == 40: tp.call(node.call("idol").global_position + Vector3(0.6, 0, 0))
			if f == 120: kill.call("idol@" + key)
			if f == 160: tp.call(st.to_global(Settlement.WIZARD_AT + Vector3(1.5, 0, 0)))
		"wrappings":
			if f == 40: tp.call(node.call("altar").global_position + Vector3(0, 0, 1.6))
			if f == 120 and (node.call("altar") as SideQuests.Altar).servant: (node.call("altar") as SideQuests.Altar).servant.stats.take_damage(10000000, false, player.stats)
			if f == 160: tp.call(st.to_global(Settlement.WIZARD_AT + Vector3(1.5, 0, 0)))
		"hides":
			var lw := st.crafters.filter(func(c): return c.trade == "leatherworker")
			var la: Vector3 = (lw[0].at as Vector3) if not lw.is_empty() else Settlement.TANNER_AT
			if f == 40: tp.call(st.to_global(Settlement.TANNER_AT + Vector3(1.5, 0, 0)))       # (nothing from the tanner)
			if f == 85: tp.call(st.to_global(la + Vector3(1.0, 0, 1.0)))
			if f == 100:
				var q := player.quests.find_quest("hides", key)
				for k in 20:
					if not q.is_empty() and int(q.have) < int(q.need):
						var e := SideQuests.spawn(z, String(q.kind), 3, player.global_position + Vector3(12, 0, 0), "")
						e.stats.take_damage(10000000, false, player.stats)
			if f == 140: tp.call(st.to_global(la + Vector3(12, 0, 0)))
			if f == 170: tp.call(st.to_global(la + Vector3(1.0, 0, 1.0)))
		"ore":
			var bs := st.crafters.filter(func(c): return c.trade == "blacksmith")
			if f == 40 and not bs.is_empty(): tp.call(st.to_global(Vector3(bs[0].at) + Vector3(1.0, 0, 1.0)))
			if f == 90: tp.call(node.call("mine").to_global(Vector3(0, 0, 14)))
			if f == 150: kill.call("ore@" + key)
			if f == 190: tp.call((node.call("mine") as SideQuests.Mine)._ore.global_position + Vector3(0.8, 0, 0))
			if f == 230 and not bs.is_empty(): tp.call(st.to_global(Vector3(bs[0].at) + Vector3(12, 0, 0)))
			if f == 260 and not bs.is_empty(): tp.call(st.to_global(Vector3(bs[0].at) + Vector3(1.0, 0, 1.0)))
		"marks-new", "marks-done":     # (a picture: the board and the merchant with "!", or with "?")
			if f == 40:
				player.quests.active.clear()
				tp.call(st.to_global(Vector3(0, 0, -9)))
				if t == "marks-done":
					player.visit_inn(z)
					SideQuests.greet(st, player, "merchant", "M")
					for q in player.quests.active:
						q.have = q.need
		"marks":
			# The quest marks: as found, with the town's quests taken, then done ("MARKS").
			var marks := func(what: String) -> void:
				SideQuests.town_marks(st, player)
				var got := []
				for n in st.find_children("QuestMark", "", true, false):
					if (n as QuestMark).text != "":
						got.append("%s %s" % [String(n.get_parent().get("title")) + " " + String(n.get_parent().get("role")) if n.get_parent() is Villager else "Board", n.text])
				print("MARKS %s: %s; %d from the town, %d given" % [what, ", ".join(got), player.quests.town_quests(), player.quests.given_quests()])
			if f == 40:
				player.quests.active.clear()
				tp.call(st.to_global(Vector3(0, 0, -6)))
			if f == 60: marks.call("nothing taken yet")
			if f == 62:
				player.visit_inn(z)
				marks.call("board visited")
				SideQuests.greet(st, player, "merchant", "M")
				marks.call("the merchant's taken")
				SideQuests.greet(st, player, String(SideQuests.pelt_buyer(st)[0]), String(SideQuests.pelt_buyer(st)[1]))
				marks.call("the pelt buyer's taken")
				for q in player.quests.active:
					q.have = q.need
				marks.call("all done")
				player.add_item(SideQuests.item("Sack of Iron Ore", "iron_ore", 5, ""))
				player.add_item(SideQuests.item("Cursed Idol", "cursed_idol", 5, ""))
				marks.call("ore and idol in the bags")
				player.visit_inn(z)
				marks.call("handed in at the board")
				print("MARKS farms: %s; soldier %s" % [z.farms.size(), node.call("soldier") != null])
		"limit":
			# The town's quests, round after round (the board, everyone asked, all but one done): never more than allowed.
			if f != 60: return
			player.quests.active.clear()
			player.stats.max_hp = 1000000
			player.stats.hp = 1000000
			var kc := node.call("kidnap") as SideQuests.KidnapCamp
			var list := func() -> String: return ", ".join(player.quests.active.map(func(q): return String(q.title)))
			for turn in 9:
				player.bag.clear()
				var on: Dictionary = player.quests.town_plan(z)
				print("LIMIT %d on offer: %s" % [turn, on])
				player.visit_inn(z)
				var left: Array = player.quests.town_plan(z).given
				print("LIMIT   board: %s%s" % [list.call(), "" if left == on.given else " VANISHED %s -> %s" % [on.given, left]])
				for c: Array in [["merchant", "M", "caravan"], ["blacksmith", "B", "ore"], [SideQuests.pelt_buyer(st)[0], SideQuests.pelt_buyer(st)[1], "hides"], ["mother", "", "kidnap"]]:
					var was: Array = player.quests.town_plan(z).given
					var n := player.quests.active.size()
					if c[0] != "mother":
						SideQuests.greet(st, player, c[0], c[1])
					elif "kidnap" in was and kc:
						kc.ask(player, st.get_node("Mother"))
					var now: Array = player.quests.town_plan(z).given
					var took := player.quests.active.size() > n
					print("LIMIT   %s: %s%s" % [c[0], "gives" if took else "no quest", "" if now == was.filter(func(t): return t != c[2]) and took == (c[2] in was) else " VANISHED %s -> %s" % [was, now]])
				if turn == 0:
					player.quests.take_find("bottle", z, "A message in a bottle", 3)
				print("LIMIT   asked: %s; town %d, townsfolk %d%s" % [list.call(), player.quests.town_quests(), player.quests.given_quests(),
					"" if player.quests.town_quests() <= Quests.TOWN_LOG and player.quests.given_quests() <= Quests.GIVEN_LOG else " TOO MANY"])
				if args.has("one-round"):        # (left open: their colours in the tracker and on the map)
					player.quests_changed.emit()
					return
				for q in player.quests.active.duplicate():
					if q == player.quests.active.back() and turn % 2 == 0: continue
					q.have = q.need
					if String(q.get("find", "")) in Quests.GIVEN:
						player.quests.active.erase(q)
						player.quests.set_find(String(q.find), key, "done")
		"mine-look":
			# The old mine by day, the hero --side-dist m before it, --side-from DEG off its middle line.
			if f == 40 and node.call("mine"):
				var mr := node.call("mine") as Node3D
				var ma := deg_to_rad(float(args.get("side-from", 0)))
				tp.call(mr.to_global(Vector3(sin(ma), 0, cos(ma)) * float(args.get("side-dist", 11))))
				var md := mr.global_position - player.global_position
				player.rotation.y = atan2(-md.x, -md.z)
				print("MINE at %s yaw %.2f, %d m from the town" % [mr.global_position.snapped(Vector3.ONE * 0.1), mr.rotation.y, Vector2(mr.position.x, mr.position.z).length()])
			elif f == 40:
				print("MINE none in this zone; planned %s" % [z.mine])
		"pirates-look":
			# The pirates' ship, the hero --side-at X,Z beside it (x along it to its bow, z out from its torn side), facing it.
			if f == 40:
				var ps := node.call("pirates") as PirateShip
				if ps == null:
					print("PIRATES none in zone %s (%s)" % [key, z.type])
					return
				var pa: PackedStringArray = String(args.get("side-at", "4,24")).split(",")
				tp.call(ps.zone.position + ps.to_local2(Vector2(float(pa[0]), float(pa[1]))))
				var pd := ps.goal() - player.global_position if not args.has("side-yaw") else Vector3(0, 0, 0)
				player.rotation.y = atan2(-pd.x, -pd.z) if not args.has("side-yaw") else deg_to_rad(float(args["side-yaw"]))
				print("PIRATES %s (%s) ship at %s yaw %.2f, %d m from the town, sea %.1f m, crew %d" % [key, z.type, ps.global_position.snapped(Vector3.ONE * 0.1), ps.rotation.y, Vector2(ps.position.x, ps.position.z).length(), z.terrain.sea_distance(ps.position.x, ps.position.z), ps.crew.size()])
		"pirates":
			var ps := node.call("pirates") as PirateShip
			if ps == null:
				return
			if f == 1 or f == 30:
				player.quests.active.clear()
				for k: String in Quests.GIVEN:
					if k != "pirates":
						player.quests.set_find(k, key, "done")
			if f == 40: tp.call(st.to_global(PirateShip.FISHER_AT + Vector3(1.5, 0, 1.0)))
			if f == 60: print("PIRATES mark '%s', asked: %s" % [SideQuests.mark_of(st, player, "fisherman"), player.quests.find_quest("pirates", key)])
			if f == 90: tp.call(ps.goal() + Vector3(0, 0, 0))
			if f == 130:
				print("PIRATES crew: %s" % [ps.crew.map(func(e): return "%s %d hp %d %.1f m party %d" % [e.stats.display_name, e.stats.level, e.stats.max_hp, e.global_position.distance_to(player.global_position), e.group.size()])])
				for e: Enemy in ps.crew.slice(0, 3): e.stats.take_damage(10000000, false, player.stats)
			if f == 145: print("PIRATES three down: %s" % [player.quests.find_quest("pirates", key)])
			if f == 150: kill.call("pirates@" + key)
			if f == 160: tp.call(st.to_global(PirateShip.FISHER_AT + Vector3(14, 0, 0)))
			if f == 185: print("PIRATES mark '%s'" % SideQuests.mark_of(st, player, "fisherman"))
			if f == 190: tp.call(st.to_global(PirateShip.FISHER_AT + Vector3(1.5, 0, 1.0)))
			if f == 220: print("PIRATES state '%s', mark '%s'" % [player.quests.find_state("pirates", key), SideQuests.mark_of(st, player, "fisherman")])
		"wreck-look":
			# The wreck by day, the hero a few metres off it, facing it (--side-from DEG: from where).
			if f == 40:
				var wr := node.call("wreck") as Node3D
				var wa := deg_to_rad(float(args.get("side-from", 40)))
				tp.call(wr.to_global(Vector3(cos(wa), 0, sin(wa)) * 5.0))
				var wd := wr.global_position - player.global_position
				player.rotation.y = atan2(-wd.x, -wd.z)
			if f == 60 and args.has("side-quests"):
				# Several quests with a way at once: each its own colour.
				for n: String in sp.side:
					var sn := sp.side[n] as Node3D
					player.quests.active.append({"find": "test_" + n, "kind": "-", "zone": key, "title": "Test " + n, "have": 0, "need": 1, "level": 1, "goal": [sn.global_position.x, sn.global_position.z]})
				player.quests_changed.emit()
		"caravan":
			if f == 40: tp.call(st.to_global(Settlement.MERCHANT_AT + Vector3(1.5, 0, 1.0)))
			if f == 90: tp.call(node.call("wreck").global_position + Vector3(10, 0, 0))
			if f == 150: kill.call("caravan@" + key)
			if f in [170, 185, 200, 215]:
				var w := node.call("wreck") as SideQuests.Wreck
				tp.call(w.crates[[2, 0, 3, 1][(f - 170) / 15]].global_position + Vector3(0.5, 0, 0))
			if f == 240: tp.call(st.to_global(Settlement.MERCHANT_AT + Vector3(12, 0, 0)))
			if f == 270: tp.call(st.to_global(Settlement.MERCHANT_AT + Vector3(1.5, 0, 1.0)))
		"silence":
			# A Goblin Hexer 11 m off, Stone Shock on it (with --casts stone_shock@F --dmg-log): no bolts for 4 s if it was casting.
			if f == 40:
				var hx := SideQuests.spawn(z, "goblin_hexer", player.stats.level, player.global_position - player.global_basis.z * (5.0 if args.has("counter") else 11.0), "")
				hx.stats.max_hp = 100000
				hx.stats.hp = 100000
				hx.engage(false)
				player.set_target(hx)
				for k in int(args.get("side-more", 0)):          # (--side-more N: others beside it)
					SideQuests.spawn(z, "goblin_hexer", player.stats.level, hx.global_position + player.global_basis.x * (2.5 * (k + 1)), "")
			if args.has("counter") and f > 40 and player.target and not player.has_meta("countered"):
				# (--counter, a mage: Fire Bolt begun, then Counterspell as soon as the hexer is half through a spell; pressed again with it idle)
				var hc: Dictionary = player.target._cast
				var spell := player.ability_by_id("counterspell")
				if not hc.is_empty() and Combatant.now() - float(hc.start) > 0.4:
					player.set_meta("countered", true)
					player.loadout[0] = "fire_bolt"
					player.loadout[1] = "counterspell"
					player.use_ability(1)
					var own := String(player.casting.get("a", {}).get("id", "-"))
					var mana := player.stats.mana
					player.use_ability(2)
					print("COUNTER f%d own cast %s -> %s, its spell %s -> '%s', mana -%d, cooldown %.1f, locked %s" % [f, own, player.casting.get("a", {}).get("id", "-"), hc.get("name"), player.target._cast.get("name", "-"),
						mana - player.stats.mana, float(player.cooldowns.get("counterspell", 0.0)) - Combatant.now(), player.target._locked.keys()])
			if player.has_meta("countered") and player.cooldowns.has("counterspell") and player.target and player.target._cast.is_empty():
				var left := player.stats.mana
				player.cooldowns.erase("counterspell")
				player.gcd_until = 0.0
				player.use_ability(2)
				print("COUNTER on one casting nothing: '%s', mana -%d, on cooldown %s" % [player.ability_problem(player.ability_by_id("counterspell")), left - player.stats.mana, player.cooldowns.has("counterspell")])
			if f % 10 == 0 and player.target:
				print("SILENCE f%d t=%.2f casts %s locked %s dist %.1f %s" % [f, Combatant.now(), player.target._cast.get("name", "-"), player.target._locked, player.target.global_position.distance_to(player.global_position), player.target.stats.buffs.keys()])
		"raid-run":
			# The hero leaves the raided farm: the raiders keep after him (Farm.RAID_LEASH).
			if z.farms.is_empty():
				return
			var rf: Vector3 = z.to_global(Vector3(z.farms[0].pos))
			var out := (Vector3(z.position.x, 0, z.position.z) - rf).normalized()
			if f == 40: tp.call(rf + out * 22.0)
			if f == 70: tp.call(rf + out * 75.0)
			if f >= 60 and f % 60 == 0:
				print("RAIDRUN t %.1f" % Combatant.now(), " ", z.enemies.filter(func(e): return is_instance_valid(e) and e.quest_tag.begins_with("raid@")).map(func(e):
					return "%s home %d m hero %d m" % [Enemy.State.keys()[e.state], e.global_position.distance_to(e.home), e.global_position.distance_to(player.global_position)]))
		"raid":
			if f == 40 and not z.farms.is_empty():
				var fp: Vector3 = z.to_global(Vector3(z.farms[0].pos))
				tp.call(fp + (Vector3(z.position.x, 0, z.position.z) - fp).normalized() * 22.0)
			if f % 15 == 0 and f >= 45:
				for n in get_tree().get_nodes_in_group("farms"):
					var rh := n as Farm
					if rh and rh.index == 0 and rh._zone() == z:
						print("RAIDDOOR f%d t %.1f door %.1f: %s" % [f, Combatant.now(), rh.house._swing, [rh._man, rh._wife].map(func(v): return "%s%s %.1f m from it, %.2f over the ground" % ["in" if rh.house.indoors(v.position) else "out", "" if v.visible else " hidden", rh.house.door_dist(v.position), v.position.y - z.terrain.height_at(v.position.x, v.position.z)])])
			if args.has("raid-away") and f == 100: tp.call(player.global_position + Vector3(260, 0, 120))      # (the way back to it on the minimap)
			if f == int(args.get("raid-kill", 130)): kill.call("raid@%s:0" % key)
			if f == int(args.get("raid-kill", 130)) + int(args.get("raid-pay", 40)):
				for n in get_tree().get_nodes_in_group("farms"):
					if n is Farm and (n as Farm).index == 0 and (n as Farm)._zone() == z:
						tp.call((n as Farm)._man.global_position + Vector3(2.0, 0, 0))
		"resume":
			# A save loaded with quests under way: what the zone made of them.
			if f in [60, 200]:
				var tr := node.call("treasure") as SideQuests.Treasure
				print("SIDEQ resume: treasure chest %s; quests %s" % [("at %s, opened %s, in the world %s" % [tr.chest.position.snapped(Vector3.ONE), tr.chest.opened, tr.chest.is_inside_tree()]) if tr and tr.chest else "none",
					player.quests.active.map(func(q): return "%s %s goal %s" % [q.title, q.get("pig", ""), q.get("goal", "-")])])
			if f == 60:
				for n: String in ["treasure", "wreck"]:
					print("SIDEQ %s is at %s" % [n, node.call(n).global_position if node.call(n) else "-"])
				for n in get_tree().get_nodes_in_group("farms"):
					print("SIDEQ farm %d of %s: %s, pigs %s" % [(n as Farm).index, (n as Farm)._key(), (n as Farm).farm_name, (n as Farm)._pigs().map(func(e): return e.pet_name)])
		"kidnap-drop":
			# The quest dropped with the child on its way home, taken again.
			var kc := node.call("kidnap") as SideQuests.KidnapCamp
			if f == 40: tp.call(st.to_global(Vector3(-5.0, 0, 7.0)))
			if f == 80: tp.call(kc.global_position + Vector3(20, 0, 0))
			if f == 120: kill.call("kidnap@" + key)
			if f == 140: tp.call(kc.child.global_position + Vector3(1.5, 0, 0))
			if f == 170: player.quests.active.erase(player.quests.find_quest("kidnap", key))
			if f == 172: tp.call(st.to_global(Vector3(-5.0, 0, 30.0)))
			if f == 200: tp.call(st.to_global(Vector3(-5.0, 0, 7.0)))
			if f == 240: tp.call(kc.global_position + Vector3(4, 0, 0))
			if f in [160, 175, 230, 300]:
				print("KIDNAP %d: child %s, quest %s" % [f, "%.1f m off" % kc.child.global_position.distance_to(player.global_position) if kc.child else "-", player.quests.find_quest("kidnap", key)])
		"kidnap":
			var kc := node.call("kidnap") as SideQuests.KidnapCamp
			if f == 40: tp.call(st.to_global(Vector3(-5.0, 0, 7.0)))
			if f == 90 and kc: tp.call(kc.global_position + Vector3(20, 0, 0))
			if f == 150: kill.call("kidnap@" + key)
			if f in [30, 145, 175, 235] and kc:
				print("KIDNAP %d: child %s (%s) %s, quest %s" % [f, kc.child_name, "boy" if kc.boy else "girl", "%.1f m off" % kc.child.global_position.distance_to(player.global_position) if kc.child else "-", player.quests.find_quest("kidnap", key)])
			if f == 180 and kc and kc.child: tp.call(kc.child.global_position + Vector3(1.5, 0, 0))
			if f == 240 and kc and kc.child:
				tp.call(st.to_global(Vector3(-5.0, 0, 12.0)))
				kc.child.position = st.to_local(player.global_position + Vector3(1.5, 0, 0))
				kc.child.position.y = z.terrain.height_at(kc.child.position.x, kc.child.position.z)
	if f in [80, 140, 200, 260, 330, 400]:
		print("SIDEQ %d: quests %s; bag %s; money %d; hp %d/%d" % [f, player.quests.active.filter(func(q): return q.has("find")).map(func(q): return "%s %d/%d %s" % [q.title, int(q.have), int(q.need), q.get("stage", "")]),
			player.bag.map(func(it): return it.name), player.money, player.stats.hp, player.stats.max_hp])


## Test: the flicker of the hero's clothes (--shimmer-test): the hero frozen, the camera turning a
## fraction of a pixel a picture; what changes back and forth from picture to picture (the second
## difference: steady movement cancels out) on the torso, in 1/255 of brightness.
func _shimmer_test() -> void:
	player.model.process_mode = Node.PROCESS_MODE_DISABLED
	player.cam_follow = false
	var yaw0 := player.cam_yaw
	for dist: float in [2.5, 4.0, 6.0, 8.0, 11.0, 15.0]:
		player.zoom = dist
		player.cam_yaw = yaw0
		for i in 25:
			await get_tree().process_frame
		var pics: Array[PackedByteArray] = []
		for i in 14:
			player.cam_yaw = yaw0 + deg_to_rad(0.35 * i)
			await RenderingServer.frame_post_draw
			var cam := get_viewport().get_camera_3d()
			var mid := cam.unproject_position(player.global_position + Vector3(0, 1.2, 0))
			var up := cam.unproject_position(player.global_position + Vector3(0, 1.45, 0))
			var r := absf(mid.y - up.y)
			var img := get_viewport().get_texture().get_image()
			var crop := img.get_region(Rect2i(int(mid.x - r * 0.7), int(mid.y - r), int(r * 1.4), int(r * 2.0)))
			if i == 0:
				_shimmer_size = crop.get_size()
				crop.save_png(String(args.shot).get_basename() + "_d%d.png" % int(dist * 10.0))
			else:
				crop = img.get_region(Rect2i(Vector2i(int(mid.x - r * 0.7), int(mid.y - r)), _shimmer_size))
			crop.convert(Image.FORMAT_L8)
			pics.append(crop.get_data())
		var sum := 0.0
		var big := 0
		var n := 0
		for i in range(1, pics.size() - 1):
			for k in mini(pics[i].size(), 60000):
				var d := absi(pics[i - 1][k] - 2 * pics[i][k] + pics[i + 1][k])
				sum += d
				big += int(d > 40)
				n += 1
		print("SHIMMER %.1f m: %.2f, strong %.2f%% (%dx%d)" % [dist, sum / n, 100.0 * big / n, _shimmer_size.x, _shimmer_size.y])
	print("SHIMMER done")


var _shimmer_size := Vector2i.ONE


## Test (--rock-test): the hero pressed against the nearest boulders and trunks from every side, where he
## stands (--pos): how often he can't move any way at all any more (hung on it).
func _rock_test() -> void:
	player.set_physics_process(false)
	var shapes: Array = []
	for b: StaticBody3D in get_tree().root.find_children("TreeCollision*", "StaticBody3D", true, false):
		for o in b.get_shape_owners():
			var at: Vector3 = (b.global_transform * b.shape_owner_get_transform(o)).origin
			if Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length() < 60.0:
				shapes.append([at, b.shape_owner_get_shape(o, 0), b])
	shapes.sort_custom(func(a, b): return (a[0] as Vector3).distance_to(player.global_position) < (b[0] as Vector3).distance_to(player.global_position))
	print("ROCK %d shapes; margin %s" % [shapes.size(), player.safe_margin])
	for mg: float in [0.001, World.BODY_MARGIN]:
		player.safe_margin = mg
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var boxed := 0
		var held := 0
		var n := 0
		var shown := 0
		for s: Array in shapes.slice(0, 12):
			var cy := s[1] as CylinderShape3D
			for k in 60:
				var a := rng.randf() * TAU
				var d := Vector3(cos(a), 0, sin(a))
				var p: Vector3 = s[0] + d * (cy.radius + 0.35 + rng.randf_range(-0.004, 0.02))
				p.y = World.height_at(p.x, p.z) + rng.randf_range(0.1, 0.9)
				player.global_position = p
				player.velocity = Vector3.ZERO
				for f in 12:
					var w := (-d).rotated(Vector3.UP, sin(k * 1.7) * 1.2) * 6.0
					player.velocity = Vector3(w.x, -3.0, w.z)
					player.move_and_slide()
				var was := player.global_position
				player.velocity = d * 6.0
				player.move_and_slide()
				n += 1
				if player.global_position.distance_to(was) < 0.01:
					held += 1
				player.global_position = was
				if player._boxed_in():
					boxed += 1
					if shown < 2:
						shown += 1
						print("  boxed: %.6v against r %.5f h %.5f at %.6v, body %.4v" % [was, cy.radius, cy.height, s[0], (s[2] as Node3D).global_position])
		print("ROCK margin %.3f: of %d, away refused %d, boxed in %d" % [mg, n, held, boxed])
	get_tree().quit()


var _border_at := []                 ## (test, --at-border) [cell, way out of it, ZoneBorder]


## Test (--view-tour NAME --views "X,Y,Z,TX,TY,TZ;..."): pictures NAME_0.png.. from each place (world;
## Y m over the ground there) towards another, the zones round both built. "h:X,Z,X2,Z2":
## the ground's heights from one place to the other instead, every 4 m.
func _view_tour(out: String, list: String) -> void:
	zones.streaming = false
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 4000.0
	add_child(cam)
	var no := 0
	for v in list.split(";", false):
		var line := v.begins_with("h:")
		var f := v.trim_prefix("h:").split_floats(",")
		var a := Vector2(f[0], f[1]) if line else Vector2(f[0], f[2])
		var b := Vector2(f[2], f[3]) if line else Vector2(f[3], f[5])
		for q in [a, b, a + Vector2(30, 0), a - Vector2(30, 0), a + Vector2(0, 30), a - Vector2(0, 30)]:
			zones.ensure(Vector2i((q / Terrain.SIZE).round()))
		if line:
			var hs := []
			for k in int(a.distance_to(b) / 4.0) + 1:
				var q := a.move_toward(b, k * 4.0)
				hs.append(snappedf(World.height_at(q.x, q.y), 0.1))
			print("HEIGHTS %s: %s" % [v, hs])
			continue
		player.global_position = Vector3(a.x, World.height_at(a.x, a.y) + 0.3, a.y)
		player.model.visible = false
		cam.global_position = Vector3(a.x, World.height_at(a.x, a.y) + f[1], a.y)
		cam.look_at(Vector3(b.x, World.height_at(b.x, b.y) + f[4], b.y))
		cam.make_current()
		for k in 40:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, no])
		no += 1
	print("VIEW-TOUR done")
	get_tree().quit()


## Test (--border-tour NAME, with --at-border): both zones built, then pictures NAME_0.png.. of the
## crossing: from the road before it, close by, from the side, along the border, from high up,
## back from the other zone, and where the border starts and ends.
func _border_tour(out: String) -> void:
	var cell: Vector2i = _border_at[0]
	var d: Vector2i = _border_at[1]
	var bd: ZoneBorder = _border_at[2]
	zones.ensure(cell)
	zones.ensure(cell + d)
	zones.streaming = false
	var o := Vector3(cell.x + d.x * 0.5, 0, cell.y + d.y * 0.5) * Terrain.SIZE
	var u := Vector3(absi(d.y), 0, absi(d.x))
	var n := -Vector3(d.x, 0, d.y)
	o += u * bd.cross
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 4000.0
	add_child(cam)
	# [where: aside, m inwards, m over the ground; what it looks at: aside, inwards, height]
	var views := [[2.0, 48.0, 3.0, 0.0, 0.0, 4.0], [1.0, 20.0, 2.2, 0.0, 0.0, 3.5], [34.0, 34.0, 7.0, 0.0, 0.0, 2.0], [70.0, 22.0, 3.0, 130.0, 0.0, 1.0],
		[-90.0, 110.0, 75.0, 20.0, 0.0, 0.0], [-3.0, -46.0, 3.0, 0.0, 0.0, 4.0],
		[-Terrain.HALF - bd.cross + 190.0, 90.0, 45.0, -Terrain.HALF - bd.cross, 0.0, 0.0], [Terrain.HALF - bd.cross - 190.0, 90.0, 45.0, Terrain.HALF - bd.cross, 0.0, 0.0]]
	for i in views.size():
		var v: Array = views[i]
		var at := o + u * float(v[0]) + n * float(v[1])
		var to := o + u * float(v[3]) + n * float(v[4])
		player.global_position = Vector3(at.x, World.height_at(at.x, at.z) + 0.3, at.z)
		player.model.visible = false
		cam.global_position = Vector3(at.x, World.height_at(at.x, at.z) + float(v[2]), at.z)
		cam.look_at(Vector3(to.x, (World.height_at(to.x, to.z) if absf(float(v[3])) > 1.0 else bd.cross_h) + float(v[5]), to.z))
		cam.make_current()
		for k in 25:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [out, i])
	print("BORDER-TOUR done")
	get_tree().quit()


## Test (--border-check R): every border within R zones of the middle: what it is, and the ground of
## the two zones beside each compared along the line (they must meet), and their water's level.
func _border_check(r: int, seed: int) -> void:
	var counts := {}
	for x in range(-12, 13):
		for y in range(-12, 13):
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var c := Vector2i(x, y)
				if not ZoneTypes.is_ocean(c, seed) and not ZoneTypes.is_ocean(c + d, seed):
					var st := ZoneBorder.between(c, c + d, seed).style
					counts[st] = int(counts.get(st, 0)) + 1
	print("BORDERS in 25 x 25 zones: %s" % counts)
	var terrains := {}
	var get_t := func(c: Vector2i) -> Terrain:
		if not terrains.has(c):
			var z := Zone.new()
			z.cell = c
			z.type = ZoneTypes.type_at(c, seed)
			z.info = ZoneTypes.TYPES[z.type]
			z.position = Vector3(c.x * Terrain.SIZE, 0, c.y * Terrain.SIZE)
			var t := Terrain.new()
			z.terrain = t
			z.add_child(t)
			var us := Time.get_ticks_usec()
			t.compute(hash([seed, c.x, c.y]), z, seed)
			print("zone %s %s: %.1f s" % [c, z.type, (Time.get_ticks_usec() - us) / 1e6])
			terrains[c] = t
		return terrains[c]
	for x in range(-r, r + 1):
		for y in range(-r, r + 1):
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
				var c := Vector2i(x, y)
				if maxi(x + d.x, y + d.y) > r or ZoneTypes.is_ocean(c, seed) or ZoneTypes.is_ocean(c + d, seed):
					continue
				var a: Terrain = get_t.call(c)
				var b: Terrain = get_t.call(c + d)
				var bd := ZoneBorder.between(c, c + d, seed)
				var worst := 0.0
				var at := 0.0
				var off := 0
				var wet := 0
				for i in Terrain.N:
					var ka := i * Terrain.N + Terrain.N - 1 if d.x == 1 else (Terrain.N - 1) * Terrain.N + i
					var kb := i * Terrain.N if d.x == 1 else i
					var df := absf(a.heights[ka] - b.heights[kb])
					off += int(df > 0.1)
					if df > worst:
						worst = df
						at = -Terrain.HALF + i * Terrain.STEP
					if not a._bwd.is_empty() and not b._bwd.is_empty() and minf(a._bwd[ka], b._bwd[kb]) < 0.0 and absf(a._bwl[ka] - b._bwl[kb]) > 0.02:
						wet += 1
				print("BORDER %s-%s %s %s corners %s: off by up to %.2f m at %.0f, %d of %d samples over 0.1; water unlike at %d" % [c, c + d, bd.lands, bd.style, bd.ends, worst, at, off, Terrain.N, wet])
	for t: Terrain in terrains.values():
		t.zone.free()
