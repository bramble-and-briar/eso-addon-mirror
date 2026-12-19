-- Fury's Tank Toolset - Start here (1.0.40): a first-time walkthrough with the real switches in it
-- (LibFury). It opens with the tank page the first time on a new install; the Start here
-- button on the tank page, the settings page and /ftank start bring it back. The page it replaced
-- is still there, as "What each feature does" (last step, and /ftank guide).
--
-- 1.0.41: every choice is the user's own click. No button turns on several things at once; a few
-- switches carry a (suggested) tag, which is a word and not a color. The Battle Box is not
-- suggested: it is a lot on screen for a first-timer.
-- 2026.12.18.01: rewritten in plain words, one thing per step, and now covers every feature:
-- taunt sound, area taunt count, Timers box, combat warning (with a Test button), the
-- Qualification test and the keys in Controls > Fury's Addons.

local TT = FurysTankTools

local NOTE_FIRST = "This guide shows you every part of Tank Toolset, one step at a time. Back, Next and Skip are at the bottom. Every switch here is the real one: what you set here is set."
local NOTE_MIDDLE = "More choices for this part (size, color, single lines) are in Tank Toolset settings, in the box with the same name."
local NOTE_LAST = "You can open this guide again at any time with Start here on the tank page, or by typing /ftank start."
-- The places of the combat warning and Place on screen steps in the list in TT.ShowWalkthrough:
-- their buttons put the guide away and bring it back on the same step.
local WARN_STEP, MOVE_STEP = 7, 8
local walk

-- The same switch as on the settings page (Settings.lua keeps them by saved field): it reads and
-- writes the same saved setting. A copy, so the guide can tag it without touching the page.
local function S(field, suggested)
    local source = TT.WalkSwitch(field)
    local option = {}
    for key, value in pairs(source) do option[key] = value end
    option.suggested = suggested
    return option
end

-- A few lines of text, one description each.
local function Lines(lines)
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return controls
end

local function Add(controls, more)
    for _, control in ipairs(more) do controls[#controls + 1] = control end
    return controls
end

local function StepWelcome()
    return { title = "Welcome to Fury's Tank Toolset", note = NOTE_FIRST,
        intro = "Welcome, tank. This addon helps you keep the boss looking at you, and shows you how well you tanked.",
        controls = Lines({
            "Nothing is turned on yet. You pick what you want, one step at a time.",
            "Some switches say (suggested). Those make a good first setup. But nothing turns on unless you click it.",
            "One thing works right away with nothing turned on: the tank page. Type /ftank in chat to open it. It shows how much damage you stop with the gear you wear now.",
            "Want a key for it? Press Esc, click Controls, then click Fury's Addons. Look under Fury's Tank Toolset.",
            "Click Next to start.",
        }) }
end

local function StepCrosshair()
    return { title = "Crosshair warning", note = NOTE_MIDDLE,
        intro = "Look at an enemy. If it is in the fight but nobody has taunted it, a small icon shows next to your crosshair. When you see the icon, taunt that enemy.",
        controls = {
            S("crossOn", true),
            S("crossTankOnly", true),
            { type = "description", text = "\"Only when my group role is Tank\" keeps it quiet when you queue as damage or healer. You pick your role in the group finder." },
        } }
end

local function StepTaunts()
    return { title = "Taunt list", note = NOTE_MIDDLE,
        intro = "A small list of the enemies you taunted. Each row has a bar with the time left on your taunt. The bar turns orange when 5 seconds are left: that is your cue to taunt again.",
        controls = {
            S("listOn", true),
            S("listPriority"),
            { type = "description", text = "\"Only bosses and big adds\" leaves the small trash mobs off the list." },
            S("tauntStolenBlue"),
            { type = "description", text = "With \"Flash blue\" on, a row flashes blue and says Taken when someone else taunts that enemy off you. Red and Lost means your taunt ran out." },
            S("listAreaReady"),
            { type = "description", text = "Area taunts (like Unstoppable) can taunt up to 6 enemies at once. This puts the number of enemies ready for one in the list's title." },
        } }
end

local function StepSound()
    local soundNames, soundKeys = TT.TauntSoundChoices()
    return { title = "Taunt sound",
        intro = "A sound can play when one of your taunts has 5 seconds left. It works even with the taunt list turned off, so you can keep your eyes on the fight.",
        controls = {
            S("tauntSoundOn", true),
            { type = "dropdown", name = "Sound",
              tooltip = "Which game sound plays. Picking one plays it so you can hear it.",
              choices = soundNames, choicesValues = soundKeys,
              getFunc = function() return TT.SV().tauntSound end,
              setFunc = function(value)
                  TT.SV().tauntSound = value
                  TT.PlayTauntSound(value)
              end,
              disabled = function() return not TT.SV().tauntSoundOn end },
            { type = "button", name = "Play sound", width = "half",
              tooltip = "Plays the chosen sound once, so you can hear it.",
              func = function() TT.PlayTauntSound() end },
            { type = "description", text = "Too quiet? The sound uses the game's Interface volume: press Esc, click Settings, then Audio." },
        } }
end

local function StepMeter()
    return { title = "Tank meter", note = NOTE_MIDDLE,
        intro = "A small box with your own numbers. First turn the meter on. Then pick the parts you want in it.",
        controls = {
            S("meterOn", true),
            S("meterTankOnly", true),
            { type = "header", name = "Parts of the meter" },
            S("meterResist", true),
            { type = "description", text = "Resistances: the cap is 33,100. White means under the cap. Green means at the cap. Yellow and red mean over it: those points are wasted, so you can put them somewhere else." },
            S("meterBlock"),
            S("meterMitigation"),
            S("meterRegen"),
            { type = "description", text = "Regen turns red and says Stopped when your stamina or magicka stops coming back, for example while you block." },
        } }
end

local function StepTimers()
    return { title = "Timers box", note = NOTE_MIDDLE,
        intro = "A small box with two kinds of timers. On the boss: one bar for each debuff you put on the boss, with the time left. A red \"off\" means it dropped, so put it back up. Your sets: \"ready\" in green, or the seconds until your proc set can go off again.",
        controls = {
            S("timersOn"),
            S("timersTankOnly", true),
            { type = "description", text = "To begin with it shows only in combat. You can change that in Tank Toolset settings > Timers." },
        } }
end

local function StepWarning()
    return { title = "Combat warning", note = NOTE_MIDDLE,
        intro = "When the game gives a combat tip (Block, Dodge, Interrupt), you get a big word in the middle of the screen instead of the game's small one. It is hard to miss.",
        controls = {
            { type = "description", text = function()
                if TT.GameTipsOn() then
                    return "The game's own combat tips are on, so this can work."
                end
                return "|cFF6B86The game's own combat tips are off right now, so no warning can show.|r To turn them on: press Esc, click Settings, click Combat, and set Active Combat Tips to Always."
              end },
            S("warnOn"),
            { type = "button", name = "Test", width = "half",
              tooltip = "Puts this guide away for a moment and shows the warning with its sound, as a combat tip would. The guide comes back by itself.",
              func = function()
                  walk:Hide()
                  TT.TestWarn()
                  zo_callLater(function() walk:Show(WARN_STEP) end, 3000)
              end },
        } }
end

local function StepMove()
    return { title = "Place things on screen",
        intro = "Now put each piece where you like it. Click Move my windows. This guide steps aside, and everything you turned on shows up, unlocked.",
        controls = Add({
            { type = "button", name = "Move my windows",
              tooltip = "Puts this guide away and shows the crosshair icon, the meter, the Battle Box, the taunt list, the Timers box and the combat warning, unlocked, so you can drag them where you want them. Click Done or press Esc when you are done: they lock where they are and this guide opens again.\n(also /ftank move)",
              func = function()
                  walk:Hide()
                  TT.StartMoving(function() walk:Show(MOVE_STEP) end)
              end },
        }, Lines({
            "1. Drag each piece with the mouse.",
            "2. When you are happy, click Done or press Esc.",
            "3. Everything locks in place, and this guide comes back.",
            "Made a mess? Tank Toolset settings > Place on screen > Reset places puts them all back.",
        })) }
end

local function StepFight()
    return { title = "Numbers about the fight", note = NOTE_MIDDLE,
        intro = "Tank Toolset can keep the numbers of each fight: your taunt uptime, how much you blocked, the big hits you took, when your taunt dropped and more. You read them on the tank page (/ftank) after the fight.",
        controls = {
            S("fightOn", true),
            S("fightTankOnly", true),
            S("holdBoss"),
            { type = "description", text = "\"Hold my last boss fight\" keeps the boss fight on the page, even after you pull trash." },
            S("autoOn"),
            { type = "header", name = "Battle Box" },
            { type = "description", text = "The Battle Box shows the same kind of numbers live, during the fight. It is a lot on screen, so many tanks try it later. On a new install it shows only in boss fights." },
            S("miniOn"),
            { type = "checkbox", name = "Only in boss fights", suggested = true,
              tooltip = "The Battle Box pops up only in a boss fight, that is while the game shows a boss health bar at the top of the screen. Trash fights leave it hidden. Ticking it also ticks Only in combat (Tank Toolset settings > Battle Box).",
              getFunc = function() return TT.SV().miniCombatOnly == true and TT.SV().miniBossOnly == true end,
              setFunc = function(value)
                  if value then TT.SV().miniCombatOnly = true end
                  TT.SV().miniBossOnly = value
                  TT.RefreshMini()
              end },
            S("miniTankOnly", true),
        } }
end

local function StepTest()
    return { title = "Qualification test",
        intro = "Want to show a group you can tank? Take the test.",
        controls = Add(Lines({
            "1. Go to veteran Asylum Sanctorium, alone.",
            "2. Open the test and click Start.",
            "3. Hold the boss for 10 minutes. Keep your taunt up the whole time, and don't die.",
            "4. You get a Qualification Card: Basic, Advanced or Expert. Take a screenshot and post it in Discord. Page 2 of the card has your tank stats and a Copy for Discord button.",
            "Nothing runs until you click Start. Your best 5 cards are kept under My cards.",
        }), {
            { type = "button", name = "Open the test", width = "half",
              tooltip = "Opens the Qualification test window: what it checks before you start, the rules, and the Start button.\n(also /ftank test)",
              func = function() TT.Qualify.ShowTest() end },
            { type = "button", name = "My cards", width = "half",
              tooltip = "The list of your Qualification Cards. Click one to open it.\n(also /ftank cards)",
              func = function() TT.Qualify.ShowCards() end },
        }) }
end

local function StepRead()
    return { title = "What your screen is telling you",
        intro = "A quick list, so you know what to do when you see each thing.",
        controls = Lines({
            "1. An icon by your crosshair: that enemy is not taunted. Taunt it.",
            "2. A taunt list bar turns orange, or the taunt sound plays: 5 seconds left. Taunt again.",
            "3. A taunt list row flashes red and says Lost: your taunt ran out. Blue and Taken: someone else took it.",
            "4. A red \"off\" in the Timers box: a debuff dropped off the boss. Put it back up.",
            "5. A big word in the middle of the screen: do it now (Block, Dodge or Interrupt).",
            "6. A meter number in yellow or red: you have more than the cap. Those points are wasted.",
            "7. After the fight, type /ftank to see how it went.",
        }) }
end

local function StepDone()
    local features = {
        { "crossOn", "crosshair warning" }, { "listOn", "taunt list" }, { "tauntSoundOn", "taunt sound" },
        { "meterOn", "tank meter" }, { "timersOn", "Timers box" }, { "warnOn", "combat warning" },
        { "fightOn", "fight tracking" }, { "miniOn", "Battle Box" },
    }
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                local names = {}
                for _, feature in ipairs(features) do
                    if TT.SV()[feature[1]] then names[#names + 1] = feature[2] end
                end
                if #names == 0 then
                    return "Nothing is turned on yet, so nothing shows on screen. The tank page (/ftank) still works. Click Back to go to the switches, or turn things on later in Tank Toolset settings."
                end
                return string.format("%d of %d main features are on: %s. Nothing here needs a reload.", #names, #features, table.concat(names, ", "))
              end },
            { type = "button", name = "Open the tank page", width = "half",
              tooltip = "Opens the tank page.\n(also /ftank, or a key you set in Controls > Fury's Addons)",
              func = function() walk:Hide() TT.ShowPage() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Tank Toolset settings, where every feature has its own box with all its details.",
              func = function() walk:Hide() TT.OpenSettings() end },
            { type = "button", name = "What each feature does", width = "half",
              tooltip = "One page that explains each feature in plain words.\n(also /ftank guide)",
              func = function() walk:Hide() TT.ShowStart() end },
            { type = "button", name = "Video tutorial", width = "half",
              tooltip = "Opens the video tutorial on YouTube in your web browser. The game asks first.",
              func = function() RequestOpenUnsafeURL(TT.videoUrl) end },
            { type = "description", text = "Type /ftank help to see every chat command." },
        } }
end

function TT.ShowWalkthrough()
    TT.SV().walkthroughPending = nil
    TT.HideStart()
    if not walk then
        walk = TT.Theme.SettingsWindow(nil, {
            title = "Fury's Tank Toolset: Start here", version = TT.version,
            -- WARN_STEP and MOVE_STEP (top of the file) are the places of StepWarning and StepMove here.
            steps = { StepWelcome(), StepCrosshair(), StepTaunts(), StepSound(), StepMeter(), StepTimers(),
                StepWarning(), StepMove(), StepFight(), StepTest(), StepRead(), StepDone() },
            -- 2026.12.12.01: no onDone any more: the shared move screen always locks the pieces when it ends
        })
    end
    walk:Show(1)
end

-- The first time the tank page opens on a new install.
function TT.WalkthroughIfPending()
    if TT.SV().walkthroughPending then zo_callLater(TT.ShowWalkthrough, 200) end
end
