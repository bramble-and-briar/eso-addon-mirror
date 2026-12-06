local ME = AllinOne
local GF = ME.GroupFrames
local Shared = GF.share

--------------------------------------------------
-- Settings
--------------------------------------------------
function GF:GetPreviewControls()
    local list = {}
    if self.panel then list[#list + 1] = self.panel end
    return list
end

local USED_COLORS = ME:Bullets({
    "White: shields",
    "Purple: trauma",
    "Bright green: stamina",
    "Dark blue: magicka",
})

local function ColorOption(name, key, tooltip, isUlt)
    local pick = isUlt and ("Pick a color that's different from these, and from your " .. ME:TipName("Health Color") .. ", so they stand out.")
        or "Pick a color that's different from these so they stand out."
    local details = "Already used on the bar:\n" .. USED_COLORS .. "\n\n" .. pick
    return {
        type    = "colorpicker",
        name    = ME.RainbowText(name),
        default = Shared.SCOPED[key],
        tooltip = tooltip,
        details = details,
        getFunc = function()
            local r, g, b = Shared.ColorOf(Shared.SV()[key], Shared.SCOPED[key])
            return r, g, b, 1
        end,
        setFunc = function(r, g, b)
            Shared.SV()[key] = { r = r, g = g, b = b, a = 1 }
            GF:Render()
        end,
    }
end

function GF:GroupChoices()
    local choices = {}
    if not IsUnitGrouped("player") then return choices end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then
            local display = GetUnitDisplayName(tag)
            local name = ZO_GetPrimaryPlayerNameFromUnitTag(tag) or display
            choices[#choices + 1] = { name = name, value = display }
        end
    end
    return choices
end

function GF:UltChoices()
    local names = {}
    local saved = Shared.SV().gfWatch
    if type(saved) == "table" then
        for i = 1, #saved do names[saved[i]] = true end
    end
    local share = ME.GroupShare
    if share and IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            local data = tag and share:Get(tag)
            if data then
                local first, second = Shared.UltName(data.ult1), Shared.UltName(data.ult2)
                if first then names[first] = true end
                if second then names[second] = true end
            end
        end
    end
    local choices = {}
    for name in pairs(names) do choices[#choices + 1] = { name = name, value = name } end
    table.sort(choices, function(a, b) return a.name < b.name end)
    return choices
end

function GF:SendRaidLayout()
    local share = ME.GroupShare
    if not IsUnitGrouped("player") then
        Shared.Say("You're not in a group.")
        return
    end
    if not IsUnitGroupLeader("player") then
        Shared.Say("You need crown to send a raid layout.")
        return
    end
    if not (share and share:IsActive()) then
        Shared.Say("Turn on Group Sharing to send a raid layout.")
        return
    end
    local picked = {}
    local saved = Shared.SV().gfRaidColumn1
    if type(saved) == "table" then
        for i = 1, #saved do picked[saved[i]] = true end
    end
    local entries = {}
    local first = 0
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then
            local display = GetUnitDisplayName(tag)
            local column = 2
            if picked[display] and first < Shared.MAX_COLUMN then
                column = 1
                first = first + 1
            end
            entries[#entries + 1] = { name = display, column = column }
        end
    end
    share:SendLayout(entries)
    Shared.Say("Raid layout sent. " .. first .. " in Column 1, " .. (#entries - first) .. " in Column 2.")
end

function GF:ClearRaidLayout()
    local share = ME.GroupShare
    if not IsUnitGroupLeader("player") then
        Shared.Say("You need crown to clear the raid layout.")
        return
    end
    if share then share:ClearLayout() end
    Shared.Say("Raid layout cleared.")
end

function GF:GetOptions()
    local function IsOff() return not Shared.SV().gfShow end
    local function Sample()
        return "Group Member 1", Shared.SampleFont(), 1, 1, 1
    end

    return {
        {
            type    = "submenu",
            name    = "Group Frames",
            tooltip = function()
                return "Your own group frames, with:\n" .. ME:Bullets({ "Health", "Shields", "Ultimates", "Magicka and stamina" })
                    .. "\n\n" .. ME:SavedTip(Shared.scope, "groupFrames")
            end,
            options = {
                ME:CharacterOption(Shared.scope, "groupFrames", function() GF:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = Shared.SCOPED.gfShow,
                    tooltip = "Shows your own group frames when you're in a group.\n\n"
                           .. ME:TipWarn("Ultimates, magicka, stamina and camp lock need Group Sharing on for you and them."),
                    details = ME:Bullets({
                               "|cFF4040Red name|r: dead",
                               "|cFFE633Yellow name|r: being resurrected",
                               "|c4DFF4DGreen name|r: resurrection pending",
                               "Faded: out of range",
                               "Dimmed: offline",
                               "|cFF2626Red border|r: camp locked in Cyrodiil",
                               "Health bar in your " .. ME:TipName("Ult Ready Color") .. ": their ultimate is ready",
                           }),
                    getFunc = function() return Shared.SV().gfShow end,
                    setFunc = function(val)
                        Shared.SV().gfShow = val
                        GF:Refresh()
                    end,
                },
                {
                    type    = "toggle",
                    name    = "Preview",
                    tooltip = ME:PreviewTip("12 sample group members"),
                    getFunc = function() return GF.preview end,
                    setFunc = function(val) GF:SetPreview(val) end,
                },
                {
                    type       = "button",
                    name       = "Move / Scale",
                    buttonText = "Move / Scale",
                    tooltip    = ME:MoveTip(),
                    func       = function() GF:StartMove() end,
                },
                {
                    type     = "toggle",
                    name     = "PvP Only",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.gfPvpOnly,
                    tooltip  = "Only shows them in:\n" .. ME:Bullets({ "Cyrodiil", "Imperial City", "Battlegrounds" }),
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().gfPvpOnly end,
                    setFunc  = function(val)
                        Shared.SV().gfPvpOnly = val
                        GF:Refresh()
                    end,
                },
                {
                    type     = "toggle",
                    name     = "Hide Game Group Frames",
                    preset   = "YES_NO",
                    default  = Shared.SCOPED.gfHideGame,
                    tooltip  = "Hides the game's own group frames while yours are on.",
                    disabled = IsOff,
                    getFunc  = function() return Shared.SV().gfHideGame end,
                    setFunc  = function(val)
                        Shared.SV().gfHideGame = val
                        GF:UpdateVisibility()
                    end,
                },
                {
                    type    = "submenu",
                    name    = "Layout",
                    tooltip = "Changes:\n" .. ME:Bullets({ "Columns", "Order", "Frame text", "Magicka and stamina lines" }),
                    options = {
                        {
                            type     = "dropdown",
                            name     = "Columns",
                            choices  = self.columnChoices,
                            default  = Shared.SCOPED.gfColumns,
                            tooltip  = "How your group is laid out.\n\n" .. ME:DefaultTip("2 Columns"),
                            details  = ME:Bullets({ "1 Column: everyone in one list", "2 Columns: up to 6 in each" }),
                            getFunc  = function() return zo_clamp(tonumber(Shared.SV().gfColumns) or Shared.SCOPED.gfColumns, 1, 2) end,
                            setFunc  = function(val)
                                Shared.SV().gfColumns = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Order",
                            choices  = self.orderChoices,
                            default  = Shared.SCOPED.gfOrder,
                            tooltip  = "The order your group is shown in.\n\n" .. ME:DefaultTip("All In One Default"),
                            details  = ME:TipName("Game's Default") .. "\n" .. ME:Bullets({
                                        "The same order and places as the game's group frames, so you and players on the game's frames see everyone in the same spot",
                                        "With 4 or fewer, it's one list",
                                    })
                                    .. "\n\n" .. ME:TipName("All In One Default") .. "\n" .. ME:Bullets({
                                        "Tanks first, then healers, then everyone else",
                                        "With 2 columns, the first tank goes at the top of Column 1 and the second at the top of Column 2, then healers and everyone else the same way",
                                    })
                                    .. "\n\n" .. ME:TipName("Crown's Layout") .. "\n" .. ME:Bullets({
                                        "The columns whoever has crown sets in " .. ME:TipName("Raid Layout"),
                                        "Until they send one, it works like All In One Default",
                                        "Needs 2 Columns and Group Sharing on",
                                    }),
                            getFunc  = function() return Shared.SV().gfOrder end,
                            setFunc  = function(val)
                                Shared.SV().gfOrder = val
                                GF:OnLayoutChanged()
                            end,
                        },
                        {
                            type    = "submenu",
                            name    = "Raid Layout",
                            tooltip = "For whoever has crown:\n" .. ME:Bullets({
                                "Pick who goes in Column 1 and send it to your group",
                                "Everyone else goes in Column 2",
                            }),
                            options = {
                                {
                                    type     = "checklist",
                                    name     = "Column 1",
                                    choices  = function() return GF:GroupChoices() end,
                                    default  = {},
                                    tooltip  = "Who goes in Column 1.\n" .. ME:Bullets({
                                        "Pick up to " .. Shared.MAX_COLUMN,
                                        "Everyone else goes in Column 2",
                                    }),
                                    details  = "Lists everyone in your group right now.\n\n"
                                            .. "Players who join later go in whichever column has fewer players until you send a new layout.",
                                    getFunc  = function()
                                        local saved = Shared.SV().gfRaidColumn1
                                        return type(saved) == "table" and saved or {}
                                    end,
                                    setFunc  = function(values)
                                        local kept = {}
                                        if type(values) == "table" then
                                            for i = 1, #values do
                                                if #kept < Shared.MAX_COLUMN then kept[#kept + 1] = values[i] end
                                            end
                                            if #values > Shared.MAX_COLUMN then
                                                Shared.Say("Column 1 holds " .. Shared.MAX_COLUMN .. " players. Only the first " .. Shared.MAX_COLUMN .. " were kept.")
                                            end
                                        end
                                        Shared.SV().gfRaidColumn1 = kept
                                    end,
                                },
                                {
                                    type       = "button",
                                    name       = "Send Layout",
                                    buttonText = "Send Layout",
                                    tooltip    = "Sends your layout to everyone in your group who uses " .. ME:Brand("All In One") .. " with:\n"
                                              .. ME:Bullets({ "Group Sharing on", ME:TipName("Order") .. " set to Crown's Layout" })
                                              .. "\n\n" .. ME:TipWarn("You need crown to send it."),
                                    func       = function() GF:SendRaidLayout() end,
                                },
                                {
                                    type       = "button",
                                    name       = "Clear Layout",
                                    buttonText = "Clear Layout",
                                    tooltip    = "Clears the layout for your whole group.\n\nTheir frames go back to All In One Default.",
                                    func       = function() GF:ClearRaidLayout() end,
                                },
                            },
                        },
                        {
                            type     = "dropdown",
                            name     = "Frame Text",
                            tooltip  = "What shows on the right of each name.\n\n" .. ME:DefaultTip("Ultimate Percent"),
                            details  = ME:TipName("Ultimate Percent") .. "\n" .. ME:Bullets({
                                        "How full their front and back bar ultimates are, like 80/45%",
                                        "Goes past 100% when they have more than enough, like 163/272%",
                                        "Shows Maxed at 500",
                                    }) .. "\n\n" .. ME:Bullets({
                                        "Ultimate Points: their ultimate points",
                                        "Health: their health",
                                    }),
                            choices  = self.textChoices,
                            default  = Shared.SCOPED.gfText,
                            getFunc  = function() return Shared.SV().gfText end,
                            setFunc  = function(val)
                                Shared.SV().gfText = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "toggle",
                            name     = "Show Magicka and Stamina",
                            preset   = "YES_NO",
                            default  = Shared.SCOPED.gfMagStam,
                            tooltip  = "Shows thin magicka and stamina lines along the bottom of each health bar.\n\nOnly for group members with Group Sharing on.",
                            getFunc  = function() return Shared.SV().gfMagStam end,
                            setFunc  = function(val)
                                Shared.SV().gfMagStam = val
                                GF:Render()
                            end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Crown",
                    tooltip = "Helps you find whoever has crown:\n" .. ME:Bullets({ "A marker over them", "An arrow that points to them" }),
                    options = {
                        {
                            type     = "toggle",
                            name     = "Crown Marker",
                            preset   = "YES_NO",
                            default  = Shared.SCOPED.gfLeaderMarker,
                            tooltip  = "Puts a crown icon above whoever has crown, so you can find them.\n\nYou can see it through walls.",
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().gfLeaderMarker end,
                            setFunc  = function(val)
                                Shared.SV().gfLeaderMarker = val
                                GF:UpdatePointing()
                            end,
                        },
                        {
                            type     = "slider",
                            name     = "Marker Height",
                            min      = 1, max = 12, step = 1,
                            default  = Shared.SCOPED.gfMarkerHeight,
                            tooltip  = "How high the crown icon floats above them, in meters.\n\n" .. ME:DefaultTip(Shared.SCOPED.gfMarkerHeight),
                            disabled = function() return not Shared.SV().gfShow or not Shared.SV().gfLeaderMarker end,
                            getFunc  = function() return Shared.SV().gfMarkerHeight end,
                            setFunc  = function(val) Shared.SV().gfMarkerHeight = val end,
                        },
                        {
                            type     = "toggle",
                            name     = "Crown Arrow",
                            preset   = "YES_NO",
                            default  = Shared.SCOPED.gfLeaderArrow,
                            tooltip  = "Shows an arrow on the ground around your character that points to whoever has crown, with how far away they are.\n\n"
                                    .. "It fades out when you're close to them.",
                            disabled = IsOff,
                            getFunc  = function() return Shared.SV().gfLeaderArrow end,
                            setFunc  = function(val)
                                Shared.SV().gfLeaderArrow = val
                                GF:UpdatePointing()
                            end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Ult Ready",
                    tooltip = "How bars look when an ultimate is ready.",
                    options = {
                        ColorOption("Ult Ready Color", "gfUltColor", "The health bar turns this color when that member's ultimate is ready.", true),
                        {
                            type     = "dropdown",
                            name     = "Your Ult Ready Effect",
                            choices  = self.effectChoices,
                            default  = Shared.SCOPED.gfUltEffect,
                            tooltip  = "What your bar does when your ultimates are ready.\n\n" .. ME:DefaultTip("None"),
                            details  = ME:Bullets({
                                        "None: your bar turns your " .. ME:TipName("Ult Ready Color"),
                                        "Pulse: your bar brightens and dims",
                                        ME.RainbowText("Rainbow") .. ": colors slide across your bar",
                                    }) .. "\n\n" .. ME:Bullets({
                                        "When one ultimate is ready, its icon pulses",
                                        "When both are ready, the whole bar pulses or goes rainbow",
                                    }),
                            getFunc  = function() return Shared.SV().gfUltEffect end,
                            setFunc  = function(val)
                                Shared.SV().gfUltEffect = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "dropdown",
                            name     = "Effect Shows On",
                            choices  = self.effectOnChoices,
                            default  = Shared.SCOPED.gfEffectOn,
                            tooltip  = "Whose bars pulse or go rainbow.\n\n" .. ME:DefaultTip("Only Me"),
                            details  = ME:Bullets({
                                        "Only Me: just your bar",
                                        "Everyone: every group member whose ultimates are ready, handy for raid leads calling ultimates",
                                        "Watched Ultimates: your bar, plus members whose ultimate is one you picked in " .. ME:TipName("Watched Ultimates") .. ", like your warhorns",
                                    }) .. "\n\nOther members only show if they have Group Sharing on.",
                            disabled = function() return Shared.SV().gfUltEffect == "none" end,
                            getFunc  = function() return Shared.SV().gfEffectOn end,
                            setFunc  = function(val)
                                Shared.SV().gfEffectOn = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "checklist",
                            name     = "Watched Ultimates",
                            choices  = function() return GF:UltChoices() end,
                            default  = {},
                            tooltip  = "Which ultimates make a member's bar pulse or go rainbow when " .. ME:TipName("Effect Shows On") .. " is Watched Ultimates.",
                            details  = "Lists the ultimates your group has slotted right now, plus any you've already picked.\n"
                                    .. ME:Bullets({
                                        "Pick each morph you want, like Aggressive Horn and Sturdy Horn",
                                        "Only works for members with Group Sharing on",
                                    }),
                            disabled = function() return Shared.SV().gfUltEffect == "none" or Shared.SV().gfEffectOn ~= "watched" end,
                            getFunc  = function()
                                local saved = Shared.SV().gfWatch
                                return type(saved) == "table" and saved or {}
                            end,
                            setFunc  = function(values)
                                Shared.SV().gfWatch = type(values) == "table" and values or {}
                                GF:Render()
                            end,
                        },
                        {
                            type     = "slider",
                            name     = "Pulse Speed",
                            min      = 1, max = 10, step = 1,
                            default  = Shared.SCOPED.gfPulseSpeed,
                            tooltip  = "How fast bars and ultimate icons pulse.\n" .. ME:Bullets({ "1 is the slowest", "10 is the fastest" })
                                .. "\n\n" .. ME:DefaultTip(Shared.SCOPED.gfPulseSpeed),
                            disabled = function() return Shared.SV().gfUltEffect == "none" end,
                            getFunc  = function() return Shared.SV().gfPulseSpeed end,
                            setFunc  = function(val) Shared.SV().gfPulseSpeed = val end,
                        },
                        {
                            type     = "slider",
                            name     = "Rainbow Speed",
                            min      = 1, max = 10, step = 1,
                            default  = Shared.SCOPED.gfRainbowSpeed,
                            tooltip  = "How fast the colors slide across the bar.\n" .. ME:Bullets({ "1 is the slowest", "10 is the fastest" })
                                .. "\n\n" .. ME:DefaultTip(Shared.SCOPED.gfRainbowSpeed),
                            disabled = function() return Shared.SV().gfUltEffect ~= "rainbow" end,
                            getFunc  = function() return Shared.SV().gfRainbowSpeed end,
                            setFunc  = function(val) Shared.SV().gfRainbowSpeed = val end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Changes how your group frames look:\n" .. ME:Bullets({ "Font", "Health color", "Background" }),
                    options = {
                        ME:FontOption({
                            default = Shared.SCOPED.gfFont,
                            sample  = Sample,
                            getFunc = function() return Shared.SV().gfFont end,
                            setFunc = function(val)
                                Shared.SV().gfFont = val
                                Shared.layoutKey = nil
                                GF:Render()
                                GF:ApplyPosition()
                            end,
                        }),
                        ColorOption("Health Color", "gfHealthColor", "The color of each health bar.", false),
                        ME:BackgroundOpacityOption({
                            default = Shared.SCOPED.gfOpacity,
                            getFunc = function() return Shared.SV().gfOpacity end,
                            setFunc = function(val)
                                Shared.SV().gfOpacity = val
                                GF:Render()
                            end,
                        }),
                    },
                },
            },
        },
    }
end

function GF:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

ME:RegisterFeature(GF)
