-- Fury's Quality of Life - House editor, the work (round 2). Moves placed furniture exactly: one item,
-- a group, a layout pattern, the helpers quick setup, and backups of where everything stands. The
-- window is in the other HouseEditor files. Nothing here runs or is registered until the feature is on and
-- you are in a house where you may edit (HouseEditorKeys.lua starts it).

local QOL = FurysQualityOfLife
local HE = {}
HE.inner = {}   -- what HouseEditor.lua shares with the saves and the shapes
local I = HE.inner

QOL.HE = HE

local NAME = QOL.name .. "HouseEditorWork"
local PACE = 120            -- ms at least between two moves
local PACE_PLACE = 400      -- ms at least after placing or putting away an item
local WAIT = 1200           -- ms at most to wait for the game to say a request is done
local RETRY = 300           -- ms before a refused request is tried again
local TRIES = 3
local GIMBAL = math.rad(0.02)   -- a tilt of exactly 90 degrees makes the game swap axes
local KEEP_UNDO = 20        -- undo steps kept (this visit only)
local CLOSE_CM, CLOSE_RAD = 0.5, math.rad(0.05)
local LANDED_CM = 2         -- the game rounds a spot a little
local SETTLE = 400          -- ms before linked items are looked at once more
local ECHO = 1500           -- ms in which the game may tell of our own move again
local TWO_PI = 2 * math.pi
local HALF_PI = math.pi / 2

HE.group = {}               -- furniture ids, in the order picked
HE.undo, HE.redo = {}, {}
HE.known = {}               -- where every item stood when last seen (for undoing hand moves)

-- Items
function HE.Key(id) return Id64ToString(id) end

function HE.HouseKey()
    local houseId = GetCurrentZoneHouseId()
    if houseId == 0 then return nil end
    return houseId .. GetCurrentHouseOwner()
end

function HE.CanEdit()
    if GetCurrentZoneHouseId() == 0 then return false end
    return IsOwnerOfCurrentHouse() or HasAnyEditingPermissionsForCurrentHouse()
end

function HE.Placed(id)
    if not id then return false end
    local name = GetPlacedHousingFurnitureInfo(id)
    return name ~= nil and name ~= ""
end

function HE.Name(id)
    local name = GetPlacedHousingFurnitureInfo(id)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name or "")
end

function HE.Spot(id)
    local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
    local p, yw, r = HousingEditorGetFurnitureOrientation(id)
    return { id = id, x = x, y = y, z = z, p = p, yw = yw, r = r }
end

-- The item's size in cm, and the middle of its box seen from its own spot.
function HE.Size(id)
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureLocalBounds(id)
    local w, h, d = (x2 - x1) * 100, (y2 - y1) * 100, (z2 - z1) * 100
    if w <= 1 or d <= 1 then
        return { w = 100, h = 100, d = 100, cx = 0, cy = 0, cz = 0 }
    end
    return { w = w, h = h, d = d, cx = (x1 + x2) * 50, cy = y1 * 100, cz = (z1 + z2) * 50 }
end

-- The box around a placed item (cm): middle x, bottom y, middle z, top y, widest side.
function HE.Box(id)
    local x1, y1, z1, x2, y2, z2 = HousingEditorGetFurnitureWorldBounds(id)
    if x2 - x1 < 1 and z2 - z1 < 1 then
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        return x, y, z, y + 100, 100
    end
    return (x1 + x2) / 2, y1, (z1 + z2) / 2, y2, math.max(x2 - x1, z2 - z1)
end

function HE.AllPlaced()
    local list = {}
    local id = GetNextPlacedHousingFurnitureId()
    while id do
        list[#list + 1] = id
        id = GetNextPlacedHousingFurnitureId(id)
    end
    return list
end

-- The item you look at in the housing editor, or the one you have picked up there.
function HE.Target()
    local id = HousingEditorGetSelectedFurnitureId()
    if HE.Placed(id) then return id end
    id = HousingEditorGetTargetInfo()
    if HE.Placed(id) then return id end
    return nil
end

local function Angle(a)
    a = a % TWO_PI
    if a < 0 then a = a + TWO_PI end
    return a
end

function HE.SameAngle(a, b)
    local diff = math.abs(Angle(a) - Angle(b))
    return diff < CLOSE_RAD or TWO_PI - diff < CLOSE_RAD
end

local function InPlace(now, to)
    return math.abs(now.x - to.x) < CLOSE_CM and math.abs(now.y - to.y) < CLOSE_CM
        and math.abs(now.z - to.z) < CLOSE_CM and HE.SameAngle(now.p, to.p)
        and HE.SameAngle(now.yw, to.yw) and HE.SameAngle(now.r, to.r)
end

-- Requests: one at a time. The next one goes out when the game says the last one is done (or after
-- WAIT), never sooner than PACE. A refused request is tried again. Every batch can be undone. A
-- request m: a move { id, x, y, z, p, yw, r }; kind = "place" { itemId or collectible, x ..
local queue, at, moved, failed, missing, onFinish
local waiting, confirmed, sentAt, pace, tries
local again                 -- the batch has linked items: check them once more at the end
local refusal               -- why the game refused the first request of this batch, or nil
-- refusals that stay the same however often we ask
local FINAL = {
    [HOUSING_REQUEST_RESULT_HIGH_IMPACT_COLLECTIBLE_PLACE_LIMIT] = true,
    [HOUSING_REQUEST_RESULT_HIGH_IMPACT_ITEM_PLACE_LIMIT] = true,
    [HOUSING_REQUEST_RESULT_LOW_IMPACT_COLLECTIBLE_PLACE_LIMIT] = true,
    [HOUSING_REQUEST_RESULT_LOW_IMPACT_ITEM_PLACE_LIMIT] = true,
    [HOUSING_REQUEST_RESULT_PERMISSION_FAILED] = true,
}
local mine = {}             -- items we asked the game to move -> until when a "moved" is ours

function HE.Busy() return queue ~= nil end

-- The game's own words for why something of the last batch was refused, or nil.
function HE.Refusal()
    return refusal and GetString("SI_HOUSINGREQUESTRESULT", refusal)
end

-- Did the last request do what it asked? Only its place is compared: the game can write the same turn
-- in other angles.
local function Landed(m)
    if m.kind == "place" then return m.newId ~= nil end
    if m.kind == "remove" then return not HE.Placed(m.id) end
    if not HE.Placed(m.id) then return false end
    local x, y, z = HousingEditorGetFurnitureWorldPosition(m.id)
    return math.abs(x - m.x) < LANDED_CM and math.abs(y - m.y) < LANDED_CM and math.abs(z - m.z) < LANDED_CM
end

-- An item that only holds its place (m.holds) is not counted as moved.
local function CountMoved(m, by)
    if not m.holds then moved = moved + by end
end

-- The answer to the last request is in, or its time is up: counts it.
local function Settle()
    waiting.landed = Landed(waiting)
    if waiting.landed then CountMoved(waiting, 1) else failed = failed + 1 end
    waiting = nil
end

local function Finish()
    if waiting then Settle() end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Move")
    local done = onFinish
    local a, b, c = moved, failed, missing
    queue, onFinish = nil, nil
    HE.OnProgress()
    if done then done(a, b, c) end
end

local function Tilt(p)
    local part = p % HALF_PI
    if p % TWO_PI > 1e-4 and (part < 1e-4 or HALF_PI - part < 1e-4) then return p + GIMBAL end
    return p
end

local function Send(m)
    local x, y, z = zo_round(m.x or 0), zo_round(m.y or 0), zo_round(m.z or 0)
    if m.kind == "place" then
        if m.collectible then
            return HousingEditorRequestCollectiblePlacement(m.collectible, x, y, z, Tilt(m.p), m.yw, m.r)
        end
        local bag, slot = HE.FindInBags(m.itemId)
        if not bag then return nil end
        return HousingEditorRequestItemPlacement(bag, slot, x, y, z, Tilt(m.p), m.yw, m.r)
    elseif m.kind == "remove" then
        return HousingEditorRequestRemoveFurniture(m.id)
    end
    mine[HE.Key(m.id)] = GetGameTimeMilliseconds() + 5000
    return HousingEditorRequestChangePositionAndOrientation(m.id, x, y, z, Tilt(m.p), m.yw, m.r)
end

-- true: there is nothing to send for this request
local function Skip(m)
    if m.kind == "place" then return false end
    if not HE.Placed(m.id) then
        missing = missing + 1
        return true
    end
    if m.kind == "remove" then return false end
    return InPlace(HE.Spot(m.id), m)
end

local function ReportProgress()
    HE.OnProgress(at, #queue)
end

-- Linked items travel with their parent, and that news can come after we sent them to their spot. Puts
-- those that don't stand right back in the queue, once.
local function CheckLinked()
    again = false
    for i = 1, #queue do
        local m = queue[i]
        if not m.kind and HE.Placed(m.id) and not Landed(m) then
            if m.landed then
                CountMoved(m, -1)
            elseif m.landed == false then
                failed = failed - 1
            end
            queue[#queue + 1] = m
        end
    end
end

local function Tick()
    if not queue then return end
    local now = GetGameTimeMilliseconds()
    if waiting then
        if not confirmed and now - sentAt < WAIT then return end
        Settle()
    end
    if now - sentAt < pace then return end
    while true do
        local m = queue[at + 1]
        if not m and again then
            if now - sentAt < SETTLE then return end
            CheckLinked()
            m = queue[at + 1]
        end
        if not m then
            Finish()
            return
        end
        if Skip(m) then
            at, tries = at + 1, 0
        else
            local result = Send(m)
            if result == HOUSING_REQUEST_RESULT_SUCCESS then
                at, tries = at + 1, 0
                waiting, confirmed, sentAt = m, false, now
                pace = m.kind and PACE_PLACE or PACE
                ReportProgress()
                return
            end
            tries = tries + 1
            if result == nil or FINAL[result] or tries >= TRIES then
                refusal = refusal or result
                failed, at, tries, m.landed = failed + 1, at + 1, 0, false
            else
                sentAt, pace = now, RETRY
                return
            end
        end
    end
end

local function Remember(entries)
    HE.undo[#HE.undo + 1] = entries
    if #HE.undo > KEEP_UNDO then table.remove(HE.undo, 1) end
    HE.redo = {}
end

-- kind "undo" / "redo" leaves the history alone; "more" adds to the newest undo step.
function HE.Run(moves, kind, finished)
    if queue or #moves == 0 then return false end
    if kind ~= "undo" and kind ~= "redo" then
        local tilted
        moves, tilted = HE.WithLinked(moves)
        local entries = kind == "more" and HE.undo[#HE.undo] or nil
        if not entries then
            entries = {}
            Remember(entries)
        end
        for _, m in ipairs(moves) do
            if m.kind == "place" then
                entries[#entries + 1] = { placed = m }
            elseif not m.kind and HE.Placed(m.id) then
                local before = HE.Spot(m.id)
                before.holds = m.holds
                entries[#entries + 1] = { before = before, after = m }
            end
        end
        for _, spot in ipairs(tilted) do entries[#entries + 1] = { before = spot } end
    end
    HE.Watch(true)
    queue, again = HE.ParentsFirst(moves)
    at, moved, failed, missing, onFinish = 0, 0, 0, 0, finished
    waiting, confirmed, sentAt, pace, tries, refusal = nil, false, 0, 0, 0, nil
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Move", 40, Tick)
    Tick()
    return true
end

function HE.Stop()
    if queue then Finish() end
end

-- Takes the newest step back: moved items return, items that came out of your bags go back.
function HE.Undo(finished)
    if queue then return false end
    local entries = table.remove(HE.undo)
    if not entries then return false end
    local moves, placed = {}, false
    for i = #entries, 1, -1 do
        local e = entries[i]
        if e.placed then
            placed = true
            if e.placed.newId then moves[#moves + 1] = { kind = "remove", id = e.placed.newId } end
        else
            moves[#moves + 1] = e.before
        end
    end
    if not placed then HE.redo[#HE.redo + 1] = entries end
    if #moves == 0 then return false end
    return HE.Run(moves, "undo", finished)
end

function HE.Redo(finished)
    if queue then return false end
    local entries = table.remove(HE.redo)
    if not entries then return false end
    HE.undo[#HE.undo + 1] = entries
    local moves = {}
    for i = 1, #entries do moves[#moves + 1] = entries[i].after end   -- a carried item has none
    return HE.Run(moves, "redo", finished)
end

-- Watching the house (from the first time the window shows in it): the game tells when an item
-- has moved, was placed or was put away. That confirms our own requests, and a move made by
-- hand in the game's editor becomes an undo step too.
local watching = false

local function OnMoved(_, id)
    local key = HE.Key(id)
    local now = HE.Spot(id)
    local before = HE.known[key]
    HE.known[key] = now
    if waiting and not waiting.kind and AreId64sEqual(waiting.id, id) then
        confirmed = true
        mine[key] = GetGameTimeMilliseconds() + ECHO
        return
    end
    if mine[key] and GetGameTimeMilliseconds() < mine[key] then return end
    mine[key] = nil
    if queue then return end
    if before and not InPlace(before, now) then
        Remember({ { before = before, after = now } })
        HE.OnChange()
    end
end

local function OnPlaced(_, id)
    HE.known[HE.Key(id)] = HE.Spot(id)
    if waiting and waiting.kind == "place" and not waiting.newId then
        waiting.newId = id
        confirmed = true
    end
    HE.OnChange()
end

local function OnRemoved(_, id)
    HE.known[HE.Key(id)] = nil
    if waiting and waiting.kind == "remove" and AreId64sEqual(waiting.id, id) then confirmed = true end
    HE.OnChange()
end

-- Another feature is about to move this item (Housefly): its move is no undo step.
function HE.Expect(id)
    if watching then mine[HE.Key(id)] = GetGameTimeMilliseconds() + 5000 end
end

function HE.Watch(on)
    if on == watching then return end
    watching = on
    local E = EVENT_MANAGER
    HE.known, mine = {}, {}
    if on then
        for _, id in ipairs(HE.AllPlaced()) do HE.known[HE.Key(id)] = HE.Spot(id) end
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_MOVED, OnMoved)
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED, OnPlaced)
        E:RegisterForEvent(NAME, EVENT_HOUSING_FURNITURE_REMOVED, OnRemoved)
    else
        E:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_MOVED)
        E:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_PLACED)
        E:UnregisterForEvent(NAME, EVENT_HOUSING_FURNITURE_REMOVED)
    end
end

-- Leaving the house: the history belongs to the house you were in.
function HE.Forget()
    HE.Stop()
    HE.Watch(false)
    HE.group, HE.undo, HE.redo = {}, {}, {}
end

-- Furnishings that are not placed: your bags, the bank, storage chests and the Furniture Vault.
local BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TWO,
    BAG_HOUSE_BANK_THREE, BAG_HOUSE_BANK_FOUR, BAG_HOUSE_BANK_FIVE, BAG_HOUSE_BANK_SIX, BAG_HOUSE_BANK_SEVEN,
    BAG_HOUSE_BANK_EIGHT, BAG_HOUSE_BANK_NINE, BAG_HOUSE_BANK_TEN, BAG_FURNITURE_VAULT }
local found = {}            -- item id -> { bag, slot } where one was last seen

function HE.FindInBags(itemId)
    local last = found[itemId]
    if last and GetItemId(last[1], last[2]) == itemId then return last[1], last[2] end
    for _, bag in ipairs(BAGS) do
        for slot in ZO_IterateBagSlots(bag) do   -- lean-ok: the game has no lookup of a bag slot by item id
            if GetItemId(bag, slot) == itemId then
                found[itemId] = { bag, slot }
                return bag, slot
            end
        end
    end
    found[itemId] = nil
    return nil
end

-- Every kind of furnishing you carry or store: { { itemId, name, count, bag, slot } } A to Z,
-- and the same by item id.
-- A new kind for a furniture item (added to the list), or false for any other item.
local function NewKind(list, itemId, bag, slot)
    if not IsItemLinkPlaceableFurniture(GetItemLink(bag, slot)) then return false end
    local kind = { itemId = itemId, count = 0, bag = bag, slot = slot,
        name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(bag, slot)) }
    list[#list + 1] = kind
    return kind
end

function HE.BagKinds()
    local byId, list = {}, {}
    for _, bag in ipairs(BAGS) do
        for slot in ZO_IterateBagSlots(bag) do
            local itemId = GetItemId(bag, slot)
            local kind = itemId ~= 0 and byId[itemId]
            if itemId ~= 0 and kind == nil then
                kind = NewKind(list, itemId, bag, slot)
                byId[itemId] = kind
            end
            if kind then kind.count = kind.count + GetSlotStackSize(bag, slot) end
        end
    end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    return list, byId
end

-- What a placed item is: its item id (0 for a collectible) and its collectible id (0 for an item).
function HE.Ident(id)
    -- GetCollectibleIdFromFurnitureId gives a made-up number for an item, so the links decide.
    local link, collectibleLink = GetPlacedFurnitureLink(id, LINK_STYLE_DEFAULT)
    if link ~= "" then return GetItemLinkItemId(link), 0 end
    if collectibleLink ~= "" then return 0, GetCollectibleIdFromFurnitureId(id) end
    return 0, 0
end

-- The size of a kind of furnishing in a bag, from one of it that already stands in this house.
function HE.SizeInBag(bag, slot)
    local dataId = GetItemFurnitureDataId(bag, slot)
    for _, id in ipairs(HE.AllPlaced()) do
        local _, _, other = GetPlacedHousingFurnitureInfo(id)
        if other == dataId then return HE.Size(id) end
    end
    return nil
end

I.TWO_PI, I.HALF_PI = TWO_PI, HALF_PI
