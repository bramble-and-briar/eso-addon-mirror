-- Fury's Account Sync - Start here (1.0.15): a first-time walkthrough with the real settings in it
-- (LibFury, LIB 35). It opens with the /fas window the first time on a new install; the Start here
-- button on the window, the settings page and /fas start bring it back. The one-page guide it
-- replaced is still there, as "How it works" (last step, and /fas guide).

local AS = FurysAccountSync

local NOTE_FIRST = "This is a short guide to get you started. Every choice here is also in Account Sync settings, where you'll find all the details."
local NOTE_ADDONS = "Only the basics here. Account Sync settings > 4. Which addons, Undo addon copies and Addons that aren't on the list have the details."
local NOTE_LAST = "This guide only covered the basics. Everything else is in Account Sync settings."
local walk

local function StepAccounts()
    local sv = AS.SV()
    local names, values = { "Off", "Ask me when I log in", "Automatically when I log in" }, { "off", "ask", "auto" }
    return { title = "Welcome to Fury's Account Sync", note = NOTE_FIRST,
        intro = "Set up one account the way you like it, then let your others copy it. Pick one main account: your other accounts on this PC copy its setup. Nothing changes on any account until you say so there. A switch tagged suggested is a good first try, but every choice is yours.",
        controls = {
            { type = "header", name = "Main account" },
            { type = "description", text = function()
                if not sv.main then return "No main account chosen yet. On the account the others should look like, press the button." end
                if AS.IsMain() then return "This account (" .. AS.Theme.Account(sv.main) .. ") is the main." end
                return "The main account is " .. AS.Theme.Account(sv.main) .. ". Snapshot: " .. (sv.snapshot and AS.When(sv.snapshot.time) or "none yet") .. "."
              end },
            { type = "button", name = "Make this account the main",
              tooltip = "The account you're on becomes the one the others copy. You can change it later. A pop-up asks first.",
              disabled = function() return AS.IsMain() end,
              func = function() AS.MakeMain() end },
            { type = "checkbox", name = "Take a snapshot automatically", suggested = true,
              tooltip = "On the main account, saves a fresh snapshot every time you log out, reload or change zones, so it's never out of date. Greyed out on every other account.",
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.autoSnapshot end,
              setFunc = function(v) sv.autoSnapshot = v end },
            { type = "header", name = "This account" },
            { type = "dropdown", name = "Copy the main's setup",
              tooltip = "On this account, when the main has a newer snapshot: do nothing, show what would change and wait for Apply, or apply it straight away. Greyed out on the main account and until a main is chosen.",
              choices = names, choicesValues = values,
              disabled = function() return AS.IsMain() or not sv.main end,
              getFunc = function() return AS.AccountRecord().mode end,
              setFunc = function(v) AS.AccountRecord().mode = v; AS.RefreshWindow() end },
        } }
end

local function StepWhat()
    local sv = AS.SV()
    local controls = {
        { type = "description", text = "Graphics and sound are already the same for every account on this PC, so they aren't listed." },
    }
    for _, p in ipairs(AS.PANELS) do
        local key = p.key
        controls[#controls + 1] = { type = "checkbox", name = "Settings: " .. p.name,
            tooltip = "Everything on the game's " .. p.name .. " settings page.",
            getFunc = function() return sv.what.panels[key] end,
            setFunc = function(v) sv.what.panels[key] = v; AS.RefreshWindow() end }
    end
    controls[#controls + 1] = { type = "checkbox", name = "Keybinds",
        tooltip = "Every key you can rebind, including addon keybinds.",
        getFunc = function() return sv.what.keybinds end,
        setFunc = function(v) sv.what.keybinds = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = "Chat colors, text size and fade",
        tooltip = "The color of each chat channel, the chat text size and how far the chat window fades.",
        getFunc = function() return sv.what.chat end,
        setFunc = function(v) sv.what.chat = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = "Addon settings",
        tooltip = "The settings of the ticked addons (next step) that are turned on for this account. Their stats, logs and collected data stay as this account has them. Ends with a UI reload.",
        getFunc = function() return sv.what.addons end,
        setFunc = function(v) sv.what.addons = v; AS.RefreshWindow() end }
    controls[#controls + 1] = { type = "checkbox", name = "Chat window, meters, quest tracker and HUD",
        tooltip = "Where the base game's chat window, meters and quest tracker sit, and the HUD windows you moved in the game's HUD editor. Ends with a UI reload.",
        getFunc = function() return sv.what.layout end,
        setFunc = function(v) sv.what.layout = v; AS.RefreshWindow() end }
    return { title = "What to copy", intro = "Tick what your other accounts copy from the main. The game settings pages, keybinds and chat look are ticked to begin with: they never end in a reload and never touch an addon. The last two start unticked. Show changes in the /fas window lists exactly what would change before anything does.", controls = controls }
end

local function StepAddons()
    local sv = AS.SV()
    local controls = {
        { type = "description", text = "|cFF6B86Copying addon settings can break an addon.|r Tick one at a time: copy, check that addon in game, then tick the next. Undo addon copies in Account Sync settings puts back what the account had, for a month." },
        { type = "button", name = "Tick the starter set only", width = "half",
          tooltip = "Back to how a new install starts: a small set of well-known addons ticked, everything else unticked.",
          func = function() ZO_ClearTable(sv.pick); AS.RefreshWindow(); walk:Refresh() end },
        { type = "button", name = "Untick all", width = "half",
          tooltip = "Unticks every addon here, so Apply copies no addon settings until you tick some.",
          func = function() for _, name in ipairs(AS.SortedCopiedNames()) do sv.pick[name] = false end; AS.RefreshWindow(); walk:Refresh() end },
    }
    for _, name in ipairs(AS.SortedCopiedNames()) do
        local addon = name
        controls[#controls + 1] = { type = "checkbox", name = addon,
            tooltip = "Copy this addon's settings from the main when Addon settings is ticked (previous step). Greyed out while the addon isn't running on this account.",
            disabled = function() return type(_G[addon]) ~= "table" end,
            getFunc = function() return AS.IsPicked(addon) end,
            setFunc = function(v) AS.SetPicked(addon, v); AS.RefreshWindow() end }
    end
    return { title = "Which addons", note = NOTE_ADDONS,
        intro = "Only used when Addon settings is ticked. The names are the addons' saved-data names.", controls = controls }
end

-- 1.0.16: how to use it once it is set up.
local function StepUse()
    local lines = {
        "1. On the main account: /fas, then Take snapshot. With the automatic snapshot on you never need to again.",
        "2. On another account: /fas, then Show changes. It lists what would change. Nothing has changed yet.",
        "3. Happy with the list? Press Apply.",
        "4. An addon copy went wrong? Account Sync settings > Undo addon copies puts back what the account had, for a month.",
    }
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return { title = "How to use it", intro = "Two visits to the /fas window, then it looks after itself.", controls = controls }
end

local function StepTool()
    return { title = "Windows tools (optional)",
        intro = "A separate Windows tool copies addon settings with the game closed: for addons that aren't turned on for an account or aren't on the list, and when you want a full backup first. It shows what will change, never copies addon data, and can undo. You don't need it to use the addon.",
        controls = {
            { type = "button", name = "Get the Windows tools",
              tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
              func = function() RequestOpenUnsafeURL(AS.toolUrl) end },
        } }
end

local function StepDone()
    local sv = AS.SV()
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                if not sv.main then return "No main account yet: log in on the account the others should look like and go back to step 1." end
                if AS.IsMain() then return "This is the main account. Next: press Take snapshot in the /fas window, then log in on another account and type /fas there." end
                return "This account copies " .. AS.Theme.Account(sv.main) .. ". Open the /fas window and press Show changes to see what would change."
              end },
            -- 1.0.16: what is ticked to copy, by name.
            { type = "description", text = function()
                local names, pages = {}, 0
                for _, p in ipairs(AS.PANELS) do
                    if sv.what.panels[p.key] then pages = pages + 1 end
                end
                if pages > 0 then names[#names + 1] = string.format("%d of %d game settings pages", pages, #AS.PANELS) end
                if sv.what.keybinds then names[#names + 1] = "keybinds" end
                if sv.what.chat then names[#names + 1] = "chat colors, text size and fade" end
                if sv.what.addons then names[#names + 1] = "addon settings" end
                if sv.what.layout then names[#names + 1] = "chat window, meters, quest tracker and HUD" end
                if #names == 0 then return "Nothing is ticked to copy yet, so Apply would change nothing. Back takes you to What to copy." end
                return "Ticked to copy: " .. table.concat(names, ", ") .. ". Automatic snapshot: " .. (sv.autoSnapshot and "on" or "off") .. "."
              end },
            { type = "button", name = "Open the window", width = "half",
              tooltip = "Opens the /fas window: Take snapshot, Show changes and Apply.",
              func = function() walk:Hide() AS.OpenWindow() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Account Sync settings, where every part has its own box with all its details.",
              func = function() walk:Hide() AS.OpenSettings() end },
            { type = "button", name = "How it works", width = "half",
              tooltip = "One page on how it works: the main account, snapshots, copying, builds and undo.\n(also /fas guide)",
              func = function() walk:Hide() AS.ShowStart() end },
            { type = "description", text = "Start here, in the window's title bar, brings this guide back at any time (also /fas start)." },
            { type = "description", title = "Thanks", text = "Account Sync is built from the idea of Synced Account Settings by Jodynn, kept alive by Masteroshi430. The code is my own. Wizard's Wardrobe by STUDLETON, ownedbynico and JN_Slevin showed which game functions do the job." },
        } }
end

function AS.ShowWalkthrough()
    AS.SV().walkthroughPending = nil
    if not walk then
        walk = AS.Theme.SettingsWindow(nil, {
            title = "Fury's Account Sync: Start here", version = AS.version,
            steps = { StepAccounts(), StepWhat(), StepAddons(), StepUse(), StepTool(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The first time the /fas window opens on a new install.
function AS.WalkthroughIfPending()
    if AS.SV().walkthroughPending then zo_callLater(AS.ShowWalkthrough, 200) end
end
