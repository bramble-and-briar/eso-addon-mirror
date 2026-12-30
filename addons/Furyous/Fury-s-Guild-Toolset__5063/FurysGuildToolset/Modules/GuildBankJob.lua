-- What the two jobs at the guild bank share, Restack and Clear guild bank junk: their button on the key strip,
-- looking through the bank a moment after it changed, waiting while the bank is busy, and moving items in your
-- own bags. Only one of them runs at a time.

local GT = FurysGuildToolset

local Job = {
    TICK_MS = 200,      -- how often a running job looks whether the last move went through
    STEP_MS = 150,      -- pause between two moves
    WAIT_MS = 6000,     -- no change after this long: the move is tried again
    MAX_TRIES = 5,
    FREE_SLOTS = 2,     -- bag slots a job needs
}
GT.GuildBankJob = Job

local BUSY_MS = 2500        -- the bank said it was busy: wait this long, then try again
local SCAN_DELAY_MS = 1500  -- a big guild bank says "ready" a few times while it loads
local PRESS_MS = 400

-- one, many: ids of the whole count phrase ("%d stack", "%d stacks").
function Job.Plural(n, one, many)
    return string.format(GetString(n == 1 and one or many), n)
end

function Job.ItemName(link)
    return zo_strformat("<<1>>", GetItemLinkName(link))
end

-- Your bag's stacks of an item, to be used at once: { { slot =, count = }, ... }
function Job.BagStacks(id)
    local out = {}
    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK)) do
        if data.itemInstanceId == id then
            -- check-ok slot-without-id
            out[#out + 1] = { slot = data.slotIndex, count = GetSlotStackSize(BAG_BACKPACK, data.slotIndex) }
        end
    end
    return out
end

-- How many of an item are in your craft bag (ESO Plus), and its slot there.
function Job.CraftStack(link, id)
    local slot = GetItemLinkItemId(link)
    if slot and slot > 0 and GetItemInstanceId(BAG_VIRTUAL, slot) == id then
        return GetSlotStackSize(BAG_VIRTUAL, slot), slot
    end
    return 0, nil
end

-- How many of an item ({ link =, id = }) you have in your bag and craft bag together.
function Job.Have(item)
    local n = Job.CraftStack(item.link, item.id)
    for _, s in ipairs(Job.BagStacks(item.id)) do n = n + s.count end
    return n
end

-- Moves count items from one slot to another inside your own bags.
function Job.Move(fromBag, fromSlot, toBag, toSlot, count)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, count)
    else
        RequestMoveItem(fromBag, fromSlot, toBag, toSlot, count)
    end
end

-- The part of the module itself: Job.Mix(module, name) adds it. name = the name its events go under. The module has
-- Scan (fills self.list), BuildKeys (self.keys), Start(list, guildId), Tick and Abort(reason); self.run is the job
-- under way.
local Shared = {}

function Job.Mix(module, name)
    module.jobName, module.lastPress = name, 0
    zo_mixin(module, Shared)
end

function Shared:OnOpen()
    self.list, self.allowed = nil, nil
    local name = self.jobName
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEMS_READY, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_SELECTED, function() self:OnSelected() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEM_REMOVED, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_ITEM_ADDED, function() self:ScanSoon() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GUILD_BANK_TRANSFER_ERROR, function() self:OnBusy() end)
    if not self.keys then self:BuildKeys() end
    self:ShowKeys()
end

function Shared:OnClose()
    if self.run then self:Abort(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_BANK_CLOSED)) end
    local name = self.jobName
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_ITEMS_READY)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_SELECTED)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_ITEM_REMOVED)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_ITEM_ADDED)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_GUILD_BANK_TRANSFER_ERROR)
    EVENT_MANAGER:UnregisterForUpdate(self.jobName .. "Scan")
    if self.keys and KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keys)
    end
    if self.win then self.win:SetHidden(true) end
    self.list = nil
end

-- Another guild picked at the bank: what was found belongs to the old one.
function Shared:OnSelected()
    if self.run then self:Abort(GetString(SI_FURYSGUILDTOOLSET_YOU_SWITCHED_TO_ANOTHER_GUILD_S)) end
    self.list, self.allowed = nil, nil
    self:UpdateKeys()
end

function Shared:ScanSoon()
    if self.run then return end
    EVENT_MANAGER:UnregisterForUpdate(self.jobName .. "Scan")
    EVENT_MANAGER:RegisterForUpdate(self.jobName .. "Scan", SCAN_DELAY_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(self.jobName .. "Scan")
        if IsGuildBankOpen() and not self.run then
            if self.keys then self:ShowKeys() end
            self:Scan()
            self:UpdateKeys()
        end
    end)
end

function Shared:ShowKeys()
    if KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then return end
    KEYBIND_STRIP:AddKeybindButtonGroup(self.keys)
end

function Shared:UpdateKeys()
    if self.keys and KEYBIND_STRIP:HasKeybindButtonGroup(self.keys) then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keys)
    end
end

-- The key strip and Bindings.xml can both pass on one key press: only the first counts.
function Shared:FirstPress()
    local now = GetGameTimeMilliseconds()
    if now - self.lastPress < PRESS_MS then return false end
    self.lastPress = now
    return true
end

-- Room in your bag for a job? If not, says so. needs = the text id that says how many slots it takes.
function Shared:HasRoom(needs)
    if GetNumBagFreeSlots(BAG_BACKPACK) >= Job.FREE_SLOTS then return true end
    GT.Theme.Alert(GetString(SI_FURYSGUILDTOOLSET_MAKE_ROOM_IN_YOUR_BAG), "warn", 2500, string.format(GetString(needs), Job.FREE_SLOTS))
    return false
end

-- Asks, then starts on this list if the bank still shows the same guild.
function Shared:AskStart(title, body, yes, list, guildId)
    GT.Theme.Confirm(string.format(GetString(title), GT.Util.GuildName(guildId)), body, GetString(yes), function()
        if not IsGuildBankOpen() or self.run or GetSelectedGuildBankId() ~= guildId then return end
        self:Start(list, guildId)
    end)
end

function Shared:StartTicking()
    self:UpdateKeys()
    EVENT_MANAGER:RegisterForUpdate(self.jobName .. "Tick", Job.TICK_MS, function() self:Tick() end)
end

-- The run is over, however it ended.
function Shared:EndRun()
    EVENT_MANAGER:UnregisterForUpdate(self.jobName .. "Tick")
    self.run = nil
    if IsGuildBankOpen() then self:ScanSoon() end
    self:UpdateKeys()
end

-- "The guild bank is busy": wait a little, then look again.
function Shared:OnBusy()
    local run = self.run
    if run and run.waiting then run.pauseUntil = GetGameTimeMilliseconds() + BUSY_MS end
end

-- Stop asked for: the move in hand is finished first. Answers true the first time.
function Shared:StopSoon()
    local run = self.run
    if not run or run.stopping then return false end
    run.stopping = true
    run.reason = GetString(SI_FURYSGUILDTOOLSET_YOU_STOPPED_IT)
    self:UpdateKeys()
    return true
end
