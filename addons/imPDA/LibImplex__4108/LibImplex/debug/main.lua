local TOP_LEVEL_CONTROL = LibImplex_DebugWindow
local ZONE_INFO = TOP_LEVEL_CONTROL:GetNamedChild('ZoneInfo')
local TEXT = TOP_LEVEL_CONTROL:GetNamedChild('Text')

local EVENT_NAMESPACE = 'IMP_LibImplex_Debug_EVENT_NAMESPACE'
local TEXT_UPDATE_NAME = EVENT_NAMESPACE .. '_TextUpdate'
local LIB
local zoneId

local startTextUpdate
local stopTextUpdate

local function SetMinimized(toMinimize)
    -- local parent = control:GetParent()
    -- local isHidden = parent:GetNamedChild('Text'):IsHidden()

    local parent = TOP_LEVEL_CONTROL

    if toMinimize then
        stopTextUpdate()
    else
        startTextUpdate()
    end

    parent:GetNamedChild('Text'):SetHidden(toMinimize)
    parent:GetNamedChild('RenderWorldSwitch'):SetHidden(toMinimize)

    if toMinimize then
        parent:GetNamedChild('MinimizeButton'):SetText('|c00EE00[+]|r')
    else
        parent:GetNamedChild('MinimizeButton'):SetText('|cFF5C00[–]|r')
    end
end

local lines = {}
local function addLine(line)
    lines[#lines+1] = line or ''
end

local function clearLines()
    ZO_ClearNumericallyIndexedTable(lines)
end

local URWP = 'Unit raw world position: {%d, %d, %d}'
local UWP = 'Unit world position: {%d, %d, %d}'
local DIFF = 'RWP - WP: {%d, %d, %d}'
local RNWP = 'Raw normalized world position: {%.6f, %.6f}'
local NWP = 'Normalized world position: {%.6f, %.6f}'

local CRSO = 'Camera render space origin: {%.6f, %.6f, %.6f}'
local CWP = 'Camera GuiRender3DPositionToWorldPosition: {%.2f, %.2f, %.2f}'

local CF = 'Camera Forward: {%.2f, %.2f, %.2f}'
local CR = 'Camera Right: {%.2f, %.2f, %.2f}'
local CU = 'Camera Up: {%.2f, %.2f, %.2f}'

local MI_NAME = 'IMP_LibImplex_MI'
local MI = _G[MI_NAME]

local textUpdateActive = false

local function updateText()
    clearLines()

    local _, prX, prY, prZ = GetUnitRawWorldPosition('player')
    local _, pX, pY, pZ = GetUnitWorldPosition('player')
    local dX, dY, dZ = prX - pX, prY - pY, prZ - pZ

    local rnpX, rnpZ = GetRawNormalizedWorldPosition(zoneId, prX, prY, prZ)
    local npX, npZ = GetNormalizedWorldPosition(zoneId, pX, pY, pZ)

    local crsoX, crsoY, crsoZ = MI:Get3DRenderSpaceOrigin()
    local crX, crY, crZ = GuiRender3DPositionToWorldPosition(crsoX, crsoY, crsoZ)

    local fX, fY, fZ = MI:Get3DRenderSpaceForward()
    local rX, rY, rZ = MI:Get3DRenderSpaceRight()
    local uX, uY, uZ = MI:Get3DRenderSpaceUp()

    addLine(URWP:format(prX, prY, prZ))
    addLine(UWP:format(pX, pY, pZ))
    addLine(DIFF:format(dX, dY, dZ))

    addLine()

    addLine(RNWP:format(rnpX, rnpZ))
    addLine(NWP:format(npX, npZ))

    addLine()

    addLine(CRSO:format(crsoX, crsoY, crsoZ))
    addLine(CWP:format(crX, crY, crZ))

    addLine()

    addLine(CF:format(fX, fY, fZ))
    addLine(CR:format(rX, rY, rZ))
    addLine(CU:format(uX, uY, uZ))

    addLine()

    TEXT:SetText(table.concat(lines, '\n'))
end

startTextUpdate = function()
    if textUpdateActive then return end
    textUpdateActive = true
    EVENT_MANAGER:RegisterForUpdate(TEXT_UPDATE_NAME, 1000/60, updateText)
    if zoneId then
        updateText()
    end
end

stopTextUpdate = function()
    if textUpdateActive then
        textUpdateActive = false
        EVENT_MANAGER:UnregisterForUpdate(TEXT_UPDATE_NAME)
    end
    clearLines()
    TEXT:SetText('')
end


function LibImplex_ShowDebugWindow(addon)
    LIB = addon

    TOP_LEVEL_CONTROL:SetHidden(false)

    local offsetX, offsetY = unpack(addon.sv.debugAnchorOffsets)
    -- local anchor = TOP_LEVEL_CONTROL:GetAnchor()
    -- anchor:SetOffsetX(offsetX)
    -- anchor:SetOffsetY(offsetY)

    -- df('Offsets: %.2f, %.2f', offsetX, offsetY)
    TOP_LEVEL_CONTROL:SetAnchorOffsets(offsetX, offsetY, 1)

    SetMinimized(addon.sv.debugMinimized)

    ---@diagnostic disable-next-line: param-type-mismatch
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, function()
        local zoneIndex = GetUnitZoneIndex('player')
        if not zoneIndex then return end

        local zoneName = GetZoneNameByIndex(zoneIndex)
        zoneId = GetZoneId(zoneIndex)

        local currentSubzone = IMP_GetCurrentSubzoneId and IMP_GetCurrentSubzoneId() or '?'
        ZONE_INFO:SetText(('|c00EE00%s|r (index: %d, ID: %d, subZoneId: %s)\n'):format(zoneName:upper(), zoneIndex, zoneId, currentSubzone or '?'))
    end)
end

function IMP_LibImplex_ToggleMinimized(control)
    local isHidden = control:GetParent():GetNamedChild('Text'):IsHidden()
    SetMinimized(not isHidden)
    LIB.sv.debugMinimized = not isHidden
    if LibImplex_UpdateDebugPerformanceText then
        LibImplex_UpdateDebugPerformanceText()
    end
end

function IMP_LibImplex_Debug_SaveOffsets()
    local offsetX, offsetY = select(5, TOP_LEVEL_CONTROL:GetAnchor())
    -- df('Offsets: %.2f, %.2f', offsetX, offsetY)

    LIB.sv.debugAnchorOffsets = {offsetX, offsetY}
end
