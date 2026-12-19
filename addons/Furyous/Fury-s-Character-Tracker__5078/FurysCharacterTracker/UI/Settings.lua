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
    U.Print("Windows moved back to the middle of the screen.")
end

-- One checkbox per switch of the Start here page (Data/Text.lua), so the two cannot disagree.
local function Checkbox(switch)
    local function Get() return CT.Pages.SwitchOn(switch) end
    local function Set(value) CT.SetSwitch(switch, value) end
    return { type = "checkbox", name = switch.label, tooltip = "Turned on: " .. switch.about, getFunc = Get, setFunc = Set }
end

-- Tabs to track and Characters to track (2026.12.11.03) ------------------------------------------
-- What each tab reads, for the checkbox tips (Data/Views.lua `reads` is the list the code uses).
local READS = {
    overview = "Nothing of its own: a column shows while the tab it comes from is on.",
    class = "Class skill lines in use, subclassing.",
    weapons = "Skill lines. One reader serves Weapons, Armor, Guilds & AvA, World, Crafting and Skill points: it runs while any of them is on.",
    armor = "Skill lines (shared with Weapons, Guilds & AvA, World, Crafting and Skill points).",
    guilds = "Skill lines (shared with Weapons, Armor, World, Crafting and Skill points).",
    world = "Skill lines (shared) and scribing.",
    crafting = "Skill lines (shared). The Research column needs the Research tab on.",
    traits = "Traits, research slots and timers. The research alerts need it too.",
    daily = "Daily writs, the riding lesson, and the first random dungeon, battleground and Tales of Tribute match of the day. Free research slots need the Research tab on.",
    weekly = "Weekly leaderboards and the Cyrodiil reward tier.",
    collections = "Recipes, furnishing plans, motifs, scribing, riding, companions, set items and outfit styles.",
    points = "Skyshards, public dungeons, Alliance War rank and skill points (skill lines, shared).",
    wallet = "Gold, currencies, writ vouchers, bag space and Champion Points.",
    progress = "Gains over 7 and 30 days, for the parts still read.",
    sets = "The sets each character is wearing. Your picks and notes always stay.",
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
        { type = "header", name = "Tabs to track", tip = "Pick the tabs you use. A tab turned off leaves the board, and what only it reads is not read." },
        { type = "description",
          text = "Each tab reads its own part of your characters. A tab you turn off leaves the board at once. After a reload the addon stops reading that part: " ..
                 "no game events, no timers. What it read before is kept, so a tab you turn back on picks up where it left off. Every tab starts on." },
        { type = "button", name = "Turn all on", width = "half", tooltip = "Every tab on the board, and everything read.", func = function() SetAllTabs(true) end },
        { type = "button", name = "Turn all off", width = "half", tooltip = "Every tab off, so you can turn on only the few you want.\nWith every tab off the board keeps Overview.",
          func = function() SetAllTabs(false) end },
    }
    for _, view in ipairs(CT.VIEWS) do
        list[#list + 1] = { type = "checkbox", name = view.title,
            tooltip = "Reads: " .. (READS[view.id] or "") .. "\nTurned off: the tab leaves the board, and after a reload what only it reads is not read.",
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
        { type = "header", name = "Characters to track", tip = "Pick the characters on the board, on every account on this PC. One turned off is not read when you log in on it." },
        { type = "description",
          text = "Every character on every account that plays on this PC, under its account. One you turn off leaves the board, and the addon reads nothing when you log in on it " ..
                 "(from the next reload if you are on it now). What it read before is kept. Right-click > Remove on the board turns a character off too. Every character starts on.\n" ..
                 "Another account's list is the one it saved at its last logout; your choice for it is saved when you log out or reload here, and counts when that account logs in." },
        { type = "button", name = "Turn all on", width = "half", tooltip = "Every character on every account on the board and read at login.", func = function() SetAllCharacters(true) end },
        { type = "button", name = "Turn all off", width = "half", tooltip = "Every character on every account off, so you can turn on only the few you want.",
          func = function() SetAllCharacters(false) end },
    }
    local current = GetCurrentCharacterId()
    for _, account in ipairs(AccountRosters()) do
        list[#list + 1] = { type = "header", name = CT.ViewLabel(account.entry) .. (account.home and "  (this account)" or ""), sub = true }
        for _, info in ipairs(account.characters) do
            local data = account.data
            local here = (account.home and info.id == current) and "\nYou are on this character now." or ""
            local about = info.level and string.format("Level %d %s.", info.level, info.class or "") or ""
            list[#list + 1] = { type = "checkbox", name = info.name,
                tooltip = about .. here .. "\nTurned off: not on the board, and not read when you log in on it.",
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
    CT.Theme.Confirm("Reload now?",
        "The board already shows only the tabs and characters you picked.\n\nA reload stops reading what you turned off and starts reading what you turned on. You can also leave it for your next login.",
        "Reload now", function() ReloadUI("ingame") end)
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
        displayName = "|cA08CFFFury's Character Tracker|r",
        author = "Furyous",
        version = CT.version,
        website = "https://www.esoui.com/downloads/info5078.html",
        slashCommand = "/fctsettings",
        registerForRefresh = true,
    }
    local options = {
        { type = "description",
          text = "Every character on one board. /fct opens it. New here? Start here walks you through the first setup, one step at a time. " ..
                 "Everything below starts turned off on a new install. Each feature sits in its own box: click a box to open it." },
        { type = "button", name = "Start here", width = "half",
          tooltip = "A short guide through the first setup: the alerts, what happens at login and the Windows tools.\n(also /fct start)",
          func = function() CT.Walkthrough:Show() end },
        { type = "button", name = "Open the board", width = "half", tooltip = "Opens the character board.\n(also /fct, or a key you bind)",
          func = function() CT.Window:Show() end },
        -- 1.9.27: "on" while at least one of its switches is on.
        { type = "header", name = "Alerts while you play", tip = "Chat lines when research finishes or a riding lesson is ready, and the summary at login.",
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
    options[#options + 1] = CT.Theme.ChatLines("alerts", "The research and riding lines, while you play and at login.")   -- 2026.12.11
    local rest = {
        { type = "header", name = "Board", tip = "Opening the board at login and window positions." },
        boardSwitches[1],
        { type = "button", name = "Reset window positions", width = "half",
          tooltip = "Moves every window of the addon back to the middle of the screen.",
          func = ResetWindows },
        { type = "description",
          text = "Key bindings for the board, the brag card and research timers: Controls > Fury's Addons > Fury's Character Tracker." },

        { type = "header", name = "Windows tools", tip = "The offline viewer and the export to Excel, a separate free download." },
        { type = "description",
          text = "The offline viewer and the Excel export run outside the game, so ESOUI's rules keep them out of the addon download. " ..
                 "They're a separate free zip: unzip it into any folder, for example Documents\\Elder Scrolls Online." },
        { type = "button", name = "Get the Windows tools",
          tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
          func = function() RequestOpenUnsafeURL(CT.toolsUrl) end },

        { type = "header", name = "Export to Excel (Windows)", sub = true },
        { type = "description",
          text = "Needs the Windows tools (button above). The easy way: open the offline viewer and click Save for Excel there. Nothing to set up, no reload. " ..
                 "The other way: double-click Turn On Auto Export.cmd in the Windows tools folder once (a file there, not a setting here). It starts a small helper, and after that Export to Excel here or on the board saves " ..
                 "ESO Characters.csv in Documents\\Elder Scrolls Online a few seconds after the UI reloads." },
        { type = "button", name = "Export to Excel now", tooltip = "Saves the board for the Windows tools and reloads the UI. It asks first, and you can cancel.",
          func = function() CT.ConfirmExport() end },

        { type = "header", name = "Offline viewer (Windows)", sub = true },
        { type = "description",
          text = "Open Offline Viewer.cmd in the Windows tools shows everything saved, for every account and megaserver on this PC, in your browser with no game running. " ..
                 "It has its own Start here page and a Save for Excel button. The game saves when you log out or /reloadui; run it again to see new data." },
    }
    for _, option in ipairs(rest) do options[#options + 1] = option end
    for _, option in ipairs(TabOptions()) do options[#options + 1] = option end
    for _, option in ipairs(CharacterOptions()) do options[#options + 1] = option end
    -- 1.9.27: with Fury's Command Center installed, a box that says where this addon's tiles are set.
    if FurysCommandCenter then
        options[#options + 1] = { type = "header", name = "Command Center tiles", tip = "This addon's tiles on the Command Center." }
        options[#options + 1] = { type = "description",
            text = "This addon's tiles on the Command Center strip show what is waiting on your characters. Turn each one on or off in Command Center settings (/fury settings), in the Fury's Character Tracker box under Tiles." }
    end
    for _, o in ipairs(CT.Theme.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.11: Chat messages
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
