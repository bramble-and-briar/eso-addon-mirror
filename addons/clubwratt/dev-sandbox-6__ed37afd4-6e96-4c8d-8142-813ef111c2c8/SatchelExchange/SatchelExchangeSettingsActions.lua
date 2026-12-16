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

local LIST_SECTION_LABEL = "Containers to open"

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
        return string.format("Open the item named %s: on arrival (while Open containers on arrival is on) and for Open Containers. Leave off to keep the stack. Each survey, each writ and the treasure map has a switch of its own.", entry.itemName)
    end
    return "Open every other item of the game's Unopened type: tradeable antiquity leads (opening one grants you the lead, so it can no longer be traded or sold), Nowhere Keys, and any kind a later game update adds. On arrival (while Open containers on arrival is on) and for Open Containers. Leave off to keep them."
end

---One checkbox per kind of Unopened item, under a section per group.
---@param panel table
---@param LAS table
local function AddUnopenedSettings(panel, LAS)
    for _, group in ipairs(BagUtils.UNOPENED_GROUPS) do
        panel:AddSetting({
            type = LAS.ST_SECTION,
            label = group.label,
        })
        for _, entry in ipairs(group.entries) do
            panel:AddSetting({
                type = LAS.ST_CHECKBOX,
                label = entry.label,
                tooltip = GetUnopenedTooltip(entry),
                getFunction = function()
                    return GetSettings()[entry.setting]
                end,
                setFunction = function(value)
                    GetSettings()[entry.setting] = value
                end,
            })
        end
    end
end

-- The list's rows sit under their section and are redrawn when the addon
-- meets a new kind of container. The section itself stays: on the console it
-- is the submenu the player may be inside.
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
        tooltip = string.format("Open %s: on arrival (while Open containers on arrival is on) and for Open Containers. Leave off to keep it boxed.", choice.name),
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
            tooltip = "Each kind of container is listed here once it has been in your backpack, switched off. Check my backpack lists the ones in it now. Switch on the ones you want opened.",
        }
    end
    listPanel:AddSettings(rows, listFirstRowIndex)
    listRowCount = #rows
end

function SatchelExchangeSettingsActions.Initialize()
    local LAS = _G["LibHarvensAddonSettings"]
    if not LAS or not LAS.AddAddon then
        SatchelExchange.Log("LibHarvensAddonSettings not available; settings page disabled")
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

    panel:AddSetting({
        type = LAS.ST_BUTTON,
        label = "Disarm Auto-Exchange",
        tooltip = "Cancel the pending Talk-to-buy loop without turning the addon off. It also disarms via the in-store keybind or after the resume window expires.",
        buttonText = "Disarm",
        clickHandler = function()
            SatchelExchange.StoreActions.Disarm()
        end,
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
        type = LAS.ST_SECTION,
        label = "Containers",
    })

    panel:AddSetting({
        type = LAS.ST_DROPDOWN,
        label = "Open containers on arrival",
        tooltip = "Open a container the moment it reaches your backpack (loot, mail, rewards, purchases) and take all its contents. Only the containers you have switched on under Containers to open are opened; Bound only also leaves the tradeable ones shut. Locked items, style pages and the Explorer's Pack treasure map boxes are never opened; geodes and Unopened surveys, writs, maps and leads only with their own switch on. Set AutoLoot+'s own auto unbox to None, and turn off Lazy Writ Crafter's container opening to have writ boxes opened here.",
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
        label = "Open transmute geodes",
        tooltip = "Count transmute geodes as containers, on arrival and for Open Containers. Leave off to keep a hoard of geodes unopened.",
        getFunction = function()
            return GetSettings().openGeodes
        end,
        setFunction = function(value)
            GetSettings().openGeodes = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Stack items after opening",
        tooltip = "When the containers are open, stack all items in your backpack (the game's Stack All), so contents that landed in a slot of their own join the stack you already hold. It also stacks when the backpack runs out of room, to free space and keep opening. Only runs when there is something to stack.",
        getFunction = function()
            return GetSettings().stackAfterOpening
        end,
        setFunction = function(value)
            GetSettings().stackAfterOpening = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Tell me when a container is kept boxed",
        tooltip = "When a container is kept boxed because you have not allowed its kind yet, say so on screen. Each kind is mentioned once, and arrivals raise at most one message every 5 minutes. A kind you have switched on or off yourself is never mentioned.",
        getFunction = function()
            return GetSettings().announceKeptBoxed
        end,
        setFunction = function(value)
            GetSettings().announceKeptBoxed = value
        end,
    })

    panel:AddSetting({
        type = LAS.ST_BUTTON,
        label = "Open listed containers now",
        tooltip = "Close this menu and open the containers in your backpack that you have switched on under Containers to open, one after another. Unopened surveys, writs, maps and leads are opened only where their own switch, in the Unopened menus, is on. Locked items, style pages and the Explorer's Pack treasure map boxes are never opened. The same action is the Open Containers entry on the LibRadialMenu wheel.",
        buttonText = "Open",
        clickHandler = function()
            SatchelExchange.UnboxActions.UnboxAll()
        end,
    })

    -- The list: nothing under it is opened until its own switch is on.
    local _, listSectionIndex = panel:AddSetting({
        type = LAS.ST_SECTION,
        label = LIST_SECTION_LABEL,
    })
    panel:AddSetting({
        type = LAS.ST_BUTTON,
        label = "Check my backpack",
        tooltip = "Look through your backpack without opening anything. Every kind of container in it is listed below, so you can switch on the ones you want opened, and a message says how many containers would be opened now and how many are kept boxed.",
        buttonText = "Check",
        clickHandler = function()
            SatchelExchange.UnboxActions.CheckBackpack()
        end,
    })
    listPanel = panel
    listFirstRowIndex = listSectionIndex + 2
    listRowCount = 0

    AddUnopenedSettings(panel, LAS)

    panel:AddSetting({
        type = LAS.ST_SECTION,
        label = "Vendor satchels",
    })

    panel:AddSetting({
        type = LAS.ST_CHECKBOX,
        label = "Unbox bought satchels",
        tooltip = "Open the satchel an Auto-Buy run bought right after leaving the vendor and take all its contents, whatever the arrival setting above says.",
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

    SatchelExchangeSettingsActions.RefreshContainerRows()
    ListActions.SetOnKnownChanged(SatchelExchangeSettingsActions.RefreshContainerRows)
end

SatchelExchange.SettingsActions = SatchelExchangeSettingsActions
