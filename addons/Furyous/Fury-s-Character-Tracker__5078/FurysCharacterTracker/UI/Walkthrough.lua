-- 1.9.26: Start here is a first-time walkthrough (LibFury, LIB 35): one step at a time with the
-- real switches in it. It opens by itself with the board the first time on a new install; the
-- Start here button on the board, the settings page and /fct start bring it back. The one-page
-- guide it replaced is still there, as "How the board works" (last step, and /fct guide).
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered. The switches
-- and buttons stay in the steps so you try things while you read.
local CT = FurysCharacterTracker
local X = CT.TEXT
local Walk = {}
CT.Walkthrough = Walk

local NOTE_FIRST = GetString(FURYSCHARACTERTRACKER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES)
local NOTE_MIDDLE = GetString(FURYSCHARACTERTRACKER_HALFWAY_THERE_EVERYTHING_FROM_HERE_ON)
local NOTE_LAST = GetString(FURYSCHARACTERTRACKER_THAT_S_THE_WHOLE_TOUR_EVERYTHING)

local function Switch(field)
    for _, switch in ipairs(X.SWITCHES) do
        if switch.field == field then return switch end
    end
end

-- One check box per switch, the same saved value as the settings page.
-- 1.9.27: suggested = true adds the (suggested) tag; the switch still starts off and is the user's click.
local function Checkbox(field, suggested)
    local switch = Switch(field)
    return { type = "checkbox", name = switch.label, tooltip = string.format(GetString(FURYSCHARACTERTRACKER_TURNED_ON_ABOUT), switch.about), suggested = suggested,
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

local function StepWelcome()
    return { title = GetString(FURYSCHARACTERTRACKER_WELCOME_TO_FURY_S_CHARACTER_TRACKER), note = NOTE_FIRST,
        intro = GetString(FURYSCHARACTERTRACKER_THIS_ADDON_PUTS_EVERY_CHARACTER_YOU),
        controls = Lines({
            GetString(FURYSCHARACTERTRACKER_HERE_IS_THE_WHOLE_IDEA_IN),
            GetString(FURYSCHARACTERTRACKER_N1_LOG_IN_ON_EACH_OF),
            GetString(FURYSCHARACTERTRACKER_N2_TYPE_FCT_IN_CHAT_AND),
            GetString(FURYSCHARACTERTRACKER_N3_LOOK_AT_THE_BOARD_ANY),
            GetString(FURYSCHARACTERTRACKER_THAT_S_IT_YOU_NEVER_HAVE),
        }) }
end

local function StepOpen()
    return { title = GetString(FURYSCHARACTERTRACKER_HOW_TO_OPEN_THE_BOARD),
        intro = GetString(FURYSCHARACTERTRACKER_THERE_ARE_THREE_WAYS_TO_OPEN),
        controls = Add(Lines({
            GetString(FURYSCHARACTERTRACKER_N1_TYPE_FCT_IN_CHAT_AND),
            GetString(FURYSCHARACTERTRACKER_N2_SET_A_KEY_PRESS_ESC),
            GetString(FURYSCHARACTERTRACKER_N3_CLICK_THE_BUTTON_BELOW_TRY),
        }), {
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_OPEN_THE_BOARD), tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_NEXT_TO),
              func = function()
                  CT.sv.startShown = true   -- the guide is already open: don't restart it on step 1
                  CT.Window:Show()
              end },
        }) }
end

local function StepRead()
    return { title = GetString(FURYSCHARACTERTRACKER_HOW_TO_READ_THE_BOARD),
        intro = GetString(FURYSCHARACTERTRACKER_EACH_ROW_IS_ONE_CHARACTER_EACH),
        controls = Lines({
            GetString(CT.Theme.ESO and FURYSCHARACTERTRACKER_N1_LIGHT_TILE_ESO or FURYSCHARACTERTRACKER_N1_A_VIOLET_TILE_MEANS_IT),
            GetString(FURYSCHARACTERTRACKER_N2_A_BAR_BEHIND_A_NUMBER),
            GetString(FURYSCHARACTERTRACKER_N3_A_DIM_DASH_MEANS_NOT),
            GetString(CT.Theme.ESO and FURYSCHARACTERTRACKER_N4_WHITE_ESO or FURYSCHARACTERTRACKER_N4_BLUE_MEANS_SOMETHING_YOU_PICKED),
            GetString(FURYSCHARACTERTRACKER_N5_AMBER_MEANS_SOMETHING_IS_WAITING),
            GetString(FURYSCHARACTERTRACKER_STUCK_ON_WHAT_SOMETHING_MEANS_REST),
            GetString(FURYSCHARACTERTRACKER_CLICK_A_COLUMN_TITLE_TO_SORT),
            GetString(FURYSCHARACTERTRACKER_DIM_ROWS_AT_THE_BOTTOM_ARE),
        }) }
end

local function StepTabs()
    return { title = GetString(FURYSCHARACTERTRACKER_WHAT_EACH_TAB_SHOWS),
        intro = GetString(FURYSCHARACTERTRACKER_YOU_DON_T_NEED_TO_LEARN),
        controls = Lines({
            GetString(FURYSCHARACTERTRACKER_OVERVIEW_THE_QUICK_LOOK_HOW_MANY),
            GetString(FURYSCHARACTERTRACKER_CLASS_LEVEL_RACE_AND_THE_CLASS),
            GetString(FURYSCHARACTERTRACKER_WEAPONS_ARMOR_GUILDS_AVA_WORLD_CRAFTING_2),
            GetString(FURYSCHARACTERTRACKER_RESEARCH_CRAFTING_TRAITS_KNOWN_AND_HOW),
            GetString(FURYSCHARACTERTRACKER_DAILY_WHAT_EACH_CHARACTER_CAN_STILL_2),
            GetString(FURYSCHARACTERTRACKER_WEEKLY_WHO_RAN_THIS_WEEK_S),
            GetString(FURYSCHARACTERTRACKER_COLLECTIONS_RECIPES_MOTIFS_COMPANIONS_AND_TIME),
            GetString(FURYSCHARACTERTRACKER_SKILL_POINTS_WHERE_THE_SKILL_POINTS),
            GetString(FURYSCHARACTERTRACKER_WALLET_CP_GOLD_OTHER_MONEY_BAG),
            GetString(FURYSCHARACTERTRACKER_PROGRESS_WHAT_EACH_CHARACTER_GAINED_IN),
            GetString(FURYSCHARACTERTRACKER_ROLES_GEAR_YOUR_OWN_NOTES_ON),
        }) }
end

local function StepAlerts()
    return { title = GetString(FURYSCHARACTERTRACKER_ALERTS_WHILE_YOU_PLAY), note = NOTE_MIDDLE,
        intro = GetString(FURYSCHARACTERTRACKER_THE_ADDON_CAN_TELL_YOU_IN),
        controls = {
            Checkbox("alertResearch", true),
            Checkbox("alertRiding", true),
            CT.Theme.ChatLines("alerts", GetString(FURYSCHARACTERTRACKER_THE_RESEARCH_AND_RIDING_LINES_WHILE)),
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_CHAT_LINES_PICK_NONE_IF_YOU) },
        } }
end

local function StepLogin()
    return { title = GetString(FURYSCHARACTERTRACKER_WHEN_YOU_LOG_IN),
        intro = GetString(FURYSCHARACTERTRACKER_TWO_THINGS_THE_ADDON_CAN_DO),
        controls = {
            Checkbox("loginNotice", true),
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_ONE_CHAT_LINE_WITH_EVERYTHING_THAT) },
            Checkbox("openAtLogin"),
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_THE_BOARD_POPS_UP_BY_ITSELF) },
        } }
end

local function StepExtras()
    return { title = GetString(FURYSCHARACTERTRACKER_FUN_EXTRAS_TO_TRY),
        intro = GetString(FURYSCHARACTERTRACKER_UNDER_THE_BOARD_ARE_A_FEW),
        controls = {
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_RESEARCH_TIMERS_EVERY_RESEARCH_IN_PROGRESS) },
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_SHOW_RESEARCH_TIMERS), tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_RESEARCH_TIMERS_WINDOW_ALSO),
              func = function() CT.Timers:Show() end },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_BRAG_CARD_YOUR_BEST_NUMBERS_ON) },
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_SHOW_THE_BRAG_CARD), tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_BRAG_CARD_ALSO_FCT),
              func = function() CT.Brag:Show() end },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_COPY_FOR_DISCORD_UNDER_THE_BOARD) },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_OTHER_ACCOUNTS_THE_BUTTON_AT_THE) },
        } }
end

local function StepTrack()
    return { title = GetString(FURYSCHARACTERTRACKER_PICK_WHAT_TO_TRACK_OPTIONAL),
        intro = GetString(FURYSCHARACTERTRACKER_DON_T_WANT_EVERY_TAB_OR),
        controls = Lines({
            GetString(FURYSCHARACTERTRACKER_N1_OPEN_CHARACTER_TRACKER_SETTINGS_BUTTON),
            GetString(FURYSCHARACTERTRACKER_N2_CLICK_THE_TABS_TO_TRACK),
            GetString(FURYSCHARACTERTRACKER_N3_CLICK_THE_CHARACTERS_TO_TRACK),
            GetString(FURYSCHARACTERTRACKER_EVERYTHING_STARTS_ON_SO_YOU_ONLY),
        }) }
end

local function StepTools()
    return { title = GetString(FURYSCHARACTERTRACKER_WINDOWS_TOOLS_OPTIONAL),
        intro = GetString(FURYSCHARACTERTRACKER_WANT_TO_SEE_YOUR_BOARD_WITH),
        controls = {
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_GET_THE_WINDOWS_TOOLS),
              tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB),
              func = function() RequestOpenUnsafeURL(CT.toolsUrl) end },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_N1_DOWNLOAD_THE_ZIP_AND_UNZIP) },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_N2_DOUBLE_CLICK_OPEN_OFFLINE_VIEWER) },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_N3_IN_THE_VIEWER_CLICK_SAVE) },
        } }
end

local function StepDone()
    local function Summary()
        local names, total = {}, 0
        for _, switch in ipairs(X.SWITCHES) do
            total = total + 1
            if CT.Pages.SwitchOn(switch) then names[#names + 1] = switch.label end
        end
        if #names == 0 then
            return GetString(FURYSCHARACTERTRACKER_YOU_TURNED_NO_EXTRAS_ON_AND)
        end
        return string.format(GetString(FURYSCHARACTERTRACKER_YOU_TURNED_ON_OF_NOTHING_HERE), #names, total, table.concat(names, ", "))
    end
    return { title = GetString(FURYSCHARACTERTRACKER_YOU_RE_ALL_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = Summary },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_NEXT_LOG_IN_ON_EACH_OF) },
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_OPEN_THE_BOARD), width = "half",
              tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_ALSO_FCT),
              func = function() Walk:Hide() CT.Window:Show() end },
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_OPEN_SETTINGS), width = "half",
              tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_CHARACTER_TRACKER_SETTINGS_WHERE_EVERY),
              func = function() Walk:Hide() CT.Settings:Open() end },
            { type = "button", name = GetString(FURYSCHARACTERTRACKER_HOW_THE_BOARD_WORKS), width = "half",
              tooltip = GetString(FURYSCHARACTERTRACKER_ONE_PAGE_ON_READING_THE_BOARD),
              func = function() Walk:Hide() CT.Details:ShowStart() end },
            { type = "description", text = GetString(FURYSCHARACTERTRACKER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) },
        } }
end

function Walk:Show()
    if not self.window then
        self.window = CT.Theme.SettingsWindow(nil, {
            title = GetString(FURYSCHARACTERTRACKER_FURY_S_CHARACTER_TRACKER_START_HERE), version = CT.version,
            steps = { StepWelcome(), StepOpen(), StepRead(), StepTabs(), StepAlerts(), StepLogin(),
                      StepExtras(), StepTrack(), StepTools(), StepDone() },
            onDone = function() CT.Refresh() end,
        })
    end
    self.window:Show(1)
end

function Walk:Hide()
    if self.window then self.window:Hide() end
end
