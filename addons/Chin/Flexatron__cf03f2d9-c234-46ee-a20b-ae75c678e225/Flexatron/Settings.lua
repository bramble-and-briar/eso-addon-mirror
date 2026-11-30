local FT = Flexatron
local L = FT.L
local Settings = {}
FT.Settings = Settings
local LIST_SETTLE_MS = 2000
local EMOTE_EVERY = { 0, 30, 60, 120, 300, -1 }
local PREVIEW_MS = 1000
local PREVIEW_LIST_CHARS = 40
local CURRENT_COLOR = "FFD700"
local SETTINGS_SCENE = "LibHarvensAddonSettingsScene"
local CHECK_ICON = "EsoUI/Art/Miscellaneous/check_icon_32.dds"
local LHAS
local listed = {}
local preview = {}
local pickRows = {}
local panelText
function Settings.Refresh()
    if Settings.panel and LHAS and LHAS.scrollList then
        Settings.panel:UpdateControls()
    end
end
local function UpdateRows(settingRows)
    for _, row in ipairs(settingRows) do
        if row.UpdateControl then
            row:UpdateControl()
        end
    end
end
local leftAligned = {}
local function Aligned(alignment, text)
    return function(setting)
        local control = setting and setting.control
        local label = control and (control.label or control:GetNamedChild("Name"))
        if label then
            label:SetHorizontalAlignment(alignment)
            leftAligned[label] = alignment == TEXT_ALIGN_LEFT or nil
        end
        if type(text) == "function" then
            return text()
        end
        return text
    end
end
local function Left(text)
    return Aligned(TEXT_ALIGN_LEFT, text)
end
local function Centred(text)
    return Aligned(TEXT_ALIGN_CENTER, text)
end
local function OnPageOpened(_, panel)
    if panel ~= Settings.panel then
        for label in pairs(leftAligned) do
            label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        end
        leftAligned = {}
    end
end
local function Toggle(label, tooltip, key, onChange)
    return {
        type = LHAS.ST_CHECKBOX,
        label = label,
        tooltip = tooltip,
        default = FT.defaults[key],
        getFunction = function() return FT.sv[key] end,
        setFunction = function(value)
            FT.sv[key] = value
            if onChange then
                onChange()
            end
        end,
    }
end
local function Dropdown(label, tooltip, items, getName, onPick, disable)
    return {
        type = LHAS.ST_DROPDOWN,
        label = label,
        tooltip = tooltip,
        items = items,
        getFunction = getName,
        setFunction = function(_, name, item)
            if type(item) == "table" and item.data ~= nil then
                return onPick(item.data)
            end
            for _, entry in ipairs(type(items) == "function" and items() or items) do
                if entry.name == name then
                    return onPick(entry.data)
                end
            end
        end,
        disable = disable,
    }
end
local function EveryName(seconds)
    if seconds == 0 then
        return L.EMOTE_EVERY_CHANGE
    elseif seconds < 0 then
        return L.EMOTE_EVERY_NEW
    elseif seconds == 60 then
        return L.EMOTE_EVERY_MINUTE
    elseif seconds % 60 == 0 then
        return string.format(L.EMOTE_EVERY_MINUTES, seconds / 60)
    end
    return string.format(L.EMOTE_EVERY_SECONDS, seconds)
end
local function InRotation(name)
    for _, listedName in ipairs(FT.sv.titles) do
        if listedName == name then
            return true
        end
    end
    return false
end
local function SetInRotation(name, on)
    local titles = FT.sv.titles
    for i = #titles, 1, -1 do
        if titles[i] == name then
            table.remove(titles, i)
        end
    end
    if on then
        titles[#titles + 1] = name
    end
    FT.Rotation.Resume(LIST_SETTLE_MS)
    UpdateRows(pickRows)
end
local QUICK_PICKS = {
    { id = "trifectas", label = L.PICK_TRIFECTAS, tooltip = L.PICK_DETECTED,
      wants = function(name) return FT.TitleIndex.KindOf(name) == "trifecta" end },
    { id = "hard", label = L.PICK_HARD, tooltip = L.PICK_DETECTED,
      wants = function(name) return FT.TitleIndex.KindOf(name) ~= nil end },
    { id = "all", label = L.PICK_ALL, tooltip = L.PICK_REPLACES, wants = function() return true end },
    { id = "none", label = L.PICK_NONE, wants = function() return false end, uncounted = true },
}
local function Picked(wants)
    local names = {}
    for _, title in ipairs(FT.Titles.GetOwned()) do
        if wants(title.name) then
            names[#names + 1] = title.name
        end
    end
    return names
end
local function SwitchedOn()
    local on, count = {}, 0
    for _, name in ipairs(FT.sv.titles) do
        local index = FT.Titles.IndexOf(name)
        local owned = index and GetTitle(index)
        if owned and not on[owned] then
            on[owned] = true
            count = count + 1
        end
    end
    return on, count
end
local function Matches(pick, on, count)
    if count == 0 then
        return pick.id == "none"
    end
    local names = Picked(pick.wants)
    if #names ~= count then
        return false
    end
    for _, name in ipairs(names) do
        if not on[name] then
            return false
        end
    end
    return true
end
local function PickInUse()
    local on, count = SwitchedOn()
    local found
    for _, pick in ipairs(QUICK_PICKS) do
        if Matches(pick, on, count) then
            if pick.id == FT.sv.quickPick then
                return pick
            end
            found = found or pick
        end
    end
    return found
end
local function PickLabel(pick)
    local text = pick.uncounted and pick.label or string.format(pick.label, #Picked(pick.wants))
    if PickInUse() == pick then
        return zo_iconFormat(CHECK_ICON, "100%", "100%") .. " " .. text
    end
    return text
end
local function ApplyPick(pick)
    local titles = {}
    for _, name in ipairs(FT.sv.titles) do
        if not FT.Titles.IndexOf(name) then
            titles[#titles + 1] = name
        end
    end
    local picked = Picked(pick.wants)
    table.sort(picked, function(a, b) return FT.Titles.Format(a) < FT.Titles.Format(b) end)
    for _, name in ipairs(picked) do
        titles[#titles + 1] = name
    end
    FT.sv.titles = titles
    FT.sv.quickPick = pick.id
    FT.Rotation.Resume(LIST_SETTLE_MS)
    Settings.Refresh()
end
local function AddQuickPicks(panel)
    for _, pick in ipairs(QUICK_PICKS) do
        pickRows[#pickRows + 1] = panel:AddSetting({
            type = LHAS.ST_BUTTON,
            label = Centred(function() return PickLabel(pick) end),
            buttonText = L.PICK_BUTTON,
            tooltip = pick.tooltip,
            clickHandler = function() ApplyPick(pick) end,
        })
    end
end
local function CountOn()
    local _, count = SwitchedOn()
    return count
end
local function TitleSwitch(name)
    listed[name] = true
    return {
        type = LHAS.ST_CHECKBOX,
        label = FT.Titles.Format(name),
        default = false,
        getFunction = function() return InRotation(name) end,
        setFunction = function(value) SetInRotation(name, value) end,
    }
end
local function TitleName(index)
    return index and FT.Titles.Format(GetTitle(index)) or L.PREVIEW_NO_TITLE
end
local function NowText()
    return string.format(L.PREVIEW_NOW, TitleName(GetCurrentTitleIndex()))
end
local function StatusText()
    local status = FT.Rotation.Status()
    local kind = status.kind
    if kind == "inactive" then
        return L.PREVIEW_INACTIVE
    elseif kind == "new" then
        local seconds = math.ceil(status.endsInMs / 1000)
        return string.format(L.PREVIEW_NEW, math.floor(seconds / 60), seconds % 60)
    elseif kind == "paused" then
        return L.PREVIEW_PAUSED
    elseif kind == "best" then
        return string.format(L.PREVIEW_BEST, GetUnitZone("player"))
    elseif kind == "off" then
        return L.PREVIEW_OFF
    elseif kind == "empty" or not status.nextIndex then
        return L.PREVIEW_EMPTY
    elseif status.swapping then
        return L.PREVIEW_CHANGING
    elseif status.combat then
        return L.PREVIEW_COMBAT
    elseif status.nextIndex == GetCurrentTitleIndex() then
        return L.PREVIEW_ONE
    elseif status.nextInMs then
        return string.format(L.PREVIEW_NEXT, TitleName(status.nextIndex), math.ceil(status.nextInMs / 1000))
    end
    return string.format(L.PREVIEW_NEXT_SOON, TitleName(status.nextIndex))
end
local function RotationNames()
    local current, names = GetCurrentTitleIndex(), {}
    for _, name in ipairs(FT.sv.titles) do
        local index = FT.Titles.IndexOf(name)
        if index then
            local text = FT.Titles.Format(name)
            local shown = index == current and ("|c" .. CURRENT_COLOR .. text .. "|r") or text
            names[#names + 1] = { text = text, shown = shown }
        end
    end
    return names
end
local function RotationText()
    local names = RotationNames()
    if #names == 0 then
        return L.PREVIEW_LIST_NONE
    end
    local shown, length = {}, 0
    for i, name in ipairs(names) do
        length = length + #name.text + (i > 1 and 2 or 0)
        if i > 1 and length > PREVIEW_LIST_CHARS then
            break
        end
        shown[i] = name.shown
    end
    local text = string.format(L.PREVIEW_LIST, table.concat(shown, ", "))
    if #shown < #names then
        text = string.format(L.PREVIEW_MORE, text, #names - #shown)
    end
    return text
end
local function RotationPanelText()
    local names = RotationNames()
    if #names == 0 then
        return L.PREVIEW_LIST_NONE
    end
    local lines = { string.format(L.PANEL_LIST, #names) }
    for _, name in ipairs(names) do
        lines[#lines + 1] = name.shown
    end
    return table.concat(lines, "\n")
end
local function UpdatePanel()
    local list = LHAS.list
    local selected = list and list.GetSelectedData and list:GetSelectedData()
    if not selected or selected ~= preview[1] then
        panelText = nil
        return
    end
    local text = RotationPanelText()
    if text ~= panelText then
        panelText = text
        GAMEPAD_TOOLTIPS:SetTooltipResetScrollOnClear(GAMEPAD_LEFT_TOOLTIP, false)
        GAMEPAD_TOOLTIPS:LayoutSettingTooltip(GAMEPAD_LEFT_TOOLTIP, text, "")
        GAMEPAD_TOOLTIPS:SetTooltipResetScrollOnClear(GAMEPAD_LEFT_TOOLTIP, true)
    end
end
local function UpdatePreview()
    if not SCENE_MANAGER:IsShowing(SETTINGS_SCENE) then
        panelText = nil
        return
    end
    UpdateRows(preview)
    UpdatePanel()
end
local function AddPreview(panel)
    preview[#preview + 1] = panel:AddSetting({
        type = LHAS.ST_LABEL,
        label = Left(function() return NowText() .. "\n" .. StatusText() .. "\n" .. RotationText() end),
        tooltip = RotationPanelText,
        canSelect = true,
    })
end
local function ByDisplayName(a, b)
    return FT.Titles.Format(a.name) < FT.Titles.Format(b.name)
end
local function AddNewTitles()
    if not Settings.panel then
        return
    end
    local new = {}
    for _, title in ipairs(FT.Titles.GetOwned()) do
        if not listed[title.name] then
            new[#new + 1] = title
        end
    end
    table.sort(new, ByDisplayName)
    for _, title in ipairs(new) do
        Settings.panel:AddSetting(TitleSwitch(title.name))
    end
end
local function AddOptions(panel)
    panel:AddSetting(Toggle(L.ACTIVE_LABEL, L.ACTIVE_TOOLTIP, "active", function()
        if FT.sv.active then
            FT.TitleIndex.Warm()
        end
        FT.Rotation.Resume()
    end))
    panel:AddSetting(Toggle(L.ROTATE_LABEL, L.ROTATE_TOOLTIP, "rotate", function() FT.Rotation.Resume() end))
    panel:AddSetting({
        type = LHAS.ST_SLIDER,
        label = L.HOLD_LABEL,
        min = 3,
        max = 30,
        step = 1,
        format = "%d",
        unit = L.UNIT_SECONDS,
        default = FT.defaults.holdTime,
        getFunction = function() return FT.sv.holdTime end,
        setFunction = function(value) FT.sv.holdTime = value end,
        disable = function() return not FT.sv.rotate end,
    })
    panel:AddSetting(Toggle(L.AUTO_LABEL, nil, "autoMode", function() FT.Rotation.Resume() end))
    panel:AddSetting(Toggle(L.CELEBRATE_LABEL, L.CELEBRATE_TOOLTIP, "celebrate"))
    local function EmoteOff()
        return not FT.sv.emoteOn
    end
    local function EmoteInfo()
        local status = FT.Emote.Status()
        return status and L.EMOTE_TOOLTIP .. "\n\n" .. status or L.EMOTE_TOOLTIP
    end
    panel:AddSetting(Toggle(L.EMOTE_LABEL, EmoteInfo, "emoteOn", function()
        if FT.sv.emoteOn and FT.sv.emoteId == 0 then
            FT.sv.emoteId = FT.Emote.DefaultId() or 0
        end
    end))
    panel:AddSetting(Dropdown(L.EMOTE_PICK_LABEL, nil, function()
        local items = {}
        for _, emote in ipairs(FT.Emote.Choices()) do
            items[#items + 1] = { name = emote.name, data = emote.id }
        end
        return items
    end, function()
        local choices, id = FT.Emote.Choices(), FT.Emote.ChosenId()
        for _, emote in ipairs(choices) do
            if emote.id == id then
                return emote.name
            end
        end
        return choices[1] and choices[1].name or ""
    end, function(id)
        FT.sv.emoteId = id
    end, EmoteOff))
    panel:AddSetting(Dropdown(L.EMOTE_EVERY_LABEL, L.EMOTE_EVERY_TOOLTIP, function()
        local items = {}
        for _, seconds in ipairs(EMOTE_EVERY) do
            items[#items + 1] = { name = EveryName(seconds), data = seconds }
        end
        return items
    end, function() return EveryName(FT.sv.emoteEvery) end, function(seconds)
        FT.sv.emoteEvery = seconds
    end, EmoteOff))
    panel:AddSetting(Toggle(L.ENVY_LABEL, L.ENVY_TOOLTIP, "titleEnvy", function() FT.TitleIndex.Warm() end))
    panel:AddSetting({
        type = LHAS.ST_LABEL,
        label = Centred(L.NEXT_LABEL),
        tooltip = function() return FT.NextTitles.PanelText() end,
        canSelect = true,
    })
end
local function AddTitleList(panel)
    panel:AddSetting({
        type = LHAS.ST_SECTION,
        label = function() return string.format(L.TITLES_SECTION, CountOn()) end,
    })
    AddQuickPicks(panel)
    AddNewTitles()
end
function Settings.Init()
    LHAS = LibHarvensAddonSettings
    if not LHAS then
        CHAT_ROUTER:AddSystemMessage(L.NO_SETTINGS_LIB)
        return
    end
    local panel = LHAS:AddAddon("Flexatron", { allowDefaults = true, allowRefresh = true })
    Settings.panel = panel
    AddPreview(panel)
    AddOptions(panel)
    AddTitleList(panel)
    EVENT_MANAGER:RegisterForEvent(FT.name .. "Settings", EVENT_PLAYER_TITLES_UPDATE, AddNewTitles)
    EVENT_MANAGER:RegisterForUpdate(FT.name .. "Preview", PREVIEW_MS, UpdatePreview)
    CALLBACK_MANAGER:RegisterCallback("LibHarvensAddonSettings_AddonSelected", OnPageOpened)
end
