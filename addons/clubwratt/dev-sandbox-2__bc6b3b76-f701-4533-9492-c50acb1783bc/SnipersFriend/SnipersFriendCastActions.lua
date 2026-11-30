-- SnipersFriendCastActions.lua: ground-cast experiment (dev sandbox): verdict, aim pin, log.
--
-- What the game tells an add-on about a ground-placed ability (Elemental Explosion):
--   IsPlayerGroundTargeting() / GetGroundTargetingError()   its verdict for the spot aimed at
--   EVENT_ENTER_GROUND_TARGET_MODE / EVENT_CANCEL_GROUND_TARGET_MODE
--   EVENT_ACTION_SLOT_ABILITY_USED                          which slot was cast
-- and nothing about WHERE that spot is: no hit point, no raycast, no depth query.
--
-- Three things are built on that:
--   verdict  The engine's verdict as text under the dot (CLEAR / OUT OF RANGE / NO LINE OF
--            SIGHT). Live while the game's own two-press placement is up; with quick cast the
--            engine holds the verdict only around the press, so it is kept on screen for holdMs
--            when it falls next to a ground cast.
--   pin      At the cast the aim ray is frozen in the world: markers from PIN_START_M out to the
--            ability's range, depth-tested, so geometry hides the ones behind the surface aimed
--            at. Seen from where the cast was made they stack into one icon on the aimed spot;
--            once the camera moves they stay put and trail back toward the caster. The first
--            marker is the end of range: visible means the aim ran past the range.
--            The pin marks the spot AIMED at. Where the engine moves a cast it refuses, the pin
--            does not follow; the verdict colours it instead.
--   log      Every engine fact above, one line per event, to LibConsoleLogger (never to chat).

local SnipersFriend = SnipersFriend
local Utils = SnipersFriend.CastUtils
local CU = SnipersFriend.CameraUtils
local SlashUtils = SnipersFriend.SlashUtils

local CastActions = {}

local NS = "SnipersFriendCast"
local LABEL_NAME = "SnipersFriendCastLabel"
local TOPLEVEL_NAME = "SnipersFriendCastTL"
local PROBE_NAME = "SnipersFriendCastCamera"
local MARKER_NAME = "SnipersFriendCastMarker"
local TRAIL_TEXTURE = "SnipersFriend/textures/pin_dot.dds"
local END_TEXTURE = "SnipersFriend/textures/pin_end.dds"
local MAX_MARKERS = 48
local MAX_RAY_M = 120
local PIN_START_M = 3       -- nearest marker: horizontal metres from the player
local PREVIEW_MS = 150      -- targeting held this long is the game's two-press placement
local PAIR_MS = 400         -- a verdict and a ground cast this close in time belong together
local LABEL_OFFSET_Y = 30
local RETICLE_SAMPLES = 4   -- reticle-unit positions logged per reaction, per UI load
local FREE_NOTES = 8        -- targeting observations logged whatever they sit next to, per UI load
local HELD_NOTES = 4        -- observations held for the next ground cast
local NOTE_ERRS = 6         -- verdict changes kept per targeting window
local COLORS = {
    ok = { 0.35, 1, 0.35 },
    range = { 1, 0.2, 0.2 },
    los = { 1, 0.6, 0.1 },
    other = { 0.7, 0.7, 0.7 },
    none = { 1, 1, 1 },
}

---@return SnipersFriendCastSettings
local function Settings() return SnipersFriend.state.savedVars.cast end
---@return SnipersFriendCastState
local function C() return SnipersFriend.state.cast end
---@return number
local function Now() return GetGameTimeMilliseconds() end

---One line into LibConsoleLogger's buffer, stamped with the game clock.
---@param fmt string
---@param ... any
local function Log(fmt, ...)
    if not Settings().log then return end
    SlashUtils.Buffer("cast t=%.3f " .. fmt, Now() / 1000, ...)
end

---@param err integer|nil
---@return string
local function ErrText(err)
    if err == nil then return "nil" end
    return string.format("%d \"%s\"", err, zo_strformat(GetString("SI_ACTIONRESULT", err) or ""))
end

---@param now number
---@return boolean
local function NearGroundCast(now)
    local at = C().groundUseAt
    return at ~= nil and now - at <= PAIR_MS
end

---An observation that matters only next to a ground cast (the engine may flag ground targeting
---around casts that place nothing, and refuses casts all through a fight). Logged at once when
---a ground cast was just made; otherwise held, the latest few, until a ground cast follows.
---`free` observations are also logged regardless for the first few of a UI load, to show the
---pattern away from ground casts.
---@param now number
---@param free boolean
---@param fmt string
---@param ... any
local function Note(now, free, fmt, ...)
    local c = C()
    local text = string.format(fmt, ...)
    if NearGroundCast(now) then
        Log("%s", text)
    elseif free and c.freeNotes < FREE_NOTES then
        c.freeNotes = c.freeNotes + 1
        Log("%s", text)
    else
        local held = c.heldNotes
        if #held >= HELD_NOTES then
            table.remove(held, 1)
            c.notesDropped = c.notesDropped + 1
        end
        held[#held + 1] = { text = text, at = now }
    end
end

---A ground cast was made: the observations held from just before it belong to it.
---@param now number
local function FlushHeldNotes(now)
    local c = C()
    for _, note in ipairs(c.heldNotes) do
        if now - note.at <= PAIR_MS then
            Log("%d ms earlier: %s", now - note.at, note.text)
        else
            c.notesDropped = c.notesDropped + 1
        end
    end
    if c.notesDropped > 0 then Log("%d observations away from any ground cast, not logged", c.notesDropped) end
    c.heldNotes, c.notesDropped = {}, 0
end

-- ---------------------------------------------------------------- ability in a slot

---What sits in an action slot, as far as a ground cast cares.
---@param slot integer
---@return SnipersFriendCastAbility
local function AbilityInSlot(slot)
    local slotType = GetSlotType(slot)
    local boundId = GetSlotBoundId(slot)
    local ability = { slot = slot, slotType = slotType, boundId = boundId, ground = false }
    if slotType == ACTION_TYPE_CRAFTED_ABILITY then
        -- a scribed skill's slot holds its crafted-ability id; the ability id is behind it
        ability.abilityId = GetAbilityIdForCraftedAbilityId(boundId)
    elseif slotType == ACTION_TYPE_ABILITY then
        ability.abilityId = boundId
    end
    local id = ability.abilityId
    if not (id and id > 0) then return ability end
    ability.name = GetAbilityName(id, "player")
    ability.target = GetAbilityTargetDescription(id, nil, "player")
    local _, maxCM = GetAbilityRange(id, nil, "player")
    ability.maxRangeM = maxCM and maxCM / 100 or nil
    local radiusCM = GetAbilityRadius(id, nil, "player")
    ability.radiusM = radiusCM and radiusCM / 100 or nil
    local _, castMs = GetAbilityCastInfo(id, nil, "player")
    ability.castMs = castMs
    local areaLabel = SI_ABILITY_TOOLTIP_TARGET_TYPE_AREA and GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_AREA) or nil
    ability.ground = Utils.IsGroundAbility(ability.target, GetString(SI_ABILITY_TOOLTIP_TARGET_TYPE_GROUND), areaLabel, ability.maxRangeM)
    return ability
end

-- ---------------------------------------------------------------- controls

local function EnsureLabel()
    local c = C()
    if c.label then return end
    local container = _G["ZO_ReticleContainer"]
    if not container then return end
    local label = _G[LABEL_NAME] or WINDOW_MANAGER:CreateControl(LABEL_NAME, container, CT_LABEL)
    label:SetFont("ZoFontGamepad27")
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(2)
    label:ClearAnchors()
    label:SetAnchor(TOP, container, CENTER, 0, LABEL_OFFSET_Y)
    label:SetHidden(true)
    c.label = label
end

local function EnsureMarkers()
    local c = C()
    if c.probe then return end
    -- as CrutchAlerts' drawing layer: a full-screen top-level control, background layer, low tier
    local tl = _G[TOPLEVEL_NAME] or WINDOW_MANAGER:CreateTopLevelWindow(TOPLEVEL_NAME)
    tl:SetAnchorFill(GuiRoot)
    tl:SetDrawLayer(DL_BACKGROUND)
    tl:SetDrawTier(DT_LOW)
    tl:SetDrawLevel(0)
    local probe = _G[PROBE_NAME] or WINDOW_MANAGER:CreateControl(PROBE_NAME, tl, CT_CONTROL)
    if not probe:Has3DRenderSpace() then probe:Create3DRenderSpace() end
    for i = 1, MAX_MARKERS do
        local name = MARKER_NAME .. i
        local marker = _G[name] or WINDOW_MANAGER:CreateControl(name, tl, CT_TEXTURE)
        if not marker:Has3DRenderSpace() then marker:Create3DRenderSpace() end
        marker:SetTexture(i == 1 and END_TEXTURE or TRAIL_TEXTURE)
        marker:SetHidden(true)
        c.markers[i] = marker
    end
    c.probe = probe
end

local function ApplyStyle()
    local depth = Settings().pinDepthTest
    for _, marker in ipairs(C().markers) do
        marker:Set3DRenderSpaceUsesDepthBuffer(depth)
    end
end

-- ---------------------------------------------------------------- verdict

---Keep the verdict on screen for holdMs from now.
---@param now number
local function Hold(now)
    C().holdUntil = now + Settings().holdMs
end

---The verdict in hand is the engine's answer for what is being aimed at around `now`.
---@param now number
---@return boolean
local function VerdictIsCurrent(now)
    local c = C()
    if c.verdict == nil then return false end
    if c.targeting then return true end
    if c.targetingEndedAt and now - c.targetingEndedAt <= PAIR_MS then return true end
    return now - c.verdictAt <= PAIR_MS
end

---@param err integer|nil
---@param now number
local function RecordVerdict(err, now)
    local c = C()
    c.verdict, c.verdictErr, c.verdictAt = Utils.Classify(err), err, now
    if c.groundUseAt and now - c.groundUseAt <= PAIR_MS then
        Hold(now)
        if c.pin then c.pin.verdict = c.verdict end
    end
end

---@param now number
local function PollTargeting(now)
    local c = C()
    local targeting = IsPlayerGroundTargeting() == true
    local err = nil
    if targeting then err = GetGroundTargetingError() end
    if targeting and not c.targeting then
        c.targeting, c.targetingSince, c.err = true, now, err
        c.windowErrs, c.windowChanges = { ErrText(err) }, 0
        RecordVerdict(err, now)
    elseif targeting and err ~= c.err then
        c.err, c.windowChanges = err, c.windowChanges + 1
        if #c.windowErrs < NOTE_ERRS then c.windowErrs[#c.windowErrs + 1] = ErrText(err) end
        RecordVerdict(err, now)
    elseif c.targeting and not targeting then
        local heldMs = now - c.targetingSince
        local text = string.format("gt window %d ms, verdicts: %s%s", heldMs, table.concat(c.windowErrs, " -> "),
            c.windowChanges >= NOTE_ERRS and string.format(" ... (%d changes)", c.windowChanges) or "")
        if heldMs >= PREVIEW_MS then Log("%s", text) else Note(now, true, "%s", text) end
        c.targeting, c.err, c.targetingEndedAt = false, nil, now
        -- placement left without a cast: the verdict has nothing left to describe
        if not NearGroundCast(now) then c.holdUntil = 0 end
    end
    if targeting and now - c.targetingSince >= PREVIEW_MS then Hold(now) end
end

---@param now number
local function UpdateLabel(now)
    local c = C()
    local label = c.label
    if not label then return end
    local show = Settings().verdict and c.verdict ~= nil and now <= c.holdUntil
    if not show then
        if c.labelShown then
            label:SetHidden(true)
            c.labelShown = false
        end
        return
    end
    if c.labelShown and c.labelVerdictAt == c.verdictAt then return end
    local engineText = c.verdictErr and zo_strformat(GetString("SI_ACTIONRESULT", c.verdictErr) or "") or nil
    local col = COLORS[c.verdict]
    label:SetText(Utils.VerdictText(c.verdict, engineText))
    label:SetColor(col[1], col[2], col[3], 1)
    label:SetHidden(false)
    c.labelShown, c.labelVerdictAt = true, c.verdictAt
end

-- ---------------------------------------------------------------- pin

local function HidePin()
    local c = C()
    for _, marker in ipairs(c.markers) do marker:SetHidden(true) end
    c.pin = nil
end

---Freeze the aim ray of this instant in the world, as marker positions in world centimetres
---(the render space's origin moves with the player; world positions do not).
---@param ability SnipersFriendCastAbility
---@param now number
local function StartPin(ability, now)
    local c, s = C(), Settings()
    if not (s.pin and c.canPin and ability.maxRangeM and ability.maxRangeM > 0) then return end
    HidePin() -- a pin still up from the cast before
    Set3DRenderSpaceToCurrentCamera(PROBE_NAME)
    local cx, cy, cz = c.probe:Get3DRenderSpaceOrigin()
    local fx, fy, fz = GetCameraForward(SPACE_WORLD)
    local qx, qy, qz = c.probe:Get3DRenderSpaceForward()
    local _, wx, wy, wz = GetUnitRawWorldPosition("player")
    local px, py, pz = WorldPositionToGuiRender3DPosition(wx, wy, wz)
    -- the view ray leaves the camera toward the scene; in third person the character is in it
    local toPlayer = (px - cx) * fx + (py + 1.5 - cy) * fy + (pz - cz) * fz
    local flipped = toPlayer < -1
    if flipped then fx, fy, fz = -fx, -fy, -fz end

    local startLen = Utils.RayLengthAtHorizontal(cx, cy, cz, fx, fy, fz, px, pz, PIN_START_M, MAX_RAY_M)
    local endLen, capped = Utils.RayLengthAtHorizontal(cx, cy, cz, fx, fy, fz, px, pz, ability.maxRangeM, MAX_RAY_M)
    local lens = Utils.PinRayLengths(startLen, endLen, s.pinStepM, MAX_MARKERS)
    local points = {}
    for i, t in ipairs(lens) do
        local x, y, z = GuiRender3DPositionToWorldPosition(cx + fx * t, cy + fy * t, cz + fz * t)
        points[i] = { x, y, z }
    end
    c.pin = {
        untilMs = now + s.pinSeconds * 1000,
        points = points,
        verdict = VerdictIsCurrent(now) and c.verdict or nil,
    }
    Log("pin cam=%s fwd=%s%s%s player=%s ray %.1f..%.1f m%s markers=%d verdict=%s", Utils.Vec(cx, cy, cz), Utils.Vec(fx, fy, fz),
        flipped and " (flipped)" or "", c.casts == 1 and (" probeFwd=" .. Utils.Vec(qx, qy, qz)) or "", Utils.Vec(px, py, pz),
        startLen, endLen, capped and " (capped)" or "", #points, tostring(c.pin.verdict))
end

---Markers stay where they were frozen; each frame they turn to the camera and keep their size
---on screen.
---@param now number
local function UpdatePin(now)
    local c, s = C(), Settings()
    local pin = c.pin
    if not pin then return end
    if now > pin.untilMs or not s.pin then
        HidePin()
        return
    end
    local probe = c.probe
    Set3DRenderSpaceToCurrentCamera(PROBE_NAME)
    local cx, cy, cz = probe:Get3DRenderSpaceOrigin()
    local fx, fy, fz = probe:Get3DRenderSpaceForward()
    local rx, ry, rz = probe:Get3DRenderSpaceRight()
    local ux, uy, uz = probe:Get3DRenderSpaceUp()
    local col = COLORS[pin.verdict or "none"]
    local count = #pin.points
    for i = 1, count do
        local p, marker = pin.points[i], c.markers[i]
        local x, y, z = WorldPositionToGuiRender3DPosition(p[1], p[2], p[3])
        local dist = math.sqrt((x - cx) ^ 2 + (y - cy) ^ 2 + (z - cz) ^ 2)
        local size = Utils.ScreenConstantSize(i == 1 and s.pinEndSizeM or s.pinSizeM, dist)
        marker:Set3DRenderSpaceOrigin(x, y, z)
        marker:Set3DLocalDimensions(size, size)
        marker:Set3DRenderSpaceForward(fx, fy, fz)
        marker:Set3DRenderSpaceRight(rx, ry, rz)
        marker:Set3DRenderSpaceUp(ux, uy, uz)
        marker:SetDrawLevel(-math.floor(dist * dist * 100)) -- nearer draws over farther
        -- the end of range is solid; the trail fades toward the caster
        local alpha = i == 1 and 1 or (0.9 - 0.55 * (i - 2) / math.max(1, count - 2))
        marker:SetColor(col[1], col[2], col[3], alpha)
        marker:SetHidden(false)
    end
end

-- ---------------------------------------------------------------- events

---@param slot integer
local function OnAbilityUsed(slot)
    if not Settings().enabled then return end
    local c, now = C(), Now()
    local a = AbilityInSlot(slot)
    -- how each slot's content was read, once; after that a ground cast is a short line and
    -- anything else is none
    local seenKey = slot .. ":" .. tostring(a.boundId)
    if not c.slotsSeen[seenKey] then
        c.slotsSeen[seenKey] = true
        Log("slot %d holds type=%s bound=%s ability=%s \"%s\" target=\"%s\" range=%s radius=%s cast=%s ms ground=%s",
            slot, tostring(a.slotType), tostring(a.boundId), tostring(a.abilityId), tostring(a.name), tostring(a.target),
            a.maxRangeM and string.format("%.1f m", a.maxRangeM) or "?", a.radiusM and string.format("%.1f m", a.radiusM) or "?",
            tostring(a.castMs), tostring(a.ground))
    end
    if a.ground then
        local err = nil
        if c.canVerdict then err = GetGroundTargetingError() end
        Log("ground cast slot=%d \"%s\" targeting=%s err=%s", slot, tostring(a.name), tostring(c.targeting), ErrText(err))
    end
    if not a.ground then return end
    c.groundUseAt, c.ability, c.casts = now, a, c.casts + 1
    FlushHeldNotes(now)
    if VerdictIsCurrent(now) then Hold(now) end
    StartPin(a, now)
end

local function OnEnterGroundTargetMode()
    if not (Settings().enabled and C().canVerdict) then return end
    Note(Now(), true, "gt enter-event targeting=%s err=%s", tostring(IsPlayerGroundTargeting() == true), ErrText(GetGroundTargetingError()))
end

local function OnCancelGroundTargetMode()
    if not Settings().enabled then return end
    Note(Now(), true, "gt cancel-event")
end

---A cast the engine refused (EVENT_COMBAT_EVENT, errors only).
---@param result integer
---@param abilityName string
---@param abilityId integer
local function OnCombatError(result, abilityName, abilityId)
    if not Settings().enabled then return end
    Note(Now(), false, "refused result=%s ability=%s \"%s\"", ErrText(result), tostring(abilityId), tostring(abilityName))
end

---Does the engine give the position of the unit under the reticle? A few samples settle it.
local function OnReticleTargetChanged()
    local c = C()
    if not (Settings().enabled and c.canPin and DoesUnitExist("reticleover")) then return end
    local reaction = GetUnitReaction("reticleover")
    local seen = c.reticleSamples[reaction] or 0
    if seen >= RETICLE_SAMPLES then return end
    c.reticleSamples[reaction] = seen + 1
    local zone, x, y, z = GetUnitRawWorldPosition("reticleover")
    local _, px, py, pz = GetUnitRawWorldPosition("player")
    x, y, z = x or 0, y or 0, z or 0
    local distM = math.sqrt((x - px) ^ 2 + (y - py) ^ 2 + (z - pz) ^ 2) / 100
    Log("reticle unit \"%s\" reaction=%s zone=%s pos=%d,%d,%d player=%d,%d,%d dist=%.1f m", tostring(GetUnitName("reticleover")),
        tostring(reaction), tostring(zone), x, y, z, px, py, pz, distM)
end

local function OnUpdate()
    local c = C()
    if not Settings().enabled then
        if c.labelShown and c.label then
            c.label:SetHidden(true)
            c.labelShown = false
        end
        if c.pin then HidePin() end
        return
    end
    local now = Now()
    if c.canVerdict then
        PollTargeting(now)
        UpdateLabel(now)
    end
    UpdatePin(now)
end

-- ---------------------------------------------------------------- lifecycle

---@param names string[]
---@return boolean
local function AllCallable(names)
    for _, name in ipairs(names) do
        if not CU.IsCallable(name) then return false end
    end
    return true
end

---The two game settings that decide when the engine's verdict exists.
---@return string
local function GameSettingsText()
    if not (CU.IsCallable("GetSetting") and SETTING_TYPE_COMBAT and COMBAT_SETTING_QUICK_CAST_GROUND_ABILITIES) then return "game settings unreadable" end
    local quick = tonumber(GetSetting(SETTING_TYPE_COMBAT, COMBAT_SETTING_QUICK_CAST_GROUND_ABILITIES))
    local names = {
        [QUICK_CAST_GROUND_ABILITIES_CHOICE_ON or -1] = "on",
        [QUICK_CAST_GROUND_ABILITIES_CHOICE_AUTOMATIC or -2] = "automatic",
        [QUICK_CAST_GROUND_ABILITIES_CHOICE_OFF or -3] = "off",
    }
    local clamp = COMBAT_SETTING_CLAMP_GROUND_TARGET_ENABLED and GetSetting(SETTING_TYPE_COMBAT, COMBAT_SETTING_CLAMP_GROUND_TARGET_ENABLED) or "?"
    return string.format("quickCast=%s (%s) rangeLock=%s", tostring(quick), names[quick] or "?", tostring(clamp))
end

function CastActions.Refresh()
    ApplyStyle()
end

---@return boolean
function CastActions.Initialize()
    local c = C()
    if c.ready then return true end
    c.canVerdict = AllCallable({ "IsPlayerGroundTargeting", "GetGroundTargetingError" })
    c.canPin = AllCallable({ "Set3DRenderSpaceToCurrentCamera", "GetCameraForward", "GetUnitRawWorldPosition", "WorldPositionToGuiRender3DPosition", "GuiRender3DPositionToWorldPosition" }) and SPACE_WORLD ~= nil
    EnsureLabel()
    if c.canPin then
        EnsureMarkers()
        ApplyStyle()
    end
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot) OnAbilityUsed(slot) end)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_ENTER_GROUND_TARGET_MODE, OnEnterGroundTargetMode)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_CANCEL_GROUND_TARGET_MODE, OnCancelGroundTargetMode)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_RETICLE_TARGET_CHANGED, OnReticleTargetChanged)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_COMBAT_EVENT, function(_, result, _isError, abilityName, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
        OnCombatError(result, abilityName, abilityId)
    end)
    EVENT_MANAGER:AddFilterForEvent(NS, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, true)
    EVENT_MANAGER:RegisterForUpdate(NS, 0, OnUpdate)
    c.ready = true
    Log("init v%s verdict=%s pin=%s %s", SnipersFriend.version, tostring(c.canVerdict), tostring(c.canPin), GameSettingsText())
    return true
end

---@return string[]
function CastActions.StatusLines()
    local c, s = C(), Settings()
    local lines = {
        string.format("ground cast: %s | verdict text %s (%s) | aim pin %s (%s), %d s, walls hide it %s | log %s",
            s.enabled and "on" or "off", s.verdict and "on" or "off", c.canVerdict and "available" or "unavailable",
            s.pin and "on" or "off", c.canPin and "available" or "unavailable", s.pinSeconds, s.pinDepthTest and "on" or "off", s.log and "on" or "off"),
        "  " .. GameSettingsText(),
        string.format("  ground casts seen: %d, last verdict: %s", c.casts, c.verdict and (c.verdict .. " " .. ErrText(c.verdictErr)) or "none"),
    }
    local a = c.ability
    if a then
        lines[#lines + 1] = string.format("  last ground cast: slot %d \"%s\" range %s", a.slot, tostring(a.name), a.maxRangeM and string.format("%.0f m", a.maxRangeM) or "?")
    end
    return lines
end

SnipersFriend.CastActions = CastActions
