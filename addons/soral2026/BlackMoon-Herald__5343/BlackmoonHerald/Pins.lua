-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Marks on the game's map and on its compass, without any library. The map has its own way to take
-- marks of addons; the compass has none, so ours are small pictures of our own that follow the
-- direction of the camera.
local HUD = BlackmoonHerald
local Pins = {}
HUD.Pins = Pins

local function Manager() return ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager() end

-- Is this kind of mark there and switched on? Also answers for the marks of other addons.
function Pins.Shown(name)
    local kind, manager = rawget(_G, name), Manager()
    return kind and manager and manager.IsCustomPinEnabled and manager:IsCustomPinEnabled(kind) or false
end

-- look: level, size, texture, tint, as the game's own marks have them. lay(manager) puts the marks
-- down with Pins.Put, tell(pin) writes the lines of the tooltip.
function Pins.Add(name, look, lay, tell)
    local manager = Manager()
    if not (manager and manager.AddCustomPin) then return end
    manager:AddCustomPin(name, lay, nil, look, { tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION, creator = tell })
    manager:SetCustomPinEnabled(_G[name], true)
    return _G[name]
end

function Pins.Put(name, tag, x, y)
    local manager = Manager()
    if manager then manager:CreatePin(_G[name], tag, x, y) end
end

function Pins.Refresh(name)
    local manager, kind = Manager(), rawget(_G, name)
    if manager and kind then manager:RefreshCustomPins(kind) end
end

-- One line of a mark's tooltip, in the tooltip of the mode the game is in.
function Pins.Say(text, c, long)
    if not text or text == "" then return end
    if HUD.IsPad() then
        local tooltip = ZO_WorldMap_GetTooltipForMode and ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
        local inner = tooltip and tooltip.tooltip
        if not (inner and tooltip.LayoutIconStringLine) then return end
        text = string.format("|c%02X%02X%02X%s|r", c[1] * 255, c[2] * 255, c[3] * 255, (text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")))
        tooltip:LayoutIconStringLine(inner, nil, text, inner:GetStyle(long and "mapLocationTooltipContentLabel" or "mapLocationTooltipContentHeader"))
        return
    end
    InformationTooltip:AddLine(text, long and "ZoFontGame" or "", c[1], c[2], c[3], TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
end

-- The compass -----------------------------------------------------------------------------
-- It shows 54 degrees to the left and 54 to the right of where the camera looks.
local HALF_VIEW = math.pi * 0.3
local ICON, FAR = 32, 0.86 -- the size at 100%, and its share for one at the end of our reach
local REACH, LEAST_REACH, MOST_REACH = 2.4, 0.02, 0.3
local FADE = 0.12 -- the outer share of the compass in which a mark fades
local MOST = 60
local root, collect, dress
local marks, near, all, reach, allFor = {}, {}, {}, 0.04, nil
local checked, broken = 0, false

-- How far marks are seen, as a share of the map: farther in metres on a large map than in a cave.
function Pins.Share(metres) -- this many metres as a share of the open map's width
    local ok, share = pcall(function()
        local zone, x, y, z = GetUnitRawWorldPosition("player")
        return (GetRawNormalizedWorldPosition(zone, x + metres * 100, y, z)) - (GetRawNormalizedWorldPosition(zone, x, y, z))
    end)
    return ok and share and share > 0 and share or nil
end

local function Reach()
    local share = Pins.Share(100)
    return share and zo_clamp(REACH / math.sqrt(100 / share), LEAST_REACH, MOST_REACH) or 0.04
end

local function Load()
    all, allFor = collect() or {}, GetCurrentMapId()
    reach = Reach()
end

-- Twice a second: which marks are close enough?
local function Choose()
    if ZO_WorldMap_IsWorldMapShowing and not ZO_WorldMap_IsWorldMapShowing() and not DoesCurrentMapMatchMapForPlayerLocation()
        and SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
    end
    near = {}
    if not DoesCurrentMapMatchMapForPlayerLocation() then return end -- the player looks at another map
    if allFor ~= GetCurrentMapId() then Load() end
    local px, py = GetMapPlayerPosition("player")
    local wide = reach * 1.15 -- what comes into reach before the next choice
    for _, spot in ipairs(all) do
        local dx, dy = px - spot.x, py - spot.y
        if dx * dx + dy * dy < wide * wide and #near < MOST then near[#near + 1] = spot end
    end
end

local function Mark(i)
    local mark = marks[i]
    if not mark then
        mark = WINDOW_MANAGER:CreateControl(root:GetName() .. i, root, CT_TEXTURE)
        mark:SetDrawLayer(DL_CONTROLS)
        marks[i] = mark
    end
    return mark
end

local function Place()
    local used = 0
    if #near > 0 then
        local px, py = GetMapPlayerPosition("player")
        local heading, half = GetPlayerCameraHeading(), (ZO_CompassContainer or ZO_CompassFrame):GetWidth() / 2
        local size = ICON * (HUD.SymbolScale and HUD.SymbolScale() or 1)
        for _, spot in ipairs(near) do
            local dx, dy = px - spot.x, py - spot.y
            local share = math.sqrt(dx * dx + dy * dy) / reach
            local angle = heading - math.atan2(dx, dy)
            angle = angle - 2 * math.pi * zo_floor((angle + math.pi) / (2 * math.pi))
            local aside = angle / HALF_VIEW
            if share < 1 and zo_abs(aside) < 1 then
                used = used + 1
                local mark, large = Mark(used), size * (1 - (1 - FAR) * share)
                if mark.spot ~= spot then
                    mark.spot = spot
                    dress(mark, spot)
                end
                mark:SetDimensions(large, large)
                mark:ClearAnchors()
                mark:SetAnchor(CENTER, ZO_CompassContainer or ZO_CompassFrame, CENTER, half * aside, 0)
                mark:SetAlpha((1 - share * share) * zo_min(1, (1 - zo_abs(aside)) / FADE))
                mark:SetHidden(false)
            end
        end
    end
    for i = used + 1, #marks do
        if marks[i].spot then
            marks[i].spot = nil
            marks[i]:SetHidden(true)
        end
    end
end

local function Update(_, now)
    if broken then return end
    local ok, message = pcall(function()
        if now - checked >= 0.5 or now < checked then
            checked = now
            Choose()
        end
        Place()
    end)
    if not ok then
        broken = true -- never an error in every frame
        HUD.sv.compassPinError = tostring(message)
    end
end

-- what() gives the marks of the open map, look(texture, mark) paints one.
function Pins.InitCompass(what, look)
    local parent = ZO_Compass or ZO_CompassFrame
    if root or not (parent and GetPlayerCameraHeading) then return end
    HUD.sv.compassPinError = nil
    collect, dress = what, look
    root = WINDOW_MANAGER:CreateControl("BlackmoonHeraldCompassMark", parent, CT_CONTROL)
    root:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    root:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, 0)
    root:SetHandler("OnUpdate", Update)
    Pins.TestCompass = function() Choose() Place() return marks, near end
end

function Pins.RefreshCompass()
    allFor, checked, broken = nil, 0, false
    for _, mark in ipairs(marks) do mark.spot = nil mark:SetHidden(true) end
end
