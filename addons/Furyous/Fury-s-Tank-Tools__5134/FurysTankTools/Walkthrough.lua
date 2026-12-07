-- Fury's Tank Tools - Start here (1.0.40): a first-time walkthrough with the real switches in it
-- (LibFury). It opens with the tank page the first time on a new install; the Start here
-- button on the tank page, the settings page and /ftank start bring it back. The page it replaced
-- is still there, as "What each feature does" (last step, and /ftank guide).
--
-- 1.0.41: every choice is the user's own click. No button turns on several things at once; a few
-- switches carry a (suggested) tag, which is a word and not a color. The Battle Box is not
-- suggested: it is a lot on screen for a first-timer. New "How to use it" step, the last step
-- names what is on, and Move them turns itself off when the guide closes.

local TT = FurysTankTools

local NOTE_FIRST = "This is a short guide to get you started. Every choice here is also in Tank Tools settings, where you'll find all the details."
local NOTE_BOXES = "Only the main switches are here. Single lines, sizes and when each box shows are in Tank Tools settings > Tank meter."
local NOTE_LAST = "This guide only covered the basics. Everything else is in Tank Tools settings."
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

local function StepWarning()
    return { title = "Welcome to Fury's Tank Tools", note = NOTE_FIRST,
        intro = "Welcome, tank. Let's keep the boss looking at you. Nothing is switched on yet. Pick what you want, step by step. The switches tagged suggested are a good first setup, but every choice is yours: nothing turns on unless you click it.",
        controls = {
            { type = "header", name = "Crosshair warning" },
            { type = "description", text = "An icon near your crosshair when the enemy you are looking at is in the fight but nobody has taunted it." },
            S("crossOn", true),
            S("crossTankOnly", true),
            { type = "description", text = "Shape, size and color: Tank Tools settings > Crosshair warning." },
        } }
end

local function StepTaunts()
    return { title = "Taunt list",
        intro = "One row per mob you taunted, with the time left on your taunt, its taunt counter and immunity.",
        controls = {
            S("listOn", true),
            S("listPriority"),
            S("tauntSoundOn"),
            S("tauntStolenBlue"),
        } }
end

local function StepMeter()
    return { title = "Tank meter", note = NOTE_BOXES,
        intro = "A small box with your own numbers: resistances, block and regen against the caps.",
        controls = {
            S("meterOn", true),
            S("meterTankOnly", true),
            S("meterResist"), S("meterBlock"), S("meterRegen"),
            { type = "header", name = "Place on screen" },
            { type = "checkbox", name = "Move them",
              tooltip = "Shows the crosshair icon, the meter, the Battle Box and the taunt list all the time so you can drag them with the mouse. Turn it off to lock them in place. The guide locks them again when it closes.\n(also /ftank move)",
              getFunc = function() return TT.SV().moving end,
              setFunc = function(value) if TT.SV().moving ~= value then TT.ToggleMove() end end },
            { type = "description", text = "Drag the pieces where you want them. The guide locks them again when it closes." },
        } }
end

local function StepFight()
    return { title = "Numbers about the fight",
        intro = "The tank page (/ftank) shows your mitigation, the caps and your buffs with nothing turned on. Fight tracking adds the numbers of your last fight to it. The Battle Box shows them live.",
        controls = {
            { type = "header", name = "Tank page" },
            S("fightOn", true),
            S("fightTankOnly", true),
            S("holdBoss"),
            S("autoOn"),
            { type = "header", name = "Battle Box" },
            { type = "description", text = "A box of live fight numbers that pops up when a fight starts. It is a lot on screen, so get used to the rest first and try it later. On a new install it starts set to boss fights only, and only while your role is Tank." },
            S("miniOn"),
            { type = "checkbox", name = "Only in boss fights", suggested = true,
              tooltip = "The Battle Box pops up only in a boss fight, that is while the game shows a boss health bar at the top of the screen. Trash fights leave it hidden. Ticking it also ticks Only in combat (Tank Tools settings > Battle Box).",
              getFunc = function() return TT.SV().miniCombatOnly == true and TT.SV().miniBossOnly == true end,
              setFunc = function(value)
                  if value then TT.SV().miniCombatOnly = true end
                  TT.SV().miniBossOnly = value
                  TT.RefreshMini()
              end },
            S("miniTankOnly", true),
        } }
end

local function StepUse()
    local lines = {
        "1. An icon by your crosshair: that enemy is in the fight and nobody has taunted it. Taunt it.",
        "2. A taunt list bar turns orange: five seconds left. Taunt again.",
        "3. Resistances on the meter: white under the cap, green at the cap, yellow over it and red far over it (wasted stats).",
        "4. /ftank opens the tank page with your numbers and, with fight tracking on, your last fight.",
        "5. /ftank move lets you drag everything; the same command locks it again.",
    }
    local controls = {}
    for _, line in ipairs(lines) do controls[#controls + 1] = { type = "description", text = line } end
    return { title = "How to use it", intro = "What the things on your screen are telling you.", controls = controls }
end

local function StepDone()
    local features = {
        { "crossOn", "crosshair warning" }, { "listOn", "taunt list" }, { "tauntSoundOn", "taunt sound" },
        { "meterOn", "tank meter" }, { "fightOn", "fight tracking" }, { "miniOn", "Battle Box" },
    }
    return { title = "You're set", note = NOTE_LAST,
        controls = {
            { type = "description", text = function()
                local names = {}
                for _, feature in ipairs(features) do
                    if TT.SV()[feature[1]] then names[#names + 1] = feature[2] end
                end
                if #names == 0 then
                    return "Nothing is turned on yet, so nothing shows on screen. The tank page (/ftank) still works. Back takes you to the switches, or pick features later in Tank Tools settings."
                end
                return string.format("%d of %d main features on: %s. Nothing here needs a reload.", #names, #features, table.concat(names, ", "))
              end },
            { type = "button", name = "Open the tank page", width = "half",
              tooltip = "Opens the tank page.\n(also /ftank, or a key you bind)",
              func = function() walk:Hide() TT.ShowPage() end },
            { type = "button", name = "Open settings", width = "half",
              tooltip = "Opens Tank Tools settings, where every feature has its own box with all its details.",
              func = function() walk:Hide() TT.OpenSettings() end },
            { type = "button", name = "What each feature does", width = "half",
              tooltip = "One page that explains each feature in plain words.\n(also /ftank guide)",
              func = function() walk:Hide() TT.ShowStart() end },
            { type = "button", name = "Video tutorial", width = "half",
              tooltip = "Opens the video tutorial on YouTube in your web browser. The game asks first.",
              func = function() RequestOpenUnsafeURL(TT.videoUrl) end },
            { type = "description", text = "Start here, in the tank page's title bar, brings this guide back at any time (also /ftank start)." },
            { type = "description", title = "Thanks", text = "Tank Tools takes its ideas from Branddi's Taunt Helper by Branddi, Dryzler's Taunt Helper by dryzler, Meterskull by bibik92, Resist-O-Meter by Complicative and Combat Metrics by Solinur. It is written from scratch: no code, art or data was copied from them." },
        } }
end

function TT.ShowWalkthrough()
    TT.SV().walkthroughPending = nil
    TT.HideStart()
    if not walk then
        walk = TT.Theme.SettingsWindow(nil, {
            title = "Fury's Tank Tools: Start here", version = TT.version,
            steps = { StepWarning(), StepTaunts(), StepMeter(), StepFight(), StepUse(), StepDone() },
            -- 1.0.41: the pieces don't stay unlocked and always showing after the guide.
            onDone = function()
                if TT.SV().moving then TT.ToggleMove() end
            end,
        })
    end
    walk:Show(1)
end

-- The first time the tank page opens on a new install.
function TT.WalkthroughIfPending()
    if TT.SV().walkthroughPending then zo_callLater(TT.ShowWalkthrough, 200) end
end
