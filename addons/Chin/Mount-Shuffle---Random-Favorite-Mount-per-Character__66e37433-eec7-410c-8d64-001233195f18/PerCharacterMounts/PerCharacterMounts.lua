local ADDON_NAME = "PerCharacterMounts"
local ADDON_VERSION = "1.5.1"
local DATA_REVISION = 3
local MOUNT = COLLECTIBLE_CATEGORY_TYPE_MOUNT
local FAVOURITE = COLLECTIBLE_USER_FLAG_FAVORITE
local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local CHANGE_INTERVAL_MS = 200
local VERIFY_DELAY_MS = 2000
local MAX_ATTEMPTS = 3
local LINKS_PER_LINE = 8
local RELOAD_DELAY_MS = 1500
local RELOAD_TIMEOUT_MS = 10000
local savedCharacters
local character
local normals
local normal
local normalIsSaved = false
local savedOnDisk = {}
local state = "loading"
local requested = {}
local known = {}
local pendingEnabled
local turnedBackOn = false
local gameMaySwitchToAny = false
local randomFavouriteSent = false
local queue = {}
local attempts = 0
local applyReason
local copiedCount = 0
local dropped = {}
local pendingEdit = false
local settingsPanel
local settingsUsesLam = false
local selectedMount
local mountNames = {}
local clearArmed = false
local function Print(message, ...)
    CHAT_ROUTER:AddSystemMessage("|c7FB2E5Mount Shuffle:|r " .. string.format(message, ...))
end
local function MountCount(count)
    if count == 1 then
        return "1 favourite mount"
    end
    return string.format("%d favourite mounts", count)
end
local function IsFavourite(collectibleId)
    return ZO_FlagHelpers.MaskHasFlag(GetCollectibleUserFlags(collectibleId), FAVOURITE)
end
local function HasAnyFavouriteMounts()
    return DoesCollectibleCategoryContainAnyCollectiblesWithUserFlags(MOUNT, FAVOURITE)
end
local function CopySet(set)
    local copy = {}
    for key in pairs(set) do
        copy[key] = true
    end
    return copy
end
local function GetAccountFavourites()
    local favourites = {}
    for index = 1, GetTotalCollectiblesByCategoryType(MOUNT) do
        local collectibleId = GetCollectibleIdFromType(MOUNT, index)
        if IsFavourite(collectibleId) then
            favourites[collectibleId] = true
        end
    end
    known = CopySet(favourites)
    return favourites
end
local function MountName(collectibleId)
    local name = mountNames[collectibleId]
    if not name then
        name = zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleName(collectibleId))
        mountNames[collectibleId] = name
    end
    return name
end
local function RefreshSettings()
    if not settingsPanel then
        return
    elseif settingsUsesLam then
        CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", settingsPanel)
    elseif settingsPanel.selected then
        settingsPanel:UpdateControls()
    end
end
local function PrintMountLinks(collectibleIds)
    local mounts = {}
    for collectibleId in pairs(collectibleIds) do
        table.insert(mounts, {
            name = GetCollectibleName(collectibleId),
            link = GetCollectibleLink(collectibleId, LINK_STYLE_BRACKETS),
        })
    end
    table.sort(mounts, function(a, b) return a.name < b.name end)
    for first = 1, #mounts, LINKS_PER_LINE do
        local links = {}
        for index = first, math.min(first + LINKS_PER_LINE - 1, #mounts) do
            table.insert(links, mounts[index].link)
        end
        CHAT_ROUTER:AddSystemMessage(table.concat(links, ", "))
    end
end
local function GetTargetList()
    if character.enabled and normalIsSaved then
        return character.favourites
    end
    return normal.favourites
end
local function GetCharacterCounter()
    local existing = {}
    for index = 1, GetNumCharacters() do
        local _, _, _, _, _, _, characterId = GetCharacterInfo(index)
        existing[characterId] = true
    end
    local listIsReliable = existing[GetCurrentCharacterId()]
    local account = GetDisplayName()
    return function(characterId, entry)
        if listIsReliable then
            return existing[characterId]
        end
        return entry.account == nil or entry.account == account
    end
end
local function GetFavouritesSavedElsewhere()
    local counts = GetCharacterCounter()
    local target = GetTargetList()
    local saved = {}
    if normal.favourites ~= target then
        for collectibleId in pairs(normal.favourites) do
            saved[collectibleId] = true
        end
    end
    for characterId, other in pairs(savedCharacters) do
        if counts(characterId, other) and other.favourites and other.favourites ~= target then
            for collectibleId in pairs(other.favourites) do
                saved[collectibleId] = true
            end
        end
    end
    return saved
end
local function SaveUnsavedFavourites(accountFavourites)
    local target = GetTargetList()
    local savedElsewhere = GetFavouritesSavedElsewhere()
    local added = 0
    for collectibleId in pairs(accountFavourites) do
        if not target[collectibleId] and not savedElsewhere[collectibleId] and not dropped[collectibleId] then
            normal.favourites[collectibleId] = true
            added = added + 1
        end
    end
    if added > 0 and normal.favourites ~= target then
        Print("added %s that no character had saved to your normal favourites.", MountCount(added))
    end
end
local function GetPendingChanges(accountFavourites)
    local target = GetTargetList()
    local changes = {}
    for collectibleId in pairs(target) do
        if not accountFavourites[collectibleId] and IsCollectibleUnlocked(collectibleId) then
            table.insert(changes, { collectibleId = collectibleId, favourite = true })
        end
    end
    for collectibleId in pairs(accountFavourites) do
        if not target[collectibleId] and IsCollectibleUnlocked(collectibleId)
            and (savedOnDisk[collectibleId] or dropped[collectibleId]) then
            table.insert(changes, { collectibleId = collectibleId, favourite = false })
        end
    end
    return changes
end
local function PlanChanges()
    local accountFavourites = GetAccountFavourites()
    SaveUnsavedFavourites(accountFavourites)
    return GetPendingChanges(accountFavourites)
end
local function RestoreRandomFavourite()
    if not HasAnyFavouriteMounts() then
        return
    end
    local current = GetRandomMountType(PLAYER)
    if character.switchToRandomFavourite and current ~= RANDOM_MOUNT_TYPE_FAVORITE then
        SetRandomMountType(RANDOM_MOUNT_TYPE_FAVORITE, PLAYER)
        if not randomFavouriteSent then
            Print("Random Favorite Mount is on.")
        end
        randomFavouriteSent = true
    elseif gameMaySwitchToAny and character.randomMountType == RANDOM_MOUNT_TYPE_FAVORITE
        and current == RANDOM_MOUNT_TYPE_ANY then
        SetRandomMountType(RANDOM_MOUNT_TYPE_FAVORITE, PLAYER)
    end
    character.switchToRandomFavourite = nil
    gameMaySwitchToAny = false
end
local function WantRandomFavourite()
    character.switchToRandomFavourite = true
end
local function Introduce()
    normal.introduced = true
    local opening = "each character has its own favourite mounts for Random Favorite Mount"
    if applyReason == "first" then
        opening = string.format("%s, and %s starts with none", opening, character.name)
    end
    if settingsPanel then
        Print("%s. Star the ones you want in Collections or in Settings > Add-Ons > Mount Shuffle. Turn it off there to use your normal favourites again.", opening)
    else
        Print("%s. Star the ones you want in Collections. /pcm off brings back your normal favourites.", opening)
    end
end
local Apply
local function Finish(failedCount)
    state = "ready"
    if pendingEnabled ~= nil then
        character.enabled = pendingEnabled
        pendingEnabled = nil
        Apply(character.enabled and "on" or "off")
        return
    end
    if not normal.introduced then
        Introduce()
    elseif applyReason == "first" then
        Print("%s starts with no favourite mounts.", character.name)
    end
    if failedCount > 0 then
        Print("couldn't update %s. /pcm apply tries again.", MountCount(failedCount))
    elseif applyReason == "on" then
        Print("on for %s.", character.name)
    elseif applyReason == "off" then
        Print("off for %s, using your normal favourites.", character.name)
    elseif applyReason == "copy" then
        Print("added %s from your normal favourites.", MountCount(copiedCount))
    elseif applyReason == "clear" then
        Print("cleared %s's favourite mounts.", character.name)
    elseif applyReason == "apply" then
        Print("%s's favourite mounts are in place.", character.name)
    end
    RestoreRandomFavourite()
    RefreshSettings()
end
local StartApplying
local function Verify()
    if pendingEdit then
        pendingEdit = false
        attempts = 0
    end
    local remaining = PlanChanges()
    local target = GetTargetList()
    for collectibleId, favourite in pairs(requested) do
        if (target[collectibleId] or false) ~= favourite then
            requested[collectibleId] = nil
        end
    end
    if #remaining == 0 or attempts >= MAX_ATTEMPTS then
        Finish(#remaining)
    else
        StartApplying(remaining)
    end
end
local function SendNextChange()
    local target = GetTargetList()
    while #queue > 0 do
        local change = table.remove(queue, 1)
        if IsFavourite(change.collectibleId) ~= change.favourite
            and (target[change.collectibleId] or false) == change.favourite then
            requested[change.collectibleId] = change.favourite
            SetOrClearCollectibleUserFlag(change.collectibleId, FAVOURITE, change.favourite)
            return
        end
    end
    EVENT_MANAGER:UnregisterForUpdate(ADDON_NAME)
    zo_callLater(Verify, VERIFY_DELAY_MS)
end
function StartApplying(changes)
    attempts = attempts + 1
    queue = changes
    EVENT_MANAGER:RegisterForUpdate(ADDON_NAME, CHANGE_INTERVAL_MS, SendNextChange)
    SendNextChange()
end
function Apply(reason)
    state = "swapping"
    requested = {}
    attempts = 0
    applyReason = reason
    local changes = PlanChanges()
    if #changes > 0 then
        StartApplying(changes)
    else
        Finish(0)
    end
end
local function IsBusy()
    if state ~= "ready" then
        Print("still updating favourite mounts. Try again in a moment.")
        return true
    end
    return false
end
local function IsEnabled()
    if pendingEnabled ~= nil then
        return pendingEnabled
    end
    return character.enabled
end
local function SetEnabled(enabled)
    if not normalIsSaved then
        Print("still saving your normal favourites. Try again after the UI reload.")
        return
    end
    if enabled == IsEnabled() then
        Print("already %s for %s.", enabled and "on" or "off", character.name)
        return
    end
    if state ~= "ready" then
        if enabled == character.enabled then
            pendingEnabled = nil
        else
            pendingEnabled = enabled
        end
        Print("switching %s for %s once the current swap is done.", enabled and "on" or "off", character.name)
        return
    end
    character.enabled = enabled
    character.favourites = character.favourites or {}
    Apply(enabled and "on" or "off")
end
local function CopyNormalFavourites()
    if not character.enabled then
        Print("off for %s, so it already uses your normal favourites.", character.name)
        return
    end
    copiedCount = 0
    for collectibleId in pairs(normal.favourites) do
        if not character.favourites[collectibleId] then
            character.favourites[collectibleId] = true
            copiedCount = copiedCount + 1
        end
    end
    if copiedCount == 0 then
        Print("%s already has all of your normal favourites.", character.name)
    else
        WantRandomFavourite()
        Apply("copy")
    end
end
local function ShowStatus()
    local list = GetTargetList()
    local count = NonContiguousCount(list)
    if character.enabled then
        Print("on for %s, with %s%s", character.name, MountCount(count), count > 0 and ":" or ".")
    else
        Print("off for %s, using your normal favourites (%s)%s", character.name, MountCount(count), count > 0 and ":" or ".")
    end
    if count > 0 then
        PrintMountLinks(list)
    end
    Print("/pcm on, /pcm off, /pcm copy adds your normal favourites to this character, /pcm clear empties its list, /pcm apply re-applies.")
end
local function CanEditList()
    return normalIsSaved and IsEnabled()
end
local function ApplyEdit(reason)
    if state == "ready" then
        Apply(reason)
    else
        pendingEdit = true
        if reason == "clear" then
            applyReason = reason
        end
    end
    RefreshSettings()
end
local function SetFavourite(collectibleId, isFavourite)
    if not collectibleId or not CanEditList() or (character.favourites[collectibleId] or false) == isFavourite then
        return
    end
    character.favourites[collectibleId] = isFavourite or nil
    dropped[collectibleId] = not isFavourite or nil
    if isFavourite then
        WantRandomFavourite()
    end
    ApplyEdit("edit")
end
local function ClearFavourites()
    clearArmed = false
    if not CanEditList() then
        return
    end
    for collectibleId in pairs(character.favourites) do
        character.favourites[collectibleId] = nil
        dropped[collectibleId] = true
    end
    ApplyEdit("clear")
end
local function OnSlashCommand(arguments)
    local command = zo_strlower(zo_strtrim(arguments))
    if command == "on" then
        SetEnabled(true)
    elseif command == "off" then
        SetEnabled(false)
    elseif command == "clear" then
        if CanEditList() then
            ClearFavourites()
        else
            Print("off for %s, so there's no list to clear.", character.name)
        end
    elseif IsBusy() then
        return
    elseif command == "apply" then
        Apply("apply")
    elseif command == "copy" or command == "restore" then
        CopyNormalFavourites()
    else
        ShowStatus()
    end
end
local function CanPreview(collectibleId)
    return collectibleId ~= nil and CanCollectibleBePreviewed(collectibleId) and IsCharacterPreviewingAvailable()
end
local function PreviewMount(collectibleId)
    if CanPreview(collectibleId) then
        COLLECTIONS_BOOK_SINGLETON:BrowseToCollectible(collectibleId)
    end
end
local PICK_A_MOUNT = "Choose a mount"
local CLEAR_CONFIRM_MS = 5000
local pickerMounts = {}
local pickerNames = {}
local lamChoices = {}
local function IsListedMount(collectibleId)
    return IsCollectibleUnlocked(collectibleId) and GetCollectibleHideMode(collectibleId) ~= COLLECTIBLE_HIDE_MODE_ALWAYS
end
local function GetOwnedMounts()
    local mounts = {}
    for index = 1, GetTotalCollectiblesByCategoryType(MOUNT) do
        local collectibleId = GetCollectibleIdFromType(MOUNT, index)
        if IsListedMount(collectibleId) then
            table.insert(mounts, collectibleId)
        end
    end
    table.sort(mounts, function(a, b) return MountName(a) < MountName(b) end)
    return mounts
end
local function BuildPicker()
    local entries = { PICK_A_MOUNT }
    local seen = {}
    pickerMounts, pickerNames = {}, {}
    for _, collectibleId in ipairs(GetOwnedMounts()) do
        local name = MountName(collectibleId)
        seen[name] = (seen[name] or 0) + 1
        if seen[name] > 1 then
            name = string.format("%s (%d)", name, seen[name])
        end
        table.insert(entries, name)
        pickerMounts[name] = collectibleId
        pickerNames[collectibleId] = name
    end
    return entries
end
local function GetListedMounts()
    local mounts = {}
    for collectibleId in pairs(character.favourites) do
        table.insert(mounts, collectibleId)
    end
    table.sort(mounts, function(a, b) return MountName(a) < MountName(b) end)
    return mounts, #mounts
end
local function GetListTitle()
    local _, count = GetListedMounts()
    return string.format("%s's favourite mounts: %d", character.name, count)
end
local function GetListText()
    local mounts, count = GetListedMounts()
    local names = {}
    for index, collectibleId in ipairs(mounts) do
        names[index] = MountName(collectibleId)
    end
    local list = table.concat(names, ", ") .. "."
    if not character.enabled then
        if count == 0 then
            return string.format("Off for %s, so it uses your normal favourites.", character.name)
        end
        return string.format("Off for %s, so it uses your normal favourites. Its own list, kept for when it's back on: %s", character.name, list)
    elseif count == 0 then
        return string.format("%s has no favourite mounts yet.", character.name)
    end
    return string.format("%s's favourites: %s", character.name, list)
end
local function GetListLines()
    local mounts, count = GetListedMounts()
    if count == 0 then
        return "None yet."
    end
    local lines = {}
    for index, collectibleId in ipairs(mounts) do
        lines[index] = zo_iconTextFormat(GetCollectibleIcon(collectibleId), 32, 32, MountName(collectibleId))
    end
    return table.concat(lines, "\n")
end
local function GetActionTooltip(action)
    if not selectedMount then
        return "Pick a mount first."
    end
    return string.format(action, MountName(selectedMount), character.name)
end
local function CannotAdd()
    return not CanEditList() or not selectedMount or character.favourites[selectedMount] == true
end
local function CannotRemove()
    return not CanEditList() or not selectedMount or not character.favourites[selectedMount]
end
local function CannotClear()
    return not CanEditList() or next(character.favourites) == nil
end
local clearPresses = 0
local function PressClearAll()
    if CannotClear() then
        clearArmed = false
        return
    end
    if clearArmed then
        ClearFavourites()
        return
    end
    clearArmed = true
    clearPresses = clearPresses + 1
    local press = clearPresses
    zo_callLater(function()
        if clearArmed and clearPresses == press then
            clearArmed = false
            RefreshSettings()
        end
    end, CLEAR_CONFIRM_MS)
    RefreshSettings()
end
local MOUNT_LIST_SCENE = "PerCharacterMountsGamepad"
local MOUNT_ROW = "ZO_GamepadSubMenuEntryTemplateWithStatus"
local mountList
local function GetMountGroups()
    local groups, byCategory, sortKeys = {}, {}, {}
    for index = 1, GetTotalCollectiblesByCategoryType(MOUNT) do
        local collectibleId = GetCollectibleIdFromType(MOUNT, index)
        if IsListedMount(collectibleId) then
            local topLevelIndex, subcategoryIndex = GetCategoryInfoFromCollectibleId(collectibleId)
            local categoryId = topLevelIndex and GetCollectibleCategoryId(topLevelIndex, subcategoryIndex) or 0
            local group = byCategory[categoryId]
            if not group then
                group = {
                    name = topLevelIndex and zo_strformat(SI_COLLECTIBLE_NAME_FORMATTER, GetCollectibleCategoryNameByCategoryId(categoryId)) or "Mounts",
                    topLevelIndex = topLevelIndex or math.huge,
                    subcategoryIndex = subcategoryIndex or 0,
                    mounts = {},
                }
                byCategory[categoryId] = group
                table.insert(groups, group)
            end
            table.insert(group.mounts, collectibleId)
            sortKeys[collectibleId] = {
                GetCollectibleSortOrder(collectibleId),
                IsCollectibleValidForPlayer(collectibleId),
                GetCollectibleName(collectibleId),
            }
        end
    end
    table.sort(groups, function(a, b)
        if a.topLevelIndex ~= b.topLevelIndex then
            return a.topLevelIndex < b.topLevelIndex
        end
        return a.subcategoryIndex < b.subcategoryIndex
    end)
    local function Compare(a, b)
        local keyA, keyB = sortKeys[a], sortKeys[b]
        if keyA[1] ~= keyB[1] then
            return keyA[1] < keyB[1]
        elseif keyA[2] ~= keyB[2] then
            return keyA[2]
        end
        return keyA[3] < keyB[3]
    end
    for _, group in ipairs(groups) do
        table.sort(group.mounts, Compare)
    end
    return groups
end
local function CreateMountList()
    local MountList = ZO_Gamepad_ParametricList_Screen:Subclass()
    function MountList:Initialize(control)
        local scene = ZO_Scene:New(MOUNT_LIST_SCENE, SCENE_MANAGER)
        ZO_Gamepad_ParametricList_Screen.Initialize(self, control, ZO_GAMEPAD_HEADER_TABBAR_DONT_CREATE, true, scene)
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
        scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_LEFT)
        scene:AddFragment(GAMEPAD_NAV_QUADRANT_4_BACKGROUND_FRAGMENT)
        scene:AddFragment(ZO_SimpleSceneFragment:New(control))
        scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
        scene:AddFragment(STOP_MOVEMENT_FRAGMENT)
        self.headerData = { data1HeaderText = GetString(SI_COLLECTIONS_FAVORITES_CATEGORY_HEADER) }
    end
    function MountList:SetupList(list)
        list:AddDataTemplate(MOUNT_ROW, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction)
        list:AddDataTemplateWithHeader(MOUNT_ROW, ZO_SharedGamepadEntry_OnSetup, ZO_GamepadMenuEntryTemplateParametricListFunction, nil, "ZO_GamepadMenuEntryHeaderTemplate")
    end
    function MountList:GetSelectedMount()
        local data = self:GetMainList():GetTargetData()
        return data and data.collectibleId
    end
    function MountList:InitializeKeybindStripDescriptors()
        self.keybindStripDescriptor = {
            alignment = KEYBIND_STRIP_ALIGN_LEFT,
            {
                name = function()
                    if character.favourites[self:GetSelectedMount()] then
                        return GetString(SI_COLLECTIBLE_ACTION_REMOVE_FAVORITE)
                    end
                    return GetString(SI_COLLECTIBLE_ACTION_ADD_FAVORITE)
                end,
                keybind = "UI_SHORTCUT_PRIMARY",
                visible = function() return self:GetSelectedMount() ~= nil end,
                enabled = function()
                    if CanEditList() then
                        return true
                    end
                    return false, string.format("Off for %s. Turn it on in the menu first.", character.name)
                end,
                callback = function()
                    local list = self:GetMainList()
                    local entry = list:GetTargetData()
                    SetFavourite(entry.collectibleId, not character.favourites[entry.collectibleId])
                    self.focus = { collectibleId = entry.collectibleId, inFavourites = entry.inFavourites, index = list:GetSelectedIndex() }
                    self:Update()
                end,
            },
        }
        ZO_Gamepad_AddBackNavigationKeybindDescriptorsWithSound(self.keybindStripDescriptor, GAME_NAVIGATION_TYPE_BUTTON)
    end
    function MountList:PerformUpdate()
        self.dirty = false
        local list = self:GetMainList()
        list:Clear()
        local groups = GetMountGroups()
        local favourites = {}
        for _, group in ipairs(groups) do
            for _, collectibleId in ipairs(group.mounts) do
                if character.favourites[collectibleId] then
                    table.insert(favourites, collectibleId)
                end
            end
        end
        table.insert(groups, 1, { name = GetString(SI_COLLECTIONS_FAVORITES_CATEGORY_HEADER), mounts = favourites, isFavourites = true })
        local focus, focusRow, row = self.focus, nil, 0
        for _, group in ipairs(groups) do
            local inFavourites = group.isFavourites == true
            for index, collectibleId in ipairs(group.mounts) do
                local entry = ZO_GamepadEntryData:New(MountName(collectibleId), GetCollectibleIcon(collectibleId))
                entry:SetIconTintOnSelection(true)
                entry.collectibleId = collectibleId
                entry.inFavourites = inFavourites
                entry.isFavorite = character.favourites[collectibleId] == true
                if index == 1 then
                    entry:SetHeader(group.name)
                    list:AddEntryWithHeader(MOUNT_ROW, entry)
                else
                    list:AddEntry(MOUNT_ROW, entry)
                end
                row = row + 1
                if focus and focus.collectibleId == collectibleId and focus.inFavourites == inFavourites then
                    focusRow = row
                end
            end
        end
        list:Commit()
        if focus then
            list:SetSelectedIndexWithoutAnimation(focusRow or math.min(focus.index, row))
            self.focus = nil
        end
        self.headerData.titleText = character.name
        self.headerData.data1Text = tostring(#favourites)
        ZO_GamepadGenericHeader_Refresh(self.header, self.headerData)
        self:RefreshKeybinds()
    end
    return MountList:New(PerCharacterMountsGamepad)
end
local function OpenMountList()
    if not IsInGamepadPreferredMode() then
        local collectibleId = GetListedMounts()[1] or GetOwnedMounts()[1]
        if collectibleId then
            COLLECTIONS_BOOK_SINGLETON:BrowseToCollectible(collectibleId)
        end
        return
    end
    mountList = mountList or CreateMountList()
    mountList.dirty = true
    SCENE_MANAGER:Push(MOUNT_LIST_SCENE)
end
local function CreateHarvensSettings()
    local LHAS = LibHarvensAddonSettings
    settingsPanel = LHAS:AddAddon("Mount Shuffle", { allowRefresh = true })
    settingsPanel:AddSettings({
        {
            type = LHAS.ST_BUTTON,
            label = "Mounts",
            buttonText = "Choose",
            tooltip = GetListText,
            clickHandler = OpenMountList,
        },
        {
            type = LHAS.ST_BUTTON,
            label = function() return clearArmed and "Press again to clear all" or "Clear all favourites" end,
            buttonText = function() return clearArmed and "Confirm" or "Clear all" end,
            tooltip = function()
                if clearArmed then
                    return string.format("Press again to remove every favourite mount from %s.", character.name)
                end
                return string.format("Removes every favourite mount from %s.", character.name)
            end,
            disable = CannotClear,
            clickHandler = PressClearAll,
        },
        {
            type = LHAS.ST_CHECKBOX,
            label = "Own favourite mounts for this character",
            tooltip = "On: this character keeps its own favourite mounts. Off: it uses your normal favourites.",
            getFunction = IsEnabled,
            setFunction = function(value) SetEnabled(value) end,
            disable = function() return not normalIsSaved end,
            default = true,
        },
    })
end
local function CreateLamSettings()
    local LAM = LibAddonMenu2
    settingsUsesLam = true
    settingsPanel = LAM:RegisterAddonPanel(ADDON_NAME, {
        type = "panel",
        name = "Mount Shuffle",
        version = ADDON_VERSION,
        registerForRefresh = true,
    })
    LAM:RegisterOptionControls(ADDON_NAME, {
        {
            type = "dropdown",
            name = "Mount",
            choices = lamChoices,
            getFunc = function() return pickerNames[selectedMount] or PICK_A_MOUNT end,
            setFunc = function(name) selectedMount = pickerMounts[name] end,
            scrollable = 15,
            width = "half",
            reference = "PerCharacterMountsPicker",
        },
        {
            type = "description",
            title = GetListTitle,
            text = GetListLines,
            disabled = function() return not IsEnabled() end,
            width = "half",
        },
        {
            type = "button",
            name = "Add",
            tooltip = function() return GetActionTooltip("Adds %s to %s's favourite mounts.") end,
            disabled = CannotAdd,
            func = function() SetFavourite(selectedMount, true) end,
            width = "half",
        },
        {
            type = "button",
            name = "Remove",
            tooltip = function() return GetActionTooltip("Takes %s off %s's favourite mounts.") end,
            disabled = CannotRemove,
            func = function() SetFavourite(selectedMount, false) end,
            width = "half",
        },
        {
            type = "button",
            name = "Preview",
            tooltip = "Opens the mount in Collections, where it's previewed.",
            disabled = function() return not CanPreview(selectedMount) end,
            func = function() PreviewMount(selectedMount) end,
            width = "half",
        },
        {
            type = "button",
            name = "Clear all",
            warning = function() return string.format("Removes every favourite mount from %s.", character.name) end,
            isDangerous = true,
            disabled = CannotClear,
            func = ClearFavourites,
            width = "half",
        },
        {
            type = "checkbox",
            name = "Own favourite mounts for this character",
            tooltip = "On: this character keeps its own favourite mounts. Off: it uses your normal favourites.",
            getFunc = IsEnabled,
            setFunc = function(value) SetEnabled(value) end,
            default = true,
        },
    })
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == settingsPanel and PerCharacterMountsPicker then
            PerCharacterMountsPicker:UpdateChoices(BuildPicker())
        end
    end)
end
local function FillLamPicker()
    if settingsUsesLam then
        for index, name in ipairs(BuildPicker()) do
            lamChoices[index] = name
        end
    end
end
local function CreateSettingsPanel()
    local isConsole = IsConsoleUI and IsConsoleUI()
    if LibHarvensAddonSettings and (isConsole or not LibAddonMenu2) then
        CreateHarvensSettings()
    elseif LibAddonMenu2 then
        CreateLamSettings()
    end
end
local function Start()
    local reason = "login"
    if character.isNew then
        reason = "first"
    elseif turnedBackOn then
        reason = "on"
    end
    character.isNew = nil
    Apply(reason)
end
local function StartWithoutReload()
    if normalIsSaved then
        return
    end
    normalIsSaved = true
    for collectibleId in pairs(normal.favourites) do
        savedOnDisk[collectibleId] = true
    end
    Start()
end
local function ReloadToSaveNormal()
    if not pcall(ReloadUI, "ingame") then
        StartWithoutReload()
    end
end
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
    FillLamPicker()
    local accountFavourites = GetAccountFavourites()
    if not normal then
        normal = { favourites = accountFavourites, timestamp = GetTimeStamp() }
        normals[GetDisplayName()] = normal
    end
    gameMaySwitchToAny = not HasAnyFavouriteMounts()
    if character.randomMountType == nil then
        character.randomMountType = GetRandomMountType(PLAYER)
    end
    if not normalIsSaved then
        Print("reloading the UI once to save your current favourite mounts.")
        state = "ready"
        zo_callLater(ReloadToSaveNormal, RELOAD_DELAY_MS)
        zo_callLater(StartWithoutReload, RELOAD_DELAY_MS + RELOAD_TIMEOUT_MS)
        return
    end
    Start()
end
local function OnCollectibleUserFlagsUpdated(_, collectibleId, _, newFlags)
    if state == "loading" or GetCollectibleCategoryType(collectibleId) ~= MOUNT then
        return
    end
    local isFavourite = ZO_FlagHelpers.MaskHasFlag(newFlags, FAVOURITE)
    local changed = (known[collectibleId] or false) ~= isFavourite
    known[collectibleId] = isFavourite or nil
    if not changed then
        return
    end
    local asked = requested[collectibleId]
    if state == "ready" or asked == nil or (isFavourite and asked == false) then
        local target = GetTargetList()
        target[collectibleId] = isFavourite or nil
        if isFavourite then
            dropped[collectibleId] = nil
            if target == character.favourites then
                WantRandomFavourite()
            end
        end
        if state == "ready" then
            RestoreRandomFavourite()
        end
    end
end
local function OnRandomMountSettingChanged(_, playerRandomMountType)
    randomFavouriteSent = false
    if playerRandomMountType == RANDOM_MOUNT_TYPE_ANY
        and (not HasAnyFavouriteMounts() or (state ~= "ready" and gameMaySwitchToAny)) then
        gameMaySwitchToAny = true
        return
    end
    character.randomMountType = playerRandomMountType
    character.switchToRandomFavourite = nil
end
local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    PerCharacterMounts_SV = PerCharacterMounts_SV or {}
    local world = GetWorldName()
    PerCharacterMounts_SV[world] = PerCharacterMounts_SV[world] or {}
    savedCharacters = PerCharacterMounts_SV[world]
    local characterId = GetCurrentCharacterId()
    character = savedCharacters[characterId] or {}
    savedCharacters[characterId] = character
    character.name = GetUnitName("player")
    character.account = GetDisplayName()
    if character.enabled == nil then
        character.enabled = true
        character.favourites = {}
        character.isNew = true
    elseif not character.enabled and (character.revision or 1) < 2 then
        character.enabled = true
        turnedBackOn = true
    end
    if (character.revision or 1) < 3 and character.enabled and next(character.favourites or {}) ~= nil then
        WantRandomFavourite()
    end
    character.revision = DATA_REVISION
    PerCharacterMounts_Backup = PerCharacterMounts_Backup or {}
    normals = PerCharacterMounts_Backup[world] or {}
    if normals.favourites then
        normals = { [GetDisplayName()] = normals }
    end
    PerCharacterMounts_Backup[world] = normals
    normal = normals[GetDisplayName()]
    normalIsSaved = normal ~= nil
    if normal then
        for collectibleId in pairs(normal.favourites) do
            savedOnDisk[collectibleId] = true
        end
    end
    local counts = GetCharacterCounter()
    for characterId, entry in pairs(savedCharacters) do
        if counts(characterId, entry) and entry.favourites and not entry.isNew then
            for collectibleId in pairs(entry.favourites) do
                savedOnDisk[collectibleId] = true
            end
        end
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_COLLECTIBLE_USER_FLAGS_UPDATED, OnCollectibleUserFlagsUpdated)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_RANDOM_MOUNT_SETTING_CHANGED, OnRandomMountSettingChanged)
    SLASH_COMMANDS["/pcm"] = OnSlashCommand
    CreateSettingsPanel()
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
