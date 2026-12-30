-- Riding skills of every character. The game only reports the logged-in one, so each is saved when
-- it is played; characters not played since the install come from CraftStore's data, if installed.

local NS = RidingTrainer
NS.Characters = {}
local Characters = NS.Characters
local Logic = NS.Logic

function Characters.Stats()
    local carry, carryMax, stamina, staminaMax, speed, speedMax = GetRidingStats()
    return {
        carry = { cur = carry, max = carryMax },
        speed = { cur = speed, max = speedMax },
        stamina = { cur = stamina, max = staminaMax },
    }
end

local function saved()
    local world = GetWorldName()
    NS.settings.characters[world] = NS.settings.characters[world] or {}
    return NS.settings.characters[world]
end

function Characters.SaveCurrent()
    local wait = GetTimeUntilCanBeTrained() or 0
    saved()[GetCurrentCharacterId()] = {
        stats = Characters.Stats(),
        readyAt = wait > 0 and (GetTimeStamp() + math.ceil(wait / 1000)) or 0,
    }
end

-- CraftStore keeps { speed = "60/60", stamina = ..., space = ..., time = when ready or 0 } by name.
local function fromCraftStore(name)
    local node = _G["CraftStore_Account"] -- another addon's data, only read
    for _, key in ipairs({ "Default", GetDisplayName(), "$AccountWide", GetWorldName(), "player", name, "mount" }) do
        if type(node) ~= "table" then return nil end
        node = node[key]
    end
    if type(node) ~= "table" then return nil end
    local function pair(text)
        local cur, max = tostring(text):match("^(%d+)/(%d+)$")
        return cur and { cur = tonumber(cur), max = tonumber(max) }
    end
    local stats = { carry = pair(node.space), speed = pair(node.speed), stamina = pair(node.stamina) }
    if not (stats.carry and stats.speed and stats.stamina) then return nil end
    return { stats = stats, readyAt = tonumber(node.time) or 0 }
end

-- { { name, current, lessons, ready, stats } }, in the character screen's order; no stats: never seen.
function Characters.List()
    local list = {}
    for i = 1, GetNumCharacters() do
        local rawName, _, _, _, _, _, id = GetCharacterInfo(i)
        local name = zo_strformat("<<C:1>>", rawName)
        local data = saved()[id] or fromCraftStore(name)
        local entry = { name = name, current = id == GetCurrentCharacterId() }
        if data then
            entry.stats = data.stats
            entry.lessons = Logic.Lessons(data.stats, GetNumUpgradesPerStablemasterTraining())
            entry.ready = entry.lessons > 0 and data.readyAt <= GetTimeStamp()
        end
        list[#list + 1] = entry
    end
    return list
end
