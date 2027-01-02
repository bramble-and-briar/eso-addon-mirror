-- Fury's Quality of Life - settings page, the group "UI tweaks": one function per box.
-- SettingsParts.lua has the building blocks, Settings.lua the order.

local QOL = FurysQualityOfLife
local P, B = QOL.SettingsParts, QOL.SettingsBoxes
local Text = GetString
local Box, On, Note, OtherAddons = P.Box, P.On, P.Note, P.OtherAddons
local Tick, Saved, Under = P.Tick, P.Saved, P.Under

local ROW_MIN, ROW_MAX, ROW_DEFAULT = 28, 52, 42
local FADE_MAX, FADE_STEP, FADE_DEFAULT = 200, 10, 20
local DARK_MAX, DARK_STEP, DARK_DEFAULT = 100, 5, 90

-- A box with one switch: its title is the switch's name.
local function OneSwitch(key, title, about, tip, refresh)
    return Box(Text(title), On(key), {
        Note(Text(about)),
        Tick(key, Text(title), Text(tip), refresh),
        OtherAddons(),
    })
end

function B.UiLists()
    return Box(Text(SI_FURYSQUALITYOFLIFE_UI_LISTS), On("uiTallLists", "uiSlimRows", "uiIconStill", "uiShortTop"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_UI_LISTS_ABOUT)),
        Tick("uiTallLists", Text(SI_FURYSQUALITYOFLIFE_UI_TALL), Text(SI_FURYSQUALITYOFLIFE_UI_TALL_TIP), QOL.RefreshUiLists),
        Tick("uiSlimRows", Text(SI_FURYSQUALITYOFLIFE_UI_SLIM), Text(SI_FURYSQUALITYOFLIFE_UI_SLIM_TIP), QOL.RefreshUiLists),
        Under("uiSlimRows", Saved("uiRowHeight", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_UI_ROW_HEIGHT),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_UI_ROW_HEIGHT_TIP), min = ROW_MIN, max = ROW_MAX, step = 1,
            default = ROW_DEFAULT }, QOL.RefreshUiLists)),
        Tick("uiIconStill", Text(SI_FURYSQUALITYOFLIFE_UI_ICON_STILL), Text(SI_FURYSQUALITYOFLIFE_UI_ICON_STILL_TIP),
            QOL.RefreshUiLists),
        Tick("uiShortTop", Text(SI_FURYSQUALITYOFLIFE_UI_SHORT_TOP), Text(SI_FURYSQUALITYOFLIFE_UI_SHORT_TOP_TIP),
            QOL.RefreshUiLists),
        OtherAddons(),
    })
end

function B.UiMenus()
    return Box(Text(SI_FURYSQUALITYOFLIFE_UI_MENUS), On("uiQuickMenus"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_UI_MENUS_ABOUT)),
        Tick("uiQuickMenus", Text(SI_FURYSQUALITYOFLIFE_UI_MENUS), Text(SI_FURYSQUALITYOFLIFE_UI_QUICK_TIP), QOL.RefreshUiMenus),
        Under("uiQuickMenus", Saved("uiMenuFade", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_UI_FADE),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_UI_FADE_TIP), min = 0, max = FADE_MAX, step = FADE_STEP,
            default = FADE_DEFAULT }, QOL.RefreshUiMenus)),
        OtherAddons(),
    })
end

function B.UiTurn()
    return OneSwitch("uiNoTurn", SI_FURYSQUALITYOFLIFE_UI_TURN, SI_FURYSQUALITYOFLIFE_UI_TURN_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_TURN_TIP, QOL.RefreshUiTurn)
end

function B.UiActions()
    return OneSwitch("uiKeepActions", SI_FURYSQUALITYOFLIFE_UI_ACTIONS, SI_FURYSQUALITYOFLIFE_UI_ACTIONS_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_ACTIONS_TIP, QOL.RefreshUiActions)
end

function B.UiAddons()
    return OneSwitch("uiTallAddons", SI_FURYSQUALITYOFLIFE_UI_ADDONS, SI_FURYSQUALITYOFLIFE_UI_ADDONS_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_ADDONS_TIP, QOL.RefreshUiAddons)
end

function B.UiLoot()
    return OneSwitch("uiLootFit", SI_FURYSQUALITYOFLIFE_UI_LOOT, SI_FURYSQUALITYOFLIFE_UI_LOOT_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_LOOT_TIP, QOL.RefreshUiLoot)
end

function B.UiKeyBar()
    return OneSwitch("uiSmallBar", SI_FURYSQUALITYOFLIFE_UI_KEYBAR, SI_FURYSQUALITYOFLIFE_UI_KEYBAR_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_KEYBAR_TIP, QOL.RefreshUiKeyBar)
end

function B.UiOpen()
    return Box(Text(SI_FURYSQUALITYOFLIFE_UI_OPEN), On("uiOpenQuests", "uiOpenSkills"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_UI_OPEN_ABOUT)),
        Tick("uiOpenQuests", Text(SI_FURYSQUALITYOFLIFE_UI_OPEN_QUESTS), Text(SI_FURYSQUALITYOFLIFE_UI_OPEN_QUESTS_TIP),
            QOL.RefreshUiTrees),
        Tick("uiOpenSkills", Text(SI_FURYSQUALITYOFLIFE_UI_OPEN_SKILLS), Text(SI_FURYSQUALITYOFLIFE_UI_OPEN_SKILLS_TIP),
            QOL.RefreshUiTrees),
        OtherAddons(),
    })
end

function B.UiCompass()
    return OneSwitch("uiCompassRed", SI_FURYSQUALITYOFLIFE_UI_COMPASS, SI_FURYSQUALITYOFLIFE_UI_COMPASS_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_COMPASS_TIP, QOL.RefreshUiCompass)
end

function B.UiDark()
    return Box(Text(SI_FURYSQUALITYOFLIFE_UI_DARK), On("uiDarkBacks"), {
        Note(Text(SI_FURYSQUALITYOFLIFE_UI_DARK_ABOUT)),
        Tick("uiDarkBacks", Text(SI_FURYSQUALITYOFLIFE_UI_DARK), Text(SI_FURYSQUALITYOFLIFE_UI_DARK_TIP), QOL.RefreshUiDark),
        Under("uiDarkBacks", Saved("uiDarkLevel", { type = "slider", name = Text(SI_FURYSQUALITYOFLIFE_UI_DARK_LEVEL),
            tooltip = Text(SI_FURYSQUALITYOFLIFE_UI_DARK_LEVEL_TIP), min = 0, max = DARK_MAX, step = DARK_STEP,
            default = DARK_DEFAULT }, QOL.RefreshUiDark)),
        OtherAddons(),
    })
end

function B.UiShort()
    return OneSwitch("uiShortFooter", SI_FURYSQUALITYOFLIFE_UI_SHORT, SI_FURYSQUALITYOFLIFE_UI_SHORT_ABOUT,
        SI_FURYSQUALITYOFLIFE_UI_SHORT_TIP, QOL.RefreshUiShort)
end
