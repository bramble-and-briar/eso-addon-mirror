-- Characters, one list for every Fury addon. The game only tells an addon about the characters of the
-- account you are on.

local L = LibFury

local Chars = {}
L.Chars = Chars

local function GameCharacters()
    local list = {}
    for i = 1, GetNumCharacters() do
        local name, gender, level, classId, raceId, alliance, id = GetCharacterInfo(i)
        list[i] = { id = id, name = zo_strformat("<<1>>", name), gender = gender, level = level,
                    classId = classId, raceId = raceId, alliance = alliance }
    end
    return list
end

-- At login: the account you are on is read again, so a new, renamed or deleted character shows.
function Chars.Refresh()
    if not L.sv then return end
    L.sv.roster = L.sv.roster or {}
    L.sv.roster[GetDisplayName()] = GameCharacters()
end

function Chars.List(account)
    local mine = GetDisplayName()
    account = account or mine
    local saved = L.sv and L.sv.roster and L.sv.roster[account]
    if saved then return saved end
    if account == mine then return GameCharacters() end
    return {}
end

function Chars.Accounts()
    local names = {}
    for account in pairs(L.sv and L.sv.roster or {}) do names[#names + 1] = account end
    table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
    return names
end

function Chars.Find(id)
    id = tostring(id)
    for account, list in pairs(L.sv and L.sv.roster or {}) do
        for _, entry in ipairs(list) do   -- lean-ok: the roster is small and no index of it is kept
            if tostring(entry.id) == id then return entry, account end
        end
    end
    return nil
end

function Chars.Name(id)
    local entry = Chars.Find(id)
    return entry and entry.name or nil
end
