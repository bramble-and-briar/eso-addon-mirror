-- Fury's Healer Toolset - Fight summary (/fheal fight)
-- Your last fights (up to 10, boss fights only unless you pick all), one at a time:
--   your casting   casts per minute, early recasts, healing done and per second, overheal
--   deaths         for each death the last 5 seconds: the player's health and your heals on
--                  them, when your last heal landed, and whether they were in your heal range.
--                  The game tells addons only the hits on you, so other players' hits aren't in it.
--   kept up        what you kept up, as a share of the fight
--   synergies      the synergies you cast (the game doesn't tell addons who took them)
--   overheal       the overheal trackers you turned on
--   resources      your lowest magicka and stamina, and time spent dry

local HT = FurysHealerToolset

local NAME = "FurysHealerToolset_Summary"
local win, shown = nil, 1

local function Clock(ms)
    local s = math.floor(math.max(ms, 0) / 1000)
    return string.format("%d:%02d", math.floor(s / 60), s % 60)
end

local function Seconds(ms)
    return string.format(GetString(FURYSHEALERTOOLSET_SECONDS_SHORT), tostring(zo_round(ms / 100) / 10))
end

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

local KIND = {
    hot = FURYSHEALERTOOLSET_KIND_HOT, buff = FURYSHEALERTOOLSET_KIND_BUFF, debuff = FURYSHEALERTOOLSET_KIND_DEBUFF,
    synergy = FURYSHEALERTOOLSET_KIND_SYNERGY, set = FURYSHEALERTOOLSET_KIND_SET,
}

local Fill

local function Build()
    local T = HT.Theme
    win = HT.NewWindow(NAME, 640, 720, GetString(FURYSHEALERTOOLSET_FIGHT_SUMMARY), 60)
    win.prev = T.Button(NAME .. "Prev", win, GetString(FURYSHEALERTOOLSET_OLDER), function() shown = shown + 1; Fill() end,
        GetString(FURYSHEALERTOOLSET_OLDER_TIP))
    win.prev:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
    win.next = T.Button(NAME .. "Next", win, GetString(FURYSHEALERTOOLSET_NEWER), function() shown = shown - 1; Fill() end,
        GetString(FURYSHEALERTOOLSET_NEWER_TIP))
    win.next:SetAnchor(LEFT, win.prev, RIGHT, 10, 0)
    win.count = HT.Label(NAME .. "Count", win, 16, T.SUB, TEXT_ALIGN_RIGHT)
    win.count:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -24, -20)
end

Fill = function()
    local fights = HT.SV().fights
    shown = zo_clamp(shown, 1, math.max(#fights, 1))
    local L = HT.Lines(win)
    local f = fights[shown]
    win.prev:SetEnabled(shown < #fights)
    win.next:SetEnabled(shown > 1)
    win.count:SetText(#fights > 0 and string.format(GetString(FURYSHEALERTOOLSET_FIGHT_N_OF), shown, #fights) or "")
    if not f then
        L.Add(HT.SV().summaryOn and GetString(FURYSHEALERTOOLSET_NO_FIGHTS_YET) or GetString(FURYSHEALERTOOLSET_SUMMARY_OFF), "sub")
        L.Done()
        return
    end
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_FIGHT_HEAD), f.boss or f.zone, Clock(f.ms), HT.Theme.DateTime(f.time)), "sub")

    L.Add(GetString(FURYSHEALERTOOLSET_YOUR_CASTING), "title")
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_CPM_LINE), zo_round(f.cpm)))
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_EARLY_LINE), f.early))
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_HEALING_LINE), HT.Theme.Short(f.healing), HT.Theme.Short(f.hps)))
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_OVERHEAL_LINE), Pct(f.overPct)))

    L.Add(string.format(GetString(FURYSHEALERTOOLSET_DEATHS_N), #f.deaths), "title")
    for _, d in ipairs(f.deaths) do
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_DIED_AT), d.who, Clock(d.at)), "bad", 10)
        if not d.inRange then L.Add(GetString(FURYSHEALERTOOLSET_WAS_OUT_OF_RANGE), "warn") end
        for _, line in ipairs(d.lines) do
            if line.heal then
                L.Add(string.format(GetString(FURYSHEALERTOOLSET_REVIEW_HEAL), Seconds(line.t), HT.Theme.Num(line.heal)), "good")
            else
                L.Add(string.format(GetString(FURYSHEALERTOOLSET_REVIEW_HEALTH), Seconds(line.t), Pct(line.hp)), "sub")
            end
        end
        if d.healAgo then
            L.Add(string.format(GetString(FURYSHEALERTOOLSET_LAST_HEAL_AGO), Seconds(d.healAgo)))
        else
            L.Add(GetString(FURYSHEALERTOOLSET_NO_HEAL_ON_THEM))
        end
    end

    L.Add(GetString(FURYSHEALERTOOLSET_WHAT_YOU_KEPT_UP), "title")
    if #f.rows == 0 then L.Add(GetString(FURYSHEALERTOOLSET_NOTHING_FOUND_ON_BARS), "sub") end
    for _, r in ipairs(f.rows) do
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_ROW_LINE), r.name, GetString(KIND[r.kind]), Pct(r.pct)),
            r.pct >= 0.8 and "good" or (r.pct < 0.5 and "warn" or nil))
    end

    L.Add(GetString(FURYSHEALERTOOLSET_SYNERGIES_YOU_GAVE), "title")
    if #f.syn == 0 then L.Add(GetString(FURYSHEALERTOOLSET_NO_SYNERGIES), "sub") end
    for _, s in ipairs(f.syn) do
        L.Add(string.format(GetString(FURYSHEALERTOOLSET_SYN_LINE), s.name, s.casts))
    end
    if #f.syn > 0 then L.Add(GetString(FURYSHEALERTOOLSET_SYN_WHO_NOTE), "sub") end

    local sv = HT.SV()
    if sv.ohVerve or sv.ohCure or sv.ohMaelstrom or sv.ohOverflow then
        L.Add(GetString(FURYSHEALERTOOLSET_KEEP_OVERHEAL), "title")
        if sv.ohVerve then L.Add(string.format(GetString(FURYSHEALERTOOLSET_OH_VERVE_LINE), f.crux)) end
        if sv.ohCure then L.Add(string.format(GetString(FURYSHEALERTOOLSET_OH_CURE_LINE), f.cure)) end
        if sv.ohMaelstrom then L.Add(string.format(GetString(FURYSHEALERTOOLSET_OH_MAEL_LINE), f.mael)) end
        if sv.ohOverflow then L.Add(string.format(GetString(FURYSHEALERTOOLSET_OH_FLOW_LINE), f.flow)) end
    end

    L.Add(GetString(FURYSHEALERTOOLSET_RESOURCES), "title")
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_LOWEST_LINE), Pct(f.lowMag), Pct(f.lowStam)))
    L.Add(string.format(GetString(FURYSHEALERTOOLSET_DRY_LINE), Seconds(f.dryMs)))
    L.Done()
end

function HT.ShowSummary(index)
    if not win then Build() end
    shown = index or 1
    Fill()
    HT.ShowWindow(win)
end

HT.Fight.OnEnd(function(record)
    local sv = HT.SV()
    if record.kept and sv.summaryOpen and not HT.Test.Running() then HT.ShowSummary(1) end
    if win and not win:IsHidden() then Fill() end
end)
