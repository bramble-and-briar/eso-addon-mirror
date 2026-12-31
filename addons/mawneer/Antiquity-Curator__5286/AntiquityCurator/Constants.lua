local ADDON_NAME = "AntiquityCurator"

local ACUR = {}
ACUR.name = ADDON_NAME
ACUR.version = "1.1.0"
_G[ADDON_NAME] = ACUR

-- What a lead pays out, as the list shows it. A set fragment reports the kind of
-- its set's reward, with `isFragment` set on the entry alongside.
ACUR.REWARD_FURNISHING  = "furnishing"
ACUR.REWARD_TREASURE    = "treasure"     -- sells to a merchant for gold
ACUR.REWARD_MYTHIC      = "mythic"
ACUR.REWARD_GEAR        = "gear"
ACUR.REWARD_MOTIF       = "motif"        -- crafting style motif book or chapter
ACUR.REWARD_RECIPE      = "recipe"       -- provisioning recipe or furnishing plan
ACUR.REWARD_COLLECTIBLE = "collectible"  -- mount, pet, memento, body marking...
ACUR.REWARD_CURRENCY    = "currency"
ACUR.REWARD_OTHER       = "other"
ACUR.REWARD_NONE        = "none"

-- How close a lead is to expiring.
ACUR.URGENCY_EXPIRED = 0
ACUR.URGENCY_URGENT  = 1   -- inside the "urgent" window (default 2 days)
ACUR.URGENCY_SOON    = 2   -- inside the "soon" window (default 7 days)
ACUR.URGENCY_OK      = 3

-- The two bands reminders talk about: "very soon" is the urgent window
-- (expired leads included), "soon" the soon window.
ACUR.BAND_VERY_SOON = "verySoon"
ACUR.BAND_SOON      = "soon"

-- How a centre-screen warning names its very-soon leads.
ACUR.WARNING_ONE   = "one"     -- exactly one: by name
ACUR.WARNING_COUNT = "count"   -- several: how many

-- A /reloadui repeats no reminder; a login always reminds. The addon notes the
-- time when ReloadUI is called, and a UI load within this many seconds of it is
-- that reload. The limit is for a crash after a reload, which leaves the note
-- behind for the next login.
ACUR.RELOAD_MAX_SECONDS = 2 * 60
-- After a loading screen, leads are read and reminders sent this much later.
-- During the first activation the chat windows may not exist yet, the loading
-- screen is still up, and lead timers may still read 0.
ACUR.REMINDER_DELAY_MS = 4000
-- If the login check found nothing to say, lead data arriving within this many
-- seconds (EVENT_ANTIQUITIES_UPDATED) runs it again.
ACUR.REMINDER_LOGIN_RETRY_SECONDS = 60

-- How far digging an antiquity has got towards its codex entries. Each
-- recovery unlocks the next entry, so recovered / entries is the progress.
ACUR.CODEX_NEW      = "new"       -- never recovered
ACUR.CODEX_PARTIAL  = "partial"   -- some entries still locked
ACUR.CODEX_COMPLETE = "complete"  -- every entry unlocked (recovered >= entries)
ACUR.CODEX_NONE     = "none"      -- has no codex entries to unlock

-- The "Show" dropdown. Order here is the order in the dropdown.
ACUR.FILTER_ALL          = "all"
ACUR.FILTER_CURRENT_ZONE = "zone"
ACUR.FILTER_EXPIRING     = "expiring"
ACUR.FILTER_FURNISHING   = "furnishing"
ACUR.FILTER_TREASURE     = "treasure"
ACUR.FILTER_MOTIFS       = "motifs"
ACUR.FILTER_FRAGMENTS    = "fragments"
ACUR.FILTER_NEVER_DONE   = "never"
ACUR.FILTERS = {
    ACUR.FILTER_ALL,
    ACUR.FILTER_CURRENT_ZONE,
    ACUR.FILTER_EXPIRING,
    ACUR.FILTER_FURNISHING,
    ACUR.FILTER_TREASURE,
    ACUR.FILTER_MOTIFS,
    ACUR.FILTER_FRAGMENTS,
    ACUR.FILTER_NEVER_DONE,
}

ACUR.DAY = 24 * 60 * 60

ACUR.COLOR = {
    head    = "|c9FD3FF",
    urgent  = "|cDD6666",
    soon    = "|cE8C15A",
    good    = "|c66DD66",
    dim     = "|c9A9A9A",
    value   = "|cFFFFFF",
    r       = "|r",
}

ACUR.defaults = {
    urgentDays   = 2,
    soonDays     = 7,
    lockWindow   = false,
    useJournal   = true,   -- open the Journal tab rather than the floating window
    lastFilter   = ACUR.FILTER_ALL,
    hideSkillTooLow = false,  -- leave out leads the character lacks the skills to scry
    sortKey      = "expiresAt",
    sortAscending = true,

    -- Reminders (Reminders.lua)
    remindLoginChat        = true,   -- chat line at login
    remindZoneChat         = true,   -- chat line on arriving in a zone with leads
    remindZoneOnlyExpiring = false,  -- ...only when one of them is in a band
    remindCenterScreen     = true,   -- centre-screen warning for very-soon leads
    -- Kept so a /reloadui does not repeat reminders, cleared at each login: when
    -- ReloadUI was called, whether the login reminder was shown, and the zones
    -- announced ({ [zoneId] = true }).
    reminderSession = { reloadAt = 0, loginShown = false, zones = {} },

    window = { point = CENTER, relPoint = CENTER, x = 0, y = 0 },
}
