-- Fury's Command Center - settings page (Settings > Addons > Fury's Command Center), 1.0.9.
-- The only place for the Command Center's settings since 1.0.10 (the window's own Settings tab is
-- gone), where you find every other addon's. Each part sits in its own box that opens and closes.
-- Needs LibAddonMenu-2.0 (required since 1.0.10).

local CC = FurysCommandCenter
local T = CC.Theme

local PANEL = "FurysCommandCenter_Settings"
local panel

-- One check box bound to a strip option.
local function Option(field, name, tooltip)
    return {
        type = "checkbox", name = name, tooltip = tooltip,
        getFunc = function() return CC.saved[field] == true end,
        setFunc = function(on)
            if field == "shown" then
                CC.SetStripShown(on)
            else
                CC.saved[field] = on
                CC.Rebuild()
            end
        end,
        default = CC.DEFAULTS[field],
    }
end

local function TileBox(tile)
    local tip = CC.TileTip(tile)
    return {
        type = "checkbox", name = GetString(FURYSCOMMANDCENTER_TILE) .. tile.name,
        tooltip = ((tip and tip ~= "") and (tip .. "\n") or "") .. (tile.essential and (GetString(FURYSCOMMANDCENTER_ON_FROM_THE_START)) or GetString(FURYSCOMMANDCENTER_STARTS_TURNED_OFF)),
        getFunc = function() return CC.TileOn(tile) end,
        setFunc = function(on) CC.SetTileOn(tile, on) end,
        default = tile.essential == true,
    }
end

local function Options()
    local options = {
        { type = "description",
          text = GetString(FURYSCOMMANDCENTER_ONE_PLACE_FOR_ALL_OF_FURY) ..
                 GetString(FURYSCOMMANDCENTER_WITH_A_CARD_PER_ADDON_THE) ..
                 GetString(FURYSCOMMANDCENTER_THE_INBOX_START_TURNED_OFF_NEW) },
        -- 1.0.32: the same two buttons, in the same order, as every Fury addon. Open the inbox
        -- moved into the Inbox box.
        { type = "button", name = GetString(FURYSCOMMANDCENTER_START_HERE), width = "half",
          tooltip = GetString(FURYSCOMMANDCENTER_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() CC.ShowWalkthrough() end },
        { type = "button", name = GetString(FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER), width = "half",
          tooltip = GetString(FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_FURY),
          func = function() CC.OpenView("addons") end },

        { type = "submenu", name = GetString(FURYSCOMMANDCENTER_THE_STRIP), fixed = true, state = function() return CC.saved.shown == true end,
          tooltip = GetString(FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE),
          controls = {
            { type = "header", name = GetString(FURYSCOMMANDCENTER_WHAT_IT_SHOWS), tooltip = GetString(FURYSCOMMANDCENTER_THE_STRIP_ITSELF_AND_WHAT_SITS) },
            Option("shown", GetString(FURYSCOMMANDCENTER_SHOW_THE_STRIP), GetString(FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY)),
            Option("launchers", GetString(FURYSCOMMANDCENTER_A_BUTTON_FOR_ADDONS_WITH_NO), GetString(FURYSCOMMANDCENTER_A_FURY_ADDON_WITH_A_TILE)),
            Option("grouped", GetString(FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS)),
            Option("stripWords", GetString(FURYSCOMMANDCENTER_NAME_THE_TOP_ITEM_IN_WORDS), GetString(FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON)),
            Option("quiet", GetString(FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE)),
            { type = "header", name = GetString(FURYSCOMMANDCENTER_WHEN_IT_SHOWS), tooltip = GetString(FURYSCOMMANDCENTER_WHEN_THE_STRIP_IS_ON_SCREEN) },
            Option("always", GetString(FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS)),
            Option("combat", GetString(FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS)),
            { type = "header", name = GetString(FURYSCOMMANDCENTER_LOOK), tooltip = GetString(FURYSCOMMANDCENTER_HOW_THE_STRIP_LOOKS_AND_WHERE) },
            Option("across", GetString(FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT)),
            Option("big", GetString(FURYSCOMMANDCENTER_BIGGER_ICONS), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_S)),
            Option("locked", GetString(FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN)),
            { type = "button", name = GetString(FURYSCOMMANDCENTER_RESET_PLACE), width = "half",
              tooltip = GetString(FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE),
              func = CC.ResetStripPlace },
          } },

        { type = "submenu", name = GetString(FURYSCOMMANDCENTER_DATES_AND_TIMES), fixed = true,
          tooltip = GetString(FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_HOW),
          controls = {
            { type = "description",
              text = GetString(FURYSCOMMANDCENTER_ONE_SETTING_FOR_ALL_OF_FURY) },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_N24_HOUR_CLOCK),
              tooltip = GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON),
              getFunc = function() return CC.saved.clock24 == true end,
              setFunc = function(on) CC.saved.clock24 = on; CC.Rebuild() end,
              default = false },
          } },

        { type = "submenu", name = GetString(FURYSCOMMANDCENTER_INBOX_2), fixed = true, state = function() return CC.saved.inboxOn == true end,
          tooltip = GetString(FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_2),
          controls = {
            { type = "description",
              text = GetString(FURYSCOMMANDCENTER_TILES_COUNT_WHAT_NEEDS_YOU_NOW) ..
                     GetString(FURYSCOMMANDCENTER_A_WATCHED_PLAYER_JOINING_RESEARCH_DONE) ..
                     GetString(FURYSCOMMANDCENTER_KEPT_FOR_14_DAYS_AT_MOST) },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_KEEP_MESSAGES_FROM_YOUR_FURY_ADDONS),
              tooltip = GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS),
              getFunc = function() return CC.saved.inboxOn == true end,
              setFunc = function(on) CC.saved.inboxOn = on; CC.Rebuild() end,
              default = false },
            { type = "button", name = GetString(FURYSCOMMANDCENTER_OPEN_THE_INBOX), width = "half",
              tooltip = GetString(FURYSCOMMANDCENTER_OPENS_THE_INBOX_TAB_OF_THE),
              func = function() CC.OpenView("inbox") end },
          } },

        -- 1.0.30: Stealth mode (kept by LibFury, for every Fury addon)
        { type = "submenu", name = GetString(FURYSCOMMANDCENTER_STEALTH_MODE), fixed = true, state = function() return LibFury:IsStealth() == true end,
          tooltip = GetString(FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_3),
          controls = {
            { type = "description",
              text = GetString(FURYSCOMMANDCENTER_FOR_CLASSES_STREAMS_AND_SCREEN_SHARING) },
            { type = "header", name = GetString(FURYSCOMMANDCENTER_WHAT_IT_HIDES), tooltip = GetString(FURYSCOMMANDCENTER_WHAT_READS_DIFFERENTLY_WHILE_STEALTH_MODE) },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_STEALTH_MODE),
              tooltip = GetString(FURYSCOMMANDCENTER_HIDE_EVERYTHING_BELOW_RIGHT_NOW_ITS),
              getFunc = function() return LibFury:IsStealth() end,
              setFunc = function(on) LibFury:SetStealth(on) end,
              default = false },
            { type = "editbox", name = GetString(FURYSCOMMANDCENTER_HIDDEN_ACCOUNTS_AND_CHARACTERS), isMultiline = true, isExtraWide = true,
              tooltip = GetString(FURYSCOMMANDCENTER_ONE_PER_LINE_AN_ACCOUNT_OR),
              getFunc = function() return LibFury:GetHiddenText() end,
              setFunc = function(text) LibFury:SetHiddenText(text) end,
              default = "" },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_HIDE_GOLD_AMOUNTS),
              tooltip = GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS),
              getFunc = function() return not LibFury:ShowsGold() end,
              setFunc = function(on) LibFury:SetShowGold(not on) end,
              default = true },
            { type = "header", name = GetString(FURYSCOMMANDCENTER_HOW_YOU_SWITCH_IT), tooltip = GetString(FURYSCOMMANDCENTER_WHERE_THE_SWITCH_IS_BESIDES_ITS) },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_STEALTH_BUTTON_ON_THE_STRIP),
              tooltip = GetString(FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND),
              getFunc = function() return CC.saved.stealthButton == true end,
              setFunc = function(on) CC.saved.stealthButton = on; CC.Rebuild() end,
              default = false },
            { type = "header", name = GetString(FURYSCOMMANDCENTER_WHAT_IT_CAN_T_HIDE), tooltip = GetString(FURYSCOMMANDCENTER_CHECK_THESE_YOURSELF_BEFORE_YOU_SHARE) },
            { type = "description",
              text = GetString(FURYSCOMMANDCENTER_THE_GAME_S_OWN_SCREENS_GUILD) },
          } },
    }

    for _, o in ipairs(T.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
    for _, o in ipairs(T.ThemeOptions()) do options[#options + 1] = o end   -- 2026.12.19.05: Theme

    -- 1.0.32: the tile boxes read as one group.
    options[#options + 1] = { type = "header", name = GetString(FURYSCOMMANDCENTER_TILES), group = true }
    for _, entry in ipairs(CC.AddonList()) do
        local controls = {}
        if entry.builtin then
            controls[#controls + 1] = { type = "description",
                text = GetString(FURYSCOMMANDCENTER_USEFUL_WITH_NO_OTHER_ADDON_EACH) ..
                       GetString(FURYSCOMMANDCENTER_BAG_SPACE_IS_LEFT_OUT_WHILE) }
        else
            controls[#controls + 1] = { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_ITS_BUTTON_WHEN_NO_TILE_SHOWS),
                tooltip = GetString(FURYSCOMMANDCENTER_SHOWS_A_PLAIN_BUTTON_FOR) .. entry.name .. GetString(FURYSCOMMANDCENTER_ON_THE_STRIP_WHILE_NONE_OF),
                getFunc = function() return CC.saved.hiddenAddons[entry.name] ~= true end,
                setFunc = function(on) CC.SetLauncherOn(entry, on) end,
                default = true }
        end
        for _, tile in ipairs(CC.TileList(entry.name)) do controls[#controls + 1] = TileBox(tile) end
        local name = entry.builtin and (GetString(FURYSCOMMANDCENTER_BUILT_IN_TILES_NO_OTHER_ADDON)) or entry.name
        options[#options + 1] = { type = "submenu", name = name, controls = controls,
            tooltip = GetString(FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_4) .. (entry.builtin and (GetString(FURYSCOMMANDCENTER_THE_COMMAND_CENTER_ITSELF)) or entry.name) .. "." }
    end

    -- 1.0.12: the addons' boxes are sorted A to Z. The Command Center's own three boxes stay on
    -- top, in their order.
    options = T.Boxes(options)
    T.MoreOptions(options)
    return options
end

-- Built once every addon has loaded (at the first PLAYER_ACTIVATED), so every Fury addon and its
-- tiles are in the list.
function CC.InitSettings()
    if panel then return end
    local LAM = LibAddonMenu2
    panel = LAM:RegisterAddonPanel(PANEL, {
        type = "panel",
        name = CC.title,
        displayName = "|c" .. T.HEX.VIOLET .. CC.title .. "|r",
        author = "Furyous",
        version = CC.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    LAM:RegisterOptionControls(PANEL, Options())
    T.StylePanel(panel)   -- 1.0.12: glyph and Prose Antique title
    -- the strip's menu (lock, column...) may have changed something since: show it as it is now
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    end)
end

-- Opens Settings > Addons > Fury's Command Center.
function CC.OpenSettings()
    CC.HideView()
    LibAddonMenu2:OpenToPanel(panel)
end

------------------------------------------------------------------------------
-- Start here (1.0.31): a first-time walkthrough with the real switches in it (LibFury, LIB 35).
-- It opens with the window the first time on a new install; the Start here button on the window,
-- the settings page and /fury start bring it back. Built when first shown, so every Fury addon
-- and its tiles are known.
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered; the real
-- switches and buttons stay in the steps so you try things while you read.
------------------------------------------------------------------------------
local NOTE_FIRST = GetString(FURYSCOMMANDCENTER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES)
local NOTE_MIDDLE = GetString(FURYSCOMMANDCENTER_HALFWAY_THERE_THE_STRIP_ALREADY_WORKS)
local NOTE_LAST = GetString(FURYSCOMMANDCENTER_THAT_S_THE_WHOLE_TOUR_EVERYTHING)
local walk

local function Lines(list, more)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    for _, c in ipairs(more or {}) do controls[#controls + 1] = c end
    return controls
end

local function StepWelcome()
    return { title = GetString(FURYSCOMMANDCENTER_WELCOME_TO_FURY_S_COMMAND_CENTER_2), note = NOTE_FIRST,
        intro = GetString(FURYSCOMMANDCENTER_THE_COMMAND_CENTER_IS_THE_HOME),
        controls = Lines({
            GetString(FURYSCOMMANDCENTER_HERE_IS_THE_WHOLE_IDEA),
            GetString(FURYSCOMMANDCENTER_N1_THE_STRIP_SHOWS_A_SMALL),
            GetString(FURYSCOMMANDCENTER_N2_CLICK_AN_ICON_AND_THE),
            GetString(FURYSCOMMANDCENTER_N3_TYPE_FURY_TO_OPEN_THE),
            GetString(FURYSCOMMANDCENTER_THE_STRIP_AND_ITS_MOST_USEFUL),
        }) }
end

local function StepStrip()
    return { title = GetString(FURYSCOMMANDCENTER_THE_STRIP),
        intro = GetString(FURYSCOMMANDCENTER_THE_STRIP_IS_THE_SMALL_BAR),
        controls = {
            Option("shown", GetString(FURYSCOMMANDCENTER_SHOW_THE_STRIP), GetString(FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY)),
            Option("always", GetString(FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS)),
            Option("combat", GetString(FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS)),
            { type = "description", text = GetString(FURYSCOMMANDCENTER_TIP_WHILE_YOU_RUN_AROUND_YOUR) },
        } }
end

local function StepTiles()
    return { title = GetString(FURYSCOMMANDCENTER_HOW_TO_USE_THE_STRIP),
        intro = GetString(FURYSCOMMANDCENTER_EACH_ICON_ON_THE_STRIP_IS),
        controls = Lines({
            GetString(FURYSCOMMANDCENTER_N1_REST_YOUR_MOUSE_ON_A),
            GetString(FURYSCOMMANDCENTER_N2_LEFT_CLICK_A_TILE_ITS),
            GetString(FURYSCOMMANDCENTER_N3_RIGHT_CLICK_A_TILE_THAT),
            GetString(FURYSCOMMANDCENTER_N4_SHIFT_CLICK_A_TILE_FOR),
            GetString(FURYSCOMMANDCENTER_A_TILE_WITH_NOTHING_TO_DO),
        }, {
            Option("quiet", GetString(FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE)),
            Option("grouped", GetString(FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS_2)),
            Option("stripWords", GetString(FURYSCOMMANDCENTER_NAME_THE_TOP_ITEM_IN_WORDS), GetString(FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON_2)),
            Option("launchers", GetString(FURYSCOMMANDCENTER_A_BUTTON_FOR_ADDONS_WITH_NO), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_A_FURY_ADDON)),
        }) }
end

local function StepLook()
    return { title = GetString(FURYSCOMMANDCENTER_MAKE_IT_LOOK_RIGHT),
        intro = GetString(FURYSCOMMANDCENTER_PUT_THE_STRIP_WHERE_YOU_LIKE),
        controls = {
            Option("across", GetString(FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT)),
            Option("big", GetString(FURYSCOMMANDCENTER_BIGGER_ICONS), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_S)),
            Option("locked", GetString(FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE), GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN)),
            { type = "button", name = GetString(FURYSCOMMANDCENTER_RESET_PLACE), tooltip = GetString(FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE),
              func = CC.ResetStripPlace },
        } }
end

local function StepBuiltin()
    local controls = {}
    for _, entry in ipairs(CC.AddonList()) do
        if entry.builtin then
            for _, tile in ipairs(CC.TileList(entry.name)) do controls[#controls + 1] = TileBox(tile) end
        end
    end
    controls[#controls + 1] = { type = "description", text = GetString(FURYSCOMMANDCENTER_EVERY_FURY_ADDON_YOU_HAVE_ADDS) }
    return { title = GetString(FURYSCOMMANDCENTER_TILES_THAT_NEED_NO_OTHER_ADDON), note = NOTE_MIDDLE,
        intro = GetString(FURYSCOMMANDCENTER_THE_COMMAND_CENTER_HAS_A_FEW),
        controls = controls }
end

local function StepWindow()
    return { title = GetString(FURYSCOMMANDCENTER_THE_BIG_WINDOW),
        intro = GetString(FURYSCOMMANDCENTER_TYPE_FURY_TO_OPEN_IT_OR),
        controls = Lines({
            GetString(FURYSCOMMANDCENTER_BRIDGE_EVERYTHING_THAT_NEEDS_YOU_FROM),
            GetString(FURYSCOMMANDCENTER_ADDONS_A_CARD_FOR_EACH_FURY),
            GetString(FURYSCOMMANDCENTER_INBOX_THINGS_THAT_HAPPENED_WHILE_YOU),
            GetString(FURYSCOMMANDCENTER_TRY_IT_CLICK_THE_BUTTON_THE),
        }, {
            { type = "button", name = GetString(FURYSCOMMANDCENTER_OPEN_THE_WINDOW), tooltip = GetString(FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_ALSO),
              func = function() CC.OpenView("bridge") end },
        }) }
end

local function StepInbox()
    return { title = GetString(FURYSCOMMANDCENTER_THE_INBOX_OPTIONAL),
        intro = GetString(FURYSCOMMANDCENTER_TILES_COUNT_WHAT_NEEDS_YOU_RIGHT),
        controls = {
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_KEEP_MESSAGES_FROM_YOUR_FURY_ADDONS),
              tooltip = GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS_2),
              getFunc = function() return CC.saved.inboxOn == true end,
              setFunc = function(on) CC.saved.inboxOn = on; CC.Rebuild() end },
            { type = "button", name = GetString(FURYSCOMMANDCENTER_OPEN_THE_INBOX), tooltip = GetString(FURYSCOMMANDCENTER_OPENS_THE_INBOX_TAB_OF_THE_2),
              func = function() CC.OpenView("inbox") end },
        } }
end

local function StepStealth()
    return { title = GetString(FURYSCOMMANDCENTER_STEALTH_MODE_OPTIONAL),
        intro = GetString(FURYSCOMMANDCENTER_SHARING_YOUR_SCREEN_TEACHING_A_CLASS),
        controls = {
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_STEALTH_MODE),
              tooltip = GetString(FURYSCOMMANDCENTER_HIDE_YOUR_PRIVATE_THINGS_RIGHT_NOW),
              getFunc = function() return LibFury:IsStealth() end,
              setFunc = function(on) LibFury:SetStealth(on) end },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_HIDE_GOLD_AMOUNTS),
              tooltip = GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS_2),
              getFunc = function() return not LibFury:ShowsGold() end,
              setFunc = function(on) LibFury:SetShowGold(not on) end },
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_STEALTH_BUTTON_ON_THE_STRIP),
              tooltip = GetString(FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND_2),
              getFunc = function() return CC.saved.stealthButton == true end,
              setFunc = function(on) CC.saved.stealthButton = on; CC.Rebuild() end },
            { type = "description", text = GetString(FURYSCOMMANDCENTER_TYPE_THE_NAMES_TO_HIDE_IN) },
        } }
end

local function StepClock()
    return { title = GetString(FURYSCOMMANDCENTER_ONE_MORE_THE_CLOCK),
        intro = GetString(FURYSCOMMANDCENTER_HOW_SHOULD_FURY_S_ADDONS_WRITE),
        controls = {
            { type = "checkbox", name = GetString(FURYSCOMMANDCENTER_N24_HOUR_CLOCK),
              tooltip = GetString(FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON_2),
              getFunc = function() return CC.saved.clock24 == true end,
              setFunc = function(on) CC.saved.clock24 = on; CC.Rebuild() end },
        } }
end

local function StepDone()
    return { title = GetString(FURYSCOMMANDCENTER_YOU_RE_ALL_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                return string.format(GetString(FURYSCOMMANDCENTER_THE_STRIP_IS_THE_INBOX_IS),
                    CC.saved.shown == true and (GetString(FURYSCOMMANDCENTER_ON)) or GetString(FURYSCOMMANDCENTER_OFF), CC.saved.inboxOn == true and (GetString(FURYSCOMMANDCENTER_ON)) or GetString(FURYSCOMMANDCENTER_OFF), LibFury:IsStealth() and (GetString(FURYSCOMMANDCENTER_ON)) or GetString(FURYSCOMMANDCENTER_OFF))
              end },
            { type = "description", text = GetString(FURYSCOMMANDCENTER_NEXT_PLAY_AS_USUAL_WHEN_A) },
            { type = "button", name = GetString(FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER), width = "half",
              tooltip = GetString(FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_WHAT),
              func = function() walk:Hide() CC.OpenView() end },
            { type = "button", name = GetString(FURYSCOMMANDCENTER_OPEN_SETTINGS), width = "half",
              tooltip = GetString(FURYSCOMMANDCENTER_OPENS_COMMAND_CENTER_SETTINGS_WHERE_THE),
              func = function() walk:Hide() CC.OpenSettings() end },
            { type = "description", text = GetString(FURYSCOMMANDCENTER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) },
        } }
end

function CC.ShowWalkthrough()
    CC.saved.walkthroughPending = nil
    if not walk then
        walk = T.SettingsWindow(nil, {
            title = GetString(FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER_START_HERE), version = CC.version,
            steps = { StepWelcome(), StepStrip(), StepTiles(), StepLook(), StepBuiltin(), StepWindow(),
                      StepInbox(), StepStealth(), StepClock(), StepDone() },
        })
    end
    walk:Show(1)
end
