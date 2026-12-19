-- Fury's Armory Toolset: Start here (2026.12.15.27), the first-time guide in LibFury's guide window.
--   Step 1 turns Fury's Armory Toolset on with your own click (Albert: "ask if you want to turn on Fury's
--   Armory and do it as the first step"). Start here in the settings, /farmory start, and /farmory
--   while it is off open it. Nothing changes without a click.
-- 2026.12.18.01: rewritten in plain words, one idea per step, and now covers every part: loading,
--   Undo and Update, favorites, gear storage, gear sets and groups, look and quickslots, saved gear
--   locks, armory trips (auto load, armory assistant), shared builds and ESO-Hub. The switches are
--   the same saved settings as Fury's Armory Toolset settings.
local A = FurysArmory
local walk

local NOTE_FIRST = "This guide shows you every part of Fury's Armory Toolset, one step at a time. Back, Next and Skip are at the bottom. Every switch here is the real one: what you set here is set."
local NOTE_MIDDLE = "Every switch here is also in Fury's Armory Toolset settings, with more details."
local NOTE_LAST = "You can open this guide again at any time: Fury's Armory Toolset settings > Start here, or type /farmory start."
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall
-- 2026.12.18.17 (Albert): visit the hall the way the game's own house link does. JumpToSpecificHouse
-- is for other people's houses; for your own the game uses RequestJumpToHouse. VisitHouse picks the right one.

local function Text(text) return { type = "description", text = text } end
-- A note in a box of its own (LibFury 2026121501; Albert: "I like the separation of thought").
-- kind: nil (blue), "warn", "good" or "accent".
local function Box(text, kind, title) return { type = "description", text = text, title = title, box = kind or true } end
local function Off() return not A.IsOn() end

-- A switch on a field of the saved settings, the same field Fury's Armory Toolset settings uses.
local function Switch(name, tooltip, get, set, suggested)
    return { type = "checkbox", name = name, tooltip = tooltip, suggested = suggested, disabled = Off,
             getFunc = get, setFunc = set }
end

local function OpenWindow()
    return { type = "button", name = "Open Fury's Armory Toolset", width = "half", disabled = Off,
             tooltip = "Opens the Fury's Armory Toolset window next to this guide.\n(also /farmory, or a key you set in Controls > Fury's Addons)",
             func = function() A.ToggleWindow() end }
end

local function StepWelcome()
    return { title = "Welcome to Fury's Armory Toolset", note = NOTE_FIRST,
        intro = "The game's armory has only a few slots. Fury's Armory Toolset lets you keep as many builds as you like.",
        controls = {
            Text("It starts turned off. While it is off, it does nothing at all. Turn it on to begin:"),
            { type = "checkbox", name = "Turn on Fury's Armory Toolset", suggested = true,
              tooltip = "Off, it does nothing at all: no window, no chat lines. You can turn it off again here or in Fury's Armory Toolset settings.",
              getFunc = function() return A.IsOn() end,
              setFunc = function(v) A.SetOn(v) if walk then walk:Refresh() end end },
        } }
end

local function StepBase()
    return { title = "Two words to know: base and variation",
        controls = {
            Box("Your curse (Clean, Vampire or Werewolf) and your mundus. Only the game's armory can change those, so the base lives in an armory slot.", nil, "Base"),
            Box("Save each base with only the curse and mundus: no champion, attribute or skill points spent. Changing points you already spent takes a respec, and a respec takes time and sometimes gold. With nothing spent, no respec is needed: Fury's Armory Toolset just spends your points on what each variation uses. That saves you time and trouble.", "good", "Save bases with nothing spent"),
            Box("Everything else: skills and morphs, all your bars (werewolf bar too), attributes, gear, champion points and the champion bar. Fury's Armory Toolset keeps those, as many as you like.", nil, "Variation"),
            Text("Changing to another variation is free, and Fury's Armory Toolset does it for you."),
            Text("Changing the base takes a trip to an armory: your armory assistant, or an armory station in a guild hall or a house."),
            Box("Don't worry about getting anything wrong. All of this can be changed later, for free.", "good"),
        } }
end

-- Which plan fits your armory slots: 1 = 2 slots, 2 = 4, 3 = 6, 4 = 10.
local function Tier()
    local slots = GetNumUnlockedArmoryBuilds()
    if slots >= 10 then return 4 elseif slots >= 6 then return 3 elseif slots >= 4 then return 2 end
    return 1
end

local function Plan(tier) return function() return Tier() == tier and "warn" or true end end

local function StepPlan()
    return { title = "Take the simple path",
        controls = {
            Box("Everything except your curse can be changed in a well equipped guild hall: the armory station and every mundus stone. Your guild doesn't have one? There are plenty of free ones you can visit.", "good", "A guild hall does the rest"),
            Text("So one Vampire base and one Werewolf base cover every variation you may ever want. Clean needs no slot: the cure is free in the Crown Store."),
            Text("More slots let you skip the trip to a mundus stone for the builds you play most:"),
            Text(function()
                local slots = GetNumUnlockedArmoryBuilds()
                return zo_strformat("|cFFC857You have <<1>> armory <<2>>.|r Your plan is marked in yellow.", slots, slots == 1 and "slot" or "slots")
            end),
            Box("Vampire and Werewolf, each with the mundus for your role.", Plan(1), "2 slots: 1 role (DPS, Tank or Heal)"),
            Box("The 2 bases above, plus Vampire and Werewolf with the mundus for your second role.", Plan(2), "4 slots: 2 roles"),
            Box("The 4 bases above, plus Vampire and Werewolf with the mundus for your third role.", Plan(3), "6 slots: all 3 roles"),
            Box("All 6, plus one-off mundus bases for specialty builds. Handy where you can't reach a mundus stone, like in a trial: call your armory assistant before the scoring starts.", Plan(4), "10 slots: specialty builds"),
            Text("The first two slots are free. More slots have to be bought in the Crown Store."),
            Box("The nUber Guild Hall has an armory station and every mundus stone. Or get the Armory Station free in the Crown Store and place it in any of your homes. Don't have a home? The quest Room to Spare gives you a free inn room: Felande Demarie, in your alliance's capital (Vulkhel Guard, Daggerfall or Ebonheart, among others).", "accent", "No guild hall yet?"),
            { type = "button", name = "Travel to nUber Guild Hall", width = "half",
              tooltip = "Travels to Fury's guild hall. It has an armory station and every mundus stone.",
              func = function() HOUSING_SOCIAL_MANAGER:VisitHouse(GUILD_HALL_HOUSE, GUILD_HALL_OWNER) end },
        } }
end

local function StepArmory()
    return { title = "Already using the armory?",
        intro = "You lose nothing. Two buttons get you started (turn Fury's Armory Toolset on in step 1 first).",
        controls = {
            Text("1. Click Back up armory. It writes down every armory build you have. Your first copy is kept for good."),
            { type = "button", name = "Back up armory", width = "half", disabled = Off,
              tooltip = "A written copy of every armory build. Your first copy is kept for good.",
              func = function() A.BackupArmory() end },
            Text("2. Click From armory. It makes one variation from each armory build."),
            { type = "button", name = "From armory", width = "half", disabled = Off,
              tooltip = "One variation from each armory build. Empty armory slots make one variation called Blank.",
              func = function() A.ConfirmArmoryToVariations() end },
            Box("The game doesn't tell addons which passives an armory build bought. So load each armory build at the armory once, and Fury's Armory Toolset keeps a full copy by itself.", nil, "Good to know"),
            Box("Loading a blank armory build at the armory resets everything on that character: mundus, curse, attributes, skills, gear, everything.", "warn", "Careful"),
            Text("No armory builds yet? Go on to the next step."),
        } }
end

local function StepFirst()
    return { title = "Save your first variation",
        controls = {
            Text("1. Set up your character the way you want it: skills, bars, attributes, gear and champion points."),
            Text("2. Click Open Fury's Armory Toolset below (or type /farmory)."),
            Text("3. Click Save new and give it a name. That's it."),
            OpenWindow(),
            Text("A good start: one DPS variation and one Crafting variation (crafting passives on, a gear set for writs). Switching between them shows what Fury's Armory Toolset does."),
            Box(function() return A.ZeroBaseAdvice() end, "good", "Champion points"),
        } }
end

local function StepLoad()
    return { title = "Load a variation",
        controls = {
            Text("1. Pick a variation in the list."),
            Text("2. Click Load, or double-click it."),
            Text("3. A checklist opens with every step: Armory, Curse, Mundus, Champion points, Skills and bars, Gear, Attributes. Steps that are already right tick themselves. The rest run on their own."),
            Text("4. Some steps wait a few seconds, because the game makes you wait between changes. You see a countdown."),
            Box("Skills you already bought stay bought, so a swap that only moves skills on your bars is instant.", "good"),
            Text("Changed something later? Load it, change it, and click Update."),
            Text("Made a mistake? Undo puts back what you had before the last load."),
            Text("Like one a lot? Click the star at the front of its row. Favorites show in gold, at the top."),
        } }
end

local function StepStorage()
    return { title = "Keep your gear in the bank", note = NOTE_MIDDLE,
        intro = "Bag full of gear sets? Turn this on and your sets can live in the bank.",
        controls = {
            Switch("Use the bank and storage chests",
                "Loading a variation at your bank or a storage chest in your house takes its gear out, and puts the last variation's gear back in. Items only move while the bank or chest is open.",
                function() return A.Storage().on == true end, function(v) A.SetStorage(v) end),
            Text("Load away from the bank? Gear in your bag goes on, and the checklist tells you what is waiting. The next time you open the bank, a pop-up asks if you want to finish."),
            Text("Want a variation's gear to stay in your bag for fast swaps? Under the list, set Keep in to Bag."),
            Switch("Side window at the inventory",
                "A small Fury's Armory Toolset window opens next to your inventory and closes with it, so your gear sets, groups and variations are in view while you go through your bag. It does not need the bank switch above.",
                function() return A.SV().sideBag == true end,
                function(v) A.SV().sideBag = v A.BagSideListen() end),
        } }
end

local function StepSets()
    return { title = "Gear sets and groups",
        intro = "Want to swap just one set, not a whole build? Use the Gear sets tab in the window.",
        controls = {
            Text("1. Open the Gear sets tab and press New set. Pick Armor, Jewelry, Monster or Custom (any 1 to 14 slots), then pick one piece: the other slots fill in with matching pieces you own. Every character shares the same set list."),
            Text("2. Click Wear. Only that set goes on. The rest of your gear stays."),
            Text("3. The Groups tab puts several sets together under one name, like your off tank outfit. Wear puts them all on at once."),
            Text("4. A variation can use sets too: pick it and press Gear sets under the side panel. Add sets from the list, or From what I wear makes them from what you have on."),
            Text("Before anything moves, Fury's Armory Toolset counts your sets. If one would be short or over, it tells you and asks first."),
            OpenWindow(),
        } }
end

local function StepExtras()
    return { title = "Your look, quickslots and saved gear", note = NOTE_MIDDLE,
        intro = "Extras that go with each variation. All of them start turned off.",
        controls = {
            Switch("Save and put back my look",
                "Save new and Update also keep your skill styles, outfit, title, costume, mount, pet and the rest of your look. Loading the variation puts them back. Variations saved before you turn this on have no look yet: load one, put on its look, and press Update.",
                function() return A.SV().look == true end, function(v) A.SV().look = v end),
            Switch("Save and put back my quickslots",
                "Save new and Update also keep your quickslot wheel: potions, food, mementos and the rest. Loading the variation puts the same things back in the same slots. Variations saved before you turn this on have none yet: load one, set its quickslots, and press Update.",
                function() return A.SV().quick == true end, function(v) A.SV().quick = v end),
            Switch("Lock saved gear",
                "Every piece you save in a gear set or a variation gets the game's own lock, so it can't be sold, taken apart or traded by mistake. Fury's Armory Toolset never unlocks a piece: right-click it and choose Unlock when you want it free again.",
                function() return A.SV().lockSaved == true end,
                function(v) A.SV().lockSaved = v if v then A.LockSaved() end end),
            Switch("Mark saved gear in my bag and bank",
                "Saved pieces show a small violet armory icon on the corner of their picture in your bag, bank and storage chest lists.",
                function() return A.SV().markSaved == true end,
                function(v) A.SV().markSaved = v A.MarksListen() A.RefreshMarks() end),
            Text("If you have an addon that locks or marks your gear, pick only one of the two, so they don't get in each other's way."),
        } }
end

local function StepTrips()
    return { title = "Trips to the armory", note = NOTE_MIDDLE,
        intro = "When a variation needs another base, the checklist waits for you at an armory. These two switches save you clicks.",
        controls = {
            Switch("Auto load the base at the armory",
                "When a load waits for its base and you open an armory station or your armory assistant, Fury's Armory Toolset loads the armory build that holds that base. The load then carries on by itself. With no load waiting, the armory works as usual.",
                function() return A.SV().autoBase == true end,
                function(v) A.SV().autoBase = v A.AutoBaseListen() end),
            Switch("Summon my armory assistant",
                "When a load waits for an armory build and you own an armory assistant, it is called once, so you only have to talk to it. The checklist always has a Summon armory assistant button for this step too.",
                function() return A.SV().autoHelper == true end, function(v) A.SV().autoHelper = v end),
            Text("Need to be cured of Vampire or Werewolf and no armory build is Clean? The checklist opens the Crown Store at the free cure. You buy it yourself: addons never buy anything."),
        } }
end

local function StepShare()
    return { title = "Share builds and use ESO-Hub",
        controls = {
            Box("Pick a variation and click Share. Now every character on every account on this PC can load it. Each character uses its own copies of the gear. Unshare moves it back.", nil, "Shared builds"),
            Box("On ESO-Hub, click Copy to Clipboard under Addon Export. In Fury's Armory Toolset, click ESO-Hub at the top and paste it. You see what the build holds, checked against your character. Save as variation adds it. Nothing changes until you load it.", nil, "ESO-Hub builds"),
            Text("You can also send a variation the other way: Open on ESO-Hub fills in ESO-Hub's build editor (the game asks first)."),
            OpenWindow(),
        } }
end

local function StepDone()
    local function Line(on, name) return (on and "|c7CD992on|r  " or "|c8A86B0off|r  ") .. name end
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            Text(function()
                local lines = {
                    Line(A.IsOn(), "Fury's Armory Toolset"),
                    Line(A.Storage().on == true, "Gear in the bank"),
                    Line(A.SV().sideBag == true, "Side window at the inventory"),
                    Line(A.SV().look == true, "Look"),
                    Line(A.SV().quick == true, "Quickslots"),
                    Line(A.SV().lockSaved == true, "Lock saved gear"),
                    Line(A.SV().markSaved == true, "Mark saved gear"),
                    Line(A.SV().autoBase == true, "Auto load the base"),
                    Line(A.SV().autoHelper == true, "Summon my armory assistant"),
                }
                return table.concat(lines, "\n")
            end),
            Text("Want a key to open the window? Press Esc, click Controls, then click Fury's Addons. Look under Fury's Armory Toolset."),
            { type = "button", name = "Open Fury's Armory Toolset", width = "half", disabled = Off,
              tooltip = "Opens the Fury's Armory Toolset window (also /farmory).",
              func = function() walk:Hide() A.ToggleWindow() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Fury's Armory Toolset settings.",
              func = function() walk:Hide() A.OpenSettings() end },
            { type = "button", name = "Video tutorial", width = "half",
              tooltip = "Opens the video tutorial on YouTube in your web browser. The game asks first.",
              -- Close the guide first, then ask the game to open the page (the game's question stays on top).
              func = function()
                  walk:Hide()
                  zo_callLater(function() RequestOpenUnsafeURL("https://youtube.com/live/IZMRIGZ4n1k") end, 200)
              end },
        } }
end

function A.ShowWalkthrough()
    if not walk then
        walk = A.Theme.SettingsWindow(nil, {
            title = "Fury's Armory Toolset: Start here", version = A.version,
            steps = { StepWelcome(), StepBase(), StepPlan(), StepArmory(), StepFirst(), StepLoad(),
                StepStorage(), StepSets(), StepExtras(), StepTrips(), StepShare(), StepDone() },
        })
    end
    walk:Show(1)
end
