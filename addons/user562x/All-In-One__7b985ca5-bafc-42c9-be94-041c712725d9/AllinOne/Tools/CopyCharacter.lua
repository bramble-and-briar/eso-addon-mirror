local ME = AllinOne
local CC = {}
ME.CopyCharacter = CC

--------------------------------------------------
-- Constants
--------------------------------------------------
local SCENE_NAME = ME.name .. "_CopyCharacter"
local WINDOW     = ME.name .. "_CopyCharacter"
local CHAT_TAG   = "Copy Character"
local FRAME_W    = 1760
local FRAME_TOP  = 40
local HEADER_H   = 120
local BODY_TOP   = 130
local BODY_H     = 800
local PAD        = 26
local WHEEL_CELL   = 580
local WHEEL_ROWS_Y = { -185, 175 }
local WHEEL_RADIUS = 120
local WHEEL_BOX    = 46
local WHEEL_ICON   = 38
local WHEEL_TEXT_W = 130
local WHEEL_TEXT_H = 76
local WHEEL_ORDER  = { 4, 3, 2, 1, 8, 7, 6, 5 }
local COLUMNS      = 3
local COLUMN_GAP   = 30
local ROW_H        = 38
local NOTE_H       = 28
local HEADER_H_ROW = 48
local SECTION_GAP  = 18

local GOOD = "7FD16B"
local BAD  = "FF3333"
local GREY = "9A9A9A"

local PANELS = {
    "SETTING_PANEL_ACCOUNT",
    "SETTING_PANEL_VIDEO",
    "SETTING_PANEL_CAMERA",
    "SETTING_PANEL_GAMEPLAY",
    "SETTING_PANEL_ACCESSIBILITY",
    "SETTING_PANEL_AUDIO",
    "SETTING_PANEL_SOCIAL",
    "SETTING_PANEL_INTERFACE",
    "SETTING_PANEL_NAMEPLATES",
    "SETTING_PANEL_COMBAT",
}

local SKIP_CONTROLS = { "OPTIONS_INVOKE_CALLBACK", "OPTIONS_SECTION_TITLE" }

local WHEELS = {
    "HOTBAR_CATEGORY_QUICKSLOT_WHEEL",
    "HOTBAR_CATEGORY_EMOTE_WHEEL",
    "HOTBAR_CATEGORY_MEMENTO_WHEEL",
    "HOTBAR_CATEGORY_ALLY_WHEEL",
    "HOTBAR_CATEGORY_TOOL_WHEEL",
}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function Global(name)
    return rawget(_G, name)
end

local function Colored(hex, text)
    return "|c" .. hex .. text .. "|r"
end

local function Say(text)
    ME:Chat(ME:ChatPrefix(CHAT_TAG) .. text)
end

local function Store()
    local sv = ME.savedVariables
    if type(sv.copyCharacter) ~= "table" then sv.copyCharacter = {} end
    return sv.copyCharacter
end

local function CharacterId()
    return tostring(GetCurrentCharacterId())
end

local function CharacterName()
    local name = GetUnitName("player") or ""
    if zo_strformat then name = zo_strformat("<<1>>", name) end
    return name
end

local function Lookup(list)
    local set = {}
    for i = 1, #list do
        local value = Global(list[i])
        if value ~= nil then set[value] = true end
    end
    return set
end

local function SafeCall(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return false end
    return true, a, b, c
end

local function Exists(data)
    local check = data.existsOnGamepad
    if check == nil then check = data.exists end
    if check == nil then return true end
    if type(check) == "function" then
        local ok, result = SafeCall(check)
        return ok and result ~= false and result ~= nil
    end
    return check ~= false
end

local function SettingName(data)
    local text = data.text
    if type(text) == "function" then
        local ok, result = SafeCall(text, data)
        text = ok and result or nil
    end
    if type(text) == "number" then text = GetString(text) end
    if type(text) ~= "string" or text == "" then return nil end
    return text
end

local function PanelName(panel)
    return GetString("SI_SETTINGSYSTEMPANEL", panel)
end

--------------------------------------------------
-- Settings
--------------------------------------------------
local function CollectSettings()
    local list = {}
    local panels = Global("GAMEPAD_SETTINGS_DATA")
    local shared = Global("ZO_SharedOptions_SettingsData")
    if type(panels) ~= "table" or type(shared) ~= "table" then return list end
    local skipControls = Lookup(SKIP_CONTROLS)
    local custom = Global("SETTING_TYPE_CUSTOM")
    local seen = {}
    for p = 1, #PANELS do
        local panel = Global(PANELS[p])
        local entries = panel ~= nil and panels[panel]
        if type(entries) == "table" then
            for _, entry in ipairs(entries) do
                local system, settingId = entry.system, entry.settingId
                local byPanel = shared[panel]
                local data = byPanel and byPanel[system] and byPanel[system][settingId]
                local key = string.format("%s:%s:%s", tostring(panel), tostring(system), tostring(settingId))
                if type(data) == "table" and not seen[key]
                    and not skipControls[data.controlType] and Exists(data) then
                    seen[key] = true
                    local name = SettingName(data)
                    if name then
                        list[#list + 1] = {
                            key      = key,
                            panel    = panel,
                            system   = system,
                            settingId = settingId,
                            data     = data,
                            name     = name,
                            isCustom = system == custom,
                        }
                    end
                end
            end
        end
    end
    return list
end

local function FakeControl(data)
    return { data = data }
end

local function ReadSetting(item)
    local data = item.data
    if type(data.channelCategories) == "table" and data.channelCategories[1] then
        if not IsChatBubbleCategoryEnabled then return nil end
        local ok, enabled = SafeCall(IsChatBubbleCategoryEnabled, data.channelCategories[1])
        if ok then return enabled and "true" or "false" end
        return nil
    end
    if data.chatChannelCategory and GetChatCategoryColor then
        local ok, r, g, b = SafeCall(GetChatCategoryColor, data.chatChannelCategory)
        if ok and r then return string.format("%.3f,%.3f,%.3f", r, g, b) end
        return nil
    end
    if data.GetSettingOverride then
        local ok, value = SafeCall(data.GetSettingOverride, FakeControl(data))
        if ok and value ~= nil then return tostring(value) end
        return nil
    end
    if item.isCustom then return nil end
    if IsSettingDeferred and IsSettingDeferred(item.system, item.settingId)
        and IsDeferredSettingLoaded and not IsDeferredSettingLoaded(item.system, item.settingId) then
        return nil
    end
    local ok, value = SafeCall(GetSetting, item.system, item.settingId)
    if ok and value ~= nil then return tostring(value) end
    return nil
end

local function Blocked(name)
    return IsPrivateFunction ~= nil and IsPrivateFunction(name) == true
end

local function WriteSetting(item, value)
    local data = item.data
    if type(data.channelCategories) == "table" and data.channelCategories[1] then
        if Blocked("SetChatBubbleCategoryEnabled") then return false, true end
        local ok = true
        for _, category in ipairs(data.channelCategories) do
            ok = ME:CallGame("SetChatBubbleCategoryEnabled", category, value == "true") and ok
        end
        return ok
    end
    if data.chatChannelCategory then
        local r, g, b = value:match("^([^,]+),([^,]+),([^,]+)$")
        r, g, b = tonumber(r), tonumber(g), tonumber(b)
        if not r then return false end
        if Blocked("SetChatCategoryColor") then return false, true end
        return ME:CallGame("SetChatCategoryColor", data.chatChannelCategory, r, g, b)
    end
    if data.GetSettingOverride then
        if data.scrollListChangedCallback ~= ZO_OptionsPanel_Social_OnGamepadChatTextSizeScrollListChanged then return false end
        local size = tonumber(value)
        if not size then return false end
        if Blocked("SetGamepadChatFontSize") then return false, true end
        local ok = ME:CallGame("SetGamepadChatFontSize", size)
        if ok and GAMEPAD_CHAT_SYSTEM and GAMEPAD_CHAT_SYSTEM.SetFontSize then pcall(GAMEPAD_CHAT_SYSTEM.SetFontSize, GAMEPAD_CHAT_SYSTEM, size) end
        return ok
    end
    if item.isCustom then return false end
    if Blocked("SetSetting") then return false, true end
    local ok = ME:CallGame("SetSetting", item.system, item.settingId, value)
    if data.controlType == Global("OPTIONS_CHECKBOX") and (value == "1" or value == "0") then
        local readOk, now = SafeCall(GetSetting, item.system, item.settingId)
        if readOk and tostring(now) ~= value then
            ok = ME:CallGame("SetSetting", item.system, item.settingId, value == "1" and "true" or "false")
        end
    end
    return ok
end

local function SameValue(a, b)
    if a == b then return true end
    local ar, ag, ab = tostring(a or ""):match("^([^,]+),([^,]+),([^,]+)$")
    local br, bg, bb = tostring(b or ""):match("^([^,]+),([^,]+),([^,]+)$")
    if ar and br then
        return math.abs(tonumber(ar) - tonumber(br)) < 0.01
            and math.abs(tonumber(ag) - tonumber(bg)) < 0.01
            and math.abs(tonumber(ab) - tonumber(bb)) < 0.01
    end
    local na, nb = tonumber(a), tonumber(b)
    if na and nb then return math.abs(na - nb) < 0.001 end
    return false
end

--------------------------------------------------
-- Wheels
--------------------------------------------------
local function WheelSize()
    return Global("ACTION_BAR_UTILITY_BAR_SIZE") or 8
end

local function ReadSlot(slot, category)
    local ok, slotType = SafeCall(GetSlotType, slot, category)
    if not ok then return nil end
    local idOk, id = SafeCall(GetSlotBoundId, slot, category)
    local iconOk, icon = SafeCall(GetSlotTexture, slot, category)
    local saved = { t = slotType, id = idOk and id or 0, icon = iconOk and icon or nil }
    if slotType == Global("ACTION_TYPE_ITEM") then
        local linkOk, link = SafeCall(GetSlotItemLink, slot, category)
        saved.link = linkOk and link or ""
    end
    return saved
end

local function LinkItemId(link)
    if type(link) ~= "string" or link == "" then return 0 end
    local ok, id = SafeCall(GetItemLinkItemId, link)
    return ok and id or 0
end

local function FindInBag(link)
    local itemId = LinkItemId(link)
    if itemId == 0 then return nil end
    local bag = Global("BAG_BACKPACK")
    local okSize, size = SafeCall(GetBagSize, bag)
    if not okSize or not size then return nil end
    local fallback
    for slot = 0, size - 1 do
        local okLink, other = SafeCall(GetItemLink, bag, slot)
        if okLink and other ~= "" and LinkItemId(other) == itemId then
            if other == link then return bag, slot end
            fallback = fallback or slot
        end
    end
    if fallback then return bag, fallback end
    return nil
end

local function SlotLabel(slot, category, saved)
    local nothing = Global("ACTION_TYPE_NOTHING")
    if saved and saved.t ~= nothing then
        if saved.t == Global("ACTION_TYPE_EMOTE") and GetEmoteInfo and GetEmoteIndex then
            local ok, displayName = pcall(function() return select(4, GetEmoteInfo(GetEmoteIndex(saved.id))) end)
            if ok and type(displayName) == "string" and displayName ~= "" then return zo_strformat("<<1>>", displayName) end
        end
        if saved.t == Global("ACTION_TYPE_QUICK_CHAT") and QUICK_CHAT_MANAGER then
            local ok, name = pcall(function() return QUICK_CHAT_MANAGER:GetFormattedQuickChatName(saved.id) end)
            if ok and type(name) == "string" and name ~= "" then return name end
        end
        if saved.t == Global("ACTION_TYPE_ITEM") and saved.link and saved.link ~= "" then
            local ok, name = SafeCall(GetItemLinkName, saved.link)
            if ok and name and name ~= "" then return zo_strformat("<<1>>", name) end
        end
        if saved.t == Global("ACTION_TYPE_COLLECTIBLE") and GetCollectibleName then
            local ok, name = SafeCall(GetCollectibleName, saved.id)
            if ok and name and name ~= "" then return zo_strformat("<<1>>", name) end
        end
        local ok, name = SafeCall(GetSlotName, slot, category)
        if ok and name and name ~= "" then return zo_strformat("<<1>>", name) end
        return "Slot " .. slot
    end
    return "Slot " .. slot .. " (empty)"
end

local function SameSlot(a, b)
    if not (a and b) then return false end
    local nothing = Global("ACTION_TYPE_NOTHING")
    if a.t == nothing and b.t == nothing then return true end
    if a.t ~= b.t then return false end
    if a.t == Global("ACTION_TYPE_ITEM") then return LinkItemId(a.link) ~= 0 and LinkItemId(a.link) == LinkItemId(b.link) end
    return a.id == b.id
end

local function WriteSlot(slot, category, saved)
    if saved.t == Global("ACTION_TYPE_NOTHING") then
        if Blocked("ClearSlot") then return false, true end
        return ME:CallGame("ClearSlot", slot, category)
    end
    if saved.t == Global("ACTION_TYPE_ITEM") then
        if Blocked("SelectSlotItem") then return false, true end
        local bag, bagSlot = FindInBag(saved.link)
        if not bag then return false, false, true end
        return ME:CallGame("SelectSlotItem", bag, bagSlot, slot, category)
    end
    if Blocked("SelectSlotSimpleAction") then return false, true end
    return ME:CallGame("SelectSlotSimpleAction", saved.t, saved.id, slot, category)
end

--------------------------------------------------
-- Save
--------------------------------------------------
function CC:Save()
    local snapshot = { name = CharacterName(), saved = GetTimeStamp(), settings = {}, unreadable = {}, wheels = {} }
    local settingsCount, slotCount = 0, 0
    for _, item in ipairs(CollectSettings()) do
        local value = ReadSetting(item)
        if value ~= nil then
            snapshot.settings[item.key] = value
            settingsCount = settingsCount + 1
        else
            snapshot.unreadable[item.key] = true
        end
    end
    for w = 1, #WHEELS do
        local category = Global(WHEELS[w])
        if category ~= nil then
            local slots = {}
            for slot = 1, WheelSize() do
                local saved = ReadSlot(slot, category)
                if saved then
                    slots[slot] = saved
                    slotCount = slotCount + 1
                end
            end
            snapshot.wheels[tostring(category)] = slots
        end
    end
    Store()[CharacterId()] = snapshot
    Say(string.format("Saved %s: %d settings and %d wheel slots.", snapshot.name, settingsCount, slotCount))
end

--------------------------------------------------
-- Copy
--------------------------------------------------
local function Run(snapshot, apply)
    local report = { sections = {}, wheels = {}, good = 0, bad = 0, same = 0 }
    local byPanel = {}
    for _, item in ipairs(CollectSettings()) do
        local wanted = snapshot.settings and snapshot.settings[item.key]
        local unreadable = snapshot.unreadable and snapshot.unreadable[item.key]
        if wanted ~= nil or unreadable then
            local section = byPanel[item.panel]
            if not section then
                section = { title = PanelName(item.panel), lines = {} }
                byPanel[item.panel] = section
                report.sections[#report.sections + 1] = section
            end
            local before = ReadSetting(item)
            local state
            if wanted == nil then
                state = "bad"
            elseif SameValue(before, wanted) then
                state = "same"
            elseif apply then
                local _, blocked = WriteSetting(item, wanted)
                local after = ReadSetting(item)
                state = SameValue(after, wanted) and "good" or "bad"
                if state == "bad" and blocked then item.blocked = true end
                before = after
            else
                state = "bad"
            end
            section.lines[#section.lines + 1] = { name = item.name, state = state, wanted = wanted, now = before, unreadable = wanted == nil, blocked = item.blocked }
        end
    end
    if apply then ME:CallGame("ApplySettings") end
    for w = 1, #WHEELS do
        local category = Global(WHEELS[w])
        local slots = category ~= nil and snapshot.wheels and snapshot.wheels[tostring(category)]
        if type(slots) == "table" then
            local wheel = { title = GetString("SI_HOTBARCATEGORY", category), slots = {} }
            report.wheels[#report.wheels + 1] = wheel
            for slot = 1, WheelSize() do
                local saved = slots[slot]
                if saved then
                    local current = ReadSlot(slot, category)
                    local state
                    local blocked, missing
                    if SameSlot(current, saved) then
                        state = "same"
                    elseif apply then
                        local _
                        _, blocked, missing = WriteSlot(slot, category, saved)
                        current = ReadSlot(slot, category)
                        state = SameSlot(current, saved) and "good" or "bad"
                    else
                        state = "bad"
                    end
                    local view = {
                        state   = state,
                        name    = SlotLabel(slot, category, saved),
                        icon    = saved.icon or (current and current.icon),
                        blocked = state == "bad" and blocked == true,
                        missing = state == "bad" and missing == true,
                        empty   = saved.t == Global("ACTION_TYPE_NOTHING"),
                    }
                    if state == "bad" and current then
                        view.now = current.t == Global("ACTION_TYPE_NOTHING") and "Empty" or SlotLabel(slot, category, current)
                        if view.now == view.name then
                            view.ids = string.format("saved %s:%s, now %s:%s", tostring(saved.t), tostring(saved.id), tostring(current.t), tostring(current.id))
                        end
                    end
                    wheel.slots[slot] = view
                    report[state] = report[state] + 1
                end
            end
        end
    end
    for _, section in ipairs(report.sections) do
        for _, line in ipairs(section.lines) do
            report[line.state] = report[line.state] + 1
        end
    end
    return report
end

function CC:Copy(id)
    local snapshot = Store()[id]
    if type(snapshot) ~= "table" then return end
    local report = Run(snapshot, true)
    report.mode = "copy"
    report.from = snapshot.name
    self:ShowReport(report)
end

function CC:Check(id)
    local snapshot = Store()[id]
    if type(snapshot) ~= "table" then return end
    local report = Run(snapshot, false)
    report.mode = "check"
    report.from = snapshot.name
    self:ShowReport(report)
end

function CC:Delete(id)
    local store = Store()
    local snapshot = store[id]
    store[id] = nil
    if self.selected == id then self.selected = nil end
    if type(snapshot) == "table" then Say("Deleted the saved copy of " .. tostring(snapshot.name) .. ".") end
end

--------------------------------------------------
-- Window
--------------------------------------------------
local function Font(size)
    local sv = ME.savedVariables
    local face = sv and sv.settingsFont or "EsoUI/Common/Fonts/FTN57.otf"
    return string.format("%s|%d|soft-shadow-thick", face, size)
end

local function NewBox(name, parent)
    local box = ME:CreateRoundBox(name, parent, 1)
    local opacity = (ME.savedVariables and ME.savedVariables.settingsOpacity or 100) / 100
    box:SetFillColor(0, 0, 0, 0.85 * opacity)
    box:SetCorner(18)
    return box
end

local function NewLabel(name, parent, size)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(Font(size))
    label:SetDrawLevel(5)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function StateRGB(state)
    local hex = state == "good" and GOOD or state == "bad" and BAD or GREY
    return ZO_ColorDef:New(hex):UnpackRGB()
end

local function CreateList(parent)
    if not (ZO_ScrollTooltip_Gamepad and ZO_TOOLTIP_STYLES) then return nil end
    local ok, control = pcall(function()
        return WINDOW_MANAGER:CreateControlFromVirtual(WINDOW .. "List", parent, "ZO_ScrollTooltip_Gamepad")
    end)
    if not (ok and control) then return nil end
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, PAD, PAD)
    control:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -PAD - 30, -PAD)
    local style = {}
    local base = ZO_TOOLTIP_STYLES.tooltip
    if type(base) == "table" then
        for k, v in pairs(base) do style[k] = v end
    end
    style.width = FRAME_W - PAD * 2 - 30
    local styles = setmetatable({ allinoneCopyCharacter = style }, { __index = ZO_TOOLTIP_STYLES })
    local initOk = pcall(function() ZO_ScrollTooltip_Gamepad:Initialize(control, styles, "allinoneCopyCharacter") end)
    if not initOk then
        control:SetHidden(true)
        return nil
    end
    control.useFadeGradient = false
    local indicator = control.scrollIndicator or control:GetNamedChild("ScrollIndicator")
    if indicator then
        indicator:ClearAnchors()
        indicator:SetAnchor(CENTER, parent, RIGHT, -PAD - 4, 0)
    end
    return control
end

local function CreateWheel(index, parent)
    local name = WINDOW .. "Wheel" .. index
    local wheel = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    wheel:SetDimensions(WHEEL_CELL, WHEEL_CELL)
    local x, y
    if index <= 3 then
        x, y = (index - 2) * WHEEL_CELL, WHEEL_ROWS_Y[1]
    else
        x, y = (index - 4.5) * WHEEL_CELL, WHEEL_ROWS_Y[2]
    end
    wheel:SetAnchor(CENTER, parent, CENTER, x, y)
    local title = NewLabel(name .. "Title", wheel, 26)
    title:SetAnchor(CENTER, wheel, CENTER, 0, 0)
    local view = { control = wheel, title = title, slots = {} }
    for position, slot in ipairs(WHEEL_ORDER) do
        local slotName = name .. "Slot" .. slot
        local box = ME:CreateRoundBox(slotName .. "Box", wheel, 3)
        box:SetCorner(8)
        box.control:SetDimensions(WHEEL_BOX, WHEEL_BOX)
        local angle = math.rad(-90 + (position - 1) * 45)
        box.control:SetAnchor(CENTER, wheel, CENTER, math.cos(angle) * WHEEL_RADIUS, math.sin(angle) * WHEEL_RADIUS)
        local icon = WINDOW_MANAGER:CreateControl(slotName .. "Icon", wheel, CT_TEXTURE)
        icon:SetDimensions(WHEEL_ICON, WHEEL_ICON)
        icon:SetDrawLevel(5)
        icon:SetAnchor(CENTER, box.control, CENTER, 0, 0)
        local label = NewLabel(slotName .. "Name", wheel, 17)
        label:SetDimensions(WHEEL_TEXT_W, WHEEL_TEXT_H)
        label:SetVerticalAlignment(TEXT_ALIGN_TOP)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(4)
        label:SetAnchor(TOP, box.control, BOTTOM, 0, 4)
        view.slots[slot] = { box = box, icon = icon, name = label }
    end
    return view
end

function CC:SetView(view)
    self.view = view
    local showWheels = view == "wheels"
    if self.list then self.list:SetHidden(showWheels) end
    if self.wheelArea then self.wheelArea:SetHidden(not showWheels) end
    if self.keybinds and KEYBIND_STRIP then KEYBIND_STRIP:UpdateKeybindButtonGroup(self.keybinds) end
end

function CC:CreateWindow()
    if self.root then return end
    local root = WINDOW_MANAGER:CreateTopLevelWindow(WINDOW)
    root:SetAnchorFill(GuiRoot)
    root:SetDrawTier(DT_HIGH)
    root:SetHidden(true)
    self.root = root

    local frame = WINDOW_MANAGER:CreateControl(WINDOW .. "Frame", root, CT_CONTROL)
    frame:SetDimensions(FRAME_W, BODY_TOP + BODY_H)
    frame:SetAnchor(TOP, root, TOP, 0, FRAME_TOP)

    local header = NewBox(WINDOW .. "Header", frame)
    header.control:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, 0)
    header.control:SetDimensions(FRAME_W, HEADER_H)

    self.title = NewLabel(WINDOW .. "Title", frame, 38)
    self.title:SetAnchor(TOP, frame, TOP, 0, 8)
    self.subtitle = NewLabel(WINDOW .. "Subtitle", frame, 24)
    self.subtitle:SetAnchor(TOP, self.title, BOTTOM, 0, 2)
    self.counts = NewLabel(WINDOW .. "Counts", frame, 24)
    self.counts:SetAnchor(TOP, self.subtitle, BOTTOM, 0, 2)

    local body = NewBox(WINDOW .. "Body", frame)
    body.control:SetAnchor(TOPLEFT, frame, TOPLEFT, 0, BODY_TOP)
    body.control:SetDimensions(FRAME_W, BODY_H)
    self.list = CreateList(body.control)
    if self.list and self.list.scrollChild then
        local columns = WINDOW_MANAGER:CreateControl(WINDOW .. "Columns", self.list.scrollChild, CT_CONTROL)
        columns:SetAnchor(TOPLEFT, self.list.scrollChild, TOPLEFT, 0, 0)
        self.columns = columns
        self.columnsWidth = FRAME_W - PAD * 2 - 40
    end

    local area = WINDOW_MANAGER:CreateControl(WINDOW .. "Wheels", body.control, CT_CONTROL)
    area:SetAnchorFill(body.control)
    area:SetHidden(true)
    self.wheelArea = area
    self.wheelViews = {}
    for i = 1, #WHEELS do self.wheelViews[i] = CreateWheel(i, area) end

    local fragment = ZO_SimpleSceneFragment:New(root)
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(fragment)
    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name     = function() return self.view == "wheels" and "Options" or "Wheels" end,
            keybind  = "UI_SHORTCUT_TERTIARY",
            visible  = function() return self.report ~= nil and #self.report.wheels > 0 end,
            callback = function() self:SetView(self.view == "wheels" and "options" or "wheels") end,
        },
        {
            name     = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind  = "UI_SHORTCUT_NEGATIVE",
            callback = function() SCENE_MANAGER:HideCurrentScene() end,
        },
    }
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
            self:SetView("options")
        elseif newState == SCENE_SHOWN then
            if self.list then
                self.list:ResetToTop()
                zo_callLater(function() if self.list then self.list:ResetToTop() end end, 1)
            end
        elseif newState == SCENE_HIDDEN then
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
        end
    end)
    self.scene = scene
end

local function LineRows(line, mode, rows)
    local state = line.state
    if mode == "check" and state == "same" then state = "good" end
    local hex = state == "good" and GOOD or state == "bad" and BAD or GREY
    rows[#rows + 1] = { kind = "line", text = Colored(hex, line.name) }
    if line.state ~= "bad" then return end
    local note
    if line.unreadable then
        note = "Add-ons can't read this one"
    elseif line.blocked then
        note = "The game doesn't let add-ons change this"
    elseif line.wanted ~= nil then
        note = "Saved " .. tostring(line.wanted) .. ", now " .. tostring(line.now)
    end
    if note then rows[#rows + 1] = { kind = "note", text = Colored(GREY, note) } end
end

local function RowHeight(row)
    if row.kind == "header" then return HEADER_H_ROW end
    if row.kind == "gap" then return SECTION_GAP end
    if row.kind == "note" then return NOTE_H end
    return ROW_H
end

function CC:RowLabel(index)
    self.rowLabels = self.rowLabels or {}
    local label = self.rowLabels[index]
    if not label then
        label = WINDOW_MANAGER:CreateControl(WINDOW .. "Row" .. index, self.columns, CT_LABEL)
        label:SetDrawLevel(5)
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        label:SetMaxLineCount(1)
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        self.rowLabels[index] = label
    end
    return label
end

function CC:FillColumns(report)
    if not self.columns then return end
    local rows = {}
    for _, section in ipairs(report.sections) do
        if #rows > 0 then rows[#rows + 1] = { kind = "gap" } end
        rows[#rows + 1] = { kind = "header", text = zo_strupper(section.title), title = section.title }
        if #section.lines == 0 then
            rows[#rows + 1] = { kind = "line", text = Colored(GREY, "Nothing saved here.") }
        end
        for _, line in ipairs(section.lines) do LineRows(line, report.mode, rows) end
    end
    local total = 0
    for _, row in ipairs(rows) do total = total + RowHeight(row) end
    local target = total / COLUMNS
    local width = self.columnsWidth
    local colW = (width - COLUMN_GAP * (COLUMNS - 1)) / COLUMNS
    local column, y, tallest, used = 1, 0, 0, 0
    local current = nil
    local placed = {}
    for _, row in ipairs(rows) do
        local h = RowHeight(row)
        if row.kind == "header" then current = row.title end
        local need = row.kind == "header" and h + ROW_H or h
        if column < COLUMNS and y > 0 and y + need > target and row.kind ~= "note" then
            tallest = zo_max(tallest, y)
            column = column + 1
            y = 0
            if row.kind == "gap" then
                h = 0
            elseif row.kind ~= "header" and current then
                placed[#placed + 1] = { kind = "header", text = zo_strupper(current) .. Colored(GREY, "  (continued)"), x = (column - 1) * (colW + COLUMN_GAP), y = y }
                y = y + HEADER_H_ROW
            end
        end
        if h > 0 then
            placed[#placed + 1] = { kind = row.kind, text = row.text, x = (column - 1) * (colW + COLUMN_GAP), y = y }
            y = y + h
        end
    end
    tallest = zo_max(tallest, y)
    for _, row in ipairs(placed) do
        if row.kind ~= "gap" then
            used = used + 1
            local label = self:RowLabel(used)
            local size = row.kind == "header" and 30 or row.kind == "note" and 22 or 28
            label:SetFont(Font(size))
            label:SetText(row.text)
            label:SetColor(1, 1, 1, 1)
            label:SetDimensions(colW, RowHeight(row))
            label:ClearAnchors()
            label:SetAnchor(TOPLEFT, self.columns, TOPLEFT, row.x + (row.kind == "note" and 16 or 0), row.y)
            label:SetHidden(false)
        end
    end
    for i = used + 1, #(self.rowLabels or {}) do self.rowLabels[i]:SetHidden(true) end
    self.columns:SetDimensions(width, zo_max(tallest, 1))
end

local function SlotText(view, mode)
    local state = view.state
    if mode == "check" and state == "same" then state = "good" end
    local hex = state == "good" and GOOD or state == "bad" and BAD or GREY
    local text = Colored(hex, view.empty and "Empty" or view.name)
    if view.state == "bad" then
        if view.now then text = text .. "\n" .. Colored(GREY, "Now: " .. view.now) end
        if view.ids then text = text .. "\n" .. Colored(GREY, view.ids) end
        if view.blocked then text = text .. "\n" .. Colored(GREY, "Game blocks this") end
        if view.missing then text = text .. "\n" .. Colored(GREY, "Not in your bag") end
    end
    return text, state
end

function CC:FillWheels(report)
    for i, view in ipairs(self.wheelViews or {}) do
        local wheel = report.wheels[i]
        view.control:SetHidden(wheel == nil)
        if wheel then
            view.title:SetText(wheel.title)
            for slot, parts in pairs(view.slots) do
                local data = wheel.slots[slot]
                if data then
                    local text, state = SlotText(data, report.mode)
                    local r, g, b = StateRGB(state)
                    parts.name:SetText(text)
                    parts.name:SetHidden(false)
                    parts.box:SetFillColor(0.12, 0.12, 0.12, 1)
                    parts.box:SetEdgeColor(r, g, b, 1)
                    local icon = not data.empty and data.icon or ""
                    parts.icon:SetTexture(icon)
                    parts.icon:SetHidden(icon == "")
                else
                    parts.name:SetHidden(true)
                    parts.icon:SetHidden(true)
                    parts.box:SetFillColor(0.12, 0.12, 0.12, 0.45)
                    parts.box:SetEdgeColor(0.55, 0.55, 0.55, 0.35)
                end
            end
        end
    end
end

function CC:ShowReport(report)
    self:CreateWindow()
    self.report = report
    if self.title then self.title:SetText(report.mode == "copy" and "Copy Character" or "Check Again") end
    if self.subtitle then
        self.subtitle:SetText(Colored(GREY, "From " .. tostring(report.from) .. " to " .. CharacterName()))
    end
    local counts
    if report.mode == "copy" then
        counts = Colored(GOOD, report.good .. " copied") .. "     " .. Colored(BAD, report.bad .. " couldn't copy")
            .. "     " .. Colored(GREY, report.same .. " already the same")
    else
        counts = Colored(GOOD, (report.same + report.good) .. " match") .. "     " .. Colored(BAD, report.bad .. " different")
    end
    if self.counts then self.counts:SetText(counts) end

    if self.list and self.list.tooltip then self.list:ClearLines(true) end
    self:FillColumns(report)
    self:FillWheels(report)
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function SavedChoices()
    local choices = {}
    local here = CharacterId()
    for id, snapshot in pairs(Store()) do
        if id ~= here and type(snapshot) == "table" then
            choices[#choices + 1] = { name = tostring(snapshot.name), value = id }
        end
    end
    table.sort(choices, function(a, b) return a.name < b.name end)
    return choices
end

local function Selected()
    local id = CC.selected
    if id and type(Store()[id]) == "table" and id ~= CharacterId() then return id end
    local choices = SavedChoices()
    if choices[1] then
        CC.selected = choices[1].value
        return CC.selected
    end
    return nil
end

local function SelectedName()
    local id = Selected()
    local snapshot = id and Store()[id]
    return snapshot and tostring(snapshot.name) or ""
end

local function NoneSaved()
    return Selected() == nil
end

function CC:Page()
    local saves = ME:Bullets({
        "Every Options menu: Account, Video, Camera, Gameplay, Accessibility, Audio, Social, Interface, Nameplates and Combat",
        "All 5 wheels: Quickslot, Emote, Memento, Ally and Tools",
    })
    return {
        type    = "submenu",
        name    = "Copy Character (Test)",
        tooltip = "Copies your game Options and wheels from one character to another.\n\n"
            .. "This is a test to see which ones add-ons are allowed to copy.\n\n"
            .. ME:TipName("Save This Character") .. " on the character you want to copy, then "
            .. ME:TipName("Copy Now") .. " on another character.",
        options = {
            {
                type       = "button",
                name       = "Save This Character",
                buttonText = "Save",
                tooltip    = "Saves this character's game Options and wheels so you can copy them to another character.\n\nSaves:\n"
                    .. saves .. "\n\nSaving again replaces the saved copy.",
                func       = function() CC:Save() end,
            },
            {
                type     = "dropdown",
                name     = "Copy From",
                tooltip  = "The saved character to copy from.\n\nOnly characters you used "
                    .. ME:TipName("Save This Character") .. " on show here.",
                choices  = function()
                    local choices = SavedChoices()
                    if #choices == 0 then return { { name = "None saved", value = "" } } end
                    return choices
                end,
                disabled = NoneSaved,
                getFunc  = function() return Selected() or "" end,
                setFunc  = function(val) if val ~= "" then CC.selected = val end end,
            },
            {
                type       = "button",
                name       = "Copy Now",
                buttonText = "Copy",
                disabled   = NoneSaved,
                confirm    = function() return "Copy " .. SelectedName() .. "'s Options and wheels to this character? Your current ones will be replaced." end,
                tooltip    = "Copies the saved character's Options and wheels to this character, then shows what happened:\n"
                    .. ME:Bullets({
                        Colored(GOOD, "Green") .. ": copied",
                        Colored(BAD, "Red") .. ": couldn't copy",
                        Colored(GREY, "Grey") .. ": already the same",
                    }) .. "\n\nScroll the list with the right stick.\n\n" .. ME:TipWarn("Anything that copies is changed for real on this character."),
                func       = function() local id = Selected() if id then CC:Copy(id) end end,
            },
            {
                type       = "button",
                name       = "Check Again",
                buttonText = "Check",
                disabled   = NoneSaved,
                tooltip    = "Compares this character to the saved character without changing anything:\n"
                    .. ME:Bullets({
                        Colored(GOOD, "Green") .. ": matches",
                        Colored(BAD, "Red") .. ": different",
                    }) .. "\n\nUse it after you log out and back in to see what stuck.",
                func       = function() local id = Selected() if id then CC:Check(id) end end,
            },
            {
                type       = "button",
                name       = "Delete Saved Character",
                buttonText = "Delete",
                disabled   = NoneSaved,
                confirm    = function() return "Delete the saved copy of " .. SelectedName() .. "? This can't be undone." end,
                tooltip    = "Deletes the saved copy of the character picked in " .. ME:TipName("Copy From")
                    .. ".\n\nThe character itself isn't changed.\n\n" .. ME:TipWarn("This can't be undone."),
                func       = function() local id = Selected() if id then CC:Delete(id) end end,
            },
        },
    }
end
