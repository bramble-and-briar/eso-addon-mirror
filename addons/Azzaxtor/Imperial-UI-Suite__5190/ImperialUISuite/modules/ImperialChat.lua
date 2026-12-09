-- ImperialChat (deo Imperial UI Suite)
if ImperialUI.Use("ImperialChat") then
-- Imperial Chat
-- Chat prozor u imperijalnom stilu: zlatni okvir sa crvenom trakom i ugaonim plocama,
-- tamnocrvena providna pozadina, zlatna linija ispod tabova i zlatni okvir oko polja za kucanje.
-- Sve se crta ISPOD teksta chata, tako da nista ne zaklanja poruke.

ImperialChat = ImperialChat or {}
local IC = ImperialChat
IC.name = "ImperialChat"

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER
local TEX = "ImperialUISuite/textures/chat/"

local GOLD    = { 0.79, 0.65, 0.35 }
local GOLD_LT = { 0.93, 0.82, 0.54 }
local BG      = { 0.10, 0.055, 0.05 }

local defaults = {
    enabled  = true,
    bgAlpha  = 0.85,   -- providnost pozadine
    thick    = 12,     -- debljina zlatnog okvira
    fade     = true,   -- okvir bledi zajedno sa chatom kad se ne koristi
    tabLine  = true,   -- zlatna linija ispod tabova
    tabLineY = 64,     -- visina linije ispod tabova i ikonica (od vrha prozora)
    entry    = true,   -- zlatni okvir oko polja za kucanje
}

------------------------------------------------------------
-- Pomocne funkcije
------------------------------------------------------------
local function Print(msg)
    d("|cC9A55A[Imperial Chat]|r " .. msg)
end

local function Tex(parent, path, level, wrap)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    if path then t:SetTexture(path) end
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level)
    t:SetMouseEnabled(false)
    if wrap and t.SetAddressMode and TEX_MODE_WRAP then t:SetAddressMode(TEX_MODE_WRAP) end
    return t
end

local function Solid(parent, level, c, a)
    local t = Tex(parent, nil, level)
    t:SetColor(c[1], c[2], c[3], a or 1)
    return t
end

local function ChatWindow()
    if KEYBOARD_CHAT_SYSTEM and KEYBOARD_CHAT_SYSTEM.control then
        return KEYBOARD_CHAT_SYSTEM.control
    end
    return _G["ZO_ChatWindow"]
end

------------------------------------------------------------
-- Okvir
------------------------------------------------------------
function IC.Build()
    local win = ChatWindow()
    if not win then
        Print("Chat window not found.")
        return false
    end
    IC.win = win
    IC.defaultBg = win:GetNamedChild("Bg") or _G["ZO_ChatWindowBg"]

    local root = WM:CreateControl("ImperialChatFrame", win, CT_CONTROL)
    root:SetAnchorFill(win)
    root:SetMouseEnabled(false)
    IC.root = root

    -- pozadina
    IC.bg = Solid(root, 0, BG, 1)
    IC.bg:SetAnchorFill(root)

    -- zlatne ivice (unutar prozora, ispod teksta)
    IC.top    = Tex(root, TEX .. "edge_h.dds", 2, true)
    IC.bottom = Tex(root, TEX .. "edge_h.dds", 2, true)
    IC.left   = Tex(root, TEX .. "edge_v.dds", 2, true)
    IC.right  = Tex(root, TEX .. "edge_v.dds", 2, true)

    -- ugaone ploce
    IC.corners = {}
    for i = 1, 4 do IC.corners[i] = Tex(root, TEX .. "corner.dds", 3, false) end

    -- zlatna linija ispod tabova
    IC.tabLine = Solid(root, 3, GOLD, 0.9)
    IC.tabLineHi = Solid(root, 3, GOLD_LT, 0.6)
    IC.tabLineSh = Solid(root, 3, { 0.33, 0.06, 0.06 }, 1)

    -- okvir oko polja za kucanje
    local entry = win:GetNamedChild("TextEntry") or _G["ZO_ChatWindowTextEntry"]
    IC.entryCtrl = entry
    if entry then
        IC.entryBg = Solid(root, 1, { 0.06, 0.03, 0.03 }, 0.9)
        IC.entryBg:SetAnchor(TOPLEFT, entry, TOPLEFT, -3, -3)
        IC.entryBg:SetAnchor(BOTTOMRIGHT, entry, BOTTOMRIGHT, 3, 3)
        IC.entryEdges = {}
        for i = 1, 4 do IC.entryEdges[i] = Solid(root, 3, GOLD, 1) end
        local e = IC.entryEdges
        e[1]:SetAnchor(TOPLEFT, entry, TOPLEFT, -4, -4); e[1]:SetAnchor(TOPRIGHT, entry, TOPRIGHT, 4, -4); e[1]:SetHeight(2)
        e[2]:SetAnchor(BOTTOMLEFT, entry, BOTTOMLEFT, -4, 4); e[2]:SetAnchor(BOTTOMRIGHT, entry, BOTTOMRIGHT, 4, 4); e[2]:SetHeight(2)
        e[3]:SetAnchor(TOPLEFT, entry, TOPLEFT, -4, -4); e[3]:SetAnchor(BOTTOMLEFT, entry, BOTTOMLEFT, -4, 4); e[3]:SetWidth(2)
        e[4]:SetAnchor(TOPRIGHT, entry, TOPRIGHT, 4, -4); e[4]:SetAnchor(BOTTOMRIGHT, entry, BOTTOMRIGHT, 4, 4); e[4]:SetWidth(2)
    end

    win:SetHandler("OnRectChanged", function() IC.UpdateTiling() end, IC.name)
    IC.Apply()
    return true
end

-- ponavlja sare ivica po duzini umesto da ih razvlaci
function IC.UpdateTiling()
    if not IC.root then return end
    local w, h = IC.win:GetDimensions()
    local th = IC.sv.thick
    local unit = 512 * th / 32
    IC.top:SetTextureCoords(0, w / unit, 0, 1)
    IC.bottom:SetTextureCoords(0, w / unit, 0, 1)
    IC.left:SetTextureCoords(0, 1, 0, (h - 2 * th) / unit)
    IC.right:SetTextureCoords(0, 1, 0, (h - 2 * th) / unit)
end

function IC.Apply()
    if not IC.root then return end
    local sv = IC.sv
    local th = sv.thick
    local root = IC.root

    IC.root:SetHidden(not sv.enabled)
    if IC.defaultBg then IC.defaultBg:SetHidden(sv.enabled) end
    IC.bg:SetAlpha(sv.bgAlpha)

    IC.top:ClearAnchors()
    IC.top:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    IC.top:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 0)
    IC.top:SetHeight(th)
    IC.bottom:ClearAnchors()
    IC.bottom:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, 0)
    IC.bottom:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, 0)
    IC.bottom:SetHeight(th)
    IC.left:ClearAnchors()
    IC.left:SetAnchor(TOPLEFT, root, TOPLEFT, 0, th)
    IC.left:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 0, -th)
    IC.left:SetWidth(th)
    IC.right:ClearAnchors()
    IC.right:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, th)
    IC.right:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -th)
    IC.right:SetWidth(th)

    local pts = { TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT }
    for i, c in ipairs(IC.corners) do
        c:ClearAnchors()
        c:SetAnchor(pts[i], root, pts[i], 0, 0)
        c:SetDimensions(th, th)
    end

    local y = sv.tabLineY
    for _, t in ipairs({ IC.tabLine, IC.tabLineHi, IC.tabLineSh }) do t:ClearAnchors() end
    IC.tabLine:SetAnchor(TOPLEFT, root, TOPLEFT, th, y)
    IC.tabLine:SetAnchor(TOPRIGHT, root, TOPRIGHT, -th, y)
    IC.tabLine:SetHeight(2)
    IC.tabLineHi:SetAnchor(TOPLEFT, root, TOPLEFT, th, y)
    IC.tabLineHi:SetAnchor(TOPRIGHT, root, TOPRIGHT, -th, y)
    IC.tabLineHi:SetHeight(1)
    IC.tabLineSh:SetAnchor(TOPLEFT, root, TOPLEFT, th, y + 2)
    IC.tabLineSh:SetAnchor(TOPRIGHT, root, TOPRIGHT, -th, y + 2)
    IC.tabLineSh:SetHeight(1)
    for _, t in ipairs({ IC.tabLine, IC.tabLineHi, IC.tabLineSh }) do t:SetHidden(not sv.tabLine) end

    if IC.entryEdges then
        IC.entryBg:SetHidden(not sv.entry)
        for _, e in ipairs(IC.entryEdges) do e:SetHidden(not sv.entry) end
    end

    IC.UpdateTiling()
end

------------------------------------------------------------
-- Bledjenje zajedno sa chatom
------------------------------------------------------------
-- igra polako sakriva pozadinu chata kad ga ne koristis; okvir prati to isto
function IC.UpdateFade()
    if not IC.root or not IC.sv.enabled then return end
    local a = 1
    if IC.sv.fade and IC.defaultBg then
        a = IC.defaultBg:GetAlpha() or 1
    end
    if math.abs((IC.lastAlpha or -1) - a) > 0.01 then
        IC.root:SetAlpha(a)
        IC.lastAlpha = a
    end
end

------------------------------------------------------------
-- Komande: /ichat
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /ichat on | off      - Imperial look on / off (off restores the default chat)")
    d("  /ichat bg 85         - background opacity (0-100)")
    d("  /ichat frame 12      - gold frame thickness (6-24)")
    d("  /ichat fade on | off - frame fades with the chat when idle")
    d("  /ichat tabs on | off - gold line under the tabs")
    d("  /ichat tabline 64    - height of the gold line under the tabs")
    d("  /ichat entry on | off - gold frame around the text entry")
    d("  /ichat reset         - reset all settings")
end

local function HandleSlash(args)
    local cmd, val = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IC.sv

    if cmd == "on" or cmd == "off" then
        sv.enabled = (cmd == "on")
    elseif cmd == "bg" and num then
        sv.bgAlpha = zo_clamp(num, 0, 100) / 100
    elseif cmd == "frame" and num then
        sv.thick = zo_clamp(math.floor(num), 6, 24)
    elseif cmd == "fade" and (val == "on" or val == "off") then
        sv.fade = (val == "on")
        IC.lastAlpha = nil
    elseif cmd == "tabs" and (val == "on" or val == "off") then
        sv.tabLine = (val == "on")
    elseif cmd == "tabline" and num then
        sv.tabLineY = zo_clamp(math.floor(num), 10, 80)
    elseif cmd == "entry" and (val == "on" or val == "off") then
        sv.entry = (val == "on")
    elseif cmd == "reset" then
        for k, v in pairs(defaults) do sv[k] = v end
        Print("Settings restored.")
    else
        PrintHelp()
        return
    end
    IC.Apply()
    IC.UpdateFade()
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
local function OnPlayerActivated()
    EM:UnregisterForEvent(IC.name, EVENT_PLAYER_ACTIVATED)
    IC.Build()
    EM:RegisterForUpdate(IC.name .. "_Fade", 100, IC.UpdateFade)
end

local function Initialize()
    SLASH_COMMANDS["/ichat"] = HandleSlash
    IC.sv = ZO_SavedVars:NewAccountWide("ImperialChat_SV", 1, nil, defaults)
    -- chat prozor je sigurno napravljen tek kad igrac udje u igru
    EM:RegisterForEvent(IC.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialChat") then return end
    EM:UnregisterForEvent(IC.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EM:RegisterForEvent(IC.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
