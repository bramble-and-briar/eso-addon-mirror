local ME = AllinOne
local Gear = {}
ME.Gear = Gear
Gear.share = {}
local Shared = Gear.share

--------------------------------------------------
-- Config
--------------------------------------------------
local SUBMENU_ICON  = "EsoUI/Art/Addons/Gamepad/gp_mod_listing_category_characterProgression.dds"
Shared.ICON_SIZE     = 40
Shared.DETAILS_ICON  = 96
Shared.EMPTY_COLOR   = "8C8C8C"
Shared.WEIGHT_NAMES  = {
    [ARMORTYPE_LIGHT]  = "Light",
    [ARMORTYPE_MEDIUM] = "Medium",
    [ARMORTYPE_HEAVY]  = "Heavy",
}
Shared.TITLE_TEXT    = "Equipped Sets"
Shared.REFRESH_MS    = 100
Shared.MOVE_SPEED    = 500
Shared.SCALE_SPEED   = 10
Shared.SIZE_MIN      = 16
Shared.SIZE_MAX      = 48
Shared.BOX_PAD_X     = 0.4
Shared.BOX_PAD_Y     = 0.2
Shared.BOX_CORNER    = 0.35
Shared.CARE_NAME     = ME.name .. "_GearCare"
Shared.CARE_SOON_MS  = 500
Shared.CARE_WAIT_MS  = 3000
Shared.CARE_CHECK_MS = 1000

Gear.charDefaults = {
    gearUseCharacter = false,
}

Gear.defaults = {
    gearShow          = false,
    gearTitle         = true,
    gearHidePvP       = true,
    gearFont          = "EsoUI/Common/Fonts/FTN57.otf",
    gearSize          = 24,
    gearStretch       = 100,
    gearCompleteStyle = "Alliance",
    gearCompleteColor = { r = 1, g = 1, b = 1, a = 1 },
    gearPartialStyle  = "Custom",
    gearPartialColor  = { r = 0.7, g = 0.7, b = 0.7, a = 1 },
    gearPosX          = 60,
    gearPosY          = 520,
    gearBackground        = true,
    gearBackgroundOpacity = 100,
    gearAutoRepair        = false,
    gearRepairBelow       = 10,
    gearMerchantRepair    = false,
    gearAutoCharge        = false,
    gearChargeBelow       = 10,
    gearAutoBind          = false,
    gearLogRepair         = true,
    gearLogCharge         = true,
    gearLogBind           = true,
}

Gear.logChoices = {
    { name = "Repairs", value = "repair" },
    { name = "Charges", value = "charge" },
    { name = "Binds",   value = "bind"   },
}

Shared.LOG_KEYS = { repair = "gearLogRepair", charge = "gearLogCharge", bind = "gearLogBind" }

Shared.WEAPON_SLOTS = {
    EQUIP_SLOT_MAIN_HAND,
    EQUIP_SLOT_OFF_HAND,
    EQUIP_SLOT_BACKUP_MAIN,
    EQUIP_SLOT_BACKUP_OFF,
}

Shared.ARMOR = {
    { slot = EQUIP_SLOT_HEAD,      label = "Head"      },
    { slot = EQUIP_SLOT_SHOULDERS, label = "Shoulders" },
    { slot = EQUIP_SLOT_CHEST,     label = "Chest"     },
    { slot = EQUIP_SLOT_HAND,      label = "Hands"     },
    { slot = EQUIP_SLOT_WAIST,     label = "Waist"     },
    { slot = EQUIP_SLOT_LEGS,      label = "Legs"      },
    { slot = EQUIP_SLOT_FEET,      label = "Feet"      },
}

Shared.JEWELRY = {
    { slot = EQUIP_SLOT_NECK,  label = "Neck" },
    { slot = EQUIP_SLOT_RING1, label = "Ring" },
    { slot = EQUIP_SLOT_RING2, label = "Ring" },
}

Shared.FRONT = {
    { slot = EQUIP_SLOT_MAIN_HAND, label = "Main Hand", weapon = true },
    { slot = EQUIP_SLOT_OFF_HAND,  label = "Off Hand",  weapon = true },
    { slot = EQUIP_SLOT_POISON,    label = "Poison",    poison = true },
}

Shared.BACK = {
    { slot = EQUIP_SLOT_BACKUP_MAIN,   label = "Main Hand", weapon = true },
    { slot = EQUIP_SLOT_BACKUP_OFF,    label = "Off Hand",  weapon = true },
    { slot = EQUIP_SLOT_BACKUP_POISON, label = "Poison",    poison = true },
}

Gear.dirty   = true
Gear.preview = false
Gear.moving  = false

Shared.rows       = {}
Shared.lines      = {}
Shared.pending    = false
Shared.careWatch  = false
Shared.careQueued = false
Shared.careWait   = {}

--------------------------------------------------
-- Helpers
--------------------------------------------------
local charFilled = false

local function CharSettings()
    local cv = ME.charVariables
    if not cv then return nil end
    if type(cv.gearCharSettings) ~= "table" then cv.gearCharSettings = {} end
    local settings = cv.gearCharSettings
    if not settings.seeded then
        local account = ME.savedVariables
        for key, value in pairs(Gear.defaults) do
            local current = account and account[key]
            if current == nil then current = value end
            settings[key] = current
        end
        settings.seeded = true
        charFilled = true
    elseif not charFilled then
        for key, value in pairs(Gear.defaults) do
            if settings[key] == nil then settings[key] = value end
        end
        charFilled = true
    end
    return settings
end

function Gear:UsesCharacterSettings()
    return ME.charVariables ~= nil and ME.charVariables.gearUseCharacter == true
end

local CARE_KEYS = {
    gearAutoRepair     = true,
    gearRepairBelow    = true,
    gearMerchantRepair = true,
    gearAutoCharge     = true,
    gearChargeBelow    = true,
    gearAutoBind       = true,
    gearLogRepair      = true,
    gearLogCharge      = true,
    gearLogBind        = true,
}

local careScope = ME:NewScope("gearCareCharSettings")
do
    local careDefaults = {}
    for key in pairs(CARE_KEYS) do careDefaults[key] = Gear.defaults[key] end
    careScope:AddDefaults(careDefaults, "gearCare")
end

local function BaseSV()
    if Gear:UsesCharacterSettings() then
        return CharSettings() or ME.savedVariables
    end
    return ME.savedVariables
end

local settingsProxy = setmetatable({}, {
    __index = function(_, key)
        if CARE_KEYS[key] then return careScope:Settings()[key] end
        return BaseSV()[key]
    end,
    __newindex = function(_, key, value)
        if CARE_KEYS[key] then
            careScope:Settings()[key] = value
        else
            BaseSV()[key] = value
        end
    end,
})

function Shared.SV()
    return settingsProxy
end

local function MigrateCare()
    local cv = ME.charVariables
    if not cv or cv.gearCareCharSettingsScopes ~= nil then return end
    if cv.gearUseCharacter == true and type(cv.gearCharSettings) == "table" then
        careScope:SetUsesCharacter("gearCare", true)
        local settings = careScope:CharTable()
        for key in pairs(CARE_KEYS) do
            if cv.gearCharSettings[key] ~= nil then settings[key] = cv.gearCharSettings[key] end
        end
    else
        careScope:Flags()
    end
end

local function SavedTip()
    if Gear:UsesCharacterSettings() then return ME.SAVED_CHARACTER_TIP end
    return ME.SAVED_ACCOUNT_TIP
end

function Shared.WornLink(slot)
    local link = GetItemLink(BAG_WORN, slot, LINK_STYLE_DEFAULT)
    if type(link) ~= "string" or link == "" then return nil end
    return link
end

function Shared.CleanName(text)
    if type(text) ~= "string" or text == "" then return "" end
    return zo_strformat("<<1>>", text)
end

function Shared.QualityName(link)
    local name = zo_strformat("<<t:1>>", GetItemLinkName(link))
    local color = GetItemQualityColor and GetItemQualityColor(GetItemLinkDisplayQuality(link))
    if color then name = color:Colorize(name) end
    return name
end

function Shared.IsTwoHanded(slot)
    local link = Shared.WornLink(slot)
    return link ~= nil and GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND
end

function Shared.StyleColor(style, custom)
    if style == "Custom" and type(custom) == "table" then
        return custom.r or 1, custom.g or 1, custom.b or 1
    end
    local color = GetAllianceColor(GetUnitAlliance("player"))
    if color then return color:UnpackRGB() end
    return 1, 1, 1
end

function Shared.RowFont()
    local sv = Shared.SV()
    return string.format("%s|%d|soft-shadow-thick", sv.gearFont, sv.gearSize)
end

local function SampleFont()
    return string.format("%s|40|outline", Shared.SV().gearFont)
end

local function SampleLine(complete)
    for i = 1, #Shared.lines do
        local line = Shared.lines[i]
        if line.complete == complete then
            local text = "(" .. line.count .. "/" .. line.max .. ") " .. line.name
            if line.tag then text = text .. ", " .. line.tag end
            return text
        end
    end
    if complete then return "(5/5) Example Set" end
    return "(3/5) Example Set"
end

function Shared.RefreshPanelPages()
    Gear.dirty = true
    local panel = ME.settingsPanel
    if panel and panel.RefreshPages then panel:RefreshPages() end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function Gear:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
end

function Gear:SettingOptions()
    if self.settingOptions then return self.settingOptions end
    local defaults = self.defaults

    local function IsOff() return not Shared.SV().gearShow end

    local equippedSets = {
        {
            type    = "toggle",
            name    = "Character Settings",
            tooltip = AllinOne.CHARACTER_SETTINGS_TIP,
            getFunc = function() return Gear:UsesCharacterSettings() end,
            setFunc = function(val) Gear:SetUseCharacterSettings(val) end,
        },
        {
            type    = "toggle",
            name    = "Enabled",
            preset  = "YES_NO",
            default = defaults.gearShow,
            tooltip = "Shows your equipped sets on screen, with how many pieces of each you're wearing.",
            getFunc = function() return Shared.SV().gearShow end,
            setFunc = function(val)
                Shared.SV().gearShow = val
                if not val and Gear.preview then Gear:SetPreview(false) end
                Gear:UpdateVisibility()
            end,
        },
        {
            type     = "toggle",
            name     = "Preview",
            tooltip  = AllinOne:PreviewTip("your sets"),
            disabled = IsOff,
            getFunc  = function() return Gear.preview end,
            setFunc  = function(val) Gear:SetPreview(val) end,
        },
        {
            type       = "button",
            name       = "Move / Scale",
            buttonText = "Move / Scale",
            tooltip    = AllinOne:MoveTip(),
            disabled   = IsOff,
            func       = function() Gear:StartMove() end,
        },
        {
            type     = "toggle",
            name     = "Hide in PvP",
            preset   = "YES_NO",
            default  = defaults.gearHidePvP,
            tooltip  = "Hides your equipped sets in:\n" .. ME:Bullets({ "Cyrodiil", "Imperial City", "Battlegrounds" })
                .. "\n\n" .. ME:DefaultTip("Yes"),
            disabled = IsOff,
            getFunc  = function() return Shared.SV().gearHidePvP end,
            setFunc  = function(val)
                Shared.SV().gearHidePvP = val
                Gear:UpdateVisibility()
            end,
        },
        {
            type     = "submenu",
            name     = "Appearance",
            tooltip  = "Changes how your sets look:\n" .. ME:Bullets({ "Title", "Font", "Colors", "Background" }),
            disabled = IsOff,
            options  = {
                {
                    type    = "toggle",
                    name    = "Title",
                    preset  = "YES_NO",
                    default = defaults.gearTitle,
                    tooltip = "Shows \"" .. Shared.TITLE_TEXT .. "\" above your sets.",
                    getFunc = function() return Shared.SV().gearTitle end,
                    setFunc = function(val)
                        Shared.SV().gearTitle = val
                        Gear:Render()
                        Gear:UpdateVisibility()
                    end,
                },
                ME:FontOption({
                    default = defaults.gearFont,
                    sample  = function() return Shared.TITLE_TEXT, SampleFont(), 1, 1, 1 end,
                    getFunc = function() return Shared.SV().gearFont end,
                    setFunc = function(val)
                        Shared.SV().gearFont = val
                        Gear:Render()
                    end,
                }),
                {
                    type         = "stylecolor",
                    name         = ME.RainbowText("Complete Color"),
                    choices      = { "Alliance", "Custom" },
                    customValue  = "Custom",
                    default      = defaults.gearCompleteStyle,
                    colorDefault = { r = 1, g = 1, b = 1 },
                    details      = function()
                        if Shared.SV().gearCompleteStyle == "Custom" then
                            return "Complete sets use the color you pick."
                        end
                        return "Complete sets use your alliance color."
                    end,
                    sample   = function()
                        local sv = Shared.SV()
                        local r, g, b = Shared.StyleColor(sv.gearCompleteStyle, sv.gearCompleteColor)
                        return SampleLine(true), SampleFont(), r, g, b
                    end,
                    getFunc  = function() return Shared.SV().gearCompleteStyle end,
                    setFunc  = function(val)
                        Shared.SV().gearCompleteStyle = val
                        Gear:Render()
                    end,
                    getColor = function()
                        local c = Shared.SV().gearCompleteColor
                        if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                        return 1, 1, 1
                    end,
                    setColor = function(r, g, b)
                        Shared.SV().gearCompleteColor = { r = r, g = g, b = b, a = 1 }
                        Gear:Render()
                    end,
                },
                {
                    type         = "stylecolor",
                    name         = ME.RainbowText("Incomplete Color"),
                    choices      = { "Alliance", "Custom" },
                    customValue  = "Custom",
                    default      = defaults.gearPartialStyle,
                    colorDefault = { r = 0.7, g = 0.7, b = 0.7 },
                    details      = function()
                        if Shared.SV().gearPartialStyle == "Custom" then
                            return "Incomplete sets use the color you pick."
                        end
                        return "Incomplete sets use your alliance color."
                    end,
                    sample   = function()
                        local sv = Shared.SV()
                        local r, g, b = Shared.StyleColor(sv.gearPartialStyle, sv.gearPartialColor)
                        return SampleLine(false), SampleFont(), r, g, b
                    end,
                    getFunc  = function() return Shared.SV().gearPartialStyle end,
                    setFunc  = function(val)
                        Shared.SV().gearPartialStyle = val
                        Gear:Render()
                    end,
                    getColor = function()
                        local c = Shared.SV().gearPartialColor
                        if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                        return 0.7, 0.7, 0.7
                    end,
                    setColor = function(r, g, b)
                        Shared.SV().gearPartialColor = { r = r, g = g, b = b, a = 1 }
                        Gear:Render()
                    end,
                },
                ME:BackgroundOption({
                    default = defaults.gearBackground,
                    what    = "your sets",
                    plural  = true,
                    getFunc = function() return Shared.SV().gearBackground end,
                    setFunc = function(val)
                        Shared.SV().gearBackground = val
                        Gear:Render()
                    end,
                }),
                ME:BackgroundOpacityOption({
                    default  = defaults.gearBackgroundOpacity,
                    disabled = function() return not Shared.SV().gearBackground end,
                    getFunc  = function() return Shared.SV().gearBackgroundOpacity end,
                    setFunc  = function(val)
                        Shared.SV().gearBackgroundOpacity = val
                        Gear:Render()
                    end,
                }),
            },
        },
    }

    self.settingOptions = {
        {
            type    = "submenu",
            name    = "Equipped Sets",
            tooltip = function()
                return "Shows your equipped sets on screen.\n\n" .. SavedTip()
            end,
            options = equippedSets,
        },
        {
            type     = "submenu",
            name     = "Maintenance",
            tooltip  = function()
                return "Keeps your gear:\n" .. ME:Bullets({ "Repaired", "Charged", "Bound" })
                    .. "\n\n" .. ME:SavedTip(careScope, "gearCare")
            end,
            options  = {
                ME:CharacterOption(careScope, "gearCare", function() Gear:RefreshCare() end),
                { type = "header", name = "Repair" },
                {
                    type    = "toggle",
                    name    = "Auto Repair",
                    preset  = "YES_NO",
                    default = defaults.gearAutoRepair,
                    tooltip = "Repairs your gear with a repair kit when a piece drops to your " .. ME:TipName("Repair Below") .. " amount.\n"
                           .. ME:Bullets({
                               "Uses regular kits first",
                               "Uses a Crown Repair Kit only when you're out of regular ones",
                           })
                           .. "\n\nWaits until you're out of combat.",
                    getFunc = function() return Shared.SV().gearAutoRepair end,
                    setFunc = function(val)
                        Shared.SV().gearAutoRepair = val
                        Gear:RefreshCare()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Repair Below",
                    min      = 1, max = 99, step = 1,
                    default  = defaults.gearRepairBelow,
                    tooltip  = AllinOne:DefaultTip(defaults.gearRepairBelow),
                    details  = function()
                        return "Repairs a piece when its durability drops to " .. Shared.SV().gearRepairBelow .. "% or lower."
                    end,
                    disabled = function() return not Shared.SV().gearAutoRepair end,
                    getFunc  = function() return Shared.SV().gearRepairBelow end,
                    setFunc  = function(val)
                        Shared.SV().gearRepairBelow = val
                        Gear:CareSoon()
                    end,
                },
                {
                    type    = "toggle",
                    name    = "Repair at Merchants",
                    preset  = "YES_NO",
                    default = defaults.gearMerchantRepair,
                    tooltip = "Repairs all your gear when you talk to a merchant, as long as you have enough gold.",
                    getFunc = function() return Shared.SV().gearMerchantRepair end,
                    setFunc = function(val)
                        Shared.SV().gearMerchantRepair = val
                        Gear:RefreshCare()
                    end,
                },
                { type = "header", name = "Weapon Charge" },
                {
                    type    = "toggle",
                    name    = "Auto Charge",
                    preset  = "YES_NO",
                    default = defaults.gearAutoCharge,
                    tooltip = "Recharges your weapons with a filled soul gem when their charge drops to your " .. ME:TipName("Charge Below") .. " amount.\n"
                           .. ME:Bullets({
                               "Uses regular soul gems first",
                               "Uses Crown soul gems only when you're out of regular ones",
                           }),
                    getFunc = function() return Shared.SV().gearAutoCharge end,
                    setFunc = function(val)
                        Shared.SV().gearAutoCharge = val
                        Gear:RefreshCare()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Charge Below",
                    min      = 1, max = 99, step = 1,
                    default  = defaults.gearChargeBelow,
                    tooltip  = AllinOne:DefaultTip(defaults.gearChargeBelow),
                    details  = function()
                        return "Recharges a weapon when its charge drops to " .. Shared.SV().gearChargeBelow .. "% or lower."
                    end,
                    disabled = function() return not Shared.SV().gearAutoCharge end,
                    getFunc  = function() return Shared.SV().gearChargeBelow end,
                    setFunc  = function(val)
                        Shared.SV().gearChargeBelow = val
                        Gear:CareSoon()
                    end,
                },
                { type = "header", name = "Other" },
                {
                    type    = "toggle",
                    name    = "Auto Bind",
                    preset  = "YES_NO",
                    default = defaults.gearAutoBind,
                    tooltip = "Binds new set pieces you haven't collected yet, so they're added to your Set Collection.\n\n"
                           .. "Type " .. ME:TipName("/bindall") .. " in chat to bind the ones already in your bags.",
                    getFunc = function() return Shared.SV().gearAutoBind end,
                    setFunc = function(val)
                        Shared.SV().gearAutoBind = val
                        Gear:RefreshCare()
                    end,
                },
                {
                    type     = "checklist",
                    name     = "Show in Chat",
                    choices  = Gear.logChoices,
                    default  = { "repair", "charge", "bind" },
                    tooltip  = "Tells you in chat when something is:\n" .. ME:Bullets({ "Repaired", "Charged", "Bound" }),
                    disabled = function()
                        local sv = Shared.SV()
                        return not (sv.gearAutoRepair or sv.gearMerchantRepair or sv.gearAutoCharge or sv.gearAutoBind)
                    end,
                    getFunc  = function()
                        local sv = Shared.SV()
                        local values = {}
                        for i = 1, #Gear.logChoices do
                            local value = Gear.logChoices[i].value
                            if sv[Shared.LOG_KEYS[value]] then values[#values + 1] = value end
                        end
                        return values
                    end,
                    setFunc  = function(values)
                        local sv = Shared.SV()
                        local set = {}
                        if type(values) == "table" then
                            for i = 1, #values do set[values[i]] = true end
                        end
                        for value, key in pairs(Shared.LOG_KEYS) do
                            sv[key] = set[value] == true
                        end
                    end,
                },
            },
        },
    }
    return self.settingOptions
end

function Gear:EquippedOptions()
    local options = {}
    Shared.AddSection(options, "Armor", Shared.ARMOR)
    Shared.AddSection(options, "Jewelry", Shared.JEWELRY)
    Shared.AddSection(options, "Front Bar", Shared.FRONT)
    Shared.AddSection(options, "Back Bar", Shared.BACK)
    return options
end

function Gear:BuildPageOptions()
    local options = {}
    local settings = self:SettingOptions()
    for i = 1, #settings do options[#options + 1] = settings[i] end
    options[#options + 1] = {
        type    = "submenu",
        name    = "Equipped Items",
        tooltip = "Everything you have equipped right now.\n\nHighlight an item to see its details.",
        options = function() return Gear:EquippedOptions() end,
    }
    self.pageOptions = options
    self.dirty = false
    return options
end

function Gear:PageOptions()
    if self.dirty or not self.pageOptions then
        return self:BuildPageOptions()
    end
    return self.pageOptions
end

function Gear:GetOptions()
    if not self.submenu then
        self.submenu = {
            type    = "submenu",
            name    = "Gear",
            icon    = SUBMENU_ICON,
            tooltip = ME:Bullets({
                "Shows your equipped sets on screen",
                "Keeps your gear repaired, charged and bound",
                "Lists everything you have equipped",
            }),
            options = function() return Gear:PageOptions() end,
        }
    end
    return { self.submenu }
end

function Gear:OnSettingsState(newState)
    if newState == SCENE_HIDDEN then
        self.dirty = true
        self.pageOptions = nil
        if self.preview then self:SetPreview(false) end
    end
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
local function OnWornChanged()
    Gear:QueueRefresh()
end

function Gear:Init()
    MigrateCare()
    self:CreatePanel()
    self:RegisterScenes()
    self:ApplyPosition()
    local name = ME.name .. "_Gear"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnWornChanged)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ARMORY_BUILD_RESTORE_RESPONSE, function() Gear:QueueRefresh() end)
    self:RefreshCare()
end

function Gear:OnPlayerActivated()
    self.dirty = true
    self:Refresh()
    self:CareSoon()
end

function Gear:SetUseCharacterSettings(value)
    local cv = ME.charVariables
    if not cv then return end
    value = value == true
    if (cv.gearUseCharacter == true) == value then return end
    cv.gearUseCharacter = value
    self:ApplyPosition()
    self:Render()
    self:UpdateVisibility()
    self:RefreshCare()
    Shared.RefreshPanelPages()
end

function Gear:ResetSkipKeys()
    local keys = careScope:ResetSkipKeys()
    if self:UsesCharacterSettings() then
        for key in pairs(self.defaults) do
            if not CARE_KEYS[key] then keys[#keys + 1] = key end
        end
    end
    return keys
end

function Gear:OnReset()
    self.preview = false
    careScope:ResetCharacter()
    if self:UsesCharacterSettings() then
        local settings = CharSettings()
        if settings then
            for key, value in pairs(self.defaults) do
                if type(value) == "table" then
                    local copy = {}
                    for k, v in pairs(value) do copy[k] = v end
                    settings[key] = copy
                else
                    settings[key] = value
                end
            end
            settings.seeded = true
        end
    end
    self:ApplyPosition()
    self:Render()
    self:UpdateVisibility()
    self:RefreshCare()
end

Gear.charTables = { "gearCharSettings" }
