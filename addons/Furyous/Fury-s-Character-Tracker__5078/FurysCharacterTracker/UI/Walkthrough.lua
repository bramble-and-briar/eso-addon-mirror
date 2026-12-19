-- 1.9.26: Start here is a first-time walkthrough (LibFury, LIB 35): one step at a time with the
-- real switches in it. It opens by itself with the board the first time on a new install; the
-- Start here button on the board, the settings page and /fct start bring it back. The one-page
-- guide it replaced is still there, as "How the board works" (last step, and /fct guide).
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered. The switches
-- and buttons stay in the steps so you try things while you read.
local CT = FurysCharacterTracker
local X = CT.TEXT
local Walk = {}
CT.Walkthrough = Walk

local NOTE_FIRST = "This guide takes about two minutes. You can go Back, Next or Skip at any time. Every switch here is the real one, and every one is also in Character Tracker settings."
local NOTE_MIDDLE = "Halfway there. Everything from here on is extra: the board already works."
local NOTE_LAST = "That's the whole tour. Everything you saw is also in Character Tracker settings, each feature in its own box."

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

-- Plain numbered lines, one control each.
local function Lines(list)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    return controls
end

local function Add(controls, more)
    for _, c in ipairs(more) do controls[#controls + 1] = c end
    return controls
end

local function StepWelcome()
    return { title = "Welcome to Fury's Character Tracker", note = NOTE_FIRST,
        intro = "This addon puts every character you own on one big board. You can see who still has writs to do, whose research is done, who is rich, and much more, without logging in on each one.",
        controls = Lines({
            "Here is the whole idea in three steps:",
            "1. Log in on each of your characters once. A few seconds is enough. The addon reads it by itself.",
            "2. Type /fct in chat and press Enter. The board opens.",
            "3. Look at the board any time you want to know what your characters are up to.",
            "That's it. You never have to type anything in. The addon keeps the board up to date while you play.",
        }) }
end

local function StepOpen()
    return { title = "How to open the board",
        intro = "There are three ways to open the board. Pick the one you like.",
        controls = Add(Lines({
            "1. Type /fct in chat and press Enter.",
            "2. Set a key: press Esc, click Controls, then click Fury's Addons. Under Fury's Character Tracker, click the empty box next to the board and press the key you want.",
            "3. Click the button below. Try it now. The board opens next to this guide. Close it with the X in its corner to come back here.",
        }), {
            { type = "button", name = "Open the board", tooltip = "Opens the character board next to this guide.\n(also /fct)",
              func = function()
                  CT.sv.startShown = true   -- the guide is already open: don't restart it on step 1
                  CT.Window:Show()
              end },
        }) }
end

local function StepRead()
    return { title = "How to read the board",
        intro = "Each row is one character. Each tab at the top is a different subject, like Crafting or Wallet. Here is what the colors mean.",
        controls = Lines({
            "1. A violet tile means it's maxed. Nothing more to do there.",
            "2. A bar behind a number shows how far along it is. A long bar means almost done.",
            "3. A dim dash means not started yet.",
            "4. Blue means something you picked yourself, like a role.",
            "5. Amber means something is waiting on you, like research that has finished.",
            "Stuck on what something means? Rest your mouse on it. A little box pops up and explains it.",
            "Click a column title to sort by it. Click a character's name to see everything saved about it. Right-click a row for more options.",
            "Dim rows at the bottom are characters the addon has not read yet. Log in on them once and they light up.",
        }) }
end

local function StepTabs()
    return { title = "What each tab shows",
        intro = "You don't need to learn them all today. Here is one line on each, so you know where to look.",
        controls = Lines({
            "Overview: the quick look. How many skill lines each character has maxed.",
            "Class: level, race, and the class skill lines each character uses.",
            "Weapons, Armor, Guilds & AvA, World, Crafting: how far each skill line is.",
            "Research: crafting traits known, and how long until research finishes.",
            "Daily: what each character can still do today, like writs and the riding lesson.",
            "Weekly: who ran this week's trial and arena, and your scores.",
            "Collections: recipes, motifs, companions, and time played.",
            "Skill points: where the skill points you haven't earned yet are hiding.",
            "Wallet & CP: gold, other money, bag space and champion points.",
            "Progress: what each character gained in the last 7 and 30 days.",
            "Roles & gear: your own notes on each character, and the sets it wears.",
        }) }
end

local function StepAlerts()
    return { title = "Alerts while you play", note = NOTE_MIDDLE,
        intro = "The addon can tell you in chat when something is ready on any of your characters, even ones on your other accounts on this PC. Click a switch to turn it on. Click it again to turn it off.",
        controls = {
            Checkbox("alertResearch", true),
            Checkbox("alertRiding", true),
            CT.Theme.ChatLines("alerts", "The research and riding lines, while you play and at login."),
            { type = "description", text = "Chat lines: pick None if you only want to see things on the board and nothing in chat." },
        } }
end

local function StepLogin()
    return { title = "When you log in",
        intro = "Two things the addon can do each time you log in. Both are your choice.",
        controls = {
            Checkbox("loginNotice", true),
            { type = "description", text = "One chat line with everything that finished while you were away. Handy when you play a lot of characters." },
            Checkbox("openAtLogin"),
            { type = "description", text = "The board pops up by itself every time you log in. Some people love it, some find it in the way." },
        } }
end

local function StepExtras()
    return { title = "Fun extras to try",
        intro = "Under the board are a few buttons. Here are the best ones. Click a button to try it now.",
        controls = {
            { type = "description", text = "Research timers: every research in progress on every character, soonest first." },
            { type = "button", name = "Show research timers", tooltip = "Opens the research timers window.\n(also /fct timers, or a key you bind)",
              func = function() CT.Timers:Show() end },
            { type = "description", text = "Brag card: your best numbers on one screen, made for a screenshot. Show your friends." },
            { type = "button", name = "Show the brag card", tooltip = "Opens the brag card.\n(also /fct brag, or a key you bind)",
              func = function() CT.Brag:Show() end },
            { type = "description", text = "Copy for Discord (under the board): the tab you are looking at as text. It opens already selected. Press Ctrl+C, then paste it anywhere." },
            { type = "description", text = "Other accounts: the button at the top right of the board picks which account and server you are looking at." },
        } }
end

local function StepTrack()
    return { title = "Pick what to track (optional)",
        intro = "Don't want every tab, or every character? You can turn some off. A tab or character that is off is not read at all, so the addon does even less work.",
        controls = Lines({
            "1. Open Character Tracker settings (button on the last step, or /fct settings).",
            "2. Click the Tabs to track box. Untick the tabs you don't use.",
            "3. Click the Characters to track box. Untick the characters you don't want on the board.",
            "Everything starts on, so you only need this if you want less.",
        }) }
end

local function StepTools()
    return { title = "Windows tools (optional)",
        intro = "Want to see your board with the game closed, or put it in Excel? That's what the Windows tools are for. They run outside the game, so they are a separate free download. You don't need them to use the board.",
        controls = {
            { type = "button", name = "Get the Windows tools",
              tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
              func = function() RequestOpenUnsafeURL(CT.toolsUrl) end },
            { type = "description", text = "1. Download the zip and unzip it into any folder, for example Documents\\Elder Scrolls Online." },
            { type = "description", text = "2. Double-click Open Offline Viewer.cmd. Your board opens in your web browser." },
            { type = "description", text = "3. In the viewer, click Save for Excel to make a file Excel can open." },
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
            return "You turned no extras on, and that's fine: the board works without them. Click Back if you want an alert after all."
        end
        return string.format("You turned on %d of %d: %s. Nothing here needs a reload.", #names, total, table.concat(names, ", "))
    end
    return { title = "You're all set", note = NOTE_LAST,
        controls = {
            { type = "description", text = Summary },
            { type = "description", text = "Next: log in on each of your characters once, then type /fct to see them all." },
            { type = "button", name = "Open the board", width = "half",
              tooltip = "Opens the character board.\n(also /fct, or a key you bind)",
              func = function() Walk:Hide() CT.Window:Show() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Character Tracker settings, where every feature has its own box with all its details.\n(also /fct settings)",
              func = function() Walk:Hide() CT.Settings:Open() end },
            { type = "button", name = "How the board works", width = "half",
              tooltip = "One page on reading the board: the colors, what each tab is for, and more.\n(also /fct guide)",
              func = function() Walk:Hide() CT.Details:ShowStart() end },
            { type = "description", text = "Want this guide again later? Click Start here in the board's title bar, or type /fct start." },
        } }
end

function Walk:Show()
    if not self.window then
        self.window = CT.Theme.SettingsWindow(nil, {
            title = "Fury's Character Tracker: Start here", version = CT.version,
            steps = { StepWelcome(), StepOpen(), StepRead(), StepTabs(), StepAlerts(), StepLogin(),
                      StepExtras(), StepTrack(), StepTools(), StepDone() },
            onDone = function() CT.Refresh() end,
        })
    end
    self.window:Show(1)
end

function Walk:Hide()
    if self.window then self.window:Hide() end
end
