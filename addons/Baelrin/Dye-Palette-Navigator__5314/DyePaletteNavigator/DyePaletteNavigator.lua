DyePaletteNavigator = DyePaletteNavigator or {}
local AAD = DyePaletteNavigator

local ADDON_NAME = "DyePaletteNavigator"
local ROW_TOLERANCE = 6

local stepMode = false
local layerPushed = false

local function ToControl(s)
    if not s then return nil end
    if s.GetCenter then return s end
    if s.control and s.control.GetCenter then return s.control end
    return nil
end

-- Builds a grid of visible, known dyes: rows, flat, byId
local function BuildGrid()
    local kb = ZO_DYEING_KEYBOARD
    local map = kb and kb.dyeIdToSwatch
    if not map then return nil end

    local flat = {}
    for dyeId, s in pairs(map) do
        local c = ToControl(s)
        if c and not c:IsHidden() then
            local _, known = GetDyeInfoById(dyeId)
            if known then
                local x, y = c:GetCenter()
                if x and y then
                    flat[#flat + 1] = { id = dyeId, x = x, y = y }
                end
            end
        end
    end
    if #flat == 0 then return nil end

    table.sort(flat, function(a, b)
        if math.abs(a.y - b.y) > ROW_TOLERANCE then return a.y < b.y end
        return a.x < b.x
    end)

    local rows, byId, rowY = {}, {}, nil
    for i, it in ipairs(flat) do
        if not rowY or math.abs(it.y - rowY) > ROW_TOLERANCE then
            rows[#rows + 1] = {}
            rowY = it.y
        end
        local row = rows[#rows]
        row[#row + 1] = it
        it.idx, it.row = i, #rows
        byId[it.id] = it
    end
    return rows, flat, byId
end

local function ColumnTolerance(rows)
    local minGap
    for _, row in ipairs(rows) do
        for i = 2, #row do
            local gap = row[i].x - row[i - 1].x
            if gap > 1 and (not minGap or gap < minGap) then minGap = gap end
        end
    end
    return (minGap or 30) * 0.5
end

local function ComputeTarget(dx, dy)
    local rows, flat, byId = BuildGrid()
    if not rows then return nil end

    local cur = byId[ZO_DYEING_KEYBOARD:GetSelectedDyeId()]

    if dy ~= 0 then
        if not cur then return flat[1] end
        local tol = ColumnTolerance(rows)
        local rowIndex = cur.row
        for _ = 1, #rows - 1 do
            rowIndex = (rowIndex - 1 + dy) % #rows + 1
            local best, bestDist
            for _, it in ipairs(rows[rowIndex]) do
                local dist = math.abs(it.x - cur.x)
                if dist <= tol and (not bestDist or dist < bestDist) then
                    best, bestDist = it, dist
                end
            end
            if best then return best end
        end
        return nil
    end

    if not cur then return dx > 0 and flat[1] or flat[#flat] end
    return flat[(cur.idx - 1 + dx) % #flat + 1]
end

function AAD.Move(dx, dy)
    local kb = ZO_DYEING_KEYBOARD
    if not kb or not kb:GetFragment():IsShowing() then return end

    local target = ComputeTarget(dx, dy)
    if target then
        kb:SwitchToDyeingWithDyeId(target.id, false)
    end
end

function AAD.Toggle()
    stepMode = not stepMode
    d(GetString(stepMode and SI_DYEPALETTENAV_STEP_ON or SI_DYEPALETTENAV_STEP_OFF))
end

local function InstallHooks()
    local kb = ZO_DYEING_KEYBOARD
    if not kb or not KEYBOARD_DYEING_FRAGMENT then return end

    SecurePostHook(kb, "OnDyeSlotClicked", function(self, _, _, button)
        if not stepMode or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local target = ComputeTarget(IsControlKeyDown() and -1 or 1, 0)
        if target then
            self:SwitchToDyeingWithDyeId(target.id, false)
        end
    end)

    local layerName = GetString(SI_KEYBINDINGS_LAYER_DYEPALETTENAV)
    KEYBOARD_DYEING_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWN then
            if ZO_RESTYLE_SCENE:IsShowing() and not layerPushed then
                PushActionLayerByName(layerName)
                layerPushed = true
            end
        elseif newState == SCENE_FRAGMENT_HIDING then
            if layerPushed then
                RemoveActionLayerByName(layerName)
                layerPushed = false
            end
        end
    end)
end

local function OnAddOnLoaded()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    InstallHooks()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, REGISTER_FILTER_ADDON_NAME, ADDON_NAME)
