-- ErrorCatcherStoreActions.lua: a visit to a merchant, and which add-on sold, bought or repaired in it
--
-- 2026-11-30, console: two crashes of the game around a merchant in one evening. Several add-ons act the
-- moment a merchant opens (sell the junk, repair), each on the same event, and nothing said which did what.
-- A visit is three lines: the merchant opening (who, what there is to sell, the memory), the calls of its
-- first moments by add-on, and the whole visit on leaving. The opening asks for a save at once, so a crash
-- in the visit leaves at least the opening.
local StoreActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local StoreUtils = ErrorCatcher.StoreUtils
local SessionActions = ErrorCatcher.SessionActions
local TrailActions = ErrorCatcher.TrailActions

local EVENT_NAMESPACE = ErrorCatcher.name .. "_Store"
-- The calls a merchant takes. One the game protects or this client lacks is left alone.
local STORE_CALLS = { "SellInventoryItem", "SellAllJunk", "RepairAll", "RepairItem", "BuyStoreItem", "BuybackItem", "LaunderItem" }
-- The calls made this soon after a merchant opens are the add-ons' own: a line of their own.
local FIRST_MS = 1500
-- Calls of one visit whose caller is read off the stack; past it they are counted without one.
local MAX_TRACED = 60
-- Visits written per UI load; past it they go on the trail only.
local MAX_VISITS = 40
-- An opening event this soon after another belongs to the same visit.
local SAME_VISIT_SECONDS = 5
-- The kinds of interaction named; any other reads as its number.
local INTERACTIONS = { "VENDOR", "STORE", "STABLE", "CONVERSATION", "BANK", "GUILDBANK", "TRADINGHOUSE" }

---@param value any
---@param format string
---@return string
local function Figure(value, format)
    return type(value) == "number" and string.format(format, value) or "?"
end

---@return string
local function InteractionName()
    local kind = GameUtils.Read("GetInteractionType")
    for _, name in ipairs(INTERACTIONS) do
        local constant = rawget(_G, "INTERACTION_" .. name)
        if constant ~= nil and constant == kind then
            return string.lower(name)
        end
    end
    return "interaction " .. tostring(kind)
end

---@return table
local function Store()
    return ErrorCatcher.state.store
end

---@param name string A store call that has just been made
local function OnCall(name)
    local visit = Store().visit
    if not visit then
        return
    end
    local caller = StoreUtils.NOT_READ
    if visit.traced < MAX_TRACED then
        visit.traced = visit.traced + 1
        caller = TrailActions.Caller()
    end
    StoreUtils.Add(visit.calls, name, caller)
end

---A step after a merchant opened: what the add-ons did with it.
---@param visit table
local function FirstMoments(visit)
    if Store().visit ~= visit or not visit.written or (#visit.calls == 0 and visit.sells == 0) then
        return
    end
    Log.Detail.Line("%s, first %.1f s: %s; sell receipts %d%s", visit.kind, FIRST_MS / 1000, StoreUtils.Words(visit.calls),
        visit.sells, StoreUtils.SellersNote(visit.calls))
end

---End the visit under way.
---@param note string|nil Why, when it is not the merchant closing
local function Close(note)
    local store = Store()
    local visit = store.visit
    if not visit then
        return
    end
    store.visit = nil
    SessionActions.Note(visit.kind .. " closed")
    if visit.written then
        Log.Detail.Line("%s closed after %d s%s: %s; sell receipts %d, buy receipts %d; add-on pool %s -> %s MB, Lua heap %s -> %s MB%s",
            visit.kind, math.max(0, math.floor(GameUtils.GameClock() - visit.openedAt)), note and (" (" .. note .. ")") or "",
            StoreUtils.Words(visit.calls), visit.sells, visit.buys, Figure(visit.pool, "%.1f"), Figure(GameUtils.Pool(), "%.1f"),
            Figure(visit.heap, "%.1f"), Figure(GameUtils.HeapMB(), "%.1f"), StoreUtils.SellersNote(visit.calls))
    end
end

---@param kind string "store" | "fence"
local function Open(kind)
    local store = Store()
    if store.visit then
        -- One visit, however many events open it. One still open long after is a visit whose closing event
        -- never came: it ends here, or it would take every later merchant's calls for its own.
        if GameUtils.GameClock() - store.visit.openedAt < SAME_VISIT_SECONDS then
            return
        end
        Close("no closing event came before the next merchant opened")
    end
    store.visits = store.visits + 1
    local visit = {
        kind = kind,
        name = GameUtils.InteractName(),
        openedAt = GameUtils.GameClock(),
        calls = {},
        traced = 0,
        sells = 0,
        buys = 0,
        pool = GameUtils.Pool(),
        heap = GameUtils.HeapMB(),
        written = store.visits <= MAX_VISITS,
    }
    store.visit = visit
    SessionActions.Note(string.format("%s opened (%s)", kind, visit.name))
    if visit.written then
        local bag = rawget(_G, "BAG_BACKPACK")
        local junk = GameUtils.Read("HasAnyJunk", bag, false)
        Log.Detail.Line("%s opened: %s (%s%s); junk in the bag: %s; bag %s/%s slots; %s items for sale, %s to buy back; add-on pool %s MB, Lua heap %s MB | %d s after UI load, zone=%s",
            kind, visit.name, InteractionName(),
            GameUtils.Read("IsInteractingWithMyAssistant") == true and ", your own assistant" or "",
            junk == true and "yes" or (junk == false and "no" or "?"),
            Figure(GameUtils.Read("GetNumBagUsedSlots", bag), "%d"), Figure(GameUtils.Read("GetBagSize", bag), "%d"),
            Figure(GameUtils.Read("GetNumStoreItems"), "%d"), Figure(GameUtils.Read("GetNumBuybackItems"), "%d"),
            Figure(visit.pool, "%.1f"), Figure(visit.heap, "%.1f"), SessionActions.Age(), GameUtils.ZoneName())
    end
    SessionActions.RequestSave(true)
    zo_callLater(GameUtils.Guard("Store.FirstMoments", function()
        FirstMoments(visit)
    end), FIRST_MS)
end

---Follow the calls a merchant takes. At file scope, with the other hooks.
---@return string[] installed Names of the functions followed
function StoreActions.Install()
    local installed = {}
    for _, name in ipairs(STORE_CALLS) do
        -- Asked in this order: a name the game keeps private is asked about first, by Global.
        local placed = GameUtils.Global(name) ~= nil and not GameUtils.IsProtected(name) and GameUtils.SecureHookGlobal(name, "Store." .. name, function()
            OnCall(name)
        end)
        if placed then
            installed[#installed + 1] = name
        end
    end
    return installed
end

---At this add-on's own load event.
function StoreActions.Register()
    local function On(eventName, label, handler)
        local event = _G[eventName]
        if event ~= nil then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, event, GameUtils.Guard(label, handler))
        end
    end
    On("EVENT_OPEN_STORE", "Store.OnOpen", function() Open("store") end)
    On("EVENT_OPEN_FENCE", "Store.OnOpenFence", function() Open("fence") end)
    On("EVENT_CLOSE_STORE", "Store.OnClose", function() Close() end)
    On("EVENT_SELL_RECEIPT", "Store.OnSellReceipt", function()
        local visit = Store().visit
        if visit then
            visit.sells = visit.sells + 1
        end
    end)
    On("EVENT_BUY_RECEIPT", "Store.OnBuyReceipt", function()
        local visit = Store().visit
        if visit then
            visit.buys = visit.buys + 1
        end
    end)
end

ErrorCatcher.StoreActions = StoreActions
