-- Fury's Quality of Life - settings page (Settings > Addons > Fury's Quality of Life)
-- Each feature sits in its own box that opens and closes (see Boxes). 1.0.22: the same list
-- also fills the main window (/qol), so both always hold the same settings.

local QOL = FurysQualityOfLife

local panel
QOL.walkSwitches = {}

-- 1.0.49: the features in five groups, on this page, in the main window's menu and in the Start
-- here guide. Inside a group the boxes are sorted A to Z by the shared code. A feature that is
-- in no list lands in the last group.
QOL.GROUPS = {
    { name = "Combat", "Both bars", "Combat log", "Crux on skills", "Stack tracker", "Who pulled" },
    { name = "Gear and bags", "Armory style", "Bind for the Set Collection", "Deconstruct select all", "Lock what I'm wearing", "Locked item confirmation", "Open all and Fillet all" },
    { name = "Groups and dungeons", "Chest and heavy sack callout", "Cloudrest bar swap", "Dungeon Finder A to Z", "Group @names", "Large group notification", "Leave group notification", "Pets and companions away", "Queue alert", "Stickerbook queue", "Travel to group leader" },
    { name = "Upkeep", "Auto charge weapons", "Auto repair", "Food", "Research reminder", "Riding reminder" },
    { name = "World and game", "Close books", "Delete mail notification", "Fishing", "Friends notification", "Hidden game settings", "Leads", "Looting while sneaking", "Survey maps", "Wayshrine confirmation" },
}

-- Puts the features under their group headings. What comes before the first feature stays on top;
-- a header with fixed = true and everything after it stays at the end, under "About".
local function Grouped(options)
    local top, parts, tail = {}, {}, {}
    local current, inTail = nil, false
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            if option.fixed then inTail = true end
            if not inTail then
                current = { name = option.name }
                parts[#parts + 1] = current
            end
        end
        if inTail then
            tail[#tail + 1] = option
        elseif current then
            current[#current + 1] = option
        else
            top[#top + 1] = option
        end
    end
    local groupOf = {}
    for index, group in ipairs(QOL.GROUPS) do
        for _, name in ipairs(group) do groupOf[name] = index end
    end
    local out = top
    for index, group in ipairs(QOL.GROUPS) do
        out[#out + 1] = { type = "header", name = group.name, group = true }
        for _, part in ipairs(parts) do
            if (groupOf[part.name] or #QOL.GROUPS) == index then
                for _, option in ipairs(part) do out[#out + 1] = option end
            end
        end
    end
    if #tail > 0 then   -- 2026.12.08.19: credits moved to the ESOUI page, so nothing is fixed now
        out[#out + 1] = { type = "header", name = "About", group = true }
        for _, option in ipairs(tail) do out[#out + 1] = option end
    end
    return out
end

-- One on/off switch bound to a saved field.
local function Switch(field, name, tooltip, refresh)
    local function Get() return QOL.SV()[field] end
    local function Set(value)
        QOL.SV()[field] = value
        if refresh then refresh() end
    end
    -- every switch starts turned off (1.0.27: the @name switches too, again)
    local option = { type = "checkbox", name = name, tooltip = tooltip, getFunc = Get, setFunc = Set, default = false }
    QOL.walkSwitches[field] = option   -- 1.0.49: the Start here guide shows some of these by field
    return option
end

local function GetSound() return QOL.SV().fishSound end
local function SetSound(value) QOL.SV().fishSound = value end

local function GetQueueSound() return QOL.SV().queueSound end
local function SetQueueSound(value) QOL.SV().queueSound = value end

local function GetQuality() return QOL.SV().maxQuality end
local function SetQuality(value) QOL.SV().maxQuality = value end

-- 1.0.21: "On" when any of these switches is on, "Off" when none is. Shown beside each box's name
-- on this page and in the settings window's menu.
local function On(...)
    local fields = { ... }
    return function()
        for _, field in ipairs(fields) do
            if QOL.SV()[field] then return true end
        end
        return false
    end
end

-- Every feature sits in its own box that opens and closes. 1.0.17: done by the shared file
-- (LibFury, T.Boxes), which also sorts the boxes A to Z.
local function Boxes(options)
    return QOL.Theme.Boxes(options)
end

function QOL.InitSettings()
    local LAM = LibAddonMenu2

    panel = LAM:RegisterAddonPanel("FurysQualityOfLife_Settings", {
        type = "panel",
        name = QOL.title,
        displayName = "|cA08CFF" .. QOL.title .. "|r",
        author = "Furyous",
        version = QOL.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })

    local names = QOL.QUALITY_NAMES
    local soundNames, soundKeys = {}, {}
    for index, choice in ipairs(QOL.ALERT_SOUNDS) do
        soundKeys[index], soundNames[index] = choice[1], choice[2]
    end
    local stackSoundNames, stackSoundKeys = {}, {}
    for index, choice in ipairs(QOL.STACK_SOUNDS) do
        stackSoundKeys[index], stackSoundNames[index] = choice[1], choice[2]
    end
    local options = {
        { type = "description",
          text = "Small comforts for everyday play. /qol opens the main window. Everything starts turned off: turn on what you want below. " ..
                 "New here? Start here walks you through the features, one step at a time." },
        { type = "button", name = "Start here", width = "half",
          tooltip = "A short guide through the first setup: every feature with its main switch.\n(also /qol start)",
          func = function() QOL.ShowWalkthrough() end },
        { type = "button", name = "Open the main window", width = "half",
          tooltip = "Opens Quality of Life's main window (/qol): pick a feature on the left to see what it does, with its settings right under it. It changes the same settings as this page.",
          func = function() QOL.settingsWindow:Show() end },

        { type = "header", name = "Deconstruct select all", state = On("selectAll") },
        { type = "description",
          text = "Adds a Select all button next to the big item slot on every deconstruct screen. One click puts every item of the list you are " ..
                 "looking at into the slot, up to the 100 the game takes at a time. It only selects: nothing is " ..
                 "deconstructed until you press the Deconstruct key yourself. Items you locked, and items FCO ItemSaver " ..
                 "or Item Saver protect, are never selected." },
        Switch("selectAll", "Select all and Select none buttons",
            "Shows the Select all button, and Select none under it, on every deconstruct screen: the Deconstruct tab of blacksmithing, clothing, woodworking and jewelry stations, the Extraction tab of enchanting tables, and the deconstruct-anything screen of Giladil the Ragpicker.", QOL.RefreshSelectAll),
        Switch("keepFilled", "Keep the slot filled",
            "After you click Select all, each deconstruct is followed by the next batch, so you only press the Deconstruct key until the list is empty. It stops when you click Select none or leave the station. The same items are left out as with Select all."),

        { type = "description", title = "What Select all may pick up",
          text = "Plain gear and glyphs are always picked up. Each switch below adds one more kind of item. " ..
                 "Leave a switch off to keep those items out; you can still add any of them by hand." },
        Switch("takeSets", "Set items",
            "Off: gear that belongs to an item set is left out. On: set gear is picked up like any other gear."),
        Switch("takeUncollected", "Set pieces you have not collected yet",
            "Only matters when Set items is on. Off: a set piece that is not in your Set Collection yet is left out, so you can bind it first. On: it is picked up (deconstructing it also adds it to your collection)."),
        Switch("takeResearch", "Gear with a trait you can still research",
            "Off: gear whose trait this character has not researched yet is left out, so you can research it. On: it is picked up."),
        Switch("takeCrafted", "Crafted gear",
            "Off: gear made by a player is left out. On: it is picked up. Glyphs are not affected."),
        Switch("takeArmory", "Gear in an Armory build",
            "Off: gear saved in one of your Armory builds is left out. On: it is picked up (the game still warns you before it is deconstructed)."),
        { type = "dropdown", name = "Best quality to pick up",
          tooltip = "Items and glyphs better than this are left out. Starts at Superior (blue), so Epic and Legendary items are never selected until you raise it.",
          choices = { names[1] .. " (white)", names[2] .. " (green)", names[3] .. " (blue)", names[4] .. " (purple)", names[5] .. " (gold)" },
          choicesValues = { 1, 2, 3, 4, 5 },
          getFunc = GetQuality, setFunc = SetQuality,
          default = ITEM_FUNCTIONAL_QUALITY_ARCANE },

        { type = "header", name = "Fishing", state = On("fishAlert", "fishBait", "fishBagWarn", "fishRare") },
        Switch("fishAlert", "Bite alert",
            "Plays a sound and flashes \"Fish on the line!\" across the screen the moment a fish bites. You still reel in yourself.", QOL.RefreshFishing),
        { type = "dropdown", name = "Bite alert sound",
          tooltip = "The sound the bite alert plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetSound, setFunc = SetSound,
          default = "DUEL_START" },
        { type = "button", name = "Try the alert",
          tooltip = "Plays the sound and shows the flash once, so you know what a bite looks and sounds like. Close the settings to see the flash on the game world.",
          func = QOL.FishAlert },
        Switch("fishBait", "Choose the right bait",
            "When you look at a fishing hole, the bait that fits its water is chosen: foul, river, lake or salt water. If you carry both baits for that water, the one you have the most of is used; with neither, Simple Bait. A bait you pick by hand afterwards stays until you look away. Needs the game in English.", QOL.RefreshFishing),
        Switch("fishBagWarn", "Bag nearly full warning",
            "When a fish bites and your bag has 5 free slots or fewer, a chat line and a short sound say so. Said once, and again only after the bag had room in between.", QOL.RefreshFishing),
        Switch("fishRare", "Rare fish callout",
            "When a rare fish (the kind the fishing achievements count) lands in your bag, its name flashes across the screen with the bite alert sound, and a chat line links it.", QOL.RefreshFishing),

        { type = "header", name = "Queue alert", state = On("queueAlert", "queueAccept") },
        Switch("queueAlert", "Alert when a queue is ready",
            "Plays a sound and flashes \"Your queue is ready!\" across the screen when the dungeon finder, a battleground queue or another group finder queue asks if you are ready. You still accept it yourself, unless Accept the ready check is on.", QOL.RefreshQueueAlert),
        { type = "dropdown", name = "Queue alert sound",
          tooltip = "The sound the queue alert plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = GetQueueSound, setFunc = SetQueueSound,
          default = "DUEL_START" },
        { type = "button", name = "Try the queue alert",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = QOL.QueueAlert },
        Switch("queueAccept", "Accept the ready check for me",
            "When the dungeon finder, a battleground queue or another group finder queue asks if you are ready, it is accepted for you after the wait below. Decline it yourself in that time to stay out. It waits while you are in combat, and a chat line says when it accepted. Works with or without the alert. If any other addons have an auto accept turned on, turn it off there so only one of them accepts.", QOL.RefreshQueueAccept),
        { type = "slider", name = "Wait before accepting",
          tooltip = "How many seconds to wait before accepting, so you can decline it yourself first. 0 accepts at once.",
          min = 0, max = 10, step = 1,
          getFunc = function() return QOL.SV().queueAcceptDelay end,
          setFunc = function(value) QOL.SV().queueAcceptDelay = value end,
          disabled = function() return not QOL.SV().queueAccept end,
          default = 3 },

        { type = "header", name = "Lock what I'm wearing", state = On("lockButtons") },
        { type = "description",
          text = "Puts the game's own lock on every piece of gear this character has on, both weapon bars included. A locked " ..
                 "item can't be deconstructed, sold, traded or destroyed, and Select all never picks it up. It locks what is " ..
                 "worn right now, so click it again after you change gear." },
        Switch("lockButtons", "Buttons on the inventory screen",
            "Shows Lock worn gear and Unlock worn gear under your weapons, on the left of the inventory screen.", QOL.RefreshLockButtons),
        { type = "button", name = "Lock what I'm wearing", width = "half",
          tooltip = "Locks every item this character has equipped right now. Also /qol lock, and a key you can bind.",
          func = QOL.LockWorn },
        { type = "button", name = "Unlock what I'm wearing", width = "half",
          tooltip = "Takes the lock off every item this character has equipped right now. Also /qol unlock, and a key you can bind.",
          func = QOL.UnlockWorn },

        { type = "header", name = "Dungeon Finder A to Z", state = On("dungeonSort", "dungeonDlcGold", "dungeonDaily") },
        Switch("dungeonSort", "Dungeons in A to Z order",
            "Puts the normal and veteran dungeon lists of the Dungeon Finder (Group menu) in A to Z order, by the game's own names, so it works in every game language. Random dungeon stays at the top. Off: the game's own order.", QOL.RefreshDungeons),
        Switch("dungeonDlcGold", "DLC dungeons in gold",
            "Shows dungeons that come with a DLC or chapter in gold, so they stand out from base game dungeons. Dungeons you can't enter yet keep the game's grey.", QOL.RefreshDungeons),
        Switch("dungeonDaily", "Mark today's pledges",
            "Adds \"(daily)\" after today's three Undaunted pledges in the dungeon lists, so you can see them before you pick them up. The pledges follow a fixed order, so no quest is needed. Also /qol pledges for today's and tomorrow's. English dungeon names. If another addon of yours marks today's pledges, turn that off so they don't conflict.", QOL.RefreshDungeons),

        -- 2026.12.08.11: idea from Dungeon Queue 4 Stickerbook (Stickerbook.lua)
        { type = "header", name = "Stickerbook queue", state = On("stickerQueue") },
        { type = "description",
          text = "A Stickerbook queue drop-down beside the filter of the Dungeon Finder's dungeon list (Specific Dungeon). Pick one or more lists and the dungeons they cover get ticked: " ..
                 "missing set pieces (normal), missing monster helms (veteran), dungeon quests not done (normal or veteran), or today's pledges (normal or veteran). You press Join yourself. " ..
                 "It reads the game's own Set Collection, finished quests, so new dungeons count without an update. Today's pledges come from the pledge calendar (see Mark today's pledges under Dungeon Finder A to Z)." },
        Switch("stickerQueue", "Stickerbook queue drop-down",
            "Shows the Stickerbook queue drop-down in the Dungeon Finder. Picking a list only ticks dungeons; it never joins the queue for you.", QOL.RefreshStickerbook),
        { type = "description", title = "Other addons", text = "If another addon of yours ticks dungeons in the Dungeon Finder, turn that off so they don't conflict." },

        -- 2026.12.08.11: idea from AdvancedLockWeaponSwap (CloudrestSwap.lua)
        { type = "header", name = "Cloudrest bar swap", state = On("cloudrestSwap") },
        { type = "description",
          text = "In Cloudrest, Voltaic Overload hurts you each time you swap bars while it lasts. When it lands, swap once to your less important bar. " ..
                 "After that one swap, the bar swap is locked until Voltaic Overload ends, so a second swap by habit can't happen. Only inside Cloudrest." },
        Switch("cloudrestSwap", "Lock the bar swap after one swap during Voltaic Overload",
            "Inside Cloudrest only: after your first bar swap while Voltaic Overload is on you, the swap key does nothing until it ends. The game's swap button shows it locked.", QOL.RefreshCloudrestSwap),
        { type = "description", title = "Other addons", text = "If another addon of yours locks the bar swap, turn that off so they don't conflict." },

        { type = "header", name = "Combat log", state = On("logDungeons", "logTrials", "logArenas", "logEndless", "logHouses", "logBGs", "logCyrodiil", "logIC", "logMarker") },
        { type = "description",
          text = "The game's own combat log (/encounterlog) writes every hit, heal and buff of a fight to Documents\\Elder Scrolls Online\\live\\Logs\\Encounter.log, " ..
                 "for combat log websites. Pick the places below: it turns the log on when you arrive and off again when you leave " ..
                 "(only a log this addon started; one you started yourself is left alone). The file grows fast, hundreds of MB over an evening of trials, so delete old logs now and then." },
        { type = "header", name = "When it logs", sub = true },
        Switch("logDungeons", "Log in group dungeons", "Turns the combat log on in group dungeons. Pick normal, veteran or both below.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "   Dungeons: normal or veteran",
          tooltip = "Only matters when the switch above is on. Normal and veteran: the log turns on in both. Veteran only, or normal only: just that one.",
          choices = { "Normal and veteran", "Veteran only", "Normal only" }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logDungeonsMode end,
          setFunc = function(value) QOL.SV().logDungeonsMode = value end,
          default = "both" },
        Switch("logTrials", "Log in trials", "Turns the combat log on in trials. Pick normal, veteran or both below.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "   Trials: normal or veteran",
          tooltip = "Only matters when the switch above is on. Normal and veteran: the log turns on in both. Veteran only, or normal only: just that one.",
          choices = { "Normal and veteran", "Veteran only", "Normal only" }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logTrialsMode end,
          setFunc = function(value) QOL.SV().logTrialsMode = value end,
          default = "both" },
        Switch("logArenas", "Log in arenas", "Turns the combat log on in Dragonstar, Maelstrom, Blackrose Prison and Vateshran Hollows. Pick normal, veteran or both below.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "   Arenas: normal or veteran",
          tooltip = "Only matters when the switch above is on. Normal and veteran: the log turns on in both. Veteran only, or normal only: just that one.",
          choices = { "Normal and veteran", "Veteran only", "Normal only" }, choicesValues = { "both", "vet", "normal" },
          getFunc = function() return QOL.SV().logArenasMode end,
          setFunc = function(value) QOL.SV().logArenasMode = value end,
          default = "both" },
        Switch("logEndless", "Log in the Endless Archive", "Turns the combat log on in the Endless Archive.", QOL.RefreshCombatLog),
        Switch("logHouses", "Log in houses", "Turns the combat log on in houses, for target dummy tests.", QOL.RefreshCombatLog),
        Switch("logBGs", "Log in battlegrounds", "Turns the combat log on in battlegrounds.", QOL.RefreshCombatLog),
        Switch("logCyrodiil", "Log in Cyrodiil", "Turns the combat log on in Cyrodiil.", QOL.RefreshCombatLog),
        Switch("logIC", "Log in Imperial City", "Turns the combat log on in Imperial City and its sewers.", QOL.RefreshCombatLog),
        { type = "dropdown", name = "When you arrive",
          tooltip = "Automatically: the log turns on by itself when you arrive at one of the places above. Ask each time: a small pop-up asks \"Start the combat log here?\" instead. Starts at Automatically.",
          choices = { "Automatically", "Ask each time" }, choicesValues = { "auto", "ask" },
          getFunc = function() return QOL.SV().logAsk and "ask" or "auto" end,
          setFunc = function(value) QOL.SV().logAsk = value == "ask" end,
          default = "auto" },
        { type = "header", name = "Look", sub = true },
        Switch("logMarker", "LOG marker on screen", "Shows a small LOG marker on screen while the combat log records, however it was started: the whole box lights up with dark text.", QOL.RefreshCombatLog),
        Switch("logMarkerMove", "Move the LOG marker", "Shows the marker and lets you drag it with the mouse. Turn this off again when it is where you want it.", QOL.RefreshCombatLog),
        { type = "header", name = "By hand", sub = true },
        { type = "checkbox", name = "Appear anonymous in combat logs",
          tooltip = "The game's own setting (Settings > Combat > Encounter log): on, other players' logs show you without your name. Changing it here changes it in the game's settings.",
          getFunc = QOL.GetLogAnonymous, setFunc = QOL.SetLogAnonymous },
        { type = "button", name = "Combat log on/off",
          tooltip = "Turns the combat log on or off by hand. Also /qol log, and a key you can bind. A log you start this way is left on when you leave.",
          func = QOL.ToggleCombatLog },

        { type = "header", name = "Group @names", state = On("groupNames", "boardNames", "emperorNames") },
        { type = "description",
          text = "Shows @names instead of character names. Hover a name to see the character name. These ignore the game's own name setting." },
        Switch("groupNames", "@names in the group window", "The group window (Group menu) shows each member's @name.", QOL.RefreshGroupNames),
        Switch("boardNames", "@names in the leaderboards", "The leaderboards (trials, arenas, Endless Archive, battlegrounds, Tales of Tribute, Cyrodiil) show @names.", QOL.RefreshGroupNames),
        Switch("emperorNames", "@names in the Emperor list", "The Alliance War Emperor list shows @names.", QOL.RefreshGroupNames),

        { type = "header", name = "Chest and heavy sack callout", state = On("chestCallout", "sackCallout") },
        { type = "description",
          text = "Addons can't send chat by themselves, so these only fill the group chat box: press Enter to send, or Escape to drop it. Only while you are in a group, never while you are already typing, and never in the middle of a fight." },
        Switch("chestCallout", "Chest callout",
            "When you finish picking a chest's lock in a group dungeon or trial, the group chat box opens with \"Chest found (Advanced)\". It waits for the lockpicking screen to close.", QOL.RefreshCallouts),
        Switch("chestOverland", "Chests outside dungeons too",
            "Only matters when Chest callout is on. Also calls out chests in delves and out in the world while you are in a group."),
        { type = "editbox", name = "Chest text",
          tooltip = "What the chest callout puts in the chat box. %s is replaced by the lock: Simple, Intermediate, Advanced or Master.",
          getFunc = function() return QOL.SV().chestText end,
          setFunc = function(value) QOL.SV().chestText = value end,
          default = "Chest found (%s)" },
        Switch("sackCallout", "Heavy sack callout",
            "When you loot a Heavy Sack while you are in a group, the group chat box opens with \"Heavy sack here\". Nothing happens while you only look at it or run past. Once per sack (the spot is remembered until your next loading screen). A sack looted while you are in a fight is not called out. Reads the English name, so it needs the game in English.", QOL.RefreshCallouts),
        { type = "editbox", name = "Heavy sack text",
          tooltip = "What the heavy sack callout puts in the chat box.",
          getFunc = function() return QOL.SV().sackText end,
          setFunc = function(value) QOL.SV().sackText = value end,
          default = "Heavy sack here" },

        { type = "header", name = "Who pulled", state = On("pullCallout") },
        { type = "description",
          text = "In group dungeons, trials and arenas: the first group member to go into combat pulled. The game doesn't tell addons what other players hit, " ..
                 "so it is a good guess, not a referee: an enemy that walks into the group can make it name the wrong person." },
        Switch("pullCallout", "Who pulled",
            "When a fight starts, one line in your own chat window says who pulled. Up to three names; when more than three go into combat at the same moment, it says group pull and how many, with no names. Nobody else sees it.", QOL.RefreshWhoPulled),
        Switch("pullFlash", "Flash it on screen",
            "Only matters when Who pulled is on. Also flashes the line across the screen, without a sound."),
        Switch("pullShare", "Put it in the group chat box",
            "Only matters when Who pulled is on. Also puts the line in the group chat box once the fight is over, for you to send with Enter or drop with Escape. It never opens the chat box while the group is fighting. Careful: in groups of strangers it can start arguments."),

        { type = "header", name = "Both bars", state = On("barWidget") },
        { type = "description",
          text = "Our own action bar in two rows: the front bar on top, the back bar under it, a green arrow at the bar you are on (the other bar is dimmed), the quickslot on the left and both ultimates on the right. " ..
                 "Every slot shows how long its effect has left. It only shows: your keys still fire the game's own buttons, so a back-bar skill or the back-bar ultimate needs a bar swap first." },
        Switch("barWidget", "Both bars", "Shows our two-row action bar on the game screen (never in menus).", QOL.RefreshActionBars),
        Switch("barHideGame", "Hide the game's action bar",
            "Only matters when Both bars is on. Hides the game's own action bar, so ours is the only one on screen. Your keys work the same. If you also turned on the game's Settings > Combat > Action Bar Back Row, you can turn that off.", QOL.RefreshActionBars),
        { type = "header", name = "What it shows", sub = true },
        Switch("barQuickslot", "Quickslot", "Shows your quickslot on the left, with how many are left and its cooldown.", QOL.RefreshActionBars),
        Switch("barKeys", "Key labels", "Shows your keys under the bottom row, the quickslot and the ultimate. They follow your keybindings.", QOL.RefreshActionBars),
        Switch("barUltPoints", "Ultimate points", "Shows your ultimate points once, to the right of the two ultimates.", QOL.RefreshActionBars),
        Switch("barUltCost", "Points and cost", "Only matters when Ultimate points is on. Shows each ultimate's cost at the bottom right of its icon: green when you have enough for it, yellow at 90%, red below. A ready ultimate also gets a thicker frame, so it shows without the colors.", QOL.RefreshActionBars),
        { type = "header", name = "Look", sub = true },
        { type = "slider", name = "Action bar size", tooltip = "How big our action bar is, in percent.",
          min = 50, max = 200, step = 5,
          getFunc = function() return QOL.SV().barScale end,
          setFunc = function(value) QOL.SV().barScale = value; QOL.RefreshActionBars() end,
          default = 100 },
        Switch("barMove", "Move the action bar", "Lets you drag our action bar with the mouse (open the cursor first). Turn this off again when it is where you want it.", QOL.RefreshActionBars),

        { type = "header", name = "Crux on skills", state = On("cruxCounter") },
        Switch("cruxCounter", "Crux on skills",
            "For Arcanists. Puts the number of crux you have (1 to 3) bottom right on every slotted skill that uses crux, such as Fatecarver and Remedy Cascade, on the game's action bar and on our Both bars. Green at 3.",
            function() QOL.RefreshCrux(); QOL.RefreshActionBars() end),

        { type = "header", name = "Stack tracker", state = On("stackCrux", "stackBA", "stackMW", "stackGF", "stackFS", "stackFI") },
        { type = "description",
          text = "A small row for each class stack you turn on below: a box per stack that lights up with the skill's icon, filling in from the bottom as it comes in, framed gold when they are all full. " ..
                 "A row shows while its skill is slotted on either bar, or while you have stacks." },
        { type = "header", name = "What it shows", sub = true },
        Switch("stackCrux", "Crux (Arcanist)", "A row of 3 boxes for your crux. It shows while a skill that builds or spends crux is slotted.", QOL.RefreshStacks),
        Switch("stackBA", "Bound Armaments (Sorcerer)", "A row of 4 boxes for your Bound Armaments stacks. It shows while Bound Armaments is slotted.", QOL.RefreshStacks),
        Switch("stackMW", "Molten Whip (Dragonknight)", "A row of 3 boxes for your Seething Fury stacks, which power Molten Whip. It shows while Molten Whip is slotted.", QOL.RefreshStacks),
        Switch("stackGF", "Grim Focus (Nightblade)", "A row of boxes for your Grim Focus stacks: 5 for Grim Focus and Merciless Resolve, 4 for Relentless Focus. It shows while one of them is slotted.", QOL.RefreshStacks),
        Switch("stackFS", "Flame Skull (Necromancer)", "A row of 2 boxes for Flame Skull and its morphs: when both are full, your next cast is the strong third one. It shows while one of them is slotted.", QOL.RefreshStacks),
        Switch("stackFI", "Fetcher Infection (Warden)", "One box that is full when your next Fetcher Infection cast is the strong one. It shows while Fetcher Infection is slotted.", QOL.RefreshStacks),
        Switch("stackTimer", "Time left", "Only matters with a row turned on. Shows how long your stacks have left, to the right of the boxes."),
        Switch("stackBar", "Timer bar", "Only matters with a row turned on. A thin bar under the boxes that shrinks as your stacks run out.", QOL.RefreshStacks),
        { type = "header", name = "Warnings and sounds", sub = true },
        Switch("stackWarn", "Warn before they run out", "Only matters with a row turned on. The time left turns red and the boxes pulse when your stacks are about to run out."),
        { type = "slider", name = "Warn this many seconds before", tooltip = "How early the warning starts, in seconds.",
          min = 1, max = 10, step = 1,
          getFunc = function() return QOL.SV().stackWarnSec end,
          setFunc = function(value) QOL.SV().stackWarnSec = value end,
          default = 3 },
        Switch("stackWarnSound", "Sound before they run out", "Only matters when Warn before they run out is on. Also plays the stack sound once when the warning starts."),
        Switch("stackFullPulse", "Pulse when full", "Only matters with a row turned on. The boxes pulse while all of them are full, so you know to spend them."),
        Switch("stackFullSound", "Sound when full", "Only matters with a row turned on. Plays the stack sound once when the last box fills."),
        { type = "dropdown", name = "Stack sound",
          tooltip = "The sound for Sound when full and Sound before they run out.",
          choices = stackSoundNames, choicesValues = stackSoundKeys,
          getFunc = function() return QOL.SV().stackSound end,
          setFunc = function(value) QOL.SV().stackSound = value end,
          default = "ABILITY_ULTIMATE_READY" },
        { type = "button", name = "Try the sound",
          tooltip = "Plays the stack sound once.",
          func = function() QOL.TryStackSound() end },
        { type = "header", name = "When it shows", sub = true },
        Switch("stackCombat", "Only in combat", "Only matters with a row turned on. Shows the stack tracker only while you are in combat.", QOL.RefreshStacks),
        { type = "header", name = "Look", sub = true },
        { type = "slider", name = "Stack tracker size", tooltip = "How big the stack tracker is, in percent.",
          min = 50, max = 200, step = 5,
          getFunc = function() return QOL.SV().stackScale end,
          setFunc = function(value) QOL.SV().stackScale = value; QOL.RefreshStacks() end,
          default = 100 },
        Switch("stackMove", "Move the stack tracker",
            "Only matters with a row turned on. Shows every row you turned on and lets you drag them with the mouse (open the cursor first). Turn this off again when it is where you want it.", QOL.RefreshStacks),

        { type = "header", name = "Armory style", state = On("armoryStyle", "armoryLoaded", "armoryShowLook", "armoryLock", "armorySort", "armoryNames") },
        { type = "description",
          text = "The game's Armory saves your gear, skills and champion points, but not your look. With this on, saving a build also saves what you have out " ..
                 "(costume, hat, hair, skin, polymorph, markings, adornments, personality, mount, pet), and loading the build puts it back, one piece at a time and never in combat. " ..
                 "A chat line says what was saved or put back, and two switches below can show the saved look and a lock on the armory screen. Builds saved before you turn this on need saving once more." },
        Switch("armoryStyle", "Save my look with armory builds",
            "Saving an armory build also saves, for this character, what you have out. Loading the build puts it back.", QOL.RefreshArmory),
        { type = "header", name = "What it saves", sub = true },
        Switch("armoryTitle", "The title too",
            "Only matters when Save my look is on. Also saves and puts back your title. It is saved by its name, so unlocking a new title can't change it."),
        Switch("armoryRole", "The group finder role too",
            "Only matters when Save my look is on. Also saves and puts back your group finder role (tank, healer or damage)."),
        Switch("armorySkillStyles", "Skill styles too",
            "Only matters when Save my look is on. Also saves the skill style (or no style) on each skill slotted on both bars, and puts them back when you load the build. Builds saved before you turn this on need saving once more."),
        { type = "header", name = "On the armory screen", sub = true },
        Switch("armoryLoaded", "Current build on the armory screen",
            "Shows \"Current build:\" with the icon and name of the build you have on now, at the top of the armory screen. It compares your skills on both bars and your gear (the very same items) with each build; champion points are not compared. If none matches, for example after you changed a skill or a piece of gear by hand, it says UNK. Keyboard mode only. Works without Save my look.", QOL.RefreshArmory),
        Switch("armoryShowLook", "Show the saved look on the armory screen",
            "Small icons at the right of the open build's header show what it keeps: costume, hat, mount, pet, personality and the rest, plus the group finder role and skill styles. Hover an icon for its name and the saved title. Keyboard mode only. Needs Save my look to have something to show.", QOL.RefreshArmory),
        Switch("armoryLock", "Lock button for armory builds",
            "Adds a lock next to the open build's arrow on the armory screen. Click it to lock that build: Save is greyed out for it so you can't overwrite it by accident; loading still works. Locks are per character. Turning this switch off lifts every lock (they come back if you turn it on again). Works without Save my look.", QOL.RefreshArmory),
        Switch("armorySort", "Sort the armory builds",
            "Adds \"Sort:\" at the top right of the armory screen. Click it to list your builds in the game's order, by name, by first saved, last saved, last loaded or group role. Only the order of the list changes: build numbers and what each build holds stay the same. The game keeps no dates for builds, so the times start counting from the first save or load with this on. Keyboard mode only. Works without Save my look.", QOL.RefreshArmory),
        Switch("armoryNames", "Suggest build names",
            "Adds \"Suggest a name\" to the armory's build settings window (where you rename a build and pick its icon). Click it to fill in a short name made from what the build holds: role (Tank, Heal or DPS), the classes its slotted skills come from (Arc, DK, NB, Sorc, Plar, Den, Necro), then up to three gear sets by their common nicknames. Example: Tank Arc/DK/NB Null/Spat/Slime. Parts are dropped to fit the game's name limit, and you can edit the name before closing. Keyboard mode only.", QOL.RefreshArmory),
        { type = "button", name = "Show saved styles",
          tooltip = "Lists in your chat window what each armory build of this character keeps (also /qol styles).",
          func = function() QOL.ShowArmoryLooks() end },

        { type = "header", name = "Bind for the Set Collection", state = On("bindOnLoot", "bindAtVendor") },
        { type = "description",
          text = "Gear that binds when equipped only goes into your Set Collection once it is bound. This binds the pieces in your bag that you haven't collected yet. " ..
                 "Bound items can't be traded or sold to other players any more. Locked and stolen items are left alone, and so are items looted in a group that can still be traded, unless you turn on the switch for them below. " ..
                 "Of the same piece only one is bound, the lowest quality." },
        { type = "button", name = "Bind set pieces",
          tooltip = "Finds the uncollected set pieces in your bag and asks before it binds them (also /qol bind, or a key under Controls > Keybindings).",
          func = function() QOL.BindForCollection() end },
        { type = "dropdown", name = "Best quality to bind",
          tooltip = "Pieces better than this are never bound, so you can still sell or trade them. Starts at Epic (purple), so only Legendary pieces are left out.",
          choices = { names[1] .. " (white)", names[2] .. " (green)", names[3] .. " (blue)", names[4] .. " (purple)", names[5] .. " (gold)" },
          choicesValues = { 1, 2, 3, 4, 5 },
          getFunc = function() return QOL.SV().bindQuality end,
          setFunc = function(value) QOL.SV().bindQuality = value end,
          default = ITEM_FUNCTIONAL_QUALITY_ARTIFACT },
        Switch("bindOnLoot", "Bind when looted",
            "Binds new uncollected set pieces as they land in your bag, without asking. Only the same pieces the button would bind, and of the same piece only one.", QOL.RefreshBind),
        Switch("bindAtVendor", "Bind when a vendor opens",
            "Each time you open a merchant, looks through your bag and binds the uncollected set pieces the button would bind, without asking. Catches pieces that were already in your bag. They are bound while the merchant window is open.", QOL.RefreshBind),
        Switch("bindTradeable", "Also bind group loot you could still trade",
            "Dungeon and trial drops bind when you pick them up, but for 2 hours you can still trade them to the group, and they only go into your Set Collection once that time runs out. With this on, the button and \"Bind when looted\" bind them right away, so group mates can't ask you for them any more."),

        { type = "header", name = "Food", state = On("foodEat", "foodWarn") },
        { type = "description", title = "What it does",
          text = "Auto eat eats the same food again before its buff runs out. It finds the food in your bag that gives the buff you have, " ..
                 "so there is nothing to set up. Addons can only use items outside combat, so it eats when the fight is over. " ..
                 "It knows nearly every food and drink from the first bite, through the library LibFoodDrinkBuff." },
        Switch("foodEat", "Auto eat",
            "When your food or drink buff has the minutes below or less left, the same food is eaten again from your bag. With no buff at all, it eats the food this character ate last. Never in combat or while dead. A chat line says what it ate, or that the food ran out. If another addon of yours eats food for you, turn that off so they don't conflict.", QOL.RefreshFood),
        { type = "slider", name = "Eat again with this many minutes left",
          tooltip = "Auto eat eats again once the buff has this many minutes or less left. A bigger number means it is less likely to run out in a long fight.",
          min = 1, max = 30, step = 1,
          getFunc = function() return QOL.SV().foodMinutes end,
          setFunc = function(value) QOL.SV().foodMinutes = value end,
          disabled = function() return not QOL.SV().foodEat end,
          default = 5 },
        { type = "dropdown", name = "Where to eat",
          tooltip = "Instances: group dungeons, trials, arenas, the Endless Archive and battlegrounds. Everywhere: it keeps a food buff up wherever you are.",
          choices = { "Instances only", "Everywhere" }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().foodWhere end,
          setFunc = function(value) QOL.SV().foodWhere = value end,
          disabled = function() return not QOL.SV().foodEat end,
          default = "instance" },
        { type = "description", title = "Warning", text = "A short flash and a chat line when you arrive without food, and again every few minutes until you eat." },
        Switch("foodWarn", "No food warning",
            "When you arrive in a group dungeon, trial, arena, the Endless Archive or a battleground without a food or drink buff, \"No food buff!\" flashes for a second with the sound below, and a chat line says so. With Auto eat on, it first gets a few seconds to eat.", QOL.RefreshFood),
        { type = "dropdown", name = "No food warning sound",
          tooltip = "The sound the no food warning plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().foodWarnSound end,
          setFunc = function(value) QOL.SV().foodWarnSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "slider", name = "Warn again every this many minutes",
          tooltip = "While you still have no food buff, the warning comes back this often until you eat or leave the place. Never in a fight or while dead: it waits until the fight is over. 0 warns only once, when you arrive.",
          min = 0, max = 15, step = 1,
          getFunc = function() return QOL.SV().foodWarnRepeat end,
          setFunc = function(value) QOL.SV().foodWarnRepeat = value end,
          disabled = function() return not QOL.SV().foodWarn end,
          default = 3 },
        { type = "button", name = "Try the warning",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = function() QOL.NoFoodAlert() end },

        { type = "header", name = "Research reminder", state = On("researchRemind") },
        { type = "description",
          text = "Tells you when this character has an empty research slot and still has traits to learn in that craft (blacksmithing, clothing, woodworking, jewelry). A craft with every trait learned is never named. " ..
                 "It checks a few seconds after you log in, and again when a research finishes while you play. Fury's Character Tracker has its own research alerts for all your characters: if both are on, you get two reminders." },
        Switch("researchRemind", "Remind me about empty research slots",
            "At login, and when a research finishes while you play, names each craft with an empty slot and traits still to learn: \"Research: 2 empty slots (Blacksmithing 1, Jewelry Crafting 1).\"", QOL.RefreshReminders),
        { type = "checkbox", name = "Show it on screen as a pop-up",
          tooltip = "On: a small pop-up in the middle of the screen with an OK button. Off: a chat line instead. Never during a fight: it waits until the fight is over. On to begin with.",
          getFunc = function() return QOL.SV().researchPopup end,
          setFunc = function(value) QOL.SV().researchPopup = value end,
          disabled = function() return not QOL.SV().researchRemind end,
          default = true },
        { type = "button", name = "Try it",
          tooltip = "Shows the reminder now with what this character has, even when nothing is due.",
          func = function() QOL.TryResearchReminder() end },

        { type = "header", name = "Riding reminder", state = On("ridingRemind") },
        { type = "description",
          text = "Tells you when this character can take a riding lesson at a stablemaster. Once speed, stamina and carry are all maxed, it stays quiet for good. " ..
                 "It checks a few seconds after you log in, and again the moment the wait runs out while you play. Fury's Character Tracker has its own riding alerts for all your characters: if both are on, you get two reminders." },
        Switch("ridingRemind", "Remind me when a riding lesson is ready",
            "At login, and when the wait for the next lesson runs out while you play: \"Riding lesson ready.\"", QOL.RefreshReminders),
        { type = "checkbox", name = "Show it on screen as a pop-up",
          tooltip = "On: a small pop-up in the middle of the screen with an OK button. Off: a chat line instead. Never during a fight: it waits until the fight is over. On to begin with.",
          getFunc = function() return QOL.SV().ridingPopup end,
          setFunc = function(value) QOL.SV().ridingPopup = value end,
          disabled = function() return not QOL.SV().ridingRemind end,
          default = true },
        { type = "button", name = "Try it",
          tooltip = "Shows the reminder now: lesson ready, the time until the next one, or all maxed.",
          func = function() QOL.TryRidingReminder() end },

        { type = "header", name = "Auto repair", state = On("repairKits", "repairMerchant", "repairWarn") },
        { type = "description", title = "What it does",
          text = "Repairs the gear you have on with repair kits from your bag when a piece drops to the durability you pick. " ..
                 "A Crown Repair Kit repairs everything you have on at once; the ordinary kits repair one piece each. Group repair kits are never used. " ..
                 "It waits while you are in combat or dead." },
        Switch("repairKits", "Auto repair with repair kits",
            "When a piece of gear you have on drops to the durability below, it is repaired with a kit from your bag: of the ordinary kits, the cheapest one that brings it back to 100%. A chat line says what was repaired and how many kits are left. If another addon of yours repairs with kits, turn that off so they don't conflict.", QOL.RefreshRepair),
        { type = "slider", name = "Repair at this durability (%)",
          tooltip = "A piece is repaired once its durability is at or below this. Gear at 0% gives none of its armor or stats.",
          min = 1, max = 99, step = 1,
          getFunc = function() return QOL.SV().repairAt end,
          setFunc = function(value) QOL.SV().repairAt = value end,
          disabled = function() return not QOL.SV().repairKits end,
          default = 25 },
        Switch("repairCrownFirst", "Crown Repair Kits first",
            "On: a Crown Repair Kit (from the Crown Store) is used first, repairing everything you have on at once. Off: Crown Repair Kits are used only when your ordinary kits are gone."),
        Switch("repairBag", "Gear in your bag too",
            "Also repairs damaged gear in your backpack (for example gear you took off) once it is at or below the durability above, with ordinary kits. A Crown Repair Kit only repairs what you have on. Uses up kits on spare gear, so leave it off if kits are scarce. Needs Auto repair on.", QOL.RefreshRepair),
        { type = "dropdown", name = "Where to repair",
          tooltip = "Instances: group dungeons, trials, arenas, the Endless Archive and battlegrounds. Everywhere: wherever you are.",
          choices = { "Instances only", "Everywhere" }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().repairWhere end,
          setFunc = function(value) QOL.SV().repairWhere = value end,
          disabled = function() return not QOL.SV().repairKits end,
          default = "instance" },
        { type = "description", title = "At merchants", text = "Repair with gold instead of kits when you talk to a merchant." },
        Switch("repairMerchant", "Repair at merchants",
            "When you talk to a merchant who repairs, everything you have on and everything in your bag is repaired for gold, at any durability, and a chat line says what it cost. Works with or without Auto repair. If you can't afford it, a chat line says so and nothing is repaired. If another addon of yours repairs at merchants, turn that off so they don't conflict.", QOL.RefreshRepair),
        { type = "description", title = "Warning", text = "A short flash and a chat line when you are out of repair kits." },
        Switch("repairWarn", "Out of kits warning",
            "When gear needs a repair and you have no kits left, or you arrive in a group dungeon, trial, arena, the Endless Archive or a battleground with no kits at all, \"Out of repair kits!\" flashes for a second with the sound below, and a chat line says so. Said once, until you have kits again or change zones. Needs Auto repair on."),
        { type = "dropdown", name = "Out of kits warning sound",
          tooltip = "The sound the out of kits warning plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().repairSound end,
          setFunc = function(value) QOL.SV().repairSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "button", name = "Try the warning",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = function() QOL.OutOfKitsAlert() end },

        { type = "header", name = "Auto charge weapons", state = On("chargeWeapons", "chargeWarn") },
        { type = "description", title = "What it does",
          text = "Charges the enchanted weapons you have on, front bar and back bar, with a filled soul gem from your bag when one drops to the charge you pick. " ..
                 "Ordinary filled soul gems go first unless you pick Crown soul gems first. " ..
                 "To begin with it only works in instances (dungeons, trials, arenas, the Endless Archive and battlegrounds); pick Everywhere under Where to charge for everywhere else too. " ..
                 "It waits while you are in combat or dead." },
        Switch("chargeWeapons", "Auto charge weapons",
            "When an enchanted weapon you have on (front bar or back bar) drops to the charge below, it is charged with a filled soul gem from your bag: of the ordinary ones, the smallest that fills it. A chat line says what was charged and how many soul gems are left. Works in instances only unless you pick Everywhere below. If another addon of yours charges weapons, turn that off so they don't conflict.", QOL.ChargeSwitched),
        { type = "slider", name = "Charge at this weapon charge (%)",
          tooltip = "A weapon is charged once its charge is at or below this. At 0% its enchantment does nothing.",
          min = 1, max = 99, step = 1,
          getFunc = function() return QOL.SV().chargeAt end,
          setFunc = function(value) QOL.SV().chargeAt = value; QOL.ChargeSettingChanged() end,
          disabled = function() return not QOL.SV().chargeWeapons end,
          default = 20 },
        Switch("chargeCrownFirst", "Crown soul gems first",
            "On: Crown soul gems (from the Crown Store, crown crates and rewards) are used first. Off: they are used only when your ordinary filled soul gems are gone."),
        { type = "dropdown", name = "Where to charge",
          tooltip = "Instances only (to begin with): group dungeons, trials, arenas, the Endless Archive and battlegrounds. Everywhere: wherever you are, so also out in the world and in towns.",
          choices = { "Instances only", "Everywhere" }, choicesValues = { "instance", "always" },
          getFunc = function() return QOL.SV().chargeWhere end,
          setFunc = function(value) QOL.SV().chargeWhere = value; QOL.ChargeSettingChanged() end,
          disabled = function() return not QOL.SV().chargeWeapons end,
          default = "instance" },
        { type = "description", title = "Warning", text = "A short flash and a chat line when you are out of filled soul gems." },
        Switch("chargeWarn", "Out of soul gems warning",
            "When a weapon needs a charge and you have no filled soul gems left, or you arrive in a group dungeon, trial, arena, the Endless Archive or a battleground with enchanted weapons and no filled soul gems at all, \"Out of soul gems!\" flashes for a second with the sound below, and a chat line says so. Said once, until you have soul gems again or change zones. Needs Auto charge weapons on."),
        { type = "dropdown", name = "Out of soul gems warning sound",
          tooltip = "The sound the out of soul gems warning plays. Pick No sound for the flash alone.",
          choices = soundNames, choicesValues = soundKeys,
          getFunc = function() return QOL.SV().chargeSound end,
          setFunc = function(value) QOL.SV().chargeSound = value end,
          default = "NEW_NOTIFICATION" },
        { type = "button", name = "Try the warning",
          tooltip = "Plays the sound and shows the flash once. Close the settings to see the flash on the game world.",
          func = function() QOL.OutOfGemsAlert() end },

        { type = "header", name = "Pets and companions away", state = On("petsAway", "companionAway") },
        { type = "description", title = "What it does",
          text = "Puts your vanity pet and your companion away when you arrive in the places below. One you summon after that stays out. " ..
                 "In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. It can only put away your own companion, not other players'. If you arrive during a fight, it waits until the fight is over." },
        Switch("petsAway", "Put my pet away",
            "Puts your vanity pet away when you arrive in the places you tick below, so it doesn't clutter the fight. A chat line says so.", QOL.RefreshPets),
        Switch("companionAway", "Put my companion away",
            "Puts your companion away when you arrive in the places you tick below. One you summon after that stays out. In a full group the game only hides your companion, and it pops back out when someone drops (for example goes link dead), then taunts or hits the wrong thing. This really dismisses it, hidden or not, so it can't pop back out. It can only put away your own companion, not other players'. A chat line says so.", QOL.RefreshPets),
        { type = "description", title = "Where", text = "Trials is ticked to begin with; tick the others you want." },
        (function() local o = Switch("petsTrials", "Trials", "Put them away in trials. Ticked to begin with.", QOL.RefreshPets); o.default = true; return o end)(),
        Switch("petsDungeons", "Group dungeons", "Put them away in group dungeons, normal and veteran.", QOL.RefreshPets),
        Switch("petsArenas", "Arenas", "Put them away in Dragonstar, Maelstrom, Blackrose Prison and Vateshran Hollows.", QOL.RefreshPets),
        Switch("petsEndless", "Endless Archive", "Put them away in the Endless Archive.", QOL.RefreshPets),
        { type = "description", title = "When you leave", text = "When you leave for anywhere else, the pet and companion you had out when you arrived come back out (as soon as you are somewhere they are allowed, and not in combat). One you dismissed yourself stays away." },

        -- 1.0.52: ideas from Bandits User Interface ("Automation"), our own code (Automation.lua).
        { type = "header", name = "Delete mail notification", state = On("mailNoAsk") },
        { type = "description",
          text = "Deleting a mail with nothing attached happens at once, with no \"Delete this mail?\" box. Mail that still holds items or gold keeps the game's own warning." },
        Switch("mailNoAsk", "Delete empty mail without asking",
            "Deletes a mail with nothing attached at once, without the game's \"Delete this mail?\" box. Mail that still holds items or gold keeps the game's own warning.", QOL.RefreshPopups),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Leave group notification", state = On("leaveNoAsk") },
        { type = "description",
          text = "Leave group, from the group window or a menu, leaves at once without the \"Leave group?\" box. Leaving inside a dungeon, trial or battleground throws you out of it, so there it still asks while \"Still ask inside dungeons, trials and battlegrounds\" is on. " ..
                 "There is also a Leave group key under Controls > Keybindings > Fury's Quality of Life." },
        Switch("leaveNoAsk", "Leave group without asking",
            "Leaves the group at once, without the game's \"Leave group?\" box.", QOL.RefreshPopups),
        (function() local o = Switch("leaveAskInstance", "Still ask inside dungeons, trials and battlegrounds",
            "Leaving there throws you out of the dungeon, trial or battleground, so the game's box still asks first. Untick it to leave at once there too. On to begin with.", QOL.RefreshPopups)
            o.default = true
            o.disabled = function() return not QOL.SV().leaveNoAsk end
            return o end)(),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Large group notification", state = On("largeNoAsk", "largeHideLine") },
        { type = "description",
          text = "Inviting a fifth player sends the invite at once, without the \"Large Group Conversion\" box. The chat lines \"Your group is now a large group.\" and \"...a small group.\" can be hidden too." },
        Switch("largeNoAsk", "Invite into a large group without asking",
            "Sends the invite at once, without the game's warning that some dungeons only allow groups of four.", QOL.RefreshPopups),
        Switch("largeHideLine", "Hide the large group and small group chat lines",
            "Hides \"Your group is now a large group.\" and \"Your group is now a small group.\" in chat.", QOL.RefreshChatLines),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Travel to group leader", state = On("leaderNoPrompt") },
        { type = "description",
          text = "When you join a group whose leader is somewhere else, the game asks \"Travel to group leader?\". This hides that prompt. Group finder groups use the game's own jump and are not touched. You can still travel from the group window." },
        Switch("leaderNoPrompt", "No travel to group leader prompt",
            "Hides the game's \"Travel to group leader?\" prompt when you join a group.", QOL.RefreshLeaderPrompt),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Friends notification", state = On("friendLines") },
        { type = "description",
          text = "Hides the chat lines that say a friend has logged on or off. Your friends list still shows who is online." },
        Switch("friendLines", "Hide friend online and offline lines",
            "Hides the chat lines \"has logged on\" and \"has logged off\" for your friends.", QOL.RefreshChatLines),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Wayshrine confirmation", state = On("wayshrineNoAsk") },
        { type = "description",
          text = "At a wayshrine, picking a place on the map takes you there at once, without the \"Travel to ...?\" box. Travel from the map away from a wayshrine costs gold, so it still asks unless you tick the second switch. " ..
                 "With a travel cooldown, or not enough gold, the game's own box shows as always." },
        Switch("wayshrineNoAsk", "Travel at once from a wayshrine",
            "Picking a place on the map at a wayshrine takes you there at once, without the game's box.", QOL.RefreshPopups),
        (function() local o = Switch("wayshrineRecall", "Also from the map anywhere (costs gold)",
            "Travel from the map away from a wayshrine goes at once too, and pays the gold the game shows. Only when there is no cooldown and you have the gold.", QOL.RefreshPopups)
            o.disabled = function() return not QOL.SV().wayshrineNoAsk end
            return o end)(),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Locked item confirmation", state = On("lockedConfirm") },
        { type = "description",
          text = "When you improve, retrait or enchant a locked item, the game makes you type CONFIRM. This types the word in for you. You still press Accept yourself. Keyboard interface only." },
        Switch("lockedConfirm", "Type CONFIRM for me",
            "Fills in CONFIRM in the game's box for locked items at the improvement, retrait and enchanting screens. You still press Accept.", QOL.RefreshPopups),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Looting while sneaking", state = On("stolenSneak") },
        { type = "description",
          text = "While you are hidden (crouched with the eye closed, or invisible), the game's own \"Auto Loot Stolen\" setting is turned on, so stolen items are looted the way the game auto loots. The moment you are seen or stand up, it is turned off again. It is also turned off at logout and when you turn this off, so it can never stay stuck on. The game's \"Auto Loot\" must be on for it to work. Taking stolen items can earn a bounty if someone sees you." },
        Switch("stolenSneak", "Take stolen items while hidden",
            "Turns the game's Auto Loot Stolen on only while you are hidden, and off again when you are not. While this is on, leave the game's own Auto Loot Stolen to it.", QOL.RefreshStolenLoot),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        -- 2026.12.08.23: Leads window (Leads.lua)
        { type = "header", name = "Leads", state = On("leads") },
        { type = "description",
          text = "A window with every antiquity lead: zone, where to find the lead (from the UESP wiki, English), codex entries still missing, times dug, type, and when the leads you hold run out. " ..
                 "Pick what to show (Can still find, Leads I hold, Never dug, Missing lore, All), one zone or all, and which types to show. " ..
                 "Hide treasure, Hide finished lore and Hide one-time leads already dug are ticks in the window; it remembers your picks. Click a heading to sort. " ..
                 "/qol leads or a key (Controls > Addon Keybinds) opens it." },
        { type = "checkbox", name = "Leads window",
          tooltip = "Lets /qol leads, the key and the button below open the window. Nothing is built until you open it. Starts turned off.",
          getFunc = function() return QOL.SV().leads end,
          setFunc = function(value) QOL.SV().leads = value end, default = false },
        { type = "button", name = "Open the window", width = "half",
          tooltip = "Opens the Leads window. /qol leads does the same.",
          disabled = function() return not QOL.SV().leads end,
          func = function() QOL.ToggleLeads() end },
        { type = "button", name = "Reset place and size", width = "half",
          tooltip = "Puts the window back in the middle of the screen at its first size.",
          disabled = function() return not QOL.SV().leads end,
          func = function() QOL.ResetLeadsSpot() end },
        { type = "description", title = "Other addons", text = "If you have an addon that does this, turn it off so they don't conflict." },

        -- 2026.12.08.20: moved here from Inventory Ledger (Surveys.lua)
        { type = "header", name = "Survey maps", state = On("surveys") },
        { type = "description",
          text = "A small list on screen of every zone you hold survey reports or treasure maps for: kinds of survey - survey reports / treasure maps. " ..
                 "At a survey spot it counts the nodes you dig, says how many reports for that spot are left, and can alert you on your last one. " ..
                 "/qol surveys or a key (Controls > Addon Keybinds) hides and shows it. Zone names and survey nodes are read from the game's English names, so it needs the game in English." },
        { type = "checkbox", name = "Show the survey maps list",
          tooltip = "Turns the list on. Bag only to begin with: the bank and your other characters are switches of their own below. Starts turned off.",
          getFunc = function() return QOL.SV().surveys end,
          setFunc = function(value) QOL.SV().surveys = value; QOL.SV().surveysShown = true; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Move the list",
          tooltip = "Drag the list where you want it, then turn this off so it stays put.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysMove end,
          setFunc = function(value) QOL.SV().surveysMove = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Also show it with the world map",
          tooltip = "Shows the list while the world map is open too, to plan the route.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysWorldMap end,
          setFunc = function(value) QOL.SV().surveysWorldMap = value; QOL.RefreshSurveys() end, default = false },
        { type = "header", name = "What it counts", sub = true },
        { type = "checkbox", name = "Count the bank too",
          tooltip = "Adds the survey reports and maps in your bank. Each zone then says where they are: bag, bank. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysBank end,
          setFunc = function(value) QOL.SV().surveysBank = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Count my other characters too",
          tooltip = "Adds the survey reports and maps your other characters carry. Quality of Life remembers each character the next time you play it with this on, so a character shows up after you log it in once. Each zone then names who holds them. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlts end,
          setFunc = function(value) QOL.SV().surveysAlts = value; QOL.RefreshSurveys() end, default = false },
        { type = "checkbox", name = "Zones with survey reports",
          tooltip = "Lists zones you hold survey reports for. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysShowSurveys end,
          setFunc = function(value) QOL.SV().surveysShowSurveys = value; QOL.RefreshSurveys() end, default = true },
        { type = "checkbox", name = "Zones with treasure maps",
          tooltip = "Lists zones you hold treasure maps for. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysShowMaps end,
          setFunc = function(value) QOL.SV().surveysShowMaps = value; QOL.RefreshSurveys() end, default = true },
        { type = "header", name = "Order and text", sub = true },
        { type = "checkbox", name = "The zone you are in first",
          tooltip = "Puts the zone you are in at the top of the list. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysHereFirst end,
          setFunc = function(value) QOL.SV().surveysHereFirst = value; QOL.RefreshSurveys() end, default = true },
        { type = "dropdown", name = "Sort by",
          tooltip = "The order of the list. Numbers go from most to fewest.",
          choices = { "Zone name", "Kinds of survey", "Survey reports", "Treasure maps" }, choicesValues = { "name", "kinds", "surveys", "maps" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysSortBy end,
          setFunc = function(value) QOL.SV().surveysSortBy = value; QOL.RefreshSurveys() end, default = "name" },
        { type = "dropdown", name = "Then by",
          tooltip = "The order for zones that are the same on the first choice.",
          choices = { "Zone name", "Kinds of survey", "Survey reports", "Treasure maps" }, choicesValues = { "name", "kinds", "surveys", "maps" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysThenBy end,
          setFunc = function(value) QOL.SV().surveysThenBy = value; QOL.RefreshSurveys() end, default = "surveys" },
        { type = "editbox", name = "Line format",
          tooltip = "How each zone's line reads. <<1>> zone name, <<2>> kinds of survey, <<3>> survey reports, <<4>> treasure maps. To begin with: <<1>>: <<2>> - <<3>> / <<4>>",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysFormat end,
          setFunc = function(value) QOL.SV().surveysFormat = value; QOL.RefreshSurveys() end },
        { type = "header", name = "At a survey spot", sub = true },
        { type = "checkbox", name = "Node counter",
          tooltip = "After you use a survey report, a line at the top of the list counts the nodes you dig (of 6) and says how many reports for that spot are left. On to begin with.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysCounter end,
          setFunc = function(value) QOL.SV().surveysCounter = value; QOL.RefreshSurveys() end, default = true },
        { type = "dropdown", name = "Alert on your last report for a spot",
          tooltip = "When the alert comes: on the first node (as the report is used) or on the last node (the 6th).",
          choices = { "On the first node", "On the last node" }, choicesValues = { "first", "last" },
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertWhen end,
          setFunc = function(value) QOL.SV().surveysAlertWhen = value end, default = "last" },
        { type = "checkbox", name = "Alert on screen",
          tooltip = "Shows \"Last survey for this spot\" on screen. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertScreen end,
          setFunc = function(value) QOL.SV().surveysAlertScreen = value end, default = false },
        { type = "checkbox", name = "Alert sound",
          tooltip = "Plays the sound below. Starts turned off.",
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysAlertSound end,
          setFunc = function(value) QOL.SV().surveysAlertSound = value end, default = false },
        { type = "dropdown", name = "Sound",
          tooltip = "The alert's sound.",
          choices = soundNames, choicesValues = soundKeys,
          disabled = function() return not QOL.SV().surveys end,
          getFunc = function() return QOL.SV().surveysSound end,
          setFunc = function(value) QOL.SV().surveysSound = value end, default = "NEW_NOTIFICATION" },
        { type = "button", name = "Try the alert",
          tooltip = "Shows the on-screen alert and plays the sound once.",
          func = function() QOL.TrySurveyAlert() end },
        { type = "description", title = "Other addons", text = "If another addon of yours shows a survey list or marks survey nodes, turn that off so they don't conflict." },

        { type = "header", name = "Close books", state = On("booksClose") },
        { type = "description",
          text = "Books, notes and letters you open in the world close at once. You still learn them: lore books and skill-line books count the moment they open. Want to read one? Open the same book again within 10 seconds and it stays open. Books you read from the Lore Library or your bag are left alone." },
        Switch("booksClose", "Close books at once",
            "Closes books, notes and letters you open in the world. Open the same one again within 10 seconds to read it.", QOL.RefreshBooks),
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },

        { type = "header", name = "Open all and Fillet all", state = On("openAll", "autoFillet") },
        { type = "description",
          text = "Two buttons on the inventory screen, under your weapons: Open all opens every container in your bag, one after another, and takes what is inside. Fillet all fillets every fish. Press again to stop. " ..
                 "They stop by themselves in combat, when your bag is nearly full, or when an item doesn't open. Locked items are skipped. One chat line at the end says what was done. Also /qol openall, /qol fillet and keys you can bind. " ..
                 "Auto fillet (its own switch) fillets each fish as it lands, without any button, once you stop fishing." },
        Switch("openAll", "Open all and Fillet all buttons",
            "Shows Open all and Fillet all under your weapons, on the left of the inventory screen. The number on each says how many are in your bag.", QOL.RefreshOpenAllButtons),
        { type = "slider", name = "Stop when free bag slots drop to",
          tooltip = "Open all, Fillet all and Auto fillet stop when your bag has this many free slots or fewer, so loot always has room.",
          min = 0, max = 20, step = 1,
          getFunc = function() return QOL.SV().openAllSlots end,
          setFunc = function(value) QOL.SV().openAllSlots = value end,
          default = 5 },
        Switch("autoFillet", "Auto fillet",
            "Fillets each fish as it lands in your bag, no button needed. Waits until you stop fishing and are out of combat, and stops at the free bag slots below. Works with or without the buttons.", QOL.RefreshAutoFillet),
        { type = "button", name = "Open all", width = "half",
          tooltip = "Opens every container in your bag now. Also /qol openall, and a key you can bind.",
          func = function() QOL.OpenAll() end },
        { type = "button", name = "Fillet all", width = "half",
          tooltip = "Fillets every fish in your bag now. Also /qol fillet, and a key you can bind.",
          func = function() QOL.FilletAll() end },
        { type = "description", title = "Other addons", text = "If any other addons have this turned on, turn it off there so only one of them does it." },
    }
    QOL.GameSettingsOptions(options)
    -- 1.0.48: every feature (a box with On/Off) and its first switch, for the Start here walkthrough.
    QOL.walkFeatures = {}
    local feature
    for _, option in ipairs(options) do
        if option.type == "header" and not option.sub then
            feature = nil
            if option.state then
                feature = { name = option.name, state = option.state }
                QOL.walkFeatures[#QOL.walkFeatures + 1] = feature
            end
        elseif option.type == "checkbox" and feature and not feature.switch then
            feature.switch = option
        end
    end
    options = Boxes(Grouped(options))   -- 1.0.49: in five groups
    QOL.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysQualityOfLife_Settings", options)
    QOL.Theme.StylePanel(panel)   -- 1.0.17: glyph and Prose Antique title
    -- 1.0.22: the main window, Start here and these settings in one (LibFury, T.SettingsWindow).
    -- It is filled from this same list, so both always hold the same settings.
    local about, overview = QOL.StartGuide()
    QOL.settingsWindow = QOL.Theme.SettingsWindow(options, {
        panel = panel, title = QOL.title, version = QOL.version,
        about = about, overview = overview,
        start = function() QOL.ShowWalkthrough() end,   -- 1.0.48: Start here opens the walkthrough (LibFury 1.0.3)
        startTip = "New here? A short guide through the first setup: every feature with its main switch.\n(also /qol start)",
        gear = function() QOL.OpenSettings() end,
        gearTip = "The same settings in the game's settings page (also /qol settings)",
    })
end

-- The game's own settings page (Settings > Addons > Fury's Quality of Life): the main window's gear,
-- /qol settings, the Command Center tiles and the sidebar.
function QOL.OpenSettings()
    QOL.HideStart()
    LibAddonMenu2:OpenToPanel(panel)
end
