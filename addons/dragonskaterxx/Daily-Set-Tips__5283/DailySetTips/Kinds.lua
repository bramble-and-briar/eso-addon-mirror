-- What kind of daily does a quest giver hand out? The words are in lang/en.lua.
local DST = DailySetTips

local BOSS, DELVE, HARROWSTORM, DRAGON, VENT = "boss", "delve", "harrowstorm", "dragon", "vent"

-- Giver id (see Quests.lua) -> kind, or zone id -> kind when it depends on the zone.
local KIND = {
	-- Guilds
	[80010] = "anchor",      -- Cardea Gallus
	[80011] = "mages",       -- Alvur Baren
	[80004] = DELVE,         -- Bolgrul
	[500001] = "heist",      -- Heist Board
	[67843] = "sacrament",   -- Speaker Terenus
	-- Base game
	[100115] = "collections", -- Jee-Lar
	[100097] = "defense",    -- Zahari
	-- Wrothgar and the Gold Coast
	[67018] = BOSS,          -- Arzorag
	[67019] = DELVE,         -- Guruzug
	[500118] = "bounty",     -- Bounty Board
	-- Vvardenfell
	[80005] = BOSS,          -- Beleru Omoril
	[200033] = DELVE,        -- Traylan Omoril
	[200042] = "relic",      -- Numani-Rasi
	[200043] = "hunt",       -- Huntmaster Sorim-Nakar
	-- Clockwork City
	[100045] = BOSS,         -- Clockwork Facilitator
	[92012] = DELVE,         -- Novice Holli
	[100041] = "gathering",  -- Razgurug
	[92011] = "gathering",   -- Bursar of Tributes
	-- Summerset, Murkmire and Elsweyr
	[100120] = BOSS,         -- Justiciar Farowel
	[100123] = DELVE,        -- Justiciar Tanorian
	[100112] = { [1011] = "geyser", [1086] = DRAGON }, -- Battlereeve Tanerline
	[100151] = BOSS,         -- Bolu
	[100132] = DELVE,        -- Varo Hosidias
	[95040] = "rootWhisper", -- Tuwul
	[100111] = BOSS,         -- Ri'hirr
	[81000] = DELVE,         -- Nisuzi
	[81007] = BOSS,          -- Bruccius Baenius
	[100034] = DELVE,        -- Guybert Flaubert
	[100114] = "newMoon",    -- Dirge Truptor
	[81011] = DRAGON,        -- Chizbari the Chipper
	-- Western Skyrim and The Reach
	[200006] = BOSS,         -- Hidaver
	[200007] = DELVE,        -- Tinzen
	[200004] = HARROWSTORM,  -- Swordthane Jylta
	[90014] = BOSS,          -- Gwenyfe
	[90015] = DELVE,         -- Bralthahawn
	[90016] = HARROWSTORM,   -- Nelldena
	[90019] = "wayward",     -- Ardanir
	-- Blackwood and The Deadlands
	[95006] = BOSS,          -- Britta Silanus
	[95004] = DELVE,         -- Deetum-Jas
	[100192] = BOSS,         -- Vaveli Indavel
	[100193] = DELVE,        -- Luna Beriel
	-- High Isle and Galen
	[100262] = BOSS,         -- Parisse Plouff
	[100260] = DELVE,        -- Wayllod
	[100261] = VENT,         -- Druid Peeska
	[240003] = BOSS,         -- Druid Gastoc
	[100274] = DELVE,        -- Juline Courcelles
	[240004] = VENT,         -- Druid Aishabeh
	-- Necrom, West Weald and Solstice
	[210005] = BOSS,         -- Ordinator Nelyn
	[210003] = DELVE,        -- Ordinator Tilena
	[210001] = "nymic",      -- Ordinator Tandasea
	[240020] = BOSS,         -- Lieutenant Agrance
	[240019] = DELVE,        -- Commandant Salerius
	[240018] = "incursion",  -- Legionary Jaida
	[230000] = BOSS,         -- Morlia
	[230010] = DELVE,        -- Lector Volonaro
	[250001] = "siege",      -- General Zasimba
}

-- "World Boss Daily", or nil when there is no word for this giver.
function DST.GiverKind(giverId, zoneId)
	local kind = KIND[giverId]
	if type(kind) == "table" then kind = kind[zoneId] end
	return kind and DST.L.kinds[kind]
end
