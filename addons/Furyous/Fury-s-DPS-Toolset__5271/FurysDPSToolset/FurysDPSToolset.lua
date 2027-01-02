-- Fury's DPS Toolset
-- Tools for damage dealers, each one a switch on the settings page. Nothing runs until you turn
-- it on. It shows what you did with your own bars: it never names a skill or set to use.

FurysDPSToolset = {}
local DT = FurysDPSToolset

DT.name    = "FurysDPSToolset"
DT.title   = "Fury's DPS Toolset"
DT.version = "2027.01.01.04"

DT.defaults = {
    welcomed = false,
    alphaPending = true,        -- the Beta test pop-up shows once, before Start here
    walkthroughPending = true,  -- Start here opens over the window the first time it opens
    moving = false,             -- the boxes can be dragged (off again at every load)
    heavyBuild = false,         -- a heavy attack build: the light attack line is left out

    dryPct = 15,                -- "running dry" under this % (the other roles start at 20)

    bossDmgOnly = false,        -- in a fight with a boss, count only the damage on bosses

    -- Test
    cards = {},                 -- DPS Qualification Cards, newest first
    cardCount = 0,
}
DT.Clock = LibFury.Clock   -- one clock text for all role toolsets

function DT.Pct(share) return zo_round((share or 0) * 100) .. "%" end

-- Seconds with two decimals (weave times).
function DT.Sec(ms) return DT.Theme.Fmt("%.2f", (ms or 0) / 1000) end

-- "Where are you as a damage dealer?"
local STEPS = {
    { key = "start",   name = GetString(SI_LIBFURY_STEP_STARTING_OUT),
      text = GetString(SI_FURYSDPSTOOLSET_SH2_1_1),
      on = { "rhythmOn", "fightsOn" } },
    { key = "dungeon", name = GetString(SI_LIBFURY_STEP_DUNGEONS),
      text = GetString(SI_FURYSDPSTOOLSET_SH2_1_2),
      on = { "keepOn", "alertsOn", "liveOn" } },
    { key = "trial",   name = GetString(SI_LIBFURY_W_TRIALS),
      text = GetString(SI_FURYSDPSTOOLSET_SH2_1_3),
      on = { "debOn", "setsOn", "trkOn" } },
}

-- "What each part does" (/fdps guide).
DT.START_SECTIONS = {
    { title = GetString(SI_FURYSDPSTOOLSET_GUIDE_1_TITLE), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_1_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_1_B), GetString(SI_FURYSDPSTOOLSET_GUIDE_1_C) } },
    { title = GetString(SI_LIBFURY_RHYTHM), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_2_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_2_B) } },
    { title = GetString(SI_LIBFURY_KEEP_TITLE), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_3_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_3_B) } },
    { title = GetString(SI_LIBFURY_ALERTS), lines = { GetString(SI_FURYSDPSTOOLSET_GUIDE_4_A) } },
    { title = GetString(SI_LIBFURY_FIGHTS), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_5_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_5_B), GetString(SI_FURYSDPSTOOLSET_GUIDE_5_C) } },
    { title = GetString(SI_FURYSDPSTOOLSET_DPS_TEST), lines = {
        GetString(SI_FURYSDPSTOOLSET_GUIDE_6_A), GetString(SI_FURYSDPSTOOLSET_GUIDE_6_B), GetString(SI_FURYSDPSTOOLSET_GUIDE_6_C) } },
    { title = GetString(SI_LIBFURY_COMMANDS_AND_KEYS), lines = { GetString(SI_FURYSDPSTOOLSET_GUIDE_7_A) } },
}

-- Saved settings of older versions: the switches of a box are the ticked lines of it now.
local function Upgrade(sv)
    local Roles = LibFury.Roles
    Roles.FieldsToLines(sv, "alerts",
        { alertFinisher = "finisher", alertOff = "off", alertUlt = "ult", alertDry = "dry", alertPotion = "potion" })
    Roles.FieldsToLines(sv, "live", { liveTime = "time", liveDps = "dps", liveBoss = "boss" })
    for _, rec in ipairs(sv.fights or {}) do rec.ended = rec.ended or rec.time end
    -- Parts of a fight that came later: each shows when the older part it belongs to does.
    local shows = sv.fightsLines
    for part, from in pairs(shows and { ["dps.kept"] = "dps.lines", ["dps.skills"] = "dps.fix", ["dps.replay"] = "dps.lines" } or {}) do
        if shows[part] == nil then shows[part] = shows[from] end
    end
end

-- Boxes, windows, moving, when a box shows, steps, Start here, slash command, settings page and load are
-- the same in Fury's Tank, Healer and DPS Toolset: LibFury.Roles.Toolset adds them to DT.
LibFury.Roles.Toolset(DT, {
    key = "dps", role = LFG_ROLE_DPS, short = "DPS Toolset",
    video = "https://youtube.com/live/m20mnkrKvmY",   -- the intro video in Start here
    slash = "/fdps", longSlash = "/furydps", saved = "FurysDPSToolset_SV", cards = "cards",
    only = "DpsOnly", test = SI_FURYSDPSTOOLSET_DPS_TEST, testTip = SI_FURYSDPSTOOLSET_DPS_TEST_TIP,
    fightsTip = SI_FURYSDPSTOOLSET_FIGHTS_TIP,
    steps = STEPS, upgrade = Upgrade,
    stepPicked = function() DT.RefreshPage() end,
    guide = { intro = GetString(SI_FURYSDPSTOOLSET_GUIDE_INTRO), sections = DT.START_SECTIONS },
    alpha = { text = GetString(SI_FURYSDPSTOOLSET_ALPHA_TEXT), url = "https://www.esoui.com/downloads/info5271.html#comments" },
    help = { SI_FURYSDPSTOOLSET_HELP_TEST, SI_FURYSDPSTOOLSET_HELP_SKILLS },
    commands = {
        skills = function() DT.Skills.Print(DT.Msg) end,
    },
    -- The "Before the pull" tile in Fury's Command Center (an optional addon), shared with the other role
    -- toolsets through LibFury.
    activated = function()
        if FurysCommandCenter then LibFury.Ready:Tile(FurysCommandCenter, DT.Theme.MENU_NAME) end
    end,
})
