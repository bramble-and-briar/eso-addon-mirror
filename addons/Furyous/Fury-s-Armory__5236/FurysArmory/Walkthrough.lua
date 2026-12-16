-- Fury's Armory: Start here (2026.12.15.27), the first-time guide in LibFury's guide window.
--   Step 1 turns Fury's Armory on with your own click (Albert: "ask if you want to turn on Fury's
--   Armory and do it as the first step"). Start here in the settings, /farmory start, and /farmory
--   while it is off open it. Nothing changes without a click.
local A = FurysArmory
local walk

local NOTE_FIRST = "A quick tour: the basics only. Every detail is in Fury's Armory settings, and Start here brings this guide back."
local NOTE_LAST = "That's it. Details are in Fury's Armory settings."
local GUILD_HALL_OWNER, GUILD_HALL_HOUSE = "@Furyous", 129   -- nUber Guild Hall

local function Text(text) return { type = "description", text = text } end
-- A note in a box of its own (LibFury 2026121501; Albert: "I like the separation of thought").
-- kind: nil (blue), "warn", "good" or "accent".
local function Box(text, kind, title) return { type = "description", text = text, title = title, box = kind or true } end
local function Off() return not A.IsOn() end

local function StepWelcome()
    return { title = "Welcome to Fury's Armory", note = NOTE_FIRST,
        intro = "More builds than the armory has slots. Your armory keeps your base, and Fury's Armory keeps everything else as variations, as many as you like.",
        controls = {
            Text("It starts turned off. Turn it on to begin:"),
            { type = "checkbox", name = "Turn on Fury's Armory", suggested = true,
              tooltip = "Off, it does nothing at all: no window, no chat lines. You can turn it off again here or in Fury's Armory settings.",
              getFunc = function() return A.IsOn() end,
              setFunc = function(v) A.SetOn(v) if walk then walk:Refresh() end end },
        } }
end

local function StepBase()
    return { title = "Base and variations",
        controls = {
            Box("What only the armory can change: your curse (Clean, Vampire or Werewolf) and your mundus. Save every base with no champion points spent: Fury's Armory puts them on the stars each variation needs, for free.", nil, "Base"),
            Box("Everything else: skills and morphs, all your bars (werewolf bar too), attributes, gear, champion points and the champion bar.", nil, "Variation"),
            Text("Changing a variation is free and done for you. Changing base takes a trip to an armory: your armory assistant, or an armory station in a guild hall or a house."),
            Box("Don't worry about getting anything wrong: all of this can be changed later for free.", "good"),
        } }
end

-- Which plan fits your armory slots: 1 easy, 2 mid, 3 top.
local function Tier()
    local slots = GetNumUnlockedArmoryBuilds()
    if slots <= 2 then return 1 elseif slots <= 7 then return 2 end
    return 3
end

local function StepPlan()
    return { title = "Take the simple path",
        controls = {
            Text("Pick one base and stay on it. Most players never need a second one. You can always change later."),
            Text(function()
                local slots = GetNumUnlockedArmoryBuilds()
                return zo_strformat("|cFFC857You have <<1>> armory <<2>>.|r Your plan is marked in yellow.", slots, slots == 1 and "slot" or "slots")
            end),
            Box("One slot for your main base, one for a second curse if you use one (for example Vampire DPS and Werewolf DPS or PvP).", function() return Tier() == 1 and "warn" or true end, "Easy plan, 2 slots"),
            Box("Each role you play on Vampire, plus Werewolf for DPS or PvP.", function() return Tier() == 2 and "warn" or true end, "Mid plan, about 6 slots"),
            Box("Everything in the mid plan, plus a second mundus where you want one.", function() return Tier() == 3 and "warn" or true end, "Top plan, 9 or 10 slots"),
            Text("The first two slots are free. More slots have to be bought in the Crown Store."),
            Text("Spare slots hold your Clean base too. The free Crown Store cure and a mundus stone are only for when slots run out. Bases in the window shows what you need."),
            Box("Use the armory station in a guild hall, for example the nUber Guild Hall, or get the Armory Station free in the Crown Store and place it in any of your homes. Don't have a home? The quest Room to Spare gives you a free inn room: Felande Demarie, in your alliance's capital (Vulkhel Guard, Daggerfall or Ebonheart, among others).", "accent", "No armory yet?"),
            { type = "button", name = "Travel to nUber Guild Hall", width = "half",
              tooltip = "Travels to Fury's guild hall. It has an armory station and every mundus stone.",
              func = function() JumpToSpecificHouse(GUILD_HALL_OWNER, GUILD_HALL_HOUSE) end },
        } }
end

local function StepArmory()
    return { title = "Already using the armory?",
        controls = {
            Text("You lose nothing. Two buttons get you started (turn Fury's Armory on in step 1 first):"),
            { type = "button", name = "Back up armory", width = "half", disabled = Off,
              tooltip = "A written copy of every armory build. Your first copy is kept for good.",
              func = function() A.BackupArmory() end },
            { type = "button", name = "From armory", width = "half", disabled = Off,
              tooltip = "One variation from each armory build. Empty armory slots make one variation called Blank.",
              func = function() A.ConfirmArmoryToVariations() end },
            Box("Putting a build back into the armory is up to you: the game doesn't let addons save armory builds. Set it up by hand from the copy, then press Save at the armory.", "warn", "Restoring is by hand"),
            Box("The armory doesn't tell addons which passives a build bought, so load each slot at the armory once and Fury's Armory keeps a full copy by itself. Empty armory slots make one variation called Blank, not one each.", nil, "From armory"),
            Box("Loading a blank armory build at the armory resets everything on that character: mundus, curse, attributes, skills, gear, everything.", "warn", "Careful"),
            Text("No armory builds yet? Go on to the next step."),
        } }
end

local function StepFirst()
    return { title = "Make your first variations", note = "Intro only: the window explains every button.",
        controls = {
            Text("Set your skills, bars, attributes, gear and champion points the way you want. Open Fury's Armory (/farmory), click Save new and give it a name."),
            Text("A good start: a DPS variation and a Crafting one (crafting passives on, a gear set for writs). Switching between them shows what Fury's Armory does."),
            Box(function() return A.ZeroBaseAdvice() end, "good", "Champion points"),
        } }
end

local function StepSwitch()
    return { title = "Switch", note = NOTE_LAST,
        controls = {
            Text("Pick a variation and click Load (or double-click it). A checklist opens with every step: steps already right tick themselves, and the rest run on their own with a countdown where the game makes you wait."),
            Text("Skills you already bought stay bought, so swaps between variations that use them are instant."),
            Text("Changed something later? Load it, adjust, and press Update."),
            { type = "button", name = "Open Fury's Armory", width = "half", disabled = Off,
              tooltip = "Opens the Fury's Armory window (also /farmory).",
              func = function() walk:Hide() A.ToggleWindow() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Fury's Armory settings.",
              func = function() walk:Hide() A.OpenSettings() end },
        } }
end

function A.ShowWalkthrough()
    if not walk then
        walk = A.Theme.SettingsWindow(nil, {
            title = "Fury's Armory: Start here", version = A.version,
            steps = { StepWelcome(), StepBase(), StepPlan(), StepArmory(), StepFirst(), StepSwitch() },
        })
    end
    walk:Show(1)
end
