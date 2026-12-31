-- Where's My Stuff? - everything you can customize.
-- The same list drives the Customize menu inside the box and the game's Settings menu.

local WMS = WheresMyStuff

-- light: lines and bars, bottom: background; title and corners use light unless they have their own
WMS.THEMES =
{
    { name = "Buff Panel", light = { .62, .25, .93 }, title = { .76, .55, .88 }, corner = { 1, .93, .60 }, bottom = { .13, .09, .07 } },
    { name = "Kill Feed", light = { 1, .92, .45 }, title = { 1, .92, .45 }, corner = { 1, .95, .65 }, bottom = { .05, .05, .06 } },
    { name = "Midnight", light = { .70, .82, 1 }, bottom = { .04, .05, .14 } },
    { name = "Bubblegum", light = { 1, .75, .88 }, bottom = { .15, .05, .14 } },
    { name = "Gold", light = { 1, .86, .48 }, bottom = { .09, .06, .04 } },
    { name = "Forest", light = { .66, .92, .58 }, bottom = { .03, .09, .07 } },
    { name = "Ocean", light = { .56, .94, .96 }, bottom = { .02, .08, .14 } },
    { name = "Ember", light = { 1, .66, .42 }, bottom = { .12, .03, .04 } },
    { name = "Lilac", light = { .84, .74, 1 }, bottom = { .08, .05, .16 } },
    { name = "Stone", light = { .82, .84, .88 }, bottom = { .06, .06, .07 } },
    { name = "Mint", light = { .78, 1, .92 }, bottom = { .03, .10, .10 } },
    { name = "Peach", light = { 1, .84, .72 }, bottom = { .14, .06, .06 } },
    { name = "Ink", light = { .45, .45, .50 }, bottom = { .01, .01, .01 } },
    { name = "Royal", light = { 1, .90, .56 }, bottom = { .08, .03, .14 } },
}

WMS.PALETTE =
{
    { name = "White", .98, .97, .92 }, { name = "Silver", .72, .75, .80 }, { name = "Black", .05, .05, .07 },
    { name = "Red", .93, .30, .28 }, { name = "Orange", .96, .56, .22 }, { name = "Yellow", 1, .87, .32 },
    { name = "Lime", .66, .92, .30 }, { name = "Green", .30, .76, .38 }, { name = "Teal", .24, .78, .72 },
    { name = "Sky", .48, .80, 1 }, { name = "Blue", .30, .50, .98 }, { name = "Purple", .62, .42, .96 },
    { name = "Lavender", .82, .74, 1 }, { name = "Pink", 1, .58, .80 }, { name = "Hot Pink", .98, .26, .62 }, { name = "Brown", .62, .42, .28 },
}

local THEME_NAMES, COLOR_NAMES = {}, { "From theme" }
for index, theme in ipairs(WMS.THEMES) do THEME_NAMES[index] = theme.name end
for index, color in ipairs(WMS.PALETTE) do COLOR_NAMES[index + 1] = color.name end

WMS.ICON_SIZES = { 0, 28, 38, 48 }

WMS.OPTIONS =
{
    { id = "size",       name = "Size",             default = 100, min = 60, max = 180, step = 1, unit = "%" },
    { id = "width",      name = "Width",            default = 480, min = 340, max = 760, step = 10 },
    { id = "results",    name = "Items shown",      default = 14, min = 1, max = 14, step = 1 },
    { id = "spots",      name = "Places per item",  default = 6, min = 1, max = 6, step = 1 },
    { id = "theme",      name = "Color theme",      default = 1, choices = THEME_NAMES },
    { id = "letters",    name = "Letters",          default = 1, choices = { "Mixed", "Rounded", "All capitals" } },
    { id = "frameColor", name = "Border color",     default = 1, choices = COLOR_NAMES, isColor = true },
    { id = "backColor",  name = "Background color", default = 1, choices = COLOR_NAMES, isColor = true },
    { id = "titleColor", name = "Title color",      default = 1, choices = COLOR_NAMES, isColor = true },
    { id = "textColor",  name = "Text color",       default = 1, choices = COLOR_NAMES, isColor = true },
    { id = "opacity",    name = "Background",       default = 80, min = 0, max = 100, step = 5, unit = "%" },
    { id = "border",     name = "Border",           default = true },
    { id = "corners",    name = "Corners",          default = 2, choices = { "Off", "Steps", "Spikes" } },
    { id = "bars",       name = "Bars",             default = true },
    { id = "itemIcon",   name = "Item icons",       default = 3, choices = { "Off", "Small", "Medium", "Large" } },
    { id = "spotIcons",  name = "Toon and bank icons", default = true },
    { id = "traitIcons", name = "Trait icons",      default = true },
    { id = "showTrait",  name = "Show trait or type", default = true },
    { id = "showColor",  name = "Show color",       default = true },
    { id = "showAge",    name = "Show last checked", default = true },
    { id = "showTitle",  name = "Show title",       default = true },
}

function WMS.FillDefaults(look)
    for _, option in ipairs(WMS.OPTIONS) do
        local value = look[option.id]
        if option.min then
            look[option.id] = type(value) == "number" and value == value and math.floor(zo_clamp(value, option.min, option.max) + .5) or option.default
        elseif option.choices then
            look[option.id] = option.choices[value] and value or option.default
        elseif type(value) ~= "boolean" then
            look[option.id] = option.default
        end
    end
end

function WMS.GetOptionText(option, value)
    if option.choices then return option.choices[value] end
    if option.min then return value .. (option.unit or "") end
    return value and "On" or "Off"
end

function WMS.StepOption(option, value, direction)
    if option.choices then return (value - 1 + direction) % #option.choices + 1 end
    if option.min then return zo_clamp(value + direction * option.step, option.min, option.max) end
    return not value
end

------------------------------------------------------------------------
-- The game's Settings > Add-Ons menu (only if a settings library is installed)
------------------------------------------------------------------------

local function Get(option) return WMS.Blurb.look[option.id] end
local function Set(option, value)
    WMS.Blurb.look[option.id] = value
    WMS.FillDefaults(WMS.Blurb.look)
    WMS.Blurb:Refresh()
end

local function RegisterHarvens(library)
    local settings = library:AddAddon(WMS.title, { allowDefaults = true, allowRefresh = true, defaultsFunction = function() WMS.Blurb:ResetLook() end })
    if not settings then return end

    settings:AddSetting({ type = library.ST_BUTTON, label = "Move & resize", tooltip = "Opens the box so you can slide it anywhere with your stick.",
        buttonText = "Open", clickHandler = function() WMS.Blurb:Open(nil, "move") end })

    for _, option in ipairs(WMS.OPTIONS) do
        local control = { label = option.name }
        if option.choices then
            control.type = library.ST_DROPDOWN
            control.items = {}
            for index, name in ipairs(option.choices) do control.items[index] = { name = name, data = index } end
            control.default = option.choices[option.default]
            control.getFunction = function() return option.choices[Get(option)] end
            control.setFunction = function(_, _, item) Set(option, item.data) end
        elseif option.min then
            control.type = library.ST_SLIDER
            control.min, control.max, control.step = option.min, option.max, option.step
            control.format, control.unit = "%d", option.unit == "%" and "%" or ""
            control.default = option.default
            control.getFunction = function() return Get(option) end
            control.setFunction = function(value) Set(option, value) end
        else
            control.type = library.ST_CHECKBOX
            control.default = option.default
            control.getFunction = function() return Get(option) end
            control.setFunction = function(value) Set(option, value) end
        end
        settings:AddSetting(control)
    end
end

local function RegisterLibAddonMenu(library)
    local panelName = "WheresMyStuff_Settings"
    library:RegisterAddonPanel(panelName, { type = "panel", name = WMS.title, displayName = WMS.title, version = "3.2.1", registerForRefresh = true })
    local controls = { { type = "button", name = "Move & resize", func = function() WMS.Blurb:Open(nil, "move") end } }
    for _, option in ipairs(WMS.OPTIONS) do
        local control = { name = option.name, default = option.default, getFunc = function() return Get(option) end, setFunc = function(value) Set(option, value) end }
        if option.choices then
            control.type, control.choices, control.choicesValues = "dropdown", option.choices, {}
            for index in ipairs(option.choices) do control.choicesValues[index] = index end
        elseif option.min then
            control.type, control.min, control.max, control.step = "slider", option.min, option.max, option.step
        else
            control.type = "checkbox"
        end
        controls[#controls + 1] = control
    end
    library:RegisterOptionControls(panelName, controls)
end

function WMS.RegisterSettings()
    if LibHarvensAddonSettings then
        RegisterHarvens(LibHarvensAddonSettings)
    elseif LibAddonMenu2 then
        RegisterLibAddonMenu(LibAddonMenu2)
    end
end
