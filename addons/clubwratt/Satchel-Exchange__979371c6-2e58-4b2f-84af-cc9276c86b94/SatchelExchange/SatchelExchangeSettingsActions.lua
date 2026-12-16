-- SatchelExchangeSettingsActions.lua: Gamepad-friendly settings page via
-- LibHarvensAddonSettings (register with AddAddon + AddSetting; never call
-- CreateAddonSettingsPanel from an addon).

local SatchelExchangeSettingsActions = {}

---@return SatchelExchangeSavedVars
local function GetSettings()
    return SatchelExchange.state.savedVars
end

local BagUtils = SatchelExchange.BagUtils
local ListActions = SatchelExchange.ListActions

local AUTO_OPEN_ITEMS = {
    { name = "Off", data = "off" },
    { name = "Listed containers, bound only", data = "bound" },
    { name = "Listed containers", data = "all" },
}

local CONTAINERS_SECTION_LABEL = "Containers"

---@param mode string
---@return string
local function GetAutoOpenName(mode)
    for _, item in ipairs(AUTO_OPEN_ITEMS) do
        if item.data == mode then
            return item.name
        end
    end
    return AUTO_OPEN_ITEMS[1].name
end

---@param entry SatchelExchangeUnopenedEntry
---@return string
local function GetUnopenedTooltip(entry)
    if entry.itemName then
        return string.format("Open the item named %s: on arrival (while Open containers on arrival is on) and for Open containers now. Leave off to keep the stack. Each survey, each writ and the treasure map has a switch of its own.", entry.itemName)
    end
    return "Open every other item of the game's Unopened type: tradeable antiquity leads (opening one grants you the lead, so it can no longer be traded or sold), Nowhere Keys, and any kind a later game update adds. On arrival (while Open containers on arrival is on) and for Open containers now. Leave off to keep them."
end

---One section per group of Unopened items, one checkbox per kind.
---@param LAS table
---@return table[]
local function BuildUnopenedRows(LAS)
    local rows = {}
    for _, group in ipairs(BagUtils.UNOPENED_GROUPS) do
        rows[#rows + 1] = {
            type = LAS.ST_SECTION,
            label = group.label,
        }
        for _, entry in ipairs(group.entries) do
            rows[#rows + 1] = {
                type = LAS.ST_CHECKBOX,
                label = entry.label,
                tooltip = GetUnopenedTooltip(entry),
                getFunction = function()
                    return GetSettings()[entry.setting]
                end,
                setFunction = function(value)
                    GetSettings()[entry.setting] = value
                end,
            }
        end
    end
    return rows
end

-- The rows of the containers met sit inside the Containers section, after
-- the button and the geodes, and are redrawn when the addon meets a new kind
-- of container. The section itself stays: on the console it is the submenu
-- the player may be inside.
---@type table|nil
local listPanel
local listFirstRowIndex = 0
local listRowCount = 0

---@param choice SatchelExchangeListChoice
---@param LAS table
---@return table
local function BuildListRow(choice, LAS)
    return {
        type = LAS.ST_CHECKBOX,
        label = choice.name,
        tooltip = string.format("Open %s: on arrival (while Open containers on arrival is on) and for Open containers now. Leave off to keep it boxed.", choice.name),
        getFunction = function()
            return ListActions.IsListed(choice.itemId)
        end,
        setFunction = function(value)
            ListActions.SetListed(choice.itemId, value == true)
        end,
    }
end

---Redraw the list's rows: one checkbox per kind of container the addon has
---met, the listed ones first.
function SatchelExchangeSettingsActions.RefreshContainerRows()
    local LAS = _G["LibHarvensAddonSettings"]
    if not listPanel or not LAS then
        return
    end
    listPanel:RemoveSettings(listFirstRowIndex, listRowCount)
    local rows = {}
    for _, choice in ipairs(ListActions.GetChoices()) do
        rows[#rows + 1] = BuildListRow(choice, LAS)
    end
    if #rows == 0 then
        rows[1] = {
            type = LAS.ST_LABEL,
            label = "No containers yet",
            -- A label is selectable on the console only when it has a tooltip.
            tooltip = "Each kind of container is listed here once it has been in your backpack, switched off. Switch on the ones you want opened.",
        }
    end
    listPanel:AddSettings(rows, listFirstRowIndex)
    listRowCount = #rows
end

-- L2 and R2 jump to the top and the bottom of this addon's settings list,
-- the way they do in the game's own long gamepad lists. The library's page is
-- shared by every addon, so the two binds answer only while this addon's page
-- is the one selected, and stand aside where the page already binds the
-- triggers itself.
local TRIGGER_KEYBINDS = { "UI_SHORTCUT_LEFT_TRIGGER", "UI_SHORTCUT_RIGHT_TRIGGER" }

---@param LAS table
---@param panel table
---@return boolean added
local function AddTriggerJumps(LAS, panel)
    local scrollList = LAS.scrollList
    local descriptor = scrollList and scrollList.keybindStripDescriptor
    if type(descriptor) ~= "table" or type(scrollList.GetCurrentList) ~= "function" then
        return false
    end
    for _, bind in ipairs(descriptor) do
        if bind.keybind == TRIGGER_KEYBINDS[1] or bind.keybind == TRIGGER_KEYBINDS[2] then
            return false
        end
    end
    local function Jump(toLast)
        local list = scrollList:GetCurrentList()
        if not list or list:IsEmpty() then
            return
        end
        if toLast then
            list:SetLastIndexSelected(ZO_PARAMETRIC_MOVEMENT_TYPES.JUMP_NEXT)
        else
            list:SetFirstIndexSelected(ZO_PARAMETRIC_MOVEMENT_TYPES.JUMP_PREVIOUS)
        end
    end
    local function IsOurPage()
        return panel.selected == true
    end
    for index, keybind in ipairs(TRIGGER_KEYBINDS) do
        local toLast = index == 2
        descriptor[#descriptor + 1] = {
            -- Ethereal binds show no text; the name only identifies the bind.
            name = "Satchel Exchange " .. keybind,
            keybind = keybind,
            ethereal = true,
            visible = IsOurPage,
            callback = function()
                Jump(toLast)
            end,
        }
    end
    return true
end

---The library builds its gamepad page the first time the main menu opens, so
---the binds go in then (or now, should it already exist). PC has no such page.
---@param LAS table
---@param panel table
local function InstallTriggerJumps(LAS, panel)
    if LAS.scrollList then
        AddTriggerJumps(LAS, panel)
        return
    end
    if type(LAS.CreateAddonSettingsPanel) ~= "function" or type(ZO_PostHook) ~= "function" then
        return
    end
    ZO_PostHook(LAS, "CreateAddonSettingsPanel", function(self)
        AddTriggerJumps(self, panel)
    end)
end

---Folders, top to bottom: the master switch above them; Vendor satchels;
---Containers (the button, the two settings for opening, the geodes, the
---containers met); one folder per group of Unopened items.
function SatchelExchangeSettingsActions.Initialize()
    local LAS = _G["LibHarvensAddonSettings"]
    if not LAS or not LAS.AddAddon then
        return
    end

    local panel = LAS:AddAddon("Satchel Exchange")
    panel.author = "clubwratt"
    panel.version = "v" .. tostring(SatchelExchange.version)

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Enable Satchel Exchange",
        tooltip = "Master switch for buying and for opening containers. Turning this off also disarms any pending auto-exchange.",
        getFunction = function()
            return GetSettings().enabled
        end,
        setFunction = function(value)
            GetSettings().enabled = value
            if not value then
                SatchelExchange.StoreActions.Stop("disabled in settings")
            end
        end,
    })

    -- Vendor satchels
    panel:AddSetting({
        type = LAS.ST_SECTION,
        label = "Vendor satchels",
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Auto-exit vendor after buying",
        tooltip = "Close the store and end the interaction as soon as the satchel is bought.",
        getFunction = function()
            return GetSettings().autoCloseStore
        end,
        setFunction = function(value)
            GetSettings().autoCloseStore = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_SLIDER,
        label = "Auto-resume window (minutes)",
        tooltip = "How long the armed auto-exchange survives between vendor visits.",
        min = 1,
        max = 15,
        step = 1,
        format = "%.0f",
        getFunction = function()
            return math.floor(GetSettings().resumeWindowMs / 60000)
        end,
        setFunction = function(value)
            local minutes = tonumber(value)
            if minutes then
                GetSettings().resumeWindowMs = minutes * 60000
            end
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Unbox bought satchels",
        tooltip = "Open the satchel an Auto-Buy run bought right after leaving the vendor and take all its contents, whatever Open containers on arrival says and whether or not it is switched on under Containers.",
        getFunction = function()
            return GetSettings().autoUnbox
        end,
        setFunction = function(value)
            GetSettings().autoUnbox = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_SLIDER,
        label = "Wait for a bought satchel (seconds)",
        tooltip = "Stop waiting for a bought satchel to reach the backpack this long after leaving the vendor. Raise it only if satchels take unusually long to arrive.",
        min = 2,
        max = 15,
        step = 1,
        format = "%.0f",
        getFunction = function()
            return math.floor(GetSettings().unboxTimeoutMs / 1000)
        end,
        setFunction = function(value)
            local seconds = tonumber(value)
            if seconds then
                GetSettings().unboxTimeoutMs = seconds * 1000
            end
        end,
    })

    -- Containers: nothing in it is opened until its own switch is on.
    panel:AddSetting({
        type = LAS.ST_SECTION,
        label = CONTAINERS_SECTION_LABEL,
    })

    panel:AddSetting({
        type = LAS.ST_BUTTON,
        label = "Open containers now",
        tooltip = "Close this menu and open the containers in your backpack that are switched on below, one after another. Every kind of container in your backpack gets its switch on this list. Locked items, style pages and the Explorer's Pack treasure map boxes are never opened. The same action is the Open Containers entry on the LibRadialMenu wheel.",
        buttonText = "Open",
        clickHandler = function()
            SatchelExchange.UnboxActions.UnboxAll()
        end,
    })

    panel:AddSetting({
        type = LAS.ST_DROPDOWN,
        label = "Open containers on arrival",
        tooltip = "Open a container the moment it reaches your backpack (loot, mail, rewards, purchases) and take all its contents. Only the containers you have switched on under Containers are opened; Bound only also leaves the tradeable ones shut. Locked items, style pages and the Explorer's Pack treasure map boxes are never opened. Set AutoLoot+'s own auto unbox to None, and turn off Lazy Writ Crafter's container opening to have writ boxes opened here.",
        items = AUTO_OPEN_ITEMS,
        getFunction = function()
            return GetAutoOpenName(GetSettings().autoOpenMode)
        end,
        setFunction = function(_, _, item)
            GetSettings().autoOpenMode = item.data
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Tell me when a container is kept boxed",
        tooltip = "When a container is kept boxed because you have not switched its kind on under Containers, say so on screen. Each kind is mentioned once, and arrivals raise at most one message every 5 minutes. A kind you have switched on or off yourself is never mentioned.",
        getFunction = function()
            return GetSettings().announceKeptBoxed
        end,
        setFunction = function(value)
            GetSettings().announceKeptBoxed = value
        end,
    })

    local _, geodesIndex = panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Transmute geodes",
        tooltip = "Open transmute geodes: on arrival (while Open containers on arrival is on) and for Open containers now. Leave off to keep a hoard of geodes unopened.",
        getFunction = function()
            return GetSettings().openGeodes
        end,
        setFunction = function(value)
            GetSettings().openGeodes = value
        end,
    })
    listPanel = panel
    listFirstRowIndex = geodesIndex + 1
    listRowCount = 0

    -- Unopened items: a folder per group (surveys, writs, maps and leads).
    panel:AddSettings(BuildUnopenedRows(LAS))

    SatchelExchangeSettingsActions.RefreshContainerRows()
    ListActions.SetOnKnownChanged(SatchelExchangeSettingsActions.RefreshContainerRows)
    InstallTriggerJumps(LAS, panel)
end

SatchelExchange.SettingsActions = SatchelExchangeSettingsActions
