-- ImperialMinimap (deo Imperial UI Suite)
if ImperialUI.Use("ImperialMinimap") then
-- Imperial Minimap
-- Rotaciona mini mapa u imperijalnom zlatnom okviru.
-- Koristi prave slike mape iz igre (iste kao na mapi sveta).

ImperialMinimap = ImperialMinimap or {}
local IM = ImperialMinimap
IM.name = "ImperialMinimap"

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local TEX = "ImperialUISuite/textures/map/"
local FRAME_HOLE = 200 / 512    -- poluprecnik providne rupe u okviru (deo velicine)
local LETTER_R   = 219 / 512    -- poluprecnik na kome stoje slova N/E/S/W
local BASE_MAP   = 5            -- velicina cele mape = velicina mini mape * BASE_MAP * zum
local MAX_GROUP  = 24
local MAX_POIS   = 80

local GOLD       = { 0.79, 0.65, 0.35 }
local GOLD_LIGHT = { 0.95, 0.87, 0.65 }

local defaults = {
    point    = TOPRIGHT,
    relPoint = TOPRIGHT,
    x        = -20,
    y        = 20,
    size     = 260,
    zoom     = 1.0,     -- stari zajednicki zum (vise se ne koristi)
    zooms    = { world = 1.0, city = 1.0, delve = 1.0, pd = 1.0, dungeon = 1.0 },
    worldFrame = true, -- zlatni okvir oko velike mape (M)
    rotate   = true,   -- mapa se okrece
    follow   = "camera", -- "camera" = prati okretanje misem, "player" = prati smer lika
    pinScale = 1.0,
    digsites = true,   -- oblasti iskopavanja antikviteta
    digScale = 1.0,    -- velicina markera za iskopine
    areas    = "dig",  -- "dig" = samo iskopine, "all" = sve oblasti sa velike mape
    rotSign  = 1,      -- ispravka smera okretanja (/imap fix)
    locked   = true,
    pois     = true,
    group    = true,
    showZone = true,
}

IM.tiles   = {}
IM.pois    = {}   -- kontrole za oznake
IM.poiData = {}   -- { x, y, icon, key }
IM.group   = {}
IM.letters = {}

------------------------------------------------------------
-- Pomocne funkcije
------------------------------------------------------------
local function Print(msg)
    d("|cC9A55A[Imperial Minimap]|r " .. msg)
end

local function Texture(parent, layer, level, path)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetDrawLayer(layer)
    t:SetDrawLevel(level)
    if path then t:SetTexture(path) end
    return t
end

-- okretanje tacke (dx, dy) za ugao t, isto kao SetTextureRotation(t)
local function Rotate(dx, dy, t)
    local c, s = math.cos(t), math.sin(t)
    return dx * c + dy * s, -dx * s + dy * c
end

------------------------------------------------------------
-- Zum se pamti posebno za: otvoreni svet, grad, delve, javni dungeon, grupni dungeon
------------------------------------------------------------
local CATEGORY_NAME = {
    world = "overland", city = "city", delve = "delve",
    pd = "public dungeon", dungeon = "group dungeon",
}
IM.instNames = {}  -- [ime] = "delve" ili "pd"

local function IndexInstances()
    for zoneIndex = 1, GetNumZones() do
        for poi = 1, GetNumPOIs(zoneIndex) do
            local _, _, _, icon = GetPOIMapInfo(zoneIndex, poi)
            local kind
            if icon and string.find(icon, "delve", 1, true) then
                kind = "delve"
            elseif POI_TYPE_PUBLIC_DUNGEON and GetPOIType(zoneIndex, poi) == POI_TYPE_PUBLIC_DUNGEON then
                kind = "pd"
            end
            if kind then
                IM.instNames[zo_strformat("<<C:1>>", GetPOIInfo(zoneIndex, poi))] = kind
            end
        end
    end
end

local function DetectCategory()
    local zoneName = zo_strformat("<<C:1>>", GetZoneNameByIndex(GetUnitZoneIndex("player")))
    local kind = IM.instNames[zoneName]
    if kind then return kind end
    if IsUnitInDungeon("player") then
        local diff = GetCurrentZoneDungeonDifficulty and GetCurrentZoneDungeonDifficulty() or 0
        if diff ~= (DUNGEON_DIFFICULTY_NONE or 0) then return "dungeon" end
        return "delve"
    end
    if GetMapType() == MAPTYPE_SUBZONE then return "city" end
    return "world"
end

function IM.GetZoom()
    return IM.sv.zooms[IM.category or "world"] or 1
end

function IM.SetZoom(z)
    IM.sv.zooms[IM.category or "world"] = zo_clamp(z, 0.3, 6)
end

------------------------------------------------------------
-- Slike mape (tile-ovi)
------------------------------------------------------------
function IM.RebuildMap()
    local nh, nv = GetMapNumTiles()
    IM.numH, IM.numV = nh or 0, nv or 0
    local count = IM.numH * IM.numV

    for i = 1, count do
        local tile = IM.tiles[i]
        if not tile then
            tile = Texture(IM.scroll, DL_BACKGROUND, 1)
            IM.tiles[i] = tile
        end
        tile:SetTexture(GetMapTileTexture(i))
        tile.col = (i - 1) % IM.numH
        tile.row = math.floor((i - 1) / IM.numH)
        tile:SetHidden(false)
    end
    for i = count + 1, #IM.tiles do
        IM.tiles[i]:SetHidden(true)
    end

    IM.category = DetectCategory()
    IM.mapName = zo_strformat("<<C:1>>", GetMapName())
    if IM.zoneLabel then IM.zoneLabel:SetText(IM.mapName) end
    IM.RebuildPOIs()
end

-- prati da li je igrac presao na drugu mapu (grad, delve, nova zona)
function IM.CheckMap()
    if ZO_WorldMap_IsWorldMapShowing() then return end
    local result = SetMapToPlayerLocation()
    if result == SET_MAP_RESULT_MAP_CHANGED then
        -- igra tada osvezi pinove na mapi (questovi, wayshrine...) koje mini mapa kopira
        IM.selfChange = true
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        IM.selfChange = false
    end
    if result == SET_MAP_RESULT_MAP_CHANGED or IM.dirty or IM.numH == nil then
        IM.dirty = false
        IM.RebuildMap()
    end
end

------------------------------------------------------------
-- Pinovi: kopiraju se sa velike mape (questovi, wayshrine, POI,
-- kruzici iz WB tajmera i pinovi drugih addona)
------------------------------------------------------------
IM.pinData = {}
local MAX_PINS = 250
local PIN_BASE = 0.10    -- velicina pina u odnosu na velicinu mini mape

local function IsSkippedPinType(pinType)
    return pinType == MAP_PIN_TYPE_PLAYER
        or pinType == MAP_PIN_TYPE_GROUP
        or pinType == MAP_PIN_TYPE_GROUP_LEADER
end

local function IsEdgePin(pin, pinType)
    if pinType == MAP_PIN_TYPE_PLAYER_WAYPOINT or pinType == MAP_PIN_TYPE_RALLY_POINT then return true end
    if pin.IsAssisted and pin:IsAssisted() then return true end
    return false
end

-- tipovi pinova za iskopine antikviteta (svi MAP_PIN_TYPE_* sa ANTIQUITY ili DIG u imenu)
-- poznata imena tipova pinova za antikvitete (ne prolazimo kroz sve globalne vrednosti,
-- jer ESO ne dozvoljava addonima da diraju neke zasticene funkcije)
local DIG_TYPE_NAMES = {
    "MAP_PIN_TYPE_ANTIQUITY_DIG_SITE",
    "MAP_PIN_TYPE_TRACKED_ANTIQUITY_DIG_SITE",
    "MAP_PIN_TYPE_AUTO_TRACKED_ANTIQUITY_DIG_SITE",
    "MAP_PIN_TYPE_ANTIQUITY_DIG_SITE_TRACKED",
    "MAP_PIN_TYPE_ANTIQUITY_DIG_SITE_AUTO_TRACKED",
    "MAP_PIN_TYPE_ANTIQUITY",
}
local DIG_TYPES
local function IsDigSitePinType(pinType)
    if not DIG_TYPES then
        DIG_TYPES = {}
        for _, name in ipairs(DIG_TYPE_NAMES) do
            local value = rawget(_G, name)
            if type(value) == "number" then DIG_TYPES[value] = name end
        end
    end
    return DIG_TYPES[pinType] ~= nil
end

-- precnik oblasti kao deo sirine mape (0-1)
local function AreaDiameter(pin, control)
    if pin.radius and pin.radius > 0 then return pin.radius * 2 end
    if pin.GetRadius then
        local r = pin:GetRadius()
        if r and r > 0 then return r * 2 end
    end
    local container = _G["ZO_WorldMapContainer"]
    if control and container and container:GetWidth() > 0 then
        return control:GetWidth() / container:GetWidth()
    end
    return nil
end

IM.areaData = {}
IM.areas = {}

function IM.CollectPins()
    ZO_ClearNumericallyIndexedTable(IM.pinData)
    ZO_ClearNumericallyIndexedTable(IM.areaData)
    if not IM.sv.pois then
        for _, a in ipairs(IM.areas) do a:SetHidden(true) end
        for _, p in ipairs(IM.pois) do p:SetHidden(true) end
        return
    end
    local pm = ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
    if not pm or not pm.GetActiveObjects then return end

    for _, pin in pairs(pm:GetActiveObjects()) do
        local pinType = pin.GetPinType and pin:GetPinType()
        local isArea = pin.IsAreaPin and pin:IsAreaPin()
        -- iskopina antikviteta: samo zapamti mesto (crta se kao zlatni krug sa plavom tackom)
        local isDig = false
        if pinType and IM.sv.digsites then
            if IsDigSitePinType(pinType) then
                isDig = true
            else
                local c0 = pin:GetControl()
                local bg0 = pin.backgroundControl or (c0 and c0:GetNamedChild("Background"))
                local tex0 = string.lower(bg0 and bg0:GetTextureFileName() or "")
                if string.find(tex0, "antiquit", 1, true) or string.find(tex0, "digsite", 1, true) or string.find(tex0, "dig_site", 1, true) then
                    isDig = true
                end
            end
        end
        if isDig then
            local x, y = pin:GetNormalizedPosition()
            if x and y and x > 0 and y > 0 then
                local dup = false
                for _, dd in ipairs(IM.areaData) do
                    if math.abs(dd.x - x) < 0.01 and math.abs(dd.y - y) < 0.01 then dup = true break end
                end
                if not dup and #IM.areaData < 20 then
                    table.insert(IM.areaData, { x = x, y = y })
                end
            end
        elseif #IM.pinData < MAX_PINS and pinType and not isArea and not IsSkippedPinType(pinType) then
            local x, y = pin:GetNormalizedPosition()
            local control = pin:GetControl()
            local bg = pin.backgroundControl or (control and control:GetNamedChild("Background"))
            if x and y and bg and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                local tex = bg:GetTextureFileName()
                if tex and tex ~= "" then
                    local r, g, b, a = bg:GetColor()
                    local left, right, top, bottom = bg:GetTextureCoords()
                    local w = control and control:GetWidth() or 32
                    table.insert(IM.pinData, {
                        x = x, y = y, tex = tex,
                        r = r or 1, g = g or 1, b = b or 1, a = a or 1,
                        l = left or 0, rt = right or 1, t = top or 0, bt = bottom or 1,
                        scale = zo_clamp((w or 32) / 32, 0.6, 1.6),
                        edge = IsEdgePin(pin, pinType),
                    })
                end
            end
        end
    end

    for i, data in ipairs(IM.pinData) do
        local p = IM.pois[i]
        if not p then
            p = Texture(IM.scroll, DL_CONTROLS, 1)
            IM.pois[i] = p
        end
        p:SetTexture(data.tex)
        p:SetTextureCoords(data.l, data.rt, data.t, data.bt)
        p:SetColor(data.r, data.g, data.b, data.a)
        p:SetDrawLevel(data.edge and 3 or 1)
    end
    for i = #IM.pinData + 1, #IM.pois do
        IM.pois[i]:SetHidden(true)
    end

    for i in ipairs(IM.areaData) do
        if not IM.areas[i] then
            IM.areas[i] = Texture(IM.scroll, DL_CONTROLS, 4, TEX .. "dig.dds")   -- iznad pinova
        end
    end
    for i = #IM.areaData + 1, #IM.areas do
        IM.areas[i]:SetHidden(true)
    end
end

-- citanje pinova nikad ne sme da izbaci prozor sa greskom
function IM.SafeCollectPins()
    local ok, err = pcall(IM.CollectPins)
    if not ok and not IM.pinErrorShown then
        IM.pinErrorShown = true
        Print("Error reading pins (the minimap keeps working): " .. tostring(err))
    end
end

function IM.RebuildPOIs()
    IM.SafeCollectPins()
end

------------------------------------------------------------
-- Crtanje (vise puta u sekundi)
------------------------------------------------------------
function IM.Draw()
    if not IM.tlw or IM.tlw:IsHidden() or not IM.numH or IM.numH == 0 then return end
    local sv = IM.sv
    local px, py, heading = GetMapPlayerPosition("player")
    if not px then return end
    heading = heading or 0
    -- mapa prati kameru (okretanje misem) ili smer lika
    local camHeading = (sv.follow == "camera" and GetPlayerCameraHeading) and GetPlayerCameraHeading() or heading

    local size = sv.size
    local c = size / 2
    local radius = size * FRAME_HOLE
    local mapPx = size * BASE_MAP * IM.GetZoom()
    local t = sv.rotate and -camHeading or 0
    local tp = t * sv.rotSign  -- ugao za pozicije

    -- slike mape
    local tw, th = mapPx / IM.numH, mapPx / IM.numV
    local reach = radius + math.sqrt(tw * tw + th * th) / 2
    for i = 1, IM.numH * IM.numV do
        local tile = IM.tiles[i]
        local dx = ((tile.col + 0.5) / IM.numH - px) * mapPx
        local dy = ((tile.row + 0.5) / IM.numV - py) * mapPx
        if dx * dx + dy * dy > reach * reach then
            tile:SetHidden(true)
        else
            local rx, ry = Rotate(dx, dy, tp)
            tile:SetHidden(false)
            tile:ClearAnchors()
            tile:SetAnchor(CENTER, IM.scroll, TOPLEFT, c + rx, c + ry)
            tile:SetDimensions(tw + 1, th + 1)
            tile:SetTextureRotation(t)
        end
    end

    -- iskopine antikviteta: zlatni krug sa plavom tackom (na ivici kad su daleko)
    local digSize = size * 0.11 * (sv.digScale or 1)
    for i, data in ipairs(IM.areaData) do
        local a = IM.areas[i]
        local dx, dy = (data.x - px) * mapPx, (data.y - py) * mapPx
        local dist = math.sqrt(dx * dx + dy * dy)
        local limit = radius - digSize / 2
        if dist > limit and dist > 0 then
            dx, dy = dx * limit / dist, dy * limit / dist
        end
        local rx, ry = Rotate(dx, dy, tp)
        a:SetHidden(false)
        a:ClearAnchors()
        a:SetAnchor(CENTER, IM.scroll, TOPLEFT, c + rx, c + ry)
        a:SetDimensions(digSize, digSize)
    end

    -- pinovi sa velike mape
    local pinSize = size * PIN_BASE * (sv.pinScale or 1)
    for i, data in ipairs(IM.pinData) do
        local p = IM.pois[i]
        local ps = pinSize * data.scale
        local dx, dy = (data.x - px) * mapPx, (data.y - py) * mapPx
        local dist2 = dx * dx + dy * dy
        local limit = radius - ps / 2
        if dist2 > limit * limit and data.edge then
            -- assistovani quest i waypoint ostaju na ivici, u svom pravcu
            local k = limit / math.sqrt(dist2)
            dx, dy = dx * k, dy * k
            dist2 = limit * limit
        end
        if dist2 > limit * limit then
            p:SetHidden(true)
        else
            local rx, ry = Rotate(dx, dy, tp)
            p:SetHidden(false)
            p:ClearAnchors()
            p:SetAnchor(CENTER, IM.scroll, TOPLEFT, c + rx, c + ry)
            p:SetDimensions(ps, ps)
        end
    end

    -- clanovi grupe
    local gi = 0
    if sv.group and IsUnitGrouped("player") then
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and not AreUnitsEqual(tag, "player") and IsUnitOnline(tag) then
                local gx, gy = GetMapPlayerPosition(tag)
                if gx and (gx ~= 0 or gy ~= 0) then
                    local dx, dy = (gx - px) * mapPx, (gy - py) * mapPx
                    local dist = math.sqrt(dx * dx + dy * dy)
                    if dist > radius - 6 then -- na ivici, ako je daleko
                        local k = (radius - 6) / dist
                        dx, dy = dx * k, dy * k
                    end
                    gi = gi + 1
                    if gi > MAX_GROUP then break end
                    local dot = IM.group[gi]
                    if not dot then
                        dot = Texture(IM.scroll, DL_CONTROLS, 3, TEX .. "dot.dds")
                        IM.group[gi] = dot
                    end
                    local rx, ry = Rotate(dx, dy, tp)
                    dot:SetHidden(false)
                    dot:ClearAnchors()
                    dot:SetAnchor(CENTER, IM.scroll, TOPLEFT, c + rx, c + ry)
                    dot:SetDimensions(size * 0.05, size * 0.05)
                    if IsUnitGroupLeader(tag) then
                        dot:SetColor(1, 0.84, 0.3, 1)
                    else
                        dot:SetColor(0.45, 0.75, 1, 1)
                    end
                end
            end
        end
    end
    for i = gi + 1, #IM.group do
        IM.group[i]:SetHidden(true)
    end

    -- strelica igraca
    IM.arrow:SetTextureRotation(sv.rotate and (heading - camHeading) or heading)

    -- slova kompasa se okrecu zajedno sa mapom
    local lr = size * LETTER_R
    for _, L in ipairs(IM.letters) do
        local lx, ly = Rotate(L.dx * lr, L.dy * lr, tp)
        L.bg:ClearAnchors()
        L.bg:SetAnchor(CENTER, IM.tlw, TOPLEFT, c + lx, c + ly)
    end
end

------------------------------------------------------------
-- Velicina i raspored
------------------------------------------------------------
function IM.Layout()
    local sv = IM.sv
    local size = sv.size
    IM.tlw:SetDimensions(size, size)
    IM.tlw:ClearAnchors()
    IM.tlw:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x, sv.y)

    IM.arrow:SetDimensions(size * 0.09, size * 0.09)

    local ls = size * 0.075
    for _, L in ipairs(IM.letters) do
        L.bg:SetDimensions(ls, ls)
        L.label:SetFont(string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thin", math.max(10, math.floor(ls * 0.62))))
    end

    IM.zoneLabel:SetFont(string.format("$(ANTIQUE_FONT)|%d|soft-shadow-thick", math.max(12, math.floor(size * 0.058))))
    IM.zoneBox:SetHidden(not sv.showZone)
    IM.Draw()
end

function IM.SetLocked(locked)
    IM.sv.locked = locked
    IM.tlw:SetMovable(not locked)
end

local function OnMoveStop(self)
    local _, point, _, relPoint, x, y = self:GetAnchor(0)
    local sv = IM.sv
    sv.point, sv.relPoint, sv.x, sv.y = point, relPoint, x, y
end

local function OnMouseWheel(_, delta)
    IM.SetZoom(IM.GetZoom() * (delta > 0 and 1.15 or 1 / 1.15))
    IM.Draw()
end

------------------------------------------------------------
-- Pravljenje prozora
------------------------------------------------------------
local function CreateUI()
    local tlw = WM:CreateTopLevelWindow("ImperialMinimapWindow")
    IM.tlw = tlw
    tlw:SetClampedToScreen(true)
    tlw:SetHidden(true)
    tlw:SetMouseEnabled(true)
    tlw:SetHandler("OnMoveStop", OnMoveStop)
    tlw:SetHandler("OnMouseWheel", OnMouseWheel)

    -- tamna podloga ispod mape (vidi se van ivica mape)
    local under = Texture(tlw, DL_BACKGROUND, 0)
    under:SetColor(0.85, 0.78, 0.6, 1)
    under:SetAnchorFill(tlw)

    -- kontejner koji odseca sve sto izlazi van kvadrata
    IM.scroll = WM:CreateControl("ImperialMinimapScroll", tlw, CT_SCROLL)
    IM.scroll:SetAnchorFill(tlw)

    -- zlatni okvir preko mape
    IM.frame = Texture(tlw, DL_OVERLAY, 1, TEX .. "frame.dds")
    IM.frame:SetAnchorFill(tlw)

    -- strelica igraca u sredini
    IM.arrow = Texture(tlw, DL_OVERLAY, 2, TEX .. "arrow.dds")
    IM.arrow:SetAnchor(CENTER, tlw, CENTER, 0, 0)

    -- slova kompasa
    for _, def in ipairs({ { "N", 0, -1 }, { "E", 1, 0 }, { "S", 0, 1 }, { "W", -1, 0 } }) do
        local bg = Texture(tlw, DL_OVERLAY, 3, TEX .. (def[1] == "N" and "compass_n.dds" or "compass.dds"))
        local label = WM:CreateControl(nil, bg, CT_LABEL)
        label:SetDrawLayer(DL_OVERLAY)
        label:SetDrawLevel(4)
        label:SetAnchor(CENTER, bg, CENTER, 0, 1)
        label:SetColor(0.96, 0.89, 0.65, 1)
        label:SetText(def[1])
        table.insert(IM.letters, { bg = bg, label = label, dx = def[2], dy = def[3] })
    end

    -- ime mape ispod okvira
    IM.zoneBox = WM:CreateControl(nil, tlw, CT_CONTROL)
    IM.zoneBox:SetAnchor(TOP, tlw, BOTTOM, 0, 2)
    IM.zoneBox:SetDimensions(10, 10)
    local zbBorder = Texture(IM.zoneBox, DL_OVERLAY, 1)
    zbBorder:SetColor(GOLD[1], GOLD[2], GOLD[3], 1)
    local zbBg = Texture(IM.zoneBox, DL_OVERLAY, 2)
    zbBg:SetColor(0.16, 0.08, 0.07, 0.95)
    IM.zoneLabel = WM:CreateControl(nil, IM.zoneBox, CT_LABEL)
    IM.zoneLabel:SetDrawLayer(DL_OVERLAY)
    IM.zoneLabel:SetDrawLevel(3)
    IM.zoneLabel:SetColor(GOLD_LIGHT[1], GOLD_LIGHT[2], GOLD_LIGHT[3], 1)
    IM.zoneLabel:SetAnchor(CENTER, IM.zoneBox, CENTER, 0, 0)
    zbBorder:SetAnchor(TOPLEFT, IM.zoneLabel, TOPLEFT, -12, -3)
    zbBorder:SetAnchor(BOTTOMRIGHT, IM.zoneLabel, BOTTOMRIGHT, 12, 3)
    zbBg:SetAnchor(TOPLEFT, IM.zoneLabel, TOPLEFT, -10, -1)
    zbBg:SetAnchor(BOTTOMRIGHT, IM.zoneLabel, BOTTOMRIGHT, 10, 1)

    -- prikazuj samo na HUD-u, ne u menijima i ne dok je otvorena mapa sveta
    local fragment = ZO_HUDFadeSceneFragment:New(tlw)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

------------------------------------------------------------
-- Zlatni okvir oko velike mape (M)
------------------------------------------------------------
local WF_THICK = 22   -- debljina okvira u pikselima

local function WFTexture(parent, path, level, wrap)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetTexture(path)
    t:SetDrawLayer(DL_OVERLAY)
    t:SetDrawTier(DT_HIGH)
    t:SetDrawLevel(level)
    t:SetMouseEnabled(false)
    if wrap and t.SetAddressMode and TEX_MODE_WRAP then t:SetAddressMode(TEX_MODE_WRAP) end
    return t
end

-- ponavlja sare po duzini umesto da ih razvlaci
local function UpdateEdgeTiling()
    local wf = IM.worldFrame
    if not wf then return end
    local w, h = wf.target:GetDimensions()
    local th = WF_THICK
    local lenH = (w + th * 2) / (512 * th / 32)
    local lenV = h / (512 * th / 32)
    wf.top:SetTextureCoords(0, lenH, 0, 1)
    wf.bottom:SetTextureCoords(0, lenH, 0, 1)
    wf.left:SetTextureCoords(0, 1, 0, lenV)
    wf.right:SetTextureCoords(0, 1, 0, lenV)
end

function IM.CreateWorldFrame()
    local target = _G["ZO_WorldMapScroll"] or _G["ZO_WorldMapContainer"]
    if not target or not ZO_WorldMap then return end
    local th = WF_THICK
    local parent = ZO_WorldMap
    local wf = { target = target }

    wf.top = WFTexture(parent, TEX .. "wm_edge_h.dds", 1, true)
    wf.top:SetAnchor(BOTTOMLEFT, target, TOPLEFT, -th, 0)
    wf.top:SetAnchor(BOTTOMRIGHT, target, TOPRIGHT, th, 0)
    wf.top:SetHeight(th)

    wf.bottom = WFTexture(parent, TEX .. "wm_edge_h.dds", 1, true)
    wf.bottom:SetAnchor(TOPLEFT, target, BOTTOMLEFT, -th, 0)
    wf.bottom:SetAnchor(TOPRIGHT, target, BOTTOMRIGHT, th, 0)
    wf.bottom:SetHeight(th)

    wf.left = WFTexture(parent, TEX .. "wm_edge_v.dds", 1, true)
    wf.left:SetAnchor(TOPRIGHT, target, TOPLEFT, 0, 0)
    wf.left:SetAnchor(BOTTOMRIGHT, target, BOTTOMLEFT, 0, 0)
    wf.left:SetWidth(th)

    wf.right = WFTexture(parent, TEX .. "wm_edge_v.dds", 1, true)
    wf.right:SetAnchor(TOPLEFT, target, TOPRIGHT, 0, 0)
    wf.right:SetAnchor(BOTTOMLEFT, target, BOTTOMRIGHT, 0, 0)
    wf.right:SetWidth(th)

    -- ugaone ploce tacno popunjavaju ugao okvira (ne izlaze van njega)
    wf.corners = {}
    for _, pt in ipairs({ { TOPLEFT, -1, -1 }, { TOPRIGHT, 1, -1 }, { BOTTOMLEFT, -1, 1 }, { BOTTOMRIGHT, 1, 1 } }) do
        local c = WFTexture(parent, TEX .. "wm_corner.dds", 2, false)
        c:SetDimensions(th, th)
        c:SetAnchor(CENTER, target, pt[1], pt[2] * th / 2, pt[3] * th / 2)
        table.insert(wf.corners, c)
    end

    IM.worldFrame = wf
    target:SetHandler("OnRectChanged", UpdateEdgeTiling, IM.name)
    UpdateEdgeTiling()
    IM.UpdateWorldFrame()
end

function IM.UpdateWorldFrame()
    local wf = IM.worldFrame
    if not wf then return end
    local hidden = not IM.sv.worldFrame
    wf.top:SetHidden(hidden)
    wf.bottom:SetHidden(hidden)
    wf.left:SetHidden(hidden)
    wf.right:SetHidden(hidden)
    for _, c in ipairs(wf.corners) do c:SetHidden(hidden) end
    UpdateEdgeTiling()
end

------------------------------------------------------------
-- Komande: /imap
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /imap unlock | lock   - move the minimap (press . for the cursor)")
    d("  /imap size 260        - minimap size")
    d("  /imap zoom 1.5        - zoom for the current place (or mouse wheel over the map)")
    d("  /imap zoom            - show saved zooms (overland, city, delve, dungeon...)")
    d("  /imap worldframe on | off - gold frame around the world map (M)")
    d("  /imap rotate on | off - map rotates / north is always up")
    d("  /imap pois on | off   - pins from the world map (quests, wayshrines, bosses...)")
    d("  /imap pinsize 1.2     - pin size on the minimap")
    d("  /imap dig on | off    - antiquity dig sites (gold ring with a blue dot)")
    d("  /imap digsize 0.7     - dig site marker size (1 = normal)")
    d("  /imap pins            - list of pins on the map (for checking)")
    d("  /imap follow camera | player - map turns with the mouse (camera) or your character")
    d("  /imap group on | off  - group members")
    d("  /imap zone on | off   - map name under the frame")
    d("  /imap fix             - fixes the map if it rotates the wrong way")
    d("  /imap reset           - reset position and size")
end

local function OnOff(val) return val == "on" end

local function HandleSlash(args)
    local cmd, val = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IM.sv

    if cmd == "unlock" or cmd == "lock" then
        IM.SetLocked(cmd == "lock")
        Print(cmd == "lock" and "Locked." or "Unlocked. Press . (period) for the cursor and drag the map.")
    elseif cmd == "size" and num then
        sv.size = zo_clamp(math.floor(num), 120, 700)
        IM.Layout()
    elseif cmd == "zoom" and num then
        IM.SetZoom(num)
        IM.Draw()
        Print("Zoom for " .. CATEGORY_NAME[IM.category or "world"] .. ": " .. string.format("%.2f", IM.GetZoom()))
    elseif cmd == "zoom" then
        local parts = {}
        for _, k in ipairs({ "world", "city", "delve", "pd", "dungeon" }) do
            table.insert(parts, CATEGORY_NAME[k] .. " " .. string.format("%.2f", sv.zooms[k] or 1))
        end
        Print("Saved zooms: " .. table.concat(parts, ", "))
        d("  you are in: " .. CATEGORY_NAME[IM.category or "world"])
    elseif cmd == "worldframe" and (val == "on" or val == "off") then
        sv.worldFrame = OnOff(val)
        IM.UpdateWorldFrame()
        Print("World map frame: " .. val)
    elseif cmd == "rotate" and (val == "on" or val == "off") then
        sv.rotate = OnOff(val)
        IM.Draw()
    elseif cmd == "pois" and (val == "on" or val == "off") then
        sv.pois = OnOff(val)
        IM.RebuildPOIs()
        IM.Draw()
    elseif cmd == "group" and (val == "on" or val == "off") then
        sv.group = OnOff(val)
        IM.Draw()
    elseif cmd == "zone" and (val == "on" or val == "off") then
        sv.showZone = OnOff(val)
        IM.Layout()
    elseif cmd == "follow" and (val == "camera" or val == "player") then
        sv.follow = val
        Print(val == "camera" and "The map follows the mouse (camera)." or "The map follows your character's facing.")
    elseif cmd == "pins" then
        local pm = ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
        if not pm or not pm.GetActiveObjects then Print("No pins on the world map.") return end
        IsDigSitePinType(-1)   -- napravi spisak poznatih tipova
        local names = {}
        for value, name in pairs(DIG_TYPES) do names[value] = string.sub(name, 14) end
        for _, n in ipairs({ "PLAYER", "GROUP", "PLAYER_WAYPOINT", "RALLY_POINT", "POI_SEEN", "POI_COMPLETE",
                             "FAST_TRAVEL_WAYSHRINE", "ASSISTED_QUEST_CONDITION", "TRACKED_QUEST_CONDITION" }) do
            local v = rawget(_G, "MAP_PIN_TYPE_" .. n)
            if type(v) == "number" then names[v] = names[v] or n end
        end
        local groups, order = {}, {}
        for _, pin in pairs(pm:GetActiveObjects()) do
            local pt = pin.GetPinType and pin:GetPinType()
            local area = pin.IsAreaPin and pin:IsAreaPin()
            local key = tostring(names[pt] or pt) .. (area and " [OBLAST]" or "")
            if not groups[key] then
                local c0 = pin:GetControl()
                local bg0 = pin.backgroundControl or (c0 and c0:GetNamedChild("Background"))
                groups[key] = { n = 0, tex = bg0 and bg0:GetTextureFileName() or "?", r = pin.radius }
                table.insert(order, key)
            end
            groups[key].n = groups[key].n + 1
        end
        Print("Pins on the map: " .. tostring(zo_strformat("<<C:1>>", GetMapName())) .. " (dig areas on the minimap: " .. #IM.areaData .. ")")
        table.sort(order)
        for _, key in ipairs(order) do
            local g = groups[key]
            local extra = ""
            if string.find(key, "OBLAST", 1, true) then
                extra = " | texture: " .. tostring(g.tex) .. " | radius: " .. tostring(g.r)
            end
            d("  " .. key .. " x" .. g.n .. extra)
        end
    elseif cmd == "areas" and (val == "all" or val == "dig") then
        sv.areas = val
        IM.CollectPins()
        IM.Draw()
        Print("This option is no longer needed: dig sites are shown as a gold ring with a blue dot.")
    elseif cmd == "dig" and (val == "on" or val == "off") then
        sv.digsites = OnOff(val)
        IM.SafeCollectPins()
        IM.Draw()
        Print("Dig sites on the minimap: " .. val)
    elseif cmd == "digsize" and num then
        sv.digScale = zo_clamp(num, 0.3, 3)
        IM.Draw()
        Print("Dig site marker size: " .. string.format("%.1f", sv.digScale))
    elseif cmd == "pinsize" and num then
        sv.pinScale = zo_clamp(num, 0.4, 3)
        IM.Draw()
    elseif cmd == "fix" then
        sv.rotSign = -sv.rotSign
        Print("Rotation direction changed. If it was better before, type /imap fix again.")
        IM.Draw()
    elseif cmd == "reset" then
        sv.point, sv.relPoint, sv.x, sv.y = defaults.point, defaults.relPoint, defaults.x, defaults.y
        sv.size = defaults.size
        sv.zooms = { world = 1.0, city = 1.0, delve = 1.0, pd = 1.0, dungeon = 1.0 }
        IM.SetLocked(true)
        IM.Layout()
        Print("Reset to defaults.")
    else
        PrintHelp()
    end
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
local function Initialize()
    IM.sv = ZO_SavedVars:NewAccountWide("ImperialMinimap_SV", 1, nil, defaults)
    if type(IM.sv.zooms) ~= "table" then
        IM.sv.zooms = { world = 1.0, city = 1.0, delve = 1.0, pd = 1.0, dungeon = 1.0 }
    end
    IndexInstances()
    CreateUI()
    IM.CreateWorldFrame()
    IM.Layout()
    IM.SetLocked(IM.sv.locked)

    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function()
        if not IM.selfChange then IM.dirty = true end
    end)
    -- pinovi se kopiraju dva puta u sekundi (questovi se menjaju, WB kruzici menjaju boju...)
    EM:RegisterForUpdate(IM.name .. "_Pins", 500, function()
        if IM.tlw and not IM.tlw:IsHidden() and not ZO_WorldMap_IsWorldMapShowing() then
            IM.SafeCollectPins()
        end
    end)
    EM:RegisterForEvent(IM.name, EVENT_PLAYER_ACTIVATED, function()
        IM.dirty = true
        IM.CheckMap()
    end)
    EM:RegisterForEvent(IM.name .. "_Zone", EVENT_ZONE_CHANGED, function() IM.dirty = true end)
    EM:RegisterForUpdate(IM.name .. "_Map", 1000, IM.CheckMap)
    EM:RegisterForUpdate(IM.name .. "_Draw", 33, IM.Draw)

    SLASH_COMMANDS["/imap"] = HandleSlash
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialMinimap") then return end
    EM:UnregisterForEvent(IM.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EM:RegisterForEvent(IM.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
