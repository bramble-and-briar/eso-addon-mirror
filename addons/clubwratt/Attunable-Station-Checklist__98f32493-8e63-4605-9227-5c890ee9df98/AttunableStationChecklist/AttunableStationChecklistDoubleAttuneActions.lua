-- AttunableStationChecklistDoubleAttuneActions.lua: keeps a blank station from being spent on a set the player
-- already has for its craft. A blank station is attuned by using it beside a set's crafting station, from the
-- inventory or from the quickslot, so those two presses are where this file stands. Whatever it cannot tell
-- goes through: the press is the game's unless all of it is known.
--
-- The attuned station reaches the bag a moment after the press that made it. From that press on, for a few
-- seconds, its set and craft count as done (`pending`), so a second press in between is stopped as well.
local ASC = AttunableStationChecklist
local Stations = ASC.Stations
local DoubleAttune = {}

-- How near a site, in map widths each way, the player counts as being at it. Two sites on one map lie at least
-- 0.115 apart, so no place is at two. The table's places are right to about 0.01.
local AT_SITE = 0.055

-- How long an attune just asked for counts as done. The server answered the use of an item within 0.2 to 0.33 s
-- (91 uses, on a console), but attuning plays an animation first, of a length not known. The item's own cooldown
-- is 5 seconds, so a player whose first attune failed loses about one second to this.
local PENDING_MS = 6000

---The attune asked for last: { setId, craftBit, endsAt }; nil when there is none.
local pending

---The set whose site the player is at, of the sets that count.
---@param sites table[] Data.SITES
---@param zones table<integer, boolean> the zones the player is in, by id
---@param PlaceOn fun(mapId: integer): number|nil, number|nil the player's place on a map; nil when not on it
---@param Counts fun(setId: integer): boolean
---@return integer|nil setId
local function SetAt(sites, zones, PlaceOn, Counts)
    for _, site in ipairs(sites) do
        local setId, zoneId, mapId, siteX, siteY = site[1], site[2], site[5], site[6], site[7]
        if zones[zoneId] and Counts(setId) then
            local x, y = PlaceOn(mapId)
            if x and zo_abs(x - siteX) < AT_SITE and zo_abs(y - siteY) < AT_SITE then
                return setId
            end
        end
    end
    return nil
end

---The set a blank station would be wasted on, from plain values: nil unless the player is at a site whose set is
---done for the station's craft.
---@param sites table[] Data.SITES
---@param zones table<integer, boolean>
---@param PlaceOn fun(mapId: integer): number|nil, number|nil
---@param masks table<integer, integer> the crafts done, by set id
---@param craftBit integer the blank station's craft
---@return integer|nil setId
function DoubleAttune.WastedOn(sites, zones, PlaceOn, masks, craftBit)
    return SetAt(sites, zones, PlaceOn, function(setId) return Stations.Has(masks[setId] or 0, craftBit) end)
end

---The player's place on a map; nil when the game does not show him on it.
---@param mapId integer
---@return number|nil x
---@return number|nil y
local function PlaceOn(mapId)
    return ASC.Travel.OnMap(mapId, function()
        local x, y, _, isShown = GetMapPlayerPosition("player")
        if isShown then
            return x, y
        end
        return nil, nil
    end)
end

---The zones the player is in: a delve's own and the one around it.
local function ZonesHere()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    return { [zoneId] = true, [GetParentZoneId(zoneId)] = true }
end

---The craft of a blank station; nil for any other item, and when it cannot be told.
---@param itemLink string
---@return table|nil craft one of Stations.CRAFTS
local function BlankCraft(itemLink)
    local _, specializedItemType = GetItemLinkItemType(itemLink)
    if specializedItemType ~= SPECIALIZED_ITEMTYPE_FURNISHING_ATTUNABLE_STATION then
        return nil
    end
    return Stations.CraftOf(GetItemLinkIcon(itemLink))
end

---The crafts done by set id, the pending attune among them.
---@return table<integer, integer> masks
local function MasksWithPending()
    local masks = Stations.Masks()
    if pending and GetFrameTimeMilliseconds() < pending.endsAt then
        local mask = masks[pending.setId] or 0
        if not Stations.Has(mask, pending.craftBit) then
            masks[pending.setId] = mask + pending.craftBit
        end
    end
    return masks
end

---Why using this item here would waste it, in one line for the player; nil for any item but a blank station,
---and wherever it would not be wasted or that cannot be told.
---@param itemLink string
---@return string|nil
local function WasteText(itemLink)
    local craft = BlankCraft(itemLink)
    if not craft then
        return nil
    end
    local setId = DoubleAttune.WastedOn(ASC.Data.SITES, ZonesHere(), PlaceOn, MasksWithPending(), craft.bit)
    if not setId then
        return nil
    end
    return zo_strformat("You already have <<1>> for <<2>>. To attune another: Inventory, Actions, Use.",
        zo_strformat(SI_ITEM_SET_NAME_FORMATTER, GetItemSetName(setId)), zo_strlower(craft.name))
end

---Lists the selected item's actions afresh once an attune is pending no longer; defined with the inventory below.
local OnPendingEnded

---The game was just told to use this item: if that attunes, its set and craft are pending from now on.
---@param itemLink string
---@return table|nil mark the pending attune this made; nil where the item is no blank or the site is not known
local function MarkPending(itemLink)
    local craft = BlankCraft(itemLink)
    local setId = craft and SetAt(ASC.Data.SITES, ZonesHere(), PlaceOn, function() return true end)
    if not setId then
        return nil
    end
    local mark = { setId = setId, craftBit = craft.bit, endsAt = GetFrameTimeMilliseconds() + PENDING_MS }
    pending = mark
    zo_callLater(ASC.Guard(function()
        if pending == mark then
            pending = nil
            OnPendingEnded()
        end
    end), PENDING_MS)
    return mark
end

-- ---------------------------------------------------------------- the inventory

-- Where the game keeps the parts of a slot action (inventoryslotactions.lua, INDEX_ACTION_*).
local CALLBACK, VISIBLE, OPTIONS = 2, 4, 5

---Where the action that stops a press was last put: { list, action }; nil when never.
local stopped

---After the game has listed what can be done with the selected item: where its Use would waste a blank station,
---an action that only says so goes before it. The button runs the first action, so it is stopped; the game's own
---Use stays in the Actions menu, untouched, for a player who wants a second one. The game lists the actions
---again at every change of the bags, so this holds from the moment an attuned station arrives.
local function OnActionsListed(inventorySlot, slotActions)
    local use = slotActions:GetSlotAction(1)
    if not use or slotActions:GetRawActionName(use) ~= GetString(SI_ITEM_ACTION_USE) then
        return
    end
    local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
    if not bagId or not slotIndex then
        return
    end
    local text = WasteText(GetItemLink(bagId, slotIndex))
    if text then
        local action = {
            "Already Have This Set",
            ASC.Guard(function() ASC.Alert(text) end),
            "primary",
            [VISIBLE] = use[VISIBLE],
            [OPTIONS] = use[OPTIONS],
        }
        table.insert(slotActions.m_slotActions, 1, action)
        stopped = { list = slotActions, action = action }
    end
end

---The game has run an action of the selected item. Where that was the Use of a blank station, the next press is
---stopped from here on: the game lists the actions again only once the bags change. This runs after the game's
---function has returned, so nothing of the add-on is in the way of the item's use.
local function AfterAction(slotActions, action)
    local inventorySlot = slotActions.m_inventorySlot
    if not action or not inventorySlot or slotActions:GetRawActionName(action) ~= GetString(SI_ITEM_ACTION_USE) then
        return
    end
    local bagId, slotIndex = ZO_Inventory_GetBagAndIndex(inventorySlot)
    if bagId and slotIndex and MarkPending(GetItemLink(bagId, slotIndex)) then
        OnActionsListed(inventorySlot, slotActions)
    end
end

---The button on the selected item was pressed: it runs the first action, and none for a dead player.
local function OnPrimaryAction(slotActions)
    if not IsUnitDead("player") then
        AfterAction(slotActions, slotActions:GetSlotAction(1))
    end
end

---The action that stopped a press goes, and comes back only if the set is done by now. Only the add-on's own
---entry is touched: the game's Use behind it is the one the game made.
function OnPendingEnded()
    if stopped and stopped.list:GetSlotAction(1) == stopped.action then
        local list = stopped.list
        table.remove(list.m_slotActions, 1)
        OnActionsListed(list.m_inventorySlot, list)
    end
end

-- ---------------------------------------------------------------- the quickslot

---Takes back what a press armed; nil when nothing is armed.
local Disarm
---Takes back the pending attune of the press now down; nil when that press made none.
local Unmark

---The quickslot button goes down. The game uses the item when the button comes up, unless the wheel manager's
---HandleUpAction says the press is dealt with (bindings.xml, ACTION_BUTTON_9). So for this one press, and only
---where it would waste a blank station, HandleUpAction is answered here. Every other press runs the game's own,
---and one that attunes is pending from here on.
local function OnButtonDown(manager, wheelType)
    if wheelType ~= ZO_INTERACTIVE_WHEEL_TYPE_UTILITY then
        return
    end
    if Disarm then
        Disarm()
    end
    Unmark = nil
    if not manager.gamepad then
        return
    end
    local slot = GetCurrentQuickslot()
    if GetSlotType(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) ~= ACTION_TYPE_ITEM then
        return
    end
    local itemLink = GetSlotItemLink(slot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    local text = WasteText(itemLink)
    if not text then
        -- The binding uses the item only where action slots work, and not to close a wheel that is up.
        if ZO_ActionBar_CanUseActionSlots() and not manager:IsInteracting(wheelType) then
            local before = pending
            local mark = MarkPending(itemLink)
            Unmark = mark and function()
                if pending == mark then
                    pending = before
                end
            end
        end
        return
    end
    local before = rawget(manager, "HandleUpAction")
    Disarm = function()
        manager.HandleUpAction = before
        Disarm = nil
    end
    manager.HandleUpAction = function(self, upType, ...)
        Disarm()
        local handled = self:HandleUpAction(upType, ...)
        if handled or upType ~= ZO_INTERACTIVE_WHEEL_TYPE_UTILITY then
            return handled
        end
        ASC.Guard(ASC.Alert)(text)
        return true
    end
end

---The button was held and the wheel is up: this press uses no item, so it leaves nothing pending. What it does
---from here is the game's alone: an add-on's function in the way would make the game refuse the use of a memento
---or an ally picked there.
local function OnWheelShown()
    if Disarm then
        Disarm()
    end
    if Unmark then
        Unmark()
        Unmark = nil
    end
end

function DoubleAttune.Initialize()
    -- SecurePostHook runs the game's function as the game's; ZO_PreHook would run it inside this add-on, and the
    -- buttons it makes would be refused later.
    SecurePostHook(_G, "ZO_InventorySlot_DiscoverSlotActionsFromActionList", ASC.Guard(OnActionsListed))
    SecurePostHook(ZO_InventorySlotActions, "DoPrimaryAction", ASC.Guard(OnPrimaryAction))
    SecurePostHook(ZO_InventorySlotActions, "DoAction", ASC.Guard(AfterAction))
    SecurePostHook(INTERACTIVE_WHEEL_MANAGER, "StartInteraction", ASC.Guard(OnButtonDown))
    SecurePostHook(UTILITY_WHEEL_GAMEPAD, "ShowMenu", ASC.Guard(OnWheelShown))
end

ASC.DoubleAttune = DoubleAttune
