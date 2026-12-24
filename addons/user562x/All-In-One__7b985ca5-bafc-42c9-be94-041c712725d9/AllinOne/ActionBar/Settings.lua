local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Settings
--------------------------------------------------
function AB:GetPreviewControls()
    if self.panel then return { self.panel, self.miniPanel, self.arrowPanel } end
    return {}
end

function AB:GetOptions()
    local defaults = self.defaults

    local function RingIcon(value)
        local ok, icon = pcall(Shared.PotionRingIcon, value)
        if ok then return ME:Icon(icon) end
        return ""
    end

    local function IsOff() return not Shared.IsEnabled() end

    return {
        {
            type    = "submenu",
            name    = "Action Bar",
            icon    = Shared.SUBMENU_ICON,
            tooltip = function()
                return "Shows your front bar and back bar at the same time, with your ult and potion on the sides.\n\n" .. ME:TipWarn("Turn off any other action bar add-on, or they'll overlap.")
                    .. "\n\n" .. Shared.SavedTip()
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = AllinOne.CHARACTER_SETTINGS_TIP .. "\n\n" .. AllinOne:DefaultTip("Off"),
                    getFunc = function() return AB:UsesCharacterSettings() end,
                    setFunc = function(val) AB:SetUseCharacterSettings(val) end,
                },
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = defaults.actionBarEnabled,
                    tooltip = "Swaps the game's action bar for one that shows both bars at once.\n\n" .. ME:DefaultTip("No"),
                    getFunc = function() return Shared.SV().actionBarEnabled end,
                    setFunc = function(val) AB:SetEnabled(val) end,
                },
                {
                    type     = "toggle",
                    name     = "Preview",
                    tooltip  = ME:PreviewTip("the action bar"),
                    disabled = IsOff,
                    getFunc  = function() return AB.preview end,
                    setFunc  = function(val) AB:SetPreview(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = AllinOne:MoveTip(),
                    disabled   = IsOff,
                    func       = function() AB:StartMove() end,
                },
                {
                    type     = "submenu",
                    name     = "Layout",
                    disabled = IsOff,
                    tooltip  = "Where your action bar sits and what's on it:\n" .. ME:Bullets({
                        "When it shows",
                        "What happens when you bar swap",
                        "Controller buttons",
                        "Health, magicka and stamina",
                        "Buffs and debuffs",
                    }),
                    options  = {
                        {
                            type     = "dropdown",
                            name     = "Show",
                            choices  = AB.showChoices,
                            default  = defaults.actionBarShow,
                            tooltip  = "When your action bar shows:\n" .. ME:Bullets({
                                "Always: all the time",
                                "In Combat: only while you're fighting",
                            }) .. "\n\n" .. ME:DefaultTip("Always"),
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().actionBarShow end,
                            setFunc  = function(val)
                                Shared.SV().actionBarShow = val
                                AB:UpdateVisibility()
                            end,
                        },
                        {
                            type     = "toggle",
                            name     = "Keep Front Bar on Top",
                            preset   = "YES_NO",
                            default  = defaults.actionBarStatic,
                            tooltip  = "What happens when you bar swap:\n" .. ME:Bullets({
                                "Yes: your front bar stays on top and the arrow points to the bar you're on",
                                "No: the bar you're on moves to the top",
                            }) .. "\n\n" .. ME:DefaultTip("Yes"),
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().actionBarStatic end,
                            setFunc  = function(val)
                                Shared.SV().actionBarStatic = val
                                AB:PlaceRows(true)
                            end,
                        },
                        {
                            type     = "toggle",
                            name     = "Show Buttons",
                            preset   = "YES_NO",
                            default  = defaults.actionBarButtons,
                            tooltip  = "Shows the controller button to press for:\n" .. ME:Bullets({ "Each skill", "Your potion", "Your ultimate" })
                                .. "\n\n" .. ME:DefaultTip("Yes"),
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().actionBarButtons end,
                            setFunc  = function(val)
                                Shared.SV().actionBarButtons = val
                                AB:Layout()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Button Location",
                            choices  = AB.buttonChoices,
                            default  = defaults.actionBarButtonsAt,
                            tooltip  = "Where your skill buttons show:\n" .. ME:Bullets({
                                "Bottom: under both of your bars",
                                "Middle: between your front bar and back bar",
                            }) .. "\n\nYour potion and ultimate buttons always stay under their rings.\n\n" .. ME:DefaultTip("Bottom"),
                            disabled = function() return IsOff() or not Shared.SV().actionBarButtons end,
                            getFunc  = function() return Shared.SV().actionBarButtonsAt end,
                            setFunc  = function(val)
                                Shared.SV().actionBarButtonsAt = val
                                AB:Layout()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Resource Bars",
                            choices  = AB.resourceChoices,
                            default  = defaults.actionBarResources,
                            disabled = IsOff,
                            tooltip  = "Where your health, magicka and stamina bars sit:\n" .. ME:Bullets({
                                "Same Row: all three in a row above your skills",
                                "Health on Top: health above your skills, magicka and stamina on each side",
                                "Pyramid: health above your skills, magicka and stamina side by side under it",
                            }) .. "\n\n"
                            .. "With Pyramid, your mount stamina, werewolf and siege bars still show when you need them.\n\n"
                            .. ME:DefaultTip("Same Row"),
                            getFunc  = function() return Shared.SV().actionBarResources end,
                            setFunc  = function(val)
                                Shared.SV().actionBarResources = val
                                AB:ApplyResourceBars()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Buffs / Debuffs",
                            choices  = AB.buffChoices,
                            default  = defaults.actionBarBuffs,
                            disabled = IsOff,
                            tooltip  = "Where the game's buffs and debuffs sit:\n" .. ME:Bullets({
                                "Above Action Bar: above your health, magicka and stamina",
                                "Below Action Bar: under your skills",
                            }) .. "\n\n" .. ME:DefaultTip("Above Action Bar"),
                            getFunc  = function() return Shared.SV().actionBarBuffs end,
                            setFunc  = function(val)
                                Shared.SV().actionBarBuffs = val
                                AB:ApplyPosition()
                                AB:ApplyBuffs()
                            end,
                        },
                    },
                },
                {
                    type     = "submenu",
                    name     = "Ult & Potion",
                    disabled = IsOff,
                    tooltip  = function()
                        return "Changes:\n" .. ME:Bullets({
                            ME:GameIcon("ultimate") .. "The number on your ult",
                            ME:GameIcon("potion") .. "The timers around your potion",
                            "How your rings show they're ready",
                        })
                    end,
                    options  = {
                        { type = "header", name = "Ult" },
                        {
                            type     = "dropdown",
                            name     = "Ult Number",
                            choices  = AB.ultChoices,
                            default  = defaults.actionBarUltNumber,
                            tooltip  = function()
                                return "What the number on your " .. ME:GameIcon("ultimate") .. "ult shows:\n" .. ME:Bullets({
                                    "Points: your ult points",
                                    "Percent: how full your ult is, like 150% when you have more than enough",
                                }) .. "\n\nWith Percent, the small ring shows your back bar ult % too, since each ult costs a different amount.\n\n"
                                    .. ME:DefaultTip("Points")
                            end,
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().actionBarUltNumber end,
                            setFunc  = function(val)
                                Shared.SV().actionBarUltNumber = val
                                if Shared.ticking then AB:Update() end
                            end,
                        },
                        { type = "header", name = "Potion" },
                        {
                            type     = "checklist",
                            name     = "Potion Ring",
                            choices  = AB.potionRingChoices,
                            default  = { "Food" },
                            details  = function()
                                local shown = {}
                                for i = 1, #AB.potionRingChoices do
                                    local value = AB.potionRingChoices[i].value
                                    if Shared.ShowOnRing(value) then
                                        local icon = Shared.PotionRingIcon(value)
                                        if icon then shown[#shown + 1] = zo_iconFormat(icon, 48, 48) end
                                    end
                                end
                                return table.concat(shown, "  ")
                            end,
                            tooltip  = function()
                                return "Timers in the small rings around your " .. ME:GameIcon("potion") .. "potion:\n" .. ME:Bullets({
                                    RingIcon("Food") .. "Food: your food or drink buff",
                                    RingIcon("Delve") .. "Delve Buff: the Cyrodiil delve buff, PvP only",
                                    RingIcon("Attack") .. "Continuous Attack: the Continuous Attack buff, PvP only",
                                }) .. "\n\n" .. ME:DefaultTip("Food")
                            end,
                            disabled = IsOff,
                            getFunc  = function()
                                local values = {}
                                for i = 1, #AB.potionRingChoices do
                                    local value = AB.potionRingChoices[i].value
                                    if Shared.ShowOnRing(value) then values[#values + 1] = value end
                                end
                                return values
                            end,
                            setFunc  = function(values)
                                local sv = Shared.SV()
                                local set = {}
                                if type(values) == "table" then
                                    for i = 1, #values do set[values[i]] = true end
                                end
                                for value, key in pairs(Shared.POTION_RING_KEYS) do
                                    sv[key] = set[value] == true
                                end
                                AB:ApplyPotionRings()
                                if Shared.ticking then AB:Update() end
                            end,
                        },
                        { type = "header", name = "Ready Effect" },
                        {
                            type     = "checklist",
                            name     = "When Ready",
                            choices  = AB.readyChoices,
                            default  = { "Pulsate" },
                            tooltip  = "How your rings show they're ready to use:\n" .. ME:Bullets({
                                "Pulse: the ring grows and shrinks",
                                "Glow: the ring glows in your " .. ME:TipName("Glow Color"),
                                "Color Change: the ring turns your " .. ME:TipName("Ready Color"),
                            }) .. "\n\nPick which rings in " .. ME:TipName("Apply to") .. ".\n\n" .. ME:DefaultTip("Pulse"),
                            disabled = IsOff,
                            getFunc  = function()
                                local values = {}
                                for i = 1, #AB.readyChoices do
                                    local value = AB.readyChoices[i].value
                                    if Shared.ReadyOn(value) then values[#values + 1] = value end
                                end
                                return values
                            end,
                            setFunc  = function(values)
                                local sv = Shared.SV()
                                local set = {}
                                if type(values) == "table" then
                                    for i = 1, #values do set[values[i]] = true end
                                end
                                for value, key in pairs(Shared.READY_KEYS) do
                                    sv[key] = set[value] == true
                                end
                                AB:RefreshReady()
                                if Shared.ticking then AB:Update() end
                            end,
                        },
                        {
                            type     = "checklist",
                            name     = "Apply to",
                            choices  = AB.readyOnChoices,
                            default  = { "Ultimate" },
                            tooltip  = function()
                                return "Which rings use your " .. ME:TipName("When Ready") .. " effects:\n" .. ME:Bullets({
                                    ME:GameIcon("ultimate") .. "Ult",
                                    ME:GameIcon("potion") .. "Potion",
                                }) .. "\n\n" .. ME:DefaultTip("Ult")
                            end,
                            disabled = function() return IsOff() or not Shared.AnyReady() end,
                            getFunc  = function()
                                local values = {}
                                for i = 1, #AB.readyOnChoices do
                                    local value = AB.readyOnChoices[i].value
                                    if Shared.ReadyFor(value) then values[#values + 1] = value end
                                end
                                return values
                            end,
                            setFunc  = function(values)
                                local sv = Shared.SV()
                                local set = {}
                                if type(values) == "table" then
                                    for i = 1, #values do set[values[i]] = true end
                                end
                                for value, key in pairs(Shared.READY_ON_KEYS) do
                                    sv[key] = set[value] == true
                                end
                                Shared.SetReady(AB.potion, false)
                                Shared.SetReady(AB.ultimate, false)
                                Shared.SetReady(AB.ultimate.mini, false)
                                if Shared.ticking then AB:Update() end
                            end,
                        },
                        {
                            type     = "slider",
                            name     = "Pulse Speed",
                            min      = 1, max = 10, step = 1,
                            default  = defaults.actionBarPulseSpeed,
                            tooltip  = "How fast the rings pulse, from 1 (slowest) to 10 (fastest).\n\n" .. ME:DefaultTip(defaults.actionBarPulseSpeed),
                            disabled = function() return IsOff() or not Shared.ReadyOn("Pulsate") end,
                            getFunc  = function() return Shared.SV().actionBarPulseSpeed end,
                            setFunc  = function(val)
                                Shared.SV().actionBarPulseSpeed = val
                                AB:RestartPulses()
                            end,
                        },
                        {
                            type         = "stylecolor",
                            name         = ME.RainbowText("Glow Color"),
                            choices      = { "Gold", "Rainbow", "Alliance", "Custom" },
                            customValue  = "Custom",
                            default      = defaults.actionBarGlowStyle,
                            colorDefault = { r = 1, g = 0.82, b = 0.2 },
                            disabled     = function() return IsOff() or not Shared.ReadyOn("Glow") end,
                            tooltip      = "The color your rings glow when they're ready:\n" .. ME:Bullets({
                                "Gold",
                                "Rainbow: every color at once",
                                "Alliance: your alliance color",
                                "Custom: any color you pick",
                            }) .. "\n\n" .. ME:DefaultTip("Gold"),
                            getFunc  = function() return Shared.SV().actionBarGlowStyle end,
                            setFunc  = function(val)
                                Shared.SV().actionBarGlowStyle = val
                                AB:ApplyColors()
                            end,
                            getColor = function()
                                local c = Shared.SV().actionBarGlowColor
                                if type(c) == "table" then return c.r or 1, c.g or 0.82, c.b or 0.2 end
                                return 1, 0.82, 0.2
                            end,
                            setColor = function(r, g, b)
                                Shared.SV().actionBarGlowColor = { r = r, g = g, b = b, a = 1 }
                                AB:ApplyColors()
                            end,
                        },
                        {
                            type         = "stylecolor",
                            name         = ME.RainbowText("Ready Color"),
                            choices      = { "Gold", "Rainbow", "Alliance", "Custom" },
                            customValue  = "Custom",
                            default      = defaults.actionBarReadyStyle,
                            colorDefault = { r = 1, g = 0.82, b = 0.2 },
                            disabled     = function() return IsOff() or not Shared.ReadyOn("Color") end,
                            tooltip      = function()
                                local sv = Shared.SV()
                                local text = "The color your rings turn when they're ready:\n" .. ME:Bullets({
                                    "Gold",
                                    "Rainbow: every color at once",
                                    "Alliance: your alliance color",
                                    "Custom: any color you pick",
                                })
                                if sv.actionBarReadyStyle == "Alliance" and sv.actionBarRingStyle ~= "Custom" then
                                    text = text .. "\n\n" .. ME:TipWarn("Your rings already use your alliance color, so you won't see a change.")
                                end
                                return text .. "\n\n" .. ME:DefaultTip("Gold")
                            end,
                            getFunc  = function() return Shared.SV().actionBarReadyStyle end,
                            setFunc  = function(val)
                                Shared.SV().actionBarReadyStyle = val
                                AB:ApplyColors()
                            end,
                            getColor = function()
                                local c = Shared.SV().actionBarReadyColor
                                if type(c) == "table" then return c.r or 1, c.g or 0.82, c.b or 0.2 end
                                return 1, 0.82, 0.2
                            end,
                            setColor = function(r, g, b)
                                Shared.SV().actionBarReadyColor = { r = r, g = g, b = b, a = 1 }
                                AB:ApplyColors()
                            end,
                        },
                    },
                },
                {
                    type     = "submenu",
                    name     = "Appearance",
                    disabled = IsOff,
                    tooltip  = "Colors for your rings, bar arrow and skill timers.",
                    options  = {
                        {
                            type         = "stylecolor",
                            name         = ME.RainbowText("Ring / Arrow Color"),
                            choices      = { "Alliance", "Custom" },
                            customValue  = "Custom",
                            default      = defaults.actionBarRingStyle,
                            colorDefault = { r = 1, g = 1, b = 1 },
                            disabled     = IsOff,
                            tooltip      = "The color of your rings, the arrow that points to your bar, and the border that lights up when a skill procs:\n" .. ME:Bullets({
                                "Alliance: your alliance color",
                                "Custom: any color you pick",
                            }) .. "\n\n" .. ME:DefaultTip("Alliance"),
                            getFunc  = function() return Shared.SV().actionBarRingStyle end,
                            setFunc  = function(val)
                                Shared.SV().actionBarRingStyle = val
                                AB:ApplyColors()
                            end,
                            getColor = function()
                                local c = Shared.SV().actionBarRingColor
                                if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                                return 1, 1, 1
                            end,
                            setColor = function(r, g, b)
                                Shared.SV().actionBarRingColor = { r = r, g = g, b = b, a = 1 }
                                AB:ApplyColors()
                            end,
                        },
                        {
                            type         = "stylecolor",
                            name         = ME.RainbowText("Skill Number Color"),
                            choices      = { "White", "Alliance", "Custom" },
                            customValue  = "Custom",
                            default      = defaults.actionBarNumberStyle,
                            colorDefault = { r = 1, g = 1, b = 1 },
                            disabled     = IsOff,
                            sample       = function() return "18", Shared.Font(40), Shared.numR, Shared.numG, Shared.numB end,
                            tooltip      = "The color of the timers on your skills. They turn orange, then red, as they run out.\n" .. ME:Bullets({
                                "White",
                                "Alliance: your alliance color",
                                "Custom: any color you pick",
                            }) .. "\n\n" .. ME:TipGood("Stacks are always green, so you can tell them apart from your timers.") .. "\n\n" .. ME:DefaultTip("White"),
                            getFunc  = function() return Shared.SV().actionBarNumberStyle end,
                            setFunc  = function(val)
                                Shared.SV().actionBarNumberStyle = val
                                AB:ApplyColors()
                            end,
                            getColor = function()
                                local c = Shared.SV().actionBarNumColor
                                if type(c) == "table" then return c.r or 1, c.g or 1, c.b or 1 end
                                return 1, 1, 1
                            end,
                            setColor = function(r, g, b)
                                Shared.SV().actionBarNumColor = { r = r, g = g, b = b, a = 1 }
                                AB:ApplyColors()
                            end,
                        },
                    },
                },
            },
        },
    }
end

function AB:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end
