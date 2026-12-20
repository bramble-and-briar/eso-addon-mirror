-- Settings page (Settings > Addons > Fury's Character Tracker), built with LibAddonMenu-2.0.
-- The gear button on the board and /fct settings open it.
local CT = FurysCharacterTracker
local U = CT.Util
local Settings = {}
CT.Settings = Settings

local LAM = LibAddonMenu2

-- Puts every window back in the middle of the screen.
local function ResetWindows()
    local sv = CT.sv
    sv.window, sv.bragWindow, sv.timersWindow, sv.detailsWindow = nil, nil, nil, nil
    for _, window in ipairs(CT.Windows()) do
        window[1]:ClearAnchors()
        window[1]:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
    U.Print(GetString(FURYSCHARACTERTRACKER_WINDOWS_MOVED_BACK_TO_THE_MIDDLE))
end

-- One checkbox per switch of the Start here page (Data/Text.lua), so the two cannot disagree.
local function Checkbox(switch)
    local function Get() return CT.Pages.SwitchOn(switch) end
    local function Set(value) CT.SetSwitch(switch, value) end
    return { type = "checkbox", name = switch.label, tooltip = GetString(FURYSCHARACTERTRACKER_TURNED_ON) .. switch.about, getFunc = Get, setFunc = Set }
end

-- Tabs to track and Characters to track (2026.12.11.03) ------------------------------------------
-- What each tab reads, for the checkbox tips (Data/Views.lua `reads` is the list the code uses).
local READS = {
    overview = GetString(FURYSCHARACTERTRACKER_NOTHING_OF_ITS_OWN_A_COLUMN),
    class = GetString(FURYSCHARACTERTRACKER_CLASS_SKILL_LINES_IN_USE_SUBCLASSING),
    weapons = GetString(FURYSCHARACTERTRACKER_SKILL_LINES_ONE_READER_SERVES_WEAPONS),
    armor = GetString(FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_WITH_WEAPONS_GUILDS),
    guilds = GetString(FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_WITH_WEAPONS_ARMOR),
    world = GetString(FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_AND_SCRIBING),
    crafting = GetString(FURYSCHARACTERTRACKER_SKILL_LINES_SHARED_THE_RESEARCH_COLUMN),
    traits = GetString(FURYSCHARACTERTRACKER_TRAITS_RESEARCH_SLOTS_AND_TIMERS_THE),
    daily = GetString(FURYSCHARACTERTRACKER_DAILY_WRITS_THE_RIDING_LESSON_AND),
    weekly = GetString(FURYSCHARACTERTRACKER_WEEKLY_LEADERBOARDS_AND_THE_CYRODIIL_REWARD),
    collections = GetString(FURYSCHARACTERTRACKER_RECIPES_FURNISHING_PLANS_MOTIFS_SCRIBING_RIDING_2),
    points = GetString(FURYSCHARACTERTRACKER_SKYSHARDS_PUBLIC_DUNGEONS_ALLIANCE_WAR_RANK),
    wallet = GetString(FURYSCHARACTERTRACKER_GOLD_CURRENCIES_WRIT_VOUCHERS_BAG_SPACE),
    progress = GetString(FURYSCHARACTERTRACKER_GAINS_OVER_7_AND_30_DAYS),
    sets = GetString(FURYSCHARACTERTRACKER_THE_SETS_EACH_CHARACTER_IS_WEARING),
}

-- A change to what is read takes effect at the next reload: the settings page asks once, when it closes.
local changed = false
local function Changed()
    changed = true
    CT.Refresh()
end
Settings.Changed = Changed

local function RefreshPanel()
    CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", Settings.panel)
end

local function SetAllTabs(on)
    local off = {}
    if not on then
        for _, view in ipairs(CT.VIEWS) do off[view.id] = true end
    end
    CT.sv.tabsOff = off
    Changed()
    RefreshPanel()
end

local function TabOptions()
    local list = {
        { type = "header", name = GetString(FURYSCHARACTERTRACKER_TABS_TO_TRACK), tip = GetString(FURYSCHARACTERTRACKER_PICK_THE_TABS_YOU_USE_A) },
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_EACH_TAB_READS_ITS_OWN_PART) ..
                 GetString(FURYSCHARACTERTRACKER_NO_GAME_EVENTS_NO_TIMERS_WHAT) },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_TURN_ALL_ON), width = "half", tooltip = GetString(FURYSCHARACTERTRACKER_EVERY_TAB_ON_THE_BOARD_AND), func = function() SetAllTabs(true) end },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_TURN_ALL_OFF), width = "half", tooltip = GetString(FURYSCHARACTERTRACKER_EVERY_TAB_OFF_SO_YOU_CAN),
          func = function() SetAllTabs(false) end },
    }
    for _, view in ipairs(CT.VIEWS) do
        list[#list + 1] = { type = "checkbox", name = view.title,
            tooltip = GetString(FURYSCHARACTERTRACKER_READS) .. (READS[view.id] or "") .. GetString(FURYSCHARACTERTRACKER_TURNED_OFF_THE_TAB_LEAVES_THE),
            getFunc = function() return CT.Trackers.TabOn(view) end,
            setFunc = function(on)
                CT.sv.tabsOff = CT.sv.tabsOff or {}
                CT.sv.tabsOff[view.id] = (not on) or nil
                Changed()
            end }
    end
    return list
end

-- Every account on this PC with saved characters (yours first), each with its characters.
-- Yours: what the game lists. The others: what each saved the last time it logged out.
local function AccountRosters()
    local list = {}
    for _, entry in ipairs(CT.Accounts()) do
        local data = CT.Profile(entry)
        if data then
            list[#list + 1] = { entry = entry, data = data, home = data == CT.sv, characters = CT.Roster:AccountRoster(data) }
        end
    end
    return list
end

local function SetAllCharacters(on)
    for _, account in ipairs(AccountRosters()) do
        for _, info in ipairs(account.characters) do CT.Roster:SetTracked(info.id, info.name, on, account.data) end
    end
    Changed()
    RefreshPanel()
end

local function CharacterOptions()
    local list = {
        { type = "header", name = GetString(FURYSCHARACTERTRACKER_CHARACTERS_TO_TRACK), tip = GetString(FURYSCHARACTERTRACKER_PICK_THE_CHARACTERS_ON_THE_BOARD) },
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_EVERY_ACCOUNT_THAT) ..
                 GetString(FURYSCHARACTERTRACKER_FROM_THE_NEXT_RELOAD_IF_YOU) ..
                 GetString(FURYSCHARACTERTRACKER_ANOTHER_ACCOUNT_S_LIST_IS_THE) },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_TURN_ALL_ON), width = "half", tooltip = GetString(FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_EVERY_ACCOUNT_ON), func = function() SetAllCharacters(true) end },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_TURN_ALL_OFF), width = "half", tooltip = GetString(FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_EVERY_ACCOUNT_OFF),
          func = function() SetAllCharacters(false) end },
    }
    local current = GetCurrentCharacterId()
    for _, account in ipairs(AccountRosters()) do
        list[#list + 1] = { type = "header", name = CT.ViewLabel(account.entry) .. (account.home and (GetString(FURYSCHARACTERTRACKER_THIS_ACCOUNT_2)) or ""), sub = true }
        for _, info in ipairs(account.characters) do
            local data = account.data
            local here = (account.home and info.id == current) and (GetString(FURYSCHARACTERTRACKER_YOU_ARE_ON_THIS_CHARACTER_NOW)) or ""
            local about = info.level and string.format(GetString(FURYSCHARACTERTRACKER_LEVEL_6), info.level, info.class or "") or ""
            list[#list + 1] = { type = "checkbox", name = info.name,
                tooltip = about .. here .. GetString(FURYSCHARACTERTRACKER_TURNED_OFF_NOT_ON_THE_BOARD),
                getFunc = function() return CT.Roster:Tracked(info.id, info.name, data) end,
                setFunc = function(on)
                    CT.Roster:SetTracked(info.id, info.name, on, data)
                    Changed()
                end }
        end
    end
    return list
end

-- When the settings page closes after a change: reload now or at the next login. Never without asking.
local function OnPanelClosed(panel)
    if panel ~= Settings.panel or not changed then return end
    changed = false
    CT.Theme.Confirm(GetString(FURYSCHARACTERTRACKER_RELOAD_NOW),
        GetString(FURYSCHARACTERTRACKER_THE_BOARD_ALREADY_SHOWS_ONLY_THE),
        GetString(FURYSCHARACTERTRACKER_RELOAD_NOW_2), function() ReloadUI("ingame") end)
end

-- 1.9.6: every feature sits in its own box that opens and closes. 1.9.10: the shared file does
-- it (LibFury, T.Boxes) and sorts the boxes A to Z.
local function Boxes(options)
    return CT.Theme.Boxes(options)
end

function Settings:Build()
    local panel = {
        type = "panel",
        name = "Fury's Character Tracker",
        displayName = "|c" .. CT.Theme.HEX.VIOLET .. "Fury's Character Tracker|r",
        author = "Furyous",
        version = CT.version,
        website = "https://www.esoui.com/downloads/info5078.html",
        slashCommand = "/fctsettings",
        registerForRefresh = true,
    }
    local options = {
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_EVERY_CHARACTER_ON_ONE_BOARD_FCT) ..
                 GetString(FURYSCHARACTERTRACKER_EVERYTHING_BELOW_STARTS_TURNED_OFF_ON) },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_START_HERE), width = "half",
          tooltip = GetString(FURYSCHARACTERTRACKER_A_SHORT_GUIDE_THROUGH_THE_FIRST),
          func = function() CT.Walkthrough:Show() end },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_OPEN_THE_BOARD), width = "half", tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_CHARACTER_BOARD_ALSO_FCT),
          func = function() CT.Window:Show() end },
        -- 1.9.27: "on" while at least one of its switches is on.
        { type = "header", name = GetString(FURYSCHARACTERTRACKER_ALERTS_WHILE_YOU_PLAY), tip = GetString(FURYSCHARACTERTRACKER_CHAT_LINES_WHEN_RESEARCH_FINISHES_OR),
          state = function()
              for _, switch in ipairs(CT.TEXT.SWITCHES) do
                  if switch.field ~= "openAtLogin" and CT.Pages.SwitchOn(switch) then return true end
              end
              return false
          end },
    }
    local boardSwitches = {}
    for _, switch in ipairs(CT.TEXT.SWITCHES) do
        if switch.field == "openAtLogin" then boardSwitches[#boardSwitches + 1] = Checkbox(switch) else options[#options + 1] = Checkbox(switch) end
    end
    options[#options + 1] = CT.Theme.ChatLines("alerts", GetString(FURYSCHARACTERTRACKER_THE_RESEARCH_AND_RIDING_LINES_WHILE))   -- 2026.12.11
    local rest = {
        { type = "header", name = GetString(FURYSCHARACTERTRACKER_BOARD), tip = GetString(FURYSCHARACTERTRACKER_OPENING_THE_BOARD_AT_LOGIN_AND) },
        boardSwitches[1],
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_RESET_WINDOW_POSITIONS), width = "half",
          tooltip = GetString(FURYSCHARACTERTRACKER_MOVES_EVERY_WINDOW_OF_THE_ADDON),
          func = ResetWindows },
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_KEY_BINDINGS_FOR_THE_BOARD_THE) },

        { type = "header", name = GetString(FURYSCHARACTERTRACKER_WINDOWS_TOOLS), tip = GetString(FURYSCHARACTERTRACKER_THE_OFFLINE_VIEWER_AND_THE_EXPORT) },
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_THE_OFFLINE_VIEWER_AND_THE_EXCEL) ..
                 GetString(FURYSCHARACTERTRACKER_THEY_RE_A_SEPARATE_FREE_ZIP) },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_GET_THE_WINDOWS_TOOLS),
          tooltip = GetString(FURYSCHARACTERTRACKER_OPENS_THE_DOWNLOAD_PAGE_ON_GITHUB),
          func = function() RequestOpenUnsafeURL(CT.toolsUrl) end },

        { type = "header", name = GetString(FURYSCHARACTERTRACKER_EXPORT_TO_EXCEL_WINDOWS), sub = true },
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_NEEDS_THE_WINDOWS_TOOLS_BUTTON_ABOVE) ..
                 GetString(FURYSCHARACTERTRACKER_THE_OTHER_WAY_DOUBLE_CLICK_TURN) ..
                 GetString(FURYSCHARACTERTRACKER_ESO_CHARACTERS_CSV_IN_DOCUMENTS_ELDER) },
        { type = "button", name = GetString(FURYSCHARACTERTRACKER_EXPORT_TO_EXCEL_NOW), tooltip = GetString(FURYSCHARACTERTRACKER_SAVES_THE_BOARD_FOR_THE_WINDOWS),
          func = function() CT.ConfirmExport() end },

        { type = "header", name = GetString(FURYSCHARACTERTRACKER_OFFLINE_VIEWER_WINDOWS), sub = true },
        { type = "description",
          text = GetString(FURYSCHARACTERTRACKER_OPEN_OFFLINE_VIEWER_CMD_IN_THE) ..
                 GetString(FURYSCHARACTERTRACKER_IT_HAS_ITS_OWN_START_HERE) },
    }
    for _, option in ipairs(rest) do options[#options + 1] = option end
    for _, option in ipairs(TabOptions()) do options[#options + 1] = option end
    for _, option in ipairs(CharacterOptions()) do options[#options + 1] = option end
    -- 1.9.27: with Fury's Command Center installed, a box that says where this addon's tiles are set.
    if FurysCommandCenter then
        options[#options + 1] = { type = "header", name = GetString(FURYSCHARACTERTRACKER_COMMAND_CENTER_TILES), tip = GetString(FURYSCHARACTERTRACKER_THIS_ADDON_S_TILES_ON_THE) }
        options[#options + 1] = { type = "description",
            text = GetString(FURYSCHARACTERTRACKER_THIS_ADDON_S_TILES_ON_THE_2) }
    end
    for _, o in ipairs(CT.Theme.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
    for _, o in ipairs(CT.Theme.ThemeOptions()) do options[#options + 1] = o end   -- 2026.12.19: Theme (Fury's theme / ESO theme)
    options = Boxes(options)   -- 1.9.6: each feature in its own box
    CT.Theme.MoreOptions(options)   -- 1.5.7: the other Fury addons, at the very end (open)
    self.panel = LAM:RegisterAddonPanel("FurysCharacterTracker_Settings", panel)
    LAM:RegisterOptionControls("FurysCharacterTracker_Settings", options)
    CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", OnPanelClosed)
    CT.Theme.StylePanel(self.panel)   -- 1.9.10: glyph and Prose Antique title
end

function Settings:Open()
    -- Close the addon's windows first so they don't sit on top of the settings page.
    for _, window in ipairs(CT.Windows()) do
        if not window[1]:IsHidden() then SCENE_MANAGER:HideTopLevel(window[1]) end
    end
    LAM:OpenToPanel(self.panel)
end
