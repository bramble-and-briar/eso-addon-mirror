-- Settings.lua
-- The page under Settings > Addons, and sharing the order through group chat.

local FC = FluctuatingCurrent
local EMPTY = "(empty)"
local CHAT_PREFIX = "Current order: "

FC.defaults = {
    order          = { "", "", "", "", "", "", "", "", "", "", "", "" },
    swapAfter      = 12,    -- call the swap after this many seconds
    callOnAllModes = false, -- also call swaps outside hard mode
    warnDistance   = 6,     -- metres; 0 turns the warning off
    acceptOrder    = true,  -- use the order the group leader posts
    sounds         = true,
    showPanel      = true,
    showOrder      = true,
    panelScale     = 100,
    callScale      = 100,
    panelPos       = { x = -500, y = -150 },
    callPos        = { x = 0, y = -220 },
}

local panelControl

------------------------------------------------------------
-- Swap order
------------------------------------------------------------

-- What the dropdowns offer: your group, plus anyone already in the order.
local labels, values = { EMPTY }, { "" }
local function RebuildChoices()
    for i = #labels, 2, -1 do labels[i], values[i] = nil, nil end
    local seen = {}
    local function Add(name)
        local key = FC.Key(name)
        if key ~= "" and not seen[key] then
            seen[key] = true
            labels[#labels + 1] = FC.Short(name)
            values[#values + 1] = name
        end
    end
    -- Saved names go first so their exact spelling is the one offered.
    for i = 1, FC.SLOTS do Add(FC.sv.order[i]) end
    Add(GetUnitDisplayName("player"))
    for i = 1, GetGroupSize() do
        Add(GetUnitDisplayName(GetGroupUnitTagByIndex(i)))
    end
end

function FC.RefreshSettings()
    RebuildChoices()
    for i = 1, FC.SLOTS do
        local dropdown = _G["FluctuatingCurrentSlot" .. i]
        if dropdown then
            dropdown:UpdateChoices(labels, values)
            dropdown:UpdateValue()
        end
    end
end

-- Replace the whole order. Empty names and repeats are dropped.
function FC.SetOrder(names)
    local seen, slot = {}, 0
    for i = 1, FC.SLOTS do FC.sv.order[i] = "" end
    for _, name in ipairs(names) do
        local key = FC.Key(name)
        if key ~= "" and not seen[key] and slot < FC.SLOTS then
            seen[key] = true
            slot = slot + 1
            FC.sv.order[slot] = name
        end
    end
    FC.state.lastSlot = 0
    FC.RefreshSettings()
end

local function SetSlot(slot, name)
    -- Someone can only be in the order once, so moving them swaps the two slots.
    if name ~= "" then
        for i = 1, FC.SLOTS do
            if i ~= slot and FC.Key(FC.sv.order[i]) == FC.Key(name) then
                FC.sv.order[i] = FC.sv.order[slot]
            end
        end
    end
    FC.sv.order[slot] = name
    -- Wait a moment: the dropdown that was just clicked is still closing.
    zo_callLater(FC.RefreshSettings, 50)
end

-- Healers first, then damage dealers. Tanks are left out; add them by hand.
local function FillFromGroup()
    local healers, others = {}, {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        local role = GetGroupMemberSelectedRole(tag)
        if role == LFG_ROLE_HEAL then
            healers[#healers + 1] = GetUnitDisplayName(tag)
        elseif role ~= LFG_ROLE_TANK then
            others[#others + 1] = GetUnitDisplayName(tag)
        end
    end
    for _, name in ipairs(others) do healers[#healers + 1] = name end
    FC.SetOrder(healers)
end

------------------------------------------------------------
-- Sharing through group chat
------------------------------------------------------------

-- Types the order into your chat box. You press Enter to send it.
local function PostOrder()
    local text = CHAT_PREFIX .. table.concat(FC.GetOrder(), " > ")
    SCENE_MANAGER:ShowBaseScene() -- close the settings menu
    zo_callLater(function() StartChatInput(text, CHAT_CHANNEL_PARTY) end, 500)
end

function FC.OnChatMessage(_, channel, _, text, _, fromName)
    if channel ~= CHAT_CHANNEL_PARTY or not FC.sv.acceptOrder then return end
    if string.sub(text, 1, #CHAT_PREFIX) ~= CHAT_PREFIX then return end
    local sender = FC.Key(fromName)
    if sender == FC.MyKey() then return end
    FC.RefreshUnits()
    local tag = FC.units[sender]
    if not tag or not IsUnitGroupLeader(tag) then return end

    local names = {}
    for name in string.gmatch(string.sub(text, #CHAT_PREFIX + 1), "[^>]+") do
        name = string.gsub(name, "^%s*(.-)%s*$", "%1")
        -- Only real account names; anything else in the message is ignored.
        if string.match(name, "^@[^|]+$") then names[#names + 1] = name end
    end
    if #names == 0 then return end
    FC.SetOrder(names)
    CHAT_ROUTER:AddSystemMessage("[Fluctuating Current] Swap order set by " .. FC.Short(fromName))
end

------------------------------------------------------------
-- The settings page
------------------------------------------------------------
local function Saved(key, layout)
    return function() return FC.sv[key] end, function(value)
        FC.sv[key] = value
        if layout then FC.ApplyLayout() end
    end
end

local function Checkbox(key, name, tooltip)
    local get, set = Saved(key)
    return { type = "checkbox", name = name, tooltip = tooltip,
        getFunc = get, setFunc = set, default = FC.defaults[key] }
end

local function Slider(key, name, tooltip, min, max, step, layout)
    local get, set = Saved(key, layout)
    return { type = "slider", name = name, tooltip = tooltip, min = min, max = max,
        step = step, getFunc = get, setFunc = set, default = FC.defaults[key] }
end

function FC.CreateSettings()
    local LAM = LibAddonMenu2
    panelControl = LAM:RegisterAddonPanel("FluctuatingCurrentSettings", {
        type = "panel",
        name = "Fluctuating Current",
        author = "Sazane",
        version = FC.version,
        registerForRefresh = true,
    })

    RebuildChoices()
    local slots = {}
    for i = 1, FC.SLOTS do
        slots[i] = {
            type = "dropdown",
            name = "Position " .. i,
            choices = labels,
            choicesValues = values,
            scrollable = true,
            getFunc = function() return FC.sv.order[i] end,
            setFunc = function(value) SetSlot(i, value) end,
            reference = "FluctuatingCurrentSlot" .. i,
        }
    end

    LAM:RegisterOptionControls("FluctuatingCurrentSettings", {
        { type = "header", name = "Swap order" },
        { type = "description", text = "The order people take the current in. Anyone dead, "
            .. "missing or overloaded is skipped." },
        { type = "button", name = "Fill from group", func = FillFromGroup, width = "half",
            tooltip = "Replaces the order with your healers, then your damage dealers.",
            disabled = function() return GetGroupSize() == 0 end },
        { type = "button", name = "Clear order", func = function() FC.SetOrder({}) end, width = "half" },
        { type = "submenu", name = "Edit the order", controls = slots },
        { type = "button", name = "Share in group chat", func = PostOrder, width = "half",
            tooltip = "Types the order into group chat. Press Enter to send it. If you're the "
                .. "group leader, everyone with this addon gets the order automatically.",
            disabled = function() return GetGroupSize() == 0 or #FC.GetOrder() == 0 end },
        Checkbox("acceptOrder", "Use the group leader's order",
            "When the group leader shares an order in group chat, it replaces yours."),

        { type = "header", name = "Calls" },
        Slider("swapAfter", "Call the swap after (seconds)",
            "How long each person holds it. On hard mode, 15 seconds kills.", 8, 14, 1),
        Checkbox("callOnAllModes", "Call swaps outside hard mode",
            "On normal and veteran one person can usually hold it the whole time."),
        Slider("warnDistance", "Overloaded: warn within (metres)",
            "Warns you when you're overloaded and too close to the holder. 0 turns it off.", 0, 15, 1),
        Checkbox("sounds", "Sounds"),

        { type = "header", name = "Display" },
        Checkbox("showPanel", "Show the panel"),
        Checkbox("showOrder", "Show the swap order in the panel"),
        Slider("panelScale", "Panel size (%)", nil, 50, 200, 5, true),
        Slider("callScale", "Call text size (%)", nil, 50, 200, 5, true),
        { type = "checkbox", name = "Unlock the panel and call text",
            tooltip = "Stays unlocked after you close this menu, so you can drag them "
                .. "around your normal screen. Turn it off to lock them again.",
            getFunc = function() return FC.moving == true end,
            setFunc = function(value) FC.moving = value FC.ApplyLayout() end },

        { type = "header", name = "Practice" },
        { type = "description", text = "Runs a pretend hard mode current so you can see and hear "
            .. "everything outside the trial. It lasts about a minute and a half." },
        { type = "button", width = "half",
            name = "Start / stop practice",
            func = function()
                if FC.practice then FC.StopPractice() else FC.StartPractice() end
            end },
    })

    -- The group may have changed since the page was last open.
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
        if panel == panelControl then FC.RefreshSettings() end
    end)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
        if panel == panelControl then FC.RefreshSettings() end
    end)
end
