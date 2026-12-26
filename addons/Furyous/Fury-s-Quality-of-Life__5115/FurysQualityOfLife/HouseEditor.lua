-- Fury's Quality of Life - House editor, the work (round 2). Moves placed furniture exactly: one item,
-- a group, a layout pattern, the helpers quick setup, and backups of where everything stands. The
-- window is in the other HouseEditor files. Nothing here runs or is registered until the feature is on and
-- you are in a house where you may edit (HouseEditorKeys.lua starts it).

local QOL = FurysQualityOfLife
local HE = {}
QOL.HE = HE

local NAME = QOL.name .. "HouseEditorWork"
local PACE = 120            -- ms at least between two moves
local PACE_PLACE = 400      -- ms at least after placing or putting away an item
local WAIT = 1200           -- ms at most to wait for the game to say a request is done
local RETRY = 300           -- ms before a refused request is tried again
local TRIES = 3
local GIMBAL = math.rad(0.02)   -- a tilt of exactly 90 degrees makes the game swap axes
local KEEP_AUTO = 3         -- automatic backups kept per house
local KEEP_UNDO = 20        -- undo steps kept (this visit only)
local AUTO_GAP = 5 * 60     -- seconds: at most one automatic backup this often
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

-- The answer to the last request is in, or its time is up: counts it.
local function Settle()
    waiting.landed = Landed(waiting)
    if waiting.landed then moved = moved + 1 else failed = failed + 1 end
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
                moved = moved - 1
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
                entries[#entries + 1] = { before = HE.Spot(m.id), after = m }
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

-- Backups: one packed text per backup, so they load fast:
-- "id,x,y,z,pitch,yaw,roll,itemId,collectibleId;...".
local function Store()
    local sv = QOL.SV()
    sv.heBackups = sv.heBackups or {}
    local key = HE.HouseKey()
    if not key then return nil end
    sv.heBackups[key] = sv.heBackups[key] or { auto = {}, named = {} }
    return sv.heBackups[key]
end

-- The game cuts a saved text at about 2,000 bytes. A backup was one long text (about 75 bytes per
-- item), so after a reload only its first 25 or so items were left. It is saved as a list of short
-- texts now, each well under the limit, cut between items.
local PACK_BYTES = 1500
-- withBox = true adds the item's box, seen from its own spot, for the preview of a copy.
local function Pack(list, withBox)
    local chunks, parts, bytes, count = {}, {}, 0, 0
    for _, id in ipairs(list) do
        local s = HE.Spot(id)
        local itemId, collectible = HE.Ident(id)
        local record = string.format("%s,%d,%d,%d,%.4f,%.4f,%.4f,%d,%d", HE.Key(id), zo_round(s.x),
            zo_round(s.y), zo_round(s.z), s.p, s.yw, s.r, itemId, collectible)
        if withBox then
            local x, bottom, z, _, wide = HE.Box(id)
            record = string.format("%s,%d,%d,%d,%d", record, zo_round(x - s.x), zo_round(bottom - s.y),
                zo_round(z - s.z), zo_round(wide))
        end
        if #parts > 0 and bytes + #record + 1 > PACK_BYTES then
            chunks[#chunks + 1] = table.concat(parts, ";")
            parts, bytes = {}, 0
        end
        parts[#parts + 1] = record
        bytes = bytes + #record + 1
        count = count + 1
    end
    if #parts > 0 then chunks[#chunks + 1] = table.concat(parts, ";") end
    return chunks, count
end

-- name = nil: an automatic backup (skipped when the last one is less than AUTO_GAP old).
function HE.SaveBackup(name)
    local store = Store()
    if not store then return nil end
    local now = GetTimeStamp()
    if not name then
        local last = store.auto[#store.auto]
        if last and now - last.t < AUTO_GAP then return nil end
    end
    local data, count = Pack(HE.AllPlaced())
    local entry = { t = now, n = count, d = data, name = name }
    if name then
        store.named[#store.named + 1] = entry
    else
        store.auto[#store.auto + 1] = entry
        while #store.auto > KEEP_AUTO do table.remove(store.auto, 1) end
    end
    return entry
end

-- Newest first: { entry, auto = true/false }
function HE.Backups()
    local list = {}
    local store = Store()
    if not store then return list end
    for _, entry in ipairs(store.named) do list[#list + 1] = { entry = entry, auto = false } end
    for _, entry in ipairs(store.auto) do list[#list + 1] = { entry = entry, auto = true } end
    table.sort(list, function(a, b) return a.entry.t > b.entry.t end)
    return list
end

function HE.DeleteBackup(entry)
    local store = Store()
    if not store then return end
    for _, list in ipairs({ store.auto, store.named }) do
        for i = #list, 1, -1 do   -- lean-ok: removes every copy, searches for nothing
            if list[i] == entry then table.remove(list, i) end
        end
    end
end

local function KindName(itemId, collectible)
    if collectible ~= 0 then return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetCollectibleName(collectible)) end
    local link = string.format("|H0:item:%d%s|h|h", itemId, string.rep(":0", 20))
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
end

-- One packed record, or nil when it was cut in the middle: every number must be there.
local function Record(text)
    local f = {}
    for part in string.gmatch(text, "[^,]+") do f[#f + 1] = part end
    if #f < 7 then return nil end
    local rec = { id = StringToId64(f[1]), x = tonumber(f[2]), y = tonumber(f[3]), z = tonumber(f[4]),
        p = tonumber(f[5]), yw = tonumber(f[6]), r = tonumber(f[7]),
        itemId = tonumber(f[8]) or 0, collectible = tonumber(f[9]) or 0,
        bx = tonumber(f[10]) or 0, by = tonumber(f[11]) or 0, bz = tonumber(f[12]) or 0, wide = tonumber(f[13]) or 100 }
    -- older backups hold a made-up collectible number for items: what those were is not known
    if rec.collectible ~= 0 and GetCollectibleName(rec.collectible) == "" then rec.collectible = 0 end
    if rec.x and rec.y and rec.z and rec.p and rec.yw and rec.r then return rec end
    return nil
end

-- The items of a backup or a copy. A backup from before the short texts is one text, not a list.
local function Records(entry)
    local records = {}
    for _, chunk in ipairs(type(entry.d) == "table" and entry.d or { entry.d }) do
        for text in string.gmatch(chunk, "[^;]+") do records[#records + 1] = Record(text) end
    end
    return records
end

-- What a restore would do. place = false leaves picked-up items out instead of placing them.
-- Where in the pool the same thing stands nearest to the spot the record had.
local function Nearest(pool, rec)
    local best, bestD
    for i, id in ipairs(pool) do
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        local d = (x - rec.x) ^ 2 + (y - rec.y) ^ 2 + (z - rec.z) ^ 2
        if not bestD or d < bestD then best, bestD = i, d end
    end
    return best
end

function HE.RestorePlan(entry, place)
    local plan = { moves = {}, back = 0, again = 0, fromBags = 0, lost = 0, lostNames = "" }
    local records, inBackup = Records(entry), {}
    for _, rec in ipairs(records) do inBackup[HE.Key(rec.id)] = true end
    -- placed items the backup does not know, by what they are
    local strangers
    local function Strangers()
        strangers = {}
        for _, id in ipairs(HE.AllPlaced()) do
            if not inBackup[HE.Key(id)] then
                local itemId, collectible = HE.Ident(id)
                local what = collectible ~= 0 and ("c" .. collectible) or ("i" .. itemId)
                strangers[what] = strangers[what] or {}
                table.insert(strangers[what], id)
            end
        end
    end
    local stock, used = nil, {}
    local lost = {}
    -- Whether one more of this thing can be placed from your collection or your bags.
    local function CanPlace(rec, what)
        if rec.collectible ~= 0 then
            local can = HousingEditorCanPlaceCollectible(rec.collectible)
            if can then strangers[what] = strangers[what] or {} end   -- a collectible stands only once
            return can
        end
        if not stock then
            local _, byId = HE.BagKinds()
            stock = byId
        end
        local kind = stock[rec.itemId]
        local can = kind and (used[rec.itemId] or 0) < kind.count
        if can then used[rec.itemId] = (used[rec.itemId] or 0) + 1 end
        return can
    end
    -- A record whose own item is gone: the nearest same thing moves there, or one is placed, or it is lost.
    local function Replace(rec)
        if not strangers then Strangers() end
        local what = rec.collectible ~= 0 and ("c" .. rec.collectible) or ("i" .. rec.itemId)
        local pool = strangers[what]
        if pool and #pool > 0 then
            rec.id = table.remove(pool, Nearest(pool, rec))
            plan.moves[#plan.moves + 1] = rec
            plan.again = plan.again + 1
            return
        end
        local can = CanPlace(rec, what)
        if can and place then
            plan.moves[#plan.moves + 1] = { kind = "place", itemId = rec.itemId,
                collectible = rec.collectible ~= 0 and rec.collectible or nil,
                x = rec.x, y = rec.y, z = rec.z, p = rec.p, yw = rec.yw, r = rec.r }
            plan.fromBags = plan.fromBags + 1
            return
        end
        plan.lost = plan.lost + 1
        if not can then
            local name = KindName(rec.itemId, rec.collectible)
            lost[name] = (lost[name] or 0) + 1
        end
    end
    for _, rec in ipairs(records) do
        if HE.Placed(rec.id) then
            plan.moves[#plan.moves + 1] = rec
            plan.back = plan.back + 1
        elseif rec.itemId == 0 and rec.collectible == 0 then
            plan.lost = plan.lost + 1
        else
            Replace(rec)
        end
    end
    local names = {}
    for name, count in pairs(lost) do names[#names + 1] = count > 1 and (name .. " x" .. count) or name end
    table.sort(names)
    if #names > 12 then
        local more = #names - 12
        for i = #names, 13, -1 do table.remove(names, i) end
        names[#names + 1] = "+" .. more
    end
    plan.lostNames = table.concat(names, ", ")
    return plan
end

-- The group
function HE.InGroup(id)
    for i, other in ipairs(HE.group) do
        if AreId64sEqual(other, id) then return i end
    end
    return nil
end

function HE.Add(id)
    if not HE.Placed(id) or HE.InGroup(id) then return false end
    HE.group[#HE.group + 1] = id
    return true
end

function HE.Remove(id)
    local i = id and HE.InGroup(id)
    if i then table.remove(HE.group, i) end
    return i ~= nil
end

-- Items picked up since they were added drop out of the group.
function HE.Clean()
    for i = #HE.group, 1, -1 do
        if not HE.Placed(HE.group[i]) then table.remove(HE.group, i) end
    end
end

function HE.AddMatching(test)
    local added = 0
    for _, id in ipairs(HE.AllPlaced()) do
        if test(id) and HE.Add(id) then added = added + 1 end
    end
    return added
end

function HE.AddNear(cm)
    local px, py, pz = GetPlayerWorldPositionInHouse()
    return HE.AddMatching(function(id)
        local x, y, z = HousingEditorGetFurnitureWorldPosition(id)
        local dx, dy, dz = x - px, y - py, z - pz
        return dx * dx + dy * dy + dz * dz <= cm * cm
    end)
end

function HE.AddKind(target)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(target)
    return HE.AddMatching(function(id)
        local _, _, other = GetPlacedHousingFurnitureInfo(id)
        return other == dataId
    end)
end

function HE.AddCategory(target)
    local _, _, dataId = GetPlacedHousingFurnitureInfo(target)
    local category, sub = GetFurnitureDataCategoryInfo(dataId)
    if not category then return 0 end
    return HE.AddMatching(function(id)
        local _, _, other = GetPlacedHousingFurnitureInfo(id)
        local c, s = GetFurnitureDataCategoryInfo(other)
        return c == category and s == sub
    end)
end

function HE.AddNamed(text)
    text = zo_strlower(zo_strtrim(text or ""))
    if text == "" then return 0 end
    return HE.AddMatching(function(id)
        return zo_plainstrfind(zo_strlower(HE.Name(id)), text)
    end)
end

-- The middle of the group (x, z), and the lowest bottom of its items (y).
function HE.Center(list)
    local sx, sz, low, n = 0, 0, nil, 0
    for _, id in ipairs(list) do
        local x, _, z = HousingEditorGetFurnitureWorldPosition(id)
        local _, bottom = HousingEditorGetFurnitureWorldBounds(id)
        sx, sz, n = sx + x, sz + z, n + 1
        if not low or bottom < low then low = bottom end
    end
    if n == 0 then return nil end
    return sx / n, low, sz / n
end

-- Moving relative to your view
function HE.Heading()
    return GetPlayerCameraHeading()
end

-- right, forward and up steps (cm) -> world dx, dy, dz
function HE.ViewStep(right, forward, up)
    local h = HE.Heading()
    local s, c = math.sin(h), math.cos(h)
    return right * c - forward * s, up, -right * s - forward * c
end

-- An item's angles after a turn by a around the up axis. A level item just gets yaw + a; for a
-- tilted one the game works it out (which way its "plus" turns is measured once).
local upSign
function HE.TurnUp(p, yw, r, a)
    if a == 0 then return p, yw, r end
    if math.abs(p) < 1e-4 and math.abs(r) < 1e-4 then return p, yw + a, r end
    if not upSign then
        local _, test = HousingEditorCalculateRotationAboutAxis(AXIS_TYPE_Y, 0.1, 0, 0, 0)
        upSign = (test > 0 and test < 1) and 1 or -1
    end
    return HousingEditorCalculateRotationAboutAxis(AXIS_TYPE_Y, a * upSign, p, yw, r)
end

-- Moves every item by dx, dy, dz and turns them all by a (radians) around their middle.
function HE.ShiftMoves(list, dx, dy, dz, a)
    a = a or 0
    local cx, _, cz = HE.Center(list)
    local moves = {}
    if not cx then return moves end
    local s, c = math.sin(a), math.cos(a)
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        local ox, oz = spot.x - cx, spot.z - cz
        local p, yw, r = HE.TurnUp(spot.p, spot.yw, spot.r, a)
        moves[#moves + 1] = { id = id, x = cx + ox * c + oz * s + dx, y = spot.y + dy,
            z = cz - ox * s + oz * c + dz, p = p, yw = yw, r = r }
    end
    return moves
end

-- Every item's bottom at the height of the lowest one.
function HE.LevelMoves(list)
    local _, low = HE.Center(list)
    local moves = {}
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        local _, bottom = HousingEditorGetFurnitureWorldBounds(id)
        spot.y = spot.y - (bottom - low)
        moves[#moves + 1] = spot
    end
    return moves
end

-- Every item turned like the first one.
function HE.FaceMoves(list)
    local moves = {}
    local first = list[1] and HE.Spot(list[1])
    if not first then return moves end
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        spot.p, spot.yw, spot.r = first.p, first.yw, first.r
        moves[#moves + 1] = spot
    end
    return moves
end

-- Every item onto the straight line between the first and the last one picked. even = true also
-- gives them the same distance from each other, in the order picked.
function HE.LineMoves(list, even)
    local moves = {}
    local n = #list
    if n < 3 then return moves end
    local a, b = HE.Spot(list[1]), HE.Spot(list[n])
    local dx, dy, dz = b.x - a.x, b.y - a.y, b.z - a.z
    local len2 = dx * dx + dz * dz
    if len2 < 1 then return moves end
    for i = 2, n - 1 do
        local spot = HE.Spot(list[i])
        local t
        if even then
            t = (i - 1) / (n - 1)
            spot.y = a.y + dy * t
        else
            t = ((spot.x - a.x) * dx + (spot.z - a.z) * dz) / len2
        end
        spot.x, spot.z = a.x + dx * t, a.z + dz * t
        moves[#moves + 1] = spot
    end
    return moves
end

-- The group mirrored left to right, as you see it.
function HE.FlipMoves(list)
    local moves = {}
    local cx, _, cz = HE.Center(list)
    if not cx then return moves end
    local h = HE.Heading()
    local nx, nz = math.cos(h), -math.sin(h)
    for _, id in ipairs(list) do
        local spot = HE.Spot(id)
        local side = (spot.x - cx) * nx + (spot.z - cz) * nz
        spot.x, spot.z = spot.x - 2 * side * nx, spot.z - 2 * side * nz
        spot.yw, spot.r = 2 * h - spot.yw, -spot.r
        moves[#moves + 1] = spot
    end
    return moves
end

-- How far the list's farthest item stands from (cx, cz).
local function Reach(list, cx, cz)
    local reach = 0
    for _, id in ipairs(list) do
        local x, _, z = HousingEditorGetFurnitureWorldPosition(id)
        reach = math.max(reach, zo_sqrt((x - cx) ^ 2 + (z - cz) ^ 2))
    end
    return reach
end

-- The whole group, as it stands, to just in front of you at the height of your feet.
function HE.BringMoves(list)
    local cx, low, cz = HE.Center(list)
    if not cx then return {} end
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local fx, _, fz = HE.ViewStep(0, Reach(list, cx, cz) + 200, 0)
    return HE.ShiftMoves(list, px + fx - cx, py - low, pz + fz - cz, 0)
end

-- The group's middle onto the item you look at (the item itself stays).
function HE.CenterOnMoves(list, target)
    local others = {}
    for _, id in ipairs(list) do
        if not AreId64sEqual(id, target) then others[#others + 1] = id end
    end
    local cx, _, cz = HE.Center(others)
    if not cx then return {} end
    local x, _, z = HousingEditorGetFurnitureWorldPosition(target)
    return HE.ShiftMoves(others, x - cx, 0, z - cz, 0)
end

-- Layout patterns. Each one gives, per item, a spot in "your frame": x to your right, z away
-- from you, y up (the item's bottom), a = its turn (0 = facing you, like the game's own
-- placement), p = tilt (bridge only).
HE.PATTERNS = { "floor", "wall", "room", "row", "stairs", "circle", "spiral", "stack", "scatter", "arc" }
HE.MORE = { "bridge", "cube", "pyramid", "cone", "dome", "sphere" }
-- which boxes each pattern shows
HE.NEEDS = {
    floor = { perRow = true, gap = true, checker = true },
    wall = { perRow = true, gap = true },
    room = { shape = true, layers = true, door = true, gap = true },
    row = { gap = true },
    stairs = { gap = true, rise = true },
    circle = { radius = true, gap = true },
    spiral = { radius = true, gap = true, rise = true, perRow = true },
    stack = { gap = true },
    scatter = { radius = true },
    arc = { radius = true, gap = true },
    bridge = { gap = true, height = true },
    cube = { gap = true },
    pyramid = { gap = true },
    cone = { radius = true, gap = true },
    dome = { radius = true },
    sphere = { radius = true },
}
-- fewer than this and the shape won't read
HE.FEWEST = { room = 4, circle = 3, spiral = 4, arc = 3, bridge = 3, cube = 8, pyramid = 5, cone = 6, dome = 10, sphere = 12 }

local function Ceil(n) return math.ceil(n - 1e-9) end

local function Biggest(sizes)
    local m = { w = 1, h = 1, d = 1 }
    for _, s in ipairs(sizes) do
        m.w, m.h, m.d = math.max(m.w, s.w), math.max(m.h, s.h), math.max(m.d, s.d)
    end
    return m
end

-- Points around a polygon of sides: { { normal angle, panels } }, apothems per side.
local function Ring(sides, width, door)
    local slots = {}
    for _, side in ipairs(sides) do
        local alpha, count, apothem = side[1], side[2], side[3]
        local nx, nz = math.cos(alpha), math.sin(alpha)
        local tx, tz = -nz, nx
        for i = 1, count do
            local t = (i - (count + 1) / 2) * width
            slots[#slots + 1] = { x = nx * apothem + tx * t, z = nz * apothem + tz * t, a = alpha - HALF_PI,
                front = side.front and i == Ceil(count / 2) }
        end
    end
    if door then
        for i, slot in ipairs(slots) do
            if slot.front then table.remove(slots, i) break end
        end
    end
    return slots
end

local function RoomSlots(shape, perLayer, width, door)
    local need = perLayer + (door and 1 or 0)
    local sides = {}
    if shape == "round" then
        local count = math.max(need, 3)
        local apothem = width / (2 * math.tan(math.pi / count))
        for j = 0, count - 1 do
            sides[#sides + 1] = { -HALF_PI + TWO_PI * j / count, 1, apothem, front = j == 0 }
        end
    elseif shape == "octagon" then
        local k = math.max(1, Ceil(need / 8))
        local apothem = k * width / (2 * math.tan(math.pi / 8))
        for j = 0, 7 do sides[#sides + 1] = { -HALF_PI + TWO_PI * j / 8, k, apothem, front = j == 0 } end
    elseif shape == "rectangle" then
        local k = math.max(1, Ceil(need / 6))
        sides = {
            { -HALF_PI, 2 * k, k * width / 2, front = true }, { 0, k, k * width },
            { HALF_PI, 2 * k, k * width / 2 }, { math.pi, k, k * width },
        }
    else
        local k = math.max(1, Ceil(need / 4))
        for j = 0, 3 do sides[#sides + 1] = { -HALF_PI + HALF_PI * j, k, k * width / 2, front = j == 0 } end
    end
    return Ring(sides, width, door)
end

-- opt: the Layout tab's choices. Returns { { x, y, z, a, p } } in your frame.
function HE.Pattern(kind, sizes, opt)
    local n = #sizes
    local m = Biggest(sizes)
    local gap = opt.gap or 0
    local out = {}
    local function Put(i, x, y, z, a, p) out[i] = { x = x, y = y, z = z, a = a or 0, p = p or 0 } end
    if kind == "floor" or kind == "wall" then
        local cols = (opt.perRow or 0) > 0 and opt.perRow or math.max(1, Ceil(math.sqrt(n)))
        for i = 1, n do
            local r, c = zo_floor((i - 1) / cols), (i - 1) % cols
            local x = (c - (cols - 1) / 2) * (m.w + gap)
            if kind == "floor" then
                local turn = opt.checker and (r + c) % 2 == 1 and HALF_PI or 0
                Put(i, x, 0, r * (m.d + gap), turn)
            else
                Put(i, x, r * (m.h + gap), 0)
            end
        end
    elseif kind == "room" then
        local layers = math.max(1, opt.layers or 1)
        local perLayer = Ceil(n / layers)
        local slots = RoomSlots(opt.shape, perLayer, m.w + gap, opt.door)
        for i = 1, n do
            local layer = zo_floor((i - 1) / perLayer)
            local slot = slots[(i - 1) % perLayer + 1]
            if slot then Put(i, slot.x, layer * m.h, slot.z, slot.a) end
        end
    elseif kind == "row" then
        local total = gap * (n - 1)
        for _, s in ipairs(sizes) do total = total + s.w end
        local x = -total / 2
        for i, s in ipairs(sizes) do
            Put(i, x + s.w / 2, 0, 0)
            x = x + s.w + gap
        end
    elseif kind == "stairs" then
        for i = 1, n do Put(i, 0, (i - 1) * (opt.rise or 30), (i - 1) * (m.d + gap)) end
    elseif kind == "stack" then
        local y = 0
        for i, s in ipairs(sizes) do
            Put(i, 0, y, 0)
            y = y + s.h + gap
        end
    elseif kind == "circle" or kind == "spiral" or kind == "arc" then
        local per = n
        if kind == "spiral" then per = (opt.perRow or 0) > 0 and opt.perRow or 12 end
        local span = kind == "arc" and math.pi or TWO_PI
        local radius = (opt.radius or 0) > 0 and opt.radius
            or math.max(100, per * (m.w + gap) / span)
        for i = 1, n do
            local alpha
            if kind == "arc" then
                alpha = n == 1 and HALF_PI or math.pi - math.pi * (i - 1) / (n - 1)
            else
                alpha = -HALF_PI + TWO_PI * (i - 1) / per
            end
            local y = kind == "spiral" and (i - 1) * (opt.rise or 30) or 0
            -- an arc bends toward you; a circle or spiral sits wholly in front of you
            local cz = kind == "arc" and 0 or radius
            Put(i, radius * math.cos(alpha), y, cz + radius * math.sin(alpha), alpha - HALF_PI)
        end
    elseif kind == "scatter" then
        local radius = (opt.radius or 0) > 0 and opt.radius or math.max(200, math.sqrt(n) * m.w)
        for i = 1, n do
            local r, alpha = radius * math.sqrt(math.random()), TWO_PI * math.random()
            Put(i, r * math.cos(alpha), 0, radius + r * math.sin(alpha), TWO_PI * math.random())
        end
    elseif kind == "bridge" then
        local length = n * (m.d + gap)
        local height = (opt.height or 0) > 0 and opt.height or length / 4
        for i = 1, n do
            local t = ((i - 0.5) / n) * 2 - 1
            local slope = -height * HALF_PI * math.sin(t * HALF_PI) * 2 / length
            Put(i, 0, height * math.cos(t * HALF_PI), (t + 1) * length / 2, 0, math.atan(slope))
        end
    elseif kind == "cube" then
        local k = math.max(1, Ceil(n ^ (1 / 3)))
        for i = 1, n do
            local j = i - 1
            local x, z, y = j % k, zo_floor(j / k) % k, zo_floor(j / (k * k))
            Put(i, (x - (k - 1) / 2) * (m.w + gap), y * (m.h + gap), z * (m.d + gap))
        end
    elseif kind == "pyramid" then
        local base, sum = 1, 1
        while sum < n do base = base + 1; sum = sum + base * base end
        local i, size, y = 1, base, 0
        while i <= n and size >= 1 do
            -- row by row, until the items run out
            for cell = 0, math.min(size * size, n - i + 1) - 1 do
                local x, z = cell % size, zo_floor(cell / size)
                Put(i, (x - (size - 1) / 2) * (m.w + gap), y,
                    (z - (size - 1) / 2) * (m.d + gap) + (base - 1) / 2 * (m.d + gap))
                i = i + 1
            end
            size, y = size - 1, y + m.h + gap
        end
    elseif kind == "cone" then
        local levels = math.max(1, Ceil(math.sqrt(n)))
        local radius = (opt.radius or 0) > 0 and opt.radius or math.max(100, n * (m.w + gap) / (TWO_PI * 1.5))
        local total = levels * (levels + 1) / 2
        local counts, used = {}, 0
        for j = 1, levels do
            counts[j] = math.max(1, zo_floor(n * (levels - j + 1) / total))
            used = used + counts[j]
        end
        counts[1] = counts[1] + (n - used)
        local i = 1
        for j = 1, levels do
            local r = radius * (levels - j + 1) / levels
            local count = counts[j]
            for k = 1, math.min(count, n - i + 1) do
                local alpha = -HALF_PI + TWO_PI * (k - 1) / math.max(1, count)
                Put(i, r * math.cos(alpha), (j - 1) * (m.h + gap), radius + r * math.sin(alpha), alpha - HALF_PI)
                i = i + 1
            end
        end
    elseif kind == "dome" or kind == "sphere" then
        local area = kind == "dome" and 2 or 4
        local radius = (opt.radius or 0) > 0 and opt.radius or math.max(100, m.w * math.sqrt(n / (area * math.pi)))
        local golden = math.pi * (3 - math.sqrt(5))
        for i = 1, n do
            local f = (i - 0.5) / n
            local up = kind == "dome" and (1 - f) or (1 - 2 * f)
            local ring = math.sqrt(math.max(0, 1 - up * up))
            local alpha = (i - 1) * golden
            local y = kind == "dome" and radius * up or radius + radius * up
            Put(i, radius * ring * math.cos(alpha), y, radius + radius * ring * math.sin(alpha), alpha - HALF_PI)
        end
    end
    return out
end

-- Sorts the list for the layout: "picked", "az" or "shuffle".
function HE.Ordered(list, order)
    local copy = {}
    for i, id in ipairs(list) do copy[i] = id end
    if order == "az" then
        local names = {}
        for _, id in ipairs(copy) do names[HE.Key(id)] = zo_strlower(HE.Name(id)) end
        table.sort(copy, function(a, b) return names[HE.Key(a)] < names[HE.Key(b)] end)
    elseif order == "shuffle" then
        for i = #copy, 2, -1 do
            local j = math.random(i)
            copy[i], copy[j] = copy[j], copy[i]
        end
    end
    return copy
end

-- Your frame -> the game's spots. place "front": in front of you; "here": where the group is
-- (list = the group then). Every spot also carries its footprint for the preview: fx, fy, fz =
-- the middle of the item's bottom, fw, fd = its width and depth.
local function FrameSpots(sizes, spots, place, turn, list)
    local h = HE.Heading()
    local px, py, pz = GetPlayerWorldPositionInHouse()
    -- the layout's own extent in your frame
    local minX, maxX, minZ, maxZ
    for i, spot in ipairs(spots) do
        local half = math.max(sizes[i].w, sizes[i].d) / 2
        minX = math.min(minX or spot.x - half, spot.x - half)
        maxX = math.max(maxX or spot.x + half, spot.x + half)
        minZ = math.min(minZ or spot.z - half, spot.z - half)
        maxZ = math.max(maxZ or spot.z + half, spot.z + half)
    end
    if not minX then return {} end
    local shiftX, shiftZ = -(minX + maxX) / 2, 0
    local ox, oy, oz = px, py, pz
    local cx, low, cz
    if place == "here" and list then cx, low, cz = HE.Center(list) end
    if cx then
        ox, oy, oz = cx, low, cz
        shiftZ = -(minZ + maxZ) / 2
    else
        shiftZ = 150 - minZ
    end
    local s, c = math.sin(h), math.cos(h)
    local moves = {}
    for i, spot in ipairs(spots) do
        local size = sizes[i]
        if size then
            local lx, lz = spot.x + shiftX, spot.z + shiftZ
            local tx, tz = ox + lx * c - lz * s, oz - lx * s - lz * c
            local yaw = h + spot.a + (turn and math.pi or 0)
            -- the spot is the middle of the item's box: take its own offset off
            local offX = size.cx * math.cos(yaw) + size.cz * math.sin(yaw)
            local offZ = -size.cx * math.sin(yaw) + size.cz * math.cos(yaw)
            moves[#moves + 1] = { x = tx - offX, y = oy + spot.y - size.cy, z = tz - offZ,
                p = spot.p, yw = yaw, r = 0, fx = tx, fy = oy + spot.y, fz = tz, fw = size.w, fd = size.d }
        end
    end
    return moves
end

function HE.LayoutMoves(kind, opt)
    HE.Clean()
    local list = HE.Ordered(HE.group, opt.order)
    local sizes = {}
    for i, id in ipairs(list) do sizes[i] = HE.Size(id) end
    local moves = FrameSpots(sizes, HE.Pattern(kind, sizes, opt), opt.place, opt.turn, list)
    for i, m in ipairs(moves) do m.id = list[i] end
    return moves
end

-- The same for count items of one kind that are still in your bags: every request places one,
-- in front of you. size = what HE.SizeInBag or HE.Size says about that kind.
function HE.LayoutBagMoves(kind, opt, itemId, count, size)
    local sizes = {}
    for i = 1, count do sizes[i] = size end
    local moves = FrameSpots(sizes, HE.Pattern(kind, sizes, opt), "front", opt.turn)
    for _, m in ipairs(moves) do m.kind, m.itemId = "place", itemId end
    return moves
end

-- Helpers quick setup: every placed assistant (banker, merchant, fence, armory and the rest),
-- every storage chest and coffer, the Furniture Vault, and any kind you added yourself (an
-- Armory station, ...), in a horseshoe around you. They stay there (Undo puts them back).
function HE.FindHelpers()
    local vault = GetFurnitureVaultCollectibleId()
    local extra = QOL.SV().heHelperKinds or {}
    local assistants, storage = {}, {}
    for _, id in ipairs(HE.AllPlaced()) do
        local _, collectible = HE.Ident(id)
        local kind
        if collectible ~= 0 then
            local category = GetCollectibleCategoryType(collectible)
            if category == COLLECTIBLE_CATEGORY_TYPE_ASSISTANT then
                kind = assistants
            elseif category == COLLECTIBLE_CATEGORY_TYPE_HOUSE_BANK or collectible == vault then
                kind = storage
            end
        end
        if not kind then
            local _, _, dataId = GetPlacedHousingFurnitureInfo(id)
            if extra[dataId] then kind = storage end
        end
        if kind then kind[#kind + 1] = id end
    end
    local function AZ(a, b) return zo_strlower(HE.Name(a)) < zo_strlower(HE.Name(b)) end
    table.sort(assistants, AZ)
    table.sort(storage, AZ)
    return assistants, storage
end

function HE.HelperMoves()
    local assistants, storage = HE.FindHelpers()
    -- storage on both ends, assistants in the middle
    local list, isAssistant = {}, {}
    local half = Ceil(#storage / 2)
    for i = 1, half do list[#list + 1] = storage[i] end
    for _, id in ipairs(assistants) do
        list[#list + 1] = id
        isAssistant[HE.Key(id)] = true
    end
    for i = half + 1, #storage do list[#list + 1] = storage[i] end
    if #list == 0 then return {}, 0, 0 end
    local sizes, total = {}, 0
    for i, id in ipairs(list) do
        sizes[i] = HE.Size(id)
        total = total + math.max(sizes[i].w, 60) + 60
    end
    -- a horseshoe of about 200 degrees, at least 250 cm away
    local span = math.rad(200)
    local radius = math.max(250, total / span)
    local h = HE.Heading()
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local s, c = math.sin(h), math.cos(h)
    local moves = {}
    local alpha = HALF_PI + (total / radius) / 2
    for i, id in ipairs(list) do
        local step = (math.max(sizes[i].w, 60) + 60) / radius
        local mid = alpha - step / 2
        alpha = alpha - step
        local lx, lz = radius * math.cos(mid), radius * math.sin(mid)
        -- an assistant's face is on the other side of its spot than a chest's
        local a = isAssistant[HE.Key(id)] and (mid + HALF_PI) or (mid - HALF_PI)
        local yaw = h + a
        local size = sizes[i]
        local offX = size.cx * math.cos(yaw) + size.cz * math.sin(yaw)
        local offZ = -size.cx * math.sin(yaw) + size.cz * math.cos(yaw)
        moves[#moves + 1] = { id = id, x = px + lx * c - lz * s - offX, y = py - size.cy,
            z = pz - lx * s - lz * c - offZ, p = 0, yw = yaw, r = 0 }
    end
    return moves, #assistants, #storage
end

-- Remember a kind of item (by its furniture id) as a helper, for every house.
function HE.AddHelperKind(id)
    local name, _, dataId = GetPlacedHousingFurnitureInfo(id)
    if not dataId or dataId == 0 then return nil end
    local sv = QOL.SV()
    sv.heHelperKinds = sv.heHelperKinds or {}
    sv.heHelperKinds[dataId] = zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
    return sv.heHelperKinds[dataId]
end

function HE.ForgetHelperKinds()
    QOL.SV().heHelperKinds = nil
end

-- Copies: a group or a whole house saved under a name, to place in any house. A copy holds where
-- things stand and what they are; the furnishings themselves come out of your bags and collections.
function HE.SaveCopy(name, list)
    local cx, low, cz = HE.Center(list)
    if not cx then return nil end
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local data, count = Pack(list, true)
    local entry = { t = GetTimeStamp(), n = count, d = data, name = name, house = GetCurrentZoneHouseId(),
        mid = { x = zo_round(cx), y = zo_round(low), z = zo_round(cz) }, reach = zo_round(Reach(list, cx, cz)),
        me = { x = px, y = py, z = pz }, heading = HE.Heading() }
    local sv = QOL.SV()
    sv.heCopies = sv.heCopies or {}
    sv.heCopies[#sv.heCopies + 1] = entry
    return entry
end

-- Every saved copy, A to Z.
function HE.Copies()
    local list = {}
    for i, entry in ipairs(QOL.SV().heCopies or {}) do list[i] = entry end
    table.sort(list, function(a, b)
        local x, y = zo_strlower(a.name), zo_strlower(b.name)
        if x == y then return a.t > b.t end
        return x < y
    end)
    return list
end

function HE.DeleteCopy(entry)
    local copies = QOL.SV().heCopies
    for i = #copies, 1, -1 do   -- lean-ok: takes one entry out of a list
        if copies[i] == entry then table.remove(copies, i) end
    end
end

-- Where a copy's own middle point goes, and how far it turns. where: "front" = in front of you,
-- "me" = around you as when it was saved, "same" = the very same spots (same kind of house only).
local function CopyAnchor(entry, where)
    if where == "same" and entry.house == GetCurrentZoneHouseId() then return entry.mid, entry.mid, 0 end
    local px, py, pz = GetPlayerWorldPositionInHouse()
    local turn = HE.Heading() - entry.heading
    if where == "me" then return entry.me, { x = px, y = py, z = pz }, turn end
    local fx, _, fz = HE.ViewStep(0, entry.reach + 200, 0)
    return entry.mid, { x = px + fx, y = py, z = pz + fz }, turn
end

-- One "place" request per item of the copy, with its footprint for the preview.
function HE.CopySpots(entry, where)
    local from, to, turn = CopyAnchor(entry, where)
    local s, c = math.sin(turn), math.cos(turn)
    local spots = {}
    for _, rec in ipairs(Records(entry)) do
        local ox, oz = rec.x - from.x, rec.z - from.z
        local x, y, z = to.x + ox * c + oz * s, to.y + rec.y - from.y, to.z - ox * s + oz * c
        local p, yw, r = HE.TurnUp(rec.p, rec.yw, rec.r, turn)
        spots[#spots + 1] = { kind = "place", itemId = rec.itemId,
            collectible = rec.collectible ~= 0 and rec.collectible or nil, x = x, y = y, z = z, p = p, yw = yw, r = r,
            fx = x + rec.bx * c + rec.bz * s, fy = y + rec.by, fz = z - rec.bx * s + rec.bz * c,
            fw = rec.wide, fd = rec.wide }
    end
    return spots
end

-- How many of a spot's furnishing can be placed now. stock = by item id, from HE.BagKinds.
local function InStock(spot, stock)
    if spot.collectible then return HousingEditorCanPlaceCollectible(spot.collectible) and 1 or 0 end
    local kind = stock[spot.itemId]
    return kind and kind.count or 0
end

-- What placing these spots would do: moves = the spots there is a furnishing for; needs = every
-- kind { name, need, have }, the ones you are short of first.
function HE.CopyPlan(spots, stock)
    local plan = { moves = {}, needs = {} }
    local kinds = {}
    for _, spot in ipairs(spots) do
        local what = spot.collectible and ("c" .. spot.collectible) or spot.itemId
        local kind = kinds[what]
        if not kind then
            kind = { name = KindName(spot.itemId, spot.collectible or 0), need = 0, have = InStock(spot, stock) }
            kinds[what] = kind
            plan.needs[#plan.needs + 1] = kind
        end
        kind.need = kind.need + 1
        if kind.need <= kind.have then plan.moves[#plan.moves + 1] = spot end
    end
    table.sort(plan.needs, function(a, b)
        local shortA, shortB = a.have < a.need, b.have < b.need
        if shortA ~= shortB then return shortA end
        return a.name < b.name
    end)
    return plan
end
