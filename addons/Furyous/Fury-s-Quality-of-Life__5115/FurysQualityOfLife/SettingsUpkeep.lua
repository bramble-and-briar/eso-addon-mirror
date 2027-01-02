-- Fury's Quality of Life - settings page, the group "Upkeep": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Sub, Note, Switch, TickOn = P.Box, P.On, P.Sub, P.Note, P.Switch, P.TickOn
local Tick, Saved, Under, Unless, Button, SoundDrop = P.Tick, P.Saved, P.Under, P.Unless, P.Button, P.SoundDrop

local function WhereDrop(field, name, tip, refresh)
    return Saved(field, { type = "dropdown", name = name, tooltip = tip,
        choices = { Text(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY), Text(SI_FURYSQUALITYOFLIFE_EVERYWHERE) },
        choicesValues = { "instance", "always" }, default = "instance" }, refresh)
end

local function FoodOff()
    return not QOL.SV().foodWarn and not QOL.SV().foodEat
end

function B.AutoCharge()
    return Box(Text(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS), On("chargeWeapons"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_CHARGES_THE_ENCHANTED_WEAPONS_YOU_HAVE_ON),
            Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("chargeWeapons", Text(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_AN_ENCHANTED_WEAPON_YOU_HAVE_2), QOL.ChargeSwitched),
        Under("chargeWeapons", Saved("chargeAt", { type = "slider",
            name = Text(SI_FURYSQUALITYOFLIFE_CHARGE_AT_THIS_WEAPON_CHARGE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_A_WEAPON_IS_CHARGED_ONCE_ITS), min = 1, max = 99, step = 1,
            default = 20 }, QOL.ChargeSettingChanged)),
        Switch("chargeCrownFirst", Text(SI_FURYSQUALITYOFLIFE_CROWN_SOUL_GEMS_FIRST),
            Text(SI_FURYSQUALITYOFLIFE_ON_CROWN_SOUL_GEMS_FROM_THE)),
        Under("chargeWeapons", WhereDrop("chargeWhere", Text(SI_FURYSQUALITYOFLIFE_WHERE_TO_CHARGE),
            Text(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY_TO_BEGIN_WITH_GROUP), QOL.ChargeSettingChanged)),
        Note(Text(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT_3), Text(SI_FURYSQUALITYOFLIFE_WARNING)),
        Switch("chargeWarn", Text(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_A_WEAPON_NEEDS_A_CHARGE)),
        SoundDrop("chargeSound", Text(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_OUT_OF_SOUL), "NEW_NOTIFICATION"),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING), Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.OutOfGemsAlert),
        QOL.Theme.ChatLines("charge"),
    })
end

function B.AutoRepair()
    return Box(Text(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR), On("repairKits", "repairMerchant"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_REPAIRS_THE_GEAR_YOU_HAVE_ON_WITH), Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("repairKits", Text(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR_WITH_REPAIR_KITS),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_A_PIECE_OF_GEAR_YOU_2), QOL.RefreshRepair),
        Under("repairKits", Saved("repairAt", { type = "slider",
            name = Text(SI_FURYSQUALITYOFLIFE_REPAIR_AT_THIS_DURABILITY),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_A_PIECE_IS_REPAIRED_ONCE_ITS), min = 1, max = 99, step = 1,
            default = 25 })),
        Switch("repairCrownFirst", Text(SI_FURYSQUALITYOFLIFE_CROWN_REPAIR_KITS_FIRST),
            Text(SI_FURYSQUALITYOFLIFE_ON_A_CROWN_REPAIR_KIT_FROM)),
        Switch("repairBag", Text(SI_FURYSQUALITYOFLIFE_GEAR_IN_YOUR_BAG_TOO),
            Text(SI_FURYSQUALITYOFLIFE_ALSO_REPAIRS_DAMAGED_GEAR_IN_YOUR), QOL.RefreshRepair),
        Under("repairKits", WhereDrop("repairWhere", Text(SI_FURYSQUALITYOFLIFE_WHERE_TO_REPAIR),
            Text(SI_FURYSQUALITYOFLIFE_INSTANCES_GROUP_DUNGEONS_TRIALS_ARENAS_THE_2))),
        Note(Text(SI_FURYSQUALITYOFLIFE_REPAIR_WITH_GOLD_INSTEAD_OF_KITS), Text(SI_FURYSQUALITYOFLIFE_AT_MERCHANTS)),
        Switch("repairMerchant", Text(SI_FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_TALK_TO_A_MERCHANT), QOL.RefreshRepair),
        Note(Text(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT_2), Text(SI_FURYSQUALITYOFLIFE_WARNING)),
        Switch("repairWarn", Text(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_GEAR_NEEDS_A_REPAIR_AND)),
        SoundDrop("repairSound", Text(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_OUT_OF_KITS), "NEW_NOTIFICATION"),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING), Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.OutOfKitsAlert),
        QOL.Theme.ChatLines("repair"),
    })
end

-- The default food of one role: what's in your bag, filled again each time the settings open.
local foodDrops = {}

local function FillFoodDrops()
    QOL.FillFoodChoices()
    for _, name in ipairs(foodDrops) do
        local drop = _G[name]   -- made with the page's controls
        if drop then
            drop:UpdateChoices()
            drop:UpdateValue()
        end
    end
end

local function FoodDrop(role)
    local field = QOL.FOOD_ROLES[role]
    local ref = "FurysQualityOfLife_" .. field
    foodDrops[#foodDrops + 1] = ref
    return Under("foodEat", Saved(field, { type = "dropdown", name = Text("SI_LFGROLE", role),
        tooltip = Text(SI_FURYSQUALITYOFLIFE_FOOD_ROLE_TIP), choices = QOL.foodChoices.names,
        choicesValues = QOL.foodChoices.values, default = 0, reference = ref },
        function() QOL.FoodPicked(role) end))
end

local function FoodPlace(field, name)
    return Under("foodEat", TickOn(field, Text(name), Text(SI_FURYSQUALITYOFLIFE_FOOD_WHERE_NOTE)))
end

local function FoodWheelNote()
    return Text(SI_FURYSQUALITYOFLIFE_FOODKEY_NOTE) .. "\n" .. QOL.FoodWheelText()
end

function B.Food()
    foodDrops = {}
    QOL.gfListFills[#QOL.gfListFills + 1] = FillFoodDrops
    return Box(Text(SI_FURYSQUALITYOFLIFE_FOOD), On("foodEat", "foodWarn"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_AUTO_EAT_KEEPS_YOUR_FOOD_BUFF_UP), Text(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("foodEat", Text(SI_FURYSQUALITYOFLIFE_AUTO_EAT), Text(SI_FURYSQUALITYOFLIFE_WHEN_YOUR_FOOD_OR_DRINK_BUFF),
            QOL.RefreshFood),
        Under("foodEat", Saved("foodMinutes", { type = "slider",
            name = Text(SI_FURYSQUALITYOFLIFE_EAT_AGAIN_WITH_THIS_MANY_MINUTES),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_AUTO_EAT_EATS_AGAIN_ONCE_THE), min = 1, max = 30, step = 1,
            default = 5 })),
        Note(Text(SI_FURYSQUALITYOFLIFE_FOOD_ROLE_NOTE), Text(SI_FURYSQUALITYOFLIFE_FOOD_ROLE_TITLE)),
        FoodDrop(LFG_ROLE_TANK),
        FoodDrop(LFG_ROLE_HEAL),
        FoodDrop(LFG_ROLE_DPS),
        Note(FoodWheelNote, Text(SI_FURYSQUALITYOFLIFE_FOODKEY_TITLE)),
        Note(Text(SI_FURYSQUALITYOFLIFE_FOOD_WHERE_NOTE), Text(SI_FURYSQUALITYOFLIFE_WHERE_TO_EAT)),
        FoodPlace("foodDungeons", SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS_2),
        FoodPlace("foodTrials", SI_RAIDCATEGORY0),
        FoodPlace("foodArenas", SI_MAPFILTER19),
        FoodPlace("foodEndless", SI_FURYSQUALITYOFLIFE_ENDLESS_ARCHIVE),
        FoodPlace("foodBGs", SI_FURYSQUALITYOFLIFE_FOOD_BGS),
        Under("foodEat", Tick("foodElsewhere", Text(SI_FURYSQUALITYOFLIFE_FOOD_ELSEWHERE),
            Text(SI_FURYSQUALITYOFLIFE_FOOD_ELSEWHERE_TIP))),
        Under("foodEat", Tick("foodFight", Text(SI_FURYSQUALITYOFLIFE_FOOD_FIGHT),
            Text(SI_FURYSQUALITYOFLIFE_FOOD_FIGHT_TIP), QOL.RefreshFood)),
        Note(Text(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT), Text(SI_FURYSQUALITYOFLIFE_WARNING)),
        Switch("foodWarn", Text(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING),
            Text(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP_2), QOL.RefreshFood),
        SoundDrop("foodWarnSound", Text(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING_SOUND),
            Text(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_NO_FOOD_WARNING), "NEW_NOTIFICATION"),
        Unless(FoodOff, Saved("foodWarnRepeat", { type = "slider",
            name = Text(SI_FURYSQUALITYOFLIFE_REMIND_AGAIN_EVERY_THIS_MANY_MINUTES),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_WHILE_YOU_STILL_HAVE_NO_FOOD), min = 0, max = 15, step = 1,
            default = 3 })),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING), Text(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.NoFoodAlert),
        QOL.Theme.ChatLines("food"),
    })
end

function B.Reminders()
    return Box(Text(SI_FURYSQUALITYOFLIFE_REMINDERS), On("researchRemind", "ridingRemind"), {
        Sub(Text(SI_FURYSQUALITYOFLIFE_RESEARCH_REMINDER)),
        Note(Text(SI_FURYSQUALITYOFLIFE_TELLS_YOU_WHEN_THIS_CHARACTER_HAS_AN)),
        Switch("researchRemind", Text(SI_FURYSQUALITYOFLIFE_REMIND_ME_ABOUT_EMPTY_RESEARCH_SLOTS),
            Text(SI_FURYSQUALITYOFLIFE_AT_LOGIN_AND_WHEN_A_RESEARCH), QOL.RefreshReminders),
        Under("researchRemind", TickOn("researchPopup", Text(SI_FURYSQUALITYOFLIFE_SHOW_IT_ON_SCREEN_AS_A),
            Text(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_IN))),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_IT), Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REMINDER_NOW_WITH_WHAT),
            QOL.TryResearchReminder),
        Sub(Text(SI_FURYSQUALITYOFLIFE_RIDING_REMINDER)),
        Note(Text(SI_FURYSQUALITYOFLIFE_TELLS_YOU_WHEN_THIS_CHARACTER_CAN_TAKE)),
        Switch("ridingRemind", Text(SI_FURYSQUALITYOFLIFE_REMIND_ME_WHEN_A_RIDING_LESSON),
            Text(SI_FURYSQUALITYOFLIFE_AT_LOGIN_AND_WHEN_THE_WAIT), QOL.RefreshReminders),
        Under("ridingRemind", TickOn("ridingPopup", Text(SI_FURYSQUALITYOFLIFE_SHOW_IT_ON_SCREEN_AS_A),
            Text(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_IN))),
        Button(Text(SI_FURYSQUALITYOFLIFE_TRY_IT), Text(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REMINDER_NOW_LESSON_READY),
            QOL.TryRidingReminder),
        QOL.Theme.ChatLines("reminders", Text(SI_FURYSQUALITYOFLIFE_SHARED_BY_THE_RESEARCH_AND_RIDING)),
    })
end
