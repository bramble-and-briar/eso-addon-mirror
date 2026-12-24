-- Fury's Quality of Life - fewer pop-ups and small chores (1.0.52)
-- Ideas from Bandits User Interface (secretrob and Hoft), "Automation". Our code is written from
-- scratch; none of theirs is used. Ten features, each with its own switch, all off to begin with:
--   Delete mail notification       delete an empty mail without "Delete this mail?"
--   Leave group notification        leave a group without "Leave group?" (still asks in instances, its own switch)
--   Large group notification        invite a fifth player without the warning; hide the large/small group chat line
--   Travel to group leader          no "Travel to group leader?" prompt when you join a group
--   Friends notification            no "has logged on/off" chat lines for friends
--   Wayshrine confirmation          travel at once from a wayshrine (from the map too, its own switch)
--   Locked item confirmation        CONFIRM typed in for you when you improve, retrait or enchant a locked item
--   Looting while sneaking          the game's Auto Loot Stolen is on only while you are hidden
--   Close books                     books, notes and letters you find in the world close at once
--   Close motif books               the book page of a crafting motif you learn closes at once
--   Open all and Fillet all         two buttons on the inventory screen; Auto fillet (1.0.53)
--   Destroy event writs             a third button there (2026.12.18.08)
--
-- Off means off: nothing is hooked or registered until a switch is first turned on. The game's
-- dialog functions can't be unhooked again, so the one shared hook only looks the dialog's name up
-- in a small table and lets everything else through.

local QOL = FurysQualityOfLife
local EVENT_NAME = QOL.name .. "Automation"

------------------------------------------------------------------------------
-- Pop-ups skipped: one shared secure post-hook on the game's dialog function, made the first time any of
-- these switches is turned on. Each entry answers true when it handled the dialog itself.
------------------------------------------------------------------------------
local LOCKED_DIALOGS = {
    CONFIRM_IMPROVE_LOCKED_ITEM = true,
    CONFIRM_RETRAIT_LOCKED_ITEM = true,
    CONFIRM_ENCHANT_LOCKED_ITEM = true,
}

-- Leaving inside a dungeon, trial or battleground throws you out of it: the same test the game's
-- own "Leave group?" text uses.
local function InInstance()
    return IsActiveWorldBattleground() or IsActiveWorldGroupOwnable()
end

-- 2026.12.15 (ESOUI checker): named local functions, then a table of one-line fields (the
-- checker reads multi-line `DIALOG_NAME = function(` fields as globals).
local function SkipDeleteMail(data)
    if not QOL.SV().mailNoAsk or not (data and data.confirmationCallback) then return false end
    data.confirmationCallback(data.mailId)
    return true
end

local function SkipGroupLeave()
    local sv = QOL.SV()
    if not sv.leaveNoAsk then return false end
    if sv.leaveAskInstance and InInstance() then return false end
    GroupLeave()
    return true
end

local function SkipLargeGroupInvite(data)
    if not QOL.SV().largeNoAsk or type(data) ~= "string" then return false end
    GroupInviteByName(data)
    ZO_Alert(ALERT, nil, zo_strformat(GetString("SI_GROUPINVITERESPONSE", GROUP_INVITE_RESPONSE_INVITED), ZO_FormatUserFacingDisplayName(data)))
    return true
end

local function SkipFastTravel(data)
    if not QOL.SV().wayshrineNoAsk or not (data and data.nodeIndex) then return false end
    PlaySound(SOUNDS.MAP_WAYSHRINE_TELEPORT)
    FastTravelToNode(data.nodeIndex)
    SCENE_MANAGER:ShowBaseScene()
    return true
end

-- From the map away from a wayshrine: only when it costs plain gold you have (no cooldown);
-- otherwise the game's own box shows and explains.
local function SkipRecall(data)
    local sv = QOL.SV()
    if not (sv.wayshrineNoAsk and sv.wayshrineRecall) or not (data and data.nodeIndex) then return false end
    if GetRecallCooldown() ~= 0 then return false end
    local cost = GetRecallCost(data.nodeIndex)
    if cost > GetCurrencyAmount(GetRecallCurrency(data.nodeIndex), CURRENCY_LOCATION_CHARACTER) then return false end
    FastTravelToNode(data.nodeIndex)
    SCENE_MANAGER:ShowBaseScene()
    return true
end

local SKIP = {
    DELETE_MAIL = SkipDeleteMail,
    FAST_TRAVEL_CONFIRM = SkipFastTravel,
    GROUP_LEAVE_DIALOG = SkipGroupLeave,
    LARGE_GROUP_INVITE_WARNING = SkipLargeGroupInvite,
    RECALL_CONFIRM = SkipRecall,
}

-- Locked items: after the game shows its "type CONFIRM" box, the word is typed in. You still
-- press Accept. Keyboard interface only (the gamepad boxes are built another way).
local function FillConfirm(name)
    if not (QOL.SV().lockedConfirm and LOCKED_DIALOGS[name]) then return end
    local dialog = ZO_Dialogs_FindDialog(name)
    local edit = dialog and dialog:GetNamedChild("EditBox")
    if edit and not edit:IsHidden() then
        edit:SetText(GetString(SI_PERFORM_ACTION_CONFIRMATION))
    end
end

-- 2026.12.19.25: a SECURE post-hook. The old ZO_PreHook/ZO_PostHook replaced the game's
-- ZO_Dialogs_ShowDialog with addon code, so every game dialog ran "untrusted" and protected
-- calls inside them failed (house preview: "private function 'OpenMarket'"). Now the game's
-- function stays its own: after a box we skip has opened, we do the action and close it again
-- in the same frame (no choice callback), so it is never drawn.
local function OnDialogShown(name, data)
    if LOCKED_DIALOGS[name] then
        FillConfirm(name)
        return
    end
    local skip = SKIP[name]
    if skip and ZO_Dialogs_FindDialog(name) and skip(data) == true then
        ZO_Dialogs_ReleaseDialog(name, true)
    end
end

local dialogHooked = false
local function HookDialogs()
    if dialogHooked then return end
    dialogHooked = true
    SecurePostHook(_G, "ZO_Dialogs_ShowDialog", OnDialogShown)
end

------------------------------------------------------------------------------
-- Chat lines hidden. 1.0.55: the line is stopped where the game hands an event to whatever chat
-- formatter is registered, not by wrapping the game's own formatter. Chat addons such as pChat
-- put in their own formatter after login (they replaced our wrap, so the lines came back), and
-- this way it works whoever formats the line. One pre-hook, made the first time a switch is on;
-- with the switch off it lets everything through.
------------------------------------------------------------------------------
local hiders, chatHooked = {}, false
local function WrapChatLine(eventCode, hide)
    hiders[eventCode] = hide
    if chatHooked then return end
    chatHooked = true
    ZO_PreHook(CHAT_ROUTER, "FormatAndAddChatMessage", function(_, eventKey, ...)
        local hider = hiders[eventKey]
        return hider ~= nil and hider(...) == true
    end)
end

------------------------------------------------------------------------------
-- No "Travel to group leader?" prompt: the game adds it to its queue of player prompts; it is
-- taken out again right after. Group finder groups use the game's own jump and never get it.
------------------------------------------------------------------------------
local leaderHooked = false
local function HookLeaderPrompt()
    if leaderHooked then return end
    leaderHooked = true
    ZO_PostHook(PLAYER_TO_PLAYER, "AddPromptToIncomingQueue", function(self, interactType)
        if interactType == ZO_INTERACT_TYPE.TRAVEL_TO_LEADER and QOL.SV().leaderNoPrompt then
            self:RemoveFromIncomingQueue(ZO_INTERACT_TYPE.TRAVEL_TO_LEADER)
        end
    end)
end

------------------------------------------------------------------------------
-- Close books: a book you open in the world closes at once (the game counts it as read when it
-- opens). Open the same book again within 10 seconds and it stays open. Books read from the
-- Lore Library or the inventory are left alone.
------------------------------------------------------------------------------
local READ_AGAIN_MS = 10000
local lastBookId, lastBookAt = nil, 0

local function OnShowBook(_, _, _, _, _, bookId)
    local now = GetGameTimeMilliseconds()
    if bookId == lastBookId and now - lastBookAt <= READ_AGAIN_MS then
        lastBookId = nil
        return
    end
    lastBookId, lastBookAt = bookId, now
    -- the game's book window is shown by its own handler for the same event: close it right after
    zo_callLater(function()
        if SCENE_MANAGER:IsShowing("loreReaderDefault") then
            SCENE_MANAGER:Hide("loreReaderDefault")
        elseif SCENE_MANAGER:IsShowing("gamepad_loreReaderDefault") then
            SCENE_MANAGER:Hide("gamepad_loreReaderDefault")
        end
    end, 50)
end

------------------------------------------------------------------------------
-- Close motif books (2026.12.12.32): learning a crafting motif from the bag opens its book page.
-- The game also sends EVENT_STYLE_LEARNED for it. A book that opens within 2 seconds of that (in
-- either order) is closed the way the game's own Exit key does it, back to the bag. Every other
-- book from the bag stays open. Goes by the event, not the title, so any language works.
------------------------------------------------------------------------------
local MOTIF_WINDOW_MS = 2000
local motifLearnedAt, motifBookAt = nil, nil
local READER_SCENES = {
    loreReaderDefault = true, gamepad_loreReaderDefault = true,
    loreReaderCustomKeyboard = true, loreReaderCustomGamepad = true,
}

local function CloseMotifBook()
    motifLearnedAt, motifBookAt = nil, nil
    zo_callLater(function()
        local scene = SCENE_MANAGER:GetCurrentScene()
        if scene and READER_SCENES[scene:GetName()] then
            SCENE_MANAGER:HideCurrentScene()
        end
    end, 50)
end

local function OnMotifStyleLearned()
    local now = GetGameTimeMilliseconds()
    if motifBookAt and now - motifBookAt <= MOTIF_WINDOW_MS then
        CloseMotifBook()
    else
        motifLearnedAt = now
    end
end

local function OnMotifBook()
    local now = GetGameTimeMilliseconds()
    if motifLearnedAt and now - motifLearnedAt <= MOTIF_WINDOW_MS then
        CloseMotifBook()
    else
        motifBookAt = now
    end
end

------------------------------------------------------------------------------
-- Looting while sneaking (1.0.57, the way Bandits does it, at Albert's ask): the game's own
-- "Auto Loot Stolen" setting is turned on while you are hidden (crouched with the eye closed, or
-- invisible) and off again the moment you are not. Unlike Bandits it is also put back to off when
-- the switch is turned off, at every load (fixing one left on by any addon) and at logout, so it
-- can't stay stuck on. With the switch on, the game setting is ours: on only while hidden.
------------------------------------------------------------------------------
local HIDDEN = {
    [STEALTH_STATE_HIDDEN] = true,
    [STEALTH_STATE_HIDDEN_ALMOST_DETECTED] = true,
    [STEALTH_STATE_STEALTH] = true,               -- invisible (skills, potions)
    [STEALTH_STATE_STEALTH_ALMOST_DETECTED] = true,
}

local stolenOn = nil   -- what we last told the game: true, false, or nil (not yet)
local function SetStolenLoot(on)
    if stolenOn == on then return end
    stolenOn = on
    SetSetting(SETTING_TYPE_LOOT, LOOT_SETTING_AUTO_LOOT_STOLEN, on and "1" or "0")
end

local function OnStealthState(_, _, state)
    SetStolenLoot(HIDDEN[state] == true)
end

local function OnDeactivated()
    SetStolenLoot(false)   -- logout, reload or a loading screen: never leave it on
end

local function OnActivated()
    SetStolenLoot(HIDDEN[GetUnitStealthState("player")] == true)
end

------------------------------------------------------------------------------
-- Open all and Fillet all: one item at a time, waiting until the game has handled each one.
-- Addons can only use items outside combat. Stops in combat, at the free bag slots you pick, or
-- when the button is pressed again. 2026.12.17.03: an item that doesn't open is skipped (named in
-- the last line) instead of stopping the run, and a runebox whose collectible you already own is
-- left alone, like the game's tooltip "Already in your collection".
------------------------------------------------------------------------------
local RUN_NAME = EVENT_NAME .. "Run"
local STEP_MS = 250
local GIVE_UP_MS = 4000
-- 2026.12.08.04: after a container's loot window closes, the game quietly ignores the next use
-- for a moment, so the run stopped after the first container. Now it pauses after each item and
-- uses an item again if it hasn't opened yet.
local SETTLE_MS = 1000
local RETRY_MS = 1500

local CONTAINER_TYPES = {
    [ITEMTYPE_CONTAINER] = true,
    [ITEMTYPE_CONTAINER_CURRENCY] = true,
    [ITEMTYPE_CONTAINER_STACKABLE] = true,
}

local run   -- { kind, done, slot, count, startedAt, usedAt, readyAt, quiet, skip, skipped }

-- 2026.12.14.10: bonus containers opened as they land (idea from Kyzderp's Derps by Kyzeragon,
-- credited on the ESOUI page only). By their English names, A to Z; each has its own tick (on).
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

-- 2026.12.17.03: a runebox (or other container that grants a collectible) you already own can't
-- be opened ("You've already unlocked that collectible."). Same check as the game's item tooltip.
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
    if #run.skipped > 0 then text = text .. " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_SKIPPED_DIDN_T_OPEN_LIST), table.concat(run.skipped, ", ")) end
    if reason then text = text .. " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_STOPPED_REASON), reason) end
    -- Auto fillet stays quiet unless something stopped it. 2026.12.13.19: that line follows the chat
    -- levels (important); Open all and Fillet all are answers to a click and always show.
    if run.kind == "bonus" then
        -- 2026.12.14.10: bonus containers say what they opened as a normal line, a stop as important
        if reason then QOL.Msg(text, "bonus", "imp") elseif run.done > 0 then QOL.Msg(text, "bonus", "minor") end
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

local function Step()
    if not run then return end
    -- waiting for the item we used
    if run.slot then
        local waited = GetGameTimeMilliseconds() - run.startedAt
        -- 2026.12.23.06 (full review A6): filleting a fish opens no loot window, so a loot window
        -- that is open during a fillet run is one you opened yourself and is left alone. In the
        -- other runs stolen items are never taken for you (LootAll(true) leaves them).
        if run.kind ~= "fillet" and IsLooting() then
            if waited > GIVE_UP_MS then
                EndLooting()
                Stop(GetString(SI_FURYSQUALITYOFLIFE_COULDN_T_TAKE_EVERYTHING_FROM_THE))
                return
            end
            LootAll(true)
            return
        end
        local left = 0   -- 2026.12.17.07: plain if (checker)
        if Wanted(run.kind, run.slot) then left = GetSlotStackSize(BAG_BACKPACK, run.slot) end
        if left < run.count then
            run.done = run.done + run.count - left
            run.slot = nil
            run.readyAt = GetGameTimeMilliseconds() + SETTLE_MS   -- let the game catch up
        elseif waited > GIVE_UP_MS then
            -- 2026.12.17.03: skip it and go on with the rest (it used to stop the whole run)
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
    if IsUnitInCombat("player") or IsUnitDead("player") then Stop(GetString(SI_FURYSQUALITYOFLIFE_YOU_ARE_IN_COMBAT)) return end
    if GetNumBagFreeSlots(BAG_BACKPACK) <= QOL.SV().openAllSlots then Stop(GetString(SI_FURYSQUALITYOFLIFE_YOUR_BAG_IS_NEARLY_FULL)) return end
    local slot = NextSlot(run.kind)
    if not slot then Stop() return end
    run.slot, run.count, run.startedAt = slot, GetSlotStackSize(BAG_BACKPACK, slot), GetGameTimeMilliseconds()
    run.usedAt = run.startedAt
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
    if IsUnitInCombat("player") then QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NOT_IN_COMBAT_ADDONS_CAN_ONLY)) return end
    if CountWanted(kind) == 0 then
        QOL.Msg(kind == "open" and (GetString(SI_FURYSQUALITYOFLIFE_NO_CONTAINERS_IN_YOUR_BAG)) or GetString(SI_FURYSQUALITYOFLIFE_NO_FISH_IN_YOUR_BAG))
        return
    end
    run = { kind = kind, done = 0, quiet = quiet, skip = {}, skipped = {} }
    QOL.RefreshOpenAllButtons()
    EVENT_MANAGER:RegisterForUpdate(RUN_NAME, STEP_MS, Step)
    Step()
end

function QOL.OpenAll() Start("open") end
function QOL.FilletAll() Start("fillet") end

------------------------------------------------------------------------------
-- Auto fillet (1.0.53): a fish landing in the bag is filleted, no button needed. It waits until
-- you stop fishing (or anything else you are interacting with) and are out of combat, then fillets
-- every fish in the bag quietly. Registered only while the switch is on.
------------------------------------------------------------------------------
local AUTO_NAME = EVENT_NAME .. "AutoFillet"
local AUTO_WAIT_MS = 1000

local function TryAutoFillet()
    if run then return end   -- a run is going; the next check comes after it
    if IsUnitInCombat("player") or IsUnitDead("player") or GetInteractionType() ~= INTERACTION_NONE then return end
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

------------------------------------------------------------------------------
-- Bonus containers (2026.12.14.10): one of the ticked containers landing in the bag is opened a
-- second later, once you are out of combat and not talking to anyone or using a station, and only
-- while the bag has more free slots than "Stop when free bag slots drop to". Registered only while
-- the switch is on.
------------------------------------------------------------------------------
local BONUS_NAME = EVENT_NAME .. "AutoBonus"
local bonusToldFull = false

local function TryAutoBonus()
    if run then return end   -- a run is going; the next check comes after it
    if IsUnitInCombat("player") or IsUnitDead("player") or GetInteractionType() ~= INTERACTION_NONE then return end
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
    if stackCountChange <= 0 or not CONTAINER_TYPES[GetItemType(bagId, slot)] or not IsBonus(slot) then return end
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
    if CountWanted("bonus") == 0 then QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_BONUS_CONTAINERS_IN_YOUR_BAG)) return end
    Start("bonus")
end

------------------------------------------------------------------------------
-- Destroy event writs (2026.12.18.08, Albert's ask): one press destroys every holiday charity writ
-- in your bag (Deep Winter, Imperial, New Life, Witches Festival). Known by item id (the ids as
-- WritWorthy lists them, credited on the ESOUI page only); a master writ whose English name says
-- "Charity Writ" counts too, for new ones. Locked items are left alone. Bag only, never the bank.
------------------------------------------------------------------------------
local EVENT_WRIT_IDS = {
    [145531] = true, [145545] = true, [145569] = true, [145570] = true, [145572] = true, [145574] = true,   -- New Life
    [153482] = true, [153510] = true, [153748] = true, [153749] = true,                                    -- Witches Festival
    [156731] = true, [156732] = true, [156733] = true, [156735] = true, [156736] = true,                   -- Deep Winter
    [167169] = true, [167170] = true, [167171] = true, [167172] = true,                                    -- Imperial
}
local DESTROY_NAME = EVENT_NAME .. "DestroyWrits"
local DESTROY_STEP_MS = 150
local destroying   -- { done, tried }

local function IsEventWrit(slot)
    if IsItemPlayerLocked(BAG_BACKPACK, slot) then return false end
    if EVENT_WRIT_IDS[GetItemId(BAG_BACKPACK, slot)] then return true end
    if GetItemType(BAG_BACKPACK, slot) ~= ITEMTYPE_MASTER_WRIT then return false end
    return zo_strlower(GetItemName(BAG_BACKPACK, slot)):find("charity writ", 1, true) ~= nil
end

local function CountEventWrits()
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsEventWrit(slot) then n = n + GetSlotStackSize(BAG_BACKPACK, slot) end
    end
    return n
end

-- A whole sentence for one writ or for several.
local function WritText(n, oneId, manyId)
    if n == 1 then return GetString(oneId) end
    return zo_strformat(GetString(manyId), tostring(n))
end

local function DestroyDone()
    local done = destroying.done
    destroying = nil
    -- a moment for the server to answer, then say what went and anything that stayed
    zo_callLater(function()
        local left = CountEventWrits()
        local text = WritText(done, SI_FURYSQUALITYOFLIFE_DESTROYED_1_EVENT_WRIT, SI_FURYSQUALITYOFLIFE_DESTROYED_N_EVENT_WRITS)
        if left > 0 then text = text .. " " .. WritText(left, SI_FURYSQUALITYOFLIFE_STILL_IN_YOUR_BAG_1_EVENT_WRIT, SI_FURYSQUALITYOFLIFE_STILL_IN_YOUR_BAG_N_EVENT_WRITS) end
        QOL.Msg(text)
        QOL.RefreshOpenAllButtons()
    end, 1000)
end

local function DestroyStep()
    if not destroying then return end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if not destroying.tried[slot] and IsEventWrit(slot) then
            destroying.tried[slot] = true
            destroying.done = destroying.done + GetSlotStackSize(BAG_BACKPACK, slot)
            DestroyItem(BAG_BACKPACK, slot)
            return
        end
    end
    EVENT_MANAGER:UnregisterForUpdate(DESTROY_NAME)
    DestroyDone()
end

function QOL.DestroyEventWrits()
    if destroying then return end
    if CountEventWrits() == 0 then QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_EVENT_WRITS_IN_YOUR_BAG)) return end
    destroying = { done = 0, tried = {} }
    EVENT_MANAGER:RegisterForUpdate(DESTROY_NAME, DESTROY_STEP_MS, DestroyStep)
    DestroyStep()
end

-- The buttons on the inventory screen, on a small window of their own like the lock buttons,
-- under them so both pairs fit. 2026.12.18.08: Destroy event writs is the third; they stack in
-- order, the ones switched off leave no gap.
local holder, fragment, openButton, filletButton, writButton
local BUTTON_WIDTH = 200   -- 2026.12.18.08: 172 -> 200 so "Destroy event writs (99)" fits
local INVENTORY_SCENE_NAME = "inventory"

local function MakeButton(name, onClick, tip)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, holder, "ZO_DefaultButton")
    button:SetDimensions(BUTTON_WIDTH, 28)
    button:SetHandler("OnClicked", onClick)
    QOL.Theme.SkinButton(button)
    QOL.Theme.Tip(button, tip)
    return button
end

local function ButtonText(kind)
    if run and run.kind == kind then return GetString(SI_LIBFURY_W_STOP) end
    local n = CountWanted(kind)
    if kind == "open" then return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_OPEN_ALL_N), tostring(n)) end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_FILLET_ALL_N), tostring(n))
end

local function WritButtonText()
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_N), tostring(CountEventWrits()))
end

local function Build()
    holder = WINDOW_MANAGER:CreateTopLevelWindow("FurysQualityOfLife_OpenAllButtons")
    holder:SetDimensions(BUTTON_WIDTH, 96)
    holder:SetAnchor(TOPLEFT, ZO_CharacterEquipmentSlotsBackupMain, BOTTOMLEFT, 0, 84)
    holder:SetHidden(true)
    openButton = MakeButton("FurysQualityOfLife_OpenAll", QOL.OpenAll,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_OPENS))
    openButton:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, 0)
    filletButton = MakeButton("FurysQualityOfLife_FilletAll", QOL.FilletAll,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_FILLETS))
    filletButton:SetAnchor(TOPLEFT, openButton, BOTTOMLEFT, 0, 6)
    writButton = MakeButton("FurysQualityOfLife_DestroyWrits", QOL.DestroyEventWrits,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_DESTROYS))
    fragment = ZO_SimpleSceneFragment:New(holder)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then QOL.RefreshOpenAllButtons() end
    end)
end

-- The counts on the buttons follow the bag only while the inventory screen is open.
local function OnBagChanged()
    if holder and not holder:IsHidden() then
        openButton:SetText(ButtonText("open"))
        filletButton:SetText(ButtonText("fillet"))
        writButton:SetText(WritButtonText())
    end
end

function QOL.RefreshOpenAllButtons()
    local sv = QOL.SV()
    local openOn, filletOn, writOn = sv.openAll, sv.filletButton, sv.destroyWrits   -- a switch each
    local on = openOn or filletOn or writOn
    if not holder then
        if not on then return end
        Build()
    end
    local scene = SCENE_MANAGER:GetScene(INVENTORY_SCENE_NAME)
    if on then
        if not fragment.furyAdded then
            scene:AddFragment(fragment)
            fragment.furyAdded = true
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnBagChanged)
            EVENT_MANAGER:AddFilterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        end
        openButton:SetText(ButtonText("open"))
        filletButton:SetText(ButtonText("fillet"))
        writButton:SetText(WritButtonText())
        -- 2026.12.22.02: right under the weapons when the Lock and Unlock buttons are off (it left their room empty)
        holder:ClearAnchors()
        holder:SetAnchor(TOPLEFT, ZO_CharacterEquipmentSlotsBackupMain, BOTTOMLEFT, 0, sv.lockButtons and 84 or 14)
        -- stack the switched-on buttons from the top, no gaps
        local above
        for _, pair in ipairs({ { openButton, openOn }, { filletButton, filletOn }, { writButton, writOn } }) do
            local button, shown = pair[1], pair[2]
            button:SetHidden(not shown)
            button:ClearAnchors()
            if shown then
                if above then
                    button:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, 6)
                else
                    button:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, 0)
                end
                above = button
            end
        end
    elseif fragment.furyAdded then
        scene:RemoveFragment(fragment)
        fragment.furyAdded = false
        holder:SetHidden(true)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Bag", EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
end

------------------------------------------------------------------------------
-- Leave group key: shows the game's own "Leave group?" box, which the switch above may skip.
------------------------------------------------------------------------------
function QOL.LeaveGroupKey()
    if not IsUnitGrouped("player") then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_YOU_ARE_NOT_IN_A_GROUP))
        return
    end
    ZO_Dialogs_ShowPlatformDialog("GROUP_LEAVE_DIALOG")
end

------------------------------------------------------------------------------
-- Turning things on and off. Each Refresh does nothing until its switch is first turned on.
------------------------------------------------------------------------------
function QOL.RefreshPopups()
    local sv = QOL.SV()
    if sv.mailNoAsk or sv.leaveNoAsk or sv.largeNoAsk or sv.wayshrineNoAsk or sv.lockedConfirm then
        HookDialogs()
    end
end

function QOL.RefreshChatLines()
    local sv = QOL.SV()
    if sv.largeHideLine then
        WrapChatLine(EVENT_GROUP_TYPE_CHANGED, function() return QOL.SV().largeHideLine end)
    end
    if sv.friendLines then
        WrapChatLine(EVENT_FRIEND_PLAYER_STATUS_CHANGED, function() return QOL.SV().friendLines end)
    end
end

function QOL.RefreshLeaderPrompt()
    if QOL.SV().leaderNoPrompt then HookLeaderPrompt() end
end

function QOL.RefreshBooks()
    if QOL.SV().booksClose then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Books", EVENT_SHOW_BOOK, OnShowBook)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Books", EVENT_SHOW_BOOK)
    end
end

function QOL.RefreshMotifBooks()
    motifLearnedAt, motifBookAt = nil, nil
    if QOL.SV().motifBooksClose then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "MotifBook", EVENT_SHOW_BOOK, OnMotifBook)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "MotifStyle", EVENT_STYLE_LEARNED, OnMotifStyleLearned)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "MotifBook", EVENT_SHOW_BOOK)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "MotifStyle", EVENT_STYLE_LEARNED)
    end
end

function QOL.RefreshStolenLoot()
    local name = EVENT_NAME .. "Stealth"
    if QOL.SV().stolenSneak then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_STEALTH_STATE_CHANGED, OnStealthState)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_STEALTH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, OnDeactivated)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, OnActivated)
        stolenOn = nil
        SetStolenLoot(HIDDEN[GetUnitStealthState("player")] == true)
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_STEALTH_STATE_CHANGED)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_DEACTIVATED)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
        if stolenOn ~= nil then
            SetStolenLoot(false)   -- turned off by you: leave the game setting off, as before
            stolenOn = nil
        end
    end
end

------------------------------------------------------------------------------
-- Skip the first dialog (2026.12.17.04; .05 Deconstruct in, Guild bank + Guild store out; .06 Fence
-- and Launder in): talking to a banker, merchant and so on opens what they offer at once, one switch
-- per service (all off to begin with). Not when they have a quest for you, and never while Shift is
-- held. When a person offers more than one switched-on service, the first in this list wins.
-- Registered only while at least one switch is on.
------------------------------------------------------------------------------
local SKIP_NAME = EVENT_NAME .. "SkipDialog"
QOL.SKIP_DIALOG = { "skipBank", "skipMerchant", "skipFence", "skipLaunder", "skipArmory", "skipDecon", "skipStable" }   -- the order they win
local QUEST_CHATTER = {
    [CHATTER_START_NEW_QUEST_BESTOWAL] = true,
    [CHATTER_START_COMPLETE_QUEST] = true,
    [CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS] = true,
    [CHATTER_START_GIVE_ITEM] = true,
}

-- Which switched-on services this person offers, as switch -> option number.
-- 2026.12.18.07: a fence (the assistant too) has ONE store option, "Store (Fence)", that opens the
-- fence window with Sell and Launder tabs (option type 600 = shop, caption "Fence", seen in game).
-- A store whose text or the person's caption names a fence (word per game language), or that sits
-- next to a Launder option, is a fence: the Merchant switch stays out, Fence opens it on Sell, Launder opens it on the Launder tab (or picks a separate Launder option where there is one).
local FENCE_WORDS = { "fence", "hehler", "perista", "receleu", "купщик", "盗品商", "销赃" }
local function NamesFence(lowerText)
    for _, word in ipairs(FENCE_WORDS) do
        if lowerText:find(word, 1, true) then return true end
    end
    return false
end

local function Offered(optionCount)
    local launderWord = zo_strlower(GetString(SI_FENCE_LAUNDER_TAB))
    local deconText = GetString(SI_INTERACT_OPTION_UNIVERSAL_DECONSTRUCTION)
    local found, shop, fenceShop, launder = {}, nil, nil, nil
    local fenceCaption = NamesFence(zo_strlower(GetUnitCaption("interact")))   -- the game titles them "Fence"
    for index = 1, optionCount do
        local optionText, optionType, _, isImportant = GetChatterOption(index)
        local lowerText = zo_strlower(optionText or "")
        if isImportant or QUEST_CHATTER[optionType] then return nil end   -- a quest: show the dialog
        if optionType == CHATTER_START_BANK then found.skipBank = found.skipBank or index
        elseif optionType == CHATTER_START_ARMORY then found.skipArmory = found.skipArmory or index
        elseif optionType == CHATTER_START_STABLE then found.skipStable = found.skipStable or index
        elseif optionText == deconText then found.skipDecon = found.skipDecon or index
        elseif lowerText:find(launderWord, 1, true) then launder = launder or index
        elseif optionType == CHATTER_START_SHOP then
            if fenceCaption or NamesFence(lowerText) then fenceShop = fenceShop or index else shop = shop or index end
        end
    end
    if fenceShop or launder then
        found.skipFence = fenceShop or shop
        found.skipLaunder = launder or found.skipFence
        found.launderTab = not launder   -- one store option: switch to its Launder tab once it opens
    else
        found.skipMerchant = shop
    end
    return found
end

-- Launder via the fence store: once the fence window shows, pick its Launder tab (keyboard UI).
local launderTabPending, launderHooked = false, false
local function OpenLaunderTab()
    launderTabPending = true
    if launderHooked then return end
    launderHooked = true
    FENCE_SCENE:RegisterCallback("StateChange", function(_, newState)
        if newState ~= SCENE_SHOWN then return end
        if launderTabPending and FENCE_KEYBOARD.modeBar then
            FENCE_KEYBOARD.modeBar:SelectFragment(SI_FENCE_LAUNDER_TAB)
        end
        launderTabPending = false
    end)
end

local function OnChatterBegin(_, optionCount)
    launderTabPending = false
    if IsShiftKeyDown() then return end
    local found = Offered(optionCount)
    if not found then return end
    local sv = QOL.SV()
    for _, key in ipairs(QOL.SKIP_DIALOG) do
        if sv[key] and found[key] then
            local index = found[key]
            if key == "skipArmory" then
                -- 2026.12.17.10: picked at once, the first Armory of a session answered "You are busy";
                -- a short wait lets the game finish starting the talk first
                zo_callLater(function() SelectChatterOption(index) end, 250)
            else
                if key == "skipLaunder" and found.launderTab then OpenLaunderTab() end
                SelectChatterOption(index)
            end
            return
        end
    end
end

function QOL.RefreshSkipDialog()
    local sv, on = QOL.SV(), false
    for _, key in ipairs(QOL.SKIP_DIALOG) do
        if sv[key] then on = true end
    end
    if on then
        EVENT_MANAGER:RegisterForEvent(SKIP_NAME, EVENT_CHATTER_BEGIN, OnChatterBegin)
    else
        EVENT_MANAGER:UnregisterForEvent(SKIP_NAME, EVENT_CHATTER_BEGIN)
    end
end

function QOL.InitAutomation()
    QOL.RefreshPopups()
    QOL.RefreshChatLines()
    QOL.RefreshLeaderPrompt()
    QOL.RefreshBooks()
    QOL.RefreshMotifBooks()
    QOL.RefreshStolenLoot()
    QOL.RefreshOpenAllButtons()
    QOL.RefreshAutoFillet()
    QOL.RefreshAutoBonus()   -- 2026.12.14.10
    QOL.RefreshSkipDialog()  -- 2026.12.17.04
end
