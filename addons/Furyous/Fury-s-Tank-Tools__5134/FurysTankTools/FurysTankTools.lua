-- Fury's Tank Tools
-- Tools for tanks, each one a switch on the settings page. Every switch starts turned off, so
-- the addon does nothing until you pick what you want.
--
-- Features so far:
--   Crosshair.lua  a warning on the crosshair when your target isn't taunted
--   Meter.lua      a small meter: resistances (with the cap), block, stamina and magicka regen
--   Taunts.lua     a list of the mobs you taunted, with time left, taunt counter and immunity
--   Page.lua       the tank page: mitigation, caps, effective health, buffs, fight summary

FurysTankTools = {}
local TT = FurysTankTools

TT.name    = "FurysTankTools"
TT.title   = "Fury's Tank Tools"
TT.version = "0.4.10"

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
    meterCombatOnly = false,   -- hide the meter outside combat
    meterBg = true,            -- dark background behind the meter
    meterScale = 100,
    meterX = 0, meterY = 200,  -- offset from the middle of the screen

    -- Taunt list
    listOn = false,            -- one row per mob you taunted
    listPriority = false,      -- only bosses and big adds
    listMax = 6,               -- most rows shown
    listX = -560, listY = -60, -- top left corner, from the middle of the screen

    -- Tank page
    pagePinned = false,        -- the page stays on the game screen instead of opening like a menu
    fightOn = false,           -- track fights for the page (last target's debuffs, taunt summary)
    -- compare: the numbers saved with "Save for compare" (nil until saved)
}

local sv

function TT.SV()
    return sv
end

function TT.Msg(text)
    TT.Theme.Chat(text)
end
local Say = TT.Msg

------------------------------------------------------------------------------
-- Moving the crosshair icon and the meter. While moving, both show all the time so you can drag
-- them; nothing is saved about it, so a reload always starts locked.
------------------------------------------------------------------------------
function TT.ToggleMove()
    sv.moving = not sv.moving
    TT.RefreshCrosshair()
    TT.RefreshMeter()
    TT.RefreshTaunts()
    if sv.moving then
        Say("Drag the crosshair icon, the meter and the taunt list where you want them. Type /ftank move again (or use the switch in the settings) to lock them.")
    else
        Say("Locked in place.")
    end
end

function TT.ResetPlaces()
    sv.crossX, sv.crossY = defaults.crossX, defaults.crossY
    sv.meterX, sv.meterY = defaults.meterX, defaults.meterY
    sv.listX, sv.listY = defaults.listX, defaults.listY
    TT.RefreshCrosshair()
    TT.RefreshMeter()
    TT.RefreshTaunts()
    Say("The crosshair icon, the meter and the taunt list are back in their first places.")
end

------------------------------------------------------------------------------
-- Start here: the one window of this addon. Its title carries the version and its gear opens
-- the settings.
------------------------------------------------------------------------------
local START_INTRO = "Tools for tanks. Everything starts turned off: the addon does nothing until you turn a feature on in the settings (the gear at the top right of this page). Type /ftank for the tank page."

local START_SECTIONS = {
    { title = "1. Turn on what you want",
      lines = {
          "Click the gear at the top right, or open Settings > Addons > Fury's Tank Tools.",
          "Each feature has its own switch, and each switch has a hover tip that says what it does.",
          "To place the crosshair icon, the meter and the taunt list, turn on \"Move them\" in the settings (or type /ftank move), drag them, then turn it off again.",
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
          "A small box with the numbers a tank cares about. Turn on the parts you want: resistances, block, regen.",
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
          "When your taunt drops (it runs out, or another taunt or a mechanic takes it away), the row flashes red and says Lost for 3 seconds, then goes away. Dead mobs leave the list at once, and the list empties when the fight ends.",
          "x3 is the mob's taunt counter: how many times it was taunted recently. When the counter is full the mob becomes taunt immune; the row then says Immune and how long. Taunting it then is wasted. One tank adds only one to the counter, so it fills when two tanks (or more) taunt the same mob.",
          "\"Only bosses and big adds\" leaves out the small trash. A mob's size is read when you taunt it while looking at it, or from the boss bar.",
      } },
    { title = "5. Tank page",
      lines = {
          "Type /ftank (or click Fury's Tank Tools in the Fury sidebar) for the tank page. It shows what the gear you wear right now gives you, and updates live while it is open.",
          "Your numbers and the caps: physical and spell resistance (cap 33,100 = 50% less damage), block mitigation (cap 90%), critical resistance (no cap, it only matters in PvP) and max health. Anything past a cap is marked wasted.",
          "Damage you take: how much of a physical and of a spell hit you stop, not blocking and blocking, and what a 100,000 hit becomes. It counts resistance, block, Major/Minor Protection and your defensive champion stars (Hardy, Elemental Aegis, Ironclad, Duelist's Rebuff, Preparation; a slottable star only while slotted). Class and armor passives and sets that cut damage some other way are not in it.",
          "Champion points (defense): your defensive stars with their points, whether they are slotted, and whether they are in the numbers above. Hover a star for the game's own text.",
          "Effective health: how big a hit you could take from full health. Block sustain: block cost, and how many hits a full stamina or magicka bar can block.",
          "Your defensive buffs: Resolve, Protection and Evasion. The name is bright while it is up; with \"Track fights for the page\" on, the number is how much of the fight it was up.",
          "With \"Track fights for the page\" on in the settings: the uptime of the debuffs on your target (Breach, Vulnerability, Maim, Off Balance and more; read from the boss, or the enemy under your crosshair when there is no boss) and a summary of your last fight: for each mob you taunted, how much of the time your taunt was up, how often it dropped and how often it went immune.",
          "Pin (top right of the page): the page stays on screen while you play, like the meter, so you can move and look around; press the mouse-cursor key to click or scroll it; the X or /ftank closes it. Unpin to make it open like a menu again.",
          "Compare gear: \"Save for compare\" keeps your numbers; change gear and the page shows what got better (green) or worse (red).",
      } },
    { title = "6. Commands and keys",
      lines = {
          "/ftank opens the tank page. /ftank start opens this page. /ftank settings opens the settings. /ftank move unlocks or locks the icon and the meter. /ftank help lists the commands. /furytank does the same if another addon uses /ftank.",
          "Under Controls > Keybindings > Fury's Tank Tools you can give the tank page, this page and Move their own keys.",
      } },
    { title = "7. Thanks",
      lines = {
          "Fury's Tank Tools takes its ideas from these addons. Thank you to their authors:",
          "Branddi's Taunt Helper by Branddi (the taunt list, taunt counter and immunity), Dryzler's Taunt Helper by dryzler (the crosshair warning), Meterskull by bibik92 and Resist-O-Meter by Complicative (the tank meter and the resistance cap colors).",
          "Tank Tools is written from scratch: no code, art or data was copied from them.",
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
        -- The other Fury addons, one click each, in the title bar (Theme.lua).
        T.TitleIcons(win, gear)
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
    Say("/ftank start  open or close the Start here page")
    Say("/ftank settings  open the settings")
    Say("/ftank move  unlock or lock the crosshair icon, the meter and the taunt list")
    Say("/ftank target  turn on or off a watch that reports in chat what the game says about the mob under your crosshair (for testing)")
    Say("/ftank debug  print regen changes to chat (for testing)")
    Say("/ftank cpinfo  print the defensive champion stars the page counts, with the game's text")
    Say("/ftank tauntdebug  print a line each time one of your taunts ends, and whether the list called it died or lost")
    Say("/ftank pageinfo  print what the tank page is doing (pinned or not), for bug reports")
    Say("/ftank help  this list")
end

local function Slash(args)
    local cmd = zo_strlower(args or "")
    cmd = string.gsub(cmd, "^%s+", "")
    cmd = string.gsub(cmd, "%s+$", "")
    if cmd == "" or cmd == "page" then
        TT.TogglePage()
    elseif cmd == "guide" or cmd == "start" then
        TT.ToggleStart()
    elseif cmd == "settings" then
        TT.OpenSettings()
    elseif cmd == "move" then
        TT.ToggleMove()
    elseif cmd == "debug" then
        TT.MeterDebug()
    elseif cmd == "tauntdebug" then
        TT.TauntDebug()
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
    TT.Theme.Welcome(sv, "welcomed", "Welcome! Everything starts turned off. Type /ftank to see what it can do and to turn on what you want.")
end

local function OnAddOnLoaded(_, name)
    if name ~= TT.name then return end
    EVENT_MANAGER:UnregisterForEvent(TT.name, EVENT_ADD_ON_LOADED)

    sv = TT.Theme.SavedVars("FurysTankTools_SV")
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end
    sv.moving = false

    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_PAGE", "Open/close the tank page")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_GUIDE", "Open/close the Start here page")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSTANKTOOLS_MOVE", "Unlock/lock the crosshair icon, the meter and the taunt list")

    TT.InitCrosshair()
    TT.InitMeter()
    TT.InitTaunts()
    TT.InitPage()
    TT.InitSettings()

    SLASH_COMMANDS["/ftank"] = Slash
    SLASH_COMMANDS["/furytank"] = Slash
    EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(TT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
