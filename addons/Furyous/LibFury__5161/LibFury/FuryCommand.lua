-- /fury without the Command Center, and one welcome line for several new addons.

local L = LibFury
local Inner = L.inner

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
Inner.FurySay, Inner.FurySlash = FurySay, FurySlash

-- The welcome (T.Welcome): a small pop-up at the top right, once for every new addon, with a button that opens
-- the addon. Several in one login: one pop-up with a line each. The text an addon hands over (its old chat line)
-- is not shown: its Start here guide says all of it.
local WELCOME, WELCOME_W, WELCOME_PAD, ROW_H = "LibFuryWelcome", 340, 14, 32
local WELCOME_STAYS = 30000      -- ms until it closes by itself
local WELCOME_RETRY = 2000       -- ms until it looks again, while you fight or have a menu open
local welcomes, welcomeTurn = {}, 0
local pop, popTurn = nil, 0

local function CloseWelcome()
    popTurn = popTurn + 1
    if pop then pop.win:SetHidden(true) end
end

local function OpenAddon(name)
    CloseWelcome()
    for _, entry in ipairs(L.all) do
        if entry.name == name then entry.open() return end
    end
end

local function WelcomeRow(T, index)
    local row = pop.rows[index]
    if row then return row end
    local name = WELCOME .. "Row" .. index
    row = { label = WINDOW_MANAGER:CreateControl(name .. "Name", pop.win, CT_LABEL) }
    row.label:SetFont(T.FONT_BODY)
    row.label:SetWidth(WELCOME_W - 2 * WELCOME_PAD - 130)
    row.label:SetMaxLineCount(1)
    row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    T.Paint(row.label, T.TEXT)
    row.button = T.Button(name .. "Open", pop.win, "", function() OpenAddon(row.name) end,
        function() return string.format(GetString(SI_LIBFURY_WELCOME_OPEN_TIP), row.name) end)
    row.button:SetDimensions(120, 26)
    pop.rows[index] = row
    return row
end

local function ShowWelcome(shown)
    local T = shown[1].T
    if not pop then
        local win = T.PopupWindow(WELCOME, WELCOME_W, 0)
        win:ClearAnchors()
        win:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -24, 120)
        local close = T.Button(WELCOME .. "Close", win, "X", CloseWelcome, GetString(SI_LIBFURY_WELCOME_CLOSE_TIP))
        close:SetDimensions(28, 24)
        close:SetAnchor(TOPRIGHT, win, TOPRIGHT, -8, 8)
        local title = WINDOW_MANAGER:CreateControl(WELCOME .. "Title", win, CT_LABEL)
        title:SetFont(T.FONT_SECTION)
        title:SetWidth(WELCOME_W - 2 * WELCOME_PAD - 34)
        title:SetMaxLineCount(1)
        title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        T.Paint(title, T.VIOLET)
        title:SetAnchor(TOPLEFT, win, TOPLEFT, WELCOME_PAD, 10)
        local text = WINDOW_MANAGER:CreateControl(WELCOME .. "Text", win, CT_LABEL)
        text:SetFont(T.FONT_BODY)
        text:SetWidth(WELCOME_W - 2 * WELCOME_PAD)
        T.Paint(text, T.SUB)
        text:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 6)
        pop = { win = win, title = title, text = text, rows = {} }
    end
    local one = #shown == 1
    pop.title:SetText(one and shown[1].name or GetString(SI_LIBFURY_WELCOME_TITLE))
    pop.text:SetText(one and GetString(SI_LIBFURY_WELCOME_ONE) or string.format(GetString(SI_LIBFURY_WELCOME_NEW_HERE), #shown))
    for index = 1, zo_max(#shown, #pop.rows) do
        local row, w = WelcomeRow(T, index), shown[index]
        row.label:SetHidden(w == nil or one)
        row.button:SetHidden(w == nil)
        if w then
            row.name = w.name
            row.label:SetText(w.name)
            row.button:SetText(GetString(one and SI_LIBFURY_WELCOME_OPEN_IT or SI_LIBFURY_W_OPEN))
            T.SkinButton(row.button, one and "main" or nil)
            local y = 10 + (index - 1) * ROW_H
            row.label:ClearAnchors()
            row.label:SetAnchor(TOPLEFT, pop.text, BOTTOMLEFT, 0, y + 3)
            row.button:ClearAnchors()
            row.button:SetAnchor(TOPRIGHT, pop.text, BOTTOMRIGHT, 0, y)
        end
    end
    pop.win:SetHeight(10 + pop.title:GetTextHeight() + 6 + pop.text:GetTextHeight() + 10 + #shown * ROW_H + 8)
    T.FadeIn(pop.win)
    pop.win:SetHidden(false)
    popTurn = popTurn + 1
    local turn = popTurn
    zo_callLater(function()
        if turn == popTurn then CloseWelcome() end
    end, WELCOME_STAYS)
end

-- Never over a fight or a menu: it waits for the plain game view.
local function WelcomeWhenFree(shown)
    if IsUnitInCombat("player") or not SCENE_MANAGER:IsShowingBaseScene() then
        zo_callLater(function() WelcomeWhenFree(shown) end, WELCOME_RETRY)
        return
    end
    ShowWelcome(shown)
end

function L:QueueWelcome(T, name, text)
    welcomes[#welcomes + 1] = { T = T, name = name, text = text }
    welcomeTurn = welcomeTurn + 1
    local turn = welcomeTurn
    zo_callLater(function()
        if turn ~= welcomeTurn then return end   -- another one came in: its timer shows them all
        local list = welcomes
        welcomes = {}
        local stealth = L:IsStealth()
        local shown = {}
        for _, w in ipairs(list) do
            if not (stealth and L:IsPrivate(w.name)) then shown[#shown + 1] = w end
        end
        if #shown == 0 then return end
        table.sort(shown, function(a, b) return a.name < b.name end)
        WelcomeWhenFree(shown)
    end, 2500)
end
