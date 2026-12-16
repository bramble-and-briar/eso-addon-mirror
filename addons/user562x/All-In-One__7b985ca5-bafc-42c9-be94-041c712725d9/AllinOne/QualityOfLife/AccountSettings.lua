local ME = AllinOne
local AS = {}
ME.AccountSettings = AS

--------------------------------------------------
-- Constants
--------------------------------------------------
local SCENE_NAME    = ME.name .. "_AccountSettings"
local WINDOW        = ME.name .. "_AccountSettings"
local CHAT_TAG      = "Account Settings"
local OPTIONS_SCENE = "gamepad_options_panel"
local SYNC_DELAY_MS = 2000
local SAVE_DELAY_MS = 200
local FRAME_W       = 1760
local FRAME_TOP     = 40
local HEADER_H      = 120
local BODY_TOP      = 130
local BODY_H        = 800
local PAD           = 26
local COLUMNS       = 3
local COLUMN_GAP    = 30
local ROW_H         = 38
local NOTE_H        = 28
local HEADER_H_ROW  = 48
local SECTION_GAP   = 18

local GOOD = "7FD16B"
local BAD  = "FF3333"
local GREY = "9A9A9A"

local PANELS = {
    { name = "SETTING_PANEL_VIDEO",         value = "video",         sync = true },
    { name = "SETTING_PANEL_AUDIO",         value = "audio",         sync = true },
    { name = "SETTING_PANEL_GAMEPLAY",      value = "gameplay",      sync = true },
    { name = "SETTING_PANEL_CAMERA",        value = "camera",        sync = true },
    { name = "SETTING_PANEL_INTERFACE",     value = "interface",     sync = true },
    { name = "SETTING_PANEL_NAMEPLATES",    value = "nameplates",    sync = true },
    { name = "SETTING_PANEL_SOCIAL",        value = "social",        sync = true },
    { name = "SETTING_PANEL_COMBAT",        value = "combat",        sync = true },
    { name = "SETTING_PANEL_ACCESSIBILITY", value = "accessibility", sync = false },
}

local ACCOUNT_WIDE = {
    "SETTING_TYPE_GRAPHICS",
    "SETTING_TYPE_GAMEPAD",
    "SETTING_TYPE_ACCESSIBILITY",
    "SETTING_TYPE_AUDIO",
    "SETTING_TYPE_ACCOUNT",
}

local NEVER_COPY = {
    { "SETTING_TYPE_UI",      "UI_SETTING_TEXT_LANGUAGE" },
    { "SETTING_TYPE_GAMEPAD", "GAMEPAD_SETTING_INPUT_PREFERRED_MODE" },
}

local SKIP_CONTROLS = { "OPTIONS_INVOKE_CALLBACK", "OPTIONS_SECTION_TITLE" }

--------------------------------------------------
-- Settings
--------------------------------------------------
AS.defaults = {
    asEnabled  = false,
    asAutoSave = true,
}
AS.menuKeys = {}
AS.menuChoices = {}

local function MenuKey(value)
    return "asMenu" .. value:sub(1, 1):upper() .. value:sub(2)
end

for i = 1, #PANELS do
    local panel = PANELS[i]
    if panel.sync then
        local key = MenuKey(panel.value)
        AS.menuKeys[panel.value] = key
        AS.defaults[key] = true
    end
end

local scope = ME:NewScope("accountSettingsCharSettings")
scope:AddDefaults(AS.defaults, "accountSettings")

local function SV()
    return scope:Settings()
end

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

local function Data()
    local sv = ME.savedVariables
    if type(sv.accountSettingsData) ~= "table" then sv.accountSettingsData = {} end
    return sv.accountSettingsData
end

local function CharacterName()
    local name = GetUnitName("player") or ""
    if zo_strformat then name = zo_strformat("<<1>>", name) end
    return name
end

local function DateText(stamp)
    if type(stamp) ~= "number" or not GetDateStringFromTimestamp then return nil end
    local ok, text = pcall(GetDateStringFromTimestamp, stamp)
    if ok and type(text) == "string" and text ~= "" then return text end
    return nil
end

local function SavedLine(saved)
    if type(saved) ~= "table" then return nil end
    local text = tostring(saved.from or "")
    local date = DateText(saved.saved)
    if date then text = text .. ", " .. date end
    return text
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

local function Blocked(name)
    return IsPrivateFunction ~= nil and IsPrivateFunction(name) == true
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

local function IsNeverCopied(system, settingId)
    for i = 1, #NEVER_COPY do
        local s, id = Global(NEVER_COPY[i][1]), Global(NEVER_COPY[i][2])
        if s ~= nil and id ~= nil and system == s and settingId == id then return true end
    end
    return false
end

local function Kind(data, system)
    if type(data.channelCategories) == "table" and data.channelCategories[1] then return "bubble" end
    if data.chatChannelCategory then return "color" end
    if data.GetSettingOverride then
        if data.scrollListChangedCallback ~= nil
            and data.scrollListChangedCallback == Global("ZO_OptionsPanel_Social_OnGamepadChatTextSizeScrollListChanged") then
            return "chatSize"
        end
        return nil
    end
    if system == Global("SETTING_TYPE_CUSTOM") then return nil end
    return "setting"
end

--------------------------------------------------
-- Options List
--------------------------------------------------
local cachedList = nil

local function CollectSettings()
    if cachedList then return cachedList end
    local list = {}
    local panels = Global("GAMEPAD_SETTINGS_DATA")
    local shared = Global("ZO_SharedOptions_SettingsData")
    if type(panels) ~= "table" or type(shared) ~= "table" then return list end
    local skipControls = Lookup(SKIP_CONTROLS)
    local accountWide = Lookup(ACCOUNT_WIDE)
    local seen = {}
    for p = 1, #PANELS do
        local info = PANELS[p]
        local panel = Global(info.name)
        local entries = panel ~= nil and panels[panel]
        if type(entries) == "table" then
            for _, entry in ipairs(entries) do
                local system, settingId = entry.system, entry.settingId
                local byPanel = shared[panel]
                local data = byPanel and byPanel[system] and byPanel[system][settingId]
                local key = string.format("%s:%s:%s", tostring(panel), tostring(system), tostring(settingId))
                if type(data) == "table" and not seen[key]
                    and not skipControls[data.controlType] and Exists(data)
                    and not IsNeverCopied(system, settingId) then
                    seen[key] = true
                    local kind = Kind(data, system)
                    local name = SettingName(data)
                    if kind and name then
                        list[#list + 1] = {
                            key       = key,
                            panel     = panel,
                            menu      = info.value,
                            system    = system,
                            settingId = settingId,
                            data      = data,
                            name      = name,
                            kind      = kind,
                            perCharacter = info.sync and (kind ~= "setting" or not accountWide[system]),
                        }
                    end
                end
            end
        end
    end
    cachedList = list
    return list
end

local function ReadSetting(item)
    local data = item.data
    if item.kind == "bubble" then
        if not IsChatBubbleCategoryEnabled then return nil end
        local ok, enabled = SafeCall(IsChatBubbleCategoryEnabled, data.channelCategories[1])
        if ok then return enabled and "true" or "false" end
        return nil
    end
    if item.kind == "color" then
        if not GetChatCategoryColor then return nil end
        local ok, r, g, b = SafeCall(GetChatCategoryColor, data.chatChannelCategory)
        if ok and r then return string.format("%.3f,%.3f,%.3f", r, g, b) end
        return nil
    end
    if item.kind == "chatSize" then
        local ok, value = SafeCall(data.GetSettingOverride, { data = data })
        if ok and value ~= nil then return tostring(value) end
        return nil
    end
    if IsSettingDeferred and IsSettingDeferred(item.system, item.settingId)
        and IsDeferredSettingLoaded and not IsDeferredSettingLoaded(item.system, item.settingId) then
        return nil
    end
    local ok, value = SafeCall(GetSetting, item.system, item.settingId)
    if ok and value ~= nil then return tostring(value) end
    return nil
end

local function WriteSetting(item, value)
    local data = item.data
    if item.kind == "bubble" then
        if Blocked("SetChatBubbleCategoryEnabled") then return false, true end
        local ok = true
        for _, category in ipairs(data.channelCategories) do
            ok = ME:CallGame("SetChatBubbleCategoryEnabled", category, value == "true") and ok
        end
        return ok
    end
    if item.kind == "color" then
        local r, g, b = value:match("^([^,]+),([^,]+),([^,]+)$")
        r, g, b = tonumber(r), tonumber(g), tonumber(b)
        if not r then return false end
        if Blocked("SetChatCategoryColor") then return false, true end
        return ME:CallGame("SetChatCategoryColor", data.chatChannelCategory, r, g, b)
    end
    if item.kind == "chatSize" then
        local size = tonumber(value)
        if not size then return false end
        if Blocked("SetGamepadChatFontSize") then return false, true end
        local ok = ME:CallGame("SetGamepadChatFontSize", size)
        if ok and GAMEPAD_CHAT_SYSTEM and GAMEPAD_CHAT_SYSTEM.SetFontSize then pcall(GAMEPAD_CHAT_SYSTEM.SetFontSize, GAMEPAD_CHAT_SYSTEM, size) end
        return ok
    end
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

local function MenuTicked(menu)
    local key = AS.menuKeys[menu]
    return key ~= nil and SV()[key] == true
end

local function FinishWriting()
    ME:CallGame("ApplySettings")
    if type(ZO_SavePlayerConsoleProfile) == "function" and not Blocked("SavePlayerConsoleProfile") then
        pcall(ZO_SavePlayerConsoleProfile)
    end
end

--------------------------------------------------
-- Save
--------------------------------------------------
local function Snapshot(filter)
    local values, count = {}, 0
    for _, item in ipairs(CollectSettings()) do
        if filter(item) then
            local value = ReadSetting(item)
            if value ~= nil then
                values[item.key] = value
                count = count + 1
            end
        end
    end
    return values, count
end

local function IsShared(item)
    return item.perCharacter == true
end

local function IsBackedUp()
    return true
end

function AS:SaveShared(quiet)
    local values, count = Snapshot(IsShared)
    Data().sync = { from = CharacterName(), saved = GetTimeStamp(), values = values }
    if not quiet then Say(string.format("Saved %d settings from %s.", count, CharacterName())) end
    return count
end

function AS:BackUp()
    local values, count = Snapshot(IsBackedUp)
    Data().backup = { from = CharacterName(), saved = GetTimeStamp(), values = values }
    Say(string.format("Backed up %d settings.", count))
end

function AS:HasShared()
    local saved = Data().sync
    return type(saved) == "table" and type(saved.values) == "table"
end

function AS:HasBackup()
    local saved = Data().backup
    return type(saved) == "table" and type(saved.values) == "table"
end

--------------------------------------------------
-- Apply
--------------------------------------------------
local function Run(saved, filter)
    local report = { sections = {}, good = 0, bad = 0, same = 0 }
    local byPanel = {}
    local wrote = false
    for _, item in ipairs(CollectSettings()) do
        local wanted = saved.values[item.key]
        if wanted ~= nil and filter(item) then
            local section = byPanel[item.panel]
            if not section then
                section = { title = PanelName(item.panel), lines = {} }
                byPanel[item.panel] = section
                report.sections[#report.sections + 1] = section
            end
            local state, blocked
            if SameValue(ReadSetting(item), wanted) then
                state = "same"
            else
                local _
                _, blocked = WriteSetting(item, wanted)
                wrote = true
                state = SameValue(ReadSetting(item), wanted) and "good" or "bad"
            end
            report[state] = report[state] + 1
            section.lines[#section.lines + 1] = { name = item.name, state = state, blocked = state == "bad" and blocked == true }
        end
    end
    if wrote then FinishWriting() end
    return report
end

local function SyncFilter(item)
    return item.perCharacter == true and MenuTicked(item.menu)
end

function AS:Sync(show)
    if not self:HasShared() then return end
    local saved = Data().sync
    local report = Run(saved, SyncFilter)
    if show then
        report.title = "Sync Now"
        report.from = SavedLine(saved)
        self:ShowReport(report)
    elseif report.good > 0 then
        local text = string.format("Synced %d settings.", report.good)
        if report.bad > 0 then text = text .. string.format(" %d couldn't change.", report.bad) end
        Say(text)
    end
end

function AS:Restore()
    if not self:HasBackup() then return end
    local saved = Data().backup
    local report = Run(saved, IsBackedUp)
    report.title = "Restore"
    report.from = SavedLine(saved)
    self:ShowReport(report)
end

--------------------------------------------------
-- Auto Save
--------------------------------------------------
local before = nil

local function AutoSaveOn()
    local sv = SV()
    return sv.asEnabled == true and sv.asAutoSave == true and AS:HasShared()
end

local function OnOptionsShowing()
    if not AutoSaveOn() then
        before = nil
        return
    end
    before = Snapshot(SyncFilter)
end

local function OnOptionsHidden()
    local was = before
    before = nil
    if not was then return end
    zo_callLater(function()
        if not AutoSaveOn() then return end
        local now = Snapshot(SyncFilter)
        local saved = Data().sync.values
        local changed = 0
        for key, value in pairs(now) do
            if was[key] ~= nil and not SameValue(was[key], value) then
                saved[key] = value
                changed = changed + 1
            end
        end
        if changed > 0 then
            Data().sync.saved = GetTimeStamp()
            Data().sync.from = CharacterName()
            Say(string.format(changed == 1 and "Copied %d change to your other characters." or "Copied %d changes to your other characters.", changed))
        end
    end, SAVE_DELAY_MS)
end

function AS:HookOptions()
    if self.hooked or not SCENE_MANAGER then return end
    local scene = SCENE_MANAGER:GetScene(OPTIONS_SCENE)
    if not scene then return end
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            OnOptionsShowing()
        elseif newState == SCENE_HIDDEN then
            OnOptionsHidden()
        end
    end)
    self.hooked = true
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
    local styles = setmetatable({ allinoneAccountSettings = style }, { __index = ZO_TOOLTIP_STYLES })
    local initOk = pcall(function() ZO_ScrollTooltip_Gamepad:Initialize(control, styles, "allinoneAccountSettings") end)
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

function AS:CreateWindow()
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

    local fragment = ZO_SimpleSceneFragment:New(root)
    local scene = ZO_Scene:New(SCENE_NAME, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_NO_KEYBIND_BACKGROUND_WINDOW)
    scene:AddFragment(fragment)
    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        {
            name     = GetString(SI_GAMEPAD_BACK_OPTION),
            keybind  = "UI_SHORTCUT_NEGATIVE",
            callback = function() SCENE_MANAGER:HideCurrentScene() end,
        },
    }
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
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

local function LineRows(line, rows)
    local hex = line.state == "good" and GOOD or line.state == "bad" and BAD or GREY
    rows[#rows + 1] = { kind = "line", text = Colored(hex, line.name) }
    if line.state == "bad" and line.blocked then
        rows[#rows + 1] = { kind = "note", text = Colored(GREY, "The game doesn't let add-ons change this") }
    end
end

local function RowHeight(row)
    if row.kind == "header" then return HEADER_H_ROW end
    if row.kind == "gap" then return SECTION_GAP end
    if row.kind == "note" then return NOTE_H end
    return ROW_H
end

function AS:RowLabel(index)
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

function AS:FillColumns(report)
    if not self.columns then return end
    local rows = {}
    for _, section in ipairs(report.sections) do
        if #rows > 0 then rows[#rows + 1] = { kind = "gap" } end
        rows[#rows + 1] = { kind = "header", text = zo_strupper(section.title), title = section.title }
        for _, line in ipairs(section.lines) do LineRows(line, rows) end
    end
    if #rows == 0 then
        rows[1] = { kind = "line", text = Colored(GREY, "Nothing to copy.") }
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

function AS:ShowReport(report)
    self:CreateWindow()
    if self.title then self.title:SetText(report.title) end
    if self.subtitle then
        self.subtitle:SetText(report.from and Colored(GREY, "From " .. report.from) or "")
    end
    if self.counts then
        self.counts:SetText(Colored(GOOD, report.good .. " changed") .. "     " .. Colored(BAD, report.bad .. " couldn't change")
            .. "     " .. Colored(GREY, report.same .. " already the same"))
    end
    if self.list and self.list.tooltip then self.list:ClearLines(true) end
    self:FillColumns(report)
    SCENE_MANAGER:Push(SCENE_NAME)
end

--------------------------------------------------
-- Menu
--------------------------------------------------
local function ResultsTip(action)
    return action .. ", then shows what happened:\n" .. ME:Bullets({
        Colored(GOOD, "Green") .. ": changed",
        Colored(BAD, "Red") .. ": couldn't change",
        Colored(GREY, "Grey") .. ": already the same",
    }) .. "\n\nScroll the list with " .. ME:Stick(true) .. "."
end

local function MenuChoices()
    if #AS.menuChoices == 0 then
        for i = 1, #PANELS do
            local info = PANELS[i]
            local panel = Global(info.name)
            if info.sync and panel ~= nil then
                AS.menuChoices[#AS.menuChoices + 1] = { name = PanelName(panel), value = info.value }
            end
        end
    end
    return AS.menuChoices
end

local function MenusGet()
    local values = {}
    for _, choice in ipairs(MenuChoices()) do
        if MenuTicked(choice.value) then values[#values + 1] = choice.value end
    end
    return values
end

local function MenusSet(values)
    local set = {}
    if type(values) == "table" then
        for i = 1, #values do set[values[i]] = true end
    end
    local sv = SV()
    for value, key in pairs(AS.menuKeys) do sv[key] = set[value] == true end
end

local function MenusDefault()
    local values = {}
    for _, choice in ipairs(MenuChoices()) do
        if AS.defaults[AS.menuKeys[choice.value]] then values[#values + 1] = choice.value end
    end
    return values
end

local function SavedInfo(saved, none)
    local line = SavedLine(saved)
    if not line then return none end
    return "Saved now: " .. line .. "."
end

function AS:SubmenuOption()
    local defaults = self.defaults
    local function IsOff() return not SV().asEnabled end
    local function NoShared() return not AS:HasShared() end
    local function NoBackup() return not AS:HasBackup() end

    local page = {
        type    = "submenu",
        name    = "Account Settings",
        tooltip = "Keeps your game Options the same on all your characters, and backs them up.\n\n"
            .. "The game saves some Options per character, so a new character starts with the defaults.",
        options = {
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = defaults.asEnabled,
                tooltip = "Copies your saved Options to this character every time you log in.\n\n"
                    .. "The first time you turn it on, this character's Options are the ones saved.\n\n"
                    .. "To leave one character out, turn on " .. ME:TipName("Character Settings") .. " on it and set this to No.\n\n"
                    .. ME:DefaultTip("No"),
                getFunc = function() return SV().asEnabled end,
                setFunc = function(val)
                    SV().asEnabled = val
                    if val and not AS:HasShared() then AS:SaveShared() end
                end,
            },
            {
                type     = "checklist",
                name     = "Options Menus",
                choices  = MenuChoices(),
                default  = MenusDefault(),
                details  = "Which Options menus get copied.\n\n"
                    .. "Never copied, since the game already keeps them the same on all your characters:\n" .. ME:Bullets({
                        "Video and Audio, except UI scale (how big the game's menus are) and subtitles",
                        "Accessibility",
                        "Controller settings, like camera sensitivity, vibration and dead zones",
                    }) .. "\n\nText Language is never copied either.\n\n"
                    .. ME:DefaultTip("All of them"),
                disabled = IsOff,
                getFunc  = MenusGet,
                setFunc  = MenusSet,
            },
            {
                type     = "toggle",
                name     = "Auto Save Changes",
                preset   = "YES_NO",
                default  = defaults.asAutoSave,
                tooltip  = "When you change a copied Option on any character, your other characters get it too.\n\n"
                    .. "If this is No, use " .. ME:TipName("Save This Character") .. " after you change something.\n\n"
                    .. ME:DefaultTip("Yes"),
                disabled = IsOff,
                getFunc  = function() return SV().asAutoSave end,
                setFunc  = function(val) SV().asAutoSave = val end,
            },
            {
                type       = "button",
                name       = "Save This Character",
                buttonText = "Save",
                confirm    = function()
                    if not AS:HasShared() then return "Save this character's Options as the ones that get copied?" end
                    return "Save this character's Options as the ones that get copied? What was saved before will be replaced."
                end,
                tooltip    = function()
                    return "Saves this character's Options as the ones copied to your other characters.\n\n"
                        .. SavedInfo(Data().sync, "Nothing saved yet.") .. "\n\n"
                        .. ME:TipWarn("This replaces what was saved before.")
                end,
                disabled   = IsOff,
                func       = function() AS:SaveShared() end,
            },
            {
                type       = "button",
                name       = "Sync Now",
                buttonText = "Sync",
                tooltip    = function()
                    return ResultsTip("Copies your saved Options to this character right now") .. "\n\n"
                        .. SavedInfo(Data().sync, "Nothing saved yet.")
                end,
                disabled   = function() return IsOff() or NoShared() end,
                func       = function() AS:Sync(true) end,
            },
            { type = "header", name = "Backup & Restore" },
            {
                type       = "button",
                name       = "Back Up",
                buttonText = "Back Up",
                confirm    = function()
                    if not AS:HasBackup() then return "Back up your Options now?" end
                    return "Back up your Options now? Your old backup will be replaced."
                end,
                tooltip    = function()
                    return "Saves a copy of all your Options, Video, Audio and Accessibility included.\n\n"
                        .. "Use " .. ME:TipName("Restore") .. " to get them back, like after you reset your Options to default.\n\n"
                        .. "Not backed up:\n" .. ME:Bullets({
                            "Your emote and quickslot wheels, since add-ons can't fill them",
                            "Text Language and the Account page",
                            "A few Options add-ons can't read, like brightness",
                            "Add-on settings, since each add-on saves its own",
                        }) .. "\n\n"
                        .. SavedInfo(Data().backup, "No backup yet.") .. "\n\n"
                        .. ME:TipWarn("Backing up again replaces your old backup.")
                end,
                func       = function() AS:BackUp() end,
            },
            {
                type       = "button",
                name       = "Restore",
                buttonText = "Restore",
                confirm    = function() return "Restore your backup? Your current Options will be replaced." end,
                tooltip    = function()
                    return ResultsTip("Puts back all the Options from your backup") .. "\n\n"
                        .. SavedInfo(Data().backup, "No backup yet.") .. "\n\n"
                        .. ME:TipWarn("Your current Options are replaced.")
                end,
                disabled   = NoBackup,
                func       = function() AS:Restore() end,
            },
        },
    }
    return ME:ScopedPage(page, scope, "accountSettings")
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function AS:Init()
    local sv = ME.savedVariables
    if sv then sv.copyCharacter = nil end
    pcall(self.HookOptions, self)
end

function AS:OnPlayerActivated()
    pcall(self.HookOptions, self)
    if self.synced then return end
    self.synced = true
    if not SV().asEnabled then return end
    zo_callLater(function()
        if SV().asEnabled then pcall(AS.Sync, AS, false) end
    end, SYNC_DELAY_MS)
end

function AS:ResetSkipKeys()
    return scope:ResetSkipKeys()
end

function AS:OnReset()
    scope:ResetCharacter()
end

ME:RegisterFeature(AS)
