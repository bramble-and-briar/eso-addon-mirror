-- LibFury: the shared library of Fury's addons. This library's code was written with the assistance of
-- an AI coding assistant (Claude by Anthropic), working from my designs and instructions. License:
-- PolyForm Noncommercial 1.0.0.

LibFury = {}
local L = LibFury
L.LIB = 2026122505  -- the library's one version number: always the same as ## AddOnVersion in
                    -- LibFury.txt. The old count (in the notes below) is retired.

-- An addon's texts live in one table here instead of one global string id per text.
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

-- Numbers with the marks of the game's language. L.Num(n) is the game's ZO_CommaDelimitNumber with the
-- game's own grouping mark (12,345 in English, 12.345 in German).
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
-- At most size letters of a text, then the tail ("...") when something was cut off. Never cuts inside a
-- letter: a Cyrillic letter is 2 bytes and a Japanese one 3, and string.sub counts bytes.
function L.Cut(text, size, tail)
    if #text <= size then return text end
    local letters = 0
    for pos in string.gmatch(text, "()[^\128-\191]") do
        letters = letters + 1
        if letters > size then return string.sub(text, 1, pos - 1) .. (tail or "") end
    end
    return text
end
function L.English(text)
    if NUM_ENGLISH or type(text) ~= "string" then return text end
    text = string.gsub(text, NumPattern(NUM_GROUP), "\1")
    if NUM_DECIMAL ~= "." then text = string.gsub(text, NumPattern(NUM_DECIMAL), ".") end
    return (string.gsub(text, "\1", ","))
end

L.private = {}      -- the menu names of the addons that asked to hide in Stealth mode
L.themes = {}       -- every addon's set of helpers made by LibFury:New, in load order
L.entries = {}      -- every addon's { name, glyph, open, settings, private } for a host
L.host = nil        -- the addon that lists the others, once it called LibFury:SetHost
L.all = {}          -- every addon that called LibFury:New, the host too: { name, chat, glyph, open, settings, private, theme }

-- Shared values for every Fury addon. Only added; nothing else changed. The game client's language
-- ("en", "de", ...), read once. It only changes with a restart.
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
-- Called by the grip template (Gear.xml, LibFuryGrip) for the strips a resizable window is dragged by
-- (T.Resizable). What a grip resizes is kept on the grip itself.
L.Grip = {}

function L.Grip.Enter(grip)
    WINDOW_MANAGER:SetMouseCursor(_G[grip.furyCursor])
end

function L.Grip.Exit(grip)
    if not grip.furyHandle.grip then WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
end

function L.Grip.Down(grip, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    grip.furyHandle.gripStart(grip.furySx, grip.furySy, grip.furyCursor)
end

function L.Grip.Up(grip, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    grip.furyHandle.gripStop()
end

-- Called by the button template (Gear.xml, LibFuryButton), so a T.Button needs no SetHandler call.
-- What the button does is kept on it: furyEnter/furyExit/furyShown from the skin, and in furyOwn
-- the handlers its owner set.
L.Btn = {}
local BTN_OWN = { OnClicked = true, OnMouseEnter = true, OnMouseExit = true }

function L.Btn.Enter(button)
    if button.furyEnter then button.furyEnter(button) end
    local own = button.furyOwn.OnMouseEnter
    if own then own(button) end
end

function L.Btn.Exit(button)
    if button.furyExit then button.furyExit(button) end
    local own = button.furyOwn.OnMouseExit
    if own then own(button) end
end

function L.Btn.Click(button, mouseButton)
    local own = button.furyOwn.OnClicked
    if own then own(button, mouseButton) end
end

function L.Btn.Shown(button)
    if button.furyShown then button.furyShown(button) end
end

-- A template button's own SetHandler and GetHandler: the three handlers above are kept in furyOwn
-- (no game call); every other handler, and any named one, goes to the game as before.
function L.Btn.SetHandler(button, event, fn, name, ...)
    if name == nil and BTN_OWN[event] then
        button.furyOwn[event] = fn
        return
    end
    return button.furyGameSet(button, event, fn, name, ...)
end

function L.Btn.GetHandler(button, event, name)
    if name == nil and BTN_OWN[event] then return button.furyOwn[event] end
    return button.furyGameGet(button, event, name)
end

-- Controls made from the LibFuryOn templates (L.Make): their mouse handlers come with the template and call
-- the functions in control.furyOn, so giving a control in a list its handlers is no game call.
L.OWN_EVENTS = { OnClicked = true, OnMouseEnter = true, OnMouseExit = true, OnMouseUp = true, OnMouseWheel = true,
    OnEffectivelyShown = true, OnEffectivelyHidden = true }

function L.Own(control, event, ...)
    local fn = control.furyOn[event]
    if fn then return fn(control, ...) end
end

function L.OwnSetHandler(control, event, fn, name, ...)
    if name == nil and L.OWN_EVENTS[event] then
        control.furyOn[event] = fn
        return
    end
    return control.furyGameSet(control, event, fn, name, ...)
end

function L.OwnGetHandler(control, event, name)
    if name == nil and L.OWN_EVENTS[event] then return control.furyOn[event] end
    return control.furyGameGet(control, event, name)
end

-- A new control from a LibFuryOn template. kind: "Button", "DefaultButton" (the game's button), "Label",
-- "Texture" or "Control", with "Wheel" in front of Label or Control when the mouse wheel goes to it too.
-- own: its handlers, { OnClicked = fn, ... }.
function L.Make(name, parent, kind, own)
    local control = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "LibFuryOn" .. kind)
    control.furyOn = own or {}
    control.furyGameSet, control.furyGameGet = control.SetHandler, control.GetHandler
    control.SetHandler, control.GetHandler = L.OwnSetHandler, L.OwnGetHandler
    return control
end

-- Action bar slots as the game counts them for GetSlotBoundId and friends: skills 3 to 7, the
-- ultimate 8 (slot 1 is the light attack, 2 the heavy attack).
L.FIRST_SKILL_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
L.ULT_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

-- Windows built ahead of time, a little at a time. L.Prebuild(steps) takes a list of functions that
-- build one window, in order.
do
    local WEEK = 7 * 24 * 60 * 60
    local STEP_MS = 2
    local jobs = {}        -- windows to make ahead
    local first = {}       -- after-login jobs
    local seq = 0
    local armed = false
    local sorted = true
    local readyAt, firstAt = 0, 0

    local function UsedAt(key)
        local used = L.sv and L.sv.used
        local mine = used and used[GetCurrentCharacterId()]
        return mine and mine[key] or 0
    end
    local function NoteUse(key)
        local sv = L.sv
        if not sv then return end
        sv.used = sv.used or {}
        local id = GetCurrentCharacterId()
        sv.used[id] = sv.used[id] or {}
        sv.used[id][key] = GetTimeStamp()
    end
    -- Before the first step after a change: windows not opened lately leave the line (their own
    -- finish() still builds them on the first opening), the rest go in order.
    local function ByOrder(a, b)
        if a.order ~= b.order then return a.order < b.order end
        if a.usedAt ~= b.usedAt then return a.usedAt > b.usedAt end
        return a.seq < b.seq
    end
    local function Sort()
        sorted = true
        local now = GetTimeStamp()
        for i = #jobs, 1, -1 do
            local job = jobs[i]
            if job.key and not job.checked then
                job.checked = true
                job.usedAt = UsedAt(job.key)
                if now - job.usedAt > WEEK then table.remove(jobs, i) end
            end
        end
        table.sort(jobs, ByOrder)
    end
    local function FirstByOrder(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.seq < b.seq
    end

    local function Tick()
        if not IsPlayerActivated() or IsUnitInCombat("player") then return end
        local now = GetFrameTimeMilliseconds()
        if first[1] then
            if now < firstAt then return end
            if first[1].fn() ~= true then table.remove(first, 1) end
            return
        end
        if now < readyAt then return end
        if not sorted then Sort() end
        local started = GetGameTimeMilliseconds()
        repeat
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
            -- A step that answers true is not done yet and runs again.
            if job.steps[job.n + 1]() ~= true then job.n = job.n + 1 end
        until GetGameTimeMilliseconds() - started >= STEP_MS
    end
    local function Arm()
        if armed or not IsPlayerActivated() then return end
        if not first[1] and not jobs[1] then return end
        armed = true
        EVENT_MANAGER:RegisterForUpdate("LibFuryPrebuild", 100, Tick)
    end
    -- Called once from LibFury's add-on loaded: after every loading screen the line waits again.
    function L.PrebuildListen()
        EVENT_MANAGER:RegisterForEvent("LibFuryPrebuild", EVENT_PLAYER_ACTIVATED, function()
            local now = GetFrameTimeMilliseconds()
            readyAt = now + 10000
            firstAt = now + 1000
            Arm()
        end)
    end
    function L.Prebuild(steps, opts)
        local key = opts
        local order = 5
        if type(opts) == "table" then
            key = opts.key
            order = opts.order or 5
        end
        seq = seq + 1
        local job = { steps = steps, n = 0, key = key, order = order, usedAt = 0, seq = seq }
        jobs[#jobs + 1] = job
        sorted = false
        -- A first call after the loading screen waits its 10 s too.
        if readyAt == 0 and IsPlayerActivated() then readyAt = GetFrameTimeMilliseconds() + 10000 end
        Arm()
        local noted = false
        return function()
            if key and not noted then
                noted = true
                NoteUse(key)
            end
            while job.n < #job.steps do
                if job.steps[job.n + 1]() ~= true then job.n = job.n + 1 end
            end
        end
    end
    function L.AfterLogin(fn, order)
        seq = seq + 1
        first[#first + 1] = { fn = fn, order = order or 5, seq = seq }
        table.sort(first, FirstByOrder)
        Arm()
    end
    -- Old stamps go at add-on loaded, so the saved list stays as small as the windows in use.
    function L.PrebuildTrim()
        local used = L.sv and L.sv.used
        if not used then return end
        local now = GetTimeStamp()
        for id, mine in pairs(used) do
            for key, at in pairs(mine) do
                if now - at > WEEK then mine[key] = nil end
            end
            if next(mine) == nil then used[id] = nil end
        end
    end
end

-- True when the player just asked for what is happening: a mouse click in the last 1.5 s while no chat
-- line is being typed, or a slash command typed right now (the game's DoCommand is on the call stack).
L.clickedAt = -100000
function L.AskedFor()
    if GetFrameTimeMilliseconds() - L.clickedAt <= 1500 then
        return not CHAT_SYSTEM:IsTextEntryOpen()
    end
    return zo_strfind(debug.traceback(), "DoCommand", 1, true) ~= nil
end

-- The library no longer looks for any addon by name. An addon that wants to list the others (Fury's
-- Command Center does) hands itself over here while it loads.
function L:SetHost(host)
    L.host = host
    for i = 1, #L.entries do host:Register(L.entries[i]) end
end

-- The host, or nil. BRIDGE, to take out once nobody runs an older build: a Command Center from
-- before SetHost existed does not call it, so it is still found by its name here. This one
-- line is the only place the library names an addon in code.
function L:Host()
    return L.host or rawget(_G, "FurysCommandCenter")
end

-- The theme. "fury" = Fury's theme (Fury Night, as before), "eso" = ESO theme (the game's own look).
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

-- One window at a time. Saved once per PC in LibFury_Saved.windows: `all` = "close" for every Fury
-- addon (nothing saved = keep the others open, as before), `per[name]` = "close" or "keep" for one
-- addon (none = the same as all).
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

-- Only a Fury scene is left: back to the base scene. A Fury window over a game screen (the bank) stays.
local function LeaveFuryScene()
    local scene = SCENE_MANAGER:GetCurrentScene()
    local sceneName = scene and scene:GetName() or ""
    if string.sub(sceneName, 1, 4) == "Fury" then SCENE_MANAGER:ShowBaseScene() end
end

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
                LeaveFuryScene()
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

-- A helper window (Start here, a guide, a settings window, a side window of an addon) is not a main
-- window: opening it closes nothing and nothing closes it. T.NotMain(win) from an addon; the library's
-- own helper windows call this.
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
    if win.furyHelper or win.furyMainOf then return end   -- helper windows never count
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
    -- An addon that asks for it hides while Stealth mode is on (its windows, chat lines, alerts and
    -- its place in Fury's Command Center). Public code never names those addons.
    local PRIVATE = cfg.private == true
    if PRIVATE then L.private[MENU_NAME] = true end

    local T = {}
    A.Theme = T
    L.themes[#L.themes + 1] = T
    L.all[#L.all + 1] = { name = MENU_NAME, chat = CHAT, glyph = GLYPH, open = MenuOpen,
        settings = cfg.settings and MenuSettings or nil, private = PRIVATE or nil, theme = T }

    -- The start of every control name these helpers make, "FurysGuildToolset" and the like.
    local ADDON_NAME = "Furys" .. (string.gsub(CHAT, " ", ""))

    -- Palette
    -- The theme this addon uses, read once while it loads.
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
        T.STRIPE = ZO_ColorDef:New("1F1E18")   -- was 17160F, too close to the panel to see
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

    -- Which version of the library this is (LibFury.LIB, the same number as its AddOnVersion).
    T.LIB = L.LIB

    -- Stealth mode, the same in every addon. All of it does nothing while Stealth is off.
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

    -- Chat: every line an addon prints starts with its name in violet, "[Guild Toolset] text".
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

    -- An important notice as a pop-up. In combat it waits until the fight ends; several held in one
    -- fight show as the newest, with "and N more" under it.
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
        if PRIVATE and L:IsStealth() then return end   -- quiet in Stealth mode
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
        -- Several new addons in one login share one line (LibFury:QueueWelcome)
        L:QueueWelcome(T, MENU_NAME, text)
        return true
    end

    -- Settings for the levels. T.ChatOptions() gives the "Chat messages" box (a header that T.Boxes
    -- turns into a box); T.ChatLines(feature) gives one feature's "Chat lines" drop-down, for that
    -- feature's own box. Both save in LibFury_Saved, once per PC.
    local LEVEL_NAMES = { GetString(SI_BUFFS_OPTIONS_ALL_ENABLED), GetString(SI_LIBFURY_IMPORTANT_ONLY),
        GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) }
    local LEVEL_IDS = { "all", "imp", "none" }

    function T.ChatOptions()
        return {
            { type = "header", name = GetString(SI_LIBFURY_CHAT_MESSAGES), tip = GetString(SI_LIBFURY_WHICH_CHAT_LINES_FURY_S_ADDONS) },
            { type = "dropdown", name = GetString(SI_LIBFURY_ALL_MY_ADDONS), choices = LEVEL_NAMES, choicesValues = LEVEL_IDS,
              getFunc = function() return L:GetChatLevel() end,
              setFunc = function(v) L:SetChatLevel(nil, nil, v) end,
              tooltip = GetString(SI_LIBFURY_FOR_EVERY_FURY_ADDON_AT_ONCE) },
            { type = "dropdown", name = CHAT,
                choices = { GetString(SI_LIBFURY_SAME_AS_ALL_ADDONS), GetString(SI_BUFFS_OPTIONS_ALL_ENABLED),
                    GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) },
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

    -- The "Theme" box, the same in every Fury addon (made like the Chat messages box): one drop-down
    -- for all Fury addons and one for this addon only. A change asks to reload the UI, because a theme
    -- is read while an addon loads.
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
            -- The "One window at a time" box comes with the Theme box, so every Fury addon has it
            -- without a change of its own.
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
            choices = { string.format(GetString(SI_LIBFURY_SAME_AS_ADDON), CHAT), GetString(SI_BUFFS_OPTIONS_ALL_ENABLED),
                GetString(SI_LIBFURY_IMPORTANT_ONLY), GetString(SI_GUILDFOCUSATTRIBUTEVALUE0) },
            choicesValues = { "same", "all", "imp", "none" },
            getFunc = function() return L:GetChatLevel(CHAT, feature) or "same" end,
            setFunc = function(v) L:SetChatLevel(CHAT, feature, v) end,
            tooltip = (tip and (tip .. "\n\n") or "") .. string.format(GetString(SI_LIBFURY_SAME_AS_ADDON_FOLLOWS_THE_CHAT), CHAT) }
    end

    -- Slash commands. `long` is the addon's own command ("/furygt"): no other addon uses it, so it is
    -- always set. Each short one ("/gt") is only set when no other addon has taken it already, so this
    -- addon never takes a command away from another one.
    function T.Slash(fn, long, ...)
        SLASH_COMMANDS[long] = fn
        for i = 1, select("#", ...) do
            local short = select(i, ...)
            if SLASH_COMMANDS[short] == nil then SLASH_COMMANDS[short] = fn end
        end
    end

    -- The same words after every Fury command: settings, start, help, move. An addon calls T.SlashWord
    -- for a word it doesn't know itself: `if T.SlashWord(word) then return end`.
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
    function T.SavedVars(svName)
        local old = _G[svName]
        local newInstall = old == nil or next(old) == nil
        local saved = ZO_SavedVars:NewAccountWide(svName, 1, nil, nil, nil, "$AllAccounts")
        for key, value in pairs(old or {}) do
            if key ~= "Default" then
                if key == "version" then saved.dataVersion = value else saved[key] = value end
                old[key] = nil
            end
        end
        T.saved = saved
        return saved, newInstall
    end

    -- For an addon that makes its saved settings another way: hands them to these helpers, which keep
    -- the "Command Center isn't installed" panel's "Don't show again" in them.
    function T.UseSaved(saved)
        T.saved = saved
    end

    -- Confirm pop-up: a title, a text, a button that does it and Cancel. Nothing that reloads the UI,
    -- logs out or can't be undone runs without one. `yes` is the text on the first button (default
    -- "Confirm"); onNo is optional and runs on Cancel.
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

    -- While a pop-up is open, the pointer is put back whenever something else turned it off.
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
        if isYes then
            job.onYes()
        elseif job.onNo then
            job.onNo()
        end
        -- T.Confirm turns the cursor on itself, so it puts it away again, unless a window or a menu
        -- screen is open.
        T.BackToGame()
    end

    local function ConfirmWindow()
        if confirm then return confirm end
        local name = ADDON_NAME .. "FuryConfirm"
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        -- The game's pop-up layer (medium, level 20, like ZO_Dialogs), over the Fury windows and under
        -- the game's menus and tooltips.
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

    -- A question that comes up by itself in a fight (you are not in cursor mode) waits for the end of
    -- the fight, so it never takes the mouse and keyboard away mid-fight. One that you asked for with
    -- a click shows at once, as before. A newer waiting question replaces an older one.
    local CONFIRM_WAIT = ADDON_NAME .. "ConfirmWait"
    local confirmWaiting = nil
    local function ConfirmAfterFight(_, inCombat)
        if inCombat or not confirmWaiting then return end
        EVENT_MANAGER:UnregisterForEvent(CONFIRM_WAIT, EVENT_PLAYER_COMBAT_STATE)
        local w = confirmWaiting
        confirmWaiting = nil
        T.Confirm(w.title, w.text, w.yes, w.onYes, w.onNo, w.kind)
    end

    -- True while a Fury pop-up waits for an answer. Only added.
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
        -- Kind "info" is a message with one button; Esc closes it too. Only added: every other kind is
        -- as before.
        c.no:SetHidden(kind == "info")
        c.win:SetHeight(16 + c.title:GetTextHeight() + 10 + c.text:GetTextHeight() + 22 + 30 + 16)
        c.win:SetHidden(false)
        ConfirmKeepCursor(true)
        -- The keyboard only for a pop-up the player just asked for (L.AskedFor).
        if L.AskedFor() then c.keys:TakeFocus() end
    end

    -- Fonts (ESO's own faces only)
    T.FONT_TITLE   = L.FONT_26_THICK
    T.FONT_SECTION = L.FONT_22_THICK
    T.FONT_FLOAT   = "$(ANTIQUE_FONT)|22|outline"          -- text drawn over the game world
    -- Prose Antique on all window text (look "E"). Numbers drawn over the game world keep the game's
    -- own number font.
    T.FONT_HEADER  = "$(ANTIQUE_FONT)|19|soft-shadow-thick"
    T.FONT_BODY    = L.FONT_18
    T.FONT_NUMBER  = L.FONT_24_THICK
    T.FONT_BOLD    = L.FONT_18_THICK
    T.FONT_SMALL   = L.FONT_15 -- notes, hover tips
    T.FONT_ALERT   = "$(ANTIQUE_FONT)|40|outline"          -- the one big line of an alert
    -- A light button has dark text, and a shadow under dark letters on a light fill smears them, so
    -- light buttons draw it with none.
    T.FONT_BUTTON_LIGHT = L.FONT_18_PLAIN
    -- The same at another size, for buttons that grow (the raffle draw show): light = no shadow.
    function T.ButtonFont(size, light)
        size = math.max(math.floor((size or 18) + 0.5), 12)
        if light then return string.format("$(ANTIQUE_FONT)|%d", size) end
        return string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", size)
    end

    -- The ESO theme writes with the game's own fonts (the game's body and bold faces) in place of
    -- Prose Antique.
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

    -- The ESO theme for controls an addon made in XML (labels, text boxes, lines). Fury's theme keeps
    -- the XML look. xmlLook = { { controlName, font, colorKey }, ... } is done once the addon has
    -- loaded; rowLook[template] = { { childName, font, colorKey }, ...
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

    -- Helpers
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

    -- A color with its own alpha at each corner of a texture (tl, tr, bl, br: 0 to 1).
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

    -- The window background (look "E"): no frame line. The panel color fades out into the game over
    -- its last pixels on every side, and a worn, grainy texture of our own lies over it. It reaches
    -- SOFT_OUT pixels past the window and is solid from SOFT_IN pixels inside it.
    local WORN = "LibFury/Art/Worn.dds"
    local SOFT_OUT, SOFT_IN = 14, 18
    T.PANEL_ALPHA = 0.97

    function T.SoftBack(win)
        local name = win:GetName() .. "ThemeSoft"
        -- The ESO theme uses the game's own window backdrop.
        if ESO then
            -- A dark fill under it, because the game's backdrop alone lets windows behind show
            -- through.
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
            -- The backdrop's dark middle lay over item icons and other pictures in the window and made
            -- them look faded. The dark fill above already does that job, so only the game's frame is
            -- kept.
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

    -- Buttons: flat Fury Night buttons in place of the game's stone ones.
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
        -- A skinned edit box marks itself with furySkin = true (no button skin to light).
        if type(skin) ~= "table" then return end
        local style = skin.style
        if button:GetState() == BSTATE_DISABLED then on = false end
        T.Fade(skin.fill, on and style.topOn or style.top, on and style.bottomOn or style.bottom)
        skin.edge:SetColor((on and style.edgeOn or style.edge):UnpackRGBA())
    end
    T.LightButton = LightButton

    -- Text wider than the room it has gets a smaller size of the same font, down to 13, instead of
    -- being cut off. Longer words in other languages are the usual cause.
    local FIT_MIN = 13
    local function TextWidth(label, text)
        return label:GetStringWidth(text) / GetUIGlobalScale()
    end
    -- Only added: how wide `text` would be in this label's font, in UI units. The game's
    -- GetStringWidth answers in pixels, which only equal UI units on a 1080p screen at UI scale 1;
    -- sizes and anchors are always UI units.
    T.TextWidth = TextWidth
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
    local FIT_METHODS = { "SetText", "SetWidth", "SetDimensions" }
    local function WatchFit(button)
        for _, method in ipairs(FIT_METHODS) do
            local original = button[method]
            button[method] = function(self, ...)
                original(self, ...)
                FitButton(self)
            end
        end
        -- A template button (furyOwn) is told by its template when it shows.
        if button.furyOwn then
            button.furyShown = FitButton
        else
            button:SetHandler("OnEffectivelyShown", FitButton, "FuryFit")
        end
    end

    -- The ESO theme keeps the game's own stone button and its text colors; a "danger" button keeps its
    -- red words. A button made without the game's button art gets it here.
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

    -- A Fury-skinned T.Button keeps its tip in button.furyButtonTip and shows it from the hover-light
    -- handlers it already has, instead of two more handlers per button (each SetHandler is costly when
    -- a window is first built).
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
            if button.furyOwn then
                -- From the template: the edge and fill came with it, and it calls these two itself.
                skin = { edge = button:GetNamedChild("FuryEdge"), fill = button:GetNamedChild("FuryFill") }
                Paint(skin.fill, style.top)
                button.furyEnter, button.furyExit = SkinnedEnter, SkinnedExit
            else
                local name = button:GetName()
                local edge = T.Rect(name .. "FuryEdge", button, style.edge, DL_CONTROLS, 3)
                edge:SetAnchorFill(button)
                local fill = T.Rect(name .. "FuryFill", button, style.top, DL_CONTROLS, 4)
                fill:SetAnchor(TOPLEFT, button, TOPLEFT, 1, 1)
                fill:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -1, -1)
                skin = { edge = edge, fill = fill }
                -- Under a name of their own, so the button's other handlers (its tip) stay as they are.
                button:SetHandler("OnMouseEnter", SkinnedEnter, "FuryNight")
                button:SetHandler("OnMouseExit", SkinnedExit, "FuryNight")
            end
            button.furySkin = skin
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
        local button
        if ESO then
            button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "ZO_DefaultButton")
            button:SetHandler("OnClicked", onClick)
        else
            button = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "LibFuryButton")
            button.furyOwn = { OnClicked = onClick }
            button.furyGameSet, button.furyGameGet = button.SetHandler, button.GetHandler
            button.SetHandler, button.GetHandler = L.Btn.SetHandler, L.Btn.GetHandler
        end
        button:SetDimensions(140, 28)
        button:SetText(text)
        T.SkinButton(button, kind)
        if tip then
            -- A Fury-skinned button shows its tip from its own hover handlers.
            if type(button.furySkin) == "table" then button.furyButtonTip = tip else T.Tip(button, tip) end
        end
        return button
    end

    -- T.Resizable(win, opts) lets a window be resized by dragging its edges and corners, like Fury's
    -- Guild Toolset 1.34.59.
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
            if g.sx == -1 then
                left = zo_clamp(g.left + mx - g.mx, zo_max(0, right - maxW), right - handle.minW)
            end
            if g.sx == 1 then
                right = zo_clamp(g.right + mx - g.mx, left + handle.minW, zo_min(GuiRoot:GetWidth(), left + maxW))
            end
            if g.sy == -1 then
                top = zo_clamp(g.top + my - g.my, zo_max(0, bottom - maxH), bottom - handle.minH)
            end
            if g.sy == 1 then
                bottom = zo_clamp(g.bottom + my - g.my, top + handle.minH, zo_min(GuiRoot:GetHeight(), top + maxH))
            end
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

        -- The frame the grips live in. It follows the window: shown and hidden with it, and T.OnTop
        -- gives it the window's place in the order.
        local frame = WINDOW_MANAGER:CreateTopLevelWindow(win:GetName() .. "FuryGripFrame")
        frame:SetMouseEnabled(false)
        frame:SetDrawTier(win:GetDrawTier())
        frame:SetDrawLevel(win:GetDrawLevel())
        frame:SetAnchor(TOPLEFT, win, TOPLEFT, -GRIP_OUT, -GRIP_OUT)
        frame:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, GRIP_OUT, GRIP_OUT)
        frame:SetHidden(win:IsHidden())
        win.furyGripFrame = frame
        win:SetHandler("OnEffectivelyHidden", function()
            if handle.grip then Stop() end
            frame:SetHidden(true)
        end, "FuryGrip")

        handle.gripStart, handle.gripStop = Start, Stop

        local function MakeGrip(def)
            local name, sx, sy, cursor = def[1], def[2], def[3], def[4]
            if (sx ~= 0 and not useX) or (sy ~= 0 and not useY) then return end
            -- The template (Gear.xml) carries the four mouse handlers, so a grip needs no SetHandler.
            local grip = WINDOW_MANAGER:CreateControlFromVirtual(win:GetName() .. "FuryGrip" .. name, frame, "LibFuryGrip")
            grip.furyHandle, grip.furySx, grip.furySy, grip.furyCursor = handle, sx, sy, cursor
            -- Corners are squares; sides run between the corners.
            local x1 = sx == -1 and -GRIP_OUT or (sx == 1 and -GRIP_IN or GRIP_IN)
            local x2 = sx == -1 and GRIP_IN or (sx == 1 and GRIP_OUT or -GRIP_IN)
            local y1 = sy == -1 and -GRIP_OUT or (sy == 1 and -GRIP_IN or GRIP_IN)
            local y2 = sy == -1 and GRIP_IN or (sy == 1 and GRIP_OUT or -GRIP_IN)
            local a1 = (sy == 1 and "BOTTOM" or "TOP") .. (sx == 1 and "RIGHT" or "LEFT")
            local a2 = (sy == -1 and "TOP" or "BOTTOM") .. (sx == -1 and "LEFT" or "RIGHT")
            grip:SetAnchor(TOPLEFT, win, _G[a1], x1, y1)
            grip:SetAnchor(BOTTOMRIGHT, win, _G[a2], x2, y2)
        end

        -- The grips are made the first time the window shows.
        local made = false
        local function Shown()
            if not made then
                made = true
                for _, def in ipairs(GRIP_DEFS) do MakeGrip(def) end
            end
            frame:SetHidden(false)
        end
        win:SetHandler("OnEffectivelyShown", Shown, "FuryGrip")
        if not win:IsHidden() then Shown() end
        return handle
    end

    -- T.KeepSize(win, opts) is T.Resizable for a window with no size setting of its own: the size is
    -- remembered per window name in LibFury's saved data. Never smaller than the window was built.
    -- opts (all optional): sides, minW, minH, onSize, moved.
    function T.KeepSize(win, opts)
        opts = opts or {}
        local name = win:GetName()
        local function Sizes()
            local sv = L.sv or LibFury_Saved
            if not sv then return {} end
            if sv.sizes == nil then sv.sizes = {} end
            return sv.sizes
        end
        local handle = T.Resizable(win, {
            sides = opts.sides, minW = opts.minW, minH = opts.minH, onSize = opts.onSize, moved = opts.moved,
            get = function() return Sizes()[name] end,
            save = function(w, h) Sizes()[name] = { w = w, h = h } end,
        })
        handle:Fit()
        return handle
    end

    -- Text boxes: every box looks the same, a near-black field with an indigo edge that turns violet
    -- while you type in it. `backdrop` is the box's ZO_EditBackdrop, `edit` the text box inside it
    -- (optional), `edgeColor` an edge color of its own (optional).
    function T.SkinEdit(backdrop, edit, edgeColor)
        -- The ESO theme keeps the game's own text box. Only the room between its soft frame and the
        -- text is set (the frame ran into the text).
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
            -- The game's own frame is a soft picture that is wider than the box and ran into the text.
            -- It is made see-through, and a flat field with a 1 pixel edge is drawn instead.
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
        -- The typed text and the grey hint in the box use the header font too.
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

    -- For windows made in XML, whose fonts and colors are written there. In the ESO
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

    -- A whole window at once: every text button under `control` gets the Fury Night look and every
    -- text box its dark field, for windows whose buttons are made in XML. Buttons with no text (close,
    -- gear, check boxes) and tabs are left alone.
    local function EditIn(backdrop)
        local edit
        for j = 1, backdrop:GetNumChildren() do
            local inner = backdrop:GetChild(j)
            if inner:GetType() == CT_EDITBOX then edit = inner end
        end
        return edit
    end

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
                local edit = EditIn(child)
                if edit then T.SkinEdit(child, edit) else T.SkinAll(child, kinds) end
            elseif kind == CT_CONTROL or kind == CT_SCROLL then
                T.SkinAll(child, kinds)
            end
        end
    end

    -- The window you just opened is in front of every other Fury window. One list for all the addons,
    -- numbered upward from TOP_BASE, so the numbers stay far below 140, where the game puts its
    -- tooltips.
    local TOP_BASE = 20
    L.open = L.open or {}

    -- The game draws in three tiers, and a higher tier is always drawn over a lower one; clicking only
    -- changes the order inside a tier.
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
            -- The window's resize frame keeps the window's place in the order.
            if w.furyGripFrame then
                w.furyGripFrame:SetDrawTier(T.WINDOW_TIER)
                w.furyGripFrame:SetDrawLevel(TOP_BASE + i)
            end
            if w.furyCCPanel then
                w.furyCCPanel:SetDrawTier(T.WINDOW_TIER)
                w.furyCCPanel:SetDrawLevel(TOP_BASE + i)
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

    -- Windows fade in over 0.12 seconds when they open. Closing stays instant.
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

    -- Floating panels: one look for every panel that sits over the game world (meters, lists,
    -- trackers, markers).
    T.HUD_ALPHA = 0.85
    T.HUD_MOVE_TEXT = GetString(SI_LIBFURY_UNLOCKED_DRAG_TO_MOVE)
    T.FONT_HUD_TAG = T.Font("$(ANTIQUE_FONT)|14|soft-shadow-thick")

    -- soft = no frame: the fill fades out at its left and right side, and the frame shows only while moving.
    local HUD_SOFT = 9
    function T.Hud(name, box, soft)
        local hud, fills = {}, {}
        local function Piece(key, color, list)
            local piece = T.Rect(name .. "FuryHud" .. key, box, color, DL_BACKGROUND, 0)
            list[#list + 1] = piece
            return piece
        end
        -- The edges and the word above. A soft box has them only while it is moved, so it makes them then.
        local function MakeEdges()
            hud.top = Piece("Top", T.VIOLET, hud)
            hud.top:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
            hud.top:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 0)
            hud.top:SetHeight(2)
            hud.bottom = Piece("Bottom", T.EDGE, hud)
            hud.bottom:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, 0)
            hud.bottom:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
            hud.bottom:SetHeight(1)
            hud.left = Piece("Left", T.EDGE, hud)
            hud.left:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 2)
            hud.left:SetAnchor(BOTTOMLEFT, box, BOTTOMLEFT, 0, -1)
            hud.left:SetWidth(1)
            hud.right = Piece("Right", T.EDGE, hud)
            hud.right:SetAnchor(TOPRIGHT, box, TOPRIGHT, 0, 2)
            hud.right:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, -1)
            hud.right:SetWidth(1)
            hud.tag = WINDOW_MANAGER:CreateControl(name .. "FuryHudTag", box, CT_LABEL)
            hud.tag:SetFont(T.FONT_HUD_TAG)
            Paint(hud.tag, T.VIOLET)
            hud.tag:SetText(T.HUD_MOVE_TEXT)
            hud.tag:SetAnchor(BOTTOMLEFT, box, TOPLEFT, 0, -3)
            hud.tag:SetHidden(true)
        end
        if not soft then MakeEdges() end
        local inset = soft and HUD_SOFT or 1
        hud.fill = Piece("Fill", T.PANEL, fills)
        hud.fill:SetAnchor(TOPLEFT, box, TOPLEFT, inset, soft and 0 or 2)
        hud.fill:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, -inset, soft and 0 or -1)
        hud.fill:SetAlpha(T.HUD_ALPHA)
        if soft then
            local west, east = Piece("West", T.PANEL, fills), Piece("East", T.PANEL, fills)
            west:SetAnchor(TOPLEFT, box, TOPLEFT, 0, 0)
            west:SetAnchor(BOTTOMRIGHT, box, BOTTOMLEFT, HUD_SOFT, 0)
            east:SetAnchor(TOPLEFT, box, TOPRIGHT, -HUD_SOFT, 0)
            east:SetAnchor(BOTTOMRIGHT, box, BOTTOMRIGHT, 0, 0)
            Corners(west, T.PANEL, 0, T.HUD_ALPHA, 0, T.HUD_ALPHA)
            Corners(east, T.PANEL, T.HUD_ALPHA, 0, T.HUD_ALPHA, 0)
        end

        function hud.Set(back, moving)
            local shown = back == true or moving == true
            for _, piece in ipairs(fills) do piece:SetHidden(not shown) end
            hud.fill:SetAlpha(T.HUD_ALPHA)
            if moving == true and not hud.tag then MakeEdges() end
            if not hud.tag then return end
            for _, piece in ipairs(hud) do piece:SetHidden(not (moving == true or back == true and not soft)) end
            local frame = (moving == true) and T.VIOLET or T.EDGE
            Paint(hud.bottom, frame)
            Paint(hud.left, frame)
            Paint(hud.right, frame)
            hud.tag:SetHidden(moving ~= true)
        end
        hud.Set(false, false)
        return hud
    end

    -- Big on-screen alerts: one line of Prose Antique 40 with an outline over a soft violet wash, a
    -- short line under it colored by how urgent it is, an optional smaller second line, and a quick
    -- fade out.
    T.ALERT_FADE_MS = 250

    -- In combat the screen tint is left off, so the fight stays clear; `tint` true keeps it (the Tank
    -- Toolset Qualification test, which is meant to show mid-fight).
    function T.Alert(text, level, ms, sub, tint)
        if PRIVATE and L:IsStealth() then return end   -- quiet in Stealth mode
        text, sub = L:Scrub(text), L:Scrub(sub)
        L:PushAlert(T, CHAT, GLYPH, text, level, ms, sub, tint)
    end

    -- T.Note(text, level, ms): a sentence in the same stack as T.Alert, with the addon's icon and
    -- name, in smaller text that wraps, without the screen tint. level as T.Alert; ms is how long it
    -- stays (4000 if left out). Sounds are the addon's own.
    function T.Note(text, level, ms)
        if PRIVATE and L:IsStealth() then return end
        L:PushAlert(T, CHAT, GLYPH, L:Scrub(text), level, ms or 4000, nil, false, true)
    end

    -- "Nothing here yet": the addon's glyph, a line of text and an optional button, in the middle of
    -- an empty list. T.ShowEmpty(empty, text) shows it with that text, nil hides it.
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

    -- Window frame: opaque indigo-edged panel, title glow, accent line, glyph, Prose Antique title.
    -- Call once after the XML is loaded.
    function T.Window(win, opts)
        opts = opts or {}
        if PRIVATE then L:GuardWindow(win) end   -- won't stay open in Stealth mode
        T.KeepOnTop(win)                          -- opens in front of the other Fury windows
        local bar = opts.bar or (opts.small and TITLE_BAR_SMALL or TITLE_BAR)
        if not opts.still then T.FadeIn(win) end

        local bg = win:GetNamedChild(opts.bg or "Bg")
        bg:SetDrawLayer(DL_BACKGROUND)
        bg:SetDrawLevel(0)
        bg:SetAlpha(1)
        -- The backdrop itself is see-through; T.SoftBack draws the worn, fading panel.
        bg:SetCenterColor(0, 0, 0, 0)
        bg:SetEdgeColor(0, 0, 0, 0)
        T.SoftBack(win)

        local title = win:GetNamedChild(opts.title or "Title")
        title:SetFont(opts.font or (opts.small and T.FONT_SECTION or T.FONT_TITLE))
        if opts.plain then return end
        Paint(title, T.TEXT)

        -- No glow. The violet line under the title fades out at both ends.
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

    -- The same window header in every Fury addon: glyph, title, version, Start here, then search, the
    -- settings gear and the close button. Every one of them has a hover tip.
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

    -- Hover tips: our own tip box in Fury Night colors (dark, indigo edge, violet line on top) in
    -- place of the game's. Shown above the control, or below it when there is no room. `text` is a
    -- text, or { title = "...", text = "..." } for a tip with a heading.
    local TIP_MAX, TIP_PAD = 340, 10
    local TIP_WATCH_MS = 100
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
        local watchAt = 0
        win:SetHandler("OnUpdate", function()
            local now = GetFrameTimeMilliseconds()
            if now < watchAt then return end
            watchAt = now + TIP_WATCH_MS
            if tip.watch and tip.watch:IsHidden() then T.HideTip() end
        end)
        return tip
    end

    -- Fills the tip box and sizes it to its text. Returns its height.
    local function FillTip(box, text)
        local heading, words = nil, text
        if type(text) == "table" then heading, words = text.title, text.text end
        heading, words = L:Scrub(heading), L:Scrub(words)   -- hidden accounts read "Hidden"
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

    -- A hover tip on any control. `tip` is a text, or a function that returns one when the mouse comes
    -- in. The tip is kept on the control and shown by one shared handler (control.libFuryTip).
    local function TipEnter(self)
        local text = self.libFuryTip
        if type(text) == "function" then text = text() end
        ShowTip(self, text)
    end
    function T.Tip(control, tip)
        control.libFuryTip = tip
        if control:GetHandler("OnMouseEnter") == TipEnter and control:GetHandler("OnMouseExit") == HideTip then
            return
        end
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

    -- Tabs: bold lavender words, white on hover, and the tab you are on is white with a violet
    -- line under it. A tab is a plain button, so SetText, SetEnabled and OnClicked work as usual;
    -- call T.TabActive to mark the one you are on.
    T.FONT_TAB = T.Font(L.FONT_18_THICK)

    -- own: the tab's handlers ({ OnClicked = fn }), kept without a game call (L.Make).
    function T.Tab(name, parent, own)
        local tab = own and L.Make(name, parent, "Button", own) or WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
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

    -- Numbers, gold, dates and times: the same way in every Fury addon.
    T.COIN = "|t16:16:EsoUI/Art/currency/currency_gold.dds|t"

    function T.Num(n)
        return L.Num(zo_round(n or 0))   -- the game's grouping mark
    end

    -- String.format, then every decimal point between two digits becomes the decimal mark of the
    -- game's language (12.5 in English, 12,5 in German). Use it wherever a text holds %.1f or %.2f.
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
        if L:HidesGold() then return L.MASK_TEXT end   -- Stealth mode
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

    -- os.date with the game's own day and month names in every client language.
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
            if code == "A" then
                return zo_strformat("<<1>>", GetString("SI_GREGORIANCALENDARWEEKDAYS", t.wday))
            end
            if code == "B" then
                return zo_strformat("<<1>>", GetString("SI_GREGORIANCALENDARMONTHS", t.month))
            end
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
        if seconds < 3600 then
            return string.format(GetString(SI_LIBFURY_N_MIN_AGO), math.floor(seconds / 60))
        end
        if seconds < 86400 then
            return string.format(GetString(SI_LIBFURY_N_H_AGO), math.floor(seconds / 3600))
        end
        local days = math.floor(seconds / 86400)
        if days == 1 then return GetString(SI_LIBFURY_N1_DAY_AGO) end
        if days < 7 then return string.format(GetString(SI_LIBFURY_N_DAYS_AGO), days) end
        return T.Date(ts)
    end

    -- Settings boxes (from the Guild Toolset): every feature sits in its own box that opens and closes
    -- (a LibAddonMenu submenu, closed at first).
    local BOX_TIP = GetString(SI_LIBFURY_CLICK_TO_OPEN_OR_CLOSE_THIS)

    local function PlainName(name)
        if type(name) == "function" then name = name() end
        return zo_strlower(L.Text.Plain(name))
    end

    local function StateName(name, state)
        return function()
            local on = state()
            if on == nil then return name end
            return string.format(GetString(on and SI_LIBFURY_BOX_NAME_ON or SI_LIBFURY_BOX_NAME_OFF), name)
        end
    end

    -- Sorts each run of boxes that sit next to each other, A to Z. Same names keep their order.
    local function SortRun(list, i, j)
        local run = {}
        for k = i, j do run[#run + 1] = { option = list[k], key = PlainName(list[k].name), at = k } end
        table.sort(run, function(a, b)
            if a.key == b.key then return a.at < b.at end
            return a.key < b.key
        end)
        for k = i, j do list[k] = run[k - i + 1].option end
    end

    local function SortRuns(list)
        local i = 1
        while i <= #list do
            local j = i
            if list[i].type == "submenu" and not list[i].fixed then
                while list[j + 1] and list[j + 1].type == "submenu" and not list[j + 1].fixed do j = j + 1 end
                if j > i then SortRun(list, i, j) end
            end
            i = j + 1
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
                -- A group heading. It stays a plain heading and splits the page: the boxes under it
                -- are sorted among themselves, up to the next group heading.
                Close()
                boxed[#boxed + 1] = option
            elseif option.type == "header" and not option.sub then
                Close()
                header = option
                box = { type = "submenu", name = option.name, controls = {}, fixed = option.fixed,
                        furyPlain = option.name, state = option.state,   -- for the settings window
                        tooltip = string.format(GetString(SI_LIBFURY_CLICK_TO_SHOW_OR_HIDE_THE_SETTINGS), option.name)
                            .. (option.tip and (" " .. option.tip) or "") }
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

    -- The settings page's own title: the addon's glyph in violet and its name in the same Prose
    -- Antique as the windows. Call it with the panel LibAddonMenu's RegisterAddonPanel returned.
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

    -- A list of ticks shows the names of the picks instead of how many there are.
    local function NamePicks(option, text, drop)
        function drop:RefreshSelectedItemText()
            local picked, names = {}, {}
            for _, item in ipairs(self:GetSelectedItemData()) do picked[item.name] = true end
            for _, choice in ipairs(option.choices) do
                if picked[choice] then names[#names + 1] = choice end
            end
            text:SetText(#names > 0 and table.concat(names, ", ") or option.multiSelectNoSelectionText)
        end
    end

    -- A list of ticks already shows the saved picks.
    local function ShowsSaved(option, drop)
        local saved = {}
        for _, value in ipairs(option.getFunc() or {}) do saved[value] = true end
        for _, item in ipairs(drop:GetSelectedItemData()) do
            local value = item.value or item.name
            if not saved[value] then return false end
            saved[value] = nil
        end
        return next(saved) == nil
    end

    -- LibAddonMenu sets every list again after each change, and the game closes an open list then: you had to open
    -- it for every tick. Nothing is set again while it is right already.
    local function KeepOpen(control)
        local option, drop = control.data, control.dropdown
        local Update, Enable = control.UpdateValue, drop.SetEnabled
        local off = option.disabled
        if type(off) == "function" then off = off() end
        local enabled = not off
        function control.UpdateValue(list, toDefault, value)
            if not toDefault and value == nil and ShowsSaved(option, drop) then return end
            Update(list, toDefault, value)
        end
        function drop.SetEnabled(list, on)
            if on == enabled then return end
            enabled = on
            Enable(list, on)
        end
    end

    -- The lists of ticks on LibAddonMenu's page. option.roleList: a list of the three roles is short enough to
    -- show its names there too.
    local function StyleLists(panel)
        for _, control in ipairs(panel.controlsToRefresh or {}) do
            local option, drop = control.data, control.dropdown
            if option and option.multiSelect == true and drop then
                KeepOpen(control)
                if option.roleList and drop.m_selectedItemText then
                    NamePicks(option, drop.m_selectedItemText, drop)
                    drop:RefreshSelectedItemText()
                end
            end
        end
    end

    function T.StylePanel(panel)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(created)
            if created ~= panel or panel.furyStyled or not panel.label then return end
            panel.furyStyled = true
            StyleLists(panel)
            L.PageSearch(T, panel)
            -- The other Fury addons' settings, one click away, right of the title
            local switch = T.AddonSwitch(panel:GetName() .. "FurySwitch", panel)
            -- It sits on the Author / Version line under the title, which is short.
            local y = 32
            if panel.info then
                local top = panel.info:GetTop() - panel:GetTop() - 5
                if top > 10 and top < 80 then y = top end
            end
            switch:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -28, y)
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

    -- More from Fury: the other public Fury addons, in the same words everywhere. Shown at the end
    -- of a Start here page and of the settings page; the addon you are in is left out.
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
        { global = "FurysDPSToolset", name = "Fury's DPS Toolset", short = "DPS Toolset",
          about = GetString(SI_LIBFURY_FOR_DAMAGE_DEALERS),
          url = "https://www.esoui.com/downloads/info5271-FurysDPSToolset.html" },
        { global = "FurysGuildToolset", name = "Fury's Guild Toolset", short = "Guild Toolset",
          about = GetString(SI_LIBFURY_AN_OFFICER_S_TOOLKIT_BANK_ALERTS),
          url = "https://www.esoui.com/downloads/info5063.html" },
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
    local HOST_NAME = "Fury's Command Center"

    function T.TogetherLines()
        local rows = {}
        local function Row(name, text)
            local global
            for _, entry in ipairs(MORE) do
                if entry.name == name then global = entry.global end
            end
            local on = global ~= nil and rawget(_G, global) ~= nil
            rows[#rows + 1] = { name = name, line = (on and "|t16:16:EsoUI/Art/Buttons/checkbox_checked.dds|t "
                or "|t16:16:EsoUI/Art/Buttons/checkbox_unchecked.dds|t ") .. "|c" .. T.HEX.VIOLET .. name .. "|r  "
                .. GetString(text) .. (on and "" or ("  |c" .. T.HEX.MUTED .. GetString(SI_LIBFURY_BT_NONE) .. "|r")) }
        end
        for _, pair in ipairs(TOGETHER) do
            if pair[1] == MENU_NAME then
                Row(pair[2], pair[3])
            elseif pair[2] == MENU_NAME then
                Row(pair[1], pair[3])
            end
        end
        if MENU_NAME == HOST_NAME then
            for _, entry in ipairs(MORE) do
                if entry.name ~= HOST_NAME then Row(entry.name, SI_LIBFURY_BT_CC_ADDS) end
            end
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

    -- Start here page: a window (from the addon's StartHere.xml) with numbered sections.
    -- sections = { { title = "1. ...", lines = { "...", "..." } }, ... }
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
            L:NotMain(win)   -- a guide is a helper window (One window at a time)
            T.Window(win)
            T.CloseTip(win:GetNamedChild("Close"))
            T.FillStartPage(win, intro, sections)
            SCENE_MANAGER:RegisterTopLevel(win, false)
        end
        SCENE_MANAGER:ShowTopLevel(win)
    end

    -- Settings window: the addon's whole settings page in a Fury window of its own, with a menu on the
    -- left. Built from the same option list LibAddonMenu shows (after T.Boxes and T.MoreOptions), so
    -- the two always hold the same settings and change the same saved values.
    local SW_W, SW_H, SW_MENU, SW_PAD, SW_ROW = 900, 660, 250, 18, 30
    local WK_W, WK_H = 760, 640   -- the walkthrough window
    local SW_WIDGET = 230   -- room on the right of a row for its check box, slider or list
    local SW_CHECK = 76     -- the same for a check box alone, in a row with a hint under its name
    local WALK_BACK_MS = 100
    local WK_DOTS = 30      -- the height of the progress dots
    local FONT_IDEA = T.Font("$(ANTIQUE_FONT)|21|soft-shadow-thin")
    local FONT_HINT = T.Font(L.FONT_16)
    local TEX_DOT = "LibFury/Art/Dot.dds"   -- left half: a dot; right half: its glow
    local TICK, DASH = "|t16:16:EsoUI/Art/Cadwell/check.dds:inheritcolor|t ", "-  "

    local function Value(x)
        if type(x) == "function" then return x() end
        if type(x) == "number" then return GetString(x) end
        return x
    end

    local function Plain(text) return L.Text.Plain(text) end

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

    function T.OptionWords(option) return table.concat(Words(option, {}), "\n") end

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
                -- A group heading is a small label in the menu, not a page.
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

    -- Option.suggested may be a function, asked each time the row is shown, so a walkthrough can mark
    -- other switches after the player picks where they are.
    local function Suggested(option)
        local suggested = option.suggested
        if type(suggested) == "function" then return suggested() end
        return suggested
    end

    local function TipOf(option, inWalk)
        local name, text = Plain(Value(option.name)), Value(option.tooltip)
        local extra = {}
        if text and text ~= "" then extra[#extra + 1] = text end
        -- A walkthrough's suggestion. It is only a word: the switch stays as it is until you click it
        -- yourself.
        if inWalk and Suggested(option) then
            extra[#extra + 1] = GetString(SI_LIBFURY_SUGGESTED_FOR_A_FIRST_SETUP_IT)
        end
        local warning = Value(option.warning)
        if warning and warning ~= "" then
            extra[#extra + 1] = string.format(GetString(SI_LIBFURY_NOTE_WARNING), warning)
        end
        if option.requiresReload then extra[#extra + 1] = GetString(SI_LIBFURY_NEEDS_A_UI_RELOAD_TO_TAKE) end
        if #extra == 0 then return nil end
        if name == "" then return table.concat(extra, "\n") end
        return { title = name, text = table.concat(extra, "\n") }
    end

    local function Off(option)
        return Value(option.disabled) == true
    end

    -- The addon's intro video: the last button of a guide's first and last step.
    local function AddVideo(steps, url)
        for _, step in ipairs({ steps[1], steps[#steps] }) do
            step.controls[#step.controls + 1] = { type = "button", name = GetString(SI_LIBFURY_SH_VIDEO),
                hint = SI_LIBFURY_SH_VIDEO_HINT, func = function() RequestOpenUnsafeURL(url) end }
        end
    end

    function T.SettingsWindow(options, opts)
        opts = opts or {}
        local walk = opts.steps ~= nil   -- a first-time walkthrough
        local sw = { pages = {}, rows = {} }
        if walk then
            sw.entries = {}
            if opts.video and opts.video ~= "" then AddVideo(opts.steps, opts.video) end
            for index, step in ipairs(opts.steps) do
                sw.entries[index] = { title = Value(step.title), note = Value(step.note), intro = step.intro,
                                      idea = Value(step.idea), controls = step.controls or {}, words = "" }
            end
        else
            sw.entries = Entries(options, opts)
            -- 3 or more group headings = Jump to links (see JumpTo below)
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

        -- after a change
        local function Changed()
            for _, refresh in ipairs(sw.current and sw.current.refresh or {}) do refresh() end
            for _, row in ipairs(sw.rows) do row.Refresh() end
            if opts.panel and opts.panel.controlsToRefresh then
                CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", opts.panel)
            end
        end

        -- one page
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

            local title = Label(page, entry.idea and T.FONT_TITLE or T.FONT_SECTION, T.BLUE, width)
            title:SetText(entry.title)
            Place(title, title:GetTextHeight(), 0)
            local line = T.Rect(NewName(), page, T.VIOLET, DL_CONTROLS, 1)
            line:SetDimensions(width, 2)
            T.FadeRight(line, T.VIOLET)
            Place(line, 2, 6)
            -- A walkthrough step's big idea, its note (warning color) and its plain words. In a step with
            -- an idea the note is a quiet line at the bottom.
            if entry.idea then
                local idea = Label(page, FONT_IDEA, T.TEXT, width)
                idea:SetText(entry.idea)
                Place(idea, idea:GetTextHeight(), 10)
            end
            if entry.note and not entry.idea then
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
                local hint = walk and Value(option.hint)
                local textWidth = width - (hint and option.type == "checkbox" and SW_CHECK or SW_WIDGET) - 16
                local label = Label(row, T.FONT_BODY, T.TEXT, textWidth)
                -- "suggested" after the name, in a walkthrough only. A word, not a color alone. Set
                -- before the row is measured, so a name that wraps gets its full height.
                if walk and option.type == "checkbox" and (Suggested(option) or type(option.suggested) == "function") then
                    label:SetText(Plain(Value(option.name)) .. GetString(SI_LIBFURY_SUGGESTED))
                else
                    label:SetText(Plain(Value(option.name)))
                end
                local textHeight = label:GetTextHeight()
                if hint then
                    label:SetAnchor(TOPLEFT, row, TOPLEFT, 0, 4)
                    local line = Label(row, FONT_HINT, T.SUB, textWidth)
                    line:SetText(hint)
                    line:SetAnchor(TOPLEFT, label, BOTTOMLEFT, 0, 0)
                    textHeight = textHeight + line:GetTextHeight()
                else
                    label:SetAnchor(LEFT, row, LEFT, 0, 0)
                end
                local h = zo_max(SW_ROW, textHeight + 8, widgetHeight or 0)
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
                -- The game's own check box.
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
                -- The game's own slider (ZO_Slider) in both themes; Fury's theme tints its track
                -- violet, the ESO theme leaves it as the game draws it.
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

            -- A dropdown that keeps several picks (only added; single pick is unchanged)
            local function AddMultiDropdown(option, row, combo, drop)
                if option.multiSelectNames then
                    NamePicks(option, combo:GetNamedChild("SelectedItemText"), drop)
                end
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
                local heads = option.choicesHeads or {}   -- [i] = true: a heading in the list, not to be ticked
                for i, choice in ipairs(choices) do
                    local item = drop:CreateItemEntry(heads[i] and "|c" .. T.HEX.BLUE .. choice .. "|r" or choice, Save, not heads[i])
                    item.value = values[i]
                    drop:AddItem(item, ZO_COMBOBOX_SUPRESS_UPDATE)
                end
                drop:UpdateItems()
                local enabled   -- what SetEnabled was last given
                local function Refresh()
                    -- Setting it again after each tick closed an open list.
                    if not ShowsSaved(option, drop) then
                        -- SetSelectedItemByEval picks only the first match, so one call per saved
                        -- value (as LibAddonMenu does)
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
                -- The game's own dropdown, with the game's own list.
                local combo = WINDOW_MANAGER:CreateControlFromVirtual(NewName(), row, "ZO_ComboBox")
                combo:SetDimensions(SW_WIDGET, 28)
                combo:SetAnchor(RIGHT, row, RIGHT, 0, 0)
                local drop = ZO_ComboBox_ObjectFromContainer(combo)
                drop:SetSortsItems(false)
                drop:SetFont(T.FONT_BODY)
                -- MultiSelect = true, the game's own multi-pick list (like LibAddonMenu's):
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
                local hint = walk and Value(option.hint)
                local isHalf = option.width == "half" and not hint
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
                if hint then
                    local line = Label(page, FONT_HINT, T.SUB, width)
                    line:SetText(hint)
                    Place(line, line:GetTextHeight(), 2)
                end
                page.refresh[#page.refresh + 1] = function() button:SetEnabled(not Off(option)) end
            end

            -- 2026121501: a note in a box of its own. option.box = true (blue), "warn", "good" or
            -- "accent" (violet). A thin frame in that color and a faint fill; the note's title (if
            -- any) in that color, its text inside.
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

            -- What is on and what is off, in two columns. option.rows() = { { label = , on = }, ... }, always
            -- the same rows in the same order.
            local function AddRecap(option)
                local grid = WINDOW_MANAGER:CreateControl(NewName(), page, CT_CONTROL)
                grid:SetWidth(width)
                local column = (width - 24) / 2
                local cells, y, h = {}, 0, 0
                for i, row in ipairs(option.rows()) do
                    local left = i % 2 == 1
                    if left then y, h = y + h, 0 end
                    local mark = Label(grid, T.FONT_BODY, T.GOOD, 62)
                    mark:SetAnchor(TOPLEFT, grid, TOPLEFT, left and 0 or column + 24, y)
                    local label = Label(grid, T.FONT_BODY, T.TEXT, column - 66)
                    label:SetText(Plain(Value(row.label)))
                    label:SetAnchor(TOPLEFT, mark, TOPRIGHT, 4, 0)
                    h = zo_max(h, label:GetTextHeight() + 4)
                    cells[i] = { mark = mark, label = label }
                end
                grid:SetHeight(y + h)
                Place(grid, y + h, 10)
                local onText, offText = TICK .. GetString(SI_LIBFURY_SH_ON), DASH .. GetString(SI_LIBFURY_SH_OFF)
                page.refresh[#page.refresh + 1] = function()
                    for i, row in ipairs(option.rows()) do
                        local cell = cells[i]
                        cell.mark:SetText(row.on and onText or offText)
                        Paint(cell.mark, row.on and T.GOOD or T.MUTED)
                        Paint(cell.label, row.on and T.TEXT or T.SUB)
                    end
                end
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
                    local label = Label(page, T.FONT_BODY, T[option.color] or T.SUB, width)
                    label:SetText(text)
                    Place(label, label:GetTextHeight(), 6)
                    -- Words that change (a walkthrough's last step) are read again.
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

            -- What the feature does, before its settings.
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
                elseif kind == "recap" then AddRecap(option)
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
            if entry.note and entry.idea then
                local note = Label(page, FONT_HINT, T.SUB, width)
                note:SetText(entry.note)
                Place(note, note:GetTextHeight(), 16)
            end
            page:SetHeight(height + 20)
            return page
        end

        -- the menu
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

        -- A menu with 3 or more group headings gets a "Jump to" row under the search box, one text
        -- link per group, the same look as the Jump to row on the game's settings page.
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

        -- A group heading in the menu: a small blue label with a thin line, not clickable.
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
            -- With Jump to links on top, every group heading but the first also has a small "Back to
            -- top" link on its right (like the settings page's headings).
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
            local hover = false
            local row
            local function Entered()
                hover = true
                row.Refresh()
            end
            local function Left()
                hover = false
                row.Refresh()
            end
            local function Clicked(_, button, upInside)
                if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
                PlaySound(SOUNDS.DEFAULT_CLICK)
                Select(entry)
            end
            row = L.Make(name .. "Menu" .. index, menuChild, "Control",
                { OnMouseEnter = Entered, OnMouseExit = Left, OnMouseUp = Clicked })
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
            function row.Refresh()
                local chosen = sw.selected == entry
                light:SetHidden(not (chosen or hover))
                if ESO then
                    -- The ESO theme uses one flat color, not a fade made
                    -- with corner colors.
                    -- A plain light grey, no texture (.08's game textures were teal).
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
            row.entry = entry
            return row
        end

        -- Lays the menu out again, keeping only the entries the search finds.
        local function Filter()
            local words = zo_strlower(search and search:GetText() or "")
            local previous, first
            -- A group heading shows while at least one entry under it does.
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

        -- the walkthrough
        local stepLabel, back, nextButton, skip
        local dots = {}
        -- Seen steps are violet, the one you are on is larger and blue, later ones are dim. On the last
        -- step the seen ones turn green.
        local function PaintDots()
            local seen = sw.index == #dots and T.GOOD or T.VIOLET
            for index, dot in ipairs(dots) do
                local now, size = index == sw.index, 12
                if now then size = 18 end
                dot.mark:SetDimensions(size, size)
                dot.glow:SetHidden(not now)
                Paint(dot.mark, now and T.BLUE or (index <= sw.seen and seen or T.MUTED))
                dot.mark:SetAlpha((now or index <= sw.seen) and 1 or 0.4)
            end
        end
        local function Finish()
            -- OnDone runs from the window's OnHide, so Esc and sw:Hide() count as closing too.
            if win then SCENE_MANAGER:HideTopLevel(win) end
        end
        local function GoTo(index)
            index = zo_clamp(index, 1, #sw.entries)
            sw.index, sw.seen = index, zo_max(sw.seen or 1, index)
            Select(sw.entries[index])
            if opts.dots then PaintDots() end
            stepLabel:SetText(string.format(GetString(SI_LIBFURY_STEP_OF), index, #sw.entries))
            back:SetHidden(index == 1)
            skip:SetHidden(index == #sw.entries)
            nextButton:SetText(index == #sw.entries and (GetString(SI_DIALOG_CLOSE)) or GetString(SI_ANTIQUITY_DIGGING_FANFARE_NEXT))
        end
        -- One dot for each step under the title bar, joined by a thin line. A click goes to that step.
        local function DotTexture(dot, half, size, color)
            local mark = WINDOW_MANAGER:CreateControl(NewName(), dot, CT_TEXTURE)
            mark:SetTexture(TEX_DOT)
            mark:SetTextureCoords(half, half + 0.5, 0, 1)
            mark:SetDimensions(size, size)
            mark:SetAnchor(CENTER, dot, CENTER, 0, 0)
            Paint(mark, color)
            return mark
        end
        local function MakeDot(index, title)
            local dot = L.Make(name .. "Dot" .. index, win, "Button", { OnClicked = function() GoTo(index) end })
            dot:SetDimensions(WK_DOTS, WK_DOTS)
            dot:SetClickSound("Click")
            dot.glow, dot.mark = DotTexture(dot, 0.5, 36, T.BLUE), DotTexture(dot, 0, 12, T.MUTED)
            dot.mark:SetDrawLevel(3)
            T.Tip(dot, string.format(GetString(SI_LIBFURY_SH_DOT_TIP), index, title))
            if index == 1 then
                dot:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD - 8, 48)
            else
                dot:SetAnchor(LEFT, dots[index - 1], RIGHT, 24, 0)
                local join = T.Rect(NewName(), win, T.EDGE, DL_BACKGROUND, 2)
                join:SetAnchor(LEFT, dots[index - 1], RIGHT, -4, 0)
                join:SetDimensions(32, 2)
            end
            dots[index] = dot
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
                -- Put away by T.WalkAway it is not done: it comes back.
                if opts.onDone and not sw.away then opts.onDone() end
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
            -- SI_GAME_MENU_BACK and SI_PROMPT_SKIP_TUTORIAL_BUTTON exist only before login (pregame
            -- strings), so Back and Skip showed no words. Back = an in-game string, Skip = our own.
            back = T.Button(name .. "Back", win, GetString(SI_GAMEPAD_BACK_OPTION), function() GoTo(sw.index - 1) end,
                GetString(SI_LIBFURY_THE_STEP_BEFORE))
            back:SetDimensions(110, 30)
            back:SetAnchor(RIGHT, nextButton, LEFT, -10, 0)
            local function Skip()
                if opts.dots then GoTo(#sw.entries) else Finish() end
            end
            skip = T.Button(name .. "Skip", win, GetString(SI_LIBFURY_SKIP), Skip,
                GetString(opts.dots and SI_LIBFURY_SH_SKIP_TIP or SI_LIBFURY_CLOSES_THIS_GUIDE_WHAT_YOU_PICKED))
            skip:SetDimensions(110, 30)
            skip:SetAnchor(RIGHT, back, LEFT, -10, 0)
            stepLabel = Label(win, T.FONT_BODY, T.MUTED, 160)
            stepLabel:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD + 4, -SW_PAD - 4)
            local split = T.Rect(name .. "Split", win, T.EDGE, DL_BACKGROUND, 2)
            split:SetAlpha(0.7)
            split:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD, -SW_PAD - 42)
            split:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD - 42)
            split:SetHeight(1)

            local top = 46 + 14
            if opts.dots then
                for index, entry in ipairs(sw.entries) do MakeDot(index, entry.title) end
                top = 48 + WK_DOTS + 10
            end
            body = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Body", win, "ZO_ScrollContainer")
            body:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD, top)
            body:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD - 52)
            bodyChild = body:GetNamedChild("ScrollChild")
            sw.holder = WINDOW_MANAGER:CreateControl(name .. "Holder", win, CT_CONTROL)
            sw.holder:SetHidden(true)
            SCENE_MANAGER:RegisterTopLevel(win, false)
        end

        -- the window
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
            -- Drag the top or bottom edge to make the window taller. The pages are laid out for its
            -- width, so the width stays.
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
                -- Start = true makes Start here open this window's first page (the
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
            if opts.gear then
                gear = T.Gear(win, close, opts.gear, opts.gearTip or GetString(SI_GAME_MENU_SETTINGS))
            end
            -- The other Fury addons, one click each, in the title bar.
            L:NotMain(win)   -- a settings or Start here window is a helper window
            T.TitleIcons(win, gear or close, start)

            -- Left: the search box and the menu.
            local top = 46 + 14
            -- Above them, the drop-down that switches to another Fury addon's settings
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

            -- The Jump to row, between the search box and the menu.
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
                local function Place(entry)
                    local link = JumpLink(jump, entry.title, T.FONT_BODY, T.VIOLET,
                        string.format(GetString(SI_LIBFURY_SCROLLS_THE_LIST_TO_THE_GROUP), entry.title), function() JumpTo(entry) end)
                    local w, lh = link:GetDimensions()
                    h = zo_max(h, lh)
                    if x + w > SW_MENU and x > 6 then x, y = 6, y + h + 2 end
                    link:SetAnchor(TOPLEFT, jump, TOPLEFT, x, y)
                    x = x + w + gap
                end
                for _, entry in ipairs(sw.entries) do
                    if entry.group then Place(entry) end
                end
                jump:SetDimensions(SW_MENU, y + h)
                menuTop = jump
            end

            menu = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Menu", win, "ZO_ScrollContainer")
            menu:SetAnchor(TOPLEFT, menuTop, BOTTOMLEFT, 0, 10)
            menu:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD, -SW_PAD)
            menu:SetWidth(SW_MENU)
            menuChild = menu:GetNamedChild("ScrollChild")
            -- The menu rows you see first are made at once, the rest (below the fold) a few per frame.
            -- Before, every row was made in the click that opened the window.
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
                    for _, row in ipairs(sw.rows) do row.Refresh() end   -- see sw:Show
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
                -- The walkthrough opens on the step asked for (step 1 by default).
                if not win then BuildWalk() end
                sw.away = nil
                SCENE_MANAGER:ShowTopLevel(win)
                T.OnTop(win)   -- also when it was already open behind another window
                GoTo(step or 1)
                return
            end
            if sw.noteOpen then sw.noteOpen() end   -- notes the opening (L.Prebuild)
            if not win then
                Build()
            elseif win:IsHidden() then
                sw.resize:Fit()
            end
            if not sw.current then SelectSaved() end   -- made ahead without its page (sw:Prebuild)
            SCENE_MANAGER:ShowTopLevel(win)
            T.OnTop(win)
            -- Settings may have changed on the game's settings page or by a key since last time.
            if sw.current then for _, refresh in ipairs(sw.current.refresh) do refresh() end end
            for _, row in ipairs(sw.rows) do row.Refresh() end
            -- Draw the menu again once the window is on screen.
            zo_callLater(function()
                if win and not win:IsHidden() then
                    for _, row in ipairs(sw.rows) do row.Refresh() end
                end
            end, 50)
        end

        function sw:Hide()
            if win then SCENE_MANAGER:HideTopLevel(win) end
        end

        -- Redraws the step you are on (after a change made outside the walkthrough).
        function sw:Refresh()
            if win and not win:IsHidden() then Changed() end
        end

        function sw:Toggle()
            if win and not win:IsHidden() then sw:Hide() else sw:Show() end
        end

        -- An addon whose main window is its settings window can have it made ahead of time, hidden,
        -- once you stand idle after login (L.Prebuild).
        function sw:Prebuild()
            if walk then return end
            -- The window and its page are two steps (it was 0.28 s in one). Only when this character
            -- opened it in the last 7 days.
            sw.noteOpen = L.Prebuild({
                function() if not win then Build(true) end end,
                function() if win and not sw.current then SelectSaved() end end,
            }, ADDON_NAME .. ".settings")
        end

        function sw:IsShown()
            return win ~= nil and not win:IsHidden()
        end

        return sw
    end

    local function OnGameScreen()
        local scene = SCENE_MANAGER:GetCurrentScene()
        return scene == HUD_SCENE or scene == HUD_UI_SCENE
    end

    -- Puts a guide away, runs open(back) and brings the guide back on the same step: when back() is called,
    -- or when `window` (a window, or a function that returns the one that is open) closes. Opening the guide by hand meanwhile
    -- ends the wait.
    function T.WalkAway(sw, open, window)
        local step, away = sw.index, {}
        sw.away = away
        sw:Hide()
        local function Back()
            if sw.away == away then sw:Show(step) end
        end
        open(Back)
        local Watch
        -- Asked again when it closes: a list may have opened a card in a window of its own.
        local function Closed()
            local win = Value(window)
            if not win:IsHidden() then return Watch(win) end
            if OnGameScreen() then
                Back()
            elseif sw.away == away then
                sw.away = nil   -- the player went to another screen: the guide stays closed
            end
        end
        -- A moment later: the game is still closing the window when it tells us.
        function Watch(win)
            win:SetHandler("OnEffectivelyHidden", function() zo_callLater(Closed, WALK_BACK_MS) end, "FuryWalkAway")
        end
        if window then
            Watch(Value(window))
            zo_callLater(Closed, 3 * WALK_BACK_MS)   -- it did not open
        end
    end

    -- What a Start here guide is made of. Every text may be a string, a string id or a function.
    -- A guide with these parts sets opts.dots = true.
    local Guide = {}
    T.Guide = Guide

    function Guide.Text(text, color) return { type = "description", text = text, color = color } end

    -- The numbered lines "1. ...", "2. ...".
    function Guide.List(...)
        local lines = { ... }
        for i, line in ipairs(lines) do lines[i] = string.format("%d. %s", i, Value(line)) end
        return Guide.Text(table.concat(lines, "\n"), "TEXT")
    end

    -- The three kinds of note box: a new word, good to know, heads up.
    local function Note(title, box, text) return { type = "description", title = title, box = box, text = text } end
    function Guide.Word(text) return Note(SI_LIBFURY_SH_NEW_WORD, "accent", text) end
    function Guide.Know(text) return Note(SI_LIBFURY_SH_GOOD_TO_KNOW, true, text) end
    function Guide.Heads(text) return Note(SI_LIBFURY_SH_HEADS_UP, "warn", text) end

    function Guide.Remember(...)
        local list = Guide.List(...)
        list.title = SI_LIBFURY_SH_REMEMBER
        return list
    end

    -- The first step: "In this guide you will:" with the numbered list `will`, then the controls in `more`.
    function Guide.Welcome(title, idea, will, more)
        local controls = { Guide.Text(SI_LIBFURY_SH_YOU_WILL), Guide.List(unpack(will)) }
        for _, control in ipairs(more or {}) do controls[#controls + 1] = control end
        return { title = title, idea = idea, note = SI_LIBFURY_SH_WELCOME_NOTE, controls = controls }
    end

    -- The recap of the last step: every check box of these steps. A check box with recap = false stays out;
    -- recap = a text is a shorter name for it.
    function Guide.Recap(steps)
        local options = {}
        for _, step in ipairs(steps) do
            for _, control in ipairs(step.controls) do
                if control.type == "checkbox" and control.recap ~= false then
                    options[#options + 1] = control
                end
            end
        end
        return { type = "recap", rows = function()
            local rows = {}
            for i, option in ipairs(options) do
                rows[i] = { label = option.recap or option.name, on = option.getFunc() == true }
            end
            return rows
        end }
    end

    -- The Lists part sits above the Command Center's early way out below, so the Command Center gets
    -- these helpers too (its Inbox uses them). Lists: one way to filter, search, sort and select in
    -- every Fury list.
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
        -- The text is measured on its own (GetStringWidth), not as it is drawn now. A button narrower
        -- than its text draws the text cut off, and GetTextWidth then answers with the cut width
        -- ("Copy for Dis").
        local label = button:GetLabelControl()
        local width = 0
        if label then
            local icons = 0
            local text = tostring(label:GetText() or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
            text = text:gsub("|t(%d+):[^|]*|t", function(size) icons = icons + tonumber(size); return "" end)
            -- The measured text in UI units, like everything it is added to. In pixels the button came
            -- out up to twice too wide on 1440p and 4K screens and too narrow at a small UI scale.
            width = math.max(TextWidth(label, text) + icons, label:GetTextWidth()) + 28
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

    function T.PlainText(text) return L.Text.Bare(text) end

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
        -- "12-02 15:16" has no year: a month later than next month was last year.
        local month = text:match("^(%d%d)%-%d%d %d")
        if month then
            return 1, ((tonumber(month) > tonumber(os.date("%m")) + 1) and "0" or "1") .. text
        end
        local number, suffix = L.English(text):gsub(",", ""):match("^[#]?(%-?%d+%.?%d*)([kM]?)")
        if number then
            return 0, tonumber(number) * (suffix == "M" and 1000000 or suffix == "k" and 1000 or 1)
        end
        return 1, zo_strlower(text)
    end

    -- A sorted copy of rows. getValue(row) gives the cell (text or number). Empty cells go last either
    -- way, and rows that tie keep their order.
    function T.SortRows(rows, getValue, descending)
        local keyed = {}
        for i, row in ipairs(rows) do
            local value, own = getValue(row)
            local kind, key = T.SortKey(value)
            if own ~= nil and kind ~= 2 then kind, key = (type(own) == "number") and 0 or 1, own end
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

    -- Rows picked with the mouse. Ctrl-click adds or removes one row; Shift-click takes every row from
    -- the last one clicked to this one. Rows are kept by key (an @name), so the selection stays while
    -- the list is scrolled, sorted or searched.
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

    -- These helpers sit above the Command Center's early return below, so the Command Center gets them
    -- too (they were after it: CC's T had no BackToGame or AddMover).
    function T.BackToGame()
        zo_callLater(function()
            if T.ConfirmOpen and T.ConfirmOpen() then return end   -- a pop-up keeps it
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

    -- Move my windows: one screen for every Fury window on the game screen, shared by all Fury addons.
    -- See LibFury:AddMover below.
    function T.AddMover(set) L:AddMover(ADDON_NAME, set) end
    function T.StartMoving(back) L:StartMoving(T, back) end
    function T.IsMoving() return L:IsMoving() end
    function T.StopMoving() L:StopMoving() end
    -- A button of this addon's own on the move banner; onClick(button)
    function T.AddMoveButton(text, onClick, tip, width) L:AddMoveButton(ADDON_NAME .. text, text, onClick, tip, width) end

    if cfg.isMenu then
        -- Fury's Command Center is that menu itself, so it lists itself nowhere and draws no
        -- title-bar icons or "isn't installed" panel of its own.
        T.MenuOpen, T.MenuSettings, T.GLYPH, T.NAME = MenuOpen, MenuSettings, GLYPH, MENU_NAME
        return T
    end

    -- Fury's Command Center (FurysCommandCenter) lists the installed Fury addons. It is optional:
    --  this addon puts itself on it when it is installed, and nothing here runs when it
    -- is not. The retired Fury's Addons Menu is no longer looked for.
    local MENU_ENTRY = { name = MENU_NAME, glyph = GLYPH, open = MenuOpen, settings = MenuSettings, private = PRIVATE or nil }
    L.entries[#L.entries + 1] = MENU_ENTRY
    local host = L:Host()
    if host then host:Register(MENU_ENTRY) end
    T.MENU_NAME = MENU_NAME

    -- The other installed Fury addons as a row of small icons in a window's title bar. Call it after
    -- T.SetTitle. The Command Center draws them when it is installed; without it the library does.
    function T.TitleIcons(win, rightOf, start, reserve)
        T.CommandCenterPanel(win)
        L:MarkMain(MENU_NAME, win)   -- one window at a time (Windows box)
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
        -- Without a host the library draws the same row itself (LibFury:JumpIcons)
        if menuLib then menuLib:TitleIcons(win, opts) else L:JumpIcons(T, win, opts) end
    end

    -- "Fury's Command Center isn't installed": a small panel beside the window, on the side where the
    -- Fury sidebar used to be, with how to get it. It only shows while the window is open, never pops
    -- up by itself, and "Don't show again" hides it in every Fury addon.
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
        -- A window of its own, as the resize grips got. As a child of the window it sat outside the
        -- window's bounds, where the game sends no mouse, so its buttons and "Don't show again" could
        -- not be pressed.
        local panel = WINDOW_MANAGER:CreateTopLevelWindow(name)
        panel:SetWidth(PANEL_W)
        panel:SetMouseEnabled(true)
        panel:SetDrawTier(win:GetDrawTier())
        panel:SetDrawLevel(win:GetDrawLevel())
        panel:SetHidden(win:IsHidden())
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
        -- Named handlers: they sit beside the window's own, which keep working as before.
        win:SetHandler("OnEffectivelyShown", function()
            if PanelDismissed() then
                panel:SetHidden(true)
            else
                PlacePanel(win, panel)
                panel:SetHidden(false)
            end
        end, "FuryCC")
        win:SetHandler("OnEffectivelyHidden", function() panel:SetHidden(true) end, "FuryCC")
        win:SetHandler("OnMoveStop", function() PlacePanel(win, panel) end, "FuryCC")
    end

    return T
end

-- Move my windows
-- One screen to place every Fury window on the game screen against each other, whichever addon
-- it belongs to. Each addon hands over its windows once while it loads (T.AddMover).
L.movers = {}     -- { id, set } per addon, in load order
L.moveButtons = {} -- { id, text, onClick, tip, width } per added banner button, in load order

local MOVE = "LibFuryMoveMode"
local moving = false
local moveBack            -- what runs after Done or Esc (reopens the settings you came from)
local moveBackNow = false -- true when the screen closed by Done, Esc or the cursor key
local moveBanner, moveFragment
-- The three key hooks and the scene callback are only in place while the move screen is up (they
-- stayed for the rest of the session, so every later Esc ran through a function made by addon code).
local MOVE_KEYS = { "OnToggleGameMenuBinding", "OnToggleHUDUIBinding", "OnToggleUIModeBinding" }  -- Esc, ".", the other cursor key
local moveHooks = {}      -- [name] = { before = what the scene manager held (nil = its class method), mine = our hook }
local UnwatchMoving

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
    -- Above every box on the screen (the game windows' boxes covered Done)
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
    -- The buttons addons added (LibFury:AddMoveButton), right to left before Done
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

-- Cause, in the game's own scene manager (ingamescenemanager.lua): leaving a menu for the cursor
-- screen ("hudui", the base scene while the cursor is on) counts as going back to the game, so
-- ConsiderExitingUIMode turns the cursor off and shows "hud".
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
    UnwatchMoving()
    KeepCursor(false)
    HUD_UI_SCENE:RemoveFragment(moveFragment)
    moveBanner:SetHidden(true)
    SetMovers(false)
    local back = moveBackNow and moveBack
    moveBack, moveBackNow = nil, false
    if back then zo_callLater(function() back() end, 100) end
end

-- The game handles Esc and the cursor key on the game screen in more than one way, and some of them
-- never close "hudui" the normal way, so the screen could end half way.
local function TakeKey()
    if not moving then return false end
    if ZO_Dialogs_IsShowingDialog() then return false end
    L:StopMoving()
    return true
end

local function OnMoveScene(_, newState)
    if not moving then return end
    if newState == SCENE_HIDING then
        -- Done, Esc and the cursor key all go back to the plain game screen ("hud"). Ends right here
        -- (it waited for SCENE_HIDDEN)
        moveBackNow = SCENE_MANAGER:IsShowingNext("hud")
        StopMoving()
    elseif newState == SCENE_HIDDEN then
        StopMoving()
    end
end

local function WatchMoving()
    for i = 1, #MOVE_KEYS do
        local name = MOVE_KEYS[i]
        -- Still ours from last time (another addon hooked on top, so it could not be taken out):
        -- never hook a second time.
        if not moveHooks[name] then
            local before = rawget(SCENE_MANAGER, name)
            ZO_PreHook(SCENE_MANAGER, name, TakeKey)
            moveHooks[name] = { before = before, mine = rawget(SCENE_MANAGER, name) }
        end
    end
    HUD_UI_SCENE:RegisterCallback("StateChange", OnMoveScene)
end

-- Puts back what the scene manager held before. When another addon hooked the same key after us,
-- ours stays (taking it out would remove theirs too); TakeKey does nothing while not moving.
UnwatchMoving = function()
    for i = 1, #MOVE_KEYS do
        local name = MOVE_KEYS[i]
        local hook = moveHooks[name]
        if hook and rawget(SCENE_MANAGER, name) == hook.mine then
            SCENE_MANAGER[name] = hook.before
            moveHooks[name] = nil
        end
    end
    HUD_UI_SCENE:UnregisterCallback("StateChange", OnMoveScene)
end

function L:StartMoving(T, back)
    if moving then return end
    MakeMoveBanner(T)
    WatchMoving()
    moving, moveBackNow = true, false
    KeepCursor(true)
    -- An open Tank, Healer or DPS Toolset window would cover the boxes. It comes back after Done or Esc.
    local reopen = L.Roles.StepAside()
    moveBack = back or reopen
    SetMovers(true)
    HUD_UI_SCENE:AddFragment(moveFragment)
    SCENE_MANAGER:Show("hudui")
    -- From some menus the game landed on the game screen WITHOUT the cursor, so nothing showed until
    -- you pressed the cursor key. Turn the cursor on ourselves, once now and once more after the menu
    -- has closed.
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

-- Done (and an addon's own "move" command a second time) ends the screen itself: everything locks and
-- back() runs at once, then the cursor goes away. Before, Done only asked the game to leave cursor
-- mode and waited for the screen to close, which could leave you stuck.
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

-- Stealth mode
L.MASK = "•••"
L.MASK_TEXT = ZO_ColorDef:New("8A86B0"):Colorize(L.MASK)
L.HIDDEN = GetString(SI_LIBFURY_HIDDEN)

local stealthHooks = {}   -- functions run with (on) each time Stealth mode is turned on or off
local guarded = {}        -- windows of the private addons
local hiddenAccounts = {} -- "@name" in lower case -> true
local hiddenWords = {}    -- every hidden name (accounts and characters) in lower case, longest first
-- A hidden account hides its characters too, without typing them in. Each source is fn(account) ->
-- list of character names of that @account (any case), or nil.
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

-- Characters, one list for every Fury addon. The game only tells an addon about the characters of the
-- account you are on.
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
        for _, entry in ipairs(list) do   -- lean-ok: the roster is small and no index of it is kept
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

-- The badge: "Stealth on" under the compass while Stealth is on. Drag it to move it. It takes no
-- clicks, so a stray click can't turn Stealth off.
local BADGE_ICON = "EsoUI/Art/Contacts/tabIcon_ignored_up.dds"
local BADGE_PAD, BADGE_H = 26, 32
local badge

local function BuildBadge()
    -- In the theme for all Fury addons (ESO theme: the game's tan on black)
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

-- Chat messages levels, saved once per PC in LibFury_Saved.chat:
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

-- A "Fury's Addons" page in the game menu's Controls, next to Keybindings (and Addon Keybinds, when
-- libAddonKeybinds is installed).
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

-- Our page: the Fury headings A-Z, and the keys under each heading A-Z.
local function FuryKeysSorted(list)
    local groups, byCategory, layer, current = {}, {}, nil, nil
    local function Group(entry)
        local name = entry.data.categoryName
        local group = byCategory[name]
        if not group then
            group = { name = name, entry = entry, keys = {} }
            byCategory[name] = group
            groups[#groups + 1] = group
        end
        return group
    end
    for _, entry in ipairs(list.masterList) do
        if entry.typeId == 1 then
            current = nil
            if not layer then layer = entry end
        elseif entry.typeId == KEYS_CATEGORY then
            current = IsFuryCategory(entry) and Group(entry) or nil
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
    local function KeepLayer()
        if layer then
            keep[#keep + 1] = layer
            layer = nil
        end
    end
    for _, entry in ipairs(source) do
        if entry.typeId == 1 then
            layer, category, inFury = entry, nil, false
        elseif entry.typeId == KEYS_CATEGORY then
            category, inFury = entry, IsFuryCategory(entry)
            if inFury == keysMine then
                KeepLayer()
                keep[#keep + 1] = entry
                category = nil
            end
        elseif inFury == keysMine then
            KeepLayer()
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

-- One product
-- What used to need Fury's Command Center, or was done once per addon, for any two or more Fury
-- addons: the row of jump icons in a title bar, /fury, one welcome line and one stack of alerts.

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

-- Jump icons: the other Fury addons as small icons between a window's name and its version, built the
-- first time the window shows. Left-click opens the addon, right-click its settings.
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
        -- When they don't all fit, the last spot is an arrow that lists the rest
        local rest = {}
        if count < #others then
            for i = count, #others do rest[#rest + 1] = others[i] end
            count = count - 1
        end

        local row = { opts = opts, start = start, icons = {} }
        for i = 1, count do
            local entry = others[i]
            local glyph = entry.glyph or "EsoUI/Art/MainMenu/menuBar_collections_up.dds"
            local icon = L.Make(win:GetName() .. "FuryIcon" .. i, win, "Button", { OnClicked = function(_, button)
                if button == MOUSE_BUTTON_INDEX_RIGHT then
                    if entry.settings then entry.settings() end
                else
                    entry.open()
                end
            end })
            icon:SetNormalTexture(glyph)
            icon:SetMouseOverTexture((string.gsub(glyph, "_up%.dds$", "_over.dds")))
            icon:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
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

-- /fury without a host: lists the installed Fury addons; "/fury ledger" opens the one with
-- that word in its name. Set once you are in the world, only with two or more Fury addons and
-- only when no addon (the Command Center) took the command.
local FURY_TAG_COLOR = ZO_ColorDef:New("A08CFF")   -- the [Fury] tag when no theme is set
local function FurySay(text)
    local T = L.themes[1]
    local tag = T and T.TAG and (T.TAG .. "[Fury]|r") or FURY_TAG_COLOR:Colorize("[Fury]")
    CHAT_ROUTER:AddSystemMessage(tag .. " " .. text)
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

-- The welcome line (T.Welcome). One new addon: its own line, as before. Several in one login:
-- one line that names them, in place of one line each.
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

-- The alert stack (T.Alert): the alerts of every Fury addon in one place, the newest on top at full
-- size, up to three lines, each with its addon's icon and name.
local ALERT_ID = "LibFuryAlerts"
local ALERT_W, ALERT_H, ALERT_FADE_MS = 760, 170, 250
local ALERT_LOOK = {
    { text = 40, who = 22, icon = 32, h = 50, alpha = 1 },
    { text = 30, who = 18, icon = 26, h = 40, alpha = 0.92 },
    { text = 24, who = 16, icon = 22, h = 34, alpha = 0.8 },
}
local ALERT_NOTE_W, ALERT_NOTE_FONT = 520, 20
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
        -- A note's text, smaller and wrapped, in place of the big line
        local note = WINDOW_MANAGER:CreateControl(name .. "Note", row, CT_LABEL)
        note:SetAnchor(LEFT, who, RIGHT, 12, 0)
        note:SetWidth(ALERT_NOTE_W)
        note:SetMaxLineCount(3)
        note:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        note:SetHidden(true)
        alertRows[i] = { row = row, icon = icon, who = who, text = text, sub = sub, note = note }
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
            r.text:SetHidden(entry.small == true)
            r.note:SetHidden(entry.small ~= true)
            local wide, high = r.text:GetTextWidth(), look.h
            if entry.small then
                -- a note: one smaller size in every row, wrapped, up to three lines
                r.note:SetFont(T.Font("$(ANTIQUE_FONT)|" .. ALERT_NOTE_FONT .. "|outline"))
                T.Paint(r.note, entry.level == "bad" and T.BAD or entry.level == "warn" and T.WARN
                    or entry.level == "good" and T.GOOD or T.TEXT)
                r.note:SetText(entry.text)
                wide, high = r.note:GetTextWidth(), zo_max(look.h, r.note:GetTextHeight() + 10)
            end
            r.row:SetDimensions(look.icon + 8 + r.who:GetTextWidth() + 12 + wide, high)
            r.row:ClearAnchors()
            r.row:SetAnchor(TOP, alertBox, TOP, 0, y)
            y = y + high
            local has = r.sub and type(entry.sub) == "string" and entry.sub ~= ""
            if r.sub then r.sub:SetHidden(not has) end
            if has then
                r.sub:SetFont(T.FONT_FLOAT)
                T.Paint(r.sub, T.SUB)
                r.sub:SetText(entry.sub)
                y = y + r.sub:GetTextHeight() + 6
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
-- Small = true makes it a note (T.Note): smaller wrapped text, no screen tint.
function L:PushAlert(T, who, glyph, text, level, ms, sub, tint, small)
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
        wash = small ~= true and (tint == true or not IsUnitInCombat("player")),
        small = small == true,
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

-- /fcheck, a self-test of the whole set. Lists LibFury and every Fury addon in the AddOns folder with
-- its version, and says which are turned off, which did not load, and what each of those is missing (a
-- library that is not installed, turned off, or too old).
local function CheckVersion(n)
    local s = tostring(n or 0)
    if #s == 10 then return s:sub(1, 4) .. "." .. s:sub(5, 6) .. "." .. s:sub(7, 8) .. "." .. s:sub(9, 10) end
    return s
end

local function CheckName(title)
    local plain = title:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("v?%d%d%d%d%.%d%d%.%d%d%.%d%d", "")
    return zo_strtrim(plain)
end

-- One note per library the addon needs that is missing, off or too old. Returns true when the addon
-- is built on LibFury: only such an addon reports in through LibFury:New.
local function CheckNeeds(AM, i, notes)
    local usesLib = false
    for j = 1, AM:GetAddOnNumDependencies(i) do
        local dep, exists, active, minVersion, version = AM:GetAddOnDependencyInfo(i, j)
        if dep == "LibFury" then usesLib = true end
        if not exists then
            notes[#notes + 1] = string.format(GetString(SI_LIBFURY_CHECK_NEED_MISSING), dep)
        elseif not active then
            notes[#notes + 1] = string.format(GetString(SI_LIBFURY_CHECK_NEED_OFF), dep)
        elseif (version or 0) < (minVersion or 0) then
            notes[#notes + 1] = string.format(GetString(SI_LIBFURY_CHECK_NEED_NEWER),
                dep, CheckVersion(minVersion), CheckVersion(version))
        end
    end
    return usesLib
end

local function CheckRow(AM, i, plain, enabled, state, reports)
    local row = { name = plain, version = CheckVersion(AM:GetAddOnVersion(i)), state = "ok", notes = {} }
    if not enabled then
        row.state = "off"
        return row
    end
    local usesLib = CheckNeeds(AM, i, row.notes)
    if state ~= ADDON_STATE_ENABLED or #row.notes > 0 then
        row.state = "failed"
    elseif usesLib and not reports then
        row.state = "silent"
    end
    return row
end

function L:Check()
    local AM = GetAddOnManager()
    local stealth = L:IsStealth()
    local reported = {}
    for _, entry in ipairs(L.all) do reported[entry.name] = true end
    local rows, problems = {}, 0
    for i = 1, AM:GetNumAddOns() do
        local name, title, _, _, enabled, state = AM:GetAddOnInfo(i)
        local isLib = name == "LibFury"
        local plain = (isLib or name:sub(1, 5) == "Furys") and CheckName(title)
        local hidden = plain and stealth and (L.private[plain] or not (isLib or reported[plain]))
        if plain and not hidden then
            local row = CheckRow(AM, i, plain, enabled, state, reported[plain])
            if row.state == "failed" or row.state == "silent" then problems = problems + 1 end
            rows[#rows + 1] = row
        end
    end
    table.sort(rows, function(a, b) return a.name < b.name end)
    return rows, problems
end

local CHECK_LINE = {
    ok = SI_LIBFURY_CHECK_OK, off = SI_LIBFURY_CHECK_OFF,
    failed = SI_LIBFURY_CHECK_NOT_LOADED, silent = SI_LIBFURY_CHECK_SILENT,
}

local CHECK_FAIL_COLOR = ZO_ColorDef:New("FF6A5A")   -- failed or silent rows in /fcheck
local function CheckSlash()
    local rows, problems = L:Check()
    FurySay(GetString(SI_LIBFURY_CHECK_HEAD))
    for _, row in ipairs(rows) do
        local line = string.format(GetString(CHECK_LINE[row.state]), row.name, row.version)
        if row.state == "failed" or row.state == "silent" then line = CHECK_FAIL_COLOR:Colorize(line) end
        FurySay("  " .. line)
        for _, note in ipairs(row.notes) do FurySay("      " .. note) end
    end
    if problems == 0 then
        FurySay(string.format(GetString(SI_LIBFURY_CHECK_ALL_GOOD), #rows))
    else
        FurySay(string.format(GetString(SI_LIBFURY_CHECK_PROBLEMS), problems))
    end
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

-- Settings saved under an addon's old name move to its new name once. LibFury moves its own (theme and
-- one-window choices); Fury's Command Center calls LibFury:MoveRenamed for the addons it hides. Old
-- name = new name.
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
    -- Slash commands are set here, at add-on loaded, not at file level.
    SLASH_COMMANDS["/furystealth"] = function() L:ToggleStealth() end
    -- F names for every slash command. The f name is only set when no other addon has it; the old name
    -- keeps working.
    if SLASH_COMMANDS["/fstealth"] == nil then
        SLASH_COMMANDS["/fstealth"] = SLASH_COMMANDS["/furystealth"]
    end
    SLASH_COMMANDS["/furycheck"] = CheckSlash   -- the self-test of the whole set
    if SLASH_COMMANDS["/fcheck"] == nil then SLASH_COMMANDS["/fcheck"] = CheckSlash end
    -- nil only on a first install (no saved file yet); read here, after the add-on loaded
    if LibFury_Saved == nil then LibFury_Saved = {} end
    L.sv = LibFury_Saved
    L.PrebuildTrim()
    L.PrebuildListen()
    EVENT_MANAGER:RegisterForEvent("LibFury_Click", EVENT_GLOBAL_MOUSE_DOWN, function() L.clickedAt = GetFrameTimeMilliseconds() end)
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

-- Travel: who you could jump to and what a wayshrine costs, for the addons that take you to a trader.
-- What wayshrine travel costs right now (the game charges the same for any wayshrine).
function L.TravelCost()
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, _, _, _, _, _, poiType = GetFastTravelNodeInfo(nodeIndex)
        if known and poiType == POI_TYPE_WAYSHRINE then return GetRecallCost(nodeIndex) end
    end
    return nil
end

-- Everyone online you could jump to, with the zone they stand in: group members, then
-- guildmates, then friends. Each person once.
function L.OnlinePeople()
    local me, people, seen = GetDisplayName(), {}, {}
    local function Add(kind, name, key, zoneId)
        if key and key ~= "" and key ~= me and not seen[key] then
            seen[key] = true
            people[#people + 1] = { kind = kind, name = name, key = key, zoneId = zoneId }
        end
    end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and IsUnitOnline(tag) and not AreUnitsEqual(tag, "player") then
            Add("group", GetUnitName(tag), GetUnitDisplayName(tag), GetZoneId(GetUnitZoneIndex(tag)))
        end
    end
    for g = 1, GetNumGuilds() do
        local guildId = GetGuildId(g)
        for i = 1, GetNumGuildMembers(guildId) do
            local name, _, _, status = GetGuildMemberInfo(guildId, i)
            if status ~= PLAYER_STATUS_OFFLINE then
                local _, _, _, _, _, _, _, zoneId = GetGuildMemberCharacterInfo(guildId, i)
                Add("guild", name, name, zoneId)
            end
        end
    end
    for i = 1, GetNumFriends() do
        local name, _, status = GetFriendInfo(i)
        if status ~= PLAYER_STATUS_OFFLINE then
            local _, _, _, _, _, _, _, zoneId = GetFriendCharacterInfo(i)
            Add("friend", name, name, zoneId)
        end
    end
    return people
end
