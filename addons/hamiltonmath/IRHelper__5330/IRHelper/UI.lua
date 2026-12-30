local IRH = IRHelper
local UI = {}
IRH.UI = UI

local ROWS = 7
local ALERTS = 3
local ALERT_TOP, ALERT_SPACE = 106, 150
local WIDTH = 600
local BIG_LINE, ALERT_LINE, COMPACT_LINE, NORMAL_LINE = 40, 46, 35, 26 -- smallest height per line of each alert size
local BIG = "$(BOLD_FONT)|30|soft-shadow-thick"
local SMALL = "$(MEDIUM_FONT)|18|soft-shadow-thin"
local NORMAL = "$(BOLD_FONT)|19|soft-shadow-thick"
local ALERT_BIG = "$(BOLD_FONT)|36|soft-shadow-thick"
local BIG_COMPACT = "$(BOLD_FONT)|26|soft-shadow-thick" -- when many big alerts share the space
-- the Llothis bash call is a size up from the other big alerts
local BASH_BIG, BASH_LINE = "$(BOLD_FONT)|42|soft-shadow-thick", 54
local BASH_COMPACT, BASH_COMPACT_LINE = "$(BOLD_FONT)|32|soft-shadow-thick", 42
local HEAD_SMALL = "$(BOLD_FONT)|22|soft-shadow-thick"
local SEVERITY = { [0] = { .4, 1, .4 }, { 1, .9, .2 }, { 1, .55, .1 }, { 1, .2, .2 } }

local function Label(parent, font, y, height)
    local l = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font)
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, 10, y)
    l:SetDimensions(WIDTH - 20, height)
    return l
end

-- Puts text in a label and returns the height the game needs to draw all of it.
-- The label is made tall first so that nothing is clipped while it is measured.
local function Measure(label, font, text)
    label:SetFont(font)
    label:SetDimensions(WIDTH - 20, 400)
    label:SetText(text)
    return math.ceil(label:GetTextHeight())
end

local ALERTS_HEIGHT = ALERT_TOP + ALERT_SPACE -- priority target and alerts
local TIMERS_HEIGHT = 122 + ROWS * 24          -- damage, minis and Coming Up

-- Where the timers go when split and not yet dragged: just under the alerts.
function UI.TimersPosition()
    local sv = IRH.sv
    return sv.tx or sv.x, sv.ty or (sv.y + (ALERTS_HEIGHT + 20) * sv.scale)
end

-- Joined, the timers sit in the bottom of one panel. Split, each part has its
-- own background and position. The welcome notes always use the joined panel.
function UI.Layout()
    local off = IRH.sv.timers == false and not UI.welcoming
    local split = IRH.sv.split == true and not UI.welcoming and not off
    UI.win:SetDimensions(WIDTH, (split or off) and ALERTS_HEIGHT or ALERTS_HEIGHT + TIMERS_HEIGHT)
    UI.timers:SetHidden(UI.hidden ~= false or off)
    UI.timers:ClearAnchors()
    if split then
        local x, y = UI.TimersPosition()
        UI.timers:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    else
        UI.timers:SetAnchor(BOTTOMLEFT, UI.win, BOTTOMLEFT, 0, 0)
    end
    UI.timersBg:SetHidden(not split)
    UI.timers:SetMovable(split and UI.unlocked == true)
    UI.timers:SetMouseEnabled(split and UI.unlocked == true)
end

function UI.Place()
    UI.win:ClearAnchors()
    UI.win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, IRH.sv.x, IRH.sv.y)
    UI.Layout()
end

function UI.SetHidden(hidden)
    UI.hidden = hidden
    UI.win:SetHidden(hidden)
    UI.Layout()
end

function UI.SetTimers(shown)
    IRH.sv.timers = shown == true
    UI.Layout()
    if UI.unlocked then UI.SetUnlocked(true) end
end

function UI.SetSplit(split)
    IRH.sv.split = split == true
    UI.Layout()
    if UI.unlocked then UI.SetUnlocked(true) end
end

function UI.SetScale(scale)
    IRH.sv.scale = math.max(.5, math.min(2, scale))
    UI.win:SetScale(IRH.sv.scale)
    UI.timers:SetScale(IRH.sv.scale)
    UI.Layout()
end

function UI.SetOpacity(percent)
    IRH.sv.opacity = math.max(0, math.min(100, percent))
    UI.bg:SetCenterColor(0, 0, 0, IRH.sv.opacity / 100)
    UI.timersBg:SetCenterColor(0, 0, 0, IRH.sv.opacity / 100)
end

-- While the welcome is up, "Alerts" reads "Notes" and Coming Up makes room.
function UI.Notes(on)
    UI.alertsTitle:SetText(on and "NOTES" or "ALERTS")
    UI.upTitle:SetText(on and "" or "COMING UP")
    local height = on and Measure(UI.notes, NORMAL, UI.WELCOME) or 0
    if not on then UI.notes:SetText("") end
    UI.notes:SetDimensions(WIDTH - 20, height)
    UI.Layout()
end

-- Between fights the panel stays up for as long as you are in the trial.
function UI.Idle()
    UI.head:SetFont(BIG)
    UI.head:SetColor(.65, .65, .65)
    UI.head:SetText("Waiting for Olms")
    for _, l in ipairs({ UI.reason, UI.damage, UI.llothis, UI.felms, UI.where }) do l:SetText("") end
    for i = 1, ALERTS do UI.alerts[i]:SetText("") end
    for i = 1, ROWS do UI.rows[i]:SetText("") end
    UI.sounded = nil
    UI.Notes(UI.welcoming == true)
end

-- What the panel does when no fight or preview is running
function UI.Rest()
    if UI.unlocked then return end
    UI.Idle()
    UI.SetHidden(not (UI.inTrial or UI.welcoming))
end

-- The greeting takes over the lower panel for 17 seconds as the trial starts.
UI.WELCOME = "Thank you for using IR Helper\nby @hamiltonmaths of Nine Eastern (PC-NA)\n"
    .. "\n"
    .. "Welcome, and good luck! IR Helper can:\n"
    .. "- call your priority target\n"
    .. "- warn you of cones, bashes, jumps and enrages\n"
    .. "- show protector spots and mark Llothis\n"
    .. "- show the timer for Felms and Llothis\n\n"
    .. "Settings: Settings > Addons > IR Helper\n"
    .. "/irh test - preview the panel\n"
    .. "/irh show - show protector spots\n"
    .. "/irh unlock, /irh lock - move the panel\n"
    .. "/irh ding - Llothis ding on or off\n"
    .. "/irh - list all commands"

function UI.HideWelcome()
    if UI.welcoming then
        UI.welcoming = false
        UI.Notes(false)
        UI.Rest()
    end
end

local welcomeCount = 0
function UI.ShowWelcome()
    UI.welcoming = true
    UI.Rest()
    welcomeCount = welcomeCount + 1
    local this = welcomeCount
    zo_callLater(function() if this == welcomeCount then UI.HideWelcome() end end, 17000)
end

function UI.Init()
    local function Window(name, height, moved)
        local win = WINDOW_MANAGER:CreateTopLevelWindow(name)
        win:SetDimensions(WIDTH, height)
        win:SetScale(IRH.sv.scale)
        win:SetClampedToScreen(true)
        win:SetDrawTier(DT_HIGH)
        win:SetMovable(false)
        win:SetMouseEnabled(false)
        win:SetHidden(true)
        win:SetHandler("OnMoveStop", function() moved(win) end)
        local bg = WINDOW_MANAGER:CreateControl(nil, win, CT_BACKDROP)
        bg:SetAnchorFill(win)
        bg:SetCenterColor(0, 0, 0, IRH.sv.opacity / 100)
        bg:SetEdgeColor(0, 0, 0, 0)
        return win, bg
    end
    local win, timers
    win, UI.bg = Window("IRHelperWindow", ALERTS_HEIGHT + TIMERS_HEIGHT, function(w)
        IRH.sv.x, IRH.sv.y = w:GetLeft(), w:GetTop()
    end)
    timers, UI.timersBg = Window("IRHelperTimers", TIMERS_HEIGHT, function(w)
        IRH.sv.tx, IRH.sv.ty = w:GetLeft(), w:GetTop()
    end)
    UI.win, UI.timers = win, timers
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, IRH.sv.x, IRH.sv.y)

    local function Title(text, y, parent)
        local l = Label(parent or win, "$(BOLD_FONT)|15|soft-shadow-thin", y, 18)
        l:SetText(text)
        l:SetColor(.65, .65, .65)
        return l
    end
    Title("PRIORITY TARGET", 6)
    UI.head = Label(win, BIG, 24, 36)
    UI.reason = Label(win, SMALL, 60, 22)
    UI.alertsTitle = Title("ALERTS", 88)
    UI.notes = Label(win, NORMAL, ALERT_TOP, 0)
    UI.alerts = {}
    for i = 1, ALERTS do UI.alerts[i] = Label(win, NORMAL, ALERT_TOP, 23) end
    UI.damage = Label(timers, "$(MEDIUM_FONT)|16|soft-shadow-thin", 4, 20)
    UI.llothis = Label(timers, SMALL, 26, 22)
    UI.felms = Label(timers, SMALL, 48, 22)
    UI.where = Label(timers, SMALL, 70, 22)
    UI.upTitle = Title("COMING UP", 98, timers)
    UI.rows = {}
    for i = 1, ROWS do
        UI.rows[i] = Label(timers, "$(MEDIUM_FONT)|20|soft-shadow-thin", 116 + (i - 1) * 24, 24)
    end
    UI.Layout()
end

local function MinSec(seconds)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

local function MiniText(key, now)
    local m, name = IRH.S.mini[key], IRH.MINI_NAMES[key]
    if not m.seen then return name .. ": -" end
    if not m.active then return name .. ": down " .. IRH.Secs(m.returnAt - now) end
    local hp = m.hp and string.format(" %d%%", math.floor(m.hp * 100 / m.maxHp + .5)) or ""
    local ttk = IRH.TimeToKill(key)
    -- counts up how long he has been up, then down the last stretch to enrage
    local age, left = now - m.activeSince, IRH.EnrageLeft(key, now)
    local clock
    if m.enraged then clock = "ENRAGED"
    elseif left <= 0 then clock = "enrage due"
    elseif age < IRH.T.countdown then clock = "up " .. MinSec(math.floor(age))
    else clock = "enrage in " .. MinSec(math.ceil(left)) end
    return string.format("%s%s: kill %s / %s", name, hp, ttk and IRH.Secs(ttk) or "?", clock)
end

local function WhereText(now)
    local l = IRH.S.mini.llothis
    if not (l.active and l.zone and now - l.zoneAt < 25) then return "" end
    return string.format("Llothis at: %s (%s ago%s)", l.zone, IRH.Secs(now - l.zoneAt),
        (l.zoneCount or 1) > 1 and (", " .. l.zoneCount .. " spotters") or "")
end

function UI.Render(now)
    -- a fight or preview always wins over the welcome
    if UI.welcoming then
        UI.welcoming = false
        UI.Notes(false)
    end
    local head, reason, sev = IRH.Priority(now)
    -- a long protector call drops to a smaller size instead of being cut off
    if Measure(UI.head, BIG, head) > BIG_LINE * 1.5 then Measure(UI.head, HEAD_SMALL, head) end
    UI.head:SetDimensions(WIDTH - 20, 36)
    UI.head:SetColor(unpack(SEVERITY[sev]))
    -- the protector's spot stays on screen while something else is the target
    if IRH.Shows("protectors") and IRH.ProtectorUp(now) and not head:find("^PROTECTOR") then
        local where = "Protector: " .. (IRH.ProtectorZone(now) or "not spotted yet")
        reason = reason ~= "" and (reason .. "  |  " .. where) or where
    end
    UI.reason:SetText(reason)

    local dps = IRH.GetDPS()
    local t = IRH.NextThreshold()
    local eta = IRH.TimeToPercent(t or 0)
    UI.damage:SetText(string.format("Damage %s  |  Olms %d%%  |  %s %s",
        dps > 0 and string.format("%dk/s", math.floor(dps / 1000 + .5)) or "measuring",
        math.floor(IRH.OlmsPercent()),
        t and ("jump at " .. t .. "% in") or "dead in",
        eta and ("~" .. IRH.Secs(eta)) or "?"))
    if not IRH.Shows("olms") or IRH.sv.damage == false then UI.damage:SetText("") end
    UI.llothis:SetText(IRH.Shows("llothis") and MiniText("llothis", now) or "")
    UI.felms:SetText(IRH.Shows("felms") and MiniText("felms", now) or "")

    local list = IRH.Upcoming(now)
    UI.where:SetText(IRH.Shows("llothis") and WhereText(now) or "")
    -- Alerts: bash and jump first at the same large size, then everything else
    local urgent = IRH.Urgent(now)
    local lines, seen = {}, {}
    for _, u in ipairs(urgent) do
        lines[#lines + 1] = { text = "|cff3322" .. u.text .. "|r", big = true, rows = u.lines, bash = u.kind == "bash" }
        seen[u.kind] = true
        if not u.quiet and not (UI.sounded and UI.sounded[u.kind]) then PlaySound(SOUNDS.DUEL_START) end
    end
    UI.sounded = seen
    if IRH.BoltDing(now) and IRH.sv.ding and IRH.Shows("llothis") then PlaySound(SOUNDS.ABILITY_ULTIMATE_READY) end
    for _, a in ipairs(IRH.Alerts(now)) do
        lines[#lines + 1] = { text = string.format("|c%s%s|r", a.color, a.text) }
    end
    -- if the big alerts would not all fit, draw them all a size smaller
    local need = 0
    for i, line in ipairs(lines) do
        if line.big and UI.alerts[i] then
            need = need + math.max(line.bash and BASH_LINE or ALERT_LINE * line.rows,
                Measure(UI.alerts[i], line.bash and BASH_BIG or ALERT_BIG, line.text))
        end
    end
    local bigFont, bigLine = ALERT_BIG, ALERT_LINE
    local bashFont, bashLine = BASH_BIG, BASH_LINE
    if need > ALERT_SPACE then
        bigFont, bigLine = BIG_COMPACT, COMPACT_LINE
        bashFont, bashLine = BASH_COMPACT, BASH_COMPACT_LINE
    end
    local y = 0
    for i = 1, ALERTS do
        local label, line = UI.alerts[i], lines[i]
        local height = 0
        if line then
            local least = line.big and bigLine * line.rows or NORMAL_LINE
            local font = line.big and bigFont or NORMAL
            if line.bash then least, font = bashLine, bashFont end
            height = math.max(least, Measure(label, font, line.text))
        end
        if line and y + height <= ALERT_SPACE then
            label:ClearAnchors()
            label:SetAnchor(TOPLEFT, UI.win, TOPLEFT, 10, ALERT_TOP + y)
            label:SetDimensions(WIDTH - 20, height)
            y = y + height
        else
            label:SetText("")
        end
    end
    for i = 1, ROWS do
        local e = list[i]
        if e then
            local when = e.eta < .5 and "NOW" or ((e.approx and "~" or "") .. IRH.Secs(e.eta))
            UI.rows[i]:SetText(string.format("|c%s%s|r  %s", e.color, when, e.label))
        else
            UI.rows[i]:SetText("")
        end
    end
end

function UI.SetUnlocked(unlocked)
    if unlocked then UI.HideWelcome() end
    UI.unlocked = unlocked
    UI.win:SetMovable(unlocked)
    UI.win:SetMouseEnabled(unlocked)
    UI.Layout()
    if unlocked then UI.SetHidden(false) else UI.Rest() end
    if unlocked then
        UI.head:SetText("Drag me, then /irh lock")
        UI.damage:SetText(IRH.sv.split and IRH.sv.timers ~= false and "Timers: drag me too" or "")
        -- Dragging needs the mouse cursor. Delayed so closing chat does not undo it.
        zo_callLater(function()
            if UI.unlocked then SCENE_MANAGER:SetInUIMode(true) end
        end, 200)
    end
end
