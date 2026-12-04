local PvPUA = PvPUAPatch

--------------------------------------------------
-- Patch: the settings in LibHarvensAddonSettings
--------------------------------------------------
-- The settings live in LibHarvensAddonSettings, the settings menu console add-ons share (Options >
-- Add-Ons), in place of upstream's own window with its entry in the main menu (James, 2026-12-03:
-- "the PVP UA one has its own entry in the whole menu ... put it into LibHarvin's add-on settings").
--
-- The menus stay as upstream writes them (PvPUA:AppearanceMenu() and the rest: trees of
-- { type, name, tooltip, getFunc, setFunc, ... }), so a merge from upstream brings its settings along.
-- This file turns that tree into the library's rows:
--     submenu               a section, which the library opens as a page of its own on a console; the
--                           library has one level of them, so a submenu inside one is a section named
--                           "Outer: Inner"
--     toggle                a checkbox
--     slider                a slider
--     dropdown, selector    a dropdown
--     checklist             a checkbox per choice, "Name: Choice"
--     stylecolor            a dropdown and, under it, the color of its custom choice
--     colorpicker           a color
--     editbox               a text field
--     iconpicker            an icon picker
--     button                a button; one with `confirm` asks first
-- `details` (a line upstream's window showed beside the row) is added to the tooltip. What only that
-- window could show is left out: `sample`, `sampleBar`, `icon`, `preset`, and `default` with its reset
-- of one page (Reset All is a button of its own).
local AS = {}
PvPUA.addonSettings = AS

AS.SCENE_NAME = "LibHarvensAddonSettingsScene" -- the library's scene on a console (its Console/Settings.lua)
AS.CONFIRM_DIALOG = PvPUA.name .. "_SETTINGS_CONFIRM"

local function Resolve(value, ...)
    if type(value) == "function" then return value(...) end
    return value
end

local function Text(value)
    value = Resolve(value)
    if value == nil then return "" end
    return tostring(value)
end

-- A name or tooltip as the library takes it: the string, or a function of no arguments for one that changes.
local function Live(value)
    if type(value) == "function" then return function() return Text(value) end end
    return value
end

local function Tooltip(opt)
    if opt.details == nil then return Live(opt.tooltip) end
    return function()
        local tip, details = Text(opt.tooltip), Text(opt.details)
        if tip ~= "" and details ~= "" then return tip .. "\n\n" .. details end
        return tip .. details
    end
end

local function Disable(opt)
    if opt.disabled == nil then return nil end
    return function() return Resolve(opt.disabled) == true end
end

local function Choices(opt)
    local choices = Resolve(opt.choices)
    if type(choices) ~= "table" then return {} end
    return choices
end

local function ChoiceValue(choice)
    if type(choice) == "table" then
        if choice.value ~= nil then return choice.value end
        return choice.name
    end
    return choice
end

local function ChoiceName(choice)
    if type(choice) == "table" then
        if choice.name ~= nil then return Text(choice.name) end
        return tostring(choice.value)
    end
    return tostring(choice)
end

-- The slider's number as text: as many decimals as its step has (3 at most).
local function SliderFormat(step)
    local scaled, decimals = tonumber(step) or 1, 0
    while decimals < 3 and math.abs(scaled - math.floor(scaled + 0.5)) > 1e-6 do
        scaled, decimals = scaled * 10, decimals + 1
    end
    return "%." .. decimals .. "f"
end

--------------------------------------------------
-- Rows
--------------------------------------------------
-- The library finds a dropdown's current item by its name, keeps the selection through a rebuild by
-- the item's `data`, and takes an item without `data` for a match with anything. So every item has
-- both: { name, data = the choice's value }.
local function Dropdown(LAS, opt)
    return {
        type = LAS.ST_DROPDOWN,
        label = Live(opt.name),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        items = function()
            local items, choices = {}, Choices(opt)
            for i = 1, #choices do
                items[i] = { name = ChoiceName(choices[i]), data = ChoiceValue(choices[i]) }
            end
            return items
        end,
        getFunction = function()
            local value, choices = opt.getFunc(), Choices(opt)
            for i = 1, #choices do
                if ChoiceValue(choices[i]) == value then return ChoiceName(choices[i]) end
            end
            return Text(value)
        end,
        setFunction = function(_, _, item)
            if type(item) == "table" and item.data ~= nil then opt.setFunc(item.data) end
        end,
    }
end

local build = {}

function build.toggle(LAS, opt, rows)
    rows[#rows + 1] = {
        type = LAS.ST_CHECKBOX,
        label = Live(opt.name),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        getFunction = function() return opt.getFunc() == true end,
        setFunction = function(state) opt.setFunc(state == true) end,
    }
end

function build.slider(LAS, opt, rows)
    rows[#rows + 1] = {
        type = LAS.ST_SLIDER,
        label = Live(opt.name),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        min = opt.min or 0,
        max = opt.max or 100,
        step = opt.step or 1,
        format = SliderFormat(opt.step),
        getFunction = function() return tonumber(opt.getFunc()) or opt.min or 0 end,
        setFunction = function(value) opt.setFunc(value) end,
    }
end

function build.dropdown(LAS, opt, rows)
    rows[#rows + 1] = Dropdown(LAS, opt)
end

build.selector = build.dropdown

function build.checklist(LAS, opt, rows)
    local choices = Choices(opt)
    for i = 1, #choices do
        local value = ChoiceValue(choices[i])
        rows[#rows + 1] = {
            type = LAS.ST_CHECKBOX,
            label = Text(opt.name) .. ": " .. ChoiceName(choices[i]),
            tooltip = Tooltip(opt),
            disable = Disable(opt),
            getFunction = function()
                local values = opt.getFunc()
                if type(values) ~= "table" then return false end
                for n = 1, #values do
                    if values[n] == value then return true end
                end
                return false
            end,
            -- The checked choices, in the order of the list, with this one in or out.
            setFunction = function(state)
                local on, values = {}, opt.getFunc()
                if type(values) == "table" then
                    for n = 1, #values do on[values[n]] = true end
                end
                on[value] = state == true
                local checked, all = {}, Choices(opt)
                for n = 1, #all do
                    local v = ChoiceValue(all[n])
                    if on[v] then checked[#checked + 1] = v end
                end
                opt.setFunc(checked)
            end,
        }
    end
end

function build.stylecolor(LAS, opt, rows)
    rows[#rows + 1] = Dropdown(LAS, opt)
    rows[#rows + 1] = {
        type = LAS.ST_COLOR,
        label = Text(opt.name) .. ": " .. Text(opt.customValue),
        tooltip = Tooltip(opt),
        disable = function() return Resolve(opt.disabled) == true or opt.getFunc() ~= opt.customValue end,
        getFunction = function()
            local r, g, b = opt.getColor()
            return r or 1, g or 1, b or 1, 1
        end,
        setFunction = function(r, g, b) opt.setColor(r, g, b, 1) end,
    }
end

function build.colorpicker(LAS, opt, rows)
    rows[#rows + 1] = {
        type = LAS.ST_COLOR,
        label = Live(opt.name),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        getFunction = function()
            local r, g, b, a = opt.getFunc()
            return r or 1, g or 1, b or 1, a or 1
        end,
        setFunction = function(r, g, b, a) opt.setFunc(r, g, b, a or 1) end,
    }
end

function build.editbox(LAS, opt, rows)
    rows[#rows + 1] = {
        type = LAS.ST_EDIT,
        label = Live(opt.name),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        getFunction = function() return Text(opt.getFunc()) end,
        -- The library reports the text on Enter and again as the field loses focus: set it when it changed.
        setFunction = function(text)
            if text ~= Text(opt.getFunc()) then opt.setFunc(text) end
        end,
    }
end

function build.iconpicker(LAS, opt, rows)
    rows[#rows + 1] = {
        type = LAS.ST_ICONPICKER,
        label = Live(opt.name),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        items = function() return Choices(opt) end,
        getFunction = function() return tonumber(opt.getFunc()) or 1 end,
        setFunction = function(_, index) opt.setFunc(index) end,
    }
end

function build.button(LAS, opt, rows, panel)
    rows[#rows + 1] = {
        type = LAS.ST_BUTTON,
        label = Live(opt.name),
        buttonText = Live(opt.buttonText),
        tooltip = Tooltip(opt),
        disable = Disable(opt),
        clickHandler = function()
            if type(opt.func) ~= "function" then return end
            local function Run()
                opt.func()
                panel:Refresh()
            end
            if opt.confirm == nil then return Run() end
            AS.confirm = { text = Text(opt.confirm), func = Run }
            ZO_Dialogs_ShowGamepadDialog(AS.CONFIRM_DIALOG)
        end,
    }
end

-- A submenu's own rows under a section of its name, then each submenu inside it as a section of its own.
local function Section(LAS, opt, label, rows, panel)
    local own, inner = {}, {}
    local options = Resolve(opt.options)
    for i = 1, #options do
        local child = options[i]
        if child.type == "submenu" then
            inner[#inner + 1] = child
        else
            local builder = build[child.type]
            if builder == nil then error("PvPUA settings: no row for option type " .. tostring(child.type)) end
            builder(LAS, child, own, panel)
        end
    end
    if #own > 0 then
        rows[#rows + 1] = { type = LAS.ST_SECTION, label = label, tooltip = Tooltip(opt) }
        for i = 1, #own do rows[#rows + 1] = own[i] end
    end
    for i = 1, #inner do
        Section(LAS, inner[i], label .. ": " .. Text(inner[i].name), rows, panel)
    end
end

--------------------------------------------------
-- Confirm
--------------------------------------------------
local function RegisterConfirmDialog()
    if AS.confirmRegistered then return end
    AS.confirmRegistered = true
    ZO_Dialogs_RegisterCustomDialog(AS.CONFIRM_DIALOG, {
        mustChoose = true,
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        title = { text = SI_OPTIONS_RESET_TITLE },
        mainText = { text = function() return AS.confirm and AS.confirm.text or "" end },
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_OPTIONS_RESET,
                callback = function()
                    local confirm = AS.confirm
                    AS.confirm = nil
                    if confirm then confirm.func() end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL,
                callback = function() AS.confirm = nil end,
            },
        },
    })
end

--------------------------------------------------
-- Previews
--------------------------------------------------
-- While the library's scene is up, what a Preview toggle shows (the list, the alerts) is drawn above
-- the scene's own background, as upstream's window had it.
local function RaisePreviews(previewControls)
    if AS.sceneHooked then return end
    AS.sceneHooked = true
    local raised = {}
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, newState)
        if not (scene and scene.GetName and scene:GetName() == AS.SCENE_NAME) then return end
        if newState == SCENE_SHOWING and #raised == 0 then
            local controls = Resolve(previewControls) or {}
            for i = 1, #controls do
                raised[#raised + 1] = { control = controls[i], tier = controls[i]:GetDrawTier() }
                controls[i]:SetDrawTier(DT_MEDIUM)
            end
        elseif newState == SCENE_HIDDEN then
            for i = 1, #raised do raised[i].control:SetDrawTier(raised[i].tier) end
            raised = {}
        end
    end)
end

--------------------------------------------------
-- Register
--------------------------------------------------
-- menu = { title, options = the top-level submenus, previewControls }. Returns the panel the rest of
-- the add-on talks to (PvPUA.settingsPanel), or nil without the library.
function AS:RegisterSettings(menu)
    local LAS = rawget(_G, "LibHarvensAddonSettings")
    if not (LAS and LAS.AddAddon) then return nil end

    local addon = LAS:AddAddon(Text(menu.title), { allowDefaults = false, allowRefresh = true })
    local panel = { SCENE_NAME = AS.SCENE_NAME, addon = addon }

    -- Reads every row on the open page again: after a button, and when one row changes what another offers.
    function panel:Refresh()
        if addon.selected and SCENE_MANAGER:IsShowing(AS.SCENE_NAME) then addon:UpdateControls() end
    end

    -- Moves the selection to a row of the open page (PvP Ranks: My Rank).
    function panel:SelectRow(index)
        local list = LAS.list
        if addon.selected and list and list.SetSelectedIndex then list:SetSelectedIndex(index) end
    end

    local rows = {}
    for i = 1, #menu.options do
        Section(LAS, menu.options[i], Text(menu.options[i].name), rows, panel)
    end
    addon:AddSettings(rows)

    RegisterConfirmDialog()
    RaisePreviews(menu.previewControls)
    return panel
end
