-- Stealth mode: one switch for classes, streams and screen sharing. It hides accounts, their characters, gold
-- and the addons that asked for it.

local L = LibFury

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

function L:ToggleStealth()
    L:SetStealth(not L:IsStealth())
end

-- Once, at add-on loaded.
function L.inner.StealthReady()
    characterSources[#characterSources + 1] = SavedCharacters
    L.Chars.Refresh()
    characterSources[#characterSources + 1] = RosterCharacters
    ParseHidden(L.sv.hidden)
    SaveOwnCharacters()
    ShowBadge()
end
