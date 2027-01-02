-- Fury's Account Sync - settings page (Settings > Addons > Fury's Account Sync)

local AS = FurysAccountSync

local panel
local window   -- the settings window (LibFury, T.BoxDoor)

local function ModeChoices()
    return { GetString(SI_FURYSACCOUNTSYNC_OFF), GetString(SI_FURYSACCOUNTSYNC_ASK_ME_WHEN_I_LOG_IN),
            GetString(SI_FURYSACCOUNTSYNC_AUTOMATICALLY_WHEN_I_LOG_IN) },
        { "off", "ask", "auto" }
end

local function AddAll(controls, list)
    for _, control in ipairs(list) do controls[#controls + 1] = control end
end

-- Every feature sits in its own box that opens and closes. Done by the shared file (LibFury, T.Boxes).
-- Two groups. "In this order" holds the four numbered boxes you set up in order; "Extras" holds the
-- rest, A to Z.
local function Boxes(options)
    return AS.Theme.Boxes(options)
end

-- The top of the page: what the addon does, Start here and the window.
local function AddIntro(controls)
    AddAll(controls, {
        { type = "description",
          text = GetString(SI_FURYSACCOUNTSYNC_MAKE_YOUR_OTHER_ACCOUNTS_ON_THIS_PC_MATCH) },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSACCOUNTSYNC_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() AS.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), width = "half",
          tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_FURY_S_ACCOUNT_SYNC),
          func = function() AS.OpenWindow() end },
        { type = "description",
          text = function()
              if AS.OtherSyncActive() then
                  return GetString(SI_FURYSACCOUNTSYNC_SYNCED_ACCOUNT_SETTINGS_IS_ON_SO_NOTHING)
              end
              return ""
          end },
    })
end

local function AddMainAccount(controls, sv)
    AddAll(controls, {
        { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_IN_THIS_ORDER), group = true },
        { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_N1_MAIN_ACCOUNT),
            tip = GetString(SI_FURYSACCOUNTSYNC_WHICH_ACCOUNT_THE_OTHERS_COPY_ITS) },
        { type = "description",
          text = function()
              if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_NO_MAIN_ACCOUNT_CHOSEN_YET_LOG) end
              if AS.IsMain() then
                  return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THIS_ACCOUNT_ACCOUNT_IS_THE_MAIN), AS.Theme.Account(sv.main))
              end
              return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_THE_MAIN_ACCOUNT_IS_ACCOUNT_SNAPSHOT), AS.Theme.Account(sv.main),
                     sv.snapshot and AS.When(sv.snapshot.time) or GetString(SI_FURYSACCOUNTSYNC_NONE_YET))
          end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_MAKE_THIS_ACCOUNT_THE_MAIN),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_ACCOUNT_YOU_RE_ON_BECOMES),
          disabled = function() return AS.IsMain() end,
          func = function() AS.MakeMain() end },
        { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_TAKE_A_SNAPSHOT_AUTOMATICALLY),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_ON_THE_MAIN_ACCOUNT_SAVES_A),
          disabled = function() return not AS.IsMain() end,
          getFunc = LibFury.SvGet(sv, "autoSnapshot"),
          setFunc = LibFury.SvSet(sv, "autoSnapshot") },
        { type = "description",
          text = function()
              if not AS.IsMain() then return "" end
              local name = AS.MainCharName()
              if not name then return GetString(SI_FURYSACCOUNTSYNC_MAIN_CHARACTER_NONE_YET_PRESS_TAKE) end
              return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_MAIN_CHARACTER_NAME_AUTOMATIC_SNAPSHOTS), name)
          end },
        { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_SAME_GAME_SETTINGS_ON_ALL_THIS),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_ITS_SETTINGS_PER),
          disabled = function() return not AS.IsMain() end,
          getFunc = function() return sv.mainSettings end,
          setFunc = function(v)
              sv.mainSettings = v
              if v and AS.IsMain() and not AS.IsMainChar() then AS.CopySettingsHere() end
          end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_COPY_SETTINGS_HERE),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_GIVES_THE_CHARACTER_YOU_RE_ON),
          disabled = function() return not AS.IsMain() or AS.IsMainChar() or not sv.snapshot end,
          func = function() AS.CopySettingsHere() end },
        { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_SAME_KEYBINDS_ON_ALL_THIS_ACCOUNT),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_KEYBINDS_PER_CHARACTER),
          disabled = function() return not AS.IsMain() end,
          getFunc = function() return sv.mainKeys end,
          setFunc = function(v)
              sv.mainKeys = v
              if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyKeysHere() end
          end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_COPY_KEYBINDS_HERE),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_GIVES_THE_CHARACTER_YOU_RE_ON_2),
          disabled = function() return not AS.IsMain() or AS.IsMainChar() or not sv.snapshot end,
          func = function() AS.CopyKeysHere() end },
        { type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_SAME_CHAT_AND_METER_SPOTS_ON),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_GAME_KEEPS_THE_CHAT_WINDOW),
          disabled = function() return not AS.IsMain() end,
          getFunc = function() return sv.mainLayout end,
          setFunc = function(v)
              sv.mainLayout = v
              if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyLayoutHere() end
          end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_COPY_WINDOW_SPOTS_HERE),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_GIVES_THE_CHARACTER_YOU_RE_ON_3),
          disabled = function() return not AS.IsMain() or AS.IsMainChar() or not AS.MainCharName() end,
          func = function() AS.CopyLayoutHere() end },
    })
end

local function AddThisAccount(controls, sv, names, values)
    AddAll(controls, {
        { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_N2_THIS_ACCOUNT),
            tip = GetString(SI_FURYSACCOUNTSYNC_WHETHER_THIS_ACCOUNT_COPIES_THE_MAIN) },
        { type = "description",
          text = function()
              if not sv.main then return GetString(SI_FURYSACCOUNTSYNC_GREYED_OUT_UNTIL_A_MAIN_ACCOUNT) end
              if AS.IsMain() then return GetString(SI_FURYSACCOUNTSYNC_GREYED_OUT_BECAUSE_THIS_IS_THE) end
              return GetString(SI_FURYSACCOUNTSYNC_THE_SAME_CHOICE_IS_THE_AT)
          end },
        { type = "dropdown", name = GetString(SI_FURYSACCOUNTSYNC_COPY_THE_MAIN_S_SETUP),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_ON_THIS_ACCOUNT_WHEN_THE_MAIN),
          choices = names, choicesValues = values,
          disabled = function() return AS.IsMain() or not sv.main end,
          getFunc = function() return AS.AccountRecord().mode end,
          setFunc = function(v)
              AS.AccountRecord().mode = v
              AS.RefreshWindow()
          end },
    })
end

local function AddWhatToCopy(controls, sv)
    AddAll(controls, {
        { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_N3_WHAT_TO_COPY), furyRows = true,
            tip = GetString(SI_FURYSACCOUNTSYNC_GAME_SETTINGS_PAGES_KEYBINDS_CHAT_LOOK) },
        { type = "description",
          text = GetString(SI_FURYSACCOUNTSYNC_GRAPHICS_AND_SOUND_ARE_ALREADY_THE) },
    })

    for _, p in ipairs(AS.PANELS) do
        controls[#controls + 1] = {
            type = "checkbox", name = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_SETTINGS_PAGE_NAME), p.name),
            tooltip = zo_strformat(GetString(SI_FURYSACCOUNTSYNC_EVERYTHING_ON_THE_GAME_S_PAGE_SETTINGS), p.name),
            getFunc = function() return sv.what.panels[p.key] end,
            setFunc = function(v) sv.what.panels[p.key] = v; AS.RefreshWindow() end,
        }
    end
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_KEYBINDS_3),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_EVERY_KEY_YOU_CAN_REBIND_INCLUDING),
        getFunc = function() return sv.what.keybinds end,
        setFunc = function(v) sv.what.keybinds = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_CHAT_COLORS_TEXT_SIZE_AND_FADE),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_COLOR_OF_EACH_CHAT_CHANNEL),
        getFunc = function() return sv.what.chat end,
        setFunc = function(v) sv.what.chat = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "description",
        text = GetString(SI_FURYSACCOUNTSYNC_WARNING_COPYING_ADDON_SETTINGS_CAN_BREAK_2),
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_2),
        warning = GetString(SI_FURYSACCOUNTSYNC_COPYING_ADDON_SETTINGS_CAN_BREAK_AN),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_SETTINGS_OF_THE_ADDONS_ON),
        getFunc = function() return sv.what.addons end,
        setFunc = function(v) sv.what.addons = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_GUILD_LIST),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_GUILD_LIST_TIP),
        disabled = function() return not sv.what.addons or not AS.IsPicked("FuryGMT_SV") end,
        getFunc = function() return sv.what.guildList end,
        setFunc = function(v) sv.what.guildList = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_CHAT_WINDOW_METERS_QUEST_TRACKER_AND),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_WHERE_THE_BASE_GAME_S_CHAT),
        getFunc = function() return sv.what.layout end,
        setFunc = function(v) sv.what.layout = v; AS.RefreshWindow() end,
    }
end

local function AddWhichAddons(controls, sv)
    -- One tickbox per listed addon, in a fold-out, so addon settings can be copied a few at a time.
    local pickBoxes = {
        { type = "description",
          text = GetString(SI_FURYSACCOUNTSYNC_ONLY_A_SMALL_SET_OF_WELL) },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_TICK_STARTER_SET_ONLY),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_BACK_TO_HOW_A_NEW_INSTALL),
          func = function() ZO_ClearTable(sv.pick); AS.RefreshWindow() end },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_UNTICK_ALL),
          tooltip = GetString(SI_FURYSACCOUNTSYNC_UNTICKS_EVERY_ADDON_HERE_SO_APPLY),
          func = function() for _, name in ipairs(AS.SortedCopiedNames()) do sv.pick[name] = false end; AS.RefreshWindow() end },
    }
    for _, name in ipairs(AS.SortedCopiedNames()) do
        pickBoxes[#pickBoxes + 1] = {
            type = "checkbox", name = name,
            tooltip = AS.PickTip(name, GetString(SI_FURYSACCOUNTSYNC_COPY_THIS_ADDON_S_SETTINGS_FROM)),
            disabled = function() return type(_G[name]) ~= "table" end,
            getFunc = function() return AS.IsPicked(name) end,
            setFunc = function(v) AS.SetPicked(name, v); AS.RefreshWindow() end,
        }
    end
    controls[#controls + 1] = {
        type = "submenu", name = GetString(SI_FURYSACCOUNTSYNC_N4_WHICH_ADDONS), furyRows = true,
        tooltip = GetString(SI_FURYSACCOUNTSYNC_CLICK_TO_SHOW_OR_HIDE_THE),
        controls = pickBoxes,
    }
end

local function AddUndo(controls)
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_UNDO_ADDON_COPIES),
        tip = GetString(SI_FURYSACCOUNTSYNC_PUT_BACK_THE_ADDON_SETTINGS_THIS) }
    controls[#controls + 1] = {
        type = "description",
        text = function()
            local names = AS.UndoNames()
            if #names == 0 then return GetString(SI_FURYSACCOUNTSYNC_UNDO_ONE_ADDON_NOTHING_HAS_BEEN) end
            return zo_strformat(GetString(SI_FURYSACCOUNTSYNC_UNDO_ONE_ADDON_THIS_ACCOUNT_CAN_UNDO), table.concat(names, ", "))
        end,
    }
    controls[#controls + 1] = {
        type = "editbox", name = GetString(SI_FURYSACCOUNTSYNC_UNDO_ONE_ADDON),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_TYPE_ONE_OF_THE_NAMES_LISTED),
        getFunc = function() return "" end,
        setFunc = function(text) if zo_strtrim(text) ~= "" then AS.UndoOne(text) end end,
    }
    controls[#controls + 1] = {
        type = "button", name = GetString(SI_FURYSACCOUNTSYNC_UNDO_ADDON_COPIES),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_PUTS_BACK_THE_ADDON_SETTINGS_AND),
        warning = GetString(SI_FURYSACCOUNTSYNC_ASKS_FIRST_THEN_RELOADS_THE_UI),
        disabled = function() return AS.UndoInfo() == nil end,
        func = function() AS.Undo() end,
    }
end

local function AddOtherAddons(controls, sv)
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_ADDONS_THAT_AREN_T_ON_THE_2),
        tip = GetString(SI_FURYSACCOUNTSYNC_COPY_AN_ADDON_THIS_ADDON_DOESN) }
    controls[#controls + 1] = {
        type = "description",
        text = function()
            local found = {}
            for _, name in ipairs(AS.UnlistedAddons()) do
                if not sv.extra[name] then found[#found + 1] = name end
            end
            local added = {}
            for name in pairs(sv.extra) do added[#added + 1] = name end
            table.sort(added)
            local text = GetString(SI_FURYSACCOUNTSYNC_ADDON_SETTINGS_COPIES_THE_ADDONS_THIS_ADDON)
            if not sv.main then
                text = text .. GetString(SI_FURYSACCOUNTSYNC_CHOOSE_A_MAIN_ACCOUNT_FIRST)
            elseif #found > 0 then
                text = text .. GetString(SI_FURYSACCOUNTSYNC_RUNNING_HERE_AND_NOT_ON_THE) .. table.concat(found, ", ") .. "|r"
            else
                text = text .. GetString(SI_FURYSACCOUNTSYNC_EVERY_RUNNING_ADDON_WITH_SETTINGS_FOR)
            end
            if #added > 0 then
                text = text .. GetString(SI_FURYSACCOUNTSYNC_ADDED_BY_YOU) .. table.concat(added, ", ") .. "|r"
            end
            return text
        end,
    }
    controls[#controls + 1] = {
        type = "editbox", name = GetString(SI_FURYSACCOUNTSYNC_ALSO_COPY_THIS_ADDON),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_TYPE_AN_ADDON_S_SAVED_DATA),
        getFunc = function() return "" end,
        setFunc = function(text)
            if zo_strtrim(text) == "" then return end
            local ok, why = AS.AddExtra(text)
            if ok then
                AS.Msg(string.format(GetString(SI_FURYSACCOUNTSYNC_SV_IS_NOW_COPIED_WITH_THE_OTHER_ADDON), zo_strtrim(text)))
            else
                AS.Msg(why)
            end
            AS.RefreshWindow()
        end,
    }
    controls[#controls + 1] = {
        type = "button", name = GetString(SI_FURYSACCOUNTSYNC_REMOVE_THE_ONES_I_ADDED),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_EMPTIES_YOUR_OWN_LIST_SO_ONLY),
        disabled = function() return next(sv.extra) == nil end,
        func = function() ZO_ClearTable(sv.extra); AS.Msg(GetString(
            SI_FURYSACCOUNTSYNC_YOUR_ADDED_ADDONS_ARE_REMOVED_FROM)); AS.RefreshWindow() end,
    }
end

local function AddBuilds(controls, sv)
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_CHARACTER_BUILDS),
        tip = GetString(SI_FURYSACCOUNTSYNC_SAVE_A_CHARACTER_S_SKILL_BARS),
        state = function() return AS.BuildsShown() end }
    controls[#controls + 1] = {
        type = "description",
        text = GetString(SI_FURYSACCOUNTSYNC_CHARACTER_BUILDS_ARE_MOVING_TO_FURY),
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_CHARACTER_BUILDS),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_ADDS_A_BUILDS_SECTION_TO_THE),
        disabled = function() return AS.BuildsMoved() end,
        getFunc = function() return sv.builds_on end,
        setFunc = function(v) sv.builds_on = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "description",
        text = GetString(SI_FURYSACCOUNTSYNC_WHAT_LOAD_BUILD_PUTS_ON_THE),
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_LOAD_SKILL_BARS),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_THE_FIVE_SKILLS_AND_THE_ULTIMATE),
        disabled = function() return not AS.BuildsShown() end,
        getFunc = function() return sv.buildParts.skills end,
        setFunc = function(v) sv.buildParts.skills = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_LOAD_CHAMPION_STARS),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_SLOTS_THE_SAVED_STARS_THE_CHARACTER),
        disabled = function() return not AS.BuildsShown() end,
        getFunc = function() return sv.buildParts.cp end,
        setFunc = function(v) sv.buildParts.cp = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_LOAD_QUICKSLOTS),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_SLOTS_THE_SAVED_POTIONS_FOOD_AND),
        disabled = function() return not AS.BuildsShown() end,
        getFunc = function() return sv.buildParts.quick end,
        setFunc = function(v) sv.buildParts.quick = v; AS.RefreshWindow() end,
    }
    controls[#controls + 1] = {
        type = "checkbox", name = GetString(SI_FURYSACCOUNTSYNC_LOAD_GEAR),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_PUTS_ON_THE_BUILD_S_ARMOR),
        disabled = function() return not AS.BuildsShown() end,
        getFunc = function() return sv.buildParts.gear end,
        setFunc = function(v) sv.buildParts.gear = v; AS.RefreshWindow() end,
    }
end

-- The report line and the Windows tools.
local function AddHelp(controls)
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_IF_SOMETHING_GOES_WRONG),
        tip = GetString(SI_FURYSACCOUNTSYNC_A_REPORT_LINE_TO_PASTE_INTO) }
    controls[#controls + 1] = {
        type = "button", name = GetString(SI_FURYSACCOUNTSYNC_MAKE_A_REPORT_LINE),
        tooltip = GetString(SI_FURYSACCOUNTSYNC_OPENS_THE_WINDOW_WITH_ONE_LINE),
        func = function() AS.ShowReportBox() end,
    }
    controls[#controls + 1] = { type = "header", name = GetString(SI_LIBFURY_W_WINDOWS_TOOLS),
        tip = GetString(SI_FURYSACCOUNTSYNC_COPY_ADDON_SETTINGS_WITH_THE_GAME) }
    controls[#controls + 1] = {
        type = "description",
        text = GetString(SI_FURYSACCOUNTSYNC_A_SEPARATE_WINDOWS_TOOL_COPIES_ADDON_SETTINGS),
    }
    controls[#controls + 1] = {
        type = "button", name = GetString(SI_LIBFURY_W_GET_THE_WINDOWS_TOOLS),
        tooltip = GetString(SI_LIBFURY_W_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB),
        func = function() RequestOpenUnsafeURL(AS.toolUrl) end,
    }
end

local function AddProfiles(controls)
    AddAll(controls, {
        { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_P_TITLE), tip = GetString(SI_FURYSACCOUNTSYNC_P_WHAT_IT_DOES),
            state = function() return AS.ProfileHere() ~= nil end },
        { type = "description", text = GetString(SI_FURYSACCOUNTSYNC_P_SYNC_WAITS) },
        { type = "button", name = GetString(SI_FURYSACCOUNTSYNC_P_OPEN), tooltip = GetString(SI_FURYSACCOUNTSYNC_P_WHAT_IT_DOES),
          func = function() AS.ShowTab("profiles") end },
    })
end

function AS.InitSettings()
    local LAM = LibAddonMenu2
    local sv = AS.SV()
    local names, values = ModeChoices()

    panel = LAM:RegisterAddonPanel("FurysAccountSync_Settings", {
        type = "panel",
        name = AS.title,
        displayName = "|c" .. AS.Theme.HEX.VIOLET .. AS.title .. "|r",
        author = "Furyous",
        version = AS.version,
        website = "https://www.esoui.com/downloads/info5106.html",
        slashCommand = "/fassettings",
        registerForRefresh = true,
    })

    local controls = {}
    AddIntro(controls)
    AddMainAccount(controls, sv)
    AddThisAccount(controls, sv, names, values)
    AddWhatToCopy(controls, sv)
    AddWhichAddons(controls, sv)
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSACCOUNTSYNC_EXTRAS), group = true }
    AddUndo(controls)
    AddOtherAddons(controls, sv)
    AddBuilds(controls, sv)
    AddProfiles(controls)
    AddHelp(controls)

    for _, o in ipairs(AS.Theme.ChatOptions()) do controls[#controls + 1] = o end   -- Chat messages
    for _, o in ipairs(AS.Theme.ThemeOptions()) do controls[#controls + 1] = o end   -- Theme (Fury's theme / ESO theme)
    controls = Boxes(controls)   -- each part in its own box
    AS.Theme.MoreOptions(controls)   -- the other Fury addons, at the very end (open)
    -- The settings window: the same boxes as short rows (LibFury). The big button that opens it comes first.
    window = AS.Theme.BoxDoor(controls, { panel = panel, title = AS.title, version = AS.version,
        start = function() AS.ShowWalkthrough() end })
    LAM:RegisterOptionControls("FurysAccountSync_Settings", controls)
    AS.Theme.StylePanel(panel)   -- glyph and Prose Antique title
end

function AS.OpenSettings()
    window:Show()
end
