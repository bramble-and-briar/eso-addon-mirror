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
--   Food.lua       eat again before the food buff runs out; warning when you arrive without food
--   Repair.lua     repair your gear with repair kits
--   Charge.lua     charge your weapons with soul gems
--   Pets.lua       put your pet and companion away in trials and other group content
--   Reminders.lua  research and riding reminders for this character (1.0.54)
--   Automation.lua fewer pop-ups (mail, leave group, large group, travel to leader, wayshrine, locked items),
--                  friend chat lines, looting while sneaking, close books, Open all and Fillet all
--   Stickerbook.lua  Stickerbook queue: tick the dungeons with missing set pieces, quests or pledges (2026.12.08.11)
--   CloudrestSwap.lua  Cloudrest bar swap: one swap during Voltaic Overload, then locked (2026.12.08.11)

FurysQualityOfLife = {}
local QOL = FurysQualityOfLife

QOL.name    = "FurysQualityOfLife"
QOL.title   = "Fury's Quality of Life"
QOL.version = "2026.12.08.28"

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
    dungeonDaily = false,      -- 2026.12.08.15: "(daily)" after today's three pledges

    -- Combat log: the places it turns the log on in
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
    -- 1.0.27 (Albert): these change the game's own menus, so they start turned off again like
    -- every other switch. A saved choice (on or off) stays as it is.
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
    barUltPoints = false,      -- your ultimate points, once beside both ultimates
    barUltCost = false,        -- each ultimate's cost on it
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
    armorySkillStyles = false, -- the skill styles on the slotted skills too
    armoryLoaded = false,      -- "Current build" at the top of the armory screen
    armoryShowLook = false,    -- icons of the saved look on the open build (armory screen)
    armoryLock = false,        -- lock button so a build can't be saved over
    armorySort = false,        -- sort the build list on the armory screen
    armorySortBy = "game",     -- game, name, made, saved, loaded, role
    armoryNames = false,       -- "Suggest a name" in the armory build settings dialog

    -- Bind for the Set Collection
    bindOnLoot = false,        -- bind new pieces as they are looted
    bindAtVendor = false,      -- 2026.12.08.06: look through the bag when a vendor opens
    bindTradeable = false,     -- also bind group loot that can still be traded
    bindQuality = ITEM_FUNCTIONAL_QUALITY_ARTIFACT,   -- nothing better than this is bound

    -- Food
    foodEat = false,           -- eat again before the food buff runs out
    foodWhere = "instance",    -- "instance" (dungeons, trials, arenas, Endless Archive, battlegrounds) or "always"
    foodMinutes = 5,           -- eat again with this many minutes left
    foodWarn = false,          -- pop-up and chat line when you arrive in an instance without food
    foodWarnSound = "NEW_NOTIFICATION",
    foodWarnRepeat = 3,        -- 1.0.16: warn again every this many minutes until you eat (0 = once)

    -- Auto repair with repair kits
    repairKits = false,
    repairWhere = "instance",  -- "instance" or "always"
    repairAt = 25,             -- repair a piece at or below this durability (%)
    repairCrownFirst = false,  -- Crown Repair Kits before the ordinary kits
    repairBag = false,         -- also gear in the backpack (ordinary kits only)
    repairMerchant = false,    -- pay gold to repair everything at a merchant

    -- Auto charge weapons with soul gems (1.0.42)
    chargeWeapons = false,
    chargeWhere = "instance",  -- "instance" or "always"
    chargeAt = 20,             -- charge a weapon at or below this charge (%)
    chargeCrownFirst = false,  -- Crown soul gems before the ordinary ones
    chargeWarn = false,        -- pop-up and chat line when a weapon needs a charge and there is no gem
    chargeSound = "NEW_NOTIFICATION",

    -- Pets and companions away
    petsAway = false,          -- put the vanity pet away
    companionAway = false,     -- put the companion away
    petsTrials = true,         -- where: only matters once one of the two switches above is on
    petsDungeons = false,
    petsArenas = false,
    petsEndless = false,
    repairWarn = false,        -- pop-up and chat line when gear needs a repair and there is no kit
    repairSound = "NEW_NOTIFICATION",

    -- 1.0.52: ideas from Bandits User Interface ("Automation")
    mailNoAsk = false,         -- delete an empty mail without "Delete this mail?"
    leaveNoAsk = false,        -- leave a group without "Leave group?"
    leaveAskInstance = true,   -- ...but still ask inside dungeons, trials and battlegrounds
    largeNoAsk = false,        -- invite a fifth player without the large group warning
    largeHideLine = false,     -- hide "Your group is now a large/small group."
    leaderNoPrompt = false,    -- no "Travel to group leader?" prompt
    friendLines = false,       -- hide friends' "has logged on/off" lines
    wayshrineNoAsk = false,    -- travel at once from a wayshrine
    wayshrineRecall = false,   -- ...and from the map anywhere (costs gold)
    lockedConfirm = false,     -- type CONFIRM for locked items
    stolenSneak = false,       -- take stolen items too while hidden
    booksClose = false,        -- close books found in the world at once
    openAll = false,           -- Open all and Fillet all buttons on the inventory screen
    openAllSlots = 5,          -- stop at this many free bag slots
    autoFillet = false,        -- 1.0.53: fillet each fish as it lands
    researchRemind = false,    -- 1.0.54: empty research slots with traits left to learn
    researchPopup = true,      -- 1.0.54: as a pop-up (unticked: a chat line)
    ridingRemind = false,      -- 1.0.54: riding lesson ready
    ridingPopup = true,
    stickerQueue = false,      -- 2026.12.08.11: Stickerbook queue drop-down in the Dungeon Finder
    cloudrestSwap = false,     -- 2026.12.08.11: lock the bar swap after one swap during Voltaic Overload
    -- 2026.12.08.20: Survey maps (Surveys.lua), moved here from Inventory Ledger
    surveys = false, surveysShown = true, surveysMove = false, surveysWorldMap = false,
    surveysShowSurveys = true, surveysShowMaps = true, surveysHereFirst = true,
    surveysSortBy = "name", surveysThenBy = "surveys", surveysFormat = "<<1>>: <<2>> - <<3>> / <<4>>",
    surveysBank = false, surveysAlts = false,
    surveysCounter = true,
    surveysAlertWhen = "last", surveysAlertScreen = false, surveysAlertSound = false,
    surveysSound = "NEW_NOTIFICATION", surveysX = 0, surveysY = -200,
    -- 2026.12.08.23: Leads window (Leads.lua); the window's own picks are remembered as you make them
    leads = false, leadsShow = "find", leadsZone = "", leadsObvious = false, leadsLore = false, leadsOnce = false,
    leadsSort = "name", leadsSortUp = true,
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
-- The main window (1.0.22): Start here and the settings in one. Pick a feature on the left; on the
-- right, what it does comes first and its settings right under it. Each part of the guide below
-- names the box of the settings page it belongs with (box), and a title when a feature has more
-- than one part. "Overview" is the first entry of the menu. The window itself is T.SettingsWindow
-- in LibFury; its gear opens the game's settings page.
------------------------------------------------------------------------------
local START_INTRO = "Small comforts for everyday play. Everything starts turned off: the addon does nothing until you turn a feature on."

local START_SECTIONS = {
    { box = "Overview", title = "How it works",
      lines = {
          "Pick a feature on the left. On the right, what it does comes first and its settings right under it. Each feature on the left says On or Off.",
          "Each setting has a hover tip that says what it does. The search box above the list finds a feature by any word in its text, settings or tips.",
          "The gear at the top right opens the same settings in the game's own settings page (Settings > Addons > Fury's Quality of Life). A change in one shows in the other.",
      } },
    { box = "Deconstruct select all",
      lines = {
          "Adds a Select all button next to the big item slot on every deconstruct screen: blacksmithing, clothing, woodworking and jewelry stations, enchanting tables (extracting glyphs) and the deconstruct-anything screen of Giladil the Ragpicker. One switch turns it on everywhere.",
          "One click puts every item in the list you are looking at into the slot. It only selects: nothing is deconstructed until you press the game's own Deconstruct key, and the game still asks you to confirm.",
          "The game takes up to 100 items at a time. If there are more, deconstruct and click Select all again.",
          "Select none, right under it, empties the slot again.",
          "Keep the slot filled (its own switch): after Select all, each deconstruct is followed by the next batch, so a full bag is only a few presses of the Deconstruct key. It stops when the list is empty, when you click Select none or when you leave the station.",
      } },
    { box = "Deconstruct select all", title = "What Select all leaves alone",
      lines = {
          "Always: items you locked in the game, and items FCO ItemSaver or Item Saver protect from deconstruction (if you use one of them).",
          "Unless you allow it in the settings: gear that belongs to a set, set pieces you have not collected yet, gear with a trait this character can still research, gear made by a player, gear saved in an Armory build, and anything better than the quality you choose (Superior, blue, to begin with).",
          "After each click a chat line says how many items were selected and why the others were left out. You can still add any of them by hand.",
      } },
    { box = "Leads",
      lines = {
          "A window with every antiquity lead: zone, where to find the lead, codex entries still missing, times dug, type, and when the leads you hold run out. Show what you can still find, what you hold, never dug or missing lore; one zone or all; show only the types you pick; hide treasure, finished lore and one-time leads you already dug. Click a heading to sort.",
          "/qol leads or a key opens it.",
      } },
    { box = "Survey maps",
      lines = {
          "A small list on screen of every zone you hold survey reports or treasure maps for (kinds of survey - survey reports / treasure maps), in your own line format. Your bag to begin with; the bank and your other characters are switches of their own.",
          "At a survey spot: a node counter (of 6), how many reports for that spot are left, and an alert on your last one. /qol surveys or a key hides and shows it.",
          "Needs the game in English.",
      } },
    { box = "Fishing", title = "Bite alert",
      lines = {
          "Plays a sound and flashes \"Fish on the line!\" across the screen the moment a fish bites, so you can look away while you wait. Press your interact key to reel in as usual; the addon never reels in for you.",
          "The settings let you pick the sound, or no sound, and have a button to try it.",
      } },
    { box = "Fishing", title = "The right bait",
      lines = {
          "When you look at a fishing hole, the bait that fits its water is chosen for you: Crawlers or Fish Roe for foul water, Insect Parts or Shad for rivers, Guts or Minnow for lakes, Worms or Chub for salt water. If you carry both baits for that water, the one you have the most of is used.",
          "With neither in the bag, Simple Bait is used if you have any. A chat line says what was chosen.",
          "The bait is chosen once each time you look at a hole. If you then pick another bait by hand, yours stays until you look away.",
          "The water is read from the English name of the fishing hole, so this part needs the game in English.",
      } },
    { box = "Fishing", title = "Bag warning and rare fish",
      lines = {
          "Bag warning: when a fish bites and your bag has 5 free slots or fewer, a chat line and a short sound say so. It is said once, and again only after the bag had room in between.",
          "Rare fish: when a rare fish (the kind the fishing achievements count) lands in your bag, its name flashes across the screen and a chat line links it.",
      } },
    { box = "Queue alert",
      lines = {
          "When the dungeon finder, a battleground queue or any other group finder queue asks if you are ready, the same sound and flash as the bite alert tell you, for longer. You still accept it yourself, unless Accept the ready check is on.",
          "It has its own sound choice and a button to try it.",
          "Accept the ready check (its own switch): when the queue pops, it is accepted for you after a short wait (3 seconds unless you change it). Decline it in that time to stay out. It waits while you are in combat, and a chat line says when it accepted.",
      } },
    { box = "Lock what I'm wearing",
      lines = {
          "One click puts the game's own lock on every piece of gear the character has on, both weapon bars included. A locked item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up.",
          "Unlock what I'm wearing takes the locks off again. Both are buttons in the settings, /qol lock and /qol unlock, and keys you can bind.",
          "Turn on \"Buttons on the inventory screen\" in the settings and both buttons also sit under your weapons on the left of the inventory screen.",
          "It locks what is worn at that moment. After you change gear, click it again.",
      } },
    { box = "Dungeon Finder A to Z",
      lines = {
          "Puts the normal and veteran dungeon lists of the Dungeon Finder in A to Z order, by the game's own names, so it works in every language. Random dungeon stays at the top.",
          "Its own switch shows dungeons that come with a DLC or chapter in gold.",
          "Another switch adds \"(daily)\" after today's three Undaunted pledges, so you can see them before you pick them up. /qol pledges says today's and tomorrow's in chat.",
      } },
    { box = "Stickerbook queue",
      lines = {
          "Adds a Stickerbook queue drop-down beside the filter of the Dungeon Finder's dungeon list (Group menu > Dungeon Finder > Specific Dungeon). Pick one or more lists and the dungeons they cover get ticked. You press Join yourself.",
          "The lists: missing set pieces (normal), missing monster helms (veteran), dungeon quests not done (normal or veteran), and today's pledges, normal or veteran.",
          "It reads the game's own Set Collection, finished quests, so new dungeons count without an update; today's pledges come from the pledge calendar. /qol stickerdebug shows what it finds for each dungeon.",
          "Only the group leader, or you alone, can pick dungeons.",
      } },
    { box = "Cloudrest bar swap",
      lines = {
          "In Cloudrest, Voltaic Overload hurts you each time you swap bars while it lasts. When it lands, swap once to your less important bar. After that one swap, the bar swap is locked until Voltaic Overload ends, so a second swap by habit can't happen. The game's swap button shows it locked.",
          "It only listens inside Cloudrest. Everywhere else it does nothing.",
      } },
    { box = "Combat log",
      lines = {
          "The game's own combat log writes every hit, heal and buff to Documents\\Elder Scrolls Online\\live\\Logs\\Encounter.log, for combat log websites.",
          "Pick the places in the settings: group dungeons, trials, arenas, the Endless Archive, houses, battlegrounds, Cyrodiil, Imperial City. The log turns on when you arrive and off again when you leave. A log you started yourself is left alone.",
          "Group dungeons, trials and arenas each have a normal or veteran choice: both, veteran only, or normal only. \"When you arrive\" turns it on automatically or asks each time with a small pop-up.",
          "A LOG marker on screen (its own switch) shows while it records. /qol log and a key turn it on or off by hand.",
          "The file grows fast, hundreds of MB over an evening of trials. Delete old logs now and then.",
      } },
    { box = "Group @names",
      lines = {
          "Shows @names instead of character names in the group window, the leaderboards and the Emperor list, one switch each. Hover a name to see the character name.",
      } },
    { box = "Chest and heavy sack callout",
      lines = {
          "Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send, or Escape to drop it. The box never opens in the middle of a fight.",
          "Chests: when you finish picking a chest in a group dungeon or trial, the box opens with \"Chest found (Advanced)\". Its own switch adds chests in delves and out in the world while you are in a group.",
          "Heavy sacks: when you loot a Heavy Sack while you are in a group, the box opens with \"Heavy sack here\". Needs the game in English.",
          "You can change both texts in the settings.",
      } },
    { box = "Who pulled",
      lines = {
          "In group dungeons, trials and arenas, one line in your own chat window says which group member went into combat first. It names up to three; when more than three go into combat at the same moment, it says \"Group pull\" and how many instead. Nobody else sees it.",
          "It can also flash on screen, or go in the group chat box once the fight is over, for you to send. The game doesn't tell addons what other players hit, so it is a good guess, not a referee.",
      } },
    { box = "Both bars",
      lines = {
          "Our own action bar, in two rows: your front bar on top, your back bar under it, and a green arrow pointing at the bar you are on. Your quickslot sits on the left, and on the right both ultimates, front on top and back under it.",
          "Every slot shows how long its effect has left. Your ultimate points can show once, to the right of the two ultimates, and each ultimate its cost: green when you have enough for it, yellow at 90%, red below. Each ultimate brightens from the bottom up as your points near its cost, the quickslot as its cooldown ends, and each flashes when it is ready; a ready ultimate also gets a thicker frame. The bar you are not on is dimmed. Key labels and the quickslot each have their own switch. Move it and size it in the settings.",
          "It only shows: your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first. \"Hide the game's action bar\" leaves only ours on screen.",
      } },
    { box = "Crux on skills",
      lines = {
          "For Arcanists: puts the number of crux you have on every skill that uses crux, on the game's bar and on Both bars.",
      } },
    { box = "Stack tracker",
      lines = {
          "A small row for each class stack you turn on: Arcanist crux, Sorcerer Bound Armaments, Dragonknight Molten Whip, Nightblade Grim Focus, Necromancer Flame Skull and Warden Fetcher Infection. Each row has a box per stack that lights up with the skill's icon, filling in from the bottom as it comes in, framed gold when they are all full.",
          "A row shows while its skill is slotted on either bar. Its own switches add the time left (a number, a bar or both), a warning when it is about to run out (red, pulsing, a sound), a pulse or a sound when the stacks are full, and only in combat. Move it and size it in the settings.",
      } },
    { box = "Armory style",
      lines = {
          "The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving an armory build also saves what you have out: costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet, and with their own switches your title, group finder role and the skill styles on your slotted skills.",
          "Loading the build puts them back one at a time, waiting until the game confirms each one, and never in combat. A pet or mount you can't use where you are (a house, Cyrodiil) goes back when you next arrive where you can.",
          "Its own switch shows \"Current build\" with the build's icon and name at the top of the armory screen: the build whose skills (both bars) and gear match what you have on now. If none matches, for example after you changed a skill or a piece of gear by hand, it says UNK.",
          "\"Show the saved look on the armory screen\" puts small icons of what the open build keeps at the right of its header (hover one for its name and the saved title). \"Lock button for armory builds\" adds a lock next to the build's arrow: a locked build can't be saved over by accident (Save is greyed out), but still loads.",
          "\"Sort the armory builds\" adds \"Sort:\" at the top right of the armory screen: click it to list your builds in the game's order, by name, by first saved, last saved, last loaded or group role. Only the list order changes. The game keeps no dates for builds, so the times count from the first save or load with Sort on.",
          "\"Suggest build names\" adds \"Suggest a name\" to the armory's build settings window (where you rename a build). It fills in a short name from what the build holds: role (Tank, Heal or DPS), the classes its skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro) and up to three gear sets by their common nicknames, for example \"Tank Arc/DK/NB Null/Spat/Slime\". Parts are dropped to fit the game's name limit, and you can still edit it.",
          "Builds you saved before turning it on have no look yet: save them once. \"Show saved styles\" in the settings lists what each build keeps.",
      } },
    { box = "Bind for the Set Collection",
      lines = {
          "Gear that binds when equipped only goes into your Set Collection once it is bound. One click binds every such piece in your bag that you haven't collected yet, after a pop-up that says how many.",
          "Locked and stolen items are left alone, and so are items looted in a group that can still be traded, unless you turn on \"Also bind group loot you could still trade\". Of the same piece only one is bound, the lowest quality, and nothing better than the quality you pick (Epic at first).",
          "Bound items can't be traded or sold to other players any more. \"Bind when looted\" does it as new pieces land in your bag, without asking.",
      } },
    { box = "Hidden game settings",
      lines = {
          "The settings page shows a few of the game's own settings that its menus don't: the frame rate limit, skipping the logos at start-up, detail texture maps and the game language.",
          "They are saved by the game for every character and stay as you set them even without this addon. Changing the language asks first, then reloads the UI.",
      } },
    { box = "Food",
      lines = {
          "Auto eat: when your food or drink buff has 5 minutes or less left (you pick how many), the same food is eaten again for you. With no buff at all, it eats the food this character ate last.",
          "It finds the food in your bag that gives the buff you have, so there is nothing to set up. A chat line says what it ate, or that the food ran out. /qol fooddebug lists your food buff and what each food in your bag gives. Experience drinks such as Psijic Ambrosia are never counted as food: Auto eat leaves them alone.",
          "Addons can only use items outside combat, so it never eats in a fight or while dead: it eats as soon as the fight is over.",
          "\"Where\" picks group dungeons, trials, arenas, the Endless Archive and battlegrounds only, or everywhere.",
          "No food warning: when you arrive in a dungeon, trial, arena, the Endless Archive or a battleground without a food or drink buff, \"No food buff!\" flashes for a second with a sound, and a chat line says so. It comes back every 3 minutes (you pick how often, or only once) until you eat or leave, never in a fight.",
          "It knows nearly every food and drink from the first bite, through the library LibFoodDrinkBuff.",
      } },
    { box = "Research reminder",
      lines = {
          "A few seconds after you log in, it tells you when this character has an empty research slot and still has traits to learn in that craft. A craft with every trait learned is never named.",
          "When a research finishes while you play, it says which one, and which slots are now empty.",
          "It shows as a small pop-up with an OK button, or as a chat line if you untick \"Show it on screen as a pop-up\". Never during a fight: it waits until the fight is over. Try it shows it now.",
      } },
    { box = "Riding reminder",
      lines = {
          "A few seconds after you log in, and again the moment the wait runs out while you play, it tells you when this character can take a riding lesson. Once speed, stamina and carry are all maxed, it stays quiet for good.",
          "Pop-up or chat line, the same as the research reminder. At login both share one pop-up.",
      } },
    { box = "Auto repair",
      lines = {
          "When a piece of gear you have on drops to 25% durability (you pick the number), it is repaired with a repair kit from your bag. A chat line says what was repaired and how many kits are left.",
          "A Crown Repair Kit (from the Crown Store) repairs everything you have on at once. \"Crown Repair Kits first\" uses them before the ordinary kits; otherwise they are used only when the ordinary kits are gone. Group repair kits are never used.",
          "Of the ordinary kits, the cheapest one that brings the piece back to 100% is used.",
          "\"Gear in your bag too\" also repairs damaged gear in your backpack (gear you took off) with ordinary kits. A Crown Repair Kit only repairs what you have on.",
          "\"Repair at merchants\" (works without Auto repair): when you talk to a merchant who repairs, everything you have on and in your bag is repaired for gold, at any durability, and a chat line says what it cost.",
          "It waits while you are in combat or dead, and repairs as soon as you can.",
          "\"Where\" picks group dungeons, trials, arenas, the Endless Archive and battlegrounds only, or everywhere.",
          "Out of kits warning: when gear needs a repair and you have no kits, or you arrive in one of those places with no kits at all, \"Out of repair kits!\" flashes for a second with a sound, and a chat line says so.",
      } },
    { box = "Auto charge weapons",
      lines = {
          "When an enchanted weapon you have on, on your front bar or your back bar, drops to 20% charge (you pick the number), it is charged with a filled soul gem from your bag. A chat line says what was charged and how many soul gems are left.",
          "Ordinary filled soul gems go first: the smallest one that fills the weapon. \"Crown soul gems first\" uses Crown soul gems (from the Crown Store, crown crates and rewards) before the ordinary ones; otherwise they are used only when the ordinary ones are gone.",
          "It waits while you are in combat or dead, and charges as soon as the fight is over.",
          "\"Where\" picks group dungeons, trials, arenas, the Endless Archive and battlegrounds only (to begin with), or everywhere. Turning it on outside those places says so in chat.",
          "/qol chargedebug lists your weapons' charge, the soul gems in your bag and why it did or didn't charge.",
          "Out of soul gems warning: when a weapon needs a charge and you have no filled soul gems, or you arrive in one of those places with enchanted weapons and no filled soul gems at all, \"Out of soul gems!\" flashes for a second with a sound, and a chat line says so.",
      } },
    { box = "Pets and companions away",
      lines = {
          "In trials (and, if you pick them, group dungeons, arenas and the Endless Archive), your vanity pet and your companion are put away when you arrive. One you summon after that stays out. Pet and companion each have their own switch.",
          "In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. If you arrive during a fight, it waits until the fight is over. It can only put away your own companion, not other players'.",
          "When you leave for anywhere else, the pet and companion you had out when you arrived come back out (as soon as you are somewhere they are allowed, and not in combat). One you dismissed yourself stays away. A chat line says what was put away or brought back.",
      } },
    { box = "Delete mail notification",
      lines = {
          "Deleting a mail with nothing attached happens at once, with no \"Delete this mail?\" box. Mail that still holds items or gold keeps the game's own warning; that one is never touched.",
      } },
    { box = "Leave group notification",
      lines = {
          "Leave group, from the group window or a menu, leaves at once without the \"Leave group?\" box.",
          "Leaving inside a dungeon, trial or battleground throws you out of it, so there the game still asks while \"Still ask inside dungeons, trials and battlegrounds\" is on (it is to begin with).",
          "There is also a Leave group key under Controls > Keybindings > Fury's Quality of Life, unbound until you set it.",
      } },
    { box = "Large group notification",
      lines = {
          "Inviting a fifth player sends the invite at once, without the \"Large Group Conversion\" box that warns some dungeons only allow four.",
          "Its own switch hides the chat lines \"Your group is now a large group.\" and \"Your group is now a small group.\"",
      } },
    { box = "Travel to group leader",
      lines = {
          "When you join a group whose leader is somewhere else, the game asks \"Travel to group leader?\". This hides that prompt.",
          "Group finder groups use the game's own jump and are not touched. You can still travel to the leader from the group window.",
      } },
    { box = "Friends notification",
      lines = {
          "Hides the chat lines that say a friend has logged on or off. Your friends list still shows who is online.",
      } },
    { box = "Wayshrine confirmation",
      lines = {
          "At a wayshrine, picking a place on the map takes you there at once, without the \"Travel to ...?\" box.",
          "Travel from the map away from a wayshrine costs gold, so it still asks unless you turn on \"Also from the map anywhere\". With a travel cooldown, or not enough gold, the game's own box shows as always.",
      } },
    { box = "Locked item confirmation",
      lines = {
          "When you improve, retrait or enchant a locked item, the game makes you type CONFIRM. This types the word in for you. You still press Accept yourself, so the lock still stops accidents.",
          "Keyboard interface only.",
      } },
    { box = "Looting while sneaking",
      lines = {
          "While you are hidden (crouched with the eye closed, or invisible), the game's own \"Auto Loot Stolen\" setting is turned on, so stolen items are looted the way the game auto loots. The moment you are seen or stand up, it is turned off again. It is also turned off at logout and when you turn this off, so it can never stay stuck on. The game's \"Auto Loot\" must be on for it to work.",
          "Taking stolen items can earn a bounty if someone sees you.",
      } },
    { box = "Close books",
      lines = {
          "Books, notes and letters you open in the world close at once. You still learn them: lore books and skill-line books count the moment they open.",
          "Want to read one? Open the same book again within 10 seconds and it stays open. Books you read from the Lore Library or your bag are left alone.",
      } },
    { box = "Open all and Fillet all",
      lines = {
          "Two buttons on the inventory screen, under your weapons (and under the lock buttons if those are on). Open all opens every container in your bag, one after another, and takes what is inside. Fillet all fillets every fish. The number on each button says how many are in your bag.",
          "Press the button again to stop. They stop by themselves in combat, when your bag has 5 free slots or fewer (you pick the number), or when an item doesn't open. Locked items are skipped. One chat line at the end says what was done.",
          "Also /qol openall, /qol fillet and keys you can bind. Addons can only use items outside combat.",
          "Auto fillet (its own switch): each fish is filleted as it lands in your bag, no button needed. It waits until you stop fishing and are out of combat.",
      } },
    { box = "Overview", title = "If other addons do the same",
      lines = {
          "If any other addons have the same thing turned on, turn it off there so only one of them does it. Each feature's page says so where it matters.",
      } },
    { box = "Overview", title = "Commands and keys",
      lines = {
          "/qol opens or closes this window. /qol settings opens the game's settings page. /qol help lists the commands. /furyqol does the same if another addon uses /qol.",
          "/qol log turns the combat log on or off. /qol openall and /qol fillet open your containers and fillet your fish. /qol bind binds your uncollected set pieces (it asks first). /qol styles lists the look saved with each armory build. /qol armorycheck says why a build does or doesn't count as the one you have on.",
          "Under Controls > Keybindings > Fury's Quality of Life you can give this window, Select all, Lock, Unlock, the combat log, Bind for the Set Collection, Open all, Fillet all and Leave group their own keys.",
          "The Select all buttons are part of the keyboard and mouse interface. In gamepad mode they are not added.",
      } },
}

-- The guide for the main window: { ["Fishing"] = { { title = "Bite alert", lines = {...} }, ... } },
-- plus the intro and the "Overview" parts.
function QOL.StartGuide()
    local about, overview = {}, { intro = START_INTRO, sections = {} }
    for _, section in ipairs(START_SECTIONS) do
        if section.box == "Overview" then
            overview.sections[#overview.sections + 1] = section
        else
            about[section.box] = about[section.box] or {}
            table.insert(about[section.box], section)
        end
    end
    return about, overview
end

-- /qol, the Start here key, Command Center and the sidebar all open the main window.
-- 1.0.48: the first time on a new install, the Start here walkthrough opens instead (Walkthrough.lua).
function QOL.ShowStart()
    if sv.walkthroughPending then QOL.ShowWalkthrough() return end
    QOL.settingsWindow:Show()
end

function QOL.HideStart()
    QOL.settingsWindow:Hide()
end

function QOL.ToggleStart()
    if sv.walkthroughPending then QOL.ShowWalkthrough() return end
    QOL.settingsWindow:Toggle()
end

------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------
local function Help()
    Say(QOL.title .. " v" .. QOL.version .. " commands:")
    Say("/qol  open or close the main window (what each feature does, and its settings)")
    Say("/qol start  the Start here guide: the first setup, one step at a time")
    Say("/qol settings  open the settings in the game's Settings > Addons")
    Say("/qol select  Select all on the deconstruct screen you have open")
    Say("/qol lock  lock everything you are wearing")
    Say("/qol unlock  unlock everything you are wearing")
    Say("/qol log  turn the combat log on or off")
    Say("/qol bind  bind your uncollected set pieces (asks first)")
    Say("/qol binddebug  your bind switches, and why each set piece in your bag would or wouldn't be bound")
    Say("/qol openall  open every container in your bag")
    Say("/qol fillet  fillet every fish in your bag")
    Say("/qol styles  the look saved with each armory build")
    Say("/qol armorycheck  why each armory build does or doesn't match what you have on")
    Say("/qol fooddebug  your food buff and what each food in your bag gives")
    Say("/qol chargedebug  your weapons' charge, your soul gems and why Auto charge did or didn't charge")
    Say("/qol sackdebug  show each step of the heavy sack callout in chat")
    Say("/qol surveys  show or hide the Survey maps list")
    Say("/qol leads  open or close the Leads window")
    Say("/qol pledges  today's and tomorrow's Undaunted pledges")
    Say("/qol stickerdebug  what the Stickerbook queue finds for each dungeon")
    Say("/qol help  this list")
end

local function Slash(args)
    local cmd = zo_strlower(args or "")
    cmd = string.gsub(cmd, "^%s+", "")
    cmd = string.gsub(cmd, "%s+$", "")
    if cmd == "start" then
        QOL.ShowWalkthrough()
    elseif cmd == "" or cmd == "guide" then
        QOL.ToggleStart()
    elseif cmd == "settings" or cmd == "options" then
        QOL.OpenSettings()
    elseif cmd == "select" then
        QOL.SelectAllKey()
    elseif cmd == "lock" then
        QOL.LockWorn()
    elseif cmd == "unlock" then
        QOL.UnlockWorn()
    elseif cmd == "log" then
        QOL.ToggleCombatLog()
    elseif cmd == "openall" then
        QOL.OpenAll()
    elseif cmd == "fillet" then
        QOL.FilletAll()
    elseif cmd == "bind" then
        QOL.BindForCollection()
    elseif cmd == "binddebug" then
        QOL.BindDebug()
    elseif cmd == "styles" then
        QOL.ShowArmoryLooks()
    elseif cmd == "armorycheck" then
        QOL.ArmoryCheck()
    elseif cmd == "chargedebug" then
        QOL.ChargeDebug()
    elseif cmd == "fooddebug" then
        QOL.FoodDebug()
    elseif cmd == "sackdebug" then
        QOL.SackDebug()
    elseif cmd == "leads" then
        QOL.ToggleLeads()
    elseif cmd == "surveys" then
        QOL.ToggleSurveys()
    elseif cmd == "pledges" then
        QOL.PledgesChat()
    elseif cmd == "stickerdebug" then
        QOL.StickerbookDebug()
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
    -- 1.0.48: on a new install the first /qol opens the Start here walkthrough.
    if QOL.Theme.Welcome(sv, "welcomed", "Welcome! Everything starts turned off. Type /qol: a short Start here guide walks you through what it can do.") then
        sv.walkthroughPending = true
    end
end

local function OnAddOnLoaded(_, name)
    if name ~= QOL.name then return end
    EVENT_MANAGER:UnregisterForEvent(QOL.name, EVENT_ADD_ON_LOADED)

    sv = QOL.Theme.SavedVars("FurysQualityOfLife_SV")
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end

    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_SELECT_ALL", "Select all (deconstruct screens)")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_GUIDE", "Open/close Quality of Life")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_LOCK", "Lock what I'm wearing")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_UNLOCK", "Unlock what I'm wearing")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_COMBAT_LOG", "Combat log on/off")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_BIND", "Bind set pieces for the Set Collection")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_OPEN_ALL", "Open all containers")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_FILLET_ALL", "Fillet all fish")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_LEAVE_GROUP", "Leave group")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_SURVEYS", "Show/hide the Survey maps list")
    ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFE_LEADS", "Open/close the Leads window")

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
    QOL.InitFood()
    QOL.InitRepair()
    QOL.InitCharge()
    QOL.InitPets()
    QOL.InitAutomation()
    QOL.InitReminders()
    QOL.InitStickerbook()
    QOL.InitCloudrestSwap()
    QOL.InitSurveys()
    QOL.InitSettings()

    QOL.Theme.Slash(Slash, "/furyqol", "/qol")   -- 2026.12.08.01: /qol only when it is free
    EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
