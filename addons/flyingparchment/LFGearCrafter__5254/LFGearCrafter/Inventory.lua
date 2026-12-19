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

local G = LFGearCrafter
local DEFAULT_MARK_COMPLETED = true

-- Match the non-set pattern order in Writs.lua, independent of the active set.
local armour = { EQUIP_TYPE_CHEST, EQUIP_TYPE_FEET, EQUIP_TYPE_HAND, EQUIP_TYPE_HEAD,
    EQUIP_TYPE_LEGS, EQUIP_TYPE_SHOULDERS, EQUIP_TYPE_WAIST }
local metal = { WEAPONTYPE_AXE, WEAPONTYPE_HAMMER, WEAPONTYPE_SWORD, WEAPONTYPE_TWO_HANDED_AXE,
    WEAPONTYPE_TWO_HANDED_HAMMER, WEAPONTYPE_TWO_HANDED_SWORD, WEAPONTYPE_DAGGER }
local wood = { WEAPONTYPE_BOW, WEAPONTYPE_SHIELD, WEAPONTYPE_FIRE_STAFF, WEAPONTYPE_FROST_STAFF,
    WEAPONTYPE_LIGHTNING_STAFF, WEAPONTYPE_HEALING_STAFF }
local jewellery = { EQUIP_TYPE_RING, EQUIP_TYPE_NECK }

-- Check the piece requested by a decoded writ against a backpack link without
-- relying on station pattern indices. The caller checks the set, tier,
-- quality, style and trait.
function G.InventoryPattern(w, link)
    if w.problem then return false end

    local index, equip = w.base, GetItemLinkEquipType(link)

    if w.skill == CRAFTING_TYPE_JEWELRYCRAFTING then
        return equip == jewellery[index]
    elseif w.skill == CRAFTING_TYPE_WOODWORKING then
        return GetItemLinkWeaponType(link) == wood[index]
    elseif w.skill == CRAFTING_TYPE_BLACKSMITHING then
        if index <= 7 then return GetItemLinkWeaponType(link) == metal[index] end

        return GetItemLinkArmorType(link) == ARMORTYPE_HEAVY and equip == armour[index - 7]
    elseif index > 8 then
        return GetItemLinkArmorType(link) == ARMORTYPE_MEDIUM and equip == armour[index - 8]
    end

    if GetItemLinkArmorType(link) ~= ARMORTYPE_LIGHT then return false end

    -- The first two light armour patterns are both chest pieces.
    if index > 2 then return equip == armour[index - 1] end

    return equip == EQUIP_TYPE_CHEST and G.IsRobe(link) == (index == 1)
end

-- Register this character's inventory markers and return the checkbox
-- definition for the shared settings panel.
function G.InitializeInventoryMarkers(settings)
    if type(settings.markCompleted) ~= "boolean" then settings.markCompleted = DEFAULT_MARK_COMPLETED end

    local apply = LibLFCrafting.MasterWrits.Register(G.masterSpec, function()
        return settings.markCompleted
    end)

    return {
        type = "checkbox", default = DEFAULT_MARK_COMPLETED,
        tooltip = "Show a green tick on sealed equipment writs when you have a matching item left after covering accepted writs.",
        getFunc = function() return settings.markCompleted end,
        setFunc = function(value)
            settings.markCompleted = value
            apply()
        end,
    }
end
