--[[---------------------------------------------------------------------------
    AntiDK2 - DK Radar (one panel, one list)

      ┌──────────────────────────────────┐
      │ DRAGONKNIGHTS               3  ● │  header (dot = LibFights live)
      ├──────────────────────────────────┤
      │ Scalebreaker Vex           48.2k │  name · damage to you
      │ Whip ▬▬▬  Lash ▬▬▬▬▬  Wings 2    │  stacks (red when loaded)
      │━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━  │  1px share of DK damage
      │ Ash-in-the-Wind            21.9k │
      │ ...                              │
      ├──────────────────────────────────┤
      │ DR 38%  ·  1:24  ·  2.3k DTPS    │  LibFights models
      └──────────────────────────────────┘
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local Kit = ADK.UI.Kit
local M   = {}
ADK.UI.Radar = M

local C        = ADK.COLORS
local T        = ADK.Trackers
local PAD      = Kit.PAD
local WIDTH    = 260
local HEADER_H = 30
local ROW_H    = 46
local FOOT_H   = 28
local ROWS_MAX = 8
local UPDATE   = ADK.name .. "_Radar"

local win, panel, titleLbl, countLbl, dot, footRule, footText
local rows = {}
local visible, polling = false, false

-- ── Build ────────────────────────────────────────────────────────────────────
local function Caption(parent, text)
    local l = Kit.Label(parent, 10, "bold", C.FAINT)
    l:SetText(text)
    return l
end

local function BuildRow(i)
    local row = WINDOW_MANAGER:CreateControl("AntiDK2RadarRow" .. i, panel, CT_CONTROL)
    row:SetDimensions(WIDTH, ROW_H)
    row:SetHidden(true)

    local name = Kit.Label(row, 14, "medium", C.TEXT)
    name:SetAnchor(TOPLEFT, row, TOPLEFT, PAD, 7)
    name:SetWidth(WIDTH - 2 * PAD - 64)
    name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    local dmg = Kit.Label(row, 16, "display", C.TEXT, TEXT_ALIGN_RIGHT)
    dmg:SetAnchor(TOPRIGHT, row, TOPRIGHT, -PAD, 5)

    local whipCap = Caption(row, "WHIP")
    local whip = Kit.Segments(row, T.WHIP_MAX, 10, 3, 2)
    whip:SetAnchor(LEFT, whipCap, RIGHT, 6, 0)

    local lashCap = Caption(row, "LASH")
    local lash = Kit.Segments(row, T.LASH_MAX, 10, 3, 2)
    lash:SetAnchor(LEFT, lashCap, RIGHT, 6, 0)

    local wings = Kit.Label(row, 10, "bold", C.MUTED)

    local share = Kit.Bar(row, WIDTH - 2 * PAD, 1, ADK.Theme().a1)
    share:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, PAD, 0)
    share.track:SetColor(ADK.RGB(C.RULE), 1)

    rows[i] = { ctrl = row, name = name, dmg = dmg, whip = whip, whipCap = whipCap,
                lash = lash, lashCap = lashCap, wings = wings, share = share, shownName = nil }
end

-- ── Refresh ──────────────────────────────────────────────────────────────────
local function Footer()
    local parts = {}
    local dr = ADK.Feed.IncomingDR()
    if dr then parts[#parts + 1] = string.format("DR %d%%", dr + 0.5) end
    local sec, dtps = ADK.Feed.FightClock()
    if sec then parts[#parts + 1] = ADK.Clock(sec * 1000) end
    if dtps and dtps > 0 then parts[#parts + 1] = ADK.Short(dtps) .. " DTPS" end
    if #parts == 0 then parts[1] = "Out of combat" end
    footText:SetText(table.concat(parts, ADK.Colorize(C.FAINT, "  ·  ")))
end

local function Stack(segs, cap, n, max, color)
    local full = n >= max
    segs:Set(n, full and C.DANGER or color)
    cap:SetColor(ADK.RGB(full and C.DANGER or C.FAINT), 1)
end

-- Only meters with something in them are shown, packed to the left.
local function LayoutMeters(row, whip, lash)
    local key = (whip and 1 or 0) + (lash and 2 or 0)
    if row.meters == key then return end
    row.meters = key
    row.whip:SetHidden(not whip); row.whipCap:SetHidden(not whip)
    row.lash:SetHidden(not lash); row.lashCap:SetHidden(not lash)
    local prev
    local function Place(first, last)
        first:ClearAnchors()
        if prev then first:SetAnchor(LEFT, prev, RIGHT, 14, 0)
        else first:SetAnchor(BOTTOMLEFT, row.ctrl, BOTTOMLEFT, PAD, -9) end
        prev = last
    end
    if whip then Place(row.whipCap, row.whip) end
    if lash then Place(row.lashCap, row.lash) end
    Place(row.wings, row.wings)
end

local function UpdateRow(row, e, maxDamage, now)
    if row.shownName ~= e.name then
        row.shownName = e.name
        Kit.FadeIn(row.ctrl, 140)
    end
    row.ctrl:SetHidden(false)
    row.name:SetText(e.name)
    row.dmg:SetText(ADK.Short(e.damage))
    row.share:SetValue(maxDamage > 0 and e.damage / maxDamage or 0)

    local th = ADK.Theme()
    Stack(row.whip, row.whipCap, e.whip, T.WHIP_MAX, th.a1)
    Stack(row.lash, row.lashCap, e.lash, T.LASH_MAX, th.a1)

    LayoutMeters(row, e.whip > 0, e.lash > 0)

    local wings = T.WingsShown(e)
    local staggered = e.wingsAt > 0 and now - e.wingsAt < T.WING_STAGGER_MS
    row.wings:SetText(wings > 0 and ("WINGS " .. wings) or "")
    row.wings:SetColor(ADK.RGB(staggered and C.WARN or C.MUTED), 1)
end

local function HideRow(row)
    if row.shownName then
        row.shownName = nil
        Kit.FadeOut(row.ctrl, 160)
    end
end

local function SetVisible(show)
    if show == visible then return end
    visible = show
    if show then Kit.FadeIn(panel, 160) else Kit.FadeOut(panel, 220) end
end

local function Refresh()
    local now  = ADK.Now()
    local list = T.GetActiveEnemies()
    local maxRows = zo_clamp(ADK.Get("radarMaxRows"), 1, ROWS_MAX)
    local maxDamage = list[1] and list[1].damage or 0

    local y = HEADER_H + 1
    for i = 1, ROWS_MAX do
        local row, e = rows[i], (i <= maxRows) and list[i] or nil
        if e then
            row.ctrl:ClearAnchors()
            row.ctrl:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, y)
            y = y + ROW_H
            UpdateRow(row, e, maxDamage, now)
        else
            HideRow(row)
        end
    end
    footRule:ClearAnchors()
    footRule:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, y)
    footRule:SetWidth(WIDTH)
    footText:ClearAnchors()
    footText:SetAnchor(LEFT, panel, TOPLEFT, PAD, y + FOOT_H / 2)

    local h = y + FOOT_H
    panel:SetHeight(h)
    win:SetDimensions(WIDTH, h)

    local n = #list
    countLbl:SetText(n > 0 and tostring(n) or "")
    dot:SetColor(ADK.RGB(ADK.Feed.IsLive() and C.GOOD or C.FAINT), 1)
    Footer()

    local show = Kit.IsEnabled("main")
        and (n > 0 or ADK.Get("radarAlwaysShow") or ADK.Get("unlocked") or now < T.testUntil)
    SetVisible(show)
    if not show and polling then
        polling = false
        EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    end
end

function M.MarkDirty()
    if panel and not polling and Kit.IsEnabled("main") then
        polling = true
        EVENT_MANAGER:RegisterForUpdate(UPDATE, 200, ADK.Guard("Radar", Refresh))
    end
end

function M.Refresh()
    if panel then Refresh(); M.MarkDirty() end
end

function M.ApplyText()
    if titleLbl then titleLbl:SetText(ADK.Text("textRadarTitle")) end
end

function M.Test()
    T.InjectTestData()
    M.Refresh()
end

function M.Init()
    win   = Kit.Window("main", WIDTH, HEADER_H + FOOT_H)
    panel = Kit.Surface(win, WIDTH, HEADER_H + FOOT_H)
    panel:SetAnchor(TOPLEFT, win, TOPLEFT, 0, 0)
    panel:SetHidden(true)

    titleLbl = Kit.Label(panel, 11, "bold", C.MUTED)
    titleLbl:SetAnchor(LEFT, panel, TOPLEFT, PAD, HEADER_H / 2)
    titleLbl:SetText(ADK.Text("textRadarTitle"))

    dot = Kit.Dot(panel, 5, C.FAINT)
    dot:SetAnchor(RIGHT, panel, TOPRIGHT, -PAD, HEADER_H / 2)

    countLbl = Kit.Label(panel, 12, "bold", C.TEXT, TEXT_ALIGN_RIGHT)
    countLbl:SetAnchor(RIGHT, dot, LEFT, -8, 0)

    local rule = Kit.Rule(panel)
    rule:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, HEADER_H)
    rule:SetWidth(WIDTH)

    for i = 1, ROWS_MAX do BuildRow(i) end

    footRule = Kit.Rule(panel)
    footText = Kit.Label(panel, 11, "medium", C.MUTED)

    M.Refresh()
end
