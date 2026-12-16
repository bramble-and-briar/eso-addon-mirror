-- BetterCharacterOverviewEntryActions.lua: the ways in from the game's Inventory.
-- One button, "All Inventories" on Square (UI_SHORTCUT_SECONDARY), added to
-- the Inventory's category list and Craft Bag button groups as plain data,
-- once per UI load. And the tab doorway: R1 past the Inventory's last tab
-- (the Craft Bag) opens All Inventories, as tabbing over would. Nothing of
-- BCO's runs when the Inventory opens after that. See ARCHITECTURE.md
-- (rules 1 to 3, Entry point, Tab doorway).
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local DebugLog = I.DebugLog
local Guard = I.Guard
local LogOn = I.LogOn
local StepLog = I.StepLog
-- @imports end

BCO.entryInstalled = false
BCO.entryStatus = "not installed"

local ENTRY_KEYBIND = "UI_SHORTCUT_SECONDARY"

-- The groups of the game's Inventory that leave Square free.
local ENTRY_GROUPS = {
    "categoryListKeybindStripDescriptor",
    "craftBagKeybindStripDescriptor",
}

---@return string outcome "added", "present", "key taken" or "missing"
local function AddToGroup(group, descriptor)
    if type(group) ~= "table" then
        return "missing"
    end

    for index = 1, #group do
        local existing = group[index]

        if existing == descriptor then
            return "present"
        end

        if type(existing) == "table"
            and existing.keybind == descriptor.keybind
        then
            return "key taken"
        end
    end

    group[#group + 1] = descriptor
    return "added"
end

local function AttachEntry(inventory)
    local outcomes = {}

    for index = 1, #ENTRY_GROUPS do
        local name = ENTRY_GROUPS[index]
        outcomes[index] = AddToGroup(inventory[name], BCO.entryDescriptor)
    end

    BCO.entryStatus = "category list: "
        .. outcomes[1]
        .. ", craft bag: "
        .. outcomes[2]
    DebugLog("screen: ", "Inventory button: %s", BCO.entryStatus)
end

-- ---------------------------------------------------------------------
-- The line that answers the probe (only while /bcolog is on)
-- ---------------------------------------------------------------------
-- The fault a way in or back could plant is a function of the game's made
-- while BCO's code was on the stack: the game then refuses its private
-- calls ("Use does nothing"). The game says of any function whether it
-- trusts it, so 1.5 s after All Inventories closes onto the Inventory one
-- line counts what the Inventory would run: the functions of the buttons on
-- the strip and of its item actions. Scaffolding of the probe: it goes once
-- the console has answered.
local WITNESS_MS = 1500
local openedBy = nil
local witnessWatching = false

local function CanAskTrust()
    return type(IsTrustedFunction) == "function"
        and not (
            type(IsPrivateFunction) == "function"
            and IsPrivateFunction("IsTrustedFunction")
        )
        and not (
            type(IsProtectedFunction) == "function"
            and IsProtectedFunction("IsTrustedFunction")
        )
end

---@param add fun(count: fun(label: any, fn: any)) hands each function to count
---@return string text "N trusted, M untrusted (labels)"
local function TrustOf(add)
    local trusted, untrusted, names = 0, 0, {}

    add(function(label, fn)
        if type(fn) ~= "function" then
            return
        end

        if IsTrustedFunction(fn) then
            trusted = trusted + 1
        else
            untrusted = untrusted + 1
            names[#names + 1] = tostring(label)
        end
    end)

    table.sort(names)

    return string.format(
        "%d trusted, %d untrusted%s",
        trusted,
        untrusted,
        #names > 0 and (" (" .. table.concat(names, ", ") .. ")") or ""
    )
end

local function WriteWitness(way)
    local scene = SCENE_MANAGER:GetCurrentScene()
    local sceneName = scene and scene:GetName() or "none"

    if not CanAskTrust() then
        DebugLog(
            "screen: ",
            "way back, 1.5 s on: opened by %s; scene %s; the game answers no question of trust here",
            way,
            sceneName
        )
        return
    end

    -- The strip holds a button for each key on it, or the descriptor itself
    -- for a key with no button drawn.
    local buttons = TrustOf(function(count)
        for keybind, entry in pairs(KEYBIND_STRIP.keybinds or {}) do
            local descriptor = entry.keybindButtonDescriptor or entry

            count(keybind, descriptor.callback)
        end
    end)

    local inventory = rawget(_G, "GAMEPAD_INVENTORY")
    local slotActions = inventory
        and inventory.itemActions
        and inventory.itemActions.slotActions
    local actions = TrustOf(function(count)
        local list = slotActions and slotActions.m_slotActions or {}

        for index = 1, #list do
            count(list[index][1], list[index][2])
        end
    end)

    DebugLog(
        "screen: ",
        "way back, 1.5 s on: opened by %s; scene %s; the strip's buttons: %s; the Inventory's item actions: %s",
        way,
        sceneName,
        buttons,
        actions
    )
end

local GuardedWriteWitness = Guard("WriteWitness", WriteWitness)

local OnOwnSceneState = Guard("WitnessOnClose", function(_, newState)
    local way = openedBy

    if newState ~= SCENE_HIDDEN or not way then
        return
    end

    openedBy = nil

    if LogOn() then
        zo_callLater(function()
            GuardedWriteWitness(way)
        end, WITNESS_MS)
    end
end)

---@param way string how it was opened, for the line
---@return boolean opened
local function OpenFromInventory(way)
    StepLog("opening by %s", way)

    if not BCO:Open() then
        StepLog("not opened")
        return false
    end

    StepLog("its scene asked for")
    openedBy = way

    if not witnessWatching then
        witnessWatching = true
        BCO.scene:RegisterCallback("StateChange", OnOwnSceneState)
    end

    return true
end

-- ---------------------------------------------------------------------
-- The tab doorway
-- ---------------------------------------------------------------------
-- The Inventory's tabs are a tab bar in its header. R1 on the last tab
-- moves nowhere, and the tab bar then asks its sound function for the
-- sound of a refused move (zo_gamepadparametricscrolllisttemplates.lua:
-- 240-256). The game has a setter for that function on a header
-- (ZO_GamepadGenericHeader_SetTabBarPlaySoundFunction), so the doorway is
-- one function given to the game through its own setter: it passes every
-- sound on to the function the tab bar had, and on a refused move on the
-- last tab it opens All Inventories instead, with the sound of a tab
-- forward. No function of the game's is wrapped and no method replaced; the
-- tab bar's own function is put back by RemoveTabDoorway. In All
-- Inventories L1 is the game's own Back (ScreenActions), so the way back
-- lands on the tab it was left from.
BCO.doorwayStatus = "not placed"

local doorHeader, doorTabBar, gameTabSound = nil, nil, nil

local OpenThroughDoor = Guard("OpenFromTabBar", function()
    return OpenFromInventory("R1 past the last tab")
end)

local function DoorTabSound(movementType, ...)
    local tabBar = doorTabBar

    if movementType == ZO_TABBAR_MOVEMENT_TYPES.PAGE_NAVIGATION_FAILED then
        StepLog(
            "the Inventory's tab bar refused a move on tab %s of %s",
            tostring(tabBar:GetSelectedIndex()),
            tostring(tabBar:GetNumItems())
        )

        if tabBar:GetNumItems() > 1
            and tabBar:GetSelectedIndex() == tabBar:GetNumItems()
            and OpenThroughDoor()
        then
            gameTabSound(ZO_TABBAR_MOVEMENT_TYPES.PAGE_FORWARD)
            StepLog("back in the tab bar's own move")
            return
        end
    end

    return gameTabSound(movementType, ...)
end

function BCO:IsTabDoorwayWanted()
    local settings = self.savedVars and self.savedVars.settings

    return not (settings and settings.tabDoorway == false)
end

---@return boolean placed the doorway is on the Inventory's tab bar
function BCO:PlaceTabDoorway()
    if doorTabBar then
        return true
    end

    if not self:IsTabDoorwayWanted() then
        self.doorwayStatus = "off"
        return false
    end

    local inventory = rawget(_G, "GAMEPAD_INVENTORY")
    local header = type(inventory) == "table" and inventory.header
    local tabBar = header and header.tabBar

    if not tabBar then
        self.doorwayStatus = "waiting for the Inventory's first opening"
        return false
    end

    if type(tabBar.onPlaySoundFunction) ~= "function"
        or type(ZO_GamepadGenericHeader_SetTabBarPlaySoundFunction)
            ~= "function"
        or type(ZO_TABBAR_MOVEMENT_TYPES) ~= "table"
    then
        self.doorwayStatus = "the Inventory's tab bar is not the one this was written for"
        return false
    end

    doorHeader, doorTabBar = header, tabBar
    gameTabSound = tabBar.onPlaySoundFunction
    ZO_GamepadGenericHeader_SetTabBarPlaySoundFunction(header, DoorTabSound)
    self.doorwayStatus = "placed"
    DebugLog("screen: ", "tab doorway: placed on the Inventory's tab bar")
    return true
end

-- Puts the tab bar's own sound function back.
function BCO:RemoveTabDoorway()
    if doorTabBar then
        -- Another add-on's function put there since stays where it is.
        if doorTabBar.onPlaySoundFunction == DoorTabSound then
            ZO_GamepadGenericHeader_SetTabBarPlaySoundFunction(
                doorHeader,
                gameTabSound
            )
        end

        doorHeader, doorTabBar, gameTabSound = nil, nil, nil
        DebugLog("screen: ", "tab doorway: taken off the Inventory's tab bar")
    end

    self.doorwayStatus = self:IsTabDoorwayWanted()
        and "not placed"
        or "off"
end

---@return boolean installed the button is on the Inventory, or will be at its first opening
function BCO:InstallEntry()
    if self.entryInstalled then
        return true
    end

    local inventory = rawget(_G, "GAMEPAD_INVENTORY")

    if type(inventory) ~= "table"
        or type(inventory.InitializeKeybindStrip) ~= "function"
        or type(SecurePostHook) ~= "function"
    then
        self.entryStatus =
            "no gamepad Inventory to attach to; /bco opens All Inventories"
        return false
    end

    self.entryDescriptor = {
        name = "All Inventories",
        keybind = ENTRY_KEYBIND,
        order = 1500,
        sound = SOUNDS and SOUNDS.GAMEPAD_MENU_FORWARD,
        callback = Guard("OpenFromInventory", function()
            OpenFromInventory("Square")
        end),
    }

    self.entryInstalled = true

    if inventory.categoryListKeybindStripDescriptor then
        -- The Inventory has been opened already in this UI load: its groups
        -- exist. The button shows from the next time the game puts them on
        -- the strip.
        AttachEntry(inventory)
        self:PlaceTabDoorway()
        return true
    end

    -- The game builds its button groups once, the first time the Inventory
    -- opens, and puts them on the strip after this returns.
    self.entryStatus = "waiting for the Inventory's first opening"
    SecurePostHook(
        inventory,
        "InitializeKeybindStrip",
        Guard("AttachEntry", function()
            AttachEntry(inventory)
            BCO:PlaceTabDoorway()
        end)
    )

    return true
end
