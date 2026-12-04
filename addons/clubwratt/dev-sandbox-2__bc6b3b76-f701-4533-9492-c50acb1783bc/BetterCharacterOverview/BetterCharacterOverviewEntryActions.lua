-- BetterCharacterOverviewEntryActions.lua: the way in from the game's Inventory.
-- One button, "All Inventories" on Square (UI_SHORTCUT_SECONDARY), added to
-- the Inventory's category list and Craft Bag button groups as plain data,
-- once per UI load. Nothing of BCO's runs when the Inventory opens after
-- that. See ARCHITECTURE.md (rules 1 and 3, Entry point).
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local DebugLog = I.DebugLog
local Guard = I.Guard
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
            BCO:Open()
        end),
    }

    self.entryInstalled = true

    if inventory.categoryListKeybindStripDescriptor then
        -- The Inventory has been opened already in this UI load: its groups
        -- exist. The button shows from the next time the game puts them on
        -- the strip.
        AttachEntry(inventory)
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
        end)
    )

    return true
end
