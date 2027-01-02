-- Crafting order: has the pieces of the open orders made by LibLazyCrafting at the station you open.
-- An order also has: gear = { [n] = what to make }, begun = { [n] = unique id of the piece in work },
-- made = { [n] = true }, paused, told (the "Order ready" pop-up was up), account (who took it)

local QOL = FurysQualityOfLife
local Glyphs = QOL.CraftGlyphs
local I = QOL.orderInner
local Orders, SamePiece, CraftedIn, ShareOut = I.Orders, I.SamePiece, I.CraftedIn, I.ShareOut

local NAME = QOL.name .. "CraftQueue"
local GLUE = "glue"          -- reference of glyphs that were lying in the backpack already
local ARRIVE_MS = 200        -- the station's own screen and other addons open first
local BUSY_MS = 500          -- another piece is being made: look again
local SETTLE_MS = 1000       -- a finished piece and its glyph show in the backpack a moment later
local MAX_RETRIES = 3        -- a glyph the game did not put on is tried again this often per visit
local BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
local STATIONS = { [CRAFTING_TYPE_BLACKSMITHING] = true, [CRAFTING_TYPE_CLOTHIER] = true, [CRAFTING_TYPE_WOODWORKING] = true,
    [CRAFTING_TYPE_JEWELRYCRAFTING] = true, [CRAFTING_TYPE_ENCHANTING] = true }
-- Crafter's choice: the ten first styles and Imperial, never a rare one
local FREE_STYLES = { true, true, true, true, true, true, true, true, true, true, [34] = true }

local llc               -- our LibLazyCrafting queue, made when it is first needed
local asked = {}        -- its reference -> the row that was sent
local lastReference = 0
local sending = false   -- while rows are sent the library reports after each one
local visit             -- the open station: { station, state = "ask" | "declined" | "working" | "stuck" | "done", retries }
I.stuck = {}            -- stop key -> { title, text }: what was missing at the last visit

local function OnLibraryEvent(...) I.OnLibraryEvent(...) end

function I.Library()
    llc = llc or LibLazyCrafting:AddRequestingAddon(NAME, false, OnLibraryEvent, nil, FREE_STYLES)
    return llc
end

-- Nothing the library says between two calls is meant for us (I.Quiet(true), then I.Quiet(false)).
function I.Quiet(on) sending = on end

-- One request for a piece of gear, without its glyph.
function I.Request(gear, autocraft, reference)
    local style = gear.style == 0 and LLC_FREE_STYLE_CHOICE or gear.style
    if gear.station == CRAFTING_TYPE_JEWELRYCRAFTING then style = 1 end   -- not used for jewelry
    return I.Library():CraftSmithingItemByLevel(gear.pattern, gear.isCP, gear.level, style, gear.trait + 1, false, gear.station,
        gear.set, gear.quality, autocraft, reference)
end

-- What is left to make

-- Can this account still have pieces of the order made?
function I.InWork(order)
    return not order.done and not order.paused and order.account == GetDisplayName() and (order.gear or order.glyphs) ~= nil
end

-- Orders taken before the pieces were made by us hold no gear: only their loose glyphs are made.
function I.CanCraft(order)
    return I.Ready() and (order.gear or order.glyphs) ~= nil
end

-- Pieces in work, by unique id: { bag, slot, id, link }.
local function ItemsInWork()
    local wanted, items = {}, {}
    for _, order in ipairs(Orders()) do
        for _, id in pairs(not order.done and order.begun or {}) do wanted[id] = true end
    end
    if not next(wanted) then return items end
    for _, bag in ipairs(BAGS) do
        for slot in ZO_IterateBagSlots(bag) do
            local id = GetItemUniqueId(bag, slot)
            local key = id and Id64ToString(id)
            if key and wanted[key] then
                items[key] = { bag = bag, slot = slot, id = id, link = GetItemLink(bag, slot) }
            end
        end
    end
    return items
end

-- A piece in work: what it still needs, nil when it is finished.
local function NextStep(order, piece, gear, item)
    if GetItemLinkFunctionalQuality(item.link) < gear.quality then
        return "improve", gear.station
    end
    if gear.enchant and not SamePiece(order.links[piece], item.link) then
        return "glyph", CRAFTING_TYPE_ENCHANTING
    end
    order.made = order.made or {}
    order.made[piece] = true
end

-- Is the finished item in this backpack slot another piece's, still in work or just finished?
local function IsInWork(slot, items)
    return items[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))] ~= nil
end

local function RowFor(order, piece, share, items)
    local gear, runes = order.gear and order.gear[piece], order.glyphs and order.glyphs[piece]
    if not gear and not runes or order.sent[piece] or order.made and order.made[piece] then
        return nil
    end
    local item = order.begun and items[order.begun[piece]]
    local step, station = "make", gear and gear.station
    if item then
        step, station = NextStep(order, piece, gear, item)
        if not step then return nil end
    elseif share[piece] and not IsInWork(share[piece], items) then
        return nil
    elseif runes then
        step, station = "loose", CRAFTING_TYPE_ENCHANTING
    end
    return { order = order, piece = piece, gear = gear, runes = runes, item = item, step = step, station = station }
end

-- Everything that is left: a list of { order, rows }, oldest order first; and the shares.
function I.Left()
    local list, items, shares = {}, ItemsInWork(), ShareOut()
    for _, order in ipairs(Orders()) do
        if I.InWork(order) then
            local rows = {}
            for piece = 1, #order.links do
                rows[#rows + 1] = RowFor(order, piece, shares[order], items)
            end
            list[#list + 1] = { order = order, rows = rows }
        end
    end
    return list, shares
end

-- Can this step be done at the open station? Improving works at any station of its kind.
function I.IsHere(row)
    if GetCraftingInteractionType() ~= row.station then return false end
    return row.step ~= "make" or LibLazyCrafting.canCraftSmithingItemHere(row.station, row.gear.set)
end

local function RowsHere()
    local here = {}
    for _, left in ipairs((I.Left())) do
        for _, row in ipairs(left.rows) do
            if I.IsHere(row) then here[#here + 1] = row end
        end
    end
    return here
end

-- Making it

-- A finished glyph for this row that lies in the backpack; it leaves the list.
local function SpareGlyph(row, spare)
    local gear = row.gear
    local _, _, _, want = Glyphs.Runes(gear.enchant, gear.isCP, gear.level, gear.quality)
    for at, item in ipairs(spare) do
        if Glyphs.Is(item.link) and Glyphs.Same(want, item.link) then
            return table.remove(spare, at)
        end
    end
end

-- The glyphs in the backpack that no order asks for by themselves.
local function SpareGlyphs()
    local taken, spare = {}, {}
    for _, share in pairs(ShareOut()) do
        for _, slot in pairs(share) do taken[slot] = true end
    end
    for _, item in ipairs(CraftedIn(BAG_BACKPACK)) do
        if not taken[item.slot] then spare[#spare + 1] = item end
    end
    return spare
end

-- All rows are looked up before the first one is sent: a request starts the work, and then the game
-- no longer says what can be made.
local function SendGlyphs(rows)
    local spare, ready = SpareGlyphs(), {}
    local glue = { Requester = NAME, reference = GLUE, glyphInfo = {}, equipInfo = {} }
    for _, row in ipairs(rows) do
        local gear = row.gear
        local glyph = row.step == "glyph" and SpareGlyph(row, spare)
        if glyph then
            glue.glyphInfo[#glue.glyphInfo + 1] = { uniqueId = GetItemUniqueId(BAG_BACKPACK, glyph.slot) }
            glue.equipInfo[#glue.equipInfo + 1] = { uniqueId = row.item.id }
        else
            local runes = row.runes or { Glyphs.Runes(gear.enchant, gear.isCP, gear.level, gear.quality) }
            if Glyphs.CanMake(llc, { runes[1], runes[2], runes[3] }) then
                ready[#ready + 1] = { row = row, runes = runes }
            end
        end
    end
    if #glue.glyphInfo > 0 then LibLazyCrafting.applyGlyphToItem(glue) end
    for _, glyph in ipairs(ready) do
        local row, runes = glyph.row, glyph.runes
        lastReference = lastReference + 1
        asked[lastReference] = row
        -- with a finished piece beside it, the library puts the glyph on that piece
        local onto = row.item and { equipInfo = { { uniqueId = row.item.id } } } or nil
        llc:CraftEnchantingItemId(runes[1], runes[2], runes[3], true, lastReference, onto)
    end
end

local function SendGear(rows)
    for _, row in ipairs(rows) do
        lastReference = lastReference + 1
        asked[lastReference] = row
        row.reference = lastReference
        if row.step == "make" then
            I.Request(row.gear, true, lastReference)
        else
            llc:ImproveSmithingItem(row.item.bag, row.item.slot, row.gear.quality, true, lastReference)
        end
    end
end

-- Our requests must not stay first in line when they can't be made: other addons' pieces wait behind.
local function StopMaking()
    if llc then llc:SetAllAutoCraft(false) end
end

local LookSoon

-- Sends what can be done at the open station. Our queue is filled anew each time.
local function Send()
    if not visit or GetCraftingInteractionType() ~= visit.station then return end
    if ZO_CraftingUtils_IsPerformingCraftProcess() then
        StopMaking()   -- only the piece in work is finished, else the old queue runs to its end first
        zo_callLater(function() Send() end, BUSY_MS)
        return
    end
    I.Library():cancelItem()
    asked = {}
    visit.state = "working"
    local rows = RowsHere()
    I.Quiet(true)
    if visit.station == CRAFTING_TYPE_ENCHANTING then SendGlyphs(rows) else SendGear(rows) end
    I.Quiet(false)
    LookSoon()
end

-- The library stopped: try a glyph again that did not go on, else say what is missing.
local function Stopped(here)
    for _, row in ipairs(here) do
        if row.step == "glyph" and visit.retries < MAX_RETRIES and SpareGlyph(row, SpareGlyphs()) then
            visit.retries = visit.retries + 1
            Send()
            return
        end
    end
    visit.state = "stuck"
    QOL.CraftNeeds.Explain(here, llc)
end

local looks = 0
function LookSoon()
    looks = looks + 1
    local mine = looks
    zo_callLater(function()
        if mine ~= looks then return end   -- something happened since: its own look follows
        if visit and visit.state == "working" and not ZO_CraftingUtils_IsPerformingCraftProcess() then
            local here = RowsHere()
            if #here > 0 then Stopped(here) else visit.state = "done" end
        end
        I.ShowPanel()
    end, SETTLE_MS)
end

function I.OnLibraryEvent(event, _, result)
    if sending or not visit and event == LLC_NO_FURTHER_CRAFT_POSSIBLE then return end
    local row = result and asked[result.reference]
    if row and row.step == "make" and result.slot and (event == LLC_INITIAL_CRAFT_SUCCESS or event == LLC_CRAFT_SUCCESS) then
        row.order.begun = row.order.begun or {}
        row.order.begun[row.piece] = Id64ToString(GetItemUniqueId(BAG_BACKPACK, result.slot))
    elseif row and row.step == "loose" and event == LLC_CRAFT_SUCCESS then
        row.order.made = row.order.made or {}
        row.order.made[row.piece] = true
    end
    if row or event == LLC_NO_FURTHER_CRAFT_POSSIBLE or result and result.reference == GLUE then
        LookSoon()
    end
end

-- The stations

local function OnFailed()
    StopMaking()
    LookSoon()
end

function I.StartHere()
    if visit then Send() end
end

function I.Visit() return visit end

local function Arrive(station)
    if GetCraftingInteractionType() ~= station then return end
    local here = RowsHere()
    if #here == 0 then
        I.ShowPanel()
        return
    end
    visit = { station = station, state = "ask", retries = 0 }
    for _, row in ipairs(here) do I.stuck[I.StopKey(row)] = nil end
    if I.PanelIsUp() and DolgubonSetCrafter and DolgubonSetCrafter.close then
        DolgubonSetCrafter.close(true)   -- true = hide: its window opens by itself at every station
    end
    if QOL.SV().craftAsk then
        I.AskStation(here, function() Send() end, function()
            visit.state = "declined"
            I.ShowPanel()
        end)
    else
        Send()
    end
    I.ShowPanel()
end

local function OnStation(_, station)
    if STATIONS[station] then zo_callLater(function() Arrive(station) end, ARRIVE_MS) end
end

local function OnLeave()
    StopMaking()
    I.CloseAsk()
    visit = nil
    zo_callLater(function()
        I.OrdersChanged()
        if GetCraftingInteractionType() == CRAFTING_TYPE_INVALID then I.ShowReady() end
    end, SETTLE_MS)
end

-- Listens for stations only while an order of this account is in work.
local watching = false
local function Watch()
    local needed = false
    if I.Ready() then
        for _, order in ipairs(Orders()) do needed = needed or I.InWork(order) end
    end
    if needed == watching then return needed end
    watching = needed
    if needed then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT, OnStation)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_END_CRAFTING_STATION_INTERACT, OnLeave)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, OnFailed)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_END_CRAFTING_STATION_INTERACT)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CRAFT_FAILED)
    end
    return needed
end

-- Also stops the pieces of an order that was stopped or removed at the open station.
function I.OrdersChanged()
    local needed = Watch()
    if not needed and visit then
        StopMaking()
        visit = nil
    elseif visit and visit.state == "working" then
        Send()
    end
    I.ShowPanel()
end

-- An order was taken, or goes on. A station that is open already counts as just opened.
function I.StartOrder(order)
    order.paused, order.told = nil, nil
    order.account = GetDisplayName()
    QOL.SV().craftPanelOff = nil
    I.OrdersChanged()
    OnStation(nil, GetCraftingInteractionType())
end

function I.PauseOrder(order)
    order.paused = true
    I.OrdersChanged()
end

-- Pieces that were made but are neither mailed nor in the backpack or the bank.
function I.LostPieces(order, mine)
    local lost, bank = {}, nil
    for piece in pairs(order.made or {}) do
        if not order.sent[piece] and not mine[piece] then
            bank = bank or CraftedIn(BAG_BANK, BAG_SUBSCRIBER_BANK)
            if not I.TakeMatch(bank, order.links[piece]) then lost[#lost + 1] = piece end
        end
    end
    return lost
end

function I.MakeLostAgain(order, mine)
    for _, piece in ipairs(I.LostPieces(order, mine)) do
        order.made[piece] = nil
        if order.begun then order.begun[piece] = nil end
    end
    I.StartOrder(order)
end
