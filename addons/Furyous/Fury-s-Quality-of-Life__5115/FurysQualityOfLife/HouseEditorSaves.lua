-- House editor: backups and copies of a house, how they are saved and how they are put back. See HouseEditor.lua.

local QOL = FurysQualityOfLife
local HE = FurysQualityOfLife.HE
local I = HE.inner

local KEEP_AUTO = 3         -- automatic backups kept per house
local AUTO_GAP = 5 * 60     -- seconds: at most one automatic backup this often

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

-- Helpers quick setup: every placed assistant (banker, merchant, fence, armory and the rest),
-- every storage chest and coffer, the Furniture Vault, and any kind you added yourself (an
-- Armory station, ...). HouseEditorHelpers.lua keeps which of them you picked.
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
        mid = { x = zo_round(cx), y = zo_round(low), z = zo_round(cz) }, reach = zo_round(I.Reach(list, cx, cz)),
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
