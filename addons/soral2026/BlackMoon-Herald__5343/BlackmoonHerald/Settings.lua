-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The settings window (/herald) and the crafting materials window (/herald materials).
-- Every option changes through its typed command in BlackmoonHerald.lua, so both always agree.
local HUD = BlackmoonHerald
local WM = WINDOW_MANAGER
local WIDTH = HUD.Page.WIDTH
local LEFT_ROOM, MARGIN, FIRST = 270, 40, 108
local RIGHT_X = LEFT_ROOM + 24
local RIGHT_W = WIDTH - RIGHT_X - MARGIN
local WHITE_ON, QUIET = { 0.96, 0.88, 0.7 }, { 0.75, 0.72, 0.65 }
local ON, OFF = { 0.55, 0.85, 0.5 }, { 0.85, 0.45, 0.36 }
local BIG, BODY, SMALL = "$(ANTIQUE_FONT)|26|soft-shadow-thick", "$(BOLD_FONT)|18|soft-shadow-thin", "$(MEDIUM_FONT)|15|soft-shadow-thin"
local WHOLE = { 0, 1, 0, 1 }

local function Guard(f)
    return function(...)
        local ok, message = pcall(f, ...)
        if not ok then HUD.sv.settingsError = tostring(message) end
    end
end

-- Pieces used by both windows ---------------------------------------------------------------

local function Flat(window, parent, name, width, height, colour, level)
    HUD.Page.Own(window)
    local t = HUD.Page.Art(parent, name, "fr_flat", width, height, WHOLE, level)
    t:SetColor(colour[1], colour[2], colour[3], colour[4])
    return t
end

local function Button(window, parent, name, text, width, run)
    HUD.Page.Own(window)
    local b = WM:CreateControl(window:GetName() .. name, parent, CT_CONTROL)
    b:SetDimensions(width, 32)
    b:SetMouseEnabled(true)
    HUD.Page.Art(b, name .. "Art", "chat_tab_on", width, 32, { 0, 104 / 128, 0, 52 / 64 }, 3):SetAnchor(CENTER, b, CENTER, 0, 0)
    b.label = HUD.Page.Text(b, name .. "Text", "$(BOLD_FONT)|17|soft-shadow-thin", 4, 4, width - 8, 24, TEXT_ALIGN_CENTER, 0.96, 0.88, 0.7)
    b.label:SetText(text)
    b:SetHandler("OnMouseEnter", function() b.label:SetColor(1, 1, 1, 1) end)
    b:SetHandler("OnMouseExit", function() b.label:SetColor(0.96, 0.88, 0.7, 1) end)
    b:SetHandler("OnMouseUp", function(_, mouse, inside) if inside and mouse == MOUSE_BUTTON_INDEX_LEFT then run(b) end end)
    return b
end

local function Window(name, title, hint, height, free)
    local w = WM:CreateTopLevelWindow(name)
    w:SetHidden(true)
    w:SetMouseEnabled(true)
    w:SetMovable(true)
    w:SetClampedToScreen(true)
    w:SetDrawTier(DT_HIGH)
    w:SetDimensions(WIDTH, height)
    w:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    w:SetScale(zo_min(1, GuiRoot:GetHeight() * 0.95 / height))
    HUD.Page.Frame(w, height)
    HUD.Page.Text(w, "Title", "$(ANTIQUE_FONT)|30|soft-shadow-thick", 0, 18, WIDTH, 36, TEXT_ALIGN_CENTER, 0.96, 0.84, 0.56):SetText(title)
    w.hint = HUD.Page.Text(w, "Hint", SMALL, 0, 54, WIDTH, 22, TEXT_ALIGN_CENTER, QUIET[1], QUIET[2], QUIET[3])
    w.hint:SetText(hint)
    Flat(w, w, "Side", LEFT_ROOM - 20, height - FIRST - 24, { 0, 0, 0, 0.3 }, 2):SetAnchor(TOPLEFT, w, TOPLEFT, 18, FIRST - 6)
    Flat(w, w, "SideLine", 2, height - FIRST - 24, { 0.45, 0.33, 0.17, 0.8 }, 3):SetAnchor(TOPLEFT, w, TOPLEFT, LEFT_ROOM, FIRST - 6)
    w.choices = {}
    if not free then -- closed by Escape, shows the mouse
        SCENE_MANAGER:RegisterTopLevel(w, false)
        HUD.AddCross(w, function() HUD.HideWindow(w) end)
    end
    return w
end

-- The list at the left. show(number) fills the right side.
-- A name in a table is a heading between the choices; low is the height of a choice when there are many.
local function AddChoices(w, names, show, low)
    local high, y, i = low or 42, FIRST, 0
    function w.Choose(number)
        w.chosen = number
        for i, c in ipairs(w.choices) do
            local on = i == number
            c.back:SetHidden(not on)
            c.mark:SetHidden(not on)
            local colour = on and WHITE_ON or QUIET
            c.label:SetColor(colour[1], colour[2], colour[3], 1)
        end
        show(number)
    end
    local function Add(name)
        i = i + 1
        local i = i
        local c = WM:CreateControl(w:GetName() .. "Choice" .. i, w, CT_CONTROL)
        c:SetDimensions(LEFT_ROOM - 24, high)
        c:SetAnchor(TOPLEFT, w, TOPLEFT, 20, y)
        y = y + high + (low and 1 or 2)
        c:SetMouseEnabled(true)
        c.back = Flat(w, c, "ChoiceBack" .. i, LEFT_ROOM - 24, high, { 0.85, 0.62, 0.3, 0.2 }, 3)
        c.back:SetAnchor(TOPLEFT, c, TOPLEFT, 0, 0)
        c.mark = Flat(w, c, "ChoiceMark" .. i, 4, high, { 0.9, 0.68, 0.32, 0.9 }, 4)
        c.mark:SetAnchor(TOPLEFT, c, TOPLEFT, 0, 0)
        c.label = HUD.Page.Text(c, "ChoiceText" .. i, low and "$(BOLD_FONT)|18|soft-shadow-thin" or "$(BOLD_FONT)|19|soft-shadow-thin", 18, (high - 26) / 2, LEFT_ROOM - 50, 26, TEXT_ALIGN_LEFT, 1, 1, 1)
        c.label:SetText(name)
        c:SetHandler("OnMouseEnter", function() c.label:SetColor(1, 1, 1, 1) end)
        c:SetHandler("OnMouseExit", function()
            local colour = w.chosen == i and WHITE_ON or QUIET
            c.label:SetColor(colour[1], colour[2], colour[3], 1)
        end)
        c:SetHandler("OnMouseUp", function(_, _, inside) if inside then w.Choose(i) end end)
        w.choices[i] = c
    end
    for n, name in ipairs(names) do
        if type(name) == "table" then
            HUD.Page.Own(w)
            HUD.Page.Text(w, "Group" .. n, SMALL, 26, y + 5, LEFT_ROOM - 50, 20, TEXT_ALIGN_LEFT, 0.93, 0.74, 0.36):SetText(name[1])
            y = y + 27
        else
            Add(name)
        end
    end
end

-- delay: a typed command first has to close the chat entry, which would close the window too.
local function Toggle(w, delay, before)
    if not w:IsHidden() then
        HUD.HideWindow(w)
        return
    end
    local function Open()
        before()
        HUD.ShowWindow(w)
    end
    if delay and delay > 0 then zo_callLater(function() Open() end, delay) else Open() end
end

-- The windows that show the mouse, for the change to gamepad mode.
function HUD.HideOpenWindows()
    for _, name in ipairs({ "Settings", "Help", "Materials", "Report", "Progress", "Champion", "CraftPotions" }) do
        local w = _G["BlackmoonHerald" .. name]
        if w and not w:IsHidden() then SCENE_MANAGER:HideTopLevel(w) end
    end
end

HUD.Kit = { Window = Window, Button = Button, Flat = Flat, AddChoices = AddChoices, Toggle = Toggle, Guard = Guard, RIGHT_X = RIGHT_X, RIGHT_W = RIGHT_W }

-- The options -------------------------------------------------------------------------------
-- kind, key in the saved settings, name, explanation, typed command. "watch:Riding" and
-- "say:loot" are switches inside a table. Buttons: kind, name, explanation, what it does, and
-- ask = true for a second click before it overwrites something. A text that begins with # is the
-- title of a section. command: also what the page of typed commands shows; words: what may follow.

local page
local function Percent(value) return string.format("%d%%", zo_round(value * 100)) end
local function Pixels(value) return string.format("%d px", zo_round(value)) end
local function OfScreen(value) return Percent(zo_min(1, value * GuiRoot:GetHeight() / GuiRoot:GetWidth())) end
local function Times(value) return string.format("%.1f x", value) end

local function Switch(key, name, about, command) return { kind = "check", key = key, name = name, about = about, command = command } end
local function Slide(key, name, about, command, low, high, step, show) return { kind = "slider", key = key, name = name, about = about, command = command, low = low, high = high, step = step, show = show } end
local function Craft(key, name) return Switch("craft:" .. key, name, function() return HUD.CraftState(key) end, "craft " .. key) end
local function Act(name, about, text, run, ask, command) return { kind = "button", name = name, about = about, text = text, run = run, ask = ask, command = command } end

-- A window that was opened from here gets a button at its lower left that leads back to the
-- same category. It is not there when the window was opened in another way.
local ReloadIfWaiting -- defined below
local function GiveBack(name)
    local w = _G[name]
    if not w then return end
    if not w.back then
        w.back = Button(w, w, "BackToSettings", "Back to settings", 180, function()
            w.goingBack = true
            HUD.HideWindow(w)
            HUD.ToggleSettings(100)
        end)
        w.back:SetAnchor(BOTTOMLEFT, w, BOTTOMLEFT, 34, -22)
        w:SetHandler("OnHide", function()
            if w.back:IsControlHidden() then return end -- its own state: the window around it is hidden already
            w.back:SetHidden(true)
            if not w.goingBack then ReloadIfWaiting() end
            w.goingBack = nil
        end, "BlackmoonHeraldBack")
    end
    w.back:SetHidden(false)
end

-- Changes that wait for a reload keep waiting while the other window is open.
local function HideForNow()
    page.leaving = true
    HUD.HideWindow(page)
    page.leaving = nil
end

local function Leave(command, name)
    return function()
        HideForNow()
        zo_callLater(function()
            local w = _G[name]
            if not w or w:IsHidden() then HUD.Run(command) end
            GiveBack(name)
        end, 100)
    end
end

-- One row for a kind of mark in Places.lua.
local function Place(key)
    for _, kind in ipairs(HUD.PLACE_KINDS or {}) do
        if kind.key == key then
            return { kind = "menu", key = "place:" .. key, name = kind.name, about = kind.about, list = { { "both", "Both maps" }, { "big", "Big map only" }, { "off", "Off" } } }
        end
    end
end

-- The groups at the left, each with its categories.
local GROUPS = {
    { "ON YOUR SCREEN",
        { "Screen and windows",
            "#Your screen",
            { kind = "menu", key = "layout", name = "Screen layout", ask = true, default = "auto", command = "screen", words = "auto, 32, 21, 1440 or 1080", get = function() return HUD.sv.layout end, set = function(value) HUD.SetLayout(value) end,
                about = function() return HUD.sv.layout == "auto" and string.format("Sizes and places that suit your screen. Found: %s.", HUD.layout.spec.name) or "Sizes and places for one kind of screen. Each layout keeps what you moved." end,
                list = { { "auto", "Automatic" }, { "32:9", "32:9, very wide", "5120 x 1440" }, { "21:9", "21:9, wide", "3440 x 1440" }, { "16:9-1440", "16:9 at 1440p", "2560 x 1440" }, { "16:9-1080", "16:9 at 1080p", "1920 x 1080" } } },
            Act("Start this layout afresh", "All its places and sizes return to those the addon came with.", "Reset", function() HUD.ResetLayout() end, true),
            { kind = "button", name = "Take the last layout change back", text = "Undo", command = "screen undo", ask = function() return HUD.sv.layoutUndo ~= nil end, run = function() HUD.UndoLayout() end,
                about = function() local u = HUD.sv.layoutUndo return u and string.format("Back to %s, exactly as it was.", HUD.LayoutName(u.choice)) or "Nothing to take back." end },
            "#Loot and alerts on a wide screen",
            Switch("enabled", "Keep them near the middle", "Loot, alerts and the like stay out of the far edges, where you would miss them.", { "on", "off" }),
            Slide("ratio", "Room they may use", "Share of the screen's width, around the middle.", "width", 1.3, 3.5, 0.1, OfScreen),
            "#The game's windows",
            Switch("windows", "Movable windows", "Drag the bag, the character page and the others by the grip above them.", "windows"),
            Switch("windowFrames", "Bronze borders", "Gives the game's windows the same border as this one, also with a controller.", "windows frame"),
            Switch("windowInside", "Stone inside the windows", "Carved title bars, buttons and rows in the bag, the skills and the others, in both modes.", "windows inside"),
            Switch("windowClose", "An X to close windows", "At the top right of the game's windows and ours. It does the same as the key for Exit.", "windows close"),
            Switch("traderSearch", "Start search at traders", "With a controller: an entry in the guild trader's list, and why a search found nothing.", "windows trader"),
            Act("Put the windows back", "All the game's windows return to their own places.", "Reset", function() HUD.OnWindowsCommand("reset") end, true, "windows reset"),
            "#Colour",
            Slide("tone", "Brightness of the bronze", "Lower is darker. 45% suits a screen with HDR, 100% one without.", "tone", 0.15, 1, 0.05, Percent) },
        { "Frames",
            "#All frames",
            Switch("frames", "Our frames", "Bars for you, your target, companion, pets and group. Off brings the game's own back.", { "frames on", "frames off" }),
            { kind = "button", name = "Move the frames", about = function() return HUD.IsPad() and "Pick up a frame, the minimap or the quest page, and move it with the stick." or "Drag the frames, the minimap and the quest page. Come back here to lock them." end, command = "frames",
                text = function() return HUD.IsPad() and "Move" or HUD.AreFramesUnlocked() and "Lock" or "Unlock" end, run = function()
                    if HUD.IsPad() then return HUD.PadMove() end
                    local was = HUD.AreFramesUnlocked()
                    HUD.OnFramesCommand("")
                    if was then return end
                    HideForNow()
                    zo_callLater(function() SCENE_MANAGER:SetInUIMode(true) end, 200) -- with the mouse free to drag
                end },
            Act("Put the frames back", "The frames, the minimap and the quest page return to their first places.", "Reset", function() HUD.OnFramesCommand("reset") end, true, "frames reset"),
            "#Your own bars",
            Slide("statsScale", "Size of your bars", "The target, companion and pet frames follow.", "stats", 0.6, 1.4, 0.05, Percent),
            Switch("flash", "Red pulse when attacked", "Your bars pulse red while an enemy attacks you.", "flash"),
            Switch("frameDragons", "Dragons on your bars", "A dragon at each end of your bars.", "frames dragons"),
            "#Your target",
            Switch("ownEffects", "Your own effects first", "What you put on the target comes first and larger, and flashes before it ends.", "mine") },
        { "Companion and group",
            "#Your companion",
            Switch("companionRapport", "Rapport", "How much your companion likes you, under its bar, with every change.", "companion rapport"),
            Switch("companionXp", "Experience", "A thin bar with the way to your companion's next level.", "companion experience"),
            Switch("companionXpQuiet", "Hide the game's experience messages", "No message each time your companion gains experience. A new level still shows.", "companion quiet"),
            "#Your group",
            Switch("groupFrame", "Our group frame", "Health, role and effects of each member. Off brings the game's own back.", "group"),
            Switch("groupLow", "Red pulse at low health", "The frame of a member below 35% health pulses red.", "group low"),
            Switch("groupColours", "A colour for each member", "The same colour in the group frame and on the minimap. Your companion has one too.", "map colours") },
        { "Skill bar",
            "#The bar",
            Switch("bar", "Our skill bar", "Framed skills in two rows, with countdowns. Off brings the game's own back.", "bar"),
            Slide("barScale", "Size of the skill bar", "The dragons and the experience bar follow.", "bar", 0.8, 2, 0.05, Percent),
            Switch("dragons", "Dragons on the skill bar", "A dragon at each end of the skill bar.", "dragons"),
            "#Signs on the skills",
            Switch("ultimateReady", "Glow of a ready ultimate", "A gold glow on your ultimate as soon as you can use it.", "ultimate"),
            Switch("potion", "Potion countdown", "Seconds until you can drink the next potion, on the quick slot.", "potion"),
            "#Beside the bar",
            Switch("buffTracker", "Major effects", "Large icons with name and time for the major buffs and debuffs on you.", "effects"),
            Switch("buffMinor", "Minor effects too", "Their names are grey. Off: they stay among the small icons above the bar.", "effects minor"),
            "#Experience",
            Switch("xp", "Experience bar", "A bar under the skills. Point at it to see what you have and what is missing.", "xp"),
            Switch("level", "Your level", "A round emblem at the left end of that bar. From level 50 on it shows your champion points.", "xp level"),
            "#With a controller",
            Switch("padLoot", "What you get", "Loot, gold and rewards for a moment near the skill bar, instead of the game's list.", "frames loot") },
        { "Fight numbers",
            "#Damage and healing",
            Switch("text", "Fight numbers", "What you deal, receive and heal, as numbers beside your character.", "text"),
            Slide("textSize", "Size of the fight numbers", "An example appears behind this window.", "text", 0.5, 2, 0.1, Percent),
            "#Experience",
            Switch("xpText", "Experience for each kill", "A number at the right every time you gain experience.", "xp numbers") } },
    { "MAPS",
        { "Minimap",
            "#The minimap",
            Switch("map", "Minimap", "A small map that is always there. Drag it where you want it.", "map"),
            { kind = "menu", key = "mapShape", name = "Shape of the minimap", about = "The button that appears when you point at the minimap does it too.", command = "shape", words = "round or square", list = { { "round", "Round" }, { "square", "Square" } } },
            Slide("mapSize", "Size of the minimap", "In pixels.", "map", 240, 700, 10, Pixels),
            Slide("mapZoom", "Zoom of the minimap", "Higher is closer. The mouse wheel over it works too.", "zoom", 0.3, 4, 0.1, Times),
            "#Beside it",
            Switch("mapPlace", "Name of the place", "The city, dungeon or area you are in stands above the minimap, with its zone.", "map place"),
            Switch("clock", "Clock", "Your real time, and whether it is day or night in Tamriel.", "clock"),
            Switch("mapCoords", "Coordinates", "Where you stand, as two numbers. Handy to tell a friend about a spot.", "map coordinates"),
            "#What it shows",
            Switch("mapFinds", "Skyshards and lorebooks nearby", "Those you still miss light up within 120 metres.", "map finds"),
            { kind = "check", key = "harvest", name = "Resource nodes from HarvestMap", get = function() return HUD.HarvestOnMinimap() end, set = function(value) HUD.HarvestOnMinimap(value) end,
                about = function() return Harvest and "The same as HarvestMap's own option for the minimap. The big map keeps its nodes." or "For the addon HarvestMap, which is not running." end },
            Switch("mapChests", "Chests stand out", "Among HarvestMap's nodes, chests and thieves troves are larger and framed.", "map chests") },
        { "Big map",
            "#The map",
            Switch("mapFrame", "Frame of the big map", "Dragons and swords around the map you open.", "map frame"),
            Switch("mapTitle", "Name of the map", "At the two swords: the name of the map you are looking at.", "map title"),
            "#Marks on it",
            Switch("bosses", "Bosses in dungeons", "Where the bosses of delves and public dungeons stand. The minimap shows them too.", "bosses"),
            Switch("placesOn", "Places and achievements", "The main switch for all marks on the next three pages.", "places"),
            Switch("placesDone", "Also what you have done", "Achievements, trophies and fishing spots you finished stay on the maps, greyed out.", "places done"),
            Switch("placesInfo", "What sets and stones give", "Point at a crafting station or mundus stone on the map to read its bonus.", "places details") },
        { "Marks: places",
            "#To discover",
            Place("undiscovered"), Place("dwemer"), Place("deadlands"),
            "#To use",
            Place("wells"), Place("druids"), Place("travel"),
            "#Werewolves and vampires",
            Place("bites"), Place("altars"), Place("wolves") },
        { "Marks: to collect",
            "#For skill points and the Mages Guild",
            Place("shards"), Place("skills"), Place("books"),
            "#For achievements",
            Place("trophies"), Place("fishing") },
        { "Marks: achievements",
            "#In many zones",
            Place("maiq"), Place("poor"), Place("drinks"), Place("cutpurse"),
            "#In one or two zones",
            Place("jumps"), Place("peace"), Place("earthly"), Place("breaking"), Place("brawl"), Place("patron"), Place("relics") },
        { "Compass",
            "#The compass",
            Switch("compass", "Our compass", "The gold compass at the top. Off brings the game's own look back.", "compass"),
            Slide("compassSize", "Size of the compass", "Symbols and names follow, and the frame of a boss or guard.", "compass", 0.5, 1.5, 0.05, Percent),
            "#What it shows",
            Switch("placesCompass", "Marks close to you", "The marks of places and achievements, unless they are for the big map only.", "places compass") } },
    { "QUESTS AND CHAT",
        { "Quests and events",
            "#The quest page",
            Switch("quests", "Our quest page", "Your quests as a journal page under the minimap. Off brings the game's own list back.", "quests"),
            Slide("questWidth", "Width of the quest page", "In pixels. It looks best as wide as the minimap.", "quests", 280, 600, 10, Pixels),
            "#What it shows",
            { kind = "menu", key = "questObjectives", name = "Quests with their next step", about = "How many quests also say what to do next.", command = "objectives", words = "1 to 5",
                list = { { 1, "1 quest" }, { 2, "2 quests" }, { 3, "3 quests" }, { 4, "4 quests" }, { 5, "5 quests" } } },
            Switch("events", "World bosses and dolmens", "Those active in your zone, and when a boss you saw fall should be back.", "events") },
        { "Chat window",
            "#The window",
            Switch("chat", "Bronze frame of the chat", "Our look for the chat. It never moves or resizes it.", "chat"),
            Switch("chatFade", "Chat fades when idle", "On: it fades away, as in the original game. Off: it always stays.", "chat fade"),
            "#Above it",
            Switch("info", "Plate above the chat", "Frames per second, latency, the small icons and the wheel that opens this window.", "info") },
        { "Chat messages",
            "#All of them",
            Switch("messages", "Our messages", "The main switch for every line on this page.", "say"),
            Switch("progressTab", "Own tab: Progression", "They go to a tab of their own. The other tabs are for people.", "say tab"),
            Switch("padLines", "Also in the gamepad chat", "The gamepad chat has no tabs. On: these lines show up there, between what people write.", "say pad"),
            "#Items and money",
            Switch("say:loot", "Items", "What you loot, craft, buy, sell or get by mail, trade and quest.", "say loot"),
            Switch("say:gold", "Gold", "Gold and other currencies gained and spent.", "say gold"),
            "#Your progress",
            Switch("say:quests", "Quests", "Quests accepted and finished, and each step done.", "say quests"),
            Switch("say:level", "Levels and discoveries", "Levels, skill ranks, achievements and new places.", "say level"),
            Switch("say:learned", "Things learned", "Books, recipes, styles, collectibles and finished research.", "say learned"),
            Switch("say:exp", "Experience", "One line for every gain, so the chat fills up fast.", "say exp"),
            "#Companion and group",
            Switch("say:companion", "Companion", "What your companion likes or dislikes, and its skill ranks.", "say companion"),
            Switch("say:group", "Group", "Who joins, leaves and leads.", "say group"),
            Switch("say:partyloot", "Loot of the group", "Purple and better items the others get.", "say partyloot") },
        { "Reminders",
            "#How you are told",
            Switch("icons", "Small icons above the chat", "They light up when something is ready. Point at one for the details.", "icons"),
            Switch("reminders", "Reminder signs", "One short sign on the screen, never twice for the same thing.", "reminders"),
            "#About what",
            Switch("watch:Riding", "Riding lesson", "The next lesson at a stable is ready."),
            Switch("watch:Research", "Crafting research", "You can study another trait."),
            Switch("watch:Writs", "Daily writs", "Which crafting writs are still to do today. Only as an icon."),
            Switch("watch:Bag", "Bag space", "The bag is nearly full."),
            Switch("watch:Food", "Food and drink", "Two minutes before the effect ends."),
            Switch("watch:Mail", "Mail", "Unread letters, guild store sales included."),
            Switch("warnings", "Gear and soul gems", "Worn armour, a weapon without charge, or few soul gems.", "warnings"),
            "#Your companion",
            Switch("companionDislikes", "Before it dislikes something", "A line above the crosshair, only while you aim at what would cost rapport.", "companion dislikes"),
            Switch("companionCall", "Call your companion back", "Once, when a merchant or banker you called was not used for 5 minutes.", "companion call") } },
    { "CRAFTING",
        { "Crafting stations",
            "#Our own windows",
            Craft("enchanting", "Enchanting"),
            Craft("cooking", "Cooking"),
            Craft("alchemy", "Alchemy"),
            Craft("blacksmithing", "Blacksmithing"),
            Craft("clothing", "Clothing"),
            Craft("woodworking", "Woodworking"),
            Craft("jewelry", "Jewelry"),
            { kind = "note", name = "How they work", about = "They open at the station instead of the game's window. A button in them brings that one back." },
            "#Materials",
            Act("Crafting materials", "What is in your bag, bank and craft bag, by craft, with a search.", "Open", Leave("materials", "BlackmoonHeraldMaterials"), nil, "materials"),
            Act("Potion planner", "Every potion and poison your herbs allow, and which mixes teach you effects. Opens anywhere.", "Open", Leave("potions", "BlackmoonHeraldCraftPotions"), nil, "potions") },
        { "Writs and today",
            "#The writ helper",
            Switch("writs", "Writ helper", "At a station, one button makes exactly what your writs ask for.", "writs"),
            { kind = "note", name = "What it is doing", about = function() return HUD.WritState() end },
            "#What it does for you",
            Switch("writQuests", "Take and hand in writs", "At the writ boards and delivery crates, without clicking through the talk.", "writs quests"),
            Switch("writBank", "Finished goods from the bank", "Opening the bank takes out what a writ asks for.", "writs bank"),
            Switch("writBoxes", "Open the reward boxes", "Only the boxes a writ just gave you, never in a fight.", "writs boxes"),
            "#What is left today",
            Switch("todayOn", "What is left today", "A small list at the top left. It goes when all is done, and hides in fights, dungeons and PvP.", "today"),
            "#What that list shows",
            Switch("today:login", "Login reward", "Today's reward is not claimed yet."),
            Switch("today:writs", "Crafting writs", "Those to fetch and those to hand in."),
            Switch("today:quests", "Daily quests", "Those in your journal, and those you did yesterday and not yet today."),
            Switch("today:challenges", "Daily challenges", "The game's own daily challenges that still give a reward."),
            Switch("today:dungeon", "Random dungeon", "The daily bonus for a random dungeon is still open. From level 10.") } },
    { "YOUR CHARACTER AND HELP",
        { "Progress and gear",
            "#Your progress",
            Act("Zone progress", "Delves, public dungeons, bosses, skyshards and lorebooks, zone by zone.", "Open", Leave("progress", "BlackmoonHeraldProgress"), nil, "progress"),
            Act("Champion points", "Explains the builds and spends your points. You confirm in that window.", "Open", Leave("champion", "BlackmoonHeraldChampion"), nil, "champion"),
            "#Your weapons and armour",
            Switch("recharge", "Recharge weapons", "Below 10% charge, on both bars, with a soul gem. A crown soul gem only after your yes.", "recharge"),
            Switch("repair", "Repair armour", "Below 10%, with a repair kit from your bag. Without one, a merchant's repair is offered.", "repair"),
            Switch("poison", "Poison warning", "One sign when five or fewer are left on a weapon bar.", "poison"),
            Switch("poisonRefill", "Refill poison", "When a bar runs out, poison from your bag goes on it, the same kind first.", "poison refill"),
            "#Companion gear you find",
            Switch("companionItems", "Companion items", "A sign instead of the game's message: small for white and green, clear for blue, large for purple.", "companion items"),
            Switch("companionGear", "Better companion gear", "Says whether a find has a higher quality than what your companion wears.", "companion gear") },
        { "Bag and collection",
            "#Trash",
            Switch("junk", "Mark trash as junk", "What the game itself calls trash goes to the junk tab. Take a thing out of it and it stays out.", "junk"),
            Switch("junkSell", "Sell it at merchants", "Only that trash, each time you visit one. Never gear, materials, or what you lock.", "junk sell"),
            "#Your set collection",
            Switch("setSign", "Sign for a missing set piece", "A small sign when you find a piece that is not in your set collection yet.", "sets"),
            Switch("setMark", "Mark in the list of loot", "The same pieces are marked in the Progression tab, and in the loot list with a controller.", "sets mark") },
        { "Skill advice",
            "#Our skill advisor",
            Switch("advisor", "Skill advisor", "Beside your skills window (K): what to learn next and why, bars, combo, gear and professions.", "advisor"),
            Act("Open it now", "With a controller it also has its own button in your skills menu.", "Open", function() HideForNow() zo_callLater(function() if HUD.ShowAdvisor then HUD.ShowAdvisor() end end, 200) end, nil, "advisor open"),
            "#Morphs",
            Switch("morphHelp", "Advice for morphs", "Beside the game's choice: what each one does, when it is better, and which fits your build.", "morphs"),
            { kind = "menu", key = "morphBuild", name = "Build of this character", default = "auto", about = "For the morph advice and the champion points. Automatic looks at your attributes.",
                get = function() return HUD.GetMorphBuild and HUD.GetMorphBuild() or "auto" end, set = function(value) if HUD.SetMorphBuild then HUD.SetMorphBuild(value) end end,
                list = { { "auto", "Automatic" }, { "stamina", "Stamina" }, { "magicka", "Magicka" }, { "health", "Health (tank)" } } } },
        { "Keybindings",
            "#Copy your keys to another character",
            { kind = "button", name = "Save the keybindings", about = function() return HUD.sv.keysFrom and string.format("Saved now: those of %s. Saving again replaces them.", HUD.sv.keysFrom) or "Keeps the keys of this character, for your other characters." end,
                text = "Save", command = "keys save", ask = function() return HUD.sv.keysFrom ~= nil end, run = function() HUD.Run("keys save") end },
            Act("Use the saved keybindings", "Replaces the keys of this character with the saved ones.", "Load", function() HUD.Run("keys load") end, true, "keys load"),
            Act("Take that back", "Returns to the keys this character had before.", "Undo", function() HUD.Run("keys undo") end, true, "keys undo"),
            "#With a controller",
            Switch("padClose", "Say how to close everything", "With a controller: a line below the keys names the button that closes all windows at once.", "windows exit"),
            "#Keys for this addon",
            { kind = "note", name = "Where to set them", about = "In the game's menu: Controls, Keybindings, Blackmoon Herald." } },
        { "Help",
            "#Find your way",
            { kind = "note", name = "Ways to open this window", about = "The wheel above the chat, /herald in the chat, a key of your choice, or Settings, Addons in the game's menu." },
            Act("Typed commands", "Most options also work as a command in the chat. Handy for macros and quick changes.", "Show list", Leave("commands", "BlackmoonHeraldHelp"), nil, "commands"),
            "#Tell us",
            Act("Bugs and suggestions", "Tell Soral what is wrong or missing. You see the whole report before it goes out.", "Write", Leave("report", "BlackmoonHeraldReport"), nil, "report"),
            Act("Our website, operationblackmoon.com", "The guide and the change list. The game asks before it opens your browser.", "Visit", function() RequestOpenUnsafeURL(HUD.WEBSITE) end),
            "#Copyright",
            { kind = "note", name = "Copyright 2026 Soral, all rights reserved", about = "Free for your own use. Don't share it or reuse its code or art without permission. See LICENSE.txt." },
            "#Credits",
            { kind = "note", name = "Destinations by SnowmanDK, MasterLenman and Sharlikran", about = "The map marks are based on its data. Used with permission." },
            { kind = "note", name = "LoreBooks by Kyoma, Ayantir, Garkin and Sharlikran", about = "The lorebook positions are its data. Used with permission." },
            { kind = "note", name = "SkyShards by AssemblerManiac, Ayantir, Garkin and Sharlikran", about = "The idea of marking skyshards on the map. The positions come from the game itself." },
            { kind = "note", name = "PotionMaker by facit, Khrill and votan", about = "The idea of the filters and of learning mixes, and the item numbers of the herbs." },
            { kind = "note", name = "Alcast HQ, Hack the Minotaur, UESP and ESO-Hub", about = "Guides and data for the advice on skills, morphs, champion points and companions. The words are ours." } } },
}

local CATEGORIES, NAMES, BY_KEY = {}, {}, {}
for _, group in ipairs(GROUPS) do
    NAMES[#NAMES + 1] = { group[1] }
    for i = 2, #group do
        CATEGORIES[#CATEGORIES + 1] = group[i]
        NAMES[#NAMES + 1] = group[i][1]
        for k = 2, #group[i] do
            local item = group[i][k]
            if type(item) == "table" and item.key then BY_KEY[item.key] = item end
        end
    end
end

-- Options that do nothing while another one is off. Their row says so.
local NEEDS = { padLoot = "frames", buffTracker = "frames", buffMinor = "buffTracker", groupFrame = "frames", groupLow = "groupFrame", junkSell = "junk", setSign = "reminders", windowInside = "windowFrames", windowClose = "windowFrames", ratio = "enabled", statsScale = "frames", flash = "frames", frameDragons = "frames", ownEffects = "frames",
    barScale = "bar", dragons = "bar", ultimateReady = "bar", potion = "bar", xp = "bar", level = "xp", textSize = "text", xpText = "text",
    mapShape = "map", mapSize = "map", mapZoom = "map", clock = "map", mapCoords = "map", mapPlace = "map", mapTitle = "mapFrame", mapFinds = "map", harvest = "map", mapChests = "map",
    placesDone = "placesOn", placesInfo = "placesOn", placesCompass = "placesOn", compassSize = "compass",
    questWidth = "quests", questObjectives = "quests", events = "quests", icons = "info", companionRapport = "frames", companionXp = "frames", companionXpQuiet = "companionXp", companionItems = "reminders", companionGear = "reminders", companionCall = "reminders", morphBuild = "morphHelp", progressTab = "messages", padLines = "progressTab", writQuests = "writs", writBank = "writs", writBoxes = "writs" }

-- Reading and changing ----------------------------------------------------------------------

local function Read(item)
    if item.get then return item.get() end
    local group, key = item.key:match("^(%a+):(%a+)$")
    if group == "say" then return HUD.sv.messageKinds[key] ~= false end
    if group == "watch" or group == "today" then return HUD.sv[group][key] ~= false end
    if group == "craft" then return HUD.CraftWanted(key) end
    if group == "place" then return HUD.PlaceShown(key) end
    return HUD.sv[item.key]
end

-- The option this one waits for, when that one is off.
local function Missing(item)
    if not item.key then return end
    local group = item.key:match("^(%a+):")
    local other = BY_KEY[group == "say" and "messages" or group == "today" and "todayOn" or group == "place" and "placesOn" or NEEDS[item.key] or ""]
    if other and not Read(other) then return other end
end

local function Default(item)
    if item.default then return item.default end
    local group, key = item.key:match("^(%a+):(%a+)$")
    if group == "say" then return HUD.DEFAULTS.messageKinds[key] ~= false end
    if group == "watch" or group == "craft" or group == "today" then return true end
    if group == "place" then return HUD.PlaceFirst(key) end
    return HUD.FirstValue(item.key)
end

local function Same(a, b)
    if type(a) == "number" and type(b) == "number" then return zo_abs(a - b) < 0.001 end
    return a == b
end

-- What an option says about its value, and its first value when that is another one.
local function Shown(item, value)
    if item.kind == "check" then return value and "on" or "off" end
    if item.kind == "slider" then return item.show(value) end
    for _, choice in ipairs(item.list) do if choice[1] == value then return choice[2] end end
    return tostring(value)
end

local function NameOf(item)
    if not item.key or item.key == "harvest" then return item.name end
    local first = Default(item)
    if Same(Read(item), first) then return item.name end
    return string.format("%s  |cA88A5A(default: %s)|r", item.name, Shown(item, first))
end

local atLogin, waiting = {}, {} -- options that need a reload, with the value the interface has now

local function CountWaiting()
    local n = 0
    for _ in pairs(waiting) do n = n + 1 end
    return n
end

local function ShowState()
    local n = CountWaiting()
    page.state:SetText(n == 0 and "Changes work at once." or string.format("%s with a short reload, when you close this window.", n == 1 and "One change appears" or n .. " changes appear"))
    local c = n == 0 and QUIET or { 1, 0.78, 0.36 }
    page.state:SetColor(c[1], c[2], c[3], 1)
    page.reload:SetHidden(n == 0)
end

local function Change(item, value)
    local before = Read(item)
    if Same(before, value) then return end
    if item.set then
        Guard(item.set)(value)
        return
    end
    HUD.inSettings, HUD.reloadAsked = true, false
    local ok, message = pcall(function()
        local group, key = item.key:match("^(%a+):(%a+)$")
        if group == "watch" then
            HUD.sv.watch[key] = value
        elseif group == "today" then
            HUD.sv.today[key] = value
            HUD.RefreshToday()
        elseif group == "place" then
            HUD.SetPlace(key, value)
        elseif item.kind == "check" then
            HUD.Run(type(item.command) == "table" and item.command[value and 1 or 2] or item.command)
        else
            HUD.Run(string.format("%s %s", item.command, value))
        end
    end)
    HUD.inSettings = false
    if not ok then HUD.sv.settingsError = tostring(message) end
    if HUD.reloadAsked then
        if atLogin[item.key] == nil then atLogin[item.key] = before end
        waiting[item.key] = not Same(atLogin[item.key], Read(item)) or nil
    end
    if HUD.sv.info then HUD.UpdateInfo() end
end

function ReloadIfWaiting()
    if CountWaiting() == 0 then return end
    if IsUnitInCombat("player") then
        d("Blackmoon Herald: your changes appear after the next loading screen of the interface. Type /reloadui after the fight.")
        return
    end
    zo_callLater(function() ReloadUI() end, 200)
end

-- The rows ----------------------------------------------------------------------------------

local ROW, SECTION = 47, 30
local function Text(value) if type(value) == "function" then return value() end return value end

local function AddCheck(row, id, item)
    local box = WM:CreateControl(page:GetName() .. id .. "Box", row, CT_CONTROL)
    box:SetDimensions(26, 26)
    box:SetAnchor(RIGHT, row, RIGHT, -14, 0)
    box:SetMouseEnabled(false)
    Flat(page, box, id .. "Edge", 26, 26, { 0.62, 0.45, 0.22, 1 }, 5):SetAnchor(CENTER, box, CENTER, 0, 0)
    Flat(page, box, id .. "Hole", 22, 22, { 0.03, 0.026, 0.02, 1 }, 6):SetAnchor(CENTER, box, CENTER, 0, 0)
    local fill = Flat(page, box, id .. "Fill", 14, 14, { 0.95, 0.72, 0.3, 1 }, 7)
    fill:SetAnchor(CENTER, box, CENTER, 0, 0)
    local word = HUD.Page.Text(row, id .. "Word", BODY, RIGHT_W - 110, 12, 60, 22, TEXT_ALIGN_RIGHT, 1, 1, 1)
    row:SetHandler("OnMouseUp", function(_, mouse, inside)
        if not inside or mouse ~= MOUSE_BUTTON_INDEX_LEFT then return end
        Change(item, not Read(item))
        PlaySound(SOUNDS.DEFAULT_CLICK)
        page.Refresh()
    end)
    row.Show = function()
        local on = Read(item) and true or false
        fill:SetHidden(not on)
        word:SetText(on and "On" or "Off")
        local c = on and ON or OFF
        word:SetColor(c[1], c[2], c[3], 1)
    end
end

local dragging
local TRACK = 230
local function AddSlider(row, id, item)
    local track = WM:CreateControl(page:GetName() .. id .. "Track", row, CT_CONTROL)
    track:SetDimensions(TRACK, 30)
    track:SetAnchor(RIGHT, row, RIGHT, -122, 0)
    track:SetMouseEnabled(true)
    Flat(page, track, id .. "Rail", TRACK, 8, { 0.5, 0.37, 0.19, 1 }, 5):SetAnchor(LEFT, track, LEFT, 0, 0)
    Flat(page, track, id .. "Groove", TRACK - 2, 6, { 0.03, 0.026, 0.02, 1 }, 6):SetAnchor(LEFT, track, LEFT, 1, 0)
    local fill = Flat(page, track, id .. "Fill", 1, 6, { 0.8, 0.56, 0.22, 1 }, 7)
    fill:SetAnchor(LEFT, track, LEFT, 1, 0)
    local knob = Flat(page, track, id .. "Knob", 12, 22, { 0.97, 0.8, 0.45, 1 }, 8)
    local number = HUD.Page.Text(row, id .. "Number", BODY, RIGHT_W - 74, 12, 62, 22, TEXT_ALIGN_RIGHT, 0.96, 0.88, 0.7)
    local shown
    local function Draw(value)
        shown = value
        local share = zo_clamp((value - item.low) / (item.high - item.low), 0, 1)
        fill:SetWidth(zo_max(share * (TRACK - 2), 1))
        knob:ClearAnchors()
        knob:SetAnchor(CENTER, track, LEFT, share * TRACK, 0)
        number:SetText(item.show(value))
    end
    local function Snap(value) return zo_clamp(item.low + zo_round((value - item.low) / item.step) * item.step, item.low, item.high) end
    local function FromMouse()
        local x, left, right = GetUIMousePosition(), track:GetLeft(), track:GetRight()
        if right > left then Draw(Snap(item.low + (x - left) / (right - left) * (item.high - item.low))) end
    end
    local function Finish(value)
        Change(item, zo_round(value * 1000) / 1000)
        page.Refresh()
    end
    track:SetHandler("OnMouseDown", function(_, mouse)
        if mouse ~= MOUSE_BUTTON_INDEX_LEFT then return end
        dragging = FromMouse
        FromMouse()
    end)
    track:SetHandler("OnMouseUp", function()
        if not dragging then return end
        dragging = nil
        Finish(shown)
    end)
    for i, sign in ipairs({ "-", "+" }) do
        local b = HUD.Page.Text(row, id .. "Step" .. i, "$(BOLD_FONT)|24|soft-shadow-thin", 0, 0, 26, 30, TEXT_ALIGN_CENTER, 0.93, 0.74, 0.36)
        b:ClearAnchors()
        b:SetAnchor(i == 1 and RIGHT or LEFT, track, i == 1 and LEFT or RIGHT, i == 1 and -8 or 8, 0)
        b:SetText(sign)
        b:SetMouseEnabled(true)
        b:SetHandler("OnMouseEnter", function() b:SetColor(1, 1, 1, 1) end)
        b:SetHandler("OnMouseExit", function() b:SetColor(0.93, 0.74, 0.36, 1) end)
        b.padSkip = true
        b:SetHandler("OnMouseUp", function(_, _, inside)
            if inside then Finish(Snap(Snap(Read(item)) + (i == 1 and -1 or 1) * item.step)) end
        end)
    end
    track.padSkip = true
    row.padStep = function(way) Finish(Snap(Snap(Read(item)) + way * item.step)) end
    row.Show = function() Draw(Read(item)) end
end

local function AddMenu(row, id, item)
    local b
    local wanted, asked = nil, 0 -- item.ask: the choice waits for a click on the button
    b = Button(page, row, id .. "Menu", "", 170, function()
        if wanted then
            local value = wanted
            wanted, row.asking = nil, nil
            Change(item, value)
            page.Refresh()
            return
        end
        local list = {}
        for _, choice in ipairs(item.list) do
            list[#list + 1] = { choice[3] and string.format("%s  (%s)", choice[2], choice[3]) or choice[2], function()
                if item.ask and choice[1] ~= Read(item) then
                    wanted, asked = choice[1], GetGameTimeSeconds()
                    b.label:SetText(HUD.Words("Click to change"))
                    row.about:SetText(string.format("Change to %s? The interface loads again.", choice[2]))
                    row.asking = true
                    zo_callLater(function()
                        if wanted and GetGameTimeSeconds() - asked >= 7.9 then
                            wanted = nil
                            page.Refresh()
                        end
                    end, 8100)
                    return
                end
                Change(item, choice[1])
                page.Refresh()
            end, choice[1] == Read(item) }
        end
        HUD.ShowMenu(b, list, NameOf(item))
    end)
    b:SetAnchor(RIGHT, row, RIGHT, -10, 0)
    row.Show = function()
        if wanted then return end
        row.asking = nil
        for _, choice in ipairs(item.list) do if choice[1] == Read(item) then b.label:SetText(choice[2] .. "  ...") end end
    end
end

-- Buttons that overwrite something want a second click within four seconds.
local function AddButton(row, id, item)
    local asked = 0
    local b
    b = Button(page, row, id .. "Button", "", 150, function()
        if Text(item.ask) and GetGameTimeSeconds() - asked > 4 then
            asked = GetGameTimeSeconds()
            b.label:SetText(HUD.Words("Click again"))
            zo_callLater(function() if GetGameTimeSeconds() - asked >= 3.9 then row.Show() end end, 4100)
            return
        end
        asked = 0
        Guard(item.run)()
        page.Refresh()
    end)
    b:SetAnchor(RIGHT, row, RIGHT, -10, 0)
    row.Show = function()
        b.label:SetText(Text(item.text))
    end
end

local MAKE = { check = AddCheck, slider = AddSlider, menu = AddMenu, button = AddButton }

local function BuildCategory(number)
    local category = CATEGORIES[number]
    local box = WM:CreateControl(page:GetName() .. "Category" .. number, page, CT_CONTROL)
    box:SetDimensions(RIGHT_W, 10)
    box:SetAnchor(TOPLEFT, page, TOPLEFT, RIGHT_X, FIRST)
    box.rows = {}
    HUD.Page.Own(page)
    HUD.Page.Text(box, "Category" .. number .. "Name", BIG, 8, 0, 400, 32, TEXT_ALIGN_LEFT, 0.96, 0.84, 0.56):SetText(category[1])
    local y = 36
    local function AddSection(id, name)
        HUD.Page.Text(box, id .. "Section", "$(ANTIQUE_FONT)|19|soft-shadow-thin", 8, y + 4, RIGHT_W - 20, 24, TEXT_ALIGN_LEFT, 0.93, 0.74, 0.36):SetText(name)
        Flat(page, box, id .. "SectionLine", RIGHT_W - 16, 1, { 0.45, 0.33, 0.17, 0.8 }, 3):SetAnchor(TOPLEFT, box, TOPLEFT, 8, y + SECTION - 1)
        y = y + SECTION
    end
    local function AddRow(id, item)
        local row = WM:CreateControl(page:GetName() .. id, box, CT_CONTROL)
        row:SetDimensions(RIGHT_W, ROW - 2)
        row:SetAnchor(TOPLEFT, box, TOPLEFT, 0, y)
        y = y + ROW
        row:SetMouseEnabled(true)
        local glow = Flat(page, row, id .. "Glow", RIGHT_W, ROW - 2, { 0.85, 0.65, 0.35, 0.13 }, 3)
        glow:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
        glow:SetHidden(true)
        row:SetHandler("OnMouseEnter", function() glow:SetHidden(false) end)
        row:SetHandler("OnMouseExit", function() glow:SetHidden(true) end)
        local wide = item.kind == "note" and RIGHT_W - 20 or item.kind == "slider" and RIGHT_W - 410 or RIGHT_W - 190
        local name = HUD.Page.Text(row, id .. "Name", BODY, 10, 1, wide, 23, TEXT_ALIGN_LEFT, 0.93, 0.84, 0.62)
        row.about = HUD.Page.Text(row, id .. "About", SMALL, 10, 23, wide, 20, TEXT_ALIGN_LEFT, QUIET[1], QUIET[2], QUIET[3])
        if MAKE[item.kind] then MAKE[item.kind](row, id, item) end
        row.item = item
        row.Refresh = function()
            if row.Show then row.Show() end
            name:SetText(NameOf(item))
            local missing = Missing(item)
            row:SetAlpha(missing and 0.6 or 1)
            if not row.asking then row.about:SetText(missing and string.format("Works only while \"%s\" is on.", missing.name) or Text(item.about)) end
        end
        box.rows[#box.rows + 1] = row
    end
    for i = 2, #category do
        local item, id = category[i], string.format("C%dR%d", number, i)
        if type(item) == "string" then AddSection(id, item:sub(2)) else AddRow(id, item) end
    end
    box:SetHeight(y)
    return box
end

local function ShowCategory(number)
    for i, box in pairs(page.boxes) do box:SetHidden(i ~= number) end
    page.boxes[number] = page.boxes[number] or BuildCategory(number)
    page.boxes[number]:SetHidden(false)
    local any = false
    for _, row in ipairs(page.boxes[number].rows) do any = any or row.item.key ~= nil and not row.item.set end
    page.reset:SetHidden(not any)
    page.Refresh()
end

local function ResetCategory()
    for _, row in ipairs(page.boxes[page.chosen].rows) do if row.item.key and not row.item.set then Change(row.item, Default(row.item)) end end
    page.Refresh()
end

local HEIGHT = 916
local function Create()
    page = Window("BlackmoonHeraldSettings", "Blackmoon Herald settings", "Click an option to change it. One that you changed also shows its default.", HEIGHT)
    page.boxes = {}
    function page.Refresh()
        local box = page.boxes[page.chosen]
        for _, row in ipairs(box and box.rows or {}) do row.Refresh() end
        ShowState()
    end
    page.Refresh = Guard(page.Refresh)
    page.state = HUD.Page.Text(page, "State", BODY, RIGHT_X + 8, HEIGHT - 92, RIGHT_W, 24, TEXT_ALIGN_LEFT, 1, 1, 1)
    local asked = 0
    page.reset = Button(page, page, "ResetPart", "Reset this category", 220, function(b)
        if GetGameTimeSeconds() - asked > 4 then
            asked = GetGameTimeSeconds()
            b.label:SetText(HUD.Words("Click again to reset"))
            zo_callLater(function() if GetGameTimeSeconds() - asked >= 3.9 then b.label:SetText("Reset this category") end end, 4100)
            return
        end
        asked = 0
        b.label:SetText("Reset this category")
        Guard(ResetCategory)()
    end)
    page.reset:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, RIGHT_X + 8, -24)
    HUD.Page.Text(page, "MadeBy", SMALL, MARGIN - 6, HEIGHT - 48, LEFT_ROOM - 60, 22, TEXT_ALIGN_LEFT, 0.93, 0.74, 0.36):SetText("by Soral, version " .. HUD.VERSION)
    page.reload = Button(page, page, "Reload", "Apply now", 180, function() HUD.HideWindow(page) end)
    page.reload:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, -MARGIN - 170, -24)
    Button(page, page, "Close", "Close", 150, function() HUD.HideWindow(page) end):SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, -MARGIN - 8, -24)
    page:SetHandler("OnUpdate", function() if dragging then dragging() end end)
    page:SetHandler("OnHide", function()
        dragging = nil
        if not page.leaving then ReloadIfWaiting() end
    end)
    if LUIE then
        local help = CATEGORIES[#CATEGORIES]
        help[#help + 1] = "#Lui Extended"
        help[#help + 1] = Act("Go back to Lui Extended", "Its frames and bars return, and ours rest. /herald lui off brings ours back.", "Go back", function() HUD.Run("lui back") end, true, "lui back")
    end
    AddChoices(page, NAMES, Guard(ShowCategory), 27)
end

-- The typed commands --------------------------------------------------------------------------
-- The same categories and names as in the settings. A click writes the command in the chat.

local list
local function CommandOf(item)
    local command = item.command
    if type(command) == "table" then return "/herald " .. command[Read(item) and 2 or 1] end
    if item.kind == "slider" then return string.format("/herald %s %s", command, zo_round(Read(item) * 100) / 100) end
    if item.kind == "menu" then return string.format("/herald %s %s", command, item.words:match("^%w+")) end
    return "/herald " .. command
end

local function ShowCommands(number)
    for i, box in pairs(list.boxes) do box:SetHidden(i ~= number) end
    local box = list.boxes[number]
    if not box then
        local category = CATEGORIES[number]
        box = WM:CreateControl(list:GetName() .. "Category" .. number, list, CT_CONTROL)
        box:SetDimensions(RIGHT_W, 600)
        box:SetAnchor(TOPLEFT, list, TOPLEFT, RIGHT_X, FIRST)
        box.rows, list.boxes[number] = {}, box
        HUD.Page.Own(list)
        HUD.Page.Text(box, "Category" .. number .. "Name", BIG, 8, 0, 400, 32, TEXT_ALIGN_LEFT, 0.96, 0.84, 0.56):SetText(category[1])
        for i = 2, #category do
            local item, id = category[i], string.format("C%dR%d", number, i)
            if type(item) == "table" and item.command then
                local row = WM:CreateControl(list:GetName() .. id, box, CT_CONTROL)
                row:SetDimensions(RIGHT_W, ROW - 2)
                row:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 40 + #box.rows * ROW)
                row:SetMouseEnabled(true)
                local glow = Flat(list, row, id .. "Glow", RIGHT_W, ROW - 2, { 0.85, 0.65, 0.35, 0.13 }, 3)
                glow:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 0)
                glow:SetHidden(true)
                row:SetHandler("OnMouseEnter", function() glow:SetHidden(false) end)
                row:SetHandler("OnMouseExit", function() glow:SetHidden(true) end)
                local name = HUD.Page.Text(row, id .. "Name", BODY, 10, 1, RIGHT_W - 200, 23, TEXT_ALIGN_LEFT, 0.93, 0.84, 0.62)
                local about = HUD.Page.Text(row, id .. "About", SMALL, 10, 23, RIGHT_W - 200, 20, TEXT_ALIGN_LEFT, QUIET[1], QUIET[2], QUIET[3])
                local now = HUD.Page.Text(row, id .. "Now", BODY, RIGHT_W - 184, 12, 170, 22, TEXT_ALIGN_RIGHT, WHITE_ON[1], WHITE_ON[2], WHITE_ON[3])
                row:SetHandler("OnMouseUp", function(_, mouse, inside)
                    if not inside or mouse ~= MOUSE_BUTTON_INDEX_LEFT then return end
                    if HUD.IsPad() then -- the chat opens only once this window is gone
                        HUD.HideWindow(list)
                        zo_callLater(function() StartChatInput(CommandOf(item)) end, 900)
                        return
                    end
                    StartChatInput(CommandOf(item)) -- first, so the game stays in mouse mode
                    HUD.HideWindow(list)
                end)
                row.Show = function()
                    name:SetText(CommandOf(item))
                    local more = item.kind == "slider" and string.format(" A number from %s to %s.", item.low, item.high) or item.words and string.format(" Say %s.", item.words) or item.kind == "check" and " Switches it on or off." or ""
                    about:SetText(item.name .. "." .. more)
                    now:SetText(item.key and Shown(item, Read(item)) or "")
                end
                box.rows[#box.rows + 1] = row
            end
        end
        if #box.rows == 0 then HUD.Page.Text(box, "Category" .. number .. "None", BODY, 10, 44, RIGHT_W - 20, 24, TEXT_ALIGN_LEFT, QUIET[1], QUIET[2], QUIET[3]):SetText("No commands here. These options are in the settings window.") end
    end
    box:SetHidden(false)
    for _, row in ipairs(box.rows) do row.Show() end
end

function HUD.ToggleHelp()
    Guard(function()
        if not list then
            list = Window("BlackmoonHeraldHelp", "Blackmoon Herald commands", "Click a command to write it in the chat, then press Enter. Some of them reload the interface for a moment.", HEIGHT)
            list.boxes = {}
            HUD.Page.Text(list, "MadeBy", SMALL, MARGIN - 6, HEIGHT - 48, LEFT_ROOM - 60, 22, TEXT_ALIGN_LEFT, 0.93, 0.74, 0.36):SetText("by Soral, version " .. HUD.VERSION)
            Button(list, list, "Close", "Close", 150, function() HUD.HideWindow(list) end):SetAnchor(BOTTOMRIGHT, list, BOTTOMRIGHT, -MARGIN - 8, -24)
            Button(list, list, "Report", "Bugs and suggestions", 250, function()
                HUD.HideWindow(list)
                HUD.ToggleReport(100)
            end):SetAnchor(BOTTOMRIGHT, list, BOTTOMRIGHT, -MARGIN - 170, -24)
            AddChoices(list, NAMES, Guard(ShowCommands), 27)
        end
        -- Sending a command closes the chat entry, and the game then hides all windows. Open after that.
        Toggle(list, 300, function() list.Choose(list.chosen or page and page.chosen or 1) end)
    end)()
end

function HUD.ToggleSettings(delay)
    local ok, message = pcall(function()
        if not page then Create() end
        Toggle(page, delay, function() page.Choose(page.chosen or 1) end)
    end)
    if not ok then
        HUD.sv.settingsError = tostring(message)
        d("Blackmoon Herald: the settings window could not open. The typed commands still work: /herald commands")
    end
end

-- Crafting materials ------------------------------------------------------------------------

local CRAFTS = {
    { "Everything" },
    { "Blacksmithing", ITEMTYPE_BLACKSMITHING_RAW_MATERIAL, ITEMTYPE_BLACKSMITHING_MATERIAL, ITEMTYPE_BLACKSMITHING_BOOSTER },
    { "Clothing", ITEMTYPE_CLOTHIER_RAW_MATERIAL, ITEMTYPE_CLOTHIER_MATERIAL, ITEMTYPE_CLOTHIER_BOOSTER },
    { "Woodworking", ITEMTYPE_WOODWORKING_RAW_MATERIAL, ITEMTYPE_WOODWORKING_MATERIAL, ITEMTYPE_WOODWORKING_BOOSTER },
    { "Jewelry", ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL, ITEMTYPE_JEWELRYCRAFTING_MATERIAL, ITEMTYPE_JEWELRYCRAFTING_RAW_BOOSTER, ITEMTYPE_JEWELRYCRAFTING_BOOSTER },
    { "Trait stones", ITEMTYPE_ARMOR_TRAIT, ITEMTYPE_WEAPON_TRAIT, ITEMTYPE_JEWELRY_RAW_TRAIT, ITEMTYPE_JEWELRY_TRAIT },
    { "Style materials", ITEMTYPE_RAW_MATERIAL, ITEMTYPE_STYLE_MATERIAL },
    { "Alchemy", ITEMTYPE_REAGENT, ITEMTYPE_POTION_BASE, ITEMTYPE_POISON_BASE },
    { "Enchanting", ITEMTYPE_ENCHANTING_RUNE_POTENCY, ITEMTYPE_ENCHANTING_RUNE_ESSENCE, ITEMTYPE_ENCHANTING_RUNE_ASPECT },
    { "Provisioning", ITEMTYPE_INGREDIENT, ITEMTYPE_FLAVORING, ITEMTYPE_SPICE, ITEMTYPE_ADDITIVE },
    { "Furnishing", ITEMTYPE_FURNISHING_MATERIAL },
}
local LINES, LINE = 22, 28
local COLUMNS = { { "bag", "Bag", 430 }, { "bank", "Bank", 530 }, { "craft", "Craft bag", 640 }, { "total", "Total", 750 } }
local stock, craftOf, items, matching, offset = nil, nil, {}, {}, 0

local function CountMaterials()
    if not craftOf then
        craftOf = {}
        for i, craft in ipairs(CRAFTS) do for k = 2, #craft do craftOf[craft[k]] = i end end
    end
    local found = {}
    local function Add(bag, slot, place)
        local craft = craftOf[GetItemType(bag, slot)]
        if not craft then return end
        local id = GetItemId(bag, slot)
        local item = found[id]
        if not item then
            local r, g, b = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, GetItemDisplayQuality(bag, slot))
            item = { name = zo_strformat("<<C:1>>", GetItemName(bag, slot)), icon = (GetItemInfo(bag, slot)), craft = craft, colour = { r, g, b }, bag = 0, bank = 0, craftBag = 0, total = 0 }
            found[id] = item
        end
        local count = GetSlotStackSize(bag, slot)
        if place == "craft" then item.craftBag = item.craftBag + count else item[place] = item[place] + count end
        item.total = item.total + count
    end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do Add(BAG_BACKPACK, slot, "bag") end
    for _, bag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do for slot = 0, GetBagSize(bag) - 1 do Add(bag, slot, "bank") end end
    local slot = GetNextVirtualBagSlotId(nil)
    while slot do
        Add(BAG_VIRTUAL, slot, "craft")
        slot = GetNextVirtualBagSlotId(slot)
    end
    items = {}
    for _, item in pairs(found) do items[#items + 1] = item end
    table.sort(items, function(a, b) return a.name < b.name end)
end

local function DrawLines()
    offset = zo_clamp(offset, 0, zo_max(#matching - LINES, 0))
    for i, line in ipairs(stock.lines) do
        local item = matching[offset + i]
        line:SetHidden(not item)
        if item then
            line.icon:SetTexture(item.icon)
            line.name:SetText(item.name)
            line.name:SetColor(item.colour[1], item.colour[2], item.colour[3], 1)
            for _, column in ipairs(COLUMNS) do
                local count = item[column[1] == "craft" and "craftBag" or column[1]]
                line[column[1]]:SetText(count > 0 and ZO_CommaDelimitNumber(count) or "-")
            end
        end
    end
    local text = #matching == 0 and (stock.search:GetText() ~= "" and "Nothing you own has that name." or "You have none of these.")
        or #matching <= LINES and string.format("%d material%s", #matching, #matching == 1 and "" or "s")
        or string.format("%d to %d of %d. %s", offset + 1, zo_min(offset + LINES, #matching), #matching, HUD.MoreHint())
    stock.note:SetText(text)
end

local function Filter()
    local wanted = zo_strlower(stock.search:GetText() or "")
    matching = {}
    for _, item in ipairs(items) do
        local fits = stock.chosen == 1 or item.craft == stock.chosen
        if wanted ~= "" then fits = zo_strlower(item.name):find(wanted, 1, true) ~= nil end -- a search looks everywhere
        if fits then matching[#matching + 1] = item end
    end
    offset = 0
    DrawLines()
end

local function CreateStock()
    stock = Window("BlackmoonHeraldMaterials", "Crafting materials", "Your bag, your bank and your craft bag, counted when this window opens.", HEIGHT)
    stock.lines = {}
    HUD.Page.Text(stock, "SearchName", BODY, RIGHT_X + 8, FIRST, 80, 28, TEXT_ALIGN_LEFT, 0.93, 0.84, 0.62):SetText("Search")
    local hole = WM:CreateControl("BlackmoonHeraldMaterialsHole", stock, CT_BACKDROP)
    hole:SetDimensions(330, 30)
    hole:SetAnchor(TOPLEFT, stock, TOPLEFT, RIGHT_X + 84, FIRST - 1)
    hole:SetCenterColor(0.02, 0.018, 0.014, 1)
    hole:SetEdgeTexture("", 1, 1, 1)
    hole:SetEdgeColor(0.55, 0.4, 0.2, 1)
    stock.search = WM:CreateControlFromVirtual("BlackmoonHeraldMaterialsSearch", hole, "ZO_DefaultEditForBackdrop")
    stock.search:SetMaxInputChars(40)
    stock.search:SetHandler("OnTextChanged", Guard(function() if stock.chosen then Filter() end end))
    for _, column in ipairs(COLUMNS) do
        HUD.Page.Text(stock, "Head" .. column[1], BODY, RIGHT_X + column[3] - 20, FIRST + 38, 110, 22, TEXT_ALIGN_RIGHT, 0.93, 0.74, 0.36):SetText(column[2])
    end
    Flat(stock, stock, "HeadLine", RIGHT_W, 1, { 0.55, 0.4, 0.2, 0.9 }, 3):SetAnchor(TOPLEFT, stock, TOPLEFT, RIGHT_X, FIRST + 63)
    for i = 1, LINES do
        local line = WM:CreateControl("BlackmoonHeraldMaterialsLine" .. i, stock, CT_CONTROL)
        line:SetDimensions(RIGHT_W, LINE)
        line:SetAnchor(TOPLEFT, stock, TOPLEFT, RIGHT_X, FIRST + 67 + (i - 1) * LINE)
        line:SetMouseEnabled(false)
        if i % 2 == 0 then Flat(stock, line, "Stripe" .. i, RIGHT_W, LINE, { 0.85, 0.65, 0.35, 0.05 }, 3):SetAnchor(TOPLEFT, line, TOPLEFT, 0, 0) end
        line.icon = WM:CreateControl("BlackmoonHeraldMaterialsIcon" .. i, line, CT_TEXTURE)
        line.icon:SetDimensions(24, 24)
        line.icon:SetAnchor(LEFT, line, LEFT, 8, 0)
        line.icon:SetDrawLayer(DL_CONTROLS)
        line.icon:SetMouseEnabled(false)
        line.name = HUD.Page.Text(line, "Name" .. i, BODY, 42, 3, 400, 22, TEXT_ALIGN_LEFT, 1, 1, 1)
        for _, column in ipairs(COLUMNS) do
            local c = column[1] == "total" and WHITE_ON or QUIET
            line[column[1]] = HUD.Page.Text(line, column[1] .. i, BODY, column[3] - 20, 3, 110, 22, TEXT_ALIGN_RIGHT, c[1], c[2], c[3])
        end
        stock.lines[i] = line
    end
    stock.note = HUD.Page.Text(stock, "Note", SMALL, RIGHT_X + 8, HEIGHT - 52, 480, 24, TEXT_ALIGN_LEFT, QUIET[1], QUIET[2], QUIET[3])
    Button(stock, stock, "Close", "Close", 150, function() HUD.HideWindow(stock) end):SetAnchor(BOTTOMRIGHT, stock, BOTTOMRIGHT, -MARGIN - 8, -24)
    stock:SetHandler("OnMouseWheel", Guard(function(_, delta)
        offset = offset - delta * 3
        DrawLines()
    end))
    local names = {}
    for i, craft in ipairs(CRAFTS) do names[i] = craft[1] end
    AddChoices(stock, names, Guard(function()
        if stock.search:GetText() ~= "" then stock.search:SetText("") end
        Filter()
    end))
end

function HUD.ToggleMaterials(delay)
    local ok, message = pcall(function()
        if not stock then CreateStock() end
        Toggle(stock, delay, function()
            CountMaterials()
            stock.Choose(stock.chosen or 1)
        end)
    end)
    if not ok then
        HUD.sv.settingsError = tostring(message)
        d("Blackmoon Herald: the materials window could not open. The reason is saved for the next look at the addon.")
    end
end

-- Crafting writs ------------------------------------------------------------------------------
-- At a crafting station: what the active writs need, what is there, and one button that makes
-- exactly that. Nothing is made before the click. Around it, each with its own switch: fetch
-- finished goods from the bank, take and hand in the daily writs, open their reward boxes.
-- All of it rests while the addon Lazy Writ Crafter runs, so that nothing is made twice.
do
local EM = EVENT_MANAGER
local W_WIDTH, LINE_H, LINES, WP = 500, 24, 22, "BlackmoonHeraldWrits"
local STEP = QUEST_MAIN_STEP_INDEX or 1
local COMMON_STYLES = { 1, 2, 3, 4, 5, 6, 7, 8, 9 } -- the nine peoples, their stones are sold by every crafting merchant
-- Reagents worth a lot of gold are only used when nothing else makes the potion.
local PRECIOUS = HUD.PRECIOUS_HERBS
local GOOD, BAD, NOTE = { 0.6, 0.85, 0.52 }, { 0.95, 0.5, 0.4 }, { 0.75, 0.72, 0.65 }

local station -- the craft of the open station
local panel
local making -- the names of what was already started since the click, while the button works
local askedAt = 0

local function Works() return HUD.sv.writs and not WritCreater end
local function Clean(text) return zo_strformat("<<C:1>>", text or "") end
local function LinkOf(id) return string.format("|H0:item:%d:30:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id) end
local function NameOf(id) return Clean(GetItemLinkName(LinkOf(id))) end

-- What the crafting stations can reach: bag, both bank parts and craft bag.
local function EachSlot(bag, run)
    if bag == BAG_VIRTUAL then
        local slot = GetNextVirtualBagSlotId(nil)
        while slot do
            if run(bag, slot) then return true end
            slot = GetNextVirtualBagSlotId(slot)
        end
        return
    end
    for slot = 0, GetBagSize(bag) - 1 do
        if GetItemId(bag, slot) ~= 0 and run(bag, slot) then return true end
    end
end
local REACH = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }
local function Search(bags, run) for _, bag in ipairs(bags) do if EachSlot(bag, run) then return end end end

local function FindId(id)
    local bag, slot, count = nil, nil, 0
    Search(REACH, function(b, s)
        if GetItemId(b, s) == id and not IsItemPlayerLocked(b, s) then
            bag, slot, count = bag or b, slot or s, count + GetSlotStackSize(b, s)
        end
    end)
    return bag, slot, count
end

-- Everything the crafting quests still ask for.
local function ReadNeeds()
    local needs = {}
    for q = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(q) and GetJournalQuestType(q) == QUEST_TYPE_CRAFTING then
            local conditions = select(5, GetJournalQuestStepInfo(q, STEP)) or 0
            for c = 1, conditions do
                local text, have, want, _, complete, _, _, kind = GetJournalQuestConditionInfo(q, STEP, c)
                if have < want and not complete then
                    local n = { quest = q, condition = c, text = text, count = want - have, key = GetJournalQuestInfo(q) .. "/" .. c }
                    if kind == QUEST_CONDITION_TYPE_CRAFT_RANDOM_WRIT_ITEM then
                        n.master = true
                        n.id, n.material, n.craft, n.quality, n.template, n.set, n.trait, n.style, n.effects = GetQuestConditionMasterWritInfo(q, STEP, c)
                    elseif kind == QUEST_CONDITION_TYPE_GATHER_ITEM or kind == QUEST_CONDITION_TYPE_CRAFT_ITEM then
                        n.id, n.material, n.craft, n.quality = GetQuestConditionItemInfo(q, STEP, c)
                    end
                    if n.id and n.id ~= 0 then
                        n.at = n.craft
                        if n.craft == CRAFTING_TYPE_PROVISIONING then
                            n.at, n.list, n.recipe = GetRecipeInfoFromItemId(n.id)
                            n.bring = not n.list -- an ingredient to bring along
                            if n.bring then n.at = CRAFTING_TYPE_PROVISIONING end
                        else
                            n.bring = not n.material or n.material == 0
                        end
                        needs[#needs + 1] = n
                    end
                end
            end
        end
    end
    return needs
end

local needed = {}
function HUD.WritNeeds()
    needed = ReadNeeds()
    return needed
end

-- Whether a thing may be handed in: never one that is locked, and for the daily writs only plain
-- goods, so that a good piece with a trait or of a better quality stays in the bank.
local function MayGive(n, bag, slot)
    if IsItemPlayerLocked(bag, slot) or not DoesItemFulfillJournalQuestCondition(bag, slot, n.quest, STEP, n.condition) then return false end
    if n.master or n.bring or not IsSmithingCraftingType(n.craft) then return true end
    return GetItemTrait(bag, slot) == ITEM_TRAIT_TYPE_NONE and GetItemFunctionalQuality(bag, slot) <= ITEM_FUNCTIONAL_QUALITY_NORMAL
end

-- Whether a writ wants this very thing, by the needs that HUD.WritNeeds found last.
function HUD.WritKeeps(bag, slot)
    for _, n in ipairs(needed) do if not n.bring and MayGive(n, bag, slot) then return true end end
    return false
end

-- Recipes for the things. Each returns { crafts, uses = { { name, need, have } }, problem, run, gives }.

local function Reason(kind) return kind and kind ~= 0 and GetString("SI_TRADESKILLRESULT", kind) or "" end
local function Or(text, other) return text and text ~= "" and text or other end

local function CommonStyle(pattern, material, amount)
    local best, most = nil, 0
    for _, id in ipairs(COMMON_STYLES) do
        if IsSmithingStyleKnown(id, pattern) and CanSmithingStyleBeUsedOnPattern(id, pattern, material, amount) then
            local count = GetCurrentSmithingStyleItemCount(id)
            if count > most then best, most = id, count end
        end
    end
    return best, most
end

-- A made piece of a master writ that still has to be improved.
local function Unfinished(n, wanted)
    local bag, slot, quality
    Search({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }, function(b, s)
        if GetItemId(b, s) ~= wanted or IsItemPlayerLocked(b, s) or GetItemTrait(b, s) ~= n.trait or GetItemCreatorName(b, s) == "" then return end
        local link = GetItemLink(b, s)
        if GetItemLinkItemStyle(link) ~= n.style and not DoesSmithingTypeIgnoreStyleItems(n.craft) then return end
        if GetItemFunctionalQuality(b, s) < n.quality then
            bag, slot, quality = b, s, GetItemFunctionalQuality(b, s)
            return true
        end
    end)
    return bag, slot, quality
end

local function Boosters(plan, n, from)
    for quality = from, n.quality - 1 do
        local index = quality - ITEM_FUNCTIONAL_QUALITY_NORMAL + 1
        local name, _, have = GetSmithingImprovementItemInfo(n.craft, index)
        plan.uses[#plan.uses + 1] = { Clean(name), GetSmithingGuaranteedImprovementItemAmount(n.craft, index), have }
    end
end

local function PlanSmithing(n)
    local plan = { crafts = n.count, uses = {} }
    local pattern, material, wanted
    if n.master then
        if not CanSpecificSmithingItemSetPatternBeCraftedHere(n.set) then
            plan.problem = "Only at a station for the set this writ names"
            return plan
        end
        if IsConsolidatedSmithingItemSetIdUnlocked(n.set) and GetActiveConsolidatedSmithingItemSetId() ~= n.set then
            plan.problem = "First choose the set at this station"
            return plan
        end
        pattern, material, wanted = GetSmithingPatternInfoForItemSet(n.template, n.set, n.material, n.trait)
        local bag, slot, quality = Unfinished(n, wanted)
        if bag then
            plan.gives, plan.crafts = "Improve it", 1
            Boosters(plan, n, quality)
            local first = plan.uses[1]
            plan.step = quality
            plan.run = function()
                HUD.craftGives = false -- see InitCrafting
                ImproveSmithingItem(bag, slot, first[2])
            end
            return plan
        end
    else
        pattern, material = GetSmithingPatternInfoForItemId(n.id, n.material, n.craft)
    end
    if not pattern or not material then
        plan.problem = "Not possible here, or not learned yet"
        return plan
    end
    local name, _, amount, _, _, _, _, _, _, rank = GetSmithingPatternMaterialItemInfo(pattern, material)
    plan.uses[1] = { Clean(name), amount * n.count, GetCurrentSmithingMaterialItemCount(pattern, material) }
    local style, trait = 1, 1
    if not DoesSmithingTypeIgnoreStyleItems(n.craft) then
        local stones
        if n.master then style, stones = n.style, GetCurrentSmithingStyleItemCount(n.style) else style, stones = CommonStyle(pattern, material, amount) end
        if not style then
            plan.uses[#plan.uses + 1] = { "a common style stone", n.count, 0 }
            plan.problem = "No common style stone. Crafting merchants sell them"
            return plan
        end
        plan.uses[#plan.uses + 1] = { Clean(GetItemLinkName(GetItemStyleMaterialLink(style, LINK_STYLE_DEFAULT))), n.count, stones }
        if not IsSmithingStyleKnown(style, pattern) then plan.problem = string.format("The style %s is not learned yet", Clean(GetItemStyleName(style))) end
    end
    if n.master and n.trait ~= ITEM_TRAIT_TYPE_NONE then
        for i = 1, GetNumSmithingTraitItems() do
            local kind, stone = GetSmithingTraitItemInfo(i)
            if kind == n.trait and kind then
                trait = i
                plan.uses[#plan.uses + 1] = { Clean(stone), n.count, GetCurrentSmithingTraitItemCount(i) }
            end
        end
        if not IsSmithingTraitKnownForPattern(pattern, n.trait) then plan.problem = "The trait is not researched for this piece yet" end
    end
    local possible, why = GetMaxIterationsPossibleForSmithingItem(pattern, material, amount, style, trait, false)
    if possible < 1 then plan.problem = plan.problem or Or(Reason(why), rank and "Needs a higher rank of the material skill" or "Not possible yet") end
    if n.master then Boosters(plan, n, ITEM_FUNCTIONAL_QUALITY_NORMAL) end
    plan.run = function(crafts) CraftSmithingItem(pattern, material, amount, style, trait, false, crafts) end
    return plan
end

local function PlanFood(n)
    local plan = { uses = {} }
    local known, _, ingredients = GetRecipeInfo(n.list, n.recipe)
    local made = zo_max(GetRecipeResultQuantity(n.list, n.recipe, 1) or 1, 1)
    plan.crafts = zo_ceil(n.count / made)
    for i = 1, ingredients or 0 do
        local name = GetRecipeIngredientItemInfo(n.list, n.recipe, i)
        plan.uses[i] = { Clean(name), GetRecipeIngredientRequiredQuantity(n.list, n.recipe, i) * plan.crafts, GetCurrentRecipeIngredientCount(n.list, n.recipe, i) }
    end
    if not known then
        plan.problem = "You have not learned this recipe yet"
    else
        local possible, why = GetMaxIterationsPossibleForRecipe(n.list, n.recipe)
        if possible < 1 then plan.problem = Or(Reason(why), "Not possible yet") end
    end
    plan.run = function(crafts) CraftProvisionerItem(n.list, n.recipe, crafts) end
    return plan
end

local function PlanGlyph(n)
    local plan = { crafts = n.count, uses = {} }
    local runes = { GetRunesForItemIdIfKnown(n.id, n.material, n.quality) } -- potency, essence, aspect
    if not runes[1] then
        plan.problem = "One of the runes for it is not translated yet"
        return plan
    end
    local at, all = {}, true
    for i = 1, 3 do
        local bag, slot, count = FindId(runes[i])
        plan.uses[i] = { NameOf(runes[i]), n.count, count }
        at[#at + 1], at[#at + 2] = bag, slot
        all = all and bag ~= nil
    end
    if all then
        local possible, why = GetMaxIterationsPossibleForEnchantingItem(unpack(at))
        if possible < 1 then plan.problem = Or(Reason(why), "Not possible yet") end
        plan.run = function(crafts)
            at[7] = crafts
            HUD.MakeGlyph(unpack(at))
        end
    end
    return plan
end

-- Tries what is owned: the solvent the writ asks for, and herbs whose effects are known. The
-- pair with the most in stock wins, costly herbs come last.
local function PlanPotion(n)
    local plan = { crafts = n.count, uses = {} }
    local wanted = not n.master and GetTraitIdFromBasePotion(n.id)
    local solvent
    local herbs, seen = {}, {}
    Search(REACH, function(bag, slot)
        local kind = GetItemType(bag, slot)
        if IsItemPlayerLocked(bag, slot) then return end
        if IsAlchemySolvent(kind) then
            if IsAlchemySolventForItemAndMaterialId(bag, slot, n.id, n.material) then
                solvent = solvent or { bag = bag, slot = slot, count = 0 }
                solvent.count = solvent.count + GetSlotStackSize(bag, slot)
            end
        elseif kind == ITEMTYPE_REAGENT then
            local id = GetItemId(bag, slot)
            if seen[id] then
                seen[id].count = seen[id].count + GetSlotStackSize(bag, slot)
            elseif n.master and DoesAlchemyItemHaveKnownEncodedTrait(bag, slot, n.effects) or wanted and wanted ~= 0 and DoesAlchemyItemHaveKnownTrait(bag, slot, wanted) then
                seen[id] = { bag = bag, slot = slot, id = id, count = GetSlotStackSize(bag, slot) }
                herbs[#herbs + 1] = seen[id]
            end
        end
    end)
    if n.master and GetNonCombatBonus(NON_COMBAT_BONUS_ALCHEMY_THIRD_SLOT) == 0 then
        plan.problem = "Needs the alchemy skill for a third herb"
        return plan
    end
    if not solvent then
        plan.uses[1] = { NameOf(n.material), 1, 0 }
        return plan
    end
    local best, score
    local function Try(a, b, c)
        local result
        if c then
            result = GetAlchemyResultingItemIdIfKnown(solvent.bag, solvent.slot, a.bag, a.slot, b.bag, b.slot, c.bag, c.slot, n.effects)
        else
            result = GetAlchemyResultingItemIdIfKnown(solvent.bag, solvent.slot, a.bag, a.slot, b.bag, b.slot)
        end
        if result ~= n.id then return end
        local worth = zo_min(a.count, b.count, c and c.count or a.count)
        for _, herb in ipairs({ a, b, c }) do if PRECIOUS[herb.id] then worth = worth - 1000000 end end
        if not score or worth > score then best, score = { a, b, c }, worth end
    end
    for i = 1, #herbs do
        for j = i + 1, #herbs do
            if n.master then
                for k = j + 1, #herbs do Try(herbs[i], herbs[j], herbs[k]) end
            else
                Try(herbs[i], herbs[j])
            end
        end
    end
    local made = zo_max(GetAlchemyResultQuantity(solvent.bag, solvent.slot, 1) or 1, 1)
    plan.crafts = zo_ceil(n.count / made)
    plan.uses[1] = { Clean(GetItemName(solvent.bag, solvent.slot)), plan.crafts, solvent.count }
    if not best then
        plan.problem = "No herbs you own are known to make this"
        return plan
    end
    local at = { solvent.bag, solvent.slot }
    for i = 1, 3 do
        local herb = best[i]
        at[1 + i * 2], at[2 + i * 2] = herb and herb.bag, herb and herb.slot
        if herb then plan.uses[#plan.uses + 1] = { Clean(GetItemName(herb.bag, herb.slot)), plan.crafts, herb.count } end
    end
    local possible, why = GetMaxIterationsPossibleForAlchemyItem(unpack(at, 1, 8))
    if possible < 1 then plan.problem = Or(Reason(why), "Not possible yet") end
    plan.run = function(crafts)
        CraftAlchemyItem(at[1], at[2], at[3], at[4], at[5], at[6], at[7], at[8], crafts)
    end
    return plan
end

local function PlanBring(n)
    local bag, _, count = FindId(n.id)
    return { bring = true, crafts = 0, uses = { { NameOf(n.id), n.count, count } }, place = bag and (bag == BAG_BACKPACK and "in your bag" or bag == BAG_VIRTUAL and "in your craft bag" or "in the bank") }
end

-- The plans for this station. Things that need the same material share what is there.
local function MakePlans()
    local plans, left = {}, {}
    for _, n in ipairs(ReadNeeds()) do
        if n.at == station then
            local plan = n.bring and PlanBring(n)
                or n.craft == CRAFTING_TYPE_PROVISIONING and PlanFood(n)
                or n.craft == CRAFTING_TYPE_ENCHANTING and PlanGlyph(n)
                or n.craft == CRAFTING_TYPE_ALCHEMY and PlanPotion(n)
                or PlanSmithing(n)
            plan.need = n
            for _, use in ipairs(plan.uses) do
                local rest = left[use[1]] or use[3]
                use.short = zo_max(use[2] - rest, 0)
                plan.short = plan.short or use.short > 0
                left[use[1]] = zo_max(rest - use[2], 0)
            end
            plan.ready = not plan.bring and not plan.problem and not plan.short and plan.run ~= nil
            plans[#plans + 1] = plan
        end
    end
    return plans
end

-- The panel ---------------------------------------------------------------------------------

local Work
local function PlacePanel()
    panel:ClearAnchors()
    local at = HUD.sv.writPos
    local ours = HUD.CraftWindow()
    if at then panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, at[1], at[2]) elseif ours then panel:SetAnchor(TOPRIGHT, ours, TOPLEFT, -14, 0) else panel:SetAnchor(TOP, GuiRoot, TOP, 0, 96) end
end

function HUD.PlaceWritPanel() if panel then PlacePanel() end end
function HUD.WritPanel() return panel end

local function CreatePanel()
    panel = WM:CreateTopLevelWindow(WP)
    panel:SetHidden(true)
    panel:SetMouseEnabled(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:SetDrawTier(DT_HIGH)
    panel:SetDimensions(W_WIDTH, 200)
    PlacePanel()
    panel:SetHandler("OnMoveStop", function() HUD.sv.writPos = { panel:GetLeft(), panel:GetTop() } end)
    local ground = Flat(panel, panel, "Ground", W_WIDTH, 200, { 0.035, 0.032, 0.028, 1 }, 0)
    ground:SetAnchor(TOPLEFT, panel, TOPLEFT, 3, 3)
    ground:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -3, -3)
    local title = HUD.Page.Text(panel, "Title", "$(ANTIQUE_FONT)|24|soft-shadow-thick", 0, 14, W_WIDTH, 30, TEXT_ALIGN_CENTER, 0.96, 0.84, 0.56)
    title:SetText("Crafting writs")
    panel.lines = {}
    for i = 1, LINES do panel.lines[i] = HUD.Page.Text(panel, "Line" .. i, BODY, 24, 48 + (i - 1) * LINE_H, W_WIDTH - 48, LINE_H, TEXT_ALIGN_LEFT, 1, 1, 1) end
    panel.button = Button(panel, panel, "Craft", "Craft", 220, function() Work() end)
    panel.button:SetAnchor(BOTTOM, panel, BOTTOM, 0, -18)
    local close = HUD.Page.Text(panel, "Close", "$(BOLD_FONT)|20|soft-shadow-thin", W_WIDTH - 44, 14, 28, 28, TEXT_ALIGN_CENTER, 0.75, 0.72, 0.65)
    close:SetText("X")
    close:SetMouseEnabled(true)
    close:SetHandler("OnMouseUp", function(_, _, inside) if inside then panel:SetHidden(true) end end)
    HUD.Look.Panel(panel, title)
    HUD.Look.CloseSign(close, 34)
end

local function Draw(message)
    if not station then return end
    local plans = MakePlans()
    if #plans == 0 and not making and not message then
        if panel then panel:SetHidden(true) end
        return plans
    end
    if not panel then CreatePanel() end
    HUD.Page.Own(panel)
    local used = 0
    local function Line(text, colour, small)
        if used >= LINES then return end
        used = used + 1
        local l = panel.lines[used]
        l:SetFont(small and SMALL or BODY)
        l:SetText(text)
        l:SetColor(colour[1], colour[2], colour[3], 1)
        l:SetHidden(false)
    end
    local ready, master = 0, false
    for _, plan in ipairs(plans) do
        local n = plan.need
        Line((plan.gives and plan.gives .. ": " or plan.bring and "Bring: " or "") .. Clean(n.text), { 0.96, 0.88, 0.7 })
        if plan.ready then
            ready = ready + 1
            master = master or n.master
        end
        local parts = {}
        for _, use in ipairs(plan.uses) do
            parts[#parts + 1] = use.short > 0 and string.format("|cF28066%d %s, %d missing|r", use[2], use[1], use.short) or string.format("%d %s", use[2], use[1])
            if #parts == 2 then
                Line("    " .. table.concat(parts, "   +   "), NOTE, true)
                parts = {}
            end
        end
        if plan.bring and plan.place and not plan.short then parts[#parts] = parts[#parts] .. ", " .. plan.place end
        if #parts > 0 then Line("    " .. table.concat(parts, "   +   "), NOTE, true) end
        if plan.problem then Line("    " .. plan.problem, BAD, true) end
    end
    if message then Line(message[1], message[2]) end
    for i = used + 1, LINES do panel.lines[i]:SetHidden(true) end
    panel.master = master
    panel.button:SetHidden(ready == 0 and not making)
    panel.button.label:SetText(making and HUD.Words("Working. Click to stop") or ready > 1 and string.format("Craft these %d", ready) or "Craft this")
    panel:SetHeight(48 + used * LINE_H + (panel.button:IsHidden() and 24 or 68))
    panel:SetHidden(false)
    HUD.PadRefresh()
    return plans
end

-- The crafting, one after the other, each once for a click.
local Next
local function Wait(ms, func)
    EM:UnregisterForUpdate(WP .. "Next")
    EM:RegisterForUpdate(WP .. "Next", ms, Guard(function()
        EM:UnregisterForUpdate(WP .. "Next")
        func()
    end))
end

local function Stop(message)
    making = nil
    EM:UnregisterForUpdate(WP .. "Next")
    Draw(message)
end

function Next()
    if not making or not station then return end
    if ZO_CraftingUtils_IsPerformingCraftProcess() then return Wait(300, Next) end
    for _, plan in ipairs(MakePlans()) do
        local key = plan.need.key .. (plan.step or "")
        if plan.ready and not making[key] then
            making[key] = true
            Wait(15000, function() Stop({ "The station did not answer. Try again.", BAD }) end)
            plan.run(plan.crafts)
            return
        end
    end
    Stop(#MakePlans() == 0 and { "All done at this station.", GOOD } or nil)
end

function Work()
    if not Works() or not station then return end
    if making then return Stop({ "Stopped.", NOTE }) end
    -- Master writs use costly things, so they want a second click.
    if panel.master and GetGameTimeSeconds() - askedAt > 6 then
        askedAt = GetGameTimeSeconds()
        panel.button.label:SetText("Uses all of that. Sure?")
        return
    end
    askedAt = 0
    making = {}
    Draw()
    Next()
end

-- The bank -----------------------------------------------------------------------------------

local atBank
local function Fetch(bags)
    if not Works() or not HUD.sv.writBank then return end
    local room, moves, taken = {}, {}, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do if GetItemId(BAG_BACKPACK, slot) == 0 then room[#room + 1] = slot end end
    for _, n in ipairs(ReadNeeds()) do
        local found, left = {}, n.count
        Search(bags, function(bag, slot)
            if MayGive(n, bag, slot) then found[#found + 1] = { bag, slot, GetItemFunctionalQuality(bag, slot) } end
        end)
        table.sort(found, function(a, b) return a[3] < b[3] end) -- the plainest first
        for _, f in ipairs(found) do
            local id = f[1] .. ":" .. f[2]
            local there = GetSlotStackSize(f[1], f[2]) - (taken[id] or 0)
            local count = zo_min(there, left)
            if count > 0 and #room > 1 then
                taken[id], left = (taken[id] or 0) + count, left - count
                moves[#moves + 1] = { f[1], f[2], table.remove(room), count, GetItemLink(f[1], f[2]) }
            end
        end
    end
    local index = 0
    local function Move()
        index = index + 1
        local m = moves[index]
        if not m or m[1] ~= BAG_VIRTUAL and not atBank then return end
        CallSecureProtected("RequestMoveItem", m[1], m[2], BAG_BACKPACK, m[3], m[4])
        BlackmoonHerald.Print(string.format("Taken from the %s for a writ: %d x %s", m[1] == BAG_VIRTUAL and "craft bag" or "bank", m[4], m[5]))
        if moves[index + 1] then zo_callLater(function() Guard(Move)() end, 250) end
    end
    Move()
end

-- Taking and handing in ------------------------------------------------------------------------

local chose = -100 -- when we last picked a writ line in a dialogue
local function IsWritLine(text, kind)
    text = zo_strlower(text)
    if kind == CHATTER_START_NEW_QUEST_BESTOWAL then return text:find("writ", 1, true) and not text:find("master", 1, true) end
    if kind == CHATTER_START_ADVANCE_COMPLETABLE_QUEST_CONDITIONS or kind == CHATTER_START_COMPLETE_QUEST then
        return text:find("place the goods", 1, true) or text:find("sign the manifest", 1, true) or text:find("finished the .*writ") or text:find("finish the job", 1, true)
    end
end

local function HasWrit()
    for q = 1, MAX_JOURNAL_QUESTS do if IsValidQuestIndex(q) and GetJournalQuestType(q) == QUEST_TYPE_CRAFTING then return true end end
end

local function OnTalk(_, count)
    if not Works() or not HUD.sv.writQuests then return end
    for i = 1, count or GetChatterOptionCount() do
        local text, kind = GetChatterOption(i)
        if text and IsWritLine(text, kind) and (kind == CHATTER_START_NEW_QUEST_BESTOWAL or HasWrit()) then
            chose = GetGameTimeSeconds()
            SelectChatterOption(i)
            return
        end
    end
end

local function OnOffered()
    if not Works() or not HUD.sv.writQuests or GetGameTimeSeconds() - chose > 3 then return end
    AcceptOfferedQuest()
end

-- Reward boxes: only those that arrive in the moment a writ is handed in ---------------------------

local boxesUntil, boxes, opened = -100, {}, -100
local function OnReward(_, quest)
    if not Works() or GetJournalQuestType(quest) ~= QUEST_TYPE_CRAFTING then return end
    local daily = GetJournalQuestRepeatType(quest) == QUEST_REPEAT_DAILY
    if daily then boxesUntil = GetGameTimeSeconds() + 60 end
    if HUD.sv.writQuests and (daily or GetGameTimeSeconds() - chose < 3) then CompleteQuest() end
end

local function OnHandedIn(_, _, _, _, _, _, kind)
    if kind == QUEST_TYPE_CRAFTING and boxesUntil > GetGameTimeSeconds() then boxesUntil = GetGameTimeSeconds() + 4 end
end

local function OpenNext()
    if #boxes == 0 or not Works() or not HUD.sv.writBoxes then
        boxes = {}
        EM:UnregisterForUpdate(WP .. "Boxes")
        return
    end
    if IsUnitInCombat("player") or IsUnitDead("player") or IsLooting() or GetInteractionType() ~= INTERACTION_NONE or not SCENE_MANAGER:IsShowing("hud") then return end
    if GetNumBagFreeSlots(BAG_BACKPACK) < 3 then return end
    local box = boxes[1]
    if GetItemId(BAG_BACKPACK, box.slot) ~= box.id or box.tries >= 3 then
        table.remove(boxes, 1)
        return
    end
    if GetItemCooldownInfo(BAG_BACKPACK, box.slot) > 0 then return end
    box.tries = box.tries + 1
    opened = GetGameTimeSeconds()
    CallSecureProtected("UseItem", BAG_BACKPACK, box.slot)
end

local function OnSlot(_, bag, slot, isNew)
    if bag ~= BAG_BACKPACK or not isNew or GetGameTimeSeconds() > boxesUntil or GetItemType(bag, slot) ~= ITEMTYPE_CONTAINER then return end
    if not Works() or not HUD.sv.writBoxes then return end
    boxes[#boxes + 1] = { slot = slot, id = GetItemId(bag, slot), tries = 0 }
    EM:UnregisterForUpdate(WP .. "Boxes")
    EM:RegisterForUpdate(WP .. "Boxes", 1000, Guard(OpenNext))
end

local function OnLoot()
    if GetGameTimeSeconds() - opened > 3 then return end
    opened = -100
    LootAll()
end

-- Commands and start --------------------------------------------------------------------------------

function HUD.OnWritsCommand(key)
    HUD.sv[key] = not HUD.sv[key]
    if panel then panel:SetHidden(true) end
    making = nil
    BlackmoonHerald.Print(string.format("Blackmoon Herald: that part of the writ helper is %s.%s", HUD.sv[key] and "on" or "off", WritCreater and " It starts once Lazy Writ Crafter is unticked under Add-Ons." or ""))
end

function HUD.WritState()
    return WritCreater and "Waiting: Lazy Writ Crafter is running, and both at once would make everything twice. Untick it under Add-Ons to try ours."
        or "Stand at a crafting station with a writ in your journal, and a panel shows what it needs. Nothing is made before you click."
end

function HUD.InitWrits()
    local function On(event, func, name) EM:RegisterForEvent(WP .. (name or ""), event, Guard(func)) end
    On(EVENT_CRAFTING_STATION_INTERACT, function(_, craft)
        station, making = craft, nil
        if Works() then zo_callLater(function() if station then Guard(Draw)() end end, 300) end
    end)
    On(EVENT_END_CRAFTING_STATION_INTERACT, function()
        station, making = nil, nil
        EM:UnregisterForUpdate(WP .. "Next")
        if panel then panel:SetHidden(true) end
        zo_callLater(function() if not station then Guard(Fetch)({ BAG_VIRTUAL }) end end, 600) -- a rune or herb the writ wants as it is
    end)
    On(EVENT_CRAFT_COMPLETED, function()
        if not station or not Works() then return end
        if making then Wait(500, Next) elseif panel and not panel:IsHidden() then zo_callLater(function() if station and not making then Guard(Draw)() end end, 600) end
    end)
    On(EVENT_CRAFT_FAILED, function(_, why)
        if making then Stop({ Or(Reason(why), "The station refused it."), BAD }) end
    end)
    On(EVENT_OPEN_BANK, function()
        atBank = true
        zo_callLater(function() Guard(Fetch)({ BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }) end, 400)
    end)
    On(EVENT_CLOSE_BANK, function() atBank = false end)
    On(EVENT_CHATTER_BEGIN, OnTalk)
    On(EVENT_QUEST_OFFERED, OnOffered)
    On(EVENT_QUEST_COMPLETE_DIALOG, OnReward)
    On(EVENT_QUEST_COMPLETE, OnHandedIn, "Done")
    HUD.HearBags(WP, Guard(OnSlot), BAG_BACKPACK)
    On(EVENT_LOOT_UPDATED, OnLoot)
end
end

-- Ways in -----------------------------------------------------------------------------------

for name, text in pairs({ SETTINGS = "Open the settings", FRAMES = "Unlock or lock the frames", PROGRESS = "Open the zone progress", MATERIALS = "Open the crafting materials" }) do
    ZO_CreateStringId("SI_BINDING_NAME_BLACKMOONHERALD_" .. name, text)
end

-- An entry in the game's Settings under Addons, when the library for it is there.
function HUD.InitSettings()
    HUD.sv.settingsError, HUD.sv.writError = nil, nil
    if HUD.InitWrits then Guard(HUD.InitWrits)() end
    Guard(HUD.InitCrafting)()
    HUD.InitController()
    local library = LibAddonMenu2
    if not library then return end
    Guard(function()
        library:RegisterAddonPanel("BlackmoonHeraldMenu", { type = "panel", name = "Blackmoon Herald", displayName = "Blackmoon Herald", author = "Soral", version = HUD.VERSION, website = HUD.WEBSITE })
        library:RegisterOptionControls("BlackmoonHeraldMenu", {
            { type = "description", text = "All options are in the addon's own window, sorted by category." },
            { type = "button", name = "Open settings", func = function()
                SCENE_MANAGER:ShowBaseScene() -- out of the game menu first
                HUD.ToggleSettings(500)
            end },
        })
    end)()
end
