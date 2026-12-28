-- VisualKeybinds: Layouts.lua
-- Coordinate, keycap legend, and ESO KEY_* definitions for 6 regional keyboard
-- variants and the graphical mouse panel. Pure Lua 5.1, strictly read-only.

VisualKeybinds = VisualKeybinds or {}

local Layouts = {}
VisualKeybinds.Layouts = Layouts

-- Base pixel metrics for keyboard unit coordinates (1u = 40px, 4px gutter)
Layouts.KEY_UNIT = 40
Layouts.KEY_GAP = 4
Layouts.MOUSE_GAP = 18
Layouts.MOUSE_PANEL_WIDTH = 168
Layouts.MOUSE_PANEL_HEIGHT = 246

-- Ordered list of layout IDs for the ZO_ComboBox dropdown
Layouts.ORDER = {
    "ANSI_FULL",
    "ANSI_TKL",
    "ANSI_60",
    "ISO_UK",
    "ISO_FR",
    "ISO_DE",
}

-- Discover live ESO keyboard keycodes safely via GetKeyName(1..255) without touching _G.
local LIVE_KEY_BY_NAME = {}

local function IndexLiveKeyNames()
    if not GetKeyName then
        return
    end
    for code = 1, 255 do
        local isKeyboard = true
        if IsKeyCodeGamepadKey and IsKeyCodeGamepadKey(code) then
            isKeyboard = false
        elseif IsKeyCodeMouseKey and IsKeyCodeMouseKey(code) then
            isKeyboard = false
        end

        if isKeyboard then
            local ok, label = pcall(GetKeyName, code)
            if ok and type(label) == "string" and label ~= "" then
                local lower = string.lower(string.match(label, "^%s*(.-)%s*$") or label)
                if lower ~= "" then
                    if not LIVE_KEY_BY_NAME[lower] then
                        LIVE_KEY_BY_NAME[lower] = {}
                    end
                    table.insert(LIVE_KEY_BY_NAME[lower], code)
                end
            end
        end
    end
end

IndexLiveKeyNames()

-- Safely collect valid numeric ESO keycodes (guards against platform/version nil globals)
local function CollectKeyCodes(...)
    local codes = {}
    local seen = {}
    local count = select("#", ...)
    for i = 1, count do
        local kc = select(i, ...)
        if type(kc) == "number" and kc ~= KEY_INVALID and kc > 0 and not seen[kc] then
            seen[kc] = true
            table.insert(codes, kc)
        end
    end
    return codes
end

-- Resolve a key's ESO keycodes using explicit globals plus GetKeyName(1..255) aliases
local function ResolveKeySet(explicitCodes, keyNameAliases)
    local codes = {}
    local seen = {}

    local function AddCode(kc)
        if type(kc) == "number" and kc ~= KEY_INVALID and kc > 0 and not seen[kc] then
            seen[kc] = true
            table.insert(codes, kc)
        end
    end

    if explicitCodes then
        for i = 1, #explicitCodes do
            AddCode(explicitCodes[i])
        end
    end

    if keyNameAliases then
        for i = 1, #keyNameAliases do
            local matches = LIVE_KEY_BY_NAME[string.lower(keyNameAliases[i])]
            if matches then
                for j = 1, #matches do
                    AddCode(matches[j])
                end
            end
        end
    end

    return codes
end

-- Pre-resolved keycode sets for ESO OEM punctuation, numpad operators, and special keys
local K_LSHIFT      = CollectKeyCodes(KEY_LSHIFT, KEY_SHIFT)
local K_RSHIFT      = CollectKeyCodes(KEY_RSHIFT, KEY_SHIFT)
local K_CTRL        = CollectKeyCodes(KEY_CTRL)
local K_ALT         = CollectKeyCodes(KEY_ALT)
local K_CMD         = CollectKeyCodes(KEY_COMMAND)

local K_CAPSLOCK    = ResolveKeySet(CollectKeyCodes(KEY_CAPSLOCK, KEY_CAPS_LOCK), { "caps lock", "capslock" })
local K_PRINTSCREEN = ResolveKeySet(CollectKeyCodes(KEY_PRINTSCREEN, KEY_PRINT_SCREEN), { "print screen", "prtsc" })
local K_SCROLLLOCK  = ResolveKeySet(CollectKeyCodes(KEY_SCROLLLOCK, KEY_SCROLL_LOCK), { "scroll lock", "scrolllock" })
local K_PAUSE       = ResolveKeySet(CollectKeyCodes(KEY_PAUSE), { "pause", "pause break" })

local K_OEM_1       = ResolveKeySet(CollectKeyCodes(KEY_OEM_1, KEY_OEM_1_SEMICOLON, KEY_SEMICOLON), { ";", "semicolon" })
local K_OEM_2       = ResolveKeySet(CollectKeyCodes(KEY_OEM_2, KEY_OEM_2_FORWARD_SLASH, KEY_SLASH, KEY_FORWARD_SLASH), { "/", "slash", "forward slash" })
local K_OEM_3       = ResolveKeySet(CollectKeyCodes(KEY_OEM_3, KEY_OEM_3_GRAVE, KEY_GRAVE, KEY_TILDE), { "`", "~", "grave", "tilde" })
local K_OEM_4       = ResolveKeySet(CollectKeyCodes(KEY_OEM_4, KEY_OEM_4_LEFT_BRACKET, KEY_LEFT_BRACKET), { "[", "left bracket" })
local K_OEM_5       = ResolveKeySet(CollectKeyCodes(KEY_OEM_5, KEY_OEM_5_BACKSLASH, KEY_BACKSLASH), { "\\", "backslash" })
local K_OEM_6       = ResolveKeySet(CollectKeyCodes(KEY_OEM_6, KEY_OEM_6_RIGHT_BRACKET, KEY_RIGHT_BRACKET), { "]", "right bracket" })
local K_OEM_7       = ResolveKeySet(CollectKeyCodes(KEY_OEM_7, KEY_OEM_7_SINGLE_QUOTE, KEY_SINGLE_QUOTE, KEY_APOSTROPHE), { "'", "apostrophe", "single quote", "quote" })
local K_OEM_102     = ResolveKeySet(CollectKeyCodes(KEY_OEM_102, KEY_OEM_102_BACKSLASH), { "<", "oem 102" })
local K_OEM_MINUS   = ResolveKeySet(CollectKeyCodes(KEY_OEM_MINUS, KEY_MINUS), { "-", "minus", "hyphen" })
local K_OEM_PLUS    = ResolveKeySet(CollectKeyCodes(KEY_OEM_PLUS), { "=", "equals" })
local K_OEM_COMMA   = ResolveKeySet(CollectKeyCodes(KEY_OEM_COMMA), { ",", "comma" })
local K_OEM_PERIOD  = ResolveKeySet(CollectKeyCodes(KEY_OEM_PERIOD), { ".", "period" })

local K_NP_DIVIDE   = ResolveKeySet(CollectKeyCodes(KEY_NUMPAD_DIVIDE, KEY_NUMPAD_SLASH, KEY_DIVIDE), { "numpad /", "num /", "numpad divide", "num divide", "keypad /", "kp /", "divide" })
local K_NP_MULTIPLY = ResolveKeySet(CollectKeyCodes(KEY_NUMPAD_MULTIPLY, KEY_NUMPAD_STAR, KEY_MULTIPLY), { "numpad *", "num *", "numpad multiply", "num multiply", "keypad *", "kp *", "multiply", "*" })
local K_NP_MINUS    = ResolveKeySet(CollectKeyCodes(KEY_NUMPAD_MINUS, KEY_NUMPAD_SUBTRACT, KEY_SUBTRACT), { "numpad -", "num -", "numpad subtract", "num subtract", "keypad -", "kp -", "subtract" })
local K_NP_ADD      = ResolveKeySet(CollectKeyCodes(KEY_NUMPAD_ADD, KEY_NUMPAD_PLUS, KEY_ADD), { "numpad +", "num +", "numpad add", "num add", "keypad +", "kp +", "add", "+" })
local K_NP_ENTER    = ResolveKeySet(CollectKeyCodes(KEY_NUMPAD_ENTER), { "numpad enter", "num enter", "keypad enter", "kp enter" })
local K_NP_DOT      = ResolveKeySet(CollectKeyCodes(KEY_NUMPAD_DOT), { "numpad .", "num .", "numpad decimal", "num decimal", "keypad .", "kp .", "decimal" })

local function CombineKeySets(setA, setB)
    local merged = {}
    local seen = {}
    if setA then
        for i = 1, #setA do
            local kc = setA[i]
            if not seen[kc] then
                seen[kc] = true
                table.insert(merged, kc)
            end
        end
    end
    if setB then
        for i = 1, #setB do
            local kc = setB[i]
            if not seen[kc] then
                seen[kc] = true
                table.insert(merged, kc)
            end
        end
    end
    return merged
end

-- Create a keyboard keycap descriptor using normalized keyboard units (u)
local function MakeKey(id, label, x, y, w, h, keyCodes, opts)
    local entry = {
        id = id,
        label = label,
        x = x,
        y = y,
        w = w or 1,
        h = h or 1,
        keyCodes = keyCodes or {},
    }
    if opts then
        entry.subLabel = opts.subLabel
        entry.linkGroup = opts.linkGroup
        entry.extendTopGap = opts.extendTopGap
        entry.hideLabel = opts.hideLabel
        entry.useDynamicName = opts.useDynamicName
        entry.tooltipName = opts.tooltipName
    end
    return entry
end

-- Helper to append a list of key definitions into a destination table
local function AppendKeys(dst, src)
    for i = 1, #src do
        table.insert(dst, src[i])
    end
end

-- Compute scale-aware integer physical pixel metrics so every 0.25u key, gap,
-- and border lands on exact physical pixels with zero sub-pixel jitter.
function Layouts.GetScaledMetrics()
    local uiScale = (GetUIGlobalScale and GetUIGlobalScale()) or 1.0
    if type(uiScale) ~= "number" or uiScale <= 0 then
        uiScale = 1.0
    end

    local targetPitch = (Layouts.KEY_UNIT + Layouts.KEY_GAP) * uiScale
    local pitchPx = math.max(24, math.floor(targetPitch / 4 + 0.5) * 4)
    local gapPx = math.max(4, math.floor(Layouts.KEY_GAP * uiScale + 0.5))
    local unitPx = pitchPx - gapPx

    return uiScale, pitchPx, gapPx, unitPx
end

function Layouts.SnapToPixel(logicalValue, uiScale)
    local scale = uiScale or ((GetUIGlobalScale and GetUIGlobalScale()) or 1.0)
    if type(scale) ~= "number" or scale <= 0 then
        scale = 1.0
    end
    return math.floor(logicalValue * scale + 0.5) / scale
end

-- Compute pixel-snapped logical geometry for a keyboard keycap from unit coordinates
function Layouts.GetKeyPixelRect(keyDef, borderPx)
    local uiScale, pitchPx, gapPx = Layouts.GetScaledMetrics()
    local leftPx   = math.floor(keyDef.x * pitchPx + 0.5)
    local topPx    = math.floor(keyDef.y * pitchPx + 0.5)
    local rightPx  = math.floor((keyDef.x + keyDef.w) * pitchPx + 0.5) - gapPx
    local bottomPx = math.floor((keyDef.y + keyDef.h) * pitchPx + 0.5) - gapPx

    if keyDef.extendTopGap then
        local overlap = gapPx + (borderPx or 1)
        topPx = topPx - overlap
    end

    local widthPx  = math.max(1, rightPx - leftPx)
    local heightPx = math.max(1, bottomPx - topPx)

    return leftPx / uiScale, topPx / uiScale, widthPx / uiScale, heightPx / uiScale
end

-- Resolve a friendly display name for a keycap/mouse input (using GetKeyName where helpful)
function Layouts.GetInputDisplayName(keyDef)
    if keyDef.tooltipName and keyDef.tooltipName ~= "" then
        return keyDef.tooltipName
    end
    if keyDef.useDynamicName and GetKeyName and keyDef.keyCodes and keyDef.keyCodes[1] then
        local osName = GetKeyName(keyDef.keyCodes[1])
        if osName and osName ~= "" then
            return osName
        end
    end
    if keyDef.label and keyDef.label ~= "" then
        return string.gsub(keyDef.label, "\n", " ")
    end
    if GetKeyName and keyDef.keyCodes and keyDef.keyCodes[1] then
        local osName = GetKeyName(keyDef.keyCodes[1])
        if osName and osName ~= "" then
            return osName
        end
    end
    return keyDef.id or "Key"
end

-- Build the standard Function Row (y = 0)
local function BuildFunctionRow(includeSystemCluster)
    local keys = {
        MakeKey("ESC", "Esc", 0, 0, 1, 1, CollectKeyCodes(KEY_ESCAPE), { tooltipName = "Escape" }),

        MakeKey("F1",  "F1",  2.0,  0, 1, 1, CollectKeyCodes(KEY_F1)),
        MakeKey("F2",  "F2",  3.0,  0, 1, 1, CollectKeyCodes(KEY_F2)),
        MakeKey("F3",  "F3",  4.0,  0, 1, 1, CollectKeyCodes(KEY_F3)),
        MakeKey("F4",  "F4",  5.0,  0, 1, 1, CollectKeyCodes(KEY_F4)),

        MakeKey("F5",  "F5",  6.5,  0, 1, 1, CollectKeyCodes(KEY_F5)),
        MakeKey("F6",  "F6",  7.5,  0, 1, 1, CollectKeyCodes(KEY_F6)),
        MakeKey("F7",  "F7",  8.5,  0, 1, 1, CollectKeyCodes(KEY_F7)),
        MakeKey("F8",  "F8",  9.5,  0, 1, 1, CollectKeyCodes(KEY_F8)),

        MakeKey("F9",  "F9",  11.0, 0, 1, 1, CollectKeyCodes(KEY_F9)),
        MakeKey("F10", "F10", 12.0, 0, 1, 1, CollectKeyCodes(KEY_F10)),
        MakeKey("F11", "F11", 13.0, 0, 1, 1, CollectKeyCodes(KEY_F11)),
        MakeKey("F12", "F12", 14.0, 0, 1, 1, CollectKeyCodes(KEY_F12)),
    }

    if includeSystemCluster then
        table.insert(keys, MakeKey("PRTSC", "PrtSc", 15.5, 0, 1, 1, K_PRINTSCREEN, { tooltipName = "Print Screen" }))
        table.insert(keys, MakeKey("SCRLK", "ScrLk", 16.5, 0, 1, 1, K_SCROLLLOCK,  { tooltipName = "Scroll Lock" }))
        table.insert(keys, MakeKey("PAUSE", "Pause", 17.5, 0, 1, 1, K_PAUSE,       { tooltipName = "Pause" }))
    end

    return keys
end

-- Build the Navigation + Inverted-T Arrow cluster (x = 15.5..18.5)
local function BuildNavCluster(rowBaseY)
    local r1 = rowBaseY
    local r2 = rowBaseY + 1
    local r4 = rowBaseY + 3
    local r5 = rowBaseY + 4

    return {
        MakeKey("INS",  "Ins",  15.5, r1, 1, 1, CollectKeyCodes(KEY_INSERT),   { tooltipName = "Insert" }),
        MakeKey("HOME", "Home", 16.5, r1, 1, 1, CollectKeyCodes(KEY_HOME),     { tooltipName = "Home" }),
        MakeKey("PGUP", "PgUp", 17.5, r1, 1, 1, CollectKeyCodes(KEY_PAGEUP),   { tooltipName = "Page Up" }),

        MakeKey("DEL",  "Del",  15.5, r2, 1, 1, CollectKeyCodes(KEY_DELETE),   { tooltipName = "Delete" }),
        MakeKey("END",  "End",  16.5, r2, 1, 1, CollectKeyCodes(KEY_END),      { tooltipName = "End" }),
        MakeKey("PGDN", "PgDn", 17.5, r2, 1, 1, CollectKeyCodes(KEY_PAGEDOWN), { tooltipName = "Page Down" }),

        MakeKey("UP",    "Up",   16.5, r4, 1, 1, CollectKeyCodes(KEY_UPARROW),    { tooltipName = "Up Arrow" }),
        MakeKey("LEFT",  "Left", 15.5, r5, 1, 1, CollectKeyCodes(KEY_LEFTARROW),  { tooltipName = "Left Arrow" }),
        MakeKey("DOWN",  "Down", 16.5, r5, 1, 1, CollectKeyCodes(KEY_DOWNARROW),  { tooltipName = "Down Arrow" }),
        MakeKey("RIGHT", "Right",17.5, r5, 1, 1, CollectKeyCodes(KEY_RIGHTARROW), { tooltipName = "Right Arrow" }),
    }
end

-- Build the Standard Full-Size Numpad cluster (x = 19.0..23.0)
local function BuildNumpadCluster(rowBaseY)
    local r1 = rowBaseY
    local r2 = rowBaseY + 1
    local r3 = rowBaseY + 2
    local r4 = rowBaseY + 3
    local r5 = rowBaseY + 4

    return {
        MakeKey("NUMLK", "Num", 19.0, r1, 1, 1, CollectKeyCodes(KEY_NUMLOCK), { tooltipName = "Num Lock" }),
        MakeKey("NPDIV", "/",   20.0, r1, 1, 1, K_NP_DIVIDE,                  { tooltipName = "Numpad /" }),
        MakeKey("NPMUL", "*",   21.0, r1, 1, 1, K_NP_MULTIPLY,                { tooltipName = "Numpad *" }),
        MakeKey("NPSUB", "-",   22.0, r1, 1, 1, K_NP_MINUS,                   { tooltipName = "Numpad -" }),

        MakeKey("NP7",   "7",   19.0, r2, 1, 1, CollectKeyCodes(KEY_NUMPAD7), { tooltipName = "Numpad 7" }),
        MakeKey("NP8",   "8",   20.0, r2, 1, 1, CollectKeyCodes(KEY_NUMPAD8), { tooltipName = "Numpad 8" }),
        MakeKey("NP9",   "9",   21.0, r2, 1, 1, CollectKeyCodes(KEY_NUMPAD9), { tooltipName = "Numpad 9" }),
        MakeKey("NPADD", "+",   22.0, r2, 1, 2, K_NP_ADD,                     { tooltipName = "Numpad +" }),

        MakeKey("NP4",   "4",   19.0, r3, 1, 1, CollectKeyCodes(KEY_NUMPAD4), { tooltipName = "Numpad 4" }),
        MakeKey("NP5",   "5",   20.0, r3, 1, 1, CollectKeyCodes(KEY_NUMPAD5), { tooltipName = "Numpad 5" }),
        MakeKey("NP6",   "6",   21.0, r3, 1, 1, CollectKeyCodes(KEY_NUMPAD6), { tooltipName = "Numpad 6" }),

        MakeKey("NP1",   "1",   19.0, r4, 1, 1, CollectKeyCodes(KEY_NUMPAD1), { tooltipName = "Numpad 1" }),
        MakeKey("NP2",   "2",   20.0, r4, 1, 1, CollectKeyCodes(KEY_NUMPAD2), { tooltipName = "Numpad 2" }),
        MakeKey("NP3",   "3",   21.0, r4, 1, 1, CollectKeyCodes(KEY_NUMPAD3), { tooltipName = "Numpad 3" }),
        MakeKey("NPENT", "Ent", 22.0, r4, 1, 2, K_NP_ENTER,                   { tooltipName = "Numpad Enter" }),

        MakeKey("NP0",   "0",   19.0, r5, 2, 1, CollectKeyCodes(KEY_NUMPAD0), { tooltipName = "Numpad 0" }),
        MakeKey("NPDOT", ".",   21.0, r5, 1, 1, K_NP_DOT,                     { tooltipName = "Numpad ." }),
    }
end

-- Build the standard bottom modifier row (15.0u wide)
local function BuildBottomRow(y, altGrLabel)
    return {
        MakeKey("LCTRL", "Ctrl",  0.00,  y, 1.25, 1, K_CTRL, { tooltipName = "Ctrl" }),
        MakeKey("LWIN",  "Win",   1.25,  y, 1.25, 1, K_CMD,  { tooltipName = "Command / Win" }),
        MakeKey("LALT",  "Alt",   2.50,  y, 1.25, 1, K_ALT,  { tooltipName = "Alt" }),
        MakeKey("SPACE", "Space", 3.75,  y, 6.25, 1, CollectKeyCodes(KEY_SPACEBAR), { tooltipName = "Spacebar" }),
        MakeKey("RALT",  altGrLabel or "Alt", 10.00, y, 1.25, 1, K_ALT, { tooltipName = altGrLabel or "Alt" }),
        MakeKey("RWIN",  "Fn",    11.25, y, 1.25, 1, K_CMD,  { tooltipName = "Fn / Command" }),
        MakeKey("MENU",  "Menu",  12.50, y, 1.25, 1, {},     { tooltipName = "Menu" }),
        MakeKey("RCTRL", "Ctrl",  13.75, y, 1.25, 1, K_CTRL, { tooltipName = "Ctrl" }),
    }
end

-- Build the ANSI 60% alpha block (rows 1..5 starting at rowBaseY)
local function BuildAnsiAlphaBlock(rowBaseY, isCompact60)
    local r1 = rowBaseY
    local r2 = rowBaseY + 1
    local r3 = rowBaseY + 2
    local r4 = rowBaseY + 3
    local r5 = rowBaseY + 4

    local keys = {
        -- Row 1: Number row (15.0u)
        MakeKey("OEM3", isCompact60 and "Esc\n`" or "` ~", 0, r1, 1, 1,
            isCompact60 and CombineKeySets(K_OEM_3, CollectKeyCodes(KEY_ESCAPE)) or K_OEM_3,
            { tooltipName = isCompact60 and "` / Esc" or "` ~" }),
        MakeKey("D1", "1", 1,  r1, 1, 1, CollectKeyCodes(KEY_1)),
        MakeKey("D2", "2", 2,  r1, 1, 1, CollectKeyCodes(KEY_2)),
        MakeKey("D3", "3", 3,  r1, 1, 1, CollectKeyCodes(KEY_3)),
        MakeKey("D4", "4", 4,  r1, 1, 1, CollectKeyCodes(KEY_4)),
        MakeKey("D5", "5", 5,  r1, 1, 1, CollectKeyCodes(KEY_5)),
        MakeKey("D6", "6", 6,  r1, 1, 1, CollectKeyCodes(KEY_6)),
        MakeKey("D7", "7", 7,  r1, 1, 1, CollectKeyCodes(KEY_7)),
        MakeKey("D8", "8", 8,  r1, 1, 1, CollectKeyCodes(KEY_8)),
        MakeKey("D9", "9", 9,  r1, 1, 1, CollectKeyCodes(KEY_9)),
        MakeKey("D0", "0", 10, r1, 1, 1, CollectKeyCodes(KEY_0)),
        MakeKey("MINUS", "- _", 11, r1, 1, 1, K_OEM_MINUS, { tooltipName = "-" }),
        MakeKey("PLUS",  "= +", 12, r1, 1, 1, K_OEM_PLUS,  { tooltipName = "=" }),
        MakeKey("BKSP",  "Bksp", 13, r1, 2, 1, CollectKeyCodes(KEY_BACKSPACE), { tooltipName = "Backspace" }),

        -- Row 2: QWERTY row (15.0u)
        MakeKey("TAB", "Tab", 0, r2, 1.5, 1, CollectKeyCodes(KEY_TAB), { tooltipName = "Tab" }),
        MakeKey("Q", "Q", 1.5,  r2, 1, 1, CollectKeyCodes(KEY_Q)),
        MakeKey("W", "W", 2.5,  r2, 1, 1, CollectKeyCodes(KEY_W)),
        MakeKey("E", "E", 3.5,  r2, 1, 1, CollectKeyCodes(KEY_E)),
        MakeKey("R", "R", 4.5,  r2, 1, 1, CollectKeyCodes(KEY_R)),
        MakeKey("T", "T", 5.5,  r2, 1, 1, CollectKeyCodes(KEY_T)),
        MakeKey("Y", "Y", 6.5,  r2, 1, 1, CollectKeyCodes(KEY_Y)),
        MakeKey("U", "U", 7.5,  r2, 1, 1, CollectKeyCodes(KEY_U)),
        MakeKey("I", "I", 8.5,  r2, 1, 1, CollectKeyCodes(KEY_I)),
        MakeKey("O", "O", 9.5,  r2, 1, 1, CollectKeyCodes(KEY_O)),
        MakeKey("P", "P", 10.5, r2, 1, 1, CollectKeyCodes(KEY_P)),
        MakeKey("OEM4", "[ {",  11.5, r2, 1,   1, K_OEM_4, { tooltipName = "[" }),
        MakeKey("OEM6", "] }",  12.5, r2, 1,   1, K_OEM_6, { tooltipName = "]" }),
        MakeKey("OEM5", "\\ |", 13.5, r2, 1.5, 1, K_OEM_5, { tooltipName = "\\" }),

        -- Row 3: Home row (15.0u)
        MakeKey("CAPS", "Caps", 0, r3, 1.75, 1, K_CAPSLOCK, { tooltipName = "Caps Lock" }),
        MakeKey("A", "A", 1.75,  r3, 1, 1, CollectKeyCodes(KEY_A)),
        MakeKey("S", "S", 2.75,  r3, 1, 1, CollectKeyCodes(KEY_S)),
        MakeKey("D", "D", 3.75,  r3, 1, 1, CollectKeyCodes(KEY_D)),
        MakeKey("F", "F", 4.75,  r3, 1, 1, CollectKeyCodes(KEY_F)),
        MakeKey("G", "G", 5.75,  r3, 1, 1, CollectKeyCodes(KEY_G)),
        MakeKey("H", "H", 6.75,  r3, 1, 1, CollectKeyCodes(KEY_H)),
        MakeKey("J", "J", 7.75,  r3, 1, 1, CollectKeyCodes(KEY_J)),
        MakeKey("K", "K", 8.75,  r3, 1, 1, CollectKeyCodes(KEY_K)),
        MakeKey("L", "L", 9.75,  r3, 1, 1, CollectKeyCodes(KEY_L)),
        MakeKey("OEM1", "; :",   10.75, r3, 1,    1, K_OEM_1, { tooltipName = ";" }),
        MakeKey("OEM7", "' \"",  11.75, r3, 1,    1, K_OEM_7, { tooltipName = "'" }),
        MakeKey("ENTER", "Enter", 12.75, r3, 2.25, 1, CollectKeyCodes(KEY_ENTER), { tooltipName = "Enter" }),

        -- Row 4: Shift row (15.0u)
        MakeKey("LSHIFT", "Shift", 0, r4, 2.25, 1, K_LSHIFT, { tooltipName = "Left Shift" }),
        MakeKey("Z", "Z", 2.25, r4, 1, 1, CollectKeyCodes(KEY_Z)),
        MakeKey("X", "X", 3.25, r4, 1, 1, CollectKeyCodes(KEY_X)),
        MakeKey("C", "C", 4.25, r4, 1, 1, CollectKeyCodes(KEY_C)),
        MakeKey("V", "V", 5.25, r4, 1, 1, CollectKeyCodes(KEY_V)),
        MakeKey("B", "B", 6.25, r4, 1, 1, CollectKeyCodes(KEY_B)),
        MakeKey("N", "N", 7.25, r4, 1, 1, CollectKeyCodes(KEY_N)),
        MakeKey("M", "M", 8.25, r4, 1, 1, CollectKeyCodes(KEY_M)),
        MakeKey("COMMA",  ", <",   9.25,  r4, 1,    1, K_OEM_COMMA,  { tooltipName = "," }),
        MakeKey("PERIOD", ". >",   10.25, r4, 1,    1, K_OEM_PERIOD, { tooltipName = "." }),
        MakeKey("OEM2",   "/ ?",   11.25, r4, 1,    1, K_OEM_2,      { tooltipName = "/" }),
        MakeKey("RSHIFT", "Shift", 12.25, r4, 2.75, 1, K_RSHIFT, { tooltipName = "Right Shift" }),
    }

    AppendKeys(keys, BuildBottomRow(r5, "Alt"))
    return keys
end

-- Build ISO UK/EU QWERTY alpha block (tall L-shaped Enter + extra key beside LShift)
local function BuildIsoUkAlphaBlock(rowBaseY)
    local r1 = rowBaseY
    local r2 = rowBaseY + 1
    local r3 = rowBaseY + 2
    local r4 = rowBaseY + 3
    local r5 = rowBaseY + 4

    local keys = {
        -- Row 1: Number row (15.0u)
        MakeKey("OEM3", "` ¬", 0, r1, 1, 1, K_OEM_3, { tooltipName = "`" }),
        MakeKey("D1", "1", 1,  r1, 1, 1, CollectKeyCodes(KEY_1)),
        MakeKey("D2", "2", 2,  r1, 1, 1, CollectKeyCodes(KEY_2)),
        MakeKey("D3", "3", 3,  r1, 1, 1, CollectKeyCodes(KEY_3)),
        MakeKey("D4", "4", 4,  r1, 1, 1, CollectKeyCodes(KEY_4)),
        MakeKey("D5", "5", 5,  r1, 1, 1, CollectKeyCodes(KEY_5)),
        MakeKey("D6", "6", 6,  r1, 1, 1, CollectKeyCodes(KEY_6)),
        MakeKey("D7", "7", 7,  r1, 1, 1, CollectKeyCodes(KEY_7)),
        MakeKey("D8", "8", 8,  r1, 1, 1, CollectKeyCodes(KEY_8)),
        MakeKey("D9", "9", 9,  r1, 1, 1, CollectKeyCodes(KEY_9)),
        MakeKey("D0", "0", 10, r1, 1, 1, CollectKeyCodes(KEY_0)),
        MakeKey("MINUS", "- _", 11, r1, 1, 1, K_OEM_MINUS, { tooltipName = "-" }),
        MakeKey("PLUS",  "= +", 12, r1, 1, 1, K_OEM_PLUS,  { tooltipName = "=" }),
        MakeKey("BKSP",  "Bksp", 13, r1, 2, 1, CollectKeyCodes(KEY_BACKSPACE), { tooltipName = "Backspace" }),

        -- Row 2: QWERTY + ISO Enter Top Lip (15.0u)
        MakeKey("TAB", "Tab", 0, r2, 1.5, 1, CollectKeyCodes(KEY_TAB), { tooltipName = "Tab" }),
        MakeKey("Q", "Q", 1.5,  r2, 1, 1, CollectKeyCodes(KEY_Q)),
        MakeKey("W", "W", 2.5,  r2, 1, 1, CollectKeyCodes(KEY_W)),
        MakeKey("E", "E", 3.5,  r2, 1, 1, CollectKeyCodes(KEY_E)),
        MakeKey("R", "R", 4.5,  r2, 1, 1, CollectKeyCodes(KEY_R)),
        MakeKey("T", "T", 5.5,  r2, 1, 1, CollectKeyCodes(KEY_T)),
        MakeKey("Y", "Y", 6.5,  r2, 1, 1, CollectKeyCodes(KEY_Y)),
        MakeKey("U", "U", 7.5,  r2, 1, 1, CollectKeyCodes(KEY_U)),
        MakeKey("I", "I", 8.5,  r2, 1, 1, CollectKeyCodes(KEY_I)),
        MakeKey("O", "O", 9.5,  r2, 1, 1, CollectKeyCodes(KEY_O)),
        MakeKey("P", "P", 10.5, r2, 1, 1, CollectKeyCodes(KEY_P)),
        MakeKey("OEM4", "[ {", 11.5, r2, 1, 1, K_OEM_4, { tooltipName = "[" }),
        MakeKey("OEM6", "] }", 12.5, r2, 1, 1, K_OEM_6, { tooltipName = "]" }),
        MakeKey("ENTER_TOP", "Enter", 13.5, r2, 1.5, 1, CollectKeyCodes(KEY_ENTER),
            { linkGroup = "ISO_ENTER", tooltipName = "Enter" }),

        -- Row 3: Home row + #~ key + ISO Enter Bottom Stem (15.0u)
        MakeKey("CAPS", "Caps", 0, r3, 1.75, 1, K_CAPSLOCK, { tooltipName = "Caps Lock" }),
        MakeKey("A", "A", 1.75, r3, 1, 1, CollectKeyCodes(KEY_A)),
        MakeKey("S", "S", 2.75, r3, 1, 1, CollectKeyCodes(KEY_S)),
        MakeKey("D", "D", 3.75, r3, 1, 1, CollectKeyCodes(KEY_D)),
        MakeKey("F", "F", 4.75, r3, 1, 1, CollectKeyCodes(KEY_F)),
        MakeKey("G", "G", 5.75, r3, 1, 1, CollectKeyCodes(KEY_G)),
        MakeKey("H", "H", 6.75, r3, 1, 1, CollectKeyCodes(KEY_H)),
        MakeKey("J", "J", 7.75, r3, 1, 1, CollectKeyCodes(KEY_J)),
        MakeKey("K", "K", 8.75, r3, 1, 1, CollectKeyCodes(KEY_K)),
        MakeKey("L", "L", 9.75, r3, 1, 1, CollectKeyCodes(KEY_L)),
        MakeKey("OEM1", "; :",  10.75, r3, 1, 1, K_OEM_1, { tooltipName = ";" }),
        MakeKey("OEM7", "' @",  11.75, r3, 1, 1, K_OEM_7, { tooltipName = "'" }),
        MakeKey("OEM5", "# ~",  12.75, r3, 1, 1, K_OEM_5, { tooltipName = "#" }),
        MakeKey("ENTER_BOT", "", 13.75, r3, 1.25, 1, CollectKeyCodes(KEY_ENTER),
            { linkGroup = "ISO_ENTER", extendTopGap = true, hideLabel = true, tooltipName = "Enter" }),

        -- Row 4: Short LShift (1.25u) + ISO extra key (KEY_OEM_102) + Z..M (15.0u)
        MakeKey("LSHIFT", "Shift", 0,    r4, 1.25, 1, K_LSHIFT, { tooltipName = "Left Shift" }),
        MakeKey("OEM102", "\\ |",  1.25, r4, 1,    1, K_OEM_102, { tooltipName = "\\ | (ISO)" }),
        MakeKey("Z", "Z", 2.25, r4, 1, 1, CollectKeyCodes(KEY_Z)),
        MakeKey("X", "X", 3.25, r4, 1, 1, CollectKeyCodes(KEY_X)),
        MakeKey("C", "C", 4.25, r4, 1, 1, CollectKeyCodes(KEY_C)),
        MakeKey("V", "V", 5.25, r4, 1, 1, CollectKeyCodes(KEY_V)),
        MakeKey("B", "B", 6.25, r4, 1, 1, CollectKeyCodes(KEY_B)),
        MakeKey("N", "N", 7.25, r4, 1, 1, CollectKeyCodes(KEY_N)),
        MakeKey("M", "M", 8.25, r4, 1, 1, CollectKeyCodes(KEY_M)),
        MakeKey("COMMA",  ", <",   9.25,  r4, 1,    1, K_OEM_COMMA,  { tooltipName = "," }),
        MakeKey("PERIOD", ". >",   10.25, r4, 1,    1, K_OEM_PERIOD, { tooltipName = "." }),
        MakeKey("OEM2",   "/ ?",   11.25, r4, 1,    1, K_OEM_2,      { tooltipName = "/" }),
        MakeKey("RSHIFT", "Shift", 12.25, r4, 2.75, 1, K_RSHIFT, { tooltipName = "Right Shift" }),
    }

    AppendKeys(keys, BuildBottomRow(r5, "AltGr"))
    return keys
end

-- Build ISO FR AZERTY alpha block (A/Q, Z/W, M placement, French number row, ISO tall Enter)
local function BuildIsoFrAlphaBlock(rowBaseY)
    local r1 = rowBaseY
    local r2 = rowBaseY + 1
    local r3 = rowBaseY + 2
    local r4 = rowBaseY + 3
    local r5 = rowBaseY + 4

    local keys = {
        -- Row 1: French number row (15.0u)
        MakeKey("OEM7",  "²",    0,  r1, 1, 1, K_OEM_7, { tooltipName = "²" }),
        MakeKey("D1",    "1\n&", 1,  r1, 1, 1, CollectKeyCodes(KEY_1),     { tooltipName = "1 (&)" }),
        MakeKey("D2",    "2\né", 2,  r1, 1, 1, CollectKeyCodes(KEY_2),     { tooltipName = "2 (é)" }),
        MakeKey("D3",    "3\n\"",3,  r1, 1, 1, CollectKeyCodes(KEY_3),     { tooltipName = "3 (\")" }),
        MakeKey("D4",    "4\n'", 4,  r1, 1, 1, CollectKeyCodes(KEY_4),     { tooltipName = "4 (')" }),
        MakeKey("D5",    "5\n(", 5,  r1, 1, 1, CollectKeyCodes(KEY_5),     { tooltipName = "5 (()" }),
        MakeKey("D6",    "6\n-", 6,  r1, 1, 1, CollectKeyCodes(KEY_6),     { tooltipName = "6 (-)" }),
        MakeKey("D7",    "7\nè", 7,  r1, 1, 1, CollectKeyCodes(KEY_7),     { tooltipName = "7 (è)" }),
        MakeKey("D8",    "8\n_", 8,  r1, 1, 1, CollectKeyCodes(KEY_8),     { tooltipName = "8 (_)" }),
        MakeKey("D9",    "9\nç", 9,  r1, 1, 1, CollectKeyCodes(KEY_9),     { tooltipName = "9 (ç)" }),
        MakeKey("D0",    "0\nà", 10, r1, 1, 1, CollectKeyCodes(KEY_0),     { tooltipName = "0 (à)" }),
        MakeKey("OEM4",  ")\n°", 11, r1, 1, 1, K_OEM_4,    { tooltipName = ") °" }),
        MakeKey("PLUS",  "=\n+", 12, r1, 1, 1, K_OEM_PLUS, { tooltipName = "= +" }),
        MakeKey("BKSP",  "Bksp", 13, r1, 2, 1, CollectKeyCodes(KEY_BACKSPACE),{ tooltipName = "Backspace" }),

        -- Row 2: AZERTY row + ISO Enter Top Lip (15.0u)
        MakeKey("TAB", "Tab", 0, r2, 1.5, 1, CollectKeyCodes(KEY_TAB), { tooltipName = "Tab" }),
        MakeKey("A", "A", 1.5,  r2, 1, 1, CollectKeyCodes(KEY_A)),
        MakeKey("Z", "Z", 2.5,  r2, 1, 1, CollectKeyCodes(KEY_Z)),
        MakeKey("E", "E", 3.5,  r2, 1, 1, CollectKeyCodes(KEY_E)),
        MakeKey("R", "R", 4.5,  r2, 1, 1, CollectKeyCodes(KEY_R)),
        MakeKey("T", "T", 5.5,  r2, 1, 1, CollectKeyCodes(KEY_T)),
        MakeKey("Y", "Y", 6.5,  r2, 1, 1, CollectKeyCodes(KEY_Y)),
        MakeKey("U", "U", 7.5,  r2, 1, 1, CollectKeyCodes(KEY_U)),
        MakeKey("I", "I", 8.5,  r2, 1, 1, CollectKeyCodes(KEY_I)),
        MakeKey("O", "O", 9.5,  r2, 1, 1, CollectKeyCodes(KEY_O)),
        MakeKey("P", "P", 10.5, r2, 1, 1, CollectKeyCodes(KEY_P)),
        MakeKey("OEM6", "^ ¨", 11.5, r2, 1, 1, K_OEM_6, { tooltipName = "^ ¨" }),
        MakeKey("OEM1", "$ £", 12.5, r2, 1, 1, K_OEM_1, { tooltipName = "$ £" }),
        MakeKey("ENTER_TOP", "Enter", 13.5, r2, 1.5, 1, CollectKeyCodes(KEY_ENTER),
            { linkGroup = "ISO_ENTER", tooltipName = "Enter" }),

        -- Row 3: QSDFGHJKLM + ù + * + ISO Enter Bottom Stem (15.0u)
        MakeKey("CAPS", "Caps", 0, r3, 1.75, 1, K_CAPSLOCK, { tooltipName = "Caps Lock" }),
        MakeKey("Q", "Q", 1.75,  r3, 1, 1, CollectKeyCodes(KEY_Q)),
        MakeKey("S", "S", 2.75,  r3, 1, 1, CollectKeyCodes(KEY_S)),
        MakeKey("D", "D", 3.75,  r3, 1, 1, CollectKeyCodes(KEY_D)),
        MakeKey("F", "F", 4.75,  r3, 1, 1, CollectKeyCodes(KEY_F)),
        MakeKey("G", "G", 5.75,  r3, 1, 1, CollectKeyCodes(KEY_G)),
        MakeKey("H", "H", 6.75,  r3, 1, 1, CollectKeyCodes(KEY_H)),
        MakeKey("J", "J", 7.75,  r3, 1, 1, CollectKeyCodes(KEY_J)),
        MakeKey("K", "K", 8.75,  r3, 1, 1, CollectKeyCodes(KEY_K)),
        MakeKey("L", "L", 9.75,  r3, 1, 1, CollectKeyCodes(KEY_L)),
        MakeKey("M", "M", 10.75, r3, 1, 1, CollectKeyCodes(KEY_M)),
        MakeKey("OEM3", "ù %", 11.75, r3, 1, 1, K_OEM_3, { tooltipName = "ù %" }),
        MakeKey("OEM5", "* µ", 12.75, r3, 1, 1, K_OEM_5, { tooltipName = "* µ" }),
        MakeKey("ENTER_BOT", "", 13.75, r3, 1.25, 1, CollectKeyCodes(KEY_ENTER),
            { linkGroup = "ISO_ENTER", extendTopGap = true, hideLabel = true, tooltipName = "Enter" }),

        -- Row 4: Short LShift + <> + WXCVBN + , ; : ! (15.0u)
        MakeKey("LSHIFT", "Shift", 0,    r4, 1.25, 1, K_LSHIFT, { tooltipName = "Left Shift" }),
        MakeKey("OEM102", "< >",   1.25, r4, 1,    1, K_OEM_102, { tooltipName = "< >" }),
        MakeKey("W", "W", 2.25, r4, 1, 1, CollectKeyCodes(KEY_W)),
        MakeKey("X", "X", 3.25, r4, 1, 1, CollectKeyCodes(KEY_X)),
        MakeKey("C", "C", 4.25, r4, 1, 1, CollectKeyCodes(KEY_C)),
        MakeKey("V", "V", 5.25, r4, 1, 1, CollectKeyCodes(KEY_V)),
        MakeKey("B", "B", 6.25, r4, 1, 1, CollectKeyCodes(KEY_B)),
        MakeKey("N", "N", 7.25, r4, 1, 1, CollectKeyCodes(KEY_N)),
        MakeKey("COMMA",  ", ?",   8.25,  r4, 1,    1, K_OEM_COMMA,  { tooltipName = ", ?" }),
        MakeKey("PERIOD", "; .",   9.25,  r4, 1,    1, K_OEM_PERIOD, { tooltipName = "; ." }),
        MakeKey("OEM2",   ": /",   10.25, r4, 1,    1, K_OEM_2,      { tooltipName = ": /" }),
        MakeKey("MINUS",  "! §",   11.25, r4, 1,    1, K_OEM_MINUS,  { tooltipName = "! §" }),
        MakeKey("RSHIFT", "Shift", 12.25, r4, 2.75, 1, K_RSHIFT, { tooltipName = "Right Shift" }),
    }

    AppendKeys(keys, BuildBottomRow(r5, "AltGr"))
    return keys
end

-- Build ISO DE QWERTZ alpha block (Y/Z swap, umlauts Ü/Ö/Ä, ß, ISO tall Enter)
local function BuildIsoDeAlphaBlock(rowBaseY)
    local r1 = rowBaseY
    local r2 = rowBaseY + 1
    local r3 = rowBaseY + 2
    local r4 = rowBaseY + 3
    local r5 = rowBaseY + 4

    local keys = {
        -- Row 1: German number row (15.0u)
        MakeKey("OEM5", "^ °", 0,  r1, 1, 1, K_OEM_5, { tooltipName = "^ °" }),
        MakeKey("D1", "1", 1,  r1, 1, 1, CollectKeyCodes(KEY_1)),
        MakeKey("D2", "2", 2,  r1, 1, 1, CollectKeyCodes(KEY_2)),
        MakeKey("D3", "3", 3,  r1, 1, 1, CollectKeyCodes(KEY_3)),
        MakeKey("D4", "4", 4,  r1, 1, 1, CollectKeyCodes(KEY_4)),
        MakeKey("D5", "5", 5,  r1, 1, 1, CollectKeyCodes(KEY_5)),
        MakeKey("D6", "6", 6,  r1, 1, 1, CollectKeyCodes(KEY_6)),
        MakeKey("D7", "7", 7,  r1, 1, 1, CollectKeyCodes(KEY_7)),
        MakeKey("D8", "8", 8,  r1, 1, 1, CollectKeyCodes(KEY_8)),
        MakeKey("D9", "9", 9,  r1, 1, 1, CollectKeyCodes(KEY_9)),
        MakeKey("D0", "0", 10, r1, 1, 1, CollectKeyCodes(KEY_0)),
        MakeKey("OEM4", "ß ?", 11, r1, 1, 1, K_OEM_4,    { tooltipName = "ß ?" }),
        MakeKey("OEM6", "´ `", 12, r1, 1, 1, K_OEM_6,    { tooltipName = "´ `" }),
        MakeKey("BKSP", "Bksp", 13, r1, 2, 1, CollectKeyCodes(KEY_BACKSPACE), { tooltipName = "Backspace" }),

        -- Row 2: QWERTZ + Ü + +* + ISO Enter Top Lip (15.0u)
        MakeKey("TAB", "Tab", 0, r2, 1.5, 1, CollectKeyCodes(KEY_TAB), { tooltipName = "Tab" }),
        MakeKey("Q", "Q", 1.5,  r2, 1, 1, CollectKeyCodes(KEY_Q)),
        MakeKey("W", "W", 2.5,  r2, 1, 1, CollectKeyCodes(KEY_W)),
        MakeKey("E", "E", 3.5,  r2, 1, 1, CollectKeyCodes(KEY_E)),
        MakeKey("R", "R", 4.5,  r2, 1, 1, CollectKeyCodes(KEY_R)),
        MakeKey("T", "T", 5.5,  r2, 1, 1, CollectKeyCodes(KEY_T)),
        MakeKey("Z", "Z", 6.5,  r2, 1, 1, CollectKeyCodes(KEY_Z)),
        MakeKey("U", "U", 7.5,  r2, 1, 1, CollectKeyCodes(KEY_U)),
        MakeKey("I", "I", 8.5,  r2, 1, 1, CollectKeyCodes(KEY_I)),
        MakeKey("O", "O", 9.5,  r2, 1, 1, CollectKeyCodes(KEY_O)),
        MakeKey("P", "P", 10.5, r2, 1, 1, CollectKeyCodes(KEY_P)),
        MakeKey("OEM1", "Ü",   11.5, r2, 1, 1, K_OEM_1,    { tooltipName = "Ü" }),
        MakeKey("PLUS", "+ *", 12.5, r2, 1, 1, K_OEM_PLUS, { tooltipName = "+ *" }),
        MakeKey("ENTER_TOP", "Enter", 13.5, r2, 1.5, 1, CollectKeyCodes(KEY_ENTER),
            { linkGroup = "ISO_ENTER", tooltipName = "Enter" }),

        -- Row 3: ASDFGHJKL + Ö + Ä + #' + ISO Enter Bottom Stem (15.0u)
        MakeKey("CAPS", "Caps", 0, r3, 1.75, 1, K_CAPSLOCK, { tooltipName = "Caps Lock" }),
        MakeKey("A", "A", 1.75, r3, 1, 1, CollectKeyCodes(KEY_A)),
        MakeKey("S", "S", 2.75, r3, 1, 1, CollectKeyCodes(KEY_S)),
        MakeKey("D", "D", 3.75, r3, 1, 1, CollectKeyCodes(KEY_D)),
        MakeKey("F", "F", 4.75, r3, 1, 1, CollectKeyCodes(KEY_F)),
        MakeKey("G", "G", 5.75, r3, 1, 1, CollectKeyCodes(KEY_G)),
        MakeKey("H", "H", 6.75, r3, 1, 1, CollectKeyCodes(KEY_H)),
        MakeKey("J", "J", 7.75, r3, 1, 1, CollectKeyCodes(KEY_J)),
        MakeKey("K", "K", 8.75, r3, 1, 1, CollectKeyCodes(KEY_K)),
        MakeKey("L", "L", 9.75, r3, 1, 1, CollectKeyCodes(KEY_L)),
        MakeKey("OEM3", "Ö",   10.75, r3, 1, 1, K_OEM_3, { tooltipName = "Ö" }),
        MakeKey("OEM7", "Ä",   11.75, r3, 1, 1, K_OEM_7, { tooltipName = "Ä" }),
        MakeKey("OEM2", "# '", 12.75, r3, 1, 1, K_OEM_2, { tooltipName = "# '" }),
        MakeKey("ENTER_BOT", "", 13.75, r3, 1.25, 1, CollectKeyCodes(KEY_ENTER),
            { linkGroup = "ISO_ENTER", extendTopGap = true, hideLabel = true, tooltipName = "Enter" }),

        -- Row 4: Short LShift + <> + YXCVBNM + , ; . : - _ (15.0u)
        MakeKey("LSHIFT", "Shift", 0,    r4, 1.25, 1, K_LSHIFT, { tooltipName = "Left Shift" }),
        MakeKey("OEM102", "< >",   1.25, r4, 1,    1, K_OEM_102, { tooltipName = "< >" }),
        MakeKey("Y", "Y", 2.25, r4, 1, 1, CollectKeyCodes(KEY_Y)),
        MakeKey("X", "X", 3.25, r4, 1, 1, CollectKeyCodes(KEY_X)),
        MakeKey("C", "C", 4.25, r4, 1, 1, CollectKeyCodes(KEY_C)),
        MakeKey("V", "V", 5.25, r4, 1, 1, CollectKeyCodes(KEY_V)),
        MakeKey("B", "B", 6.25, r4, 1, 1, CollectKeyCodes(KEY_B)),
        MakeKey("N", "N", 7.25, r4, 1, 1, CollectKeyCodes(KEY_N)),
        MakeKey("M", "M", 8.25, r4, 1, 1, CollectKeyCodes(KEY_M)),
        MakeKey("COMMA",  ", ;",   9.25,  r4, 1,    1, K_OEM_COMMA,  { tooltipName = ", ;" }),
        MakeKey("PERIOD", ". :",   10.25, r4, 1,    1, K_OEM_PERIOD, { tooltipName = ". :" }),
        MakeKey("MINUS",  "- _",   11.25, r4, 1,    1, K_OEM_MINUS,  { tooltipName = "- _" }),
        MakeKey("RSHIFT", "Shift", 12.25, r4, 2.75, 1, K_RSHIFT, { tooltipName = "Right Shift" }),
    }

    AppendKeys(keys, BuildBottomRow(r5, "AltGr"))
    return keys
end

-- Assemble a full-size layout (F-row + alpha block + nav cluster + numpad)
-- Uses 1.50u F-row offset (exact 0.25u multiple) for uniform vertical pixel snapping.
local function BuildFullSizeLayout(name, alphaBuilder)
    local keys = {}
    AppendKeys(keys, BuildFunctionRow(true))
    AppendKeys(keys, alphaBuilder(1.50))
    AppendKeys(keys, BuildNavCluster(1.50))
    AppendKeys(keys, BuildNumpadCluster(1.50))
    return {
        name = name,
        widthUnits = 23.0,
        heightUnits = 6.50,
        keys = keys,
    }
end

-- Assemble the 6 supported keyboard layout definitions
Layouts.DEFINITIONS = {
    ANSI_FULL = BuildFullSizeLayout("ANSI Full-Size (104-key QWERTY)", function(y)
        return BuildAnsiAlphaBlock(y, false)
    end),

    ANSI_TKL = (function()
        local keys = {}
        AppendKeys(keys, BuildFunctionRow(true))
        AppendKeys(keys, BuildAnsiAlphaBlock(1.50, false))
        AppendKeys(keys, BuildNavCluster(1.50))
        return {
            name = "ANSI TKL (Tenkeyless / 87-key)",
            widthUnits = 18.5,
            heightUnits = 6.50,
            keys = keys,
        }
    end)(),

    ANSI_60 = (function()
        local keys = BuildAnsiAlphaBlock(0, true)
        return {
            name = "ANSI 60% Compact",
            widthUnits = 15.0,
            heightUnits = 5.0,
            keys = keys,
        }
    end)(),

    ISO_UK = BuildFullSizeLayout("ISO UK/EU QWERTY", BuildIsoUkAlphaBlock),
    ISO_FR = BuildFullSizeLayout("ISO FR AZERTY", BuildIsoFrAlphaBlock),
    ISO_DE = BuildFullSizeLayout("ISO DE QWERTZ", BuildIsoDeAlphaBlock),
}

-- Mouse diagram button coordinates (exact pixels inside MouseArea: 168 x 246)
Layouts.MOUSE = {
    width = Layouts.MOUSE_PANEL_WIDTH,
    height = Layouts.MOUSE_PANEL_HEIGHT,
    buttons = {
        {
            id = "MOUSE_LEFT",
            label = "M1\nLMB",
            tooltipName = "Mouse 1 (Left Click)",
            px = 36, py = 12, pw = 44, ph = 108,
            keyCodes = CollectKeyCodes(KEY_MOUSE_LEFT),
        },
        {
            id = "MOUSE_WHEEL_UP",
            label = "Whl+",
            tooltipName = "Mouse Wheel Up",
            px = 84, py = 12, pw = 32, ph = 32,
            keyCodes = CollectKeyCodes(KEY_MOUSE_WHEEL_UP),
        },
        {
            id = "MOUSE_MIDDLE",
            label = "M3",
            tooltipName = "Mouse 3 (Middle Click)",
            px = 84, py = 48, pw = 32, ph = 36,
            keyCodes = CollectKeyCodes(KEY_MOUSE_MIDDLE),
        },
        {
            id = "MOUSE_WHEEL_DOWN",
            label = "Whl-",
            tooltipName = "Mouse Wheel Down",
            px = 84, py = 88, pw = 32, ph = 32,
            keyCodes = CollectKeyCodes(KEY_MOUSE_WHEEL_DOWN),
        },
        {
            id = "MOUSE_RIGHT",
            label = "M2\nRMB",
            tooltipName = "Mouse 2 (Right Click)",
            px = 120, py = 12, pw = 44, ph = 108,
            keyCodes = CollectKeyCodes(KEY_MOUSE_RIGHT),
        },
        {
            id = "MOUSE_5",
            label = "M5",
            tooltipName = "Mouse 5 (Thumb Forward)",
            px = 4, py = 104, pw = 28, ph = 44,
            keyCodes = CollectKeyCodes(KEY_MOUSE_5),
        },
        {
            id = "MOUSE_4",
            label = "M4",
            tooltipName = "Mouse 4 (Thumb Back)",
            px = 4, py = 152, pw = 28, ph = 44,
            keyCodes = CollectKeyCodes(KEY_MOUSE_4),
        },
    },
}

-- Compute pixel-snapped logical dimensions for a given keyboard layout ID
function Layouts.GetKeyboardPixelDimensions(layoutId)
    local def = Layouts.DEFINITIONS[layoutId] or Layouts.DEFINITIONS.ANSI_FULL
    local uiScale, pitchPx, gapPx = Layouts.GetScaledMetrics()
    local widthPx  = math.floor(def.widthUnits * pitchPx + 0.5) - gapPx
    local heightPx = math.floor(def.heightUnits * pitchPx + 0.5) - gapPx
    return widthPx / uiScale, heightPx / uiScale
end
