--[[---------------------------------------------------------------------------
    AntiDK2 - Corrosive Armor

      ┌────────────────────────────────────┐
      │ [ic] CORROSIVE ARMOR      IN RANGE │  labels
      │ 0:07                          3/s  │  time in cloud · tick rate
      │ 8.4k taken · 14 ticks · next 1.2k  │  meta
      ├━━━━━━━━━━━━━━━━━━──────────────────┤  2px until it clears
      └────────────────────────────────────┘

    "next" is LibFights' estimate of the next tick against your current
    resistances (Models.PredictIncomingHit).
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local Kit = ADK.UI.Kit
local M   = {}
ADK.UI.Corrosive = M

local C     = ADK.COLORS
local IDS   = ADK.IDS
local PAD   = Kit.PAD
local WIDTH = 300

local win, card, icon, title, status, timer, rate, rateUnit, meta, bar
local critUntil, shown = 0, false

local function Size() return ADK.PresetSize("corrosive", ADK.Get("corrosiveFontPreset")) end
local function Height() return Size() + 66 end

local function Layout()
    card:SetDimensions(WIDTH, Height())
    win:SetDimensions(WIDTH, Height())
    timer:SetFont(ADK.Font(Size(), "display"))
    rate:SetFont(ADK.Font(Size(), "display"))
end

local function SetStatus(crit)
    status:SetText(ADK.Text(crit and "textCorrosiveCrit" or "textCorrosiveHit"))
    status:SetColor(ADK.RGB(crit and C.DANGER or C.WARN, 1))
end

local function Meta(state)
    local dot = ADK.Colorize(C.FAINT, "  ·  ")
    local parts = { ADK.Short(state.damage) .. " taken", state.ticks .. " ticks" }
    local avg = ADK.Feed.PredictIncoming(IDS.CORROSIVE_ARMOR, DAMAGE_TYPE_POISON)
    if avg and avg > 0 then parts[#parts + 1] = "next " .. ADK.Short(avg) end
    if state.source then parts[#parts + 1] = state.source end
    meta:SetText(table.concat(parts, dot))
end

local function Tick(now)
    if not shown then return false end
    local st   = ADK.Trackers.corrosive
    local fade = (tonumber(ADK.Get("corrosiveFadeDelay")) or 2.5) * 1000
    local since = now - st.lastTick
    timer:SetText(ADK.Clock(now - st.start))
    rate:SetText(tostring(ADK.Trackers.CorrosiveRate()))
    bar:SetValue(1 - since / fade)
    if critUntil > 0 and now > critUntil then critUntil = 0; SetStatus(false) end
    if since >= fade then M.Hide(); return false end
end

function M.OnTick(state)
    if not card then return end
    if not shown then
        shown = true
        Layout()
        Kit.FadeIn(card, 120)
    end
    if state.crit then critUntil = ADK.Now() + 650; SetStatus(true)
    elseif critUntil == 0 then SetStatus(false) end
    Meta(state)
    Kit.Hold("corrosive", ((tonumber(ADK.Get("corrosiveFadeDelay")) or 2.5) + 0.5) * 1000)
    Kit.Ticker("corrosive", Tick)
end

function M.Hide(instant)
    if not card or not shown then return end
    shown = false
    ADK.Trackers.EndCorrosive()
    Kit.StopTicker("corrosive")
    if instant then Kit.StopFade(card); card:SetHidden(true) else Kit.FadeOut(card, 220) end
end

function M.ApplyFont() if card then Layout() end end

function M.ApplyText()
    if not card then return end
    title:SetText(ADK.Text("textCorrosiveTitle"))
    SetStatus(critUntil > 0)
end

function M.Test()
    local st, now = ADK.Trackers.corrosive, ADK.Now()
    st.active, st.start, st.lastTick = true, now - 7000, now
    st.ticks, st.damage, st.crit, st.source = 14, 8420, false, "Scalebreaker Vex"
    st.window = { now - 600, now - 300, now }
    M.OnTick(st)
end

function M.Init()
    win  = Kit.Window("corrosive", WIDTH, Height())
    card = Kit.Surface(win, WIDTH, Height())
    card:SetAnchor(CENTER, win, CENTER, 0, 0)
    card:SetHidden(true)

    icon = Kit.Icon(card, 16)
    icon:SetAnchor(TOPLEFT, card, TOPLEFT, PAD, PAD)
    icon:SetIcon(ADK.Data.Icon(IDS.CORROSIVE_ARMOR))

    title = Kit.Label(card, 11, "bold", C.MUTED)
    title:SetAnchor(LEFT, icon, RIGHT, 8, 0)
    title:SetText(ADK.Text("textCorrosiveTitle"))

    status = Kit.Label(card, 11, "bold", C.WARN, TEXT_ALIGN_RIGHT)
    status:SetAnchor(RIGHT, card, TOPRIGHT, -PAD, PAD + 8)
    SetStatus(false)

    timer = Kit.Label(card, Size(), "display", C.TEXT)
    timer:SetAnchor(TOPLEFT, icon, BOTTOMLEFT, -1, 2)
    timer:SetText("0:00")

    -- same top line as the timer, right-aligned against the padding
    rate = Kit.Label(card, Size(), "display", C.CORROSIVE, TEXT_ALIGN_RIGHT)
    rate:SetAnchor(TOPRIGHT, card, TOPRIGHT, -PAD - 16, PAD + 16 + 2)
    rate:SetText("0")

    rateUnit = Kit.Label(card, 12, "medium", C.MUTED)
    rateUnit:SetAnchor(BOTTOMLEFT, rate, BOTTOMRIGHT, 2, -5)
    rateUnit:SetText("/s")

    meta = Kit.Label(card, 12, "medium", C.MUTED)
    meta:SetAnchor(BOTTOMLEFT, card, BOTTOMLEFT, PAD, -PAD + 2)
    meta:SetWidth(WIDTH - 2 * PAD)
    meta:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    bar = Kit.Bar(card, WIDTH - 2, 2, C.CORROSIVE)
    bar:SetAnchor(BOTTOMLEFT, card, BOTTOMLEFT, 1, -1)
    bar:ShowTrack(false)
end
