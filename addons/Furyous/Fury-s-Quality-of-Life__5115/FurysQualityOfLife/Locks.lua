-- Fury's Quality of Life - lock what I'm wearing
-- Puts the game's own lock on every piece of gear the character has equipped (both weapon
-- bars included), or takes it off again. A locked item can't be deconstructed, sold, traded or
-- destroyed until it is unlocked, and Select all never picks it up.

local QOL = FurysQualityOfLife

-- Locks (true) or unlocks (false) everything worn. Returns how many items changed.
local function SetWornLocked(locked)
    local changed = 0
    for slot = 0, GetBagSize(BAG_WORN) - 1 do
        if CanItemBePlayerLocked(BAG_WORN, slot) and IsItemPlayerLocked(BAG_WORN, slot) ~= locked then
            SetItemIsPlayerLocked(BAG_WORN, slot, locked)
            changed = changed + 1
        end
    end
    return changed
end

local function Count(n)
    if n == 1 then return GetString(FURYSQUALITYOFLIFE_N1_ITEM) end
    return n .. GetString(FURYSQUALITYOFLIFE_ITEMS)
end

function QOL.LockWorn()
    local n = SetWornLocked(true)
    if n == 0 then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_EVERYTHING_YOU_ARE_WEARING_IS_ALREADY))
    else
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_LOCKED) .. Count(n) .. GetString(FURYSQUALITYOFLIFE_YOU_ARE_WEARING))
    end
end

function QOL.UnlockWorn()
    local n = SetWornLocked(false)
    if n == 0 then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_NOTHING_YOU_ARE_WEARING_IS_LOCKED))
    else
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_UNLOCKED) .. Count(n) .. GetString(FURYSQUALITYOFLIFE_YOU_ARE_WEARING))
    end
end

------------------------------------------------------------------------------
-- The two buttons on the inventory screen, under the weapons of the "Equipped" panel on the
-- left (keyboard interface). Shown only while their switch is on.
-- 1.0.36: the buttons sit on a small window of their own, shown with the inventory screen. Up to
-- 1.0.35 they were children of the game's character window (ZO_Character), and with them there
-- the stats panel on the right didn't show and other addons' icons on the gear slots got stuck.
------------------------------------------------------------------------------
local holder, fragment, lockButton, unlockButton
local INVENTORY_SCENE_NAME = "inventory"

local function MakeButton(name, text, onClick, tip)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(name, holder, "ZO_DefaultButton")
    button:SetDimensions(172, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClick)
    QOL.Theme.SkinButton(button)   -- 1.0.17: the Fury Night button look
    QOL.Theme.Tip(button, tip)
    return button
end

local function Build()
    holder = WINDOW_MANAGER:CreateTopLevelWindow("FurysQualityOfLife_LockButtons")
    holder:SetDimensions(172, 62)
    holder:SetAnchor(TOPLEFT, ZO_CharacterEquipmentSlotsBackupMain, BOTTOMLEFT, 0, 14)
    holder:SetHidden(true)
    lockButton = MakeButton("FurysQualityOfLife_LockWorn", GetString(FURYSQUALITYOFLIFE_LOCK_WORN_GEAR), QOL.LockWorn,
        GetString(FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_PUTS))
    lockButton:SetAnchor(TOPLEFT, holder, TOPLEFT, 0, 0)
    unlockButton = MakeButton("FurysQualityOfLife_UnlockWorn", GetString(FURYSQUALITYOFLIFE_UNLOCK_WORN_GEAR), QOL.UnlockWorn,
        GetString(FURYSQUALITYOFLIFE_FURY_S_QUALITY_OF_LIFE_TAKES))
    unlockButton:SetAnchor(TOPLEFT, lockButton, BOTTOMLEFT, 0, 6)
    fragment = ZO_SimpleSceneFragment:New(holder)
end

-- 1.0.28: the two buttons are made the first time the switch is turned on, not at every login.
-- 1.0.36: switched off, they leave the inventory screen entirely (fragment taken off the scene).
function QOL.RefreshLockButtons()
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

function QOL.InitLocks()
    QOL.RefreshLockButtons()
end
