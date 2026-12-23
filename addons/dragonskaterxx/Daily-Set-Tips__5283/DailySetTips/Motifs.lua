-- Which motif chapters can a daily quest reward?
--
-- No library knows this, so it is kept by hand. Sources: UESP, ESO-Hub and the
-- Crossworlds Explorers daily quest pages.
local DST = DailySetTips

-- Style id -> item id of the first chapter. The other 13 chapters have the item
-- ids right after it, in the order of CHAPTERS. The whole book is the item before it.
local FIRST_CHAPTER = {
	[11] = 74556,   -- Thieves Guild
	[12] = 82055,   -- Dark Brotherhood
	[13] = 71567,   -- Malacath
	[16] = 82088,   -- Order of the Hour
	[21] = 71551,   -- Trinimac
	[31] = 76895,   -- Draugr
	[35] = 57606,   -- Yokudan
	[39] = 82072,   -- Minotaur
	[41] = 74540,   -- Abah's Watch
	[43] = 73839,   -- Morag Tong
	[47] = 71523,   -- Outlaw
	[54] = 124680,  -- Ashlander
	[65] = 132550,  -- Apostle
	[66] = 132582,  -- Ebonshadow
	[72] = 137921,  -- Sapiarch
	[79] = 142203,  -- Dead-Water
	[81] = 142219,  -- Elder Argonian
	[84] = 147699,  -- Anequina
	[85] = 147715,  -- Pellitine
	[92] = 156556,  -- Dragonguard
	[95] = 156628,  -- Shield of Senchal
	[100] = 160494, -- Blackreach Vanguard
	[101] = 160543, -- Greymoor
	[111] = 167944, -- Nighthollow
	[112] = 167961, -- Arkthzand Armory
	[113] = 167978, -- Wayward Guardian
	[114] = 170132, -- House Hexos
	[120] = 171879, -- Black Fin Legion
	[121] = 171896, -- Ivory Brigade
	[126] = 178707, -- Fargrave Guardian
	[131] = 182538, -- Steadfast Society
	[132] = 182555, -- Systres Guardian
	[138] = 188308, -- Firesong
	[139] = 188325, -- House Mornard
	[143] = 194514, -- Dead Keeper
	[144] = 194541, -- Kindred's Concord
	[147] = 203361, -- Shardborn
	[148] = 203474, -- West Weald Legion
	[157] = 212119, -- Tide-Born
	[162] = 223948, -- Koldane Cartel
}

local CHAPTERS = {
	ITEM_STYLE_CHAPTER_AXES, ITEM_STYLE_CHAPTER_BELTS, ITEM_STYLE_CHAPTER_BOOTS, ITEM_STYLE_CHAPTER_BOWS,
	ITEM_STYLE_CHAPTER_CHESTS, ITEM_STYLE_CHAPTER_DAGGERS, ITEM_STYLE_CHAPTER_GLOVES, ITEM_STYLE_CHAPTER_HELMETS,
	ITEM_STYLE_CHAPTER_LEGS, ITEM_STYLE_CHAPTER_MACES, ITEM_STYLE_CHAPTER_SHIELDS, ITEM_STYLE_CHAPTER_SHOULDERS,
	ITEM_STYLE_CHAPTER_STAVES, ITEM_STYLE_CHAPTER_SWORDS,
}

-- The first of these three tables that knows a quest decides. A negative style
-- id means the sources disagree or it depends on more than the quest; the
-- tooltip then says "possible".
local BY_QUEST = {
	[5605] = { 39 }, -- Looming Shadows
	[5606] = { 16 }, -- The Roar of the Crowds
	-- Clockwork City: the Slag Town Coffer has Apostle, the Crow-Touched one Ebonshadow.
	[6076] = { 65 }, -- Inciting the Imperfect
	[6077] = { 66 }, -- A Fine-Feathered Foe
	[6081] = { 65 }, [6088] = { 65 }, [6089] = { 65 }, -- Halls of Regulation
	[6073] = { 66 }, [6079] = { 66 }, [6080] = { 66 }, -- The Shadow Cleft
	[6357] = { 85 }, [6384] = { 85 }, -- Northern Elsweyr dragon hunts
	-- Daggerfall's Reacquisition Board
	[7496] = { 162 }, -- The Quill Pen
	[7497] = { 162 }, -- The Ancestral Bow
	[7498] = { 162 }, -- The Missing Tooth
	[7499] = { 162 }, -- The Family Jewels
	[5764] = { -35 }, -- The Truer Fangs
	[5770] = { -35 }, -- Souls of the Betrayed
}

local BY_GIVER = {
	-- Guilds
	[80010] = { 31 },  -- Cardea Gallus, Fighters Guild
	[80011] = { 31 },  -- Alvur Baren, Mages Guild
	[80004] = { 31 },  -- Bolgrul, Undaunted
	[500001] = { 11, -162 }, -- Heist Board (Koldane Cartel when taken in Daggerfall)
	[500002] = { -41, -47 }, -- Reacquisition Board, Abah's Landing
	[500107] = { 41 }, -- Tip Board (when all three zones are done)
	[67843] = { 12 },  -- Speaker Terenus
	-- Wrothgar
	[67019] = { 21 },  -- Guruzug, delves
	[67018] = { 13 },  -- Arzorag, world bosses
	-- Vvardenfell
	[80005] = { 43 },  -- Beleru Omoril, world bosses
	[200033] = { 43 }, -- Traylan Omoril, delves
	[200042] = { 54 }, -- Numani-Rasi, relics
	[200043] = { 54 }, -- Huntmaster Sorim-Nakar, hunts
	-- Clockwork City
	[100041] = { 65 }, -- Razgurug
	[92011] = { 66 },  -- Bursar of Tributes
	-- Elsweyr
	[100111] = { 84 }, -- Ri'hirr
	[81000] = { 84 },  -- Nisuzi
	[81011] = { 92 },  -- Chizbari the Chipper, dragon hunts
	[100114] = { 92 }, -- Dirge Truptor, New Moon
	[100034] = { 95 }, -- Guybert Flaubert, delves
	[81007] = { 95 },  -- Bruccius Baenius, world bosses
	-- Western Skyrim and The Reach
	[200006] = { 100 }, -- Hidaver, world bosses
	[200007] = { 100 }, -- Tinzen, delves
	[200004] = { 101 }, -- Swordthane Jylta, harrowstorms
	[90016] = { 111 },  -- Nelldena, harrowstorms
	[90014] = { 112 },  -- Gwenyfe, world bosses
	[90015] = { 112 },  -- Bralthahawn, delves
	[90019] = { 113 },  -- Ardanir, Wayward Guardians
	-- Blackwood and The Deadlands
	[95004] = { 120 },  -- Deetum-Jas, delves
	[95006] = { 121 },  -- Britta Silanus, world bosses
	[100193] = { 114 }, -- Luna Beriel, delves
	[100192] = { 126 }, -- Vaveli Indavel, world bosses
	-- High Isle and Galen
	[100262] = { 131 }, -- Parisse Plouff, world bosses
	[100260] = { 132 }, -- Wayllod, delves
	[240004] = { 138 }, -- Druid Aishabeh, volcanic vents
	[240003] = { 139 }, -- Druid Gastoc, world bosses
	[100274] = { 139 }, -- Juline Courcelles, delves
	-- Telvanni Peninsula and Apocrypha
	[210003] = { 143 }, -- Ordinator Tilena, delves
	[210005] = { 143 }, -- Ordinator Nelyn, world bosses
	[210001] = { 144 }, -- Ordinator Tandasea, Bastion Nymic
	-- West Weald
	[240019] = { 147 }, -- Commandant Salerius, delves
	[240020] = { 147 }, -- Lieutenant Agrance, world bosses
	[240018] = { 148 }, -- Legionary Jaida, Mirrormoor incursions
	-- Solstice
	[230010] = { 157 }, -- Lector Volonaro, delves
	[230000] = { 157 }, -- Morlia, world bosses
}

-- Zones where every daily has the same motifs.
local BY_ZONE = {
	[888] = { 35 },      -- Craglorn
	[1011] = { 72 },     -- Summerset
	[726] = { 79, 81 },  -- Murkmire
}

local NONE = {}

-- The style ids of a quest's motifs, negative when unsure.
function DST.QuestMotifs(questId, giverId, zoneId)
	return BY_QUEST[questId] or BY_GIVER[giverId] or BY_ZONE[zoneId] or NONE
end

local function ItemLink(itemId)
	return string.format("|H1:item:%d:6:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", itemId)
end

-- The name of the whole book, like "Crafting Motif 95: Nighthollow Style".
function DST.MotifName(styleId)
	return zo_strformat("<<1>>", GetItemLinkName(ItemLink(FIRST_CHAPTER[styleId] - 1)))
end

-- Calls callback(name, known) for the 14 chapters. Motifs belong to a character,
-- so this is about the one you are playing.
function DST.EachChapter(styleId, callback)
	for i = 1, #CHAPTERS do
		-- The game's raw names can end in a grammar mark ("Boots^p"); formatting removes it.
		local name = zo_strformat("<<1>>", GetString("SI_ITEMSTYLECHAPTER", CHAPTERS[i]))
		callback(name, IsItemLinkBookKnown(ItemLink(FIRST_CHAPTER[styleId] + i - 1)))
	end
end
