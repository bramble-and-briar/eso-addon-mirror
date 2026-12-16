local ME = AllinOne
local GF = ME.GroupFinder
local DT = ME.DungeonsTrials
local Shared = GF.share

--------------------------------------------------
-- Settings
--------------------------------------------------
function GF:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
end

local function ModeOption(name, key, what)
    return {
        type    = "dropdown",
        name    = name,
        choices = GF.modeChoices,
        default = Shared.DEFAULTS[key],
        tooltip = "Which " .. what .. " groups it checks:\n" .. ME:Bullets({
                   "Off: doesn't check them",
                   "Normal: normal groups only",
                   "Veteran: vet groups only",
                   "All: normal and vet groups",
               }) .. "\n\n" .. ME:DefaultTip("Off"),
        getFunc = function() return Shared.SV()[key] end,
        setFunc = function(val)
            Shared.SV()[key] = val
            Shared.RefreshCategories()
            GF:QueueRender()
        end,
    }
end

local function PickOption(name, key, choices, note, disabled)
    return {
        type     = "checklist",
        name     = name,
        choices  = choices,
        default  = {},
        details  = "Which ones set off your alarm.\n\n" .. note .. "\n\n" .. ME:DefaultTip("None"),
        disabled = disabled,
        getFunc  = function() return Shared.PickList(Shared.SV()[key]) end,
        setFunc  = function(values)
            Shared.SV()[key] = Shared.PickList(values)
            Shared.RecolorRows()
            Shared.RescanSoon()
        end,
    }
end

function GF:SubmenuOption()
    if not Shared.ApiReady() then return nil end
    local function AlarmOff() return not Shared.SV().groupFinderAlarm end

    return {
        type    = "submenu",
        name    = "Group Finder",
        tooltip = "Keeps checking the Group Finder for you and lists matching groups on screen while you play.",
        options = {
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = Shared.DEFAULTS.groupFinderShow,
                tooltip = "Keeps checking the Group Finder for you and lists matching groups on screen.\n\nIt pauses while:\n"
                       .. ME:Bullets({ "The Group Finder is open", "Your own group is listed" })
                       .. "\n\nIt uses the filters you set in the Group Finder, so you see the same groups as there. It also hides groups that need more CP than you have."
                       .. "\n\nWhen the Group Finder is slow, it checks less often until it works again."
                       .. "\n\nYou can also turn it on or off in the Group Finder: press " .. ME:Button("RS") .. " Monitor.\n\n" .. ME:DefaultTip("No"),
                getFunc = function() return Shared.SV().groupFinderShow end,
                setFunc = function(val)
                    Shared.SV().groupFinderShow = val
                    GF:Refresh(val)
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = ME:PreviewTip("sample groups"),
                getFunc = function() return GF.preview end,
                setFunc = function(val) GF:SetPreview(val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = AllinOne:MoveTip(),
                func       = function() GF:StartMove() end,
            },
            {
                type    = "toggle",
                name    = "Close on Join",
                preset  = "YES_NO",
                default = Shared.DEFAULTS.groupFinderCloseOnJoin,
                tooltip = "Turns off the group list when you join a group, so it stops checking.\n\n" .. ME:DefaultTip("Yes"),
                getFunc = function() return Shared.SV().groupFinderCloseOnJoin end,
                setFunc = function(val) Shared.SV().groupFinderCloseOnJoin = val end,
            },
            {
                type    = "dropdown",
                name    = "Role",
                choices = self.roleChoices,
                default = Shared.DEFAULTS.groupFinderRole,
                tooltip = "Only shows groups that still need this role:\n" .. ME:Bullets({
                    "Any: every group",
                    "DD, Tank or Healer: groups with a spot for that role",
                }) .. "\n\n" .. ME:DefaultTip("Any"),
                getFunc = function() return Shared.SV().groupFinderRole end,
                setFunc = function(val)
                    Shared.SV().groupFinderRole = val
                    Shared.RescanSoon()
                end,
            },
            { type = "header", name = "Categories" },
            ModeOption("Dungeons", "groupFinderDungeons", "dungeon"),
            ModeOption("Arenas", "groupFinderArenas", "arena"),
            ModeOption("Trials", "groupFinderTrials", "trial"),
            {
                type    = "checklist",
                name    = "Other Categories",
                choices = self.otherChoices,
                default = {},
                details = "Other groups it checks:\n" .. ME:Bullets({ "Infinite Archive", "PvP", "Zone", "Custom" }) .. "\n\n" .. ME:DefaultTip("None"),
                getFunc = function()
                    local sv = Shared.SV()
                    local values = {}
                    for i = 1, #GF.otherChoices do
                        local value = GF.otherChoices[i].value
                        if sv[Shared.OTHER_KEYS[value]] then values[#values + 1] = value end
                    end
                    return values
                end,
                setFunc = function(values)
                    local sv = Shared.SV()
                    local set = {}
                    if type(values) == "table" then
                        for i = 1, #values do set[values[i]] = true end
                    end
                    for value, key in pairs(Shared.OTHER_KEYS) do
                        sv[key] = set[value] == true
                    end
                    Shared.RefreshCategories()
                    GF:QueueRender()
                end,
            },
            {
                type    = "submenu",
                name    = "Alarm",
                tooltip = "Plays a sound and turns a group red when it's one you're looking for.",
                options = {
                    {
                        type    = "toggle",
                        name    = "Enabled",
                        preset  = "YES_NO",
                        default = Shared.DEFAULTS.groupFinderAlarm,
                        tooltip = "Plays a sound and turns a group red when it's one you picked below.\n"
                               .. ME:Bullets({
                                   "With nothing picked, it stays quiet",
                                   "Only works for groups it's checking, so turn on their category in " .. ME:TipName("Categories") .. " too",
                               }) .. "\n\n" .. ME:DefaultTip("No"),
                        getFunc = function() return Shared.SV().groupFinderAlarm end,
                        setFunc = function(val)
                            Shared.SV().groupFinderAlarm = val
                            Shared.RecolorRows()
                            Shared.RescanSoon()
                        end,
                    },
                    PickOption("Dungeons", "groupFinderAlarmDungeons", self.alarmDungeonChoices,
                        ME:Bullets({ "All Dungeons covers every dungeon group", "Groups that don't name a dungeon count for any dungeon you pick" }) .. "\n\n" .. ME:TipName("Dungeons") .. " also has to be on in " .. ME:TipName("Categories") .. ".", AlarmOff),
                    PickOption("Trials", "groupFinderAlarmTrials", self.alarmTrialChoices,
                        ME:Bullets({ "All Trials covers every trial group", "Groups that don't name a trial count for any trial you pick" }) .. "\n\n" .. ME:TipName("Trials") .. " also has to be on in " .. ME:TipName("Categories") .. ".", AlarmOff),
                    PickOption("Arenas", "groupFinderAlarmArenas", self.alarmArenaChoices,
                        ME:Bullets({ "All Arenas covers every arena group", "Groups that don't name an arena count for any arena you pick" }) .. "\n\n" .. ME:TipName("Arenas") .. " also has to be on in " .. ME:TipName("Categories") .. ".", AlarmOff),
                    PickOption("Other", "groupFinderAlarmOther", self.otherChoices,
                        "The ones you pick also have to be checked in " .. ME:TipName("Other Categories") .. ".", AlarmOff),
                    {
                        type     = "dropdown",
                        name     = "Alarm Sound",
                        choices  = self.soundChoices,
                        default  = Shared.DEFAULTS.groupFinderAlarmSound,
                        tooltip  = "The sound the alarm plays. You hear it when you pick one.\n\n" .. ME:DefaultTip("Duel Started"),
                        disabled = AlarmOff,
                        getFunc  = function() return Shared.SV().groupFinderAlarmSound end,
                        setFunc  = function(val)
                            if Shared.SV().groupFinderAlarmSound == val then return end
                            Shared.SV().groupFinderAlarmSound = val
                            Shared.PlayAlarm(val)
                        end,
                    },
                },
            },
            {
                type    = "submenu",
                name    = "Appearance",
                tooltip = "Changes how your group list looks:\n" .. ME:Bullets({ "Font", "Size", "Black box behind it" }),
                options = {
                    ME:FontOption({
                        default = Shared.DEFAULTS.groupFinderFont,
                        sample  = function() return "Lair of Maarselok", Shared.SampleFont(), 1, 1, 1 end,
                        getFunc = function() return Shared.SV().groupFinderFont end,
                        setFunc = function(val)
                            Shared.SV().groupFinderFont = val
                            GF:Render()
                        end,
                    }),
                    {
                        type    = "slider",
                        name    = "Width",
                        min     = Shared.WIDTH_MIN, max = Shared.WIDTH_MAX, step = 10,
                        default = Shared.DEFAULTS.groupFinderWidth,
                        tooltip = "How wide the group list is.\n\n" .. ME:DefaultTip(Shared.DEFAULTS.groupFinderWidth),
                        getFunc = function() return Shared.SV().groupFinderWidth end,
                        setFunc = function(val)
                            Shared.SV().groupFinderWidth = val
                            GF:Render()
                        end,
                    },
                    {
                        type    = "slider",
                        name    = "Groups Shown",
                        min     = Shared.ROWS_MIN, max = Shared.ROWS_MAX, step = 1,
                        default = Shared.DEFAULTS.groupFinderRows,
                        tooltip = "How many groups the list shows at once.\n\n" .. ME:DefaultTip(Shared.DEFAULTS.groupFinderRows),
                        getFunc = function() return Shared.SV().groupFinderRows end,
                        setFunc = function(val)
                            Shared.SV().groupFinderRows = val
                            GF:Render()
                        end,
                    },
                    ME:BackgroundOption({
                        default = Shared.DEFAULTS.groupFinderBackground,
                        what    = "the list",
                        getFunc = function() return Shared.SV().groupFinderBackground end,
                        setFunc = function(val)
                            Shared.SV().groupFinderBackground = val
                            GF:ApplyBox()
                        end,
                    }),
                    ME:BackgroundOpacityOption({
                        default  = Shared.DEFAULTS.groupFinderBackgroundOpacity,
                        disabled = function() return not Shared.SV().groupFinderBackground end,
                        getFunc  = function() return Shared.SV().groupFinderBackgroundOpacity end,
                        setFunc  = function(val)
                            Shared.SV().groupFinderBackgroundOpacity = val
                            GF:ApplyBox()
                        end,
                    }),
                },
            },
        },
    }
end

function GF:OnSettingsState(newState)
    if newState == SCENE_SHOWING then Shared.LoadActivityNames() end
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

ME:RegisterFeature(GF)
