-- Fury's Quality of Life - fewer pop-ups and small chores.
-- Ideas from Bandits User Interface (secretrob and Hoft), "Automation". Our code is written from
-- scratch; none of theirs is used. Ten features, each with its own switch, all off to begin with:
--   Delete mail notification       delete an empty mail without "Delete this mail?"

local QOL = FurysQualityOfLife
QOL.autoInner = {}   -- what the two Automation files share
local I = QOL.autoInner
local EVENT_NAME = QOL.name .. "Automation"

-- Pop-ups skipped: one shared secure post-hook on the game's dialog function, made the first time any of
-- these switches is turned on. Each entry answers true when it handled the dialog itself.
local LOCKED_DIALOGS = {
    CONFIRM_IMPROVE_LOCKED_ITEM = true,
    CONFIRM_RETRAIT_LOCKED_ITEM = true,
    CONFIRM_ENCHANT_LOCKED_ITEM = true,
}
local DESTROY_DIALOGS = {
    CONFIRM_DESTROY_ITEM_PROMPT = true,
    CONFIRM_DESTROY_ARMORY_ITEM_PROMPT = true,
}

-- Leaving inside a dungeon, trial or battleground throws you out of it: the same test the game's
-- own "Leave group?" text uses.
local function InInstance()
    return IsActiveWorldBattleground() or IsActiveWorldGroupOwnable()
end

-- Named local functions, then a table of one-line fields (the checker reads multi-line `DIALOG_NAME =
-- function(` fields as globals).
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
    ZO_Alert(ALERT, nil,
        zo_strformat(GetString("SI_GROUPINVITERESPONSE", GROUP_INVITE_RESPONSE_INVITED), ZO_FormatUserFacingDisplayName(data)))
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
    if cost > GetCurrencyAmount(GetRecallCurrency(data.nodeIndex), CURRENCY_LOCATION_CHARACTER) then
        return false
    end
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

-- After the game shows a box that wants a word, the word is typed in. You still press the button.
-- Keyboard interface only (the gamepad boxes are built another way).
local function FillWord(name, wordId)
    local dialog = ZO_Dialogs_FindDialog(name)
    local edit = dialog and dialog:GetNamedChild("EditBox")
    if edit and not edit:IsHidden() then
        edit:SetText(GetString(wordId))
    end
end

-- A SECURE post-hook. The old ZO_PreHook/ZO_PostHook replaced the game's ZO_Dialogs_ShowDialog with
-- addon code, so every game dialog ran "untrusted" and protected calls inside them failed (house
-- preview: "private function 'OpenMarket'").
local function OnDialogShown(name, data)
    if LOCKED_DIALOGS[name] then
        if QOL.SV().lockedConfirm then FillWord(name, SI_PERFORM_ACTION_CONFIRMATION) end
        return
    end
    if DESTROY_DIALOGS[name] then
        if QOL.SV().destroyConfirm then FillWord(name, SI_DESTROY_ITEM_CONFIRMATION) end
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

-- Chat lines hidden. The line is stopped where the game hands an event to whatever chat formatter is
-- registered, not by wrapping the game's own formatter.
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

-- No "Travel to group leader?" prompt: the game adds it to its queue of player prompts; it is
-- taken out again right after. Group finder groups use the game's own jump and never get it.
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

-- Close books: a book you open in the world closes at once (the game counts it as read when it
-- opens). Open the same book again within 10 seconds and it stays open. Books read from the
-- Lore Library or the inventory are left alone.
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

-- Close motif books: learning a crafting motif from the bag opens its book page. The game also sends
-- EVENT_STYLE_LEARNED for it. A book that opens within 2 seconds of that (in either order) is closed
-- the way the game's own Exit key does it, back to the bag.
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

-- Looting while sneaking: the game's own "Auto Loot Stolen" setting is turned on while you are hidden
-- (crouched with the eye closed, or invisible) and off again the moment you are not.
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

function QOL.LeaveGroupKey()
    if not IsUnitGrouped("player") then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_YOU_ARE_NOT_IN_A_GROUP))
        return
    end
    ZO_Dialogs_ShowPlatformDialog("GROUP_LEAVE_DIALOG")
end

-- Turning things on and off. Each Refresh does nothing until its switch is first turned on.
function QOL.RefreshPopups()
    local sv = QOL.SV()
    if sv.mailNoAsk or sv.leaveNoAsk or sv.largeNoAsk or sv.wayshrineNoAsk or sv.lockedConfirm
        or sv.destroyConfirm then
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

-- Skip the first dialog (.05 Deconstruct in, Guild bank + Guild store out, .06 Fence and Launder in): talking to a banker, merchant and
-- so on opens what they offer at once, one switch per service (all off to begin with). Not when they have a quest for you, and never
-- while Shift is held. When a person offers more than one switched-on service, the first in this list wins.
local SKIP_NAME = EVENT_NAME .. "SkipDialog"
-- the order they win
QOL.SKIP_DIALOG = { "skipBank", "skipMerchant", "skipFence", "skipLaunder", "skipArmory", "skipDecon", "skipStable" }
local QUEST_CHATTER = {
    [CHATTER_START_NEW_QUEST_BESTOWAL] = true,
    [CHATTER_START_COMPLETE_QUEST] = true,
    [CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS] = true,
    [CHATTER_START_GIVE_ITEM] = true,
}

-- Which switched-on services this person offers, as switch -> option number. A fence (the assistant
-- too) has ONE store option, "Store (Fence)", that opens the fence window with Sell and Launder tabs
-- (option type 600 = shop, caption "Fence", seen in game).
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
            if fenceCaption or NamesFence(lowerText) then
                fenceShop = fenceShop or index
            else
                shop = shop or index
            end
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
            if key == "skipLaunder" and found.launderTab then OpenLaunderTab() end
            if key == "skipArmory" then
                -- Picked at once, the first Armory of a session answered "You are busy"; a short wait
                -- lets the game finish starting the talk first
                zo_callLater(function() SelectChatterOption(index) end, 250)
            else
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
    -- taken off first: a second listener under the same name is refused
    EVENT_MANAGER:UnregisterForEvent(SKIP_NAME, EVENT_CHATTER_BEGIN)
    if on then EVENT_MANAGER:RegisterForEvent(SKIP_NAME, EVENT_CHATTER_BEGIN, OnChatterBegin) end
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
    QOL.RefreshAutoBonus()
    QOL.RefreshSkipDialog()
end

I.EVENT_NAME = EVENT_NAME
