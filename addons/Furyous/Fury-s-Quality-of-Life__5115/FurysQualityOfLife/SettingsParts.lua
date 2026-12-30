-- Fury's Quality of Life - settings page, the building blocks of its boxes. Each group of boxes has a
-- file of its own (SettingsCombat.lua and so on); Settings.lua puts them on the page.

local QOL = FurysQualityOfLife
local G = GetString

local P = {}
QOL.SettingsParts = P
QOL.SettingsBoxes = {}   -- box key -> the function that builds it, filled by the group files
QOL.walkSwitches = {}    -- saved field -> its switch: the Start here guide shows some of these

-- A box: its name, whether its feature is on (nil = nothing to switch), and lists of settings.
function P.Box(name, state, ...)
    local box = { { type = "header", name = name, state = state } }
    for _, list in ipairs({ ... }) do
        for _, option in ipairs(list) do box[#box + 1] = option end
    end
    return box
end

-- "On" when any of these switches is on, "Off" when none is. Shown beside each box's name on this page
-- and in the settings window's menu.
function P.On(...)
    local fields = { ... }
    return function()
        for _, field in ipairs(fields) do
            if QOL.SV()[field] then return true end
        end
        return false
    end
end

-- Texts
function P.Sub(name)
    return { type = "header", name = name, sub = true }
end

function P.Note(text, title)
    return { type = "description", title = title, text = text }
end

function P.OtherAddons(text)
    return P.Note(text or G(SI_FURYSQUALITYOFLIFE_IF_YOU_HAVE_AN_ADDON_THAT), G(SI_FURYSQUALITYOFLIFE_OTHER_ADDONS))
end

-- Each feature with a command shows it in its box, so players see it while they set it up. The lines
-- are the same ones /fqol help prints.
function P.Cmd(...)
    local lines = {}
    for _, id in ipairs({ ... }) do lines[#lines + 1] = G(id) end
    return P.Note(table.concat(lines, "\n"), G(SI_FURYSQUALITYOFLIFE_CMD_TITLE))
end

-- Settings kept in a saved field. `refresh` runs after a change.
function P.Saved(field, option, refresh)
    option.field = field   -- how SettingsKinds.lua finds it
    option.getFunc = function() return QOL.SV()[field] end
    option.setFunc = function(value)
        QOL.SV()[field] = value
        if refresh then refresh() end
    end
    return option
end

-- Tick starts off, TickOn starts on. Switch and SwitchOn are the same two for the Start here guide too.
function P.Tick(field, name, tip, refresh)
    return P.Saved(field, { type = "checkbox", name = name, tooltip = tip, default = false }, refresh)
end

function P.TickOn(field, name, tip, refresh)
    local option = P.Tick(field, name, tip, refresh)
    option.default = true
    option.getFunc = function() return QOL.SV()[field] ~= false end
    return option
end

function P.Switch(field, name, tip, refresh)
    local option = P.Tick(field, name, tip, refresh)
    QOL.walkSwitches[field] = option
    return option
end

function P.SwitchOn(field, name, tip, refresh)
    local option = P.TickOn(field, name, tip, refresh)
    QOL.walkSwitches[field] = option
    return option
end

-- Greyed out: Under while another switch is off, Unless while a question answers yes.
function P.Unless(question, option)
    option.disabled = question
    return option
end

function P.Under(needs, option)
    return P.Unless(function() return not QOL.SV()[needs] end, option)
end

function P.Button(name, tip, action)
    return { type = "button", name = name, tooltip = tip, func = function() action() end }
end

function P.HalfButton(name, tip, action)
    local button = P.Button(name, tip, action)
    button.width = "half"
    return button
end

-- Drop-downs. A list of sounds is made of { sound key, name } pairs.
function P.SoundList(sounds)
    local names, keys = {}, {}
    for index, choice in ipairs(sounds) do
        keys[index], names[index] = choice[1], choice[2]
    end
    return names, keys
end

function P.SoundDrop(field, name, tip, default)
    local names, keys = P.SoundList(QOL.ALERT_SOUNDS)
    return P.Saved(field, { type = "dropdown", name = name, tooltip = tip, choices = names, choicesValues = keys, default = default,
        offValue = "NONE" })
end

-- "Fine (green)" and so on, one text per color.
function P.QualityChoices()
    local names = QOL.QUALITY_NAMES
    return { zo_strformat(G(SI_FURYSQUALITYOFLIFE_QUALITY_WHITE), names[1]),
        zo_strformat(G(SI_FURYSQUALITYOFLIFE_QUALITY_GREEN), names[2]),
        zo_strformat(G(SI_FURYSQUALITYOFLIFE_QUALITY_BLUE), names[3]),
        zo_strformat(G(SI_FURYSQUALITYOFLIFE_QUALITY_PURPLE), names[4]),
        zo_strformat(G(SI_FURYSQUALITYOFLIFE_QUALITY_GOLD), names[5]) }
end
