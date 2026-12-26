-- shared
-- The list of tracked things. Each file in Trackers/ calls CT.Track once (or once per part) with:
--   id        short name of the part ("riding", "wallet")
--   read      function(c, account): reads it from the game into the character's saved table `c`
--             (or into `account` for numbers the whole account shares). Game calls go only in here.
local CT = FurysCharacterTracker
local Trackers = { list = {}, byId = {}, columns = {} }
CT.Trackers = Trackers

function CT.Track(def)
    Trackers.list[#Trackers.list + 1] = def
    Trackers.byId[def.id] = def
    for _, column in ipairs(def.columns or {}) do
        column.tracker = def.id
        Trackers.columns[column.key] = column
    end
    return def
end

function Trackers.Column(key)
    return Trackers.columns[key]
end

-- Columns shared by every tab are made once; a tab names them by key.
function Trackers.Columns(keys)
    local list = {}
    for _, key in ipairs(keys) do
        local column = Trackers.columns[key]
        if column and Trackers.Reading(column.tracker) then list[#list + 1] = column end
    end
    return list
end

-- Tabs to track (Settings > Tabs to track)
-- CT.sv.tabsOff = { [view id] = true } for the tabs you turned off; nothing saved = every tab on.
Trackers.ALWAYS = { basics = true, picks = true }

function Trackers.TabOn(view)
    local off = CT.sv and CT.sv.tabsOff
    return not (off and off[view.id])
end

-- What a tab reads, as a set, made the first time it is asked for.
local function Reads(view, id)
    if not view.readSet then
        view.readSet = {}
        for _, read in ipairs(view.reads or {}) do view.readSet[read] = true end
    end
    return view.readSet[id] == true
end

function Trackers.Reading(id)
    if not id or Trackers.ALWAYS[id] or not (CT.sv and CT.sv.tabsOff and next(CT.sv.tabsOff)) then
        return true
    end
    for _, view in ipairs(CT.VIEWS) do
        if Trackers.TabOn(view) and Reads(view, id) then return true end
    end
    return false
end

-- "x of y" items for the details window.
-- { key, value text, done = true when complete, dim = true when nothing yet }
function Trackers.Progress(key, value, max)
    value = value or 0
    local U = CT.Util
    local text = max and (U.Comma(value) .. " / " .. U.Comma(max)) or U.Comma(value)
    return { key, text, done = (max ~= nil and value >= max), dim = value == 0 }
end
