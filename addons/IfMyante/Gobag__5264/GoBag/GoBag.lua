-- Go Bag v0.4.0
-- Named gear kits, account-wide. Kit items sort to the top of the bank /
-- house storage lists (keyboard UI). /gobag deposit|withdraw moves a kit
-- while a bank or storage chest is open (works in keyboard and gamepad UI).

local GB = {} -- no globals: everything is local to this file
local ADDON_NAME = "GoBag"
local PREFIX = "|cFFC94A[Go Bag]|r "

local ICON = ZO_CHECK_ICON
local ICON_TINT = ZO_ColorDef:New("FFC94A")
local TICK_MS = 300          -- one move per tick at most
local WAIT_TIMEOUT_MS = 2000 -- give up waiting for the server's reply after this
local MAX_STALL = 6          -- same item re-requested this many times = stop

local defaults = { items = {}, kits = {} }

local function Say(msg) d(PREFIX .. msg) end

-- ================================================================ kits

local memberIndex = {} -- key -> true if the item is in any kit

local function RebuildIndex()
    memberIndex = {}
    for _, kit in pairs(GB.sv.kits) do
        for key in pairs(kit) do memberIndex[key] = true end
    end
end

local function KitNames()
    local names = {}
    for name in pairs(GB.sv.kits) do names[#names + 1] = name end
    table.sort(names)
    return names
end

local function KitSize(kit)
    local n = 0
    for _ in pairs(kit) do n = n + 1 end
    return n
end

-- Name given, or the only kit if there is exactly one.
local function ResolveKit(name)
    if name and name ~= "" then
        if GB.sv.kits[name] then return name end
        local list = table.concat(KitNames(), ", ")
        Say("No kit called '" .. name .. "'. Kits: " .. (list ~= "" and list or "none"))
        return nil
    end
    local names = KitNames()
    if #names == 1 then return names[1] end
    if #names == 0 then Say("No kits yet. Wear a kit and type /gobag addworn <name>") return nil end
    Say("Which kit? " .. table.concat(names, ", "))
    return nil
end

-- ================================================================ items

local function KeyFor(bagId, slotIndex)
    local uid = GetItemUniqueId(bagId, slotIndex)
    if not uid then return nil end
    local key = Id64ToString(uid)
    if key == "0" then return nil end
    return key
end

local function IsInAnyKit(data)
    local uid = data and data.uniqueId
    if not uid then return false end
    return memberIndex[Id64ToString(uid)] == true
end

local function IsAllowedBag(bagId)
    return bagId == BAG_WORN or bagId == BAG_BACKPACK or bagId == BAG_BANK
        or bagId == BAG_SUBSCRIBER_BANK or IsHouseBankBag(bagId)
end

-- Gear only: equipable, not stackable (poisons), not a costume.
local function IsCandidate(bagId, slotIndex)
    if not bagId or not slotIndex or not IsAllowedBag(bagId) then return false end
    if GetItemLink(bagId, slotIndex) == "" then return false end
    if not IsEquipable(bagId, slotIndex) then return false end
    local _, maxStack = GetSlotStackSize(bagId, slotIndex)
    if maxStack and maxStack > 1 then return false end
    if GetItemEquipType(bagId, slotIndex) == EQUIP_TYPE_COSTUME then return false end
    return true
end

local function RefreshLists()
    PLAYER_INVENTORY:UpdateList(INVENTORY_BACKPACK)
    PLAYER_INVENTORY:UpdateList(INVENTORY_BANK)
    PLAYER_INVENTORY:UpdateList(INVENTORY_HOUSE_BANK)
end

local function AddToKit(kitName, bagId, slotIndex, quiet)
    local key = KeyFor(bagId, slotIndex)
    if not key then return false end
    GB.sv.kits[kitName] = GB.sv.kits[kitName] or {}
    local kit = GB.sv.kits[kitName]
    local wornSlot = (bagId == BAG_WORN) and slotIndex or nil
    if kit[key] then
        if wornSlot then kit[key].slot = wornSlot end -- refresh recorded slot
        return false
    end
    local link = GetItemLink(bagId, slotIndex)
    kit[key] = { link = link, slot = wornSlot }
    memberIndex[key] = true
    if not quiet then Say("Added " .. link .. " to " .. kitName) end
    return true
end

local function RemoveFromKit(kitName, key)
    local kit = GB.sv.kits[kitName]
    if not kit or not kit[key] then return end
    local link = kit[key].link
    kit[key] = nil
    if next(kit) == nil then GB.sv.kits[kitName] = nil end
    RebuildIndex()
    Say("Removed " .. (link or key) .. " from " .. kitName)
end

-- Scan bags for the first item belonging to this kit.
local function FindKitItem(kit, bags)
    for _, bag in ipairs(bags) do
        for slot = 0, GetBagSize(bag) - 1 do
            local key = KeyFor(bag, slot)
            if key and kit[key] then return bag, slot, key end
        end
    end
end

local function CountKitItems(kit, bags)
    local n = 0
    for _, bag in ipairs(bags) do
        for slot = 0, GetBagSize(bag) - 1 do
            local key = KeyFor(bag, slot)
            if key and kit[key] then n = n + 1 end
        end
    end
    return n
end

-- Kit items in the backpack that have a recorded slot and won't bind on equip.
-- Returns the one with the lowest slot (main hand before off hand).
local function FindEquippable(kit)
    local bestSlot, bestBag, bestKey, count = nil, nil, nil, 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local key = KeyFor(BAG_BACKPACK, slot)
        local entry = key and kit[key]
        if entry and entry.slot and not ZO_InventorySlot_WillItemBecomeBoundOnEquip(BAG_BACKPACK, slot) then
            count = count + 1
            if not bestSlot or entry.slot < kit[bestKey].slot then
                bestSlot, bestKey = slot, key
            end
        end
    end
    return bestSlot, bestKey, count
end

local function CountUnslotted(kit)
    local noSlot, wouldBind = 0, 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local key = KeyFor(BAG_BACKPACK, slot)
        local entry = key and kit[key]
        if entry then
            if not entry.slot then noSlot = noSlot + 1
            elseif ZO_InventorySlot_WillItemBecomeBoundOnEquip(BAG_BACKPACK, slot) then wouldBind = wouldBind + 1 end
        end
    end
    return noSlot, wouldBind
end

-- ================================================================ bank state

local openBankBag = nil -- BAG_BANK or a house bank bag while one is open

local function BankBagsFor(bankBag)
    if bankBag == BAG_BANK then
        if IsESOPlusSubscriber() then return { BAG_BANK, BAG_SUBSCRIBER_BANK } end
        return { BAG_BANK }
    end
    return { bankBag }
end

local function BankFreeSlots(bags)
    local n = 0
    for _, bag in ipairs(bags) do n = n + GetNumBagFreeSlots(bag) end
    return n
end

local function FindBankSlot(bags)
    for _, bag in ipairs(bags) do
        local slot = FindFirstEmptySlotInBag(bag)
        if slot then return bag, slot end
    end
end

local function MoveOne(srcBag, srcSlot, dstBag, dstSlot)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", srcBag, srcSlot, dstBag, dstSlot, 1)
    else
        RequestMoveItem(srcBag, srcSlot, dstBag, dstSlot, 1)
    end
end

-- ================================================================ transfer job

local job = nil
local TICK_NAME = ADDON_NAME .. "Tick"

local StartJob -- forward declaration (withdraw chains into equip)

local function Finish(msg)
    EVENT_MANAGER:UnregisterForUpdate(TICK_NAME)
    local finished = job
    job = nil
    if finished then
        local kit = GB.sv.kits[finished.kit]
        local remaining = 0
        if kit then
            if finished.mode == "equip" then
                local _, _, c = FindEquippable(kit); remaining = c
            else
                remaining = CountKitItems(kit, finished.sourceBags)
            end
        end
        Say(string.format("%s %s: %d of %d done. %s", finished.mode, finished.kit,
            finished.startCount - remaining, finished.startCount, msg or ""))
        if finished.mode == "equip" and kit then
            local noSlot, wouldBind = CountUnslotted(kit)
            if noSlot > 0 then
                Say(noSlot .. " piece(s) have no recorded slot - equip them by hand, then /gobag addworn " .. finished.kit .. " to record them.")
            end
            if wouldBind > 0 then
                Say(wouldBind .. " piece(s) would become bound if equipped - left in your bags. Equip by hand if you want them bound.")
            end
        end
    end
    RefreshLists()
    return finished
end

local function NoteAttempt(sig)
    if sig == job.lastSig then job.stall = job.stall + 1 else job.stall = 0 end
    job.lastSig = sig
    job.waiting = true
    job.waitStart = GetGameTimeMilliseconds()
end

local function Tick()
    if not job then return Finish() end
    local needsBank = job.mode ~= "equip"
    if needsBank and not openBankBag then return Finish("Stopped: bank closed.") end
    if IsUnitInCombat("player") then return Finish("Stopped: in combat.") end

    if job.waiting and GetGameTimeMilliseconds() - job.waitStart < WAIT_TIMEOUT_MS then return end
    job.waiting = false

    if job.stall >= MAX_STALL then
        local hint = job.mode == "equip" and (" Close the bank and try /gobag equip " .. job.kit) or " Run the command again."
        return Finish("Stopped: the game kept refusing a move." .. hint)
    end

    local kit = GB.sv.kits[job.kit]
    if not kit then return Finish("Kit no longer exists.") end

    if job.mode == "withdraw" then
        local bag, slot, key = FindKitItem(kit, job.bankBags)
        if not bag then
            local kitName = job.kit
            Finish("Done.")
            StartJob("equip", kitName)
            return
        end
        local dst = FindFirstEmptySlotInBag(BAG_BACKPACK)
        if not dst then return Finish("Stopped: bags full.") end
        MoveOne(bag, slot, BAG_BACKPACK, dst)
        NoteAttempt("w" .. key)

    elseif job.mode == "equip" then
        local slot, key = FindEquippable(kit)
        if not slot then return Finish("Done.") end
        RequestEquipItem(BAG_BACKPACK, slot, BAG_WORN, kit[key].slot)
        NoteAttempt("e" .. key)

    else -- deposit
        local bag, slot, key = FindKitItem(kit, { BAG_BACKPACK })
        if bag then
            local dBag, dSlot = FindBankSlot(job.bankBags)
            if not dBag then return Finish("Stopped: bank full.") end
            MoveOne(bag, slot, dBag, dSlot)
            NoteAttempt("d" .. key)
            return
        end
        bag, slot, key = FindKitItem(kit, { BAG_WORN })
        if not bag then return Finish("Done.") end
        if not FindFirstEmptySlotInBag(BAG_BACKPACK) then
            return Finish("Stopped: need 1 free bag slot to take off worn gear.")
        end
        RequestUnequipItem(BAG_WORN, slot)
        NoteAttempt("u" .. key)
    end
end

local function OnSlotUpdate()
    if job then job.waiting = false end
end

local ARM_TIMEOUT_MS = 5 * 60 * 1000
local armed = nil -- { mode, kit, at } : run when the next bank/chest opens

StartJob = function(mode, kitName)
    if job then Say("Already busy with " .. job.kit .. ". /gobag stop to cancel.") return end
    if IsUnitInCombat("player") then Say("Not in combat.") return end
    local kit = GB.sv.kits[kitName]

    if mode == "equip" then
        local _, _, need = FindEquippable(kit)
        if need == 0 then
            local noSlot, wouldBind = CountUnslotted(kit)
            if noSlot + wouldBind == 0 then Say("Nothing from " .. kitName .. " in your bags to equip.")
            else
                if noSlot > 0 then Say(noSlot .. " piece(s) have no recorded slot - equip by hand, then /gobag addworn " .. kitName) end
                if wouldBind > 0 then Say(wouldBind .. " piece(s) would become bound - equip by hand if you want that.") end
            end
            return
        end
        job = { mode = mode, kit = kitName, sourceBags = { BAG_BACKPACK }, startCount = need, stall = 0 }
        Say("equip " .. kitName .. "...")
        EVENT_MANAGER:RegisterForUpdate(TICK_NAME, TICK_MS, Tick)
        return
    end

    if not openBankBag then
        armed = { mode = mode, kit = kitName, at = GetGameTimeMilliseconds() }
        Say("Armed: will " .. mode .. " " .. kitName .. " when you next open a bank or storage chest (within 5 min). /gobag stop cancels.")
        return
    end

    local bankBags = BankBagsFor(openBankBag)
    local sourceBags = (mode == "withdraw") and bankBags or { BAG_BACKPACK, BAG_WORN }
    local need = CountKitItems(kit, sourceBags)

    if mode == "withdraw" then
        if need == 0 then
            Say("Nothing from " .. kitName .. " is in this bank/chest.")
            StartJob("equip", kitName) -- maybe it's already in the bags
            return
        end
        local free = GetNumBagFreeSlots(BAG_BACKPACK)
        if free < need then
            Say(string.format("Need %d free bag slots to withdraw %s, you have %d. Nothing moved.", need, kitName, free))
            return
        end
    else
        if need == 0 then Say("This character isn't carrying or wearing anything from " .. kitName .. ".") return end
        local free = BankFreeSlots(bankBags)
        if free < need then
            Say(string.format("Need %d free bank slots for %s, there are %d. Nothing moved.", need, kitName, free))
            return
        end
    end

    job = { mode = mode, kit = kitName, bankBags = bankBags, sourceBags = sourceBags, startCount = need, stall = 0 }
    Say(mode .. " " .. kitName .. "...")
    EVENT_MANAGER:RegisterForUpdate(TICK_NAME, TICK_MS, Tick)
end

-- ================================================================ bank sort

-- ApplySort() only builds its own sortFn when inventory.sortFn is nil,
-- so setting ours here makes it the one the bank list uses.
local function InstallSort(inventoryType)
    local inv = PLAYER_INVENTORY.inventories[inventoryType]
    if not inv then return end
    local previous = inv.sortFn
    local sortKeys = ZO_Inventory_GetDefaultHeaderSortKeys()
    inv.sortFn = function(e1, e2)
        local a, b = IsInAnyKit(e1.data), IsInAnyKit(e2.data)
        if a ~= b then return a end
        if previous then return previous(e1, e2) end
        return ZO_TableOrderingFunction(e1.data, e2.data, inv.currentSortKey, sortKeys, inv.currentSortOrder)
    end
end

-- ================================================================ UI hooks (keyboard)

-- Right-click menu via LibCustomMenu (avoids the "private function from
-- insecure code" error that direct menu hooks can cause).
local function HookContextMenu()
    LibCustomMenu:RegisterContextMenu(function(inventorySlot, slotActions)
        local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
        if not IsCandidate(bagId, slotIndex) then return end
        local key = KeyFor(bagId, slotIndex)
        if not key then return end

        local entries = {}
        local names = KitNames()
        if #names == 0 then
            entries[1] = { label = "Add to default", callback = function() AddToKit("default", bagId, slotIndex); RefreshLists() end }
        else
            for _, name in ipairs(names) do
                if GB.sv.kits[name][key] then
                    entries[#entries + 1] = { label = "Remove from " .. name, callback = function() RemoveFromKit(name, key); RefreshLists() end }
                else
                    entries[#entries + 1] = { label = "Add to " .. name, callback = function() AddToKit(name, bagId, slotIndex); RefreshLists() end }
                end
            end
        end
        AddCustomSubMenuItem("Go Bag", entries)
    end, LibCustomMenu.CATEGORY_LATE)
end

local function HookStatusIcon()
    ZO_PostHook("ZO_UpdateStatusControlIcons", function(inventorySlot, slotData)
        if not IsInAnyKit(slotData) then return end
        local statusControl = inventorySlot:GetNamedChild("StatusTexture")
        if not statusControl then return end
        statusControl:AddIcon(ICON, ICON_TINT, "Go Bag")
        statusControl:SetHidden(true)
        statusControl:Show()
    end)
end

-- ================================================================ slash commands

local function CmdAddWorn(name)
    if not name or name == "" then Say("Give the kit a name: /gobag addworn <name>") return end
    local added, seen = 0, 0
    for slotIndex = 0, GetBagSize(BAG_WORN) - 1 do
        if IsCandidate(BAG_WORN, slotIndex) then
            seen = seen + 1
            if AddToKit(name, BAG_WORN, slotIndex, true) then added = added + 1 end
        end
    end
    Say(string.format("%s: %d new item(s) added, slots recorded for all %d worn piece(s).", name, added, seen))
    RefreshLists()
end

local function CmdList(name)
    if not name or name == "" then
        local names = KitNames()
        if #names == 0 then Say("No kits.") return end
        for _, n in ipairs(names) do d(string.format("  %s (%d)", n, KitSize(GB.sv.kits[n]))) end
        return
    end
    local kit = GB.sv.kits[name]
    if not kit then Say("No kit called '" .. name .. "'.") return end
    for _, entry in pairs(kit) do d("  " .. (entry.link or "?")) end
    Say(string.format("%s: %d item(s).", name, KitSize(kit)))
end

local function CmdClear(name, confirm)
    if not name or not GB.sv.kits[name] then Say("Usage: /gobag clear <kit> confirm") return end
    if confirm ~= "confirm" then
        Say("This deletes the kit list '" .. name .. "' (items are not touched). Type /gobag clear " .. name .. " confirm")
        return
    end
    GB.sv.kits[name] = nil
    RebuildIndex()
    Say("Kit '" .. name .. "' deleted.")
    RefreshLists()
end

local function CmdHelp()
    Say("Commands:")
    d("  /gobag addworn <kit>   - add everything you're wearing to a kit")
    d("  /gobag list [kit]      - list kits, or the items in one")
    d("  /gobag deposit [kit]   - at a bank: take off + bank the kit")
    d("  /gobag withdraw [kit]  - at a bank: pull the kit out and equip it")
    d("  /gobag equip [kit]     - equip kit pieces already in your bags")
    d("  (type deposit/withdraw away from the bank; it runs when you open one)")
    d("  /gobag stop            - cancel a move, or disarm")
    d("  /gobag clear <kit>     - delete a kit list")
    d("  Keyboard UI: right-click gear > Go Bag > add to / remove from a kit")
end

local function OnSlashCommand(args)
    local cmd, a1, a2 = zo_strsplit(" ", zo_strlower(args or ""))
    if cmd == "addworn" then CmdAddWorn(a1)
    elseif cmd == "list" then CmdList(a1)
    elseif cmd == "deposit" or cmd == "withdraw" or cmd == "equip" then
        local kit = ResolveKit(a1)
        if kit then StartJob(cmd, kit) end
    elseif cmd == "stop" then
        if job then Finish("Cancelled.")
        elseif armed then armed = nil; Say("Disarmed.")
        else Say("Nothing running.") end
    elseif cmd == "clear" then CmdClear(a1, a2)
    else CmdHelp() end
end

-- ================================================================ init

local function OnAddOnLoaded(_, name)
    if name ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- Kits are per megaserver (NA/EU/PTS): banks and item IDs are separate there.
    local displayName = GetDisplayName()
    local raw = GoBagSV -- this addon's own SavedVariables table
    local old = raw and raw.Default and raw.Default[displayName] and raw.Default[displayName]["$AccountWide"]

    GB.sv = ZO_SavedVars:NewAccountWide("GoBagSV", 1, nil, defaults, GetWorldName())

    -- v0.3.0 and earlier saved under the "Default" profile; move that data
    -- to the server you first log into with this version.
    if old then
        -- copy values, never hand old SV tables to the new SV (per ESOUI guidance)
        local function CopyEntry(e) return { link = e.link, slot = e.slot } end
        if type(old.kits) == "table" and next(GB.sv.kits) == nil then
            for kitName, kit in pairs(old.kits) do
                local copy = {}
                for k, e in pairs(kit) do copy[k] = CopyEntry(e) end
                GB.sv.kits[kitName] = copy
            end
        end
        if type(old.items) == "table" and next(old.items) then
            GB.sv.items = GB.sv.items or {}
            for k, e in pairs(old.items) do GB.sv.items[k] = CopyEntry(e) end
        end
        raw.Default[displayName] = nil
        if next(raw.Default) == nil then raw.Default = nil end
    end

    -- v0.1 kept one flat list; move it into a kit called "default".
    if GB.sv.items and next(GB.sv.items) then
        GB.sv.kits.default = GB.sv.kits.default or {}
        for key, entry in pairs(GB.sv.items) do GB.sv.kits.default[key] = entry end
        GB.sv.items = {}
    end
    RebuildIndex()

    InstallSort(INVENTORY_BANK)
    InstallSort(INVENTORY_HOUSE_BANK)
    HookContextMenu()
    HookStatusIcon()

    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_OPEN_BANK, function(_, bankBag)
        openBankBag = bankBag
        if armed then
            local a = armed
            armed = nil
            if GetGameTimeMilliseconds() - a.at > ARM_TIMEOUT_MS then
                Say("Armed " .. a.mode .. " expired. Not running it.")
                return
            end
            -- short pause so the bank contents are loaded before we scan them
            zo_callLater(function() if openBankBag then StartJob(a.mode, a.kit) end end, 500)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_CLOSE_BANK, function()
        openBankBag = nil
        if job then Finish("Stopped: bank closed.") end
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)

    SLASH_COMMANDS["/gobag"] = OnSlashCommand
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
