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

-- The two buttons on the inventory screen, under the weapons of the "Equipped" panel on the left
-- (keyboard interface). Shown only while their switch is on. The buttons sit on a small window of
-- their own, shown with the inventory screen.
local holder, fragment, lockButton, unlockButton
local INVENTORY_SCENE_NAME = "inventory"

local function MakeButton(name, text, onClick, tip)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, holder, "ZO_DefaultButton")
    button:SetDimensions(172, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    QOL.Theme.SkinButton(button)   -- the Fury Night button look
    QOL.Theme.Tip(button, tip)
    return button
end

local function Build()
    holder = WINDOW_MANAGER:CreateTopLevelWindow("FurysQualityOfLife_LockButtons")
    holder:SetDimensions(172, 62)
    holder:SetAnchor(TOPLEFT, ZO_CharacterEquipmentSlotsBackupMain, BOTTOMLEFT, 0, 14)
    holder:SetHidden(true)
    lockButton = MakeButton("FurysQualityOfLife_LockWorn", GetString(SI_FURYSQUALITYOFLIFE_LOCK_WORN_GEAR), QOL.LockWorn,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_PUTS))
    lockButton:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, 0)
    unlockButton = MakeButton("FurysQualityOfLife_UnlockWorn", GetString(SI_FURYSQUALITYOFLIFE_UNLOCK_WORN_GEAR), QOL.UnlockWorn,
        GetString(SI_FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_TAKES))
    unlockButton:SetAnchor(TOPLEFT, lockButton, BOTTOMLEFT, 0, 6)
    fragment = ZO_SimpleSceneFragment:New(holder)
end

-- The two buttons are made the first time the switch is turned on, not at every login. Switched off,
-- they leave the inventory screen entirely (fragment taken off the scene).
local function Place()
    local on = QOL.SV().lockButtons
    if not holder then
        if not on then return end
        Build()
    end
    local scene = SCENE_MANAGER:GetScene(INVENTORY_SCENE_NAME)
    if on then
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

-- The Open all, Fillet all and Destroy event writs buttons sit under these, or in their place.
function QOL.RefreshLockButtons()
    Place()
    QOL.RefreshOpenAllButtons()
end

function QOL.InitLocks()
    QOL.RefreshLockButtons()
end
