-- Trackers page: the tracker list (left) and the tracker editor (right) with six tabs:
-- Trigger, Display, Text & colors, Conditions, Load, Position.

local DT = DebuffTracker
local UI = DT.UI
local W = UI.W
local U = DT.Util
local C = DT.Const
local S = DT.Schema
local P = DT.Profiles
local D_NO_WINDOW = DT.Displays.NO_WINDOW
local L = DT.L
local WM = WINDOW_MANAGER

local LIST_W = 300
local DUMMY = S.NewTracker({ name = "" })

local function T() return UI.Current() or DUMMY end
-- The trigger being edited: the main one (index 0) or one of the extra triggers.
UI.triggerIndex, UI.triggerFor = 0, nil
local function TriggerIndex()
    local t = T()
    if UI.triggerFor ~= t.id then UI.triggerFor, UI.triggerIndex = t.id, 0 end
    local i = UI.triggerIndex or 0
    if i > 0 and not (t.extraTriggers and t.extraTriggers[i]) then i = 0; UI.triggerIndex = 0 end
    return i
end
local function TR()
    local t, i = T(), TriggerIndex()
    if i > 0 then return t.extraTriggers[i] end
    return t.trigger
end
local function DS() return T().display end
local function HasTracker() return UI.Current() ~= nil end

-- the list's second line: "<display> - <what it follows>"
local TRIGGER_SUMMARY = {
    effect = function(tr) return C.Label(C.SCOPES, tr.scope) end,
    combat = function() return L("Ability timer") end,
    procs = function() return L("My procs") end,
    toggle = function() return L("Toggle on/off") end,
    stat = function(tr) return C.Label(C.STATS, tr.stat) end,
    combatState = function() return L("Combat state") end,
    tick = function(tr) return L("Resource tick") .. ": " .. C.Label(C.TICK_POWER_TYPES, tr.powerType) end,
    gcd = function() return L("Global cooldown") end,
    group = function() return L("Group members") end,
    weave = function() return L("Weaving") end,
    resource = function(tr) return C.Label(C.POWER_TYPES, tr.powerType) end,
}
local function TypeSummary(t)
    local tr = t.trigger
    local what = (TRIGGER_SUMMARY[tr.type] or TRIGGER_SUMMARY.resource)(tr)
    return C.Label(C.DISPLAY_TYPES, t.display.type) .. " - " .. what
end

------------------------------------------------------------------------------
-- New tracker templates
------------------------------------------------------------------------------

local TEMPLATES = {
    { L("Debuffs on enemies (bars)"), 62787, function() return {
        name = L("Enemy debuffs"), trigger = { type = "effect", scope = "enemies", effectType = "debuff" },
        display = { type = "bars", labelFormat = "{unit}" } } end },
    { L("Buff or debuff on my target (icons)"), 81519, function() return {
        name = L("Target effects"), trigger = { type = "effect", scope = "target" },
        display = { type = "icons" } } end },
    { L("Checklist on the boss (lit / missing)"), 17906, function() return {
        name = L("Boss checklist"), trigger = { type = "effect", scope = "boss", mode = "always", perAbility = true },
        display = { type = "icons" }, load = { bossOnly = true } } end },
    { L("My buffs (icons)"), 61665, function() return {
        name = L("My buffs"), trigger = { type = "effect", scope = "player", effectType = "buff" },
        display = { type = "icons" } } end },
    { L("Group members missing a buff"), 61771, function() return {
        name = L("Missing buff"), trigger = { type = "effect", scope = "group", mode = "missing", effectType = "buff" },
        display = { type = "bars", labelFormat = "{unit}", showTimer = false } } end },
    { L("Big alert when something is missing"), 62988, function() return {
        name = L("Missing alert"), trigger = { type = "effect", scope = "boss", mode = "missing" },
        display = { type = "alert", alertFormat = L("{name} missing!") }, load = { combat = "in", bossOnly = true } } end },
    { L("Above heads: allies missing a buff"), 61771, function() return {
        name = L("Missing buff (above heads)"), trigger = { type = "effect", scope = "group", mode = "missing", effectType = "buff" },
        display = { type = "heads", iconSize = 36, showTimer = false, maxShown = 1 } } end },
    { L("Above heads: my buffs / heals on allies"), 61665, function() return {
        name = L("My buffs on allies"), trigger = { type = "effect", scope = "group", source = "me", effectType = "buff" },
        display = { type = "heads", iconSize = 32, maxShown = 3 } } end },
    { L("Group frames"), nil, function() return DT.Presets.GroupFrames() end },
    { L("On group frames: allies missing a buff"), 61771, function() return {
        name = L("Missing buff (group frames)"), trigger = { type = "effect", scope = "group", mode = "missing", effectType = "buff" },
        display = { type = "onframes", showTimer = false, maxShown = 2 } } end },
    { L("Weave strip (light attack weaving)"), nil, function() return DT.Presets.WeaveStrip() end },
    { L("Ability / proc timer"), 38541, function() return {
        name = L("Ability timer"), trigger = { type = "combat", combatSource = "me", duration = 10, showReady = true },
        display = { type = "icons", iconLabelFormat = "{name}" } } end },
    { L("My procs: set / synergy / passive cooldowns (like Cooldowns)"), 61459, function() return {
        name = L("My procs"), trigger = { type = "procs" },
        display = { type = "icons", iconSize = 48, iconLabelFormat = "" }, load = { combat = "any" } } end },
    { L("Resource bar (health, ultimate...)"), nil, function() return {
        name = L("Resource"), trigger = { type = "resource", unit = "target", powerType = "health" },
        display = { type = "bars", labelFormat = "{unit}", colorMode = "solid" } } end },
}

local function NewTrackerFlow()
    local choices = {}
    for _, tmpl in ipairs(TEMPLATES) do
        choices[#choices + 1] = { tmpl[1], tmpl[2] and GetAbilityIcon(tmpl[2]) or nil, function()
            local t = P.AddTracker(tmpl[3]())
            UI.selectedId = t.id
            UI.SelectTab(1)
            UI.Refresh()
        end }
    end
    choices[#choices + 1] = { L("Browse the preset library..."), nil, function() UI.SelectPage(2) end }
    UI.ShowChoices(L("New tracker"), L("Pick a starting point. Everything can be changed afterwards."), choices)
end
UI.NewTrackerFlow = NewTrackerFlow

------------------------------------------------------------------------------
-- Import / export
------------------------------------------------------------------------------

-- a copy without internal bookkeeping (JSON is for people / AI assistants to read and edit). A single
-- tracker drops its id; a bundle keeps them, since "Attach to" (position.anchorTo) refers to them.
local function ForJSON(t, keepId)
    local c = S.Compact(t)                 -- only what differs from the defaults
    c.id = keepId and t.id or nil
    for _, flag in ipairs(S.IMPORT_FLAGS) do c[flag] = nil end
    c.headsRestore, c.ownRestore = nil, nil
    return c
end

function UI.ExportTracker(t)
    UI.ShowExport(L("Export: <<1>>", t.name), DT.Serializer.Export("T", t), DT.Serializer.ToJSON(ForJSON(t)))
end

function UI.ExportAll()
    local list = {}
    for _, t in ipairs(P.ActiveTrackers()) do list[#list + 1] = ForJSON(t, true) end
    UI.ShowExport(L("Export all trackers"), DT.Serializer.Export("B", P.ActiveTrackers()), DT.Serializer.ToJSON({ trackers = list }))
end

local function ImportHyperTools(text)
    local trackers, notesOrErr = DT.HyperTools.Import(text)
    if not trackers then UI.Message(L("Import failed"), notesOrErr) return end
    UI.CloseOverlay()
    local added = P.AddTrackers(trackers)
    UI.selectedId = added[1] and added[1].id
    local body = L("Added <<1>> tracker(s) from HyperTools.", #added)
    if #notesOrErr > 0 then body = body .. "\n" .. table.concat(notesOrErr, "\n") end
    UI.Message(L("Imported from HyperTools"), body)
    UI.Refresh()
end

function UI.ImportFlow()
    UI.ShowImport(L("Import"), L("Paste a DebuffTracker or HyperTools export string (Ctrl+V): a tracker, a bundle, or a profile -- or tracker JSON (for example written by an AI assistant)."), function(text)
        if DT.HyperTools.LooksLike(text) then return ImportHyperTools(text) end
        local kind, value
        if DT.Serializer.LooksLikeJSON(text) then
            kind, value = DT.Serializer.ImportJSON(text)       -- written by hand or by an AI assistant
        else
            kind, value = DT.Serializer.Import(text)
        end
        if not kind then UI.Message(L("Import failed"), value) return end
        -- someone else's import markers (e.g. Cooldowns') must not make YOUR next import of that addon delete these
        local function Unmark(list)
            for _, t in pairs(list) do
                if type(t) == "table" then for _, flag in ipairs(S.IMPORT_FLAGS) do t[flag] = nil end end
            end
        end
        if kind == "T" then Unmark({ value }) elseif kind == "B" then Unmark(value)
        elseif kind == "P" and type(value.profile) == "table" and type(value.profile.trackers) == "table" then
            Unmark(value.profile.trackers)
        end
        UI.CloseOverlay()
        if kind == "T" then
            local t = P.AddTrackers({ value })[1]
            UI.selectedId = t and t.id
            UI.Message(L("Imported"), L("Added tracker \"<<1>>\".", t and t.name or "?"))
        elseif kind == "B" then
            local added = P.AddTrackers(value)
            UI.Message(L("Imported"), L("Added <<1>> trackers.", #added))
        elseif kind == "P" then
            local name = P.Create(value.name or L("Imported profile"))
            P.SV().profiles[name] = P.Repair(value.profile or {})
            UI.Message(L("Imported"), L("Created profile \"<<1>>\". Activate it on the Profiles page.", name))
        end
        UI.Refresh()
    end)
end

------------------------------------------------------------------------------
-- Tracker list (left column)
------------------------------------------------------------------------------

local listFilter = ""

-- Multi-select: "Select" mode (plain clicks tick rows) or Ctrl+click (add / remove) and Shift+click
-- (a range) at any time. Bulk actions: delete, on / off, export, duplicate.
UI.multi = {}               -- [trackerId] = true
UI.selectMode = false
local lastClicked
local shownIds = {}         -- ids in list order (after the filter), for Shift ranges

local function MultiCount() return U.Count(UI.multi) end
function UI.ClearSelection() UI.multi = {}; UI.selectMode = false end

local function KeyDown(fn) return type(fn) == "function" and fn() == true end

local function SelectedTrackers()
    local out = {}
    for _, t in ipairs(P.ActiveTrackers()) do
        if UI.multi[t.id] then out[#out + 1] = t end
    end
    return out
end
UI.SelectedTrackers = SelectedTrackers

local function OnRowClicked(id)
    local ctrl = KeyDown(IsControlKeyDown) or KeyDown(IsCommandKeyDown)
    local shift = KeyDown(IsShiftKeyDown)
    if shift and lastClicked then
        local a, b = U.IndexOf(shownIds, lastClicked), U.IndexOf(shownIds, id)
        if a and b then
            if a > b then a, b = b, a end
            for i = a, b do UI.multi[shownIds[i]] = true end
            UI.selectMode = true
        end
    elseif ctrl or UI.selectMode then
        -- the row being edited joins the selection when you start Ctrl-picking
        if not UI.selectMode and UI.selectedId and UI.selectedId ~= id then UI.multi[UI.selectedId] = true end
        UI.multi[id] = (not UI.multi[id]) or nil
        UI.selectMode = true
    else
        UI.multi = {}
    end
    lastClicked = id
    UI.selectedId = id
    UI.Refresh()
end

local function BulkDelete()
    local list = SelectedTrackers()
    if #list == 0 then return end
    UI.Confirm(L("Delete trackers"), L("Delete <<1>> selected tracker(s)? This can't be undone (export them first if unsure).", #list), function()
        for _, t in ipairs(list) do P.RemoveTracker(t.id) end
        UI.ClearSelection()
        UI.selectedId = nil
        UI.Refresh()
    end)
end
UI.BulkDelete = BulkDelete

local function BulkEnable(on)
    for _, t in ipairs(SelectedTrackers()) do t.enabled = on end
    DT.Engine.Rebuild()
    UI.Refresh()
end

local function BuildList(page, parent, height)
    local col = WM:CreateControl(nil, parent, CT_CONTROL)
    col:SetWidth(LIST_W)
    col:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    col:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, 0, 0)

    local header = W.Label(col, L("Trackers"), "ZoFontWinH4", { 0.85, 0.75, 0.45, 1 })
    header:SetAnchor(TOPLEFT, col, TOPLEFT, 0, 0)
    local selectBtn = W.FlatButton(col, 70, 22, L("Select"), function()
        UI.selectMode = not UI.selectMode
        if not UI.selectMode then UI.multi = {} end
        UI.Refresh()
    end, L("Pick several trackers for bulk actions (or Ctrl+click / Shift+click rows any time)"))
    selectBtn:SetAnchor(TOPRIGHT, col, TOPRIGHT, 0, 0)
    local count = W.Label(col, "", "ZoFontGameSmall", { 0.6, 0.6, 0.6, 1 }, TEXT_ALIGN_RIGHT)
    count:SetAnchor(RIGHT, selectBtn, LEFT, -8, 0)

    local search = W.Edit(col, LIST_W, nil, function() return listFilter end, nil, nil,
        { noRefresh = true, placeholder = L("Filter by name..."), onChange = function(text) listFilter = text; page.RefreshList() end })
    search:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 6)

    local scroll = W.ScrollContainer("DebuffTracker5_TrackerListScroll", col)
    scroll:SetAnchor(TOPLEFT, search, BOTTOMLEFT, 0, 6)
    scroll:SetAnchor(BOTTOMRIGHT, col, BOTTOMRIGHT, 0, -124)   -- room for the selection line + 2 button rows
    local content = scroll:GetNamedChild("ScrollChild")

    local list = W.NewList(content, LIST_W - 16, 44, function(p)
        local r = {}
        local row = WM:CreateControl(nil, p, CT_BUTTON)
        row:SetDimensions(LIST_W - 16, 40)
        row:SetMouseEnabled(true)
        r.control = row
        r.bg = W.Backdrop(row, { 0.1, 0.11, 0.13, 0.9 }, { 0.25, 0.27, 0.3, 1 }, 1)
        r.bg:SetAnchorFill()
        r.dot = W.Backdrop(row, { 0.3, 0.3, 0.3, 1 }, { 0, 0, 0, 0 }, 1)
        r.dot:SetDimensions(4, 40)
        r.dot:SetAnchor(LEFT, row, LEFT, 0, 0)
        r.icon = W.Texture(row, nil, 30, 30)
        r.icon:SetAnchor(LEFT, row, LEFT, 10, 0)
        -- tick shown in select mode
        r.box = W.Backdrop(row, { 0.08, 0.08, 0.08, 0.95 }, { 0.5, 0.5, 0.5, 1 }, 1)
        r.box:SetDimensions(16, 16)
        r.box:SetAnchor(BOTTOMRIGHT, r.icon, BOTTOMRIGHT, 4, 4)
        r.tick = W.Backdrop(r.box, C.GOLD, { 0, 0, 0, 0 }, 1)
        r.tick:SetAnchor(TOPLEFT, r.box, TOPLEFT, 3, 3)
        r.tick:SetAnchor(BOTTOMRIGHT, r.box, BOTTOMRIGHT, -3, -3)
        r.name = W.Label(row, "", "ZoFontGame")
        r.name:SetAnchor(TOPLEFT, r.icon, TOPRIGHT, 8, -2)
        r.name:SetDimensions(LIST_W - 110, 20)
        r.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        r.sub = W.Label(row, "", "ZoFontGameSmall", { 0.6, 0.6, 0.6, 1 })
        r.sub:SetAnchor(TOPLEFT, r.name, BOTTOMLEFT, 0, 0)
        r.sub:SetDimensions(LIST_W - 110, 16)
        r.sub:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        r.toggle = W.FlatButton(row, 40, 22, "", function()
            local t = P.Get(r.id)
            if t then t.enabled = not t.enabled; P.TrackerChanged(t); UI.Refresh() end
        end, L("Enable / disable"))
        r.toggle:SetAnchor(RIGHT, row, RIGHT, -6, 0)
        row:SetHandler("OnClicked", function()
            PlaySound(SOUNDS.DEFAULT_CLICK)
            OnRowClicked(r.id)
        end)
        row:SetHandler("OnMouseEnter", function() if UI.selectedId ~= r.id then r.bg:SetEdgeColor(0.6, 0.6, 0.6, 1) end end)
        row:SetHandler("OnMouseExit", function() if UI.selectedId ~= r.id then r.bg:SetEdgeColor(0.25, 0.27, 0.3, 1) end end)
        return r
    end)
    list.control:SetAnchor(TOPLEFT, content, TOPLEFT, 0, 0)

    local emptyList = W.Label(col, "", "ZoFontGameSmall", { 0.55, 0.55, 0.55, 1 }, TEXT_ALIGN_CENTER)
    emptyList:SetAnchor(TOP, scroll, TOP, 0, 20)
    emptyList:SetDimensions(LIST_W - 20, 40)

    local function Buttons(y, defs)
        local prev
        local made = {}
        local w = (LIST_W - (#defs - 1) * 6) / #defs
        for _, d in ipairs(defs) do
            local b = d.icon and W.IconButton(col, w, 28, d.icon, d[2], d[3], 18) or W.FlatButton(col, w, 28, d[1], d[2], d[3], d.color)
            if prev then b:SetAnchor(LEFT, prev, RIGHT, 6, 0)
            else b:SetAnchor(BOTTOMLEFT, col, BOTTOMLEFT, 0, y) end
            prev = b
            made[#made + 1] = b
        end
        return made
    end
    local normal = {}
    local function Keep(list) for _, b in ipairs(list) do normal[#normal + 1] = b end end
    Keep(Buttons(-68, {
        { L("+ New"), NewTrackerFlow, L("Create a tracker from a template") },
        { L("Duplicate"), function() local t = UI.Current(); if t then local c = P.AddTracker(S.Clone(t)); UI.selectedId = c.id; UI.Refresh() end end },
        { L("Delete"), function()
            local t = UI.Current()
            if t then UI.Confirm(L("Delete tracker"), L("Delete \"<<1>>\"? This can't be undone (export it first if unsure).", t.name),
                function() P.RemoveTracker(t.id); UI.selectedId = nil; UI.Refresh() end) end
        end },
    }))
    Keep(Buttons(-34, {
        { "", function() if UI.selectedId then P.MoveTracker(UI.selectedId, -1); UI.Refresh() end end, L("Move up (draw order and list order)"), icon = W.ARROW_UP },
        { "", function() if UI.selectedId then P.MoveTracker(UI.selectedId, 1); UI.Refresh() end end, L("Move down"), icon = W.ARROW_DOWN },
        { L("Import"), UI.ImportFlow, L("Paste an export string or tracker JSON") },
        { L("Export"), function() local t = UI.Current(); if t then UI.ExportTracker(t) end end, L("Share the selected tracker") },
        { L("All"), UI.ExportAll, L("Export every tracker in this profile as one string") },
    }))

    -- bulk actions (select mode / several picked)
    local bulk = {}
    local function KeepBulk(list) for _, b in ipairs(list) do bulk[#bulk + 1] = b end end
    local row1 = Buttons(-68, {
        { L("All shown"), function()
            for _, id in ipairs(shownIds) do UI.multi[id] = true end
            UI.selectMode = true
            UI.Refresh()
        end, L("Select every tracker in the list (after the filter)") },
        { L("None"), function() UI.multi = {}; UI.Refresh() end, L("Clear the selection") },
        { L("Copy from"), function()
            local from = UI.Current()
            local targets = {}
            for _, t in ipairs(SelectedTrackers()) do if not from or t.id ~= from.id then targets[#targets + 1] = t end end
            if not from or #targets == 0 then
                UI.Message(L("Copy from"), L("Open the tracker to copy from (click it last), and tick the trackers to copy it to."))
                return
            end
            UI.AskCopyLook(from, targets)
        end, L("Give the ticked trackers the look, the rules, or when it's active (combat, boss / trash fights, group, zones) of the tracker open in the editor") },
        { L("Delete"), BulkDelete, L("Delete the selected trackers"), color = { 1, 0.45, 0.45, 1 } },
    })
    KeepBulk(row1)
    local deleteBtn = row1[4]
    KeepBulk(Buttons(-34, {
        { L("On"), function() BulkEnable(true) end, L("Enable the selected trackers") },
        { L("Off"), function() BulkEnable(false) end, L("Disable the selected trackers") },
        { L("Export"), function()
            local list = SelectedTrackers()
            if #list > 0 then UI.ShowExport(L("Export <<1>> trackers", #list), DT.Serializer.Export("B", list)) end
        end, L("Share the selected trackers as one string") },
        { L("Copy"), function()
            local list = SelectedTrackers()
            for _, t in ipairs(list) do P.AddTracker(S.Clone(t)) end
            UI.ClearSelection()
            UI.Refresh()
        end, L("Duplicate the selected trackers") },
        { L("Done"), function() UI.ClearSelection(); UI.Refresh() end, L("Leave select mode") },
    }))
    local selLabel = W.Label(col, "", "ZoFontGameSmall", C.GOLD, TEXT_ALIGN_LEFT)
    selLabel:SetAnchor(BOTTOMLEFT, col, BOTTOMLEFT, 0, -102)
    selLabel:SetDimensions(LIST_W, 18)

    local function RefreshBulk()
        local n = MultiCount()
        local on = UI.selectMode or n > 1
        for _, b in ipairs(normal) do b:SetHidden(on) end
        for _, b in ipairs(bulk) do b:SetHidden(not on) end
        selLabel:SetHidden(not on)
        selLabel:SetText(L("<<1>> selected  -  click rows to tick them, Shift+click for a range", n))
        deleteBtn.label:SetText(L("Delete"))   -- the count is on the line above (four buttons share the row)
        selectBtn.label:SetText(on and L("Cancel") or L("Select"))
    end


    function page.RefreshList()
        local trackers = P.ActiveTrackers()
        local needle = U.Lower(U.Trim(listFilter))
        local shown = {}
        for _, t in ipairs(trackers) do
            if needle == "" or U.Lower(t.name):find(needle, 1, true) then shown[#shown + 1] = t end
        end
        shownIds = {}
        for i, t in ipairs(shown) do shownIds[i] = t.id end
        for id in pairs(UI.multi) do
            if not P.Get(id) then UI.multi[id] = nil end    -- deleted / other profile
        end
        local picking = UI.selectMode or MultiCount() > 1
        count:SetText(L("<<1>> in profile", #trackers))
        if #trackers == 0 then emptyList:SetText(L("No trackers yet."))
        elseif #shown == 0 then emptyList:SetText(L("Nothing matches the filter."))
        else emptyList:SetText("") end
        list:Set(shown, function(r, t)
            r.id = t.id
            r.icon:SetTexture(DT.Triggers.TrackerIcon(t))
            r.icon:SetDesaturation(t.enabled and 0 or 1)
            r.name:SetText(t.name)
            r.name:SetColor(t.enabled and 1 or 0.55, t.enabled and 1 or 0.55, t.enabled and 1 or 0.55, 1)
            local rt = DT.Engine.runtime[t.id]
            local live = rt and rt.realLoaded
            if rt and t.enabled and not rt.realLoaded and rt.realReason then
                r.sub:SetText("|cE0A060" .. L("Not active: <<1>>", rt.realReason) .. "|r")
            else
                r.sub:SetText(TypeSummary(t))
            end
            r.dot:SetCenterColor(live and 0.114 or 0.3, live and 0.62 or 0.3, live and 0.459 or 0.3, 1)
            r.toggle.label:SetText(t.enabled and L("On") or L("Off"))
            local sel = UI.selectedId == t.id
            local ticked = UI.multi[t.id] == true
            r.box:SetHidden(not picking)
            r.tick:SetHidden(not ticked)
            local lit = sel or ticked
            r.bg:SetEdgeColor(lit and C.GOLD[1] or 0.25, lit and C.GOLD[2] or 0.27, lit and C.GOLD[3] or 0.3, 1)
            r.bg:SetCenterColor(lit and 0.2 or 0.1, lit and 0.18 or 0.11, lit and 0.12 or 0.13, 0.95)
        end)
        content:SetHeight(list:Height() + 10)
        RefreshBulk()
    end
    return col
end

-- shared with the editor's tabs (UI/Tracker/*.lua)
UI.TrackerPage = { T = T, TR = TR, DS = DS, TriggerIndex = TriggerIndex }
local TP = UI.TrackerPage

------------------------------------------------------------------------------
-- Page
------------------------------------------------------------------------------

local TAB_NAMES = { L("Trigger"), L("Display"), L("Text & colors"), L("Conditions"), L("Load"), L("Position") }

function UI.BuildTrackersPage(page, control, width)
    local TAB_BUILDERS = { TP.BuildTriggerTab, TP.BuildDisplayTab, TP.BuildTextTab, TP.BuildConditionsTab, TP.BuildLoadTab,
        TP.BuildPositionTab }
    local listCol = BuildList(page, control, 0)
    local edW = width - LIST_W - 14

    local editor = WM:CreateControl(nil, control, CT_CONTROL)
    editor:SetAnchor(TOPLEFT, listCol, TOPRIGHT, 14, 0)
    editor:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 0, 0)

    local nameRow = W.Edit(editor, edW - 150, nil, function() return T().name end,
        function(v) local t = UI.Current(); if t and U.Trim(v) ~= "" then t.name = U.Trim(v) end end, L("Tracker name"))
    nameRow:SetAnchor(TOPLEFT, editor, TOPLEFT, 0, 0)
    local enabled = W.Checkbox(editor, 140, L("Enabled"), function() return T().enabled end, function(v) T().enabled = v end)
    enabled:SetAnchor(LEFT, nameRow, RIGHT, 12, 0)

    local tabs = {}
    local tabBar = WM:CreateControl(nil, editor, CT_CONTROL)
    tabBar:SetDimensions(edW, 32)
    tabBar:SetAnchor(TOPLEFT, nameRow, BOTTOMLEFT, 0, 8)
    local tabW = (edW - 5 * 4) / 6
    local panels = {}
    page.tab = 1
    local function SelectTab(i)
        page.tab = i
        for j, tb in ipairs(tabs) do
            local sel = j == i
            tb.bg:SetCenterColor(sel and C.GOLD_BG[1] or 0.1, sel and C.GOLD_BG[2] or 0.1, sel and C.GOLD_BG[3] or 0.11, 1)
            tb.bg:SetEdgeColor(sel and C.GOLD[1] or 0.3, sel and C.GOLD[2] or 0.3, sel and C.GOLD[3] or 0.3, 1)
            panels[j].scroll:SetHidden(not sel)
        end
        panels[i]:Layout()
    end
    UI.SelectTab = SelectTab
    for i, name in ipairs(TAB_NAMES) do
        local b = W.FlatButton(tabBar, tabW, 30, name, function() SelectTab(i) end)
        b:SetAnchor(TOPLEFT, tabBar, TOPLEFT, (i - 1) * (tabW + 4), 0)
        tabs[i] = b
    end

    local body = WM:CreateControl(nil, editor, CT_CONTROL)
    body:SetAnchor(TOPLEFT, tabBar, BOTTOMLEFT, 0, 10)
    body:SetAnchor(BOTTOMRIGHT, editor, BOTTOMRIGHT, 0, 0)
    for i, builder in ipairs(TAB_BUILDERS) do
        local panel = W.NewPanel(body, edW - 20)
        panel.scroll:SetAnchorFill()
        panel.scroll:SetHidden(true)
        builder(panel, edW - 30)
        panels[i] = panel
    end

    -- Empty state
    local empty = WM:CreateControl(nil, control, CT_CONTROL)
    empty:SetAnchor(TOPLEFT, listCol, TOPRIGHT, 14, 0)
    empty:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 0, 0)
    local emptyTitle = W.Label(empty, L("Build anything you want to track"), "$(BOLD_FONT)|24|soft-shadow-thick", C.GOLD, TEXT_ALIGN_CENTER)
    emptyTitle:SetAnchor(TOP, empty, TOP, 0, 120)
    local emptyText = W.Label(empty, L("Buffs, debuffs, missing effects, procs, cooldowns, health and ultimate --\nas bars, icons, text or big alerts, with rules, sounds and load conditions."),
        "ZoFontGame", { 0.75, 0.75, 0.75, 1 }, TEXT_ALIGN_CENTER)
    emptyText:SetAnchor(TOP, emptyTitle, BOTTOM, 0, 12)
    emptyText:SetDimensions(edW, 50)
    local b1 = W.Button(empty, 200, L("Create a tracker"), NewTrackerFlow)
    b1:SetAnchor(TOPRIGHT, emptyText, BOTTOM, -8, 20)
    local b2 = W.Button(empty, 200, L("Open the library"), function() UI.SelectPage(2) end)
    b2:SetAnchor(TOPLEFT, emptyText, BOTTOM, 8, 20)
    local b3 = W.Button(empty, 200, L("Import"), UI.ImportFlow)
    b3:SetAnchor(TOP, emptyText, BOTTOM, 0, 60)

    -- exactly one of editor / empty state is visible, decided before anything else can fail
    local function ShowEditorOrEmpty()
        local has = HasTracker()
        editor:SetHidden(not has)
        empty:SetHidden(has)
        return has
    end
    editor:SetHidden(true)
    function page.OnRefresh()
        local has = ShowEditorOrEmpty()
        U.SafeCall("editor: tracker list", page.RefreshList)
        if has then U.SafeCall("editor: tab layout", panels[page.tab].Layout, panels[page.tab]) end
    end
    function page.OnShow()
        if not UI.selectedId then
            local first = P.ActiveTrackers()[1]
            UI.selectedId = first and first.id
        end
        ShowEditorOrEmpty()
        SelectTab(page.tab or 1)
    end
end
