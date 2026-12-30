-- Fury's Command Center - settings page (Settings > Addons > Fury's Command Center), 1.0.9.
-- The only place for the Command Center's settings since 1.0.10 (the window's own Settings tab is
-- gone), where you find every other addon's. Each part sits in its own box that opens and closes.
-- Needs LibAddonMenu-2.0 (required since 1.0.10).

local CC = FurysCommandCenter
local T = CC.Theme

local PANEL = "FurysCommandCenter_Settings"
local panel
local window   -- the settings window (LibFury, T.BoxDoor)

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
        -- The tile's hover text is worked out when you hover, not for every tile when the settings are
        -- set up at login (a tile's tip can count guild members or bids).
        tooltip = function()
            local tip = CC.TileTip(tile)
            return ((tip and tip ~= "") and (tip .. "\n") or "")
                .. (tile.essential and (GetString(SI_FURYSCOMMANDCENTER_ON_FROM_THE_START))
                    or GetString(SI_FURYSCOMMANDCENTER_STARTS_TURNED_OFF))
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
        -- The same two buttons, in the same order, as every Fury addon. Open the inbox moved into the
        -- Inbox box.
        { type = "button", name = GetString(SI_LIBFURY_START_HERE), width = "half",
          tooltip = GetString(SI_FURYSCOMMANDCENTER_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() CC.ShowWalkthrough() end },
        { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER), width = "half",
          tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_FURY),
          func = function() CC.OpenView("addons") end },

        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_THE_STRIP), fixed = true, furyRows = true,
            state = function() return CC.saved.shown == true end,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE),
          controls = {
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHAT_IT_SHOWS),
                tooltip = GetString(SI_FURYSCOMMANDCENTER_THE_STRIP_ITSELF_AND_WHAT_SITS) },
            Option("shown", GetString(SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP), GetString(SI_FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY)),
            Option("launchers", GetString(SI_FURYSCOMMANDCENTER_A_BUTTON_FOR_ADDONS_WITH_NO),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_FURY_ADDON)),
            Option("grouped", GetString(SI_FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS)),
            Option("stripWords", GetString(SI_FURYSCOMMANDCENTER_NAME_THE_TOP_ITEM_IN_WORDS),
                GetString(SI_FURYSCOMMANDCENTER_WITH_ONE_ICON_PER_ADDON_ON)),
            Option("quiet", GetString(SI_FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE)),
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHEN_IT_SHOWS),
                tooltip = GetString(SI_FURYSCOMMANDCENTER_WHEN_THE_STRIP_IS_ON_SCREEN) },
            Option("always", GetString(SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS)),
            Option("combat", GetString(SI_FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS)),
            { type = "header", name = GetString(SI_LIBFURY_W_LOOK),
                tooltip = GetString(SI_FURYSCOMMANDCENTER_HOW_THE_STRIP_LOOKS_AND_WHERE) },
            Option("across", GetString(SI_FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT)),
            Option("big", GetString(SI_FURYSCOMMANDCENTER_BIGGER_ICONS), GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_S)),
            Option("locked", GetString(SI_FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE),
                GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN)),
            { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_RESET_PLACE), width = "half",
              tooltip = GetString(SI_FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE),
              func = CC.ResetStripPlace },
          } },

        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_DATES_AND_TIMES), fixed = true,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_HOW),
          controls = {
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_ONE_SETTING_FOR_ALL_OF_FURY) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_N24_HOUR_CLOCK), furyOn = true,
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_EVERY_FURY_ADDON),
              getFunc = function() return CC.saved.clock24 == true end,
              setFunc = function(on) CC.saved.clock24 = on; CC.Rebuild() end,
              default = false },
          } },

        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_INBOX_2), fixed = true,
            state = function() return CC.saved.inboxOn == true end,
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

        -- Stealth mode (kept by LibFury, for every Fury addon)
        { type = "submenu", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE), fixed = true,
            state = function() return LibFury:IsStealth() == true end,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_3),
          controls = {
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_FOR_CLASSES_STREAMS_AND_SCREEN_SHARING) },
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHAT_IT_HIDES),
                tooltip = GetString(SI_FURYSCOMMANDCENTER_WHAT_READS_DIFFERENTLY_WHILE_STEALTH_MODE) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_MODE),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_HIDE_YOUR_PRIVATE_THINGS_RIGHT_NOW),
              getFunc = function() return LibFury:IsStealth() end,
              setFunc = function(on) LibFury:SetStealth(on) end,
              default = false },
            { type = "editbox", name = GetString(SI_FURYSCOMMANDCENTER_HIDDEN_ACCOUNTS_AND_CHARACTERS), isMultiline = true,
                isExtraWide = true,
              tooltip = GetString(SI_FURYSCOMMANDCENTER_ONE_PER_LINE_AN_ACCOUNT_OR),
              getFunc = function() return LibFury:GetHiddenText() end,
              setFunc = function(text) LibFury:SetHiddenText(text) end,
              default = "" },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_HIDE_GOLD_AMOUNTS),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_FURY_S_ADDONS),
              getFunc = function() return not LibFury:ShowsGold() end,
              setFunc = function(on) LibFury:SetShowGold(not on) end,
              default = true },
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_HOW_YOU_SWITCH_IT),
                tooltip = GetString(SI_FURYSCOMMANDCENTER_WHERE_THE_SWITCH_IS_BESIDES_ITS) },
            { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_STEALTH_BUTTON_ON_THE_STRIP),
              tooltip = GetString(SI_FURYSCOMMANDCENTER_A_BUTTON_RIGHT_AFTER_THE_COMMAND),
              getFunc = function() return CC.saved.stealthButton == true end,
              setFunc = function(on) CC.saved.stealthButton = on; CC.Rebuild() end,
              default = false },
            { type = "header", name = GetString(SI_FURYSCOMMANDCENTER_WHAT_IT_CAN_T_HIDE),
                tooltip = GetString(SI_FURYSCOMMANDCENTER_CHECK_THESE_YOURSELF_BEFORE_YOU_SHARE) },
            { type = "description",
              text = GetString(SI_FURYSCOMMANDCENTER_THE_GAME_S_OWN_SCREENS_GUILD) },
          } },
    }

    for _, o in ipairs(T.ChatOptions()) do options[#options + 1] = o end   -- Chat messages
    for _, o in ipairs(T.ThemeOptions()) do options[#options + 1] = o end   -- Theme

    -- The tile boxes read as one group.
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
        options[#options + 1] = { type = "submenu", name = name, controls = controls, furyRows = true,
            tooltip = entry.builtin and GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_BUTTONS_AND_TILES_OF_THE_COMMAND_CENTER)
                or zo_strformat(GetString(SI_FURYSCOMMANDCENTER_CLICK_TO_SHOW_OR_HIDE_THE_BUTTONS_AND_TILES_OF), entry.name) }
    end

    -- The addons' boxes are sorted A to Z. The Command Center's own three boxes stay on top, in their
    -- order.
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
    -- The settings window: the same boxes as short rows (LibFury). The big button that opens it comes first.
    local options = Options()
    window = T.BoxDoor(options, { panel = panel, title = CC.title, version = CC.version,
        start = function() CC.ShowWalkthrough() end })
    LAM:RegisterOptionControls(PANEL, options)
    T.StylePanel(panel)   -- glyph and Prose Antique title
    -- the strip's menu (lock, column...) may have changed something since: show it as it is now
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
        if opened == panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    end)
end

-- Opens the settings window.
function CC.OpenSettings()
    CC.HideView()
    if window then window:Show() end
end

-- Start here: a short guide in LibFury's guide window, with the real switches in it. It opens with the
-- window the first time on a new install; the Start here button on the window, the settings page and
-- /fury start bring it back.
local G   -- LibFury's guide parts; the theme is made after this file ran
local walk

-- built-in tiles tagged "(suggested)" in the guide. Only a word: they stay off until clicked.
local SUGGESTED = {
    ["FurysCommandCenter.bag"] = true,
    ["FurysCommandCenter.repair"] = true,
    ["FurysCommandCenter.mail"] = true,
}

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

local function GuideOption(field, name, tooltip, hint)
    local option = Option(field, GetString(name), GetString(tooltip))
    option.hint = hint
    return option
end

local function Leave(name, tooltip, hint, Open)
    return { type = "button", name = name, width = "half", tooltip = GetString(tooltip), hint = hint,
        func = function()
            walk:Hide()
            Open()
        end }
end

local function StepWelcome()
    return G.Welcome(SI_FURYSCOMMANDCENTER_WELCOME_TO_FURY_S_COMMAND_CENTER_2, SI_FURYSCOMMANDCENTER_SH1_IDEA,
        { SI_FURYSCOMMANDCENTER_SH1_2_1, SI_FURYSCOMMANDCENTER_SH1_2_2, SI_FURYSCOMMANDCENTER_SH1_2_3, SI_FURYSCOMMANDCENTER_SH1_2_4 },
            { G.Word(SI_FURYSCOMMANDCENTER_SH1_3) })
end

local function StepTry()
    return { title = SI_FURYSCOMMANDCENTER_G_TRY_TITLE, idea = SI_FURYSCOMMANDCENTER_SH2_IDEA, controls = {
        { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_G_SHOW_TEST_TILES), hint = SI_FURYSCOMMANDCENTER_SH2_1,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_G_SHOW_TEST_TILES_TIP), func = function() CC.Demo() end },
        G.List(SI_FURYSCOMMANDCENTER_SH2_2_1, SI_FURYSCOMMANDCENTER_SH2_2_2, SI_FURYSCOMMANDCENTER_SH2_2_3),
        G.Know(SI_FURYSCOMMANDCENTER_SH2_3),
    } }
end

local function StepStrip()
    return { title = SI_FURYSCOMMANDCENTER_SH3_TITLE, idea = SI_FURYSCOMMANDCENTER_SH3_IDEA, controls = {
        GuideOption("shown", SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP, SI_FURYSCOMMANDCENTER_THE_SMALL_BAR_WITH_YOUR_FURY,
            SI_FURYSCOMMANDCENTER_SH3_1),
        GuideOption("always", SI_FURYSCOMMANDCENTER_SHOW_THE_STRIP_WITHOUT_THE_CURSOR, SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_STAYS,
            SI_FURYSCOMMANDCENTER_SH3_2),
        GuideOption("combat", SI_FURYSCOMMANDCENTER_HIDE_THE_STRIP_IN_COMBAT, SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_IS,
            SI_FURYSCOMMANDCENTER_SH3_3),
        GuideOption("across", SI_FURYSCOMMANDCENTER_A_ROW_OF_ICONS_OFF_A, SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_ICONS_SIT,
            SI_FURYSCOMMANDCENTER_SH3_4),
        GuideOption("locked", SI_FURYSCOMMANDCENTER_LOCK_THE_STRIP_IN_PLACE, SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_CAN,
            SI_FURYSCOMMANDCENTER_SH3_5),
        { type = "button", name = GetString(SI_FURYSCOMMANDCENTER_RESET_PLACE), hint = SI_FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_PUTS_THE_STRIP_BACK_AT_THE), func = CC.ResetStripPlace },
        G.Know(SI_FURYSCOMMANDCENTER_SH3_7),
    } }
end

local function AddTileBoxes(controls, title, list)
    if #list == 0 then return end
    controls[#controls + 1] = { type = "header", name = title, sub = true }
    for _, tile in ipairs(list) do
        local box = TileBox(tile)
        box.suggested = SUGGESTED[tile.id]
        controls[#controls + 1] = box
    end
end

-- Every installed Fury addon's tiles under its name (the same boxes as in settings > Tiles), the
-- built-in ones last.
local function StepPick()
    local controls, builtin = {}, nil
    for _, entry in ipairs(CC.AddonList()) do
        if entry.builtin then
            builtin = entry
        elseif not IsTest(entry.name) then
            AddTileBoxes(controls, entry.name, CC.TileList(entry.name))
        end
    end
    if builtin then
        AddTileBoxes(controls, GetString(SI_FURYSCOMMANDCENTER_G_PICK_BUILTIN), CC.TileList(builtin.name))
    end
    controls[#controls + 1] = GuideOption("quiet", SI_FURYSCOMMANDCENTER_HIDE_TILES_WITH_NOTHING_TO_SHOW,
        SI_FURYSCOMMANDCENTER_WITH_THIS_ON_A_TILE_WHOSE, SI_FURYSCOMMANDCENTER_SH4_2)
    controls[#controls + 1] = GuideOption("grouped", SI_FURYSCOMMANDCENTER_ONE_ICON_PER_ADDON,
        SI_FURYSCOMMANDCENTER_WITH_THIS_ON_THE_STRIP_SHOWS_2, SI_FURYSCOMMANDCENTER_SH4_3)
    return { title = SI_FURYSCOMMANDCENTER_G_PICK_TITLE, idea = SI_FURYSCOMMANDCENTER_SH4_IDEA, controls = controls }
end

local function StepWindow()
    return { title = SI_FURYSCOMMANDCENTER_THE_BIG_WINDOW, idea = SI_FURYSCOMMANDCENTER_SH5_IDEA, controls = {
        G.List(SI_FURYSCOMMANDCENTER_SH5_1_1, SI_FURYSCOMMANDCENTER_SH5_1_2, SI_FURYSCOMMANDCENTER_SH5_1_3),
        { type = "button", name = GetString(SI_LIBFURY_W_OPEN_THE_WINDOW), hint = SI_FURYSCOMMANDCENTER_SH5_2,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_ALSO),
          func = function() CC.OpenView("bridge") end },
        { type = "checkbox", name = GetString(SI_FURYSCOMMANDCENTER_KEEP_MESSAGES_FROM_YOUR_FURY_ADDONS),
            hint = SI_FURYSCOMMANDCENTER_SH5_3,
          tooltip = GetString(SI_FURYSCOMMANDCENTER_WITH_THIS_ON_YOUR_FURY_ADDONS_2),
          getFunc = function() return CC.saved.inboxOn == true end,
          setFunc = function(on)
              CC.saved.inboxOn = on
              CC.Rebuild()
          end },
    } }
end

local function OnOff(on)
    return on and GetString(SI_FURYSCOMMANDCENTER_ON) or GetString(SI_FURYSCOMMANDCENTER_OFF)
end

local function SummaryText()
    return string.format(GetString(SI_FURYSCOMMANDCENTER_G_DONE_SUMMARY), OnOff(CC.saved.shown == true), TilesOn(),
        OnOff(CC.saved.inboxOn == true), OnOff(LibFury:IsStealth()))
end

local function StepDone()
    return { title = SI_LIBFURY_W_YOURE_SET, idea = SI_FURYSCOMMANDCENTER_SH6_IDEA, controls = {
        { type = "description", text = SummaryText },
        G.Know(SI_FURYSCOMMANDCENTER_SH6_2),
        G.Remember(SI_FURYSCOMMANDCENTER_SH6_3_1, SI_FURYSCOMMANDCENTER_SH6_3_2, SI_LIBFURY_SH_WANT_A_KEY),
        Leave(SI_FURYSCOMMANDCENTER_OPEN_THE_COMMAND_CENTER, SI_FURYSCOMMANDCENTER_OPENS_THE_COMMAND_CENTER_WINDOW_WHAT,
            SI_FURYSCOMMANDCENTER_SH6_4,
            function() CC.OpenView() end),
        Leave(SI_LIBFURY_W_OPEN_SETTINGS, SI_FURYSCOMMANDCENTER_OPENS_COMMAND_CENTER_SETTINGS_WHERE_THE, SI_FURYSCOMMANDCENTER_SH6_5,
            CC.OpenSettings),
    } }
end

function CC.ShowWalkthrough()
    CC.saved.walkthroughPending = nil
    if not walk then
        G = T.Guide
        walk = T.SettingsWindow(nil, {
            title = GetString(SI_FURYSCOMMANDCENTER_FURY_S_COMMAND_CENTER_START_HERE), version = CC.version, dots = true,
            video = "https://youtube.com/live/1C1KLd0rbt4",
            steps = { StepWelcome(), StepTry(), StepStrip(), StepPick(), StepWindow(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The Command Center hands itself to LibFury as the addon that lists the others (CC:Register,
-- CC:TitleIcons, CC.Clock24). Keep this at the end of the last file: LibFury registers every Fury addon
-- that loaded earlier right here, and that needs CC.Rebuild (Strip.lua) and CC.RefreshView (View.lua).
LibFury:SetHost(CC)
