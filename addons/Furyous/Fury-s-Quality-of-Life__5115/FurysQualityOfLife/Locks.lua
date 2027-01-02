-- Fury's Quality of Life - lock what I'm wearing.
-- Puts the game's own lock on every piece of gear the character has equipped (both weapon
-- bars included), or takes it off again. A locked item can't be deconstructed, sold, traded or
-- destroyed until it is unlocked, and Select all never picks it up.

local QOL = FurysQualityOfLife

-- Locks (true) or unlocks (false) everything worn, then calls say(n) with how many items the game really changed:
-- 0 at once when there was nothing to change, else a second later, when the server has answered.
local ANSWER_MS = 1000
local function SetWornLocked(locked, say)
    local asked = {}
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if CanItemBePlayerLocked(BAG_WORN, slot) and IsItemPlayerLocked(BAG_WORN, slot) ~= locked then
            SetItemIsPlayerLocked(BAG_WORN, slot, locked)
            asked[#asked + 1] = slot
        end
    end
    if #asked == 0 then
        say()
        return
    end
    zo_callLater(function()
        local changed = 0
        for _, slot in ipairs(asked) do
            if IsItemPlayerLocked(BAG_WORN, slot) == locked then changed = changed + 1 end
        end
        say(changed)
    end, ANSWER_MS)
end

-- none, one, many: the text ids for nothing to do, 1 item and <<1>> items.
local function Say(none, one, many)
    return function(n)
        if not n then
            QOL.Msg(GetString(none))
        else
            QOL.Msg(n == 1 and GetString(one) or zo_strformat(GetString(many), tostring(n)))
        end
    end
end

function QOL.LockWorn()
    SetWornLocked(true, Say(SI_FURYSQUALITYOFLIFE_EVERYTHING_YOU_ARE_WEARING_IS_ALREADY,
        SI_FURYSQUALITYOFLIFE_LOCKED_1_ITEM_YOU_ARE_WEARING, SI_FURYSQUALITYOFLIFE_LOCKED_N_ITEMS_YOU_ARE_WEARING))
end

function QOL.UnlockWorn()
    SetWornLocked(false, Say(SI_FURYSQUALITYOFLIFE_NOTHING_YOU_ARE_WEARING_IS_LOCKED,
        SI_FURYSQUALITYOFLIFE_UNLOCKED_1_ITEM_YOU_ARE_WEARING, SI_FURYSQUALITYOFLIFE_UNLOCKED_N_ITEMS_YOU_ARE_WEARING))
end

-- The two buttons on the inventory screen, side by side under the "Equipped" panel on the left
-- (keyboard interface). Shown only while their switch is on. The buttons sit on a small window of
-- their own, shown with the inventory screen.
local holder, fragment, lockButton, unlockButton
local INVENTORY_SCENE_NAME = "inventory"
local BUTTON_WIDTH, BUTTON_HEIGHT, BUTTON_GAP, BELOW_WEAPONS = 172, 28, 8, 14

local function MakeButton(name, text, onClick, tip)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, holder, "ZO_DefaultButton")
    button:SetDimensions(BUTTON_WIDTH, BUTTON_HEIGHT)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    QOL.Theme.SkinButton(button)   -- the Fury Night button look
    QOL.Theme.Tip(button, tip)
    return button
end

-- Centered under the whole panel: the worn gear on its left and the stats on its right.
local function Center()
    local width = ZO_CharacterWindowStats:GetRight() - ZO_Character:GetLeft()
    local below = ZO_CharacterEquipmentSlotsBackupMain:GetBottom() - ZO_Character:GetTop() + BELOW_WEAPONS
    holder:ClearAnchors()
    holder:SetAnchor(TOP, ZO_Character, TOPLEFT, width / 2, below)
end

local function Build()
    holder = WINDOW_MANAGER:CreateTopLevelWindow("FurysQualityOfLife_LockButtons")
    holder:SetDimensions(BUTTON_WIDTH * 2 + BUTTON_GAP, BUTTON_HEIGHT)
    holder:SetHidden(true)
    lockButton = MakeButton("FurysQualityOfLife_LockWorn", GetString(SI_FURYSQUALITYOFLIFE_LOCK_WORN_GEAR), QOL.LockWorn,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_PUTS))
    lockButton:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, 0)
    unlockButton = MakeButton("FurysQualityOfLife_UnlockWorn", GetString(SI_FURYSQUALITYOFLIFE_UNLOCK_WORN_GEAR), QOL.UnlockWorn,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_TAKES))
    unlockButton:SetAnchor(TOPRIGHT, holder, TOPRIGHT, 0, 0)
    fragment = ZO_SimpleSceneFragment:New(holder)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then Center() end
    end)
end

-- The two buttons are made the first time the switch is turned on, not at every login. Switched off,
-- they leave the inventory screen entirely (fragment taken off the scene).
function QOL.RefreshLockButtons()
    local on = QOL.SV().lockButtons
    if not holder then
        if not on then return end
        Build()
    end
    local scene = SCENE_MANAGER:GetScene(INVENTORY_SCENE_NAME)
    if on then
        Center()
        if not fragment.furyAdded then
            scene:AddFragment(fragment)
            fragment.furyAdded = true
        end
    elseif fragment.furyAdded then
        scene:RemoveFragment(fragment)
        fragment.furyAdded = false
        holder:SetHidden(true)
    end
end

function QOL.InitLocks()
    QOL.RefreshLockButtons()
end
