-- The Trackers tab of a role toolset: your trackers with their options, and the effects the last fight showed. The box
-- on the screen and what is read in a fight are in Trackers.lua.

local L = LibFury
local Roles = L.Roles
local I = L.trackerInner
local MAX, SIDES, SideName, FROM_OTHERS, FROM_BOTH = I.MAX, I.SIDES, I.SideName, I.FROM_OTHERS, I.FROM_BOTH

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

local function AddCheck(A, P)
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

    P.Check = Check
end

-- Adding and removing a tracker.
local function AddChanges(A, TR, Redraw, P)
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

    P.Add, P.Remove = Add, Remove
end

-- What the trigger drop-down of a tracker offers.
local function AddTriggers(A, TR, Redraw, P)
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

    local function IdOf(side, name) return side and TR.Key(side, name) or name end

    -- Every trigger of a tracker: the first one (t.trig) and those in t.more.
    local function Each(t)
        local list = {}
        if t.trig then list[1] = { trig = t.trig, icon = t.trigIcon, side = t.trigSide } end
        for _, m in ipairs(t.more or {}) do list[#list + 1] = m end
        return list
    end

    -- The ticked ids, or "" for none.
    local function TriggerId(t)
        local set = {}
        for _, m in ipairs(Each(t)) do set[IdOf(m.side, m.trig)] = true end
        if next(set) == nil then return "" end
        return set
    end

    local function ById(choices)
        local map = {}
        for _, c in ipairs(choices) do map[c.id] = c end
        return map
    end

    -- The trigger drop-down: none, the skills on both bars, then the effects. A picked trigger that is in
    -- neither now stays in the list. Several can be ticked.
    local function TriggerChoices(t)
        local choices = { { id = "", label = GetString(SI_LIBFURY_TRK_TRIGGER_NONE) } }
        for name, skill in pairs(TR.BarSkills()) do
            choices[#choices + 1] = { id = name, label = name, name = name, icon = GetAbilityIcon(skill.id) }
        end
        A.Theme.SortChoices(choices, "")
        for _, side in ipairs(TRIGGER_SIDES) do
            for _, c in ipairs(SideEffects(side)) do choices[#choices + 1] = c end
        end
        local known = ById(choices)
        for _, m in ipairs(Each(t)) do
            local id = IdOf(m.side, m.trig)
            if not known[id] then
                choices[#choices + 1] = { id = id, label = m.side and EffectLabel(m.side, m.trig) or m.trig,
                    side = m.side, name = m.trig, icon = m.icon }
            end
        end
        return choices
    end

    -- value: the set of ticked ids, or "" for none. t.more is a new table each time (a copied tracker shares it).
    local function PickTrigger(t, value)
        local picked = {}
        for _, c in ipairs(TriggerChoices(t)) do
            local ticked = type(value) == "table" and value[c.id]
            if ticked then picked[#picked + 1] = { trig = c.name, icon = c.icon, side = c.side } end
        end
        local first = table.remove(picked, 1) or {}
        t.trig, t.trigIcon, t.trigSide = first.trig, first.icon, first.side
        t.more = #picked > 0 and picked or nil
        A.RefreshAll()
        Redraw()
    end

    P.TriggerId, P.TriggerChoices, P.PickTrigger = TriggerId, TriggerChoices, PickTrigger
end

-- What a tracker's row sets: its sound, a tick, and its trigger drop-down.
local function AddRowParts(A, Redraw, P)
    local Hud = Roles.Pieces
    local TriggerId, TriggerChoices, PickTrigger = P.TriggerId, P.TriggerChoices, P.PickTrigger

    -- Which sound a tracker plays when it drops: shown while its sound is on, and picking one plays it.
    local function SetSound(row, t)
        row.sound:SetHidden(t.sound ~= true)
        local names, keys = Hud.Sounds()
        local choices = {}
        for k, key in ipairs(keys) do choices[k] = { id = key, label = names[k] } end
        A.Theme.SetDrop(row.sound, { prefix = GetString(SI_LIBFURY_TRK_SOUND_PICK), choices = choices,
            value = t.soundKey or Hud.SOUND, allId = Hud.SOUND, min = 160,
            tip = GetString(SI_LIBFURY_W_WHICH_GAME_SOUND_PLAYS_PICKING_ONE),
            onPick = function(id)
                t.soundKey = id
                Hud.Play(id)
                Redraw()
            end })
    end

    local function Tick(tracker, key, checked)
        tracker[key] = checked or nil
        A.RefreshAll()
        if key ~= "sound" then return end
        if checked then Hud.Play(tracker.soundKey) end
        Redraw()
    end

    -- Two or more triggers read "2 picked", so the sound drop-down beside it still fits; the tip names them.
    local function SetTriggerDrop(button, t)
        local T = A.Theme
        local choices, value = TriggerChoices(t), TriggerId(t)
        local tip = GetString(SI_LIBFURY_TRK_TRIGGER_TIP)
        local names = {}
        for _, c in ipairs(choices) do
            if type(value) == "table" and value[c.id] then names[#names + 1] = c.label end
        end
        local count = #names
        if count > 1 then tip = table.concat(names, "\n") .. "\n\n" .. tip end
        T.SetDrop(button, { prefix = GetString(SI_LIBFURY_TRK_TRIGGER), choices = choices, value = value, allId = "",
            min = 200, multi = true, tip = tip, onPick = function(picked) PickTrigger(t, picked) end })
        if count < 2 then return end
        button:SetText(GetString(SI_LIBFURY_TRK_TRIGGER) .. string.format(GetString(SI_LIBFURY_PICKED), count) .. T.ARROW)
        T.FitButton(button, 200)
    end

    P.SetSound, P.Tick, P.SetTriggerDrop = SetSound, Tick, SetTriggerDrop
end

local function AddTrackerRows(A, TR, trkRows, P)
    local Check, Remove, SetSound, Tick, SetTriggerDrop = P.Check, P.Remove, P.SetSound, P.Tick, P.SetTriggerDrop

    -- One row per tracker: Remove and its four options, then its trigger and its sound.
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
            row.sound = T.DropDown(name .. "Sound", row)
            row.sound:SetAnchor(LEFT, row.trigger, RIGHT, 8, 0)
            row.checks = {}
            local previous
            for k, o in ipairs(OPTIONS) do
                local check, label = Check(name .. "Opt" .. k, row, GetString(o.text), GetString(o.tip), function(button, checked)
                    local tracker = TR.List()[TR.Find(button.furySide, button.furyName) or 0]
                    if tracker then Tick(tracker, o.key, checked) end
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
        SetTriggerDrop(row.trigger, t)
        SetSound(row, t)
        return row
    end

    P.TrackerRow = TrackerRow
end

-- The parts of the list of effects.
local function AddListParts(A, view, tabRows, Redraw, P)
    local Check, Add, Remove = P.Check, P.Add, P.Remove

    -- The filter bar: where (on you, group, enemy), from whom, and the search box.
    local function Bar(win)
        if P.bar then return P.bar end
        local T = A.Theme
        local name = win:GetName() .. "TrkBar"
        P.bar = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        P.bar:SetDimensions(win.lineWidth, 34)
        P.bar.side = T.DropDown(name .. "Side", P.bar)
        P.bar.side:SetAnchor(LEFT, P.bar, LEFT, 0, 0)
        P.bar.from = T.DropDown(name .. "From", P.bar)
        P.bar.from:SetAnchor(LEFT, P.bar.side, RIGHT, 8, 0)
        P.bar.search = T.SearchBox(name .. "Search", P.bar, 240, nil, function(text)
            view.search = text
            Redraw()
        end)
        P.bar.search:SetAnchor(RIGHT, P.bar, RIGHT, 0, 0)
        return P.bar
    end

    local function Head(win)
        if P.head then return P.head end
        local T = A.Theme
        local name = win:GetName() .. "TrkHead"
        P.head = WINDOW_MANAGER:CreateControl(name, win.child, CT_CONTROL)
        P.head:SetDimensions(win.lineWidth, 24)
        P.head.labels = {}
        for k, col in ipairs(COLS) do
            local label = A.Label(name .. k, P.head, 16, T.BLUE)
            label:SetAnchor(TOPLEFT, P.head, TOPLEFT, col.x, 0)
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
            P.head.labels[k] = label
        end
        return P.head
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

    P.Bar, P.Head, P.SeenRow = Bar, Head, SeenRow
end

local function AddCopy(A, TR, o, Redraw, P)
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

    P.CopyButtons = CopyButtons
end

-- Your trackers.
local function AddYours(TR, P)
    local TrackerRow, CopyButtons = P.TrackerRow, P.CopyButtons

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

    P.FillYours = FillYours
end

-- The effects of the last fight.
local function AddSeen(A, TR, view, Redraw, Pct, P)
    local Bar, Head, SeenRow = P.Bar, P.Head, P.SeenRow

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

    P.FillFilters, P.FillSeen = FillFilters, FillSeen
end

local function AddWindowButtons(A, TR, Redraw)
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

-- The Trackers tab of the toolset's window.
local function AddTab(A, TR, o)
    local P = {}
    local view = { side = "self", from = 0, search = "", sort = "pct", desc = true }
    local tabRows, trkRows = {}, {}
    local function Redraw() A.RefreshPage("trackers") end
    AddCheck(A, P)
    AddChanges(A, TR, Redraw, P)
    AddTriggers(A, TR, Redraw, P)
    AddRowParts(A, Redraw, P)
    AddTrackerRows(A, TR, trkRows, P)
    AddListParts(A, view, tabRows, Redraw, P)

    local function Pct(share) return zo_round((share or 0) * 100) .. "%" end
    AddCopy(A, TR, o, Redraw, P)
    AddYours(TR, P)
    AddSeen(A, TR, view, Redraw, Pct, P)

    function TR.Fill(lines)
        lines.Add(string.format(GetString(SI_LIBFURY_TRK_INTRO), MAX), "sub")
        if not A.SV().trkOn then lines.Add(GetString(SI_LIBFURY_TRK_BOX_OFF), "warn") end
        P.FillYours(lines)
        lines.Add(GetString(SI_LIBFURY_TRK_SEEN_TITLE), "title")
        local seen = L.sv.trkSeen
        if not seen then
            lines.Add(GetString(SI_LIBFURY_TRK_SEEN_NONE), "sub")
            return
        end
        lines.Add(string.format(GetString(SI_LIBFURY_TRK_FIGHT_HEAD), seen.label or "", L.Clock(seen.ms or 0), A.Theme.DateTime(seen.time)),
            "sub")
        P.FillFilters(lines)
        P.FillSeen(lines, seen)
    end
    AddWindowButtons(A, TR, Redraw)
end

I.AddTab = AddTab
