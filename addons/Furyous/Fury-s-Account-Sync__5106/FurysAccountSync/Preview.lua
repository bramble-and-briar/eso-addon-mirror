-- Fury's Account Sync - the texts of the window: the first steps, what Apply would change, the other accounts, the report line.

local AS = FurysAccountSync
local I = AS.inner
local OTHER_SYNC_MAIN_TEXT, OTHER_SYNC_TEXT, ForEachSetting = I.OTHER_SYNC_MAIN_TEXT, I.OTHER_SYNC_TEXT, I.ForEachSetting
local KeyCount, ReloadCount = I.KeyCount, I.ReloadCount

-- A setting's value the way the game's Settings menu words it: Off and On for a tickbox, the
-- game's own text for a choice where the game has one. Anything else is shown as it is stored.
local optionData
local function OptionData(system, settingId)
    if not optionData then
        optionData = {}
        local function note(s, i, _, data) optionData[s .. ":" .. i] = data end
        for _, p in ipairs(AS.PANELS) do ForEachSetting(p.panel, note) end
        ForEachSetting(SETTING_PANEL_AUDIO, note, SETTING_TYPE_AUDIO)
    end
    return optionData[system .. ":" .. settingId]
end

-- The game's own hover text of a setting, nil when it has none.
function I.SettingTip(system, settingId)
    local data = OptionData(system, settingId)
    local id = data and data.tooltipText
    if type(id) == "number" then return GetString(id) end
    return type(id) == "string" and id or nil
end

local function ValueText(system, settingId, value)
    local text = tostring(value)
    local data = OptionData(system, settingId)
    if not data then return text end
    if data.controlType == OPTIONS_CHECKBOX then
        if text == "1" or text == "true" then return GetString(SI_CHECK_BUTTON_ON) end
        if text == "0" or text == "false" then return GetString(SI_CHECK_BUTTON_OFF) end
    elseif type(data.valueStringPrefix) == "string" then
        local stringId = _G[data.valueStringPrefix .. text]
        if type(stringId) == "number" and GetString(stringId) ~= "" then return GetString(stringId) end
    end
    return text
end

local function SnapshotKeyCounts(snap)
    if snap.keybinds then
        local bound = 0
        for _, k in ipairs(snap.keybinds) do if k[3] ~= 0 then bound = bound + 1 end end
        return bound
    end
    return #(snap.binds or {})
end

-- Describing a plan (used by the preview and by the report after copying) Text colors follow the
-- theme. AS.Theme is made in Fury.lua, which loads after this file, so they are filled in when the
-- addon finishes loading (SetTextColors in OnLoaded).
I.C_HEAD, I.C_TEXT, I.C_SUB, I.C_MUTED, I.C_GOOD, I.C_WARN = "", "", "", "", "", ""

local function ActionLabel(actionName)
    local stringId = _G["SI_BINDING_NAME_" .. actionName]
    if type(stringId) == "number" and GetString(stringId) ~= "" then return GetString(stringId) end
    return actionName
end

local function KeyLabel(e)
    local label = ActionLabel(e[10])
    if e[4] > 1 then
        label = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_ACTION_KEY_N), label, tostring(e[4]))
    end
    return label
end

local function KeyLines(plan, add)
    if KeyCount(plan) == 0 then return end
    add(I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_KEYBINDS) .. I.C_MUTED .. "(" .. KeyCount(plan) .. ")|r")
    local shown = 0
    for _, list in ipairs({ plan.bind, plan.steal, plan.unbind }) do
        for _, e in ipairs(list) do
            if shown < 60 then
                local keyText = (e[5] and e[5] ~= 0) and ZO_Keybindings_GetBindingStringFromKeys(e[5], e[6], e[7], e[8], e[9])
                    or GetString(SI_FURYSACCOUNTSYNC_NOT_BOUND)
                local why = e.takenBy
                    and ("  " .. I.C_MUTED
                        .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_USES_ITS_KEY_FOR_ACTION), ActionLabel(e.takenBy)))
                    or ""
                add("  " .. I.C_TEXT .. KeyLabel(e) .. "|r  " .. I.C_MUTED .. "> |r" .. I.C_TEXT .. keyText .. "|r" .. why)
            end
            shown = shown + 1
        end
    end
    if shown > 60 then
        add("  " .. I.C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_AND_N_MORE), tostring(shown - 60)))
    end
end

local function PlanLines(plan, add)
    local byPage, order = {}, {}
    for _, e in ipairs(plan.settings) do
        if not byPage[e.page] then byPage[e.page] = {}; order[#order + 1] = e.page end
        table.insert(byPage[e.page], e)
    end
    for _, page in ipairs(order) do
        add(I.C_HEAD .. page .. "|r " .. I.C_MUTED .. "(" .. #byPage[page] .. ")|r")
        for _, e in ipairs(byPage[page]) do
            local name = (e.t ~= "" and e.t) or zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTING_N_N), tostring(e.s), tostring(e.i))
            add("  " .. I.C_TEXT .. name .. "|r  " .. I.C_MUTED .. ValueText(e.s, e.i, e.old) .. " > |r" ..
                I.C_TEXT .. ValueText(e.s, e.i, e.v) .. "|r")
        end
    end
    KeyLines(plan, add)
    if plan.chat then
        add(I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_CHAT) .. I.C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_COLORS_TEXT_SIZE_AND_FADE))
    end
    if #plan.addons > 0 then
        add(I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS) .. I.C_MUTED .. "(" .. #plan.addons .. ")|r")
        for _, e in ipairs(plan.addons) do
            local detail = e.added and (GetString(SI_FURYSACCOUNTSYNC_NONE_HERE_YET))
                or (e.parts == 1 and (GetString(SI_FURYSACCOUNTSYNC_N1_PART_DIFFERS))
                    or zo_strformat(GetString(SI_FURYSACCOUNTSYNC_N_PARTS_DIFFER), tostring(e.parts)))
            local name = e.name
            if e.profile ~= "Default" then name = name .. " (" .. tostring(e.profile) .. ")" end
            add("  " .. I.C_TEXT .. name .. "|r  " .. I.C_MUTED .. detail .. "|r")
        end
    end
    if #plan.layout > 0 then
        local names = {}
        for _, part in ipairs(plan.layout) do names[#names + 1] = part.name end
        add(I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_WINDOW_LAYOUT) .. I.C_TEXT .. table.concat(names, ", ") .. "|r")
    end
end

-- One line that says what this copy of the addon is set to and how the last copy went, to paste
-- into a comment when something goes wrong. It holds no account or character names.
function AS.ReportLine()
    local rec = AS.AccountRecord()
    local what = AS.SV().what
    local copies = {}
    for _, p in ipairs(AS.PANELS) do
        if what.panels[p.key] then copies[#copies + 1] = p.key end
    end
    if what.keybinds then copies[#copies + 1] = "keybinds" end
    if what.chat then copies[#copies + 1] = "chat" end
    if what.addons then copies[#copies + 1] = "addons" end
    if what.guildList then copies[#copies + 1] = "guild list" end
    if what.layout then copies[#copies + 1] = "layout" end
    local ticked = {}
    for _, name in ipairs(AS.SortedCopiedNames()) do
        if AS.IsPicked(name) and type(_G[name]) == "table" then ticked[#ticked + 1] = name end
    end
    local last = "none"
    if rec.last then
        last = AS.When(rec.last.time) .. ": " .. tostring(rec.last.summary) .. ", " .. tostring(rec.last.left or 0) .. " left, " ..
            (rec.last.finished and "finished" or "stopped")
    end
    local role = (not AS.SV().main and "no main yet") or (AS.IsMain() and "main") or ("other account, at login " .. tostring(rec.mode))
    return table.concat({
        "Fury's Account Sync " .. AS.version,
        "game " .. tostring(GetAPIVersion()),
        "this account: " .. role,
        "snapshot: " .. (AS.SV().snapshot and AS.When(AS.SV().snapshot.time) or "none"),
        "copies: " .. table.concat(copies, ","),
        GetString(SI_FURYSACCOUNTSYNC_ADDONS_TICKED_AND_RUNNING) .. (#ticked > 0 and table.concat(ticked, ",") or "none"),
        "can undo: " .. (#AS.UndoNames() > 0 and table.concat(AS.UndoNames(), ",") or "none"),
        "not on the list: " .. (#AS.UnlistedAddons() > 0 and table.concat(AS.UnlistedAddons(), ",") or "none"),
        GetString(SI_FURYSACCOUNTSYNC_OTHER_SYNC_ADDON_ACTIVE) .. tostring(AS.OtherSyncActive()),
        "last copy: " .. last,
    }, " | ")
end

-- Preview text for the window
-- How many accounts other than the main have copied a snapshot at least once.
local function AccountsThatCopied()
    local n = 0
    for account, rec in pairs(AS.SV().accounts) do
        if account ~= AS.SV().main and type(rec) == "table" and (rec.applied or 0) > 0 then n = n + 1 end
    end
    return n
end

-- The setup as numbered steps, each marked Done, Next or Later, for as long as it isn't finished.
-- Returns nil once this account has nothing left to set up.
local function StepsText()
    local snap = AS.SV().snapshot
    local isMain = AS.IsMain()
    local copiedHere = (AS.AccountRecord().applied or 0) > 0
    local done1 = AS.SV().main ~= nil
    local done2 = done1 and snap ~= nil
    local done3
    if isMain then done3 = AccountsThatCopied() > 0 else done3 = copiedHere end
    if done1 and done2 and done3 then return nil end

    local nextShown = false
    local function mark(done)
        if done then return I.C_GOOD .. GetString(SI_FURYSACCOUNTSYNC_DONE) end
        if not nextShown then
            nextShown = true
            return I.C_WARN .. GetString(SI_FURYSACCOUNTSYNC_NEXT)
        end
        return I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_LATER)
    end
    local lines = { I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_GETTING_STARTED), "" }
    local function add(text) lines[#lines + 1] = text end

    add(mark(done1) .. I.C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_N1_CHOOSE_YOUR_MAIN_ACCOUNT))
    if done1 then
        add("            " .. I.C_SUB .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_IS_ACCOUNT_YOUR_OTHER_ACCOUNTS), AS.SV().main))
    else
        add("            " .. I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_THAT_IS_THE_ACCOUNT_THE_OTHERS_SHOULD))
    end
    add("")
    add(mark(done2) .. I.C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_N2_TAKE_A_SNAPSHOT_ON_THE))
    if done2 then
        add("            " .. I.C_SUB
            .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_TAKEN_TIME_ON_CHARACTER), AS.When(snap.time), snap.char or "?"))
    elseif isMain then
        add("            " .. I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_PRESS_TAKE_SNAPSHOT_ABOVE_IT_SAVES))
    elseif done1 then
        add("            " .. I.C_SUB .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ACCOUNT_TYPE_FAS), AS.SV().main))
    else
        add("            " .. I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_IT_SAVES_THE_MAIN_S_GAME))
    end
    add("")
    add(mark(done3) .. I.C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_N3_COPY_IT_ON_YOUR_OTHER))
    if isMain then
        add("            " .. I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ANOTHER_ACCOUNT_AND))
    elseif done2 then
        add("            " .. I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_THE_LIST_BELOW_IS_WHAT_WOULD))
    else
        add("            " .. I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_ON_EACH_OTHER_ACCOUNT_FAS_LISTS))
    end
    add("")
    add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_LATER_ON_AT_LOGIN_ON_EACH_OTHER_ACCOUNT))
    return table.concat(lines, "\n")
end
AS.StepsText = StepsText

-- On the main: every other account that has logged in with the addon, and where it stands.
function AS.AccountLines(add)
    local snap = AS.SV().snapshot
    local names = {}
    for account in pairs(AS.SV().accounts) do
        -- Hidden accounts are left out in Stealth mode (LibFury)
        if account ~= AS.SV().main and not AS.Theme.HiddenAccount(account) then
            names[#names + 1] = account
        end
    end
    if #names == 0 then return end
    table.sort(names)
    add(I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS) .. I.C_MUTED .. "(" .. #names .. ")|r")
    for _, account in ipairs(names) do
        local rec = AS.SV().accounts[account]
        local mode = (rec.mode == "auto" and GetString(SI_FURYSACCOUNTSYNC_AUTOMATIC))
            or (rec.mode == "ask" and GetString(SI_FURYSACCOUNTSYNC_ASK_ME)) or GetString(SI_FURYSACCOUNTSYNC_OFF)
        local current = 0
        for _, copiedAt in pairs(rec.chars or {}) do
            if copiedAt >= snap.time then current = current + 1 end
        end
        local state
        if (rec.applied or 0) == 0 then
            state = I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_HAS_NEVER_COPIED)
        elseif current > 0 then
            state = I.C_GOOD
                .. (current == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_CHARACTER_HAS_THIS_SNAPSHOT)
                    or string.format(GetString(SI_FURYSACCOUNTSYNC_N_CHARACTERS_HAVE_THIS_SNAPSHOT), current))
        else
            state = I.C_WARN .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_BEHIND_LAST_COPIED_THE_SNAPSHOT_OF_TIME), AS.When(rec.applied))
        end
        add("  " .. I.C_TEXT .. account .. "|r  " .. state .. I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_AT_LOGIN) .. mode .. "|r")
    end
    add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_A_CHARACTER_CATCHES_UP_THE_NEXT))
    add("")
end

-- On the main: what differs between this character and the snapshot, so it is plain when the
-- snapshot is out of date.
local function MainChangeLines(add)
    local plan = AS.Plan(true)
    local keys = #plan.bind + #plan.unbind
    local count = #plan.settings + keys + (plan.chat and 1 or 0)
    if count == 0 then
        add(I.C_GOOD .. GetString(SI_FURYSACCOUNTSYNC_THE_SNAPSHOT_IS_UP_TO_DATE))
        return
    end
    add(I.C_WARN
        .. (count == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_THING_HAS_CHANGED_SINCE_THE_SNAPSHOT)
            or string.format(GetString(SI_FURYSACCOUNTSYNC_N_THINGS_HAVE_CHANGED_SINCE_THE_SNAPSHOT), count)))
    local shown = 0
    for _, e in ipairs(plan.settings) do
        if shown < 30 then
            local name = (e.t ~= "" and e.t) or zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTING_N_N), tostring(e.s), tostring(e.i))
            add("  " .. I.C_TEXT .. e.page .. ": " .. name .. "|r  " .. I.C_MUTED .. ValueText(e.s, e.i, e.v) .. " > |r" ..
                I.C_TEXT .. ValueText(e.s, e.i, e.old) .. "|r")
        end
        shown = shown + 1
    end
    for _, list in ipairs({ plan.bind, plan.unbind }) do
        for _, e in ipairs(list) do
            if shown < 30 then
                add("  " .. I.C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_KEYBIND_2) .. KeyLabel(e) .. "|r")
            end
            shown = shown + 1
        end
    end
    if plan.chat then
        if shown < 30 then
            add("  " .. I.C_TEXT .. GetString(SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_OR_FADE))
        end
        shown = shown + 1
    end
    if shown > 30 then
        add("  " .. I.C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_AND_N_MORE), tostring(shown - 30)))
    end
    add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_THESE_PER_CHARACTER_SO))
end

-- On the main account: what the snapshot holds and where the other accounts stand.
local function MainPreview(snap, steps)
    local n = 0
    for _, p in ipairs(AS.PANELS) do n = n + #(snap.settings[p.key] or {}) end
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if AS.OtherSyncActive() then
        add(I.C_WARN .. OTHER_SYNC_MAIN_TEXT .. "|r")
        add("")
    end
    add(I.C_HEAD .. GetString(SI_FURYSACCOUNTSYNC_THIS_IS_THE_MAIN_ACCOUNT))
    add("")
    add(I.C_TEXT .. string.format(GetString(SI_FURYSACCOUNTSYNC_THE_SNAPSHOT_HOLDS_GAME_SETTINGS_KEYBINDS),
        n, SnapshotKeyCounts(snap), AS.When(snap.time), snap.char or "?") .. "|r")
    add("")
    MainChangeLines(add)
    add("")
    AS.AccountLines(add)
    add(I.C_SUB .. GetString(SI_FURYSACCOUNTSYNC_YOUR_OTHER_ACCOUNTS_PICK_UP_A_NEW_SNAPSHOT))
    add("")
    add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_AND_WINDOW_LAYOUT_AREN_T_PART))
    if steps then
        add("")
        add(I.C_WARN .. GetString(SI_FURYSACCOUNTSYNC_NEXT_2) .. I.C_TEXT
            .. GetString(SI_FURYSACCOUNTSYNC_LOG_IN_ON_ANOTHER_ACCOUNT_IT_LISTS))
    end
    return table.concat(lines, "\n")
end

-- Which running addons are not copied: unticked ones, and ones this addon doesn't know.
local function AddonNotes(add)
    if not AS.SV().what.addons then
        add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_AREN_T_COPIED_YET))
    else
        add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_ARE_COPIED_FOR_ADDONS_THAT))
        local unticked = 0
        for _, name in ipairs(AS.SortedCopiedNames()) do
            if not AS.IsPicked(name) and type(_G[name]) == "table" then unticked = unticked + 1 end
        end
        if unticked > 0 then
            add(I.C_MUTED
                .. (unticked == 1 and GetString(SI_FURYSACCOUNTSYNC_N1_MORE_ADDON_IS_ON_THE_LIST)
                    or string.format(GetString(SI_FURYSACCOUNTSYNC_N_MORE_ADDONS_ARE_ON_THE_LIST), unticked)))
        end
        local skipped = {}
        for _, name in ipairs(AS.UnlistedAddons()) do
            if not AS.SV().extra[name] then skipped[#skipped + 1] = name end
        end
        if #skipped > 0 then
            add("")
            add(I.C_WARN
                .. (#skipped == 1 and GetString(SI_FURYSACCOUNTSYNC_NOT_COPIED_1_RUNNING_ADDON)
                    or string.format(GetString(SI_FURYSACCOUNTSYNC_NOT_COPIED_N_RUNNING_ADDONS), #skipped)))
            add("  " .. I.C_TEXT .. table.concat(skipped, ", ") .. "|r")
            add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THESE_ARE_SAVED_DATA_NAMES_THIS_ADDON))
        end
    end
end

function AS.PreviewText()
    local snap = AS.SV().snapshot
    local steps = StepsText()
    if not AS.SV().main or not snap then
        return steps
    end
    if AS.IsMain() then
        return MainPreview(snap, steps)
    end

    local plan = AS.Plan()
    local lines = {}
    local function add(text) lines[#lines + 1] = text end
    if steps then
        add(steps)
        add("")
    end
    if AS.OtherSyncActive() then
        add(I.C_WARN .. OTHER_SYNC_TEXT .. "|r")
        add("")
    end
    if AS.PlanCount(plan) == 0 then
        add(I.C_GOOD .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_CHARACTER_ALREADY_MATCHES_ACCOUNT), snap.by) .. "|r")
    else
        local count = AS.PlanCount(plan)
        add(I.C_HEAD
            .. (count == 1 and GetString(SI_FURYSACCOUNTSYNC_PRESSING_APPLY_CHANGES_1_THING)
                or string.format(GetString(SI_FURYSACCOUNTSYNC_PRESSING_APPLY_CHANGES_N_THINGS), count)))
    end
    add("")
    PlanLines(plan, add)
    if plan.keysMissing > 0 then
        add(I.C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_N_KEYBINDS_BELONG_TO_ADDONS_NOT_TURNED_ON), tostring(plan.keysMissing)))
    end
    add("")
    add(I.C_MUTED .. zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SNAPSHOT_FROM_ACCOUNT_TAKEN), snap.by, snap.char or "?", AS.When(snap.time),
        AS.When(AS.CopiedHere())))
    add(I.C_MUTED .. GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_SETTINGS_KEYBINDS_AND_2))
    if #plan.addons > 0 then
        add(GetString(SI_FURYSACCOUNTSYNC_WARNING_COPYING_ADDON_SETTINGS_CAN_BREAK) .. I.C_WARN
            .. GetString(SI_FURYSACCOUNTSYNC_SOME_ADDONS_KEEP_THINGS_THAT_BELONG_TO))
    end
    if ReloadCount(plan) > 0 then
        add(I.C_WARN .. GetString(SI_FURYSACCOUNTSYNC_COPYING_ADDON_SETTINGS_OR_WINDOW_LAYOUT) .. I.C_MUTED ..
            GetString(SI_FURYSACCOUNTSYNC_WHAT_THIS_ACCOUNT_HAD_BEFORE_CAN))
    end
    AddonNotes(add)
    return table.concat(lines, "\n")
end

I.PlanLines, I.ValueText, I.KeyLabel = PlanLines, ValueText, KeyLabel
