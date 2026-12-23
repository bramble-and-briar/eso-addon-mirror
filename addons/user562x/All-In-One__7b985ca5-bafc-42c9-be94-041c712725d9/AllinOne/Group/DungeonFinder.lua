local ME = AllinOne
local DT = ME.DungeonsTrials

--------------------------------------------------
-- Config
--------------------------------------------------
local SPECIFIC_ENTRIES = 3

local finderHooked = false

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return DT:Settings()
end

--------------------------------------------------
-- Dungeon Finder
--------------------------------------------------
local function FinderName(entry)
    local location = entry and entry.data
    if type(location) ~= "table" or type(location.GetNameGamepad) ~= "function" then return nil end
    return zo_strlower(location:GetNameGamepad() or "")
end

local function FinderId(entry)
    local location = entry.data
    if type(location.GetId) == "function" then return location:GetId() or 0 end
    return 0
end

local function CompareFinder(a, b)
    local aName, bName = FinderName(a), FinderName(b)
    if not aName or not bName then
        return aName == nil and bName ~= nil
    end
    if aName ~= bName then return aName < bName end
    return FinderId(a) < FinderId(b)
end

function DT:HookFinder()
    if finderHooked then return end
    local finder = rawget(_G, "DUNGEON_FINDER_GAMEPAD")
    if not (finder and type(finder.RefreshView) == "function") then return end
    ZO_PreHook(finder, "RefreshView", function(self)
        local list = self.entryList
        if not (list and list.SetSortFunction) then return end
        local sort = SV().dungeonsSortFinder == true and self.navigationMode == SPECIFIC_ENTRIES
        list:SetSortFunction(sort and CompareFinder or nil)
    end)
    finderHooked = true
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function DT:FinderOptions()
    local defaults = self.defaults

    return {
        {
            type    = "toggle",
            name    = "Sort Alphabetically",
            preset  = "YES_NO",
            default = defaults.dungeonsSortFinder,
            tooltip = "Lists the dungeons in the Dungeon Finder from A to Z, so they're easier to find.\n\n" .. ME:DefaultTip("No"),
            getFunc = function() return SV().dungeonsSortFinder end,
            setFunc = function(val)
                SV().dungeonsSortFinder = val
                DT:HookFinder()
            end,
        },
    }
end
