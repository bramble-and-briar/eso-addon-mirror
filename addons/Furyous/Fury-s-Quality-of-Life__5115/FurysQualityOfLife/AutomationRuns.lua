-- Fury's Quality of Life - Open all and Fillet all, bonus containers and fish handled as they land, and their
-- buttons under the bag. See Automation.lua.

local QOL = FurysQualityOfLife
local I = QOL.autoInner
local EVENT_NAME = I.EVENT_NAME

-- Open all and Fillet all: one item at a time, waiting until the game has handled each one. Addons can
-- only use items outside combat. Stops in combat, at the free bag slots you pick, or when the button
-- is pressed again.
local RUN_NAME = EVENT_NAME .. "Run"
local STEP_MS = 250
local GIVE_UP_MS = 4000
-- After a container's loot window closes, the game quietly ignores the next use for a moment, so the
-- run stopped after the first container. Now it pauses after each item and uses an item again if it
-- hasn't opened yet.
local SETTLE_MS = 1000
local RETRY_MS = 1500

local CONTAINER_TYPES = {
    [ITEMTYPE_CONTAINER] = true,
    [ITEMTYPE_CONTAINER_CURRENCY] = true,
    [ITEMTYPE_CONTAINER_STACKABLE] = true,
}

local run   -- { kind, done, slot, count, startedAt, usedAt, readyAt, quiet, skip, skipped }

-- Bonus containers opened as they land (idea from Kyzderp's Derps by Kyzeragon, credited on the ESOUI
-- page only). By their English names, A to Z; each has its own tick (on).
QOL.BONUS_CONTAINERS = {
    { key = "bonusCrow",    name = "Crow-Touched Clockwork Coffer" },
    { key = "bonusMirri",   name = "Mirri's Hidden Treasure Bag" },
    { key = "bonusPelinal", name = "Pelinal's Boon Box" },
    { key = "bonusToxin",   name = "Toxin Satchel" },
    { key = "bonusGunny",   name = "Wet Gunny Sack" },
    { key = "bonusBounty",  name = "Zenithar's Bounty" },
    { key = "bonusParcel",  name = "Zenithar's Delightful Parcel" },
}
local BONUS_BY_NAME = {}
for _, entry in ipairs(QOL.BONUS_CONTAINERS) do BONUS_BY_NAME[zo_strlower(entry.name)] = entry.key end

local function IsBonus(slot)
    local key = BONUS_BY_NAME[zo_strlower(zo_strformat("<<1>>", GetItemName(BAG_BACKPACK, slot)))]
    return key ~= nil and QOL.SV()[key] ~= false
end

-- A runebox (or other container that grants a collectible) you already own can't be opened ("You've
-- already unlocked that collectible."). Same check as the game's item tooltip.
local function AlreadyOwned(slot)
    local collectibleId = GetItemLinkContainerCollectibleId(GetItemLink(BAG_BACKPACK, slot))
    if collectibleId == 0 then return false end
    if IsCollectibleOwnedByDefId(collectibleId) then return true end
    return GetCollectibleCategoryType(collectibleId) == COLLECTIBLE_CATEGORY_TYPE_COMBINATION_FRAGMENT
        and not CanCombinationFragmentBeUnlocked(collectibleId)
end

local function Wanted(kind, slot)
    if IsItemPlayerLocked(BAG_BACKPACK, slot) then return false end
    if run and run.skip[slot] then return false end
    local itemType = GetItemType(BAG_BACKPACK, slot)
    if kind == "fillet" then return itemType == ITEMTYPE_FISH end
    if not CONTAINER_TYPES[itemType] or AlreadyOwned(slot) then return false end
    return kind == "open" or IsBonus(slot)
end

local function CountWanted(kind)
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if Wanted(kind, slot) then n = n + GetSlotStackSize(BAG_BACKPACK, slot) end
    end
    return n
end

local function NextSlot(kind)
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if Wanted(kind, slot) then return slot end
    end
end

-- The whole "Opened 3 containers." line, singular or plural.
local DONE_TEXT = {
    open = { SI_FURYSQUALITYOFLIFE_OPENED_1_CONTAINER, SI_FURYSQUALITYOFLIFE_OPENED_N_CONTAINERS },
    bonus = { SI_FURYSQUALITYOFLIFE_OPENED_1_BONUS_CONTAINER, SI_FURYSQUALITYOFLIFE_OPENED_N_BONUS_CONTAINERS },
    fillet = { SI_FURYSQUALITYOFLIFE_FILLETED_1_FISH, SI_FURYSQUALITYOFLIFE_FILLETED_N_FISH },
}

local function DoneText(kind, n)
    local ids = DONE_TEXT[kind] or DONE_TEXT.fillet
    if n == 1 then return GetString(ids[1]) end
    return zo_strformat(GetString(ids[2]), tostring(n))
end

local function Stop(reason)
    if not run then return end
    EVENT_MANAGER:UnregisterForUpdate(RUN_NAME)
    local text = DoneText(run.kind, run.done)
    if #run.skipped > 0 then
        text = text .. " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_SKIPPED_DIDN_T_OPEN_LIST), table.concat(run.skipped, ", "))
    end
    if reason then
        text = text .. " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_STOPPED_REASON), reason)
    end
    -- Auto fillet stays quiet unless something stopped it. That line follows the chat levels
    -- (important); Open all and Fillet all are answers to a click and always show.
    if run.kind == "bonus" then
        -- Bonus containers say what they opened as a normal line, a stop as important
        if reason then
            QOL.Msg(text, "bonus", "imp")
        elseif run.done > 0 then
            QOL.Msg(text, "bonus", "minor")
        end
    elseif not run.quiet then
        QOL.Msg(text)
    elseif reason then
        QOL.Msg(text, "fillet", "imp")
    end
    if run.kind ~= "fillet" and run.done > 0 then QOL.BindAfterOpenAll() end
    run = nil
    QOL.RefreshOpenAllButtons()
    QOL.RefreshAutoFillet()
    QOL.RefreshAutoBonus()
end

local function KeyOf(slot)
    local id = GetItemUniqueId(BAG_BACKPACK, slot)   -- nil for an empty slot
    return id and Id64ToString(id)
end

-- Where the item we used is now and how many are left (nil, 0 when it is gone).
local function FindUsed()
    if KeyOf(run.slot) == run.key then return run.slot, GetSlotStackSize(BAG_BACKPACK, run.slot) end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if KeyOf(slot) == run.key then return slot, GetSlotStackSize(BAG_BACKPACK, slot) end
    end
    return nil, 0
end

local function Step()
    if not run then return end
    -- waiting for the item we used
    if run.slot then
        local waited = GetGameTimeMilliseconds() - run.startedAt
        -- Filleting a fish opens no loot window, so a loot window that is open during a fillet run is
        -- one you opened yourself and is left alone. In the other runs stolen items are never taken
        -- for you (LootAll(true) leaves them).
        if run.kind ~= "fillet" and IsLooting() then
            if waited > GIVE_UP_MS then
                EndLooting()
                Stop(GetString(SI_FURYSQUALITYOFLIFE_COULDN_T_TAKE_EVERYTHING_FROM_THE))
                return
            end
            LootAll(true)
            return
        end
        local at, left = FindUsed()
        if left < run.count or at ~= run.slot or IsItemPlayerLocked(BAG_BACKPACK, at) then
            -- opened, or you moved or locked it: only what is really gone counts
            run.done = run.done + zo_max(run.count - left, 0)
            run.slot = nil
            run.readyAt = GetGameTimeMilliseconds() + SETTLE_MS   -- let the game catch up
        elseif waited > GIVE_UP_MS then
            -- Skip it and go on with the rest (it used to stop the whole run)
            run.skip[run.slot] = true
            table.insert(run.skipped, zo_strformat("<<1>>", GetItemName(BAG_BACKPACK, run.slot)))
            run.slot = nil
            run.readyAt = GetGameTimeMilliseconds() + SETTLE_MS
        elseif GetGameTimeMilliseconds() - run.usedAt > RETRY_MS then
            run.usedAt = GetGameTimeMilliseconds()
            CallSecureProtected("UseItem", BAG_BACKPACK, run.slot)   -- the game ignored it: once more
        end
        return
    end
    if run.readyAt and GetGameTimeMilliseconds() < run.readyAt then return end
    if IsUnitInCombat("player") or IsUnitDead("player") then
        Stop(GetString(SI_FURYSQUALITYOFLIFE_YOU_ARE_IN_COMBAT))
        return
    end
    if GetNumBagFreeSlots(BAG_BACKPACK) <= QOL.SV().openAllSlots then
        Stop(GetString(SI_FURYSQUALITYOFLIFE_YOUR_BAG_IS_NEARLY_FULL))
        return
    end
    local slot = NextSlot(run.kind)
    if not slot then Stop() return end
    run.slot, run.count, run.startedAt = slot, GetSlotStackSize(BAG_BACKPACK, slot), GetGameTimeMilliseconds()
    run.usedAt, run.key = run.startedAt, KeyOf(slot)
    if not CallSecureProtected("UseItem", BAG_BACKPACK, slot) then
        Stop(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_DIDN_T_LET_ME), GetItemName(BAG_BACKPACK, slot)))
    end
end

local function Start(kind, quiet)
    if run then
        local same = run.kind == kind
        Stop(GetString(SI_FURYSQUALITYOFLIFE_YOU_PRESSED_THE_BUTTON_AGAIN))
        if same then return end
    end
    if IsUnitInCombat("player") then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NOT_IN_COMBAT_ADDONS_CAN_ONLY))
        return
    end
    if CountWanted(kind) == 0 then
        QOL.Msg(kind == "open" and (GetString(SI_FURYSQUALITYOFLIFE_NO_CONTAINERS_IN_YOUR_BAG))
            or GetString(SI_FURYSQUALITYOFLIFE_NO_FISH_IN_YOUR_BAG))
        return
    end
    run = { kind = kind, done = 0, quiet = quiet, skip = {}, skipped = {} }
    QOL.RefreshOpenAllButtons()
    EVENT_MANAGER:RegisterForUpdate(RUN_NAME, STEP_MS, Step)
    Step()
end

function QOL.OpenAll() Start("open") end
function QOL.FilletAll() Start("fillet") end

-- Auto fillet: a fish landing in the bag is filleted, no button needed. It waits until you stop
-- fishing (or anything else you are interacting with) and are out of combat, then fillets every fish
-- in the bag quietly. Registered only while the switch is on.
local AUTO_NAME = EVENT_NAME .. "AutoFillet"
local AUTO_WAIT_MS = 1000

local function TryAutoFillet()
    if run then return end   -- a run is going; the next check comes after it
    if IsUnitInCombat("player") or IsUnitDead("player") or GetInteractionType() ~= INTERACTION_NONE then
        return
    end
    EVENT_MANAGER:UnregisterForUpdate(AUTO_NAME)
    if GetNumBagFreeSlots(BAG_BACKPACK) <= QOL.SV().openAllSlots then return end
    if CountWanted("fillet") > 0 then Start("fillet", true) end
end

local function OnNewFish(_, bagId, slot, isNewItem, _, _, stackCountChange)
    if stackCountChange <= 0 or GetItemType(bagId, slot) ~= ITEMTYPE_FISH then return end
    EVENT_MANAGER:UnregisterForUpdate(AUTO_NAME)
    EVENT_MANAGER:RegisterForUpdate(AUTO_NAME, AUTO_WAIT_MS, TryAutoFillet)
end

function QOL.RefreshAutoFillet()
    if QOL.SV().autoFillet then
        EVENT_MANAGER:RegisterForEvent(AUTO_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnNewFish)
        EVENT_MANAGER:AddFilterForEvent(AUTO_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    else
        EVENT_MANAGER:UnregisterForEvent(AUTO_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForUpdate(AUTO_NAME)
    end
end

-- Bonus containers: one of the ticked containers landing in the bag is opened a second later, once you
-- are out of combat and not talking to anyone or using a station, and only while the bag has more free
-- slots than "Stop when free bag slots drop to".
local BONUS_NAME = EVENT_NAME .. "AutoBonus"
local bonusToldFull = false

local function TryAutoBonus()
    if run then return end   -- a run is going; the next check comes after it
    if IsUnitInCombat("player") or IsUnitDead("player") or GetInteractionType() ~= INTERACTION_NONE then
        return
    end
    EVENT_MANAGER:UnregisterForUpdate(BONUS_NAME)
    if CountWanted("bonus") == 0 then return end
    if GetNumBagFreeSlots(BAG_BACKPACK) <= QOL.SV().openAllSlots then
        if not bonusToldFull then
            bonusToldFull = true
            QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_BONUS_CONTAINERS_WAIT_YOUR_BAG_IS), "bonus", "imp")
        end
        return
    end
    bonusToldFull = false
    Start("bonus", true)
end

local function OnNewBonus(_, bagId, slot, _, _, _, stackCountChange)
    if stackCountChange <= 0 or not CONTAINER_TYPES[GetItemType(bagId, slot)] or not IsBonus(slot) then
        return
    end
    EVENT_MANAGER:UnregisterForUpdate(BONUS_NAME)
    EVENT_MANAGER:RegisterForUpdate(BONUS_NAME, AUTO_WAIT_MS, TryAutoBonus)
end

function QOL.RefreshAutoBonus()
    if QOL.SV().bonusOpen then
        EVENT_MANAGER:RegisterForEvent(BONUS_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnNewBonus)
        EVENT_MANAGER:AddFilterForEvent(BONUS_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    else
        EVENT_MANAGER:UnregisterForEvent(BONUS_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForUpdate(BONUS_NAME)
    end
end

-- "Open them now" (settings) and the bag check when the switch turns on
function QOL.OpenBonusNow()
    if CountWanted("bonus") == 0 then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_BONUS_CONTAINERS_IN_YOUR_BAG))
        return
    end
    Start("bonus")
end

-- Open all, Fillet all and Destroy event writs sit in the game's key bar while the bag is open, each
-- only while it has something to do. A click runs it; a key is the player's to set in Controls.
local barGroup, barWatched, barShown, barHooked
local INVENTORY_SCENE_NAME = "inventory"

local function RunText(kind, textId)
    if run and run.kind == kind then return GetString(SI_LIBFURY_W_STOP) end
    return zo_strformat(GetString(textId), tostring(CountWanted(kind)))
end

local function RunWanted(kind)
    return (run and run.kind == kind) or CountWanted(kind) > 0
end

local function BarEntry(action, switch, name, callback, wanted)
    return {
        keybind = "FURYSQUALITYOFLIFE_" .. action,
        furyPlainWithoutKey = true,
        name = name,
        callback = callback,
        visible = function() return QOL.SV()[switch] == true and wanted() end,
    }
end

local function BuildBar()
    barGroup = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        BarEntry("OPEN_ALL", "openAll", function() return RunText("open", SI_FURYSQUALITYOFLIFE_OPEN_ALL_N) end,
            QOL.OpenAll, function() return RunWanted("open") end),
        BarEntry("FILLET_ALL", "filletButton", function() return RunText("fillet", SI_FURYSQUALITYOFLIFE_FILLET_ALL_N) end,
            QOL.FilletAll, function() return RunWanted("fillet") end),
        BarEntry("DESTROY_WRITS", "destroyWrits",
            function() return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_N), tostring(QOL.CountEventWrits())) end,
            function() QOL.AskDestroyEventWrits() end, function() return QOL.CountEventWrits() > 0 end),
    }
end

-- An entry of ours that has no key shows its words alone, not the game's "Not Bound".
local function PlainWithoutKey(_, button)
    local entry = button.keybindButtonDescriptor
    if not entry or not entry.furyPlainWithoutKey then return end
    local key = GetHighestPriorityActionBindingInfoFromName(entry.keybind, IsInGamepadPreferredMode())
    if key ~= KEY_INVALID then return end
    button.keyLabel:SetText("")
end

local function ShowBar(show)
    if show == barShown then
        if show then KEYBIND_STRIP:UpdateKeybindButtonGroup(barGroup) end
        return
    end
    barShown = show
    if show then
        KEYBIND_STRIP:AddKeybindButtonGroup(barGroup)
    else
        KEYBIND_STRIP:RemoveKeybindButtonGroup(barGroup)
    end
end

local function OnBagScene(_, newState)
    if newState == SCENE_SHOWN then
        ShowBar(true)
    elseif newState == SCENE_HIDING then
        ShowBar(false)
    end
end

-- The counts in the key bar follow the bag only while the inventory screen is open.
local function OnBagChanged()
    if barShown then ShowBar(true) end
end

local function WatchBag(scene, watch)
    if watch == (barWatched == true) then return end
    barWatched = watch
    if watch then
        scene:RegisterCallback("StateChange", OnBagScene)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBagChanged)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    else
        scene:UnregisterCallback("StateChange", OnBagScene)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
end

function QOL.RefreshOpenAllButtons()
    local sv = QOL.SV()
    local on = sv.openAll or sv.filletButton or sv.destroyWrits
    if not barGroup then
        if not on then return end
        BuildBar()
    end
    if on and not barHooked then
        barHooked = true
        SecurePostHook(KEYBIND_STRIP, "SetUpButton", PlainWithoutKey)
    end
    local scene = SCENE_MANAGER:GetScene(INVENTORY_SCENE_NAME)
    WatchBag(scene, on == true)
    ShowBar(on == true and scene:IsShowing())
end
