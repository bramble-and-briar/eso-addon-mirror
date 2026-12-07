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

    local function IsOff() return not Shared.IsEnabled() end

    return {
        {
            type    = "submenu",
            name    = "Action Bar",
            icon    = Shared.SUBMENU_ICON,
            tooltip = function()
                return "Shows both of your bars at once.\n\n" .. ME:TipWarn("Turn off any other action bar add-on while this is on.")
                    .. "\n\n" .. Shared.SavedTip()
            end,
            options = {
                {
                    type    = "toggle",
                    name    = "Character Settings",
                    tooltip = AllinOne.CHARACTER_SETTINGS_TIP,
                    getFunc = function() return AB:UsesCharacterSettings() end,
                    setFunc = function(val) AB:SetUseCharacterSettings(val) end,
                },
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = defaults.actionBarEnabled,
                    tooltip = "Replaces the game's action bar with both of your bars at once.",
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
                    tooltip  = "Where and how your action bar shows:\n" .. ME:Bullets({
                        "When it shows",
                        "How your bars swap",
                        "Skill buttons",
                        "Health, magicka and stamina",
                        "Buffs and debuffs",
                    }),
                    options  = {
                        {
                            type     = "dropdown",
                            name     = "Show",
                            choices  = AB.showChoices,
                            default  = defaults.actionBarShow,
                            details  = function()
                                if Shared.SV().actionBarShow == "Combat" then
                                    return "Only shows the action bar while you're in combat."
                                end
                                return "Always shows the action bar."
                            end,
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().actionBarShow end,
                            setFunc  = function(val)
                                Shared.SV().actionBarShow = val
                                AB:UpdateVisibility()
                            end,
                        },
                        {
                            type     = "toggle",
                            name     = "Static Bars",
                            preset   = "YES_NO",
                            default  = defaults.actionBarStatic,
                            details  = function()
                                if Shared.SV().actionBarStatic then
                                    return ME:Bullets({ "Your front bar stays on top", "The arrow moves to the bar you're using" })
                                end
                                return "The bar you're using moves to the top when you swap."
                            end,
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
                            tooltip  = "Shows the button for:\n" .. ME:Bullets({ "Each skill", "Your potion", "Your ultimate" }),
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().actionBarButtons end,
                            setFunc  = function(val)
                                Shared.SV().actionBarButtons = val
                                AB:Layout()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Resource Bars",
                            choices  = AB.resourceChoices,
                            default  = defaults.actionBarResources,
                            disabled = IsOff,
                            details  = function()
                                if Shared.SV().actionBarResources == "Split" then
                                    return ME:Bullets({ "Health sits above the action bar", "Magicka and stamina sit on each side" })
                                end
                                return "Health, magicka and stamina sit in a row above the action bar."
                            end,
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
                            details  = function()
                                if Shared.SV().actionBarBuffs == "Below" then
                                    return "Buffs and debuffs sit below the action bar."
                                end
                                return "Buffs and debuffs sit above your health, magicka and stamina."
                            end,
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
                    name     = "Ultimate & Potion",
                    disabled = IsOff,
                    tooltip  = "Changes:\n" .. ME:Bullets({
                        "Your ultimate number",
                        "What shows around your potion",
                        "How your potion and ultimate rings show they're ready",
                    }),
                    options  = {
                        { type = "header", name = "Ultimate" },
                        {
                            type     = "dropdown",
                            name     = "Ultimate Number",
                            choices  = AB.ultChoices,
                            default  = defaults.actionBarUltNumber,
                            details  = function()
                                if Shared.SV().actionBarUltNumber == "Percent" then
                                    return "Shows your ultimate as a percentage of its cost.\n" .. ME:Bullets({
                                        "Goes past 100% when you have more than enough, like 150%",
                                        "The small ring shows your other bar's ultimate % too, since each ultimate costs a different amount",
                                    })
                                end
                                return "Shows your ultimate points.\n\n"
                                    .. "The small ring has no number, since both bars share the same points."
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
                            tooltip  = "Timers that show in the small rings around your potion:\n" .. ME:Bullets({
                                "Food: your food or drink buff",
                                "Delve Buff: your Cyrodiil delve buff",
                                "Continuous Attack: your Continuous Attack buff",
                            }) .. "\n\nDelve Buff and Continuous Attack only show in PvP.",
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
                            tooltip  = "How your rings show they're ready to use in combat:\n" .. ME:Bullets({
                                "Pulse: the ring grows and shrinks",
                                "Glow: the ring glows in your " .. ME:TipName("Glow Color"),
                                "Color Change: the ring turns your " .. ME:TipName("Ready Color"),
                            }) .. "\n\nPick which rings use it in " .. ME:TipName("Apply to") .. ".",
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
                            tooltip  = "Which rings use your " .. ME:TipName("When Ready") .. " effects.",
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
                            tooltip  = "How fast the rings pulse.\n" .. ME:Bullets({ "1 is the slowest", "10 is the fastest" })
                                    .. "\n\n" .. ME:DefaultTip(defaults.actionBarPulseSpeed),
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
                            details      = function()
                                local style = Shared.SV().actionBarGlowStyle
                                if style == "Custom" then
                                    return "Your rings glow in the color you pick when they're ready to use."
                                elseif style == "Rainbow" then
                                    return "Your rings glow in every color of the rainbow when they're ready to use."
                                elseif style == "Alliance" then
                                    return "Your rings glow in your alliance color when they're ready to use."
                                end
                                return "Your rings glow gold when they're ready to use."
                            end,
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
                            details      = function()
                                local sv = Shared.SV()
                                local style = sv.actionBarReadyStyle
                                if style == "Custom" then
                                    return "Your rings change to the color you pick when they're ready to use."
                                elseif style == "Rainbow" then
                                    return "Your rings change to every color of the rainbow when they're ready to use."
                                elseif style == "Alliance" then
                                    if sv.actionBarRingStyle ~= "Custom" then
                                        return ME:TipWarn("Your rings already use your alliance color, so pick another color to see a change.")
                                    end
                                    return "Your rings change to your alliance color when they're ready to use."
                                end
                                return "Your rings change to gold when they're ready to use."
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
                    tooltip  = "Colors for your:\n" .. ME:Bullets({ "Rings", "Arrow", "Skill timers" }),
                    options  = {
                        {
                            type         = "stylecolor",
                            name         = ME.RainbowText("Ring / Arrow Color"),
                            choices      = { "Alliance", "Custom" },
                            customValue  = "Custom",
                            default      = defaults.actionBarRingStyle,
                            colorDefault = { r = 1, g = 1, b = 1 },
                            disabled     = IsOff,
                            details      = function()
                                if Shared.SV().actionBarRingStyle == "Custom" then
                                    return "These use the color you pick:\n" .. ME:Bullets({ "Rings", "The arrow", "Proc borders" })
                                end
                                return "These use your alliance color:\n" .. ME:Bullets({ "Rings", "The arrow", "Proc borders" })
                            end,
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
                            choices      = { "Alliance", "Custom" },
                            customValue  = "Custom",
                            default      = defaults.actionBarNumStyle,
                            colorDefault = { r = 1, g = 1, b = 1 },
                            disabled     = IsOff,
                            sample       = function() return "18", Shared.Font(40), Shared.numR, Shared.numG, Shared.numB end,
                            details      = function()
                                if Shared.SV().actionBarNumStyle == "Custom" then
                                    return "Skill timers use the color you pick, then turn orange and red as they run out."
                                end
                                return "Skill timers use your alliance color, then turn orange and red as they run out."
                            end,
                            getFunc  = function() return Shared.SV().actionBarNumStyle end,
                            setFunc  = function(val)
                                Shared.SV().actionBarNumStyle = val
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
