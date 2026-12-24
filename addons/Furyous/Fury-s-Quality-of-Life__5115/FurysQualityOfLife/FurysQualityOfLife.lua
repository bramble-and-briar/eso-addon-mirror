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
--   RunSummary.lua  score card at the end of a dungeon, trial or other instance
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
--   ChatWindows.lua  up to three extra windows, each a copy of one chat tab, with history (2026.12.11.05)
--   HudPiece.lua   one movable piece on the game screen, shared by the next three (2026.12.12.01)
--   GroupFrames.lua  group frames (tanks, healers, damage; trials in two columns) and group companions
--   ResourceBars.lua your health, magicka and stamina with numbers and percent, name, CP and progress
--   SidePanel.lua  side panel: assistant (by kind), companion, role, normal/veteran
--   2026.12.14.14, ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only):
--   QuestTracker.lua  hide the quest tracker in trials
--   Rapport.lua    a chat line when your companion's rapport changes
--   GearCheck.lua  gear check on arrival: empty slots, set pieces, mundus, armor weight for your role
--   QuickPicker.lua  a clickable box for each slot of the quickslot wheel
--   Tome.lua       claim Tome challenge points at once (2026.12.16.03)
--   (bonus containers opened as they land: Automation.lua)

FurysQualityOfLife = {}
local QOL = FurysQualityOfLife

QOL.name    = "FurysQualityOfLife"
QOL.title   = "Fury's Quality of Life"
QOL.version = "2026.12.23.11"

-- 2026.12.19.05: a word put inside a sentence in lower case. German writes nouns with a
-- capital letter, so it stays as it is there.
function QOL.Lower(text)
    if LibFury.LANG == "de" then return text end
    return zo_strlower(text)
end

-- Everything a new install starts with. Every switch is off; the "take" switches are extra
-- kinds of items Select all may pick up, so off is the careful choice.
local defaults = {
    -- Crafting order (CraftOrder.lua): the Accepted orders list's view and sorting; the orders are craftOrders
    craftView = "open", craftSort = "time", craftDown = true,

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
    -- 2026.12.13.01: jewelry and glyphs have their own best quality once set (maxQualityJewelry,
    -- maxQualityGlyphs); until then they follow maxQuality

    -- 2026.12.13.01: the screens the buttons show on (all ticked, as before)
    atBlacksmith = true,
    atClothier = true,
    atWoodworking = true,
    atJewelry = true,
    atEnchanting = true,
    atAssistant = true,
    refineAll = false,         -- Refine all button on the Refine tab of the four smithing stations
    listSelected = false,      -- chat lines with a link of each item Select all put in the slot

    -- 2026.12.13.04: auto refine at a smithing station the player opens, and its checks
    autoRefine = false,
    refineNeedMeticulous = true,   -- only with Meticulous Disassembly maxed
    refineNeedExtraction = true,   -- only with the craft's extraction passive maxed
    refineNeedRoom = true,         -- not with under 5 free bag slots (unless ESO Plus)
    refineSkipGrains = false,      -- leave jewelry grains for the player

    -- 2026.12.13.05: auto deconstruct at a deconstruct screen the player opens, and its checks
    autoDecon = false,
    deconAsk = true,               -- a pop-up asks first
    autoDeconQuality = ITEM_FUNCTIONAL_QUALITY_MAGIC,   -- its own best quality, never above Select all's
    deconNeedMeticulous = true,
    deconNeedExtraction = true,
    deconNeedRoom = true,
    deconSkipCrafted = true,       -- 2026.12.13.06: crafted gear stays out, whatever Select all takes
    deconBank = false,             -- 2026.12.13.06: also deconstruct from the bank

    -- 2026.12.13.01: more kinds Select all leaves out (off = picked up, as before)
    skipTradeable = false,     -- gear you can still trade with your group
    skipBound = false,         -- bound gear
    skipRetraited = false,     -- gear whose trait was changed
    skipReconstructed = false, -- gear made at a reconstruction station
    -- 2026.12.17.01: keepTraits = { [key] = true } (Traits to keep; nil = none), took over
    -- skipIntricate and skipOrnate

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
    pullBossOnly = false,      -- 2026.12.11.09: only fights with a boss
    pullSkipTank = false,      -- 2026.12.11.09: say nothing when a tank pulled
    pullHideUnknown = false,   -- 2026.12.11.09: say nothing when it couldn't tell
    -- pullGroupMs / pullSelfMs: learned report times, written by WhoPulled.lua

    -- 2026.12.19.11: Run summary (RunSummary.lua). runs (kept score cards, newest first) and
    -- runNow (the run in progress) are made as they are needed.
    runSummary = false,
    runShow = "end",          -- "end": pop up when a run ends, "open": only when opened
    runKeep = 10,              -- runs kept

    -- Both bars (our own two-row action bar)
    barWidget = false,
    barHideGame = false,       -- hide the game's own action bar
    barQuickslot = false,      -- the quickslot on the left
    barKeys = false,           -- key labels under the bottom row
    barUltPoints = false,      -- your ultimate points, once beside both ultimates
    barUltCost = false,        -- each ultimate's cost on it
    barStyles = false,         -- 2026.12.14.06: the icon of the skill style you equipped
    barToggles = false,        -- 2026.12.14.06: a gold frame on toggles that are on
    barUltLoop = false,        -- 2026.12.14.07: the game's green loop on a ready ultimate
    barTimerLook = "current",  -- 2026.12.14.06: Timer look (current, bright, big, corner)
    barScale = 100,
    barMove = false,
    barX = 0,
    barY = -110,

    -- Group frames and group companions (2026.12.12.01)
    groupFrames = false,
    groupHideGame = false,     -- hide the game's group frames while you are in a group
    groupAlways = false,       -- 2026.12.12.04: show your own row when you are not in a group
    groupFade = false,         -- fade members out of support range
    groupDeathSound = false,   -- a sound when a group member dies
    groupMove = false,
    groupCompanions = false,
    companionHideGame = false, -- hide the game's own companion frame
    companionMove = false,
    -- groupX/groupY, companionX/companionY: saved places, none until moved

    -- Resource bars (2026.12.12.01)
    resBars = false,
    resHideGame = false,       -- hide the game's health, magicka and stamina bars
    resMove = false,
    -- resX/resY: saved place, none until moved

    -- House editor (2026.12.22.11, Albert's ask): HouseEditor.lua + HouseEditorWindow.lua
    houseEditor = false,
    heWithEditor = true,       -- opens beside the game's housing editor (while the feature is on)
    -- heBackups[house] = { auto = {...}, named = {...} }: packed backups; heLayout, heStep, heTurn,
    -- heNear, heTab, heX/heY, heHelperKinds: the window's choices

    -- Side panel (2026.12.12.01)
    panelOn = false,
    panelMove = false,
    -- panelX/panelY: saved place; panel_banker ... panel_smuggler: the assistant picked (0 = first one I own)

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

    -- Stickerbook bind (was Bind for the Set Collection)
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
    motifBooksClose = false,   -- 2026.12.12.32: close the book page of a motif you learn
    openAll = false,           -- Open all button on the inventory screen (Fillet all before 2026.12.12.11 too)
    filletButton = false,      -- 2026.12.12.11: Fillet all button, its own switch in Fishing
    openAllSlots = 5,          -- stop at this many free bag slots
    destroyWrits = false,      -- 2026.12.18.08: Destroy event writs button on the inventory screen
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
    -- 2026.12.13.10: Auto invite window (AutoInvite.lua; the settings themselves are LibFury's)
    autoInvite = false,
    leads = false, leadsShow = "find", leadsZone = "", leadsObvious = false, leadsLore = false, leadsOnce = false,
    leadsSort = "name", leadsSortUp = true,
    -- 2026.12.11.05: Chat windows (ChatWindows.lua). Positions (chatWinSpots) and history
    -- (chatHistory, per account and per tab) are made as they are needed.
    chatWindows = false,       -- the main switch
    chatWinTabs = { "", "", "" },   -- the chat tab each window copies ("" = none)
    chatWinFade = true,        -- fade like the game's chat when the mouse is away
    chatWinLock = false,       -- no moving or resizing
    chatWinHours = 3,          -- hours of history to keep (0 = none); 1,000 lines at most per tab
    -- 2026.12.17.13: Loot history window (LootHistory.lua). Its place (lootHistSpot) and saved lines
    -- (lootHistLog, per account) are made as they are needed.
    lootHist = false,          -- the main switch
    lootHistMine = true,       -- items I get (bag, craft bag, quest items)
    lootHistMoney = true,      -- gold and other currencies
    lootHistGroup = false,     -- what group members loot
    lootHistWhere = "always",  -- "always" or "world" (only on the game screen)
    lootHistLines = 200,       -- lines kept, in the window and saved
    lootHistFont = 12,         -- text size
    lootHistTime = true,       -- time on each line
    lootHistAlpha = 70,        -- background, percent
    lootHistLock = false,      -- no moving or resizing
    -- 2026.12.20.01: Group finder window (GroupFinder.lua). Its place (gfSpot), category (gfCategory),
    -- and lists (gfSkipCat, gfWatchList, gfHidden, gfBlacklist) are made as they are needed.
    -- gfWordList / gfWhisperText stay nil until edited (nil = the text in your game's language).
    gf = false,                -- the main switch
    gfShown = true,            -- the show/hide key
    gfVet = true,              -- Veteran (false = Normal) in Dungeons, Trials, Arenas
    gfAllRoles = true,         -- listings for every role, not only yours
    gfHideCP = false,          -- hide groups your CP is too low for
    gfWords = true,            -- word filter
    gfMarks = true,            -- pledge and Stickerbook marks in Dungeons
    gfTipName = true,          -- place name in the hover tip
    gfHideInstance = false,    -- hide inside dungeons and trials
    gfWatch = true,            -- watch list alerts
    gfWatchBoss = false,       -- also alert on any last boss group
    gfGearCheck = false,       -- Gear check after joining a group you applied to
    gfVetButton = true,        -- the Normal / Veteran icon
    gfBlink = false,           -- blink last boss groups
    gfTools = true,            -- Listing tools strip beside the game's Create panel (only while gf is on)
    gfGrow = true,             -- grow away from the screen edge it sits on
    gfLock = false,            -- no moving
    gfRows = 15,               -- most rows shown

    -- 2026.12.14.14: ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only)
    bonusOpen = false,         -- open bonus containers as they land (Containers box)
    bonusCrow = true, bonusMirri = true, bonusPelinal = true, bonusToxin = true,
    bonusGunny = true, bonusBounty = true, bonusParcel = true,   -- which ones (all ticked)
    trackerHide = false,       -- hide the quest tracker in trials
    trackerDungeons = false,   -- ...and in group dungeons and arenas
    rapportLines = false,      -- a chat line when companion rapport changes
    rapportTotal = true,       -- ...with the new total and level
    tomeClaim = false,         -- 2026.12.16.03: claim Tome challenge points at once
    skipArmory = false,        -- 2026.12.17.04: Skip the first dialog, one switch per service
    skipBank = false, skipDecon = false, skipMerchant = false, skipStable = false,   -- .05: Deconstruct in, guild bank/store out
    skipFence = false, skipLaunder = false,   -- .06
    gearCheck = false,         -- gear check on arriving in a group dungeon, trial or arena
    gearOnQueue = true,        -- ...and when the queue pops (chat and a flash)
    gearEmpty = true,          -- what it checks: empty slots
    gearSets = true,           -- sets short or over
    gearOneMonster = false,    -- one piece of a 2-piece set (monster) is fine
    gearMundus = true,         -- no mundus stone
    gearWeight = false,        -- armor weight for my role (its own option, Albert 2026-12-14)
    gearPopup = true,          -- as a pop-up (unticked: chat lines)
    quickPicker = false,       -- quickslot picker: a box for each slot of the wheel
    quickDirection = "down",   -- "down" (up and down) or "across" (side by side)
    quickSize = 40,
    quickHideEmpty = true,     -- hide empty wheel slots
    quickInstances = false,    -- only in group dungeons, trials and arenas
    quickMove = false,
    -- quickX/quickY: saved place, none until moved
}

local sv

function QOL.SV()
    return sv
end

-- 2026.12.11: feature and kind ("imp"/"minor") follow the Chat messages levels (LibFury); none = always.
function QOL.Msg(text, feature, kind)
    QOL.Theme.Chat(text, feature, kind)
end
local Say = QOL.Msg

------------------------------------------------------------------------------
-- The main window (1.0.22): Start here and the settings in one. Pick a feature on the left; on the
-- right, what it does comes first and its settings right under it. Each part of the guide below
-- names the box of the settings page it belongs with (box), and a title when a feature has more
-- than one part. "Overview" is the first entry of the menu. The window itself is T.SettingsWindow
-- in LibFury; its gear opens the game's settings page.
------------------------------------------------------------------------------
local START_INTRO = GetString(SI_FURYSQUALITYOFLIFE_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_EVERYTHING)

local START_SECTIONS = {
    { box = "Overview", title = GetString(SI_FURYSQUALITYOFLIFE_HOW_IT_WORKS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_PICK_A_FEATURE_ON_THE_LEFT),
          GetString(SI_FURYSQUALITYOFLIFE_EACH_SETTING_HAS_A_HOVER_TIP),
          GetString(SI_FURYSQUALITYOFLIFE_JUMP_TO_UNDER_THE_SEARCH_BOX),
          GetString(SI_FURYSQUALITYOFLIFE_THE_GEAR_AT_THE_TOP_RIGHT),
      } },
    { box = GetString(SI_LIBFURY_W_DECONSTRUCT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ADDS_A_SELECT_ALL_BUTTON_NEXT),
          GetString(SI_FURYSQUALITYOFLIFE_ONE_CLICK_PUTS_EVERY_ITEM_IN),
          GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_TAKES_UP_TO_100),
          GetString(SI_FURYSQUALITYOFLIFE_SELECT_NONE_RIGHT_UNDER_IT_EMPTIES),
          GetString(SI_FURYSQUALITYOFLIFE_PICK_THE_SCREENS_IT_SHOWS_ON),
          GetString(SI_FURYSQUALITYOFLIFE_KEEP_THE_SLOT_FILLED_ITS_OWN),
      } },
    { box = GetString(SI_LIBFURY_W_DECONSTRUCT), title = GetString(SI_FURYSQUALITYOFLIFE_WHAT_SELECT_ALL_LEAVES_ALONE),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ALWAYS_ITEMS_YOU_LOCKED_IN_THE),
          GetString(SI_FURYSQUALITYOFLIFE_UNLESS_YOU_ALLOW_IT_IN_THE),
          GetString(SI_FURYSQUALITYOFLIFE_IF_YOU_TURN_THEM_ON_GEAR),
          GetString(SI_FURYSQUALITYOFLIFE_AFTER_EACH_CLICK_A_CHAT_LINE),
      } },
    { box = GetString(SI_LIBFURY_W_DECONSTRUCT), title = GetString(SI_FURYSQUALITYOFLIFE_AUTO_DECONSTRUCT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ITS_OWN_SWITCH_WHEN_YOU_OPEN),
          GetString(SI_FURYSQUALITYOFLIFE_A_POP_UP_ASKS_FIRST_LISTING),
          GetString(SI_FURYSQUALITYOFLIFE_IT_WAITS_UNLESS_METICULOUS_DISASSEMBLY_IS),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_REFINE_ALL),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_REFINE_ALL_BUTTON_ON_THE),
          GetString(SI_FURYSQUALITYOFLIFE_IT_ONLY_SELECTS_NOTHING_IS_REFINED),
          GetString(SI_FURYSQUALITYOFLIFE_AUTO_REFINE_ITS_OWN_SWITCH_WHEN),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_AUTO_INVITE),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_INVITE_BY_CODE_ANYONE_WHO_TYPES),
          GetString(SI_FURYSQUALITYOFLIFE_FILL_TO_SAYS_HOW_FAR_IT),
          GetString(SI_FURYSQUALITYOFLIFE_IT_STARTS_TURNED_OFF_AT_EVERY),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_LEADS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_WINDOW_WITH_EVERY_ANTIQUITY_LEAD),
          GetString(SI_FURYSQUALITYOFLIFE_FQOL_LEADS_OR_A_KEY_OPENS),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_SURVEY_MAPS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_SMALL_LIST_ON_SCREEN_OF),
          GetString(SI_FURYSQUALITYOFLIFE_AT_A_SURVEY_SPOT_A_NODE),
          GetString(SI_FURYSQUALITYOFLIFE_NEEDS_THE_GAME_IN_ENGLISH),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_FISHING), title = GetString(SI_FURYSQUALITYOFLIFE_BITE_ALERT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_PLAYS_A_SOUND_AND_FLASHES_FISH),
          GetString(SI_FURYSQUALITYOFLIFE_THE_SETTINGS_LET_YOU_PICK_THE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_FISHING), title = GetString(SI_FURYSQUALITYOFLIFE_THE_RIGHT_BAIT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LOOK_AT_A_FISHING),
          GetString(SI_FURYSQUALITYOFLIFE_WITH_NEITHER_IN_THE_BAG_SIMPLE),
          GetString(SI_FURYSQUALITYOFLIFE_THE_BAIT_IS_CHOSEN_ONCE_EACH),
          GetString(SI_FURYSQUALITYOFLIFE_THE_WATER_IS_READ_FROM_THE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_FISHING), title = GetString(SI_FURYSQUALITYOFLIFE_BAG_WARNING_AND_RARE_FISH),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_BAG_WARNING_WHEN_A_FISH_BITES),
          GetString(SI_FURYSQUALITYOFLIFE_RARE_FISH_WHEN_A_RARE_FISH),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_FISHING), title = GetString(SI_FURYSQUALITYOFLIFE_FILLET_ALL_AND_AUTO_FILLET),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_FILLET_ALL_A_BUTTON_ON_THE),
          GetString(SI_FURYSQUALITYOFLIFE_AUTO_FILLET_ITS_OWN_SWITCH_EACH),
          GetString(SI_FURYSQUALITYOFLIFE_BOTH_STOP_WHEN_YOUR_BAG_GETS),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_QUEUE_ALERT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_THE_DUNGEON_FINDER_A_BATTLEGROUND),
          GetString(SI_FURYSQUALITYOFLIFE_IT_HAS_ITS_OWN_SOUND_CHOICE),
          GetString(SI_FURYSQUALITYOFLIFE_ACCEPT_THE_READY_CHECK_ITS_OWN),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_ARMOR_LOCK),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ONE_CLICK_PUTS_THE_GAME_S),
          GetString(SI_FURYSQUALITYOFLIFE_UNLOCK_WHAT_I_M_WEARING_TAKES),
          GetString(SI_FURYSQUALITYOFLIFE_TURN_ON_BUTTONS_ON_THE_INVENTORY),
          GetString(SI_FURYSQUALITYOFLIFE_IT_LOCKS_WHAT_IS_WORN_AT),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_A_TO_Z),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_PUTS_THE_NORMAL_AND_VETERAN_DUNGEON),
          GetString(SI_FURYSQUALITYOFLIFE_ITS_OWN_SWITCH_SHOWS_DUNGEONS_THAT),
          GetString(SI_FURYSQUALITYOFLIFE_ANOTHER_SWITCH_ADDS_DAILY_AFTER_TODAY),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ADDS_A_STICKERBOOK_QUEUE_DROP_DOWN),
          GetString(SI_FURYSQUALITYOFLIFE_THE_LISTS_MISSING_SET_PIECES_NORMAL),
          GetString(SI_FURYSQUALITYOFLIFE_IT_READS_THE_GAME_S_OWN),
          GetString(SI_FURYSQUALITYOFLIFE_ONLY_THE_GROUP_LEADER_OR_YOU),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CLOUDREST_BAR_SWAP),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_IN_CLOUDREST_VOLTAIC_OVERLOAD_HURTS_YOU),
          GetString(SI_FURYSQUALITYOFLIFE_IT_ONLY_LISTENS_INSIDE_CLOUDREST_EVERYWHERE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_COMBAT_LOG),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_S_OWN_COMBAT_LOG),
          GetString(SI_FURYSQUALITYOFLIFE_PICK_THE_PLACES_IN_THE_SETTINGS),
          GetString(SI_FURYSQUALITYOFLIFE_GROUP_DUNGEONS_TRIALS_AND_ARENAS_EACH),
          GetString(SI_FURYSQUALITYOFLIFE_A_LOG_MARKER_ON_SCREEN_ITS),
          GetString(SI_FURYSQUALITYOFLIFE_THE_FILE_GROWS_FAST_HUNDREDS_OF),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GROUP_NAMES),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_SHOWS_NAMES_INSTEAD_OF_CHARACTER_NAMES),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CHEST_AND_HEAVY_SACK),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ADDONS_CAN_T_SEND_CHAT_BY),
          GetString(SI_FURYSQUALITYOFLIFE_CHESTS_WHEN_YOU_FINISH_PICKING_A),
          GetString(SI_FURYSQUALITYOFLIFE_HEAVY_SACKS_WHEN_YOU_LOOT_A),
          GetString(SI_FURYSQUALITYOFLIFE_YOU_CAN_CHANGE_BOTH_TEXTS_IN),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_WHO_PULLED),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_IN_GROUP_DUNGEONS_TRIALS_AND_ARENAS),
          GetString(SI_FURYSQUALITYOFLIFE_IT_GOES_BY_THE_FIRST_DAMAGE),
          GetString(SI_FURYSQUALITYOFLIFE_YOU_CAN_SKIP_IT_WHEN_A),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_RUN_SUMMARY),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_RUN_DESC),
          GetString(SI_FURYSQUALITYOFLIFE_RUN_GUIDE_2),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_SKILL_BARS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_OUR_OWN_ACTION_BAR_IN_TWO),
          GetString(SI_FURYSQUALITYOFLIFE_EVERY_SLOT_SHOWS_HOW_LONG_ITS),
          GetString(SI_FURYSQUALITYOFLIFE_IT_ONLY_SHOWS_YOUR_KEYS_STILL),
          GetString(SI_FURYSQUALITYOFLIFE_THE_TIMERS_COME_FROM_THE_GAME),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_OUR_OWN_GROUP_FRAMES_ONE_ROW),
          GetString(SI_FURYSQUALITYOFLIFE_UP_TO_4_MEMBERS_THEY_STAND),
          GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_GROUP_FRAMES),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GF_BOX),   -- 2026.12.20.01
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_GF_DESC),
          GetString(SI_FURYSQUALITYOFLIFE_GF_GUIDE_2),
          GetString(SI_FURYSQUALITYOFLIFE_GF_GUIDE_3),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GROUP_FRAMES), title = GetString(SI_FURYSQUALITYOFLIFE_GROUP_COMPANIONS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_EVERY_COMPANION_IN_YOUR_GROUP_YOURS),
          GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_COMPANION_FRAME),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_RESOURCE_BARS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_YOUR_OWN_FRAME_CLASS_ICON_NAME),
          GetString(SI_FURYSQUALITYOFLIFE_HIDE_THE_GAME_S_RESOURCE_BARS),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_SIDE_PANEL),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_SMALL_UPRIGHT_BAR_OF_SIX),
          GetString(SI_FURYSQUALITYOFLIFE_COMPANION_CLICK_IT_FOR_A_MENU),
          GetString(SI_FURYSQUALITYOFLIFE_DIFFICULTY_SHOWS_NORMAL_OR_VETERAN_CLICK),
          GetString(SI_FURYSQUALITYOFLIFE_EMOTES_CLICK_IT_FOR_YOUR_FAVORITE),
          GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_GUIDE),
          GetString(SI_FURYSQUALITYOFLIFE_ROLE_SHOWS_YOUR_GROUP_FINDER_ROLE),
          GetString(SI_FURYSQUALITYOFLIFE_TOOLS_CLICK_IT_FOR_A_MENU),
          GetString(SI_FURYSQUALITYOFLIFE_THE_BUTTONS_NEED_THE_MOUSE_CURSOR),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_STACK_TRACKER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_SMALL_ROW_FOR_EACH_CLASS),
          GetString(SI_FURYSQUALITYOFLIFE_A_ROW_SHOWS_WHILE_ITS_SKILL),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_STACK_TRACKER), title = GetString(SI_FURYSQUALITYOFLIFE_CRUX_COUNTER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_FOR_ARCANISTS_PUTS_THE_NUMBER_OF),
      } },
    { box = GetString(SI_LIBFURY_W_ARMORY_STYLE),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_THE_GAME_S_ARMORY_SAVES_YOUR),
          GetString(SI_FURYSQUALITYOFLIFE_LOADING_THE_BUILD_PUTS_THEM_BACK),
          GetString(SI_FURYSQUALITYOFLIFE_ITS_OWN_SWITCH_SHOWS_CURRENT_BUILD),
          GetString(SI_FURYSQUALITYOFLIFE_SHOW_THE_SAVED_LOOK_ON_THE),
          GetString(SI_FURYSQUALITYOFLIFE_SORT_THE_ARMORY_BUILDS_ADDS_SORT),
          GetString(SI_FURYSQUALITYOFLIFE_SUGGEST_BUILD_NAMES_ADDS_SUGGEST_A),
          GetString(SI_FURYSQUALITYOFLIFE_BUILDS_YOU_SAVED_BEFORE_TURNING_IT),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_BIND),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_GEAR_THAT_BINDS_WHEN_EQUIPPED_ONLY),
          GetString(SI_FURYSQUALITYOFLIFE_LOCKED_AND_STOLEN_ITEMS_ARE_LEFT),
          GetString(SI_FURYSQUALITYOFLIFE_BOUND_ITEMS_CAN_T_BE_TRADED),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_HIDDEN_GAME_SETTINGS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_THE_SETTINGS_PAGE_SHOWS_A_FEW),
          GetString(SI_FURYSQUALITYOFLIFE_THEY_ARE_SAVED_BY_THE_GAME),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_FOOD),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_AUTO_EAT_EAT_A_FOOD_YOURSELF),
          GetString(SI_FURYSQUALITYOFLIFE_WITH_INSTANCES_ONLY_IT_FORGETS_YOUR),
          GetString(SI_FURYSQUALITYOFLIFE_ADDONS_CAN_ONLY_USE_ITEMS_OUTSIDE),
          GetString(SI_FURYSQUALITYOFLIFE_WHERE_PICKS_GROUP_DUNGEONS_TRIALS_ARENAS),
          GetString(SI_FURYSQUALITYOFLIFE_NO_FOOD_WARNING_WHEN_YOU_ARRIVE),
          GetString(SI_FURYSQUALITYOFLIFE_IT_KNOWS_NEARLY_EVERY_FOOD_AND),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_REMINDERS), title = GetString(SI_FURYSQUALITYOFLIFE_RESEARCH_REMINDER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_FEW_SECONDS_AFTER_YOU_LOG),
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_RESEARCH_FINISHES_WHILE_YOU),
          GetString(SI_FURYSQUALITYOFLIFE_IT_SHOWS_AS_A_SMALL_POP),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_REMINDERS), title = GetString(SI_FURYSQUALITYOFLIFE_RIDING_REMINDER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_FEW_SECONDS_AFTER_YOU_LOG_2),
          GetString(SI_FURYSQUALITYOFLIFE_POP_UP_OR_CHAT_LINE_THE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_AUTO_REPAIR),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_PIECE_OF_GEAR_YOU),
          GetString(SI_FURYSQUALITYOFLIFE_A_CROWN_REPAIR_KIT_FROM_THE),
          GetString(SI_FURYSQUALITYOFLIFE_OF_THE_ORDINARY_KITS_THE_CHEAPEST),
          GetString(SI_FURYSQUALITYOFLIFE_GEAR_IN_YOUR_BAG_TOO_ALSO),
          GetString(SI_FURYSQUALITYOFLIFE_REPAIR_AT_MERCHANTS_WORKS_WITHOUT_AUTO),
          GetString(SI_FURYSQUALITYOFLIFE_IT_WAITS_WHILE_YOU_ARE_IN),
          GetString(SI_FURYSQUALITYOFLIFE_WHERE_PICKS_GROUP_DUNGEONS_TRIALS_ARENAS),
          GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_KITS_WARNING_WHEN_GEAR),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_AUTO_CHARGE_WEAPONS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_AN_ENCHANTED_WEAPON_YOU_HAVE),
          GetString(SI_FURYSQUALITYOFLIFE_ORDINARY_FILLED_SOUL_GEMS_GO_FIRST),
          GetString(SI_FURYSQUALITYOFLIFE_IT_WAITS_WHILE_YOU_ARE_IN_2),
          GetString(SI_FURYSQUALITYOFLIFE_WHERE_PICKS_GROUP_DUNGEONS_TRIALS_ARENAS_2),
          GetString(SI_FURYSQUALITYOFLIFE_FQOL_CHARGEDEBUG_LISTS_YOUR_WEAPONS_CHARGE),
          GetString(SI_FURYSQUALITYOFLIFE_OUT_OF_SOUL_GEMS_WARNING_WHEN),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_DISMISS_PETS_AND_COMPANIONS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_IN_TRIALS_AND_IF_YOU_PICK),
          GetString(SI_FURYSQUALITYOFLIFE_IN_A_FULL_GROUP_THE_GAME),
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEAVE_FOR_ANYWHERE_ELSE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_MAIL_NOTIFICATIONS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_DELETING_A_MAIL_WITH_NOTHING_ATTACHED),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), title = GetString(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_LEAVE_GROUP_FROM_THE_GROUP_WINDOW),
          GetString(SI_FURYSQUALITYOFLIFE_LEAVING_INSIDE_A_DUNGEON_TRIAL_OR),
          GetString(SI_FURYSQUALITYOFLIFE_THERE_IS_ALSO_A_LEAVE_GROUP),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GROUP_NOTIFICATIONS), title = GetString(SI_FURYSQUALITYOFLIFE_LARGE_GROUP),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_INVITING_A_FIFTH_PLAYER_SENDS_THE),
          GetString(SI_FURYSQUALITYOFLIFE_ITS_OWN_SWITCH_HIDES_THE_CHAT),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_TRAVEL_TO_GROUP_LEADER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_JOIN_A_GROUP_WHOSE),
          GetString(SI_FURYSQUALITYOFLIFE_GROUP_FINDER_GROUPS_USE_THE_GAME),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_FRIENDS_NOTIFICATION),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_HIDES_THE_CHAT_LINES_THAT_SAY),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_WAYSHRINE_CONFIRMATION),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_AT_A_WAYSHRINE_PICKING_A_PLACE),
          GetString(SI_FURYSQUALITYOFLIFE_TRAVEL_FROM_THE_MAP_AWAY_FROM),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_AUTO_CONFIRM),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_IMPROVE_RETRAIT_OR_ENCHANT),
          GetString(SI_FURYSQUALITYOFLIFE_KEYBOARD_INTERFACE_ONLY),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_SNEAK_AUTO_LOOT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHILE_YOU_ARE_HIDDEN_CROUCHED_WITH),
          GetString(SI_FURYSQUALITYOFLIFE_TAKING_STOLEN_ITEMS_CAN_EARN_A),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_LOOT_HISTORY),   -- 2026.12.22.02: it had no page
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_FURYS_LOOT_HISTORY_A_SMALL_WINDOW_THAT),
          GetString(SI_FURYSQUALITYOFLIFE_LOOT_GUIDE_2),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_BOOKS_NOTES_AND_LETTERS_YOU_OPEN),
          GetString(SI_FURYSQUALITYOFLIFE_WANT_TO_READ_ONE_OPEN_THE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CLOSE_BOOKS), title = GetString(SI_FURYSQUALITYOFLIFE_CLOSE_MOTIF_BOOKS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_LEARN_A_CRAFTING_MOTIF),
          GetString(SI_FURYSQUALITYOFLIFE_EVERY_OTHER_BOOK_YOU_READ_FROM),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CONTAINERS_2),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN),
          GetString(SI_FURYSQUALITYOFLIFE_PRESS_IT_AGAIN_TO_STOP_IT),
          GetString(SI_FURYSQUALITYOFLIFE_ALSO_FQOL_OPENALL_AND_A_KEY),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CONTAINERS_2), title = GetString(SI_FURYSQUALITYOFLIFE_BONUS_CONTAINERS_2),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_OPEN_BONUS_CONTAINERS_AS_THEY_LAND),
          GetString(SI_FURYSQUALITYOFLIFE_ONLY_OUT_OF_COMBAT_WHEN_YOU),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_ORDER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_CRAFT_DESC),
          GetString(SI_FURYSQUALITYOFLIFE_CRAFT_GUIDE_2),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_A_BUTTON_ON_THE_INVENTORY_SCREEN_2),
          GetString(SI_FURYSQUALITYOFLIFE_NO_POP_UP_ASKS_FIRST_AND),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_DESC),
          GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_GUIDE_2),
          GetString(SI_FURYSQUALITYOFLIFE_HOUSE_LIGHTS_PANEL_NOTE),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_COMPANION_RAPPORT),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_EACH_TIME_YOUR),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_SKIP_THE_FIRST_DIALOG),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_TALKING_TO_A_BANKER_MERCHANT_STABLE),
          GetString(SI_FURYSQUALITYOFLIFE_HOLD_SHIFT_AS_YOU_START_TALKING),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_TOME_CHALLENGES),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_A_TAMRIEL_TOMES_CHALLENGE_WEEKLY),
          GetString(SI_FURYSQUALITYOFLIFE_ONE_CHAT_LINE_SAYS_WHAT_WAS),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_GEAR_CHECK),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_WHEN_YOU_ARRIVE_IN_A_GROUP),
          GetString(SI_FURYSQUALITYOFLIFE_ARMOR_WEIGHT_FOR_MY_ROLE_ITS),
          GetString(SI_FURYSQUALITYOFLIFE_ALSO_WHEN_THE_QUEUE_POPS_ITS),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_QUEST_TRACKER_IN_TRIALS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_HIDES_THE_QUEST_TRACKER_TOP_RIGHT),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_QUICKSLOT_PICKER),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_SMALL_BOXES_ON_THE_GAME_SCREEN),
          GetString(SI_FURYSQUALITYOFLIFE_UP_AND_DOWN_OR_SIDE_BY),
      } },
    { box = GetString(SI_FURYSQUALITYOFLIFE_CHAT_WINDOWS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_UP_TO_THREE_EXTRA_WINDOWS_EACH),
          GetString(SI_FURYSQUALITYOFLIFE_FIRST_MAKE_THE_TABS_A_WINDOW),
          GetString(SI_FURYSQUALITYOFLIFE_EACH_WINDOW_IS_A_COPY_THE),
          GetString(SI_FURYSQUALITYOFLIFE_THE_WINDOWS_LOOK_TORN_OFF_YOUR),
          GetString(SI_FURYSQUALITYOFLIFE_DRAG_THE_TAB_ON_TOP_TO),
          GetString(SI_FURYSQUALITYOFLIFE_HISTORY_THE_LINES_OF_THE_LAST),
      } },
    { box = "Overview", title = GetString(SI_FURYSQUALITYOFLIFE_IF_OTHER_ADDONS_DO_THE_SAME),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_IF_ANY_OTHER_ADDONS_HAVE_THE),
      } },
    { box = "Overview", title = GetString(SI_FURYSQUALITYOFLIFE_COMMANDS_AND_KEYS),
      lines = {
          GetString(SI_FURYSQUALITYOFLIFE_FQOL_OPENS_OR_CLOSES_THIS_WINDOW),
          GetString(SI_FURYSQUALITYOFLIFE_FQOL_LOG_TURNS_THE_COMBAT_LOG),
          GetString(SI_FURYSQUALITYOFLIFE_UNDER_CONTROLS_FURY_S_ADDONS_FURY),
          GetString(SI_FURYSQUALITYOFLIFE_THE_SELECT_ALL_BUTTONS_ARE_PART),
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
    QOL.FillChatTabChoices()   -- 2026.12.11.06: a chat tab made since login shows in the Chat windows lists
    QOL.FillAssistantChoices() -- 2026.12.12.05: only the assistants you own
    for _, fill in ipairs(QOL.gfListFills or {}) do fill() end   -- the Group finder lists as they are now
    QOL.settingsWindow:Show()
end

function QOL.HideStart()
    QOL.settingsWindow:Hide()
end

function QOL.ToggleStart()
    if sv.walkthroughPending then QOL.ShowWalkthrough() return end
    QOL.FillChatTabChoices()
    QOL.FillAssistantChoices()
    for _, fill in ipairs(QOL.gfListFills or {}) do fill() end
    QOL.settingsWindow:Toggle()
end

------------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------------
-- 2026.12.22.02: the troubleshooting commands (binddebug, chargedebug, fishdebug, fooddebug,
-- lightsdebug, rundebug, sackdebug, stickerdebug, armorycheck, writcheck) still work but are
-- no longer listed here; the README has them.
local function Help()
    Say(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), QOL.title, QOL.version))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_OPEN_OR_CLOSE_THE_MAIN))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_START_THE_START_HERE_GUIDE))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_SETTINGS_OPEN_THE_SETTINGS_IN))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_SELECT_SELECT_ALL_ON_THE))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_LOCK_LOCK_EVERYTHING_YOU_ARE))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_UNLOCK_UNLOCK_EVERYTHING_YOU_ARE))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_LOG_TURN_THE_COMBAT_LOG))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_BIND_BIND_YOUR_UNCOLLECTED_SET))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_OPENALL_OPEN_EVERY_CONTAINER_IN))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_FILLET_FILLET_EVERY_FISH_IN))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_DESTROYWRITS_DESTROY_EVERY_EVENT_WRIT))
    Say(GetString(SI_FURYSQUALITYOFLIFE_HE_SLASH))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_LIGHTS_TURN_ON_EVERY_LIGHT))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_STYLES_THE_LOOK_SAVED_WITH))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_GEARCHECK_CHECK_YOUR_GEAR_NOW))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_SURVEYS_SHOW_OR_HIDE_THE))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_LEADS_OPEN_OR_CLOSE_THE))
    Say(GetString(SI_FURYSQUALITYOFLIFE_RUN_HELP))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FAUTOINVITE_OPEN_OR_CLOSE_THE_AUTO))
    Say(GetString(SI_FURYSQUALITYOFLIFE_GF_SLASH))   -- 2026.12.22.07: was missing from this list
    Say(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SLASH))
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_PLEDGES_TODAY_S_AND_TOMORROW))
    QOL.Theme.SlashHelp("/fqol", "move")   -- 2026.12.21.08 (one-product review, B2): the shared "move" line
    Say(GetString(SI_FURYSQUALITYOFLIFE_FQOL_HELP_THIS_LIST))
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
    elseif cmd == "move" then
        QOL.StartMoving()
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
    elseif cmd == "destroywrits" then
        QOL.DestroyEventWrits()
    elseif cmd == "houseeditor" then
        QOL.ToggleHouseEditor()
    elseif cmd == "lights" then
        QOL.HouseLightsOn()
    elseif cmd == "lightsoff" then
        QOL.HouseLightsOff()
    elseif cmd == "lightsdebug" then
        QOL.HouseLightsDebug()
    elseif string.sub(cmd, 1, 12) == "lightsdebug " then
        QOL.HouseLightsDebug(string.sub(cmd, 13))   -- only furnishings whose name has these words
    elseif cmd == "bind" then
        QOL.BindForCollection()
    elseif cmd == "binddebug" then
        QOL.BindDebug()
    elseif (cmd == "styles" or cmd == "armorycheck") and QOL.ArmoryMoved() then
        -- an older Fury's Armory Toolset still runs its own copy of Armory style
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_ARMORY_STYLE_HAS_MOVED_TYPE_FARMORY), cmd))
    elseif cmd == "styles" then
        QOL.ShowArmoryLooks()
    elseif cmd == "armorycheck" then
        QOL.ArmoryCheck()
    elseif cmd == "chargedebug" then
        QOL.ChargeDebug()
    elseif cmd == "writcheck" then
        QOL.WritCheck()
    elseif cmd == "fooddebug" then
        QOL.FoodDebug()
    elseif cmd == "sackdebug" then
        QOL.SackDebug()
    elseif cmd == "craftorder" then
        QOL.ToggleCraftOrder()
    elseif cmd == "lastrun" then
        QOL.ToggleRunSummary()
    elseif cmd == "rundebug" then
        QOL.RunSummaryDebug()
    elseif cmd == "leads" then
        QOL.ToggleLeads()
    elseif cmd == "autoinvite" then
        QOL.ToggleAutoInvite()
    elseif cmd == "surveys" then
        QOL.ToggleSurveys()
    elseif cmd == "pledges" then
        QOL.PledgesChat()
    elseif cmd == "stickerdebug" then
        QOL.StickerbookDebug()
    elseif cmd == "gearcheck" then
        QOL.GearCheckNow()
    elseif cmd == "fishdebug" then
        QOL.FishDebug()
    elseif QOL.Theme.SlashWord(cmd) then
        -- 2026.12.21.08 (one-product review, B2): the same words after every Fury command (LibFury): config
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
    if QOL.Theme.Welcome(sv, "welcomed", GetString(SI_FURYSQUALITYOFLIFE_WELCOME_EVERYTHING_STARTS_TURNED_OFF_TYPE)) then
        sv.walkthroughPending = true
    end
    -- 2026.12.22.02: once, Armory style's settings and looks come back from Fury's Armory Toolset
    QOL.ArmoryBringBack()
end

QOL.defaults = defaults   -- 2026.12.12.09: Reset places reads the first places

local function OnAddOnLoaded(_, name)
    if name ~= QOL.name then return end
    EVENT_MANAGER:UnregisterForEvent(QOL.name, EVENT_ADD_ON_LOADED)

    sv = QOL.Theme.SavedVars("FurysQualityOfLife_SV")
    -- 2026.12.12.11: Fillet all got its own switch; it starts the way the shared Open all switch was
    if sv.filletButton == nil then sv.filletButton = sv.openAll == true end
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end
    -- 2026.12.12.09: moving is one mode for all windows now (MoveMode.lua); nothing starts unlocked
    for _, key in ipairs(QOL.MOVE_KEYS) do sv[key] = false end
    QOL.RegisterMover()   -- 2026.12.12.28: joins the shared Move my windows screen (LibFury)
    QOL.StartGameWindows()   -- 2026.12.12.28: the game's prompts, revive bar, death panel where you put them
    QOL.AddGameWindowsButton()   -- 2026.12.12.29: Game windows shown/hidden on the move banner


    -- 2026.12.17.01: the Intricate gear and Ornate gear switches became Traits to keep; one that
    -- was on starts ticked there
    local saved = QOL.SV()
    if saved.skipIntricate or saved.skipOrnate then
        local keep = saved.keepTraits or {}
        if saved.skipIntricate then keep.Intricate = true end
        if saved.skipOrnate then keep.Ornate = true end
        saved.keepTraits = keep
    end
    saved.skipIntricate, saved.skipOrnate = nil, nil
    QOL.InitSelectAll()
    QOL.RefreshAutoRefine()   -- 2026.12.13.04
    QOL.RefreshAutoDecon()    -- 2026.12.13.05
    -- 2026.12.13.07: the writ wait is always on (Albert), so its two switches are gone
    QOL.SV().refineNoWrit, QOL.SV().deconNoWrit = nil, nil
    QOL.InitFishing()
    QOL.RefreshQueueAlert()
    QOL.RefreshQueueAccept()
    QOL.InitLocks()
    QOL.InitDungeons()
    QOL.InitCombatLog()
    QOL.InitGroupNames()
    QOL.InitCallouts()
    QOL.InitWhoPulled()
    QOL.InitRunSummary()   -- 2026.12.19.11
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
    QOL.InitChatWindows()
    QOL.InitLootHistory()   -- 2026.12.17.13
    QOL.InitGroupFinder()   -- 2026.12.20.01
    QOL.InitGroupFrames()
    QOL.InitResourceBars()
    QOL.InitSidePanel()
    -- 2026.12.13.11: a game that was only reloaded (not restarted) after the update has not read
    -- AutoInvite.lua yet; skip it then instead of stopping here (settings below must still load).
    QOL.InitAutoInvite()   -- 2026.12.13.10
    QOL.InitCraftOrder()   -- 2026.12.22.04
    -- 2026.12.22.11: a game only reloaded after the update has not read the new files yet
    if QOL.InitHouseEditor then QOL.InitHouseEditor() end
    QOL.InitGearSets()     -- 2026.12.22.09: LibFury.Gear (Albert)
    -- 2026.12.14.14: ideas from Kyzderp's Derps
    QOL.InitQuestTracker()
    QOL.InitRapport()
    QOL.InitGearCheck()
    QOL.InitQuickPicker()
    QOL.InitTome()   -- 2026.12.16.03
    QOL.InitSettings()

    QOL.Theme.Slash(Slash, "/furyqol", "/fqol", "/qol")   -- 2026.12.08.01: /qol only when it is free
    EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
