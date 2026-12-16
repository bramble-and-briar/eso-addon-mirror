-- DailiesTracker: who gives a daily, where, and what it takes to be given one.
--
-- A giver has a pool of quests and hands out one of them a day, so it is the givers that are
-- listed and ticked off, not the quests.
--
--   group: key, name, zones (where its givers are: the first is the one that has to be owned),
--     show (how it is listed to begin with: "always", or when you are "near")
--     apart = true: not a zone of its own, so a giver newly met there does not join it.
--   slot: key, kind and giver, or label (how it reads)
--     ids: its quests, by number. titles: by English name, where the number is not known.
--     starts: what all its quests' names begin with. type: "pledge", for any pledge not known.
--     need: what it certainly takes: level; line (a guild joined) and rank; quests, by number,
--       with their names, any one of which will do; tribute (the game says which quest).
--     hint: what it may take, where those who should know do not agree.
--
-- Most of the quest numbers up to early 2021 are from LibQuestData, used under its licence:
--
--   The MIT License (MIT)
--   Copyright (c) 2015-2019 github.com/CaptainBlagbird
--
--   Permission is hereby granted, free of charge, to any person obtaining a copy of this software
--   and associated documentation files (the "Software"), to deal in the Software without
--   restriction, including without limitation the rights to use, copy, modify, merge, publish,
--   distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the
--   Software is furnished to do so, subject to the following conditions:
--
--   The above copyright notice and this permission notice shall be included in all copies or
--   substantial portions of the Software.
--
--   THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING
--   BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
--   NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM,
--   DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
--   OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.

DailiesTracker = {}

local CITIES = { "Grahtwood", "Stormhaven", "Deshaan" } -- Elden Root, Wayrest and Mournhold

local function certificate(id, name)
	return { quests = { [id] = name .. " Certification" } }
end

DailiesTracker.GROUPS = {
	{
		key = "writs", name = "Crafting writs", show = "always",
		slots = {
			{ key = "writs.blacksmith", label = "Blacksmith Writ", ids = { 5368, 5377, 5392 }, titles = { "Blacksmith Writ" }, need = certificate(5249, "Blacksmith") },
			{ key = "writs.clothier", label = "Clothier Writ", ids = { 5374, 5388, 5389 }, titles = { "Clothier Writ" }, need = certificate(5310, "Clothier") },
			{ key = "writs.woodworker", label = "Woodworker Writ", ids = { 5394, 5395, 5396 }, titles = { "Woodworker Writ" }, need = certificate(5302, "Woodworker") },
			{ key = "writs.jewelry", label = "Jewelry Crafting Writ", ids = { 6218, 6227, 6228 }, titles = { "Jewelry Crafting Writ" }, need = certificate(6171, "Jewelry Crafting") },
			{ key = "writs.enchanter", label = "Enchanter Writ", ids = { 5400, 5406, 5407 }, titles = { "Enchanter Writ" }, need = certificate(5314, "Enchanter") },
			{ key = "writs.alchemist", label = "Alchemist Writ", ids = { 5415, 5416, 5417, 5418, 6098, 6099, 6100, 6101, 6102, 6103, 6104, 6105 }, titles = { "Alchemist Writ" }, need = certificate(5315, "Alchemist") },
			{ key = "writs.provisioner", label = "Provisioner Writ", ids = { 5409, 5412, 5413 }, titles = { "Provisioner Writ" }, need = certificate(5289, "Provisioner") },
		},
	},
	{
		key = "pledges", name = "Undaunted pledges", apart = true, zones = CITIES, show = "always",
		slots = {
			{ key = "pledges.maj", kind = "Pledge", giver = "Maj al-Ragath", need = { level = 45, line = "Undaunted" },
				ids = { 5244, 5246, 5247, 5248, 5260, 5273, 5274, 5275, 5276, 5277, 5278, 5282 } },
			{ key = "pledges.glirion", kind = "Pledge", giver = "Glirion the Redbeard", need = { level = 45, line = "Undaunted" },
				ids = { 5283, 5284, 5288, 5290, 5291, 5301, 5303, 5305, 5306, 5307, 5309, 5381 } },
			-- Hers are the DLC dungeons, so any pledge newer than this list is hers too.
			{ key = "pledges.urgarlag", kind = "Pledge", giver = "Urgarlag Chief-bane", type = "pledge", need = { level = 45, line = "Undaunted" }, hint = "needs a dungeon DLC",
				ids = { 5382, 5431, 5636, 5780, 6053, 6054, 6154, 6155, 6187, 6189, 6250, 6252, 6350, 6352, 6415, 6417, 6506 } },
		},
	},
	{
		key = "guilds", name = "Guild halls", apart = true, zones = CITIES,
		slots = {
			{ key = "guilds.undaunted", kind = "Delve", giver = "Bolgrul", need = { line = "Undaunted" },
				ids = { 5733, 5734, 5735, 5737, 5738, 5739, 5744, 5745, 5778, 5779, 5798, 5800, 5802, 5808, 5853 } },
			{ key = "guilds.fighters", kind = "Dark anchor", giver = "Cardea Gallus", need = { line = "Fighters Guild" }, starts = "Dark Anchors in",
				ids = { 5784, 5785, 5786, 5787, 5788, 5789, 5790, 5792, 5793, 5796, 5797, 5833 } },
			{ key = "guilds.mages", kind = "Relic", giver = "Alvur Baren", need = { line = "Mages Guild" }, starts = "Madness in",
				ids = { 5814, 5816, 5818, 5819, 5820, 5822, 5823, 5824, 5827, 5828, 5829, 5830, 5831 } },
		},
	},
	{
		key = "thieves", name = "Thieves Guild", zones = { "Hew's Bane" },
		slots = {
			{ key = "thieves.heist", label = "Heist Board", giver = "Heist Board", need = { line = "Thieves Guild", rank = 3 }, starts = "Heist:", ids = { 5536, 5572, 5573, 5575, 5577 } },
			{ key = "thieves.reacquisition", label = "Reacquisition Board", giver = "Reacquisition Board", need = { line = "Thieves Guild" }, ids = { 5586, 5587, 5588, 5589 } },
		},
	},
	{
		key = "goldcoast", name = "Gold Coast", zones = { "Gold Coast" },
		slots = {
			{ key = "goldcoast.sacrament", kind = "Sacrament", giver = "Speaker Terenus", need = { line = "Dark Brotherhood", rank = 2, quests = { [5595] = "A Lesson in Silence" } }, starts = "Sacrament:",
				ids = { 5529, 5718, 5719, 5724, 5725, 5726 } },
			-- Two boards of one name: only the quest says which it was.
			{ key = "goldcoast.delve", label = "Delve: Bounty Board in Anvil", giver = "Bounty Board", ids = { 5603, 5605 } },
			{ key = "goldcoast.boss", label = "World boss: Bounty Board in Kvatch", giver = "Bounty Board", ids = { 5604, 5606 } },
		},
	},
	{
		key = "craglorn", name = "Craglorn", zones = { "Craglorn" },
		slots = {
			{ key = "craglorn.spellscar", kind = "Spellscar", giver = "Sara Benele", ids = { 5108, 5756 } },
			{ key = "craglorn.shada", kind = "Shada's Tear", giver = "Greban", ids = { 5081, 5750 } },
			{ key = "craglorn.reason", kind = "Shada's Tear", giver = "Nhalan", ids = { 5118 } },
			{ key = "craglorn.waters", kind = "Shada's Tear", giver = "Ralai", ids = { 5106 } },
			{ key = "craglorn.seeker", kind = "Seeker's Archive", giver = "Ibrula", ids = { 5079, 5749 } },
			{ key = "craglorn.elinhir", kind = "Elinhir", giver = "Fights-With-Tail", ids = { 5755 } },
			{ key = "craglorn.rahniza", kind = "Rahni'Za", giver = "Fada at-Glina", ids = { 5085, 5751 } },
			{ key = "craglorn.hold", kind = "Skyreach Hold", giver = "Nendirume", ids = { 5186 } },
			{ key = "craglorn.exarch", kind = "Exarch's Stronghold", giver = "Lashburr Tooth-Breaker", ids = { 5175 } },
			{ key = "craglorn.catacombs", kind = "Skyreach Catacombs", giver = "Crusader Dalamar", ids = { 5236 } },
			{ key = "craglorn.scars", kind = "Valley of Scars", giver = "Scattered-Leaves", ids = { 5174 } },
			{ key = "craglorn.dragonstar", kind = "Dragonstar", giver = "Safa al-Satakalaam", ids = { 5151, 5764 } },
			{ key = "craglorn.pinnacle", kind = "Skyreach Pinnacle", giver = "Mederic Vyger", ids = { 5240 } },
		},
	},
	{
		key = "wrothgar", name = "Wrothgar", zones = { "Wrothgar" },
		slots = {
			{ key = "wrothgar.delve", kind = "Delve", giver = "Guruzug", ids = { 5504, 5505, 5507, 5509, 5514, 5515 } },
			{ key = "wrothgar.boss", kind = "World boss", giver = "Arzorag", ids = { 5518, 5519, 5521, 5522, 5523, 5524 } },
		},
	},
	{
		key = "vvardenfell", name = "Vvardenfell", zones = { "Vvardenfell" },
		slots = {
			{ key = "vvardenfell.delve", kind = "Delve", giver = "Traylan Omoril", ids = { 5915, 5934, 5956, 5958, 5961, 5962 } },
			{ key = "vvardenfell.boss", kind = "World boss", giver = "Beleru Omoril", ids = { 5865, 5866, 5904, 5906, 5916, 5918 } },
			{ key = "vvardenfell.hunt", kind = "Hunt", giver = "Huntmaster Sorim-Nakar", need = { quests = { [6008] = "Ashlander Relations" } }, ids = { 5907, 5908, 5909, 5910, 5911, 5912, 5913 } },
			{ key = "vvardenfell.relic", kind = "Relics", giver = "Numani-Rasi", need = { quests = { [6008] = "Ashlander Relations" } }, starts = "Relics of", ids = { 5924, 5925, 5926, 5927, 5928, 5929, 5930 } },
		},
	},
	{
		key = "clockwork", name = "Clockwork City", zones = { "Clockwork City" },
		slots = {
			{ key = "clockwork.delve", kind = "Delve", giver = "Novice Holli", need = { quests = { [6058] = "The Halls of Regulation", [6049] = "The Shadow Cleft" } },
				ids = { 6073, 6080, 6081, 6088, 6089 }, titles = { "Again into the Shadows" } },
			{ key = "clockwork.boss", kind = "World boss", giver = "Clockwork Facilitator", ids = { 6076, 6077 } },
			{ key = "clockwork.gather", kind = "Gathering", giver = "Razgurug", ids = { 6038, 6039, 6040, 6041, 6042 }, titles = { "Fuel for Our Fires" } },
			{ key = "clockwork.crows", kind = "Crows", giver = "Bursar of Tributes", need = { quests = { [6052] = "Lost in the Gloam" } },
				ids = { 6024 }, titles = { "A Matter of Leisure", "A Matter of Respect", "A Matter of Tributes", "Morsels and Pecks", "Nibbles and Bits" } },
		},
	},
	{
		key = "summerset", name = "Summerset", zones = { "Summerset", "Artaeum" },
		slots = {
			{ key = "summerset.delve", kind = "Delve", giver = "Justiciar Tanorian", ids = { 6152, 6156, 6157, 6158, 6159, 6160 } },
			{ key = "summerset.boss", kind = "World boss", giver = "Justiciar Farowel", ids = { 6082, 6083, 6084, 6085, 6086, 6087 } },
			{ key = "summerset.geyser", kind = "Abyssal geysers", giver = "Battlereeve Tanerline", ids = { 6166, 6202 } },
		},
	},
	{
		key = "murkmire", name = "Murkmire", zones = { "Murkmire" },
		slots = {
			{ key = "murkmire.delve", kind = "Delve", giver = "Varo Hosidias", hint = "may need Sunken Treasure", ids = { 6247, 6248, 6253, 6264, 6267, 6268 } },
			{ key = "murkmire.boss", kind = "World boss", giver = "Bolu", hint = "may need Death-Hunts", ids = { 6233, 6234, 6235, 6236, 6238 }, titles = { "Grave Mementos" } },
			{ key = "murkmire.gather", kind = "Gathering", giver = "Tuwul", need = { quests = { [6245] = "By River and Root" } }, ids = { 6286, 6287, 6288, 6289, 6290 } },
		},
	},
	{
		key = "elsweyr", name = "Northern Elsweyr", zones = { "Northern Elsweyr" },
		slots = {
			{ key = "elsweyr.delve", kind = "Delve", giver = "Nisuzi", ids = { 6356, 6359, 6360, 6361, 6362, 6363 } },
			{ key = "elsweyr.boss", kind = "World boss", giver = "Ri'hirr", ids = { 6377, 6378, 6379, 6380, 6381, 6382 } },
			{ key = "elsweyr.dragon", kind = "Dragon hunt", giver = "Battlereeve Tanerline", ids = { 6357, 6384 } },
		},
	},
	{
		key = "pellitine", name = "Southern Elsweyr", zones = { "Southern Elsweyr" },
		slots = {
			{ key = "pellitine.delve", kind = "Delve", giver = "Guybert Flaubert", ids = { 6419, 6431, 6432, 6436, 6437, 6438 } },
			{ key = "pellitine.boss", kind = "World boss", giver = "Bruccius Baenius", ids = { 6376, 6421, 6422, 6423, 6425 }, titles = { "Scholarly Observations" } },
			{ key = "pellitine.dragon", kind = "Dragon hunt", giver = "Chizbari the Chipper", hint = "may need Reformation", ids = { 6434, 6435 } },
			{ key = "pellitine.sanctum", kind = "Dragonguard", giver = "Dirge Truptor", hint = "may need Reformation", ids = { 6405, 6406, 6428, 6429, 6430, 6433 } },
		},
	},
	{
		key = "skyrim", name = "Western Skyrim", zones = { "Western Skyrim", "Blackreach: Greymoor Caverns" },
		slots = {
			{ key = "skyrim.delve", kind = "Delve", giver = "Tinzen", ids = { 6493, 6494, 6495, 6520, 6523, 6524 } },
			{ key = "skyrim.boss", kind = "World boss", giver = "Hidaver", ids = { 6509, 6517, 6518, 6519, 6526, 6527 } },
			{ key = "skyrim.storm", kind = "Harrowstorm", giver = "Swordthane Jylta", ids = { 6512, 6528 } },
		},
	},
	{
		key = "reach", name = "The Reach", zones = { "The Reach", "Blackreach: Arkthzand Cavern" },
		slots = {
			{ key = "reach.delve", kind = "Delve", giver = "Bralthahawn", ids = { 6557, 6567, 6569, 6571, 6572, 6573 } },
			{ key = "reach.boss", kind = "World boss", giver = "Gwenyfe", ids = { 6556, 6581, 6582, 6583, 6584, 6585 } },
			{ key = "reach.storm", kind = "Harrowstorm", giver = "Nelldena", ids = { 6558, 6559 } },
			{ key = "reach.guardian", kind = "Wayward Guardians", giver = "Ardanir", hint = "may need the zone's main story", ids = { 6601, 6602, 6603, 6604 },
				titles = { "Remnants of the Deep Folk", "The Language of the Night", "The Lost Shrine" } },
		},
	},
	{
		key = "blackwood", name = "Blackwood", zones = { "Blackwood" },
		slots = {
			{ key = "blackwood.delve", kind = "Delve", giver = "Deetum-Jas" },
			{ key = "blackwood.boss", kind = "World boss", giver = "Britta Silanus", titles = { "A Reign of Frogs", "Call of the Ruinach", "Goblin Research", "Legend of the Man-Bull", "Rites of the Sul-Xan", "The Trophy-Taker" } },
		},
	},
	{
		key = "deadlands", name = "The Deadlands", zones = { "The Deadlands", "Fargrave", "Fargrave City District" },
		slots = {
			{ key = "deadlands.delve", kind = "Delve", giver = "Luna Beriel", titles = { "Clandestine Communications", "A Discreet Pickup", "Forgotten Grave Goods", "Propaganda Suppressed", "Flowers in the Folly", "Brandfire Reformatory Relics" } },
			{ key = "deadlands.boss", kind = "World boss", giver = "Vaveli Indavel", titles = { "Dangerous Business", "Retrieval Gone Awry", "Unmaker's Hoard", "Careless Contamination", "A Paralyzing Lesson", "The Mind's Eye" } },
		},
	},
	{
		key = "highisle", name = "High Isle", zones = { "High Isle", "High Isle and Amenos", "Amenos" },
		slots = {
			{ key = "highisle.delve", kind = "Delve", giver = "Wayllod", titles = { "Arcane Research", "Druidic Research", "A Final Peace", "Pirate Problems", "Prison Problems", "Seek and Destroy" } },
			{ key = "highisle.boss", kind = "World boss", giver = "Parisse Plouff", titles = { "Ascendant Shadows" } },
			{ key = "highisle.vent", kind = "Volcanic vents", giver = "Druid Peeska" },
		},
	},
	{
		key = "tribute", name = "Tales of Tribute", apart = true, zones = { "High Isle", "High Isle and Amenos" },
		slots = {
			{ key = "tribute.npc", kind = "Against locals", giver = "Kishka the Broker", need = { tribute = true }, titles = { "Cards Across the Continent" } },
			{ key = "tribute.player", kind = "Against players", giver = "Marunji the Broker", need = { tribute = true }, titles = { "Dueling Tributes" } },
		},
	},
	{
		key = "galen", name = "Galen", zones = { "Galen", "Galen and Y'ffelon" },
		slots = {
			{ key = "galen.delve", kind = "Delve", giver = "Juline Courcelles", titles = { "Radiant Souvenirs", "Volcanic Virtuoso", "Helpful Handbills", "Critter Capture" } },
			{ key = "galen.boss", kind = "World boss", giver = "Druid Gastoc" },
			{ key = "galen.vent", kind = "Volcanic vents", giver = "Druid Aishabeh", titles = { "Imminent Hazard" } },
		},
	},
	{
		key = "necrom", name = "Necrom", zones = { "Telvanni Peninsula", "Apocrypha" },
		slots = {
			{ key = "necrom.delve", kind = "Delve", giver = "Ordinator Tilena" },
			{ key = "necrom.boss", kind = "World boss", giver = "Ordinator Nelyn" },
			{ key = "necrom.nymic", kind = "Bastion Nymic", giver = "Ordinator Tandasea" },
		},
	},
	{
		key = "archive", name = "Infinite Archive", zones = { "Infinite Archive" },
		slots = {
			{ key = "archive.malkhest", kind = "Archive", giver = "Master Malkhest", hint = "may need The Margins of Ire", titles = { "Replication Elimination" } },
			{ key = "archive.esalinwe", kind = "Archive", giver = "Esalinwe", hint = "may need The Margins of Ire", starts = "Infinite Avenger:" },
		},
	},
	{
		key = "weald", name = "West Weald", zones = { "West Weald" },
		slots = {
			{ key = "weald.delve", kind = "Delve", giver = "Commandant Salerius" },
			{ key = "weald.boss", kind = "World boss", giver = "Lieutenant Agrance" },
			{ key = "weald.incursion", kind = "Mirrormoor incursion", giver = "Legionary Jaida" },
		},
	},
	{
		key = "solstice", name = "Solstice", zones = { "Solstice", "Western Solstice", "Eastern Solstice" },
		slots = {
			{ key = "solstice.delve", kind = "Delve", giver = "Lector Volonaro", titles = { "Black Worm Relics", "Candleflies for the Dead", "Fragments of Fear", "Sanguine's Solace", "Save the Ruins!" } },
			{ key = "solstice.boss", kind = "World boss", giver = "Morlia", titles = { "Gaulm's Lair", "Ghishzor's Ritual", "Guardians Gone Bad", "Tidewash Stranded", "Wo-Xeeth's Wrath" } },
		},
	},
	{
		key = "cyrodiil", name = "Cyrodiil", zones = { "Cyrodiil" },
		slots = {
			{ key = "cyrodiil.conquest", label = "Conquest Missions Board", giver = "Conquest Missions Board", need = { level = 10 }, ids = { 3431, 6207, 6208, 6209, 6212, 6213, 6214, 6217 } },
			{ key = "cyrodiil.bounty", label = "Bounty Mission Board", giver = "Bounty Mission Board", need = { level = 10 }, starts = "Kill Enemy",
				ids = { 2759, 3157, 4349, 5220, 5221, 5222, 5226, 5227, 5228, 5229, 5230, 5231, 5232, 5233, 5234, 6010, 6011, 6012, 6390, 6391, 6392 } },
			{ key = "cyrodiil.hjorik", kind = "Bruma", giver = "Hjorik", need = { level = 10 }, ids = { 4561, 4563, 4564, 4569 } },
			{ key = "cyrodiil.grigerda", kind = "Bruma", giver = "Grigerda", need = { level = 10 }, ids = { 4568, 4570, 4572, 4579, 4581, 4591 } },
			{ key = "cyrodiil.girien", kind = "Cheydinhal", giver = "Vyctoria Girien", need = { level = 10 }, ids = { 4421, 4422, 4425, 4430, 4433 } },
			{ key = "cyrodiil.herius", kind = "Cheydinhal", giver = "Sylvian Herius", need = { level = 10 }, ids = { 4417, 4420, 4424, 4426, 4434 } },
			{ key = "cyrodiil.lliae", kind = "Chorrol", giver = "Lliae the Quick", need = { level = 10 }, ids = { 4226, 4247, 4263, 4265, 4270 } },
			{ key = "cyrodiil.mael", kind = "Weynon Priory", giver = "Mael", need = { level = 10 }, ids = { 4224, 4228, 4238, 4242, 4244 } },
			{ key = "cyrodiil.antias", kind = "Cropsford", giver = "Prefect Antias", need = { level = 10 }, ids = { 4505, 4507, 4517, 4522 } },
			{ key = "cyrodiil.ufgra", kind = "Cropsford", giver = "Ufgra gra-Gum", need = { level = 10 }, ids = { 4509, 4512, 4520, 4527, 4540 } },
			{ key = "cyrodiil.nelerien", kind = "Vlastarus", giver = "Nelerien", need = { level = 10 }, ids = { 4048, 4052, 4066, 4072, 4074 } },
			{ key = "cyrodiil.jurana", kind = "Vlastarus", giver = "Jurana", need = { level = 10 }, ids = { 4065, 4068, 4079, 4081 } },
		},
	},
	{
		key = "imperial", name = "Imperial City", zones = { "Imperial City" },
		slots = {
			{ key = "imperial.elven", kind = "Elven Gardens", giver = "Quintia Rullus", need = { level = 10 }, ids = { 5500 } },
			{ key = "imperial.arboretum", kind = "Arboretum", giver = "Loncano", need = { level = 10 }, ids = { 5498 } },
			{ key = "imperial.arena", kind = "Arena", giver = "Valga Atrius", need = { level = 10 }, ids = { 5492 } },
			{ key = "imperial.temple", kind = "Temple", giver = "Sister J'Reeza", need = { level = 10 }, ids = { 5495 } },
			{ key = "imperial.memorial", kind = "Memorial", giver = "Legate Gallus", need = { level = 10 }, ids = { 5491 } },
			{ key = "imperial.nobles", kind = "Nobles", giver = "Brihana", need = { level = 10 }, ids = { 5501 } },
		},
	},
	{
		key = "battlegrounds", name = "Battlegrounds", apart = true, zones = { "Vvardenfell", "Auridon", "Western Skyrim" },
		slots = {
			{ key = "battlegrounds.rivyn", kind = "Battleground", giver = "Battlemaster Rivyn", need = { level = 10 }, hint = "may need For Glory!", ids = { 5952, 5953, 5954 } },
		},
	},
}
