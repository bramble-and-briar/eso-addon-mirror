-- Fury's Armory Toolset: loading a variation, the gear. See Load.lua.

local A = FurysArmory
local I = A.loadInner
local Clean, Note, Waiting, WaitOver, Mine, Later = I.Clean, I.Note, I.Waiting, I.WaitOver, I.Mine, I.Later

-- Step 4: gear. From your bag, and with Gear storage on from the open bank or storage chest too: out
-- of the bank first, then on, then the last variation's gear goes back in.
local function Pieces(n) return n == 1 and (GetString(SI_FURYSARMORY_N1_PIECE))
    or (zo_strformat(GetString(SI_FURYSARMORY_PIECES_5), tostring(n))) end
local function ItemName(link) return Clean(GetItemLinkName(link)) end

-- One piece is sent each frame, without waiting for the game to answer (the way the fast gear addons
-- do it), then the load waits until every piece shows as worn (1.5 s at most).
local LOOK_MS, EQUIP_MAX_MS = 50, 1500
local function EquipEach(moves, onDone)
    local at, j = 0, I.job
    local name = A.name .. "Equip"
    local function AllWorn()
        for _, m in ipairs(moves) do
            local worn = GetItemUniqueId(BAG_WORN, m.e)
            if not (worn and Id64ToString(worn) == m.u) then return false end
        end
        return true
    end
    local waited = 0
    local function Look()
        if I.job ~= j then return end
        if AllWorn() or waited >= EQUIP_MAX_MS then onDone() return end
        waited = waited + LOOK_MS
        zo_callLater(Look, LOOK_MS)
    end
    -- check-ok timer-every-frame: one piece of gear per frame while a set goes on; takes itself off after the last piece
    EVENT_MANAGER:RegisterForUpdate(name, 0, function()
        if I.job ~= j then EVENT_MANAGER:UnregisterForUpdate(name) return end
        at = at + 1
        local m = moves[at]
        if not m then
            EVENT_MANAGER:UnregisterForUpdate(name)
            Look()
            return
        end
        local id = GetItemUniqueId(BAG_BACKPACK, m.bag)
        if id and Id64ToString(id) == m.u then RequestEquipItem(BAG_BACKPACK, m.bag, BAG_WORN, m.e) end
    end)
end

-- A piece you wear in another slot is not in the bag yet. It goes there when the new piece takes its
-- slot, so a second pass a moment later picks it up.
local function GearPass(second)
    local moves, later = {}, 0
    for _, p in ipairs(A.GearPlan(I.job.target)) do
        if p.src == "bag" then
            moves[#moves + 1] = { bag = p.item.slot, e = p.g.e, u = p.item.u }
        elseif p.src == "later" and not second then
            later = later + 1
        end
    end
    return moves, later
end

local function Progress(at, count)
    I.job.progress, I.job.progressAt = zo_strformat(GetString(SI_FURYSARMORY_OF_4), tostring(at), tostring(count)), at / count
end

-- The gear step is over: say what is still missing and where it is, and remember what waits for
-- the bank (the pieces still to come out, the pieces still to go back in).
local function SettleGear(backLeft)
    I.job.progress, I.job.progressAt = nil, nil
    local storage = A.StorageOn()
    local inBank, stuck, missing, elsewhere, near, chest = {}, {}, {}, {}, {}, {}
    for _, p in ipairs(A.GearPlan(I.job.target)) do
        local name = ItemName(p.g.link)
        if p.src == "bank" then inBank[#inBank + 1] = name
        elseif p.src == "chest" then
            chest[p.item.where] = chest[p.item.where] or {}
            table.insert(chest[p.item.where], name)
        elseif p.src == "open" then stuck[#stuck + 1] = name
        elseif p.src == "later" then elsewhere[#elsewhere + 1] = name
        elseif p.src == "missing" then missing[#missing + 1] = name
        elseif p.near then near[#near + 1] = name end
    end
    -- what still goes back: taken-off pieces in your bag while no bank is open
    local bankOpen = #A.OpenBags() > 0
    local wait, waitCount = {}, 0
    if storage and A.Storage().putBack and (I.job.id or I.job.wear) then
        if not bankOpen then
            for _, m in ipairs(A.BackMoves(I.job.back, I.job.target, I.job.id)) do
                wait[m.u], waitCount = I.job.back[m.u], waitCount + 1
            end
        end
    end
    local waiting = #inBank + #missing + #stuck
    for _ in pairs(chest) do waiting = waiting + 1 end
    if #inBank > 0 then
        Note(((#inBank == 1)
            and zo_strformat(GetString(SI_FURYSARMORY_1_PIECE_IS_IN_YOUR_BANK_OPEN), table.concat(inBank, ", "), A.Storage().putBack
                and (GetString(SI_FURYSARMORY_AND_PUT_THE_GEAR_YOU_TAKE)) or "")
            or zo_strformat(GetString(SI_FURYSARMORY_IN_YOUR_BANK_OPEN_YOUR_BANK_A),
                (zo_strformat(GetString(SI_FURYSARMORY_PIECES_ARE_2), tostring(#inBank))), table.concat(inBank, ", "), A.Storage().putBack
                and (GetString(SI_FURYSARMORY_AND_PUT_THE_GEAR_YOU_TAKE)) or "")))
    end
    for where, names in pairs(chest) do
        Note(((#names == 1) and zo_strformat(GetString(SI_FURYSARMORY_IN_OPEN_THAT_CHEST_AND_FURYS_ARMORY), where,
            table.concat(names, ", "))
            or zo_strformat(GetString(SI_FURYSARMORY_IN_OPEN_THAT_CHEST_AND_FURYS_ARMORY_2), where, table.concat(names, ", "))))
    end
    if #stuck > 0 then
        Note(zo_strformat(GetString(SI_FURYSARMORY_STAYED_IN_THE_BANK_IS_YOUR_BAG), table.concat(stuck, ", ")))
    end
    if #missing > 0 then
        if storage then
            Note(((#missing == 1) and zo_strformat(GetString(SI_FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR_BANK_2), table.concat(missing, ", "))
                or zo_strformat(GetString(SI_FURYSARMORY_NOT_FOUND_IN_YOUR_BAG_OR_BANK_3), table.concat(missing, ", "))))
        else
            Note(zo_strformat(GetString(SI_FURYSARMORY_GEAR_NOT_IN_YOUR_BAG_2), table.concat(missing, ", ")))
        end
    end
    if #elsewhere > 0 then
        Note(zo_strformat(GetString(SI_FURYSARMORY_WORN_IN_ANOTHER_SLOT_THAT_DIDNT_COME), table.concat(elsewhere, ", ")))
    end
    if #near > 0 then
        Note(zo_strformat(GetString(SI_FURYSARMORY_NO_EXACT_COPY_FOUND_SO_A_NEAR), table.concat(near, ", ")))
    end
    if backLeft and #backLeft > 0 then
        Note(GetString(SI_FURYSARMORY_STAYED_IN_YOUR_BAG_BANK_FULL) .. table.concat(backLeft, ", ") .. ".")
    end
    if waitCount > 0 and #inBank == 0 then
        -- only said, never a lit step: nothing is wrong
        I.job.notes[#I.job.notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_YOU_TOOK_OFF_CAN_GO_BACK), Pieces(waitCount))
    end
    local c = A.Char()
    if storage and (I.job.id or I.job.wear) and (waiting > 0 or waitCount > 0) then
        -- old pieces still worn (their replacement waits in the bank) go back once they come off
        for _, e in ipairs(A.Storage().putBack and waiting > 0 and A.GEAR or {}) do
            local id = GetItemUniqueId(BAG_WORN, e)
            local u = id and Id64ToString(id)
            if u and I.job.back[u] then wait[u] = I.job.back[u] end
        end
        if I.job.wear then
            c.pending = { gear = I.job.wear.gear, name = I.job.wear.name, back = wait }
        else
            c.pending = { id = I.job.id, back = wait }
        end
    else
        c.pending = nil
    end
    A.RememberOpenChest()
    WaitOver()
    I.Next()
end

-- Is the load that started a run of bank moves still the one running?
local function Alive()
    local j = I.job
    return function() return j ~= nil and I.job == j end
end

-- A run of bank moves stopped early: say why, once.
local function Stopped(stopped)
    if stopped == "closed" then
        Note(GetString(SI_FURYSARMORY_THE_BANK_WAS_CLOSED_BEFORE_THE))
    elseif stopped == "slow" then
        Note(GetString(SI_FURYSARMORY_THE_BANK_DID_NOT_ANSWER_IN))
    end
end

-- How many pieces of the gear are still in the open bank or chest?
local function OpenLeft()
    local n = 0
    for _, p in ipairs(A.GearPlan(I.job.target)) do
        if p.src == "open" then n = n + 1 end
    end
    return n
end

-- Last: the gear of the variation you left goes back into the open bank or chest.
local function PutBack()
    if not I.job then return end
    local moves = {}
    if A.StorageOn() and A.Storage().putBack and #A.OpenBags() > 0 then
        moves = A.BackMoves(I.job.back, I.job.target, I.job.id)
    end
    if #moves == 0 then SettleGear(I.job.backLeft) return end
    I.job.did[#I.job.did + 1] = GetString(SI_FURYSARMORY_GEAR_PUT_BACK)
    Progress(0, #moves)
    Waiting(GetString(SI_FURYSARMORY_PUTTING_GEAR_BACK),
        zo_strformat(GetString(SI_FURYSARMORY_PUTTING_BACK_THE_LAST_VARIATION_USED), Pieces(#moves)), A.MoveTime(#moves))
    A.RunMoves(moves, A.DepositSlot, Mine(function(at) Progress(at, #moves) end), Mine(function(stopped)
        Stopped(stopped)
        Later(function()
            local left = {}
            for _, m in ipairs(moves) do
                local id = GetItemUniqueId(m.bag, m.slot)
                if id and Id64ToString(id) == m.u then left[#left + 1] = m.name end
            end
            -- A full bag kept some pieces in the bank; the put back made room
            if not stopped and not I.job.tookAgain and OpenLeft() > 0 and A.BagSlot() then
                I.job.tookAgain, I.job.backLeft = true, left
                I.DoGear()
                return
            end
            SettleGear(left)
        end, 800)
    end), Alive())
end

-- Second: what is in your bag goes on.
local function EquipGear()
    if not I.job then return end
    I.job.progress, I.job.progressAt = nil, nil
    local moves, later = GearPass(false)
    local function Second()
        if not I.job then return end
        local moves2 = GearPass(true)
        if #moves2 == 0 then PutBack() return end
        Waiting(GetString(SI_FURYSARMORY_CHANGING_GEAR),
            ((#moves2 == 1) and zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_MORE_GOES_ON), Pieces(#moves2))
                or zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_MORE_GO_ON), Pieces(#moves2))),
            #moves2 * 150 + 400)
        EquipEach(moves2, Mine(function() Later(PutBack, 100) end))
    end
    if #moves == 0 then
        if later > 0 then Second() else PutBack() end
        return
    end
    I.job.did[#I.job.did + 1] = "gear"
    Waiting(GetString(SI_FURYSARMORY_CHANGING_GEAR),
        ((#moves + later == 1) and zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_GOES_ON_THE_GAME), Pieces(#moves + later))
            or zo_strformat(GetString(SI_FURYSARMORY_PLEASE_WAIT_WHILE_GO_ON_THE_GAME), Pieces(#moves + later))),
        (#moves + later) * 150 + 500)
    EquipEach(moves, Mine(function()
        -- the pieces that came off are in the bag as soon as the new ones are worn
        Later(Second, 100)   -- picks up pieces worn elsewhere and any the game dropped
    end))
end

-- First: out of the open bank or chest.
function I.DoGear()
    local take = {}
    for _, p in ipairs(A.GearPlan(I.job.target)) do
        if p.src == "open" then take[#take + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u } end
    end
    if #take == 0 then EquipGear() return end
    I.job.did[#I.job.did + 1] = GetString(SI_FURYSARMORY_GEAR_FROM_THE_BANK)
    Progress(0, #take)
    Waiting(GetString(SI_FURYSARMORY_GEAR_FROM_THE_BANK_2),
        ((#take == 1) and zo_strformat(GetString(SI_FURYSARMORY_TAKING_OUT_OF_THE_BANK_THEN_IT), Pieces(#take))
            or zo_strformat(GetString(SI_FURYSARMORY_TAKING_OUT_OF_THE_BANK_THEN_THEY), Pieces(#take))),
        A.MoveTime(#take))
    A.RunMoves(take, A.BagSlot, Mine(function(at) Progress(at, #take) end), Mine(function(stopped)
        Stopped(stopped)
        Later(EquipGear, 200)   -- each move already waited for the game's answer
    end), Alive())
end
