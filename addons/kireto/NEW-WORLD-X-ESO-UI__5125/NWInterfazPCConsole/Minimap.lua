-- =====================================================================
-- Minimapa circular (estilo New World) con el mapa y los iconos de TESO.
--   - El norte siempre arriba, como el mapa del juego: el mapa no gira;
--     solo gira la flecha del jugador.
--   - Borde dorado con luz neón por fuera, sombra suave por dentro, la N
--     en un medallón y puntos claros para este, sur y oeste.
--   - Se mueve cada fotograma mientras se ve (solo una posición y un
--     giro); los iconos se recalculan solo cuando cambian (eventos y un
--     repaso lento cada segundo).
-- =====================================================================
local NWUI = NWInterfazPCConsole
local MM = {}
NWUI.Minimap = MM

local WM = WINDOW_MANAGER
local C = NWUI.C
local TEX = "NWInterfazPCConsole/textures/"

local PLAYER_TEX = "EsoUI/Art/MapPins/UI-WorldMapPlayerPip.dds"
local GROUP_TEX = "EsoUI/Art/MapPins/UI-WorldMapGroupPip.dds"
local LEADER_TEX = "EsoUI/Art/Compass/groupLeader.dds"
local WAYPOINT_TEX = "EsoUI/Art/MapPins/UI_Worldmap_pin_customDestination_white.dds"
local RALLY_TEX = "EsoUI/Art/MapPins/MapRallyPoint.dds"   -- tira de 32 fotogramas

-- Iconos de misión del propio juego (esoui/ingame/map/mappin.lua)
local QUEST_TEX = {
    [MAP_PIN_TYPE_ASSISTED_QUEST_CONDITION] = "EsoUI/Art/Compass/quest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/quest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_ENDING] = "EsoUI/Art/Compass/quest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_CONDITION] = "EsoUI/Art/Compass/repeatableQuest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/repeatableQuest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_ENDING] = "EsoUI/Art/Compass/repeatableQuest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_CONDITION] = "EsoUI/Art/Compass/zoneStoryQuest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/zoneStoryQuest_icon_assisted.dds",
    [MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_ENDING] = "EsoUI/Art/Compass/zoneStoryQuest_icon_assisted.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_CONDITION] = "EsoUI/Art/Compass/quest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/quest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_ENDING] = "EsoUI/Art/Compass/quest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_CONDITION] = "EsoUI/Art/Compass/repeatableQuest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/repeatableQuest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_ENDING] = "EsoUI/Art/Compass/repeatableQuest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_CONDITION] = "EsoUI/Art/Compass/zoneStoryQuest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/zoneStoryQuest_icon.dds",
    [MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_ENDING] = "EsoUI/Art/Compass/zoneStoryQuest_icon.dds",
    [MAP_PIN_TYPE_QUEST_CONDITION] = "EsoUI/Art/Compass/quest_icon.dds",
    [MAP_PIN_TYPE_QUEST_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/quest_icon.dds",
    [MAP_PIN_TYPE_QUEST_ENDING] = "EsoUI/Art/Compass/quest_icon.dds",
    [MAP_PIN_TYPE_QUEST_REPEATABLE_CONDITION] = "EsoUI/Art/Compass/repeatableQuest_icon.dds",
    [MAP_PIN_TYPE_QUEST_REPEATABLE_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/repeatableQuest_icon.dds",
    [MAP_PIN_TYPE_QUEST_REPEATABLE_ENDING] = "EsoUI/Art/Compass/repeatableQuest_icon.dds",
    [MAP_PIN_TYPE_QUEST_ZONE_STORY_CONDITION] = "EsoUI/Art/Compass/zoneStoryQuest_icon.dds",
    [MAP_PIN_TYPE_QUEST_ZONE_STORY_OPTIONAL_CONDITION] = "EsoUI/Art/Compass/zoneStoryQuest_icon.dds",
    [MAP_PIN_TYPE_QUEST_ZONE_STORY_ENDING] = "EsoUI/Art/Compass/zoneStoryQuest_icon.dds",
}
local QUEST_DOOR_TEX = {
    ["EsoUI/Art/Compass/quest_icon_assisted.dds"] = "EsoUI/Art/Compass/quest_icon_door_assisted.dds",
    ["EsoUI/Art/Compass/repeatableQuest_icon_assisted.dds"] = "EsoUI/Art/Compass/repeatableQuest_icon_door_assisted.dds",
    ["EsoUI/Art/Compass/zoneStoryQuest_icon_assisted.dds"] = "EsoUI/Art/Compass/zoneStoryQuest_icon_door_assisted.dds",
    ["EsoUI/Art/Compass/quest_icon.dds"] = "EsoUI/Art/Compass/quest_icon_door.dds",
    ["EsoUI/Art/Compass/repeatableQuest_icon.dds"] = "EsoUI/Art/Compass/repeatableQuest_icon_door.dds",
    ["EsoUI/Art/Compass/zoneStoryQuest_icon.dds"] = "EsoUI/Art/Compass/zoneStoryQuest_icon_door.dds",
}

-- Cuánto del mapa cabe en el círculo: el mapa se dibuja a (diámetro × esto)
local SCALE_BY_TYPE = {
    [MAPTYPE_ZONE] = 7,
    [MAPTYPE_SUBZONE] = 2.6,
    [MAPTYPE_WORLD] = 1.2,
    [MAPTYPE_COSMIC] = 1.2,
}
local DEFAULT_SCALE = 4

local IVORY = { 0.953, 0.925, 0.847, 1 }
local DARK = { 0.055, 0.055, 0.063, 1 }
local WHITE = { 1, 1, 1, 1 }

local st = { W = 0, targetW = 0, x = 0.5, y = 0.5, cx = 0.5, cy = 0.5, fade = 1 }
local tiles, staticPins, dynPins, rimPins = {}, {}, {}, {}
-- Cyrodiil: fortalezas y demás (avaPins), pergaminos que se mueven
-- (avaObj) y caminos del transitus (avaLines)
local avaPins, avaObj, avaKill, avaLines = {}, {}, {}, {}
-- iconos que otros addons ponen en el mapa del juego, los de HarvestMap y
-- las zonas de los yacimientos de antigüedades
local extraPins, harvestPins, digPolys = {}, {}, {}
-- área de búsqueda de la misión que sigues (el círculo azul del mapa)
local questAreas = {}
local AREA_MIN_SIZE = 18   -- el mínimo del juego (QUEST_AREA_MIN_SIZE)
local questTasks, questPins = {}, {}

local function S() return NWUI.sv.minimap end
local function D() return S().size or 250 end
-- todos los iconos del mapa miden lo mismo que tu flecha
local function IconSize() return math.floor(D() * 0.105 + 0.5) end
-- los iconos del juego traen mucho margen transparente: para que el dibujo
-- se vea del tamaño de tu flecha la textura se pinta 1,5 veces más grande
local function PinSize() return math.floor(IconSize() * 1.5 + 0.5) end

-- Iconos animados del juego (tiras de fotogramas, como su mapa): la
-- animación la hace el propio juego, no se recalcula cada fotograma
local function Animate(t, frames, fps, high)
    if not frames then
        if t.anim then t.anim:Stop(); t.animOn = nil end
        return
    end
    if not t.anim then
        t.anim = ANIMATION_MANAGER:CreateTimeline()
        t.animTex = t.anim:InsertAnimation(ANIMATION_TEXTURE, t)
        t.anim:SetPlaybackType(ANIMATION_PLAYBACK_LOOP, LOOP_INDEFINITELY)
    end
    local key = frames * 100 + (high or 1)
    if t.animOn ~= key then
        t.animTex:SetImageData(frames, high or 1)
        t.animTex:SetFramerate(fps)
        t.anim:PlayFromStart()
        t.animOn = key
    end
end

-- iconos de unidades de eventos (dragones...): se ven del tamaño de los dólmenes
local UNIT_EVENT_SCALE = 1.6

local WORLD_EVENT_TEX = {
    [MAP_PIN_TYPE_POI_COMPLETE] = "EsoUI/Art/MapPins/worldEvent_poi_active_complete.dds",
    [MAP_PIN_TYPE_POI_SEEN] = "EsoUI/Art/MapPins/worldEvent_poi_active_incomplete.dds",
}

-- ---------------------------------------------------------------------
-- Piezas reutilizables
-- ---------------------------------------------------------------------
local function Pin(pool, parent, i, level)
    local t = pool[i]
    if not t then
        t = NWUI.Tex(parent, nil, level)
        -- sin redondear a píxeles enteros: el mapa se desliza suave, sin saltos
        t:SetPixelRoundingEnabled(false)
        pool[i] = t
    end
    Animate(t, nil)
    t:SetTextureCoords(0, 1, 0, 1)
    NWUI.SetColor(t, { 1, 1, 1, 1 })
    t:SetHidden(false)
    -- la capa se pone siempre (un icono reutilizado no hereda la de otro)
    if level and t.cLevel ~= level then t.cLevel = level; t:SetDrawLevel(level) end
    return t
end

local PlaceUnder
local function HideFrom(pool, n)
    for i = n, #pool do
        if pool[i].under then pool[i].under:SetHidden(true) end
        -- IsControlHidden: el estado del propio icono. IsHidden también dice
        -- "oculto" si lo está la ventana (al volver de un menú o de una
        -- pantalla de carga) y los iconos del mapa anterior no se quitaban
        if not pool[i]:IsControlHidden() then
            Animate(pool[i], nil)
            pool[i].cTex = nil
            pool[i]:SetHidden(true)
        end
    end
end

-- ---------------------------------------------------------------------
-- Mapa
-- ---------------------------------------------------------------------
local function TargetW()
    local base = SCALE_BY_TYPE[GetMapType()] or DEFAULT_SCALE
    return D() * base * ((S().zoom or 100) / 100)
end

local function LayoutAreas()
    local W = st.W
    for _, a in ipairs(questAreas) do
        if not a:IsControlHidden() and a.nx then
            a:ClearAnchors()
            a:SetAnchor(CENTER, MM.map, TOPLEFT, a.nx * W, a.ny * W)
            local d = math.max(AREA_MIN_SIZE, a.nr * 2 * W)
            a:SetDimensions(d, d)
        end
    end
end

local function LayoutTiles()
    local W = st.W
    local nh, nv = st.nh or 1, st.nv or 1
    local tw, th = W / nh, W / nv
    for i = 1, nh * nv do
        local t = tiles[i]
        if t then
            local col, row = (i - 1) % nh, math.floor((i - 1) / nh)
            t:ClearAnchors()
            t:SetAnchor(TOPLEFT, MM.map, TOPLEFT, col * tw, row * th)
            t:SetDimensions(tw + 0.5, th + 0.5)   -- sin rendijas entre piezas
        end
    end
    MM.map:SetDimensions(W, W)
    LayoutAreas()
    for _, pool in ipairs({ staticPins, avaPins, avaObj, avaKill, extraPins, harvestPins }) do
        for _, p in ipairs(pool) do
            if not p:IsControlHidden() and p.nx then
                p.cW = W
                p:ClearAnchors()
                p:SetAnchor(CENTER, MM.map, TOPLEFT, p.nx * W, p.ny * W)
            end
        end
    end
    for _, l in ipairs(avaLines) do
        if not l:IsControlHidden() and l.x1 then
            l.cW = W
            ZO_Anchor_LineInContainer(l, MM.map, l.x1 * W, l.y1 * W, l.x2 * W, l.y2 * W)
        end
    end
end

local function BuildTiles()
    local nh, nv = GetMapNumTiles()
    nh, nv = math.max(1, nh or 1), math.max(1, nv or 1)
    st.nh, st.nv = nh, nv
    for i = 1, nh * nv do
        local t = Pin(tiles, MM.map, i, 1)
        t:SetTexture(GetMapTileTexture(i))
    end
    HideFrom(tiles, nh * nv + 1)
end


-- ---------------------------------------------------------------------
-- Cyrodiil (y Ciudad Imperial): lo mismo que el mapa del juego
--   fortalezas, puestos, pueblos y recursos con el color de su dueño,
--   el destello de "bajo ataque", las peleas entre jugadores, los
--   Pergaminos de los Ancianos, los campamentos avanzados y los caminos
--   del transitus. No se dibuja nada propio: iconos, tamaños, colores,
--   líneas y texturas son los del propio mapa del juego.
--   Solo se redibuja cuando el juego avisa de un cambio (como mucho unas
--   pocas veces por segundo); los iconos van pegados al mapa y se mueven
--   con él sin cálculos. Fuera de Cyrodiil no se dibuja nada.
-- ---------------------------------------------------------------------
local AVA_CTX = BGQUERY_LOCAL
-- Tamaños: los del propio mapa del juego (PIN_DATA.size), en la misma
-- proporción respecto a un santuario (40 en el mapa del juego = el tamaño
-- de un santuario en el minimapa)
local GAME_POI_SIZE = 40
local GAME_DEFAULT_SIZE = 20
-- Capas: el orden del mapa del juego (destello 30 y candados 20 debajo de
-- las fortalezas 50, recursos 60, peleas 70, pergaminos 105 y campamentos
-- 110), dentro de las capas del minimapa
local function AvaLevel(gameLevel)
    return (type(gameLevel) == "number" and gameLevel < 50) and 4 or 5
end
local RESTRICTED_LINK_PIN = {
    [ALLIANCE_ALDMERI_DOMINION] = MAP_PIN_TYPE_RESTRICTED_LINK_ALDMERI_DOMINION,
    [ALLIANCE_EBONHEART_PACT] = MAP_PIN_TYPE_RESTRICTED_LINK_EBONHEART_PACT,
    [ALLIANCE_DAGGERFALL_COVENANT] = MAP_PIN_TYPE_RESTRICTED_LINK_DAGGERFALL_COVENANT,
}
-- texturas de los caminos del transitus del mapa del juego
local LINK_TEX = "EsoUI/Art/AvA/AvA_transitLine.dds"
local LINK_COMBAT_TEX = "EsoUI/Art/AvA/AvA_transitLine_dashed.dds"

-- Coloca en pool[n] el icono del mapa del juego para pinType (textura,
-- tamaño, capa, color y animación del juego). Devuelve true si lo puso.
-- Sin tablas nuevas por icono (en Cyrodiil se repasa a menudo) y solo se
-- toca lo que cambió (así el destello no se reinicia).
local function AvaPlace(pool, n, pinType, x, y)
    if not pinType or pinType == MAP_PIN_TYPE_INVALID then return false end
    local d = ZO_MapPin.PIN_DATA[pinType]
    if not d or type(d.texture) ~= "string" or d.texture == "" then
        MM.avaNoIcon = (MM.avaNoIcon or 0) + 1
        return false
    end
    local level = AvaLevel(d.level)
    local gameSize = type(d.size) == "number" and d.size or GAME_DEFAULT_SIZE
    local size = math.floor(PinSize() * gameSize / GAME_POI_SIZE + 0.5)
    local p = pool[n]
    if not p then
        p = NWUI.Tex(MM.map, nil, level)
        p:SetPixelRoundingEnabled(false)
        pool[n] = p
    end
    if p.cLevel ~= level then p.cLevel = level; p:SetDrawLevel(level) end
    if p.cTex ~= d.texture then
        p.cTex = d.texture
        p:SetTexture(d.texture)
        Animate(p, nil)
        p:SetTextureCoords(0, 1, 0, 1)
        if d.isAnimated then Animate(p, d.framesWide or 32, d.framesPerSecond or 32, d.framesHigh or 1) end
        if type(d.tint) == "table" and d.tint.UnpackRGBA then p:SetColor(d.tint:UnpackRGBA()) else p:SetColor(1, 1, 1, 1) end
    end
    if p.cSize ~= size then p.cSize = size; p:SetDimensions(size, size) end
    if p.nx ~= x or p.ny ~= y or p.cW ~= st.W then
        p.nx, p.ny, p.cW = x, y, st.W
        p:ClearAnchors()
        p:SetAnchor(CENTER, MM.map, TOPLEFT, x * st.W, y * st.W)
    end
    if p:IsHidden() then p:SetHidden(false) end
    return true
end

-- camino del transitus: la plantilla de línea del mapa del juego
-- (ZO_MapKeepLink), su textura y su color
local function AvaLine(n, x1, y1, x2, y2, tex, r, g, b, a)
    local l = avaLines[n]
    if not l then
        l = WM:CreateControlFromVirtual(NWUI.UID("NWUIC_AvaLink"), MM.map, "ZO_MapKeepLink")
        -- encima del mapa (en el juego el mapa va en otra ventana)
        l:SetDrawLevel(2)
        avaLines[n] = l
    end
    -- solo se toca lo que cambió
    if l.cTex ~= tex then l.cTex = tex; l:SetTexture(tex) end
    if l.cR ~= r or l.cG ~= g or l.cB ~= b or l.cA ~= a then
        l.cR, l.cG, l.cB, l.cA = r, g, b, a
        l:SetColor(r, g, b, a)
    end
    if l.x1 ~= x1 or l.y1 ~= y1 or l.x2 ~= x2 or l.y2 ~= y2 or l.cW ~= st.W then
        l.x1, l.y1, l.x2, l.y2, l.cW = x1, y1, x2, y2, st.W
        ZO_Anchor_LineInContainer(l, MM.map, x1 * st.W, y1 * st.W, x2 * st.W, y2 * st.W)
    end
    if l:IsHidden() then l:SetHidden(false) end
end

local function HideAva(pool, from)
    for i = from, #pool do
        local p = pool[i]
        if not p:IsControlHidden() then
            if p.anim then Animate(p, nil) end
            p.cTex = nil
            p:SetHidden(true)
        end
    end
end

local function InAvA() return IsInAvAZone() end

-- Pergaminos de los Ancianos y banderas: si alguien los lleva se mueven,
-- así que se repasan cada medio segundo (solo mientras alguno se mueve)
local function RefreshAvAObjectives()
    local n, moving = 0, false
    if InAvA() then
        for i = 1, GetNumObjectives() do
            local keepId, objectiveId, bgContext = GetObjectiveIdsForIndex(i)
            if ZO_WorldMap_IsObjectiveShown(keepId, objectiveId, bgContext) then
                local pinType, x, y, continuous = GetObjectivePinInfo(keepId, objectiveId, bgContext)
                if x ~= 0 or y ~= 0 then
                    if AvaPlace(avaObj, n + 1, pinType, x, y) then
                        n = n + 1
                        if continuous then moving = true end
                    end
                end
            end
        end
    end
    HideAva(avaObj, n + 1)
    MM.avaMoving = moving
    MM.avaCount = MM.avaCount or {}
    MM.avaCount.obj = n
end

-- peleas entre jugadores: el juego las avisa muy a menudo en Cyrodiil, así
-- que van aparte y solo se repasan ellas (no todas las fortalezas)
local function RefreshAvAKills()
    local n = 0
    if InAvA() then
        for i = 1, GetNumKillLocations() do
            local pinType, x, y = GetKillLocationPinInfo(i)
            if AvaPlace(avaKill, n + 1, pinType, x, y) then n = n + 1 end
        end
    end
    HideAva(avaKill, n + 1)
    MM.avaCount = MM.avaCount or {}
    MM.avaCount.kills = n
end

local function RefreshAvA()
    MM.avaNoIcon = 0
    local count = { keeps = 0, attack = 0, kills = 0, camps = 0, links = 0 }
    local n, ln = 0, 0
    if InAvA() then
        -- caminos del transitus, como los dibuja el mapa del juego: solo en
        -- el mapa de Cyrodiil, con sus mismos filtros (caminos sí/no, solo
        -- los de tu alianza), del color de su dueño, a trazos si hay pelea
        -- y con el candado en el medio si solo una alianza puede usarlo
        if GetMapFilterType() == MAP_FILTER_TYPE_AVA_CYRODIIL and GetMapType() == MAPTYPE_ZONE
            and WORLD_MAP_MANAGER:GetFilterValue(MAP_FILTER_TRANSIT_LINES) ~= false then
            local onlyMine = WORLD_MAP_MANAGER:GetFilterValue(MAP_FILTER_TRANSIT_LINES_ALLIANCE) == MAP_TRANSIT_LINE_ALLIANCE_MINE
            local mine = GetUnitAlliance("player")
            for i = 1, GetNumKeepTravelNetworkLinks(AVA_CTX) do
                local linkType, owner, restricted, x1, y1, x2, y2 = GetKeepTravelNetworkLinkInfo(i, AVA_CTX)
                if (not onlyMine or owner == mine)
                    and (ZO_WorldMap_IsNormalizedPointInsideMapBounds(x1, y1) or ZO_WorldMap_IsNormalizedPointInsideMapBounds(x2, y2)) then
                    local r, g, b = GetAllianceColor(owner):UnpackRGB()
                    ln = ln + 1
                    AvaLine(ln, x1, y1, x2, y2, linkType == FAST_TRAVEL_LINK_IN_COMBAT and LINK_COMBAT_TEX or LINK_TEX,
                        r, g, b, ZO_KeepNetwork.ALLIANCE_OWNER_ALPHA[owner])
                    count.links = count.links + 1
                    if owner == ALLIANCE_NONE and restricted ~= ALLIANCE_NONE then
                        if AvaPlace(avaPins, n + 1, RESTRICTED_LINK_PIN[restricted], (x1 + x2) / 2, (y1 + y2) / 2) then n = n + 1 end
                    end
                end
            end
        end
        -- fortalezas, puestos, pueblos, recursos... y su destello si las atacan
        for i = 1, GetNumKeeps() do
            local keepId, bgContext = GetKeepKeysByIndex(i)
            local pinType, x, y = GetKeepPinInfo(keepId, bgContext)
            if pinType ~= MAP_PIN_TYPE_INVALID and (x ~= 0 or y ~= 0) then
                if GetKeepUnderAttack(keepId, bgContext) then
                    if AvaPlace(avaPins, n + 1, ZO_WorldMap_GetUnderAttackPinForKeepPin(pinType), x, y) then
                        n = n + 1; count.attack = count.attack + 1
                    end
                end
                if AvaPlace(avaPins, n + 1, pinType, x, y) then n = n + 1; count.keeps = count.keeps + 1 end
            end
        end
        -- campamentos avanzados (los de tu alianza, como en el mapa)
        for i = 1, GetNumForwardCamps(AVA_CTX) do
            local pinType, x, y = GetForwardCampPinInfo(AVA_CTX, i)
            if AvaPlace(avaPins, n + 1, pinType, x, y) then n = n + 1; count.camps = count.camps + 1 end
        end
    end
    HideAva(avaPins, n + 1)
    for i = ln + 1, #avaLines do avaLines[i]:SetHidden(true) end
    count.kills = MM.avaCount and MM.avaCount.kills or 0
    count.obj = MM.avaCount and MM.avaCount.obj or 0
    MM.avaCount = count
    RefreshAvAKills()
    RefreshAvAObjectives()
end
MM.RefreshAvA = RefreshAvA
MM.RefreshAvAObjectives = RefreshAvAObjectives


-- ---------------------------------------------------------------------
-- Iconos que otros addons ponen en el mapa del juego (con LibMapPins: los
-- jefes de mazmorras públicas de MapPins, fragmentos celestes, libros,
-- puntos de recolección...). El mapa del juego los vuelve a crear cada
-- vez que cambia el mapa, aunque esté cerrado; aquí solo se copian los
-- que están cerca (los que caben en el minimapa), con su mismo icono,
-- color y tamaño. Los iconos propios del juego ya se dibujan arriba.
-- Se repasan al cambiar de mapa y cada 1,5 s mientras te mueves.
-- ---------------------------------------------------------------------
local EXTRA_MAX = 120          -- como mucho tantos a la vez (los más cercanos)
local EXTRA_EVERY_MS = 1500
local EXTRA_STILL_MS = 5000     -- quieto en el sitio
-- Un icono es de otro addon si su tipo es un tipo propio registrado en el
-- mapa (lo que usa LibMapPins) y está activado: lo dice el propio
-- administrador de iconos del mapa (IsCustomPinEnabled). Los tipos del
-- juego no son "propios" y no pasan. (No se recorre _G: tocar funciones
-- privadas del juego da error.)
local function IsAddonPin(pm, pinType)
    return pm:IsCustomPinEnabled(pinType) == true
end

local function ExtraPlace(n, e, pool)
    pool = pool or extraPins
    local p = pool[n]
    if not p then
        p = NWUI.Tex(MM.map, nil, 4)
        p:SetPixelRoundingEnabled(false)
        pool[n] = p
    end
    if p.cTex ~= e.tex then p.cTex = e.tex; p:SetTexture(e.tex) end
    p:SetColor(e.r, e.g, e.b, e.a)
    if p.cSize ~= e.size then p.cSize = e.size; p:SetDimensions(e.size, e.size) end
    if p.nx ~= e.x or p.ny ~= e.y or p.cW ~= st.W then
        p.nx, p.ny, p.cW = e.x, e.y, st.W
        p:ClearAnchors()
        p:SetAnchor(CENTER, MM.map, TOPLEFT, e.x * st.W, e.y * st.W)
    end
    if p:IsHidden() then p:SetHidden(false) end
end

local function RefreshExtraPins()
    MM.extraAt = GetFrameTimeMilliseconds()
    local found = {}
    local pm = ZO_WorldMap_GetPinManager()
    local pins = pm and pm.GetActiveObjects and pm:GetActiveObjects()
    local px, py = GetMapPlayerPosition("player")
    if pins and px and st.W and st.W > 0 then
        -- solo los que pueden caer dentro del círculo (con un poco de margen)
        local range = (D() / 2) / st.W * 1.4
        local range2 = range * range
        for _, pin in pairs(pins) do
            local pinType = pin.GetPinType and pin:GetPinType()
            local bg = pin.backgroundControl
            if pinType and bg and IsAddonPin(pm, pinType) then
                local x, y = pin:GetNormalizedPosition()
                local tex = bg:GetTextureFileName()
                if x and y and tex and tex ~= "" then
                    local dx, dy = x - px, y - py
                    local d2 = dx * dx + dy * dy
                    if d2 <= range2 then
                        local d = ZO_MapPin.PIN_DATA[pinType]
                        local gameSize = d and type(d.size) == "number" and d.size or GAME_DEFAULT_SIZE
                        local r, g, b, a = bg:GetColor()
                        found[#found + 1] = { d2 = d2, x = x, y = y, tex = tex, r = r, g = g, b = b, a = a,
                            size = math.floor(PinSize() * gameSize / GAME_POI_SIZE + 0.5) }
                    end
                end
            end
        end
    end
    if #found > EXTRA_MAX then
        table.sort(found, function(a, b) return a.d2 < b.d2 end)
    end
    local n = math.min(#found, EXTRA_MAX)
    for i = 1, n do ExtraPlace(i, found[i]) end
    HideFrom(extraPins, n + 1)
    MM.extraCount = n
end
MM.RefreshExtraPins = RefreshExtraPins

-- ---------------------------------------------------------------------
-- HarvestMap: sus puntos de recolección (minerales, madera, plantas,
-- runas, telas, agua, cofres, sacos...) con su mismo icono, color y tamaño
-- que en el mapa grande. HarvestMap no usa LibMapPins: guarda los iconos
-- del mapa actual en su propia lista (Harvest.pinController), que solo se
-- lee. Respeta sus filtros y ajustes (lo que oculta allí no sale aquí).
-- ---------------------------------------------------------------------
local HARVEST_MAX = 150
local harvestPos = { key = nil, byCache = {} }
local function RefreshHarvestPins()
    local n = 0
    local pc = Harvest and Harvest.pinController   -- global de HarvestMap
    local px, py = GetMapPlayerPosition("player")
    if pc and type(pc.pinTypeManagers) == "table" and px and st.W and st.W > 0 then
        -- las posiciones se calculan una vez por mapa (cambian solo con él)
        if harvestPos.key ~= st.key then harvestPos.key, harvestPos.byCache = st.key, {} end
        local range = (D() / 2) / st.W * 1.15
        local range2 = range * range
        local found = {}
        for _, mgr in pairs(pc.pinTypeManagers) do
            local cache, layout = mgr.mapCache, mgr.layout
            if cache and layout and layout.texture and type(mgr.nodeId) == "table" then
                local byNode = harvestPos.byCache[cache]
                if not byNode then byNode = {}; harvestPos.byCache[cache] = byNode end
                local r, g, b = 1, 1, 1
                if layout.tint then r, g, b = layout.tint:UnpackRGB() end
                local size = math.floor(PinSize() * (layout.size or GAME_DEFAULT_SIZE) / GAME_POI_SIZE + 0.5)
                for _, nodeId in pairs(mgr.nodeId) do
                    local pos = byNode[nodeId]
                    if not pos then
                        local x, y = cache:GetLocal(nodeId)
                        pos = { x or -9, y or -9 }
                        byNode[nodeId] = pos
                    end
                    local dx, dy = pos[1] - px, pos[2] - py
                    local d2 = dx * dx + dy * dy
                    if d2 <= range2 then
                        found[#found + 1] = { d2 = d2, x = pos[1], y = pos[2], tex = layout.texture,
                            r = r, g = g, b = b, a = 1, size = size }
                    end
                end
            end
        end
        if #found > HARVEST_MAX then table.sort(found, function(a, b) return a.d2 < b.d2 end) end
        n = math.min(#found, HARVEST_MAX)
        for i = 1, n do ExtraPlace(i, found[i], harvestPins) end
    end
    HideFrom(harvestPins, n + 1)
    MM.harvestCount = n
end
MM.RefreshHarvestPins = RefreshHarvestPins

-- ---------------------------------------------------------------------
-- Yacimientos de antigüedades: cuando una pista está en curso (ya la
-- adivinaste), su zona de excavación se dibuja como en el mapa del juego:
-- el mismo contorno, con sus colores (la que sigues, de otro color).
-- (esoui/ingame/map/worldmap.lua: RefreshAllAntiquityDigSites)
-- ---------------------------------------------------------------------
local DIG_CENTER_ALPHA = 0.39   -- el relleno del juego
local function DigPoly(n)
    local p = digPolys[n]
    if not p then
        p = WM:CreateControl(nil, MM.map, CT_POLYGON)
        p:SetDrawLayer(DL_BACKGROUND)
        p:SetDrawLevel(2)
        p:SetBorderThickness(2, 2, 0)
        digPolys[n] = p
    end
    return p
end

local function RefreshDigSites()
    local n = 0
    if st.W and st.W > 0 then
        local seen = {}
        for ai = 1, GetNumInProgressAntiquities() do
            for di = 1, GetNumDigSitesForInProgressAntiquity(ai) do
                local id = GetInProgressAntiquityDigSiteId(ai, di)
                if id and not seen[id] then
                    seen[id] = true
                    local _, _, shown = GetDigSiteNormalizedCenterPosition(id)
                    local pts = shown and { GetDigSiteNormalizedBorderPoints(id) } or {}
                    if #pts >= 6 then
                        local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
                        for i = 1, #pts - 1, 2 do
                            local x, y = pts[i], pts[i + 1]
                            if x < minX then minX = x end
                            if x > maxX then maxX = x end
                            if y < minY then minY = y end
                            if y > maxY then maxY = y end
                        end
                        local w, h = maxX - minX, maxY - minY
                        if w > 0 and h > 0 then
                            n = n + 1
                            local p = DigPoly(n)
                            p:ClearPoints()
                            for i = 1, #pts - 1, 2 do
                                p:AddPoint((pts[i] - minX) / w, (pts[i + 1] - minY) / h)
                            end
                            p:SetDimensions(w * st.W, h * st.W)
                            p:ClearAnchors()
                            p:SetAnchor(TOPLEFT, MM.map, TOPLEFT, minX * st.W, minY * st.W)
                            local center = IsDigSiteAssociatedWithTrackedAntiquity(id)
                                and ZO_MAP_PIN_TRACKED_DIG_SITE_COLOR or ZO_MAP_PIN_DIG_SITE_COLOR
                            local r, g, b = center:UnpackRGB()
                            p:SetCenterColor(r, g, b, DIG_CENTER_ALPHA)
                            p:SetBorderColor(ZO_MAP_PIN_DIG_SITE_BORDER_COLOR:UnpackRGBA())
                            p:SetHidden(false)
                        end
                    end
                end
            end
        end
    end
    for i = n + 1, #digPolys do digPolys[i]:SetHidden(true) end
    MM.digCount = n
    MM.digW = st.W
end
MM.RefreshDigSites = RefreshDigSites
MM.harvestPins, MM.digPolys = harvestPins, digPolys   -- (para el diagnóstico y las pruebas)

-- Iconos fijos del mapa: santuarios, mazmorras, casas y lugares de interés
local OnMyMap   -- ¿el mapa actual del juego es el que enseña el minimapa?
local function RefreshStatic()
    -- con el mapa grande abierto en otra zona, el juego daría los iconos de
    -- esa zona: se deja pendiente hasta volver a tu mapa (SlowTick)
    if not OnMyMap() then MM.staticDirty = true return end
    MM.staticDirty = false
    local events = {}
    -- marcas para el diagnóstico (y reintentar si algo cortó el dibujo)
    MM.staticStart = GetFrameTimeMilliseconds()
    MM.staticRuns = (MM.staticRuns or 0) + 1
    local n = 0
    local size = PinSize()
    for i = 1, GetNumFastTravelNodes() do
        local known, _, x, y, icon, _, _, shown = GetFastTravelNodeInfo(i)
        if known and shown and icon and icon ~= "" then
            n = n + 1
            local p = Pin(staticPins, MM.map, n, 5)
            p:SetTexture(icon)
            p:SetDimensions(size, size)
            p.nx, p.ny = x, y
        end
    end
    -- servicios de las ciudades (mercaderes, banco, artesanía, establos...)
    for i = 1, GetNumMapLocations() do
        if IsMapLocationVisible(i) then
            local icon, x, y = GetMapLocationIcon(i)
            if icon and icon ~= "" then
                n = n + 1
                local p = Pin(staticPins, MM.map, n, 4)
                p:SetTexture(icon)
                p:SetDimensions(size, size)
                p.nx, p.ny = x, y
            end
        end
    end
    local zone = GetCurrentMapZoneIndex()
    -- lugares de interés con las mismas condiciones que el mapa del juego
    -- (esoui/ingame/map/worldmap.lua, CreateSinglePOIPin): su filtro
    -- "Objetivos" activo, y solo los ya descubiertos o los que tienes al lado
    if zone and ZO_WorldMap_IsPinGroupShown(MAP_FILTER_OBJECTIVES) then
        for i = 1, GetNumPOIs(zone) do
            local x, y, poiType, icon, shown, _, discovered, nearby = GetPOIMapInfo(zone, i)
            if shown and (discovered or nearby) and icon and icon ~= "" then
                -- evento de mundo activo: su icono (remolino, dolmen...) con
                -- las espadas animadas encima, como en el mapa del juego.
                -- Los dos se dibujan con los iconos que se mueven: así, si
                -- está lejos, van juntos sobre el aro deslizándose hacia él.
                local we = WORLD_EVENT_TEX[poiType]
                if we and GetPOIWorldEventInstanceId(zone, i) ~= 0 then
                    events[#events + 1] = { x = x, y = y, tex = we, base = icon }
                else
                    n = n + 1
                    local p = Pin(staticPins, MM.map, n, 5)
                    p:SetTexture(icon)
                    p:SetDimensions(size, size)
                    p.nx, p.ny = x, y
                end
            end
        end
    end
    HideFrom(staticPins, n + 1)
    MM.worldEvents = events
    RefreshAvA()
    RefreshExtraPins()
    RefreshHarvestPins()
    RefreshDigSites()
    MM.dyn = MM.DynList and MM.DynList() or MM.dyn
    LayoutTiles()
    MM.staticDone = MM.staticStart
end

-- ---------------------------------------------------------------------
-- Misiones: se piden las posiciones al juego como hace su mapa
-- ---------------------------------------------------------------------
-- Una misión que se puede hacer en varios sitios recibe la posición del más
-- cercano en el momento de pedirla: la que sigues se vuelve a pedir mientras
-- te mueves (como hace la brújula), sin quitar su icono hasta que llega la
-- nueva posición (cada vez que se pide es una "tanda")
local questGen, taskGen = {}, {}
local FOLLOW_EVERY_MS = 2000   -- como mucho cada 2 s, y solo si te moviste
local FOLLOW_MOVE = 0.003      -- lo que hay que moverse en el mapa (0,3 %)

local function CancelQuests()
    for taskId in pairs(questTasks) do CancelRequestJournalQuestConditionAssistance(taskId) end
    questTasks, questPins = {}, {}
    questGen, taskGen = {}, {}
end

local function RequestQuest(q, gen)
    local function Ask(step, cond)
        local id = RequestJournalQuestConditionAssistance(q, step, cond)
        if id then
            questTasks[id] = q
            taskGen[id] = gen
        end
    end
    if GetJournalQuestIsComplete(q) then
        Ask(QUEST_MAIN_STEP_INDEX, 1)
    else
        for s = QUEST_MAIN_STEP_INDEX, GetJournalQuestNumSteps(q) do
            for c = 1, GetJournalQuestNumConditions(q, s) do
                local _, _, fail, done, _, visible = GetJournalQuestConditionValues(q, s, c)
                if visible and not (fail or done) then Ask(s, c) end
            end
        end
    end
end

function MM.RefreshFollowed()
    MM.followAt = GetFrameTimeMilliseconds()
    MM.followX, MM.followY = GetMapPlayerPosition("player")
    for q = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(q) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, q) then
            -- lo que aún esté pendiente de esta misión se cancela y se pide de nuevo
            for taskId, tq in pairs(questTasks) do
                if tq == q then
                    CancelRequestJournalQuestConditionAssistance(taskId)
                    questTasks[taskId], taskGen[taskId] = nil, nil
                end
            end
            RequestQuest(q, (questGen[q] or 0) + 1)
            MM.followCount = (MM.followCount or 0) + 1
            return
        end
    end
end

function MM.RefreshQuests()
    if not OnMyMap() then MM.questsDirty = true return end
    MM.questsDirty = false
    CancelQuests()
    -- solo la que sigues, que es la única que se dibuja (antes se pedía la
    -- posición de las 25 del diario cada vez que avanzaba cualquiera)
    for q = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(q) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, q) then RequestQuest(q) end
    end
    -- si una misión ya no tiene área (terminada o quitada) no llega respuesta:
    -- se repasan las áreas un momento después
    zo_callLater(function() if MM.RefreshQuestAreas then MM.RefreshQuestAreas() end end, 1500)
end

local function OnQuestPosition(_, taskId, pinType, x, y, radius, inside, isBreadcrumb)
    local q = questTasks[taskId]
    if not q then return end
    questTasks[taskId] = nil
    -- primera respuesta de una tanda nueva: fuera la posición anterior
    local gen = taskGen[taskId]
    taskGen[taskId] = nil
    if gen and gen ~= questGen[q] then
        questGen[q] = gen
        for i = #questPins, 1, -1 do
            if questPins[i].q == q then table.remove(questPins, i) end
        end
    end
    MM.questAnswers = (MM.questAnswers or 0) + 1
    local tex = QUEST_TEX[pinType]
    if not (tex and inside) then return end
    if isBreadcrumb then tex = QUEST_DOOR_TEX[tex] or tex end
    -- la misión que sigues: encima del resto y, si está lejos, en el borde
    -- del círculo apuntando hacia ella (para seguirla)
    local assisted = tex:find("assisted", 1, true) ~= nil or GetTrackedIsAssisted(TRACK_TYPE_QUEST, q)
    -- la que sigues usa la versión blanca del icono del juego (la normal es
    -- negra con borde blanco)
    if assisted and not tex:find("assisted", 1, true) then
        tex = tex:gsub("_icon%.dds$", "_icon_assisted.dds"):gsub("_icon_door%.dds$", "_icon_door_assisted.dds")
    end
    -- solo la misión que sigues (las demás misiones no se dibujan)
    if not assisted then return end
    -- con área de búsqueda: como en el mapa del juego se ve el círculo azul y
    -- no el icono; el icono solo sale en el borde, apuntando hacia el área,
    -- cuando el área queda fuera de la vista
    local area = (radius or 0) > 0 and not isBreadcrumb
    questPins[#questPins + 1] = { x = x, y = y, tex = tex, assisted = true, edge = true, kind = "active", extra = 3,
        radius = area and radius or nil, rimOnly = area or nil, q = q }
end

-- Círculos de las áreas de búsqueda: la misma pieza del mapa del juego
-- (plantilla ZO_PinBlob: círculo suave) con su color de misión seguida y el
-- radio que el juego da con la posición de la misión (no se calcula nada)
local function RefreshQuestAreas()
    local n = 0
    for _, q in ipairs(questPins) do
        if q.radius then
            n = n + 1
            local a = questAreas[n]
            if not a then
                a = WM:CreateControlFromVirtual(NWUI.UID("NWUIC_MM_Area"), MM.map, "ZO_PinBlob")
                -- con el resto del minimapa (la plantilla va en otra capa)
                a:SetDrawTier(MM.map:GetDrawTier())
                a:SetDrawLayer(DL_BACKGROUND)
                a:SetDrawLevel(3)
                questAreas[n] = a
            end
            a:SetColor(ZO_MAP_PIN_ASSISTED_COLOR:UnpackRGBA())
            a.nx, a.ny, a.nr = q.x, q.y, q.radius
            a:SetHidden(false)
        end
    end
    for i = n + 1, #questAreas do questAreas[i]:SetHidden(true) end
    MM.areaCount = n
    if n > 0 then LayoutAreas() end
end
MM.RefreshQuestAreas, MM.questAreas = RefreshQuestAreas, questAreas

-- ---------------------------------------------------------------------
-- Iconos que se mueven o se quedan en el borde (grupo, misiones, marca)
-- ---------------------------------------------------------------------
local function DynList()
    local list = {}
    local s = S()
    if s.questActive ~= false then
        for _, q in ipairs(questPins) do list[#list + 1] = q end
    end
    local wx, wy = GetMapPlayerWaypoint()
    if wx ~= 0 and wy ~= 0 then list[#list + 1] = { x = wx, y = wy, tex = WAYPOINT_TEX, edge = true, tint = C.gold } end
    local rx, ry = GetMapRallyPoint()
    if rx ~= 0 and ry ~= 0 then list[#list + 1] = { x = rx, y = ry, tex = RALLY_TEX, edge = true, frames = 32, fps = 32 } end
    -- eventos de mundo en un lugar (dólmenes, tormentas...): el remolino con
    -- espadas animado del juego; 2 px menos que la misión que sigues y, si
    -- está lejos, sobre el aro como ella
    for _, e in ipairs(MM.worldEvents or {}) do
        list[#list + 1] = { x = e.x, y = e.y, tex = e.tex, base = e.base, frames = 16, fps = 12, edge = true, rim = true, extra = 1 }
    end
    -- unidades de eventos de mundo (p. ej. dragones), con su icono del juego
    local id = GetNextWorldEventInstanceId()
    while id do
        if GetWorldEventLocationContext(id) == WORLD_EVENT_LOCATION_CONTEXT_UNIT then
            for u = 1, GetNumWorldEventInstanceUnits(id) do
                local tag = GetWorldEventInstanceUnitTag(id, u)
                if GetWorldEventInstanceUnitPinType(id, tag) ~= MAP_PIN_TYPE_INVALID then
                    local icon = GetWorldEventInstanceUnitPinIcon(id, tag, false)
                    if icon and icon ~= "" then
                        -- su textura trae mucho margen: se pinta más grande
                        -- para que se vea como los dólmenes
                        list[#list + 1] = { unit = tag, tex = icon, edge = true, rim = true, extra = 1, scale = UNIT_EVENT_SCALE,
                            frames = GetIsWorldEventInstanceUnitPinIconAnimated(id, tag) and 16 or nil }
                    end
                end
            end
        end
        id = GetNextWorldEventInstanceId(id)
    end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") and IsUnitOnline(tag) then
            list[#list + 1] = { unit = tag, tex = IsUnitGroupLeader(tag) and LEADER_TEX or GROUP_TEX, edge = true }
        end
    end
    return list
end

MM.DynList = DynList

-- La misión seguida, cuando está lejos, se queda sobre el aro con su icono
-- del juego en grande (sobresale del borde la mitad, como la N) y se
-- desliza por el borde hacia donde está
-- Icono de debajo (el del evento) para las espadas animadas de un evento de
-- mundo: va pegado a ellas, del mismo tamaño.
PlaceUnder = function(p, parent, level, tex, s)
    local u = p.under
    if not tex then
        if u and not u:IsControlHidden() then u:SetHidden(true) end
        return
    end
    if not u then
        u = NWUI.Tex(parent, nil, level)
        u:SetPixelRoundingEnabled(false)
        u:SetAnchor(CENTER, p, CENTER, 0, 0)
        p.under = u
    end
    if u.cLevel ~= level then u.cLevel = level; u:SetDrawLevel(level) end
    if u.cTex ~= tex then u.cTex = tex; u:SetTexture(tex) end
    if u.cSize ~= s then u.cSize = s; u:SetDimensions(s, s) end
    if u:IsHidden() then u:SetHidden(false) end
end

local function PlaceRim(i, d, dx, dy, R)
    local b = rimPins[i]
    if not b then
        b = NWUI.Tex(MM.top, nil, 8)
        b:SetPixelRoundingEnabled(false)
        rimPins[i] = b
    end
    -- por encima de todo, también de la N (si está al norte la tapa); la
    -- misión que sigues, por encima de los eventos de mundo; las espadas
    -- de un evento, encima de su icono
    local level = d.assisted and 10 or (d.base and 9 or 8)
    if b.cLevel ~= level then b.cLevel = level; b:SetDrawLevel(level) end
    local s = math.floor(PinSize() * (d.scale or 1) + 0.5) + (d.extra or 0)
    if b.cSize ~= s then b.cSize = s; b:SetDimensions(s, s) end
    PlaceUnder(b, MM.top, 8, d.base, s)
    if b.cTex ~= d.tex then
        b.cTex = d.tex
        b:SetTexture(d.tex)
        Animate(b, nil)
        b:SetTextureCoords(0, 1, 0, 1)
        if d.frames then Animate(b, d.frames, d.fps or 12) end
    end
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist > 0 then dx, dy = dx * R / dist, dy * R / dist end
    if b.cX ~= dx or b.cY ~= dy then
        b.cX, b.cY = dx, dy
        b:ClearAnchors()
        b:SetAnchor(CENTER, MM.top, CENTER, dx, dy)
    end
    if b:IsHidden() then b:SetHidden(false) end
end

local function HideRim(from)
    for i = from, #rimPins do
        rimPins[i]:SetHidden(true)
        if rimPins[i].under then rimPins[i].under:SetHidden(true) end
    end
end

local function PlaceDyn()
    local R = D() / 2
    local W = st.W
    local size = PinSize()
    local n, rim = 0, 0
    for _, d in ipairs(MM.dyn or {}) do
        local x, y = d.x, d.y
        if d.unit then
            local ux, uy, _, shown = GetMapPlayerPosition(d.unit)
            if shown then x, y = ux, uy else x = nil end
        end
        if x then
            local dx, dy = (x - st.cx) * W, (y - st.cy) * W
            local dist = math.sqrt(dx * dx + dy * dy)
            local s = d.small and math.floor(size * 0.7 + 0.5) or (d.scale and math.floor(size * d.scale + 0.5)) or size
            -- la que sigues, 3 píxeles más grande para que destaque
            s = s + (d.extra or 0)
            local lim = R - s * 0.5 - 2
            if (d.assisted or d.rim) and dist > R - IconSize() * 0.5 then
                rim = rim + 1
                PlaceRim(rim, d, dx, dy, R)
            elseif d.rimOnly and dist <= lim then
                -- área de búsqueda a la vista: se ve el círculo, no el icono
            elseif dist <= lim or d.edge then
                if dist > lim then
                    dx, dy = dx * lim / dist, dy * lim / dist
                end
                n = n + 1
                -- solo se cambia lo que cambió (esto corre cada fotograma)
                local p = dynPins[n]
                if not p then
                    p = NWUI.Tex(MM.clip, nil, 6)
                    p:SetPixelRoundingEnabled(false)
                    dynPins[n] = p
                end
                if p.cTex ~= d.tex or p.cTint ~= d.tint or p.cAssisted ~= d.assisted then
                    p.cTex, p.cTint, p.cAssisted = d.tex, d.tint, d.assisted
                    p:SetTexture(d.tex)
                    Animate(p, nil)
                    p:SetTextureCoords(0, 1, 0, 1)
                    if d.frames then Animate(p, d.frames, d.fps or 12) end
                    p:SetDrawLevel(d.assisted and 8 or (d.base and 7 or 6))
                end
                PlaceUnder(p, MM.clip, 6, d.base, s)
                -- el color se pone siempre (al reusar un icono no se hereda
                -- el de otro tipo de misión)
                local tint = d.tint or WHITE
                if p.cCol ~= tint then p.cCol = tint; NWUI.SetColor(p, tint) end
                if p.cSize ~= s then p.cSize = s; p:SetDimensions(s, s) end
                if p:IsHidden() then p:SetHidden(false) end
                if p.cX ~= dx or p.cY ~= dy then
                    p.cX, p.cY = dx, dy
                    p:ClearAnchors()
                    p:SetAnchor(CENTER, MM.clip, CENTER, dx, dy)
                end
            end
        end
    end
    HideFrom(dynPins, n + 1)
    HideRim(rim + 1)
end

-- ---------------------------------------------------------------------
-- Cada fotograma (solo mientras se ve)
-- ---------------------------------------------------------------------
local function Update()
    if not MM.root or MM.paused then return end
    local x, y, _, shown, symbolic = GetMapPlayerPosition("player")
    -- zoom suave al cambiar de mapa o de zoom (según el tiempo que pasó: dura
    -- lo mismo a 30 que a 144 fotogramas por segundo)
    local now = GetFrameTimeMilliseconds()
    local steps = zo_clamp((now - (st.at or now - 16)) / 16.7, 0.05, 6)
    st.at = now
    if math.abs(st.W - st.targetW) > 0.5 then
        st.W = st.W + (st.targetW - st.W) * (1 - 0.82 ^ steps)
        LayoutTiles()
    elseif st.W ~= st.targetW then
        st.W = st.targetW
        LayoutTiles()
    end
    if st.fade < 1 then
        st.fade = math.min(1, st.fade + 0.12 * steps)
        MM.map:SetAlpha(st.fade)
    end
    if shown and (x ~= 0 or y ~= 0) then
        st.x, st.y = x, y
        -- el centro de la vista sigue al jugador, pero se detiene en el borde
        -- del mapa: así nunca se ve lo que queda fuera (oscuro) y es la
        -- flecha la que se acerca al borde (mazmorras, cuevas, casas...)
        local r = (D() / 2) / st.W
        local cx, cy
        if r >= 0.5 then
            cx, cy = 0.5, 0.5
        else
            cx = math.max(r, math.min(1 - r, x))
            cy = math.max(r, math.min(1 - r, y))
        end
        st.cx, st.cy = cx, cy
        -- quieto no se toca nada: mover el mapa recoloca también todos los
        -- iconos que lleva pegados
        local mx, my = -cx * st.W, -cy * st.W
        if mx ~= st.mx or my ~= st.my then
            st.mx, st.my = mx, my
            MM.map:ClearAnchors()
            MM.map:SetAnchor(TOPLEFT, MM.clip, CENTER, mx, my)
        end
        local ax, ay = (x - cx) * st.W, (y - cy) * st.W
        if ax ~= st.ax or ay ~= st.ay then
            st.ax, st.ay = ax, ay
            MM.arrow:ClearAnchors()
            MM.arrow:SetAnchor(CENTER, MM.top, CENTER, ax, ay)
        end
        MM.arrow:SetHidden(false)
        -- como el mapa del juego: la flecha mira hacia donde mira la cámara
        local rot = symbolic and 0 or GetPlayerCameraHeading()
        if rot ~= st.rot then st.rot = rot; MM.arrow:SetTextureRotation(rot) end
        if MM.EdgeWatch then MM.EdgeWatch(x, y) end
    else
        MM.arrow:SetHidden(true)
    end
    PlaceDyn()
end

-- ---------------------------------------------------------------------
-- Mapa del jugador (se comprueba cada segundo y al cambiar de zona)
-- ---------------------------------------------------------------------
-- Al llegar a un sitio (viajar a un jugador, una pantalla de carga) el juego
-- a veces da un momento el mapa con 1 sola pieza: esa pieza estirada dejaba el
-- círculo de un solo color. El número de piezas también cuenta para saber si
-- el mapa es otro, y así se vuelve a dibujar en cuanto el juego da el bueno.
local function MapKey()
    local nh, nv = GetMapNumTiles()
    return tostring(GetMapTileTexture(1)) .. "|" .. tostring(nh) .. "x" .. tostring(nv) .. "|" .. tostring(GetMapType())
end

-- Las piezas que se ven son las del mapa actual (una sola comparación de
-- texto por pieza, una vez por segundo)
local function TilesOk()
    for i = 1, (st.nh or 1) * (st.nv or 1) do
        local t = tiles[i]
        if not t or t:GetTextureFileName() ~= GetMapTileTexture(i) then return false end
    end
    return true
end

-- El mapa grande se considera abierto también mientras se está abriendo o
-- cerrando, y mientras usas un santuario o un transitus de Cyrodiil: el
-- juego elige el mapa del viaje justo antes de mostrarlo y, si el minimapa
-- lo devolvía en ese instante al mapa donde estás (p. ej. el de un pueblo),
-- el mapa del transitus quedaba atrapado ahí sin poder alejarse con clic
-- derecho
local MAP_SCENES = { "worldMap", "gamepad_worldMap" }
local function WorldMapOpen()
    if ZO_WorldMap_IsWorldMapShowing() then return true end
    local it = GetInteractionType()
    if it == INTERACTION_FAST_TRAVEL or it == INTERACTION_FAST_TRAVEL_KEEP then return true end
    for _, name in ipairs(MAP_SCENES) do
        local scene = SCENE_MANAGER:GetScene(name)
        if scene and scene:GetState() ~= SCENE_HIDDEN then return true end
    end
    return false
end

OnMyMap = function()
    return st.key == nil or (st.key == MapKey() and not WorldMapOpen())
end

local function Rebuild()
    st.key = MapKey()
    st.mtype = GetMapType()
    MM.rebuilds = (MM.rebuilds or 0) + 1
    MM.lastRebuild = GetFrameTimeMilliseconds()
    BuildTiles()
    st.targetW = TargetW()
    if st.W <= 0 then st.W = st.targetW end
    st.fade = 0
    MM.map:SetAlpha(0)
    RefreshStatic()
    -- otro mapa: las áreas del anterior no valen (llegan de nuevo enseguida)
    for _, a in ipairs(questAreas) do a:SetHidden(true) end
    MM.RefreshQuests()
    MM.dyn = DynList()
end

-- ---------------------------------------------------------------------
-- Borde de los mapas pequeños (ciudades y subzonas): el juego sigue en el
-- mapa de la ciudad hasta que sales de su zona, pero el círculo ya mostraba
-- lo que hay fuera de ese mapa (una franja oscura). En cuanto el círculo
-- llega al borde se pasa al mapa de la zona que la contiene (como alejar el
-- mapa grande) y se vuelve al de la ciudad cuando estás bien dentro otra vez
-- (con margen, para que no salte de uno a otro). Dónde acaba la ciudad
-- dentro de la zona lo dice el juego (GetUniversallyNormalizedMapInfo): no
-- hace falta cambiar de mapa para comprobarlo, solo unas cuentas.
-- ---------------------------------------------------------------------
local EDGE_OUT = 1.0    -- se aleja cuando el borde llega al círculo
local EDGE_IN = 1.3     -- vuelve cuando el borde queda un 30 % más lejos
local edge = { out = false, noParent = {} }
MM.edge = edge

local function EdgeRule()
    local wasOut = edge.out
    edge.out = false
    if GetMapType() ~= MAPTYPE_SUBZONE or GetMapContentType() == MAP_CONTENT_DUNGEON then return end
    local key = MapKey()
    if edge.noParent[key] then return end
    local x, y, _, shown = GetMapPlayerPosition("player")
    if not shown then return end
    local r = (D() / 2) / TargetW()
    local m = math.min(x, 1 - x, y, 1 - y)
    if m >= r * (wasOut and EDGE_IN or EDGE_OUT) then return end
    local subId = GetCurrentMapId()
    local sox, soy, ssx, ssy = GetUniversallyNormalizedMapInfo(subId)
    local res = MapZoomOut()
    local px, py, _, pshown = GetMapPlayerPosition("player")
    local t = GetMapType()
    if res == SET_MAP_RESULT_FAILED or not pshown or t == MAPTYPE_WORLD or t == MAPTYPE_COSMIC
        or px < 0 or px > 1 or py < 0 or py > 1 then
        -- no tiene un mapa de zona alrededor (casas, sitios aparte): se
        -- queda en el suyo y no se vuelve a intentar con este mapa
        SetMapToPlayerLocation()
        edge.noParent[key] = true
        return
    end
    local pox, poy, psx, psy = GetUniversallyNormalizedMapInfo(GetCurrentMapId())
    if not (ssx and psx and ssx > 0 and psx > 0 and ssy > 0 and psy > 0) then
        SetMapToPlayerLocation()
        edge.noParent[key] = true
        return
    end
    edge.out = true
    edge.subId, edge.r, edge.ratio = subId, r, ssx / psx
    edge.sub = { ox = sox, oy = soy, sx = ssx, sy = ssy }
    edge.par = { ox = pox, oy = poy, sx = psx, sy = psy }
end

function MM.CheckMap(force)
    if not MM.root or WorldMapOpen() then return end
    local wasOut, oldW, oldSub = edge.out, st.W, edge.subId
    local res = SetMapToPlayerLocation()
    MM.lastSetMap = res
    EdgeRule()
    -- el juego (o otro addon) cambia a menudo el mapa actual y al volver
    -- dice "cambiado" aunque sea el mismo mapa: solo se redibuja si de
    -- verdad es otro (redibujar volvía a pedir las misiones y tardaban)
    if force or MapKey() ~= st.key then
        -- entre la ciudad y su zona: el mapa nuevo empieza a la misma escala
        -- que el que se veía (sin fundido) y luego se ajusta suavemente
        local factor
        if not force and oldW > 0 and edge.ratio then
            if edge.out and not wasOut then
                factor = 1 / edge.ratio
            elseif wasOut and not edge.out and GetCurrentMapId() == oldSub then
                factor = edge.ratio
            end
        end
        Rebuild()
        if factor then
            st.W = oldW * factor
            st.fade = 1
            MM.map:SetAlpha(1)
            LayoutTiles()
        end
        MM.edgeSwitches = (MM.edgeSwitches or 0) + (factor and 1 or 0)
    end
    -- El mapa grande y los addons de iconos (HarvestMap, LibMapPins...) solo
    -- se ponen al día con este aviso, y el juego solo lo manda si el mapa
    -- cambia al abrirlo. Como ya lo había cambiado el minimapa, el mapa
    -- grande se abría con el dibujo de la zona anterior.
    local key = MapKey()
    if MM.inWorld and MM.announced ~= key then
        MM.announced = key
        MM.announces = (MM.announces or 0) + 1
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
    end
end

-- Cada fotograma solo se hacen unas cuentas con tu posición (que ya se
-- tiene); el mapa solo se cambia al cruzar el límite (como mucho 4 veces
-- por segundo)
function MM.EdgeWatch(x, y)
    local now = GetFrameTimeMilliseconds()
    if now - (edge.at or 0) < 250 then return end
    if edge.out then
        local sx = (edge.par.ox + x * edge.par.sx - edge.sub.ox) / edge.sub.sx
        local sy = (edge.par.oy + y * edge.par.sy - edge.sub.oy) / edge.sub.sy
        if math.min(sx, 1 - sx, sy, 1 - sy) > edge.r * EDGE_IN then
            edge.at = now
            MM.CheckMap()
        end
    elseif st.mtype == MAPTYPE_SUBZONE and not edge.noParent[st.key] then
        if math.min(x, 1 - x, y, 1 - y) < (D() / 2) / st.targetW * EDGE_OUT then
            edge.at = now
            MM.CheckMap()
        end
    end
end

-- Al cruzar de una zona a otra el juego tarda un momento en saber en qué
-- mapa estás: se vuelve a comprobar unas cuantas veces
local function CheckSoon()
    MM.CheckMap()
    for _, ms in ipairs({ 400, 1200, 2500, 5000 }) do
        zo_callLater(function() MM.CheckMap() end, ms)
    end
end

local function SlowTick()
    if not MM.root or MM.paused then return end
    -- el mapa solo se vuelve a pedir si ya no estás en el que se ve: fuera
    -- de él o al borde (cambiar de mapa cada segundo provocaba tirones)
    local x, y, _, shown = GetMapPlayerPosition("player")
    if not shown or x <= 0.002 or x >= 0.998 or y <= 0.002 or y >= 0.998 then
        MM.CheckMap()
    elseif MapKey() ~= st.key then
        -- otro (el juego u otro addon) cambió el mapa actual: se vuelve al
        -- tuyo y solo se redibuja si de verdad cambiaste de mapa
        MM.CheckMap()
    elseif not TilesOk() then
        -- mismo mapa, pero alguna pieza llegó vacía o de otro mapa: se
        -- vuelven a poner las piezas (los iconos ya estaban bien)
        MM.tileFixes = (MM.tileFixes or 0) + 1
        BuildTiles()
        LayoutTiles()
    end
    MM.slowAt = GetFrameTimeMilliseconds()
    if MM.staticDirty then RefreshStatic() end
    if MM.questsDirty then MM.RefreshQuests() end
    -- la misión que sigues: su posición se vuelve a pedir si te moviste
    if shown and MM.slowAt - (MM.followAt or 0) >= FOLLOW_EVERY_MS
        and math.abs(x - (MM.followX or -1)) + math.abs(y - (MM.followY or -1)) > FOLLOW_MOVE then
        MM.RefreshFollowed()
    end
    MM.dyn = DynList()
    if MM.avaMoving then RefreshAvAObjectives() end
    -- iconos de otros addons: quieto en el sitio salen los mismos, así que
    -- solo se repasan al moverte (o cada 5 s por si el addon cambió algo)
    local since = MM.slowAt - (MM.extraAt or 0)
    if since >= EXTRA_EVERY_MS then
        local r = (D() / 2) / st.W * 0.05
        local dx, dy = x - (MM.extraX or -9), y - (MM.extraY or -9)
        if since >= EXTRA_STILL_MS or MM.extraW ~= st.W or dx * dx + dy * dy > r * r then
            MM.extraX, MM.extraY, MM.extraW = x, y, st.W
            RefreshExtraPins()
            RefreshHarvestPins()
        end
    end
    -- zonas de yacimientos: si cambió el tamaño del mapa (zoom) se recolocan
    if (MM.digCount or 0) > 0 and MM.digW ~= st.W then RefreshDigSites() end
    -- si el último dibujo de los iconos del mapa no terminó, se repite
    if MM.staticDone ~= MM.staticStart then RefreshStatic() end
end

-- ---------------------------------------------------------------------
-- Disposición (tamaño, recorte circular y adornos)
-- ---------------------------------------------------------------------
local function Clip()
    local c = MM.clip
    local cx, cy = c:GetCenter()
    -- el borde del recorte queda debajo del aro dorado (se ve limpio)
    if cx and cy then c:SetCircularClip(cx, cy, D() / 2 - 2) end
end

function MM.Layout()
    if not MM.root then return end
    local d = D()
    MM.root:SetDimensions(d, d)
    MM.top:SetDimensions(d, d)
    MM.clip:SetDimensions(d, d)
    MM.glow:SetDimensions(d * 1.18, d * 1.18)
    NWUI.SetColor(MM.glow, C.gold, 0.6)
    NWUI.SetColor(MM.ring, C.gold)
    local a = math.floor(d * 0.105 + 0.5)
    MM.arrow:SetDimensions(a, a)
    -- N: medallón oscuro con aro dorado, centrado sobre el borde de arriba
    local n = math.floor(d * 0.12 + 0.5)
    MM.nDisc:SetDimensions(n, n)
    MM.nRing:SetDimensions(n, n)
    NWUI.SetColor(MM.nRing, C.gold)
    MM.nGlow:SetDimensions(n * 1.6, n * 1.6)
    NWUI.SetColor(MM.nGlow, C.gold, 0.7)
    MM.nLabel:SetFont("$(STONE_TABLET_FONT)|" .. math.max(12, math.floor(n * 0.62 + 0.5)) .. "|soft-shadow-thin")
    -- este, sur y oeste: puntos claros justo por fuera del borde
    local dot = math.max(10, math.floor(d * 0.048 + 0.5))
    local gap = math.max(4, math.floor(d * 0.016 + 0.5))
    for _, p in ipairs(MM.dots) do p:SetDimensions(dot, dot) end
    local off = d / 2 + gap + dot * 0.29
    MM.dots[1]:ClearAnchors(); MM.dots[1]:SetAnchor(CENTER, MM.top, CENTER, off, 0)
    MM.dots[2]:ClearAnchors(); MM.dots[2]:SetAnchor(CENTER, MM.top, CENTER, 0, off)
    MM.dots[3]:ClearAnchors(); MM.dots[3]:SetAnchor(CENTER, MM.top, CENTER, -off, 0)
    st.targetW = TargetW()
    RefreshStatic()
    Clip()
end

-- ajustes: mostrar u ocultar tipos de misión al momento
function MM.RefreshDyn()
    if not MM.root then return end
    -- los iconos se leen del mapa actual: primero que sea el tuyo
    MM.CheckMap()
    MM.dyn = DynList()
    RefreshStatic()
end

-- /nwuic minimapa: estado (para encontrar por qué algo no se ve)
function MM.Diag()
    local x, y, _, shown = GetMapPlayerPosition("player")
    local assisted = 0
    for _, q in ipairs(questPins) do if q.assisted then assisted = assisted + 1 end end
    local pending = 0
    for _ in pairs(questTasks) do pending = pending + 1 end
    local lines = {
        string.format("mapa=%s tipo=%s piezas=%dx%d (juego %s) bien=%s arregladas=%d ancho=%d", tostring(GetMapName()), tostring(GetMapType()),
            st.nh or 0, st.nv or 0, table.concat({ GetMapNumTiles() }, "x"), tostring(TilesOk()), MM.tileFixes or 0, math.floor(st.W)),
        string.format("tú=%.3f,%.3f visible=%s pausa=%s últimoCambio=%s", x or 0, y or 0, tostring(shown), tostring(MM.paused), tostring(MM.lastSetMap)),
        string.format("misiones: pedidas=%d respuestas=%d iconos=%d seguida=%d áreas=%d repedida=%d veces", pending, MM.questAnswers or 0, #questPins, assisted, MM.areaCount or 0, MM.followCount or 0),
    }
    -- iconos que se ven ahora mismo en el minimapa, por textura
    local function Count(pool, label)
        local seen = {}
        for _, p in ipairs(pool) do
            if not p:IsControlHidden() then
                local t = (p.cTex or p:GetTextureFileName() or "?"):match("([^/]+)%.dds$") or "?"
                seen[t] = (seen[t] or 0) + 1
            end
        end
        local out = {}
        for t, n in pairs(seen) do out[#out + 1] = t .. "=" .. n end
        table.sort(out)
        lines[#lines + 1] = label .. ": " .. (#out > 0 and table.concat(out, " ") or "-")
    end
    Count(dynPins, "visibles (misiones/grupo)")
    Count(staticPins, "visibles (mapa)")
    local rim = 0
    for _, p in ipairs(rimPins) do if not p:IsControlHidden() then rim = rim + 1 end end
    local now = GetFrameTimeMilliseconds()
    lines[#lines + 1] = string.format("en el borde: %d  redibujados=%d (último hace %.1f s)", rim, MM.rebuilds or 0,
        ((now - (MM.lastRebuild or 0)) / 1000))
    local a = MM.avaCount or {}
    lines[#lines + 1] = string.format("cyrodiil=%s fortalezas=%d atacadas=%d peleas=%d pergaminos=%d campamentos=%d caminos=%d sinIcono=%d",
        tostring(IsInAvAZone()), a.keeps or 0, a.attack or 0, a.kills or 0, a.obj or 0, a.camps or 0, a.links or 0, MM.avaNoIcon or 0)
    local noParent = 0
    for _ in pairs(edge.noParent) do noParent = noParent + 1 end
    lines[#lines + 1] = string.format("borde de ciudad: alejado=%s cambios=%d sinZona=%d  avisos al mapa grande=%d pendiente=%s",
        tostring(edge.out), MM.edgeSwitches or 0, noParent, MM.announces or 0, tostring((MM.staticDirty or MM.questsDirty) == true))
    lines[#lines + 1] = string.format("iconos de otros addons (cerca)=%d  HarvestMap=%s (cerca=%d)  yacimientos=%d",
        MM.extraCount or 0, tostring(Harvest ~= nil and Harvest.pinController ~= nil), MM.harvestCount or 0, MM.digCount or 0)
    lines[#lines + 1] = string.format("iconos del mapa: dibujados=%d empezado hace %.1f s terminado=%s  revisión hace %.1f s",
        MM.staticRuns or 0, (now - (MM.staticStart or 0)) / 1000, tostring(MM.staticDone == MM.staticStart),
        (now - (MM.slowAt or 0)) / 1000)
    return lines
end

function MM.Init()
    local s = S()
    -- ajustes de versiones anteriores que ya no existen (misiones sin tomar,
    -- tipos de misión y correcciones de posición)
    s.questStory, s.questSide, s.questDaily, s.questOffer, s.questEvent = nil, nil, nil, nil, nil
    s.fixes, s.extra = nil, nil
    if not s.enabled then return end
    local tlw = WM:CreateTopLevelWindow("NWUIC_Minimap")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetMouseEnabled(false)
    MM.tlw = tlw
    local root = WM:CreateControl("NWUIC_MinimapRoot", tlw, CT_CONTROL)
    MM.root = root
    -- luz neón por fuera (detrás del mapa)
    MM.glow = NWUI.Tex(root, nil, 0)
    MM.glow:SetTexture(TEX .. "nw_mm_glow.dds")
    MM.glow:SetAnchor(CENTER, root, CENTER, 0, 0)
    -- el mapa, recortado en círculo
    local clip = WM:CreateControl("NWUIC_MinimapClip", root, CT_CONTROL)
    clip:SetAnchor(CENTER, root, CENTER, 0, 0)
    MM.clip = clip
    MM.bg = NWUI.Tex(clip, DARK, 0)
    MM.bg:SetAnchorFill(clip)
    MM.map = WM:CreateControl("NWUIC_MinimapMap", clip, CT_CONTROL)
    -- sombra interior (encima del mapa, debajo de los iconos)
    MM.vignette = NWUI.Tex(clip, { 0, 0, 0, 1 }, 3)
    MM.vignette:SetTexture(TEX .. "nw_mm_vignette.dds")
    MM.vignette:SetAnchorFill(clip)
    -- Encima, en su propia ventana: el aro dorado, tu flecha, la N y los
    -- puntos. El recorte circular se dibuja aparte, así que lo que tiene
    -- que verse por encima del mapa no puede estar en la misma ventana.
    local topw = WM:CreateTopLevelWindow("NWUIC_MinimapTop")
    topw:SetAnchorFill(GuiRoot)
    topw:SetMouseEnabled(false)
    topw:SetDrawTier(DT_MEDIUM)
    MM.topw = topw
    local top = WM:CreateControl("NWUIC_MinimapTopRoot", topw, CT_CONTROL)
    top:SetAnchor(CENTER, root, CENTER, 0, 0)
    MM.top = top
    -- borde dorado
    MM.ring = NWUI.Tex(top, nil, 1)
    MM.ring:SetTexture(TEX .. "nw_mm_ring.dds")
    MM.ring:SetAnchorFill(top)
    -- flecha del jugador (icono del mapa del juego): en el centro, salvo
    -- junto al borde del mapa (ahí el mapa se detiene y se mueve la flecha)
    MM.arrow = NWUI.Tex(top, nil, 2)
    MM.arrow:SetTexture(PLAYER_TEX)
    MM.arrow:SetAnchor(CENTER, top, CENTER, 0, 0)
    -- N
    MM.nGlow = NWUI.Tex(top, nil, 2)
    MM.nGlow:SetTexture(TEX .. "nw_mm_dot.dds")
    MM.nGlow:SetAnchor(CENTER, top, TOP, 0, 0)
    MM.nDisc = NWUI.Tex(top, DARK, 3)
    MM.nDisc:SetTexture(TEX .. "nw_mm_disc.dds")
    MM.nDisc:SetAnchor(CENTER, top, TOP, 0, 0)
    MM.nRing = NWUI.Tex(top, nil, 4)
    -- aro de la N con el mismo grosor que el del mapa
    MM.nRing:SetTexture(TEX .. "nw_mm_nring.dds")
    MM.nRing:SetAnchor(CENTER, top, TOP, 0, 0)
    MM.nLabel = NWUI.Label(top, "$(STONE_TABLET_FONT)|18|soft-shadow-thin", IVORY, "N")
    MM.nLabel:SetDrawLevel(5)
    MM.nLabel:SetAnchor(CENTER, MM.nDisc, CENTER, 0, 1)
    MM.dots = {}
    for i = 1, 3 do
        local p = NWUI.Tex(top, IVORY, 2)
        p:SetTexture(TEX .. "nw_mm_dot.dds")
        MM.dots[i] = p
    end

    NWUI.RegisterMovable(root, "minimap", function(c)
        c:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 70)
    end, NWUI.T("mv_minimap"), false, function(delta)
        -- rueda en el modo edición: tamaño
        s.size = zo_clamp((s.size or 250) + (delta > 0 and 10 or -10), 160, 400)
        MM.Layout()
    end)
    -- el recorte circular va en coordenadas de pantalla: se rehace al moverlo
    clip:SetHandler("OnRectChanged", Clip)

    MM.fragment = NWUI.SafeFragment(tlw, 200)
    NWUI.AddToHud(MM.fragment)
    MM.topFragment = NWUI.SafeFragment(topw, 200)
    NWUI.AddToHud(MM.topFragment)
    -- solo trabaja mientras se ve
    MM.fragment:RegisterCallback("StateChange", function(_, new)
        if new == SCENE_FRAGMENT_SHOWING then
            MM.paused = false
            MM.CheckMap()
            -- al volver de los ajustes: aplica los cambios ya
            MM.dyn = DynList()
            RefreshStatic()
            EVENT_MANAGER:RegisterForUpdate("NWUIC_MinimapFrame", 0, Update)
            EVENT_MANAGER:RegisterForUpdate("NWUIC_MinimapSlow", 500, SlowTick)
        elseif new == SCENE_FRAGMENT_HIDDEN then
            MM.paused = true
            EVENT_MANAGER:UnregisterForUpdate("NWUIC_MinimapFrame")
            EVENT_MANAGER:UnregisterForUpdate("NWUIC_MinimapSlow")
        end
    end)

    NWUI.On("NWUIC_MM_QuestPos", "EVENT_QUEST_POSITION_REQUEST_COMPLETE", function(...)
        OnQuestPosition(...)
        MM.dyn = DynList()
        RefreshQuestAreas()
    end)
    local function Quests()
        NWUI.Throttle("NWUIC_MM_Quests", 400, MM.RefreshQuests, 1200)
    end
    for _, ev in ipairs({ "EVENT_QUEST_ADDED", "EVENT_QUEST_ADVANCED", "EVENT_QUEST_REMOVED",
        "EVENT_QUEST_CONDITION_COUNTER_CHANGED", "EVENT_QUEST_LIST_UPDATED" }) do
        NWUI.On("NWUIC_MM_" .. ev, ev, Quests)
    end
    FOCUSED_QUEST_TRACKER:RegisterCallback("QuestTrackerAssistStateChanged", Quests)
    local function Statics() NWUI.Throttle("NWUIC_MM_Static", 400, RefreshStatic) end
    for _, ev in ipairs({ "EVENT_FAST_TRAVEL_NETWORK_UPDATED", "EVENT_POI_DISCOVERED", "EVENT_POI_UPDATED",
        "EVENT_WORLD_EVENT_ACTIVATED", "EVENT_WORLD_EVENT_DEACTIVATED", "EVENT_WORLD_EVENT_ACTIVE_LOCATION_CHANGED" }) do
        NWUI.On("NWUIC_MM_" .. ev, ev, Statics)
    end
    -- Cyrodiil: el juego avisa de cada cambio; se junta todo y se redibuja
    -- como mucho cada 0,3 s (en plena batalla llegan muchos avisos)
    local function AvA()
        if MM.paused then return end
        NWUI.Throttle("NWUIC_MM_AvA", 300, RefreshAvA, 600)
    end
    for _, ev in ipairs({ "EVENT_KEEPS_INITIALIZED", "EVENT_KEEP_INITIALIZED", "EVENT_KEEP_ALLIANCE_OWNER_CHANGED",
        "EVENT_KEEP_UNDER_ATTACK_CHANGED", "EVENT_KEEP_GATE_STATE_CHANGED", "EVENT_FAST_TRAVEL_KEEP_NETWORK_UPDATED",
        "EVENT_FAST_TRAVEL_KEEP_NETWORK_LINK_CHANGED", "EVENT_OBJECTIVES_UPDATED",
        "EVENT_OBJECTIVE_CONTROL_STATE", "EVENT_FORWARD_CAMPS_UPDATED", "EVENT_CURRENT_CAMPAIGN_CHANGED" }) do
        NWUI.On("NWUIC_MM_A_" .. ev, ev, AvA)
    end
    NWUI.On("NWUIC_MM_A_Kills", "EVENT_KILL_LOCATIONS_UPDATED", function()
        if MM.paused then return end
        NWUI.Throttle("NWUIC_MM_AvAKills", 500, RefreshAvAKills, 1000)
    end)
    local function Units() MM.dyn = DynList() end
    for _, ev in ipairs({ "EVENT_WORLD_EVENT_UNIT_CREATED", "EVENT_WORLD_EVENT_UNIT_DESTROYED",
        "EVENT_WORLD_EVENT_UNIT_CHANGED_PIN_TYPE", "EVENT_WORLD_EVENT_ACTIVATED", "EVENT_WORLD_EVENT_DEACTIVATED" }) do
        NWUI.On("NWUIC_MM_U_" .. ev, ev, Units)
    end
    -- yacimientos: al adivinar una pista, al excavar y al cambiar la que sigues
    -- (los mismos avisos que usa el mapa del juego)
    NWUI.On("NWUIC_MM_DigTrack", "EVENT_ANTIQUITY_TRACKING_UPDATE", RefreshDigSites)
    ANTIQUITY_DATA_MANAGER:RegisterCallback("AntiquitiesUpdated", RefreshDigSites)
    ANTIQUITY_DATA_MANAGER:RegisterCallback("SingleAntiquityDigSitesUpdated", RefreshDigSites)
    -- tras una pantalla de carga (viajar, ir con un jugador) el mapa se
    -- dibuja enseguida y se vuelve a mirar unas veces por si el juego aún
    -- no tenía el mapa completo
    NWUI.On("NWUIC_MM_EVENT_PLAYER_ACTIVATED", "EVENT_PLAYER_ACTIVATED", function()
        MM.inWorld = true   -- antes de entrar al mundo no se avisa a nadie
        MM.CheckMap(true)
        CheckSoon()
    end)
    NWUI.On("NWUIC_MM_EVENT_ZONE_CHANGED", "EVENT_ZONE_CHANGED", CheckSoon)
    -- si el juego (o el mapa al cerrarlo) cambia de mapa, se sigue
    -- (un momento después, para no cruzarse con el juego mientras abre el mapa)
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function()
        MM.announced = MapKey()   -- el que enseña ahora el mapa grande
        NWUI.Throttle("NWUIC_MM_MapChanged", 250, function()
            if not MM.paused then MM.CheckMap() end
        end)
    end)

    MM.Layout()
    MM.CheckMap(true)
end
