NProgress = NProgress or {}

local Util = {}

local DEFAULT_FONT = "EsoUI/Common/Fonts/FTN57.slug"
local FONT_CHOICES = {
    "EsoUI/Common/Fonts/FTN47.slug",
    DEFAULT_FONT,
    "EsoUI/Common/Fonts/FTN87.slug",
    "EsoUI/Common/Fonts/Univers67.slug",
    "EsoUI/Common/Fonts/Univers57.slug",
    "EsoUI/Common/Fonts/ProseAntiquePSMT.slug",
    "EsoUI/Common/Fonts/Handwritten_Bold.slug",
}
local FONT_CHOICE_NAMES = NProgress.Lexicon.LocalizedList({
    "common.font.gamepad_light",
    "common.font.gamepad_medium",
    "common.font.gamepad_bold",
    "common.font.keyboard_bold",
    "common.font.keyboard_medium",
    "common.font.antique",
    "common.font.handwritten",
})
local LOCALE_FONT_OVERRIDES = {
    ru = {
        default = "EsoUI/Common/Fonts/Univers57Cyrillic-Condensed.slug",
        ["EsoUI/Common/Fonts/FTN87.slug"] = "EsoUI/Common/Fonts/Univers67Cyrillic-CondensedBold.slug",
        ["EsoUI/Common/Fonts/Univers67.slug"] = "EsoUI/Common/Fonts/Univers67Cyrillic-CondensedBold.slug",
        ["EsoUI/Common/Fonts/ProseAntiquePSMT.slug"] = "EsoUI/Common/Fonts/ProseAntiquePSMTCyrillic.slug",
        ["EsoUI/Common/Fonts/Handwritten_Bold.slug"] = "EsoUI/Common/Fonts/HandwrittenCyrillic_Bold.slug",
    },
    jp = {
        default = "EsoUI/Common/Fonts/ESO_FWNTLGUDC70-DB.slug",
        ["EsoUI/Common/Fonts/ProseAntiquePSMT.slug"] = "EsoUI/Common/Fonts/ESO_KafuPenji-M.slug",
        ["EsoUI/Common/Fonts/Handwritten_Bold.slug"] = "EsoUI/Common/Fonts/ESO_KafuPenji-M.slug",
    },
    zh = {
        default = "EsoUI/Common/Fonts/MYingHeiPRC-W5.slug",
        ["EsoUI/Common/Fonts/ProseAntiquePSMT.slug"] = "EsoUI/Common/Fonts/MYoyoPRC-Medium.slug",
        ["EsoUI/Common/Fonts/Handwritten_Bold.slug"] = "EsoUI/Common/Fonts/MYoyoPRC-Medium.slug",
    },
}
local VALID_FONTS = {}
for _, font in ipairs(FONT_CHOICES) do
    VALID_FONTS[font] = true
end

function Util.Clamp(value, minValue, maxValue)
    value = tonumber(value) or minValue

    if zo_clamp then
        return zo_clamp(value, minValue, maxValue)
    end

    if value < minValue then
        return minValue
    end

    if value > maxValue then
        return maxValue
    end

    return value
end

function Util.Round(value)
    value = tonumber(value) or 0

    if zo_round then
        return zo_round(value)
    end

    return math.floor(value + 0.5)
end

function Util.IsNonEmptyString(value)
    return type(value) == "string" and value ~= ""
end

function Util.GetLanguage()
    return NProgress.Lexicon and NProgress.Lexicon.GetLanguage() or "en"
end

function Util.Lower(value)
    local text = tostring(value or "")
    return zo_strlower and zo_strlower(text) or string.lower(text)
end

function Util.GetConsolePlatform()
    local serviceType = GetPlatformServiceType and GetPlatformServiceType() or nil
    if serviceType == nil then return "?" end
    if serviceType == PLATFORM_SERVICE_TYPE_XBL then
        return "XBOX"
    end

    if serviceType == PLATFORM_SERVICE_TYPE_PSN then
        return "PS"
    end

    if serviceType == PLATFORM_SERVICE_TYPE_ZOS
        or serviceType == PLATFORM_SERVICE_TYPE_STEAM
        or serviceType == PLATFORM_SERVICE_TYPE_EPIC
        or serviceType == PLATFORM_SERVICE_TYPE_DMM then
        return "PC"
    end

    return "?"
end

function Util.GetMegaserverName()
    if GetWorldName then
        local worldName = GetWorldName()
        if Util.IsNonEmptyString(worldName) then
            return worldName
        end
    end

    return NProgress.L("common.unknown_value")
end

function Util.GetArchiveGroupName(groupKey)
    local duo = groupKey == "duo"
    local stringId = SI_ENDLESSDUNGEONGROUPTYPE0
    if duo then stringId = SI_ENDLESSDUNGEONGROUPTYPE1 end
    local name = stringId and GetString and GetString(stringId)
    if Util.IsNonEmptyString(name) then return name end
    if duo then return NProgress.L("features.progress_infinite_archive.duo") end
    return NProgress.L("features.progress_infinite_archive.solo")
end

function Util.GetDefaultFont()
    return DEFAULT_FONT
end

function Util.GetFontChoices()
    return FONT_CHOICES
end

function Util.GetFontChoiceNames()
    return FONT_CHOICE_NAMES
end

function Util.IsFontChoice(value)
    return VALID_FONTS[value] == true
end

function Util.ResolveFont(font)
    local localeFonts = LOCALE_FONT_OVERRIDES[Util.GetLanguage()]
    return localeFonts and (localeFonts[font] or localeFonts.default) or font
end

function Util.CreateFontString(font, size, fallbackFont)
    if ZO_CreateFontString then
        local fontStyle = FONT_STYLE_SOFT_SHADOW_THIN or FONT_STYLE_SHADOW or 1
        return ZO_CreateFontString(Util.ResolveFont(font), size, fontStyle)
    end

    return fallbackFont or "ZoFontGamepad34"
end

NProgress.Util = Util
