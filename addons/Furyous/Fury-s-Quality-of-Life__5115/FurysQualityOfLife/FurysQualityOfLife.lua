-- Fury's Quality of Life
-- Small comforts for everyday play, each one a switch on the settings page. Every switch starts
-- turned off, so the addon does nothing until you pick what you want.
--
-- Features so far:
--   SelectAll.lua  a Select all button on the deconstruct screens
--   Fishing.lua    a bite alert, the right bait for each fishing hole, bag warning, rare fish
--   Alerts.lua     the shared sound-and-flash alert, the queue alert and accepting the ready check
--   Locks.lua      lock or unlock everything the character is wearing
--   Dungeons.lua   Dungeon Finder in A to Z order, DLC dungeons in gold
--   CombatLog.lua  the game's combat log on in the places you pick, off when you leave
--   GroupNames.lua @names in the group window and leaderboards
--   Callouts.lua   chest and heavy sack callouts in the group chat box (you press Enter)
--   WhoPulled.lua  who pulled, in your own chat window
--   ActionBars.lua our own two-row action bar: both bars, both ultimates, timers
--   Crux.lua       the crux count on skills that use crux
--   Stacks.lua     stack tracker: crux, Bound Armaments, Molten Whip, Grim Focus, Flame Skull, Fetcher Infection
--   Armory.lua     your look saved and put back with each armory build
--   Bind.lua       bind set pieces for the Set Collection
--   GameSettings.lua  game settings the menus don't show
--   Credits.lua    the addons we took ideas from, with their authors

FurysQualityOfLife = {}
local QOL = FurysQualityOfLife

QOL.name    = "FurysQualityOfLife"
QOL.title   = "Fury's Quality of Life"
QOL.version = "1.0.3"

-- Everything a new install starts with. Every switch is off; the "take" switches are extra
-- kinds of items Select all may pick up, so off is the careful choice.
local defaults = {
    welcomed = false,          -- the one-time welcome line was shown

    -- Select all: the button shows on every deconstruct screen (crafting stations, enchanting
    -- tables, and the deconstruction assistant's screen)
    selectAll = false,
    keepFilled = false,        -- after each deconstruct, select the next batch

    -- Select all: what it may pick up besides plain gear
    takeSets = false,          -- gear that belongs to an item set
    takeUncollected = false,   -- set pieces not yet in the Set Collection
    takeResearch = false,      -- gear with a trait this character can still research
    takeCrafted = false,       -- gear made by a player
    takeArmory = false,        -- gear saved in an Armory build
    maxQuality = ITEM_FUNCTIONAL_QUALITY_ARCANE,   -- nothing better than this is picked up

    -- Fishing
    fishAlert = false,         -- sound and flash when a fish bites
    fishSound = "DUEL_START",  -- which sound the alert plays ("NONE" for flash only)
    fishBait = false,          -- choose the bait that fits the water, the one with the most left
    fishBagWarn = false,       -- say so when the bag is nearly full at a bite
    fishRare = false,          -- callout when a rare fish is caught

    -- Queue alert
    queueAlert = false,        -- sound and flash when a group finder queue is ready
    queueSound = "DUEL_START",
    queueAccept = false,       -- accept the ready check by itself
    queueAcceptDelay = 3,      -- seconds to wait first, so you can decline it yourself

    -- Lock what I'm wearing
    lockButtons = false,       -- show the two buttons on the inventory screen

    -- Dungeon Finder
    dungeonSort = false,       -- A to Z order
    dungeonDlcGold = false,    -- DLC and chapter dungeons in gold

    -- Combat log on autopilot: the places it turns the log on in
    logDungeons = false,
    logTrials = false,
    logArenas = false,
    logEndless = false,
    logHouses = false,
    logBGs = false,
    logCyrodiil = false,
    logIC = false,
    logDungeonsMode = "both",  -- "both", "vet" (veteran only) or "normal" (normal only)
    logTrialsMode = "both",
    logArenasMode = "both",
    logAsk = false,            -- ask with a pop-up each time instead of turning on by itself
    logMarker = false,         -- LOG marker on screen while it records
    logMarkerMove = false,
    logMarkerX = 0,
    logMarkerY = -420,
    logStartedByUs = false,    -- the running log was started by this addon (so leaving turns it off)

    -- @names
    groupNames = false,        -- group window
    boardNames = false,        -- leaderboards
    emperorNames = false,      -- Alliance War Emperor list

    -- Chest and heavy sack callouts
    chestCallout = false,
    chestOverland = false,     -- chests outside dungeons and trials too (in a group)
    chestText = "Chest found (%s)",
    sackCallout = false,
    sackText = "Heavy sack here",

    -- Who pulled
    pullCallout = false,
    pullFlash = false,
    pullShare = false,         -- also put it in the group chat box

    -- Both bars (our own two-row action bar)
    barWidget = false,
    barHideGame = false,       -- hide the game's own action bar
    barQuickslot = false,      -- the quickslot on the left
    barKeys = false,           -- key labels under the bottom row
    barUltPoints = false,      -- ultimate points on both ultimates
    barUltCost = false,        -- "points/cost" instead of points
    barScale = 100,
    barMove = false,
    barX = 0,
    barY = -110,

    -- Crux on skills
    cruxCounter = false,       -- the crux count on skills that use crux

    -- Stack tracker: one switch per class stack
    stackCrux = false,         -- Arcanist crux
    stackBA = false,           -- Sorcerer Bound Armaments
    stackMW = false,           -- Dragonknight Molten Whip (Seething Fury)
    stackGF = false,           -- Nightblade Grim Focus and morphs
    stackFS = false,           -- Necromancer Flame Skull and morphs
    stackFI = false,           -- Warden Fetcher Infection
    stackTimer = false,        -- time left next to the boxes
    stackBar = false,          -- a timer bar under the boxes
    stackWarn = false,         -- red and pulsing when about to run out
    stackWarnSec = 3,
    stackWarnSound = false,
    stackFullPulse = false,    -- pulse while all stacks are full
    stackFullSound = false,
    stackSound = "ABILITY_ULTIMATE_READY",
    stackCombat = false,       -- only in combat
    stackScale = 100,
    stackMove = false,
    stackX = 0,
    stackY = -260,

    -- Armory style
    armoryStyle = false,       -- save and put back your look with each armory build
    armoryTitle = false,       -- the title too
    armoryRole = false,        -- the group finder role too
    armoryLoaded = false,      -- "Current build" at the top of the armory screen
    armoryShowLook = false,    -- icons of the saved look on the open build (armory screen)
    armoryLock = false,        -- lock button so a build can't be saved over
    armorySort = false,        -- sort the build list on the armory screen
    armorySortBy = "game",     -- game, name, made, saved, loaded, role
    armoryNames = false,       -- "Suggest a name" in the armory build settings dialog

    -- Bind for the Set Collection
    bindOnLoot = false,        -- bind new pieces as they are looted
    bindQuality = ITEM_FUNCTIONAL_QUALITY_ARTIFACT,   -- nothing better than this is bound
}

local sv

function QOL.SV()
    return sv
end

function QOL.Msg(text)
    QOL.Theme.Chat(text)
end
local Say = QOL.Msg

------------------------------------------------------------------------------
-- Start here: the one window of this addon. Its title carries the version and its gear opens
-- the settings.
------------------------------------------------------------------------------
local START_INTRO = "Small comforts for everyday play. Everything starts turned off: the addon does nothing until you turn a feature on in the settings (the gear at the top right of this page)."

local START_SECTIONS = {
    { title = "1. Turn on what you want",
      lines = {
          "Click the gear at the top right, or open Settings > Addons > Fury's Quality of Life.",
          "Each feature has its own switch, and each switch has a hover tip that says what it does.",
      } },
    { title = "2. Select all on the deconstruct screens",
      lines = {
          "Adds a Select all button next to the big item slot on every deconstruct screen: blacksmithing, clothing, woodworking and jewelry stations, enchanting tables (extracting glyphs) and the deconstruct-anything screen of Giladil the Ragpicker. One switch turns it on everywhere.",
          "One click puts every item in the list you are looking at into the slot. It only selects: nothing is deconstructed until you press the game's own Deconstruct key, and the game still asks you to confirm.",
          "The game takes up to 100 items at a time. If there are more, deconstruct and click Select all again.",
          "Select none, right under it, empties the slot again.",
          "Keep the slot filled (its own switch): after Select all, each deconstruct is followed by the next batch, so a full bag is only a few presses of the Deconstruct key. It stops when the list is empty, when you click Select none or when you leave the station.",
      } },
    { title = "3. What Select all leaves alone",
      lines = {
          "Always: items you locked in the game, and items FCO ItemSaver or Item Saver protect from deconstruction (if you use one of them).",
          "Unless you allow it in the settings: gear that belongs to a set, set pieces you have not collected yet, gear with a trait this character can still research, gear made by a player, gear saved in an Armory build, and anything better than the quality you choose (Superior, blue, to begin with).",
          "After each click a chat line says how many items were selected and why the others were left out. You can still add any of them by hand.",
      } },
    { title = "4. Fishing: bite alert",
      lines = {
          "Plays a sound and flashes \"Fish on the line!\" across the screen the moment a fish bites, so you can look away while you wait. Press your interact key to reel in as usual; the addon never reels in for you.",
          "The settings let you pick the sound, or no sound, and have a button to try it.",
      } },
    { title = "5. Fishing: the right bait",
      lines = {
          "When you look at a fishing hole, the bait that fits its water is chosen for you: Crawlers or Fish Roe for foul water, Insect Parts or Shad for rivers, Guts or Minnow for lakes, Worms or Chub for salt water. If you carry both baits for that water, the one you have the most of is used.",
          "With neither in the bag, Simple Bait is used if you have any. A chat line says what was chosen.",
          "The bait is chosen once each time you look at a hole. If you then pick another bait by hand, yours stays until you look away.",
          "The water is read from the English name of the fishing hole, so this part needs the game in English.",
      } },
    { title = "6. Fishing: bag warning and rare fish",
      lines = {
          "Bag warning: when a fish bites and your bag has 5 free slots or fewer, a chat line and a short sound say so. It is said once, and again only after the bag had room in between.",
          "Rare fish: when a rare fish (the kind the fishing achievements count) lands in your bag, its name flashes across the screen and a chat line links it.",
      } },
    { title = "7. Queue alert",
      lines = {
          "When the dungeon finder, a battleground queue or any other group finder queue asks if you are ready, the same sound and flash as the bite alert tell you, for longer. You still accept it yourself, unless Accept the ready check is on.",
          "It has its own sound choice and a button to try it.",
          "Accept the ready check (its own switch): when the queue pops, it is accepted for you after a short wait (3 seconds unless you change it). Decline it in that time to stay out. It waits while you are in combat, and a chat line says when it accepted.",
      } },
    { title = "8. Lock what I'm wearing",
      lines = {
          "One click puts the game's own lock on every piece of gear the character has on, both weapon bars included. A locked item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up.",
          "Unlock what I'm wearing takes the locks off again. Both are buttons in the settings, /qol lock and /qol unlock, and keys you can bind.",
          "Turn on \"Buttons on the inventory screen\" in the settings and both buttons also sit under your weapons on the left of the inventory screen.",
          "It locks what is worn at that moment. After you change gear, click it again.",
      } },
    { title = "9. Dungeon Finder A to Z",
      lines = {
          "Puts the normal and veteran dungeon lists of the Dungeon Finder in A to Z order, by the game's own names, so it works in every language. Random dungeon stays at the top.",
          "Its own switch shows dungeons that come with a DLC or chapter in gold.",
      } },
    { title = "10. Combat log on autopilot",
      lines = {
          "The game's own combat log writes every hit, heal and buff to Documents\\Elder Scrolls Online\\live\\Logs\\Encounter.log, for combat log websites.",
          "Pick the places in the settings: group dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial City. The log turns on when you arrive and off again when you leave. A log you started yourself is left alone.",
          "Group dungeons, trials and arenas each have a normal or veteran choice: both, veteran only, or normal only. \"When you arrive\" turns it on automatically or asks each time with a small pop-up.",
          "A LOG marker on screen (its own switch) shows while it records. /qol log and a key turn it on or off by hand.",
          "The file grows fast, hundreds of MB over an evening of trials. Delete old logs now and then.",
      } },
    { title = "11. @names in the group window",
      lines = {
          "Shows @names instead of character names in the group window, the leaderboards and the Emperor list, one switch each. Hover a name to see the character name.",
      } },
    { title = "12. Chest and heavy sack callout",
      lines = {
          "Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send, or Escape to drop it.",
          "Chests: when you finish picking a chest in a group dungeon or trial, the box opens with \"Chest found (Advanced)\". Its own switch adds chests in delves and out in the world while you are in a group.",
          "Heavy sacks: when your crosshair lands on a Heavy Sack while you are in a group, the box opens with \"Heavy sack here\". Needs the game in English.",
          "You can change both texts in the settings.",
      } },
    { title = "13. Who pulled",
      lines = {
          "In group dungeons, trials and arenas, one line in your own chat window says which group member went into combat first. Nobody else sees it.",
          "It can also flash on screen, or go in the group chat box for you to send. The game doesn't tell addons what other players hit, so it is a good guess, not a referee.",
      } },
    { title = "14. Both bars",
      lines = {
          "Our own action bar, in two rows: your front bar on top, your back bar under it, and a green arrow pointing at the bar you are on. Your quickslot sits on the left, and on the right both ultimates, front on top and back under it.",
          "Every slot shows how long its effect has left. Each ultimate can show your ultimate points: green when you have enough for it, yellow at 90%, red below. The bar you are not on is dimmed. Key labels and the quickslot each have their own switch. Move it and size it in the settings.",
          "It only shows: your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first. \"Hide the game's action bar\" leaves only ours on screen.",
          "For Arcanists, \"Crux on skills\" puts the number of crux you have on every skill that uses crux, on the game's bar and on ours.",
      } },
    { title = "15. Stack tracker",
      lines = {
          "A small row for each class stack you turn on: Arcanist crux, Sorcerer Bound Armaments, Dragonknight Molten Whip, Nightblade Grim Focus, Necromancer Flame Skull and Warden Fetcher Infection. Each row has a box per stack that lights up with the skill's icon, filling in from the bottom as it comes in, framed gold when they are all full.",
          "A row shows while its skill is slotted on either bar. Its own switches add the time left (a number, a bar or both), a warning when it is about to run out (red, pulsing, a sound), a pulse or a sound when the stacks are full, and only in combat. Move it and size it in the settings.",
      } },
    { title = "16. Armory style",
      lines = {
          "The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving an armory build also saves what you have out: costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet, and with their own switches your title and group finder role.",
          "Loading the build puts them back one at a time, waiting until the game confirms each one, and never in combat. A pet or mount you can't use where you are (a house, Cyrodiil) goes back when you next arrive where you can.",
          "Its own switch shows \"Current build\" with the build's icon and name at the top of the armory screen: the build whose skills (both bars) and gear match what you have on now. If none matches, for example after you changed a skill or a piece of gear by hand, it says UNK.",
          "\"Show the saved look on the armory screen\" puts small icons of what the open build keeps at the right of its header (hover one for its name and the saved title). \"Lock button for armory builds\" adds a lock next to the build's arrow: a locked build can't be saved over by accident (Save is greyed out), but still loads.",
          "\"Sort the armory builds\" adds \"Sort:\" at the top right of the armory screen: click it to list your builds in the game's order, by name, by first saved, last saved, last loaded or group role. Only the list order changes. The game keeps no dates for builds, so the times count from the first save or load with Sort on.",
          "\"Suggest build names\" adds \"Suggest a name\" to the armory's build settings window (where you rename a build). It fills in a short name from what the build holds: role (Tank, Heal or DPS), the classes its skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro) and up to three gear sets by their common nicknames, for example \"Tank Arc/DK/NB Null/Spat/Slime\". Parts are dropped to fit the game's name limit, and you can still edit it.",
          "Builds you saved before turning it on have no look yet: save them once. \"Show saved styles\" in the settings lists what each build keeps.",
      } },
    { title = "17. Bind for the Set Collection",
      lines = {
          "Gear that binds when equipped only goes into your Set Collection once it is bound. One click binds every such piece in your bag that you haven't collected yet, after a pop-up that says how many.",
          "Locked and stolen items are left alone, and so are items looted in a group that can still be traded. Of the same piece only one is bound, the lowest quality, and nothing better than the quality you pick (Epic at first).",
          "Bound items can't be traded or sold to other players any more. \"Bind when looted\" does it as new pieces land in your bag, without asking.",
      } },
    { title = "18. Hidden game settings",
      lines = {
          "The settings page shows a few of the game's own settings that its menus don't: the frame rate limit, skipping the logos at start-up, detail texture maps and the game language.",
          "They are saved by the game for every character and stay as you set them even without this addon. Changing the language asks first, then reloads the UI.",
      } },
    { title = "19. Commands and keys",
      lines = {
          "/qol opens this page. /qol settings opens the settings. /qol help lists the commands. /furyqol does the same if another addon uses /qol.",
          "/qol log turns the combat log on or off. /qol bind binds your uncollected set pieces (it asks first). /qol styles lists the look saved with each armory build.",
          "Under Controls > Keybindings > Fury's Quality of Life you can give Select all, Lock, Unlock, the combat log and Bind for the Set Collection their own keys.",
          "The Select all buttons are part of the keyboard and mouse interface. In gamepad mode they are not added.",
      } },
    { title = "20. Credits",
      lines = {},
    },
}

-- The credits section is filled from Credits.lua.
local function FillCredits()
    local section = START_SECTIONS[#START_SECTIONS]
    if #section.lines > 0 then return end
    section.lines[1] = QOL.CREDITS_INTRO
    for _, credit in ipairs(QOL.CREDITS) do
        section.lines[#section.lines + 1] = credit.name .. " by " .. credit.by .. " (" .. credit.what .. ")"
    end
end

local startReady = false

function QOL.ShowStart()
    local win = FurysQualityOfLife_StartHere
    local T = QOL.Theme
    FillCredits()
    T.StartPage(win, START_INTRO, START_SECTIONS)
    if not startReady then
        startReady = true
        T.SetTitle(win, QOL.title, QOL.version)
        local gear = T.Gear(win, win:GetNamedChild("Close"), QOL.OpenSettings, "Settings: turn features on and off (also /qol settings)")
    -- The other Fury addons, one click each, in the title bar (Theme.lua).
        T.TitleIcons(win, gear)
    end
end

function QOL.HideStart()
    SCENE_MANAGER:HideTopLevel(FurysQualityOfLife_StartHere)
end

function QOL.ToggleStart()
    if FurysQualityOfLife_StartHere:IsHidden() then
        QOL.ShowStart()
    else
        QOL.HideStart()
    end
end

------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------
local function Help()
    Say(QOL.title .. " v" .. QOL.version .. " commands:")
    Say("/qol  open or close the Start here page")
    Say("/qol settings  open the settings")
    Say("/qol select  Select all on the deconstruct screen you have open")
    Say("/qol lock  lock everything you are wearing")
    Say("/qol unlock  unlock everything you are wearing")
    Say("/qol log  turn the combat log on or off")
    Say("/qol bind  bind your uncollected set pieces (asks first)")
    Say("/qol styles  the look saved with each armory build")
    Say("/qol help  this list")
end

local function Slash(args)
    local cmd = zo_strlower(args or "")
    cmd = string.gsub(cmd, "^%s+", "")
    cmd = string.gsub(cmd, "%s+$", "")
    if cmd == "" or cmd == "guide" or cmd == "start" then
        QOL.ToggleStart()
    elseif cmd == "settings" then
        QOL.OpenSettings()
    elseif cmd == "select" then
        QOL.SelectAllKey()
    elseif cmd == "lock" then
        QOL.LockWorn()
    elseif cmd == "unlock" then
        QOL.UnlockWorn()
    elseif cmd == "log" then
        QOL.ToggleCombatLog()
    elseif cmd == "bind" then
        QOL.BindForCollection()
    elseif cmd == "styles" then
        QOL.ShowArmoryLooks()
    elseif cmd == "fishdebug" then
        QOL.FishDebug()
    else
        Help()
    end
end

------------------------------------------------------------------------------
-- Start-up
------------------------------------------------------------------------------
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(QOL.name, EVENT_PLAYER_ACTIVATED)
    QOL.Theme.Welcome(sv, "welcomed", "Welcome! Everything starts turned off. Type /qol to see what it can do and to turn on what you want.")
end

local function OnAddOnLoaded(_, name)
    if name ~= QOL.name then return end
    EVENT_MANAGER:UnregisterForEvent(QOL.name, EVENT_ADD_ON_LOADED)

    sv = QOL.Theme.SavedVars("FurysQualityOfLife_SV")
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end

    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_SELECT_ALL", "Select all (deconstruct screens)")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_GUIDE", "Open/close the Start here page")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_LOCK", "Lock what I'm wearing")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_UNLOCK", "Unlock what I'm wearing")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_COMBAT_LOG", "Combat log on/off")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_BIND", "Bind set pieces for the Set Collection")

    QOL.InitSelectAll()
    QOL.InitFishing()
    QOL.RefreshQueueAlert()
    QOL.RefreshQueueAccept()
    QOL.InitLocks()
    QOL.InitDungeons()
    QOL.InitCombatLog()
    QOL.InitGroupNames()
    QOL.InitCallouts()
    QOL.InitWhoPulled()
    QOL.InitActionBars()
    QOL.InitCrux()
    QOL.InitStacks()
    QOL.InitArmory()
    QOL.InitBind()
    QOL.InitSettings()

    SLASH_COMMANDS["/qol"] = Slash
    SLASH_COMMANDS["/furyqol"] = Slash
    EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
