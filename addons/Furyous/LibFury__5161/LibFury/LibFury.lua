-- LibFury: the shared library of Fury's addons.
--
-- Everything the Fury addons share lives here, once: the Fury Night look (colors, fonts, window
-- header, tabs, Start here page, buttons, text boxes, hover tips, settings boxes and the settings
-- window), numbers, dates and times, chat lines, the welcome line, saved settings, confirm
-- pop-ups, "More from Fury" and each addon's place in Fury's Command Center.
--
-- Until December 2026 each addon carried its own copy of this code (Theme.lua). Now each addon
-- asks for its own set of these helpers once, while it loads:
--
--   LibFury:New({
--       addon    = MyAddon,                     -- the addon's own table; the helpers go to MyAddon.Theme
--       chat     = "My Addon",                  -- the name in front of its chat lines
--       menuName = "Fury's My Addon",           -- its name in Fury's Command Center
--       icon     = "MyAddon/Art/Icon.dds",      -- its icon
--       open     = function() ... end,          -- opens its window
--       settings = function() ... end,          -- opens its settings
--       isMenu   = true,                        -- only for Fury's Command Center itself
--       private  = true,                        -- (1.0.1) hidden while Stealth mode is on
--   })
--
-- Each call gets its own set, named after that addon, so the addons never get in each other's
-- way: it works exactly as the copies did. The library keeps no saved settings of its own.
-- Stealth mode (1.0.1, LIB 33): one switch for classes, streams and screen sharing. See the end
-- of this file.
-- The Fury sidebar comes from Fury's Command Center, which is optional: without it there is no
-- sidebar, no /fury and no title-bar icons, and the addons work as before.
--
-- This library's code was written with the assistance of an AI coding assistant (Claude by
-- Anthropic), working from my designs and instructions. License: PolyForm Noncommercial 1.0.0.

LibFury = {}
local L = LibFury
L.LIB = 2026122202  -- the library's one version number: always the same as ## AddOnVersion in
                    -- LibFury.txt. The old count (LIB 1 to 40, in the notes below) is retired.

-- 2026.12.21.29 (Baertram, Albert: "anything shared goes through LibFury"): an addon's texts live
-- in one table here instead of one global string id per text. The addon's lang/strings.lua calls
-- LibFury:AddTexts("MyAddon", { KEY = "English text" }) and its lang/<xx>.lua calls it again with
-- the same keys, which replaces them. The code reads them with
--   local S = LibFury:Texts("MyAddon")   ...   S.KEY
-- LibFury:Texts("LibFury") also gives LibFury's own texts (S.W_GEAR = the SI_LIBFURY_W_GEAR text),
-- so an addon needs none of LibFury's globals. LibFury's old LIBFURY_* ids all stay (only added).
-- A key with no text shows its own name, as the game shows an unknown string id.
-- Keybind names (SI_BINDING_NAME_*) stay string ids: the game finds them by name.
L.texts = {}
function L:Texts(addon)
    local t = L.texts[addon]
    if not t then
        t = setmetatable({}, { __index = function(_, key)
            if addon == "LibFury" then
                local id = _G["SI_LIBFURY_" .. key]
                if id then return GetString(id) end
            end
            return key
        end })
        L.texts[addon] = t
    end
    return t
end
function L:AddTexts(addon, list)
    local t = L:Texts(addon)
    for key, text in pairs(list) do t[key] = text end
end

-- 2026.12.21.26 (Albert: "give them what they are used to"): numbers with the marks of the game's
-- language. L.Num(n) is the game's ZO_CommaDelimitNumber with the game's own grouping mark
-- (12,345 in English, 12.345 in German). L.English(text) turns a text with such numbers back to
-- the English marks, for code that sorts by or reads a number out of a cell: never read a shown
-- number without it. Texts another player's addon may read back (guild notes) stay English.
local NUM_GROUP, NUM_DECIMAL = GetString(SI_DIGIT_GROUP_SEPARATOR), GetString(SI_DIGIT_DECIMAL_SEPARATOR)
if NUM_GROUP == "" then NUM_GROUP = "," end
if NUM_DECIMAL == "" then NUM_DECIMAL = "." end
local NUM_ENGLISH = NUM_GROUP == "," and NUM_DECIMAL == "."
local function NumPattern(mark) return (string.gsub(mark, "%p", "%%%0")) end
function L.Num(n)
    local text = ZO_CommaDelimitNumber(n or 0)
    if NUM_ENGLISH then return text end
    return (string.gsub(text, ",", function() return NUM_GROUP end))
end
-- A number text with a decimal point ("12.5", "1.25M") with the game's decimal mark.
function L.Decimal(text)
    if NUM_DECIMAL == "." then return text end
    return (string.gsub(text, "%.", function() return NUM_DECIMAL end))
end
function L.English(text)
    if NUM_ENGLISH or type(text) ~= "string" then return text end
    text = string.gsub(text, NumPattern(NUM_GROUP), "\1")
    if NUM_DECIMAL ~= "." then text = string.gsub(text, NumPattern(NUM_DECIMAL), ".") end
    return (string.gsub(text, "\1", ","))
end

L.private = {}      -- (LIB 33) the menu names of the addons that asked to hide in Stealth mode
L.themes = {}       -- (LIB 40) every addon's set of helpers made by LibFury:New, in load order
L.entries = {}      -- (LIB 40) every addon's { name, glyph, open, settings, private } for a host
L.host = nil        -- (LIB 40) the addon that lists the others, once it called LibFury:SetHost
L.all = {}          -- (2026.12.21) every addon that called LibFury:New, the host too: { name, chat, glyph, open, settings, private, theme }

-- 2026.12.21 (Baertram: constants, not the same strings typed over and over): shared values for
-- every Fury addon. Only added; nothing else changed.
-- The game client's language ("en", "de", ...), read once. It only changes with a restart.
L.LANG = GetCVar("language.2")
-- Fury's fonts as Prose Antique strings. Pass them through <addon>.Theme.Font() as before, which
-- swaps in the game's own faces in the ESO theme. Thin shadow unless the name says otherwise.
L.FONT_13 = "$(ANTIQUE_FONT)|13|soft-shadow-thin"
L.FONT_14 = "$(ANTIQUE_FONT)|14|soft-shadow-thin"
L.FONT_15 = "$(ANTIQUE_FONT)|15|soft-shadow-thin"
L.FONT_16 = "$(ANTIQUE_FONT)|16|soft-shadow-thin"
L.FONT_17 = "$(ANTIQUE_FONT)|17|soft-shadow-thin"
L.FONT_18 = "$(ANTIQUE_FONT)|18|soft-shadow-thin"
L.FONT_18_PLAIN = "$(ANTIQUE_FONT)|18"
L.FONT_15_THICK = "$(ANTIQUE_FONT)|15|soft-shadow-thick"
L.FONT_16_THICK = "$(ANTIQUE_FONT)|16|soft-shadow-thick"
L.FONT_17_THICK = "$(ANTIQUE_FONT)|17|soft-shadow-thick"
L.FONT_18_THICK = "$(ANTIQUE_FONT)|18|soft-shadow-thick"
L.FONT_20_THICK = "$(ANTIQUE_FONT)|20|soft-shadow-thick"
L.FONT_22_THICK = "$(ANTIQUE_FONT)|22|soft-shadow-thick"
L.FONT_24_THICK = "$(ANTIQUE_FONT)|24|soft-shadow-thick"
L.FONT_26_THICK = "$(ANTIQUE_FONT)|26|soft-shadow-thick"
L.FONT_30_THICK = "$(ANTIQUE_FONT)|30|soft-shadow-thick"
-- Settings (LibAddonMenu) getters and setters for one saved field: getFunc = L.SvGet(sv, "key"),
-- setFunc = L.SvSet(sv, "key"). Only for a settings table that is never swapped for another.
function L.SvGet(t, key) return function() return t[key] end end
function L.SvSet(t, key) return function(value) t[key] = value end end
-- Action bar slots as the game counts them for GetSlotBoundId and friends: skills 3 to 7, the
-- ultimate 8 (slot 1 is the light attack, 2 the heavy attack).
L.FIRST_SKILL_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
L.ULT_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

-- LIB 2026.12.21.05 (ESO Profiler, Albert: "fix it, why wait?"): windows built ahead of time, a
-- little at a time. L.Prebuild(steps) takes a list of functions that build one window, in order.
-- Once the game has settled after a loading screen (10 s), LibFury runs one step every 100 ms
-- while you are out of combat, so the window is ready before you first open it. It returns
-- `finish`: call it where the window used to be built; it runs every step not run yet, so a
-- window opened early is still whole. Each step runs once.
-- LIB 2026.12.22.02 (ESO Profiler after a /reloadui: steps of 100 to 300 ms dropped FPS to under
-- 20 for several seconds): a step may answer true to be run again, so a long job is done in small
-- pieces (one row, a few hundred entries) instead of in one heavy step. Keep each call small. Its own timer, not a LibAsync task:
-- one step per tick and a pause in combat, where LibAsync would run several steps in one frame.
do
    local jobs = {}
    local armed = false
    local readyAt = 0
    local function Tick()
        if not IsPlayerActivated() or GetFrameTimeMilliseconds() < readyAt or IsUnitInCombat("player") then return end
        local job = jobs[1]
        while job and job.n >= #job.steps do
            table.remove(jobs, 1)
            job = jobs[1]
        end
        if not job then
            EVENT_MANAGER:UnregisterForUpdate("LibFuryPrebuild")
            armed = false
            return
        end
        -- LIB 2026.12.22.02: a step that answers true is not done yet and runs again next tick.
        if job.steps[job.n + 1]() ~= true then job.n = job.n + 1 end
    end
    local listening = false
    local function Arm()
        if not listening then
            listening = true
            EVENT_MANAGER:RegisterForEvent("LibFuryPrebuild", EVENT_PLAYER_ACTIVATED, function()
                readyAt = GetFrameTimeMilliseconds() + 10000
            end)
        end
        if armed then return end
        armed = true
        EVENT_MANAGER:RegisterForUpdate("LibFuryPrebuild", 100, Tick)
    end
    function L.Prebuild(steps)
        local job = { steps = steps, n = 0 }
        jobs[#jobs + 1] = job
        Arm()
        return function()
            while job.n < #job.steps do
                if job.steps[job.n + 1]() ~= true then job.n = job.n + 1 end
            end
        end
    end
end

-- LIB 40: the library no longer looks for any addon by name. An addon that wants to list the
-- others (Fury's Command Center does) hands itself over here while it loads. `host` needs:
--   host:Register(entry)        called once per addon, with its { name, glyph, open, settings, private }
--   host:TitleIcons(win, opts)  draws the other addons' icons in a window's title bar
--   host.Clock24()              true when times are written on a 24-hour clock
function L:SetHost(host)
    L.host = host
    for i = 1, #L.entries do host:Register(L.entries[i]) end
end

-- The host, or nil. BRIDGE, to take out once nobody runs an older build: a Command Center from
-- before 2026.12.08.01 does not call SetHost, so it is still found by its name here. This one
-- line is the only place the library names an addon in code.
function L:Host()
    return L.host or rawget(_G, "FurysCommandCenter")
end

------------------------------------------------------------------------------
-- 2026.12.19.05 (Albert: "I want them to be able to choose which look they want"): the theme.
-- "fury" = Fury's theme (Fury Night, as before), "eso" = ESO theme (the game's own look). Saved
-- once per PC in LibFury_Saved.look: `all` for every Fury addon (Fury's Command Center shows that
-- switch), `per[name]` for one addon (each addon's own Theme box; none = the same as all). A
-- theme is read when an addon loads, so a change shows after a reload of the UI.
------------------------------------------------------------------------------
local function LookSaved()
    local sv = L.sv or LibFury_Saved
    if sv == nil then return nil end
    if sv.look == nil then sv.look = {} end
    if sv.look.per == nil then sv.look.per = {} end
    return sv.look
end

-- The theme for every Fury addon: "fury" (also when nothing is saved) or "eso".
function L:GetAllTheme()
    local look = LookSaved()
    if look and look.all == "eso" then return "eso" end
    return "fury"
end

function L:SetAllTheme(theme)
    local look = LookSaved()
    if look then look.all = (theme == "eso") and "eso" or nil end
end

-- One addon's own theme ("fury" or "eso"), or nil when it follows the theme for all.
function L:GetOwnTheme(name)
    local look = LookSaved()
    if look == nil then return nil end
    local own = look.per[name]
    if own == "fury" or own == "eso" then return own end
    return nil
end

function L:SetOwnTheme(name, theme)
    local look = LookSaved()
    if look == nil then return end
    if theme == "fury" or theme == "eso" then look.per[name] = theme else look.per[name] = nil end
end

-- The theme an addon uses: its own, or else the one for all.
function L:ThemeFor(name)
    return L:GetOwnTheme(name) or L:GetAllTheme()
end

------------------------------------------------------------------------------
-- 2026.12.21.21 (Albert: "/fledger does not close guild toolset", then "make it an option both
-- global and per addon"): one window at a time. Saved once per PC in LibFury_Saved.windows:
-- `all` = "close" for every Fury addon (nothing saved = keep the others open, as before),
-- `per[name]` = "close" or "keep" for one addon (none = the same as all). The addon whose main
-- window opens decides. A main window is one that carries the title bar icons (T.TitleIcons).
-- Pop-ups, copy windows and panels over the game never close. Nothing is hooked until one of
-- these is set to "close".
------------------------------------------------------------------------------
local function WindowsSaved()
    local sv = L.sv or LibFury_Saved
    if sv == nil then return nil end
    if sv.windows == nil then sv.windows = {} end
    if sv.windows.per == nil then sv.windows.per = {} end
    return sv.windows
end

function L:GetAllWindows()
    local saved = WindowsSaved()
    if saved and saved.all == "close" then return "close" end
    return "keep"
end

function L:SetAllWindows(value)
    local saved = WindowsSaved()
    if saved == nil then return end
    saved.all = (value == "close") and "close" or nil
    L:WindowHooks()
end

-- One addon's own choice ("close" or "keep"), or nil when it follows the choice for all.
function L:GetOwnWindows(name)
    local saved = WindowsSaved()
    if saved == nil then return nil end
    local own = saved.per[name]
    if own == "close" or own == "keep" then return own end
    return nil
end

function L:SetOwnWindows(name, value)
    local saved = WindowsSaved()
    if saved == nil then return end
    if value == "close" or value == "keep" then saved.per[name] = value else saved.per[name] = nil end
    L:WindowHooks()
end

function L:ClosesOthers(name)
    return (L:GetOwnWindows(name) or L:GetAllWindows()) == "close"
end

L.mains = {}

-- Closes the main windows of the other Fury addons. `win` is the main window that just opened.
-- A window in its own Fury scene (Inventory Toolset, Account Sync, Armory Toolset...) closes by
-- going back to the game; one the game shows as a free window closes with HideTopLevel.
function L:CloseOthers(win)
    local owner = win.furyMainOf
    if owner == nil or not L:ClosesOthers(owner) then return end
    local winIsTop = SCENE_MANAGER.topLevelWindows[win] == true
    for i = 1, #L.mains do
        local other = L.mains[i]
        if other ~= win and other.furyMainOf ~= owner and not other:IsHidden() then
            if SCENE_MANAGER.topLevelWindows[other] == true then
                SCENE_MANAGER:HideTopLevel(other)
            elseif winIsTop then
                -- only a Fury scene is left; a Fury window over a game screen (the bank) stays
                local scene = SCENE_MANAGER:GetCurrentScene()
                local sceneName = scene and scene:GetName() or ""
                if string.sub(sceneName, 1, 4) == "Fury" then SCENE_MANAGER:ShowBaseScene() end
            end
        end
    end
end

-- The two places a Fury main window opens: the game shows a free window (ShowTopLevel), or a
-- Fury scene is shown. Set up once, the first time any addon is set to close the others.
local windowHooks = false
function L:WindowHooks()
    if windowHooks then return end
    local saved = WindowsSaved()
    if saved == nil then return end
    local on = saved.all == "close"
    for _, value in pairs(saved.per) do
        if value == "close" then on = true end
    end
    if not on then return end
    windowHooks = true
    ZO_PostHook(SCENE_MANAGER, "ShowTopLevel", function(_, top)
        if top.furyMainOf then L:CloseOthers(top) end
    end)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, newState)
        if newState ~= SCENE_SHOWN then return end
        if string.sub(scene:GetName(), 1, 4) ~= "Fury" then return end
        for i = 1, #L.mains do
            local main = L.mains[i]
            if not main:IsHidden() and SCENE_MANAGER.topLevelWindows[main] ~= true then
                L:CloseOthers(main)
                return
            end
        end
    end)
end

-- 2026.12.21.24 (Albert: "only the main windows"): a helper window (Start here, a guide, a
-- settings window, a side window of an addon) is not a main window: opening it closes nothing and
-- nothing closes it. T.NotMain(win) from an addon; the library's own helper windows call this.
function L:NotMain(win)
    win.furyHelper = true
    if not win.furyMainOf then return end
    win.furyMainOf = nil
    for i = #L.mains, 1, -1 do
        if L.mains[i] == win then table.remove(L.mains, i) end
    end
end

-- T.TitleIcons marks the window as its addon's main window.
function L:MarkMain(name, win)
    if win.furyHelper or win.furyMainOf then return end   -- 2026.12.21.24: helper windows never count
    win.furyMainOf = name
    L.mains[#L.mains + 1] = win
    L:WindowHooks()
end

function L:New(cfg)
    local A = cfg.addon
    local GLYPH = cfg.icon
    local CHAT = cfg.chat
    local MENU_NAME = cfg.menuName
    local function MenuOpen() cfg.open() end
    local function MenuSettings() cfg.settings() end
    -- LIB 33: an addon that asks for it hides while Stealth mode is on (its windows, chat lines,
    -- alerts and its place in Fury's Command Center). Public code never names those addons.
    local PRIVATE = cfg.private == true
    if PRIVATE then L.private[MENU_NAME] = true end

    local T = {}
    A.Theme = T
    L.themes[#L.themes + 1] = T
    L.all[#L.all + 1] = { name = MENU_NAME, chat = CHAT, glyph = GLYPH, open = MenuOpen,
        settings = cfg.settings and MenuSettings or nil, private = PRIVATE or nil, theme = T }

    -- The start of every control name these helpers make, "FurysGuildToolset" and the like.
    local ADDON_NAME = "Furys" .. (string.gsub(CHAT, " ", ""))

    ------------------------------------------------------------------------------
    -- Palette
    ------------------------------------------------------------------------------
    -- 2026.12.19.05: the theme this addon uses, read once while it loads.
    T.THEME = L:ThemeFor(MENU_NAME)
    T.ESO = T.THEME == "eso"
    local ESO = T.ESO

    T.VOID   = ZO_ColorDef:New("07060E")   -- page, input fields
    T.PANEL  = ZO_ColorDef:New("0F0E1F")   -- window background
    T.STRIPE = ZO_ColorDef:New("16142C")   -- every other row
    T.HOVER  = ZO_ColorDef:New("211D46")   -- row under the mouse
    T.SELECT = ZO_ColorDef:New("2D2566")   -- active tab, chosen row
    T.EDGE   = ZO_ColorDef:New("4A3D99")   -- frame and dividers
    T.GLOW   = ZO_ColorDef:New("1E1A44")   -- top of the title bar
    T.VIOLET = ZO_ColorDef:New("A08CFF")   -- accent
    T.BLUE   = ZO_ColorDef:New("5CC2FF")   -- column headers
    T.TEXT   = ZO_ColorDef:New("ECEAF8")   -- body text
    T.SUB    = ZO_ColorDef:New("B4B0D8")   -- secondary text
    T.MUTED  = ZO_ColorDef:New("8A86B0")   -- hints, notes
    T.GOOD   = ZO_ColorDef:New("5EE6A0")   -- fine, done
    T.WARN   = ZO_ColorDef:New("FFC857")   -- close to a limit
    T.ORANGE = ZO_ColorDef:New("FFA45C")   -- past a limit, action taken (between WARN and BAD)
    T.BAD    = ZO_ColorDef:New("FF6B86")   -- over a limit, failed
    T.GOLD   = ZO_ColorDef:New("F2C94C")   -- gold amounts only


    if ESO then
        -- ESO theme: the game's own colors. The game's text colors come straight from the game;
        -- the rest are dark, warm greys and the game's tan, so nothing is violet or blue.
        local function Game(color) return ZO_ColorDef:New(color:UnpackRGBA()) end
        T.VOID   = ZO_ColorDef:New("000000")
        T.PANEL  = ZO_ColorDef:New("0A0A08")
        T.STRIPE = ZO_ColorDef:New("1F1E18")   -- 2026.12.19.08: was 17160F, too close to the panel to see
        T.HOVER  = ZO_ColorDef:New("2A2820")
        T.SELECT = ZO_ColorDef:New("3B372A")
        T.EDGE   = ZO_ColorDef:New("5B5545")
        T.GLOW   = ZO_ColorDef:New("1A1814")
        T.VIOLET = Game(ZO_SELECTED_TEXT)        -- the accent: lines, the chosen row, the icon
        T.BLUE   = Game(ZO_SELECTED_TEXT)        -- headings
        T.TEXT   = Game(ZO_NORMAL_TEXT)
        T.SUB    = ZO_ColorDef:New("A9A68A")
        T.MUTED  = Game(ZO_DISABLED_TEXT)
        T.GOOD   = Game(ZO_SUCCEEDED_TEXT)
        T.WARN   = ZO_ColorDef:New("E6C35C")
        T.ORANGE = ZO_ColorDef:New("E0893A")
        T.BAD    = Game(ZO_ERROR_COLOR)
        T.GOLD   = ZO_ColorDef:New("E6C35C")
    end

    -- Each color as "RRGGBB", for |c color codes in text: "|c" .. T.HEX.VIOLET .. "text|r".
    T.HEX = {}
    for _, key in ipairs({ "VOID", "PANEL", "STRIPE", "HOVER", "SELECT", "EDGE", "GLOW", "VIOLET", "BLUE",
                           "TEXT", "SUB", "MUTED", "GOOD", "WARN", "ORANGE", "BAD", "GOLD" }) do
        T.HEX[key] = T[key]:ToHex()
    end

    T.TAG = "|c" .. T.HEX.VIOLET              -- chat prefix color

    -- The same colors as plain { r, g, b } lists, for code that keeps its colors that way.
    T.RGB = {}
    for _, key in ipairs({ "VOID", "PANEL", "STRIPE", "HOVER", "SELECT", "EDGE", "GLOW", "VIOLET", "BLUE",
                           "TEXT", "SUB", "MUTED", "GOOD", "WARN", "ORANGE", "BAD", "GOLD" }) do
        local r, g, b = T[key]:UnpackRGB()
        T.RGB[key] = { r, g, b }
    end

    ------------------------------------------------------------------------------
    -- Which version of the library this is (LibFury.LIB, the same number as its AddOnVersion).
    ------------------------------------------------------------------------------
    T.LIB = L.LIB

    ------------------------------------------------------------------------------
    -- Stealth mode (LIB 33), the same in every addon. All of it does nothing while Stealth is off.
    --   T.Stealth()          true while Stealth mode is on
    --   T.HiddenAccount(n)   true when `n` (an @name, or text that starts with one) is hidden now
    --   T.Account(n)         `n`, or "Hidden" while it is hidden
    --   T.Scrub(text)        text with every hidden account and character written as "Hidden"
    --   T.Secret(text)       `text`, or the mask while gold amounts are hidden (for gold written
    --                        without T.Gold)
    --   T.OnStealth(fn)      fn(on) runs each time Stealth mode is turned on or off
    ------------------------------------------------------------------------------
    T.PRIVATE = PRIVATE
    function T.Stealth() return L:IsStealth() end
    function T.HiddenAccount(name) return L:IsHiddenAccount(name) end
    function T.Account(name)
        if L:IsHiddenAccount(name) then return L.HIDDEN end
        return name
    end
    function T.Scrub(text) return L:Scrub(text) end
    function T.Secret(text)
        if L:HidesGold() then return L.MASK_TEXT end
        return text
    end
    function T.OnStealth(fn) L:OnStealth(fn) end

    ------------------------------------------------------------------------------
    -- Chat: every line an addon prints starts with its name in violet, "[Guild Toolset] text".
    ------------------------------------------------------------------------------
    -- 2026.12.11.04: Chat messages levels. A line with a `kind` ("imp" for important, "minor") follows
    -- the player's level for its feature, then for this addon, then for all Fury addons
    -- (All / Important only / None). A line without a kind (the answer to a command you typed or a
    -- button you clicked) always shows. With "Important notices as pop-ups" on, an important line
    -- also shows as a small pop-up. `feature` is a short id the addon picks ("food", "bank").
    -- kind "alert" is an important line that the addon already shows on screen itself (no pop-up).
    function T.ChatLevel(feature)
        return L:ChatLevel(CHAT, feature)
    end

    function T.ChatShows(feature, kind)
        if not kind then return true end
        local level = L:ChatLevel(CHAT, feature)
        if level == "none" then return false end
        if level == "imp" then return kind ~= "minor" end
        return true
    end

    -- 2026.12.11.05: an important notice as a pop-up. In combat it waits until the fight ends;
    -- several held in one fight show as the newest, with "and N more" under it.
    local held = {}
    local HELD_EVENT = ADDON_NAME .. "FuryHeldNotices"

    local function ShowHeld()
        EVENT_MANAGER:UnregisterForEvent(HELD_EVENT, EVENT_PLAYER_COMBAT_STATE)
        local count = #held
        if count == 0 then return end
        local last = held[count]
        held = {}
        local sub = last.name
        if count > 1 then sub = string.format(GetString(SI_LIBFURY_NAME_AND_N_MORE), sub, count - 1) end
        T.Alert(last.text, "warn", 6000, sub)
    end

    function T.Notice(text, name)
        if not IsUnitInCombat("player") then
            T.Alert(text, "warn", 6000, name)
            return
        end
        held[#held + 1] = { text = text, name = name }
        EVENT_MANAGER:RegisterForEvent(HELD_EVENT, EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
            if not inCombat then ShowHeld() end
        end)
    end

    -- A line under another name (the Guild Crier inside the Guild Toolset).
    function T.ChatAs(name, text, feature, kind)
        if PRIVATE and L:IsStealth() then return end   -- LIB 33: quiet in Stealth mode
        text = L:Scrub(text)
        if kind == "imp" and L:ChatPopups() then T.Notice(text, name) end
        if not T.ChatShows(feature, kind) then return end
        CHAT_ROUTER:AddSystemMessage(T.TAG .. "[" .. name .. "]|r " .. text)
    end

    function T.Chat(text, feature, kind)
        T.ChatAs(CHAT, text, feature, kind)
    end

    -- The one-time welcome line. `saved` is the addon's saved table and `field` the flag in it that
    -- remembers the line was shown. Returns true the one time it prints. (A minor line.)
    function T.Welcome(saved, field, text)
        if saved[field] then return false end
        saved[field] = true
        -- 2026.12.21: several new addons in one login share one line (LibFury:QueueWelcome)
        L:QueueWelcome(T, MENU_NAME, text)
        return true
    end

    -- Settings for the levels. T.ChatOptions() gives the "Chat messages" box (a header that T.Boxes
    -- turns into a box); T.ChatLines(feature) gives one feature's "Chat lines" drop-down, for that
    -- feature's own box. Both save in LibFury_Saved, once per PC.
    local LEVEL_NAMES = { GetString(SI_BUFFS_OPTIONS_ALL_ENABLED), GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) }
    local LEVEL_IDS = { "all", "imp", "none" }

    function T.ChatOptions()
        return {
            { type = "header", name = GetString(SI_LIBFURY_CHAT_MESSAGES), tip = GetString(SI_LIBFURY_WHICH_CHAT_LINES_FURY_S_ADDONS) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = LEVEL_NAMES, choicesValues = LEVEL_IDS,
              getFunc = function() return L:GetChatLevel() end,
              setFunc = function(v) L:SetChatLevel(nil, nil, v) end,
              tooltip = GetString(SI_LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE) },
            { type = "dropdown", name = CHAT, choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), GetString(SI_BUFFS_OPTIONS_ALL_ENABLED), GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) },
              choicesValues = { "same", "all", "imp", "none" },
              getFunc = function() return L:GetChatLevel(CHAT) or "same" end,
              setFunc = function(v) L:SetChatLevel(CHAT, nil, v) end,
              tooltip = string.format(GetString(SI_LIBFURY_ONLY_ADDON_SAME_AS_ALL_ADDONS), MENU_NAME) },
            { type = "checkbox", name = GetString(SI_LIBFURY_IMPORTANT_NOTICES_AS_POP_UPS),
              getFunc = function() return L:ChatPopups() end,
              setFunc = function(v) L:SetChatPopups(v) end,
              tooltip = GetString(SI_LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE_2) },
            { type = "description", text = GetString(SI_LIBFURY_ANSWERS_TO_A_COMMAND_YOU_TYPE) },
        }
    end

    -- 2026.12.19.05: the "Theme" box, the same in every Fury addon (made like the Chat messages box):
    -- one drop-down for all Fury addons and one for this addon only. A change asks to reload the UI,
    -- because a theme is read while an addon loads.
    local function AskReload()
        T.Confirm(GetString(SI_LIBFURY_THEME_RELOAD_TITLE), GetString(SI_LIBFURY_THEME_RELOAD_TEXT),
            GetString(SI_LIBFURY_THEME_RELOAD_NOW), function() ReloadUI("ingame") end)
    end

    function T.ThemeOptions()
        local names = { GetString(SI_LIBFURY_THEME_FURY), GetString(SI_LIBFURY_THEME_ESO) }
        local winNames = { GetString(SI_LIBFURY_WINDOWS_KEEP), GetString(SI_LIBFURY_WINDOWS_CLOSE) }
        return {
            { type = "header", name = GetString(SI_LIBFURY_THEME), tip = GetString(SI_LIBFURY_THEME_TIP) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = names, choicesValues = { "fury", "eso" },
              getFunc = function() return L:GetAllTheme() end,
              setFunc = function(v)
                  if v == L:GetAllTheme() then return end
                  L:SetAllTheme(v)
                  AskReload()
              end,
              tooltip = GetString(SI_LIBFURY_THEME_ALL_TIP) },
            { type = "dropdown", name = CHAT,
              choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), names[1], names[2] },
              choicesValues = { "same", "fury", "eso" },
              getFunc = function() return L:GetOwnTheme(MENU_NAME) or "same" end,
              setFunc = function(v)
                  if v == (L:GetOwnTheme(MENU_NAME) or "same") then return end
                  L:SetOwnTheme(MENU_NAME, v)
                  AskReload()
              end,
              tooltip = string.format(GetString(SI_LIBFURY_ONLY_ADDON_SAME_AS_ALL_ADDONS), MENU_NAME) },
            { type = "description", text = GetString(SI_LIBFURY_THEME_NOTE) },
            -- 2026.12.21.21: the "One window at a time" box comes with the Theme box, so every
            -- Fury addon has it without a change of its own.
            { type = "header", name = GetString(SI_LIBFURY_WINDOWS), tip = GetString(SI_LIBFURY_WINDOWS_TIP) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = winNames, choicesValues = { "keep", "close" },
              getFunc = function() return L:GetAllWindows() end,
              setFunc = function(v) L:SetAllWindows(v) end,
              tooltip = GetString(SI_LIBFURY_WINDOWS_ALL_TIP) },
            { type = "dropdown", name = CHAT,
              choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), winNames[1], winNames[2] },
              choicesValues = { "same", "keep", "close" },
              getFunc = function() return L:GetOwnWindows(MENU_NAME) or "same" end,
              setFunc = function(v) L:SetOwnWindows(MENU_NAME, v) end,
              tooltip = string.format(GetString(SI_LIBFURY_ONLY_ADDON_SAME_AS_ALL_ADDONS), MENU_NAME) },
            { type = "description", text = GetString(SI_LIBFURY_WINDOWS_NOTE) },
        }
    end

    function T.ChatLines(feature, tip)
        return { type = "dropdown", name = GetString(SI_LIBFURY_CHAT_LINES),
            choices = { string.format(GetString(SI_LIBFURY_SAME_AS_ADDON), CHAT), GetString(SI_BUFFS_OPTIONS_ALL_ENABLED), GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) },
            choicesValues = { "same", "all", "imp", "none" },
            getFunc = function() return L:GetChatLevel(CHAT, feature) or "same" end,
            setFunc = function(v) L:SetChatLevel(CHAT, feature, v) end,
            tooltip = (tip and (tip .. "\n\n") or "") .. string.format(GetString(SI_LIBFURY_SAME_AS_ADDON_FOLLOWS_THE_CHAT), CHAT) }
    end

    -- Slash commands (LIB 40). `long` is the addon's own command ("/furygt"): no other addon
    -- uses it, so it is always set. Each short one ("/gt") is only set when no other addon has
    -- taken it already, so this addon never takes a command away from another one.
    function T.Slash(fn, long, ...)
        SLASH_COMMANDS[long] = fn
        for i = 1, select("#", ...) do
            local short = select(i, ...)
            if SLASH_COMMANDS[short] == nil then SLASH_COMMANDS[short] = fn end
        end
    end

    -- 2026.12.21.10 (Albert "go" on the one-product review, B2): the same words after every Fury
    -- command: settings, start, help, move. An addon calls T.SlashWord for a word it doesn't
    -- know itself: `if T.SlashWord(word) then return end`. "move" opens Move my windows;
    -- "settings", "options" and "config" open the addon's settings (cfg.settings). Returns true
    -- when it did something.
    function T.SlashWord(word)
        word = zo_strlower(zo_strtrim(word or ""))
        if word == "move" then
            T.StartMoving()
            return true
        end
        if (word == "settings" or word == "options" or word == "config") and cfg.settings then
            cfg.settings()
            return true
        end
        return false
    end

    -- The help lines for those words, worded the same in every addon. `command` is the addon's
    -- command ("/farmory"); then the words to list: "open", "start", "settings", "move", "help".
    local SLASH_LINES = { open = SI_LIBFURY_SLASH_OPEN, start = SI_LIBFURY_SLASH_START, settings = SI_LIBFURY_SLASH_SETTINGS,
                          move = SI_LIBFURY_SLASH_MOVE, help = SI_LIBFURY_SLASH_HELP }
    function T.SlashHelp(command, ...)
        for i = 1, select("#", ...) do
            local id = SLASH_LINES[select(i, ...)]
            if id then T.Chat(string.format(GetString(id), command)) end
        end
    end

    -- Saved settings, the standard way: call it in the addon's EVENT_ADD_ON_LOADED (never before) with
    -- the name from the manifest's ## SavedVariables line. One set for the whole PC, as before.
    -- Builds up to November 2026 kept their settings at the top of the file: they are moved into
    -- place the first time, so nothing is lost. The second result is true on a brand-new install.
    function T.SavedVars(svName)
        local old = _G[svName]
        local newInstall = old == nil or next(old) == nil
        local saved = ZO_SavedVars:NewAccountWide(svName, 1, nil, nil, nil, "$AllAccounts")
        if old then
            for key, value in pairs(old) do
                if key ~= "Default" then
                    if key == "version" then saved.dataVersion = value else saved[key] = value end
                    old[key] = nil
                end
            end
        end
        T.saved = saved
        return saved, newInstall
    end

    -- For an addon that makes its saved settings another way: hands them to these helpers, which keep
    -- the "Command Center isn't installed" panel's "Don't show again" in them (LIB 19).
    function T.UseSaved(saved)
        T.saved = saved
    end

    ------------------------------------------------------------------------------
    -- Confirm pop-up: a title, a text, a button that does it and Cancel. Nothing that reloads the
    -- UI, logs out or can't be undone runs without one. `yes` is the text on the first button
    -- (default "Confirm"); onNo is optional and runs on Cancel. LIB 21: drawn in Fury Night colors,
    -- Enter answers yes and Esc cancels; kind "danger" paints the yes button red (kick, delete).
    -- In gamepad mode the game's own pop-up is used, as before.
    ------------------------------------------------------------------------------
    local confirmNames, confirmCount = {}, 0
    local CONFIRM_PREFIX = "FURY_" .. string.upper((string.gsub(CHAT, " ", ""))) .. "_CONFIRM"
    local CONFIRM_W, CONFIRM_PAD = 460, 20

    local function ConfirmYes(dialog)
        dialog.data.onYes()
    end
    local function ConfirmNo(dialog)
        if dialog.data.onNo then dialog.data.onNo() end
    end

    local function GameConfirm(title, text, yes, onYes, onNo)
        local name = confirmNames[yes]
        if not name then
            -- one dialog per button text, made the first time it is needed
            confirmCount = confirmCount + 1
            name = CONFIRM_PREFIX .. confirmCount
            confirmNames[yes] = name
            ZO_Dialogs_RegisterCustomDialog(name, {
                gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
                title = { text = "<<1>>" },
                mainText = { text = "<<1>>" },
                buttons = {
                    { text = yes, callback = ConfirmYes },
                    { text = SI_DIALOG_CANCEL, callback = ConfirmNo },
                },
            })
        end
        ZO_Dialogs_ShowDialog(name, { onYes = onYes, onNo = onNo }, {
            titleParams = { title },
            mainTextParams = { text },
        })
    end

    local confirm   -- the window, made the first time it is needed

    -- 2026.12.12.08 (Albert: a pop-up that came up by itself at login had no mouse pointer, and the
    -- pointer key did nothing because the pop-up holds the keyboard for Enter and Esc): while a
    -- pop-up is open, the pointer is put back whenever something else turned it off.
    local CONFIRM_CURSOR = ADDON_NAME .. "ConfirmCursor"
    local function ConfirmCursorOn()
        if not IsGameCameraUIModeActive() then SetGameCameraUIMode(true) end
    end
    local function ConfirmKeepCursor(on)
        EVENT_MANAGER:UnregisterForUpdate(CONFIRM_CURSOR)
        if not on then return end
        ConfirmCursorOn()
        EVENT_MANAGER:RegisterForUpdate(CONFIRM_CURSOR, 250, ConfirmCursorOn)
    end

    local function ConfirmAnswer(isYes)
        local job = confirm.job
        confirm.job = nil
        ConfirmKeepCursor(false)
        confirm.win:SetHidden(true)
        T.HideTip()
        if not job then return end
        if isYes then job.onYes() elseif job.onNo then job.onNo() end
        -- 2026.12.12.02 (Albert: the cursor stayed up after a pop-up): T.Confirm turns the cursor on
        -- itself, so it puts it away again, unless a window or a menu screen is open.
        T.BackToGame()
    end

    local function ConfirmWindow()
        if confirm then return confirm end
        local name = ADDON_NAME .. "FuryConfirm"
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        -- 2026.12.16.01: the game's pop-up layer (medium, level 20, like ZO_Dialogs), over the Fury
        -- windows and under the game's menus and tooltips.
        win:SetDrawTier(T.POPUP_TIER)
        win:SetDrawLevel(T.POPUP_LEVEL)
        win:SetDrawLayer(DL_OVERLAY)
        win:SetMouseEnabled(true)
        win:SetClampedToScreen(true)
        win:SetWidth(CONFIRM_W)
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -80)
        win:SetHidden(true)
        local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_BACKGROUND, 0)
        edge:SetAnchorFill(win)
        local fill = T.Rect(name .. "Fill", win, T.PANEL, DL_BACKGROUND, 1)
        fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
        local line = T.Rect(name .. "Line", win, T.VIOLET, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
        line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
        line:SetHeight(2)

        local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
        title:SetFont(T.FONT_SECTION)
        title:SetWidth(CONFIRM_W - 2 * CONFIRM_PAD)
        T.Paint(title, T.TEXT)
        title:SetAnchor(TOPLEFT, win, TOPLEFT, CONFIRM_PAD, 16)
        local text = WINDOW_MANAGER:CreateControl(name .. "Text", win, CT_LABEL)
        text:SetFont(T.FONT_BODY)
        text:SetWidth(CONFIRM_W - 2 * CONFIRM_PAD)
        T.Paint(text, T.SUB)
        text:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 10)

        local yes = T.Button(name .. "Yes", win, "", function() ConfirmAnswer(true) end, GetString(SI_LIBFURY_DO_IT_ENTER), "main")
        yes:SetDimensions(150, 30)
        yes:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -CONFIRM_PAD, -16)
        local no = T.Button(name .. "No", win, GetString(SI_DIALOG_CANCEL), function() ConfirmAnswer(false) end,
            GetString(SI_LIBFURY_CANCEL_AND_CHANGE_NOTHING_ESC))
        no:SetDimensions(120, 30)
        no:SetAnchor(RIGHT, yes, LEFT, -10, 0)

        -- Enter and Esc: an invisible text box holds the keyboard while the pop-up is open.
        local keys = WINDOW_MANAGER:CreateControl(name .. "Keys", win, CT_EDITBOX)
        keys:SetFont(T.FONT_BODY)
        keys:SetDimensions(1, 1)
        keys:SetAlpha(0)
        keys:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
        keys:SetHandler("OnEnter", function() ConfirmAnswer(true) end)
        keys:SetHandler("OnEscape", function() ConfirmAnswer(false) end)
        keys:SetHandler("OnTextChanged", function(self) if self:GetText() ~= "" then self:SetText("") end end)
        win:SetHandler("OnMouseUp", function() keys:TakeFocus() end)

        confirm = { win = win, title = title, text = text, yes = yes, no = no, keys = keys }
        T.FadeIn(win)
        return confirm
    end

    -- LIB 40: a question that comes up by itself in a fight (you are not in cursor mode) waits for
    -- the end of the fight, so it never takes the mouse and keyboard away mid-fight. One that you
    -- asked for with a click shows at once, as before. A newer waiting question replaces an older one.
    local CONFIRM_WAIT = ADDON_NAME .. "ConfirmWait"
    local confirmWaiting = nil
    local function ConfirmAfterFight(_, inCombat)
        if inCombat or not confirmWaiting then return end
        EVENT_MANAGER:UnregisterForEvent(CONFIRM_WAIT, EVENT_PLAYER_COMBAT_STATE)
        local w = confirmWaiting
        confirmWaiting = nil
        T.Confirm(w.title, w.text, w.yes, w.onYes, w.onNo, w.kind)
    end

    -- True while a Fury pop-up waits for an answer (2026.12.12.08). Only added.
    function T.ConfirmOpen()
        return confirm ~= nil and confirm.job ~= nil
    end

    function T.Confirm(title, text, yes, onYes, onNo, kind)
        yes = yes or GetString(SI_DIALOG_CONFIRM)
        if IsUnitInCombat("player") and not IsGameCameraUIModeActive() then
            if confirmWaiting then
                if confirmWaiting.onNo then confirmWaiting.onNo() end
            else
                EVENT_MANAGER:RegisterForEvent(CONFIRM_WAIT, EVENT_PLAYER_COMBAT_STATE, ConfirmAfterFight)
            end
            confirmWaiting = { title = title, text = text, yes = yes, onYes = onYes, onNo = onNo, kind = kind }
            return
        end
        if IsInGamepadPreferredMode() then
            GameConfirm(title, text, yes, onYes, onNo)
            return
        end
        local c = ConfirmWindow()
        if c.job and c.job.onNo then c.job.onNo() end   -- a newer question replaces an open one
        c.job = { onYes = onYes, onNo = onNo }
        c.title:SetText(title)
        c.text:SetText(L:Scrub(text))
        c.yes:SetText(yes)
        T.SkinButton(c.yes, kind == "danger" and "danger" or "main")
        -- 2026.12.17.06 (Albert: an info pop-up showed Cancel next to Got it): kind "info" is a
        -- message with one button; Esc closes it too. Only added: every other kind is as before.
        c.no:SetHidden(kind == "info")
        c.win:SetHeight(16 + c.title:GetTextHeight() + 10 + c.text:GetTextHeight() + 22 + 30 + 16)
        c.win:SetHidden(false)
        ConfirmKeepCursor(true)
        c.keys:TakeFocus()
    end

    ------------------------------------------------------------------------------
    -- Fonts (ESO's own faces only)
    ------------------------------------------------------------------------------
    T.FONT_TITLE   = L.FONT_26_THICK
    T.FONT_SECTION = L.FONT_22_THICK
    T.FONT_FLOAT   = "$(ANTIQUE_FONT)|22|outline"          -- text drawn over the game world
    -- LIB 27: Prose Antique on all window text (look "E"). Numbers drawn over the game world keep
    -- the game's own number font.
    T.FONT_HEADER  = "$(ANTIQUE_FONT)|19|soft-shadow-thick"
    T.FONT_BODY    = L.FONT_18
    T.FONT_NUMBER  = L.FONT_24_THICK
    T.FONT_BOLD    = L.FONT_18_THICK
    T.FONT_SMALL   = L.FONT_15 -- notes, hover tips
    T.FONT_ALERT   = "$(ANTIQUE_FONT)|40|outline"          -- the one big line of an alert
    -- LIB 32 (Albert: the Start button's text looked blurry): a light button has dark text, and a
    -- shadow under dark letters on a light fill smears them, so light buttons draw it with none.
    T.FONT_BUTTON_LIGHT = L.FONT_18_PLAIN
    -- The same at another size, for buttons that grow (the raffle draw show): light = no shadow.
    function T.ButtonFont(size, light)
        size = math.max(math.floor((size or 18) + 0.5), 12)
        if light then return string.format("$(ANTIQUE_FONT)|%d", size) end
        return string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", size)
    end

    -- 2026.12.19.05: the ESO theme writes with the game's own fonts (the game's body and bold
    -- faces) in place of Prose Antique.
    if ESO then
        T.FONT_TITLE   = "$(BOLD_FONT)|26|soft-shadow-thick"
        T.FONT_SECTION = "$(BOLD_FONT)|22|soft-shadow-thick"
        T.FONT_FLOAT   = "$(BOLD_FONT)|22|outline"
        T.FONT_HEADER  = "$(BOLD_FONT)|18|soft-shadow-thick"
        T.FONT_BODY    = "$(MEDIUM_FONT)|17|soft-shadow-thin"
        T.FONT_NUMBER  = "$(BOLD_FONT)|22|soft-shadow-thick"
        T.FONT_BOLD    = "$(BOLD_FONT)|17|soft-shadow-thick"
        T.FONT_SMALL   = "$(MEDIUM_FONT)|15|soft-shadow-thin"
        T.FONT_ALERT   = "$(BOLD_FONT)|36|outline"
        T.FONT_BUTTON_LIGHT = "$(BOLD_FONT)|17"
        function T.ButtonFont(size, light)
            size = math.max(math.floor((size or 18) + 0.5), 12)
            if light then return string.format("$(BOLD_FONT)|%d", size) end
            return string.format("$(BOLD_FONT)|%d|soft-shadow-thick", size)
        end
    end

    -- A font written with Prose Antique, in this addon's theme: as it is in Fury's theme; in the ESO
    -- theme the game's bold face (thick shadow or outline) or body face (the rest).
    function T.Font(font)
        if not ESO or type(font) ~= "string" then return font end
        local face = (string.find(font, "thick", 1, true) or string.find(font, "outline", 1, true))
            and "$(BOLD_FONT)" or "$(MEDIUM_FONT)"
        return (string.gsub(font, "%$%(ANTIQUE_FONT%)", face))
    end

    -- 2026.12.21: the ESO theme for controls an addon made in XML (labels, text boxes, lines).
    -- Fury's theme keeps the XML look. xmlLook = { { controlName, font, colorKey }, ... } is done
    -- once the addon has loaded; rowLook[template] = { { childName, font, colorKey }, ... } is done
    -- by the returned function, once per row made from that template. look is optional: an
    -- addon's own function(control, font, colorKey, alpha) in place of the plain one.
    function T.ThemeXml(addonName, xmlLook, rowLook, look)
        look = look or function(control, font, color)
            if not control then return end
            if font then control:SetFont(T.Font(font)) end
            if color then control:SetColor(T[color]:UnpackRGBA()) end
        end
        if ESO then
            local tag = addonName .. "Theme"
            EVENT_MANAGER:RegisterForEvent(tag, EVENT_ADD_ON_LOADED, function(_, name)
                if name ~= addonName then return end
                EVENT_MANAGER:UnregisterForEvent(tag, EVENT_ADD_ON_LOADED)
                for _, s in ipairs(xmlLook) do look(_G[s[1]], s[2], s[3]) end
            end)
        end
        return function(row, template)
            if not ESO or row.furyThemed then return end
            row.furyThemed = true
            for _, s in ipairs(rowLook[template] or {}) do look(row:GetNamedChild(s[1]), s[2], s[3], s[4]) end
        end
    end

    local TITLE_BAR_SMALL = 36   -- small windows (pickers, export, pop-ups)

    local TITLE_BAR = 46   -- height of the glow behind the title; the accent line sits under it

    ------------------------------------------------------------------------------
    -- Helpers
    ------------------------------------------------------------------------------
    local function Paint(control, color)
        control:SetColor(color:UnpackRGBA())
    end
    T.Paint = Paint

    -- Plain colored rectangle (a texture with no file draws as a solid block).
    function T.Rect(name, parent, color, layer, level)
        local t = WINDOW_MANAGER:CreateControl(name, parent, CT_TEXTURE)
        t:SetDrawLayer(layer or DL_BACKGROUND)
        t:SetDrawLevel(level or 1)
        Paint(t, color)
        return t
    end

    -- Vertical fade from one color to another on a texture.
    function T.Fade(texture, top, bottom)
        local r1, g1, b1, a1 = top:UnpackRGBA()
        local r2, g2, b2, a2 = bottom:UnpackRGBA()
        texture:SetColor(1, 1, 1, 1)
        texture:SetVertexColors(VERTEX_POINTS_TOPLEFT, r1, g1, b1, a1)
        texture:SetVertexColors(VERTEX_POINTS_TOPRIGHT, r1, g1, b1, a1)
        texture:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, r2, g2, b2, a2)
        texture:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, r2, g2, b2, a2)
    end

    -- LIB 27: a color with its own alpha at each corner of a texture (tl, tr, bl, br: 0 to 1).
    local function Corners(texture, color, tl, tr, bl, br)
        local r, g, b = color:UnpackRGB()
        texture:SetColor(1, 1, 1, 1)
        texture:SetVertexColors(VERTEX_POINTS_TOPLEFT, r, g, b, tl)
        texture:SetVertexColors(VERTEX_POINTS_TOPRIGHT, r, g, b, tr)
        texture:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, r, g, b, bl)
        texture:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, r, g, b, br)
    end
    T.Corners = Corners

    -- A line that is `color` at its left end and fades out to the right (page titles, row lights).
    function T.FadeRight(texture, color, alpha)
        Corners(texture, color, alpha or 1, 0, alpha or 1, 0)
    end

    ------------------------------------------------------------------------------
    -- The window background (LIB 27, look "E"): no frame line. The panel color fades out into the
    -- game over its last pixels on every side, and a worn, grainy texture of our own lies over it.
    -- It reaches SOFT_OUT pixels past the window and is solid from SOFT_IN pixels inside it.
    ------------------------------------------------------------------------------
    -- LIB 40: one copy of the window texture, in the library (each addon carried its own before).
    local WORN = "LibFury/Art/Worn.dds"
    local SOFT_OUT, SOFT_IN = 14, 18
    T.PANEL_ALPHA = 0.97

    function T.SoftBack(win)
        local name = win:GetName() .. "ThemeSoft"
        -- 2026.12.19.05: the ESO theme uses the game's own window backdrop.
        if ESO then
            -- 2026.12.19.07: a dark fill under it, because the game's backdrop alone lets windows
            -- behind show through (Albert: another addon's text read through the Trader window).
            local fill = WINDOW_MANAGER:CreateControl(name .. "Fill", win, CT_TEXTURE)
            fill:SetDrawLayer(DL_BACKGROUND)
            fill:SetDrawLevel(0)
            fill:SetAnchor(TOPLEFT, win, TOPLEFT, 4, 4)
            fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -4, -4)
            local pr, pg, pb = T.PANEL:UnpackRGB()
            fill:SetColor(pr, pg, pb, T.PANEL_ALPHA or 0.97)
            local back = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Game", win, "ZO_DefaultBackdrop")
            back:SetDrawLayer(DL_BACKGROUND)
            back:SetDrawLevel(1)
            -- 2026.12.20.03 (Voracity): the backdrop's dark middle lay over item icons and other
            -- pictures in the window and made them look faded. The dark fill above already does
            -- that job, so only the game's frame is kept.
            back:SetCenterColor(0, 0, 0, 0)
            return
        end
        local a = T.PANEL_ALPHA
        local function Piece(key, level)
            local t = WINDOW_MANAGER:CreateControl(name .. key, win, CT_TEXTURE)
            t:SetDrawLayer(DL_BACKGROUND)
            t:SetDrawLevel(level or 0)
            return t
        end
        local mid = Piece("Mid")
        mid:SetAnchor(TOPLEFT, win, TOPLEFT, SOFT_IN, SOFT_IN)
        mid:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SOFT_IN, -SOFT_IN)
        local pr, pg, pb = T.PANEL:UnpackRGB()
        mid:SetColor(pr, pg, pb, a)
        -- The four sides: solid at the middle piece, nothing at the outer edge.
        local top = Piece("Top")
        top:SetAnchor(TOPLEFT, win, TOPLEFT, SOFT_IN, -SOFT_OUT)
        top:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -SOFT_IN, SOFT_IN)
        Corners(top, T.PANEL, 0, 0, a, a)
        local bottom = Piece("Bottom")
        bottom:SetAnchor(TOPLEFT, win, BOTTOMLEFT, SOFT_IN, -SOFT_IN)
        bottom:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SOFT_IN, SOFT_OUT)
        Corners(bottom, T.PANEL, a, a, 0, 0)
        local left = Piece("Left")
        left:SetAnchor(TOPLEFT, win, TOPLEFT, -SOFT_OUT, SOFT_IN)
        left:SetAnchor(BOTTOMRIGHT, win, BOTTOMLEFT, SOFT_IN, -SOFT_IN)
        Corners(left, T.PANEL, 0, a, 0, a)
        local right = Piece("Right")
        right:SetAnchor(TOPLEFT, win, TOPRIGHT, -SOFT_IN, SOFT_IN)
        right:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, SOFT_OUT, -SOFT_IN)
        Corners(right, T.PANEL, a, 0, a, 0)
        -- The four corners: solid only at the corner that touches the middle piece.
        local tl = Piece("TL")
        tl:SetAnchor(TOPLEFT, win, TOPLEFT, -SOFT_OUT, -SOFT_OUT)
        tl:SetAnchor(BOTTOMRIGHT, win, TOPLEFT, SOFT_IN, SOFT_IN)
        Corners(tl, T.PANEL, 0, 0, 0, a)
        local tr = Piece("TR")
        tr:SetAnchor(TOPLEFT, win, TOPRIGHT, -SOFT_IN, -SOFT_OUT)
        tr:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, SOFT_OUT, SOFT_IN)
        Corners(tr, T.PANEL, 0, 0, a, 0)
        local bl = Piece("BL")
        bl:SetAnchor(TOPLEFT, win, BOTTOMLEFT, -SOFT_OUT, -SOFT_IN)
        bl:SetAnchor(BOTTOMRIGHT, win, BOTTOMLEFT, SOFT_IN, SOFT_OUT)
        Corners(bl, T.PANEL, 0, a, 0, 0)
        local br = Piece("BR")
        br:SetAnchor(TOPLEFT, win, BOTTOMRIGHT, -SOFT_IN, -SOFT_IN)
        br:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, SOFT_OUT, SOFT_OUT)
        Corners(br, T.PANEL, a, 0, 0, 0)
        -- The wear: our own picture (Art/Worn.dds), light violet scuffs and grain that fade out at
        -- its own edges, so it needs no fading here.
        local worn = Piece("Worn", 1)
        worn:SetTexture(WORN)
        worn:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
        worn:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 0, 0)
    end

    ------------------------------------------------------------------------------
    -- Buttons (LIB 21): flat Fury Night buttons in place of the game's stone ones. kind:
    --   "normal"  dark with an indigo edge, lavender text (most buttons)
    --   "main"    violet with dark text (the one thing a window is for: Yes, Start, Send)
    --   "danger"  dark red edge and text (kick, delete, blacklist)
    -- They light up under the mouse. Works on any CT_BUTTON with text, ZO_DefaultButton included.
    ------------------------------------------------------------------------------
    -- LIB 27 (look "E"): the fill runs from a lighter top to a darker bottom, the edge is faint
    -- and brightens under the mouse.
    local function C(hex) return ZO_ColorDef:New(hex) end
    T.BUTTON = {
        normal = { top = C("352E78"), bottom = C("131028"), topOn = C("463C9A"), bottomOn = C("1B1740"),
                   edge = ZO_ColorDef:New(0.29, 0.24, 0.60, 0.55), edgeOn = ZO_ColorDef:New(0.63, 0.55, 1, 0.8),
                   text = ZO_ColorDef:New("D9D2FF"), textOn = T.TEXT },
        main   = { top = C("B9A9FF"), bottom = C("7D69DC"), topOn = C("CFC3FF"), bottomOn = C("9280EA"),
                   edge = T.VIOLET, edgeOn = ZO_ColorDef:New("CFC3FF"), text = T.PANEL, textOn = T.VOID,
                   font = T.FONT_BUTTON_LIGHT },
        danger = { top = C("3A1830"), bottom = C("1F0F1C"), topOn = C("4D1E3D"), bottomOn = C("2B1426"),
                   edge = ZO_ColorDef:New(0.48, 0.20, 0.27, 0.7), edgeOn = T.BAD, text = T.BAD, textOn = ZO_ColorDef:New("FFA3B5") },
    }

    local function LightButton(button, on)
        local skin = button.furySkin
        -- LIB 31: a skinned edit box marks itself with furySkin = true (no button skin to light).
        if type(skin) ~= "table" then return end
        local style = skin.style
        if button:GetState() == BSTATE_DISABLED then on = false end
        T.Fade(skin.fill, on and style.topOn or style.top, on and style.bottomOn or style.bottom)
        skin.edge:SetColor((on and style.edgeOn or style.edge):UnpackRGBA())
    end
    T.LightButton = LightButton

    ------------------------------------------------------------------------------
    -- LIB 2026.12.19.04 (Albert's Russian test: "Сохранить но", "Переименова"): text wider than
    -- the room it has gets a smaller size of the same font, down to 13, instead of being cut
    -- off. Longer words in other languages are the usual cause. Text that fits is not touched,
    -- so English looks the same as before.
    --   T.FitFont(control, font, room): a label or a button; font is its normal font; room in
    --   UI units. Sets the font that fits and returns it.
    -- Every Fury button (T.Button, T.SkinButton) fits its text by itself: when its text or width
    -- changes and each time it shows. Nothing that was here changed (only added).
    ------------------------------------------------------------------------------
    local FIT_MIN = 13
    local function TextWidth(label, text)
        return label:GetStringWidth(text) / GetUIGlobalScale()
    end
    function T.FitFont(control, font, room)
        local label = control.GetLabelControl and control:GetLabelControl() or control
        control:SetFont(font)
        local text = label:GetText()
        if not room or room <= 0 or text == "" or TextWidth(label, text) <= room then return font end
        local face, size, rest = string.match(font, "^(.-)|(%d+)(.*)$")
        size = tonumber(size)
        if not size then return font end
        local fitted = font
        while size > FIT_MIN do
            size = size - 1
            fitted = face .. "|" .. size .. rest
            control:SetFont(fitted)
            if TextWidth(label, text) <= room then break end
        end
        return fitted
    end

    local function FitButton(button)
        local skin = button.furySkin
        if skin and skin.style then
            T.FitFont(button, skin.style.font or T.FONT_BODY, button:GetWidth() - 10)
        end
    end

    -- Wraps the button's own SetText, SetWidth and SetDimensions so it fits again after each
    -- (the game does the same for its font-adjusting labels: label.SetText = ...).
    local function WatchFit(button)
        for _, method in ipairs({ "SetText", "SetWidth", "SetDimensions" }) do
            local original = button[method]
            button[method] = function(self, ...)
                original(self, ...)
                FitButton(self)
            end
        end
        button:SetHandler("OnEffectivelyShown", FitButton, "FuryFit")
    end

    -- 2026.12.19.05: the ESO theme keeps the game's own stone button and its text colors; a "danger"
    -- button keeps its red words. A button made without the game's button art gets it here.
    local GAME_BUTTON = "EsoUI/Art/Buttons/ESO_buttonLarge_"
    local function GameButton(button, kind)
        if not button.furyGame then
            button.furyGame = true
            button:SetNormalTexture(GAME_BUTTON .. "normal.dds")
            button:SetPressedTexture("EsoUI/Art/Buttons/ESO_buttonlLarge_mouseDown.dds")
            button:SetMouseOverTexture(GAME_BUTTON .. "mouseOver.dds")
            button:SetDisabledTexture(GAME_BUTTON .. "disabled.dds")
        end
        button:SetFont(T.FONT_BOLD)
        local text = kind == "danger" and T.BAD or ZO_NORMAL_TEXT
        button:SetNormalFontColor(text:UnpackRGBA())
        button:SetMouseOverFontColor((kind == "danger" and T.BAD or ZO_HIGHLIGHT_TEXT):UnpackRGBA())
        button:SetPressedFontColor((kind == "danger" and T.BAD or ZO_SELECTED_TEXT):UnpackRGBA())
        button:SetDisabledFontColor(ZO_DISABLED_TEXT:UnpackRGBA())
        button:SetDisabledPressedFontColor(ZO_DISABLED_TEXT:UnpackRGBA())
        return button
    end

    -- LIB 2026.12.20.01 (ESO Profiler, Albert's "do B2"): a Fury-skinned T.Button keeps its tip in
    -- button.furyButtonTip and shows it from the hover-light handlers it already has, instead of two
    -- more handlers per button (each SetHandler is costly when a window is first built). It acts as
    -- T.Tip did: if an addon later gives the button its own unnamed OnMouseEnter/OnMouseExit (or calls
    -- T.Tip on it), that handler wins and this tip stays quiet, as when it replaced T.Tip's handler.
    local function SkinnedEnter(self)
        LightButton(self, true)
        local tip = self.furyButtonTip
        if tip ~= nil and not self:GetHandler("OnMouseEnter") then
            if type(tip) == "function" then tip = tip() end
            T.ShowTip(self, tip)
        end
    end
    local function SkinnedExit(self)
        LightButton(self, false)
        if self.furyButtonTip ~= nil and not self:GetHandler("OnMouseExit") then T.HideTip() end
    end

    function T.SkinButton(button, kind)
        if ESO then return GameButton(button, kind) end
        local style = T.BUTTON[kind or "normal"] or T.BUTTON.normal
        local skin = button.furySkin
        if not skin then
            button:SetNormalTexture("")
            button:SetPressedTexture("")
            button:SetMouseOverTexture("")
            button:SetDisabledTexture("")
            button:SetDisabledPressedTexture("")
            local name = button:GetName()
            local edge = T.Rect(name .. "FuryEdge", button, style.edge, DL_CONTROLS, 3)
            edge:SetAnchorFill(button)
            local fill = T.Rect(name .. "FuryFill", button, style.top, DL_CONTROLS, 4)
            fill:SetAnchor(TOPLEFT, button, TOPLEFT, 1, 1)
            fill:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -1, -1)
            skin = { edge = edge, fill = fill }
            button.furySkin = skin
            -- Under a name of their own, so the button's other handlers (its tip) stay as they are.
            button:SetHandler("OnMouseEnter", SkinnedEnter, "FuryNight")
            button:SetHandler("OnMouseExit", SkinnedExit, "FuryNight")
            WatchFit(button)
        end
        skin.style = style
        FitButton(button)
        button:SetDrawLayer(DL_CONTROLS)
        button:SetDrawLevel(5)
        button:SetNormalFontColor(style.text:UnpackRGBA())
        button:SetMouseOverFontColor(style.textOn:UnpackRGBA())
        button:SetPressedFontColor(style.textOn:UnpackRGBA())
        button:SetDisabledFontColor(T.MUTED:UnpackRGBA())
        button:SetDisabledPressedFontColor(T.MUTED:UnpackRGBA())
        LightButton(button, false)
        return button
    end

    -- A new button: name, parent, text, what a click does, its hover tip and its kind.
    function T.Button(name, parent, text, onClick, tip, kind)
        local button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
        button:SetDimensions(140, 28)
        button:SetText(text)
        button:SetHandler("OnClicked", onClick)
        T.SkinButton(button, kind)
        if tip then
            -- LIB 2026.12.20.01: a Fury-skinned button shows its tip from its own hover handlers.
            if type(button.furySkin) == "table" then button.furyButtonTip = tip else T.Tip(button, tip) end
        end
        return button
    end

    ------------------------------------------------------------------------------
    -- LIB 30 (Albert: "I really like the resize option"): T.Resizable(win, opts) lets a window be
    -- resized by dragging its edges and corners, like Fury's Guild Toolset 1.34.59. The faded
    -- backdrop reaches past the window's own edge, so the grips sit on the edge you see, in the
    -- faded border outside the window's own bounds (see LIB 39 below), with the game's resize mouse pointer.
    --   opts.minW, opts.minH   smallest size (default: the window's size now, its old fixed size)
    --   opts.sides             "both" (default), "width" or "height"
    --   opts.get()             the saved size { w =, h = } or nil (nil opens at the smallest size)
    --   opts.save(w, h)        saves the size when you let go
    --   opts.moved()           saves the position (dragging the left or top edge moves the window)
    --   opts.onSize()          lays the contents out again: a few times a second while you drag,
    --                          and once more when you let go
    -- Returns a handle: handle:Fit() puts the saved size back inside the screen (call it before
    -- showing the window: the UI scale changes the screen size); handle:SetMinHeight(h).
    ------------------------------------------------------------------------------
    -- LIB 38: the grips sat 6 pixels inside the window, across the top of the title bar, so a drag
    -- by the title bar started a resize.
    -- LIB 39: the edge you see is the faded backdrop, SOFT_OUT pixels OUTSIDE the window's own
    -- bounds, and the game only sends the mouse to a window's children inside those bounds: the
    -- part of a grip that reached outside never worked, so the only place that resized was the
    -- strip inside the real corner. The grips now belong to a frame window of their own that is
    -- GRIP_OUT pixels larger than the window on every side. The frame itself lets the mouse
    -- through; only its grips, in the faded border, take it. Nothing reaches inside the window.
    local GRIP_OUT, GRIP_IN = SOFT_OUT, 0
    local GRIP_DEFS = {   -- name, x side (-1 left, 1 right), y side (-1 top, 1 bottom), pointer
        { "L", -1, 0, "MOUSE_CURSOR_RESIZE_EW" }, { "R", 1, 0, "MOUSE_CURSOR_RESIZE_EW" },
        { "T", 0, -1, "MOUSE_CURSOR_RESIZE_NS" }, { "B", 0, 1, "MOUSE_CURSOR_RESIZE_NS" },
        { "TL", -1, -1, "MOUSE_CURSOR_RESIZE_NWSE" }, { "BR", 1, 1, "MOUSE_CURSOR_RESIZE_NWSE" },
        { "TR", 1, -1, "MOUSE_CURSOR_RESIZE_NESW" }, { "BL", -1, 1, "MOUSE_CURSOR_RESIZE_NESW" },
    }

    function T.Resizable(win, opts)
        local handle = { win = win, opts = opts }
        handle.minW = opts.minW or zo_round(win:GetWidth())
        handle.minH = opts.minH or zo_round(win:GetHeight())
        local sides = opts.sides or "both"
        local useX, useY = sides ~= "height", sides ~= "width"
        local updateName = win:GetName() .. "FuryResize"

        local function Max()
            return zo_max(handle.minW, zo_floor(GuiRoot:GetWidth())), zo_max(handle.minH, zo_floor(GuiRoot:GetHeight()))
        end

        function handle:Fit()
            local maxW, maxH = Max()
            local size = opts.get and opts.get()
            local w = (useX and size and size.w) or self.minW
            local h = (useY and size and size.h) or self.minH
            win:SetDimensions(zo_clamp(w, self.minW, maxW), zo_clamp(h, self.minH, maxH))
            if opts.onSize then opts.onSize() end
        end

        function handle:SetMinHeight(h)
            self.minH = h
            if win:GetHeight() < h then win:SetHeight(h) end
        end

        local function Move()
            local g = handle.grip
            if not g then return end
            local mx, my = GetUIMousePosition()
            local maxW, maxH = Max()
            local left, top, right, bottom = g.left, g.top, g.right, g.bottom
            if g.sx == -1 then left = zo_clamp(g.left + mx - g.mx, zo_max(0, right - maxW), right - handle.minW) end
            if g.sx == 1 then right = zo_clamp(g.right + mx - g.mx, left + handle.minW, zo_min(GuiRoot:GetWidth(), left + maxW)) end
            if g.sy == -1 then top = zo_clamp(g.top + my - g.my, zo_max(0, bottom - maxH), bottom - handle.minH) end
            if g.sy == 1 then bottom = zo_clamp(g.bottom + my - g.my, top + handle.minH, zo_min(GuiRoot:GetHeight(), top + maxH)) end
            win:ClearAnchors()
            win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
            win:SetDimensions(right - left, bottom - top)
        end

        local function Start(sx, sy, cursor)
            local mx, my = GetUIMousePosition()
            handle.grip = { sx = sx, sy = sy, mx = mx, my = my,
                left = win:GetLeft(), top = win:GetTop(), right = win:GetRight(), bottom = win:GetBottom() }
            WINDOW_MANAGER:SetMouseCursor(_G[cursor])
            local nextLayout = 0
            EVENT_MANAGER:RegisterForUpdate(updateName, 0, function(now)
                Move()
                if opts.onSize and now >= nextLayout then
                    nextLayout = now + 250
                    opts.onSize()
                end
            end)
        end

        local function Stop()
            if not handle.grip then return end
            EVENT_MANAGER:UnregisterForUpdate(updateName)
            Move()
            handle.grip = nil
            WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
            if opts.save then opts.save(zo_round(win:GetWidth()), zo_round(win:GetHeight())) end
            if opts.moved then opts.moved() end
            if opts.onSize then opts.onSize() end
        end

        -- LIB 39: the frame the grips live in. It follows the window: shown and hidden with it,
        -- and T.OnTop gives it the window's place in the order.
        local frame = WINDOW_MANAGER:CreateTopLevelWindow(win:GetName() .. "FuryGripFrame")
        frame:SetMouseEnabled(false)
        frame:SetDrawTier(win:GetDrawTier())
        frame:SetDrawLevel(win:GetDrawLevel())
        frame:SetAnchor(TOPLEFT, win, TOPLEFT, -GRIP_OUT, -GRIP_OUT)
        frame:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, GRIP_OUT, GRIP_OUT)
        frame:SetHidden(win:IsHidden())
        win.furyGripFrame = frame
        win:SetHandler("OnEffectivelyShown", function() frame:SetHidden(false) end, "FuryGrip")
        win:SetHandler("OnEffectivelyHidden", function()
            if handle.grip then Stop() end
            frame:SetHidden(true)
        end, "FuryGrip")

        for _, def in ipairs(GRIP_DEFS) do
            local name, sx, sy, cursor = def[1], def[2], def[3], def[4]
            if (sx == 0 or useX) and (sy == 0 or useY) then
                local grip = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryGrip" .. name, frame, CT_CONTROL)
                grip:SetMouseEnabled(true)
                -- Corners are squares; sides run between the corners.
                local x1 = sx == -1 and -GRIP_OUT or (sx == 1 and -GRIP_IN or GRIP_IN)
                local x2 = sx == -1 and GRIP_IN or (sx == 1 and GRIP_OUT or -GRIP_IN)
                local y1 = sy == -1 and -GRIP_OUT or (sy == 1 and -GRIP_IN or GRIP_IN)
                local y2 = sy == -1 and GRIP_IN or (sy == 1 and GRIP_OUT or -GRIP_IN)
                local a1 = (sy == 1 and "BOTTOM" or "TOP") .. (sx == 1 and "RIGHT" or "LEFT")
                local a2 = (sy == -1 and "TOP" or "BOTTOM") .. (sx == -1 and "LEFT" or "RIGHT")
                grip:SetAnchor(TOPLEFT, win, _G[a1], x1, y1)
                grip:SetAnchor(BOTTOMRIGHT, win, _G[a2], x2, y2)
                grip:SetHandler("OnMouseEnter", function() WINDOW_MANAGER:SetMouseCursor(_G[cursor]) end)
                grip:SetHandler("OnMouseExit", function()
                    if not handle.grip then WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
                end)
                grip:SetHandler("OnMouseDown", function(_, button)
                    if button == MOUSE_BUTTON_INDEX_LEFT then Start(sx, sy, cursor) end
                end)
                grip:SetHandler("OnMouseUp", function(_, button)
                    if button == MOUSE_BUTTON_INDEX_LEFT then Stop() end
                end)
            end
        end
        return handle
    end

    ------------------------------------------------------------------------------
    -- Text boxes (LIB 21): every box looks the same, a near-black field with an indigo edge that
    -- turns violet while you type in it. `backdrop` is the box's ZO_EditBackdrop, `edit` the
    -- text box inside it (optional), `edgeColor` an edge color of its own (optional).
    ------------------------------------------------------------------------------
    function T.SkinEdit(backdrop, edit, edgeColor)
        -- 2026.12.19.05: the ESO theme keeps the game's own text box. Only the room between its
        -- soft frame and the text is set (the frame ran into the text, LIB 23).
        if ESO then
            if not edit or edit.furySkin then return end
            edit.furySkin = true
            edit:SetFont(T.FONT_BODY)
            local ok1, point1, to1, toPoint1, x1, y1 = edit:GetAnchor(0)
            local ok2, point2, to2, toPoint2, x2, y2 = edit:GetAnchor(1)
            if ok1 and ok2 and to1 == backdrop and to2 == backdrop then
                edit:ClearAnchors()
                edit:SetAnchor(point1, backdrop, toPoint1, math.max(x1, 8), y1)
                edit:SetAnchor(point2, backdrop, toPoint2, math.min(x2, -8), y2)
            end
            return
        end
        local skin = backdrop.furyEdit
        if not skin then
            -- LIB 23: the game's own frame is a soft picture that is wider than the box and ran into
            -- the text. It is made see-through, and a flat field with a 1 pixel edge is drawn instead.
            backdrop:SetCenterColor(0, 0, 0, 0)
            backdrop:SetEdgeColor(0, 0, 0, 0)
            local name = backdrop:GetName()
            local level = backdrop:GetDrawLevel()
            local edge = T.Rect(name .. "FuryEdge", backdrop, T.EDGE, DL_CONTROLS, level + 1)
            edge:SetAnchorFill(backdrop)
            local fill = T.Rect(name .. "FuryFill", backdrop, T.VOID, DL_CONTROLS, level + 2)
            fill:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 1, 1)
            fill:SetAnchor(BOTTOMRIGHT, backdrop, BOTTOMRIGHT, -1, -1)
            skin = { edge = edge, level = level }
            backdrop.furyEdit = skin
        end
        skin.rest = edgeColor or T.EDGE   -- the edge while you are not typing in it
        skin.edge:SetColor(skin.rest:UnpackRGBA())
        if not edit or edit.furySkin then return end
        edit.furySkin = true
        edit:SetColor(T.TEXT:UnpackRGBA())
        -- LIB 29: the typed text and the grey hint in the box use the header font too.
        edit:SetFont(T.FONT_BODY)
        edit:SetDrawLayer(DL_CONTROLS)
        edit:SetDrawLevel(skin.level + 3)
        -- Room between the edge and the text: at least 8 pixels left and right.
        local ok1, point1, to1, toPoint1, x1, y1 = edit:GetAnchor(0)
        local ok2, point2, to2, toPoint2, x2, y2 = edit:GetAnchor(1)
        if ok1 and ok2 and to1 == backdrop and to2 == backdrop then
            edit:ClearAnchors()
            edit:SetAnchor(point1, backdrop, toPoint1, math.max(x1, 8), y1)
            edit:SetAnchor(point2, backdrop, toPoint2, math.min(x2, -8), y2)
        end
        edit:SetHandler("OnFocusGained", function() skin.edge:SetColor(T.VIOLET:UnpackRGBA()) end, "FuryNight")
        edit:SetHandler("OnFocusLost", function() skin.edge:SetColor(skin.rest:UnpackRGBA()) end, "FuryNight")
    end

    -- 2026.12.19.05: for windows made in XML, whose fonts and colors are written there. In the ESO
    -- theme each named child gets a theme font and color; Fury's theme leaves them as they are.
    -- styles = { ChildName = { "FONT_BODY", "SUB" }, ... } (either part may be false).
    function T.Restyle(parent, styles)
        if not ESO then return end
        for name, style in pairs(styles) do
            local child = parent:GetNamedChild(name)
            if child then
                if style[1] then child:SetFont(T[style[1]]) end
                if style[2] then Paint(child, T[style[2]]) end
            end
        end
    end

    ------------------------------------------------------------------------------
    -- A whole window at once (LIB 22): every text button under `control` gets the Fury Night look
    -- and every text box its dark field, for windows whose buttons are made in XML. Buttons with no
    -- text (close, gear, check boxes) and tabs are left alone. `kinds` is optional:
    -- { [button] = "main" or "danger" } for the buttons that aren't "normal".
    ------------------------------------------------------------------------------
    function T.SkinAll(control, kinds)
        for i = 1, control:GetNumChildren() do
            local child = control:GetChild(i)
            local kind = child:GetType()
            if kind == CT_BUTTON then
                local label = child:GetLabelControl()
                if label and not child.furyLine and not child.furySkin and (label:GetText() or "") ~= "" then
                    T.SkinButton(child, kinds and kinds[child])
                end
            elseif kind == CT_BACKDROP then
                local edit
                for j = 1, child:GetNumChildren() do
                    local inner = child:GetChild(j)
                    if inner:GetType() == CT_EDITBOX then edit = inner end
                end
                if edit then T.SkinEdit(child, edit) else T.SkinAll(child, kinds) end
            elseif kind == CT_CONTROL or kind == CT_SCROLL then
                T.SkinAll(child, kinds)
            end
        end
    end

    ------------------------------------------------------------------------------
    -- LIB 37: the window you just opened is in front of every other Fury window, whichever addon
    -- it belongs to. One list for all the addons (it lives on the library, not on one addon's
    -- copy of T): the open windows in the order they were shown, numbered upward from
    -- TOP_BASE. Only open windows are counted, so the numbers stay far below 140, where the game
    -- puts its tooltips and dropdown lists (ZO_HIGH_TIER_TOOLTIPS).
    ------------------------------------------------------------------------------
    local TOP_BASE = 20
    L.open = L.open or {}

    -- 2026.12.16.01 (Albert: the game's Edit note pop-up showed behind Guild Toolset and would not
    -- come forward). The game draws in three tiers, and a higher tier is always drawn over a lower
    -- one; clicking only changes the order inside a tier. The game's own windows (inventory, guild
    -- roster, mail) are LOW; its pop-ups (ZO_Dialogs) and the chat box are MEDIUM; menus, dropdown
    -- lists and tooltips are HIGH. Fury windows were HIGH, so they covered every game pop-up.
    -- Now they sit in the game windows' tier, and Fury's own pop-ups in the game pop-ups' place.
    T.WINDOW_TIER = DT_LOW
    T.POPUP_TIER = DT_MEDIUM
    T.POPUP_LEVEL = ZO_MEDIUM_TIER_KEYBOARD_STANDARD_DIALOG

    function T.OnTop(win)
        local list, kept = L.open, {}
        for i = 1, #list do
            local other = list[i]
            if other ~= win and not other:IsHidden() then kept[#kept + 1] = other end
        end
        kept[#kept + 1] = win
        L.open = kept
        win:SetDrawTier(T.WINDOW_TIER)
        for i = 1, #kept do
            local w = kept[i]
            w:SetDrawLevel(TOP_BASE + i)
            -- LIB 39: the window's resize frame keeps the window's place in the order.
            if w.furyGripFrame then
                w.furyGripFrame:SetDrawTier(T.WINDOW_TIER)
                w.furyGripFrame:SetDrawLevel(TOP_BASE + i)
            end
        end
        win:BringWindowToTop()
    end

    -- Every time the window shows, and when you click it.
    function T.KeepOnTop(win)
        if win.furyOnTop then return end
        win.furyOnTop = true
        win:SetHandler("OnEffectivelyShown", function(self) T.OnTop(self) end, "FuryOnTop")
        win:SetHandler("OnMouseDown", function(self) T.OnTop(self) end, "FuryOnTop")
    end

    ------------------------------------------------------------------------------
    -- Windows fade in over 0.12 seconds when they open (LIB 21). Closing stays instant.
    ------------------------------------------------------------------------------
    T.FADE_MS = 120

    function T.FadeIn(win)
        if win.furyFade then return end
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local fade = timeline:InsertAnimation(ANIMATION_ALPHA, win, 0)
        fade:SetAlphaValues(0, 1)
        fade:SetDuration(T.FADE_MS)
        win.furyFade = timeline
        win:SetHandler("OnEffectivelyShown", function() timeline:PlayFromStart() end, "FuryNight")
    end

    ------------------------------------------------------------------------------
    -- Floating panels (LIB 24): one look for every panel that sits over the game world (meters,
    -- lists, trackers, markers). local hud = T.Hud(name, box) draws, behind everything else in
    -- `box`: a thin indigo frame, the panel color at 85%, and the same 2 px violet top line the
    -- windows have. hud.Set(back, moving) then says what shows:
    --   back    the frame and fill show (false for a panel that is only icons or text);
    --   moving  the panel is unlocked: the frame turns violet, the fill always shows, and
    --           "Unlocked: drag to move" stands above it. The same in every addon.
    -- The pieces do not overlap each other and all sit on the lowest level, so whatever the addon
    -- draws in the box is on top of them.
    ------------------------------------------------------------------------------
    T.HUD_ALPHA = 0.85
    T.HUD_MOVE_TEXT = GetString(SI_LIBFURY_UNLOCKED_DRAG_TO_MOVE)
    T.FONT_HUD_TAG = T.Font("$(ANTIQUE_FONT)|14|soft-shadow-thick")

    function T.Hud(name, box)
        local hud = {}
        local function Piece(key, color)
            local piece = T.Rect(name .. "FuryHud" .. key, box, color, DL_BACKGROUND, 0)
            hud[#hud + 1] = piece
            return piece
        end
        hud.top = Piece("Top", T.VIOLET)
        hud.top:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
        hud.top:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 0)
        hud.top:SetHeight(2)
        hud.bottom = Piece("Bottom", T.EDGE)
        hud.bottom:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
        hud.bottom:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
        hud.bottom:SetHeight(1)
        hud.left = Piece("Left", T.EDGE)
        hud.left:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 2)
        hud.left:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, -1)
        hud.left:SetWidth(1)
        hud.right = Piece("Right", T.EDGE)
        hud.right:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 2)
        hud.right:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -1)
        hud.right:SetWidth(1)
        hud.fill = Piece("Fill", T.PANEL)
        hud.fill:SetAnchor(TOPLEFT, box, TOPLEFT, 1, 2)
        hud.fill:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -1, -1)
        hud.fill:SetAlpha(T.HUD_ALPHA)
        hud.tag = WINDOW_MANAGER:CreateControl(name .. "FuryHudTag", box, CT_LABEL)
        hud.tag:SetFont(T.FONT_HUD_TAG)
        Paint(hud.tag, T.VIOLET)
        hud.tag:SetText(T.HUD_MOVE_TEXT)
        hud.tag:SetAnchor(BOTTOMLEFT, box, TOPLEFT, 0, -3)
        hud.tag:SetHidden(true)

        function hud.Set(back, moving)
            local shown = back == true or moving == true
            for _, piece in ipairs(hud) do piece:SetHidden(not shown) end
            local frame = (moving == true) and T.VIOLET or T.EDGE
            Paint(hud.bottom, frame)
            Paint(hud.left, frame)
            Paint(hud.right, frame)
            hud.fill:SetAlpha(T.HUD_ALPHA)
            hud.tag:SetHidden(moving ~= true)
        end
        hud.Set(false, false)
        return hud
    end

    ------------------------------------------------------------------------------
    -- Big on-screen alerts (LIB 24): one line of Prose Antique 40 with an outline over a soft
    -- violet wash, a short line under it colored by how urgent it is, an optional smaller second
    -- line, and a quick fade out. T.Alert(text, level, ms, sub): level is "info" (violet, the
    -- default), "good", "warn" or "bad"; ms is how long it stays (900 if left out). A later alert
    -- replaces an earlier one. The mouse goes straight through it. Sounds are the addon's own.
    ------------------------------------------------------------------------------
    T.ALERT_FADE_MS = 250

    -- 2026.12.11.05: in combat the screen tint is left off, so the fight stays clear; `tint` true keeps
    -- it (the Tank Toolset Qualification test, which is meant to show mid-fight).
    -- 2026.12.21: the alerts of every Fury addon share one stack (LibFury:PushAlert): the newest on
    -- top, three lines at most, each with its addon's icon and name. An addon's later alert still
    -- replaces its own earlier one. Before, each addon drew its own alert at the same spot.
    function T.Alert(text, level, ms, sub, tint)
        if PRIVATE and L:IsStealth() then return end   -- LIB 33: quiet in Stealth mode
        text, sub = L:Scrub(text), L:Scrub(sub)
        L:PushAlert(T, CHAT, GLYPH, text, level, ms, sub, tint)
    end

    ------------------------------------------------------------------------------
    -- "Nothing here yet" (LIB 21): the addon's glyph, a line of text and an optional button, in the
    -- middle of an empty list. T.ShowEmpty(empty, text) shows it with that text, nil hides it.
    ------------------------------------------------------------------------------
    function T.EmptyState(name, parent, buttonText, onClick, tip)
        local empty = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
        empty:SetDimensions(420, 160)
        empty:SetAnchor(CENTER, parent, CENTER, 0, -20)
        empty:SetHidden(true)
        local glyph = WINDOW_MANAGER:CreateControl(name .. "Glyph", empty, CT_TEXTURE)
        glyph:SetTexture(GLYPH)
        glyph:SetDimensions(64, 64)
        glyph:SetAnchor(TOP, empty, TOP, 0, 0)
        Paint(glyph, T.VIOLET)
        glyph:SetAlpha(0.5)
        local label = WINDOW_MANAGER:CreateControl(name .. "Text", empty, CT_LABEL)
        label:SetFont(T.FONT_BODY)
        label:SetWidth(420)
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        Paint(label, T.SUB)
        label:SetAnchor(TOP, glyph, BOTTOM, 0, 10)
        empty.label = label
        if buttonText then
            local button = T.Button(name .. "Button", empty, buttonText, onClick, tip, "main")
            button:SetDimensions(180, 30)
            button:SetAnchor(TOP, label, BOTTOM, 0, 14)
            empty.button = button
        end
        return empty
    end

    function T.ShowEmpty(empty, text)
        empty:SetHidden(not text)
        if text then empty.label:SetText(text) end
    end

    ------------------------------------------------------------------------------
    -- Window frame: opaque indigo-edged panel, title glow, accent line, glyph, Prose Antique title.
    -- Call once after the XML is loaded. Options (all optional):
    --   bg     name of the Backdrop child (default "Bg")
    --   title  name of the title Label child (default "Title")
    --   bar    height of the title area, where the violet line goes (default 46)
    --   center true for a centered title (no glyph, title stays where the XML put it)
    --   font   title font (default T.FONT_TITLE)
    --   plain  true for colors and title font only: no glow, line or glyph (alerts and dialogs)
    --   small  true for a small window: a lower title bar, smaller title and glyph (LIB 21)
    --   still  true for no fade when it opens (LIB 21)
    ------------------------------------------------------------------------------
    function T.Window(win, opts)
        opts = opts or {}
        if PRIVATE then L:GuardWindow(win) end   -- LIB 33: won't stay open in Stealth mode
        T.KeepOnTop(win)                          -- LIB 37: opens in front of the other Fury windows
        local bar = opts.bar or (opts.small and TITLE_BAR_SMALL or TITLE_BAR)
        if not opts.still then T.FadeIn(win) end

        local bg = win:GetNamedChild(opts.bg or "Bg")
        bg:SetDrawLayer(DL_BACKGROUND)
        bg:SetDrawLevel(0)
        bg:SetAlpha(1)
        -- LIB 27: the backdrop itself is see-through; T.SoftBack draws the worn, fading panel.
        bg:SetCenterColor(0, 0, 0, 0)
        bg:SetEdgeColor(0, 0, 0, 0)
        T.SoftBack(win)

        local title = win:GetNamedChild(opts.title or "Title")
        title:SetFont(opts.font or (opts.small and T.FONT_SECTION or T.FONT_TITLE))
        if opts.plain then return end
        Paint(title, T.TEXT)

        -- LIB 27: no glow. The violet line under the title fades out at both ends.
        local line = T.Rect("$(parent)ThemeLine", win, T.VIOLET, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, win, TOPLEFT, 8, bar)
        line:SetAnchor(BOTTOMRIGHT, win, TOP, 0, bar + 2)
        Corners(line, T.VIOLET, 0, 1, 0, 1)
        local line2 = T.Rect("$(parent)ThemeLine2", win, T.VIOLET, DL_BACKGROUND, 2)
        line2:SetAnchor(TOPLEFT, win, TOP, 0, bar)
        line2:SetAnchor(BOTTOMRIGHT, win, TOPRIGHT, -8, bar + 2)
        Corners(line2, T.VIOLET, 1, 0, 1, 0)

        if opts.center then return end

        local glyph = WINDOW_MANAGER:CreateControl("$(parent)ThemeGlyph", win, CT_TEXTURE)
        glyph:SetTexture(GLYPH)
        if opts.small then
            glyph:SetDimensions(26, 26)
            glyph:SetAnchor(TOPLEFT, win, TOPLEFT, 10, 6)
        else
            glyph:SetDimensions(34, 34)
            glyph:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 7)
        end
        Paint(glyph, T.VIOLET)

        title:ClearAnchors()
        title:SetAnchor(LEFT, glyph, RIGHT, 6, 1)
    end

    -- Show or hide a row's hover highlight (a child texture named Highlight).
    function T.RowHover(row, on)
        row:GetNamedChild("Highlight"):SetHidden(not on)
    end

    ------------------------------------------------------------------------------
    -- The same window header in every Fury addon, as in the Guild Toolset:
    --   [glyph] Title  v1.2.3  [Start here]  . . .  [search]  [gear]  [X]
    -- The version sits right after the title in muted violet, Start here right after the version,
    -- the settings gear left of the close button, and every one of them has a hover tip.
    ------------------------------------------------------------------------------
    T.VERSION_COLOR = "|c" .. T.HEX.MUTED

    T.FONT_VERSION = T.Font(L.FONT_14)

    -- "Fury's Something  v1.2.3" in one text, the version muted (for places without a title bar).
    function T.TitleText(text, version)
        return text .. "  " .. T.VERSION_COLOR .. "v" .. version .. "|r"
    end

    -- Sets a window's title, with its version in small print right after it (a label of its own,
    -- `<window>FuryVersion`, sitting on the title's baseline). `name` is the Title label's child
    -- name (default "Title").
    function T.SetTitle(win, text, version, name)
        local label = win:GetNamedChild(name or "Title")
        local info = win.furyTitle
        if not info then
            local small = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryVersion", win, CT_LABEL)
            small:SetFont(T.FONT_VERSION)
            small:SetAnchor(BOTTOMLEFT, label, BOTTOMRIGHT, 8, -5)
            info = { versionLabel = small }
            win.furyTitle = info
        end
        info.label, info.text, info.version = label, text, version
        label:SetText(text)
        info.versionLabel:SetText(T.VERSION_COLOR .. "v" .. version .. "|r")
    end

    ------------------------------------------------------------------------------
    -- Hover tips (LIB 21): our own tip box in Fury Night colors (dark, indigo edge, violet line on
    -- top) in place of the game's. Shown above the control, or below it when there is no room.
    -- `text` is a text, or { title = "...", text = "..." } for a tip with a heading.
    ------------------------------------------------------------------------------
    local TIP_MAX, TIP_PAD = 340, 10
    local tip, tipOwner

    local function TipBox()
        if tip then return tip end
        local name = ADDON_NAME .. "FuryTip"
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        win:SetDrawTier(DT_HIGH)
        win:SetDrawLayer(DL_OVERLAY)
        win:SetDrawLevel(10)
        win:SetMouseEnabled(false)
        win:SetClampedToScreen(true)
        win:SetHidden(true)
        local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_OVERLAY, 10)
        edge:SetAnchorFill(win)
        local fill = T.Rect(name .. "Fill", win, T.VOID, DL_OVERLAY, 11)
        fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
        fill:SetAlpha(0.97)
        local line = T.Rect(name .. "Line", win, T.VIOLET, DL_OVERLAY, 12)
        line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
        line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
        line:SetHeight(2)
        local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
        title:SetFont(T.FONT_HEADER)
        title:SetDrawLayer(DL_OVERLAY)
        title:SetDrawLevel(13)
        Paint(title, T.VIOLET)
        title:SetAnchor(TOPLEFT, win, TOPLEFT, TIP_PAD + 2, TIP_PAD)
        local body = WINDOW_MANAGER:CreateControl(name .. "Text", win, CT_LABEL)
        body:SetFont(T.Font(L.FONT_16))
        body:SetDrawLayer(DL_OVERLAY)
        body:SetDrawLevel(13)
        Paint(body, T.TEXT)
        tip = { win = win, title = title, body = body }
        -- A tip never outlives what it belongs to: when that control goes away (its window closed,
        -- the menu shut), the tip goes with it.
        win:SetHandler("OnUpdate", function()
            if tip.watch and tip.watch:IsHidden() then T.HideTip() end
        end)
        return tip
    end

    -- Fills the tip box and sizes it to its text. Returns its height.
    local function FillTip(box, text)
        local heading, words = nil, text
        if type(text) == "table" then heading, words = text.title, text.text end
        heading, words = L:Scrub(heading), L:Scrub(words)   -- LIB 33: hidden accounts read "Hidden"
        local width = 0
        box.title:SetHidden(not heading)
        if heading then
            box.title:SetWidth(TIP_MAX)
            box.title:SetText(heading)
            width = box.title:GetTextWidth()
        end
        box.body:ClearAnchors()
        if heading then
            box.body:SetAnchor(TOPLEFT, box.title, BOTTOMLEFT, 0, 4)
        else
            box.body:SetAnchor(TOPLEFT, box.win, TOPLEFT, TIP_PAD + 2, TIP_PAD)
        end
        box.body:SetWidth(TIP_MAX)
        box.body:SetText(words or "")
        width = zo_min(TIP_MAX, zo_max(width, box.body:GetTextWidth()) + 2)
        box.body:SetWidth(width)
        box.title:SetWidth(width)
        local height = box.body:GetTextHeight() + 2 * TIP_PAD
        if heading then height = height + box.title:GetTextHeight() + 4 end
        box.win:SetDimensions(width + 2 * TIP_PAD + 4, height)
        return height
    end

    local function Own(control)
        if tipOwner and tipOwner ~= control then LightButton(tipOwner, false) end
        tipOwner = control
        if control and control.furySkin then LightButton(control, true) end
    end

    -- The tip at a place of your choosing: (point, relativeTo, relativePoint, x, y) as in SetAnchor.
    function T.ShowTipAt(owner, text, point, relativeTo, relativePoint, x, y)
        if not text or text == "" then return end
        local box = TipBox()
        FillTip(box, text)
        box.win:ClearAnchors()
        box.win:SetAnchor(point, relativeTo, relativePoint, x or 0, y or 0)
        box.watch = owner or relativeTo
        box.win:SetHidden(false)
        Own(owner)
    end

    local function ShowTip(control, text)
        if not text or text == "" then return end
        local box = TipBox()
        local height = FillTip(box, text)
        box.win:ClearAnchors()
        if (control:GetTop() or 0) - height - 10 < 0 then
            box.win:SetAnchor(TOP, control, BOTTOM, 0, 6)
        else
            box.win:SetAnchor(BOTTOM, control, TOP, 0, -6)
        end
        box.watch = control
        box.win:SetHidden(false)
        Own(control)
    end
    local function HideTip()
        if tip then
            tip.watch = nil
            tip.win:SetHidden(true)
        end
        Own(nil)
    end
    T.ShowTip, T.HideTip = ShowTip, HideTip

    -- A hover tip on any control. `tip` is a text, or a function that returns one when the mouse comes in.
    -- LIB 2026.12.21.05 (ESO Profiler): the tip is kept on the control and shown by one shared
    -- handler (control.libFuryTip). Calling T.Tip again on the same control (a list redrawn) only changes the text, with
    -- no new handlers, unless something else took the control's mouse-over handlers since.
    local function TipEnter(self)
        local text = self.libFuryTip
        if type(text) == "function" then text = text() end
        ShowTip(self, text)
    end
    function T.Tip(control, tip)
        control.libFuryTip = tip
        if control:GetHandler("OnMouseEnter") == TipEnter and control:GetHandler("OnMouseExit") == HideTip then return end
        control:SetHandler("OnMouseEnter", TipEnter)
        control:SetHandler("OnMouseExit", HideTip)
    end

    -- The close button's tip, the same words everywhere.
    function T.CloseTip(button, text)
        T.Tip(button, text or GetString(SI_LIBFURY_CLOSE_ESC))
    end

    -- The settings gear, left of `anchorTo` (normally the close button).
    function T.Gear(win, anchorTo, onClick, tip)
        local gear = WINDOW_MANAGER:CreateControl(win:GetName() .. "Gear", win, CT_BUTTON)
        gear:SetDimensions(32, 32)
        gear:SetAnchor(RIGHT, anchorTo, LEFT, -10, 0)
        gear:SetNormalTexture("/esoui/art/chatwindow/chat_options_up.dds")
        gear:SetPressedTexture("/esoui/art/chatwindow/chat_options_down.dds")
        gear:SetMouseOverTexture("/esoui/art/chatwindow/chat_options_over.dds")
        gear:SetHandler("OnClicked", onClick)
        T.Tip(gear, tip)
        return gear
    end

    -- How far right of the title label the Start here button starts: past the small version.
    function T.StartOffset(win)
        local info = win.furyTitle
        if not info then return 14 end
        return 8 + info.versionLabel:GetTextWidth() + 14
    end

    -- The Start here button, right after the title and its version.
    function T.StartButton(win, onClick, tip, title)
        local start = WINDOW_MANAGER:CreateControlFromVirtual(win:GetName() .. "StartHere", win, "ZO_DefaultButton")
        start:SetDimensions(110, 28)
        start:SetAnchor(LEFT, title or win:GetNamedChild("Title"), RIGHT, T.StartOffset(win), 0)
        start:SetText(GetString(SI_LIBFURY_START_HERE))
        T.SkinButton(start)
        start:SetHandler("OnClicked", onClick)
        T.Tip(start, tip)
        return start
    end

    ------------------------------------------------------------------------------
    -- Tabs: bold lavender words, white on hover, and the tab you are on is white with a violet
    -- line under it. A tab is a plain button, so SetText, SetEnabled and OnClicked work as usual;
    -- call T.TabActive to mark the one you are on.
    ------------------------------------------------------------------------------
    T.FONT_TAB = T.Font(L.FONT_18_THICK)

    function T.Tab(name, parent)
        local tab = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
        tab:SetFont(T.FONT_TAB)
        tab:SetNormalFontColor(T.SUB:UnpackRGBA())
        tab:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
        tab:SetPressedFontColor(T.TEXT:UnpackRGBA())
        tab:SetDisabledFontColor(T.TEXT:UnpackRGBA())
        local line = T.Rect(name .. "Line", tab, T.VIOLET, DL_CONTROLS, 2)
        line:SetAnchor(BOTTOMLEFT, tab, BOTTOMLEFT, 4, 0)
        line:SetAnchor(BOTTOMRIGHT, tab, BOTTOMRIGHT, -4, 0)
        line:SetHeight(3)
        line:SetHidden(true)
        tab.furyLine = line
        return tab
    end

    function T.TabActive(tab, active)
        tab:SetEnabled(not active)
        tab.furyLine:SetHidden(not active)
    end

    -- The thin indigo line the tabs sit on.
    function T.TabLine(name, tabs)
        local line = T.Rect(name, tabs:GetParent(), T.EDGE, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, tabs, BOTTOMLEFT, 0, 1)
        line:SetAnchor(TOPRIGHT, tabs, BOTTOMRIGHT, 0, 1)
        line:SetHeight(1)
        return line
    end

    ------------------------------------------------------------------------------
    -- Numbers, gold, dates and times (LIB 21): the same way in every Fury addon.
    --   T.Num(12345)      "12,345"
    --   T.Short(1234567)  "1.23M" (below 10,000 the whole number, then 12.3k, then 1.23M)
    --   T.Gold(12345)     "12,345" in gold with the gold coin after it
    --   T.Time(ts)        "3:05 PM", or "15:05" when Fury's Command Center is set to a 24-hour clock
    --   T.Date(ts)        "Dec 2" this year, "Dec 2, 2025" other years
    --   T.DateTime(ts)    "Dec 2 3:05 PM"
    --   T.Ago(ts)         "just now", "5 min ago", "3 h ago", "2 days ago", then the date
    -- The clock is chosen once, in Fury's Command Center settings; without it, 12-hour.
    ------------------------------------------------------------------------------
    T.COIN = "|t16:16:EsoUI/Art/currency/currency_gold.dds|t"

    function T.Num(n)
        return L.Num(zo_round(n or 0))   -- 2026.12.21.26: the game's grouping mark
    end

    -- 2026.12.21.24 (Albert: decimals in the game's own format): string.format, then every
    -- decimal point between two digits becomes the decimal mark of the game's language
    -- (12.5 in English, 12,5 in German). Use it wherever a text holds %.1f or %.2f.
    -- 2026.12.21.26: only the %.1f / %.2f numbers themselves get the mark, so a text that
    -- already holds a grouped number (12.345 in German) is left as it is.
    function T.Fmt(format, ...)
        if NUM_DECIMAL == "." then return string.format(format, ...) end
        local args, count, index = { ... }, select("#", ...), 0
        local plain = string.gsub(format, "%%[^%a%%]*[%a%%]", function(spec)
            if spec == "%%" then return spec end
            index = index + 1
            if string.sub(spec, -1) ~= "f" then return spec end
            args[index] = L.Decimal(string.format(spec, args[index]))
            return "%s"
        end)
        return string.format(plain, unpack(args, 1, count))
    end

    -- A helper window of your addon (not its main window) for One window at a time.
    function T.NotMain(win) L:NotMain(win) end

    function T.Short(n)
        n = n or 0
        local size = math.abs(n)
        if size < 10000 then return T.Num(n) end
        local k = zo_round(n / 100) / 10
        if math.abs(k) < 1000 then return L.Decimal(tostring(k)) .. "k" end
        return L.Decimal(tostring(zo_round(n / 10000) / 100)) .. "M"
    end

    function T.Gold(n, short)
        if L:HidesGold() then return L.MASK_TEXT end   -- LIB 33: Stealth mode
        return "|c" .. T.HEX.GOLD .. (short and T.Short(n) or T.Num(n)) .. "|r " .. T.COIN
    end

    -- True when the player picked a 24-hour clock in the host addon (Fury's Command Center).
    function T.Clock24()
        local host = L:Host()
        return host ~= nil and host.Clock24() == true
    end

    function T.Time(ts)
        ts = ts or os.time()
        if T.Clock24() then return os.date("%H:%M", ts) end
        local hour = tonumber(os.date("%H", ts))
        local shown = hour % 12
        if shown == 0 then shown = 12 end
        return shown .. os.date(":%M", ts) .. (hour < 12 and (GetString(SI_LIBFURY_AM)) or GetString(SI_LIBFURY_PM))
    end

    -- os.date with the game's own day and month names in every client language
    -- (2026.12.20.02). English output is exactly os.date's. %A/%B come from the
    -- game (SI_GREGORIANCALENDAR...), %a/%b from SI_LIBFURY_DAYS_SHORT/MONTHS_SHORT,
    -- %p from SI_LIBFURY_AM/PM. Other codes go to os.date as they are.
    local dateWords
    local function DateWords()
        if dateWords then return dateWords end
        local function Split(text)
            local list = {}
            for word in zo_strtrim(text):gmatch("%S+") do list[#list + 1] = word end
            return list
        end
        dateWords = { a = Split(GetString(SI_LIBFURY_DAYS_SHORT)), b = Split(GetString(SI_LIBFURY_MONTHS_SHORT)),
            p = { zo_strtrim(GetString(SI_LIBFURY_AM)), zo_strtrim(GetString(SI_LIBFURY_PM)) } }
        return dateWords
    end
    function T.OsDate(format, ts)
        ts = ts or os.time()
        if L.LANG == "en" then return os.date(format, ts) end
        local t = os.date("*t", ts)
        return (format:gsub("%%(.)", function(code)
            if code == "A" then return zo_strformat("<<1>>", GetString("SI_GREGORIANCALENDARWEEKDAYS", t.wday)) end
            if code == "B" then return zo_strformat("<<1>>", GetString("SI_GREGORIANCALENDARMONTHS", t.month)) end
            if code == "a" then return DateWords().a[t.wday] or os.date("%a", ts) end
            if code == "b" then return DateWords().b[t.month] or os.date("%b", ts) end
            if code == "p" then return DateWords().p[t.hour < 12 and 1 or 2] end
            return os.date("%" .. code, ts)
        end))
    end

    function T.Date(ts)
        ts = ts or os.time()
        local text = T.OsDate("%b ", ts) .. tonumber(os.date("%d", ts))
        if os.date("%Y", ts) ~= os.date("%Y") then text = text .. ", " .. os.date("%Y", ts) end
        return text
    end

    function T.DateTime(ts)
        return T.Date(ts) .. " " .. T.Time(ts)
    end

    function T.Ago(ts)
        local seconds = os.time() - (ts or 0)
        if seconds < 60 then return GetString(SI_LIBFURY_JUST_NOW) end
        if seconds < 3600 then return string.format(GetString(SI_LIBFURY_N_MIN_AGO), math.floor(seconds / 60)) end
        if seconds < 86400 then return string.format(GetString(SI_LIBFURY_N_H_AGO), math.floor(seconds / 3600)) end
        local days = math.floor(seconds / 86400)
        if days == 1 then return GetString(SI_LIBFURY_N1_DAY_AGO) end
        if days < 7 then return string.format(GetString(SI_LIBFURY_N_DAYS_AGO), days) end
        return T.Date(ts)
    end

    ------------------------------------------------------------------------------
    -- Settings boxes (LIB 21, from the Guild Toolset 1.34.32): every feature sits in its own box that
    -- opens and closes (a LibAddonMenu submenu, closed at first). Each header starts a box that holds
    -- the controls under it, up to the next header; a header with sub = true stays inside the box as
    -- a small heading. A section that already is a box stays one, and a header with no controls under
    -- it stays a plain heading. What comes before the first header stays open, on top.
    --   Boxes are sorted A to Z. A plain heading splits the page: boxes are sorted on each side of
    --   it, never across it. fixed = true on a header or box keeps that one where it is. Pass
    --   keepOrder = true when the order matters for the whole page (steps you do in order).
    --   state = function() return true/false end on a header or box adds "on" or "off" to its name.
    --   group = true on a header (LIB 36) makes it a group heading: it stays a plain heading and the
    --   boxes under it, up to the next group heading, are sorted A to Z among themselves.
    -- Only where the controls sit changes: the saved settings stay the same.
    ------------------------------------------------------------------------------
    local BOX_TIP = GetString(SI_LIBFURY_CLICK_TO_OPEN_OR_CLOSE_THIS)

    local function PlainName(name)
        if type(name) == "function" then name = name() end
        name = string.gsub(tostring(name or ""), "|c%x%x%x%x%x%x", "")
        name = string.gsub(name, "|r", "")
        return zo_strlower(name)
    end

    local function StateName(name, state)
        return function()
            local on = state()
            if on == nil then return name end
            return string.format(GetString(on and SI_LIBFURY_BOX_NAME_ON or SI_LIBFURY_BOX_NAME_OFF), name)
        end
    end

    -- Sorts each run of boxes that sit next to each other, A to Z. Same names keep their order.
    local function SortRuns(list)
        local i = 1
        while i <= #list do
            if list[i].type == "submenu" and not list[i].fixed then
                local j = i
                while list[j + 1] and list[j + 1].type == "submenu" and not list[j + 1].fixed do j = j + 1 end
                if j > i then
                    local run = {}
                    for k = i, j do run[#run + 1] = { option = list[k], key = PlainName(list[k].name), at = k } end
                    table.sort(run, function(a, b)
                        if a.key == b.key then return a.at < b.at end
                        return a.key < b.key
                    end)
                    for k = i, j do list[k] = run[k - i + 1].option end
                end
                i = j + 1
            else
                i = i + 1
            end
        end
    end

    function T.Boxes(options, keepOrder)
        local boxed, box, header = {}, nil, nil
        local function Close()
            if box and #box.controls == 0 then boxed[#boxed] = header end
            box = nil
        end
        for _, option in ipairs(options) do
            if option.type == "header" and option.group then
                -- LIB 36: a group heading. It stays a plain heading and splits the page: the boxes
                -- under it are sorted among themselves, up to the next group heading.
                Close()
                boxed[#boxed + 1] = option
            elseif option.type == "header" and not option.sub then
                Close()
                header = option
                box = { type = "submenu", name = option.name, controls = {}, fixed = option.fixed,
                        furyPlain = option.name, state = option.state,   -- LIB 25: for the settings window
                        tooltip = string.format(GetString(SI_LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE_SETTINGS), option.name) .. (option.tip and (" " .. option.tip) or "") }
                if option.state then box.name = StateName(option.name, option.state) end
                boxed[#boxed + 1] = box
            elseif option.type == "submenu" then
                Close()
                if not option.tooltip then
                    option.tooltip = (type(option.name) ~= "string" or option.name:find("|", 1, true)) and BOX_TIP
                        or string.format(GetString(SI_LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE_SETTINGS), option.name)
                end
                option.furyPlain = option.furyPlain or option.name
                if option.state then option.name = StateName(option.name, option.state) end
                boxed[#boxed + 1] = option
            elseif box then
                box.controls[#box.controls + 1] = option
            else
                boxed[#boxed + 1] = option
            end
        end
        Close()
        if not keepOrder then SortRuns(boxed) end
        return boxed
    end

    ------------------------------------------------------------------------------
    -- The settings page's own title (LIB 21): the addon's glyph in violet and its name in the same
    -- Prose Antique as the windows. Call it with the panel LibAddonMenu's RegisterAddonPanel returned.
    ------------------------------------------------------------------------------
    -- 2026.12.21: a drop-down with the installed Fury addons that have settings, A to Z; picking
    -- one opens its settings. `before` runs first (closes the window the drop-down is in). Hidden
    -- while fewer than two addons are listed. Fill it again with button.Fill().
    function T.AddonSwitch(name, parent, before, min)
        local button = T.DropDown(name, parent)
        button:SetHeight(28)
        function button.Fill()
            local choices = {}
            for _, entry in ipairs(L:Installed()) do
                if entry.settings then choices[#choices + 1] = { id = entry.name, label = entry.chat } end
            end
            button:SetHidden(#choices < 2)
            T.SetDrop(button, { choices = choices, value = MENU_NAME, min = min or 200,
                tip = GetString(SI_LIBFURY_SWITCH_TIP),
                onPick = function(id)
                    if id == MENU_NAME then return end
                    for _, entry in ipairs(L.all) do
                        if entry.name == id and entry.settings then
                            if before then before() end
                            entry.settings()
                            return
                        end
                    end
                end })
        end
        button.Fill()
        return button
    end

    function T.StylePanel(panel)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(created)
            if created ~= panel or panel.furyStyled or not panel.label then return end
            panel.furyStyled = true
            -- 2026.12.21: the other Fury addons' settings, one click away, right of the title
            local switch = T.AddonSwitch(panel:GetName() .. "FurySwitch", panel)
            switch:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -28, 2)
            switch:SetDrawLayer(DL_CONTROLS)
            -- LibAddonMenu warns about handlers set on its panels: use its callback instead.
            CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(opened)
                if opened == panel then switch.Fill() end
            end)
            -- The title keeps the place LibAddonMenu gave it (the whole page hangs off it, so moving
            -- it pushed the boxes past the right edge); the glyph sits right after its text.
            panel.label:SetFont(T.FONT_TITLE)
            local glyph = WINDOW_MANAGER:CreateControl(panel:GetName() .. "FuryGlyph", panel, CT_TEXTURE)
            glyph:SetTexture(GLYPH)
            glyph:SetDimensions(30, 30)
            glyph:SetDrawLayer(DL_CONTROLS)
            Paint(glyph, T.VIOLET)
            glyph:SetAnchor(LEFT, panel.label, LEFT, panel.label:GetTextWidth() + 10, 0)
        end)
        -- Box names with on/off redraw when the page is refreshed (a setting changed).
        CALLBACK_MANAGER:RegisterCallback("LAM-RefreshPanel", function(refreshed)
            if refreshed ~= panel or not panel.controlsToRefresh then return end
            for _, control in ipairs(panel.controlsToRefresh) do
                local data = control.data
                if data and data.type == "submenu" and type(data.name) == "function" and control.label then
                    control.label:SetText(data.name())
                end
            end
        end)
    end

    ------------------------------------------------------------------------------
    -- More from Fury: the other public Fury addons, in the same words everywhere. Shown at the end
    -- of a Start here page and of the settings page; the addon you are in is left out.
    ------------------------------------------------------------------------------
    T.MORE_TITLE = GetString(SI_LIBFURY_MORE_FROM_FURY)
    T.MORE_FOOT = GetString(SI_LIBFURY_ALL_FREE_ON_ESOUI_AND_IN)

    local MORE = {
        { global = "FurysAccountSync", name = "Fury's Account Sync", short = "Account Sync",
          about = GetString(SI_LIBFURY_MAKE_YOUR_OTHER_ACCOUNTS_ON_THIS),
          url = "https://www.esoui.com/downloads/info5106.html" },
        { global = "FurysArmory", name = "Fury's Armory Toolset", short = "Armory Toolset",
          about = GetString(SI_LIBFURY_MORE_BUILDS_THAN_THE_ARMORY_HAS),
          url = "https://www.esoui.com/downloads/info5236-FurysArmory.html" },
        { global = "FurysCharacterTracker", name = "Fury's Character Toolset", short = "Character Toolset",
          about = GetString(SI_LIBFURY_EVERY_CHARACTER_ON_ONE_BOARD_SKILL),
          url = "https://www.esoui.com/downloads/info5078.html" },
        { global = "FurysCommandCenter", name = "Fury's Command Center", short = "Command Center",
          about = GetString(SI_LIBFURY_ONE_SMALL_STRIP_AND_ONE_PAGE),
          url = "https://www.esoui.com/downloads/info5131-FurysCommandCenter.html" },
        { global = "FurysGuildToolset", name = "Fury's Guild Toolset", short = "Guild Toolset",
          about = GetString(SI_LIBFURY_AN_OFFICER_S_TOOLKIT_BANK_ALERTS),
          url = "https://www.esoui.com/downloads/info5063.html" },
        -- 2026.12.21.24 (Albert: "link it now"): Healer Toolset has its ESOUI page
        { global = "FurysHealerToolset", name = "Fury's Healer Toolset", short = "Healer Toolset",
          about = GetString(SI_LIBFURY_FOR_HEALERS_WHAT_YOU_KEEP_UP),
          url = "https://www.esoui.com/downloads/info5265.html" },
        { global = "FurysInventoryLedger", name = "Fury's Inventory Toolset", short = "Inventory Toolset",
          about = GetString(SI_LIBFURY_EVERY_ITEM_YOU_OWN_IN_ONE),
          url = "https://www.esoui.com/downloads/info5099.html" },
        { global = "FurysQualityOfLife", name = "Fury's Quality of Life", short = "Quality of Life",
          about = GetString(SI_LIBFURY_SMALL_COMFORTS_FOR_EVERYDAY_PLAY_SELECT),
          url = "https://www.esoui.com/downloads/info5115.html" },
        { global = "FurysTankTools", name = "Fury's Tank Toolset", short = "Tank Toolset",
          about = GetString(SI_LIBFURY_FOR_TANKS_A_WARNING_WHEN_YOUR),
          url = "https://www.esoui.com/downloads/info5134-FurysTankTools.html" },
    }

    -- The other addons: { global, name, short, about, url } each. `global` is the addon's own global
    -- table; Fury's Command Center uses it to tell which ones are installed. Keep it.
    function T.More()
        local list = {}
        for _, entry in ipairs(MORE) do
            if entry.name ~= MENU_NAME then list[#list + 1] = entry end
        end
        return list
    end

    -- One "Name: what it does" line per addon, then where to get them.
    function T.MoreLines()
        local lines = {}
        for _, entry in ipairs(T.More()) do
            lines[#lines + 1] = entry.name .. ": " .. entry.about
        end
        lines[#lines + 1] = T.MORE_FOOT
        return lines
    end

    -- Adds the section to the end of a LibAddonMenu options list: the lines, and a button per addon
    -- that opens its ESOUI page (the game asks before it opens a web page).
    -- 2026.12.21: "Better together", the box above More from Fury: what this addon and each other
    -- Fury addon add to each other, with a ticked box when both are installed. Only links that
    -- work today are listed. An addon with no ESOUI page yet is only listed once it is installed.
    local TOGETHER = {
        { "Fury's Account Sync", "Fury's Armory Toolset", SI_LIBFURY_BT_FA_AS },
        { "Fury's Armory Toolset", "Fury's Quality of Life", SI_LIBFURY_BT_FA_QOL },
        { "Fury's Guild Toolset", "Fury's Quality of Life", SI_LIBFURY_BT_GT_QOL },
        { "Fury's Healer Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_TT_HT },
        { "Fury's DPS Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_TT_HT },
        { "Fury's DPS Toolset", "Fury's Healer Toolset", SI_LIBFURY_BT_TT_HT },
        { "Fury's Armory Toolset", "Fury's Inventory Toolset", SI_LIBFURY_BT_FA_IL },
        { "Fury's Armory Toolset", "Fury's Character Toolset", SI_LIBFURY_BT_FA_CT },
        { "Fury's Armory Toolset", "Fury's Healer Toolset", SI_LIBFURY_BT_FA_PULL },
        { "Fury's Armory Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_FA_PULL },
        { "Fury's Guild Toolset", "Fury's Healer Toolset", SI_LIBFURY_BT_GT_PULL },
        { "Fury's Guild Toolset", "Fury's Tank Toolset", SI_LIBFURY_BT_GT_PULL },
        { "Fury's Armory Toolset", "Fury's DPS Toolset", SI_LIBFURY_BT_FA_PULL },
        { "Fury's DPS Toolset", "Fury's Guild Toolset", SI_LIBFURY_BT_GT_PULL },
    }
    local NO_PAGE = { ["Fury's DPS Toolset"] = "FurysDPSToolset" }
    local HOST_NAME = "Fury's Command Center"

    function T.TogetherLines()
        local rows = {}
        local function Row(name, text)
            local global = NO_PAGE[name]
            for _, entry in ipairs(MORE) do
                if entry.name == name then global = entry.global end
            end
            local on = global ~= nil and rawget(_G, global) ~= nil
            if not on and NO_PAGE[name] then return end
            rows[#rows + 1] = { name = name, line = (on and "|t16:16:EsoUI/Art/Buttons/checkbox_checked.dds|t "
                or "|t16:16:EsoUI/Art/Buttons/checkbox_unchecked.dds|t ") .. "|c" .. T.HEX.VIOLET .. name .. "|r  "
                .. GetString(text) .. (on and "" or ("  |c" .. T.HEX.MUTED .. GetString(SI_LIBFURY_BT_NONE) .. "|r")) }
        end
        for _, pair in ipairs(TOGETHER) do
            if pair[1] == MENU_NAME then Row(pair[2], pair[3]) elseif pair[2] == MENU_NAME then Row(pair[1], pair[3]) end
        end
        if MENU_NAME == HOST_NAME then
            for _, entry in ipairs(MORE) do
                if entry.name ~= HOST_NAME then Row(entry.name, SI_LIBFURY_BT_CC_ADDS) end
            end
            for name in pairs(NO_PAGE) do Row(name, SI_LIBFURY_BT_CC_ADDS) end
        else
            Row(HOST_NAME, SI_LIBFURY_BT_CC_HAS)
        end
        table.sort(rows, function(a, b) return a.name < b.name end)
        local lines = { GetString(SI_LIBFURY_BT_INTRO) }
        for i, row in ipairs(rows) do lines[i + 1] = row.line end
        return lines
    end

    function T.MoreOptions(options)
        options[#options + 1] = { type = "header", name = GetString(SI_LIBFURY_BT_TITLE) }
        -- read when the page is drawn: by then every addon has loaded
        options[#options + 1] = { type = "description", text = function() return table.concat(T.TogetherLines(), "\n") end }
        options[#options + 1] = { type = "header", name = T.MORE_TITLE }
        options[#options + 1] = { type = "description", text = table.concat(T.MoreLines(), "\n") }
        for _, entry in ipairs(T.More()) do
            local function Open() RequestOpenUnsafeURL(entry.url) end
            options[#options + 1] = { type = "button", name = entry.short, width = "half", func = Open,
                tooltip = string.format(GetString(SI_LIBFURY_OPENS_THE_ESOUI_PAGE_OF_ADDON), entry.name) }
        end
    end

    ------------------------------------------------------------------------------
    -- Start here page: a window (from the addon's StartHere.xml) with numbered sections.
    -- sections = { { title = "1. ...", lines = { "...", "..." } }, ... }
    ------------------------------------------------------------------------------
    function T.FillStartPage(win, intro, sections)
        local child = win:GetNamedChild("Body"):GetNamedChild("ScrollChild")
        local width = win:GetWidth() - 64
        local prefix = win:GetName() .. "Line"
        local index, previous = 0, nil
        local function Add(text, font, color, gap)
            index = index + 1
            local label = WINDOW_MANAGER:GetControlByName(prefix .. index) or WINDOW_MANAGER:CreateControl(prefix .. index, child, CT_LABEL)
            label:SetWidth(width)
            label:SetFont(font)
            Paint(label, color)
            label:SetText(text)
            label:ClearAnchors()
            if previous then
                label:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap)
            else
                label:SetAnchor(TOPLEFT, child, TOPLEFT, 0, 0)
            end
            previous = label
        end
        if intro then Add(intro, T.Font(L.FONT_18), T.SUB, 0) end
        for _, section in ipairs(sections) do
            Add(section.title, T.FONT_SECTION, T.BLUE, previous and 16 or 0)
            for _, line in ipairs(section.lines) do
                Add(line, T.Font(L.FONT_18), T.TEXT, 6)
            end
        end
        Add(T.MORE_TITLE, T.FONT_SECTION, T.BLUE, 16)
        for _, line in ipairs(T.MoreLines()) do
            Add(line, T.Font(L.FONT_18), T.SUB, 6)
        end
    end

    -- Opens a Start here page. The first time, it is painted, filled and registered so Esc closes it.
    function T.StartPage(win, intro, sections)
        if not win.furyReady then
            win.furyReady = true
            L:NotMain(win)   -- 2026.12.21.24: a guide is a helper window (One window at a time)
            T.Window(win)
            T.CloseTip(win:GetNamedChild("Close"))
            T.FillStartPage(win, intro, sections)
            SCENE_MANAGER:RegisterTopLevel(win, false)
        end
        SCENE_MANAGER:ShowTopLevel(win)
    end

    ------------------------------------------------------------------------------
    -- Settings window (LIB 25): the addon's whole settings page in a Fury window of its own, with a
    -- menu on the left. Built from the same option list LibAddonMenu shows (after T.Boxes and
    -- T.MoreOptions), so the two always hold the same settings and change the same saved values.
    -- Every box is one entry in the menu; clicking one shows its settings on the right. Entries keep
    -- the order of the page (A to Z, fixed ones where they are). An entry whose header has `state`
    -- says "On" or "Off" in words beside its name. A search box on top keeps only the entries whose
    -- text, settings, tips or notes hold the words typed.
    --   local sw = T.SettingsWindow(options, { panel = panel, title = ..., version = ... })
    --   sw:Show(), sw:Hide(), sw:Toggle()
    -- panel: the LibAddonMenu panel, so its page redraws after a change made here.
    -- start: what a Start here button in the title bar opens (no button without it).
    -- LIB 26, the window as the addon's main window (Start here and settings in one):
    -- about: { ["Box name"] = { { title = "..." (optional), lines = { "...", ... } }, ... } } puts what
    --   the feature does on top of its page, its settings under it, and leaves out the settings
    --   page's own untitled notes and "What it does" notes, so nothing is said twice.
    -- overview: { intro = "...", sections = { { title = "...", lines = {...} }, ... } } adds an
    --   "Overview" entry at the top of the menu.
    -- gear, gearTip: the gear left of the close button (normally the game's settings page).
    -- Supported option types: checkbox, slider, dropdown, editbox, button (width "half" pairs up),
    -- description (with title), header (a small heading inside an entry) and submenu (an entry).
    ------------------------------------------------------------------------------
    -- LIB 35: steps = { { title, note, intro, controls = { options as above } }, ... } turns the
    -- window into a first-time walkthrough instead: one step at a time, no menu, with Back, Next
    -- and Skip at the bottom. note = a line in the warning color at the top of that step;
    -- intro = plain words under it. A description whose text is a function is refreshed with
    -- the step. onDone() runs when the walkthrough closes (Close, Skip, the X, Esc or sw:Hide()).
    -- sw:Show(1) opens it on step 1.
    local SW_W, SW_H, SW_MENU, SW_PAD, SW_ROW = 900, 660, 250, 18, 30
    local WK_W, WK_H = 760, 640   -- LIB 35: the walkthrough window
    local SW_WIDGET = 230   -- room on the right of a row for its check box, slider or list

    local function Value(x)
        if type(x) == "function" then return x() end
        if type(x) == "number" then return GetString(x) end
        return x
    end

    local function Plain(text)
        text = string.gsub(tostring(text or ""), "|c%x%x%x%x%x%x", "")
        return (string.gsub(text, "|r", ""))
    end

    -- The words a search looks through, for one control and everything inside it.
    local function Words(option, out)
        out[#out + 1] = Plain(Value(option.name))
        out[#out + 1] = Plain(Value(option.tooltip))
        out[#out + 1] = Plain(Value(option.text))
        out[#out + 1] = Plain(Value(option.title))
        if option.choices then
            for _, choice in ipairs(Value(option.choices) or {}) do out[#out + 1] = Plain(choice) end
        end
        for _, inner in ipairs(option.controls or {}) do Words(inner, out) end
        return out
    end

    -- Splits the option list into menu entries: each box is one, and a plain heading starts one
    -- that runs up to the next box or heading. What comes before the first box is left out (the
    -- window has its own Start here button).
    local function Entries(options, opts)
        local list, current = {}, nil
        local about = opts.about or {}
        if opts.overview then
            list[1] = { title = GetString(SI_COMPANION_MENU_OVERVIEW_TITLE), controls = {}, overview = opts.overview }
        end
        for _, option in ipairs(options) do
            if option.type == "submenu" then
                current = nil
                list[#list + 1] = { title = Plain(Value(option.furyPlain or option.name)), state = option.state,
                                    controls = option.controls or {} }
            elseif option.type == "header" and option.group then
                -- LIB 36: a group heading is a small label in the menu, not a page.
                current = nil
                list[#list + 1] = { title = Plain(Value(option.name)), group = true, controls = {} }
            elseif option.type == "header" and not option.sub then
                current = { title = Plain(Value(option.name)), state = option.state, controls = {} }
                list[#list + 1] = current
            elseif current then
                current.controls[#current.controls + 1] = option
            end
        end
        for _, entry in ipairs(list) do
            entry.about = entry.about or about[entry.title]
            local words = Words({ controls = entry.controls }, {})
            local guide = entry.about or (entry.overview and entry.overview.sections) or {}
            if entry.overview then words[#words + 1] = entry.overview.intro or "" end
            for _, section in ipairs(guide) do
                words[#words + 1] = section.title or ""
                for _, line in ipairs(section.lines or {}) do words[#words + 1] = line end
            end
            entry.words = zo_strlower(entry.title .. " " .. table.concat(words, " "))
        end
        return list
    end

    -- 2026.12.21.11: option.suggested may be a function, asked each time the row is shown, so a
    -- walkthrough can mark other switches after the player picks where they are.
    local function Suggested(option)
        local suggested = option.suggested
        if type(suggested) == "function" then return suggested() end
        return suggested
    end

    local function TipOf(option, inWalk)
        local name, text = Plain(Value(option.name)), Value(option.tooltip)
        local extra = {}
        if text and text ~= "" then extra[#extra + 1] = text end
        -- LIB 36: a walkthrough's suggestion. It is only a word: the switch stays as it is until
        -- you click it yourself.
        if inWalk and Suggested(option) then
            extra[#extra + 1] = GetString(SI_LIBFURY_SUGGESTED_FOR_A_FIRST_SETUP_IT)
        end
        local warning = Value(option.warning)
        if warning and warning ~= "" then extra[#extra + 1] = string.format(GetString(SI_LIBFURY_NOTE_WARNING), warning) end
        if option.requiresReload then extra[#extra + 1] = GetString(SI_LIBFURY_NEEDS_A_UI_RELOAD_TO_TAKE) end
        if #extra == 0 then return nil end
        if name == "" then return table.concat(extra, "\n") end
        return { title = name, text = table.concat(extra, "\n") }
    end

    local function Off(option)
        return Value(option.disabled) == true
    end

    function T.SettingsWindow(options, opts)
        opts = opts or {}
        local walk = opts.steps ~= nil   -- LIB 35: a first-time walkthrough
        local sw = { pages = {}, rows = {} }
        if walk then
            sw.entries = {}
            for index, step in ipairs(opts.steps) do
                sw.entries[index] = { title = step.title, note = step.note, intro = step.intro,
                                      controls = step.controls or {}, words = "" }
            end
        else
            sw.entries = Entries(options, opts)
            -- 2026.12.18.01: 3 or more group headings = Jump to links (see JumpTo below)
            local groups = 0
            for _, entry in ipairs(sw.entries) do
                if entry.group then
                    groups = groups + 1
                    sw.firstGroup = sw.firstGroup or entry
                end
            end
            sw.jump = groups >= 3
        end
        local name = ADDON_NAME .. (walk and "FuryWalk" or "FurySettings")
        local win, menu, menuChild, body, bodyChild, search

        ---------------------------------------------------------------- after a change
        local function Changed()
            for _, refresh in ipairs(sw.current and sw.current.refresh or {}) do refresh() end
            for _, row in ipairs(sw.rows) do row.Refresh() end
            if opts.panel and opts.panel.controlsToRefresh then
                CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", opts.panel)
            end
        end

        ---------------------------------------------------------------- one page
        local width = walk and (WK_W - 2 * SW_PAD - 28) or (SW_W - SW_MENU - 3 * SW_PAD - 28)   -- room for the scroll bar
        local count = 0
        local function NewName() count = count + 1 return name .. "C" .. count end

        local function Label(parent, font, color, w)
            local label = WINDOW_MANAGER:CreateControl(NewName(), parent, CT_LABEL)
            label:SetFont(font)
            Paint(label, color)
            label:SetWidth(w)
            return label
        end

        local function BuildPage(entry)
            local page = WINDOW_MANAGER:CreateControl(NewName(), bodyChild, CT_CONTROL)
            page:SetWidth(width)
            page.refresh = {}
            local previous, height = nil, 0
            local function Place(control, h, gap)
                if previous then
                    control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap)
                    height = height + gap
                else
                    control:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 0)
                end
                previous = control
                height = height + h
            end

            local title = Label(page, T.FONT_SECTION, T.BLUE, width)
            title:SetText(entry.title)
            Place(title, title:GetTextHeight(), 0)
            local line = T.Rect(NewName(), page, T.VIOLET, DL_CONTROLS, 1)
            line:SetDimensions(width, 2)
            T.FadeRight(line, T.VIOLET)
            Place(line, 2, 6)
            -- LIB 35: a walkthrough step's note (warning color) and its plain words.
            if entry.note then
                local note = Label(page, T.FONT_BODY, T.WARN, width)
                note:SetText(entry.note)
                Place(note, note:GetTextHeight(), 10)
            end
            if entry.intro then
                local intro = Label(page, T.FONT_BODY, T.SUB, width)
                intro:SetText(entry.intro)
                Place(intro, intro:GetTextHeight(), 10)
            end

            -- A row: the name on the left (wraps when long) and the widget on the right.
            local function Row(option, widgetHeight)
                local row = WINDOW_MANAGER:CreateControl(NewName(), page, CT_CONTROL)
                row:SetMouseEnabled(true)
                local label = Label(row, T.FONT_BODY, T.TEXT, width - SW_WIDGET - 16)
                -- LIB 36: "suggested" after the name, in a walkthrough only. A word, not a color alone.
                -- LIB 37: set before the row is measured, so a name that wraps gets its full height.
                -- 2026.12.21.11: a suggestion that can change is measured with the word on it, so the
                -- row is tall enough either way; the check box's refresh sets the real text.
                if walk and option.type == "checkbox" and (Suggested(option) or type(option.suggested) == "function") then
                    label:SetText(Plain(Value(option.name)) .. GetString(SI_LIBFURY_SUGGESTED))
                else
                    label:SetText(Plain(Value(option.name)))
                end
                label:SetAnchor(LEFT, row, LEFT, 0, 0)
                local h = zo_max(SW_ROW, label:GetTextHeight() + 8, widgetHeight or 0)
                row:SetDimensions(width, h)
                local light = T.Rect(NewName(), row, T.VIOLET, DL_BACKGROUND, 2)
                light:SetAnchor(TOPLEFT, row, TOPLEFT, -6, 0)
                light:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 6, 0)
                T.FadeRight(light, T.VIOLET, 0.16)
                light:SetHidden(true)
                row:SetHandler("OnMouseEnter", function(self)
                    light:SetHidden(false)
                    local tipText = TipOf(option, walk)
                    if tipText then T.ShowTipAt(self, tipText, BOTTOMLEFT, label, TOPLEFT, 0, -4) end
                end)
                row:SetHandler("OnMouseExit", function() light:SetHidden(true) T.HideTip() end)
                row.label = label
                Place(row, h, 4)
                return row
            end

            local function AddCheckbox(option)
                local row = Row(option)
                -- LIB 27: the game's own check box.
                local box = WINDOW_MANAGER:CreateControlFromVirtual(NewName(), row, "ZO_CheckButton")
                box:SetDimensions(20, 20)
                box:SetAnchor(RIGHT, row, RIGHT, -4, 0)
                -- On or Off in words beside the box, so it never rests on color alone.
                local word = Label(row, T.FONT_BOLD, T.SUB, 40)
                word:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
                word:SetAnchor(RIGHT, box, LEFT, -8, 0)
                local function Refresh()
                    local on = option.getFunc() == true
                    local off = Off(option)
                    ZO_CheckButton_SetCheckState(box, on)
                    ZO_CheckButton_SetEnableState(box, not off)
                    word:SetText(on and (GetString(SI_CHECK_BUTTON_ON)) or GetString(SI_CHECK_BUTTON_OFF))
                    Paint(word, off and T.MUTED or (on and T.GOOD or T.MUTED))
                    Paint(row.label, off and T.MUTED or T.TEXT)
                    if walk and type(option.suggested) == "function" then
                        if option.suggested() then
                            row.label:SetText(Plain(Value(option.name)) .. GetString(SI_LIBFURY_SUGGESTED))
                        else
                            row.label:SetText(Plain(Value(option.name)))
                        end
                    end
                end
                ZO_CheckButton_SetToggleFunction(box, function(_, checked)
                    option.setFunc(checked == true)
                    Changed()
                end)
                row:SetHandler("OnMouseUp", function(_, button, upInside)
                    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT or Off(option) then return end
                    option.setFunc(option.getFunc() ~= true)
                    PlaySound(SOUNDS.DEFAULT_CLICK)
                    Changed()
                end)
                page.refresh[#page.refresh + 1] = Refresh
            end

            local function AddSlider(option)
                local row = Row(option)
                local value = Label(row, T.FONT_BOLD, T.TEXT, 48)
                value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
                value:SetAnchor(RIGHT, row, RIGHT, -4, 0)
                -- 2026.12.19.05: the game's own slider (ZO_Slider) in both themes; Fury's theme tints
                -- its track violet, the ESO theme leaves it as the game draws it.
                local slider = WINDOW_MANAGER:CreateControlFromVirtual(NewName(), row, "ZO_Slider")
                slider:SetDimensions(SW_WIDGET - 64, 16)
                slider:SetAnchor(RIGHT, value, LEFT, -10, 0)
                slider:SetMinMax(option.min, option.max)
                slider:SetValueStep(option.step or 1)
                local track = slider:GetNamedChild("Backdrop")
                if not ESO then track:SetCenterColor(T.VOID:UnpackRGBA()) end
                local function Refresh()
                    local off = Off(option)
                    local v = option.getFunc() or option.min
                    slider:SetValue(v)
                    slider:SetEnabled(not off)
                    value:SetText(tostring(v))
                    Paint(value, off and T.MUTED or T.TEXT)
                    Paint(row.label, off and T.MUTED or T.TEXT)
                    if not ESO then track:SetEdgeColor((off and T.EDGE or T.VIOLET):UnpackRGBA()) end
                end
                slider:SetHandler("OnValueChanged", function(_, v, reason)
                    if reason == EVENT_REASON_SOFTWARE then return end
                    local step = option.step or 1
                    v = zo_round(v / step) * step
                    value:SetText(tostring(v))
                    option.setFunc(v)
                end)
                slider:SetHandler("OnSliderReleased", Changed)
                page.refresh[#page.refresh + 1] = Refresh
            end

            -- 2026.12.17.01: a dropdown that keeps several picks (only added; single pick is unchanged)
            local function AddMultiDropdown(option, row, combo, drop)
                drop:EnableMultiSelect(option.multiSelectTextFormatter or GetString(SI_COMBO_BOX_DEFAULT_MULTISELECTION_TEXT_FORMATTER),
                    option.multiSelectNoSelectionText or GetString(SI_COMBO_BOX_DEFAULT_NO_SELECTION_TEXT))
                local function Save()
                    if Off(option) then return end
                    local picked = {}
                    for _, item in ipairs(drop:GetSelectedItemData()) do picked[#picked + 1] = item.value end
                    option.setFunc(picked)
                    Changed()
                end
                local choices = Value(option.choices) or {}
                local values = Value(option.choicesValues) or choices
                for i, choice in ipairs(choices) do
                    local item = drop:CreateItemEntry(choice, Save)
                    item.value = values[i]
                    drop:AddItem(item, ZO_COMBOBOX_SUPRESS_UPDATE)
                end
                drop:UpdateItems()
                local enabled   -- what SetEnabled was last given
                local function Refresh()
                    -- 2026.12.17.03: leave the list alone when it already shows the saved picks, so an
                    -- open list stays open while you tick (resetting it after each tick closed it)
                    local saved, shown, same = {}, {}, true
                    for _, v in ipairs(option.getFunc() or {}) do saved[v] = true end
                    for _, item in ipairs(drop:GetSelectedItemData()) do
                        shown[item.value] = true
                        if not saved[item.value] then same = false end
                    end
                    for v in pairs(saved) do
                        if not shown[v] then same = false end
                    end
                    if not same then
                        -- 2026.12.17.02: SetSelectedItemByEval picks only the first match, so one call
                        -- per saved value (as LibAddonMenu does)
                        drop:ClearAllSelections()
                        for _, wanted in ipairs(option.getFunc() or {}) do
                            drop:SetSelectedItemByEval(function(item) return item.value == wanted end, true)
                        end
                        drop:RefreshSelectedItemText()
                    end
                    local on = not Off(option)
                    if on ~= enabled then
                        enabled = on
                        drop:SetEnabled(on)
                    end
                    Paint(row.label, on and T.TEXT or T.MUTED)
                end
                combo:SetHandler("OnMouseUp", function(_, button, upInside)
                    if button ~= MOUSE_BUTTON_INDEX_RIGHT or not upInside or Off(option) then return end
                    ClearMenu()
                    AddMenuItem(GetString(SI_LIBFURY_TICK_ALL), function()
                        drop:ClearAllSelections()
                        for index = 1, #drop.m_sortedItems do drop:SetSelected(index, true) end
                        drop:RefreshSelectedItemText()
                        Save()
                    end)
                    AddMenuItem(GetString(SI_LIBFURY_CLEAR_ALL), function()
                        drop:ClearAllSelections()
                        Save()
                    end)
                    ShowMenu(combo)
                end, "FurySettings")
                T.Tip(combo, function() return TipOf(option) end)
                page.refresh[#page.refresh + 1] = Refresh
            end

            local function AddDropdown(option)
                local row = Row(option)
                -- LIB 27: the game's own dropdown, with the game's own list.
                local combo = WINDOW_MANAGER:CreateControlFromVirtual(NewName(), row, "ZO_ComboBox")
                combo:SetDimensions(SW_WIDGET, 28)
                combo:SetAnchor(RIGHT, row, RIGHT, 0, 0)
                local drop = ZO_ComboBox_ObjectFromContainer(combo)
                drop:SetSortsItems(false)
                drop:SetFont(T.FONT_BODY)
                -- 2026.12.17.01: multiSelect = true, the game's own multi-pick list (like LibAddonMenu's):
                -- getFunc returns a list of choicesValues, setFunc gets one. Right-click: all or none.
                if Value(option.multiSelect) then
                    AddMultiDropdown(option, row, combo, drop)
                    return
                end
                local filled   -- the choices the list holds now, as one text
                local function Refresh()
                    local choices = Value(option.choices) or {}
                    local values = Value(option.choicesValues) or choices
                    local key = table.concat(choices, "\n")
                    if key ~= filled then
                        filled = key
                        drop:ClearItems()
                        for i, choice in ipairs(choices) do
                            local value = values[i]
                            local item = drop:CreateItemEntry(choice, function()
                                option.setFunc(value)
                                Changed()
                            end)
                            drop:AddItem(item, ZO_COMBOBOX_SUPRESS_UPDATE)
                        end
                        drop:UpdateItems()
                    end
                    local current, text = option.getFunc(), ""
                    for i, v in ipairs(values) do
                        if v == current then text = choices[i] end
                    end
                    drop:SetSelectedItem(text)
                    drop:SetEnabled(not Off(option))
                    Paint(row.label, Off(option) and T.MUTED or T.TEXT)
                end
                T.Tip(combo, function() return TipOf(option) end)
                page.refresh[#page.refresh + 1] = Refresh
            end

            local function AddEditbox(option)
                local row = Row(option)
                local back = WINDOW_MANAGER:CreateControlFromVirtual(NewName(), row, "ZO_EditBackdrop")
                back:SetDimensions(SW_WIDGET, 28)
                back:SetAnchor(RIGHT, row, RIGHT, 0, 0)
                local edit = WINDOW_MANAGER:CreateControlFromVirtual(back:GetName() .. "Edit", back, "ZO_DefaultEditForBackdrop")
                edit:SetMaxInputChars(option.maxChars or 200)
                T.SkinEdit(back, edit)
                local function Save()
                    if Off(option) then return end
                    option.setFunc(edit:GetText())
                    Changed()
                end
                edit:SetHandler("OnEnter", function(self) self:LoseFocus() end)
                edit:SetHandler("OnFocusLost", Save, "FurySettings")
                local function Refresh()
                    if not edit:HasFocus() then edit:SetText(option.getFunc() or "") end
                    edit:SetEditEnabled(not Off(option))
                    Paint(row.label, Off(option) and T.MUTED or T.TEXT)
                end
                page.refresh[#page.refresh + 1] = Refresh
            end

            local half
            local function AddButton(option)
                local isHalf = option.width == "half"
                local bw = isHalf and (width - 12) / 2 or zo_min(width, 260)
                local button = T.Button(NewName(), page, Plain(Value(option.name)), function()
                    option.func()
                    Changed()
                end, function() return TipOf(option) end, option.isDangerous and "danger" or nil)
                button:SetDimensions(bw, 30)
                if isHalf and half then
                    button:SetAnchor(LEFT, half, RIGHT, 12, 0)
                    half = nil
                else
                    Place(button, 30, 8)
                    half = isHalf and button or nil
                end
                page.refresh[#page.refresh + 1] = function() button:SetEnabled(not Off(option)) end
            end

            -- 2026121501: a note in a box of its own (Albert: "I like the separation of thought").
            -- option.box = true (blue), "warn", "good" or "accent" (violet). A thin frame in that
            -- color and a faint fill; the note's title (if any) in that color, its text inside.
            local BOX_COLORS = { warn = T.WARN, good = T.GOOD, accent = T.VIOLET }
            local BOX_PAD = 10
            local function AddBox(option, kind)
                local color = BOX_COLORS[kind] or T.BLUE
                local r, g, b = color:UnpackRGBA()
                local frame = WINDOW_MANAGER:CreateControl(NewName(), page, CT_CONTROL)
                frame:SetWidth(width)
                local fill = T.Rect(NewName(), frame, ZO_ColorDef:New(r, g, b, 0.07), DL_BACKGROUND, 1)
                fill:SetAnchorFill(frame)
                local edge = ZO_ColorDef:New(r, g, b, 0.45)
                local sides = {
                    { TOPLEFT, TOPRIGHT, 0, 1 }, { BOTTOMLEFT, BOTTOMRIGHT, 0, 1 },
                    { TOPLEFT, BOTTOMLEFT, 1, 0 }, { TOPRIGHT, BOTTOMRIGHT, 1, 0 },
                }
                for _, side in ipairs(sides) do
                    local line = T.Rect(NewName(), frame, edge, DL_BACKGROUND, 2)
                    line:SetAnchor(side[1], frame, side[1], 0, 0)
                    line:SetAnchor(side[2], frame, side[2], 0, 0)
                    if side[3] == 0 then line:SetHeight(1) else line:SetWidth(1) end
                end
                local inner = width - 2 * BOX_PAD
                local head
                local heading = Value(option.title)
                if heading and heading ~= "" then
                    head = Label(frame, T.FONT_HEADER, color, inner)
                    head:SetText(Plain(heading))
                    head:SetAnchor(TOPLEFT, frame, TOPLEFT, BOX_PAD, BOX_PAD - 2)
                end
                local label = Label(frame, T.FONT_BODY, T.SUB, inner)
                if head then
                    label:SetAnchor(TOPLEFT, head, BOTTOMLEFT, 0, 4)
                else
                    label:SetAnchor(TOPLEFT, frame, TOPLEFT, BOX_PAD, BOX_PAD - 2)
                end
                local function Fit()
                    label:SetText(Value(option.text) or "")
                    local h = label:GetTextHeight() + 2 * BOX_PAD - 4
                    if head then h = h + head:GetTextHeight() + 4 end
                    frame:SetHeight(h)
                    return h
                end
                Place(frame, Fit(), 10)
                if type(option.text) == "function" then page.refresh[#page.refresh + 1] = Fit end
            end

            local function AddText(option)
                if option.box then return AddBox(option, Value(option.box)) end
                local heading = Value(option.title)
                if heading and heading ~= "" then
                    local h = Label(page, T.FONT_HEADER, T.BLUE, width)
                    h:SetText(Plain(heading))
                    Place(h, h:GetTextHeight(), 12)
                end
                local text = Value(option.text)
                if text and text ~= "" then
                    local label = Label(page, T.FONT_BODY, T.SUB, width)
                    label:SetText(text)
                    Place(label, label:GetTextHeight(), 6)
                    -- LIB 35: words that change (a walkthrough's last step) are read again.
                    if type(option.text) == "function" then
                        page.refresh[#page.refresh + 1] = function() label:SetText(Value(option.text)) end
                    end
                end
            end

            local function AddHeading(option)
                local h = Label(page, T.FONT_HEADER, T.BLUE, width)
                h:SetText(Plain(Value(option.name)))
                Place(h, h:GetTextHeight(), 14)
            end

            -- LIB 26: what the feature does, before its settings.
            local function AddGuide(sections, intro)
                local first = true
                if intro and intro ~= "" then
                    local label = Label(page, T.FONT_BODY, T.SUB, width)
                    label:SetText(intro)
                    Place(label, label:GetTextHeight(), 10)
                    first = false
                end
                for _, section in ipairs(sections or {}) do
                    if section.title then
                        local h = Label(page, T.FONT_HEADER, T.BLUE, width)
                        h:SetText(section.title)
                        Place(h, h:GetTextHeight(), first and 10 or 14)
                        first = false
                    end
                    for _, line in ipairs(section.lines or {}) do
                        local label = Label(page, T.FONT_BODY, T.TEXT, width)
                        label:SetText(line)
                        Place(label, label:GetTextHeight(), first and 10 or 6)
                        first = false
                    end
                end
            end

            local function Add(option)
                local kind = option.type
                if kind ~= "button" then half = nil end
                -- With the guide on top, the settings page's own notes would say it twice.
                if entry.about and kind == "description" then
                    local heading = Value(option.title)
                    if not heading or heading == "" or heading == "What it does" then return end
                end
                if kind == "checkbox" then AddCheckbox(option)
                elseif kind == "slider" then AddSlider(option)
                elseif kind == "dropdown" then AddDropdown(option)
                elseif kind == "editbox" then AddEditbox(option)
                elseif kind == "button" then AddButton(option)
                elseif kind == "description" then AddText(option)
                elseif kind == "header" then AddHeading(option)
                elseif kind == "submenu" then
                    AddHeading(option)
                    for _, inner in ipairs(option.controls or {}) do Add(inner) end
                end
            end
            if entry.overview then AddGuide(entry.overview.sections, entry.overview.intro) end
            if entry.about then
                AddGuide(entry.about)
                if #entry.controls > 0 then
                    local h = Label(page, T.FONT_SECTION, T.BLUE, width)
                    h:SetText(GetString(SI_GAME_MENU_SETTINGS))
                    Place(h, h:GetTextHeight(), 20)
                    local under = T.Rect(NewName(), page, T.VIOLET, DL_CONTROLS, 1)
                    under:SetDimensions(width, 2)
                    T.FadeRight(under, T.VIOLET)
                    Place(under, 2, 4)
                end
            end
            for _, option in ipairs(entry.controls) do Add(option) end
            page:SetHeight(height + 20)
            return page
        end

        ---------------------------------------------------------------- the menu
        local function Select(entry)
            T.HideTip()
            -- Pages you are not on wait in a hidden holder, so the scroll area fits the one you see.
            if sw.current then
                sw.current:SetParent(sw.holder)
                sw.current:ClearAnchors()
            end
            local page = sw.pages[entry]
            if not page then
                page = BuildPage(entry)
                sw.pages[entry] = page
            end
            sw.selected = entry
            sw.current = page
            page:SetParent(bodyChild)
            page:ClearAnchors()
            page:SetAnchor(TOPLEFT, bodyChild, TOPLEFT, 0, 0)
            for _, refresh in ipairs(page.refresh) do refresh() end
            for _, row in ipairs(sw.rows) do row.Refresh() end
            ZO_Scroll_ResetToTop(body)
            if T.saved and not walk then T.saved.furySettingsPage = entry.title end
        end

        -- 2026.12.18.01 (Albert: too many entries to scroll): a menu with 3 or more group headings
        -- gets a "Jump to" row under the search box, one text link per group, the same look as the
        -- Jump to row on the game's settings page. A click scrolls the menu so that group's
        -- heading sits at the top. A search that hides the group is cleared first.
        local function JumpLink(parent, text, font, color, tip, onClick)
            local link = WINDOW_MANAGER:CreateControl(NewName(), parent, CT_BUTTON)
            link:SetFont(font)
            link:SetText(text)
            link:SetNormalFontColor(color:UnpackRGBA())
            link:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
            link:SetClickSound("Click")
            link:SetDimensions(link:GetLabelControl():GetTextDimensions())
            link:SetHandler("OnClicked", onClick)
            T.Tip(link, tip)
            return link
        end

        local function JumpTo(entry)
            local row
            for _, made in ipairs(sw.rows) do
                if made.entry == entry then row = made end
            end
            if not row then return end
            if search and search:GetText() ~= "" then
                -- the menu is laid out again first; scroll once that is done (next frame)
                search:SetText("")
                zo_callLater(function()
                    if not row:IsHidden() then ZO_Scroll_ScrollControlToTop(menu, row) end
                end, 0)
            elseif not row:IsHidden() then
                ZO_Scroll_ScrollControlToTop(menu, row)
            end
        end

        -- LIB 36: a group heading in the menu: a small blue label with a thin line, not clickable.
        local function GroupRow(entry, index)
            local row = WINDOW_MANAGER:CreateControl(name .. "Menu" .. index, menuChild, CT_CONTROL)
            local label = Label(row, T.FONT_SMALL, T.BLUE, SW_MENU - 24)
            label:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 6, -4)
            label:SetText(zo_strupper(entry.title))
            local line = T.Rect(row:GetName() .. "Line", row, T.EDGE, DL_BACKGROUND, 2)
            line:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 6, 0)
            line:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -6, 0)
            line:SetHeight(1)
            row:SetDimensions(SW_MENU - 12, 32)
            -- 2026.12.18.01: with Jump to links on top, every group heading but the first also
            -- has a small "Back to top" link on its right (like the settings page's headings).
            if sw.jump and entry ~= sw.firstGroup then
                label:SetWidth(SW_MENU - 24 - 84)
                local top = JumpLink(row, GetString(SI_LIBFURY_BACK_TO_TOP), T.FONT_SMALL, T.SUB,
                    GetString(SI_LIBFURY_SCROLLS_THIS_LIST_BACK_TO_THE), function() ZO_Scroll_ResetToTop(menu) end)
                top:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, -6, -4)
            end
            function row.Refresh() end
            row.entry = entry
            return row
        end

        local function MenuRow(entry, index)
            if entry.group then return GroupRow(entry, index) end
            local row = WINDOW_MANAGER:CreateControl(name .. "Menu" .. index, menuChild, CT_CONTROL)
            row:SetMouseEnabled(true)
            local light = T.Rect(row:GetName() .. "Light", row, T.VIOLET, DL_BACKGROUND, 2)
            light:SetAnchorFill(row)
            -- The entry you are on also has a violet bar on its left, so it never rests on color alone.
            local bar = T.Rect(row:GetName() .. "Bar", row, T.VIOLET, DL_CONTROLS, 3)
            bar:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 3)
            bar:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, -3)
            bar:SetWidth(3)
            local label = Label(row, T.FONT_BODY, T.SUB, SW_MENU - 66)
            label:SetAnchor(LEFT, row, LEFT, 12, 0)
            label:SetMaxLineCount(2)
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            label:SetText(entry.title)
            row:SetDimensions(SW_MENU - 12, zo_max(30, label:GetTextHeight() + 10))
            local word = Label(row, T.FONT_SMALL, T.MUTED, 34)
            word:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
            word:SetAnchor(RIGHT, row, RIGHT, -8, 0)
            local hover = false
            function row.Refresh()
                local chosen = sw.selected == entry
                light:SetHidden(not (chosen or hover))
                if ESO then
                    -- 2026.12.19.07 (Albert: the chosen entry showed as a solid white bar until the
                    -- mouse passed over it): the ESO theme uses one flat color, not a fade made
                    -- with corner colors.
                    -- 2026.12.19.09: a plain light grey, no texture (.08's game textures were teal).
                    light:SetColor(1, 1, 1, chosen and 0.16 or 0.08)
                else
                    T.FadeRight(light, T.VIOLET, chosen and 0.36 or 0.18)
                end
                bar:SetHidden(not chosen)
                Paint(label, (chosen or hover) and T.TEXT or T.SUB)
                local on
                if entry.state then on = entry.state() end
                if on == nil then
                    word:SetText("")
                else
                    word:SetText(on and (GetString(SI_CHECK_BUTTON_ON)) or GetString(SI_CHECK_BUTTON_OFF))
                    Paint(word, on and T.GOOD or T.MUTED)
                end
            end
            row:SetHandler("OnMouseEnter", function() hover = true row.Refresh() end)
            row:SetHandler("OnMouseExit", function() hover = false row.Refresh() end)
            row:SetHandler("OnMouseUp", function(_, button, upInside)
                if upInside and button == MOUSE_BUTTON_INDEX_LEFT then
                    PlaySound(SOUNDS.DEFAULT_CLICK)
                    Select(entry)
                end
            end)
            row.entry = entry
            return row
        end

        -- Lays the menu out again, keeping only the entries the search finds.
        local function Filter()
            local words = zo_strlower(search and search:GetText() or "")
            local previous, first
            -- LIB 36: a group heading shows while at least one entry under it does.
            local groupShows, group = {}, nil
            for _, row in ipairs(sw.rows) do
                if row.entry.group then
                    group = row
                elseif group and (words == "" or zo_plainstrfind(row.entry.words, words)) then
                    groupShows[group] = true
                end
            end
            for _, row in ipairs(sw.rows) do
                local show
                if row.entry.group then
                    show = groupShows[row] == true
                else
                    show = words == "" or zo_plainstrfind(row.entry.words, words)
                end
                row:SetHidden(not show)
                row:ClearAnchors()
                if show then
                    if previous then
                        row:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, 2)
                    else
                        row:SetAnchor(TOPLEFT, menuChild, TOPLEFT, 0, 0)
                    end
                    previous = row
                    if not row.entry.group then first = first or row end
                end
            end
            sw.empty:SetHidden(previous ~= nil)
            -- The page you are on stays unless the search hides it; then the first one found opens.
            if first and sw.selected and words ~= "" and not zo_plainstrfind(sw.selected.words, words) then
                Select(first.entry)
            end
        end

        ---------------------------------------------------------------- the walkthrough (LIB 35)
        local stepLabel, back, nextButton, skip
        local function Finish()
            -- LIB 36: onDone runs from the window's OnHide, so Esc and sw:Hide() count as closing too.
            if win then SCENE_MANAGER:HideTopLevel(win) end
        end
        local function GoTo(index)
            index = zo_clamp(index, 1, #sw.entries)
            sw.index = index
            Select(sw.entries[index])
            stepLabel:SetText(string.format(GetString(SI_LIBFURY_STEP_OF), index, #sw.entries))
            back:SetHidden(index == 1)
            skip:SetHidden(index == #sw.entries)
            nextButton:SetText(index == #sw.entries and (GetString(SI_DIALOG_CLOSE)) or GetString(SI_ANTIQUITY_DIGGING_FANFARE_NEXT))
        end
        local function BuildWalk()
            win = WINDOW_MANAGER:CreateTopLevelWindow(name)
            win:SetDimensions(WK_W, WK_H)
            win:SetDrawTier(T.WINDOW_TIER)
            win:SetMouseEnabled(true)
            win:SetMovable(true)
            win:SetClampedToScreen(true)
            win:SetHidden(true)
            win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
            win:SetHandler("OnHide", function()
                T.HideTip()
                if opts.onDone then opts.onDone() end
            end)
            local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
            bg:SetAnchorFill(win)
            bg:SetEdgeTexture("", 1, 1, 2)
            local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
            title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
            local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
            close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
            close:SetHandler("OnClicked", Finish)
            T.Window(win)
            T.CloseTip(close)
            T.SetTitle(win, opts.title or MENU_NAME, opts.version or "")

            -- Bottom: which step, then Skip, Back and Next.
            nextButton = T.Button(name .. "Next", win, GetString(SI_ANTIQUITY_DIGGING_FANFARE_NEXT), function()
                if sw.index >= #sw.entries then Finish() else GoTo(sw.index + 1) end
            end, GetString(SI_LIBFURY_THE_NEXT_STEP_ON_THE_LAST), "main")
            nextButton:SetDimensions(120, 30)
            nextButton:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD)
            -- LIB 2026.12.20.04: SI_GAME_MENU_BACK and SI_PROMPT_SKIP_TUTORIAL_BUTTON exist only before
            -- login (pregame strings), so Back and Skip showed no words. Back = an in-game string, Skip = our own.
            back = T.Button(name .. "Back", win, GetString(SI_GAMEPAD_BACK_OPTION), function() GoTo(sw.index - 1) end, GetString(SI_LIBFURY_THE_STEP_BEFORE))
            back:SetDimensions(110, 30)
            back:SetAnchor(RIGHT, nextButton, LEFT, -10, 0)
            skip = T.Button(name .. "Skip", win, GetString(SI_LIBFURY_SKIP), Finish,
                GetString(SI_LIBFURY_CLOSES_THIS_GUIDE_WHAT_YOU_PICKED))
            skip:SetDimensions(110, 30)
            skip:SetAnchor(RIGHT, back, LEFT, -10, 0)
            stepLabel = Label(win, T.FONT_BODY, T.MUTED, 160)
            stepLabel:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD + 4, -SW_PAD - 4)
            local split = T.Rect(name .. "Split", win, T.EDGE, DL_BACKGROUND, 2)
            split:SetAlpha(0.7)
            split:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD, -SW_PAD - 42)
            split:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD - 42)
            split:SetHeight(1)

            body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
            body:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD, 46 + 14)
            body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD - 52)
            bodyChild = body:GetNamedChild("ScrollChild")
            sw.holder = WINDOW_MANAGER:CreateControl(name .. "Holder", win, CT_CONTROL)
            sw.holder:SetHidden(true)
            SCENE_MANAGER:RegisterTopLevel(win, false)
        end

        ---------------------------------------------------------------- the window
        local SelectSaved
        local function Build(noPage)
            win = WINDOW_MANAGER:CreateTopLevelWindow(name)
            win:SetDimensions(SW_W, SW_H)
            win:SetDrawTier(T.WINDOW_TIER)
            win:SetMouseEnabled(true)
            win:SetMovable(true)
            win:SetClampedToScreen(true)
            win:SetHidden(true)
            local pos = T.saved and T.saved.furySettingsPos
            if pos then
                win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos[1], pos[2])
            else
                win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
            end
            win:SetHandler("OnMoveStop", function(self)
                if T.saved then T.saved.furySettingsPos = { self:GetLeft(), self:GetTop() } end
            end)
            win:SetHandler("OnHide", function() T.HideTip() end)

            local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", win, CT_BACKDROP)
            bg:SetAnchorFill(win)
            bg:SetEdgeTexture("", 1, 1, 2)
            local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
            title:SetAnchor(TOPLEFT, win, TOPLEFT, 20, 14)
            local close = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Close", win, "ZO_CloseButton")
            close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -12, 12)
            close:SetHandler("OnClicked", function() sw:Hide() end)
            T.Window(win)
            -- LIB 30 (Albert, as in the Guild Toolset): drag the top or bottom edge to make the
            -- window taller. The pages are laid out for its width, so the width stays.
            sw.resize = T.Resizable(win, {
                minW = SW_W, minH = SW_H, sides = "height",
                get = function() return T.saved and T.saved.furySettingsSize end,
                save = function(w, h) if T.saved then T.saved.furySettingsSize = { w = w, h = h } end end,
                moved = function() if T.saved then T.saved.furySettingsPos = { win:GetLeft(), win:GetTop() } end end,
            })
            sw.resize:Fit()
            T.CloseTip(close)
            T.SetTitle(win, opts.title or MENU_NAME, opts.version or "")
            local start, gear
            if opts.start then
                -- LIB 34: start = true makes Start here open this window's first page (the
                -- Overview), with the search box cleared so the whole menu shows.
                local onStart = opts.start
                if onStart == true then
                    onStart = function()
                        if search and search:GetText() ~= "" then search:SetText("") end
                        if sw.entries[1] then Select(sw.entries[1]) end
                    end
                end
                start = T.StartButton(win, onStart, opts.startTip or GetString(SI_LIBFURY_WHAT_EACH_FEATURE_DOES_IN_PLAIN))
            end
            if opts.gear then gear = T.Gear(win, close, opts.gear, opts.gearTip or GetString(SI_GAME_MENU_SETTINGS)) end
            -- The other Fury addons, one click each, in the title bar.
            L:NotMain(win)   -- 2026.12.21.24: a settings or Start here window is a helper window
            if T.TitleIcons then T.TitleIcons(win, gear or close, start) end

            -- Left: the search box and the menu.
            local top = 46 + 14
            -- 2026.12.21: above them, the drop-down that switches to another Fury addon's settings
            if not walk then
                local others = 0
                for _, entry in ipairs(L.all) do
                    if entry.settings then others = others + 1 end
                end
                if others >= 2 then
                    local switch = T.AddonSwitch(name .. "Switch", win, function() sw:Hide() end, SW_MENU)
                    switch:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD, top)
                    ZO_PostHookHandler(win, "OnEffectivelyShown", function() switch.Fill() end)
                    top = top + 28 + 8
                end
            end
            local searchBack = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Search", win, "ZO_EditBackdrop")
            searchBack:SetDimensions(SW_MENU, 30)
            searchBack:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD, top)
            search = WINDOW_MANAGER:CreateControlFromVirtual(name .. "SearchEdit", searchBack, "ZO_DefaultEditForBackdrop")
            T.SkinEdit(searchBack, search)
            local hint = Label(searchBack, T.FONT_BODY, T.MUTED, SW_MENU - 20)
            hint:SetText(GetString(SI_LIBFURY_SEARCH_SETTINGS))
            hint:SetAnchor(LEFT, searchBack, LEFT, 10, 0)
            hint:SetDrawLayer(DL_CONTROLS)
            hint:SetDrawLevel(10)
            search:SetHandler("OnTextChanged", function(self)
                hint:SetHidden(self:GetText() ~= "")
                Filter()
            end)
            search:SetHandler("OnEscape", function(self)
                if self:GetText() ~= "" then self:SetText("") else self:LoseFocus() end
            end)
            T.Tip(searchBack, GetString(SI_LIBFURY_TYPE_A_WORD_TO_KEEP_ONLY))

            -- 2026.12.18.01: the Jump to row, between the search box and the menu.
            local menuTop = searchBack
            if sw.jump then
                local jump = WINDOW_MANAGER:CreateControl(name .. "Jump", win, CT_CONTROL)
                jump:SetAnchor(TOPLEFT, searchBack, BOTTOMLEFT, 0, 8)
                local label = WINDOW_MANAGER:CreateControl(name .. "JumpLabel", jump, CT_LABEL)
                label:SetFont(T.FONT_BODY)
                Paint(label, T.SUB)
                label:SetText(GetString(SI_LIBFURY_JUMP_TO))
                label:SetAnchor(TOPLEFT, jump, TOPLEFT, 6, 0)
                local x, y, gap, h = 6 + label:GetTextWidth() + 10, 0, 14, label:GetTextHeight()
                for _, entry in ipairs(sw.entries) do
                    if entry.group then
                        local link = JumpLink(jump, entry.title, T.FONT_BODY, T.VIOLET,
                            string.format(GetString(SI_LIBFURY_SCROLLS_THE_LIST_TO_THE_GROUP), entry.title), function() JumpTo(entry) end)
                        local w, lh = link:GetDimensions()
                        h = zo_max(h, lh)
                        if x + w > SW_MENU and x > 6 then x, y = 6, y + h + 2 end
                        link:SetAnchor(TOPLEFT, jump, TOPLEFT, x, y)
                        x = x + w + gap
                    end
                end
                jump:SetDimensions(SW_MENU, y + h)
                menuTop = jump
            end

            menu = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Menu", win, "ZO_ScrollContainer")
            menu:SetAnchor(TOPLEFT, menuTop, BOTTOMLEFT, 0, 10)
            menu:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD, -SW_PAD)
            menu:SetWidth(SW_MENU)
            menuChild = menu:GetNamedChild("ScrollChild")
            -- 2026.12.13.01 (Albert: a settings window must not get slower to open as features are
            -- added): the menu rows you see first are made at once, the rest (below the fold) a few
            -- per frame. Before, every row was made in the click that opened the window.
            -- 2026.12.13.03 (Albert: LibAsync is required, use it wherever work is done in parts):
            -- the rest are made one row per step by a LibAsync task, which does as many steps in
            -- a frame as this computer has time for. A row made that way stays hidden until the
            -- last one is made; Filter then lays them all out.
            local MENU_FIRST = 16
            local made = 0
            local function MakeRows(upTo)
                while made < upTo and made < #sw.entries do
                    made = made + 1
                    local row = MenuRow(sw.entries[made], made)
                    sw.rows[made] = row
                    row.Refresh()
                end
            end
            MakeRows(MENU_FIRST)
            if made < #sw.entries then
                LibAsync:Create(name .. "MenuRows"):Call(function()
                    MakeRows(made + 1)
                    sw.rows[made]:SetHidden(true)
                    if made < #sw.entries then return true end
                    Filter()
                    for _, row in ipairs(sw.rows) do row.Refresh() end   -- 2026.12.19.07: see sw:Show
                    return false
                end)
            end
            sw.empty = Label(menuChild, T.FONT_BODY, T.MUTED, SW_MENU - 20)
            sw.empty:SetText(GetString(SI_LIBFURY_NOTHING_FOUND_ESC_CLEARS_THE_SEARCH))
            sw.empty:SetAnchor(TOPLEFT, menuChild, TOPLEFT, 12, 6)

            -- The line between the menu and the page.
            local split = T.Rect(name .. "Split", win, T.EDGE, DL_BACKGROUND, 2)
            split:SetAlpha(0.7)
            split:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD + SW_MENU + SW_PAD / 2, top)
            split:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD + SW_MENU + SW_PAD / 2, -SW_PAD)
            split:SetWidth(1)

            -- Right: the page of the entry you picked.
            body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
            body:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD * 2 + SW_MENU, top)
            body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD)
            bodyChild = body:GetNamedChild("ScrollChild")
            sw.holder = WINDOW_MANAGER:CreateControl(name .. "Holder", win, CT_CONTROL)
            sw.holder:SetHidden(true)

            SCENE_MANAGER:RegisterTopLevel(win, false)
            Filter()
            if not noPage then SelectSaved() end
        end
        -- Opens the page you were on last time (the first one the first time).
        function SelectSaved()
            local wanted = T.saved and T.saved.furySettingsPage
            local chosen
            for _, entry in ipairs(sw.entries) do
                if not entry.group then
                    chosen = chosen or entry
                    if entry.title == wanted then chosen = entry end
                end
            end
            if chosen then Select(chosen) end
        end

        function sw:Show(step)
            if walk then
                -- LIB 35: the walkthrough opens on the step asked for (step 1 by default).
                if not win then BuildWalk() end
                SCENE_MANAGER:ShowTopLevel(win)
                T.OnTop(win)   -- LIB 37: also when it was already open behind another window
                GoTo(step or 1)
                return
            end
            if not win then Build() elseif win:IsHidden() then sw.resize:Fit() end
            if not sw.current then SelectSaved() end   -- made ahead without its page (sw:Prebuild)
            SCENE_MANAGER:ShowTopLevel(win)
            T.OnTop(win)
            -- Settings may have changed on the game's settings page or by a key since last time.
            if sw.current then for _, refresh in ipairs(sw.current.refresh) do refresh() end end
            for _, row in ipairs(sw.rows) do row.Refresh() end
            -- 2026.12.19.07 (Albert, ESO theme: the chosen menu entry showed as a solid white bar
            -- until the mouse passed over it, which redraws it): draw the menu again once the
            -- window is on screen.
            zo_callLater(function()
                if win and not win:IsHidden() then
                    for _, row in ipairs(sw.rows) do row.Refresh() end
                end
            end, 50)
        end

        function sw:Hide()
            if win then SCENE_MANAGER:HideTopLevel(win) end
        end

        -- LIB 35: redraws the step you are on (after a change made outside the walkthrough).
        function sw:Refresh()
            if win and not win:IsHidden() then Changed() end
        end

        function sw:Toggle()
            if win and not win:IsHidden() then sw:Hide() else sw:Show() end
        end

        -- LIB 2026.12.21.05 (ESO Profiler): an addon whose main window is its settings window can
        -- have it made ahead of time, hidden, once you stand idle after login (L.Prebuild).
        function sw:Prebuild()
            if walk then return end
            -- LIB 2026.12.22.02: the window and its page are two steps (it was 0.28 s in one).
            L.Prebuild({
                function() if not win then Build(true) end end,
                function() if win and not sw.current then SelectSaved() end end,
            })
        end

        function sw:IsShown()
            return win ~= nil and not win:IsHidden()
        end

        return sw
    end

    -- 2026.12.11.03: the Lists part sits above the Command Center's early way out below, so the
    -- Command Center gets these helpers too (its Inbox uses them).
    -- Lists (2026.12.11.01): one way to filter, search, sort and select in every Fury list.
    -- Taken from Fury's Guild Toolset 2026.12.11.08 (Albert: "standardize them across the board").
    -- Everything here is new: nothing an addon already used was changed.
    --
    -- Drop-downs. A filter is a button that reads "Label: value" with an arrow and opens a menu;
    -- the pick is marked with a ticked box, never by color alone. choices = { { id =, label =,
    -- text = (optional: the menu line, e.g. with a count) }, ... }, "All" first, then A to Z.
    --   local drop = T.DropDown(name, parent)
    --   T.SetDrop(drop, { prefix = "Guild: ", choices = list, value = saved, tip = "...",
    --                     multi = true, onPick = function(value) saved = value; Refresh() end })
    -- With multi = true several lines can be ticked: value is then the first choice's id ("All")
    -- or a set { [id] = true }. T.IsPicked(value, id, allId) answers for both kinds of value, so
    -- a saved single pick from an older build keeps working.
    -- T.LayoutBar(bar, left, right) puts filters on the left and actions on the right.
    -- T.SearchBox(...) is the search box with its X; T.SearchRows and T.SortRows do the work.
    -- T.Selection() keeps rows picked with Ctrl-click and Shift-click, by key (an @name), and
    -- T.Paced runs an action on several of them one at a time.
    ------------------------------------------------------------------------------
    T.ARROW = "  |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds|t"
    T.SORT_DOWN = " |t14:14:EsoUI/Art/Miscellaneous/list_sortDown.dds:inheritcolor|t"
    T.SORT_UP = " |t14:14:EsoUI/Art/Miscellaneous/list_sortUp.dds:inheritcolor|t"
    local PICK_ON = "|t16:16:EsoUI/Art/Buttons/checkbox_checked.dds|t "
    local PICK_OFF = "|t16:16:EsoUI/Art/Buttons/checkbox_unchecked.dds|t "
    T.MULTI_HINT = GetString(SI_LIBFURY_TICK_AS_MANY_AS_YOU_LIKE)

    -- A menu line: a ticked box in front of the pick, an empty one in front of the others.
    function T.Pick(label, chosen)
        if chosen then return PICK_ON .. "|c" .. T.HEX.VIOLET .. label .. "|r" end
        return PICK_OFF .. label
    end

    -- Is `id` shown under this pick? value = nil or allId (everything), one id, or a set of ids.
    function T.IsPicked(value, id, allId)
        if type(value) == "table" then return value[id] == true end
        return value == nil or value == allId or value == id
    end

    -- Is anything picked other than "All"?
    function T.HasPick(value, allId)
        if type(value) == "table" then return next(value) ~= nil end
        return value ~= nil and value ~= allId
    end

    -- The pick after a click on `id` in a menu that takes several ticks. "All" clears the rest,
    -- and unticking the last one goes back to "All".
    function T.TogglePick(value, id, allId)
        if id == allId then return allId end
        local set = {}
        if type(value) == "table" then
            for key in pairs(value) do set[key] = true end
        elseif value ~= nil and value ~= allId then
            set[value] = true
        end
        if set[id] then set[id] = nil else set[id] = true end
        if next(set) == nil then return allId end
        return set
    end

    -- Drops picks that are no longer offered (a guild you left). Nothing left means "All".
    function T.CleanPick(choices, value, allId)
        if type(value) ~= "table" then
            for _, c in ipairs(choices) do if c.id == value then return value end end
            return allId
        end
        local set = {}
        for _, c in ipairs(choices) do
            if c.id ~= allId and value[c.id] then set[c.id] = true end
        end
        if next(set) == nil then return allId end
        return set
    end

    -- A to Z by label, with the choice whose id is allId kept first.
    function T.SortChoices(choices, allId)
        table.sort(choices, function(a, b)
            if (a.id == allId) ~= (b.id == allId) then return a.id == allId end
            return zo_strlower(a.label) < zo_strlower(b.label)
        end)
        return choices
    end

    -- What the button says after its label: the pick, "A, B" for two, "3 picked" for more.
    function T.PickText(choices, value, allId)
        local names, first = {}, nil
        for _, c in ipairs(choices) do
            if c.id == allId then first = c.label end
            if type(value) == "table" then
                if value[c.id] and c.id ~= allId then names[#names + 1] = c.label end
            elseif c.id == value and c.id ~= allId then
                names[#names + 1] = c.label
            end
        end
        if #names == 0 then return first or (choices[1] and choices[1].label) or "" end
        if #names <= 2 then return table.concat(names, ", ") end
        return string.format(GetString(SI_LIBFURY_PICKED), #names)
    end

    -- Opens the menu under `anchor`. opts.allId: the "All" choice (default: the first one).
    -- onPick(value) gets the id, or for opts.multi the new pick.
    -- 2026.12.11.03: with opts.multi every line is one of the game's own menu check boxes, and
    -- those do not close the menu: tick as many as you like, click anywhere else to close it.
    -- (Before, the menu closed after each tick and was meant to come back by itself; it did not.)
    function T.ShowChoices(anchor, choices, value, onPick, opts)
        opts = opts or {}
        local allId = opts.allId
        if allId == nil and choices[1] then allId = choices[1].id end
        ClearMenu()
        if not opts.multi then
            for _, c in ipairs(choices) do
                local chosen
                if c.id == allId then
                    chosen = not T.HasPick(value, allId)
                elseif type(value) == "table" then
                    chosen = value[c.id] == true
                else
                    chosen = value == c.id
                end
                AddMenuItem(T.Pick(c.text or c.label, chosen), function() onPick(c.id) end)
            end
            ShowMenu(anchor)
            return
        end
        local boxes = {}          -- choice id -> its check box in the open menu
        local setting = true      -- true while this code sets boxes itself (not a click)
        local function Ticked(id)
            if id == allId then return not T.HasPick(value, allId) end
            if type(value) == "table" then return value[id] == true end
            return value == id
        end
        local function Sync()
            setting = true
            for id, box in pairs(boxes) do ZO_CheckButton_SetCheckState(box, Ticked(id)) end
            setting = false
        end
        for _, c in ipairs(choices) do
            local index = AddMenuItem(c.text or c.label, function()
                if setting then return end
                if c.id == allId then
                    value = allId
                else
                    value = T.TogglePick(value, c.id, allId)
                end
                Sync()
                onPick(value)
            end, MENU_ADD_OPTION_CHECKBOX)
            local entry = ZO_Menu.items[index]
            if entry and entry.checkbox then boxes[c.id] = entry.checkbox end
        end
        Sync()
        ShowMenu(anchor)
    end

    -- A button as wide as its text (plus room each side), never narrower than `min`.
    function T.FitButton(button, min)
        -- 2026.12.11.02: the text is measured on its own (GetStringWidth), not as it is drawn now.
        -- A button narrower than its text draws the text cut off, and GetTextWidth then answers
        -- with the cut width ("Copy for Dis").
        local label = button:GetLabelControl()
        local width = 0
        if label then
            local icons = 0
            local text = tostring(label:GetText() or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
            width = math.max(label:GetStringWidth(text) + icons, label:GetTextWidth()) + 28
        end
        width = math.ceil(math.max(min or 80, width))
        button:SetWidth(width)
        return width
    end

    -- A drop-down button. Fill it (again, on every redraw) with T.SetDrop.
    function T.DropDown(name, parent)
        local button = T.Button(name, parent, "", function(self)
            local d = self.furyDrop
            if d and d.choices and #d.choices > 0 then
                HideTip()
                T.ShowChoices(self, d.choices, d.value, d.onPick, d)
            end
        end)
        T.Tip(button, function()
            local d = button.furyDrop
            if not d then return nil end
            if d.multi then return (d.tip and (d.tip .. "\n") or "") .. T.MULTI_HINT end
            return d.tip
        end)
        return button
    end

    -- d = { prefix =, choices =, value =, onPick =, tip =, multi =, allId =, min = }
    function T.SetDrop(button, d)
        if d.allId == nil and d.choices[1] then d.allId = d.choices[1].id end
        d.value = T.CleanPick(d.choices, d.value, d.allId)
        button.furyDrop = d
        button:SetText((d.prefix or "") .. T.PickText(d.choices, d.value, d.allId) .. T.ARROW)
        T.FitButton(button, d.min)
        return button
    end

    -- Filters from the left edge of `bar`, actions up to its right edge (the last one, Export /
    -- copy by the standard, at the far right). Hidden controls are skipped.
    function T.LayoutBar(bar, left, right, gap)
        gap = gap or 6
        local previous
        for _, control in ipairs(left or {}) do
            if not control:IsControlHidden() then
                control:ClearAnchors()
                if previous then
                    control:SetAnchor(LEFT, previous, RIGHT, gap, 0)
                else
                    control:SetAnchor(LEFT, bar, LEFT, 0, 0)
                end
                previous = control
            end
        end
        previous = nil
        for i = #(right or {}), 1, -1 do
            local control = right[i]
            if not control:IsControlHidden() then
                control:ClearAnchors()
                if previous then
                    control:SetAnchor(RIGHT, previous, LEFT, -gap, 0)
                else
                    control:SetAnchor(RIGHT, bar, RIGHT, 0, 0)
                end
                previous = control
            end
        end
    end

    -- The search box: a dark field with a violet edge, a grey hint and an X that empties it.
    -- onChange(text) is called once you pause typing (at once when the box is emptied).
    -- Returns the box; box.edit is the text field, box:GetSearch() the text in lower case.
    T.SEARCH_DELAY_MS = 250
    function T.SearchBox(name, parent, width, hintText, onChange, tip)
        local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_EditBackdrop")
        back:SetDimensions(width or 250, 30)
        local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Edit", back, "ZO_DefaultEditForBackdrop")
        T.SkinEdit(back, edit, T.VIOLET)
        edit:ClearAnchors()
        edit:SetAnchor(TOPLEFT, back, TOPLEFT, 8, 5)
        edit:SetAnchor(BOTTOMRIGHT, back, BOTTOMRIGHT, -30, -4)
        edit:SetMaxInputChars(60)
        local hint = WINDOW_MANAGER:CreateControl(name .. "Hint", back, CT_LABEL)
        hint:SetFont(T.FONT_BODY)
        Paint(hint, T.MUTED)
        hint:SetText(hintText or GetString(SI_MARKET_SEARCH_EDIT_DEFAULT))
        hint:SetAnchor(LEFT, back, LEFT, 10, 0)
        hint:SetDrawLayer(DL_CONTROLS)
        hint:SetDrawLevel(10)
        local clear = WINDOW_MANAGER:CreateControl(name .. "Clear", back, CT_BUTTON)
        clear:SetDimensions(22, 22)
        clear:SetAnchor(RIGHT, back, RIGHT, -5, 0)
        clear:SetNormalTexture("/esoui/art/buttons/decline_up.dds")
        clear:SetPressedTexture("/esoui/art/buttons/decline_down.dds")
        clear:SetMouseOverTexture("/esoui/art/buttons/decline_over.dds")
        clear:SetDrawLayer(DL_CONTROLS)
        clear:SetDrawLevel(11)
        clear:SetAlpha(0.5)
        clear:SetHandler("OnClicked", function()
            edit:SetText("")
            edit:LoseFocus()
            HideTip()
        end)
        T.Tip(clear, GetString(SI_LIBFURY_CLEAR_THE_SEARCH))
        local timer = name .. "Wait"
        back.furyText = ""
        edit:SetHandler("OnTextChanged", function(self)
            local text = self:GetText() or ""
            hint:SetHidden(text ~= "")
            clear:SetAlpha(text == "" and 0.5 or 1)
            if text == back.furyText then return end
            back.furyText = text
            EVENT_MANAGER:UnregisterForUpdate(timer)
            if text == "" then
                onChange(text)
                return
            end
            EVENT_MANAGER:RegisterForUpdate(timer, T.SEARCH_DELAY_MS, function()
                EVENT_MANAGER:UnregisterForUpdate(timer)
                onChange(text)
            end)
        end)
        edit:SetHandler("OnEscape", function(self)
            if self:GetText() ~= "" then self:SetText("") else self:LoseFocus() end
        end)
        if tip then T.Tip(back, tip) end
        back.edit = edit
        function back:GetSearch() return zo_strlower(zo_strtrim(self.furyText or "")) end
        return back
    end

    -- Text without color codes, icons and links (links become their plain names).
    function T.PlainText(text)
        text = tostring(text or "")
        text = text:gsub("|H[^|]*|h(.-)|h", "%1")
        text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|t[^|]*|t", "")
        text = text:gsub("[\r\n\t]+", " ")
        return zo_strtrim(text)
    end

    -- Keeps the rows that hold what was typed. getText(row) gives a row's words; without it a
    -- row's text and cells are read.
    function T.SearchRows(rows, text, getText)
        local search = zo_strlower(zo_strtrim(text or ""))
        if search == "" then return rows end
        local kept = {}
        for _, row in ipairs(rows) do
            local words
            if getText then
                words = getText(row)
            elseif row.cells or row.text then
                local parts = { tostring(row.text or "") }
                for _, cell in pairs(row.cells or {}) do parts[#parts + 1] = tostring(cell) end
                words = table.concat(parts, " ")
            end
            if words and zo_strlower(T.PlainText(words)):find(search, 1, true) then kept[#kept + 1] = row end
        end
        return kept
    end

    -- How a cell sorts, from what it says: numbers as numbers (1,000g, #12, 6.1%, 2k), dates as
    -- dates, the rest as text. Returns kind (0 number, 1 text, 2 empty) and the value.
    function T.SortKey(text)
        if type(text) == "number" then return 0, text end
        text = T.PlainText(text)
        if text == "" then return 2, "" end
        if text:find("^%d%d%d%d%-%d%d%-%d%d") then return 1, text end
        local number, suffix = L.English(text):gsub(",", ""):match("^[#]?(%-?%d+%.?%d*)([kM]?)")
        if number then return 0, tonumber(number) * (suffix == "M" and 1000000 or suffix == "k" and 1000 or 1) end
        return 1, zo_strlower(text)
    end

    -- A sorted copy of rows. getValue(row) gives the cell (text or number). Empty cells go last
    -- either way, and rows that tie keep their order.
    function T.SortRows(rows, getValue, descending)
        local keyed = {}
        for i, row in ipairs(rows) do
            local kind, key = T.SortKey(getValue(row))
            keyed[i] = { row = row, kind = kind, key = key, at = i }
        end
        table.sort(keyed, function(a, b)
            if (a.kind == 2) ~= (b.kind == 2) then return b.kind == 2 end
            if a.kind ~= b.kind then
                if descending then return a.kind > b.kind end
                return a.kind < b.kind
            end
            if a.key == b.key then return a.at < b.at end
            if descending then return a.key > b.key end
            return a.key < b.key
        end)
        local sorted = {}
        for i, entry in ipairs(keyed) do sorted[i] = entry.row end
        return sorted
    end

    -- A column heading's text: the arrow shows which column the list is sorted by, and which way.
    function T.HeadText(title, sorted, descending)
        if not sorted then return title end
        return title .. (descending and T.SORT_DOWN or T.SORT_UP)
    end

    -- Rows picked with the mouse. Ctrl-click adds or removes one row; Shift-click takes every
    -- row from the last one clicked to this one. Rows are kept by key (an @name), so the
    -- selection stays while the list is scrolled, sorted or searched.
    --   local sel = T.Selection()
    --   if sel:Click(key, keysInTheOrderShown) then Redraw() end   -- true: Ctrl or Shift was held
    T.SELECT_ON = PICK_ON
    T.SELECT_HINT = GetString(SI_LIBFURY_CTRL_CLICK_PICKS_SEVERAL_ROWS_SHIFT)
    function T.Selection()
        local sel = { keys = {}, last = nil }
        function sel:Has(key) return self.keys[key] == true end
        function sel:Count()
            local n = 0
            for _ in pairs(self.keys) do n = n + 1 end
            return n
        end
        function sel:List()
            local list = {}
            for key in pairs(self.keys) do list[#list + 1] = key end
            table.sort(list, function(a, b) return zo_strlower(tostring(a)) < zo_strlower(tostring(b)) end)
            return list
        end
        function sel:Clear()
            self.keys, self.last = {}, nil
        end
        function sel:Toggle(key)
            if self.keys[key] then self.keys[key] = nil else self.keys[key] = true end
            self.last = key
        end
        -- Keeps only the keys in `valid` ({ [key] = true }): people who left the list drop out.
        function sel:Keep(valid)
            for key in pairs(self.keys) do
                if not valid[key] then self.keys[key] = nil end
            end
        end
        function sel:Click(key, ordered)
            if IsShiftKeyDown() and self.last and ordered then
                local from, to
                for i, other in ipairs(ordered) do
                    if other == self.last then from = i end
                    if other == key then to = i end
                end
                if from and to then
                    if from > to then from, to = to, from end
                    for i = from, to do self.keys[ordered[i]] = true end
                    self.last = key
                    return true
                end
            end
            if IsShiftKeyDown() or IsControlKeyDown() then
                self:Toggle(key)
                return true
            end
            return false
        end
        return sel
    end

    -- Runs each(item, index, count) on every item, one at a time, delayMs apart (default 1.5 s),
    -- so the game's limits on roster actions are respected. onDone(count) is called at the end.
    -- Returns the job: job.stopped = true stops it before the next item.
    function T.Paced(items, each, delayMs, onDone)
        local job = { stopped = false, at = 0 }
        local count = #items
        local function Step()
            if job.stopped then return end
            job.at = job.at + 1
            if job.at > count then
                if onDone then onDone(count) end
                return
            end
            each(items[job.at], job.at, count)
            zo_callLater(Step, delayMs or 1500)
        end
        Step()
        return job
    end

    -- 2026.12.12.05: these helpers sit above the Command Center's early return below, so the
    -- Command Center gets them too (they were after it: CC's T had no BackToGame or AddMover).
    ------------------------------------------------------------------------------
    -- Back to the game (2026.12.12.01). After a pick in a menu on the HUD, or once a chat box an
    -- addon filled is sent or dropped, the cursor goes away and you play on, as when you close a
    -- window. It uses the game's own check: nothing happens while a window, a menu screen or the
    -- chat box is open, so a pick made in a window keeps the cursor. Without this the game often
    -- left the cursor up, because it only puts it away when the mouse is over no window at all.
    ------------------------------------------------------------------------------
    function T.BackToGame()
        zo_callLater(function()
            if T.ConfirmOpen and T.ConfirmOpen() then return end   -- 2026.12.12.08: a pop-up keeps it
            if SCENE_MANAGER:IsShowing("hudui") and not SCENE_MANAGER:GetNextScene() then
                SCENE_MANAGER:ConsiderExitingUIMode(true)
            end
        end, 100)
    end

    -- StartChatInput, then back to the game once the box closes (Enter sends it, Esc drops it).
    local CHAT_WATCH = ADDON_NAME .. "BackToGame"
    function T.ChatThenGame(text, channel, target)
        StartChatInput(text, channel, target)
        EVENT_MANAGER:UnregisterForUpdate(CHAT_WATCH)
        if not CHAT_SYSTEM:IsTextEntryOpen() then return end
        EVENT_MANAGER:RegisterForUpdate(CHAT_WATCH, 200, function()
            if CHAT_SYSTEM:IsTextEntryOpen() then return end
            EVENT_MANAGER:UnregisterForUpdate(CHAT_WATCH)
            T.BackToGame()
        end)
    end

    ------------------------------------------------------------------------------
    -- Move my windows (2026.12.12.03): one screen for every Fury window on the game screen, shared
    -- by all Fury addons. See LibFury:AddMover below.
    --   T.AddMover(set)     once while the addon loads; set(on) unlocks (true) or locks (false)
    --                       every window this addon has on the game screen
    --   T.StartMoving(back) the "Move my windows" button; back() runs after Done or Esc
    --   T.IsMoving()        true while that screen is up
    ------------------------------------------------------------------------------
    function T.AddMover(set) L:AddMover(ADDON_NAME, set) end
    function T.StartMoving(back) L:StartMoving(T, back) end
    function T.IsMoving() return L:IsMoving() end
    function T.StopMoving() L:StopMoving() end   -- 2026.12.12.06
    -- 2026.12.12.04: a button of this addon's own on the move banner; onClick(button)
    function T.AddMoveButton(text, onClick, tip, width) L:AddMoveButton(ADDON_NAME .. text, text, onClick, tip, width) end

    if cfg.isMenu then
        -- Fury's Command Center is that menu itself, so it lists itself nowhere and draws no
        -- title-bar icons or "isn't installed" panel of its own.
        T.MenuOpen, T.MenuSettings, T.GLYPH, T.NAME = MenuOpen, MenuSettings, GLYPH, MENU_NAME
        return T
    end

    ------------------------------------------------------------------------------
    -- Fury's Command Center (FurysCommandCenter) lists the installed Fury addons. It is optional
    -- (LIB 17/18): this addon puts itself on it when it is installed, and nothing here runs when it
    -- is not. LIB 40: the retired Fury's Addons Menu is no longer looked for. The addon's own tiles for
    -- the Command Center are registered in its own file, not here.
    ------------------------------------------------------------------------------
    local MENU_ENTRY = { name = MENU_NAME, glyph = GLYPH, open = MenuOpen, settings = MenuSettings, private = PRIVATE or nil }
    L.entries[#L.entries + 1] = MENU_ENTRY
    local host = L:Host()
    if host then host:Register(MENU_ENTRY) end
    T.MENU_NAME = MENU_NAME

    -- The other installed Fury addons as a row of small icons in a window's title bar, between its
    -- name and its version. `rightOf` is the leftmost control on the right side of the title bar,
    -- `reserve` extra width to keep free left of it, `start` the Start here button when T.StartButton
    -- did not make it. Call it after T.SetTitle. The Command Center draws them when it is installed;
    -- without it the library draws them itself (2026.12.21; before, the title stayed as it was).
    function T.TitleIcons(win, rightOf, start, reserve)
        T.CommandCenterPanel(win)
        L:MarkMain(MENU_NAME, win)   -- 2026.12.21.21: one window at a time (Windows box)
        local menuLib = L:Host()
        local info = win.furyTitle
        if not info then return end
        local opts = {
            skip = MENU_NAME,
            label = info.label,
            version = info.versionLabel,
            rightOf = rightOf,
            reserve = reserve,
            start = start,
        }
        -- 2026.12.21: without a host the library draws the same row itself (LibFury:JumpIcons)
        if menuLib then menuLib:TitleIcons(win, opts) else L:JumpIcons(T, win, opts) end
    end

    ------------------------------------------------------------------------------
    -- "Fury's Command Center isn't installed" (LIB 19): a small panel beside the window, on the
    -- side where the Fury sidebar used to be, with how to get it. It only shows while the window is
    -- open, never pops up by itself, and "Don't show again" hides it in every Fury addon.
    ------------------------------------------------------------------------------
    local CC_NAME = "Fury's Command Center"
    local CC_URL = "https://www.esoui.com/downloads/info5131-FurysCommandCenter.html"
    local PANEL_W, PANEL_PAD, PANEL_GAP = 250, 12, 6

    -- True when "Don't show again" was pressed here or in another Fury addon.
    local function PanelDismissed()
        if T.saved and T.saved.ccPanelOff then return true end
        for _, theme in ipairs(L.themes) do
            if theme ~= T and type(theme.saved) == "table" and theme.saved.ccPanelOff then return true end
        end
        return false
    end

    -- Left of the window, or right of it when there is no room on the left.
    local function PlacePanel(win, panel)
        panel:ClearAnchors()
        if (win:GetLeft() or 0) < PANEL_W + PANEL_GAP then
            panel:SetAnchor(TOPLEFT, win, TOPRIGHT, PANEL_GAP, 0)
        else
            panel:SetAnchor(TOPRIGHT, win, TOPLEFT, -PANEL_GAP, 0)
        end
    end

    function T.CommandCenterPanel(win)
        if win.furyCCPanel or L:Host() or PanelDismissed() then return end
        local name = win:GetName() .. "FuryCC"
        local width = PANEL_W - 2 * PANEL_PAD
        local panel = WINDOW_MANAGER:CreateControl(name, win, CT_CONTROL)
        panel:SetWidth(PANEL_W)
        panel:SetMouseEnabled(true)
        win.furyCCPanel = panel
        local edge = T.Rect(name .. "Edge", panel, T.EDGE, DL_BACKGROUND, 0)
        edge:SetAnchorFill(panel)
        local fill = T.Rect(name .. "Fill", panel, T.PANEL, DL_BACKGROUND, 1)
        fill:SetAnchor(TOPLEFT, panel, TOPLEFT, 1, 1)
        fill:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -1, -1)
        local line = T.Rect(name .. "Line", panel, T.VIOLET, DL_BACKGROUND, 2)
        line:SetAnchor(TOPLEFT, panel, TOPLEFT, 1, 1)
        line:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -1, 1)
        line:SetHeight(2)

        local height, previous = PANEL_PAD, nil
        local function Place(control, h, gap)
            if previous then
                control:SetAnchor(TOPLEFT, previous, BOTTOMLEFT, 0, gap)
                height = height + gap
            else
                control:SetAnchor(TOPLEFT, panel, TOPLEFT, PANEL_PAD, PANEL_PAD)
            end
            previous = control
            height = height + h
        end
        local count = 0
        local function Text(text, font, color, gap)
            count = count + 1
            local label = WINDOW_MANAGER:CreateControl(name .. "Text" .. count, panel, CT_LABEL)
            label:SetFont(font)
            label:SetWidth(width)
            Paint(label, color)
            label:SetText(text)
            Place(label, label:GetTextHeight(), gap)
            return label
        end
        local function Button(text, tip, onClick, gap)
            count = count + 1
            local button = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Button" .. count, panel, "ZO_DefaultButton")
            button:SetDimensions(width, 28)
            button:SetText(text)
            button:SetHandler("OnClicked", onClick)
            T.SkinButton(button)
            T.Tip(button, tip)
            Place(button, 28, gap)
            return button
        end

        Text(CC_NAME, T.FONT_HEADER, T.VIOLET, 0)
        Text(GetString(SI_LIBFURY_ONE_SMALL_STRIP_AND_ONE_PAGE_2),
            T.Font(L.FONT_16), T.SUB, 6)
        Text(GetString(SI_LIBFURY_TO_GET_IT_IN_MINION_SEARCH), T.Font(L.FONT_16), T.TEXT, 10)
        Text(CC_NAME, T.Font(L.FONT_18_THICK), T.GOLD, 2)
        Button(GetString(SI_LIBFURY_OPEN_ITS_ESOUI_PAGE), string.format(GetString(SI_LIBFURY_OPENS_THE_ESOUI_PAGE_OF_ADDON), CC_NAME),
            function() RequestOpenUnsafeURL(CC_URL) end, 10)
        Text(GetString(SI_LIBFURY_OR_COPY_THE_LINK_CLICK_THE), T.Font(L.FONT_16), T.MUTED, 10)
        local boxBg = WINDOW_MANAGER:CreateControlFromVirtual(name .. "LinkBg", panel, "ZO_EditBackdrop")
        boxBg:SetDimensions(width, 28)
        Place(boxBg, 28, 4)
        local box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Link", boxBg, "ZO_DefaultEditForBackdrop")
        T.SkinEdit(boxBg, box)
        box:SetText(CC_URL)
        box:SetHandler("OnFocusGained", function(self) self:SelectAll() end)
        box:SetHandler("OnMouseUp", function(self) self:SelectAll() end)
        box:SetHandler("OnTextChanged", function(self)
            if self:GetText() ~= CC_URL then self:SetText(CC_URL); self:SelectAll() end
        end)
        box:SetHandler("OnEnter", function(self) self:LoseFocus() end)
        T.Tip(boxBg, string.format(GetString(SI_LIBFURY_THE_LINK_TO_ADDON_ON_ESOUI), CC_NAME))
        Button(GetString(SI_LIBFURY_DON_T_SHOW_AGAIN), string.format(GetString(SI_LIBFURY_HIDES_THIS_PANEL_FOR_GOOD), CC_NAME),
            function()
                if T.saved then T.saved.ccPanelOff = true end
                panel:SetHidden(true)
            end, 12)
        panel:SetHeight(height + PANEL_PAD)

        PlacePanel(win, panel)
        -- Added after the window's own handlers, which keep working as before.
        ZO_PostHookHandler(win, "OnEffectivelyShown", function()
            if PanelDismissed() then panel:SetHidden(true) else PlacePanel(win, panel) end
        end)
        ZO_PostHookHandler(win, "OnMoveStop", function() PlacePanel(win, panel) end)
    end

    ------------------------------------------------------------------------------
    return T
end

--------------------------------------------------------------------------------
-- Move my windows (2026.12.12.03)
--
-- One screen to place every Fury window on the game screen against each other, whichever addon
-- it belongs to. Each addon hands over its windows once while it loads (T.AddMover). Any addon's
-- "Move my windows" button (T.StartMoving) closes the menus, puts up the game screen with the
-- cursor (the game's own "hudui"), unlocks the windows of every addon and shows a banner with
-- Done. Done, Esc or the cursor key lock them all where they are, then back() runs, so the
-- settings you came from open again. Opening another menu instead (inventory, map...) only locks
-- them. 2026.12.12.04: an addon can add its own button to the banner (LibFury:AddMoveButton).
--------------------------------------------------------------------------------
L.movers = {}     -- { id, set } per addon, in load order
L.moveButtons = {} -- { id, text, onClick, tip, width } per added banner button, in load order

local MOVE = "LibFuryMoveMode"
local moving = false
local moveBack            -- what runs after Done or Esc (reopens the settings you came from)
local moveBackNow = false -- true when the screen closed by Done, Esc or the cursor key
local moveBanner, moveFragment
local moveWatching = false

function L:AddMover(id, set)
    for i = 1, #L.movers do
        if L.movers[i].id == id then
            L.movers[i].set = set
            return
        end
    end
    L.movers[#L.movers + 1] = { id = id, set = set }
end

-- onClick(button) runs on a click; it may change the button's text with button:SetText(...).
-- Add buttons while the addon loads: the banner is built the first time the screen opens.
function L:AddMoveButton(id, text, onClick, tip, width)
    for i = 1, #L.moveButtons do
        if L.moveButtons[i].id == id then return end
    end
    L.moveButtons[#L.moveButtons + 1] = { id = id, text = text, onClick = onClick, tip = tip, width = width or 160 }
end

local function SetMovers(on)
    for i = 1, #L.movers do L.movers[i].set(on) end
end

local function MakeMoveBanner(T)
    if moveBanner then return end
    moveBanner = WINDOW_MANAGER:CreateTopLevelWindow(MOVE)
    moveBanner:SetDimensions(560, 44)
    moveBanner:SetAnchor(TOP, GuiRoot, TOP, 0, 60)
    moveBanner:SetMouseEnabled(true)
    moveBanner:SetHidden(true)
    -- 2026.12.12.06: above every box on the screen (the game windows' boxes covered Done)
    moveBanner:SetDrawTier(DT_HIGH)
    moveBanner:SetDrawLevel(100)
    local hud = T.Hud(MOVE, moveBanner)
    hud.Set(true, false)
    local label = WINDOW_MANAGER:CreateControl(MOVE .. "Text", moveBanner, CT_LABEL)
    label:SetFont(T.Font(L.FONT_18))
    T.Paint(label, T.TEXT)
    label:SetAnchor(LEFT, moveBanner, LEFT, 14, 0)
    label:SetText(GetString(SI_LIBFURY_MOVING_WINDOWS_DRAG_ANY_OF_THEM))
    local done = T.Button(MOVE .. "Done", moveBanner, GetString(SI_LIBFURY_DONE),
        -- leaving cursor mode is what Esc does too; on the game screen with the cursor, "hudui"
        -- is the base scene, so ShowBaseScene would do nothing
        function() L:StopMoving() end,
        GetString(SI_LIBFURY_LOCKS_EVERY_WINDOW_WHERE_IT_IS), "main")
    done:SetDimensions(90, 28)
    done:SetAnchor(RIGHT, moveBanner, RIGHT, -10, 0)
    -- 2026.12.12.04: the buttons addons added (LibFury:AddMoveButton), right to left before Done
    local width = zo_ceil(label:GetTextWidth()) + 14 + 24 + 90 + 10
    local last = done
    for i = #L.moveButtons, 1, -1 do
        local def = L.moveButtons[i]
        local button
        button = T.Button(MOVE .. "Extra" .. i, moveBanner, def.text, function() def.onClick(button) end, def.tip)
        button:SetDimensions(def.width, 28)
        button:SetAnchor(RIGHT, last, LEFT, -8, 0)
        last = button
        width = width + def.width + 8
    end
    moveBanner:SetWidth(width)
    moveFragment = ZO_SimpleSceneFragment:New(moveBanner)
end

-- 2026.12.14.03 (Albert: Move my windows opened on the plain game screen, no cursor, no banner).
-- Cause, in the game's own scene manager (ingamescenemanager.lua): leaving a menu for the cursor
-- screen ("hudui", the base scene while the cursor is on) counts as going back to the game, so
-- ConsiderExitingUIMode turns the cursor off and shows "hud". The click's mouse-up over the empty
-- screen does the same (OnGlobalMouseUp). Both only happen while hudUISceneHidesAutomatically is
-- true, the switch the game itself turns off for screens that must keep the cursor (housing
-- editor). So it is off while the move screen is up and back as it was after. Only the flag is
-- set: no scene is shown from here, nothing watches or repeats.
local savedHidesAutomatically

local function KeepCursor(on)
    if on then
        if savedHidesAutomatically == nil then
            savedHidesAutomatically = SCENE_MANAGER.hudUISceneHidesAutomatically
        end
        SCENE_MANAGER.hudUISceneHidesAutomatically = false
    elseif savedHidesAutomatically ~= nil then
        SCENE_MANAGER.hudUISceneHidesAutomatically = savedHidesAutomatically
        savedHidesAutomatically = nil
    end
end

local function StopMoving()
    if not moving then return end
    moving = false
    KeepCursor(false)
    HUD_UI_SCENE:RemoveFragment(moveFragment)
    moveBanner:SetHidden(true)
    SetMovers(false)
    local back = moveBackNow and moveBack
    moveBack, moveBackNow = nil, false
    if back then zo_callLater(function() back() end, 100) end
end

-- 2026.12.14.01 (Albert: Esc hid the game boxes but left his own windows unlocked, took the
-- cursor away and needed Esc again, "." and Done to get out). The game handles Esc and the cursor
-- key on the game screen in more than one way, and some of them never close "hudui" the normal
-- way, so the screen could end half way. Now Esc and the cursor keys are taken first while the
-- screen is up: one press locks every window, Fury's and the game's, and goes back to the
-- settings you came from (as Done does). Esc still closes an open pop-up first.
-- 2026.12.14.02: only the key presses are taken. The .01 watcher on the plain game screen
-- ("hud") put the cursor screen back from inside the game's own scene change, which started the
-- same change again, over and over (call depth error, then Error 318 from the cursor calls).
-- Never show a scene from inside a scene's StateChange callback.
local function TakeKey()
    if not moving then return false end
    if ZO_Dialogs_IsShowingDialog() then return false end
    L:StopMoving()
    return true
end

local function WatchMoving()
    if moveWatching then return end
    moveWatching = true
    ZO_PreHook(SCENE_MANAGER, "OnToggleGameMenuBinding", TakeKey)   -- Esc
    ZO_PreHook(SCENE_MANAGER, "OnToggleHUDUIBinding", TakeKey)      -- "." (cursor key)
    ZO_PreHook(SCENE_MANAGER, "OnToggleUIModeBinding", TakeKey)     -- the other cursor key
    HUD_UI_SCENE:RegisterCallback("StateChange", function(_, newState)
        if not moving then return end
        if newState == SCENE_HIDING then
            -- Done, Esc and the cursor key all go back to the plain game screen ("hud").
            -- 2026.12.12.07: ends right here (it waited for SCENE_HIDDEN)
            moveBackNow = SCENE_MANAGER:IsShowingNext("hud")
            StopMoving()
        elseif newState == SCENE_HIDDEN then
            StopMoving()
        end
    end)
end

function L:StartMoving(T, back)
    if moving then return end
    MakeMoveBanner(T)
    WatchMoving()
    moving, moveBack, moveBackNow = true, back, false
    KeepCursor(true)
    SetMovers(true)
    HUD_UI_SCENE:AddFragment(moveFragment)
    SCENE_MANAGER:Show("hudui")
    -- 2026.12.12.08 (Albert): from some menus the game landed on the game screen WITHOUT the
    -- cursor, so nothing showed until you pressed the cursor key. Turn the cursor on ourselves,
    -- once now and once more after the menu has closed.
    SCENE_MANAGER:SetInUIMode(true)
    zo_callLater(function()
        if moving and not SCENE_MANAGER:IsInUIMode() then
            SCENE_MANAGER:SetInUIMode(true)
            SCENE_MANAGER:Show("hudui")
        end
    end, 300)
end

function L:IsMoving()
    return moving
end

-- 2026.12.12.06: Done (and an addon's own "move" command a second time) ends the screen itself:
-- everything locks and back() runs at once, then the cursor goes away. Before, Done only asked
-- the game to leave cursor mode and waited for the screen to close, which could leave you stuck.
function L:StopMoving()
    if not moving then return end
    local back = moveBack
    moveBackNow = false
    moveBack = nil
    StopMoving()
    if back then
        zo_callLater(function() back() end, 100)
    else
        SCENE_MANAGER:SetInUIMode(false)
        if SCENE_MANAGER:IsShowing("hudui") then SCENE_MANAGER:Show("hud") end
    end
end

--------------------------------------------------------------------------------
-- Stealth mode (1.0.1, LIB 33)
--
-- For classes, streams and screen sharing: one switch that, in every Fury addon at once,
--   - hides the addons that asked for it (LibFury:New{ private = true }): their windows close and
--     won't open, their chat lines and alerts stay quiet, and Fury's Command Center leaves them
--     off its strip, title bars, Bridge and inbox;
--   - writes the accounts and characters you list ("Hidden accounts") as "Hidden", or leaves
--     them out of lists;
--   - writes gold amounts as ••• (unless you turn that part off).
-- A small "Stealth on" badge stays on screen while it is on. The switch: its key (Controls >
-- Keybindings > Fury's Addons), /furystealth, /fury stealth and the Command Center's settings.
-- What you list is kept only in this library's saved settings, on your PC.
-- Off means off: until Stealth is first turned on, nothing here is built and nothing runs.
--------------------------------------------------------------------------------
L.MASK = "•••"
L.MASK_TEXT = "|c8A86B0•••|r"
L.HIDDEN = GetString(SI_LIBFURY_HIDDEN)

local stealthHooks = {}   -- functions run with (on) each time Stealth mode is turned on or off
local guarded = {}        -- windows of the private addons
local hiddenAccounts = {} -- "@name" in lower case -> true
local hiddenWords = {}    -- every hidden name (accounts and characters) in lower case, longest first
-- 2026.12.21.32 (Albert): a hidden account hides its characters too, without typing them in.
-- Each source is fn(account) -> list of character names of that @account (any case), or nil.
local characterSources = {}

local function SavedCharacters(account)
    return L.sv and L.sv.hiddenChars and L.sv.hiddenChars[account]
end

local function ParseHidden(text)
    hiddenAccounts, hiddenWords = {}, {}
    local seen = {}
    local function Add(word)
        local key = string.lower(zo_strtrim(word or ""))
        if key ~= "" and not seen[key] then
            seen[key] = true
            hiddenWords[#hiddenWords + 1] = key
        end
    end
    for line in string.gmatch(text or "", "[^\r\n,;]+") do
        local key = string.lower(zo_strtrim(line))
        if string.sub(key, 1, 1) == "@" then hiddenAccounts[key] = true end
        Add(key)
    end
    for account in pairs(hiddenAccounts) do
        for _, source in ipairs(characterSources) do
            for _, name in ipairs(source(account) or {}) do Add(name) end
        end
    end
    table.sort(hiddenWords, function(a, b) return #a > #b end)
end

-- The characters of the account you are on, kept (only while it is a hidden account) so the
-- other accounts on this PC can hide them too.
local function SaveOwnCharacters()
    local account = string.lower(GetDisplayName())
    if not hiddenAccounts[account] then return end
    local names = {}
    for i = 1, GetNumCharacters() do
        names[#names + 1] = zo_strformat("<<1>>", (GetCharacterInfo(i)))
    end
    L.sv.hiddenChars = L.sv.hiddenChars or {}
    L.sv.hiddenChars[account] = names
    ParseHidden(L.sv.hidden)
end

-- Another addon that knows the characters of other accounts (Fury's Character Toolset) adds
-- fn(account) -> { "Name", ... } so their names are hidden with their account.
function L:AddCharacterSource(fn)
    if type(fn) ~= "function" then return end
    characterSources[#characterSources + 1] = fn
    if L.sv then ParseHidden(L.sv.hidden) end
end

--------------------------------------------------------------------------------
-- Characters, one list for every Fury addon (2026.12.22.01, one-product review C7).
-- The game only tells an addon about the characters of the account you are on. The library reads
-- that list once at login and keeps it in its saved settings, so every Fury addon reads the same
-- list, and the characters of your other accounts are known from their last login on this PC.
--   LibFury.Chars.List(account)   the characters of "@account" (yours when left out), in the
--                                 game's order: { { id = "<character id>", name =, gender =,
--                                 level =, classId =, raceId =, alliance = }, ... }. Read only.
--   LibFury.Chars.Accounts()      every "@account" seen on this PC, A to Z
--   LibFury.Chars.Find(id)        that character's entry and its "@account", or nil
--   LibFury.Chars.Name(id)        its name, or nil
-- Rule for this part: only add.
--------------------------------------------------------------------------------
local Chars = {}
L.Chars = Chars

local function GameCharacters()
    local list = {}
    for i = 1, GetNumCharacters() do
        local name, gender, level, classId, raceId, alliance, id = GetCharacterInfo(i)
        list[i] = { id = id, name = zo_strformat("<<1>>", name), gender = gender, level = level,
                    classId = classId, raceId = raceId, alliance = alliance }
    end
    return list
end

-- At login: the account you are on is read again, so a new, renamed or deleted character shows.
function Chars.Refresh()
    if not L.sv then return end
    L.sv.roster = L.sv.roster or {}
    L.sv.roster[GetDisplayName()] = GameCharacters()
end

function Chars.List(account)
    local mine = GetDisplayName()
    account = account or mine
    local saved = L.sv and L.sv.roster and L.sv.roster[account]
    if saved then return saved end
    if account == mine then return GameCharacters() end
    return {}
end

function Chars.Accounts()
    local names = {}
    for account in pairs(L.sv and L.sv.roster or {}) do names[#names + 1] = account end
    table.sort(names, function(a, b) return string.lower(a) < string.lower(b) end)
    return names
end

function Chars.Find(id)
    id = tostring(id)
    for account, list in pairs(L.sv and L.sv.roster or {}) do
        for _, entry in ipairs(list) do
            if tostring(entry.id) == id then return entry, account end
        end
    end
    return nil
end

function Chars.Name(id)
    local entry = Chars.Find(id)
    return entry and entry.name or nil
end

-- Stealth mode: a hidden account's characters are hidden from this list too.
local function RosterCharacters(account)
    local names = {}
    for name, list in pairs(L.sv and L.sv.roster or {}) do
        if string.lower(name) == account then
            for _, entry in ipairs(list) do names[#names + 1] = entry.name end
        end
    end
    return names
end

function L:IsStealth()
    return L.sv ~= nil and L.sv.stealth == true
end

-- True while Stealth is on and gold amounts are hidden (the default).
function L:HidesGold()
    return L:IsStealth() and L.sv.showGold ~= true
end

-- Is this one of the addons that hide in Stealth mode? (`name` as in its menu, "Fury's ...")
function L:IsPrivate(name)
    return L.private[name] == true
end

-- Hidden right now? `name` is an @name, or a text that starts with one ("@Name (NA Megaserver)").
function L:IsHiddenAccount(name)
    if type(name) ~= "string" or not L:IsStealth() then return false end
    local at = string.match(name, "@[^%s%(%):,|]+")
    return at ~= nil and hiddenAccounts[string.lower(at)] == true
end

-- The text with every hidden account and character written as "Hidden" (while Stealth is on).
function L:Scrub(text)
    if type(text) ~= "string" or text == "" or #hiddenWords == 0 or not L:IsStealth() then return text end
    local lower = string.lower(text)
    local filler = string.rep("\1", #L.HIDDEN)
    for _, key in ipairs(hiddenWords) do
        local from = 1
        while true do
            local a, b = string.find(lower, key, from, true)
            if not a then break end
            -- the whole name only: "@Fury" leaves "@Fury02" alone
            if string.find(string.sub(lower, b + 1, b + 1), "[%w_]") then
                from = a + 1
            else
                text = string.sub(text, 1, a - 1) .. L.HIDDEN .. string.sub(text, b + 1)
                lower = string.sub(lower, 1, a - 1) .. filler .. string.sub(lower, b + 1)
                from = a + #L.HIDDEN
            end
        end
    end
    return text
end

function L:OnStealth(fn)
    stealthHooks[#stealthHooks + 1] = fn
end

-- The hidden accounts and characters as typed, one per line.
function L:GetHiddenText()
    return L.sv and L.sv.hidden or ""
end

local function Changed()
    for _, fn in ipairs(stealthHooks) do fn(L:IsStealth()) end
end

function L:SetHiddenText(text)
    if not L.sv then return end
    L.sv.hidden = text or ""
    ParseHidden(L.sv.hidden)
    if L:IsStealth() then Changed() end
end

-- Show gold amounts even in Stealth mode? (Off: they read •••.)
function L:ShowsGold()
    return L.sv ~= nil and L.sv.showGold == true
end

function L:SetShowGold(on)
    if not L.sv then return end
    L.sv.showGold = on == true or nil
    if L:IsStealth() then Changed() end
end

local function HideWindow(win)
    SCENE_MANAGER:HideTopLevel(win)
    win:SetHidden(true)
end

-- A private addon's window: closed the moment it opens while Stealth is on. It fades in from
-- nothing, so it is gone before it shows.
function L:GuardWindow(win)
    if guarded[win] then return end
    guarded[win] = true
    win:SetHandler("OnEffectivelyShown", function()
        if L:IsStealth() then zo_callLater(function() HideWindow(win) end, 1) end
    end, "FuryStealth")
end

------------------------------------------------------------------------------
-- The badge: "Stealth on" under the compass while Stealth is on. Drag it to move it. It takes no
-- clicks, so a stray click can't turn Stealth off.
------------------------------------------------------------------------------
local BADGE_ICON = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds"
local BADGE_PAD, BADGE_H = 26, 32
local badge

local function BuildBadge()
    -- 2026.12.19.05: in the theme for all Fury addons (ESO theme: the game's tan on black)
    local eso = L:GetAllTheme() == "eso"
    local violet = eso and ZO_ColorDef:New(ZO_SELECTED_TEXT:UnpackRGBA()) or ZO_ColorDef:New("A08CFF")
    local panel = eso and ZO_ColorDef:New("0A0A08") or ZO_ColorDef:New("0F0E1F")
    local win = WINDOW_MANAGER:CreateTopLevelWindow("LibFuryStealthBadge")
    win:SetDrawTier(DT_HIGH)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetHidden(true)
    win:SetHandler("OnMoveStop", function(self) L.sv.badgeX, L.sv.badgeY = self:GetLeft(), self:GetTop() end)

    -- the panel color, fading out at both ends
    local function Half(key, leftAlpha, rightAlpha)
        local t = WINDOW_MANAGER:CreateControl("LibFuryStealthBadge" .. key, win, CT_TEXTURE)
        t:SetDrawLayer(DL_BACKGROUND)
        local r, g, b = panel:UnpackRGB()
        t:SetColor(1, 1, 1, 1)
        t:SetVertexColors(VERTEX_POINTS_TOPLEFT, r, g, b, leftAlpha)
        t:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, r, g, b, leftAlpha)
        t:SetVertexColors(VERTEX_POINTS_TOPRIGHT, r, g, b, rightAlpha)
        t:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, r, g, b, rightAlpha)
        return t
    end
    local left = Half("Left", 0, 0.9)
    left:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    left:SetAnchor(BOTTOMRIGHT, win, BOTTOM, 0, 0)
    local right = Half("Right", 0.9, 0)
    right:SetAnchor(TOPLEFT, win, TOP, 0, 0)
    right:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, 0, 0)

    local icon = WINDOW_MANAGER:CreateControl("LibFuryStealthBadgeIcon", win, CT_TEXTURE)
    icon:SetTexture(BADGE_ICON)
    icon:SetDimensions(26, 26)
    icon:SetAnchor(LEFT, win, LEFT, BADGE_PAD, 0)
    icon:SetColor(violet:UnpackRGBA())
    local label = WINDOW_MANAGER:CreateControl("LibFuryStealthBadgeLabel", win, CT_LABEL)
    label:SetFont(eso and "$(BOLD_FONT)|20|soft-shadow-thick" or L.FONT_20_THICK)
    label:SetColor(violet:UnpackRGBA())
    label:SetText(GetString(SI_LIBFURY_STEALTH_ON))
    label:SetAnchor(LEFT, icon, RIGHT, 6, 1)
    win:SetDimensions(BADGE_PAD + 26 + 6 + label:GetTextWidth() + BADGE_PAD, BADGE_H)
    if L.sv.badgeX and L.sv.badgeY then
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, L.sv.badgeX, L.sv.badgeY)
    else
        win:SetAnchor(TOP, GuiRoot, TOP, 0, 58)   -- under the compass
    end
    badge = win
end

local function ShowBadge()
    if L:IsStealth() then
        if not badge then BuildBadge() end
        badge:SetHidden(false)
    elseif badge then
        badge:SetHidden(true)
    end
end

local function Say(text)
    CHAT_ROUTER:AddSystemMessage(GetString(SI_LIBFURY_FURY_S_ADDONS) .. text)
end

function L:SetStealth(on)
    if not L.sv then return end
    on = on == true
    L.sv.stealth = on or nil
    if on then
        for win in pairs(guarded) do
            if not win:IsHidden() then HideWindow(win) end
        end
    end
    ShowBadge()
    Changed()
    if on then
        Say(GetString(SI_LIBFURY_STEALTH_MODE_IS_ON_HIDDEN_ACCOUNTS))
    else
        Say(GetString(SI_LIBFURY_STEALTH_MODE_IS_OFF_EVERYTHING_SHOWS))
    end
end

-- 2026.12.11.04: Chat messages levels, saved once per PC in LibFury_Saved.chat:
--   all = "all" | "imp" | "none" (nil = "all"), pop = true | nil,
--   addon[chatName] = level (nil = same as all), feature[chatName][id] = level (nil = same as addon).
local function ChatSaved()
    if not L.sv then return nil end
    L.sv.chat = L.sv.chat or {}
    return L.sv.chat
end

-- What the player picked at one level, nil for "Same as". No addon name = all addons ("all" if unset).
function L:GetChatLevel(chatName, feature)
    local c = L.sv and L.sv.chat
    if not chatName then return (c and c.all) or "all" end
    if not c then return nil end
    if feature then return c.feature and c.feature[chatName] and c.feature[chatName][feature] end
    return c.addon and c.addon[chatName]
end

function L:SetChatLevel(chatName, feature, level)
    local c = ChatSaved()
    if not c then return end
    if level == "same" then level = nil end
    if not chatName then
        if level == "all" then level = nil end
        c.all = level
    elseif feature then
        c.feature = c.feature or {}
        c.feature[chatName] = c.feature[chatName] or {}
        c.feature[chatName][feature] = level
    else
        c.addon = c.addon or {}
        c.addon[chatName] = level
    end
end

-- The level that counts for a line: the feature's, else the addon's, else all addons'.
function L:ChatLevel(chatName, feature)
    return (feature and L:GetChatLevel(chatName, feature)) or L:GetChatLevel(chatName) or L:GetChatLevel()
end

function L:ChatPopups()
    return (L.sv and L.sv.chat and L.sv.chat.pop) == true
end

function L:SetChatPopups(on)
    local c = ChatSaved()
    if not c then return end
    if on then c.pop = true else c.pop = nil end
end

function L:ToggleStealth()
    L:SetStealth(not L:IsStealth())
end

-- (the Stealth mode key name is in lang/en.lua)

------------------------------------------------------------------------------
-- 2026.12.17.07 (Albert): a "Fury's Addons" page in the game menu's Controls, next to Keybindings
-- (and Addon Keybinds, when libAddonKeybinds is installed). It shows every keybinding category whose
-- name starts with "Fury's ", each under its own heading, and those categories leave the other
-- pages. Built the way libAddonKeybinds builds its page: one more Controls panel that shows the
-- game's own keybindings list, filtered.
------------------------------------------------------------------------------
local KEYS_PAGE = "Fury's Addons"
local KEYS_CATEGORY = 2   -- the game's keybindings list: 1 layer heading, 2 category heading, 3 key
local keysMine = false    -- true while the Fury's Addons page is the one showing

local function IsFuryCategory(entry)
    local name = entry.data and entry.data.categoryName
    return type(name) == "string" and string.sub(name, 1, 7) == "Fury's "
end

-- Runs after the list's own filter (the game's, or libAddonKeybinds'): keeps only the Fury
-- categories on our page, and takes them off every other page.
local function ByName(a, b) return a.name < b.name end

-- Our page: the Fury headings A-Z, and the keys under each heading A-Z (Albert 2026.12.17.08).
local function FuryKeysSorted(list)
    local groups, byCategory, layer, current = {}, {}, nil, nil
    for _, entry in ipairs(list.masterList) do
        if entry.typeId == 1 then
            current = nil
            if not layer then layer = entry end
        elseif entry.typeId == KEYS_CATEGORY then
            current = nil
            if IsFuryCategory(entry) then
                local name = entry.data.categoryName
                current = byCategory[name]
                if not current then
                    current = { name = name, entry = entry, keys = {} }
                    byCategory[name] = current
                    groups[#groups + 1] = current
                end
            end
        elseif current then
            local key = entry.data and (entry.data.localizedActionName or entry.data.actionName) or ""
            current.keys[#current.keys + 1] = { name = zo_strlower(tostring(key)), entry = entry }
        end
    end
    table.sort(groups, ByName)
    local keep = {}
    if layer and #groups > 0 then keep[1] = layer end
    for _, group in ipairs(groups) do
        keep[#keep + 1] = group.entry
        table.sort(group.keys, ByName)
        for _, key in ipairs(group.keys) do keep[#keep + 1] = key.entry end
    end
    return keep
end

local function FilterFuryKeys(list)
    local data = ZO_ScrollList_GetDataList(list.list)
    local source = data
    if keysMine then source = {} end
    local keep, layer, category, inFury = {}, nil, nil, false
    if keysMine then keep = FuryKeysSorted(list) end
    for _, entry in ipairs(source) do
        if entry.typeId == 1 then
            layer, category, inFury = entry, nil, false
        elseif entry.typeId == KEYS_CATEGORY then
            category, inFury = entry, IsFuryCategory(entry)
            if inFury == keysMine then
                if layer then keep[#keep + 1] = layer; layer = nil end
                keep[#keep + 1] = entry
                category = nil
            end
        elseif inFury == keysMine then
            if layer then keep[#keep + 1] = layer; layer = nil end
            if category then keep[#keep + 1] = category; category = nil end
            keep[#keep + 1] = entry
        end
    end
    ZO_ScrollList_Clear(list.list)
    data = ZO_ScrollList_GetDataList(list.list)
    for i = 1, #keep do data[i] = keep[i] end
end

-- Added at the first login screen-load, after libAddonKeybinds (if installed) has set up its own
-- page and filter, so ours comes after it in the menu and runs after its filter.
local function AddKeysPage()
    EVENT_MANAGER:UnregisterForEvent("LibFury_KeysPage", EVENT_PLAYER_ACTIVATED)
    local manager = KEYBOARD_KEYBINDING_MANAGER or KEYBINDING_MANAGER
    local list = manager.list
    ZO_PostHook(list, "FilterScrollList", FilterFuryKeys)
    local panelId = KEYBOARD_OPTIONS.currentPanelId
    KEYBOARD_OPTIONS.currentPanelId = panelId + 1
    KEYBOARD_OPTIONS.panelNames[panelId] = KEYS_PAGE
    local function Shown()
        GAME_MENU_SCENE:AddFragment(KEYBINDINGS_FRAGMENT)
        keysMine = true
        list:RefreshFilters()
    end
    local function Left()
        GAME_MENU_SCENE:RemoveFragment(KEYBINDINGS_FRAGMENT)
        if keysMine then
            keysMine = false
            list:RefreshFilters()
        end
    end
    ZO_GameMenu_AddControlsPanel({ id = panelId, name = KEYS_PAGE, callback = Shown, unselectedCallback = Left })
    -- the menu tree is rebuilt each time the game menu opens, without calling Left
    ZO_PreHook(ZO_GameMenu_InGame.gameMenu.navigationTree, "Reset", function()
        if keysMine then
            keysMine = false
            list:RefreshFilters()
        end
    end)
end

--------------------------------------------------------------------------------
-- One product (2026.12.21)
--
-- What used to need Fury's Command Center, or was done once per addon, for any two or more Fury
-- addons: the row of jump icons in a title bar, /fury, one welcome line and one stack of alerts.
-- The Command Center stays the upgrade (strip, Bridge, inbox, tiles): with it installed, the
-- icons and /fury are its own, as before.
--------------------------------------------------------------------------------

-- The installed Fury addons, A to Z, without the ones hiding in Stealth mode and without `skip`.
function L:Installed(skip)
    local list = {}
    local stealth = L:IsStealth()
    for i = 1, #L.all do
        local entry = L.all[i]
        if entry.name ~= skip and not (stealth and L:IsPrivate(entry.name)) then list[#list + 1] = entry end
    end
    table.sort(list, function(a, b)
        local na, nb = zo_strlower(a.name), zo_strlower(b.name)
        if na ~= nb then return na < nb end
        return a.name < b.name
    end)
    return list
end

------------------------------------------------------------------------------
-- Jump icons: the other Fury addons as small icons between a window's name and its version,
-- built the first time the window shows. Left-click opens the addon, right-click its settings.
--   [glyph] Title  [icons]  v1.2.3  [Start here]  . . .  [search]  [gear]  [X]
-- opts as for a host's TitleIcons: skip, label, version, rightOf, reserve, start.
------------------------------------------------------------------------------
local JUMP_ICON, JUMP_GAP = 30, 2
local jumpRows = {}

local function LayoutJump(row)
    local opts = row.opts
    local stealth = L:IsStealth()
    local previous, shown = opts.label, 0
    for _, item in ipairs(row.icons) do
        local hide = stealth and L:IsPrivate(item.entry.name)
        item.icon:SetHidden(hide)
        if not hide then
            shown = shown + 1
            item.icon:ClearAnchors()
            item.icon:SetAnchor(LEFT, previous, RIGHT, shown == 1 and 10 or JUMP_GAP, 0)
            previous = item.icon
        end
    end
    if row.more then
        local any = false
        for _, entry in ipairs(row.rest) do
            if not (stealth and L:IsPrivate(entry.name)) then any = true end
        end
        row.more:SetHidden(not any)
        if any then
            shown = shown + 1
            row.more:ClearAnchors()
            row.more:SetAnchor(LEFT, previous, RIGHT, shown == 1 and 10 or JUMP_GAP, 0)
            previous = row.more
        end
    end
    -- the version moves right of the icons, still on the title's baseline; Start here follows
    opts.version:ClearAnchors()
    if shown > 0 then
        opts.version:SetAnchor(BOTTOMLEFT, previous, BOTTOMRIGHT, 8, -3)
    else
        opts.version:SetAnchor(BOTTOMLEFT, opts.label, BOTTOMRIGHT, 8, -5)
    end
    if row.start then
        local offset = 8 + opts.version:GetTextWidth() + 14
        local icons = shown > 0 and (10 + shown * (JUMP_ICON + JUMP_GAP) - JUMP_GAP) or 0
        row.start:ClearAnchors()
        row.start:SetAnchor(LEFT, opts.label, RIGHT, icons + offset, 0)
    end
end

function L:JumpIcons(T, win, opts)
    local built = false
    local function Build()
        if built then return end
        built = true
        -- a host that loaded after this window was made draws them, as it always did
        local host = L:Host()
        if host then host:TitleIcons(win, opts) return end
        local others = {}
        for i = 1, #L.all do
            if L.all[i].name ~= opts.skip then others[#others + 1] = L.all[i] end
        end
        table.sort(others, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
        local start = opts.start or win:GetNamedChild("StartHere")
        local left = start or opts.label
        local room = opts.rightOf:GetLeft() - (opts.reserve or 0) - left:GetRight() - 24
        local count = zo_min(#others, zo_floor(room / (JUMP_ICON + JUMP_GAP)))
        if count < 1 then return end
        -- 2026.12.21.25 (Albert, Q118): when they don't all fit, the last spot is an arrow that lists the rest
        local rest = {}
        if count < #others then
            for i = count, #others do rest[#rest + 1] = others[i] end
            count = count - 1
        end

        local row = { opts = opts, start = start, icons = {} }
        for i = 1, count do
            local entry = others[i]
            local glyph = entry.glyph or "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
            local icon = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryIcon" .. i, win, CT_BUTTON)
            icon:SetNormalTexture(glyph)
            icon:SetMouseOverTexture((string.gsub(glyph, "_up%.dds$", "_over.dds")))
            icon:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
            icon:SetHandler("OnClicked", function(_, button)
                if button == MOUSE_BUTTON_INDEX_RIGHT then
                    if entry.settings then entry.settings() end
                else
                    entry.open()
                end
            end)
            T.Tip(icon, entry.name .. "\n" .. GetString(SI_LIBFURY_JUMP_TIP))
            icon:SetDimensions(JUMP_ICON, JUMP_ICON)
            icon:SetDrawLayer(DL_CONTROLS)
            icon:SetDrawLevel(1)
            row.icons[i] = { icon = icon, entry = entry }
        end
        if #rest > 0 then
            local more = WINDOW_MANAGER:CreateControl(win:GetName() .. "FuryIconMore", win, CT_BUTTON)
            more:SetDimensions(JUMP_ICON, JUMP_ICON)
            more:SetDrawLayer(DL_CONTROLS)
            more:SetDrawLevel(1)
            local arrow = WINDOW_MANAGER:CreateControl(nil, more, CT_TEXTURE)
            arrow:SetTexture("EsoUI/Art/Miscellaneous/list_sortDown.dds")
            arrow:SetDimensions(16, 16)
            arrow:SetAnchor(CENTER, more, CENTER, 0, 1)
            more:SetHandler("OnClicked", function()
                ClearMenu()
                for _, entry in ipairs(rest) do
                    if not (L:IsStealth() and L:IsPrivate(entry.name)) then AddMenuItem(entry.name, function() entry.open() end) end
                end
                ShowMenu(more)
            end)
            T.Tip(more, GetString(SI_LIBFURY_JUMP_MORE))
            row.more, row.rest = more, rest
        end
        if #jumpRows == 0 then
            -- an addon that hides in Stealth mode leaves no gap
            L:OnStealth(function() for _, r in ipairs(jumpRows) do LayoutJump(r) end end)
        end
        jumpRows[#jumpRows + 1] = row
        LayoutJump(row)
    end
    ZO_PreHookHandler(win, "OnEffectivelyShown", Build)
    if not win:IsHidden() then Build() end
end

------------------------------------------------------------------------------
-- /fury without a host: lists the installed Fury addons; "/fury ledger" opens the one with
-- that word in its name. Set once you are in the world, only with two or more Fury addons and
-- only when no addon (the Command Center) took the command.
------------------------------------------------------------------------------
local function FurySay(text)
    local T = L.themes[1]
    CHAT_ROUTER:AddSystemMessage((T and T.TAG or "|cA08CFF") .. "[Fury]|r " .. text)
end

local function FurySlash(text)
    local word = zo_strlower(zo_strtrim(text or ""))
    if word == "stealth" then L:ToggleStealth() return end
    local list = L:Installed()
    if word == "move" and list[1] then list[1].theme.StartMoving() return end
    if word ~= "" and word ~= "help" then
        for _, entry in ipairs(list) do
            if zo_plainstrfind(zo_strlower(entry.chat), word) then entry.open() return end
        end
        FurySay(string.format(GetString(SI_LIBFURY_FURY_NO_MATCH), word))
    end
    FurySay(GetString(SI_LIBFURY_FURY_LIST))
    for _, entry in ipairs(list) do FurySay("  " .. entry.name) end
end

------------------------------------------------------------------------------
-- The welcome line (T.Welcome). One new addon: its own line, as before. Several in one login:
-- one line that names them, in place of one line each.
------------------------------------------------------------------------------
local welcomes, welcomeTurn = {}, 0

function L:QueueWelcome(T, name, text)
    welcomes[#welcomes + 1] = { T = T, name = name, text = text }
    welcomeTurn = welcomeTurn + 1
    local turn = welcomeTurn
    zo_callLater(function()
        if turn ~= welcomeTurn then return end   -- another one came in: its timer prints them all
        local list = welcomes
        welcomes = {}
        local stealth = L:IsStealth()
        local shown = {}
        for _, w in ipairs(list) do
            if not (stealth and L:IsPrivate(w.name)) then shown[#shown + 1] = w end
        end
        if #shown == 0 then return end
        if #shown == 1 then
            shown[1].T.Chat(shown[1].text, nil, "minor")
            return
        end
        table.sort(shown, function(a, b) return a.name < b.name end)
        local names = {}
        for i, w in ipairs(shown) do names[i] = w.name end
        shown[1].T.ChatAs("Fury", string.format(GetString(SI_LIBFURY_WELCOME_MANY), table.concat(names, ", ")), nil, "minor")
    end, 2500)
end

------------------------------------------------------------------------------
-- The alert stack (T.Alert): the alerts of every Fury addon in one place, the newest on top at
-- full size, up to three lines, each with its addon's icon and name. Older lines sit lower,
-- smaller and fainter; a fourth alert pushes the oldest out; an addon's new alert replaces its
-- own earlier one. One position for all, moved in Move my windows. The mouse goes through it.
------------------------------------------------------------------------------
local ALERT_ID = "LibFuryAlerts"
local ALERT_W, ALERT_H, ALERT_FADE_MS = 760, 170, 250
local ALERT_LOOK = {
    { text = 40, who = 22, icon = 32, h = 50, alpha = 1 },
    { text = 30, who = 18, icon = 26, h = 40, alpha = 0.92 },
    { text = 24, who = 16, icon = 22, h = 34, alpha = 0.8 },
}
local alertStack, alertRows = {}, {}
local alertBox, alertWash, alertHud
local alertTicking, alertMoving = false, false

local function AlertBuild(T)
    if alertBox then return end
    alertWash = WINDOW_MANAGER:CreateTopLevelWindow(ALERT_ID .. "Wash")
    alertWash:SetAnchorFill(GuiRoot)
    alertWash:SetMouseEnabled(false)
    alertWash:SetDrawTier(DT_HIGH)
    alertWash:SetHidden(true)
    alertWash.tint = WINDOW_MANAGER:CreateControl(ALERT_ID .. "WashTint", alertWash, CT_TEXTURE)
    alertWash.tint:SetAnchorFill(alertWash)
    alertWash.tint:SetDrawLayer(DL_BACKGROUND)

    local box = WINDOW_MANAGER:CreateTopLevelWindow(ALERT_ID)
    box:SetDimensions(ALERT_W, ALERT_H)
    box:SetDrawTier(DT_HIGH)
    box:SetDrawLevel(2)
    box:SetMouseEnabled(false)
    box:SetMovable(false)
    box:SetClampedToScreen(true)
    box:SetHidden(true)
    local pos = L.sv and L.sv.alertPos
    if pos then
        box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, pos[1], pos[2])
    else
        -- the top line's middle where every addon's alert was: screen center, 160 up
        box:SetAnchor(TOP, GuiRoot, CENTER, 0, -160 - ALERT_LOOK[1].h / 2)
    end
    box:SetHandler("OnMoveStop", function(self)
        if L.sv then L.sv.alertPos = { self:GetLeft(), self:GetTop() } end
    end)
    alertBox = box
    alertHud = T.Hud(ALERT_ID, box)
    box.hint = WINDOW_MANAGER:CreateControl(ALERT_ID .. "Hint", box, CT_LABEL)
    box.hint:SetFont(T.Font(L.FONT_18))
    T.Paint(box.hint, T.SUB)
    box.hint:SetText(GetString(SI_LIBFURY_ALERTS_HERE))
    box.hint:SetAnchor(CENTER, box, CENTER, 0, 0)
    box.hint:SetHidden(true)

    for i, look in ipairs(ALERT_LOOK) do
        local name = ALERT_ID .. "Row" .. i
        local row = WINDOW_MANAGER:CreateControl(name, box, CT_CONTROL)
        row:SetHidden(true)
        -- a dark band behind the line, fading out at both ends
        local function Half(key, leftAlpha, rightAlpha)
            local t = WINDOW_MANAGER:CreateControl(name .. key, row, CT_TEXTURE)
            t:SetDrawLayer(DL_BACKGROUND)
            t:SetColor(1, 1, 1, 1)
            t:SetVertexColors(VERTEX_POINTS_TOPLEFT, 0, 0, 0, leftAlpha)
            t:SetVertexColors(VERTEX_POINTS_BOTTOMLEFT, 0, 0, 0, leftAlpha)
            t:SetVertexColors(VERTEX_POINTS_TOPRIGHT, 0, 0, 0, rightAlpha)
            t:SetVertexColors(VERTEX_POINTS_BOTTOMRIGHT, 0, 0, 0, rightAlpha)
            return t
        end
        local left = Half("Left", 0, 0.55)
        left:SetAnchor(TOPLEFT, row, TOPLEFT, -90, 2)
        left:SetAnchor(BOTTOMRIGHT, row, BOTTOM, 0, -2)
        local right = Half("Right", 0.55, 0)
        right:SetAnchor(TOPLEFT, row, TOP, 0, 2)
        right:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 90, -2)
        local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", row, CT_TEXTURE)
        icon:SetDimensions(look.icon, look.icon)
        icon:SetAnchor(LEFT, row, LEFT, 0, 0)
        local who = WINDOW_MANAGER:CreateControl(name .. "Who", row, CT_LABEL)
        who:SetAnchor(LEFT, icon, RIGHT, 8, 0)
        local text = WINDOW_MANAGER:CreateControl(name .. "Text", row, CT_LABEL)
        text:SetAnchor(LEFT, who, RIGHT, 12, 0)
        local sub
        if i == 1 then
            -- the newest line keeps its smaller second line, centered under it
            sub = WINDOW_MANAGER:CreateControl(name .. "Sub", row, CT_LABEL)
            sub:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            sub:SetAnchor(TOP, row, BOTTOM, 0, 2)
        end
        alertRows[i] = { row = row, icon = icon, who = who, text = text, sub = sub }
    end
end

local function AlertRender()
    local y = 0
    for i = 1, #ALERT_LOOK do
        local r, entry, look = alertRows[i], alertStack[i], ALERT_LOOK[i]
        r.row:SetHidden(entry == nil)
        if entry then
            local T = entry.T
            r.icon:SetTexture(entry.glyph)
            T.Paint(r.icon, T.VIOLET)
            r.who:SetFont(T.Font("$(ANTIQUE_FONT)|" .. look.who .. "|outline"))
            T.Paint(r.who, T.SUB)
            r.who:SetText(entry.who)
            r.text:SetFont(i == 1 and T.FONT_ALERT or T.Font("$(ANTIQUE_FONT)|" .. look.text .. "|outline"))
            T.Paint(r.text, entry.level == "bad" and T.BAD or entry.level == "warn" and T.WARN
                or entry.level == "good" and T.GOOD or T.TEXT)
            r.text:SetText(entry.text)
            r.row:SetDimensions(look.icon + 8 + r.who:GetTextWidth() + 12 + r.text:GetTextWidth(), look.h)
            r.row:ClearAnchors()
            r.row:SetAnchor(TOP, alertBox, TOP, 0, y)
            y = y + look.h
            if r.sub then
                local has = type(entry.sub) == "string" and entry.sub ~= ""
                r.sub:SetHidden(not has)
                if has then
                    r.sub:SetFont(T.FONT_FLOAT)
                    T.Paint(r.sub, T.SUB)
                    r.sub:SetText(entry.sub)
                    y = y + r.sub:GetTextHeight() + 6
                end
            end
        end
    end
    local top = alertStack[1]
    if top and top.wash then
        top.T.Paint(alertWash.tint, top.T.VIOLET)
        alertWash.tint:SetAlpha(0.18)
    end
end

local function AlertTick()
    local now = GetGameTimeMilliseconds()
    local gone = false
    for i = #alertStack, 1, -1 do
        if now >= alertStack[i].ends + ALERT_FADE_MS then
            table.remove(alertStack, i)
            gone = true
        end
    end
    if gone then AlertRender() end
    for i = 1, #alertStack do
        local entry = alertStack[i]
        local fade = now < entry.ends and 1 or zo_max(0, 1 - (now - entry.ends) / ALERT_FADE_MS)
        alertRows[i].row:SetAlpha(ALERT_LOOK[i].alpha * fade)
        if i == 1 then
            alertWash:SetHidden(not entry.wash)
            alertWash:SetAlpha(fade)
        end
    end
    if #alertStack == 0 then
        EVENT_MANAGER:UnregisterForUpdate(ALERT_ID)
        alertTicking = false
        alertWash:SetHidden(true)
        if not alertMoving then alertBox:SetHidden(true) end
    end
end

-- Move my windows: the stack's place shows as a framed box you can drag.
local function AlertMove(on)
    if not alertBox then
        if not on or not L.themes[1] then return end
        AlertBuild(L.themes[1])
    end
    alertMoving = on == true
    alertHud.Set(alertMoving, alertMoving)
    alertBox.hint:SetHidden(not alertMoving or #alertStack > 0)
    alertBox:SetMouseEnabled(alertMoving)
    alertBox:SetMovable(alertMoving)
    alertBox:SetHidden(not alertMoving and #alertStack == 0)
end

-- who = the addon's short name, glyph = its icon; the rest as T.Alert got it.
function L:PushAlert(T, who, glyph, text, level, ms, sub, tint)
    AlertBuild(T)
    -- its place joins Move my windows once any addon has alerted on this PC
    L:AddMover(ALERT_ID, AlertMove)
    if L.sv then L.sv.alertSeen = true end
    for i = #alertStack, 1, -1 do
        if alertStack[i].T == T then table.remove(alertStack, i) end
    end
    table.insert(alertStack, 1, {
        T = T, who = who or "", glyph = glyph or "EsoUI/Art/MainMenu/menuBar_collections_up.dds",
        text = text or "", level = level, sub = sub,
        ends = GetGameTimeMilliseconds() + (ms or 900),
        -- in combat the screen tint is left off, so the fight stays clear, unless `tint` asks for it
        wash = tint == true or not IsUnitInCombat("player"),
    })
    while #alertStack > #ALERT_LOOK do table.remove(alertStack) end
    AlertRender()
    alertBox.hint:SetHidden(true)
    alertBox:SetHidden(false)
    if not alertTicking then
        alertTicking = true
        EVENT_MANAGER:RegisterForUpdate(ALERT_ID, 50, AlertTick)
    end
    AlertTick()
end

-- Once you are in the world: /fury (only when free and there are two or more Fury addons), and
-- the alert stack's place in Move my windows when an addon has alerted before.
local function OneProductReady()
    EVENT_MANAGER:UnregisterForEvent("LibFury_OneProduct", EVENT_PLAYER_ACTIVATED)
    if SLASH_COMMANDS["/fury"] == nil and not L:Host() and #L.all >= 2 then
        SLASH_COMMANDS["/fury"] = FurySlash
    end
    if L.sv and L.sv.alertSeen then L:AddMover(ALERT_ID, AlertMove) end
end

------------------------------------------------------------------------------
-- 2026.12.21.27 (Albert: Inventory Ledger is now Fury's Inventory Toolset): settings saved under an
-- addon's old name move to its new name once. LibFury moves its own (theme and one-window choices);
-- Fury's Command Center calls LibFury:MoveRenamed for the addons it hides. Old name = new name.
------------------------------------------------------------------------------
L.RENAMED = { ["Fury's Inventory Ledger"] = "Fury's Inventory Toolset", ["Fury's Character Tracker"] = "Fury's Character Toolset" }

function L:MoveRenamed(tbl)
    if type(tbl) ~= "table" then return end
    for old, new in pairs(L.RENAMED) do
        if tbl[old] ~= nil then
            if tbl[new] == nil then tbl[new] = tbl[old] end
            tbl[old] = nil
        end
    end
end

local function OnLoaded(_, name)
    if name ~= "LibFury" then return end
    EVENT_MANAGER:UnregisterForEvent("LibFury", EVENT_ADD_ON_LOADED)
    -- 2026.12.15.02 (Baertram's review): slash commands are set here, at add-on loaded, not at file level.
    SLASH_COMMANDS["/furystealth"] = function() L:ToggleStealth() end
    -- 2026.12.13 (Albert, Z1/G3): f names for every slash command. The f name is only set when no other addon has it; the old name keeps working.
    if SLASH_COMMANDS["/fstealth"] == nil then SLASH_COMMANDS["/fstealth"] = SLASH_COMMANDS["/furystealth"] end
    -- nil only on a first install (no saved file yet); read here, after the add-on loaded
    if LibFury_Saved == nil then LibFury_Saved = {} end
    L.sv = LibFury_Saved
    if L.sv.look then L:MoveRenamed(L.sv.look.per) end
    if L.sv.windows then L:MoveRenamed(L.sv.windows.per) end
    characterSources[#characterSources + 1] = SavedCharacters
    Chars.Refresh()
    characterSources[#characterSources + 1] = RosterCharacters
    ParseHidden(L.sv.hidden)
    SaveOwnCharacters()
    ShowBadge()
    EVENT_MANAGER:RegisterForEvent("LibFury_KeysPage", EVENT_PLAYER_ACTIVATED, AddKeysPage)
    EVENT_MANAGER:RegisterForEvent("LibFury_OneProduct", EVENT_PLAYER_ACTIVATED, OneProductReady)
end
EVENT_MANAGER:RegisterForEvent("LibFury", EVENT_ADD_ON_LOADED, OnLoaded)

------------------------------------------------------------------------------
-- Auto invite (2026.12.13.04, Albert): invite by code, once, for every Fury addon.
--
-- Anyone who types your code in a chat you listen in (your guilds, officer chats with their
-- guild, and public chat if you tick it), or whispers it to you, gets a group invite while you
-- lead the group or are solo. Fill to says how far it goes. Until now this lived in Fury's Guild
-- Toolset (Events, "Auto group"); it moved here so Fury's Quality of Life can show it too
-- without the Toolset. Both show the same panel and share one setting and one listener.
--
-- An addon that shows it:
--   LibFury.Invite:AddHost({ name = "Guild Toolset", active = function() return on end,
--       chat = function(text, kind) ... end, open = function() ... end })
--     active  true while that addon's Auto invite is turned on (its setting)
--     chat    prints one line as that addon (kind "minor" or nil); the first active host prints
--     open    shows that addon's Auto invite page (the Command Center tile uses the first one)
--   LibFury.Invite:HostChanged()        call after a host's active changes
--   LibFury.Invite:SetEventSource(fn)   fn() -> nil or { title =, size =, minCP = }: a pasted
--                                       event (Guild Toolset); adds "The event's group" to Fill to
--   LibFury.Invite:Seed(t)              first-time settings from an older home (Guild Toolset)
--   LibFury.Invite:Panel(T, parent, name, opts)   builds the panel with that addon's look
--   LibFury.Invite:OnChange(fn)         fn() after any change (tab titles and the like)
-- Settings are kept in LibFury_Saved.invite, once per PC. Being on is never saved: it starts
-- turned off at every login and /reloadui, and turns off when you leave the group.
------------------------------------------------------------------------------
local I = { hosts = {}, panels = {}, watchers = {} }
L.Invite = I

local INVITE_EVENT = "LibFury_Invite"
local KICK_EVENT = "LibFury_InviteKick"
local KICK_CHECK_MS = 30000
local MAX_GROUP = 12
local CODE_MAX_CHARS = 30
local AD_DEFAULT = GetString(SI_LIBFURY_WANT_IN_TYPE_CODE_IN_CHAT)
local AD_MAX_CHARS = 350   -- a chat line's limit
local AD_MAX_COUNT = 10    -- 2026.12.18.02: saved code ads
local FILL_SIZES = { ia = 2, group = 4, trial = 12 }
local GUILD_CHANNELS = {
    [CHAT_CHANNEL_GUILD_1] = 1, [CHAT_CHANNEL_GUILD_2] = 2, [CHAT_CHANNEL_GUILD_3] = 3,
    [CHAT_CHANNEL_GUILD_4] = 4, [CHAT_CHANNEL_GUILD_5] = 5,
    [CHAT_CHANNEL_OFFICER_1] = 1, [CHAT_CHANNEL_OFFICER_2] = 2, [CHAT_CHANNEL_OFFICER_3] = 3,
    [CHAT_CHANNEL_OFFICER_4] = 4, [CHAT_CHANNEL_OFFICER_5] = 5,
}
local PUBLIC_CHANNELS = {
    [CHAT_CHANNEL_SAY] = true, [CHAT_CHANNEL_YELL] = true, [CHAT_CHANNEL_ZONE] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_1] = true, [CHAT_CHANNEL_ZONE_LANGUAGE_2] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_3] = true, [CHAT_CHANNEL_ZONE_LANGUAGE_4] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_5] = true, [CHAT_CHANNEL_ZONE_LANGUAGE_6] = true,
    [CHAT_CHANNEL_ZONE_LANGUAGE_7] = true,
}
local PUBLIC = "pub"   -- the Public chat pick in Listen in
local ALL = "all"

-- Saved settings: code, fill, kick, minutes, listen ("all" or a set of guildIds and "pub"),
-- warned (the one-time public chat note was shown), seeded (settings were set at least once).
local function S()
    L.sv = L.sv or LibFury_Saved or {}
    L.sv.invite = L.sv.invite or {}
    return L.sv.invite
end

-- Runtime only: on, size (a picked size), dynamic, event (The event's group picked), paused, pending, seen, offlineSince.
local run = {}

------------------------------------------------------------------------------
-- Hosts, the event and change notes
------------------------------------------------------------------------------
function I:AddHost(host)
    self.hosts[#self.hosts + 1] = host
    if not self.groupWait then
        self.groupWait = true
        EVENT_MANAGER:RegisterForEvent("LibFury_InviteGroupPage", EVENT_PLAYER_ACTIVATED, function()
            EVENT_MANAGER:UnregisterForEvent("LibFury_InviteGroupPage", EVENT_PLAYER_ACTIVATED)
            I:HookGroupPage()
        end)
    end
end

function I:ActiveHost()
    for _, host in ipairs(self.hosts) do
        if host.active() then return host end
    end
    return nil
end

function I:HostChanged()
    if run.on and not self:ActiveHost() then self:TurnOff(GetString(SI_LIBFURY_AUTO_INVITE_IS_OFF_TURNED_OFF)) end
    self:Changed()
end

function I:SetEventSource(fn)
    self.eventSource = fn
end

function I:Event()
    return self.eventSource and self.eventSource() or nil
end

function I:OnChange(fn)
    self.watchers[#self.watchers + 1] = fn
end

function I:Changed()
    for _, panel in ipairs(self.panels) do
        if not panel.root:IsHidden() then panel:Update() end
    end
    for _, fn in ipairs(self.watchers) do fn() end
end

-- One chat line, from the first addon that has Auto invite turned on.
function I:Say(text, kind)
    local host = self:ActiveHost() or self.hosts[1]
    if host then host.chat(text, kind) end
end

-- Older settings, the first time only (Guild Toolset hands over its Events settings).
-- t = { code =, fill =, kick =, minutes =, guilds = { [guildId] = true } }
function I:Seed(t)
    local s = S()
    if s.seeded then return end
    s.seeded = true
    s.code = t.code
    s.fill = t.fill
    s.kick = t.kick
    s.minutes = t.minutes
    if t.guilds and next(t.guilds) ~= nil then
        local set = {}
        for guildId in pairs(t.guilds) do set[guildId] = true end
        s.listen = set
    end
end

------------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------------
function I:Code() return S().code or "X" end

-- Code ad (2026.12.13.05): the line Copy code ad puts in the chat box. {code} is swapped for the code.
-- 2026.12.18.02 (Albert): more than one. Saved in .ads (a list, in the order made) and .adPick
-- (the one Copy code ad uses). The one older .ad becomes Ad 1; .ad itself is left as it was.
-- Ad(), AdText() and SetAd() work on the picked ad, as before (only added).
local function Ads()
    local s = S()
    if type(s.ads) ~= "table" then s.ads = { s.ad or AD_DEFAULT } end
    return s.ads
end
function I:AdCount()
    local ads, n = Ads(), 0
    while ads[n + 1] ~= nil do n = n + 1 end
    return n
end
function I:AdPick()
    local pick = S().adPick
    if type(pick) ~= "number" or pick < 1 or pick > self:AdCount() then pick = 1 end
    return pick
end
function I:Ad(index) return Ads()[index or self:AdPick()] or AD_DEFAULT end
function I:AdText(template)
    if type(template) ~= "string" then template = self:Ad() end
    return (string.gsub(template, "{code}", function() return self:Code() end))
end
function I:SetAd(text, index)
    text = zo_strtrim(text or "")
    if text == "" then text = AD_DEFAULT end
    index = index or self:AdPick()
    local ads = Ads()
    if index < 1 or index > self:AdCount() or ads[index] == text then self:Changed() return end
    ads[index] = text
    S().seeded = true
    self:Changed()
end
function I:PickAd(index)
    if type(index) == "number" and index >= 1 and index <= self:AdCount() then S().adPick = index end
    self:Changed()
end
-- A new ad (the default line), picked. False when there are already AD_MAX_COUNT.
function I:AddAd()
    local n = self:AdCount()
    if n >= AD_MAX_COUNT then return false end
    Ads()[n + 1] = AD_DEFAULT
    S().adPick = n + 1
    S().seeded = true
    self:Changed()
    return true
end
-- Removes one ad; the last one left can't be removed.
function I:DeleteAd(index)
    local n, ads = self:AdCount(), Ads()
    if n <= 1 or type(index) ~= "number" or index < 1 or index > n then return end
    for i = index, n - 1 do ads[i] = ads[i + 1] end
    ads[n] = nil
    S().adPick = zo_max(1, index - 1)
    self:Changed()
end
-- "Ad 2: Vet dungeon run, need 2..." for the drop-down: the first words, cut at a space.
function I:AdLabel(index)
    local text = self:AdText(self:Ad(index))
    if #text > 36 then
        local cut = 36
        local space = string.find(string.sub(text, 1, 36), " [^ ]*$")
        if space and space > 12 then cut = space - 1 end
        while cut > 1 and string.byte(text, cut + 1) and string.byte(text, cut + 1) >= 128 and string.byte(text, cut + 1) < 192 do
            cut = cut - 1   -- never cut inside a letter (UTF-8)
        end
        text = string.sub(text, 1, cut) .. "..."
    end
    return string.format(GetString(SI_LIBFURY_AD), index, text)
end
function I:IsOn() return run.on == true end
function I:IsPaused() return run.on == true and run.paused == true end
function I:Kick() return S().kick == true end
function I:Minutes() return S().minutes or 10 end

-- "ON", "FULL (paused)" or "OFF".
function I:StateText()
    if run.on and run.paused then return GetString(SI_LIBFURY_FULL_PAUSED) end
    if run.on then return "ON" end
    return "OFF"
end

-- Fill to: saved; with none saved, Dynamic group. "event" with no event counts as Dynamic group.
-- 2026.12.19.01 (Albert: "all non event options should not read anything about the event"):
-- only "The event's group" uses the pasted event (its size and CP); every other pick ignores it,
-- and with nothing saved it starts on Dynamic group even with an event pasted.
function I:Fill()
    local fill = S().fill or "dynamic"
    if fill == "event" and not self:Event() then fill = "dynamic" end
    return fill
end

function I:SetFill(id)
    S().fill = id
    S().seeded = true
    if run.on then self:TurnOn() else self:Changed() end
end

function I:SetCode(text)
    local code = zo_strtrim(text or "")
    if code == "" or code == self:Code() then self:Changed() return end
    S().code = code
    S().seeded = true
    self:Say(string.format(GetString(SI_LIBFURY_THE_INVITE_CODE_IS_NOW), code))
    self:Changed()
end

function I:SetKick(on)
    S().kick = on
    S().seeded = true
    self:RegisterKick()
    if on then
        self:Say(string.format(GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_IS_ON_WHILE), self:Minutes()))
    else
        self:Say(GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_IS_OFF))
    end
    self:Changed()
end

function I:SetMinutes(text)
    local minutes = tonumber(text)
    if minutes then
        minutes = zo_clamp(math.floor(minutes), 1, 60)
        if minutes ~= self:Minutes() then
            S().minutes = minutes
            S().seeded = true
            self:Say(string.format(GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_AFTER_MINUTES_OFFLINE), minutes))
        end
    end
    self:Changed()
end

-- Listen in: "all" (every guild and public chat) or a set of guildIds and "pub". Nothing saved:
-- every guild, no public chat.
function I:Listen()
    local listen = S().listen
    if listen == ALL or type(listen) == "table" then return listen end
    local set = {}
    for i = 1, GetNumGuilds() do set[GetGuildId(i)] = true end
    return set
end

function I:ListensTo(key)
    local listen = self:Listen()
    return listen == ALL or listen[key] == true
end

function I:SetListen(value)
    local hadPublic = self:ListensTo(PUBLIC)
    S().listen = value
    S().seeded = true
    self:Changed()
    if not hadPublic and self:ListensTo(PUBLIC) then self:PublicNote() end
end

-- The one-time note when public chat is first ticked with a short code (Albert 2026-12-14:
-- people answer an LFG call in zone with a lone "x", which is the point of Dynamic group; the
-- note says so, once, and says it won't show again).
function I:PublicNote()
    local s = S()
    if s.warned or #self:Code() >= 3 or not self.noteT then return end
    s.warned = true
    local code = self:Code()
    self.noteT.Confirm(GetString(SI_LIBFURY_AUTO_INVITE_PUBLIC_CHAT),
        string.format(GetString(SI_LIBFURY_YOUR_CODE_IS_IN_ZONE_SAY), code, zo_strlower(code)),
        GetString(SI_LIBFURY_KEEP_IT), function() end,
        function()
            local listen = I:Listen()
            local set = {}
            if listen == ALL then
                for i = 1, GetNumGuilds() do set[GetGuildId(i)] = true end
            else
                for key in pairs(listen) do if key ~= PUBLIC then set[key] = true end end
            end
            S().listen = set
            I:Changed()
        end)
end

------------------------------------------------------------------------------
-- On and off
------------------------------------------------------------------------------
local function GroupCount()
    local count = GetGroupSize()
    if count < 1 then count = 1 end
    return count
end

-- How big the group may get: the picked size, the event's group (only with The event's group
-- picked), or a full group.
function I:Limit()
    if run.size then return run.size end
    local ev = run.event and self:Event()
    if ev and ev.size then return ev.size end
    return MAX_GROUP
end

-- One line on what it does right now (the panel's status line and the "on" line).
function I:Status()
    local fill, ev = self:Fill(), self:Event()
    if FILL_SIZES[fill] then
        return string.format(GetString(SI_LIBFURY_IT_INVITES_ANYONE_WHO_TYPES_IT), FILL_SIZES[fill])
    end
    if fill == "event" and ev then
        if (ev.minCP or 0) > 0 then
            return string.format(GetString(SI_LIBFURY_IT_INVITES_FOR_EVENT_CP), ev.title or GetString(SI_LIBFURY_THE_EVENT), ev.size or MAX_GROUP, ev.minCP)
        end
        return string.format(GetString(SI_LIBFURY_IT_INVITES_FOR_EVENT), ev.title or GetString(SI_LIBFURY_THE_EVENT), ev.size or MAX_GROUP)
    end
    return GetString(SI_LIBFURY_DYNAMIC_GROUP_IT_INVITES_ANYONE_WHO)
end

-- Turns it on as Fill to says (again, when it's already on).
function I:TurnOn()
    if not self:ActiveHost() then return end
    local fill = self:Fill()
    run.size, run.dynamic, run.event = nil, nil, nil
    if FILL_SIZES[fill] then
        local have = GroupCount()
        if have >= FILL_SIZES[fill] then
            self:Say(string.format(GetString(SI_LIBFURY_YOUR_GROUP_ALREADY_HAS_SO_THERE), have, FILL_SIZES[fill]))
            if run.on then self:TurnOff() end
            return
        end
        run.size = FILL_SIZES[fill]
    elseif fill == "event" then
        run.event = true
    else
        run.dynamic = true
    end
    run.on = true
    run.paused = nil
    run.seen = nil      -- a fresh start forgets who typed the code before (GT 2026.12.13.16)
    run.pending = {}
    self:Register()
    self:Say(string.format(GetString(SI_LIBFURY_AUTO_INVITE_IS_ON_CODE), self:Code(), self:Status()))
    self:CheckSize()
    self:Changed()
end

function I:TurnOff(message)
    local was = run.on
    run.on, run.size, run.dynamic, run.event, run.paused, run.pending, run.seen = nil, nil, nil, nil, nil, nil, nil
    self:Register()
    if was or message then self:Say(message or GetString(SI_LIBFURY_AUTO_INVITE_IS_OFF)) end
    self:Changed()
end

function I:Toggle()
    if run.on then self:TurnOff() else self:TurnOn() end
end

-- Full group: pause (Dynamic group) or turn off (a picked size, the event's group).
function I:CheckSize()
    if not run.on then return end
    local have, limit = GroupCount(), self:Limit()
    if run.size and have >= run.size then
        self:TurnOff(string.format(GetString(SI_LIBFURY_YOUR_GROUP_HAS_NOW_THE_SIZE), have))
        return
    end
    if run.event and have >= limit then
        self:TurnOff(string.format(GetString(SI_LIBFURY_YOUR_GROUP_HAS_NOW_THE_EVENT), have))
        return
    end
    if have >= limit and not run.paused then
        run.paused = true
        self:Say(string.format(GetString(SI_LIBFURY_YOUR_GROUP_HAS_NOW_SO_IT), have), "minor")
        self:Changed()
    elseif have < limit and run.paused then
        run.paused = nil
        self:Say(string.format(GetString(SI_LIBFURY_A_SPOT_OPENED_OF_AUTO_INVITE), have, limit, self:Code()), "minor")
        self:Changed()
    end
end

------------------------------------------------------------------------------
-- Listening
------------------------------------------------------------------------------
local function Low(name) return zo_strlower(tostring(name or "")) end

local function InGroup()
    local group = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag then group[Low(GetUnitDisplayName(tag))] = true end
    end
    group[Low(GetDisplayName())] = true
    return group
end

-- Chat text without the game's markup (icons, colors, links), for comparing.
local function PlainChat(text)
    text = tostring(text or "")
    text = text:gsub("|t[^|]*|t", ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    text = text:gsub("|H[^|]*|h(.-)|h", "%1")
    return zo_strtrim(text)
end

-- The CP someone shows in a guild you share, or nil when unknown.
local function GuildCP(name, guildId)
    for i = 1, GetNumGuilds() do
        local id = GetGuildId(i)
        if not guildId or id == guildId then
            local index = GetGuildMemberIndexFromDisplayName(id, name)
            if index then
                local _, _, _, _, _, _, championRank = GetGuildMemberCharacterInfo(id, index)
                return championRank
            end
        end
    end
    return nil
end

function I:OnMessage(channelType, text, from)
    if not run.on then return end
    local code = zo_strlower(zo_strtrim(self:Code()))
    if code == "" or zo_strlower(PlainChat(text)) ~= code then return end
    if not from or from == "" or Low(from) == Low(GetDisplayName()) then return end
    local guildId
    local index = GUILD_CHANNELS[channelType]
    if index then
        if index > GetNumGuilds() then return end
        guildId = GetGuildId(index)
        if not self:ListensTo(guildId) then return end
    elseif PUBLIC_CHANNELS[channelType] then
        if not self:ListensTo(PUBLIC) then return end
    elseif channelType ~= CHAT_CHANNEL_WHISPER then
        return
    end
    local group = InGroup()
    if group[Low(from)] then return end
    -- One answer per person a minute, whatever it is (Albert likes it). A new run starts fresh.
    run.seen = run.seen or {}
    local now = GetTimeStamp()
    if run.seen[from] and now - run.seen[from] < 60 then return end
    run.seen[from] = now
    local link = ZO_LinkHandler_CreateDisplayNameLink(from)
    if not IsUnitSoloOrGroupLeader("player") then
        self:Say(string.format(GetString(SI_LIBFURY_TYPED_THE_INVITE_CODE_BUT_ONLY), link), "minor")
        return
    end
    -- Invites still waiting for an answer (up to a minute) count too, so a group of 4 doesn't get
    -- 5 people when several type the code at once. Someone already in the group comes off the
    -- waiting list (GT 2026.12.13.17).
    local pending = 0
    run.pending = run.pending or {}
    for name, at in pairs(run.pending) do
        if now - at > 60 or group[Low(name)] then run.pending[name] = nil else pending = pending + 1 end
    end
    if run.paused or GroupCount() + pending >= self:Limit() then
        self:Say(string.format(GetString(pending > 0 and SI_LIBFURY_TYPED_THE_INVITE_CODE_GROUP_FULL_PENDING or SI_LIBFURY_TYPED_THE_INVITE_CODE_GROUP_FULL), link), "minor")
        return
    end
    local ev = run.event and self:Event()   -- CP only for The event's group
    local minCP = ev and ev.minCP or 0
    local cp = GuildCP(from, guildId)
    if minCP > 0 and cp and cp < minCP then
        self:Say(string.format(GetString(SI_LIBFURY_TYPED_THE_INVITE_CODE_BUT_HAS), link, cp, minCP), "minor")
        return
    end
    GroupInviteByName(from)
    run.pending[from] = now
    if cp then
        self:Say(string.format(GetString(SI_LIBFURY_INVITED_TYPED_THE_CODE_CP), link, cp), "minor")
    else
        self:Say(string.format(GetString(SI_LIBFURY_INVITED_TYPED_THE_CODE), link), "minor")
    end
end

-- Listens only while it's on.
function I:Register()
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_JOINED)
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_LEFT)
    EVENT_MANAGER:UnregisterForEvent(INVITE_EVENT, EVENT_GROUP_INVITE_RESPONSE)
    if run.on then
        -- An invite that failed (in another group, declined, not found...) frees its spot at once.
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_GROUP_INVITE_RESPONSE, function(_, _, response, displayName)
            if not (run.pending and displayName) then return end
            if response == GROUP_INVITE_RESPONSE_ACCEPTED or response == GROUP_INVITE_RESPONSE_INVITED
                or response == GROUP_INVITE_RESPONSE_CONSIDERING_OTHER then return end
            for name in pairs(run.pending) do
                if Low(name) == Low(displayName) then run.pending[name] = nil end
            end
        end)
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, function(_, channelType, _, text, _, from)
            I:OnMessage(channelType, text, from)
        end)
        -- The group's size can lag the event a moment, so check a bit later.
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_JOINED, function(_, _, displayName)
            if run.pending and displayName then run.pending[displayName] = nil end
            zo_callLater(function() I:CheckSize() end, 500)
        end)
        EVENT_MANAGER:RegisterForEvent(INVITE_EVENT, EVENT_GROUP_MEMBER_LEFT, function(_, _, _, isLocalPlayer, _, displayName)
            if isLocalPlayer and run.on then
                I:TurnOff(GetString(SI_LIBFURY_YOU_LEFT_THE_GROUP_OR_IT))
                return
            end
            if displayName and run.offlineSince then run.offlineSince[displayName] = nil end
            zo_callLater(function() I:CheckSize() end, 500)
        end)
    end
    self:RegisterKick()
end

-- Kick offline members (GT 1.25.6): while it's on (or paused) and you lead the group, a member
-- offline for the set minutes is removed from the group. Checked every 30 seconds.
function I:RegisterKick()
    EVENT_MANAGER:UnregisterForUpdate(KICK_EVENT)
    if run.on and self:Kick() then
        run.offlineSince = run.offlineSince or {}
        EVENT_MANAGER:RegisterForUpdate(KICK_EVENT, KICK_CHECK_MS, function() I:CheckOffline() end)
        self:CheckOffline()
    else
        run.offlineSince = nil
    end
end

function I:CheckOffline()
    if not (run.on and self:Kick() and run.offlineSince) then return end
    if not IsUnitGroupLeader("player") then return end
    local now = GetTimeStamp()
    local limit = self:Minutes() * 60
    local seen = {}
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") then
            local name = GetUnitDisplayName(tag)
            if name and name ~= "" then
                seen[name] = true
                if IsUnitOnline(tag) then
                    run.offlineSince[name] = nil
                else
                    local since = run.offlineSince[name]
                    if not since then
                        run.offlineSince[name] = now
                    elseif now - since >= limit then
                        run.offlineSince[name] = nil
                        GroupKick(tag)
                        self:Say(string.format(GetString(SI_LIBFURY_REMOVED_FROM_THE_GROUP_OFFLINE_FOR),
                            ZO_LinkHandler_CreateDisplayNameLink(name), math.floor((now - since) / 60)), "minor")
                    end
                end
            end
        end
    end
    for name in pairs(run.offlineSince) do
        if not seen[name] then run.offlineSince[name] = nil end
    end
end

-- A line for the chat box telling people to type the code. You press Enter.
function I:CopyAd()
    if CHAT_SYSTEM:IsTextEntryOpen() then
        self:Say(GetString(SI_LIBFURY_YOU_RE_TYPING_IN_CHAT_SEND))
        return
    end
    StartChatInput(self:AdText())
end

------------------------------------------------------------------------------
-- The game's Group page (2026.12.13.06): one button at the top right while Auto invite is turned
-- on in an addon. Click turns Auto invite on or off; the gear opens Auto invite. It is a top-level
-- control of our own, only anchored to the game's list and shown with its fragment: nothing is
-- parented to or changed in the game's window.
------------------------------------------------------------------------------
local GEAR = "EsoUI/Art/ChatWindow/chat_options_%s.dds"

local function ListenText()
    local listen = I:Listen()
    if listen == ALL then return GetString(SI_BUFFS_OPTIONS_ALL_ENABLED) end
    local parts = {}
    if type(listen) == "table" then
        if listen[PUBLIC] then parts[#parts + 1] = GetString(SI_LIBFURY_PUBLIC_CHAT) end
        for i = 1, GetNumGuilds() do
            local id = GetGuildId(i)
            if listen[id] then parts[#parts + 1] = GetGuildName(id) end
        end
    end
    if #parts == 0 then return GetString(SI_LIBFURY_WHISPERS_ONLY) end
    return table.concat(parts, ", ")
end

local function GroupTip(control)
    InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 6, BOTTOMRIGHT)
    SetTooltipText(InformationTooltip, string.format(GetString(SI_LIBFURY_AUTO_INVITE_CODE_LISTEN_IN_WHISPERS),
        I:Code(), ListenText(), I:Status(),
        run.on and (GetString(SI_LIBFURY_CLICK_TO_TURN_IT_OFF_THE)) or GetString(SI_LIBFURY_CLICK_TO_TURN_IT_ON_THE)))
end

local function BuildGroupBar()
    local bar = WINDOW_MANAGER:CreateTopLevelWindow("LibFury_InviteGroupBar")
    bar:SetDimensions(250, 46)
    bar:SetDrawTier(DT_MEDIUM)
    bar:SetAnchor(BOTTOMRIGHT, ZO_GroupList, TOPRIGHT, 0, -18)
    bar:SetHidden(true)
    -- 2026.12.17.10 (Albert): the button and the gear share one small box (the game's own
    -- drop-down backdrop), so the gear reads as part of Auto invite.
    local box = WINDOW_MANAGER:CreateControlFromVirtual("LibFury_InviteGroupBarBox", bar, "ZO_DefaultBackdrop")
    box:ClearAnchors()
    box:SetAnchorFill(bar)
    box:SetDrawLayer(DL_BACKGROUND)
    local gear = WINDOW_MANAGER:CreateControl("LibFury_InviteGroupBarGear", bar, CT_BUTTON)
    gear:SetDimensions(28, 28)
    gear:SetAnchor(RIGHT, bar, RIGHT, -8, 0)
    gear:SetNormalTexture(string.format(GEAR, "up"))
    gear:SetPressedTexture(string.format(GEAR, "down"))
    gear:SetMouseOverTexture(string.format(GEAR, "over"))
    gear:SetHandler("OnClicked", function()
        local host = I:ActiveHost()
        if host then host.open() end
    end)
    gear:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, TOPRIGHT, 0, 6, BOTTOMRIGHT)
        SetTooltipText(InformationTooltip, GetString(SI_LIBFURY_OPEN_AUTO_INVITE_CODE_FILL_TO))
    end)
    gear:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    local button = WINDOW_MANAGER:CreateControlFromVirtual("LibFury_InviteGroupBarToggle", bar, "ZO_DefaultButton")
    button:SetDimensions(200, 30)
    button:SetAnchor(RIGHT, gear, LEFT, -6, 0)
    button:SetHandler("OnClicked", function(control)
        I:Toggle()
        GroupTip(control)
    end)
    button:SetHandler("OnMouseEnter", GroupTip)
    button:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    bar.button = button
    return bar
end

function I:UpdateGroupButton()
    local bar = self.groupBar
    if not bar then return end
    local state = self:StateText()
    bar.button:SetText((state == "ON" and GetString(SI_LIBFURY_AUTO_INVITE_BUTTON_ON))
        or (state == "OFF" and GetString(SI_LIBFURY_AUTO_INVITE_BUTTON_OFF)) or GetString(SI_LIBFURY_AUTO_INVITE_BUTTON_FULL))
end

function I:ShowGroupButton(show)
    if show and not self:ActiveHost() then show = false end
    if not show then
        if self.groupBar then self.groupBar:SetHidden(true) end
        return
    end
    self.groupBar = self.groupBar or BuildGroupBar()
    self:UpdateGroupButton()
    self.groupBar:SetHidden(false)
end

function I:HookGroupPage()
    if self.groupHooked then return end  -- GROUP_LIST_FRAGMENT is the game's own, always there by player activated
    self.groupHooked = true
    GROUP_LIST_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            I:ShowGroupButton(true)
        elseif newState == SCENE_FRAGMENT_HIDING then
            I:ShowGroupButton(false)
        end
    end)
    self.watchers[#self.watchers + 1] = function()
        if I.groupBar and not I.groupBar:IsHidden() then I:ShowGroupButton(true) end
    end
end

------------------------------------------------------------------------------
-- Fury's Command Center: one tile, registered by the first addon that asks.
------------------------------------------------------------------------------
function I:Tile(cc, addonName)
    if self.tiled then return end
    self.tiled = true
    cc:RegisterTile({
        id = "LibFury.autoInvite",
        addon = addonName,
        name = GetString(SI_LIBFURY_AUTO_INVITE_2),
        glyph = "EsoUI/Art/MainMenu/menuBar_group_up.dds",
        order = 30,
        count = function()
            if not run.on then return 0 end
            return 1, "good"
        end,
        line = function()
            if not run.on then return GetString(SI_LIBFURY_AUTO_INVITE_IS_OFF_2) end
            return string.format(GetString(SI_LIBFURY_AUTO_INVITE_OF_CODE), run.paused and (GetString(SI_LIBFURY_FULL_2)) or GetString(SI_LIBFURY_ON_4), GroupCount(), I:Limit(), I:Code())
        end,
        tip = GetString(SI_LIBFURY_LIGHTS_WHILE_AUTO_INVITE_IS_ON),
        open = function()
            local host = I:ActiveHost() or I.hosts[1]
            if host then host.open() end
        end,
    })
end

------------------------------------------------------------------------------
-- Code ad pop-up (2026.12.18.02, Albert): Add and Edit open it. A bigger text box, the letter
-- count, Default, Cancel and Save. Enter saves, Esc cancels. Made the first time it is needed,
-- with the look of the addon whose panel opened it.
------------------------------------------------------------------------------
local ED_W, ED_PAD, ED_BOX_H = 520, 20, 96
local editor

local function AdEditor(T)
    if editor then return editor end
    local name = "LibFury_InviteAdEditor"
    local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
    win:SetDrawTier(T.POPUP_TIER)
    win:SetDrawLevel(T.POPUP_LEVEL)
    win:SetDrawLayer(DL_OVERLAY)
    win:SetMouseEnabled(true)
    win:SetClampedToScreen(true)
    win:SetWidth(ED_W)
    win:SetAnchor(CENTER, GuiRoot, CENTER, 0, -80)
    win:SetHidden(true)
    local edge = T.Rect(name .. "Edge", win, T.EDGE, DL_BACKGROUND, 0)
    edge:SetAnchorFill(win)
    local fill = T.Rect(name .. "Fill", win, T.PANEL, DL_BACKGROUND, 1)
    fill:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    fill:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -1, -1)
    local line = T.Rect(name .. "Line", win, T.VIOLET, DL_BACKGROUND, 2)
    line:SetAnchor(TOPLEFT, win, TOPLEFT, 1, 1)
    line:SetAnchor(TOPRIGHT, win, TOPRIGHT, -1, 1)
    line:SetHeight(2)

    local e = { win = win }
    e.title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    e.title:SetFont(T.FONT_SECTION)
    e.title:SetWidth(ED_W - 2 * ED_PAD)
    T.Paint(e.title, T.BLUE)
    e.title:SetAnchor(TOPLEFT, win, TOPLEFT, ED_PAD, 16)

    e.back = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Text", win, "ZO_MultiLineEditBackdrop_Keyboard")
    e.back:SetDimensions(ED_W - 2 * ED_PAD, ED_BOX_H)
    e.back:SetAnchor(TOPLEFT, e.title, BOTTOMLEFT, 0, 12)
    e.box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "TextBox", e.back, "ZO_DefaultEditMultiLineForBackdrop")
    e.box:SetMaxInputChars(AD_MAX_CHARS)
    T.SkinEdit(e.back, e.box)
    T.Tip(e.back, GetString(SI_LIBFURY_THE_LINE_COPY_PUTS_IN_THE))

    e.count = WINDOW_MANAGER:CreateControl(name .. "Count", win, CT_LABEL)
    e.count:SetFont(T.FONT_SMALL)
    T.Paint(e.count, T.MUTED)
    e.count:SetAnchor(TOPLEFT, e.back, BOTTOMLEFT, 0, 10)
    e.default = T.Button(name .. "Default", win, GetString(SI_LIBFURY_DEFAULT), function()
        e.box:SetText(AD_DEFAULT)
    end, string.format(GetString(SI_LIBFURY_PUTS_THE_FIRST_LINE_IN_THE_BOX), AD_DEFAULT))
    e.default:SetWidth(110)
    e.default:SetAnchor(TOPRIGHT, e.back, BOTTOMRIGHT, 0, 6)

    local function Close()
        e.index = nil
        e.box:LoseFocus()
        win:SetHidden(true)
        T.HideTip()
    end
    local function Save()
        if win:IsHidden() then return end
        local text = string.gsub(e.box:GetText() or "", "[\r\n]+", " ")
        local index = e.index
        if index == "new" then
            if not I:AddAd() then Close() return end
            index = I:AdPick()
        end
        I:SetAd(text, index)
        Close()
    end
    e.save = T.Button(name .. "Save", win, GetString(SI_SAVE), Save, GetString(SI_LIBFURY_SAVES_THIS_CODE_AD_ENTER), "main")
    e.save:SetDimensions(150, 30)
    e.save:SetAnchor(TOPRIGHT, e.default, BOTTOMRIGHT, 0, 16)
    e.cancel = T.Button(name .. "Cancel", win, GetString(SI_DIALOG_CANCEL), Close, GetString(SI_LIBFURY_CLOSES_THIS_AND_CHANGES_NOTHING_ESC))
    e.cancel:SetDimensions(120, 30)
    e.cancel:SetAnchor(RIGHT, e.save, LEFT, -10, 0)
    win:SetHeight(16 + 30 + 12 + ED_BOX_H + 6 + 30 + 16 + 30 + 16)

    e.box:SetHandler("OnTextChanged", function(control)
        e.count:SetText(string.format(GetString(SI_LIBFURY_CODE_IS_YOUR_CODE_OF_LETTERS), #I:AdText(control:GetText()), AD_MAX_CHARS))
    end)
    e.box:SetHandler("OnEnter", Save)
    e.box:SetHandler("OnEscape", Close)
    win:SetHandler("OnMouseUp", function() e.box:TakeFocus() end)
    T.FadeIn(win)

    -- index: a saved ad's number, or "new" for Add.
    function e:Open(index)
        self.index = index
        if index == "new" then
            self.title:SetText(GetString(SI_LIBFURY_NEW_CODE_AD))
            self.box:SetText(AD_DEFAULT)
        else
            self.title:SetText(string.format(GetString(SI_LIBFURY_EDIT_CODE_AD), index))
            self.box:SetText(I:Ad(index))
        end
        self.win:SetHidden(false)
        self.box:TakeFocus()
    end
    editor = e
    return e
end

------------------------------------------------------------------------------
-- The panel, the same in every addon. T is that addon's look (LibFury:New); name the first part
-- of its control names. opts.wide puts How it works beside the settings (else under them);
-- opts.buttons adds Turn on at the bottom (2026.12.18.02: Copy code ad moved up into the Code ad row) (a window without a footer of its own).
------------------------------------------------------------------------------
local LEFT_W, ROW_LABEL = 540, 150

function I:Panel(T, parent, name, opts)
    opts = opts or {}
    self.noteT = self.noteT or T
    local root = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    local p = { root = root, T = T }
    local function Label(key, text, font, color)
        local label = WINDOW_MANAGER:CreateControl("$(parent)" .. key, root, CT_LABEL)
        label:SetFont(font or T.FONT_BODY)
        label:SetText(text or "")
        T.Paint(label, color or T.TEXT)
        return label
    end
    local function Box(key, width, maxChars, tip)
        local back = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)" .. key, root, "ZO_SingleLineEditBackdrop_Keyboard")
        back:SetDimensions(width, 28)
        local box = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Box", back, "ZO_DefaultEditForBackdrop")
        box:SetMaxInputChars(maxChars)
        box:SetHandler("OnEnter", function(control) control:LoseFocus() end)
        T.SkinEdit(back, box)
        T.Tip(back, tip)
        return back, box
    end
    local function Row(key, text, above, gap)
        local label = Label(key, text, nil, T.SUB)
        label:SetWidth(ROW_LABEL)
        label:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, gap)
        return label
    end

    p.head = Label("Head", GetString(SI_LIBFURY_INVITE_BY_CODE), T.FONT_HEADER, T.BLUE)
    p.head:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    p.state = Label("State", "")
    p.state:SetAnchor(LEFT, p.head, RIGHT, 14, 0)
    p.onOff = T.Button("$(parent)OnOff", root, GetString(SI_LIBFURY_TURN_ON), function() I:Toggle() end, function()
        return string.format(GetString(SI_LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL), I:Code())
    end)
    p.onOff:SetAnchor(LEFT, p.state, RIGHT, 14, 0)
    p.status = Label("Status", "", T.FONT_SMALL, T.MUTED)
    p.status:SetWidth(LEFT_W)
    p.status:SetAnchor(TOPLEFT, p.head, BOTTOMLEFT, 0, 8)

    local codeLabel = Row("CodeLabel", "Code", p.status, 16)
    p.codeBack, p.codeBox = Box("Code", 160, CODE_MAX_CHARS, GetString(SI_LIBFURY_THE_INVITE_CODE_THE_WHOLE_CHAT))
    p.codeBack:SetAnchor(LEFT, codeLabel, RIGHT, 0, 0)
    p.codeBox:SetHandler("OnEscape", function(control)
        control:SetText(I:Code())
        control:LoseFocus()
    end)
    p.codeBox:SetHandler("OnFocusLost", function(control) I:SetCode(control:GetText()) end)

    local fillLabel = Row("FillLabel", GetString(SI_LIBFURY_FILL_TO), codeLabel, 20)
    p.fill = T.DropDown("$(parent)Fill", root)
    p.fill:SetAnchor(LEFT, fillLabel, RIGHT, 0, 0)

    local listenLabel = Row("ListenLabel", GetString(SI_LIBFURY_LISTEN_IN), fillLabel, 20)
    p.listen = T.DropDown("$(parent)Listen", root)
    p.listen:SetAnchor(LEFT, listenLabel, RIGHT, 0, 0)

    local kickLabel = Row("KickLabel", GetString(SI_LIBFURY_OFFLINE_MEMBERS), listenLabel, 20)
    p.kick = T.Button("$(parent)Kick", root, "", function() I:SetKick(not I:Kick()) end,
        GetString(SI_LIBFURY_KICK_OFFLINE_MEMBERS_WHILE_AUTO_INVITE))
    p.kick:SetWidth(170)
    p.kick:SetAnchor(LEFT, kickLabel, RIGHT, 0, 0)
    local after = Label("KickAfter", GetString(SI_LIBFURY_AFTER))
    after:SetAnchor(LEFT, p.kick, RIGHT, 10, 0)
    p.minutesBack, p.minutesBox = Box("Minutes", 50, 2, GetString(SI_LIBFURY_MINUTES_SOMEONE_HAS_TO_BE_OFFLINE))
    p.minutesBack:SetAnchor(LEFT, after, RIGHT, 8, 0)
    p.minutesBox:SetTextType(TEXT_TYPE_NUMERIC_UNSIGNED_INT)
    p.minutesBox:SetHandler("OnFocusLost", function(control) I:SetMinutes(control:GetText()) end)
    local minutes = Label("KickMinutes", GetString(SI_LIBFURY_MINUTES))
    minutes:SetAnchor(LEFT, p.minutesBack, RIGHT, 8, 0)

    local adLabel = Row("AdLabel", GetString(SI_LIBFURY_CODE_AD), kickLabel, 20)
    -- 2026.12.18.02 (Albert): a drop-down of saved ads, and under it Add, Edit, Copy, Delete.
    -- Add and Edit open the Code ad pop-up. Copy moved here from the bottom of the window.
    p.adPick = T.DropDown("$(parent)AdPick", root)
    p.adPick:SetAnchor(LEFT, adLabel, RIGHT, 0, 0)
    local AD_BUTTON_W = 90
    p.adAdd = T.Button("$(parent)AdAdd", root, GetString(SI_GAMEPAD_TRADE_ADD), function() AdEditor(T):Open("new") end,
        string.format(GetString(SI_LIBFURY_ADDS_A_NEW_CODE_AD_UP), AD_MAX_COUNT))
    p.adAdd:SetWidth(AD_BUTTON_W)
    p.adEdit = T.Button("$(parent)AdEdit", root, GetString(SI_GROUP_FINDER_EDIT_GROUP), function() AdEditor(T):Open(I:AdPick()) end,
        GetString(SI_LIBFURY_CHANGES_THE_PICKED_CODE_AD_IN))
    p.adEdit:SetWidth(AD_BUTTON_W)
    p.adCopy = T.Button("$(parent)AdCopy", root, GetString(SI_UI_ERROR_COPY), function() I:CopyAd() end,
        GetString(SI_LIBFURY_PUTS_THE_PICKED_CODE_AD_IN))
    p.adCopy:SetWidth(AD_BUTTON_W)
    p.adDelete = T.Button("$(parent)AdDelete", root, GetString(SI_MAIL_READ_DELETE), function()
        local index = I:AdPick()
        T.Confirm(GetString(SI_LIBFURY_DELETE_THIS_CODE_AD), I:AdLabel(index), GetString(SI_MAIL_READ_DELETE), function() I:DeleteAd(index) end, nil, "danger")
    end, GetString(SI_LIBFURY_DELETES_THE_PICKED_CODE_AD_ASKS))
    p.adDelete:SetWidth(AD_BUTTON_W)
    p.adBar = WINDOW_MANAGER:CreateControl("$(parent)AdBar", root, CT_CONTROL)
    p.adBar:SetDimensions(LEFT_W - ROW_LABEL, 30)
    p.adBar:SetAnchor(TOPLEFT, p.adPick, BOTTOMLEFT, 0, 8)
    p.adNote = Label("AdNote", GetString(SI_LIBFURY_COPY_PUTS_THE_PICKED_AD_IN), T.FONT_SMALL, T.MUTED)
    p.adNote:SetAnchor(TOPLEFT, p.adBar, BOTTOMLEFT, 0, 6)

    p.how = Label("How", "", T.FONT_SMALL, T.MUTED)
    if opts.wide then
        p.how:SetAnchor(TOPLEFT, root, TOPLEFT, LEFT_W + 40, 4)
        p.how:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 4)
    else
        p.how:SetAnchor(TOPLEFT, adLabel, BOTTOMLEFT, 0, 90)
        p.how:SetWidth(LEFT_W)
    end

    if opts.buttons then
        p.turn = T.Button("$(parent)Turn", root, GetString(SI_LIBFURY_TURN_ON), function() I:Toggle() end, GetString(SI_LIBFURY_TURNS_AUTO_INVITE_ON_AS_FILL_2), "main")
        p.turn:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, 0)
    end

    function p:Update()
        local state = I:StateText()
        local color = (state == "ON" and "5EE6A0") or (state == "OFF" and "FFA45C") or "FFC857"
        self.state:SetText(string.format("|c%s%s|r", color, state))
        self.status:SetText(run.on and I:Status() or string.format(GetString(SI_LIBFURY_OFF_TURN_ON_STATUS), I:Status()))
        self.onOff:SetText(run.on and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON))
        if self.turn then self.turn:SetText(run.on and (GetString(SI_LIBFURY_TURN_OFF)) or GetString(SI_LIBFURY_TURN_ON)) end
        if not self.codeBox:HasFocus() then self.codeBox:SetText(I:Code()) end
        local choices = {}
        local ev = I:Event()
        if ev then
            choices[#choices + 1] = { id = "event", label = string.format(GetString(SI_LIBFURY_THE_EVENT_S_GROUP_THEN_OFF), ev.size or MAX_GROUP),
                tip = string.format(GetString(SI_LIBFURY_FILLS_EVENT_S_GROUP), tostring(ev.title)) }
        end
        choices[#choices + 1] = { id = "dynamic", label = GetString(SI_LIBFURY_DYNAMIC_GROUP_KEEP_IT_FULL) }
        choices[#choices + 1] = { id = "ia", label = GetString(SI_LIBFURY_IA_2_THEN_OFF) }
        choices[#choices + 1] = { id = "group", label = GetString(SI_LIBFURY_GROUP_4_THEN_OFF) }
        choices[#choices + 1] = { id = "trial", label = GetString(SI_LIBFURY_TRIAL_12_THEN_OFF) }
        T.SetDrop(self.fill, { value = I:Fill(), choices = choices, allId = false, min = 280,
            tip = GetString(SI_LIBFURY_HOW_FAR_AUTO_INVITE_GOES_WHEN),
            onPick = function(id) I:SetFill(id) end })
        local guilds = {}
        for i = 1, GetNumGuilds() do
            local id = GetGuildId(i)
            guilds[#guilds + 1] = { id = id, label = GetGuildName(id) }
        end
        T.SortChoices(guilds)
        local listen = { { id = ALL, label = GetString(SI_BUFFS_OPTIONS_ALL_ENABLED) }, { id = PUBLIC, label = GetString(SI_LIBFURY_PUBLIC_CHAT_SAY_YELL_ZONE) } }
        for _, c in ipairs(guilds) do listen[#listen + 1] = c end
        T.SetDrop(self.listen, { value = I:Listen(), choices = listen, allId = ALL, multi = true, min = 240,
            tip = GetString(SI_LIBFURY_THE_CHATS_WHERE_TYPING_THE_CODE),
            onPick = function(value) I:SetListen(value) end })
        self.kick:SetText(I:Kick() and (GetString(SI_LIBFURY_KICK_OFFLINE_ON)) or GetString(SI_LIBFURY_KICK_OFFLINE_OFF))
        if not self.minutesBox:HasFocus() then self.minutesBox:SetText(tostring(I:Minutes())) end
        local ads = {}
        for i = 1, I:AdCount() do ads[#ads + 1] = { id = i, label = I:AdLabel(i) } end
        T.SetDrop(self.adPick, { value = I:AdPick(), choices = ads, allId = false, min = LEFT_W - ROW_LABEL,
            tip = string.format(GetString(SI_LIBFURY_YOUR_SAVED_CODE_ADS_UP_TO), AD_MAX_COUNT),
            onPick = function(id) I:PickAd(id) end })
        self.adAdd:SetHidden(#ads >= AD_MAX_COUNT)
        self.adDelete:SetHidden(#ads <= 1)
        T.LayoutBar(self.adBar, { self.adAdd, self.adEdit, self.adCopy, self.adDelete }, {}, 8)
        self.how:SetText(GetString(ev and SI_LIBFURY_HOW_IT_WORKS_TEXT_EVENT or SI_LIBFURY_HOW_IT_WORKS_TEXT))
    end

    self.panels[#self.panels + 1] = p
    p:Update()
    return p
end

------------------------------------------------------------------------------
-- 2026.12.21.03 (Albert, Command Center review B1): "Before the pull", one Command Center tile
-- for the role toolsets (Healer, Tank), registered by the first one that asks. It lights only out
-- of combat while you wait in the group finder, or while you are in a group inside a dungeon or
-- trial, and names what is missing: food or drink, a mundus stone, empty skill slots on a bar you
-- use, empty champion slots. Anywhere else it stays dark and costs a combat check.
------------------------------------------------------------------------------
local R = {}
L.Ready = R
local FOOD_MIN, FOOD_MAX = 20 * 60, 3 * 60 * 60   -- food and drink last 30 min to 2 h
local FOOD_LOW = 10 * 60                            -- less left than this: eat again before the pull
local STARS_FROM = 160                              -- champion points earned before empty slots count

local function Waiting()
    if IsUnitInCombat("player") then return false end
    local status = GetActivityFinderStatus()
    if status == ACTIVITY_FINDER_STATUS_QUEUED or status == ACTIVITY_FINDER_STATUS_READY_CHECK
       or status == ACTIVITY_FINDER_STATUS_FORMING_GROUP then
        return true
    end
    return IsUnitGrouped("player") and (IsUnitInDungeon("player") or IsPlayerInRaid())
end

-- Seconds left on your longest food or drink, or nil.
local function FoodLeft()
    local now, best = GetFrameTimeSeconds(), nil
    for i = 1, GetNumBuffs("player") do
        local _, started, ends, _, _, _, _, effectType = GetUnitBuffInfo("player", i)
        local length = ends - started
        if effectType == BUFF_EFFECT_TYPE_BUFF and length >= FOOD_MIN and length <= FOOD_MAX and ends > now then
            if not best or ends - now > best then best = ends - now end
        end
    end
    return best
end

-- Empty slots on the bars you use (a bar with no skill at all, like a one-bar build's back bar, is left out).
local function EmptySkillSlots()
    local empty = 0
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        local n = 0
        for slot = 3, 8 do
            if GetSlotBoundId(slot, bar) == 0 then n = n + 1 end
        end
        if n < 6 then empty = empty + n end
    end
    return empty
end

local function EmptyStars()
    if GetPlayerChampionPointsEarned() < STARS_FROM then return 0 end
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    local empty = 0
    for slot = first, last do
        if GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION) == 0 then empty = empty + 1 end
    end
    return empty
end

-- What is missing right now: a list of short lines (empty while nothing needs you or you aren't waiting).
function R:Missing()
    local list = {}
    if not Waiting() then return list end
    local left = FoodLeft()
    if not left then
        list[#list + 1] = GetString(SI_LIBFURY_READY_NO_FOOD)
    elseif left < FOOD_LOW then
        list[#list + 1] = zo_strformat(GetString(SI_LIBFURY_READY_FOOD_LOW), math.ceil(left / 60))
    end
    if select("#", GetUnitActiveMundusStoneBuffIndices("player")) == 0 then
        list[#list + 1] = GetString(SI_LIBFURY_READY_NO_MUNDUS)
    end
    local skills = EmptySkillSlots()
    if skills > 0 then list[#list + 1] = zo_strformat(GetString(SI_LIBFURY_READY_EMPTY_SKILLS), skills) end
    local stars = EmptyStars()
    if stars > 0 then list[#list + 1] = zo_strformat(GetString(SI_LIBFURY_READY_EMPTY_STARS), stars) end
    -- 2026.12.21.19: lines from other Fury addons (R:Add), in the order of their ids
    local ids = {}
    for id in pairs(R.more) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        -- 2026.12.21.23: called plainly (no pcall, a code rule)
        local line = R.more[id]()
        if type(line) == "string" and line ~= "" then list[#list + 1] = line end
    end
    return list
end

-- 2026.12.21.19 (one-product review, C5): another Fury addon adds a check of its own. fn() is asked only
-- while you wait for a pull (see Waiting) and returns one short line, or nil when all is well.
R.more = {}
function R:Add(id, fn)
    if type(id) == "string" and type(fn) == "function" then R.more[id] = fn end
end

function R:Tile(cc, addonName)
    if self.tiled then return end
    self.tiled = true
    cc:RegisterTile({
        id = "LibFury.beforePull",
        addon = addonName,
        name = GetString(SI_LIBFURY_READY_NAME),
        glyph = "EsoUI/Art/LFG/LFG_indexIcon_dungeon_up.dds",
        essential = true,
        order = 5,
        count = function() return #R:Missing(), "warn" end,
        line = function()
            if not Waiting() then return GetString(SI_LIBFURY_READY_NOT_NOW) end
            local list = R:Missing()
            if #list == 0 then return GetString(SI_LIBFURY_READY_ALL_SET) end
            return table.concat(list, "; ")
        end,
        tip = GetString(SI_LIBFURY_READY_TIP),
    })
end

------------------------------------------------------------------------------
-- Role toolsets (2026.12.21.13): Fury's Tank, Healer and DPS Toolset tell the library that they
-- are here, so two or three of them can act as one.
--   LibFury.Roles.Register(role, def)   role = "tank", "healer" or "dps"
--                                       def = { show = function() end, hide = function() end,
--                                               refresh = function() end }
--   LibFury.Roles.Row(T, win, role)     a row of role tabs on top of a toolset's window, made only
--                                       when two or more toolsets are here: a click on another role
--                                       puts this window away and opens that toolset's window.
--                                       "Follow my group role" sits at its end.
--   LibFury.Roles.Follow()              true when "Follow my group role" is on and two or more
--                                       toolsets are here: every toolset then shows its boxes only
--                                       while your group role is its role.
-- Rule for this part: only add.
------------------------------------------------------------------------------
local Roles = { order = { "tank", "healer", "dps" }, list = {}, rows = {} }
L.Roles = Roles
local ROLE_LFG = { tank = LFG_ROLE_TANK, healer = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }

function Roles.Register(role, def)
    if ROLE_LFG[role] and type(def) == "table" then Roles.list[role] = def end
end

function Roles.Count()
    local count = 0
    for _ in pairs(Roles.list) do count = count + 1 end
    return count
end

function Roles.Follow()
    return L.sv ~= nil and L.sv.followRole == true and Roles.Count() >= 2
end

local function RefreshRows()
    local on = Roles.Follow()
    for _, row in ipairs(Roles.rows) do ZO_CheckButton_SetCheckState(row.box, on) end
end

function Roles.SetFollow(on)
    if not L.sv then return end
    L.sv.followRole = on == true
    for _, def in pairs(Roles.list) do
        if def.refresh then def.refresh() end
    end
    RefreshRows()
end

function Roles.Row(T, win, role)
    if Roles.Count() < 2 or win.furyRoleRow then return win.furyRoleRow end
    local name = win:GetName() .. "Roles"
    local row = WINDOW_MANAGER:CreateControl(name, win, CT_CONTROL)
    row:SetAnchor(BOTTOMLEFT, win, TOPLEFT, 0, -2)
    row:SetMouseEnabled(true)
    local bg = T.Rect(name .. "Bg", row, T.PANEL, DL_BACKGROUND, 1)
    bg:SetAnchorFill(row)
    bg:SetAlpha(0.92)
    local x = 12
    for _, key in ipairs(Roles.order) do
        if Roles.list[key] then
            local tab = T.Tab(name .. key, row)
            tab:SetText(GetString("SI_LFGROLE", ROLE_LFG[key]))
            local width = tab:GetLabelControl():GetTextWidth() + 24
            tab:SetDimensions(width, 30)
            tab:SetAnchor(LEFT, row, LEFT, x, 0)
            x = x + width + 6
            T.TabActive(tab, key == role)
            if key ~= role then
                tab:SetHandler("OnClicked", function()
                    local own, other = Roles.list[role], Roles.list[key]
                    if own and own.hide then own.hide() end
                    if other and other.show then other.show() end
                end)
            end
        end
    end
    -- "Follow my group role": the game's own check box and its words.
    local box = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Follow", row, "ZO_CheckButton")
    box:SetDimensions(20, 20)
    box:SetAnchor(LEFT, row, LEFT, x + 14, 0)
    local words = WINDOW_MANAGER:CreateControl(name .. "FollowWords", row, CT_LABEL)
    words:SetFont(T.Font(L.FONT_16))
    T.Paint(words, T.SUB)
    words:SetText(GetString(SI_LIBFURY_FOLLOW_ROLE))
    words:SetAnchor(LEFT, box, RIGHT, 8, 0)
    words:SetMouseEnabled(true)
    T.Tip(words, GetString(SI_LIBFURY_FOLLOW_ROLE_TIP))
    ZO_CheckButton_SetCheckState(box, Roles.Follow())
    ZO_CheckButton_SetToggleFunction(box, function(_, checked) Roles.SetFollow(checked == true) end)
    row:SetDimensions(x + 14 + 20 + 8 + words:GetTextWidth() + 14, 36)
    row.box = box
    Roles.rows[#Roles.rows + 1] = row
    win.furyRoleRow = row
    return row
end

-- One fight, every side (2026.12.21.16). A toolset may give Register a `fight` function:
--   def.fight(from, to)  the lines (texts) of its own saved fight whose END time stamp lies
--                        between from and to (seconds, GetTimeStamp), or nil when it has none.
--   LibFury.Roles.Pick(fights, from, to, field)   the record in a list whose rec[field] lies in
--                        that window, the closest to its middle; nil when none does.
--   LibFury.Roles.Sides(role, stamp)     for the fight a toolset is showing (the time stamp of
--                        its end): what the OTHER installed toolsets saved about the same
--                        fight, as { { role =, title =, lines = { ... } }, ... }.
function Roles.Pick(fights, from, to, field)
    if type(fights) ~= "table" then return nil end
    local middle, best, bestGap = (from + to) / 2, nil, nil
    for _, rec in ipairs(fights) do
        local at = rec[field]
        if type(at) == "number" and at >= from and at <= to then
            local gap = math.abs(at - middle)
            if not bestGap or gap < bestGap then best, bestGap = rec, gap end
        end
    end
    return best
end

local SAME_FIGHT = 15   -- seconds: two toolsets' end stamps of one fight are this close

function Roles.Sides(role, stamp)
    local sides = {}
    if type(stamp) ~= "number" then return sides end
    local pad = SAME_FIGHT
    for _, key in ipairs(Roles.order) do
        local def = Roles.list[key]
        if key ~= role and def and def.fight then
            local lines = def.fight(stamp - pad, stamp + pad)
            if lines and #lines > 0 then
                sides[#sides + 1] = { role = key, lines = lines,
                    title = string.format(GetString(SI_LIBFURY_SAME_FIGHT), GetString("SI_LFGROLE", ROLE_LFG[key])) }
            end
        end
    end
    return sides
end

--   def.open(from, to)   opens that toolset's Fights tab on its saved fight in the window; true
--                        when it had one.
--   LibFury.Roles.OpenFight(stamp, seconds)   opens the report of the fight that ended at that
--                        time stamp, in the toolset of your role first; true when one toolset
--                        had it. When the caller only has the fight's start, it gives the
--                        length in seconds too and the search widens by it. For another
--                        addon's "open this fight" link.
--   LibFury.Roles.Build()   the name of the Armory Toolset build that is loaded now, or nil
--                        (Armory Toolset is optional).
function Roles.OpenFight(stamp, seconds)
    if type(stamp) ~= "number" then return false end
    local pad = (seconds or 0) + 30
    local mine = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    local order = {}
    for _, key in ipairs(Roles.order) do
        if ROLE_LFG[key] == mine then order[#order + 1] = key end
    end
    for _, key in ipairs(Roles.order) do
        if ROLE_LFG[key] ~= mine then order[#order + 1] = key end
    end
    for _, key in ipairs(order) do
        local def = Roles.list[key]
        if def and def.open and def.open(stamp - SAME_FIGHT, stamp + SAME_FIGHT) then return true end
    end
    if seconds and seconds > 0 then
        for _, key in ipairs(order) do
            local def = Roles.list[key]
            if def and def.open and def.open(stamp - pad, stamp + pad) then return true end
        end
    end
    return false
end

--   def.card()           this toolset's newest Qualification Card of the account that is logged
--                        in: { tier = 1..3, time = stamp, code = "...", verify = "/fdps verify" },
--                        or nil when there is none.
--   LibFury.Roles.CardLines(T)   with two or more toolsets here: a title and one line of text for
--                        each installed role (its level, date and the check command), for the
--                        Test tab of every toolset: { title = "...", lines = { ... } }. Else nil.
-- One check code for all roles (2026.12.21.21): the newest card of each role in one code,
-- "T:code/H:code/D:code". Every role toolset's verify command takes it; a part whose toolset is
-- not installed says so. def.check(code, account) -> the text that toolset shows for one code.
local ROLE_LETTER = { tank = "T", healer = "H", dps = "D" }

function Roles.AllCode()
    local parts = {}
    for _, key in ipairs(Roles.order) do
        local def = Roles.list[key]
        local card = def and def.card and def.card()
        if card and card.code then parts[#parts + 1] = ROLE_LETTER[key] .. ":" .. card.code end
    end
    if #parts < 2 then return nil end
    return table.concat(parts, "/")
end

function Roles.IsAllCode(code)
    return type(code) == "string" and string.match(code, "^[THD]:") ~= nil
end

function Roles.CheckAll(code, account)
    local out = {}
    for part in string.gmatch(code, "[^/]+") do
        local letter, one = string.match(part, "^([THD]):(.+)$")
        for _, key in ipairs(Roles.order) do
            if ROLE_LETTER[key] == letter then
                local def = Roles.list[key]
                local role = GetString("SI_LFGROLE", ROLE_LFG[key])
                if #out > 0 then out[#out + 1] = "" end
                out[#out + 1] = "== " .. role .. " =="
                if def and def.check then
                    out[#out + 1] = def.check(one, account)
                else
                    out[#out + 1] = string.format(GetString(SI_LIBFURY_CARD_NEEDS), role)
                end
            end
        end
    end
    return table.concat(out, "\n")
end

function Roles.CardLines(T, verify)
    if Roles.Count() < 2 then return nil end
    local levels = { GetString(SI_LIBFURY_W_BASIC), GetString(SI_LIBFURY_W_ADVANCED), GetString(SI_LIBFURY_W_EXPERT) }
    local lines = {}
    for _, key in ipairs(Roles.order) do
        local def = Roles.list[key]
        if def then
            local role = GetString("SI_LFGROLE", ROLE_LFG[key])
            local card = def.card and def.card()
            if card then
                lines[#lines + 1] = string.format("%s: %s · %s · %s %s %s", role, levels[card.tier] or "",
                    T.DateTime(card.time), card.verify or "", card.code or "", GetDisplayName())
            else
                lines[#lines + 1] = string.format(GetString(SI_LIBFURY_CARD_NONE), role)
            end
        end
    end
    local all = verify and Roles.AllCode()
    if all then lines[#lines + 1] = string.format(GetString(SI_LIBFURY_CARD_ONE_CODE), verify, all, GetDisplayName()) end
    return { title = GetString(SI_LIBFURY_CARDS_ALL), lines = lines }
end

function Roles.Build()
    local armory = FurysArmory
    if type(armory) == "table" and type(armory.CurrentBuildName) == "function" then
        local name = armory.CurrentBuildName()
        if type(name) == "string" and name ~= "" then return name end
    end
    return nil
end

------------------------------------------------------------------------------
-- Characters (2026.12.21.16): "All characters" or "This character only" for an addon's settings,
-- one piece for every addon that offers the choice.
--   local sv, chars = LibFury.Characters(T, shared, { title = "Fury's DPS Toolset",
--                         keep = { "cards" }, panel = function() return settingsPanel end })
--   shared = what T.SavedVars gave. sv = this character's own copy when it picked "This character
--   only", else shared. keep = tables that stay shared whatever is picked. Call it once, when
--   the settings load, before the defaults are filled in.
--   chars.IsOwn(), chars.Set(true/false) and chars.CopyToAll() ask first; Set reloads the UI.
--   chars.Controls() = the two settings rows (drop-down and "Copy to all characters").
-- Rule for this part: only add.
------------------------------------------------------------------------------
local CHAR_SKIP = { charSettings = true, version = true, dataVersion = true, moving = true }

local function CharCopy(value)
    if type(value) ~= "table" then return value end
    local copy = {}
    for key, inner in pairs(value) do copy[key] = CharCopy(inner) end
    return copy
end

function L.Characters(T, shared, opts)
    opts = opts or {}
    -- The saved-settings object is a doorway to the real table: pairs() over it finds nothing.
    local meta = getmetatable(shared)
    local raw = meta and type(meta.__index) == "table" and meta.__index or shared
    local skip = {}
    for key in pairs(CHAR_SKIP) do skip[key] = true end
    local keep = opts.keep or {}
    for _, key in ipairs(keep) do skip[key] = true end
    local id = GetCurrentCharacterId()
    local own = shared.charSettings and shared.charSettings[id]
    if own then
        for _, key in ipairs(keep) do
            if raw[key] == nil then shared[key] = {} end
            own[key] = raw[key]
        end
    end
    local title = opts.title or ""

    local function Refresh()
        local panel = opts.panel and opts.panel()
        if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
    end
    local function Copy(source)
        local copy = {}
        for key, value in pairs(source) do
            if not skip[key] then copy[key] = CharCopy(value) end
        end
        return copy
    end

    local chars = {}
    function chars.IsOwn() return own ~= nil end

    function chars.Set(perChar)
        if perChar == nil or perChar == (own ~= nil) then
            Refresh()
            return
        end
        if perChar then
            T.Confirm(GetString(SI_LIBFURY_CHAR_THIS), string.format(GetString(SI_LIBFURY_CHAR_OWN_TEXT), title),
                GetString(SI_LIBFURY_CHAR_SWITCH),
                function()
                    shared.charSettings = shared.charSettings or {}
                    shared.charSettings[id] = Copy(raw)
                    ReloadUI("ingame")
                end, Refresh)
        else
            T.Confirm(GetString(SI_LIBFURY_CHAR_ALL), GetString(SI_LIBFURY_CHAR_BACK_TEXT), GetString(SI_LIBFURY_CHAR_SWITCH),
                function()
                    if shared.charSettings then
                        shared.charSettings[id] = nil
                        if next(shared.charSettings) == nil then shared.charSettings = nil end
                    end
                    ReloadUI("ingame")
                end, Refresh)
        end
    end

    function chars.CopyToAll()
        if not own then return end
        T.Confirm(GetString(SI_LIBFURY_CHAR_COPY), GetString(SI_LIBFURY_CHAR_COPY_TEXT), GetString(SI_UI_ERROR_COPY),
            function()
                local gone = {}
                for key in pairs(raw) do
                    if not skip[key] and own[key] == nil then gone[#gone + 1] = key end
                end
                for _, key in ipairs(gone) do shared[key] = nil end
                for key, value in pairs(Copy(own)) do shared[key] = value end
                T.Chat(GetString(SI_LIBFURY_CHAR_COPIED))
            end)
    end

    function chars.Controls()
        return {
            { type = "dropdown", name = GetString(SI_LIBFURY_CHAR_FOR), tooltip = GetString(SI_LIBFURY_CHAR_FOR_TIP),
              choices = { GetString(SI_LIBFURY_CHAR_ALL), GetString(SI_LIBFURY_CHAR_THIS) }, choicesValues = { "all", "char" },
              getFunc = function() return own and "char" or "all" end,
              setFunc = function(value)
                  if value == "char" then chars.Set(true)
                  elseif value == "all" then chars.Set(false)
                  else chars.Set(nil) end
              end },
            { type = "button", name = GetString(SI_LIBFURY_CHAR_COPY), tooltip = GetString(SI_LIBFURY_CHAR_COPY_TIP),
              func = chars.CopyToAll, disabled = function() return own == nil end },
        }
    end

    return own or shared, chars
end

------------------------------------------------------------------------------
-- Role boxes (2026.12.21.21): the Enemy debuffs box and the Set timers box of Fury's role
-- toolsets, drawn by this one piece, and shown once however many toolsets have them on.
--   local Refresh = LibFury.RoleBox.Debuffs(cfg)     local Refresh = LibFury.RoleBox.Sets(cfg)
--   cfg = { name = control name, role = "tank"/"healer"/"dps", T = the addon's Theme,
--           on = function() -> the box's switch,  when = function() -> its "when it shows" rules,
--           moving = function() -> boxes are being moved,
--           makeBox = function(name) -> { win, box, Place(), Show(shown) },
--           label = function(name, parent, size, color, align) -> label,
--           own = function() -> { [debuff name] = true } your bars give (Debuffs, optional),
--           sets = function() -> { { name =, cd = seconds or nil }, ... } (Sets, optional: read
--                  here from your worn sets when the addon gives none) }
--   Refresh() builds the box the first time its switch is on, and listens only while it is on.
--   LibFury.RoleBox.Claim(kind, role, fn)   an addon with its own box of that kind ("debuffs",
--           "sets", "heavy"): while fn() is true, that box is the one shown.
--   LibFury.RoleBox.Mine(kind, role)        true when this role's box is the one to show: a
--           claimed box first, then the toolset of your group role, then tank, healer, dps.
-- Rule for this part: only add.
------------------------------------------------------------------------------
local RoleBox = { want = {}, claims = {} }
L.RoleBox = RoleBox
local BOX_ROLES = { "tank", "healer", "dps" }
local BOX_LFG = { tank = LFG_ROLE_TANK, healer = LFG_ROLE_HEAL, dps = LFG_ROLE_DPS }

function RoleBox.Claim(kind, role, fn)
    RoleBox.claims[kind] = RoleBox.claims[kind] or {}
    RoleBox.claims[kind][role] = fn
end

local function Wants(kind, role)
    local list = RoleBox.want[kind]
    local fn = list and list[role]
    return fn ~= nil and fn() == true
end

function RoleBox.Mine(kind, role)
    local claims = RoleBox.claims[kind]
    if claims then
        for _, key in ipairs(BOX_ROLES) do
            if claims[key] and claims[key]() == true then return key == role end
        end
    end
    local mine = IsUnitGrouped("player") and GetGroupMemberSelectedRole("player") or GetSelectedLFGRole()
    for _, key in ipairs(BOX_ROLES) do
        if BOX_LFG[key] == mine and Wants(kind, key) then return key == role end
    end
    for _, key in ipairs(BOX_ROLES) do
        if Wants(kind, key) then return key == role end
    end
    return true
end

local function Want(kind, cfg)
    RoleBox.want[kind] = RoleBox.want[kind] or {}
    RoleBox.want[kind][cfg.role] = function() return cfg.on() == true and cfg.when() == true end
end

local BOX_ROW_H, BOX_W, BOX_PAD, BOX_TICK = 20, 260, 6, 250

local function BoxRows(cfg, b, count, timeW)
    local rows = {}
    for i = 1, count do
        local row = {}
        row.name = cfg.label(cfg.name .. "Name" .. i, b.box, 15, cfg.T.TEXT)
        row.name:SetAnchor(TOPLEFT, b.box, TOPLEFT, BOX_PAD, BOX_PAD + (i - 1) * BOX_ROW_H)
        row.name:SetDimensions(BOX_W - BOX_PAD * 2 - timeW, BOX_ROW_H)
        row.name:SetMaxLineCount(1)
        row.time = cfg.label(cfg.name .. "Time" .. i, b.box, 15, cfg.T.TEXT, TEXT_ALIGN_RIGHT)
        row.time:SetAnchor(TOPRIGHT, b.box, TOPRIGHT, -BOX_PAD, BOX_PAD + (i - 1) * BOX_ROW_H)
        row.time:SetDimensions(timeW, BOX_ROW_H)
        rows[i] = row
    end
    b.win:SetWidth(BOX_W)
    return rows
end

local function HideRows(rows, from)
    for i = from, #rows do
        rows[i].name:SetHidden(true)
        rows[i].time:SetHidden(true)
    end
end

-- The Major and Minor debuffs the game names, by one ability id each (the name comes from the
-- game client, so it is in the player's language).
local DEBUFF_IDS = { 53881, 61742, 106754, 79717, 61725, 61723, 145977, 145975, 147643, 79069, 88606, 26220,
    79907, 79117, 140699 }
local debuffNames
function RoleBox.DebuffNames()
    if not debuffNames then
        debuffNames = {}
        for _, id in ipairs(DEBUFF_IDS) do
            local name = zo_strformat(SI_ABILITY_NAME, GetAbilityName(id))
            if name ~= "" then debuffNames[name] = true end
        end
    end
    return debuffNames
end

function RoleBox.Debuffs(cfg)
    local MAX, LOW = 16, 3
    local b, rows
    local looping = false
    Want("debuffs", cfg)

    local function Read(tag, own, now)
        local list, seen = {}, {}
        local known = RoleBox.DebuffNames()
        for _, e in ipairs(L.Fight.Buffs(tag)) do
            if e.effectType == BUFF_EFFECT_TYPE_DEBUFF and (known[e.name] or e.byMe) then
                local entry = seen[e.name]
                local left = e.ending - now
                if not entry then
                    entry = { name = e.name, left = left, mine = e.byMe }
                    seen[e.name] = entry
                    list[#list + 1] = entry
                else
                    if e.byMe then entry.mine = true end
                    if left > entry.left then entry.left = left end
                end
            end
        end
        for name in pairs(own) do
            if not seen[name] then list[#list + 1] = { name = name, gone = true } end
        end
        table.sort(list, function(a, c) return a.name < c.name end)
        return list
    end

    local function Update()
        local T = cfg.T
        local now = GetFrameTimeSeconds()
        local moving = cfg.moving()
        local enemies = {}
        if DoesUnitExist("boss1") and not IsUnitDead("boss1") then enemies[#enemies + 1] = { "boss1", SI_LIBFURY_BOX_BOSS } end
        if DoesUnitExist("reticleover") and IsUnitAttackable("reticleover") and not IsUnitDead("reticleover")
            and not (enemies[1] and AreUnitsEqual("reticleover", "boss1")) then
            enemies[#enemies + 1] = { "reticleover", SI_LIBFURY_BOX_TARGET }
        end
        local show = #enemies > 0 and cfg.when() and RoleBox.Mine("debuffs", cfg.role)
        if not show and not moving then
            b.Show(false)
            return
        end
        local own = cfg.own and cfg.own() or {}
        local n = 0
        local function Line(text, time, color, timeColor)
            if n >= MAX then return end
            n = n + 1
            rows[n].name:SetText(text)
            T.Paint(rows[n].name, color)
            rows[n].time:SetText(time or "")
            T.Paint(rows[n].time, timeColor or color)
            rows[n].name:SetHidden(false)
            rows[n].time:SetHidden(false)
        end
        for _, enemy in ipairs(enemies) do
            Line(string.format(GetString(enemy[2]), zo_strformat(SI_UNIT_NAME, GetUnitName(enemy[1]))), nil, T.BLUE)
            local list = Read(enemy[1], own, now)
            if #list == 0 then Line(GetString(SI_LIBFURY_BOX_NO_DEBUFFS), nil, T.SUB) end
            for _, entry in ipairs(list) do
                if entry.gone then
                    Line(entry.name, "x", T.BAD)
                else
                    local color = entry.mine and T.GOOD or T.TEXT
                    local time = (entry.left > 0 and entry.left < 100) and string.format("%ds", math.floor(entry.left)) or "+"
                    Line(entry.name, time, color, (entry.left > 0 and entry.left < LOW) and T.GOLD or color)
                end
            end
        end
        if n == 0 and moving then Line(GetString(SI_LIBFURY_BOX_DEBUFFS), nil, T.SUB) end
        HideRows(rows, n + 1)
        b.win:SetHeight(BOX_PAD * 2 + math.max(n, 1) * BOX_ROW_H)
        b.Show(show == true)
    end

    return function()
        local want = cfg.on() == true
        if want and not b then
            b = cfg.makeBox(cfg.name)
            rows = BoxRows(cfg, b, MAX, 44)
        end
        if b then b.Place() end
        if want and not looping then
            looping = true
            EVENT_MANAGER:RegisterForUpdate(cfg.name, BOX_TICK, Update)
        elseif not want and looping then
            looping = false
            EVENT_MANAGER:UnregisterForUpdate(cfg.name)
        end
        if b then
            if want then Update() else b.Show(false) end
        end
    end
end

-- Your worn sets whose bonus has a cooldown, when the addon has no reading of its own: the
-- "once every N seconds" of English set text; on other clients any bonus that names seconds
-- is listed without a cooldown.
local BOX_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local BOX_FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BOX_BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

function RoleBox.WornTimedSets()
    local english = L.LANG == "en"
    local found, order, list = {}, {}, {}
    for _, slot in ipairs(BOX_SLOTS) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local hasSet, setName, numBonuses, _, _, setId = GetItemLinkSetInfo(link, true)
            if hasSet then
                local base = GetItemSetUnperfectedSetId(setId)
                local key = base > 0 and base or setId
                local f = found[key]
                if not f then
                    local name = setName
                    if base > 0 then name = GetItemSetName(base) end
                    f = { link = link, bonuses = numBonuses, name = zo_strformat("<<1>>", name), body = 0, front = 0, back = 0 }
                    found[key] = f
                    order[#order + 1] = f
                end
                local weight = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
                local part = BOX_FRONT[slot] and "front" or BOX_BACK[slot] and "back" or "body"
                f[part] = f[part] + weight
            end
        end
    end
    local word = GetString(SI_LIBFURY_BOX_MATCH_SECONDS)
    for _, f in ipairs(order) do
        local all = f.body + math.max(f.front, f.back)
        for index = 1, f.bonuses do
            local need, text = GetItemLinkSetBonusInfo(f.link, true, index)
            if text and not f.timed and all >= need then
                local low = zo_strlower((string.gsub(string.gsub(text, "|c%x%x%x%x%x%x", ""), "|r", "")))
                local cd = english and tonumber(string.match(low, "once every (%d+%.?%d*) second")) or nil
                local names = false
                if not english then
                    for piece in string.gmatch(word, "[^,]+") do
                        if string.find(low, "%d%s*" .. piece) then names = true end
                    end
                end
                if cd or names then
                    f.timed = true
                    list[#list + 1] = { name = f.name, cd = cd }
                end
            end
        end
    end
    return list
end

function RoleBox.Sets(cfg)
    local MAX = 8
    local b, rows
    local looping = false
    local worn, dirty = {}, true
    local byName, rawNames, fired = {}, {}, {}
    Want("sets", cfg)

    local function Scan()
        worn, byName, rawNames = {}, {}, {}
        for _, set in ipairs(cfg.sets and cfg.sets() or RoleBox.WornTimedSets()) do
            worn[#worn + 1] = set
            byName[set.name] = set
        end
    end

    local function Seen(raw)
        if not raw or raw == "" then return end
        local name = rawNames[raw]
        if name == nil then
            name = zo_strformat("<<1>>", raw)
            if not byName[name] then name = false end
            rawNames[raw] = name
        end
        if name then fired[name] = GetFrameTimeSeconds() end
    end

    local function Update()
        local T = cfg.T
        if dirty then
            dirty = false
            Scan()
        end
        local now = GetFrameTimeSeconds()
        local moving = cfg.moving()
        local n = 0
        for _, set in ipairs(worn) do
            if n < MAX then
                n = n + 1
                local at = fired[set.name]
                local text, color
                if set.cd and at then
                    local left = at + set.cd - now
                    if left > 0 then
                        text, color = string.format(GetString(SI_LIBFURY_BOX_SET_IN), math.ceil(left)), T.SUB
                    else
                        text, color = GetString(SI_LIBFURY_BOX_SET_READY), T.GOOD
                    end
                elseif at then
                    text, color = string.format(GetString(SI_LIBFURY_BOX_SET_AGO), math.floor(now - at)), T.TEXT
                else
                    text, color = GetString(SI_LIBFURY_BOX_SET_NOT_SEEN), T.SUB
                end
                rows[n].name:SetText(set.name)
                rows[n].time:SetText(text)
                T.Paint(rows[n].name, T.TEXT)
                T.Paint(rows[n].time, color)
                rows[n].name:SetHidden(false)
                rows[n].time:SetHidden(false)
            end
        end
        if n == 0 and moving then
            n = 1
            rows[1].name:SetText(GetString(SI_LIBFURY_BOX_SETS))
            rows[1].time:SetText("")
            T.Paint(rows[1].name, T.SUB)
            rows[1].name:SetHidden(false)
            rows[1].time:SetHidden(false)
        end
        HideRows(rows, n + 1)
        b.win:SetHeight(BOX_PAD * 2 + math.max(n, 1) * BOX_ROW_H)
        b.Show(#worn > 0 and cfg.when() and RoleBox.Mine("sets", cfg.role))
    end

    -- Through the shared fight reader (one game event for every Fury addon that reads it).
    local FEEDS = {
        worn = function() dirty = true end,
        bars = function() dirty = true end,
        playerHit = function(_, _, abilityName) Seen(abilityName) end,
        playerEffect = function(changeType, _, effectName, _, _, _, _, _, _, _, _, _, _, _, _, sourceType)
            if changeType == EFFECT_RESULT_GAINED and sourceType == COMBAT_UNIT_TYPE_PLAYER then Seen(effectName) end
        end,
    }

    return function()
        local want = cfg.on() == true
        if want and not b then
            b = cfg.makeBox(cfg.name)
            rows = BoxRows(cfg, b, MAX, 70)
        end
        if b then b.Place() end
        if want and not looping then
            looping = true
            dirty = true
            EVENT_MANAGER:RegisterForUpdate(cfg.name, BOX_TICK, Update)
            for feed, fn in pairs(FEEDS) do L.Fight.On(cfg.name, feed, fn) end
        elseif not want and looping then
            looping = false
            EVENT_MANAGER:UnregisterForUpdate(cfg.name)
            for feed in pairs(FEEDS) do L.Fight.Off(cfg.name, feed) end
        end
        if b then
            if want then Update() else b.Show(false) end
        end
    end
end

------------------------------------------------------------------------------
-- Compare gear (2026.12.21.21): save your numbers, change gear, see what changed. The same
-- part on the Setup check tab of every role toolset, with the numbers that role looks at.
--   LibFury.Compare.Fill({ T = Theme, L = the tab's line list (Add, and Control for the buttons),
--       role = "healer"/"dps", name = control name, parent = the control the buttons sit in,
--       get = function() -> the saved numbers or nil,  set = function(saved or nil),
--       redraw = function() })
--   LibFury.Compare.Read(role) -> { { key, name, value, pct }, ... }   the numbers now
-- Names come from the game's own character sheet, so they need no translation.
-- Rule for this part: only add.
------------------------------------------------------------------------------
local Compare = { rows = {} }
L.Compare = Compare
local COMPARE_PCT = { [STAT_CRITICAL_STRIKE] = true, [STAT_SPELL_CRITICAL] = true }
local COMPARE_STATS = {
    healer = { STAT_SPELL_POWER, STAT_POWER, STAT_SPELL_CRITICAL, STAT_CRITICAL_STRIKE, STAT_MAGICKA_MAX,
        STAT_STAMINA_MAX, STAT_HEALTH_MAX, STAT_MAGICKA_REGEN_COMBAT, STAT_STAMINA_REGEN_COMBAT },
    dps = { STAT_POWER, STAT_SPELL_POWER, STAT_CRITICAL_STRIKE, STAT_SPELL_CRITICAL, STAT_PHYSICAL_PENETRATION,
        STAT_SPELL_PENETRATION, STAT_MAGICKA_MAX, STAT_STAMINA_MAX, STAT_HEALTH_MAX, STAT_MAGICKA_REGEN_COMBAT,
        STAT_STAMINA_REGEN_COMBAT },
}

function Compare.Read(role)
    local list = {}
    for _, stat in ipairs(COMPARE_STATS[role] or {}) do
        local name = zo_strformat("<<1>>", GetString("SI_DERIVEDSTATS", stat))
        if name ~= "" then
            local value = GetPlayerStat(stat)
            if COMPARE_PCT[stat] then value = GetCriticalStrikeChance(value) end
            list[#list + 1] = { key = "s" .. stat, name = name, value = value, pct = COMPARE_PCT[stat] == true }
        end
    end
    return list
end

local function CompareRow(cfg)
    local row = Compare.rows[cfg.name]
    if row then return row end
    local T = cfg.T
    row = WINDOW_MANAGER:CreateControl(cfg.name, cfg.parent, CT_CONTROL)
    row:SetDimensions(330, 30)
    row.save = T.Button(cfg.name .. "Save", row, GetString(SI_LIBFURY_COMPARE_SAVE), function()
        local saved = { when = GetDateStringFromTimestamp(GetTimeStamp()) .. " " .. GetTimeString() }
        for _, entry in ipairs(Compare.Read(cfg.role)) do saved[entry.key] = entry.value end
        cfg.set(saved)
        cfg.redraw()
    end, GetString(SI_LIBFURY_COMPARE_SAVE_TIP))
    row.save:SetDimensions(190, 28)
    row.save:SetAnchor(LEFT, row, LEFT, 0, 0)
    row.clear = T.Button(cfg.name .. "Clear", row, GetString(SI_LIBFURY_W_CLEAR), function()
        cfg.set(nil)
        cfg.redraw()
    end, GetString(SI_LIBFURY_COMPARE_CLEAR_TIP))
    row.clear:SetDimensions(110, 28)
    row.clear:SetAnchor(LEFT, row.save, RIGHT, 10, 0)
    Compare.rows[cfg.name] = row
    return row
end

function Compare.Fill(cfg)
    local T, Lines = cfg.T, cfg.L
    Lines.Add(GetString(SI_LIBFURY_COMPARE_GEAR), "title")
    Lines.Add(GetString(SI_LIBFURY_COMPARE_INTRO), "sub", 2)
    local saved = cfg.get()
    if Lines.Control then
        local row = CompareRow(cfg)
        row.clear:SetEnabled(saved ~= nil)
        Lines.Control(row, 8)
    end
    if not saved then
        Lines.Add(GetString(SI_LIBFURY_COMPARE_NONE), "sub")
        return
    end
    Lines.Add(string.format(GetString(SI_LIBFURY_COMPARE_SAVED_WHEN), saved.when or ""), "sub")
    local function Text(entry, value)
        if entry.pct then return T.Fmt("%.1f%%", value) end
        return T.Num(zo_round(value))
    end
    for _, entry in ipairs(Compare.Read(cfg.role)) do
        local old = saved[entry.key]
        if old then
            local diff = entry.value - old
            local change, kind
            if math.abs(diff) < 0.05 then
                change = GetString(SI_LIBFURY_COMPARE_SAME)
            elseif diff > 0 then
                change, kind = "+" .. Text(entry, diff), "good"
            else
                change, kind = "-" .. Text(entry, -diff), "bad"
            end
            Lines.Add(string.format(GetString(SI_LIBFURY_COMPARE_LINE), entry.name, Text(entry, old), Text(entry, entry.value), change), kind)
        end
    end
end
