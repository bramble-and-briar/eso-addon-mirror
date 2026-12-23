local ME = AllinOne
local TT = ME.TrialTimer
local Shared = TT.share

--------------------------------------------------
-- Config
--------------------------------------------------
local TRIAL_KEYS = {
    time     = "trialTimerTime",
    vitality = "trialTimerVitality",
    deaths   = "trialTimerTrialDeaths",
    score    = "trialTimerScore",
    best     = "trialTimerBest",
}

local ARCHIVE_KEYS = {
    time     = "trialTimerArchiveTime",
    revives  = "trialTimerArchiveRevives",
    deaths   = "trialTimerDeaths",
    score    = "trialTimerArchiveScore",
    progress = "trialTimerProgress",
}

--------------------------------------------------
-- Settings
--------------------------------------------------
function TT:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
end

local function ChecklistGet(choices, keys)
    local sv = Shared.SV()
    local values = {}
    for i = 1, #choices do
        local value = choices[i].value
        if sv[keys[value]] then values[#values + 1] = value end
    end
    return values
end

local function ChecklistSet(keys, values)
    local sv = Shared.SV()
    local set = {}
    if type(values) == "table" then
        for i = 1, #values do set[values[i]] = true end
    end
    for value, key in pairs(keys) do
        sv[key] = set[value] == true
    end
    TT:Render(true)
end

local function AllValues(choices)
    local values = {}
    for i = 1, #choices do values[#values + 1] = choices[i].value end
    return values
end

function TT:SubmenuOption()
    local function TrialOff() return not Shared.SV().trialTimerShow end
    local function ArchiveOff() return not Shared.SV().trialTimerArchive end
    local function BothOff() return TrialOff() and ArchiveOff() end
    local previewNote = "\n\nOnly one preview shows at a time."

    return {
        type    = "submenu",
        name    = "Trial & Archive Timer",
        tooltip = "Shows a timer on screen:\n" .. ME:Bullets({
            "In vet trials and arenas: your time, vitality, deaths and score",
            "In the Infinite Archive: your run and progress",
        }),
        options = {
            { type = "header", name = "Trials" },
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = Shared.DEFAULTS.trialTimerShow,
                tooltip = "Shows your time, vitality, deaths and score on screen in a vet trial.\n"
                       .. ME:Bullets({ "Also works in arenas", "Stays up after the trial ends until you leave" })
                       .. "\n\n" .. ME:DefaultTip("No"),
                getFunc = function() return Shared.SV().trialTimerShow end,
                setFunc = function(val)
                    Shared.SV().trialTimerShow = val
                    TT:Refresh()
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = AllinOne:PreviewTip("your trial timer") .. previewNote,
                getFunc = function() return TT.previewTrial end,
                setFunc = function(val) TT:SetPreview("trial", val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = "Places your timer for trials.\n\n" .. AllinOne:MoveTip(),
                func       = function() TT:StartMove("trial") end,
            },
            {
                type     = "checklist",
                name     = "Show",
                choices  = self.trialChoices,
                default  = AllValues(self.trialChoices),
                details  = "What your trial timer shows:\n" .. ME:Bullets({
                            "Time: how long the trial has been going",
                            "Vitality: how many revives your group has left",
                            "Deaths: how many times your group has died",
                            "Score: your score so far",
                            "Best Score: your best score for this trial",
                        }) .. "\n\n" .. ME:DefaultTip("All of them"),
                disabled = TrialOff,
                getFunc  = function() return ChecklistGet(TT.trialChoices, TRIAL_KEYS) end,
                setFunc  = function(values) ChecklistSet(TRIAL_KEYS, values) end,
            },
            {
                type     = "toggle",
                name     = "Hide Game's Score",
                preset   = "YES_NO",
                default  = Shared.DEFAULTS.trialTimerHideGameScore,
                tooltip  = "While your trial timer is up, hides the game's own:\n" .. ME:Bullets({
                            "Lives and score that pop up in the bottom left",
                            "Score in your loot log",
                        }) .. "\n\nYour timer already shows them.\n\n" .. ME:DefaultTip("No"),
                disabled = TrialOff,
                getFunc  = function() return Shared.SV().trialTimerHideGameScore end,
                setFunc  = function(val)
                    Shared.SV().trialTimerHideGameScore = val
                    TT:ApplyGameHiding()
                end,
            },
            { type = "header", name = "Infinite Archive" },
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = Shared.DEFAULTS.trialTimerArchive,
                tooltip = "Shows your Infinite Archive run on screen:\n" .. ME:Bullets({
                    "Time, revives left, deaths and score",
                    "Your Arc, Cycle and Stage",
                    "Stages until the next Cycle Boss and Arc Boss",
                }) .. "\n\nEvery Cycle is 3 stages, and the 3rd is the Cycle Boss. After 5 Cycles comes the Arc Boss, " .. Shared.ARCHIVE.arcBoss
                    .. ". Cycle Bosses are random, so it can't say which one is next.\n\n" .. ME:DefaultTip("No"),
                getFunc = function() return Shared.SV().trialTimerArchive end,
                setFunc = function(val)
                    Shared.SV().trialTimerArchive = val
                    TT:Refresh()
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = AllinOne:PreviewTip("your Infinite Archive timer") .. previewNote,
                getFunc = function() return TT.previewArchive end,
                setFunc = function(val) TT:SetPreview("archive", val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = "Places your timer for the Infinite Archive, separate from your trial timer.\n\n" .. AllinOne:MoveTip(),
                func       = function() TT:StartMove("archive") end,
            },
            {
                type     = "checklist",
                name     = "Show",
                choices  = self.archiveChoices,
                default  = AllValues(self.archiveChoices),
                details  = "What your Infinite Archive timer shows:\n" .. ME:Bullets({
                            "Time: how long the run has been going",
                            "Revives: how many revives you have left",
                            "Deaths: how many times you and your duo partner died",
                            "Score: your score so far",
                            "Progress: your Arc, Cycle and Stage, and stages until the next boss",
                        }) .. "\n\n" .. ME:DefaultTip("All of them"),
                disabled = ArchiveOff,
                getFunc  = function() return ChecklistGet(TT.archiveChoices, ARCHIVE_KEYS) end,
                setFunc  = function(values) ChecklistSet(ARCHIVE_KEYS, values) end,
            },
            {
                type     = "toggle",
                name     = "Hide Game's Score",
                preset   = "YES_NO",
                default  = Shared.DEFAULTS.trialTimerArchiveHideGameScore,
                tooltip  = "While your Infinite Archive timer is up, hides the game's own:\n" .. ME:Bullets({
                            "Lives and score that pop up in the bottom left",
                            "Score in your loot log",
                        }) .. "\n\nYour timer already shows them.\n\n" .. ME:DefaultTip("No"),
                disabled = ArchiveOff,
                getFunc  = function() return Shared.SV().trialTimerArchiveHideGameScore end,
                setFunc  = function(val)
                    Shared.SV().trialTimerArchiveHideGameScore = val
                    TT:ApplyGameHiding()
                end,
            },
            {
                type     = "toggle",
                name     = "Hide Archive Tracker",
                preset   = "YES_NO",
                default  = Shared.DEFAULTS.trialTimerHideArchiveTracker,
                tooltip  = "While your Infinite Archive timer is up, hides the game's Infinite Archive box under your quest tracker. Your timer already shows your Arc, Cycle and Stage, and your quests still show.\n\n"
                        .. ME:DefaultTip("No"),
                disabled = ArchiveOff,
                getFunc  = function() return Shared.SV().trialTimerHideArchiveTracker end,
                setFunc  = function(val)
                    Shared.SV().trialTimerHideArchiveTracker = val
                    TT:ApplyGameHiding()
                end,
            },
            {
                type     = "submenu",
                name     = "Appearance",
                tooltip  = "Changes how your timer looks, for trials and the Infinite Archive.",
                disabled = BothOff,
                options  = {
                    ME:FontOption({
                        default  = Shared.DEFAULTS.trialTimerFont,
                        disabled = BothOff,
                        sample   = function()
                            local r, g, b = Shared.TextColor()
                            return Shared.SampleText(), Shared.SampleFont(), r, g, b
                        end,
                        getFunc  = function() return Shared.SV().trialTimerFont end,
                        setFunc  = function(val)
                            Shared.SV().trialTimerFont = val
                            TT:Render(true)
                        end,
                    }),
                    {
                        type     = "colorpicker",
                        name     = ME.RainbowText("Text Color"),
                        default  = Shared.DEFAULTS.trialTimerColor,
                        tooltip  = "The color of your timer's text, for trials and the Infinite Archive.\n\n" .. ME:DefaultTip("White"),
                        disabled = BothOff,
                        sample   = function()
                            local r, g, b = Shared.TextColor()
                            return Shared.SampleText(), Shared.SampleFont(), r, g, b
                        end,
                        getFunc  = function()
                            local r, g, b = Shared.TextColor()
                            return r, g, b, 1
                        end,
                        setFunc  = function(r, g, b)
                            Shared.SV().trialTimerColor = { r = r, g = g, b = b, a = 1 }
                            TT:Render(true)
                        end,
                    },
                    ME:BackgroundOption({
                        default  = Shared.DEFAULTS.trialTimerBackground,
                        what     = "your timer",
                        disabled = BothOff,
                        getFunc  = function() return Shared.SV().trialTimerBackground end,
                        setFunc  = function(val)
                            Shared.SV().trialTimerBackground = val
                            TT:ApplyBox()
                        end,
                    }),
                    ME:BackgroundOpacityOption({
                        default  = Shared.DEFAULTS.trialTimerBackgroundOpacity,
                        disabled = function() return BothOff() or not Shared.SV().trialTimerBackground end,
                        getFunc  = function() return Shared.SV().trialTimerBackgroundOpacity end,
                        setFunc  = function(val)
                            Shared.SV().trialTimerBackgroundOpacity = val
                            TT:ApplyBox()
                        end,
                    }),
                },
            },
        },
    }
end

function TT:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and Shared.IsPreviewing() then
        self.previewArchive = false
        self:SetPreview("trial", false)
    end
end
