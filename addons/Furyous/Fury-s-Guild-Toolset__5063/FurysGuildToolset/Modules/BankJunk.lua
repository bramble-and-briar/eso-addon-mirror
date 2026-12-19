-- Guild bank junk (2026.12.18.03, Albert): right-click an item in a guild bank and mark it as
-- guild bank junk. A button on the key strip at the guild bank then takes every marked stack out
-- and gets rid of it:
--   1. it can be deconstructed: it waits in your bag, and a "Deconstruct guild bank junk" button
--      shows at the next crafting station (or deconstruction assistant) that can take it,
--   2. else it can be sold to a merchant: it is marked as junk in your bag, so it sells with your
--      other junk,
--   3. else it is destroyed.
--
-- A mark is for the item, not one stack: every stack just like it is junk, now and when someone
-- puts more of it in later. Right-click it again to unmark it.
--
-- Items you carry are never touched: only what came out of the bank is split off, marked or
-- destroyed. Each stack taken out shows in guild history as a withdrawal by you.
--
-- Off means off: while the feature is off nothing is registered (the right-click line stays
-- hidden: LibCustomMenu can't take a menu back once it is added).

local GT = FurysGuildToolset
local U = GT.Util

local Junk = GT:RegisterModule("bankjunk", {})
GT.BankJunk = Junk

local NAME = "FurysGuildToolset_BankJunk"
local TICK_MS = 200         -- how often a running clear-out looks whether the last move went through
local STEP_MS = 150         -- pause between two moves
local WAIT_MS = 6000        -- no change after this long: the move is tried again
local BUSY_MS = 2500        -- the bank said it was busy: wait this long, then try again
local MAX_TRIES = 5
local SCAN_DELAY_MS = 1500  -- a big guild bank says "ready" a few times while it loads
local FREE_SLOTS = 2

local function Plural(n, one, many)
    return string.format("%d %s", n, n == 1 and one or many)
end

ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_BANKJUNK", "Guild bank: clear out marked junk")
ZO_CreateStringId("SI_BINDING_NAME_FURYGMT_DECONJUNK", "Crafting station: deconstruct guild bank junk")

Junk.defaults = {
    enabled = false,   -- every feature starts turned off on a new install (Albert's rule)
    ask = true,        -- confirm before a clear-out or a deconstruct starts
    marks = {},        -- [item link] = true: items marked as guild bank junk
    decon = {},        -- [unique id string] = true: taken out, waiting for a crafting station
}

function Junk:Initialize(sv)
    self.sv = sv
    sv.marks = sv.marks or {}
    sv.decon = sv.decon or {}
    self:Listen()
end

-- Registers the guild bank and crafting station events while the feature is on, nothing while off.
function Junk:Listen()
    local events = {
        [EVENT_OPEN_GUILD_BANK] = function() self:OnOpen() end,
        [EVENT_CLOSE_GUILD_BANK] = function() self:OnClose() end,
        [EVENT_CRAFTING_STATION_INTERACT] = function(_, skill, _, mode) self:OnStation(skill, mode) end,
        [EVENT_END_CRAFTING_STATION_INTERACT] = function() self:OnStationEnd() end,
    }
    for event, fn in pairs(events) do
        if self.sv.enabled then
            EVENT_MANAGER:RegisterForEvent(NAME, event, fn)
        else
            EVENT_MANAGER:UnregisterForEvent(NAME, event)
        end
    end
    if self.sv.enabled then
        if not self.menuAdded then
            self.menuAdded = true
            LibCustomMenu:RegisterContextMenu(function(inventorySlot) self:OnMenu(inventorySlot) end, LibCustomMenu.CATEGORY_LATE)
        end
        if IsGuildBankOpen() then self:OnOpen(); self:ScanSoon() end
    else
        if IsGuildBankOpen() then self:OnClose() end
        self:OnStationEnd()
    end
end

------------------------------------------------------------------------------
-- Marking: the right-click menu on a guild bank item
------------------------------------------------------------------------------

function Junk:OnMenu(inventorySlot)
    if not self.sv.enabled or ZO_InventorySlot_GetType(inventorySlot) ~= SLOT_TYPE_GUILD_BANK_ITEM then return end
    local bag, slot = ZO_Inventory_GetBagAndIndex(inventorySlot)
    if bag ~= BAG_GUILDBANK then return end
    local link = GetItemLink(bag, slot)
    if link == "" or not self:Allowed(GetSelectedGuildBankId()) then return end
    if self.sv.marks[link] then
        AddCustomMenuItem("Unmark guild bank junk", function() self:SetMark(link, false) end, MENU_ADD_OPTION_LABEL)
    else
        AddCustomMenuItem("Mark as guild bank junk", function() self:SetMark(link, true) end, MENU_ADD_OPTION_LABEL)
    end
end

function Junk:SetMark(link, on)
    self.sv.marks[link] = on or nil
    U.Print(on and "%s marked as guild bank junk. Every stack just like it goes with the Clear guild bank junk button."
        or "%s is no longer guild bank junk.", link)
    if IsGuildBankOpen() and not self.run then
        self:Scan()
        self:UpdateKeys()
    end
end

function Junk:NumMarks()
    local n = 0
    for _ in pairs(self.sv.marks) do n = n + 1 end
    return n
end

------------------------------------------------------------------------------
-- Guild bank open / close
------------------------------------------------------------------------------

function Junk:OnOpen()
    self.list, self.allowed = nil, nil
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEMS_READY, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_SELECTED, function() self:OnSelected() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_REMOVED, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_ADDED, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GUILD_BANK_TRANSFER_ERROR, function() self:OnBusy() end)
    if not self.keys then self:BuildKeys() end
    if not KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:AddKeybindButtonGroup(self.keys) end
end

function Junk:OnClose()
    if self.run then self:Abort("the guild bank closed") end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_ITEMS_READY)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_SELECTED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_REMOVED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_ITEM_ADDED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GUILD_BANK_TRANSFER_ERROR)
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Scan")
    if self.keys and KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keys) end
    self.list = nil
end

function Junk:OnSelected()
    if self.run then self:Abort("you switched to another guild's bank") end
    self.list, self.allowed = nil, nil
    self:UpdateKeys()
end

function Junk:ScanSoon()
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

-- Can you take things out of this guild's bank?
function Junk:Allowed(guildId)
    return guildId and guildId ~= 0
        and DoesGuildHavePrivilege(guildId, GUILD_PRIVILEGE_BANK_DEPOSIT)
        and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_BANK_WITHDRAW)
end

-- self.list: the marked stacks in the open guild bank, { slot, link, id, count }.
function Junk:Scan()
    self.list = {}
    self.guildId = GetSelectedGuildBankId()
    self.allowed = self:Allowed(self.guildId)
    if not self.allowed or not next(self.sv.marks) then return end
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_GUILDBANK)) do
        local slot = data.slotIndex
        local link = GetItemLink(BAG_GUILDBANK, slot)
        if self.sv.marks[link] then
            self.list[#self.list + 1] = { slot = slot, link = link, id = GetItemInstanceId(BAG_GUILDBANK, slot),
                count = GetSlotStackSize(BAG_GUILDBANK, slot) }
        end
    end
end

------------------------------------------------------------------------------
-- The button on the game's key strip at the guild bank
------------------------------------------------------------------------------

function Junk:BuildKeys()
    self.keys = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        {
            name = function() return self:KeyText() end,
            keybind = "FURYGMT_BANKJUNK",
            callback = function() Junk.KeyPressed() end,
            -- Only there when this bank holds marked junk (or a clear-out is running).
            visible = function() return self.run ~= nil or (self.list ~= nil and #self.list > 0) end,
        },
    }
end

function Junk:KeyText()
    local run = self.run
    if run then
        return run.stopping and "Stopping" or string.format("Stop clearing junk (%d of %d)", math.max(run.index, 1), #run.list)
    end
    return string.format("Clear guild bank junk (%s)", Plural(self.list and #self.list or 0, "stack", "stacks"))
end

function Junk:UpdateKeys()
    if self.keys and KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keys) end
end

-- The key strip and Bindings.xml can both pass on one key press: only the first counts.
local lastPress = 0
local function FirstPress()
    local now = GetGameTimeMilliseconds()
    if now - lastPress < 400 then return false end
    lastPress = now
    return true
end

function Junk.KeyPressed()
    local self = Junk
    if not FirstPress() or not (self.sv and self.sv.enabled) or not IsGuildBankOpen() then return end
    if self.run then
        self:Stop()
    elseif self.list and #self.list > 0 then
        self:Ask()
    end
end

local function Name(link)
    return zo_strformat("<<1>>", GetItemLinkName(link))
end

-- What will happen to each stack, told before it starts.
local function Sellable(bag, slot)
    local _, _, price = GetItemInfo(bag, slot)
    return price > 0 and CanItemBeMarkedAsJunk(bag, slot) and GetItemSellInformation(bag, slot) ~= ITEM_SELL_INFORMATION_CANNOT_SELL
end

local function Fate(bag, slot)
    if CanItemBeDeconstructed(bag, slot) then return "decon" end
    if Sellable(bag, slot) then return "junk" end
    return "destroy"
end

function Junk:Ask()
    if GT.Restack and GT.Restack.run then
        GT.Theme.Alert("A restack is running", "warn", 2500, "Clear the junk once the restack is done.")
        return
    end
    if GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOTS then
        GT.Theme.Alert("Make room in your bag", "warn", 2500, string.format("Clearing junk needs %d free bag slots.", FREE_SLOTS))
        return
    end
    local list, guildId = self.list, self.guildId
    if not self.sv.ask then
        self:Start(list, guildId)
        return
    end
    local count, doomed = { decon = 0, junk = 0, destroy = 0 }, {}
    for _, entry in ipairs(list) do
        local fate = Fate(BAG_GUILDBANK, entry.slot)
        count[fate] = count[fate] + 1
        if fate == "destroy" and #doomed < 6 then doomed[#doomed + 1] = string.format("%d x %s", entry.count, Name(entry.link)) end
    end
    if count.destroy > #doomed then doomed[#doomed + 1] = "and more" end
    local lines = {}
    if count.decon > 0 then lines[#lines + 1] = string.format("%s to deconstruct: they wait in your bag for your next crafting station.", Plural(count.decon, "stack", "stacks")) end
    if count.junk > 0 then lines[#lines + 1] = string.format("%s marked as junk in your bag, to sell at any merchant.", Plural(count.junk, "stack", "stacks")) end
    if count.destroy > 0 then lines[#lines + 1] = string.format("|cFFC857%s destroyed for good: %s.|r", Plural(count.destroy, "stack", "stacks"), table.concat(doomed, ", ")) end
    local body = string.format("%s of marked junk come out of the bank:\n\n%s\n\nEach stack shows in guild history as a withdrawal by you. Items you carry are never touched.",
        Plural(#list, "stack", "stacks"), table.concat(lines, "\n"))
    GT.Theme.Confirm(string.format("Clear junk out of the %s guild bank?", U.GuildName(guildId)), body, "Clear junk", function()
        if IsGuildBankOpen() and not self.run and GetSelectedGuildBankId() == guildId then self:Start(list, guildId) end
    end)
end

------------------------------------------------------------------------------
-- Your bag and craft bag
------------------------------------------------------------------------------

-- Your bag's stacks of this item: { [slot] = count }
local function BagSlots(id)
    local out = {}
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
        if data.itemInstanceId == id then out[data.slotIndex] = GetSlotStackSize(BAG_BACKPACK, data.slotIndex) end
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

-- How many of this item you have in your bag and craft bag together.
local function Have(entry)
    local n = CraftStack(entry.link, entry.id)
    for _, count in pairs(BagSlots(entry.id)) do n = n + count end
    return n
end

local function Move(fromBag, fromSlot, toBag, toSlot, count)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, count)
    else
        RequestMoveItem(fromBag, fromSlot, toBag, toSlot, count)
    end
end

------------------------------------------------------------------------------
-- Running a clear-out: one stack at a time
------------------------------------------------------------------------------
-- run = { list, guildId, index, entry, own, before (bag slots before), phase ("take", "split",
--         "act"), slot (the bag slot that holds just what came out), waiting, check, since,
--         tries, decon, junk, destroyed, left }

function Junk:Start(list, guildId)
    self.run = { list = list, guildId = guildId, index = 0, decon = 0, junk = 0, destroyed = 0, left = {} }
    self:UpdateKeys()
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Tick", TICK_MS, function() self:Tick() end)
    self:Next()
end

-- Does the guild bank slot still hold this marked stack?
local function StillThere(entry)
    return GetItemLink(BAG_GUILDBANK, entry.slot) == entry.link and GetSlotStackSize(BAG_GUILDBANK, entry.slot) == entry.count
end

function Junk:Next()
    local run = self.run
    if not run then return end
    run.index = run.index + 1
    local entry = run.list[run.index]
    if not entry or run.stopping then
        self:Finish()
        return
    end
    self:UpdateKeys()
    if not StillThere(entry) then   -- someone took it meanwhile, or it changed
        self:Next()
        return
    end
    if GetNumBagFreeSlots(BAG_BACKPACK) < FREE_SLOTS then
        run.reason = string.format("your bag needs %d free slots", FREE_SLOTS)
        self:Finish()
        return
    end
    run.entry, run.phase, run.tries, run.slot = entry, "take", 0, nil
    run.own = Have(entry)
    run.before = BagSlots(entry.id)
    self:Wait(function() TransferFromGuildBank(entry.slot) end, function() return Have(entry) >= run.own + entry.count end)
end

-- Makes the move and waits (Tick) until check() says it went through.
function Junk:Wait(move, check)
    local run = self.run
    run.move, run.check = move, check
    run.since = GetGameTimeMilliseconds()
    run.waiting = true
    move()
end

function Junk:Tick()
    local run = self.run
    if not run or not run.waiting then return end
    local now = GetGameTimeMilliseconds()
    if run.pauseUntil and now < run.pauseUntil then return end
    if run.check() then
        run.waiting, run.pauseUntil, run.tries = nil, nil, 0
        zo_callLater(function() if self.run == run then self:Step() end end, STEP_MS)
        return
    end
    if run.pauseUntil or now - run.since > WAIT_MS then
        run.pauseUntil = nil
        run.tries = run.tries + 1
        if run.tries > MAX_TRIES then
            self:Abort("the game didn't answer")
            return
        end
        if run.phase == "take" and not StillThere(run.entry) then
            self:Abort(string.format("%d x %s left the bank but didn't show up in your bag or craft bag (someone else may have taken it)",
                run.entry.count, Name(run.entry.link)))
            return
        end
        run.since = now
        run.move()
    end
end

-- "The guild bank is busy": wait a little, then look again.
function Junk:OnBusy()
    local run = self.run
    if run and run.waiting then run.pauseUntil = GetGameTimeMilliseconds() + BUSY_MS end
end

-- After a move went through: find the bag slot that holds just what came out, then deal with it.
function Junk:Step()
    local run = self.run
    local entry = run.entry
    if run.phase == "take" then
        -- A new bag slot with exactly what came out: that's it (nothing of yours in it).
        for slot, count in pairs(BagSlots(entry.id)) do
            if not run.before[slot] and count == entry.count then
                run.slot = slot
                self:Act()
                return
            end
        end
        -- It joined a stack of yours (or went to the craft bag): split just that much off.
        local empty = FindFirstEmptySlotInBag(BAG_BACKPACK)
        local fromBag, fromSlot, best
        for slot, count in pairs(BagSlots(entry.id)) do
            if count >= entry.count and (not best or count < best) then fromBag, fromSlot, best = BAG_BACKPACK, slot, count end
        end
        if not fromSlot then
            local craftCount, craftSlot = CraftStack(entry.link, entry.id)
            if craftCount >= entry.count then fromBag, fromSlot = BAG_VIRTUAL, craftSlot end
        end
        if not (empty and fromSlot) then
            -- Can't split it off safely: leave it in your bag and say so.
            run.left[#run.left + 1] = string.format("%d x %s", entry.count, entry.link)
            self:Next()
            return
        end
        run.phase, run.slot = "split", empty
        self:Wait(function() Move(fromBag, fromSlot, BAG_BACKPACK, empty, entry.count) end, function()
            return GetItemInstanceId(BAG_BACKPACK, empty) == entry.id and GetSlotStackSize(BAG_BACKPACK, empty) == entry.count
        end)
        return
    end
    if run.phase == "split" then
        self:Act()
        return
    end
    self:Next()   -- "act" went through
end

-- Deconstruct later, mark as junk, or destroy the bag slot that holds just what came out.
function Junk:Act()
    local run = self.run
    local slot = run.slot
    run.phase = "act"
    local fate = Fate(BAG_BACKPACK, slot)
    if fate == "decon" then
        self.sv.decon[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))] = true
        run.decon = run.decon + 1
        self:Next()
    elseif fate == "junk" then
        SetItemIsJunk(BAG_BACKPACK, slot, true)
        run.junk = run.junk + 1
        self:Next()
    else
        local id = run.entry.id
        run.destroyed = run.destroyed + 1
        self:Wait(function() DestroyItem(BAG_BACKPACK, slot) end, function() return GetItemInstanceId(BAG_BACKPACK, slot) ~= id end)
    end
end

function Junk:Stop()
    local run = self.run
    if not run or run.stopping then return end
    run.stopping = true
    run.reason = "you stopped it"
    self:UpdateKeys()
end

function Junk:Summary(run)
    local parts = {}
    if run.decon > 0 then parts[#parts + 1] = string.format("%s to deconstruct at your next crafting station", Plural(run.decon, "stack", "stacks")) end
    if run.junk > 0 then parts[#parts + 1] = string.format("%s marked as junk to sell", Plural(run.junk, "stack", "stacks")) end
    if run.destroyed > 0 then parts[#parts + 1] = string.format("%s destroyed", Plural(run.destroyed, "stack", "stacks")) end
    if #parts == 0 then return "Nothing was taken out." end
    return table.concat(parts, ", ") .. "."
end

function Junk:End()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Tick")
    local run = self.run
    self.run = nil
    if IsGuildBankOpen() then self:ScanSoon() end
    self:UpdateKeys()
    if #run.left > 0 then
        U.Print("|cFFC857Left in your bag (it joined a stack of yours and couldn't be split off): %s. Deal with it by hand.|r", table.concat(run.left, ", "))
    end
end

function Junk:Finish()
    local run = self.run
    self:End()
    local where = U.GuildName(run.guildId)
    if run.reason then
        U.Print("Clearing guild bank junk in %s stopped (%s). %s", where, run.reason, self:Summary(run))
    else
        U.Print("Guild bank junk cleared out of %s. %s", where, self:Summary(run))
    end
    GT.Theme.Alert(run.reason and "Clearing junk stopped" or "Guild bank junk cleared", "good", 3000, self:Summary(run))
end

-- Ends at once (bank closed, another guild picked, the game didn't answer). Anything from the
-- bank still in your bag is named in chat.
function Junk:Abort(reason)
    local run = self.run
    if not run then return end
    self:End()
    U.Print("Clearing guild bank junk stopped: %s. %s", reason, self:Summary(run))
    local entry = run.entry
    if not entry or run.phase ~= "take" then return end
    zo_callLater(function()
        local held = Have(entry) - run.own
        if held > 0 then
            U.Print("|cFFC857Still in your bag from the %s guild bank: %d x %s.|r", U.GuildName(run.guildId), held, entry.link)
        end
    end, 1500)
end

------------------------------------------------------------------------------
-- Deconstructing at a crafting station (or a deconstruction assistant)
------------------------------------------------------------------------------

function Junk:OnStation(skill, mode)
    if not next(self.sv.decon) then return end
    self.station = { skill = skill, universal = mode == CRAFTING_INTERACTION_MODE_UNIVERSAL_DECONSTRUCTION }
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_COMPLETED, function() self:StationRefresh() end)
    -- The station sets up its own key strip first.
    zo_callLater(function() if self.station then self:StationRefresh() end end, 300)
end

function Junk:OnStationEnd()
    self.station = nil
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CRAFT_COMPLETED)
    if self.deconKeys and KEYBIND_STRIP:HasKeybindButtonGroup(self.deconKeys) then KEYBIND_STRIP:RemoveKeybindButtonGroup(self.deconKeys) end
end

-- The guild junk in your bag this station can deconstruct; drops marks of items no longer in your bag.
function Junk:DeconList()
    local list, seen = {}, {}
    local skill = not self.station.universal and self.station.skill or nil
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
        local key = Id64ToString(GetItemUniqueId(BAG_BACKPACK, data.slotIndex))
        if self.sv.decon[key] then
            seen[key] = true
            if CanItemBeDeconstructed(BAG_BACKPACK, data.slotIndex, skill) and not IsItemPlayerLocked(BAG_BACKPACK, data.slotIndex) then
                list[#list + 1] = { slot = data.slotIndex, key = key, count = GetSlotStackSize(BAG_BACKPACK, data.slotIndex) }
            end
        end
    end
    for key in pairs(self.sv.decon) do
        if not seen[key] then self.sv.decon[key] = nil end   -- deconstructed, sold, banked or destroyed
    end
    return list
end

function Junk:StationRefresh()
    if not self.station then return end
    self.deconList = self:DeconList()
    if not self.deconKeys then
        self.deconKeys = {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = function() return string.format("Deconstruct guild bank junk (%d)", self.deconList and #self.deconList or 0) end,
                keybind = "FURYGMT_DECONJUNK",
                callback = function() Junk.KeyDecon() end,
                visible = function() return self.deconList ~= nil and #self.deconList > 0 end,
            },
        }
    end
    if #self.deconList > 0 then
        if not KEYBIND_STRIP:HasKeybindButtonGroup(self.deconKeys) then KEYBIND_STRIP:AddKeybindButtonGroup(self.deconKeys) end
        KEYBIND_STRIP:UpdateKeybindButtonGroup(self.deconKeys)
    elseif KEYBIND_STRIP:HasKeybindButtonGroup(self.deconKeys) then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.deconKeys)
    end
end

function Junk.KeyDecon()
    local self = Junk
    if not FirstPress() or not (self.sv and self.sv.enabled) or not self.station then return end
    local list = self:DeconList()
    if #list == 0 then return end
    local function Go()
        if not self.station then return end
        -- The game takes up to MAX_ITEM_SLOTS_PER_DECONSTRUCTION items and
        -- MAX_ITERATIONS_PER_DECONSTRUCTION pieces at once: the rest goes with the next press.
        PrepareDeconstructMessage()
        local items, pieces = 0, 0
        for _, item in ipairs(self:DeconList()) do
            if items >= MAX_ITEM_SLOTS_PER_DECONSTRUCTION or pieces + item.count > MAX_ITERATIONS_PER_DECONSTRUCTION then break end
            if AddItemToDeconstructMessage(BAG_BACKPACK, item.slot, item.count) then
                items, pieces = items + 1, pieces + item.count
            end
        end
        if items > 0 then SendDeconstructMessage() end
    end
    if not self.sv.ask then Go() return end
    GT.Theme.Confirm("Deconstruct guild bank junk?",
        string.format("%s you took out of a guild bank as junk will be deconstructed here.", Plural(#list, "item", "items")), "Deconstruct", Go)
end

------------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------------

function Junk:BuildSettings(options)
    local sv, d = self.sv, self.defaults
    local controls = {
        { type = "description", text = "Right-click an item in a guild bank and pick Mark as guild bank junk. A Clear guild bank junk button then shows on the key strip at the bottom of that guild bank. It takes every marked stack out and: items that can be deconstructed wait in your bag, and a Deconstruct guild bank junk button shows at your next crafting station; items a merchant buys are marked as junk in your bag; anything else is destroyed. A mark is for the item: every stack just like it counts, also ones put in later. Each stack taken out shows in guild history as a withdrawal by you. Needs permission to withdraw from that guild bank and 2 free bag slots." },
        { type = "header", name = "What it does" },
        { type = "checkbox", name = "Guild bank junk",
          tooltip = "Adds Mark as guild bank junk to the right-click menu of guild bank items, and the Clear guild bank junk button at the guild bank. You can also give both buttons a key in Controls > Fury's Addons > Fury's Guild Toolset.",
          getFunc = function() return sv.enabled end, setFunc = function(v) sv.enabled = v; self:Listen() end, default = d.enabled },
        { type = "checkbox", name = "Ask before starting",
          tooltip = "Shows how many stacks will be deconstructed, marked as junk or destroyed, and asks first. Also asks before deconstructing at a crafting station.",
          getFunc = function() return sv.ask end, setFunc = function(v) sv.ask = v end, default = d.ask,
          disabled = function() return not sv.enabled end },
        { type = "button", name = "Unmark all",
          tooltip = function() return string.format("Forgets every item marked as guild bank junk (%s marked now). Nothing in any bank or bag changes.", Plural(self:NumMarks(), "item", "items")) end,
          func = function()
              GT.Theme.Confirm("Unmark all guild bank junk?", string.format("%s marked as guild bank junk will be forgotten. Nothing in any bank or bag changes.", Plural(self:NumMarks(), "item", "items")), "Unmark all", function()
                  ZO_ClearTable(sv.marks)
                  if IsGuildBankOpen() and not self.run then self:Scan(); self:UpdateKeys() end
              end)
          end,
          disabled = function() return not sv.enabled end },
    }
    options[#options + 1] = { type = "submenu", name = "Guild bank junk", state = function() return sv.enabled end, controls = controls }
end
