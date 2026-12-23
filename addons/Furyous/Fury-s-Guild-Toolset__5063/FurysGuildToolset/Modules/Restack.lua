-- Guild bank restack (1.34.86): puts part stacks of the same item in a guild bank back
-- together, so the bank holds 1 full stack where it held 3 small ones.
--
-- The idea comes from Roomba (ESOUI 402) by Masteroshi430, Wobin, CrazyDutchGuy, Ayantir and
-- silvereyes. Roomba's code is under CC BY-NC-SA, so none of it is used here: this is our own
-- code, built from the idea. Thank you for the idea.
--
-- The game has no call that moves items inside a guild bank, so each item goes the long way:
-- its part stacks are taken out into your bag one by one, then put back in as full stacks.
-- Every move shows in guild history as a withdrawal and a deposit by you, and Bank alerts
-- count a stack put back whole as returned.
--
-- Items you carry yourself (bag or craft bag) are fine: the toolset counts what you had
-- before it starts and only ever puts back what came out of the bank. A merged stack that
-- holds some of yours is split first.
--
-- 2026.12.12.01 (Albert): lite mode (restack each item as you put it in) is gone. It pulled
-- items back out while you were still depositing; put everything in, then press Restack.
--
-- Off means off: while the feature is off nothing is registered at all. While it is on, only
-- the guild bank open/close events are, until you open a guild bank.

local GT = FurysGuildToolset
local U = GT.Util

local Restack = GT:RegisterModule("restack", {})
GT.Restack = Restack

local NAME = "FurysGuildToolset_Restack"
local TICK_MS = 200         -- how often a running restack looks whether the last move went through
local STEP_MS = 150         -- pause between two moves
local WAIT_MS = 6000        -- no change after this long: the move is tried again
local BUSY_MS = 2500        -- the bank said it was busy: wait this long, then try again
local MAX_TRIES = 5
local SCAN_DELAY_MS = 1500  -- a big guild bank says "ready" a few times while it loads
local FREE_SLOTS = 2

-- one, many: ids of the whole count phrase ("%d stack", "%d stacks").
local function Plural(n, one, many)
    return string.format(GetString(n == 1 and one or many), n)
end


Restack.defaults = {
    enabled = false,   -- every feature starts turned off on a new install (Albert's rule)
    ask = true,        -- confirm before a restack starts
    last = {},         -- 2026.12.11.03: [guildId] = { ts, freed } of the last restack, for the Bank tab
}

function Restack:Initialize(sv)
    self.sv = sv
    self:Listen()
end

-- Registers the guild bank open/close events while the feature is on, and nothing while off.
function Restack:Listen()
    if self.sv.enabled then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_OPEN_GUILD_BANK, function() self:OnOpen() end)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CLOSE_GUILD_BANK, function() self:OnClose() end)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_OPEN_GUILD_BANK)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CLOSE_GUILD_BANK)
        if IsGuildBankOpen() then self:OnClose() end
    end
end

------------------------------------------------------------------------------
-- Guild bank open / close
------------------------------------------------------------------------------

function Restack:OnOpen()
    self.list, self.allowed = nil, nil
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEMS_READY, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_SELECTED, function() self:OnSelected() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_REMOVED, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_ADDED, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_TRANSFER_ERROR, function() self:OnBusy() end)
    if not self.keys then self:BuildKeys() end
    if not KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:AddKeybindButtonGroup(self.keys) end
end

function Restack:OnClose()
    if self.run then self:Abort(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_BANK_CLOSED)) end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_ITEMS_READY)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_SELECTED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_REMOVED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_ADDED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_TRANSFER_ERROR)
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scan")
    if self.keys and KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keys) end
    if self.win then self.win:SetHidden(true) end
    self.list = nil
end

-- Another guild picked at the bank: what was found belongs to the old one.
function Restack:OnSelected()
    if self.run then self:Abort(GetString(SI_FURYSGUILDTOOLSET_YOU_SWITCHED_TO_ANOTHER_GUILD_S)) end
    self.list, self.allowed = nil, nil
    self:UpdateKeys()
end

function Restack:ScanSoon()
    if self.run then return end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scan")
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Scan", SCAN_DELAY_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scan")
        if IsGuildBankOpen() and not self.run then
            if self.keys and not KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:AddKeybindButtonGroup(self.keys) end
            self:Scan()
            self:UpdateKeys()
        end
    end)
end

------------------------------------------------------------------------------
-- Finding part stacks
------------------------------------------------------------------------------

-- Can you take out and put in at this guild's bank?
function Restack:Allowed(guildId)
    return guildId and guildId ~= 0
        and DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT)
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_DEPOSIT)
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_WITHDRAW)
end

-- Fills self.list with the items whose part stacks would make fewer stacks put together.
-- Each entry: { id, link, max, total, slots = { slotIndex, ... } }
function Restack:Scan()
    self.list = {}
    self.guildId = GetSelectedGuildBankId()
    self.allowed = self:Allowed(self.guildId)
    if not self.allowed then return end
    local groups, order = {}, {}
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_GUILDBANK)) do
        local slot = data.slotIndex
        local count, max = GetSlotStackSize(BAG_GUILDBANK, slot)
        -- Siege weapons are left alone: a used one can't stack with a new one.
        if count > 0 and max > 1 and count < max and GetItemType(BAG_GUILDBANK, slot) ~= ITEMTYPE_SIEGE then
            local id = GetItemInstanceId(BAG_GUILDBANK, slot)
            local group = groups[id]
            if not group then
                group = { id = id, link = GetItemLink(BAG_GUILDBANK, slot), max = max, total = 0, slots = {} }
                groups[id] = group
                order[#order + 1] = group
            end
            group.slots[#group.slots + 1] = slot
            group.total = group.total + count
        end
    end
    local stacks, after = 0, 0
    for _, group in ipairs(order) do
        local need = math.ceil(group.total / group.max)
        if #group.slots > need then
            self.list[#self.list + 1] = group
            stacks = stacks + #group.slots
            after = after + need
        end
    end
    self.stacks, self.after = stacks, after
end

------------------------------------------------------------------------------
-- The button on the game's key strip at the guild bank
------------------------------------------------------------------------------

function Restack:BuildKeys()
    self.keys = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        {
            name = function() return self:KeyText() end,
            keybind = "FURYGMT_RESTACK",
            callback = function() Restack.KeyPressed() end,
            -- 1.34.87 (Albert: show it at the guild bank like Roomba does): the button is always
            -- there while the bank is open, greyed out when there is nothing to restack.
            visible = function() return self.run ~= nil or self.allowed ~= false end,
            -- 1.34.89 (Albert): with nothing to restack it is a Rescan button, so it is only
            -- greyed out while the bank is being checked.
            enabled = function() return self.run ~= nil or self.list ~= nil end,
        },
    }
end

function Restack:KeyText()
    if self.run then return self.run.stopping and (GetString(SI_FURYSGUILDTOOLSET_STOPPING_RESTACK)) or GetString(SI_FURYSGUILDTOOLSET_STOP_RESTACK) end
    if not self.list then return GetString(SI_FURYSGUILDTOOLSET_RESTACK_CHECKING_THE_BANK) end
    local n = #self.list
    if n == 0 then return GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_RESTACK_RESCAN) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACK_ITEMS_STACKS), Plural(n, SI_FURYSGUILDTOOLSET_N_ITEM_ONE, SI_FURYSGUILDTOOLSET_N_ITEMS_MANY), self.stacks or 0)
end

function Restack:UpdateKeys()
    if self.keys and KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keys) end
end

-- The key strip and Bindings.xml can both pass on one key press: only the first counts.
local lastPress = 0
function Restack.KeyPressed()
    local self = Restack
    local now = GetGameTimeMilliseconds()
    if now - lastPress < 400 then return end
    lastPress = now
    if not (self.sv and self.sv.enabled) or not IsGuildBankOpen() then return end
    if GT.BankJunk and GT.BankJunk.run then return end   -- 2026.12.18.03: one bank job at a time
    if self.run then
        self:Stop()
    elseif self.list and #self.list == 0 then
        self:Rescan()
    else
        self:Ask()
    end
end

-- Looks through the bank again (1.34.89) and says what it found.
function Restack:Rescan()
    self:Scan()
    self:UpdateKeys()
    local n = #self.list
    if n == 0 then
        GT.Theme.Alert(GetString(SI_FURYSGUILDTOOLSET_NOTHING_TO_RESTACK), "good", 1800, GetString(SI_FURYSGUILDTOOLSET_EVERY_ITEM_IN_THIS_GUILD_BANK))
    else
        GT.Theme.Alert(string.format(GetString(SI_FURYSGUILDTOOLSET_TO_RESTACK), Plural(n, SI_FURYSGUILDTOOLSET_N_ITEM_ONE, SI_FURYSGUILDTOOLSET_N_ITEMS_MANY)), "info", 1800, string.format(GetString(SI_FURYSGUILDTOOLSET_STACKS_CAN_BECOME), self.stacks, self.after))
    end
end

function Restack:Ask()
    if not self.list or #self.list == 0 then return end
    if GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOTS then
        GT.Theme.Alert(GetString(SI_FURYSGUILDTOOLSET_MAKE_ROOM_IN_YOUR_BAG), "warn", 2500, string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACKING_NEEDS_FREE_BAG_SLOTS), FREE_SLOTS))
        return
    end
    local list, guildId = self.list, self.guildId
    if not self.sv.ask then
        self:Start(list, guildId)
        return
    end
    local n = #list
    local body = string.format(GetString(SI_FURYSGUILDTOOLSET_ITEMS_SIT_IN_PART_STACKS),
        Plural(n, SI_FURYSGUILDTOOLSET_N_ITEM_ONE, SI_FURYSGUILDTOOLSET_N_ITEMS_MANY), self.stacks, self.stacks, self.after, self.stacks - self.after)
    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACK_THE_GUILD_BANK), U.GuildName(guildId)), body, GetString(SI_FURYSGUILDTOOLSET_RESTACK), function()
        if IsGuildBankOpen() and not self.run and GetSelectedGuildBankId() == guildId then self:Start(list, guildId) end
    end)
end

------------------------------------------------------------------------------
-- Counting an item in your bag and craft bag
------------------------------------------------------------------------------

-- Your bag's stacks of this item: { { slot =, count = }, ... }
local function BagStacks(id)
    local out = {}
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
        if data.itemInstanceId == id then
            out[#out + 1] = { slot = data.slotIndex, count = GetSlotStackSize(BAG_BACKPACK, data.slotIndex) }
        end
    end
    return out
end

-- How many of this item are in your craft bag (ESO Plus), and its slot there.
local function CraftStack(link, id)
    local slot = GetItemLinkItemId(link)
    if slot and slot > 0 and GetItemInstanceId(BAG_VIRTUAL, slot) == id then
        return GetSlotStackSize(BAG_VIRTUAL, slot), slot
    end
    return 0, nil
end

local function ItemName(group)
    return zo_strformat("<<1>>", GetItemLinkName(group.link))
end

-- Free slots in the open guild bank, and its size (1.34.88: for the summary).
local function BankFree()
    local size = GetBagSize(BAG_GUILDBANK)
    return size - GetNumBagUsedSlots(BAG_GUILDBANK), size
end

-- How many of this item you have in your bag and craft bag together.
local function Have(group)
    local n = CraftStack(group.link, group.id)
    for _, s in ipairs(BagStacks(group.id)) do n = n + s.count end
    return n
end

-- Moves count items from one slot to another inside your own bags.
local function Move(fromBag, fromSlot, toBag, toSlot, count)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, count)
    else
        RequestMoveItem(fromBag, fromSlot, toBag, toSlot, count)
    end
end

------------------------------------------------------------------------------
-- Running a restack: one item at a time, one move at a time
------------------------------------------------------------------------------
-- run = { list, guildId, index, group, own, phase ("take" or "put"), takeIndex,
--         expect (what Have() should read once the last move went through), since, tries,
--         taken (stacks taken out), put (stacks put back), stacksBefore, stacksAfter, done }

function Restack:Start(list, guildId)
    self.run = {
        list = list, guildId = guildId, index = 0,
        stacksBefore = 0, stacksAfter = 0, done = 0,
        freeBefore = BankFree(),
    }
    self:ShowWindow()
    self:UpdateKeys()
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Tick", TICK_MS, function() self:Tick() end)
    self:NextItem()
end

function Restack:NextItem()
    local run = self.run
    run.index = run.index + 1
    local group = run.list[run.index]
    if not group or run.stopping then
        self:Finish()
        return
    end
    run.group = group
    run.own = Have(group)   -- what you had before: never goes into the bank
    run.phase = "take"
    run.takeIndex = 0
    run.taken, run.put, run.tries = 0, 0, 0
    run.takenQty, run.putQty = 0, 0
    self:UpdateWindow()
    self:NextMove()
end

-- Does the guild bank slot still hold this item as a part stack?
local function StillThere(slot, group)
    if GetItemInstanceId(BAG_GUILDBANK, slot) ~= group.id then return false end
    local count, max = GetSlotStackSize(BAG_GUILDBANK, slot)
    return count > 0 and count < max
end

function Restack:NextMove()
    local run = self.run
    if not run then return end
    run.waiting = nil
    local group = run.group
    if run.phase == "take" then
        if not run.stopping then
            -- The next part stack still in the bank (someone may have taken one meanwhile).
            while run.takeIndex < #group.slots do
                run.takeIndex = run.takeIndex + 1
                local slot = group.slots[run.takeIndex]
                if StillThere(slot, group) then
                    if GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOTS then
                        run.stopping = true
                        run.reason = string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_BAG_NEEDS_FREE_SLOTS), FREE_SLOTS)
                        break
                    end
                    local count = GetSlotStackSize(BAG_GUILDBANK, slot)
                    run.move = function() TransferFromGuildBank(slot) end
                    run.takeSlot, run.takeCount = slot, count
                    self:DoMove(Have(group) + count, "taken")
                    return
                end
            end
        end
        run.phase = "put"
    end
    -- Put back exactly what came out of the bank, in full stacks. Never more: the rest is yours.
    local toPut = run.takenQty - run.putQty
    if toPut > 0 and Have(group) - run.own < toPut then
        self:Abort(string.format(GetString(SI_FURYSGUILDTOOLSET_X_CAME_OUT_OF_THE_BANK), toPut, ItemName(group)))
        return
    end
    if toPut <= 0 then
        -- Your own stacks of it in your bag, put back together too (a split can leave two).
        local stacks = BagStacks(group.id)
        local sum = 0
        for _, st in ipairs(stacks) do sum = sum + st.count end
        if #stacks > math.ceil(sum / group.max) then
            table.sort(stacks, function(a, b) return a.count > b.count end)
            local big
            for _, st in ipairs(stacks) do if st.count < group.max then big = st; break end end
            local small = stacks[#stacks]
            if big and small ~= big then
                local n = math.min(small.count, group.max - big.count)
                run.move = function() Move(BAG_BACKPACK, small.slot, BAG_BACKPACK, big.slot, n) end
                run.check = function() return GetSlotStackSize(BAG_BACKPACK, big.slot) >= big.count + n end
                self:DoMove(Have(group))
                return
            end
        end
        if run.taken > 0 then
            if run.taken > run.put then run.done = run.done + 1 end
            run.stacksBefore = run.stacksBefore + run.taken
            run.stacksAfter = run.stacksAfter + run.put
        end
        self:NextItem()
        return
    end
    run.want = math.min(group.max, toPut)
    self:PutStack(group, run.want)
end

-- Makes one stack of exactly want in your bag and puts it in the bank, or gets one step closer.
function Restack:PutStack(group, want)
    local run = self.run
    local have = Have(group)
    local stacks = BagStacks(group.id)
    local exact, bigger
    for _, s in ipairs(stacks) do
        if s.count == want then exact = s end
        if s.count > want and (not bigger or s.count < bigger.count) then bigger = s end
    end
    if exact then
        run.move = function() TransferToGuildBank(BAG_BACKPACK, exact.slot) end
        self:DoMove(have - want, "put")
        return
    end
    local empty = FindFirstEmptySlotInBag(BAG_BACKPACK)
    local craftCount, craftSlot = CraftStack(group.link, group.id)
    if (bigger or craftCount >= want) and empty then
        -- Split off just the amount to put back (the rest is yours), and put it in.
        local fromBag, fromSlot = BAG_BACKPACK, bigger and bigger.slot
        if not bigger then fromBag, fromSlot = BAG_VIRTUAL, craftSlot end
        run.move = function()
            Move(fromBag, fromSlot, BAG_BACKPACK, empty, want)
            TransferToGuildBank(BAG_BACKPACK, empty)
        end
        self:DoMove(have - want, "put")
        return
    end
    -- Every stack in your bag is smaller than one full stack to put back: put two together.
    table.sort(stacks, function(a, b) return a.count > b.count end)
    local big, small = stacks[1], stacks[#stacks]
    if big and small and big ~= small then
        local n = math.min(small.count, want - big.count)
        run.move = function() Move(BAG_BACKPACK, small.slot, BAG_BACKPACK, big.slot, n) end
        run.check = function() return GetSlotStackSize(BAG_BACKPACK, big.slot) >= big.count + n end
        self:DoMove(have)
        return
    end
    if big and craftCount > 0 then
        local n = math.min(craftCount, want - big.count)
        run.move = function() Move(BAG_VIRTUAL, craftSlot, BAG_BACKPACK, big.slot, n) end
        run.check = function() return GetSlotStackSize(BAG_BACKPACK, big.slot) >= big.count + n end
        self:DoMove(have)
        return
    end
    -- Nothing left to try (no free slot): stop and say what is still in your bag.
    run.stopping = true
    run.reason = run.reason or GetString(SI_FURYSGUILDTOOLSET_YOUR_BAG_HAS_NO_FREE_SLOT)
    self:Abort(run.reason)
end

-- Makes the move and waits (Tick) until it went through: Have() reaches expect (a take adds,
-- a put removes) or, for a move inside your own bag, run.check() says so. counter ("taken" or
-- "put") is counted once the move went through.
function Restack:DoMove(expect, counter)
    local run = self.run
    run.expect, run.counter = expect, counter
    run.since = GetGameTimeMilliseconds()
    run.waiting = true
    run.move()
end

function Restack:Tick()
    local run = self.run
    if not run or not run.waiting then return end
    local now = GetGameTimeMilliseconds()
    if run.pauseUntil and now < run.pauseUntil then return end
    local done
    if run.check then
        done = run.check()
    elseif run.phase == "take" then
        done = Have(run.group) >= run.expect
    else
        done = Have(run.group) <= run.expect
    end
    if done then
        if run.counter == "taken" then
            run.taken, run.takenQty = run.taken + 1, run.takenQty + run.takeCount
        elseif run.counter == "put" then
            run.put, run.putQty = run.put + 1, run.putQty + run.want
        end
        run.waiting, run.check, run.counter, run.pauseUntil, run.tries = nil, nil, nil, nil, 0
        zo_callLater(function() if self.run == run then self:NextMove() end end, STEP_MS)
        return
    end
    if run.pauseUntil or now - run.since > WAIT_MS then
        -- The bank was busy, or nothing happened: look again from where things stand now.
        local phase, counter = run.phase, run.counter
        run.waiting, run.check, run.counter, run.pauseUntil = nil, nil, nil, nil
        run.tries = run.tries + 1
        if run.tries > MAX_TRIES then
            self:Abort(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_BANK_DIDN_T_ANSWER))
            return
        end
        if phase == "take" and counter == "taken" then
            if StillThere(run.takeSlot, run.group) then
                run.takeIndex = run.takeIndex - 1   -- not taken yet: try that slot again
            else
                -- Gone from the bank, but not in your bags: someone else may have taken it, or it
                -- went where the toolset can't see. Stop rather than guess.
                self:Abort(string.format(GetString(SI_FURYSGUILDTOOLSET_X_LEFT_THE_BANK_BUT_DIDN),
                    run.takeCount, ItemName(run.group)))
                return
            end
        end
        self:NextMove()
    end
end

-- "The guild bank is busy": wait a little, then look again.
function Restack:OnBusy()
    local run = self.run
    if run and run.waiting then run.pauseUntil = GetGameTimeMilliseconds() + BUSY_MS end
end

-- Stop: the item in hand is put back first, then it ends.
function Restack:Stop()
    local run = self.run
    if not run or run.stopping then return end
    run.stopping = true
    run.reason = GetString(SI_FURYSGUILDTOOLSET_YOU_STOPPED_IT)
    self:UpdateKeys()
    self:UpdateWindow()
end

-- 2026.12.11.03 (Albert): the Bank tab shows each guild's last restack.
function Restack:Remember(run)
    if run.done == 0 then return end
    self.sv.last = self.sv.last or {}
    self.sv.last[run.guildId] = { ts = GetTimeStamp(), freed = run.stacksBefore - run.stacksAfter }
    GT.Report:RefreshIfShown()
end

-- "Last restack 2d ago, 14 slots freed" for the Bank tab; nil while restack is off.
function Restack:LastText(guildId)
    if not self.sv.enabled then return nil end
    local last = self.sv.last and self.sv.last[guildId]
    if not last then return GetString(SI_FURYSGUILDTOOLSET_NOT_RESTACKED_YET) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_RESTACK_FREED), U.FormatAgo(last.ts), Plural(last.freed, SI_FURYSGUILDTOOLSET_N_SLOT_ONE, SI_FURYSGUILDTOOLSET_N_SLOTS_MANY))
end

function Restack:Summary(run)
    if run.done == 0 then return GetString(SI_FURYSGUILDTOOLSET_NOTHING_WAS_RESTACKED) end
    local freed = run.stacksBefore - run.stacksAfter
    return string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACKED_IN_TO_FREED), Plural(run.done, SI_FURYSGUILDTOOLSET_N_ITEM_ONE, SI_FURYSGUILDTOOLSET_N_ITEMS_MANY),
        U.GuildName(run.guildId), Plural(run.stacksBefore, SI_FURYSGUILDTOOLSET_N_STACK_ONE, SI_FURYSGUILDTOOLSET_N_STACKS_MANY), run.stacksAfter, Plural(freed, SI_FURYSGUILDTOOLSET_N_SLOT_ONE, SI_FURYSGUILDTOOLSET_N_SLOTS_MANY))
end

function Restack:Finish()
    local run = self.run
    self:End()
    self:Remember(run)
    if run.reason then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_RESTACK_STOPPED), run.reason, self:Summary(run))
    else
        U.Print(GetString(SI_FURYSGUILDTOOLSET_RESTACK_DONE), self:Summary(run))
    end
    self:ShowSummary(run)
end

-- Ends at once (bank closed, another guild picked, the bank didn't answer). Anything from the
-- bank still in your bag is named in chat, so you can put it back.
function Restack:Abort(reason)
    local run = self.run
    if not run then return end
    self:End()
    self:Remember(run)
    U.Print(GetString(SI_FURYSGUILDTOOLSET_RESTACK_STOPPED_2), reason, self:Summary(run))
    local group = run.group
    if not group then return end
    -- A move already on its way still lands: look a moment later.
    zo_callLater(function()
        local held = Have(group) - run.own
        if held <= 0 then return end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_IN_YOUR_BAG_FROM_THE_2), U.GuildName(run.guildId), held, group.link)
        GT.Theme.Alert(GetString(SI_FURYSGUILDTOOLSET_RESTACK_STOPPED_3), "warn", 4000, string.format(GetString(SI_FURYSGUILDTOOLSET_X_FROM_THE_GUILD_BANK_IS), held, ItemName(group)))
    end, 1500)
end

function Restack:End()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Tick")
    self.run = nil
    if self.win then self.win:SetHidden(true) end
    if IsGuildBankOpen() then self:ScanSoon() end
    self:UpdateKeys()
end

------------------------------------------------------------------------------
-- The progress window (made the first time a restack runs)
------------------------------------------------------------------------------

function Restack:BuildWindow()
    local T = GT.Theme
    local win = WINDOW_MANAGER:CreateTopLevelWindow("FurysGuildToolset_RestackWindow")
    win:SetDimensions(480, 176)
    win:SetAnchor(TOP, GuiRoot, TOP, 0, 140)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", win, CT_BACKDROP)
    bg:SetAnchorFill(win)
    local title = WINDOW_MANAGER:CreateControl("$(parent)Title", win, CT_LABEL)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, 14, 8)
    T.Window(win, { small = true })

    local text = WINDOW_MANAGER:CreateControl("$(parent)Text", win, CT_LABEL)
    text:SetFont(T.FONT_BODY)
    text:SetColor(T.TEXT:UnpackRGBA())
    text:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 52)
    text:SetDimensions(444, 24)

    local track = T.Rect("$(parent)Track", win, T.EDGE, DL_CONTROLS, 1)
    track:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 86)
    track:SetDimensions(444, 12)
    local fill = T.Rect("$(parent)Fill", win, T.ESO and T.SUB or T.VIOLET, DL_CONTROLS, 2)   -- 2026.12.19.12: ESO accent is white
    fill:SetAnchor(TOPLEFT, track, TOPLEFT, 0, 0)
    fill:SetDimensions(0, 12)

    local pct = WINDOW_MANAGER:CreateControl("$(parent)Pct", win, CT_LABEL)
    pct:SetFont(T.FONT_SMALL)
    pct:SetColor(T.SUB:UnpackRGBA())
    pct:SetAnchor(TOPLEFT, track, BOTTOMLEFT, 0, 6)

    local stop = T.Button("$(parent)Stop", win, GetString(SI_LIBFURY_W_STOP), function() self:Stop() end,
        GetString(SI_FURYSGUILDTOOLSET_STOPS_AFTER_THE_ITEM_IN_HAND))
    stop:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)

    -- 1.34.88 (Albert): the summary when it ends, in two columns, with a Close button.
    local names = WINDOW_MANAGER:CreateControl("$(parent)SumNames", win, CT_LABEL)
    names:SetFont(T.FONT_BODY)
    names:SetColor(T.SUB:UnpackRGBA())
    names:SetAnchor(TOPLEFT, win, TOPLEFT, 18, 54)
    local values = WINDOW_MANAGER:CreateControl("$(parent)SumValues", win, CT_LABEL)
    values:SetFont(T.FONT_BODY)
    values:SetColor(T.TEXT:UnpackRGBA())
    values:SetAnchor(TOPLEFT, win, TOPLEFT, 190, 54)
    local close = T.Button("$(parent)Close", win, GetString(SI_DIALOG_CLOSE), function() win:SetHidden(true) end, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THIS_SUMMARY))
    close:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -16, -14)

    self.win, self.winTitle, self.winText, self.winFill, self.winPct, self.winStop = win, title, text, fill, pct, stop
    self.winTrack, self.winNames, self.winValues, self.winClose = track, names, values, close
end

-- Progress (summary false) or summary (true): which parts of the window show.
function Restack:WindowMode(summary)
    for _, c in ipairs({ self.winText, self.winTrack, self.winFill, self.winPct, self.winStop }) do c:SetHidden(summary) end
    for _, c in ipairs({ self.winNames, self.winValues, self.winClose }) do c:SetHidden(not summary) end
    self.win:SetHeight(summary and 228 or 176)
end

-- The summary: items, stacks joined, the bank's free slots before and after, slots freed. The
-- bank's own count is read a moment after the last deposit, so it has caught up. Only while the
-- bank is open (closing the bank closes it too).
function Restack:ShowSummary(run)
    if not IsGuildBankOpen() then return end
    zo_callLater(function()
        if not IsGuildBankOpen() or self.run then return end
        local freeAfter, size = BankFree()
        local freed = run.stacksBefore - run.stacksAfter
        self.winTitle:SetText(run.reason and string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACK_STOPPED_4), run.reason)
            or string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACK_DONE_GUILD_BANK), U.GuildName(run.guildId)))
        self.winNames:SetText(GetString(SI_FURYSGUILDTOOLSET_ITEMS_RESTACKED_STACKS_JOINED_BANK_FREE))
        self.winValues:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_INTO_BEFORE_AFTER_OF),
            run.done, run.stacksBefore, run.stacksAfter, run.freeBefore or 0, freeAfter, size, freed))
        self:WindowMode(true)
        self.win:SetHidden(false)
        GT.Theme.OnTop(self.win)
    end, 1000)
end

function Restack:ShowWindow()
    if not self.win then self:BuildWindow() end
    self:WindowMode(false)
    self.winTitle:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_RESTACKING_GUILD_BANK), U.GuildName(self.run.guildId)))
    self:UpdateWindow()
    self.win:SetHidden(false)
    GT.Theme.OnTop(self.win)
end

function Restack:UpdateWindow()
    local run = self.run
    if not run or not self.win then return end
    local total = #run.list
    local index = math.min(math.max(run.index, 1), total)
    local group = run.list[index]
    if group then
        self.winText:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_ITEM_OF_STACKS_TO), index, total,
            zo_strformat("<<1>>", GetItemLinkName(group.link)), #group.slots, math.ceil(group.total / group.max)))
    end
    local share = total > 0 and (index - 1) / total or 0
    self.winFill:SetWidth(math.floor(444 * share + 0.5))
    self.winPct:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_OF_DONE), math.floor(share * 100 + 0.5), index - 1, total,
        run.stopping and (GetString(SI_FURYSGUILDTOOLSET_STOPPING_AFTER_THIS_ITEM)) or ""))
end

------------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------------

function Restack:BuildSettings(options)
    local sv, d = self.sv, self.defaults
    local controls = {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_PUTS_PART_STACKS_OF_THE_SAME) },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_WHAT_IT_DOES) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_RESTACK_BUTTON_AT_THE_GUILD_BANK),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_RESTACK_BUTTON_AT_THE),
          getFunc = function() return sv.enabled end, setFunc = function(v) sv.enabled = v; self:Listen() end, default = d.enabled },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ASK_BEFORE_STARTING),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_WILL_BE_RESTACKED_AND),
          getFunc = LibFury.SvGet(sv, "ask"), setFunc = LibFury.SvSet(sv, "ask"), default = d.ask,
          disabled = function() return not sv.enabled end },
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_RESTACK), state = function() return sv.enabled end, controls = controls }
end
