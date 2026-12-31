-- Houser's Quartermaster: what he remembers. He writes down how furnishings came to you (fished up, lifted,
-- harvested, found, made) and what merchants asked for them, and brings it up when you see one for sale.
-- Everything comes from your own play, as the game tells it; there is no list behind it. Notes only.

local HQ = HousersQuartermaster
local R = {}
HQ.Past = R

local EV, DAY = "HousersQuartermasterPast", 86400
local FRESH = 60           -- seconds: how long what lay in a loot window still explains what you received
local CHEST = 20           -- seconds between picking a lock and looting what was behind it
local offered = {}         -- [item id] = { from, target, doing, time }: what the last loot windows held
local picked = -1000       -- when you last picked a lock

-- sv.past[item id] = { [how] = { n, from, zone, day }, sold = { by, gold, zone, day } }

local function Now() return GetFrameTimeMilliseconds() / 1000 end
local function Today() return math.floor(GetTimeStamp() / DAY) end
local function Clean(name) return name and name ~= "" and zo_strformat("<<1>>", name) or nil end
local function Zone() return Clean(GetUnitZone("player")) end

local function Book(id)
    HQ.sv.past = HQ.sv.past or {}
    HQ.sv.past[id] = HQ.sv.past[id] or {}
    return HQ.sv.past[id]
end

-- the kinds of finding, the most telling first, and which of his lines goes with each
local KINDS = { "pocket", "theft", "fishing", "harvest", "chest", "opened", "loot" }
local WORD = { pocket = "stolen", theft = "stolen", fishing = "fished", harvest = "gathered", chest = "found", opened = "found", loot = "found" }

function R.Tells() return HQ.sv.noteFinds ~= false end
function R.Toggle() HQ.sv.noteFinds = not R.Tells() end

local function Remember(id, how, n, from)
    local book = Book(id)
    local first = R.Found(id) == nil
    local e = book[how] or { n = 0 }
    book[how] = e
    e.n, e.from, e.zone, e.day = e.n + n, from, Zone(), Today()
    return first
end

-- how you found this piece yourself, or nil: the kind, and what he wrote down
function R.Found(id)
    local book = HQ.sv.past and HQ.sv.past[id]
    if not book then return nil end
    for _, how in ipairs(KINDS) do if book[how] then return how, book[how] end end
end

-- which line he uses for a piece you found yourself: "stolen", "fished", "gathered" or "found"
function R.Word(how) return WORD[how] end

function R.Sold(id) return HQ.sv.past and HQ.sv.past[id] and HQ.sv.past[id].sold end

local SAID = {
    pocket = "You picked {n} from a pocket", theft = "You helped yourself to {n}", fishing = "You fished up {n}",
    harvest = "You harvested {n}", chest = "You found {n} behind a lock you picked", opened = "You found {n}", loot = "You found {n}",
}

-- one sentence about how it came to you, or nil: "You fished up 3, last in Shadowfen."
function R.Words(id)
    local book = HQ.sv.past and HQ.sv.past[id]
    if not book then return nil end
    local how, e = R.Found(id)
    if how then
        local line = SAID[how]:gsub("{n}", e.n == 1 and "one" or tostring(e.n))
        if e.zone then line = line .. (e.n == 1 and " in " or ", last in ") .. e.zone end
        return line .. (e.from and " (" .. e.from .. ")" or "") .. "."
    end
    if book.craft then return "You have made this yourself." end
    if book.came then return "One came your way before" .. (book.came.zone and ", in " .. book.came.zone or "") .. "." end
end

-- ---------------------------------------------------------------- taking notes

-- a loot window: remember what lies in it, and what it belongs to
local function Window()
    local name, target = GetLootTargetInfo()
    -- several bodies at once: he can't say which one it was
    local from = target ~= INTERACT_TARGET_TYPE_AOE_LOOT and Clean(name) or nil
    local doing, now = GetInteractionType(), Now()
    for i = 1, GetNumLootItems() do
        local lootId, _, _, _, _, _, _, _, kind = GetLootItemInfo(i)
        if kind == LOOT_TYPE_ITEM then
            local link = GetLootItemLink(lootId, LINK_STYLE_DEFAULT)
            if link and link ~= "" and IsItemLinkPlaceableFurniture(link) then
                offered[GetItemLinkItemId(link)] = { from = from, target = target, doing = doing, time = now }
            end
        end
    end
end

-- bought, mailed, crafted or out of storage: not a find
local ERRANDS
local function Errand(doing)
    if not ERRANDS then
        ERRANDS = {}
        for _, kind in pairs({ INTERACTION_MAIL, INTERACTION_BANK, INTERACTION_GUILDBANK, INTERACTION_STORE, INTERACTION_VENDOR,
            INTERACTION_TRADINGHOUSE, INTERACTION_CRAFT, INTERACTION_FURNITURE }) do ERRANDS[kind] = true end
    end
    return ERRANDS[doing] == true
end

local function Received(_, _, link, count, _, kind, mine, pocket, _, id, stolen)
    if not mine or kind ~= LOOT_TYPE_ITEM or not id or id == 0 then return end
    if not link or not link:find("|H") then link = "|H1:item:" .. id .. ":1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h" end
    if not IsItemLinkPlaceableFurniture(link) then return end
    local now, doing, seen = Now(), GetInteractionType(), offered[id]
    if seen and now - seen.time > FRESH then seen = nil end
    local how
    if pocket then how = "pocket"
    elseif stolen then how = "theft"
    elseif seen and seen.target == INTERACT_TARGET_TYPE_ITEM then how = "opened"
    elseif doing == INTERACTION_FISH or seen and seen.doing == INTERACTION_FISH then how = "fishing"
    elseif doing == INTERACTION_HARVEST or seen and seen.doing == INTERACTION_HARVEST then how = "harvest"
    elseif seen and now - picked <= CHEST then how = "chest"
    elseif seen then how = "loot"
    elseif Errand(doing) then return
    else how = "came" end          -- a quest, a reward, a gift: he only knows that it came
    offered[id] = nil
    local first = Remember(id, how, count or 1, how ~= "fishing" and seen and seen.from or nil)
    -- a Thieves Trove goes by its name, whatever the game calls the way it was opened
    local trove = seen and seen.from and seen.from:lower():find("thieves'? trove") ~= nil
    if WORD[how] then HQ.Toons.Found(id, count or 1, not trove and (how == "loot" or how == "pocket" or how == "theft"), trove and "trove" or how) end
    if first and WORD[how] and R.Tells() and HQ.Setup.IsDone() then
        d("|cC5A45A[Quartermaster]|r " .. HQ.Say("noted" .. WORD[how], { item = Clean(GetItemLinkName(link)) or link }))
    end
end

local function Crafted()
    for i = 1, (GetNumLastCraftingResultItemsAndPenalty()) do
        local link = GetLastCraftingResultItemLink(i, LINK_STYLE_DEFAULT)
        if link and link ~= "" and IsItemLinkPlaceableFurniture(link) then
            local _, _, stack = GetLastCraftingResultItemInfo(i)
            Remember(GetItemLinkItemId(link), "craft", stack or 1)
        end
    end
end

-- a merchant's counter: what he asks, for gold only
local function Counter()
    local by = Clean(GetUnitName("interact"))
    for i = 1, GetNumStoreItems() do
        local link = GetStoreItemLink(i, LINK_STYLE_DEFAULT)
        if link and link ~= "" and IsItemLinkPlaceableFurniture(link) then
            local _, _, stack, price, _, _, _, _, _, _, special = GetStoreEntryInfo(i)
            if price and price > 0 and (special or 0) == 0 then
                Book(GetItemLinkItemId(link)).sold = { by = by, gold = zo_round(price / math.max(1, stack or 1)), zone = Zone(), day = Today() }
            end
        end
    end
end

function R.Start()
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_LOOT_UPDATED, Window)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_LOOT_RECEIVED, Received)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_LOCKPICK_SUCCESS, function() picked = Now() end)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_CRAFT_COMPLETED, Crafted)
    EVENT_MANAGER:RegisterForEvent(EV, EVENT_OPEN_STORE, function() zo_callLater(Counter, 100) end)
end
