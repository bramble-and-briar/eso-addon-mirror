local GamepadOptions = NProgress.GamepadOptions
local SHARED_ROOT_ID = "LibHarvensAddonSettings"
local FALLBACK_ROOT_ID = "NGear_AddonsRoot"
local EYES_ROOT_ID = "EyesOfTheUndauntedAddons"
local ADDONS_ICON = "/esoui/art/options/gamepad/gp_options_addons.dds"
local ENTRY_ICON_FILE = "progress.dds"

local watcherInstalled = false
local harvensHookInstalled = false
local refreshQueued = false
local lastRoot, lastMenu

local function EntryId()
    return (NProgress.name or "NProgress") .. "_Addons"
end

local function HasData(row)
    return type(row) == "table" and type(row.data) == "table"
end

local function FindEntry(entries, id)
    if id == nil then return end
    for index, row in ipairs(entries) do
        if HasData(row) and row.id == id then return row, index end
    end
end

local function PlainName(entry)
    local name = entry.data.name
    if type(name) == "function" then name = name() end
    name = tostring(name or entry.text or "")
    name = name:gsub("|[Cc]%x%x%x%x%x%x", ""):gsub("|[Rr]", "")
    return NProgress.Util.Lower(name)
end

local function NewRow(id, name, icon, callback)
    local row = ZO_GamepadEntryData:New(name, icon)
    row:SetIconTintOnSelection(true)
    row:SetIconDisabledTintOnSelection(true)
    row.id = id
    row.data = { name = name, icon = icon, activatedCallback = callback }
    return row
end

local function SyncRows(parent)
    local rows = type(parent.subMenu) == "table" and parent.subMenu or {}
    local descriptors = parent.data.subMenu
    local changed = rows ~= parent.subMenu
    parent.subMenu = rows
    if type(descriptors) ~= "table" or descriptors == rows then
        descriptors = {}
        parent.data.subMenu = descriptors
        changed = true
    end
    -- ESO renders row objects. Older Add-ons menus sometimes mixed descriptors into the rows.
    for index = #rows, 1, -1 do
        if not HasData(rows[index]) then
            table.remove(rows, index)
            changed = true
        end
    end
    for index, row in ipairs(rows) do
        if descriptors[index] ~= row.data then
            descriptors[index] = row.data
            changed = true
        end
    end
    for index = #descriptors, #rows + 1, -1 do
        descriptors[index] = nil
        changed = true
    end
    return changed
end

local function InsertRow(parent, row)
    local name = PlainName(row)
    local position = #parent.subMenu + 1
    for index, sibling in ipairs(parent.subMenu) do
        if name < PlainName(sibling) then
            position = index
            break
        end
    end
    table.insert(parent.subMenu, position, row)
    table.insert(parent.data.subMenu, position, row.data)
end

local function AlreadyPresent(rows, row)
    for _, existing in ipairs(rows) do
        if (row.id ~= nil and row.id == existing.id) or row.data == existing.data then return true end
    end
    return false
end

local function MergeRows(parent, source)
    if type(source.subMenu) ~= "table" then return end
    local oldHarvensRoot = parent.id == SHARED_ROOT_ID and source.id == SHARED_ROOT_ID
    for _, row in ipairs(source.subMenu) do
        -- A rebuilt Harvens root has a fresh list of its own numeric-ID rows.
        if HasData(row) and (not oldHarvensRoot or type(row.id) ~= "number")
            and not AlreadyPresent(parent.subMenu, row) then
            InsertRow(parent, row)
        end
    end
end

local function FindRoot(title)
    local shared, fallback, eyes, compatible
    local matchName = NProgress.Util.Lower(title)
    for _, row in ipairs(ZO_MENU_ENTRIES) do
        if HasData(row) then
            if row.id == SHARED_ROOT_ID then
                shared = row
            elseif row.id == FALLBACK_ROOT_ID then
                fallback = row
            elseif row.id == EYES_ROOT_ID then
                eyes = row
            elseif not compatible and type(row.subMenu) == "table" and type(row.data.subMenu) == "table"
                and PlainName(row) == matchName then
                compatible = row
            end
        end
    end
    return shared or compatible or fallback or eyes
end

local function AddFallback(title)
    local parent = NewRow(FALLBACK_ROOT_ID, title, ADDONS_ICON)
    parent.data.customTemplate = "ZO_GamepadMenuEntryTemplateWithArrow"
    parent.data.subMenu = {}
    parent.subMenu = {}
    local _, finderIndex = FindEntry(ZO_MENU_ENTRIES, ZO_MENU_MAIN_ENTRIES.ACTIVITY_FINDER)
    table.insert(ZO_MENU_ENTRIES, finderIndex or #ZO_MENU_ENTRIES + 1, parent)
    return parent
end

local function RemoveDuplicateEntry(source, id)
    if type(source.subMenu) ~= "table" then return false end
    local removed = false
    for index = #source.subMenu, 1, -1 do
        local row = source.subMenu[index]
        if HasData(row) and row.id == id then
            table.remove(source.subMenu, index)
            removed = true
        end
    end
    if removed then SyncRows(source) end
    return removed
end

local function RefreshMenu()
    if MAIN_MENU_GAMEPAD.UpdateEntryEnabledStates then
        MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates()
    elseif MAIN_MENU_GAMEPAD.RefreshMainList then
        MAIN_MENU_GAMEPAD:RefreshMainList()
    end
end

function GamepadOptions.EnsureMainMenuEntry(createFallback)
    if not ZO_MENU_ENTRIES or not ZO_MENU_MAIN_ENTRIES or not MAIN_MENU_GAMEPAD or not ZO_GamepadEntryData then
        return false
    end

    local title = GetString(SI_GAME_MENU_ADDONS)
    local parent = FindRoot(title)
    local changed = false
    if not parent then
        if not createFallback then return false end
        parent = AddFallback(title)
        changed = true
    end
    changed = SyncRows(parent) or changed

    local previousRootStillPresent = false
    local id = EntryId()
    for index = #ZO_MENU_ENTRIES, 1, -1 do
        local source = ZO_MENU_ENTRIES[index]
        if source == lastRoot then previousRootStillPresent = true end
        if source ~= parent and HasData(source) then
            if source.id == EYES_ROOT_ID or source.id == FALLBACK_ROOT_ID or source.id == SHARED_ROOT_ID then
                MergeRows(parent, source)
                table.remove(ZO_MENU_ENTRIES, index)
                changed = true
            else
                changed = RemoveDuplicateEntry(source, id) or changed
            end
        end
    end

    -- Eyes can remove its standalone root before the deferred menu watcher runs.
    if lastMenu == ZO_MENU_ENTRIES and lastRoot and lastRoot ~= parent and not previousRootStillPresent
        and (lastRoot.id == EYES_ROOT_ID or lastRoot.id == FALLBACK_ROOT_ID) then
        MergeRows(parent, lastRoot)
        changed = true
    end

    local found = false
    for index = #parent.subMenu, 1, -1 do
        if parent.subMenu[index].id == id then
            if found then
                table.remove(parent.subMenu, index)
                table.remove(parent.data.subMenu, index)
                changed = true
            end
            found = true
        end
    end
    if not found then
        local name = NProgress.name or "NProgress"
        local displayName = "|cff0000" .. name:sub(1, 1) .. "|r|c007fff" .. name:sub(2) .. "|r"
        local icon = "/" .. name .. "/Art/Menu/" .. ENTRY_ICON_FILE
        InsertRow(parent, NewRow(id, displayName, icon, GamepadOptions.OpenRootPanel))
        changed = true
    end

    lastMenu, lastRoot = ZO_MENU_ENTRIES, parent
    if changed then RefreshMenu() end
    return true
end

function GamepadOptions.InstallSharedAddonsMenuHook()
    if harvensHookInstalled then return true end
    if not LibHarvensAddonSettings or type(LibHarvensAddonSettings.CreateAddonSettingsPanel) ~= "function"
        or type(ZO_PostHook) ~= "function" then return false end

    ZO_PostHook(LibHarvensAddonSettings, "CreateAddonSettingsPanel", function()
        GamepadOptions.EnsureMainMenuEntry(false)
    end)
    harvensHookInstalled = true
    return true
end

local function ScheduleMenuRefresh()
    if refreshQueued then return end
    refreshQueued = true
    zo_callLater(function()
        refreshQueued = false
        GamepadOptions.InstallSharedAddonsMenuHook()
        GamepadOptions.EnsureMainMenuEntry(true)
    end, 0)
end

function GamepadOptions.InstallMenuWatcher()
    if watcherInstalled then return true end
    local scene = MAIN_MENU_GAMEPAD_SCENE
    if not scene then return false end
    scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING or state == SCENE_SHOWN then ScheduleMenuRefresh() end
    end)
    watcherInstalled = true
    if scene:IsShowing() then ScheduleMenuRefresh() end
    return true
end
