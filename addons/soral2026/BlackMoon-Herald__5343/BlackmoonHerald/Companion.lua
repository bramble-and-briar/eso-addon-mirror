-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Companion helpers: a line under the eyes before you do something your companion dislikes, a sign
-- for companion items and whether they are better, and one for a companion that waits while an assistant stands unused.
-- Rapport and experience are drawn in Frames.lua.
-- What each companion dislikes: UESP (Online:Rapport) and ESO-Hub (companion-rapport), read on
-- 2026-12-31. What the game shows too late or not at all is left out: see UNSEEN below.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local NAME = "BlackmoonHeraldCompanion"
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER

local function Clean(name) return zo_strformat("<<C:1>>", name or "") end

-- "Bastian Hallix" -> "Bastian", "Sharp-as-Night" stays.
local function FirstName(id)
    local name = Clean(GetCompanionName(id))
    return name:match("^(%S+)") or name
end

-- Dislikes --------------------------------------------------------------------------------
-- How much: 1 a little, 5 or more normal, 10 or more strongly.
-- UNSEEN, so never announced: cooking with cheese, fleeing and paying once a guard has caught you,
-- Lightbringer campfires, coffee and other food, Tales of Tribute, worn out gear, which stolen item is
-- a toy or an heirloom, lorebooks, edicts, Bloody Mara, skins, Soul Trap and the vampire quest.
local DISLIKES = {
    bastian = { steal = 5, pickpocket = 5, innocent = 25, livestock = 5 },
    mirri = { woe = 25, brotherhood = 10, insects = 1 },
    ember = { guard = 25, trespass = 10, colossus = 10, fish = 5 },
    isobel = { innocent = 10, brotherhood = 5, container = 1, trove = 1, refuge = 1 },
    ["sharp-as-night"] = { guard = 10, destroy = 5, poor = 5, outfit = 1 },
    azandar = { artaeum = 10, eyevea = 10, beggar = 10, mushroom = 1 },
    tanlorin = { woe = 10, innocent = 10, artaeum = 5, psijic = 1, beasts = 1, nirnroot = 1, mages = 1 },
    ["zerith-var"] = { hollow = 5, cadwell = 5, fence = 5, innocent = 1, feed = 1 },
}
local WHAT = {
    steal = "stealing", pickpocket = "pickpocketing", innocent = "hurting innocents", livestock = "killing livestock",
    woe = "the Blade of Woe", brotherhood = "the Dark Brotherhood", insects = "catching these insects",
    guard = "paying a guard. A fence takes your bounty too", trespass = "being seen where you may not be",
    colossus = "the Halls of Colossus", fish = "fishing", container = "stealing from containers", trove = "looting thieves troves",
    refuge = "Outlaws Refuges", destroy = "destroying things of value", poor = "robbing the poor", outfit = "outfit stations",
    artaeum = "Artaeum", eyevea = "Eyevea", beggar = "giving to beggars", mushroom = "picking mushrooms",
    psijic = "looting Psijic portals", beasts = "killing these animals", nirnroot = "picking nirnroot", mages = "the Mages Guild",
    hollow = "the Hollow City", cadwell = "Cadwell", fence = "selling stolen goods", feed = "vampires who feed",
}
-- Names of things and doors, in small letters without apostrophes.
local NAMES = {
    { "dark brotherhood sanctuary", "brotherhood" }, { "outlaws refuge", "refuge" }, { "halls of colossus", "colossus" },
    { "mages guild", "mages" }, { "hollow city", "hollow" }, { "artaeum", "artaeum" }, { "eyevea", "eyevea" },
    { "thieves trove", "trove" }, { "psijic portal", "psijic" }, { "nirnroot", "nirnroot" }, { "outfitting station", "outfit" }, { "outfit station", "outfit" },
    { "butterfly", "insects" }, { "torchbug", "insects" }, { "honey bee", "insects" },
    { "blue entoloma", "mushroom" }, { "emetic russula", "mushroom" }, { "luminous russula", "mushroom" }, { "imp stool", "mushroom" },
    { "namiras rot", "mushroom" }, { "stinkhorn", "mushroom" }, { "violet coprinus", "mushroom" }, { "white cap", "mushroom" }, { "mushroom", "mushroom" },
}
local BEASTS = { "gryphon", "indrik", "chimera" }
local POOR = {}
for _, class in pairs({ MONSTER_SOCIAL_CLASS_BEGGAR, MONSTER_SOCIAL_CLASS_LABORER, MONSTER_SOCIAL_CLASS_FISHER }) do POOR[class] = true end

local function Plain(text) return (zo_strlower(Clean(text)):gsub("'", ""):gsub("\226\128\153", "")) end

local known = {} -- plain name of a thing -> kind or false: the same few things are looked at again and again
local function KindOfName(name)
    if known[name] == nil then
        known[name] = false
        local plain = Plain(name)
        for _, entry in ipairs(NAMES) do
            if plain:find(entry[1], 1, true) then known[name] = entry[2] break end
        end
    end
    return known[name] or nil
end

local actions -- the words of the game for what the key does
local function Actions()
    if not actions then
        local function Word(number) return GetString("SI_GAMECAMERAACTIONTYPE", number) end
        actions = { talk = Word(2), fish = Word(16), steal = Word(19), stealFrom = Word(20), pickpocket = Word(21), trespass = Word(23) }
    end
    return actions
end

-- What you are about to do, by what the crosshair is on. dislikes: only these matter now.
local function AtCrosshair(dislikes)
    if dislikes.woe or dislikes.innocent or dislikes.feed then
        local has, synergy = GetCurrentSynergyInfo()
        synergy = has and Plain(synergy)
        if synergy and synergy:find("blade of woe", 1, true) then
            if dislikes.woe then return "woe" end
            if dislikes.innocent and DoesUnitExist("reticleover") and GetUnitReaction("reticleover") ~= UNIT_REACTION_HOSTILE then return "innocent" end
        elseif synergy == "feed" and dislikes.feed then
            return "feed"
        end
    end
    local words = Actions()
    local action, name, blocked = GetGameCameraInteractableActionInfo()
    if action and not blocked then
        if action == words.pickpocket then
            if dislikes.pickpocket then return "pickpocket" end
            if dislikes.poor then
                local class = select(8, GetGameCameraPickpocketingBonusInfo())
                if POOR[class] then return "poor" end
            end
        elseif action == words.steal or action == words.stealFrom then
            if dislikes.steal then return "steal" end
            if dislikes.container and action == words.stealFrom then return "container" end
        elseif action == words.trespass and dislikes.trespass then
            return "trespass"
        elseif action == words.fish and dislikes.fish then
            return "fish"
        end
        if action ~= words.talk and name and name ~= "" then
            local kind = KindOfName(name)
            if kind and dislikes[kind] then return kind end
        end
    end
    if not DoesUnitExist("reticleover") or IsUnitPlayer("reticleover") or IsUnitDead("reticleover") then return end
    if dislikes.guard and GetBounty() > 0 and IsUnitJusticeGuard("reticleover") then return "guard" end
    if action == words.talk and not blocked then
        if dislikes.fence and Plain(GetUnitCaption("reticleover")):find("fence", 1, true) then return "fence" end
        local plain = (dislikes.cadwell or dislikes.beggar) and Plain(name) or ""
        if dislikes.cadwell and plain:find("cadwell", 1, true) then return "cadwell" end
        if dislikes.beggar and plain:find("beggar", 1, true) then return "beggar" end
    end
    if not IsUnitAttackable("reticleover") then return end
    if dislikes.beasts then
        local plain = Plain(GetUnitName("reticleover"))
        for _, beast in ipairs(BEASTS) do if plain:find(beast, 1, true) then return "beasts" end end
    end
    -- Only with a weapon in the hand, else every walk through a town would show it. That somebody is
    -- an innocent shows in that one can talk to them: neutral animals can't.
    if (dislikes.innocent or dislikes.livestock) and not ArePlayerWeaponsSheathed() then
        if IsUnitLivestock("reticleover") then return dislikes.livestock and "livestock" or nil end
        if dislikes.innocent and (action == words.talk or action == words.pickpocket) and GetUnitReaction("reticleover") ~= UNIT_REACTION_HOSTILE
            and GetSetting(SETTING_TYPE_COMBAT, COMBAT_SETTING_PREVENT_ATTACKING_INNOCENTS) ~= "1" then
            return "innocent"
        end
    end
end

-- What a question of the game on the screen asks: travel to a wayshrine, or destroy something.
local TRAVEL = { "FAST_TRAVEL_CONFIRM", "RECALL_CONFIRM" }
local DESTROY = { "DESTROY_ITEM_PROMPT", "CONFIRM_DESTROY_ITEM_PROMPT", "GAMEPAD_CONFIRM_DESTROY_ITEM_PROMPT",
    "CONFIRM_DESTROY_ARMORY_ITEM_PROMPT", "GAMEPAD_CONFIRM_DESTROY_ARMORY_ITEM_PROMPT" }
local WORTH = 20 -- gold, from which on destroying counts
local destroying = 0
local function InQuestion(dislikes)
    if not ZO_Dialogs_IsShowingDialog() then return end
    if dislikes.artaeum or dislikes.eyevea or dislikes.hollow then
        for _, name in ipairs(TRAVEL) do
            local dialog = ZO_Dialogs_FindDialog(name)
            local node = dialog and dialog.data and dialog.data.nodeIndex
            if node then
                local _, place = GetFastTravelNodeInfo(node)
                local zone = GetFastTravelNodePOIIndicies(node)
                local kind = KindOfName(place or "") or zone and KindOfName(GetZoneNameByIndex(zone))
                if kind and dislikes[kind] then return kind, dialog end
            end
        end
    end
    if dislikes.destroy and destroying > WORTH then
        for _, name in ipairs(DESTROY) do
            local dialog = ZO_Dialogs_FindDialog(name)
            if dialog then return "destroy", dialog end
        end
    end
end

local line
local function ShowLine(text, dialog)
    if not text then
        if line and not line:IsHidden() then line:SetHidden(true) end
        return
    end
    if not line then
        line = WM:CreateTopLevelWindow(NAME .. "Line")
        line:SetDimensions(700, 34)
        line:SetMouseEnabled(false)
        line:SetDrawTier(DT_HIGH)
        line.text = WM:CreateControl(NAME .. "LineText", line, CT_LABEL)
        line.text:SetFont("$(BOLD_FONT)|22|thick-outline")
        line.text:SetDimensions(700, 34)
        line.text:SetAnchor(CENTER, line, CENTER, 0, 0)
        line.text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        line.text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        line.text:SetColor(1, 0.62, 0.3, 1)
        line:SetHidden(true)
    end
    if line.shown ~= text then
        line.shown = text
        line.text:SetText(text)
    end
    -- Above the crosshair, as the game writes under and beside it. Above a question, where that is a
    -- box in the middle; with a controller the questions are at the left edge.
    local host = dialog and not HUD.IsPad() and dialog or GuiRoot
    if line.host ~= host then
        line.host = host
        line:ClearAnchors()
        if host == GuiRoot then line:SetAnchor(CENTER, GuiRoot, CENTER, 0, -100) else line:SetAnchor(BOTTOM, host, TOP, 0, -14) end
    end
    if line:IsHidden() then line:SetHidden(false) end
end

local function Sentence(id, kind, much)
    return string.format("%s %s %s", FirstName(id), much >= 10 and "strongly dislikes" or much > 1 and "dislikes" or "slightly dislikes", WHAT[kind])
end

local function Look()
    if not HUD.sv.companionDislikes or not HasActiveCompanion() or IsUnitInCombat("player") then return ShowLine() end
    local id = GetActiveCompanionDefId()
    local dislikes = DISLIKES[zo_strlower(FirstName(id))] -- a companion not listed here has no warnings
    if not dislikes then return ShowLine() end
    local kind, dialog = InQuestion(dislikes)
    if not kind and not IsReticleHidden() then kind = AtCrosshair(dislikes) end
    ShowLine(kind and Sentence(id, kind, dislikes[kind]), dialog)
end

-- Better gear -----------------------------------------------------------------------------
-- Better is a higher quality in the same place, for weapons also of the same kind, or an empty
-- place that gets filled. Companion gear has no levels. With the sign for every companion item
-- it is part of that one; without it, each quality is told once per place.

local PLACES = {
    [EQUIP_TYPE_HEAD] = { EQUIP_SLOT_HEAD }, [EQUIP_TYPE_SHOULDERS] = { EQUIP_SLOT_SHOULDERS }, [EQUIP_TYPE_CHEST] = { EQUIP_SLOT_CHEST },
    [EQUIP_TYPE_HAND] = { EQUIP_SLOT_HAND }, [EQUIP_TYPE_WAIST] = { EQUIP_SLOT_WAIST }, [EQUIP_TYPE_LEGS] = { EQUIP_SLOT_LEGS },
    [EQUIP_TYPE_FEET] = { EQUIP_SLOT_FEET }, [EQUIP_TYPE_NECK] = { EQUIP_SLOT_NECK }, [EQUIP_TYPE_RING] = { EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 },
}
local HANDS = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
local WORN = BAG_COMPANION_WORN
local arrived, arrivedAt, toldGear = {}, 0, {}

local function Has(slot) return GetItemId(WORN, slot) ~= 0 end

-- The place it would improve most: slot and the quality worn there, 0 for nothing.
local function Improves(bagSlot)
    local quality = GetItemDisplayQuality(BAG_BACKPACK, bagSlot)
    local weapon = GetItemWeaponType(BAG_BACKPACK, bagSlot)
    local slots = PLACES[select(6, GetItemInfo(BAG_BACKPACK, bagSlot))]
    if weapon ~= WEAPONTYPE_NONE then
        if not Has(EQUIP_SLOT_MAIN_HAND) then
            if weapon == WEAPONTYPE_SHIELD then return end
            return EQUIP_SLOT_MAIN_HAND, 0, quality
        end
        slots = HANDS
    end
    local best, least
    for _, slot in ipairs(slots or {}) do
        if Has(slot) then
            if weapon == WEAPONTYPE_NONE or GetItemWeaponType(WORN, slot) == weapon then
                local worn = GetItemDisplayQuality(WORN, slot)
                if worn < quality and (not least or worn < least) then best, least = slot, worn end
            end
        elseif weapon == WEAPONTYPE_NONE and least ~= 0 then
            best, least = slot, 0
        end
    end
    return best, least, quality
end

-- Gear for an animal does not fit a person.
local function Fits(bagSlot)
    if not GetItemCompanionType then return true end
    local kind = GetItemCompanionType(BAG_BACKPACK, bagSlot)
    for slot = EQUIP_SLOT_ITERATION_BEGIN, EQUIP_SLOT_ITERATION_END do
        if Has(slot) then return GetItemCompanionType(WORN, slot) == kind end
    end
    return kind ~= COMPANION_TYPE_ANIMAL
end

local function Describe(bag, slot, quality, armour)
    local text = GetString("SI_ITEMDISPLAYQUALITY", quality)
    return armour and string.format("%s %s", text, zo_strlower(GetString("SI_ARMORTYPE", armour))) or text
end

-- What it is: "Epic heavy Chest, Vigorous" or "Fine Bow".
local function About(slot, quality)
    local weapon, armour, trait = GetItemWeaponType(BAG_BACKPACK, slot), GetItemArmorType(BAG_BACKPACK, slot), GetItemTrait(BAG_BACKPACK, slot)
    local text = Describe(BAG_BACKPACK, slot, quality, armour ~= ARMORTYPE_NONE and armour or nil)
    local kind = weapon ~= WEAPONTYPE_NONE and GetString("SI_WEAPONTYPE", weapon) or GetString("SI_EQUIPTYPE", (select(6, GetItemInfo(BAG_BACKPACK, slot))))
    text = string.format("%s %s", text, Clean(kind))
    return trait and trait ~= ITEM_TRAIT_TYPE_NONE and string.format("%s, %s", text, Clean(GetString("SI_ITEMTRAITTYPE", trait))) or text
end

local function Coloured(slot, quality)
    return GetItemQualityColor(quality):Colorize(Clean(GetItemName(BAG_BACKPACK, slot)))
end

local GEAR_ICON = "EsoUI/Art/Inventory/inventory_tabIcon_armor_up.dds"

-- How strong the sign is: white and green small and silent, blue plain to see, purple and above strongest.
local function Strength(quality)
    return quality >= ITEM_DISPLAY_QUALITY_ARTIFACT and 3 or quality == ITEM_DISPLAY_QUALITY_ARCANE and 2 or 1
end

-- Every piece in one sign, better: how many of them are better, nil when nobody can say.
local function TellItems(items, better, id)
    local first = items[1]
    if #items == 1 then
        local verdict = ""
        if first.place then
            verdict = first.worn == 0 and ". Fills an empty place" or string.format(". Better, %s now", GetString("SI_ITEMDISPLAYQUALITY", first.worn))
        elseif better then
            verdict = ". Not better"
        end
        HUD.Warn(Coloured(first.slot, first.quality), About(first.slot, first.quality) .. verdict, first.icon, Strength(first.quality))
        return
    end
    local best
    local top = first -- the finest of them decides how strong the sign is
    for _, item in ipairs(items) do if item.quality > top.quality then top = item end end
    for _, item in ipairs(items) do if item.place and (not best or item.quality > best.quality) then best = item end end
    local detail
    if not better then
        detail = "Look at them in your bag"
    elseif better == 0 then
        detail = "None is better than what " .. FirstName(id) .. " wears"
    elseif better == 1 then
        detail = string.format("Better for %s: %s", FirstName(id), Coloured(best.slot, best.quality))
    else
        detail = string.format("%d are better than what %s wears", better, FirstName(id))
    end
    HUD.Warn(string.format("%d companion items", #items), detail, best and best.icon or top.icon, Strength(top.quality))
end

-- Only what is better, for those who keep the game's own messages.
local function TellBetter(found, id)
    local count = #found
    if count == 0 then return end
    local item = found[1]
    local detail = string.format("%d new pieces in your bag beat what is worn now", count)
    if count == 1 then
        local name = Clean(GetItemName(BAG_BACKPACK, item.slot))
        if item.worn == 0 then
            detail = string.format("%s, for an empty place", name)
        else
            local new, old = GetItemArmorType(BAG_BACKPACK, item.slot), GetItemArmorType(WORN, item.place)
            local differs = new ~= old
            detail = string.format("%s: %s, now %s", name, Describe(BAG_BACKPACK, item.slot, item.quality, differs and new), Describe(WORN, item.place, item.worn, differs and old))
        end
    end
    HUD.Warn("Better gear for " .. FirstName(id), detail, GEAR_ICON)
end

-- Two seconds after the last piece, and after a fight: what fell together comes in one sign.
local function CheckGear()
    if not next(arrived) or GetFrameTimeSeconds() - arrivedAt < 2 or IsUnitInCombat("player") then return end
    local list = arrived
    arrived = {}
    if not HUD.sv.reminders then return end
    local id = HUD.sv.companionGear and HasActiveCompanion() and GetActiveCompanionDefId() or nil
    local items, best, better = {}, {}, 0
    for slot in pairs(list) do
        if GetItemActorCategory(BAG_BACKPACK, slot) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then
            local item = { slot = slot, quality = GetItemDisplayQuality(BAG_BACKPACK, slot), icon = GetItemInfo(BAG_BACKPACK, slot) }
            if id and Fits(slot) then item.place, item.worn = Improves(slot) end
            items[#items + 1] = item
            if item.place then
                better = better + 1
                local key = string.format("%d:%d:%d", id, item.place, GetItemWeaponType(BAG_BACKPACK, slot))
                if item.quality > (toldGear[key] or -1) then
                    toldGear[key] = item.quality
                    best[key] = item
                end
            end
        end
    end
    if #items == 0 then return end
    if HUD.sv.companionItems then return TellItems(items, id and better, id) end
    local found = {}
    for _, item in pairs(best) do found[#found + 1] = item end
    TellBetter(found, id)
end

-- Taken out of a bank, or off the companion: no news.
local function IsMoved()
    local talk = GetInteractionType()
    return IsBankOpen() or talk == INTERACTION_GUILDBANK or talk == INTERACTION_COMPANION_MENU
end

local function OnNewItem(_, _, slot, isNew)
    if not isNew or not (HUD.sv.companionItems or HUD.sv.companionGear) or IsMoved() then return end
    if GetItemActorCategory(BAG_BACKPACK, slot) ~= GAMEPLAY_ACTOR_CATEGORY_COMPANION then return end
    arrived[slot], arrivedAt = true, GetFrameTimeSeconds()
end

-- The game's own lines at the edge of the screen, left out where ours show the same. A new level
-- of the companion is announced elsewhere in the game, and stays.
local function Hook(history, name, rule)
    if type(history[name]) == "function" then ZO_PreHook(history, name, rule) end
end

local function QuietGame()
    for _, history in pairs({ LOOT_HISTORY_KEYBOARD or false, LOOT_HISTORY_GAMEPAD or false }) do
        if type(history) == "table" then
            Hook(history, "OnCompanionExperienceGainUpdate", function()
                return HUD.sv.frames and HUD.sv.companionXp and HUD.sv.companionXpQuiet and true or false
            end)
            Hook(history, "OnNewItemReceived", function(_, link, _, _, lootType)
                return HUD.sv.companionItems and HUD.sv.reminders and lootType == LOOT_TYPE_ITEM and not IsMoved()
                    and GetItemLinkActorCategory(link) == GAMEPLAY_ACTOR_CATEGORY_COMPANION or false
            end)
        end
    end
end

-- An assistant takes the companion's place --------------------------------------------------
-- Once per call of an assistant: when nobody used it for five minutes, out of a fight.

local UNUSED = 300
local companion, seenAt -- who was with you, and when last
local out               -- the assistant that stands there: { id, usedAt, waiting = the companion, told }

local function Assistant()
    local now, id = GetFrameTimeSeconds(), GetActiveCollectibleByType(COLLECTIBLE_CATEGORY_TYPE_ASSISTANT, PLAYER)
    if HasActiveCompanion() then companion, seenAt = GetActiveCompanionDefId(), now end
    if not id or id == 0 then
        if out then companion, seenAt, out = out.waiting, now, nil end
        -- Sent away by hand, not by an assistant: some seconds, as the two may not change at once.
        if companion and now - seenAt > 10 then companion = nil end
        return
    end
    if not out then
        out = { usedAt = now, waiting = companion }
    elseif out.id ~= id then
        out.usedAt = now -- another assistant took over: still the same absence
    end
    out.id = id
    if HasActiveCompanion() then out.waiting, out.usedAt = GetActiveCompanionDefId(), now end
    if IsInteractingWithMyAssistant() then out.usedAt = now end
    if out.told or not out.waiting or now - out.usedAt < UNUSED or IsUnitInCombat("player") then return end
    out.told = true
    if not HUD.sv.companionCall or not HUD.sv.reminders then return end
    HUD.Warn("Call " .. FirstName(out.waiting) .. " back?", string.format("%s was not used for 5 minutes", Clean(GetCollectibleName(id))),
        GetCollectibleIcon(GetCompanionCollectibleId(out.waiting)))
end

-- ------------------------------------------------------------------------------------------

function HUD.InitCompanion()
    HUD.sv.companionError = nil
    QuietGame()
    EM:RegisterForUpdate(NAME .. "Look", 150, HUD.Guarded("companionError", nil, Look))
    EM:RegisterForUpdate(NAME .. "Slow", 1000, HUD.Guarded("companionError", nil, function()
        Assistant()
        CheckGear()
    end))
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, HUD.Guarded("companionError", nil, OnNewItem))
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EM:RegisterForEvent(NAME, EVENT_MOUSE_REQUEST_DESTROY_ITEM, HUD.Guarded("companionError", nil, function(_, bag, slot, count)
        if not count or count == 0 then count = GetSlotStackSize(bag, slot) end -- the whole stack
        destroying = GetItemSellValueWithBonuses(bag, slot) * count
    end))
end
