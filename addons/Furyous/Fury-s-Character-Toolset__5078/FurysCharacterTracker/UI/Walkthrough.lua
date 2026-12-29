-- Start here: a short guide in LibFury's guide window, with the real switches in it. It opens by itself
-- with the board the first time on a new install; the Start here button on the board, the settings page
-- and /fct start bring it back. "How the board works" (last step, and /fct guide) is a page of its own.
local CT = FurysCharacterTracker
local X = CT.TEXT
local Walk = {}
CT.Walkthrough = Walk

local G   -- LibFury's guide parts; the theme is made after this file ran

local function Switch(field)
    for _, switch in ipairs(X.SWITCHES) do
        if switch.field == field then return switch end
    end
end

-- One check box per switch, the same saved value as the settings page.
-- Suggested = true adds the (suggested) tag; the switch still starts off and is the user's click.
local function Checkbox(field, hint, suggested)
    local switch = Switch(field)
    return { type = "checkbox", name = switch.label, hint = hint,
        tooltip = string.format(GetString(SI_FURYSCHARACTERTRACKER_TURNED_ON_ABOUT), switch.about), suggested = suggested,
        getFunc = function() return CT.Pages.SwitchOn(switch) end,
        setFunc = function(on) CT.SetSwitch(switch, on) end }
end

-- A button that opens the board (on one tab if `view` is given) next to the guide.
local function BoardButton(name, hint, tooltip, view)
    return { type = "button", name = name, hint = hint, tooltip = GetString(tooltip),
        func = function()
            CT.sv.startShown = true   -- the guide is already open: don't restart it on step 1
            CT.Window:Show(view)
        end }
end

local function Leave(name, hint, tooltip, Open)
    return { type = "button", name = name, width = "half", hint = hint, tooltip = tooltip and GetString(tooltip),
        func = function()
            Walk:Hide()
            Open()
        end }
end

local function StepWelcome()
    return G.Welcome(SI_FURYSCHARACTERTRACKER_WELCOME_TO_FURY_S_CHARACTER_TRACKER, SI_FURYSCHARACTERTRACKER_SH1_IDEA,
        { SI_FURYSCHARACTERTRACKER_SH1_2_1, SI_FURYSCHARACTERTRACKER_SH1_2_2, SI_FURYSCHARACTERTRACKER_SH1_2_3,
          SI_FURYSCHARACTERTRACKER_SH1_2_4, SI_FURYSCHARACTERTRACKER_SH1_2_5 },
        { G.Know(SI_FURYSCHARACTERTRACKER_SH1_3) })
end

local function StepOpen()
    return { title = SI_FURYSCHARACTERTRACKER_SH2_TITLE, idea = SI_FURYSCHARACTERTRACKER_SH2_IDEA, controls = {
        BoardButton(SI_FURYSCHARACTERTRACKER_OPEN_THE_BOARD, SI_FURYSCHARACTERTRACKER_SH2_1,
            SI_FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_NEXT_TO),
        G.List(SI_FURYSCHARACTERTRACKER_SH2_2_1, SI_FURYSCHARACTERTRACKER_SH2_2_2, SI_FURYSCHARACTERTRACKER_SH2_2_3),
        G.Know(SI_FURYSCHARACTERTRACKER_SH_FILL_UNREAD),
    } }
end

local function StepDaily()
    return { title = SI_FURYSCHARACTERTRACKER_SH_DAILY_TITLE, idea = SI_FURYSCHARACTERTRACKER_SH3_IDEA, controls = {
        BoardButton(SI_FURYSCHARACTERTRACKER_SH_DAILY_BUTTON, SI_FURYSCHARACTERTRACKER_SH3_1,
            SI_FURYSCHARACTERTRACKER_SH_DAILY_BUTTON_TIP, "daily"),
        G.List(SI_FURYSCHARACTERTRACKER_SH3_2_1, SI_FURYSCHARACTERTRACKER_SH3_2_2, SI_FURYSCHARACTERTRACKER_SH3_2_3),
    } }
end

-- The color words follow the theme: violet and blue in Fury Night, light and white in Plain ESO.
local function StepRead()
    local eso = CT.Theme.ESO
    return { title = SI_FURYSCHARACTERTRACKER_SH4_TITLE, idea = SI_FURYSCHARACTERTRACKER_SH4_IDEA, controls = {
        G.List(eso and SI_FURYSCHARACTERTRACKER_SH4_1_1_ESO or SI_FURYSCHARACTERTRACKER_SH4_1_1,
            SI_FURYSCHARACTERTRACKER_SH4_1_2, SI_FURYSCHARACTERTRACKER_SH4_1_3,
            eso and SI_FURYSCHARACTERTRACKER_SH4_1_4_ESO or SI_FURYSCHARACTERTRACKER_SH4_1_4),
        G.Know(SI_FURYSCHARACTERTRACKER_SH4_2),
        G.List(SI_FURYSCHARACTERTRACKER_SH4_3_1, SI_FURYSCHARACTERTRACKER_SH4_3_2, SI_FURYSCHARACTERTRACKER_SH4_3_3),
        BoardButton(SI_FURYSCHARACTERTRACKER_SH_YOURS_BUTTON,
            eso and SI_FURYSCHARACTERTRACKER_SH4_4_ESO or SI_FURYSCHARACTERTRACKER_SH4_4,
            SI_FURYSCHARACTERTRACKER_SH_YOURS_BUTTON_TIP, "sets"),
    } }
end

local function StepTell()
    return { title = SI_FURYSCHARACTERTRACKER_SH_TELL_TITLE, idea = SI_FURYSCHARACTERTRACKER_SH5_IDEA, controls = {
        Checkbox("alertResearch", SI_FURYSCHARACTERTRACKER_SH5_1, true),
        Checkbox("alertRiding", SI_FURYSCHARACTERTRACKER_SH5_2, true),
        Checkbox("loginNotice", SI_FURYSCHARACTERTRACKER_SH5_3, true),
        Checkbox("openAtLogin", SI_FURYSCHARACTERTRACKER_SH5_4),
    } }
end

local function StepDone(steps)
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_LIBFURY_SH_GOOD_WORK, controls = {
        G.Recap(steps),
        G.Know(SI_FURYSCHARACTERTRACKER_SH6_2),
        G.Remember(SI_FURYSCHARACTERTRACKER_SH6_3_1, SI_FURYSCHARACTERTRACKER_SH6_3_2, SI_LIBFURY_SH_WANT_A_KEY),
        BoardButton(SI_FURYSCHARACTERTRACKER_OPEN_THE_BOARD, SI_FURYSCHARACTERTRACKER_SH6_4,
            SI_FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_NEXT_TO),
        Leave(SI_LIBFURY_W_OPEN_SETTINGS, SI_FURYSCHARACTERTRACKER_SH6_5, nil, function() CT.Settings:Open() end),
        Leave(SI_FURYSCHARACTERTRACKER_HOW_THE_BOARD_WORKS, SI_FURYSCHARACTERTRACKER_SH6_6,
            SI_FURYSCHARACTERTRACKER_ONE_PAGE_ON_READING_THE_BOARD, function() CT.Details:ShowStart() end),
    } }
end

function Walk:Show()
    if not self.window then
        G = CT.Theme.Guide
        local steps = { StepWelcome(), StepOpen(), StepDaily(), StepRead(), StepTell() }
        steps[#steps + 1] = StepDone(steps)
        self.window = CT.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSCHARACTERTRACKER_FURY_S_CHARACTER_TRACKER_START_HERE), version = CT.version,
            dots = true, video = "https://youtube.com/live/-1_m0ytWAD0", steps = steps,
            onDone = function() CT.Refresh() end,
        })
    end
    self.window:Show(1)
end

function Walk:Hide()
    if self.window then self.window:Hide() end
end
