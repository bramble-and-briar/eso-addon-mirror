-- Fury's Quality of Life - settings page, the group "Upkeep": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local G = GetString
local Box, On, Sub, Note, Switch, TickOn = P.Box, P.On, P.Sub, P.Note, P.Switch, P.TickOn
local Saved, Under, Unless, Button, SoundDrop = P.Saved, P.Under, P.Unless, P.Button, P.SoundDrop

local function WhereDrop(field, name, tip, refresh)
    return Saved(field, { type = "dropdown", name = name, tooltip = tip,
        choices = { G(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY), G(SI_FURYSQUALITYOFLIFE_EVERYWHERE) },
        choicesValues = { "instance", "always" }, default = "instance" }, refresh)
end

local function FoodOff()
    return not QOL.SV().foodWarn and not QOL.SV().foodEat
end

function B.AutoCharge()
    return Box(G(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS), On("chargeWeapons"), {
        Note(G(SI_FURYSQUALITYOFLIFE_CHARGES_THE_ENCHANTED_WEAPONS_YOU_HAVE_ON),
            G(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("chargeWeapons", G(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS),
            G(SI_FURYSQUALITYOFLIFE_WHEN_AN_ENCHANTED_WEAPON_YOU_HAVE_2), QOL.ChargeSwitched),
        Under("chargeWeapons", Saved("chargeAt", { type = "slider",
            name = G(SI_FURYSQUALITYOFLIFE_CHARGE_AT_THIS_WEAPON_CHARGE),
            tooltip = G(SI_FURYSQUALITYOFLIFE_A_WEAPON_IS_CHARGED_ONCE_ITS), min = 1, max = 99, step = 1,
            default = 20 }, QOL.ChargeSettingChanged)),
        Switch("chargeCrownFirst", G(SI_FURYSQUALITYOFLIFE_CROWN_SOUL_GEMS_FIRST),
            G(SI_FURYSQUALITYOFLIFE_ON_CROWN_SOUL_GEMS_FROM_THE)),
        Under("chargeWeapons", WhereDrop("chargeWhere", G(SI_FURYSQUALITYOFLIFE_WHERE_TO_CHARGE),
            G(SI_FURYSQUALITYOFLIFE_INSTANCES_ONLY_TO_BEGIN_WITH_GROUP), QOL.ChargeSettingChanged)),
        Note(G(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT_3), G(SI_FURYSQUALITYOFLIFE_WARNING)),
        Switch("chargeWarn", G(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING),
            G(SI_FURYSQUALITYOFLIFE_WHEN_A_WEAPON_NEEDS_A_CHARGE)),
        SoundDrop("chargeSound", G(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING_SOUND),
            G(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_OUT_OF_SOUL), "NEW_NOTIFICATION"),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING), G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.OutOfGemsAlert),
        QOL.Theme.ChatLines("charge"),
    })
end

function B.AutoRepair()
    return Box(G(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR), On("repairKits", "repairMerchant"), {
        Note(G(SI_FURYSQUALITYOFLIFE_REPAIRS_THE_GEAR_YOU_HAVE_ON_WITH), G(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("repairKits", G(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR_WITH_REPAIR_KITS),
            G(SI_FURYSQUALITYOFLIFE_WHEN_A_PIECE_OF_GEAR_YOU_2), QOL.RefreshRepair),
        Under("repairKits", Saved("repairAt", { type = "slider",
            name = G(SI_FURYSQUALITYOFLIFE_REPAIR_AT_THIS_DURABILITY),
            tooltip = G(SI_FURYSQUALITYOFLIFE_A_PIECE_IS_REPAIRED_ONCE_ITS), min = 1, max = 99, step = 1,
            default = 25 })),
        Switch("repairCrownFirst", G(SI_FURYSQUALITYOFLIFE_CROWN_REPAIR_KITS_FIRST),
            G(SI_FURYSQUALITYOFLIFE_ON_A_CROWN_REPAIR_KIT_FROM)),
        Switch("repairBag", G(SI_FURYSQUALITYOFLIFE_GEAR_IN_YOUR_BAG_TOO),
            G(SI_FURYSQUALITYOFLIFE_ALSO_REPAIRS_DAMAGED_GEAR_IN_YOUR), QOL.RefreshRepair),
        Under("repairKits", WhereDrop("repairWhere", G(SI_FURYSQUALITYOFLIFE_WHERE_TO_REPAIR),
            G(SI_FURYSQUALITYOFLIFE_INSTANCES_GROUP_DUNGEONS_TRIALS_ARENAS_THE_2))),
        Note(G(SI_FURYSQUALITYOFLIFE_REPAIR_WITH_GOLD_INSTEAD_OF_KITS), G(SI_FURYSQUALITYOFLIFE_AT_MERCHANTS)),
        Switch("repairMerchant", G(SI_FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS),
            G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_TALK_TO_A_MERCHANT), QOL.RefreshRepair),
        Note(G(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT_2), G(SI_FURYSQUALITYOFLIFE_WARNING)),
        Switch("repairWarn", G(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING),
            G(SI_FURYSQUALITYOFLIFE_WHEN_GEAR_NEEDS_A_REPAIR_AND)),
        SoundDrop("repairSound", G(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING_SOUND),
            G(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_OUT_OF_KITS), "NEW_NOTIFICATION"),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING), G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.OutOfKitsAlert),
        QOL.Theme.ChatLines("repair"),
    })
end

function B.Food()
    return Box(G(SI_FURYSQUALITYOFLIFE_FOOD), On("foodEat", "foodWarn"), {
        Note(G(SI_FURYSQUALITYOFLIFE_AUTO_EAT_KEEPS_YOUR_FOOD_BUFF_UP), G(SI_FURYSQUALITYOFLIFE_WHAT_IT_DOES)),
        Switch("foodEat", G(SI_FURYSQUALITYOFLIFE_AUTO_EAT), G(SI_FURYSQUALITYOFLIFE_WHEN_YOUR_FOOD_OR_DRINK_BUFF),
            QOL.RefreshFood),
        Under("foodEat", Saved("foodMinutes", { type = "slider",
            name = G(SI_FURYSQUALITYOFLIFE_EAT_AGAIN_WITH_THIS_MANY_MINUTES),
            tooltip = G(SI_FURYSQUALITYOFLIFE_AUTO_EAT_EATS_AGAIN_ONCE_THE), min = 1, max = 30, step = 1,
            default = 5 })),
        Under("foodEat", WhereDrop("foodWhere", G(SI_FURYSQUALITYOFLIFE_WHERE_TO_EAT),
            G(SI_FURYSQUALITYOFLIFE_INSTANCES_GROUP_DUNGEONS_TRIALS_ARENAS_THE))),
        Note(G(SI_FURYSQUALITYOFLIFE_A_SHORT_FLASH_AND_A_CHAT), G(SI_FURYSQUALITYOFLIFE_WARNING)),
        Switch("foodWarn", G(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING),
            G(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP_2), QOL.RefreshFood),
        SoundDrop("foodWarnSound", G(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING_SOUND),
            G(SI_FURYSQUALITYOFLIFE_THE_SOUND_THE_NO_FOOD_WARNING), "NEW_NOTIFICATION"),
        Unless(FoodOff, Saved("foodWarnRepeat", { type = "slider",
            name = G(SI_FURYSQUALITYOFLIFE_REMIND_AGAIN_EVERY_THIS_MANY_MINUTES),
            tooltip = G(SI_FURYSQUALITYOFLIFE_WHILE_YOU_STILL_HAVE_NO_FOOD), min = 0, max = 15, step = 1,
            default = 3 })),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_THE_WARNING), G(SI_FURYSQUALITYOFLIFE_PLAYS_THE_SOUND_AND_SHOWS_THE_2),
            QOL.NoFoodAlert),
        QOL.Theme.ChatLines("food"),
    })
end

function B.Reminders()
    return Box(G(SI_FURYSQUALITYOFLIFE_REMINDERS), On("researchRemind", "ridingRemind"), {
        Sub(G(SI_FURYSQUALITYOFLIFE_RESEARCH_REMINDER)),
        Note(G(SI_FURYSQUALITYOFLIFE_TELLS_YOU_WHEN_THIS_CHARACTER_HAS_AN)),
        Switch("researchRemind", G(SI_FURYSQUALITYOFLIFE_REMIND_ME_ABOUT_EMPTY_RESEARCH_SLOTS),
            G(SI_FURYSQUALITYOFLIFE_AT_LOGIN_AND_WHEN_A_RESEARCH), QOL.RefreshReminders),
        Under("researchRemind", TickOn("researchPopup", G(SI_FURYSQUALITYOFLIFE_SHOW_IT_ON_SCREEN_AS_A),
            G(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_IN))),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_IT), G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REMINDER_NOW_WITH_WHAT),
            QOL.TryResearchReminder),
        Sub(G(SI_FURYSQUALITYOFLIFE_RIDING_REMINDER)),
        Note(G(SI_FURYSQUALITYOFLIFE_TELLS_YOU_WHEN_THIS_CHARACTER_CAN_TAKE)),
        Switch("ridingRemind", G(SI_FURYSQUALITYOFLIFE_REMIND_ME_WHEN_A_RIDING_LESSON),
            G(SI_FURYSQUALITYOFLIFE_AT_LOGIN_AND_WHEN_THE_WAIT), QOL.RefreshReminders),
        Under("ridingRemind", TickOn("ridingPopup", G(SI_FURYSQUALITYOFLIFE_SHOW_IT_ON_SCREEN_AS_A),
            G(SI_FURYSQUALITYOFLIFE_ON_A_SMALL_POP_UP_IN))),
        Button(G(SI_FURYSQUALITYOFLIFE_TRY_IT), G(SI_FURYSQUALITYOFLIFE_SHOWS_THE_REMINDER_NOW_LESSON_READY),
            QOL.TryRidingReminder),
        QOL.Theme.ChatLines("reminders", G(SI_FURYSQUALITYOFLIFE_SHARED_BY_THE_RESEARCH_AND_RIDING)),
    })
end
