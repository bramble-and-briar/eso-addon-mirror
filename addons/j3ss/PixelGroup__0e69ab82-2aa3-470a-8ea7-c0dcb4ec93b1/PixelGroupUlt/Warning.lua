-- "GET TO CROWN" warning for the local player.
local PGU = PixelGroupUlt
local H = 36                -- art pixels

-- Only characters the pixel font has. Empty text falls back to the default.
function PGU.CleanWarningText(s)
    s = (s or ""):gsub(".", function(ch) return PGU.Glyphs[ch] and ch or "" end)
    s = s:gsub("^ +", ""):gsub(" +$", ""):sub(1, 24)
    return s ~= "" and s or PGU.defaults.warnText
end

local function Width()
    return zo_max(60, PGU.TextWidth(PGU.sv.warnText) + 6)
end

local HOLD_MS = 400         -- must be out of range this long first
local WHITE = { 1, 1, 1, 1 }

local win, crown, line, metres
local farSince, warning

function PGU.CreateWarning()
    win = WINDOW_MANAGER:CreateTopLevelWindow("PixelGroupUlt_Warning")
    win:SetMouseEnabled(false)
    win:SetHidden(true)
    crown = PGU.Texture(win, "crown", 2)
    line = PGU.NewText(win, 2)
    metres = PGU.NewText(win, 2)
    PGU.warningWindow = win
    PGU.warningMetres = metres
end

local function WarnPx()
    local sv = PGU.sv
    if sv.warnScale == 0 then sv.warnScale = zo_round(sv.warnPx * 25) end
    return sv.warnScale / 25
end

function PGU.WarningSize()
    return Width() * WarnPx(), H * WarnPx()
end

function PGU.GetWarningPosition()
    local w, h = PGU.WarningSize()
    return (GuiRoot:GetWidth() - w) / 2 + PGU.sv.warnX, (GuiRoot:GetHeight() - h) / 2 + PGU.sv.warnY
end

function PGU.SetWarningPosition(x, y)
    local w, h = PGU.WarningSize()
    PGU.sv.warnX = zo_round(x - (GuiRoot:GetWidth() - w) / 2)
    PGU.sv.warnY = zo_round(y - (GuiRoot:GetHeight() - h) / 2)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, PGU.GetWarningPosition())
end

function PGU.LayoutWarning()
    local px, W = WarnPx(), Width()
    win:SetDimensions(PGU.WarningSize())
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, PGU.GetWarningPosition())
    PGU.Place(crown, win, (W - 20) / 2, 0, 20, 14, px)
    line.scale, metres.scale = px, px
    line.text = PGU.sv.warnText
    line:Color(PGU.sv.c.warn)
    line:Place(W / 2, 17, .5)
    metres:Color(WHITE)
    metres:Place(W / 2, 27, .5)
end

-- Distance to warn about, or nil when no warning is due.
local function TooFar()
    local sv = PGU.sv
    if not sv.warn or not IsUnitGrouped("player") or IsUnitGroupLeader("player") or IsUnitDead("player") then return nil end
    if sv.warnCombat and not IsUnitInCombat("player") then return nil end
    local crownTag = GetGroupLeaderUnitTag()
    if not crownTag or crownTag == "" or IsUnitDead(crownTag) then return nil end
    local d = PGU.CrownDistance("player")
    -- Once showing, it clears a metre inside the limit so it does not flicker on the edge.
    local limit = warning and sv.crownRange - 1 or sv.crownRange
    if d and d > limit and d <= sv.warnMax then return d end
end

function PGU.UpdateWarning(active)
    local sv, now = PGU.sv, GetGameTimeMilliseconds()
    local d
    if PGU.preview then
        farSince, warning = nil, false
        d = sv.warn and sv.crownRange + 6 or nil
    else
        d = active and TooFar() or nil
        if not d then
            farSince, warning = nil, false
        else
            farSince = farSince or now
            if not warning and now - farSince < HOLD_MS then
                d = nil
            elseif not warning then
                warning = true
                if sv.warnSound then PlaySound(SOUNDS.GENERAL_ALERT_ERROR) end
            end
        end
    end
    win:SetDrawTier(PGU.preview and DT_HIGH or DT_LOW)
    win:SetHidden(d == nil)
    if d then
        metres:Set(d .. "m")
        line:Color(sv.warnFlash and now % 700 < 250 and WHITE or sv.c.warn)
    end
end
