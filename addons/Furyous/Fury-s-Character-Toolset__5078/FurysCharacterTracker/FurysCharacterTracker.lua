-- shared
-- Fury's Character Toolset: the namespace, the saved data and its upgrade steps.

FurysCharacterTracker = {}
local CT = FurysCharacterTracker

CT.name = "FurysCharacterTracker"
CT.displayName = "Fury's Character Toolset"
CT.version = "2027.01.01.01"
-- The offline viewer and the Excel export are in Fury's Tools, a Windows program; this page has the download.
CT.toolsUrl = "https://toolset.furyous.me/windows-tools/"

-- Saved per account, split per megaserver. Characters are saved under the game's own character ID
-- (it never changes, a name can).
CT.defaults = {
    characters = {},   -- [character id] = everything read from that character (see Trackers/)
    manual = {},       -- [character id] = what only you know: role, gear, planned race, note
    order = {},        -- character ids in your board order
    hidden = {},       -- [character id] = true: characters you took off the board
    history = {},      -- [character id] = one short text per day played (see Core/History.lua)
    exportRows = {},   -- "FCT|..." lines for the Windows tools, written at logout and when you export
    exportRequestedAt = 0,  -- set by the Export button; Auto Export in Fury's Tools writes the CSV when it sees a new one
    exportPending = false,
    lastView = "overview",
    sort = {},         -- [view id] = { col =, desc = } column the board is sorted by
}

-- True in game, false in the offline viewer.
CT.live = false

-- What a read of a character gathers. Raise it when a new version reads something more: the board
-- then says which characters need one login to fill the new columns (each read stamps c.v).
CT.READ_VERSION = 3

-- Saved data version
-- Each step runs once, in order, on data saved before it existed. A change to the shape of the
-- saved data is a new step at the end of this list.
CT.UPGRADES = {
    -- 1: picks renamed and starter rows dropped (pre-1.0 test builds); one alert switch became two
    -- (test builds).
    function(data)
        CT.Roster.UpgradeOldPicks(data)
        if data.alertsOff then data.alertResearch, data.alertRiding, data.alertsOff = false, false, nil end
    end,
    -- 2: characters saved under their character ID instead of their name.
    function(data)
        CT.Roster.UpgradeToIds(data)
    end,
}

function CT.UpgradeProfile(data, isNewInstall)
    for key, value in pairs(CT.defaults) do
        if data[key] == nil and type(value) == "table" then data[key] = {} end
    end
    local from = isNewInstall and #CT.UPGRADES or (data.dataVersion or 0)
    for step = from + 1, #CT.UPGRADES do CT.UPGRADES[step](data) end
    data.dataVersion = #CT.UPGRADES
end

-- Every account and megaserver in the file: the board can show any of them, so all of them have
-- to be in today's shape.
function CT.UpgradeAll()
    for _, accounts in pairs(FuryCT_SV or {}) do
        for _, profile in pairs(type(accounts) == "table" and accounts or {}) do
            local data = type(profile) == "table" and profile["$AccountWide"]
            if type(data) == "table" and (data.dataVersion or 0) < #CT.UPGRADES then
                CT.UpgradeProfile(data)
            end
        end
    end
end

-- Other accounts and megaservers
-- Every account that plays on this PC saves into the same file, so the board can show any of them.
-- What you see for another account is what it saved the last time it logged out.

function CT.IsHome() return CT.live and CT.view == CT.home end

local function Profile(entry)
    local world = FuryCT_SV and FuryCT_SV[entry.world]
    return world and world[entry.account] and world[entry.account]["$AccountWide"]
end
CT.Profile = Profile

-- The saved data of the account being viewed (yours, unless you picked another one).
function CT.Data()
    if CT.IsHome() then return CT.sv end
    local data = CT.view and Profile(CT.view)
    if not data then
        CT.view = CT.home or CT.Accounts()[1]
        return CT.sv or (CT.view and Profile(CT.view)) or CT.defaults
    end
    return data
end

-- Every account and megaserver with characters in the file: yours first, then A to Z.
function CT.Accounts()
    local list = {}
    for world, accounts in pairs(FuryCT_SV or {}) do
        for account, profile in pairs(type(accounts) == "table" and accounts or {}) do
            local data = type(profile) == "table" and profile["$AccountWide"]
            local isHome = CT.home and world == CT.home.world and account == CT.home.account
            -- Hidden accounts are left out in Stealth mode (LibFury), except the one you are on
            local hidden = not isHome and CT.Theme.HiddenAccount(account)
            if not hidden and type(data) == "table" and type(data.characters) == "table" and next(data.characters) then
                list[#list + 1] = isHome and CT.home or { world = world, account = account }
            end
        end
    end
    table.sort(list, function(a, b)
        if (a == CT.home) ~= (b == CT.home) then return a == CT.home end
        if a.account ~= b.account then return a.account < b.account end
        return a.world < b.world
    end)
    return list
end

-- The saved data of one account, one for each megaserver it has played on.
local function SavedOn(account)
    local list = {}
    for world in pairs(FuryCT_SV or {}) do
        list[#list + 1] = Profile({ world = world, account = account })
    end
    return list
end

-- The choice is kept with the account it is about, so it is the same whichever account you are on.
function CT.InAlerts(account)
    for _, data in ipairs(SavedOn(account)) do
        if data.notInAlerts then return false end
    end
    return true
end

function CT.SetInAlerts(account, on)
    for _, data in ipairs(SavedOn(account)) do data.notInAlerts = (not on) or nil end
end

-- "@Furyous · NA"
function CT.ViewLabel(entry)
    entry = entry or CT.view
    return string.format("%s  ·  %s", CT.Theme.Account(entry.account), (entry.world:gsub(" Megaserver", "")))
end

-- Windows that want to redraw when the account on the board changes add themselves here.
CT.viewListeners = {}
function CT.SetView(entry)
    CT.view = entry
    for _, listener in ipairs(CT.viewListeners) do listener() end
end
