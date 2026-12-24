local ACUR = AntiquityCurator

-- A tab in the keyboard Journal, right after Antiquities.
--
-- The game builds the Journal in keyboardingamescenes.lua: a scene group,
-- "journalSceneGroup", plus a list of tab icons handed to
-- MAIN_MENU_KEYBOARD:AddSceneGroup. There is no API for adding a tab, so this
-- does by hand what that code does for the game's own tabs: a scene, added to
-- the group, registered with the main menu, with an icon in the tab list.
--
-- It relies on main-menu internals (sceneGroupInfo, AddRawScene). Every one is
-- checked first; if a patch changes them the tab is simply not added and
-- /curator falls back to the floating window.
local Journal = {}
ACUR.Journal = Journal

Journal.SCENE_NAME = "antiquityCuratorKeyboard"

local SCENE_GROUP = "journalSceneGroup"
local AFTER_TAB = "antiquityJournalKeyboard"

local available = false
local view

local function GetJournalInfo()
    local menu = MAIN_MENU_KEYBOARD
    if not (menu and menu.sceneGroupInfo and menu.categoryInfo and type(menu.AddRawScene) == "function") then
        return nil
    end
    local groupInfo = menu.sceneGroupInfo[SCENE_GROUP]
    local categoryInfo = menu.categoryInfo[MENU_CATEGORY_JOURNAL]
    local sceneGroup = SCENE_MANAGER:GetSceneGroup(SCENE_GROUP)
    if not (groupInfo and groupInfo.menuBarIconData and groupInfo.sceneGroupBarFragment and categoryInfo and sceneGroup) then
        return nil
    end
    return menu, groupInfo, categoryInfo, sceneGroup
end

local function CreateScene(panel)
    local scene = ZO_Scene:New(Journal.SCENE_NAME, SCENE_MANAGER)

    -- The same frame the Antiquities tab is shown in (keyboardingamescenes.lua),
    -- minus the category tree underlay, which this tab has no use for.
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_STANDARD_RIGHT_PANEL)
    scene:AddFragmentGroup(FRAGMENT_GROUP.PLAYER_PROGRESS_BAR_KEYBOARD_CURRENT)
    scene:AddFragment(ZO_FadeSceneFragment:New(panel))
    scene:AddFragment(FRAME_EMOTE_FRAGMENT_JOURNAL)
    scene:AddFragment(RIGHT_BG_FRAGMENT)
    scene:AddFragment(TITLE_FRAGMENT)
    scene:AddFragment(JOURNAL_TITLE_FRAGMENT)
    scene:AddFragment(CODEX_WINDOW_SOUNDS)

    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            view:Open()
        end
    end)
    return scene
end

-- The icon is drawn by tools/make_icons.py.
local function InsertTab(menuBarIconData)
    local tab = {
        categoryName = SI_ACUR_TITLE,
        descriptor   = Journal.SCENE_NAME,
        normal    = "AntiquityCurator/Textures/tab_up.dds",
        pressed   = "AntiquityCurator/Textures/tab_down.dds",
        highlight = "AntiquityCurator/Textures/tab_over.dds",
    }

    -- Right after Antiquities; at the end if that tab ever moves away.
    local position = #menuBarIconData + 1
    for index, iconData in ipairs(menuBarIconData) do
        if iconData.descriptor == AFTER_TAB then
            position = index + 1
            break
        end
    end
    table.insert(menuBarIconData, position, tab)
end

function Journal.Initialize()
    local menu, groupInfo, categoryInfo, sceneGroup = GetJournalInfo()
    if not menu then return end

    local panel = AntiquityCuratorJournal
    view = ACUR.UI.CreateJournalView(panel)
    local scene = CreateScene(panel)

    sceneGroup:AddScene(Journal.SCENE_NAME)
    menu:AddRawScene(Journal.SCENE_NAME, MENU_CATEGORY_JOURNAL, categoryInfo, SCENE_GROUP)
    InsertTab(groupInfo.menuBarIconData)
    -- The tab bar itself; AddSceneGroup gave it to the game's tabs only.
    scene:AddFragment(groupInfo.sceneGroupBarFragment)

    available = true
end

function Journal.IsAvailable()
    return available
end

function Journal.Toggle()
    MAIN_MENU_KEYBOARD:ToggleScene(Journal.SCENE_NAME)
end
