-- Fury's Healer Toolset - the healer page (/fheal, the Command Center icon), the main window, like
-- Tank Toolset's tank page. Start here, the settings gear and the Healer test sit in the title bar.
-- The page shows, and refreshes once a second while it is open:
--   you          your group role and the step you picked in Start here
--   your stats   max magicka and stamina, their recovery, spell damage, healing done
--   you give     what your bars and gear give right now (heals over time, buffs, debuffs,
--                synergies, set effects), read the same way the boxes and the test read them
--   parts        which parts are on
--   last fight   the head of your last kept fight; the fight summary has the rest
--   test         your last Healer Qualification Card
-- Buttons at the bottom: Fight summary, My cards, Move my boxes.

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Page"
local TICK = 1000
local win
local looping = false

local KIND = {
    hot = FURYSHEALERTOOLSET_KIND_HOT, buff = FURYSHEALERTOOLSET_KIND_BUFF, debuff = FURYSHEALERTOOLSET_KIND_DEBUFF,
    synergy = FURYSHEALERTOOLSET_KIND_SYNERGY, set = FURYSHEALERTOOLSET_KIND_SET,
}

local STATS = {
    STAT_MAGICKA_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_SPELL_POWER, STAT_HEALING_DONE,
    STAT_STAMINA_MAX, STAT_STAMINA_REGEN_COMBAT,
}

local function Clock(ms)
    local s = math.floor(math.max(ms or 0, 0) / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

local function RoleName()
    local role = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    if not role or role == LFG_ROLE_INVALID then return "-" end
    return GetString("SI_LFGROLE", role)
end

local function Fill()
    local T = HT.Theme
    local sv = HT.SV()
    local L = HT.Lines(win)
    local line = GetString(FURYSHEALERTOOLSET_PAGE_LINE)

    -- You
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_YOU), "title")
    L.Add(string.format(line, GetString(FURYSHEALERTOOLSET_PAGE_ROLE), RoleName()))
    local stepName
    for _, step in ipairs(HT.STEPS) do
        if step.key == sv.step then stepName = step.name end
    end
    if stepName then
        L.Add(string.format(line, GetString(FURYSHEALERTOOLSET_WHERE_ARE_YOU), stepName))
    else
        L.Add(GetString(FURYSHEALERTOOLSET_PAGE_NO_STEP), "sub")
    end

    -- Your stats
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_STATS), "title")
    for _, stat in ipairs(STATS) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        if stat == STAT_HEALING_DONE then
            -- The plain stat reads 0; the character sheet's Healing Done is an advanced stat (a percent).
            local _, _, percent = GetAdvancedStatValue(ADVANCED_STAT_DISPLAY_TYPE_HEALING_DONE)
            L.Add(string.format(line, name, zo_strformat(SI_STAT_VALUE_PERCENT, percent)))
        else
            L.Add(string.format(line, name, T.Num(GetPlayerStat(stat))))
        end
    end

    -- What you give
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_GIVES), "title")
    local _, current = HT.Fight.Current()
    local sk = current or HT.Skills.Scan()
    if #sk.rows == 0 then L.Add(GetString(FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    for _, row in ipairs(sk.rows) do
        L.Add(string.format(line, row.name, GetString(KIND[row.kind])))
    end

    -- Parts
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_PARTS), "title")
    local parts = {
        { sv.alertsOn, FURYSHEALERTOOLSET_ALERTS }, { sv.keepOn, FURYSHEALERTOOLSET_KEEP_TITLE },
        { sv.gridOn, FURYSHEALERTOOLSET_GRID_TITLE }, { sv.resOn, FURYSHEALERTOOLSET_HORN },
        { sv.summaryOn, FURYSHEALERTOOLSET_FIGHT_SUMMARY },
    }
    for _, part in ipairs(parts) do
        L.Add(string.format(line, GetString(part[2]), GetString(part[1] and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)),
            part[1] and "good" or "sub")
    end

    -- Last fight
    L.Add(GetString(FURYSHEALERTOOLSET_PAGE_LAST_FIGHT), "title")
    local f = sv.fights[1]
    if f then
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_FIGHT_HEAD), f.boss or f.zone, Clock(f.ms), T.DateTime(f.time)), "sub")
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_HEALING_LINE), T.Short(f.healing), T.Short(f.hps)))
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), #f.deaths > 0 and "bad" or nil)
    else
        L.Add(sv.summaryOn and GetString(FURYSHEALERTOOLSET_NO_FIGHTS_YET) or GetString(FURYSHEALERTOOLSET_SUMMARY_OFF), "sub")
    end

    -- Healer test
    L.Add(GetString(FURYSHEALERTOOLSET_HEALER_TEST), "title")
    local card = sv.cards and sv.cards[1]
    if card then
        local tiers = { GetString(FURYSHEALERTOOLSET_BASIC), GetString(FURYSHEALERTOOLSET_ADVANCED), GetString(FURYSHEALERTOOLSET_EXPERT) }
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_CARD_LEVEL), tiers[card.tier] or "", card.number or 0), "good")
        L.Add(T.DateTime(card.time), "sub")
    else
        L.Add(GetString(FURYSHEALERTOOLSET_PAGE_NO_CARD), "sub")
    end
    L.Done()
end

local function StopLoop()
    if looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

local function StartLoop()
    if not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Fill)
    end
end

local function Button(suffix, text, tip, onClick)
    local button = HT.Theme.Button(NAME .. suffix, win, text, onClick, tip)
    button:SetDimensions(150, 30)
    return button
end

local function Build()
    local T = HT.Theme
    win = HT.NewWindow(NAME, 780, 760, HT.title, 64)
    local title = win:GetNamedChild("Title")
    T.SetTitle(win, HT.title, HT.version)
    local close = win:GetNamedChild("Close")
    local start = T.StartButton(win, function() HT.ShowWalkthrough() end, GetString(FURYSHEALERTOOLSET_START_HERE_TIP), title)
    local gear = T.Gear(win, close, HT.OpenSettings, GetString(FURYSHEALERTOOLSET_SETTINGS_TIP))
    local test = T.Button(NAME .. "Test", win, GetString(FURYSHEALERTOOLSET_HEALER_TEST), function() HT.Test.ShowTest() end,
        GetString(FURYSHEALERTOOLSET_HEALER_TEST_TIP))
    test:SetDimensions(120, 28)
    test:SetAnchor(RIGHT, gear, LEFT, -8, 0)
    T.TitleIcons(win, test, start)

    local summary = Button("Summary", GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY_TIP),
        function() HT.ShowSummary() end)
    summary:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    local cards = Button("Cards", GetString(FURYSHEALERTOOLSET_MY_CARDS), GetString(FURYSHEALERTOOLSET_MY_CARDS_TIP),
        function() HT.Test.ShowLastCard() end)
    cards:SetAnchor(LEFT, summary, RIGHT, 10, 0)
    local move = Button("Move", GetString(FURYSHEALERTOOLSET_MOVE_BOXES), GetString(FURYSHEALERTOOLSET_MOVE_BOXES_TIP),
        function() HT.Theme.StartMoving() end)
    move:SetAnchor(LEFT, cards, RIGHT, 10, 0)

    win:SetHandler("OnEffectivelyShown", function() Fill(); StartLoop() end)
    win:SetHandler("OnEffectivelyHidden", StopLoop)
end

function HT.ShowPage()
    if not win then Build() end
    HT.ShowWindow(win)
end
