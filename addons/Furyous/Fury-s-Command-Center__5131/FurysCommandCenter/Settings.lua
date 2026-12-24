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
    return {
        type = "checkbox", name = zo_strformat(GetString(SI_FURYSCOMMANDCENTER_TILE_NAME), tile.name),
        -- 2026.12.22.01 (Q222): the tile's hover text is worked out when you hover, not for every tile
        -- when the settings are set up at login (a tile's tip can count guild members or bids).
        tooltip = function()
            local tip = CC.TileTip(tile)
            return ((tip and tip ~= "") and (tip .. "\n") or "") .. (tile.essential and (GetString(SI_FURYSCOMMANDCENTER_ON_FROM_THE_START)) or GetString(SI_FURYSCOMMANDCENTER_STARTS_TURNED_OFF))
        end,
        getFunc = function() return CC.TileOn(tile) end,
        setFunc = function(on) CC.SetTileOn(tile, on) end,
        default = tile.essential == true,
    }
end

local function Options()
    local options = {
        { type = "description",
          text = GetString(SI_FURYSCOMMANDCENTER_ONE_PLACE_FOR_ALL_OF_FURY_S_ADDONS) },
        -- 1.0.32: the same two buttons, in the same order, as every Fury addon. Open the inbox
        -- moved into the Inbox box.
        { type = "button", name = GetString(SI_LIBFURY_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSCOMMANDCENTER_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() CC.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER), width = "half",
          tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_FURY),
          func = function() CC.OpenView("addons") end },

        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_THE_STRIP), fixed = true, state = function() return CC.saved.shown == true end,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE),
          controls = {
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHAT_IT_SHOWS), tooltip = GetString(SI_FURYSCOMMANDCENTER_THE_STRIP_ITSELF_AND_WHAT_SITS) },
            Option("shown", GetString(SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP), GetString(SI_FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY)),
            Option("launchers", GetString(SI_FURYSCOMMANDCENTER_A_BUTTON_FOR_ADDONS_WITH_NO), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_FURY_ADDON)),
            Option("grouped", GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS)),
            Option("stripWords", GetString(SI_FURYSCOMMANDCENTER_NAME_THE_TOP_ITEM_IN_WORDS), GetString(SI_FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON)),
            Option("quiet", GetString(SI_FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE)),
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHEN_IT_SHOWS), tooltip = GetString(SI_FURYSCOMMANDCENTER_WHEN_THE_STRIP_IS_ON_SCREEN) },
            Option("always", GetString(SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS)),
            Option("combat", GetString(SI_FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS)),
            { type = "header", name = GetString(SI_LIBFURY_W_LOOK), tooltip = GetString(SI_FURYSCOMMANDCENTER_HOW_THE_STRIP_LOOKS_AND_WHERE) },
            Option("across", GetString(SI_FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT)),
            Option("big", GetString(SI_FURYSCOMMANDCENTER_BIGGER_ICONS), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_S)),
            Option("locked", GetString(SI_FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN)),
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_RESET_PLACE), width = "half",
              tooltip = GetString(SI_FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE),
              func = CC.ResetStripPlace },
          } },

        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_DATES_AND_TIMES), fixed = true,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_HOW),
          controls = {
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_ONE_SETTING_FOR_ALL_OF_FURY) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_N24_HOUR_CLOCK),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON),
              getFunc = function() return CC.saved.clock24 == true end,
              setFunc = function(on) CC.saved.clock24 = on; CC.Rebuild() end,
              default = false },
          } },

        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_INBOX_2), fixed = true, state = function() return CC.saved.inboxOn == true end,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_2),
          controls = {
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_TILES_COUNT_WHAT_NEEDS_YOU_NOW_THE_INBOX_KEEPS) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_KEEP_MESSAGES_FROM_YOUR_FURY_ADDONS),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS_2),
              getFunc = function() return CC.saved.inboxOn == true end,
              setFunc = function(on) CC.saved.inboxOn = on; CC.Rebuild() end,
              default = false },
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_OPEN_THE_INBOX), width = "half",
              tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_INBOX_TAB_OF_THE),
              func = function() CC.OpenView("inbox") end },
          } },

        -- 1.0.30: Stealth mode (kept by LibFury, for every Fury addon)
        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE), fixed = true, state = function() return LibFury:IsStealth() == true end,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_3),
          controls = {
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_FOR_CLASSES_STREAMS_AND_SCREEN_SHARING) },
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHAT_IT_HIDES), tooltip = GetString(SI_FURYSCOMMANDCENTER_WHAT_READS_DIFFERENTLY_WHILE_STEALTH_MODE) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_HIDE_YOUR_PRIVATE_THINGS_RIGHT_NOW),
              getFunc = function() return LibFury:IsStealth() end,
              setFunc = function(on) LibFury:SetStealth(on) end,
              default = false },
            { type = "editbox", name = GetString(SI_FURYSCOMMANDCENTER_HIDDEN_ACCOUNTS_AND_CHARACTERS), isMultiline = true, isExtraWide = true,
              tooltip = GetString(SI_FURYSCOMMANDCENTER_ONE_PER_LINE_AN_ACCOUNT_OR),
              getFunc = function() return LibFury:GetHiddenText() end,
              setFunc = function(text) LibFury:SetHiddenText(text) end,
              default = "" },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_HIDE_GOLD_AMOUNTS),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS),
              getFunc = function() return not LibFury:ShowsGold() end,
              setFunc = function(on) LibFury:SetShowGold(not on) end,
              default = true },
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_HOW_YOU_SWITCH_IT), tooltip = GetString(SI_FURYSCOMMANDCENTER_WHERE_THE_SWITCH_IS_BESIDES_ITS) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_BUTTON_ON_THE_STRIP),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND),
              getFunc = function() return CC.saved.stealthButton == true end,
              setFunc = function(on) CC.saved.stealthButton = on; CC.Rebuild() end,
              default = false },
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHAT_IT_CAN_T_HIDE), tooltip = GetString(SI_FURYSCOMMANDCENTER_CHECK_THESE_YOURSELF_BEFORE_YOU_SHARE) },
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_THE_GAME_S_OWN_SCREENS_GUILD) },
          } },
    }

    for _, o in ipairs(T.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
    for _, o in ipairs(T.ThemeOptions()) do options[#options + 1] = o end   -- 2026.12.19.05: Theme

    -- 1.0.32: the tile boxes read as one group.
    options[#options + 1] = { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_TILES), group = true }
    for _, entry in ipairs(CC.AddonList()) do
        local controls = {}
        if entry.builtin then
            controls[#controls + 1] = { type = "description",
                text = GetString(SI_FURYSCOMMANDCENTER_USEFUL_WITH_NO_OTHER_ADDON_BAG_SPACE_IS_LEFT_OUT) }
        else
            controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_ITS_BUTTON_WHEN_NO_TILE_SHOWS),
                tooltip = zo_strformat(GetString(SI_FURYSCOMMANDCENTER_SHOWS_A_PLAIN_BUTTON_FOR_ADDON), entry.name),
                getFunc = function() return CC.saved.hiddenAddons[entry.name] ~= true end,
                setFunc = function(on) CC.SetLauncherOn(entry, on) end,
                default = true }
        end
        for _, tile in ipairs(CC.TileList(entry.name)) do controls[#controls + 1] = TileBox(tile) end
        local name = entry.builtin and (GetString(SI_FURYSCOMMANDCENTER_BUILT_IN_TILES_NO_OTHER_ADDON)) or entry.name
        options[#options + 1] = { type = "submenu", name = name, controls = controls,
            tooltip = entry.builtin and GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_BUTTONS_AND_TILES_OF_THE_COMMAND_CENTER)
                or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_BUTTONS_AND_TILES_OF), entry.name) }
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
-- 2026.12.21.05: 11 steps, one subject each. New: test tiles to try (the /fury demo code), every
-- installed addon's tiles, Hide until it changes, the strip's quick menu, Theme and Chat messages
-- for all Fury addons. The strip and each addon's essential tiles stay on at install (Albert's
-- exception to "nothing turns on by itself"); the texts now say exactly that.
------------------------------------------------------------------------------
local NOTE_FIRST = GetString(SI_FURYSCOMMANDCENTER_THIS_GUIDE_TAKES_ABOUT_TWO_MINUTES)
local NOTE_MIDDLE = GetString(SI_FURYSCOMMANDCENTER_HALFWAY_THERE_THE_STRIP_ALREADY_WORKS)
local NOTE_LAST = GetString(SI_FURYSCOMMANDCENTER_THAT_S_THE_WHOLE_TOUR_EVERYTHING)
local walk

-- built-in tiles tagged "(suggested)" in the guide. Only a word: they stay off until clicked.
local SUGGESTED = {
    ["FurysCommandCenter.bag"] = true,
    ["FurysCommandCenter.repair"] = true,
    ["FurysCommandCenter.mail"] = true,
}

local function Lines(list, more)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    for _, c in ipairs(more or {}) do controls[#controls + 1] = c end
    return controls
end

-- The "All my addons" list of a LibFury option group (Theme, Chat messages), under a name that
-- says what it is when it stands alone in a step.
local function SharedList(options, name)
    for _, o in ipairs(options) do
        if o.type == "dropdown" then
            local copy = {}
            for k, v in pairs(o) do copy[k] = v end
            copy.name = name
            return copy
        end
    end
end

-- The /fury demo tiles are made up: they are not the player's own.
local function IsTest(addonName)
    return addonName == GetString(SI_FURYSCOMMANDCENTER_TEST_TILES)
end

local function TilesOn()
    local n = 0
    for _, tile in ipairs(CC.TileList()) do
        if not IsTest(tile.addon) and CC.TileOn(tile) then n = n + 1 end
    end
    return n
end

local function StepWelcome()
    return { title = GetString(SI_FURYSCOMMANDCENTER_WELCOME_TO_FURY_S_COMMAND_CENTER_2), note = NOTE_FIRST,
        intro = GetString(SI_FURYSCOMMANDCENTER_THE_COMMAND_CENTER_IS_THE_HOME),
        controls = Lines({
            GetString(SI_FURYSCOMMANDCENTER_HERE_IS_THE_WHOLE_IDEA),
            GetString(SI_FURYSCOMMANDCENTER_N1_THE_STRIP_SHOWS_A_SMALL),
            GetString(SI_FURYSCOMMANDCENTER_N2_CLICK_AN_ICON_AND_THE),
            GetString(SI_FURYSCOMMANDCENTER_N3_TYPE_FURY_TO_OPEN_THE),
            GetString(SI_FURYSCOMMANDCENTER_G_WELCOME_ON),
        }) }
end

local function StepTry()
    return { title = GetString(SI_FURYSCOMMANDCENTER_G_TRY_TITLE),
        intro = GetString(SI_FURYSCOMMANDCENTER_EACH_ICON_ON_THE_STRIP_IS),
        controls = Lines({
            GetString(SI_FURYSCOMMANDCENTER_G_TRY_1),
        }, {
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_G_SHOW_TEST_TILES), tooltip = GetString(SI_FURYSCOMMANDCENTER_G_SHOW_TEST_TILES_TIP),
              func = function() CC.Demo() end },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_TRY_2) },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_TRY_3) },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_TRY_4) },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_TRY_5) },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_A_TILE_WITH_NOTHING_TO_DO) },
        }) }
end

local function StepWhen()
    return { title = GetString(SI_FURYSCOMMANDCENTER_G_WHEN_TITLE),
        intro = GetString(SI_FURYSCOMMANDCENTER_G_WHEN_INTRO),
        controls = {
            Option("shown", GetString(SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP), GetString(SI_FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY)),
            Option("always", GetString(SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS)),
            Option("combat", GetString(SI_FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS)),
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_WHEN_TIP) },
        } }
end

local function StepPlace()
    return { title = GetString(SI_FURYSCOMMANDCENTER_G_PLACE_TITLE),
        intro = GetString(SI_FURYSCOMMANDCENTER_PUT_THE_STRIP_WHERE_YOU_LIKE),
        controls = {
            Option("across", GetString(SI_FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT)),
            Option("big", GetString(SI_FURYSCOMMANDCENTER_BIGGER_ICONS), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_S)),
            Option("locked", GetString(SI_FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN)),
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_RESET_PLACE), tooltip = GetString(SI_FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE),
              func = CC.ResetStripPlace },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_PLACE_MENU) },
        } }
end

-- Every installed Fury addon's tiles under its name (the same boxes as in settings > Tiles), the
-- built-in ones last.
local function StepPick()
    local controls, builtin = {}, nil
    for _, entry in ipairs(CC.AddonList()) do
        if entry.builtin then
            builtin = entry
        elseif not IsTest(entry.name) then
            local list = CC.TileList(entry.name)
            if #list > 0 then
                controls[#controls + 1] = { type = "header", name = entry.name, sub = true }
                for _, tile in ipairs(list) do controls[#controls + 1] = TileBox(tile) end
            end
        end
    end
    if builtin then
        controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_G_PICK_BUILTIN), sub = true }
        for _, tile in ipairs(CC.TileList(builtin.name)) do
            local box = TileBox(tile)
            box.suggested = SUGGESTED[tile.id]
            controls[#controls + 1] = box
        end
    end
    controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_PICK_MORE) }
    return { title = GetString(SI_FURYSCOMMANDCENTER_G_PICK_TITLE),
        intro = GetString(SI_FURYSCOMMANDCENTER_G_PICK_INTRO),
        controls = controls }
end

local function StepLess()
    return { title = GetString(SI_FURYSCOMMANDCENTER_G_LESS_TITLE), note = NOTE_MIDDLE,
        intro = GetString(SI_FURYSCOMMANDCENTER_G_LESS_INTRO),
        controls = {
            Option("quiet", GetString(SI_FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE)),
            Option("grouped", GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS_2)),
            Option("stripWords", GetString(SI_FURYSCOMMANDCENTER_NAME_THE_TOP_ITEM_IN_WORDS), GetString(SI_FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON_2)),
            Option("launchers", GetString(SI_FURYSCOMMANDCENTER_A_BUTTON_FOR_ADDONS_WITH_NO), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_FURY_ADDON)),
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_LESS_HIDE) },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_LESS_BACK) },
        } }
end

local function StepWindow()
    return { title = GetString(SI_FURYSCOMMANDCENTER_THE_BIG_WINDOW),
        intro = GetString(SI_FURYSCOMMANDCENTER_TYPE_FURY_TO_OPEN_IT_OR),
        controls = Lines({
            GetString(SI_FURYSCOMMANDCENTER_G_BRIDGE_LINE),
            GetString(SI_FURYSCOMMANDCENTER_G_COMING_LINE),
            GetString(SI_FURYSCOMMANDCENTER_ADDONS_A_CARD_FOR_EACH_FURY),
            GetString(SI_FURYSCOMMANDCENTER_INBOX_THINGS_THAT_HAPPENED_WHILE_YOU),
            GetString(SI_FURYSCOMMANDCENTER_TRY_IT_CLICK_THE_BUTTON_THE),
        }, {
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_ALSO),
              func = function() CC.OpenView("bridge") end },
        }) }
end

local function StepInbox()
    return { title = GetString(SI_FURYSCOMMANDCENTER_THE_INBOX_OPTIONAL),
        intro = GetString(SI_FURYSCOMMANDCENTER_TILES_COUNT_WHAT_NEEDS_YOU_RIGHT),
        controls = {
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_KEEP_MESSAGES_FROM_YOUR_FURY_ADDONS),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS_2),
              getFunc = function() return CC.saved.inboxOn == true end,
              setFunc = function(on) CC.saved.inboxOn = on; CC.Rebuild() end },
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_OPEN_THE_INBOX), tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_INBOX_TAB_OF_THE_2),
              func = function() CC.OpenView("inbox") end },
        } }
end

-- The names box is not in this step: the guide's text boxes hold one line, the list needs many.
local function StepStealth()
    return { title = GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE_OPTIONAL),
        intro = GetString(SI_FURYSCOMMANDCENTER_SHARING_YOUR_SCREEN_TEACHING_A_CLASS),
        controls = {
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_TYPE_THE_NAMES_TO_HIDE_IN) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_HIDE_GOLD_AMOUNTS),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS_2),
              getFunc = function() return not LibFury:ShowsGold() end,
              setFunc = function(on) LibFury:SetShowGold(not on) end },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_BUTTON_ON_THE_STRIP),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND_2),
              getFunc = function() return CC.saved.stealthButton == true end,
              setFunc = function(on) CC.saved.stealthButton = on; CC.Rebuild() end },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_HIDE_YOUR_PRIVATE_THINGS_RIGHT_NOW),
              getFunc = function() return LibFury:IsStealth() end,
              setFunc = function(on) LibFury:SetStealth(on) end },
        } }
end

-- The clock (kept here), Theme and Chat messages (kept by LibFury) are one setting for every
-- Fury addon.
local function StepShared()
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_N24_HOUR_CLOCK),
          tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON_2),
          getFunc = function() return CC.saved.clock24 == true end,
          setFunc = function(on) CC.saved.clock24 = on; CC.Rebuild() end },
    }
    local theme = SharedList(T.ThemeOptions(), GetString(SI_FURYSCOMMANDCENTER_G_ALL_THEME))
    if theme then
        controls[#controls + 1] = theme
        controls[#controls + 1] = { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_ALL_THEME_NOTE) }
    end
    local chat = SharedList(T.ChatOptions(), GetString(SI_FURYSCOMMANDCENTER_G_ALL_CHAT))
    if chat then controls[#controls + 1] = chat end
    return { title = GetString(SI_FURYSCOMMANDCENTER_G_ALL_TITLE),
        intro = GetString(SI_FURYSCOMMANDCENTER_G_ALL_INTRO),
        controls = controls }
end

local function StepDone()
    local function OnOff(on)
        return on and GetString(SI_FURYSCOMMANDCENTER_ON) or GetString(SI_FURYSCOMMANDCENTER_OFF)
    end
    return { title = GetString(SI_LIBFURY_W_YOURE_ALL_SET), note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                return string.format(GetString(SI_FURYSCOMMANDCENTER_G_DONE_SUMMARY),
                    OnOff(CC.saved.shown == true), TilesOn(), OnOff(CC.saved.inboxOn == true), OnOff(LibFury:IsStealth()))
              end },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_NEXT_PLAY_AS_USUAL_WHEN_A) },
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER), width = "half",
              tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_WHAT),
              func = function() walk:Hide() CC.OpenView() end },
            { type = "button", name = GetString(SI_LIBFURY_W_OPEN_SETTINGS), width = "half",
              tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_COMMAND_CENTER_SETTINGS_WHERE_THE),
              func = function() walk:Hide() CC.OpenSettings() end },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_G_DONE_KEYS) },
            { type = "description", text = GetString(SI_FURYSCOMMANDCENTER_WANT_THIS_GUIDE_AGAIN_LATER_CLICK) },
        } }
end

function CC.ShowWalkthrough()
    CC.saved.walkthroughPending = nil
    if not walk then
        walk = T.SettingsWindow(nil, {
            title = GetString(SI_FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER_START_HERE), version = CC.version,
            steps = { StepWelcome(), StepTry(), StepWhen(), StepPlace(), StepPick(), StepLess(),
                      StepWindow(), StepInbox(), StepStealth(), StepShared(), StepDone() },
        })
    end
    walk:Show(1)
end
