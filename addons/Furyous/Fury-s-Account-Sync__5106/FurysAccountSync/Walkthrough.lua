-- Fury's Account Sync - Start here (1.0.15): a first-time walkthrough with the real settings in it
-- (LibFury, LIB 35). It opens with the /fas window the first time on a new install; the Start here
-- button on the window, the settings page and /fas start bring it back. The one-page guide it
-- replaced is still there, as "How it works" (last step, and /fas guide).
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered; the real
-- switches and buttons stay in the steps so you try things while you read.

local AS = FurysAccountSync

local NOTE_FIRST = GetString(FURYSACCOUNTSYNC_THIS_GUIDE_TAKES_ABOUT_THREE_MINUTES)
local NOTE_MIDDLE = GetString(FURYSACCOUNTSYNC_HALFWAY_THERE_NOTHING_HAS_CHANGED_ON)
local NOTE_LAST = GetString(FURYSACCOUNTSYNC_THAT_S_THE_WHOLE_TOUR_EVERYTHING)
local walk

local function Lines(list, more)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    for _, c in ipairs(more or {}) do controls[#controls + 1] = c end
    return controls
end

local function StepWelcome()
    return { title = GetString(FURYSACCOUNTSYNC_WELCOME_TO_FURY_S_ACCOUNT_SYNC), note = NOTE_FIRST,
        intro = GetString(FURYSACCOUNTSYNC_GOT_MORE_THAN_ONE_ACCOUNT_ON),
        controls = Lines({
            GetString(FURYSACCOUNTSYNC_HERE_IS_THE_WHOLE_IDEA_IN),
            GetString(FURYSACCOUNTSYNC_N1_PICK_ONE_MAIN_ACCOUNT_THAT),
            GetString(FURYSACCOUNTSYNC_N2_ON_THE_MAIN_ACCOUNT_TAKE),
            GetString(FURYSACCOUNTSYNC_N3_LOG_IN_ON_ANOTHER_ACCOUNT),
            GetString(FURYSACCOUNTSYNC_IT_CAN_COPY_GAME_SETTINGS_KEYBINDS),
            GetString(FURYSACCOUNTSYNC_NOTHING_CHANGES_ON_ANY_ACCOUNT_UNTIL),
        }) }
end

local function StepMain()
    local sv = AS.SV()
    return { title = GetString(FURYSACCOUNTSYNC_STEP_1_PICK_YOUR_MAIN_ACCOUNT),
        intro = GetString(FURYSACCOUNTSYNC_ARE_YOU_ON_THE_ACCOUNT_THE),
        controls = {
            { type = "description", text = function()
                if not sv.main then return GetString(FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_CHOSEN_YET_2) end
                if AS.IsMain() then return GetString(FURYSACCOUNTSYNC_DONE_THIS_ACCOUNT) .. AS.Theme.Account(sv.main) .. GetString(FURYSACCOUNTSYNC_IS_THE_MAIN) end
                return GetString(FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_IS) .. AS.Theme.Account(sv.main) .. GetString(FURYSACCOUNTSYNC_SNAPSHOT_2) .. (sv.snapshot and AS.When(sv.snapshot.time) or GetString(FURYSACCOUNTSYNC_NONE_YET)) .. "."
              end },
            { type = "button", name = GetString(FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN),
              tooltip = GetString(FURYSACCOUNTSYNC_THE_ACCOUNT_YOU_RE_ON_BECOMES_2),
              disabled = function() return AS.IsMain() end,
              func = function() AS.MakeMain() end },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_A_SNAPSHOT_IS_A_SAVED_COPY) },
            { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_TAKE_A_SNAPSHOT_AUTOMATICALLY), suggested = true,
              tooltip = GetString(FURYSACCOUNTSYNC_ON_THE_MAIN_ACCOUNT_SAVES_A_2),
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.autoSnapshot end,
              setFunc = function(v) sv.autoSnapshot = v end },
        } }
end

local function StepMainChars()
    local sv = AS.SV()
    return { title = GetString(FURYSACCOUNTSYNC_YOUR_MAIN_ACCOUNT_S_CHARACTERS_OPTIONAL),
        intro = GetString(FURYSACCOUNTSYNC_HERE_IS_SOMETHING_ODD_ABOUT_THE),
        controls = {
            { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_SAME_KEYBINDS_ON_ALL_THIS_ACCOUNT),
              tooltip = GetString(FURYSACCOUNTSYNC_EVERY_OTHER_CHARACTER_ON_THE_MAIN),
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.mainKeys end,
              setFunc = function(v)
                  sv.mainKeys = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyKeysHere() end
              end },
            { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_SAME_CHAT_AND_METER_SPOTS_ON),
              tooltip = GetString(FURYSACCOUNTSYNC_EVERY_OTHER_CHARACTER_ON_THE_MAIN_2),
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.mainLayout end,
              setFunc = function(v)
                  sv.mainLayout = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyLayoutHere() end
              end },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_THE_MAIN_CHARACTER_IS_THE_ONE) },
        } }
end

local function StepThis()
    local sv = AS.SV()
    local names, values = { GetString(FURYSACCOUNTSYNC_OFF), GetString(FURYSACCOUNTSYNC_ASK_ME_WHEN_I_LOG_IN), GetString(FURYSACCOUNTSYNC_AUTOMATICALLY_WHEN_I_LOG_IN) }, { "off", "ask", "auto" }
    return { title = GetString(FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS_2),
        intro = GetString(FURYSACCOUNTSYNC_ON_EACH_OF_YOUR_OTHER_ACCOUNTS),
        controls = {
            { type = "description", text = GetString(FURYSACCOUNTSYNC_OFF_NOTHING_HAPPENS_BY_ITSELF_YOU) },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_ASK_ME_AT_LOGIN_THE_WINDOW) },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_AUTOMATICALLY_AT_LOGIN_IT_COPIES_BY) },
            { type = "dropdown", name = GetString(FURYSACCOUNTSYNC_COPY_THE_MAIN_S_SETUP),
              tooltip = GetString(FURYSACCOUNTSYNC_ON_THIS_ACCOUNT_WHEN_THE_MAIN_2),
              choices = names, choicesValues = values,
              disabled = function() return AS.IsMain() or not sv.main end,
              getFunc = function() return AS.AccountRecord().mode end,
              setFunc = function(v) AS.AccountRecord().mode = v; AS.RefreshWindow() end },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_GREYED_OUT_YOU_RE_ON_THE) },
        } }
end

local function StepWhat()
    local sv = AS.SV()
    local controls = {
        { type = "description", text = GetString(FURYSACCOUNTSYNC_THE_FIRST_ONES_ARE_SAFE_THEY) },
    }
    for _, p in ipairs(AS.PANELS) do
        local key = p.key
        controls[#controls + 1] = { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_SETTINGS_2) .. p.name,
            tooltip = GetString(FURYSACCOUNTSYNC_EVERYTHING_ON_THE_GAME_S) .. p.name .. GetString(FURYSACCOUNTSYNC_SETTINGS_PAGE),
            getFunc = function() return sv.what.panels[key] end,
            setFunc = function(v) sv.what.panels[key] = v; AS.RefreshWindow() end }
    end
    controls[#controls + 1] = { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_KEYBINDS_3),
        tooltip = GetString(FURYSACCOUNTSYNC_EVERY_KEY_YOU_CAN_REBIND_INCLUDING_2),
        getFunc = function() return sv.what.keybinds end,
        setFunc = function(v) sv.what.keybinds = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE),
        tooltip = GetString(FURYSACCOUNTSYNC_THE_COLOR_OF_EACH_CHAT_CHANNEL),
        getFunc = function() return sv.what.chat end,
        setFunc = function(v) sv.what.chat = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_ADDON_SETTINGS_2),
        tooltip = GetString(FURYSACCOUNTSYNC_THE_SETTINGS_OF_THE_TICKED_ADDONS),
        getFunc = function() return sv.what.addons end,
        setFunc = function(v) sv.what.addons = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = GetString(FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND),
        tooltip = GetString(FURYSACCOUNTSYNC_WHERE_THE_BASE_GAME_S_CHAT_2),
        getFunc = function() return sv.what.layout end,
        setFunc = function(v) sv.what.layout = v; AS.RefreshWindow() end }
    return { title = GetString(FURYSACCOUNTSYNC_STEP_2_WHAT_TO_COPY), note = NOTE_MIDDLE,
        intro = GetString(FURYSACCOUNTSYNC_TICK_WHAT_YOUR_OTHER_ACCOUNTS_COPY), controls = controls }
end

local function StepAddons()
    local sv = AS.SV()
    local controls = {
        { type = "description", text = GetString(FURYSACCOUNTSYNC_CAREFUL_COPYING_ADDON_SETTINGS_CAN_BREAK) },
        { type = "button", name = GetString(FURYSACCOUNTSYNC_TICK_THE_STARTER_SET_ONLY), width = "half",
          tooltip = GetString(FURYSACCOUNTSYNC_BACK_TO_HOW_A_NEW_INSTALL_2),
          func = function() ZO_ClearTable(sv.pick); AS.RefreshWindow(); walk:Refresh() end },
        { type = "button", name = GetString(FURYSACCOUNTSYNC_UNTICK_ALL), width = "half",
          tooltip = GetString(FURYSACCOUNTSYNC_UNTICKS_EVERY_ADDON_HERE_SO_APPLY),
          func = function() for _, name in ipairs(AS.SortedCopiedNames()) do sv.pick[name] = false end; AS.RefreshWindow(); walk:Refresh() end },
    }
    for _, name in ipairs(AS.SortedCopiedNames()) do
        local addon = name
        controls[#controls + 1] = { type = "checkbox", name = addon,
            tooltip = AS.PickTip(addon, GetString(FURYSACCOUNTSYNC_COPY_THIS_ADDON_S_SETTINGS_FROM_2)),
            disabled = function() return type(_G[addon]) ~= "table" end,
            getFunc = function() return AS.IsPicked(addon) end,
            setFunc = function(v) AS.SetPicked(addon, v); AS.RefreshWindow() end }
    end
    controls[#controls + 1] = { type = "description", text = GetString(FURYSACCOUNTSYNC_AN_ADDON_THAT_ISN_T_ON) }
    return { title = GetString(FURYSACCOUNTSYNC_WHICH_ADDONS_ONLY_FOR_ADDON_SETTINGS),
        intro = GetString(FURYSACCOUNTSYNC_THIS_LIST_ONLY_MATTERS_IF_YOU), controls = controls }
end

local function StepUse()
    return { title = GetString(FURYSACCOUNTSYNC_STEP_3_COPY_IT),
        intro = GetString(FURYSACCOUNTSYNC_HERE_IS_HOW_YOU_USE_IT),
        controls = Lines({
            GetString(FURYSACCOUNTSYNC_N1_ON_THE_MAIN_ACCOUNT_TYPE),
            GetString(FURYSACCOUNTSYNC_N2_ON_ANOTHER_ACCOUNT_TYPE_FAS),
            GetString(FURYSACCOUNTSYNC_N3_HAPPY_WITH_THE_LIST_PRESS),
            GetString(FURYSACCOUNTSYNC_N4_ADDON_SETTINGS_AND_WINDOW_SPOTS),
            GetString(FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_PER_CHARACTER),
        }, {
            { type = "button", name = GetString(FURYSACCOUNTSYNC_OPEN_THE_WINDOW), tooltip = GetString(FURYSACCOUNTSYNC_OPENS_THE_FAS_WINDOW_NEXT_TO),
              func = function() AS.OpenWindow() end },
        }) }
end

local function StepOops()
    return { title = GetString(FURYSACCOUNTSYNC_IF_SOMETHING_GOES_WRONG),
        intro = GetString(FURYSACCOUNTSYNC_DON_T_PANIC_HERE_IS_HOW),
        controls = Lines({
            GetString(FURYSACCOUNTSYNC_UNDO_ADDON_COPIES_IN_ACCOUNT_SYNC),
            GetString(FURYSACCOUNTSYNC_ONLY_ONE_ADDON_WENT_WRONG_TYPE),
            GetString(FURYSACCOUNTSYNC_WANT_TO_TELL_ME_ABOUT_IT),
        }) }
end

local function StepTool()
    return { title = GetString(FURYSACCOUNTSYNC_WINDOWS_TOOL_OPTIONAL),
        intro = GetString(FURYSACCOUNTSYNC_THERE_IS_ALSO_A_SEPARATE_TOOL),
        controls = {
            { type = "button", name = GetString(FURYSACCOUNTSYNC_GET_THE_WINDOWS_TOOLS),
              tooltip = GetString(FURYSACCOUNTSYNC_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB),
              func = function() RequestOpenUnsafeURL(AS.toolUrl) end },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_CHARACTER_BUILDS_USED_TO_LIVE_HERE) },
        } }
end

local function StepDone()
    local sv = AS.SV()
    return { title = GetString(FURYSACCOUNTSYNC_YOU_RE_ALL_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                if not sv.main then return GetString(FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_YET_NEXT_LOG) end
                if AS.IsMain() then return GetString(FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_ACCOUNT_NEXT) end
                return GetString(FURYSACCOUNTSYNC_THIS_ACCOUNT_COPIES) .. AS.Theme.Account(sv.main) .. GetString(FURYSACCOUNTSYNC_NEXT_OPEN_THE_FAS_WINDOW_AND)
              end },
            { type = "description", text = function()
                local names, pages = {}, 0
                for _, p in ipairs(AS.PANELS) do
                    if sv.what.panels[p.key] then pages = pages + 1 end
                end
                if pages > 0 then names[#names + 1] = string.format(GetString(FURYSACCOUNTSYNC_OF_GAME_SETTINGS_PAGES), pages, #AS.PANELS) end
                if sv.what.keybinds then names[#names + 1] = GetString(FURYSACCOUNTSYNC_KEYBINDS_2) end
                if sv.what.chat then names[#names + 1] = GetString(FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE_2) end
                if sv.what.addons then names[#names + 1] = GetString(FURYSACCOUNTSYNC_ADDON_SETTINGS_3) end
                if sv.what.layout then names[#names + 1] = GetString(FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND_2) end
                if #names == 0 then return GetString(FURYSACCOUNTSYNC_NOTHING_IS_TICKED_TO_COPY_YET) end
                return GetString(FURYSACCOUNTSYNC_TICKED_TO_COPY) .. table.concat(names, ", ") .. GetString(FURYSACCOUNTSYNC_AUTOMATIC_SNAPSHOT) .. (sv.autoSnapshot and (GetString(FURYSACCOUNTSYNC_ON_3)) or GetString(FURYSACCOUNTSYNC_OFF_2)) .. "."
              end },
            { type = "button", name = GetString(FURYSACCOUNTSYNC_OPEN_THE_WINDOW), width = "half",
              tooltip = GetString(FURYSACCOUNTSYNC_OPENS_THE_FAS_WINDOW_TAKE_SNAPSHOT),
              func = function() walk:Hide() AS.OpenWindow() end },
            { type = "button", name = GetString(FURYSACCOUNTSYNC_OPEN_SETTINGS), width = "half",
              tooltip = GetString(FURYSACCOUNTSYNC_OPENS_ACCOUNT_SYNC_SETTINGS_WHERE_EVERY),
              func = function() walk:Hide() AS.OpenSettings() end },
            { type = "button", name = GetString(FURYSACCOUNTSYNC_HOW_IT_WORKS), width = "half",
              tooltip = GetString(FURYSACCOUNTSYNC_ONE_PAGE_ON_HOW_IT_WORKS),
              func = function() walk:Hide() AS.ShowStart() end },
            { type = "description", text = GetString(FURYSACCOUNTSYNC_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) },
        } }
end

function AS.ShowWalkthrough()
    AS.SV().walkthroughPending = nil
    if not walk then
        walk = AS.Theme.SettingsWindow(nil, {
            title = GetString(FURYSACCOUNTSYNC_FURY_S_ACCOUNT_SYNC_START_HERE), version = AS.version,
            steps = { StepWelcome(), StepMain(), StepMainChars(), StepThis(), StepWhat(), StepAddons(),
                      StepUse(), StepOops(), StepTool(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The first time the /fas window opens on a new install.
function AS.WalkthroughIfPending()
    if AS.SV().walkthroughPending then zo_callLater(AS.ShowWalkthrough, 200) end
end
