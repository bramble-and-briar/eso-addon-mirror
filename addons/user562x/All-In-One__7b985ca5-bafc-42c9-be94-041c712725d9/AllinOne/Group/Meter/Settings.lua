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
            MT:RefreshFrames()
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
                return "Shows your DPS (damage per second) and HPS (healing per second) during a fight.\n\n" .. ME:SavedTip(Shared.scope, "meter")
            end,
            options = {
                ME:CharacterOption(Shared.scope, "meter", function() MT:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = Shared.SCOPED.meterShow,
                    tooltip = "Shows your DPS and HPS on screen when combat starts.\n\nCounts damage and healing from:\n"
                        .. ME:Bullets({ "You", "Your pets", "Your companion" }) .. "\n\n" .. ME:DefaultTip("No"),
                    getFunc = function() return Shared.SV().meterShow end,
                    setFunc = function(val)
                        Shared.SV().meterShow = val
                        MT:Refresh()
                    end,
                },
                {
                    type    = "toggle",
                    name    = "Preview",
                    tooltip = ME:PreviewTip("sample DPS and HPS"),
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
                    type     = "dropdown",
                    name     = "Where It Shows",
                    choices  = self.whereChoices,
                    default  = Shared.SCOPED.meterWhere,
                    tooltip  = "Where you see DPS and HPS:\n" .. ME:Bullets({
                                "Meter: on its own",
                                "Group Frames: integrated into your Group Frames",
                            }) .. "\n\nIn your " .. ME:TipName("Group Frames") .. ", everyone who shares gets a thicker bar in fights, with their numbers along the bottom:\n" .. ME:Bullets({
                                "DDs and tanks: DPS, % of your group's damage, then total damage",
                                "Healers: effective / raw HPS, then total healing",
                            }) .. "\n\nThe longer the color behind the numbers, the higher their DPS or HPS. Other members' % and totals are estimates."
                            .. "\n\nAfter a fight, the numbers stay up for your " .. ME:TipName("Hide After Combat") .. " time, then the bars go back to normal."
                            .. "\n\nIf your Group Frames aren't on screen, like when you're solo, the meter shows instead.\n\n"
                            .. ME:TipWarn("You only see numbers for group members who also have Group Sharing and their meter on.")
                            .. "\n\n" .. ME:DefaultTip("Meter"),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterWhere end,
                    setFunc  = function(val)
                        Shared.SV().meterWhere = val
                        MT:Refresh()
                    end,
                },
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
                        MT:RefreshFrames()
                    end,
                },
                {
                    type     = "slider",
                    name     = "Hide After Combat",
                    min      = 0, max = 60, step = 1,
                    default  = Shared.SCOPED.meterHideAfter,
                    tooltip  = "How many seconds the meter stays up after combat ends, so you can read your numbers. 0 hides it right away.\n\n"
                            .. "In your " .. ME:TipName("Group Frames") .. ", the numbers hide the same way.\n\n"
                            .. ME:DefaultTip(Shared.SCOPED.meterHideAfter),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterHideAfter end,
                    setFunc  = function(val) Shared.SV().meterHideAfter = val end,
                },
                { type = "header", name = "What It Shows" },
                {
                    type     = "dropdown",
                    name     = "When Solo",
                    tooltip  = "What the meter shows for you when you're solo, or when " .. ME:TipName("Show Group") .. " is off:\n" .. ME:Bullets({
                                "Auto: your DPS, or your HPS when you heal more than you hit",
                                "DPS: always your DPS",
                                "HPS: always your HPS",
                                "Both: your DPS and HPS",
                            }) .. "\n\nHPS shows as effective / raw. Effective leaves out overhealing, raw counts it.\n\n" .. ME:DefaultTip("Auto"),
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
                    tooltip  = "Shows above the meter:\n" .. ME:Bullets({ "Your total damage", "How long the fight has lasted" })
                            .. "\n\nWhen only your HPS shows, it shows your total healing instead, without overhealing.\n\n" .. ME:DefaultTip("Yes"),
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
                    tooltip  = function()
                        return "Also shows group members who use " .. ME:Title() .. ", ranked by DPS and HPS:\n" .. ME:Bullets({
                                "Anyone who heals more than they hit shows under HPS",
                                "Everyone else shows under DPS",
                                "The icon shows the role they picked",
                            }) .. "\n\n" .. ME:TipWarn("Needs Group Sharing on for you and them.") .. "\n\n" .. ME:DefaultTip("No")
                    end,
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
                            .. ME:Bullets({ "Only in a group", "Never in PvP, since other players hit the same enemies" })
                            .. "\n\nIt counts the damage the game reports for your group near you, so nobody else needs an add-on. Members far away may not be counted.\n\n"
                            .. ME:DefaultTip("Yes"),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterShare end,
                    setFunc  = function(val)
                        Shared.SV().meterShare = val
                        MT:UpdateGroupListening()
                        MT:Render()
                        MT:RefreshFrames()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Fight Summary",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.meterSummary,
                    tooltip  = "Posts your fight time, DPS and HPS in chat when combat ends. Only you can see it.\n\n" .. ME:DefaultTip("No"),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().meterSummary end,
                    setFunc  = function(val) Shared.SV().meterSummary = val end,
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Changes how the meter looks:\n" .. ME:Bullets({ "Font", "Name color", "Bar colors", "Black box behind it" }),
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
                            tooltip = "The color of your name on the meter. Your group sees it too.\n" .. ME:Bullets({
                                        "Default: white",
                                        "Custom: the color you pick in " .. ME:TipName("Custom Name Color"),
                                        ME.RainbowText("Rainbow") .. ": every letter a different color",
                                    }) .. "\n\n" .. ME.SAVED_ACCOUNT_TIP .. "\n\n" .. ME:DefaultTip("Default"),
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
                            tooltip  = "Your name's color when " .. ME:TipName("Name Color") .. " is Custom.\n\n" .. ME:DefaultTip("White"),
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
                        ColorOption("DPS Bar Color", "meterDpsColor", "The color of your DPS bar.\n\n" .. ME:DefaultTip("Green")),
                        ColorOption("HPS Bar Color", "meterHpsColor", "The color of your HPS bar.\n\n" .. ME:DefaultTip("Green")),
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
