local L = RaidTools.L
local ZO_SavedVars = RaidTools.SavedVars
local LibAddonMenu2 = LibAddonMenu2 and RaidTools.LAM("DarkMark")
local EVENT_MANAGER = RaidTools.Events("DarkMark", "DarkMark")
local NAME = "DarkMark"
local RADIUS = 10      -- ring radius, metres
local DEBOUNCE = 8     -- one proc fires several events; the set cooldown is longer than this
-- LibGroupBroadcast protocol ids: the block 380-389 belongs to .Ebosh Raid Tools
-- https://wiki.esoui.com/LibGroupBroadcast_IDs
local PROTOCOL_ID = 382
local STREAK_PROTOCOL_ID = 383
local NEGATE_PROTOCOL_ID = 384
-- Negate Magic and both morphs; names in the client language are added on load
local NEGATE_NAMES = { "negate magic", "suppression field", "absorption field" }
local NEGATE_IDS = { 27706, 28341, 28348 }
local SILENCE_IDS = { 47158, 51894 } -- silence from an enemy negate (ids as in BlockPooky)
local COMBO_DISTANCE = 500 -- cm: Convergence this close to the owner's negate is a combo
local LANE_WIDTH, LANE_LENGTH = 4, 15 -- Streak corridor, metres
local NAMES = { "dark convergence", "темное слияние", "тёмное слияние" }
local CONVERGENCE_SET, CONVERGENCE_PIECES = 616, 5
local BODY_SLOTS = { EQUIP_SLOT_HEAD, EQUIP_SLOT_NECK, EQUIP_SLOT_CHEST, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_HAND, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 }

-- Look of the Convergence mark. scale: how much the picture is enlarged so that its circle is RADIUS wide.
local OWN, PILLAR = "dEboshRaidTools/Modules/DarkMark/", "dEboshRaidTools/Modules/CrownPillar/"
local BORDERS = {
    { "ring", "Тонкое кольцо с точкой (как раньше)", OWN .. "ring.dds", 1 },
    { "bold", "Толстое чёткое кольцо", OWN .. "ring_bold.dds", 1 },
    { "double", "Двойное кольцо", OWN .. "ring_double.dds", 1 },
    { "dash", "Пунктирное кольцо", OWN .. "ring_dash.dds", 1 },
    { "dots", "Кольцо с точками", PILLAR .. "aura_ring.dds", 1.11 },
    { "rune", "Руна", PILLAR .. "rune.dds", 1.25 },
    { "target", "Прицел", PILLAR .. "target.dds", 1.65 },
}
local FILLS = {
    { "solid", "Сплошная", OWN .. "fill_solid.dds", 1 },
    { "edge", "Ярче к краю", OWN .. "fill_edge.dds", 1 },
    { "stripes", "Полосы", OWN .. "fill_stripes.dds", 1 },
    { "waves", "Круги", OWN .. "fill_waves.dds", 1 },
}
-- the third value is the height of one tile in metres; without it one picture is stretched over the beam
local BEAMS = {
    { "classic", "Мягкий столбик (как раньше)", OWN .. "beam.dds" },
    { "laser", "Лазер", PILLAR .. "laser.dds", 2.5 },
    { "neon", "Неон", PILLAR .. "neon.dds", 2.5 },
    { "soft", "Мягкое свечение", PILLAR .. "soft.dds", 2.5 },
    { "arrows", "Стрелки", PILLAR .. "arrows.dds", 2 },
    { "rings", "Кольца", PILLAR .. "rings.dds", 2 },
    { "bolt", "Молния", PILLAR .. "bolt.dds", 4 },
    { "fire", "Пламя", PILLAR .. "fire.dds", 3 },
}
local LOOK = { -- the mark as it was before styles appeared
    border = true, borderStyle = "ring", borderOpacity = 1, borderOwn = false, borderColor = { 1, 0.1, 0.1 },
    fill = false, fillStyle = "solid", fillOpacity = 0.3, fillOwn = false, fillColor = { 1, 0.1, 0.1 },
    beam = true, beamStyle = "classic", beamOpacity = 1, beamOwn = false, beamColor = { 1, 0.1, 0.1 },
    beamHeight = 5, beamWidth = 1, pulse = 0, spin = 0,
}
local RED = { 1, 0.1, 0.1 }
local LOOKS = {
    { "Классика", {} },
    { "Красный лазер", { borderStyle = "bold", borderOwn = true, borderColor = RED, fill = true, fillOpacity = 0.25,
        fillOwn = true, fillColor = RED, beamStyle = "laser", beamOwn = true, beamColor = RED,
        beamHeight = 30, beamWidth = 1, pulse = 0.2 } },
    { "Лазер в цвет метки", { borderStyle = "bold", fill = true, fillOpacity = 0.25, beamStyle = "laser", beamHeight = 30 } },
    { "Чёткая зона", { borderStyle = "bold", fill = true, fillOpacity = 0.4, beam = false } },
    { "Только граница", { borderStyle = "bold", beam = false } },
    { "Опасная зона", { borderStyle = "bold", fill = true, fillStyle = "stripes", fillOpacity = 0.45, beamStyle = "arrows",
        beamHeight = 10, beamWidth = 1.6 } },
    { "Воронка", { borderStyle = "double", fill = true, fillStyle = "waves", fillOpacity = 0.4, beamStyle = "rings",
        beamHeight = 12, beamWidth = 2 } },
    { "Неоновый маяк", { borderStyle = "dash", spin = 0.3, fill = true, fillStyle = "edge", fillOpacity = 0.35,
        beamStyle = "neon", beamHeight = 25, beamWidth = 1.4 } },
    { "Руна", { borderStyle = "rune", spin = 0.3, fill = true, fillStyle = "edge", fillOpacity = 0.3, beamStyle = "soft",
        beamHeight = 15, beamWidth = 1.6 } },
}
local CUSTOM_LOOK = "Своя настройка"

local function copyValue(v)
    if type(v) ~= "table" then return v end
    return { v[1], v[2], v[3] }
end
local function byKey(list, key)
    for _, entry in ipairs(list) do if entry[1] == key then return entry end end
    return list[1]
end
local ringLook = { preset = "Классика" }
for k, v in pairs(LOOK) do ringLook[k] = copyValue(v) end

local warnWindow, warnLabel, warnFragment, warnUntil = nil, nil, nil, 0
local unlocked = false -- the warning can be dragged with the mouse; not saved
local window, camera, protocol, streakProtocol, negateProtocol, sv
local binding -- "streak" or "negate" while waiting for the key press
local defaults = {
    duration = 5, opacity = 1, beam = true,
    showOwn = true, showGroup = true, chat = true,
    own = { 0.7, 0.2, 1 }, group = { 1, 0.55, 0.1 },
    streak = true, streakDuration = 3, streakColor = { 0.1, 0.85, 1 },
    streakId = 0, -- set with /dm bind
    early = true, procCooldown = 25, procIds = {},
    beetleLane = true,
    behind = false, -- personal: marks are hidden by world objects and drawn under the interface
    previewSelf = true, -- while I wear the crown, draw what the group sees
    previewCloseOnStreak = true, -- hide the corridor once the leader has streaked
    previewColor = { 1, 0.2, 0.8 }, previewOpacity = 1,
    -- these are used by the whole group while I wear the crown
    previewLead = 1, previewStep = 0.1, previewTail = 0, previewVolley = 4,
    previewLength = 15, previewWidth = 4,
    previewFirstOnly = 0, -- what tail is counted from: 0 last caster's hit, 1 first caster's
    negate = true, negateColor = { 0.2, 1, 0.3 }, negateId = 0,
    negateSeconds = 12, -- how long my own negate marker is drawn
    groupNegate = true, groupNegateColor = { 0.75, 1, 0.2 },
    groupNegateSeconds = 12, -- how long an ally's negate marker is drawn
    showGroupStreak = true, combo = true,
    enemy = true, enemyText = "NEGATE", enemySize = 80, enemyColor = { 1, 0.05, 0.05 },
    enemyX = 0, enemyY = -200, enemyBlink = true, enemySound = true,
    ringFlicker = true, negateFlicker = true, -- groupNegateFlicker is added in onLoaded
    ringLook = ringLook,
}
local markers = {} -- owner -> marker
local free = { ring = {}, lane = {}, negate = {}, preview = {} }
local isProc = {}  -- abilityId -> bool
local aim          -- point of the last own cast
local lastProc, running, scanning = 0, false, false
local earlyReady = 0 -- when the ring may be sent on cast again
-- casts that are expected to proc the set; others are added with /dm bind proc
local TRIGGER_NAMES = { "liquid lightning", "жидкая молния" }
local seen = {}
local sent, received = 0, 0
local shareError = "LibGroupBroadcast не установлен или выключен"

local function now() return GetGameTimeSeconds() end
local crown, CROWN, toggleHeading, onLeaderStreak -- defined with the preview below

---------------------------------------------------------------- position
local function ownPosition()
    local _, x, y, z = GetUnitRawWorldPosition("player")
    return x, y, z -- centimetres, y is up
end

-- Where the reticle meets the ground (taken as flat at the player's feet),
-- no farther than maxRange metres. An estimate: the game gives no exact point.
local function aimPoint(maxRange)
    local x, y, z = ownPosition()
    Set3DRenderSpaceToCurrentCamera(camera:GetName())
    local cx, cy, cz = camera:Get3DRenderSpaceOrigin()
    local fx, fy, fz = camera:Get3DRenderSpaceForward()
    local px, py, pz = RaidTools.ToRender(x, y, z)

    local dx, dz
    if fy < -0.01 then
        local t = (py - cy) / fy
        dx, dz = cx + fx * t - px, cz + fz * t - pz
    else
        local flat = math.max(0.001, math.sqrt(fx * fx + fz * fz))
        dx, dz = fx / flat * maxRange, fz / flat * maxRange
    end
    local length = math.sqrt(dx * dx + dz * dz)
    if length > maxRange then
        dx, dz = dx * maxRange / length, dz * maxRange / length
    end
    return { x = x + dx * 100, y = y, z = z + dz * 100 }
end

local function onAbilityUsed(_, slot)
    local _, maxRange = GetAbilityRange(GetSlotBoundId(slot))
    if not maxRange or maxRange == 0 then -- around the caster
        local x, y, z = ownPosition()
        aim = { x = x, y = y, z = z, time = now() }
    else
        aim = aimPoint(maxRange / 100)
        aim.time = now()
    end
end

---------------------------------------------------------------- drawing
local drawn = {} -- every 3D control with its original draw order

-- personal: let world objects and the interface cover the marks
local function applyBehind(control)
    local d = drawn[control]
    control:SetDrawLayer(sv.behind and DL_BACKGROUND or d.layer)
    control:SetDrawTier(sv.behind and DT_LOW or d.tier)
    if d.depth then control:Set3DRenderSpaceUsesDepthBuffer(sv.behind) end
end

local function register(control, depth)
    drawn[control] = { layer = control:GetDrawLayer(), tier = control:GetDrawTier(), depth = depth }
    applyBehind(control)
end

local function texture(file, width, height)
    local control = WINDOW_MANAGER:CreateControl(nil, window, CT_TEXTURE)
    control:SetTexture("dEboshRaidTools/Modules/DarkMark/" .. file)
    control:Create3DRenderSpace()
    control:Set3DLocalDimensions(width, height)
    register(control, true)
    return control
end

local function setHidden(m, hidden)
    if m.kind == "ring" then
        local look = sv.ringLook
        m.ground:SetHidden(hidden or not look.border)
        m.fill:SetHidden(hidden or not look.fill)
        for i, tile in ipairs(m.tiles) do
            tile:SetHidden(hidden or i > m.tileCount or not (sv.beam and look.beam))
        end
        return
    end
    m.ground:SetHidden(hidden)
    if m.beam then m.beam:SetHidden(hidden or not sv.beam) end
end

-- textures, sizes and colours of a Convergence mark
local function styleRing(m)
    local look = sv.ringLook
    local color = m.mine and sv.own or sv.group
    local border, fill, beam = byKey(BORDERS, look.borderStyle), byKey(FILLS, look.fillStyle), byKey(BEAMS, look.beamStyle)

    local c = look.borderOwn and look.borderColor or color
    m.ground:SetTexture(border[3])
    m.ground:Set3DLocalDimensions(RADIUS * 2 * border[4], RADIUS * 2 * border[4])
    m.ground:SetColor(c[1], c[2], c[3], 1)
    c = look.fillOwn and look.fillColor or color
    m.fill:SetTexture(fill[3])
    m.fill:SetColor(c[1], c[2], c[3], 1)

    c = look.beamOwn and look.beamColor or color
    local height = math.max(1, look.beamHeight)
    m.tileCount = beam[4] and math.max(1, math.min(30, math.ceil(height / beam[4]))) or 1
    m.tileHeight = height / m.tileCount
    m.fading = beam[4] ~= nil -- the old picture already fades upwards by itself
    for i = 1, m.tileCount do
        local tile = m.tiles[i]
        if not tile then
            tile = texture("beam.dds", 1, 1)
            m.tiles[i] = tile
        end
        tile:SetTexture(beam[3])
        tile:Set3DLocalDimensions(look.beamWidth, m.tileHeight)
        tile:SetColor(c[1], c[2], c[3], 1)
    end
end

local function drawRing(m, x, y, z, heading, time, alpha, combo)
    local look = sv.ringLook
    if look.pulse > 0 then alpha = alpha * (1 - look.pulse * (0.5 + 0.5 * math.sin(time * 4))) end
    m.ground:Set3DRenderSpaceOrigin(x, y + 0.2, z)
    m.ground:Set3DRenderSpaceOrientation(math.pi / 2, time * look.spin, 0)
    m.ground:SetAlpha(alpha * look.borderOpacity)
    m.fill:Set3DRenderSpaceOrigin(x, y + 0.15, z)
    m.fill:SetAlpha(alpha * look.fillOpacity)
    -- inside the owner's negate only the negate beam stays
    local hidden = combo or not (sv.beam and look.beam)
    for i = 1, m.tileCount do
        local tile = m.tiles[i]
        tile:SetHidden(hidden)
        if not hidden then
            local share = m.fading and (i - 0.5) / m.tileCount or 0
            tile:Set3DRenderSpaceOrigin(x, y + (i - 0.5) * m.tileHeight, z)
            tile:Set3DRenderSpaceOrientation(0, heading, 0)
            tile:SetAlpha(alpha * look.beamOpacity * math.min(1, (1 - share) * 2.5))
        end
    end
end

local function release(key)
    local marker = markers[key]
    setHidden(marker, true)
    table.insert(free[marker.kind], marker)
    markers[key] = nil
end

local function update()
    local time = now()
    local heading = GetPlayerCameraHeading()
    for key, m in pairs(markers) do
        local left = m.finish - time
        if left <= 0 then
            release(key)
        else
            -- recalculated every frame: the render origin moves with the player
            local x, y, z = RaidTools.ToRender(m.x, m.y, m.z)
            local alpha = math.min(1, left * 2) * sv.opacity
            if m.kind == "preview" then alpha = sv.previewOpacity end
            if m.kind == "negate" and left < 3 and sv[m.mine and "negateFlicker" or "groupNegateFlicker"] then -- blinks before it ends
                alpha = alpha * (0.6 + 0.4 * math.sin(time * 12))
            end
            -- Convergence inside the same owner's negate: fast pulse, only the negate beam stays
            local combo = false
            if sv.combo and m.kind == "ring" then
                local n = markers["negate" .. m.owner]
                combo = n ~= nil and math.sqrt((n.x - m.x) ^ 2 + (n.z - m.z) ^ 2) < COMBO_DISTANCE
                if combo and sv.ringFlicker then alpha = alpha * (0.55 + 0.45 * math.sin(time * 16)) end
            end
            if m.kind == "ring" then
                drawRing(m, x, y, z, heading, time, alpha, combo)
            else
                m.ground:Set3DRenderSpaceOrigin(x, y + 0.2, z)
                m.ground:SetAlpha(alpha)
            end
            if m.beam then
                m.beam:SetHidden(combo or not sv.beam)
                m.beam:Set3DRenderSpaceOrigin(x, y + m.height / 2, z)
                m.beam:Set3DRenderSpaceOrientation(0, heading, 0)
                m.beam:SetAlpha(alpha)
            end
        end
    end
    if not next(markers) then
        running = false
        EVENT_MANAGER:UnregisterForUpdate(NAME)
    end
end

local function create(kind)
    if kind == "lane" then
        return { kind = kind, ground = texture("lane.dds", LANE_WIDTH, LANE_LENGTH) }
    end
    if kind == "preview" then
        return { kind = kind, ground = texture("preview.dds", LANE_WIDTH, LANE_LENGTH) }
    end
    local m = { kind = kind, ground = texture("ring.dds", RADIUS * 2, RADIUS * 2) }
    m.ground:Set3DRenderSpaceOrientation(math.pi / 2, 0, 0)
    if kind == "ring" then
        m.ground:SetDrawLevel(3)
        m.fill = texture("fill_solid.dds", RADIUS * 2, RADIUS * 2)
        m.fill:Set3DRenderSpaceOrientation(math.pi / 2, 0, 0)
        m.fill:SetDrawLevel(2)
        m.tiles, m.tileCount = {}, 0
    else
        m.height = 20 -- the negate beam is seen from afar
        m.beam = texture("beam.dds", 1.5, m.height)
        m.ground:SetDrawLevel(1)
    end
    return m
end

-- kind: "ring" (Dark Convergence) or "lane" (Streak, needs yaw)
local function show(owner, kind, point, mine, yaw)
    local enabled
    if kind == "negate" then
        if mine then enabled = sv.negate else enabled = sv.groupNegate end
    elseif kind == "preview" then
        enabled = sv.beetleLane
    elseif kind == "lane" then
        if mine then enabled = sv.streak else enabled = sv.showGroupStreak end
    else
        if mine then enabled = sv.showOwn else enabled = sv.showGroup end
    end
    if not enabled then return end
    local key = kind .. owner
    local m = markers[key] or table.remove(free[kind]) or create(kind)
    markers[key] = m
    m.owner, m.mine = owner, mine
    local duration, color = sv.duration, mine and sv.own or sv.group
    if kind == "lane" then
        duration, color = sv.streakDuration, sv.streakColor
        m.ground:Set3DRenderSpaceOrientation(math.pi / 2, yaw, 0)
    elseif kind == "preview" then
        duration, color = sv.streakDuration, sv.previewColor
        m.ground:Set3DLocalDimensions(crown("width"), crown("length"))
        m.ground:Set3DRenderSpaceOrientation(math.pi / 2, yaw, 0)
    elseif kind == "negate" then
        duration = mine and sv.negateSeconds or sv.groupNegateSeconds
        color = mine and sv.negateColor or sv.groupNegateColor
        m.ground:Set3DLocalDimensions(point.radius * 2, point.radius * 2)
    end
    m.x, m.y, m.z, m.finish = point.x, point.y, point.z, now() + duration
    local r, g, b = unpack(color)
    m.ground:SetColor(r, g, b, 1)
    if m.beam then m.beam:SetColor(r, g, b, 1) end
    if kind == "ring" then styleRing(m) end
    setHidden(m, false)
    if not running then
        running = true
        EVENT_MANAGER:RegisterForUpdate(NAME, 0, update)
    end
    update()
end

-- a changed setting is seen at once on the marks that are already drawn
local function restyle()
    for _, m in pairs(markers) do
        if m.kind == "ring" then
            styleRing(m)
            setHidden(m, false)
        end
    end
end

local function applyLook(name)
    for _, entry in ipairs(LOOKS) do
        if entry[1] == name then
            local look = sv.ringLook
            for k, v in pairs(LOOK) do look[k] = copyValue(v) end
            for k, v in pairs(entry[2]) do look[k] = copyValue(v) end
            look.preset = name
        end
    end
    restyle()
end

-- an example 15 m ahead, only for me; nothing is sent
local function example()
    local x, y, z = ownPosition()
    local heading = GetPlayerCameraHeading()
    local point = { x = x - math.sin(heading) * 1500, y = y, z = z - math.cos(heading) * 1500 }
    show("example", "ring", point, true)
    local m = markers["ringexample"]
    if m then
        m.finish = now() + 30
        d(L("Dark Mark: закройте меню, пример слияния стоит в 15 м перед вами 30 секунд"))
    else
        d(L("Dark Mark: включите «Мои метки» во вкладке «Слияние»"))
    end
end

---------------------------------------------------------------- proc and sharing
local function say(text)
    if sv.chat then d("Dark Mark: " .. text) end
end

local function share(proto, point, yaw)
    if not IsUnitGrouped("player") then say(L("вы не в группе, метка не отправлена")) return end
    if not proto then say(L("не отправлено: ") .. L(shareError)) return end
    -- Send() returns true even for a disabled protocol and drops the message later
    if not proto:IsEnabled() then say(L("не отправлено: протокол выключен в настройках LibGroupBroadcast")) return end
    local data = { x = zo_round(point.x / 10), y = zo_round(point.y / 10), z = zo_round(point.z / 10) }
    if yaw then data.yaw = zo_round(math.deg(yaw)) % 360 end
    if point.radius then
        data.radius, data.duration = zo_round(point.radius * 10), zo_round(point.duration)
    end
    if proto:Send(data) ~= false then
        sent = sent + 1
        say(L("метка поставлена в очередь на отправку"))
    else
        say(L("библиотека не приняла метку, проверьте /dm status и настройки LibGroupBroadcast"))
    end
end

-- the Convergence ring belongs to the crown only (solo counts as crown, for testing)
local function hasCrown()
    return not IsUnitGrouped("player") or IsUnitGroupLeader("player")
end

-- info: where the event came from; own: it is about the player or an effect ending
local function check(abilityId, info, own)
    local name = zo_strlower(GetAbilityName(abilityId))
    if scanning and not seen[abilityId .. info] then
        seen[abilityId .. info] = true
        d(string.format("%.2f  %d %s [%s]", now(), abilityId, name, info))
    end
    if isProc[abilityId] == nil then
        isProc[abilityId] = false
        for _, wanted in ipairs(NAMES) do
            if string.find(name, wanted, 1, true) then isProc[abilityId] = true end
        end
    end
    -- equipping the set on a bar swap also produces events with its name
    if own or not isProc[abilityId] or now() - lastProc < DEBOUNCE or not hasCrown() then return end
    -- a proc always follows an own cast; this skips passive effects with the set's name
    local point = aim
    if not point or now() - point.time > 6 then return end
    lastProc = now()
    show("me", "ring", point, true)
    share(protocol, point)
end

-- Corridor from the current position forward; called the moment Streak is pressed
local function streak()
    local x, y, z = ownPosition()
    Set3DRenderSpaceToCurrentCamera(camera:GetName())
    local fx, _, fz = camera:Get3DRenderSpaceForward()
    local flat = math.max(0.001, math.sqrt(fx * fx + fz * fz))
    fx, fz = fx / flat, fz / flat
    local half = LANE_LENGTH * 50 -- half the length, centimetres
    local centre = { x = x + fx * half, y = y, z = z + fz * half }
    local yaw = math.atan2(-fx, -fz)
    show("me", "lane", centre, true, yaw)
    if IsUnitGroupLeader("player") then onLeaderStreak() end -- my preview closes like the group's
    share(streakProtocol, centre, yaw)
end

local function isNegate(id, name)
    if id == sv.negateId then return true end
    for _, wanted in ipairs(NEGATE_NAMES) do
        if string.find(name, wanted, 1, true) then return true end
    end
    return false
end

local function negate(id)
    local _, maxRange = GetAbilityRange(id)
    local point = aimPoint((maxRange and maxRange > 0) and maxRange / 100 or 28)
    -- size and time come from the game, so morphs and patches are picked up
    local radius, duration = GetAbilityRadius(id) / 100, GetAbilityDuration(id) / 1000
    point.radius = radius > 0 and math.min(radius, 25) or 8
    point.duration = duration > 0 and math.min(duration, 60) or 12
    show("me", "negate", point, true)
    share(negateProtocol, point)
end

---------------------------------------------------------------- enemy negate
local function updateWarning()
    local left = warnUntil - now()
    if unlocked then
        warnLabel:SetHidden(false)
        warnLabel:SetAlpha(1)
        return
    end
    if left <= 0 then
        warnLabel:SetHidden(true)
        EVENT_MANAGER:UnregisterForUpdate(NAME .. "Warn")
        return
    end
    warnLabel:SetAlpha(sv.enemyBlink and 0.65 + 0.35 * math.sin(now() * 10) or 1)
end

local function applyWarning()
    warnLabel:SetText(sv.enemyText)
    warnLabel:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", sv.enemySize))
    warnLabel:SetColor(sv.enemyColor[1], sv.enemyColor[2], sv.enemyColor[3], 1)
    local width = math.max(200, sv.enemySize * 0.8 * ZoUTF8StringLength(sv.enemyText))
    local height = sv.enemySize * 1.3
    warnWindow:SetDimensions(width, height)
    warnWindow:ClearAnchors()
    warnWindow:SetAnchor(CENTER, GuiRoot, CENTER, sv.enemyX, sv.enemyY)
    warnLabel:SetDimensions(width, height)
end

local function setUnlocked(value)
    if value == unlocked then return end
    unlocked = value
    warnWindow:SetMouseEnabled(value)
    warnWindow:SetMovable(value)
    if value then
        -- detached from the HUD scenes, so it stays visible over the settings menu
        HUD_SCENE:RemoveFragment(warnFragment)
        HUD_UI_SCENE:RemoveFragment(warnFragment)
        warnWindow:SetHidden(false)
    else
        HUD_SCENE:AddFragment(warnFragment)
        HUD_UI_SCENE:AddFragment(warnFragment)
        warnWindow:SetHidden(not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()))
    end
    updateWarning()
end

local function showWarning(seconds)
    if not sv.enemy then return end
    if sv.enemySound and warnUntil <= now() then PlaySound(SOUNDS.DUEL_START) end
    warnUntil = math.max(warnUntil, now() + seconds)
    applyWarning()
    warnLabel:SetHidden(false)
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Warn", 30, updateWarning)
    updateWarning()
end

local function hideWarning()
    warnUntil = 0
    updateWarning()
end

local function onSilence(_, result, ...)
    local hitValue = select(9, ...)
    if result == ACTION_RESULT_EFFECT_GAINED_DURATION then
        showWarning((hitValue > 0 and hitValue <= 60000) and hitValue / 1000 or 1)
    elseif result == ACTION_RESULT_EFFECT_FADED then
        hideWarning()
    end
end

local function onEnemyEffect(...)
    local change, effectName = select(2, ...), select(4, ...)
    local beginTime, endTime = select(6, ...), select(7, ...)
    local effectType, abilityId = select(11, ...), select(16, ...)
    -- debuffs only: allies standing in a friendly field get buffs with the same name
    if effectType ~= BUFF_EFFECT_TYPE_DEBUFF then return end
    local name = zo_strlower(effectName)
    if scanning and change == EFFECT_RESULT_GAINED then d(string.format(L("дебафф: %d %s"), abilityId, name)) end
    if not isNegate(abilityId, name) then return end
    if change == EFFECT_RESULT_FADED then
        hideWarning()
    else
        showWarning(endTime > beginTime and endTime - now() or 12)
    end
end

local function initWarning()
    warnWindow = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Warning")
    warnLabel = WINDOW_MANAGER:CreateControl(NAME .. "WarningLabel", warnWindow, CT_LABEL)
    warnLabel:SetHidden(true)
    warnLabel:SetAnchor(CENTER, warnWindow, CENTER, 0, 0)
    warnLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    warnLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    warnWindow:SetClampedToScreen(true)
    warnWindow:SetHandler("OnMoveStop", function()
        local x, y = warnWindow:GetCenter()
        local rootX, rootY = GuiRoot:GetCenter()
        sv.enemyX, sv.enemyY = zo_round(x - rootX), zo_round(y - rootY)
        applyWarning()
    end)
    warnFragment = ZO_SimpleSceneFragment:New(warnWindow)
    HUD_SCENE:AddFragment(warnFragment)
    HUD_UI_SCENE:AddFragment(warnFragment)
    applyWarning()

    for _, id in ipairs(NEGATE_IDS) do
        local name = zo_strlower((GetAbilityName(id):gsub("%^.*$", "")))
        if name ~= "" then table.insert(NEGATE_NAMES, name) end
    end
    for _, id in ipairs(SILENCE_IDS) do
        local namespace = NAME .. "Silence" .. id
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_COMBAT_EVENT, onSilence)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, id)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_COMBAT_EVENT,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "EnemyNegate", EVENT_EFFECT_CHANGED, onEnemyEffect)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "EnemyNegate", EVENT_EFFECT_CHANGED, REGISTER_FILTER_UNIT_TAG, "player")
    EVENT_MANAGER:RegisterForEvent(NAME .. "Dead", EVENT_PLAYER_DEAD, hideWarning)
end

-- Pieces of Dark Convergence that work right now: body, jewellery and the weapons of the active bar.
-- The set may be complete on one bar only, then a cast from the other bar does not proc it.
local function convergencePieces()
    local slots = { unpack(BODY_SLOTS) }
    if GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_BACKUP then
        slots[#slots + 1], slots[#slots + 2] = EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF
    else
        slots[#slots + 1], slots[#slots + 2] = EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND
    end
    local count = 0
    for _, slot in ipairs(slots) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local hasSet, _, _, _, _, setId = GetItemLinkSetInfo(link, false)
            if hasSet and setId == CONVERGENCE_SET then
                -- a two-handed weapon counts as two pieces
                count = count + (GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1)
            end
        end
    end
    return count
end

local function earlyRing(id, name)
    if not sv.early or not IsUnitGrouped("player") or not hasCrown() or now() < earlyReady then return end
    local match = sv.procIds[id] or isNegate(id, name)
    for _, wanted in ipairs(TRIGGER_NAMES) do
        if string.find(name, wanted, 1, true) then match = true end
    end
    if not match or convergencePieces() < CONVERGENCE_PIECES then return end
    local _, maxRange = GetAbilityRange(id)
    local point
    if maxRange and maxRange > 0 then
        point = aimPoint(maxRange / 100)
    else
        local x, y, z = ownPosition()
        point = { x = x, y = y, z = z }
    end
    lastProc, earlyReady = now(), now() + sv.procCooldown
    show("me", "ring", point, true)
    share(protocol, point)
end

local function onStreakKey(_, slot)
    local id = GetSlotBoundId(slot)
    local name = zo_strlower(GetAbilityName(id))
    if binding then
        if binding == "proc" then sv.procIds[id] = true else sv[binding .. "Id"] = id end
        d(string.format(L("Dark Mark: привязано (%s): %s (%d)"), binding, name, id))
        binding = nil
    end
    if scanning then d(string.format(L("нажато: %d %s"), id, name)) end
    if sv.streak and (id == sv.streakId or string.find(name, "streak", 1, true)) then streak() end
    if sv.negate and isNegate(id, name) then negate(id) end
    earlyRing(id, name)
end

-- The game gives no facing of other players: the direction is taken from the leader's last step
local JUMP = 900                         -- cm in one tick: a streak or teleport, not a step
local headingTest = false
local facing                             -- radians, nil until the leader has stepped
local anchor, last                       -- leader positions
local BEETLE_ID = 86015                  -- first phase of Deep Fissure, as in SkillTimers
local BEETLE_TO = 9                      -- the second hit, seconds after the cast
local STREAK_EARLY = 2                   -- s: a streak this long before the corridor opens still spends it
local LEAD_PROTOCOL_ID = 385
local leadProtocol
local leads = {}                         -- display name -> settings sent by that player
local leadSent = 0                       -- 0 sends as soon as possible
-- name in messages, saved key, message units per setting unit, limits, default, menu text, menu step
-- the order here is the order of the message fields: change the menu order in MENU, not here
CROWN = {
    { "lead", "previewLead", 10, 0.2, 2, 1, "Показать за N секунд до удара первого игрока", 0.1,
        tip = "Когда коридор появляется." },
    { "tail", "previewTail", 10, 0, 1.5, 0, "Держать ещё N секунд после этого удара", 0.1,
        tip = "Задержка перед закрытием. Отсчитывается от удара, выбранного в «Когда убирать коридор». 0: убрать сразу в момент удара." },
    { "volley", "previewVolley", 10, 1, 8, 4, "Один залп: касты в пределах N секунд от первого", 0.5,
        tip = "Определяет, кто считается первым и последним. Касты жуков, попавшие в этот промежуток, дают один общий коридор. Более поздний каст начинает новый залп." },
    { "step", "previewStep", 100, 0.05, 1, 0.1, "Шаг для смены направления, м", 0.05 },
    { "length", "previewLength", 1, 5, 25, 15, "Длина коридора, м", 1 },
    { "width", "previewWidth", 10, 1, 8, 4, "Ширина коридора, м", 0.5 },
    { "firstOnly", "previewFirstOnly", 1, 0, 1, 0, "Когда убирать коридор", -- no step: dropdown
        tip = "От чьего удара жуков считать закрытие.",
        choices = { "После удара последнего игрока", "После удара первого игрока" } },
}
-- menu order; a string is a section title
local MENU = { "Появление и закрытие", "lead", "firstOnly", "tail", "volley",
    "Направление и размер", "step", "length", "width" }

function crown(name)
    local mine = not IsUnitGrouped("player") or IsUnitGroupLeader("player")
    local received = not mine and leads[GetUnitDisplayName(GetGroupLeaderUnitTag())]
    for _, c in ipairs(CROWN) do
        if c[1] == name then
            if mine then return sv[c[2]] end
            return received and received[name] or c[6]
        end
    end
end

-- the leader repeats the value, so newcomers and lost messages catch up
local function shareLead()
    if not IsUnitGrouped("player") or not IsUnitGroupLeader("player") then
        leadSent = 0 -- send at once when the crown comes to me
    elseif leadProtocol and leadProtocol:IsEnabled() and now() - leadSent > 10 then
        leadSent = now()
        local data = {}
        for _, c in ipairs(CROWN) do data[c[1]] = zo_round(sv[c[2]] * c[3]) end
        leadProtocol:Send(data)
    end
end
local volleys = {}                       -- { first cast, last cast }

local function watchLeader()
    shareLead()
    local grouped = IsUnitGrouped("player")
    local unit = grouped and GetGroupLeaderUnitTag()
    if not grouped and headingTest then unit = "player" end -- the test works without a group
    -- my own corridor is drawn only if I asked to see it
    if not unit or unit == "" or (AreUnitsEqual(unit, "player") and not sv.previewSelf) then
        facing, anchor, last = nil, nil, nil
        if markers["previewfacing"] then release("previewfacing") end
        return
    end
    local zone, x, y, z = GetUnitRawWorldPosition(unit)
    local point = { zone = zone, x = x, z = z }
    if not last or last.zone ~= zone or math.sqrt((x - last.x) ^ 2 + (z - last.z) ^ 2) > JUMP then
        facing, anchor = nil, point -- after a jump wait for a new step
    else
        local dx, dz = x - anchor.x, z - anchor.z
        if dx * dx + dz * dz >= (crown("step") * 100) ^ 2 then
            facing, anchor = math.atan2(-dx, -dz), point
        end
    end
    last = point

    local time, open = now(), headingTest
    -- opens a second before the first caster's hit, closes with the last one's
    for i = #volleys, 1, -1 do
        local v = volleys[i]
        local shut = (crown("firstOnly") == 1 and v.first or v.last) + BEETLE_TO + crown("tail")
        -- the volley is kept until its last hit, so later casts do not start a new one
        if time > v.last + BEETLE_TO + crown("tail") then
            table.remove(volleys, i)
        elseif not v.done and time >= v.first + BEETLE_TO - crown("lead") and time <= shut then
            open = true
        end
    end
    if open and sv.beetleLane and facing then
        local half = crown("length") * 50
        local centre = { x = x - math.sin(facing) * half, y = y, z = z - math.cos(facing) * half }
        show("facing", "preview", centre, false, facing)
    elseif markers["previewfacing"] then
        release("previewfacing")
    end
end

local function onBeetles(_, change, _, _, unitTag, beginTime)
    -- the first phase fades long before the second hit, so fading is ignored
    if change == EFFECT_RESULT_FADED then return end
    if unitTag ~= "player" and string.sub(unitTag, 1, 5) ~= "group" then return end
    local v = volleys[#volleys]
    if v and beginTime - v.first < crown("volley") then
        v.last = math.max(v.last, beginTime)
    else
        volleys[#volleys + 1] = { first = beginTime, last = beginTime }
    end
end

-- the leader's streak came over the channel: the control is spent, drop its corridor
function onLeaderStreak()
    if not sv.previewCloseOnStreak then return end
    local time = now()
    for _, v in ipairs(volleys) do
        -- an earlier streak is only repositioning and leaves the volley alone
        if time >= v.first + BEETLE_TO - crown("lead") - STREAK_EARLY then v.done = true end
    end
    facing = nil -- also hides the test corridor until the next step
    if markers["previewfacing"] then release("previewfacing") end
end

function toggleHeading()
    headingTest = not headingTest
    d(L("Dark Mark: тест направления по шагу лидера ") .. (headingTest and L("вкл") or L("выкл")))
    if headingTest and not sv.beetleLane then
        d(L("Dark Mark: включите предпросмотр РЛа, иначе коридор не виден"))
    end
end

local function setupSharing()
    local LGB = LibGroupBroadcast
    if not LGB then
        d(L("Dark Mark: без LibGroupBroadcast метки видны только вам"))
        return
    end
    local handler = LGB:RegisterHandler(NAME)
    local function declare(id, name, kind)
        local p = handler:DeclareProtocol(id, name)
        local range = { minValue = -1048576, maxValue = 1048575 } -- decimetres
        for _, field in ipairs({ "x", "y", "z" }) do
            p:AddField(LGB.CreateNumericField(field, range))
        end
        if kind == "lane" then
            p:AddField(LGB.CreateNumericField("yaw", { minValue = 0, maxValue = 359 }))
        end
        if kind == "negate" then
            p:AddField(LGB.CreateNumericField("radius", { minValue = 0, maxValue = 255 }))
            p:AddField(LGB.CreateNumericField("duration", { minValue = 0, maxValue = 63 }))
        end
        p:OnData(function(unitTag, data)
            if AreUnitsEqual(unitTag, "player") then return end
            -- also drops rings from group members with an older version
            if kind == "ring" and not IsUnitGroupLeader(unitTag) then return end
            local point = { x = data.x * 10, y = data.y * 10, z = data.z * 10 }
            local sender = GetUnitDisplayName(unitTag)
            received = received + 1
            local x, _, z = ownPosition()
            -- the chat line stays after the marker is gone (handy when testing two clients)
            say(string.format(L("%s от %s, %.0f м от вас"), kind == "lane" and L("стрик") or kind == "negate" and L("нигейт") or L("метка"), sender,
                math.sqrt((point.x - x) ^ 2 + (point.z - z) ^ 2) / 100))
            if kind == "negate" then
                point.radius, point.duration = data.radius / 10, data.duration
            end
            if kind == "lane" and IsUnitGroupLeader(unitTag) then onLeaderStreak() end
            show(sender, kind, point, false, data.yaw and math.rad(data.yaw))
        end)
        if p:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = true }) then return p end
    end
    -- each one separately: an id taken by another addon must not disable the other two
    local errors = {}
    local function try(id, name, kind)
        local ok, result = pcall(declare, id, name, kind)
        if ok and result then return result end
        errors[#errors + 1] = ok and (name .. L(" не зарегистрирован")) or tostring(result):match("[^\r\n]*") -- without the traceback
    end
    local ok, err = pcall(function()
        local p = handler:DeclareProtocol(LEAD_PROTOCOL_ID, "DarkMarkLead")
        for _, c in ipairs(CROWN) do
            p:AddField(LGB.CreateNumericField(c[1], { minValue = zo_round(c[4] * c[3]), maxValue = zo_round(c[5] * c[3]) }))
        end
        p:OnData(function(unitTag, data)
            local values = {}
            for _, c in ipairs(CROWN) do values[c[1]] = data[c[1]] / c[3] end
            leads[GetUnitDisplayName(unitTag)] = values
        end)
        if p:Finalize({ isRelevantInCombat = false, replaceQueuedMessages = true }) then leadProtocol = p end
    end)
    if not ok then d("Dark Mark: " .. tostring(err):match("[^\r\n]*")) end
    protocol = try(PROTOCOL_ID, "DarkMarkProc", "ring")
    streakProtocol = try(STREAK_PROTOCOL_ID, "DarkMarkStreak", "lane")
    negateProtocol = try(NEGATE_PROTOCOL_ID, "DarkMarkNegate", "negate")
    if #errors > 0 then
        shareError = table.concat(errors, "; ")
        d("Dark Mark: " .. L(shareError))
    end
end

local HELP = [[
Стрик не определяется сам? Привяжите его один раз: напишите /dm bind (или нажмите кнопку «Привязать стрик»), закройте меню и нажмите стрик на панели. В чате появится «привязано».

/dm : тестовая метка слияния в прицеле (уходит и группе)
/dm bind : привязать стрик
/dm heading : тест коридора по последнему шагу лидера без жуков, повторить для выключения
/dm beetles : вкл/выкл коридор лидера перед вторым ударом жуков
/dm bind negate : привязать нигейт
/dm bind proc : кольцо сразу при касте этого умения (трибол и др.)
/dm streak : проверить коридор стрика (уходит и группе)
/dm combo : проверить слияние внутри нигейта (только у вас)
/dm warn : проверить надпись о вражеском нигейте
/dm unlock : разблокировать или закрепить надпись
/dm status : состояние отправки группе
/dm scan : вывод ID ваших эффектов для поиска ошибок
/dm help : эта справка]]

local function startBind(kind)
    binding = kind
    d(L("Dark Mark: нажмите ") .. (kind == "streak" and L("стрик") or kind == "proc" and L("умение для прока") or L("нигейт")) .. L(" на панели"))
end

---------------------------------------------------------------- settings
local function initSettings()
    local LAM = LibAddonMenu2
    if not LAM then return end
    local function option(kind, name, key, extra)
        local o = { type = kind, name = name,
            getFunc = function() return sv[key] end,
            setFunc = function(v) sv[key] = v; applyWarning() end }
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local function color(name, key)
        return { type = "colorpicker", name = name,
            getFunc = function() return unpack(sv[key]) end,
            setFunc = function(r, g, b) sv[key] = { r, g, b }; applyWarning() end }
    end
    local function category(name, controls)
        return { type = "submenu", name = name, controls = controls }
    end
    local preview = {
        option("checkbox", "Показывать", "beetleLane"),
        color("Цвет", "previewColor"),
        option("slider", "Непрозрачность", "previewOpacity", { min = 0.2, max = 1, step = 0.05, decimals = 2 }),
        option("checkbox", "Показывать мне, когда корона у меня", "previewSelf",
            { tooltip = "Вы видите свой коридор так же, как группа: по своим шагам, с теми же таймингами и размерами." }),
        option("checkbox", "Убирать коридор после стрика короны", "previewCloseOnStreak",
            { tooltip = "Если от короны пришёл стрик по каналу библиотеки, предпросмотр этого залпа больше не показывается. Настройка личная." }),
        { type = "button", name = "Тест без жуков: вкл / выкл", func = toggleHeading },
        { type = "description", text = "Настройки ниже берутся у того, на ком корона, и действуют у всей группы." },
    }
    local byName = {}
    for _, c in ipairs(CROWN) do byName[c[1]] = c end
    for _, name in ipairs(MENU) do
        local c = byName[name]
        if not c then
            preview[#preview + 1] = { type = "header", name = name }
        elseif c[8] then
            preview[#preview + 1] = { type = "slider", name = c[7], tooltip = c.tip,
                min = c[4], max = c[5], step = c[8], decimals = 2,
                getFunc = function() return sv[c[2]] end,
                setFunc = function(v) sv[c[2]], leadSent = v, 0 end }
        else
            preview[#preview + 1] = { type = "dropdown", name = c[7], tooltip = c.tip,
                choices = c.choices, choicesValues = { 0, 1 },
                getFunc = function() return sv[c[2]] end,
                setFunc = function(v) sv[c[2]], leadSent = v, 0 end }
        end
        if name == "tail" then
            preview[#preview + 1] = { type = "description",
                text = "Пример: убрать через 1 секунду после первого игрока: «После удара первого игрока» и задержка 1." }
        end
    end
    -- options of the Convergence look: any manual change turns the style name into "own"
    local function look(kind, name, key, extra)
        local o = { type = kind, name = name, getFunc = function() return sv.ringLook[key] end,
            setFunc = function(v)
                sv.ringLook[key], sv.ringLook.preset = v, CUSTOM_LOOK
                restyle()
            end }
        if kind == "colorpicker" then
            o.getFunc = function() return unpack(sv.ringLook[key]) end
            o.setFunc = function(r, g, b)
                sv.ringLook[key], sv.ringLook.preset = { r, g, b }, CUSTOM_LOOK
                restyle()
            end
        end
        for k, v in pairs(extra or {}) do o[k] = v end
        return o
    end
    local function lookList(name, key, list, off)
        local names, values = {}, {}
        for i, entry in ipairs(list) do names[i], values[i] = entry[2], entry[1] end
        return look("dropdown", name, key, { choices = names, choicesValues = values, disabled = off })
    end
    local function share01(name, key, min, off)
        return look("slider", name, key, { min = min, max = 1, step = 0.05, decimals = 2, disabled = off })
    end
    local function without(key) return function() return not sv.ringLook[key] end end
    local function withoutOwn(key) return function() return not (sv.ringLook[key] and sv.ringLook[key .. "Own"]) end end
    local lookNames = {}
    for i, entry in ipairs(LOOKS) do lookNames[i] = entry[1] end
    lookNames[#lookNames + 1] = CUSTOM_LOOK

    LAM:RegisterAddonPanel(NAME .. "Panel", { type = "panel", name = "Dark Mark", registerForRefresh = true })
    LAM:RegisterOptionControls(NAME .. "Panel", {
        category("Инструкция и команды", { { type = "description", text = HELP } }),
        category("Слияние", {
            option("checkbox", "Мои метки", "showOwn"),
            option("checkbox", "Метки группы", "showGroup"),
            option("slider", "Сколько секунд показывать", "duration", { min = 2, max = 10, step = 1 }),
            color("Цвет моих меток", "own"),
            color("Цвет меток группы", "group"),
            option("checkbox", "Выделять слияние внутри нигейта", "combo"),
            option("checkbox", "Мерцание слияния внутри нигейта", "ringFlicker",
                { disabled = function() return not sv.combo end }),
            option("checkbox", "Ставить метку сразу при касте", "early",
                { tooltip = "Метка появляется в момент каста, не дожидаясь прока. Только если на активной панели собраны все 5 частей «Тёмного слияния»." }),
        }),
        category("Вид слияния", {
            { type = "description", text = "Выберите готовый стиль или меняйте части метки по отдельности. "
                .. "Действует на ваши метки и метки группы, но видите это только вы." },
            { type = "dropdown", name = "Готовый стиль", choices = lookNames,
                getFunc = function() return sv.ringLook.preset end,
                setFunc = function(name) if name ~= CUSTOM_LOOK then applyLook(name) end end },
            { type = "button", name = "Показать пример", func = example,
                tooltip = "Ставит метку в 15 м перед вами на 30 секунд. Группе не отправляется." },
            { type = "header", name = "Граница" },
            look("checkbox", "Показывать границу", "border"),
            lookList("Рисунок границы", "borderStyle", BORDERS, without("border")),
            share01("Непрозрачность границы", "borderOpacity", 0.1, without("border")),
            look("checkbox", "Свой цвет границы (иначе цвет метки)", "borderOwn", { disabled = without("border") }),
            look("colorpicker", "Цвет границы", "borderColor", { disabled = withoutOwn("border") }),
            { type = "header", name = "Заливка" },
            look("checkbox", "Закрашивать зону", "fill"),
            lookList("Рисунок заливки", "fillStyle", FILLS, without("fill")),
            share01("Непрозрачность заливки", "fillOpacity", 0.05, without("fill")),
            look("checkbox", "Свой цвет заливки (иначе цвет метки)", "fillOwn", { disabled = without("fill") }),
            look("colorpicker", "Цвет заливки", "fillColor", { disabled = withoutOwn("fill") }),
            { type = "header", name = "Луч" },
            look("checkbox", "Показывать луч", "beam",
                { tooltip = "«Вертикальный луч» во вкладке «Общее» выключает лучи у всех меток сразу." }),
            lookList("Рисунок луча", "beamStyle", BEAMS, without("beam")),
            look("slider", "Высота луча, м", "beamHeight", { min = 2, max = 50, step = 1, disabled = without("beam") }),
            look("slider", "Ширина луча, м", "beamWidth",
                { min = 0.3, max = 4, step = 0.1, decimals = 1, disabled = without("beam") }),
            share01("Непрозрачность луча", "beamOpacity", 0.1, without("beam")),
            look("checkbox", "Свой цвет луча (иначе цвет метки)", "beamOwn", { disabled = without("beam") }),
            look("colorpicker", "Цвет луча", "beamColor", { disabled = withoutOwn("beam") }),
            { type = "header", name = "Эффекты" },
            look("slider", "Плавная пульсация (0 = нет)", "pulse", { min = 0, max = 0.8, step = 0.05, decimals = 2 }),
            look("slider", "Вращение границы (0 = нет)", "spin", { min = -2, max = 2, step = 0.1, decimals = 1 }),
        }),
        category("Мой нигейт", {
            option("checkbox", "Отмечать и отправлять группе", "negate"),
            { type = "button", name = "Привязать нигейт", func = function() startBind("negate") end },
            option("slider", "Сколько секунд рисовать 3D-маркер", "negateSeconds", { min = 1, max = 20, step = 1 }),
            option("checkbox", "Мерцание перед окончанием", "negateFlicker"),
            color("Цвет", "negateColor"),
        }),
        category("Союзный нигейт", {
            option("checkbox", "Показывать", "groupNegate"),
            option("slider", "Сколько секунд рисовать 3D-маркер", "groupNegateSeconds", { min = 1, max = 20, step = 1 }),
            option("checkbox", "Мерцание перед окончанием", "groupNegateFlicker"),
            color("Цвет", "groupNegateColor"),
        }),
        category("Вражеский нигейт (надпись на экране)", {
            option("checkbox", "Показывать, когда я под нигейтом", "enemy"),
            option("editbox", "Текст", "enemyText"),
            { type = "checkbox", name = "Разблокировать и перетащить мышью",
                getFunc = function() return unlocked end, setFunc = setUnlocked },
            option("slider", "Размер шрифта", "enemySize", { min = 24, max = 200, step = 2 }),
            color("Цвет", "enemyColor"),
            option("slider", "Смещение по горизонтали", "enemyX", { min = -1280, max = 1280, step = 1 }),
            option("slider", "Смещение по вертикали", "enemyY", { min = -720, max = 720, step = 1 }),
            option("checkbox", "Мигание", "enemyBlink"),
            option("checkbox", "Звук", "enemySound"),
            { type = "description", text = "Проверка: закройте меню и напишите /dm warn" },
        }),
        category("Стрик", {
            option("checkbox", "Мой коридор", "streak"),
            { type = "button", name = "Привязать стрик", func = function() startBind("streak") end },
            option("checkbox", "Коридоры группы", "showGroupStreak"),
            option("slider", "Секунд показывать", "streakDuration", { min = 1, max = 6, step = 0.5, decimals = 1 }),
            color("Цвет", "streakColor"),
        }),
        category("Предпросмотр РЛа", preview),
        category("Общее", {
            option("slider", "Непрозрачность меток", "opacity", { min = 0.2, max = 1, step = 0.05, decimals = 2 }),
            option("checkbox", "Вертикальный луч", "beam"),
            { type = "checkbox", name = "Не рисовать поверх объектов и интерфейса",
                tooltip = "Личная настройка. Стены, камни и окна интерфейса будут перекрывать коридор и метки.",
                getFunc = function() return sv.behind end,
                setFunc = function(v)
                    sv.behind = v
                    for control in pairs(drawn) do applyBehind(control) end
                end },
            option("checkbox", "Сообщения в чат об отправке и получении", "chat"),
        }),
    })
end

---------------------------------------------------------------- start
local function onLoaded(_, addon)
    if addon ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    RaidTools.Window3D(window)
    camera = WINDOW_MANAGER:CreateControl(NAME .. "Camera", window, CT_CONTROL)
    camera:Create3DRenderSpace()
    local fragment = ZO_SimpleSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)

    sv = ZO_SavedVars:NewAccountWide("DarkMarkSaved", 1, nil, defaults)
    -- one switch used to serve both, so whoever turned it off keeps both off
    if sv.groupNegateFlicker == nil then sv.groupNegateFlicker = sv.negateFlicker end
    -- a taken protocol id raises an error: keep the addon working and report it
    local ok, err = pcall(setupSharing)
    if not ok then shareError = tostring(err) end
    register(window) -- here, because the saved settings are loaded by now
    initWarning()
    initSettings()
    RaidTools.AddMover(setUnlocked, function() return sv.enemy end)

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ACTION_SLOT_ABILITY_USED, onAbilityUsed)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Streak", EVENT_ACTION_SLOT_ABILITY_USED, onStreakKey)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Lead", EVENT_GROUP_MEMBER_JOINED, function() leadSent = 0 end)
    -- always running, so the last step is known before the window opens
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Facing", 30, watchLeader)
    EVENT_MANAGER:RegisterForEvent(NAME .. "Beetles", EVENT_EFFECT_CHANGED, onBeetles)
    EVENT_MANAGER:AddFilterForEvent(NAME .. "Beetles", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, BEETLE_ID)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_COMBAT_EVENT, function(...)
        local result, target = select(2, ...), select(10, ...)
        check(select(17, ...), L("бой ") .. result .. "/" .. target,
            result == ACTION_RESULT_EFFECT_FADED or target == COMBAT_UNIT_TYPE_PLAYER)
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_EFFECT_CHANGED, function(...)
        local unitTag = select(5, ...)
        if select(2, ...) == EFFECT_RESULT_GAINED then
            check(select(16, ...), L("эффект ") .. unitTag, unitTag ~= "" and AreUnitsEqual(unitTag, "player"))
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_EFFECT_CHANGED,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)

    -- /dm = test marker at the reticle (also sent to the group), /dm scan = ids of own effects
    SLASH_COMMANDS["/dm"] = function(args)
        args = zo_strlower(args):match("^%s*(.-)%s*$")
        if args == "bind" or args == "bind streak" then
            startBind("streak")
        elseif args == "heading" then
            toggleHeading()
        elseif args == "beetles" then
            sv.beetleLane = not sv.beetleLane
            d(L("Dark Mark: коридор лидера по жукам ") .. (sv.beetleLane and L("вкл") or L("выкл")))
        elseif args == "bind proc" then
            startBind("proc")
        elseif args == "bind negate" then
            startBind("negate")
        elseif args == "unlock" then
            setUnlocked(not unlocked)
            d(L("Dark Mark: надпись ") .. (unlocked and L("разблокирована, перетащите её; /dm unlock чтобы закрепить") or L("закреплена")))
        elseif args == "warn" then
            showWarning(5)
        elseif args == "combo" then -- local preview, nothing is sent
            local point = aimPoint(28)
            point.radius, point.duration = 8, 12
            show("me", "negate", point, true)
            show("me", "ring", point, true)
        elseif args == "streak" then
            streak()
        elseif args == "status" then
            d(L("Dark Mark: в группе: ") .. (IsUnitGrouped("player") and L("да") or L("нет")))
            local function state(proto)
                if not proto then return L("не зарегистрирован") end
                return proto:IsEnabled() and L("готов") or L("выключен в настройках")
            end
            d(string.format(L("метка %d: %s"), PROTOCOL_ID, state(protocol)))
            d(string.format(L("стрик %d: %s"), STREAK_PROTOCOL_ID, state(streakProtocol)))
            d(string.format(L("нигейт %d: %s"), NEGATE_PROTOCOL_ID, state(negateProtocol)))
            if not (protocol and streakProtocol and negateProtocol) then d(L(shareError)) end
            d(string.format(L("в очередь %d, получено %d"), sent, received))
            d(string.format(L("частей «Тёмного слияния» на активной панели: %d из %d"), convergencePieces(), CONVERGENCE_PIECES))
        elseif args == "scan" then
            scanning, seen = not scanning, {}
            d("Dark Mark scan: " .. (scanning and L("вкл") or L("выкл")))
        elseif args == "" then
            local point = aimPoint(28)
            show("me", "ring", point, true)
            share(protocol, point)
        else -- help, and anything mistyped: never send a marker by accident
            d("Dark Mark:\n" .. L(HELP))
        end
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, onLoaded)
