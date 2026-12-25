-- WDH_ZoneSets.lua
-- Window with the item sets that drop in the current zone
--
-- Sources:
--   LibSets (optional): all sets that drop in the zone (LibSets.GetSetIdsByDropZone).
--     A zone without sets of its own (delve, city ...) uses its parent zone.
--     Grouped by set type (drops, antiquities, crafted, dungeon, trial), each group can be
--     switched off; dungeon and trial sets only inside the instance (see GROUPS).
--   Own data: sets recorded in this zone (rec.sets of all sources), with count.
--     Without LibSets the window only lists these.
--   Set collection: unlocked pieces / all pieces of each set.
--   Difficulty: perfected sets only drop in veteran mode, so inside a normal instance they
--     are hidden; the dungeon and trial headings name the difficulty.
--
-- The window belongs to the HUD scenes (fragment), is hidden in combat and can be moved
-- in cursor mode. On/off and position are display settings (per character).
-- Events are only registered while the window is switched on.

local WDH = WhatDropsHere
local LibSets = LibSets  -- optional (OptionalDependsOn), loaded before this addon if installed
local WDH_STRINGS = WDH.L
local ZoneSets = {}
WDH.ZoneSets = ZoneSets

local EVENT_NS         = "WhatDropsHere_ZoneSets"
local MAX_LINES        = 20    -- sets listed, the rest as "+N more"
local PADDING          = 10
local INDENT           = 8     -- sets below their group heading
local LIBSETS_RETRY_MS = 2000  -- LibSets scans the sets after login, try again until it is done
local LIBSETS_RETRIES  = 15

local COLOR_COMPLETE   = ZO_ColorDef:New("88FF88")
local COLOR_INCOMPLETE = ZO_ColorDef:New("CCCCCC")
local COLOR_SEEN       = ZO_ColorDef:New("FFD966")
local COLOR_HINT       = ZO_ColorDef:New("999999")
local COLOR_HEADING    = ZO_ColorDef:New("C5C29E")

-- Fonts per row kind: keyboard, gamepad
local FONTS = {
    title    = { "ZoFontWinH3",   "ZoFontGamepad34" },
    subtitle = { "ZoFontWinH5",   "ZoFontGamepad22" },
    heading  = { "ZoFontWinH4",   "ZoFontGamepad27" },
    entry    = { "ZoFontGame",    "ZoFontGamepad22" },
    hint     = { "ZoFontGameSmall", "ZoFontGamepad18" },
}

local window, content, title, subtitle
local rowLabels = {}  -- label pool, one label per row
local inCombat = false
local retries  = 0

local function Settings()
    return WDH.Settings()
end

local function IsOn()
    return Settings().zoneSets
end

-- -----------------------------------------------------------------------------
-- Data
-- -----------------------------------------------------------------------------

-- LibSets is installed and has finished scanning the sets
local function LibSetsReady()
    return LibSets ~= nil and LibSets.checkIfSetsAreLoadedProperly()
end

-- Groups of the window, in display order, with their display setting.
-- LibSets lists dungeon, arena and trial sets also for the overland zone the instance lies in
-- (e.g. zoneIds = { dungeon, overland zone }). Those groups are therefore only shown inside
-- an instance: the current zone has sets of its own in LibSets and is not a top-level zone.
local GROUPS = {
    { key = "overland",  setting = "zoneSetsOverland" },
    { key = "antiquity", setting = "zoneSetsAntiquity" },
    { key = "crafted",   setting = "zoneSetsCrafted" },
    { key = "dungeon",  setting = "zoneSetsDungeon",  instanceOnly = true },
    { key = "trial",    setting = "zoneSetsTrial",    instanceOnly = true },
}
local GROUP_BY_KEY = {}
for i, g in ipairs(GROUPS) do g.order = i; GROUP_BY_KEY[g.key] = g end

-- LibSets set type -> group (built on first use, the constants come from LibSets).
-- Mythic items are single-piece sets from antiquities. Everything not listed (overland, Cyrodiil,
-- Imperial City, battlegrounds, class, special) counts as drops. Public dungeons drop the overland sets of their zone
-- (LibSets: setType OVERLAND, dropMechanic ..._PUBLIC_DUNGEON).
local groupBySetType
local function GroupOf(setId)
    if not groupBySetType then
        groupBySetType = {}
        local function map(setType, key) if setType then groupBySetType[setType] = key end end
        map(LIBSETS_SETTYPE_MYTHIC,                        "antiquity")
        map(LIBSETS_SETTYPE_CRAFTED,                       "crafted")
        map(LIBSETS_SETTYPE_DUNGEON,                       "dungeon")
        map(LIBSETS_SETTYPE_MONSTER,                       "dungeon")
        map(LIBSETS_SETTYPE_ARENA,                         "dungeon")
        map(LIBSETS_SETTYPE_SOLO_MONSTER,                  "dungeon")
        map(LIBSETS_SETTYPE_DAILYRANDOMDUNGEONANDICREWARD, "dungeon")
        map(LIBSETS_SETTYPE_TRIAL,                         "trial")
    end
    return GROUP_BY_KEY[groupBySetType[LibSets.GetSetType(setId)] or "overland"]
end

-- Sets dropping in zoneId according to LibSets, else in its parent zone.
-- Returns { [setId] = true }, the zone the list belongs to and whether the player is
-- inside an instance with sets of its own (dungeon, arena, trial), or nil.
local function LibSetsOfZone(zoneId)
    local parentId = GetParentZoneId(zoneId)
    local isSubZone = parentId and parentId ~= 0 and parentId ~= zoneId
    local sets = LibSets.GetSetIdsByDropZone(zoneId)
    if sets and next(sets) then return sets, zoneId, isSubZone end
    if isSubZone then
        sets = LibSets.GetSetIdsByDropZone(parentId)
        if sets and next(sets) then return sets, parentId, false end
    end
    return nil
end

-- Adds the set pieces recorded in zoneId (all sources) to counts[setId]
local function AddOwnSets(counts, zoneId)
    for _, rec in pairs(WDH.ZoneRecords(zoneId) or {}) do
        for setId, s in pairs(rec.sets or {}) do
            counts[setId] = (counts[setId] or 0) + s.n
        end
    end
end

-- Perfected sets (trials, arenas) only drop in veteran mode
local function IsPerfected(setId)
    local unperfected = GetItemSetUnperfectedSetId(setId)
    return unperfected ~= nil and unperfected ~= 0
end

-- Difficulty suffix for the headings of instance groups: " (Normal)", " (Veteran)", or ""
local DIFFICULTY_TEXT = {
    [DUNGEON_DIFFICULTY_NORMAL]  = "SETS_NORMAL",
    [DUNGEON_DIFFICULTY_VETERAN] = "SETS_VETERAN",
}

-- " 12/22" from the set collection (nothing for sets outside the collection)
local function CollectionText(setId)
    local total = GetNumItemSetCollectionPieces(setId)
    if not total or total == 0 then return "" end
    local unlocked = GetNumItemSetCollectionSlotsUnlocked(setId)
    local color = unlocked >= total and COLOR_COMPLETE or COLOR_INCOMPLETE
    return " " .. color:Colorize(string.format("%d/%d", unlocked, total))
end

-- Zone name and rows of the window: { text, kind = "heading" | "entry" | "hint" }
local function BuildRows()
    local settings = Settings()
    local zoneId = WDH.CurrentZoneId()
    local ready = LibSetsReady()
    local difficulty = GetCurrentZoneDungeonDifficulty()
    local normalMode = difficulty == DUNGEON_DIFFICULTY_NORMAL
    local libSets, listZoneId, inInstance
    if ready then libSets, listZoneId, inInstance = LibSetsOfZone(zoneId) end
    listZoneId = listZoneId or zoneId

    local counts = {}
    AddOwnSets(counts, zoneId)
    if listZoneId ~= zoneId then AddOwnSets(counts, listZoneId) end

    -- Without LibSets the sets cannot be sorted into groups: all found sets count as drops
    local entries = {}
    local function Add(setId, foundHere)
        local group = ready and GroupOf(setId) or GROUPS[1]
        if not settings[group.setting] then return end
        if group.instanceOnly and not (inInstance or foundHere) then return end
        if normalMode and not foundHere and IsPerfected(setId) then return end
        entries[#entries + 1] = { setId = setId, name = WDH.SetName(setId), group = group }
    end
    for setId in pairs(libSets or {}) do Add(setId, counts[setId] ~= nil) end
    for setId in pairs(counts) do
        if not (libSets and libSets[setId]) then Add(setId, true) end
    end
    table.sort(entries, function(a, b)
        if a.group.order ~= b.group.order then return a.group.order < b.group.order end
        return a.name < b.name
    end)

    local rows, lastGroup = {}, nil
    local function Row(text, kind) rows[#rows + 1] = { text = text, kind = kind } end
    for i = 1, math.min(#entries, MAX_LINES) do
        local e = entries[i]
        if e.group ~= lastGroup then
            local heading = WDH_STRINGS["SETS_GROUP_" .. zo_strupper(e.group.key)]
            if e.group.instanceOnly and inInstance and DIFFICULTY_TEXT[difficulty] then
                heading = string.format("%s (%s)", heading, WDH_STRINGS[DIFFICULTY_TEXT[difficulty]])
            end
            Row(COLOR_HEADING:Colorize(heading), "heading")
            lastGroup = e.group
        end
        local line = e.name .. CollectionText(e.setId)
        if counts[e.setId] then
            line = line .. "  " .. COLOR_SEEN:Colorize(string.format(WDH_STRINGS.SETS_SEEN, counts[e.setId]))
        end
        Row(line, "entry")
    end
    if #entries > MAX_LINES then
        Row(COLOR_HINT:Colorize(string.format(WDH_STRINGS.SETS_MORE, #entries - MAX_LINES)), "hint")
    end
    if #entries == 0 then Row(COLOR_HINT:Colorize(WDH_STRINGS.SETS_NONE), "hint") end
    if LibSets == nil then Row(COLOR_HINT:Colorize(WDH_STRINGS.SETS_NO_LIBSETS), "hint") end

    return WDH.ZoneName(listZoneId), rows
end

-- -----------------------------------------------------------------------------
-- Window
-- -----------------------------------------------------------------------------

local function FontOf(kind)
    return FONTS[kind][IsInGamepadPreferredMode() and 2 or 1]
end

local function UpdateVisibility()
    content:SetHidden(not IsOn() or inCombat)
end

local function RowLabel(i)
    local label = rowLabels[i]
    if not label then
        label = WINDOW_MANAGER:CreateControl("WhatDropsHere_ZoneSetsRow" .. i, content, CT_LABEL)
        label:SetColor(ZO_NORMAL_TEXT:UnpackRGBA())
        rowLabels[i] = label
    end
    return label
end

-- Rebuilds the window (only while it is switched on)
function ZoneSets:Refresh()
    if not window or not IsOn() then return end
    local zoneName, rows = BuildRows()

    -- Heading: zone name, followed by a smaller "Sets"
    -- (avoids German grammar like "Sets in Nördliches Elsweyr")
    title:SetFont(FontOf("title"))
    title:SetText(zoneName)
    subtitle:SetFont(FontOf("subtitle"))
    subtitle:SetText(WDH_STRINGS.SETS_SUBTITLE)
    local titleW, titleH = title:GetTextDimensions()
    local width  = titleW + INDENT + (subtitle:GetTextDimensions())
    local height = PADDING + titleH

    for i, row in ipairs(rows) do
        local label = RowLabel(i)
        label:SetFont(FontOf(row.kind))
        label:SetText(row.text)
        label:ClearAnchors()
        local gap = row.kind == "heading" and PADDING / 2 or 0
        local x = row.kind == "entry" and INDENT or 0
        label:SetAnchor(TOPLEFT, content, TOPLEFT, PADDING + x, height + gap)
        label:SetHidden(false)
        local w, h = label:GetTextDimensions()
        width  = math.max(width, x + w)
        height = height + gap + h
    end
    for i = #rows + 1, #rowLabels do rowLabels[i]:SetHidden(true) end

    window:SetDimensions(width + 2 * PADDING, height + PADDING)
end

-- Recorded data changed (loot saved, data reset)
function ZoneSets:Invalidate()
    self:Refresh()
end

local function RetryLibSets()
    if not IsOn() or LibSets == nil or LibSetsReady() or retries >= LIBSETS_RETRIES then return end
    retries = retries + 1
    zo_callLater(function()
        ZoneSets:Refresh()
        RetryLibSets()
    end, LIBSETS_RETRY_MS)
end

local function CreateWindow()
    local settings = Settings()
    window = WINDOW_MANAGER:CreateTopLevelWindow("WhatDropsHere_ZoneSetsWindow")
    window:SetClampedToScreen(true)
    window:SetMovable(true)
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, settings.zoneSetsX, settings.zoneSetsY)
    window:SetHandler("OnMoveStop", function()
        Settings().zoneSetsX, Settings().zoneSetsY = window:GetLeft(), window:GetTop()
    end)

    -- Everything visible sits in content, so that combat and "off" do not fight the scene fragment
    content = WINDOW_MANAGER:CreateControl("WhatDropsHere_ZoneSetsContent", window, CT_CONTROL)
    content:SetAnchorFill(window)

    local bg = WINDOW_MANAGER:CreateControlFromVirtual("WhatDropsHere_ZoneSetsBG", content, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(content)

    title = WINDOW_MANAGER:CreateControl("WhatDropsHere_ZoneSetsTitle", content, CT_LABEL)
    title:SetAnchor(TOPLEFT, content, TOPLEFT, PADDING, PADDING)
    title:SetColor(ZO_SELECTED_TEXT:UnpackRGBA())

    subtitle = WINDOW_MANAGER:CreateControl("WhatDropsHere_ZoneSetsSubtitle", content, CT_LABEL)
    subtitle:SetAnchor(BOTTOMLEFT, title, BOTTOMRIGHT, INDENT, -2)
    subtitle:SetColor(COLOR_HINT:UnpackRGBA())

    -- Only on the HUD (with and without mouse cursor), not in menus
    local fragment = ZO_HUDFadeSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

-- -----------------------------------------------------------------------------
-- Events
-- -----------------------------------------------------------------------------

local function OnZone()
    ZoneSets:Refresh()
end

local function OnCombatState(_, combat)
    inCombat = combat
    UpdateVisibility()
end

-- Registers the events only while the window is switched on, shows or hides it.
-- Call after loading and whenever the setting changes.
function ZoneSets:CheckEvents()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_ZONE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NS, EVENT_ITEM_SET_COLLECTION_UPDATED)

    local on = IsOn()
    window:SetMouseEnabled(on)
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_PLAYER_ACTIVATED, OnZone)
        EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_ZONE_CHANGED, OnZone)
        EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
        EVENT_MANAGER:RegisterForEvent(EVENT_NS, EVENT_ITEM_SET_COLLECTION_UPDATED, OnZone)
        inCombat = IsUnitInCombat("player")
        retries = 0
        self:Refresh()
        RetryLibSets()
    end
    UpdateVisibility()
end

-- -----------------------------------------------------------------------------
-- Interface
-- -----------------------------------------------------------------------------

-- Switches the window on or off (slash command, keybind, menu)
function ZoneSets:SetOn(on)
    Settings().zoneSets = on
    self:CheckEvents()
end

-- Global for the keybind (bindings.xml), as part of the addon table
function WDH.ToggleZoneSets()
    ZoneSets:SetOn(not IsOn())
end

-- Character settings were replaced (copied from another character)
function ZoneSets:ApplySettings()
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, Settings().zoneSetsX, Settings().zoneSetsY)
    self:CheckEvents()
end

function ZoneSets:Init()
    CreateWindow()
    self:CheckEvents()
end
