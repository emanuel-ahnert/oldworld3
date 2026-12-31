class_name AbilityText
extends RefCounted
## Ability descriptions for tooltips and the spell book (hand-kept: change them with the
## abilities in player.gd; design/classes.md has the overview). Placeholders, filled in with the
## hero's current stats (left out where there is no hero): {hp:F} the share F of max health in
## HP; {phys:P[:Element]} / {spell:P:Element} the damage of power P against a same-level
## common enemy (Defense/Resistance of a typical one), without crits.

const TEXT := {
	"druid:Bear Form": "The druid becomes a bear: melee with Magic as Attack and a 2.0 s swing, Defense ×2, and shifting heals 25% of max health{hp:0.25}. No spells until you press it again to shift back",
	"druid:Grasping Roots": "Instant, 30 m: roots burst from the ground under the target, Nature damage (power 30{spell:30:Nature}), and hold it in place for 6 s (it can still attack and cast)",
	"druid:Insect Swarm": "Instant, 30 m: a swarm eats at the target for 24 s, 4% of its max health every 3 s (32% in all), and lowers its Attack by 25% meanwhile",
	"druid:Moonbeam": "Cast 2.0 s, 30 m: a column of moonlight comes down on the target, Holy damage (power 55{spell:55:Holy})",
	"druid:Rejuvenate": "Instant: heals 4% of your max health{hp:0.04} every 3 s for 24 s (32% in all{hp:0.32})",
	"druid:Thorn Lash": "Cast 1.6 s, 30 m, no mana: a Nature bolt (power 50{spell:50:Nature})",
	"hunter:First Aid": "Channelled 3 s: bandages heal 10% of your max health{hp:0.1} a second, 30% in all. Moving ends it",
	"hunter:Mark Prey": "Instant, 30 m: the target's Defense −25% for 30 s, so every physical hit on it deals more",
	"hunter:Steady Shot": "Instant arrow, 5–30 m, no mana: Physical damage (power 50{phys:50})",
	"hunter:Venom Arrow": "Instant arrow, 5–30 m: Nature damage (power 25{phys:25:Nature}) and poison, Nature damage over 15 s (power 60{phys:60:Nature} in all, a tick every 3 s)",
	"hunter:Multishot": "Instant, 5–30 m, 3 charges (one back every 6 s): three arrows at once, at the target and the two enemies nearest it, Physical damage (power 40{phys:40}) each",
	"hunter:Raptor Strike": "Instant, melee: a blow with your main-hand weapon, 20% stronger than a swing, with +10% critical hit chance and critical hits 30% harder. The target is rooted for 2 s",
	"hunter:Mongoose Bite": "Instant, melee: strike with your main-hand and off-hand weapons at once (the main hand only without an off-hand weapon). Then your melee attacks are 20% faster for 5 s",
	"hunter:Aspect of the Cheetah": "Instant, no mana: until you use it again, you move 40% faster and sprinting uses only 10% of the stamina. But every melee hit you take dazes you (half speed for 4 s)",
	"hunter:Bear Trap": "Instant, 30 s cooldown: set steel jaws on the ground at your feet. The first enemy to step in is held in place for 6 s while it bleeds Physical damage (power 60{phys:60} every 3 s, twice). The trap waits 60 s; one at a time",
	"hunter:Aimed Shot": "Cast 2 s, 5–30 m, 12 s cooldown: a carefully aimed arrow, Physical damage (power 100{phys:100}), twice a Steady Shot's",
	"hunter:Tame Beast": "Cast 5 s, 30 m: tame a wild beast (a wolf, boar, bear, spider, scorpion, scarab, snake, crab or gryphon of your level or below) to fight at your side. It follows you everywhere, attacks the enemies fighting you (your target first, else the one nearest you), hitting 5% harder and attacking and running 50% faster than in the wild, and grows with your level and the stats of your gear. Out of combat it heals 10% of its health a second. You can have one beast at a time",
	"hunter:Pet Attack": "Instant, off the global cooldown, 30 m: sends your beast at the target, even one not yet fighting you. It keeps at it until the target dies or gets away",
	"hunter:Call Beast": "Instant: calls your dismissed beast back to your side",
	"hunter:Dismiss Beast": "Cast 5 s: sends your beast away until you call it again",
	"hunter:Revive Beast": "Cast 2 s, out of combat only: brings your fallen beast back to your side with half its health",
	"hunter:Abandon Beast": "Instant: lets your beast go for good, so you can tame another",
	"hunter:Volley": "Channelled 12 s, 5–30 m, 1 min cooldown: every second an arrow at the target and at every enemy within 8 m of it, each 40% of a bow swing's Physical damage. Moving ends it, and so does the target dying or getting away",
	"mage:Arcane Missiles": "Channelled for 5 s, 30 m: five arcane missiles at the target, one a second, Arcane damage (power 55{spell:55:Arcane}) each. Costs 40% of your max mana. Moving or a stun breaks it",
	"mage:Arcane Power": "Instant, no mana: arcane power gathers around you and all the damage you deal is 30% higher for 20 s",
	"mage:Blastwave": "Instant: a wave of fire bursts out from you, Fire damage (power 63{spell:63:Fire}) to every enemy within 7 m, and slows them by 70% for 3 s",
	"mage:Blink": "Teleport 15 m forward (as far as the way is open); breaks out of stuns, roots and slows, and can be used while stunned",
	"mage:Blizzard": "Channelled for 6 s: snow and ice rain on an 8 m circle at the target; every second Ice damage (power 30{spell:30:Ice}) to each enemy in it and a 50% slow for 2 s. Moving or a stun breaks it",
	"mage:Counterspell": "Instant, off the global cooldown, 30 m: breaks off the spell the target is casting, and it can't cast that school of magic for 8 s. Only on a target that is casting; it ends your own cast",
	"mage:Evocation": "Channelled for 8 s: you draw 80% of your mana back, 10% every second. Moving or a stun breaks it",
	"mage:Fire Bolt": "Cast 1.6 s, 30 m, no mana: a Fire projectile (power 40{spell:40:Fire})",
	"mage:Fireball": "Cast 2.0 s, 30 m: a big Fire projectile (power 80{spell:80:Fire}) that sets the target alight: 5% of its max health every 3 s for 24 s (40% in all)",
	"mage:Frost Ring": "Instant: a ring of frost bursts out to 8 m around you, Ice damage (power 22{spell:22:Ice}) to every enemy in it, and freezes their feet for 8 s",
	"mage:Ice Bolt": "Cast 2.0 s, 30 m: an Ice projectile (power 65{spell:65:Ice}); slows the target by 40% for 6 s",
	"mage:Ignite": "Instant, 30 m: sets the target on fire, 5% of its max health every 3 s for 24 s (40% in all)",
	"mage:Mana Shield": "While it is on, your mana absorbs 60% of the damage you take: 1 mana for every 10 damage absorbed, or for every 20 when it comes from periodic effects (damage over time, ground effects). Use it again to turn it off. It also ends when the mana runs out",
	"mage:Polymorph": "Cast 1.5 s: turns the target into a sheep for 50 s. It wanders about, can't attack and heals 20% of its health a second; any damage turns it back (and it comes for you). One sheep at a time: a new Polymorph frees the last one",
	"mage:Town Teleport": "Cast 10 s, no mana, not in combat: you vanish in a column of arcane light and come out at your last save spot (the inn of the last town you came into), out of a dungeon too. Being attacked while you cast it breaks it",
	"paladin:Holy Shield": "For 20 s your shield blocks 20% of the damage of every melee hit you take, and the attacker takes Holy damage (power 10{spell:10:Holy}). Needs a shield",
	"paladin:Devotion Aura": "You take 15% less damage. Lasts until you choose another aura; only one aura at a time",
	"paladin:Divine Shield": "For 8 s you are immune to all damage, stuns, roots, slows, knockbacks and debuffs. Removes every debuff and hold already on you; can be cast while stunned",
	"paladin:Holy Light": "Cast 2.5 s: heals 30% of your max health{hp:0.3}",
	"paladin:Holy Seal": "For 30 s every melee hit of yours carries an extra Holy hit (power 20{phys:20:Holy}), which has a 20% chance to set off a spell enchantment on your weapon (Storm, Ember, Shadow or Frost Orb). Only one seal at a time: it replaces Seal of Wisdom",
	"paladin:Consecration": "The ground within 7 m of you turns holy for 10 s. Every second it deals Holy damage to each enemy on it (power 10{spell:10:Holy}) and heals you and your allies on it for {heal:10}",
	"paladin:Absolution": "Golden light engulfs a target below 20% health, 10 m: Holy damage at once (power 200{spell:200:Holy}). If it survives, for 20 s it deals 20% less damage, attacks 20% slower and takes 20% more damage. A killing blow makes Absolution ready again",
	"paladin:Holy Wrath": "Instant, no mana, 2 min cooldown: for 20 s wings of light grow from your back, you fly over the ground when sprinting, sprinting costs no stamina, falls don't hurt you, you deal 20% more damage, and every Righteous Strike that hits also casts Exorcism, at once and free, at a random enemy within 5 m of you. Every enemy you kill makes it last 5 s longer and takes 5 s off its remaining cooldown",
	"paladin:Exorcism": "Cast 2 s, 20 m: golden light comes down on the target, Holy damage (power 40{spell:40:Holy})",
	"paladin:Flash of Light": "Cast 1.5 s: heals 15% of your max health{hp:0.15}",
	"paladin:Seal of Wisdom": "For 30 s you regain 5% of your max mana every 2 s, and 6% with every melee hit of yours. Only one seal at a time: it replaces Holy Seal",
	"paladin:Judgment Hammer": "Throw a hammer of light at a target up to 15 m away: Holy damage (power 10{phys:10:Holy}) and half an auto-attack's Physical damage, and it is stunned for 6 s. It can't be dodged",
	"paladin:Vigor Aura": "You move 30% faster, on top of any other bonus, and sprinting uses up 70% less stamina. Lasts until you choose another aura; only one aura at a time",
	"paladin:Retribution Aura": "Your auto-attacks, Righteous Strike and Judgment Hammer deal another 10% of their Physical damage as Holy damage, and whoever hits you is struck back for 20% of an auto-attack's damage as Holy damage. Lasts until you choose another aura; only one aura at a time",
	"paladin:Righteous Strike": "A melee strike, Physical damage (power 50{phys:50})",
	"priest:Holy Burst": "Instant: holy light bursts out to 8 m around you, Holy damage (power 45{spell:45:Holy}) to every enemy in it",
	"priest:Mind Blast": "Cast 1.5 s, 30 m: destroys the target's mind with a blast of dark power, Dark damage (power 135{spell:135:Dark:0.975}), and it is stunned for 2 s",
	"priest:Suffering": "Instant, 30 m: darkness engulfs the target, Dark damage at once (power 100{spell:100:Dark}), doubled if it is below 30% health. Every enemy you kill makes Suffering ready again",
	"priest:Mind Flay": "Channelled 6 s, 30 m: shadow tears at the target's mind, Dark damage every second (power 47{spell:47:Dark:0.975} a tick, 6 ticks), and it moves 70% slower while it lasts. Moving ends it",
	"priest:Shadow Form": "Instant, 1.5 s cooldown: you take on a form of darkness until you press it again: +10% Dark damage dealt, 15% less damage taken, 25% of the Dark damage you deal heals you, shadow spells cost half the mana and crit 25% more often, and nothing resists your shadow: neither its element nor a high Resistance lowers it. Entering it ends your Ward of Light and Renewal. Leaving it costs nothing",
	"priest:Mend": "Cast 2 s: heals {heal:95} health",
	"priest:Dark Command": "Instant, 30 m, 10 s cooldown: commands an enemy to attack a random enemy within 10 m of it, or one under your Mind Control, for up to 20 s. Every second it may break free: not in the first 5 s, then with a 10% chance, 20% from 8 s, 30% from 12 s and 50% from 15 s on. What it kills counts as your kill. Bosses are immune",
	"priest:Mind Control": "1.5 s cast, 30 s cooldown: an ordinary or elite enemy (no champion or boss) fights for you until the fight ends, with 50% more damage and attack speed: it attacks your target, or else the nearest enemy fighting you, and follows you when there is none. Your own attacks can't hurt it, and its kills count as yours. You can control several at once. When the fight is over it goes back home",
	"priest:Mind Pain": "Instant, 30 m: Dark damage every 3 s for 24 s (power 43{spell:43:Dark:1.3} a tick)",
	"priest:Renewal": "Instant: heals {heal:15} health every 3 s for 24 s ({heal:120} in all)",
	"priest:Smite": "Cast 1.8 s, 30 m, no mana: strikes the target with holy light at once, golden rays bursting out of it (power 45{spell:45:Holy})",
	"priest:Ward of Darkness": "Instant, only in Shadow Form, 30 s cooldown shared with Ward of Light: darkness closes round you and soaks up the next {heal:95} damage. All the damage it absorbs is dealt back to the attacker as Dark damage, and you take 10% less damage while it holds. Always costs its full mana. Leaving Shadow Form ends it",
	"priest:Ward of Light": "Instant, 30 s cooldown: a bubble of light round you that soaks up the next {heal:95} damage. Shares its cooldown with Ward of Darkness",
	"rogue:Cheap Shot": "A low blow (power 10{phys:10}) that stuns the target for 3 s. Gives a combo point",
	"rogue:Gut Slash": "A deep slash, Physical damage (power 60{phys:60}). Gives a combo point",
	"rogue:Knife Throw": "A thrown knife, 5–25 m: Physical damage (power 45{phys:45}). Gives a combo point",
	"rogue:Poisoned Blade": "A poisoned cut (power 20{phys:20}): poison, Nature damage over 15 s (power 120{phys:120:Nature} in all), and it moves at half speed for as long. Gives a combo point",
	"rogue:Quick Stab": "A quick stab (power 45{phys:45}) with +25% crit chance. Gives a combo point",
	"rogue:Stealth": "Out of combat: you fade (half transparent) and enemies don't notice you at all; 70% speed (Master of Subtlety: 120%). The first hit out of stealth is always a critical hit and deals +50%. Any action or damage breaks it",
	"rogue:Ambush": "Only in stealth: a heavy blow from hiding (power 150{phys:150}) that always crits and can't be dodged, +50% as the first hit out of stealth. Gives a combo point",
	"rogue:Rupture": "A finishing move that spends all combo points: the target bleeds for 15 s, more for each point (5 points: power 540{phys:540} over 15 s). Needs at least one",
	"rogue:Eviscerate": "A finishing cut that spends all combo points: power 27 for each (5 points: power 135{phys:135}). Needs at least one",
	"rogue:Gouge": "A blow that takes the target out of the fight for 6 s: it can't move, attack or use abilities. Any damage wakes it (poisons and bleeds too), and you stop swinging at it",
	"rogue:Evasion": "Instant, no energy: for 15 s you dodge 70% of all melee attacks. 30 s cooldown",
	"rogue:Smoke Screen": "Instant: a cloud of smoke round you for 8 s. No ranged attack or spell crosses its edge: those outside can't shoot or cast at anyone inside, nor those inside at anyone outside. 20 s cooldown",
	"rogue:Vanish": "Usable in combat, even stunned: you vanish into the shadows. Every debuff on you is gone (poisons, bleeds, curses, stuns, roots, slows), the enemies lose you and go back, the fight ends, and you are in stealth",
	"rogue:Sap": "Only in stealth, and you stay hidden: the target is knocked out for 25 s without noticing you (no fight starts). Any damage wakes it",
	"shaman:Chain Lightning": "Cast 2.0 s, 30 m: lightning hits the target and jumps to up to 2 more enemies within 10 m of it, Air damage (power 45{spell:45:Air}) each",
	"shaman:Flame Shock": "Instant, 25 m: Fire damage (power 25{spell:25:Fire}) and a burn, Fire damage every 3 s for 15 s (power 28{spell:28:Fire} in all). It puts all shocks on cooldown for 6 s",
	"shaman:Frost Shock": "Instant, 25 m: Ice damage (power 25{spell:25:Ice}) and the target is slowed by 60% for 8 s. It puts all shocks on cooldown for 8 s",
	"shaman:Healing Wave": "Cast 2.0 s: heals 25% of your max health{hp:0.25}",
	"shaman:Rain Dance": "Out of combat, no mana, no cooldown: you dance until you stop and call a dark cloud with rain over the land 40 m round you, restoring 10% of your max health{hp:0.1} and 20% of your max mana every second. Moving, pressing it again, Esc, a stun or a fight ends it",
	"shaman:Stone Shock": "Instant, 25 m: Nature damage (power 25{spell:25:Nature}). If the target is casting, the spell is interrupted and it can't cast that school of magic for 4 s. It puts all shocks on cooldown for 8 s",
	"shaman:Stormstrike": "Instant, melee: strike with your main-hand and off-hand weapons at once (the main hand only without an off-hand weapon)",
	"shaman:Water Shield": "Instant: 3 globes of water circle you until they are spent. A hit taken uses one up and restores 5% of your max mana, at most once every 3 s. While the shield holds, you regain 2% of your max mana every 2 s and your spells deal 15% more damage. Only one shield at a time: it replaces Lightning Shield",
	"shaman:Lightning Shield": "Instant: 3 orbs of lightning circle you until they are spent. Every hit taken uses one up: lightning strikes the attacker, Air damage (power 20{spell:20:Air}). While the shield holds, your melee hits have a 20% chance to strike the enemy with an orb too. Only one shield at a time: it replaces Water Shield",
	"shaman:Windfury Weapon": "Instant, no cooldown: both your weapons are wrapped in wind. Each melee hit has a 20% chance to bring an extra attack with that weapon, which sets off no further Windfury, weapon enchantment or lightning orb. Only one weapon enchant at a time: it lasts until you cast Flametongue Weapon",
	"shaman:Flametongue Weapon": "Instant, no cooldown: both your weapons burn. Your spells deal 10% more damage, and each spell you cast at an enemy has a 20% chance to send a fire bolt after it, Fire damage (power 20{spell:20:Fire}). Only one weapon enchant at a time: it lasts until you cast Windfury Weapon",
	"shaman:Bloodlust": "Instant, no mana, 2 min cooldown: for 30 s your melee attacks are 25% faster and you cast 30% faster. Every enemy you kill makes it last 5 s longer and takes 5 s off its remaining cooldown",
	"shaman:Ancestral Recall": "Cast 10 s, no mana, not in combat: the spirits of your ancestors call you home to your last save spot (the inn of the last town you came into), out of a dungeon too. Being attacked while you cast it breaks it",
	"shaman:Storm Bolt": "Cast 1.6 s, 30 m, no mana: an Air bolt (power 45{spell:45:Air})",
	"warlock:Curse of Weakness": "Instant, 30 m: the target's Attack −25% for 30 s. Only one of your curses can be on a target at a time: a new one replaces the other",
	"warlock:Curse of Exhaustion": "Instant, 30 m: the target moves 50% slower for 8 s. Only one of your curses can be on a target at a time: a new one replaces the other",
	"warlock:Siphon Life": "Instant, 30 m: Dark damage every 3 s for 15 s (power 12{spell:12:Dark} a tick, 5 ticks) and heals you by as much",
	"warlock:Fear": "Cast 2.0 s, 30 m: the target panics and runs about at random for 8 s, its hands in the air; it doesn't attack or use abilities meanwhile",
	"warlock:Hellfire Rain": "Cast 2.0 s, 30 m: meteors rain into an 8 m circle at the target (marked on the ground while casting) for 5 s: every second Fire damage (power 20{spell:20:Fire}) to every enemy in it",
	"warlock:Life Tap": "Instant: turns 10% of your max health{hp:0.1} into as much mana. Not when it would leave you with almost no health",
	"warlock:Hex Bolt": "Cast 1.6 s, 30 m, no mana: a Dark bolt (power 40{spell:40:Dark})",
	"warlock:Shadow Bolt": "Cast 2 s, 30 m: a Dark bolt (power 70{spell:70:Dark}); the target then takes 20% more damage from everything for 12 s",
	"warlock:Drain Life": "Channelled 6 s, 30 m: Dark damage every second (power 12{spell:12:Dark} a tick, 6 ticks) and heals you by as much. Moving ends it",
	"warlock:Eye of Kilrog": "Cast 1.5 s: summons a green eye, always stealthed (nothing attacks it), that moves 400% faster than you. You see through it and steer it with your movement keys while you stand still; Esc sends it away and brings the view back to you. It lasts at most 5 minutes and ends when it leaves the zone.",
	"warlock:Wither": "Instant, 30 m: Dark damage every 3 s for 30 s (power 14{spell:14:Dark} a tick, 10 ticks)",
	"warrior:Auto-attack": "Swing timer from the weapon (2H 2.6 s, 1H 1.8 s); hits give rage",
	"warrior:Battle Horn": "Blow the war horn: gain 20 rage at once, and for 5 s enemies notice you from 50% further off (pulls more of them). Usable out of combat and outside the global cooldown, so a fight can open with a Heavy Strike",
	"warrior:Charge": "Rush to the target from 8–25 m, stun 1.5 s, +15 rage; out of combat only (Juggernaut: also in combat, no rage there, no cooldown)",
	"warrior:Heavy Strike": "Instant strong hit (power 50{phys:50})",
	"warrior:Overwhelm": "Usable for 5 s after the target dodges: a blow that always crits and can't be dodged (power 100{phys:100})",
	"warrior:Hamstring": "Melee, no cooldown: a cut at the target's legs. It moves 60% slower for 15 s",
	"warrior:Rend": "Bleed: 5% of the target's max health every 3 s for 30 s (50% in all)",
	"warrior:Thunder Clap": "Instant: power 25{phys:25} to every enemy within 8 m, and their attacks 20% slower for 10 s. The answer to packs",
	"warrior:Victory Rush": "Usable after a kill: an instant blow (power 50{phys:50}) that restores 5% of your max health. No rage, no cooldown; ready again with the next kill",
	"warrior:Whirlwind": "Spin with the blade out: power 40{phys:40} to every enemy within 4 m once a second, 10 rage a second (the first on use) until rage runs out or you press it again. Every kill (by any attack) takes 5 s off its cooldown. You can move and can't be dazed; no other abilities but Battle Horn, no auto-attack meanwhile",
}

## What all the shaman's totems share (Totem).
const TOTEM_NOTE := " It rises by itself near you when a fight starts and stands until the fight ends. It has 10% of your health{hp:0.1}; destroyed, it rises again after 5 s. Each school (earth, air, fire, water) has one totem slot."

## The shaman's totems: [level, name, text], a kind of their own beside the passives, with a slot
## for each school (Player.totem_loadout, Totem.SCHOOLS).
const TOTEMS := [
	[2, "Grace of Air Totem", "Air totem: your melee attacks are 25% faster while it stands." + TOTEM_NOTE],
	[2, "Wrath of Air Totem", "Air totem: your spells deal 20% more damage while it stands." + TOTEM_NOTE],
	[2, "Mana Spring Totem", "Water totem: gives you 2% of your max mana every 2 s." + TOTEM_NOTE],
	[2, "Healing Stream Totem", "Water totem: heals you for 2% of your max health{hp:0.02} every 2 s." + TOTEM_NOTE],
	[4, "Strength of Earth Totem", "Earth totem: your melee damage is 20% higher while it stands." + TOTEM_NOTE],
	[4, "Earthbind Totem", "Earth totem: enemies within 20 m of it move 50% slower and attack 20% slower." + TOTEM_NOTE],
	[6, "Flame Totem", "Fire totem: hurls a fire bolt at an enemy fighting you every 2 s (power 30{spell:30:Fire})." + TOTEM_NOTE],
]

## class -> [[level, name, text]]
const PASSIVES := {
	"warrior": [[4, "Juggernaut", "Charge has no cooldown and works in combat (no rage from it there); 1 rage per second while fighting, and every kill gives you 15 rage"], [9, "Master of Arms", "+15% critical strike chance, and another 2% for each level the enemy is below you. Each of your auto-attacks has a 10% chance of an extra attack right after it."], [12, "Sudden Death", "Any hit on a target already below 20% of its health kills it at once (champions and bosses: below 10%); your hits also have a chance to deal a share of the target's max health on top: against ordinary enemies 30% of your hits deal 30%, against elites, champions and bosses 10% deal 10%."], [16, "Rampage", "Each of your attacks has a 35% chance to strike another enemy nearby as well; every kill makes Charge ready again and strikes the nearest other enemy at once; critical strikes give twice as much rage."]],
	"mage": [[6, "Frostbite", "When an Ice spell slows its target (Ice Bolt, Blizzard), a 30% chance to root it in place for 3 s too."],
		[12, "Firestarter", "Every enemy a fire spell hits is set alight (Ignite's burn), and every kill takes 5 s off the remaining cooldown of Blastwave."],
		[14, "Arcane Domination", "All the damage you deal is 10% higher, and every killing blow lengthens Arcane Power by 5 s. In a fight, a 10% chance every second that a bolt of arcane lightning leaps from you into an enemy fighting you within 15 m: Arcane damage (power 30{spell:30:Arcane}), no mana. While Arcane Power is active, the chance is 40% for each of those enemies separately."]],
	"warlock": [[6, "Plaguebringer", "When an enemy dies with your Wither or Siphon Life on it, each spreads to up to 2 enemies near it, at full duration."], [10, "Dark Ward", "Every enemy that hits you in melee is cursed with Curse of Weakness: its Attack −25% for 30 s (not one that carries your Curse of Exhaustion: one curse at a time)."], [12, "Imp Swarm", "In combat an imp comes to your side every 5 s (at most 3 at a time, each for up to 20 s). It follows you and throws Hex Bolts at the enemies fighting you; they may turn on it, but bosses never do."], [14, "Apocalypse", "When a fight starts, Hellfire Rain comes down on the nearest enemy in it, with no cast and no mana (if Hellfire Rain is ready); as long as the fight lasts, each rain ending brings the next one down on the enemy nearest then."], [16, "Soulreaper", "Every killing blow gives back 5% of your health and +15% damage for 10 s. Your Shadow Bolt also puts Wither on its target."]],
	"rogue": [[2, "Combat Specialization", "When an enemy dodges your attack you gain 20 energy; a kill gives 40. Your auto-attacks are 15% faster."], [6, "Master of Subtlety", "In stealth you move at 120% speed instead of 70%, and Stealth has no cooldown. Sap costs no energy. Each killing blow takes 10 s off Vanish's cooldown. Breaking stealth gives +30% damage for 5 s."], [10, "Cheat Death", "Once every 2 minutes, a lethal hit leaves 10% health instead and removes all your debuffs (poisons, bleeds, curses, stuns, roots, slows); then you dodge every attack for 3 s."],
		[8, "Prey on the Weak", "+5% critical hit chance for each level above the enemy, up to 100%."],
		[12, "Killing Spree", "Killing an enemy fills your energy, gives back 5% of your health and gives you +50% speed and +30% damage for 5 s."],
		[14, "Blade Flurry", "Your melee hits have a 50% chance to strike another enemy nearby as well."]],
	"hunter": [
		[10, "Beast Master", "Your beast takes 30% less damage, always. Each of its hits has a 30% chance to enrage it for 12 s: double damage and +50% attack speed, multiplied on top of everything else."],
		[10, "Master Marksman", "Your bow shots and Mark Prey reach 8 m further and start a global cooldown of only 1 s. Your arrows have +20% critical hit chance, and their critical hits deal 30% more. Every killing blow makes Aimed Shot ready again."],
		[10, "Survivalist", "Bear Trap and First Aid have a 10 s cooldown, and your traps deal double damage. You heal 1% of your max health{hp:0.01} every 3 s, in combat or not. Your melee hits deal 30% more damage and have +20% critical hit chance. Every killing blow makes Raptor Strike and Mongoose Bite ready again."],
		[10, "Lone Wolf", "While no beast of yours is out (none, dismissed or dead), you deal 20% more damage and have +15% critical hit chance."]],
	"paladin": [[6, "Commanding Presence", "Righteous Strike has a 50% chance to hit another enemy near you with a second Righteous Strike, free of mana. Killing an enemy always does so, whatever killed it. Enemies hit by Righteous Strike attack 15% slower for 10 s."],
		[8, "Judgment of Justice", "Killing an enemy makes Judgment Hammer ready again, and so do 10% of your auto-attacks that hit."],
		[10, "Righteous Crusade", "All the Holy damage you deal heals you for 10% of it. Absolution also strikes by itself, for no mana, an enemy fighting within 10 m of you that is below 20% health, at most every 10 s; killing an enemy makes it ready again at once. This doesn't touch the cooldown of your own Absolution."],
		[12, "Envoy of Light", "Exorcism is instant, and Seal of Wisdom gives you 8% of your max mana with every melee hit instead of 6%."]],
	"priest": [[4, "Reflective Shield", "Ward of Light reflects 25% of the damage it absorbs back to the attacker."],
		[5, "Holy Fire", "Your Holy spells set what they hit burning: another 50% of their damage over the next 6 s (a tick every 3 s). Every hit adds a burn of its own: the earlier ones run on unchanged."],
		[6, "Inner Fire", "Entering combat, a holy fire blesses you: +10% damage dealt and 10% less damage taken, for the next 20 hits you take or until the fight ends."],
		[10, "Mass Psychosis", "Every enemy you kill makes Mind Control ready again, and Mind Control is an instant cast. An enemy dying under your Dark Command makes Dark Command ready again. Mind Blast also hits every enemy within 5 m of its target."],
		[12, "Mind Rot", "Your Shadow attacks rot the mind of what they hit: Mind Blast, Suffering, every hit of Mind Flay and every cast of Mind Pain make the enemy take 3% more Shadow damage for 15 s, up to 99 times (297%)."],
		[14, "Dark Domain", "In Shadow Form, every enemy within 15 m of you that is in combat with you is afflicted with Mind Pain. When your Mind Pain runs out on an enemy still fighting you, it is afflicted again. Every enemy you kill makes Mind Blast ready again. Enemies within 15 m of you take 15% more damage."]],
	"shaman": [[9, "Elemental Focus", "Your shocks have +15% critical strike chance, and your offensive spells with a cast time +25%. Every critical strike with them restores 10% of your max mana."],
		[12, "Lord of Thunder", "Creates a Lightning Shield orb every 5 seconds, and your melee hits have a 30% chance to create one too (up to 3), even while another shield is active. While Lightning Shield is active, your melee hits also have a 20% chance to release a Chain Lightning at a random enemy within 10 m, without using up an orb."],
		[14, "Elemental Overload", "Casting a shock has a 10% chance, and casting an offensive spell with a cast time over 1 second a 30% chance, to send an extra Chain Lightning at the target. Killing an enemy with a shock or a cast spell sends one at a random enemy within 10 m of it. Any kill makes your shocks ready again."],
		[16, "Stormbringer", "While Windfury Weapon is active, your melee hits have a 30% chance to strike another random enemy within melee range with Windfury, never the one you hit. Killing an enemy always strikes a random enemy within melee range, even without Windfury Weapon."]],
	"druid": [[4, "Thorns", "Enemies hitting you in melee take 7% of your max health{hp:0.07} in damage."]],
}

## Perks: passives gained at their level and kept for good, with no slot (so the smaller ones
## aren't crowded out of the passive slots by the strong ones). class -> [[level, name, text]]
const PERKS := {
	"warrior": [[3, "Enrage", "Taking a crit (or 30% on any hit) gives +25% damage for 12 s"],
		[4, "Superior Specimen", "You move 20% faster, and sprinting uses up your stamina at only a fifth of the normal rate."],
		[5, "Deep Wounds", "Your critical strikes make the target bleed for another 30% of their damage over 9 s (a tick every 3 s). Every crit adds a bleed of its own: the earlier ones run on unchanged."],
		[8, "Second Wind", "30% chance when hit (always on a crit taken): heals 3% of max health{hp:0.03} every 3 s for 9 s; refreshes, doesn't stack. While stunned, rooted or slowed you gain 5 rage a second"]],
	"mage": [[2, "Master of the Arcane", "Your mana pool is 50% larger, all the damage you deal is 15% higher, and every killing blow gives back 10% of your mana and resets the cooldown of Blink."],
		[4, "Clearcasting", "Every spell you cast has a 10% chance to make your next spell free (no mana)."],
		[8, "Improved Blink", "Every attack that hits you has a 20% chance to make Blink ready again; out of combat Blink has no cooldown. After Blink the global cooldown is only 0.5 s."]],
	"warlock": [[3, "Fel Stamina", "Your stamina is 20% greater: a full sprint lasts 20% longer. Sprinting with your stamina used up, you pay in health to keep going: 2% of your max health{hp:0.02} buys 5% stamina (never below 10% health)."], [4, "Demon Armor", "You heal 1% of your max health{hp:0.01} every 3 s, in combat or not."], [16, "Demonic Mastery", "Demonic wings grow from your back: you move 20% faster."]],
	"hunter": [[2, "Concussive Shots", "Every arrow you shoot (Steady Shot, Aimed Shot, Venom Arrow, Multishot, Volley) slows its target by 60% for 4 s. More arrows add 4 s each to the time left, up to 12 s; the slow stays at 60%."], [5, "Thrill of the Hunt", "Getting hit by a melee attack makes you move 40% faster for 15 s, and sprinting uses only 20% of the stamina meanwhile. Every kill gives back 15% of your max mana."]],
	"rogue": [[2, "Improved Sprint", "Sprint stamina lasts five times as long."], [3, "Poison Resistance", "Poison does 75% less damage to you."],
		[6, "Slow Fall", "You can fall three times as far (18 m) before it hurts, and what falling damage you still take is halved."]],
	"paladin": [[2, "Holy Strength", "You gain 50% of your Attack as Magic."],
		[6, "Pursuit of Justice", "You move 10% faster at all times, and sprinting uses up 30% less stamina."]],
	"priest": [[2, "Calm Mind", "Out of combat your mana comes back 100% faster."], [4, "Levitate", "Out of combat you move 30% faster; sprinting, you levitate a little above the ground and use up no stamina. A hit drops you to the ground."], [8, "Spirit Tap", "Killing an enemy that gives experience gives you 3% of your max mana at once and another 10% over the next 10 s."]],
	"shaman": [[4, "Spirit Wolf", "Out of combat, sprinting turns you into a ghostly spirit wolf: you run 50% faster than in a normal sprint, and it uses 70% less stamina. You can't use abilities as a wolf. You turn back the moment you stop sprinting or a fight starts."],
		[4, "Mental Strength", "You gain 50% of your Attack as Magic."]],
}


## Tooltip: name and key, level, cost and cooldown, what it does. key: the slot's key as shown
## ("F1"), or a number (0: none; -1: the ability's default key).
static func describe(cls: String, a: Dictionary, key: Variant = -1) -> String:
	var cost := ""
	for r in ["rage", "mana", "energy"]:
		if int(a.get(r, 0)) > 0:
			cost = "%d %s" % [int(a[r]), r]
	if a.has("mana_pct"):
		cost = "%d%% of max mana" % roundi(float(a.mana_pct) * 100.0)
	var cd := float(a.get("cd", 0.0))
	var parts := ["Level %d" % int(a.level)]
	if cost != "":
		parts.append(cost)
	if a.has("charges"):
		parts.append("%d charges" % int(a.charges))
	if cd > 0.0:
		parts.append(("%d s cooldown" % roundi(cd)) if cd < 60.0 else ("%d min cooldown" % roundi(cd / 60.0)))
	var k := ((" (%s)" % key) if key != "—" else "") if key is String else ("" if int(key) == 0 else " (%d)" % (int(key) if int(key) > 0 else int(a.key)))
	return "%s%s\n%s\n%s" % [a.name, k, ", ".join(parts), fill(TEXT.get("%s:%s" % [cls, a.name], ""))]


## Buffs, debuffs and states that are no ability of their own (aura icons' tooltips): id ->
## [name, text].
const EFFECTS := {
	"stunned": ["Stunned", "Can't move, attack or cast."],
	"rooted": ["Rooted", "Held in place: can't move, but can still attack and cast."],
	"slowed": ["Slowed", "Moves and attacks more slowly."],
	"immune": ["Immune", "Takes no damage."],
	"absorb": ["Absorb", "A shield soaks up the next damage taken."],
	"poison": ["Poison", "Takes damage every 3 s."],
	"bear_trap": ["Bear Trap", "Caught in steel jaws: can't move, bleeding every 3 s."],
	"holy_fire": ["Holy Fire", "Burning in holy fire: every stack ticks on its own clock every 3 s."],
	"ward_of_darkness": ["Ward of Darkness", "Darkness soaks up damage and deals it back to the attacker: 10% less damage taken while it holds."],
	"mind_rot": ["Mind Rot", "Its mind is rotting: takes 3% more Shadow damage for every stack."],
	"dark_command": ["Dark Command", "Under a priest's command: attacks others near it instead of him. The longer it lasts, the likelier it breaks free."],
	"mind_control": ["Mind Control", "Under a priest's control: fights on his side until the fight ends, with 50% more damage and attack speed."],
	"deep_wounds": ["Deep Wounds", "Bleeding from critical strikes: every stack ticks on its own clock every 3 s."],
	"burn": ["Burning", "Takes Fire damage every 3 s."],
	"life_drain": ["Life Drain", "Loses health every 3 s to the one draining it."],
	"vampiric_touch": ["Vampiric Touch", "Loses health every 3 s for 9 s to the caster, who is healed for as much."],
	"killing_spree": ["Killing Spree", "+50% speed and +30% damage."],
	"mongoose_bite": ["Mongoose Bite", "Melee attacks 20% faster."],
	"aspect_cheetah": ["Aspect of the Cheetah", "+40% movement speed; sprinting uses 10% of the stamina. Every melee hit taken dazes."],
	"thrill_of_the_hunt": ["Thrill of the Hunt", "+40% movement speed; sprinting uses 20% of the stamina."],
	"cheat_death": ["Cheat Death", "Dodging every attack."],
	"disease": ["Disease", "Rotting from a zombie's bite: takes damage every 3 s, and all healing and health regeneration do half."],
	"bleed": ["Bleeding", "Takes Physical damage every 3 s."],
	"hard_shell": ["Hard Shell", "Hides in its shell: defense doubled."],
	"shield_wall": ["Shield Wall", "Behind a raised shield: defense doubled."],
	"dark_pact": ["Dark Pact", "Attack and magic +25%."],
	"ancient_curse": ["Ancient Curse", "A mummy's curse: attack -25%."],
	"sacred_ward": ["Sacred Ward", "Warded by the sun: defense +50%."],
	"chill": ["Chill", "Standing still near a Frost Giant Jarl: slower, and frozen solid once the cold sets in. Keep moving to thaw."],
	"dazed": ["Dazed", "A Minotaur that ran into a column or a wall: stunned, its defense 40% lower."],
	"bull_rush": ["Bull Rush", "A Minotaur paws the ground, then charges along the marked way: whoever stands in it is thrown aside and stunned. Step out of the way; a column at its end leaves him dazed."],
	"lamp_bound": ["Lamp-Bound", "An Efreet weakened by the lamps lit in his chamber: attack and defense lower for each."],
	"sandstorm": ["Sandstorm", "Caught in an Anubite Warden's whirling sand: moves 40% slower and takes damage every second. Get out of it."],
	"berserk": ["Berserk", "Enraged: deals more damage."],
	"howl": ["Howl", "The pack's howl: wolves nearby hit harder."],
	"enrage": ["Enrage", "Your damage +25%."],
	"clearcasting": ["Clearcasting", "Your next spell costs no mana."],
	"second_wind": ["Second Wind", "Heals 3% of max health{hp:0.03} every 3 s."],
	"soulreaper": ["Soulreaper", "Damage +15%."],
	"evasion": ["Evasion", "Dodging 70% of melee attacks."],
	"subtlety": ["Master of Subtlety", "Out of the shadows: damage +30%."],
	"survivalist": ["Survivalist", "Heals 1% of max health{hp:0.01} every 3 s, in combat or not."],
	"beast_enrage": ["Enraged", "Attack speed +50% and double damage."],
	"demon_armor": ["Demon Armor", "Heals 1% of max health{hp:0.01} every 3 s, in combat or not."],
	"fear": ["Fear", "Runs about in panic: can't attack or use abilities."],
	"gouge": ["Gouge", "Out of the fight: can't move, attack or use abilities. Any damage ends it."],
	"sap": ["Sap", "Knocked out: can't move, attack or notice anyone. Any damage ends it."],
	"polymorph": ["Polymorph", "A sheep: wanders about, can't attack, heals fast. Any damage breaks it."],
}


## The tooltip of a buff/debuff icon: the ability it comes from (any class), else EFFECTS, else
## just its name. `left`: seconds left (-1: lasting).
## `tick`: the damage (or healing) a damage over time does each tick, 0 if it isn't a set amount.
static func describe_aura(id: String, name: String, left: float, tick := 0) -> String:
	var small := ("%d s left" % ceili(left)) if left >= 0.0 else ""
	if tick > 0:
		small += ("  ·  " if small != "" else "") + "%d a tick" % tick
	for c in ["warrior", "mage", "rogue", "priest", "paladin", "warlock", "hunter", "shaman", "druid"]:
		for a: Dictionary in Player.abilities_of(c):
			if String(a.id) == id:
				return "%s\n%s\n%s" % [a.name, small, fill(TEXT.get("%s:%s" % [c, a.name], ""))]
	if EFFECTS.has(id):
		return "%s\n%s\n%s" % [EFFECTS[id][0], small, fill(EFFECTS[id][1])]
	for ps: Array in TOTEMS:
		if Icons.id_of(ps[1]) == id:
			return "%s\n%s\n%s" % [ps[1], small, fill(String(ps[2]).trim_suffix(TOTEM_NOTE))]      # (a standing totem)
	return "%s\n%s" % [name, small]


## The placeholders ({hp:…}, {phys:…}, {spell:…}) filled in from the hero (World.player).
static func fill(text: String) -> String:
	var re := RegEx.create_from_string("\\{(hp|phys|spell|heal):([0-9.]+)(?::([A-Za-z]+))?(?::([0-9.]+))?\\}")
	var hero: Player = World.player if is_instance_valid(World.player) else null
	var out := text
	for m in re.search_all(text):
		var rep := m.get_string(2) if m.get_string(1) == "heal" else ""     # (a heal's number as such without a hero)
		if hero:
			var st: Combatant = hero.stats
			var v := float(m.get_string(2))
			match m.get_string(1):
				"hp":
					rep = " (%d)" % maxi(1, roundi(st.max_hp * v))
				"heal":
					rep = "%d" % st.scaled(v)          # a set amount grown with Magic (Combatant.scaled)
				"phys", "spell":
					var d := estimate(st, m.get_string(1) == "spell", v, m.get_string(3) if m.get_string(3) != "" else "Physical", float(m.get_string(4)) if m.get_string(4) != "" else 1.0)
					rep = ": %d–%d damage" % [d.x, d.y]
		out = out.replace(m.get_string(), rep)
	return out


## The damage range of power `power` against a same-level common enemy (Defense 10,
## Resistance 8 at level 1, the middle of enemy_data), neutral to the element, without crits.
static func estimate(st: Combatant, spell: bool, power: float, element: String, mult := 1.0) -> Vector2i:
	var aff := 1.5 if element in st.affinities else 1.0
	if spell:
		return Rules.damage_range(st.level, power, st.magic * st.buff_mult("magic"), Rules.grow(Rules.PLAIN_RESISTANCE, st.level), aff, st.buff_mult("damage") * st.buff_mult("spell") * mult)
	var lvl := 1 if st.weapon_damage >= 0.0 else st.level
	if element == "Physical":
		aff = st.affinity
	return Rules.damage_range(lvl, power, st.attack * st.buff_mult("attack"), Rules.grow(10.0, st.level), aff, st.buff_mult("damage") * float(Rules.TIER_DAMAGE.get(st.tier, 1.0)) * st.weapon_mult)
