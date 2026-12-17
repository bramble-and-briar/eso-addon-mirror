-- ZenModeMarkerActions.lua: Switches kinds of quest marker off while the UI is hidden, as the settings page says,
-- and back.
--
-- The markers floating over quest targets are the engine's, drawn per pin type with what SetFloatingMarkerInfo
-- set (MarkerUtils). While this add-on has the UI hidden, a kind switched off on the settings page has its pin
-- types' textures emptied; whenever it shows the UI again, is switched off or stops, they get the game's own back.
-- With every row on (the default) nothing is written: the markers stay as the game sets them.
--
-- The player has no settings of his own here: the game writes every pin type's marker itself at each
-- EVENT_PLAYER_ACTIVATED (ingame/floatingmarkers/floatingmarkers.lua:43), which every reload, logout and loading
-- screen ends in, the add-on loaded or not. So nothing is kept in the saved variables: what this add-on changed
-- is the game's again at the next load whatever ended the last one.

local ZenModeMarkerActions = {}

local Utils = ZenMode.MarkerUtils

---Each marker as the game has it set: what floatingmarkers.lua writes.
---@param live ZenModeMarkerState
local function TakeTheGames(live)
    for index = 1, #Utils.GAME do
        local marker = Utils.GAME[index]
        live.primary[marker.pinType] = marker.primary
        live.secondary[marker.pinType] = marker.secondary
    end
    live.hidden = false
end

---@param live ZenModeMarkerState
---@param hidden boolean
---@param settings ZenModeSavedVars
---@return boolean inStep The markers are already as they should be for this
local function InStep(live, hidden, settings)
    if live.hidden ~= hidden then
        return false
    end
    if not hidden then
        return true
    end
    local names = Utils.SETTINGS
    for index = 1, #names do
        if live.settings[names[index]] ~= settings[names[index]] then
            return false
        end
    end
    return true
end

---Bring the markers in line with the UI: as the settings page says while this add-on has the UI hidden, the
---game's own otherwise. Called every tick and after every change; writes only a marker that differs.
function ZenModeMarkerActions.Follow()
    local state = ZenMode.state
    local live = state.markers
    if not live.available then
        return
    end
    local settings = state.savedVars
    local hidden = state.hiddenByUs
    if InStep(live, hidden, settings) then
        return
    end
    for index = 1, #Utils.GAME do
        local marker = Utils.GAME[index]
        local primary, secondary = marker.primary, marker.secondary
        if hidden then
            primary, secondary = Utils.WhileHidden(marker, settings)
        end
        local pinType = marker.pinType
        if live.primary[pinType] ~= primary or live.secondary[pinType] ~= secondary then
            SetFloatingMarkerInfo(pinType, Utils.SIZE, primary, secondary, marker.pulses)
            live.primary[pinType], live.secondary[pinType] = primary, secondary
        end
    end
    live.hidden = hidden
    local names = Utils.SETTINGS
    for index = 1, #names do
        live.settings[names[index]] = settings[names[index]]
    end
end

function ZenModeMarkerActions.Initialize()
    local live = ZenMode.state.markers
    if IsPrivateFunction("SetFloatingMarkerInfo") or IsProtectedFunction("SetFloatingMarkerInfo") then
        -- The markers stay as the game sets them, and the settings page offers no rows for them.
        return
    end
    for index = 1, #Utils.GAME do
        if type(Utils.GAME[index].pinType) ~= "number" then
            -- A pin type this game does not have: left as the game sets them, likewise.
            return
        end
    end
    TakeTheGames(live)
    -- The game has just written its own, ahead of this handler: it registered first.
    EVENT_MANAGER:RegisterForEvent(ZenMode.name .. "_Markers", EVENT_PLAYER_ACTIVATED, function()
        TakeTheGames(live)
    end)
    live.available = true
end

ZenMode.MarkerActions = ZenModeMarkerActions
