-- Start here: a short guide in LibFury's guide window, with the real settings in it. It opens with the
-- /fas window the first time on a new install; the Start here button on the window, the settings page
-- and /fas start bring it back. "How it works" (last step, and /fas guide) is a page of its own.

local AS = FurysAccountSync

local G   -- LibFury's guide parts; the theme is made after this file ran
local walk

local function Leave(name, hint, tooltip, Open)
    return { type = "button", name = name, width = "half", hint = hint, tooltip = GetString(tooltip),
        func = function()
            walk:Hide()
            Open()
        end }
end

local function StepWelcome()
    return G.Welcome(SI_FURYSACCOUNTSYNC_WELCOME_TO_FURY_S_ACCOUNT_SYNC, SI_FURYSACCOUNTSYNC_SH1_IDEA,
        { SI_FURYSACCOUNTSYNC_SH1_2_1, SI_FURYSACCOUNTSYNC_SH1_2_2, SI_FURYSACCOUNTSYNC_SH1_2_3, SI_FURYSACCOUNTSYNC_SH1_2_4 },
        { G.Word(SI_FURYSACCOUNTSYNC_SH1_3), G.Know(SI_FURYSACCOUNTSYNC_SH1_4) })
end

local function SnapshotTime(sv)
    return sv.snapshot and AS.When(sv.snapshot.time) or GetString(SI_FURYSACCOUNTSYNC_NONE_YET)
end

local function MainText()
    local sv = AS.SV()
    if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_CHOSEN_YET_2) end
    if AS.IsMain() then
        return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_DONE_THIS_ACCOUNT_ACCOUNT_IS_THE_MAIN), AS.Theme.Account(sv.main))
            .. " " .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_SNAP_STATUS), SnapshotTime(sv))
    end
    return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_IS_ACCOUNT_SNAPSHOT), AS.Theme.Account(sv.main), SnapshotTime(sv))
end

local function NotMain() return not AS.IsMain() end

-- One of the three "same on all this account's characters" switches, as in settings > 1. Main account.
local function Same(sv, field, name, tooltip, Copy)
    return { type = "checkbox", name = GetString(name), tooltip = GetString(tooltip), disabled = NotMain,
        getFunc = function() return sv[field] end,
        setFunc = function(on)
            sv[field] = on
            if on and AS.IsMain() and not AS.IsMainChar() then Copy() end
        end }
end

local function StepMain()
    local sv = AS.SV()
    return { title = SI_FURYSACCOUNTSYNC_SH2_TITLE, idea = SI_FURYSACCOUNTSYNC_SH2_IDEA, controls = {
        { type = "description", text = MainText },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN), hint = SI_FURYSACCOUNTSYNC_SH2_2,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_ACCOUNT_YOU_RE_ON_BECOMES_2),
          disabled = function() return AS.IsMain() end,
          func = function() AS.MakeMain() end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_TAKE_SNAPSHOT), hint = SI_FURYSACCOUNTSYNC_SH2_3,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_G_SNAP_TIP), disabled = NotMain,
          func = function() AS.TakeSnapshot() end },
        { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_TAKE_A_SNAPSHOT_AUTOMATICALLY), hint = SI_FURYSACCOUNTSYNC_SH2_4,
          suggested = true, tooltip = GetString(SI_FURYSACCOUNTSYNC_ON_THE_MAIN_ACCOUNT_SAVES_A_2), disabled = NotMain,
          getFunc = LibFury.SvGet(sv, "autoSnapshot"),
          setFunc = LibFury.SvSet(sv, "autoSnapshot") },
        G.Text(SI_FURYSACCOUNTSYNC_SH2_6),
        Same(sv, "mainSettings", SI_FURYSACCOUNTSYNC_SAME_GAME_SETTINGS_ON_ALL_THIS,
            SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_ITS_SETTINGS_PER, function() AS.CopySettingsHere() end),
        Same(sv, "mainKeys", SI_FURYSACCOUNTSYNC_SAME_KEYBINDS_ON_ALL_THIS_ACCOUNT,
            SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_KEYBINDS_PER_CHARACTER, function() AS.CopyKeysHere() end),
        Same(sv, "mainLayout", SI_FURYSACCOUNTSYNC_SAME_CHAT_AND_METER_SPOTS_ON,
            SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_THE_CHAT_WINDOW, function() AS.CopyLayoutHere() end),
        G.Know(SI_FURYSACCOUNTSYNC_SH2_5),
    } }
end

-- One tick of "what to copy"; `ticks` is the saved table that holds it.
local function Tick(ticks, key, name, tooltip, hint)
    return { type = "checkbox", name = name, tooltip = tooltip, hint = hint,
        getFunc = function() return ticks[key] end,
        setFunc = function(on)
            ticks[key] = on
            AS.RefreshWindow()
        end }
end

-- The ticks that never reload the UI and never touch an addon.
local function StepSafe()
    local what = AS.SV().what
    local controls = {}
    for _, p in ipairs(AS.PANELS) do
        controls[#controls + 1] = Tick(what.panels, p.key,
            zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTINGS_PAGE_NAME), p.name),
            zo_strformat(GetString(SI_FURYSACCOUNTSYNC_EVERYTHING_ON_THE_GAME_S_PAGE_SETTINGS), p.name))
    end
    controls[#controls + 1] = Tick(what, "keybinds", GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_3),
        GetString(SI_FURYSACCOUNTSYNC_EVERY_KEY_YOU_CAN_REBIND_INCLUDING_2), SI_FURYSACCOUNTSYNC_SH3_2)
    controls[#controls + 1] = Tick(what, "chat", GetString(SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE),
        GetString(SI_FURYSACCOUNTSYNC_THE_COLOR_OF_EACH_CHAT_CHANNEL), SI_FURYSACCOUNTSYNC_SH3_3)
    controls[#controls + 1] = G.Know(SI_FURYSACCOUNTSYNC_SH3_4)
    return { title = SI_FURYSACCOUNTSYNC_SH3_TITLE, idea = SI_FURYSACCOUNTSYNC_SH3_IDEA, controls = controls }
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
    return { title = SI_FURYSACCOUNTSYNC_SH4_TITLE, idea = SI_FURYSACCOUNTSYNC_SH4_IDEA, controls = {
        Tick(sv.what, "layout", GetString(SI_FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND),
            GetString(SI_FURYSACCOUNTSYNC_WHERE_THE_BASE_GAME_S_CHAT_2), SI_FURYSACCOUNTSYNC_SH4_1),
        Tick(sv.what, "addons", GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_2),
            GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_TIP), SI_FURYSACCOUNTSYNC_SH4_2),
        G.Heads(SI_FURYSACCOUNTSYNC_SH4_3),
        { type = "description", text = function()
            return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_CAREFUL_COUNT), PickedCount())
          end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_TICK_STARTER_SET_ONLY), hint = SI_FURYSACCOUNTSYNC_SH4_5,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_BACK_TO_HOW_A_NEW_INSTALL),
          func = function()
              ZO_ClearTable(sv.pick)
              AS.RefreshWindow()
          end },
    } }
end

local function ModeNames()
    return { GetString(SI_FURYSACCOUNTSYNC_OFF), GetString(SI_FURYSACCOUNTSYNC_ASK_ME_WHEN_I_LOG_IN),
            GetString(SI_FURYSACCOUNTSYNC_AUTOMATICALLY_WHEN_I_LOG_IN) },
        { "off", "ask", "auto" }
end

local function StepCopy()
    local sv = AS.SV()
    local names, values = ModeNames()
    return { title = SI_FURYSACCOUNTSYNC_SH5_TITLE, idea = SI_FURYSACCOUNTSYNC_SH5_IDEA, controls = {
        G.List(SI_FURYSACCOUNTSYNC_SH5_1_1, SI_FURYSACCOUNTSYNC_SH5_1_2, SI_FURYSACCOUNTSYNC_SH5_1_3),
        { type = "dropdown", name = GetString(SI_FURYSACCOUNTSYNC_COPY_THE_MAIN_S_SETUP), hint = SI_FURYSACCOUNTSYNC_SH5_2,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_ON_THIS_ACCOUNT_WHEN_THE_MAIN_2),
          choices = names, choicesValues = values,
          disabled = function() return AS.IsMain() or not sv.main end,
          getFunc = function() return AS.AccountRecord().mode end,
          setFunc = function(mode)
              AS.AccountRecord().mode = mode
              AS.RefreshWindow()
          end },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), hint = SI_FURYSACCOUNTSYNC_SH5_3,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_FAS_WINDOW_NEXT_TO),
          func = function() AS.OpenWindow() end },
        G.Know(SI_FURYSACCOUNTSYNC_SH5_4),
    } }
end

local function StepOops()
    return { title = SI_FURYSACCOUNTSYNC_IF_SOMETHING_GOES_WRONG, idea = SI_FURYSACCOUNTSYNC_SH6_IDEA, controls = {
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_UNDO_ADDON_COPIES), hint = SI_FURYSACCOUNTSYNC_SH6_1,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_PUTS_BACK_THE_ADDON_SETTINGS_AND),
          warning = GetString(SI_FURYSACCOUNTSYNC_ASKS_FIRST_THEN_RELOADS_THE_UI),
          disabled = function() return AS.UndoInfo() == nil end,
          func = function() AS.Undo() end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_MAKE_A_REPORT_LINE), hint = SI_FURYSACCOUNTSYNC_SH6_2,
          tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_WINDOW_WITH_ONE_LINE),
          func = function() AS.ShowReportBox() end },
        G.Know(SI_FURYSACCOUNTSYNC_G_OOPS_OTHER),
    } }
end

local function NextText()
    local sv = AS.SV()
    if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_G_DONE_NO_MAIN) end
    if AS.IsMain() then return GetString(SI_FURYSACCOUNTSYNC_SH7_1) end
    return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_ACCOUNT_COPIES_ACCOUNT_NEXT_OPEN), AS.Theme.Account(sv.main))
end

-- The names of what is ticked to copy, and of what is not.
local function TickedNames(what)
    local on, off, pages = {}, {}, 0
    local total = #AS.PANELS
    for _, p in ipairs(AS.PANELS) do
        if what.panels[p.key] then pages = pages + 1 end
    end
    if pages > 0 then
        on[1] = string.format(GetString(SI_FURYSACCOUNTSYNC_OF_GAME_SETTINGS_PAGES), pages, total)
    end
    if pages < total then
        off[1] = string.format(GetString(SI_FURYSACCOUNTSYNC_OF_GAME_SETTINGS_PAGES), total - pages, total)
    end
    local function Add(ticked, name)
        local list = ticked and on or off
        list[#list + 1] = GetString(name)
    end
    Add(what.keybinds, SI_FURYSACCOUNTSYNC_KEYBINDS_2)
    Add(what.chat, SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE_2)
    Add(what.addons, SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_3)
    Add(what.layout, SI_FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND_2)
    return on, off
end

local function TickedText()
    local sv = AS.SV()
    local on, off = TickedNames(sv.what)
    if #on == 0 then return GetString(SI_FURYSACCOUNTSYNC_NOTHING_IS_TICKED_TO_COPY_YET) end
    local line = sv.autoSnapshot and SI_FURYSACCOUNTSYNC_TICKED_TO_COPY_AUTOMATIC_SNAPSHOT_ON
        or SI_FURYSACCOUNTSYNC_TICKED_TO_COPY_AUTOMATIC_SNAPSHOT_OFF
    local text = zo_strformat(GetString(line), table.concat(on, ", "))
    if #off == 0 then return text end
    return text .. "\n" .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_DONE_NOT_TICKED), table.concat(off, ", "))
end

local function LoginText()
    if not AS.SV().main or AS.IsMain() then return "" end
    local names, values = ModeNames()
    local mode = ZO_IndexOfElementInNumericallyIndexedTable(values, AS.AccountRecord().mode) or 1
    return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_G_DONE_LOGIN), names[mode])
end

local function StepDone()
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_FURYSACCOUNTSYNC_SH7_IDEA, controls = {
        { type = "description", text = NextText },
        { type = "description", text = TickedText },
        { type = "description", text = LoginText },
        G.Know(SI_FURYSACCOUNTSYNC_SH7_3),
        G.Remember(SI_FURYSACCOUNTSYNC_SH7_4_1, SI_FURYSACCOUNTSYNC_SH7_4_2, SI_FURYSACCOUNTSYNC_G_DONE_KEY),
        Leave(SI_LIBFURY_W_OPEN_THE_WINDOW, SI_FURYSACCOUNTSYNC_SH7_5, SI_FURYSACCOUNTSYNC_OPENS_THE_FAS_WINDOW_TAKE_SNAPSHOT,
            function() AS.OpenWindow() end),
        Leave(SI_LIBFURY_W_OPEN_SETTINGS, SI_FURYSACCOUNTSYNC_SH7_6, SI_FURYSACCOUNTSYNC_OPENS_ACCOUNT_SYNC_SETTINGS_WHERE_EVERY,
            function() AS.OpenSettings() end),
        Leave(SI_FURYSACCOUNTSYNC_HOW_IT_WORKS, SI_FURYSACCOUNTSYNC_SH7_7, SI_FURYSACCOUNTSYNC_ONE_PAGE_ON_HOW_IT_WORKS,
            function() AS.ShowStart() end),
    } }
end

function AS.ShowWalkthrough()
    AS.SV().walkthroughPending = nil
    if not walk then
        G = AS.Theme.Guide
        walk = AS.Theme.SettingsWindow(nil, {
            title = GetString(SI_FURYSACCOUNTSYNC_FURY_S_ACCOUNT_SYNC_START_HERE), version = AS.version, dots = true,
            video = "https://youtube.com/live/HGjhkhiogR4",
            steps = { StepWelcome(), StepMain(), StepSafe(), StepCareful(), StepCopy(), StepOops(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The first time the /fas window opens on a new install.
function AS.WalkthroughIfPending()
    if AS.SV().walkthroughPending then zo_callLater(AS.ShowWalkthrough, 200) end
end
