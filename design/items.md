# Items and Economy (v1)

> Implemented in `game/scripts/items/items.gd` (rules), `player/player.gd` (bag, equip, loot,
> potions, buy/sell) and `ui/inventory.gd` (the bags window). Based on Oldworld2's
> `design/items.md`, simplified for a first version. Numbers are starting values.

## 1. What exists

- **Bag:** 20 slots (B or I opens the bags window, which doesn't pause the game). Click an item
  to equip it (the old one goes back to the bag), click a potion to drink it, click an equipped
  item to take it off. Hover shows the details.
- **Slots:** Head, Chest, Legs, Hands, Feet, Main hand, Off hand, Ranged, Neck, Ring. The
  Ranged slot (right of the two hands) holds the ranged weapon, for every class; only bows so
  far, and only hunters can use them (no class but the hunter has ranged abilities yet). Bows
  in the main hand of older saves move there on load; a hunter left with an empty main hand
  gets the starting hatchet.
- **Bow and melee weapons together** (hunter): the weapon last used stays in hand. A melee blow
  draws the melee weapons (the bow goes on the back), a shot the bow (the melee weapons are put
  away, not shown); at first the bow. A target in melee reach in a fight starts the auto-attack
  by itself. Arrows hit with the bow's Damage, melee blows with the melee weapon's. Bow shots need at least 5 m.
- **Weapons and shields are visible:** the main hand shows the item's kind (sword, mace, dagger,
  staff, axe), a shield appears on the forearm, and a head item shows as a plate helm,
  chainmail coif, leather cap or cloth hood. Other armor changes the numbers only; the class
  outfit stays (visible body armor needs per-item outfits, later).
- **Healing Potion:** restores 35% health, 60 s cooldown, key R. New heroes start with 3.
- **Money** is counted in bronze and shown WoW style: 100 bronze = 1 silver, 100 silver = 1 gold.

## 2. Rarity and stat budget

| Rarity | Color | Budget | Bonus stats |
|---|---|---:|---|
| Common | white | 1.0× | none |
| Uncommon | green | 1.2× | one suffix stat |
| Rare | blue | 1.45× | both suffix stats |
| Epic | purple | 1.75× | both suffix stats + crit |

`Budget = (1 + 0.1 × (ItemLevel − 1)) × 1.25 × SlotMod × RarityMod`, with SlotMod 1.0 for chest,
legs and main hand, 0.8 head, 0.6 hands, feet and off hand, 0.45 neck and ring. Commons put the
whole budget into the base stat; better items put 45% into the suffix stats. A full set of
greens at the hero's level adds about a third to Attack and Defense. Required level =
ItemLevel − 5 (`Items.required_level`), or its enchantment's level − 5 where that is higher; an
orb is used from its level − 5 on. So a low hero can't be sent overpowered things by mail.

- **Armor** gives Defense and Resistance by type: cloth 0.5/1.0, leather 0.8/1.0,
  mail 0.95/1.0, plate 1.15/1.0 per budget point. A class wears its own armor type or lighter
  (warrior/paladin plate, hunter mail, rogue/druid/shaman leather, mage/warlock/priest cloth).
- **Weapons** carry **Damage** (always): 8 × (1 + 0.1 × (item level − 1)) × the rarity's factor,
  two-handed weapons (staffs too) ×1.3. It multiplies the hero's physical hits (mechanics.md, 4): the weapon
  is the biggest damage piece. Physical weapons carry no Attack any more (suffixes still add
  stats); casters' staves, maces and daggers also put 2.2× their budget into Magic plus some
  Mana. Kinds per class as in Oldworld2 (sword, axe, mace, dagger, staff, bow) and the
  two-handed **greatsword** (warrior, paladin, hunter), **greataxe**
  (warrior) and **maul** (warrior, paladin; paladins use swords and maces, no axes): 30% more damage, no off hand. The **staff** (mage, warlock, priest only) is
  two-handed as well: on top of its own stats it has those of an orb of its level and rarity,
  suffix included, so it is worth a dagger or mace and an orb together (`Items.grow_staff` brings
  staffs from older saves up). Equipping a two-handed weapon puts the off-hand
  item in the bag, and the other way round. **Off hands:** shield (Defense; warrior, paladin,
  shaman), orb (Magic; casters), and the off-hand weapons (Damage and Attack: dual wield; `Items.OFF_WEAPONS`), one for each one-handed type: Parrying Dagger and Short Sword (rogue, warrior, hunter), Hand Axe (warrior, hunter, shaman), Cudgel (warrior, shaman). Main-hand weapons go in the main hand only.
- **Jewelry** (neck, ring): one random stat.
- **Suffixes:** of the Bear (Attack, Health), Owl (Magic, Mana), Fox (Crit, Attack), Turtle
  (Defense, Resistance), Serpent (Magic, Crit), Boar (Attack, Defense), Wolf (Attack, Crit),
  Vigor (Health, Mana). 75% of suffixes fit the class.
- Names: material by item level (Iron/Steel/Mithril plate, Linen/Wool/Silk cloth, …) + noun +
  suffix, e.g. "Iron Gauntlets of the Boar".

## 3. Loot

Auto loot into the bag (a message and a colored floating name):

| Source | Gear | Rarity odds (c/u/r/e) | Potion |
|---|---:|---|---:|
| Trash | 7% | 80 / 18 / 2 / 0 | 3.6% |
| Elite | 60% | 55 / 35 / 9 / 1 | 9% |

Potions drop at 30% of the first rates (`Items.POTION_DROP`, was 12% / 30% / chests 50%); a new
hero starts with one.

Item level = enemy level; 60% of the gear is made for the hero's class.

**Treasure chests** (3 per zone, `world/chest.gd`): money (30–60 × zone level bronze), 15% a
potion, 70% an item with elite odds at the zone's top level. Opened chests are saved. With too little room in the bags for all it holds, a chest stays shut (a message says how many places to clear); nothing is lost.

## 4. Merchant

Every inn has a merchant, his name over his head (`Villager.MERCHANT_NAMES`): within 5 m of him
the bags window shows his goods
(potions, six commons for the class at the hero's level, sometimes an uncommon; restocked on
every visit). Click to buy; right-click a bag item to sell (at every vendor: the merchant, the gambler, the tanner, the wizard and the crafters all buy, at the same price: `Player.near_vendor`). Each merchant has only 2 potions
(`Player.MERCHANT_POTIONS`); bought out, his supply comes back 20 minutes (real time, saved)
after the first of them was sold.

- Sell price: `ItemLevel × RarityPrice × SlotMod` bronze, RarityPrice 5/12/30/75.
- Buy price: 4× the sell price; potions 4 + 2 × level bronze.
- Death costs 10% of the money (game-design.md, section 7).

**Leather dyes** (`Items.LEATHER_DYES`): leather chest, legs, gloves and boots come in brown,
black, tan, oxblood, forest green, slate grey or midnight blue (`item.dye`, named in the
tooltip). Found leather has any dye (the rogue's black a third of the time), a merchant sells
the class's own (`CLASS_LEATHER`: rogue black, hunter forest green, shaman brown), and the
starting leather is in it: the rogue starts in black. Leather without a dye shows in its
wearer's class dye.

**The Tanner** (`Player.dye_item`, the bags' Tanner panel): any armour piece, worn or in the
bags, dyed (cloth and leather) or given a finish (mail and plate) for `Items.dye_cost`. A cloth
piece of several colours is dyed one part at a time (`Items.dye_parts`, the part being dyed
framed in gold): a robe or tunic, then its belt on its own (`dye3`); a mantled or sashed robe's
mantle or sash, an Embroidered Robe's thread, handwraps' trim, a pattern's second colour (`dye2`). A part not dyed on its own
keeps what the main dye gives it (its second colour; the belt that, darker).

**The Embroidered Robe** (cloth chest cut `embroidered`, `tools/pipeline/mh_robe.py`, kind 10 in
`shaders/cloth.gdshaderinc`): an overskirt open in front over a dark skirt with a panel of
medallions, bell sleeves, a cape pointed at the chest, shoulders and back with a brooch, vine borders
in gold thread (`embroidery.png`). Found and sold like the other cuts, or made by the tailor from any
cloth chest piece. Undyed, the thread is the class's (`Player.ROBE_THREAD`); dyed, the dye's second
colour, old gold where that is too dark to show. A pattern shows on the cloth between the borders.

**The crafters** (`Player.reforge_item`, the bags' crafter panel; design/world.md 7): the
blacksmith (mail, plate), the leatherworker (leather) and the tailor (cloth) make a piece over
in another look of its own slot and armour type (`Items.looks`), for `Items.reforge_cost` (twice
the Tanner's price). Its stats, dye and pattern stay; what a class can wear stays as it was.
- Chests: their cuts (`CHEST_STYLES`; a brigandine gets its rivets, a jerkin made of one loses
  them). The name follows the cut (a Robe made a Tunic).
- Cloth headgear: cap or hood (the name follows). Plate helmets: great helm, barbute, kettle hat,
  nasal helm, winged helmet (`Items.PLATE_HELMS`; those without a style by their name, as before;
  one in five found or sold is a Winged Helmet, `WINGED_CHANCE`, and says so in its name). Plate legs: skirted or
  cuisses.
- The classes' own headgear and armour (`CLASS_HEADS`, `CLASS_GEAR`): any piece of the class's armour
  type can be made its own and back (a pattern goes then), by that class only. Another class's own
  piece can be made a plain one of its armour type, never that class's.
- The leatherworker also makes a shaman's cloth over as the shaman's own gear: that turns into
  leather, for good, its stats kept (a cloth dye goes).
- Gloves, boots, mail coifs and the leggings but plate have one plain look: offered only to a class
  with a piece of its own for the slot, or to make a class's piece plain.

**The shaman's two headgears** (`Items.CLASS_HEADS`, `CLASS_HEADS_TOO`): the Spirit Band and the
Feather Headdress, each half of the shaman's class headgear found or gambled for. A new shaman
starts in a Feather Headdress; a shaman from an older save gets one once (`Player.KIT`), into
the bag if something is already worn on the head.

**The shaman's own armour** (`Items.CLASS_GEAR`, looks in `Player.CLASS_GEAR_LOOKS`, models from
`tools/pipeline/mh_tribal.py`), in the style of the Plains nations: War Shirt (fringed buckskin,
beaded strips, a bone breastplate), Fringed Leggings with a breechcloth, Beaded Gauntlets and
Moccasins. They are what a shaman starts in, and 35% of the time a leather piece
would drop for those slots one of these does instead
(like class headgear: shaman only, gambled for by name, dyed in the leather dyes).
Any mace in a shaman's hands is a stone war club, any axe a tomahawk, any shield a
painted hide one (`Player.CLASS_WEAPONS`, `tools/pipeline/tribal_weapons.py`). The old starting
hides of earlier saves are made over into these (`Player.KIT` 4).

## 5. Enchantments

Orbs that enchant a weapon (`Items.ENCHANTS`, `Player.use_orb`, `_enchant_hit`; the look in
`character/enchant_fx.gd`).

- **Drop only from dungeon boss chests**, 30% each (dungeons.md, 3), as an epic item of the
  chest's level; never sold by merchants (sell price 60 × item level).
- **Use** (click in the bags): the main-hand weapon is enchanted for good (`item.enchant`), an
  earlier enchantment replaced; the orb is used up. Needs a main-hand weapon. A hunter's orb
  goes on his bow (the main hand without one). The tooltip of an
  enchanted weapon says what it does.
- Works on the enchanted weapon's hits: the main hand's melee hits, or the bow's arrows (not the off hand). On a bow the look
  is on the arrows in flight (`Projectile.arrow`), not on the bow.

| Orb | On a hit | Look on the weapon |
|---|---|---|
| Flame Orb | 50%: 1 R Fire damage at once, then Fire Brand (the "burn" debuff: 0.75 R Fire damage every 3 s for 9 s) | small flames burning evenly along the blade (they move with it: no sparks left in the air); a warm glow |
| Lightning Orb | 50%: a lightning strike from above, 2 R Nature damage | jagged pale-blue sparks crawling along the blade, flickering; a cold light |
| Poison Orb | 50%: a stack of Venom (0.4 R Nature damage per stack every 3 s for 12 s, up to 5 stacks; each stack renews it) | now and then a green drop runs off the blade and falls (subtle) |
| Life Steal Orb ("Vampiric") | 50%: 1.33 R Dark damage (two thirds of Lightning's, the rest paid in healing), and the wielder is healed for the damage it did | a dark crimson haze clinging to the blade, red motes in it; a dim red light |

Melee orbs work on melee and bow hits (50% each). **Caster orbs** work when a caster (Mage,
Priest, Warlock, Shaman, Druid) casts a spell at a target (30%: `Player._cast_enchant`), or a
Paladin Exorcism or Absolution (`_procs_cast`; Judgment Hammer lands as a blow: melee orbs), and at 20% with every hit
of his Holy Seal (`_melee_land`); the
tooltips say which ("Melee:" / "Spells:"):

| Orb | On a spell cast at a target | Look on the weapon |
|---|---|---|
| Storm Orb ("Stormcalling") | 30%: a jagged bolt of lightning from the weapon's head to the target (`SpellFx.lightning_arc`), 2 R Nature damage | the Lightning Orb's sparks |
| Ember Orb ("Smouldering") | 30%: Ignite (5% of its health every 3 s for 24 s) | the Flame Orb's flames |
| Shadow Orb ("Shadowed") | 30%: Vampiric Touch, 0.7 R Dark damage every 3 s for 9 s, the caster healed for as much | the Life Steal Orb's haze |
| Frost Orb ("Rimed") | 30%: an icicle flies from the weapon: 1.5 R Ice damage and a 50% slow for 3 s | a pale icy haze with white glints |

- **Fixed amounts by the orb's level** (`Items.enchant_amount`): R is the reference weapon
  Damage at the orb's item level (`Rules.weapon_ref`: 8 at level 1, +10% of that per level; a
  same-level swing does about 3 R). Not the hero's stats, no crits, no defense: an orb from
  further out is stronger, like the weapons found there. The weapon keeps the orb's level
  (`item.enchant_lvl`; older saves: the weapon's own), the tooltips show the numbers, and an
  orb drawn back out has that level. Lightning at levels 1 / 10 / 20: 16 / 30 / 46.

Venom has its own icon (tools/icons, `venom`); its stacks show in the aura name ("Venom (3)").

**The town's gambler** (`Villager.GAMBLER_LOOK`, a green doublet and a red cap; in the grassland
start town always **Mirco Chudoba**, elsewhere a suspicious name drawn from `Villager.GAMBLER_NAMES`: Slick Vesper, Three-Fingered
Dobb, Crooked Ambrose...)
stands on the plaza's east side. Within 5 m the bags window shows his column, Diablo 2 style: a
base item for every kind of slot at the hero's level ("Steel Maul"), new each visit. Bought,
the item is made only then (`Items.gamble`): the same slot and kind, its rarity rolled common
35%, uncommon 40%, rare 20%, epic 5%, its stats and suffix new. The price
(`Items.gamble_price`) is 12 × what a rare item of that slot and level sells for, whatever
comes out. The offer stays after a purchase (gamble on the same base again), and "Show me
something else" deals a new one at will, free. He buys the hero's things back too, like the
merchant (right-click in the bags).

The townsfolk the hero deals with have a second line under their name: <Merchant>, <Wizard>,
<Gambler>.

**The town's wizard** (`Villager.WIZARD_LOOK`, a blue Embroidered Robe and the mage's hat; in the
desert lands the robe in white and gold and a head cloth; his name over his head, drawn per town from `Villager.WIZARD_NAMES`) stands on the plaza by the notice
board. Within 5 m the bags window shows his column: every enchanted weapon (worn or in the
bags) and the price to draw its enchantment back out into its orb (`Player.extract_enchant`).
The weapon stays, unenchanted; the orb has the weapon's item level.

- Price (`Items.extract_cost`): 150 × the weapon's item level, never less than twice the orb's
  sell price (60 × item level), so drawing out an orb to sell it never pays.

## 6. Mail

- The **mailbox** (`Mailbox`) stands by every town's notice board. Beside it the bags window (B)
  shows the player's other characters and the hero's own mail. Pick a character, then right-click
  an item in the bags to send it; click a letter to take it out.
- Each character has **5 places** for incoming mail (`Mail.SLOTS`); a full mailbox takes no more.
  Anything but quest items can be sent, a stack of potions whole; free and at once.
- Its brass flag is up while mail waits, and coming into a town says so.
- Kept in `user://save/mail.json`, by hero (his save's id).

## 7. Later

Visible armor, more slots (shoulders, back, wrist, waist, trinkets, ranged/relic), food,
cures, named rare and epic items, item comparison in the tooltip.
