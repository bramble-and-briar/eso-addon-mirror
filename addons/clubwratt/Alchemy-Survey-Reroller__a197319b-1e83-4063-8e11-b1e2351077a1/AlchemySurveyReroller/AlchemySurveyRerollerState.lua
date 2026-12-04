-- AlchemySurveyRerollerState.lua: SavedVars defaults
local State = {}

---@return AlchemySurveyRerollerSavedVars
function State.CreateSavedVarsDefaults()
    return {
        sites = {},
        links = {},
        yields = {},
        totals = { sites = 0, items = 0, gold = 0 },
        zoneGold = {},
        settings = {
            enabled = true,
            alertAt = 2,
            wanted = { columbine = true },
            wantedColor = { r = 0.9, g = 0.0, b = 1.0, a = 1.0 },   -- the brightest purple, toward hot pink
            unreadColor = { r = 1.0, g = 0.9, b = 0.2, a = 0.9 },   -- yellow: a node whose name is not read yet
            otherColor = { r = 0.1, g = 1.0, b = 0.2, a = 1.0 },    -- vivid green: a node read as a plant not wanted
            rerollColor = { r = 1.0, g = 0.0, b = 0.0, a = 1.0 },   -- the brightest red: the text "ONLY n: RE-ROLL"
            emptyColor = { r = 1.0, g = 1.0, b = 1.0, a = 0.9 },    -- white: the one dot on a site with no node
            showValue = true,
            needReport = true,
            dotSizeCm = 55,
            outline = true,
            log = true,
            debug = false,
        },
    }
end

---@return AlchemySurveyRerollerState
function State.Create()
    return { savedVars = State.CreateSavedVarsDefaults() }
end

AlchemySurveyReroller.State = State
