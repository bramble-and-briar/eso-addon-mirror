-- Trait Research Pro
-- Uses FCO ItemSaver's research icon to mark items whose traits you want to research,
-- removes the mark from items whose trait is already known or currently being researched,
-- and (optionally) auto-researches marked items when you open a crafting station.

TraitResearchPro = TraitResearchPro or {}
local TRP = TraitResearchPro

TRP.name        = "TraitResearchPro"
TRP.displayName = "Trait Research Pro"
TRP.version     = "1.2.3"

local PREFIX = "|c3FA9F5[Trait Research Pro]|r "

local CRAFT_TYPES = {
    CRAFTING_TYPE_BLACKSMITHING,
    CRAFTING_TYPE_CLOTHIER,
    CRAFTING_TYPE_WOODWORKING,
    CRAFTING_TYPE_JEWELRYCRAFTING,
}

local IS_RESEARCH_CRAFT = {}
for _, ct in ipairs(CRAFT_TYPES) do IS_RESEARCH_CRAFT[ct] = true end

---------------------------------------------------------------------------
-- Traits and item categories
---------------------------------------------------------------------------
TRP.TRAITS = {
    weapon = {
        ITEM_TRAIT_TYPE_WEAPON_POWERED,
        ITEM_TRAIT_TYPE_WEAPON_CHARGED,
        ITEM_TRAIT_TYPE_WEAPON_PRECISE,
        ITEM_TRAIT_TYPE_WEAPON_INFUSED,
        ITEM_TRAIT_TYPE_WEAPON_DEFENDING,
        ITEM_TRAIT_TYPE_WEAPON_TRAINING,
        ITEM_TRAIT_TYPE_WEAPON_SHARPENED,
        ITEM_TRAIT_TYPE_WEAPON_DECISIVE,
        ITEM_TRAIT_TYPE_WEAPON_NIRNHONED,
    },
    armor = {
        ITEM_TRAIT_TYPE_ARMOR_STURDY,
        ITEM_TRAIT_TYPE_ARMOR_IMPENETRABLE,
        ITEM_TRAIT_TYPE_ARMOR_REINFORCED,
        ITEM_TRAIT_TYPE_ARMOR_WELL_FITTED,
        ITEM_TRAIT_TYPE_ARMOR_TRAINING,
        ITEM_TRAIT_TYPE_ARMOR_INFUSED,
        ITEM_TRAIT_TYPE_ARMOR_PROSPEROUS, -- "Invigorating" in game
        ITEM_TRAIT_TYPE_ARMOR_DIVINES,
        ITEM_TRAIT_TYPE_ARMOR_NIRNHONED,
    },
    jewelry = {
        ITEM_TRAIT_TYPE_JEWELRY_ARCANE,
        ITEM_TRAIT_TYPE_JEWELRY_HEALTHY,
        ITEM_TRAIT_TYPE_JEWELRY_ROBUST,
        ITEM_TRAIT_TYPE_JEWELRY_TRIUNE,
        ITEM_TRAIT_TYPE_JEWELRY_INFUSED,
        ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE,
        ITEM_TRAIT_TYPE_JEWELRY_SWIFT,
        ITEM_TRAIT_TYPE_JEWELRY_HARMONY,
        ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY,
    },
}

-- Each category = one crafting skill + a range of research lines + a trait family.
TRP.CATEGORIES = {
    { id = "bs_weapons", name = "Blacksmithing - Weapons",     icon = "/esoui/art/icons/servicemappins/servicepin_smithy.dds",      craftType = CRAFTING_TYPE_BLACKSMITHING,   first = 1, last = 7,  traits = "weapon"  },
    { id = "bs_heavy",   name = "Blacksmithing - Heavy Armor", icon = "/esoui/art/icons/servicemappins/servicepin_smithy.dds",      craftType = CRAFTING_TYPE_BLACKSMITHING,   first = 8, last = 14, traits = "armor"   },
    { id = "cl_light",   name = "Clothing - Light Armor",      icon = "/esoui/art/icons/servicemappins/servicepin_outfitter.dds",   craftType = CRAFTING_TYPE_CLOTHIER,        first = 1, last = 7,  traits = "armor"   },
    { id = "cl_medium",  name = "Clothing - Medium Armor",     icon = "/esoui/art/icons/servicemappins/servicepin_outfitter.dds",   craftType = CRAFTING_TYPE_CLOTHIER,        first = 8, last = 14, traits = "armor"   },
    { id = "ww_weapons", name = "Woodworking - Bows & Staves", icon = "/esoui/art/icons/servicemappins/servicepin_woodworking.dds", craftType = CRAFTING_TYPE_WOODWORKING,     first = 1, last = 5,  traits = "weapon"  },
    { id = "ww_shields", name = "Woodworking - Shields",       icon = "/esoui/art/icons/servicemappins/servicepin_woodworking.dds", craftType = CRAFTING_TYPE_WOODWORKING,     first = 6, last = 6,  traits = "armor"   },
    { id = "jewelry",    name = "Jewelry Crafting",            icon = "/esoui/art/icons/servicemappins/servicepin_jewelrycrafting.dds", craftType = CRAFTING_TYPE_JEWELRYCRAFTING, first = 1, last = 2, traits = "jewelry" },
}

TRP.CATEGORY_BY_ID = {}
for _, cat in ipairs(TRP.CATEGORIES) do TRP.CATEGORY_BY_ID[cat.id] = cat end

function TRP.GetCategory(craftType, line)
    for _, cat in ipairs(TRP.CATEGORIES) do
        if cat.craftType == craftType and line >= cat.first and line <= cat.last then
            return cat
        end
    end
    return nil
end

TRP.defaults = {
    -- categories[id] = { enabled = bool, traits = { [traitType] = true }, disabledLines = { [line] = true } }
    categories        = {},
    autoMark          = true,  -- mark new / existing items automatically
    autoResearch      = true,  -- research marked items at crafting stations
    researchOrder     = "fastest", -- "fastest" or "slowest"
    onePerTrait       = true,  -- only mark one item per research line + trait
    preferLowQuality  = true,  -- when several items qualify, mark the lowest quality one
    ignoreSets        = true,  -- never auto-mark set items
    ignoreLocked      = true,  -- never auto-mark items locked by the game lock
    ignoreOtherMarks  = true,  -- never auto-mark items with another FCOIS icon
    ignoreCrafted     = false, -- never auto-mark player-crafted items
    maxQuality        = ITEM_FUNCTIONAL_QUALITY_ARTIFACT or 4, -- don't auto-mark above this quality
    scanBank          = true,  -- also scan the bank
    chatOnMark        = false, -- announce every automatic mark in chat
    chatOnResearch    = true,  -- announce research started by the addon
    chatOnSkip        = true,  -- explain why a wanted item was not marked
    alertColorize     = true,  -- color alert messages
    alertColor        = { r = 1, g = 0.25, b = 0.25 }, -- red
    alertPopChat      = true,  -- open / fade in the chat window on alerts
    alertOnScreen     = false, -- center-screen announcement
    alertSound        = true,  -- notification sound
}

function TRP.GetCategorySettings(catId)
    local c = TRP.sv.categories[catId]
    if not c then
        c = { enabled = true, traits = {}, disabledLines = {} }
        TRP.sv.categories[catId] = c
    end
    c.traits = c.traits or {}
    c.disabledLines = c.disabledLines or {}
    return c
end

-- Is this research line + trait wanted by the user?
function TRP.IsWanted(craftType, line, traitType)
    local cat = TRP.GetCategory(craftType, line)
    if not cat then return false end
    local c = TRP.GetCategorySettings(cat.id)
    return c.enabled and not c.disabledLines[line] and c.traits[traitType] == true
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Msg(text)
    if CHAT_ROUTER and CHAT_ROUTER.AddSystemMessage then
        CHAT_ROUTER:AddSystemMessage(PREFIX .. text)
    else
        d(PREFIX .. text)
    end
end

---------------------------------------------------------------------------
-- Alerts: colored chat line + wake up the chat window + optional on-screen
-- announcement and sound, like an incoming whisper.
---------------------------------------------------------------------------
local function ColorHex()
    local c = TRP.sv and TRP.sv.alertColor or { r = 1, g = 0.25, b = 0.25 }
    return string.format("%02X%02X%02X", c.r * 255, c.g * 255, c.b * 255)
end

-- Item links keep their own quality color; the text around them is recolored.
local function Colorize(text, hex)
    local out = text:gsub("(|H.-|h.-|h)", "|r%1|c" .. hex)
    return "|c" .. hex .. out .. "|r"
end

local function WakeChat()
    local chat = CHAT_SYSTEM
    if not chat then return end
    pcall(function()
        if chat.IsMinimized and chat:IsMinimized() and chat.Maximize then
            chat:Maximize()
        end
    end)
    pcall(function()
        local container = chat.primaryContainer
        if container and container.FadeIn then container:FadeIn() end
    end)
end

local function ShowOnScreen(text)
    pcall(function()
        local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_SMALL_TEXT, SOUNDS.NONE)
        params:SetText(text)
        params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
        CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
    end)
end

local pendingScreen = {}
local flushScheduled = false

local function FlushAlerts()
    flushScheduled = false
    local sv = TRP.sv
    local count = #pendingScreen
    if count == 0 then return end

    if sv.alertSound then PlaySound(SOUNDS.NEW_NOTIFICATION) end
    if sv.alertPopChat then WakeChat() end
    if sv.alertOnScreen then
        local hex = ColorHex()
        if count <= 2 then
            for _, text in ipairs(pendingScreen) do ShowOnScreen("|c" .. hex .. text .. "|r") end
        else
            ShowOnScreen(zo_strformat("|c<<1>>Trait Research Pro: <<2>> new messages - check chat|r", hex, count))
        end
    end
    pendingScreen = {}
end

-- chatText may contain item links; screenText is plain text for the screen.
local function Alert(chatText, screenText)
    local sv = TRP.sv
    if sv.alertColorize then
        Msg(Colorize(chatText, ColorHex()))
    else
        Msg(chatText)
    end
    pendingScreen[#pendingScreen + 1] = screenText or chatText
    if not flushScheduled then
        flushScheduled = true
        zo_callLater(FlushAlerts, 250) -- groups messages that arrive together
    end
end
TRP.Alert = Alert

local function PlainName(itemLink)
    return zo_strformat("<<t:1>>", GetItemLinkName(itemLink))
end

TRP.Msg = Msg

local function TraitName(traitType)
    return zo_strformat("<<1>>", GetString("SI_ITEMTRAITTYPE", traitType))
end
TRP.TraitName = TraitName

local function ResearchIcon()
    return FCOIS_CON_ICON_RESEARCH or 3
end

local function FCOISReady()
    return FCOIS ~= nil and FCOIS.MarkItem ~= nil and FCOIS.IsMarked ~= nil
end

local function IsResearchMarked(bag, slot)
    local marked = FCOIS.IsMarked(bag, slot, ResearchIcon())
    return marked == true
end

local function HasOtherMark(bag, slot)
    local marked = FCOIS.IsMarked(bag, slot, -1, { ResearchIcon() })
    return marked == true
end

local function SetResearchMark(bag, slot, state)
    FCOIS.MarkItem(bag, slot, ResearchIcon(), state, true)
end

local function UniqueKey(bag, slot)
    return Id64ToString(GetItemUniqueId(bag, slot))
end

local function BagsToScan()
    local bags = { BAG_BACKPACK }
    if TRP.sv.scanBank then
        bags[#bags + 1] = BAG_BANK
        if IsESOPlusSubscriber() then bags[#bags + 1] = BAG_SUBSCRIBER_BANK end
    end
    return bags
end

---------------------------------------------------------------------------
-- Item -> research line mapping
---------------------------------------------------------------------------
-- Fixed research line order used by the game.
local WEAPON_LINES = {
    [WEAPONTYPE_AXE]               = { CRAFTING_TYPE_BLACKSMITHING, 1 },
    [WEAPONTYPE_HAMMER]            = { CRAFTING_TYPE_BLACKSMITHING, 2 },
    [WEAPONTYPE_SWORD]             = { CRAFTING_TYPE_BLACKSMITHING, 3 },
    [WEAPONTYPE_TWO_HANDED_AXE]    = { CRAFTING_TYPE_BLACKSMITHING, 4 },
    [WEAPONTYPE_TWO_HANDED_HAMMER] = { CRAFTING_TYPE_BLACKSMITHING, 5 },
    [WEAPONTYPE_TWO_HANDED_SWORD]  = { CRAFTING_TYPE_BLACKSMITHING, 6 },
    [WEAPONTYPE_DAGGER]            = { CRAFTING_TYPE_BLACKSMITHING, 7 },
    [WEAPONTYPE_BOW]               = { CRAFTING_TYPE_WOODWORKING, 1 },
    [WEAPONTYPE_FIRE_STAFF]        = { CRAFTING_TYPE_WOODWORKING, 2 },
    [WEAPONTYPE_FROST_STAFF]       = { CRAFTING_TYPE_WOODWORKING, 3 },
    [WEAPONTYPE_LIGHTNING_STAFF]   = { CRAFTING_TYPE_WOODWORKING, 4 },
    [WEAPONTYPE_HEALING_STAFF]     = { CRAFTING_TYPE_WOODWORKING, 5 },
    [WEAPONTYPE_SHIELD]            = { CRAFTING_TYPE_WOODWORKING, 6 },
}

local ARMOR_SLOT_ORDER = {
    [EQUIP_TYPE_CHEST]     = 1,
    [EQUIP_TYPE_FEET]      = 2,
    [EQUIP_TYPE_HAND]      = 3,
    [EQUIP_TYPE_HEAD]      = 4,
    [EQUIP_TYPE_LEGS]      = 5,
    [EQUIP_TYPE_SHOULDERS] = 6,
    [EQUIP_TYPE_WAIST]     = 7,
}

local function GuessLine(itemLink)
    local weaponType = GetItemLinkWeaponType(itemLink)
    if weaponType and WEAPON_LINES[weaponType] then
        local t = WEAPON_LINES[weaponType]
        return t[1], t[2]
    end

    local equipType = GetItemLinkEquipType(itemLink)
    if equipType == EQUIP_TYPE_NECK then return CRAFTING_TYPE_JEWELRYCRAFTING, 1 end
    if equipType == EQUIP_TYPE_RING then return CRAFTING_TYPE_JEWELRYCRAFTING, 2 end

    local offset = ARMOR_SLOT_ORDER[equipType]
    if not offset then return nil end

    local armorType = GetItemLinkArmorType(itemLink)
    if armorType == ARMORTYPE_HEAVY then
        return CRAFTING_TYPE_BLACKSMITHING, 7 + offset
    elseif armorType == ARMORTYPE_LIGHT then
        return CRAFTING_TYPE_CLOTHIER, offset
    elseif armorType == ARMORTYPE_MEDIUM then
        return CRAFTING_TYPE_CLOTHIER, 7 + offset
    end
    return nil
end

local function FindTraitIndex(craftType, line, traitType)
    local _, _, numTraits = GetSmithingResearchLineInfo(craftType, line)
    for ti = 1, (numTraits or 0) do
        if GetSmithingResearchLineTraitInfo(craftType, line, ti) == traitType then
            return ti
        end
    end
    return nil
end

-- Slow fallback: asks the game which line accepts this item.
local function FindLineViaAPI(bag, slot, traitType)
    for _, ct in ipairs(CRAFT_TYPES) do
        for line = 1, GetNumSmithingResearchLines(ct) do
            local ti = FindTraitIndex(ct, line, traitType)
            if ti and CanItemBeSmithingTraitResearched(bag, slot, ct, line, ti) then
                return ct, line, ti
            end
        end
    end
    return nil
end

-- Returns info table or nil if the item has no researchable trait.
local function GetItemResearchInfo(bag, slot)
    local itemLink = GetItemLink(bag, slot)
    if itemLink == "" then return nil end

    local itemType = GetItemLinkItemType(itemLink)
    if itemType ~= ITEMTYPE_WEAPON and itemType ~= ITEMTYPE_ARMOR then return nil end

    local traitType = GetItemTrait(bag, slot)
    if not traitType or traitType == ITEM_TRAIT_TYPE_NONE then return nil end

    -- Retraited / reconstructed items cannot be researched.
    local traitInfo = GetItemTraitInformation(bag, slot)
    if traitInfo == ITEM_TRAIT_INFORMATION_RETRAITED
        or traitInfo == ITEM_TRAIT_INFORMATION_RECONSTRUCTED
        or traitInfo == ITEM_TRAIT_INFORMATION_ORNATE
        or traitInfo == ITEM_TRAIT_INFORMATION_INTRICATE then
        return nil
    end

    -- The game itself tells us whether this item's trait can still be researched.
    local gameSaysResearchable = (traitInfo == ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED)

    -- 1) Ask the game which research line the item belongs to.
    local ct, line, ti
    if GetRearchLineInfoFromRetraitItem then -- (sic) official API name
        local ok, c, l = pcall(GetRearchLineInfoFromRetraitItem, bag, slot)
        if ok and type(c) == "number" and IS_RESEARCH_CRAFT[c] then
            if type(l) == "number" and l > 0 then
                ct, line = c, l
            elseif type(l) == "string" and l ~= "" then
                -- Some API versions return the research line name: look it up.
                local wanted = zo_strlower(zo_strformat("<<1>>", l))
                for i = 1, GetNumSmithingResearchLines(c) do
                    local name = GetSmithingResearchLineInfo(c, i)
                    if name and zo_strlower(zo_strformat("<<1>>", name)) == wanted then
                        ct, line = c, i
                        break
                    end
                end
            end
        end
    end
    -- 2) Fall back to the built-in table.
    if not ct then ct, line = GuessLine(itemLink) end
    if ct then ti = FindTraitIndex(ct, line, traitType) end

    -- 3) If the trait is researchable, make sure the game accepts this line.
    if gameSaysResearchable and (not ti or not CanItemBeSmithingTraitResearched(bag, slot, ct, line, ti)) then
        local c2, l2, t2 = FindLineViaAPI(bag, slot, traitType)
        if c2 then ct, line, ti = c2, l2, t2 end
    end
    if not ti then
        ct, line, ti = FindLineViaAPI(bag, slot, traitType)
    end
    if not ti then return nil end

    return {
        bag = bag, slot = slot, link = itemLink,
        traitType = traitType, craftType = ct, line = line, traitIndex = ti,
        key = ct .. ":" .. line .. ":" .. ti,
        gameSaysResearchable = gameSaysResearchable,
    }
end

-- "known", "researching" or "unknown"
local function GetResearchStatus(ct, line, ti)
    local _, _, known = GetSmithingResearchLineTraitInfo(ct, line, ti)
    if known then return "known" end
    local duration = GetSmithingResearchLineTraitTimes(ct, line, ti)
    if duration and duration > 0 then return "researching" end
    return "unknown"
end

-- Status of an item's trait. The game's own "can be researched" flag wins
-- over the research line lookup, so a wrong line can never cause a bad mark.
local function GetItemStatus(info)
    if info.gameSaysResearchable then return "unknown" end
    local status = GetResearchStatus(info.craftType, info.line, info.traitIndex)
    if status == "unknown" then return "known" end
    return status
end

local function IsLineBusy(ct, line)
    local _, _, numTraits = GetSmithingResearchLineInfo(ct, line)
    for ti = 1, (numTraits or 0) do
        local duration = GetSmithingResearchLineTraitTimes(ct, line, ti)
        if duration and duration > 0 then return true end
    end
    return false
end

local function CountActiveResearch(ct)
    local count = 0
    for line = 1, GetNumSmithingResearchLines(ct) do
        if IsLineBusy(ct, line) then count = count + 1 end
    end
    return count
end

---------------------------------------------------------------------------
-- Marking / unmarking
---------------------------------------------------------------------------
local warned = {} -- per session, avoid chat spam: [uniqueId..status] = true

local function UnmarkWithMessage(info, status)
    SetResearchMark(info.bag, info.slot, false)
    local id = UniqueKey(info.bag, info.slot) .. status
    if warned[id] then return end
    warned[id] = true
    local trait = TraitName(info.traitType)
    if status == "researching" then
        Alert(zo_strformat("<<1>> (<<2>>) is already being researched. Research mark removed.", info.link, trait),
              zo_strformat("<<1>> (<<2>>) is already being researched", PlainName(info.link), trait))
    else
        Alert(zo_strformat("<<1>> (<<2>>) has already been researched. Research mark removed.", info.link, trait),
              zo_strformat("<<1>> (<<2>>) has already been researched", PlainName(info.link), trait))
    end
end

-- Returns true, or false + reason ("because ...") + hint (how to allow it).
local function CanAutoMark(info)
    local sv = TRP.sv
    if not sv.autoMark then
        return false, "auto-marking is turned off", "Turn on 'Auto-mark items' to allow it."
    end
    local cat = TRP.GetCategory(info.craftType, info.line)
    if not cat then return false, "its item category is unknown", "" end
    local c = TRP.GetCategorySettings(cat.id)
    if not c.enabled then
        return false, "the category " .. cat.name .. " is disabled", "Enable it in the " .. cat.name .. " menu."
    end
    if c.disabledLines[info.line] then
        return false, "this item type is disabled in " .. cat.name, "Enable the item type in the " .. cat.name .. " menu."
    end
    if not c.traits[info.traitType] then
        return false, "this trait is not selected in " .. cat.name, "Select the trait in the " .. cat.name .. " menu."
    end
    if GetItemLinkFunctionalQuality(info.link) > sv.maxQuality then
        return false, "its quality is above your limit", "Raise 'Highest quality to mark' to allow it."
    end
    if sv.ignoreCrafted and IsItemLinkCrafted(info.link) then
        return false, "it is a crafted item", "Turn off 'Skip crafted items' to allow it."
    end
    if sv.ignoreLocked and IsItemPlayerLocked(info.bag, info.slot) then
        return false, "it is locked", "Unlock it or turn off 'Skip locked items' to allow it."
    end
    if sv.ignoreSets and GetItemLinkSetInfo(info.link, false) then
        return false, "it is a set item", "Turn off 'Skip set items' to allow it."
    end
    if sv.ignoreOtherMarks and HasOtherMark(info.bag, info.slot) then
        return false, "it already has another FCO ItemSaver mark", "Remove that mark or turn off 'Skip items with other FCOIS marks' to allow it."
    end
    return true
end

-- Tell the user once per session why a wanted item was not marked by a filter.
local skipWarned = {}
local function ReportSkip(info, reason, hint)
    if not TRP.sv.chatOnSkip then return end
    if not TRP.IsWanted(info.craftType, info.line, info.traitType) then return end
    local id = UniqueKey(info.bag, info.slot)
    if skipWarned[id] then return end
    skipWarned[id] = true
    local trait = TraitName(info.traitType)
    Alert(zo_strformat("<<1>> (<<2>>) was not marked because <<3>>. <<4>>", info.link, trait, reason, hint or ""),
          zo_strformat("<<1>> (<<2>>) was not marked because <<3>>", PlainName(info.link), trait, reason))
end

-- Full scan of backpack (+bank). Unmarks invalid research marks, then marks new candidates.
function TRP.Scan()
    if not FCOISReady() then return end

    local claimed = {}
    local candidates = {}

    for _, bag in ipairs(BagsToScan()) do
        for slot in ZO_IterateBagSlots(bag) do
            local info = GetItemResearchInfo(bag, slot)
            if info then
                local status = GetItemStatus(info)
                local marked = IsResearchMarked(bag, slot)
                if marked then
                    if status ~= "unknown" then
                        UnmarkWithMessage(info, status)
                    else
                        claimed[info.key] = true
                    end
                elseif status == "unknown" then
                    candidates[#candidates + 1] = info
                end
            end
        end
    end

    if TRP.sv.preferLowQuality then
        table.sort(candidates, function(a, b)
            return GetItemLinkFunctionalQuality(a.link) < GetItemLinkFunctionalQuality(b.link)
        end)
    end

    for _, info in ipairs(candidates) do
        local ok, reason, hint = CanAutoMark(info)
        if not ok then ReportSkip(info, reason, hint) end
        if ok and not (TRP.sv.onePerTrait and claimed[info.key]) then
            SetResearchMark(info.bag, info.slot, true)
            claimed[info.key] = true
            if TRP.sv.chatOnMark then
                Alert(zo_strformat("Marked <<1>> (<<2>>) for research.", info.link, TraitName(info.traitType)),
                  zo_strformat("Marked <<1>> (<<2>>) for research", PlainName(info.link), TraitName(info.traitType)))
            end
        end
    end
end

-- Single item (new loot etc.)
local function CheckSingleItem(bag, slot)
    if not FCOISReady() then return end
    local info = GetItemResearchInfo(bag, slot)
    if not info then return end

    local status = GetItemStatus(info)
    if IsResearchMarked(bag, slot) then
        if status ~= "unknown" then UnmarkWithMessage(info, status) end
        return
    end
    if status ~= "unknown" then return end
    local ok, reason, hint = CanAutoMark(info)
    if not ok then ReportSkip(info, reason, hint) return end

    if TRP.sv.onePerTrait then
        for _, b in ipairs(BagsToScan()) do
            for s in ZO_IterateBagSlots(b) do
                if not (b == bag and s == slot) and IsResearchMarked(b, s) then
                    local other = GetItemResearchInfo(b, s)
                    if other and other.key == info.key then return end
                end
            end
        end
    end

    SetResearchMark(bag, slot, true)
    if TRP.sv.chatOnMark then
        Alert(zo_strformat("Marked <<1>> (<<2>>) for research.", info.link, TraitName(info.traitType)),
                  zo_strformat("Marked <<1>> (<<2>>) for research", PlainName(info.link), TraitName(info.traitType)))
    end
end

---------------------------------------------------------------------------
-- Auto research at crafting stations
---------------------------------------------------------------------------
function TRP.AutoResearch(craftType)
    if not TRP.sv.autoResearch or not FCOISReady() then return end

    local free = GetMaxSimultaneousSmithingResearch(craftType) - CountActiveResearch(craftType)
    if free <= 0 then return end

    -- Best marked item per free research line, fastest research first.
    local perLine = {}
    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot in ZO_IterateBagSlots(bag) do
            if IsResearchMarked(bag, slot) then
                local info = GetItemResearchInfo(bag, slot)
                if info and info.craftType == craftType and not perLine[info.line]
                    and not IsLineBusy(craftType, info.line)
                    and GetItemStatus(info) == "unknown" then
                    local _, _, _, timeNeeded = GetSmithingResearchLineInfo(craftType, info.line)
                    info.time = timeNeeded or 0
                    perLine[info.line] = info
                end
            end
        end
    end

    local queue = {}
    for _, info in pairs(perLine) do queue[#queue + 1] = info end
    if TRP.sv.researchOrder == "slowest" then
        table.sort(queue, function(a, b) return a.time > b.time end)
    else
        table.sort(queue, function(a, b) return a.time < b.time end)
    end

    local delay = 0
    for i = 1, math.min(free, #queue) do
        local info = queue[i]
        delay = delay + 400
        zo_callLater(function()
            if GetCraftingInteractionType() ~= craftType then return end
            -- re-validate: item may have moved
            local current = GetItemResearchInfo(info.bag, info.slot)
            if not current or current.key ~= info.key then return end
            if IsLineBusy(craftType, info.line) then return end
            ResearchSmithingTrait(info.bag, info.slot)
            if TRP.sv.chatOnResearch then
                Alert(zo_strformat("Started researching <<1>> (<<2>>).", info.link, TraitName(info.traitType)),
                      zo_strformat("Started researching <<1>> (<<2>>)", PlainName(info.link), TraitName(info.traitType)))
            end
        end, delay)
    end
end

---------------------------------------------------------------------------
-- Diagnostics (/trp check)
---------------------------------------------------------------------------
-- Lists every weapon/armor/jewelry item in your bags and explains its state.
-- filter: "" = only items in selected categories/traits, "all" = everything.
function TRP.Check(filter)
    if not FCOISReady() then Msg("FCO ItemSaver is not ready.") return end
    local showAll = filter == "all"

    local markedKeys = {}
    for _, bag in ipairs(BagsToScan()) do
        for slot in ZO_IterateBagSlots(bag) do
            if IsResearchMarked(bag, slot) then
                local info = GetItemResearchInfo(bag, slot)
                if info then markedKeys[info.key] = true end
            end
        end
    end

    local lines = 0
    Msg(showAll and "Checking all researchable items:" or "Checking items with selected traits (use '/trp check all' for everything):")
    for _, bag in ipairs(BagsToScan()) do
        for slot in ZO_IterateBagSlots(bag) do
            local itemLink = GetItemLink(bag, slot)
            local itemType = GetItemLinkItemType(itemLink)
            if itemType == ITEMTYPE_WEAPON or itemType == ITEMTYPE_ARMOR then
                local info = GetItemResearchInfo(bag, slot)
                local text
                if not info then
                    if showAll then
                        local ti = GetItemTraitInformation(bag, slot)
                        if ti == ITEM_TRAIT_INFORMATION_RETRAITED then text = "|cFF6060retraited, cannot be researched|r"
                        elseif ti == ITEM_TRAIT_INFORMATION_RECONSTRUCTED then text = "|cFF6060reconstructed, cannot be researched|r"
                        else text = "|c8A8A8Ano researchable trait|r" end
                    end
                elseif showAll or TRP.IsWanted(info.craftType, info.line, info.traitType) then
                    local status = GetItemStatus(info)
                    if IsResearchMarked(bag, slot) then
                        text = (status == "unknown") and "|c00FF00marked for research|r"
                            or ("|cFFFF00marked but " .. status .. " (will be unmarked)|r")
                    elseif status == "known" then
                        text = "|c8A8A8Atrait already researched|r"
                    elseif status == "researching" then
                        text = "|c8A8A8Atrait is being researched|r"
                    else
                        local ok, reason, hint = CanAutoMark(info)
                        if not ok then
                            text = "|cFF6060not marked because " .. reason .. ".|r " .. (hint or "")
                        elseif TRP.sv.onePerTrait and markedKeys[info.key] then
                            text = "|c8A8A8Aanother copy is already marked ('Only one item per trait')|r"
                        else
                            text = "|cFFFF00should be marked - run /trp scan|r"
                        end
                    end
                end
                if text then
                    local traitType = GetItemTrait(bag, slot)
                    d(zo_strformat("  <<1>> (<<2>>): <<3>>", itemLink, TraitName(traitType), text))
                    lines = lines + 1
                end
            end
        end
    end
    if lines == 0 then d("  Nothing found.") end
end

---------------------------------------------------------------------------
-- Status report (/trp status)
---------------------------------------------------------------------------
function TRP.PrintStatus()
    local markedKeys = {}
    if FCOISReady() then
        for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
            for slot in ZO_IterateBagSlots(bag) do
                if IsResearchMarked(bag, slot) then
                    local info = GetItemResearchInfo(bag, slot)
                    if info then markedKeys[info.key] = true end
                end
            end
        end
    end

    Msg("Research overview:")
    for _, cat in ipairs(TRP.CATEGORIES) do
        local known, researching, marked, total, wanted = 0, 0, 0, 0, 0
        for line = cat.first, cat.last do
            local _, _, numTraits = GetSmithingResearchLineInfo(cat.craftType, line)
            for ti = 1, (numTraits or 0) do
                local traitType = GetSmithingResearchLineTraitInfo(cat.craftType, line, ti)
                local status = GetResearchStatus(cat.craftType, line, ti)
                total = total + 1
                if status == "known" then
                    known = known + 1
                elseif status == "researching" then
                    researching = researching + 1
                else
                    if TRP.IsWanted(cat.craftType, line, traitType) then wanted = wanted + 1 end
                    if markedKeys[cat.craftType .. ":" .. line .. ":" .. ti] then marked = marked + 1 end
                end
            end
        end
        d(zo_strformat("  |t20:20:<<1>>|t <<2>>: |c00FF00<<3>>/<<4>> known|r, |cFFFF00<<5>> researching|r, |c3FA9F5<<6>> marked|r, <<7>> wanted & missing",
            cat.icon, cat.name, known, total, researching, marked, wanted))
    end
    for _, ct in ipairs(CRAFT_TYPES) do
        local used = CountActiveResearch(ct)
        local max = GetMaxSimultaneousSmithingResearch(ct)
        d(zo_strformat("  <<1>>: <<2>>/<<3>> research slots in use", zo_strformat("<<1>>", GetString("SI_TRADESKILLTYPE", ct)), used, max))
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
local scanPending = false
local function ScheduleScan(ms)
    if scanPending then return end
    scanPending = true
    zo_callLater(function()
        scanPending = false
        TRP.Scan()
    end, ms or 500)
end
TRP.ScheduleScan = ScheduleScan

local function OnSlotUpdate(_, bag, slot, isNewItem)
    if not isNewItem then return end
    zo_callLater(function() CheckSingleItem(bag, slot) end, 300)
end

local function OnStationInteract(_, craftType)
    if not IS_RESEARCH_CRAFT[craftType] then return end
    TRP.Scan()
    zo_callLater(function() TRP.AutoResearch(craftType) end, 500)
end

local function OnResearchChanged()
    ScheduleScan(800) -- unmark duplicates of the trait that just started / finished
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(TRP.name, EVENT_PLAYER_ACTIVATED)
    zo_callLater(function()
        if not FCOISReady() then
            Msg("FCO ItemSaver was not found or is not ready. The addon is inactive.")
            return
        end
        local any = false
        for _, c in pairs(TRP.sv.categories) do
            if c.traits and next(c.traits) then any = true break end
        end
        if not any then
            Msg("No traits selected yet. Choose them in Settings > Addons > Trait Research Pro.")
        end
        TRP.Scan()
    end, 3000)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= TRP.name then return end
    EVENT_MANAGER:UnregisterForEvent(TRP.name, EVENT_ADD_ON_LOADED)

    TRP.sv = ZO_SavedVars:NewAccountWide("TraitResearchProSV", 2, nil, TRP.defaults)

    EVENT_MANAGER:RegisterForEvent(TRP.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(TRP.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
    EVENT_MANAGER:AddFilterForEvent(TRP.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    EVENT_MANAGER:RegisterForEvent(TRP.name, EVENT_CRAFTING_STATION_INTERACT, OnStationInteract)
    EVENT_MANAGER:RegisterForEvent(TRP.name, EVENT_SMITHING_TRAIT_RESEARCH_STARTED, OnResearchChanged)
    EVENT_MANAGER:RegisterForEvent(TRP.name, EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED, OnResearchChanged)

    if TRP.CreateSettings then TRP.CreateSettings() end

    SLASH_COMMANDS["/trp"] = function(arg)
        arg = zo_strlower(zo_strtrim(arg or ""))
        if arg == "scan" or arg == "" then
            TRP.Scan()
            Msg("Inventory scanned.")
        elseif arg == "research" then
            local ct = GetCraftingInteractionType()
            if IS_RESEARCH_CRAFT[ct] then
                TRP.AutoResearch(ct)
            else
                Msg("Open a Blacksmithing, Clothing, Woodworking or Jewelry station first.")
            end
        elseif arg == "check" or arg == "check all" then
            TRP.Check(arg == "check all" and "all" or "")
        elseif arg == "status" then
            TRP.PrintStatus()
        elseif arg == "settings" then
            if TRP.panel and LibAddonMenu2 then LibAddonMenu2:OpenToPanel(TRP.panel) end
        else
            Msg("Commands: /trp scan  |  /trp check  |  /trp check all  |  /trp research  |  /trp status  |  /trp settings")
        end
    end
end

EVENT_MANAGER:RegisterForEvent(TRP.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
