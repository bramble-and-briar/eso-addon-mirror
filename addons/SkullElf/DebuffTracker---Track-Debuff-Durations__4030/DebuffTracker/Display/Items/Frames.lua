-- Group frames (display "Group frames") and other trackers' entries on them ("On group frames").

local DT = DebuffTracker
local D = DT.Displays
local U = DT.Util
local C = DT.Const
local Style = DT.Style
local WM = WINDOW_MANAGER
local Items, Display, P = D.Items, D.Display, D.Parts
local Backdrop, Label, NONE, WHITE, BLACK, ICON_BG = P.Backdrop, P.Label, P.NONE, P.WHITE, P.BLACK, P.ICON_BG
local TextColors, TimeLeft, SetProc = P.TextColors, P.TimeLeft, P.SetProc
local SetHighlight = P.SetHighlight
local FitTimerBox = P.FitTimerBox

-- Group frames ---------------------------------------------------------------
-- One frame per group member (trigger "Group members", Core/Group.lua): the health bar of a DebuffTracker bar -- its
-- track, texture, fonts, border and rules -- with the member's class icon, leader and role marks, the health (or
-- Dead / Resurrecting / Offline) on the right, the damage shield, trauma and "can't be healed" over the bar, and the
-- frame faded while the member is out of support range. Laid out like bars: "Frames per column", spacing, grow.
-- The mouse: a tooltip and the game's group menu on right-click (Display/GroupFrames.lua).

Items.frames = {}
-- the crown the game's Group list shows for the leader (zo_grouplist_keyboard.xml, layer OVERLAY); the unit frames'
-- groupIcon_leader.dds showed nothing on these frames
local MARK_LEADER = "EsoUI/Art/LFG/LFG_leader_icon.dds"
D.MARK_LEADER = MARK_LEADER

-- a frame's parts: background, class icon, health bar, the shield / trauma / "can't be healed" bars over it, name,
-- health text, outline, leader and role marks
local function Mark(row)
    local t = WM:CreateControl(nil, row, CT_TEXTURE)
    t:SetDrawLevel(5)
    t:SetDrawLayer(DL_OVERLAY)
    t:SetHidden(true)
    return t
end

function Items.frames.Create(display)
    local row = WM:CreateControl(nil, display.content, CT_CONTROL)
    local it = { control = row, type = "frames" }
    it.track = Backdrop(row, { 0, 0, 0, 0.4 }, NONE, 1, 1)
    it.track:SetAnchorFill()
    it.icon = WM:CreateControl(nil, row, CT_TEXTURE)
    it.icon:SetDrawLevel(2)
    it.bar = WM:CreateControl(nil, row, CT_STATUSBAR)
    it.bar:SetDrawLevel(2)
    it.bar:SetMinMax(0, 1)
    it.bar:SetOrientation(ORIENTATION_HORIZONTAL)
    -- shield, trauma and "can't be healed": status bars stacked over the health bar (levels 3, 4, 5), as Alternative
    -- Group Frames draws them (AltGroupFrames.xml: Shield / Trauma / NoHealingCtrl over HP)
    it.hv = {}
    for i, k in ipairs({ "shield", "trauma", "noHeal" }) do
        local b = WM:CreateControl(nil, row, CT_STATUSBAR)
        b:SetDrawLevel(2 + i)
        b:SetMinMax(0, 1)
        b:SetOrientation(ORIENTATION_HORIZONTAL)
        b:SetHidden(true)
        it.hv[k] = b
    end
    it.time = Label(row, 6, TEXT_ALIGN_RIGHT)
    it.name = Label(row, 6, TEXT_ALIGN_LEFT)
    it.edge = Backdrop(row, NONE, NONE, 1, 10)
    it.edge:SetDrawLayer(DL_OVERLAY)
    it.leader = Mark(row)
    it.leader:SetTexture(MARK_LEADER)
    it.roleIcon = Mark(row)
    row:SetHandler("OnMouseEnter", function() DT.GroupFrames.OnEnter(it, display) end)
    row:SetHandler("OnMouseExit", function() DT.GroupFrames.OnExit(it, display) end)
    row:SetHandler("OnMouseUp", function(_, button, upInside) DT.GroupFrames.OnClick(it, display, button, upInside) end)
    return it
end

function Items.frames.Configure(it, display)
    local ds, look = display.ds, display.look
    local h, w = ds.height, display.rowWidth
    it.control:SetDimensions(w, h)
    local font = Style.Font(ds, h)
    it.name:SetFont(font); it.time:SetFont(font)
    it.lastTimeText, it.lastName = nil, nil
    it.timeWidths, it.timeBoxW = nil, nil
    it.track:SetHidden(not look.track and (ds.trackColor[4] or 0) <= 0)
    local tc = ds.trackColor
    it.track:SetCenterColor(tc[1], tc[2], tc[3], tc[4] or 1)
    it.track:SetEdgeColor(0, 0, 0, 0)
    it.bar:SetTexture(ds.texture)
    it.bar:SetAlpha(ds.barAlpha)
    it.bar:SetBarAlignment(ds.fillReverse and BAR_ALIGNMENT_REVERSE or BAR_ALIGNMENT_NORMAL)
    -- the class icon: a square at the left end, like a bar's ability icon
    local iconW = ds.frameClassIcon and h or 0
    it.icon:ClearAnchors()
    it.icon:SetAnchor(TOPLEFT, it.control, TOPLEFT, 0, 0)
    it.icon:SetDimensions(h, h)
    it.icon:SetHidden(not ds.frameClassIcon)
    it.bar:ClearAnchors()
    it.bar:SetAnchor(TOPLEFT, it.control, TOPLEFT, iconW, 0)
    it.bar:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, 0, 0)
    it.barLen = w - iconW
    -- all three fill from the same end as the health (left to right, as in Alternative Group Frames)
    local align = ds.fillReverse and BAR_ALIGNMENT_REVERSE or BAR_ALIGNMENT_NORMAL
    for k, piece in pairs(it.hv) do
        piece:ClearAnchors()
        piece:SetAnchor(TOPLEFT, it.bar, TOPLEFT, 0, 0)
        piece:SetAnchor(BOTTOMRIGHT, it.bar, BOTTOMRIGHT, 0, 0)
        piece:SetBarAlignment(align)
        local c = (k == "shield" and ds.shieldColor) or (k == "trauma" and ds.traumaColor) or ds.noHealColor
        piece:SetColor(c[1], c[2], c[3], c[4] or 1)
    end
    -- leader / role marks: small, before the name
    local fs = Style.FontSize(ds, h)
    it.nudge = Style.TextNudge(fs)
    it.lineH = math.max(h, math.ceil(fs * 1.35))
    local mark = U.Clamp(math.floor(math.min(h, fs * 1.3) + 0.5), 10, 40)
    it.markSize = mark
    it.leader:SetDimensions(mark, mark)
    it.roleIcon:SetDimensions(mark, mark)
    it.nameLeft = iconW + 4
    -- the health text on the right, the name filling the rest
    it.time:ClearAnchors()
    it.time:SetAnchor(RIGHT, it.control, RIGHT, -4, it.nudge)
    it.time:SetDimensions(math.max(40, math.ceil(fs * 4.2)), it.lineH)    -- until the first text is measured
    it.marksKey = nil
    local b = math.max(1, ds.borderSize or 2)
    it.edge:ClearAnchors()
    it.edge:SetAnchor(TOPLEFT, it.control, TOPLEFT, -b, -b)
    it.edge:SetAnchor(BOTTOMRIGHT, it.control, BOTTOMRIGHT, b, b)
    it.edge:SetEdgeTexture(nil, 1, 1, b)
    it.smooth = nil
    it.fade, it.pieceFade = nil, nil
    it.configured = display.configVersion
end

-- leader and role marks, then the name after them
local function PlaceMarks(it, ds, s)
    local leader = ds.frameLeader and s.leader == true
    local roleTex = ds.frameRoleIcon and U.ROLE_ICONS[s.role or ""] or nil
    local key = (leader and "L" or "-") .. (roleTex or "-") .. (ds.showName and "n" or "-")
    if key == it.marksKey then return end
    it.marksKey = key
    local x = it.nameLeft
    local gap = 2
    it.leader:SetHidden(not leader)
    if leader then
        it.leader:ClearAnchors()
        it.leader:SetAnchor(LEFT, it.control, LEFT, x, 0)
        x = x + it.markSize + gap
    end
    it.roleIcon:SetHidden(roleTex == nil)
    if roleTex then
        it.roleIcon:SetTexture(roleTex)
        it.roleIcon:ClearAnchors()
        it.roleIcon:SetAnchor(LEFT, it.control, LEFT, x, 0)
        x = x + it.markSize + gap
    end
    it.name:ClearAnchors()
    it.name:SetAnchor(LEFT, it.control, LEFT, x, it.nudge)
    it.name:SetAnchor(RIGHT, it.time, LEFT, -4, 0)
    it.name:SetHeight(it.lineH)
end


-- what a member's frame says instead of the health: offline / ressing / pending / dead / ghost (nil: alive)
function D.FrameStatus(s)
    if s.online == false then return "offline" end
    if s.dead then return (s.rez == "ressing" or s.rez == "pending") and s.rez or "dead" end
    if s.rez == "ghost" then return "ghost" end
    return nil
end
local STATUS_TEXT = { offline = "Offline", ressing = "Resurrecting", pending = "Rez pending", dead = "Dead", ghost = "Ghost" }
local STATUS_COLOR = { offline = "frameOfflineColor", ressing = "frameRezColor", pending = "framePendingColor",
    dead = "frameDeadColor", ghost = "frameGhostColor" }
function D.FrameStatusText(s)
    local status = D.FrameStatus(s)
    return status and DT.L(STATUS_TEXT[status]) or nil
end

local FAR_SHIELD = { 0.55, 0.58, 0.62, 1 }
function D.FrameHealthText(ds, s)
    local status = D.FrameStatusText(s)
    if status then return status end
    -- out of range, the shield's "+8.75k" is grey: in its bright colour it made the frame look in range
    local far = s.inRange == false and not s.isMe
    return D.ValueText(ds.frameHealthText, s, ds.frameShieldText, far and FAR_SHIELD or ds.shieldColor, ds.numberFormat)
end

local ROLE_COLOR_KEY = { tank = "tankColor", healer = "healerColor", dps = "dpsColor" }
function D.FrameColor(ds, s, frac)
    if s.companion then return ds.companionColor end
    if ds.frameColorBy == "health" then return Style.Color(ds, frac) end
    if ds.frameColorBy == "role" then
        local k = ROLE_COLOR_KEY[s.role or ""]
        if k then return ds[k] end
    end
    return ds.colorSolid
end

function Items.frames.Set(it, display, s, now)
    local ds = display.ds
    local look = s.look
    it.state = s
    it.icon:SetTexture(s.icon or C.DEFAULT_ICON)
    it.icon:SetDesaturation((s.online == false or s.dead) and 1 or 0)
    PlaceMarks(it, ds, s)
    it.name:SetHidden(not ds.showName)
    if ds.showName then
        local text = U.FormatTemplate(ds.labelFormat, s, now, ds.timeFormat, ds.numberFormat)
        if text ~= it.lastName then it.name:SetText(text); it.lastName = text end
    end
    it.time:SetHidden(not ds.showTimer)
    local tc, timerC = TextColors(ds, look)
    local down = s.online == false or s.dead
    Style.SetColor(it.name, tc, down and 0.6 or 1)
    local status = D.FrameStatus(s)
    Style.SetColor(it.time, (status and not (look and (look.timerColor or look.textColor))) and ds[STATUS_COLOR[status]] or timerC)
    SetHighlight(it, display, s, look)
    it.control:SetScale(1)
    SetProc(it, it.control, look and look.proc)
    local bg = look and look.background
    if bg then it.track:SetCenterColor(bg[1], bg[2], bg[3], bg[4] or 1); it.customBg = true
    elseif it.customBg then
        local t = ds.trackColor
        it.track:SetCenterColor(t[1], t[2], t[3], t[4] or 1); it.customBg = nil
    end
    local mouse = ds.frameMouse and not DT.unlocked
    if it.mouse ~= mouse then it.control:SetMouseEnabled(mouse); it.mouse = mouse end
end

local function SetPiece(piece, v)
    v = U.Clamp(v, 0, 1)
    if v <= 0 then
        if not piece:IsHidden() then piece:SetHidden(true) end
        return
    end
    piece:SetValue(v)
    if piece:IsHidden() then piece:SetHidden(false) end
end

function Items.frames.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s then return end
    local look = s.look
    local target = U.Clamp((s.pct or 0) / 100, 0, 1)
    if s.dead or s.online == false then target = 0 end
    -- health moves smoothly between updates (the engine reads it ~10x a second)
    local frac = target
    if it.smooth and it.smoothKey == s.key and it.smoothMs then
        local dt = math.max(0, math.min(0.25, (nowMs - it.smoothMs) / 1000))
        frac = it.smooth + (target - it.smooth) * math.min(1, dt * 14)
        if math.abs(frac - target) < 0.002 then frac = target end
    end
    it.smooth, it.smoothKey, it.smoothMs = frac, s.key, nowMs
    it.bar:SetValue(frac)
    -- shield, trauma (parts of the member's max health) and "can't be healed" (over the health), as Alternative Group
    -- Frames sets them (UnitFrame:OnUpdateShield / OnUpdateTrauma / OnUpdateNoHealing)
    local on = s.healthVisuals and not s.dead and s.online ~= false and (s.max or 0) > 0
    SetPiece(it.hv.shield, on and (s.shield or 0) / s.max or 0)
    SetPiece(it.hv.trauma, on and (s.trauma or 0) / s.max or 0)
    SetPiece(it.hv.noHeal, on and s.noHeal and frac or 0)
    local color
    if look and look.color then color = look.color
    elseif s.dead or s.online == false then color = Style.INACTIVE
    elseif s.invulnerable and ds.invulnerableOn then color = ds.invulnerableColor
    else color = D.FrameColor(ds, s, frac) end
    it.bar:SetColor(color[1], color[2], color[3], color[4] or 1)
    if ds.showTimer then
        local text = (look and s.text) or D.FrameHealthText(ds, s)
        if text ~= it.lastTimeText then
            it.time:SetText(text); it.lastTimeText = text
            -- as wide as its text ("25.3k +12k" whole); the name gets the rest of the frame
            FitTimerBox(it, text, ds.scale)
        end
        -- "Resurrecting" / "Rez pending" pulse (option)
        local rez = ds.framePulseRez and s.dead and (s.rez == "ressing" or s.rez == "pending") and s.online ~= false
        if rez then it.time:SetAlpha(Style.PulseAlpha(nowMs, 0.3)); it.timePulse = true
        elseif it.timePulse then it.time:SetAlpha(1); it.timePulse = nil end
    end
    local alpha = (look and look.alpha) or 1
    if s.online == false then alpha = alpha * 0.6 end
    if look and look.pulse then alpha = alpha * Style.PulseAlpha(nowMs, 0.35) end
    it.control:SetAlpha(alpha)
    -- out of support range: the bar, its background and the class icon fade; the name and the health stay readable
    -- (faded as a whole, the names would be dark on dark). The shield / trauma pieces fade twice as much: they're light
    -- colours, and at the bar's fade a shield still looked like a full-strength bar.
    local fade = (s.inRange == false and not s.isMe and s.online ~= false) and (ds.frameRangeAlpha or 0.4) or 1
    if fade ~= it.fade then
        it.fade = fade
        it.pieceFade = fade < 1 and fade * 0.5 or 1
        it.bar:SetAlpha(ds.barAlpha * fade)
        it.track:SetAlpha(fade)
        it.icon:SetAlpha(fade)
        for _, piece in pairs(it.hv) do piece:SetAlpha(it.pieceFade) end
    end
    if it.glowing then
        local g = look.glow
        it.edge:SetEdgeColor(g[1], g[2], g[3], (g[4] or 1) * Style.PulseAlpha(nowMs, 0.3))
    end
end

-- On group frames ------------------------------------------------------------
-- Another tracker's entries shown on each member's group frame (Display/GroupFrames.lua places them): icons like
-- "above heads" -- an ally missing a buff, your heal on them -- or, with "Show as: a bar along the frame", a thin
-- bar under the frame running out with the effect (a buff's time left on that member).

Items.onframes = {}
function Items.onframes.Create(display)
    local it = Items.icons.Create(display)
    it.type = "onframes"
    return it
end
Items.onframes.Configure = function(it, display)
    Items.icons.Configure(it, display)
    it.size = nil
    it.name:SetHidden(true)
end
function Items.onframes.Set(it, display, s, now)
    Items.icons.Set(it, display, s, now)
    it.name:SetHidden(true)
    it.control:SetScale(1)
    if not it.placed then it.control:SetHidden(true) end
end
Items.onframes.Animate = Items.icons.Animate

Items.framebar = {}
function Items.framebar.Create(display)
    local row = WM:CreateControl(nil, display.content, CT_CONTROL)
    local it = { control = row, type = "framebar" }
    it.track = WM:CreateControl(nil, row, CT_TEXTURE)
    it.track:SetAnchorFill()
    it.track:SetDrawLevel(1)
    it.fill = WM:CreateControl(nil, row, CT_TEXTURE)
    it.fill:SetDrawLevel(2)
    return it
end
function Items.framebar.Configure(it, display)
    local tc = display.ds.trackColor
    it.track:SetColor(tc[1], tc[2], tc[3], tc[4] or 1)
    it.configured = display.configVersion
end
function Items.framebar.Set(it, display, s, now)
    it.state = s
    if not it.placed then it.control:SetHidden(true) end
end
function Items.framebar.Animate(it, display, now, nowMs)
    local s, ds = it.state, display.ds
    if not s or not it.barW then return end
    local look = s.look
    local frac = s.active and Style.Fraction(s, now, ds) or 0
    local w = math.max(0, math.floor(it.barW * frac + 0.5))
    it.fill:ClearAnchors()
    if ds.fillReverse then it.fill:SetAnchor(TOPRIGHT, it.control, TOPRIGHT, 0, 0) else it.fill:SetAnchor(TOPLEFT, it.control, TOPLEFT, 0, 0) end
    it.fill:SetDimensions(w, it.barH or 3)
    it.fill:SetHidden(w < 1)
    local c = (look and look.color) or (s.expired and Style.EXPIRED) or ((not s.active) and Style.INACTIVE) or Style.Color(ds, frac)
    it.fill:SetColor(c[1], c[2], c[3], c[4] or 1)
    local alpha = (look and look.alpha) or 1
    if (look and look.pulse) or Style.ShouldBlink(ds, s, now) then alpha = alpha * Style.PulseAlpha(nowMs, 0.35) end
    it.control:SetAlpha(alpha)
end
