-- 1.9.26: Start here is a first-time walkthrough (LibFury, LIB 35): one step at a time with the
-- real switches in it. It opens by itself with the board the first time on a new install; the
-- Start here button on the board, the settings page and /fct start bring it back. The one-page
-- guide it replaced is still there, as "How the board works" (last step, and /fct guide).
local CT = FurysCharacterTracker
local X = CT.TEXT
local Walk = {}
CT.Walkthrough = Walk

local NOTE_FIRST = "This is a short guide to get you started. Every choice here is also in Character Tracker settings, where you'll find all the details."
local NOTE_TOOLS = "Only the basics here. Export to Excel and the offline viewer each have their own box in Character Tracker settings."
local NOTE_LAST = "This guide only covered the basics. Everything else is in Character Tracker settings."

local function Switch(field)
    for _, switch in ipairs(X.SWITCHES) do
        if switch.field == field then return switch end
    end
end

-- One check box per switch, the same saved value as the settings page.
-- 1.9.27: suggested = true adds the (suggested) tag; the switch still starts off and is the user's click.
local function Checkbox(field, suggested)
    local switch = Switch(field)
    return { type = "checkbox", name = switch.label, tooltip = "Turned on: " .. switch.about, suggested = suggested,
        getFunc = function() return CT.Pages.SwitchOn(switch) end,
        setFunc = function(on) CT.SetSwitch(switch, on) end }
end

local function StepWelcome()
    return { title = "Welcome to Fury's Character Tracker", note = NOTE_FIRST,
        intro = "Let's get every character you own onto one board. Log in on each one once (a few seconds is enough) and it shows up. After that it keeps itself up to date. The board needs nothing turned on; the switches here are extras. The ones tagged suggested are a good first try, but every choice is yours.",
        controls = {
            { type = "header", name = "Alerts while you play" },
            Checkbox("alertResearch", true),
            Checkbox("alertRiding", true),
            { type = "description", text = "These count every character, even ones on your other accounts on this PC." },
        } }
end

local function StepLogin()
    return { title = "When you log in",
        intro = "Two things the addon can do each time you log in.",
        controls = {
            Checkbox("loginNotice", true),
            Checkbox("openAtLogin"),
        } }
end

-- 1.9.27: how to read the board, in five lines (the long version is "How the board works").
local function StepRead()
    local lines = {
        "1. /fct opens the board, or bind a key in Controls > Keybindings > Fury's Character Tracker.",
        "2. Violet tile = maxed. A bar behind a number = how far along. Dim dash = not started. Blue = your own pick. Amber = waiting on you.",
        "3. Hover any cell or column title for what it means. Click a column title to sort by it.",
        "4. Click a character for everything saved about it. Right-click a row for its menu.",
        "5. Dim rows at the bottom have not been read yet: log in on them once.",
    }
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return { title = "How to read the board", intro = "One row per character, one tab per subject.", controls = controls }
end

local function StepTools()
    return { title = "Windows tools (optional)", note = NOTE_TOOLS,
        intro = "The offline viewer (the whole board in your browser, no game running) and the export to Excel run outside the game, so they are a separate free download. You don't need them to use the board.",
        controls = {
            { type = "button", name = "Get the Windows tools",
              tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
              func = function() RequestOpenUnsafeURL(CT.toolsUrl) end },
            { type = "description", text = "Unzip them into any folder, for example Documents\\Elder Scrolls Online. Each tool has its own Start here page." },
        } }
end

local function StepDone()
    local function Summary()
        local names, total = {}, 0
        for _, switch in ipairs(X.SWITCHES) do
            total = total + 1
            if CT.Pages.SwitchOn(switch) then names[#names + 1] = switch.label end
        end
        if #names == 0 then
            return "No extras are on, and that is fine: the board works without them (/fct). Back takes you to the switches if you want an alert or the login summary."
        end
        return string.format("%d of %d switches on: %s. Nothing here needs a reload.", #names, total, table.concat(names, ", "))
    end
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            { type = "description", text = Summary },
            { type = "button", name = "Open the board", width = "half",
              tooltip = "Opens the character board.\n(also /fct, or a key you bind)",
              func = function() Walk:Hide() CT.Window:Show() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Character Tracker settings, where every feature has its own box with all its details.",
              func = function() Walk:Hide() CT.Settings:Open() end },
            { type = "button", name = "How the board works", width = "half",
              tooltip = "One page on reading the board: the colors, what each tab is for, and more.\n(also /fct guide)",
              func = function() Walk:Hide() CT.Details:ShowStart() end },
            { type = "description", text = "Start here, in the board's title bar, brings this guide back at any time (also /fct start)." },
        } }
end

function Walk:Show()
    if not self.window then
        self.window = CT.Theme.SettingsWindow(nil, {
            title = "Fury's Character Tracker: Start here", version = CT.version,
            steps = { StepWelcome(), StepLogin(), StepRead(), StepTools(), StepDone() },
            onDone = function() CT.Refresh() end,
        })
    end
    self.window:Show(1)
end

function Walk:Hide()
    if self.window then self.window:Hide() end
end
