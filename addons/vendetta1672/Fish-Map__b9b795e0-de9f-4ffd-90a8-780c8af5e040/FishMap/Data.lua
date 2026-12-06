-- Fish Map: static data and default settings.
-- Everything ability-specific lives here so a patch change means editing numbers, not logic.
-- The game reports the timers. This addon only reads them and draws them.

FMAP = FMAP or {}
local FMAP = FMAP

FMAP.VERSION = "0.2.1"

-- Display groups: one bar per player per group. order = tie-break, tag = short label on the bar.
FMAP.GROUPS = {
	DF  = { order = 1, label = "Deep Fissure",         tag = "DF",  color = { 0.20, 0.35, 1.00 } },
	PD  = { order = 2, label = "Proximity Detonation", tag = "PD",  color = { 0.65, 0.25, 0.85 } },
	INC = { order = 3, label = "Incinerate",           tag = "INC", color = { 0.90, 0.20, 0.20 } },
	SOF = { order = 4, label = "Soul of Flame",        tag = "SoF", color = { 1.00, 0.55, 0.10 } },
}
FMAP.GROUP_ORDER = { "DF", "PD", "INC", "SOF" }

-- Effect IDs. IDs, durations and chaining were verified with the OVProbe test addon (December 2026).
-- mode "end"   : the hit lands when the effect ends (plus "extra" seconds if given).
-- mode "begin" : the hit lands "offset" seconds after the effect starts.
-- chain = true : a fade of this effect is ignored, because another effect takes over.
-- rank         : when two effects share a bar, the higher rank replaces the lower.
FMAP.EFFECTS = {
	-- Deep Fissure: first effect lasts 3 s, then a 6 s second-wave effect (178028). The group hits on the second wave.
	[86015]  = { group = "DF",  mode = "end", extra = 6.0, chain = true, rank = 1 },
	[178028] = { group = "DF",  mode = "end", rank = 2 },
	[61500]  = { group = "PD",  mode = "end" },                      -- 8 s fuse
	[32853]  = { group = "INC", mode = "begin", offset = 5.0 },       -- first pulse at +5 s. ASSUMED, not yet verified.
	[32792]  = { group = "SOF", mode = "end" },                      -- measured 4.35 s
}

FMAP.DEFAULTS = {
	scale    = 2.0,   -- console flow needed about 2.0 in testing
	x        = 40,
	y        = 300,
	rowW     = 300,   -- bar width in UI units
	rowH     = 22,
	maxRows  = 16,
	axis     = 9.0,   -- seconds that fill a whole bar. All bars share this scale.
	showTags = true,
	textScale = 1.25, -- text size inside the bars, separate from the window scale
	bgAlpha   = 0.55, -- bar background opacity (higher = easier to read)
	debug    = false,
	enabled  = { DF = true, PD = true, INC = true, SOF = true },

	-- Group buff window
	buffWindow = true,
	buffX      = 700,
	buffY      = 300,
	buffScale  = 2.0,
	buffLinger = 3,     -- seconds the window stays after the last tracked buff ends
	buffEnabled = { MAJ_EXP = true, MIN_EXP = true },
}

-- Buffs shown in the group buff window. Matched by ability ID, or by English buff name; IDs found by name
-- are learned at runtime. Major Expedition's ID is not known yet, so it relies on the name match.
FMAP.BUFFS = {
	MAJ_EXP = { label = "Major Expedition", tag = "Maj", names = { "major expedition" }, ids = { [61736] = true },
	            color = { 0.20, 0.80, 0.30 } },
	MIN_EXP = { label = "Minor Expedition", tag = "Min", names = { "minor expedition" }, ids = { [61735] = true },
	            color = { 0.25, 0.60, 1.00 } },
}
FMAP.BUFF_ORDER = { "MAJ_EXP", "MIN_EXP" }

-- BombTimer-style timer module. Defaults for the single shared timer window (all values as in BombTimer).
FMAP.BT_DEFAULTS = {
	enabled = true,
	timerType = "Group Shalks Timer - Lead",
	offsetX = 0, offsetY = 110,           -- from screen center, like BombTimer
	scale = 1.0,
	width = 100, height = 25,             -- bar is drawn at twice this size, like BombTimer
	fgR = 1,   fgG = 0,   fgB = 0,
	bgR = 0.1, bgG = 0.1, bgB = 0.1,
	flashR = 1, flashG = 1, flashB = 1,
	fontR = 1, fontG = 1, fontB = 1,
	hueRotation = 66,
	countdown = true,
	fontStyle = "Medium + Outline",
	combine = true,
	sensitivity = 500,                    -- ms, group trigger
}

-- Timer presets: the timers from the BombTimer saved variables, unchanged. Durations in ms, one entry per stage.
-- group = true: starts when two other group members cast the ability within the sensitivity window.
-- group = false: starts when you cast it.
-- Names of presets from earlier versions that are removed from saved lists once (preset list version 2).
FMAP.BT_OLD_PRESETS = {"Shalks Timer - DD", "Shalks Timer - DD (Dawnbreaker)", "Proxy Timer - DD", "Proxy Timer - Lead", "Proxy Timer - Solo", "Group Shalks Timer - DD", "Potl Timer - Solo", "Shalks+Curse Timer - DD (Dawnbreaker)", "Shalks+Inhale Timer - DD (Dawnbreaker)", "LEAP BOMb", "leaperprox", "soul burst", "HoF", "p lash soul"}
FMAP.BT_PRESET_VERSION = 3

FMAP.BT_PRESETS = {
	{ name = "Group Shalks Timer - Lead",               ability = 86015,  group = true,  durations = { 5400 } },
	{ name = "Group Inner Rage",                        ability = 86015,  group = false, durations = { 5400 } },
	{ name = "Leap Bomber",                               ability = 86015,  group = false, durations = { 3850, 2800 } },
	{ name = "Subclass DD Timer", ability = 86015, group = false, durations = { 3850, 3800, 1000 } },
	{ name = "DD Timer - Proxy", ability = 61500, group = false, durations = { 2850, 3800, 1000 } },
	{ name = "Arcanist Runebreak", ability = 86015, group = true, durations = { 8250 } },
}


-- Compass defaults (see Compass.lua).
FMAP.COMPASS_DEFAULTS = {
	enabled = true,
	style = "Ring",                -- "Ring" or "Strip"
	offsetX = 0, offsetY = -150,   -- from screen center
	scale = 1.0,
	radius = 90,                   -- ring style: distance of the letters from the center
	width = 500, height = 36,      -- strip style
	arc = 180,                     -- strip style: degrees visible across the strip
	font = "Bold",
	fontSize = 1.6,
	showDegrees = false,
	showTicks = true,
	showInter = false,             -- ring style: also show NE / SE / SW / NW
	showCross = true,
	rotateLetters = true,
	flip = false,
	textR = 0.1, textG = 1, textB = 0.2,
	markR = 1, markG = 0.2, markB = 0.2,
	crossR = 0.8, crossG = 0.8, crossB = 0.8,
	bgR = 0, bgG = 0, bgB = 0, bgAlpha = 0.4,
}
