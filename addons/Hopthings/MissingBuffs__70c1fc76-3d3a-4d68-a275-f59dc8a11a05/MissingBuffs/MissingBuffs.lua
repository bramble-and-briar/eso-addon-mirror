-- MissingBuffs: which of your heals and buffs to cast again, and who is without it.
--
-- It works from the gap to the spell. It reads the skills on your two bars and knows which heals
-- over time and which buffs (such as Minor Berserk) each leaves on the group; when people near you
-- are without one, it shows the fewest of your spells that would put that right, and who they are
-- for. While everybody is covered nothing is shown, so an empty screen means no need to cast.
--
-- Each spell is shown as its own picture with the controller button that casts it on top, in a
-- frame of the colour of its bar, and with how many people are without it.
--
-- Those are the spells worth casting from where you stand. Somebody who is without one but too far
-- off for it is marked in the world instead: the spell's picture over their head, or at the edge of
-- the screen on their side, with how much closer you have to go. Only you see it. It goes when they
-- have what they were without.
--
-- A buff counts whoever cast it and with whatever spell, since two do not add up. A heal counts only
-- when it is yours.
--
-- It does the same for what your spells leave on enemies (such as Major Breach), but only on those
-- worth the cast: bosses, by the game's own list of them, and any you aim at that the game ranks as
-- strong. Health is no guide, as it differs between normal, veteran and the open world. One of those
-- in reach has the first spell it needs over its head as well, where the game says where it is. And, when
-- that is switched on, for what your spells give you alone. It tells you what to cast; it cannot cast, or choose who a skill lands on.

local NAME = "MissingBuffs"

local M = {
	DEFAULTS = {
		x = 0, -- from the middle of the screen, in UI units
		y = -220,
		icon = 56, -- how big each picture is
		vertical = false, -- the pictures go down instead of across
		names = true, -- who is without it, beside each picture when they go down
		least = 1, -- how many people must be without it
		early = 1, -- how many seconds before it runs out it counts as gone
		combatOnly = true,
		alone = false, -- watch yourself when you are in no group
		marks = true, -- mark people your spells do not reach
		foes = "strong", -- which enemies: "strong" (and bosses), "bosses" or "never"
		overhead = true, -- the spell over an enemy's head as well as on the bar
		own = false, -- what only you get from a spell
		away = 40, -- how far off, in metres, somebody is still worth going to
	},
	FOES = { "strong", "bosses", "never" },
	FOE_NAMES = { strong = "Bosses and strong enemies", bosses = "Bosses only", never = "None" },
	STRONG = 3, -- the game's rank for one with a fancier health bar (MONSTER_DIFFICULTY_HARD)
	DEADLY = 4, -- and for the strongest of all
	BIG = 5, -- metres added to a reach for how wide a big enemy is
	MET = 6, -- how many enemies /mb look remembers
	MIN_ICON = 32,
	MAX_ICON = 96,
	CELLS = 5, -- the most spells shown at once
	MARKS = 3, -- the most people marked at once, and the most enemies
	MIN_AWAY = 10,
	MAX_AWAY = 80,
	OVERHEAD = 260, -- how far above their feet a mark is, in centimetres
	OVER_FOE = 350, -- the same for an enemy, as the big ones are taller
	EDGE = 40, -- how far a mark stays from the top and bottom of the screen
	GAP = 6,
	FRAME = 3, -- how thick the coloured frame is
	NAMES_WIDTH = 360,
	FONTS = { 48, 42, 34, 27, 22, 18 }, -- the game's bold controller fonts
	LOOK_MS = 300, -- how often it looks
	NAMES = 500, -- how many names are kept in their plain form
	LAND = 1.5, -- seconds a cast has to arrive before anybody is named
	BLIND = 3, -- casts never once seen on anybody before it gives up on a skill
	PREVIEW_MS = 4000,
	FIRST_SLOT = 3,
	LAST_SLOT = 7, -- the five skills; an ultimate is not something to keep up
	COLOURS = {
		front = { 0.45, 0.88, 0.45, 1 }, -- as WhichBar: green
		back = { 1, 0.55, 0.15, 1 }, -- orange
		patch = { 0, 0, 0, 0.75 }, -- behind the button
		foe = { 1, 0.3, 0.25, 1 },
		count = { 1, 1, 1, 1 },
	},
}
MissingBuffs = M

-- The skills it knows. `buffs` are the ends of the game's own names for the buffs a skill leaves
-- (BUFF_TYPE_...); one with none of these is a heal over time, which goes by the skill's own name. Minor
-- Fortitude is left out: nobody should cast for it. `reach` is in metres. `stays` is how many
-- seconds it lies on the ground, when people walk in to get it. `foes` are what it leaves on enemies
-- and `own` what it gives you alone, by the same names; `area` marks one that is not aimed at an
-- enemy, and `one` one that can be on a single enemy at a time. A kind that is `off` to begin with
-- is one people carry for its passives or keep for a bad moment.
M.KINDS = {
	{ key = "regeneration", label = "Regeneration", skills = {
		{ id = 41271, name = "Regeneration", reach = 28 },
		{ id = 41276, name = "Rapid Regeneration", reach = 28 },
		{ id = 41288, name = "Radiating Regeneration", reach = 28 },
	} },
	{ key = "vigor", label = "Vigor", skills = {
		{ id = 63240, name = "Vigor", reach = 8 },
		{ id = 63247, name = "Echoing Vigor", reach = 15 },
	} },
	{ key = "blessing", label = "Combat Prayer and Blessings", skills = {
		{ id = 41151, name = "Blessing of Protection", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 41169, name = "Blessing of Restoration", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 41189, name = "Combat Prayer", reach = 20, buffs = { "MINOR_BERSERK", "MINOR_RESOLVE" } },
	} },
	{ key = "cloak", label = "Frost Cloak", skills = {
		{ id = 86125, name = "Frost Cloak", buffs = { "MAJOR_RESOLVE" } },
		{ id = 86129, name = "Expansive Frost Cloak", reach = 36, buffs = { "MAJOR_RESOLVE" } },
		{ id = 86133, name = "Ice Fortress", buffs = { "MAJOR_RESOLVE" }, own = { "MINOR_PROTECTION" } },
	} },
	{ key = "weapons", label = "Molten Weapons", skills = {
		{ id = 32156, name = "Molten Weapons", reach = 28, buffs = { "MAJOR_BRUTALITY" } },
		{ id = 32166, name = "Igneous Weapons", reach = 36, buffs = { "MAJOR_BRUTALITY" } },
		{ id = 32173, name = "Molten Armaments", reach = 28, buffs = { "MAJOR_BRUTALITY" }, own = { "EMPOWER" } },
	} },
	{ key = "elder", label = "Blood of the Elder Dragon", skills = {
		{ id = 33646, name = "Blood of the Elder Dragon", reach = 10, buffs = { "MINOR_COURAGE" } },
	} },
	{ key = "keeper", label = "Hearthfire and Fire Keeper", skills = {
		{ id = 33778, name = "Hearthfire", reach = 22, buffs = { "MINOR_HEROISM" }, stays = 15 },
		{ id = 33778, name = "Ash Cloud", reach = 22, buffs = { "MINOR_HEROISM" }, stays = 15 },
		{ id = 33797, name = "Fire Keeper", reach = 22, buffs = { "MINOR_HEROISM" }, stays = 15 },
		{ id = 33816, name = "Hearth and Home", reach = 22, buffs = { "MINOR_HEROISM" }, stays = 15 },
	} },
	{ key = "growth", label = "Enchanted Growth", skills = {
		{ id = 93774, name = "Enchanted Growth", reach = 20, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
	} },
	{ key = "domain", label = "Arcanist's Domain", skills = {
		{ id = 183555, name = "Arcanist's Domain", reach = 8, buffs = { "MINOR_COURAGE", "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 186229, name = "Zenas' Empowering Disc", reach = 8, buffs = { "MINOR_COURAGE", "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 186234, name = "Reconstructive Domain", reach = 8, buffs = { "MINOR_COURAGE", "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 20 },
	} },
	{ key = "rune", label = "Runic Defense", skills = {
		{ id = 185912, name = "Runic Defense", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 183401, name = "Runeguard of Still Waters", reach = 20, buffs = { "MINOR_RESOLVE" } },
		{ id = 186489, name = "Runeguard of Freedom", reach = 20, buffs = { "MINOR_RESOLVE" } },
	} },
	{ key = "ward", label = "Regenerative Ward", skills = {
		{ id = 30486, name = "Regenerative Ward", reach = 20, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
	} },
	{ key = "aura", label = "Restoring Aura", skills = {
		{ id = 27007, name = "Restoring Aura", reach = 12, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
		{ id = 27030, name = "Radiant Aura", reach = 12, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" } },
	} },
	{ key = "shroud", label = "Vibrant Shroud", skills = {
		{ id = 30107, name = "Vibrant Shroud", reach = 18, buffs = { "MINOR_VITALITY" } },
	} },
	{ key = "path", label = "Path of Darkness", off = true, skills = {
		{ id = 37764, name = "Path of Darkness", reach = 15, buffs = { "MAJOR_EXPEDITION" }, stays = 10 },
		{ id = 37796, name = "Twisting Path", reach = 15, buffs = { "MAJOR_EXPEDITION" }, stays = 10 },
		{ id = 37816, name = "Refreshing Path", reach = 15, buffs = { "MINOR_INTELLECT", "MINOR_ENDURANCE" }, stays = 10 },
	} },
	{ key = "circle", label = "Circle of Protection", off = true, skills = {
		{ id = 42509, name = "Circle of Protection", reach = 5, buffs = { "MINOR_PROTECTION", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 42529, name = "Turn Evil", reach = 5, buffs = { "MINOR_PROTECTION", "MINOR_ENDURANCE" }, stays = 20 },
		{ id = 42548, name = "Ring of Preservation", reach = 5, buffs = { "MINOR_PROTECTION", "MINOR_ENDURANCE" }, stays = 10 },
	} },
	{ key = "totem", label = "Bone Totem", off = true, skills = {
		{ id = 115093, name = "Bone Totem", reach = 6, buffs = { "MINOR_PROTECTION" }, foes = { "MAJOR_COWARDICE" }, stays = 11 },
		{ id = 118380, name = "Remote Totem", reach = 28, buffs = { "MINOR_PROTECTION" }, foes = { "MAJOR_COWARDICE" }, stays = 11 },
		{ id = 118404, name = "Agony Totem", reach = 6, buffs = { "MINOR_PROTECTION" }, foes = { "MAJOR_COWARDICE" }, stays = 13 },
	} },
	{ key = "brood", label = "Protect the Brood", off = true, skills = {
		{ id = 33759, name = "Protect the Brood", reach = 12, buffs = { "MINOR_PROTECTION" } },
	} },
	{ key = "maneuver", label = "Rapid Maneuver", off = true, skills = {
		{ id = 46492, name = "Rapid Maneuver", reach = 28, buffs = { "MAJOR_EXPEDITION" } },
		{ id = 46505, name = "Retreating Maneuver", reach = 28, buffs = { "MAJOR_EXPEDITION" } },
		{ id = 46519, name = "Charging Maneuver", reach = 28, buffs = { "MAJOR_EXPEDITION", "MINOR_EXPEDITION" } },
	} },
	{ key = "roar", label = "Roar (werewolf)", skills = {
		{ id = 42157, name = "Ferocious Roar", reach = 6, buffs = { "MAJOR_COURAGE" } },
		{ id = 42179, name = "Deafening Roar", reach = 6, foes = { "MAJOR_COWARDICE", "MAJOR_MAIM" }, area = true },
	} },
	-- From here on, those that weaken an enemy.
	{ about = "foes", key = "weakness", label = "Weakness to Elements", skills = {
		{ id = 41548, name = "Weakness to Elements", reach = 28, foes = { "MAJOR_BREACH" } },
		{ id = 41556, name = "Elemental Susceptibility", reach = 28, foes = { "MAJOR_BREACH" } },
		{ id = 41567, name = "Elemental Drain", reach = 28, foes = { "MAJOR_BREACH", "MINOR_MAGICKASTEAL" } },
	} },
	{ about = "foes", key = "siphon", label = "Force Siphon", skills = {
		{ id = 41207, name = "Force Siphon", reach = 28, foes = { "MINOR_LIFESTEAL" } },
		{ id = 41225, name = "Siphon Spirit", reach = 28, foes = { "MINOR_LIFESTEAL", "MINOR_MAGICKASTEAL" } },
		{ id = 41239, name = "Quick Siphon", reach = 28, foes = { "MINOR_LIFESTEAL" } },
	} },
	{ about = "foes", key = "horror", label = "Rune of Eldritch Horror", skills = {
		{ id = 185918, name = "Rune of Eldritch Horror", reach = 15, foes = { "MINOR_VULNERABILITY" } },
		{ id = 185921, name = "Rune of Uncanny Adoration", reach = 15, foes = { "MINOR_VULNERABILITY" } },
		{ id = 183267, name = "Rune of the Colorless Pool", reach = 15, foes = { "MINOR_VULNERABILITY", "MINOR_BRITTLE" } },
	} },
	{ about = "foes", key = "jolt", label = "Runic Jolt", skills = {
		{ id = 183165, name = "Runic Jolt", reach = 22, foes = { "MINOR_MAIM" } },
		{ id = 183430, name = "Runic Sunder", reach = 22, foes = { "MINOR_MAIM" } },
		{ id = 186531, name = "Runic Embrace", reach = 22, foes = { "MINOR_MAIM", "MINOR_LIFESTEAL" } },
	} },
	{ about = "foes", key = "mark", label = "Mark Target", skills = {
		{ id = 37603, name = "Mark Target", reach = 50, foes = { "MAJOR_BREACH" }, one = true },
		{ id = 37631, name = "Piercing Mark", reach = 50, foes = { "MAJOR_BREACH" }, one = true },
		{ id = 37658, name = "Reaper's Mark", reach = 50, foes = { "MAJOR_BREACH" }, one = true },
	} },
	{ about = "foes", key = "strike", label = "Teleport Strike", skills = {
		{ id = 35871, name = "Teleport Strike", reach = 22, foes = { "MINOR_VULNERABILITY" } },
		{ id = 35882, name = "Lotus Fan", reach = 22, foes = { "MINOR_VULNERABILITY" } },
		{ id = 35898, name = "Ambush", reach = 22, foes = { "MINOR_VULNERABILITY" }, own = { "EMPOWER", "MINOR_BERSERK" } },
	} },
	{ about = "foes", key = "shade", label = "Summon Shade", skills = {
		{ id = 36313, name = "Summon Shade", reach = 28, foes = { "MINOR_MAIM" }, stays = 20, area = true },
		{ id = 36283, name = "Dark Shade", reach = 28, foes = { "MINOR_MAIM" }, stays = 20, area = true },
		{ id = 36298, name = "Shadow Image", reach = 28, foes = { "MINOR_MAIM" }, stays = 20, area = true },
	} },
	{ about = "foes", key = "drain", label = "Drain Power", skills = {
		{ id = 37928, name = "Drain Power", reach = 8, own = { "MAJOR_BRUTALITY" } },
		{ id = 37950, name = "Sap Essence", reach = 8, own = { "MAJOR_BRUTALITY" } },
		{ id = 37937, name = "Power Extraction", reach = 8, foes = { "MINOR_COWARDICE" }, own = { "MAJOR_BRUTALITY", "MINOR_COURAGE" }, area = true },
	} },
	{ about = "foes", key = "puncture", label = "Puncture", skills = {
		{ id = 41477, name = "Puncture", reach = 7, foes = { "MAJOR_BREACH" } },
		{ id = 41487, name = "Ransack", reach = 7, foes = { "MAJOR_BREACH" }, own = { "MINOR_PROTECTION" } },
		{ id = 41497, name = "Pierce Armor", reach = 7, foes = { "MAJOR_BREACH", "MINOR_BREACH" } },
	} },
	{ about = "foes", key = "slash", label = "Low Slash", skills = {
		{ id = 41394, name = "Low Slash", reach = 7, foes = { "MINOR_MAIM" } },
		{ id = 41403, name = "Deep Slash", reach = 7, foes = { "MINOR_MAIM" } },
		{ id = 41414, name = "Heroic Slash", reach = 7, foes = { "MINOR_MAIM" }, own = { "MINOR_HEROISM" } },
	} },
	{ about = "foes", key = "swarm", label = "Swarm", skills = {
		{ id = 86026, name = "Swarm", reach = 28, foes = { "MINOR_VULNERABILITY" } },
		{ id = 86030, name = "Fetcher Infection", reach = 28, foes = { "MINOR_VULNERABILITY" } },
		{ id = 86034, name = "Growing Swarm", reach = 28, foes = { "MINOR_VULNERABILITY" }, one = true },
	} },
	{ about = "foes", key = "fissure", label = "Deep Fissure", skills = {
		{ id = 93778, name = "Deep Fissure", reach = 20, foes = { "MAJOR_BREACH", "MINOR_BREACH" }, stays = 4, area = true },
	} },
	{ about = "foes", key = "boneyard", label = "Boneyard", skills = {
		{ id = 115252, name = "Boneyard", reach = 28, foes = { "MINOR_VULNERABILITY" }, stays = 10, area = true },
		{ id = 117805, name = "Unnerving Boneyard", reach = 28, foes = { "MINOR_VULNERABILITY", "MAJOR_BREACH" }, stays = 10, area = true },
		{ id = 117850, name = "Avid Boneyard", reach = 28, foes = { "MINOR_VULNERABILITY" }, stays = 10, area = true },
	} },
	{ about = "foes", key = "caltrops", label = "Razor Caltrops", skills = {
		{ id = 46466, name = "Razor Caltrops", reach = 28, foes = { "MAJOR_BREACH" }, stays = 10, area = true },
	} },
	{ about = "foes", key = "altar", label = "Blood Altar", skills = {
		{ id = 43251, name = "Blood Altar", reach = 28, foes = { "MINOR_LIFESTEAL" }, stays = 30, area = true },
		{ id = 43266, name = "Sanguine Altar", reach = 28, foes = { "MINOR_LIFESTEAL" }, stays = 30, area = true },
		{ id = 43287, name = "Overflowing Altar", reach = 28, foes = { "MINOR_LIFESTEAL" }, stays = 30, area = true },
	} },
	{ about = "foes", key = "beast", label = "Inner Beast", skills = {
		{ id = 43393, name = "Inner Beast", reach = 28, foes = { "MINOR_VULNERABILITY", "MINOR_MAIM" } },
	} },
	{ about = "foes", key = "crushing", label = "Crushing Weapon", skills = {
		{ id = 103623, name = "Crushing Weapon", reach = 7, foes = { "MAJOR_BREACH" }, stays = 6, area = true },
	} },
	{ about = "foes", key = "dragonfire", label = "Disintegrating Dragonfire", skills = {
		{ id = 34039, name = "Disintegrating Dragonfire", reach = 10, foes = { "MAJOR_BREACH" }, area = true },
	} },
	{ about = "foes", key = "tear", label = "Rip and Tear (werewolf)", skills = {
		{ id = 58794, name = "Rip and Tear", reach = 7, foes = { "MAJOR_BREACH" } },
	} },
	{ about = "foes", key = "sunshield", label = "Sun Shield", off = true, skills = {
		{ id = 27501, name = "Sun Shield", reach = 5, foes = { "MINOR_MAIM" }, area = true },
		{ id = 27514, name = "Radiant Ward", reach = 5, foes = { "MINOR_MAIM" }, area = true },
		{ id = 27530, name = "Blazing Shield", reach = 5, foes = { "MINOR_MAIM" }, area = true },
	} },
	{ about = "foes", key = "chains", label = "Chains of Flame", off = true, skills = {
		{ id = 23744, name = "Chains of Flame", reach = 22, foes = { "MAJOR_COWARDICE" } },
		{ id = 23744, name = "Fiery Grip", reach = 22, foes = { "MAJOR_COWARDICE" } },
		{ id = 23778, name = "Chains of Dominance", reach = 22, foes = { "MAJOR_COWARDICE" } },
		{ id = 32229, name = "Chains of Devastation", own = { "MAJOR_BERSERK", "MAJOR_EVASION" } },
	} },
	{ about = "foes", key = "grasp", label = "Grave Grasp", off = true, skills = {
		{ id = 115177, name = "Grave Grasp", reach = 18, foes = { "MINOR_MAIM" }, area = true },
		{ id = 118308, name = "Ghostly Embrace", reach = 18, foes = { "MINOR_MAIM" }, area = true },
		{ id = 118352, name = "Empowering Grasp", reach = 18, buffs = { "EMPOWER" }, foes = { "MAJOR_MAIM" }, area = true },
	} },
	{ about = "foes", key = "encase", label = "Encase", off = true, skills = {
		{ id = 30087, name = "Encase", reach = 18, foes = { "MAJOR_MAIM" }, area = true },
		{ id = 30095, name = "Shattering Spines", reach = 18, foes = { "MAJOR_MAIM" }, area = true },
	} },
	{ about = "foes", key = "petrify", label = "Petrify", off = true, skills = {
		{ id = 33898, name = "Petrify", reach = 7, foes = { "MINOR_BREACH" } },
		{ id = 33921, name = "Fossilize", reach = 7, foes = { "MINOR_BREACH", "MINOR_VULNERABILITY" } },
		{ id = 33944, name = "Shattering Rocks", reach = 7, foes = { "MINOR_BREACH" } },
	} },
	{ about = "foes", key = "terror", label = "Aspect of Terror", off = true, skills = {
		{ id = 38065, name = "Aspect of Terror", reach = 6, foes = { "MAJOR_COWARDICE" }, area = true },
		{ id = 38075, name = "Mass Hysteria", reach = 6, foes = { "MAJOR_COWARDICE" }, area = true },
		{ id = 38096, name = "Manifestation of Terror", reach = 6, foes = { "MAJOR_COWARDICE" }, area = true },
	} },
	{ about = "foes", key = "defile", label = "Defile", off = true, skills = {
		{ id = 40897, name = "Lethal Arrow", reach = 35, foes = { "MINOR_DEFILE" } },
		{ id = 117690, name = "Blighted Blastbones", reach = 28, foes = { "MAJOR_DEFILE" }, stays = 5, area = true },
		{ id = 58876, name = "Claws of Anguish", reach = 7, foes = { "MAJOR_DEFILE" }, area = true },
	} },
	-- And those only you get anything from.
	{ about = "own", key = "focus", label = "Rune Focus", skills = {
		{ id = 23970, name = "Rune Focus", own = { "MAJOR_RESOLVE" } },
		{ id = 23998, name = "Channeled Focus", own = { "MAJOR_RESOLVE" } },
		{ id = 23985, name = "Restoring Focus", own = { "MAJOR_RESOLVE" } },
	} },
	{ about = "own", key = "flare", label = "Solar Flare", skills = {
		{ id = 24110, name = "Solar Flare", own = { "EMPOWER" } },
		{ id = 24147, name = "Dark Flare", own = { "EMPOWER" } },
		{ id = 24157, name = "Solar Barrage", own = { "EMPOWER" } },
	} },
	{ about = "own", key = "sunfire", label = "Sun Fire", skills = {
		{ id = 24171, name = "Sun Fire", own = { "MAJOR_SAVAGERY" } },
		{ id = 24180, name = "Vampire's Bane", own = { "MAJOR_SAVAGERY" } },
		{ id = 24195, name = "Reflective Light", own = { "MAJOR_SAVAGERY" } },
	} },
	{ about = "own", key = "jabs", label = "Biting Jabs", skills = {
		{ id = 27197, name = "Biting Jabs", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "charge", label = "Focused Charge", off = true, skills = {
		{ id = 23716, name = "Focused Charge", own = { "MAJOR_PROTECTION" } },
		{ id = 23726, name = "Explosive Charge", own = { "MAJOR_PROTECTION" } },
		{ id = 23870, name = "Toppling Charge", own = { "MAJOR_PROTECTION" } },
	} },
	{ about = "own", key = "netch", label = "Betty Netch", skills = {
		{ id = 86053, name = "Betty Netch", own = { "MAJOR_BRUTALITY" } },
		{ id = 86057, name = "Blue Betty", own = { "MAJOR_BRUTALITY" } },
		{ id = 86061, name = "Bull Netch", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "lotus", label = "Lotus Flower", skills = {
		{ id = 93908, name = "Lotus Flower", own = { "MAJOR_SAVAGERY" } },
		{ id = 93911, name = "Green Lotus", own = { "MAJOR_SAVAGERY" } },
		{ id = 93914, name = "Lotus Blossom", own = { "MAJOR_SAVAGERY" } },
	} },
	{ about = "own", key = "blur", label = "Blur", skills = {
		{ id = 35909, name = "Blur", own = { "MAJOR_EVASION" } },
		{ id = 35916, name = "Mirage", own = { "MAJOR_EVASION", "MINOR_RESOLVE" } },
		{ id = 35924, name = "Phantasmal Escape", own = { "MAJOR_EVASION" } },
	} },
	{ about = "own", key = "offering", label = "Healthy Offering", off = true, skills = {
		{ id = 36144, name = "Healthy Offering", own = { "MINOR_MENDING" } },
	} },
	{ about = "own", key = "mantle", label = "Spiked Armor", skills = {
		{ id = 23828, name = "Spiked Armor", own = { "MAJOR_RESOLVE" } },
		{ id = 23828, name = "Earthspike Mantle", own = { "MAJOR_RESOLVE" } },
		{ id = 23856, name = "Earthshield Mantle", own = { "MAJOR_RESOLVE" } },
		{ id = 23842, name = "Shatterspike Mantle", own = { "MAJOR_RESOLVE" } },
	} },
	{ about = "own", key = "green", label = "Blood of the Green Dragon", skills = {
		{ id = 33632, name = "Blood of the Green Dragon", own = { "MAJOR_ENDURANCE", "MINOR_VITALITY" } },
	} },
	{ about = "own", key = "obsidian", label = "Obsidian Shield", off = true, skills = {
		{ id = 33866, name = "Obsidian Shield", own = { "MAJOR_MENDING" } },
		{ id = 33872, name = "Igneous Shield", own = { "MAJOR_MENDING" } },
		{ id = 33881, name = "Fragmented Shield", own = { "MAJOR_MENDING" } },
	} },
	{ about = "own", key = "bonearmor", label = "Bone Armor", skills = {
		{ id = 115206, name = "Bone Armor", own = { "MAJOR_RESOLVE", "MINOR_RESOLVE" } },
		{ id = 118237, name = "Beckoning Armor", own = { "MAJOR_RESOLVE", "MINOR_RESOLVE" } },
		{ id = 118244, name = "Summoner's Armor", own = { "MAJOR_RESOLVE", "MINOR_RESOLVE" } },
	} },
	{ about = "own", key = "shocking", label = "Shocking Siphon", skills = {
		{ id = 115924, name = "Shocking Siphon", own = { "MAJOR_SAVAGERY" } },
		{ id = 118763, name = "Detonating Siphon", own = { "MAJOR_SAVAGERY" } },
		{ id = 118008, name = "Mystic Siphon", own = { "MAJOR_SAVAGERY" } },
	} },
	{ about = "own", key = "mage", label = "Skeletal Mage", skills = {
		{ id = 114317, name = "Skeletal Mage", own = { "MAJOR_BRUTALITY" } },
		{ id = 118680, name = "Skeletal Archer", own = { "MAJOR_BRUTALITY" } },
		{ id = 118726, name = "Skeletal Arcanist", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "deaden", label = "Deaden Pain", off = true, skills = {
		{ id = 118623, name = "Deaden Pain", own = { "MAJOR_PROTECTION" } },
	} },
	{ about = "own", key = "exchange", label = "Dark Exchange", skills = {
		{ id = 30012, name = "Dark Exchange", own = { "MINOR_BERSERK" } },
		{ id = 30043, name = "Dark Deal", own = { "MINOR_BERSERK" } },
		{ id = 30072, name = "Dark Conversion", own = { "MINOR_BERSERK" } },
	} },
	{ about = "own", key = "lightning", label = "Lightning Form", skills = {
		{ id = 30235, name = "Lightning Form", own = { "MAJOR_RESOLVE" } },
		{ id = 30244, name = "Hurricane", own = { "MAJOR_RESOLVE", "MINOR_EXPEDITION" } },
		{ id = 30255, name = "Boundless Storm", own = { "MAJOR_RESOLVE" } },
	} },
	{ about = "own", key = "surge", label = "Surge", skills = {
		{ id = 30390, name = "Surge", own = { "MAJOR_BRUTALITY" } },
		{ id = 30396, name = "Power Surge", own = { "MAJOR_BRUTALITY" } },
		{ id = 30406, name = "Critical Surge", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "fatewoven", label = "Fatewoven Armor", skills = {
		{ id = 183648, name = "Fatewoven Armor", own = { "MAJOR_RESOLVE" } },
		{ id = 185908, name = "Cruxweaver Armor", own = { "MAJOR_RESOLVE" } },
		{ id = 186477, name = "Unbreakable Fate", own = { "MAJOR_RESOLVE" } },
	} },
	{ about = "own", key = "venom", label = "Venom Arrow", skills = {
		{ id = 40823, name = "Venom Arrow", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "bladecloak", label = "Blade Cloak", skills = {
		{ id = 40633, name = "Blade Cloak", own = { "MAJOR_EVASION" } },
		{ id = 40642, name = "Quick Cloak", own = { "MAJOR_EVASION" } },
		{ id = 40651, name = "Deadly Cloak", own = { "MAJOR_EVASION" } },
	} },
	{ about = "own", key = "hidden", label = "Hidden Blade", skills = {
		{ id = 40610, name = "Hidden Blade", own = { "MAJOR_BRUTALITY" } },
		{ id = 40619, name = "Shrouded Daggers", own = { "MAJOR_BRUTALITY" } },
		{ id = 40628, name = "Flying Blade", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "momentum", label = "Momentum", skills = {
		{ id = 39881, name = "Momentum", own = { "MAJOR_BRUTALITY", "MINOR_ENDURANCE" } },
		{ id = 39892, name = "Forward Momentum", own = { "MAJOR_BRUTALITY", "MINOR_ENDURANCE" } },
		{ id = 39904, name = "Rally", own = { "MAJOR_BRUTALITY", "MINOR_ENDURANCE" } },
	} },
	{ about = "own", key = "wrecking", label = "Wrecking Blow", off = true, skills = {
		{ id = 40008, name = "Wrecking Blow", own = { "EMPOWER", "MAJOR_BERSERK" } },
	} },
	{ about = "own", key = "degeneration", label = "Degeneration", skills = {
		{ id = 42224, name = "Degeneration", own = { "MAJOR_BRUTALITY" } },
	} },
	{ about = "own", key = "balance", label = "Balance", skills = {
		{ id = 42278, name = "Balance", own = { "MAJOR_RESOLVE" } },
	} },
	{ about = "own", key = "accelerate", label = "Accelerate", skills = {
		{ id = 103503, name = "Accelerate", own = { "MINOR_FORCE" } },
		{ id = 103706, name = "Channeled Acceleration", own = { "MINOR_FORCE" } },
		{ id = 103710, name = "Race Against Time", own = { "MINOR_FORCE" } },
	} },
	{ about = "own", key = "trap", label = "Trap Beast", skills = {
		{ id = 42720, name = "Trap Beast", own = { "MINOR_FORCE" } },
		{ id = 42747, name = "Barbed Trap", own = { "MINOR_FORCE" } },
		{ id = 42771, name = "Lightweight Beast Trap", own = { "MINOR_FORCE" } },
	} },
	{ about = "own", key = "guard", label = "Guard", skills = {
		{ id = 63335, name = "Mystic Guard", own = { "MINOR_VITALITY" } },
		{ id = 63351, name = "Stalwart Guard", own = { "MINOR_FORCE" } },
	} },
	{ about = "own", key = "evasion", label = "Evasion", skills = {
		{ id = 41126, name = "Evasion", own = { "MAJOR_EVASION" } },
		{ id = 41131, name = "Shuffle", own = { "MAJOR_EVASION" } },
		{ id = 41137, name = "Elude", own = { "MAJOR_EVASION" } },
	} },
	{ about = "own", key = "unstoppable", label = "Unstoppable", skills = {
		{ id = 41082, name = "Unstoppable", own = { "MAJOR_RESOLVE" } },
		{ id = 41091, name = "Unstoppable Brute", own = { "MAJOR_RESOLVE" } },
		{ id = 41103, name = "Immovable", own = { "MAJOR_RESOLVE" } },
	} },
	{ about = "own", key = "resolving", label = "Resolving Vigor", skills = {
		{ id = 63255, name = "Resolving Vigor", own = { "MINOR_RESOLVE" } },
	} },
}
M.SHORT_REACH = 8 -- for a skill whose reach neither the list nor the game says

local function say(text)
	if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
		CHAT_ROUTER:AddSystemMessage(text)
	elseif d then
		d(text)
	end
end

local function clamp(n, low, high)
	return math.max(low, math.min(high, n))
end

-- A name as it is read, without the grammar marks some languages carry ("Kampfgebet^n").
-- Kept, as the same few are asked for many times a second.
local names, kept = {}, 0
local function plain(name)
	if type(name) ~= "string" then
		return ""
	end
	local short = names[name]
	if not short then
		if kept >= M.NAMES then
			names, kept = {}, 0
		end
		short = string.gsub(name, "%^.*$", "")
		names[name], kept = short, kept + 1
	end
	return short
end

-- "MINOR_BERSERK" as English players read it.
local inEnglish = {} -- there are only as many as the lists above name
local function english(buff)
	local text = inEnglish[buff]
	if not text then
		text = string.gsub(string.lower(string.gsub(buff, "_", " ")), "%f[%a]%a", string.upper)
		inEnglish[buff] = text
	end
	return text
end

-- ---- settings kept between sessions ----

function M.Sane(saved)
	local out = { skip = {} }
	saved = type(saved) == "table" and saved or {}
	for key, usual in pairs(M.DEFAULTS) do
		out[key] = type(saved[key]) == type(usual) and saved[key] or usual
		if type(usual) == "boolean" and type(saved[key]) == "boolean" then
			out[key] = saved[key]
		end
	end
	out.icon = clamp(math.floor(out.icon), M.MIN_ICON, M.MAX_ICON)
	out.least = clamp(math.floor(out.least), 1, 6)
	out.early = clamp(out.early, 0, 3)
	out.away = clamp(out.away, M.MIN_AWAY, M.MAX_AWAY)
	out.foes = M.FOE_NAMES[out.foes] and out.foes or M.DEFAULTS.foes
	local skip = type(saved.skip) == "table" and saved.skip or {}
	for _, kind in ipairs(M.KINDS) do
		local kept = skip[kind.key]
		if type(kept) ~= "boolean" then
			kept = kind.off == true
		end
		out.skip[kind.key] = kept
	end
	return out
end

-- ---- your skills ----

-- Skills are known by name, in the game's own language: each rank of one has a number of its own.
function M.Learn()
	M.known = {}
	for _, kind in ipairs(M.KINDS) do
		for _, skill in ipairs(kind.skills) do
			skill.kind = kind.key
			M.known[skill.name] = skill
			local name = GetAbilityName and plain(GetAbilityName(skill.id, "player")) or ""
			if name ~= "" then
				M.known[name] = skill
			end
		end
	end
end

-- The watched skill in a slot of a bar, or nil: { name, skill, id, picture, bar }.
function M.InSlot(slot, hotbar)
	if GetSlotType and ACTION_TYPE_ABILITY and GetSlotType(slot, hotbar) ~= ACTION_TYPE_ABILITY then
		return nil -- a scribed skill's number is of another kind
	end
	local id = GetSlotBoundId(slot, hotbar)
	local name = id and id ~= 0 and plain(GetAbilityName(id, "player")) or ""
	local skill = M.known[name]
	if skill and not M.saved.skip[skill.kind] then
		-- The picture on the bar itself: the ability's own can be another than the one you know.
		local picture = GetSlotTexture and GetSlotTexture(slot, hotbar) or ""
		return { name = name, skill = skill, id = id, picture = picture ~= "" and picture or GetAbilityIcon(id), slot = slot, bar = hotbar == HOTBAR_CATEGORY_BACKUP and "back" or "front" }
	end
end

-- Those on your bars, front first, each once. One that is on both goes by the bar you are on, so
-- that you are not told to swap for it.
function M.Watched()
	local list, at = {}, {}
	local active = GetActiveHotbarCategory()
	local bars = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
	if HOTBAR_CATEGORY_WEREWOLF and active == HOTBAR_CATEGORY_WEREWOLF then
		bars = { active } -- the other two are out of reach until you change back
	end
	for _, hotbar in ipairs(bars) do
		for slot = M.FIRST_SLOT, M.LAST_SLOT do
			local found = M.InSlot(slot, hotbar)
			if found and not at[found.name] then
				list[#list + 1] = found
				at[found.name] = #list
			elseif found and hotbar == active then
				list[at[found.name]] = found
			end
		end
	end
	return list
end

local function reach(watched)
	if watched.skill.reach then
		return watched.skill.reach
	end
	local radius = GetAbilityRadius and GetAbilityRadius(watched.id, nil, "player") or 0
	return radius > 0 and radius / 100 or M.SHORT_REACH
end

-- ---- the group ----

-- How far off somebody is in metres; nil when they are somewhere else altogether.
local function metres(tag)
	if not GetUnitRawWorldPosition then
		return 0
	end
	local zone, x, y, z = GetUnitRawWorldPosition("player")
	local theirs, a, b, c = GetUnitRawWorldPosition(tag)
	if zone ~= theirs then
		return nil
	end
	return math.sqrt((x - a) ^ 2 + (y - b) ^ 2 + (z - c) ^ 2) / 100
end

-- What is on somebody, as when it runs out: `types` by the game's kind of buff, `names` by name,
-- `mine` by name for what you cast, and `theirs` for what you did not. Each person's lists are used
-- again at the next look, so they are good only until then.
local function keep(list, key, ends)
	if key ~= nil and (list[key] == nil or ends > list[key]) then
		list[key] = ends
	end
end
local lists = {}
local function read(tag)
	local on = lists[tag]
	if not on then
		on = { types = {}, names = {}, mine = {}, theirs = {} }
		lists[tag] = on
	end
	for _, list in pairs(on) do
		for key in pairs(list) do
			list[key] = nil
		end
	end
	for i = 1, GetNumBuffs(tag) do
		local name, from, ends, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
		if ends == from then
			ends = math.huge -- it has no end
		end
		name = plain(name)
		keep(on.names, name, ends)
		if mine then
			keep(on.mine, name, ends)
		else
			on.theirs[name] = true
		end
		if GetAbilityBuffType then
			local kind = M.types[id]
			if kind == nil then
				kind = GetAbilityBuffType(id, "player") or false
				M.types[id] = kind
			end
			keep(on.types, kind, ends)
		end
	end
	return on
end

-- What a skill leaves on somebody: on an enemy its debuffs; on one of the group its buffs, or its own
-- heal, which goes by its name; and on you what only you get, if you want to be told of that.
-- Made once a look for each kind of person, so it is not to be changed.
local NONE = {}
local function leaves(watched, person)
	local skill = watched.skill
	if person.foe then
		return skill.foes or NONE
	end
	local kind = person.me and "me" or "other"
	local list = watched[kind]
	if list then
		return list
	end
	list = {}
	watched[kind] = list
	if not person.apart then
		for _, buff in ipairs(skill.buffs or {}) do
			list[#list + 1] = buff
		end
		if not (skill.buffs or skill.foes or skill.own) then
			list[1] = watched.name
		end
	end
	if person.me and M.saved.own then
		for _, buff in ipairs(skill.own or {}) do
			list[#list + 1] = buff
		end
	end
	return list
end

-- When one of those runs out on somebody, or nil when it is not there.
local function ends(on, watched, effect)
	if effect == watched.name then
		return on.mine[effect]
	end
	local kind = _G["BUFF_TYPE_" .. effect]
	return kind ~= nil and on.types[kind] or on.names[english(effect)]
end

-- Everybody a skill might be for: alive, connected and in the same place.
function M.People()
	local people = {}
	local function add(tag, me, apart)
		if IsUnitDead(tag) or (IsUnitOnline and not IsUnitOnline(tag)) then
			return
		end
		local far = metres(tag)
		if far then
			people[#people + 1] = { name = me and "you" or plain(GetUnitName(tag)), far = far, tag = tag, on = read(tag), me = me, apart = apart }
		end
	end
	local size = GetGroupSize()
	for i = 1, size do
		local tag = GetGroupUnitTagByIndex(i)
		if tag then
			add(tag, AreUnitsEqual(tag, "player"))
		end
	end
	if size == 0 and (M.saved.alone or M.saved.own) then
		add("player", true, not M.saved.alone) -- apart: only for what is yours alone
	end
	return people
end

-- ---- enemies ----

-- Whether a unit is an enemy that can be hurt: not a player, a corpse, or one shielded for now.
local function hostile(tag)
	return DoesUnitExist(tag) and not IsUnitDead(tag) and not (IsUnitPlayer and IsUnitPlayer(tag))
		and (not IsUnitAttackable or IsUnitAttackable(tag))
end

local function bossTag(tag)
	for i = 1, MAX_BOSSES or 12 do
		if DoesUnitExist("boss" .. i) and AreUnitsEqual(tag, "boss" .. i) then
			return "boss" .. i
		end
	end
end

-- Whether the enemy you aim at is worth a debuff, its rank, and whether it is one of the bosses.
local function aimed()
	if not DoesUnitExist or M.saved.foes == "never" or not hostile("reticleover") then
		return false
	end
	local rank = GetUnitDifficulty and GetUnitDifficulty("reticleover") or 0
	local boss = bossTag("reticleover") ~= nil
	local least = M.saved.foes == "strong" and (MONSTER_DIFFICULTY_HARD or M.STRONG) or (MONSTER_DIFFICULTY_DEADLY or M.DEADLY)
	return boss or rank >= least, rank, boss
end

-- How far off an enemy is in metres, or nil when the game does not say where it is. All noughts is
-- no place: taken for one, the enemy would seem to be far out of reach.
local function awayFrom(tag)
	if not GetUnitRawWorldPosition then
		return nil
	end
	local _, x, y, z = GetUnitRawWorldPosition(tag)
	if x == 0 and y == 0 and z == 0 then
		return nil
	end
	return metres(tag)
end

-- Keeps what was seen of an enemy for /mb look: once the chat is open there is none to aim at.
local function remember(tag, rank, boss, worth)
	local name = plain(GetUnitName(tag))
	for i, met in ipairs(M.met) do
		if met.name == name then
			table.remove(M.met, i)
			break
		end
	end
	local on = {}
	for i = 1, math.min(GetNumBuffs(tag), 12) do
		local effect, _, _, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
		on[i] = plain(effect) .. " " .. tostring(id) .. (mine and " (yours)" or "")
	end
	M.met[#M.met + 1] = { name = name, rank = rank, boss = boss, worth = worth, on = on, far = awayFrom(tag) }
	if #M.met > M.MET then
		table.remove(M.met, 1)
	end
end

-- The enemies worth a debuff: the bosses you are fighting, and the one you aim at if it is strong.
function M.Foes()
	local foes = {}
	if not DoesUnitExist or M.saved.foes == "never" then
		return foes
	end
	local function add(tag)
		local far = awayFrom(tag) -- where the game does not say, it is taken to be near
		foes[#foes + 1] = { name = plain(GetUnitName(tag)), far = math.max(0, (far or 0) - M.BIG), tag = tag, on = read(tag),
			foe = true, placed = far ~= nil }
	end
	local worth, rank, boss = aimed()
	for i = 1, MAX_BOSSES or 12 do
		local tag = "boss" .. i
		if hostile(tag) and IsUnitInCombat(tag) then
			remember(tag, GetUnitDifficulty and GetUnitDifficulty(tag) or 0, true, true)
			add(tag)
		end
	end
	if rank and not (boss and IsUnitInCombat("reticleover")) then
		remember("reticleover", rank, boss, worth)
		if worth then
			add("reticleover")
		end
	end
	return foes
end

-- ---- deciding ----

-- Notes which heals and buffs are to be seen on anybody. One that never shows after being cast is
-- not asked for again: the game does not show it to add-ons, or calls it something else, and it
-- would nag for ever.
local function judge(watched, people, now)
	local cast = M.casts[watched.name]
	local due = cast and not cast.judged and now - cast.at >= M.LAND
	local lost, asked = {}, {}
	for _, person in ipairs(people) do
		for _, effect in ipairs(person.foe and {} or leaves(watched, person)) do
			if not asked[effect] then
				asked[effect] = true
				asked[#asked + 1] = effect
			end
			if ends(person.on, watched, effect) then
				M.seen[effect] = true
				if not (person.foe or person.me) and person.on.theirs[english(effect)] then
					M.theirs[english(effect) .. " on " .. person.name] = true
				end
			end
		end
	end
	for _, effect in ipairs(due and asked or {}) do
		if not M.seen[effect] then
			M.misses[effect] = (M.misses[effect] or 0) + 1
			if M.misses[effect] == M.BLIND then
				lost[#lost + 1] = effect == watched.name and "it" or english(effect)
			end
		end
	end
	if due then
		cast.judged = true
	end
	if #lost > 0 then
		say("MissingBuffs: after " .. M.BLIND .. " casts of " .. watched.name .. " it cannot see " .. table.concat(lost, " or ")
			.. " on anybody, so it has stopped asking for that. /mb look lists what it does see.")
	end
end

-- The same for enemies, but one by one: some cannot be given some things, which says nothing of the
-- rest. Only a cast made while aiming at one is held against it.
local function judgeFoe(watched, people, now)
	local cast = M.casts[watched.name]
	if not cast or not cast.foe or cast.settled then
		return
	end
	for _, person in ipairs(people) do
		if person.foe and person.name == cast.foe then
			local missed, lost = M.immune[person.name] or {}, {}
			M.immune[person.name] = missed
			local due = now - cast.at >= math.max(M.LAND, watched.skill.stays or 0)
			for _, effect in ipairs(leaves(watched, person)) do
				if ends(person.on, watched, effect) then
					missed[effect] = 0
				elseif due then
					missed[effect] = (missed[effect] or 0) + 1
					if missed[effect] == M.BLIND then
						lost[#lost + 1] = english(effect)
					end
				end
			end
			cast.settled = due
			if #lost > 0 then
				say("MissingBuffs: after " .. M.BLIND .. " casts of " .. watched.name .. " it cannot see " .. table.concat(lost, " or ")
					.. " on " .. person.name .. ", so it has stopped asking for that there.")
			end
			return
		end
	end
end

local function visible(effect, person)
	if person.foe then
		return ((M.immune[person.name] or {})[effect] or 0) < M.BLIND
	end
	return M.seen[effect] or (M.misses[effect] or 0) < M.BLIND
end

-- Whether somebody is without something a spell leaves, or about to be.
local function lacks(person, watched, effect, now)
	local till = ends(person.on, watched, effect)
	return visible(effect, person) and (not till or till - now <= M.saved.early)
end

-- The gaps a spell would fill: how many in all, and who they are on. `filled` holds those that another
-- spell is already seeing to. Too few of the group to bother are left out, unless `every` is given;
-- that number is not about enemies, or about what only you get.
local function fills(watched, people, filled, now, every)
	local gaps, without, near = {}, {}, 0
	local friends, single = 0, false
	if watched.skill.one then
		for _, person in ipairs(people) do
			for _, effect in ipairs(person.foe and leaves(watched, person) or {}) do
				local till = ends(person.on, watched, effect)
				single = single or (till ~= nil and till - now > M.saved.early)
			end
		end
	end
	local own = {}
	for _, effect in ipairs(watched.skill.own or {}) do
		own[effect] = true
	end
	local found = {}
	for _, person in ipairs(people) do
		local wanted = person.far <= watched.reach and not (person.foe and single) and leaves(watched, person) or {}
		if #wanted > 0 then
			near = near + (person.foe and 0 or 1)
			local shared, theirs = false, {}
			for _, effect in ipairs(wanted) do
				if not filled[person][effect] and lacks(person, watched, effect, now) then
					theirs[#theirs + 1] = { person = person, effect = effect }
					shared = shared or not (person.foe or own[effect])
				end
			end
			friends = friends + (shared and 1 or 0)
			found[#found + 1] = theirs
		end
	end
	local enough, foe = every or friends >= M.saved.least, false
	for _, theirs in ipairs(found) do
		local before = #gaps
		for _, gap in ipairs(theirs) do
			if enough or gap.person.foe or own[gap.effect] then
				gaps[#gaps + 1] = gap
			end
		end
		if #gaps > before then
			without[#without + 1] = theirs[1].person.name
			foe = foe or theirs[1].person.foe
		end
	end
	return gaps, without, near > 1 and not foe and #without == near
end

-- Who to go to: those without something that no spell of yours reaches them with, the nearest first,
-- as { picture, bar, tag, closer = metres to go }. Once marked for something they stay marked for it until
-- they have it, with no `closer` when you are near enough, but not while a cast is on its way.
local function strays(spells, people, sent, now)
	local marks, marked = {}, {}
	for _, person in ipairs(M.saved.marks and people or {}) do
		local reached, before, still = {}, M.marked[person.name] or {}, {}
		for _, watched in ipairs(spells) do
			for _, effect in ipairs(person.far <= watched.reach and leaves(watched, person) or {}) do
				reached[effect] = true
			end
		end
		local best, most = nil, 0
		for _, watched in ipairs(person.far <= M.saved.away and spells or {}) do
			local gaps = 0
			for _, effect in ipairs(leaves(watched, person)) do
				if (before[effect] or not reached[effect]) and lacks(person, watched, effect, now) then
					still[effect] = true
					gaps = gaps + (sent[person][effect] and 0 or 1)
				end
			end
			if gaps > most then
				best, most = watched, gaps
			end
		end
		marked[person.name] = still
		if best then
			local closer = math.ceil(person.far - best.reach)
			marks[#marks + 1] = { picture = best.picture, bar = best.bar, tag = person.tag, far = person.far, closer = closer > 0 and closer or nil }
		end
	end
	M.marked = marked
	table.sort(marks, function(a, b)
		return a.far < b.far
	end)
	return marks
end

-- The enemies to mark, the nearest first: each with the first of the spells asked for that it needs.
-- One out of reach has none, as on the bar.
local function overFoes(needed, foes)
	local marks = {}
	for _, foe in ipairs(M.saved.overhead and foes or {}) do
		for _, need in ipairs(foe.placed and needed or {}) do
			if need.on[foe] then
				marks[#marks + 1] = { picture = need.picture, bar = need.bar, tag = foe.tag, far = foe.far, foe = foe.name }
				break
			end
		end
	end
	table.sort(marks, function(a, b)
		return a.far < b.far
	end)
	return marks
end

-- What to cast: { name, picture, slot, bar, without = { names }, all }, the one most people need first,
-- after those for enemies; then who to go to, and then the enemies to mark.
-- Several spells can give the same buff, so the one that fills most gaps is taken, then the one
-- that fills most of what is left, until nothing is.
function M.Needed()
	local needed, now = {}, GetFrameTimeSeconds()
	local spells = not IsUnitDead("player") and M.Watched() or {}
	local people = #spells > 0 and M.People() or {}
	local foes = #spells > 0 and M.Foes() or {}
	for _, foe in ipairs(foes) do
		people[#people + 1] = foe
	end
	for _, person in ipairs(people) do
		M.shows = M.shows or not (person.foe or person.me) and next(person.on.theirs) ~= nil
	end
	local filled, ready = {}, {}
	for _, person in ipairs(people) do
		filled[person] = {}
	end
	local function take(gaps)
		for _, gap in ipairs(gaps) do
			filled[gap.person][gap.effect] = true
		end
	end
	for order, watched in ipairs(spells) do
		judge(watched, people, now)
		judgeFoe(watched, people, now)
		watched.order, watched.reach = order, reach(watched)
	end
	for _, watched in ipairs(spells) do
		local cast = M.casts[watched.name]
		if cast and now - cast.at < (watched.skill.stays or M.LAND) then
			take((fills(watched, people, filled, now, true))) -- just cast, and on its way
		else
			ready[#ready + 1] = watched
		end
	end
	local group = {} -- nobody has to go to an enemy, or to themselves
	for _, person in ipairs(people) do
		if not (person.foe or person.apart) then
			group[#group + 1] = person
		end
	end
	local marks = strays(spells, group, filled, now)
	while true do
		local best
		for i, watched in ipairs(ready) do
			local gaps, without, all = fills(watched, people, filled, now)
			if #gaps > 0 and (not best or #gaps > #best.gaps) then
				best = { i = i, watched = watched, gaps = gaps, without = without, all = all }
			end
		end
		if not best then
			break
		end
		take(best.gaps)
		table.remove(ready, best.i)
		local on, foe = {}, false
		for _, gap in ipairs(best.gaps) do
			on[gap.person] = true
			foe = foe or gap.person.foe == true
		end
		needed[#needed + 1] = {
			name = best.watched.name,
			picture = best.watched.picture,
			slot = best.watched.slot,
			bar = best.watched.bar,
			order = best.watched.order,
			without = best.without,
			all = best.all,
			on = on,
			foe = foe,
		}
	end
	table.sort(needed, function(a, b)
		if a.foe ~= b.foe then
			return a.foe -- they last long, and wear off unseen among what the group needs
		end
		if #a.without ~= #b.without then
			return #a.without > #b.without
		end
		return a.order < b.order
	end)
	return needed, marks, overFoes(needed, foes)
end

-- ---- drawing ----

local function who(need)
	local names = need.without
	if need.all then
		return "everyone"
	elseif #names > 2 then
		return names[1] .. ", " .. names[2] .. " and " .. (#names - 2) .. " more"
	end
	return table.concat(names, ", ")
end

-- The button that casts what is in a slot: the game's own picture of it and how many times as wide
-- as high that is, or else its name. It follows buttons the player has moved.
function M.Button(slot)
	if not GetHighestPriorityActionBindingInfoFromName then
		return nil
	end
	local key = GetHighestPriorityActionBindingInfoFromName("GAMEPAD_ACTION_BUTTON_" .. slot, true)
	if key == nil or key == KEY_INVALID then
		return nil
	end
	local picture, width, height
	if GetGamepadIconPathForKeyCode then
		picture, width, height = GetGamepadIconPathForKeyCode(key, false)
	end
	if picture and picture ~= "" then
		return picture, (width or 0) > 0 and (height or 0) > 0 and width / height or 1
	end
	return nil, 1, GetKeyName and GetKeyName(key) or nil
end

M.EXAMPLE = {
	{ id = 41189, slot = 3, bar = "front", without = { "Anna", "Bob" } },
	{ id = 63247, slot = 4, bar = "back", without = { "you" } },
}

M.EXAMPLE_MARK = { id = 41189, bar = "front", tag = "player", closer = 7 }

local function font(high)
	for _, size in ipairs(M.FONTS) do
		if size <= high then
			return "ZoFontGamepadBold" .. size
		end
	end
	return "ZoFontGamepadBold" .. M.FONTS[#M.FONTS]
end

local function paint(control, colour)
	control:SetColor(colour[1], colour[2], colour[3], colour[4])
end

local function put(control, x, y, width, height)
	control:ClearAnchors()
	control:SetAnchor(TOPLEFT, M.window, TOPLEFT, x, y)
	control:SetDimensions(width, height)
end

-- Where the i-th picture goes in the window. The first never moves.
local function place(i)
	local along = (i - 1) * (M.saved.icon + M.GAP)
	if M.saved.vertical then
		return 0, along
	end
	return along, 0
end

local function drawCell(i, need)
	local cell, saved = M.cells[i], M.saved
	for _, control in pairs(cell) do
		control:SetHidden(true)
	end
	if not need then
		return
	end
	local size = saved.icon
	local x, y = place(i)
	paint(cell.Frame, M.COLOURS[need.bar])
	cell.Frame:SetHidden(false)
	cell.Icon:SetTexture(need.picture or GetAbilityIcon(need.id))
	cell.Icon:SetHidden(false)

	local picture, shape, name = M.Button(need.slot)
	if picture or name then
		local high = math.floor(size / 2)
		local wide = math.min(size, math.floor(high * shape))
		put(cell.Patch, x + math.floor((size - wide) / 2), y + size - high, wide, high)
		cell.Patch:SetHidden(false)
		local top = picture and cell.Button or cell.Key
		put(top, x + math.floor((size - wide) / 2), y + size - high, wide, high)
		if picture then
			top:SetTexture(picture)
		else
			top:SetText(name)
		end
		top:SetHidden(false)
	end

	if saved.vertical and saved.names then
		cell.Names:SetText(who(need))
		cell.Names:SetHidden(false)
	elseif need.foe or #need.without > 1 then
		cell.Count:SetText(need.foe and "Foe" or tostring(#need.without))
		paint(cell.Count, need.foe and M.COLOURS.foe or M.COLOURS.count)
		cell.Count:SetHidden(false)
	end
end

function M:Draw(needed)
	for i = 1, M.CELLS do
		drawCell(i, needed[i])
	end
	self.window:SetHidden(#needed == 0)
end

-- ---- the marks in the world ----

-- Where a place in the world is on the screen, from its middle: across and down. One that is out of
-- sight is put at the edge on its side.
local function onScreen(x, y, z)
	local camera, halfWide, halfHigh = M.camera, GuiRoot:GetWidth() / 2, GuiRoot:GetHeight() / 2
	local a, b, c = GuiRender3DPositionToWorldPosition(camera:Get3DRenderSpaceOrigin())
	local function along(i, j, k)
		return (x - a) * i + (y - b) * j + (z - c) * k
	end
	local ahead = along(camera:Get3DRenderSpaceForward())
	local right, up = along(camera:Get3DRenderSpaceRight()), along(camera:Get3DRenderSpaceUp())
	local size = M.saved.icon
	local wide, high = halfWide - size * 1.5, halfHigh - size / 2 - M.EDGE -- the words are wider than the picture
	if ahead <= 1 then
		return right < 0 and -wide or wide, 0
	end
	local across, down = GetWorldDimensionsOfViewFrustumAtDepth(ahead)
	-- The distance is written under the picture, so there is more to keep clear below.
	return clamp(right / across * 2 * halfWide, -wide, wide), clamp(-up / down * 2 * halfHigh, -high, high - size / 2)
end

-- Keeps the marks over those they are for. It runs at every frame, but only while there are any.
function M:Frame()
	Set3DRenderSpaceToCurrentCamera(NAME .. "Camera")
	local here = GetUnitRawWorldPosition("player")
	for i, mark in ipairs(self.marks) do
		local zone, x, y, z
		-- You may have aimed at something else since it was marked, or it may be gone.
		if not mark.foe or (DoesUnitExist(mark.tag) and plain(GetUnitName(mark.tag)) == mark.foe and awayFrom(mark.tag)) then
			zone, x, y, z = GetUnitRawWorldPosition(mark.tag)
		end
		local holder = self.signs[i].holder
		holder:SetHidden(zone ~= here)
		if zone == here then
			local across, down = onScreen(x, y + (mark.foe and M.OVER_FOE or M.OVERHEAD), z)
			holder:ClearAnchors()
			holder:SetAnchor(CENTER, GuiRoot, CENTER, across, down)
		end
	end
end

function M:Mark(people, foes)
	if not (Set3DRenderSpaceToCurrentCamera and GetWorldDimensionsOfViewFrustumAtDepth
		and GuiRender3DPositionToWorldPosition and GetUnitRawWorldPosition) then
		return
	end
	self.marks = {}
	local marks = {}
	for _, list in ipairs({ people, foes }) do
		for i = 1, math.min(#list, M.MARKS) do
			marks[#marks + 1] = list[i]
		end
	end
	for i, sign in ipairs(self.signs) do
		local mark = marks[i]
		self.marks[i] = mark
		if mark then
			paint(sign.Frame, M.COLOURS[mark.bar])
			sign.Icon:SetTexture(mark.picture or GetAbilityIcon(mark.id))
			sign.Far:SetText(mark.closer and mark.closer .. " m closer" or "")
		else
			sign.holder:SetHidden(true)
		end
	end
	if #self.marks == 0 then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Frame")
	else
		self:Frame()
		if not self.following then
			EVENT_MANAGER:RegisterForUpdate(NAME .. "Frame", 0, function()
				M:Frame()
			end)
		end
	end
	self.following = #self.marks > 0
end

function M:Look()
	local needed, marks, foes = {}, {}, {}
	if self.looking then
		needed, marks, foes = M.Needed()
	end
	M.Tally(needed)
	if #needed == 0 and self.previewing then
		needed = M.EXAMPLE
	end
	if #marks == 0 and self.previewing and self.saved.marks then
		marks = { M.EXAMPLE_MARK }
	end
	self:Draw(needed)
	self:Mark(marks, foes)
end

-- Puts the window in its place, all of it on the screen however many spells there are, with
-- everything in it at the saved size. The place is that of the middle of the first picture.
function M:Layout()
	local saved = self.saved
	local size = saved.icon
	local long, names = M.CELLS * (size + M.GAP) - M.GAP, M.GAP + M.NAMES_WIDTH
	local width = saved.vertical and size + (saved.names and names or 0) or long
	local height = saved.vertical and long or size
	local halfWide, halfHigh = math.floor(GuiRoot:GetWidth() / 2), math.floor(GuiRoot:GetHeight() / 2)
	local half = math.floor(size / 2)
	saved.x = clamp(saved.x, half - halfWide, halfWide - width + half)
	saved.y = clamp(saved.y, half - halfHigh, halfHigh - height + half)
	self.window:ClearAnchors()
	self.window:SetAnchor(TOPLEFT, GuiRoot, CENTER, saved.x - half, saved.y - half)
	self.window:SetDimensions(width, height)
	for i, cell in ipairs(self.cells) do
		local x, y = place(i)
		put(cell.Frame, x, y, size, size)
		put(cell.Icon, x + M.FRAME, y + M.FRAME, size - 2 * M.FRAME, size - 2 * M.FRAME)
		put(cell.Count, x, y, size - M.FRAME, math.floor(size / 2))
		put(cell.Names, x + size + M.GAP, y, M.NAMES_WIDTH, size)
		cell.Count:SetFont(font(size / 2))
		cell.Key:SetFont(font(size / 3))
		cell.Names:SetFont(font(size / 2))
	end
	for _, sign in ipairs(self.signs) do
		sign.holder:SetDimensions(size, size)
		sign.Frame:SetDimensions(size, size)
		sign.Icon:SetDimensions(size - 2 * M.FRAME, size - 2 * M.FRAME)
		sign.Far:SetFont(font(size / 2))
	end
end

-- The marks, on a layer under the rest of the screen's furniture, and what finds the camera.
local function buildMarks()
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Marks")
	window:SetDrawTier(DT_LOW)
	window:SetDrawLayer(DL_BACKGROUND)
	window:SetAnchorFill(GuiRoot)
	window:SetMouseEnabled(false)
	M.camera = WINDOW_MANAGER:CreateControl(NAME .. "Camera", GuiRoot, CT_CONTROL)
	if M.camera.Create3DRenderSpace then
		M.camera:Create3DRenderSpace()
	end
	M.signs, M.marks = {}, {}
	for i = 1, 2 * M.MARKS do
		local holder = WINDOW_MANAGER:CreateControl(NAME .. "Mark" .. i, window, CT_CONTROL)
		holder:SetHidden(true)
		local sign = { holder = holder }
		for level, part in ipairs({ "Frame", "Icon", "Far" }) do
			local control = WINDOW_MANAGER:CreateControl(NAME .. "Mark" .. part .. i, holder, part == "Far" and CT_LABEL or CT_TEXTURE)
			control:SetDrawLevel(level)
			sign[part] = control
		end
		sign.Frame:SetAnchor(CENTER, holder, CENTER, 0, 0)
		sign.Icon:SetAnchor(CENTER, holder, CENTER, 0, 0)
		sign.Far:SetAnchor(TOP, holder, BOTTOM, 0, 0)
		M.signs[i] = sign
	end
end

-- The pictures and letters, made once.
function M:Build()
	local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
	window:SetDrawTier(DT_HIGH)
	window:SetDrawLayer(DL_OVERLAY)
	window:SetMouseEnabled(false)
	window:SetHidden(true)
	self.window, self.cells = window, {}
	local function make(i, part, kind, level)
		local control = WINDOW_MANAGER:CreateControl(NAME .. part .. i, window, kind)
		control:SetDrawLevel(level)
		control:SetHidden(true)
		self.cells[i][part] = control
		return control
	end
	local function letters(i, part, level, align)
		local label = make(i, part, CT_LABEL, level)
		label:SetHorizontalAlignment(align)
		label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
		if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
			label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
		end
		if label.SetMaxLineCount then
			label:SetMaxLineCount(1)
		end
	end
	for i = 1, M.CELLS do
		self.cells[i] = {}
		make(i, "Frame", CT_TEXTURE, 1)
		make(i, "Icon", CT_TEXTURE, 2)
		paint(make(i, "Patch", CT_TEXTURE, 3), M.COLOURS.patch)
		make(i, "Button", CT_TEXTURE, 4)
		letters(i, "Key", 4, TEXT_ALIGN_CENTER)
		letters(i, "Count", 4, TEXT_ALIGN_RIGHT)
		letters(i, "Names", 4, TEXT_ALIGN_LEFT)
	end
	buildMarks()
end

-- It looks only in a fight (unless that is switched off) and with no menu open.
function M:Refresh()
	local wanted = self.hud and (self.inCombat or not self.saved.combatOnly)
	if wanted and not self.looking then
		EVENT_MANAGER:RegisterForUpdate(NAME .. "Look", M.LOOK_MS, function()
			M:Look()
		end)
	elseif self.looking and not wanted then
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Look")
	end
	self.looking = wanted
	self:Look()
end

-- After any change to the settings: show it for a moment, with an example if there is nothing to say.
function M:Changed()
	self.previewing = true
	EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
	EVENT_MANAGER:RegisterForUpdate(NAME .. "Preview", M.PREVIEW_MS, function()
		EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
		M.previewing = false
		M:Look()
	end)
	self:Layout()
	self:Refresh()
end

function M:Reset()
	for key, usual in pairs(M.Sane()) do
		self.saved[key] = usual
	end
	self:Changed()
end

-- ---- chat ----

local HELP = "MissingBuffs: /mb look (what it watches, and what of yours it sees on each person), "
	.. "/mb combat (only in a fight, on or off), /mb alone (watch yourself when not in a group, on or off), "
	.. "/mb marks (mark people who are too far off, on or off), "
	.. "/mb overhead (the spell over an enemy's head too, on or off), "
	.. "/mb enemies (which enemies to watch: strong ones and bosses, bosses only, or none), /mb own (what only you get, on or off), "
	.. "/mb horizontal or /mb vertical, /mb reset."

-- What it watches and what it reads, for when something looks wrong. It changes nothing.
function M.Report()
	local watching = {}
	for _, watched in ipairs(M.Watched()) do
		local skill, gives = watched.skill, {}
		local function add(buffs, whose)
			local names = {}
			for i, buff in ipairs(buffs or {}) do
				names[i] = english(buff)
			end
			if #names > 0 then
				gives[#gives + 1] = table.concat(names, " and ") .. whose
			end
		end
		add(skill.buffs, "")
		add(M.saved.foes ~= "never" and skill.foes or nil, " on enemies")
		add(M.saved.own and skill.own or nil, " on you")
		if not (skill.buffs or skill.foes or skill.own) then
			gives[1] = "your own heal"
		end
		if #gives > 0 then
			watching[#watching + 1] = watched.name .. " (" .. table.concat(gives, ", ") .. ")"
		end
	end
	local hurts = false
	for _, watched in ipairs(M.Watched()) do
		hurts = hurts or (M.saved.foes ~= "never" and watched.skill.foes ~= nil)
	end
	local lines = { #watching > 0 and "Watching: " .. table.concat(watching, ", ") .. "."
		or "There is nothing on your bars that it watches." }
	local function person(tag)
		local yours = {}
		for i = 1, GetNumBuffs(tag) do
			local name, _, _, _, _, _, _, _, _, _, id, _, mine = GetUnitBuffInfo(tag, i)
			if mine then
				yours[#yours + 1] = plain(name) .. " " .. tostring(id)
			end
		end
		local far = metres(tag)
		lines[#lines + 1] = plain(GetUnitName(tag)) .. (far and string.format(" (%d m): ", far) or " (elsewhere): ")
			.. (#yours > 0 and table.concat(yours, ", ") or "nothing of yours") .. "."
	end
	for i = 1, GetGroupSize() do
		local tag = GetGroupUnitTagByIndex(i)
		if tag then
			person(tag)
		end
	end
	if GetGroupSize() == 0 then
		person("player")
	end
	for _, met in ipairs(M.met) do
		lines[#lines + 1] = met.name .. ": rank " .. met.rank .. ", " .. (met.boss and "" or "no ") .. "boss bar, "
			.. (met.worth and "" or "not ") .. "watched, " .. (met.far and string.format("%d m away", met.far) or "place not given") .. ". On it: " .. (#met.on > 0 and table.concat(met.on, ", ") or "nothing") .. "."
	end
	if hurts and #M.met == 0 then
		lines[#lines + 1] = "No boss, and no enemy you aimed at, has been seen since you logged in."
	end
	return lines
end

-- ---- a report of each fight, for FightLog, if that is there ----

-- Keeps count of what is on the screen to cast: how often, and for how long.
function M.Tally(needed)
	local now, on = GetFrameTimeSeconds(), {}
	for _, need in ipairs(needed) do
		on[need.name] = true
		local asked = M.asked[need.name] or { times = 0, total = 0, longest = 0 }
		M.asked[need.name] = asked
		if not asked.since then
			asked.since, asked.times = now, asked.times + 1
		end
	end
	for name, asked in pairs(M.asked) do
		if asked.since and not on[name] then
			local lasted = now - asked.since
			asked.total, asked.longest, asked.since = asked.total + lasted, math.max(asked.longest, lasted), nil
		end
	end
end

-- A fight begins: what is up now counts from now.
function M.Begin()
	M.theirs, M.shows = {}, false
	for name, asked in pairs(M.asked) do
		M.asked[name] = asked.since and { times = 1, total = 0, longest = 0, since = GetFrameTimeSeconds() } or nil
	end
end

function M.FightReport()
	local names, lines, now, saved = {}, {}, GetFrameTimeSeconds(), M.saved
	for name in pairs(M.asked) do
		names[#names + 1] = name
	end
	table.sort(names)
	for i, name in ipairs(names) do
		local asked = M.asked[name]
		local lasting = asked.since and now - asked.since or 0
		lines[i] = string.format("Asked for %s %s, %d s in all, %d s at the longest.", name, asked.times == 1 and "once" or asked.times .. " times",
			math.floor(asked.total + lasting + 0.5), math.floor(math.max(asked.longest, lasting) + 0.5))
	end
	if #lines == 0 then
		lines[1] = "It asked for nothing in this fight."
	end
	if GetGroupSize() > 0 then
		-- Whether the game tells add-ons of these at all, which is what counting others' buffs depends on.
		local theirs = {}
		for one in pairs(M.theirs) do
			theirs[#theirs + 1] = one
		end
		table.sort(theirs)
		lines[#lines + 1] = "Other players' effects on your group: "
			.. (#theirs > 0 and table.concat(theirs, "; ") or M.shows and "seen, but none that it watches" or "none seen") .. "."
	end
	local function set(on)
		return on and "on" or "off"
	end
	lines[#lines + 1] = "Set to: enemies " .. string.lower(M.FOE_NAMES[saved.foes]) .. "; when alone " .. set(saved.alone) .. "; marks " .. set(saved.marks)
		.. "; over heads " .. set(saved.overhead) .. "; what only you get " .. set(saved.own) .. "."
	for _, line in ipairs(M.Report()) do
		lines[#lines + 1] = line
	end
	return lines
end

FightLogSources = FightLogSources or {}
FightLogSources.MissingBuffs = {
	version = "1.4.3",
	start = function() M.Begin() end,
	report = function() return M.FightReport() end,
}

function M.Command(text)
	local word = string.match(string.lower(text or ""), "^%s*(%a+)")
	local saved = M.saved
	if word == "look" then
		for _, report in ipairs(M.Report()) do
			say(report)
		end
	elseif word == "combat" then
		saved.combatOnly = not saved.combatOnly
		say(saved.combatOnly and "MissingBuffs: only in a fight." or "MissingBuffs: in and out of a fight.")
		M:Changed()
	elseif word == "alone" then
		saved.alone = not saved.alone
		say(saved.alone and "MissingBuffs: watches you when you are not in a group." or "MissingBuffs: only in a group.")
		M:Changed()
	elseif word == "marks" then
		saved.marks = not saved.marks
		say(saved.marks and "MissingBuffs: marks people your spells do not reach." or "MissingBuffs: marks nobody.")
		M:Changed()
	elseif word == "overhead" then
		saved.overhead = not saved.overhead
		say(saved.overhead and "MissingBuffs: your debuffs over enemies' heads too." or "MissingBuffs: your debuffs only on the bar.")
		M:Changed()
	elseif word == "enemies" then
		local at = 1
		for i, which in ipairs(M.FOES) do
			at = which == saved.foes and i or at
		end
		saved.foes = M.FOES[at % #M.FOES + 1]
		say("MissingBuffs: enemies watched for debuffs: " .. string.lower(M.FOE_NAMES[saved.foes]) .. ".")
		M:Changed()
	elseif word == "own" then
		saved.own = not saved.own
		say(saved.own and "MissingBuffs: also what only you get from a spell." or "MissingBuffs: not what only you get from a spell.")
		M:Changed()
	elseif word == "horizontal" or word == "vertical" then
		saved.vertical = word == "vertical"
		M:Changed()
	elseif word == "reset" then
		M:Reset()
	else
		say(HELP)
	end
end

-- ---- the settings menu, when the settings library is installed ----

local function addSettings()
	local lib = LibHarvensAddonSettings
	local panel = lib and lib:AddAddon(NAME)
	if not panel then
		return
	end
	local halfWide = math.floor(GuiRoot:GetWidth() / 20) * 10
	local halfHigh = math.floor(GuiRoot:GetHeight() / 20) * 10
	local function slider(label, tooltip, key, low, high, step, unit)
		return {
			type = lib.ST_SLIDER,
			label = label,
			tooltip = tooltip,
			min = low,
			max = high,
			step = step,
			format = "%d",
			unit = unit or "",
			default = M.DEFAULTS[key],
			getFunction = function()
				return M.saved[key]
			end,
			setFunction = function(value)
				M.saved[key] = value
				M:Changed()
			end,
		}
	end
	local function switch(label, tooltip, usual, get, set)
		return {
			type = lib.ST_CHECKBOX,
			label = label,
			tooltip = tooltip,
			default = usual,
			getFunction = get,
			setFunction = function(value)
				set(value and true or false)
				M:Changed()
			end,
		}
	end
	local function option(label, tooltip, key)
		return switch(label, tooltip, M.DEFAULTS[key], function()
			return M.saved[key]
		end, function(value)
			M.saved[key] = value
		end)
	end
	local layouts = { { name = "Horizontal", data = false }, { name = "Vertical", data = true } }
	local which = {}
	for i, key in ipairs(M.FOES) do
		which[i] = { name = M.FOE_NAMES[key], data = key }
	end
	local list = {
		{
			type = lib.ST_DROPDOWN,
			label = "Enemies",
			tooltip = "Which enemies to ask for your debuffs on. Bosses are those with a health bar at the top of the screen, and the strongest others. Strong ones are watched while you aim at them. Ordinary ones never are.",
			items = which,
			default = M.FOE_NAMES[M.DEFAULTS.foes],
			getFunction = function()
				return M.FOE_NAMES[M.saved.foes]
			end,
			setFunction = function(_, name)
				for key, called in pairs(M.FOE_NAMES) do
					if called == name then
						M.saved.foes = key
					end
				end
				M:Changed()
			end,
		},
		option("Mark enemies", "Puts the spell's picture over an enemy that is without your debuff, as well as on the bar. Only where the game says where the enemy is, which it has not done on a PS5 so far. Three at most, and only those your spell would reach. Only you see it.", "overhead"),
		option("Your own buffs", "Also asks for what only you get from a spell, such as Major Resolve from your armour skill.", "own"),
		{
			type = lib.ST_DROPDOWN,
			label = "Layout",
			tooltip = "Whether the spells go across or down. The first is always in the same place.",
			items = layouts,
			default = layouts[1].name,
			getFunction = function()
				return M.saved.vertical and layouts[2].name or layouts[1].name
			end,
			setFunction = function(_, name)
				M.saved.vertical = name == layouts[2].name
				M:Changed()
			end,
		},
		option("Names", "With the vertical layout: who is without it, beside each spell. Off: how many, as in the horizontal one.", "names"),
		slider("How many people", "Says nothing until this many people near you are without it. 1 suits a group of four; 2 or 3 is calmer in a trial.", "least", 1, 6, 1),
		slider("How early", "Counts a heal or buff as gone this long before it runs out, so there is time to cast.", "early", 0, 3, 1, " s"),
		option("Only in combat", "Off: it watches all the time.", "combatOnly"),
		option("When alone too", "Watches you when you are not in a group, which is a way to try it out.", "alone"),
		option("Mark people out of reach", "Puts the spell's picture over anybody who is without it and too far off for you to give it, with how much closer to go. Only you see it. An example shows over you for a few seconds as you change this.", "marks"),
		slider("How far to look", "Nobody further off than this is marked.", "away", M.MIN_AWAY, M.MAX_AWAY, 5, " m"),
		slider("Left and right", "0 is the middle of the screen. An example shows for a few seconds as you change it.", "x", -halfWide, halfWide, 10),
		slider("Up and down", "0 is the middle of the screen. Lower numbers are higher up.", "y", -halfHigh, halfHigh, 10),
		slider("Size", "How big the pictures are.", "icon", M.MIN_ICON, M.MAX_ICON, 4),
	}
	local headings, about = { group = "Skills for the group", foes = "Skills that weaken enemies", own = "Skills only for you" }, nil
	for _, kind in ipairs(M.KINDS) do
		if about ~= (kind.about or "group") then
			about = kind.about or "group"
			if lib.ST_SECTION then
				list[#list + 1] = { type = lib.ST_SECTION, label = headings[about] }
			end
		end
		local names = {}
		for i, skill in ipairs(kind.skills) do
			names[i] = skill.name
		end
		list[#list + 1] = switch(kind.label, "Watched when it is on one of your bars: " .. table.concat(names, ", ") .. ".", not kind.off, function()
			return not M.saved.skip[kind.key]
		end, function(value)
			M.saved.skip[kind.key] = not value
		end)
	end
	list[#list + 1] = {
		type = lib.ST_BUTTON,
		label = "Put it back",
		buttonText = "Put it back",
		tooltip = "Every setting back to how it started.",
		clickHandler = function()
			M:Reset()
		end,
	}
	panel:AddSettings(list)
end

-- ---- start ----

local function showing(scene)
	return scene ~= nil and scene:IsShowing()
end

local function watchScene(scene, key)
	if scene then
		scene:RegisterCallback("StateChange", function(_, newState)
			M.scenes[key] = newState == SCENE_SHOWN or newState == SCENE_SHOWING
			M.hud = M.scenes.hud or M.scenes.hudui or false
			M:Refresh()
		end)
	end
end

local function OnLoaded(_, loadedName)
	if loadedName ~= NAME then
		return
	end
	EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
	MissingBuffsSaved = M.Sane(MissingBuffsSaved)
	M.saved = MissingBuffsSaved
	M.asked, M.theirs, M.shows = {}, {}, false
	M.casts, M.seen, M.misses, M.types, M.marked, M.immune, M.met = {}, {}, {}, {}, {}, {}, {}
	M.Learn()

	M:Build()
	M:Layout()

	-- Without the HUD's scenes to follow, it is simply there whenever combat allows.
	M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
	M.hud = (not HUD_SCENE and not HUD_UI_SCENE) or M.scenes.hud or M.scenes.hudui
	watchScene(HUD_SCENE, "hud")
	watchScene(HUD_UI_SCENE, "hudui")

	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
		if HUD_SCENE or HUD_UI_SCENE then
			M.scenes = { hud = showing(HUD_SCENE), hudui = showing(HUD_UI_SCENE) }
			M.hud = M.scenes.hud or M.scenes.hudui
		end
		M.inCombat = IsUnitInCombat("player")
		M.Learn()
		M:Layout()
		M:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
		M.inCombat = inCombat
		M:Refresh()
	end)
	EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
		local watched = M.InSlot(slot, GetActiveHotbarCategory())
		if watched then
			local skill = watched.skill
			local foe = skill.foes and aimed() and plain(GetUnitName("reticleover")) or nil
			-- One that is aimed, at something not worth it, changes nothing for those that are.
			if foe or skill.area or not skill.foes then
				M.casts[watched.name] = { at = GetFrameTimeSeconds(), foe = foe }
				M:Look()
			end
		end
	end)

	SLASH_COMMANDS["/missingbuffs"] = M.Command
	SLASH_COMMANDS["/mb"] = M.Command
	addSettings()
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
