-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local NAME, pack = "LFStackOpener", BAG_BACKPACK
local scene, panel, opening

-- Only these stackable containers are safe to use. The last one may be
-- replaced in the same slot by a sealed writ that would offer a quest.
local writ = { noun = "writ", slots = 2 }
local survey = { noun = "survey", slots = 1, resultType = SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT }
local treasureMap = { noun = "treasure map", slots = 1, resultType = SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP }
local PROVISIONING = 217921
local containers = {
    [224681] = { kind = treasureMap, label = "treasure maps" },
}
local function AddCraft(craft, writId, surveyId, iconName)
    containers[writId] = { kind = writ, label = craft .. " writs",
        resultIcon = "/esoui/art/icons/master_writ_" .. (iconName or craft) .. ".dds" }
    if surveyId then containers[surveyId] = { kind = survey, label = craft .. " surveys" } end
end

AddCraft("blacksmithing", 217917, 219849)
AddCraft("clothing", 217918, 219850, "clothier")
AddCraft("woodworking", 217919, 219851)
AddCraft("enchanting", 217920, 219852)
AddCraft("provisioning", PROVISIONING)
AddCraft("alchemy", 217922, 219853)
AddCraft("jewellery crafting", 217923, 219854, "jewelry")

local function StackId(slot)
    local id = GetItemUniqueId(pack, slot)
    if id then
        local value = Id64ToString(id)
        if value ~= "0" then return value end
    end
end

-- The sealed writ's icon identifies its craft in every client language.
local function MatchesCraft(slot, item)
    local icon = GetItemInfo(pack, slot)
    return icon and zo_strlower(icon) == containers[item].resultIcon
end

-- Start with one crafting slot per sealed writ, including provisioning.
local function Backpack(action)
    local writs = 0
    local snapshot = action and { sources = 0, results = {}, provisioning = 0 }
    for slot = 0, GetBagSize(pack) - 1 do
        local itemType, specialized = GetItemType(pack, slot)
        local sealed = itemType == ITEMTYPE_MASTER_WRIT
        if sealed then writs = writs + GetSlotStackSize(pack, slot) end
        if action then
            local item = GetItemId(pack, slot)
            if item == action.item then
                -- A move, split or merge can shrink the clicked stack without
                -- consuming anything. Never use any of the other stacks.
                snapshot.sources = snapshot.sources + GetSlotStackSize(pack, slot)
                if slot ~= action.slot and StackId(slot) == action.id then snapshot.moved = true end
            elseif action.kind == writ and sealed then
                local id = StackId(slot)
                if id then snapshot.results[id] = slot end
                if action.item == PROVISIONING and MatchesCraft(slot, PROVISIONING) then
                    snapshot.provisioning = snapshot.provisioning + GetSlotStackSize(pack, slot)
                end
            elseif action.kind.resultType and specialized == action.kind.resultType then
                snapshot.results[item] = (snapshot.results[item] or 0) + GetSlotStackSize(pack, slot)
            end
        end
    end
    return writs, GetNumBagFreeSlots(pack), snapshot
end

local function Verified(action, after)
    local before = action.pending
    if after.moved or after.sources ~= before.sources - 1 then return false end
    if action.kind == writ then
        -- Only inspect new writs. Another craft can arrive before our result.
        for id, slot in pairs(after.results) do
            if not before.results[id] and MatchesCraft(slot, action.item) then return true end
        end
        return false
    end
    -- Identical reports and maps can stack, so compare quantities by item ID.
    for id, count in pairs(after.results) do
        if count > (before.results[id] or 0) then return true end
    end
    return false
end

local function Capacity(kind, count, reserved, free)
    return math.min(count, math.max(0, math.floor((free - reserved) / kind.slots)))
end

local function Quantity(n, noun)
    return n .. " " .. noun .. (n == 1 and "" or "s")
end

local function Finish(message, keepPanel)
    local action = opening
    opening = nil
    if not keepPanel then panel.root:SetHidden(true) end
    local summary = (action.pending and "Verified " or "Opened ") .. Quantity(action.opened, action.kind.noun)
    d(NAME .. ": " .. summary .. "." .. (message and " " .. message or ""))
end

local function SetButtonFill(button, active)
    if active then
        button.backdrop:SetCenterColor(0.24, 0.18, 0.11, 1)
    else
        button.backdrop:SetCenterColor(0.11, 0.10, 0.08, 1)
    end
end

local function SetCancelEnabled(enabled)
    panel.button:SetEnabled(enabled)
    panel.button:SetAlpha(enabled and 1 or 0.48)
    if not enabled then SetButtonFill(panel.button, false) end
end

local function Cancel()
    if not opening then
        panel.root:SetHidden(true)
    elseif opening.pending then
        opening.stop = true
        panel.title:SetText("Stopping after this " .. opening.kind.noun .. "…")
        SetCancelEnabled(false)
    else
        Finish()
    end
end

-- Closing the inventory cancels the batch, but ESO can still deliver the
-- last item. Keep its request outstanding so a new batch can't spend the
-- same free slots before the inventory updates arrive.
local function Interrupt(message)
    panel.root:SetHidden(true)
    if opening then
        if opening.pending then
            opening.stop = true
        else
            Finish(message)
        end
    end
end

local function CreatePanel()
    local settings = ZO_SavedVars:NewCharacterIdSettings(NAME .. "SavedVariables", 1, nil, { position = {} })
    if type(settings.position) ~= "table" then settings.position = {} end
    local position = settings.position
    for _, axis in ipairs({ "x", "y" }) do
        local v = position[axis]
        if type(v) ~= "number" or not (v > -math.huge and v < math.huge) then position[axis] = nil end
    end

    local wm = WINDOW_MANAGER
    local root = wm:CreateTopLevelWindow(NAME .. "Progress")
    root:SetHidden(true)
    root:SetDimensions(448, 132)
    root:SetMovable(true)
    root:SetClampedToScreen(true)
    root:SetDrawTier(DT_HIGH)
    root:SetMouseEnabled(true)
    local function AnchorPanel()
        local x, y = position.x, position.y
        if not x and not y then
            -- Start beside the visible inventory without tying a movable
            -- window to the inventory's own anchors.
            local cx, cy = GuiRoot:GetCenter()
            local _, inventoryY = ZO_PlayerInventory:GetCenter()
            x = ZO_PlayerInventory:GetLeft() - 20 - root:GetWidth() / 2 - cx
            y = inventoryY - cy
        end
        root:ClearAnchors()
        root:SetAnchor(CENTER, GuiRoot, CENTER, x or 0, y or 0)
    end
    root:SetHandler("OnMoveStop", function()
        local x, y = root:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        position.x, position.y = x - cx, y - cy
    end)

    local function Place(control, x, y, width, height)
        control:SetAnchor(TOPLEFT, root, TOPLEFT, x, y)
        control:SetDimensions(width, height)
        return control
    end
    local function Label(parent, font)
        local label = wm:CreateControl(nil, parent, CT_LABEL)
        label:SetFont(font or "ZoFontGame")
        label:SetColor(0.95, 0.91, 0.84, 1)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetMouseEnabled(false)
        return label
    end
    local function Backdrop(parent)
        local backdrop = wm:CreateControl(nil, parent, CT_BACKDROP)
        backdrop:SetAnchorFill(parent)
        backdrop:SetDrawLayer(DL_BACKGROUND)
        backdrop:SetEdgeColor(0.30, 0.24, 0.18, 1)
        backdrop:SetMouseEnabled(false)
        return backdrop
    end
    local function Button(width, text, primary)
        local control = wm:CreateControl(nil, root, CT_BUTTON)
        control:SetDimensions(width, 30)
        control:SetMouseEnabled(true)
        control.backdrop = Backdrop(control)
        local label = Label(control)
        label:SetAnchorFill(control)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        label:SetText(text)
        control.label = label
        if primary then
            label:SetColor(0.92, 0.73, 0.45, 1)
        else
            control:SetHandler("OnMouseEnter", function()
                local state = control:GetState()
                if state ~= BSTATE_DISABLED and state ~= BSTATE_DISABLED_PRESSED then
                    SetButtonFill(control, true)
                end
            end)
            local function Reset() SetButtonFill(control, false) end
            control:SetHandler("OnMouseExit", Reset)
            control:SetHandler("OnEffectivelyHidden", Reset)
        end
        SetButtonFill(control, primary)
        return control
    end
    Backdrop(root):SetCenterColor(0.10, 0.087, 0.073, 1)
    local header = Place(wm:CreateControl(nil, root, CT_CONTROL), 0, 0, 448, 46)
    header:SetMouseEnabled(true)
    header:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then root:StartMoving() end
    end)
    header:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then root:StopMovingOrResizing() end
    end)
    local icon = Place(wm:CreateControl(nil, root, CT_TEXTURE), 16, 12, 24, 24)
    icon:SetMouseEnabled(false)
    local title = Place(Label(root), 48, 8, 384, 32)
    title:SetColor(0.92, 0.73, 0.45, 1)
    local track = Place(wm:CreateControl(nil, root, CT_BACKDROP), 16, 51, 310, 16)
    track:SetCenterColor(0.18, 0.15, 0.12, 1)
    track:SetEdgeColor(0.30, 0.24, 0.18, 1)
    local bar = Place(wm:CreateControl(nil, root, CT_STATUSBAR), 18, 53, 306, 12)
    bar:SetColor(0.92, 0.73, 0.45, 1)
    local counter = Place(Label(root), 330, 44, 102, 30)
    counter:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local status = Place(Label(root, "ZoFontGameSmall"), 16, 80, 302, 36)
    local button = Button(106, "Cancel", false)
    button:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, -16, -19)
    button:SetHandler("OnClicked", Cancel)
    local resume = Button(122, "Continue", true)
    resume:SetAnchor(RIGHT, button, LEFT, -12, 0)
    resume:SetHidden(true)
    return { root = root, title = title, icon = icon, bar = bar, counter = counter,
        status = status, button = button, resume = resume, anchor = AnchorPanel }
end

local function ShowProgress(action, free)
    panel.root:SetHeight(132)
    if panel.root:IsHidden() then panel.anchor() end
    panel.icon:SetTexture(action.icon)
    panel.title:SetText("Opening " .. action.label)
    panel.bar:SetMinMax(0, action.total)
    panel.bar:SetValue(action.opened)
    panel.counter:SetText(action.opened .. " / " .. action.total)
    panel.status:SetText((action.total - action.opened) .. " remaining · " .. free .. " free slots")
    panel.status:SetDimensions(302, 36)
    panel.button.label:SetText("Cancel")
    SetCancelEnabled(true)
    panel.resume:SetHidden(true)
    panel.root:SetHidden(false)
end

local function OutOfSpace(action, reserved, free, slots, canResume)
    local left = Quantity(action.total - action.opened, action.kind.noun)
    local needed = Quantity(reserved + slots - free, "more slot")
    local message = left .. " left. Free " .. needed
    if canResume then
        action.paused = true
        panel.title:SetText(Quantity(reserved, "slot") .. " reserved for crafting")
        message = message .. " to keep the full reserve.\nContinue skips the provisioning reserve for this batch."
        panel.resume:SetHidden(false)
    else
        panel.title:SetText("Not enough backpack space")
        message = message .. " to open the next one."
        if reserved > 0 then
            message = message .. "\n" .. Quantity(reserved, "slot") .. " reserved for crafting master writs."
        end
        if slots == 2 then
            message = message .. "\nEach new writ needs two slots, one for the sealed writ and one for the item you craft."
        end
        Finish(message, true)
    end
    panel.root:SetHeight(canResume and 194 or 230)
    panel.status:SetDimensions(416, canResume and 58 or 94)
    panel.status:SetText(message)
    panel.button.label:SetText("Close")
end

local function InBackpack()
    return scene:GetState() == SCENE_SHOWN and not IsInGamepadPreferredMode()
        and GetCraftingInteractionType() == CRAFTING_TYPE_INVALID
end

local function Busy()
    return IsUnitInCombat("player") or ZO_CraftingUtils_IsPerformingCraftProcess()
end

local function Continue(action, attempts)
    if opening ~= action then return end
    if not action.stop and (not InBackpack() or Busy()) then
        Interrupt("Stopped opening " .. action.label .. ".")
        if not action.pending then return end
    end
    local function Wait()
        if attempts >= 12 then
            return Finish(action.pending and "Could not verify opening. Check your backpack."
                or "Item use is still on cooldown or loot is open.")
        end
        zo_callLater(function() Continue(action, attempts + 1) end, 500)
    end

    local slot = action.slot
    local same = GetItemId(pack, slot) == action.item and StackId(slot) == action.id
    local count = same and GetSlotStackSize(pack, slot) or 0
    local remaining = action.total - action.opened
    -- The source and result updates may arrive in either order. Never
    -- repeat an unconfirmed use or follow a stack to a different slot.
    if action.pending then
        if count ~= remaining - 1 then return Wait() end
    elseif not same or count ~= remaining then
        return Finish("Stack changed. Check your backpack.")
    end
    local reserved, free, snapshot = Backpack(action)
    if action.pending then
        if not Verified(action, snapshot) then return Wait() end
        action.pending = nil
        action.opened = action.opened + 1
        if count == 0 or action.stop then return Finish() end
        attempts = 0
    end
    if IsItemPlayerLocked(pack, slot) then return Finish("Stack locked. Check your backpack.") end
    ShowProgress(action, free)
    -- Continue waives only the provisioning products for this batch.
    -- The sealed writ still needs a slot, even if its product stacks.
    local otherWrits = reserved - snapshot.provisioning
    local slots = action.kind.slots
    if action.relaxed then reserved, slots = otherWrits, 1 end
    if free < reserved + slots then
        local canResume = action.item == PROVISIONING and not action.relaxed and free > otherWrits
        return OutOfSpace(action, reserved, free, slots, canResume)
    end
    if IsLooting() or (GetItemCooldownInfo(pack, slot) or 0) > 0 then return Wait() end
    local usable, quickslotOnly = IsItemUsable(pack, slot)
    if not usable or quickslotOnly or not CanInteractWithItem(pack, slot) then
        return Finish("ESO won't let you open this " .. action.kind.noun .. " here.")
    end
    action.pending = snapshot
    if IsProtectedFunction("UseItem") then
        if CallSecureProtected("UseItem", pack, slot) == false then
            action.pending = nil
            return Finish("ESO rejected the request.")
        end
    else
        UseItem(pack, slot)
    end
    zo_callLater(function() Continue(action, 0) end, 500)
end

local function InventoryMenu(control)
    if not InBackpack() or ZO_InventorySlot_GetType(control) ~= SLOT_TYPE_ITEM then return end
    local bag, slot = ZO_Inventory_GetBagAndIndex(control)
    if bag ~= pack or not slot then return end
    local item = GetItemId(pack, slot)
    local container = containers[item]
    if not container or IsItemPlayerLocked(pack, slot) then return end
    local kind = container.kind
    local id = StackId(slot)
    if not id then return end
    if opening and not opening.paused then
        local action = opening
        if slot == action.slot and id == action.id and not action.stop then
            AddCustomMenuItem("Stop opening", function()
                if opening == action then Cancel() end
            end, MENU_ADD_OPTION_LABEL)
        end
        return
    end

    local count = GetSlotStackSize(pack, slot)
    if count < 1 then return end
    local reserved, free = Backpack()
    local n = Capacity(kind, count, reserved, free)
    -- Keep zero clickable so the panel can explain the crafting reserve.
    AddCustomMenuItem("Open this stack (" .. n .. ")", function()
        if (opening and not opening.paused) or not InBackpack() or Busy() then return end
        if opening then Finish() end
        opening = { slot = slot, item = item, kind = kind, id = id, total = count,
            label = container.label,
            icon = GetItemInfo(pack, slot), opened = 0 }
        Continue(opening, 0)
    end, MENU_ADD_OPTION_LABEL, nil, nil, nil, nil, nil, nil, nil, nil, not Busy())
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    panel = CreatePanel()
    panel.resume:SetHandler("OnClicked", function()
        if not opening or not opening.paused then return end
        opening.paused = nil
        opening.relaxed = true
        Continue(opening, 0)
    end)
    scene = SCENE_MANAGER:GetScene("inventory")
    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_HIDING then Interrupt("Inventory closed.") end
    end)
    LibCustomMenu:RegisterContextMenu(InventoryMenu, LibCustomMenu.CATEGORY_LATE)
end)
