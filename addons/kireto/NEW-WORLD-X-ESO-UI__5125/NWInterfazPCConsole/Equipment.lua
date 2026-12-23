-- Vista del equipo equipado alrededor del personaje (como en New World):
-- armadura agrupada por peso, armas por barra, joyería y estadísticas
-- completas del juego con su descripción al pasar el ratón, y Mundus.
local NWUI = NWInterfazPCConsole
local EQ = {}
NWUI.Equipment = EQ

local WM = WINDOW_MANAGER
local C, F = NWUI.C, NWUI.F
local GAP = 5
local TITLE_H = 26
local STATS_X, STATS_Y = 26, -7   -- Estadísticas junto a la armadura; -7: títulos alineados
local function SIZE() return NWUI.sv.inv.eqSize or 60 end
local function S(name) return _G[name] end
local STATS_MIN, STATS_MAX = 12, 24   -- tamaño del texto de las estadísticas

-- { constante, nombre al pasar el ratón, textura vacía de respaldo }
local ARMOR = {
    { "EQUIP_SLOT_HEAD",      "slot_head",   "gearSlot_head" },
    { "EQUIP_SLOT_SHOULDERS", "slot_shoulders",  "gearSlot_shoulders" },
    { "EQUIP_SLOT_CHEST",     "slot_chest",    "gearSlot_chest" },
    { "EQUIP_SLOT_HAND",      "slot_hands",    "gearSlot_hands" },
    { "EQUIP_SLOT_WAIST",     "slot_waist",  "gearSlot_belt" },
    { "EQUIP_SLOT_LEGS",      "slot_legs",  "gearSlot_legs" },
    { "EQUIP_SLOT_FEET",      "slot_feet",     "gearSlot_feet" },
}
local BAR1 = {
    { "EQUIP_SLOT_MAIN_HAND", "slot_main1",   "gearSlot_mainHand" },
    { "EQUIP_SLOT_OFF_HAND",  "slot_off1",  "gearSlot_offHand" },
    { "EQUIP_SLOT_POISON",    "slot_poison1",           "gearSlot_poison" },
}
local BAR2 = {
    { "EQUIP_SLOT_BACKUP_MAIN",   "slot_main2",  "gearSlot_mainHand" },
    { "EQUIP_SLOT_BACKUP_OFF",    "slot_off2", "gearSlot_offHand" },
    { "EQUIP_SLOT_BACKUP_POISON", "slot_poison2",          "gearSlot_poison" },
}
local JEWEL = {
    { "EQUIP_SLOT_NECK",    "slot_neck",   "gearSlot_neck" },
    { "EQUIP_SLOT_RING1",   "slot_ring1", "gearSlot_ring" },
    { "EQUIP_SLOT_RING2",   "slot_ring2", "gearSlot_ring" },
    { "EQUIP_SLOT_COSTUME", "slot_costume",  "gearSlot_costume" },
}

-- Estadísticas en el mismo orden y grupos que la hoja original del juego.
-- Nombre y descripción del juego cuando existen; si no, los de respaldo.
local STATS = {
    { "STAT_MAGICKA_MAX",         "st_mag",
      "st_mag_d" },
    { "STAT_MAGICKA_REGEN_COMBAT", "st_magr",
      "st_magr_d" },
    { "STAT_HEALTH_MAX",          "st_hp",
      "st_hp_d" },
    { "STAT_HEALTH_REGEN_COMBAT", "st_hpr",
      "st_hpr_d" },
    { "STAT_STAMINA_MAX",         "st_sta",
      "st_sta_d" },
    { "STAT_STAMINA_REGEN_COMBAT", "st_star",
      "st_star_d" },
    "sep",
    { "STAT_SPELL_POWER",         "st_sp",
      "st_sp_d" },
    { "STAT_SPELL_CRITICAL",      "st_scrit",
      "st_scrit_d", "crit" },
    { "STAT_SPELL_PENETRATION",   "st_spen",
      "st_spen_d" },
    { "STAT_POWER",               "st_wp",
      "st_wp_d" },
    { "STAT_CRITICAL_STRIKE",     "st_wcrit",
      "st_wcrit_d", "crit" },
    { "STAT_PHYSICAL_PENETRATION", "st_ppen",
      "st_ppen_d" },
    "sep",
    { "STAT_SPELL_RESIST",        "st_sres",
      "st_sres_d" },
    { "STAT_PHYSICAL_RESIST",     "st_pres",
      "st_pres_d" },
    { "STAT_CRITICAL_RESISTANCE", "st_cres",
      "st_cres_d" },
}

local function StatName(def, st)
    local s = GetString("SI_DERIVEDSTATS", st)
    if s ~= "" then return s end
    return NWUI.T(def[2])
end

local function StatDescription(def)
    return NWUI.T(def[3])
end

local function EmptyTexture(slot, fallback)
    local t = ZO_Character_GetEmptyEquipSlotTexture(slot)
    if type(t) == "string" and t ~= "" then return t end
    return "EsoUI/Art/CharacterWindow/" .. fallback .. ".dds"
end

local function WornData(def, side)
    local slot = S(def[1])
    if HasItemInSlot(BAG_WORN, slot) then
        local icon, stack, _, _, locked, equipType, _, quality = GetItemInfo(BAG_WORN, slot)
        quality = GetItemDisplayQuality(BAG_WORN, slot)
        local d = {
            kind = "worn", hasItem = true, bagId = BAG_WORN, slotIndex = slot, icon = icon,
            stack = (equipType == EQUIP_TYPE_POISON) and stack or 1, quality = quality or 1,
            meets = true, locked = locked, equipType = equipType,
            slotType = SLOT_TYPE_EQUIPMENT, tooltipSide = side,
            name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(BAG_WORN, slot)),
        }
        -- candado blanco si la pieza equipada está bloqueada (como en el inventario)
        d.locked = IsItemPlayerLocked(BAG_WORN, slot)
        if DoesItemHaveDurability(BAG_WORN, slot) then
            d.condition = GetItemCondition(BAG_WORN, slot)
        end
        return d
    end
    return {
        kind = "worn", hasItem = false, bagId = BAG_WORN, slotIndex = slot,
        emptyIcon = EmptyTexture(slot, def[3]), emptyName = NWUI.T(def[2]),
        slotType = SLOT_TYPE_EQUIPMENT, tooltipSide = side,
    }
end

local function Title(parent, text)
    local l = NWUI.Label(parent, F.section, C.text, text)
    l:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    local line = NWUI.Tex(parent, NWUI.Accent("headerLine", 0.55), 2)
    line:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, TITLE_H - 3)
    line:SetAnchor(TOPRIGHT, parent, TOPRIGHT, 0, TITLE_H - 3)
    line:SetHeight(1)
    return l, line
end

local function MakeSlots(parent, defs, side)
    local list = {}
    for _, def in ipairs(defs) do
        if S(def[1]) ~= nil then
            local c = NWUI.Slot.Create(parent)
            c.def = def
            c.side = side
            list[#list + 1] = c
        end
    end
    return list
end

-- ---------------------------------------------------------------------
-- Información emergente de estadísticas y Mundus
-- ---------------------------------------------------------------------
local function ShowInfo(control, title, body)
    InitializeTooltip(InformationTooltip, control, LEFT, 12, 0, RIGHT)
    InformationTooltip:AddLine(title, "ZoFontHeader2", 1, 1, 1, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
    if body and body ~= "" then
        ZO_Tooltip_AddDivider(InformationTooltip)
        InformationTooltip:AddLine(body, "ZoFontGame", 0.89, 0.80, 0.55, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
    end
end

local function HideInfo() ClearTooltip(InformationTooltip) end

local function GetMundus()
    local out = {}
    local indices = { GetUnitActiveMundusStoneBuffIndices("player") }
    local function add(bi)
        local name, _, _, _, _, icon, _, _, _, _, abilityId = GetUnitBuffInfo("player", bi)
        if name and name ~= "" then
            local n = zo_strformat("<<1>>", name):gsub("^%l", string.upper)
            out[#out + 1] = { name = n, icon = icon, id = abilityId }
        end
    end
    if #indices > 0 then
        for _, bi in ipairs(indices) do add(bi) end
    else
        for bi = 1, GetNumBuffs("player") do
            local name = GetUnitBuffInfo("player", bi)
            if name and (name:find("^Don") or name:find("^Boon")) then add(bi) end
        end
    end
    return out
end

-- ---------------------------------------------------------------------
-- Refresco
-- ---------------------------------------------------------------------
local ARMOR_GROUPS = {
    { key = "light",  title = "grp_light" },
    { key = "medium", title = "grp_medium" },
    { key = "heavy",  title = "grp_heavy" },
    { key = "other",  title = "grp_other" },
    { key = "empty",  title = "grp_empty" },
}

local function LayoutArmor()
    local size = SIZE()
    local perRow = 2
    local groups = { light = {}, medium = {}, heavy = {}, other = {}, empty = {} }
    for _, c in ipairs(EQ.armorSlots) do
        local slot = S(c.def[1])
        local key = "empty"
        if HasItemInSlot(BAG_WORN, slot) then
            local at = GetItemArmorType(BAG_WORN, slot)
            if at == ARMORTYPE_LIGHT then key = "light"
            elseif at == ARMORTYPE_MEDIUM then key = "medium"
            elseif at == ARMORTYPE_HEAVY then key = "heavy"
            else key = "other" end
        end
        table.insert(groups[key], c)
    end
    local order = {}
    for _, g in ipairs(ARMOR_GROUPS) do order[#order + 1] = g end
    table.sort(order, function(a, b)
        if a.key == "empty" then return false end
        if b.key == "empty" then return true end
        local na, nb = #groups[a.key], #groups[b.key]
        if na ~= nb then return na > nb end
        return a.title < b.title
    end)

    local y = TITLE_H + 2
    local used = 0
    for _, g in ipairs(order) do
        local list = groups[g.key]
        if #list > 0 then
            used = used + 1
            local h = EQ.groupHeaders[used]
            h:SetHidden(false)
            h:ClearAnchors()
            h:SetAnchor(TOPLEFT, EQ.armor, TOPLEFT, 0, y)
            h.name:SetText(NWUI.T(g.title))
            h.count:SetText(tostring(#list))
            NWUI.SetColor(h.name, g.key == "empty" and C.textDim or C.gold)
            y = y + 25
            for i, c in ipairs(list) do
                local r, col = math.floor((i - 1) / perRow), (i - 1) % perRow
                c:SetDimensions(size, size)
                c:ClearAnchors()
                c:SetAnchor(TOPLEFT, EQ.armor, TOPLEFT, col * (size + GAP), y + r * (size + GAP))
            end
            y = y + math.ceil(#list / perRow) * (size + GAP) + 6
        end
    end
    for i = used + 1, #EQ.groupHeaders do EQ.groupHeaders[i]:SetHidden(true) end
    EQ.armor:SetDimensions(perRow * (size + GAP) - GAP, y)
end

local function LayoutStatic()
    local size = SIZE()
    -- armas
    for r, list in ipairs({ EQ.w1, EQ.w2 }) do
        for i, c in ipairs(list) do
            c:SetDimensions(size, size)
            c:ClearAnchors()
            c:SetAnchor(TOPLEFT, EQ.weapons, TOPLEFT, 22 + (i - 1) * (size + GAP), TITLE_H + 2 + (r - 1) * (size + GAP + 10))
        end
    end
    EQ.barLabel1:ClearAnchors()
    EQ.barLabel1:SetAnchor(LEFT, EQ.weapons, TOPLEFT, 2, TITLE_H + 2 + size / 2)
    EQ.barLabel2:ClearAnchors()
    EQ.barLabel2:SetAnchor(LEFT, EQ.weapons, TOPLEFT, 2, TITLE_H + 2 + size + GAP + 10 + size / 2)
    EQ.weapons:SetDimensions(22 + 3 * (size + GAP) - GAP, TITLE_H + 2 + 2 * size + GAP + 10)
    -- joyería
    for i, c in ipairs(EQ.jslots) do
        local r, col = math.floor((i - 1) / 2), (i - 1) % 2
        c:SetDimensions(size, size)
        c:ClearAnchors()
        c:SetAnchor(TOPLEFT, EQ.jewel, TOPLEFT, col * (size + GAP), TITLE_H + 2 + r * (size + GAP))
    end
    EQ.jewel:SetDimensions(math.max(2 * size + GAP, 120), TITLE_H + 2 + 2 * (size + GAP))
    -- Mundus: el icono a la altura de la 2.ª fila de Joyería; "MUNDUS" y el
    -- beneficio a su derecha (sin título encima)
    for i, m in ipairs(EQ.mundusSlots) do
        m:SetDimensions(size, size)
        m:ClearAnchors()
        m:SetAnchor(TOPLEFT, EQ.mundus, TOPLEFT, 0, (i - 1) * (size + GAP))
    end
    local m1 = EQ.mundusSlots[1]
    EQ.mundusLabel:ClearAnchors()
    EQ.mundusLabel:SetAnchor(BOTTOMLEFT, m1, RIGHT, 10, -1)
    m1.name:ClearAnchors()
    m1.name:SetAnchor(TOPLEFT, m1, RIGHT, 10, 1)
    local shown = (EQ.mundusSlots[2] and not EQ.mundusSlots[2]:IsControlHidden()) and 2 or 1
    EQ.mundus:SetDimensions(size + 190, shown * (size + GAP) - GAP)
end

function EQ.Refresh()
    if not EQ.tlw then return end
    for _, c in ipairs(EQ.allSlots) do
        NWUI.Slot.Setup(c, WornData(c.def, c.side))
    end
    LayoutArmor()
    LayoutStatic()

    NWUI.Inventory.AlignMountIcon()

    -- Barra de armas activa
    local active = GetActiveWeaponPairInfo() == ACTIVE_WEAPON_PAIR_BACKUP and 2 or 1
    NWUI.SetColor(EQ.barLabel1, active == 1 and C.gold or C.textDim)
    NWUI.SetColor(EQ.barLabel2, active == 2 and C.gold or C.textDim)

    -- Estadísticas
    for _, row in ipairs(EQ.statRows) do
        local st = S(row.def[1])
        if st then row.name:SetText(StatName(row.def, st)) end
    end
    EQ.RecalcCompare()
    EQ.RefreshStatValues()
    EQ.LayoutStats()

    -- Mundus (icono junto a la joyería)
    local mundus = GetMundus()
    for i, m in ipairs(EQ.mundusSlots) do
        local data = mundus[i]
        -- con mando también se llega al Mundus (activo o vacío)
        if data then
            data.kind, data.mundusIndex = "mundus", i
            m.data = data
        else
            m.data = { kind = "mundus", mundusIndex = i, empty = true }
        end
        m.name:SetText(data and data.name or (i == 1 and "|c888888" .. NWUI.T("no_mundus") .. "|r" or ""))
        m.name:SetHidden(not data and i ~= 1)
        if data then
            m:SetHidden(false)
            if data.icon and data.icon ~= "" then
                m.icon:SetTexture(data.icon)
                m.icon:SetHidden(false)
                m.icon:SetAlpha(1)
            else
                m.icon:SetHidden(true)
            end
        elseif i == 1 then
            m:SetHidden(false)
            m.icon:SetTexture("EsoUI/Art/Icons/ability_mundusstones_013.dds")
            m.icon:SetHidden(false)
            m.icon:SetAlpha(0.25)
        else
            m:SetHidden(true)
        end
    end
    EQ.RefreshIdent()
    EQ.LayoutSide()
    if NWUI.Pad then NWUI.Pad.OnEquipmentRefreshed() end
end

function EQ.QueueRefresh()
    if not EQ.tlw or EQ.tlw:IsHidden() then return end
    NWUI.Throttle("NWUIC_EQ_Refresh", 120, EQ.Refresh, 500)
end

function EQ.SetUnlocked(state)
    if not EQ.allSlots then return end
    for _, c in ipairs(EQ.allSlots) do c:SetMouseEnabled(not state) end
end

local function Wheel(delta)
    local s = NWUI.sv.inv
    s.eqSize = zo_clamp((s.eqSize or 60) + delta * 2, 32, 90)
    EQ.Refresh()
end

-- ---------------------------------------------------------------------
-- Atributos (barras estrechas junto al inventario, como en New World)
-- ---------------------------------------------------------------------
local V_HEALTH  = COMBAT_MECHANIC_FLAGS_HEALTH  or POWERTYPE_HEALTH
local V_MAGICKA = COMBAT_MECHANIC_FLAGS_MAGICKA or POWERTYPE_MAGICKA
local V_STAMINA = COMBAT_MECHANIC_FLAGS_STAMINA or POWERTYPE_STAMINA
local VITALS_W = 230
local VFILL = {
    health      = {0.72, 0.13, 0.12, 1},
    magicka     = {0.16, 0.38, 0.82, 1},
    stamina_nw  = {0.86, 0.68, 0.14, 1},
    stamina_eso = {0.30, 0.62, 0.20, 1},
}

local function VitalBar(parent, key, h)
    local b = WM:CreateControl(NWUI.UID("NWUIC_Vital"), parent, CT_CONTROL)
    b.key = key
    b:SetDimensions(VITALS_W, h)
    b.border, b.bg = NWUI.FlatBox(b, {0.05, 0.05, 0.06, 0.88}, {0.32, 0.32, 0.34, 1}, 1)
    b.fill = NWUI.Tex(b, VFILL.health, 2)
    b.fill:SetAnchor(TOPLEFT, b, TOPLEFT, 1, 1)
    b.fill:SetAnchor(BOTTOMLEFT, b, BOTTOMLEFT, 1, -1)
    b.fill:SetWidth(0)
    b.label = NWUI.Label(b, NWUI.FB .. "|" .. (h >= 20 and 15 or 13) .. "|soft-shadow-thick", C.text, "")
    b.label:SetAnchor(CENTER, b, CENTER, 0, 0)
    return b
end

local function BuildVitals(tlw)
    local v = WM:CreateControl("NWUIC_EQ_Vitals", tlw, CT_CONTROL)
    v:SetDimensions(VITALS_W, 22 + 16 + 16 + 6)
    -- mismo orden que en el HUD: magia, aguante y vida
    v.bars = {
        [V_MAGICKA] = VitalBar(v, "magicka", 16),
        [V_STAMINA] = VitalBar(v, "stamina", 16),
        [V_HEALTH]  = VitalBar(v, "health", 22),
    }
    v.bars[V_MAGICKA]:SetAnchor(TOPLEFT, v, TOPLEFT, 0, 0)
    v.bars[V_STAMINA]:SetAnchor(TOPLEFT, v.bars[V_MAGICKA], BOTTOMLEFT, 0, 3)
    v.bars[V_HEALTH]:SetAnchor(TOPLEFT, v.bars[V_STAMINA], BOTTOMLEFT, 0, 3)
    return v
end

function EQ.RefreshVitals()
    local v = EQ.vitals
    if not v then return end
    local hs = NWUI.sv.hud or {}
    local edge = (hs.barBorder == "gold") and C.headerLine or {0.32, 0.32, 0.34, 1}
    for ptype, b in pairs(v.bars) do
        local col = NWUI.BarFill(b.key)
        NWUI.SetColor(b.fill, col)
        NWUI.SetColor(b.border, edge)
        local cur, max, eff = GetUnitPower("player", ptype)
        cur = cur or 0
        max = eff or max
        if not max or max <= 0 then max = 1 end
        b.fill:SetWidth(math.max(0, (b:GetWidth() - 2) * zo_clamp(cur / max, 0, 1)))
        if b.key == "health" then
            b.label:SetText(ZO_CommaDelimitNumber(cur) .. " / " .. ZO_CommaDelimitNumber(max))
        else
            b.label:SetText(ZO_CommaDelimitNumber(cur))
        end
    end
end

-- ---------------------------------------------------------------------
-- Comparación con el objeto que miras (como el panel del juego): el juego
-- calcula cuánto cambiaría cada estadística si te lo pusieras
-- (CompareBagItemToCurrentlyEquipped); sale el valor que tendrías, con la
-- flecha del juego, en verde si te mejora y en rojo si te empeora.
-- Solo cambian el texto y el color de los números: el cuadro no cambia de
-- tamaño ni de sitio (la cuadrícula y la navegación quedan igual).
-- ---------------------------------------------------------------------
local ARROW_UP = "EsoUI/Art/Buttons/Gamepad/gp_upArrow.dds"
local ARROW_DOWN = "EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds"

local function StatText(def, v)
    if def[4] == "crit" then return string.format("%.1f %%", GetCriticalStrikeChance(v)) end
    return ZO_CommaDelimitNumber(v)
end

function EQ.RefreshStatValues()
    local deltas = EQ.cmpDeltas
    local size = zo_clamp(NWUI.sv.inv.statsTextSize or 17, STATS_MIN, STATS_MAX)
    for _, row in ipairs(EQ.statRows or {}) do
        local st = S(row.def[1])
        local text, color = "—", C.gold
        if st then
            local v = GetPlayerStat(st, STAT_BONUS_OPTION_APPLY_BONUS)
            text = StatText(row.def, v)
            row.plain = text
            local d = deltas and deltas[st]
            if d and d ~= 0 then
                local up = d > 0
                text = zo_iconFormatInheritColor(up and ARROW_UP or ARROW_DOWN, size, size) .. StatText(row.def, v + d)
                color = { (up and ZO_SUCCEEDED_TEXT or ZO_ERROR_COLOR):UnpackRGBA() }
            end
        else
            row.plain = text
        end
        if row.shown ~= text then
            row.shown = text
            row.value:SetText(text)
        end
        NWUI.SetColor(row.value, color)
    end
    EQ.FitStatRows()
end

-- Objeto que se mira (ratón o mando): nil = ninguno. Con mando se llama
-- cada fotograma: solo se calcula si cambió el objeto o tu equipo.
local cmp = {}
local function CompareDeltas()
    local bagId, slotIndex = cmp.bag, cmp.slot
    if bagId and slotIndex and bagId ~= BAG_WORN and EQ.statsBox and not EQ.statsBox:IsHidden()
        and IsEquipable(bagId, slotIndex) then
        local deltas = ZO_GetStatDeltaLookupFromItemComparisonReturns(CompareBagItemToCurrentlyEquipped(bagId, slotIndex))
        if deltas and next(deltas) ~= nil then return deltas end
    end
end

function EQ.CompareItem(bagId, slotIndex)
    local id = bagId and slotIndex and GetItemInstanceId(bagId, slotIndex) or nil
    if bagId == cmp.bag and slotIndex == cmp.slot and id == cmp.id then return end
    cmp.bag, cmp.slot, cmp.id = bagId, slotIndex, id
    local deltas = CompareDeltas()
    if deltas == nil and EQ.cmpDeltas == nil then return end
    EQ.cmpDeltas = deltas
    EQ.RefreshStatValues()
end

-- cambió tu equipo: lo que mirabas se compara otra vez con lo nuevo
function EQ.RecalcCompare()
    if cmp.bag then EQ.cmpDeltas = CompareDeltas() end
end

-- al cerrar la ventana no queda nada comparado para la próxima vez
function EQ.ClearCompare()
    cmp.bag, cmp.slot, cmp.id = nil, nil, nil
    EQ.cmpDeltas = nil
end

-- ---------------------------------------------------------------------
-- Construcción
-- ---------------------------------------------------------------------
-- Columnas de la tabla de estadísticas (horizontal, 2 columnas)
local COL_A = { 1, 2, 3, 4, 5, 6 }          -- recursos
local COL_B = { 8, 9, 10, 11, 12, 13 }      -- daño, crítico y penetración
local COL_RES = { 15, 16, 17 }              -- resistencias (fila inferior)

local function MakeStatRow(parent, def)
    local row = WM:CreateControl(NWUI.UID("NWUIC_StatRow"), parent, CT_CONTROL)
    row:SetHeight(20)
    local hl = NWUI.Tex(row, {1, 1, 1, 0.07}, 1)
    hl:SetAnchorFill(row)
    hl:SetHidden(true)
    local name = NWUI.Label(row, F.small, C.text, NWUI.T(def[2]))
    name:SetAnchor(LEFT, row, LEFT, 6, 0)
    name:SetMaxLineCount(1)      -- siempre en un solo renglón
    local value = NWUI.Label(row, F.small, C.gold, "")
    value:SetAnchor(RIGHT, row, RIGHT, -6, 0)
    value:SetMaxLineCount(1)
    row:SetMouseEnabled(true)
    row:SetHandler("OnMouseEnter", function(self)
        hl:SetHidden(false)
        local st = S(def[1])
        ShowInfo(self, StatName(def, st), StatDescription(def))
    end)
    row:SetHandler("OnMouseExit", function()
        hl:SetHidden(true)
        HideInfo()
    end)
    EQ.statRows[#EQ.statRows + 1] = { def = def, name = name, value = value, row = row }
    return row
end

local function BuildStats(tlw)
    local stats = WM:CreateControl("NWUIC_EQ_Stats", tlw, CT_CONTROL)
    local W, PADX, ROWH, HEAD = 276, 10, 21, 32

    -- Fondo negro muy translúcido (apenas se nota), sin cabecera azul
    -- Fondo NEGRO translúcido; el borde es solo una línea fina (no un relleno)
    local bg = NWUI.Tex(stats, nil, 0)
    bg:SetAnchorFill(stats)
    NWUI.Gradient(bg, {0, 0, 0, 0.55}, {0, 0, 0, 0.45})
    local EDGE = {0.25, 0.25, 0.26, 0.9}
    local e = {}
    for i = 1, 4 do e[i] = NWUI.Tex(stats, EDGE, 1) end
    e[1]:SetAnchor(TOPLEFT, stats, TOPLEFT, 0, 0);       e[1]:SetAnchor(TOPRIGHT, stats, TOPRIGHT, 0, 0);       e[1]:SetHeight(1)
    e[2]:SetAnchor(BOTTOMLEFT, stats, BOTTOMLEFT, 0, 0); e[2]:SetAnchor(BOTTOMRIGHT, stats, BOTTOMRIGHT, 0, 0); e[2]:SetHeight(1)
    e[3]:SetAnchor(TOPLEFT, stats, TOPLEFT, 0, 0);       e[3]:SetAnchor(BOTTOMLEFT, stats, BOTTOMLEFT, 0, 0);   e[3]:SetWidth(1)
    e[4]:SetAnchor(TOPRIGHT, stats, TOPRIGHT, 0, 0);     e[4]:SetAnchor(BOTTOMRIGHT, stats, BOTTOMRIGHT, 0, 0); e[4]:SetWidth(1)

    -- franja de la cabecera (color de la paleta, azul en Aeternum)
    EQ.statsBand = NWUI.Tex(stats, C.headerBg, 1)
    local title = NWUI.Label(stats, F.section, C.text, NWUI.T("stats"))
    title:SetAnchor(TOPLEFT, stats, TOPLEFT, PADX + 2, 7)
    title:SetMaxLineCount(1)
    local hl = NWUI.Tex(stats, NWUI.Accent("headerLine", 0.55), 3)
    hl:SetHeight(1)
    EQ.statsTitle, EQ.statsTitleLine = title, hl

    EQ.statRows = {}
    EQ.statsParts = {}
    local zebra = 0
    for _, def in ipairs(STATS) do
        if def == "sep" then
            local line = NWUI.Tex(stats, C.sectionLine, 2)
            line:SetHeight(1)
            EQ.statsParts[#EQ.statsParts + 1] = { line = line }
            zebra = 0
        else
            local row = MakeStatRow(stats, def)
            zebra = zebra + 1
            if zebra % 2 == 0 then
                local z = NWUI.Tex(row, {1, 1, 1, 0.025}, 0)
                z:SetAnchorFill(row)
            end
            EQ.statsParts[#EQ.statsParts + 1] = { row = row, entry = EQ.statRows[#EQ.statRows] }
        end
    end
    EQ.statsTrack = NWUI.Tex(stats, {0.035, 0.035, 0.04, 1}, 3)
    EQ.statsThumb = NWUI.Tex(stats, C.scrollThumb, 4)
    -- rueda del ratón: desplaza la lista (no cambia el tamaño)
    local function wheel(_, delta) EQ.StatsScroll(delta > 0 and -1 or 1) end
    for _, r in ipairs(EQ.statRows) do r.row:SetHandler("OnMouseWheel", wheel) end
    stats.data = { kind = "stats" }   -- con mando: se entra con → y se desplaza con ↑ ↓
    EQ.statsBox = stats
    EQ.LayoutStats()
    return stats
end

-- ---------------------------------------------------------------------
-- Tamaño del texto de las estadísticas (ajustes, o rueda en modo edición).
-- Las filas y el ancho del bloque se calculan con el texto real: cada
-- estadística cabe en UN renglón, con su número a la derecha.
-- ---------------------------------------------------------------------

local function WithSize(font, size)
    return (font:gsub("|%d+|", "|" .. size .. "|", 1))
end

-- Si un nombre en negrita no cabe junto a su número (con flecha), se
-- achica un poco solo ese nombre: nunca se pisan ni cambia la fila
function EQ.FitStatRows()
    if not EQ.statRows then return end
    local size = zo_clamp(NWUI.sv.inv.statsTextSize or 17, STATS_MIN, STATS_MAX)
    for _, r in ipairs(EQ.statRows) do
        -- solo las filas donde cambió algo (al pasar por los objetos se
        -- volvían a medir las 15 cada vez)
        local w, name, value = r.row:GetWidth(), r.name:GetText(), r.value:GetText()
        if r.fName ~= name or r.fValue ~= value or r.fW ~= w or r.fSize ~= size then
            r.fName, r.fValue, r.fW, r.fSize = name, value, w, size
            local avail = w - 12 - r.value:GetTextWidth() - 6
            local fs = size
            r.name:SetFont(WithSize(F.statName, fs))
            while fs > size - 4 and r.name:GetTextWidth() > avail do
                fs = fs - 1
                r.name:SetFont(WithSize(F.statName, fs))
            end
        end
    end
end

-- Medidas del bloque con un tamaño de texto dado
local function StatsMetrics(size)
    local HEAD = size + 18
    local ROWH = size + 7
    local SEP = math.floor(size * 0.8)
    return HEAD, ROWH, SEP
end

-- Alto fijo del recuadro: el que tiene con el tamaño 17 (el de siempre). Si
-- se agranda el texto el recuadro no crece: aparece una barra lateral.
local FIXED_SIZE = 17
local function FixedHeight()
    local HEAD, ROWH, SEP = StatsMetrics(FIXED_SIZE)
    local y = HEAD + 10
    for _, def in ipairs(STATS) do y = y + ((def == "sep") and SEP or ROWH) end
    return y + 10
end

EQ.statsScroll = 1   -- primera parte (fila o separador) que se ve

function EQ.LayoutStats()
    local stats = EQ.statsBox
    if not stats then return end
    local size = zo_clamp(NWUI.sv.inv.statsTextSize or 17, STATS_MIN, STATS_MAX)
    local font = WithSize(F.small, size)
    local PADX = 10
    local HEAD, ROWH, SEP = StatsMetrics(size)

    EQ.statsTitle:SetFont(WithSize(F.section, size + 4))
    EQ.statsTitleLine:ClearAnchors()
    EQ.statsTitleLine:SetAnchor(TOPLEFT, stats, TOPLEFT, PADX, HEAD - 3)
    EQ.statsTitleLine:SetAnchor(TOPRIGHT, stats, TOPRIGHT, -PADX, HEAD - 3)
    EQ.statsBand:ClearAnchors()
    EQ.statsBand:SetAnchor(TOPLEFT, stats, TOPLEFT, 1, 1)
    EQ.statsBand:SetAnchor(BOTTOMRIGHT, stats, TOPRIGHT, -1, HEAD - 3)

    -- ancho: el nombre más largo + su número + separación, sin cortes.
    -- Se mide con la letra normal y el número sin comparar, como siempre:
    -- así el cuadro mide lo mismo (negrita y flechas no lo agrandan)
    local widest = EQ.statsTitle:GetTextWidth() + 8
    local m = EQ.statsMeasure
    if not m then
        m = NWUI.Label(stats, font, C.text, "")
        m:SetHidden(true)
        EQ.statsMeasure = m
    end
    m:SetFont(font)
    for _, r in ipairs(EQ.statRows) do
        local name, plain = r.name:GetText(), r.plain or r.value:GetText()
        if r.mName ~= name or r.mPlain ~= plain or r.mSize ~= size then
            r.mName, r.mPlain, r.mSize = name, plain, size
            m:SetText(name)
            local nw = m:GetTextWidth()
            m:SetText(plain)
            r.mWidth = nw + math.max(m:GetTextWidth(), size * 4.4)
        end
        widest = math.max(widest, r.mWidth + 6 + 6 + size)
        -- lo que se ve: nombres en negrita y números con la letra de las
        -- estadísticas del juego (negrita estrecha)
        -- (la de los nombres la pone EQ.FitStatRows)
        if r.vSize ~= size then r.vSize = size; r.value:SetFont(WithSize(F.statValue, size)) end
    end
    local W = math.max(276, math.ceil(widest) + (PADX - 4) * 2)

    -- alto total del contenido con este tamaño
    local parts = EQ.statsParts
    local top = HEAD + 10
    local full = top
    for _, part in ipairs(parts) do full = full + (part.line and SEP or ROWH) end
    full = full + 10
    local H = math.min(full, FixedHeight())
    local bottom = H - 10

    -- cuántas partes caben desde cada inicio: el desplazamiento va por filas
    local function fits(from)
        local y = top
        for i = from, #parts do
            y = y + (parts[i].line and SEP or ROWH)
            if y > bottom then return false end
        end
        return true
    end
    local maxFirst = 1
    while maxFirst < #parts and not fits(maxFirst) do maxFirst = maxFirst + 1 end
    EQ.statsMaxScroll = maxFirst
    EQ.statsScroll = zo_clamp(EQ.statsScroll or 1, 1, maxFirst)
    local scroll = maxFirst > 1
    local barW = scroll and 8 or 0

    local y = top
    local shown = 0
    for i, part in ipairs(parts) do
        local h = part.line and SEP or ROWH
        local visible = i >= EQ.statsScroll and (y + h) <= bottom
        local ctrl = part.line or part.row
        ctrl:SetHidden(not visible)
        -- todas las filas con su tamaño, también las ocultas (al desplazar)
        if part.row then part.row:SetDimensions(W - (PADX - 4) * 2 - barW, ROWH) end
        if visible then
            shown = shown + 1
            ctrl:ClearAnchors()
            if part.line then
                ctrl:SetAnchor(TOPLEFT, stats, TOPLEFT, PADX, y + math.floor(SEP / 2) - 1)
                ctrl:SetAnchor(TOPRIGHT, stats, TOPRIGHT, -PADX - barW, y + math.floor(SEP / 2) - 1)
            else
                ctrl:SetAnchor(TOPLEFT, stats, TOPLEFT, PADX - 4, y)
                ctrl:SetDimensions(W - (PADX - 4) * 2 - barW, ROWH)
            end
            y = y + h
        end
    end
    stats:SetDimensions(W + barW, H)
    EQ.FitStatRows()

    -- barra lateral (como la del inventario): solo si no cabe todo
    local tr, th = EQ.statsTrack, EQ.statsThumb
    tr:SetHidden(not scroll)
    th:SetHidden(not scroll)
    if scroll then
        local trackH = bottom - top
        tr:ClearAnchors()
        tr:SetAnchor(TOPRIGHT, stats, TOPRIGHT, -5, top)
        tr:SetDimensions(4, trackH)
        local thumbH = math.max(16, trackH * shown / #parts)
        local pos = (EQ.statsScroll - 1) / math.max(1, maxFirst - 1)
        th:ClearAnchors()
        th:SetAnchor(TOPRIGHT, stats, TOPRIGHT, -5, top + (trackH - thumbH) * pos)
        th:SetDimensions(4, thumbH)
    end
    if EQ.LayoutSide then EQ.LayoutSide() end
end

-- Desplaza las estadísticas una fila (dir 1 = abajo, -1 = arriba).
-- Devuelve true si se movió (para el mando: si no, se cambia de bloque).
function EQ.StatsScroll(dir)
    local n = zo_clamp((EQ.statsScroll or 1) + dir, 1, EQ.statsMaxScroll or 1)
    if n == EQ.statsScroll then return false end
    EQ.statsScroll = n
    EQ.LayoutStats()
    return true
end

function EQ.StatsWheel(delta)
    local s = NWUI.sv.inv
    s.statsTextSize = zo_clamp((s.statsTextSize or 17) + delta, STATS_MIN, STATS_MAX)
    EQ.LayoutStats()
end

-- Mundus como un icono más, a la derecha de la joyería
local function CreateMundusSlot(parent)
    local c = WM:CreateControl(NWUI.UID("NWUIC_Mundus"), parent, CT_CONTROL)
    c.border, c.bg = NWUI.FlatBox(c, {0.10, 0.12, 0.16, 1}, {0.45, 0.55, 0.70, 1}, 1)
    c.icon = NWUI.Tex(c, nil, 3)
    c.icon:SetAnchor(TOPLEFT, c, TOPLEFT, 3, 3)
    c.icon:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -3, -3)
    c.hl = NWUI.Tex(c, {1, 1, 1, 0.10}, 6)
    c.hl:SetAnchorFill(c)
    c.hl:SetHidden(true)
    c.name = NWUI.Label(parent, F.mundus, C.gold, "")
    c.name:SetAnchor(LEFT, c, RIGHT, 10, 0)
    c:SetMouseEnabled(true)
    c:SetHandler("OnMouseEnter", function(self)
        self.hl:SetHidden(false)
        if self.data and not self.data.empty then
            local desc = (self.data.id and GetAbilityDescription) and GetAbilityDescription(self.data.id) or ""
            ShowInfo(self, self.data.name, desc)
        else
            ShowInfo(self, "Mundus", NWUI.T("no_mundus_tip"))
        end
    end)
    c:SetHandler("OnMouseExit", function(self)
        self.hl:SetHidden(true)
        HideInfo()
    end)
    return c
end

-- ---------------------------------------------------------------------
-- Clase y raza (debajo de Joyería, sin fondo): insignia oficial de la
-- facción del personaje, icono de la clase, nombre de la clase (color de
-- acento de la paleta) y raza · alianza (en el color de la alianza).
-- ---------------------------------------------------------------------
local CLASS_ICON = {
    [1] = "caballero_dragon", [2] = "brujo", [3] = "hoja_nocturna", [4] = "custodio",
    [5] = "nigromante", [6] = "templario", [117] = "arcanista",
}
local IDENT_ICON = 48
-- color de cada clase (de la imagen oficial de clases): relleno del icono y
-- brillo tenue alrededor
local CLASS_COLOR = {
    caballero_dragon = { 0.898, 0.467, 0.169 }, brujo = { 0.565, 0.314, 0.784 },
    hoja_nocturna = { 0.820, 0.173, 0.173 }, custodio = { 0.133, 0.639, 0.498 },
    nigromante = { 0.357, 0.404, 0.788 }, templario = { 0.890, 0.722, 0.235 },
    arcanista = { 0.553, 0.776, 0.247 },
}
EQ.CLASS_COLOR = CLASS_COLOR
local GLOW_SCALE, GLOW_ALPHA = 1.6, 0.85

local function BuildIdent(tlw)
    local c = WM:CreateControl("NWUIC_EQ_Ident", tlw, CT_CONTROL)
    c.title, c.line = Title(c, NWUI.T("class_race"))
    c.badge = NWUI.Tex(c, nil, 2)
    c.badge:SetDimensions(IDENT_ICON, IDENT_ICON)
    c.badge:SetAnchor(TOPLEFT, c, TOPLEFT, 0, TITLE_H + 4)
    c.classIcon = NWUI.Tex(c, nil, 3)
    c.classIcon:SetDimensions(IDENT_ICON - 6, IDENT_ICON - 6)
    c.classIcon:SetAnchor(LEFT, c.badge, RIGHT, 12, 0)
    -- brillo detrás del icono (textura blanca difuminada y teñida). Mezcla
    -- normal: se ve igual sobre fondos claros y oscuros
    c.classGlow = NWUI.Tex(c, nil, 2)
    local g = math.floor((IDENT_ICON - 6) * GLOW_SCALE + 0.5)
    c.classGlow:SetDimensions(g, g)
    c.classGlow:SetAnchor(CENTER, c.classIcon, CENTER, 0, 0)
    c.className = NWUI.Label(c, NWUI.FB .. "|20|soft-shadow-thick", C.gold, "")
    c.className:SetAnchor(BOTTOMLEFT, c.classIcon, RIGHT, 12, -1)
    c.className:SetMaxLineCount(1)
    c.sub = NWUI.Label(c, NWUI.FB .. "|17|soft-shadow-thick", C.text, "")
    c.sub:SetAnchor(TOPLEFT, c.classIcon, RIGHT, 12, 1)
    c.sub:SetMaxLineCount(1)
    c:SetHeight(TITLE_H + 4 + IDENT_ICON)
    return c
end

function EQ.RefreshIdent()
    local c = EQ.ident
    if not c then return end
    local alliance = GetUnitAlliance("player")
    local badge = GetLargeAllianceSymbolIcon(alliance)
    c.badge:SetHidden(not badge or badge == "")
    if badge and badge ~= "" then c.badge:SetTexture(badge) end
    -- la insignia del juego es blanca: se tiñe con el color de su alianza
    local col = GetAllianceColor(alliance)
    if col and col.UnpackRGBA then c.badge:SetColor(col:UnpackRGBA()) end
    local key = CLASS_ICON[GetUnitClassId("player")]
    c.classIcon:SetHidden(key == nil)
    c.classGlow:SetHidden(key == nil)
    if key then
        local tex = "NWInterfazPCConsole/textures/nw_clase_" .. key
        local r, g, b = unpack(CLASS_COLOR[key])
        c.classIcon:SetTexture(tex .. ".dds")
        -- el icono es blanco con trazo negro: teñirlo solo cambia el relleno
        c.classIcon:SetColor(r, g, b, 1)
        c.classGlow:SetTexture(tex .. "_brillo.dds")
        c.classGlow:SetColor(r, g, b, GLOW_ALPHA)
    end
    c.className:SetText(zo_strformat("<<C:1>>", GetUnitClass("player")))
    local race = zo_strformat("<<C:1>>", GetUnitRace("player"))
    local aname = zo_strformat("<<1>>", GetAllianceName(alliance))
    local hex = (col and col.ToHex) and col:ToHex() or "E6DECC"
    c.sub:SetText(race .. "  ·  |c" .. hex .. aname .. "|r")
end

-- Mundus y Clase y raza siguen a Joyería y Estadísticas (cambian de tamaño
-- según la armadura equipada, el tamaño de las casillas y el del texto)
function EQ.LayoutSide()
    local jewel, mundus, ident, stats, armor = EQ.jewel, EQ.mundus, EQ.ident, EQ.stats, EQ.armor
    if not (jewel and mundus and ident and stats and armor) then return end
    if EQ.mvMundus then NWUI.ApplyPosition(EQ.mvMundus) end
    -- Cuánto baja el Mundus por debajo de Joyería. Se calcula con sus anclas
    -- y tamaños, no con la posición en pantalla: al abrir el inventario el
    -- panel aún está oculto (IsHidden() dice "oculto" por la ventana padre y
    -- GetBottom() trae la posición vieja), y Clase y raza saltaba después.
    local extra = 0
    if not mundus:IsControlHidden() then
        local _, pt, rel, rp, _, oy = mundus:GetAnchor(0)
        if rel == jewel and pt == TOPLEFT and rp == TOPLEFT then
            extra = math.max(0, (oy or 0) + mundus:GetHeight() - jewel:GetHeight())
        else
            -- Mundus movido a mano a otro sitio
            extra = math.max(0, (mundus:GetBottom() or 0) - (jewel:GetBottom() or 0))
        end
    end
    ident:ClearAnchors()
    ident:SetAnchor(TOPLEFT, jewel, BOTTOMLEFT, 0, 16 + extra)
    ident:SetWidth(math.max(jewel:GetWidth(), armor:GetWidth() + STATS_X + stats:GetWidth()))
end

function EQ.Init()
    local s = NWUI.sv.inv
    if not (s.enabled and s.equipment) then return end

    local tlw = WM:CreateTopLevelWindow("NWUIC_Equipment")
    tlw:SetAnchorFill(GuiRoot)
    tlw:SetMouseEnabled(false)
    tlw:SetHidden(true)
    EQ.tlw = tlw
    EQ.allSlots = {}
    local function addAll(list) for _, c in ipairs(list) do EQ.allSlots[#EQ.allSlots + 1] = c end end

    -- Armadura (agrupada por peso)
    local armor = WM:CreateControl("NWUIC_EQ_Armor", tlw, CT_CONTROL)
    EQ.armor = armor
    Title(armor, NWUI.T("armor"))
    EQ.armorSlots = MakeSlots(armor, ARMOR, "right")
    addAll(EQ.armorSlots)
    EQ.groupHeaders = {}
    for i = 1, #ARMOR_GROUPS do
        local h = WM:CreateControl(NWUI.UID("NWUIC_ArmorGrp"), armor, CT_CONTROL)
        h:SetDimensions(200, 22)
        h.name = NWUI.Label(h, F.groupHdr, C.gold, "")
        h.name:SetAnchor(LEFT, h, LEFT, 0, 0)
        h.count = NWUI.Label(h, F.groupHdr, C.text, "")
        h.count:SetAnchor(LEFT, h.name, RIGHT, 8, 0)
        h:SetHidden(true)
        EQ.groupHeaders[i] = h
    end

    -- Armas
    local weapons = WM:CreateControl("NWUIC_EQ_Weapons", tlw, CT_CONTROL)
    EQ.weapons = weapons
    Title(weapons, NWUI.T("weapons"))
    EQ.w1 = MakeSlots(weapons, BAR1, "left")
    EQ.w2 = MakeSlots(weapons, BAR2, "left")
    addAll(EQ.w1)
    addAll(EQ.w2)
    EQ.barLabel1 = NWUI.Label(weapons, F.level, C.gold, "1")
    EQ.barLabel2 = NWUI.Label(weapons, F.level, C.textDim, "2")

    -- Joyería y disfraz
    local jewel = WM:CreateControl("NWUIC_EQ_Jewelry", tlw, CT_CONTROL)
    EQ.jewel = jewel
    Title(jewel, NWUI.T("jewelry"))
    EQ.jslots = MakeSlots(jewel, JEWEL, "right")
    addAll(EQ.jslots)
    -- Mundus (bloque propio con título)
    local mundus = WM:CreateControl("NWUIC_EQ_Mundus", tlw, CT_CONTROL)
    EQ.mundus = mundus
    EQ.mundusLabel = NWUI.Label(mundus, F.groupHdr, C.text, NWUI.T("mundus"))
    EQ.mundusSlots = { CreateMundusSlot(mundus), CreateMundusSlot(mundus) }
    -- Clase y raza (debajo de Joyería, sin fondo)
    EQ.ident = BuildIdent(tlw)

    -- Estadísticas
    local stats = BuildStats(tlw)
    EQ.stats = stats
    -- Barras de atributos
    EQ.vitals = BuildVitals(tlw)

    LayoutStatic()
    LayoutArmor()

    NWUI.RegisterMovable(armor, "eq_armor", function(c)
        c:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 28, 110)
    end, NWUI.T("armor"), false, Wheel)
    local function WeaponsKB(c)
        local inv = NWUI.Inventory and NWUI.Inventory.backpack
        if inv then
            c:SetAnchor(TOPRIGHT, inv.tlw, TOPLEFT, -26, 0)
        else
            c:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, math.floor(GuiRoot:GetWidth() * 0.45), 110)
        end
    end
    EQ.mvWeapons = NWUI.RegisterMovable(weapons, "eq_weapons", WeaponsKB, NWUI.T("weapons"), false, Wheel)
    EQ.mvWeapons.kbDefault = WeaponsKB
    -- con mando: a la derecha del personaje, dejando sitio a la información
    EQ.mvWeapons.padDefault = function(c)
        c:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -(10 + NWUI.PAD_INFO_W + NWUI.PAD_INFO_GAP), 110)
    end
    NWUI.RegisterMovable(jewel, "eq_jewelry", function(c)
        c:SetAnchor(TOPLEFT, armor, BOTTOMLEFT, 0, 16)
    end, NWUI.T("jewelry"), false, Wheel)
    -- Mundus: a la derecha de Joyería, a la altura de su 2.ª fila y debajo de
    -- Estadísticas (si Estadísticas llega más abajo, baja lo justo)
    EQ.mvMundus = NWUI.RegisterMovable(mundus, "eq_mundus", function(c)
        local size = SIZE()
        local dx = armor:GetWidth() + STATS_X
        local dy = TITLE_H + 2 + size + GAP
        local jewelTop = armor:GetHeight() + 16          -- respecto a la armadura
        local statsBottom = STATS_Y + stats:GetHeight()
        local over = (statsBottom + 8) - (jewelTop + dy)
        if over > 0 then dy = dy + over end
        c:SetAnchor(TOPLEFT, jewel, TOPLEFT, dx, dy)
    end, NWUI.T("mundus"), false, Wheel)
    -- Estadísticas: su título a la altura de ARMADURA
    EQ.statsMovable = NWUI.RegisterMovable(stats, "eq_stats", function(c)
        c:SetAnchor(TOPLEFT, armor, TOPRIGHT, STATS_X, STATS_Y)
    end, NWUI.T("stats"), false, function(delta) EQ.StatsWheel(delta) end)
    -- rueda: en modo edición cambia el tamaño del texto; si no, desplaza
    stats:SetMouseEnabled(true)
    stats:SetHandler("OnMouseWheel", function(_, delta)
        if NWUI.unlocked then EQ.StatsWheel(delta) else EQ.StatsScroll(delta > 0 and -1 or 1) end
    end)
    local function VitalsKB(c)
        local inv = NWUI.Inventory and NWUI.Inventory.backpack
        if inv then
            c:SetAnchor(BOTTOMRIGHT, inv.tlw, BOTTOMLEFT, -26, -14)
        else
            c:SetAnchor(BOTTOMLEFT, GuiRoot, BOTTOMLEFT, 28, -120)
        end
    end
    EQ.mvVitals = NWUI.RegisterMovable(EQ.vitals, "eq_vitals", VitalsKB, NWUI.T("mv_vitals"), false)
    EQ.mvVitals.kbDefault = VitalsKB
    -- con mando: abajo, en la misma columna que las armas
    EQ.mvVitals.padDefault = function(c)
        local bottom = (NWUI.Inventory and NWUI.Inventory.BOTTOM_MARGIN or 120) + 14
        c:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -(10 + NWUI.PAD_INFO_W + NWUI.PAD_INFO_GAP), -bottom)
    end

    EQ.fragment = NWUI.SafeFragment(tlw, 120)
    EQ.ApplyModeLayout()
    EQ.fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            EQ.ApplyModeLayout()
            -- Las estadísticas siempre visibles al abrir el inventario
            if EQ.stats then
                EQ.stats:SetHidden(false)
                if EQ.statsMovable then NWUI.ApplyPosition(EQ.statsMovable) end
            end
            -- al abrir se mide todo otra vez (letra o escala cambiadas)
            for _, r in ipairs(EQ.statRows) do r.fSize, r.mSize = nil, nil end
            EQ.RefreshVitals()
            EQ.Refresh()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            EQ.ClearCompare()
        end
    end)

    NWUI.On("NWUIC_EQ_Worn", "EVENT_INVENTORY_SINGLE_SLOT_UPDATE", EQ.QueueRefresh, REGISTER_FILTER_BAG_ID, BAG_WORN)
    NWUI.On("NWUIC_EQ_Stats", "EVENT_STATS_UPDATED", EQ.QueueRefresh)
    NWUI.On("NWUIC_EQ_Power", "EVENT_POWER_UPDATE", function()
        if EQ.tlw and not EQ.tlw:IsHidden() then EQ.RefreshVitals() end
    end, REGISTER_FILTER_UNIT_TAG, "player")
    NWUI.On("NWUIC_EQ_Pair", "EVENT_ACTIVE_WEAPON_PAIR_CHANGED", EQ.QueueRefresh)
    NWUI.On("NWUIC_EQ_Level", "EVENT_LEVEL_UPDATE", EQ.QueueRefresh)
    NWUI.On("NWUIC_EQ_Effect", "EVENT_EFFECT_CHANGED", EQ.QueueRefresh, REGISTER_FILTER_UNIT_TAG, "player")
end

-- Armas y barras de atributos: posición de teclado (como en PC) o de mando.
-- Cada modo guarda su propia posición (clave con "_pad" para el mando).
-- En los bancos (propio, de casa y de gremio) con mando, armas y barras van a
-- la izquierda del inventario, como en PC: así no tapan ni quedan detrás del
-- panel del banco. En el inventario normal con mando, a la derecha del
-- personaje (columna junto a la información).
local BANK_MODES = { bank = true, housebank = true, guildbank = true }

function EQ.ApplyModeLayout(mode)
    mode = mode or (NWUI.Scenes and NWUI.Scenes.CurrentMode()) or "inventory"
    local pad = NWUI.PadLayout()
    local bank = BANK_MODES[mode] == true
    for base, m in pairs({ eq_weapons = EQ.mvWeapons, eq_vitals = EQ.mvVitals }) do
        if m then
            if pad and bank then
                m.key, m.default = base .. "_padbank", m.kbDefault
            elseif pad then
                m.key, m.default = base .. "_pad", m.padDefault
            else
                m.key, m.default = base, m.kbDefault
            end
            NWUI.ApplyPosition(m)
        end
    end
end
