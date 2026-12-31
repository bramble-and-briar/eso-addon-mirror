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

local function ColorOption(name, key, tooltip, isUlt, defaultName)
    local pick = isUlt and ("Pick a color that's different from these, and from your " .. ME:TipName("Health Color") .. ", so they stand out.")
        or "Pick a color that's different from these so they stand out."
    return {
        type    = "colorpicker",
        name    = ME.RainbowText(name),
        default = Shared.SCOPED[key],
        tooltip = tooltip .. "\n\nAlready used on the bar:\n" .. USED_COLORS .. "\n\n" .. pick .. "\n\n" .. ME:DefaultTip(defaultName),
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
        Shared.Say("Turn on Group Sharing (top of Group) first.")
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
                return "Your own group frames, with:\n" .. ME:Bullets({ "Health and shields", ME:GameIcon("ultimate") .. "Ults", "Magicka and stamina", ME:GameIcon("crown") .. "Who has crown", "Target markers" })
                    .. "\n\n" .. ME:SavedTip(Shared.scope, "groupFrames")
            end,
            options = {
                ME:CharacterOption(Shared.scope, "groupFrames", function() GF:Refresh() end),
                {
                    type    = "toggle",
                    name    = "Enabled",
                    preset  = "YES_NO",
                    default = Shared.SCOPED.gfShow,
                    tooltip = "Shows your own group frames when you're in a group.\n" .. ME:Bullets({
                               "|cFF4040Red name|r: dead",
                               "|cFFE633Yellow name|r: being rezzed",
                               "|c4DFF4DGreen name|r: rez pending",
                               "Faded: out of range",
                               "Dimmed: offline",
                               "|cFF2626Red border|r: camp locked in Cyrodiil",
                               "Health bar in your " .. ME:TipName("Ult Ready Color") .. ": their ult is ready",
                           }) .. "\n\n" .. ME:TipWarn("Ults, magicka, stamina and camp lock need Group Sharing on for you and them.")
                           .. "\n\n" .. ME:DefaultTip("No"),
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
                    tooltip  = "Only shows your group frames in:\n" .. ME:Bullets({ "Cyrodiil", "Imperial City", "Battlegrounds" }) .. "\n\n" .. ME:DefaultTip("No"),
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
                    tooltip  = "Hides the game's own group frames while yours are on, so you don't see both.\n\n" .. ME:DefaultTip("Yes"),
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
                    tooltip = "Changes:\n" .. ME:Bullets({ "Columns", "Order", "The number next to each name", "Magicka and stamina lines" }),
                    options = {
                        {
                            type     = "dropdown",
                            name     = "Columns",
                            choices  = self.columnChoices,
                            default  = Shared.SCOPED.gfColumns,
                            tooltip  = "How your group is laid out:\n" .. ME:Bullets({ "1 Column: everyone in one list", "2 Columns: up to 6 in each" })
                                .. "\n\n" .. ME:DefaultTip("2 Columns"),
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
                            tooltip  = "The order your group is shown in:\n" .. ME:Bullets({
                                        "Game's Default: the same order as the game's group frames, so everyone is in the same spot for you and players on the game's frames",
                                        "All In One Default: tanks, then healers, then DDs, split across both columns",
                                        "Crown's Layout: the columns whoever has crown sends from " .. ME:TipName("Raid Layout") .. ". Until they send one, it's like All In One Default",
                                    })
                                    .. "\n\nCrown's Layout needs 2 Columns and Group Sharing on.\n\n" .. ME:DefaultTip("All In One Default"),
                            getFunc  = function() return Shared.SV().gfOrder end,
                            setFunc  = function(val)
                                Shared.SV().gfOrder = val
                                GF:OnLayoutChanged()
                            end,
                        },
                        {
                            type    = "submenu",
                            name    = "Raid Layout",
                            tooltip = function()
                                return "For whoever has " .. ME:GameIcon("crown") .. "crown: pick who goes in Column 1 and send it to your group. Everyone else goes in Column 2."
                            end,
                            options = {
                                {
                                    type     = "checklist",
                                    name     = "Column 1",
                                    choices  = function() return GF:GroupChoices() end,
                                    default  = {},
                                    details  = "Who goes in Column 1, out of everyone in your group right now.\n" .. ME:Bullets({
                                        "Pick up to " .. Shared.MAX_COLUMN,
                                        "Everyone else goes in Column 2",
                                    }) .. "\n\nPlayers who join later go in the column with fewer players until you send a new layout.\n\n" .. ME:DefaultTip("None"),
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
                                                Shared.Say("Column 1 fits " .. Shared.MAX_COLUMN .. ". Kept the first " .. Shared.MAX_COLUMN .. ".")
                                            end
                                        end
                                        Shared.SV().gfRaidColumn1 = kept
                                    end,
                                },
                                {
                                    type       = "button",
                                    name       = "Send Layout",
                                    buttonText = "Send Layout",
                                    tooltip    = function()
                                        return "Sends your layout to everyone in your group who uses " .. ME:Title() .. " with:\n"
                                            .. ME:Bullets({ "Group Sharing on", ME:TipName("Order") .. " set to Crown's Layout" })
                                            .. "\n\n" .. ME:TipWarn("You need crown to send it.")
                                    end,
                                    func       = function() GF:SendRaidLayout() end,
                                },
                                {
                                    type       = "button",
                                    name       = "Clear Layout",
                                    buttonText = "Clear Layout",
                                    tooltip    = "Clears the layout for your whole group. Their frames go back to All In One Default.",
                                    func       = function() GF:ClearRaidLayout() end,
                                },
                            },
                        },
                        {
                            type     = "dropdown",
                            name     = "Number Shown",
                            tooltip  = "The number on the right of each name:\n" .. ME:Bullets({
                                        "Ult %: how full their front and back bar ults are, like 80/45%. Goes past 100% when they have more than enough, and shows Maxed at 500 points",
                                        "Ult Points: their ult points",
                                        "Health: their health",
                                    }) .. "\n\n" .. ME:DefaultTip("Ult %"),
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
                            tooltip  = "Shows thin magicka and stamina lines along the bottom of each health bar.\n\nOnly for group members with Group Sharing on.\n\n" .. ME:DefaultTip("No"),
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
                    tooltip = function()
                        return "Helps you find whoever has " .. ME:GameIcon("crown") .. "crown:\n" .. ME:Bullets({ "A crown over their head", "An arrow that points to them" })
                    end,
                    options = {
                        {
                            type     = "toggle",
                            name     = "Crown Marker",
                            preset   = "YES_NO",
                            default  = Shared.SCOPED.gfLeaderMarker,
                            tooltip  = function()
                                return "Puts a " .. ME:GameIcon("crown") .. "crown above whoever has crown, so you can find them. You can see it through walls.\n\n" .. ME:DefaultTip("No")
                            end,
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
                            tooltip  = "How high the crown floats above their head, in meters.\n\n" .. ME:DefaultTip(Shared.SCOPED.gfMarkerHeight),
                            disabled = function() return not Shared.SV().gfShow or not Shared.SV().gfLeaderMarker end,
                            getFunc  = function() return Shared.SV().gfMarkerHeight end,
                            setFunc  = function(val) Shared.SV().gfMarkerHeight = val end,
                        },
                        {
                            type     = "toggle",
                            name     = "Crown Arrow",
                            preset   = "YES_NO",
                            default  = Shared.SCOPED.gfLeaderArrow,
                            tooltip  = "Shows an arrow on the ground around you that points to whoever has crown, with how far away they are.\n\n"
                                    .. "It fades out when you're close.\n\n" .. ME:DefaultTip("No"),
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
                    name    = "Ult Ready Effects",
                    tooltip = function()
                        return "How health bars show that someone's " .. ME:GameIcon("ultimate") .. "ult is ready."
                    end,
                    options = {
                        ColorOption("Ult Ready Color", "gfUltColor", "A health bar turns this color when that member's ult is ready.", true, "Teal"),
                        {
                            type     = "dropdown",
                            name     = "Your Ult Ready Effect",
                            choices  = self.effectChoices,
                            default  = Shared.SCOPED.gfUltEffect,
                            tooltip  = "What your bar does when your ults are ready:\n" .. ME:Bullets({
                                        "None: your bar turns your " .. ME:TipName("Ult Ready Color"),
                                        "Pulse: your bar brightens and dims",
                                        ME.RainbowText("Rainbow") .. ": colors slide across your bar",
                                    }) .. "\n\nWhen one ult is ready, its icon pulses. When both are, the whole bar does.\n\n" .. ME:DefaultTip("None"),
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
                            tooltip  = "Whose bars pulse or go rainbow:\n" .. ME:Bullets({
                                        "Only Me: just your bar",
                                        "Everyone: anyone whose ults are ready, handy for raid leads calling ults",
                                        "Watched Ults: your bar, plus anyone with an ult you picked in " .. ME:TipName("Watched Ults") .. ", like warhorns",
                                    }) .. "\n\nOther members only show with Group Sharing on.\n\n" .. ME:DefaultTip("Only Me"),
                            disabled = function() return Shared.SV().gfUltEffect == "none" end,
                            getFunc  = function() return Shared.SV().gfEffectOn end,
                            setFunc  = function(val)
                                Shared.SV().gfEffectOn = val
                                GF:Render()
                            end,
                        },
                        {
                            type     = "checklist",
                            name     = "Watched Ults",
                            choices  = function() return GF:UltChoices() end,
                            default  = {},
                            details  = "Which ults make a member's bar pulse or go rainbow, when " .. ME:TipName("Effect Shows On") .. " is Watched Ults.\n\n"
                                    .. "Lists the ults your group has slotted right now, plus any you already picked.\n"
                                    .. ME:Bullets({
                                        "Pick each morph you want, like Aggressive Horn and Sturdy Horn",
                                        "Only works for members with Group Sharing on",
                                    }) .. "\n\n" .. ME:DefaultTip("None"),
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
                            tooltip  = "How fast bars and ult icons pulse, from 1 (slowest) to 10 (fastest).\n\n" .. ME:DefaultTip(Shared.SCOPED.gfPulseSpeed),
                            disabled = function() return Shared.SV().gfUltEffect == "none" end,
                            getFunc  = function() return Shared.SV().gfPulseSpeed end,
                            setFunc  = function(val) Shared.SV().gfPulseSpeed = val end,
                        },
                        {
                            type     = "slider",
                            name     = "Rainbow Speed",
                            min      = 1, max = 10, step = 1,
                            default  = Shared.SCOPED.gfRainbowSpeed,
                            tooltip  = "How fast the colors slide across the bar, from 1 (slowest) to 10 (fastest).\n\n" .. ME:DefaultTip(Shared.SCOPED.gfRainbowSpeed),
                            disabled = function() return Shared.SV().gfUltEffect ~= "rainbow" end,
                            getFunc  = function() return Shared.SV().gfRainbowSpeed end,
                            setFunc  = function(val) Shared.SV().gfRainbowSpeed = val end,
                        },
                    },
                },
                {
                    type    = "submenu",
                    name    = "Appearance",
                    tooltip = "Changes how your group frames look:\n" .. ME:Bullets({ "Font", "Health color", "How see-through the background is" }),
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
                        ColorOption("Health Color", "gfHealthColor", "The color of each health bar.", false, "Dark red"),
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
