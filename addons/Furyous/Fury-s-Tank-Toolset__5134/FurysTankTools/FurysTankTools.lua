-- Fury's Tank Toolset
-- Tools for tanks, each one a switch on the settings page. Every switch starts turned off, so
-- the addon does nothing until you pick what you want.
--
-- Features so far:
--   Crosshair.lua  a warning on the crosshair when your target isn't taunted
--   Meter.lua      a small meter: resistances (with the cap), block, stamina and magicka regen
--   Taunts.lua     a list of the mobs you taunted, with time left, taunt counter and immunity
--   Mini.lua       a small box with live fight numbers
--   MissedBlocks.lua  counts the big hits you took without blocking
--   FightDetails.lua  the deeper fight tables and graph on the tank page
--   Page.lua       the tank page: mitigation, caps, effective health, buffs, fight summary
--   Timers.lua     time left on your debuffs on the boss, and your proc sets' cooldowns
--   Warn.lua       a big Block / Dodge / Interrupt word when the game gives that combat tip

FurysTankTools = {}
local TT = FurysTankTools

TT.name    = "FurysTankTools"
TT.title   = "Fury's Tank Toolset"
TT.version = "2026.12.18.02"

-- Everything a new install starts with. Every feature is off.
local defaults = {
    welcomed = false,          -- the one-time welcome line was shown
    moving = false,            -- the crosshair icon and the meter can be dragged (not saved on purpose: see OnAddOnLoaded)

    -- Crosshair warning
    crossOn = false,           -- show the warning when your target isn't taunted
    crossTankOnly = false,     -- only while your group role is Tank
    crossShape = "shield",     -- "shield", "warning" or "square"
    crossSize = 40,
    crossColor = { 1, 0.25, 0.3, 1 },
    crossX = 0, crossY = -70,  -- offset from the middle of the screen

    -- Meter
    meterResist = false,       -- physical and spell resistance, colored against the cap
    meterExtra = false,        -- max health and critical resistance
    meterInventory = false,    -- also show the meter on the inventory screen
    meterBlock = false,        -- block mitigation and block cost
    meterMitigation = false,   -- damage stopped and the 100k hit, not blocking / blocking
    meterRegen = false,        -- stamina and magicka regen, red at 0
    meterWatchBar = false,     -- also call regen stopped when the bar isn't filling
    meterHide = {},            -- lines turned off one by one (key = true), inside the parts that are on
    meterCombatOnly = false,   -- hide the meter outside combat
    meterTankOnly = false,     -- show the meter only while your group role is Tank
    meterBg = true,            -- dark background behind the meter
    meterScale = 100,
    meterX = 0, meterY = 200,  -- offset from the middle of the screen

    -- Taunt list
    listOn = false,            -- one row per mob you taunted
    listPriority = false,      -- only bosses and big adds
    listMax = 6,               -- most rows shown
    tauntStolenBlue = false,   -- 1.0.15: a taunt another tank took flashes blue ("Taken") instead of red
    listAreaReady = false,     -- 2026.12.17.02: "N ready for area taunt" in the list's title
    tauntIdsLearned = {},      -- 2026.12.17.02: taunt effect ids learned in game (area taunts)
    tauntSoundOn = false,      -- a sound when one of your taunts has 5 seconds left
    tauntSound = "DUEL_BOUNDARY_WARNING",   -- which game sound (a key of the game's SOUNDS list)
    listX = -560, listY = -60, -- top left corner, from the middle of the screen

    -- Battle Box
    miniOn = false,            -- the small box with live fight numbers
    miniHide = {},             -- Battle Box lines turned off one by one (key = true)
    miniDebuffs = false,       -- debuff uptimes on your target in the Battle Box
    miniCombatOnly = false,    -- hide it outside combat
    miniBossOnly = false,      -- with miniCombatOnly: only in boss fights
    miniTankOnly = false,      -- show it only while your group role is Tank
    miniMissed = false,        -- the missed-blocks line in the Battle Box

    -- Timers box (2026.12.17.01)
    timersOn = false,          -- the box
    timersBoss = true,         -- part: your debuffs on the boss, and Off Balance
    timersSets = true,         -- part: your proc sets' cooldowns
    timersCombatOnly = true,   -- only in combat
    timersTankOnly = false,    -- only while your group role is Tank
    timersScale = 100,
    timersX = -560, timersY = 140,   -- top left corner, from the middle of the screen

    -- Combat warning (2026.12.17.01)
    warnOn = false,            -- a big word when the game gives a combat tip
    warnSize = 100,            -- %
    warnSound = "ACTIVE_COMBAT_TIP_SHOWN",   -- a key of the game's SOUNDS list, or "none"
    warnTimes = 1,             -- how many times the sound plays (1-3)
    warnX = 0, warnY = 120,    -- middle, from the middle of the screen

    -- After a fight (for the meter and the Battle Box when they show only in combat)
    afterFight = "hide",       -- "hide" right away, "minutes" for afterMinutes, "click" until closed
    afterMinutes = 3,

    -- Missed blocks
    missPercent = 30,          -- a hit counts as big above this % of max health (set at fight start)
    miniScale = 100,
    miniX = 300, miniY = 200,  -- offset from the middle of the screen

    -- Tank page
    pagePinned = false,        -- the page stays on the game screen instead of opening like a menu
    fightOn = false,           -- track fights for the page (last target's debuffs, taunt summary)
    fightTankOnly = false,     -- track fights only while your group role is Tank
    fightOffPvP = false,       -- no fight tracking in Cyrodil, Imperial City and battlegrounds
    namesAs = "account",       -- players on the tank page by "account" (@name, 1.0.22 default) or "character"

    -- Fights on the tank page (saving is by hand with the Save button)
    fights = {},               -- fights saved by hand, newest first (up to 50, kept until deleted)
    holdBoss = false,          -- hold the last boss fight until the next one
    -- lastBoss: that fight (nil until there is one)
    autoOn = false,            -- also keep the last few fights
    autoBossOnly = true,       -- ... only boss fights (false: all fights)
    autoMax = 10,              -- how many
    autoMinSeconds = 15,       -- leave out fights shorter than this (all fights)
    autoFights = {},           -- those fights, newest first
    -- compare: the numbers saved with "Save for compare" (nil until saved)
}

local sv
-- The saved file's main table: the settings every character shares. A character that picked
-- "This character only" has its own copy in shared.charSettings[character id], and sv is that
-- copy; otherwise sv is this table.
local shared

function TT.SV()
    return sv
end

------------------------------------------------------------------------------
-- All characters or this character only. The choice is made per character. A change reloads the
-- UI (after a confirm pop-up), so every part of the addon picks up the other settings.
------------------------------------------------------------------------------
-- Keys that are not settings: the per-character copies themselves, the saved-file version, and
-- "moving" (never saved on purpose).
local NOT_COPIED = { charSettings = true, version = true, dataVersion = true, moving = true }

local function DeepCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = DeepCopy(inner) end
    return copy
end

-- A copy of every setting in `source` (places, switches, saved fights, everything).
local function CopySettings(source)
    local copy = {}
    for key, value in pairs(source) do
        if not NOT_COPIED[key] then copy[key] = DeepCopy(value) end
    end
    return copy
end

function TT.IsPerCharacter()
    return sv ~= shared
end

local function RefreshSettingsPanel()
    CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", TT.settingsPanel)
end

-- perChar true: this character gets its own copy, starting from the shared settings.
-- perChar false: this character goes back to the shared settings; its own copy is removed.
function TT.SetPerCharacter(perChar)
    if perChar == nil or perChar == TT.IsPerCharacter() then
        RefreshSettingsPanel()
        return
    end
    local id = GetCurrentCharacterId()
    if perChar then
        TT.Theme.Confirm("This character only",
            "This character gets its own Tank Toolset settings. They start as a copy of the settings all your characters share now (places, switches and saved fights), and changes here won't touch your other characters.\n\nThe UI reloads to switch.",
            "Switch and reload",
            function()
                shared.charSettings = shared.charSettings or {}
                shared.charSettings[id] = CopySettings(shared)
                ReloadUI("ingame")
            end,
            RefreshSettingsPanel)
    else
        TT.Theme.Confirm("All characters",
            "This character goes back to the settings all your characters share. Its own settings (places, switches and saved fights) are removed. To keep them for every character, cancel and use \"Copy to all characters\" first.\n\nThe UI reloads to switch.",
            "Switch and reload",
            function()
                if shared.charSettings then
                    shared.charSettings[id] = nil
                    if next(shared.charSettings) == nil then shared.charSettings = nil end
                end
                ReloadUI("ingame")
            end,
            RefreshSettingsPanel)
    end
end

-- This character's own settings become the shared settings too. Characters on the shared
-- settings get them at their next login or reload; characters with their own keep theirs.
function TT.CopyToAllCharacters()
    if not TT.IsPerCharacter() then return end
    TT.Theme.Confirm("Copy to all characters",
        "Your characters that use the shared settings get this character's settings (places, switches and saved fights) at their next login or reload. Their current shared settings are replaced. Characters with their own settings keep theirs, and this character keeps its own.",
        "Copy",
        function()
            for key in pairs(shared) do
                if not NOT_COPIED[key] and sv[key] == nil then shared[key] = nil end
            end
            for key, value in pairs(CopySettings(sv)) do shared[key] = value end
            TT.Msg("Copied. Your characters on the shared settings get these at their next login or reload.")
        end)
end

function TT.Msg(text)
    TT.Theme.Chat(text)
end
local Say = TT.Msg

------------------------------------------------------------------------------
-- Moving the crosshair icon, the meter, the Battle Box and the taunt list. While moving, all show
-- all the time so you can drag them; nothing is saved about it, so a reload always starts locked.
-- 2026.12.12.01: one shared "Move my windows" screen for every Fury addon (LibFury), so these
-- unlock together with the windows of your other Fury addons. Done or Esc locks them.
------------------------------------------------------------------------------
function TT.SetMoving(on)
    sv.moving = on
    TT.RefreshCrosshair()
    TT.RefreshMeter()
    TT.RefreshTaunts()
    TT.RefreshMini()
    TT.RefreshTimers()
    TT.RefreshWarn()
end

-- back: what runs after Done or Esc (the settings button reopens the settings)
function TT.StartMoving(back)
    TT.Theme.StartMoving(back)
end

-- /ftank move and the key: start the move screen, or end it (as Done does)
function TT.ToggleMove()
    if TT.Theme.IsMoving() then
        TT.Theme.StopMoving()
    else
        TT.StartMoving()
    end
end

function TT.ResetPlaces()
    sv.crossX, sv.crossY = defaults.crossX, defaults.crossY
    sv.meterX, sv.meterY = defaults.meterX, defaults.meterY
    sv.listX, sv.listY = defaults.listX, defaults.listY
    TT.RefreshCrosshair()
    TT.RefreshMeter()
    sv.miniX, sv.miniY = defaults.miniX, defaults.miniY
    sv.timersX, sv.timersY = defaults.timersX, defaults.timersY
    sv.warnX, sv.warnY = defaults.warnX, defaults.warnY
    TT.RefreshTaunts()
    TT.RefreshMini()
    TT.RefreshTimers()
    TT.RefreshWarn()
    Say("The crosshair icon, the meter, the Battle Box, the taunt list, the Timers box and the combat warning are back in their first places.")
end

------------------------------------------------------------------------------
-- After a fight: the meter and the Battle Box (when set to show only in combat) can stay up for a
-- few minutes after the fight, or until you close them. A new fight always brings them back.
------------------------------------------------------------------------------
local held = false        -- the boxes stay up although the fight is over
local holdToken = 0       -- makes an older timer do nothing

function TT.BoxesHeld()
    return held
end

local function RefreshBoxes()
    TT.RefreshMeter()
    TT.RefreshMini()
end

function TT.CloseBoxes()
    if not held then return end
    held = false
    holdToken = holdToken + 1
    RefreshBoxes()
end

local function OnBoxesCombat(_, inCombat)
    holdToken = holdToken + 1
    if inCombat or sv.afterFight == "hide" then
        held = false
    else
        held = true
        if sv.afterFight == "minutes" then
            local token = holdToken
            zo_callLater(function()
                if token == holdToken and held then
                    held = false
                    RefreshBoxes()
                end
            end, sv.afterMinutes * 60000)
        end
    end
    RefreshBoxes()
end

-- 1.0.27: this only listens while it can matter: the meter or the Battle Box is on and set to
-- show only in combat. Before, it listened at every fight start and end with everything off.
local afterFightOn = false
function TT.WatchAfterFight()
    local want = (TT.MeterPartsOn() and sv.meterCombatOnly) or (sv.miniOn and sv.miniCombatOnly)
    want = want == true
    if want == afterFightOn then return end
    afterFightOn = want
    if want then
        EVENT_MANAGER:RegisterForEvent(TT.name .. "AfterFight", EVENT_PLAYER_COMBAT_STATE, OnBoxesCombat)
    else
        EVENT_MANAGER:UnregisterForEvent(TT.name .. "AfterFight", EVENT_PLAYER_COMBAT_STATE)
        held = false
        holdToken = holdToken + 1
    end
end

-- A small X just above a box's top right corner. It shows only while the box is staying up after
-- a fight. Clicking it puts the meter and the Battle Box away until the next fight.
function TT.AddCloseX(box, name)
    local x = WINDOW_MANAGER:CreateControl(name, box, CT_LABEL)
    x:SetFont("$(ANTIQUE_FONT)|16|soft-shadow-thin")
    x:SetText("X")
    x:SetColor(TT.Theme.VIOLET:UnpackRGBA())
    x:SetAnchor(BOTTOMRIGHT, box, TOPRIGHT, -2, -1)
    x:SetMouseEnabled(true)
    x:SetHidden(true)
    x:SetHandler("OnMouseUp", function(_, button, upInside)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT then TT.CloseBoxes() end
    end)
    TT.Theme.Tip(x, "Put the meter and the Battle Box away until your next fight. Press the mouse-cursor key to click it, or use /ftank close or its key.")
    return x
end

-- Whether that X shows now.
function TT.CloseXShown()
    return held and not sv.moving and not IsUnitInCombat("player")
end

------------------------------------------------------------------------------
-- Start here: the one window of this addon. Its title carries the version and its gear opens
-- the settings.
------------------------------------------------------------------------------
local START_INTRO = "Tools for tanks. Everything starts turned off: the addon does nothing until you turn a feature on in the settings (the gear at the top right of this page). Type /ftank for the tank page. New here? The Video tutorial button at the top shows how everything works."

-- 1.0.12: the intro video, opened from the Video tutorial button in this page's title row.
local VIDEO_URL = "https://youtube.com/live/JoKIYP2f_t8"
TT.videoUrl = VIDEO_URL   -- 1.0.40: the Start here walkthrough has the button too

local START_SECTIONS = {
    { title = "1. Turn on what you want",
      lines = {
          "Click the gear at the top right, or open Settings > Addons > Fury's Tank Toolset.",
          "Each feature has its own box in the settings: click its name to open it. Inside, what it shows comes first, then when it shows, then how it looks. Every switch has a hover tip that says what it does.",
          "To place the crosshair icon, the meter, the Battle Box, the taunt list, the Timers box and the combat warning, click Move my windows in the settings (or type /ftank move), drag them, then click Done or press Esc. Windows of your other Fury addons unlock with them.",
          "Settings are shared by all your characters at first. Under \"Characters\" at the top of the settings you can give one character its own settings instead; it starts with a copy of the shared ones.",
      } },
    { title = "2. Crosshair warning",
      lines = {
          "An icon shows near your crosshair when the enemy you are looking at is in the fight (aggroed on anyone: you, a healer, a damage dealer) but not taunted. Taunt it, and the icon goes away. Mobs that are not fighting yet show nothing.",
          "The game doesn't tell addons who a mob is attacking, so a mob counts as in the fight when the game says it is in combat or when it has lost health.",
          "A mob that another tank has taunted counts as taunted, so you won't steal their taunt. A mob that can't be taunted right now (taunt immune) shows no icon either.",
          "Players, friendly characters and dead mobs never show it.",
          "The settings let you pick the shape, size and color, and show it only while your group role is Tank.",
      } },
    { title = "3. Tank meter",
      lines = {
          "A small box with the numbers a tank cares about. Turn on the parts you want: resistances, block, regen. Each part's lines sit right under its switch in Tank Toolset settings > Tank meter, so you can also turn single lines off.",
          "Resistances: physical and spell resistance. The cap is 33,100 (50% less damage). Under the cap the number is white, at the cap green, a little over it yellow and far over it red: stats past the cap are wasted and could go somewhere else.",
          "Block: how much damage your block stops (green at the 90% cap, red past it), and what a block costs.",
          "Mitigation: how much of a physical and of a spell hit you stop, and what a 100k hit becomes. The first number is not blocking, the second blocking (the same numbers as the tank page).",
          "Health and crit resistance: your maximum health and your critical resistance.",
          "\"Show it in the inventory too\": the meter also shows while your inventory is open, so you see the numbers change as you swap gear.",
          "With Fury's Command Center installed, a \"Resist over cap\" tile lights up (out of combat) when a resistance is more than 1,000 past the cap: a quick gear check before a dungeon.",
          "Regen: your stamina and magicka regen in combat. When a regen stops (for example the resource you block with), its line turns red and says Stopped.",
          "\"Also watch the bar\": the line also turns red when that bar isn't filling while it isn't full (sprinting, sneaking, rolling). It takes about two seconds to notice.",
      } },
    { title = "4. Taunt list",
      lines = {
          "One row for each mob you taunted. The bar shows the time left on your taunt; it turns orange in the last 5 seconds.",
          "When your taunt drops (it runs out, or another taunt or a mechanic takes it away), the row flashes red and says Lost for 3 seconds, then goes away. With \"Flash blue when my taunt is taken\" on, a taunt another tank took from you flashes blue and says Taken instead, so you can tell it from one that ran out. Dead mobs leave the list at once, and the list empties when the fight ends.",
          "x3 is the mob's taunt counter: how many times it was taunted recently. When the counter is full the mob becomes taunt immune; the row then says Immune and how long. Taunting it then is wasted. One tank adds only one to the counter, so it fills when two tanks (or more) taunt the same mob.",
          "Sound: with \"Sound when a taunt has 5 seconds left\" on, a sound plays once when one of your taunts on a living mob gets to 5 seconds (when its bar turns orange), so you can re-taunt without watching the list. Pick the sound in the settings; picking one plays it. It works with the list hidden too.",
          "\"Count mobs ready for an area taunt\" (Update 52) adds to the list's title how many of your mobs an area taunt would take now: no taunt, or 5 seconds or less left, and not immune. Those are the orange, red and blue rows. Area taunts themselves are counted like any taunt.",
          "\"Only bosses and big adds\" leaves out the small trash. A mob's size is read when you taunt it while looking at it, or from the boss bar.",
      } },
    { title = "5. Battle Box",
      lines = {
          "A small box of its own with live numbers about the fight you are in (the meter shows your stats; this box shows the fight): how long the fight has gone on, taunt uptime (all the mobs you taunted together), how much of the fight you held block, your average health, stamina and magicka (and how long each was under 25%), damage taken and healing in (this fight, and per second over the last 5 seconds), what the damage would have been with only your resistances (no block, Protection, champion stars or shields) and how much your active mitigation saved, damage your shields soaked up, how many enemy hits you blocked of all the hits on you, and the biggest hit.",
          "Two optional lines: debuff uptime on your target (Major Breach, Minor Breach, Minor Vulnerability, Off Balance; from anyone in your group) and missed blocks.",
          "The numbers start over when a new fight starts, and the last fight's numbers stay until then. Hover a line for what it means.",
          "Turn it on in Tank Toolset settings > Battle Box; place it with Move my windows (Tank Toolset settings > Place on screen, or /ftank move). Its lines sit right under its switch, so you can turn each line on or off. It can show only in combat (or only in boss fights), or only while your group role is Tank.",
          "When the meter or the Battle Box shows only in combat, \"After a fight\" in the settings can keep them up for a few minutes after the fight, or until you close them with the small X above them (press the mouse-cursor key to click it), /ftank close or its key. A new fight always brings them back.",
      } },
    { title = "6. Missed blocks",
      lines = {
          "A line in the Battle Box that counts the big hits you took without blocking in this fight, with the damage of the last one. It turns red for 2 seconds after each miss. Hover it for the last few hits you missed.",
          "The game doesn't mark which attacks are heavy, so you pick what counts as big, as a share of your max health (30% at first): a hit counts when you took more than that from it. The number is worked out when a fight starts, from your max health then, and stays the same for the whole fight. Set the % under Missed blocks in the settings, a little under what the boss's heavy attacks do to you.",
          "A hit that lands while you hold block is unblockable, so it doesn't count, unless you have blocked that same attack before: then your block came too late, and it counts as a late block. The hit that kills you always counts. Damage over time doesn't count. The count starts over when a fight starts; the tank page shows it under Your last fight.",
          "Turn it on with \"Missed blocks in the Battle Box\" under Battle Box. It is not on the Tank meter: the meter shows only your own stats.",
      } },
    { title = "7. Tank page",
      lines = {
          "Type /ftank (or click Fury's Tank Toolset in the Fury sidebar) for the tank page. It shows what the gear you wear right now gives you, and updates live while it is open.",
          "Your numbers and the caps: physical and spell resistance (cap 33,100 = 50% less damage), block mitigation (cap 90%), critical resistance (no cap, it only matters in PvP) and max health. Anything past a cap is marked wasted.",
          "Damage you take: how much of a physical and of a spell hit you stop, not blocking and blocking, and what a 100,000 hit becomes. It counts resistance, block, Major/Minor Protection and your defensive champion stars (Hardy, Elemental Aegis, Ironclad, Duelist's Rebuff, Preparation; a slottable star only while slotted). Class and armor passives and sets that cut damage some other way are not in it.",
          "Champion points (defense): your defensive stars with their points, whether they are slotted, and whether they are in the numbers above. Hover a star for the game's own text.",
          "Effective health: how big a hit you could take from full health. Block sustain: block cost, and how many hits a full stamina or magicka bar can block.",
          "Your defensive buffs: Resolve, Protection and Evasion. The name is bright while it is up; with \"Track fights for the page\" on, the number is how much of the fight it was up.",
          "With \"Track fights for the page\" on in the settings: the uptime of the debuffs on your target (Breach, Vulnerability, Maim, Off Balance and more; read from the boss, or the enemy under your crosshair when there is no boss) and everything about your last fight: every number the Battle Box can show (also the lines you turned off or with the Battle Box off), the missed blocks, and for each mob you taunted how much of the time your taunt was up, how often it dropped and how often it went immune. Keep your screen clear and come here for the details.",
          "Pin (top right of the page): the page stays on screen while you play, like the meter, so you can move and look around; press the mouse-cursor key to click or scroll it; the X or /ftank closes it. Unpin to make it open like a menu again.",
          "\"Only track fights when my role is Tank\": fights are tracked only while the role you picked in the group finder is Tank, so fights you play as damage or healer don't replace your last tank fight on the page and in the Battle Box.",
          "Fight details (with \"Track fights for the page\" on), under Your last fight: a graph of your health, stamina, magicka, the boss's health and the damage you took; your hits split into normal, critical, blocked, over time and shielded; damage by attack (how many of each you blocked) and by enemy; the big hits; your deaths and the last hit before each; who healed you; stamina and magicka spent and got back; taunts a minute and the skills you cast; how often you were stunned or knocked down and broke free, and the synergies you took; whether the boss died or it was a wipe; your sets' own effects (read from your gear) on the boss, on you and on your group; and the Major and Minor buffs on your group.",
          "Name gives a saved fight a name. Post puts a short summary in your chat box (group chat in a group); nothing is sent until you press Enter.",
          "Saving fights: under Your last fight, Save keeps the fight for good (up to 50; they stay until you delete them). The Fight drop-down picks which fight to look at; each shows the boss, zone, date and every number of that fight. Delete removes one (it asks first).",
          "With \"Hold my last boss fight\" on, your last boss fight is held for you until the next boss fight takes its place. With \"Keep my last fights\" on, your last few fights (boss fights only, or all) are kept too, the oldest dropping off. Save keeps any of them for good.",
          "Compare gear: \"Save for compare\" keeps your numbers; change gear and the page shows what got better (green) or worse (red).",
      } },
    { title = "8. Qualification test",
      lines = {
          "A tank test you can show off: hold the boss in veteran Asylum Sanctorium for 10 minutes, alone (no group, no companion out), with your taunt up the whole time and without dying. Type /ftank test. Nothing is recorded until you press Start qualification test, and the encounter log must be on (the window has a button for it).",
          "Pass and you get a Qualification Card: Basic, or Advanced with 3 of your buffs and debuffs up 50% or more of the time they could be up, or Expert with 5 of them up 80% or more. Only effects you put up count: Major and Minor debuffs, Crusher and Off Balance on the boss, your sets' debuffs on the boss, and buffs on you that your skills or sets give the whole group (like Major Resolve from Expansive Frost Cloak). Buffs that are for you alone don't count. When a worn set says an effect can happen only once every so many seconds, it is judged against the most it can be up: Stonehulk Domination's Major Vulnerability (12 seconds, once every 15) can be up 80% of the time, so 80% of that is enough.",
          "Keep your best cards: press Keep this card on a card (up to 5). New passes never push a kept card out, and your 10 newest cards stay too. My cards (on the card, in the test window, or /ftank cards) lists them all; click one to open it.",
          "Take a screenshot of the card, and use Copy for Discord to paste it in Discord. Anyone with Tank Toolset can check a card with /ftank verify CODE @account. The code catches an edited card; the encounter log of the fight is the real proof, so keep it until nobody doubts the card.",
      } },
    { title = "9. Timers and combat warning",
      lines = {
          "Timers box: a small box with live timers. On the boss: one bar per debuff you put on the boss (Major and Minor debuffs, Crusher, and the debuffs of the sets you wear) with the time left, orange in the last 3 seconds. A debuff you put up earlier in the fight that has dropped shows a red \"off\", so you know to put it back. Off Balance (from anyone) and its immunity share one bar: violet while it is up, grey while the boss is immune.",
          "Your sets: one row per proc set you wear, \"ready\" in green or the seconds until it can proc again. The cooldown comes from the set's own text; a set whose text gives none shows up once it has procced twice.",
          "Combat warning: a big word in the middle of the screen (Block, Dodge, Interrupt and the like) whenever the game gives that combat tip, in place of the game's own small tip. It needs the game's Active Combat Tips setting on (Settings > Combat; Always is best). Pick its size, its sound and how many times the sound plays in the settings; Test shows it.",
          "Turn them on in Tank Toolset settings > Timers and > Combat warning. Place both with Move my windows; each has its own size.",
      } },
    { title = "10. Commands and keys",
      lines = {
          "/ftank opens the tank page. /ftank start opens this page. /ftank settings opens the settings. /ftank test opens the Qualification test, /ftank card your last card, /ftank cards the list of your cards, /ftank verify CODE @account checks someone's card. /ftank move unlocks your windows to place them (Done or Esc locks them). /ftank close puts the meter and the Battle Box away after a fight. /ftank help lists the commands. /furytank does the same if another addon uses /ftank.",
          "Under Controls > Fury's Addons > Fury's Tank Toolset you can give the tank page, this page, Move and putting the boxes away after a fight their own keys.",
      } },
}

local startReady = false

function TT.ShowStart()
    local win = FurysTankTools_StartHere
    local T = TT.Theme
    T.StartPage(win, START_INTRO, START_SECTIONS)
    if not startReady then
        startReady = true
        T.SetTitle(win, TT.title, TT.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), TT.OpenSettings, "Settings: turn features on and off (also /ftank settings)")
        -- 1.0.12: Video tutorial, right after the title and its version (where Start here sits
        -- in other windows), so the title bar icons start past it.
        local video = T.SkinButton(WINDOW_MANAGER:CreateControlFromVirtual("FurysTankTools_StartHereVideo", win, "ZO_DefaultButton"))
        video:SetDimensions(170, 28)
        video:SetAnchor(LEFT, win:GetNamedChild("Title"), RIGHT, T.StartOffset(win), 0)
        video:SetText("Video tutorial")
        video:SetHandler("OnClicked", function() RequestOpenUnsafeURL(VIDEO_URL) end)
        T.Tip(video, "Opens the video tutorial on YouTube in your web browser. The game asks first.")
        -- The other Fury addons, one click each, in the title bar (LibFury).
        T.TitleIcons(win, gear, video)
    end
end

function TT.HideStart()
    SCENE_MANAGER:HideTopLevel(FurysTankTools_StartHere)
end

function TT.ToggleStart()
    if FurysTankTools_StartHere:IsHidden() then
        TT.ShowStart()
    else
        TT.HideStart()
    end
end

------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------
local function Help()
    Say(TT.title .. " v" .. TT.version .. " commands:")
    Say("/ftank  open or close the tank page")
    Say("/ftank start  the Start here guide: the first setup, one step at a time")
    Say("/ftank guide  open or close the page on what each feature does")
    Say("/ftank settings  open the settings")
    Say("/ftank test  the Qualification test (vAS, solo, 10 minutes)")
    Say("/ftank card  your last Qualification Card")
    Say("/ftank cards  the list of your Qualification Cards (keep your best ones)")
    Say("/ftank verify CODE @account  check someone's Qualification Card")
    Say("/ftank move  place the crosshair icon, the meter, the Battle Box and the taunt list (with your other Fury windows)")
    Say("/ftank close  put the meter and the Battle Box away after a fight (when they stay up after fights)")
    Say("/ftank target  turn on or off a watch that reports in chat what the game says about the mob under your crosshair (for testing)")
    Say("/ftank debug  print regen changes to chat (for testing)")
    Say("/ftank missdebug  print every big hit on you, and whether it counted as a missed block (for testing)")
    Say("/ftank cpinfo  print the defensive champion stars the page counts, with the game's text")
    Say("/ftank ccdebug  print a line for each stun, break free and synergy (for testing)")
    Say("/ftank tauntdebug  print a line each time one of your taunts ends, and whether the list called it died or lost")
    Say("/ftank pageinfo  print what the tank page is doing (pinned or not), for bug reports")
    Say("/ftank help  this list")
end

local function Slash(args)
    local cmd = zo_strlower(args or "")
    cmd = string.gsub(cmd, "^%s+", "")
    cmd = string.gsub(cmd, "%s+$", "")
    -- 1.0.43: /ftank verify CODE @account keeps the rest of the line as typed.
    local first, rest = string.match(args or "", "^%s*(%S+)%s*(.-)%s*$")
    if first and zo_strlower(first) == "verify" then
        TT.Qualify.Verify(rest)
        return
    end
    if cmd == "" or cmd == "page" then
        TT.TogglePage()
    elseif cmd == "start" then
        TT.ShowWalkthrough()
    elseif cmd == "guide" then
        TT.ToggleStart()
    elseif cmd == "settings" then
        TT.OpenSettings()
    elseif cmd == "test" then
        TT.Qualify.ShowTest()
    elseif cmd == "card" then
        TT.Qualify.ShowLastCard()
    elseif cmd == "cards" then
        TT.Qualify.ShowCards()
    elseif cmd == "move" then
        TT.ToggleMove()
    elseif cmd == "close" then
        TT.CloseBoxes()
    elseif cmd == "debug" then
        TT.MeterDebug()
    elseif cmd == "ccdebug" then
        TT.CcDebug()
    elseif cmd == "tauntdebug" then
        TT.TauntDebug()
    elseif cmd == "missdebug" then
        TT.MissedDebug()
    elseif cmd == "cpinfo" then
        TT.ChampionInfo()
    elseif cmd == "pageinfo" then
        TT.PageInfo()
    elseif cmd == "target" then
        TT.TargetDebug()
    else
        Help()
    end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED)
    -- 1.0.40: on a new install the Start here walkthrough opens with the tank page the first time.
    if TT.Theme.Welcome(sv, "welcomed", "Welcome! Everything starts turned off. Type /ftank: a short Start here guide walks you through what it can do.") then
        sv.walkthroughPending = true
    end
end

local function OnAddOnLoaded(_, name)
    if name ~= TT.name then return end
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_ADD_ON_LOADED)

    local newInstall
    shared, newInstall = TT.Theme.SavedVars("FurysTankTools_SV")
    sv = shared
    -- 1.0.41 (Albert): the Battle Box is a lot on screen, so on a brand-new install it starts set
    -- to show only in combat, only in boss fights and only while your group role is Tank. It is
    -- still off until you turn it on. Settings that exist already are never changed.
    if newInstall then
        shared.miniCombatOnly, shared.miniBossOnly, shared.miniTankOnly = true, true, true
    end
    -- A character that picked "This character only" uses its own copy. Nobody has one until
    -- they pick it, so existing settings stay exactly as they were.
    local own = shared.charSettings and shared.charSettings[GetCurrentCharacterId()]
    if own then sv = own end
    -- 1.0.29: one switch for the whole Tank meter. It is not in the defaults: a new install
    -- starts with it off, and settings made before it keep the meter as it was (on when any part
    -- of it was on).
    if sv.meterOn == nil then
        sv.meterOn = (sv.meterResist or sv.meterExtra or sv.meterBlock or sv.meterMitigation
            or sv.meterRegen or sv.meterMissed) == true
    end
    -- 2026.12.10.07 (Albert): missed blocks left the Tank meter (it shows only your own stats).
    -- Had it on the meter: the Battle Box line takes over, once.
    if sv.meterMissed then sv.miniMissed = true end
    sv.meterMissed = nil
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end
    sv.moving = false
    TT.Theme.AddMover(TT.SetMoving)   -- 2026.12.12.01: joins the shared Move my windows screen

    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_PAGE", "Open/close the tank page")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_GUIDE", "Open/close What each feature does")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_MOVE", "Move my windows (crosshair icon, meter, Battle Box, taunt list, Timers, combat warning)")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_CLOSE", "Put the meter and Battle Box away after a fight")

    TT.InitCrosshair()
    TT.InitMeter()
    TT.InitTaunts()
    TT.InitPage()
    TT.InitMini()
    TT.InitMissed()
    TT.InitDetails()
    TT.InitTimers()
    TT.InitWarn()
    TT.InitSettings()
    TT.WatchAfterFight()

    TT.Theme.Slash(Slash, "/furytank", "/ftank")   -- 2026.12.08.01: /ftank only when it is free
    EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
