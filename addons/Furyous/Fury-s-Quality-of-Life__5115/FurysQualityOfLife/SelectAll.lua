-- Fury's Quality of Life - Deconstruct select all
-- A button next to the big item slot on every deconstruct screen of the keyboard interface:
-- blacksmithing, clothing, woodworking and jewelry stations, the enchanting table (extraction)
-- and the deconstruct-anything screen that assistants such as Giladil the Ragpicker open. One
-- click puts every item of the list on screen into the slot, through the game's own "add this
-- item" call, so the game's limits and its confirm pop-up stay in charge. It only selects:
-- nothing is deconstructed until the player presses the game's Deconstruct key.
-- 2026.12.13.01: Refine all on the Refine tab of the four smithing stations, a tick per screen,
-- six more kinds of item to leave out, best quality per kind (gear, jewelry, glyphs) and an
-- optional chat line with links of what went in.

local QOL = FurysQualityOfLife

local QUALITY_NAMES = {
    [ITEM_FUNCTIONAL_QUALITY_NORMAL] = GetString(SI_ITEMQUALITY1),
    [ITEM_FUNCTIONAL_QUALITY_MAGIC] = GetString(SI_ITEMQUALITY2),
    [ITEM_FUNCTIONAL_QUALITY_ARCANE] = GetString(SI_ITEMQUALITY3),
    [ITEM_FUNCTIONAL_QUALITY_ARTIFACT] = GetString(SI_ITEMQUALITY4),
    [ITEM_FUNCTIONAL_QUALITY_LEGENDARY] = GetString(SI_ITEMQUALITY5),
}
QOL.QUALITY_NAMES = QUALITY_NAMES

local GLYPH_TYPES = {
    [ITEMTYPE_GLYPH_ARMOR] = true,
    [ITEMTYPE_GLYPH_WEAPON] = true,
    [ITEMTYPE_GLYPH_JEWELRY] = true,
}

-- Why an item is left out, in the order the chat line lists them.
-- 2026.12.17.01: "intricate" and "ornate" became part of Traits to keep ("trait:<key>" reasons,
-- listed after these with the names of the traits).
local REASONS = { "locked", "saver", "uncollected", "set", "research", "crafted", "armory",
    "tradeable", "bound", "retraited", "reconstructed", "extraction", "quality" }

-- 2026.12.17.01: Traits to keep. One entry per trait name; armor, weapon and jewelry traits that
-- share a name (Nirnhoned, Infused, Training, Intricate, Ornate) are one. 2026.12.17.02: no companion
-- traits (Albert: companion gear can't be deconstructed).
-- The key is what is saved (sv.keepTraits[key] = true), so it never depends on the game's language.
local TRAITS = {
    Arcane = { ITEM_TRAIT_TYPE_JEWELRY_ARCANE },
    Bloodthirsty = { ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY },
    Charged = { ITEM_TRAIT_TYPE_WEAPON_CHARGED },
    Decisive = { ITEM_TRAIT_TYPE_WEAPON_DECISIVE },
    Defending = { ITEM_TRAIT_TYPE_WEAPON_DEFENDING },
    Divines = { ITEM_TRAIT_TYPE_ARMOR_DIVINES },
    Harmony = { ITEM_TRAIT_TYPE_JEWELRY_HARMONY },
    Healthy = { ITEM_TRAIT_TYPE_JEWELRY_HEALTHY },
    Impenetrable = { ITEM_TRAIT_TYPE_ARMOR_IMPENETRABLE },
    Infused = { ITEM_TRAIT_TYPE_ARMOR_INFUSED, ITEM_TRAIT_TYPE_WEAPON_INFUSED, ITEM_TRAIT_TYPE_JEWELRY_INFUSED },
    Intricate = { ITEM_TRAIT_TYPE_ARMOR_INTRICATE, ITEM_TRAIT_TYPE_WEAPON_INTRICATE, ITEM_TRAIT_TYPE_JEWELRY_INTRICATE },
    Invigorating = { ITEM_TRAIT_TYPE_ARMOR_PROSPEROUS },   -- the game's old name for it
    Nirnhoned = { ITEM_TRAIT_TYPE_ARMOR_NIRNHONED, ITEM_TRAIT_TYPE_WEAPON_NIRNHONED },
    Ornate = { ITEM_TRAIT_TYPE_ARMOR_ORNATE, ITEM_TRAIT_TYPE_WEAPON_ORNATE, ITEM_TRAIT_TYPE_JEWELRY_ORNATE },
    Powered = { ITEM_TRAIT_TYPE_WEAPON_POWERED },
    Precise = { ITEM_TRAIT_TYPE_WEAPON_PRECISE },
    Protective = { ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE },
    Reinforced = { ITEM_TRAIT_TYPE_ARMOR_REINFORCED },
    Robust = { ITEM_TRAIT_TYPE_JEWELRY_ROBUST },
    Sharpened = { ITEM_TRAIT_TYPE_WEAPON_SHARPENED },
    Sturdy = { ITEM_TRAIT_TYPE_ARMOR_STURDY },
    Swift = { ITEM_TRAIT_TYPE_JEWELRY_SWIFT },
    Training = { ITEM_TRAIT_TYPE_ARMOR_TRAINING, ITEM_TRAIT_TYPE_WEAPON_TRAINING },
    Triune = { ITEM_TRAIT_TYPE_JEWELRY_TRIUNE },
    ["Well-fitted"] = { ITEM_TRAIT_TYPE_ARMOR_WELL_FITTED },
}
local TRAIT_KEY = {}    -- the game's trait type -> key
for key, types in pairs(TRAITS) do
    for _, traitType in ipairs(types) do TRAIT_KEY[traitType] = key end
end

-- the name the game shows for a key's trait, in the game's language
local function TraitName(key)
    local name = GetString("SI_ITEMTRAITTYPE", TRAITS[key][1])
    if name == "" then return key end
    return zo_strformat("<<1>>", name)
end
QOL.TraitName = TraitName

-- the keys A-Z by the name the game shows, for the settings list
function QOL.TraitKeys()
    local keys = {}
    for key in pairs(TRAITS) do keys[#keys + 1] = key end
    table.sort(keys, function(a, b) return TraitName(a) < TraitName(b) end)
    return keys
end

local JEWELRY_SLOTS = {
    [EQUIP_TYPE_NECK] = true,
    [EQUIP_TYPE_RING] = true,
}

-- 2026.12.13.01: best quality per kind. Jewelry and glyphs follow the gear setting until they
-- are set on their own, so nothing changes for anyone who used Select all before.
function QOL.BestQuality(kind)
    local sv = QOL.SV()
    if kind == "jewelry" and sv.maxQualityJewelry then return sv.maxQualityJewelry end
    if kind == "glyph" and sv.maxQualityGlyphs then return sv.maxQualityGlyphs end
    return sv.maxQuality
end

-- One count phrase per reason: { several-items text, one-item text (only where English differs) }.
local REASON_TEXT = {
    locked = { SI_FURYSQUALITYOFLIFE_N_LOCKED_ITEMS, SI_FURYSQUALITYOFLIFE_N1_LOCKED_ITEM },
    saver = { SI_FURYSQUALITYOFLIFE_N_PROTECTED_BY_YOUR_ITEM_SAVER_ADDON },
    uncollected = { SI_FURYSQUALITYOFLIFE_N_SET_PIECES_NOT_COLLECTED_YET, SI_FURYSQUALITYOFLIFE_N1_SET_PIECE_NOT_COLLECTED_YET },
    set = { SI_FURYSQUALITYOFLIFE_N_SET_ITEMS, SI_FURYSQUALITYOFLIFE_N1_SET_ITEM },
    research = { SI_FURYSQUALITYOFLIFE_N_WITH_A_TRAIT_TO_RESEARCH },
    crafted = { SI_FURYSQUALITYOFLIFE_N_CRAFTED_ITEMS, SI_FURYSQUALITYOFLIFE_N1_CRAFTED_ITEM },
    armory = { SI_FURYSQUALITYOFLIFE_N_IN_AN_ARMORY_BUILD },
    tradeable = { SI_FURYSQUALITYOFLIFE_N_YOU_CAN_STILL_TRADE_WITH_YOUR_GROUP },
    bound = { SI_FURYSQUALITYOFLIFE_N_BOUND_ITEMS, SI_FURYSQUALITYOFLIFE_N1_BOUND_ITEM },
    retraited = { SI_FURYSQUALITYOFLIFE_N_RETRAITED },
    reconstructed = { SI_FURYSQUALITYOFLIFE_N_RECONSTRUCTED },
    extraction = { SI_FURYSQUALITYOFLIFE_N_WHOSE_CRAFT_S_EXTRACTION_PASSIVE_ISN_T_MAXED },
    quality = { SI_FURYSQUALITYOFLIFE_N_BETTER_THAN_YOUR_BEST_QUALITY },
}

local function ReasonText(reason, n)
    local ids = REASON_TEXT[reason] or REASON_TEXT.quality
    if n == 1 and ids[2] then return GetString(ids[2]) end
    return zo_strformat(GetString(ids[1]), tostring(n))
end

-- FCO ItemSaver and Item Saver are other people's addons and may not be installed. Neither is
-- needed: when one is running, what it protects from deconstruction is left alone.
local function SaverProtects(bag, slot, isGlyph)
    if FCOIS ~= nil then
        if isGlyph then
            if FCOIS.IsEnchantingExtractionLocked(bag, slot) then return true end
        elseif FCOIS.IsDeconstructionLocked(bag, slot) then
            return true
        end
    end
    if ItemSaver_IsItemSaved ~= nil and ItemSaver_IsItemSaved(bag, slot) then return true end
    return false
end

-- nil when the item may be selected, else one of REASONS.
local function LeftOutBecause(bag, slot)
    local sv = QOL.SV()
    if IsItemPlayerLocked(bag, slot) then return "locked" end
    local isGlyph = GLYPH_TYPES[GetItemType(bag, slot)] == true
    if SaverProtects(bag, slot, isGlyph) then return "saver" end

    if isGlyph then
        -- 2026.12.22.01: glyphs made by a player (writ glyphs) stay out too, like crafted gear
        if not sv.takeCrafted and IsItemLinkCrafted(GetItemLink(bag, slot)) then return "crafted" end
    else
        local link = GetItemLink(bag, slot)
        if GetItemLinkSetInfo(link, false) then
            if not sv.takeUncollected and IsItemLinkSetCollectionPiece(link)
                and not IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(link)) then
                return "uncollected"
            end
            if not sv.takeSets then return "set" end
        end
        if not sv.takeResearch and GetItemTraitInformation(bag, slot) == ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED then
            return "research"
        end
        if not sv.takeCrafted and IsItemLinkCrafted(link) then return "crafted" end
        if not sv.takeArmory and IsItemInArmory(bag, slot) then return "armory" end
        -- 2026.12.13.01: six more kinds to leave out; all start off (picked up, as before)
        if sv.skipTradeable and IsItemBoPAndTradeable(bag, slot) then return "tradeable" end
        if sv.skipBound and IsItemBound(bag, slot) then return "bound" end
        local info = GetItemTraitInformation(bag, slot)
        if sv.skipRetraited and info == ITEM_TRAIT_INFORMATION_RETRAITED then return "retraited" end
        if sv.skipReconstructed and info == ITEM_TRAIT_INFORMATION_RECONSTRUCTED then return "reconstructed" end
        -- 2026.12.17.01: Traits to keep (nothing ticked = nothing left out, as before)
        local keep = sv.keepTraits
        if keep then
            local key = TRAIT_KEY[GetItemTrait(bag, slot)]
            if key and keep[key] then return "trait:" .. key end
        end
    end

    local kind = "gear"
    if isGlyph then
        kind = "glyph"
    elseif JEWELRY_SLOTS[GetItemEquipType(bag, slot)] then
        kind = "jewelry"
    end
    if GetItemFunctionalQuality(bag, slot) > QOL.BestQuality(kind) then return "quality" end
    return nil
end
QOL.LeftOutBecause = LeftOutBecause

-- 2026.12.13.05 (auto deconstruct): "gear", "jewelry" or "glyph", and the words for what was left out.
function QOL.ItemKind(bag, slot)
    if GLYPH_TYPES[GetItemType(bag, slot)] then return "glyph" end
    if JEWELRY_SLOTS[GetItemEquipType(bag, slot)] then return "jewelry" end
    return "gear"
end

function QOL.LeftOutText(left)
    local parts = {}
    for _, reason in ipairs(REASONS) do
        if left[reason] then parts[#parts + 1] = ReasonText(reason, left[reason]) end
    end
    -- 2026.12.17.01: Traits to keep, one count per trait, A-Z: "2 Ornate, 1 Nirnhoned (traits you keep)"
    local traits = {}
    for reason, n in pairs(left) do
        local key = reason:match("^trait:(.+)$")
        if key then traits[#traits + 1] = { name = TraitName(key), n = n } end
    end
    if #traits > 0 then
        table.sort(traits, function(a, b) return a.name < b.name end)
        local words = {}
        for i, t in ipairs(traits) do words[i] = t.n .. " " .. t.name end
        local id = #traits > 1 and SI_FURYSQUALITYOFLIFE_TRAITS_LIST_TRAITS_YOU_KEEP or SI_FURYSQUALITYOFLIFE_TRAITS_LIST_TRAIT_YOU_KEEP
        parts[#parts + 1] = zo_strformat(GetString(id), table.concat(words, ", "))
    end
    return table.concat(parts, ", ")
end

------------------------------------------------------------------------------
-- The three places. `panel` is the game's object that owns the list (panel.inventory.list),
-- the big slot (panel.extractionSlot) and AddItemToCraft.
------------------------------------------------------------------------------
local function StationPanel() return SMITHING.deconstructionPanel end
local function AssistantPanel() return UNIVERSAL_DECONSTRUCTION.deconstructionPanel end
local function EnchantingPanel() return ENCHANTING end
local function RefinePanel() return SMITHING.refinementPanel end

-- 2026.12.13.01: which station is open decides whether the station buttons show (a tick each).
local STATION_TICKS = {
    [CRAFTING_TYPE_BLACKSMITHING] = "atBlacksmith",
    [CRAFTING_TYPE_CLOTHIER] = "atClothier",
    [CRAFTING_TYPE_WOODWORKING] = "atWoodworking",
    [CRAFTING_TYPE_JEWELRYCRAFTING] = "atJewelry",
}

local function StationTicked()
    local field = STATION_TICKS[GetCraftingInteractionType()]
    return field == nil or QOL.SV()[field] ~= false
end

-- `switch` turns the place's buttons on, `ticked` says whether this screen is ticked.
local places = {
    { id = "Stations", panel = StationPanel, gap = 40, switch = "selectAll", ticked = StationTicked },
    { id = "Assistant", panel = AssistantPanel, gap = 40, switch = "selectAll",
      ticked = function() return QOL.SV().atAssistant ~= false end },
    -- the enchanting slot sits in a wide ring of art, so the button stands further left
    { id = "Enchanting", panel = EnchantingPanel, gap = 100, switch = "selectAll",
      ticked = function() return QOL.SV().atEnchanting ~= false end },
    -- 2026.12.13.01: Refine all; raw materials go in 10 at a time, so the game's limit is 10 times larger
    -- 2026.12.13.03: its own settings box; shows at all four stations, no screen ticks
    { id = "Refine", panel = RefinePanel, gap = 40, switch = "refineAll", ticked = function() return true end,
      refine = true, label = GetString(SI_FURYSQUALITYOFLIFE_REFINE_ALL) },
}

-- 2026.12.13.01: with its switch on, a chat line (or a few) with a link of each item that went in.
local LINKS_PER_LINE = 8
local function ListLinks(links)
    if not QOL.SV().listSelected or #links == 0 then return end
    for first = 1, #links, LINKS_PER_LINE do
        local line = {}
        for i = first, zo_min(first + LINKS_PER_LINE - 1, #links) do line[#line + 1] = links[i] end
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_SELECTED_LINKS), table.concat(line, " ")))
    end
end

-- `refill` is true when the slot is filled again by itself after a deconstruct. Returns how
-- many items were added.
local function SelectAll(place, refill)
    if ZO_CraftingUtils_IsPerformingCraftProcess() then return 0 end
    local panel = place.panel()
    local slot = panel.extractionSlot

    -- the list as it is on screen: the tab, the sort order and "include banked items" all count
    local items = {}
    for _, entry in ipairs(ZO_ScrollList_GetDataList(panel.inventory.list)) do
        items[#items + 1] = entry.data
    end

    local inSlot, turns = slot:GetNumItems(), 0
    if inSlot > 0 then turns = slot:GetStackCount() end
    local added, waiting, leftTotal, left, links = 0, 0, 0, {}, {}
    local perTurn = 1
    if place.refine then perTurn = GetRequiredSmithingRefinementStackSize() end
    local maxTurns = MAX_ITERATIONS_PER_DECONSTRUCTION * perTurn

    for _, data in ipairs(items) do
        local bag, index = data.bagId, data.slotIndex
        if not slot:ContainsBagAndSlot(bag, index) then
            local reason
            if place.refine then
                -- raw materials: only the lock counts, and a stack too small to refine stays out
                if IsItemPlayerLocked(bag, index) then reason = "locked" end
            else
                reason = LeftOutBecause(bag, index)
            end
            local stack = zo_max(1, data.stackCount)
            if place.refine and not reason and not panel:CanItemBeAddedToCraft(bag, index) then
                -- fewer than the game needs for one refine: not an item to list or count
            elseif reason then
                left[reason] = (left[reason] or 0) + 1
                leftTotal = leftTotal + 1
            elseif inSlot >= MAX_ITEM_SLOTS_PER_DECONSTRUCTION then
                waiting = waiting + 1
            elseif inSlot > 0 and turns + stack > maxTurns then
                -- the game's own limit on how much one go may hold; a smaller stack may still fit
                waiting = waiting + 1
            else
                panel:AddItemToCraft(bag, index)
                if slot:ContainsBagAndSlot(bag, index) then
                    added = added + 1
                    inSlot = inSlot + 1
                    turns = turns + stack
                    links[#links + 1] = GetItemLink(bag, index, LINK_STYLE_BRACKETS)
                else
                    waiting = waiting + 1
                end
            end
        end
    end

    if refill then
        -- a refill only speaks when it put something in the slot
        if added > 0 then
            local more = ""
            if waiting > 0 then more = " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_N_MORE_AFTER_THESE), tostring(waiting)) end
            QOL.Msg((added == 1 and GetString(SI_FURYSQUALITYOFLIFE_NEXT_BATCH_1_ITEM_SELECTED) or zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NEXT_BATCH_N_ITEMS_SELECTED), tostring(added))) .. more)
            ListLinks(links)
        end
        return added
    end

    if added == 0 and waiting == 0 and leftTotal == 0 then
        if inSlot > 0 then
            QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_EVERYTHING_IN_THIS_LIST_IS_ALREADY))
        else
            QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NOTHING_TO_SELECT_IN_THIS_LIST))
        end
        return 0
    end

    local text = GetString(SI_FURYSQUALITYOFLIFE_NOTHING_NEW_SELECTED)
    if added > 0 then
        if place.refine then
            text = added == 1 and GetString(SI_FURYSQUALITYOFLIFE_SELECTED_1_KIND_OF_RAW_MATERIAL) or zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_SELECTED_N_KINDS_OF_RAW_MATERIAL), tostring(added))
        else
            text = added == 1 and GetString(SI_FURYSQUALITYOFLIFE_SELECTED_1_ITEM) or zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_SELECTED_N_ITEMS), tostring(added))
        end
    end
    if leftTotal > 0 then
        text = text .. " " .. zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_LEFT_OUT_N_LIST), tostring(leftTotal), QOL.LeftOutText(left))
    end
    if waiting > 0 then
        -- one whole sentence per case: refine, keep the slot filled, or select again
        local ids = place.refine and { SI_FURYSQUALITYOFLIFE_N1_MORE_IS_WAITING_REFINE, SI_FURYSQUALITYOFLIFE_N_MORE_ARE_WAITING_REFINE }
            or QOL.SV().keepFilled and { SI_FURYSQUALITYOFLIFE_N1_MORE_IS_WAITING_NEXT_BATCH_FOLLOWS, SI_FURYSQUALITYOFLIFE_N_MORE_ARE_WAITING_NEXT_BATCH_FOLLOWS }
            or { SI_FURYSQUALITYOFLIFE_N1_MORE_IS_WAITING_SELECT_ALL_AGAIN, SI_FURYSQUALITYOFLIFE_N_MORE_ARE_WAITING_SELECT_ALL_AGAIN }
        if waiting == 1 then
            text = text .. " " .. zo_strformat(GetString(ids[1]), tostring(MAX_ITEM_SLOTS_PER_DECONSTRUCTION))
        else
            text = text .. " " .. zo_strformat(GetString(ids[2]), tostring(waiting), tostring(MAX_ITEM_SLOTS_PER_DECONSTRUCTION))
        end
    end
    QOL.Msg(text)
    if not place.refine then ListLinks(links) end
    return added
end

-- Keep the slot filled: after Select all, every deconstruct is followed by the next batch,
-- until the list is empty, Select none is clicked or the station is closed.
local keepFilling = nil   -- the place whose slot is being kept filled

local function Refill()
    local place = keepFilling
    if not place or not QOL.SV().keepFilled or place.button:IsHidden() then
        keepFilling = nil
        return
    end
    if place.panel().extractionSlot:GetNumItems() > 0 then return end   -- the deconstruct did not go through
    if SelectAll(place, true) == 0 then keepFilling = nil end
end

local function ClickSelectAll(place)
    local added = SelectAll(place, false)
    if QOL.SV().keepFilled and added > 0 and not place.refine then
        keepFilling = place
    end
end

-- Empties the slot again, the same as the game's own "Remove all" key.
local function SelectNone(place)
    if ZO_CraftingUtils_IsPerformingCraftProcess() then return end
    keepFilling = nil
    place.panel():ClearSelections()
end

------------------------------------------------------------------------------
-- The buttons: Select all and, under it, Select none
------------------------------------------------------------------------------
local NONE_TIP = GetString(SI_FURYSQUALITYOFLIFE_TAKES_EVERY_ITEM_OUT_OF_THE)

local function TipText()
    local sv = QOL.SV()
    local skips = { GetString(SI_FURYSQUALITYOFLIFE_ITEMS_YOU_LOCKED), GetString(SI_FURYSQUALITYOFLIFE_ITEMS_YOUR_ITEM_SAVER_ADDON_PROTECTS) }
    if not sv.takeSets then
        skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_SET_ITEMS)
    elseif not sv.takeUncollected then
        skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_SET_PIECES_YOU_HAVE_NOT_COLLECTED)
    end
    if not sv.takeResearch then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_GEAR_WITH_A_TRAIT_YOU_CAN) end
    if not sv.takeCrafted then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR) end
    if not sv.takeArmory then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_GEAR_IN_AN_ARMORY_BUILD) end
    if sv.skipTradeable then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_GEAR_YOU_CAN_STILL_TRADE_WITH) end
    if sv.skipBound then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_BOUND_GEAR) end
    if sv.skipRetraited then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_RETRAITED_GEAR) end
    if sv.skipReconstructed then skips[#skips + 1] = GetString(SI_FURYSQUALITYOFLIFE_RECONSTRUCTED_GEAR) end
    local kept = {}
    for _, key in ipairs(QOL.TraitKeys()) do
        if sv.keepTraits and sv.keepTraits[key] then kept[#kept + 1] = TraitName(key) end
    end
    if #kept > 0 then skips[#skips + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_GEAR_WITH_A_TRAIT_YOU_KEEP_LIST), table.concat(kept, ", ")) end
    local kinds = { { "gear", SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_BETTER_THAN_QUALITY }, { "jewelry", SI_FURYSQUALITYOFLIFE_JEWELRY_BETTER_THAN_QUALITY }, { "glyph", SI_FURYSQUALITYOFLIFE_GLYPHS_BETTER_THAN_QUALITY } }
    for _, k in ipairs(kinds) do
        local best = QOL.BestQuality(k[1])
        if best < ITEM_FUNCTIONAL_QUALITY_LEGENDARY then
            skips[#skips + 1] = zo_strformat(GetString(k[2]), QUALITY_NAMES[best])
        end
    end
    local id = sv.keepFilled and SI_FURYSQUALITYOFLIFE_PUTS_EVERY_ITEM_INTO_THE_SLOT_KEEP_FILLED or SI_FURYSQUALITYOFLIFE_PUTS_EVERY_ITEM_INTO_THE_SLOT_LEAVES_OUT
    return zo_strformat(GetString(id), tostring(MAX_ITEM_SLOTS_PER_DECONSTRUCTION), table.concat(skips, ", "))
end

local REFINE_TIP = GetString(SI_FURYSQUALITYOFLIFE_PUTS_EVERY_RAW_MATERIAL_YOU_HAVE_ENOUGH) 

local function MakeButton(place)
    local slotControl = place.panel().extractionSlot.control
    local button = WINDOW_MANAGER:CreateControlFromVirtual("FurysQualityOfLife_SelectAll" .. place.id,
        slotControl:GetParent(), "ZO_DefaultButton")
    button:SetDimensions(150, 30)
    button:SetAnchor(RIGHT, slotControl, LEFT, -place.gap, -18)
    button:SetText(place.label or GetString(SI_FURYSQUALITYOFLIFE_SELECT_ALL))
    button:SetHandler("OnClicked", function() ClickSelectAll(place) end)
    QOL.Theme.SkinButton(button)   -- 1.0.17: the Fury Night button look
    if place.refine then
        QOL.Theme.Tip(button, REFINE_TIP)
    else
        QOL.Theme.Tip(button, TipText)
    end
    button:SetHidden(true)
    place.button = button

    local none = WINDOW_MANAGER:CreateControlFromVirtual("FurysQualityOfLife_SelectNone" .. place.id,
        slotControl:GetParent(), "ZO_DefaultButton")
    none:SetDimensions(150, 30)
    none:SetAnchor(TOP, button, BOTTOM, 0, 6)
    none:SetText(GetString(SI_FURYSQUALITYOFLIFE_SELECT_NONE))
    none:SetHandler("OnClicked", function() SelectNone(place) end)
    QOL.Theme.SkinButton(none)
    QOL.Theme.Tip(none, NONE_TIP)
    none:SetHidden(true)
    place.none = none
end

local built, listening = false, false
local OnCraftStarted, OnCraftStopped

-- 1.0.29 (ESOUI best practice, Baertram): the two crafting listeners run only while a
-- deconstruct screen with our buttons is open, and stop the moment it closes. The buttons
-- tell us: they are on screen only on those screens and only while the switch is on.
local function Listen(on)
    if on == listening then return end
    listening = on
    if on then
        CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStarted", OnCraftStarted)
        CALLBACK_MANAGER:RegisterCallback("CraftingAnimationsStopped", OnCraftStopped)
    else
        CALLBACK_MANAGER:UnregisterCallback("CraftingAnimationsStarted", OnCraftStarted)
        CALLBACK_MANAGER:UnregisterCallback("CraftingAnimationsStopped", OnCraftStopped)
        keepFilling = nil   -- the screen closed: stop keeping the slot filled
    end
end

local function OnScreen(place, shown)
    place.onScreen = shown
    local any = false
    for _, p in ipairs(places) do
        if p.onScreen then any = true end
    end
    Listen(any)
end

-- 1.0.28: the buttons are made the first time the switch is turned on.
local function Build()
    built = true
    for _, place in ipairs(places) do
        MakeButton(place)
        place.button:SetHandler("OnEffectivelyShown", function() OnScreen(place, true) end, QOL.name)
        place.button:SetHandler("OnEffectivelyHidden", function() OnScreen(place, false) end, QOL.name)
    end
end

-- Shows the buttons only while their switch is on and their screen is ticked.
local stationEvent = false

local function ShowButtons()
    local sv = QOL.SV()
    for _, place in ipairs(places) do
        local hidden = not sv[place.switch] or not place.ticked()
        if hidden and keepFilling == place then keepFilling = nil end
        place.button:SetHidden(hidden)
        place.none:SetHidden(hidden)
    end
end

function QOL.RefreshSelectAll()
    local sv = QOL.SV()
    local any = sv.selectAll or sv.refineAll
    if not built then
        if not any then return end
        Build()
    end
    -- 2026.12.13.01: the station ticks are read each time a station opens, only while a switch is on
    if any ~= stationEvent then
        stationEvent = any
        if any then
            EVENT_MANAGER:RegisterForEvent(QOL.name .. "SelectAllStation", EVENT_CRAFTING_STATION_INTERACT, ShowButtons)
        else
            EVENT_MANAGER:UnregisterForEvent(QOL.name .. "SelectAllStation", EVENT_CRAFTING_STATION_INTERACT)
        end
    end
    ShowButtons()
end

local function SetButtonsEnabled(enabled)
    for _, place in ipairs(places) do
        place.button:SetEnabled(enabled)
        place.none:SetEnabled(enabled)
    end
end
function OnCraftStarted() SetButtonsEnabled(false) end
function OnCraftStopped()
    SetButtonsEnabled(true)
    -- a moment for the game to take the deconstructed items out of the list
    if keepFilling then zo_callLater(Refill, 400) end
end

-- The key binding and /qol select: the same as a click on the button that is on screen.
function QOL.SelectAllKey()
    if not built then return end
    for _, place in ipairs(places) do
        if place.onScreen then
            ClickSelectAll(place)
            return
        end
    end
end

function QOL.InitSelectAll()
    QOL.RefreshSelectAll()
end
