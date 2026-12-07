-- =====================================================================
-- Marcos de grupo (propuesta A, opción 2): icono del rol de color, nombre
-- y una barra de vida fina, sin efectos. El grupo se reparte en bloques de
-- "Miembros por grupo" jugadores (2, 4, 6... hasta 12). Sustituye a los
-- marcos de grupo y banda del juego mientras está activado.
-- Solo se lee lo que el juego da de los demás: vida, rol, líder, si está
-- muerto, desconectado o lejos. Los compañeros invocados salen debajo de su
-- dueño (sin icono de rol) y no cuentan en el tamaño de los grupos. Sin
-- grupo, si tienes un compañero invocado, salen tú y él (como en el juego).
-- =====================================================================
local NWUI = NWInterfazPCConsole
local GR = {}
NWUI.Group = GR

local WM = WINDOW_MANAGER
local C, F = NWUI.C, NWUI.F

local MAX = 12
local ICON = 26           -- icono del rol
local ICON_GAP = 8
local BAR_W = 170         -- barra de vida
local BAR_H = 7
local NAME_H = 20
local ROW_H = NAME_H + 3 + BAR_H
local ROW_GAP = 10
local HDR_H = 40          -- cabecera: icono, título y línea
local HDR_ICON_Y = 6      -- icono y título (antes 2)
local HDR_LINE_Y = 30     -- línea bajo el título (antes 31)
local COL_GAP = 48
local ROW_COLS = 3        -- bloques por fila antes de pasar a la siguiente
local LINE_W = 110
-- compañeros: debajo de su dueño, alineados con la barra, sin icono de rol
local COMP_NAME_H = 16
local COMP_BAR_H = 5
local COMP_H = COMP_NAME_H + 2 + COMP_BAR_H
local COMP_GAP = 6

local ROLE_TEX = {
    [LFG_ROLE_TANK] = "EsoUI/Art/LFG/LFG_icon_tank.dds",
    [LFG_ROLE_HEAL] = "EsoUI/Art/LFG/LFG_icon_healer.dds",
    [LFG_ROLE_DPS]  = "EsoUI/Art/LFG/LFG_icon_dps.dds",
}
local ROLE_COL = {
    [LFG_ROLE_TANK] = { 0.306, 0.608, 0.918, 1 },  -- azul
    [LFG_ROLE_HEAL] = { 0.361, 0.769, 0.431, 1 },  -- verde
    [LFG_ROLE_DPS]  = { 0.886, 0.282, 0.239, 1 },  -- rojo
}
local DEAD_ICON = { 0.949, 0.933, 0.902, 1 }       -- blanco al morir
local DEAD_FILL = { 0.353, 0.353, 0.376, 1 }
local LEADER_TEX = "EsoUI/Art/UnitFrames/groupIcon_leader.dds"
-- icono del bloque: 1, 2, 3 o 4 círculos según el número de grupo
local function GroupTex(n) return "NWInterfazPCConsole/textures/nw_grupo_" .. zo_clamp(n or 1, 1, 4) .. ".dds" end
local HEALTH = COMBAT_MECHANIC_FLAGS_HEALTH

local rows, blocks, comps = {}, {}, {}
local byTag = {}

-- ---------------------------------------------------------------------
-- Controles
-- ---------------------------------------------------------------------
local function CreateRow(parent, i)
    local r = WM:CreateControl("NWUIC_GroupRow" .. i, parent, CT_CONTROL)
    r:SetDimensions(ICON + ICON_GAP + BAR_W, ROW_H)
    r.icon = NWUI.Tex(r, nil, 2)
    r.icon:SetDimensions(ICON, ICON)
    r.icon:SetAnchor(LEFT, r, LEFT, 0, 0)
    r.crown = NWUI.Tex(r, C.gold, 2)
    r.crown:SetTexture(LEADER_TEX)
    r.crown:SetDimensions(16, 16)
    r.crown:SetAnchor(BOTTOMLEFT, r, TOPLEFT, ICON + ICON_GAP, NAME_H - 1)
    r.name = NWUI.Label(r, NWUI.FB .. "|16|soft-shadow-thick", C.text, "")
    r.right = NWUI.Label(r, NWUI.FB .. "|12|soft-shadow-thin", C.text, "")
    r.right:SetAnchor(BOTTOMRIGHT, r, TOPRIGHT, 0, NAME_H)
    r.name:SetMaxLineCount(1)
    r.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    -- barra: marco dorado de 1 px, fondo oscuro y la vida
    local bar = WM:CreateControl("NWUIC_GroupRow" .. i .. "Bar", r, CT_CONTROL)
    bar:SetDimensions(BAR_W, BAR_H)
    bar:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, 0, 0)
    r.bar = bar
    r.edge = NWUI.Tex(bar, C.headerLine, 1)
    r.edge:SetAnchorFill(bar)
    r.track = NWUI.Tex(bar, { 0.04, 0.04, 0.05, 1 }, 2)
    r.track:SetAnchor(TOPLEFT, bar, TOPLEFT, 1, 1)
    r.track:SetAnchor(BOTTOMRIGHT, bar, BOTTOMRIGHT, -1, -1)
    r.fill = NWUI.Tex(bar, NWUI.BarFill("health"), 3)
    r.fill:SetAnchor(TOPLEFT, bar, TOPLEFT, 1, 1)
    r.fill:SetHeight(BAR_H - 2)
    r:SetHidden(true)
    return r
end

local function CreateBlock(parent, i)
    local b = WM:CreateControl("NWUIC_GroupBlock" .. i, parent, CT_CONTROL)
    b.icon = NWUI.Tex(b, nil, 2)
    b.icon:SetTexture(GroupTex(i))
    b.icon:SetDimensions(22, 22)
    -- icono y título un poco más abajo, con la línea más cerca del título
    b.icon:SetAnchor(TOPLEFT, b, TOPLEFT, 0, HDR_ICON_Y)
    -- título más pequeño y del mismo color que los nombres
    b.title = NWUI.Label(b, "$(STONE_TABLET_FONT)|15|soft-shadow-thick", C.text, "")
    b.title:SetAnchor(LEFT, b.icon, RIGHT, 8, 1)
    b.count = NWUI.Label(b, NWUI.FB .. "|13|soft-shadow-thin", C.textDim, "")
    b.count:SetAnchor(LEFT, b.title, RIGHT, 8, 0)
    b.line = NWUI.Tex(b, C.headerLine, 1)
    b.line:SetDimensions(LINE_W, 1)
    -- la línea empieza donde empiezan las barras de vida
    b.line:SetAnchor(TOPLEFT, b, TOPLEFT, ICON + ICON_GAP, HDR_LINE_Y)
    b:SetHidden(true)
    return b
end

local function CreateCompRow(parent, i)
    local r = WM:CreateControl("NWUIC_GroupComp" .. i, parent, CT_CONTROL)
    r:SetDimensions(ICON + ICON_GAP + BAR_W, COMP_H)
    -- en negrita (mismo tamaño) para distinguir al compañero
    r.name = NWUI.Label(r, NWUI.FB .. "|13|soft-shadow-thin", C.textDim, "")
    r.name:SetAnchor(BOTTOMLEFT, r, TOPLEFT, ICON + ICON_GAP, COMP_NAME_H + 1)
    r.name:SetMaxLineCount(1)
    r.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    r.right = NWUI.Label(r, NWUI.FB .. "|11|soft-shadow-thin", C.textDim, "")
    r.right:SetAnchor(BOTTOMRIGHT, r, TOPRIGHT, 0, COMP_NAME_H)
    local bar = WM:CreateControl("NWUIC_GroupComp" .. i .. "Bar", r, CT_CONTROL)
    bar:SetDimensions(BAR_W, COMP_BAR_H)
    bar:SetAnchor(BOTTOMRIGHT, r, BOTTOMRIGHT, 0, 0)
    r.bar = bar
    r.edge = NWUI.Tex(bar, C.headerLine, 1)
    r.edge:SetAnchorFill(bar)
    r.track = NWUI.Tex(bar, { 0.04, 0.04, 0.05, 1 }, 2)
    r.track:SetAnchor(TOPLEFT, bar, TOPLEFT, 1, 1)
    r.track:SetAnchor(BOTTOMRIGHT, bar, BOTTOMRIGHT, -1, -1)
    r.fill = NWUI.Tex(bar, NWUI.BarFill("health"), 3)
    r.fill:SetAnchor(TOPLEFT, bar, TOPLEFT, 1, 1)
    r.fill:SetHeight(COMP_BAR_H - 2)
    r.isComp = true
    r:SetHidden(true)
    return r
end

-- ---------------------------------------------------------------------
-- Píxeles reales: el juego escala la interfaz (resolución y "Escala de la
-- IU"), así que 1 unidad no siempre es 1 píxel. Las líneas de 1 px y los
-- bordes de las barras que caen entre dos píxeles se ven a medias y parecen
-- temblar al mover la cámara sobre fondos con contraste. Todo lo que forma
-- las barras y la línea se coloca en píxeles enteros.
-- ---------------------------------------------------------------------
local P = function(v) return NWUI.PixelSnap(v) end
local px = {}

local function Metrics()
    px.line = P(NWUI.LinePx(1))
    px.rowW = P(ICON + ICON_GAP + BAR_W)
    px.barW = P(BAR_W)
    px.barH = P(BAR_H)
    px.compBarH = P(COMP_BAR_H)
    px.rowH = P(ROW_H)
    px.compH = P(COMP_H)
end

local function FitBar(r, w, h)
    local t = px.line
    r.bar:SetDimensions(w, h)
    r.track:ClearAnchors()
    r.track:SetAnchor(TOPLEFT, r.bar, TOPLEFT, t, t)
    r.track:SetAnchor(BOTTOMRIGHT, r.bar, BOTTOMRIGHT, -t, -t)
    r.fill:ClearAnchors()
    r.fill:SetAnchor(TOPLEFT, r.bar, TOPLEFT, t, t)
    r.fill:SetHeight(math.max(px.line, h - 2 * t))
end

-- Vuelve a medir todo (al iniciar y si cambia la escala de la interfaz)
local function ApplyMetrics()
    Metrics()
    for _, r in ipairs(rows) do
        r:SetDimensions(px.rowW, px.rowH)
        FitBar(r, px.barW, px.barH)
    end
    for _, r in ipairs(comps) do
        r:SetDimensions(px.rowW, px.compH)
        FitBar(r, px.barW, px.compBarH)
    end
    for _, b in ipairs(blocks) do
        b.line:SetDimensions(P(LINE_W), px.line)
        b.line:ClearAnchors()
        b.line:SetAnchor(TOPLEFT, b, TOPLEFT, P(ICON + ICON_GAP), P(HDR_LINE_Y))
    end
    GR.scale = NWUI.UIScale()
end

-- La esquina del bloque en un píxel entero (la posición guardada puede no serlo)
local function SnapRoot()
    local root = GR.root
    local left, top = root:GetLeft(), root:GetTop()
    if not (left and top) then return end
    root:ClearAnchors()
    root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, P(left), P(top))
end

-- ---------------------------------------------------------------------
-- Datos de cada miembro
-- ---------------------------------------------------------------------
local function MemberInfo(tag)
    local cur, _, effMax = GetUnitPower(tag, HEALTH)
    local role = GetGroupMemberSelectedRole(tag)
    if not ROLE_TEX[role] then role = LFG_ROLE_DPS end
    return {
        tag = tag,
        name = ZO_GetPrimaryPlayerNameFromUnitTag(tag),
        role = role,
        hp = cur or 0,
        max = (effMax and effMax > 0) and effMax or 1,
        leader = IsUnitGroupLeader(tag),
        dead = IsUnitDead(tag),
        online = IsUnitOnline(tag),
        near = IsUnitInGroupSupportRange(tag),
    }
end

-- Compañero invocado por un miembro (nil si no hay o aún se está invocando).
-- En grupo con más jugadores se ve de quién es: "Compañera de Kireto".
local function CompanionInfo(tag, ownerTag)
    if not tag or tag == "" or not DoesUnitExist(tag) then return nil end
    local cur, _, effMax = GetUnitPower(tag, HEALTH)
    local name = zo_strformat(SI_UNIT_NAME, GetUnitName(tag))
    if ownerTag and GetGroupSize() > 1 then
        local owner = zo_strformat(SI_UNIT_NAME, GetUnitName(ownerTag))
        name = NWUI.T(GetUnitGender(tag) == GENDER_FEMALE and "grp_compf" or "grp_compm", owner)
    end
    return {
        tag = tag,
        name = name,
        hp = cur or 0,
        max = (effMax and effMax > 0) and effMax or 1,
        dead = IsUnitDead(tag),
    }
end

-- Tú, cuando no estás en grupo pero tienes un compañero invocado
local function SoloInfo()
    local cur, _, effMax = GetUnitPower("player", HEALTH)
    local role = GetSelectedLFGRole()
    return {
        tag = "player", name = ZO_GetPrimaryPlayerNameFromUnitTag("player"),
        role = ROLE_TEX[role] and role or LFG_ROLE_DPS,
        hp = cur or 0, max = (effMax and effMax > 0) and effMax or 1,
        leader = false, dead = IsUnitDead("player"), online = true, near = true,
    }
end

-- Vista previa en el modo edición cuando no estás en grupo
local function PreviewInfo(i)
    local roles = { LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS, LFG_ROLE_DPS, LFG_ROLE_DPS, LFG_ROLE_DPS }
    return {
        name = NWUI.T("grp_sample", i), role = roles[(i - 1) % #roles + 1],
        hp = 100 - ((i * 13) % 60), max = 100, leader = i == 1,
        dead = false, online = true, near = true,
    }
end

local function PaintRow(r, m)
    local dead = m.dead and m.online
    r.icon:SetTexture(ROLE_TEX[m.role])
    NWUI.SetColor(r.icon, dead and DEAD_ICON or ROLE_COL[m.role])
    r.crown:SetHidden(not m.leader)
    r.name:ClearAnchors()
    if m.leader then
        r.name:SetAnchor(BOTTOMLEFT, r.crown, BOTTOMRIGHT, 4, 2)
    else
        r.name:SetAnchor(BOTTOMLEFT, r, TOPLEFT, ICON + ICON_GAP, NAME_H + 1)
    end
    r.name:SetText(m.name or "")
    local pct = zo_clamp(m.hp / m.max, 0, 1)
    if not m.online then
        r.right:SetText(NWUI.T("grp_off"))
        NWUI.SetColor(r.right, C.textDim)
        pct = 0
    elseif dead then
        r.right:SetText("")
        pct = 0
    elseif not m.near then
        r.right:SetText(NWUI.T("grp_far"))
        NWUI.SetColor(r.right, C.textDim)
    else
        -- sin porcentaje: solo la barra
        r.right:SetText("")
    end
    -- el nombre no pisa el texto de la derecha
    local avail = BAR_W - (m.leader and 20 or 0) - r.right:GetTextWidth() - 8
    r.name:SetWidth(math.max(40, avail))
    NWUI.SetColor(r.fill, (dead or not m.online) and DEAD_FILL or NWUI.BarFill("health"))
    local w = P((px.barW - 2 * px.line) * pct)
    r.fill:SetWidth(math.max(0, w))
    r.fill:SetHidden(w <= 0)
    r:SetAlpha((not m.online) and 0.4 or ((not m.near and not dead) and 0.55 or 1))
end

local function PaintComp(r, m)
    r.name:SetText(m.name or "")
    local pct = m.dead and 0 or zo_clamp(m.hp / m.max, 0, 1)
    r.right:SetText("")
    r.name:SetWidth(math.max(40, BAR_W - r.right:GetTextWidth() - 8))
    NWUI.SetColor(r.fill, m.dead and DEAD_FILL or NWUI.BarFill("health"), 0.85)
    local w = P((px.barW - 2 * px.line) * pct)
    r.fill:SetWidth(math.max(0, w))
    r.fill:SetHidden(w <= 0)
end

-- ---------------------------------------------------------------------
-- Disposición
-- ---------------------------------------------------------------------
local function PerGroup()
    local n = NWUI.sv.group.perGroup or 6
    n = zo_clamp(n - n % 2, 2, MAX)
    return n
end

function GR.Layout()
    if not GR.root then return end
    if GR.scale ~= NWUI.UIScale() then ApplyMetrics() end
    local list = {}
    local n = GetGroupSize()
    if n > 0 then
        for i = 1, math.min(n, MAX) do
            local tag = GetGroupUnitTagByIndex(i)
            if tag then
                local m = MemberInfo(tag)
                if m.online then m.comp = CompanionInfo(GetCompanionUnitTagByGroupUnitTag(tag), tag) end
                list[#list + 1] = m
            end
        end
    elseif DoesUnitExist("companion") then
        -- sin grupo pero con compañero invocado: tú y tu compañero debajo
        -- (el juego también muestra su marco en este caso)
        list[1] = SoloInfo()
        list[1].comp = CompanionInfo("companion")
    elseif NWUI.unlocked then
        for i = 1, PerGroup() do list[#list + 1] = PreviewInfo(i) end
    end

    byTag = {}
    for _, r in ipairs(rows) do r:SetHidden(true) end
    for _, r in ipairs(comps) do r:SetHidden(true) end
    for _, b in ipairs(blocks) do b:SetHidden(true) end
    if #list == 0 then
        GR.root:SetHidden(true)
        return
    end
    GR.root:SetHidden(false)

    local per = PerGroup()
    local nBlocks = math.ceil(#list / per)
    local colW = ICON + ICON_GAP + BAR_W
    -- alto de cada bloque (los compañeros lo alargan)
    local heights = {}
    for bi = 1, nBlocks do
        local h = P(HDR_H)
        for k = (bi - 1) * per + 1, math.min(#list, bi * per) do
            if k > (bi - 1) * per + 1 then h = h + P(ROW_GAP) end
            h = h + px.rowH
            if list[k].comp then h = h + P(COMP_GAP) + px.compH end
        end
        heights[bi] = h
    end
    local cols = math.min(nBlocks, ROW_COLS)
    local lineY, lineH, totalH = 0, 0, 0
    local nComp = 0
    for bi = 1, nBlocks do
        local b = blocks[bi]
        local col = (bi - 1) % ROW_COLS
        if col == 0 and bi > 1 then lineY = lineY + lineH + P(24); lineH = 0 end
        lineH = math.max(lineH, heights[bi])
        totalH = lineY + lineH
        b:ClearAnchors()
        b:SetAnchor(TOPLEFT, GR.root, TOPLEFT, P(col * (colW + COL_GAP)), lineY)
        b:SetDimensions(colW, heights[bi])
        local first = (bi - 1) * per + 1
        local last = math.min(#list, bi * per)
        b.title:SetText(nBlocks > 1 and NWUI.T("grp_n", bi) or NWUI.T("grp_title"))
        b.icon:SetTexture(GroupTex(bi))
        b.count:SetText(tostring(last - first + 1))
        b:SetHidden(false)
        local y = P(HDR_H)
        for k = first, last do
            local m = list[k]
            local r = rows[k]
            r:ClearAnchors()
            r:SetAnchor(TOPLEFT, b, TOPLEFT, 0, y)
            PaintRow(r, m)
            r:SetHidden(false)
            if m.tag then byTag[m.tag] = r end
            y = y + px.rowH
            if m.comp then
                nComp = nComp + 1
                local cr = comps[nComp]
                cr:ClearAnchors()
                cr:SetAnchor(TOPLEFT, b, TOPLEFT, 0, y + P(COMP_GAP))
                PaintComp(cr, m.comp)
                cr:SetHidden(false)
                byTag[m.comp.tag] = cr
                y = y + P(COMP_GAP) + px.compH
            end
            y = y + P(ROW_GAP)
        end
    end
    GR.root:SetDimensions(P(cols * colW + (cols - 1) * COL_GAP), totalH)
    if not NWUI.unlocked then SnapRoot() end
end

-- Solo la vida de un miembro (lo más frecuente)
local function OnPower(_, tag, _, powerType)
    if powerType ~= HEALTH then return end
    local r = byTag[tag]
    if not r or r:IsHidden() then return end
    if r.isComp then
        -- el compañero pudo retirarse justo ahora: se recoloca todo
        if not DoesUnitExist(tag) then GR.Layout() return end
        local cur, _, effMax = GetUnitPower(tag, HEALTH)
        PaintComp(r, { name = r.name:GetText(), hp = cur or 0, max = (effMax and effMax > 0) and effMax or 1, dead = IsUnitDead(tag) })
    elseif tag == "player" then
        PaintRow(r, SoloInfo())
    else
        PaintRow(r, MemberInfo(tag))
    end
end


local function Relayout()
    NWUI.Throttle("NWUIC_GroupLayout", 120, GR.Layout)
end

-- Un compañero del grupo aparece o se retira
local function OnUnit(_, tag)
    if tag == "companion" or IsGroupCompanionUnitTag(tag) or byTag[tag] then Relayout() end
end

-- Los marcos de grupo y banda del juego se ocultan mientras los nuestros
-- estén activados (el contenedor del juego, no sus datos)
local function HideGameFrames()
    ZO_UnitFramesGroups:SetHidden(true)
end

function GR.SetUnlocked()
    GR.Layout()
end

function GR.Init()
    local s = NWUI.sv.group
    if not s.enabled then return end
    local tlw = WM:CreateTopLevelWindow("NWUIC_Group")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetMouseEnabled(false)
    GR.tlw = tlw
    local root = WM:CreateControl("NWUIC_GroupFrames", tlw, CT_CONTROL)
    root:SetDimensions(ICON + ICON_GAP + BAR_W, 300)
    GR.root = root
    for i = 1, MAX do rows[i] = CreateRow(root, i) end
    for i = 1, MAX / 2 do blocks[i] = CreateBlock(root, i) end
    for i = 1, MAX do comps[i] = CreateCompRow(root, i) end
    ApplyMetrics()
    NWUI.RegisterMovable(root, "group", function(c)
        c:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 40, 240)
    end, NWUI.T("mv_group"), false)
    -- al soltarlo en el modo edición, a un píxel entero
    local onMoveStop = root:GetHandler("OnMoveStop")
    root:SetHandler("OnMoveStop", function(self, ...)
        onMoveStop(self, ...)
        SnapRoot()
    end)

    GR.fragment = NWUI.SafeFragment(tlw, 200)
    HUD_SCENE:AddFragment(GR.fragment)
    HUD_UI_SCENE:AddFragment(GR.fragment)

    HideGameFrames()
    -- vida de miembros y compañeros (solo salud; el resto se descarta al momento)
    NWUI.On("NWUIC_GroupPower", "EVENT_POWER_UPDATE", OnPower, REGISTER_FILTER_POWER_TYPE, HEALTH)
    NWUI.On("NWUIC_GroupUnitNew", "EVENT_UNIT_CREATED", OnUnit)
    NWUI.On("NWUIC_GroupUnitGone", "EVENT_UNIT_DESTROYED", OnUnit)
    for _, ev in ipairs({ "EVENT_GROUP_UPDATE", "EVENT_GROUP_MEMBER_JOINED", "EVENT_GROUP_MEMBER_LEFT",
        "EVENT_GROUP_MEMBER_ROLE_CHANGED", "EVENT_LEADER_UPDATE", "EVENT_UNIT_DEATH_STATE_CHANGED",
        "EVENT_GROUP_SUPPORT_RANGE_UPDATE", "EVENT_GROUP_MEMBER_CONNECTED_STATUS", "EVENT_PLAYER_ACTIVATED",
        "EVENT_ACTIVE_COMPANION_STATE_CHANGED" }) do
        NWUI.On("NWUIC_Group_" .. ev, ev, function()
            HideGameFrames()
            Relayout()
        end)
    end
    GR.Layout()
end
