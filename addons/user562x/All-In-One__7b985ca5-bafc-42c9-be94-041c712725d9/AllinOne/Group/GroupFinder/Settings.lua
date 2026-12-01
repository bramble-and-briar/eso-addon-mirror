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
        tooltip = "Which " .. what .. " groups it checks.\n\n"
               .. "Off: doesn't check them.\n"
               .. "Normal: normal groups only.\n"
               .. "Veteran: veteran groups only.\n"
               .. "All: normal and veteran groups.",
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
        tooltip  = "Which ones set off your alarm.\n\n" .. note,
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
        tooltip = "Checks the Group Finder for you and lists matching groups on screen while you play.",
        options = {
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = Shared.DEFAULTS.groupFinderShow,
                tooltip = "Checks the Group Finder for you and lists matching groups on screen. "
                       .. "It pauses while the Group Finder is open or while your own group is listed. "
                       .. "You can also turn it on or off with Monitor in the Group Finder.",
                getFunc = function() return Shared.SV().groupFinderShow end,
                setFunc = function(val)
                    Shared.SV().groupFinderShow = val
                    GF:Refresh(val)
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = "Shows sample groups here so you can see your changes. "
                       .. "Stays on until you turn it off or leave the settings.",
                getFunc = function() return GF.preview end,
                setFunc = function(val) GF:SetPreview(val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = "Move it with the left stick. Right stick up and down scales it, left and right stretches it wider or narrower.",
                func       = function() GF:StartMove() end,
            },
            {
                type    = "toggle",
                name    = "Close on Join",
                preset  = "YES_NO",
                default = Shared.DEFAULTS.groupFinderCloseOnJoin,
                tooltip = "Turns Group Finder off when you join a group.",
                getFunc = function() return Shared.SV().groupFinderCloseOnJoin end,
                setFunc = function(val) Shared.SV().groupFinderCloseOnJoin = val end,
            },
            {
                type    = "dropdown",
                name    = "Role",
                choices = self.roleChoices,
                default = Shared.DEFAULTS.groupFinderRole,
                tooltip = "Only shows groups that still have room for this role. Any shows every group.",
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
                tooltip = "Other groups it checks.",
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
                tooltip = "Plays a sound and highlights the groups you pick.",
                options = {
                    {
                        type    = "toggle",
                        name    = "Enabled",
                        preset  = "YES_NO",
                        default = Shared.DEFAULTS.groupFinderAlarm,
                        tooltip = "Plays a sound and highlights a group in red when it's one you picked below. "
                               .. "With nothing picked, it stays quiet.\n\n"
                               .. "It only works for groups Group Finder is checking, so turn on their category in Categories too.",
                        getFunc = function() return Shared.SV().groupFinderAlarm end,
                        setFunc = function(val)
                            Shared.SV().groupFinderAlarm = val
                            Shared.RecolorRows()
                            Shared.RescanSoon()
                        end,
                    },
                    PickOption("Dungeons", "groupFinderAlarmDungeons", self.alarmDungeonChoices,
                        "All Dungeons covers every dungeon group. Groups that don't name a dungeon count for any dungeon you pick.\n\nDungeons also has to be on in Categories.", AlarmOff),
                    PickOption("Trials", "groupFinderAlarmTrials", self.alarmTrialChoices,
                        "All Trials covers every trial group. Groups that don't name a trial count for any trial you pick.\n\nTrials also has to be on in Categories.", AlarmOff),
                    PickOption("Arenas", "groupFinderAlarmArenas", self.alarmArenaChoices,
                        "All Arenas covers every arena group. Groups that don't name an arena count for any arena you pick.\n\nArenas also has to be on in Categories.", AlarmOff),
                    PickOption("Other", "groupFinderAlarmOther", self.otherChoices,
                        "The ones you pick also have to be checked in Other Categories.", AlarmOff),
                    {
                        type     = "dropdown",
                        name     = "Alarm Sound",
                        choices  = self.soundChoices,
                        default  = Shared.DEFAULTS.groupFinderAlarmSound,
                        tooltip  = "The sound it plays. You'll hear it when you pick one.",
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
                tooltip = "Font, size and background for your group list.",
                options = {
                    {
                        type    = "dropdown",
                        name    = "Font",
                        tooltip = "Some fonts look bigger or smaller than others. Default is Gamepad Medium.",
                        choices = ME.FONT_CHOICES,
                        default = Shared.DEFAULTS.groupFinderFont,
                        sample  = function() return "Lair of Maarselok", Shared.SampleFont(), 1, 1, 1 end,
                        getFunc = function() return Shared.SV().groupFinderFont end,
                        setFunc = function(val)
                            Shared.SV().groupFinderFont = val
                            GF:Render()
                        end,
                    },
                    {
                        type    = "slider",
                        name    = "Width",
                        min     = Shared.WIDTH_MIN, max = Shared.WIDTH_MAX, step = 10,
                        default = Shared.DEFAULTS.groupFinderWidth,
                        tooltip = "How wide the list is. Default is " .. Shared.DEFAULTS.groupFinderWidth .. ".",
                        getFunc = function() return Shared.SV().groupFinderWidth end,
                        setFunc = function(val)
                            Shared.SV().groupFinderWidth = val
                            GF:Render()
                        end,
                    },
                    {
                        type    = "slider",
                        name    = "Visible Listings",
                        min     = Shared.ROWS_MIN, max = Shared.ROWS_MAX, step = 1,
                        default = Shared.DEFAULTS.groupFinderRows,
                        tooltip = "How many groups the list shows at once. Default is " .. Shared.DEFAULTS.groupFinderRows .. ".",
                        getFunc = function() return Shared.SV().groupFinderRows end,
                        setFunc = function(val)
                            Shared.SV().groupFinderRows = val
                            GF:Render()
                        end,
                    },
                    {
                        type    = "toggle",
                        name    = "Background",
                        preset  = "YES_NO",
                        default = Shared.DEFAULTS.groupFinderBackground,
                        tooltip = "Puts a black box behind the list so it's easier to read.",
                        getFunc = function() return Shared.SV().groupFinderBackground end,
                        setFunc = function(val)
                            Shared.SV().groupFinderBackground = val
                            GF:ApplyBox()
                        end,
                    },
                    {
                        type     = "slider",
                        name     = "Background Opacity",
                        min      = 0, max = 100, step = 5,
                        default  = Shared.DEFAULTS.groupFinderBackgroundOpacity,
                        tooltip  = "Default is " .. Shared.DEFAULTS.groupFinderBackgroundOpacity .. ".",
                        disabled = function() return not Shared.SV().groupFinderBackground end,
                        getFunc  = function() return Shared.SV().groupFinderBackgroundOpacity end,
                        setFunc  = function(val)
                            Shared.SV().groupFinderBackgroundOpacity = val
                            GF:ApplyBox()
                        end,
                    },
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
