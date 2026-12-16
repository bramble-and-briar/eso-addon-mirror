-- Fury's Quality of Life - Start here: a first-time walkthrough with the real switches in it
-- (LibFury). It opens the first time you type /qol on a new install; the Start here button on the
-- main window, the settings page and /qol start bring it back.
-- 1.0.49: the features come in the same five groups as the settings, one small step each. Nothing
-- here turns itself on: a few switches carry the word "suggested", and each one is your own click.
-- A new step says how to use the addon, and the last step names everything that is on.

local QOL = FurysQualityOfLife

local NOTE_FIRST = "This is a short guide to get you started. Every choice here is also in Quality of Life's main window (/fqol), where you'll find all the details."
local NOTE_MIDDLE = "Only each feature's main switch is here. Sizes, sounds and where things sit are on its own page in the main window (/fqol)."
local NOTE_LAST = "This guide only covered the basics. Everything else is in the main window (/fqol) and in Quality of Life settings."
local walk

-- The same switch as in the settings (same saved value), under a name that reads well on its own.
local function W(field, name, suggested)
    local option = QOL.walkSwitches[field]
    return { type = "checkbox", name = name or option.name, tooltip = option.tooltip,
             getFunc = option.getFunc, setFunc = option.setFunc, suggested = suggested }
end

-- The stack row of the class you are on: class id = { saved field, what the row is called }.
local CLASS_STACK = {
    [1] = { "stackMW", "Molten Whip" }, [2] = { "stackBA", "Bound Armaments" }, [3] = { "stackGF", "Grim Focus" },
    [4] = { "stackFI", "Fetcher Infection" }, [5] = { "stackFS", "Flame Skull" }, [117] = { "stackCrux", "Crux" },
}

local function StepWelcome()
    return { title = "Welcome to Fury's Quality of Life", note = NOTE_FIRST,
        intro = "Think of it as a drawer full of small comforts. Nothing is switched on yet, so nothing changes until you say so. Pick a few now and come back for more whenever you like.",
        controls = {
            { type = "description", text = "The next five steps list the features in small groups. A few are marked (suggested): a good first try, but every choice is yours. Nothing turns on unless you click it." },
            { type = "description", text = "Hover any switch to see what it does. Nothing here needs a reload." },
        } }
end

local function StepGear()
    return { title = "Gear and bags", intro = "Deconstructing, locking and your Armory builds.",
        controls = {
            W("selectAll", "Select all and Select none buttons on the deconstruct screens", true),
            W("lockButtons", "Lock what I'm wearing: buttons on the inventory screen", true),
            W("armoryStyle", "Save my look with armory builds"),
            W("openAll", "Open all button on the inventory screen"),
            W("bonusOpen", "Open bonus containers as they land"),
            W("gearCheck", "Gear check when I arrive in a dungeon, trial or arena"),
            W("lockedConfirm", "Locked items: type CONFIRM for me"),
            { type = "description", text = "Stickerbook bind is a button, not a switch, and it asks before it binds anything: Quality of Life settings > Stickerbook bind (also /fqol bind)." },
        } }
end

local function StepGroups()
    return { title = "Groups and dungeons", intro = "Queues, the Dungeon Finder and being a good group mate.",
        controls = {
            W("queueAlert", "Alert when a queue is ready", true),
            W("dungeonSort", "Dungeon Finder: dungeons in A to Z order", true),
            W("groupNames", "@names in the group window", true),
            W("chestCallout", "Chest callout"),
            W("petsAway", "Put my pet away"),
            W("companionAway", "Put my companion away"),
            W("leaveNoAsk", "Leave group without asking"),
            W("largeNoAsk", "Invite into a large group without asking"),
            W("leaderNoPrompt", "No travel to group leader prompt"),
            W("trackerHide", "Hide the quest tracker in trials"),
        } }
end

local function StepCombat()
    local controls = {
        W("barWidget", "Skill bars: front and back bar on screen together"),
        W("cruxCounter", "Crux counter (Arcanist)"),
    }
    local stack = CLASS_STACK[GetUnitClassId("player")]
    if stack then
        controls[#controls + 1] = W(stack[1], "Stack tracker: " .. stack[2] .. ", the row for this character's class")
    end
    controls[#controls + 1] = W("pullCallout", "Who pulled")
    controls[#controls + 1] = W("quickPicker", "Quickslot picker: click a box to pick your quickslot")
    controls[#controls + 1] = W("logDungeons", "Combat log on by itself in group dungeons")
    controls[#controls + 1] = W("logTrials", "Combat log on by itself in trials")
    controls[#controls + 1] = { type = "description", text = "The stack rows of the other classes are in Quality of Life settings > Stack tracker." }
    return { title = "Combat", note = NOTE_MIDDLE, intro = "Your action bar, your stacks and the combat log.", controls = controls }
end

local function StepUpkeep()
    return { title = "Upkeep", intro = "Staying fed, repaired and charged, and reminded about research and riding lessons.",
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

-- 1.0.52: its own step, with the new pop-up switches.
local function StepWorld()
    return { title = "World and game", intro = "A fish on the line, and fewer pop-ups and chat lines.",
        controls = {
            W("fishAlert", "Fishing: bite alert", true),
            W("fishBait", "Fishing: choose the right bait"),
            W("wayshrineNoAsk", "Wayshrine travel without asking"),
            W("mailNoAsk", "Delete empty mail without asking"),
            W("booksClose", "Close books at once"),
            W("friendLines", "Hide friend online and offline lines"),
            W("stolenSneak", "Take stolen items while hidden"),
            W("bossTimer", "Boss timer for overland bosses"),
            W("rapportLines", "Companion rapport in chat"),
        } }
end

local function StepUse()
    return { title = "How to use it", intro = "Most features simply work once they are on. Four things worth knowing:",
        controls = {
            { type = "description", text = "1. /fqol opens the main window. The features are on the left, in the same groups as this guide, each marked On or Off." },
            { type = "description", text = "2. Click a feature there: what it does comes first, all its settings right under it." },
            { type = "description", text = "3. Features with buttons put them where you would look: Select all on the deconstruct screen, the lock buttons under your weapons in the inventory." },
            { type = "description", text = "4. To place anything that sits on screen (skill bars, group frames, resource bars, the stack tracker and more), click Move my windows at the top of the settings: they all show at once, ready to drag. Esc when done." },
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
                    return "Nothing is turned on yet, so the addon won't do anything. Back takes you to the switches, or pick features later in the main window (/fqol)."
                end
                return string.format("%d of %d features have something turned on: %s.", #on, total, table.concat(on, ", "))
              end },
            { type = "button", name = "Open the main window", width = "half",
              tooltip = "Opens Quality of Life's main window: what each feature does, with all its settings.\n(also /fqol)",
              func = function() walk:Hide() QOL.settingsWindow:Show() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens the same settings in the game's settings page.\n(also /fqol settings)",
              func = function() walk:Hide() QOL.OpenSettings() end },
            { type = "description", text = "Start here, in the main window's title bar, brings this guide back at any time (also /fqol start)." },
        } }
end

function QOL.ShowWalkthrough()
    QOL.SV().walkthroughPending = nil
    -- 1.0.51: the main window stays open behind the guide, as in the other Fury addons.
    if not walk then
        walk = QOL.Theme.SettingsWindow(nil, {
            title = "Fury's Quality of Life: Start here", version = QOL.version,
            steps = { StepWelcome(), StepGear(), StepGroups(), StepCombat(), StepUpkeep(), StepWorld(), StepUse(), StepDone() },
        })
    end
    walk:Show(1)
end
