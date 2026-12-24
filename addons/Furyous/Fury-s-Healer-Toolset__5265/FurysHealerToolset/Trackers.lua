-- Fury's Healer Toolset - Your trackers (2026.12.22.03, Albert W4 item 3)
-- Effects you pick yourself, from the effects the game showed in your last fight: on you, on the
-- group, or on the enemy (the boss, else your target). No ids to type and no lists to keep: the
-- names come from the game.
--   Trackers tab   (Healer Toolset window) your trackers with their options, and the effects of
--                  your last fight: tick one to track it. Up to 12.
--   Your trackers  (a box) a row per tracker: seconds left (gold under 3 s), "+" with no end
--                  time, a red x when it is missing; group effects show how many members have it.
--   Fights tab     each tracker's time up in that fight (Fight.lua keeps it). Shown, never judged.
-- While the box is on, Fight.lua notes every effect it sees in a fight for the Trackers tab.

local HT = FurysHealerToolset
local TR = {}
HT.Trk = TR

local NAME = "FurysHealerToolset_Trackers"
local TICK = 250
local MAX = 12
TR.MAX = MAX
local ROW_H, WIDTH, PAD = 20, 330, 6
local ICON, NAME_W, BAR_W = 18, 120, 120
local SOON = 3                   -- seconds: gold under this

local SIDES = { "self", "group", "enemy" }
TR.SIDES = SIDES
local SIDE_TEXT = {
    self = SI_FURYSHEALERTOOLSET_TRK_SIDE_SELF, group = SI_FURYSHEALERTOOLSET_TRK_SIDE_GROUP,
    enemy = SI_FURYSHEALERTOOLSET_TRK_SIDE_ENEMY,
}
function TR.SideName(side) return GetString(SIDE_TEXT[side] or SIDE_TEXT.self) end

local function List() return HT.SV().trackers end
function TR.Key(side, name) return side .. ":" .. name end

function TR.Find(side, name)
    for i, t in ipairs(List()) do
        if t.side == side and t.name == name then return i end
    end
end

------------------------------------------------------------------------------
-- Reading one tracker now. Returns up (true, false, or nil when there is no enemy to read), the
-- share (time left of its whole time; for the group, the share of members in range who have it),
-- and: self/enemy -> seconds left (0 = no end time); group -> members with it, members in range.
------------------------------------------------------------------------------
local function Match(list, t)
    for _, e in ipairs(list) do
        if e.name == t.name and (not t.mine or e.byMe) then return e end
    end
end

function TR.Read(t)
    if t.side == "group" then
        local have, total = 0, 0
        for _, tag in ipairs(HT.GroupTags()) do
            if not IsUnitDead(tag) and (tag == "player" or AreUnitsEqual(tag, "player") or IsUnitInGroupSupportRange(tag)) then
                total = total + 1
                if Match(LibFury.Fight.Buffs(tag), t) then have = have + 1 end
            end
        end
        if total == 0 then return nil end
        return have > 0, have / total, have, total
    end
    local tag = t.side == "enemy" and HT.TargetUnit() or "player"
    if not tag then return nil end
    local e = Match(LibFury.Fight.Buffs(tag), t)
    if not e then return false, 0, 0 end
    local ending = e.ending or 0
    if ending <= 0 then return true, 1, 0 end
    local left = math.max(0, ending - GetGameTimeSeconds())
    local whole = ending - (e.started or ending)
    return true, whole > 0 and left / whole or 1, left
end

------------------------------------------------------------------------------
-- The box
------------------------------------------------------------------------------
local b
local rows = {}
local looping = false
local wasUp = {}

local function Build()
    local T = HT.Theme
    b = HT.MakeBox(NAME, "trkX", "trkY", "trkScale")
    b.win:SetDimensions(WIDTH, PAD * 2 + ROW_H)
    for i = 1, MAX + 1 do
        local y = PAD + (i - 1) * ROW_H
        local row = {}
        row.icon = WINDOW_MANAGER:CreateControl(NAME .. "Icon" .. i, b.box, CT_TEXTURE)
        row.icon:SetDimensions(ICON, ICON)
        row.icon:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD, y + 1)
        row.name = HT.Label(NAME .. "Name" .. i, b.box, 15, T.TEXT)
        row.name:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + ICON + 6, y)
        row.name:SetDimensions(NAME_W, ROW_H)
        row.name:SetMaxLineCount(1)
        row.bar = HT.Bar(NAME .. "Bar" .. i, b.box, BAR_W, 10)
        row.bar.back:SetAnchor(TOPLEFT, b.box, TOPLEFT, PAD + ICON + 12 + NAME_W, y + 6)
        row.value = HT.Label(NAME .. "Value" .. i, b.box, 15, T.SUB, TEXT_ALIGN_RIGHT)
        row.value:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -PAD, y)
        row.value:SetDimensions(50, ROW_H)
        rows[i] = row
    end
end

local function SetRow(i, icon, name, nameColor, share, barColor, value, valueColor, wide)
    local T = HT.Theme
    local row = rows[i]
    row.icon:SetHidden(icon == nil)
    if icon then row.icon:SetTexture(icon) end
    row.name:SetHidden(false)
    row.name:SetText(name)
    row.name:SetWidth(wide and (WIDTH - PAD * 2 - ICON - 6) or NAME_W)
    T.Paint(row.name, nameColor or T.TEXT)
    row.bar.SetHidden(share == nil)
    if share then row.bar.Set(share, barColor) end
    row.value:SetHidden(value == nil)
    row.value:SetText(value or "")
    T.Paint(row.value, valueColor or T.SUB)
end

local function Update()
    local T = HT.Theme
    local sv = HT.SV()
    -- 2026.12.23.02 (full review C2): a box that cannot show does no reading and no drawing.
    -- What was up is forgotten, so no drop sound plays when the box comes back.
    if not sv.moving and not HT.WhenOk("trk") then
        if next(wasUp) then wasUp = {} end
        b.Show(false)
        return
    end
    local fighting = IsUnitInCombat("player")
    local n = 0
    for _, t in ipairs(List()) do
        if n >= MAX then break end
        if not t.combat or fighting then
            local key = TR.Key(t.side, t.name)
            local up, share, a, total = TR.Read(t)
            -- Sound when it drops: only in a fight, once per drop.
            if t.sound and fighting and wasUp[key] and up == false then HT.PlayHeavySound() end
            wasUp[key] = up == true
            if not (t.missing and up ~= false) then
                n = n + 1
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
                        string.format(GetString(SI_FURYSHEALERTOOLSET_SECONDS_SHORT), tostring(math.ceil(a))), soon and T.WARN or T.GOOD)
                end
            end
        end
    end
    local empty = #List() == 0
    if empty then
        n = 1
        SetRow(1, nil, GetString(SI_FURYSHEALERTOOLSET_TRK_BOX_EMPTY), T.SUB, nil, nil, nil, nil, true)
    end
    for i = n + 1, MAX + 1 do
        local row = rows[i]
        row.icon:SetHidden(true)
        row.name:SetHidden(true)
        row.bar.SetHidden(true)
        row.value:SetHidden(true)
    end
    b.win:SetHeight(PAD * 2 + math.max(n, 1) * ROW_H)
    b.Show(n > 0 and HT.WhenOk("trk"))
end

local function Refresh()
    local want = HT.SV().trkOn == true
    if want and not b then Build() end
    if b then b.Place() end
    if want and not looping then
        looping = true
        EVENT_MANAGER:RegisterForUpdate(NAME, TICK, Update)
    elseif not want and looping then
        looping = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
    if b then
        if want then Update() else b.Show(false) end
    end
end
HT.OnRefresh(Refresh)

------------------------------------------------------------------------------
-- The Trackers tab (Page.lua draws the window; this fills its lines).
------------------------------------------------------------------------------
local view = { side = "self", from = 0, search = "", sort = "pct", desc = true }
local tabRows, trkRows = {}, {}
local bar, head
local OPTIONS = {
    { key = "missing", text = SI_FURYSHEALERTOOLSET_TRK_MISSING, tip = SI_FURYSHEALERTOOLSET_TRK_MISSING_TIP },
    { key = "mine", text = SI_FURYSHEALERTOOLSET_TRK_MINE, tip = SI_FURYSHEALERTOOLSET_TRK_MINE_TIP },
    { key = "sound", text = SI_FURYSHEALERTOOLSET_TRK_SOUND, tip = SI_FURYSHEALERTOOLSET_TRK_SOUND_TIP },
    { key = "combat", text = SI_LIBFURY_W_ONLY_IN_COMBAT, tip = SI_FURYSHEALERTOOLSET_TRK_COMBAT_TIP },
}
-- From: 1 = you, 2 = others, 3 = both
local FROM_TEXT = { SI_FURYSHEALERTOOLSET_TRK_FROM_YOU, SI_FURYSHEALERTOOLSET_TRK_FROM_OTHERS, SI_FURYSHEALERTOOLSET_TRK_FROM_BOTH }
local COLS = {   -- header: sort key, text, x, width
    { key = "track", text = SI_FURYSHEALERTOOLSET_TRK_H_TRACK, x = 0, w = 60 },
    { key = "name", text = SI_FURYSHEALERTOOLSET_TRK_H_EFFECT, x = 64, w = 300 },
    { key = "from", text = SI_FURYSHEALERTOOLSET_TRK_H_FROM, x = 370, w = 150 },
    { key = "pct", text = SI_FURYSHEALERTOOLSET_TRK_H_UP, x = 524, w = 90 },
    { key = "gap", text = SI_FURYSHEALERTOOLSET_TRK_H_GAP, x = 618, w = 98 },
}

local function Redraw() HT.RefreshPage("trackers") end

-- A check box with its own label (the label clicks too).
local function Check(name, parent, text, tip, onToggle)
    local T = HT.Theme
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_CheckButton")
    local label = HT.Label(name .. "Text", parent, 16, T.TEXT)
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
    local list = List()
    if TR.Find(side, entry.name) or #list >= MAX then return end
    list[#list + 1] = { side = side, name = entry.name, icon = entry.icon }
    HT.RefreshAll()
    Redraw()
end

local function Remove(side, name)
    local i = TR.Find(side, name)
    if i then table.remove(List(), i) end
    HT.RefreshAll()
    Redraw()
end

-- One row per tracker: Remove, then its four options.
local function TrackerRow(win, i, t)
    local T = HT.Theme
    local row = trkRows[i]
    if not row then
        local name = win:GetName() .. "Trk" .. i
        row = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        row:SetDimensions(win.lineWidth, 30)
        row.remove = T.Button(name .. "Remove", row, GetString(SI_FURYSHEALERTOOLSET_TRK_REMOVE),
            function(self) Remove(self.furySide, self.furyName) end)
        row.remove:SetDimensions(100, 26)
        row.remove:SetAnchor(LEFT, row, LEFT, 24, 0)
        row.checks = {}
        local previous
        for k, o in ipairs(OPTIONS) do
            local check, label = Check(name .. "Opt" .. k, row, GetString(o.text), GetString(o.tip), function(button, checked)
                local tracker = List()[TR.Find(button.furySide, button.furyName) or 0]
                if tracker then
                    tracker[o.key] = checked or nil
                    HT.RefreshAll()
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
    return row
end

-- The filter bar: where (on you, group, enemy), from whom, and the search box.
local function Bar(win)
    if bar then return bar end
    local T = HT.Theme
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
    local T = HT.Theme
    local name = win:GetName() .. "TrkHead"
    head = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
    head:SetDimensions(win.lineWidth, 24)
    head.labels = {}
    for k, col in ipairs(COLS) do
        local label = HT.Label(name .. k, head, 16, T.BLUE)
        label:SetAnchor(TOPLEFT, head, TOPLEFT, col.x, 0)
        label:SetDimensions(col.w, 24)
        label:SetMouseEnabled(true)
        label:SetHandler("OnMouseUp", function(_, mouse, upInside)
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
    local T = HT.Theme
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
        local cell = HT.Label(name .. "Cell" .. k, row, 16, k == 2 and T.TEXT or T.SUB)
        cell:SetAnchor(LEFT, row, LEFT, COLS[k].x + (k == 2 and 26 or 0), 0)
        cell:SetDimensions(COLS[k].w - (k == 2 and 26 or 0), 24)
        cell:SetMaxLineCount(1)
        row.cells[k] = cell
    end
    tabRows[i] = row
    return row
end

local Clock = LibFury.Clock

local function Pct(share) return zo_round((share or 0) * 100) .. "%" end

function TR.Fill(L)
    local T = HT.Theme
    local sv = HT.SV()
    local win = L.win
    local list = List()
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TRK_INTRO), MAX), "sub")
    if not sv.trkOn then L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_BOX_OFF), "warn") end

    -- Your trackers
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TRK_COUNT), #list, MAX), "title")
    if #list == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_NONE), "sub") end
    for i, t in ipairs(list) do
        L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TRK_ROW), (t.icon and t.icon ~= "") and (zo_iconFormat(t.icon, 20, 20) .. " ") or "", t.name, TR.SideName(t.side)), nil, i == 1 and 8 or 10)
        L.Control(TrackerRow(win, i, t), 2)
    end

    -- Effects in your last fight
    L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_SEEN_TITLE), "title")
    local seen = sv.trkSeen
    if not seen then
        L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_SEEN_NONE), "sub")
        return
    end
    L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_FIGHT_HEAD), seen.label or "", Clock(seen.ms or 0), T.DateTime(seen.time)), "sub")
    local b2 = Bar(win)
    local sideChoices = {}
    for _, side in ipairs(SIDES) do sideChoices[#sideChoices + 1] = { id = side, label = TR.SideName(side) } end
    T.SetDrop(b2.side, { choices = sideChoices, value = view.side, min = 160,
        onPick = function(id) view.side = id; Redraw() end })
    local fromChoices = { { id = 0, label = GetString(SI_FURYSHEALERTOOLSET_TRK_FROM_ALL) } }
    for k, id in ipairs(FROM_TEXT) do fromChoices[#fromChoices + 1] = { id = k, label = GetString(id) } end
    T.SetDrop(b2.from, { prefix = GetString(SI_FURYSHEALERTOOLSET_TRK_FROM), choices = fromChoices, value = view.from, allId = 0, min = 160,
        onPick = function(id) view.from = id; Redraw() end })
    L.Control(b2, 8)

    local h = Head(win)
    for k, col in ipairs(COLS) do
        local text = GetString(col.text)
        if view.sort == col.key then text = text .. (view.desc and " v" or " ^") end
        h.labels[k]:SetText(text)
    end
    L.Control(h, 8)

    -- The rows: filter, search, sort.
    local shown = {}
    for _, e in ipairs(seen[view.side] or {}) do
        if view.from == 0 or e.from == view.from or (e.from == 3 and view.from ~= 0) then shown[#shown + 1] = e end
    end
    shown = T.SearchRows(shown, view.search, function(e) return e.name end)
    local key, desc = view.sort, view.desc
    local function Value(e)
        if key == "track" then return TR.Find(view.side, e.name) and 1 or 0 end
        if key == "from" then return GetString(FROM_TEXT[e.from] or FROM_TEXT[1]) end
        return e[key] or 0
    end
    table.sort(shown, function(a, c)
        local va, vc = Value(a), Value(c)
        if va ~= vc then
            if desc then return va > vc end
            return va < vc
        end
        return a.name < c.name
    end)
    if #shown == 0 then L.Add(GetString(SI_FURYSHEALERTOOLSET_TRK_SEEN_EMPTY), "sub") end
    local full = #list >= MAX
    for i, e in ipairs(shown) do
        local row = SeenRow(win, i)
        local tracked = TR.Find(view.side, e.name) ~= nil
        row.check.furyEntry = e
        ZO_CheckButton_SetCheckState(row.check, tracked)
        if full and not tracked then ZO_CheckButton_Disable(row.check) else ZO_CheckButton_Enable(row.check) end
        row.icon:SetTexture(e.icon or "")
        row.icon:SetHidden(not e.icon or e.icon == "")
        row.cells[2]:SetText(e.name)
        row.cells[3]:SetText(GetString(FROM_TEXT[e.from] or FROM_TEXT[1]))
        row.cells[4]:SetText(Pct(e.pct))
        row.cells[5]:SetText(e.gap and e.gap > 0 and string.format(GetString(SI_FURYSHEALERTOOLSET_SECONDS_SHORT), tostring(zo_round(e.gap / 1000))) or "-")
        L.Control(row, 2)
    end
    if full then L.Add(string.format(GetString(SI_FURYSHEALERTOOLSET_TRK_FULL), MAX), "warn") end
end

------------------------------------------------------------------------------
-- In a fight (Fight.lua calls these while the box is on): every effect seen, for the tab, and
-- each tracker's time up, for the Fights tab.
------------------------------------------------------------------------------
local SEEN_MAX = 80
local MIN_KEEP_MS = 20000      -- a shorter fight never replaces a longer one's list

local function Look(seen, list, stamp, at)
    for _, e in ipairs(list) do
        local name = e.name
        if name ~= "" then
            local s = seen[name]
            if not s then
                s = { n = 0, gap = 0, last = 0, icon = e.icon }
                seen[name] = s
            end
            if e.byMe then s.mine = true else s.other = true end
            if s.stamp ~= stamp then
                s.stamp = stamp
                s.n = s.n + 1
                if at - s.last > s.gap then s.gap = at - s.last end
                s.last = at
            end
        end
    end
end

function TR.NewFight()
    if not HT.SV().trkOn then return nil end
    return { stamp = 0, seen = { self = {}, group = {}, enemy = {} }, n = { self = 0, group = 0, enemy = 0 }, up = {}, upN = {} }
end

function TR.Sample(w, at)
    w.stamp = w.stamp + 1
    Look(w.seen.self, LibFury.Fight.Buffs("player"), w.stamp, at)
    w.n.self = w.n.self + 1
    if IsUnitGrouped("player") then
        local any = false
        for _, tag in ipairs(HT.GroupTags()) do
            if not AreUnitsEqual(tag, "player") and IsUnitInGroupSupportRange(tag) then
                any = true
                Look(w.seen.group, LibFury.Fight.Buffs(tag), w.stamp, at)
            end
        end
        if any then w.n.group = w.n.group + 1 end
    end
    local target = HT.TargetUnit()
    if target then
        Look(w.seen.enemy, LibFury.Fight.Buffs(target), w.stamp, at)
        w.n.enemy = w.n.enemy + 1
    end
    for _, t in ipairs(List()) do
        local up, share = TR.Read(t)
        if up ~= nil then
            local key = TR.Key(t.side, t.name)
            w.upN[key] = (w.upN[key] or 0) + 1
            if up then w.up[key] = (w.up[key] or 0) + (t.side == "group" and share or 1) end
        end
    end
end

-- At the fight's end: the seen list (kept for the tab) and the trackers' time up (for the record).
function TR.Finish(w, ms, label, time)
    local sv = HT.SV()
    if not sv.trkSeen or ms >= MIN_KEEP_MS or (sv.trkSeen.ms or 0) < MIN_KEEP_MS then
        local keep = { label = label, ms = ms, time = time }
        for _, side in ipairs(SIDES) do
            local out = {}
            local samples = w.n[side]
            for name, s in pairs(w.seen[side]) do
                local gap = math.max(s.gap, ms - s.last)
                out[#out + 1] = { name = name, icon = s.icon, pct = samples > 0 and math.min(1, s.n / samples) or 0,
                    gap = gap, from = (s.mine and s.other and 3) or (s.mine and 1) or 2 }
            end
            table.sort(out, function(a, c)
                if a.pct ~= c.pct then return a.pct > c.pct end
                return a.name < c.name
            end)
            while #out > SEEN_MAX do table.remove(out) end
            keep[side] = out
        end
        sv.trkSeen = keep
        HT.RefreshPage("trackers")
    end
    local trk = {}
    for _, t in ipairs(List()) do
        local key = TR.Key(t.side, t.name)
        local n = w.upN[key] or 0
        trk[#trk + 1] = { name = t.name, side = t.side, pct = n > 0 and (w.up[key] or 0) / n or 0, read = n > 0 }
    end
    return #trk > 0 and trk or nil
end
