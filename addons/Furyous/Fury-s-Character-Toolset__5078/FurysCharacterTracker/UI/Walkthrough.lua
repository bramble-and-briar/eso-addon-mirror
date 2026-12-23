-- 1.9.26: Start here is a first-time walkthrough (LibFury, LIB 35): one step at a time with the
-- real switches in it. It opens by itself with the board the first time on a new install; the
-- Start here button on the board, the settings page and /fct start bring it back. The one-page
-- guide it replaced is still there, as "How the board works" (last step, and /fct guide).
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered. The switches
-- and buttons stay in the steps so you try things while you read.
-- 2026.12.21.06: rebuilt after the review. The Daily tab, the Search box, notes and picks get a step;
-- "What each tab shows", "Pick what to track" and "Windows tools" became pointer lines; alerts and
-- login are one step; the last step lists what is on and what is off.
local CT = FurysCharacterTracker
local X = CT.TEXT
local Walk = {}
CT.Walkthrough = Walk

local NOTE_FIRST = GetString(SI_FURYSCHARACTERTRACKER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES)
local NOTE_MIDDLE = GetString(SI_FURYSCHARACTERTRACKER_HALFWAY_THERE_EVERYTHING_FROM_HERE_ON)
local NOTE_LAST = GetString(SI_FURYSCHARACTERTRACKER_THAT_S_THE_WHOLE_TOUR_EVERYTHING)

local function Switch(field)
    for _, switch in ipairs(X.SWITCHES) do
        if switch.field == field then return switch end
    end
end

-- One check box per switch, the same saved value as the settings page.
-- 1.9.27: suggested = true adds the (suggested) tag; the switch still starts off and is the user's click.
local function Checkbox(field, suggested)
    local switch = Switch(field)
    return { type = "checkbox", name = switch.label, tooltip = string.format(GetString(SI_FURYSCHARACTERTRACKER_TURNED_ON_ABOUT), switch.about), suggested = suggested,
        getFunc = function() return CT.Pages.SwitchOn(switch) end,
        setFunc = function(on) CT.SetSwitch(switch, on) end }
end

-- Plain numbered lines, one control each.
local function Lines(list)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    return controls
end

local function Add(controls, more)
    for _, c in ipairs(more) do controls[#controls + 1] = c end
    return controls
end

-- A button that opens the board (on one tab if `view` is given) next to the guide.
local function BoardButton(name, tooltip, view)
    return { type = "button", name = name, tooltip = tooltip,
        func = function()
            CT.sv.startShown = true   -- the guide is already open: don't restart it on step 1
            CT.Window:Show(view)
        end }
end

local function StepWelcome()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_WELCOME_TO_FURY_S_CHARACTER_TRACKER), note = NOTE_FIRST,
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_WELCOME_INTRO),
        controls = Lines({
            GetString(SI_FURYSCHARACTERTRACKER_SH_WELCOME_1),
            GetString(SI_FURYSCHARACTERTRACKER_SH_WELCOME_2),
            GetString(SI_FURYSCHARACTERTRACKER_SH_WELCOME_3),
        }) }
end

local function StepOpen()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_OPEN_THE_BOARD),
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_OPEN_INTRO),
        controls = Add(Lines({
            GetString(SI_FURYSCHARACTERTRACKER_N1_TYPE_FCT_IN_CHAT_AND),
            GetString(SI_FURYSCHARACTERTRACKER_SH_OPEN_2),
        }), {
            BoardButton(GetString(SI_FURYSCHARACTERTRACKER_OPEN_THE_BOARD), GetString(SI_FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_NEXT_TO)),
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_SH_OPEN_KEY) },
        }) }
end

local function StepFill()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_SH_FILL_TITLE),
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_FILL_INTRO),
        controls = Lines({
            GetString(SI_FURYSCHARACTERTRACKER_SH_FILL_1),
            GetString(SI_FURYSCHARACTERTRACKER_SH_FILL_2),
            GetString(SI_FURYSCHARACTERTRACKER_SH_FILL_3),
            GetString(SI_FURYSCHARACTERTRACKER_SH_FILL_UNREAD),
        }) }
end

local function StepDaily()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_TITLE),
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_INTRO),
        controls = Add({
            BoardButton(GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_BUTTON), GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_BUTTON_TIP), "daily"),
        }, Lines({
            GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_1),
            GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_2),
            GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_3),
            GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_4),
            GetString(SI_FURYSCHARACTERTRACKER_SH_DAILY_5),
        })) }
end

local function StepRead()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_HOW_TO_READ_THE_BOARD),
        intro = GetString(SI_FURYSCHARACTERTRACKER_EACH_ROW_IS_ONE_CHARACTER_EACH),
        controls = Lines({
            GetString(CT.Theme.ESO and SI_FURYSCHARACTERTRACKER_N1_LIGHT_TILE_ESO or SI_FURYSCHARACTERTRACKER_N1_A_VIOLET_TILE_MEANS_IT),
            GetString(SI_FURYSCHARACTERTRACKER_N2_A_BAR_BEHIND_A_NUMBER),
            GetString(SI_FURYSCHARACTERTRACKER_N3_A_DIM_DASH_MEANS_NOT),
            GetString(CT.Theme.ESO and SI_FURYSCHARACTERTRACKER_N4_WHITE_ESO or SI_FURYSCHARACTERTRACKER_N4_BLUE_MEANS_SOMETHING_YOU_PICKED),
            GetString(SI_FURYSCHARACTERTRACKER_N5_AMBER_MEANS_SOMETHING_IS_WAITING),
            GetString(SI_FURYSCHARACTERTRACKER_STUCK_ON_WHAT_SOMETHING_MEANS_REST),
        }) }
end

local function StepFind()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_SH_FIND_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_FIND_INTRO),
        controls = Add(Lines({
            GetString(SI_FURYSCHARACTERTRACKER_SH_FIND_1),
            GetString(SI_FURYSCHARACTERTRACKER_SH_FIND_2),
            GetString(SI_FURYSCHARACTERTRACKER_SH_FIND_3),
        }), {
            BoardButton(GetString(SI_FURYSCHARACTERTRACKER_OPEN_THE_BOARD), GetString(SI_FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_NEXT_TO)),
        }) }
end

local function StepYours()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_SH_YOURS_TITLE),
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_YOURS_INTRO),
        controls = Add(Lines({
            GetString(SI_FURYSCHARACTERTRACKER_SH_YOURS_1),
            GetString(CT.Theme.ESO and SI_FURYSCHARACTERTRACKER_SH_YOURS_2_ESO or SI_FURYSCHARACTERTRACKER_SH_YOURS_2),
        }), {
            BoardButton(GetString(SI_FURYSCHARACTERTRACKER_SH_YOURS_BUTTON), GetString(SI_FURYSCHARACTERTRACKER_SH_YOURS_BUTTON_TIP), "sets"),
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_SH_YOURS_MORE) },
        }) }
end

local function StepTell()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_SH_TELL_TITLE),
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_TELL_INTRO),
        controls = {
            Checkbox("alertResearch", true),
            Checkbox("alertRiding", true),
            Checkbox("loginNotice", true),
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_ONE_CHAT_LINE_WITH_EVERYTHING_THAT) },
            Checkbox("openAtLogin"),
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_THE_BOARD_POPS_UP_BY_ITSELF) },
            CT.Theme.ChatLines("alerts", GetString(SI_FURYSCHARACTERTRACKER_THE_RESEARCH_AND_RIDING_LINES_WHILE)),
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_CHAT_LINES_PICK_NONE_IF_YOU) },
        } }
end

local function StepExtras()
    return { title = GetString(SI_FURYSCHARACTERTRACKER_SH_EXTRAS_TITLE),
        intro = GetString(SI_FURYSCHARACTERTRACKER_SH_EXTRAS_INTRO),
        controls = {
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_RESEARCH_TIMERS_EVERY_RESEARCH_IN_PROGRESS) },
            { type = "button", name = GetString(SI_FURYSCHARACTERTRACKER_SHOW_RESEARCH_TIMERS), tooltip = GetString(SI_FURYSCHARACTERTRACKER_OPENS_THE_RESEARCH_TIMERS_WINDOW_ALSO),
              func = function() CT.Timers:Show() end },
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_BRAG_CARD_YOUR_BEST_NUMBERS_ON) },
            { type = "button", name = GetString(SI_FURYSCHARACTERTRACKER_SHOW_THE_BRAG_CARD), tooltip = GetString(SI_FURYSCHARACTERTRACKER_OPENS_THE_BRAG_CARD_ALSO_FCT),
              func = function() CT.Brag:Show() end },
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_SH_EXTRAS_TABS) },
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_SH_EXTRAS_ACCOUNTS) },
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_SH_EXTRAS_COPY) },
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_SH_EXTRAS_TOOLS) },
            { type = "button", name = GetString(SI_LIBFURY_W_GET_THE_WINDOWS_TOOLS), width = "half",
              tooltip = GetString(SI_FURYSCHARACTERTRACKER_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB),
              func = function() RequestOpenUnsafeURL(CT.toolsUrl) end },
        } }
end

local function StepDone()
    -- What is on and what is off, by the names on the switches.
    local function Summary()
        local on, off = {}, {}
        for _, switch in ipairs(X.SWITCHES) do
            local list = CT.Pages.SwitchOn(switch) and on or off
            list[#list + 1] = switch.label
        end
        local nothing = GetString(SI_FURYSCHARACTERTRACKER_SH_DONE_NOTHING)
        return string.format(GetString(SI_FURYSCHARACTERTRACKER_SH_DONE_ON), #on > 0 and table.concat(on, ", ") or nothing) .. "\n"
            .. string.format(GetString(SI_FURYSCHARACTERTRACKER_SH_DONE_OFF), #off > 0 and table.concat(off, ", ") or nothing) .. "\n"
            .. GetString(SI_FURYSCHARACTERTRACKER_SH_DONE_NOTE)
    end
    return { title = GetString(SI_LIBFURY_W_YOURE_ALL_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = Summary },
            { type = "button", name = GetString(SI_FURYSCHARACTERTRACKER_OPEN_THE_BOARD), width = "half",
              tooltip = GetString(SI_FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_ALSO_FCT),
              func = function() Walk:Hide() CT.Window:Show() end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(SI_FURYSCHARACTERTRACKER_OPENS_CHARACTER_TRACKER_SETTINGS_WHERE_EVERY),
              func = function() Walk:Hide() CT.Settings:Open() end },
            { type = "button", name = GetString(SI_FURYSCHARACTERTRACKER_HOW_THE_BOARD_WORKS), width = "half",
              tooltip = GetString(SI_FURYSCHARACTERTRACKER_ONE_PAGE_ON_READING_THE_BOARD),
              func = function() Walk:Hide() CT.Details:ShowStart() end },
            { type = "description", text = GetString(SI_FURYSCHARACTERTRACKER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) },
        } }
end

function Walk:Show()
    if not self.window then
        self.window = CT.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSCHARACTERTRACKER_FURY_S_CHARACTER_TRACKER_START_HERE), version = CT.version,
            steps = { StepWelcome(), StepOpen(), StepFill(), StepDaily(), StepRead(), StepFind(),
                      StepYours(), StepTell(), StepExtras(), StepDone() },
            onDone = function() CT.Refresh() end,
        })
    end
    self.window:Show(1)
end

function Walk:Hide()
    if self.window then self.window:Hide() end
end
