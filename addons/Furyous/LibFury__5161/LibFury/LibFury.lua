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
L.LIB = 2026120804  -- the library's one version number: always the same as ## AddOnVersion in
                    -- LibFury.txt. The old count (LIB 1 to 40, in the notes below) is retired.
L.private = {}      -- (LIB 33) the menu names of the addons that asked to hide in Stealth mode
L.themes = {}       -- (LIB 40) every addon's set of helpers made by LibFury:New, in load order
L.entries = {}      -- (LIB 40) every addon's { name, glyph, open, settings, private } for a host
L.host = nil        -- (LIB 40) the addon that lists the others, once it called LibFury:SetHost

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

    -- The start of every control name these helpers make, "FurysGuildToolset" and the like.
    local ADDON_NAME = "Furys" .. (string.gsub(CHAT, " ", ""))

    ------------------------------------------------------------------------------
    -- Palette
    ------------------------------------------------------------------------------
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

    T.TAG = "|cA08CFF"                     -- chat prefix color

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
    -- A line under another name (the Guild Crier inside the Guild Toolset).
    function T.ChatAs(name, text)
        if PRIVATE and L:IsStealth() then return end   -- LIB 33: quiet in Stealth mode
        text = L:Scrub(text)
        CHAT_ROUTER:AddSystemMessage(T.TAG .. "[" .. name .. "]|r " .. text)
    end

    function T.Chat(text)
        T.ChatAs(CHAT, text)
    end

    -- The one-time welcome line. `saved` is the addon's saved table and `field` the flag in it that
    -- remembers the line was shown. Returns true the one time it prints.
    function T.Welcome(saved, field, text)
        if saved[field] then return false end
        saved[field] = true
        T.Chat(text)
        return true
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

    local function ConfirmAnswer(isYes)
        local job = confirm.job
        confirm.job = nil
        confirm.win:SetHidden(true)
        T.HideTip()
        if not job then return end
        if isYes then job.onYes() elseif job.onNo then job.onNo() end
    end

    local function ConfirmWindow()
        if confirm then return confirm end
        local name = ADDON_NAME .. "FuryConfirm"
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        win:SetDrawTier(DT_HIGH)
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

        local yes = T.Button(name .. "Yes", win, "", function() ConfirmAnswer(true) end, "Do it (Enter)", "main")
        yes:SetDimensions(150, 30)
        yes:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -CONFIRM_PAD, -16)
        local no = T.Button(name .. "No", win, GetString(SI_DIALOG_CANCEL), function() ConfirmAnswer(false) end,
            "Cancel and change nothing (Esc)")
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

        confirm = { win = win, title = title, text = text, yes = yes, keys = keys }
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
        c.win:SetHeight(16 + c.title:GetTextHeight() + 10 + c.text:GetTextHeight() + 22 + 30 + 16)
        if not IsGameCameraUIModeActive() then SetGameCameraUIMode(true) end
        c.win:SetHidden(false)
        c.keys:TakeFocus()
    end

    ------------------------------------------------------------------------------
    -- Fonts (ESO's own faces only)
    ------------------------------------------------------------------------------
    T.FONT_TITLE   = "$(ANTIQUE_FONT)|26|soft-shadow-thick"
    T.FONT_SECTION = "$(ANTIQUE_FONT)|22|soft-shadow-thick"
    T.FONT_FLOAT   = "$(ANTIQUE_FONT)|22|outline"          -- text drawn over the game world
    -- LIB 27: Prose Antique on all window text (look "E"). Numbers drawn over the game world keep
    -- the game's own number font.
    T.FONT_HEADER  = "$(ANTIQUE_FONT)|19|soft-shadow-thick"
    T.FONT_BODY    = "$(ANTIQUE_FONT)|18|soft-shadow-thin"
    T.FONT_NUMBER  = "$(ANTIQUE_FONT)|24|soft-shadow-thick"
    T.FONT_BOLD    = "$(ANTIQUE_FONT)|18|soft-shadow-thick"
    T.FONT_SMALL   = "$(ANTIQUE_FONT)|15|soft-shadow-thin" -- notes, hover tips
    T.FONT_ALERT   = "$(ANTIQUE_FONT)|40|outline"          -- the one big line of an alert
    -- LIB 32 (Albert: the Start button's text looked blurry): a light button has dark text, and a
    -- shadow under dark letters on a light fill smears them, so light buttons draw it with none.
    T.FONT_BUTTON_LIGHT = "$(ANTIQUE_FONT)|18"
    -- The same at another size, for buttons that grow (the raffle draw show): light = no shadow.
    function T.ButtonFont(size, light)
        size = math.max(math.floor((size or 18) + 0.5), 12)
        if light then return string.format("$(ANTIQUE_FONT)|%d", size) end
        return string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", size)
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

    function T.SkinButton(button, kind)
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
            button:SetHandler("OnMouseEnter", function(self) LightButton(self, true) end, "FuryNight")
            button:SetHandler("OnMouseExit", function(self) LightButton(self, false) end, "FuryNight")
        end
        skin.style = style
        button:SetFont(style.font or T.FONT_BODY)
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
        if tip then T.Tip(button, tip) end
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
        frame:SetDrawTier(DT_HIGH)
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

    function T.OnTop(win)
        local list, kept = L.open, {}
        for i = 1, #list do
            local other = list[i]
            if other ~= win and not other:IsHidden() then kept[#kept + 1] = other end
        end
        kept[#kept + 1] = win
        L.open = kept
        win:SetDrawTier(DT_HIGH)
        for i = 1, #kept do
            local w = kept[i]
            w:SetDrawLevel(TOP_BASE + i)
            -- LIB 39: the window's resize frame keeps the window's place in the order.
            if w.furyGripFrame then
                w.furyGripFrame:SetDrawTier(DT_HIGH)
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
    T.HUD_MOVE_TEXT = "Unlocked: drag to move"
    T.FONT_HUD_TAG = "$(ANTIQUE_FONT)|14|soft-shadow-thick"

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
    local ALERT_COLORS = { info = T.VIOLET, good = T.GOOD, warn = T.WARN, bad = T.BAD }
    local alert

    local function AlertBox()
        if alert then return alert end
        local name = ADDON_NAME .. "FuryAlert"
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        win:SetAnchorFill(GuiRoot)
        win:SetMouseEnabled(false)
        win:SetDrawTier(DT_HIGH)
        win:SetHidden(true)
        local wash = T.Rect(name .. "Wash", win, T.VIOLET, DL_BACKGROUND, 1)
        wash:SetAnchorFill(win)
        wash:SetAlpha(0.18)
        local text = WINDOW_MANAGER:CreateControl(name .. "Text", win, CT_LABEL)
        text:SetFont(T.FONT_ALERT)
        text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        text:SetAnchor(CENTER, win, CENTER, 0, -160)
        Paint(text, T.TEXT)
        local line = T.Rect(name .. "Line", win, T.VIOLET, DL_CONTROLS, 1)
        line:SetDimensions(220, 3)
        line:SetAnchor(TOP, text, BOTTOM, 0, 8)
        local sub = WINDOW_MANAGER:CreateControl(name .. "Sub", win, CT_LABEL)
        sub:SetFont(T.FONT_FLOAT)
        sub:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        sub:SetAnchor(TOP, line, BOTTOM, 0, 8)
        Paint(sub, T.SUB)
        local timeline = ANIMATION_MANAGER:CreateTimeline()
        local fade = timeline:InsertAnimation(ANIMATION_ALPHA, win, 0)
        fade:SetAlphaValues(1, 0)
        fade:SetDuration(T.ALERT_FADE_MS)
        alert = { win = win, text = text, line = line, sub = sub, timeline = timeline, ends = 0, keep = false }
        timeline:SetHandler("OnStop", function()
            -- Stopped by a new alert: that one stays up. Played to the end: gone.
            if alert.keep then alert.keep = false else win:SetHidden(true) end
            win:SetAlpha(1)
        end)
        return alert
    end

    function T.Alert(text, level, ms, sub)
        if PRIVATE and L:IsStealth() then return end   -- LIB 33: quiet in Stealth mode
        text, sub = L:Scrub(text), L:Scrub(sub)
        local a = AlertBox()
        if a.timeline:IsPlaying() then
            a.keep = true
            a.timeline:Stop()
        end
        a.text:SetText(text)
        Paint(a.line, ALERT_COLORS[level] or T.VIOLET)
        a.sub:SetText(sub or "")
        a.win:SetAlpha(1)
        a.win:SetHidden(false)
        ms = ms or 900
        a.ends = GetGameTimeMilliseconds() + ms
        zo_callLater(function()
            if GetGameTimeMilliseconds() >= a.ends and not a.win:IsHidden() and not a.timeline:IsPlaying() then
                a.timeline:PlayFromStart()
            end
        end, ms + 20)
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
    T.VERSION_COLOR = "|c8A86B0"

    T.FONT_VERSION = "$(ANTIQUE_FONT)|14|soft-shadow-thin"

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
        body:SetFont("$(ANTIQUE_FONT)|16|soft-shadow-thin")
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
    function T.Tip(control, tip)
        control:SetHandler("OnMouseEnter", function(self)
            if type(tip) == "function" then ShowTip(self, tip()) else ShowTip(self, tip) end
        end)
        control:SetHandler("OnMouseExit", HideTip)
    end

    -- The close button's tip, the same words everywhere.
    function T.CloseTip(button, text)
        T.Tip(button, text or "Close (Esc)")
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
        start:SetText("Start here")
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
    T.FONT_TAB = "$(ANTIQUE_FONT)|18|soft-shadow-thick"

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
        return ZO_CommaDelimitNumber(zo_round(n or 0))
    end

    function T.Short(n)
        n = n or 0
        local size = math.abs(n)
        if size < 10000 then return T.Num(n) end
        local k = zo_round(n / 100) / 10
        if math.abs(k) < 1000 then return tostring(k) .. "k" end
        return tostring(zo_round(n / 10000) / 100) .. "M"
    end

    function T.Gold(n, short)
        if L:HidesGold() then return L.MASK_TEXT end   -- LIB 33: Stealth mode
        return "|cF2C94C" .. (short and T.Short(n) or T.Num(n)) .. "|r " .. T.COIN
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
        return shown .. os.date(":%M", ts) .. (hour < 12 and " AM" or " PM")
    end

    function T.Date(ts)
        ts = ts or os.time()
        local text = os.date("%b ", ts) .. tonumber(os.date("%d", ts))
        if os.date("%Y", ts) ~= os.date("%Y") then text = text .. ", " .. os.date("%Y", ts) end
        return text
    end

    function T.DateTime(ts)
        return T.Date(ts) .. " " .. T.Time(ts)
    end

    function T.Ago(ts)
        local seconds = os.time() - (ts or 0)
        if seconds < 60 then return "just now" end
        if seconds < 3600 then return math.floor(seconds / 60) .. " min ago" end
        if seconds < 86400 then return math.floor(seconds / 3600) .. " h ago" end
        local days = math.floor(seconds / 86400)
        if days == 1 then return "1 day ago" end
        if days < 7 then return days .. " days ago" end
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
    local BOX_TIP = "Click to open or close this box."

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
            return name .. (on and "  |c5EE6A0on|r" or "  |c8A86B0off|r")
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
                        tooltip = "Click to show or hide the " .. option.name .. " settings." .. (option.tip and (" " .. option.tip) or "") }
                if option.state then box.name = StateName(option.name, option.state) end
                boxed[#boxed + 1] = box
            elseif option.type == "submenu" then
                Close()
                if not option.tooltip then
                    option.tooltip = (type(option.name) ~= "string" or option.name:find("|", 1, true)) and BOX_TIP
                        or ("Click to show or hide the " .. option.name .. " settings.")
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
    function T.StylePanel(panel)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(created)
            if created ~= panel or panel.furyStyled or not panel.label then return end
            panel.furyStyled = true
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
    T.MORE_TITLE = "More from Fury"
    T.MORE_FOOT = "All free on ESOUI and in Minion: search for \"Fury's\"."

    local MORE = {
        { global = "FurysCommandCenter", name = "Fury's Command Center", short = "Command Center",
          about = "one small strip and one page for all your Fury addons: what needs you right now, in each of them.",
          url = "https://www.esoui.com/downloads/info5131-FurysCommandCenter.html" },
        { global = "FurysGuildToolset", name = "Fury's Guild Toolset", short = "Guild Toolset",
          about = "an officer's toolkit: bank alerts, member and inactivity reports, trader week totals, raffles, event sign-ups and recruiting.",
          url = "https://www.esoui.com/downloads/info5063.html" },
        { global = "FurysCharacterTracker", name = "Fury's Character Tracker", short = "Character Tracker",
          about = "every character on one board: skill lines, crafting, research, daily writs, wallet and gear.",
          url = "https://www.esoui.com/downloads/info5078.html" },
        { global = "FurysInventoryLedger", name = "Fury's Inventory Ledger", short = "Inventory Ledger",
          about = "every item you own in one list, across all your characters, the bank and your houses, with export to Excel.",
          url = "https://www.esoui.com/downloads/info5099.html" },
        { global = "FurysAccountSync", name = "Fury's Account Sync", short = "Account Sync",
          about = "make your other accounts on this PC match your main one: settings, keybinds, addon settings and builds.",
          url = "https://www.esoui.com/downloads/info5106.html" },
        { global = "FurysQualityOfLife", name = "Fury's Quality of Life", short = "Quality of Life",
          about = "small comforts for everyday play: Select all when you deconstruct, a fishing bite alert with the right bait, a queue alert and a lock for everything you wear.",
          url = "https://www.esoui.com/downloads/info5115.html" },
        { global = "FurysTankTools", name = "Fury's Tank Tools", short = "Tank Tools",
          about = "for tanks: a warning when your target isn't taunted, a taunt list with timers, a meter and a page with your mitigation against the caps.",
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
    function T.MoreOptions(options)
        options[#options + 1] = { type = "header", name = T.MORE_TITLE }
        options[#options + 1] = { type = "description", text = table.concat(T.MoreLines(), "\n") }
        for _, entry in ipairs(T.More()) do
            local function Open() RequestOpenUnsafeURL(entry.url) end
            options[#options + 1] = { type = "button", name = entry.short, width = "half", func = Open,
                tooltip = "Opens the ESOUI page of " .. entry.name .. " in your web browser. The game asks first." }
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
        if intro then Add(intro, "$(ANTIQUE_FONT)|18|soft-shadow-thin", T.SUB, 0) end
        for _, section in ipairs(sections) do
            Add(section.title, T.FONT_SECTION, T.BLUE, previous and 16 or 0)
            for _, line in ipairs(section.lines) do
                Add(line, "$(ANTIQUE_FONT)|18|soft-shadow-thin", T.TEXT, 6)
            end
        end
        Add(T.MORE_TITLE, T.FONT_SECTION, T.BLUE, 16)
        for _, line in ipairs(T.MoreLines()) do
            Add(line, "$(ANTIQUE_FONT)|18|soft-shadow-thin", T.SUB, 6)
        end
    end

    -- Opens a Start here page. The first time, it is painted, filled and registered so Esc closes it.
    function T.StartPage(win, intro, sections)
        if not win.furyReady then
            win.furyReady = true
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
            for _, choice in ipairs(option.choices) do out[#out + 1] = Plain(choice) end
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
            list[1] = { title = "Overview", controls = {}, overview = opts.overview }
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

    local function TipOf(option, inWalk)
        local name, text = Plain(Value(option.name)), Value(option.tooltip)
        local extra = {}
        if text and text ~= "" then extra[#extra + 1] = text end
        -- LIB 36: a walkthrough's suggestion. It is only a word: the switch stays as it is until
        -- you click it yourself.
        if inWalk and option.suggested then
            extra[#extra + 1] = "Suggested for a first setup. It stays off until you turn it on yourself."
        end
        local warning = Value(option.warning)
        if warning and warning ~= "" then extra[#extra + 1] = "Note: " .. warning end
        if option.requiresReload then extra[#extra + 1] = "Needs a UI reload to take effect." end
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
                if walk and option.suggested and option.type == "checkbox" then
                    label:SetText(Plain(Value(option.name)) .. "   |cA08CFF(suggested)|r")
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
                    word:SetText(on and "On" or "Off")
                    Paint(word, off and T.MUTED or (on and T.GOOD or T.MUTED))
                    Paint(row.label, off and T.MUTED or T.TEXT)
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
                local slider = WINDOW_MANAGER:CreateControl(NewName(), row, CT_SLIDER)
                slider:SetDimensions(SW_WIDGET - 64, 16)
                slider:SetAnchor(RIGHT, value, LEFT, -10, 0)
                slider:SetMouseEnabled(true)
                slider:SetOrientation(ORIENTATION_HORIZONTAL)
                slider:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
                    "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, 8, 16)
                slider:SetMinMax(option.min, option.max)
                slider:SetValueStep(option.step or 1)
                -- LIB 27: the game's own slider track, tinted violet.
                local track = WINDOW_MANAGER:CreateControl(NewName(), slider, CT_BACKDROP)
                track:SetAnchor(TOPLEFT, slider, TOPLEFT, 0, 4)
                track:SetAnchor(BOTTOMRIGHT, slider, BOTTOMRIGHT, 0, -4)
                track:SetCenterColor(T.VOID:UnpackRGBA())
                track:SetEdgeTexture("EsoUI/Art/Tooltips/UI-SliderBackdrop.dds", 32, 4)
                local function Refresh()
                    local off = Off(option)
                    local v = option.getFunc() or option.min
                    slider:SetValue(v)
                    slider:SetEnabled(not off)
                    value:SetText(tostring(v))
                    Paint(value, off and T.MUTED or T.TEXT)
                    Paint(row.label, off and T.MUTED or T.TEXT)
                    track:SetEdgeColor((off and T.EDGE or T.VIOLET):UnpackRGBA())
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

            local function AddDropdown(option)
                local row = Row(option)
                -- LIB 27: the game's own dropdown, with the game's own list.
                local combo = WINDOW_MANAGER:CreateControlFromVirtual(NewName(), row, "ZO_ComboBox")
                combo:SetDimensions(SW_WIDGET, 28)
                combo:SetAnchor(RIGHT, row, RIGHT, 0, 0)
                local drop = ZO_ComboBox_ObjectFromContainer(combo)
                drop:SetSortsItems(false)
                drop:SetFont(T.FONT_BODY)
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

            local function AddText(option)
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
                    h:SetText("Settings")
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
                T.FadeRight(light, T.VIOLET, chosen and 0.36 or 0.18)
                bar:SetHidden(not chosen)
                Paint(label, (chosen or hover) and T.TEXT or T.SUB)
                local on
                if entry.state then on = entry.state() end
                if on == nil then
                    word:SetText("")
                else
                    word:SetText(on and "On" or "Off")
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
            stepLabel:SetText(string.format("Step %d of %d", index, #sw.entries))
            back:SetHidden(index == 1)
            skip:SetHidden(index == #sw.entries)
            nextButton:SetText(index == #sw.entries and "Close" or "Next")
        end
        local function BuildWalk()
            win = WINDOW_MANAGER:CreateTopLevelWindow(name)
            win:SetDimensions(WK_W, WK_H)
            win:SetDrawTier(DT_HIGH)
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
            nextButton = T.Button(name .. "Next", win, "Next", function()
                if sw.index >= #sw.entries then Finish() else GoTo(sw.index + 1) end
            end, "The next step. On the last step, closes this guide.", "main")
            nextButton:SetDimensions(120, 30)
            nextButton:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -SW_PAD, -SW_PAD)
            back = T.Button(name .. "Back", win, "Back", function() GoTo(sw.index - 1) end, "The step before.")
            back:SetDimensions(110, 30)
            back:SetAnchor(RIGHT, nextButton, LEFT, -10, 0)
            skip = T.Button(name .. "Skip", win, "Skip", Finish,
                "Closes this guide. What you picked so far is saved. Start here, in the title bar, brings it back.")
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
        local function Build()
            win = WINDOW_MANAGER:CreateTopLevelWindow(name)
            win:SetDimensions(SW_W, SW_H)
            win:SetDrawTier(DT_HIGH)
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
                start = T.StartButton(win, onStart, opts.startTip or "What each feature does, in plain words.")
            end
            if opts.gear then gear = T.Gear(win, close, opts.gear, opts.gearTip or "Settings") end
            -- The other Fury addons, one click each, in the title bar.
            T.TitleIcons(win, gear or close, start)

            -- Left: the search box and the menu.
            local top = 46 + 14
            local searchBack = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Search", win, "ZO_EditBackdrop")
            searchBack:SetDimensions(SW_MENU, 30)
            searchBack:SetAnchor(TOPLEFT, win, TOPLEFT, SW_PAD, top)
            search = WINDOW_MANAGER:CreateControlFromVirtual(name .. "SearchEdit", searchBack, "ZO_DefaultEditForBackdrop")
            T.SkinEdit(searchBack, search)
            local hint = Label(searchBack, T.FONT_BODY, T.MUTED, SW_MENU - 20)
            hint:SetText("Search settings")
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
            T.Tip(searchBack, "Type a word to keep only the parts whose settings or tips hold it. Esc clears it.")

            menu = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Menu", win, "ZO_ScrollContainer")
            menu:SetAnchor(TOPLEFT, searchBack, BOTTOMLEFT, 0, 10)
            menu:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, SW_PAD, -SW_PAD)
            menu:SetWidth(SW_MENU)
            menuChild = menu:GetNamedChild("ScrollChild")
            for index, entry in ipairs(sw.entries) do sw.rows[index] = MenuRow(entry, index) end
            sw.empty = Label(menuChild, T.FONT_BODY, T.MUTED, SW_MENU - 20)
            sw.empty:SetText("Nothing found. Esc clears the search.")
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
            SCENE_MANAGER:ShowTopLevel(win)
            T.OnTop(win)
            -- Settings may have changed on the game's settings page or by a key since last time.
            if sw.current then for _, refresh in ipairs(sw.current.refresh) do refresh() end end
            for _, row in ipairs(sw.rows) do row.Refresh() end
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

        function sw:IsShown()
            return win ~= nil and not win:IsHidden()
        end

        return sw
    end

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
    -- without it the title stays as it is.
    function T.TitleIcons(win, rightOf, start, reserve)
        T.CommandCenterPanel(win)
        local menuLib = L:Host()
        if not menuLib then return end
        local info = win.furyTitle
        menuLib:TitleIcons(win, {
            skip = MENU_NAME,
            label = info.label,
            version = info.versionLabel,
            rightOf = rightOf,
            reserve = reserve,
            start = start,
        })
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
        Text("One small strip and one page for all your Fury addons: what needs you right now, in each of them. It isn't installed.",
            "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.SUB, 6)
        Text("To get it, in Minion, search for", "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.TEXT, 10)
        Text(CC_NAME, "$(ANTIQUE_FONT)|18|soft-shadow-thick", T.GOLD, 2)
        Button("Open its ESOUI page", "Opens the ESOUI page of " .. CC_NAME .. " in your web browser. The game asks first.",
            function() RequestOpenUnsafeURL(CC_URL) end, 10)
        Text("Or copy the link: click the box, then Ctrl+C.", "$(ANTIQUE_FONT)|16|soft-shadow-thin", T.MUTED, 10)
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
        T.Tip(boxBg, "The link to " .. CC_NAME .. " on ESOUI. Click it to select it, then press Ctrl+C to copy it.")
        Button("Don't show again", "Hides this panel for good, in every Fury addon. Installing " .. CC_NAME .. " later works the same either way.",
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

    return T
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
L.HIDDEN = "Hidden"

local stealthHooks = {}   -- functions run with (on) each time Stealth mode is turned on or off
local guarded = {}        -- windows of the private addons
local hiddenAccounts = {} -- "@name" in lower case -> true
local hiddenWords = {}    -- every hidden name (accounts and characters) in lower case, longest first

local function ParseHidden(text)
    hiddenAccounts, hiddenWords = {}, {}
    for line in string.gmatch(text or "", "[^\r\n,;]+") do
        local word = zo_strtrim(line)
        if word ~= "" then
            local key = string.lower(word)
            if string.sub(key, 1, 1) == "@" then hiddenAccounts[key] = true end
            hiddenWords[#hiddenWords + 1] = key
        end
    end
    table.sort(hiddenWords, function(a, b) return #a > #b end)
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
    local violet = ZO_ColorDef:New("A08CFF")
    local panel = ZO_ColorDef:New("0F0E1F")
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
    label:SetFont("$(ANTIQUE_FONT)|20|soft-shadow-thick")
    label:SetColor(violet:UnpackRGBA())
    label:SetText("Stealth on")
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
    CHAT_ROUTER:AddSystemMessage("|cA08CFF[Fury's addons]|r " .. text)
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
        Say("Stealth mode is on: hidden accounts, gold amounts and your private addons are hidden. The same key, or /furystealth, turns it off.")
    else
        Say("Stealth mode is off. Everything shows again.")
    end
end

function L:ToggleStealth()
    L:SetStealth(not L:IsStealth())
end

ZO_CreateStringId("SI_BINDING_NAME_LIBFURY_STEALTH", "Turn Stealth mode on or off")
SLASH_COMMANDS["/furystealth"] = function() L:ToggleStealth() end

local function OnLoaded(_, name)
    if name ~= "LibFury" then return end
    EVENT_MANAGER:UnregisterForEvent("LibFury", EVENT_ADD_ON_LOADED)
    LibFury_Saved = LibFury_Saved or {}
    L.sv = LibFury_Saved
    ParseHidden(L.sv.hidden)
    ShowBadge()
end
EVENT_MANAGER:RegisterForEvent("LibFury", EVENT_ADD_ON_LOADED, OnLoaded)
