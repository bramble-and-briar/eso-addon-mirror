-- Fury's Account Sync - Start here (1.0.15): a first-time walkthrough with the real settings in it
-- (LibFury, LIB 35). It opens with the /fas window the first time on a new install; the Start here
-- button on the window, the settings page and /fas start bring it back. The one-page guide it
-- replaced is still there, as "How it works" (last step, and /fas guide).
-- 2026.12.18.01: rewritten in plain words, one idea per step, every feature covered; the real
-- switches and buttons stay in the steps so you try things while you read.

local AS = FurysAccountSync

local NOTE_FIRST = "This guide takes about three minutes. You can go Back, Next or Skip at any time. Every switch here is the real one, and every one is also in Account Sync settings."
local NOTE_MIDDLE = "Halfway there. Nothing has changed on any account yet. Nothing ever does until you press Apply, or pick Automatic yourself."
local NOTE_LAST = "That's the whole tour. Everything you saw is also in Account Sync settings, each part in its own box."
local walk

local function Lines(list, more)
    local controls = {}
    for _, line in ipairs(list) do controls[#controls + 1] = { type = "description", text = line } end
    for _, c in ipairs(more or {}) do controls[#controls + 1] = c end
    return controls
end

local function StepWelcome()
    return { title = "Welcome to Fury's Account Sync", note = NOTE_FIRST,
        intro = "Got more than one account on this PC? Setting up each one the same way takes forever. Account Sync does it for you. You set up one account the way you like it. Your other accounts copy it.",
        controls = Lines({
            "Here is the whole idea in three steps:",
            "1. Pick one main account. That's the one the others should look like.",
            "2. On the main account, take a snapshot. That's a saved copy of its setup.",
            "3. Log in on another account, look at what would change, and press Apply.",
            "It can copy game settings, keybinds, chat look, addon settings and where your windows sit. You pick what.",
            "Nothing changes on any account until you say so there.",
        }) }
end

local function StepMain()
    local sv = AS.SV()
    return { title = "Step 1: pick your main account",
        intro = "Are you on the account the others should look like? Then press the button. Not on it? Skip this step for now, and come back here when you log in on that account.",
        controls = {
            { type = "description", text = function()
                if not sv.main then return "No main account chosen yet." end
                if AS.IsMain() then return "Done: this account (" .. AS.Theme.Account(sv.main) .. ") is the main." end
                return "The main account is " .. AS.Theme.Account(sv.main) .. ". Snapshot: " .. (sv.snapshot and AS.When(sv.snapshot.time) or "none yet") .. "."
              end },
            { type = "button", name = "Make this account the main",
              tooltip = "The account you're on becomes the one the others copy. You can change it later. A pop-up asks first.",
              disabled = function() return AS.IsMain() end,
              func = function() AS.MakeMain() end },
            { type = "description", text = "A snapshot is a saved copy of the main's setup. You take one with the Take snapshot button in the /fas window. Or let the addon take one for you:" },
            { type = "checkbox", name = "Take a snapshot automatically", suggested = true,
              tooltip = "On the main account, saves a fresh snapshot every time you log out, reload or change zones, so it's never out of date. Greyed out on every other account.",
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.autoSnapshot end,
              setFunc = function(v) sv.autoSnapshot = v end },
        } }
end

local function StepMainChars()
    local sv = AS.SV()
    return { title = "Your main account's characters (optional)",
        intro = "Here is something odd about the game: it keeps keybinds, and where the chat window sits, separately for each character. So a key you set on one character is missing on your others. These two switches fix that on your main account. Set things up on your main character, and your other characters there follow when you log in on them.",
        controls = {
            { type = "checkbox", name = "Same keybinds on all this account's characters",
              tooltip = "Every other character on the main account takes the main character's keybinds when you log in on it, game and addon keys alike. Set your keys on the main character. Greyed out on every other account (they copy with Apply).",
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.mainKeys end,
              setFunc = function(v)
                  sv.mainKeys = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyKeysHere() end
              end },
            { type = "checkbox", name = "Same chat and meter spots on all characters",
              tooltip = "Every other character on the main account takes the main character's chat window place and size, frame rate and ping meter and quest tracker when you log in on it. A pop-up asks to reload the UI so they show. Greyed out on every other account.",
              disabled = function() return not AS.IsMain() end,
              getFunc = function() return sv.mainLayout end,
              setFunc = function(v)
                  sv.mainLayout = v
                  if v and AS.IsMain() and not AS.IsMainChar() then AS.CopyLayoutHere() end
              end },
            { type = "description", text = "The main character is the one you last pressed Take snapshot on." },
        } }
end

local function StepThis()
    local sv = AS.SV()
    local names, values = { "Off", "Ask me when I log in", "Automatically when I log in" }, { "off", "ask", "auto" }
    return { title = "Your other accounts",
        intro = "On each of your other accounts, you decide what happens when the main has a newer snapshot. You set this on that account, not here on the main.",
        controls = {
            { type = "description", text = "Off: nothing happens by itself. You open /fas and press Apply when you want." },
            { type = "description", text = "Ask me: at login the window opens, shows what would change, and waits for you." },
            { type = "description", text = "Automatically: at login it copies by itself, once for each character." },
            { type = "dropdown", name = "Copy the main's setup",
              tooltip = "On this account, when the main has a newer snapshot: do nothing, show what would change and wait for Apply, or apply it straight away. Greyed out on the main account and until a main is chosen.",
              choices = names, choicesValues = values,
              disabled = function() return AS.IsMain() or not sv.main end,
              getFunc = function() return AS.AccountRecord().mode end,
              setFunc = function(v) AS.AccountRecord().mode = v; AS.RefreshWindow() end },
            { type = "description", text = "Greyed out? You're on the main account, or no main is picked yet. The same choice is the At login button in the /fas window." },
        } }
end

local function StepWhat()
    local sv = AS.SV()
    local controls = {
        { type = "description", text = "The first ones are safe: they never reload your UI and never touch an addon. The last two start unticked. Graphics and sound aren't here because every account on this PC already shares them." },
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
    return { title = "Step 2: what to copy", note = NOTE_MIDDLE,
        intro = "Tick what your other accounts copy from the main.", controls = controls }
end

local function StepAddons()
    local sv = AS.SV()
    local controls = {
        { type = "description", text = "|cFF6B86Careful: copying addon settings can break an addon.|r Some addons keep things that belong to one account in with their settings. So go slow: tick one addon, copy, check it in game, then tick the next. If one goes wrong, Undo addon copies puts it back." },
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
    controls[#controls + 1] = { type = "description", text = "An addon that isn't on this list is left alone. You can add one by name in Account Sync settings > Addons that aren't on the list." }
    return { title = "Which addons (only for Addon settings)",
        intro = "This list only matters if you ticked Addon settings in the last step. The names are the names addons save their settings under.", controls = controls }
end

local function StepUse()
    return { title = "Step 3: copy it",
        intro = "Here is how you use it, once it's set up. It's two visits to the /fas window.",
        controls = Lines({
            "1. On the main account: type /fas and press Take snapshot. With the automatic snapshot on, you can skip this.",
            "2. On another account: type /fas. The window lists exactly what would change. Nothing has changed yet.",
            "3. Happy with the list? Press Apply to this character.",
            "4. Addon settings and window spots need a UI reload to show. A pop-up asks first.",
            "The game keeps settings per character, so each character copies once. With Automatically, that happens by itself.",
        }, {
            { type = "button", name = "Open the window", tooltip = "Opens the /fas window next to this guide.\n(also /fas)",
              func = function() AS.OpenWindow() end },
        }) }
end

local function StepOops()
    return { title = "If something goes wrong",
        intro = "Don't panic. Here is how to get things back.",
        controls = Lines({
            "Undo addon copies (in Account Sync settings, or /fas undo) puts back the addon settings and window spots this account had before it first copied. It works for a month.",
            "Only one addon went wrong? Type its name in Undo one addon in the same box. Only that addon goes back.",
            "Want to tell me about it? Make a report line in Account Sync settings > If something goes wrong (or /fas report), copy it and paste it into a comment on ESOUI. It holds no account or character names.",
        }) }
end

local function StepTool()
    return { title = "Windows tool (optional)",
        intro = "There is also a separate tool for Windows. It copies addon settings with the game closed. Use it for addons that aren't turned on for an account, addons that aren't on the list, or when you want a full backup first. It shows what will change, never copies addon data, and can undo. You don't need it to use the addon.",
        controls = {
            { type = "button", name = "Get the Windows tools",
              tooltip = "Opens the download page on GitHub in your browser. The game asks before it opens.",
              func = function() RequestOpenUnsafeURL(AS.toolUrl) end },
            { type = "description", text = "Character builds used to live here too. They are moving to Fury's Armory Toolset, which does builds better. Your saved builds are never changed." },
        } }
end

local function StepDone()
    local sv = AS.SV()
    return { title = "You're all set", note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                if not sv.main then return "No main account yet. Next: log in on the account the others should look like, type /fas start, and press the button on step 2." end
                if AS.IsMain() then return "This is the main account. Next: press Take snapshot in the /fas window. Then log in on another account and type /fas there." end
                return "This account copies " .. AS.Theme.Account(sv.main) .. ". Next: open the /fas window and look at what would change."
              end },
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
              tooltip = "Opens Account Sync settings, where every part has its own box with all its details.\n(also /fas settings)",
              func = function() walk:Hide() AS.OpenSettings() end },
            { type = "button", name = "How it works", width = "half",
              tooltip = "One page on how it works: the main account, snapshots, copying, builds and undo.\n(also /fas guide)",
              func = function() walk:Hide() AS.ShowStart() end },
            { type = "description", text = "Want this guide again later? Click Start here in the window's title bar, or type /fas start." },
        } }
end

function AS.ShowWalkthrough()
    AS.SV().walkthroughPending = nil
    if not walk then
        walk = AS.Theme.SettingsWindow(nil, {
            title = "Fury's Account Sync: Start here", version = AS.version,
            steps = { StepWelcome(), StepMain(), StepMainChars(), StepThis(), StepWhat(), StepAddons(),
                      StepUse(), StepOops(), StepTool(), StepDone() },
        })
    end
    walk:Show(1)
end

-- The first time the /fas window opens on a new install.
function AS.WalkthroughIfPending()
    if AS.SV().walkthroughPending then zo_callLater(AS.ShowWalkthrough, 200) end
end
