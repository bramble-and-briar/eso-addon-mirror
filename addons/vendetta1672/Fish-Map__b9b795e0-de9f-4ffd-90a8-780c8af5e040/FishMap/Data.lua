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
