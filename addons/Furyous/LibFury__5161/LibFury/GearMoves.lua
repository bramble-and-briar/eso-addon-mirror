-- Gear sets: moving pieces between the bags, the bank and the chests, and putting a set on. See Gear.lua.

local G = LibFury.Gear
local I = G.inner
local T, Msg, Changed, PlanOf = I.T, I.Msg, I.Changed, I.PlanOf

local function Busy()
    if G.moving then return true end
    for _, h in ipairs(G.hosts) do
        if h.busy and h.busy() then return true end
    end
    return false
end
local OFF_OF = { [EQUIP_SLOT_MAIN_HAND] = EQUIP_SLOT_OFF_HAND, [EQUIP_SLOT_BACKUP_MAIN] = EQUIP_SLOT_BACKUP_OFF }

-- Moving
function G.Move(fromBag, fromSlot, toBag, toSlot)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, 1)
    else
        RequestMoveItem(fromBag, fromSlot, toBag, toSlot, 1)
    end
end

-- The first empty slot of a bag that no piece on its way is headed for.
local function SlotKey(bag, slot) return bag * 10000 + slot end
local function FreeSlot(bag, taken)
    local first = FindFirstEmptySlotInBag(bag)
    if not first or not taken then return first end
    for slot = first, GetBagSize(bag) - 1 do
        if not taken[SlotKey(bag, slot)] and GetItemLink(bag, slot) == "" then return slot end
    end
end

function G.BagSlot(taken)
    local slot = FreeSlot(BAG_BACKPACK, taken)
    if slot then return BAG_BACKPACK, slot end
end

-- The open bank (its second half only with ESO Plus) or chest.
function G.DepositSlot(taken)
    for _, bag in ipairs(G.OpenBags()) do
        if bag ~= BAG_SUBSCRIBER_BANK or IsESOPlusSubscriber() then
            local slot = FreeSlot(bag, taken)
            if slot then return bag, slot end
        end
    end
end

local function IsPiece(bag, slot, u)
    local id = GetItemUniqueId(bag, slot)
    return id ~= nil and Id64ToString(id) == u
end

-- Up to AT_ONCE pieces on their way, one sent every SEND_MS: too much at once and the game drops you.
-- dest(taken) -> bag, slot (nil: no room, skipped); done(stopped): "closed", "slow" or nil.
local SEND_MS, AT_ONCE, ANSWER_MS, SETTLE_MS = 40, 5, 3000, 300
local runs = 0
function G.RunMoves(moves, dest, each, done, alive)
    runs = runs + 1
    local name = "LibFuryGearMoves" .. runs
    local at, landed, flying, taken = 0, 0, {}, {}
    local function End(stopped)
        EVENT_MANAGER:UnregisterForUpdate(name)
        done(stopped)
    end
    local function Send(m, again)
        local toBag, toSlot = dest(taken)
        if not toBag or not toSlot then return false end
        taken[SlotKey(toBag, toSlot)] = true
        -- check-ok slot-without-id: m.u is the piece's own id, looked at before every use
        flying[#flying + 1] = { m = m, bag = toBag, slot = toSlot, sent = GetFrameTimeMilliseconds(), again = again }
        G.Move(m.bag, m.slot, toBag, toSlot)
        return true
    end
    -- true: it arrived, or it left its slot and is nowhere to be seen
    local function Arrived(f, now)
        if IsPiece(f.bag, f.slot, f.m.u) then return true end
        if IsPiece(f.m.bag, f.m.slot, f.m.u) then return false end
        f.gone = f.gone or now
        return now - f.gone >= SETTLE_MS
    end
    -- Looks at one piece on its way; true when it got no answer twice.
    local function LookAt(i, now)
        local f = flying[i]
        local here = Arrived(f, now)
        if not here and now - f.sent < ANSWER_MS then return false end
        if not here and f.again then return true end
        table.remove(flying, i)
        taken[SlotKey(f.bag, f.slot)] = nil
        if not here then
            Send(f.m, true)
            return false
        end
        landed = landed + 1
        if each then each(landed) end
        return false
    end
    local function Look(now)
        for i = #flying, 1, -1 do
            if LookAt(i, now) then return true end
        end
        return false
    end
    local function SendNext()
        while at < #moves do
            at = at + 1
            local m = moves[at]
            if IsPiece(m.bag, m.slot, m.u) and Send(m) then return end
        end
    end
    local function Tick()
        if not alive() then End() return end
        if Look(GetFrameTimeMilliseconds()) then End("slow") return end
        if at >= #moves and #flying == 0 then End() return end
        if #G.OpenBags() == 0 then End("closed") return end
        if #flying < AT_ONCE then SendNext() end
        if at >= #moves and #flying == 0 then End() end
    end
    EVENT_MANAGER:RegisterForUpdate(name, SEND_MS, Tick)
    Tick()
end

-- Puts pieces from your bag on, all sent at once without waiting for the game's answer, then waits
-- until every piece shows as worn (1.5 s at most). moves = { { slot, e, u } }.
local LOOK_MS, EQUIP_MAX_MS = 50, 1500
function G.EquipAll(moves, alive, done)
    local waited = 0
    local function AllWorn()
        for _, m in ipairs(moves) do
            if not IsPiece(BAG_WORN, m.e, m.u) then return false end
        end
        return true
    end
    local function Look()
        if not alive() then return end
        if AllWorn() or waited >= EQUIP_MAX_MS then done() return end
        waited = waited + LOOK_MS
        zo_callLater(Look, LOOK_MS)
    end
    for _, m in ipairs(moves) do
        if IsPiece(BAG_BACKPACK, m.slot, m.u) then RequestEquipItem(BAG_BACKPACK, m.slot, BAG_WORN, m.e) end
    end
    Look()
end

-- Takes worn pieces off, the next one as soon as the last one is off (1 s at most each).
local OFF_MAX_MS = 1000
local function TakeOff(worn, done)
    local at, waited = 0, OFF_MAX_MS
    local function Step()
        local w = worn[at]
        if w and waited < OFF_MAX_MS and IsPiece(BAG_WORN, w.slot, w.u) then
            waited = waited + LOOK_MS
        else
            at, waited = at + 1, 0
            w = worn[at]
            if not w or not FindFirstEmptySlotInBag(BAG_BACKPACK) then
                zo_callLater(function() done() end, 200)
                return
            end
            RequestUnequipItem(BAG_WORN, w.slot)
        end
        zo_callLater(Step, LOOK_MS)
    end
    Step()
end

-- A run of moves between your bag and the open bank. done(left, stopped): the names of the
-- pieces that did not move. A run that never finished (an error on the way) is let go after 30 s.
local movingAt = 0
local function Run(moves, dest, done)
    if G.moving and GetFrameTimeSeconds() - movingAt > 30 then G.moving = false end
    if G.moving then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    G.moving, movingAt = true, GetFrameTimeSeconds()
    G.RunMoves(moves, dest, nil, function(stopped)
        local function Report()
            G.moving = false
            local left = {}
            for _, m in ipairs(moves) do
                if IsPiece(m.bag, m.slot, m.u) then left[#left + 1] = m.name end
            end
            done(left, stopped)
        end
        -- stopped early: pieces already sent can still arrive
        if stopped then zo_callLater(Report, 800) else Report() end
    end, function() return G.moving end)
end

-- Bag to the open bank or chest (the Armory Toolset's Store uses it too).
function G.StoreMoves(moves, done)
    if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_THE_BANK_IS_CLOSED)) return end
    Run(moves, G.DepositSlot, done)
end

function G.Storing() return G.moving == true end

local function Says(stopped, left, moved, total, okId, name)
    if stopped == "closed" then
        Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CLOSED_BEFORE_DONE), moved, total, table.concat(left, ", ")))
    elseif stopped == "slow" then
        Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NO_ANSWER), moved, total, table.concat(left, ", ")))
    elseif #left > 0 then
        return false
    else
        Msg(zo_strformat(GetString(okId), moved, name))
    end
    return true
end

-- Take out, Store, Wear
-- Take out: the pieces in the open bank or chest go into your bag.
function G.TakeOut(gear, name, exact)
    if Busy() then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_OPEN_THE_BANK)) return end
    local moves = {}
    for _, p in ipairs(PlanOf(gear, nil, exact)) do
        if p.src == "open" then
            moves[#moves + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = G.PieceText(p.item.link) }
        end
    end
    if #moves == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NOTHING_TO_TAKE_OUT), name)) return end
    Run(moves, G.BagSlot, function(left, stopped)
        if not Says(stopped, left, #moves - #left, #moves, SI_LIBFURY_GEAR_TOOK_OUT, name) then
            Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_BAG_FULL), #moves - #left, #moves, table.concat(left, ", ")))
        end
        G.RememberOpenChest()
        Changed()
    end)
end

-- Store: the pieces in your bag go into the open bank or chest. Pieces you wear come off first,
-- after a question that names them. quiet: no question when nothing you wear comes off.
function G.StoreGear(gear, name, exact, quiet)
    if Busy() then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_OPEN_THE_BANK)) return end
    local moves, names, worn, wornNames = {}, {}, {}, {}
    for _, p in ipairs(PlanOf(gear, nil, exact)) do
        if p.src == "bag" then
            local text = G.PieceText(p.item.link)
            moves[#moves + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = text }
            names[#names + 1] = text
        elseif p.src == "worn" or p.src == "later" then
            local slot = p.src == "later" and p.item.slot or p.g.e
            local link = GetItemLink(BAG_WORN, slot)
            local uid = GetItemUniqueId(BAG_WORN, slot)
            if link ~= "" and uid then
                local text = G.PieceText(link)
                worn[#worn + 1] = { slot = slot, u = Id64ToString(uid), name = text }
                wornNames[#wornNames + 1] = text
            end
        end
    end
    local total = #moves + #worn
    if total == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NOTHING_TO_STORE), name)) return end
    local function Go()
        Run(moves, G.DepositSlot, function(left, stopped)
            if not Says(stopped, left, #moves - #left, #moves, SI_LIBFURY_GEAR_STORED, name) then
                Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_BANK_FULL), #moves - #left, #moves, table.concat(left, ", ")))
            end
            G.RememberOpenChest()
            Changed()
        end)
    end
    local function Start()
        if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_THE_BANK_IS_CLOSED)) return end
        if #worn == 0 then Go() return end
        TakeOff(worn, function()
            local stuck = {}
            for _, w in ipairs(worn) do
                local found
                for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                    if IsPiece(BAG_BACKPACK, slot, w.u) then
                        found = true
                        moves[#moves + 1] = { bag = BAG_BACKPACK, slot = slot, u = w.u, name = w.name }
                        break
                    end
                end
                if not found then stuck[#stuck + 1] = w.name end
            end
            if #stuck > 0 then
                Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_DID_NOT_COME_OFF), table.concat(stuck, ", ")))
            end
            if #moves > 0 then Go() end
        end)
    end
    if quiet and #worn == 0 then Start() return end
    local text = zo_strformat(GetString(SI_LIBFURY_GEAR_STORE_ASK), total, name)
    if #names > 0 then
        text = text .. "\n\n" .. GetString(SI_LIBFURY_GEAR_FROM_YOUR_BAG) .. "\n" .. table.concat(names, "\n")
    end
    if #wornNames > 0 then
        text = text .. "\n\n" .. GetString(SI_LIBFURY_GEAR_YOU_WEAR_THESE) .. "\n" .. table.concat(wornNames, "\n")
    end
    T().Confirm(GetString(SI_LIBFURY_GEAR_STORE), text, zo_strformat(GetString(SI_LIBFURY_GEAR_STORE_N), total), Start)
end

-- Wear without the Armory Toolset: pieces out of the open bank, then on (two passes, so a piece
-- you wear in another slot is picked up once it came off), then the pieces it replaced that
-- belong to a gear set back into the open bank.
local function SimpleWear(gear, name)
    if IsUnitInCombat("player") then Msg(GetString(SI_LIBFURY_GEAR_AFTER_THE_FIGHT)) return end
    local before = {}
    for _, e in ipairs(G.SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then
            before[#before + 1] = { u = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link = link }
        end
    end
    local function AddBagMoves(moves, b)
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local uid = GetItemUniqueId(BAG_BACKPACK, slot)
            if uid and Id64ToString(uid) == b.u then
                moves[#moves + 1] = { bag = BAG_BACKPACK, slot = slot, u = b.u, name = G.PieceText(b.link) }
            end
        end
    end
    local function PutBack()
        if #G.OpenBags() == 0 then Changed() return end
        local wanted, moves = {}, {}
        for _, g in ipairs(gear) do wanted[g.u] = true end
        for _, b in ipairs(before) do
            if not wanted[b.u] and G.InSets(b.u, b.link) then AddBagMoves(moves, b) end
        end
        if #moves == 0 then Changed() return end
        Run(moves, G.DepositSlot, function() G.RememberOpenChest() Changed() end)
    end
    local function Equip(second)
        local list = {}
        for _, p in ipairs(PlanOf(gear)) do
            if p.src == "bag" then list[#list + 1] = { slot = p.item.slot, e = p.g.e, u = p.item.u } end
        end
        -- a two-handed weapon goes on first, then whatever goes in the other hand
        table.sort(list, function(a, b) return (OFF_OF[a.e] and 0 or 1) < (OFF_OF[b.e] and 0 or 1) end)
        G.EquipAll(list, function() return true end, function()
            -- the pieces that came off are in the bag a moment after the new ones are worn
            zo_callLater(function()
                if not second then Equip(true) return end
                local missing = {}
                for _, p in ipairs(PlanOf(gear)) do
                    if p.src ~= "worn" then
                        missing[#missing + 1] = G.PieceText(p.g.link) .. " ("
                            .. (p.item and p.item.where or GetString(SI_LIBFURY_GEAR_NOT_FOUND)) .. ")"
                    end
                end
                if #missing > 0 then
                    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NOT_ALL_ON), name, table.concat(missing, ", ")))
                else
                    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_IS_ON), name))
                end
                PutBack()
            end, 100)
        end)
    end
    local out = {}
    for _, p in ipairs(PlanOf(gear)) do
        if p.src == "open" then
            out[#out + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = G.PieceText(p.item.link) }
        end
    end
    if #out == 0 then Equip(false) return end
    Run(out, G.BagSlot, function() Equip(false) end)
end

-- Wear a set or group: by the host that wears sets itself (the Armory Toolset: set check, mythic
-- rule, its checklist), else here.
function G.Wear(kind, id)
    local gear, carried, name = G.GearOf(kind, id)
    if not name then return end
    if carried then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), name)) return end
    if #gear == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_HAS_NO_PIECES), name)) return end
    for _, h in ipairs(G.hosts) do
        if h.wear and h.active() then h.wear(kind, id) return end
    end
    if Busy() then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    SimpleWear(gear, name)
end
