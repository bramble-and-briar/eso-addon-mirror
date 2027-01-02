-- Fury's Quality of Life
-- Small comforts for everyday play, each one a switch on the settings page. Every switch starts
-- turned off, so the addon does nothing until you pick what you want.

FurysQualityOfLife = {}
local QOL = FurysQualityOfLife

QOL.name    = "FurysQualityOfLife"
QOL.title   = "Fury's Quality of Life"
QOL.version = "2027.01.02.02"

-- A word put inside a sentence in lower case. German writes nouns with a capital letter, so it stays
-- as it is there.
function QOL.Lower(text)
    if LibFury.LANG == "de" then return text end
    return zo_strlower(text)
end

-- Everything a new install starts with. Every switch is off; the "take" switches are extra
-- kinds of items Select all may pick up, so off is the careful choice.
local defaults = {
    -- Crafting order (CraftOrder.lua): the list's sorting; the orders are craftOrders
    craftSort = "time", craftDown = true,
    craftAsk = true,           -- a pop-up asks before a station makes the pieces of an order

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
    -- Jewelry and glyphs have their own best quality once set (maxQualityJewelry, maxQualityGlyphs);
    -- until then they follow maxQuality

    -- The screens the buttons show on (all ticked, as before)
    atBlacksmith = true,
    atClothier = true,
    atWoodworking = true,
    atJewelry = true,
    atEnchanting = true,
    atAssistant = true,
    refineAll = false,         -- Refine all button on the Refine tab of the four smithing stations
    listSelected = false,      -- chat lines with a link of each item Select all put in the slot

    -- Auto refine at a smithing station the player opens, and its checks
    autoRefine = false,
    refineNeedMeticulous = true,   -- only with Meticulous Disassembly maxed
    refineNeedExtraction = true,   -- only with the craft's extraction passive maxed
    refineNeedRoom = true,         -- not with under 5 free bag slots (unless ESO Plus)
    refineSkipGrains = false,      -- leave jewelry grains for the player

    -- Auto deconstruct at a deconstruct screen the player opens, and its checks
    autoDecon = false,
    deconAsk = true,               -- a pop-up asks first
    autoDeconQuality = ITEM_FUNCTIONAL_QUALITY_MAGIC,   -- its own best quality, never above Select all's
    deconNeedMeticulous = true,
    deconNeedExtraction = true,
    deconNeedRoom = true,
    deconSkipCrafted = true,       -- crafted gear stays out, whatever Select all takes
    deconBank = false,             -- also deconstruct from the bank

    -- More kinds Select all leaves out (off = picked up, as before)
    skipTradeable = false,     -- gear you can still trade with your group
    skipBound = false,         -- bound gear
    skipRetraited = false,     -- gear whose trait was changed
    skipReconstructed = false, -- gear made at a reconstruction station
    -- KeepTraits = { [key] = true } (Traits to keep; nil = none), took over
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
    dungeonDaily = false,      -- "(daily)" after today's three pledges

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
    -- These change the game's own menus, so they start turned off again like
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
    pullBossOnly = false,      -- only fights with a boss
    pullSkipTank = false,      -- say nothing when a tank pulled
    pullHideUnknown = false,   -- say nothing when it couldn't tell
    -- pullGroupMs / pullSelfMs: learned report times, written by WhoPulled.lua

    -- Run summary (RunSummary.lua). runs (kept score cards, newest first) and runNow (the run in
    -- progress) are made as they are needed.
    runSummary = false,
    runShow = "end",          -- "end": pop up when a run ends, "open": only when opened
    runKeep = 10,              -- runs kept
    shareNumbers = false,      -- your damage and healing go to your group (GroupShare.lua)

    -- Both bars (our own two-row action bar)
    barWidget = false,
    barHideGame = false,       -- hide the game's own action bar
    barLock = false,           -- the mouse can't move or remove skills on our bars
    barQuickslot = false,      -- the quickslot on the left
    barKeys = false,           -- key labels under the bottom row
    barUltPoints = false,      -- your ultimate points, once beside both ultimates
    barUltCost = false,        -- each ultimate's cost on it
    barStyles = false,         -- the icon of the skill style you equipped
    barToggles = false,        -- a gold frame on toggles that are on
    barUltLoop = false,        -- the game's green loop on a ready ultimate
    barTimerLook = "current",  -- Timer look (current, bright, big, corner)
    barScale = 100,
    barMove = false,
    barX = 0,
    barY = -110,

    -- Group frames and group companions
    groupFrames = false,
    groupHideGame = false,     -- hide the game's group frames while you are in a group
    groupAlways = false,       -- show your own row when you are not in a group
    groupFade = false,         -- fade members out of support range
    groupDeathSound = false,   -- a sound when a group member dies
    groupMove = false,
    groupCompanions = false,
    companionHideGame = false, -- hide the game's own companion frame
    companionMove = false,
    -- groupX/groupY, companionX/companionY: saved places, none until moved

    -- Resource bars
    resBars = false,
    resHideGame = false,       -- hide the game's health, magicka and stamina bars
    resMove = false,
    -- resX/resY: saved place, none until moved

    -- Housefly: Fly.lua. flyLeft = { house, key, home }: the ride to put back
    safeFall = false,

    -- House editor: HouseEditor.lua (the work) + HouseEditor*.lua (one file per tab)
    houseEditor = false,
    houseMatRange = 0,   -- Dueling Mat state for "on": 0 all, 1 close, 2 mid, 3 far
    heWithEditor = true,       -- opens beside the game's housing editor (while the feature is on)
    -- heBackups[house] = { auto = {...}, named = {...} }: packed backups; heCopies: copies for other
    -- houses, packed the same way; heLayout, heStep, heTurn, heNear, heTab, heX/heY, heHelperKinds,
    -- heHelperSet, heHelperTicks, heHelperShape: the window's choices

    -- Side panel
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
    bindAtVendor = false,      -- look through the bag when a vendor opens
    bindTradeable = false,     -- also bind group loot that can still be traded
    bindQuality = ITEM_FUNCTIONAL_QUALITY_ARTIFACT,   -- nothing better than this is bound

    -- Food
    foodEat = false,           -- eat again before the food buff runs out
    foodDungeons = true,       -- where to eat: one check box per kind of place
    foodTrials = true,
    foodArenas = true,
    foodEndless = true,
    foodBGs = true,
    foodElsewhere = false,     -- any other place
    foodFight = false,         -- a fight started without food: the key in the fight, or eat after it
    foodTank = 0,              -- default food per role: item id, 0 = none
    foodHealer = 0,
    foodDps = 0,
    foodMinutes = 5,           -- eat again with this many minutes left
    foodWarn = false,          -- pop-up and chat line when you arrive in an instance without food
    foodWarnSound = "NEW_NOTIFICATION",
    foodWarnRepeat = 3,        -- warn again every this many minutes until you eat (0 = once)

    -- Auto repair with repair kits
    repairKits = false,
    repairWhere = "instance",  -- "instance" or "always"
    repairAt = 25,             -- repair a piece at or below this durability (%)
    repairCrownFirst = false,  -- Crown Repair Kits before the ordinary kits
    repairBag = false,         -- also gear in the backpack (ordinary kits only)
    repairMerchant = false,    -- pay gold to repair everything at a merchant

    -- Auto charge weapons with soul gems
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

    -- Ideas from Bandits User Interface ("Automation")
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
    destroyConfirm = false,    -- type DESTROY for valuable items
    stolenSneak = false,       -- take stolen items too while hidden
    booksClose = false,        -- close books found in the world at once
    motifBooksClose = false,   -- close the book page of a motif you learn
    openAll = false,           -- Open all button on the inventory screen (Fillet all before too)
    filletButton = false,      -- Fillet all button, its own switch in Fishing
    openAllSlots = 5,          -- stop at this many free bag slots
    destroyWrits = false,      -- Destroy event writs button on the inventory screen
    autoFillet = false,        -- fillet each fish as it lands
    researchRemind = false,    -- empty research slots with traits left to learn
    researchPopup = true,      -- as a pop-up (unticked: a chat line)
    ridingRemind = false,      -- riding lesson ready
    ridingPopup = true,
    stickerQueue = false,      -- Stickerbook queue drop-down in the Dungeon Finder
    cloudrestSwap = false,     -- lock the bar swap after one swap during Voltaic Overload
    wolfPounce = false, wolfBack = false, wolfHunger = false, wolfHungerWait = 2, wolfFrenzy = false,   -- Werewolf.lua
    -- Survey maps (Surveys.lua), moved here from Inventory Ledger
    surveys = false, surveysShown = true, surveysMove = false, surveysWorldMap = false,
    surveysShowSurveys = true, surveysShowMaps = true, surveysHereFirst = true,
    surveysSortBy = "name", surveysThenBy = "surveys", surveysFormat = "<<1>>: <<2>> - <<3>> / <<4>>",
    surveysBank = false, surveysAlts = false,
    surveysCounter = true,
    surveysAlertWhen = "last", surveysAlertScreen = false, surveysAlertSound = false,
    surveysSound = "NEW_NOTIFICATION", surveysX = 0, surveysY = -200,
    -- Leads window (Leads.lua); the window's own picks are remembered as you make them Auto invite
    -- window (AutoInvite.lua; the settings themselves are LibFury's)
    autoInvite = false,
    leads = false, leadsShow = "find", leadsZone = "", leadsObvious = false, leadsLore = false, leadsOnce = false,
    leadsSort = "name", leadsSortUp = true,
    -- Chat windows (ChatWindows.lua, ChatTabs.lua). Positions (chatWinSpots), the tabs
    -- dragged off the main chat (chatWinTorn) and history (chatHistory, per account
    -- and per tab) are made as they are needed.
    chatWindows = false,       -- the main switch
    chatWinTabs = { "", "", "" },   -- the chat tab each window copies ("" = none)
    chatWinFade = true,        -- fade like the game's chat when the mouse is away
    chatWinLock = false,       -- no moving or resizing
    chatWinMatch = false,      -- the background looks like the main chat's
    chatWinDark = 0,           -- percent of the way from the game's look (0) to solid black
    chatWinHours = 3,          -- hours of history to keep (0 = none); 1,000 lines at most per tab
    -- Chat log (ChatNotes.lua, ChatNotesEvents.lua). Its lines (noteLines, all accounts), the last goodbye
    -- (noteEnd) and the accounts left out (noteSkip) are made as they are needed.
    notes = false,             -- the main switch
    noteGameLog = true,        -- turn on the game's own chat log at login
    noteSystem = true, noteLoot = true, noteRuns = true, noteFinds = true, noteGroup = true,
    noteDeaths = false, noteLevels = false, notePlaces = false, noteMail = false, noteGuild = false, noteQuests = false,
    -- Chat times and copy (OwnChat.lua). Its lines (chatLines, per account) and
    -- what came over from pChat (chatLook) are made as they are needed.
    ownChat = false,
    chatTextFade = true,       -- old lines go after a while, as in the game's chat
    chatTextStay = 25, chatTextFadeTime = 2,   -- seconds a line stays, seconds it takes to go (the game's)
    chatBackFade = true,       -- the background fades after the mouse left
    chatBackStay = 3,          -- seconds the background stays dark after the mouse left (the game's)
    -- How a line looks (ChatStyle.lua) and the main chat's background (ChatLook.lua)
    chatNames = "game",        -- "game", "account", "character" or "both", in say, zone, group and tells
    chatBrackets = true, chatGuildNumbers = false, chatShort = false,
    chatDark = 0,              -- percent of the way from the game's look (0) to solid black
    -- What the words do (ChatWords.lua). The tabs' channels (chatTabTalk) are made as they are needed.
    chatLinks = true, chatNoRepeats = true, chatTabChannel = false, chatInMenus = false, chatSame = false,
    chatTravel = false, chatNewLines = false,
    chatWords = "", chatWordMark = true, chatWordColor = "ffd24a", chatWordSound = "NONE", chatTellSound = "NONE",
    -- Loot history window (LootHistory.lua). Its place (lootHistSpot) and saved lines (lootHistLog,
    -- per account) are made as they are needed.
    lootHist = false,          -- the main switch
    lootHistMine = true,       -- items I get (bag, craft bag, quest items)
    lootHistMoney = true,      -- gold and other currencies
    lootHistGroup = false,     -- what group members loot
    lootHistWhere = "always",  -- "always" or "world" (only on the game screen)
    lootHistLines = 200,       -- lines kept, in the window and saved
    lootHistFont = 12,         -- text size
    lootHistTime = true,       -- time on each line
    lootHistMatch = false,     -- the background looks like the main chat's
    lootHistAlpha = 70,        -- background, percent
    lootHistLock = false,      -- no moving or resizing
    -- Group finder window (GroupFinder*.lua). Its place (gfSpot), category (gfCategory), and lists
    -- (gfSkipCat, gfWatchList, gfHidden, gfBlacklist) are made as they are needed. gfWordList /
    -- gfWhisperText stay nil until edited (nil = the text in your game's language).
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

    -- Ideas from Kyzderp's Derps by Kyzeragon (credited on the ESOUI page only)
    bonusOpen = false,         -- open bonus containers as they land (Containers box)
    bonusCrow = true, bonusMirri = true, bonusPelinal = true, bonusToxin = true,
    bonusGunny = true, bonusBounty = true, bonusParcel = true,   -- which ones (all ticked)
    trackerHide = false,       -- hide the quest tracker in trials
    trackerDungeons = false,   -- ...and in group dungeons and arenas
    rapportLines = false,      -- a chat line when companion rapport changes
    rapportTotal = true,       -- ...with the new total and level

    -- UI tweaks
    uiTallLists = false,       -- bag, bank, store and crafting windows as tall as the screen allows
    uiSlimRows = false,        -- lower item rows in those lists
    uiRowHeight = 42,          -- ...this high (the game's own: 52)
    uiIconStill = false,       -- an item's icon does not grow under the mouse
    uiShortTop = false,        -- the bag's title row sits above the window, the list starts higher
    uiQuickMenus = false,      -- menus open and close without the fade
    uiNoTurn = false,          -- the camera stays put when the bag, skills or journal open
    uiKeepActions = false,     -- opening a menu does not stop fishing, gathering or a siege weapon
    uiTallAddons = false,      -- the Add-Ons list in the Esc menu starts near the screen's top
    uiLootFit = false,         -- the loot window is as high as its loot, each row shows its sell value
    uiSmallBar = false,        -- the key bar at the bottom lower, with smaller text
    uiMenuFade = 20,           -- ...in this many milliseconds (the game's own: 200)
    uiDarkBacks = false,       -- near-black back behind tooltips, pop-up boxes and the frame rate meter
    uiDarkLevel = 90,          -- how dark those backs are, 0 to 100 (100 = solid black)
    uiShortFooter = false,     -- bag and bank space as icon + numbers, fence haggling bonus as +N%
    uiCompassRed = false,      -- the compass frame is red while in combat
    uiOpenQuests = false,      -- every heading of the quest and rumor lists open
    uiOpenSkills = false,      -- every heading of the skill lists open, companions too
    tomeClaim = false,         -- claim Tome challenge points at once
    skipArmory = false,        -- Skip the first dialog, one switch per service
    skipBank = false, skipDecon = false, skipMerchant = false, skipStable = false,   -- .05: Deconstruct in, guild bank/store out
    skipFence = false, skipLaunder = false,   -- .06
    gearCheck = false,         -- gear check on arriving in a group dungeon, trial or arena
    gearOnQueue = true,        -- ...and when the queue pops (chat and a flash)
    gearEmpty = true,          -- what it checks: empty slots
    gearSets = true,           -- sets short or over
    gearSetsBank = false,      -- gear sets at the bank (GearSets.lua)
    gearOneMonster = false,    -- one piece of a 2-piece set (monster) is fine
    gearMundus = true,         -- no mundus stone
    gearWeight = false,        -- armor weight for my role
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

-- Feature and kind ("imp"/"minor") follow the Chat messages levels (LibFury); none = always.
function QOL.Msg(text, feature, kind)
    QOL.Theme.Chat(text, feature, kind)
end
local Say = QOL.Msg

-- Every command /fqol help prints. The Overview page of the main window lists them too, and each is on the card
-- of its feature (SettingsKinds.lua), where the troubleshooting ones are as well.
QOL.MOVE_COMMAND = string.format(GetString(SI_LIBFURY_SLASH_MOVE), "/fqol")
local COMMANDS = {
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_OPEN_OR_CLOSE_THE_MAIN),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_START_THE_START_HERE_GUIDE),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_SETTINGS_OPEN_THE_SETTINGS_IN),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_HELP_THIS_LIST),
    GetString(SI_FURYSQUALITYOFLIFE_FAUTOINVITE_OPEN_OR_CLOSE_THE_AUTO),
    GetString(SI_FURYSQUALITYOFLIFE_CRAFT_SLASH),
    GetString(SI_FURYSQUALITYOFLIFE_GF_SLASH),
    GetString(SI_FURYSQUALITYOFLIFE_HE_SLASH),
    GetString(SI_FURYSQUALITYOFLIFE_LINK_GEAR_SLASH),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_BIND_BIND_YOUR_UNCOLLECTED_SET),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_DESTROYWRITS_DESTROY_EVERY_EVENT_WRIT),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_FILLET_FILLET_EVERY_FISH_IN),
    GetString(SI_FURYSQUALITYOFLIFE_FLY_CMD),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_GEARCHECK_CHECK_YOUR_GEAR_NOW),
    GetString(SI_FURYSQUALITYOFLIFE_RUN_HELP),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_LEADS_OPEN_OR_CLOSE_THE),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_LIGHTS_TURN_ON_EVERY_LIGHT),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_LOCK_LOCK_EVERYTHING_YOU_ARE),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_LOG_TURN_THE_COMBAT_LOG),
    QOL.MOVE_COMMAND,
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_OPENALL_OPEN_EVERY_CONTAINER_IN),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_PLEDGES_TODAY_S_AND_TOMORROW),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_SELECT_SELECT_ALL_ON_THE),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_STYLES_THE_LOOK_SAVED_WITH),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_SURVEYS_SHOW_OR_HIDE_THE),
    GetString(SI_FURYSQUALITYOFLIFE_FQOL_UNLOCK_UNLOCK_EVERYTHING_YOU_ARE),
}

-- The main window's first page.
function QOL.Overview()
    local commands = {}
    for i, line in ipairs(COMMANDS) do commands[i] = line end
    commands[#commands + 1] = GetString(SI_FURYSQUALITYOFLIFE_FURYQOL_SAME)
    commands[#commands + 1] = QOL.AllKeys()
    return { intro = GetString(SI_FURYSQUALITYOFLIFE_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_EVERYTHING), sections = {
        { title = GetString(SI_FURYSQUALITYOFLIFE_HOW_IT_WORKS), lines = {
            GetString(SI_FURYSQUALITYOFLIFE_PICK_A_FEATURE_ON_THE_LEFT),
            GetString(SI_FURYSQUALITYOFLIFE_EACH_SETTING_HAS_A_HOVER_TIP),
            GetString(SI_FURYSQUALITYOFLIFE_JUMP_TO_UNDER_THE_SEARCH_BOX),
            GetString(SI_FURYSQUALITYOFLIFE_THE_GEAR_AT_THE_TOP_RIGHT),
        } },
        { title = GetString(SI_FURYSQUALITYOFLIFE_COMMANDS_AND_KEYS), lines = commands },
        { title = GetString(SI_FURYSQUALITYOFLIFE_IF_OTHER_ADDONS_DO_THE_SAME), lines = {
            GetString(SI_FURYSQUALITYOFLIFE_IF_ANY_OTHER_ADDONS_HAVE_THE),
        } },
    } }
end

-- /qol, the Start here key, Command Center and the sidebar all open the main window. The first time on
-- a new install, the Start here walkthrough opens instead (Walkthrough.lua).
function QOL.ShowStart()
    if sv.walkthroughPending then QOL.ShowWalkthrough() return end
    QOL.FillChatTabChoices()   -- a chat tab made since login shows in the Chat windows lists
    QOL.FillAssistantChoices() -- only the assistants you own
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

-- Slash commands
local function Help()
    Say(zo_strformat(GetString(SI_LIBFURY_W_N_VN_COMMANDS), QOL.title, QOL.version))
    for _, line in ipairs(COMMANDS) do Say(line) end
end

-- The words for looking into a problem. True when the word was one of them.
local function DebugSlash(cmd)
    if cmd == "lightsdebug" then
        QOL.HouseLightsDebug()
    elseif string.sub(cmd, 1, 12) == "lightsdebug " then
        QOL.HouseLightsDebug(string.sub(cmd, 13))   -- only furnishings whose name has these words
    elseif cmd == "binddebug" then
        QOL.BindDebug()
    elseif cmd == "chargedebug" then
        QOL.ChargeDebug()
    elseif cmd == "fooddebug" then
        QOL.FoodDebug()
    elseif cmd == "sackdebug" then
        QOL.SackDebug()
    elseif cmd == "rundebug" then
        QOL.RunSummaryDebug()
    elseif cmd == "stickerdebug" then
        QOL.StickerbookDebug()
    elseif cmd == "fishdebug" then
        QOL.FishDebug()
    else
        return false
    end
    return true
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
    elseif cmd == "fly" then
        QOL.ToggleFly()
    elseif cmd == "houseeditor" then
        QOL.ToggleHouseEditor()
    elseif cmd == "lights" then
        QOL.HouseLightsOn()
    elseif cmd == "lightsoff" then
        QOL.HouseLightsOff()
    elseif cmd == "bind" then
        QOL.BindForCollection()
    elseif (cmd == "styles" or cmd == "armorycheck") and QOL.ArmoryMoved() then
        -- an older Fury's Armory Toolset still runs its own copy of Armory style
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_ARMORY_STYLE_HAS_MOVED_TYPE_FARMORY), cmd))
    elseif cmd == "styles" then
        QOL.ShowArmoryLooks()
    elseif cmd == "armorycheck" then
        QOL.ArmoryCheck()
    elseif cmd == "writcheck" then
        QOL.WritCheck()
    elseif cmd == "craftorder" then
        QOL.ToggleCraftOrder()
    elseif cmd == "lastrun" then
        QOL.ToggleRunSummary()
    elseif cmd == "leads" then
        QOL.ToggleLeads()
    elseif cmd == "autoinvite" then
        QOL.ToggleAutoInvite()
    elseif cmd == "surveys" then
        QOL.ToggleSurveys()
    elseif cmd == "pledges" then
        QOL.PledgesChat()
    elseif cmd == "gearcheck" then
        QOL.GearCheckNow()
    elseif DebugSlash(cmd) then
        -- a word for looking into a problem
    elseif QOL.Theme.SlashWord(cmd) then
        -- The same words after every Fury command (LibFury): config
    else
        Help()
    end
end

-- Start-up
local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(QOL.name, EVENT_PLAYER_ACTIVATED)
    -- On a new install the first /qol opens the Start here walkthrough.
    local isNew = QOL.Theme.Welcome(sv, "welcomed", GetString(SI_FURYSQUALITYOFLIFE_WELCOME_EVERYTHING_STARTS_TURNED_OFF_TYPE))
    if isNew then sv.walkthroughPending = true end
    QOL.Theme.KeepGuide(isNew)
    -- Once, Armory style's settings and looks come back from Fury's Armory Toolset
    QOL.ArmoryBringBack()
    QOL.WarnUiDouble()
end

QOL.defaults = defaults   -- Reset places reads the first places

local function OnAddOnLoaded(_, name)
    if name ~= QOL.name then return end
    EVENT_MANAGER:UnregisterForEvent(QOL.name, EVENT_ADD_ON_LOADED)

    sv = QOL.Theme.SavedVars("FurysQualityOfLife_SV")
    -- Fillet all got its own switch; it starts the way the shared Open all switch was
    if sv.filletButton == nil then sv.filletButton = sv.openAll == true end
    -- Gear sets at the bank shared the gear check's switch: whoever played with it keeps what they had
    if sv.gearSetsBank == nil and sv.welcomed then sv.gearSetsBank = sv.gearSets ~= false end
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = value end
    end
    -- Moving is one mode for all windows now (MoveMode.lua); nothing starts unlocked
    for _, key in ipairs(QOL.MOVE_KEYS) do sv[key] = false end
    QOL.RegisterMover()   -- joins the shared Move my windows screen (LibFury)
    QOL.StartGameWindows()   -- the game's prompts, revive bar, death panel where you put them
    QOL.AddGameWindowsButton()   -- Game windows shown/hidden on the move banner


    -- The Intricate gear and Ornate gear switches became Traits to keep; one that was on starts ticked
    -- there
    local saved = QOL.SV()
    if saved.skipIntricate or saved.skipOrnate then
        local keep = saved.keepTraits or {}
        if saved.skipIntricate then keep.Intricate = true end
        if saved.skipOrnate then keep.Ornate = true end
        saved.keepTraits = keep
    end
    saved.skipIntricate, saved.skipOrnate = nil, nil
    QOL.InitSelectAll()
    QOL.RefreshAutoRefine()
    QOL.RefreshAutoDecon()
    -- The writ wait is always on, so its two switches are gone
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
    QOL.InitRunSummary()
    QOL.RefreshGroupShare()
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
    QOL.InitWerewolf()
    QOL.InitSurveys()
    QOL.InitChatWindows()
    QOL.InitChatNotes()
    QOL.InitOwnChat()
    QOL.InitLootHistory()
    QOL.InitGroupFinder()
    QOL.InitGroupFrames()
    QOL.InitResourceBars()
    QOL.InitSidePanel()
    -- A game that was only reloaded (not restarted) after the update has not read AutoInvite.lua yet;
    -- skip it then instead of stopping here (settings below must still load).
    QOL.InitAutoInvite()
    QOL.InitCraftOrder()
    -- A game only reloaded after the update has not read the new files yet
    QOL.InitHouseEditor()
    QOL.InitFly()
    QOL.InitGearSets()     -- LibFury.Gear
    -- Ideas from Kyzderp's Derps
    QOL.InitQuestTracker()
    QOL.InitRapport()
    QOL.InitGearCheck()
    QOL.InitQuickPicker()
    QOL.InitTome()
    QOL.InitUiLists()
    QOL.InitUiMenus()
    QOL.InitUiTrees()
    QOL.InitUiHud()
    QOL.InitSettings()

    QOL.Theme.Slash(Slash, "/furyqol", "/fqol", "/qol")   -- /qol only when it is free
    EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(QOL.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
