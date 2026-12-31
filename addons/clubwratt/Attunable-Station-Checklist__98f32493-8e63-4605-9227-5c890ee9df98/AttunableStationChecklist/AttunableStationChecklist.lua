-- AttunableStationChecklist.lua: the add-on's one global table, its error guard and its alert.
AttunableStationChecklist = {
    name = "AttunableStationChecklist", -- the manifest's name, as EVENT_ADD_ON_LOADED reports it
    displayName = "Attunable Station Checklist",
    -- The saved variables, set in AttunableStationChecklistMain.lua once the game has loaded them:
    --   read    which crafts' Grand Master stations have been read (a bit per craft, Stations.CRAFTS)
    --   masks   [item set id] = the crafts it is unlocked for (the same bits), for every set the game lists
    --   manual  [item set id] = true, marked done by hand
    savedVars = nil,
}
local ASC = AttunableStationChecklist

---fn wrapped for the game to call (a button, an event). A throw inside one of the game's callbacks stops
---the game's own work after it, so it ends here instead.
---@param fn function
---@return function
function ASC.Guard(fn)
    return function(...)
        local ok, result, second = pcall(fn, ...)
        if ok then
            return result, second
        end
        return nil
    end
end

---A short alert at the top of the screen.
---@param text string
function ASC.Alert(text)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, text)
end
