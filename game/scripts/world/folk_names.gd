class_name FolkNames
## The townsfolk's, farmers' and quest people's names, each land's own (a tailor named Florian sat
## in a desert bazaar): by the zone's type. The grasslands' are where they always were, by trade
## (Villager, Farm, SideQuests): for them, and any land not here, of() gives back that list.

const MEN := {
	"north": ["Arne", "Birger", "Dag", "Egil", "Einar", "Finnur", "Frode", "Geir", "Gudmund", "Haakon", "Ingvar", "Ivar", "Jorund", "Kettil",
		"Leif", "Njal", "Oddvar", "Olaf", "Roar", "Sigurd", "Skeggi", "Snorri", "Stein", "Sven", "Toke", "Torgeir", "Trygve", "Ulf", "Vidar", "Yngve"],
	"desert": ["Abbas", "Anwar", "Bashir", "Bilal", "Daoud", "Farid", "Habib", "Hakim", "Hassan", "Ismat", "Jafar", "Jalil", "Karim", "Latif",
		"Mahir", "Malik", "Mansur", "Munir", "Nabil", "Nasir", "Omar", "Qasim", "Rafiq", "Rashid", "Salim", "Sharif", "Tariq", "Yusuf", "Zahir", "Ziyad"],
	"ancient": ["Ahmose", "Amenhat", "Ankhu", "Baki", "Bek", "Djau", "Hapu", "Harkhuf", "Hori", "Huy", "Imhot", "Ipi", "Iti", "Kagem",
		"Khay", "Khety", "Mery", "Nakht", "Neb", "Neferu", "Pentu", "Paser", "Ramose", "Rekhmi", "Senbi", "Senmut", "Teti", "Userhat", "Weni", "Yuya"],
	"mediterranean": ["Agathon", "Alexis", "Andreas", "Bion", "Damon", "Demetrios", "Dion", "Evander", "Galen", "Hermon", "Hilarion", "Iason", "Kallias", "Kimon",
		"Kleon", "Kosmas", "Leandros", "Linos", "Manolis", "Myron", "Nestor", "Orestes", "Pavlos", "Petros", "Philon", "Spyros", "Theron", "Timon", "Yannis", "Zenon"],
	"unholy": ["Andrei", "Anton", "Bogdan", "Dorin", "Emeric", "Florin", "Gavril", "Gregor", "Istvan", "Janos", "Jarek", "Kazimir", "Laszlo", "Lazar",
		"Luca", "Matei", "Mihai", "Milos", "Miron", "Nicolae", "Octavian", "Pavel", "Petru", "Radu", "Sandor", "Sorin", "Stefan", "Tibor", "Viktor", "Vasile"],
	"undead": ["Abel", "Albrecht", "Bastian", "Burkhard", "Diether", "Eckart", "Emmerich", "Gebhard", "Gerold", "Gottfried", "Hartmut", "Heinrich", "Jobst", "Jorg",
		"Kaspar", "Klaus", "Konrad", "Leonhard", "Ludolf", "Matthis", "Melchior", "Reinhold", "Ruprecht", "Sebald", "Tilman", "Ulrich", "Veit", "Volkmar", "Wendelin", "Wenzel"],
}
const WOMEN := {
	"north": ["Astrid", "Bera", "Dagny", "Eir", "Embla", "Freydis", "Gerda", "Gudrun", "Helga", "Inga", "Jorunn", "Ragnhild", "Runa", "Signe", "Solveig", "Tove"],
	"desert": ["Aisha", "Amira", "Basma", "Dalia", "Farah", "Halima", "Jamila", "Karima", "Leila", "Mariam", "Nadia", "Nura", "Rania", "Safiya", "Yasmin", "Zaynab"],
	"ancient": ["Ahhotep", "Baketa", "Henut", "Hetep", "Ipu", "Isetnofret", "Kiya", "Maia", "Meresa", "Mutnofret", "Nebet", "Nefert", "Renenet", "Sitra", "Takhat", "Tausret"],
	"mediterranean": ["Agathe", "Chloe", "Danae", "Eirene", "Eleni", "Galatea", "Helena", "Iris", "Kalliope", "Korinna", "Lydia", "Myrto", "Penelope", "Rhoda", "Sofia", "Xanthe"],
	"unholy": ["Anca", "Anica", "Bianka", "Dorina", "Elisabeta", "Ilona", "Irina", "Katalin", "Ludmila", "Magda", "Mina", "Nadja", "Oana", "Rozalia", "Sorina", "Viorica"],
	"undead": ["Adelheid", "Agathe", "Barbel", "Dorothea", "Elsbeth", "Gertrud", "Gisela", "Hedwig", "Kunigunde", "Lene", "Margarethe", "Mechthild", "Ottilie", "Roswitha", "Ursula", "Walburga"],
}
const BOYS := {
	"north": ["Aki", "Bo", "Eskil", "Kari", "Lars", "Nils", "Ole", "Pelle", "Rolf", "Tor"],
	"desert": ["Adil", "Amin", "Hadi", "Hamid", "Jad", "Nadim", "Rami", "Sami", "Taj", "Zaki"],
	"ancient": ["Aapi", "Beb", "Hem", "Kai", "Kha", "Minu", "Pepi", "Sabu", "Sen", "Tuya"],
	"mediterranean": ["Akis", "Dimos", "Elias", "Kostis", "Leon", "Markos", "Nilos", "Panos", "Stelios", "Takis"],
	"unholy": ["Costin", "Danil", "Filip", "Ilie", "Jan", "Mirko", "Nicu", "Sandu", "Toma", "Vlad"],
	"undead": ["Bertel", "Fritz", "Hannes", "Hansel", "Jockel", "Kilian", "Linus", "Moritz", "Niklas", "Toni"],
}
const GIRLS := {
	"north": ["Alva", "Disa", "Elin", "Freya", "Hanne", "Liv", "Maren", "Siri", "Tora", "Unn"],
	"desert": ["Alia", "Hana", "Huda", "Lina", "Maha", "Mona", "Noor", "Rima", "Salma", "Zara"],
	"ancient": ["Amisi", "Beset", "Iset", "Meryt", "Mesi", "Nafret", "Nedj", "Sheri", "Tadi", "Tia"],
	"mediterranean": ["Anthi", "Despina", "Elpida", "Kleio", "Lia", "Maia", "Nefeli", "Phoebe", "Rea", "Thea"],
	"unholy": ["Alina", "Dana", "Ilinca", "Jana", "Lenka", "Mirka", "Nela", "Sanda", "Tinca", "Zita"],
	"undead": ["Babette", "Elske", "Gretel", "Hanne", "Jette", "Kathe", "Liesel", "Mia", "Trine", "Ulla"],
}
## The gamblers: names you'd count your fingers after shaking hands with, in each land.
const GAMBLERS := {
	"north": ["Loki's Nephew Rolf", "Three-Fingered Toke", "Crooked Snorri", "Magpie Einar", "Silver-Tongue Geir", "Lucky Halfdan", "One-Eyed Ulf", "Slippery Leif", "Dicey Dag", "Grinning Skeggi"],
	"desert": ["Slick Jafar", "Three-Fingered Omar", "Crooked Qasim", "Honey-Tongue Malik", "One-Eyed Nasir", "Quickhands Bilal", "Lucky Farid", "Sand-Viper Zahir", "Smiling Daoud", "Jackal Rashid"],
	"ancient": ["Slick Teti", "Three-Fingered Hori", "Crooked Bek", "Honey-Tongue Ipi", "One-Eyed Khety", "Quickhands Huy", "Lucky Nakht", "Cobra Weni", "Smiling Baki", "Jackal Senbi"],
	"mediterranean": ["Slick Kleon", "Three-Fingered Spyros", "Crooked Timon", "Honey-Tongue Myron", "One-Eyed Petros", "Quickhands Iason", "Lucky Linos", "Octopus Yannis", "Smiling Zenon", "Magpie Manolis"],
	"unholy": ["Slick Radu", "Three-Fingered Janos", "Crooked Miron", "Silver-Tongue Sorin", "One-Eyed Tibor", "Quickhands Milos", "Lucky Lazar", "Raven Bogdan", "Smiling Viktor", "Fox-Face Mihai"],
	"undead": ["Slick Kaspar", "Three-Fingered Jobst", "Crooked Veit", "Silver-Tongue Melchior", "One-Eyed Klaus", "Quickhands Tilman", "Lucky Wenzel", "Rat-Catcher Jorg", "Smiling Sebald", "Coffin-Nail Ulrich"],
}
const FAMILIES := {
	"north": ["Bjornstad", "Dalgaard", "Eikeland", "Fjellheim", "Granlund", "Haugen", "Isdal", "Kvamme", "Lindqvist", "Myhre", "Nordvik", "Ravndal", "Solberg", "Stenmark", "Tveit", "Vinterberg"],
	"desert": ["Al-Bustan", "Al-Nakhla", "Al-Rihani", "Al-Wadi", "Bin Harith", "Bin Saqr", "Darwish", "Haddad", "Najjar", "Zaytoun"],
	"ancient": ["Amenhotek", "Hapuseneb", "Intef", "Kemsit", "Menkhet", "Nebamun", "Pahery", "Rekhmire", "Sennefer", "Wahib"],
	"mediterranean": ["Ambelas", "Dendrinos", "Elaiades", "Galanis", "Kallergis", "Karydis", "Leventis", "Makris", "Melissinos", "Notaras", "Palaiologos", "Perdikas", "Sitaras", "Thalassinos", "Vlachos", "Xenakis"],
	"unholy": ["Albescu", "Balan", "Cojocaru", "Dragomir", "Farkas", "Grigorescu", "Horvath", "Kovacs", "Lupescu", "Moldovan", "Negrescu", "Novak", "Petrescu", "Sokol", "Szabo", "Varga"],
	"undead": ["Aschenbach", "Birnbaum", "Dornfeld", "Eichholz", "Finsterwald", "Grauman", "Haferkorn", "Krahenbuhl", "Moosbrugger", "Nebelung", "Rabenau", "Rubsam", "Schwarzacker", "Totleben", "Weidenbach", "Zwiebel"],
}


## The names of `table` for a land, or `home` (the grasslands' own list).
static func of(table: Dictionary, type: String, home: Array) -> Array:
	return table.get(type, home)


## The man with trade number `slot` in the town with `seed`: no two of a town alike (one shuffle
## of the land's names for each town). Where the land has none here, one of `home`, drawn by `rng`.
static func townsman(type: String, seed: int, slot: int, home: Array, rng: RandomNumberGenerator) -> String:
	if not MEN.has(type):
		return String(home[rng.randi() % home.size()])
	var names: Array = (MEN[type] as Array).duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed, "townsfolk"])
	for i in slot + 1:
		var k := r.randi_range(i, names.size() - 1)
		var t: String = names[i]
		names[i] = names[k]
		names[k] = t
	return names[slot]
