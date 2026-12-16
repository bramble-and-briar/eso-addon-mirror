local ME = AllinOne
local VerticalBuffsDebuffs = ME.BuffsDebuffs
local Shared = VerticalBuffsDebuffs.share

--------------------------------------------------
-- Settings Window
--------------------------------------------------
local function LayoutTip()
    if VerticalBuffsDebuffs.profileVars and VerticalBuffsDebuffs:UsesCharacterSettings() then
        return ME.SAVED_CHARACTER_TIP
    end
    return ME.SAVED_ACCOUNT_TIP
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function VerticalBuffsDebuffs:PanelMenu(isDebuff)
    local prefix  = isDebuff and "debuff" or "buff"
    local size    = prefix .. "Size"
    local cap     = prefix .. "Cap"
    local shown   = isDebuff and "showDebuffs" or "showBuffs"
    local text    = isDebuff and "showDebuffText" or "showBuffText"
    local preview = isDebuff and "previewDebuffs" or "previewBuffs"
    local noun    = isDebuff and "debuff" or "buff"

    local Nouns = isDebuff and "Debuffs" or "Buffs"
    local nouns = isDebuff and "debuffs" or "buffs"

    local function IsOff()
        return not self.savedVariables[shown]
    end

    return {
        type    = "submenu",
        name    = isDebuff and "|cFF3333Debuffs|r" or "|c33FF33Buffs|r",
        icon    = Shared.ICON_CATEGORY,
        tooltip = function()
            return "Lists your " .. nouns .. " with a minute or less left, each with a timer.\n\n" .. LayoutTip()
        end,
        options = {
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = self.layoutDefaults[shown],
                tooltip = "Lists your " .. nouns .. " with a minute or less left on screen, each with a timer.\n\n" .. ME:DefaultTip("No"),
                getFunc = function() return self.savedVariables[shown] end,
                setFunc = function(val)
                    self.savedVariables[shown] = val
                    if not val then self[preview] = false end
                    self:RefreshDisplay()
                end,
            },
            {
                type     = "toggle",
                name     = "Preview",
                tooltip  = AllinOne:PreviewTip("your " .. nouns),
                disabled = IsOff,
                getFunc  = function() return self[preview] == true end,
                setFunc  = function(val)
                    self[preview] = val
                    self:RefreshDisplay()
                end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = AllinOne:MoveTip(),
                disabled   = IsOff,
                func       = function() self:StartMove(isDebuff) end,
            },
            {
                type    = "toggle",
                name    = "Show Names",
                preset  = "SHOW_HIDE",
                default = self.layoutDefaults[text],
                tooltip = "Shows each " .. noun .. "'s name next to its icon.\n\n" .. ME:DefaultTip("Show"),
                getFunc = function() return self.savedVariables[text] end,
                setFunc = function(val)
                    self.savedVariables[text] = val
                    self:RefreshDisplay()
                end,
            },
            {
                type    = "slider",
                name    = "Size",
                min     = Shared.SIZE_MIN, max = Shared.SIZE_MAX, step = 1,
                default = self.layoutDefaults[size],
                tooltip = "How big the " .. noun .. " icons are.\n\n" .. AllinOne:DefaultTip(self.layoutDefaults[size]),
                getFunc = function() return self.savedVariables[size] end,
                setFunc = function(val)
                    self.savedVariables[size] = val
                    self:RefreshDisplay()
                end,
            },
            {
                type    = "dropdown",
                name    = "Max Shown",
                choices = self.capChoices,
                default = 0,
                tooltip = "The most " .. nouns .. " it lists at once. Any past that are hidden.\n" .. ME:Bullets({
                    "All: no limit",
                    "5, 10, 15 or 20: at most that many",
                }) .. "\n\n" .. ME:DefaultTip("All"),
                getFunc = function() return self.savedVariables[cap] end,
                setFunc = function(val)
                    self.savedVariables[cap] = val
                    self:RefreshDisplay()
                end,
            },
        },
    }
end

function VerticalBuffsDebuffs:GetPreviewControls()
    local controls = {}
    if self.buffPanel then controls[#controls + 1] = self.buffPanel end
    if self.debuffPanel then controls[#controls + 1] = self.debuffPanel end
    return controls
end

function VerticalBuffsDebuffs:GetOptions()
    return {
        {
            type    = "submenu",
            name    = "Buffs & Debuffs",
            tooltip = function()
                return "Lists your buffs and debuffs with a minute or less left, each with a timer.\n\n"
                    .. Shared.OLD_ADDON_TIP .. "\n\n" .. LayoutTip()
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = ME.CHARACTER_SETTINGS_TIP .. "\n\n" .. ME:DefaultTip("Off"),
                    getFunc = function() return self:UsesCharacterSettings() end,
                    setFunc = function(val) self:SetUseCharacterSettings(val) end,
                },
                self:PanelMenu(false),
                self:PanelMenu(true),
            },
        },
    }
end

ME:RegisterFeature(VerticalBuffsDebuffs)
