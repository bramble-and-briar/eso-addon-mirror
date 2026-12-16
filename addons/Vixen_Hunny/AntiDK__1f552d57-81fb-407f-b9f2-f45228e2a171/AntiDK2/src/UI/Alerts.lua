--[[---------------------------------------------------------------------------
    AntiDK2 - Alerts (Shattering Rocks / Fossilize / Shifting Standard)

      ┌──────────────────────────────────────────┐
      │ [ic]  Fossilize                    AVOID │
      │       Scalebreaker Vex                   │
      ├━━━━━━━━━━━━━━━━━━━━━━━──────────────────┤  2px time remaining
      └──────────────────────────────────────────┘

    AVOID (red) turns into ROLL NOW (yellow) for stuns you can roll out of.
    Repeat events from one cast stay on one card.
-----------------------------------------------------------------------------]]

local ADK = AntiDK2
local Kit = ADK.UI.Kit
local M   = {}
ADK.UI.Alerts = M

local C        = ADK.COLORS
local PAD      = Kit.PAD
local WIDTH    = 340
local GAP      = 6
local MAX      = 4
local MERGE_MS = 3000

local win
local slots, active = {}, {}

local function Num(key) return tonumber(ADK.Get(key)) or ADK.defaults[key] end
local function ActionSize() return ADK.PresetSize("avoid", ADK.Get("avoidFontPreset")) end
local function Height() return math.max(50, ActionSize() + 28) end

local function Layout(slot)
    local h = Height()
    slot.card:SetDimensions(WIDTH, h)
    slot.icon:SetDimensions(h - 2 * PAD - 2, h - 2 * PAD - 2)
    slot.action:SetFont(ADK.Font(ActionSize(), "display"))
end

local function Reflow()
    local h = Height()
    for i, s in ipairs(active) do
        s.card:ClearAnchors()
        s.card:SetAnchor(TOP, win, TOP, 0, (i - 1) * (h + GAP))
    end
    win:SetDimensions(WIDTH, MAX * (h + GAP))
end

local function Release(slot)
    slot.busy = false
    for i, s in ipairs(active) do
        if s == slot then table.remove(active, i) break end
    end
    Reflow()
end

local function Build(i)
    local card = Kit.Surface(win, WIDTH, Height())
    card:SetHidden(true)

    local icon = Kit.Icon(card, 28)
    icon:SetAnchor(LEFT, card, LEFT, PAD, -1)

    local action = Kit.Label(card, ActionSize(), "display", C.DANGER, TEXT_ALIGN_RIGHT)
    action:SetAnchor(RIGHT, card, RIGHT, -PAD - 2, -1)

    local title = Kit.Label(card, 15, "medium", C.TEXT)
    title:SetAnchor(BOTTOMLEFT, icon, RIGHT, 10, 1)
    title:SetWidth(WIDTH - 190)
    title:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    local sub = Kit.Label(card, 12, "medium", C.MUTED)
    sub:SetAnchor(TOPLEFT, icon, RIGHT, 10, 1)
    sub:SetWidth(WIDTH - 190)
    sub:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    local bar = Kit.Bar(card, WIDTH - 2, 2, C.DANGER)
    bar:SetAnchor(BOTTOMLEFT, card, BOTTOMLEFT, 1, -1)
    bar:ShowTrack(false)

    slots[i] = { card = card, icon = icon, action = action, title = title, sub = sub, bar = bar, busy = false }
end

local function SetPhase(slot, roll)
    slot.rolled = roll
    local color = roll and C.ROLL or C.DANGER
    slot.action:SetText(ADK.Text(roll and "textRoll" or "textAvoid"))
    slot.action:SetColor(ADK.RGB(color, 1))
    slot.bar:SetFill(color, 0.9)
    if roll then ADK.PlaySound("roll") end
end

local function Tick(now)
    if #active == 0 then return false end
    local rollDelay = Num("rollDelayMs")
    for i = #active, 1, -1 do
        local s = active[i]
        local elapsed = now - s.start
        if s.roll and not s.rolled and elapsed >= rollDelay then SetPhase(s, true) end
        s.bar:SetValue(1 - elapsed / s.duration)
        if elapsed >= s.duration and not s.fading then
            s.fading = true
            Kit.FadeOut(s.card, 180, function() s.fading = false; Release(s) end)
        end
    end
end

local function Acquire()
    for _, s in ipairs(slots) do
        if not s.busy then return s end
    end
    local oldest = active[1]          -- all busy: recycle the oldest
    Kit.StopFade(oldest.card)
    oldest.card:SetHidden(true)
    oldest.fading = false
    Release(oldest)
    return oldest
end

--- opts: { abilityId, source, roll, title? }
function M.Show(opts)
    if not win or not Kit.IsEnabled("avoid") then return end
    local key, now = tostring(opts.family or opts.abilityId) .. ":" .. tostring(opts.source), ADK.Now()
    for _, s in ipairs(active) do
        if s.key == key and now - s.start < MERGE_MS and not s.fading then return end
    end

    local slot = Acquire()
    local info = ADK.Data.Ability(opts.abilityId)
    slot.busy, slot.key, slot.start, slot.fading, slot.roll = true, key, now, false, opts.roll
    slot.duration = math.max(Num("avoidFadeDelay") * 1000, opts.roll and (Num("rollDelayMs") + 900) or 0)

    Layout(slot)
    slot.icon:SetIcon(info and info.icon)
    slot.title:SetText(opts.title or (info and info.name) or "Incoming")
    slot.sub:SetText(opts.source or "Incoming stun")
    SetPhase(slot, false)
    slot.bar:SetValue(1)

    active[#active + 1] = slot
    Reflow()
    Kit.Hold("avoid", slot.duration + 400)
    Kit.FadeIn(slot.card, 100)
    ADK.PlaySound("avoid")
    Kit.Ticker("alerts", Tick)
end

function M.Clear()
    for i = #active, 1, -1 do
        local s = active[i]
        Kit.StopFade(s.card)
        s.card:SetHidden(true)
        s.fading = false
        Release(s)
    end
end

function M.ApplyText()
    for _, s in ipairs(active) do SetPhase(s, s.rolled) end
end

function M.ApplyFont()
    for _, s in ipairs(slots) do Layout(s) end
    if win then Reflow() end
end

function M.Test()
    local IDS = ADK.IDS
    M.Show({ abilityId = IDS.SHIFTING_STANDARD, source = "Ash-in-the-Wind",  roll = false })
    M.Show({ abilityId = IDS.FOSSILIZE,         source = "Scalebreaker Vex", roll = true })
    M.Show({ abilityId = IDS.SHATTERING_ROCKS,  source = "Dovah Doe",        roll = true })
end

function M.Init()
    win = Kit.Window("avoid", WIDTH, MAX * (Height() + GAP))
    for i = 1, MAX do Build(i) end
end
