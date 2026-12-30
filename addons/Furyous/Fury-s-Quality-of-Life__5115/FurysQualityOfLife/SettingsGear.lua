-- Fury's Quality of Life - settings page, the group "Gear and bags": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local G = GetString
local Box, On, Sub, Note, OtherAddons, Cmd = P.Box, P.On, P.Sub, P.Note, P.OtherAddons, P.Cmd
local Switch, Tick, TickOn, Saved, Under, Unless = P.Switch, P.Tick, P.TickOn, P.Saved, P.Under, P.Unless
local Button, HalfButton, QualityChoices = P.Button, P.HalfButton, P.QualityChoices

-- An Armory style switch is greyed out while an older Fury's Armory Toolset still runs its own copy.
local function Moved(option)
    return Unless(function() return QOL.ArmoryMoved() end, option)
end

-- The look switches also rest while Fury's Armory Toolset keeps a look per variation.
local function LookRests(option)
    return Unless(function() return QOL.ArmoryMoved() or QOL.ArmoryLooksElsewhere() end, option)
end

local AnyArmorySwitch = On("armoryStyle", "armoryLoaded", "armoryShowLook", "armoryLock", "armorySort", "armoryNames")
local function ArmoryOn()
    return not QOL.ArmoryMoved() and AnyArmorySwitch()
end

local function ArmoryNote()
    if QOL.ArmoryMoved() then return G(SI_FURYSQUALITYOFLIFE_ARMORY_OLD_TOOLSET) end
    if QOL.ArmoryLooksElsewhere() then return G(SI_FURYSQUALITYOFLIFE_ARMORY_LOOK_RESTS) end
    return ""
end

-- Best quality for jewelry and glyphs; until set they follow armor and weapons.
local function QualityDrop(name, kind, field, tip)
    local option = Saved(field, { type = "dropdown", name = name, tooltip = tip, choices = QualityChoices(),
        choicesValues = { 1, 2, 3, 4, 5 }, default = ITEM_FUNCTIONAL_QUALITY_ARCANE })
    option.getFunc = function() return QOL.BestQuality(kind) end
    return option
end

local function KeptTraits()
    local picked = {}
    for _, key in ipairs(QOL.TraitKeys()) do
        if QOL.SV().keepTraits and QOL.SV().keepTraits[key] then picked[#picked + 1] = key end
    end
    return picked
end

local function KeepTraits(picked)
    local keep = {}
    for _, key in ipairs(picked or {}) do keep[key] = true end
    QOL.SV().keepTraits = keep
end

-- Traits to keep, A to Z in the game's language
local function TraitDrop()
    local names = {}
    for i, key in ipairs(QOL.TraitKeys()) do names[i] = QOL.TraitName(key) end
    return { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_TRAITS_TO_KEEP), multiSelect = true,
        multiSelectTextFormatter = G(SI_FURYSQUALITYOFLIFE_TEXT), multiSelectNoSelectionText = G(SI_FURYSQUALITYOFLIFE_NONE),
        tooltip = G(SI_FURYSQUALITYOFLIFE_TICK_EVERY_TRAIT_YOU_WANT_TO), choices = names, choicesValues = QOL.TraitKeys(),
        getFunc = KeptTraits, setFunc = KeepTraits, default = {} }
end

local function GearSetsOff()
    return not QOL.GearSetsOn()
end

local function GearMenuOff()
    return GearSetsOff() or not LibFury.Gear.MenuReady()
end

local function GearMenuTip()
    local tip = G(SI_LIBFURY_GEAR_OPT_MENU_TIP)
    if LibFury.Gear.MenuReady() then return tip end
    return tip .. "\n\n" .. G(SI_LIBFURY_GEAR_OPT_MENU_NEEDS)
end

-- One of LibFury's own switches for the gear list, shared with Fury's Armory Toolset
local function GearTick(key, name, tip)
    return { type = "checkbox", name = name, tooltip = tip, default = false,
        getFunc = function() return LibFury.Gear.Opts()[key] == true end,
        setFunc = function(value) LibFury.Gear.SetOpt(key, value) end }
end

function B.ArmorLock()
    return Box(G(SI_FURYSQUALITYOFLIFE_ARMOR_LOCK), On("lockButtons"), {
        Note(G(SI_FURYSQUALITYOFLIFE_PUTS_THE_GAMES_OWN_LOCK_ON_EVERY)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_LOCK_LOCK_EVERYTHING_YOU_ARE,
            SI_FURYSQUALITYOFLIFE_FQOL_UNLOCK_UNLOCK_EVERYTHING_YOU_ARE),
        Switch("lockButtons", G(SI_FURYSQUALITYOFLIFE_BUTTONS_ON_THE_INVENTORY_SCREEN),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_LOCK_WORN_GEAR_AND_UNLOCK), QOL.RefreshLockButtons),
        HalfButton(G(SI_FURYSQUALITYOFLIFE_LOCK_WHAT_I_M_WEARING),
            G(SI_FURYSQUALITYOFLIFE_LOCKS_EVERY_ITEM_THIS_CHARACTER_HAS), QOL.LockWorn),
        HalfButton(G(SI_FURYSQUALITYOFLIFE_UNLOCK_WHAT_I_M_WEARING),
            G(SI_FURYSQUALITYOFLIFE_TAKES_THE_LOCK_OFF_EVERY_ITEM), QOL.UnlockWorn),
    })
end

-- Armory style lives here only. A note shows in the two cases a switch is greyed out.
function B.ArmoryStyle()
    return Box(G(SI_LIBFURY_W_ARMORY_STYLE), ArmoryOn, {
        { type = "description", text = ArmoryNote },
        Note(G(SI_FURYSQUALITYOFLIFE_THE_GAMES_ARMORY_SAVES_YOUR_GEAR_SKILLS)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_STYLES_THE_LOOK_SAVED_WITH),
        LookRests(Switch("armoryStyle", G(SI_FURYSQUALITYOFLIFE_SAVE_MY_LOOK_WITH_ARMORY_BUILDS),
            G(SI_FURYSQUALITYOFLIFE_SAVING_AN_ARMORY_BUILD_ALSO_SAVES), QOL.RefreshArmory)),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SAVES)),
        LookRests(Switch("armoryTitle", G(SI_FURYSQUALITYOFLIFE_THE_TITLE_TOO),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK))),
        LookRests(Switch("armoryRole", G(SI_FURYSQUALITYOFLIFE_THE_GROUP_FINDER_ROLE_TOO),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK_2))),
        LookRests(Switch("armorySkillStyles", G(SI_LIBFURY_W_SKILL_STYLES_TOO),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK_3))),
        Sub(G(SI_FURYSQUALITYOFLIFE_ON_THE_ARMORY_SCREEN)),
        Moved(Switch("armoryLoaded", G(SI_FURYSQUALITYOFLIFE_CURRENT_BUILD_ON_THE_ARMORY_SCREEN),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_CURRENT_BUILD_WITH_THE_ICON), QOL.RefreshArmory)),
        LookRests(Switch("armoryShowLook", G(SI_FURYSQUALITYOFLIFE_SHOW_THE_SAVED_LOOK_ON_THE_2),
            G(SI_FURYSQUALITYOFLIFE_SMALL_ICONS_AT_THE_RIGHT_OF), QOL.RefreshArmory)),
        Moved(Switch("armoryLock", G(SI_FURYSQUALITYOFLIFE_LOCK_BUTTON_FOR_ARMORY_BUILDS),
            G(SI_FURYSQUALITYOFLIFE_ADDS_A_LOCK_NEXT_TO_THE), QOL.RefreshArmory)),
        Moved(Switch("armorySort", G(SI_FURYSQUALITYOFLIFE_SORT_THE_ARMORY_BUILDS),
            G(SI_FURYSQUALITYOFLIFE_ADDS_SORT_AT_THE_TOP_RIGHT), QOL.RefreshArmory)),
        Moved(Switch("armoryNames", G(SI_LIBFURY_W_SUGGEST_BUILD_NAMES),
            G(SI_FURYSQUALITYOFLIFE_ADDS_SUGGEST_A_NAME_TO_THE), QOL.RefreshArmory)),
        Unless(function() return QOL.ArmoryMoved() end, Button(G(SI_FURYSQUALITYOFLIFE_SHOW_SAVED_STYLES),
            G(SI_FURYSQUALITYOFLIFE_LISTS_IN_YOUR_CHAT_WINDOW_WHAT), QOL.ShowArmoryLooks)),
        QOL.Theme.ChatLines("armory"),
    })
end

local function OpenAllPart()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_UNDER)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_OPENALL_OPEN_EVERY_CONTAINER_IN),
        Switch("openAll", G(SI_FURYSQUALITYOFLIFE_OPEN_ALL_BUTTON),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_OPEN_ALL_UNDER_YOUR_WEAPONS), QOL.RefreshOpenAllButtons),
        Saved("openAllSlots", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_STOP_WHEN_FREE_BAG_SLOTS_DROP),
            tooltip = G(SI_FURYSQUALITYOFLIFE_OPEN_ALL_FILLET_ALL_AND_AUTO), min = 0, max = 20, step = 1,
            default = 5 }),
        Button(G(SI_FURYSQUALITYOFLIFE_OPEN_ALL_2), G(SI_FURYSQUALITYOFLIFE_OPENS_EVERY_CONTAINER_IN_YOUR_BAG),
            QOL.OpenAll),
    }
end

-- Bonus containers as they land (idea from Kyzderp's Derps)
local function BonusContainers()
    return {
        Sub(G(SI_FURYSQUALITYOFLIFE_BONUS_CONTAINERS_2)),
        Switch("bonusOpen", G(SI_FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND_2),
            G(SI_FURYSQUALITYOFLIFE_EACH_CONTAINER_TICKED_BELOW_IS_OPENED), QOL.RefreshAutoBonus),
        Under("bonusOpen", TickOn("bonusCrow", G(SI_FURYSQUALITYOFLIFE_CROW_TOUCHED_CLOCKWORK_COFFER),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusMirri", G(SI_FURYSQUALITYOFLIFE_MIRRI_S_HIDDEN_TREASURE_BAG),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusPelinal", G(SI_FURYSQUALITYOFLIFE_PELINAL_S_BOON_BOX),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusToxin", G(SI_FURYSQUALITYOFLIFE_TOXIN_SATCHEL),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusGunny", G(SI_FURYSQUALITYOFLIFE_WET_GUNNY_SACK),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusBounty", G(SI_FURYSQUALITYOFLIFE_ZENITHAR_S_BOUNTY),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusParcel", G(SI_FURYSQUALITYOFLIFE_ZENITHAR_S_DELIGHTFUL_PARCEL),
            G(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Button(G(SI_FURYSQUALITYOFLIFE_OPEN_THEM_NOW), G(SI_FURYSQUALITYOFLIFE_OPENS_THE_TICKED_BONUS_CONTAINERS_IN),
            QOL.OpenBonusNow),
        OtherAddons(),
    }
end

function B.Containers()
    return Box(G(SI_FURYSQUALITYOFLIFE_CONTAINERS_2), On("openAll", "bonusOpen"), OpenAllPart(), BonusContainers())
end

-- A button only, nothing runs until pressed (CraftOrder.lua).
function B.CraftOrder()
    return Box(G(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), nil, {
        Note(G(SI_FURYSQUALITYOFLIFE_CRAFT_DESC)),
        Cmd(SI_FURYSQUALITYOFLIFE_CRAFT_SLASH),
        Button(G(SI_FURYSQUALITYOFLIFE_CRAFT_OPEN), G(SI_FURYSQUALITYOFLIFE_CRAFT_OPEN_TIP), QOL.ToggleCraftOrder),
    })
end

local function SelectAllBox()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_ADDS_A_SELECT_ALL_BUTTON_NEXT_TO)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_SELECT_SELECT_ALL_ON_THE),
        Switch("selectAll", G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_BUTTONS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_SELECT_ALL_BUTTON_AND), QOL.RefreshSelectAll),
        Switch("keepFilled", G(SI_FURYSQUALITYOFLIFE_KEEP_THE_SLOT_FILLED),
            G(SI_FURYSQUALITYOFLIFE_AFTER_YOU_CLICK_SELECT_ALL_EACH)),
        Note(G(SI_FURYSQUALITYOFLIFE_UNTICK_A_SCREEN_TO_HIDE_SELECT), G(SI_FURYSQUALITYOFLIFE_SHOW_THE_BUTTONS_AT)),
        TickOn("atBlacksmith", G(SI_TRADESKILLTYPE1), G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON),
            QOL.RefreshSelectAll),
        TickOn("atClothier", G(SI_TRADESKILLTYPE2), G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_2),
            QOL.RefreshSelectAll),
        TickOn("atWoodworking", G(SI_TRADESKILLTYPE6), G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_3),
            QOL.RefreshSelectAll),
        TickOn("atJewelry", G(SI_FURYSQUALITYOFLIFE_JEWELRY_2),
            G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_4), QOL.RefreshSelectAll),
        TickOn("atEnchanting", G(SI_TRADESKILLTYPE3), G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_5),
            QOL.RefreshSelectAll),
        TickOn("atAssistant", G(SI_FURYSQUALITYOFLIFE_DECONSTRUCTION_ASSISTANT),
            G(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_6), QOL.RefreshSelectAll),
        Switch("listSelected", G(SI_FURYSQUALITYOFLIFE_LIST_WHAT_WAS_SELECTED_IN_CHAT),
            G(SI_FURYSQUALITYOFLIFE_AFTER_SELECT_ALL_CHAT_LINES_WITH)),
    }
end

local function SelectAllPicks()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_PLAIN_GEAR_AND_GLYPHS_ARE_ALWAYS_PICKED),
            G(SI_FURYSQUALITYOFLIFE_WHAT_SELECT_ALL_MAY_PICK_UP)),
        Switch("takeSets", G(SI_FURYSQUALITYOFLIFE_SET_ITEMS_2), G(SI_FURYSQUALITYOFLIFE_OFF_GEAR_THAT_BELONGS_TO_AN)),
        Switch("takeUncollected", G(SI_FURYSQUALITYOFLIFE_SET_PIECES_YOU_HAVE_NOT_COLLECTED_2),
            G(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SET_ITEMS_IS)),
        Switch("takeResearch", G(SI_FURYSQUALITYOFLIFE_GEAR_WITH_A_TRAIT_YOU_CAN_2),
            G(SI_FURYSQUALITYOFLIFE_OFF_GEAR_WHOSE_TRAIT_THIS_CHARACTER)),
        Switch("takeCrafted", G(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR_2),
            G(SI_FURYSQUALITYOFLIFE_OFF_GEAR_MADE_BY_A_PLAYER)),
        Switch("takeArmory", G(SI_FURYSQUALITYOFLIFE_GEAR_IN_AN_ARMORY_BUILD_2),
            G(SI_FURYSQUALITYOFLIFE_OFF_GEAR_SAVED_IN_ONE_OF)),
    }
end

local function SelectAllLeavesOut()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_EACH_SWITCH_KEEPS_ONE_MORE_KIND), G(SI_FURYSQUALITYOFLIFE_ALSO_LEAVE_OUT)),
        Switch("skipTradeable", G(SI_FURYSQUALITYOFLIFE_GEAR_YOU_CAN_STILL_TRADE_WITH_2),
            G(SI_FURYSQUALITYOFLIFE_ON_BIND_ON_PICKUP_GEAR_THAT)),
        Switch("skipBound", G(SI_FURYSQUALITYOFLIFE_BOUND_GEAR_2),
            G(SI_FURYSQUALITYOFLIFE_ON_GEAR_BOUND_TO_YOU_PICKED)),
        Switch("skipRetraited", G(SI_FURYSQUALITYOFLIFE_RETRAITED_GEAR_2),
            G(SI_FURYSQUALITYOFLIFE_ON_GEAR_WHOSE_TRAIT_WAS_CHANGED)),
        Switch("skipReconstructed", G(SI_FURYSQUALITYOFLIFE_RECONSTRUCTED_GEAR_2),
            G(SI_FURYSQUALITYOFLIFE_ON_GEAR_MADE_AT_A_RECONSTRUCTION)),
        TraitDrop(),
    }
end

local function SelectAllQuality()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_ANYTHING_BETTER_IS_LEFT_OUT_JEWELRY),
            G(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_TO_PICK_UP)),
        Saved("maxQuality", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_2),
            tooltip = G(SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_BETTER_THAN_THIS), choices = QualityChoices(),
            choicesValues = { 1, 2, 3, 4, 5 }, default = ITEM_FUNCTIONAL_QUALITY_ARCANE }),
        QualityDrop(G(SI_FURYSQUALITYOFLIFE_JEWELRY_2), "jewelry", "maxQualityJewelry",
            G(SI_FURYSQUALITYOFLIFE_RINGS_AND_NECKLACES_BETTER_THAN_THIS)),
        QualityDrop(G(SI_FURYSQUALITYOFLIFE_GLYPHS_2), "glyph", "maxQualityGlyphs",
            G(SI_FURYSQUALITYOFLIFE_GLYPHS_BETTER_THAN_THIS_ARE_LEFT)),
    }
end

local function AutoDeconstruct()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_OPEN_A_DECONSTRUCT_SCREEN_TICKED),
            G(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT)),
        Switch("autoDecon", G(SI_FURYSQUALITYOFLIFE_DECONSTRUCT_BY_ITSELF_WHEN_I_OPEN),
            G(SI_FURYSQUALITYOFLIFE_DECONSTRUCTS_AT_A_STATION_ENCHANTING_TABLE), QOL.RefreshAutoDecon),
        Under("autoDecon", TickOn("deconAsk", G(SI_FURYSQUALITYOFLIFE_ASK_ME_FIRST_WITH_A_POP),
            G(SI_FURYSQUALITYOFLIFE_A_POP_UP_LISTS_EVERY_ITEM))),
        Under("autoDecon", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_FOR_AUTO),
            tooltip = G(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_LEAVES_OUT_ANYTHING_BETTER),
            choices = QualityChoices(), choicesValues = { 1, 2, 3, 4, 5 },
            getFunc = function() return QOL.SV().autoDeconQuality or ITEM_FUNCTIONAL_QUALITY_MAGIC end,
            setFunc = function(value) QOL.SV().autoDeconQuality = value end,
            default = ITEM_FUNCTIONAL_QUALITY_MAGIC }),
        Under("autoDecon", TickOn("deconSkipCrafted", G(SI_FURYSQUALITYOFLIFE_LEAVE_OUT_GEAR_CRAFTED_BY_A),
            G(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR_IS_NEVER_AUTO_DECONSTRUCTED))),
        Under("autoDecon", Tick("deconBank", G(SI_FURYSQUALITYOFLIFE_ALSO_DECONSTRUCT_FROM_MY_BANK),
            G(SI_FURYSQUALITYOFLIFE_OFF_ONLY_YOUR_BAG_ON_ITEMS))),
        Under("autoDecon", TickOn("deconNeedMeticulous",
            G(SI_FURYSQUALITYOFLIFE_ONLY_WITH_METICULOUS_DISASSEMBLY_MAXED),
            G(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_METICULOUS_DISASSEMBLY_CHAMPION_CRA))),
        Under("autoDecon", TickOn("deconNeedExtraction",
            G(SI_FURYSQUALITYOFLIFE_ONLY_WITH_THE_EXTRACTION_PASSIVE_MAXED),
            G(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_THAT_CRAFT_S_EXTRACTION))),
        Under("autoDecon", TickOn("deconNeedRoom", G(SI_FURYSQUALITYOFLIFE_ONLY_WHEN_MY_BAG_HAS_ROOM),
            G(SI_FURYSQUALITYOFLIFE_WAITS_WHEN_YOUR_BAG_HAS_FEWER))),
        QOL.Theme.ChatLines("decon", G(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_S_LINES_ONE_PER)),
    }
end

function B.Deconstruct()
    return Box(G(SI_LIBFURY_W_DECONSTRUCT), On("selectAll", "autoDecon"), SelectAllBox(), SelectAllPicks(),
        SelectAllLeavesOut(), SelectAllQuality(), AutoDeconstruct())
end

-- Writ ids as WritWorthy lists them (credited on the ESOUI page only)
function B.DestroyWrits()
    return Box(G(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2), On("destroyWrits"), {
        Note(G(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_4)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_DESTROYWRITS_DESTROY_EVERY_EVENT_WRIT),
        Switch("destroyWrits", G(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_BUTTON),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_DESTROY_EVENT_WRITS_UNDER_YOUR), QOL.RefreshOpenAllButtons),
        Button(G(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_NOW),
            G(SI_FURYSQUALITYOFLIFE_DESTROYS_EVERY_EVENT_WRIT_IN_YOUR), QOL.DestroyEventWrits),
    })
end

function B.GearCheck()
    return Box(G(SI_FURYSQUALITYOFLIFE_GEAR_CHECK), On("gearCheck"), {
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP_3)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_GEARCHECK_CHECK_YOUR_GEAR_NOW),
        Switch("gearCheck", G(SI_FURYSQUALITYOFLIFE_CHECK_MY_GEAR_WHEN_I_ARRIVE),
            G(SI_FURYSQUALITYOFLIFE_CHECKS_WHAT_IS_TICKED_BELOW_A), QOL.RefreshGearCheck),
        Under("gearCheck", TickOn("gearOnQueue", G(SI_FURYSQUALITYOFLIFE_ALSO_WHEN_THE_QUEUE_POPS),
            G(SI_FURYSQUALITYOFLIFE_ALSO_CHECKS_WHEN_THE_GROUP_FINDER))),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_CHECKS)),
        Under("gearCheck", TickOn("gearEmpty", G(SI_FURYSQUALITYOFLIFE_EMPTY_GEAR_SLOTS),
            G(SI_FURYSQUALITYOFLIFE_AN_ARMOR_JEWELRY_OR_WEAPON_SLOT))),
        Under("gearCheck", TickOn("gearSets", G(SI_FURYSQUALITYOFLIFE_SETS_SHORT_OR_OVER),
            G(SI_FURYSQUALITYOFLIFE_A_SET_SHORT_OF_ITS_FULL))),
        Unless(function() return not (QOL.SV().gearCheck and QOL.SV().gearSets) end, Tick("gearOneMonster",
            G(SI_FURYSQUALITYOFLIFE_ONE_MONSTER_PIECE_IS_FINE), G(SI_FURYSQUALITYOFLIFE_TICK_IT_IF_YOU_WEAR_A))),
        Under("gearCheck", TickOn("gearMundus", G(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE),
            G(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE_BOON_ON_YOU))),
        Under("gearCheck", Tick("gearWeight", G(SI_FURYSQUALITYOFLIFE_ARMOR_WEIGHT_FOR_MY_ROLE),
            G(SI_FURYSQUALITYOFLIFE_USES_YOUR_GROUP_FINDER_ROLE_TANK))),
        Sub(G(SI_LIBFURY_W_LOOK)),
        Under("gearCheck", TickOn("gearPopup", G(SI_FURYSQUALITYOFLIFE_SHOW_IT_AS_A_POP_UP),
            G(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_WITH))),
        Button(G(SI_FURYSQUALITYOFLIFE_CHECK_NOW), G(SI_FURYSQUALITYOFLIFE_CHECKS_YOUR_GEAR_NOW_WHEREVER_YOU),
            QOL.GearCheckNow),
    })
end

-- LibFury's gear sets, carry kits and groups, the same list as Fury's Armory Toolset. The three
-- switches under it are shared with it.
function B.GearSets()
    return Box(G(SI_LIBFURY_GEAR_BOX), On("gearSetsBank"), {
        Note(G(SI_LIBFURY_GEAR_BOX_TIP)),
        Switch("gearSetsBank", G(SI_LIBFURY_GEAR_BOX), G(SI_LIBFURY_GEAR_BOX_TIP), QOL.RefreshGearSets),
        Unless(GearSetsOff, GearTick("side", G(SI_LIBFURY_GEAR_OPT_SIDE), G(SI_LIBFURY_GEAR_OPT_SIDE_TIP))),
        Unless(GearSetsOff, GearTick("bagSide", G(SI_LIBFURY_GEAR_OPT_BAG), G(SI_LIBFURY_GEAR_OPT_BAG_TIP))),
        Unless(GearMenuOff, GearTick("menu", G(SI_LIBFURY_GEAR_OPT_MENU), GearMenuTip())),
        Note(G(SI_LIBFURY_GEAR_OPT_KEYS)),
    })
end

local function LootLines()
    return {
        Note(G(SI_FURYSQUALITYOFLIFE_FURYS_LOOT_HISTORY_A_SMALL_WINDOW_THAT)),
        Switch("lootHist", G(SI_FURYSQUALITYOFLIFE_SHOW_FURY_S_LOOT_HISTORY),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_LOOT_HISTORY_WINDOW_ON), QOL.RefreshLootHistory),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Under("lootHist", TickOn("lootHistMine", G(SI_FURYSQUALITYOFLIFE_ITEMS_I_GET),
            G(SI_FURYSQUALITYOFLIFE_NEW_ITEMS_IN_YOUR_BAG_OR), QOL.RefreshLootHistory)),
        Under("lootHist", TickOn("lootHistMoney", G(SI_FURYSQUALITYOFLIFE_GOLD_AND_OTHER_CURRENCIES),
            G(SI_FURYSQUALITYOFLIFE_GOLD_TEL_VAR_WRIT_VOUCHERS_AND), QOL.RefreshLootHistory)),
        Under("lootHist", Tick("lootHistGroup", G(SI_FURYSQUALITYOFLIFE_WHAT_GROUP_MEMBERS_LOOT),
            G(SI_FURYSQUALITYOFLIFE_ALSO_LISTS_WHAT_THE_PEOPLE_IN), QOL.RefreshLootHistory)),
        Sub(G(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Under("lootHist", Saved("lootHistWhere", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_SHOW_THE_WINDOW),
            tooltip = G(SI_FURYSQUALITYOFLIFE_ALWAYS_UP_ALL_THE_TIME_BEHIND), choices = { G(SI_LIBFURY_W_ALWAYS),
            G(SI_FURYSQUALITYOFLIFE_OUT_IN_THE_WORLD) }, choicesValues = { "always", "world" },
            default = "always" }, QOL.RefreshLootHistory)),
        { type = "checkbox", name = G(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_OWN_LOOT), default = false,
            field = "lootHideGame",
            tooltip = G(SI_FURYSQUALITYOFLIFE_TURNS_OFF_THE_GAME_S_LOOT),
            getFunc = function() return QOL.GameLootListHidden() end,
            setFunc = function(value) QOL.HideGameLootList(value) end },
    }
end

local function LootLook()
    return {
        Sub(G(SI_LIBFURY_W_LOOK)),
        Under("lootHist", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_LINES_TO_KEEP),
            tooltip = G(SI_FURYSQUALITYOFLIFE_THE_WINDOW_AND_THE_SAVED_LIST), min = 50, max = 1000, step = 50,
            getFunc = function() return QOL.SV().lootHistLines end,
            setFunc = function(value) QOL.SetLootHistLines(value) end, default = 200 }),
        Under("lootHist", Saved("lootHistFont", { type = "slider", name = G(SI_FURYSQUALITYOFLIFE_TEXT_SIZE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_THE_SIZE_OF_THE_TEXT_IN), min = 10, max = 20, step = 1,
            default = 12 }, QOL.RefreshLootHistory)),
        Under("lootHist", TickOn("lootHistTime", G(SI_FURYSQUALITYOFLIFE_TIME_ON_EACH_LINE),
            G(SI_FURYSQUALITYOFLIFE_PUTS_THE_TIME_YOU_GOT_IT))),
        Under("lootHist", Tick("lootHistMatch", G(SI_FURYSQUALITYOFLIFE_MATCH_THE_MAIN_CHAT),
            G(SI_FURYSQUALITYOFLIFE_THE_BACKGROUND_LOOKS_LIKE_YOUR_MAIN), QOL.RefreshLootHistory)),
        Unless(function() return not QOL.SV().lootHist or QOL.SV().lootHistMatch end, Saved("lootHistAlpha", {
            type = "slider", name = G(SI_FURYSQUALITYOFLIFE_BACKGROUND),
            tooltip = G(SI_FURYSQUALITYOFLIFE_HOW_DARK_THE_WINDOW_S_BACKGROUND), min = 0, max = 100, step = 5,
            default = 70 }, QOL.RefreshLootHistory)),
        Under("lootHist", Tick("lootHistLock", G(SI_FURYSQUALITYOFLIFE_LOCK_THE_WINDOW),
            G(SI_FURYSQUALITYOFLIFE_STOPS_MOVING_AND_RESIZING_THE_WINDOW), QOL.RefreshLootHistory)),
        Under("lootHist", Button(G(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOT),
            G(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_ITS), QOL.ResetLootHistSpot)),
        OtherAddons(),
    }
end

function B.LootHistory()
    return Box(G(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY), On("lootHist"), LootLines(), LootLook())
end

function B.RefineAll()
    return Box(G(SI_FURYSQUALITYOFLIFE_REFINE_ALL), On("refineAll", "autoRefine"), {
        Note(G(SI_FURYSQUALITYOFLIFE_ADDS_A_REFINE_ALL_BUTTON_ON_THE)),
        Switch("refineAll", G(SI_FURYSQUALITYOFLIFE_REFINE_ALL_AND_SELECT_NONE_BUTTONS),
            G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REFINE_ALL_BUTTON_AND), QOL.RefreshSelectAll),
        Note(G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_OPEN_A_BLACKSMITHING_CLOTHING_WOODWORKING),
            G(SI_FURYSQUALITYOFLIFE_AUTO_REFINE)),
        Switch("autoRefine", G(SI_FURYSQUALITYOFLIFE_REFINE_BY_ITSELF_WHEN_I_OPEN),
            G(SI_FURYSQUALITYOFLIFE_REFINES_THE_RAW_MATERIALS_IN_YOUR), QOL.RefreshAutoRefine),
        Under("autoRefine", TickOn("refineNeedMeticulous",
            G(SI_FURYSQUALITYOFLIFE_ONLY_WITH_METICULOUS_DISASSEMBLY_MAXED),
            G(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_METICULOUS_DISASSEMBLY_CHAMPION_CRA))),
        Under("autoRefine", TickOn("refineNeedExtraction",
            G(SI_FURYSQUALITYOFLIFE_ONLY_WITH_THE_EXTRACTION_PASSIVE_MAXED),
            G(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_THAT_CRAFT_S_EXTRACTION_2))),
        Under("autoRefine", TickOn("refineNeedRoom", G(SI_FURYSQUALITYOFLIFE_ONLY_WHEN_MY_BAG_HAS_ROOM),
            G(SI_FURYSQUALITYOFLIFE_WAITS_WHEN_YOUR_BAG_HAS_FEWER_2))),
        Under("autoRefine", Tick("refineSkipGrains", G(SI_FURYSQUALITYOFLIFE_LEAVE_OUT_JEWELRY_GRAINS),
            G(SI_FURYSQUALITYOFLIFE_TERNE_IRIDIUM_ZIRCON_AND_CHROMIUM_GRAINS))),
        QOL.Theme.ChatLines("refine", G(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_S_LINES_ONE_PER)),
    })
end

function B.SneakLoot()
    return Box(G(SI_FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT), On("stolenSneak"), {
        Note(G(SI_FURYSQUALITYOFLIFE_WHILE_YOU_ARE_HIDDEN_CROUCHED_WITH_2)),
        Switch("stolenSneak", G(SI_FURYSQUALITYOFLIFE_TAKE_STOLEN_ITEMS_WHILE_HIDDEN),
            G(SI_FURYSQUALITYOFLIFE_TURNS_THE_GAME_S_AUTO_LOOT), QOL.RefreshStolenLoot),
        OtherAddons(),
    })
end

function B.StickerbookBind()
    return Box(G(SI_FURYSQUALITYOFLIFE_STICKERBOOK_BIND), On("bindOnLoot", "bindAtVendor"), {
        Note(G(SI_FURYSQUALITYOFLIFE_GEAR_THAT_BINDS_WHEN_EQUIPPED_ONLY_GOES)),
        Cmd(SI_FURYSQUALITYOFLIFE_FQOL_BIND_BIND_YOUR_UNCOLLECTED_SET),
        Button(G(SI_FURYSQUALITYOFLIFE_BIND_SET_PIECES), G(SI_FURYSQUALITYOFLIFE_FINDS_THE_UNCOLLECTED_SET_PIECES_IN),
            QOL.BindForCollection),
        Saved("bindQuality", { type = "dropdown", name = G(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_TO_BIND),
            tooltip = G(SI_FURYSQUALITYOFLIFE_PIECES_BETTER_THAN_THIS_ARE_NEVER), choices = QualityChoices(),
            choicesValues = { 1, 2, 3, 4, 5 }, default = ITEM_FUNCTIONAL_QUALITY_ARTIFACT }),
        Switch("bindOnLoot", G(SI_FURYSQUALITYOFLIFE_BIND_WHEN_LOOTED),
            G(SI_FURYSQUALITYOFLIFE_BINDS_NEW_UNCOLLECTED_SET_PIECES_AS), QOL.RefreshBind),
        Switch("bindAtVendor", G(SI_FURYSQUALITYOFLIFE_BIND_WHEN_A_VENDOR_OPENS),
            G(SI_FURYSQUALITYOFLIFE_EACH_TIME_YOU_OPEN_A_MERCHANT), QOL.RefreshBind),
        Switch("bindTradeable", G(SI_FURYSQUALITYOFLIFE_ALSO_BIND_GROUP_LOOT_YOU_COULD),
            G(SI_FURYSQUALITYOFLIFE_DUNGEON_AND_TRIAL_DROPS_BIND_WHEN)),
    })
end
