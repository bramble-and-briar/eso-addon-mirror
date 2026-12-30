-- PixelPullTimer: a pixel-art cooldown bar for Dark Convergence and Rush of Agony.
PixelPullTimer = PixelPullTimer or {}
local PPT = PixelPullTimer

PPT.name = "PixelPullTimer"
PPT.version = "1.1.0"

local NAME = PPT.name
local EM = EVENT_MANAGER

-------------------------------------------------------------------------------
-- Sets
-------------------------------------------------------------------------------
PPT.sets = {
    DC  = { name = "Dark Convergence", art = "nameDC",  cooldown = 25 },
    -- 159270 is the set's own ability; it gives us the name in the game's language.
    ROA = { name = "Rush of Agony",    art = "nameRoA", cooldown = 8, nameAbilityId = 159270 },
}

PPT.defaults = {
    pve = true,
    pvp = true,
    set = "DC",
    cooldownDC = 25,
    cooldownROA = 8,
    x = 0,
    y = 180,
    scale = 100,
    opacity = 100,
    showIcon = true,
    showName = true,
    showNumber = true,
    showReady = true,
    movingStripes = false,
    drain = true,
    bar = { 0.80, 0.21, 0.95 },
    ownStripe = false,
    stripe = { 0.70, 0.05, 0.87 },
    ownText = false,
    text = { 0.88, 0.66, 0.98 },
    ownIcon = false,
    icon = { 0.80, 0.21, 0.95 },
    number = { 1, 1, 1 },
    frame = { 0.91, 0.60, 0.42 },
    empty = { 0.07, 0.03, 0.13, 0.95 },
    log = false,
    characters = {},   -- [character id] = true for each character that uses the bar
}

-------------------------------------------------------------------------------
-- State
-------------------------------------------------------------------------------
local sv
local endMs, lengthMs = 0, 0      -- the running countdown
local pendingMs                   -- a possible proc waiting to be confirmed
local lastDisturbMs = -100000     -- last bar swap, gear change, load screen...
local previewUntilMs, previewStartMs = 0, 0
local previewLocked = false
local listening = false
local ticking = false

-- A bar swap switches the 5-piece bonus on, and the game reports that under the
-- same name as a real proc. Anything that lands on yourself this close to a swap
-- is treated as the swap, not a proc.
local DISTURB_MS = 700
local CONFIRM_MS = 300

local RESULT_BEGIN    = ACTION_RESULT_BEGIN or 2200
local RESULT_GAINED   = ACTION_RESULT_EFFECT_GAINED or 2240
local RESULT_DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245
local RESULT_FADED    = ACTION_RESULT_EFFECT_FADED or 2250
local RESULT_ON_CD    = ACTION_RESULT_ABILITY_ON_COOLDOWN or 2080

local function Now() return GetFrameTimeMilliseconds() end

local function Log(text, ...)
    if sv and sv.log and CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage("|cCC55FFPixelPullTimer:|r " .. string.format(text, ...))
    end
end

-------------------------------------------------------------------------------
-- Drawing
-------------------------------------------------------------------------------
local TEXTURE = "PixelPullTimer/textures/pixelpull.dds"
local ART = PPT.atlas
local FILL_WIDTH, FILL_HEIGHT = 121, 10
local STRIPE_PERIOD = 8

local ui = {}

local function SetPiece(control, pieceName, cropLeft, cropWidth)
    local p = ART.pieces[pieceName]
    local left = p[1] + (cropLeft or 0)
    local width = cropWidth or p[3]
    control:SetTextureCoords(left / ART.width, (left + width) / ART.width,
        p[2] / ART.height, (p[2] + p[4]) / ART.height)
end

local function NewPiece(key, level, pieceName)
    local c = WINDOW_MANAGER:CreateControl(NAME .. "_" .. key, ui.window, CT_TEXTURE)
    c:SetDrawLayer(DL_CONTROLS)
    c:SetDrawLevel(level)
    if pieceName then
        c:SetTexture(TEXTURE)
        SetPiece(c, pieceName)
    end
    ui[key] = c
    return c
end

-- x, y, w, h are in bar pixels; the unit turns them into screen size.
local function Place(control, x, y, w, h)
    local u = ui.unit
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT, ui.window, TOPLEFT, x * u, y * u)
    control:SetDimensions(w * u, h * u)
end

local function CreateUI()
    local w = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "_Window")
    ui.window = w
    w:SetDrawTier(DT_HIGH)
    w:SetClampedToScreen(true)
    w:SetMouseEnabled(false)
    w:SetMovable(false)
    w:SetHidden(true)
    -- PC only: while the preview is locked on, the bar can also be dragged.
    w:SetHandler("OnMoveStop", function()
        local cx, cy = w:GetCenter()
        local rx, ry = GuiRoot:GetCenter()
        sv.x, sv.y = zo_round(cx - rx), zo_round(cy - ry)
        PPT.ApplyPosition()
    end)

    NewPiece("empty", 1)
    NewPiece("stripeB", 2, "stripeB")
    NewPiece("stripeA", 3, "stripeA")
    NewPiece("gloss", 4, "gloss")
    NewPiece("frameBlack", 5, "openBlack")
    NewPiece("frameDark", 6, "openDark")
    NewPiece("frameLight", 7, "openLight")
    NewPiece("iconArt", 8, "iconArt")
    NewPiece("iconGlow", 9, "iconGlow")
    NewPiece("iconBorder", 10, "iconBorder")
    NewPiece("title", 11, "nameDC")
    NewPiece("digit1", 12, "d0")
    NewPiece("digit2", 13, "d0")
    NewPiece("ready", 14, "ready")
end

local function Shade(c)
    -- the darker second stripe: same hue, deeper and richer
    local top = math.max(c[1], c[2], c[3], 0.01)
    local out = {}
    for i = 1, 3 do out[i] = zo_clamp(c[i] * (0.9 - 0.65 * (1 - c[i] / top)), 0, 1) end
    return out
end

local function Paler(c)
    return { c[1] + (1 - c[1]) * 0.5, c[2] + (1 - c[2]) * 0.5, c[3] + (1 - c[3]) * 0.5 }
end

local function Tint(control, c, alpha)
    control:SetColor(c[1], c[2], c[3], alpha or c[4] or 1)
end

function PPT.ApplyColours()
    local bar = sv.bar
    local stripe = sv.ownStripe and sv.stripe or Shade(bar)
    local text = sv.ownText and sv.text or Paler(bar)
    local icon = sv.ownIcon and sv.icon or bar
    Tint(ui.stripeA, bar, 1)
    Tint(ui.stripeB, stripe, 1)
    Tint(ui.title, text, 1)
    Tint(ui.iconBorder, icon, 1)
    Tint(ui.iconGlow, icon, 1)
    Tint(ui.digit1, sv.number, 1)
    Tint(ui.digit2, sv.number, 1)
    Tint(ui.ready, sv.number, 1)
    Tint(ui.frameLight, sv.frame, 1)
    ui.frameDark:SetColor(sv.frame[1] * 0.48, sv.frame[2] * 0.25, sv.frame[3] * 0.43, 1)
    Tint(ui.empty, sv.empty)
    ui.window:SetAlpha(sv.opacity / 100)
end

function PPT.ApplyPosition()
    ui.window:ClearAnchors()
    ui.window:SetAnchor(CENTER, GuiRoot, CENTER, sv.x, sv.y)
end

function PPT.ApplyLayout()
    ui.unit = 2.5 * sv.scale / 100
    local iconSpace = sv.showIcon and 31.5 or 0
    local titleSpace = sv.showName and 8.8 or 0
    local iconTop = sv.showIcon and 6 or 0
    local barTop = titleSpace
    if sv.showIcon then barTop = math.max(titleSpace, iconTop) end
    local iconY = barTop + 8 - 14.2
    if iconY < 0 then barTop = barTop - iconY; iconY = 0 end
    local height = math.max(barTop + 16, sv.showIcon and iconY + 28.4 or 0)
    ui.window:SetDimensions((iconSpace + 126) * ui.unit, height * ui.unit)
    ui.barX, ui.barY = iconSpace, barTop

    local frame = sv.showIcon and "open" or "cap"
    for _, part in ipairs({ "Black", "Dark", "Light" }) do
        SetPiece(ui["frame" .. part], frame .. part)
        Place(ui["frame" .. part], iconSpace, barTop, 126, 16)
    end
    ui.fillX = iconSpace + (sv.showIcon and 0 or 3)
    ui.fillWidth = sv.showIcon and FILL_WIDTH + 1 or 120
    Place(ui.empty, ui.fillX, barTop + 3, ui.fillWidth, FILL_HEIGHT)

    for _, key in ipairs({ "iconArt", "iconGlow", "iconBorder" }) do
        Place(ui[key], 0, iconY, 30.3, 28.4)
        ui[key]:SetHidden(not sv.showIcon)
    end

    local titleArt = PPT.sets[sv.set].art
    local p = ART.pieces[titleArt]
    local s = 0.85
    SetPiece(ui.title, titleArt)
    Place(ui.title, iconSpace + 63 - p[3] * s / 2, barTop - 9 * s - 1, p[3] * s, p[4] * s)
    ui.title:SetHidden(not sv.showName)

    p = ART.pieces.ready
    Place(ui.ready, iconSpace + 62 - p[3] / 2, barTop + 3, p[3], p[4])
    ui.lastNumber, ui.lastWidth, ui.lastShift = nil, nil, nil
end

-- part: how much of the bar is filled, 0..1. seconds: number to show, or nil for READY.
local function Draw(part, seconds, now)
    -- whole bar pixels only, so the edge steps instead of sliding
    local width = zo_round(ui.fillWidth * zo_clamp(part, 0, 1))
    local shift = 0
    if sv.movingStripes then shift = STRIPE_PERIOD - 1 - (math.floor(now / 90) % STRIPE_PERIOD) end
    shift = math.min(shift, ART.pieces.stripeA[3] - ui.fillWidth)

    if width ~= ui.lastWidth or shift ~= ui.lastShift then
        ui.lastWidth, ui.lastShift = width, shift
        for _, key in ipairs({ "stripeA", "stripeB", "gloss" }) do
            local c = ui[key]
            c:SetHidden(width < 1)
            if width >= 1 then
                SetPiece(c, key, shift, width)
                Place(c, ui.fillX, ui.barY + 3, width, FILL_HEIGHT)
            end
        end
    end

    local shown = seconds or -1
    if shown ~= ui.lastNumber then
        ui.lastNumber = shown
        ui.ready:SetHidden(seconds ~= nil)
        local on = seconds ~= nil and sv.showNumber
        local two = on and seconds >= 10
        ui.digit1:SetHidden(not on)
        ui.digit2:SetHidden(not two)
        if on then
            local s = 0.95
            local w, h, step = 8 * s, 9 * s, 7 * s
            local total = two and (w + step) or w
            local x, y = ui.barX + 62 - total / 2, ui.barY + 8 - h / 2
            local first = two and math.floor(seconds / 10) % 10 or seconds
            SetPiece(ui.digit1, "d" .. first)
            Place(ui.digit1, x, y, w, h)
            if two then
                SetPiece(ui.digit2, "d" .. (seconds % 10))
                Place(ui.digit2, x + step, y, w, h)
            end
        end
    end
end

-------------------------------------------------------------------------------
-- When to show
-------------------------------------------------------------------------------
local function InPvP()
    return IsPlayerInAvAWorld() or IsActiveWorldBattleground()
        or (IsInJerallPass ~= nil and IsInJerallPass()) or false
end

-- Off on every character until you switch it on for that one.
function PPT.IsOnForCharacter()
    return sv.characters[GetCurrentCharacterId()] == true
end

local function EnabledHere()
    if not PPT.IsOnForCharacter() then return false end
    if InPvP() then return sv.pvp end
    return sv.pve
end

local function OnHud()
    for _, name in ipairs({ "hud", "hudui", "siegeBar", "siegeBarUI" }) do
        if SCENE_MANAGER:IsShowing(name) then return true end
    end
    return false
end

local function CooldownSeconds()
    return sv["cooldown" .. sv.set]
end

local function Previewing(now)
    return previewLocked or now < previewUntilMs
end

local function StopTicking()
    if ticking then
        ticking = false
        EM:UnregisterForUpdate(NAME .. "_Tick")
    end
end

local function Tick()
    local now = Now()
    local preview = Previewing(now)
    local running = now < endMs

    if preview and not (running and OnHud()) then
        local total = CooldownSeconds() * 1000
        local left = total - (now - previewStartMs) % total
        ui.window:SetHidden(false)
        Draw(sv.drain and left / total or 1 - left / total, math.ceil(left / 1000), now)
        return
    end

    local visible = EnabledHere() and OnHud() and (running or sv.showReady)
    ui.window:SetHidden(not visible)
    if visible then
        if running then
            local left = endMs - now
            Draw(sv.drain and left / lengthMs or 1 - left / lengthMs, math.ceil(left / 1000), now)
        else
            Draw(1, nil, now)
        end
    end
    -- nothing left to animate: stop using any frame time
    if not running and not (visible and sv.movingStripes) then StopTicking() end
end

function PPT.Refresh()
    if not ticking then
        ticking = true
        EM:RegisterForUpdate(NAME .. "_Tick", 50, Tick)
    end
    Tick()
end

function PPT.Preview()
    local now = Now()
    if not Previewing(now) then previewStartMs = now end
    previewUntilMs = now + 10000
    PPT.Refresh()
end

function PPT.SetOnForCharacter(on)
    sv.characters[GetCurrentCharacterId()] = on and true or nil
    if on then
        PPT.Apply()
    else
        endMs, pendingMs = 0, nil
        PPT.UpdateListening()
        PPT.SetPreviewLocked(false)
    end
end

function PPT.SetPreviewLocked(on)
    previewLocked = on
    previewUntilMs = 0
    if on then previewStartMs = Now() end
    ui.window:SetMovable(on)
    ui.window:SetMouseEnabled(on)
    PPT.Refresh()
end

function PPT.IsPreviewLocked() return previewLocked end

-- Called after any setting changes.
function PPT.Apply()
    PPT.ApplyLayout()
    PPT.ApplyColours()
    PPT.ApplyPosition()
    PPT.UpdateListening()
    PPT.Preview()
end

function PPT.SetChanged()
    endMs, pendingMs = 0, nil
    PPT.ResetMatches()
    PPT.Apply()
end

-------------------------------------------------------------------------------
-- Spotting the proc
-------------------------------------------------------------------------------
local matches = {}

function PPT.ResetMatches() matches = {} end

local function Clean(name)
    if not name or name == "" then return "" end
    return zo_strlower(zo_strformat("<<1>>", name))
end

local function IsMySet(abilityId, abilityName)
    if matches[abilityId] ~= nil then return matches[abilityId] end
    local set = PPT.sets[sv.set]
    local name = Clean(abilityName)
    if name == "" and abilityId ~= 0 then name = Clean(GetAbilityName(abilityId)) end
    local match = name ~= "" and (name == Clean(set.name)
        or (set.nameAbilityId ~= nil and name == Clean(GetAbilityName(set.nameAbilityId))))
    if abilityId ~= 0 then matches[abilityId] = match end
    return match
end

local function StartCooldown(procMs, why, abilityId)
    pendingMs = nil
    lengthMs = CooldownSeconds() * 1000
    endMs = procMs + lengthMs
    Log("%s proc, timer started (%s, id %d)", PPT.sets[sv.set].name, why, abilityId)
    PPT.Refresh()
end

local function NearDisturbance(ms)
    return math.abs(ms - lastDisturbMs) <= DISTURB_MS
end

local function OnCombatEvent(_, result, isError, abilityName, _, _, _, _, _, targetType,
                             _, _, _, _, _, _, abilityId)
    if isError or result == RESULT_FADED or result == RESULT_ON_CD then return end
    if not IsMySet(abilityId, abilityName) then return end

    local now = Now()
    -- While the set is on cooldown it cannot proc, so nothing may restart the bar.
    if now < endMs then
        Log("ignored, already counting (result %d, id %d)", result, abilityId)
        return
    end

    local onSelf = targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_NONE
    if not onSelf then
        -- the set touched an enemy: always a real proc
        StartCooldown(pendingMs or now, "hit an enemy", abilityId)
        return
    end

    if result ~= RESULT_BEGIN and result ~= RESULT_GAINED and result ~= RESULT_DURATION then return end
    if NearDisturbance(now) then
        Log("ignored, bar swap or gear change (result %d, id %d)", result, abilityId)
        return
    end
    if pendingMs then return end

    -- The swap can be reported just after the effect, so wait a moment before
    -- believing it. The countdown is still measured from the proc itself.
    pendingMs = now
    zo_callLater(function()
        if pendingMs ~= now then return end
        pendingMs = nil
        if Now() < endMs then return end
        if NearDisturbance(now) then
            Log("ignored, bar swap or gear change (id %d)", abilityId)
        else
            StartCooldown(now, "effect placed", abilityId)
        end
    end, CONFIRM_MS)
end

local function Disturbed() lastDisturbMs = Now() end

function PPT.UpdateListening()
    local want = EnabledHere()
    if want == listening then return end
    listening = want
    local id = NAME .. "_Combat"
    if want then
        EM:RegisterForEvent(id, EVENT_COMBAT_EVENT, OnCombatEvent)
        EM:AddFilterForEvent(id, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
            REGISTER_FILTER_IS_ERROR, false)
    else
        EM:UnregisterForEvent(id, EVENT_COMBAT_EVENT)
        pendingMs = nil
    end
end

-------------------------------------------------------------------------------
-- Start-up
-------------------------------------------------------------------------------
local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("PixelPullTimer_SavedVars", 1, nil, PPT.defaults, GetWorldName())
    PPT.sv = sv
    if not PPT.sets[sv.set] then sv.set = "DC" end

    CreateUI()
    PPT.ApplyLayout()
    PPT.ApplyColours()
    PPT.ApplyPosition()

    EM:RegisterForEvent(NAME, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, Disturbed)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ALIVE, Disturbed)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, Disturbed)
    EM:RegisterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Disturbed)
    EM:AddFilterForEvent(NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_WORN,
        REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        Disturbed()
        PPT.UpdateListening()
        PPT.Refresh()
    end)

    for _, name in ipairs({ "hud", "hudui", "siegeBar", "siegeBarUI" }) do
        local scene = SCENE_MANAGER:GetScene(name)
        if scene then scene:RegisterCallback("StateChange", function() PPT.Refresh() end) end
    end

    SLASH_COMMANDS["/pixelpull"] = function(text)
        if text == "reset" then
            sv.x, sv.y = PPT.defaults.x, PPT.defaults.y
            PPT.Apply()
        else
            PPT.SetPreviewLocked(not previewLocked)
        end
    end

    PPT.CreateSettings()
end

EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
