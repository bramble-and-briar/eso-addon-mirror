-- When it reads: in small steps after login, and again soon after something changed.

local FIL = FurysInventoryLedger
local async = LibAsync
local I = FIL.inner
local CharSteps, ScanCharacterBags, BankSteps, ScanBank = I.CharSteps, I.ScanCharacterBags, I.BankSteps, I.ScanBank
local PruneLeftGuilds, CraftSteps, ScanCraftBag = I.PruneLeftGuilds, I.CraftSteps, I.ScanCraftBag
local StorageBagSteps, ScanStorageBag, StorageSteps = I.StorageBagSteps, I.ScanStorageBag, I.StorageSteps
local ScanStorageIfReadable, HouseSteps, ScanPlacedFurniture = I.ScanStorageIfReadable, I.HouseSteps, I.ScanPlacedFurniture
local ScanCurrencies, CurrencySteps = I.ScanCurrencies, I.CurrencySteps

local HOUSE_DELAY_MS = 4000      -- give placed furniture time to load after zoning into a house
local FIRST_STEP_MS = 2000       -- the login read starts this long after the loading screen

-- Debounced rescans
local openStorageBag = nil
I.pending = {}

-- An item or currency change only notes WHAT changed (a flag, nothing else). The bags are read again
-- later, all at once: when you open the summary, the copy window, Find or a tooltip line, and on the
-- way out of the game (logout, character switch, quit, reload).
local reading   -- the part the reader is in the middle of (see "The reader" below)
local function HasPending()
    return reading ~= nil or next(I.pending) ~= nil
end

-- Read only when it is calm. While you play, nothing is read at a crafting station, in a fight, or
-- within two seconds of the last item or currency change.
local CALM_MS = 2000
local lastChangeMs = 0
local function Touch() lastChangeMs = GetGameTimeMilliseconds() end
local function AtStation() return GetCraftingInteractionType() ~= CRAFTING_TYPE_INVALID end
I.worldReady = false   -- false from the moment a loading screen starts until you are back in the world
local function Calm()
    if not I.worldReady or IsUnitInCombat("player") or AtStation() then return false end
    return GetGameTimeMilliseconds() - lastChangeMs >= CALM_MS
end
FIL.Calm = Calm

-- The reader: one LibAsync task reads whatever is noted in `pending`, one small step (one bag slot)
-- per call, so neither a fast nor a slow computer drops frames. A part is only begun when it is calm.
local PARTS = { "char", "cur", "bank", "craft", "storage", "storageAll", "house" }
local READ_WAIT_MS = 500     -- not calm: look again this much later
local readTask = async:Create(FIL.name .. "Reader")
local readerOn = false       -- the task is running, or waiting for calm
-- Placed furniture needs a few seconds to load after you arrive in a house or move a piece
-- (QueueHouse). Until then the reader leaves it alone.
I.houseSettling = false

local function PartSteps(what)
    local steps = {}
    if what == "char" then
        CharSteps(steps)
        CurrencySteps(steps)
    elseif what == "cur" then
        CurrencySteps(steps)
    elseif what == "bank" then
        BankSteps(steps)
    elseif what == "craft" then
        CraftSteps(steps)
    elseif what == "storage" then
        if openStorageBag then StorageBagSteps(steps, openStorageBag) end
    elseif what == "storageAll" then
        StorageSteps(steps)
    elseif what == "house" then
        local _, job = HouseSteps(steps)
        return steps, job and job.houseId
    end
    return steps
end

local function NextPart()
    for _, what in ipairs(PARTS) do
        if I.pending[what] and not (what == "house" and I.houseSettling) then return what end
    end
end

-- Answers true while it wants to be called again (LibAsync's rule for a task function).
local function ReaderStep(task)
    local r = reading
    if not r then
        local what = NextPart()
        if not what then
            readerOn = false
            return false
        end
        if not Calm() then
            task:Delay(READ_WAIT_MS, ReaderStep)
            return false
        end
        I.pending[what] = nil
        if what == "char" then I.pending.cur = nil end   -- the wallets are read with the bags
        r = { what = what, at = 1, busy = true }
        reading = r
        r.steps, r.houseId = PartSteps(what)
        r.busy = nil
        return true
    end
    if not Calm() then
        I.pending[r.what] = true
        reading = nil
        return true
    end
    -- you left the house while its furniture was being read: dropped, read on your next visit
    if r.houseId and GetCurrentZoneHouseId() ~= r.houseId then
        reading = nil
        return true
    end
    local step = r.steps[r.at]
    if not step then
        reading = nil
        I.charRec.updated = GetTimeStamp()
        return true
    end
    r.busy = true
    local done = step()
    r.busy = nil
    if done then r.at = r.at + 1 end
    return true
end

local function StartReader(delay)
    -- A step failed (the game showed the error) and LibAsync stopped the task: that part is
    -- dropped and the reader may start again for the others.
    if reading and reading.busy then reading, readerOn = nil, false end
    if readerOn or not HasPending() then return end
    readerOn = true
    readTask:Delay(delay or 0, ReaderStep)
end

function FIL.FlushSoon() StartReader(100) end

-- Stops the reader. The part it was in the middle of is noted as still to read.
function I.StopReader()
    readTask:Cancel()
    readerOn = false
    if reading then
        if not reading.busy then I.pending[reading.what] = true end
        reading = nil
    end
end

-- Everything that is noted, here and now. For the moments something needs the data at once.
local function FlushPending()
    -- a house you just entered is still loading its furniture: that one read keeps waiting for
    -- its own timer, or a half-loaded list would replace the saved one
    local settling = I.houseSettling
    if not settling then EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce") end
    I.StopReader()
    if not HasPending() then return end
    if I.pending.char then ScanCharacterBags(); ScanCurrencies() end
    if I.pending.cur and not I.pending.char then ScanCurrencies() end
    if I.pending.bank then ScanBank() end
    if I.pending.craft then ScanCraftBag() end
    if I.pending.storage and openStorageBag then ScanStorageBag(openStorageBag) end
    if I.pending.storageAll then ScanStorageIfReadable() end
    if I.pending.house and not settling then ScanPlacedFurniture() end
    I.charRec.updated = GetTimeStamp()
    I.pending = settling and { house = true } or {}
end

-- The full read at login, in steps (the reader), starting two seconds after the loading screen.
-- Anything that needs the data before it is done (the summary, logout) reads the rest at once.
local function ReadInParts()
    I.pending.char, I.pending.bank, I.pending.craft, I.pending.storageAll = true, true, true, true
    StartReader(FIRST_STEP_MS)
end

-- Notes that something needs reading again. No reading here.
local function Mark(what)
    I.pending[what] = true
    Touch()
end

-- Placed furniture can only be read while you are in the house, so it still gets a short timer:
-- the game needs a few seconds to load it. Then the reader reads it, a piece per step.
-- A piece placed or taken while a reading runs starts this over.
local function DropHouseRead()
    if reading and reading.what == "house" then reading = nil end
end

local function QueueHouse(delay)
    I.pending.house = true
    I.houseSettling = true
    DropHouseRead()
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
    EVENT_MANAGER:RegisterForUpdate(FIL.name .. "Debounce", delay, function()
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "Debounce")
        I.houseSettling = false
        StartReader()
    end)
end

local function OnSlotUpdate(_, bagId)
    if bagId == BAG_BACKPACK or bagId == BAG_WORN or bagId == BAG_COMPANION_WORN then
        Mark("char")
    elseif bagId == BAG_BANK or bagId == BAG_SUBSCRIBER_BANK then
        Mark("bank")
    elseif bagId == BAG_VIRTUAL then
        Mark("craft")
    elseif bagId == openStorageBag then
        Mark("storage")
    end
end

local function OnOpenBank(_, bankBag)
    if bankBag == BAG_FURNITURE_VAULT or IsHouseBankBag(bankBag) then
        openStorageBag = bankBag
        -- Noted here and read two seconds later by the calm reader (or when the chest closes), not in
        -- the frame the chest opens
        Mark("storage")
    else
        Mark("bank")
    end
end

local function OnCloseBank()
    if openStorageBag then
        -- Closed while the reader was in the middle of this chest: read it here
        if reading and reading.what == "storage" then
            reading = nil
            I.pending.storage = true
        end
        if I.pending.storage then ScanStorageBag(openStorageBag) end   -- only when not read yet
        openStorageBag = nil
        I.pending.storage = nil
    end
end

-- The full read happens once per login or reload. After that the item, bank and currency
-- events only note what changed, and it is read when it is needed (see FlushPending).
local firstActivation = true

local WARM_DELAY_MS = 20000   -- after the login reading (ReadInParts)

local function OnPlayerActivated()
    I.worldReady = true
    Touch()
    if firstActivation then
        firstActivation = false
        ReadInParts()
        -- The Summary's rows are made ahead, a few per frame, once the login reading is done.
        zo_callLater(FIL.WarmSummary, WARM_DELAY_MS)
        -- The inventory window joins the game screens its switches name (nothing is built when they
        -- are all off), and its list is made ahead 25 seconds later.
        FIL.ApplyBrowserDock()
        zo_callLater(FIL.WarmBrowser, WARM_DELAY_MS + 5000)
        -- The item tooltip line's index is made ahead too (only with that line on)
        zo_callLater(FIL.WarmOwned, WARM_DELAY_MS + 10000)
        -- Old guild banks, once per login, well after the login reading
        zo_callLater(function() PruneLeftGuilds() end, WARM_DELAY_MS + 15000)
        -- One line on a new install, like every Fury addon.
        if FIL.newInstall then
            FIL.Theme.Welcome(I.SV, "welcomeShown", GetString(SI_FURYSINVENTORYLEDGER_WELCOME_TYPE_FLEDGER_FOR_THE_SUMMARY))
        end
    end
    if GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse() then
        QueueHouse(HOUSE_DELAY_MS)
    end
end

local function OnFurnitureChanged()
    if IsOwnerOfCurrentHouse() then QueueHouse(3000) end
end

I.HasPending, I.AtStation, I.FlushPending, I.Mark, I.DropHouseRead = HasPending, AtStation, FlushPending, Mark, DropHouseRead
I.OnSlotUpdate, I.OnOpenBank, I.OnCloseBank, I.OnPlayerActivated = OnSlotUpdate, OnOpenBank, OnCloseBank, OnPlayerActivated
I.OnFurnitureChanged = OnFurnitureChanged
