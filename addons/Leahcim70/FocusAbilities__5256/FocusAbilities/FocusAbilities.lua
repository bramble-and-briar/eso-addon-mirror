FocusAbilities = FocusAbilities or {}
local FA = FocusAbilities

FA.name = "FocusAbilities"
FA.version = "1.0.2" -- wird beim Release aus dem Tag gesetzt, siehe .github/workflows/release.yml

local FIRST_SLOT = 3 -- erste Fertigkeit (1/2 sind leichter/schwerer Angriff)
local ULT_SLOT = 8
local UPDATE_INTERVAL_MS = 50
local MIN_TIMED_DURATION_MS = 3000 -- erst ab dieser Dauer gilt eine Fertigkeit als "zu erneuern"
local MAX_SHOWN_MS = 60 * 60 * 1000
local PULSE_PERIOD_MS = 1200
local EDGE_SCALE = 0.75      -- Größe der äußersten Symbole im Bogen relativ zur Mitte (Tiefenwirkung)
local RING_GAP = 7           -- Abstand zwischen Symbol und Ring der anderen Leiste
local SMOOTHING = 0.3        -- Anteil, um den sich Deckkraft und Sättigung je Aktualisierung dem Ziel nähern (weiche Übergänge)
local POP_SCALE = 0.15       -- so viel wächst ein Symbol kurz an, wenn es fällig wird

-- Eigene Grafiken: weiße Formen mit weichem Rand, die im Code eingefärbt werden
local TEXTURE_FRAME = "FocusAbilities/textures/frame_glow.dds" -- abgerundeter Leuchtrahmen
local TEXTURE_RING = "FocusAbilities/textures/ring_atlas.dds"  -- Ring in 32 Füllständen, 8 x 4 Felder
local TEXTURE_DOT = "FocusAbilities/textures/dot_glow.dds"     -- leuchtender Punkt
local TEXTURE_SHADOW_ICON = "FocusAbilities/textures/shadow_square.dds" -- weiche dunkle Unterlage hinter einem Symbol
local TEXTURE_SHADOW_RING = "FocusAbilities/textures/shadow_round.dds"  -- weiche dunkle Unterlage hinter einem Ring
local CALM_SHADOW_FACTOR = 0.5       -- außerhalb des Kampfes ist die Unterlage nur halb so stark
local RING_BACK_ALPHA = 0.3          -- Deckkraft der leeren Ringspur
-- Option "Andere Leiste als Symbole": Größe und Versatz relativ zum Symbol der aktiven Leiste
local BACK_ICON_SCALE = 1
local BACK_ICON_OFFSET_X, BACK_ICON_OFFSET_Y = 0.22, 0.6
local RING_FRAMES, RING_COLUMNS, RING_ROWS = 32, 8, 4
local FRAME_TEXTURE_SCALE = 128 / 88 -- die Rahmengrafik ist 128 px groß, der Rahmen darin 88 px
local FRAME_PADDING = 0              -- der Rahmen sitzt genau auf der Kante des Symbols, ohne Lücke
local IDLE_FRAME_ALPHA = 0.28        -- Deckkraft des farblosen Rahmens im Ruhezustand
local RING_TEXTURE_SCALE = 64 / 45   -- ein Ringfeld ist 64 px groß, der Ring darin 45 px
local MUTED_ALPHA = 0.1      -- Deckkraft abgeschalteter Fertigkeiten
-- Abgeschaltete Fertigkeit der aktiven Leiste, hinter der ein Symbol der anderen Leiste liegt:
-- dunkle Kachel mit grauem Symbol, damit das hintere Symbol nicht wie das vordere aussieht
local MUTED_COVER_ALPHA = 0.8       -- Deckkraft der dunklen Kachel
local MUTED_COVERED_ICON_ALPHA = 0.3 -- Deckkraft des grauen Symbols darauf
local SECONDARY_ALPHA = 0.45 -- Deckkraft fälliger Fertigkeiten, die nicht als Nächstes dran sind
local CRUX_ABILITY_ID = 184220 -- Crux des Arkanisten
local CRUX_MAX = 3

FA.BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
FA.FIRST_SLOT = FIRST_SLOT
FA.ULT_SLOT = ULT_SLOT

FA.defaults =
{
    offsetX = 0,            -- Bogenmittelpunkt relativ zur Bildschirmmitte
    offsetY = 20,
    iconSize = 60,
    follow3d = true,        -- Bogen liegt als Kreis in der Spielwelt und folgt der Kamera
    radius3d = 1.5,        -- 3D-Modus: Abstand der Symbole vom Charakter in Metern
    height3d = 1.6,         -- 3D-Modus: Höhe des Kreises über dem Boden in Metern
    radius = 240,           -- ohne 3D: Radius des Bogens in Pixeln
    arcAngle = 140,         -- Öffnungswinkel in Grad (120 = Drittelkreis)
    tilt = 45,              -- Prozent: 100 = Kreis von oben, kleiner = flacher, wie am Boden liegend
    dotSize = 18,           -- Durchmesser der Ringe der inaktiven Leiste
    iconAlpha = 30,         -- Prozent: Deckkraft im Ruhezustand
    iconAlphaCombat = 55,   -- Prozent: Deckkraft im Ruhezustand, solange gekämpft oder ein Gegner anvisiert wird
    shadowStrength = 60,    -- Prozent: dunkle Unterlage hinter Symbolen und Ringen, 0 = aus
    leadActive = 1,         -- Sekunden Vorlauf für Fertigkeiten der aktiven Leiste
    leadOther = 2,          -- Sekunden Vorlauf für die andere Leiste (Leistenwechsel kostet Zeit)
    executeThreshold = 25,  -- Prozent Gegnerleben für "Ab x % Gegnerleben anbieten"
    highlightNext = true,   -- nur die dringendste Fertigkeit voll hervorheben
    showNumbers = false,
    showDecimals = false,
    showBackBar = true,
    backBarIcons = true,    -- andere Leiste als versetzte Symbole hinter der aktiven statt als Ringe
    showUltimate = true,
    showPotion = true,
    showDot = true,         -- Erneuern-Hinweis
    showUltReady = true,
    dotCombatOnly = true,
    pulse = true,
    hideOutOfCombat = false,
    hideActionBar = false,  -- normale Aktionsleiste des Spiels ausblenden
    useFallback = true,
    -- Einstellungen pro Fertigkeit, jeweils [abilityId] = Wert
    hidden = {},            -- abgeschaltet: fast unsichtbar, nie ein Hinweis
    afterExpiry = {},       -- erst nach Ablauf erneuern, keine Vorwarnung
    prebuff = {},           -- wie "vor Ablauf erneuern", zusätzlich schon vor dem Kampf anbieten
    alwaysOn = {},          -- muss immer aktiv sein (z. B. Banner)
    situational = {},       -- situativ, nie warnen oder erinnern
    atCrux = {},            -- erst bei 3 Crux anbieten
    atProc = {},            -- anbieten, wenn das Spiel die Fertigkeit aufleuchten lässt
    atExecute = {},         -- anbieten, wenn das Ziel wenig Leben hat
    timed = {},             -- Fertigkeit hatte schon einmal einen Timer ab 3 Sekunden
}

local sv
local window, root, moveBackdrop
local cameraControl         -- unsichtbares Hilfselement, über das die Kamera der Spielwelt ausgelesen wird
local REFERENCE_DISTANCE = 950 -- cm Kameraabstand, bei dem ein Symbol genau die eingestellte Größe hat
local MIN_3D_SCALE, MAX_3D_SCALE = 0.5, 2.2
local slots = {}            -- Liste aller Slot-Anzeigen
local slotLookup = {}       -- [bar][slotIndex] = Slot-Anzeige
local potionSlot            -- Anzeige für den Trank im Schnellzugriff
local nativeSeen = {}       -- [abilityId] = true, sobald das Spiel selbst einen Timer geliefert hat
local durationCache = {}    -- [abilityId] = Dauer in ms laut Tooltip
local unlocked = false
local ENGAGED_HOLD_MS = 2000 -- so lange bleibt die Anzeige nach Kampf oder Zielverlust noch sichtbar
local lastEngagedMs = -ENGAGED_HOLD_MS
local engaged = false        -- im Kampf oder gerade ein angreifbares Ziel anvisiert
local layoutDirty = true
local topBar = HOTBAR_CATEGORY_PRIMARY -- die Leiste, deren Symbole zu sehen sind (= aktive Leiste)

-- Zustände eines Slots
local STATE_IDLE = 1     -- nichts zu tun
local STATE_RUNNING = 2  -- Timer läuft, alles gut
local STATE_READY = 3    -- Ultimative oder Trank nutzbar (Gelegenheit, keine Pflicht)
local STATE_WARN = 4     -- läuft bald aus, jetzt erneuern
local STATE_OFFER = 5    -- wird angeboten (Crux, Proc, Gegnerleben), jetzt benutzen
local STATE_EXPIRED = 6  -- abgelaufen oder nicht aktiv, jetzt benutzen

local COLOR_RUNNING = { 1, 1, 1 }
local COLOR_READY = { 0.45, 0.9, 0.5 }
local COLOR_WARN = { 1, 0.82, 0.35 }
local COLOR_EXPIRED = { 1, 0.3, 0.25 }
local STATE_COLORS =
{
    [STATE_RUNNING] = COLOR_RUNNING,
    [STATE_READY] = COLOR_READY,
    [STATE_WARN] = COLOR_WARN,
    [STATE_OFFER] = COLOR_READY,
    [STATE_EXPIRED] = COLOR_EXPIRED,
}
-- Fällige Zustände und ihre Dringlichkeit bei gleicher Priorität
local DUE_WEIGHT =
{
    [STATE_EXPIRED] = 3,
    [STATE_WARN] = 1,
}

-- Liefert die echte Ability-ID eines Slots (auch für Schriftlehre-Fertigkeiten)
function FA.GetSlotAbilityId(slotIndex, bar)
    local id = GetSlotBoundId(slotIndex, bar)
    if not id or id == 0 then return 0 end
    if GetSlotType(slotIndex, bar) == ACTION_TYPE_CRAFTED_ABILITY then
        id = GetAbilityIdForCraftedAbilityId(id)
    end
    return id or 0
end

local function GetBaseDuration(abilityId)
    local duration = durationCache[abilityId]
    if duration == nil then
        duration = GetAbilityDuration(abilityId, nil, "player") or 0
        durationCache[abilityId] = duration
    end
    return duration
end

-- Wählt aus der Ring-Grafik den Füllstand 1..32 (32 = voller Ring)
local function SetRingFrame(texture, frameNumber)
    local n = zo_clamp(frameNumber, 1, RING_FRAMES) - 1
    local column, row = n % RING_COLUMNS, zo_floor(n / RING_COLUMNS)
    texture:SetTextureCoords(column / RING_COLUMNS, (column + 1) / RING_COLUMNS, row / RING_ROWS, (row + 1) / RING_ROWS)
end

-- Jeder Slot hat zwei Darstellungen:
--   Symbol (aktive Leiste): blasses Grundsymbol, farbiger "Füllstand" für die abgelaufene Zeit, Leuchtrahmen in Zustandsfarbe
--   Ring (andere Leiste): kleiner Ring unter dem Symbol, der sich mit der abgelaufenen Zeit füllt und bei "fällig" zum Punkt wird
local function CreateSlot(bar, slotIndex)
    local name = string.format("FocusAbilitiesSlot_%d_%d", bar, slotIndex)
    local control = WINDOW_MANAGER:CreateControl(name, root, CT_CONTROL)

    -- Dunkle, weich auslaufende Unterlage: hebt Symbol und Farben von hellen Effekten im Hintergrund ab
    local shadow = WINDOW_MANAGER:CreateControl(name .. "Shadow", control, CT_TEXTURE)
    shadow:SetAnchor(CENTER, control, CENTER, 0, 0)
    shadow:SetDrawLevel(0)
    shadow:SetColor(0, 0, 0, 0)

    -- Deckende dunkle Kachel: verdeckt bei abgeschalteten Fertigkeiten das Symbol der anderen Leiste dahinter
    local cover = WINDOW_MANAGER:CreateControl(name .. "Cover", control, CT_TEXTURE)
    cover:SetAnchorFill(control)
    cover:SetDrawLevel(1)
    cover:SetColor(0, 0, 0, 0)
    cover:SetHidden(true)

    local icon = WINDOW_MANAGER:CreateControl(name .. "Icon", control, CT_TEXTURE)
    icon:SetAnchorFill(control)
    icon:SetDrawLevel(2)

    -- Farbiger Teil des Symbols, wächst von unten
    local fill = WINDOW_MANAGER:CreateControl(name .. "Fill", control, CT_TEXTURE)
    fill:SetAnchor(BOTTOMLEFT, control, BOTTOMLEFT, 0, 0)
    fill:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, 0, 0)
    fill:SetDrawLevel(2)
    fill:SetHidden(true)

    -- Weicher, abgerundeter Leuchtrahmen um das Symbol
    local frame = WINDOW_MANAGER:CreateControl(name .. "Frame", control, CT_TEXTURE)
    frame:SetTexture(TEXTURE_FRAME)
    frame:SetAnchor(CENTER, control, CENTER, 0, 0)
    frame:SetDrawLevel(3)
    frame:SetHidden(true)

    -- Ring der anderen Leiste: blasse Spur, farbiger Füllstand und leuchtender Punkt für "fällig"
    local ringBack = WINDOW_MANAGER:CreateControl(name .. "RingBack", control, CT_TEXTURE)
    ringBack:SetTexture(TEXTURE_RING)
    ringBack:SetAnchorFill(control)
    ringBack:SetDrawLevel(1)
    SetRingFrame(ringBack, RING_FRAMES)

    local ring = WINDOW_MANAGER:CreateControl(name .. "Ring", control, CT_TEXTURE)
    ring:SetTexture(TEXTURE_RING)
    ring:SetAnchorFill(control)
    ring:SetDrawLevel(2)
    ring:SetHidden(true)

    local dot = WINDOW_MANAGER:CreateControl(name .. "Dot", control, CT_TEXTURE)
    dot:SetTexture(TEXTURE_DOT)
    dot:SetAnchorFill(control)
    dot:SetDrawLevel(3)
    dot:SetHidden(true)

    local timer = WINDOW_MANAGER:CreateControl(name .. "Timer", control, CT_LABEL)
    timer:SetAnchor(CENTER, control, CENTER, 0, 0)
    timer:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    timer:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    timer:SetDrawLevel(4)

    local stacks = WINDOW_MANAGER:CreateControl(name .. "Stacks", control, CT_LABEL)
    stacks:SetAnchor(BOTTOMRIGHT, control, BOTTOMRIGHT, -2, 0)
    stacks:SetColor(1, 1, 1, 0.8)
    stacks:SetDrawLevel(4)

    local slot =
    {
        bar = bar,
        index = slotIndex,
        control = control,
        shadow = shadow,
        cover = cover,
        icon = icon,
        fill = fill,
        frame = frame,
        ringBack = ringBack,
        ring = ring,
        dot = dot,
        shown = {},           -- aktuell gezeichnete Werte für weiche Übergänge
        pop = 0,              -- 1 = gerade fällig geworden, klingt ab
        wasDue = false,
        timer = timer,
        stacks = stacks,
        abilityId = 0,
        texture = nil,
        visible = false,
        isLine = false,
        width = 0,
        height = 0,
        endTime = nil,        -- eigenes Ablaufende in Spielzeit-ms
        total = nil,          -- Gesamtdauer des laufenden Timers in ms
        -- Ergebnis der Berechnung, wird danach gezeichnet
        muted = false,
        state = STATE_IDLE,
        fraction = 0,         -- 0 = gerade benutzt, 1 = wieder fällig
        text = nil,           -- Zahl auf dem Symbol
    }
    control:SetHidden(true)
    return slot
end

-- Feste 2D-Position auf dem Bogen: Winkel 0 = Mitte unten (dem Betrachter am nächsten), außen kleiner und höher.
-- Wird benutzt, wenn der 3D-Modus aus ist oder die Kamera keine Projektion erlaubt (z. B. Ego-Perspektive).
local function GetArcAngle(i, count)
    local halfArc = math.rad(sv.arcAngle) / 2
    return count > 1 and (-halfArc + 2 * halfArc * (i - 1) / (count - 1)) or 0, halfArc
end

local function GetArcPosition(i, count)
    local angle, halfArc = GetArcAngle(i, count)
    local x = sv.radius * math.sin(angle)
    local y = sv.radius * (sv.tilt / 100) * math.cos(angle)
    local depth = 0 -- 0 = vorne in der Mitte, 1 = ganz außen
    if halfArc > 0.01 then
        depth = (1 - math.cos(angle)) / (1 - math.cos(halfArc))
    end
    return x, y, 1 - (1 - EDGE_SCALE) * depth
end

-- 3D-Modus: Die Symbole liegen auf einem echten Kreis um den Charakter in der Spielwelt und werden
-- mit der Kamera auf den Bildschirm projiziert. Höhe, Abstand und Neigung der Kamera verändern den
-- Bogen dadurch von selbst so, als würden die Symbole um den Charakter schweben.
local cam = {} -- Kamera und Bogen-Achsen des aktuellen Bildes

local function UpdateCamera()
    Set3DRenderSpaceToCurrentCamera(cameraControl:GetName())
    local cX, cY, cZ = GuiRender3DPositionToWorldPosition(cameraControl:Get3DRenderSpaceOrigin())
    local fX, fY, fZ = cameraControl:Get3DRenderSpaceForward()
    local rX, rY, rZ = cameraControl:Get3DRenderSpaceRight()
    local uX, uY, uZ = cameraControl:Get3DRenderSpaceUp()
    if not cX or not fX or not rX or not uX then return false end

    -- Die drei Achsen der Kamera stehen senkrecht aufeinander und haben die Länge 1. Deshalb braucht es
    -- keine Matrix: Die Lage eines Punktes aus Sicht der Kamera ergibt sich direkt aus den Skalarprodukten
    -- seines Abstands zur Kamera mit diesen Achsen (siehe ProjectArcPoint).
    cam.rightX, cam.rightY, cam.rightZ = rX, rY, rZ
    cam.upX, cam.upY, cam.upZ = uX, uY, uZ
    cam.forwardX, cam.forwardY, cam.forwardZ = fX, fY, fZ
    cam.x, cam.y, cam.z = cX, cY, cZ

    -- Waagerechte Achsen des Bogens: "nah" zeigt vom Charakter zur unteren Bildschirmkante, "seit" nach rechts
    local nX, nZ = -(fX + uX), -(fZ + uZ)
    local nLength = zo_sqrt(nX * nX + nZ * nZ)
    local sLength = zo_sqrt(rX * rX + rZ * rZ)
    if nLength < 0.001 or sLength < 0.001 then return false end
    cam.nearX, cam.nearZ = nX / nLength, nZ / nLength
    cam.sideX, cam.sideZ = rX / sLength, rZ / sLength

    local _, pX, pY, pZ = GetUnitRawWorldPosition("player")
    if not pX then return false end
    cam.playerX, cam.playerY, cam.playerZ = pX, pY + sv.height3d * 100, pZ
    cam.uiWidth, cam.uiHeight = GuiRoot:GetDimensions()
    return true
end

-- Projiziert den Punkt des Weltkreises beim Winkel "angle" auf den Bildschirm (relativ zur Bildschirmmitte).
-- Liefert nil, wenn der Punkt hinter der Kamera liegt.
local function ProjectArcPoint(angle)
    local radius = sv.radius3d * 100
    local cosA, sinA = math.cos(angle), math.sin(angle)
    local wX = cam.playerX + radius * (cosA * cam.nearX + sinA * cam.sideX)
    local wY = cam.playerY
    local wZ = cam.playerZ + radius * (cosA * cam.nearZ + sinA * cam.sideZ)

    -- Abstand des Punktes zur Kamera, zerlegt in "nach rechts", "nach oben" und "nach vorne" aus Sicht der Kamera
    local dX, dY, dZ = wX - cam.x, wY - cam.y, wZ - cam.z
    local viewRight = dX * cam.rightX + dY * cam.rightY + dZ * cam.rightZ
    local viewUp = dX * cam.upX + dY * cam.upY + dZ * cam.upZ
    local viewDepth = dX * cam.forwardX + dY * cam.forwardY + dZ * cam.forwardZ
    if viewDepth <= 10 then return nil end

    -- Breite und Höhe des sichtbaren Ausschnitts in dieser Tiefe entsprechen der vollen Bildschirmgröße
    local frustumWidth, frustumHeight = GetWorldDimensionsOfViewFrustumAtDepth(viewDepth)
    if not frustumWidth or frustumWidth <= 0 or frustumHeight <= 0 then return nil end

    local distance = zo_sqrt(dX * dX + dY * dY + dZ * dZ)
    local scale = zo_clamp(REFERENCE_DISTANCE / zo_max(distance, 1), MIN_3D_SCALE, MAX_3D_SCALE)
    return viewRight / frustumWidth * cam.uiWidth, -viewUp / frustumHeight * cam.uiHeight, scale
end

local placements = {} -- [Spalte] = { x, y, scale }, wird wiederverwendet

local function ComputePlacements(count)
    local use3d = sv.follow3d and UpdateCamera()
    for i = 1, count do
        local placement = placements[i]
        if not placement then
            placement = {}
            placements[i] = placement
        end
        if use3d then
            local x, y, scale = ProjectArcPoint((GetArcAngle(i, count)))
            if x then
                placement.x, placement.y, placement.scale = x, y, scale
            else
                use3d = false
            end
        end
    end
    if not use3d then
        for i = 1, count do
            local placement = placements[i]
            placement.x, placement.y, placement.scale = GetArcPosition(i, count)
        end
    end
end

-- Setzt Position und Größe eines Slots. "full" = auch Darstellung und Übergänge zurücksetzen.
local function PlaceSlot(slot, placement, full)
    local isBack = slot ~= potionSlot and slot.bar ~= topBar
    local isLine = isBack and not sv.backBarIcons
    local x, y, scale = placement.x, placement.y, placement.scale
    local slotSize = zo_round(sv.iconSize * scale)
    local control = slot.control
    control:ClearAnchors()
    if isBack and not isLine then
        -- Andere Leiste als Symbole: etwas kleiner, nach rechts unten versetzt und hinter der aktiven Leiste
        local frontSize = slotSize
        slotSize = zo_round(frontSize * BACK_ICON_SCALE)
        slot.width, slot.height = slotSize, slotSize
        control:SetAnchor(CENTER, window, TOP, x + frontSize * BACK_ICON_OFFSET_X, y + frontSize * BACK_ICON_OFFSET_Y)
        local frameSize = slotSize * FRAME_TEXTURE_SCALE
        slot.frame:SetDimensions(frameSize, frameSize)
        slot.shadow:SetDimensions(frameSize, frameSize)
    elseif isLine then
        -- Der sichtbare Ring hat den eingestellten Durchmesser; die Grafik ist wegen des Leuchtrands größer
        local ringSize = sv.dotSize * scale
        slot.width, slot.height = ringSize * RING_TEXTURE_SCALE, ringSize * RING_TEXTURE_SCALE
        control:SetAnchor(CENTER, window, TOP, x, y + slotSize / 2 + RING_GAP * scale + ringSize / 2)
        slot.shadow:SetDimensions(slot.width, slot.height)
    else
        slot.width, slot.height = slotSize, slotSize
        control:SetAnchor(CENTER, window, TOP, x, y)
        local frameSize = (slotSize + 2 * FRAME_PADDING) * FRAME_TEXTURE_SCALE
        slot.frame:SetDimensions(frameSize, frameSize)
        slot.shadow:SetDimensions(frameSize, frameSize)
    end
    control:SetDimensions(slot.width, slot.height)

    local modeChanged = slot.isLine ~= isLine
    slot.isLine = isLine
    if full or modeChanged then
        control:SetScale(1)
        -- Wechselt die Darstellung (Leistenwechsel), beginnen die Übergänge neu statt quer zu blenden
        if modeChanged then
            slot.shown = {}
            slot.pop = 0
        end
        slot.shadow:SetTexture(isLine and TEXTURE_SHADOW_RING or TEXTURE_SHADOW_ICON)
        -- Die aktive Leiste liegt immer vor der anderen
        local depth = isBack and 0 or 10
        slot.shadow:SetDrawLevel(depth)
        slot.cover:SetDrawLevel(depth + 1)
        slot.icon:SetDrawLevel(depth + 2)
        slot.ringBack:SetDrawLevel(depth + 2)
        slot.fill:SetDrawLevel(depth + 3)
        slot.ring:SetDrawLevel(depth + 3)
        slot.frame:SetDrawLevel(depth + 4)
        slot.dot:SetDrawLevel(depth + 4)
        slot.timer:SetDrawLevel(depth + 5)
        slot.stacks:SetDrawLevel(depth + 5)
        slot.cover:SetHidden(true)
        slot.icon:SetHidden(isLine)
        slot.ringBack:SetHidden(not isLine)
        slot.ring:SetHidden(true)
        slot.dot:SetHidden(true)
        slot.fill:SetHidden(true)
        slot.frame:SetHidden(true)
        slot.stacks:SetHidden(isLine)
        slot.fontSize = nil
    end

    -- Schriftgröße nur anpassen, wenn sich die Symbolgröße merklich geändert hat (im 3D-Modus ändert sie sich laufend)
    local fontSize = zo_round(slotSize / 4) * 4
    if fontSize ~= slot.fontSize then
        slot.fontSize = fontSize
        slot.timer:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", zo_max(8, zo_round(fontSize * (isLine and 0.3 or 0.42)))))
        slot.stacks:SetFont(string.format("$(MEDIUM_FONT)|%d|soft-shadow-thin", zo_max(10, zo_round(fontSize * 0.26))))
    end
end

-- Feste Spalten: der Trank ganz links (wie auf der normalen Aktionsleiste), dann eine Spalte je Slot-Nummer.
-- Die Spalten hängen nur von den Einstellungen ab, nie davon, welche Fertigkeiten gerade angezeigt werden.
-- So sitzt der Ring von Slot 3 der anderen Leiste immer unter dem Symbol von Slot 3 der aktiven Leiste.
local function Layout(full)
    local firstColumn = sv.showPotion and 1 or 0
    local count = firstColumn + (sv.showUltimate and ULT_SLOT or (ULT_SLOT - 1)) - FIRST_SLOT + 1
    ComputePlacements(count)

    for _, slot in ipairs(slots) do
        local placement = slot.visible and placements[firstColumn + slot.index - FIRST_SLOT + 1]
        if placement then
            PlaceSlot(slot, placement, full)
        end
    end
    if potionSlot.visible and placements[1] then
        PlaceSlot(potionSlot, placements[1], full)
    end

    if full then
        layoutDirty = false
        -- Größe des Rahmens, der beim Verschieben zu sehen ist
        local halfArc = math.rad(sv.arcAngle) / 2
        window:SetDimensions(2 * sv.radius * math.sin(halfArc) + sv.iconSize,
            sv.radius * sv.tilt / 100 + sv.iconSize + RING_GAP + sv.dotSize)
    end
end

local function IsSlotEnabled(slot, abilityId)
    if abilityId == 0 then return false end
    if slot.index == ULT_SLOT and not sv.showUltimate then return false end
    if slot.bar ~= topBar and not sv.showBackBar then return false end
    return true
end

-- Aktive Effekte auf dem Spieler, höchstens viermal pro Sekunde neu eingelesen
local buffIds, buffNames, abilityNames = {}, {}, {}
local lastBuffScanMs = -1000
local cruxCount = 0

local function ScanBuffs(nowMs)
    if nowMs - lastBuffScanMs < 250 then return end
    lastBuffScanMs = nowMs
    ZO_ClearTable(buffIds)
    ZO_ClearTable(buffNames)
    cruxCount = 0
    for i = 1, GetNumBuffs("player") do
        local buffName, _, _, _, stackCount, _, _, _, _, _, buffAbilityId = GetUnitBuffInfo("player", i)
        if buffAbilityId then buffIds[buffAbilityId] = true end
        if buffAbilityId == CRUX_ABILITY_ID then cruxCount = stackCount or 0 end
        if buffName and buffName ~= "" then buffNames[zo_strformat("<<1>>", buffName)] = true end
    end
end

-- Ist eine umschaltbare Fertigkeit gerade an? Geprüft wird der Schalter-Zustand des Slots
-- und zusätzlich, ob ein Effekt mit derselben ID oder demselben Namen auf dem Spieler liegt.
local function IsAbilityActive(slot, abilityId, nowMs)
    if IsSlotToggled(slot.index, slot.bar) then return true end
    ScanBuffs(nowMs)
    if buffIds[abilityId] then return true end
    local name = abilityNames[abilityId]
    if not name then
        name = zo_strformat("<<1>>", GetAbilityName(abilityId))
        abilityNames[abilityId] = name
    end
    return buffNames[name] == true
end

local function IsUltimateReady(slot)
    if slot.index ~= ULT_SLOT or not sv.showUltReady then return false end
    local cost = GetSlotAbilityCost(slot.index, COMBAT_MECHANIC_FLAGS_ULTIMATE, slot.bar)
    return cost > 0 and GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) >= cost
end

-- Leben des anvisierten Gegners in Prozent, sonst das des ersten Bosses; nil, wenn es kein Ziel gibt
local function GetUnitHealthPercent(unitTag)
    if not DoesUnitExist(unitTag) or IsUnitDead(unitTag) then return nil end
    local current, maximum = GetUnitPower(unitTag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if not maximum or maximum <= 0 then return nil end
    return current / maximum * 100
end

local function GetTargetHealthPercent()
    if IsUnitAttackable("reticleover") then
        local percent = GetUnitHealthPercent("reticleover")
        if percent then return percent end
    end
    return GetUnitHealthPercent("boss1")
end

-- Vorlauf in ms: Wie lange vor Ablauf soll die Fertigkeit schon als "jetzt erneuern" gelten?
-- Fertigkeiten der anderen Leiste brauchen mehr, weil erst die Leiste gewechselt werden muss.
local function GetLeadMs(slot)
    return (slot.bar == topBar and sv.leadActive or sv.leadOther) * 1000
end

-- Schritt 1: Zustand eines Slots berechnen (noch nichts zeichnen)
local function ComputeSlot(slot, nowMs, inCombat)
    local bar, index = slot.bar, slot.index
    local abilityId = FA.GetSlotAbilityId(index, bar)

    if abilityId ~= slot.abilityId then
        slot.abilityId = abilityId
        slot.endTime = nil
        slot.total = nil
    end

    local visible = IsSlotEnabled(slot, abilityId)
    local texture = visible and GetSlotTexture(index, bar) or nil
    if texture == "" then
        texture = nil
        visible = false
    end

    if visible ~= slot.visible then
        slot.visible = visible
        slot.control:SetHidden(not visible)
        layoutDirty = true
    end
    if not visible then return end

    if texture ~= slot.texture then
        slot.texture = texture
        slot.icon:SetTexture(texture)
        slot.fill:SetTexture(texture)
    end

    slot.state, slot.fraction, slot.text = STATE_IDLE, 0, nil
    slot.plain = sv.situational[abilityId] == true
    -- Abgeschaltete Fertigkeit: behält ihren Platz, ist aber fast unsichtbar und zeigt nie etwas an
    slot.muted = sv.hidden[abilityId] == true
    if slot.muted then return end

    local mayRemind = sv.showDot and (inCombat or not sv.dotCombatOnly)

    -- "Bei 3 Crux anbieten" (z. B. Strahl des Arkanisten): füllt sich je Crux um ein Drittel
    if sv.atCrux[abilityId] then
        ScanBuffs(nowMs)
        if cruxCount >= CRUX_MAX then
            slot.state = STATE_OFFER
        elseif cruxCount > 0 then
            slot.state, slot.fraction = STATE_RUNNING, cruxCount / CRUX_MAX
            slot.text = tostring(cruxCount)
        end
        return
    end

    -- "Bei Proc anbieten": das Spiel lässt die Fertigkeit auf der Aktionsleiste aufleuchten
    if sv.atProc[abilityId] then
        if ActionSlotHasActivationHighlight(index, bar) then
            slot.state = STATE_OFFER
        end
        return
    end

    -- "Ab x % Gegnerleben anbieten" (Hinrichtungs-Fertigkeiten)
    if sv.atExecute[abilityId] then
        if inCombat then
            local percent = GetTargetHealthPercent()
            if percent and percent <= sv.executeThreshold then
                slot.state = STATE_OFFER
            end
        end
        return
    end

    -- Restzeit: Der Timer des Spiels wird als eigenes Ablaufende gemerkt und selbst weitergezählt.
    -- Meldet das Spiel zwischendurch nichts (inaktive Leiste, anderes Ziel), läuft er trotzdem weiter.
    local native = GetActionSlotEffectTimeRemaining(index, bar)
    if native > 0 then
        nativeSeen[abilityId] = true
        local newEnd = nowMs + native
        -- Neuer oder erneuerter Timer: Gesamtdauer für den Füllstand merken
        if not slot.endTime or zo_abs(newEnd - slot.endTime) > 500 then
            local total = GetActionSlotEffectDuration(index, bar)
            slot.total = total >= native and total or native
        end
        slot.endTime = newEnd
    end
    local remain = 0
    if slot.endTime then
        remain = slot.endTime - nowMs
        if remain <= 0 or remain > MAX_SHOWN_MS then
            remain = 0
            slot.endTime = nil
        end
    end
    -- Dauerhaft merken, dass diese Fertigkeit einen echten Timer hat (für die Erinnerung ab Kampfbeginn).
    -- Kurze Nebeneffekte unter 3 Sekunden zählen nicht, sonst würden Spam-Fertigkeiten ständig angemahnt.
    if remain > 0 and (slot.total or 0) >= MIN_TIMED_DURATION_MS and not sv.timed[abilityId] then
        sv.timed[abilityId] = true
    end

    local leadMs = GetLeadMs(slot)
    local situational = sv.situational[abilityId]
    if remain > 0 then
        slot.fraction = zo_clamp(1 - remain / zo_max(slot.total or remain, 1), 0, 1)
        if sv.showDot and remain <= leadMs and not sv.afterExpiry[abilityId] and not situational
            and (slot.total or 0) >= MIN_TIMED_DURATION_MS then
            slot.state = STATE_WARN
        else
            slot.state = STATE_RUNNING
        end
        if sv.showNumbers then
            if sv.showDecimals and remain <= leadMs then
                slot.text = string.format("%.1f", remain / 1000)
            else
                slot.text = string.format("%d", zo_ceil(remain / 1000))
            end
        end
    elseif sv.alwaysOn[abilityId] then
        -- "Muss immer aktiv sein" (z. B. Banner): Erinnerung, sobald die Fertigkeit nicht an ist
        if mayRemind and not IsAbilityActive(slot, abilityId, nowMs) then
            slot.state = STATE_EXPIRED
        end
    elseif sv.prebuff[abilityId] and not inCombat then
        -- "Prebuff": schon vor dem Kampf anbieten, sobald ein angreifbares Ziel anvisiert ist
        if sv.showDot and engaged then
            slot.state = STATE_OFFER
        end
    elseif index ~= ULT_SLOT and mayRemind and not situational
        and (sv.prebuff[abilityId] or sv.timed[abilityId] or GetBaseDuration(abilityId) >= MIN_TIMED_DURATION_MS) then
        slot.state = STATE_EXPIRED
    end

    if slot.state <= STATE_RUNNING and IsUltimateReady(slot) then
        slot.state = STATE_READY
    end
end

-- Schritt 2: Welche fällige Fertigkeit ist als Nächstes dran?
-- Reihenfolge: Dringlichkeit (abgelaufen, angeboten, läuft gleich aus), dann aktive Leiste, dann Slot-Nummer.
local function FindNextSlot()
    local best, bestKey
    for _, slot in ipairs(slots) do
        local weight = slot.visible and not slot.muted and DUE_WEIGHT[slot.state]
        if weight then
            local key = (3 - weight) * 100 + (slot.bar == topBar and 0 or 10) + slot.index
            if not bestKey or key < bestKey then
                best, bestKey = slot, key
            end
        end
    end
    return best
end

-- Schritt 3: zeichnen. "strong" = als Nächstes dran (voll hervorgehoben), sonst nur dezent markiert.

-- Weicher Übergang: nähert den gezeichneten Wert schrittweise dem Zielwert an
local function Smooth(slot, key, target)
    local value = slot.shown[key]
    if value == nil or zo_abs(target - value) < 0.01 then
        value = target
    else
        value = value + (target - value) * SMOOTHING
    end
    slot.shown[key] = value
    return value
end

-- Angebotene Fertigkeiten (Proc, Crux, Gegnerleben) und Ultimative/Trank bereit stehen außerhalb
-- der Reihenfolge und werden immer voll sichtbar gezeigt
local function IsStrong(state, strong)
    return strong or state == STATE_READY or state == STATE_OFFER
end

local function Pulses(state)
    return state == STATE_EXPIRED or state == STATE_OFFER
end

-- Liegt hinter diesem Symbol der aktiven Leiste ein sichtbares, nicht abgeschaltetes Symbol der anderen Leiste?
local function HasBackIconBehind(slot)
    if slot == potionSlot or slot.bar ~= topBar or not sv.backBarIcons then return false end
    for _, bar in ipairs(FA.BARS) do
        if bar ~= slot.bar then
            local other = slotLookup[bar][slot.index]
            if other and other.visible and not other.muted then return true end
        end
    end
    return false
end

local function RenderIcon(slot, pulse, strong)
    local icon, fill, frame = slot.icon, slot.fill, slot.frame
    local state, fraction = slot.state, slot.fraction
    strong = IsStrong(state, strong)
    icon:SetColor(1, 1, 1)

    -- Im Kampf (oder mit anvisiertem Gegner) sind die ruhenden Symbole kräftiger, weil dann Effekte dahinter liegen
    local idleAlpha = (engaged and zo_max(sv.iconAlpha, sv.iconAlphaCombat) or sv.iconAlpha) / 100
    local iconAlpha, desaturation, fillAlpha = idleAlpha, 0.9, 0
    local covered = slot.muted and HasBackIconBehind(slot)
    if covered then
        iconAlpha, desaturation = MUTED_COVERED_ICON_ALPHA, 1
    elseif slot.muted then
        iconAlpha, desaturation = MUTED_ALPHA, 1
    elseif state == STATE_EXPIRED or state == STATE_OFFER or state == STATE_READY then
        -- Benutzen: Symbol in Originalfarben; voll sichtbar, wenn es als Nächstes dran ist
        iconAlpha, desaturation = strong and 1 or zo_max(SECONDARY_ALPHA, idleAlpha), 0
    elseif slot.plain then
        -- Situative Fertigkeit: immer voll sichtbar in Originalfarben, aber ohne farbigen Rahmen oder Pulsieren
        iconAlpha, desaturation = 1, 0
    elseif fraction >= 0.02 then
        -- Grundsymbol blass und grau, darüber der farbige Teil, der mit der abgelaufenen Zeit von unten wächst
        fillAlpha = 0.9
        fill:SetTextureCoords(0, 1, 1 - fraction, 1)
        fill:SetHeight(zo_max(1, slot.height * fraction))
    end

    icon:SetAlpha(Smooth(slot, "iconAlpha", iconAlpha))
    icon:SetDesaturation(Smooth(slot, "desaturation", desaturation))
    fillAlpha = Smooth(slot, "fillAlpha", fillAlpha)
    fill:SetAlpha(fillAlpha)
    fill:SetHidden(fillAlpha < 0.01)

    local coverAlpha = Smooth(slot, "coverAlpha", covered and MUTED_COVER_ALPHA or 0)
    slot.cover:SetColor(0, 0, 0, coverAlpha)
    slot.cover:SetHidden(coverAlpha < 0.01)

    -- Jedes Symbol trägt immer einen Rahmen, damit es nie als nackte eckige Kachel dasteht:
    -- dezent und farblos im Ruhezustand, farbig und leuchtend bei Handlungsbedarf
    local color, frameAlpha = COLOR_RUNNING, IDLE_FRAME_ALPHA
    if slot.muted then
        frameAlpha = covered and IDLE_FRAME_ALPHA or MUTED_ALPHA
    elseif state > STATE_RUNNING then
        color = STATE_COLORS[state]
        frameAlpha = strong and 1 or SECONDARY_ALPHA
    end
    frameAlpha = Smooth(slot, "frameAlpha", frameAlpha)
    if strong and Pulses(state) then
        frameAlpha = frameAlpha * pulse
    end
    frame:SetColor(color[1], color[2], color[3], frameAlpha)
    frame:SetHidden(false)
end

-- Ring der anderen Leiste: füllt sich im Uhrzeigersinn mit der abgelaufenen Zeit,
-- bei "fällig" oder "angeboten" wird daraus ein leuchtender Punkt
local function RenderRing(slot, pulse, strong)
    local ring, dot = slot.ring, slot.dot
    local state = slot.state
    strong = IsStrong(state, strong)
    slot.ringBack:SetColor(1, 1, 1, slot.muted and 0.06 or RING_BACK_ALPHA)

    local color = not slot.muted and STATE_COLORS[state] or nil
    local ringAlpha, dotAlpha = 0, 0
    if color then
        if state == STATE_RUNNING then
            ringAlpha = 0.6
        elseif state == STATE_WARN then
            ringAlpha = strong and 1 or SECONDARY_ALPHA + 0.15
        else
            dotAlpha = strong and 1 or SECONDARY_ALPHA
        end
    end

    -- Situative Fertigkeit: immer ein voller, farbloser Ring ohne besondere Kennzeichnung
    local plain = slot.plain and not slot.muted and state <= STATE_RUNNING
    if plain then
        ringAlpha = 0.6
    end
    ringAlpha = Smooth(slot, "ringAlpha", ringAlpha)
    if plain then
        slot.ringColor = COLOR_RUNNING
        SetRingFrame(ring, RING_FRAMES)
    elseif color and (state == STATE_RUNNING or state == STATE_WARN) then
        slot.ringColor = color
        SetRingFrame(ring, zo_ceil(slot.fraction * RING_FRAMES))
    end
    if slot.ringColor and ringAlpha >= 0.01 then
        ring:SetColor(slot.ringColor[1], slot.ringColor[2], slot.ringColor[3], ringAlpha)
        ring:SetHidden(false)
    else
        ring:SetHidden(true)
    end

    dotAlpha = Smooth(slot, "dotAlpha", dotAlpha)
    if color and state > STATE_RUNNING and state ~= STATE_WARN then
        slot.dotColor = color
        if strong and Pulses(state) then
            dotAlpha = dotAlpha * pulse
        end
    end
    if slot.dotColor and dotAlpha >= 0.01 then
        dot:SetColor(slot.dotColor[1], slot.dotColor[2], slot.dotColor[3], dotAlpha)
        dot:SetHidden(false)
    else
        dot:SetHidden(true)
    end
end

local function RenderSlot(slot, pulse, strong)
    if not slot.visible then return end

    -- Kurzes Anwachsen in dem Moment, in dem eine Fertigkeit voll hervorgehoben fällig wird
    local due = not slot.muted and Pulses(slot.state) and IsStrong(slot.state, strong)
    if due and not slot.wasDue then
        slot.pop = 1
    end
    slot.wasDue = due
    if slot.pop > 0.02 then
        slot.pop = slot.pop * 0.8
        slot.control:SetScale(1 + POP_SCALE * slot.pop)
    elseif slot.pop ~= 0 then
        slot.pop = 0
        slot.control:SetScale(1)
    end

    -- Dunkle Unterlage: im Kampf voll, sonst zurückgenommen, bei abgeschalteten Fertigkeiten gar nicht
    local shadowAlpha = 0
    if not slot.muted then
        shadowAlpha = sv.shadowStrength / 100 * (engaged and 1 or CALM_SHADOW_FACTOR)
    end
    shadowAlpha = Smooth(slot, "shadowAlpha", shadowAlpha)
    slot.shadow:SetColor(0, 0, 0, shadowAlpha)
    slot.shadow:SetHidden(shadowAlpha < 0.01)

    if slot.isLine then
        RenderRing(slot, pulse, strong)
        slot.timer:SetText("")
    else
        RenderIcon(slot, pulse, strong)
        if slot.text then
            slot.timer:SetText(slot.text)
            if slot.state == STATE_WARN then
                slot.timer:SetColor(COLOR_WARN[1], COLOR_WARN[2], COLOR_WARN[3], 1)
            else
                slot.timer:SetColor(1, 1, 1, 0.8)
            end
        else
            slot.timer:SetText("")
        end

        local stackCount = 0
        if slot ~= potionSlot and not slot.muted then
            stackCount = GetActionSlotEffectStackCount(slot.index, slot.bar)
        end
        slot.stacks:SetText(stackCount > 0 and tostring(stackCount) or "")
    end
end

-- Trank (aktueller Schnellzugriff): füllt sich während der Abklingzeit, grüner Rahmen = im Kampf wieder nutzbar
local function ComputePotion(inCombat)
    local slot = potionSlot
    local quickslot = GetCurrentQuickslot()
    local texture = sv.showPotion and GetSlotTexture(quickslot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL) or nil
    local visible = texture ~= nil and texture ~= ""

    if visible ~= slot.visible then
        slot.visible = visible
        slot.control:SetHidden(not visible)
        layoutDirty = true
    end
    if not visible then return end

    if texture ~= slot.texture then
        slot.texture = texture
        slot.icon:SetTexture(texture)
        slot.fill:SetTexture(texture)
    end

    local remain, duration, isGlobal = GetSlotCooldownInfo(quickslot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    remain, duration = remain or 0, duration or 0
    -- Die kurze allgemeine Abklingzeit nach jeder Fertigkeit ist keine Trank-Abklingzeit
    if isGlobal or duration < 2000 then
        remain = 0
    end

    slot.state, slot.fraction, slot.text = STATE_IDLE, 0, nil
    if remain > 0 then
        slot.state = STATE_RUNNING
        slot.fraction = zo_clamp(1 - remain / duration, 0, 1)
        if sv.showNumbers then
            slot.text = string.format("%d", zo_ceil(remain / 1000))
        end
    elseif sv.showDot and (inCombat or not sv.dotCombatOnly) then
        slot.state = STATE_READY
    end
end

local function UpdateAll(nowMs, inCombat, pulse)
    for _, slot in ipairs(slots) do
        ComputeSlot(slot, nowMs, inCombat)
    end
    ComputePotion(inCombat)

    local nextSlot = sv.highlightNext and FindNextSlot() or nil
    for _, slot in ipairs(slots) do
        RenderSlot(slot, pulse, not sv.highlightNext or slot == nextSlot)
    end
    RenderSlot(potionSlot, pulse, true)
end

local function OnUpdate()
    local inCombat = IsUnitInCombat("player")
    local nowMs = GetGameTimeMilliseconds()

    -- "Nur im Kampf anzeigen": sichtbar im Kampf und sobald ein angreifbares Ziel anvisiert ist.
    -- Danach bleibt die Anzeige noch kurz stehen, damit sie beim Umsehen nicht flackert.
    if inCombat or unlocked or (IsUnitAttackable("reticleover") and not IsUnitDead("reticleover")) then
        lastEngagedMs = nowMs
    end
    engaged = nowMs - lastEngagedMs <= ENGAGED_HOLD_MS
    local hideRoot = sv.hideOutOfCombat and not engaged
    root:SetHidden(hideRoot)
    if hideRoot then return end

    local activeBar = GetActiveHotbarCategory()
    -- Bei Sonderleisten (z. B. Werwolf) bleibt die zuletzt aktive Leiste sichtbar
    if slotLookup[activeBar] and activeBar ~= topBar then
        topBar = activeBar
        layoutDirty = true
    end

    -- Sanftes Pulsieren zwischen 55 % und 100 % für die Fertigkeit, die als Nächstes dran ist
    local pulse = 1
    if sv.pulse then
        pulse = 0.775 + 0.225 * math.sin(nowMs / PULSE_PERIOD_MS * 2 * math.pi)
    end

    UpdateAll(nowMs, inCombat, pulse)
    if layoutDirty then
        Layout(true)
        -- Nach einer Neuanordnung sofort neu zeichnen, damit nichts für einen Moment falsch aussieht
        UpdateAll(nowMs, inCombat, pulse)
    end
end

-- Ersatz-Timer: Liefert das Spiel für eine Fertigkeit keinen eigenen Timer, zählt die Dauer aus der Beschreibung
local function OnAbilityUsed(_, slotIndex)
    if not sv.useFallback then return end
    if slotIndex < FIRST_SLOT or slotIndex > ULT_SLOT then return end
    local barSlots = slotLookup[GetActiveHotbarCategory()]
    if not barSlots then return end

    local slot = barSlots[slotIndex]
    local abilityId = FA.GetSlotAbilityId(slotIndex, slot.bar)
    if abilityId == 0 or nativeSeen[abilityId] then return end

    local duration = GetBaseDuration(abilityId)
    if duration >= MIN_TIMED_DURATION_MS and duration <= MAX_SHOWN_MS then
        slot.endTime = GetGameTimeMilliseconds() + duration
        slot.total = duration
    end
end

-- /fa debug: gibt den Zustand aller Slots im Chat aus
function FA.PrintDebug()
    local nowMs = GetGameTimeMilliseconds()
    lastBuffScanMs = -1000
    ScanBuffs(nowMs)
    local percent = GetTargetHealthPercent()
    d(string.format("[FocusAbilities] Kampf=%s, aktive Leiste=%s, Hinweis=%s, nurImKampf=%s, Crux=%d, Zielleben=%s",
        tostring(IsUnitInCombat("player")), tostring(GetActiveHotbarCategory()), tostring(sv.showDot),
        tostring(sv.dotCombatOnly), cruxCount, percent and string.format("%d%%", percent) or "-"))
    for _, slot in ipairs(slots) do
        local id = slot.abilityId
        if id ~= 0 then
            d(string.format("L%d S%d %s (%d): zustand=%d spiel=%d eigen=%d gesamt=%d hatTimer=%s dauer=%d vorlauf=%d proc=%s an=%s",
                slot.bar, slot.index, GetAbilityName(id), id, slot.state,
                GetActionSlotEffectTimeRemaining(slot.index, slot.bar),
                slot.endTime and (slot.endTime - nowMs) or 0, slot.total or 0,
                tostring(sv.timed[id] or false), GetBaseDuration(id),
                GetLeadMs(slot),
                tostring(ActionSlotHasActivationHighlight and ActionSlotHasActivationHighlight(slot.index, slot.bar) or false),
                tostring(IsAbilityActive(slot, id, nowMs))))
        end
    end
end

-- Die obere Mitte des Fensters ist der Mittelpunkt des Bogens
local function ApplyPosition()
    window:ClearAnchors()
    window:SetAnchor(TOP, GuiRoot, CENTER, sv.offsetX, sv.offsetY)
end

local function OnMoveStop()
    local x = window:GetCenter()
    local rootX, rootY = GuiRoot:GetCenter()
    sv.offsetX = zo_round(x - rootX)
    sv.offsetY = zo_round(window:GetTop() - rootY)
    ApplyPosition()
end

function FA.IsUnlocked()
    return unlocked
end

function FA.SetUnlocked(value)
    unlocked = value
    window:SetMovable(value)
    window:SetMouseEnabled(value)
    moveBackdrop:SetHidden(not value)
end

function FA.ResetPosition()
    sv.offsetX = FA.defaults.offsetX
    sv.offsetY = FA.defaults.offsetY
    ApplyPosition()
end

-- Blendet die normale Aktionsleiste des Spiels aus oder wieder ein
function FA.ApplyActionBarVisibility()
    ACTION_BAR_FRAGMENT:SetHiddenForReason(FA.name, sv.hideActionBar == true)
end

-- Nach Änderungen in den Einstellungen aufrufen
function FA.Refresh()
    FA.ApplyActionBarVisibility()
    layoutDirty = true
    OnUpdate()
end

local function CreateUI()
    window = WINDOW_MANAGER:CreateTopLevelWindow("FocusAbilitiesWindow")
    window:SetMouseEnabled(false)
    window:SetMovable(false)
    window:SetHandler("OnMoveStop", OnMoveStop)
    ApplyPosition()

    moveBackdrop = WINDOW_MANAGER:CreateControl("FocusAbilitiesWindowBackdrop", window, CT_BACKDROP)
    moveBackdrop:SetAnchor(TOPLEFT, window, TOPLEFT, -6, -6)
    moveBackdrop:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, 6, 6)
    moveBackdrop:SetCenterColor(0, 0, 0, 0.45)
    moveBackdrop:SetEdgeColor(1, 0.8, 0.2, 0.9)
    moveBackdrop:SetEdgeTexture("", 1, 1, 2)
    moveBackdrop:SetHidden(true)

    root = WINDOW_MANAGER:CreateControl("FocusAbilitiesRoot", window, CT_CONTROL)
    root:SetAnchorFill(window)

    for _, bar in ipairs(FA.BARS) do
        slotLookup[bar] = {}
        for slotIndex = FIRST_SLOT, ULT_SLOT do
            local slot = CreateSlot(bar, slotIndex)
            slotLookup[bar][slotIndex] = slot
            slots[#slots + 1] = slot
        end
    end

    potionSlot = CreateSlot(99, 0)

    -- Hilfselement für die Kamera-Abfrage im 3D-Modus
    cameraControl = WINDOW_MANAGER:CreateControl("FocusAbilitiesCamera", GuiRoot, CT_CONTROL)
    cameraControl:SetAnchorFill(GuiRoot)
    cameraControl:Create3DRenderSpace()
    cameraControl:SetHidden(true)

    -- Im 3D-Modus folgen die Positionen der Kamera in jedem Bild, nicht nur 20-mal pro Sekunde
    window:SetHandler("OnUpdate", function()
        if sv.follow3d and not layoutDirty and not root:IsHidden() then
            Layout(false)
        end
    end)

    -- Nur im normalen Spiel-HUD anzeigen, nicht in Menüs
    local fragment = ZO_HUDFadeSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= FA.name then return end
    EVENT_MANAGER:UnregisterForEvent(FA.name, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("FocusAbilitiesSV", 1, nil, FA.defaults)
    FA.sv = sv

    local styleVersion = sv.styleVersion or 0
    -- Einmalige Umstellung auf die Bogen-Optik: Größe, Deckkraft und Position passen nicht mehr zur alten Anordnung
    if styleVersion < 3 then
        sv.iconSize = FA.defaults.iconSize
        sv.iconAlpha = FA.defaults.iconAlpha
        sv.showDecimals = FA.defaults.showDecimals
        sv.offsetX = FA.defaults.offsetX
        sv.offsetY = FA.defaults.offsetY
    end
    -- Einmalig vergessen, welche Fertigkeiten "einen Timer haben": Die alte Liste enthielt auch kurze Nebeneffekte
    if styleVersion < 4 then
        ZO_ClearTable(sv.timed)
    end
    -- Einmalig: Der erste 3D-Kreis lag mit 2 m Abstand am Boden und damit weit unter dem Charakter
    -- und auch mit 1 m Höhe noch zu tief
    if styleVersion < 6 then
        sv.radius3d = FA.defaults.radius3d
        sv.height3d = FA.defaults.height3d
    end
    -- Einmalig: größerer Kreis und weiterer Bogen, damit sich die vergrößerten Symbole nicht überlappen
    if styleVersion < 7 then
        sv.radius3d = FA.defaults.radius3d
        sv.arcAngle = FA.defaults.arcAngle
    end
    -- Einmalig: Die andere Leiste als versetzte Symbole ist jetzt die Standarddarstellung
    if styleVersion < 8 then
        sv.backBarIcons = true
    end
    sv.styleVersion = 8

    CreateUI()
    FA.InitSettings()
    FA.ApplyActionBarVisibility()

    EVENT_MANAGER:RegisterForEvent(FA.name, EVENT_ACTION_SLOT_ABILITY_USED, OnAbilityUsed)
    EVENT_MANAGER:RegisterForUpdate(FA.name, UPDATE_INTERVAL_MS, OnUpdate)

    SLASH_COMMANDS["/focusabilities"] = function(arg)
        if arg == "debug" then
            FA.PrintDebug()
        elseif arg == "move" or arg == "unlock" or arg == "lock" then
            FA.SetUnlocked(arg == "unlock" or (arg == "move" and not unlocked))
        else
            FA.OpenSettings()
        end
    end
    SLASH_COMMANDS["/fa"] = SLASH_COMMANDS["/fa"] or SLASH_COMMANDS["/focusabilities"]
end

EVENT_MANAGER:RegisterForEvent(FA.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
