-- The hearts and the glow. Everything hangs on the game's own compass, so it moves, fades and hides with it.
HeartbeatCompass = HeartbeatCompass or {}
local HC = HeartbeatCompass
local Draw = {}
HC.Draw = Draw

local HEART, GLOW = "HeartbeatCompass/heart.dds", "HeartbeatCompass/glow.dds"
local END_SIZE, SEEK_SIZE, RISING = 30, 32, 8
local RISE_SECONDS = 2.6

local root, aura, tint, left, right, seek, label
local number, wait = nil, 0   -- the beats a minute on show, and seconds until it may change
local rising, risen = {}, nil

local function Texture(name, file, layer, level)
    local t = WINDOW_MANAGER:CreateControl("HeartbeatCompass" .. name, root, CT_TEXTURE)
    t:SetTexture(file)
    t:SetDrawTier(file == HEART and DT_HIGH or DT_MEDIUM)   -- the hearts over the game's own arrows
    t:SetDrawLayer(layer)
    t:SetDrawLevel(level)
    t:SetMouseEnabled(false)
    return t
end

function Draw.Create(onUpdate)
    root = WINDOW_MANAGER:CreateControl("HeartbeatCompassRoot", ZO_CompassFrame, CT_CONTROL)
    root:SetAnchor(TOPLEFT, ZO_CompassFrame, TOPLEFT, 0, 0)
    root:SetAnchor(BOTTOMRIGHT, ZO_CompassFrame, BOTTOMRIGHT, 0, 0)
    root:SetMouseEnabled(false)
    root:SetHidden(true)

    aura = Texture("Aura", GLOW, DL_BACKGROUND, 0)
    aura:SetDrawTier(DT_LOW)
    aura:SetAnchor(TOPLEFT, root, TOPLEFT, -90, -34)
    aura:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 90, 34)
    tint = Texture("Tint", GLOW, DL_BACKGROUND, 1)
    tint:SetAnchor(TOPLEFT, root, TOPLEFT, -40, -4)
    tint:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 40, 4)

    left = Texture("Left", HEART, DL_OVERLAY, 10)
    left:SetAnchor(CENTER, root, LEFT, -34, 0)
    right = Texture("Right", HEART, DL_OVERLAY, 10)
    right:SetAnchor(CENTER, root, RIGHT, 34, 0)
    seek = Texture("Seek", HEART, DL_OVERLAY, 20)
    for i = 1, RISING do
        rising[i] = Texture("Rising" .. i, HEART, DL_OVERLAY, 5)
        rising[i]:SetHidden(true)
    end
    label = WINDOW_MANAGER:CreateControl("HeartbeatCompassRate", root, CT_LABEL)
    label:SetFont("ZoFontGamepad27")
    label:SetColor(0.93, 0.80, 0.80, 1)
    label:SetAnchor(LEFT, root, RIGHT, 60, 0)
    label:SetDrawTier(DT_HIGH)
    root:SetHandler("OnUpdate", onUpdate)
end

function Draw.SetShown(shown)
    root:SetHidden(not shown)
    if not shown then Draw.EndRise() end
end

---Let a few small hearts float off the compass.
function Draw.Rise() risen = 0 end

function Draw.EndRise()
    risen = nil
    for i = 1, RISING do rising[i]:SetHidden(true) end
end

local function DrawRising(seconds)
    if not risen then return end
    risen = risen + seconds
    local width = root:GetWidth()
    local going = false
    for i = 1, RISING do
        local heart = rising[i]
        local at = (risen - (i * 5 % RISING) * 0.13) / RISE_SECONDS
        local show = at > 0 and at < 1
        heart:SetHidden(not show)
        if at < 1 then going = true end
        if show then
            local size = 16 + (i * 3 % 4) * 5
            heart:SetDimensions(size, size)
            heart:ClearAnchors()
            heart:SetAnchor(CENTER, root, CENTER, ((i - 0.5) / RISING - 0.5) * width * 0.8 + math.sin(at * 6 + i) * 12, 24 + at * 95)
            heart:SetAlpha(math.min(1, at * 6) * (1 - at))
        end
    end
    if not going then Draw.EndRise() end
end

---One frame. swell: 0 to 1 within the beat. strength: 0 to 1, how much of everything to show.
---calm: 0 to 1, how far everything but the one guiding heart has faded.
---bearing: where they are in radians. view: how many radians of the world the compass spans.
function Draw.Frame(seconds, swell, strength, calm, bearing, metres, view, rate)
    local awake = 1 - calm
    aura:SetColor(0.78, 0.42, 0.48, awake * strength * (0.06 + 0.34 * swell))
    tint:SetColor(0.72, 0.36, 0.42, awake * strength * (0.04 + 0.20 * swell))

    local size = END_SIZE * (0.72 + 0.10 * strength + 0.24 * swell * strength)
    left:SetDimensions(size, size)
    right:SetDimensions(size, size)
    local alpha = awake * (0.2 + 0.6 * strength)
    left:SetAlpha(alpha)
    right:SetAlpha(alpha)

    label:SetHidden(not HC.sv.bpm)
    label:SetAlpha(awake)
    wait = wait - seconds
    local whole = math.floor(rate + 0.5)
    if wait <= 0 and whole ~= number then
        number, wait = whole, 0.25
        label:SetText(string.format("%d BPM", whole))
    end

    -- off the compass, the heart waits at the end you should turn towards
    local place = HC.Beat.Clamp(bearing / (view / 2), -1, 1)
    local inView = place > -1 and place < 1
    -- at arm's length the direction jumps about, so the heart drifts to the middle
    place = place * HC.Beat.Clamp((metres - 1) / 3, 0, 1)
    size = SEEK_SIZE * (0.78 + 0.08 * strength + 0.24 * swell * strength * (1 - 0.8 * calm))
    seek:SetDimensions(size, size)
    seek:SetAlpha((inView and 0.95 or 0.6) * (1 - 0.5 * calm))
    seek:ClearAnchors()
    seek:SetAnchor(CENTER, root, CENTER, place * root:GetWidth() / 2, 0)

    DrawRising(seconds)
end
