-- LibFury: the shared library of Fury's addons. This library's code was written with the assistance of
-- an AI coding assistant (Claude by Anthropic), working from my designs and instructions. License:
-- PolyForm Noncommercial 1.0.0.

LibFury = {}
local L = LibFury
L.LIB = 2026122908  -- the library's one version number: always the same as ## AddOnVersion in
                    -- LibFury.txt.

L.inner = {}         -- shared by LibFury's own files only: an addon must not use what is in here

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

-- Action bar slots as the game counts them for GetSlotBoundId and friends: skills 3 to 7, the
-- ultimate 8 (slot 1 is the light attack, 2 the heavy attack).
L.FIRST_SKILL_SLOT = ACTION_BAR_FIRST_NORMAL_SLOT_INDEX + 1
L.ULT_SLOT = ACTION_BAR_ULTIMATE_SLOT_INDEX + 1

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

-- An addon's set of helpers (its Theme table, "T") is made of parts, each in a Theme or Settings file:
-- AddPart(function(T, K) ... end). They run in load order. K = what the parts share about that addon.
local parts = {}
function L.inner.AddPart(part) parts[#parts + 1] = part end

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

    local K = { cfg = cfg, CHAT = CHAT, GLYPH = GLYPH, MENU_NAME = MENU_NAME, PRIVATE = PRIVATE,
        MenuOpen = MenuOpen, MenuSettings = MenuSettings }
    -- The start of every control name these helpers make, "FurysGuildToolset" and the like.
    K.ADDON_NAME = "Furys" .. (string.gsub(CHAT, " ", ""))
    for _, part in ipairs(parts) do part(T, K) end
    return T
end
