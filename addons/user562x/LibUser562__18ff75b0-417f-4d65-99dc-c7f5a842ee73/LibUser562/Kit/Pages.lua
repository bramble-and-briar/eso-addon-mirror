local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local Kit = P.Kit

--------------------------------------------------
-- Pages
--------------------------------------------------
function Kit:ScopedPage(submenu, scope, group, onChange)
    if not submenu or type(submenu.options) ~= "table" then return submenu end
    table.insert(submenu.options, 1, self:CharacterOption(scope, group, onChange))
    local addon = self
    local description = submenu.tooltip
    submenu.tooltip = function()
        local text = type(description) == "function" and description() or description or ""
        return text .. "\n\n" .. addon:SavedTip(scope, group)
    end
    return submenu
end

function Kit:AnyMoving()
    for _, feature in ipairs(self.features) do
        if feature.moving then return true end
    end
    return false
end

function Kit:SettingsPreviewControls()
    local controls = {}
    for _, feature in ipairs(self.features) do
        if type(feature.GetPreviewControls) == "function" then
            local list = feature:GetPreviewControls()
            for i = 1, #list do controls[#controls + 1] = list[i] end
        end
    end
    return controls
end

function Kit:OpenPage(option, row)
    local panel = self.settingsPanel
    if not (panel and panel.Open) then return false end
    local categories = panel.categories
    if type(categories) ~= "table" then return false end
    local index
    for i = 1, #categories do
        if categories[i] == option then
            index = i
            break
        end
    end
    if not index then return false end
    self.forcedPage = { cat = index, pane = 2, rows = { row or 1 } }
    panel:Open()
    return true
end

--------------------------------------------------
-- Appearance Options
--------------------------------------------------
function Kit:FontOption(option)
    option.type    = "dropdown"
    option.name    = option.name or "Font"
    option.choices = option.choices or self.FONT_CHOICES
    if option.tooltip == nil then
        local defaultName
        for i = 1, #option.choices do
            local choice = option.choices[i]
            if type(choice) == "table" and choice.value == option.default then defaultName = choice.name end
        end
        option.tooltip = self:FontTip(defaultName)
    end
    return option
end

function Kit:BackgroundOption(option)
    option.type   = "toggle"
    option.name   = option.name or "Background"
    option.preset = option.preset or "YES_NO"
    if option.tooltip == nil and option.what then
        option.tooltip = "Puts a black box behind " .. option.what .. " so "
            .. (option.plural and "they're" or "it's") .. " easier to read."
        if option.default ~= nil then
            option.tooltip = option.tooltip .. "\n\n" .. self:DefaultTip(option.default and "Yes" or "No")
        end
    end
    option.what, option.plural = nil, nil
    return option
end

function Kit:BackgroundOpacityOption(option)
    option.type    = "slider"
    option.name    = option.name or "Background Opacity"
    option.min     = option.min or 0
    option.max     = option.max or 100
    option.step    = option.step or 5
    option.tooltip = option.tooltip or ("How see-through the black box is, from 0 (fully clear) to 100 (fully solid).\n\n" .. self:DefaultTip(option.default))
    return option
end

--------------------------------------------------
-- Settings Page
--------------------------------------------------
L.DEFAULT_FONT_FILE = "EsoUI/Common/Fonts/FTN57.otf"
L.SETTINGS_ICON     = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_settings.dds"

function Kit:SettingsMenu(icon, keeps)
    local addon = self
    local defaults = self.defaults
    local name = self:Brand(self.displayName or self.name)
    local hasBrand = type(self.brandColor) == "string" and self.brandColor ~= ""
    local brandWord = self.brandColorName or "color"
    local accentChoices = hasBrand and { "Default", "Alliance", "Custom" } or { "Alliance", "Custom" }
    local colorDefault = defaults.settingsHighlightColor or { r = 1, g = 1, b = 1 }
    local function SV() return addon.savedVariables end
    local function ResetText()
        local text = "Sets your " .. addon:Title() .. " settings back to default, including positions and sizes."
        if type(keeps) == "table" and #keeps > 0 then
            text = text .. "\n\nThese are kept:\n" .. addon:Bullets(keeps)
        end
        return text .. "\n\n" .. addon:TipWarn("This can't be undone.")
    end
    return {
        type    = "submenu",
        name    = "Settings",
        icon    = icon or L.SETTINGS_ICON,
        tooltip = "Changes how this menu looks:\n" .. self:Bullets({ "Text size", "Font", "How see-through it is", "Accent color" })
            .. "\n\nAlso has " .. self:TipName("Remember Last Page") .. " and " .. self:TipName("Reset All") .. ".\n\n" .. self.SAVED_ACCOUNT_TIP,
        options = {
            {
                type    = "slider",
                name    = "Font Size",
                min     = 18, max = 44, step = 1,
                default = defaults.settingsFontSize,
                tooltip = "How big the text is in this menu.\n\n" .. self:DefaultTip(tostring(defaults.settingsFontSize)),
                getFunc = function() return SV().settingsFontSize end,
                setFunc = function(val)
                    SV().settingsFontSize = val
                    addon:PanelCall("ApplyTextSize")
                end,
            },
            {
                type    = "dropdown",
                name    = "Font",
                choices = self.FONT_CHOICES,
                default = defaults.settingsFont,
                tooltip = "The font of the text in this menu.\n\nSome fonts look bigger or smaller than others, so you may need to change " .. self:TipName("Font Size") .. " too.\n\n"
                    .. self:DefaultTip("Gamepad Medium"),
                getFunc = function() return SV().settingsFont end,
                setFunc = function(val)
                    SV().settingsFont = val
                    addon:PanelCall("ApplyFont")
                end,
            },
            {
                type    = "slider",
                name    = "Opacity",
                min     = 0, max = 100, step = 5,
                default = defaults.settingsOpacity,
                tooltip = "How see-through this menu's background is, from 0 (fully clear) to 100 (fully solid).\n\n" .. self:DefaultTip(tostring(defaults.settingsOpacity)),
                getFunc = function() return SV().settingsOpacity end,
                setFunc = function(val)
                    SV().settingsOpacity = val
                    addon:PanelCall("ApplyOpacity")
                end,
            },
            {
                type         = "stylecolor",
                name         = L.RainbowText("Accent Color"),
                choices      = accentChoices,
                customValue  = "Custom",
                default      = defaults.settingsHighlight,
                colorDefault = { r = colorDefault.r or 1, g = colorDefault.g or 1, b = colorDefault.b or 1 },
                details      = function()
                    local mode = SV().settingsHighlight
                    local color = mode == "Custom" and "the color you pick"
                        or (mode == "Default" and hasBrand) and (name .. "'s " .. brandWord)
                        or "your alliance color"
                    local choices = {}
                    if hasBrand then choices[#choices + 1] = "Default: " .. name .. "'s " .. brandWord end
                    choices[#choices + 1] = "Alliance: your character's alliance color"
                    choices[#choices + 1] = "Custom: any color you pick"
                    local parts = {
                        "Highlights in this menu",
                        "The glow in this menu and on boxes on your screen",
                        "Setting names in details",
                        "The feature name in chat, like [Builds]",
                    }
                    if not hasBrand then parts[#parts + 1] = "The " .. addon:Title() .. " name" end
                    local text = "Colors these with " .. color .. ":\n" .. addon:Bullets(parts) .. "\n\n" .. addon:Bullets(choices)
                    if hasBrand and type(addon.brandLightColor) == "string" then
                        text = text .. "\n\nWhen it's the same " .. brandWord .. " as " .. name
                            .. ", the feature name in chat uses a lighter " .. brandWord .. " so it stands out."
                    end
                    local default = defaults.settingsHighlight
                    if default == "Default" and hasBrand then default = name .. "'s " .. brandWord end
                    if type(default) == "string" then text = text .. "\n\n" .. addon:DefaultTip(default) end
                    return text
                end,
                getFunc  = function() return SV().settingsHighlight end,
                setFunc  = function(val)
                    SV().settingsHighlight = val
                    addon:ApplyAccent()
                end,
                getColor = function()
                    local c = SV().settingsHighlightColor
                    if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                    return 1, 1, 1
                end,
                setColor = function(r, g, b)
                    SV().settingsHighlightColor = { r = r, g = g, b = b, a = 1 }
                    addon:ApplyAccent()
                end,
            },
            {
                type    = "toggle",
                name    = "Remember Last Page",
                preset  = "YES_NO",
                default = defaults.settingsRemember,
                tooltip = "Opens this menu on the page where you left off.\n\n" .. self:DefaultTip(defaults.settingsRemember and "Yes" or "No"),
                getFunc = function() return SV().settingsRemember end,
                setFunc = function(val) SV().settingsRemember = val end,
            },
            {
                type       = "button",
                name       = "|cFF3333Reset All|r",
                buttonText = "Reset All",
                details    = ResetText,
                confirm    = function() return "Reset every " .. addon:Title() .. " setting to its default?" end,
                confirmWarning = "This can't be undone.",
                confirmWait = true,
                func       = function() addon:ResetSettings() end,
            },
        },
    }
end

function Kit:RegisterAddonSettings(menu)
    local addon = self
    local sv = self.savedVariables
    menu.version         = menu.version or self.version
    menu.title           = menu.title or function() return addon:Title() end
    menu.menuTitle       = menu.menuTitle or menu.title
    menu.previewControls = menu.previewControls or function() return addon:SettingsPreviewControls() end
    menu.textSize        = menu.textSize or function() return sv.settingsFontSize end
    menu.textFont        = menu.textFont or function()
        local font = sv.settingsFont
        if type(font) ~= "string" or font == "" or font == L.DEFAULT_FONT_FILE then return nil end
        return font
    end
    menu.windowOpacity   = menu.windowOpacity or function() return sv.settingsOpacity end
    menu.rememberPage    = menu.rememberPage or function()
        return addon.forcedPage ~= nil or sv.settingsRemember == true
            or addon.keepPage == true or addon:AnyMoving()
    end
    menu.lastPage        = menu.lastPage or function()
        if addon.forcedPage then return addon.forcedPage end
        if type(sv.settingsLastPage) ~= "table" then sv.settingsLastPage = {} end
        return sv.settingsLastPage
    end
    menu.accentColor     = menu.accentColor or function() return addon:MenuAccentRGB() end
    self.settingsPanel = L:RegisterSettings(menu)
    if not self.settingsPanel then
        self.settingsUnavailable = true
        return nil
    end
    local scene = self.settingsPanel.scene
    if scene then
        scene:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_HIDDEN and addon:AnyMoving() then
                addon.keepPage = true
                return
            end
            if newState == SCENE_SHOWN then addon.keepPage = nil end
            if newState == SCENE_SHOWN or newState == SCENE_HIDDEN then addon.forcedPage = nil end
            addon:CallFeatures("OnSettingsState", newState)
        end)
    end
    return self.settingsPanel
end
