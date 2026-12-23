-- Fury's Account Sync - Start here (1.0.15): a first-time walkthrough with the real settings in it
-- (LibFury, LIB 35). It opens with the /fas window the first time on a new install; the Start here
-- button on the window, the settings page and /fas start bring it back. The one-page guide it
-- replaced is still there, as "How it works" (last step, and /fas guide).
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered; the real
-- switches and buttons stay in the steps so you try things while you read.
-- 2026.12.21.05: 10 steps in the order you do them: main, snapshot, what to copy (safe, then
-- careful), the other accounts, look then copy, same setup on all characters, if something goes
-- wrong, done. New in the steps: Take snapshot, the third "same on all characters" switch, Undo
-- addon copies and Make a report line as real buttons. The long addon list stays in settings.

local AS = FurysAccountSync

local NOTE_FIRST = GetString(SI_FURYSACCOUNTSYNC_THIS_GUIDE_TAKES_ABOUT_THREE_MINUTES)
local NOTE_MIDDLE = GetString(SI_FURYSACCOUNTSYNC_G_HALFWAY)
local NOTE_LAST = GetString(SI_FURYSACCOUNTSYNC_THAT_S_THE_WHOLE_TOUR_EVERYTHING)
local walk

local function Lines(list, more)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    for _, c in ipairs(more or {}) do controls[#controls + 1] = c end
    return controls
end

local function StepWelcome()
    return { title = GetString(SI_FURYSACCOUNTSYNC_WELCOME_TO_FURY_S_ACCOUNT_SYNC), note = NOTE_FIRST,
        intro = GetString(SI_FURYSACCOUNTSYNC_GOT_MORE_THAN_ONE_ACCOUNT_ON),
        controls = Lines({
            GetString(SI_LIBFURY_W_HERE_IS_THE_WHOLE_IDEA_IN),
            GetString(SI_FURYSACCOUNTSYNC_N1_PICK_ONE_MAIN_ACCOUNT_THAT),
            GetString(SI_FURYSACCOUNTSYNC_N2_ON_THE_MAIN_ACCOUNT_TAKE),
            GetString(SI_FURYSACCOUNTSYNC_N3_LOG_IN_ON_ANOTHER_ACCOUNT),
            GetString(SI_FURYSACCOUNTSYNC_IT_CAN_COPY_GAME_SETTINGS_KEYBINDS),
            GetString(SI_FURYSACCOUNTSYNC_NOTHING_CHANGES_ON_ANY_ACCOUNT_UNTIL),
        }) }
end

local function StepMain()
    local sv = AS.SV()
    return { title = GetString(SI_FURYSACCOUNTSYNC_G_MAIN_TITLE),
        intro = GetString(SI_FURYSACCOUNTSYNC_G_MAIN_INTRO),
        controls = {
            { type = "description", text = function()
                if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_CHOSEN_YET_2) end
                if AS.IsMain() then return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_DONE_THIS_ACCOUNT_ACCOUNT_IS_THE_MAIN), AS.Theme.Account(sv.main)) end
                return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_IS_ACCOUNT_SNAPSHOT), AS.Theme.Account(sv.main), sv.snapshot and AS.When(sv.snapshot.time) or GetString(SI_FURYSACCOUNTSYNC_NONE_YET))
              end },
            { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_ACCOUNT_YOU_RE_ON_BECOMES_2),
              disabled = function() return AS.IsMain() end,
              func = function() AS.MakeMain() end },
        } }
end

local function StepSnapshot()
    local sv = AS.SV()
    return { title = GetString(SI_FURYSACCOUNTSYNC_G_SNAP_TITLE),
        intro = GetString(SI_FURYSACCOUNTSYNC_G_SNAP_INTRO),
        controls = {
            { type = "description", text = function()
                return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_SNAP_STATUS), sv.snapshot and AS.When(sv.snapshot.time) or GetString(SI_FURYSACCOUNTSYNC_NONE_YET))
              end },
            { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_TAKE_SNAPSHOT),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_G_SNAP_TIP),
              disabled = function() return not AS.IsMain() end,
              func = function() AS.TakeSnapshot() end },
            { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_TAKE_A_SNAPSHOT_AUTOMATICALLY), suggested = true,
              tooltip = GetString(SI_FURYSACCOUNTSYNC_ON_THE_MAIN_ACCOUNT_SAVES_A_2),
              disabled = function() return not AS.IsMain() end,
              getFunc = LibFury.SvGet(sv, "autoSnapshot"),
              setFunc = LibFury.SvSet(sv, "autoSnapshot") },
            { type = "description", text = function()
                if AS.IsMain() then return GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_CHARACTER_IS_THE_ONE) end
                return GetString(SI_FURYSACCOUNTSYNC_G_SNAP_GREY)
              end },
        } }
end

-- The ticks that never reload the UI and never touch an addon.
local function StepSafe()
    local sv = AS.SV()
    local controls = {}
    for _, p in ipairs(AS.PANELS) do
        local key = p.key
        controls[#controls + 1] = { type = "checkbox", name = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTINGS_PAGE_NAME), p.name),
            tooltip = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_EVERYTHING_ON_THE_GAME_S_PAGE_SETTINGS), p.name),
            getFunc = function() return sv.what.panels[key] end,
            setFunc = function(v) sv.what.panels[key] = v; AS.RefreshWindow() end }
    end
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_3),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_EVERY_KEY_YOU_CAN_REBIND_INCLUDING_2),
        getFunc = function() return sv.what.keybinds end,
        setFunc = function(v) sv.what.keybinds = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_COLOR_OF_EACH_CHAT_CHANNEL),
        getFunc = function() return sv.what.chat end,
        setFunc = function(v) sv.what.chat = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_SAFE_SHARED) }
    return { title = GetString(SI_FURYSACCOUNTSYNC_G_SAFE_TITLE),
        intro = GetString(SI_FURYSACCOUNTSYNC_G_SAFE_INTRO), controls = controls }
end

local function PickedCount()
    local n = 0
    for _, name in ipairs(AS.SortedCopiedNames()) do
        if AS.IsPicked(name) then n = n + 1 end
    end
    return n
end

-- The two that end with a UI reload. The addon list itself stays in settings > 4. Which addons:
-- here are its count and the button that puts the starter set back.
local function StepCareful()
    local sv = AS.SV()
    return { title = GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_INTRO),
        controls = {
            { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_WHERE_THE_BASE_GAME_S_CHAT_2),
              getFunc = function() return sv.what.layout end,
              setFunc = function(v) sv.what.layout = v; AS.RefreshWindow() end },
            { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_2),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_TIP),
              getFunc = function() return sv.what.addons end,
              setFunc = function(v) sv.what.addons = v; AS.RefreshWindow() end },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_WARN) },
            { type = "description", text = function()
                return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_COUNT), PickedCount())
              end },
            { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_TICK_STARTER_SET_ONLY), width = "half",
              tooltip = GetString(SI_FURYSACCOUNTSYNC_BACK_TO_HOW_A_NEW_INSTALL),
              func = function() ZO_ClearTable(sv.pick); AS.RefreshWindow() end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_ACCOUNT_SYNC_SETTINGS_WHERE_EVERY),
              func = function() walk:Hide() AS.OpenSettings() end },
        } }
end

local function ModeNames()
    return { GetString(SI_FURYSACCOUNTSYNC_OFF), GetString(SI_FURYSACCOUNTSYNC_ASK_ME_WHEN_I_LOG_IN), GetString(SI_FURYSACCOUNTSYNC_AUTOMATICALLY_WHEN_I_LOG_IN) }, { "off", "ask", "auto" }
end

local function StepOthers()
    local sv = AS.SV()
    local names, values = ModeNames()
    return { title = GetString(SI_FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS_2),
        intro = GetString(SI_FURYSACCOUNTSYNC_ON_EACH_OF_YOUR_OTHER_ACCOUNTS),
        controls = {
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_OFF_NOTHING_HAPPENS_BY_ITSELF_YOU) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_ASK_ME_AT_LOGIN_THE_WINDOW) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_AUTOMATICALLY_AT_LOGIN_IT_COPIES_BY) },
            { type = "dropdown", name = GetString(SI_FURYSACCOUNTSYNC_COPY_THE_MAIN_S_SETUP),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_ON_THIS_ACCOUNT_WHEN_THE_MAIN_2),
              choices = names, choicesValues = values,
              disabled = function() return AS.IsMain() or not sv.main end,
              getFunc = function() return AS.AccountRecord().mode end,
              setFunc = function(v) AS.AccountRecord().mode = v; AS.RefreshWindow() end },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_GREYED_OUT_YOU_RE_ON_THE) },
        } }
end

local function StepLook()
    return { title = GetString(SI_FURYSACCOUNTSYNC_G_LOOK_TITLE),
        intro = GetString(SI_FURYSACCOUNTSYNC_G_LOOK_INTRO),
        controls = Lines({
            GetString(SI_FURYSACCOUNTSYNC_G_LOOK_1),
            GetString(SI_FURYSACCOUNTSYNC_G_LOOK_2),
            GetString(SI_FURYSACCOUNTSYNC_N3_HAPPY_WITH_THE_LIST_PRESS),
            GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_PER_CHARACTER),
            GetString(SI_FURYSACCOUNTSYNC_G_LOOK_MAIN),
        }, {
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_FAS_WINDOW_NEXT_TO),
              func = function() AS.OpenWindow() end },
        }) }
end

-- The three "same on all this account's characters" switches of settings > 1. Main account, with
-- the same texts.
local function StepChars()
    local sv = AS.SV()
    local function NotMain() return not AS.IsMain() end
    return { title = GetString(SI_FURYSACCOUNTSYNC_G_CHARS_TITLE),
        intro = GetString(SI_FURYSACCOUNTSYNC_G_CHARS_INTRO),
        controls = {
            { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_SAME_GAME_SETTINGS_ON_ALL_THIS),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_ITS_SETTINGS_PER),
              disabled = NotMain,
              getFunc = function() return sv.mainSettings end,
              setFunc = function(v)
                  sv.mainSettings = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopySettingsHere() end
              end },
            { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_SAME_KEYBINDS_ON_ALL_THIS_ACCOUNT),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_KEYBINDS_PER_CHARACTER),
              disabled = NotMain,
              getFunc = function() return sv.mainKeys end,
              setFunc = function(v)
                  sv.mainKeys = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyKeysHere() end
              end },
            { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_SAME_CHAT_AND_METER_SPOTS_ON),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_THE_CHAT_WINDOW),
              disabled = NotMain,
              getFunc = function() return sv.mainLayout end,
              setFunc = function(v)
                  sv.mainLayout = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyLayoutHere() end
              end },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_CHARS_ONE) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_CHARS_MORE) },
        } }
end

local function StepOops()
    return { title = GetString(SI_FURYSACCOUNTSYNC_IF_SOMETHING_GOES_WRONG),
        intro = GetString(SI_FURYSACCOUNTSYNC_DON_T_PANIC_HERE_IS_HOW),
        controls = {
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_OOPS_UNDO) },
            { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_UNDO_ADDON_COPIES),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_PUTS_BACK_THE_ADDON_SETTINGS_AND),
              warning = GetString(SI_FURYSACCOUNTSYNC_ASKS_FIRST_THEN_RELOADS_THE_UI),
              disabled = function() return AS.UndoInfo() == nil end,
              func = function() AS.Undo() end },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_OOPS_ONE) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_OOPS_OTHER) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_OOPS_REPORT) },
            { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_MAKE_A_REPORT_LINE),
              tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_WINDOW_WITH_ONE_LINE),
              func = function() AS.ShowReportBox() end },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_OOPS_TOOL) },
        } }
end

local function StepDone()
    local sv = AS.SV()
    local function OnOff(on)
        return GetString(on and SI_CHECK_BUTTON_ON or SI_CHECK_BUTTON_OFF)
    end
    return { title = GetString(SI_LIBFURY_W_YOURE_ALL_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_G_DONE_NO_MAIN) end
                if AS.IsMain() then return GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_ACCOUNT_NEXT) end
                return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_ACCOUNT_COPIES_ACCOUNT_NEXT_OPEN), AS.Theme.Account(sv.main))
              end },
            -- what is ticked to copy, then what is not
            { type = "description", text = function()
                local on, off, pages = {}, {}, 0
                for _, p in ipairs(AS.PANELS) do
                    if sv.what.panels[p.key] then pages = pages + 1 end
                end
                local total = #AS.PANELS
                if pages > 0 then on[#on + 1] = string.format(GetString(SI_FURYSACCOUNTSYNC_OF_GAME_SETTINGS_PAGES), pages, total) end
                if pages < total then off[#off + 1] = string.format(GetString(SI_FURYSACCOUNTSYNC_OF_GAME_SETTINGS_PAGES), total - pages, total) end
                local function Add(ticked, name)
                    local list = ticked and on or off
                    list[#list + 1] = name
                end
                Add(sv.what.keybinds, GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_2))
                Add(sv.what.chat, GetString(SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE_2))
                Add(sv.what.addons, GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_3))
                Add(sv.what.layout, GetString(SI_FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND_2))
                local text
                if #on == 0 then
                    text = GetString(SI_FURYSACCOUNTSYNC_NOTHING_IS_TICKED_TO_COPY_YET)
                else
                    text = zo_strformat(GetString(sv.autoSnapshot and SI_FURYSACCOUNTSYNC_TICKED_TO_COPY_AUTOMATIC_SNAPSHOT_ON or SI_FURYSACCOUNTSYNC_TICKED_TO_COPY_AUTOMATIC_SNAPSHOT_OFF), table.concat(on, ", "))
                    if #off > 0 then text = text .. "\n" .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_DONE_NOT_TICKED), table.concat(off, ", ")) end
                end
                return text
              end },
            -- the main account: its three character switches. Another account: its At login choice.
            { type = "description", text = function()
                if not sv.main then return "" end
                if AS.IsMain() then
                    return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_DONE_CHARS), OnOff(sv.mainSettings), OnOff(sv.mainKeys), OnOff(sv.mainLayout))
                end
                local names, values = ModeNames()
                local mode = AS.AccountRecord().mode
                for i, value in ipairs(values) do
                    if value == mode then return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_DONE_LOGIN), names[i]) end
                end
                return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_DONE_LOGIN), names[1])
              end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), width = "half",
              tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_FAS_WINDOW_TAKE_SNAPSHOT),
              func = function() walk:Hide() AS.OpenWindow() end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_ACCOUNT_SYNC_SETTINGS_WHERE_EVERY),
              func = function() walk:Hide() AS.OpenSettings() end },
            { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_HOW_IT_WORKS), width = "half",
              tooltip = GetString(SI_FURYSACCOUNTSYNC_ONE_PAGE_ON_HOW_IT_WORKS),
              func = function() walk:Hide() AS.ShowStart() end },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_DONE_KEY) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_G_DONE_BUILDS) },
            { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) },
        } }
end

function AS.ShowWalkthrough()
    AS.SV().walkthroughPending = nil
    if not walk then
        walk = AS.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSACCOUNTSYNC_FURY_S_ACCOUNT_SYNC_START_HERE), version = AS.version,
            steps = { StepWelcome(), StepMain(), StepSnapshot(), StepSafe(), StepCareful(), StepOthers(),
                      StepLook(), StepChars(), StepOops(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The first time the /fas window opens on a new install.
function AS.WalkthroughIfPending()
    if AS.SV().walkthroughPending then zo_callLater(AS.ShowWalkthrough, 200) end
end
