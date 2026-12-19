-- Fury's Quality of Life - Start here: a first-time walkthrough with the real switches in it
-- (LibFury). It opens the first time you type /qol on a new install; the Start here button on the
-- main window, the settings page and /qol start bring it back.
-- 1.0.49: the features come in the same five groups as the settings, one small step each. Nothing
-- here turns itself on: a few switches carry the word "suggested", and each one is your own click.
-- A new step says how to use the addon, and the last step names everything that is on.
-- 2026.12.18.02: rewritten in plain words, one subject per step, and now covers every feature:
-- deconstruct and refine, group frames and resource bars, fishing, survey maps and leads, Skip the
-- first dialog, chat windows, Loot history, the side panel, Move my windows and the Jump to links.

local QOL = FurysQualityOfLife

local NOTE_FIRST = "This guide shows you every part of Quality of Life, one step at a time. Back, Next and Skip are at the bottom. Every switch here is the real one: what you set here is set."
local NOTE_MIDDLE = "Only each feature's main switch is here. Rest your mouse on a switch to see what it does. More choices are in the main window (/fqol)."
local NOTE_LAST = "You can open this guide again at any time with Start here in the main window's title bar, or by typing /fqol start."
-- The place of the "Put things on screen" step in the list in QOL.ShowWalkthrough: its button
-- puts the guide away and brings it back on the same step.
local MOVE_STEP = 7
local walk

-- The same switch as in the settings (same saved value), under a name that reads well on its own.
local function W(field, name, suggested)
    local option = QOL.walkSwitches[field]
    return { type = "checkbox", name = name or option.name, tooltip = option.tooltip,
             getFunc = option.getFunc, setFunc = option.setFunc, suggested = suggested }
end

local function Text(text) return { type = "description", text = text } end

-- The stack row of the class you are on: class id = { saved field, what the row is called }.
local CLASS_STACK = {
    [1] = { "stackMW", "Molten Whip" }, [2] = { "stackBA", "Bound Armaments" }, [3] = { "stackGF", "Grim Focus" },
    [4] = { "stackFI", "Fetcher Infection" }, [5] = { "stackFS", "Flame Skull" }, [117] = { "stackCrux", "Crux" },
}

local function StepWelcome()
    return { title = "Welcome to Fury's Quality of Life", note = NOTE_FIRST,
        intro = "Think of it as a drawer full of small comforts: little things that make the game easier every day.",
        controls = {
            Text("Nothing is turned on yet, so nothing changes until you say so."),
            Text("Each step shows a few features with their switch. Some say (suggested). Those are a good first try. But nothing turns on unless you click it."),
            Text("Rest your mouse on any switch to see what it does. Nothing here needs a reload."),
            Text("Later, type /fqol to open the main window. Every feature is there, with all its choices."),
            Text("Click Next to start."),
        } }
end

local function StepGear()
    return { title = "Gear and bags", note = NOTE_MIDDLE,
        intro = "Taking things apart, opening containers and keeping your gear safe.",
        controls = {
            W("selectAll", "Select all and Select none buttons when you deconstruct", true),
            W("refineAll", "Refine all button at crafting stations"),
            W("lockButtons", "Lock what I'm wearing: buttons on the inventory screen", true),
            W("openAll", "Open all button on the inventory screen"),
            W("bonusOpen", "Open bonus containers as they land"),
            W("destroyWrits", "Destroy event writs button on the inventory screen"),
            W("gearCheck", "Gear check when I arrive in a dungeon, trial or arena"),
            W("lockedConfirm", "Locked items: type CONFIRM for me"),
            W("bindOnLoot", "Bind uncollected set pieces when I loot them"),
            Text("Deconstruct also has Traits to keep: pick the traits you never want taken apart. It's in the main window > Deconstruct."),
        } }
end

local function StepGroups()
    return { title = "Groups and dungeons", note = NOTE_MIDDLE,
        intro = "Queues, the Dungeon Finder and being a good group mate.",
        controls = {
            W("queueAlert", "Alert when a queue is ready", true),
            W("dungeonSort", "Dungeon Finder: dungeons in A to Z order", true),
            W("groupNames", "@names in the group window", true),
            W("chestCallout", "Say in group chat when I find a chest"),
            W("petsAway", "Put my pet away in groups"),
            W("companionAway", "Put my companion away in groups"),
            W("leaveNoAsk", "Leave group without asking"),
            W("largeNoAsk", "Invite into a large group without asking"),
            W("leaderNoPrompt", "No travel to group leader prompt"),
            W("trackerHide", "Hide the quest tracker in trials"),
            W("stickerQueue", "Stickerbook queue drop-down"),
            W("cloudrestSwap", "Cloudrest: lock the bar swap during Voltaic Overload"),
            Text("Auto invite (invite anyone who types your code) has its own window: type /fautoinvite."),
        } }
end

local function StepScreen()
    local controls = {
        W("barWidget", "Skill bars: front and back bar on screen together"),
        Text("Skill bar timers need the game's own timers on: press Esc, click Settings, click Combat, and turn on Ability Bars and Ability Bar Timers."),
        W("groupFrames", "Group frames"),
        W("groupCompanions", "Group companions"),
        W("resBars", "Resource bars (health, magicka, stamina)"),
        W("cruxCounter", "Crux counter (Arcanist)"),
    }
    local stack = CLASS_STACK[GetUnitClassId("player")]
    if stack then
        controls[#controls + 1] = W(stack[1], "Stack tracker: " .. stack[2] .. ", the row for this character's class")
    end
    controls[#controls + 1] = W("quickPicker", "Quickslot picker: click a box to pick your quickslot")
    controls[#controls + 1] = Text("Each one replaces or adds a window on your screen. In two steps you can place them all.")
    return { title = "Windows on your screen", note = NOTE_MIDDLE,
        intro = "Your own skill bars, group frames and resource bars, in the Fury look.",
        controls = controls }
end

local function StepCombat()
    return { title = "Combat", note = NOTE_MIDDLE,
        intro = "Who pulled the boss, and your combat log.",
        controls = {
            W("pullCallout", "Who pulled: say who started the fight"),
            W("logDungeons", "Combat log on by itself in group dungeons"),
            W("logTrials", "Combat log on by itself in trials"),
            Text("The combat log saves your fights for sites like ESO Logs. More places (arenas, houses, Cyrodiil and more) are in the main window > Combat log."),
        } }
end

local function StepUpkeep()
    return { title = "Upkeep", note = NOTE_MIDDLE,
        intro = "Staying fed, repaired and charged, and reminded about research and riding lessons.",
        controls = {
            W("foodWarn", "No food warning", true),
            W("foodEat", "Auto eat"),
            W("repairKits", "Auto repair with repair kits"),
            W("repairMerchant", "Repair at merchants"),
            W("chargeWeapons", "Auto charge weapons"),
            W("researchRemind", "Research reminder"),
            W("ridingRemind", "Riding reminder"),
        } }
end

local function StepMove()
    return { title = "Put things on screen",
        intro = "Turned on skill bars, group frames or another window? Put each one where you like it.",
        controls = {
            { type = "button", name = "Move my windows",
              tooltip = "Puts this guide away and shows every Quality of Life window you have turned on, unlocked, so you can drag them. The game's own prompts and Edit HUD windows can be dragged too. Click Done or press Esc when you are done: they lock where they are and this guide opens again.\n(also /fqol move)",
              func = function()
                  walk:Hide()
                  if QOL.Theme.IsMoving() then QOL.Theme.StopMoving() end
                  QOL.Theme.StartMoving(function() walk:Show(MOVE_STEP) end)
              end },
            Text("1. Drag each window with the mouse."),
            Text("2. When you are happy, click Done or press Esc."),
            Text("3. Everything locks in place, and this guide comes back."),
            Text("Made a mess? Quality of Life settings > Reset places puts them all back (it asks first)."),
        } }
end

local function StepFishing()
    return { title = "Fishing, surveys and leads", note = NOTE_MIDDLE,
        intro = "For gatherers and treasure hunters.",
        controls = {
            W("fishAlert", "Fishing: bite alert", true),
            W("fishBait", "Fishing: choose the right bait"),
            W("fishRare", "Fishing: rare fish callout"),
            W("filletButton", "Fillet all button"),
            { type = "checkbox", name = "Survey maps list on screen",
              tooltip = "A small list of every zone you hold survey reports or treasure maps for. At a survey spot it counts the nodes you dig. Needs the game in English.\n(also /fqol surveys)",
              getFunc = function() return QOL.SV().surveys end,
              setFunc = function(value) QOL.SV().surveys = value; QOL.SV().surveysShown = true; QOL.RefreshSurveys() end },
            { type = "checkbox", name = "Leads window",
              tooltip = "A window with every antiquity lead: where to find it, codex entries still missing, and when the leads you hold run out.\n(open it with /fqol leads)",
              getFunc = function() return QOL.SV().leads end,
              setFunc = function(value) QOL.SV().leads = value end },
        } }
end

local function StepFewerClicks()
    return { title = "Fewer pop-ups and clicks", note = NOTE_MIDDLE,
        intro = "Skip the questions you always answer the same way.",
        controls = {
            W("wayshrineNoAsk", "Wayshrine travel without asking"),
            W("mailNoAsk", "Delete empty mail without asking"),
            W("booksClose", "Close books at once"),
            W("motifBooksClose", "Close motif books at once"),
            W("friendLines", "Hide friend online and offline lines"),
            W("stolenSneak", "Take stolen items while hidden"),
            W("tomeClaim", "Claim Tome points at once"),
            { type = "header", name = "Skip the first dialog" },
            Text("Talk to someone and go straight to what they offer, without their greeting. Hold Shift as you start talking to see the greeting."),
            W("skipBank", "Banker"),
            W("skipMerchant", "Merchant"),
            W("skipStable", "Stablemaster"),
            W("skipFence", "Fence"),
            W("skipLaunder", "Launder"),
            W("skipDecon", "Deconstruct assistant"),
        } }
end

local function StepWorld()
    return { title = "Around the world", note = NOTE_MIDDLE,
        intro = "Companions, chat and your loot.",
        controls = {
            W("rapportLines", "Companion rapport in chat"),
            W("chatWindows", "Chat windows of your own"),
            W("lootHist", "Fury's Loot History window"),
            W("panelOn", "Side panel: buttons for your assistants, tools and emotes"),
            Text("The main window also has Hidden game settings: game settings the menus don't show."),
        } }
end

local function StepUse()
    return { title = "How to use the main window", intro = "Most features simply work once they are on. When you want more choices, use the main window.",
        controls = {
            Text("1. Type /fqol. The main window opens. Want a key for it? Press Esc, click Controls, then click Fury's Addons."),
            Text("2. The features are listed on the left in five groups, each marked On or Off."),
            Text("3. Too many to scroll? Jump to, under the search box, moves the list to a group. Back to top, on each group heading, moves it back up."),
            Text("4. Or type in the search box to find a feature by name."),
            Text("5. Click a feature: what it does comes first, all its choices right under it."),
            { type = "button", name = "Open the main window", width = "half",
              tooltip = "Opens Quality of Life's main window next to this guide.\n(also /fqol)",
              func = function() QOL.settingsWindow:Show() end },
        } }
end

local function StepDone()
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                local on, total = {}, 0
                for _, feature in ipairs(QOL.walkFeatures) do
                    total = total + 1
                    if feature.state() then on[#on + 1] = feature.name end
                end
                if #on == 0 then
                    return "Nothing is turned on yet, so the addon won't do anything. Click Back to go to the switches, or pick features later in the main window (/fqol)."
                end
                return string.format("%d of %d features have something turned on: %s.", #on, total, table.concat(on, ", "))
              end },
            { type = "button", name = "Open the main window", width = "half",
              tooltip = "Opens Quality of Life's main window: what each feature does, with all its settings.\n(also /fqol)",
              func = function() walk:Hide() QOL.settingsWindow:Show() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens the same settings in the game's settings page.\n(also /fqol settings)",
              func = function() walk:Hide() QOL.OpenSettings() end },
            Text("Type /fqol help to see every chat command."),
        } }
end

function QOL.ShowWalkthrough()
    QOL.SV().walkthroughPending = nil
    -- 1.0.51: the main window stays open behind the guide, as in the other Fury addons.
    if not walk then
        walk = QOL.Theme.SettingsWindow(nil, {
            title = "Fury's Quality of Life: Start here", version = QOL.version,
            -- MOVE_STEP (top of the file) is the place of StepMove here.
            steps = { StepWelcome(), StepGear(), StepGroups(), StepScreen(), StepCombat(), StepUpkeep(), StepMove(),
                StepFishing(), StepFewerClicks(), StepWorld(), StepUse(), StepDone() },
        })
    end
    walk:Show(1)
end
