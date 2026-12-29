-- A "Fury's Addons" page in the game menu's Controls, next to Keybindings (and Addon Keybinds, when
-- libAddonKeybinds is installed).

local L = LibFury

local KEYS_PAGE = "Fury's Addons"
local KEYS_CATEGORY = 2   -- the game's keybindings list: 1 layer heading, 2 category heading, 3 key
local keysMine = false    -- true while the Fury's Addons page is the one showing

local function IsFuryCategory(entry)
    local name = entry.data and entry.data.categoryName
    return type(name) == "string" and string.sub(name, 1, 7) == "Fury's "
end

-- Runs after the list's own filter (the game's, or libAddonKeybinds'): keeps only the Fury
-- categories on our page, and takes them off every other page.
local function ByName(a, b) return a.name < b.name end

-- Our page: the Fury headings A-Z, and the keys under each heading A-Z.
local function FuryKeysSorted(list)
    local groups, byCategory, layer, current = {}, {}, nil, nil
    local function Group(entry)
        local name = entry.data.categoryName
        local group = byCategory[name]
        if not group then
            group = { name = name, entry = entry, keys = {} }
            byCategory[name] = group
            groups[#groups + 1] = group
        end
        return group
    end
    for _, entry in ipairs(list.masterList) do
        if entry.typeId == 1 then
            current = nil
            if not layer then layer = entry end
        elseif entry.typeId == KEYS_CATEGORY then
            current = IsFuryCategory(entry) and Group(entry) or nil
        elseif current then
            local key = entry.data and (entry.data.localizedActionName or entry.data.actionName) or ""
            current.keys[#current.keys + 1] = { name = zo_strlower(tostring(key)), entry = entry }
        end
    end
    table.sort(groups, ByName)
    local keep = {}
    if layer and #groups > 0 then keep[1] = layer end
    for _, group in ipairs(groups) do
        keep[#keep + 1] = group.entry
        table.sort(group.keys, ByName)
        for _, key in ipairs(group.keys) do keep[#keep + 1] = key.entry end
    end
    return keep
end

local function FilterFuryKeys(list)
    local data = ZO_ScrollList_GetDataList(list.list)
    local source = data
    if keysMine then source = {} end
    local keep, layer, category, inFury = {}, nil, nil, false
    if keysMine then keep = FuryKeysSorted(list) end
    local function KeepLayer()
        if layer then
            keep[#keep + 1] = layer
            layer = nil
        end
    end
    for _, entry in ipairs(source) do
        if entry.typeId == 1 then
            layer, category, inFury = entry, nil, false
        elseif entry.typeId == KEYS_CATEGORY then
            category, inFury = entry, IsFuryCategory(entry)
            if inFury == keysMine then
                KeepLayer()
                keep[#keep + 1] = entry
                category = nil
            end
        elseif inFury == keysMine then
            KeepLayer()
            if category then keep[#keep + 1] = category; category = nil end
            keep[#keep + 1] = entry
        end
    end
    ZO_ScrollList_Clear(list.list)
    data = ZO_ScrollList_GetDataList(list.list)
    for i = 1, #keep do data[i] = keep[i] end
end

-- Added at the first login screen-load, after libAddonKeybinds (if installed) has set up its own
-- page and filter, so ours comes after it in the menu and runs after its filter.
local function AddKeysPage()
    EVENT_MANAGER:UnregisterForEvent("LibFury_KeysPage", EVENT_PLAYER_ACTIVATED)
    local manager = KEYBOARD_KEYBINDING_MANAGER or KEYBINDING_MANAGER
    local list = manager.list
    ZO_PostHook(list, "FilterScrollList", FilterFuryKeys)
    local panelId = KEYBOARD_OPTIONS.currentPanelId
    KEYBOARD_OPTIONS.currentPanelId = panelId + 1
    KEYBOARD_OPTIONS.panelNames[panelId] = KEYS_PAGE
    local function Shown()
        GAME_MENU_SCENE:AddFragment(KEYBINDINGS_FRAGMENT)
        keysMine = true
        list:RefreshFilters()
    end
    local function Left()
        GAME_MENU_SCENE:RemoveFragment(KEYBINDINGS_FRAGMENT)
        if keysMine then
            keysMine = false
            list:RefreshFilters()
        end
    end
    ZO_GameMenu_AddControlsPanel({ id = panelId, name = KEYS_PAGE, callback = Shown, unselectedCallback = Left })
    -- the menu tree is rebuilt each time the game menu opens, without calling Left
    ZO_PreHook(ZO_GameMenu_InGame.gameMenu.navigationTree, "Reset", function()
        if keysMine then
            keysMine = false
            list:RefreshFilters()
        end
    end)
end
L.inner.AddKeysPage = AddKeysPage
