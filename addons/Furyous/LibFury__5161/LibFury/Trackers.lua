-- Your trackers: effects a player picks, from the effects the game showed in the last fight: on you, on the
-- group, or on the enemy (the boss, else your target). One piece for Fury's Tank, Healer and DPS Toolset:
-- the box, the Trackers tab and what is read in a fight. Roles.Trackers(A, o) makes A.Trk.

local L = LibFury
L.trackerInner = {}   -- what Trackers.lua and TrackersTab.lua share
local I = L.trackerInner
local Roles = L.Roles

local TICK = 250
local MAX = 12
local ROW_H, WIDTH, PAD, TITLE_H = 20, 330, 6, 22
local ICON, NAME_W, BAR_W = 18, 120, 120
local SOON = 3                   -- seconds: gold under this
local TRIG_SOON = 2              -- the same for a trigger skill
-- The narrow column: icon, value, trigger icon, trigger seconds.
local SLIM_VALUE_W, SLIM_TRIG_W = 46, 34
local SLIM_TRIG_X = PAD + ICON + 4 + SLIM_VALUE_W + 4
local SLIM_W, SLIM_TRIG_BOX_W = PAD + ICON + 4 + SLIM_VALUE_W + PAD, SLIM_TRIG_X + ICON + 4 + SLIM_TRIG_W + PAD
-- A full row is the effect's own: icon, name, bar, seconds. A trigger adds its icon and seconds after them,
-- in a box that much wider.
local VALUE_W = 50
local VALUE_X = WIDTH - PAD - VALUE_W
local TRIG_X = WIDTH
local TRIG_BOX_W = TRIG_X + ICON + 4 + SLIM_TRIG_W + PAD

local SIDES = { "self", "group", "enemy" }
local SIDE_TEXT = {
    self = SI_LIBFURY_TRK_SIDE_SELF, group = SI_LIBFURY_TRK_SIDE_GROUP,
    enemy = SI_LIBFURY_TRK_SIDE_ENEMY,
}

local function SideName(side) return GetString(SIDE_TEXT[side] or SIDE_TEXT.self) end

-- What was seen in the fight, noted once for all toolsets whose trackers are on: every effect, for the list
-- on the Trackers tab, and how long each tracker was up.
local NAME = "LibFury_Trackers"
local SEEN_MS = 600
local SEEN_MAX = 80
local MIN_KEEP_MS = 20000        -- a shorter fight never replaces a longer one's list
local MIN_FIGHT_MS = 3000
local FROM_OTHERS, FROM_BOTH = 2, 3

local Seen = { users = {} }      -- users: toolset key -> its A.Trk
local w                          -- the fight being noted, or the last one

local function Note(side, tag, at)
    local seen = w.seen[side]
    for _, e in ipairs(L.Fight.Buffs(tag)) do
        local s = seen[e.name]
        if not s then
            s = { n = 0, gap = 0, last = 0, icon = e.icon }
            seen[e.name] = s
        end
        if e.byMe then s.mine = true else s.other = true end
        if s.stamp ~= w.stamp then
            s.stamp, s.n, s.gap, s.last = w.stamp, s.n + 1, math.max(s.gap, at - s.last), at
        end
    end
end

local function NoteGroup(at)
    if not IsUnitGrouped("player") then return end
    local any = false
    for _, tag in ipairs(L.Fight.GroupTags()) do
        if not AreUnitsEqual(tag, "player") and IsUnitInGroupSupportRange(tag) then
            any = true
            Note("group", tag, at)
        end
    end
    if any then w.n.group = w.n.group + 1 end
end

local function Sample()
    local at = GetFrameTimeMilliseconds() - w.start
    w.stamp = w.stamp + 1
    Note("self", "player", at)
    w.n.self = w.n.self + 1
    NoteGroup(at)
    local target = L.Fight.Target()
    if target then
        Note("enemy", target, at)
        w.n.enemy = w.n.enemy + 1
    end
    w.boss = w.boss or L.Fight.BossName()
    for key, TR in pairs(w.active) do TR.Count(w.up[key]) end
end

-- The effects of one side, most time up first.
local function Effects(side, ms)
    local out, samples = {}, w.n[side]
    for name, s in pairs(w.seen[side]) do
        if name ~= "" then
            out[#out + 1] = { name = name, icon = s.icon, pct = samples > 0 and math.min(1, s.n / samples) or 0,
                gap = math.max(s.gap, ms - s.last), from = s.mine and s.other and FROM_BOTH or s.mine and 1 or FROM_OTHERS }
        end
    end
    table.sort(out, function(a, c)
        if a.pct ~= c.pct then return a.pct > c.pct end
        return a.name < c.name
    end)
    while #out > SEEN_MAX do table.remove(out) end
    return out
end

local function Keep(ms)
    local old = L.sv.trkSeen
    if ms < MIN_FIGHT_MS or old and ms < MIN_KEEP_MS and (old.ms or 0) >= MIN_KEEP_MS then return end
    local keep = { label = w.boss or w.zone, ms = ms, time = w.time }
    for _, side in ipairs(SIDES) do keep[side] = Effects(side, ms) end
    L.sv.trkSeen = keep
    for _, TR in pairs(Seen.users) do TR.Changed() end
end

local Loop = L.Fight.Every(SEEN_MS, Sample)

local function OnFight(what, start, leftAt)
    if what == "end" then
        Loop(false)
        if w and next(w.active) then Keep(leftAt - start) end
        return
    end
    w = { start = start, time = os.time(), zone = zo_strformat("<<1>>", GetUnitZone("player")), stamp = 0,
        seen = { self = {}, group = {}, enemy = {} }, n = { self = 0, group = 0, enemy = 0 }, up = {}, active = {} }
    -- Only a toolset that runs in the role you play notes anything.
    for key, TR in pairs(Seen.users) do
        if TR.Runs() then w.active[key], w.up[key] = TR, {} end
    end
    Loop(next(w.active) ~= nil)
end

-- Listens only while the trackers of a toolset are on.
function Seen.Use(key, TR)
    if Seen.users[key] == TR then return end
    Seen.users[key] = TR
    if w and w.active[key] then w.active[key] = TR end
    if next(Seen.users) then
        L.Fight.On(NAME, "fight", OnFight)
        L.Fight.On(NAME, "fightBreak", function(out) Loop(not out and w ~= nil and next(w.active) ~= nil) end)
    else
        L.Fight.Off(NAME, "fight")
        L.Fight.Off(NAME, "fightBreak")
        Loop(false)
        w = nil
    end
end

-- How long each tracker of a toolset was up in the fight, for its Fights tab.
local function AddWatch(A, TR, o)
    -- One look in a fight: up = { [tracker] = { n = looks, up = looks it was up } }.
    function TR.Count(up)
        for _, t in ipairs(TR.List()) do
            local is, share = TR.Read(t)
            if is ~= nil then
                local key = TR.Key(t.side, t.name)
                local c = up[key] or { n = 0, up = 0 }
                up[key] = c
                c.n = c.n + 1
                if is then c.up = c.up + (t.side == "group" and share or 1) end
            end
        end
    end
    function TR.Changed() A.RefreshPage("trackers") end
    function TR.Runs() return A.RoleOk("trk" .. o.only) end

    -- For the record of a fight: { name, side, pct, read }, or nil without trackers.
    function TR.Report()
        local up = w and w.up[o.key]
        if not up or not A.SV().trkOn then return nil end
        local out = {}
        for i, t in ipairs(TR.List()) do
            local c = up[TR.Key(t.side, t.name)]
            out[i] = { name = t.name, side = t.side, pct = c and c.up / c.n or 0, read = c ~= nil }
        end
        return #out > 0 and out or nil
    end

    -- Those numbers as lines: Add(text, kind).
    function TR.AddReport(trk, Add)
        if not trk then return end
        Add(GetString(SI_LIBFURY_TRK_TITLE), "title")
        for _, t in ipairs(trk) do
            Add(string.format(GetString(SI_LIBFURY_TRK_REPORT_LINE), t.name, SideName(t.side),
                t.read and zo_round(t.pct * 100) .. "%" or "-"))
        end
        Add(GetString(SI_LIBFURY_TRK_REPORT_NOTE), "sub")
    end

    A.OnRefresh(function() Seen.Use(o.key, A.SV().trkOn and TR or nil) end)
end

-- Reading a tracker and its trigger.
local function AddReading(A, TR)
    local function List() return A.SV().trackers end
    TR.List = List
    function TR.Key(side, name) return side .. ":" .. name end

    function TR.Find(side, name)
        for i, t in ipairs(List()) do
            if t.side == side and t.name == name then return i end
        end
    end

    -- Reading one tracker now. Returns up (true, false, or nil when there is no enemy to read), the
    -- share (time left of its whole time; for the group, the share of members in range who have it),
    -- and: self/enemy -> seconds left (0 = no end time); group -> members with it, members in range.
    local function Match(list, t)
        for _, e in ipairs(list) do
            if e.name == t.name and (not t.mine or e.byMe) then return e end
        end
    end

    function TR.Read(t)
        if t.side == "group" then
            local have, total = 0, 0
            for _, tag in ipairs(L.Fight.GroupTags()) do
                local near = not IsUnitDead(tag) and (tag == "player" or AreUnitsEqual(tag, "player") or IsUnitInGroupSupportRange(tag))
                if near then total = total + 1 end
                if near and Match(L.Fight.Buffs(tag), t) then have = have + 1 end
            end
            if total == 0 then return nil end
            return have > 0, have / total, have, total
        end
        local tag = "player"
        if t.side == "enemy" then tag = L.Fight.Target() end
        if not tag then return nil end
        local e = Match(L.Fight.Buffs(tag), t)
        if not e then return false, 0, 0 end
        local ending = e.ending or 0
        if ending <= 0 then return true, 1, 0, nil, e.stacks end
        local left = math.max(0, ending - GetGameTimeSeconds())
        local whole = ending - (e.started or ending)
        return true, whole > 0 and left / whole or 1, left, nil, e.stacks
    end

end

-- Reading the triggers of a tracker.
local function AddTriggerReading(A, TR)
    local List = TR.List

    -- Triggers: the skills on both of your bars by name, each with the seconds and the whole time the game
    -- shows for it on the bar (0 = run out). A skill on both bars counts with its longer time.
    local skillNames = {}            -- ability id -> name
    local function SkillName(id)
        local name = skillNames[id]
        if not name then
            name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
            skillNames[id] = name
        end
        return name
    end

    local function AddSkill(skills, id, slot, bar)
        local name = SkillName(id)
        local left = GetActionSlotEffectTimeRemaining(slot, bar) / 1000
        if skills[name] and left <= skills[name].left then return end
        skills[name] = { id = id, left = left, whole = GetActionSlotEffectDuration(slot, bar) / 1000 }
    end

    function TR.BarSkills()
        local skills = {}
        L.Loadout.EachSkill(function(id, slot, bar) AddSkill(skills, id, slot, bar) end)
        return skills
    end

    function TR.AnyTrigger()
        for _, t in ipairs(List()) do
            if t.trig then return true end
        end
        return false
    end

    -- An effect of yours as a trigger (Chilled for a passive that chilling an enemy sets off). The same
    -- shape as a skill, with lasting = true for one with no end time; nil with no enemy to read.
    local function EffectNow(side, name)
        local up, share, left = TR.Read({ side = side, name = name, mine = true })
        if up == nil then return nil end
        if not up then return { left = 0, whole = 0 } end
        if left <= 0 then return { left = 0, whole = 0, lasting = true } end
        return { left = left, whole = left / share }
    end

    local function OneNow(trig, side, skills)
        if side then return EffectNow(side, trig) end
        return skills[trig]
    end

    -- Nothing to read < run out < seconds left < no end time.
    local function Rank(state)
        if not state then return -2 end
        if state.lasting then return math.huge end
        return state.left > 0 and state.left or -1
    end

    -- The trigger to show and its icon: of a tracker's triggers (the first one and t.more), the one that
    -- keeps the effect up longest.
    function TR.TriggerNow(t, skills)
        local best, icon = OneNow(t.trig, t.trigSide, skills), t.trigIcon
        for _, m in ipairs(t.more or {}) do
            local state = OneNow(m.trig, m.side, skills)
            if Rank(state) > Rank(best) then best, icon = state, m.icon end
        end
        return best, icon
    end
end

-- The rows of the box: making, placing and hiding them.
local function AddBoxRows(A, NAME, rows, P)
    local function Build()
        local T = A.Theme
        P.b = A.MakeBox(NAME, "trk")
        P.title = A.Label(NAME .. "Title", P.b.box, 16, T.BLUE)
        P.title:SetAnchor(TOPLEFT, P.b.box, TOPLEFT, PAD, PAD - 3)
        P.title:SetText(GetString(SI_LIBFURY_TRK_TITLE))
        P.body = WINDOW_MANAGER:CreateControl(NAME .. "Body", P.b.box, CT_CONTROL)
        for i = 1, MAX + 1 do
            local y = PAD + (i - 1) * ROW_H
            local row = {}
            row.icon = WINDOW_MANAGER:CreateControl(NAME .. "Icon" .. i, P.b.box, CT_TEXTURE)
            row.icon:SetDimensions(ICON, ICON)
            row.icon:SetAnchor(TOPLEFT, P.body, TOPLEFT, PAD, y + 1)
            row.name = A.Label(NAME .. "Name" .. i, P.b.box, 15, T.TEXT)
            row.name:SetAnchor(TOPLEFT, P.body, TOPLEFT, PAD + ICON + 6, y)
            row.name:SetDimensions(NAME_W, ROW_H)
            row.name:SetMaxLineCount(1)
            row.bar = A.Bar(NAME .. "Bar" .. i, P.b.box, BAR_W, 10)
            row.bar.back:SetAnchor(TOPLEFT, P.body, TOPLEFT, PAD + ICON + 12 + NAME_W, y + 6)
            row.value = A.Label(NAME .. "Value" .. i, P.b.box, 15, T.SUB, TEXT_ALIGN_RIGHT)
            row.value:SetAnchor(TOPLEFT, P.body, TOPLEFT, VALUE_X, y)
            row.value:SetDimensions(VALUE_W, ROW_H)
            row.trigIcon = WINDOW_MANAGER:CreateControl(NAME .. "TrigIcon" .. i, P.b.box, CT_TEXTURE)
            row.trigIcon:SetDimensions(ICON, ICON)
            row.trigValue = A.Label(NAME .. "TrigValue" .. i, P.b.box, 15, T.SUB)
            row.trigValue:SetDimensions(SLIM_TRIG_W, ROW_H)
            row.y, row.look = y, "plain"
            rows[i] = row
        end
        return P.b
    end

    -- Puts a row's parts in place for its look: "plain" (no trigger), "trigger" or "narrow".
    local function Place(row, look)
        if row.look == look then return end
        row.look = look
        local slim = look == "narrow"
        row.value:ClearAnchors()
        row.value:SetAnchor(TOPLEFT, P.body, TOPLEFT, slim and PAD + ICON + 4 or VALUE_X, row.y)
        row.value:SetDimensions(slim and SLIM_VALUE_W or VALUE_W, ROW_H)
        if look == "plain" then return end
        local x = slim and SLIM_TRIG_X or TRIG_X
        row.trigIcon:ClearAnchors()
        row.trigIcon:SetAnchor(TOPLEFT, P.body, TOPLEFT, x, row.y + 1)
        row.trigValue:ClearAnchors()
        row.trigValue:SetAnchor(TOPLEFT, P.body, TOPLEFT, x + ICON + 4, row.y)
    end

    local function HideTrigger(row)
        row.trigIcon:SetHidden(true)
        row.trigValue:SetHidden(true)
    end

    local function HideRow(row)
        row.icon:SetHidden(true)
        row.name:SetHidden(true)
        row.bar.SetHidden(true)
        row.value:SetHidden(true)
        HideTrigger(row)
    end

    P.Build, P.Place, P.HideTrigger, P.HideRow = Build, Place, HideTrigger, HideRow
end

-- What a row says.
local function AddBoxDrawing(A, TR, rows, P)
    local Place, HideTrigger = P.Place, P.HideTrigger

    -- The trigger's part of a row: seconds left, gold when nearly out, "+" no end time, "x" run
    -- out, "-" not on your bars or no enemy to read.
    local function SetTrigger(row, icon, skill)
        local T = A.Theme
        local left = skill and skill.left or 0
        local color, text = T.GOOD, "-"
        if not skill then
            color = T.SUB
        elseif skill.lasting then
            text = "+"
        elseif left <= 0 then
            color, text = T.BAD, "x"
        else
            if left < TRIG_SOON then color = T.WARN end
            text = string.format(GetString(SI_LIBFURY_SECONDS_SHORT), tostring(math.ceil(left)))
        end
        row.trigIcon:SetHidden(false)
        row.trigIcon:SetTexture(icon)
        row.trigValue:SetHidden(false)
        row.trigValue:SetText(text)
        T.Paint(row.trigValue, color)
    end

    local function SetRow(i, icon, name, nameColor, share, barColor, value, valueColor, wide)
        local T = A.Theme
        local row = rows[i]
        row.icon:SetHidden(icon == nil)
        if icon then row.icon:SetTexture(icon) end
        row.name:SetHidden(false)
        row.name:SetText(name)
        row.name:SetDimensions(wide and (WIDTH - PAD * 2 - ICON - 6) or NAME_W, wide and ROW_H * 2 or ROW_H)
        row.name:SetMaxLineCount(wide and 2 or 1)
        T.Paint(row.name, nameColor or T.TEXT)
        row.bar.SetHidden(share == nil)
        if share then row.bar.Set(share, barColor) end
        row.value:SetHidden(value == nil)
        row.value:SetText(value or "")
        T.Paint(row.value, valueColor or T.SUB)
    end

    -- One tracker's row: "-" not read, "x" down, the group share, "+" up with no clock, or the seconds left.
    local function DrawRow(n, t, up, share, a, total)
        local T = A.Theme
        if up == nil then
            SetRow(n, t.icon, t.name, T.SUB, nil, nil, "-", T.SUB)
        elseif not up then
            SetRow(n, t.icon, t.name, T.BAD, nil, nil, "x", T.BAD)
        elseif t.side == "group" then
            SetRow(n, t.icon, t.name, nil, share, share >= 1 and T.GOOD or T.WARN, a .. "/" .. total, share >= 1 and T.GOOD or T.WARN)
        elseif a <= 0 then
            SetRow(n, t.icon, t.name, nil, 1, T.GOOD, "+", T.GOOD)
        else
            local soon = a < SOON
            SetRow(n, t.icon, t.name, nil, share, soon and T.WARN or T.GOOD,
                string.format(GetString(SI_LIBFURY_SECONDS_SHORT), tostring(math.ceil(a))), soon and T.WARN or T.GOOD)
        end
    end

    -- Fits a drawn row to the box's look and adds its trigger.
    local function FinishRow(row, t, skills, narrow, stacks)
        if (stacks or 0) > 1 then
            row.name:SetText(string.format(GetString(SI_LIBFURY_TRK_STACKS), t.name, stacks))
        end
        Place(row, (narrow and "narrow") or (t.trig and "trigger") or "plain")
        if narrow then row.name:SetHidden(true) end
        if narrow then row.bar.SetHidden(true) end
        if not t.trig then return HideTrigger(row) end
        local state, icon = TR.TriggerNow(t, skills)
        SetTrigger(row, icon, state)
    end

    P.SetRow, P.DrawRow, P.FinishRow = SetRow, DrawRow, FinishRow
end

-- The box on the game screen.
local function AddBox(A, TR, o)
    local P = {}
    local NAME = A.name .. "_Trackers"
    local Sound = o.trkSound or function(t) Roles.Pieces.Play(t.soundKey) end
    local titled
    local rows = {}
    local wasUp = {}
    AddBoxRows(A, NAME, rows, P)
    AddBoxDrawing(A, TR, rows, P)

    -- The narrow look has no room for the title.
    local function Titled(on)
        if titled == on then return end
        titled = on
        P.title:SetHidden(not on)
        P.body:ClearAnchors()
        P.body:SetAnchor(TOPLEFT, P.b.box, TOPLEFT, 0, on and TITLE_H or 0)
        P.body:SetAnchor(BOTTOMRIGHT, P.b.box, BOTTOMRIGHT, 0, 0)
    end

    local function Update()
        local T = A.Theme
        local sv = A.SV()
        -- A box that cannot show does no reading and no drawing. What was up is forgotten, so no drop
        -- sound plays when the box comes back.
        if not A.BoxShows("trk") then
            if next(wasUp) then wasUp = {} end
            P.b.Show(false)
            return
        end
        local fighting = IsUnitInCombat("player")
        local anyTrigger = TR.AnyTrigger()
        local skills = anyTrigger and TR.BarSkills() or nil
        local narrow = sv.trkLook == "narrow"
        local width = anyTrigger and TRIG_BOX_W or WIDTH
        if narrow then width = anyTrigger and SLIM_TRIG_BOX_W or SLIM_W end
        local n = 0
        for _, t in ipairs(TR.List()) do
            if n >= MAX then break end
            if not t.combat or fighting then
                local key = TR.Key(t.side, t.name)
                local up, share, a, total, stacks = TR.Read(t)
                -- Sound when it drops: only in a fight, once per drop.
                if t.sound and fighting and wasUp[key] and up == false then Sound(t) end
                wasUp[key] = up == true
                if not (t.missing and up ~= false) then
                    n = n + 1
                    P.DrawRow(n, t, up, share, a, total)
                    P.FinishRow(rows[n], t, skills, narrow, stacks)
                end
            end
        end
        local empty = #TR.List() == 0
        if empty then
            n, width = 1, WIDTH
            P.HideTrigger(rows[1])
            P.SetRow(1, nil, string.format(GetString(SI_LIBFURY_TRK_BOX_EMPTY), o.slash), T.SUB, nil, nil, nil, nil, true)
        end
        for i = n + 1, MAX + 1 do P.HideRow(rows[i]) end
        Titled(not narrow or empty)
        P.b.Size(width, PAD * 2 + (titled and TITLE_H or 0) + (empty and 2 or math.max(n, 1)) * ROW_H)   -- the empty line wraps
        P.b.Show(n > 0)
    end

    A.LiveBox("trk", TICK, P.Build, Update)
end

-- A.Trk, the trackers of a toolset. o.trkSound(), if it is there, is the sound of a tracker that drops.
-- trackers = { { side = "self"/"group"/"enemy", name, icon, missing, mine, sound, soundKey, combat, trig, trigIcon =
-- the trigger: a skill, or with trigSide an effect of yours, more = { { trig, icon, side } } = further triggers } }.
local function OpenTab(A) A.ShowPage("trackers") end

local trkBox = {
    key = "trk", title = SI_LIBFURY_TRK_TITLE, tip = SI_LIBFURY_TRK_TIP, first = { 610, 260 },
    defaults = { trackers = {}, trkLook = "rows" }, walk = { "trkLook" },
    Open = OpenTab, openName = SI_LIBFURY_TRK_PICK, openTip = SI_LIBFURY_SH_BOX_TRK,
}

function trkBox.Make(A, _, o)
    local TR = { MAX = MAX, SIDES = SIDES, SideName = SideName }
    A.Trk = TR
    AddReading(A, TR)
    AddTriggerReading(A, TR)
    AddBox(A, TR, o)
    I.AddTab(A, TR, o)
    AddWatch(A, TR, o)
end

function trkBox.Settings(A, off)
    return {
        shows = { { type = "button", name = GetString(SI_LIBFURY_TRK_PICK), width = "half",
            func = function() A.ShowPage("trackers") end,
            tooltip = string.format(GetString(SI_LIBFURY_TRK_PICK_TIP), A.about.slash) } },
        look = { A.Choice("trkLook", GetString(SI_LIBFURY_LAYOUT), GetString(SI_LIBFURY_TRK_LOOK_TIP),
            { GetString(SI_LIBFURY_TRK_LOOK_ROWS), GetString(SI_LIBFURY_TRK_LOOK_NARROW) }, { "rows", "narrow" }, off) },
    }
end

Roles.Pieces.Add(trkBox)

I.MAX, I.SIDES, I.SideName, I.FROM_OTHERS, I.FROM_BOTH = MAX, SIDES, SideName, FROM_OTHERS, FROM_BOTH
