-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Minimap, round in a bronze ring or square in the border of our windows. The map pictures are our own copies of the tiles of the
-- current map, on a sheet that slides under the ring. The pins are read from the game's own
-- map, which other addons add theirs to, and from HarvestMap: nothing of theirs is changed.
-- Also here: the panels (minimap, quest list) that can be dragged by a bar.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local MEDIA = "BlackmoonHerald/media/"
local NAME = "BlackmoonHeraldMap"
local GAP_RIGHT, GAP_TOP = 10, 8 -- from the real corner of the screen, not of the central zone

-- Panels --------------------------------------------------------------------------------
local panels, unlocked = {}, false

-- place: puts the panel in its default place. A dragged panel keeps its upper right corner.
function HUD.PlacePanel(panel)
    local saved = HUD.sv.panelPos and HUD.sv.panelPos[panel.name]
    panel.root:ClearAnchors()
    if saved then
        panel.root:SetAnchor(TOPRIGHT, GuiRoot, TOPLEFT, saved[1], saved[2])
    else
        panel.place(panel.root)
    end
    if panel.onPlaced then panel.onPlaced() end
end

function HUD.NewPanel(name, w, h, place)
    local root = WM:CreateTopLevelWindow("BlackmoonHerald" .. name)
    root:SetDimensions(w, h)
    root:SetClampedToScreen(true)
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    root:SetDrawTier(DT_LOW)
    local fragment = ZO_HUDFadeSceneFragment:New(root)
    for _, sceneName in ipairs({ "hud", "hudui" }) do
        local scene = SCENE_MANAGER:GetScene(sceneName)
        if scene then scene:AddFragment(fragment) end
    end
    local panel = { name = name, root = root, place = place, fragment = fragment }
    function panel.Drop()
        HUD.sv.panelPos = HUD.sv.panelPos or {}
        HUD.sv.panelPos[name] = { zo_round(root:GetRight()), zo_round(root:GetTop()) }
        HUD.PlacePanel(panel)
    end
    function panel.Reset()
        if HUD.sv.panelPos then HUD.sv.panelPos[name] = nil end
        HUD.PlacePanel(panel)
    end
    local grip = WM:CreateControl("BlackmoonHerald" .. name .. "Grip", root, CT_CONTROL)
    grip:SetMouseEnabled(true)
    grip:SetDrawLayer(DL_OVERLAY)
    HUD.DressGrip(grip, "BlackmoonHerald" .. name .. "Grip", panel.Reset)
    grip:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            panel.dragging = true
            root:SetMovable(true)
            root:StartMoving()
        end
    end)
    grip:SetHandler("OnMouseUp", function()
        if not panel.dragging then return end
        panel.dragging = false
        root:StopMovingOrResizing()
        root:SetMovable(false)
        panel.Drop()
    end)
    grip:SetHidden(true)
    panel.grip = grip
    panels[name] = panel
    return panel
end

function HUD.EachPanel(run) for _, panel in pairs(panels) do run(panel) end end
function HUD.UnlockPanels(on) unlocked = on end
function HUD.ResetPanels()
    HUD.sv.panelPos = nil
    for _, panel in pairs(panels) do HUD.PlacePanel(panel) end
end

-- The bar shows while the mouse pointer is free and over the panel, and with /herald frames.
local function UpdateGrips()
    local pointer = SCENE_MANAGER:IsInUIMode()
    for _, panel in pairs(panels) do
        local over = not panel.root:IsHidden() and (panel.dragging
            or pointer and (MouseIsOver(panel.root) or not panel.grip:IsHidden() and MouseIsOver(panel.grip)))
        panel.grip:SetHidden(not (over or unlocked))
        if panel.wheel and panel.over ~= over then
            panel.over = over
            panel.root:SetMouseEnabled(over)
        end
    end
end

local function Guarded(key, updateName, func)
    return function(...)
        local ok, message = pcall(func, ...)
        if not ok then
            HUD.sv[key] = tostring(message):sub(1, 1200) -- the game can't save longer texts
            if updateName then EM:UnregisterForUpdate(updateName) end
        end
    end
end
HUD.Guarded = Guarded

function HUD.StartGrips()
    HUD.sv.panelError = nil
    EM:RegisterForUpdate("BlackmoonHeraldPanels", 100, Guarded("panelError", "BlackmoonHeraldPanels", UpdateGrips))
end

-- Map -----------------------------------------------------------------------------------
local OPENING = 406 / 512          -- the ring's opening, as a share of its picture
local WORLD_TO_VIEW = 210          -- widths of the opening that Tamriel would be wide at zoom 1
local LEAST, MOST = 1.2, 14        -- a map is this many openings wide
local RETIRED = 64                 -- how far a pin may be outside the ring before it is dropped

local map, ring, view, sheet, arrow, edge, ground
local tiles, pins, blobs, held = {}, {}, {}, {}
local mirrors = {} -- the outer tiles again, mirrored, past the end of the map
local ARROW_REACH = 0.78 -- how far from the middle the arrow may go, as a share of the radius
local onSheet = {} -- everything that is cut off at the ring
local size, radius, sheetW, sheetH = 0, 0, 1, 1
local lastX, lastY, lastHeading, pinX, pinY -- lastX, lastY: what is in the middle of the ring
local arrowX, arrowY = 0, 0
local pinsDirty, tilesFor = true, nil
local square, metres -- the shape, and how many metres wide the map is
local halos, usedHalos = {}, 0

-- One colour for each group member and for the companion, on the map and in the group frame.
local COMPANION_COLOUR = { 0.3, 0.95, 0.85 }
local MEMBER_COLOURS = { { 0.38, 0.66, 1 }, { 1, 0.6, 0.18 }, { 0.5, 0.92, 0.36 }, { 1, 0.5, 0.82 }, { 1, 0.92, 0.35 }, { 0.72, 0.52, 1 },
    { 0.78, 0.52, 0.32 }, { 0.62, 0.86, 1 }, { 0.75, 0.75, 0.3 }, { 1, 0.75, 0.62 }, { 0.45, 0.62, 0.45 }, { 0.95, 0.95, 0.95 } }
function HUD.UnitColour(unit)
    if not HUD.sv.groupColours then return end
    if unit == "companion" then return COMPANION_COLOUR end
    return MEMBER_COLOURS[tonumber(unit:match("^group(%d+)$") or "")]
end

local function NewTexture(parent, layer, level)
    map.count = (map.count or 0) + 1
    local t = WM:CreateControl(NAME .. "T" .. map.count, parent, CT_TEXTURE)
    t:SetMouseEnabled(false)
    t:SetDrawLayer(layer)
    t:SetDrawLevel(level)
    if parent == sheet or parent == view then
        onSheet[#onSheet + 1] = t
        if map.clipX and not square then t:SetCircularClip(map.clipX, map.clipY, radius) end
    end
    return t
end

-- The view cuts what is on it to its square only: each picture needs the circle itself.
local function Clip()
    if radius <= 0 then return end
    local x, y = view:GetCenter()
    if not x then return end
    if square then
        if map.clipX then
            map.clipX = nil
            view:ClearCircularClip()
            view:SetShapeType(SHAPE_BOX)
            for _, t in ipairs(onSheet) do t:ClearCircularClip() end
        end
        return
    end
    view:SetCircularClip(x, y, radius)
    view:SetShapeType(SHAPE_CIRCLE)
    map.clipX, map.clipY = x, y
    for _, t in ipairs(onSheet) do t:SetCircularClip(x, y, radius) end
end

local function WidthAtZoomOne()
    local widths = 6
    local _, _, w = GetUniversallyNormalizedMapInfo(GetCurrentMapId())
    if w and w > 0 then widths = w * WORLD_TO_VIEW end
    return zo_clamp(widths, 2.4, 9)
end

local function SheetSize()
    return zo_clamp(WidthAtZoomOne() * HUD.sv.mapZoom, LEAST, MOST) * radius * 2
end

local function LayMirrors(across, down)
    local w, h, used = across > 0 and sheetW / across or 0, down > 0 and sheetH / down or 0, 0
    for row = -1, across > 0 and down or -2 do
        for column = -1, across do
            local fromColumn, fromRow = zo_clamp(column, 0, across - 1), zo_clamp(row, 0, down - 1)
            if fromColumn ~= column or fromRow ~= row then
                used = used + 1
                local t = mirrors[used]
                if not t then
                    t = NewTexture(sheet, DL_BACKGROUND, 1)
                    mirrors[used] = t
                    HUD.Tone(t, "map_tile", { 0.75, 0.75, 0.75, 1 })
                end
                t:SetTexture(GetMapTileTexture(fromRow * across + fromColumn + 1))
                local flipX, flipY = fromColumn ~= column, fromRow ~= row
                t:SetTextureCoords(flipX and 1 or 0, flipX and 0 or 1, flipY and 1 or 0, flipY and 0 or 1)
                t:SetDimensions(w + 0.5, h + 0.5)
                t:ClearAnchors()
                t:SetAnchor(TOPLEFT, sheet, TOPLEFT, column * w, row * h)
                t:SetHidden(false)
            end
        end
    end
    for i = used + 1, #mirrors do mirrors[i]:SetHidden(true) end
end

local function LayTiles()
    local across, down = GetMapNumTiles()
    across, down = across or 0, down or 0
    local total = across * down
    sheetW = SheetSize()
    sheetH = across > 0 and sheetW * down / across or sheetW
    for i = 1, zo_max(total, #tiles) do
        local t = tiles[i]
        if i > total then
            t:SetHidden(true)
        else
            if not t then
                t = NewTexture(sheet, DL_BACKGROUND, 1)
                tiles[i] = t
                HUD.Tone(t, "map_tile", { 0.75, 0.75, 0.75, 1 })
            end
            local file = GetMapTileTexture(i)
            if t.file ~= file then
                t.file = file
                t:SetTexture(file)
            end
            local w, h = sheetW / across, sheetH / down
            t:SetDimensions(w + 0.5, h + 0.5)
            t:ClearAnchors()
            t:SetAnchor(TOPLEFT, sheet, TOPLEFT, ((i - 1) % across) * w, zo_floor((i - 1) / across) * h)
            t:SetHidden(false)
        end
    end
    LayMirrors(across, down)
    map.nodesOf, metres = nil, nil
    local ok, share = pcall(function()
        local zone, wx, wy, wz = GetUnitRawWorldPosition("player")
        return GetRawNormalizedWorldPosition(zone, wx + 10000, wy, wz) - GetRawNormalizedWorldPosition(zone, wx, wy, wz) -- of 100 metres
    end)
    if ok and share and share > 0 then metres = 100 / share end
    tilesFor = GetCurrentMapId()
    lastX, pinsDirty = nil, true
end

-- Pins ----------------------------------------------------------------------------------
local used, usedBlobs, usedHeld = 0, 0, 0

local function Show(t, file, x, y, w, level)
    if t.file ~= file then
        t.file = file
        t:SetTexture(file)
    end
    t:SetDimensions(w, w)
    t:SetDrawLevel(level)
    t:ClearAnchors()
    t:SetAnchor(CENTER, sheet, TOPLEFT, x * sheetW, y * sheetH)
    t:SetHidden(false)
end

local function Near(x, y, extra)
    local dx, dy = (x - pinX) * sheetW, (y - pinY) * sheetH
    local reach = (square and radius * 1.42 or radius) + RETIRED + (extra or 0)
    return dx * dx + dy * dy < reach * reach
end

local function AddPin(file, x, y, w, level, r, g, b, a)
    used = used + 1
    local t = pins[used]
    if not t then
        t = NewTexture(sheet, DL_BACKGROUND, 5)
        pins[used] = t
    end
    Show(t, file, x, y, w, level)
    t:SetColor(r or 1, g or 1, b or 1, a or 1)
    return t
end

-- A small frame around a pin, so that it stands out. pulse: a golden one that breathes slowly.
local function AddHalo(x, y, w, level, pulse)
    usedHalos = usedHalos + 1
    local t = halos[usedHalos]
    if not t then
        t = NewTexture(sheet, DL_BACKGROUND, 5)
        halos[usedHalos] = t
    end
    local file = pulse and "bar_ult" or "bar_ring"
    Show(t, MEDIA .. file .. ".dds", x, y, w, level)
    HUD.Tone(t, file, { 1.8, 1.65, 1.4, 1 })
    t:SetAlpha(1)
    t.pulse = pulse
end

-- Skyshards and lorebooks that are not found yet: our marks, the game's, or those of the two addons.
local function WantedPin(kind, pin)
    local shards, books = SkyShards, LoreBooks_Internal
    return HUD.IsFind(kind, pin) or not shards and kind == MAP_PIN_TYPE_SKYSHARD_SEEN
        or shards and shards.PINS_UNKNOWN and _G[shards.PINS_UNKNOWN] == kind
        or books and (books.PINS_UNKNOWN and _G[books.PINS_UNKNOWN] == kind or books.PINS_EIDETIC and _G[books.PINS_EIDETIC] == kind)
end
local CLOSE = 120 -- metres
local function IsClose(x, y)
    local px, py = GetMapPlayerPosition("player")
    local dx, dy = (x - px) * sheetW, (y - py) * sheetH
    local away = math.sqrt(dx * dx + dy * dy)
    return metres and away / sheetW * metres < CLOSE or not metres and away < radius * 0.6
end

-- Pins that stay visible on the ring's edge when their place is further away: the followed
-- quest, your waypoint, the group and your companion. area: only while its place is outside.
local function Hold(file, x, y, w, level, r, g, b, unit, area)
    usedHeld = usedHeld + 1
    local pin = held[usedHeld]
    if not pin then
        pin = { t = NewTexture(edge, DL_CONTROLS, 5) }
        held[usedHeld] = pin
    end
    if pin.file ~= file then
        pin.file = file
        pin.t:SetTexture(file)
    end
    pin.x, pin.y, pin.unit, pin.w, pin.area = x, y, unit, w, area
    if pin.cut then
        pin.cut = false
        pin.t:SetTextureCoords(0, 1, 0, 1)
    end
    pin.t:SetDimensions(w, w)
    pin.t:SetDrawLevel(level)
    -- A colour of its own needs a grey picture under it.
    local colour = unit and HUD.UnitColour(unit)
    if pin.grey ~= (colour ~= nil) then
        pin.grey = colour ~= nil
        pin.t:SetDesaturation(colour and 1 or 0)
    end
    if colour then r, g, b = colour[1], colour[2], colour[3] end
    pin.t:SetColor(r or 1, g or 1, b or 1, 1)
    pin.t:SetHidden(false)
end

-- The coloured circle of a quest's area. The game draws its own without a picture, so this is ours.
local function AddArea(x, y, across, colour)
    if not Near(x, y, across / 2) then return end
    usedBlobs = usedBlobs + 1
    local t = blobs[usedBlobs]
    if not t then
        t = NewTexture(sheet, DL_BACKGROUND, 2)
        blobs[usedBlobs] = t
    end
    Show(t, MEDIA .. "map_area.dds", x, y, zo_max(across, 26 * map.scale), 2)
    local r, g, b = 0.4, 0.9, 1
    if colour and colour.UnpackRGB then r, g, b = colour:UnpackRGB() end
    t:SetColor(r * HUD.sv.tone, g * HUD.sv.tone, b * HUD.sv.tone, 1)
end

-- The goals of your quests, from the list the game makes its own marks from. That list also has
-- goals past the end of this map, which the big map leaves out: those of the followed quest wait
-- on the ring's edge. False if there is no such list: then the marks of the big map are used.
local iconOf = { m_PinTag = {}, GetPinType = function(self) return self.kind end }
local function ReadQuests()
    local list = WORLD_MAP_QUEST_BREADCRUMBS
    if not (type(list) == "table" and list.GetSteps and ZO_MapPin.GetQuestIcon and ZO_MapPin.ASSISTED_PIN_TYPES and GetQuestPinTypeForTrackingLevel) then return false end
    local look = {}
    local function Goal(kind, x, y, across, door)
        local followed = ZO_MapPin.ASSISTED_PIN_TYPES[kind]
        if not (x and y) or x == 0 and y == 0 then return end
        if followed then look[#look + 1] = string.format("%d at %.3f %.3f, %d wide%s", kind, x, y, across, door and ", door" or "") end
        if not followed and (x < 0 or x > 1 or y < 0 or y > 1 or not Near(x, y)) and across == 0 then return end
        iconOf.kind, iconOf.m_PinTag.isBreadcrumb = kind, door
        local file = ZO_MapPin.GetQuestIcon(iconOf)
        if across > 0 then AddArea(x, y, across, followed and ZO_MAP_PIN_ASSISTED_COLOR or ZO_MAP_PIN_NORMAL_COLOR) end
        if not file then return end
        local w = (followed and 27 or 21) * map.scale
        if followed then
            Hold(file, x, y, w, 6, 1, 1, 1, nil, across > 0)
        elseif across == 0 then
            AddPin(file, x, y, w, 127)
        end
    end
    local shown = ZO_WorldMap_IsPinGroupShown(MAP_FILTER_QUESTS)
    for quest = 1, MAX_JOURNAL_QUESTS do
        local steps = list:GetSteps(quest)
        local tracking = steps and GetTrackingLevel(TRACK_TYPE_QUEST, quest)
        for _, goals in pairs(steps or {}) do
            for _, goal in pairs(goals) do
                local kind = GetQuestPinTypeForTrackingLevel(goal.pinType, tracking)
                if shown or ZO_MapPin.ASSISTED_PIN_TYPES[kind] then
                    if goal.insideCurrentMapWorld then
                        Goal(kind, goal.xLoc, goal.yLoc, (goal.areaRadius or 0) * 2 * sheetH, goal.isBreadcrumb)
                    end
                    if goal.symbolicState == QUEST_PIN_STATE_HAS_ADDITIONAL_SYMBOLIC_POSITION then
                        Goal(kind, goal.additionalSymbolicLocX, goal.additionalSymbolicLocY, 0)
                    end
                end
            end
        end
    end
    HUD.sv.questLook = string.format("map %d: %s", GetCurrentMapId(), #look > 0 and table.concat(look, "; ", 1, zo_min(#look, 6)) or "no goal of the followed quest")
    return true
end

-- The game renews the marks of shops and services, of world events and of the Alliance War only
-- while the big map is open. Until then its list still holds those of the map it last showed, such
-- as the town above a cave. So services are asked for here, and the others wait for the big map.
local LATE = { "WORLD_EVENT_UNIT_PIN_TYPES", "OBJECTIVE_PIN_TYPES", "SPAWN_OBJECTIVE_PIN_TYPES", "RETURN_OBJECTIVE_PIN_TYPES", "KEEP_PIN_TYPES", "DISTRICT_PIN_TYPES" }
local function IsLeftOver(kind)
    if kind == MAP_PIN_TYPE_LOCATION then return true end
    if map.bigMapShowed == GetCurrentMapId() then return false end
    for _, name in ipairs(LATE) do
        local kinds = ZO_MapPin[name]
        if kinds and kinds[kind] then return true end
    end
    return false
end

local function ReadServices()
    for i = 1, GetNumMapLocations() do
        if IsMapLocationVisible(i) then
            local file, x, y = GetMapLocationIcon(i)
            if file and file ~= "" and x >= 0 and x <= 1 and y >= 0 and y <= 1 and Near(x, y) then
                AddPin(file, x, y, 22 * map.scale, 49)
            end
        end
    end
end

local function ReadGamePins()
    local data = ZO_MapPin.PIN_DATA
    local ok, quests = true, false
    if not map.noQuests then
        ok, quests = pcall(ReadQuests)
        if not ok then map.noQuests, HUD.sv.mapQuestError, quests = true, tostring(quests):sub(1, 1200), false end
    end
    for _, pin in pairs(ZO_WorldMap_GetPinManager():GetActiveObjects()) do
        local kind = pin:GetPinType()
        local x, y = pin.normalizedX, pin.normalizedY
        if kind and kind ~= MAP_PIN_TYPE_PLAYER and not IsLeftOver(kind) and not HUD.OnlyOnBigMap(kind, pin) and x and y and not pin:IsUnit() and pin.validLocation ~= false
            and not (quests and ZO_MapPin.QUEST_PIN_TYPES and ZO_MapPin.QUEST_PIN_TYPES[kind]) then
            local info = data[kind] or {}
            local assisted = pin:IsAssisted()
            local across = pin.radius and pin.radius > 0 and pin.radius * 2 * sheetH or 0
            if across > 0 and pin.pinBlob then AddArea(x, y, across, pin.GetCenterColor and pin:GetCenterColor()) end
            local picture = pin.backgroundControl
            local file = picture and not picture:IsControlHidden() and picture:GetTextureFileName()
            if file and file ~= "" then
                local keep = assisted or kind == MAP_PIN_TYPE_PLAYER_WAYPOINT or kind == MAP_PIN_TYPE_RALLY_POINT or kind == MAP_PIN_TYPE_PING
                if keep or Near(x, y) then
                    local base = type(info.size) == "number" and info.size or 40
                    local w = zo_clamp(base * 0.62, 16, 30) * map.scale
                    local level = type(info.level) == "number" and zo_clamp(info.level, 1, 200) or 50
                    local r, g, b, a = picture:GetColor()
                    if keep then
                        Hold(file, x, y, w * 1.15, 5, r, g, b)
                        if info.isAnimated then
                            local l, rr, tt, bb = picture:GetTextureCoords()
                            held[usedHeld].t:SetTextureCoords(l, rr, tt, bb)
                            held[usedHeld].cut = true
                        end
                    else
                        if HUD.sv.mapFinds and WantedPin(kind, pin) and IsClose(x, y) then
                            level = 220
                            AddHalo(x, y, w * 2.325, 4 + level - 1, true)
                            if not HUD.IsInside(pin) then w = w * 1.5 end
                        end
                        AddPin(file, x, y, w, 4 + level, r, g, b, a)
                    end
                end
            end
        end
    end
end

-- HarvestMap's nodes: the kinds switched on in its map filters. With one of its spawn
-- filters on, only nodes that are really there to harvest.
local function ReadHarvestPins()
    local controller = Harvest and Harvest.pinController
    if not (controller and controller.pinTypeManagers) then return end
    -- HarvestMap's own "Display pins on mini map" decides.
    if Harvest.AreMinimapPinsVisible and not Harvest.AreMinimapPinsVisible() then return end
    local filtered = Harvest.IsMapSpawnFilterEnabled() or Harvest.IsMinimapSpawnFilterEnabled() or Harvest.IsWorldSpawnFilterEnabled()
    for kind, manager in pairs(controller.pinTypeManagers) do
        local cache, layout = manager.mapCache, manager.layout
        if cache and layout and layout.texture and manager.nodeId then
            local onlyThere = filtered and Harvest.HARVEST_NODES[kind]
            local chest = HUD.sv.mapChests and (kind == Harvest.CHESTS or kind == Harvest.TROVE)
            local r, g, b = 1, 1, 1
            if layout.tint then r, g, b = layout.tint:UnpackRGB() end
            if map.nodesOf ~= cache then map.nodesOf, map.nodes = cache, {} end
            for _, node in pairs(manager.nodeId) do
                if not onlyThere or cache.hasCompassPin[node] then
                    local spot = map.nodes[node]
                    if not spot then
                        local x, y = cache:GetLocal(node)
                        spot = { x or -9, y or -9 }
                        map.nodes[node] = spot
                    end
                    if Near(spot[1], spot[2]) then
                        if chest then AddHalo(spot[1], spot[2], 31 * map.scale, 41) end
                        AddPin(layout.texture, spot[1], spot[2], (chest and 27 or 19) * map.scale, chest and 42 or 40, r, g, b, 1)
                    end
                end
            end
        end
    end
end

local GROUP_PIN, LEADER_PIN = "EsoUI/Art/MapPins/UI-WorldMapGroupPip.dds", "EsoUI/Art/Compass/groupLeader.dds"
local function ReadUnits()
    if DoesUnitExist("companion") and HasActiveCompanion() then
        local x, y = GetMapPlayerPosition("companion")
        Hold("EsoUI/Art/MapPins/activeCompanion_pin.dds", x, y, zo_min(22, map.arrow * 0.9) * map.scale, 4, 1, 1, 1, "companion")
    end
    for i = 1, GetGroupSize() do
        local unit = GetGroupUnitTagByIndex(i)
        if unit and IsUnitOnline(unit) and not AreUnitsEqual(unit, "player") then
            local x, y, _, here = GetMapPlayerPosition(unit)
            if here then Hold(IsUnitGroupLeader(unit) and LEADER_PIN or GROUP_PIN, x, y, zo_min(24, map.arrow * 0.95) * map.scale, 4, 1, 1, 1, unit) end
        end
    end
end

local function RefreshPins()
    if not lastX then return end
    pinX, pinY, pinsDirty = lastX, lastY, false
    used, usedBlobs, usedHeld, usedHalos = 0, 0, 0, 0
    ReadGamePins()
    ReadServices()
    if not map.noHarvest then
        local ok, message = pcall(ReadHarvestPins)
        if not ok then map.noHarvest, HUD.sv.mapHarvestError = true, tostring(message) end
    end
    ReadUnits()
    for i = used + 1, #pins do pins[i]:SetHidden(true) end
    for i = usedHalos + 1, #halos do halos[i]:SetHidden(true) end
    for i = usedBlobs + 1, #blobs do blobs[i]:SetHidden(true) end
    for i = usedHeld + 1, #held do held[i].t:SetHidden(true) end
end

local function PlaceHeld(x, y)
    local limit = radius - 2
    for i = 1, usedHeld do
        local pin = held[i]
        if pin.unit then pin.x, pin.y = GetMapPlayerPosition(pin.unit) end
        local dx, dy = (pin.x - x) * sheetW, (pin.y - y) * sheetH
        local away = math.sqrt(dx * dx + dy * dy)
        local outside = away > limit
        if square then
            outside = zo_abs(dx) > limit or zo_abs(dy) > limit
            if outside then -- where the line from the arrow to the pin meets the border
                local ux, uy = dx - arrowX, dy - arrowY
                local k = 1
                if ux ~= 0 then k = zo_min(k, ((ux > 0 and limit or -limit) - arrowX) / ux) end
                if uy ~= 0 then k = zo_min(k, ((uy > 0 and limit or -limit) - arrowY) / uy) end
                dx, dy = arrowX + ux * zo_max(k, 0), arrowY + uy * zo_max(k, 0)
            end
        elseif outside then -- where the line from the arrow to the pin meets the ring
            local ux, uy = dx - arrowX, dy - arrowY
            local uu, au = ux * ux + uy * uy, arrowX * ux + arrowY * uy
            local room = limit * limit - arrowX * arrowX - arrowY * arrowY
            local k = (math.sqrt(zo_max(au * au + uu * room, 0)) - au) / zo_max(uu, 0.01)
            dx, dy = arrowX + ux * k, arrowY + uy * k
        end
        if not pin.dx or zo_abs(pin.dx - dx) > 0.2 or zo_abs(pin.dy - dy) > 0.2 then
            pin.dx, pin.dy = dx, dy
            pin.t:ClearAnchors()
            pin.t:SetAnchor(CENTER, edge, CENTER, dx, dy)
        end
        pin.t:SetAlpha(outside and 0.8 or pin.area and 0 or 1)
    end
end

-- Movement ------------------------------------------------------------------------------
-- The view stops at the end of the map and the arrow walks on, off the middle. Only in a
-- corner of the map, where the arrow would leave the ring, does the view go a bit further.
local function Middle(x, y)
    local halfX, halfY = zo_min(radius / sheetW, 0.5), zo_min(radius / sheetH, 0.5)
    local cx, cy = zo_clamp(x, halfX, 1 - halfX), zo_clamp(y, halfY, 1 - halfY)
    local dx, dy = (x - cx) * sheetW, (y - cy) * sheetH
    local away, reach = math.sqrt(dx * dx + dy * dy), radius * ARROW_REACH
    if away > reach then
        dx, dy = dx * reach / away, dy * reach / away
        cx, cy = x - dx / sheetW, y - dy / sheetH
    end
    return cx, cy, dx, dy
end

local function Follow()
    if map.root:IsHidden() then return end
    local x, y = GetMapPlayerPosition("player")
    local heading = GetPlayerCameraHeading() -- where the camera looks: that is where you will run
    if heading ~= lastHeading then
        lastHeading = heading
        arrow:SetTextureRotation(heading)
    end
    local dx, dy
    x, y, dx, dy = Middle(x, y)
    if zo_abs(dx - arrowX) > 0.12 or zo_abs(dy - arrowY) > 0.12 then
        arrowX, arrowY = dx, dy
        arrow:ClearAnchors()
        arrow:SetAnchor(CENTER, edge, CENTER, dx, dy)
        if lastX then PlaceHeld(lastX, lastY) end
    end
    if not lastX or zo_abs(x - lastX) * sheetW > 0.12 or zo_abs(y - lastY) * sheetH > 0.12 then
        lastX, lastY = x, y
        sheet:ClearAnchors()
        sheet:SetAnchor(TOPLEFT, view, CENTER, -x * sheetW, -y * sheetH)
        if map.clipX and not square then
            for _, t in ipairs(tiles) do t:SetCircularClip(map.clipX, map.clipY, radius) end
            for _, t in ipairs(mirrors) do t:SetCircularClip(map.clipX, map.clipY, radius) end
        end
        PlaceHeld(x, y)
        if pinX and (zo_abs(x - pinX) * sheetW > RETIRED * 0.7 or zo_abs(y - pinY) * sheetH > RETIRED * 0.7) then pinsDirty = true end
    end
end

-- The golden frame around what is close, breathing slowly.
local function Pulse()
    if usedHalos == 0 or map.root:IsHidden() then return end
    local light = 0.7 + 0.3 * math.sin(GetGameTimeSeconds() * 3.2)
    for i = 1, usedHalos do if halos[i].pulse then halos[i]:SetAlpha(light) end end
end

-- Your arrow: smaller the further the map is zoomed out, down to a size that still shows where
-- it points. Group and companion stay a little smaller than it.
local ARROW, ARROW_LEAST = 34, 22
local function SizeArrow()
    local near = zo_min((HUD.sv.mapZoom - 0.3) / 0.7, (sheetW / (radius * 2) - LEAST) / LEAST)
    map.arrow = ARROW_LEAST + (ARROW - ARROW_LEAST) * zo_clamp(near, 0, 1)
    arrow:SetDimensions(map.arrow * map.scale, map.arrow * map.scale)
end

-- Every half second: is this still the map we are on, and what is on it?
local slow = 0
local function Look()
    if ZO_WorldMap_IsWorldMapShowing() then
        map.bigMapShowed = GetCurrentMapId()
        return
    end
    if map.root:IsHidden() then return end
    if not DoesCurrentMapMatchMapForPlayerLocation() and SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
    end
    if tilesFor ~= GetCurrentMapId() then
        LayTiles()
        SizeArrow()
    end
    Clip()
    slow = slow + 1
    if pinsDirty or slow >= 2 then
        slow = 0
        Follow()
        RefreshPins()
        for i = 1, usedHeld do held[i].dx = nil end
    end
    if lastX then PlaceHeld(lastX, lastY) end
end

local function Resize()
    size = zo_clamp(HUD.sv.mapSize, 240, 700)
    square = HUD.sv.mapShape == "square"
    radius = square and size / 2 - HUD.BORDER or size * OPENING / 2
    map.scale = zo_clamp(size / 390, 0.8, 1.5)
    map.root:SetDimensions(size, size)
    ring:SetDimensions(size, size)
    ring:SetHidden(square)
    if square and not map.box then
        map.box = HUD.DressBorder(NAME .. "Box", map.root, { layer = DL_CONTROLS, level = 0, plain = true })
        map.box:SetAnchor(TOPLEFT, map.root, TOPLEFT, 0, 0)
        map.box:SetAnchor(BOTTOMRIGHT, map.root, BOTTOMRIGHT, 0, 0)
    end
    if map.box then map.box:SetHidden(not square) end
    if map.shapeText then map.shapeText:SetText(square and "Make it round" or "Make it square") end
    view:SetDimensions(radius * 2, radius * 2)
    LayTiles()
    SizeArrow()
end

local function Zoom(value)
    HUD.sv.mapZoom = zo_round(zo_clamp(value, 0.3, 4) * 100) / 100
    LayTiles()
    SizeArrow()
    Follow()
    RefreshPins()
    if lastX then PlaceHeld(lastX, lastY) end
end

-- Starts from the size that is shown: on a small map the saved zoom can lie below the least.
local function Wheel(delta)
    local shown = sheetW / (radius * 2)
    if delta < 0 and shown <= LEAST + 0.001 or delta > 0 and shown >= MOST - 0.001 then return end
    Zoom(shown / WidthAtZoomOne() * (delta > 0 and 1.2 or 1 / 1.2))
end

function HUD.OnZoomCommand(value)
    if map then Zoom(tonumber(value)) else HUD.sv.mapZoom = zo_round(zo_clamp(tonumber(value), 0.3, 4) * 100) / 100 end
end

-- HarvestMap's own choice, shown and changed in our settings window.
function HUD.HarvestOnMinimap(value)
    if not (Harvest and Harvest.AreMinimapPinsVisible and Harvest.SetMinimapPinsVisible) then return false end
    if value ~= nil then
        Harvest.SetMinimapPinsVisible(value)
        if map then RefreshPins() end
    end
    return Harvest.AreMinimapPinsVisible() and true or false
end

-- Everything here works at once, no reload.
function HUD.OnMapPart(key)
    HUD.sv[key] = not HUD.sv[key]
    if not map then return end
    RefreshPins()
    if lastX then PlaceHeld(lastX, lastY) end
    if key == "mapCoords" then HUD.LayFoot() end
    if key == "mapPlace" then
        HUD.PlacePanel(map)
        HUD.ShowPlace()
    end
end

function HUD.OnShapeCommand(shape)
    HUD.sv.mapShape = shape or HUD.sv.mapShape == "square" and "round" or "square"
    if not map then return end
    Resize()
    Clip()
    Follow()
    RefreshPins()
    HUD.PlacePanel(map)
end

function HUD.OnMapCommand(value)
    if value then
        HUD.sv.mapSize = zo_round(zo_clamp(tonumber(value), 240, 700))
        if map then
            Resize()
            HUD.LayFoot()
            HUD.PlacePanel(map)
            return
        end
        HUD.sv.map = true
    else
        HUD.sv.map = not HUD.sv.map
    end
    BlackmoonHerald.Reload()
end

-- The big map's border -------------------------------------------------------------------
-- Decoration around the game's own map, which keeps its place, size and pins.
local BAND, FRAME_RAIL = 17, 11.5 -- how far the border reaches out, and the rail on its outside
local border

-- The border of the game's windows (Windows.lua). The caller anchors
-- the frame, HUD.BORDER outside of what it surrounds. "at" is the place in the drawing order.
HUD.BORDER = BAND
HUD.CREST = 34 -- how far the wolf reaches over it
function HUD.DressBorder(name, parent, at)
    local frame = WM:CreateControl(name, parent, CT_CONTROL)
    frame:SetMouseEnabled(false)
    local made = 0
    local function Piece(file, coords, level, colour)
        made = made + 1
        local t = WM:CreateControl(name .. made, frame, CT_TEXTURE)
        t:SetTexture(MEDIA .. file .. ".dds")
        t:SetTextureCoords(unpack(coords))
        t:SetMouseEnabled(false)
        if at.tier then t:SetDrawTier(at.tier) end -- else its parent's
        t:SetDrawLayer(at.layer)
        t:SetDrawLevel(at.level + level)
        if colour then HUD.Tone(t, "map_line", colour) else HUD.Tone(t, file) end
        return t
    end
    -- One strip along a side, from "near" to "far" units inside the border's outer edge.
    local function Strips(file, level, near, far, across, down, colour)
        local whole = { 0, 1, 0, 1 }
        local t = Piece(file .. (across and "_h" or ""), across or whole, level, colour)
        t:SetAnchor(TOPLEFT, frame, TOPLEFT, near, near)
        t:SetAnchor(BOTTOMRIGHT, frame, TOPRIGHT, -near, far)
        t = Piece(file .. (across and "_h" or ""), across and { 0, 1, across[4], 0 } or whole, level, colour)
        t:SetAnchor(TOPLEFT, frame, BOTTOMLEFT, near, -far)
        t:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -near, -near)
        t = Piece(file .. (down and "_v" or ""), down or whole, level, colour)
        t:SetAnchor(TOPLEFT, frame, TOPLEFT, near, near)
        t:SetAnchor(BOTTOMRIGHT, frame, BOTTOMLEFT, far, -near)
        t = Piece(file .. (down and "_v" or ""), down and { down[2], 0, 0, 1 } or whole, level, colour)
        t:SetAnchor(TOPLEFT, frame, TOPRIGHT, -far, near)
        t:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -near, -near)
    end
    Strips("fr_flat", 0, 3, BAND, nil, nil, { 0.05, 0.043, 0.036, 1 })
    Strips("fr_flat", 1, BAND - 2, BAND, nil, nil, { 0.62, 0.43, 0.24, 1 })
    Strips("chat_edge", 2, 0, FRAME_RAIL, { 0, 1, 0, 13 / 16 }, { 0, 13 / 16, 0, 1 })
    local cx, cy, over = 63 / 64, 66 / 128, 3.5
    for _, c in ipairs({ { TOPLEFT, -over, -over, 0, cx, 0, cy }, { TOPRIGHT, over, -over, cx, 0, 0, cy },
        { BOTTOMLEFT, -over, over, 0, cx, cy, 0 }, { BOTTOMRIGHT, over, over, cx, 0, cy, 0 } }) do
        local corner = Piece("chat_corner", { c[4], c[5], c[6], c[7] }, 4)
        if at.leaves then -- the leaf lies on the very corner of the map
            corner:SetDrawTier(DT_HIGH)
            corner:SetDrawLayer(DL_OVERLAY)
        end
        corner:SetDimensions(63, 66.5)
        corner:SetAnchor(c[1], frame, c[1], c[2], c[3])
    end
    local crest
    if at.plain then -- the wolf would stand in the name of the place
        crest = Piece("chat_top", { 0, 192 / 256, 0, 24 / 32 }, 5)
        crest:SetDimensions(240, 30)
        crest:SetAnchor(BOTTOM, frame, TOP, 0, FRAME_RAIL)
    else
        crest = Piece("st_crest", { 0, 1, 0, 1 }, 6)
        crest:SetDimensions(240, 56)
        crest:SetAnchor(TOP, frame, TOP, 0, -HUD.CREST)
    end
    local foot = Piece("chat_top", { 0, 192 / 256, 24 / 32, 0 }, 5)
    foot:SetDimensions(240, 30)
    foot:SetAnchor(TOP, frame, BOTTOM, 0, -FRAME_RAIL)
    frame.crest, frame.foot = crest, foot
    return frame
end

-- The big map's frame, cut from the picture: carved corners, rails, crossed swords above
-- and below, a dragon on each side. All sizes are in units of that picture; "k" fits them to the map.
local PICTURE = { band = 71, inside = 8, arm = 256, swordsW = 336, swordsH = 104, dragonW = 192, dragonH = 600, rail = 512 }
local function DressWorldMap()
    local P, frame, made = PICTURE, WM:CreateControl("BlackmoonHeraldWorldMapFrame", ZO_WorldMap, CT_CONTROL), 0
    frame:SetMouseEnabled(false)
    -- Above the map's tiles, below its pins, which have levels of their own.
    local function Piece(file, level)
        made = made + 1
        local t = WM:CreateControl("BlackmoonHeraldWorldMapFrame" .. made, frame, CT_TEXTURE)
        t:SetTexture(MEDIA .. file .. ".dds")
        t:SetMouseEnabled(false)
        t:SetDrawLayer(DL_CONTROLS)
        t:SetDrawLevel(level)
        HUD.Tone(t, file)
        return t
    end
    -- x, y, w, h: from the frame's corner "at", inwards. l, r, t, b: the part of the file.
    local function Lay(piece, at, x, y, w, h, l, r, t, b)
        local right, low = at == TOPRIGHT or at == BOTTOMRIGHT, at == BOTTOMLEFT or at == BOTTOMRIGHT
        if right then l, r = r, l end
        if low then t, b = b, t end
        piece:SetTextureCoords(l, r, t, b)
        piece:SetDimensions(w, h)
        piece:ClearAnchors()
        piece:SetAnchor(at, frame, at, right and -x or x, low and -y or y)
    end
    local corners = {}
    for i, at in ipairs({ TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT }) do
        corners[i] = { at = at, h = Piece("map_rail_h", 2), v = Piece("map_rail_v", 2), armH = Piece("map_corner", 3), armV = Piece("map_corner", 3), brace = Piece("map_corner", 3) }
    end
    local above, below = Piece("map_swords", 4), Piece("map_swords", 4)
    local left, right = Piece("map_dragon", 5), Piece("map_dragon", 5)

    -- The name of the map that is open, on a plate that hangs from the blades. The game writes it only
    -- in the corner of the screen; the small window and gamepad mode have it above the map already.
    local sign = WM:CreateControl("BlackmoonHeraldWorldMapFrameName", frame, CT_LABEL)
    sign:SetColor(0.96, 0.8, 0.45, 1)
    sign:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    sign:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    sign:SetMaxLineCount(1)
    sign:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    sign:SetMouseEnabled(false)
    sign:SetDrawLayer(DL_CONTROLS)
    sign:SetDrawLevel(8)
    local board, face = WM:CreateControl("BlackmoonHeraldWorldMapFrameBoard", frame, CT_TEXTURE), Piece("chat_tab_on", 7)
    board:SetTexture(MEDIA .. "fr_flat.dds")
    board:SetMouseEnabled(false)
    board:SetDrawLayer(DL_CONTROLS)
    board:SetDrawLevel(6)
    board:SetColor(0.03, 0.025, 0.019, 0.96)
    face:SetTextureCoords(0, 104 / 128, 0, 52 / 64)
    face:SetAnchor(CENTER, sign, CENTER, 0, 0)
    board:SetAnchor(CENTER, sign, CENTER, 0, 0)
    local signK
    local function Name()
        if not signK then return end
        sign:SetDimensions(2000, 40 * signK)
        sign:SetText(ZO_WorldMap_GetMapTitle())
        local wide = zo_clamp(sign:GetTextWidth() + 20, 240 * signK, 620 * signK)
        sign:SetDimensions(wide, 40 * signK)
        face:SetDimensions(wide + 40 * signK, 44 * signK)
        board:SetDimensions(wide + 28 * signK, 34 * signK)
    end
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", Guarded("mapFrameError", nil, Name))
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapCampaignChanged", Guarded("mapFrameError", nil, Name))

    local lastW, lastH, lastFloors
    local function Layout()
        local w, h = ZO_WorldMap:GetDimensions()
        local buttons = ZO_WorldMapButtonsFloors_Keyboard
        local floors = buttons and not buttons:IsHidden() and not ZO_WorldMapButtons:IsHidden() or false
        if w == lastW and h == lastH and floors == lastFloors or w < 50 then return end
        lastW, lastH, lastFloors = w, h, floors
        local small = ZO_WorldMapTitleBar and not ZO_WorldMapTitleBar:IsHidden() or false
        local k = zo_clamp(zo_min(w, h) / 1167, 0.42, 1.25)
        -- In gamepad mode text stands right above and buttons right below the map: there a slim
        -- frame lies on its edge, without blades and dragons.
        local pad = HUD.IsPad()
        if pad then k = k * 0.55 end
        local out = pad and 0 or (P.band - P.inside) * k
        local named = HUD.sv.mapTitle and not pad and not small
        for _, piece in ipairs({ sign, board, face }) do piece:SetHidden(not named) end
        signK = named and k or nil
        if named then
            sign:SetFont(string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", zo_max(zo_round(27 * k), 16)))
            sign:ClearAnchors()
            sign:SetAnchor(CENTER, frame, TOP, 0, 90 * k)
            Name()
        end
        for _, piece in ipairs({ above, below, left, right }) do piece:SetHidden(pad) end
        frame:ClearAnchors()
        frame:SetAnchor(TOPLEFT, ZO_WorldMap, TOPLEFT, -out, -out)
        frame:SetAnchor(BOTTOMRIGHT, ZO_WorldMap, BOTTOMRIGHT, out, out)
        local W, H, arm, band = w + 2 * out, h + 2 * out, P.arm * k, P.band * k
        local cut, bandU, bandV = P.band / 256, P.band / 128, P.band / 128
        for i, c in ipairs(corners) do
            local across, down = W / 2 - arm, H / 2 - arm
            Lay(c.h, c.at, arm, 0, across, band, 0, zo_min(across / (P.rail * k), 1), 0, bandV)
            Lay(c.v, c.at, 0, arm, band, down, 0, bandU, 0, zo_min(down / (P.rail * k), 1))
            Lay(c.armH, c.at, 0, 0, arm, band, 0, 1, 0, cut)
            Lay(c.armV, c.at, 0, band, band, arm - band, 0, cut, cut, 1)
            Lay(c.brace, c.at, band, band, arm - band, arm - band, cut, 1, cut, 1)
            -- The small window has its title and buttons there; the large one its floor buttons.
            c.brace:SetHidden(pad or small or i == 4 and floors)
        end
        local sw, sh = P.swordsW * k, P.swordsH * k
        for i, piece in ipairs({ above, below }) do
            local low = i == 2
            -- In the small window the upper blades point outwards, to keep the title free.
            local turned = low or small
            piece:SetTextureCoords(0, P.swordsW / 512, turned and P.swordsH / 128 or 0, turned and 0 or P.swordsH / 128)
            piece:SetDimensions(sw, sh)
            piece:ClearAnchors()
            if low then
                piece:SetAnchor(BOTTOM, frame, BOTTOM, 0, 0)
            else
                piece:SetAnchor(TOP, frame, TOP, 0, small and band - sh or 0)
            end
        end
        local y = zo_max((H - P.dragonH * k) * 0.42, 205 * k)
        Lay(left, TOPLEFT, 0, y, P.dragonW * k, P.dragonH * k, 0, P.dragonW / 256, 0, P.dragonH / 1024)
        Lay(right, TOPRIGHT, 0, y, P.dragonW * k, P.dragonH * k, 0, P.dragonW / 256, 0, P.dragonH / 1024)
        -- The name of what the mouse points at stands below the blades.
        if ZO_WorldMapMouseoverName and ZO_WorldMapScroll and not pad then
            local under = not small and HUD.sv.mapFrame and (named and zo_round(112 * k - out) + 6 or 40) or 10
            ZO_WorldMapMouseoverName:ClearAnchors()
            ZO_WorldMapMouseoverName:SetAnchor(TOPLEFT, ZO_WorldMapScroll, TOPLEFT, 20, under)
            ZO_WorldMapMouseoverName:SetAnchor(TOPRIGHT, ZO_WorldMapScroll, TOPRIGHT, -20, under)
        end
    end
    frame.Layout = function() lastW = nil Layout() end
    frame:SetHandler("OnUpdate", Guarded("mapFrameError", nil, Layout)) -- only runs while the map is open
    frame.Layout()
    return frame
end

local function ShowBorder()
    border:SetHidden(not HUD.sv.mapFrame)
    ZO_WorldMapMapFrame:SetAlpha(HUD.sv.mapFrame and 0 or 1) -- the game's thin white line
end

local function InitBorder()
    HUD.sv.mapFrameError = nil
    if not ZO_WorldMap or not ZO_WorldMapMapFrame then return end
    border = DressWorldMap()
    ShowBorder()
    HUD.OnSwitch("mapFrame", function() ShowBorder() border.Layout() end)
end

function HUD.OnMapTitleCommand()
    HUD.sv.mapTitle = not HUD.sv.mapTitle
    if border then border.Layout() end
end

function HUD.OnMapFrameCommand()
    HUD.sv.mapFrame = not HUD.sv.mapFrame
    if border then
        ShowBorder()
        border.Layout()
    end
end

-- Bosses of delves and public dungeons, on the big map; the minimap reads its pins from there.
-- Most positions are in PlacesData.lua.
-- Every one was compared with gamemap.uesp.net and game-maps.com on 2026-12-30; what is below is
-- what the comparison changed: corrected places, bosses Destinations does not have, and doors.
-- A boss is "achievement:criterion". Maps by the name of their picture.
local BOSS_FIX = {
    bewan = { ["293:1"] = { 0.561, 0.210 } }, lothna = { [1] = { 0.600, 0.275 } },
    howlingsepulchersoverland = { ["895:1"] = { 0.878, 0.464 } }, ilthagsundertower = { [1] = { 0.157, 0.460 } },
    burriedsands = { [1] = { 0.695, 0.286 } }, molavar = { [1] = { 0.476, 0.367 } }, zthenganaz = { [1] = { 0.830, 0.330 } },
    torhamekhard_01 = { ["2004:1"] = { 0.636, 0.233 } }, torhamekhard_02 = { ["2004:1"] = { 0.636, 0.233 } },
    houseofembersoutside = { [1] = { 0.485, 0.272 } }, yldzuun = { [1] = { 0.771, 0.777 } }, minesofkhuras = { [1] = { 0.309, 0.180 } },
    crimsoncove = { ["1051:3"] = { 0.531, 0.340 } }, crimsoncove02 = { ["1051:3"] = { 0.531, 0.340 } },
    theunderroot = { [1] = { 0.305, 0.284 } }, pulklower = { [1] = { 0.786, 0.478 } }, obsidianscar = { ["378:6"] = { 0.579, 0.215 } },
    rkindaleftoutside = { ["1236:3"] = { 0.202, 0.336 } },
    oldorsiniummap07 = { ["1238:1"] = { 0.155, 0.648 } }, u46_base_lostvillage = { [1] = { 0.869, 0.313 } },
}
local BOSS_EXTRA = {
    u48_delve_sithis_crest_01 = { { 0.081, 0.309, "Whisper of the Sacred Stones" } },
    u48_ssl_delve_base_1 = { { 0.516, 0.467, "Lector Fenworine" } },
    u46_base_lotwc = { { 0.480, 0.580, "Riuzzan the Ravenous" } },
    u48_base_calindvalegardenspd = { { 0.218, 0.523, "The Tender and Ensnared Ogrim" }, { 0.445, 0.751, "The Stone Raiser" },
        { 0.603, 0.235, "Ux the Unmerciful" }, { 0.743, 0.443, "Infested Lurcher" }, { 0.642, 0.822, "Stone Gryphon" },
        { 0.556, 0.578, "Brooding Infernium (group event)" } },
    nchuleftdepths = { { 0.490, 0.417, "Nchuthand Far-Hurler" } },
    gloomreach5 = { { 0.267, 0.507, "Pythis the Betrayer" } },
    argentmine = { { 0.716, 0.253, "Magnar Child-Eater" } },
    u42_base_clawcave = { { 0.774, 0.703, "Scourgetail" } },
    ui_maps_u42_varenswall_ext = { { 0.615, 0.307, "Commander Hanhael" } },
    fearfang = { { 0.572, 0.473, "Sepilisk" } },
    molavar = { { 0.138, 0.756, "The Charnel Cage" }, { 0.526, 0.923, "Magdra Ibrai" } },
    haddock = { { 0.693, 0.484, "Grandmother Thunder" } },
    burriedsands = { { 0.230, 0.380, "The Swarming Tide" } },
    serpentsnest = { { 0.362, 0.781, "Hruzizolk the Progenitor Mantikora" } },
    exarchsstronghold = { { 0.513, 0.079, "Grothuska" }, { 0.145, 0.199, "Exarch Braadoth" } },
    ilthagsundertower02 = { { 0.551, 0.225, "Killraken" }, { 0.503, 0.293, "Uzka Trollfeeder" }, { 0.680, 0.387, "Vrauloch" } },
    cryptoftarishzizone = { { 0.429, 0.587, "Namsah the Fallen" }, { 0.249, 0.498, "The Glorious Coil and its followers" } },
    kardala = { { 0.782, 0.482, "Rajdara the Restless One" }, { 0.139, 0.551, "Mazar the Vengeful" }, { 0.180, 0.212, "Izrunath the Corruptor" } },
    hircineshaunt = { { 0.443, 0.181, "Iron Head" } },
    hrotacave = { { 0.318, 0.802, "Malinanta" }, { 0.252, 0.146, "Lecalus" } },
    predatorrise = { { 0.807, 0.368, "Split-Ear Tahuda" }, { 0.706, 0.685, "Quillmane" }, { 0.269, 0.324, "Kuzo the Thunderclaw" } },
    archonsgrove = { { 0.437, 0.615, "Seldine Second-Skin" } },
    traitorsvault01 = { { 0.133, 0.742, "Vessel of Worms" } },
    wastencoraldale = { { 0.701, 0.482, "Maeobet" } },
    u34_ghosthaven = { { 0.561, 0.438, "Commodore Malfairre" } },
    u34_ghosthavenbayint = { { 0.561, 0.438, "Commodore Malfairre" } },
    u30_oblivion_portal = { { 0.404, 0.217, "Outer ring boss" }, { 0.639, 0.285, "Outer ring boss" }, { 0.206, 0.600, "Outer ring boss" },
        { 0.769, 0.549, "Outer ring boss" }, { 0.551, 0.703, "Outer ring boss" }, { 0.243, 0.410, "Outer ring boss" },
        { 0.418, 0.434, "Salosuum" }, { 0.557, 0.486, "Salosuum" }, { 0.425, 0.544, "Salosuum" } },
    u30_oblivion_portal_boss = { { 0.735, 0.486, "Havocrel Duke of Storms" } },
}
-- Destinations marks a door as well where the boss is behind it on another map. Here is the
-- map the boss is really on; everywhere else its mark becomes a door.
local BOSS_ON = {
    ["1051:1"] = "crimsoncove02", ["1051:6"] = "crimsoncove02", ["1051:7"] = "crimsoncove02", ["2001:1"] = "kingshavenext",
    ["1239:1"] = "oldorsiniummap03", ["1239:2"] = "oldorsiniummap05", ["1239:3"] = "oldorsiniummap02", ["1239:4"] = "oldorsiniummap04",
    ["1239:5"] = "oldorsiniummap06", ["1238:1"] = "oldorsiniummap07", ["2442:5"] = "orcrestsewer", ["746:2"] = "quickwaterdepths",
    ["1236:1"] = "rkindaleftoutside", ["1236:2"] = "rkindaleftoutside", ["1236:3"] = "rkindaleftoutside", ["1236:4"] = "rkindaleftint01",
    ["1235:1"] = "rkindaleftint02", ["2287:1"] = "teethofsithis02b", ["2714:1"] = "labyrinthianb", ["2717:3"] = "labyrinthianb",
    ["2717:4"] = "labyrinthianb", ["2717:5"] = "labyrinthianb", ["2995:1"] = "zhgroupevent", ["2996:3"] = "u30_silenthalls_int01",
    ["2996:4"] = "u30_silenthalls_int01", ["2996:5"] = "u30_silenthalls_int02", ["2994:1"] = "u30_silenthalls_int02",
    ["3138:1"] = "u32_dreaded_refuge_int_base2", ["3274:3"] = "u34_hauntedsepulcherint", ["3274:4"] = "u34_shipwreckshoalsint",
    ["3282:3"] = "u34_ghosthaven", ["3282:4"] = "u34_ghosthaven", ["3282:5"] = "u34_ghosthaven", ["3283:1"] = "u34_tots_crypt_intt",
    ["3489:1"] = "u36_embervine", ["3659:4"] = "u38_underweave_heart", ["3659:3"] = "u38_underweave_process02",
    ["3659:5"] = "u38_underweave_process01",
}
-- Other floors of a dungeon: the boss is above or below this spot.
local BOSS_FLOORS, BOSS_LEFT_OUT, BOSS_ZONES, BOSS_SAME = {}, {}, {}, {
    u34_ghosthavenbayext = "u34_ghosthavenext", u34_ghosthavenbayint = "u34_ghosthaven" }
for name in ("torhamekhard_02 sharktoothgrotto1 traitorsvault02 traitorsvault03 traitorsvault04 desertwind hallsofregulation_2 pulkupper gloomreach gloomreach2 gloomreach2b gloomreach2c gloomreach3 gloomreach4"):gmatch("%S+") do BOSS_FLOORS[name] = true end
-- One place for four different maps: not to be trusted.
for name in ("moonlitcove02 moonlitcove03 moonlitcove04 moonlitcove05"):gmatch("%S+") do BOSS_LEFT_OUT[name] = true end
for name in ("alikr artaeum auridon ava_whole bangkorai coldharbour craglorn davonswatch deshaan eastmarch elsweyr glenumbra goldcoast grahtwood greenshade hewsbane malabaltor murkmire reapersmarch rivenspire shadowfen southernelsweyr stonefalls stormhaven summerset therift vvardenfell windhelm wrothgar westernskryim blackreach u28_blackreach reach blackwood u32deadlandszone u34_systreszone clockwork u36_galenisland u38_telvannipeninsula u38_apocrypha westwealdoverland u48_overland"):gmatch("%S+") do BOSS_ZONES[name] = true end

local BOSS_PIN, DOOR_PIN = "BlackmoonHerald_Boss", "BlackmoonHerald_BossDoor"
local bossTable, bossMap, bossList

local function MapKey(name)
    return (name:lower():gsub("^ui_map_", ""):gsub("_0$", ""):gsub("_base$", ""))
end

HUD.MapKey = MapKey

local function BossTable()
    if not bossTable then
        bossTable = {}
        for name, packed in pairs(HUD.PLACES and HUD.PLACES.champions or {}) do
            local entries = {}
            for x, y, id, number in packed:gmatch("(%d%d%d%d)(%d%d%d%d),(%d+),(%d+)") do entries[#entries + 1] = { x / 10000, y / 10000, tonumber(id), tonumber(number) } end
            bossTable[name] = entries
        end
    end
    return bossTable
end

-- Most achievements count for the whole account, so they can't say what this character did. Our own
-- list can: what the achievement gains while this character plays, what it is seen to defeat, and
-- what the player says with a click on the mark. sv.bossKills[character][boss] is true or, by a
-- click, false.
local function Kills()
    local all, id = HUD.sv.bossKills, GetCurrentCharacterId()
    if not all then
        all = {}
        HUD.sv.bossKills = all
    end
    if not all[id] then all[id] = {} end
    return all[id]
end

local function AccountDone(id, number)
    local _, completed, required = GetAchievementCriterion(id, number)
    return (required or 0) > 0 and completed >= required
end

-- Defeated by this character? If not: did some character of the account do it? And is it one of
-- those that only our own list can tell?
local function BossState(id, number)
    if not AccountDone(id, number) then return false, false, false end
    if GetAchievementPersistenceLevel(id) == ACHIEVEMENT_PERSISTENCE_CHARACTER then return true, false, false end
    local mine = Kills()[id .. ":" .. number]
    return mine or false, not mine, true
end

-- The bosses of a delve or public dungeon by its name, as { name, done }, for the progress window.
-- Found through the name of its map, and through achievements that speak of the dungeon.
-- cleared: the game says that this character has cleared the delve. The second answer is true when
-- one is known only from the account.
local bossTexts
local function Plain(text) return (zo_strformat("<<C:1>>", text or ""):lower():gsub("^the ", ""):gsub("[^%w]", "")) end
function HUD.DungeonBosses(dungeon, cleared)
    local name, list, seen, shared = Plain(dungeon), {}, {}, false
    if name == "" then return list end
    if not bossTexts then
        bossTexts = {}
        local known = {}
        for key, entries in pairs(BossTable()) do
            local plain = Plain((key:gsub("^u%d+_", "")))
            for _, entry in ipairs(entries) do
                local id = entry[3] .. ":" .. entry[4]
                local item = known[id]
                if not item then
                    local title, about = GetAchievementInfo(entry[3])
                    item = { id = entry[3], number = entry[4], text = Plain(title) .. " " .. Plain(about) .. " " .. Plain((GetAchievementCriterion(entry[3], entry[4]))), maps = {} }
                    known[id] = item
                    bossTexts[#bossTexts + 1] = item
                end
                item.maps[plain] = true
            end
        end
        table.sort(bossTexts, function(a, b) if a.id ~= b.id then return a.id < b.id end return a.number < b.number end)
    end
    for _, item in ipairs(bossTexts) do
        if item.maps[name] or #name >= 5 and item.text:find(name, 1, true) then
            local boss = GetAchievementCriterion(item.id, item.number)
            boss = zo_strformat("<<C:1>>", boss or "")
            -- A delve's line often only repeats the achievement.
            if boss ~= "" and not Plain(boss):find(name, 1, true) then
                local old, done, account = seen[boss], BossState(item.id, item.number)
                if not old then
                    old = { name = boss }
                    seen[boss] = old
                    list[#list + 1] = old
                end
                old.done, old.account = old.done or done, old.account or account
                if Kills()[item.id .. ":" .. item.number] == false then old.denied = true end
            end
        end
    end
    if cleared and #list == 1 and list[1].account and not list[1].denied then list[1].done = true end
    for _, boss in ipairs(list) do shared = shared or boss.account and not boss.done end
    return list, shared
end

-- Legion's Rest and Varen's Watch report the same map picture; only the name tells them apart.
local function SharedMap()
    local name = GetMapName():lower()
    if name:find("varen", 1, true) then return { { 0.634, 0.304, "Commander Hanhael" } } end
    if name:find("legion", 1, true) then return { { 0.374, 0.498, "Gilroy Vassinus" } } end
    return {}
end

-- Has this character cleared the delve whose map is open? That is a thing the game knows per character.
local function DelveCleared()
    local index = GetCurrentMapZoneIndex()
    if not index or index == 0 then return false end
    local name, zone = Plain(GetZoneNameByIndex(index)), GetZoneIndex(GetParentZoneId(GetZoneId(index)))
    if name == "" or not zone then return false end
    for poi = 1, GetNumPOIs(zone) do
        if Plain((GetPOIInfo(zone, poi))) == name then
            local kind, _, _, pin = GetPOIZoneCompletionType(zone, poi), GetPOIMapInfo(zone, poi)
            return pin == MAP_PIN_TYPE_POI_COMPLETE and (kind == ZONE_COMPLETION_TYPE_DELVES or kind == ZONE_COMPLETION_TYPE_GROUP_DELVES)
        end
    end
    return false
end

-- The bosses of the map that is open: { x, y, names, door, done, account, ids }.
local function Bosses()
    local file = GetMapTileTexture():match("([^/]+)%.dds$")
    local key = file and MapKey(file)
    local list, at = {}, {}
    if not key or BOSS_ZONES[key] or BOSS_LEFT_OUT[key] or GetMapType() >= MAPTYPE_WORLD then return list end
    local function Add(x, y, name, door, done, account, id, shared)
        local spot = string.format("%.2f %.2f %s", x, y, tostring(door or false))
        local boss = at[spot]
        if not boss then
            boss = { x = x, y = y, names = {}, ids = {}, idsOf = {}, door = door, done = true, shared = true }
            at[spot] = boss
            list[#list + 1] = boss
        end
        if id then
            boss.ids[#boss.ids + 1] = id
            boss.idsOf[name] = boss.idsOf[name] or {}
            table.insert(boss.idsOf[name], id)
        end
        boss.shared = boss.shared and shared or false
        boss.done, boss.account = boss.done and done or false, boss.account or account
        for _, known in ipairs(boss.names) do if known == name then return end end
        boss.names[#boss.names + 1] = name
    end
    if key == "u42_windcave" then
        for _, boss in ipairs(SharedMap()) do Add(boss[1], boss[2], boss[3]) end
        return list
    end
    local home = BOSS_SAME[key] or key
    local fixes = BOSS_FIX[home] or {}
    -- With Destinations' own boss marks on, only what it does not have.
    local theirs = HUD.Pins.Shown("DEST_PinSet_Champion") and HUD.Pins.Shown("DEST_PinSet_Champion_Done")
    for _, entry in ipairs(not theirs and BossTable()[home] or {}) do
        local id = entry[3] .. ":" .. entry[4]
        local name = GetAchievementCriterion(entry[3], entry[4])
        local fix = fixes[id] or fixes[1]
        local x, y = fix and fix[1] or entry[1], fix and fix[2] or entry[2]
        local door = BOSS_FLOORS[key] and "floor" or BOSS_ON[id] and BOSS_ON[id] ~= home and "door"
        -- In the Lion's Den one of the two marks is the way down.
        if home == "thelionsden" and id == "371:1" and x > 0.5 then door = "door" end
        if name and name ~= "" then
            local done, account, shared = BossState(entry[3], entry[4])
            Add(x, y, zo_strformat("<<C:1>>", name), door, done, account, id, shared)
        end
    end
    -- A delve with one boss: cleared means that this character defeated it.
    if #list == 1 and list[1].account and not list[1].done then
        local denied
        for _, id in ipairs(list[1].ids) do denied = denied or Kills()[id] == false end
        if not denied and DelveCleared() then list[1].done = true end
    end
    for _, boss in ipairs(BOSS_EXTRA[key] or {}) do Add(boss[1], boss[2], boss[3]) end
    return list
end

local BOSS_REACH = 45 -- metres: a boss that dies this near to a mark is the one of the mark
local function RefreshBosses()
    if not HUD.bossPins then return end
    HUD.Pins.Refresh(BOSS_PIN)
    HUD.Pins.Refresh(DOOR_PIN)
end

local function Remember(ids, value)
    local mine, new = Kills(), false
    for _, id in ipairs(ids) do
        if mine[id] ~= value then mine[id], new = value, true end
    end
    if new then RefreshBosses() end
end

-- A boss died. Its mark has its name; a delve's line often only repeats the achievement, there the place tells.
local function BossDied(name)
    if not DoesCurrentMapMatchMapForPlayerLocation() then return end
    local x, y = GetMapPlayerPosition("player")
    local best, distance = nil, zo_clamp(HUD.Pins.Share(BOSS_REACH) or 0.05, 0.01, 0.15)
    local plain, bosses = Plain(name), Bosses()
    if plain == "" then return end
    for _, boss in ipairs(bosses) do
        if #boss.ids > 0 and not boss.door then
            for known, ids in pairs(boss.idsOf) do
                if Plain(known):find(plain, 1, true) then return Remember(ids, true) end
            end
            local away = math.sqrt((boss.x - x) ^ 2 + (boss.y - y) ^ 2)
            if away < distance or #bosses == 1 then best, distance = boss, away end
        end
    end
    if best then Remember(best.ids, true) end
end

local function WatchBosses()
    if HUD.bossWatch then return end
    HUD.bossWatch = true
    -- What the achievements gain from now on was done by this character.
    -- With one character only, the account's list is also that of the character.
    local before, alone = {}, GetNumCharacters() == 1
    local function Gains(first)
        local new = {}
        for _, entries in pairs(BossTable()) do
            for _, entry in ipairs(entries) do
                local id = entry[3] .. ":" .. entry[4]
                if not before[id] and AccountDone(entry[3], entry[4]) then
                    before[id] = true
                    if alone and Kills()[id] == nil then Kills()[id] = true end
                    new[#new + 1] = id
                end
            end
        end
        if not first and #new > 0 then Remember(new, true) end
    end
    Gains(true)
    local gains = Guarded("bossError", nil, function() Gains(false) end)
    local function Soon()
        EM:UnregisterForUpdate(NAME .. "BossGains")
        EM:RegisterForUpdate(NAME .. "BossGains", 500, function()
            EM:UnregisterForUpdate(NAME .. "BossGains")
            gains()
        end)
    end
    EM:RegisterForEvent(NAME .. "BossGains", EVENT_ACHIEVEMENT_UPDATED, Soon)
    EM:RegisterForEvent(NAME .. "BossGains", EVENT_ACHIEVEMENT_AWARDED, Soon)

    -- Names of the bosses met, so that a death in the fight can be told from that of a common enemy.
    local met = {}
    local function Meet(unit)
        if DoesUnitExist(unit) and not IsUnitPlayer(unit) and (unit ~= "reticleover" or GetUnitDifficulty(unit) >= MONSTER_DIFFICULTY_DEADLY) then
            met[Plain(GetUnitName(unit))] = true
        end
    end
    EM:RegisterForEvent(NAME .. "BossMet", EVENT_RETICLE_TARGET_CHANGED, function() Meet("reticleover") end)
    EM:RegisterForEvent(NAME .. "BossMet", EVENT_BOSSES_CHANGED, function()
        for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do Meet("boss" .. i) end
    end)
    local died = Guarded("bossError", nil, BossDied)
    EM:RegisterForEvent(NAME .. "BossDead", EVENT_UNIT_DEATH_STATE_CHANGED, function(_, unit, dead)
        if dead and (unit == "reticleover" or unit:find("^boss%d")) and IsUnitInCombat("player") then
            Meet(unit)
            if met[Plain(GetUnitName(unit))] then died(GetUnitName(unit)) end
        end
    end)
    EM:RegisterForEvent(NAME .. "BossXp", EVENT_COMBAT_EVENT, function(_, _, _, _, _, _, _, _, name)
        if name and name ~= "" and met[Plain(name)] then died(name) end
    end)
    EM:AddFilterForEvent(NAME .. "BossXp", EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
end

-- A click on the mark of a boss that the account has defeated: this character did, or did not.
local function AllowClicks(name)
    local kinds = ZO_MapPin and ZO_MapPin.PIN_CLICK_HANDLERS and ZO_MapPin.PIN_CLICK_HANDLERS[MOUSE_BUTTON_INDEX_LEFT]
    if not kinds or not _G[name] then return end
    local function Tag(pin) return select(2, pin:GetPinTypeAndTag()) end
    local function Words(pin)
        local boss = Tag(pin)
        return string.format("%s: %s", boss.names[1] or "Boss", boss.done and "not defeated by this character" or "defeated by this character")
    end
    kinds[_G[name]] = { {
        name = Words,
        gamepadName = function(pins) return pins and #pins == 1 and pins[1].pin and (Tag(pins[1].pin).done and "Mark as not defeated" or "Mark as defeated") or "Change a boss mark" end,
        show = function(pin) local boss = Tag(pin) return boss.shared and not boss.door end,
        callback = Guarded("bossError", nil, function(pin) local boss = Tag(pin) Remember(boss.ids, not boss.done) end),
    } }
end

local function InitBosses()
    HUD.sv.bossError = nil
    if HUD.bossPins then return end
    HUD.bossPins = true
    local function Layer(pinType, doors)
        return Guarded("bossError", nil, function()
            if not HUD.sv.bosses then return end
            for _, boss in ipairs(Bosses()) do
                if (boss.door and true or false) == doors then HUD.Pins.Put(pinType, boss, boss.x, boss.y) end
            end
        end)
    end
    local tell = Guarded("bossError", nil, function(pin)
        local _, boss = pin:GetPinTypeAndTag()
        local head = boss.door == "door" and "Through here to the boss" or boss.door and "Boss on another floor" or boss.done and "Boss, defeated" or "Boss"
        HUD.Pins.Say(head, { 0.85, 0.66, 0.35 })
        for _, name in ipairs(boss.names) do HUD.Pins.Say(name, { 1, 1, 1 }) end
        if boss.door or not boss.shared then return end
        if not boss.done then HUD.Pins.Say("Defeated on your account, but not by this character as far as we know.", { 0.75, 0.72, 0.66 }, true) end
        HUD.Pins.Say(HUD.Words(boss.done and "Click if this character has not." or "Click if this character has."), { 0.75, 0.72, 0.66 }, true)
    end)
    HUD.Pins.Add(BOSS_PIN, { level = 46, size = 46, texture = function(pin)
        local _, boss = pin:GetPinTypeAndTag()
        return boss and boss.done and "/esoui/art/icons/poi/poi_groupboss_complete.dds" or "/esoui/art/icons/poi/poi_groupboss_incomplete.dds"
    end }, Layer(BOSS_PIN, false), tell)
    AllowClicks(BOSS_PIN)
    HUD.Pins.Add(DOOR_PIN, { level = 45, size = 34, texture = "/esoui/art/icons/poi/poi_delve_incomplete.dds" }, Layer(DOOR_PIN, true), tell)
end

function HUD.OnBossesCommand()
    HUD.sv.bosses = not HUD.sv.bosses
    if not HUD.bossPins then return end
    HUD.Pins.Refresh(BOSS_PIN)
    HUD.Pins.Refresh(DOOR_PIN)
end
HUD.TestBosses = Bosses

-- Clock at the foot of the ring: the real time, and what the sun does in Tamriel. A day there is
-- 20955 seconds; the moment of one noon and the length of the night are what players measured
-- (Tamriel Standard Time addons), as the game does not tell addons.
local DAY, NIGHT, A_NOON = 20955, 7200, 1398044126
local clock, coords
local function UpdateClock()
    local since = (GetTimeStamp() - A_NOON) % DAY
    local minutes = (12 * 60 + zo_floor(since / DAY * 1440)) % 1440
    local dark = zo_abs(since - DAY / 2) < NIGHT / 2
    local text = string.format("%s   |c%s%s %d:%02d|r", (GetTimeString():gsub("^(%d+:%d+):%d+", "%1")), dark and "8FA9D8" or "F0C35A", dark and "Night" or "Day", zo_floor(minutes / 60), minutes % 60)
    if clock.shown ~= text then
        clock.shown = text
        clock.label:SetText(text)
    end
end

-- A small plate with a line of text at the foot of the map.
local function NewPlate(name, root, width)
    local p = WM:CreateControl(NAME .. name, root, CT_CONTROL)
    p:SetDimensions(width, 30)
    p:SetMouseEnabled(false)
    local dark = NewTexture(p, DL_CONTROLS, 10)
    dark:SetTexture(MEDIA .. "fr_flat.dds")
    dark:SetColor(0.03, 0.025, 0.019, 0.95)
    dark:SetDimensions(width - 12, 22)
    dark:SetAnchor(CENTER, p, CENTER, 0, 0)
    local plate = NewTexture(p, DL_CONTROLS, 11)
    plate:SetTexture(MEDIA .. "chat_tab_on.dds")
    HUD.Tone(plate, "chat_tab_on")
    plate:SetTextureCoords(0, 104 / 128, 0, 52 / 64)
    plate:SetDimensions(width, 30)
    plate:SetAnchor(CENTER, p, CENTER, 0, 0)
    p.label = WM:CreateControl(NAME .. name .. "Text", p, CT_LABEL)
    p.label:SetFont("$(BOLD_FONT)|16|soft-shadow-thin")
    p.label:SetColor(0.93, 0.87, 0.72, 1)
    p.label:SetDimensions(width, 22)
    p.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    p.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    p.label:SetAnchor(CENTER, p, CENTER, 0, 1)
    p.label:SetMouseEnabled(false)
    p.label:SetDrawLayer(DL_TEXT)
    p.width = width
    function p:Fit(w, h) -- another size
        self.width = w
        self:SetDimensions(w, h)
        dark:SetDimensions(w - 12, h - 8)
        plate:SetDimensions(w, h)
    end
    return p
end

-- Where you stand, as the usual two numbers from 0 to 100 across and down the map.
local function UpdateCoords()
    if map.root:IsHidden() or ZO_WorldMap_IsWorldMapShowing() then return end
    local x, y = GetMapPlayerPosition("player")
    local text = string.format("%.1f, %.1f", x * 100, y * 100)
    if coords.shown ~= text then
        coords.shown = text
        coords.label:SetText(text)
    end
end

-- Clock and coordinates side by side, together in the middle.
function HUD.LayFoot()
    if HUD.sv.mapCoords and not coords then
        coords = NewPlate("Coords", map.root, 104)
        EM:RegisterForUpdate(NAME .. "Coords", 200, Guarded("coordsError", NAME .. "Coords", UpdateCoords))
    end
    local with = coords and HUD.sv.mapCoords
    if coords then coords:SetHidden(not with) end
    local s = zo_min(1, HUD.sv.mapSize / 290)
    local clockWidth, coordsWidth = clock and clock.width or 0, with and coords.width or 0
    local all = clockWidth + coordsWidth
    if clock then
        clock:SetScale(s)
        clock:ClearAnchors()
        clock:SetAnchor(BOTTOM, map.root, BOTTOM, (clockWidth - all) / 2 * s, -4)
    end
    if with then
        coords:SetScale(s)
        coords:ClearAnchors()
        coords:SetAnchor(BOTTOM, map.root, BOTTOM, (all - coordsWidth) / 2 * s, -4)
    end
end

-- The name of the place you are in, above the ring; under the clock where there is no room above.
-- First the city, delve or area, then in small letters the zone that it lies in.
local PLACE_ROOM = 48 -- what the plate may take, two lines high
local place
local function Named(name) return name and name ~= "" and zo_strformat("<<C:1>>", name) or nil end
local function WhereAmI()
    local zone, area = Named(GetPlayerActiveZoneName()), Named(GetPlayerActiveSubzoneName())
    local dungeon = GetMapContentType() == MAP_CONTENT_DUNGEON
    local city = not dungeon and GetMapType() == MAPTYPE_SUBZONE and Named(GetMapName()) or nil
    local parent = GetParentZoneId(GetZoneId(GetUnitZoneIndex("player")))
    parent = parent and parent ~= 0 and Named(GetZoneNameById(parent)) or nil
    local main = city or dungeon and zone or area or zone or Named(GetMapName()) or ""
    local list, seen = {}, { [main] = true }
    for _, name in ipairs({ area or main, zone or main, parent or main }) do
        if not seen[name] and #list < 2 then
            seen[name] = true
            list[#list + 1] = name
        end
    end
    return main, table.concat(list, ", ")
end

local function MakePlace()
    place = NewPlate("Place", map.root, 200)
    place.label:SetFont("$(ANTIQUE_FONT)|20|soft-shadow-thick")
    place.label:SetColor(0.96, 0.8, 0.45, 1)
    place.label:SetMaxLineCount(1)
    place.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    local small = WM:CreateControl(NAME .. "PlaceZone", place, CT_LABEL)
    small:SetFont("$(BOLD_FONT)|14|soft-shadow-thin")
    small:SetColor(0.8, 0.75, 0.64, 1)
    small:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    small:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    small:SetMaxLineCount(1)
    small:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    small:SetMouseEnabled(false)
    small:SetDrawLayer(DL_TEXT)
    place.small = small
end

local function ShowPlace()
    if map.root:IsHidden() or ZO_WorldMap_IsWorldMapShowing() then return end
    local on = HUD.sv.mapPlace
    local s = zo_min(1, HUD.sv.mapSize / 290)
    if on then
        if not place then MakePlace() end
        local main, more = WhereAmI()
        if place.main ~= main or place.more ~= more or place.scale ~= s or place.size ~= HUD.sv.mapSize then
            place.main, place.more, place.scale, place.size = main, more, s, HUD.sv.mapSize
            local two, most = more ~= "", HUD.sv.mapSize / s
            place.label:SetDimensions(2000, 24)
            place.small:SetDimensions(2000, 18)
            place.label:SetText(main)
            place.small:SetText(more)
            local wide = zo_clamp(zo_max(place.label:GetTextWidth(), two and place.small:GetTextWidth() or 0) + 44, 120, most)
            place:Fit(wide, two and 46 or 32)
            place.label:SetDimensions(wide - 24, 24)
            place.small:SetDimensions(wide - 24, 18)
            place.label:ClearAnchors()
            place.label:SetAnchor(TOP, place, TOP, 0, 4)
            place.small:ClearAnchors()
            place.small:SetAnchor(TOP, place, TOP, 0, 24)
            place:SetScale(s)
            place.high = nil
        end
        place:SetHidden(main == "")
    elseif place then
        place:SetHidden(true)
    end
    -- Above the ring, unless the map was dragged up to the edge of the screen.
    local above = not (HUD.sv.panelPos and HUD.sv.panelPos.Map) or map.root:GetTop() >= PLACE_ROOM * s - 2
    if place and place.high ~= above then
        place.high = above
        place:ClearAnchors()
        if above then place:SetAnchor(BOTTOM, map.root, TOP, 0, 0) else place:SetAnchor(TOP, map.root, BOTTOM, 0, -2) end
    end
    local below = on and not above and PLACE_ROOM * s or 0
    if map.below ~= below then
        map.below = below
        if HUD.questPanel then HUD.PlacePanel(HUD.questPanel) end -- the quest page hangs under it
    end
end

local function AddClock(root)
    if not HUD.sv.clock then return end
    clock = NewPlate("Clock", root, 172)
    HUD.clockOnMap = true
    EM:RegisterForUpdate(NAME .. "Clock", 1000, Guarded("clockError", NAME .. "Clock", UpdateClock))
end

-- Under the drag bar while the mouse is free and over the map: round or square.
local function AddShapeButton()
    local b = WM:CreateControl(NAME .. "Shape", map.grip, CT_CONTROL)
    b:SetDimensions(150, 28)
    b:SetAnchor(TOP, map.grip, BOTTOM, 0, 4)
    b:SetMouseEnabled(true)
    b:SetDrawLayer(DL_OVERLAY)
    local plate = WM:CreateControl(NAME .. "ShapePlate", b, CT_TEXTURE)
    plate:SetTexture(MEDIA .. "chat_tab_on.dds")
    HUD.Tone(plate, "chat_tab_on")
    plate:SetTextureCoords(0, 104 / 128, 0, 52 / 64)
    plate:SetAnchor(TOPLEFT, b, TOPLEFT, 0, 0)
    plate:SetAnchor(BOTTOMRIGHT, b, BOTTOMRIGHT, 0, 0)
    plate:SetMouseEnabled(false)
    plate:SetDrawLayer(DL_OVERLAY)
    local text = WM:CreateControl(NAME .. "ShapeText", b, CT_LABEL)
    text:SetFont("$(BOLD_FONT)|16|soft-shadow-thin")
    text:SetColor(0.93, 0.87, 0.72, 1)
    text:SetDimensions(150, 22)
    text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    text:SetAnchor(CENTER, b, CENTER, 0, 1)
    text:SetMouseEnabled(false)
    text:SetDrawLayer(DL_OVERLAY)
    text:SetDrawLevel(5)
    map.shapeText = text
    b:SetHandler("OnMouseUp", Guarded("mapError", nil, function(_, _, inside) if inside then HUD.OnShapeCommand() end end))
end

function HUD.InitMinimap()
    -- Once everything is loaded, so that Destinations is there.
    EM:RegisterForEvent(NAME .. "Bosses", EVENT_PLAYER_ACTIVATED, function()
        EM:UnregisterForEvent(NAME .. "Bosses", EVENT_PLAYER_ACTIVATED)
        Guarded("bossError", nil, InitBosses)()
        Guarded("bossError", nil, WatchBosses)()
        Guarded("placeError", nil, HUD.InitPlaces)()
        -- The game lays out marks when the map changes. After /reloadui that has already happened, and
        -- ours came too late for it: they would be missing until the next change of the map.
        local draw = Guarded("bossError", nil, function()
            RefreshBosses()
            if HUD.RefreshPlaces then HUD.RefreshPlaces() end
        end)
        draw()
        zo_callLater(draw, 1500) -- again when the map is surely that of the player
    end)
    Guarded("mapFrameError", nil, InitBorder)()
    HUD.sv.mapError, HUD.sv.mapHarvestError, HUD.sv.mapQuestError, HUD.sv.clockError, HUD.sv.coordsError, HUD.sv.placeNameError = nil, nil, nil, nil, nil, nil
    if not HUD.sv.map then return end
    map = HUD.NewPanel("Map", 390, 390, function(root)
        root:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -GAP_RIGHT - (HUD.layout and HUD.layout.inset or 0), GAP_TOP + (HUD.sv.mapPlace and PLACE_ROOM * zo_min(1, HUD.sv.mapSize / 290) or 0))
    end)
    HUD.mapPanel = map
    local root = map.root
    view = WM:CreateControl(NAME .. "View", root, CT_SCROLL)
    view:SetAnchor(CENTER, root, CENTER, 0, 0)
    view:SetMouseEnabled(false)
    ground = NewTexture(view, DL_BACKGROUND, 0) -- past the edge of the map
    ground:SetTexture(MEDIA .. "fr_flat.dds")
    ground:SetColor(0.02, 0.017, 0.013, 1)
    local stone = NewTexture(view, DL_BACKGROUND, 0)
    stone:SetTexture(MEDIA .. "quest_page.dds")
    stone:SetTextureCoords(0.2, 0.8, 0.2, 0.8)
    HUD.Tone(stone, "map_stone")
    stone:SetAnchor(TOPLEFT, view, TOPLEFT, 0, 0)
    stone:SetAnchor(BOTTOMRIGHT, view, BOTTOMRIGHT, 0, 0)
    ground:SetAnchor(TOPLEFT, view, TOPLEFT, 0, 0)
    ground:SetAnchor(BOTTOMRIGHT, view, BOTTOMRIGHT, 0, 0)
    sheet = WM:CreateControl(NAME .. "Sheet", view, CT_CONTROL)
    sheet:SetDimensions(1, 1)
    sheet:SetAnchor(TOPLEFT, view, CENTER, 0, 0)
    ring = NewTexture(root, DL_CONTROLS, 1)
    ring:SetTexture(MEDIA .. "map_ring.dds")
    HUD.Tone(ring, "map_ring")
    ring:SetAnchor(CENTER, root, CENTER, 0, 0)
    edge = WM:CreateControl(NAME .. "Edge", root, CT_CONTROL)
    edge:SetDimensions(1, 1)
    edge:SetAnchor(CENTER, root, CENTER, 0, 0)
    map.arrow = 34
    arrow = NewTexture(edge, DL_CONTROLS, 8)
    arrow:SetTexture("EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds")
    arrow:SetAnchor(CENTER, edge, CENTER, 0, 0)
    map.grip:SetAnchor(TOP, root, TOP, 0, 66)
    map.onPlaced = Clip
    map.wheel = true
    root:SetHandler("OnMouseWheel", function(_, delta) Wheel(delta) end)
    root:SetHandler("OnRectChanged", Clip)

    AddClock(root)
    AddShapeButton()
    Resize()
    HUD.LayFoot()
    HUD.PlacePanel(map)
    HUD.StartGrips()
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", Guarded("mapError", nil, function()
        if not ZO_WorldMap_IsWorldMapShowing() then LayTiles() end
    end))
    for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_SCREEN_RESIZED }) do
        EM:RegisterForEvent(NAME, event, Guarded("mapError", nil, function()
            HUD.PlacePanel(map)
            tilesFor = nil
        end))
    end
    HUD.OnSwitch("map", function()
        HUD.PlacePanel(map)
        tilesFor = nil
    end)
    HUD.ShowPlace = Guarded("placeNameError", NAME .. "Place", ShowPlace)
    EM:RegisterForUpdate(NAME .. "Place", 500, HUD.ShowPlace)
    EM:RegisterForUpdate(NAME .. "Follow", 16, Guarded("mapError", NAME .. "Follow", Follow))
    EM:RegisterForUpdate(NAME .. "Pulse", 50, Guarded("mapError", NAME .. "Pulse", Pulse))
    EM:RegisterForUpdate(NAME .. "Look", 500, Guarded("mapError", NAME .. "Look", Look))
end
