local ME = AllinOne
local MT = ME.Meter
local Shared = MT.share

--------------------------------------------------
-- Settings
--------------------------------------------------
function MT:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
end

local function ColorOption(name, key, tooltip)
    return {
        type    = "colorpicker",
        name    = ME.RainbowText(name),
        default = Shared.SCOPED[key],
        tooltip = tooltip,
        getFunc = function()
            local r, g, b = Shared.ColorOf(Shared.SV()[key], Shared.SCOPED[key])
            return r, g, b, 1
        end,
        setFunc = function(r, g, b)
            Shared.SV()[key] = { r = r, g = g, b = b, a = 1 }
            MT:Render()
        end,
    }
end

function MT:GetOptions()
    local function IsOff() return not Shared.SV().meterShow end

    local function Sample()
        return MT:NameText(Shared.PlayerName()) .. "   " .. Shared.Short(Shared.PREVIEW.dps) .. " DPS", Shared.SampleFont(), 1, 1, 1
    end

    return {
        {
            type    = "submenu",
            name    = "DPS / HPS Meter",
            tooltip = function()
                return "Shows your damage and healing per second during a fight.\n\n" .. ME:SavedTip(Shared.scope, "meter")
            end,
            options = {
                ME:CharacterOption(Shared.scope, "meter", function() MT:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = Shared.SCOPED.meterShow,
                    tooltip = "Shows your DPS and HPS on screen when combat starts.\n\nCounts damage and healing from:\n"
                        .. ME:Bullets({ "You", "Your pets", "Your companion" }),
                    getFunc = function() return Shared.SV().meterShow end,
                    setFunc = function(val)
                        Shared.SV().meterShow = val
                        MT:Refresh()
                    end,
                },
                {
                    type    = "toggle",
                    name    = "Preview",
                    tooltip = ME:PreviewTip("the meter with sample numbers"),
                    getFunc = function() return MT.preview end,
                    setFunc = function(val) MT:SetPreview(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = AllinOne:MoveTip(),
                    func       = function() MT:StartMove() end,
                },
                { type = "header", name = "When It Shows" },
                {
                    type     = "toggle",
                    name     = "Hide in PvP",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.meterHidePvP,
                    tooltip  = "Hides the whole meter in:\n" .. ME:Bullets({ "Cyrodiil", "Imperial City", "Battlegrounds" })
                        .. "\n\n" .. ME:DefaultTip("Yes"),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterHidePvP end,
                    setFunc  = function(val)
                        Shared.SV().meterHidePvP = val
                        MT:UpdateVisibility()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Hide After Combat",
                    min      = 0, max = 60, step = 1,
                    default  = Shared.SCOPED.meterHideAfter,
                    tooltip  = "How many seconds the meter stays on screen after combat ends, so you can read your numbers.\n\n"
                            .. "0 hides it right away.\n\n" .. ME:DefaultTip(Shared.SCOPED.meterHideAfter),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterHideAfter end,
                    setFunc  = function(val) Shared.SV().meterHideAfter = val end,
                },
                { type = "header", name = "What It Shows" },
                {
                    type     = "dropdown",
                    name     = "Solo Shows",
                    tooltip  = "What the meter shows for you when you're solo or " .. ME:TipName("Show Group") .. " is off.\n\n" .. ME:DefaultTip("Auto"),
                    details  = ME:Bullets({
                                "Auto: your DPS, or your HPS when your raw healing is higher than your damage",
                                "DPS: always your DPS",
                                "HPS: always your HPS",
                                "Both: your DPS and HPS",
                            }) .. "\n\nHPS shows as effective / raw:\n" .. ME:Bullets({
                                "Effective leaves out overhealing",
                                "Raw includes it",
                            }),
                    choices  = self.soloChoices,
                    default  = Shared.SCOPED.meterSolo,
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterSolo end,
                    setFunc  = function(val)
                        Shared.SV().meterSolo = val
                        MT:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Show Fight Info",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.meterTimer,
                    tooltip  = "Shows above the meter:\n" .. ME:Bullets({ "Your total damage", "How long the fight has lasted" }),
                    details  = "When only your HPS shows, it shows your total healing instead.\n\nHealing totals leave out overhealing.",
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterTimer end,
                    setFunc  = function(val)
                        Shared.SV().meterTimer = val
                        MT:Layout()
                        MT:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Show Group",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.meterGroup,
                    tooltip  = "Also shows group members who use " .. ME:Brand("All In One") .. ", ranked by DPS and HPS.\n\n"
                            .. ME:TipWarn("Needs Group Sharing on for you and them."),
                    details  = "Each fight:\n" .. ME:Bullets({
                                "Anyone whose raw healing is higher than their damage shows under HPS",
                                "Everyone else shows under DPS",
                                "The icon shows the role they picked",
                            }),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterGroup end,
                    setFunc  = function(val)
                        Shared.SV().meterGroup = val
                        MT:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Damage Share",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.meterShare,
                    tooltip  = "Shows how much of your group's damage you did, after your DPS, like 45.2K DPS (28%).\n"
                            .. ME:Bullets({ "Only shows in a group", "Never shows in PvP (Cyrodiil, Imperial City and Battlegrounds)" }),
                    details  = "Counts the damage the game reports for everyone in your group near you, so nobody else needs an add-on.\n"
                            .. ME:Bullets({
                                "Group members far away from you may not be counted",
                                "In PvP, other groups and players hit the same enemies, so your share can't be counted right",
                            }),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterShare end,
                    setFunc  = function(val)
                        Shared.SV().meterShare = val
                        MT:UpdateGroupListening()
                        MT:Render()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Fight Summary",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.meterSummary,
                    tooltip  = "Posts your fight time, DPS and HPS in chat when combat ends.\n\nOnly you can see it.",
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterSummary end,
                    setFunc  = function(val) Shared.SV().meterSummary = val end,
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Changes how the meter looks:\n" .. ME:Bullets({ "Font", "Name color", "Bar colors", "Background" }),
                    options = {
                        ME:FontOption({
                            default = Shared.SCOPED.meterFont,
                            sample  = Sample,
                            getFunc = function() return Shared.SV().meterFont end,
                            setFunc = function(val)
                                Shared.SV().meterFont = val
                                MT:Layout()
                                MT:Render()
                            end,
                        }),
                        {
                            type    = "dropdown",
                            name    = "Name Color",
                            tooltip = "The color of your name on the meter.",
                            details = function()
                                return ME:Bullets({
                                        "Default: white",
                                        "Custom: the color you pick in " .. ME:TipName("Custom Name Color"),
                                        ME.RainbowText("Rainbow") .. ": every letter a different color",
                                    }) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP
                            end,
                            choices = self.nameChoices,
                            default = Shared.ACCOUNT.meterNameColor,
                            sample  = Sample,
                            getFunc = function() return Shared.AccountSV().meterNameColor end,
                            setFunc = function(val)
                                Shared.AccountSV().meterNameColor = val
                                MT:Render()
                            end,
                        },
                        {
                            type     = "colorpicker",
                            name     = ME.RainbowText("Custom Name Color"),
                            default  = Shared.ACCOUNT.meterNameCustom,
                            tooltip  = "Your name's color when " .. ME:TipName("Name Color") .. " is Custom.",
                            disabled = function() return Shared.AccountSV().meterNameColor ~= "custom" end,
                            sample   = Sample,
                            getFunc  = function()
                                local r, g, b = Shared.ColorOf(Shared.AccountSV().meterNameCustom, Shared.ACCOUNT.meterNameCustom)
                                return r, g, b, 1
                            end,
                            setFunc  = function(r, g, b)
                                Shared.AccountSV().meterNameCustom = { r = r, g = g, b = b, a = 1 }
                                MT:Render()
                            end,
                        },
                        ColorOption("DPS Bar Color", "meterDpsColor", "The color of your DPS bar."),
                        ColorOption("HPS Bar Color", "meterHpsColor", "The color of your HPS bar."),
                        ME:BackgroundOption({
                            default = Shared.SCOPED.meterBackground,
                            what    = "the meter",
                            getFunc = function() return Shared.SV().meterBackground end,
                            setFunc = function(val)
                                Shared.SV().meterBackground = val
                                MT:ApplyBox()
                            end,
                        }),
                        ME:BackgroundOpacityOption({
                            default  = Shared.SCOPED.meterBackgroundOpacity,
                            disabled = function() return not Shared.SV().meterBackground end,
                            getFunc  = function() return Shared.SV().meterBackgroundOpacity end,
                            setFunc  = function(val)
                                Shared.SV().meterBackgroundOpacity = val
                                MT:ApplyBox()
                            end,
                        }),
                    },
                },
            },
        },
    }
end

function MT:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

ME:RegisterFeature(MT)
