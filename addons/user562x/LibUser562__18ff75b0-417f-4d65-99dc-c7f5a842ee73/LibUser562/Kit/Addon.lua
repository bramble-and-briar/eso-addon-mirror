local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local CopyValue = P.CopyValue

--------------------------------------------------
-- Addon Kit
--------------------------------------------------
local TAG_LIGHT = 0.45

local Kit = {}

function Kit:AccentHex()
    local sv = self.savedVariables
    if sv and sv.settingsHighlight == "Default" and type(self.brandColor) == "string" and self.brandColor ~= "" then
        return self.brandColor
    end
    if sv and sv.settingsHighlight == "Custom" and type(sv.settingsHighlightColor) == "table" then
        local c = sv.settingsHighlightColor
        return ZO_ColorDef:New(c.r or 1, c.g or 1, c.b or 1):ToHex()
    end
    local color = GetAllianceColor(GetUnitAlliance("player"))
    if color then return color:ToHex() end
    return "FFFFFF"
end

function Kit:Accent(text)
    return L.Colored(self:AccentHex(), text)
end

function Kit:BrandHex()
    if type(self.brandColor) == "string" and self.brandColor ~= "" then return self.brandColor end
    return self:AccentHex()
end

function Kit:Brand(text)
    return L.Colored(self:BrandHex(), text)
end

function Kit:Title()
    return self:Brand(self.displayName or self.name)
end

L.ACCENT_TOKEN = "|cACCENT"

function Kit:TipName(text)
    return L.ACCENT_TOKEN .. text .. "|r"
end

function Kit:TipGood(text)
    return L.Colored(L.TIP_GOOD_HEX, text)
end

function Kit:TipWarn(text)
    return L.Colored(L.TIP_WARN_HEX, text)
end

function Kit:Bullets(lines)
    local out = {}
    for i = 1, #lines do out[i] = "• " .. lines[i] end
    return table.concat(out, "\n")
end

function Kit:DefaultTip(value)
    return self:TipGood("Default is " .. tostring(value) .. ".")
end

function Kit:MoveTip()
    return "Opens a screen where you place it:\n" .. self:Bullets({
        L:StickIcon(false) .. " Move it",
        L:ButtonIcon("RS") .. " Up and down: bigger or smaller",
        L:ButtonIcon("RS") .. " Left and right: wider or narrower",
        L:ActionIcon("UI_SHORTCUT_PRIMARY", "A") .. " Save, " .. L:ActionIcon("UI_SHORTCUT_TERTIARY", "Y") .. " Default, " .. L:ActionIcon("UI_SHORTCUT_NEGATIVE", "B") .. " Cancel",
    })
end

function Kit:PreviewTip(what)
    return "Shows " .. what .. " on screen right now, so you can see your changes.\n\nIt turns off when you leave the settings."
end

function Kit:FontTip(default)
    return "The font of the text.\n\nSome fonts look bigger or smaller than others, so you may need to change the size too.\n\n"
        .. self:DefaultTip(default or "Gamepad Medium")
end

function Kit:Icon(texture)
    return L:Icon(texture)
end

function Kit:Chat(text)
    L:Chat(text)
end

local function LighterHex(hex)
    local color = ZO_ColorDef:New(hex)
    local r, g, b = color:UnpackRGB()
    return ZO_ColorDef:New(r + (1 - r) * TAG_LIGHT, g + (1 - g) * TAG_LIGHT, b + (1 - b) * TAG_LIGHT):ToHex()
end

function Kit:ChatTagHex()
    local accent = self:AccentHex()
    if accent:upper() ~= self:BrandHex():upper() then return accent end
    local light = self.brandLightColor
    if type(light) == "string" and light ~= "" then return light end
    return LighterHex(accent)
end

function Kit:ChatPrefix(feature, icon)
    local prefix = self:Brand(self.displayName or self.name)
    if feature and feature ~= "" then prefix = prefix .. " " .. L:Icon(icon) .. L.Colored(self:ChatTagHex(), "[" .. feature .. "]") end
    return prefix .. ": "
end

function Kit:CallGame(name, ...)
    return L:CallGame(name, ...)
end

function Kit:CreateRoundBox(name, parent, level)
    return L:CreateRoundBox(name, parent, level)
end

function Kit:CreateGlassBox(name, parent, level)
    local box = L:CreateGlassBox(name, parent, level)
    self.glassBoxes = self.glassBoxes or {}
    self.glassBoxes[#self.glassBoxes + 1] = box
    box:SetAccent(self:AccentRGB())
    return box
end

function Kit:ApplyStretch(control, percent, originX, originY)
    L:ApplyStretch(control, percent, originX, originY)
end

function Kit:RegisterFeature(feature)
    self.features[#self.features + 1] = feature
    local owned, seen = {}, {}
    for i = 1, #self.pendingKeys do
        local entry = self.pendingKeys[i]
        if not seen[entry.key] then
            seen[entry.key] = true
            owned[#owned + 1] = entry
        end
    end
    if type(feature.defaults) == "table" then
        for key, value in pairs(feature.defaults) do
            self.defaults[key] = value
            if not seen[key] then
                seen[key] = true
                owned[#owned + 1] = { key = key }
            end
        end
    end
    feature.savedKeys = owned
    self.pendingKeys = {}
    if type(feature.charDefaults) == "table" then
        for key, value in pairs(feature.charDefaults) do
            self.charDefaults[key] = value
        end
    end
end

local pendingErrors = {}
local playerActive = false

local function FlushErrors()
    playerActive = true
    for i = 1, #pendingErrors do L:Chat(pendingErrors[i]) end
    pendingErrors = {}
end

EVENT_MANAGER:RegisterForEvent("LibUser562_FeatureErrors", EVENT_PLAYER_ACTIVATED, function()
    EVENT_MANAGER:UnregisterForEvent("LibUser562_FeatureErrors", EVENT_PLAYER_ACTIVATED)
    FlushErrors()
end)

function Kit:FeatureName(feature)
    if type(feature.featureName) == "string" and feature.featureName ~= "" then return feature.featureName end
    for key, value in pairs(self) do
        if value == feature and type(key) == "string" then
            return (key:gsub("(%l)(%u)", "%1 %2"))
        end
    end
    return "A feature"
end

function Kit:ReportFeatureError(feature, err)
    self.featureErrors = self.featureErrors or {}
    if self.featureErrors[feature] then return end
    self.featureErrors[feature] = tostring(err)
    local text = self:ChatPrefix() .. L.Warning(self:FeatureName(feature) .. " didn't load.")
        .. " Type " .. L.Colored(self:ChatTagHex(), "/ru") .. " to reload. Still broken? Let the author know."
    if playerActive then
        L:Chat(text)
    else
        pendingErrors[#pendingErrors + 1] = text
    end
end

function Kit:CallFeatures(method, ...)
    for _, feature in ipairs(self.features) do
        if type(feature[method]) == "function" then
            local ok, err = pcall(feature[method], feature, ...)
            if not ok then pcall(self.ReportFeatureError, self, feature, err) end
        end
    end
end

function Kit:NewScope(charKey, legacyKey)
    return L:NewScope(self, charKey, legacyKey)
end

function Kit:CharacterOption(scope, group, onChange)
    local addon = self
    return {
        type    = "toggle",
        name    = "Character Settings",
        tooltip = L.CHARACTER_SETTINGS_TIP .. "\n\n" .. self:DefaultTip("Off"),
        getFunc = function() return scope:UsesCharacter(group) end,
        setFunc = function(val)
            scope:SetUsesCharacter(group, val)
            if onChange then onChange() end
            local panel = addon.settingsPanel
            if panel and panel.Refresh then panel:Refresh() end
        end,
    }
end

function Kit:SavedTip(scope, group)
    if scope:UsesCharacter(group) then return L.SAVED_CHARACTER_TIP end
    return L.SAVED_ACCOUNT_TIP
end

function Kit:PanelCall(method)
    local panel = self.settingsPanel
    if panel and panel[method] then panel[method](panel) end
end

function Kit:ResetSettings()
    if not self.savedVariables then return end
    local skip = {}
    for _, feature in ipairs(self.features) do
        if type(feature.ResetSkipKeys) == "function" then
            local ok, keys = pcall(feature.ResetSkipKeys, feature)
            if ok and type(keys) == "table" then
                for i = 1, #keys do skip[keys[i]] = true end
            end
        end
    end
    for key, value in pairs(self.defaults) do
        if not skip[key] then self.savedVariables[key] = CopyValue(value) end
    end
    self.savedVariables.settingsLastPage = nil
    self:CallFeatures("OnReset")
    self:PanelCall("ApplyTextSize")
    self:PanelCall("ApplyFont")
    self:PanelCall("ApplyOpacity")
    self:ApplyAccent()
end

--------------------------------------------------
-- Accent
--------------------------------------------------
local function HexToRGB(hex)
    hex = tostring(hex or "")
    local r, g, b = tonumber(hex:sub(1, 2), 16), tonumber(hex:sub(3, 4), 16), tonumber(hex:sub(5, 6), 16)
    if not (r and g and b) then return nil end
    return r / 255, g / 255, b / 255
end

function Kit:AccentRGB()
    local r, g, b = HexToRGB(self:AccentHex())
    if not r then return 1, 1, 1 end
    return r, g, b
end

function Kit:ApplyAccent()
    self:PanelCall("ApplyAccent")
    local boxes = self.glassBoxes
    if not boxes then return end
    local r, g, b = self:AccentRGB()
    for i = 1, #boxes do boxes[i]:SetAccent(r, g, b) end
end

function Kit:MenuAccentRGB()
    local sv = self.savedVariables
    if not sv then return nil end
    if sv.settingsHighlight == "Default" and type(self.brandColor) == "string" and self.brandColor ~= "" then
        return HexToRGB(self.brandColor)
    end
    if sv.settingsHighlight ~= "Custom" then return nil end
    local c = sv.settingsHighlightColor
    if type(c) ~= "table" then return nil end
    return c.r or 1, c.g or 1, c.b or 1
end

function Kit:MigrateAccentDefault()
    local sv = self.savedVariables
    if not sv or sv.settingsAccentDefault then return end
    local r, g, b = HexToRGB(self.brandColor)
    local c = sv.settingsHighlightColor
    if r and sv.settingsHighlight == "Custom" and type(c) == "table"
        and zo_round((c.r or 0) * 255) == zo_round(r * 255)
        and zo_round((c.g or 0) * 255) == zo_round(g * 255)
        and zo_round((c.b or 0) * 255) == zo_round(b * 255) then
        sv.settingsHighlight = "Default"
    end
    sv.settingsAccentDefault = true
end

--------------------------------------------------
-- Shared
--------------------------------------------------
P.Kit = Kit
