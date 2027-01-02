-- Fury's Quality of Life - settings page, the group "Gear and bags": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, OtherAddons = P.Box, P.On, P.Sub, P.Note, P.OtherAddons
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
    if QOL.ArmoryMoved() then return Text(SI_FURYSQUALITYOFLIFE_ARMORY_OLD_TOOLSET) end
    if QOL.ArmoryLooksElsewhere() then return Text(SI_FURYSQUALITYOFLIFE_ARMORY_LOOK_RESTS) end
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
    return { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_TRAITS_TO_KEEP), multiSelect = true,
        multiSelectTextFormatter = Text(SI_FURYSQUALITYOFLIFE_TEXT), multiSelectNoSelectionText = Text(SI_FURYSQUALITYOFLIFE_NONE),
        tooltip = Text(SI_FURYSQUALITYOFLIFE_TICK_EVERY_TRAIT_YOU_WANT_TO), choices = names, choicesValues = QOL.TraitKeys(),
        getFunc = KeptTraits, setFunc = KeepTraits, default = {} }
end

local function GearSetsOff()
    return not QOL.GearSetsOn()
end

local function GearMenuOff()
    return GearSetsOff() or not LibFury.Gear.MenuReady()
end

local function GearMenuTip()
    local tip = Text(SI_LIBFURY_GEAR_OPT_MENU_TIP)
    if LibFury.Gear.MenuReady() then return tip end
    return tip .. "\n\n" .. Text(SI_LIBFURY_GEAR_OPT_MENU_NEEDS)
end

-- One of LibFury's own switches for the gear list, shared with Fury's Armory Toolset
local function GearTick(key, name, tip)
    return { type = "checkbox", name = name, tooltip = tip, default = false,
        getFunc = function() return LibFury.Gear.Opts()[key] == true end,
        setFunc = function(value) LibFury.Gear.SetOpt(key, value) end }
end

function B.ArmorLock()
    return Box(Text(SI_FURYSQUALITYOFLIFE_ARMOR_LOCK), On("lockButtons"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_GAMES_OWN_LOCK_ON_EVERY)),
        Switch("lockButtons", Text(SI_FURYSQUALITYOFLIFE_BUTTONS_ON_THE_INVENTORY_SCREEN),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_LOCK_WORN_GEAR_AND_UNLOCK), QOL.RefreshLockButtons),
        HalfButton(Text(SI_FURYSQUALITYOFLIFE_LOCK_WHAT_I_M_WEARING),
            Text(SI_FURYSQUALITYOFLIFE_LOCKS_EVERY_ITEM_THIS_CHARACTER_HAS), QOL.LockWorn),
        HalfButton(Text(SI_FURYSQUALITYOFLIFE_UNLOCK_WHAT_I_M_WEARING),
            Text(SI_FURYSQUALITYOFLIFE_TAKES_THE_LOCK_OFF_EVERY_ITEM), QOL.UnlockWorn),
    })
end

-- Armory style lives here only. A note shows in the two cases a switch is greyed out.
function B.ArmoryStyle()
    return Box(Text(SI_LIBFURY_W_ARMORY_STYLE), ArmoryOn, {
        { type = "description", text = ArmoryNote },
        Note(Text(SI_FURYSQUALITYOFLIFE_THE_GAMES_ARMORY_SAVES_YOUR_GEAR_SKILLS)),
        LookRests(Switch("armoryStyle", Text(SI_FURYSQUALITYOFLIFE_SAVE_MY_LOOK_WITH_ARMORY_BUILDS),
            Text(SI_FURYSQUALITYOFLIFE_SAVING_AN_ARMORY_BUILD_ALSO_SAVES), QOL.RefreshArmory)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SAVES)),
        LookRests(Switch("armoryTitle", Text(SI_FURYSQUALITYOFLIFE_THE_TITLE_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK))),
        LookRests(Switch("armoryRole", Text(SI_FURYSQUALITYOFLIFE_THE_GROUP_FINDER_ROLE_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK_2))),
        LookRests(Switch("armorySkillStyles", Text(SI_LIBFURY_W_SKILL_STYLES_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SAVE_MY_LOOK_3))),
        Sub(Text(SI_FURYSQUALITYOFLIFE_ON_THE_ARMORY_SCREEN)),
        Moved(Switch("armoryLoaded", Text(SI_FURYSQUALITYOFLIFE_CURRENT_BUILD_ON_THE_ARMORY_SCREEN),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_CURRENT_BUILD_WITH_THE_ICON), QOL.RefreshArmory)),
        LookRests(Switch("armoryShowLook", Text(SI_FURYSQUALITYOFLIFE_SHOW_THE_SAVED_LOOK_ON_THE_2),
            Text(SI_FURYSQUALITYOFLIFE_SMALL_ICONS_AT_THE_RIGHT_OF), QOL.RefreshArmory)),
        Moved(Switch("armoryLock", Text(SI_FURYSQUALITYOFLIFE_LOCK_BUTTON_FOR_ARMORY_BUILDS),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_A_LOCK_NEXT_TO_THE), QOL.RefreshArmory)),
        Moved(Switch("armorySort", Text(SI_FURYSQUALITYOFLIFE_SORT_THE_ARMORY_BUILDS),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_SORT_AT_THE_TOP_RIGHT), QOL.RefreshArmory)),
        Moved(Switch("armoryNames", Text(SI_LIBFURY_W_SUGGEST_BUILD_NAMES),
            Text(SI_FURYSQUALITYOFLIFE_ADDS_SUGGEST_A_NAME_TO_THE), QOL.RefreshArmory)),
        Unless(function() return QOL.ArmoryMoved() end, Button(Text(SI_FURYSQUALITYOFLIFE_SHOW_SAVED_STYLES),
            Text(SI_FURYSQUALITYOFLIFE_LISTS_IN_YOUR_CHAT_WINDOW_WHAT), QOL.ShowArmoryLooks)),
        QOL.Theme.ChatLines("armory"),
    })
end

local function OpenAllPart()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_UNDER)),
        Switch("openAll", Text(SI_FURYSQUALITYOFLIFE_OPEN_ALL_BUTTON),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_OPEN_ALL_UNDER_YOUR_WEAPONS), QOL.RefreshOpenAllButtons),
        Saved("openAllSlots", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_STOP_WHEN_FREE_BAG_SLOTS_DROP),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_OPEN_ALL_FILLET_ALL_AND_AUTO), min = 0, max = 20, step = 1,
            default = 5 }),
        Button(Text(SI_FURYSQUALITYOFLIFE_OPEN_ALL_2), Text(SI_FURYSQUALITYOFLIFE_OPENS_EVERY_CONTAINER_IN_YOUR_BAG),
            QOL.OpenAll),
    }
end

-- Bonus containers as they land (idea from Kyzderp's Derps)
local function BonusContainers()
    return {
        Sub(Text(SI_FURYSQUALITYOFLIFE_BONUS_CONTAINERS_2)),
        Switch("bonusOpen", Text(SI_FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND_2),
            Text(SI_FURYSQUALITYOFLIFE_EACH_CONTAINER_TICKED_BELOW_IS_OPENED), QOL.RefreshAutoBonus),
        Under("bonusOpen", TickOn("bonusCrow", Text(SI_FURYSQUALITYOFLIFE_CROW_TOUCHED_CLOCKWORK_COFFER),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusMirri", Text(SI_FURYSQUALITYOFLIFE_MIRRI_S_HIDDEN_TREASURE_BAG),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusPelinal", Text(SI_FURYSQUALITYOFLIFE_PELINAL_S_BOON_BOX),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusToxin", Text(SI_FURYSQUALITYOFLIFE_TOXIN_SATCHEL),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusGunny", Text(SI_FURYSQUALITYOFLIFE_WET_GUNNY_SACK),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusBounty", Text(SI_FURYSQUALITYOFLIFE_ZENITHAR_S_BOUNTY),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Under("bonusOpen", TickOn("bonusParcel", Text(SI_FURYSQUALITYOFLIFE_ZENITHAR_S_DELIGHTFUL_PARCEL),
            Text(SI_FURYSQUALITYOFLIFE_OPENED_AS_IT_LANDS_WHILE_OPEN))),
        Button(Text(SI_FURYSQUALITYOFLIFE_OPEN_THEM_NOW), Text(SI_FURYSQUALITYOFLIFE_OPENS_THE_TICKED_BONUS_CONTAINERS_IN),
            QOL.OpenBonusNow),
        OtherAddons(),
    }
end

function B.Containers()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CONTAINERS_2), On("openAll", "bonusOpen"), OpenAllPart(), BonusContainers())
end

-- Nothing runs until an order is added (CraftOrder.lua).
function B.CraftOrder()
    return Box(Text(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER), nil, {
        Note(Text(SI_FURYSQUALITYOFLIFE_CRAFT_DESC)),
        Button(Text(SI_FURYSQUALITYOFLIFE_CRAFT_OPEN), Text(SI_FURYSQUALITYOFLIFE_CRAFT_OPEN_TIP), QOL.ToggleCraftOrder),
        TickOn("craftAsk", Text(SI_FURYSQUALITYOFLIFE_CRAFT_ASK_SETTING), Text(SI_FURYSQUALITYOFLIFE_CRAFT_ASK_SETTING_TIP)),
    })
end

local function SelectAllBox()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_ADDS_A_SELECT_ALL_BUTTON_NEXT_TO)),
        Switch("selectAll", Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_BUTTONS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_SELECT_ALL_BUTTON_AND), QOL.RefreshSelectAll),
        Switch("keepFilled", Text(SI_FURYSQUALITYOFLIFE_KEEP_THE_SLOT_FILLED),
            Text(SI_FURYSQUALITYOFLIFE_AFTER_YOU_CLICK_SELECT_ALL_EACH)),
        Note(Text(SI_FURYSQUALITYOFLIFE_UNTICK_A_SCREEN_TO_HIDE_SELECT), Text(SI_FURYSQUALITYOFLIFE_SHOW_THE_BUTTONS_AT)),
        TickOn("atBlacksmith", Text(SI_TRADESKILLTYPE1), Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON),
            QOL.RefreshSelectAll),
        TickOn("atClothier", Text(SI_TRADESKILLTYPE2), Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_2),
            QOL.RefreshSelectAll),
        TickOn("atWoodworking", Text(SI_TRADESKILLTYPE6), Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_3),
            QOL.RefreshSelectAll),
        TickOn("atJewelry", Text(SI_FURYSQUALITYOFLIFE_JEWELRY_2),
            Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_4), QOL.RefreshSelectAll),
        TickOn("atEnchanting", Text(SI_TRADESKILLTYPE3), Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_5),
            QOL.RefreshSelectAll),
        TickOn("atAssistant", Text(SI_FURYSQUALITYOFLIFE_DECONSTRUCTION_ASSISTANT),
            Text(SI_FURYSQUALITYOFLIFE_SELECT_ALL_AND_SELECT_NONE_ON_6), QOL.RefreshSelectAll),
        Switch("listSelected", Text(SI_FURYSQUALITYOFLIFE_LIST_WHAT_WAS_SELECTED_IN_CHAT),
            Text(SI_FURYSQUALITYOFLIFE_AFTER_SELECT_ALL_CHAT_LINES_WITH)),
    }
end

local function SelectAllPicks()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_PLAIN_GEAR_AND_GLYPHS_ARE_ALWAYS_PICKED),
            Text(SI_FURYSQUALITYOFLIFE_WHAT_SELECT_ALL_MAY_PICK_UP)),
        Switch("takeSets", Text(SI_FURYSQUALITYOFLIFE_SET_ITEMS_2), Text(SI_FURYSQUALITYOFLIFE_OFF_GEAR_THAT_BELONGS_TO_AN)),
        Switch("takeUncollected", Text(SI_FURYSQUALITYOFLIFE_SET_PIECES_YOU_HAVE_NOT_COLLECTED_2),
            Text(SI_FURYSQUALITYOFLIFE_ONLY_MATTERS_WHEN_SET_ITEMS_IS)),
        Switch("takeResearch", Text(SI_FURYSQUALITYOFLIFE_GEAR_WITH_A_TRAIT_YOU_CAN_2),
            Text(SI_FURYSQUALITYOFLIFE_OFF_GEAR_WHOSE_TRAIT_THIS_CHARACTER)),
        Switch("takeCrafted", Text(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR_2),
            Text(SI_FURYSQUALITYOFLIFE_OFF_GEAR_MADE_BY_A_PLAYER)),
        Switch("takeArmory", Text(SI_FURYSQUALITYOFLIFE_GEAR_IN_AN_ARMORY_BUILD_2),
            Text(SI_FURYSQUALITYOFLIFE_OFF_GEAR_SAVED_IN_ONE_OF)),
    }
end

local function SelectAllLeavesOut()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_EACH_SWITCH_KEEPS_ONE_MORE_KIND), Text(SI_FURYSQUALITYOFLIFE_ALSO_LEAVE_OUT)),
        Switch("skipTradeable", Text(SI_FURYSQUALITYOFLIFE_GEAR_YOU_CAN_STILL_TRADE_WITH_2),
            Text(SI_FURYSQUALITYOFLIFE_ON_BIND_ON_PICKUP_GEAR_THAT)),
        Switch("skipBound", Text(SI_FURYSQUALITYOFLIFE_BOUND_GEAR_2),
            Text(SI_FURYSQUALITYOFLIFE_ON_GEAR_BOUND_TO_YOU_PICKED)),
        Switch("skipRetraited", Text(SI_FURYSQUALITYOFLIFE_RETRAITED_GEAR_2),
            Text(SI_FURYSQUALITYOFLIFE_ON_GEAR_WHOSE_TRAIT_WAS_CHANGED)),
        Switch("skipReconstructed", Text(SI_FURYSQUALITYOFLIFE_RECONSTRUCTED_GEAR_2),
            Text(SI_FURYSQUALITYOFLIFE_ON_GEAR_MADE_AT_A_RECONSTRUCTION)),
        TraitDrop(),
    }
end

local function SelectAllQuality()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_ANYTHING_BETTER_IS_LEFT_OUT_JEWELRY),
            Text(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_TO_PICK_UP)),
        Saved("maxQuality", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_2),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_ARMOR_AND_WEAPONS_BETTER_THAN_THIS), choices = QualityChoices(),
            choicesValues = { 1, 2, 3, 4, 5 }, default = ITEM_FUNCTIONAL_QUALITY_ARCANE }),
        QualityDrop(Text(SI_FURYSQUALITYOFLIFE_JEWELRY_2), "jewelry", "maxQualityJewelry",
            Text(SI_FURYSQUALITYOFLIFE_RINGS_AND_NECKLACES_BETTER_THAN_THIS)),
        QualityDrop(Text(SI_FURYSQUALITYOFLIFE_GLYPHS_2), "glyph", "maxQualityGlyphs",
            Text(SI_FURYSQUALITYOFLIFE_GLYPHS_BETTER_THAN_THIS_ARE_LEFT)),
    }
end

local function AutoDeconstruct()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_OPEN_A_DECONSTRUCT_SCREEN_TICKED),
            Text(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT)),
        Switch("autoDecon", Text(SI_FURYSQUALITYOFLIFE_DECONSTRUCT_BY_ITSELF_WHEN_I_OPEN),
            Text(SI_FURYSQUALITYOFLIFE_DECONSTRUCTS_AT_A_STATION_ENCHANTING_TABLE), QOL.RefreshAutoDecon),
        Under("autoDecon", TickOn("deconAsk", Text(SI_FURYSQUALITYOFLIFE_ASK_ME_FIRST_WITH_A_POP),
            Text(SI_FURYSQUALITYOFLIFE_A_POP_UP_LISTS_EVERY_ITEM))),
        Under("autoDecon", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_FOR_AUTO),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_LEAVES_OUT_ANYTHING_BETTER),
            choices = QualityChoices(), choicesValues = { 1, 2, 3, 4, 5 },
            getFunc = function() return QOL.SV().autoDeconQuality or ITEM_FUNCTIONAL_QUALITY_MAGIC end,
            setFunc = function(value) QOL.SV().autoDeconQuality = value end,
            default = ITEM_FUNCTIONAL_QUALITY_MAGIC }),
        Under("autoDecon", TickOn("deconSkipCrafted", Text(SI_FURYSQUALITYOFLIFE_LEAVE_OUT_GEAR_CRAFTED_BY_A),
            Text(SI_FURYSQUALITYOFLIFE_CRAFTED_GEAR_IS_NEVER_AUTO_DECONSTRUCTED))),
        Under("autoDecon", Tick("deconBank", Text(SI_FURYSQUALITYOFLIFE_ALSO_DECONSTRUCT_FROM_MY_BANK),
            Text(SI_FURYSQUALITYOFLIFE_OFF_ONLY_YOUR_BAG_ON_ITEMS))),
        Under("autoDecon", TickOn("deconNeedMeticulous",
            Text(SI_FURYSQUALITYOFLIFE_ONLY_WITH_METICULOUS_DISASSEMBLY_MAXED),
            Text(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_METICULOUS_DISASSEMBLY_CHAMPION_CRA))),
        Under("autoDecon", TickOn("deconNeedExtraction",
            Text(SI_FURYSQUALITYOFLIFE_ONLY_WITH_THE_EXTRACTION_PASSIVE_MAXED),
            Text(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_THAT_CRAFT_S_EXTRACTION))),
        Under("autoDecon", TickOn("deconNeedRoom", Text(SI_FURYSQUALITYOFLIFE_ONLY_WHEN_MY_BAG_HAS_ROOM),
            Text(SI_FURYSQUALITYOFLIFE_WAITS_WHEN_YOUR_BAG_HAS_FEWER))),
        QOL.Theme.ChatLines("decon", Text(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT_S_LINES_ONE_PER)),
    }
end

function B.Deconstruct()
    return Box(Text(SI_LIBFURY_W_DECONSTRUCT), On("selectAll", "autoDecon"), SelectAllBox(), SelectAllPicks(),
        SelectAllLeavesOut(), SelectAllQuality(), AutoDeconstruct())
end

-- Writ ids as WritWorthy lists them (credited on the ESOUI page only)
function B.DestroyWrits()
    return Box(Text(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2), On("destroyWrits"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_4)),
        Switch("destroyWrits", Text(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_BUTTON),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_DESTROY_EVENT_WRITS_UNDER_YOUR), QOL.RefreshOpenAllButtons),
        Button(Text(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_NOW),
            Text(SI_FURYSQUALITYOFLIFE_DESTROYS_EVERY_EVENT_WRIT_IN_YOUR), QOL.DestroyEventWrits),
    })
end

-- The chat box can't open under a menu, so the button leaves it first.
local function LinkFromHere()
    QOL.HideStart()
    SCENE_MANAGER:ShowBaseScene()
    zo_callLater(QOL.LinkGear, 300)
end

function B.LinkGear()
    return Box(Text(SI_FURYSQUALITYOFLIFE_LINK_GEAR), nil, {
        Note(Text(SI_FURYSQUALITYOFLIFE_LINK_GEAR_TEXT)),
        Button(Text(SI_FURYSQUALITYOFLIFE_LINK_GEAR), Text(SI_FURYSQUALITYOFLIFE_LINK_GEAR_TIP), LinkFromHere),
    })
end

function B.GearCheck()
    return Box(Text(SI_FURYSQUALITYOFLIFE_GEAR_CHECK), On("gearCheck"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP_3)),
        Switch("gearCheck", Text(SI_FURYSQUALITYOFLIFE_CHECK_MY_GEAR_WHEN_I_ARRIVE),
            Text(SI_FURYSQUALITYOFLIFE_CHECKS_WHAT_IS_TICKED_BELOW_A), QOL.RefreshGearCheck),
        Under("gearCheck", TickOn("gearOnQueue", Text(SI_FURYSQUALITYOFLIFE_ALSO_WHEN_THE_QUEUE_POPS),
            Text(SI_FURYSQUALITYOFLIFE_ALSO_CHECKS_WHEN_THE_GROUP_FINDER))),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_CHECKS)),
        Under("gearCheck", TickOn("gearEmpty", Text(SI_FURYSQUALITYOFLIFE_EMPTY_GEAR_SLOTS),
            Text(SI_FURYSQUALITYOFLIFE_AN_ARMOR_JEWELRY_OR_WEAPON_SLOT))),
        Under("gearCheck", TickOn("gearSets", Text(SI_FURYSQUALITYOFLIFE_SETS_SHORT_OR_OVER),
            Text(SI_FURYSQUALITYOFLIFE_A_SET_SHORT_OF_ITS_FULL))),
        Unless(function() return not (QOL.SV().gearCheck and QOL.SV().gearSets) end, Tick("gearOneMonster",
            Text(SI_FURYSQUALITYOFLIFE_ONE_MONSTER_PIECE_IS_FINE), Text(SI_FURYSQUALITYOFLIFE_TICK_IT_IF_YOU_WEAR_A))),
        Under("gearCheck", TickOn("gearMundus", Text(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE),
            Text(SI_FURYSQUALITYOFLIFE_NO_MUNDUS_STONE_BOON_ON_YOU))),
        Under("gearCheck", Tick("gearWeight", Text(SI_FURYSQUALITYOFLIFE_ARMOR_WEIGHT_FOR_MY_ROLE),
            Text(SI_FURYSQUALITYOFLIFE_USES_YOUR_GROUP_FINDER_ROLE_TANK))),
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Under("gearCheck", TickOn("gearPopup", Text(SI_FURYSQUALITYOFLIFE_SHOW_IT_AS_A_POP_UP),
            Text(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_WITH))),
        Button(Text(SI_FURYSQUALITYOFLIFE_CHECK_NOW), Text(SI_FURYSQUALITYOFLIFE_CHECKS_YOUR_GEAR_NOW_WHEREVER_YOU),
            QOL.GearCheckNow),
    })
end

-- LibFury's gear sets, carry kits and groups, the same list as Fury's Armory Toolset. The three
-- switches under it are shared with it.
function B.GearSets()
    return Box(Text(SI_LIBFURY_GEAR_BOX), On("gearSetsBank"), {
        Note(Text(SI_LIBFURY_GEAR_BOX_TIP)),
        Switch("gearSetsBank", Text(SI_LIBFURY_GEAR_BOX), Text(SI_LIBFURY_GEAR_BOX_TIP), QOL.RefreshGearSets),
        Unless(GearSetsOff, GearTick("side", Text(SI_LIBFURY_GEAR_OPT_SIDE), Text(SI_LIBFURY_GEAR_OPT_SIDE_TIP))),
        Unless(GearSetsOff, GearTick("bagSide", Text(SI_LIBFURY_GEAR_OPT_BAG), Text(SI_LIBFURY_GEAR_OPT_BAG_TIP))),
        Unless(GearMenuOff, GearTick("menu", Text(SI_LIBFURY_GEAR_OPT_MENU), GearMenuTip())),
        Note(Text(SI_LIBFURY_GEAR_OPT_KEYS)),
    })
end

local function LootLines()
    return {
        Note(Text(SI_FURYSQUALITYOFLIFE_FURYS_LOOT_HISTORY_A_SMALL_WINDOW_THAT)),
        Switch("lootHist", Text(SI_FURYSQUALITYOFLIFE_SHOW_FURY_S_LOOT_HISTORY),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_LOOT_HISTORY_WINDOW_ON), QOL.RefreshLootHistory),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_SHOWS)),
        Under("lootHist", TickOn("lootHistMine", Text(SI_FURYSQUALITYOFLIFE_ITEMS_I_GET),
            Text(SI_FURYSQUALITYOFLIFE_NEW_ITEMS_IN_YOUR_BAG_OR), QOL.RefreshLootHistory)),
        Under("lootHist", TickOn("lootHistMoney", Text(SI_FURYSQUALITYOFLIFE_GOLD_AND_OTHER_CURRENCIES),
            Text(SI_FURYSQUALITYOFLIFE_GOLD_TEL_VAR_WRIT_VOUCHERS_AND), QOL.RefreshLootHistory)),
        Under("lootHist", Tick("lootHistGroup", Text(SI_FURYSQUALITYOFLIFE_WHAT_GROUP_MEMBERS_LOOT),
            Text(SI_FURYSQUALITYOFLIFE_ALSO_LISTS_WHAT_THE_PEOPLE_IN), QOL.RefreshLootHistory)),
        Sub(Text(SI_FURYSQUALITYOFLIFE_WHEN_IT_SHOWS)),
        Under("lootHist", Saved("lootHistWhere", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_SHOW_THE_WINDOW),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_ALWAYS_UP_ALL_THE_TIME_BEHIND), choices = { Text(SI_LIBFURY_W_ALWAYS),
            Text(SI_FURYSQUALITYOFLIFE_OUT_IN_THE_WORLD) }, choicesValues = { "always", "world" },
            default = "always" }, QOL.RefreshLootHistory)),
        { type = "checkbox", name = Text(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_OWN_LOOT), default = false,
            field = "lootHideGame",
            tooltip = Text(SI_FURYSQUALITYOFLIFE_TURNS_OFF_THE_GAME_S_LOOT),
            getFunc = function() return QOL.GameLootListHidden() end,
            setFunc = function(value) QOL.HideGameLootList(value) end },
    }
end

local function LootLook()
    return {
        Sub(Text(SI_LIBFURY_W_LOOK)),
        Under("lootHist", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_LINES_TO_KEEP),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_THE_WINDOW_AND_THE_SAVED_LIST), min = 50, max = 1000, step = 50,
            getFunc = function() return QOL.SV().lootHistLines end,
            setFunc = function(value) QOL.SetLootHistLines(value) end, default = 200 }),
        Under("lootHist", Saved("lootHistFont", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_TEXT_SIZE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_THE_SIZE_OF_THE_TEXT_IN), min = 10, max = 20, step = 1,
            default = 12 }, QOL.RefreshLootHistory)),
        Under("lootHist", TickOn("lootHistTime", Text(SI_FURYSQUALITYOFLIFE_TIME_ON_EACH_LINE),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_TIME_YOU_GOT_IT))),
        Under("lootHist", Tick("lootHistMatch", Text(SI_FURYSQUALITYOFLIFE_MATCH_THE_MAIN_CHAT),
            Text(SI_FURYSQUALITYOFLIFE_THE_BACKGROUND_LOOKS_LIKE_YOUR_MAIN), QOL.RefreshLootHistory)),
        Unless(function() return not QOL.SV().lootHist or QOL.SV().lootHistMatch end, Saved("lootHistAlpha", {
            type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_BACKGROUND),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_HOW_DARK_THE_WINDOW_S_BACKGROUND), min = 0, max = 100, step = 5,
            default = 70 }, QOL.RefreshLootHistory)),
        Under("lootHist", Tick("lootHistLock", Text(SI_FURYSQUALITYOFLIFE_LOCK_THE_WINDOW),
            Text(SI_FURYSQUALITYOFLIFE_STOPS_MOVING_AND_RESIZING_THE_WINDOW), QOL.RefreshLootHistory)),
        Under("lootHist", Button(Text(SI_FURYSQUALITYOFLIFE_RESET_WINDOW_SPOT),
            Text(SI_FURYSQUALITYOFLIFE_PUTS_THE_WINDOW_BACK_IN_ITS), QOL.ResetLootHistSpot)),
        OtherAddons(),
    }
end

function B.LootHistory()
    return Box(Text(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY), On("lootHist"), LootLines(), LootLook())
end

function B.RefineAll()
    return Box(Text(SI_FURYSQUALITYOFLIFE_REFINE_ALL), On("refineAll", "autoRefine"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_ADDS_A_REFINE_ALL_BUTTON_ON_THE)),
        Switch("refineAll", Text(SI_FURYSQUALITYOFLIFE_REFINE_ALL_AND_SELECT_NONE_BUTTONS),
            Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REFINE_ALL_BUTTON_AND), QOL.RefreshSelectAll),
        Note(Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_OPEN_A_BLACKSMITHING_CLOTHING_WOODWORKING),
            Text(SI_FURYSQUALITYOFLIFE_AUTO_REFINE)),
        Switch("autoRefine", Text(SI_FURYSQUALITYOFLIFE_REFINE_BY_ITSELF_WHEN_I_OPEN),
            Text(SI_FURYSQUALITYOFLIFE_REFINES_THE_RAW_MATERIALS_IN_YOUR), QOL.RefreshAutoRefine),
        Under("autoRefine", TickOn("refineNeedMeticulous",
            Text(SI_FURYSQUALITYOFLIFE_ONLY_WITH_METICULOUS_DISASSEMBLY_MAXED),
            Text(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_METICULOUS_DISASSEMBLY_CHAMPION_CRA))),
        Under("autoRefine", TickOn("refineNeedExtraction",
            Text(SI_FURYSQUALITYOFLIFE_ONLY_WITH_THE_EXTRACTION_PASSIVE_MAXED),
            Text(SI_FURYSQUALITYOFLIFE_WAITS_UNLESS_THAT_CRAFT_S_EXTRACTION_2))),
        Under("autoRefine", TickOn("refineNeedRoom", Text(SI_FURYSQUALITYOFLIFE_ONLY_WHEN_MY_BAG_HAS_ROOM),
            Text(SI_FURYSQUALITYOFLIFE_WAITS_WHEN_YOUR_BAG_HAS_FEWER_2))),
        Under("autoRefine", Tick("refineSkipGrains", Text(SI_FURYSQUALITYOFLIFE_LEAVE_OUT_JEWELRY_GRAINS),
            Text(SI_FURYSQUALITYOFLIFE_TERNE_IRIDIUM_ZIRCON_AND_CHROMIUM_GRAINS))),
        QOL.Theme.ChatLines("refine", Text(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_S_LINES_ONE_PER)),
    })
end

function B.SneakLoot()
    return Box(Text(SI_FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT), On("stolenSneak"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_WHILE_YOU_ARE_HIDDEN_CROUCHED_WITH_2)),
        Switch("stolenSneak", Text(SI_FURYSQUALITYOFLIFE_TAKE_STOLEN_ITEMS_WHILE_HIDDEN),
            Text(SI_FURYSQUALITYOFLIFE_TURNS_THE_GAME_S_AUTO_LOOT), QOL.RefreshStolenLoot),
        OtherAddons(),
    })
end

function B.StickerbookBind()
    return Box(Text(SI_FURYSQUALITYOFLIFE_STICKERBOOK_BIND), On("bindOnLoot", "bindAtVendor"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_GEAR_THAT_BINDS_WHEN_EQUIPPED_ONLY_GOES)),
        Button(Text(SI_FURYSQUALITYOFLIFE_BIND_SET_PIECES), Text(SI_FURYSQUALITYOFLIFE_FINDS_THE_UNCOLLECTED_SET_PIECES_IN),
            QOL.BindForCollection),
        Saved("bindQuality", { type = "dropdown", name = Text(SI_FURYSQUALITYOFLIFE_BEST_QUALITY_TO_BIND),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_PIECES_BETTER_THAN_THIS_ARE_NEVER), choices = QualityChoices(),
            choicesValues = { 1, 2, 3, 4, 5 }, default = ITEM_FUNCTIONAL_QUALITY_ARTIFACT }),
        Switch("bindOnLoot", Text(SI_FURYSQUALITYOFLIFE_BIND_WHEN_LOOTED),
            Text(SI_FURYSQUALITYOFLIFE_BINDS_NEW_UNCOLLECTED_SET_PIECES_AS), QOL.RefreshBind),
        Switch("bindAtVendor", Text(SI_FURYSQUALITYOFLIFE_BIND_WHEN_A_VENDOR_OPENS),
            Text(SI_FURYSQUALITYOFLIFE_EACH_TIME_YOU_OPEN_A_MERCHANT), QOL.RefreshBind),
        Switch("bindTradeable", Text(SI_FURYSQUALITYOFLIFE_ALSO_BIND_GROUP_LOOT_YOU_COULD),
            Text(SI_FURYSQUALITYOFLIFE_DUNGEON_AND_TRIAL_DROPS_BIND_WHEN)),
    })
end
