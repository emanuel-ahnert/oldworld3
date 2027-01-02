class_name Player
extends CharacterBody3D
## The hero: WoW Classic style movement, camera and combat (design/game-design.md, section 5;
## design/mechanics.md; design/classes.md for the Warrior).
##   W/S forward/back, A/D turn (strafe while the right mouse button is held), Q/E strafe,
##   Space jump, Shift sprint, left drag orbit camera, right drag orbit + turn hero,
##   both buttons run forward, wheel zoom. Tab target, click target, right-click attack,
##   T auto-attack, 1–6 abilities (F and R also slots 5 and 6), G potion.

signal entered_town(town: String, zone: String)    ## walked in through the palisade (Settlement)
signal leveled_up(level: int)
signal level_banner(level: int, learned: Array)   ## new abilities and passives as text lines
signal message(text: String)
signal refused(text: String)          ## why a key pressed did nothing: only on the screen, not in the message log
## Loot picked up (the HUD's LootLog): an item's name and colour, or money (bronze, no text).
signal looted(text: String, color: Color, money: int)
signal speech(text: String)          ## an NPC speaking to him who isn't about (on screen 2 s longer than a message)
signal heard(who: String, text: String)   ## said in a speech bubble near him (the message log)
signal death_banner(lines: Array)   ## after waking up: what the death cost
signal saved_point                  ## something worth an autosave happened (checkpoint, death)
signal loadout_changed              ## the action bar's abilities changed (abilities menu)

const RUN_SPEED := 7.0
const SPRINT_FACTOR := 1.5          ## sprint = 10.5 m/s (on Shift)
const DAZE_TIME := 4.0              ## s of half speed after being dazed (hit from behind)
const STAMINA_TIME := 10.0          ## seconds of sprinting on a full bar
const SPRINT_MIN := 0.2             ## of the bar needed to start a sprint
const STAMINA_REFILL := 20.0        ## seconds to refill while moving; twice as fast standing still
const BACK_FACTOR := 0.64           ## (WoW: 4.5 of 7)
const TURN_SPEED := deg_to_rad(180.0)
## The jump, after WoW's: about 1.5 m high, 0.8 s in the air. In the air he keeps the way and speed
## he left the ground with, whatever is pressed (he can turn); from standing he drifts AIR_STEER m/s.
const JUMP_VELOCITY := 7.2
const GRAVITY := 18.0
const AIR_STEER := 2.5
const AIR_GRACE := 0.1              ## s off the ground (bumps, an edge) that don't count as in the air yet: he steers and can still jump
const JUMP_EARLY := 0.12            ## s before landing a jump key counts: he jumps again as he lands
const CAM_FOLLOW := 4.0             ## how fast the camera swings back behind him once he moves (1/s)
const MOUSE_SENS := 0.004
const ZOOM_MIN := 2.0
const ZOOM_MAX := 15.0
const MELEE_RANGE := 2.6            ## plus the target's radius
const GCD := 1.5
const BLINK_GCD := 0.5              ## the global cooldown after Blink with Improved Blink
const RANGED_MIN := 5.0              ## m: the bow shots need at least this much room
const OFF_GCD := ["battle_horn", "pet_attack", "counterspell"]      ## abilities outside the global cooldown: they neither wait for it nor start it
## Hunter passives (level 10). Master Marksman: the bow shots reach MARKSMAN_RANGE m further,
## start a MARKSMAN_GCD s global cooldown, and their arrows crit MARKSMAN_CRIT more often, for
## MARKSMAN_CRIT_DMG times as much.
const SHOTS := ["steady_shot", "venom_arrow", "multishot", "aimed_shot", "volley", "mark_prey"]
const MARKSMAN_RANGE := 8.0
const MARKSMAN_GCD := 1.0
const MARKSMAN_CRIT := 0.2
const MARKSMAN_CRIT_DMG := 1.3
## Survivalist: Bear Trap and First Aid on a SURVIVAL_CD s cooldown, the trap's bite
## SURVIVAL_TRAP times as strong, 1% of max health back every 3 s, melee hits SURVIVAL_MELEE
## times as strong and SURVIVAL_CRIT more likely to crit.
const SURVIVAL_CD := 10.0
const SURVIVAL_TRAP := 2.0
const SURVIVAL_MELEE := 1.3
const SURVIVAL_CRIT := 0.2
## Lone Wolf: with no beast out, LONE_WOLF_DAMAGE times the damage and LONE_WOLF_CRIT more crit.
const LONE_WOLF_DAMAGE := 1.2
const LONE_WOLF_CRIT := 0.15
const SWING := 2.6                  ## two-handed sword swing time

## Warrior abilities (design/classes.md, section 2.2). key: action bar slot (1-based).
const ABILITIES_WARRIOR := [
	{"id": "heavy_strike", "name": "Heavy Strike", "key": 2, "level": 1, "rage": 15, "cd": 0.0, "power": 50.0},
	{"id": "battle_horn", "name": "Battle Horn", "key": 5, "level": 1, "rage": 0, "cd": 30.0, "gain": 20},
	{"id": "overwhelm", "name": "Overwhelm", "key": 3, "level": 2, "rage": 5, "cd": 0.0, "power": 100.0},
	{"id": "thunder_clap", "name": "Thunder Clap", "key": 10, "level": 4, "rage": 20, "cd": 6.0, "power": 25.0},
	{"id": "charge", "name": "Charge", "key": 1, "level": 2, "rage": 0, "cd": 15.0, "gain": 15},
	{"id": "rend", "name": "Rend", "key": 9, "level": 2, "rage": 10, "cd": 0.0, "any_facing": true},
	{"id": "hamstring", "name": "Hamstring", "key": 6, "level": 6, "rage": 10, "cd": 0.0},
	{"id": "whirlwind", "name": "Whirlwind", "key": 7, "level": 12, "rage": 10, "cd": 60.0, "power": 40.0},
	{"id": "victory_rush", "name": "Victory Rush", "key": 4, "level": 5, "rage": 0, "cd": 0.0, "power": 50.0, "heal_pct": 0.05},
]
## Whirlwind: spins while rage lasts (WHIRL_RAGE per second, the first second paid on use),
## hitting every enemy within WHIRL_RADIUS once a second; the model turns WHIRL_SPIN times a second.
const HAMSTRING_TIME := 15.0       ## s the target is slowed
const HAMSTRING_SLOW := 0.6         ## by this much
const WHIRL_RAGE := 10.0
const WHIRL_RADIUS := 4.0
## Bloodlust (shaman, level 10): melee swings BLOODLUST_SWING times and casts BLOODLUST_CAST times
## as fast for BLOODLUST_TIME s; every kill takes BLOODLUST_KILL_CD s off its cooldown
## and, while it lasts, makes it BLOODLUST_KILL_TIME s longer.
const BLOODLUST_TIME := 30.0
const BLOODLUST_SWING := 1.25
const BLOODLUST_CAST := 1.3
const BLOODLUST_KILL_CD := 5.0
const BLOODLUST_KILL_TIME := 5.0
## Holy Wrath (paladin, level 16): WRATH_DAMAGE times the damage for WRATH_TIME s, and every Righteous
## Strike that lands (Commanding Presence's free ones too) casts Exorcism, at once and free, at a
## random enemy within WRATH_REACH of him. Every kill takes WRATH_KILL_CD s off its cooldown
## and, while it lasts, makes it WRATH_KILL_TIME s longer.
const WRATH_TIME := 20.0
const WRATH_DAMAGE := 1.2
const WRATH_REACH := 5.0
const WRATH_KILL_CD := 5.0
const WRATH_KILL_TIME := 5.0
const FIRE_KILL_CD := 5.0           ## s off Blastwave's per kill (Firestarter)
const WHIRL_KILL_CD := 5.0          ## s off Whirlwind's cooldown per kill
const WHIRL_SPIN := 3.4

## Mage spells (design/classes.md). cast: seconds (0 = instant),
## mana: cost, range: meters, element: for the element chart and the Mage's affinities.
const ABILITIES_MAGE := [
	{"id": "fire_bolt", "name": "Fire Bolt", "key": 9, "level": 1, "mana": 0, "cd": 0.0, "cast": 1.6, "power": 40.0, "element": "Fire", "range": 30.0},
	{"id": "ice_bolt", "name": "Ice Bolt", "key": 7, "level": 1, "mana": 24, "cd": 0.0, "cast": 2.0, "power": 65.0, "element": "Ice", "range": 30.0},
	{"id": "frost_ring", "name": "Frost Ring", "key": 3, "level": 2, "mana": 30, "cd": 20.0, "cast": 0.0, "power": 22.0, "element": "Ice", "range": 0.0},
	{"id": "mana_shield", "name": "Mana Shield", "key": 12, "level": 3, "mana": 30, "cd": 0.0, "cast": 0.0},
	{"id": "ignite", "name": "Ignite", "key": 13, "level": 4, "mana": 24, "cd": 0.0, "cast": 0.0, "element": "Fire", "range": 30.0, "any_facing": true},
	{"id": "blink", "name": "Blink", "key": 6, "level": 6, "mana": 15, "cd": 15.0, "cast": 0.0},
	{"id": "fireball", "name": "Fireball", "key": 8, "level": 10, "mana": 25, "cd": 0.0, "cast": 2.0, "power": 80.0, "element": "Fire", "range": 30.0},
	{"id": "blizzard", "name": "Blizzard", "key": 1, "level": 8, "mana": 45, "cd": 0.0, "channel": 6.0, "tick": 1.0, "power": 30.0, "element": "Ice", "range": 30.0},
	{"id": "polymorph", "name": "Polymorph", "key": 5, "level": 5, "mana": 30, "cd": 0.0, "cast": 1.5, "range": 30.0},
	{"id": "evocation", "name": "Evocation", "key": 10, "level": 3, "mana": 0, "cd": 60.0, "channel": 8.0, "tick": 1.0, "self": true, "glow": "Ice"},
	{"id": "blastwave", "name": "Blastwave", "key": 4, "level": 12, "mana": 35, "cd": 12.0, "cast": 0.0, "power": 63.0, "element": "Fire", "range": 0.0},
	{"id": "arcane_missiles", "name": "Arcane Missiles", "key": 2, "level": 4, "mana_pct": 0.4, "cd": 0.0, "channel": 5.0, "tick": 1.0, "power": 55.0, "element": "Arcane", "range": 30.0},
	{"id": "arcane_power", "name": "Arcane Power", "key": 11, "level": 14, "mana": 0, "cd": 60.0, "cast": 0.0, "self": true},
	{"id": "counterspell", "name": "Counterspell", "key": 14, "level": 18, "mana": 15, "cd": 15.0, "cast": 0.0, "range": 30.0},
	{"id": "town_teleport", "name": "Town Teleport", "key": 18, "level": 7, "mana": 0, "cd": 0.0, "cast": 10.0, "self": true, "glow": "Arcane"},
]
## Arcane Missiles: a channel of 5 missiles, one a second; mana_pct: its cost, a share of the max
## mana. Arcane Power: ARCANE_POWER s of +30% damage (Arcane Domination: +5 s a killing blow).
const ARCANE_POWER := 20.0
## Clearcasting (mage perk): CLEARCAST_CHANCE on any spell to make the next one free, kept for
## CLEARCAST_TIME s. Rolled when a spell is paid for: a channel's (Blizzard, Arcane Missiles) as
## it begins, never on its ticks.
const CLEARCAST_CHANCE := 0.1
const CLEARCAST_TIME := 15.0
## Evocation: EVOCATION of the max mana back over its 8 ticks, the same with each.
## Blastwave: Fire to every enemy within BLASTWAVE_RADIUS.
const EVOCATION := 0.8
const BLASTWAVE_RADIUS := 7.0
## Polymorph: the target a sheep for POLYMORPH_TIME s (any damage breaks it; Enemy.polymorph).
const POLYMORPH_TIME := 50.0
const FEAR_TIME := 8.0
const GOUGE_TIME := 6.0
## Counterspell: breaks off the target's spell and locks its school for COUNTER_TIME s (Enemy.interrupt).
const COUNTER_TIME := 8.0
const SAP_TIME := 25.0
var _sheeped: Enemy                 ## the enemy this hero's Polymorph holds (one at a time)
## Blizzard: channelled over a circle of BLIZZARD_RADIUS m at the target (fixed when it starts).
const BLIZZARD_RADIUS := 8.0

## Rogue abilities. energy: cost.
const ABILITIES_ROGUE := [
	{"id": "quick_stab", "name": "Quick Stab", "key": 1, "level": 1, "energy": 40, "cd": 0.0, "power": 45.0},
	{"id": "stealth", "name": "Stealth", "key": 7, "level": 1, "energy": 0, "cd": 6.0},
	{"id": "eviscerate", "name": "Eviscerate", "key": 4, "level": 2, "energy": 15, "cd": 0.0, "power_per_cp": 27.0},
	{"id": "knife_throw", "name": "Knife Throw", "key": 13, "level": 4, "energy": 30, "cd": 4.0, "power": 45.0, "range": 25.0, "min_range": 5.0, "element": "Physical"},
	{"id": "poisoned_blade", "name": "Poisoned Blade", "key": 2, "level": 3, "energy": 30, "cd": 0.0, "power": 20.0},
	{"id": "cheap_shot", "name": "Cheap Shot", "key": 5, "level": 10, "energy": 25, "cd": 20.0, "power": 10.0},
	{"id": "gut_slash", "name": "Gut Slash", "key": 1, "replaces": "quick_stab", "level": 8, "energy": 30, "cd": 0.0, "power": 60.0},
	{"id": "gouge", "name": "Gouge", "key": 6, "level": 5, "energy": 15, "cd": 10.0},
	{"id": "sap", "name": "Sap", "key": 9, "level": 8, "energy": 40, "cd": 0.0},
	{"id": "ambush", "name": "Ambush", "key": 10, "level": 5, "energy": 50, "cd": 0.0, "power": 150.0},
	{"id": "vanish", "name": "Vanish", "key": 8, "level": 5, "energy": 20, "cd": 60.0, "self": true},
	{"id": "rupture", "name": "Rupture", "key": 3, "level": 10, "energy": 15, "cd": 0.0, "power_per_cp": 27.0, "any_facing": true},
	{"id": "evasion", "name": "Evasion", "key": 12, "level": 6, "energy": 0, "cd": 30.0, "self": true},
	{"id": "smoke_screen", "name": "Smoke Screen", "key": 11, "level": 7, "energy": 20, "cd": 20.0, "self": true},
]

## Priest: Holy damage, heals, a shield, Dark damage over time.
## self: no target needed.
const ABILITIES_PRIEST := [
	{"id": "smite", "name": "Smite", "key": 5, "level": 1, "mana": 0, "cd": 0.0, "cast": 1.8, "power": 45.0, "element": "Holy", "range": 30.0},
	{"id": "mend", "name": "Mend", "key": 9, "level": 1, "mana": 30, "cd": 0.0, "cast": 2.0, "heal_power": 95.0, "self": true},
	{"id": "holy_burst", "name": "Holy Burst", "key": 4, "level": 2, "mana": 30, "cd": 10.0, "cast": 0.0, "power": 45.0, "element": "Holy", "self": true},
	{"id": "ward_of_light", "name": "Ward of Light", "key": 7, "level": 3, "mana": 30, "cd": 30.0, "cast": 0.0, "heal_power": 95.0, "self": true},
	{"id": "ward_of_darkness", "name": "Ward of Darkness", "key": 13, "level": 12, "mana": 60, "full_mana": true, "cd": 30.0, "cast": 0.0, "heal_power": 95.0, "element": "Dark", "self": true},
	{"id": "renewal", "name": "Renewal", "key": 8, "level": 4, "mana": 25, "cd": 0.0, "cast": 0.0, "heal_power": 15.0, "self": true},
	{"id": "mind_blast", "name": "Mind Blast", "key": 1, "level": 2, "mana": 25, "cd": 15.0, "cast": 1.5, "power": 135.0, "element": "Dark", "range": 30.0},
	{"id": "mind_flay", "name": "Mind Flay", "key": 2, "level": 6, "mana": 20, "cd": 0.0, "channel": 6.0, "tick": 1.0, "power": 47.0, "element": "Dark", "glow": "Dark", "range": 30.0},
	{"id": "shadowform", "name": "Shadow Form", "key": 11, "level": 6, "mana_pct": 0.5, "cd": 1.5, "cast": 0.0, "self": true},
	{"id": "mind_control", "name": "Mind Control", "key": 6, "level": 7, "mana": 40, "cd": 30.0, "cast": 1.5, "element": "Dark", "range": 30.0},
	{"id": "mind_pain", "name": "Mind Pain", "key": 3, "level": 1, "mana": 20, "cd": 0.0, "cast": 0.0, "power": 43.0, "element": "Dark", "range": 30.0, "any_facing": true},
	{"id": "suffering", "name": "Suffering", "key": 12, "level": 10, "mana": 15, "cd": 20.0, "cast": 0.0, "power": 100.0, "element": "Dark", "range": 30.0},
	{"id": "dark_command", "name": "Dark Command", "key": 10, "level": 20, "mana": 30, "cd": 10.0, "cast": 0.0, "element": "Dark", "range": 30.0},
]

## Paladin: melee and Holy damage with mana, a stun, defense and heals.
const ABILITIES_PALADIN := [
	{"id": "righteous_strike", "name": "Righteous Strike", "key": 1, "level": 1, "mana": 15, "cd": 0.0, "power": 50.0},
	{"id": "holy_seal", "name": "Holy Seal", "key": 2, "level": 1, "mana": 20, "cd": 0.0, "self": true, "seal": true},
	{"id": "seal_of_wisdom", "name": "Seal of Wisdom", "key": 7, "level": 2, "mana": 0, "cd": 0.0, "self": true, "seal": true},
	{"id": "judgment_hammer", "name": "Judgment Hammer", "key": 5, "level": 2, "mana": 10, "cd": 25.0, "power": 10.0, "element": "Holy", "range": 15.0},
	{"id": "flash_of_light", "name": "Flash of Light", "key": 8, "level": 3, "mana": 10, "cd": 0.0, "cast": 1.5, "heal": 0.15, "self": true},
	{"id": "holy_shield", "name": "Holy Shield", "key": 12, "level": 3, "mana": 10, "cd": 0.0, "power": 10.0, "element": "Holy", "self": true, "shield": true},
	{"id": "devotion", "name": "Devotion Aura", "key": 14, "level": 4, "mana": 0, "cd": 0.0, "self": true, "aura": true},
	{"id": "retribution_aura", "name": "Retribution Aura", "key": 13, "level": 5, "mana": 0, "cd": 0.0, "power": 0.0, "element": "Holy", "self": true, "aura": true},
	{"id": "vigor_aura", "name": "Vigor Aura", "key": 15, "level": 6, "mana": 0, "cd": 0.0, "self": true, "aura": true},
	{"id": "holy_light", "name": "Holy Light", "key": 9, "level": 6, "mana": 30, "cd": 0.0, "cast": 2.5, "heal": 0.3, "self": true},
	{"id": "exorcism", "name": "Exorcism", "key": 3, "level": 7, "mana": 40, "cd": 0.0, "cast": 2.0, "power": 40.0, "element": "Holy", "range": 20.0},
	{"id": "absolution", "name": "Absolution", "key": 6, "level": 10, "mana": 20, "cd": 15.0, "cast": 0.0, "power": 200.0, "element": "Holy", "range": 10.0},
	{"id": "consecration", "name": "Consecration", "key": 4, "level": 12, "mana": 50, "cd": 15.0, "cast": 0.0, "power": 10.0, "element": "Holy", "self": true},
	{"id": "divine_shield", "name": "Divine Shield", "key": 11, "level": 8, "mana": 0, "cd": 120.0, "self": true},
	{"id": "holy_wrath", "name": "Holy Wrath", "key": 10, "level": 16, "mana": 0, "cd": 120.0, "self": true},
]

## Warlock: the strongest damage over time and life drain.
const ABILITIES_WARLOCK := [
	{"id": "hex_bolt", "name": "Hex Bolt", "key": 1, "level": 1, "mana": 0, "cd": 0.0, "cast": 1.6, "power": 40.0, "element": "Dark", "range": 30.0},
	{"id": "siphon_life", "name": "Siphon Life", "key": 3, "level": 1, "mana": 30, "cd": 0.0, "cast": 0.0, "element": "Dark", "range": 30.0, "any_facing": true},
	{"id": "drain_life", "name": "Drain Life", "key": 1, "replaces": "hex_bolt", "level": 5, "mana": 20, "cd": 0.0, "channel": 6.0, "tick": 1.0, "power": 12.0, "element": "Dark", "glow": "Nature", "range": 30.0},
	{"id": "wither", "name": "Wither", "key": 8, "level": 1, "mana": 20, "cd": 0.0, "cast": 0.0, "element": "Dark", "range": 30.0, "any_facing": true},
	{"id": "shadow_bolt", "name": "Shadow Bolt", "key": 2, "level": 8, "mana": 20, "cd": 0.0, "cast": 2.0, "power": 105.0, "element": "Dark", "range": 30.0},
	{"id": "hellfire_rain", "name": "Hellfire Rain", "key": 10, "level": 2, "mana": 30, "cd": 8.0, "cast": 2.0, "power": 20.0, "ticks": 5, "element": "Fire", "range": 30.0},
	{"id": "life_tap", "name": "Life Tap", "key": 5, "level": 3, "mana": 0, "cd": 0.0, "self": true},
	{"id": "curse_of_weakness", "name": "Curse of Weakness", "key": 4, "level": 4, "mana": 20, "cd": 10.0, "cast": 0.0, "range": 30.0},
	{"id": "fear", "name": "Fear", "key": 6, "level": 6, "mana": 25, "cd": 20.0, "cast": 2.0, "range": 30.0},
	{"id": "curse_of_exhaustion", "name": "Curse of Exhaustion", "key": 7, "level": 10, "mana": 20, "cd": 10.0, "cast": 0.0, "range": 30.0},
	{"id": "eye_of_kilrog", "name": "Eye of Kilrog", "key": 9, "level": 12, "mana": 20, "cd": 10.0, "cast": 1.5, "self": true},
]
## The warlock's curses: one of his on a target at a time, a new one taking the other's place
## (_curse). Curse of Weakness: Attack −25% for 30 s. Curse of Exhaustion: EXHAUSTION_SLOW of
## its speed for EXHAUSTION_TIME s (a slow under its own name, Combatant.slow).
const EXHAUSTION_TIME := 8.0
const EXHAUSTION_SLOW := 0.5

## Hunter: a bow (its arrows come from the abilities: no automatic shot), traps and a tamed beast.
const ABILITIES_HUNTER := [
	{"id": "steady_shot", "name": "Steady Shot", "key": 1, "level": 1, "mana": 0, "cd": 0.0, "power": 50.0, "range": 30.0, "min_range": RANGED_MIN, "element": "Physical"},
	{"id": "venom_arrow", "name": "Venom Arrow", "key": 2, "level": 1, "mana": 20, "cd": 0.0, "power": 25.0, "range": 30.0, "min_range": RANGED_MIN, "element": "Nature"},
	{"id": "mark_prey", "name": "Mark Prey", "key": 3, "level": 2, "mana": 20, "cd": 0.0, "range": 30.0},
	{"id": "volley", "name": "Volley", "key": 5, "level": 6, "mana": 30, "cd": 60.0, "channel": 12.0, "tick": 1.0, "range": 30.0, "min_range": RANGED_MIN, "element": "Physical"},
	{"id": "first_aid", "name": "First Aid", "key": 9, "level": 8, "mana": 30, "cd": 30.0, "channel": 3.0, "tick": 1.0, "heal": 0.3, "self": true},
	{"id": "multishot", "name": "Multishot", "key": 6, "level": 3, "mana": 25, "cd": 6.0, "charges": 3, "power": 40.0, "range": 30.0, "min_range": RANGED_MIN, "element": "Physical"},
	{"id": "raptor_strike", "name": "Raptor Strike", "key": 11, "level": 2, "mana": 15, "cd": 6.0},
	{"id": "mongoose_bite", "name": "Mongoose Bite", "key": 12, "level": 4, "mana": 20, "cd": 10.0},
	{"id": "bear_trap", "name": "Bear Trap", "key": 7, "level": 4, "mana": 20, "cd": 30.0, "power": 60.0, "self": true},
	{"id": "aspect_cheetah", "name": "Aspect of the Cheetah", "key": 10, "level": 6, "mana": 0, "cd": 1.0, "self": true},
	{"id": "aimed_shot", "name": "Aimed Shot", "key": 8, "level": 6, "mana": 30, "cd": 12.0, "cast": 2.0, "power": 100.0, "range": 30.0, "min_range": RANGED_MIN, "element": "Physical"},
	{"id": "tame_beast", "name": "Tame Beast", "key": 20, "level": 6, "mana": 0, "cd": 0.0, "cast": 5.0, "range": 30.0, "any_facing": true, "book": true},
	{"id": "pet_attack", "name": "Pet Attack", "key": 4, "level": 6, "mana": 0, "cd": 0.0, "range": 30.0, "any_facing": true},
	{"id": "call_beast", "name": "Call Beast", "key": 13, "level": 6, "mana": 0, "cd": 0.0, "self": true},
	{"id": "dismiss_beast", "name": "Dismiss Beast", "key": 15, "level": 6, "mana": 0, "cd": 0.0, "cast": 5.0, "self": true},
	{"id": "revive_beast", "name": "Revive Beast", "key": 14, "level": 6, "mana": 0, "cd": 0.0, "cast": 2.0, "self": true},
	{"id": "abandon_beast", "name": "Abandon Beast", "key": 19, "level": 6, "mana": 0, "cd": 0.0, "self": true, "book": true},
]

## Shaman: elemental shocks, chain lightning, healing; his totems have slots of their own (Totem).
const ABILITIES_SHAMAN := [
	{"id": "storm_bolt", "name": "Storm Bolt", "key": 9, "level": 1, "mana": 0, "cd": 0.0, "cast": 1.6, "power": 45.0, "element": "Air", "range": 30.0},
	{"id": "flame_shock", "name": "Flame Shock", "key": 3, "level": 1, "mana": 20, "cd": 6.0, "power": 25.0, "burn": 28.0, "element": "Fire", "range": 25.0},
	{"id": "chain_lightning", "name": "Chain Lightning", "key": 8, "level": 2, "mana": 30, "cd": 8.0, "cast": 2.0, "power": 45.0, "element": "Air", "range": 30.0},
	{"id": "healing_wave", "name": "Healing Wave", "key": 7, "level": 3, "mana": 30, "cd": 0.0, "cast": 2.0, "heal": 0.25, "self": true},
	{"id": "stone_shock", "name": "Stone Shock", "key": 5, "level": 4, "mana": 25, "cd": 8.0, "power": 25.0, "element": "Nature", "range": 25.0},
	{"id": "frost_shock", "name": "Frost Shock", "key": 2, "level": 5, "mana": 25, "cd": 8.0, "power": 25.0, "element": "Ice", "range": 25.0},
	{"id": "rain_dance", "name": "Rain Dance", "key": 10, "level": 8, "mana": 0, "cd": 0.0, "channel": 1.0, "endless": true, "tick": 1.0, "self": true, "glow": "Ice"},
	{"id": "stormstrike", "name": "Stormstrike", "key": 1, "level": 1, "mana": 15, "cd": 0.0},
	{"id": "water_shield", "name": "Water Shield", "key": 6, "level": 3, "mana": 0, "cd": 0.0, "self": true, "shield": true},
	{"id": "lightning_shield", "name": "Lightning Shield", "key": 4, "level": 7, "mana": 20, "cd": 0.0, "power": 20.0, "self": true, "shield": true},
	{"id": "windfury_weapon", "name": "Windfury Weapon", "key": 11, "level": 14, "mana": 20, "cd": 0.0, "self": true, "weapon_enchant": true},
	{"id": "flametongue_weapon", "name": "Flametongue Weapon", "key": 12, "level": 16, "mana": 20, "cd": 0.0, "power": 20.0, "self": true, "weapon_enchant": true},
	{"id": "bloodlust", "name": "Bloodlust", "key": 14, "level": 10, "mana": 0, "cd": 120.0, "self": true},
	{"id": "ancestral_recall", "name": "Ancestral Recall", "key": 13, "level": 10, "mana": 0, "cd": 0.0, "cast": 10.0, "self": true, "glow": "Air"},
]

## Druid: nature spells, healing over time, roots, and Bear Form (level 6).
const ABILITIES_DRUID := [
	{"id": "thorn_lash", "name": "Thorn Lash", "key": 1, "level": 1, "mana": 0, "cd": 0.0, "cast": 1.6, "power": 50.0, "element": "Nature", "range": 30.0},
	{"id": "rejuvenate", "name": "Rejuvenate", "key": 7, "level": 1, "mana": 25, "cd": 0.0, "self": true},
	{"id": "insect_swarm", "name": "Insect Swarm", "key": 2, "level": 2, "mana": 30, "cd": 0.0, "range": 30.0, "element": "Nature", "any_facing": true},
	{"id": "grasping_roots", "name": "Grasping Roots", "key": 6, "level": 3, "mana": 20, "cd": 12.0, "power": 30.0, "range": 30.0, "element": "Nature"},
	{"id": "moonbeam", "name": "Moonbeam", "key": 5, "level": 4, "mana": 25, "cd": 0.0, "cast": 2.0, "power": 55.0, "element": "Holy", "range": 30.0},
	{"id": "bear_form", "name": "Bear Form", "key": 4, "level": 6, "mana": 30, "cd": 10.0, "self": true},
]

## Per class: base stats at level 1 (design/mechanics.md), look and weapon.
const CLASSES := {
	"warrior": {"name": "Warrior", "desc": "Tough melee fighter with high mobility.", "base": {"hp": 480.0, "attack": 14.0, "defense": 12.0, "magic": 4.0, "resistance": 8.0},
		"outfit": "res://assets/characters/warrior/plate", "pick": [0, 1, 1, 1, 1], "helmet": true,
		"weapon": "res://assets/characters/warrior/sword.glb", "swing": 2.6, "affinities": ["Physical"]},
	"mage": {"name": "Mage", "desc": "Master of frost, fire and the arcane.", "base": {"hp": 340.0, "attack": 4.0, "defense": 7.0, "magic": 16.0, "resistance": 12.0, "mana": 300.0},
		"outfit": "res://assets/characters/mage/mage", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/staff.glb", "weapon_rot": Vector3.ZERO, "swing": 2.8,
		"affinities": ["Ice", "Water", "Fire", "Arcane"]},
	"rogue": {"name": "Rogue", "desc": "Deadly melee fighter with poisons and dirty tricks.", "base": {"hp": 380.0, "attack": 14.0, "defense": 9.0, "magic": 5.0, "resistance": 8.0},
		"outfit": "res://assets/characters/rogue/rogue", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/dagger.glb", "offhand": "res://assets/weapons/dagger.glb", "swing": 1.8,
		"affinities": ["Physical", "Dark"], "crit": 0.12},
	"priest": {"name": "Priest", "desc": "Spiritual leader of the people, uses methods of darkness and light to achieve his goals.", "base": {"hp": 380.0, "attack": 4.0, "defense": 8.0, "magic": 13.0, "resistance": 13.0, "mana": 300.0},
		"outfit": "res://assets/characters/priest/priest", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/mace.glb", "swing": 2.4, "affinities": ["Holy"]},
	"paladin": {"name": "Paladin", "desc": "Holy knight in heavy armour who strikes with the power of the Light, heals his wounds and protects himself with seals and auras.", "base": {"hp": 460.0, "attack": 11.0, "defense": 12.0, "magic": 8.0, "resistance": 9.0, "mana": 300.0},
		"outfit": "res://assets/characters/paladin/paladin", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/mace.glb", "shield": "res://assets/weapons/shield.glb", "swing": 2.4,
		"affinities": ["Physical", "Holy"]},
	"warlock": {"name": "Warlock", "desc": "Dark caster who drains the life of his enemies and destroys them with fire magic.", "base": {"hp": 380.0, "attack": 4.0, "defense": 8.0, "magic": 14.0, "resistance": 11.0, "mana": 300.0},
		"outfit": "res://assets/characters/warlock/warlock", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/staff_warlock.glb", "weapon_rot": Vector3.ZERO, "swing": 2.8, "affinities": ["Dark"]},
	"hunter": {"name": "Hunter", "desc": "Archer who wears enemies down from afar.", "base": {"hp": 400.0, "attack": 13.0, "defense": 10.0, "magic": 6.0, "resistance": 9.0, "mana": 300.0},
		"outfit": "res://assets/characters/hunter/hunter", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"bow": "res://assets/weapons/bow.glb", "swing": 2.4, "affinities": ["Physical", "Nature"]},
	"shaman": {"name": "Shaman", "desc": "Caller of storm, flame and water.", "base": {"hp": 420.0, "attack": 9.0, "defense": 9.0, "magic": 9.0, "resistance": 10.0, "mana": 300.0},
		"outfit": "res://assets/characters/shaman/shaman", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/mace_shaman.glb", "shield": "res://assets/weapons/shield_shaman.glb", "swing": 2.4,
		"affinities": ["Air", "Fire", "Water"]},
	"druid": {"name": "Druid", "desc": "Synergizes with nature and shapeshifts into animal forms.", "base": {"hp": 400.0, "attack": 9.0, "defense": 10.0, "magic": 13.0, "resistance": 11.0, "mana": 300.0},
		"outfit": "res://assets/characters/druid/druid", "pick": [1, 1, 1, 1, 1], "helmet": false,
		"weapon": "res://assets/weapons/mace.glb", "swing": 2.4, "affinities": ["Nature"]},
}

const CASTERS := ["mage", "priest", "warlock", "shaman", "druid"]

var auto_forward := false           ## for scripted test runs
var auto_sprint := false            ## for scripted test runs
var stamina := 1.0                  ## 0..1
var sprinting := false
var cam_yaw := 0.0                  ## camera yaw relative to the hero
var cam_pitch := deg_to_rad(-18.0)
var zoom := GameMenu.load_zoom()      ## camera distance, kept in the settings (_keep_zoom)
var _zoom_saved := zoom
var _zoom_save_at := 0.0

var cls := "warrior"
var help_hidden := false          ## the help with the controls put away with H (saved)
var hero_name := ""              ## the name given on the title screen (saved)
var stats: Combatant
var casting := {}                  ## {a, end, start, target} while a spell is being cast
## Rogue: combo points (0..COMBO_MAX), one from each attack in COMBO_GEN; Eviscerate spends
## them. Lost COMBO_KEEP s after a fight.
var combo := 0
const COMBO_MAX := 5
const COMBO_KEEP := 10.0
const RUPTURE_TICKS := 5               ## Rupture bleeds over 5 ticks of 3 s: 15 s
const RUPTURE_MULT := 4.0              ## of the Eviscerate it rolls (doubled in 0.32)
const COMBO_GEN := ["quick_stab", "knife_throw", "poisoned_blade", "cheap_shot", "gut_slash", "ambush"]
var _combo_t := 0.0
## Dual wield (an off-hand weapon, Items.OFF_WEAPONS): the off hand strikes on its own swing timer,
## between the main hand's, for OFFHAND of a swing's power.
const OFFHAND := 0.5
var _off_swing_at := 0.0
var _off_damage := 0.0               ## the off-hand weapon's Damage (Items.weapon_damage)
var _ranged_damage := 0.0            ## the ranged weapon's Damage (the bow's: its arrows hit with it)
var stealthed := false             ## rogue: enemies barely notice the hero; the next hit +50%
var horn_until := 0.0               ## Battle Horn: enemies notice the hero from further off until then
const HORN_AGGRO := 1.5
const HORN_TIME := 5.0
var bear := false                  ## druid in Bear Form
var _bear_model: Node3D
var _bear_anim: CreatureAnim            ## the bear's clips (walk, run, idle, swipes, a flinch)
var _totems: Array[Totem] = []
var xp := 0
var money := 0                      ## in bronze (Items.money_text)
var bag: Array = []                 ## items (Dictionaries, see Items), at most Items.BAG_SIZE
var equipped := {}                  ## slot -> item
var potion_ready := 0.0
var merchant_until := 0.0           ## near an inn's merchant until then (Settlement sets it)
var gambler_until := 0.0            ## near a town's gambler until then (Settlement sets it)
var gambler_name := ""
var tanner_until := 0.0             ## near a town's tanner until then (Settlement sets it)
var tanner_name := ""
var crafter_until := 0.0            ## near a town's crafter until then (Settlement sets these)
var crafter_name := ""
var crafter_trade := ""             ## blacksmith, leatherworker, tailor (Items.CRAFTS)
var merchant_key := ""
var merchant_name := ""              ## that merchant's zone (Quests.key_of)
## Each merchant has MERCHANT_POTIONS potions; bought out, his supply comes back POTION_RESTOCK
## s (real time, it's saved) after the first of them was sold. zone key -> {left, refill (unix)}.
const MERCHANT_POTIONS := 2
const POTION_RESTOCK := 1200.0
var potion_stock := {}
var wizard_until := 0.0             ## near a town's wizard until then (Settlement sets it)
var wizard_name := ""               ## that wizard's name
var quests := Quests.new()
var opened_chests := {}           ## chest key -> true (saved)
var played := {}                   ## "x,z" -> [seconds played there, his level on coming in, and now] (saved; to see how long a zone takes)
var _played_at := 0.0
var visited := {}                  ## "x,z" -> true for every zone the hero has entered (world map)
var target: Enemy
var auto_attacking := false
var checkpoint := Vector3.ZERO
var cooldowns := {}                 ## ability id -> ready time (with charges: the next charge's)
## Abilities with "charges" (Multishot: 3): id -> charges left. One comes back each time the
## cooldown runs out, which starts again while any are missing; usable with one left.
var charges := {}


func charges_of(a: Dictionary) -> int:
	return int(charges.get(a.id, int(a.get("charges", 0))))


func _charges_process(t: float) -> void:
	for id in charges.keys():
		var a := ability_by_id(id)
		var n := int(charges[id])
		if a.is_empty() or n >= int(a.charges):
			charges.erase(id)
		elif t >= float(cooldowns.get(id, 0.0)):
			charges[id] = n + 1
			if n + 1 < int(a.charges):
				cooldowns[id] = t + cooldown_of(a)
			else:
				charges.erase(id)
var gcd_until := 0.0
var gcd_len := GCD                  ## how long the global cooldown running now is (the bar's sweep)
var overwhelm_until := 0.0          ## Overwhelm is usable until then (after a miss)
var victory_ready := false          ## Victory Rush is usable (after a kill, until it is used)
var camera: Camera3D
## Eye of Kilrog (warlock, level 12) while it is out: it moves with his keys, the camera on it
## (KilrogEye; main: Esc ends it).
var eye: KilrogEye
var model: Humanoid

var _lmb := false
var _rmb := false
var _press_pos := Vector2.ZERO
var _drag := 0.0
var _pivot: Node3D
var _pitch: Node3D
var _arm: SpringArm3D
var _swing_at := 0.0
var _charge_until := 0.0
var _charge_target: Enemy
var _knock := Vector3.ZERO
var _ring: Decal                 ## round the target, projected onto the ground
var _dead_at := -1.0
var _next_attack := "attack1"
var whirling := false
var _whirl_tick := 0.0              ## when Whirlwind hits next
var _whirl_fx: WhirlFx
var _spin := 0.0                    ## the model's Whirlwind turn so far (radians, unwrapped)
var _unwinding := false             ## Whirlwind over: the model finishes its turn to the front
var _jugg_t := 0.0                  ## Juggernaut: rage gained so far this second (fraction)


func _ready() -> void:
	BlobShadow.attach(self, 0.55)
	collision_layer = 4      # the hero; nothing collides with it, enemies walk through
	collision_mask = 1 | Terrain.BORDER_LAYER | Terrain.LOW_LAYER     # the ground, buildings, trees; the zone's border; gravestones
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	floor_max_angle = deg_to_rad(FLOOR_SLOPE)
	floor_snap_length = 0.4
	safe_margin = World.BODY_MARGIN

	if cls == "paladin":
		Consecration.prepare()
	var c: Dictionary = CLASSES[cls]
	stats = Combatant.new()
	stats.name = "Stats"
	stats.display_name = c.name
	stats.tier = "player"
	stats.uses_rage = cls == "warrior"
	stats.uses_mana = cls in ["mage", "priest", "paladin", "warlock", "hunter", "shaman", "druid"]
	stats.uses_energy = cls == "rogue"
	stats.base_crit = float(c.get("crit", 0.05))
	stats.crit_chance = stats.base_crit
	stats.regen_mult = 2.0 if cls == "warrior" else 1.0
	stats.swing_time = c.swing
	stats.affinities = c.affinities
	reset_loadout()
	stats.setup(1, c.base)
	stats.body = self
	add_child(stats)
	stats.damaged.connect(_on_damaged)
	stats.attacked.connect(_on_attacked)
	stats.died.connect(_on_died)
	if cls == "warrior":
		_whirl_fx = WhirlFx.new()
		add_child(_whirl_fx)

	model = Humanoid.new()
	model.name = "Model"
	add_child(model)
	model.build(look_of(cls))

	_pivot = Node3D.new()
	_pivot.position.y = 1.6
	add_child(_pivot)
	_pivot.top_level = true
	_pitch = Node3D.new()
	_pivot.add_child(_pitch)
	_arm = SpringArm3D.new()
	_arm.spring_length = zoom
	_arm.margin = 0.1
	# A sphere, not a ray: the camera keeps 0.3 m from the ground and walls in every direction
	# (low over the ground, the ray let it sink until the view clipped into the terrain).
	var cam_ball := SphereShape3D.new()
	cam_ball.radius = 0.3            # (less than his own 0.35: against a wall it never starts inside of it)
	_arm.shape = cam_ball
	_arm.collision_mask = 1 | 8      # terrain, buildings, trunks and tree canopies
	_pitch.add_child(_arm)
	camera = Camera3D.new()
	camera.fov = 65.0
	camera.far = 1400.0
	_arm.add_child(camera)
	camera.add_child(Underwater.new())   # (the view through the water when the camera dips under it)

	_ring = Decal.new()
	_ring.texture_albedo = _ring_texture(false)
	_ring.texture_emission = _ring_texture(true)       # (as bright in the shade and at night)
	_ring.emission_energy = 0.8
	_ring.upper_fade = 0.05
	_ring.lower_fade = 0.05
	_ring.normal_fade = 0.2                            # (not up walls and trunks)
	_ring.top_level = true
	_ring.visible = false
	add_child(_ring)


## Heroes on the MakeHuman body (tools/pipeline/mh_body.py; gear made from the body itself).
## false: the old shared base body with outfit textures.
const MH_HEROES := true

## The colours of each armour type on the MakeHuman body (cloth chests: the class's robe).
const MH_LEATHER := Color(0.36, 0.22, 0.12)
const MH_RINGS := Color(0.42, 0.41, 0.4)
const MH_SCALES := Color(0.58, 0.47, 0.3)
const MH_STEEL := Color(0.52, 0.52, 0.51)
const MH_BELT := Color(0.2, 0.12, 0.06)
const MH_PLAIN := [Color(0.62, 0.56, 0.45), Color(0.3, 0.25, 0.19), Color(0.22, 0.14, 0.08)]   ## shirt, trousers, shoes under nothing
## The rogue's defaults are black (belt, plain clothes, undyed leather headgear), as his leather.
const MH_PLAIN_ROGUE := [Color(0.13, 0.12, 0.115), Color(0.085, 0.08, 0.075), Color(0.06, 0.055, 0.05)]


## What the hero wears on the MakeHuman body (Humanoid.set_dress), from the equipped items:
## each slot by its armour type, its cut (Items.CHEST_STYLES), dye or finish and pattern; a
## cloth chest undyed is the class's robe (trousers in its colour under it), mail is scales over
## a mail shirt, plate goes over mail; nothing: a plain shirt, trousers, shoes.
static func mh_dress(class_id: String, equipped: Dictionary) -> Dictionary:
	var d := {}
	var kind := func(slot: String) -> String:
		return String(equipped.get(slot, {}).get("kind", ""))
	var robe: Array = ROBES.get(class_id, ROBE_PLAIN)
	var rogue := class_id == "rogue"
	var belt: Color = Items.LEATHER_DYES.black if rogue else MH_BELT
	var plain: Array = MH_PLAIN_ROGUE if rogue else MH_PLAIN
	var chest: Dictionary = equipped.get("chest", {})
	var cc := _cloth_of(chest, robe)
	var buck := func(slot: String) -> Array:          # (a piece of the class's own: its buckskin in its dye)
		var it: Dictionary = equipped.get(slot, {})
		var c: Color = Items.LEATHER_DYES.get(String(it.get("dye", "")), BUCKSKIN)
		return [c if slot == "chest" else c.darkened(0.25), 0, BUCKSKIN]
	var own := func(slot: String) -> bool:
		return CLASS_GEAR_LOOKS.get(String(equipped.get(slot, {}).get("class", "")), {}).has(slot)
	match "own" if own.call("chest") else String(kind.call("chest")):
		"own":
			_own_gear(d, chest, buck.call("chest"))
		"cloth":
			var st := Items.chest_style(chest)
			d[{"tunic": "gear/cloth_chest", "embroidered": "gear/ornate_robe"}.get(st, "gear/cloth_robe")] = _patterned(chest, cc[0], cc[1])
			d["gear/sash" if st == "sashed" else "gear/belt"] = cc[1] if st == "sashed" else cc[2]
			if st == "mantled":
				d["gear/cloth_mantle"] = cc[1]
			elif st == "embroidered":
				# (tools/pipeline/mh_robe.py: its thread in the second colour, patterned or not.)
				d["gear/ornate_robe"] = [cc[0], Items.pattern_index(chest), _thread_of(chest, cc[1], class_id)]
		"leather":
			var lc := Items.leather_color(chest, class_id)
			var st := Items.chest_style(chest)
			d["gear/leather_coat" if st == "brigandine" else "gear/leather_chest"] = _patterned(chest, lc, LEATHER_SECOND)
			d["gear/belt"] = lc.darkened(0.35)     # the chest's dye
			if st == "mantled":
				d["gear/leather_mantle"] = lc.darkened(0.15)
		"mail":
			var mc := _mail_of(chest)
			d["gear/mail_chest"] = mc[0]
			if Items.chest_style(chest) == "scale":
				d["gear/scale_chest"] = _patterned(chest, mc[1], MAIL_SECOND if mc[1] != MAIL_SECOND else MH_STEEL)
				d["gear/belt_outer"] = belt
			else:
				d["gear/belt"] = belt          # a plain hauberk, belted
		"plate":
			var pc: Variant = _plate_of(chest)
			d["gear/mail_chest"] = _under_mail(chest)
			d["gear/plate_chest"] = pc
			d["gear/plate_shoulders"] = pc
			if Items.chest_style(chest) != "half":
				d["gear/plate_arms"] = pc      # (half plate: the mail sleeves show)
			d["gear/belt_plate"] = belt
		_:
			d["shirt"] = plain[0]
			d["gear/belt"] = belt
	var robed: bool = kind.call("chest") == "cloth"
	var legs: Dictionary = equipped.get("legs", {})
	match "own" if own.call("legs") else String(kind.call("legs")):
		"own":
			_own_gear(d, legs, buck.call("legs"))
			if robed:
				d.erase("gear/shaman_leg_fringe")          # (they came through a robe)
				d.erase("gear/shaman_breechcloth")
		"leather":
			d["gear/leather_legs"] = _patterned(legs, Items.leather_color(legs, class_id).darkened(0.25), LEATHER_SECOND)
		"mail":
			d["gear/mail_legs"] = _mail_of(legs)[0]
		"plate":
			var pl: Variant = _plate_of(legs)
			d["gear/mail_legs"] = _under_mail(legs)
			d["gear/plate_legs"] = pl
			# The skirt of plate bands, or (style "cuisses") a plate round each thigh instead.
			d["gear/plate_thighs" if String(legs.get("style", "")) == "cuisses" else "gear/plate_skirt"] = pl
		"cloth":
			# Trousers in their own dye, else the robe's (darker).
			var lc2 := _cloth_of(legs, robe)
			d["trousers"] = _patterned(legs, (lc2[0] as Color).darkened(0.15) if legs.has("dye") or not robed else (cc[0] as Color).darkened(0.15), lc2[1])
		_:
			d["trousers"] = (cc[0] as Color).darkened(0.15) if robed else plain[1]
	var hands: Dictionary = equipped.get("hands", {})
	match "own" if own.call("hands") else String(kind.call("hands")):
		"own":
			_own_gear(d, hands, buck.call("hands"))
		"cloth":
			# Handwraps: strips of cloth round hands and wrists (pattern 5), in their dye, else the
			# robe's trim.
			var hcl := _cloth_of(hands, robe)
			d["gear/cloth_hands"] = [hcl[0] if hands.has("dye") else (robe[1] as Color).darkened(0.25), 5, hcl[1]]
		"leather":
			d["gear/leather_hands"] = _patterned(hands, Items.leather_color(hands, class_id).darkened(0.2), LEATHER_SECOND)
		"mail":
			d["gear/mail_hands"] = _mail_of(hands)[0]
		"plate":
			d["gear/plate_hands"] = _plate_of(hands)
	var feet: Dictionary = equipped.get("feet", {})
	match "own" if own.call("feet") else String(kind.call("feet")):
		"own":
			_own_gear(d, feet, buck.call("feet"))
		"leather":
			d["gear/leather_feet"] = Items.leather_color(feet, class_id).darkened(0.3)
		"mail":
			# Leather-brown boots, until dyed at the Tanner (or found so): then in the finish
			# (the lacquers' colour, else the rings'): the dye did nothing to them.
			var fd := String(feet.get("dye", ""))
			d["gear/mail_feet"] = Items.dye_color("mail", fd) if Items.MAIL_FINISHES.has(fd) else MH_LEATHER.darkened(0.35)
		"plate":
			d["gear/plate_feet"] = _plate_of(feet)
		"cloth":
			# Plain leather-brown shoes until dyed (they stayed so whatever the Tanner did).
			d["shoes"] = (Items.dye_color("cloth", String(feet.dye)) as Color).darkened(0.1) if Items.CLOTH_DYES.has(String(feet.get("dye", ""))) else plain[2]
		_:
			d["shoes"] = plain[2]
	var head: Dictionary = equipped.get("head", {})
	var hc := Items.cloth_colors(head)
	var own_head := String(head.get("class", ""))
	if own_head != "" and CLASS_HEAD_LOOKS.has(own_head + "_" + String(head.get("style", ""))):
		own_head += "_" + String(head.style)         # (the second one of the class: Items.CLASS_HEADS_TOO)
	var class_head: Dictionary = CLASS_HEAD_LOOKS.get(own_head, {})
	for part: String in class_head:
		d[part] = class_head[part] if class_head[part] != null else robe[0]
	if not class_head.is_empty() and head.has("dye"):
		# Dyed (found so, or at the Tanner): its main part in the dye, the trims as they are.
		var main_part: String = CLASS_HEAD_MAIN.get(own_head, class_head.keys()[0])
		d[main_part] = _dye_color_of(head)
		if class_head[main_part] is Array:
			d[main_part] = [d[main_part]] + (class_head[main_part] as Array).slice(1)       # (its pattern kept)
	match "" if not class_head.is_empty() else String(head.get("kind", "")):
		"cloth":
			var part := "gear/cloth_cap" if Items.cloth_style(head) == "jellycap" else "gear/cloth_head"
			d[part] = _patterned(head, hc[0] if not hc.is_empty() else robe[0], hc[1] if not hc.is_empty() else robe[1])
		"leather":
			d["gear/leather_head"] = _patterned(head, hc[0] if not hc.is_empty() else (Items.LEATHER_DYES.black if rogue else MH_LEATHER.darkened(0.45)), LEATHER_SECOND)
		"mail":
			d["gear/mail_head"] = _mail_of(head)[0]
		"plate":
			# One of the helmets (Items.PLATE_HELMS), by its style, older ones by name.
			d["gear/" + String(Items.PLATE_HELMS[Items.plate_helm(head)][2])] = _plate_of(head)
			if d.has("gear/plate_head_winged"):
				d["gear/plate_wings"] = PLATE_WINGS
				if not head.has("dye"):
					d["gear/plate_head_winged"] = _patterned(head, WINGED_STEEL, PLATE_GILT)
	# The class's hairstyle and beard (HAIRSTYLES, HEADS), made for the MakeHuman head.
	var hd: Array = HEADS.get(class_id, [])
	var style := String(HAIRSTYLES.get(class_id, "neat"))
	d["hair_" + style] = hd[0] if not hd.is_empty() and hd[0] != null else Color(0.2, 0.12, 0.07)
	if style == "braids":
		d["hair_ties"] = Color(0.42, 0.05, 0.04)         # (red cloth round their ends)
	if not hd.is_empty() and float(hd[1]) > 0.0:
		# (The rogue: a short full beard, kept to the jaw and meeting his hair.)
		d[("beard_short" if class_id == "rogue" else "beard_full") if float(hd[1]) >= 0.8 else "beard_chin"] = hd[2]
	return d


## The looks of the classes' own armour (Items.CLASS_GEAR): slot -> part -> its colours; null: the
## piece's leather (its dye, else buckskin).
const BUCKSKIN := Color(0.68, 0.50, 0.32)
const BEADS := [Color(0.5, 0.045, 0.035), 0, Color(0.03, 0.16, 0.42)]
const CLASS_GEAR_LOOKS := {"shaman": {
	"chest": {"gear/shaman_shirt": null, "gear/shaman_shirt_beads": BEADS, "gear/shaman_belt": BEADS,
		"gear/shaman_breastplate": [Color(0.80, 0.74, 0.60), 0, Color(0.13, 0.07, 0.04)]},
	"legs": {"gear/shaman_leggings": null, "gear/shaman_leg_fringe": null, "gear/shaman_leg_beads": BEADS,
		"gear/shaman_breechcloth": [Color(0.36, 0.04, 0.035), 3, Color(0.04, 0.09, 0.22)]},
	"hands": {"gear/shaman_gauntlets": null, "gear/shaman_cuffs": BEADS},
	"feet": {"gear/shaman_moccasins": null, "gear/shaman_moccasin_beads": BEADS},
}}


static func _own_gear(d: Dictionary, item: Dictionary, leather: Array) -> void:
	var look: Dictionary = CLASS_GEAR_LOOKS[String(item["class"])][String(item.slot)]
	for part: String in look:
		d[part] = look[part] if look[part] != null else leather


## The second colours of the patterns: brass studs on leather, brass rows among the scales,
## gilt on plate.
const LEATHER_SECOND := Color(0.66, 0.52, 0.26)
const MAIL_SECOND := Color(0.6, 0.46, 0.22)
const WINGED_STEEL := Color(0.33, 0.315, 0.3)           ## ... its skull without a finish: dark steel
const PLATE_WINGS := Color(0.47, 0.38, 0.28)           ## the winged helmet's wings and rims: bronze
const PLATE_GILT := Color(0.85, 0.66, 0.28)


## A piece's colour with its pattern: the colour, or [colour, pattern, second colour].
static func _patterned(item: Dictionary, c: Color, second: Color) -> Variant:
	var p := Items.pattern_index(item)
	if p <= 0:
		return c
	if String(item.get("kind", "")) == "plate":
		second = PLATE_GILT if p == 1 else c.darkened(0.6)
	return [c, p, second]


## The classes' own headgear: the part a dye goes on (else the first listed).
const CLASS_HEAD_MAIN := {"paladin": "gear/paladin_head", "warlock": "gear/cloth_head", "priest": "gear/priest_head", "hunter": "gear/cloth_head"}


## A dyed piece's main colour (Items.dye_kind's palette; plate with its pattern).
static func _dye_color_of(item: Dictionary) -> Variant:
	var dk := Items.dye_kind(item)
	if dk == "plate":
		return _plate_of(item)
	return Items.dye_color(dk, String(item.dye))


## A cloth piece's [cloth, trim, belt]: its dye, else the class's robe.
static func _cloth_of(item: Dictionary, robe: Array) -> Array:
	var dy := String(item.get("dye", ""))
	var out: Array
	if Items.CLOTH_DYES.has(dy):
		var cd: Array = Items.CLOTH_DYES[dy]
		out = [cd[0], cd[1], (cd[1] as Color).darkened(0.3)]
	else:
		out = [robe[0], robe[1], (robe[2] as Color).lerp(robe[1], 0.6)]
	var c2: Variant = Items.part_color(item, "dye2")
	if c2 != null:
		out[1] = c2                    # (its second part dyed on its own at the Tanner)
	var c3: Variant = Items.part_color(item, "dye3")
	if c3 != null:
		out[2] = c3                    # (and its belt)
	return out


## The Embroidered Robe's thread: its own dye; else the robe dye's second colour where that is
## light enough to show on the dark borders, old gold where not; undyed, the class's (ROBE_THREAD).
static func _thread_of(item: Dictionary, second: Color, class_id: String) -> Color:
	if Items.part_color(item, "dye2") != null:
		return second
	if not Items.CLOTH_DYES.has(String(item.get("dye", ""))):
		return ROBE_THREAD.get(class_id, ROBE_THREAD.mage)
	return second if second.get_luminance() > 0.4 else Color(0.7, 0.55, 0.28)


## A mail piece's [rings, scales] (its finish).
static func _mail_of(item: Dictionary) -> Array:
	return Items.MAIL_FINISHES.get(String(item.get("dye", "")), [MH_RINGS, MH_SCALES])


## The mail worn under plate (between the plates, the half-plate's sleeves, the knees): the
## plate's finish a shade darker (plain rings shone blue from the sky under blackened plate).
static func _under_mail(item: Dictionary) -> Color:
	var c: Color = Items.PLATE_FINISHES.get(String(item.get("dye", "")), MH_STEEL)
	return c.darkened(0.4)


## A plate piece's steel (its finish), with its pattern.
static func _plate_of(item: Dictionary) -> Variant:
	var c: Color = Items.PLATE_FINISHES.get(String(item.get("dye", "")), MH_STEEL)
	return _patterned(item, c, PLATE_GILT)


## The heroes' eyes: the iris in the class's colour (natural tones leaning to it); the warlock's
## are all black (look_of).
const EYE_COLORS := {
	"warrior": Color(0.55, 0.33, 0.14),    # amber brown
	"mage": Color(0.38, 0.62, 0.85),       # icy blue
	"rogue": Color(0.62, 0.55, 0.18),      # golden hazel
	"priest": Color(0.6, 0.64, 0.68),      # silver grey
	"paladin": Color(0.27, 0.38, 0.72),    # deep blue
	"hunter": Color(0.33, 0.52, 0.22),     # green
	"shaman": Color(0.36, 0.18, 0.07),     # dark brown
	"druid": Color(0.7, 0.45, 0.16),       # orange amber
}


## The class's eyes (and face, FACES) for Humanoid.build: the iris in EYE_COLORS, the warlock's black through and through.
static func eyes_of(class_id: String) -> Dictionary:
	if class_id == "warlock":
		return {"mh_void_eyes": true}
	var out := {"mh_eyes": EYE_COLORS[class_id]} if EYE_COLORS.has(class_id) else {}
	if FACES.has(class_id):
		out["mh_face"] = FACES[class_id]
	return out


## A face and skin of the class's own on the shared body (Humanoid._build_mh): the body's blend
## shape (tools/pipeline/mh_face.py) and <name>_color.png (skin_bake.py). The shaman is Native
## American.
const FACES := {"shaman": "native"}


## The class's look for Humanoid.build (also the title screen's hero preview).
static func look_of(class_id: String) -> Dictionary:
	var c: Dictionary = CLASSES[class_id]
	if MH_HEROES:
		var mlook := {"mh": "male", "dress": mh_dress(class_id, Items.starter_kit(class_id))}
		mlook.merge(eyes_of(class_id))
		for k in ["weapon", "offhand", "shield", "bow", "weapon_rot"]:
			if c.has(k):
				mlook[k] = c[k]
		return mlook
	var look := {"outfit": c.outfit, "pick": [0.0] + Array(c.pick).slice(1)}
	for k in ["weapon", "offhand", "shield", "bow", "weapon_rot"]:
		if c.has(k):
			look[k] = c[k]
	if c.helmet:
		look["helmet"] = "res://assets/characters/warrior/helmet.glb"
	if class_id == "warrior":
		look["layers"] = {"legs": LEG_LAYERS.plate, "shoulders": SHOULDER_LAYERS.plate}
	if ROBES.has(class_id):
		look["robe"] = ROBES[class_id]
	if HEADS.has(class_id):
		var hd: Array = HEADS[class_id]
		if hd[0] != null:
			look["hair"] = hd[0]
		if float(hd[1]) > 0.0:
			look["beard"] = [hd[1], hd[2]]
		look["skin_tone"] = hd[3]
		look["eye_color"] = hd[4]
	if HAIRSTYLES.has(class_id):
		look["bald"] = true                        # the bald head with its own hairstyle
		look["hair_style"] = HAIRSTYLES[class_id]
	return look


## Each class's hairstyle (tools/pipeline/hair.py, Humanoid.set_hairstyle).
const HAIRSTYLES := {
	"warrior": "crop", "mage": "long", "rogue": "knot", "priest": "neat", "paladin": "swept",
	"warlock": "slick", "hunter": "messy", "shaman": "braids", "druid": "wild",
}


## Each class's own head on the shared base body (Humanoid hair, beard; body_slots.gdshader):
## [hair colour (null: the texture's dark brown), beard (0 none, 0.55 a chin beard and moustache,
## 1 full), beard colour, skin, eyes] (the painted face of the bald head, body_slots.gdshader).
const HEADS := {
	"warrior": [Color(0.3, 0.17, 0.09), 1.0, Color(0.26, 0.15, 0.08), Color(0.8, 0.6, 0.46), Color(0.33, 0.21, 0.11)],
	"mage": [Color(0.34, 0.15, 0.07), 0.0, Color.BLACK, Color(0.87, 0.69, 0.57), Color(0.3, 0.44, 0.52)],
	"rogue": [Color(0.05, 0.045, 0.045), 1.0, Color(0.045, 0.04, 0.04), Color(0.78, 0.58, 0.45), Color(0.28, 0.2, 0.12)],
	"priest": [Color(0.92, 0.68, 0.34), 0.0, Color.BLACK, Color(0.88, 0.71, 0.59), Color(0.33, 0.45, 0.55)],
	"paladin": [Color(0.62, 0.45, 0.24), 0.55, Color(0.55, 0.4, 0.21), Color(0.84, 0.64, 0.5), Color(0.38, 0.42, 0.44)],
	"warlock": [Color(0.04, 0.035, 0.035), 1.0, Color(0.035, 0.03, 0.03), Color(0.8, 0.63, 0.53), Color(0.3, 0.38, 0.2)],
	"hunter": [Color(0.66, 0.27, 0.08), 0.55, Color(0.58, 0.25, 0.09), Color(0.86, 0.66, 0.52), Color(0.3, 0.42, 0.22)],
	"shaman": [Color(0.035, 0.028, 0.026), 0.0, Color.BLACK, Color(0.55, 0.37, 0.26), Color(0.25, 0.16, 0.08)],
	"druid": [Color(0.38, 0.26, 0.15), 1.0, Color(0.34, 0.24, 0.14), Color(0.74, 0.54, 0.4), Color(0.34, 0.4, 0.2)],
}


## A robe for anyone else in a cloth chest piece.
## The class headgear's look (Items.CLASS_HEADS), after the title paintings: part -> colour; a
## colour of null is the class robe's cloth (ROBES).
const CLASS_HEAD_LOOKS := {
	"warrior": {"gear/plate_head_visor": MH_STEEL},
	"paladin": {"gear/paladin_mantle": Color(0.86, 0.84, 0.78), "gear/paladin_head": Color(0.78, 0.6, 0.24)},
	"mage": {"gear/mage_head": null},
	"priest": {"gear/priest_head": Color(0.86, 0.84, 0.78), "gear/priest_trim": Color(0.72, 0.56, 0.22)},
	"warlock": {"gear/cloth_head": null, "gear/warlock_horns": Color(0.2, 0.17, 0.15)},     # (the plain hood: its own one stood out too wide)
	"rogue": {"gear/rogue_head": Color(0.1, 0.1, 0.1), "gear/rogue_veil": Color(0.045, 0.043, 0.045)},
	"hunter": {"gear/cloth_head": Color(0.18, 0.3, 0.14)},     # (the plain hood: its own one ballooned round the head)
	"shaman": {"gear/shaman_band": Color(0.55, 0.16, 0.1)},
	"shaman_headdress": {"gear/shaman_brow": [Color(0.5, 0.045, 0.035), 0, Color(0.03, 0.16, 0.42)],
		"gear/shaman_feathers": [Color(0.86, 0.84, 0.79), 0, Color(0.075, 0.05, 0.036)]},
	"druid": {"gear/druid_leaves": Color(0.2, 0.33, 0.1), "gear/druid_leaves2": Color(0.55, 0.33, 0.1),
		"gear/druid_wreath": Color(0.2, 0.13, 0.08), "gear/druid_antlers": Color(0.52, 0.41, 0.28)},     # (tools/pipeline/mh_antlers.py)
}
const ROBE_PLAIN := [Color(0.35, 0.3, 0.24), Color(0.6, 0.53, 0.4), Color(0.16, 0.13, 0.1)]
## The casters' robes (Humanoid.set_robe): [cloth, embroidery, accent (panel, belt, hem, cuffs)];
## muted, like dyed wool and linen; the warlock red with black.
const ROBES := {
	"mage": [Color(0.13, 0.17, 0.32), Color(0.66, 0.6, 0.44), Color(0.06, 0.08, 0.15)],
	"priest": [Color(0.78, 0.76, 0.7), Color(0.66, 0.55, 0.3), Color(0.5, 0.47, 0.42)],
	"warlock": [Color(0.28, 0.035, 0.03), Color(0.36, 0.05, 0.04), Color(0.03, 0.025, 0.025)],
	"druid": [Color(0.22, 0.27, 0.16), Color(0.5, 0.4, 0.24), Color(0.12, 0.14, 0.08)],
}
## The thread of an undyed Embroidered Robe: brighter than the robes' own trims (they were lost on it).
const ROBE_THREAD := {"mage": Color(0.78, 0.58, 0.24), "priest": Color(0.74, 0.55, 0.2), "warlock": Color(0.72, 0.36, 0.1),
	"druid": Color(0.66, 0.54, 0.26)}


func set_level(level: int) -> void:
	stats.setup(level, stats.base)
	for ps: Array in passives():
		if stats.level >= int(ps[0]):
			_slot_passive(ps[1])
	for tt: Array in totems():
		if stats.level >= int(tt[0]):
			_slot_totem(tt[1])
	_level_passives()


func _level_passives() -> void:
	if cls == "paladin":
		RisingSoul.warm()                 # (while the world loads: ready for his first Absolution)
	stats.cheat_death_cd = 120.0 if has_passive("Cheat Death") else 0.0
	stats.prey_on_weak = has_passive("Prey on the Weak")
	stats.poison_resist = has_passive("Poison Resistance")
	stats.deep_wounds = has_passive("Deep Wounds")
	stats.master_of_arms = has_passive("Master of Arms")
	stats.damage_bonus = (1.1 if has_passive("Arcane Domination") else 1.0) \
			* (1.15 if has_passive("Master of the Arcane") else 1.0)      # mage passive (level 14) and perk (level 2)
	stats.calm_regen = 2.0 if has_passive("Calm Mind") else 1.0        # priest perk: out of combat, mana back twice as fast
	var mm := 1.5 if has_passive("Master of the Arcane") else 1.0      # mage perk: 50% more mana (and 15% more damage, above)
	# (shaman and paladin perks: half his Attack as Magic too)
	var mental := 0.5 if has_passive("Mental Strength") or has_passive("Holy Strength") else 0.0
	if mm != stats.mana_mult or mental != stats.attack_to_magic:
		stats.mana_mult = mm
		stats.attack_to_magic = mental
		stats.recompute()
	if bear:
		stats.attack = stats.magic      # Bear Form fights with Magic as Attack


# --- input -------------------------------------------------------------------------------

## The Eye of Kilrog gone (Esc, his death, its time up, a new one cast): the view back on him.
func end_eye() -> void:
	if eye and is_instance_valid(eye):
		eye.dismiss()
	eye = null
	cam_yaw = 0.0


## What the movement keys and a right drag turn: the hero, or his Eye of Kilrog while it is out.
func _steered() -> Node3D:
	return eye if eye else self


## Right button held: he (or the Eye) faces where the camera looks. Not while stunned, frozen or
## terrified: then the drag only looks round, and he turns that way once he is himself again.
func _turn_to_view() -> void:
	if stats.stunned():
		return
	_steered().rotation.y += cam_yaw
	cam_yaw = 0.0


func _input(event: InputEvent) -> void:
	_autorun_input(event)            # every key, also those the HUD or a menu takes


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				_lmb = mb.pressed
				if mb.pressed:
					if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
						_press_pos = mb.position         # (a second button mid-drag: the first one's spot)
					_drag = 0.0
					_press_t = Time.get_ticks_msec()
					_chord = _rmb
				elif _is_click():
					_click_target(mb.position, false)
			MOUSE_BUTTON_RIGHT:
				_rmb = mb.pressed
				if mb.pressed:
					if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
						_press_pos = mb.position         # (a second button mid-drag: the first one's spot)
					_drag = 0.0
					_press_t = Time.get_ticks_msec()
					_chord = _lmb
					# Right drag steers the hero (or his Eye of Kilrog): face where the camera looks.
					_turn_to_view()
				elif _is_click():
					_click_target(mb.position, true)
			MOUSE_BUTTON_MIDDLE:
				if mb.pressed:
					# Camera back behind the hero, at the default angle.
					cam_yaw = 0.0
					cam_pitch = deg_to_rad(-18.0)
			MOUSE_BUTTON_WHEEL_UP:
				zoom = maxf(ZOOM_MIN, zoom * 0.9)
				_zoom_save_at = Combatant.now() + 1.0
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom = minf(ZOOM_MAX, zoom * 1.1)
				_zoom_save_at = Combatant.now() + 1.0
		if not (_lmb or _rmb) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# Released after a drag: the cursor back where the press began (leaving the captured
			# mode put it in the middle of the screen).
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().warp_mouse(_press_pos)
	elif event is InputEventMouseMotion and (_lmb or _rmb):
		var mm := event as InputEventMouseMotion
		_drag += mm.relative.length()
		if _drag > 3.0 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED      # (only a drag hides the cursor; a click leaves it be)
		if _rmb and not stats.stunned():
			_turn_to_view()
			_steered().rotation.y -= mm.relative.x * MOUSE_SENS
		else:
			cam_yaw -= mm.relative.x * MOUSE_SENS
		cam_pitch = clampf(cam_pitch - mm.relative.y * MOUSE_SENS, deg_to_rad(-80), deg_to_rad(60))
	elif event is InputEventKey and event.pressed and not event.echo and KeyBinds.slot_for(event as InputEventKey) >= 0:
		use_ability(KeyBinds.slot_for(event as InputEventKey) + 1)     # the action bars' keys (KeyBinds)
	elif KeyBinds.action(event, "target_next"):
		_tab_target()
	elif KeyBinds.action(event, "camp"):
		toggle_camp()
	elif KeyBinds.action(event, "auto_attack"):
		if target and not target.stats.dead:
			auto_attacking = not auto_attacking
	elif event is InputEventKey and event.pressed and _zoom_key(event as InputEventKey) != 0:
		# Zoom with "-" (out) and "." (in), by the printed key (German layout: "-" sits right
		# of "."); holding repeats. Keypad - and + work too.
		zoom = clampf(zoom * (1.1 if _zoom_key(event as InputEventKey) > 0 else 0.9), ZOOM_MIN, ZOOM_MAX)
		_zoom_save_at = Combatant.now() + 1.0
	elif event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.physical_keycode == KEY_G and KeyBinds.mods_of(ke) & ~KeyBinds.SHIFT == 0:      # (sprinting too)
			use_potion()


## 1 = zoom out ("-"), -1 = zoom in ("."), 0 = not a zoom key.
## Num Lock: run forward until a key is pressed that isn't strafing or turning (or Num Lock again).
var autorun := false
## Keys that leave autorun running: steering, jumping, and the windows (bags, the world map,
## the abilities, help), which should never stop the hero (opening the map looked like a pause).
const AUTORUN_KEEPS := ["strafe_left", "strafe_right", "turn_left", "turn_right", "jump", "sprint", "bags", "map", "spellbook", "help"]


## Autorun switched on with the sprint key held: it sprints on after the key is let go, until the
## key is pressed anew or the autorun ends.
var autorun_sprint := false


func _toggle_autorun() -> void:
	autorun = not autorun
	autorun_sprint = autorun and Input.is_action_pressed("sprint")


func _autorun_input(event: InputEvent) -> void:
	# Mouse button 4 (the back side button) toggles it too, and the middle button (which also
	# puts the camera back behind the hero); other mouse buttons leave it be.
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_MIDDLE]:
			_toggle_autorun()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.is_action("autorun") and KeyBinds.slot_for(event as InputEventKey) < 0:
		_toggle_autorun()
		return
	if not autorun:
		return
	if event.is_action("sprint"):
		autorun_sprint = false                  # (Shift anew: sprinting while it is held, then running)
	for a in AUTORUN_KEEPS:
		if event.is_action(a):
			return
	if String(ability_by_key(_ability_key(event as InputEventKey)).get("id", "")) == "blink":
		return                                  # Blink: the run goes on from where it lands
	autorun = false


## The action bar slot (1-12) a key presses (KeyBinds), 0 for none.
func _ability_key(ev: InputEventKey) -> int:
	return KeyBinds.slot_for(ev) + 1


func _zoom_key(e: InputEventKey) -> int:
	var label := e.key_label
	if label == KEY_MINUS or e.keycode == KEY_KP_SUBTRACT:
		return 1
	if label == KEY_PERIOD or e.keycode == KEY_KP_ADD:
		return -1
	return 0


## A button's release is a click (target what is under the mouse, or clear the target) only
## after a short press of that button alone without dragging: letting go after running with
## both buttons, or after holding one to look, used to drop the target and stop the
## auto-attack.
var _press_t := 0
var _chord := false


func _is_click() -> bool:
	var was_chord := _chord
	if _lmb or _rmb:
		_chord = true                 # the other button still down: part of a two-button run
	return not was_chord and not (_lmb or _rmb) and _drag < 6.0 and Time.get_ticks_msec() - _press_t < 400


func _click_target(screen_pos: Vector2, attack: bool) -> void:
	var e := enemy_at(screen_pos)
	if e:
		set_target(e)
		if attack:
			auto_attacking = true
	elif not attack:
		set_target(null)


## Line of sight for an area spell: nothing solid between a point at chest height over `from`
## (the hero, or where the spell lands) and the enemy's middle. Walls, rocks, buildings and the
## ground block (collision layer 1; in a dungeon its rock); other units don't.
func in_sight(from: Vector3, e: Node3D) -> bool:
	var a := from + Vector3(0, 1.2, 0)
	var b := e.global_position + Vector3(0, 0.8, 0)
	if World.dungeon:
		return World.dungeon.open_between(a, b)
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [get_rid(), (e as CollisionObject3D).get_rid() if e is CollisionObject3D else RID()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty() and OS.get_cmdline_user_args().has("--sight-log"):
		print("SIGHT blocked by %s at %s" % [hit.collider, (hit.position as Vector3).snapped(Vector3.ONE * 0.1)])      # test
	return hit.is_empty()


## The living enemy under a point of the screen: its body hit by a ray from the camera, else
## (the bodies are slimmer than the models: small creatures and far ones were hard to click)
## the one whose middle is nearest on screen within PICK_PX, the closer one first.
const PICK_PX := 45.0


func enemy_at(screen_pos: Vector2) -> Enemy:
	if camera == null:
		return null
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 90.0
	var q := PhysicsRayQueryParameters3D.create(from, to, 2)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider is Enemy and not (hit.collider as Enemy).stats.dead:
		return hit.collider
	var best: Enemy = null
	var best_score := INF
	for e in World.enemies:
		if e.stats.dead or not e.visible or e.controller != null:
			continue
		var mid := e.global_position + Vector3(0, 0.9 * float(e.data.get("scale", 1.0)), 0)
		var dist := camera.global_position.distance_to(mid)
		if dist > 90.0 or camera.is_position_behind(mid):
			continue
		var px := camera.unproject_position(mid).distance_to(screen_pos)
		if px > PICK_PX:
			continue
		var score := px + dist * 0.5
		if score < best_score:
			best_score = score
			best = e
	return best


## Tab: the nearest enemy in the fight first, then the nearest in front; repeated presses cycle.
const TAB_IDLE := 37.5               ## m out of combat (25 until 0.59)
const TAB_IDLE_COMBAT := 12.5        ## m in combat
func _tab_target() -> void:
	# Enemies fighting the hero first (nearest first, any direction within 40 m, so far casters
	# stay reachable); the rest only when nearer than TAB_IDLE m (TAB_IDLE_COMBAT while the hero
	# is in combat, so Tab doesn't wander off to bystanders) and in front.
	var idle_range := TAB_IDLE_COMBAT if stats.in_combat() else TAB_IDLE
	var fwd := -global_transform.basis.z
	var cands: Array = []
	for e in World.enemies:
		if e.stats.dead or not e.visible or e.controller != null:
			continue
		var d := e.global_position - global_position
		d.y = 0
		var fighting := e.state == Enemy.State.CHASE and not e.is_feared()
		if fighting:
			if d.length() > 40.0:
				continue
			cands.append([d.length(), e])
			continue
		if d.length() > idle_range or (d.length() > 3.0 and fwd.angle_to(d.normalized()) > deg_to_rad(75)):
			continue
		cands.append([d.length() + 1000.0, e])          # after every one in the fight
	if cands.is_empty():
		return
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var i := 0
	for k in cands.size():
		if cands[k][1] == target:
			i = (k + 1) % cands.size()
	set_target(cands[i][1])


## The closest live enemy within `max_dist`; one behind the hero counts 15 m farther.
func _nearest_hostile(max_dist: float) -> Enemy:
	var fwd := -global_transform.basis.z
	var best: Enemy = null
	var best_score := INF
	for e in World.enemies:
		if e.stats.dead or not e.visible or e.state == Enemy.State.RETURN or e.controller != null:
			continue
		var d := e.global_position - global_position
		d.y = 0
		if d.length() > max_dist:
			continue
		var score := d.length() + (15.0 if d.length() > 3.0 and fwd.angle_to(d.normalized()) > deg_to_rad(75) else 0.0)
		if score < best_score:
			best_score = score
			best = e
	return best


func set_target(e: Enemy) -> void:
	target = e
	if e == null:
		auto_attacking = false


# --- combat ------------------------------------------------------------------------------

func abilities() -> Array:
	return abilities_of(cls)


static func abilities_of(class_id: String) -> Array:
	match class_id:
		"mage":
			return ABILITIES_MAGE
		"rogue":
			return ABILITIES_ROGUE
		"priest":
			return ABILITIES_PRIEST
		"paladin":
			return ABILITIES_PALADIN
		"warlock":
			return ABILITIES_WARLOCK
		"hunter":
			return ABILITIES_HUNTER
		"shaman":
			return ABILITIES_SHAMAN
		"druid":
			return ABILITIES_DRUID
	return ABILITIES_WARRIOR


## The action bars: SLOTS slots, each an ability id or "" (abilities menu, saved). The first BAR
## are the main bar (keys 1–6), the next BAR the second bar above it (Shift+1–4, F1, F2), the last BAR the
## third bar above that (Alt+1–6: the hunter's beast). Every ability's "key" is its default slot
## (7 and up: the second bar, 13 and up the third; past SLOTS: the first free slot).
const BAR := 6
const SLOTS := 18
var loadout: Array = []


## The keys of slot i (0-based) as shown: "1", "5 or F", "Shift+2", "—" (KeyBinds).
static func key_name(i: int) -> String:
	return KeyBinds.slot_text(i)


func reset_loadout() -> void:
	loadout = []
	loadout.resize(SLOTS)
	loadout.fill("")
	for a in abilities():
		if int(a.key) >= 1 and int(a.key) <= SLOTS:
			# ("replaces": it shares its slot with a starter ability, the starter's until learned)
			if not a.has("replaces") or stats.level >= int(a.level):
				loadout[int(a.key) - 1] = a.id
	for a in abilities():
		if int(a.key) > SLOTS and not a.get("book", false) and loadout.has(""):
			loadout[loadout.find("")] = a.id          # (no default slot: the first free one)


## Sets the loadout from a save (unknown ids are dropped). A save from before the second or third
## bar gets the new bars' defaults; an ability whose default is on a new bar moves there (the
## hunter's beast abilities from F3–F6 to the third bar).
func set_loadout(ids: Array) -> void:
	if ids.size() < SLOTS and ids.size() % BAR == 0:
		ids = ids.duplicate()
		var had := ids.size()
		for i in range(had, SLOTS):
			var d := ""
			for a in abilities():
				if int(a.key) == i + 1:
					d = a.id
			var was := ids.find(d) if d != "" else -1
			if was >= 0 and was < BAR:
				d = ""                    # (put on the main bar by hand: it stays there)
			elif was >= 0:
				ids[was] = ""
			ids.append(d)
	if ids.size() != SLOTS:
		return
	var known := abilities().map(func(a): return a.id)
	const RENAMED := {"battle_cry": "battle_horn", "dread": "fear"}      # saves from before an ability was renamed ("drain_life" is its own again: Drain Life)
	for i in SLOTS:
		var id := String(RENAMED.get(String(ids[i]), String(ids[i])))
		loadout[i] = id if id in known else ""
	loadout_changed.emit()


## Abilities added to the game after a save was made: put on the bars once when it loads, if
## already learned. `known`: the class's ability ids when it was saved (saves from before this
## was kept: all but ADDED_LATER).
const ADDED_LATER := ["raptor_strike", "mongoose_bite", "victory_rush", "aspect_cheetah", "hamstring"]


func slot_new_abilities(known: Variant) -> void:
	for a in abilities():
		var seen: bool = a.id in known if known is Array else not a.id in ADDED_LATER
		if not seen and stats.level >= int(a.level):
			_slot_ability(a)
	loadout_changed.emit()


## The paladin's heals were renamed: Holy Light is Flash of Light now, Healing Light is Holy Light.
## A save from before that (`known`, its ability ids, has no Flash of Light): `ids` under the new names.
static func renamed_heals(ids: Array, known: Variant) -> Array:
	if known is Array and "flash_of_light" in known:
		return ids
	return ids.map(func(id): return {"holy_light": "flash_of_light", "healing_light": "holy_light"}.get(id, id))


func ability_ids() -> Array:
	return abilities().map(func(a): return a.id)


## Passive slots: PASSIVE_SLOTS passive names or "" (abilities menu, saved). A passive works only
## while learned and in a slot; a newly learned one goes into a free slot by itself.
const PASSIVE_SLOTS := 3
var passive_loadout: Array = ["", "", ""]


## [level, name, text] of every passive of the class.
func passives() -> Array:
	return AbilityText.PASSIVES.get(cls, [])


func passive_level(name: String) -> int:
	for ps: Array in passives():
		if ps[1] == name:
			return int(ps[0])
	return 999


## [level, name, text] of every perk of the class (AbilityText.PERKS: no slot, always on once
## learned).
func perks() -> Array:
	return AbilityText.PERKS.get(cls, [])


## A passive in a slot, or a perk, learned.
func has_passive(name: String) -> bool:
	for pk: Array in perks():
		if pk[1] == name:
			return stats.level >= int(pk[0])
	return name in passive_loadout and stats.level >= passive_level(name)


## Puts a learned passive into the first free passive slot (if it isn't slotted yet).
func _slot_passive(name: String) -> void:
	if name in passive_loadout:
		return
	var free := passive_loadout.find("")
	if free >= 0:
		passive_loadout[free] = name


## The abilities menu's choice, or a save's (unknown names dropped). `fill` (a save's): learned
## passives added to the game since then take free slots; `known`: the class's passives when it
## was saved (null, a save from before this was kept: any missing one counts as new). A slot
## emptied by the player stays empty.
func set_passive_loadout(names: Array, fill := false, known: Variant = null) -> void:
	if names.size() != PASSIVE_SLOTS:
		return
	for i in PASSIVE_SLOTS:
		var n := String(names[i])
		passive_loadout[i] = n if passive_level(n) < 999 else ""
	if fill:
		for ps: Array in passives():
			if stats.level >= int(ps[0]) and not String(ps[1]) in names and not (known is Array and String(ps[1]) in known):
				_slot_passive(ps[1])
	_level_passives()
	loadout_changed.emit()


## Totem slots (shaman): one for each school (Totem.SCHOOLS), a totem's name or "" (abilities menu,
## saved). A newly learned totem goes into its school's slot by itself while that is empty.
var totem_loadout: Array = ["", "", "", ""]


## [level, name, text] of every totem of the class (only the shaman has any).
func totems() -> Array:
	return AbilityText.TOTEMS if cls == "shaman" else []


func has_totem(name: String) -> bool:
	return name in totem_loadout and totems().any(func(tt): return tt[1] == name and stats.level >= int(tt[0]))


func _slot_totem(name: String) -> void:
	var i := Totem.slot_of(name)
	if i >= 0 and totem_loadout[i] == "":
		totem_loadout[i] = name


## Puts a totem into its school's slot, in the place of the one there; `name` "" empties slot i.
func set_totem(name: String, i := -1) -> void:
	if name != "":
		i = Totem.slot_of(name)
	if i >= 0:
		totem_loadout[i] = name
		loadout_changed.emit()


## A save's totems (each into its own school's slot, whatever the order). `known`: the totems there
## were when it was saved; one added since goes into its slot if that is empty (null, a save from
## before the totem slots: every learned one does).
func load_totems(names: Array, known: Variant = null) -> void:
	totem_loadout = ["", "", "", ""]
	for tt: Array in totems():
		if tt[1] in names:
			_slot_totem(tt[1])
	for tt: Array in totems():
		if stats.level >= int(tt[0]) and not (known is Array and tt[1] in known):
			_slot_totem(tt[1])
	loadout_changed.emit()


func ability_by_id(id: String) -> Dictionary:
	for a in abilities():
		if a.id == id:
			return a
	return {}


## The ability in slot i (0-based), {} if empty.
## The ability in slot i (0-based), {} if empty or not learned yet (an empty slot until then).
func slot_ability(i: int) -> Dictionary:
	var a := ability_by_id(String(loadout[i])) if i >= 0 and i < loadout.size() and loadout[i] != "" else {}
	return a if not a.is_empty() and stats.level >= int(a.level) else {}


func slot_of(id: String) -> int:
	return loadout.find(id)


## A newly learned ability not on the bar goes into the first free slot (empty, or holding an
## ability not learned yet), its default slot first.
func _slot_ability(ab: Dictionary) -> void:
	if slot_of(ab.id) >= 0 or ab.get("book", false):
		return                     # ("book": seldom used, kept off the bar unless put there by hand)
	if ab.has("replaces") and slot_of(String(ab.replaces)) >= 0:
		loadout[slot_of(String(ab.replaces))] = ab.id      # (the starter it follows leaves the bar: in the menu, N)
		return
	var lv := {}
	for a in abilities():
		lv[a.id] = int(a.level)
	var free := func(i: int) -> bool:
		return String(loadout[i]) == "" or int(lv.get(String(loadout[i]), 0)) > stats.level
	var k := int(ab.key) - 1
	if k >= 0 and k < SLOTS and free.call(k):
		loadout[k] = ab.id
		return
	for i in SLOTS:
		if free.call(i):
			loadout[i] = ab.id
			return


func ability_by_key(key: int) -> Dictionary:
	return slot_ability(key - 1)


const ABSOLUTION_BELOW := 0.2           ## Absolution: the share of its health the target must be under
## What it leaves on a target that lives: for ABSOLUTION_TIME s it deals less, strikes slower and
## takes more damage (a debuff named after the ability: its icon and tooltip).
const ABSOLUTION_TIME := 20.0
const ABSOLUTION_MARK := {"damage": 0.8, "attack_speed": 0.8, "dmg_taken": 1.2}


## Usable in a stun: they break out of it.
const WHILE_STUNNED := ["blink", "vanish", "divine_shield"]
const DIVINE_SHIELD_TIME := 8.0


## Why an ability can't be used right now ("" = it can).
func ability_problem(a: Dictionary, ignore_gcd := false) -> String:
	if a.is_empty():
		return "Nothing on that key"        # an empty slot (or not learned yet)
	var t := Combatant.now()
	if stats.level < int(a.level):
		return "Learned at level %d" % a.level
	if stats.dead or (stats.stunned() and a.id not in WHILE_STUNNED):
		return "Can't do that now"
	if (charges_of(a) <= 0 if a.has("charges") else t < float(cooldowns.get(a.id, 0.0))):
		return "Not ready yet"
	if not a.id in OFF_GCD and t < gcd_until and not ignore_gcd:
		return "Not ready yet"
	if bear and a.id != "bear_form":
		return "Not in Bear Form"
	if wolf:
		return WOLF_NO_SPELLS
	if whirling and a.id not in ["whirlwind", "battle_horn"]:
		return "Whirlwinding"
	if not casting.is_empty():
		return "Already casting"
	if stats.rage < float(a.get("rage", 0)):
		return "Not enough rage"
	if stats.mana < mana_cost(a):
		return "Not enough mana"
	if stats.energy < energy_cost(a):
		return "Not enough energy"
	if (a.id == "sap" or a.id == "ambush") and not stealthed:
		return "Only in stealth"
	if (a.id == "eviscerate" or a.id == "rupture") and combo <= 0:
		return "No combo points"
	if a.id == "evocation" and stats.mana >= stats.max_mana:
		return "Mana is full"
	if a.id == "ward_of_darkness" and not stats.has_buff("shadowform"):
		return "Only in Shadow Form"
	if a.id == "rain_dance":
		if stats.in_combat():
			return "Not while in combat"
	if a.id == "life_tap":
		if stats.mana >= stats.max_mana:
			return "Mana is full"
		if stats.hp <= _life_tap_cost() + 1:
			return "Not enough health"
	if a.id in SHOTS and a.id != "mark_prey" and not equipped.has("ranged"):
		return "Needs a ranged weapon"
	var pet_why := _pet_problem(a)
	if pet_why != "":
		return pet_why
	if a.id == "holy_shield" and not holds_shield():
		return "Needs a shield"
	match a.id:
		"battle_horn", "thunder_clap", "frost_ring", "mana_shield", "blink", "whirlwind", "blastwave":
			return ""
		"stealth", "town_teleport", "ancestral_recall":
			return "Not while in combat" if stats.in_combat() else ""
		"overwhelm":
			if t > overwhelm_until:
				return "Only after a miss or dodge"
		"victory_rush":
			if not victory_ready:
				return "Only after a kill"
	if a.get("self", false):
		return ""
	if target == null or target.stats.dead:
		return "No target"
	if a.id == "absolution" and target.stats.hp >= target.stats.max_hp * ABSOLUTION_BELOW:
		return "Only below %d%% health" % roundi(ABSOLUTION_BELOW * 100.0)
	if a.id == "counterspell" and target._cast.is_empty():
		return "It isn't casting a spell"            # (nothing spent on a target that casts nothing)
	if a.id == "mind_control" and not target.can_mind_control():
		return "Already yours" if target.controller == self else "Too strong to control"     # (champions and bosses)
	if a.id == "dark_command":
		if target.controller != null:
			return "It obeys you already"
		if target.command_immune():
			return "Immune"
	var d := _target_distance()
	if a.has("range") and float(a.range) > 0.0:
		if d > ability_range(a):
			return "Out of range"
		if d < float(a.get("min_range", 0.0)):
			return "Too close (at least %d m)" % roundi(float(a.min_range))
		if not a.get("any_facing", false) and not _facing_target(90.0):
			return "You must face the target"    # (any_facing: the pure damage-over-time spells, behind him too)
		if float(a.range) > 6.0 and not in_sight(global_position, target):
			return "Target not in line of sight"         # (a wall, the dungeon's rock, a hill between)
		if float(a.range) > 6.0 and World.smoke_blocks(global_position, target.global_position):
			return SMOKE_HIDES                           # (Smoke Screen: one inside, one outside)
		return ""
	if a.id == "charge":
		if stats.in_combat() and not has_passive("Juggernaut"):
			return "Not in combat"
		if d < 8.0 or d > 25.0:
			return "Out of range (8–25 m)"
		if not in_sight(global_position, target) or not _charge_clear(target):
			return "Target not in line of sight"     # (round a corner of the maze he ran into the wall)
		return ""
	if d > _melee_reach(target):
		return "Out of range"
	if not a.get("any_facing", false) and not _facing_target(75.0 if _moving() else 60.0):
		return "You must face the target"    # (any_facing: Rend and Rupture, pure bleeds)
	return ""


## How far `a` reaches (Master Marksman: the bow shots further).
func ability_range(a: Dictionary) -> float:
	var r := float(a.get("range", 0.0))
	if r > 0.0 and a.get("id", "") in SHOTS and has_passive("Master Marksman"):
		r += MARKSMAN_RANGE
	return r


## The global cooldown `a` starts (Master Marksman: the bow shots a shorter one).
func gcd_of(a: Dictionary) -> float:
	if a.get("id", "") == "blink" and has_passive("Improved Blink"):
		return BLINK_GCD                 # Improved Blink (mage perk, level 8): a shorter global cooldown after it
	return MARKSMAN_GCD if a.get("id", "") in SHOTS and has_passive("Master Marksman") else GCD


## An ability's cast time now (0: instant): shorter with more cast speed (Bloodlust); Exorcism
## none with Envoy of Light (paladin, level 12).
func cast_time(a: Dictionary) -> float:
	if a.get("id", "") == "exorcism" and has_passive("Envoy of Light"):
		return 0.0
	return float(a.get("cast", 0.0)) / stats.buff_mult("cast_speed")


## The shaman's shocks share their cooldown: any of them used, none is ready until it is over.
const WARDS := ["ward_of_light", "ward_of_darkness"]       ## (one cooldown for both)
const SHOCKS := ["flame_shock", "stone_shock", "frost_shock"]
const SHOCK_BURN_TICKS := 5          ## Flame Shock: every 3 s for 15 s
var _shock_len := 0.0                ## how long the running one is


## The whole length of the cooldown `a` is on now (the action bar's clock): a shock's may be
## another shock's.
func cooldown_running(a: Dictionary) -> float:
	return _shock_len if a.get("id", "") in SHOCKS and _shock_len > 0.0 else cooldown_of(a)


## `a`'s own cooldown (Survivalist: Bear Trap and First Aid shorter).
func cooldown_of(a: Dictionary) -> float:
	if a.get("id", "") in ["bear_trap", "first_aid"] and has_passive("Survivalist"):
		return minf(float(a.cd), SURVIVAL_CD)
	return float(a.cd)


## The spell queue: an ability pressed within QUEUE_WINDOW s of being usable is kept and used
## then (use_ability, _queue_process).
const QUEUE_WINDOW := 0.4
var _queued_key := 0
var _queued_until := 0.0


## How long until `a` could go, as far as the global cooldown and a cast in progress go (its
## own cooldown counts too: a queued one must be ready by then); INF in a channel.
func _blocked_for(a: Dictionary) -> float:
	var t := Combatant.now()
	var own := float(cooldowns.get(a.id, 0.0)) - t if not (a.has("charges") and charges_of(a) > 0) else 0.0
	var wait := maxf(0.0 if a.id in OFF_GCD else gcd_until - t, own)
	if not casting.is_empty():
		if casting.get("channel", false):
			return INF
		wait = maxf(wait, float(casting.end) - t)
	return wait


func _queue_process() -> void:
	if _queued_key == 0:
		return
	if Combatant.now() > _queued_until:
		_queued_key = 0
		return
	var a := ability_by_key(_queued_key)
	if not a.is_empty() and ability_problem(a) == "":
		var k := _queued_key
		_queued_key = 0
		use_ability(k)


## Abilities without the "self" flag that are no attack (they don't start auto-attack).
const NOT_ATTACKS := ["battle_horn", "mana_shield", "blink", "stealth", "mind_control", "dark_command"]
## Attacks that don't start (and Gouge stops) the auto-attack: they take the target out.
const NO_AUTO := ["gouge", "sap", "tame_beast", "pet_attack", "counterspell"]


func use_ability(key: int) -> void:
	var a := ability_by_key(key)
	if a.is_empty():
		return
	if wolf:
		refused.emit(WOLF_NO_SPELLS)     # (before anything of it happens: no target taken, no auto-attack)
		return
	if a.id == "mind_control" and has_passive("Mass Psychosis"):
		a = a.duplicate()
		a.cast = 0.0                     # Mass Psychosis: Mind Control is instant
	# An attack without a target picks the nearest hostile one (preferring those in front).
	var attack: bool = not a.get("self", false) and not a.id in NOT_ATTACKS and stats.level >= int(a.level)
	if attack and (target == null or target.stats.dead):
		var e := _nearest_hostile(30.0)
		if e:
			set_target(e)
	# Any attack on a live target starts auto-attack (like WoW), even when the ability itself
	# can't be used yet (not enough rage, cooldown, out of range).
	var was_auto := auto_attacking
	var starts_auto: bool = not a.get("self", false) and not a.id in NOT_ATTACKS and not a.id in NO_AUTO and target and not target.stats.dead and stats.level >= int(a.level)
	# In stealth not on the press: still a step out of reach of an Ambush, the first white swing
	# went out instead and broke the stealth before the Ambush could land. It starts when the
	# ability actually goes off (below).
	if starts_auto and not stealthed:
		auto_attacking = true
	if a.id == "shadowform" and stats.has_buff("shadowform"):
		_leave_shadowform()                      # pressed again: back out of it (free; SpellFx.ShadowForm fades)
		return
	if a.id == "aspect_cheetah" and stats.has_buff("aspect_cheetah"):
		stats.buffs.erase("aspect_cheetah")      # pressed again: off
		return
	if a.id == "mana_shield" and stats.has_buff("mana_shield"):
		stats.buffs.erase("mana_shield")         # pressed again: off (free, also in a cast; the bubble fades)
		return
	if a.id == "rain_dance" and casting.get("a", {}).get("id", "") == "rain_dance":
		if Combatant.now() - float(casting.start) >= RAIN_LOCK:
			_end_channel()                       # pressed again: he stops dancing (no tap-cancel)
		return
	if a.id == "whirlwind" and whirling:
		# Pressed again: stop spinning, but not in the first WHIRL_LOCK s (no tap-cancel).
		if Combatant.now() - _whirl_started >= WHIRL_LOCK:
			_stop_whirl()
		return
	# During a channel (Drain Life, Mind Flay, Blizzard...) any other ability ends it and goes
	# off (or starts its cast) at once: Mind Blast cuts Mind Flay short, Shadow Bolt Drain Life.
	# Only when the new one can be used, so a press that fails (mana, range) keeps the channel.
	# Counterspell ends his own cast too, or it would always come too late.
	if a.id == "counterspell" and not casting.is_empty() or \
			casting.get("channel", false) and a.id != String(casting.a.id) and Combatant.now() >= gcd_until:
		var running := casting
		casting = {}
		var usable := ability_problem(a) == ""
		casting = running
		if usable:
			_end_channel()
	var why := ability_problem(a)
	if why != "":
		# Pressed a moment early (the global cooldown or a cast about to end): remembered and
		# used the moment it can be (a spell queue, like WoW's), not lost.
		if why in ["Not ready yet", "Already casting"] and _blocked_for(a) <= QUEUE_WINDOW:
			_queued_key = key
			_queued_until = Combatant.now() + QUEUE_WINDOW + 0.1
			return
		refused.emit(why)
		return
	if a.id == "dark_command" and target.command_foe() == null:
		refused.emit("No one near it to attack")      # (looked for on the press only: a search through all enemies)
		return
	_queued_key = 0
	if stats.has_buff("shadowform") and a.id != "shadowform" and a.get("element", "") != "Dark":
		# A Holy spell, heal or ward in Shadow Form: the light drives the shadow out (the form
		# ends, free, as when pressed again) and the spell goes on.
		_leave_shadowform()
	if a.id != "stealth":
		break_camp()                      # (going into stealth at the fire keeps the rest)
	if starts_auto and stealthed:
		auto_attacking = true             # (out of stealth: the ability's own blow comes first)
	var t := Combatant.now()
	if auto_attacking and not was_auto:
		# Auto-attack switched on by this ability: the ability's blow lands first (on a gouged
		# target it is the one that breaks the Gouge), the white swings follow.
		var first := t + CharAnimator.impact("attack1") + 0.15
		_swing_at = maxf(_swing_at, first)
		_off_swing_at = maxf(_off_swing_at, first + stats.swing_time * 0.5)
	_hold_swing(a, t)
	if a.has("channel"):
		# A channel: paid when it starts, then it works every tick while the hero stands still.
		_spend_and_cooldown(a, t)
		var c := target.global_position if target and not a.get("self", false) else global_position
		casting = {"a": a, "start": t, "end": INF if a.get("endless", false) else t + float(a.channel), "target": target, "channel": true,
			"next": t + 0.4, "center": c}
		if a.id == "blizzard":
			_channel_fx = SpellFx.Blizzard.start(Vector3(c.x, World.height_at(c.x, c.z), c.z), BLIZZARD_RADIUS)
		elif a.id == "drain_life":
			_channel_fx = SpellFx.DrainRay.start(self, target)
		elif a.id == "mind_flay":
			_channel_fx = SpellFx.DrainRay.start(self, target, MIND_FLAY_BLUE, 1, 1.8)
			_channel_fx.to_head = true
			_flay_head = SpellFx.MindHead.of(target)
			_flay_head.flaying = true
			target.stats.slow(1.5, MIND_FLAY_SLOW, "Mind Flay")
			Audio.sfx("mind_flay", -21.0)
		elif a.id == "evocation":
			casting.next = t + float(a.tick)
			casting.n = 0
			_channel_fx = SpellFx.Evocation.start(self)
		elif a.id == "rain_dance":
			casting.next = t + float(a.tick)
			_channel_fx = RainDanceFx.start(self)
		elif a.id == "first_aid":
			casting.next = t + float(a.tick)  # (ticks at 1, 2 and 3 s, the last as it ends)
		return
	if cast_time(a) > 0.0:
		# Cast time: the spell goes off at the end, if the hero didn't move (see _cast_process).
		casting = {"a": a, "start": t, "end": t + cast_time(a), "target": target}
		gcd_until = t + gcd_of(a)
		gcd_len = gcd_of(a)
		return
	_spend_and_cooldown(a, t)
	var at := target
	_execute(a)
	if _procs_cast(a) and a.has("element") and not a.get("self", false) and at and float(a.get("range", 0.0)) > 0.0:
		_cast_enchant(at)                    # an instant spell at a target (Ignite...)
	_opener = false                      # an ability without a hit doesn't keep it for later


## Casters don't swing while they cast: a spell (cast, channel or instant) holds the auto-attack
## until a full swing after it ends, so the staff is only the fallback when the mana runs out.
func _hold_swing(a: Dictionary, t: float) -> void:
	if not (cls in CASTERS) or bear or _base_mana(a) <= 0.0 or a.id == "stormstrike" or a.get("weapon_enchant", false):      # (for the weapon blows themselves)
		return
	var ends := t + (float(a.channel) if a.has("channel") else cast_time(a))
	_swing_at = maxf(_swing_at, ends + stats.swing_time)


## An ability's mana cost as listed: "mana", or "mana_pct" of the max mana (Arcane Missiles).
func _base_mana(a: Dictionary) -> float:
	if a.has("mana_pct"):
		return roundf(stats.max_mana * float(a.mana_pct))
	return float(a.get("mana", 0))


## What it costs now: nothing with Clearcasting up.
## An ability's energy (rogue): Sap free with Master of Subtlety.
func energy_cost(a: Dictionary) -> float:
	if a.get("id", "") == "sap" and has_passive("Master of Subtlety"):
		return 0.0
	return float(a.get("energy", 0))


func mana_cost(a: Dictionary) -> float:
	if stats.has_buff("clearcasting"):
		return 0.0
	if stats.has_buff("shadowform") and a.get("element", "") == "Dark" and not a.get("full_mana", false):
		return roundf(_base_mana(a) * 0.5)          # Shadow Form: shadow spells at half the mana
	return _base_mana(a)


func _spend_and_cooldown(a: Dictionary, t: float) -> void:
	var paid := _base_mana(a)
	stats.rage -= float(a.get("rage", 0))
	if paid > 0.0 and stats.has_buff("clearcasting"):
		stats.buffs.erase("clearcasting")          # this one is free
		paid = 0.0
	elif paid > 0.0:
		paid = mana_cost(a)                        # (Shadow Form: shadow spells at half)
	stats.mana = maxf(0.0, stats.mana - paid)
	stats.energy -= energy_cost(a)
	if cls == "mage" and has_passive("Clearcasting") and randf() < CLEARCAST_CHANCE:
		# Mage perk (level 4): any spell may make the next one free.
		stats.add_buff("clearcasting", CLEARCAST_TIME, {})
		World.float_text(global_position + Vector3(0, 2.4, 0), "Clearcasting", Color(0.8, 0.6, 1.0), 30, self)
		Audio.sfx("magic", -6.0, 1.5)
	if a.id != "stealth" and a.id != "sap":                # Sap keeps the rogue hidden
		# The opener: remembered for the hit this ability makes (stealth is gone by then).
		_opener = stealthed
		_break_stealth()
	if stats.uses_mana and _base_mana(a) > 0.0:
		stats.last_cast = t
	if float(a.cd) > 0.0 and not (a.id == "charge" and has_passive("Juggernaut")) and not (a.id == "stealth" and has_passive("Master of Subtlety")) \
			and not (a.id == "blink" and has_passive("Improved Blink") and not stats.in_combat()):
		if a.has("charges"):
			var n := charges_of(a)
			if n >= int(a.charges):
				cooldowns[a.id] = t + cooldown_of(a)     # (the recharge starts with the first one spent)
			charges[a.id] = n - 1
		else:
			cooldowns[a.id] = t + cooldown_of(a)
			if a.id in SHOCKS:
				# (one cooldown for all three: the used one's, long or short)
				_shock_len = cooldown_of(a)
				for id: String in SHOCKS:
					cooldowns[id] = t + _shock_len
			if a.id in WARDS:
				for id: String in WARDS:
					cooldowns[id] = t + cooldown_of(a)
	# The global cooldown follows instant abilities only: a spell with a cast time is free to
	# chain into the next one the moment it goes off (its cast already took longer).
	if not a.id in OFF_GCD and cast_time(a) <= 0.0:
		if t + gcd_of(a) > gcd_until:
			gcd_until = t + gcd_of(a)
			gcd_len = gcd_of(a)


## Dark Domain (priest passive, level 14): in Shadow Form every enemy coming within
## DOMAIN_RADIUS m that is in combat with him gets Mind Pain (free; again each time it comes
## back in, or when one inside joins the fight); Mind Pain running out on an enemy still fighting
## him comes back on it, and every kill makes Mind Blast ready again. Enemies not fighting him
## are left alone (it pulls none), and so are those under his Mind Control. Every enemy inside it
## (fighting him or not) takes 15% more damage (DOMAIN_TAKEN).
const DOMAIN_RADIUS := 15.0
const DOMAIN_TAKEN := 1.15            ## enemies inside it take 15% more damage
var _domain_in := {}                  ## the enemies inside it last frame (instance ids)


func _dark_domain() -> bool:
	return has_passive("Dark Domain") and stats.has_buff("shadowform") and not stats.dead


func _domain_process() -> void:
	if not _dark_domain():
		_domain_in.clear()
		return
	var now_in := {}
	for e: Enemy in World.enemies:
		if not is_instance_valid(e) or e.stats.dead or not e.visible or e.controller != null:
			continue
		if e.global_position.distance_to(global_position) > DOMAIN_RADIUS:
			continue
		# Every enemy inside takes DOMAIN_TAKEN more damage from everything (a short debuff, kept
		# up while it stays inside).
		e.stats.add_buff("dark_domain", 0.5, {"dmg_taken": DOMAIN_TAKEN})
		if e.state != Enemy.State.CHASE:
			continue                       # (only those fighting him: none pulled walking by)
		var id := e.get_instance_id()
		now_in[id] = true
		if not _domain_in.has(id):
			mind_pain(e)
			SpellFx.impact(e.aim_point(), "Dark", 0.5)
	_domain_in = now_in


## Dark Domain: Mind Pain ran out on `e` (Enemy._on_dot_ended): on it again, for free.
func mind_pain_ended(e: Enemy) -> void:
	if not has_passive("Dark Domain") or stats.dead or not is_instance_valid(e) or not e.visible \
			or e.controller != null or e.is_sheep() or e.state != Enemy.State.CHASE:
		return
	mind_pain(e)


const MIND_BLAST_STUN := 2.0          ## s Mind Blast stuns its target
const MIND_BLAST_SPREAD := 5.0         ## m: Mass Psychosis spreads Mind Blast to enemies this near its target


## `what`: the ability it comes from, whose icon the enemy shows (Combatant.auras).
func _stun(e: Enemy, seconds: float, what := "Stunned") -> void:
	e.stats.stun(seconds, what)            # (diminishing returns on bosses: Combatant.diminish)


func _execute(a: Dictionary) -> void:
	if a.id in COMBO_GEN:
		combo = mini(COMBO_MAX, combo + 1)
		_combo_t = Combatant.now()
	match a.id:
		"heavy_strike":
			_melee_hit(float(a.power), "strike", 1.0)
		"overwhelm":
			overwhelm_until = 0.0
			_melee_hit(float(a.power), "attack2", 1.0, true, 1.0)       # can't be dodged, always a critical hit
		"victory_rush":
			# Victory Rush: a blow, and 5% of max health back (usable again after the next kill).
			victory_ready = false
			_melee_hit(float(a.power), "attack2", 1.0)
			var back := roundi(stats.max_hp * float(a.heal_pct))
			stats.heal(back)
			World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % back, Color(0.4, 1, 0.4), 44, self)
		"battle_horn":
			# Battle Horn: a blast on the war horn, 20 rage (no damage bonus any more); for a few
			# seconds enemies hear it from half again as far (Enemy._aggro_radius).
			stats.rage = minf(100.0, stats.rage + float(a.gain))
			horn_until = Combatant.now() + HORN_TIME
			Audio.sfx("battle_cry")
		"thunder_clap":
			model.anim.play_shot("strike")
			Audio.sfx("thunder_clap", 4.0)
			for e in World.enemies:
				if not e.stats.dead and e.global_position.distance_to(global_position) < 8.0 and in_sight(global_position, e):
					var r := stats.roll_damage(e.stats, float(a.power))
					e.stats.take_damage(r.amount, r.crit, stats)
					e.stats.add_buff("thunder_clap", 10.0, {"attack_speed": 0.8})
					Audio.hit(weapon_sound(), r.crit, -12.0, e.surface())     # (under the clap)
					e.engage()
		"charge":
			_charge_target = target
			_charge_until = Combatant.now() + 1.2
			if not stats.in_combat():
				# Opening a fight only: with Juggernaut, charging back and forth would farm rage.
				stats.rage = minf(100.0, stats.rage + float(a.gain))
			auto_attacking = true
		"whirlwind":
			whirling = true
			_whirl_started = Combatant.now()
			_whirl_tick = 0.0
			_whirl_hit()
		"rend":
			model.anim.play_shot("attack1")
			target.stats.add_dot("rend", 30.0, 0.05, stats)
			Audio.sfx("rend", -3.0)
			target.engage()
		"hamstring":
			# Hamstring (warrior, level 6): a cut at the legs, the target 60% slower for 15 s.
			model.anim.play_shot("attack2")
			target.stats.slow(HAMSTRING_TIME, 1.0 - HAMSTRING_SLOW, "Hamstring")
			Audio.sfx("hamstring", -3.0)
			target.engage()
		"fire_bolt", "fireball", "ice_bolt", "smite", "hex_bolt", "shadow_bolt", "storm_bolt", "thorn_lash", "moonbeam", "exorcism", "absolution":
			_bolt(a)
			if a.id == "storm_bolt":
				_overload(target, OVERLOAD_CAST)
		"steady_shot", "venom_arrow", "aimed_shot":
			_arrow(target, float(a.power), String(a.element), a.id)     # (Aimed Shot: twice Steady Shot's power, cast 2 s)
		"tame_beast":
			_tame(target)
		"pet_attack":
			pet.attack_order(target)
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("magic", -10.0, 1.3)
		"call_beast":
			_pet_out(_pet_spot(), pet_hp)
			Audio.sfx("magic", -6.0, 0.8)
		"dismiss_beast":
			if not is_instance_valid(pet) or pet_state != "out":
				return                       # (it fell during the cast)
			pet_hp = float(pet.stats.hp) / float(maxi(1, pet.stats.max_hp))
			SpellFx.puff(pet.global_position + Vector3(0, 0.5, 0), Color(0.75, 0.7, 0.6))
			_pet_remove()
			pet_state = "dismissed"
			message.emit("You dismiss your %s." % _pet_name())
		"abandon_beast":
			if is_instance_valid(pet):
				SpellFx.puff(pet.global_position + Vector3(0, 0.5, 0), Color(0.75, 0.7, 0.6))
			message.emit("You abandon your %s. It is wild again." % _pet_name())
			_pet_remove()
			pet_kind = ""
			pet_state = ""
		"revive_beast":
			if is_instance_valid(pet):
				pet.revive_pet(_pet_spot(), PET_REVIVE_HP)
				pet_state = "out"
			else:
				_pet_out(_pet_spot(), PET_REVIVE_HP)
			SpellFx.impact(pet.aim_point(), "Holy", 0.8)
			Audio.sfx("heal")
			message.emit("Your %s is back on its feet." % _pet_name())
		"bear_trap":
			# Bear Trap (level 4): steel jaws set at his feet; the first enemy to step in is
			# rooted for BEAR_TRAP_TIME s and bleeds the while (BearTrap). One at a time.
			if is_instance_valid(_bear_trap):
				_bear_trap.queue_free()
			_bear_trap = BearTrap.place(self, global_position, float(a.power) * (SURVIVAL_TRAP if has_passive("Survivalist") else 1.0))
			model.anim.play_shot("strike")
			Audio.sfx("chest", -8.0, 1.4)
		"mark_prey":
			model.anim.play_shot(CastClips.shot_of(a.id))
			target.stats.add_buff("mark_prey", 30.0, {"defense": 0.75})
			target.engage()
		"raptor_strike":
			# Raptor Strike (level 2): the main hand's blow, RAPTOR_DAMAGE times a swing, more
			# likely to crit and harder when it does; the target rooted RAPTOR_ROOT s.
			_melee_hit(Rules.swing_power(stats.swing_time), "strike", RAPTOR_DAMAGE, false, RAPTOR_CRIT, "Physical", _raptor_root, RAPTOR_CRIT_DMG)
			Audio.sfx("raptor_strike", -3.0, randf_range(0.96, 1.04))
		"mongoose_bite":
			# Mongoose Bite (level 4): both hands strike at once (the off hand's with its own
			# Damage), then the melee swings are MONGOOSE_HASTE times as fast for MONGOOSE_TIME s.
			_melee_hit(Rules.swing_power(stats.swing_time), "strike", 1.0)
			Audio.sfx("mongoose_bite", -3.0, randf_range(0.96, 1.04))
			if _dual_wield():
				var off_mult := Rules.weapon_mult(_off_damage) / maxf(stats.weapon_mult, 0.01)
				get_tree().create_timer(0.15, false).timeout.connect(func():
					if target and not target.stats.dead and not stats.dead:
						_melee_hit(Rules.swing_power(stats.swing_time) * OFFHAND, "offhand", off_mult))
			stats.add_buff("mongoose_bite", MONGOOSE_TIME, {})
		"stormstrike":
			# Stormstrike (shaman): a swing with each hand at once (the off hand's with its own
			# Damage), lightning flashing where they land.
			_melee_hit(Rules.swing_power(stats.swing_time), "strike", 1.0, false, 0.0, "Physical", _storm_spark)
			# (the thunder as the blow comes down, not as the arm goes up)
			get_tree().create_timer(CharAnimator.impact("strike"), false).timeout.connect(
				Audio.sfx.bind("stormstrike", 1.0, randf_range(0.94, 1.06)))
			if _dual_wield():
				var so_mult := Rules.weapon_mult(_off_damage) / maxf(stats.weapon_mult, 0.01)
				get_tree().create_timer(0.15, false).timeout.connect(func():
					if target and not target.stats.dead and not stats.dead:
						_melee_hit(Rules.swing_power(stats.swing_time) * OFFHAND, "offhand", so_mult, false, 0.0, "Physical", _storm_spark))
		"water_shield":
			_raise_shield("water_shield", {"spell": WATER_SPELL})
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("water", -4.0)
		"lightning_shield":
			_raise_shield("lightning_shield", {})
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("arcane_zap", -4.0, 0.8)
		"windfury_weapon":
			_enchant_weapons(a.id)
			model.anim.play_shot(CastClips.shot_of(a.id))
			WhirlFx.gust(self, true)
			Audio.sfx("whirl_gust", -3.0)
		"flametongue_weapon":
			_enchant_weapons(a.id)
			model.anim.play_shot(CastClips.shot_of(a.id))
			SpellFx.impact(_weapon_tip(), "Fire", 0.8)
			Audio.sfx("fire_crackle1", -2.0)
		"multishot":
			# Multishot (level 3): three arrows at once, at the target and the two enemies nearest
			# it (within MULTISHOT_REACH of it, in range and sight of the hunter).
			_arrow(target, float(a.power), "Physical", "multishot")
			var others: Array = []
			for e: Enemy in World.enemies:
				if e == target or e.stats.dead or not e.visible or e.controller != null or e.is_sheep():
					continue
				var d := e.global_position.distance_to(target.global_position)
				if d < MULTISHOT_REACH and global_position.distance_to(e.global_position) <= ability_range(a) \
						and in_sight(global_position, e) and (e.state == Enemy.State.CHASE or e.data.behavior != "defensive"):
					others.append([d, e])
			others.sort_custom(func(x, y): return x[0] < y[0])
			for k in mini(others.size(), MULTISHOT_TARGETS - 1):
				_arrow(others[k][1], float(a.power), "Physical", "multishot")
		"healing_wave":
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.heal(roundi(stats.max_hp * float(a.heal)))
			World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % roundi(stats.max_hp * float(a.heal)), Color(0.4, 1, 0.4), 44, self)
			Audio.sfx("heal")
		"flame_shock", "stone_shock", "frost_shock":
			model.anim.play_shot(CastClips.shot_of(a.id))
			_elemental_hit(target, float(a.power), String(a.element), "shock")
			_overload(target, OVERLOAD_SHOCK)
			match a.id:
				"flame_shock":
					# (a hit of its own power "burn", rolled now and dealt over SHOCK_BURN_TICKS ticks)
					var burn := int(stats.roll_spell(target.stats, float(a.burn), "Fire").amount)
					target.stats.add_dot_amount("burn", SHOCK_BURN_TICKS, roundi(float(burn) / SHOCK_BURN_TICKS), stats)
					target.stats.dots.burn.shock = true         # (not an enchantment's: a kill by it counts as the shock's)
				"stone_shock":
					target.interrupt(4.0, "Stone Shock")
				"frost_shock":
					target.stats.slow(8.0, 0.4, "Frost Shock")     # (60% slower)
			Audio.sfx("magic", -4.0)
			target.engage()
		"chain_lightning":
			model.anim.play_shot(CastClips.shot_of(a.id))
			_chain_lightning(target, _weapon_tip())
			_overload(target, OVERLOAD_CAST)
		"rejuvenate":
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.add_dot("rejuvenate", 24.0, 0.04, stats, true)
			Audio.sfx("heal", -4.0)
		"insect_swarm":
			model.anim.play_shot(CastClips.shot_of(a.id))
			target.stats.add_dot("insect_swarm", 24.0, 0.04, stats)
			target.stats.add_buff("insect_swarm", 24.0, {"attack": 0.75})
			target.engage()
		"grasping_roots":
			model.anim.play_shot(CastClips.shot_of(a.id))
			_spell_hit(target, float(a.power), "Nature")
			target.stats.root(6.0, "Grasping Roots")
			SpellFx.bind_feet(target, 6.0, "roots", target.foot_size())
			target.engage()
		"bear_form":
			_set_bear(not bear)
		"mend", "flash_of_light", "holy_light":
			model.anim.play_shot(CastClips.shot_of(a.id))
			# Mend heals a set amount (its heal_power, grown with Magic); Flash of Light and Holy Light a share of max health.
			var healed := stats.scaled(float(a.heal_power)) if a.has("heal_power") else roundi(stats.max_hp * float(a.heal))
			stats.heal(healed)
			World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % healed, Color(0.4, 1, 0.4), 44, self)
			Audio.sfx("heal")
		"holy_burst":
			model.anim.play_shot(CastClips.shot_of(a.id))
			_ring_effect(Color(1, 0.95, 0.6), 8.0)
			Audio.sfx("magic")
			for e in World.enemies:
				if not e.stats.dead and e.global_position.distance_to(global_position) < 8.0 and in_sight(global_position, e):
					_spell_hit(e, float(a.power), "Holy")
					e.engage()
		"ward_of_darkness":
			# Ward of Darkness (priest, level 12): as much as Ward of Light; while it holds he takes 10% less, and
			# all it soaks goes back as Dark damage (Combatant.take_damage). It ends with Shadow Form.
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.absorb = stats.scaled(float(a.heal_power))
			stats.absorb_reflect = 1.0
			stats.add_buff("ward_of_darkness", SHADOWFORM_TIME, {"dmg_taken": 1.0 - DARK_WARD_GUARD})
			SpellFx.DarkWard.start(self, stats)
			Audio.sfx("ward_of_darkness")
		"ward_of_light":
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.absorb = stats.scaled(float(a.heal_power))
			stats.absorb_reflect = 0.25 if has_passive("Reflective Shield") else 0.0
			SpellFx.WardBubble.start(self, stats)
			Audio.sfx("magic")
		"renewal":
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.add_dot_amount("renewal", 8, stats.scaled(float(a.heal_power)), stats, false, true)
			Audio.sfx("heal", -4.0)
		"aspect_cheetah":
			# Aspect of the Cheetah (hunter, level 6): until pressed again (or death), +40%
			# movement speed and sprinting at a tenth of the stamina; but every direct hit
			# dazes him (_on_damaged). Its big icon at the top of the screen (Hud).
			stats.add_buff("aspect_cheetah", SHADOWFORM_TIME, {"speed": CHEETAH_SPEED})
			Audio.sfx("magic", -6.0, 1.3)
		"shadowform":
			# Shadow Form (priest, level 6): until pressed again (or death), Dark damage +10%,
			# damage taken -15%, and 25% of the Dark damage dealt heals him (_shadow_heal). The
			# light leaves him: his Ward of Light and Renewal end (the bubble fades).
			shadowform_on()
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("magic", -4.0, 0.6)
		"mind_blast":
			# Mind Blast: no missile, a blast of dark power in the target's head (dark rays).
			model.anim.play_shot(CastClips.shot_of(a.id))
			SpellFx.light_rays(target.aim_point(), target.foot_size(), SpellFx.SHADOW)
			SpellFx.MindBurst.at(target.head_point(), target.foot_size())
			var around: Array[Enemy] = []
			if has_passive("Mass Psychosis"):
				# Mass Psychosis: the blast also strikes every enemy within MIND_BLAST_SPREAD m of the
				# target (those under his Mind Control spared).
				for o: Enemy in World.enemies:
					if o != target and is_instance_valid(o) and not o.stats.dead and o.visible and o.controller == null \
							and o.global_position.distance_to(target.global_position) - float(o.data.get("radius", 0.5)) <= MIND_BLAST_SPREAD:   # (to its edge)
						around.append(o)
			_spell_hit(target, float(a.power), "Dark", true, SPELL_DAMAGE.mind_blast, false)
			if not target.stats.dead:
				_stun(target, MIND_BLAST_STUN, "Mind Blast")       # (reeling from it)
			for o in around:
				SpellFx.MindBurst.at(o.head_point(), o.foot_size() * 0.8)
				_spell_hit(o, float(a.power), "Dark", true, SPELL_DAMAGE.mind_blast, false)
				if not o.stats.dead:
					_stun(o, MIND_BLAST_STUN, "Mind Blast")
				o.engage()
			if World.diag_flag("--mind-log"):
				print("MINDBLAST %s, %d more hit: %s; domain debuff on %d" % [target.kind, around.size(), around.map(func(o): return "%s %d/%d" % [o.kind, o.stats.hp, o.stats.max_hp]),
					World.enemies.filter(func(o): return is_instance_valid(o) and o.stats.has_buff("dark_domain")).size()])   # test
			Audio.sfx("mind_blast", -2.0)
			target.engage()
		"suffering":
			# Suffering (priest, level 10): no missile, it strikes at once, twice as hard below
			# SUFFERING_BELOW of the target's health; darkness closes over it. Any kill: ready again (on_kill).
			model.anim.play_shot(CastClips.shot_of(a.id))
			SpellFx.Suffering.on(target)
			Audio.sfx("suffering", 0.0)
			_spell_hit(target, float(a.power), "Dark", true, 2.0 if target.stats.hp < target.stats.max_hp * SUFFERING_BELOW else 1.0, false)
			target.engage()
		"mind_pain":
			model.anim.play_shot(CastClips.shot_of(a.id))
			# A set amount a tick: rolled once from its power (Magic, the target's Resistance).
			mind_pain(target)
			_mind_rot(target)
			Audio.sfx("magic", -4.0)
			target.engage()
		"wither", "siphon_life":
			model.anim.play_shot(CastClips.shot_of(a.id))
			warlock_dot(target, a.id)
			Audio.sfx("magic", -4.0)
		"hellfire_rain":
			# Meteors fall into the circle shown while casting; whoever stands in it when the
			# first ones land burns.
			model.anim.play_shot(CastClips.shot_of(a.id))
			_hellfire_at(_area.global_position if _area else target.global_position, a)
		"eye_of_kilrog":
			model.anim.play_shot(CastClips.shot_of(a.id))
			end_eye()
			eye = KilrogEye.summon(self)
			cam_yaw = 0.0
			autorun = false
			auto_forward = false
			message.emit("Eye of Kilrog: you see through it. Esc to return.")
		"life_tap":
			# Life Tap: 10% of max health turned into as much mana.
			var cost := _life_tap_cost()
			stats.hp = maxi(1, stats.hp - cost)
			stats.mana = minf(stats.max_mana, stats.mana + cost)
			model.anim.play_shot(CastClips.shot_of(a.id))
			World.float_text(global_position + Vector3(0, 2.0, 0), "-%d" % cost, Color(1, 0.3, 0.25), 40, self)
			World.float_text(global_position + Vector3(0, 2.5, 0), "+%d mana" % cost, Color(0.45, 0.6, 1.0), 40, self)
			Audio.sfx("dark", -6.0)
		"curse_of_weakness", "curse_of_exhaustion":
			model.anim.play_shot(CastClips.shot_of(a.id))
			_curse(target.stats, a.id)
			target.engage()
		"fear":
			# Fear (like WoW's): the target runs about in panic for FEAR_TIME s, no attacks.
			model.anim.play_shot(CastClips.shot_of(a.id))
			target.fear(FEAR_TIME)
			Audio.sfx("magic", -4.0)
		"righteous_strike":
			_melee_hit(float(a.power), "strike", 1.0)
		"judgment_hammer":
			var land := _stun.bind(6.0, "Judgment Hammer")
			var stun := func(foe_: Enemy):
				Audio.sfx("judgment_hammer", -1.0)
				land.call(foe_)
			# Always a hammer of light thrown, up close too; the blow falls where it lands.
			var foe := target
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("judgment_throw", -4.0)
			stats.mark_combat()
			foe.engage()
			Projectile.hammer(global_position + Vector3(0, 1.5, 0) - global_transform.basis.z * 0.6, foe, func():
				if not foe.stats.dead and not stats.dead and not _smoke_miss(foe):
					_melee_land(foe, float(a.power), "attack2", 1.0, true, 0.0, "Holy", stun, 1.0, true)      # (it can't be dodged)
				if is_instance_valid(foe) and not foe.stats.dead and not stats.dead:
					_hammer_weight(foe))
		"holy_seal":
			_raise_seal("holy_seal")
			model.anim.play_shot("vow")
			SpellFx.SealCast.start(self, "holy_seal")
			Audio.sfx("seal_holy", -3.0)
		"seal_of_wisdom":
			_raise_seal("seal_of_wisdom")
			model.anim.play_shot("vow")
			SpellFx.SealCast.start(self, "seal_of_wisdom")
			Audio.sfx("seal_wisdom", -3.0)
		"devotion", "retribution_aura", "vigor_aura":
			aura = a.id
			_keep_aura()
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("stat_up")
			Audio.sfx("stat_up")
		"consecration":
			model.anim.play_shot("seal")
			Consecration.cast(self, float(a.power))
			Audio.sfx("consecration", -2.0)
		"holy_shield":
			stats.add_buff("holy_shield", HOLY_SHIELD_TIME, {})
			model.anim.play_shot(CastClips.shot_of(a.id))
			SpellFx.ShieldGlow.keep(self, stats)
			Audio.sfx("holy_shield", -4.0)
		"holy_wrath":
			stats.add_buff("holy_wrath", WRATH_TIME, {"damage": WRATH_DAMAGE})
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("holy_wrath", -1.0)
			LightWings.start(self)
		"divine_shield":
			# Out of every hold, every debuff gone.
			stats.clear_debuffs()
			stats.immune_until = Combatant.now() + DIVINE_SHIELD_TIME
			stats.warded_until = stats.immune_until
			model.anim.play_shot("seal")
			SpellFx.WardBubble.start_divine(self, stats)
			Audio.sfx("holy_shield", -3.0, 0.8)
			Audio.sfx("seal_holy", -5.0)
		"eviscerate":
			# Eviscerate: power_per_cp for every combo point, all of them spent.
			var cp := combo
			combo = 0
			_melee_hit(float(a.power_per_cp) * cp, "strike", 1.0)
		"rupture":
			# Rupture: a finisher that bleeds: Eviscerate's hit with the same points (power_per_cp
			# 27), rolled now, RUPTURE_MULT times over, dealt over RUPTURE_TICKS ticks.
			var cp := combo
			combo = 0
			model.anim.play_shot("strike")
			_break_stealth()
			stats.mark_combat()
			var r := stats.roll_damage(target.stats, float(a.power_per_cp) * cp, false)
			target.stats.add_dot_amount("rupture", RUPTURE_TICKS, ceili(float(r.amount) * RUPTURE_MULT / RUPTURE_TICKS), stats)
			target.engage()
			World.float_text(global_position + Vector3(0, 2.2, 0), "Rupture (%d)" % cp, Color(0.9, 0.2, 0.15), 34, self)
		"sap":
			# Sap: from stealth, the target out for SAP_TIME s without noticing the rogue
			# (still hidden); any damage wakes it.
			model.anim.play_shot("attack1")
			target.sap(SAP_TIME)
			Audio.hit("club", false, -10.0, target.surface())
		"gouge":
			# Gouge: the target is out of the fight GOUGE_TIME s (any damage wakes it), and the
			# hero stops swinging at it.
			model.anim.play_shot("attack1")
			_opener = false
			_break_stealth()
			target.gouge(GOUGE_TIME)
			auto_attacking = false
			Audio.hit("dagger", false, -6.0, target.surface())
		"quick_stab":
			_melee_hit(float(a.power), "attack1", 1.0, false, 0.25)
		"ambush":
			# Ambush: from stealth only, a heavy blow that always crits (the opener's +50% too).
			_melee_hit(float(a.power), "strike", 1.0, true, 1.0)
		"gut_slash":
			_melee_hit(float(a.power), "strike", 1.0)
		"poisoned_blade":
			_melee_hit(float(a.power), "attack2", 1.0, false, 0.0, "Physical", func(e: Enemy):
				_poison_blade(e)
				e.stats.slow(15.0, 0.5, "Crippled"))
		"cheap_shot":
			_melee_hit(float(a.power), "attack1", 1.0, true, 0.0, "Physical", _stun.bind(3.0, "Cheap Shot"))      # can't be dodged
		"knife_throw":
			model.anim.play_shot(CastClips.shot_of(a.id))
			var e := target
			var opening := _from_stealth()
			_opener = false
			Projectile.knife(global_position + Vector3(0, 1.4, 0) - global_transform.basis.z * 0.5, e, func():
				if e.stats.dead or _smoke_miss(e):
					return
				if opening:
					stats.crit_chance += 1.0           # out of stealth: always a critical hit
				var r := stats.roll_damage(e.stats, float(a.power), false, 1.5 if opening else 1.0)
				if opening:
					stats.crit_chance -= 1.0
				e.stats.take_damage(r.amount, r.crit, stats)
				Audio.hit("dagger", r.crit, 0.0, e.surface())
				e.engage())
		"stealth":
			_set_stealth(not stealthed)
		"evasion":
			# Evasion: EVASION of the melee blows dodged for 15 s (Enemy._hit_player).
			stats.add_buff("evasion", 15.0, {})
			SpellFx.impact(global_position + Vector3(0, 1.0, 0), "Physical", 0.8)
			Audio.sfx("miss", -4.0, 0.8)
		"smoke_screen":
			# Smoke Screen: a cloud round him for 8 s; no ranged attack or spell crosses its edge
			# (World.smoke_blocks), in or out.
			var g := Vector3(global_position.x, World.height_at(global_position.x, global_position.z) + 1.0, global_position.z)
			World.add_smoke(g, SMOKE_R, 8.0)
			Audio.sfx("magic", -8.0, 0.6)
		"vanish":
			# Into the shadows mid-fight: every debuff gone, the enemies lose him (they go back
			# where they came from), the fight over, and he is in stealth.
			stats.clear_debuffs()
			for e in World.enemies:
				if is_instance_valid(e) and not e.stats.dead and e.state == Enemy.State.CHASE:
					e.lose_hero()
			stats.last_combat = -100.0
			_set_stealth(true)
			SpellFx.impact(global_position + Vector3(0, 1.0, 0), "Dark", 1.2)
			Audio.sfx("magic", -6.0)
		"frost_ring":
			model.anim.play_shot(CastClips.shot_of(a.id))
			SpellFx.frost_nova(Vector3(global_position.x, World.height_at(global_position.x, global_position.z), global_position.z), 8.0)
			Audio.sfx("water")
			for e in World.enemies:
				if not e.stats.dead and e.global_position.distance_to(global_position) < 8.0 and in_sight(global_position, e):
					_spell_hit(e, float(a.power), "Ice", false)
					e.stats.root(8.0, "Frost Ring")
					SpellFx.bind_feet(e, 8.0, "ice", e.foot_size())
					e.engage()
		"mind_control":
			# Mind Control (priest, level 7): the target fights for him until the fight ends
			# (Enemy.mind_control; let go in _mc_process). Several at once, one a cast.
			model.anim.play_shot(CastClips.shot_of(a.id))
			auto_attacking = false
			target.mind_control(self)
			controlled.append(target)
			set_target(null)
			stats.mark_combat()
			Audio.sfx("magic")
		"dark_command":
			# Dark Command (priest, level 20): the target fights its own for a while (Enemy.dark_command).
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.mark_combat()
			Audio.sfx("magic")
			target.dark_command(self, target.command_foe())
		"counterspell":
			# Counterspell (mage, level 18): the spell it is casting broken off, its school locked.
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.mark_combat()
			Audio.sfx("counterspell", -2.0)
			SpellFx.Counterspell.on(target)
			target.interrupt(COUNTER_TIME, "Counterspell")
			target.engage()
		"polymorph":
			model.anim.play_shot(CastClips.shot_of(a.id))
			# One sheep at a time: a new Polymorph turns the last one back.
			if is_instance_valid(_sheeped) and _sheeped != target and _sheeped.is_sheep():
				_sheeped.end_polymorph()
			target.polymorph(POLYMORPH_TIME)
			_sheeped = target
			Audio.sfx("magic")
		"town_teleport":
			_town_teleport("Arcane")
		"ancestral_recall":
			_town_teleport("Air")
		"bloodlust":
			stats.add_buff("bloodlust", BLOODLUST_TIME, {"attack_speed": BLOODLUST_SWING, "cast_speed": BLOODLUST_CAST})
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("battle_cry", -3.0, 0.8)
			SpellFx.Bloodlust.start(self, stats)
		"arcane_power":
			# +30% damage for ARCANE_POWER s (a running one, lengthened by kills, isn't cut short).
			var left := ARCANE_POWER
			if stats.buffs.has("arcane_power"):
				left = maxf(left, float(stats.buffs.arcane_power.until) - Combatant.now())
			stats.add_buff("arcane_power", left, {"damage": 1.3})
			model.anim.play_shot(CastClips.shot_of(a.id))
			Audio.sfx("arcane_power", -2.0)
			SpellFx.ArcanePower.start(self, stats)
		"mana_shield":
			model.anim.play_shot(CastClips.shot_of(a.id))
			stats.add_buff("mana_shield", Combatant.MANA_SHIELD_TIME, {})
			SpellFx.WardBubble.start_mana(self, stats)
			Audio.sfx("magic")
		"ignite":
			model.anim.play_shot(CastClips.shot_of(a.id))
			target.stats.add_dot("ignite", 24.0, 0.05, stats)
			Audio.sfx("fireball", -4.0)
			target.engage()
		"blastwave":
			model.anim.play_shot(CastClips.shot_of(a.id))
			SpellFx.explosion(Vector3(global_position.x, World.height_at(global_position.x, global_position.z) + 0.5, global_position.z))
			if OS.get_cmdline_user_args().has("--dmg-log"):
				var near := World.enemies.filter(func(x): return not x.stats.dead).map(func(x): return snappedf(x.global_position.distance_to(global_position), 0.1))
				near.sort()
				print("BLASTWAVE nearest %s" % [near.slice(0, 3)])      # test
			Audio.sfx("fireball")
			for e in World.enemies:
				if not e.stats.dead and e.global_position.distance_to(global_position) < BLASTWAVE_RADIUS + float(e.data.radius) and in_sight(global_position, e):
					_spell_hit(e, float(a.power), "Fire", false)
					if not e.stats.dead:
						e.stats.slow(3.0, 0.3, "Blastwave")          # the blast: 70% slower for 3 s
					e.engage()
		"blink":
			var to := _blink_to(-global_transform.basis.z, 15.0)
			global_position = to + Vector3(0, 0.3, 0)
			if OS.get_cmdline_user_args().has("--dungeon"):
				var lt := World.dungeon.to_local(to) if World.dungeon else to
				print("BLINK %.1f m, %.2f m from the rock" % [Vector2(to.x - _blink_from.x, to.z - _blink_from.z).length(), -World.dungeon.sdf(Vector2(lt.x, lt.z)) if World.dungeon else 0.0])      # test
			# Out of every hold: stuns (Mesmerize, Frozen Solid...), roots and slows.
			stats.stun_until = 0.0
			stats.root_until = 0.0
			stats.slow_until = 0.0
			Audio.sfx("magic", 0.0, 1.6)
	if target and (cls in ["warrior", "rogue", "paladin", "hunter"] or bear) and not a.get("self", false) and not (a.id in ["battle_horn", "stealth"] or a.id in NO_AUTO):
		auto_attacking = true


## Where Blink lands: up to `reach` m along `fwd`, walked in half-metre steps, the last clear
## one (it went through the lair's rock and walls). A step is clear with nothing solid between
## the hero and it at chest height (walls, rocks, buildings, trees, the ground of a hill, the
## zone's border; in a dungeon its rock), room to stand there, and no sheer climb from the step
## before (a cliff); the first that isn't ends it, a body's width short of it.
var _blink_from := Vector3.ZERO


func _blink_to(fwd: Vector3, reach: float) -> Vector3:
	fwd.y = 0.0
	fwd = fwd.normalized()
	var start := global_position
	_blink_from = start
	var eye := start + Vector3(0, 1.0, 0)
	var best := Vector3(start.x, World.height_at(start.x, start.z), start.z)
	var prev_h := best.y
	var dg := World.dungeon
	var space := get_world_3d().direct_space_state
	var steps := int(reach / 0.5)
	for k in range(1, steps + 1):
		var p := start + fwd * (0.5 * k)
		var h := World.height_at(p.x, p.z)
		if dg == null and World.zones:
			# (over water: at its surface, not down on the bed of a deep river behind its bank)
			var wl: float = World.zones.water_level(p.x, p.z)
			if not is_nan(wl):
				h = maxf(h, wl - SWIM_DEPTH)
		if h - prev_h > 0.9:
			break                                   # a cliff (more than 0.9 m up in half a metre)
		var chest := Vector3(p.x, h + 1.0, p.z)
		if dg:
			var l := dg.to_local(chest)
			if dg.sdf(Vector2(l.x, l.z)) > -0.45 or not dg.open_between(eye, chest):
				break
		else:
			var q := PhysicsRayQueryParameters3D.create(eye, chest + fwd * 0.4, 1 | Terrain.BORDER_LAYER, [get_rid()])
			if not space.intersect_ray(q).is_empty():
				break
		best = Vector3(p.x, h, p.z)
		prev_h = h
	return best


## Exorcism (paladin, level 7): a golden column comes down on the target and bursts out of it.
func _exorcise(e: Enemy) -> void:
	var a := ability_by_id("exorcism")
	SpellFx.beam(e.global_position, "Holy", Color(1.0, 0.8, 0.35))
	SpellFx.light_rays(e.aim_point(), e.foot_size())
	Audio.sfx("holy_hit", -4.0)
	var hp0 := e.stats.hp
	_spell_hit(e, float(a.power), a.element)
	_crusade(hp0 - e.stats.hp)
	e.engage()


## Absolution (paladin, level 10): only on a target below ABSOLUTION_BELOW of its health: golden light
## closes round the target for a second (cast by him: a flare in his hand as well).
func _absolve(e: Enemy) -> void:
	var a := ability_by_id("absolution")
	SpellFx.Engulf.on(e)
	Audio.sfx("holy_shield", -6.0, 1.15)
	Audio.sfx("holy_hit", -3.0, 0.8)
	var hp0 := e.stats.hp
	_spell_hit(e, float(a.power), a.element)
	_crusade(hp0 - e.stats.hp)
	if not e.stats.dead:
		e.stats.add_buff("absolution", ABSOLUTION_TIME, ABSOLUTION_MARK)
	else:
		RisingSoul.of(e)                  # (killed: its soul rises from the body)
	e.engage()


## Judgment Hammer's weight on top of its light: HAMMER_WEIGHT of an auto-attack, Physical (its own
## number; it can't be dodged either).
const HAMMER_WEIGHT := 0.5


func _hammer_weight(e: Enemy) -> void:
	var r := stats.roll_damage(e.stats, Rules.swing_power(stats.swing_time), false, HAMMER_WEIGHT)
	r.amount = roundi(r.amount * stats.buff_mult("melee"))
	if stats.has_buff("retribution_aura"):
		_retribution_hit(e, int(r.amount))
	e.stats.take_damage(r.amount, r.crit, stats)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("EXORCISM hammer's weight %d%s" % [r.amount, " crit" if r.crit else ""])      # test


## Holy Wrath: the Exorcism a Righteous Strike brings, a moment after the blow.
func _wrath_exorcism() -> void:
	get_tree().create_timer(EXTRA_DELAY, false).timeout.connect(func():
		if stats.dead:
			return
		var foe := _random_foe(WRATH_REACH)
		if foe == null:
			return
		_cast_enchant(foe)                    # (a spell cast at a target, as the one he casts himself)
		if not foe.stats.dead:
			_exorcise(foe)
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("WRATH exorcism at foe %d, %.1f m off" % [World.enemies.find(foe), foe.global_position.distance_to(global_position)]))      # test


## Fire Bolt / Ice Bolt: a projectile; Ice Bolt slows the target by 40% for 6 s.
func _bolt(a: Dictionary) -> void:
	var e: Enemy = casting.get("target", target) if not casting.is_empty() else target
	if e == null or e.stats.dead:
		return
	model.anim.play_shot(CastClips.shot_of(a.id))
	var ice: bool = a.element == "Ice"
	Audio.sfx("water" if ice else ("magic" if a.element in ["Holy", "Dark"] else "fireball"), -4.0)
	if a.id == "smite":
		# Smite: no missile, it strikes at once: golden rays burst out of the target.
		SpellFx.light_rays(e.aim_point(), e.foot_size())
		_spell_hit(e, float(a.power), a.element)
		e.engage()
		return
	if a.id == "absolution":
		SpellFx.hand_flare(model)
		_absolve(e)
		return
	if a.id == "exorcism":
		_exorcise(e)
		return
	if a.id == "moonbeam":
		# A column of moonlight comes down on the target.
		SpellFx.beam(e.global_position)
		_spell_hit(e, float(a.power), a.element)
		e.engage()
		return
	var from := global_position + Vector3(0, 1.5, 0) - global_transform.basis.z * 0.6
	Projectile.spell(from, e, String(a.element), func():
		if e.stats.dead:
			return
		if a.id == "storm_bolt":
			_elemental_hit(e, float(a.power), a.element, "cast")
		else:
			_spell_hit(e, float(a.power), a.element)
		if ice:
			e.stats.slow(6.0, 0.6, String(a.name))
			_frostbite(e)
		if a.id == "shadow_bolt" and not e.stats.dead:
			# Shadow Bolt: the target takes 20% more damage from everything for 12 s.
			e.stats.add_buff("shadow_vulnerability", 12.0, {"dmg_taken": 1.2})
			if has_passive("Soulreaper"):
				warlock_dot(e, "wither")          # (Soulreaper: Wither comes with it)
		if a.id == "fireball" and not e.stats.dead:
			# Fireball: sets the target alight (Ignite's burn).
			e.stats.add_dot("ignite", 24.0, 0.05, stats)
		e.engage(), 1.7 if a.id == "fireball" else 1.0)


## Smoke Screen between the hero and a target (one inside the cloud, the other outside): a
## shot or spell already on its way when the cloud came is lost ("Miss"); melee isn't hindered.
const SMOKE_HIDES := "The smoke hides the target"
const SMOKE_R := 5.0               ## m: Smoke Screen's cloud
const EVASION := 0.7               ## of the melee blows dodged under Evasion


func _smoke_miss(e: Enemy) -> bool:
	if World.smoke_blocks(global_position, e.global_position):
		World.float_text(World.text_point(e), "Miss", Color(0.8, 0.8, 0.8), 40, e)
		Audio.sfx("miss")
		return true
	return false


## `hit_sound` false: a spell with a sound of its own (Mind Blast) without the hit's or crit's
## (its bell rang over it).
func _spell_hit(e: Enemy, power: float, element: String, aimed := true, mult := 1.0, hit_sound := true) -> void:
	if aimed and _smoke_miss(e):
		return
	var focus := _elemental != "" and has_passive("Elemental Focus")
	var r := stats.roll_spell(e.stats, power, element, mult, (FOCUS_SHOCK if _elemental == "shock" else FOCUS_CAST) if focus else 0.0)
	var hp0 := e.stats.hp
	e.stats.take_damage(r.amount, r.crit, stats)
	stats.mark_combat()
	if focus and r.crit:
		var back := minf(stats.max_mana * FOCUS_MANA, stats.max_mana - stats.mana)
		stats.mana += back
		if back >= 1.0:
			World.float_text(global_position + Vector3(0, 2.4, 0), "+%d mana" % roundi(back), Color(0.45, 0.7, 1.0), 32, self)
	if element == "Dark":
		_shadow_heal(hp0 - maxi(e.stats.hp, 0))
		_mind_rot(e)
	if element == "Holy" and has_passive("Holy Fire") and not e.stats.dead:
		# Holy Fire (priest, level 5): half the hit again, burning over the next 6 s. Every hit a
		# burn of its own (as Deep Wounds): nothing of an earlier one is lost to a new cast.
		e.stats.add_wound(roundi(r.amount * HOLY_FIRE_SHARE), stats, "holy_fire", HOLY_FIRE_TICKS)
	if hit_sound:
		Audio.sfx("crit" if r.crit else "hit", -6.0)
	if element == "Fire" and has_passive("Firestarter") and not e.stats.dead and not e.stats.dots.has("ignite"):
		# Firestarter (mage, level 12): whatever a fire spell hits burns (Ignite's burn).
		e.stats.add_dot("ignite", 24.0, 0.05, stats)


## The shaman's elemental passives. Elemental Focus (9): more crit chance with his shocks
## (FOCUS_SHOCK) and cast spells (FOCUS_CAST, every Chain Lightning's hits too), each crit gives
## FOCUS_MANA of the max mana. Elemental Overload (14): a shock cast (OVERLOAD_SHOCK) or a spell
## with a cast time over 1 s (OVERLOAD_CAST) may bring a free Chain Lightning at its target; an enemy
## killed by one of them sends one from it to a random fighting enemy within OVERLOAD_REACH m
## (on_kill). A free one brings no further ones, by chance or by its kills. Any kill, however made, ends
## the shocks' cooldown.
const FOCUS_SHOCK := 0.15
const FOCUS_CAST := 0.25
const FOCUS_MANA := 0.1
const OVERLOAD_SHOCK := 0.1
const OVERLOAD_CAST := 0.3
const OVERLOAD_REACH := 10.0
const OVERLOAD_DELAY := 0.35         ## s after the spell, to be seen as one more
const CHAIN_REACH := 10.0            ## m from its target Chain Lightning jumps
const CHAIN_HITS := 3
var _elemental := ""                 ## the hit being dealt: "shock", "cast", "free" (an extra Chain Lightning) or ""
var overloads := 0                   ## extra Chain Lightnings (counted for the tests)


func _elemental_hit(e: Enemy, power: float, element: String, kind: String) -> void:
	_elemental = kind
	_spell_hit(e, power, element, kind != "free")
	_elemental = ""


## Chain Lightning from `from` at `e`, jumping on to the next ones. A `free` one jumps only to
## enemies already fighting (it comes unasked: it mustn't pull others in).
func _chain_lightning(e: Enemy, from: Vector3, free := false) -> void:
	var take := randi_range(1, 6)          # (soft: heard all the time; the takes evened out in loudness)
	Audio.sfx("chain_lightning%d" % take, [-6.0, -8.0, -9.0, -6.0, -4.0, -6.0][take - 1], randf_range(0.94, 1.06))
	var hit: Array[Enemy] = [e]
	for o in World.enemies:
		if hit.size() >= CHAIN_HITS:
			break
		if o != e and (_fighting(o) if free else not o.stats.dead) and o.global_position.distance_to(e.global_position) < CHAIN_REACH \
				and in_sight(e.global_position, o):
			hit.append(o)
	var at := hit.map(func(o): return o.aim_point())
	SpellFx.lightning_arc(from, at[0])
	for i in range(1, hit.size()):          # (seen and heard jumping on to each further one, apart enough to count them)
		get_tree().create_timer(0.25 * i, false).timeout.connect(func():
			SpellFx.lightning_arc(at[i - 1], at[i])
			Audio.sfx("chain_jump%d" % randi_range(1, 3), -16.0 - 1.0 * i, 0.94 + 0.07 * i + randf_range(-0.04, 0.04)))
	for o in hit:
		_elemental_hit(o, float(ability_by_id("chain_lightning").power), "Air", "free" if free else "cast")
		o.engage()


func _overload(e: Enemy, chance: float) -> void:
	if not has_passive("Elemental Overload") or randf() >= chance:
		return
	get_tree().create_timer(OVERLOAD_DELAY, false).timeout.connect(func():
		if not stats.dead and is_instance_valid(e) and not e.stats.dead:
			overloads += 1
			_chain_lightning(e, _weapon_tip(), true))


## A kill by a shock (Flame Shock's burn too) or a cast spell: Chain Lightning from the dead one.
func _overload_kill(e: Enemy) -> void:
	if not has_passive("Elemental Overload"):
		return
	var burned: bool = e.stats.ticking and e.stats.tick_dot == "burn" and e.stats.dots.get("burn", {}).get("shock", false)
	if not (_elemental in ["shock", "cast"] or burned):
		return
	var from := e.aim_point()
	var spot := e.global_position
	get_tree().create_timer(OVERLOAD_DELAY, false).timeout.connect(func():
		var foe := _random_foe(OVERLOAD_REACH, spot)
		if foe and not stats.dead:
			overloads += 1
			_chain_lightning(foe, from, true))


## Frostbite (mage, level 6): an Ice spell's slow roots the target in place for 3 s, 30% of the
## time.
func _frostbite(e: Enemy) -> void:
	if has_passive("Frostbite") and not e.stats.dead and randf() < 0.3:
		e.stats.root(3.0, "Frostbite", "random_root")
		SpellFx.bind_feet(e, 3.0, "ice", e.foot_size())


## The target's circle: a red ring, its outer edge at the picture's.
const RING_OUT := 0.85
const RING_IN := 0.75
## `glow`: for the decal's emission, which takes no heed of alpha: black round the ring.
static func _ring_texture(glow: bool) -> ImageTexture:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for y in 256:
		for x in 256:
			var d := Vector2(x - 127.5, y - 127.5).length() / 126.0
			var a := smoothstep(RING_IN / RING_OUT - 0.012, RING_IN / RING_OUT + 0.012, d) * (1.0 - smoothstep(0.976, 1.0, d))
			img.set_pixel(x, y, Color(a, 0.25 * a, 0.2 * a, 1.0) if glow else Color(1.0, 0.25, 0.2, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A flat ring flashing on the ground (Frost Ring).
func _ring_effect(color: Color, radius: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.85
	tm.outer_radius = radius
	mi.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat
	World.root.add_child(mi)
	mi.global_position = global_position + Vector3(0, 0.2, 0)
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE, 0.35)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(mi.queue_free)


## Turns the hero toward `p` (quickly but not in one snap); the camera follows as with a key turn.
func _face(p: Vector3) -> void:
	var d := p - global_position
	if Vector2(d.x, d.z).length() < 0.3:
		return
	var dt := get_physics_process_delta_time()
	rotation.y = lerp_angle(rotation.y, atan2(-d.x, -d.z), 1.0 - exp(-10.0 * dt))


## While casting: moving or jumping interrupts; at the end the spell goes off.
func _cast_process(t: float, moving: bool) -> void:
	if casting.is_empty():
		return
	if casting.get("channel", false):
		if moving or stats.stunned() or (casting.a.id == "rain_dance" and stats.in_combat()):
			_end_channel()
			message.emit("Interrupted")
		elif t >= float(casting.end):
			if float(casting.next) <= float(casting.end) + 0.01:
				# A tick due right at the end still comes (Evocation's 8th at 8 s, First Aid's at
				# 3 s): checked after the end, it was lost.
				_channel_tick(casting.a, casting.center)
			_end_channel()
		elif casting.a.id in ["drain_life", "arcane_missiles", "mind_flay"] and not _drain_holds(casting.target):
			_end_channel()                  # (the target dead, gone out of range or behind a wall)
		elif casting.a.id == "volley" and not _volley_holds(casting.target):
			_end_channel()
		elif t >= float(casting.next):
			casting.next = float(casting.next) + float(casting.a.tick)
			_channel_tick(casting.a, casting.center)
		if not casting.is_empty() and casting.a.id in ["drain_life", "arcane_missiles", "mind_flay", "volley"] and is_instance_valid(casting.target):
			_face(casting.target.global_position)    # turned to his victim, wherever it runs (feared)
		return
	var e: Enemy = casting.target
	var needs_target: bool = not casting.a.get("self", false)
	if moving or stats.stunned() or (needs_target and (e == null or e.stats.dead)) \
			or (casting.a.id in ["town_teleport", "ancestral_recall"] and stats.in_combat()):        # (attacked while he casts it)
		casting = {}
		message.emit("Interrupted")
		return
	if t >= float(casting.end):
		var a: Dictionary = casting.a
		if needs_target and float(a.get("range", 0.0)) > 6.0 and not in_sight(global_position, e):
			casting = {}
			message.emit("Target not in line of sight")     # (gone behind a wall while it was cast)
			return
		if needs_target and float(a.get("range", 0.0)) > 6.0 and e is Enemy and World.smoke_blocks(global_position, e.global_position):
			casting = {}
			message.emit(SMOKE_HIDES)
			return
		_spend_and_cooldown(a, t)
		# The spell goes to whom it was begun on, whoever is targeted now (a target changed
		# mid-cast took it); the target as it is now afterwards.
		var now_target := target
		if needs_target:
			target = e
		_execute(a)
		if needs_target and a.has("element") and _procs_cast(a):
			_cast_enchant(e)
		if needs_target and target == e:
			target = now_target
		casting = {}


const RAIN_HEALTH := 0.1         ## Rain Dance: share of the max health a second
const RAIN_MANA := 0.2           ## and of the max mana
const RAIN_LOCK := 1.0           ## s before the key pressed again ends it
var _channel_fx: Node            ## a channel's effect (SpellFx.Blizzard), stopped when it ends


## One tick of a channel: Blizzard hits and slows every enemy in its circle.
func _channel_tick(a: Dictionary, c: Vector3) -> void:
	match a.id:
		"first_aid":
			# First Aid (hunter): bandaged over 3 s, a third of its heal a second (30% in all).
			var fa := roundi(stats.max_hp * float(a.heal) / float(a.channel) * float(a.tick))
			stats.heal(fa)
			World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % fa, Color(0.4, 1, 0.4), 40, self)
			Audio.sfx("heal", -6.0)
		"rain_dance":
			# Rain Dance (shaman): 10% of the max health and 20% of the max mana a second, for as
			# long as he dances (moving, the key again or Esc ends it).
			var rh := mini(roundi(stats.max_hp * RAIN_HEALTH), stats.max_hp - stats.hp)
			stats.heal(rh)
			stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * RAIN_MANA)
			if rh > 0:
				World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % rh, Color(0.4, 1, 0.4), 34, self)
			if OS.get_cmdline_user_args().has("--dmg-log"):
				print("RAINDANCE tick at %.1f: hp %d / %d, mana %d / %d" % [Combatant.now(), stats.hp, stats.max_hp, roundi(stats.mana), roundi(stats.max_mana)])      # test
		"evocation":
			casting.n = int(casting.get("n", 0)) + 1
			var n: int = casting.n
			var ticks := int(float(a.channel) / float(a.tick))
			var add := stats.max_mana * EVOCATION / float(ticks)
			stats.mana = minf(stats.max_mana, stats.mana + add)
			if OS.get_cmdline_user_args().has("--dmg-log"):
				print("EVOCATION tick %d: +%d mana, now %d / %d" % [n, roundi(add), roundi(stats.mana), roundi(stats.max_mana)])      # test
		"drain_life":
			# Drain Life: Dark spell damage every second (three times Siphon Life's a second: it
			# holds the warlock still), the warlock healed as much. (It was 2% of the target's
			# max health: big enemies melted as fast as small ones.)
			var e: Enemy = casting.target
			if _drain_holds(e):
				var r := stats.roll_spell(e.stats, float(a.power), "Dark")
				var hp0 := e.stats.hp
				e.stats.take_damage(r.amount, r.crit, stats)
				stats.mark_combat()
				e.engage()
				var amt := maxi(1, hp0 - maxi(e.stats.hp, 0))
				stats.heal(amt)
				World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % amt, Color(0.45, 1.0, 0.45), 32, self)
		"mind_flay":
			# Mind Flay: Drain Life's ray without the healing, so harder: Dark damage every second.
			var e: Enemy = casting.target
			if _drain_holds(e):
				_spell_hit(e, float(a.power), "Dark", false, SPELL_DAMAGE.mind_flay)
				e.stats.slow(1.5, MIND_FLAY_SLOW, "Mind Flay")     # 70% slower while it lasts (renewed each tick)
				Audio.sfx("mind_flay", -21.0)
				e.engage()
		"arcane_missiles":
			# One missile a second at the target, each a spell hit of its own.
			var e: Enemy = casting.target
			if _drain_holds(e):
				model.anim.play_shot(CastClips.shot_of("arcane_missiles"))
				Audio.sfx("magic", -8.0, 1.7)
				var from := global_position + Vector3(0, 1.5, 0) - global_transform.basis.z * 0.6
				Projectile.spell(from, e, "Arcane", func():
					if e.stats.dead:
						return
					_spell_hit(e, float(a.power), "Arcane")
					e.engage())
		"volley":
			# Volley (hunter, level 6): every second an arrow at the target and at every enemy
			# within VOLLEY_RADIUS m of it, each VOLLEY_SHARE of a bow swing's damage.
			var vt: Enemy = casting.target
			if _volley_holds(vt):
				var vc := vt.global_position
				var power := Rules.swing_power(stats.swing_time) * VOLLEY_SHARE
				for e: Enemy in World.enemies:
					if e.stats.dead or not e.visible or e.controller != null or e.is_sheep():
						continue
					if e == vt or (e.global_position.distance_to(vc) < VOLLEY_RADIUS and in_sight(vc, e) \
							and (e.state == Enemy.State.CHASE or e.data.behavior != "defensive")):
						_arrow(e, power, "Physical", "volley")
						e.engage()
		"blizzard":
			for e in World.enemies:
				# (No line of sight per tick: it falls from the sky on the whole circle; a target
				# running behind a rock in it was spared and the storm looked broken off.)
				if not e.stats.dead and Vector2(e.global_position.x - c.x, e.global_position.z - c.z).length() < BLIZZARD_RADIUS:
					_spell_hit(e, float(a.power), "Ice", false)
					e.stats.slow(2.0, 0.5, "Blizzard")
					_frostbite(e)
					e.engage()


## Volley goes on while its target lives, is in reach (a little slack) and in sight.
const VOLLEY_RADIUS := 8.0
const VOLLEY_SHARE := 0.4


func _volley_holds(e: Variant) -> bool:
	return e is Enemy and is_instance_valid(e) and not e.stats.dead \
		and e.global_position.distance_to(global_position) < ability_range(ability_by_id("volley")) + 3.0 \
		and in_sight(global_position, e) and not World.smoke_blocks(global_position, e.global_position)


## Drain Life goes on while its target lives, is in range (a little slack) and in sight.
func _drain_holds(e: Variant) -> bool:
	return e is Enemy and is_instance_valid(e) and not e.stats.dead \
		and e.global_position.distance_to(global_position) < 33.0 and in_sight(global_position, e) \
		and not World.smoke_blocks(global_position, e.global_position)


## Esc: stops the Rain Dance; false if he isn't dancing.
func stop_dance() -> bool:
	if casting.get("a", {}).get("id", "") != "rain_dance":
		return false
	_end_channel()
	return true


var _flay_head: SpellFx.MindHead      ## the Mind Flay target's head effect, while channelling
func _end_channel() -> void:
	casting = {}
	if is_instance_valid(_flay_head):
		_flay_head.flaying = false
	_flay_head = null
	if _channel_fx and is_instance_valid(_channel_fx):
		_channel_fx.stop()
	_channel_fx = null


const HELLFIRE_RADIUS := 8.0


## Life Tap's price (and its mana): 10% of max health.
func _life_tap_cost() -> int:
	return ceili(stats.max_hp * 0.1)


## Hellfire Rain coming down on `c`: from the first meteor's landing on, every second for its
## ticks, Fire damage to every enemy in the circle (cast, or Apocalypse's).
func _hellfire_at(c: Vector3, a: Dictionary) -> void:
	Audio.sfx("fireball")
	var power := float(a.power)
	var ticks := int(a.get("ticks", 5))
	SpellFx.hellfire(c, HELLFIRE_RADIUS, func():
		for k in ticks:
			get_tree().create_timer(float(k), false).timeout.connect(func(): _hellfire_tick(c, power)), 6 * ticks, float(ticks))


## Apocalypse (warlock, level 14): a fight starting brings Hellfire Rain down on the nearest
## enemy in it, without a cast or mana (no pentagram at his feet), if Hellfire Rain is ready;
## from then on, for as long as the fight lasts, each rain ending brings the next down on the
## enemy nearest then (continuous: not waiting out the cooldown, which each one sets again, so a
## cast by hand still waits).
var _apoc_until := 0.0               ## when the current rain ends (0: none falling)


func _apocalypse_process(t: float) -> void:
	if not has_passive("Apocalypse") or stats.dead or not _fight_on():
		_apoc_until = 0.0
		return
	if _apoc_until > 0.0 and t < _apoc_until:
		return                            # one is still coming down
	var first := _apoc_until == 0.0
	if first and t < float(cooldowns.get("hellfire_rain", 0.0)):
		return                            # the first of a fight waits for Hellfire Rain to be ready
	var hf := {}
	for ab: Dictionary in ABILITIES_WARLOCK:
		if ab.id == "hellfire_rain":
			hf = ab
	var best: Enemy = null
	for e in World.enemies:
		if is_instance_valid(e) and not e.stats.dead and e.state == Enemy.State.CHASE and e.controller == null \
				and e.global_position.distance_to(global_position) < 30.0 \
				and (best == null or e.global_position.distance_to(global_position) < best.global_position.distance_to(global_position)):
			best = e
	if best == null or hf.is_empty():
		return
	cooldowns["hellfire_rain"] = t + float(hf.cd)
	# It falls from the first meteor's landing (about a second) through its ticks.
	_apoc_until = t + 1.2 + float(hf.get("ticks", 5))
	var c := best.global_position
	_hellfire_at(Vector3(c.x, World.height_at(c.x, c.z), c.z), hf)
	if first:
		World.float_text(global_position + Vector3(0, 2.4, 0), "Apocalypse", Color(1.0, 0.45, 0.15), 30, self)


## Arcane Domination (mage, level 14), besides its +10% damage and Arcane Power's +5 s a kill:
## once a second in a fight, a DOMINATION_CHANCE of a bolt of arcane lightning leaping from the
## mage into an enemy fighting him within DOMINATION_RANGE m (one of them at random, in sight;
## never a sheep): DOMINATION_POWER Arcane, free (no mana, no cast, no global cooldown). While
## Arcane Power is on, DOMINATION_SURGE for each of them, every one rolled for by itself.
const DOMINATION_CHANCE := 0.1
const DOMINATION_SURGE := 0.4
const DOMINATION_RANGE := 15.0
const DOMINATION_POWER := 30.0
var _domination_next := 0.0          ## when the next roll comes


func _domination_process(t: float) -> void:
	if t < _domination_next or not has_passive("Arcane Domination") or stats.dead:
		return
	_domination_next = t + 1.0
	var surge := stats.has_buff("arcane_power")
	if not _fight_on() or (not surge and randf() >= DOMINATION_CHANCE):
		return
	var near: Array[Enemy] = []
	for e: Enemy in World.enemies:
		if is_instance_valid(e) and not e.stats.dead and e.visible and e.state == Enemy.State.CHASE \
				and e.controller == null and not e.is_sheep() \
				and e.global_position.distance_to(global_position) <= DOMINATION_RANGE + float(e.data.radius) \
				and in_sight(global_position, e):
			near.append(e)
	if near.is_empty():
		return
	var struck: Array[Enemy] = [near.pick_random()]
	if surge:
		struck.assign(near.filter(func(_e: Enemy) -> bool: return randf() < DOMINATION_SURGE))
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("DOMINATION roll: %d of %d struck, Arcane Power %s" % [struck.size(), near.size(), surge])      # test
	if not struck.is_empty():
		Audio.sfx("arcane_zap", -8.0, randf_range(0.95, 1.08))      # (one crack, however many bolts)
	for e in struck:
		if is_instance_valid(e) and not e.stats.dead:
			_domination_bolt(e, t)


func _domination_bolt(e: Enemy, t: float) -> void:
	var to := e.aim_point()
	var from := global_position + Vector3(0, 0.75 if stats.sitting else 1.3, 0)     # (his chest; seated in Evocation, lower)
	var d := Vector3(to.x - from.x, 0, to.z - from.z)
	if d.length() > 0.01:
		from += d.normalized() * 0.35        # (off his body, where Arcane Power's arcs run)
	SpellFx.arcane_strike(from, to)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("DOMINATION bolt at %s, %.1f m, frame %d, t=%.1f, Arcane Power %s" % [e.data.name, from.distance_to(to), Engine.get_process_frames(), t, stats.has_buff("arcane_power")])      # test
	_spell_hit(e, DOMINATION_POWER, "Arcane", false, 1.0, false)
	e.engage()


## Soulreaper (warlock, level 16): a kill gives back 5% of health and +15% damage for
## SOULREAPER_TIME s (Shadow Bolt brings Wither with it too: _bolt).
const SOULREAPER_TIME := 10.0


func _soulreaper() -> void:
	if not has_passive("Soulreaper") or stats.dead:
		return
	var hp := roundi(stats.max_hp * 0.05)
	stats.heal(hp)
	stats.add_buff("soulreaper", SOULREAPER_TIME, {"damage": 1.15})
	World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % hp, Color(0.4, 1, 0.4), 32, self)


## Demonic Mastery (warlock perk, level 16): demonic wings on his back (DemonWings), 20% faster.
var _wings: DemonWings


func _wings_process() -> void:
	var want := has_passive("Demonic Mastery") and model != null
	if want and _wings == null:
		_wings = DemonWings.new()
		_wings.owner_player = self
		add_child(_wings)
	elif not want and _wings != null:
		_wings.queue_free()
		_wings = null


## One second of Hellfire Rain: Fire damage to every enemy in its circle.
func _hellfire_tick(c: Vector3, power: float) -> void:
	if stats.dead:
		return
	for e in World.enemies:
		if not e.stats.dead and Vector2(e.global_position.x - c.x, e.global_position.z - c.z).length() < HELLFIRE_RADIUS:      # (from the sky: no line of sight per tick)
			_spell_hit(e, power, "Fire", false)
			e.engage()
const HEAL_ELEMENT := {"priest": "Holy", "paladin": "Holy", "shaman": "Water", "druid": "Nature", "hunter": "Nature"}
var _cast_glow: Node3D            ## the spell gathering in the left hand while casting
var _cast_rune: Node3D            ## a rune circle at the feet while casting
var _area: Node3D                 ## Hellfire Rain: its area, marked while casting


## Casting looks: light gathering in the hand and a rune circle at the feet, in the spell's
## colour; Hellfire Rain marks its area on the target.
func _cast_fx_process() -> void:
	if casting.is_empty():
		if _cast_glow:
			_cast_glow.queue_free()
			_cast_glow = null
		if _cast_rune:
			_cast_rune.queue_free()
			_cast_rune = null
		if _area:
			_area.queue_free()
			_area = null
		return
	var a: Dictionary = casting.a
	if _cast_glow == null and a.id != "rain_dance":     # (the dance has its cloud, no light in the hand)
		var el := String(a.get("glow", a.get("element", HEAL_ELEMENT.get(cls, "Holy"))))
		_cast_glow = model.attach_to_bone("LeftHand", SpellFx.hand_glow(el), Vector3(0, -0.08, 0.04))
		# The rune at the feet only for the big ones: channels and casts of 2.5 s or more. Never
		# under a hunter (no magic circles for Tame Beast, Dismiss Beast or First Aid).
		if (a.has("channel") or float(a.get("cast", 0.0)) >= 2.5 or a.id == "hellfire_rain") and a.id != "evocation" and cls != "hunter":     # (Evocation: its own; Blizzard's is here too, not on its area)
			_cast_rune = SpellFx.rune(SpellFx.color(el), 1.1, 0.25, 0.5)
			add_child(_cast_rune)
			_cast_rune.position.y = 0.06
		if a.id == "hellfire_rain":
			_area = SpellFx.area_marker(HELLFIRE_RADIUS)
			World.root.add_child(_area)
	if _area and is_instance_valid(casting.target):
		var tp: Vector3 = (casting.target as Node3D).global_position
		_area.global_position = Vector3(tp.x, World.height_at(tp.x, tp.z), tp.z)


func _target_distance() -> float:
	var d := target.global_position - global_position
	return Vector2(d.x, d.z).length()


func _facing_target(cone := 60.0) -> bool:
	var d := target.global_position - global_position
	d.y = 0
	if d.length() < 0.6:
		return true
	return (-global_transform.basis.z).angle_to(d.normalized()) < deg_to_rad(cone)


## A melee hit on the target. In a bandit's smoke cloud half of the hits miss; enemies dodge 5%
## of hits from the front; a miss or dodge makes Overwhelm usable for 5 s (design/classes.md).
## What the hero's blows sound like: the main-hand weapon's kind (the class weapon without one),
## claws in Bear Form, a wooden knock for the hunter's bow.
## What a blow on the hero lands on (hit sounds): mail or plate on the chest, or flesh.
func surface() -> String:
	return "metal" if String(equipped.get("chest", {}).get("kind", "")) in ["mail", "plate"] else "flesh"


func weapon_sound() -> String:
	if bear:
		return "claw"
	if wolf:
		return "bite"
	var kind := ""
	var main: Dictionary = equipped.get("main", {})
	if not main.is_empty():
		kind = String(main.kind)
	else:
		kind = String(CLASSES[cls].get("weapon", "")).get_file().get_basename()
	kind = {"greatsword": "sword", "greataxe": "axe", "maul": "mace"}.get(kind, kind)
	for k in ["sword", "axe", "mace", "dagger", "staff", "club"]:
		if kind.begins_with(k):
			return k
	return "staff"


## A melee blow: the swing starts now, the blow lands (hit, miss or dodge, the damage, the sound
## and `on_hit`) at the clip's moment of impact (CharAnimator.impact), if the target is still
## alive and within reach then.
func _melee_hit(power: float, anim: String, extra: float, no_miss := false, extra_crit := 0.0, element := "Physical", on_hit := Callable(), crit_dmg := 1.0) -> void:
	_weapon_mode(true)                    # (a hunter: the melee weapons drawn, and kept out)
	if bear and _bear_anim:
		_bear_anim.shot("attack")          # a swipe or a bite
	elif anim == "offhand":
		model.offhand_stab(String(equipped.get("off", {}).get("kind", "")) != "offdagger")     # the left arm thrusts, or chops (no clip of its own)
	else:
		model.anim.play_shot(anim)
	extra *= _ambush()
	if _from_stealth():
		extra_crit += 1.0                  # out of stealth: always a critical hit
	_opener = false
	_break_stealth()
	var e := target
	e.engage()
	stats.mark_combat()
	var auto := stats.auto_hit                  # an auto-attack swing (white numbers) or an ability
	var fury := _fury_blow                      # Windfury's own extra attack
	var swung := Combatant.now()
	get_tree().create_timer(_bear_anim.impact("attack") if bear and _bear_anim else CharAnimator.impact(anim), false).timeout.connect(func():
		# (A white swing begun before a Gouge or Sap on its target is held back: it broke the
		# Gouge the moment it landed.)
		if is_instance_valid(e) and not e.stats.dead and not stats.dead and not (auto and e.cc_at >= swung):
			stats.auto_hit = auto
			_fury_blow = fury
			_melee_land(e, power, anim, extra, no_miss, extra_crit, element, on_hit, crit_dmg)
			_fury_blow = false
			stats.auto_hit = false)


## Sudden Death (warrior, level 12), on every hit that lands: 10% of the time (30% on a common one) a blow of 10%
## of the target's max health on top; and a target that was already below 20% of its health when
## the hit landed (a champion or boss: 10%) dies at once. (Judged by its health after the hit, a big blow from 35% down
## to 15% finished it too: a one-shot from well above 20%.)
func _sudden_death(e: Enemy) -> void:
	if not has_passive("Sudden Death") or e.stats.dead:
		return
	# Against the common ones (no champion, no dungeon champion or boss) 30% of the hits,
	# else 10%, for 10% of their health. Champions and bosses die at once only below 10% (from
	# 28% one proc and the next swing finished a boss).
	var trash := e.rank == "" and e.champion == ""
	var low := e.stats.hp_before_hit < e.stats.max_hp * (0.2 if trash else 0.1)
	if randf() < (0.3 if trash else 0.1):
		e.stats.take_damage(maxi(1, roundi(e.stats.max_hp * 0.1)), false, stats)
	if not e.stats.dead and low:
		e.stats.take_damage(e.stats.hp, false, stats)
		World.float_text(World.text_point(e), "Sudden Death", Color(1.0, 0.3, 0.2), 40, e)
		Audio.sfx("crit", -2.0)


## Melee reach against e: like WoW's leeway, while either of the two is moving it reaches
## LEEWAY m farther (running alongside or after a target, the swings kept stopping just out of
## range).
const LEEWAY := 2.2


func _moving() -> bool:
	return Vector2(velocity.x, velocity.z).length() > 1.0


func _melee_reach(e: Enemy) -> float:
	var r := MELEE_RANGE + float(e.data.radius)
	if _moving() or Vector2(e.velocity.x, e.velocity.z).length() > 1.0:
		r += LEEWAY
	return r


func _melee_land(e: Enemy, power: float, anim: String, extra: float, no_miss: bool, extra_crit: float, element: String, on_hit: Callable, crit_dmg := 1.0, thrown := false) -> void:
	var to_me := global_position - e.global_position
	if not thrown and to_me.length() > _melee_reach(e) + 1.5:
		Audio.sfx("miss", -4.0)              # it got away during the swing
		return
	stats.mark_combat()
	# Dodge: only facing the attacker (not from behind), like WoW; it opens Overwhelm too. Flyers
	# (bat swarms) flit aside from half of all blows, from any side.
	# (No dodging while stunned, gouged, sapped or a sheep: it can't move to.)
	var helpless := e.stats.stunned() or e.is_sheep()
	var dodges := randf() < 0.5 if e.is_flying() else (randf() < e.stats.dodge_chance and to_me.dot(-e.global_transform.basis.z) > 0.0)
	if not no_miss and not helpless and dodges:
		World.float_text(World.text_point(e), "Dodge", Color(0.8, 0.8, 0.8), 40, e)
		Audio.sfx("miss")
		overwhelm_until = Combatant.now() + 5.0
		_combat_spec(20.0)
		return
	if has_passive("Survivalist"):
		extra_crit += SURVIVAL_CRIT                 # (hunter, level 10: his melee blows)
		extra *= SURVIVAL_MELEE
	stats.crit_chance += extra_crit
	stats.crit_dmg = crit_dmg
	var white := (anim.begins_with("attack") or anim == "offhand") and power < 40.0
	var r := stats.roll_damage(e.stats, power, white, extra * _enrage()) if element == "Physical" else stats.roll_damage_elem(e.stats, power, element)
	r.amount = roundi(r.amount * stats.buff_mult("melee"))      # (Strength of Earth Totem)
	stats.crit_chance -= extra_crit
	stats.crit_dmg = 1.0
	# Glancing blow (a white swing on a monster of his level or above): weaker, never a crit.
	var lv := e.stats.level - stats.level
	if white and element == "Physical" and not helpless and randf() < Combatant.glance_chance(lv):
		r.amount = maxi(1, roundi(r.amount * Combatant.glance_mult(lv)))
		r.crit = false
		World.float_text(World.text_point(e), "Glancing", Color(0.75, 0.75, 0.7), 26, e)
	if stats.has_buff("holy_seal"):
		# Holy Seal (paladin): every physical hit adds a Holy hit of power 20.
		var hs := stats.roll_damage_elem(e.stats, 20.0, "Holy")
		var was_auto := stats.auto_hit
		stats.auto_hit = false                # (its own number is yellow, with a white swing too)
		var hs_hp := e.stats.hp
		e.stats.take_damage(hs.amount, hs.crit, stats)
		_crusade(hs_hp - e.stats.hp)
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("SEAL holy hit %d white %s, on a swing %s" % [hs.amount, e.stats.last_hit_auto, was_auto])      # test
		stats.auto_hit = was_auto
		SpellFx.holy_glint(e.aim_point(), global_position, e.foot_size())
		Audio.sfx("holy_hit", -11.0, randf_range(0.94, 1.07))
	if element == "Physical" and stats.has_buff("retribution_aura"):
		_retribution_hit(e, int(r.amount))      # (the Holy Seal's part and Judgment Hammer's light don't count)
	if stats.has_buff("seal_of_wisdom"):
		_wisdom_mana(WISDOM_HIT_ENVOY if has_passive("Envoy of Light") else WISDOM_HIT, "hit")
	var hp0 := e.stats.hp
	e.stats.take_damage(r.amount, r.crit, stats)
	if element == "Holy":
		_crusade(hp0 - e.stats.hp)
	Audio.hit(weapon_sound(), r.crit, 0.0, e.surface())
	_sudden_death(e)
	_blade_flurry(e, power, extra)
	if not _fury_blow:                    # (Windfury's extra attack sets off nothing: no enchantment, orb or Windfury; nor does the Holy Seal's part or a reflect)
		_enchant_hit(e, "off" if anim == "offhand" else "main")      # that hand's weapon's enchantment
	if power >= 40.0:
		Audio.sfx("slash", -6.0)          # strong blows: the blade's swish over the impact
	# Rage: 8 a hit, 16 a crit (32 with Rampage); none from the big rage-spending blows.
	var crit_rage := 32.0 if has_passive("Rampage") else 16.0
	stats.rage = minf(100.0, stats.rage + (crit_rage if r.crit else 8.0) * (1.0 if power < 40.0 else 0.0))
	if on_hit.is_valid() and not e.stats.dead:
		on_hit.call(e)
	if stats.has_buff("lightning_shield") and not _fury_blow and not e.stats.dead and randf() < LIGHTNING_PROC:
		_lightning_orb(e, "melee hit")
	if stats.has_buff("windfury_weapon") and not _fury_blow and randf() < WINDFURY_CHANCE:
		# (its own extra attack never brings another)
		get_tree().create_timer(EXTRA_DELAY, false).timeout.connect(_windfury.bind(anim == "offhand"))
	if cls == "shaman" and not _fury_blow:
		_storm_passives(anim == "offhand", e)
	if stats.auto_hit and has_passive("Judgment of Justice") and randf() < JUSTICE_CHANCE:
		_hammer_ready("swing")
	# (A paladin's only blows besides his auto-attacks: Righteous Strike, Commanding Presence's own
	# ("attack3"), and the hammer thrown.)
	var ability := cls == "paladin" and not stats.auto_hit
	if ability and not thrown and has_passive("Commanding Presence") and not e.stats.dead:
		e.stats.add_buff("commanding_presence", PRESENCE_SLOW_TIME, {"attack_speed": PRESENCE_SLOW})
	if ability and anim == "strike" and has_passive("Commanding Presence") and randf() < PRESENCE_CHANCE:
		_presence_strike(e, EXTRA_DELAY, "hit")
	if ability and stats.has_buff("holy_wrath"):
		_wrath_exorcism()


## The shaman's passives on every melee hit that lands. Lord of Thunder (12): THUNDER_ORB makes a
## lightning orb, and one comes by itself every THUNDER_TICK s; with the Lightning Shield up
## THUNDER_BOLT sends a Chain Lightning from it, no orb spent, at a random enemy within THUNDER_REACH m.
## Stormbringer (16): STORM_FURY sends a Windfury attack at another random enemy in melee reach,
## never the one struck (Windfury Weapon on), and every kill sends one for sure, whatever is on his weapons (on_kill).
## A Windfury attack sets off none of this, but a kill by it brings the next.
const THUNDER_ORB := 0.3
const THUNDER_TICK := 5.0
const THUNDER_BOLT := 0.2
const THUNDER_REACH := 10.0
var _thunder_at := 0.0
const STORM_FURY := 0.3


func _storm_passives(off: bool, struck: Enemy) -> void:
	if has_passive("Lord of Thunder"):
		if randf() < THUNDER_ORB:
			_make_orb()
		if stats.has_buff("lightning_shield") and randf() < THUNDER_BOLT:
			var foe := _random_foe(THUNDER_REACH)
			if foe:
				_thunder_chain(foe)
	if not has_passive("Stormbringer"):
		return
	if stats.has_buff("windfury_weapon") and randf() < STORM_FURY:
		_storm_fury(off, struck)


## Stormbringer's Windfury attack at a random enemy in melee reach, not `but` (a little after Windfury's own,
## when both come at once).
func _storm_fury(off: bool, but: Enemy = null) -> void:
	get_tree().create_timer(EXTRA_DELAY * 1.7, false).timeout.connect(func():
		var foe := _random_foe(0.0, global_position, but if is_instance_valid(but) else null)
		if foe:
			_windfury(off, foe))


## An enemy fighting now: none held by a Polymorph, Sap or Gouge, and none that hasn't noticed him.
func _fighting(o: Enemy) -> bool:
	return is_instance_valid(o) and not o.stats.dead and o.visible and o.controller == null and o.state == Enemy.State.CHASE \
			and not (o.is_sheep() or o.stats.has_buff("sap") or o.stats.has_buff("gouge"))


## A random enemy fighting now (_fighting) within `reach` m of `at`, him by default (0: in melee
## reach), and in sight from there; not `but`.
func _random_foe(reach: float, at := global_position, but: Enemy = null) -> Enemy:
	var near: Array[Enemy] = []
	for o in World.enemies:
		if o != but and _fighting(o) and o.global_position.distance_to(at) <= (reach if reach > 0.0 else _melee_reach(o)) and in_sight(at, o):
			near.append(o)
	return near.pick_random() if not near.is_empty() else null


## Righteous Crusade (paladin, level 10): CRUSADE_HEAL of the health his Holy damage takes (Judgment
## Hammer, Exorcism, Consecration, Holy Seal, Holy Shield, Retribution Aura) heals him. The parts of one blow heal together,
## and what is left under a whole point is kept for the next (a seal's hit of 8 gives 0.8).
const CRUSADE_HEAL := 0.1
var _crusade_due := 0.0


## A second on his Consecration for the enemy `e`.
func consecrated(e: Enemy, power: float) -> void:
	var hp0 := e.stats.hp
	_spell_hit(e, power, "Holy", false, 1.0, false)
	_crusade(hp0 - e.stats.hp)
	e.engage()


func _crusade(taken: int) -> void:
	if taken <= 0 or not has_passive("Righteous Crusade"):
		return
	_crusade_due += taken * CRUSADE_HEAL
	_crusade_pay.call_deferred()


## Righteous Crusade casts Absolution by itself, free, at an enemy fighting within its range and below
## ABSOLUTION_BELOW of its health (the weakest first), every CRUSADE_ABSOLVE_CD s at most; a kill makes
## it ready again (on_kill; EXTRA_DELAY later, so a row of them is seen one after the other). His own
## Absolution and its cooldown have nothing to do with it.
const CRUSADE_ABSOLVE_CD := 10.0
var _absolve_at := 0.0


func _crusade_absolve() -> void:
	var now := Combatant.now()
	if now < _absolve_at or stats.dead or not has_passive("Righteous Crusade"):
		return
	_absolve_at = now + 0.1                      # (looks about ten times a second)
	var foe: Enemy = null
	var least := ABSOLUTION_BELOW
	for o in World.enemies:
		if not _fighting(o) or o.global_position.distance_to(global_position) > float(ability_by_id("absolution").range):
			continue
		var share := float(o.stats.hp) / maxf(o.stats.max_hp, 1.0)
		if share < least and in_sight(global_position, o):
			least = share
			foe = o
	if foe == null:
		return
	_absolve_at = now + CRUSADE_ABSOLVE_CD
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("PRESENCE crusade absolves foe %d at %.1f%%, %.1f m off, at %.1f s; his own on cooldown %s" % [World.enemies.find(foe), least * 100.0,
			foe.global_position.distance_to(global_position), now, cooldowns.has("absolution")])      # test
	_cast_enchant(foe)                           # (a spell cast at a target, as the one he casts himself)
	if not foe.stats.dead:
		_absolve(foe)


func _crusade_pay() -> void:
	var n := int(_crusade_due + 0.001)
	if n < 1:
		return
	_crusade_due = maxf(0.0, _crusade_due - n)
	if stats.dead or stats.hp >= stats.max_hp:
		return
	stats.heal(n)
	World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % n, Color(1.0, 0.86, 0.45), 26, self)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("PRESENCE crusade heals %d, %.1f left over" % [n, _crusade_due])      # test


## Judgment of Justice (paladin, level 8): every kill, and JUSTICE_CHANCE of the auto-attacks that
## hit, make Judgment Hammer ready again.
const JUSTICE_CHANCE := 0.1


func _hammer_ready(why: String) -> void:
	if float(cooldowns.get("judgment_hammer", 0.0)) <= Combatant.now():
		return
	cooldowns.erase("judgment_hammer")
	World.float_text(global_position + Vector3(0, 2.6, 0), "Judgment Hammer ready", Color(1.0, 0.85, 0.45), 32, self)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("PRESENCE hammer ready again (%s)" % why)      # test


## Commanding Presence (paladin, level 6): a Righteous Strike that hits brings another, free, at a
## random other enemy within PRESENCE_REACH, PRESENCE_CHANCE of the time; every kill brings one for
## sure, the kills by these too. A free one (its own swing, "attack3") doesn't roll for more.
const PRESENCE_CHANCE := 0.5
const PRESENCE_REACH := 4.0
## Whom a Righteous Strike hits, a free one too, swings slower for PRESENCE_SLOW_TIME s.
const PRESENCE_SLOW := 0.85
const PRESENCE_SLOW_TIME := 10.0


func _presence_strike(from: Enemy, delay: float, why: String) -> void:
	get_tree().create_timer(delay, false).timeout.connect(func():
		if stats.dead or stats.stunned() or not casting.is_empty():
			return
		var foe := _random_foe(PRESENCE_REACH, global_position, from if is_instance_valid(from) else null)
		if foe == null:
			return
		var aimed := target
		target = foe
		_melee_hit(float(ability_by_id("righteous_strike").power), "attack3", 1.0, false, 0.0, "Physical", func(e: Enemy):
			SpellFx.light_rays(e.aim_point(), 0.6 * e.foot_size()))
		target = aimed
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("PRESENCE strike (%s) at foe %d" % [why, World.enemies.find(foe)]))      # test


## Lord of Thunder's orb every THUNDER_TICK s, in a fight or not. With all of them up the wait
## starts anew, so the next comes a full THUNDER_TICK after one is spent, and they don't run out.
func _thunder_process() -> void:
	var now := Combatant.now()
	if stats.dead or not has_passive("Lord of Thunder"):
		_thunder_at = now + THUNDER_TICK
	elif stats.has_buff("lightning_shield") and int(stats.buffs.lightning_shield.charges) >= SHIELD_ORBS:
		_thunder_at = now + THUNDER_TICK
		stats.buffs.lightning_shield.until = now + SHIELD_TIME
	elif now >= _thunder_at:
		_thunder_at = now + THUNDER_TICK
		_make_orb()


## One more lightning orb (up to SHIELD_ORBS), beside whatever other shield is up: "made" ones
## don't count as the one shield he may cast.
func _make_orb() -> void:
	var b: Dictionary = stats.buffs.get("lightning_shield", {}) if stats.has_buff("lightning_shield") else {}
	if b.is_empty():
		stats.add_buff("lightning_shield", SHIELD_TIME, {"charges": 1, "made": true})
		SpellFx.ShieldOrbs.start(self, stats, "lightning_shield")
	elif int(b.charges) < SHIELD_ORBS:
		b.charges = int(b.charges) + 1
		b.until = Combatant.now() + SHIELD_TIME
		var fx := get_node_or_null(NodePath(SpellFx.ShieldOrbs.NAMES["lightning_shield"])) as SpellFx.ShieldOrbs
		if fx:
			fx.add()
	else:
		return
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("THUNDER orb made at %.1f: %d" % [Combatant.now(), int(stats.buffs.lightning_shield.charges)])      # test


## The shaman's weapon enchants, on for good (through death and saves, as the paladin's auras), on both weapons (beside an orb's enchantment
## of the weapon itself, whose look they cover). Windfury Weapon: WINDFURY_CHANCE of his melee
## hits bring an extra attack with the weapon that struck. Flametongue Weapon: his spells
## FLAMETONGUE_SPELL as strong, and FLAMETONGUE_CHANCE of the spells he casts at an enemy send a
## fire bolt (its "power") after it.
const WEAPON_ENCHANTS := {"windfury_weapon": {}, "flametongue_weapon": {"spell": FLAMETONGUE_SPELL}}
var weapon_enchant := ""            ## the one he last cast ("" none yet); saved (Game, main)
const WINDFURY_CHANCE := 0.2
const FLAMETONGUE_SPELL := 1.1
const FLAMETONGUE_CHANCE := 0.2
const ENCHANT_LOOKS := {"windfury_weapon": "wind", "flametongue_weapon": "flame"}
var _fury_blow := false             ## the blow being struck or landing is Windfury's extra one
var _weapon_look := ""              ## the weapon enchant shown on the weapons now


## Puts the weapon enchant `id` on. Only one at a time: any other ability marked "weapon_enchant"
## ends (a new one needs only that mark, its ENCHANT_LOOKS entry and a call here).
func _enchant_weapons(id: String) -> void:
	for o: Dictionary in abilities():
		if o.get("weapon_enchant", false) and o.id != id:
			stats.buffs.erase(o.id)
	weapon_enchant = id
	stats.add_buff(id, AURA_TIME, WEAPON_ENCHANTS[id])
	_show_enchants()


## Put back after death or a load (every frame).
func _keep_enchant() -> void:
	if WEAPON_ENCHANTS.has(weapon_enchant) and not stats.dead and not stats.has_buff(weapon_enchant):
		_enchant_weapons(weapon_enchant)


## The weapons' looks: the shaman's weapon enchant on both, else the main weapon's own.
func _show_enchants(anew := false) -> void:
	var look := ""
	for id: String in ENCHANT_LOOKS:
		if stats.has_buff(id):
			look = ENCHANT_LOOKS[id]
	if look == _weapon_look and not anew:
		return
	_weapon_look = look
	model.set_enchant(look if look != "" else String(Items.shown(equipped).get("main", {}).get("enchant", "")), look)


## `at`: another enemy than his target (Stormbringer).
func _windfury(off: bool, at: Enemy = null) -> void:
	var aimed := target
	if at:
		target = at
	_windfury_blow(off)
	target = aimed


func _windfury_blow(off: bool) -> void:
	if stats.dead or target == null or not is_instance_valid(target) or target.stats.dead or stats.stunned() or not casting.is_empty() \
			or (off and not _dual_wield()) or _target_distance() > _melee_reach(target) + 0.5:
		return
	WhirlFx.gust(self, false)
	Audio.sfx("whirl_gust", -10.0, randf_range(1.25, 1.4))
	stats.auto_hit = true
	_fury_blow = true
	if off:
		_melee_hit(Rules.swing_power(stats.swing_time) * OFFHAND, "offhand", Rules.weapon_mult(_off_damage) / maxf(stats.weapon_mult, 0.01))
	else:
		_melee_hit(Rules.swing_power(stats.swing_time), _next_attack, 1.0)
		_next_attack = {"attack1": "attack2", "attack2": "attack3"}.get(_next_attack, "attack1")
	_fury_blow = false
	stats.auto_hit = false
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("WINDFURY extra attack, %s hand, foe %d" % ["off" if off else "main", World.enemies.find(target)])      # test


## A spell cast at an enemy (not a totem's bolt nor an orb's lightning) with Flametongue Weapon on.
func _flametongue(e: Enemy) -> void:
	if not stats.has_buff("flametongue_weapon") or e == null or e.stats.dead or randf() >= FLAMETONGUE_CHANCE:
		return
	Projectile.spell(_weapon_tip(), e, "Fire", func():
		if is_instance_valid(e) and not e.stats.dead and not stats.dead:
			var hp0 := e.stats.hp
			_spell_hit(e, float(ability_by_id("flametongue_weapon").power), "Fire", false)
			if OS.get_cmdline_user_args().has("--dmg-log"):
				print("FLAMETONGUE bolt for %d" % (hp0 - e.stats.hp))      # test
			, 0.7)
	Audio.sfx("magic", -9.0, 1.15)


## Stormstrike's flash on whom it hits.
func _storm_spark(e: Enemy) -> void:
	SpellFx.impact(e.aim_point(), "Air", 0.7)


## The shaman's shields, SHIELD_ORBS orbs circling him (SpellFx.ShieldOrbs) until they are spent:
## Water Shield: a hit taken spends one for WATER_MANA of his max mana, at most every WATER_CD s
## (hits between spend none); WATER_REGEN of it comes back every WATER_TICK s besides; spells stronger by WATER_SPELL while it holds.
## Lightning Shield: a hit taken spends one that strikes the attacker (its "power"); so do
## LIGHTNING_PROC of his own melee hits, on the enemy struck.
const SHIELD_ORBS := 3
const SHIELD_TIME := 600.0
const WATER_MANA := 0.05
const WATER_REGEN := 0.02          ## of the max mana, every WATER_TICK s while it holds
const WATER_TICK := 2.0
const WATER_CD := 3.0
const WATER_SPELL := 1.15
const LIGHTNING_PROC := 0.2
var _water_ready := 0.0
var _water_tick_at := 0.0


## Puts the shield `id` up. Only one at a time: any other ability marked "shield" ends (a new
## shield spell needs only that mark and a call here).
func _raise_shield(id: String, gives: Dictionary) -> void:
	for o: Dictionary in abilities():
		if o.get("shield", false) and o.id != id and not (stats.has_buff(o.id) and stats.buffs[o.id].get("made", false)):      # (Lord of Thunder's orbs stay)
			stats.buffs.erase(o.id)
	var b := gives.duplicate()
	b["charges"] = SHIELD_ORBS
	if id == "water_shield" and not stats.has_buff(id):
		_water_tick_at = Combatant.now() + WATER_TICK        # (put up again, the beat goes on)
	stats.add_buff(id, SHIELD_TIME, b)
	SpellFx.ShieldOrbs.start(self, stats, id)


## The paladin's seals, SEAL_TIME s each. Seal of Wisdom: WISDOM_REGEN of the max mana every
## WISDOM_TICK s, and WISDOM_HIT of it with every melee hit that lands.
const SEAL_TIME := 30.0
const WISDOM_REGEN := 0.05
const WISDOM_TICK := 2.0
const WISDOM_HIT := 0.06
const WISDOM_HIT_ENVOY := 0.08          ## (with Envoy of Light)
var _wisdom_tick_at := 0.0


## Puts the seal `id` on. Only one at a time: any other ability marked "seal" ends (a new seal
## needs only that mark and a call here).
func _raise_seal(id: String) -> void:
	for o: Dictionary in abilities():
		if o.get("seal", false) and o.id != id:
			stats.buffs.erase(o.id)
	if id == "seal_of_wisdom" and not stats.has_buff(id):
		_wisdom_tick_at = Combatant.now() + WISDOM_TICK      # (put on again, the beat goes on)
	stats.add_buff(id, SEAL_TIME, {})
	SpellFx.SealGlow.keep(self, stats)


## Holy Shield (paladin, level 3): for HOLY_SHIELD_TIME s, with a shield on his arm, HOLY_BLOCK of
## every melee blow's damage is blocked, and the attacker takes a Holy hit of its "power".
const HOLY_SHIELD_TIME := 20.0
const HOLY_BLOCK := 0.2


func holds_shield() -> bool:
	return String(equipped.get("off", {}).get("kind", "")) == "shield"


## A melee blow of `amount` coming in (Enemy._hit_player): what gets past Holy Shield.
func holy_block(amount: int, e: Enemy) -> int:
	if amount <= 0 or not stats.has_buff("holy_shield") or not holds_shield() or Combatant.now() < stats.immune_until:
		return amount
	var blocked := roundi(amount * HOLY_BLOCK)
	World.float_text(global_position + Vector3(0, 2.3, 0), "Blocked %d" % blocked, Color(1.0, 0.88, 0.5), 28, self)
	var glow := get_node_or_null("ShieldGlowFx") as SpellFx.ShieldGlow
	if glow:
		glow.flash()
	Audio.sfx("holy_hit", -9.0, 0.8)
	if not e.stats.dead:
		SpellFx.holy_glint(e.aim_point(), global_position, e.foot_size())
		var back := int(stats.roll_spell(e.stats, float(ability_by_id("holy_shield").power), "Holy").amount)
		var hp0 := e.stats.hp
		e.stats.reflect(back, stats)
		_crusade(hp0 - e.stats.hp)
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("SEAL shield: blow of %d, %d blocked, %d thrown back" % [amount, blocked, back])      # test
	return amount - blocked


## The paladin's auras: the one he last chose ("" none yet), on for good: through death (its buff
## is put back) and saves (Game, main). Only one at a time: any other ability marked "aura" ends
## (a new aura needs only that mark, its AURAS entry and its place in the ability match).
## Devotion Aura: 15% less damage taken. Retribution Aura: RETRIBUTION of the Physical damage his
## blows deal (auto-attack, Righteous Strike, Judgment Hammer's weight) once more as Holy damage,
## and a direct hit taken is answered with RETALIATION of an auto-attack, as Holy damage.
## Vigor Aura: 30% faster (on top of Pursuit of Justice), sprinting at VIGOR_STAMINA of the stamina.
const AURAS := {"devotion": {"dmg_taken": 0.85}, "retribution_aura": {}, "vigor_aura": {"speed": 1.3}}
const VIGOR_STAMINA := 0.3           ## the share of the sprint stamina used under Vigor Aura
const AURA_TIME := 1.0e7
const RETRIBUTION := 0.1
const RETALIATION := 0.2             ## a hit taken is answered with this share of an auto-attack, as Holy damage
var aura := ""


func _keep_aura() -> void:
	if not AURAS.has(aura) or stats.dead or stats.has_buff(aura):
		return
	for id: String in AURAS:
		stats.buffs.erase(id)
	stats.add_buff(aura, AURA_TIME, AURAS[aura])
	BodyAura.keep(self)


func _retribution_hit(e: Enemy, dealt: int) -> void:
	var was_auto := stats.auto_hit
	stats.auto_hit = false                    # (yellow, not white)
	var n := maxi(1, roundi(dealt * RETRIBUTION * Rules.element_mult("Holy", e.stats.types)))
	var hp0 := e.stats.hp
	e.stats.text_group = "retribution"         # (its hits added up in one number: "54 (3)")
	e.stats.take_damage(n, false, stats)
	e.stats.text_group = ""
	_crusade(hp0 - e.stats.hp)
	stats.auto_hit = was_auto
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("AURA retribution +%d on a blow of %d" % [n, dealt])      # test


## A direct hit taken (no damage over time, no ground effect, no thorns) under Retribution Aura.
func _retribution_struck(amount: int, source: Combatant) -> void:
	if amount <= 0 or not stats.has_buff("retribution_aura") or stats.reflected or stats.ticking or stats.periodic_hit \
			or source == null or source.dead or not source.body is Enemy:
		return
	var was_auto := stats.auto_hit
	stats.auto_hit = false
	var swing := stats.roll_damage(source, Rules.swing_power(stats.swing_time), false, RETALIATION)
	var back := maxi(1, roundi(swing.amount * stats.buff_mult("melee") * Rules.element_mult("Holy", source.types)))
	SpellFx.impact((source.body as Enemy).aim_point(), "Holy", 0.5)
	var hp0 := source.hp
	source.text_group = "retribution"
	source.reflect(back, stats)
	source.text_group = ""
	_crusade(hp0 - source.hp)
	stats.auto_hit = was_auto
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("AURA retribution struck back for %d (hit of %d taken)" % [back, amount])      # test


func _wisdom_mana(share: float, why: String) -> void:
	stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * share)
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("SEAL wisdom %s at %.1f: mana %.1f of %.0f" % [why, Combatant.now(), stats.mana, stats.max_mana])      # test


## Takes an orb off the shield `id`, the one nearest `toward`; where it was.
func _spend_orb(id: String, toward: Vector3) -> Vector3:
	var b: Dictionary = stats.buffs[id]
	b.charges = int(b.charges) - 1
	if int(b.charges) <= 0:
		stats.buffs.erase(id)
	var fx := get_node_or_null(NodePath(SpellFx.ShieldOrbs.NAMES[id])) as SpellFx.ShieldOrbs
	return fx.spend(toward) if fx else global_position + Vector3(0, 1.1, 0)


## Lord of Thunder's Chain Lightning, from the Lightning Shield's orb nearest the enemy (it stays).
func _thunder_chain(e: Enemy) -> void:
	var auto := stats.auto_hit
	stats.auto_hit = false                    # (a spell's damage number, not a swing's)
	var fx := get_node_or_null(NodePath(SpellFx.ShieldOrbs.NAMES["lightning_shield"])) as SpellFx.ShieldOrbs
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("THUNDER chain at foe %d" % World.enemies.find(e))      # test
	_chain_lightning(e, fx.nearest(e.global_position) if fx else global_position + Vector3(0, 1.3, 0), true)
	stats.auto_hit = auto


func _lightning_orb(e: Enemy, why: String) -> void:
	var auto := stats.auto_hit
	stats.auto_hit = false                    # (a spell's damage number, not a swing's)
	var from := _spend_orb("lightning_shield", e.global_position)
	SpellFx.lightning_arc(from, e.aim_point())
	Audio.sfx("arcane_zap", -5.0, randf_range(0.95, 1.1))
	var hp0 := e.stats.hp
	_spell_hit(e, float(ability_by_id("lightning_shield").power), "Air", false, 1.0, false)
	stats.auto_hit = auto
	e.engage()
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("SHIELD lightning at %.1f (%s): -%d, orbs left %d" % [Combatant.now(), why, hp0 - e.stats.hp, int(stats.buffs.get("lightning_shield", {}).get("charges", 0))])      # test


## A direct hit taken (no damage over time, no ground effect, no thorns) with a shield up.
func _shields_struck(amount: int, source: Combatant) -> void:
	if amount <= 0 or stats.reflected or stats.ticking or stats.periodic_hit or stats.hp <= 0 or source == null or source == stats:
		return
	if stats.has_buff("water_shield") and Combatant.now() >= _water_ready:
		_water_ready = Combatant.now() + WATER_CD
		var gain := minf(stats.max_mana * WATER_MANA, stats.max_mana - stats.mana)
		stats.mana += gain
		SpellFx.impact(_spend_orb("water_shield", source.body.global_position if source.body else global_position), "Water", 0.6)
		Audio.sfx("water", -10.0, 1.3)
		if gain >= 1.0:
			World.float_text(global_position + Vector3(0, 2.4, 0), "+%d mana" % roundi(gain), Color(0.45, 0.7, 1.0), 32, self)
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("SHIELD water at %.1f: +%.1f of %d mana, orbs left %d" % [Combatant.now(), gain, roundi(stats.max_mana), int(stats.buffs.get("water_shield", {}).get("charges", 0))])      # test
	if stats.has_buff("lightning_shield") and source.body is Enemy and not source.dead:
		_lightning_orb(source.body, "hit taken")


func _raptor_root(e: Enemy) -> void:
	e.stats.root(RAPTOR_ROOT, "Raptor Strike", "random_root")


## Rogue: the first hit out of stealth deals 50% more.
const CONCUSSIVE_TIME := 4.0
const CONCUSSIVE_STACKS := 3
const BEAR_TRAP_TIME := 6.0
const VENOM_POWER := 60.0           ## Venom Arrow's poison, all its ticks together
const THRILL_TIME := 15.0           ## Thrill of the Hunt's speed (and stamina) after a melee hit taken
const RAPTOR_DAMAGE := 1.2           ## Raptor Strike: a swing's damage times this
const RAPTOR_CRIT := 0.1             ## ... + crit chance
const RAPTOR_CRIT_DMG := 1.3         ## ... its crits times this
const RAPTOR_ROOT := 2.0             ## s the target is rooted
const MONGOOSE_HASTE := 1.2          ## Mongoose Bite: melee swings this much faster
const MONGOOSE_TIME := 5.0           ## ... for so many s
const MULTISHOT_TARGETS := 3         ## Multishot: the target and the 2 enemies nearest it
const MULTISHOT_REACH := 10.0        ## m round the target it looks for the others

## An arrow (Hunter): a projectile, physical damage with the element's chart and affinity.
var _drawing_until := 0.0              ## a draw under way: more arrows at once (Multishot, Volley) leave with it


func _arrow(e: Enemy, power: float, element: String, kind: String) -> void:
	if World.smoke_blocks(global_position, e.global_position):
		return                           # (Smoke Screen between: no shot)
	stats.mark_combat()
	# The string drawn back first (Humanoid.bow_shot); the arrow leaves when it is let go.
	_weapon_mode(false)                  # (the bow in hand before it is drawn)
	var loose := model.bow_shot() if _drawing_until <= Combatant.now() else maxf(0.0, _drawing_until - Combatant.now())
	_drawing_until = Combatant.now() + loose
	if loose > 0.0:
		await get_tree().create_timer(loose, false).timeout
		if not is_instance_valid(e) or e.stats.dead or stats.dead:
			return
	Audio.sfx("bow_shot%d" % (randi() % 3 + 1), -3.0)
	var en := String(equipped.get("ranged", {}).get("enchant", ""))
	Projectile.arrow(global_position + Vector3(0, 1.4, 0) - global_transform.basis.z * 0.5, e, func():
		if e.stats.dead or _smoke_miss(e):
			return
		var mm := has_passive("Master Marksman")          # (its arrows crit more often, and harder)
		stats.crit_chance += MARKSMAN_CRIT if mm else 0.0
		stats.crit_dmg = MARKSMAN_CRIT_DMG if mm else 1.0
		var melee_mult := stats.weapon_mult           # (the arrow hits with the bow's Damage)
		stats.weapon_mult = Rules.weapon_mult(_ranged_damage)
		var r := stats.roll_damage_elem(e.stats, power, element) if element != "Physical" else stats.roll_damage(e.stats, power, kind == "auto")
		stats.weapon_mult = melee_mult
		stats.crit_chance -= MARKSMAN_CRIT if mm else 0.0
		stats.crit_dmg = 1.0
		stats.auto_hit = kind == "auto"
		e.stats.take_damage(r.amount, r.crit, stats)
		stats.auto_hit = false
		Audio.hit("arrow", r.crit, 0.0, e.surface())
		_enchant_hit(e, "ranged")         # the bow's enchantment
		if kind == "venom_arrow":
			# Venom Arrow's poison: VENOM_POWER of Nature damage rolled now (with the bow's
			# Damage, like the arrow), over POISON_TICKS ticks (15 s).
			stats.weapon_mult = Rules.weapon_mult(_ranged_damage)
			var pv := stats.roll_damage_elem(e.stats, VENOM_POWER, "Nature")
			stats.weapon_mult = melee_mult
			e.stats.add_dot_amount("poison", POISON_TICKS, ceili(float(pv.amount) / POISON_TICKS), stats)
		if has_passive("Concussive Shots"):
			# Every arrow slows its target by 60% for 4 s; more arrows add to the time left (up to
			# CONCUSSIVE_STACKS arrows' worth), never to the slow.
			var left := 0.0
			if e.stats.slow_until > Combatant.now() and e.stats.slow_name == "Concussed":
				left = e.stats.slow_until - Combatant.now()
			e.stats.slow(minf(left + CONCUSSIVE_TIME, CONCUSSIVE_TIME * CONCUSSIVE_STACKS), 0.4, "Concussed")
		e.engage(), en)


## A bow and melee weapons both worn: the last used stays in hand. A melee blow draws the melee
## weapons (the bow put away, not shown: on the back it looked odd), a shot (or a shot being
## cast) the bow (the melee weapons put away, not shown). At first: the bow.
var _melee_out := false


func _weapon_mode_process() -> void:
	if not equipped.has("ranged"):
		_weapon_mode(true)
		return
	if String(casting.get("a", {}).get("id", "")) in SHOTS:
		_melee_out = false
	_weapon_mode(_melee_out)
	# A target come into melee reach in a fight: the melee weapons strike on their own.
	var close := target != null and is_instance_valid(target) and not target.stats.dead and _target_distance() <= _melee_reach(target) + 0.5
	if close and not auto_attacking and stats.in_combat() and target.state == Enemy.State.CHASE:
		auto_attacking = true


func _weapon_mode(melee: bool) -> void:
	_melee_out = melee
	var bow := equipped.has("ranged")
	model.hide_held("bow", melee and bow)             # (neither is shown on the back)
	model.hide_held("weapon", bow and not melee)
	model.hide_held("offhand", bow and not melee)


## Shadow Form (priest, level 6): a stance, on until pressed again (a very long buff).
const SHADOWFORM_TIME := 1.0e7
const CHEETAH_SPEED := 1.4            ## Aspect of the Cheetah: movement speed
const CHEETAH_STAMINA := 0.1          ## and the sprint stamina it costs


const DARK_WARD_GUARD := 0.1          ## less damage taken while Ward of Darkness holds


## Out of Shadow Form: his Ward of Darkness goes with it.
func _leave_shadowform() -> void:
	stats.buffs.erase("shadowform")
	if stats.has_buff("ward_of_darkness"):
		stats.buffs.erase("ward_of_darkness")
		stats.absorb = 0
		stats.absorb_reflect = 0.0


## Into Shadow Form (cast, or a save made in it: Game, main): its buff, the light's shields off,
## the darkness over him.
func shadowform_on() -> void:
	stats.add_buff("shadowform", SHADOWFORM_TIME, {"dark": 1.1, "dmg_taken": 1.0 - SHADOWFORM_GUARD})
	stats.absorb = 0
	stats.absorb_reflect = 0.0
	stats.dots.erase("renewal")
	SpellFx.ShadowForm.start(self, stats)
const SHADOWFORM_HEAL := 0.25
const SHADOWFORM_GUARD := 0.15        ## less damage taken in Shadow Form
const HOLY_FIRE_SHARE := 0.5          ## Holy Fire: of a Holy spell hit, burning on after it
const HOLY_FIRE_TICKS := 2           ## ... over 2 ticks of 3 s (6 s)
const SHADOWFORM_CRIT := 0.25          ## + crit chance of his Dark spells in Shadow Form (Combatant.roll_spell)
const MIND_FLAY_BLUE := Color(0.35, 0.6, 1.0)
const MIND_FLAY_SLOW := 0.3            ## Mind Flay: the target moves at 30% of its speed


const SUFFERING_BELOW := 0.3          ## of the target's health: under it Suffering does double damage
## Mind Rot (priest passive, level 12): every Dark attack of his (Mind Blast, Suffering, each hit of Mind Flay, a
## cast of Mind Pain; not its ticks, nor the ones Dark Domain gives) adds a stack that raises the Dark
## damage the enemy takes, and renews the time of them all.
const ROT_TAKEN := 0.03
const ROT_STACKS := 99
const ROT_TIME := 15.0


func _mind_rot(e: Enemy) -> void:
	if not has_passive("Mind Rot") or e.stats.dead or e.controller != null:
		return
	var n := mini(ROT_STACKS, int(e.stats.buffs.get("mind_rot", {}).get("charges", 0)) + 1)
	e.stats.add_buff("mind_rot", ROT_TIME, {"dark_taken": 1.0 + ROT_TAKEN * n, "charges": n, "debuff": true})


## In Shadow Form, Dark damage dealt heals him by SHADOWFORM_HEAL of it (`dealt`: what the hit
## took off; Mind Pain's ticks: Combatant).
func _shadow_heal(dealt: int) -> void:
	if dealt <= 0 or not stats.has_buff("shadowform") or stats.dead:
		return
	var amt := roundi(dealt * SHADOWFORM_HEAL)
	if amt > 0 and stats.hp < stats.max_hp:
		stats.heal(amt)
		World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % amt, Color(0.7, 0.5, 1.0), 26, self)


## Inner Fire (priest passive, level 6): entering combat blesses him: all damage dealt +10%, damage
## taken -10%, for INNER_FIRE_CHARGES hits taken (Combatant.take_damage spends them); holy flames
## burn round him while it lasts (SpellFx.InnerFire). A new fight renews it.
const INNER_FIRE_CHARGES := 20
var _inner_was_combat := false


func _inner_fire_process() -> void:
	var fight := stats.in_combat() and not stats.dead
	if fight and not _inner_was_combat and has_passive("Inner Fire"):
		stats.add_buff("inner_fire", 600.0, {"damage": 1.1, "dmg_taken": 0.9, "charges": INNER_FIRE_CHARGES})
		SpellFx.InnerFire.start(self, stats)
		Audio.sfx("magic", -6.0, 1.3)
		World.float_text(global_position + Vector3(0, 2.4, 0), "Inner Fire", Color(1.0, 0.85, 0.45), 32, self)
	elif not fight and _inner_was_combat:
		stats.buffs.erase("inner_fire")      # the fight over: the blessing goes with it
	_inner_was_combat = fight


## Shaman: his totems (Totem), every slotted one put down when a fight starts, each at a random
## spot round him; gone when it ends. One destroyed rises again Totem.BACK s later. The slots hold
## one of each school (totem_loadout).
const TOTEM_SPREAD := 1.0
var _totem_fight := false
var _totem_back := {}               ## a destroyed totem -> when it rises again (Totem)


func _totem_process() -> void:
	var fight := stats.in_combat() and not stats.dead
	_totems = _totems.filter(func(n): return is_instance_valid(n) and not n.is_queued_for_deletion())
	for n in _totems:
		if not fight or not has_totem(n.kind):
			n.vanish()
	if fight != _totem_fight:
		_totem_back.clear()
		if fight:
			for name: String in totem_loadout:
				_totem_back[name] = Combatant.now() + randf() * TOTEM_SPREAD
	_totem_fight = fight
	if not fight:
		return
	# Each at a moment of its own within TOTEM_SPREAD s of the fight's start, one chosen in the
	# middle of it at once; a destroyed one when its time has come (_totem_back).
	var rose := false
	for name: String in totem_loadout:
		if not has_totem(name) or Combatant.now() < float(_totem_back.get(name, 0.0)) \
				or _totems.any(func(n): return n.kind == name and not n.stats.dead):
			continue
		_totem_back.erase(name)
		_totems.append(Totem.place(self, name, _totem_spot(name)))
		if OS.get_cmdline_user_args().has("--totem-log"):
			print("TOTEMRISE %s at %.2f" % [name, Combatant.now()])      # test
		rose = true
	if rose:
		Audio.sfx("magic", -6.0)


## A free spot within Totem.SPOT m: on the ground he stands on (a floor, a bridge), nothing
## between, clear of walls and props, not in deep water, not on him or another totem; the fire totem
## with his target in its sight. Hemmed in, nearer to him and to each other; at worst at his feet.
func _totem_spot(totem := "") -> Vector3:
	var space := get_world_3d().direct_space_state
	var last := global_position
	var room := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	room.shape = ball
	room.exclude = [get_rid()]
	room.collision_mask = 1
	for i in 40:
		var a := randf() * TAU
		var d := lerpf(1.3 if i < 25 else 0.8, Totem.SPOT if i < 25 else 2.5, sqrt(randf()))
		var at := global_position + Vector3(cos(a) * d, 0, sin(a) * d)
		var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.6, 0), at - Vector3(0, 2.5, 0), 1, [get_rid()])
		var hit := space.intersect_ray(down)
		at.y = float(hit.position.y) if hit else World.height_at(at.x, at.z)
		if absf(at.y - global_position.y) > 1.5:
			continue
		var from := global_position + Vector3(0, 1.0, 0)
		var to := at + Vector3(0, 1.0, 0)
		if World.dungeon:
			if not World.dungeon.open_between(from, to) or not World.dungeon.can_stand(at):
				continue
		elif not space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, [get_rid()])).is_empty():
			continue
		room.transform.origin = at + Vector3(0, 0.65, 0)
		if not space.intersect_shape(room, 1).is_empty():
			continue
		var water: float = World.zones.water_level(at.x, at.z) if World.zones and not World.dungeon else NAN
		if not is_nan(water) and water > at.y + 0.6:
			continue
		last = at
		if i < 30 and Totem.school(totem) == "fire" and is_instance_valid(target) and target is Enemy \
				and not in_sight(at + Vector3(0, 0.3, 0), target):
			continue
		if _totems.all(func(n): return n.global_position.distance_to(at) > (1.4 if i < 25 else 0.8)):
			return at
	return last


## Spirit Wolf (shaman perk, level 4): sprinting he is a ghostly wolf (SpiritWolf), WOLF_SPEED as
## fast as a sprint on foot at WOLF_STAMINA of the stamina; himself again the moment the sprint
## ends (a stop, a stun, deep water, no stamina left, death). Out of combat only: the first blow
## given or taken turns him back, sprinting on as anyone. As a wolf he can't use his abilities.
const WOLF_NO_SPELLS := "Not as a spirit wolf"
const WOLF_SPEED := 1.5
const WOLF_STAMINA := 0.3
var wolf := false
var _wolf: SpiritWolf


func _wolf_allowed() -> bool:
	return has_passive("Spirit Wolf") and not stats.in_combat()


func _set_wolf(on: bool) -> void:
	if on == wolf:
		return
	wolf = on
	model.visible = not on
	_shown_fade = -1.0                 # (the other body see-through too, the camera close up)
	if _wolf == null:
		_wolf = SpiritWolf.new()
		add_child(_wolf)
		model.anim.shot_started.connect(_wolf.act)       # (his blows and spells: the wolf's lunge and bite)
	_wolf.show_wolf(on)


## Druid Bear Form: the hero becomes a bear (melee, Defense ×2, uses Magic as Attack), heals
## 25% on shifting. Shifting back restores the druid.
func _set_bear(on: bool) -> void:
	bear = on
	model.visible = not on
	_shown_fade = -1.0                 # (the other body see-through too, the camera close up)
	if on:
		if _bear_model == null:
			# The rigged bear with its clips (tools/build_creatures.sh), played like a bear
			# enemy's (CreatureAnim): it stood stiff, only bobbing up and down.
			var path := "res://assets/creatures/bear_rig.glb"
			if not ResourceLoader.exists(path):
				path = "res://assets/creatures/bear.glb"
			_bear_model = load(path).instantiate()
			_bear_model.rotation.y = PI
			add_child(_bear_model)
			_bear_anim = CreatureAnim.attach(_bear_model, path)
		_bear_model.visible = true
		if _bear_anim:
			_bear_anim.reset()                # (back on its feet after a death in it)
		stats.add_buff("bear_form", 3600.0, {"defense": 2.0})
		stats.attack = stats.magic
		stats.weapon_mult = Rules.weapon_mult(Rules.weapon_ref(stats.level))   # claws: like a same-level weapon
		stats.swing_time = 2.0
		stats.heal(roundi(stats.max_hp * 0.25))
		auto_attacking = target != null
		World.float_text(global_position + Vector3(0, 2.2, 0), "Bear Form", Color(0.7, 0.5, 0.3), 40, self)
	else:
		if _bear_model:
			_bear_model.visible = false
		stats.buffs.erase("bear_form")
		stats.recompute()
		stats.swing_time = CLASSES[cls].swing
		auto_attacking = false
	Audio.sfx("stat_up")


func _ambush() -> float:
	return 1.5 if _from_stealth() else 1.0


## Into stealth (on) or out of it, the look with it.
func _set_stealth(on: bool) -> void:
	stealthed = on
	if stealthed:
		auto_attacking = false            # (left on, the next swing broke the stealth again)
	if model.mat:
		model.mat.set_shader_parameter("stealth", 1.0 if stealthed else 0.0)
	_show_fade()
	model.set_smoke(stealthed)
	model.set_sneak(stealthed and camp == null)      # sitting at the fire: the crouch when he gets up
	message.emit("Stealth" if stealthed else "")


## Whether the hit being made opens from stealth (an ability out of stealth, or an
## auto-attack swing while still stealthed): +50% (_ambush) and always a critical hit.
var _opener := false


func _from_stealth() -> bool:
	return stealthed or _opener


## The time between auto-attack swings: Combat Specialization (rogue, level 2) swings 15% faster
## (each blow as strong: more damage a second).
func _swing() -> float:
	return stats.swing_time / (1.15 if has_passive("Combat Specialization") else 1.0) / (MONGOOSE_HASTE if stats.has_buff("mongoose_bite") else 1.0) \
		/ stats.buff_mult("attack_speed")                # (Grace of Air Totem, Bloodlust)


func _break_stealth() -> void:
	if stealthed:
		stealthed = false
		if has_passive("Master of Subtlety"):
			stats.add_buff("subtlety", 5.0, {"damage": 1.3})     # (rogue, level 6) out of the shadows: +30% damage for 5 s
		if model.mat:
			model.mat.set_shader_parameter("stealth", 0.0)
		_show_fade()
		model.set_smoke(false)
		model.set_sneak(false)
		if not has_passive("Master of Subtlety"):          # (it takes the cooldown away)
			cooldowns["stealth"] = Combatant.now() + 6.0


func _enrage() -> float:
	return 1.25 if stats.has_buff("enrage") else 1.0


signal hint(text: String)            ## a tip shown once, a bit longer than a message
var tips_shown := {}                 ## tip id -> true (saved)
var _was_fighting := false
var _combat_check_at := 0.0


## Combat lasts while a living enemy is after the hero, however long since the last blow (no
## health coming back by itself meanwhile: Combatant), and ends as soon as none is: after the
## last kill, Charge and camping are free again. A short grace after a hit, while a missile is
## on its way or the struck enemy turns to fight.
func _combat_end_check(t: float) -> void:
	if t < _combat_check_at or not stats.in_combat():
		return
	_combat_check_at = t + 0.25
	if t - stats.last_combat < 1.0:
		return
	for e in World.enemies:
		if e.state == Enemy.State.CHASE and not e.stats.dead and e.controller == null:     # (one of his under Mind Control: not against him)
			if e.guard_foe == null or e.guard_foe is Totem:
				stats.mark_combat()           # still after the hero: still fighting
			return
	stats.last_combat = -100.0


## Mind Control (priest, level 7): the enemies fighting for him. When his fight is over they are
## let go (and walk home); a dead one or one let go drops off the list.
var controlled: Array = []
func _mc_process() -> void:
	if controlled.is_empty():
		return
	if not stats.in_combat() or stats.dead:
		for e in controlled:
			if is_instance_valid(e):
				e.release_control()
		controlled.clear()
		return
	controlled = controlled.filter(func(e): return is_instance_valid(e) and e.controller == self)

## Tips for a new hero: after the first fight, how to rest.
func _tips_process() -> void:
	var fighting := stats.in_combat()
	if _was_fighting and not fighting and kills > 0 and not tips_shown.has("camp") and not stats.dead:
		tips_shown["camp"] = true
		hint.emit("Tip: press C to camp and recover your health%s." % (" and mana" if stats.uses_mana else (" and energy" if stats.uses_energy else "")))
	_was_fighting = fighting


func _combat_process(t: float) -> void:
	_charges_process(t)
	_combat_end_check(t)
	_mc_process()
	_tips_process()
	if stats.has_buff("water_shield") and Combatant.now() >= _water_tick_at:
		_water_tick_at += WATER_TICK
		stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * WATER_REGEN)
		if OS.get_cmdline_user_args().has("--dmg-log"):
			print("SHIELD water beat at %.1f: mana %.1f" % [Combatant.now(), stats.mana])      # test
	if cls == "shaman":
		_thunder_process()
	if cls == "paladin":
		_crusade_absolve()
	if _weapon_look != "":
		_show_enchants()                 # (gone with death: the look goes)
	if weapon_enchant != "":
		_keep_enchant()
	if aura != "":
		_keep_aura()
	if stats.has_buff("seal_of_wisdom") and Combatant.now() >= _wisdom_tick_at:
		_wisdom_tick_at += WISDOM_TICK
		_wisdom_mana(WISDOM_REGEN, "beat")
	# Demon Armor (warlock, level 4): regenerates 1% max HP every 3 s, always (in combat or not).
	if has_passive("Demon Armor") and not stats.dots.has("demon_armor"):
		stats.add_dot("demon_armor", 9.0, 0.01, stats, true)
	# Survivalist (hunter, level 10): the same, 1% of max health every 3 s.
	if has_passive("Survivalist") and not stats.dots.has("survivalist"):
		stats.add_dot("survivalist", 9.0, 0.01, stats, true)
	_imp_process(t)
	_apocalypse_process(t)
	_domination_process(t)
	_domain_process()
	_wings_process()
	if target and (target.stats.dead or not target.visible):
		set_target(null)
	if target:
		_ring.visible = true
		_ring.global_position = target.global_position
		var s: float = float(target.data.radius) * 1.6 + 0.4
		if target is Sandworm:
			s = 5.6                       # (outside the heap round its hole)
		_ring.size = Vector3(s * RING_OUT * 2.0, s * RING_OUT * 2.0 + 0.6, s * RING_OUT * 2.0)      # (as deep: slopes up to 45 degrees)
	else:
		_ring.visible = false
	_totem_process()
	_inner_fire_process()
	_spirit_process(get_physics_process_delta_time())
	if stats.in_combat():
		_combo_t = t
	elif combo > 0 and t - _combo_t > COMBO_KEEP:
		combo = 0                         # COMBO_KEEP s after the fight
	if has_passive("Juggernaut") and stats.in_combat():
		# Juggernaut: 1 rage per second while fighting.
		var dt := clampf(t - _jugg_t, 0.0, 0.5)
		stats.rage = minf(100.0, stats.rage + dt)
	if has_passive("Second Wind") and not stats.dead and (stats.stunned() or t < stats.root_until or t < stats.slow_until):
		# Second Wind: SECOND_WIND_RAGE rage a second while held (stunned, rooted, slowed).
		stats.rage = minf(100.0, stats.rage + SECOND_WIND_RAGE * clampf(t - _jugg_t, 0.0, 0.5))
	_jugg_t = t
	if whirling:
		if stats.stunned() or stats.dead:
			_stop_whirl()
		elif t >= _whirl_tick:
			if stats.rage < WHIRL_RAGE:
				_stop_whirl()
			else:
				stats.rage -= WHIRL_RAGE
				_whirl_hit()
		return                        # no auto-attack swings while spinning
	if auto_attacking and target and t >= _swing_at and not stats.stunned() and casting.is_empty():
		if _target_distance() <= _melee_reach(target) and _facing_target(75.0 if _moving() else 60.0):
			_swing_at = t + _swing()
			if _dual_wield() and _off_swing_at < t + 0.2:
				_off_swing_at = t + _swing() * 0.5      # the off hand between the main's swings
			stats.auto_hit = true
			_melee_hit(Rules.swing_power(stats.swing_time), _next_attack, 1.0)
			stats.auto_hit = false
			# Two slashes, then a thrust, then again.
			_next_attack = {"attack1": "attack2", "attack2": "attack3"}.get(_next_attack, "attack1")
			if has_passive("Master of Arms") and randf() < MASTER_EXTRA:
				get_tree().create_timer(EXTRA_DELAY, false).timeout.connect(_extra_attack)
	if _dual_wield() and auto_attacking and target and t >= _off_swing_at and not stats.stunned() and casting.is_empty():
		if _target_distance() <= _melee_reach(target) and _facing_target(75.0 if _moving() else 60.0):
			_off_swing_at = t + _swing()
			stats.auto_hit = true
			# With the off-hand weapon's own Damage (in place of the main hand's).
			var main_mult := stats.weapon_mult
			var off_mult := Rules.weapon_mult(_off_damage) if _off_damage > 0.0 else main_mult
			_melee_hit(Rules.swing_power(stats.swing_time) * OFFHAND, "offhand", off_mult / maxf(main_mult, 0.01))
			stats.auto_hit = false


## Master of Arms (warrior, level 9): MASTER_EXTRA of the auto-attacks bring an extra one,
## EXTRA_DELAY s after (a second swing seen), if the target is still there and in reach.
const MASTER_EXTRA := 0.1
const EXTRA_DELAY := 0.3


func _extra_attack() -> void:
	if stats.dead or target == null or not is_instance_valid(target) or target.stats.dead or stats.stunned() or not casting.is_empty():
		return
	if _target_distance() > _melee_reach(target) + 0.5:
		return
	World.float_text(World.text_point(target), "Extra attack", Color(0.85, 0.9, 1.0), 28, target)
	stats.auto_hit = true
	_melee_hit(Rules.swing_power(stats.swing_time), _next_attack, 1.0)
	stats.auto_hit = false
	_next_attack = {"attack1": "attack2", "attack2": "attack3"}.get(_next_attack, "attack1")


## Combat Specialization (rogue, level 2): energy back when an attack is dodged (20) and for a
## kill (40).
func _combat_spec(gain: float) -> void:
	if has_passive("Combat Specialization") and stats.uses_energy:
		stats.energy = minf(100.0, stats.energy + gain)


## A weapon in the off hand (and not a bear): both hands strike.
func _dual_wield() -> bool:
	return not bear and Items.weapon_damage(equipped.get("off", {})) > 0


## One Whirlwind sweep: every live enemy within reach takes a hit (no rage from these hits).
func _whirl_hit() -> void:
	_whirl_tick = Combatant.now() + 1.0
	stats.mark_combat()
	var a := ability_by_id("whirlwind")
	var hit := false
	for e in World.enemies:
		if e.stats.dead or not e.visible:
			continue
		if e.global_position.distance_to(global_position) > WHIRL_RADIUS + float(e.data.radius):
			continue
		if not in_sight(global_position, e):
			continue
		var r := stats.roll_damage(e.stats, float(a.power), false, _enrage())
		e.stats.take_damage(r.amount, r.crit, stats)
		_sudden_death(e)
		e.engage()
		Audio.hit(weapon_sound(), r.crit, -2.0, e.surface())
		hit = true
	Audio.sfx("miss", -6.0 if hit else -2.0)       # the blade's whoosh


const WHIRL_LOCK := 2.0           ## s after starting Whirlwind before a press can stop it
var _whirl_started := -100.0


func _stop_whirl() -> void:
	if whirling:
		_unwinding = true
	whirling = false


## Struck without a target: the attacker becomes the target.
func _on_attacked(source: Combatant) -> void:
	if (target == null or target.stats.dead) and source.body is Enemy and not source.dead:
		set_target(source.body)


func _on_damaged(amount: int, crit: bool, source: Combatant) -> void:
	_break_stealth()
	_shields_struck(amount, source)
	_retribution_struck(amount, source)
	if has_passive("Improved Blink") and not stats.ticking and source and source.body is Enemy and randf() < 0.2:
		cooldowns.erase("blink")          # Improved Blink (mage perk, level 8): a hit may make Blink ready
	if not stats.ticking:
		break_camp()              # direct hits only: poison, bleeding etc. don't end the rest
		if bear and _bear_anim and amount > 0:
			_bear_anim.shot("hit")        # the bear flinches
	# Thorns (druid, level 4): a melee hit hurts the attacker for 7% of the druid's max HP.
	if has_passive("Thorns") and not stats.reflected and source and source.body is Enemy and not source.dead:
		var e := source.body as Enemy
		if not e.data.has("ranged") and e.global_position.distance_to(global_position) < 5.0:
			source.reflect(maxi(1, ceili(stats.max_hp * 0.07)), stats)
	# Thrill of the Hunt (hunter perk, level 5): a melee hit taken gives +40% movement speed for
	# THRILL_TIME s (renewed by the next), sprinting at a fifth of the stamina, to get out of reach.
	if has_passive("Thrill of the Hunt") and not stats.ticking and source and source.body is Enemy and not source.dead:
		var te := source.body as Enemy
		if not te.data.has("ranged") and te.global_position.distance_to(global_position) < 5.0:
			stats.add_buff("thrill_of_the_hunt", THRILL_TIME, {"speed": 1.4})
	World.float_text(global_position + Vector3(0, 2.0, 0), "-%d" % amount, Color(1, 0.3, 0.25), 60 if crit else 44, self, crit)
	# Enrage (level 3): a crit taken, or 30% on any hit, gives +25% damage for 12 s.
	if has_passive("Enrage") and (crit or randf() < 0.3):
		stats.add_buff("enrage", 12.0, {})
	# (and SECOND_WIND_RAGE rage a second under crowd control, above)
	# Second Wind (level 8): 30% (crits always) to heal 4% max HP every 3 s for 9 s.
	if has_passive("Second Wind") and (crit or randf() < 0.3):
		stats.add_dot("second_wind", 9.0, 0.03, stats, true)
	# Dazed: a melee blow from behind by an enemy, 30%: half speed for 4 s (like WoW's daze; no
	# spell, arrow or shot does it: Combatant.melee_hit). An
	# enemy below the hero's level dazes less often: 10% less of that chance a level (none at 10).
	# Never while Whirlwinding (spinning, there is no behind).
	var below := maxi(0, stats.level - source.level) if source else 0
	var blow := not stats.ticking and source != null and source.melee_hit and source.body is Enemy
	if stats.has_buff("aspect_cheetah") and blow and amount > 0:
		stats.slow(DAZE_TIME, 0.5, "Dazed")       # Aspect of the Cheetah: every melee blow dazes
	elif blow and not whirling and randf() < 0.3 * maxf(0.0, 1.0 - 0.1 * below):
		var from := source.body.global_position - global_position
		if from.dot(-global_transform.basis.z) < 0.0:
			stats.slow(DAZE_TIME, 0.5, "Dazed")
	if randf() < 0.25:
		model.anim.play_shot("hit")
	# Dark Ward (warlock, level 10): a melee attacker that hits is cursed (Curse of Weakness),
	# unless it carries his Curse of Exhaustion (one curse at a time: his own choice stays).
	if has_passive("Dark Ward") and amount > 0 and source and source.body is Enemy and not source.dead:
		var de := source.body as Enemy
		if not de.data.has("ranged") and de.global_position.distance_to(global_position) < 5.0 and not _exhausted(source):
			_curse(source, "curse_of_weakness")


## A curse of the warlock's on `st` (curse_of_weakness, curse_of_exhaustion), the other one of
## his on it ending: one at a time on a target.
func _curse(st: Combatant, id: String) -> void:
	if id == "curse_of_exhaustion":
		st.buffs.erase("curse_of_weakness")
		st.slow(EXHAUSTION_TIME, EXHAUSTION_SLOW, "Curse of Exhaustion")
	else:
		if _exhausted(st):
			st.slow_until = 0.0
		st.add_buff("curse_of_weakness", 30.0, {"attack": 0.75})


static func _exhausted(st: Combatant) -> bool:
	return st.slow_name == "Curse of Exhaustion" and Combatant.now() < st.slow_until


## The hunter's beast (level 6: Tame Beast, Call, Dismiss, Revive, Abandon Beast): one at a time,
## a wild beast tamed in a 5 s cast. It is an Enemy under his control for good (Enemy.make_pet):
## out (at his side), dismissed (gone till called) or dead (till revived); saved with the hero
## (pet_kind, pet_state, pet_hp). Wherever he goes it comes along (into dungeons, to the town
## he wakes in), and it takes his level and his gear's stats as they change.
const TAMEABLE := ["wolf", "snow_wolf", "dire_wolf", "boar", "bear", "spider", "scorpion", "scarab",
	"sand_snake", "cobra", "crab", "gryphon"]
const PET_REVIVE_HP := 0.5          ## of its health, revived
const PET_CATCH_UP := 35.0          ## m: farther (a teleport, a dungeon door) it is brought to him
var pet: Enemy
var pet_kind := ""                  ## the beast's kind (EnemyData), "" none
var pet_state := ""                 ## "out", "dismissed", "dead"
var _bear_trap: BearTrap          ## the hunter's Bear Trap on the ground (one at a time)
var pet_hp := 1.0                   ## its health (share) while not out, and in the save
const PET_REGEN := 0.1              ## the beast's health back per second out of combat
var _pet_sync := 0.0
var _pet_level := -1
var _pet_gear := {}


func _pet_name() -> String:
	return String(EnemyData.get_kind(pet_kind).get("name", "beast")).to_lower() if pet_kind != "" else "beast"


## Why a beast ability can't be used now ("" if it can, or for other abilities).
func _pet_problem(a: Dictionary) -> String:
	match a.id:
		"tame_beast":
			if pet_kind != "":
				return "You already have a beast"
			if target == null or target.stats.dead:
				return "No target"
			if not target.kind in TAMEABLE or target.champion != "" or target.rank != "" or target.controller != null or target.summoned:
				return "Can't tame that"
			if target.stats.level > stats.level:
				return "Too strong to tame"
		"call_beast":
			if pet_kind == "":
				return "You have no beast"
			if pet_state == "dead":
				return "Your beast is dead"
			if pet_state == "out":
				return "Your beast is already here"
		"pet_attack":
			if pet_kind == "":
				return "You have no beast"
			if pet_state != "out" or not is_instance_valid(pet) or pet.stats.dead:
				return "Your beast isn't here"
			if target == null or target.stats.dead:
				return "No target"
			if target == pet or target.controller != null or target.is_sheep():
				return "Not a foe"
		"dismiss_beast":
			if pet_kind == "" or pet_state != "out":
				return "No beast to dismiss"
		"abandon_beast":
			if pet_kind == "":
				return "You have no beast"
		"revive_beast":
			if pet_state != "dead":
				return "Your beast isn't dead" if pet_kind != "" else "You have no beast"
			if _fight_on():
				return "Not in combat"
	return ""


## Tame Beast's end: the wild one gone, its tame twin (his level) in its place.
func _tame(e: Enemy) -> void:
	if not is_instance_valid(e) or e.stats.dead:
		return
	pet_kind = e.kind
	var at := e.global_position
	var yaw := e.rotation.y
	e.vanish_tamed()
	_pet_out(at, 1.0)
	pet.rotation.y = yaw
	SpellFx.impact(pet.aim_point(), "Nature", 0.8)
	Audio.sfx("heal", -4.0, 0.8)
	message.emit("You have tamed the %s!" % _pet_name())


## A spot beside the hunter for his beast to appear at.
func _pet_spot() -> Vector3:
	var at := global_position - global_basis.z * 1.5 + global_basis.x * 1.2
	at.y = global_position.y if World.dungeon else World.height_at(at.x, at.z)
	return at


## The beast out at `at` with `frac` of its health (a new body: called or after a load).
func _pet_out(at: Vector3, frac: float) -> void:
	_pet_remove()
	var e := Enemy.new()
	e.setup(pet_kind, stats.level, at)
	e.prepare()
	World.root.add_child(e)
	e.global_position = at
	e.home = at
	World.enemies.append(e)
	e.make_pet(self)
	e.stats.hp = clampi(roundi(e.stats.max_hp * frac), 1, e.stats.max_hp)
	pet = e
	pet_state = "out"
	pet_hp = frac
	_pet_level = -1


## Its body gone from the world (both enemy lists: the dungeon keeps the outdoor one aside).
func _pet_remove() -> void:
	if not is_instance_valid(pet):
		pet = null
		return
	World.enemies.erase(pet)
	if World.dungeon:
		World.dungeon._outdoor_enemies.erase(pet)
	if target == pet:
		set_target(null)
	pet.queue_free()
	pet = null


## Every frame (hunters): out after a load; in the enemy list wherever he is; brought to him
## when left far behind; his level and gear passed on; its death noticed.
func _pet_process() -> void:
	if pet_kind == "":
		return
	if pet_state == "out" and not is_instance_valid(pet):
		if is_on_floor() and Engine.get_physics_frames() > 30:
			_pet_out(_pet_spot(), pet_hp)            # (after a load, or its body lost)
		return
	if not is_instance_valid(pet):
		return
	if not World.enemies.has(pet):
		World.enemies.append(pet)
	if pet_state == "out" and pet.stats.dead:
		pet_state = "dead"
		pet_hp = 0.0
		pet._foe = null                  # (the monsters it fought let it go)
		pet.pet_order = null
		message.emit("Your %s has died." % _pet_name())
		return
	if pet_state != "out":
		return
	pet_hp = float(pet.stats.hp) / float(maxi(1, pet.stats.max_hp))
	if OS.get_cmdline_user_args().has("--pet-log") and Engine.get_physics_frames() % 120 == 0:
		if OS.get_cmdline_user_args().has("--pet-die") and Engine.get_physics_frames() > 1400 and not has_meta("pet_died"):
			set_meta("pet_died", true)
			pet.stats.take_damage(pet.stats.hp, false, null)      # test: the beast falls (once)
		if OS.get_cmdline_user_args().has("--pet-attack") and Engine.get_physics_frames() > 800 and not has_meta("pet_sent"):
			var idle: Enemy = null
			for e: Enemy in World.enemies:
				if e != pet and e.controller == null and not e.stats.dead and e.state == Enemy.State.IDLE and e.visible \
						and (idle == null or e.global_position.distance_to(global_position) < idle.global_position.distance_to(global_position)):
					idle = e
			if idle:
				set_meta("pet_sent", true)
				idle.global_position = global_position + (idle.global_position - global_position).normalized() * 20.0     # (test: within reach)
				set_target(idle)
				use_ability(slot_of("pet_attack") + 1)      # test: Pet Attack on a bystander
				print("PET ATTACK sent at %s (state %d, %.1f m)" % [idle.kind, idle.state, idle.global_position.distance_to(global_position)])
		if OS.get_cmdline_user_args().has("--pet-switch") and Engine.get_physics_frames() > 240 and not has_meta("pet_switched") and is_instance_valid(pet._foe):
			# Test: the hero targets another enemy in the fight, the one farthest from the beast.
			var far: Enemy = null
			for e: Enemy in World.enemies:
				if e != pet and e != pet._foe and e.controller == null and not e.stats.dead and e.visible and e.global_position.distance_to(global_position) < 60.0 \
						and (far == null or e.global_position.distance_to(pet.global_position) > far.global_position.distance_to(pet.global_position)):
					far = e
			if far:
				set_meta("pet_switched", true)
				var away := (far.global_position - pet.global_position)
				away.y = 0.0
				far.global_position = pet.global_position + (away.normalized() if away.length() > 0.1 else Vector3.RIGHT) * 25.0     # (test: well out of its reach)
				far.engage()
				set_target(far)
				print("PET SWITCH hero targets %s#%d, %.1f m from the beast (its foe %s#%d)" % [far.kind, far.get_instance_id() % 1000, far.global_position.distance_to(pet.global_position), pet._foe.kind, pet._foe.get_instance_id() % 1000])
		print("PET %s level %d hp %d/%d atk %.0f def %.0f swing %.2f dist %.1f foe %s#%d state %d" % [pet_kind, pet.stats.level, pet.stats.hp, pet.stats.max_hp, pet.stats.attack, pet.stats.defense, pet.stats.swing_time, pet.global_position.distance_to(global_position), pet._foe.kind if is_instance_valid(pet._foe) else "-", pet._foe.get_instance_id() % 1000 if is_instance_valid(pet._foe) else 0, pet.state])     # test
		var chasing := World.enemies.filter(func(e): return e.state == Enemy.State.CHASE and not e.stats.dead and e.controller == null).map(func(e): return "%s@%.0fm" % [e.kind, e.global_position.distance_to(global_position)])
		print("PET COMBAT hero %s (%.1f s) pet %s chasing %s" % [stats.in_combat(), Combatant.now() - stats.last_combat, pet.stats.in_combat(), chasing])     # test
	var off := pet.global_position - global_position
	if Vector2(off.x, off.z).length() > PET_CATCH_UP or absf(off.y) > 8.0:
		var at := _pet_spot()
		pet.global_position = at
		pet.home = at
	var t := Combatant.now()
	if t >= _pet_sync:
		_pet_sync = t + 1.0
		# Out of the fight the beast heals fast: PET_REGEN of its max health a second (set
		# quietly, not as heals: no green number every second over its head).
		if not _fight_on() and not pet.stats.in_combat() and pet.stats.hp < pet.stats.max_hp:
			pet.stats.hp = mini(pet.stats.max_hp, pet.stats.hp + maxi(1, roundi(pet.stats.max_hp * PET_REGEN)))
		pet.stats.taken_mult = Enemy.BEAST_GUARD if has_passive("Beast Master") else 1.0     # (level 10: slotted or not)
		if stats.level != _pet_level or stats.gear != _pet_gear:
			_pet_level = stats.level
			_pet_gear = stats.gear.duplicate()
			pet.sync_pet()


## Imp Swarm (warlock, level 12): in combat an imp comes every IMP_EVERY s (the first at
## once), at most IMP_MAX at a time, each for Imp.LIFE s (Imp).
const IMP_EVERY := 5.0
const IMP_MAX := 3
var _imps: Array[Imp] = []
var _imp_next := 0.0


func _imp_process(t: float) -> void:
	if stats.dead or not has_passive("Imp Swarm") or not _fight_on():
		return                            # (the timer keeps running: a gap of a moment, the bolt in flight, doesn't summon at once)
	_imps = _imps.filter(func(i): return is_instance_valid(i) and not i.is_queued_for_deletion())
	if t >= _imp_next:
		_imp_next = t + IMP_EVERY
		if _imps.size() < IMP_MAX:
			_imps.append(Imp.summon(self))


## A fight is on: the hero in combat (his spell hit, or he was hit) or an enemy after him. A spell
## still being cast doesn't count: the fight starts when it goes through.
func _fight_on() -> bool:
	if stats.in_combat():
		return true                   # (a spell only being cast doesn't start it: its hit does)
	for e in World.enemies:
		if e.state == Enemy.State.CHASE and not e.stats.dead and e.guard_foe == null and e.controller == null:
			return true
	return false


## Fel Stamina (warlock perk, level 3): sprinting with the stamina run out, health is spent for
## more: 2% of max health for 5% stamina, a step at a time, never below FEL_FLOOR of max health
## (sprinting doesn't kill him). Not damage: no fight starts from it. And the stamina bar holds
## FEL_POOL as much (stamina_pool): a full sprint lasts 20% longer.
const FEL_HP := 0.02
const FEL_STAMINA := 0.05
const FEL_FLOOR := 0.1
const FEL_POOL := 1.2


## How much the stamina bar (0..1) holds, a plain one 1: it empties over STAMINA_TIME times this
## and fills at the same pace a second as a plain one (so a bigger one never has less in it).
func stamina_pool() -> float:
	return FEL_POOL if has_passive("Fel Stamina") else 1.0


func _fel_stamina() -> void:
	if stamina > 0.01 or not has_passive("Fel Stamina") or stats.dead:
		return
	var cost := maxi(1, ceili(stats.max_hp * FEL_HP))
	if stats.hp - cost < stats.max_hp * FEL_FLOOR:
		return
	stats.hp -= cost
	stamina += FEL_STAMINA
	World.float_text(global_position + Vector3(0, 2.0, 0), "-%d" % cost, Color(0.55, 0.85, 0.3), 26, self)


## The warlock's damage over time: id -> [ticks (of Combatant.TICK s), spell power per tick,
## drains (heals the warlock by as much)]. Dark spell damage like a bolt's, rolled once when it
## lands (a share of the target's max health made big enemies melt as fast as small ones).
## Damage tuned per spell, on the whole roll (a change of power alone moved little: the damage
## formula's flat part outweighs a small power's). Tooltips: the {spell:P:Element:M} tokens.
const SPELL_DAMAGE := {"mind_blast": 0.975, "mind_flay": 0.975, "mind_pain": 1.3}
const WARLOCK_DOTS := {"wither": [10, 14.0, false], "siphon_life": [5, 12.0, true]}
const PLAGUE_REACH := 10.0         ## m: Plaguebringer spreads to enemies this near the one that died
const PLAGUE_TARGETS := 2


## Poisoned Blade's venom: POISON_POWER of Nature damage (rolled now, like a hit) over
## POISON_TICKS ticks; it took a share of the target's health (a boss lost hundreds a tick).
const POISON_POWER := 120.0
const POISON_TICKS := 5


func _poison_blade(e: Enemy) -> void:
	var r := stats.roll_damage_elem(e.stats, POISON_POWER, "Nature")
	e.stats.add_dot_amount("poison", POISON_TICKS, ceili(float(r.amount) / POISON_TICKS), stats)


## Wither or Siphon Life on `e`, its full duration (cast, or spread by Plaguebringer).
func warlock_dot(e: Enemy, id: String) -> void:
	var d: Array = WARLOCK_DOTS[id]
	var per_tick: int = stats.roll_spell(e.stats, float(d[1]), "Dark", float(SPELL_DAMAGE.get(id, 1.0))).amount
	e.stats.add_dot_amount(id, int(d[0]), per_tick, stats, bool(d[2]))
	e.engage()


## Mind Pain on `e` (cast, or given by Dark Domain): a set amount a tick, rolled once from
## its power (Magic, the target's Resistance; in Shadow Form its crit chance).
func mind_pain(e: Enemy) -> void:
	var a := ability_by_id("mind_pain")
	# (Mind Rot taken out of the roll: it counts at every tick, as high as it is then)
	var mult: float = SPELL_DAMAGE.mind_pain / e.stats.buff_mult("dark_taken")
	e.stats.add_dot_amount("mind_pain", 8, stats.roll_spell(e.stats, float(a.get("power", 43.0)), "Dark", mult).amount, stats)
	e.stats.dots["mind_pain"].dark = true        # (its ticks heal him in Shadow Form: Combatant)
	SpellFx.MindHead.of(e)                        # (the thorn crown at its head, while it lasts)
	e.engage()


## Plaguebringer (warlock, level 6): an enemy dying with the hero's Wither or Siphon Life on it
## passes each on to up to PLAGUE_TARGETS enemies near it (those in sight of it, the nearest
## first, the ones already fighting before the others), at full duration.
func plague_spread(dead: Enemy, ids: Array) -> void:
	if not has_passive("Plaguebringer") or ids.is_empty():
		return
	var near: Array = World.enemies.filter(func(e: Enemy) -> bool:
		return is_instance_valid(e) and e != dead and not e.stats.dead and e.visible \
			and e.global_position.distance_to(dead.global_position) < PLAGUE_REACH \
			and in_sight(dead.global_position + Vector3(0, 1.0, 0), e))
	near.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		var fa := a.state == Enemy.State.CHASE
		var fb := b.state == Enemy.State.CHASE
		if fa != fb:
			return fa
		return a.global_position.distance_to(dead.global_position) < b.global_position.distance_to(dead.global_position))
	if OS.get_cmdline_user_args().has("--plague-log"):
		print("PLAGUE %s from %s -> %s" % [ids, dead.kind, near.slice(0, PLAGUE_TARGETS).map(func(e): return "%s %s" % [e.kind, e.global_position.distance_to(dead.global_position)])])     # test
	for e: Enemy in near.slice(0, PLAGUE_TARGETS):
		for id: String in ids:
			warlock_dot(e, id)
		SpellFx.impact(e.global_position + Vector3(0, 1.0, 0), "Dark", 0.8)
		World.float_text(World.text_point(e), "Plaguebringer", Color(0.6, 0.9, 0.4), 26, e)


## Who killed the hero, for the message and the banner: a champion or boss by name, anything
## else "a Goblin Brute"; "" for none (a fall, lava).
var slain_by := ""


static func killer_name(killer: Combatant) -> String:
	if killer == null or not (killer.body is Enemy):
		return ""
	var e := killer.body as Enemy
	if e.champion != "":
		return e.champion
	var n := String(e.data.name)
	return ("an " if n.substr(0, 1).to_lower() in ["a", "e", "i", "o", "u"] else "a ") + n


func _on_died(killer: Combatant) -> void:
	slain_by = killer_name(killer)
	_dead_at = Combatant.now()
	auto_attacking = false
	_end_channel()
	_stop_whirl()
	sprinting = false
	_set_wolf(false)                      # (he falls as himself)
	model.anim.set_move("death")
	if bear and _bear_anim:
		_bear_anim.die()                  # (the bear falls; he wakes as himself: _respawn)
	Audio.sfx("defeat")
	died_falling = slain_by == "" and Combatant.now() - _fell_at < 1.0
	var how := ("You have been slain by %s." % slain_by) if slain_by != "" else ("You fell to your death." if died_falling else "You died.")
	message.emit(how + " You wake up at the last checkpoint…")
	# Death penalty (design/game-design.md, 7): 10% of the money and the XP toward the next level,
	# shown on the spot under the death banner (not later, waking in town).
	deaths += 1
	var lost_money := money - int(money * 0.9)
	var lost_xp := xp
	money -= lost_money
	xp = 0
	var lines: Array = []
	lines.append("Lost %s (10%% of your money)" % Items.money_text(lost_money) if lost_money > 0 else "No money lost")
	lines.append("Lost %d XP (the progress toward level %d)" % [lost_xp, stats.level + 1] if lost_xp > 0 else "No XP lost")
	death_banner.emit.call_deferred(lines)
	stats.last_combat = -100.0
	for e in World.enemies:
		if e.state == Enemy.State.CHASE:
			e._go_home()


var deaths := 0
const DEAD_TIME := 9.0               ## s the hero lies where he fell before waking at his checkpoint


## After DEAD_TIME lying where he fell (the death banner and its losses shown there, _on_died).
func _respawn() -> void:
	if _travelling:
		return
	_travelling = true
	var screen: LoadingScreen = await LoadingScreen.cover(checkpoint, cls)    # (its zone may be unloaded)
	_travelling = false
	stats.revive()
	if bear:
		_set_bear(false)
	if World.dungeon:
		World.dungeon.leave_now()          # out of the dungeon: he wakes at his checkpoint
	global_position = checkpoint
	velocity = Vector3.ZERO
	_dead_at = -1.0
	respawned_at = Combatant.now()
	set_target(null)
	model.anim.set_move("idle")
	saved_point.emit()
	await LoadingScreen.uncover(screen)


var _travelling := false             ## on the way to a zone that is still being built (LoadingScreen)
var kills := 0
var respawned_at := -100.0          ## when the hero last woke at a checkpoint


## Town Teleport (mage, level 7) and Ancestral Recall (shaman, level 10; the spirits of his fathers
## call him home): a 10 s cast, out of combat: a column of light of `element` where he
## stands, the screen dark for a moment, and he steps out of another at his checkpoint (the inn
## of the last town he came into), out of a dungeon too.
func _town_teleport(element: String) -> void:
	SpellFx.beam(global_position, element)
	Audio.sfx("magic", 0.0, 0.8)
	var fade: CanvasLayer = await Dungeon._fade(true)
	if World.dungeon:
		World.dungeon.leave_now()
	var screen: LoadingScreen = await LoadingScreen.cover(checkpoint, cls)     # (its zone may be unloaded)
	global_position = checkpoint
	velocity = Vector3.ZERO
	set_target(null)
	saved_point.emit()
	SpellFx.beam(checkpoint, element)
	Audio.sfx("magic", -4.0, 0.9)
	LoadingScreen.uncover(screen)
	await Dungeon._unfade(fade)


const KILLING_SPREE_TIME := 5.0
var flurries := 0                    ## Blade Flurry's extra hits (counted for the tests)
const BLADE_FLURRY := 0.5            ## chance a melee hit also strikes another enemy nearby
const FLURRY_RANGE := 6.0            ## m from the struck enemy


## Blade Flurry (rogue, level 14): the blow that landed on e strikes the nearest other enemy
## within FLURRY_RANGE m of it too (its own roll, the same power); never one that is sapped,
## gouged or a sheep (it would wake it).
## Blade Flurry (rogue, level 14; BLADE_FLURRY) and Rampage (warrior, level 16; RAMPAGE): a hit
## may strike the nearest other enemy too.
const RAMPAGE := 0.35
const SECOND_WIND_RAGE := 5.0     ## rage a second Second Wind gives while stunned, rooted or slowed


func _blade_flurry(e: Enemy, power: float, extra: float) -> void:
	var chance := BLADE_FLURRY if has_passive("Blade Flurry") else (RAMPAGE if has_passive("Rampage") else 0.0)
	if chance <= 0.0 or randf() >= chance:
		return
	_strike_near(e.global_position, e, power, extra)


## A blow at the nearest enemy but `skip` within FLURRY_RANGE of `at` (Blade Flurry, Rampage).
func _strike_near(at: Vector3, skip: Enemy, power: float, extra: float) -> void:
	var best: Enemy = null
	var bd := FLURRY_RANGE
	for o in World.enemies:
		if o == skip or o.stats.dead or not o.visible or o.is_sheep() or o.stats.has_buff("sap") or o.stats.has_buff("gouge"):
			continue
		var d := o.global_position.distance_to(at)
		if d < bd:
			bd = d
			best = o
	if best == null:
		return
	var r := stats.roll_damage(best.stats, power, false, extra * _enrage())
	best.stats.take_damage(r.amount, r.crit, stats)
	best.engage()
	flurries += 1
	_sudden_death(best)
	Audio.hit(weapon_sound(), r.crit, -4.0, best.surface())


func on_kill(e: Enemy) -> void:
	if e.lamp and is_instance_valid(e.lamp):
		(e.lamp as GoldenLamp).djinn_slain()          # (the golden lamp is his: GoldenLamp)
	SideQuests.on_kill(self, e)                       # (side quests' enemies, the tanner's hides)
	if has_passive("Mass Psychosis") and float(cooldowns.get("mind_control", 0.0)) > Combatant.now():
		cooldowns.erase("mind_control")              # Mass Psychosis: a kill makes Mind Control ready again
	if has_passive("Dark Domain"):
		cooldowns.erase("mind_blast")                # Dark Domain: a kill makes Mind Blast ready again
	cooldowns.erase("suffering")                     # priest: a kill makes Suffering ready again
	cooldowns.erase("absolution")                    # paladin: a kill makes Absolution ready again
	_absolve_at = minf(_absolve_at, Combatant.now() + EXTRA_DELAY)      # ... and Righteous Crusade's own
	if float(cooldowns.get("whirlwind", 0.0)) > Combatant.now():
		# Every kill takes WHIRL_KILL_CD s off Whirlwind's cooldown.
		cooldowns["whirlwind"] = float(cooldowns["whirlwind"]) - WHIRL_KILL_CD
		World.float_text(global_position + Vector3(0, 2.6, 0), "-%d s" % int(WHIRL_KILL_CD), Color(1, 0.8, 0.3), 32, self)
	if float(cooldowns.get("bloodlust", 0.0)) > Combatant.now():
		cooldowns["bloodlust"] = float(cooldowns["bloodlust"]) - BLOODLUST_KILL_CD
		if not stats.has_buff("bloodlust"):          # (while it lasts, the time gained is shown instead)
			World.float_text(global_position + Vector3(0, 2.6, 0), "-%d s" % int(BLOODLUST_KILL_CD), Color(1, 0.35, 0.25), 32, self)
	if float(cooldowns.get("holy_wrath", 0.0)) > Combatant.now():
		cooldowns["holy_wrath"] = float(cooldowns["holy_wrath"]) - WRATH_KILL_CD
		if not stats.has_buff("holy_wrath"):         # (while it lasts, the time gained is shown instead)
			World.float_text(global_position + Vector3(0, 2.6, 0), "-%d s" % int(WRATH_KILL_CD), Color(1, 0.85, 0.4), 32, self)
	if stats.has_buff("holy_wrath"):
		stats.buffs.holy_wrath.until = float(stats.buffs.holy_wrath.until) + WRATH_KILL_TIME
		World.float_text(global_position + Vector3(0, 2.6, 0), "+%d s" % int(WRATH_KILL_TIME), Color(1, 0.85, 0.4), 32, self)
	if stats.has_buff("bloodlust"):
		stats.buffs.bloodlust.until = float(stats.buffs.bloodlust.until) + BLOODLUST_KILL_TIME
		World.float_text(global_position + Vector3(0, 2.6, 0), "+%d s" % int(BLOODLUST_KILL_TIME), Color(1, 0.35, 0.25), 32, self)
	kills += 1
	_combat_spec(40.0)
	if cls == "warrior" and stats.level >= int(ability_by_id("victory_rush").get("level", 5)):
		victory_ready = true                          # warrior (Victory Rush's level): a kill, Victory Rush usable
	if has_passive("Master Marksman") and cooldowns.has("aimed_shot"):
		cooldowns.erase("aimed_shot")                 # hunter (level 10): a killing blow, Aimed Shot ready again
	if has_passive("Survivalist"):
		cooldowns.erase("raptor_strike")              # hunter (level 10): a kill, Raptor Strike and Mongoose Bite ready again
		cooldowns.erase("mongoose_bite")
	if has_passive("Juggernaut"):
		stats.rage = minf(100.0, stats.rage + 15.0)       # warrior (level 4): a kill fires him up (Rampage's until 0.59)
	if has_passive("Rampage"):
		cooldowns.erase("charge")                          # warrior (level 16): a kill, Charge ready again
		# ... and he strikes the nearest other enemy at once (an auto-attack's blow; after this kill
		# is done with: a kill by it strikes on in turn).
		_strike_near.call_deferred(e.global_position, null, Rules.swing_power(stats.swing_time), 1.0)
	if has_passive("Elemental Overload"):
		for id: String in SHOCKS:
			cooldowns.erase(id)                            # shaman (level 14): any kill, the shocks ready again
	_overload_kill(e)
	if has_passive("Judgment of Justice"):
		_hammer_ready("kill")                              # paladin (level 8): a kill, Judgment Hammer ready again
	if has_passive("Commanding Presence"):
		_presence_strike(e, EXTRA_DELAY * 1.7, "kill")     # paladin (level 6): a kill, a Righteous Strike at another enemy
	if has_passive("Stormbringer"):
		_storm_fury(false)                                 # shaman (level 16): a kill, Windfury at another enemy
	if has_passive("Thrill of the Hunt"):
		var back := roundi(stats.max_mana * 0.15)          # hunter (level 5): every kill, 15% of max mana
		stats.mana = minf(stats.max_mana, stats.mana + back)
		World.float_text(World.text_point(self), "+%d mana" % back, Color(0.4, 0.6, 1.0), 32, self)
	if has_passive("Master of the Arcane"):
		# Mage perk (level 2): a killing blow gives back 10% of the mana, Blink is ready again.
		stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * 0.1)
		cooldowns.erase("blink")
	if has_passive("Firestarter") and float(cooldowns.get("blastwave", 0.0)) > Combatant.now():
		cooldowns["blastwave"] = float(cooldowns["blastwave"]) - FIRE_KILL_CD      # mage (level 12): each kill takes 5 s off Blastwave
	if has_passive("Arcane Domination") and stats.buffs.has("arcane_power"):
		# Mage passive (level 14): a killing blow lengthens Arcane Power by 5 s.
		stats.buffs.arcane_power.until = float(stats.buffs.arcane_power.until) + 5.0
		World.float_text(global_position + Vector3(0, 2.6, 0), "+5 s", Color(0.8, 0.6, 1.0), 32, self)
	_soulreaper()
	if has_passive("Master of Subtlety") and float(cooldowns.get("vanish", 0.0)) > Combatant.now():
		cooldowns["vanish"] = float(cooldowns["vanish"]) - 10.0      # rogue (level 6): each kill takes 10 s off Vanish
	if has_passive("Killing Spree"):
		# Rogue (level 12): a kill fills the energy, gives back 5% of health and gives 5 s of +50%
		# speed and +30% damage.
		stats.energy = 100.0
		var hp := roundi(stats.max_hp * 0.05)
		if not stats.dead and stats.hp < stats.max_hp:
			stats.heal(hp)
			World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % hp, Color(0.4, 1, 0.4), 32, self)
		stats.add_buff("killing_spree", KILLING_SPREE_TIME, {"damage": 1.3, "speed": 1.5})
	var gained := Rules.enemy_xp(e.stats.level, stats.level, e.stats.tier)
	var coins := e.stats.level * ({"elite": 8, "champion": 40 if e.champion != "" else 12, "boss": 60}.get(e.stats.tier, 3) as int)
	money += coins
	looted.emit("", Color.WHITE, coins)
	_loot(e)
	if e.rank == "boss" and World.dungeon:
		if World.dungeon.zone.tale:
			World.dungeon.zone.tale.boss_slain(self, int(e.get_meta("boss_index", -1)) == World.dungeon.king_index())
		for q in World.dungeon.boss_killed(e):
			message.emit("%s: complete! Ready to turn in." % q.title)
			Audio.sfx("stat_up")
	if e.farm_i >= 0:
		Farm.pig_killed(e)                 # (the farmers' quest, or their dismay)
	var champ := e.champion if e.rank == "" else ""
	for q in quests.on_kill(e.kind, champ, Quests.champion_key(e).get_slice("|", 0) if champ != "" else ""):
		message.emit("%s: complete! Ready to turn in." % q.title)
		Audio.sfx("stat_up")
	if not quests.active.is_empty():
		quests_changed.emit()
	if gained <= 0:
		return
	_gain_xp(gained)
	if has_passive("Spirit Tap") and stats.uses_mana:
		# Priest perk (level 8): a kill worth XP gives 3% of the mana at once, 10% more over 10 s.
		stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * 0.03)
		stats.add_buff("spirit_tap", SPIRIT_TAP_TIME, {})
		_spirit_left = stats.max_mana * 0.1


## Spirit Tap: the mana still to come back, a tenth of it a second (_spirit_process).
const SPIRIT_TAP_TIME := 10.0
var _spirit_left := 0.0


func _spirit_process(dt: float) -> void:
	if _spirit_left <= 0.0:
		return
	if not stats.has_buff("spirit_tap") or stats.dead:
		_spirit_left = 0.0
		return
	var add := minf(_spirit_left, stats.max_mana * 0.1 / SPIRIT_TAP_TIME * dt)
	_spirit_left -= add
	stats.mana = minf(stats.max_mana, stats.mana + add)


var _board_closed_told := {}         ## zones whose closed board was mentioned (once a session)
var _xp_bits := 0.0                   ## the fractions of XP left over (XP_RATE, outgrown zones)


func _gain_xp(gained: int) -> void:
	# An outgrown zone (ZoneTypes.outgrown) gives a hundredth of the XP: its kills, its lair,
	# its quests (fractions are kept, so it adds up).
	# Every gain at Rules.XP_RATE (and Rules.XP_LATE past level 8).
	var z := World.zones.zone_at(global_position) if World.zones else null
	var rate := Rules.XP_RATE * (ZoneTypes.OUTGROWN_XP if z and ZoneTypes.outgrown(z.difficulty, stats.level) else 1.0)
	if stats.level > Rules.XP_LATE_LEVEL:
		rate *= Rules.XP_LATE
	_xp_bits += gained * rate
	gained = int(_xp_bits)
	_xp_bits -= gained
	if gained <= 0:
		return
	xp += gained
	World.float_text(global_position + Vector3(0, 2.4, 0), "+%d XP" % gained, Color(0.7, 0.5, 1.0), 40, self)
	while xp >= Rules.xp_to_next(stats.level):
		xp -= Rules.xp_to_next(stats.level)
		var hp_frac := float(stats.hp) / stats.max_hp
		stats.setup(stats.level + 1, stats.base)
		stats.hp = roundi(stats.max_hp * maxf(hp_frac, 0.5))
		_level_passives()
		var learned: Array = []
		for ab in abilities():
			if int(ab.level) == stats.level:
				_slot_ability(ab)
				var s := slot_of(ab.id)
				learned.append(("New ability: %s  (key %d)" % [ab.name, s + 1]) if s >= 0 else "New ability: %s  (put it on the bar in the abilities menu, N)" % ab.name)
		for ps: Array in passives():
			if int(ps[0]) == stats.level:
				_slot_passive(ps[1])
				learned.append(("New passive: %s" % ps[1]) if ps[1] in passive_loadout else "New passive: %s  (put it in a passive slot in the abilities menu, N)" % ps[1])
		for tt: Array in totems():
			if int(tt[0]) == stats.level:
				_slot_totem(tt[1])
				learned.append(("New totem: %s" % tt[1]) if tt[1] in totem_loadout else "New totem: %s  (choose it in the abilities menu, N)" % tt[1])
		for pk: Array in perks():
			if int(pk[0]) == stats.level:
				learned.append("New perk: %s" % pk[1])
		_level_passives()
		leveled_up.emit(stats.level)
		loadout_changed.emit()            # newly learned abilities appear on the bar
		level_banner.emit(stats.level, learned)
		Audio.sfx("level_up")


func knockback(v: Vector3) -> void:
	if stats.warded():
		return
	_knock = v


## The camera shaken: `amount` 0..1, dying away within a second; `held`: at least that much for now (a
## rumble going on, asked for every frame), not added up.
var _shake := 0.0


func shake(amount: float, held := false) -> void:
	_shake = maxf(_shake, amount) if held else minf(1.0, _shake + amount)


func _shake_process(dt: float) -> void:
	if _shake <= 0.0:
		return
	_shake = maxf(0.0, _shake - dt * 1.3)
	var k := _shake * _shake
	var t := Time.get_ticks_msec() / 1000.0
	camera.h_offset = 0.32 * k * (sin(t * 41.0) + 0.6 * sin(t * 67.0 + 1.0))
	camera.v_offset = 0.26 * k * (sin(t * 47.0 + 2.0) + 0.6 * sin(t * 73.0))


# --- camp --------------------------------------------------------------------------------

## Camp: C while standing still lights a fire; the hero sits and regenerates 10% of
## max HP and 20% of max mana per second, energy CAMP_ENERGY a second on top of its own 5. Moving, turning, jumping, an ability or a direct hit (not damage over time) breaks
## camp. Enemies can still find a resting hero.
const CAMP_HP := 0.10
const CAMP_MANA := 0.20
const CAMP_ENERGY := 20.0
const CAMP_STAMINA := 0.2           ## of the sprint stamina per second (full in 5 s)
const CAMP_COOLDOWN := 60.0         ## s from lighting a fire until the next one (the HUD's camp button)
var camp_ready_at := 0.0            ## Combatant.now() when a fire can be lit again
var camp: Node3D                    ## the fire while camping
var _camp_hp := 0.0
var _camp_since := 0.0
## Resting eases in: nothing for CAMP_DELAY s while the fire catches, then half the rate,
## rising to the full rate over CAMP_RAMP s.
const CAMP_DELAY := 1.0
const CAMP_RAMP := 4.0
var _crackle_at := 0.0


func toggle_camp() -> void:
	if camp:
		return                     # (C again doesn't put the fire out: moving, an ability or a hit end the rest)
	if stats.dead or stats.stunned() or bear or not is_on_floor() or Vector2(velocity.x, velocity.z).length() > 0.1 or not casting.is_empty():
		return
	if Combatant.now() < camp_ready_at:
		refused.emit("You can't light another fire yet (%d s)." % ceili(camp_ready_at - Combatant.now()))
		return
	camp_ready_at = Combatant.now() + CAMP_COOLDOWN
	auto_attacking = false
	model.stow(true)          # weapons and shield put away while resting
	camp = Node3D.new()
	get_parent().add_child(camp)
	var fwd := -global_transform.basis.z
	var p := global_position + fwd * 2.1      # past the outstretched feet
	p.y = World.height_at(p.x, p.z)
	camp.global_position = p
	var path := "res://assets/props/campfire.glb"
	if ResourceLoader.exists(path):
		var n: Node3D = load(path).instantiate()
		camp.add_child(n)
		var box := Placement._aabb(n)
		var sc := 1.0 / maxf(maxf(box.size.x, box.size.z), 0.001)    # 1 m across
		n.scale = Vector3.ONE * sc
		var c := box.get_center()
		n.position = Vector3(-c.x * sc, -box.position.y * sc - 0.03, -c.z * sc)
	camp.add_child(_flames())
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = 7.0
	light.position.y = 0.5
	light.light_energy = 0.0
	camp.add_child(light)
	camp.create_tween().tween_property(light, "light_energy", 2.2, 0.6)
	camp.set_meta("light", light)
	model.rotation.y = 0.0
	stats.sitting = true
	_camp_hp = 0.0
	_camp_since = Combatant.now()
	_crackle_at = Combatant.now() + 0.8
	Audio.sfx("light")
	message.emit("You rest at a camp fire.")


## Flickering flames: small glowing quads that rise, shrink and fade.
func _flames() -> CPUParticles3D:
	var f := CPUParticles3D.new()
	f.amount = 28
	f.lifetime = 0.7
	f.position.y = 0.12
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.16
	f.direction = Vector3.UP
	f.spread = 12.0
	f.gravity = Vector3(0, 1.2, 0)
	Wind.lean(f)                             # (leaning with the wind)
	f.initial_velocity_min = 0.4
	f.initial_velocity_max = 0.9
	f.scale_amount_min = 0.7
	f.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(1, 0.1))
	f.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.35, 1.0))
	grad.set_color(1, Color(0.9, 0.2, 0.05, 0.0))
	f.color_ramp = grad
	var q := QuadMesh.new()
	q.size = Vector2(0.22, 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d := Vector2((x - 15.5) / 15.5, (y - 15.5) / 15.5 * 0.8).length()
			img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0)))
	m.albedo_texture = ImageTexture.create_from_image(img)
	q.material = m
	f.mesh = q
	return f


func break_camp() -> void:
	if camp == null:
		return
	var c := camp
	camp = null
	stats.sitting = false
	model.stow(false)
	if stealthed:
		model.set_sneak(true)
	var light: OmniLight3D = c.get_meta("light")
	var tw := c.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.4)
	tw.tween_callback(c.queue_free)


## By a road shrine (Settlement sets shrine_until), out of combat and not at a fire: health,
## mana and energy come back as at a camp fire, from the moment the hero is there.
var shrine_until := 0.0
var _shrine_since := -1.0
var _shrine_hp := 0.0


func _shrine_process(dt: float) -> void:
	var t := Combatant.now()
	if t >= shrine_until or stats.dead or stats.in_combat() or camp != null:
		_shrine_since = -1.0
		return
	if _shrine_since < 0.0:
		# Arriving (or the fight over, still at it): always greeted, hurt or not, with the chime
		# the shrines had as checkpoints (it was gone with them).
		_shrine_since = t
		message.emit("A feeling of serenity washes over you.")
		Audio.sfx("heal")
	var since := t - _shrine_since
	var rate := 0.0 if since < CAMP_DELAY else 0.5 + 0.5 * clampf((since - CAMP_DELAY) / CAMP_RAMP, 0.0, 1.0)
	_shrine_hp += stats.max_hp * CAMP_HP * rate * dt
	if _shrine_hp >= 1.0:
		stats.hp = mini(stats.max_hp, stats.hp + int(_shrine_hp))
		_shrine_hp -= int(_shrine_hp)
	if stats.uses_mana:
		stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * CAMP_MANA * rate * dt)
	if stats.uses_energy:
		stats.energy = minf(100.0, stats.energy + CAMP_ENERGY * rate * dt)
	stamina = minf(1.0, stamina + CAMP_STAMINA * rate * dt)       # (sprint stamina too)


func _camp_process(dt: float) -> void:
	if camp == null:
		return
	if stats.dead:
		break_camp()
		return
	var since := Combatant.now() - _camp_since
	var rate := 0.0 if since < CAMP_DELAY else 0.5 + 0.5 * clampf((since - CAMP_DELAY) / CAMP_RAMP, 0.0, 1.0)
	_camp_hp += stats.max_hp * CAMP_HP * rate * dt
	if _camp_hp >= 1.0:
		stats.hp = mini(stats.max_hp, stats.hp + int(_camp_hp))
		_camp_hp -= int(_camp_hp)
	if stats.uses_mana:
		stats.mana = minf(stats.max_mana, stats.mana + stats.max_mana * CAMP_MANA * rate * dt)
	if stats.uses_energy:
		stats.energy = minf(100.0, stats.energy + CAMP_ENERGY * rate * dt)
	stamina = minf(1.0, stamina + CAMP_STAMINA * rate * dt)       # (sprint stamina too)
	var light: OmniLight3D = camp.get_meta("light")
	if light.light_energy > 1.5:          # flicker once the fire is lit
		light.light_energy = 2.2 + 0.35 * sin(Combatant.now() * 17.0) * sin(Combatant.now() * 5.3)
	var t := Combatant.now()
	if t >= _crackle_at:
		_crackle_at = t + randf_range(0.7, 1.8)
		Audio.sfx("fire_crackle%d" % randi_range(1, 2), -8.0)


# --- movement ----------------------------------------------------------------------------

var _prints: Footprints          ## snow and sand keep the hero's footprints a while


func _physics_process(dt: float) -> void:
	var t := Combatant.now()
	if stats.dead:
		if eye:
			end_eye()
		velocity = Vector3(0, velocity.y - GRAVITY * dt, 0) if not is_on_floor() else Vector3.ZERO
		var y0 := global_position.y
		move_and_slide()
		velocity.y = maxf(velocity.y, minf((global_position.y - y0) / maxf(dt, 0.001), 0.0) - 0.5)      # (held by something: not falling)
		_catch_fall()
		if t - _dead_at > DEAD_TIME:
			_respawn()
		return
	_combat_process(t)
	_camp_process(dt)
	_shrine_process(dt)
	_lava_process(dt)
	if _prints == null and World.root:
		_prints = Footprints.new()
		World.root.add_child(_prints)
	if _prints:
		if not flying():
			_prints.step(global_position, is_on_floor(), stats.wading)
	if World.zones and not World.zones.zones.has(World.zones.cell_of(global_position)):
		if not World.zones.ensure_here(global_position):
			velocity = Vector3.ZERO                       # a zone still building: wait, don't fall
			return
	_catch_fall()
	_deep_water(dt)
	_wash()
	if t < _charge_until and _charge_target and not _charge_target.stats.dead:
		_do_charge(dt)
		return
	var fwd := Input.get_axis("move_back", "move_forward")
	if (_lmb and _rmb) or auto_forward or autorun:
		fwd = 1.0
	var side := Input.get_axis("strafe_left", "strafe_right")
	var turn := Input.get_axis("turn_right", "turn_left")
	if _rmb:
		side = clampf(side - turn, -1.0, 1.0)
		turn = 0.0
		_turn_to_view()
	if stats.stunned():
		fwd = 0.0
		side = 0.0
		turn = 0.0
	var jump := Input.is_action_just_pressed("jump") and not stats.stunned()
	if eye:
		# The Eye of Kilrog out: the keys drive it, he stands where he cast it.
		if not is_instance_valid(eye) or eye.expired():
			end_eye()
		else:
			eye.drive(fwd, side, turn, jump, dt)
			if eye.strayed():
				end_eye()
				message.emit("The Eye of Kilrog fades at the border of the zone.")
		fwd = 0.0
		side = 0.0
		turn = 0.0
		jump = false
	rotation.y += turn * TURN_SPEED * dt

	var local := Vector3(side, 0, -fwd)
	if local.length() > 1.0:
		local = local.normalized()
	stats.check_wading(global_position)
	if flying():
		stats.wading = false               # (over the water on his wings: not slowed, no ripples)
		stats.wade_factor = 1.0
	var speed := RUN_SPEED * stats.move_factor() * ((1.2 if has_passive("Master of Subtlety") else 0.7) if stealthed else 1.0) * (0.5 if whirling else 1.0) * stats.buff_mult("speed") \
		* (1.2 if has_passive("Superior Specimen") else 1.0) \
		* (1.1 if has_passive("Pursuit of Justice") else 1.0) \
		* (1.2 if has_passive("Demonic Mastery") else 1.0) \
		* (1.3 if levitate() else 1.0)                            # 20% faster: warrior perk (level 4), the warlock's wings (perk, level 16); 30%: the priest's Levitate (perk, level 4); 10%: paladin perk (level 6)
	# Sprint forward or sideways (strafing), not backward.
	var moving := local.length() > 0.01 and fwd >= 0.0
	# A sprint starts only with SPRINT_MIN of the bar and runs until it is empty (at zero it
	# refilled a sliver each frame and the sprint went on in flickers).
	var pool := stamina_pool()           # (Fel Stamina: 20% more of it)
	var can_sprint := stamina > 0.0 if sprinting else stamina >= SPRINT_MIN / pool
	# In the air (a jump, on his wings over the water) the sprint goes on only while he keeps
	# moving with the key held: over the water there is no floor, and stopped there he went on
	# hovering on his wings till the stamina ran out instead of dropping into the water.
	var sprint_key := Input.is_action_pressed("sprint") or auto_sprint or (autorun and autorun_sprint)
	sprinting = (sprint_key and moving and can_sprint and is_on_floor()) or (sprinting and not is_on_floor() and stamina > 0.0 and moving and sprint_key)
	if sprinting:
		speed *= SPRINT_FACTOR
		# Improved Sprint (rogue, level 2): stamina lasts five times as long.
		var drain := 0.2 if has_passive("Improved Sprint") else 1.0
		if has_passive("Superior Specimen"):
			drain *= 0.2                # warrior perk (level 4): sprinting tires a fifth as fast
		if has_passive("Pursuit of Justice"):
			drain *= 0.7                # paladin perk (level 6): 30% less
		if stats.has_buff("thrill_of_the_hunt"):
			drain *= 0.2                # hunter perk (level 5): Thrill of the Hunt, a fifth of the stamina
		if stats.has_buff("vigor_aura"):
			drain *= VIGOR_STAMINA      # paladin (level 6): 70% less
		if stats.has_buff("aspect_cheetah"):
			drain *= CHEETAH_STAMINA    # Aspect of the Cheetah: a tenth
		if levitate() or stats.has_buff("holy_wrath"):
			drain = 0.0                 # priest perk (level 4), Holy Wrath's wings: no stamina
		if _wolf_allowed():
			speed *= WOLF_SPEED         # shaman perk (level 4): as a wolf, faster still
			drain *= WOLF_STAMINA
		stamina = maxf(0.0, stamina - dt / (STAMINA_TIME * pool) * drain)
		_fel_stamina()
	else:
		var refill := dt / (STAMINA_REFILL * pool) * (2.0 if local.length() < 0.01 else 1.0)
		stamina = minf(1.0, stamina + refill)
	if fwd < 0.0:
		speed *= BACK_FACTOR
	_stroking = swimming and moving
	var swim_level := _swim_level()
	swimming = not is_nan(swim_level)
	if swimming:
		speed *= SWIM_FACTOR
		sprinting = false
	_set_wolf(sprinting and _wolf_allowed())
	_cast_process(t, local.length() > 0.01 or not is_on_floor() or jump)
	_queue_process()
	if camp and (local.length() > 0.01 or jump or turn != 0.0):
		break_camp()
	var wish := global_transform.basis * local * speed + _knock
	# The water's drag: a river carries him along, the sea pulls him back out past the beach;
	# swimming fully, wading the deeper the more (knee-deep: nothing).
	var pull := 1.0 if swimming else _wade_depth()
	if pull > 0.0:
		var cur: Vector2 = World.zones.water_current(global_position.x, global_position.z, speed)
		wish += Vector3(cur.x, 0.0, cur.y) * pull
	_knock = _knock.move_toward(Vector3.ZERO, 20.0 * dt)
	if World.dungeon and is_on_floor() and World.dungeon.on_ice(global_position):
		# On the Frozen Halls' ice: speed picks up and dies away slowly (sliding).
		var k := 1.0 - exp(-2.2 * dt)
		velocity.x = lerpf(velocity.x, wish.x, k)
		velocity.z = lerpf(velocity.z, wish.z, k)
	else:
		velocity.x = wish.x
		velocity.z = wish.z
	var in_air := not is_on_floor() and not swimming
	_keys_move = local.length() > 0.01 or turn != 0.0
	if jump:
		_jump_key_at = t
	if not in_air:
		_jumped = false
		_off_ground = 0.0
	else:
		_off_ground += dt
	if in_air and (_jumped or _off_ground > AIR_GRACE) and not flying() and not slow_falling():
		if _air_vel.length() < AIR_STEER and local.length() > 0.01:
			_air_vel = global_transform.basis * local * minf(speed, AIR_STEER)
		velocity.x = _air_vel.x + _knock.x
		velocity.z = _air_vel.z + _knock.z
	else:
		_air_vel = Vector3(velocity.x - _knock.x, 0.0, velocity.z - _knock.z)
	if swimming:
		# Afloat: drawn to where his head is just out of the water (a dive in from the pier
		# slowed and brought up again), no falling.
		var to := swim_level - global_position.y
		velocity.y = clampf(to * 4.0, -3.0, 3.0)
	elif t - _jump_key_at <= JUMP_EARLY and not _jumped and (is_on_floor() or _off_ground <= AIR_GRACE):
		_jump_key_at = -10.0
		_jumped = true
		velocity.y = JUMP_VELOCITY
	elif is_on_floor():
		pass
	else:
		velocity.y -= GRAVITY * dt * (0.5 if slow_falling() else 1.0)
	var fall_speed := -velocity.y
	if is_on_floor() and velocity.y <= 0.0 and not swimming:
		_step_up(dt)
	var before := global_position
	move_and_slide()
	_slip_free(before, wish, dt)
	if World.dungeon:
		World.dungeon.keep_off_walls(self, 0.35)
	# Held in the air by something (wedged): he isn't falling. (The pull added up all the while: come
	# free, he struck the ground a hand below at 40 m/s and died of the fall.)
	if not is_on_floor() and velocity.y < 0.0:
		velocity.y = maxf(velocity.y, minf((global_position.y - before.y) / maxf(dt, 0.001), 0.0) - 0.5)
	_over_water()
	_unsink(before, Vector2(wish.x, wish.z).length(), dt)
	if in_air and is_on_floor() and not _under_water():
		_land(fall_speed)            # (into a lake from its surface: no fall)
	if not flying():
		Wake.stir(self, Vector2(velocity.x, velocity.z).length())
	_animate(local, speed, dt)


## In a dungeon: the way to the target wide enough for the hero along the whole line (the sight
## line through the middle passed a corner the body didn't), CHARGE_CLEAR m from every wall.
const CHARGE_CLEAR := 0.45


func _charge_clear(e: Node3D) -> bool:
	if World.dungeon == null:
		return true
	var dg := World.dungeon
	var la := dg.to_local(global_position)
	var lb := dg.to_local(e.global_position)
	var a2 := Vector2(la.x, la.z)
	var b2 := Vector2(lb.x, lb.z)
	var steps := maxi(2, ceili(a2.distance_to(b2) / 0.4))
	for k in range(1, steps):
		if dg.sdf(a2.lerp(b2, float(k) / steps)) > -CHARGE_CLEAR:
			return false
	return true


## Charge: rush to the target, stun it for 1.5 s. Stops at a wall (the monster stepped round a
## corner meanwhile): at 22 m/s the hero was driven into the rock and stuck in it.
func _do_charge(dt: float) -> void:
	var d := _charge_target.global_position - global_position
	d.y = 0
	_jumped = false
	rotation.y = atan2(-d.x, -d.z)
	if d.length() < MELEE_RANGE:
		_charge_until = 0.0
		_charge_target.stats.stun(1.5, "Charge")
		_charge_target.engage()
		return
	if World.dungeon:
		var nx := global_position + d.normalized() * 22.0 * dt * 2.0
		var ln := World.dungeon.to_local(nx)
		if World.dungeon.sdf(Vector2(ln.x, ln.z)) > -CHARGE_CLEAR:
			_charge_until = 0.0
			velocity = Vector3.ZERO
			return
	# Over the ground, whatever its slope: the height followed directly (at 22 m/s a bump
	# lifted the hero off a slope, and in the air the slope stopped him like a wall).
	velocity = d.normalized() * 22.0
	var ahead := global_position + velocity * dt
	velocity.y = clampf((World.height_at(ahead.x, ahead.z) - global_position.y) / maxf(dt, 0.001), -30.0, 30.0)
	move_and_slide()
	if World.dungeon:
		World.dungeon.keep_off_walls(self, 0.35)
	model.anim.set_move("run", 2.0)


var _air_time := 0.0
var _air_vel := Vector3.ZERO        ## the way he goes while in the air (AIR_STEER)
var _jumped := false                ## off the ground by a jump
var _off_ground := 0.0              ## s off the ground
var _jump_key_at := -10.0
var _keys_move := false             ## the keys move or turn him now (the camera follows)
var cam_follow := true              ## (tests with a set camera angle: off)
var _last_yaw := 0.0
var _yaw_rate := 0.0                ## rad/s the hero turned (keys, mouse steering)


func _animate(local: Vector3, speed: float, dt: float) -> void:
	var moving := local.length() > 0.01
	var yaw_step := angle_difference(_last_yaw, global_rotation.y)
	_last_yaw = global_rotation.y
	_yaw_rate = lerpf(_yaw_rate, absf(yaw_step) / maxf(dt, 0.001), 1.0 - exp(-10.0 * dt))
	# Strafing like WoW: the legs run toward where the hero moves (the model turned up to 75
	# degrees that way), the upper body turned back so the chest and head keep facing ahead: no
	# back shown to an enemy in front while running sideways.
	var target_yaw := 0.0
	if moving:
		var a := atan2(-local.x, -local.z) if local.z <= 0.01 else atan2(local.x, local.z)
		target_yaw = clampf(a, -deg_to_rad(75), deg_to_rad(75))
	if not whirling and not _unwinding:
		model.rotation.y = lerp_angle(model.rotation.y, target_yaw, 1.0 - exp(-12.0 * dt))
		model.set_torso_twist(-model.rotation.y)
	else:
		model.set_torso_twist(0.0)
	var st := "idle"
	var rate := 1.0
	if moving:
		var v := speed * local.length()
		st = "run" if v > 2.2 else "walk"
		rate = v / float(CharAnimator.CLIP_SPEED[st])
		if local.z > 0.01:
			rate = -rate   # walking backward plays the cycle in reverse
	# In the air (jumping or falling more than a moment): the jump clip, held while falling.
	if not is_on_floor():
		_air_time += dt
		if velocity.y > 0.5 or _air_time > 0.15:
			st = "jump"
			rate = CharAnimator.JUMP_RATE
	else:
		_air_time = 0.0
	if swimming:
		st = "swim" if moving else "tread"          # (SwimClips: breaststroke, treading water)
		rate = clampf(speed * local.length() / SwimClips.SWIM_SPEED, 0.6, 1.4) if moving else 1.0
		if local.z > 0.01:
			rate = -rate
	# Turning on the spot: small shuffling steps (the walk cycle, slowly), like WoW.
	if not moving and is_on_floor() and st == "idle" and _yaw_rate > 0.6:
		st = "walk"
		rate = clampf(_yaw_rate / TURN_SPEED, 0.4, 1.0) * 0.9
	if flying() and st in ["walk", "run", "jump"]:
		st = "idle"             # (borne up: no steps, and over water, with no floor under him, no jump either)
		rate = 1.0
	if camp:
		st = "sit"
		rate = 1.0
	elif st == "idle" and (auto_attacking and not model.two_handed or stats.in_combat()) and not stealthed and not flying():
		st = "ready"            # (a two-hander's carrier stands at ease until the fight begins) combat stance: sword up, knees bent (not borne up: levitating, he floats calmly)
	model.anim.set_move(st, rate)
	if wolf:
		_wolf.run(model.rotation.y, speed * local.length(), dt, not is_on_floor() and _air_time > 0.08 and not swimming)
	if bear and _bear_model:
		_bear_model.rotation.y = PI + model.rotation.y
		if _bear_anim:
			_bear_anim.move(speed * local.length() if moving else (0.6 if _yaw_rate > 0.6 else 0.0))
			_bear_anim.tick(dt, global_position)


## What holds the hero (a stun, a root, a slow): its icon and name over his head, with the
## seconds left, for as long as it lasts; the strongest one when there are several.
const CC_UP := 3.45                    ## m over his feet (raised from 2.75 and 3.05: too close to his head)
var _cc_node: Node3D
var _cc_icon: Sprite3D
var _cc_text: Label3D
var _cc_shown := ""


func _cc_process() -> void:
	var t := Combatant.now()
	var what := ""
	var icon := ""
	var left := 0.0
	if stats.dead:
		pass
	elif stats.stunned():
		what = stats.stun_name
		icon = "stunned"
		left = stats.stun_until - t
	elif t < stats.root_until:
		what = stats.root_name
		icon = "rooted"
		left = stats.root_until - t
	elif t < stats.slow_until:
		what = stats.slow_name
		icon = "dazed" if what == "Dazed" else "slowed"
		left = stats.slow_until - t
	if what == "":
		if _cc_node:
			_cc_node.visible = false
		_cc_shown = ""
		return
	if _cc_node == null:
		_cc_node = Node3D.new()
		add_child(_cc_node)
		_cc_icon = Sprite3D.new()
		_cc_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_cc_icon.fixed_size = true
		_cc_icon.pixel_size = 0.00056
		_cc_icon.no_depth_test = true
		_cc_icon.render_priority = 7
		_cc_icon.offset = Vector2(0, 150)          # (texture px) above the name (the same gap at its smaller size)
		_cc_node.add_child(_cc_icon)
		_cc_text = Label3D.new()
		_cc_text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_cc_text.fixed_size = true
		_cc_text.pixel_size = 0.0012
		_cc_text.font_size = 40
		_cc_text.outline_size = 12
		_cc_text.outline_modulate = Color(0, 0, 0, 0.85)
		_cc_text.modulate = Color(1.0, 0.55, 0.35)
		_cc_text.no_depth_test = true
		_cc_text.render_priority = 7
		_cc_text.outline_render_priority = 6
		_cc_node.add_child(_cc_text)
	_cc_node.visible = true
	if what != _cc_shown:
		_cc_shown = what
		_cc_icon.texture = Icons.get_icon(what) if Icons.get_icon(what) else Icons.get_icon(icon)
		_cc_node.scale = Vector3.ONE * 1.5
		_cc_node.create_tween().tween_property(_cc_node, "scale", Vector3.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_cc_text.text = "%s  %.1f" % [what, maxf(left, 0.0)]
	# Always in the picture: with the camera pushed up close to him (a dungeon's low ceiling, a wall
	# behind him) the place over his head was above its upper edge, and nothing was seen of it.
	_cc_node.position = Vector3(0, CC_UP, 0)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var view := get_viewport().get_visible_rect().size
	var top := view.y * 0.13                         # (the icon stands over the name)
	var at := cam.unproject_position(_cc_node.global_position)
	if cam.is_position_behind(_cc_node.global_position) or at.y < top or at.y > view.y * 0.9 or at.x < view.x * 0.1 or at.x > view.x * 0.9:
		var spot := Vector2(clampf(at.x, view.x * 0.1, view.x * 0.9), clampf(at.y, top, view.y * 0.9))
		if cam.is_position_behind(_cc_node.global_position):
			spot = Vector2(view.x * 0.5, top)
		_cc_node.global_position = cam.project_position(spot, 2.0)


## The camera's zoom into the settings a second after the last change (not at every wheel step).
func _keep_zoom(now := false) -> void:
	if _zoom_save_at > 0.0 and (now or Combatant.now() >= _zoom_save_at):
		_zoom_save_at = 0.0
		if not is_equal_approx(zoom, _zoom_saved):
			_zoom_saved = zoom
			GameMenu.save_zoom(zoom)


## The time spent in each zone, standing about (nothing done for a minute) left out.
func _count_time(dt: float) -> void:
	if Vector2(velocity.x, velocity.z).length() > 0.5 or stats.in_combat():
		_played_at = Combatant.now()
	if Combatant.now() - _played_at > 60.0 or World.zones == null:
		return
	var key := Quests.key_of(World.zones.cell_of(global_position if World.dungeon == null else World.dungeon.outside))
	var t: Array = played.get(key, [0.0, stats.level, stats.level])
	t[0] = snappedf(float(t[0]) + dt, 0.001)
	t[2] = stats.level
	played[key] = t


func _process(dt: float) -> void:
	_count_time(dt)
	_keep_zoom()
	if cls == "hunter":
		_pet_process()
		# Lone Wolf (level 10): more damage and crit with no beast out (none, dismissed, dead).
		var lone := has_passive("Lone Wolf") and pet_state != "out"
		stats.damage_bonus = LONE_WOLF_DAMAGE if lone else 1.0
		stats.crit_bonus = LONE_WOLF_CRIT if lone else 0.0
	_cc_process()
	SideQuests.tick(self)                      # (the cursed idol's drain)
	_hover_process(dt)
	_ground_tilt(dt)
	model.anim.set_cast(not casting.is_empty(), dt, CastClips.loop_of(casting.get("a", {}).get("id", "")))
	_cast_fx_process()
	_weapon_mode_process()
	if cls == "hunter":
		# The bow turns to its shooting hold in combat (and for any shot), slanted at rest.
		model.set_bow_aim(auto_attacking or stats.in_combat() or not casting.is_empty(), dt)
		model.bow_hold(String(casting.get("a", {}).get("id", "")) == "aimed_shot")     # (drawn through the cast)
	# A two-hander is carried like a one-hander; in combat and for a swing both hands take it
	# (Humanoid). Auto-attack merely being on doesn't count: he stood there holding it out in front.
	model.set_two_hand_stance(stats.in_combat() or model.anim != null and model.anim.swinging(), dt)
	if _whirl_fx:
		_whirl_fx.set_on(whirling)
		model.anim.set_whirl(whirling, dt)
		if model.trail:
			model.trail.sustain = whirling
		if whirling:
			_spin -= TAU * WHIRL_SPIN * dt
			model.rotation.y = wrapf(_spin, -PI, PI)
		elif _unwinding:
			# Finishes the turn (same direction) until it faces forward again; then the model
			# is _animate's again (it turns it toward strafe directions).
			var left := fposmod(model.rotation.y, TAU)
			var step := TAU * WHIRL_SPIN * dt
			_spin -= minf(step, left)
			model.rotation.y = 0.0 if step >= left else wrapf(_spin, -PI, PI)
			_unwinding = step < left
		_whirl_fx.turn = _spin / TAU
	if eye:
		_pivot.global_position = eye.global_position               # (seeing through the Eye of Kilrog)
		_pivot.rotation.y = eye.rotation.y + cam_yaw
	else:
		# Looked round with the left button: moving on, the camera swings back behind him (WoW's).
		if cam_follow and _keys_move and not _lmb and not _rmb:
			cam_yaw = lerp_angle(wrapf(cam_yaw, -PI, PI), 0.0, 1.0 - exp(-CAM_FOLLOW * dt))
		_pivot.global_position = global_position + Vector3(0, 1.6 - _step_ease, 0)
		_pivot.rotation.y = rotation.y + cam_yaw
	_pitch.rotation.x = cam_pitch
	_arm.spring_length = lerpf(_arm.spring_length, zoom, 0.25)
	_arm.spring_length = minf(_arm.spring_length, _camera_room())
	_camera_fade(dt)
	_shake_process(dt)


# --- items (scripts/items/items.gd) ------------------------------------------------------

signal inventory_changed


## Drops (items.md section 7): trash 7% gear and 12% a potion; elites 60% gear; always into
## the bag (auto loot). 60% of the gear fits the hero's class.
func _loot(e: Enemy) -> void:
	var elite := e.stats.tier != "trash"
	# Named champions and bosses always drop gear; a dungeon's unnamed champions like elites.
	var champ := (e.stats.tier == "champion" and e.champion != "") or e.stats.tier == "boss"
	if champ or randf() < (0.6 if elite else 0.07):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		var rarity := Items.roll_rarity(("champion" if champ else "elite") if elite else "trash", rng)
		if e.data.get("drop_least", "") == "rare" and rarity in ["common", "uncommon"]:
			rarity = "rare"                            # (the sandworm's: always worth it)
		var item := Items.generate(e.stats.level, rarity, cls if randf() < 0.6 else "", rng)
		if add_item(item):
			looted.emit(String(item.name), Items.color(item), 0)
	if randf() < (0.3 if elite else 0.12) * Items.POTION_DROP:
		if add_item(Items.POTION.duplicate(true)):
			looted.emit(String(Items.POTION.name), Items.color(Items.POTION), 0)


func add_item(item: Dictionary) -> bool:
	if item.slot == "potion":
		for it in bag:
			if it.slot == "potion":
				it.count = int(it.count) + int(item.get("count", 1))
				inventory_changed.emit()
				return true
	if bag.size() >= Items.BAG_SIZE:
		message.emit("Your bags are full.")
		return false
	bag.append(item)
	inventory_changed.emit()
	return true


func potion_count() -> int:
	for it in bag:
		if it.slot == "potion":
			return int(it.count)
	return 0


func use_potion() -> void:
	var t := Combatant.now()
	if stats.dead or stats.stunned():
		return
	if t < potion_ready:
		refused.emit("Potion not ready (%d s)" % ceili(potion_ready - t))
		return
	for i in bag.size():
		var it: Dictionary = bag[i]
		if it.slot == "potion":
			it.count = int(it.count) - 1
			if int(it.count) <= 0:
				bag.remove_at(i)
			potion_ready = t + Items.POTION_CD
			var amount := roundi(stats.max_hp * Items.POTION_HEAL)
			stats.heal(amount)
			World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % amount, Color(0.4, 1, 0.4), 44, self)
			Audio.sfx("heal")
			inventory_changed.emit()
			return
	refused.emit("No potions")


## Equips bag item i (the old item goes back to the bag); potions are drunk.
func equip(i: int) -> void:
	if i < 0 or i >= bag.size():
		return
	var it: Dictionary = bag[i]
	if it.slot == "potion":
		use_potion()
		return
	if it.slot == "orb":
		use_orb(i)
		return
	if it.slot == "quest":
		message.emit(String(it.text) if it.has("text") else ("A merchant would pay well for this." if String(it.get("kind", "")) == "golden_lamp" else "Somebody who knows its value might want it back."))
		return
	var p := Items.problem(it, cls, stats.level)
	if p != "":
		message.emit(p)
		return
	# Two hands: a two-handed weapon takes the off-hand item off (into the bag), an off-hand item
	# the two-handed weapon.
	var to: String = it.slot
	var clash := ""
	if it.slot == "main" and equipped.has("off") and Items.two_handed(String(it.kind)):
		clash = "off"
	elif it.slot == "off" and Items.two_handed(String(equipped.get("main", {}).get("kind", ""))):
		clash = "main"
	if clash != "" and bag.size() >= Items.BAG_SIZE and not equipped.has(to):
		message.emit("Your bags are full.")
		return
	bag.remove_at(i)
	if equipped.has(to):
		bag.insert(i, equipped[to])
	if clash != "":
		bag.append(equipped[clash])
		equipped.erase(clash)
	equipped[to] = it
	if to == "head":
		clean_head()               # (what a bird left on the last one)
	Audio.sfx("stat_up", -6.0)
	apply_gear()


## An enchantment orb (Items.ENCHANTS) used from the bags: the main-hand weapon takes it (an
## earlier one is replaced), the orb is used up. The weapon keeps it, also when put away.
func use_orb(i: int) -> void:
	var it: Dictionary = bag[i]
	var no := Items.problem(it, cls, stats.level)
	if no != "":
		message.emit(no)
		return
	var main: Dictionary = equipped.get("ranged" if cls == "hunter" and equipped.has("ranged") else "main", {})     # (a hunter's: the bow)
	if main.is_empty():
		message.emit("Equip a main-hand weapon to enchant first")
		return
	var en: Dictionary = Items.ENCHANTS[it.kind]
	var was := String(main.get("enchant", ""))
	main["enchant"] = String(it.kind)
	main["enchant_lvl"] = int(it.ilvl)          # works at the orb's level (Items.enchant_amount)
	bag.remove_at(i)
	message.emit("%s is enchanted: %s%s" % [main.name, String(en.orb).trim_suffix(" Orb"), "" if was == "" or was == it.kind else " (instead of %s)" % String(Items.ENCHANTS[was].orb).trim_suffix(" Orb")])
	World.float_text(global_position + Vector3(0, 2.4, 0), String(en.name) + "!", en.color, 44, self)
	Audio.sfx("level_up", -6.0)
	apply_gear()
	inventory_changed.emit()
	saved_point.emit()


const MELEE_PROC := 0.2          ## melee (and bow) enchantments: chance on a hit
const CAST_PROC := 0.3           ## caster enchantments: chance on a spell cast at a target


## The main-hand weapon's enchantment on a hit (melee or arrow) that landed on e: fixed
## amounts by the enchantment's level (Items.enchant_amount), not the hero's stats.
func _enchant_hit(e: Enemy, slot := "main") -> void:
	var main: Dictionary = equipped.get(slot, {})
	var en := String(main.get("enchant", ""))
	if en == "" or e.stats.dead:
		return
	var n := Items.enchant_amount(en, Items.enchant_level(main))
	var at := e.global_position + Vector3(0, 1.8, 0)
	var log := OS.get_cmdline_user_args().has("--dmg-log")
	match en:
		"flame":
			if randf() < MELEE_PROC:
				var h := Items.enchant_amount("flame_hit", Items.enchant_level(main))
				e.stats.take_damage(h, false, stats)          # it catches: a hit at once
				if not e.stats.dead:
					e.stats.add_dot_amount("burn", 3, n, stats)
				SpellFx.impact(e.global_position + Vector3(0, 1.0, 0), "Fire", 0.5)
				if log:
					print("PROC flame %d, then %d per tick" % [h, n])
				Audio.sfx("fire_crackle1", -6.0)
		"lightning":
			if randf() < MELEE_PROC:
				e.stats.take_damage(n, false, stats)
				SpellFx.lightning_strike(e.global_position)
				if log:
					print("PROC lightning %d" % n)
		"drain":
			# Life Steal: two thirds of Lightning (the same chance), the rest paid in the
			# healing: the wielder gets back what it dealt.
			if randf() < MELEE_PROC:
				var before := e.stats.hp
				e.stats.take_damage(n, false, stats)
				var dealt := before - e.stats.hp
				if dealt > 0:
					stats.heal(dealt)
					World.float_text(global_position + Vector3(0, 2.2, 0), "+%d" % dealt, Color(0.4, 1, 0.4), 36, self)
				SpellFx.impact(e.global_position + Vector3(0, 1.0, 0), "Dark", 0.5)
				if log:
					print("PROC drain %d, healed %d" % [n, dealt])
		"poison":
			if randf() < MELEE_PROC:
				var k := e.stats.add_stack_dot("venom", 12.0, n, stats, 5)
				if log:
					print("PROC venom %d stacks, %d per tick" % [k, int(e.stats.dots.venom.amount)])


## Whether a spell can set off a caster enchantment: every caster's, and the paladin's two real
## spells at a target (Judgment Hammer lands as a blow: melee enchantments). Holy Seal's hits
## and whatever is thrown back at an attacker (Retribution Aura, Holy Shield, thorns, wards) set off none.
func _procs_cast(a: Dictionary) -> bool:
	return cls in CASTERS or a.id in ["exorcism", "absolution"]


## A caster enchantment (Items.ENCHANTS "cast") on a spell cast at a target: CAST_PROC of the time
## a lightning strike from the weapon (storm), Ignite (ember), Vampiric Touch (shadow) or an
## icicle (frost), in fixed amounts by the enchantment's level like the melee ones.
func _cast_enchant(e: Enemy) -> void:
	_flametongue(e)
	var main: Dictionary = equipped.get("main", {})
	var en := String(main.get("enchant", ""))
	if en == "" or not Items.ENCHANTS.get(en, {}).get("cast", false) or e == null or e.stats.dead:
		return
	if randf() >= CAST_PROC:
		return
	var n := Items.enchant_amount(en, Items.enchant_level(main))
	if OS.get_cmdline_user_args().has("--dmg-log"):
		print("PROC %s %d" % [en, n])      # test
	match en:
		"storm":
			SpellFx.lightning_arc(_weapon_tip(), e.global_position + Vector3(0, 1.0, 0))
			e.stats.take_damage(n, false, stats)
			Audio.sfx("crit", -6.0)
		"ember":
			# Set ablaze like the Flame enchant: a hit when it catches, then a burn (fixed amounts
			# by the orb's level; it took 5% of the target's health a tick).
			e.stats.take_damage(Items.enchant_amount("ember_hit", Items.enchant_level(main)), false, stats)
			if not e.stats.dead:
				e.stats.add_dot_amount("burn", 3, n, stats)
			SpellFx.impact(e.global_position + Vector3(0, 1.0, 0), "Fire", 0.5)
			Audio.sfx("fire_crackle1", -6.0)
		"shadow":
			e.stats.add_dot_amount("vampiric_touch", 3, n, stats, true)
			Audio.sfx("magic", -6.0)
		"frost":
			Projectile.spell(_weapon_tip(), e, "Ice", func():
				if e.stats.dead:
					return
				e.stats.take_damage(n, false, stats)
				e.stats.slow(3.0, 0.5, "Chilled"), 0.6)
	e.engage()


## The tip of the weapon in the hand (a staff's head), else the chest: where a caster
## enchantment's lightning or icicle leaves from.
func _weapon_tip() -> Vector3:
	var att = model._held.get("weapon")
	if att and is_instance_valid(att) and (att as Node3D).get_child_count() > 0:
		var m := (att as Node3D).get_child(0) as Node3D
		var top := m.global_transform * Vector3(0, 0.75, 0)
		if top.y > global_position.y + 0.8:
			return top
		return (att as Node3D).global_position
	return global_position + Vector3(0, 1.4, 0)


func unequip(slot: String) -> void:
	if not equipped.has(slot):
		return
	if bag.size() >= Items.BAG_SIZE:
		message.emit("Your bags are full.")
		return
	bag.append(equipped[slot])
	equipped.erase(slot)
	if slot == "head":
		clean_head()
	apply_gear()


# --- a bird's dropping on the head (world/birds.gd) ---------------------------------------

## It stays, through death and saves, until he washes it off in water WASH_DEPTH deep (or
## swimming), or changes what he wears on his head (taking it off and on again will do).
const WASH_DEPTH := 1.0            ## m of water over his feet
const SPLAT := "res://assets/nature/birds/splat.png"
const SPLAT_NORMAL := "res://assets/nature/birds/splat_normal.png"
var soiled := false
var _splat: Decal


## Whether a bird would pick him: up and about in his own shape in the open, clean so far.
func can_be_soiled() -> bool:
	return not soiled and not stats.dead and not stealthed and not flying() and not swimming and model.visible and World.dungeon == null


## The top of his head (world), what he wears on it included.
func head_top() -> Vector3:
	var at := model.bone_global("Head")
	return (at if at.is_finite() else global_position + Vector3(0, 1.6, 0)) + Vector3(0, minf(model.head_height(), 0.3), 0)


func soil(quiet := false, by := "bird") -> void:
	soiled = true
	if _splat == null:
		# Laid over whatever he has on his head, hair or hat, and only over him (the doll's
		# layer: Inventory). It is seen on the doll as well.
		var on := 1 << (Inventory.DOLL_LAYER - 1)
		_splat = Decal.new()
		_splat.texture_albedo = load(SPLAT)
		_splat.texture_normal = load(SPLAT_NORMAL)
		_splat.size = Vector3(0.27, 0.36, 0.27)
		_splat.upper_fade = 0.02
		_splat.lower_fade = 0.6
		_splat.normal_fade = 0.25
		_splat.layers = 1 | on
		_splat.cull_mask = on
		model.attach_node("Head", _splat, Vector3.ZERO)
	_splat.visible = true
	_fit_splat()
	if not quiet:
		Audio.sfx("bird_splat", -6.0)
		message.emit("A %s has relieved itself on your head" % {"tit": "blue tit", "pigeon": "wood pigeon"}.get(by, by))


## Its place on the head: a little to the back (where he is mostly seen from), at the top of what
## he wears.
func _fit_splat() -> void:
	if _splat:
		var turn := _splat.get_meta("turn", randf() * TAU) as float
		_splat.set_meta("turn", turn)
		# On a feather headdress: across the back of the feathers, darker (white on white
		# from above, it was lost there).
		var feathers := model.head_height() > 0.4
		_splat.modulate = Color(0.3, 0.26, 0.14) if feathers else Color.WHITE
		_splat.texture_normal = null if feathers else load(SPLAT_NORMAL)
		_splat.normal_fade = 0.0 if feathers else 0.25
		_splat.transform = model.hold_on("Head", Vector3(0.02, 0.25, -0.1) if feathers else Vector3(0, minf(model.head_height(), 0.32) - 0.1, -0.03),
				Vector3(-72 if feathers else -14, 0, 0)) \
			* Transform3D(Basis(Vector3.UP, turn), Vector3.ZERO)
		for v: VisualInstance3D in model.find_children("*", "VisualInstance3D", true, false):
			v.set_layer_mask_value(Inventory.DOLL_LAYER, true)


func clean_head() -> void:
	soiled = false
	if _splat:
		_splat.get_parent().queue_free()          # (its hold on the bone)
		_splat = null


## In water deep enough he washes it off.
func _wash() -> void:
	if not soiled or World.zones == null or World.dungeon or flying():
		return
	var level: float = World.zones.water_level(global_position.x, global_position.z)
	if is_nan(level) or not (swimming or level - global_position.y > WASH_DEPTH):
		return
	clean_head()
	Wake.splash(Vector3(global_position.x, level, global_position.z))
	Audio.sfx("water", -4.0)
	message.emit("You wash the bird droppings off your head")


## The town's or farm's person `who` (Villager.title) says `text` in a speech bubble over the
## head (the nearest of that name within 40 m); nobody of that name about: as a message.
func npc_say(who: String, text: String) -> void:
	var best: Villager = null
	var best_d := 40.0
	for n in get_tree().get_nodes_in_group("npc"):
		var v := n as Villager
		if v and v.title == who:
			var d := v.global_position.distance_to(global_position)
			if d < best_d:
				best_d = d
				best = v
	if best:
		best.say(text)
	else:
		speech.emit("%s: \"%s\"" % [who, text])


## The hero says `text` in a speech bubble over his head.
func say(text: String, seconds := 0.0) -> void:
	if _bubble == null:
		_bubble = SpeechBubble.new()
		_bubble.speaker = self
		_bubble.height = 2.1
		add_child(_bubble)
	_bubble.show_text(text, seconds)
	heard.emit("You", text)
	if OS.get_cmdline_user_args().has("--print-speech"):
		print("SAY hero: %s" % text)      # test


var _bubble: SpeechBubble


## A book taken off a dungeon library's shelf (BookShelf): a quest, to bring to a town's wizard.
func take_book(key: String, title: String, level: int) -> void:
	say(SideQuests.told(quests.take_book(key, title, level), "You", "I have no use for this, but maybe the wizard in town is interested."), 5.0)
	message.emit("Found a book: %s" % title)
	Audio.sfx("stat_up")
	quests_changed.emit()
	saved_point.emit()


## The book quest `q` handed in to the wizard `who` (Settlement). False when the bags have no
## room for the reward (it waits until there is).
func hand_in_book(q: Dictionary, z: Zone, who: String) -> bool:
	if bag.size() >= Items.BAG_SIZE:
		npc_say(who, "A book? Make room in your bags first, and I'll make it worth your while")
		return false
	quests.active.erase(q)
	npc_say(who, BOOK_THANKS.pick_random() % String(q.book))
	_quest_reward(q, z)
	quests_changed.emit()
	saved_point.emit()
	return true


## Zone z's golden figure picked up (GoldenFigure): into the bags, the quest on. False when the
## bags are full (it stays where it lies).
func take_figure(z: Zone, level: int) -> bool:
	if bag.size() >= Items.BAG_SIZE:
		message.emit("Your bags are full: make room to take the golden figure")
		return false
	var it := Items.golden_figure(level, Quests.key_of(z.cell))
	add_item(it)
	looted.emit(String(it.name), Items.color(it), 0)
	say(SideQuests.told(quests.take_figure(z, level), "You", "This must be worth a fortune. I should return it to somebody who knows its value."), 5.0)
	Audio.sfx("stat_up")
	quests_changed.emit()
	saved_point.emit()
	return true


## The bag index of zone `key`'s golden figure, -1 if he hasn't it.
func figure_at(key: String) -> int:
	for i in bag.size():
		if String(bag[i].get("kind", "")) == "golden_figure" and String(bag[i].get("zone", "")) == key:
			return i
	return -1


## The golden figure given back to its zone's merchant `who` (Settlement): out of the bags (its
## room takes the reward), the quest handed in.
func hand_in_figure(z: Zone, who: String) -> void:
	var key := Quests.key_of(z.cell)
	var i := figure_at(key)
	if i < 0:
		return
	var it: Dictionary = bag[i]
	bag.remove_at(i)
	var q := quests.figure_quest(key)
	if q.is_empty():
		q = {"zone": key, "figure": true, "title": "The golden figure", "level": int(it.ilvl)}
	else:
		quests.active.erase(q)
	npc_say(who, FIGURE_THANKS.pick_random())
	_quest_reward(q, z)
	inventory_changed.emit()
	quests_changed.emit()
	saved_point.emit()


## Zone z's golden lamp picked up (GoldenLamp, its djinn beaten): into the bags, the quest on.
## False when the bags are full (it stays where it lies).
func take_lamp(z: Zone, level: int) -> bool:
	if bag.size() >= Items.BAG_SIZE:
		message.emit("Your bags are full: make room to take the golden lamp")
		return false
	var it := Items.golden_lamp(level)
	add_item(it)
	looted.emit(String(it.name), Items.color(it), 0)
	say(SideQuests.told(quests.take_lamp(z, level), "You", "Solid gold, and old. A merchant in town would pay a fortune for this."), 5.0)
	Audio.sfx("stat_up")
	quests_changed.emit()
	saved_point.emit()
	return true


## The bag index of the golden lamp, -1 if he hasn't one.
func lamp_at() -> int:
	for i in bag.size():
		if String(bag[i].get("kind", "")) == "golden_lamp":
			return i
	return -1


## The golden lamp sold to a merchant (`who` says so; Settlement on walking up to him, or sold
## from the bags): out of the bags, a high price (Quests.LAMP_PRICE) and the quest's XP; no item.
func sell_lamp(who: String) -> void:
	var i := lamp_at()
	if i < 0:
		return
	var it: Dictionary = bag[i]
	bag.remove_at(i)
	var q := quests.lamp_quest()
	if q.is_empty():
		q = {"lamp": true, "title": "The golden lamp", "level": int(it.ilvl)}
	else:
		quests.active.erase(q)
	var cash := Quests.reward_money(q)
	if who != "":
		npc_say(who, LAMP_SAYS.pick_random() % Items.money_text(cash))
	money += cash
	var gained := Quests.reward_xp(q, stats.level)
	var z := World.zones.zone_at(global_position) if World.zones else null
	var shown := int(gained * Rules.XP_RATE * (ZoneTypes.OUTGROWN_XP if z and ZoneTypes.outgrown(z.difficulty, stats.level) else 1.0))
	message.emit("%s sold: %d XP, %s" % [q.title, shown, Items.money_text(cash)])
	Audio.sfx("coins")
	Audio.sfx("level_up", -4.0)
	_gain_xp(gained)
	inventory_changed.emit()
	quests_changed.emit()
	saved_point.emit()


const LAMP_SAYS := [
	"By my beard... a djinn's lamp, and empty too! I'll give you %s for it, not a copper less.",
	"Gold, and older than this town! %s, friend, and we both walk away happy.",
	"Is it... quiet in there now? Good. %s, and I'll keep it in the back.",
]


const FIGURE_THANKS := [
	"Where did you find this? Thieves took it from my stall last spring! Here, a reward for its return.",
	"My golden sleeper! I never thought I'd see it again. You've earned this, friend.",
	"By all the saints, the golden figure! It's worth more than my whole stall. Take this, with my thanks.",
]


const BOOK_THANKS := [
	"\"%s\"! I've searched for this for years. Here, for your trouble.",
	"Where did you find \"%s\"? Never mind, I'll take it. You've earned this.",
	"\"%s\"... the old fools said it was burnt. Take this, with my thanks.",
]


func near_merchant() -> bool:
	return Combatant.now() < merchant_until


var mailbox_until := -1.0             ## at a town's mailbox until then (Settlement)


func near_mailbox() -> bool:
	return Combatant.now() < mailbox_until


## Bag item i sent to the character `to` (Mail.others); a stack of potions goes whole.
func send_mail(i: int, to: Dictionary) -> void:
	if not near_mailbox() or i < 0 or i >= bag.size():
		return
	var it: Dictionary = bag[i]
	if to.is_empty():
		message.emit("Choose who it is for first.")
		return
	if not Mail.sendable(it):
		message.emit("Quest items can't be sent.")
		return
	if Mail.full(to.id):
		message.emit("%s's mailbox is full." % to.name)
		return
	if not Mail.send(it, to.id, hero_name, cls):
		message.emit("The mail could not be sent.")
		return
	bag.remove_at(i)
	message.emit("%s sent to %s." % [it.name, to.name])
	Audio.sfx("stat_up", -6.0)
	inventory_changed.emit()
	saved_point.emit()


## Letter i out of his own mailbox into the bags.
func take_mail(i: int) -> void:
	var box := Mail.waiting(Game.slot)
	if not near_mailbox() or i < 0 or i >= box.size():
		return
	var it: Dictionary = box[i].item
	if bag.size() >= Items.BAG_SIZE and not (it.slot == "potion" and potion_count() > 0):
		message.emit("Your bags are full.")
		return
	if not Mail.take(Game.slot, i):
		message.emit("The mailbox won't open.")
		return
	add_item(it)
	Audio.sfx("stat_up", -6.0)
	saved_point.emit()


func near_gambler() -> bool:
	return Combatant.now() < gambler_until


func near_tanner() -> bool:
	return Combatant.now() < tanner_until


## By a town's blacksmith, leatherworker or tailor ("" none): who it is.
func near_crafter() -> String:
	return crafter_trade if Combatant.now() < crafter_until else ""


## By any of the town's vendors (merchant, gambler, tanner, wizard, the crafters): each buys the
## hero's things.
func near_vendor() -> bool:
	return near_merchant() or near_gambler() or near_tanner() or near_wizard() or near_crafter() != ""


## What the townsfolk say after a sale or the work, one at random (never what was bought: that
## shows).
const THANKS := {
	"merchant": ["Thank you for your business.", "A pleasure. Come again.", "Good choice. Safe roads to you.",
		"Always happy to serve.", "Much obliged, traveller."],
	"gambler": ["Thank you for your business.", "A pleasure, friend. Another?", "Ha! That's how the dice fall.",
		"Fortune smiles on the bold. Again?"],
	"wizard": ["Thank you for your business.", "There. Handle it with care.", "Neatly done, if I say so myself.",
		"Come back when you need me again."],
	"tanner": ["Thank you for your business.", "There. Let it dry before the rain gets to it.", "Now that's a proper colour.",
		"Pleasure doing business.", "Wear it well."],
	"blacksmith": ["Thank you for your business.", "There. Wear it well.", "Good steel deserves a good shape. Come again.",
		"Pleasure doing business. Mind, it's still warm."],
	"leatherworker": ["Thank you for your business.", "There you are. It'll serve you well.", "A fine piece. Come back any time.",
		"Pleasure doing business."],
	"tailor": ["Thank you for your business.", "Marvellous. You look like a new person.", "There. Now that suits you.",
		"Do come again, darling."],
}


var _thanked_at := -100.0


## `who` says thank you after a sale (THANKS of his trade); not again for every one of a row of them.
func _thanks(who: String, trade: String) -> void:
	if Combatant.now() - _thanked_at < 6.0:
		return
	_thanked_at = Combatant.now()
	npc_say(who, (THANKS[trade] as Array).pick_random())


## At a town's crafter: the armour piece `it` (worn or in the bags) reforged (retailored) to the
## look `style` (one of Items.looks), for Items.reforge_cost; only by the crafter of its kind.
func reforge_item(it: Dictionary, style: String) -> void:
	var trade := near_crafter()
	if trade == "" or Items.look(it, cls) == style:
		return
	var label := ""
	for lk: Array in Items.looks(it, cls, trade):
		if lk[0] == style:
			label = lk[1]
	if label == "":
		return
	var cost := Items.reforge_cost(it)
	if money < cost:
		npc_say(crafter_name, "That's %s, and you have %s" % [Items.money_text(cost), Items.money_text(money)])
		return
	money -= cost
	Items.reforge(it, style, cls)
	_thanks(crafter_name, trade)
	Audio.sfx("coins", -4.0)
	if trade == "blacksmith":
		Audio.sfx("hit_mace_metal1", -8.0)
	apply_gear()
	inventory_changed.emit()
	saved_point.emit()


## At a town's tanner: the armour piece `it` (worn or in the bags) dyed `dye` (or given that
## finish), for Items.dye_cost.
## `part`: one of its parts (Items.dye_parts): "dye" all of it (or its main part), "dye2" its
## second part, "dye3" a robe's belt, these two in a cloth dye.
func dye_item(it: Dictionary, dye: String, part := "dye") -> void:
	if not near_tanner() or not Items.dyeable(it):
		return
	var label := ""
	for p: Array in Items.dye_parts(it):
		if p[0] == part:
			label = p[1]
	if part != "dye":
		if label == "" or not Items.CLOTH_DYES.has(dye):
			return
	elif not dye in Items.dyes_for(Items.dye_kind(it), true):
		return
	if String(it.get(part, "")) == dye:
		return
	var cost := Items.dye_cost(it)
	if money < cost:
		npc_say(tanner_name, "That's %s, and you have %s" % [Items.money_text(cost), Items.money_text(money)])
		return
	money -= cost
	if part != "dye":
		it[part] = dye
	else:
		Items.dye(it, dye)
	_thanks(tanner_name, "tanner")
	Audio.sfx("coins", -4.0)
	apply_gear()
	inventory_changed.emit()
	saved_point.emit()


## Gambling (Items.gamble): pays the price, the item is made now and goes into the bags.
func gamble(base: Dictionary) -> bool:
	if not near_gambler():
		return false
	var price := Items.gamble_price(base)
	if money < price:
		npc_say(gambler_name, "That's %s, friend, and you have %s" % [Items.money_text(price), Items.money_text(money)])
		return false
	if bag.size() >= Items.BAG_SIZE:
		message.emit("Your bags are full.")
		return false
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var it := Items.gamble(base, cls, rng)
	money -= price
	add_item(it)
	message.emit("You gamble on the %s: %s (%s)" % [base.name, it.name, String(it.rarity).capitalize()])
	World.float_text(global_position + Vector3(0, 2.8, 0), it.name, Items.color(it), 36, self)
	_thanks(gambler_name, "gambler")
	Audio.sfx("coins", -4.0)
	inventory_changed.emit()
	saved_point.emit()
	return true


func near_wizard() -> bool:
	return Combatant.now() < wizard_until


## At a town's wizard: the enchantment of an item (bag index i, or -1: the main-hand weapon)
## drawn back out into its orb, for Items.extract_cost. The weapon keeps the rest of itself.
## At a town's wizard: sent to the town of a zone he has been to (the world map picks it), in
## front of its wizard, for TELEPORT_COST. Not in a fight, not to the zone he stands in.
const TELEPORT_COST := 10000       ## 1g


func teleport_to(cell: Vector2i) -> void:
	if not near_wizard() or World.zones == null or World.dungeon:
		return
	if not visited.has(Quests.key_of(cell)) or cell == World.zones.cell_of(global_position):
		return
	if stats.in_combat():
		npc_say(wizard_name, "Not with enemies at your heels")
		return
	if money < TELEPORT_COST:
		npc_say(wizard_name, "That costs %s, and you have %s" % [Items.money_text(TELEPORT_COST), Items.money_text(money)])
		return
	if _travelling:
		return
	_travelling = true
	var who := wizard_name
	var screen: LoadingScreen = await LoadingScreen.cover(Vector3(cell.x, 0, cell.y) * Terrain.SIZE, cls)
	var z: Zone = World.zones.ensure(cell)
	_travelling = false
	if z == null or z.settlement == null:
		LoadingScreen.uncover(screen)
		return
	money -= TELEPORT_COST
	var at := z.settlement.to_global(Settlement.WIZARD_AT + Vector3(2.5, 0, 1.0))
	at.y = World.height_at(at.x, at.z) + 0.1
	global_position = at
	velocity = Vector3.ZERO
	set_target(null)
	model.anim.set_move("idle")
	message.emit("%s sends you to %s (%s)" % [who, z.town_name if z.town_name != "" else "the town", Items.money_text(TELEPORT_COST)])
	Audio.sfx("coins", -4.0)
	inventory_changed.emit()
	saved_point.emit()
	await LoadingScreen.uncover(screen)


func extract_enchant(i: int) -> void:
	if not near_wizard():
		return
	var it: Dictionary = equipped.get("main" if i == -1 else "ranged", {}) if i < 0 else (bag[i] if i < bag.size() else {})
	var en := String(it.get("enchant", ""))
	if en == "":
		return
	var cost := Items.extract_cost(it)
	if money < cost:
		npc_say(wizard_name, "That costs %s, and you have %s" % [Items.money_text(cost), Items.money_text(money)])
		return
	var orb := Items.orb(en, Items.enchant_level(it))
	if not add_item(orb):
		npc_say(wizard_name, "You've no room in your bags for the orb")
		return
	money -= cost
	it.erase("enchant")
	it.erase("enchant_lvl")
	message.emit("%s extracts the %s from your %s (%s)" % [wizard_name, orb.name, it.name, Items.money_text(cost)])
	World.float_text(global_position + Vector3(0, 2.4, 0), String(orb.name), Items.ENCHANTS[en].color, 40, self)
	_thanks(wizard_name, "wizard")
	Audio.sfx("coins", -4.0)
	if i < 0:
		apply_gear()
	inventory_changed.emit()
	saved_point.emit()


## At a merchant or a gambler (he buys back too): sells bag item i.
func sell(i: int) -> void:
	if i < 0 or i >= bag.size() or not near_vendor():
		return
	var it: Dictionary = bag[i]
	if String(it.get("kind", "")) == "golden_lamp":
		if near_merchant():
			sell_lamp(merchant_name)
		else:
			message.emit("Only a merchant can pay what this is worth.")
		return
	if it.slot == "quest":
		message.emit("Not this one: it should go back to someone who knows its value.")
		return
	var price := Items.sell_price(it)
	if it.slot == "potion" and int(it.count) > 1:
		it.count = int(it.count) - 1
	else:
		bag.remove_at(i)
	money += price
	Audio.sfx("coins", -4.0)
	inventory_changed.emit()


## Away from a merchant: throws bag item i away (a full bag). The first right-click asks, a
## second on the same item within DISCARD_ASK s does it; a potion goes one at a time.
const DISCARD_ASK := 3.0
var _discard_ask := -1
var _discard_at := 0.0


func discard(i: int) -> void:
	if i < 0 or i >= bag.size():
		return
	var it: Dictionary = bag[i]
	if it.slot == "quest":
		message.emit("You'd better keep that.")
		return
	var t := Combatant.now()
	if _discard_ask != i or t - _discard_at > DISCARD_ASK:
		_discard_ask = i
		_discard_at = t
		message.emit("Right-click again to throw away %s" % it.name)
		inventory_changed.emit()
		return
	_discard_ask = -1
	if it.slot == "potion" and int(it.count) > 1:
		it.count = int(it.count) - 1
	else:
		bag.remove_at(i)
	message.emit("Thrown away: %s" % it.name)
	Audio.sfx("miss", -6.0)
	inventory_changed.emit()


## Whether bag item i waits for the second right-click (the bags show it).
func discard_pending(i: int) -> bool:
	return _discard_ask == i and Combatant.now() - _discard_at <= DISCARD_ASK


## The potions the merchant here has left, and in how many seconds his supply is back (0: full).
func merchant_potions() -> Array:
	var st: Dictionary = potion_stock.get(merchant_key, {})
	var now := Time.get_unix_time_from_system()
	if st.is_empty() or now >= float(st.get("refill", 0.0)):
		return [MERCHANT_POTIONS, 0.0]
	return [int(st.left), float(st.refill) - now]


func buy(item: Dictionary) -> bool:
	var price := Items.buy_price(item, stats.level)
	var left := MERCHANT_POTIONS
	if item.slot == "potion":
		left = int(merchant_potions()[0])
		if left <= 0:
			message.emit("The merchant has no more potions for now")
			return false
	if money < price:
		message.emit("Not enough money")
		return false
	if not add_item(item.duplicate(true)):
		return false
	if item.slot == "potion":
		var st: Dictionary = potion_stock.get(merchant_key, {})
		var now := Time.get_unix_time_from_system()
		if left == MERCHANT_POTIONS:
			st = {"refill": now + POTION_RESTOCK}            # the clock runs from the first one sold
		st["left"] = left - 1
		potion_stock[merchant_key] = st
	money -= price
	_thanks(merchant_name, "merchant")
	Audio.sfx("coins", -4.0)
	inventory_changed.emit()
	return true


## Puts the class's starting items (Items.starter_kit) into the empty slots: a new hero, or a
## save from before there were starting items (once: kit_given).
var kit_given := 0                    ## the version of the starting kit given (KIT)
const KIT := 4                         ## 2: gloves, boots, trousers etc. joined the kits; 3: the shaman's headdress; 4: his buckskins
## The shaman's first starting pieces, by name: made over into his own (Items.CLASS_GEAR).
const OLD_HIDES := {"Hide Vest": "chest", "Hide Breeches": "legs", "Hide Gloves": "hands", "Hide Boots": "feet", "Tribal Mace": "main", "Hide Shield": "off"}


func give_starter_kit() -> void:
	if kit_given >= KIT:
		return
	var had := kit_given
	kit_given = KIT
	var kit := Items.starter_kit(cls)
	if had > 0 and cls == "shaman":
		# His old starting pieces, worn or in the bag, are the new ones now; their stats stay (and
		# an enchantment, a dye put on them).
		for it: Dictionary in equipped.values() + bag:
			var slot := String(OLD_HIDES.get(String(it.get("name", "")), ""))
			if slot != "" and slot == String(it.get("slot", "")) and int(it.get("ilvl", 0)) == 1:
				it.name = kit[slot].name
				if kit[slot].has("class"):
					it["class"] = kit[slot]["class"]
					if String(it.get("dye", "")) == String(Items.CLASS_LEATHER[cls]):
						it.erase("dye")
	if had >= 2:
		# Only what is new since: the shaman's headdress, into the bag if his head is covered.
		if cls == "shaman":
			if had == 2 and equipped.has("head"):
				add_item(kit.head)
			elif had == 2:
				equipped["head"] = kit.head
			apply_gear()
		return
	for slot in kit:
		if not equipped.has(slot):
			equipped[slot] = kit[slot]
	apply_gear()


## Puts the equipped items' stats onto the combat numbers and the weapons into the hands.
func apply_gear() -> void:
	stats.gear = Items.totals(equipped)
	stats.gear.erase("damage")                  # not a stat: the weapon's own (weapon_damage)
	stats.weapon_damage = float(Items.weapon_damage(equipped.get("main", {})))
	_off_damage = float(Items.weapon_damage(equipped.get("off", {})))
	_ranged_damage = float(Items.weapon_damage(equipped.get("ranged", {})))
	stats.recompute()
	if bear:
		stats.attack = stats.magic
		stats.weapon_mult = Rules.weapon_mult(Rules.weapon_ref(stats.level))
	_show_weapons()
	inventory_changed.emit()


## Head item armor type -> headgear model.
const HEADGEAR := {
	"plate": "res://assets/characters/warrior/helmet.glb", "mail": "res://assets/gear/coif.glb",
	"leather": "res://assets/gear/cowl.glb", "cloth": "res://assets/gear/hood.glb",
}

## Armor layers worn over the body (tools/pipeline/armor.py).
const LEG_LAYERS := {"plate": "res://assets/characters/warrior/plate_legs.glb"}
const SHOULDER_LAYERS := {"plate": "res://assets/characters/warrior/plate_shoulders.glb"}

## Weapon kind -> model. The class's own model wins when it is of the same kind (the warlock's
## green staff, the warrior's sword).
const WEAPON_MODELS := {
	"sword": "res://assets/characters/warrior/sword.glb", "axe": "res://assets/weapons/axe.glb",
	"mace": "res://assets/weapons/mace.glb", "dagger": "res://assets/weapons/dagger.glb",
	"staff": "res://assets/weapons/staff.glb",
	"greatsword": "res://assets/weapons/greatsword.glb", "greataxe": "res://assets/weapons/axe.glb",
	"maul": "res://assets/weapons/mace.glb",
}
## Two-handed weapons are the one-handed models, larger, the sword with a longer grip (tools/pipeline/
## greatsword.py; a 1H sword a bit smaller than the
## warrior's greatsword model).
## Models of a class's own in place of these (tools/pipeline/tribal_weapons.py).
const CLASS_WEAPONS := {"shaman": {
	"mace": "res://assets/weapons/mace_shaman.glb", "axe": "res://assets/weapons/axe_shaman.glb",
	"shield": "res://assets/weapons/shield_shaman.glb"}}
const OFF_SIZE := 0.85
const WEAPON_SIZE := {"sword": 0.85, "greatsword": 1.2, "greataxe": 1.62, "maul": 1.68}


## The hero's look follows what is worn (the starting items explain the class look): the main
## hand's weapon (empty hands without one; the class's own model when it is of the same kind),
## a bow, the off hand's shield or weapon, headgear by armor type, plate legs and pauldrons with
## plate pieces, a robe with a cloth chest.
func _show_weapons() -> void:
	var c: Dictionary = CLASSES[cls]
	var worn := Items.shown(equipped)          # (not the pieces in the invisible dye)
	var main: Dictionary = worn.get("main", {})
	var kind := String(main.get("kind", ""))
	if WEAPON_MODELS.has(kind):
		var path: String = WEAPON_MODELS[kind]
		if c.has("weapon") and String(c.weapon).get_file().begins_with(kind):
			path = c.weapon
		path = CLASS_WEAPONS.get(cls, {}).get(kind, path)
		model.equip_model("weapon", path, Vector3.ZERO if kind == "staff" else null, float(WEAPON_SIZE.get(kind, 1.0)))
		# (a staff keeps its own hold, upright in one hand: the other one casts)
		model.set_two_handed(Items.two_handed(kind) and kind != "staff")
	else:
		model.equip_model("weapon", "")
		model.set_two_handed(false)
	model.equip_model("bow", "res://assets/weapons/bow.glb" if String(worn.get("ranged", {}).get("kind", "")) == "bow" else "")
	var off_kind := String(worn.get("off", {}).get("kind", ""))
	model.equip_model("shield", CLASS_WEAPONS.get(cls, {}).get("shield", "res://assets/weapons/shield.glb") if off_kind == "shield" else "")
	var off_like := String(Items.OFFHANDS[off_kind].like) if off_kind in Items.OFF_WEAPONS else ""
	var off_model: String = CLASS_WEAPONS.get(cls, {}).get(off_like, WEAPON_MODELS[off_like]) if off_like != "" else ""
	model.equip_model("offhand", off_model, null, float(WEAPON_SIZE.get(off_like, 1.0)) * (1.0 if off_like == "dagger" else OFF_SIZE))     # (like the main hand's, a little smaller)
	_show_enchants(true)
	if model.mh != "":
		model.set_dress(mh_dress(cls, worn))      # the MakeHuman body: its own gear
		return
	var head: Dictionary = worn.get("head", {})
	var helm := String(HEADGEAR.get(head.get("kind", ""), "")) if not head.is_empty() else ""
	if Items.cloth_style(head) == "jellycap":
		helm = "res://assets/gear/head_jellycap.glb"
	elif String(head.get("kind", "")) == "leather":
		helm = "res://assets/gear/head_mask.glb"                 # leather: a mask
	model.equip_model("helmet", helm if ResourceLoader.exists(helm) else "")
	model.set_hood_color(Items.cloth_colors(head))
	var legs_kind := String(worn.get("legs", {}).get("kind", ""))
	model.set_layer("legs", LEG_LAYERS.plate if legs_kind == "plate" else "")
	var chest_kind := String(worn.get("chest", {}).get("kind", ""))
	model.set_layer("shoulders", SHOULDER_LAYERS.plate if chest_kind == "plate" else "")
	var robe: Array = ROBES.get(cls, ROBE_PLAIN)
	model.set_robe(robe[0] if chest_kind == "cloth" else Color.TRANSPARENT, robe[1], robe[2])
	# The class outfit shows where armor is worn; elsewhere the plain shirt, cloth trousers and
	# shoes under it. Every class has the base body's face (the outfits' baked heads came out
	# smeared: wrong skin tones, faces off their place).
	var pick := [0.0]
	for slot in ["chest", "hands", "legs", "feet"]:
		# Cloth handwraps and slippers: bare hands and the plain shoes (the casters' outfits
		# had coloured gloves and shoes that clashed with their robes).
		var it: Dictionary = worn.get(slot, {})
		var cloth_extremity: bool = slot in ["hands", "feet"] and it.get("kind", "") == "cloth"
		pick.append(1.0 if not it.is_empty() and not cloth_extremity else 0.0)
	model.set_pick(pick)


# --- quests (scripts/items/quests.gd) ----------------------------------------------------

signal quests_changed
var turn_in_waiting := false         ## quests done at this inn but not handed in: no room in the bags for their rewards


## Reached the inn of zone z: hand in finished quests (rewards), take on new ones.
func visit_inn(z: Zone) -> void:
	# Every quest handed in brings an item: only as many as the bags have room for. The others stay
	# done (nothing lost) until there is room (Settlement hands them in then, at the inn).
	var room := Items.BAG_SIZE - bag.size()
	var waiting := quests.finished_at(Quests.key_of(z.cell)).size()
	turn_in_waiting = waiting > room
	if turn_in_waiting:
		var short := waiting - maxi(0, room)
		message.emit("Your bags are full: make room for %d more item%s to hand in %s" % [short, "" if short == 1 else "s", "your quest" if waiting == 1 else "all your quests"])
	for q in quests.visit_inn(z, stats.level, room):
		_quest_reward(q, z)
	if quests.closed and not _board_closed_told.has(Quests.key_of(z.cell)):
		_board_closed_told[Quests.key_of(z.cell)] = true
		message.emit("The notice board of %s has nothing left for a hero of your level" % z.town_name)
	if quests.posted:
		var lair: Array = quests.active.filter(func(q): return q.has("lair") and q.zone == Quests.key_of(z.cell))
		if not lair.is_empty():
			message.emit("New quest: %s" % lair[0].title)
		else:
			message.emit("New quests on the notice board of %s" % z.town_name)
	quests_changed.emit()
	saved_point.emit()


## A quest handed in (at the inn, or to a farmer): XP, money and an item.
func _quest_reward(q: Dictionary, z: Zone) -> void:
	var gained := Quests.reward_xp(q, stats.level)
	var cash := Quests.reward_money(q)
	money += cash
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# A champion's bounty: a rare item (a quarter of the time epic); a hunt: uncommon (15% rare).
	var rarity := ("epic" if rng.randf() < 0.25 else "rare") if q.has("champion") else ("rare" if rng.randf() < 0.15 else "uncommon")
	if q.has("lair"):
		rarity = "epic" if rng.randf() < 0.34 else "rare"
	if q.has("book") or q.has("figure"):
		rarity = "rare"
	if q.has("find"):
		rarity = String(q.get("reward", "rare"))
	var item := Items.generate(int(q.level), rarity, cls, rng)
	add_item(item)
	var shown := int(gained * Rules.XP_RATE * (ZoneTypes.OUTGROWN_XP if ZoneTypes.outgrown(z.difficulty, stats.level) else 1.0))
	message.emit("%s done: %d XP, %s, %s" % [q.title, shown, Items.money_text(cash), item.name])
	Audio.sfx("level_up", -4.0)
	_gain_xp(gained)


## A farmer's quest handed in to them (Farm). False when the bags have no room for the reward
## (it stays done until there is).
func hand_in_farm(q: Dictionary, z: Zone) -> bool:
	if bag.size() >= Items.BAG_SIZE:
		message.emit("Your bags are full: make room for 1 more item to hand in your quest")
		return false
	quests.hand_in_farm(q)
	_quest_reward(q, z)
	quests_changed.emit()
	saved_point.emit()
	return true


## How far the camera may go back: a ray along the arm, short of the first rock or wall. The
## arm's sphere cast alone missed walls it started inside of: the hero (0.35 m) can stand
## closer to a wall than the sphere's radius, and then the camera went through the lair's rock.
func _camera_room() -> float:
	var dir := _arm.global_transform.basis.z.normalized()
	var from := _arm.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * (zoom + 0.5), _arm.collision_mask, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var room := zoom if hit.is_empty() else maxf(0.3, from.distance_to(hit.position) - 0.35)
	var dg := World.dungeon
	if dg:
		# In a dungeon also by its own rock (the ray slipped through the seams between the wall
		# pieces and the ceiling, and the camera showed the next corridors): out along the arm
		# until the rock or the ceiling comes within a hand's breadth, or the doorway's wall
		# at the way out (it has no collider: Dungeon.behind_door).
		var k := 0.15
		while k < room:
			var p := dg.to_local(from + dir * k)
			var q2 := Vector2(p.x, p.z)
			var d := dg.sdf(q2)
			if d > -0.15 or p.y > dg._ceil_y(q2, d) - 0.3 or dg.behind_door(p):
				return maxf(0.3, k - 0.2)
			k += 0.15
	return room


## In a tight place (his back to a wall, a low passage) the camera is pushed right up to him: he
## turns see-through as it comes close and is gone before it would look into his body, instead of
## it showing him from the inside. By the camera's distance from the line up through his body:
## untouched past CAM_SOLID, gone at CAM_GONE; a beast's body is longer (CAM_BEAST m more).
const CAM_SOLID := 1.15
const CAM_GONE := 0.7
const CAM_BEAST := 0.5
var _cam_fade := 0.0                 ## 0 solid … 1 gone, eased
var _shown_fade := 0.0               ## what the models show now


func _camera_fade(dt: float) -> void:
	var want := 0.0
	if eye == null:
		var c := camera.global_position - global_position
		c.y -= clampf(c.y, 0.2, 1.75)
		var more := CAM_BEAST if bear or wolf else 0.0
		want = clampf(inverse_lerp(CAM_SOLID + more, CAM_GONE + more, c.length()), 0.0, 1.0)
	_cam_fade = move_toward(_cam_fade, want, dt * 8.0)
	_show_fade()


## The see-through look: stealth's or the close camera's, whichever is more. In steps of a
## tenth, set only when it changes (Humanoid.set_fade goes through all his parts).
func _show_fade() -> void:
	var f := maxf(0.5 if stealthed else 0.0, snappedf(_cam_fade, 0.1))
	if f == _shown_fade:
		return
	_shown_fade = f
	model.set_fade(f)
	for beast: Node3D in [_bear_model, _wolf]:
		if beast:
			for g in beast.find_children("*", "GeometryInstance3D", true, false):
				(g as GeometryInstance3D).transparency = snappedf(_cam_fade, 0.1)


## Demonic Mastery (warlock perk, level 16): sprinting, the wings bear him a little over the
## ground (HOVER m, the body only: he still moves and collides as on foot), no steps, no
## footprints; starting the sprint he lifts off (a quick rise, overshooting a little), ending it
## he lands (settling with a small bump). Walking and running he is on his feet as anyone.
const HOVER := 0.3
const LEVITATE_HOVER := 0.45         ## the priest's Levitate floats him higher (50% over the wings)


## How high he is borne: levitating (priest) higher than on the warlock's wings.
func _hover() -> float:
	return LEVITATE_HOVER if has_passive("Levitate") and not has_passive("Demonic Mastery") else HOVER
var _fly_h := 0.0                    ## how high he is now (eased)
var _fly_v := 0.0                    ## and how fast that changes (a spring: lift-off, landing)
var _drop := 0.0                     ## the body lowered onto the ground (sitting, dead), eased
var _fly_want := false               ## borne up (sprinting a moment, not stopped a moment)
var _fly_on := 0.0
var _fly_off := 0.0


func flying() -> bool:
	return _fly_h > 0.12


## Borne up while sprinting: the warlock's wings (Demonic Mastery), the paladin's wings of
## light while Holy Wrath lasts (LightWings; flying as the warlock does), or the priest's Levitate
## (perk, level 4: the same hover, no wings, upright).
func _hovers() -> bool:
	return has_passive("Demonic Mastery") or levitate() or stats.has_buff("holy_wrath")


## Levitate (priest perk, level 4) works only out of combat: a hit (anything that puts him in
## combat) drops him to the ground, and in a fight he runs and sprints as anyone.
func levitate() -> bool:
	return has_passive("Levitate") and not stats.in_combat()


## Low things (a step, a kerb, a flat stone), up to STEP_UP m high, he walks onto without a jump:
## something in his way with a flat top that low, and room for him on it, he is set on its edge
## (far enough on it that the edge bears him: his body is round below). His model and the camera
## follow in a moment (_step_ease) instead of jerking up. A steep slope is no step: what lies
## behind its face isn't flat, or higher.
const STEP_UP := 0.3
var _step_ease := 0.0                ## m the picture of him still is below where he stands


func _step_up(dt: float) -> void:
	var way := Vector3(velocity.x, 0.0, velocity.z)
	if way.length() < 0.5:
		return
	var dir := way.normalized()
	var hit := KinematicCollision3D.new()
	if not test_move(global_transform, way * dt + dir * 0.02, hit) or hit.get_normal().angle_to(Vector3.UP) <= floor_max_angle:
		return
	var feet := global_position.y
	var edge := hit.get_position()
	if edge.y - feet > STEP_UP + 0.02:
		return
	# The top just behind the edge.
	var over := Vector3(edge.x, feet + STEP_UP + 0.05, edge.z) + dir * 0.08
	var q := PhysicsRayQueryParameters3D.create(over, Vector3(over.x, feet + 0.02, over.z), collision_mask, [get_rid()])
	var top := get_world_3d().direct_space_state.intersect_ray(q)
	if top.is_empty() or (top.normal as Vector3).y < 0.9:
		return
	var rise: float = (top.position as Vector3).y - feet + 0.02
	var off := Vector2(edge.x - global_position.x, edge.z - global_position.z).length()
	var on := dir * maxf(off - 0.18, 0.04)
	if test_move(global_transform, Vector3(0, rise, 0)) or test_move(global_transform.translated(Vector3(0, rise, 0)), on):
		return
	global_position += Vector3(0, rise, 0) + on
	_step_ease = minf(_step_ease + rise, STEP_UP * 1.5)


## Wedged in: in a crease where a steep slope meets another surface (the foot of a
## mountain against a boulder or a second slope, a dungeon's corner where the floor curves up
## into the wall) the capsule could sink into the collision, the feet under the ground, and
## nothing moved him any more. On a single slope his feet are never under it, so: trying to
## move, getting nowhere for UNSINK_TIME s, and the feet SUNK m or more under the ground (not
## deeper than 1 m: the way under a cave mouth's overhang) or boxed in on every side, he is put
## back where he last stood cleanly on the ground (or lifted onto it). Held by the ground
## (_held_in_ground: not even a step up allowed) he is lifted a hair.
const SUNK := 0.1
const UNSINK_TIME := 0.35
const HANG_TIME := 0.7
var _hang := 0.0                      ## s he has hung off the floor in one place, wanting to move
var _hang_at := Vector3.INF
var _hung_at := Vector3.INF           ## where he hung last, and when
var _hung_t := -100.0
var _stalled := 0.0
var _good_pos := Vector3.INF          ## the last spot he stood on cleanly, moving
var unsunk := 0                       ## times it happened (the tests)


func _unsink(before: Vector3, want: float, dt: float) -> void:
	var ground := World.height_at(global_position.x, global_position.z)
	var under := ground - global_position.y
	var moved := Vector2(global_position.x - before.x, global_position.z - before.z).length() / maxf(dt, 1e-4)
	if is_on_floor() and under < 0.04 and moved > 0.5:
		_good_pos = global_position
	# A jump refused (still on the floor, not risen at all): held by the ground as well.
	if velocity.y > 1.0 and is_on_floor() and absf(global_position.y - before.y) < 0.0005 and not is_on_ceiling() and _held_in_ground():
		_lift_free(under, ground)
		return
	if want > 0.5 and moved < 0.15 * want and under < 1.0 and not flying() and not swimming and not stats.stunned():
		_stalled += dt
		_stall_total += dt
	else:
		_stalled = 0.0
		_stall_total = 0.0
	# A long stall the guard leaves alone (pressing on a wall, or a trap it doesn't know):
	# logged once in a while all the same, for the cases it misses.
	if _stall_total > STALL_LOG and Combatant.now() - _stall_logged > 10.0:
		_stall_logged = Combatant.now()
		_stuck_log("STALLED %.1f s (guard did not act)" % _stall_total, under, ground, Vector3.INF)
	# Hanging: held off the floor between two things (a camp's crates), trembling there: each step
	# moved him a little, so it never counted as a stall.
	if want < 0.5 or global_position.distance_to(_hang_at) > 0.15 or flying() or swimming or stats.stunned():
		_hang = 0.0
		_hang_at = global_position
	elif not is_on_floor():
		_hang += dt
	if _hang > HANG_TIME and _blocked_ways() < 2:
		_hang = 0.0                  # (only leaning on something: he can step back)
	if _hang > HANG_TIME:
		_hang = 0.0
		_hang_at = Vector3.INF
		unsunk += 1
		var off := _good_pos.distance_to(global_position) if _good_pos != Vector3.INF else INF
		var again := Combatant.now() - _hung_t < 10.0 and _hung_at.distance_to(global_position) < 1.0
		_hung_t = Combatant.now()
		_hung_at = global_position
		# (again at the same place: well away from it, or he went right back in)
		var back := _good_pos + Vector3(0, 0.05, 0) if off > 0.4 and off < 6.0 and not again else _free_spot(global_position, 1.2 if again else 0.8)
		_stuck_log("FREED (hanging)", under, ground, back)
		global_position = back
		velocity = Vector3.ZERO
		_stalled = 0.0
		_stall_total = 0.0
		return
	if _stalled < UNSINK_TIME:
		return
	_stalled = 0.0
	if under > SUNK:
		# (The ground as he collides with it: two flat triangles to a square, up to 0.12 m off
		# height_at's curved one where it twists.)
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.0, 0), global_position - Vector3(0, 0.3, 0), collision_mask, [get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and String((hit.collider as Node).name).begins_with("TerrainCollision"):
			ground = (hit.position as Vector3).y
			under = ground - global_position.y
	# Stuck for real: sunk into the ground, or boxed in (a step of 0.3 m every way, lifted clear of
	# the floor, runs into something). Against a plain wall he can always step back: left alone.
	if under <= SUNK and not _boxed_in():
		if not is_on_ceiling() and _held_in_ground():
			_lift_free(under, ground)
		return
	unsunk += 1
	var to := _good_pos if _good_pos != Vector3.INF and _good_pos.distance_to(global_position) < 6.0 else Vector3(global_position.x, ground + 0.15, global_position.z)
	to.y += 0.05
	if under <= SUNK and to.distance_to(global_position) < 0.4:
		to = _free_spot(to)          # (he stood right there, cleanly, when it took hold: back there he was held again, for good)
	_stuck_log("FREED (%s)" % ("sunk" if under > SUNK else "boxed in"), under, ground, to)
	global_position = to
	velocity = Vector3.ZERO
	_stall_total = 0.0


## The nearest place he can move from: a few centimetres off what he touches (one box touched at
## just its margin refused him every way), else on the ground round him, further and further out.
## `else_`: when there is none. `least`: at least so many m away.
func _free_spot(else_: Vector3, least := 0.0) -> Vector3:
	var was := global_transform
	var tries: Array[Vector3] = []
	var away := Vector3.ZERO
	for i in get_slide_collision_count():
		away += get_slide_collision(i).get_normal()
	away.y = 0.0
	if away.length() > 0.01 and least <= 0.0:
		for k: float in [0.05, 0.15, 0.3]:
			tries.append(was.origin + away.normalized() * k + Vector3(0, 0.03, 0))
	var on := -global_basis.z                    # (the way he faces first: on through a gap rather than back)
	for r: float in [0.15, 0.4, 0.8, 1.2, 1.8, 2.5, 3.5]:
		if r < least:
			continue
		for k in 12:
			var q := was.origin + on.rotated(Vector3.UP, TAU * ((k + 1) / 2) / 12.0 * (1 if k % 2 else -1)) * r
			tries.append(Vector3(q.x, World.height_at(q.x, q.z) + 0.1, q.z))
	var found := else_
	var sq := PhysicsShapeQueryParameters3D.new()
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.5
	sq.shape = body
	sq.collision_mask = collision_mask
	sq.exclude = [get_rid()]
	for p in tries:
		if absf(p.y - was.origin.y) > 1.5 and p.y > was.origin.y:
			continue
		if World.dungeon:
			var l := World.dungeon.to_local(p)
			if World.dungeon.sdf(Vector2(l.x, l.z)) > -0.45:
				continue
		sq.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, 1.1, 0))
		if not get_world_3d().direct_space_state.intersect_shape(sq, 1).is_empty():
			continue                                        # (inside something)
		global_position = p
		if not _boxed_in():
			found = p
			break
	global_transform = was
	return found


## Fallen through the world (a save from an older version, a gap in the ground): back on top.
func _catch_fall() -> void:
	var ground := World.height_at(global_position.x, global_position.z)
	if global_position.y < ground - 2.0:
		global_position.y = ground + 0.5
		velocity = Vector3.ZERO


## Debug: what the guard saw, appended to user://stuck.log (on Windows
## %APPDATA%\Godot\app_userdata\Oldworld3\stuck.log) and printed: where (world, zone, dungeon), how deep under the
## ground, what the body touches (collider, shape, normal, contact point relative to the feet),
## which of the four test steps were blocked, where he was moved to.
const STALL_LOG := 1.5
var _stall_total := 0.0
var _stall_logged := -100.0


## A collider for the log: its named ancestors (the generated "@Node3D@123" names skipped) and the
## model it belongs to (a mesh file beside it or under its parent).
func _what(n: Node) -> String:
	if n == null:
		return "?"
	var names := PackedStringArray()
	var a := n
	for k in 6:
		if a == null:
			break
		if not String(a.name).begins_with("@"):
			names.append(String(a.name))
		a = a.get_parent()
	var model := ""
	var par := n.get_parent()
	if par:
		for mi in par.find_children("*", "MeshInstance3D", true, false).slice(0, 3):
			var m: Mesh = (mi as MeshInstance3D).mesh
			if m and m.resource_path != "":
				model = m.resource_path.get_file().get_slice("::", 0)
				break
		if model == "" and par.scene_file_path != "":
			model = par.scene_file_path.get_file()
	return "%s%s" % ["/".join(names) if not names.is_empty() else String(n.name), " [%s]" % model if model != "" else ""]


func _stuck_log(what: String, under: float, ground: float, to: Vector3) -> void:
	var p := global_position
	var lines := PackedStringArray()
	lines.append("=== %s  %s  v%s  %s level %d" % [Time.get_datetime_string_from_system(), what, ProjectSettings.get_setting("application/config/version", "?"), cls, stats.level])
	var where := "pos %s  zone %s (%s)" % [p.snapped(Vector3.ONE * 0.01), World.zones.cell_of(p) if World.zones else "?",
		ZoneTypes.type_at(World.zones.cell_of(p), Game.seed) if World.zones else "?"]
	if World.dungeon:
		var l := World.dungeon.to_local(p)
		where += "  dungeon %s local %s sdf %.2f" % [World.dungeon.kind, Vector3(l.x, l.y, l.z).snapped(Vector3.ONE * 0.01), World.dungeon.sdf(Vector2(l.x, l.z))]
	lines.append(where)
	lines.append("ground %.3f  under %.3f  floor %s wall %s ceiling %s  floor normal %s  velocity %s  facing %.0f deg  seed %d" % [ground, under,
		is_on_floor(), is_on_wall(), is_on_ceiling(), get_floor_normal().snapped(Vector3.ONE * 0.01) if is_on_floor() else Vector3.ZERO,
		velocity.snapped(Vector3.ONE * 0.01), rad_to_deg(rotation.y), Game.seed])
	var g := Vector2(World.height_at(p.x + 0.5, p.z) - World.height_at(p.x - 0.5, p.z), World.height_at(p.x, p.z + 0.5) - World.height_at(p.x, p.z - 0.5))
	lines.append("ground slope %.0f deg  heights round him (1 m): N %.2f S %.2f W %.2f E %.2f" % [rad_to_deg(atan(g.length())),
		World.height_at(p.x, p.z - 1) - ground, World.height_at(p.x, p.z + 1) - ground, World.height_at(p.x - 1, p.z) - ground, World.height_at(p.x + 1, p.z) - ground])
	for ci in get_slide_collision_count():
		var c := get_slide_collision(ci)
		var col := c.get_collider() as Node
		var sh: Variant = c.get_collider_shape()
		lines.append("  touch %s %s  normal %s  at %s" % [_what(col),
			(sh as CollisionShape3D).shape.get_class() if sh is CollisionShape3D else "?", c.get_normal().snapped(Vector3.ONE * 0.01), (c.get_position() - p).snapped(Vector3.ONE * 0.01)])
	var from := global_transform.translated(Vector3(0, 0.05, 0))
	var steps := []
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT, Vector3.UP]:
		var kc := KinematicCollision3D.new()
		if test_move(from, d * 0.3, kc):
			var cn := kc.get_collider() as Node
			steps.append("%s blocked by %s n%s" % [d, _what(cn), kc.get_normal().snapped(Vector3.ONE * 0.01)])
		else:
			steps.append("%s free" % d)
	lines.append("  steps: " + "; ".join(steps))
	lines.append("  last good %s  moved to %s" % [_good_pos.snapped(Vector3.ONE * 0.01) if _good_pos != Vector3.INF else "none", to.snapped(Vector3.ONE * 0.01) if to != Vector3.INF else "-"])
	var text := "\n".join(lines)
	print(text)
	var f := FileAccess.open("user://stuck.log", FileAccess.READ_WRITE if FileAccess.file_exists("user://stuck.log") else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_string(text + "\n")
		f.close()


## Held by the ground: where the capsule touches two of the ground's triangles at once (a crease
## in a slope by one of the heightmap's corners), the physics could hold it exactly at its margin
## and refuse it every motion, a step straight up too: he stood there for good, walking, jumping,
## and a reload put him back on the very spot (0.58.0, the foot of a mountain at x7010 z-3200).
## Lifted a millimetre he was free every way; so when nothing but the floor is there and even a
## step up is refused, he is lifted CREASE_LIFT (_unsink), and walks on.
const CREASE_LIFT := 0.02


## The same at once, with nothing but walkable ground touching him: on slopes well within his reach
## (35-40 degrees, a road's edge) one step after another was refused, and he stuck for UNSINK_TIME
## each time. Lifted a hair, the same step again.
func _slip_free(before: Vector3, wish: Vector3, dt: float) -> void:
	var want := Vector2(wish.x, wish.z).length()
	if want < 0.5 or not is_on_floor() or is_on_wall() or is_on_ceiling() or velocity.y > 1.0 or swimming or flying() or World.dungeon:
		return
	if Vector2(global_position.x - before.x, global_position.z - before.z).length() > 0.15 * want * dt or get_slide_collision_count() == 0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		for k in c.get_collision_count():
			if c.get_angle(k) > floor_max_angle:
				return
	global_position.y += CREASE_LIFT
	velocity = Vector3(wish.x, 0.0, wish.z)
	move_and_slide()


func _held_in_ground() -> bool:
	var pr := PhysicsTestMotionParameters3D.new()
	pr.from = global_transform
	pr.motion = Vector3(0, 0.05, 0)
	pr.margin = safe_margin
	pr.recovery_as_collision = true            # (as move_and_slide asks it)
	var res := PhysicsTestMotionResult3D.new()
	PhysicsServer3D.body_test_motion(get_rid(), pr, res)
	return res.get_travel().y < 0.01


func _lift_free(under: float, ground: float) -> void:
	unsunk += 1
	_stuck_log("FREED (held by the ground)", under, ground, global_position + Vector3(0, CREASE_LIFT, 0))
	global_position.y += CREASE_LIFT
	_stalled = 0.0
	_stall_total = 0.0


func _boxed_in() -> bool:
	return _blocked_ways() == 4


## In how many of the four directions a step of 0.3 m runs into something.
func _blocked_ways() -> int:
	var from := global_transform.translated(Vector3(0, 0.05, 0))
	var n := 0
	for d: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		if test_move(from, d * 0.3):
			n += 1
	return n


## Flying over a lake or a river, he keeps to the water's surface (the wings bear him HOVER over
## it) instead of following the bed down under it. Landing there, he sinks to the bed as before
## (no fall: he is in the water).


## Swimming: where the water is deeper than SWIM_DEPTH he floats, his head out of it, slower
## (SWIM_FACTOR of wading's half speed), and can't sprint or jump; breaststroke and treading
## water (SwimClips). In the sea only as far as its wall (round a pier
## a little further out, Terrain.PIER_SWIM).
const SWIM_DEPTH := 1.4                ## m of water over his feet where he floats
const SWIM_DEPTH_STROKE := 1.1         ## swimming along (lying level, the back at the surface): higher
const SWIM_FACTOR := 0.6               ## (on top of wading's half: ~2 m/s)
var swimming := false
var _stroking := false


## The height his feet float at here, or NAN when not swimming (shallower, flying, a dungeon).
func _swim_level() -> float:
	if World.zones == null or World.dungeon or flying() or stats.dead:
		return NAN
	var level: float = World.zones.water_level(global_position.x, global_position.z)
	if is_nan(level):
		return NAN
	var d := SWIM_DEPTH_STROKE if _stroking else SWIM_DEPTH
	var ground: float = World.zones.height_at(global_position.x, global_position.z)
	if ground > level - (d if swimming else SWIM_DEPTH) or global_position.y > level - d + (0.3 if swimming else 0.05):
		return NAN
	return level - d


## Should he ever end up in the water out past the sea's wall (it stood between him and the
## beach): after a moment back where he last stood safely, with a word why.
var _safe_at := Vector3.INF
var _deep_for := 0.0


func _deep_water(dt: float) -> void:
	if World.zones == null or World.dungeon or flying():
		_deep_for = 0.0
		return
	var level: float = World.zones.water_level(global_position.x, global_position.z)
	# In the water out past the sea's wall (jumped off a pier): the wall stood between him and
	# the beach, so he goes back as from deep water.
	var past := not is_nan(level) and global_position.y < level - 0.2 \
		and World.zones.past_sea_wall(global_position.x, global_position.z)
	if is_nan(level) or not past:
		_deep_for = 0.0
		if is_on_floor() or swimming:
			_safe_at = global_position
		return
	_deep_for += dt
	if _deep_for > 1.0 and _safe_at.is_finite():
		global_position = _safe_at + Vector3(0, 0.3, 0)
		velocity = Vector3.ZERO
		_deep_for = 0.0
		World.float_text(global_position + Vector3(0, 2.2, 0), "Too far out", Color(0.6, 0.8, 1.0), 40, self)


## Wading: how far in toward swimming depth he is (0 knee-deep or on land .. 1 about to float).
func _wade_depth() -> float:
	if World.zones == null or World.dungeon or flying() or not is_on_floor():
		return 0.0
	var level: float = World.zones.water_level(global_position.x, global_position.z)
	if is_nan(level):
		return 0.0
	return smoothstep(0.5, SWIM_DEPTH, level - global_position.y)


func _under_water() -> bool:
	if World.zones == null or World.dungeon:
		return false
	var level: float = World.zones.water_level(global_position.x, global_position.z)
	return not is_nan(level) and global_position.y < level - 0.1


func _over_water() -> void:
	if not _fly_want or World.zones == null or World.dungeon:
		return
	var level: float = World.zones.water_level(global_position.x, global_position.z)
	if is_nan(level) or global_position.y >= level:
		return
	global_position.y = level
	velocity.y = maxf(velocity.y, 0.0)


const FLOOR_SLOPE := 45.0             ## degrees of slope he can walk up
const FLY_SLOPE := 60.0               ## ... and fly up (Demonic Mastery)

func _fly_process(dt: float) -> void:
	var up := _hovers() and sprinting and camp == null and not stats.dead and not bear
	# A sprint flickering on and off (stamina at its end, Fel Stamina topping it up) mustn't bounce
	# him: up only after sprinting a moment, down only after not sprinting a moment.
	if up:
		_fly_on += dt
		_fly_off = 0.0
	else:
		_fly_off += dt
		_fly_on = 0.0
	if _fly_on > 0.15:
		_fly_want = true
	elif _fly_off > 0.25:
		_fly_want = false
	if _fly_want and not up and has_passive("Levitate") and not has_passive("Demonic Mastery") and stats.in_combat():
		_fly_want = false                # Levitate broken by a hit: he drops at once
		_fly_v = minf(_fly_v, -3.0)
	var goal := _hover() if _fly_want else 0.0
	# On his wings he climbs steeper slopes (FLY_SLOPE degrees, on foot FLOOR_SLOPE).
	floor_max_angle = deg_to_rad(FLY_SLOPE if _fly_want else FLOOR_SLOPE)
	if model:
		model.set_fly(_fly_want, has_passive("Levitate"), cls == "paladin")     # the flying pose (levitating: upright, calm)
	# A spring, a little under-damped (lift-off overshoots a bit, landing bumps once), stepped in
	# small fixed slices: in one step per frame, a slow frame swung it ever wider (he leapt up and
	# down and went on doing so).
	var left := minf(dt, 0.25)
	while left > 0.0:
		var h := minf(left, 1.0 / 120.0)
		_fly_v += ((goal - _fly_h) * 90.0 - _fly_v * 14.0) * h
		_fly_h = clampf(_fly_h + _fly_v * h, 0.0, _hover() * 1.6)
		left -= h


## Sitting at a camp fire or lying dead on a hill: the body tilted with the slope and down onto
## the ground under it (upright, the downhill side hung in the air). Standing, it is upright.
func _ground_tilt(dt: float) -> void:
	var want := Vector2.ZERO
	var drop := 0.0
	if camp or stats.dead:
		var yaw := global_rotation.y + model.rotation.y
		want = World.tilt_to(World.ground_normal(global_position.x, global_position.z, 0.7), yaw)
		drop = clampf(World.height_at(global_position.x, global_position.z) - global_position.y, -0.3, 0.1)
	_fly_process(dt)
	var k := 1.0 - exp(-6.0 * dt)
	var sway := _whirl_sway(dt)
	model.rotation.x = lerpf(model.rotation.x, want.x, k) + sway.x
	model.rotation.z = lerpf(model.rotation.z, want.y, k) + sway.y
	_drop = lerpf(_drop, drop, k)                     # (sitting down, lying dead: eased)
	_step_ease *= exp(-14.0 * dt)
	model.position.y = _drop + _fly_h + _fly_bob() - _step_ease    # (the lift-off and the landing as they are, on top)


## Whirlwind: the spinning body sways left and right (and a little to and fro, a figure of
## eight) and leans into it, as if strafing back and forth, so the blade's trail smears into a
## ribbon instead of a flat disc at the chest when he spins on the spot. Sets model.position's
## x and z; returns the lean to add to model.rotation (x, z), this frame's sway only.
const WHIRL_SWAY := 0.35          ## m to each side
const WHIRL_SWAY_T := 1.4         ## s for once left and right
const WHIRL_LEAN := 0.14          ## rad leaning into it at the fastest (about 8°)
var _sway_t := 0.0
var _sway_amt := 0.0
var _sway_lean := Vector2.ZERO    ## the lean added last frame (taken off again first)


func _whirl_sway(dt: float) -> Vector2:
	model.rotation.x -= _sway_lean.x
	model.rotation.z -= _sway_lean.y
	_sway_amt = move_toward(_sway_amt, 1.0 if whirling else 0.0, dt * (2.0 if whirling else 3.0))
	if _sway_amt <= 0.0:
		_sway_t = 0.0
		model.position.x = 0.0
		model.position.z = 0.0
		_sway_lean = Vector2.ZERO
		return _sway_lean
	_sway_t += dt
	var w := TAU / WHIRL_SWAY_T
	var side := sin(w * _sway_t) * WHIRL_SWAY * _sway_amt
	var fore := sin(2.0 * w * _sway_t) * WHIRL_SWAY * 0.35 * _sway_amt
	model.position.x = side
	model.position.z = -fore
	# Leaning toward where the sway pulls (its acceleration: against the offset), about the
	# hero's forward axis for the side to side, his right axis for the to and fro; given in the
	# spinning model's own frame.
	var lean_side := -sin(w * _sway_t) * WHIRL_LEAN * _sway_amt      # + : leaning right (+ fore: forward)
	var lean_fore := -sin(2.0 * w * _sway_t) * WHIRL_LEAN * 0.4 * _sway_amt
	var tilt := Vector3(-lean_fore, 0.0, -lean_side)                 # (about x: to and fro, about z: to the side)
	tilt = tilt.rotated(Vector3.UP, -model.rotation.y)
	_sway_lean = Vector2(tilt.x, tilt.z)
	return _sway_lean


## Flying, he rides up and down with the wing beats (FLY_BOB m each way): lifted by each
## downstroke, sinking a little as the wings come up again. Added straight on (through the
## spring it came out smaller and late).
const FLY_BOB := 0.1
func _fly_bob() -> float:
	var up := clampf(_fly_h / _hover(), 0.0, 1.0)
	if up <= 0.0:
		return 0.0
	var light := get_node_or_null("LightWingsFx") as LightWings
	if light:
		return -sin(light.beat_phase() - 0.5) * FLY_BOB * up
	if _wings == null:
		return sin(Time.get_ticks_msec() / 1000.0 * 0.7 * TAU) * FLY_BOB * 0.5 * up     # levitating: a slow float
	var ph := _wings.beat_phase()
	return -sin(ph - 0.5) * FLY_BOB * up


## Falling: landing faster than from FALL_SAFE m hurts, FALL_HURT of max health for every
## metre more (from about 26 m it kills). Measured by the speed at landing, not the height
## (a teleport down into a dungeon is no fall).
const FALL_SAFE := 6.0
const FALL_HURT := 0.05
var _fell_at := -100.0               ## when a fall last hurt him (the death message)
var died_falling := false            ## the last death was a fall


func _land(speed: float) -> void:
	var height := speed * speed / (2.0 * GRAVITY)       # (as from how high, falling freely)
	if OS.get_cmdline_user_args().has("--fall-log"):
		print("LAND at %.1f m/s, as from %.1f m, hp %d/%d" % [speed, height, stats.hp, stats.max_hp])     # test
	# (Slow Fall, rogue, level 6: three times as far unhurt, and half the damage beyond.)
	var light := has_passive("Slow Fall")
	var safe := FALL_SAFE * (3.0 if light else 1.0)
	if height <= safe or stats.dead or stats.has_buff("holy_wrath"):       # (his wings of light catch him)
		return
	var dmg := maxi(1, ceili(stats.max_hp * FALL_HURT * (0.5 if light else 1.0) * (height - safe)))
	_fell_at = Combatant.now()
	stats.take_damage(dmg, false, null)
	World.float_text(global_position + Vector3(0, 2.2, 0), "-%d" % dmg, Color(1, 0.3, 0.25), 36, self)
	Audio.sfx("hit", -2.0, 0.7)


## Slow fall (warlock, Demonic Mastery): falling faster than off a jump, his wings beat and he
## falls at half the speed (half the pull: and half as hard a landing).
func slow_falling() -> bool:
	return has_passive("Demonic Mastery") and not is_on_floor() and velocity.y < -(JUMP_VELOCITY + 0.5)


## Lava (a volcano's crater, flows and lake): in it or right next to it the hero burns,
## LAVA_BURN of max health a second, in ticks every half second.
const LAVA_BURN := 0.2
var _lava_t := 0.0


func _lava_process(dt: float) -> void:
	if World.zones == null or not World.zones.lava_at(global_position):
		_lava_t = 0.0
		return
	_lava_t += dt
	if _lava_t >= 0.5:
		_lava_t -= 0.5
		stats.take_damage(maxi(1, ceili(stats.max_hp * LAVA_BURN * 0.5)), false, null)
		World.float_text(global_position + Vector3(0, 2.4, 0), "Lava!", Color(1.0, 0.5, 0.1), 34, self)
		Audio.sfx("fireball", -8.0)


## The enemy under the mouse (not while a button is held or over the HUD): its tooltip next to
## the cursor. Looked up ten times a second.
var _hover_t := 0.0


func _hover_process(dt: float) -> void:
	_hover_t -= dt
	if _hover_t > 0.0:
		return
	_hover_t = 0.1
	var vp := get_viewport()
	if _lmb or _rmb or Input.mouse_mode != Input.MOUSE_MODE_VISIBLE or vp.gui_get_hovered_control() != null:
		Tip.clear_mouse()
		return
	var e := enemy_at(vp.get_mouse_position())
	if e == null:
		Tip.clear_mouse()
		return
	Tip.at_mouse(_enemy_tip(e), e.plate_color().lerp(Color.WHITE, 0.3))


const BEHAVIOR_TEXT := {
	"aggressive": "Attacks on sight, from far off.",
	# ("normal": nothing said, the usual)
	"passive": "Attacks only when you come very close.",
	"defensive": "Leaves you alone unless attacked.",
}


## The hero's quests an enemy counts for (its kind's hunts; a champion's bounty for that very
## champion): [title, have, need] each.
func quests_for(e: Enemy) -> Array:
	if e == null or e.controller != null:
		return []
	var champ := e.champion if e.rank == "" else ""
	var key := Quests.champion_key(e).get_slice("|", 0) if champ != "" else ""
	var out := []
	for q: Dictionary in quests.active:
		if q.has("lair") or String(q.get("kind", "")) != e.kind:
			continue
		if q.has("champion") and (q.champion != champ or q.zone != key):
			continue
		out.append([String(q.title), int(q.have), int(q.need)])
	return out


## "Trouble with Wolves: 2 of 8" (or "done").
static func quest_line(q: Array) -> String:
	return "%s: %s" % [q[0], ("%d of %d" % [q[1], q[2]]) if q[1] < q[2] else "done"]


func _enemy_tip(e: Enemy) -> String:
	var rank: String = {"elite": "Elite", "champion": "Champion", "boss": "Boss"}.get(e.stats.tier, "")
	var small := "Level %d%s · %d / %d health" % [e.stats.level, ("  " + rank) if rank != "" else "", e.stats.hp, e.stats.max_hp]
	var lines: Array[String] = [e.plate_name(), small]
	var how := String(BEHAVIOR_TEXT.get(e.data.behavior, ""))
	lines.append(", ".join(e.stats.types) + (" · " + how if how != "" else ""))
	if e.modifier != "":
		lines.append("Champion: %s." % e.modifier)
	if e.is_sheep():
		lines.append("Polymorphed.")
	elif e.is_feared():
		lines.append("Feared.")
	elif e.state == Enemy.State.CHASE and e.controller == null:
		lines.append("Fighting you.")
	if e.guard_hit:
		lines.append("Struck by the guards: no reward.")
	for q: Array in quests_for(e):
		lines.append("Quest: " + quest_line(q))
	return "\n".join(lines)
