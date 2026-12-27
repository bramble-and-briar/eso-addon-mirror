-- Scrying: which antiquities the game has, which ones you dug up, which leads you hold and where you found them.
-- It only reads what the game already keeps on the console, and asks the game's server nothing.
TradeScout = TradeScout or {}
local TS = TradeScout
local Leads = {}
TS.Leads = Leads

local NAME = "TradeScoutLeads"

local function Word(s) return (string.gsub(TS.Clean(zo_strformat("<<1>>", s or "")), ":", " ")) end

---Every antiquity's id, in the game's order.
local function Every()
    local ids, id = {}, GetNextAntiquityId()
    while id and #ids < 5000 do
        ids[#ids + 1] = id
        id = GetNextAntiquityId(id)
    end
    return ids
end

---Parts joined by ; into as few lines as fit, each behind head(line number, lines).
local function Lines(parts, head)
    local rows, room = { "" }, TS.MAX_LINE - 60
    for _, part in ipairs(parts) do
        local row = rows[#rows]
        if row ~= "" and #row + #part + 1 > room then
            rows[#rows + 1] = part
        else
            rows[#rows] = row == "" and part or row .. ";" .. part
        end
    end
    local out = {}
    for i, row in ipairs(rows) do out[i] = head(i, #rows) .. row end
    return out
end

---The list itself: names, zones, sets and the game's own categories. It changes only with a game update.
function Leads.Names()
    local now, seen, words, list = GetTimeStamp(), {}, {}, {}
    local function Say(kind, id, name)
        if not id or id == 0 then return 0 end
        if not seen[kind .. id] then
            seen[kind .. id] = true
            words[#words + 1] = kind .. ":" .. id .. ":" .. string.sub(Word(name), 1, 120)
        end
        return id
    end
    for _, id in ipairs(Every()) do
        local zone, set, category = GetAntiquityZoneId(id), GetAntiquitySetId(id), GetAntiquityCategoryId(id)
        local flags = (DoesAntiquityRequireLead(id) and 1 or 0) + (IsAntiquityRepeatable(id) and 2 or 0) + (DoesAntiquityPassVisibilityRequirements(id) and 0 or 4)
        list[#list + 1] = table.concat({ id, GetAntiquityQuality(id), GetAntiquityDifficulty(id), flags,
            Say("z", zone, zone and zone ~= 0 and GetZoneNameById(zone)), Say("s", set, set and set ~= 0 and GetAntiquitySetName(set)),
            Say("c", category, category and category ~= 0 and GetAntiquityCategoryName(category)),
            string.sub(TS.Clean(zo_strformat("<<1>>", GetAntiquityName(id))), 1, 120) }, ":")
    end
    local out = Lines(words, function() return "W|" .. now .. "|" end)
    for _, line in ipairs(Lines(list, function() return "I|" .. now .. "|" end)) do out[#out + 1] = line end
    return out
end

---What you have: only antiquities with something to tell. Returns the lines and a mark that changes when they do.
function Leads.Mine()
    local now, ids, list, mark = GetTimeStamp(), Every(), {}, {}
    for _, id in ipairs(ids) do
        local times, lead, spots = GetNumAntiquitiesRecovered(id), DoesAntiquityHaveLead(id), GetNumAntiquityDigSites(id)
        if times > 0 or lead or spots > 0 then
            -- minutes until the lead is lost; 0 for no lead
            local left = lead and math.max(1, math.floor(GetAntiquityLeadTimeRemainingSeconds(id) / 60)) or 0
            list[#list + 1] = string.format("%d:%d:%d:%d", id, times, left, spots)
            mark[#mark + 1] = string.format("%d:%d:%s:%d", id, times, tostring(lead), spots)
        end
    end
    return Lines(list, function(i, n) return string.format("N|%d|%d|%d|%d|", now, #ids, i, n) end), table.concat(mark, ";")
end

-- a short number for a long text, so the saved file holds no string near the console's limit
local function Sum(text)
    local h = 5381
    for i = 1, #text do h = (h * 33 + string.byte(text, i)) % 4294967296 end
    return #text .. "." .. h
end

---Put what changed in the queue. Once /scout leads was typed, every send does this by itself.
function Leads.Queue(names, asked)
    if not TS.sv.leads then return end
    local version = GetAPIVersion()
    if names or TS.sv.leadsNamed ~= version then
        for _, line in ipairs(Leads.Names()) do TS.Queue(line) end
        TS.sv.leadsNamed = version
    end
    local lines, mark = Leads.Mine()
    mark = Sum(mark)
    if not asked and TS.sv.leadsMark == mark then return end
    -- an older picture still waiting is of no use any more
    local rest = {}
    for _, line in ipairs(TS.sv.outbox) do if string.sub(line, 1, 2) ~= "N|" then rest[#rest + 1] = line end end
    TS.sv.outbox = rest
    for _, line in ipairs(lines) do TS.Queue(line) end
    TS.sv.leadsMark = mark
end

function Leads.Send(names)
    if TS.Send.Running() or TS.Send.preparing then return TS.Say("Something is being sent. Finish that, then type /scout leads again.") end
    if TS.sv.url == "" or TS.sv.key == "" then return TS.Say("Set your server first: /scout link <address> <key>") end
    TS.sv.leads = true
    Leads.Queue(names, true)
    TS.Send.Start()
end

---A lead was found: keep where, because that is the best answer there is to where it drops.
function Leads.Found(id)
    local from = ""
    if GetLootTargetInfo then from = GetLootTargetInfo() or "" end
    TS.Queue(string.format("G|%d|%d|%s|%s|%s", GetTimeStamp(), id, Word(GetUnitZone("player")), Word(GetPlayerActiveSubzoneName()), string.sub(Word(from), 1, 100)))
end

function Leads.Register()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ANTIQUITY_LEAD_ACQUIRED, TS.Guard(function(_, id) if TS.sv.leads then Leads.Found(id) end end))
end
