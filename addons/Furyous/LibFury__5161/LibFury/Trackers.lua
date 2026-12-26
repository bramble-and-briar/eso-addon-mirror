-- Your trackers: effects a player picks, from the effects the game showed in the last fight: on you, on the
-- group, or on the enemy (the boss, else your target). One piece for Fury's Tank, Healer and DPS Toolset:
-- the box, the Trackers tab and what is read in a fight. Roles.Trackers(A, o) makes A.Trk.

local L = LibFury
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
-- A full row with a trigger: icon, name, value, trigger icon, trigger bar, trigger seconds.
local TRIG_NAME_W, TRIG_VALUE_W, TRIG_BAR_W = 108, 44, 62
local TRIG_X = PAD + ICON + 6 + TRIG_NAME_W + TRIG_VALUE_W + 6

local SIDES = { "self", "group", "enemy" }
local SIDE_TEXT = {
    self = SI_LIBFURY_TRK_SIDE_SELF, group = SI_LIBFURY_TRK_SIDE_GROUP,
    enemy = SI_LIBFURY_TRK_SIDE_ENEMY,
}
local function SideName(side) return GetString(SIDE_TEXT[side] or SIDE_TEXT.self) end

-- The Trackers tab: the options of a tracker, whose effects to list and the columns of that list.
local OPTIONS = {
    { key = "missing", text = SI_LIBFURY_TRK_MISSING, tip = SI_LIBFURY_TRK_MISSING_TIP },
    { key = "mine", text = SI_LIBFURY_TRK_MINE, tip = SI_LIBFURY_TRK_MINE_TIP },
    { key = "sound", text = SI_LIBFURY_TRK_SOUND, tip = SI_LIBFURY_TRK_SOUND_TIP },
    { key = "combat", text = SI_LIBFURY_W_ONLY_IN_COMBAT, tip = SI_LIBFURY_TRK_COMBAT_TIP },
}
-- From: 1 = you, 2 = others, 3 = both
local FROM_TEXT = { SI_LIBFURY_TRK_FROM_YOU, SI_LIBFURY_TRK_FROM_OTHERS, SI_LIBFURY_TRK_FROM_BOTH }
local COLS = {   -- header: sort key, text, x, width
    { key = "track", text = SI_LIBFURY_TRK_H_TRACK, x = 0, w = 60 },
    { key = "name", text = SI_LIBFURY_TRK_H_EFFECT, x = 64, w = 300 },
    { key = "from", text = SI_LIBFURY_TRK_H_FROM, x = 370, w = 150 },
    { key = "pct", text = SI_LIBFURY_TRK_H_UP, x = 524, w = 90 },
    { key = "gap", text = SI_LIBFURY_TRK_H_GAP, x = 618, w = 98 },
}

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
        if ending <= 0 then return true, 1, 0 end
        local left = math.max(0, ending - GetGameTimeSeconds())
        local whole = ending - (e.started or ending)
        return true, whole > 0 and left / whole or 1, left
    end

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
    local function EffectNow(t)
        local up, share, left = TR.Read({ side = t.trigSide, name = t.trig, mine = true })
        if up == nil then return nil end
        if not up then return { left = 0, whole = 0 } end
        if left <= 0 then return { left = 0, whole = 0, lasting = true } end
        return { left = left, whole = left / share }
    end

    function TR.TriggerNow(t, skills)
        if t.trigSide then return EffectNow(t) end
        return skills[t.trig]
    end
end

-- The box on the game screen.
local function AddBox(A, TR, o)
    local NAME = A.name .. "_Trackers"
    local Sound = o.trkSound or function() PlaySound(SOUNDS.DUEL_BOUNDARY_WARNING) end
    local b, title, body, titled
    local rows = {}
    local wasUp = {}

    local function Build()
        local T = A.Theme
        b = A.MakeBox(NAME, "trk")
        title = A.Label(NAME .. "Title", b.box, 16, T.BLUE)
        title:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, PAD - 3)
        title:SetText(GetString(SI_LIBFURY_TRK_TITLE))
        body = WINDOW_MANAGER:CreateControl(NAME .. "Body", b.box, CT_CONTROL)
        for i = 1, MAX + 1 do
            local y = PAD + (i - 1) * ROW_H
            local row = {}
            row.icon = WINDOW_MANAGER:CreateControl(NAME .. "Icon" .. i, b.box, CT_TEXTURE)
            row.icon:SetDimensions(ICON, ICON)
            row.icon:SetAnchor(TOPLEFT, body, TOPLEFT, PAD, y + 1)
            row.name = A.Label(NAME .. "Name" .. i, b.box, 15, T.TEXT)
            row.name:SetAnchor(TOPLEFT, body, TOPLEFT, PAD + ICON + 6, y)
            row.name:SetDimensions(NAME_W, ROW_H)
            row.name:SetMaxLineCount(1)
            row.bar = A.Bar(NAME .. "Bar" .. i, b.box, BAR_W, 10)
            row.bar.back:SetAnchor(TOPLEFT, body, TOPLEFT, PAD + ICON + 12 + NAME_W, y + 6)
            row.value = A.Label(NAME .. "Value" .. i, b.box, 15, T.SUB, TEXT_ALIGN_RIGHT)
            row.value:SetAnchor(TOPRIGHT, body, TOPRIGHT, -PAD, y)
            row.value:SetDimensions(50, ROW_H)
            row.trigIcon = WINDOW_MANAGER:CreateControl(NAME .. "TrigIcon" .. i, b.box, CT_TEXTURE)
            row.trigIcon:SetDimensions(ICON, ICON)
            row.trigBar = A.Bar(NAME .. "TrigBar" .. i, b.box, TRIG_BAR_W, 10)
            row.trigValue = A.Label(NAME .. "TrigValue" .. i, b.box, 15, T.SUB)
            row.trigValue:SetDimensions(SLIM_TRIG_W, ROW_H)
            row.y, row.look = y, "plain"
            rows[i] = row
        end
        return b
    end

    -- Puts a row's parts in place for its look: "plain" (no trigger), "trigger" or "narrow".
    local function Place(row, look)
        if row.look == look then return end
        row.look = look
        local slim = look == "narrow"
        row.value:ClearAnchors()
        if look == "plain" then
            row.value:SetAnchor(TOPRIGHT, body, TOPRIGHT, -PAD, row.y)
            row.value:SetDimensions(50, ROW_H)
            return
        end
        row.value:SetAnchor(TOPLEFT, body, TOPLEFT, slim and PAD + ICON + 4 or PAD + ICON + 6 + TRIG_NAME_W, row.y)
        row.value:SetDimensions(slim and SLIM_VALUE_W or TRIG_VALUE_W, ROW_H)
        local x = slim and SLIM_TRIG_X or TRIG_X
        row.trigIcon:ClearAnchors()
        row.trigIcon:SetAnchor(TOPLEFT, body, TOPLEFT, x, row.y + 1)
        row.trigBar.back:ClearAnchors()
        row.trigBar.back:SetAnchor(TOPLEFT, body, TOPLEFT, x + ICON + 6, row.y + 6)
        row.trigValue:ClearAnchors()
        row.trigValue:SetAnchor(TOPLEFT, body, TOPLEFT, x + ICON + (slim and 4 or 10 + TRIG_BAR_W), row.y)
    end

    local function HideTrigger(row)
        row.trigIcon:SetHidden(true)
        row.trigBar.SetHidden(true)
        row.trigValue:SetHidden(true)
    end

    local function HideRow(row)
        row.icon:SetHidden(true)
        row.name:SetHidden(true)
        row.bar.SetHidden(true)
        row.value:SetHidden(true)
        HideTrigger(row)
    end

    local function TriggerShare(skill)
        if not skill then return 0 end
        if skill.lasting then return 1 end
        return skill.left > 0 and skill.left / math.max(skill.whole, skill.left) or 0
    end

    -- The trigger's part of a row: seconds left, gold when nearly out, "+" no end time, "x" run
    -- out, "-" not on your bars or no enemy to read.
    local function SetTrigger(row, t, skill, narrow)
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
        row.trigIcon:SetTexture(t.trigIcon)
        row.trigBar.SetHidden(narrow)
        if not narrow then row.trigBar.Set(TriggerShare(skill), color) end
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
    local function FinishRow(row, t, skills, narrow)
        Place(row, (narrow and "narrow") or (t.trig and "trigger") or "plain")
        if narrow then row.name:SetHidden(true) end
        if t.trig and not narrow then row.name:SetWidth(TRIG_NAME_W) end
        if narrow or t.trig then row.bar.SetHidden(true) end
        if t.trig then SetTrigger(row, t, TR.TriggerNow(t, skills), narrow) else HideTrigger(row) end
    end

    -- The narrow look has no room for the title.
    local function Titled(on)
        if titled == on then return end
        titled = on
        title:SetHidden(not on)
        body:ClearAnchors()
        body:SetAnchor(TOPLEFT, b.box, TOPLEFT, 0, on and TITLE_H or 0)
        body:SetAnchor(BOTTOMRIGHT, b.box, BOTTOMRIGHT, 0, 0)
    end

    local function Update()
        local T = A.Theme
        local sv = A.SV()
        -- A box that cannot show does no reading and no drawing. What was up is forgotten, so no drop
        -- sound plays when the box comes back.
        if not A.BoxShows("trk") then
            if next(wasUp) then wasUp = {} end
            b.Show(false)
            return
        end
        local fighting = IsUnitInCombat("player")
        local anyTrigger = TR.AnyTrigger()
        local skills = anyTrigger and TR.BarSkills() or nil
        local narrow = sv.trkLook == "narrow"
        local width = WIDTH
        if narrow then width = anyTrigger and SLIM_TRIG_BOX_W or SLIM_W end
        local n = 0
        for _, t in ipairs(TR.List()) do
            if n >= MAX then break end
            if not t.combat or fighting then
                local key = TR.Key(t.side, t.name)
                local up, share, a, total = TR.Read(t)
                -- Sound when it drops: only in a fight, once per drop.
                if t.sound and fighting and wasUp[key] and up == false then Sound() end
                wasUp[key] = up == true
                if not (t.missing and up ~= false) then
                    n = n + 1
                    DrawRow(n, t, up, share, a, total)
                    FinishRow(rows[n], t, skills, narrow)
                end
            end
        end
        local empty = #TR.List() == 0
        if empty then
            n, width = 1, WIDTH
            HideTrigger(rows[1])
            SetRow(1, nil, string.format(GetString(SI_LIBFURY_TRK_BOX_EMPTY), o.slash), T.SUB, nil, nil, nil, nil, true)
        end
        for i = n + 1, MAX + 1 do HideRow(rows[i]) end
        Titled(not narrow or empty)
        b.Size(width, PAD * 2 + (titled and TITLE_H or 0) + (empty and 2 or math.max(n, 1)) * ROW_H)   -- the empty line wraps
        b.Show(n > 0)
    end

    A.LiveBox("trk", TICK, Build, Update)
end

-- The Trackers tab of the toolset's window.
local function AddTab(A, TR, o)
    local view = { side = "self", from = 0, search = "", sort = "pct", desc = true }
    local tabRows, trkRows = {}, {}
    local bar, head
    local function Redraw() A.RefreshPage("trackers") end

    -- A check box with its own label (the label clicks too).
    local function Check(name, parent, text, tip, onToggle)
        local T = A.Theme
        local button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_CheckButton")
        local label = A.Label(name .. "Text", parent, 16, T.TEXT)
        label:SetAnchor(LEFT, button, RIGHT, 6, 0)
        label:SetMouseEnabled(true)
        label:SetText(text or "")
        button.furyText = label
        local function Toggle(checked) onToggle(button, checked) end
        ZO_CheckButton_SetToggleFunction(button, function(_, checked) Toggle(checked) end)
        label:SetHandler("OnMouseUp", function(_, mouse, upInside)
            if upInside and mouse == MOUSE_BUTTON_INDEX_LEFT and ZO_CheckButton_IsEnabled(button) then
                local checked = not ZO_CheckButton_IsChecked(button)
                ZO_CheckButton_SetCheckState(button, checked)
                Toggle(checked)
            end
        end)
        if tip then
            T.Tip(button, tip)
            T.Tip(label, tip)
        end
        return button, label
    end

    local function Add(side, entry)
        local list = TR.List()
        if TR.Find(side, entry.name) or #list >= MAX then return end
        list[#list + 1] = { side = side, name = entry.name, icon = entry.icon }
        A.RefreshAll()
        Redraw()
    end

    local function Remove(side, name)
        local i = TR.Find(side, name)
        if i then table.remove(TR.List(), i) end
        A.RefreshAll()
        Redraw()
    end

    -- Effects that can be a trigger: yours, on the enemy or on you, from the last fight, most time up
    -- first. One that never left you (food, a mundus stone) sets nothing off.
    local TRIGGER_SIDES = { "enemy", "self" }
    local EFFECTS_PER_SIDE = 15      -- the menu has to fit the screen
    local ALWAYS_UP = 0.99

    local function CanTrigger(side, e)
        return e.from ~= FROM_OTHERS and (side == "enemy" or e.pct < ALWAYS_UP)
    end

    local function EffectLabel(side, name)
        return string.format(GetString(SI_LIBFURY_TRK_ROW), "", name, TR.SideName(side))
    end

    local function SideEffects(side)
        local found = {}
        for _, e in ipairs((L.sv.trkSeen or {})[side] or {}) do
            if #found >= EFFECTS_PER_SIDE then break end
            if CanTrigger(side, e) then
                found[#found + 1] = { id = TR.Key(side, e.name), label = EffectLabel(side, e.name),
                                      side = side, name = e.name, icon = e.icon }
            end
        end
        return A.Theme.SortChoices(found)
    end

    local function TriggerId(t)
        if not t.trig then return "" end
        return t.trigSide and TR.Key(t.trigSide, t.trig) or t.trig
    end

    local function ById(choices)
        local map = {}
        for _, c in ipairs(choices) do map[c.id] = c end
        return map
    end

    -- The trigger drop-down: none, the skills on both bars, then the effects. A picked trigger that is in
    -- neither now stays in the list.
    local function TriggerChoices(t)
        local choices = { { id = "", label = GetString(SI_LIBFURY_TRK_TRIGGER_NONE) } }
        for name, skill in pairs(TR.BarSkills()) do
            choices[#choices + 1] = { id = name, label = name, name = name, icon = GetAbilityIcon(skill.id) }
        end
        A.Theme.SortChoices(choices, "")
        for _, side in ipairs(TRIGGER_SIDES) do
            for _, c in ipairs(SideEffects(side)) do choices[#choices + 1] = c end
        end
        local id = TriggerId(t)
        if not ById(choices)[id] then
            choices[#choices + 1] = { id = id, label = t.trigSide and EffectLabel(t.trigSide, t.trig) or t.trig,
                side = t.trigSide, name = t.trig, icon = t.trigIcon }
        end
        return choices
    end

    local function PickTrigger(t, id)
        local c = ById(TriggerChoices(t))[id]
        if c then t.trig, t.trigIcon, t.trigSide = c.name, c.icon, c.side end
        A.RefreshAll()
        Redraw()
    end

    -- One row per tracker: Remove and its four options, then its trigger.
    local function TrackerRow(win, i, t)
        local T = A.Theme
        local row = trkRows[i]
        if not row then
            local name = win:GetName() .. "Trk" .. i
            row = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
            row:SetDimensions(win.lineWidth, 64)
            row.remove = T.Button(name .. "Remove", row, GetString(SI_LIBFURY_TRK_REMOVE),
                function(self) Remove(self.furySide, self.furyName) end)
            row.remove:SetDimensions(100, 26)
            row.remove:SetAnchor(TOPLEFT, row, TOPLEFT, 24, 2)
            row.trigger = T.DropDown(name .. "Trigger", row)
            row.trigger:SetAnchor(TOPLEFT, row.remove, BOTTOMLEFT, 0, 6)
            row.checks = {}
            local previous
            for k, o in ipairs(OPTIONS) do
                local check, label = Check(name .. "Opt" .. k, row, GetString(o.text), GetString(o.tip), function(button, checked)
                    local tracker = TR.List()[TR.Find(button.furySide, button.furyName) or 0]
                    if tracker then
                        tracker[o.key] = checked or nil
                        A.RefreshAll()
                    end
                end)
                if previous then
                    check:SetAnchor(LEFT, previous, RIGHT, 18, 0)
                else
                    check:SetAnchor(LEFT, row.remove, RIGHT, 14, 0)
                end
                row.checks[k] = check
                previous = label
            end
            trkRows[i] = row
        end
        row.remove.furySide, row.remove.furyName = t.side, t.name
        for k, o in ipairs(OPTIONS) do
            local check = row.checks[k]
            check.furySide, check.furyName = t.side, t.name
            ZO_CheckButton_SetCheckState(check, t[o.key] == true)
        end
        T.SetDrop(row.trigger, { prefix = GetString(SI_LIBFURY_TRK_TRIGGER), choices = TriggerChoices(t),
            value = TriggerId(t), allId = "", min = 200, tip = GetString(SI_LIBFURY_TRK_TRIGGER_TIP),
            onPick = function(id) PickTrigger(t, id) end })
        return row
    end

    -- The filter bar: where (on you, group, enemy), from whom, and the search box.
    local function Bar(win)
        if bar then return bar end
        local T = A.Theme
        local name = win:GetName() .. "TrkBar"
        bar = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        bar:SetDimensions(win.lineWidth, 34)
        bar.side = T.DropDown(name .. "Side", bar)
        bar.side:SetAnchor(LEFT, bar, LEFT, 0, 0)
        bar.from = T.DropDown(name .. "From", bar)
        bar.from:SetAnchor(LEFT, bar.side, RIGHT, 8, 0)
        bar.search = T.SearchBox(name .. "Search", bar, 240, nil, function(text)
            view.search = text
            Redraw()
        end)
        bar.search:SetAnchor(RIGHT, bar, RIGHT, 0, 0)
        return bar
    end

    local function Head(win)
        if head then return head end
        local T = A.Theme
        local name = win:GetName() .. "TrkHead"
        head = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        head:SetDimensions(win.lineWidth, 24)
        head.labels = {}
        for k, col in ipairs(COLS) do
            local label = A.Label(name .. k, head, 16, T.BLUE)
            label:SetAnchor(TOPLEFT, head, TOPLEFT, col.x, 0)
            label:SetDimensions(col.w, 24)
            label:SetMouseEnabled(true)
            label:SetHandler("OnMouseUp", function(_, mouse, upInside)   -- lean-ok: five headings
                if not upInside or mouse ~= MOUSE_BUTTON_INDEX_LEFT then return end
                if view.sort == col.key then
                    view.desc = not view.desc
                else
                    view.sort, view.desc = col.key, col.key ~= "name" and col.key ~= "from"
                end
                Redraw()
            end)
            head.labels[k] = label
        end
        return head
    end

    local function SeenRow(win, i)
        local T = A.Theme
        local row = tabRows[i]
        if row then return row end
        local name = win:GetName() .. "Seen" .. i
        row = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        row:SetDimensions(win.lineWidth, 26)
        row.check = Check(name .. "Check", row, "", nil, function(button, checked)
            if checked then Add(view.side, button.furyEntry) else Remove(view.side, button.furyEntry.name) end
        end)
        row.check:SetAnchor(LEFT, row, LEFT, 14, 0)
        row.icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row, CT_TEXTURE)
        row.icon:SetDimensions(20, 20)
        row.icon:SetAnchor(LEFT, row, LEFT, COLS[2].x, 0)
        row.cells = {}
        for k = 2, #COLS do
            local cell = A.Label(name .. "Cell" .. k, row, 16, k == 2 and T.TEXT or T.SUB)
            cell:SetAnchor(LEFT, row, LEFT, COLS[k].x + (k == 2 and 26 or 0), 0)
            cell:SetDimensions(COLS[k].w - (k == 2 and 26 or 0), 24)
            cell:SetMaxLineCount(1)
            row.cells[k] = cell
        end
        tabRows[i] = row
        return row
    end

    local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

    -- "Copy from ...": the trackers of another role toolset, added to this list.
    local copyRow
    local function CopyFrom(key)
        local list = TR.List()
        for _, t in ipairs(Roles.list[key].toolset.SV().trackers) do
            if not TR.Find(t.side, t.name) and #list < MAX then list[#list + 1] = ZO_ShallowTableCopy(t) end
        end
        A.RefreshAll()
        Redraw()
    end

    local function CopyButtons(win)
        copyRow = copyRow or WINDOW_MANAGER:CreateControl(win:GetName() .. "TrkCopy", win.child, CT_CONTROL)
        copyRow:SetDimensions(win.lineWidth, 30)
        copyRow.buttons = copyRow.buttons or {}
        local previous
        for _, key in ipairs(Roles.order) do
            local def, button = Roles.list[key], copyRow.buttons[key]
            local has = key ~= o.key and def and def.toolset and #def.toolset.SV().trackers > 0
            if has and not button then
                button = A.Theme.Button(copyRow:GetName() .. key, copyRow, string.format(GetString(SI_LIBFURY_TRK_COPY), Roles.Name(key)),
                    function() CopyFrom(key) end, GetString(SI_LIBFURY_TRK_COPY_TIP))
                copyRow.buttons[key] = button
            end
            if button then button:SetHidden(not has) end
            if has then
                button:ClearAnchors()
                button:SetAnchor(LEFT, previous or copyRow, previous and RIGHT or LEFT, previous and 10 or 0, 0)
                previous = button
            end
        end
        return previous and copyRow or nil
    end

    local function FillYours(lines)
        local list = TR.List()
        lines.Add(string.format(GetString(SI_LIBFURY_TRK_COUNT), #list, MAX), "title")
        if #list == 0 then lines.Add(GetString(SI_LIBFURY_TRK_NONE), "sub") end
        for i, t in ipairs(list) do
            local icon = t.icon and t.icon ~= "" and zo_iconFormat(t.icon, 20, 20) .. " " or ""
            lines.Add(string.format(GetString(SI_LIBFURY_TRK_ROW), icon, t.name, SideName(t.side)), nil, i == 1 and 8 or 10)
            lines.Control(TrackerRow(lines.win, i, t), 2)
        end
        local copy = CopyButtons(lines.win)
        if copy then lines.Control(copy, 10) end
    end

    -- The bar and the headers above the list of effects.
    local function FillFilters(lines)
        local T, filters = A.Theme, Bar(lines.win)
        local sides, from = {}, { { id = 0, label = GetString(SI_LIBFURY_TRK_FROM_ALL) } }
        for i, side in ipairs(SIDES) do sides[i] = { id = side, label = SideName(side) } end
        T.SetDrop(filters.side, { choices = sides, value = view.side, min = 160, onPick = function(id)
            view.side = id
            Redraw()
        end })
        for k, id in ipairs(FROM_TEXT) do from[#from + 1] = { id = k, label = GetString(id) } end
        T.SetDrop(filters.from, { prefix = GetString(SI_LIBFURY_TRK_FROM), choices = from, value = view.from, allId = 0, min = 160,
            onPick = function(id)
                view.from = id
                Redraw()
            end })
        lines.Control(filters, 8)
        local heads = Head(lines.win)
        for k, col in ipairs(COLS) do
            local mark = ""
            if view.sort == col.key then mark = view.desc and " v" or " ^" end
            heads.labels[k]:SetText(GetString(col.text) .. mark)
        end
        lines.Control(heads, 8)
    end

    local function FromText(e) return GetString(FROM_TEXT[e.from] or FROM_TEXT[1]) end

    local function SortValue(e)
        if view.sort == "track" then return TR.Find(view.side, e.name) and 1 or 0 end
        if view.sort == "from" then return FromText(e) end
        return e[view.sort] or 0
    end

    -- The effects that fit the filters and the search, sorted.
    local function Shown(seen)
        local shown = {}
        for _, e in ipairs(seen[view.side] or {}) do
            if view.from == 0 or e.from == view.from or e.from == FROM_BOTH then shown[#shown + 1] = e end
        end
        shown = A.Theme.SearchRows(shown, view.search, function(e) return e.name end)
        table.sort(shown, function(a, c)
            local va, vc = SortValue(a), SortValue(c)
            if va == vc then return a.name < c.name end
            if view.desc then return va > vc end
            return va < vc
        end)
        return shown
    end

    local function FillSeen(lines, seen)
        local shown, full = Shown(seen), #TR.List() >= MAX
        if #shown == 0 then lines.Add(GetString(SI_LIBFURY_TRK_SEEN_EMPTY), "sub") end
        for i, e in ipairs(shown) do
            local row = SeenRow(lines.win, i)
            local tracked = TR.Find(view.side, e.name) ~= nil
            row.check.furyEntry = e
            ZO_CheckButton_SetCheckState(row.check, tracked)
            ZO_CheckButton_SetEnableState(row.check, tracked or not full)
            row.icon:SetTexture(e.icon or "")
            row.icon:SetHidden(not e.icon or e.icon == "")
            row.cells[2]:SetText(e.name)
            row.cells[3]:SetText(FromText(e))
            row.cells[4]:SetText(Pct(e.pct))
            local gap = e.gap and e.gap > 0
            row.cells[5]:SetText(gap and string.format(GetString(SI_LIBFURY_SECONDS_SHORT), tostring(zo_round(e.gap / 1000))) or "-")
            lines.Control(row, 2)
        end
        if full then lines.Add(string.format(GetString(SI_LIBFURY_TRK_FULL), MAX), "warn") end
    end

    function TR.Fill(lines)
        lines.Add(string.format(GetString(SI_LIBFURY_TRK_INTRO), MAX), "sub")
        if not A.SV().trkOn then lines.Add(GetString(SI_LIBFURY_TRK_BOX_OFF), "warn") end
        FillYours(lines)
        lines.Add(GetString(SI_LIBFURY_TRK_SEEN_TITLE), "title")
        local seen = L.sv.trkSeen
        if not seen then
            lines.Add(GetString(SI_LIBFURY_TRK_SEEN_NONE), "sub")
            return
        end
        lines.Add(string.format(GetString(SI_LIBFURY_TRK_FIGHT_HEAD), seen.label or "", L.Clock(seen.ms or 0), A.Theme.DateTime(seen.time)),
            "sub")
        FillFilters(lines)
        FillSeen(lines, seen)
    end

    -- The buttons at the bottom of the window on this tab: the box on or off, Move my boxes, Reset places.
    -- Returns them and what writes the first one's text.
    function TR.Buttons(win)
        local name = win:GetName()
        local function Button(suffix, text, tip, onClick, width)
            local button = A.Theme.Button(name .. suffix, win, text, onClick, tip)
            button:SetDimensions(width, 30)
            return button
        end
        local onOff = Button("TrkBox", "", GetString(SI_LIBFURY_TRK_BOX_TIP), function()
            local sv = A.SV()
            sv.trkOn = not sv.trkOn
            A.RefreshAll()
            Redraw()
        end, 200)
        onOff:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 20, -16)
        local move = Button("TrkMove", GetString(SI_LIBFURY_TOOL_MOVE), GetString(SI_LIBFURY_TOOL_MOVE_TIP),
            function() A.Theme.StartMoving() end, 170)
        move:SetAnchor(LEFT, onOff, RIGHT, 10, 0)
        local reset = Button("TrkReset", GetString(SI_LIBFURY_TOOL_RESET_PLACES), A.resetTip, A.ResetPlaces, 170)
        reset:SetAnchor(LEFT, move, RIGHT, 10, 0)
        return { onOff, move, reset }, function()
            onOff:SetText(GetString(A.SV().trkOn and SI_LIBFURY_TRK_BOX_TURN_OFF or SI_LIBFURY_TRK_BOX_TURN_ON))
        end
    end
end

-- A.Trk, the trackers of a toolset. o.trkSound(), if it is there, is the sound of a tracker that drops.
-- trackers = { { side = "self"/"group"/"enemy", name, icon, missing, mine, sound, combat, trig, trigIcon = the
-- trigger: a skill, or with trigSide an effect of yours } }.
local trkBox = {
    key = "trk", title = SI_LIBFURY_TRK_TITLE, tip = SI_LIBFURY_TRK_TIP, first = { 610, 260 },
    defaults = { trackers = {}, trkLook = "rows" }, walk = { "trkLook" },
}

function trkBox.Make(A, _, o)
    local TR = { MAX = MAX, SIDES = SIDES, SideName = SideName }
    A.Trk = TR
    AddReading(A, TR)
    AddBox(A, TR, o)
    AddTab(A, TR, o)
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
