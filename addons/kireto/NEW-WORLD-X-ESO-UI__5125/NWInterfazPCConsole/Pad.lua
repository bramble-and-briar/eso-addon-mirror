-- =====================================================================
-- Control con mando (consola y modo mando de PC)
--  · Marco dorado de selección que se mueve con el stick o la cruceta por
--    el inventario, los bancos y el equipo (como New World en consola).
--  · A: acción principal (Usar / Abrir / Equipar / Depositar / Retirar...)
--  · X: vista previa · Y: menú de acciones · B: cerrar
--  · LB / RB: sección anterior / siguiente · LT / RT: pestaña (o gremio)
--  · R3: buscar · L3: cambiar el orden
-- Las funciones protegidas (UseItem, EquipItem, RequestMoveItem...) se llaman
-- con CallSecureProtected (NWUI.Call); el juego no lo permite en combate.
-- =====================================================================
local NWUI = NWInterfazPCConsole
local PAD = {}
NWUI.Pad = PAD

local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local C = NWUI.C
local function T(...) return NWUI.T(...) end

local TIP = "GAMEPAD_MOVABLE_TOOLTIP"
local TIP_W = 470
local EDGE = 3
local QS_CAT = HOTBAR_CATEGORY_QUICKSLOT_WHEEL

PAD.cur = nil        -- objeto con el marco: { ct, d, x, y, w, h, ctrl, index }
PAD.want = nil       -- identidad a recuperar tras un refresco
PAD.active = false

-- ---------------------------------------------------------------------
-- Utilidades
-- ---------------------------------------------------------------------
local function Glyph(key, scale)
    return ZO_Keybindings_GenerateIconKeyMarkup(key, scale or 100)
end
PAD.Glyph = Glyph

-- (se guarda: con el arcón lleno se armaban más de mil textos por pulsación)
local identOf = setmetatable({}, { __mode = "k" })
local function Ident(d)
    if not d then return nil end
    local id = identOf[d]
    if id then return id end
    id = table.concat({
        tostring(d.kind), tostring(d.bagId), tostring(d.slotIndex), tostring(d.wheelSlot),
        tostring(d.questIndex), tostring(d.toolIndex), tostring(d.stepIndex),
        tostring(d.conditionIndex), tostring(d.assignMode), tostring(d.view),
        tostring(d.sort), tostring(d.panel and d.panel.id), tostring(d.secKey), tostring(d.mundusIndex),
    }, ":")
    identOf[d] = id
    return id
end

local function Mode()
    return NWUI.Scenes and NWUI.Scenes.CurrentMode() or "inventory"
end

local function Alert(text)
    ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, text)
end

-- Llama a una función protegida y avisa si el juego la bloquea (combate)
local function Protected(fnName, ...)
    if IsUnitInCombat("player") and IsProtectedFunction(fnName) then
        Alert(T("pad_combat"))
        return false
    end
    local ok = NWUI.Call(fnName, ...)
    return ok
end
PAD.Protected = Protected

-- ---------------------------------------------------------------------
-- Contenedores navegables y sus objetos
-- ---------------------------------------------------------------------
local function Containers()
    local list = {}
    local INV = NWUI.Inventory
    for _, p in ipairs(INV and INV.panels or {}) do
        if p.tlw and not p.tlw:IsHidden() then
            list[#list + 1] = { id = p.id, panel = p }
            -- cabecera: cuadro "Buscar" y el orden (Calidad / Nombre / Valor)
            local sb = p.searchBox
            if sb then
                sb.data = sb.data or { kind = "search", panel = p }
                list[#list + 1] = { id = p.id .. ":search", ctrls = { sb }, zone = "head" }
            end
            if p.sortLabels and #p.sortLabels > 0 then
                for _, l in ipairs(p.sortLabels) do
                    l.data = l.data or { kind = "sort", sort = l.key, panel = p }
                end
                list[#list + 1] = { id = p.id .. ":sort", ctrls = p.sortLabels, zone = "head" }
            end
            -- botón de oro del pie del panel (el mismo de PC): A lo abre
            local fb = p.fundsBtn
            if fb and p.fundsAction and not fb:IsHidden() then
                fb.data = fb.data or { kind = "funds", panel = p }
                list[#list + 1] = { id = p.id .. ":funds", ctrls = { fb }, zone = "foot" }
            end
        end
    end
    local EQ = NWUI.Equipment
    if EQ and EQ.tlw and not EQ.tlw:IsHidden() and EQ.allSlots then
        list[#list + 1] = { id = "eq", ctrls = EQ.allSlots }
        -- Mundus (debajo de la joyería): activo o "Sin Mundus activo"
        if EQ.mundusSlots and EQ.mundus and not EQ.mundus:IsHidden() then
            list[#list + 1] = { id = "eq:mundus", ctrls = EQ.mundusSlots }
        end
        -- Estadísticas: se entra con → y ↑ ↓ desplazan la lista
        if EQ.statsBox and not EQ.statsBox:IsHidden() and EQ.statsBox.data then
            list[#list + 1] = { id = "eq:stats", ctrls = { EQ.statsBox } }
        end
    end
    -- icono de comprar espacio (pie del inventario)
    local bb = INV and INV.backpack and INV.backpack.bagBtn
    if bb and not bb:IsHidden() and not INV.backpack.tlw:IsHidden() then
        list[#list + 1] = { id = "backpack:bagspace", ctrls = { bb }, zone = "foot" }
    end
    -- pestañas OBJETOS (bajo las armas) y la montura: también se recorren
    local t = INV and INV.tabs
    if t and not t.bar:IsHidden() and INV.backpack and not INV.backpack.tlw:IsHidden() then
        for _, b in ipairs(t.buttons) do
            if not b.data then b.data = { kind = "tab", view = b.view.key } end
        end
        list[#list + 1] = { id = "tabs", ctrls = t.buttons }
        local mb = INV.mountBox
        if mb then
            mb.data = mb.data or { kind = "mount" }
            list[#list + 1] = { id = "mount", ctrls = { mb } }
        end
    end
    return list
end

local function PanelItems(ct)
    local p = ct.panel
    local out = {}
    local cl, ctop = p.content:GetLeft(), p.content:GetTop()
    if p.navEntries then
        local sz = p.navSize or 50
        -- la misma lista mientras el panel no se vuelva a dibujar; si solo se
        -- desplazó, se corrigen las posiciones en pantalla
        local nav = p.navEntries
        if nav.items then
            if nav.cl ~= cl or nav.ctop ~= ctop then
                nav.cl, nav.ctop = cl, ctop
                for _, it in ipairs(nav.items) do it.sx, it.sy = cl + it.x, ctop + it.y end
            end
            return nav.items
        end
        nav.items, nav.cl, nav.ctop = out, cl, ctop
        for i, e in ipairs(nav) do
            -- col: columna de secciones del panel (izquierda 1 / derecha 2)
            local col = (p.colW and e.x >= p.colW) and 2 or 1
            out[#out + 1] = { ct = ct, d = e.d, x = e.x, y = e.y, w = e.w or sz, h = e.h or sz, sx = cl + e.x, sy = ctop + e.y,
                index = i, key = e.key, col = col, ctrl = e.ctrl, ent = e }
        end
        return out
    end
    for _, c in ipairs(NWUI.Slot.all) do
        if c.panel == p and c.data and not c:IsHidden() then
            local x, y = c:GetLeft() - cl, c:GetTop() - ctop
            out[#out + 1] = { ct = ct, d = c.data, x = x, y = y, w = c:GetWidth(), h = c:GetHeight(), sx = cl + x, sy = ctop + y, ctrl = c }
        end
    end
    table.sort(out, function(a, b)
        if math.abs(a.y - b.y) > 4 then return a.y < b.y end
        return a.x < b.x
    end)
    for i, it in ipairs(out) do it.index = i end
    return out
end

local function CtrlItems(ct)
    local out = {}
    for _, c in ipairs(ct.ctrls) do
        if c.data and not c:IsHidden() then
            out[#out + 1] = { ct = ct, d = c.data, sx = c:GetLeft(), sy = c:GetTop(), w = c:GetWidth(), h = c:GetHeight(), ctrl = c }
        end
    end
    for i, it in ipairs(out) do it.index = i end
    return out
end

local function Items(ct)
    if ct.panel then return PanelItems(ct) end
    return CtrlItems(ct)
end
PAD.Items = Items
PAD.Containers = Containers

-- ¿Se ve ahora mismo? (los objetos de un panel pueden estar fuera de la vista)
local function Visible(it)
    local p = it.ct.panel
    if not p then return true end
    local top, h = p.scroll or 0, p.area:GetHeight()
    return it.y + it.h > top and it.y < top + h
end

-- Pantalla: posición actual (sigue al desplazamiento del panel)
local function ScreenRect(it)
    if it.ctrl and not it.ct.panel then
        return it.ctrl:GetLeft(), it.ctrl:GetTop(), it.ctrl:GetWidth(), it.ctrl:GetHeight()
    end
    local p = it.ct.panel
    return p.content:GetLeft() + it.x, p.content:GetTop() + it.y, it.w, it.h
end

-- Casilla real (control) de un objeto del panel, si ya está dibujada
local function FindCtrl(it)
    if it.ctrl then return it.ctrl end
    if not NWUI.Slot then return nil end
    -- objeto de la lista del panel: su casilla, si está a la vista
    if it.ent then
        local c = it.ent.c
        if c and c.data == it.d and not c:IsHidden() then return c end
        return nil
    end
    -- se llama cada fotograma: primero la casilla de la vez anterior
    local f = it.found
    if f and f.data == it.d and not f:IsHidden() then return f end
    for _, c in ipairs(NWUI.Slot.all) do
        if c.data == it.d and not c:IsHidden() then it.found = c return c end
    end
end

-- ---------------------------------------------------------------------
-- Marco de selección
-- ---------------------------------------------------------------------
local function CreateMarker()
    -- control invisible: solo para el OnUpdate y la entrada del stick.
    -- La selección se ve con el MISMO resaltado que pone el ratón en PC.
    local tlw = WM:CreateTopLevelWindow("NWUIC_PadFocus")
    tlw:SetHidden(true)
    tlw:SetMouseEnabled(false)
    PAD.markerTlw = tlw
    tlw:SetHandler("OnUpdate", function()
        PAD.PollInput()
        PAD.UpdateMarker()
    end)
end

local function SetHL(c, on)
    if not c then return end
    -- título de sección: resaltado propio (el del ratón es muy tenue)
    if c.data and c.data.kind == "section" then
        if not c.padHL and on then
            c.padHL = NWUI.Tex(c, {1, 1, 1, 0.12}, 0)
            c.padHL:SetAnchor(TOPLEFT, c, TOPLEFT, -4, 0)
            c.padHL:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, 4, 0)
        end
        if c.padHL then c.padHL:SetHidden(not on) end
        return
    end
    if not c.hl and on then
        -- cuadro de búsqueda y textos del orden: mismo resaltado que las casillas
        c.hl = NWUI.Tex(c, {1, 1, 1, 0.10}, 8)
        c.hl:SetAnchor(TOPLEFT, c, TOPLEFT, -4, -2)
        c.hl:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, 4, 2)
    end
    if c.hl then c.hl:SetHidden(not on) end
end

function PAD.UpdateMarker()
    local it = PAD.cur
    local c = it and FindCtrl(it)
    if c and it.ct.panel and not Visible(it) then c = nil end
    local old = PAD.hlCtrl
    if old and (old ~= c or (it and old.data ~= it.d)) then
        SetHL(old, false)
        PAD.hlCtrl = nil
    end
    if c and c.data == it.d then
        SetHL(c, true)
        PAD.hlCtrl = c
    end
    -- etiqueta "se puede aprender" / "pieza sin vincular" bajo la casilla
    NWUI.Slot.PadMark(PAD.hlCtrl)
    -- objeto elegido: el cuadro de estadísticas lo compara con lo que llevas
    NWUI.Slot.Compare(PAD.hlCtrl)
end

-- ---------------------------------------------------------------------
-- Información emergente (la del modo mando del juego)
-- ---------------------------------------------------------------------
-- Zonas de la pantalla ocupadas por las ventanas del addon (de izquierda a
-- derecha). La información se pone en un hueco libre, sin tapar nada.
local function Occupied()
    local spans = {}
    local function add(c)
        if c and not c:IsHidden() then
            local l, r = c:GetLeft(), c:GetRight()
            if r > l then spans[#spans + 1] = { l, r } end
        end
    end
    local INV, EQ = NWUI.Inventory, NWUI.Equipment
    for _, p in ipairs(INV and INV.panels or {}) do add(p.tlw) end
    if EQ and EQ.tlw and not EQ.tlw:IsHidden() then
        add(EQ.armor); add(EQ.stats); add(EQ.weapons); add(EQ.jewel); add(EQ.mundus); add(EQ.vitals); add(EQ.ident)
    end
    if INV and INV.tabs then add(INV.tabs.bar) end
    table.sort(spans, function(a, b) return a[1] < b[1] end)
    -- unir las que se solapan
    local merged = {}
    for _, sp in ipairs(spans) do
        local last = merged[#merged]
        if last and sp[1] <= last[2] then
            last[2] = math.max(last[2], sp[2])
        else
            merged[#merged + 1] = { sp[1], sp[2] }
        end
    end
    return merged
end
PAD.Occupied = Occupied

local MIN_TIP_W = 360
local function PlaceTooltip(it)
    local x, y, w = ScreenRect(it)
    local rootW, rootH = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    local top, bottom = 90, rootH - 110
    local cx = x + w / 2
    -- Inventario con mando: la información va siempre en su columna, a la
    -- derecha de armas, objetos y montura (no tapa al personaje)
    local EQ, INV = NWUI.Equipment, NWUI.Inventory
    if Mode() == "inventory" and EQ and EQ.weapons and not EQ.weapons:IsHidden() then
        local colR = EQ.weapons:GetRight()
        if INV and INV.tabs and not INV.tabs.bar:IsHidden() then colR = math.max(colR, INV.tabs.bar:GetRight()) end
        if EQ.vitals and not EQ.vitals:IsHidden() then colR = math.max(colR, EQ.vitals:GetRight()) end
        local l = colR + NWUI.PAD_INFO_GAP
        local tw = math.min(TIP_W, rootW - 10 - l)
        local free = tw >= MIN_TIP_W
        for _, sp in ipairs(Occupied()) do
            if sp[2] > l and sp[1] < l + tw then free = false end
        end
        if free then
            GAMEPAD_TOOLTIPS:SetMovableTooltipAnchors({
                ZO_Anchor:New(TOPLEFT, GuiRoot, TOPLEFT, l, top),
                ZO_Anchor:New(BOTTOMRIGHT, GuiRoot, TOPLEFT, l + tw, bottom),
            })
            return
        end
    end
    -- huecos libres entre las ventanas
    local gaps, prev = {}, 10
    for _, sp in ipairs(Occupied()) do
        if sp[1] - prev > 0 then gaps[#gaps + 1] = { prev, sp[1] } end
        prev = math.max(prev, sp[2])
    end
    if rootW - 10 - prev > 0 then gaps[#gaps + 1] = { prev, rootW - 10 } end
    -- el hueco más cercano al objeto donde quepa la información
    local best, bestDist
    for _, g in ipairs(gaps) do
        if g[2] - g[1] - 24 >= MIN_TIP_W then
            local dist = (cx < g[1]) and (g[1] - cx) or ((cx > g[2]) and (cx - g[2]) or 0)
            if not bestDist or dist < bestDist then best, bestDist = g, dist end
        end
    end
    local left, tipW
    if best then
        tipW = math.min(TIP_W, best[2] - best[1] - 24)
        -- pegado al lado del hueco que está junto al objeto
        if cx >= best[2] then left = best[2] - 12 - tipW else left = best[1] + 12 end
    else
        -- sin hueco: al lado del panel donde haya más sitio (como antes)
        tipW = TIP_W
        local p = it.ct.panel
        local l, r
        if p then l, r = p.tlw:GetLeft(), p.tlw:GetRight() else l, r = x, x + w end
        if l > rootW - r then left = l - 24 - TIP_W else left = r + 24 end
        left = zo_clamp(left, 10, rootW - TIP_W - 10)
    end
    GAMEPAD_TOOLTIPS:SetMovableTooltipAnchors({
        ZO_Anchor:New(TOPLEFT, GuiRoot, TOPLEFT, left, top),
        ZO_Anchor:New(BOTTOMRIGHT, GuiRoot, TOPLEFT, left + tipW, bottom),
    })
end

function PAD.ClearTooltip()
    GAMEPAD_TOOLTIPS:ClearTooltip(TIP)
end

function PAD.ShowTooltip(it)
    PAD.ClearTooltip()
    local d = it and it.d
    if not d then return end
    PlaceTooltip(it)
    if d.kind == "quest" then
        local id
        if d.toolIndex then
            id = GetQuestToolQuestItemId(d.questIndex, d.toolIndex)
        elseif d.questIndex then
            id = GetQuestConditionQuestItemId(d.questIndex, d.stepIndex, d.conditionIndex)
        end
        if id then GAMEPAD_TOOLTIPS:LayoutQuestItem(TIP, id) end
    elseif d.kind == "wheel" then
        if d.hasItem then
            local link = GetSlotItemLink(d.wheelSlot, QS_CAT)
            if link ~= "" then GAMEPAD_TOOLTIPS:LayoutItemWithStackCountSimple(TIP, link, d.stack or 0) end
        elseif d.emptyName then
            GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, d.emptyName, T("pad_wheel_tip"))
        end
    elseif d.kind == "tab" then
        local v
        for _, x in ipairs(NWUI.Inventory.VIEWS) do if x.key == d.view then v = x end end
        if v then GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, v.title, v.tip) end
    elseif d.kind == "stats" then
        GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, T("stats"), T("pad_stats_tip"))
    elseif d.kind == "mundus" then
        if d.empty then
            GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, T("mundus"), T("no_mundus_tip"))
        else
            GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, d.name, d.id and GetAbilityDescription(d.id) or "")
        end
    elseif d.kind == "bagspace" then
        GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, T("bag_upgrade"), NWUI.Inventory.BagUpgradeText())
    elseif d.kind == "mount" then
        local name, _, id, desc, sub = NWUI.Inventory.GetMountInfo()
        if id then
            GAMEPAD_TOOLTIPS:LayoutCollectibleFromLink(TIP, GetCollectibleLink(id, LINK_STYLE_DEFAULT))
        else
            local text = desc or ""
            if sub then text = sub .. "\n\n" .. text end
            if not name then text = T("mount_hint") end
            GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, name or T("no_mount"), text)
        end
    elseif d.hasItem and d.bagId then
        GAMEPAD_TOOLTIPS:LayoutBagItem(TIP, d.bagId, d.slotIndex)
    elseif d.emptyName then
        GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(TIP, d.emptyName, "")
    end
end

-- ---------------------------------------------------------------------
-- Vista previa (personaje en el centro, como el inventario del juego)
-- ---------------------------------------------------------------------
local function PreviewSystem() return SYSTEMS:GetObject("itemPreview") end

local function CanPreview(d)
    return d and d.hasItem and d.bagId ~= nil and d.slotIndex ~= nil
        and CanInventoryItemBePreviewed(d.bagId, d.slotIndex) and IsCharacterPreviewingAvailable()
end

function PAD.EndPreview()
    if IsCurrentlyPreviewing() then PreviewSystem():ClearPreviewCollection() end
    PAD.previewing = false
end

function PAD.TogglePreview()
    local d = PAD.cur and PAD.cur.d
    if PAD.previewing or IsCurrentlyPreviewing() then
        PAD.EndPreview()
    elseif CanPreview(d) then
        PreviewSystem():ClearPreviewCollection()
        PreviewSystem():PreviewInventoryItem(d.bagId, d.slotIndex)
        PAD.previewing = true
    end
    PAD.UpdateKeybinds()
end

-- ---------------------------------------------------------------------
-- Acciones
-- ---------------------------------------------------------------------
local function Transfer(d)
    if NWUI.Slot and NWUI.Slot.Transfer then NWUI.Slot.Transfer(d) end
end

local CONTAINER_TYPES = {
    [ITEMTYPE_CONTAINER] = true,
    [ITEMTYPE_CONTAINER_CURRENCY] = true,
    [ITEMTYPE_CONTAINER_STACKABLE] = true,
}

local function UsableHere(d)
    if not (d and d.bagId and d.slotIndex) then return false end
    local usable, onlyFromActionSlot = IsItemUsable(d.bagId, d.slotIndex)
    return usable and not onlyFromActionSlot
end

local function Use(d)
    Protected("UseItem", d.bagId, d.slotIndex)
end

local function Equip(d)
    if IsUnitInCombat("player") then Alert(T("pad_combat")) return end
    NWUI.Equip(d.bagId, d.slotIndex)
end

-- Venenos (solo mando / consola): al equipar se pregunta en qué barra va,
-- mostrando lo que ya tiene cada casilla de veneno.
local POISON_SLOTS = { EQUIP_SLOT_POISON, EQUIP_SLOT_BACKUP_POISON }

local function IsPoison(d)
    return d and d.kind == "item" and d.equipType == EQUIP_TYPE_POISON
end

local function PoisonSlotText(bar)
    local slot = POISON_SLOTS[bar]
    local name = HasItemInSlot(BAG_WORN, slot) and GetItemName(BAG_WORN, slot) or ""
    if name ~= "" then
        return T("pad_poison_bar", bar, zo_strformat(SI_TOOLTIP_ITEM_NAME, name))
    end
    return T("pad_poison_bar", bar, T("pad_poison_empty"))
end

local function ChoosePoisonBar(d)
    if IsUnitInCombat("player") then Alert(T("pad_combat")) return end
    local list = {}
    for bar = 1, 2 do
        list[#list + 1] = { text = PoisonSlotText(bar), fn = function()
            NWUI.Equip(d.bagId, d.slotIndex, POISON_SLOTS[bar])
        end }
    end
    PAD.OpenMenu(list, T("pad_poison_title"))
end
PAD.ChoosePoisonBar = ChoosePoisonBar

-- Armas (solo mando / consola): A (o Y > Equipar) pregunta en qué arma va
-- (Arma 1 / Arma 2 y, si es de una mano, en qué mano), mostrando lo que hay
-- equipado en cada casilla.
local MAIN = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_BACKUP_MAIN }
local OFF = { EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF }

local function IsWeapon(d)
    if not (d and d.kind == "item") then return false end
    local t = d.equipType
    return t == EQUIP_TYPE_ONE_HAND or t == EQUIP_TYPE_TWO_HAND or t == EQUIP_TYPE_MAIN_HAND or t == EQUIP_TYPE_OFF_HAND
end

local function WornName(slot)
    local name = HasItemInSlot(BAG_WORN, slot) and GetItemName(BAG_WORN, slot) or ""
    if name ~= "" then return zo_strformat(SI_TOOLTIP_ITEM_NAME, name) end
    return T("pad_poison_empty")
end

local function ChooseWeaponSlot(d)
    if IsUnitInCombat("player") then Alert(T("pad_combat")) return end
    local t = d.equipType
    local list = {}
    local function add(text, slot)
        list[#list + 1] = { text = text, fn = function() NWUI.Equip(d.bagId, d.slotIndex, slot) end }
    end
    for bar = 1, 2 do
        if t == EQUIP_TYPE_ONE_HAND then
            add(T("pad_weapon_hand", bar, T("pad_hand_main"), WornName(MAIN[bar])), MAIN[bar])
            add(T("pad_weapon_hand", bar, T("pad_hand_off"), WornName(OFF[bar])), OFF[bar])
        elseif t == EQUIP_TYPE_OFF_HAND then
            add(T("pad_weapon_hand", bar, T("pad_hand_off"), WornName(OFF[bar])), OFF[bar])
        else
            add(T("pad_weapon_bar", bar, WornName(MAIN[bar])), MAIN[bar])
        end
    end
    PAD.OpenMenu(list, T("pad_weapon_title"))
end
PAD.ChooseWeaponSlot = ChooseWeaponSlot

local function Unequip(d)
    if IsUnitInCombat("player") then Alert(T("pad_combat")) return end
    NWUI.Unequip(d.slotIndex)
end

local function SelectWheelTarget(d)
    local p = PAD.cur and PAD.cur.ct.panel
    if p then
        p.qsTarget = d.wheelSlot
        p:Refresh()
    end
end

-- Pociones y otros objetos que solo se usan desde la rueda: A abre una rueda
-- de objetos rápidos encima del inventario para elegir la casilla con el
-- stick (o la cruceta); A la coloca y B cancela.
-- La rueda es del addon: la del juego (escena "gamepad_quickslot") no se
-- puede abrir desde un addon, porque al mostrarse llama a funciones privadas
-- del juego (ClearSlot) y da el error "Attempt to access a private function".
local function CanWheel(d)
    return d and d.kind == "item" and d.bagId ~= nil and IsValidItemForSlot(d.bagId, d.slotIndex, 1, QS_CAT)
end

local QS_MAP = { 4, 3, 2, 1, 8, 7, 6, 5 }   -- casillas en el orden en que se ven: arriba y en el sentido del reloj
local WHEEL_R, WHEEL_S, WHEEL_D = 158, 64, 452
local MM_TEX = "NWInterfazPCConsole/textures/"

local function WheelPos(k)
    local a = math.rad((k - 1) * 45)
    return math.sin(a) * WHEEL_R, -math.cos(a) * WHEEL_R
end

local function CreateWheel()
    local w = WM:CreateTopLevelWindow("NWUIC_PadWheel")
    w:SetHidden(true)
    w:SetDrawTier(DT_HIGH)
    w:SetDrawLayer(DL_OVERLAY)
    w:SetDimensions(WHEEL_D, WHEEL_D)
    w:SetAnchor(CENTER, GuiRoot, CENTER, 0, -30)
    -- el inventario queda atenuado detrás
    local dim = NWUI.Tex(w, { 0, 0, 0, 0.35 }, 0)
    dim:SetAnchorFill(GuiRoot)
    local glow = NWUI.Tex(w, NWUI.Accent("gold", 0.28), 1)
    glow:SetTexture(MM_TEX .. "nw_mm_glow.dds")
    glow:SetDimensions(WHEEL_D + 60, WHEEL_D + 60)
    glow:SetAnchor(CENTER, w, CENTER, 0, 0)
    local disc = NWUI.Tex(w, { 0.055, 0.06, 0.07, 0.93 }, 2)
    disc:SetTexture(MM_TEX .. "nw_mm_disc.dds")
    disc:SetAnchorFill(w)
    local ring = NWUI.Tex(w, C.gold, 3)
    ring:SetTexture(MM_TEX .. "nw_mm_ring.dds")
    ring:SetAnchorFill(w)
    w.slots = {}
    for k = 1, 8 do
        local x, y = WheelPos(k)
        local c = WM:CreateControl(nil, w, CT_CONTROL)
        c:SetDimensions(WHEEL_S, WHEEL_S)
        c:SetAnchor(CENTER, w, CENTER, x, y)
        NWUI.FlatBox(c, { 0.11, 0.11, 0.12, 1 }, { 0.29, 0.29, 0.32, 1 }, 1)
        c.icon = NWUI.Tex(c, nil, 3)
        c.icon:SetDimensions(WHEEL_S - 14, WHEEL_S - 14)
        c.icon:SetAnchor(CENTER, c, CENTER, 0, 0)
        c.num = NWUI.Label(c, NWUI.F.tiny, C.dim or C.text, tostring(k))
        c.num:SetAnchor(TOPLEFT, c, TOPLEFT, 4, 1)
        c.count = NWUI.Label(c, NWUI.F.count, C.text, "")
        c.count:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -3, 1)
        w.slots[k] = c
    end
    -- marco dorado de la casilla elegida
    w.sel = WM:CreateControl(nil, w, CT_CONTROL)
    w.sel:SetDimensions(WHEEL_S + 10, WHEEL_S + 10)
    w.selGlow = NWUI.Tex(w.sel, NWUI.Accent("gold", 0.45), 4)
    w.selGlow:SetTexture(MM_TEX .. "nw_mm_glow.dds")
    w.selGlow:SetDimensions(WHEEL_S + 56, WHEEL_S + 56)
    w.selGlow:SetAnchor(CENTER, w.sel, CENTER, 0, 0)
    for i = 1, 4 do
        local e = NWUI.Tex(w.sel, C.gold, 6)
        if i == 1 then e:SetAnchor(TOPLEFT, w.sel, TOPLEFT); e:SetAnchor(TOPRIGHT, w.sel, TOPRIGHT); e:SetHeight(2)
        elseif i == 2 then e:SetAnchor(BOTTOMLEFT, w.sel, BOTTOMLEFT); e:SetAnchor(BOTTOMRIGHT, w.sel, BOTTOMRIGHT); e:SetHeight(2)
        elseif i == 3 then e:SetAnchor(TOPLEFT, w.sel, TOPLEFT); e:SetAnchor(BOTTOMLEFT, w.sel, BOTTOMLEFT); e:SetWidth(2)
        else e:SetAnchor(TOPRIGHT, w.sel, TOPRIGHT); e:SetAnchor(BOTTOMRIGHT, w.sel, BOTTOMRIGHT); e:SetWidth(2) end
    end
    -- centro: el objeto que se va a colocar
    w.item = WM:CreateControl(nil, w, CT_CONTROL)
    w.item:SetDimensions(72, 72)
    w.item:SetAnchor(CENTER, w, CENTER, 0, -26)
    NWUI.FlatBox(w.item, { 0.11, 0.11, 0.12, 1 }, C.gold, 1)
    w.itemIcon = NWUI.Tex(w.item, nil, 3)
    w.itemIcon:SetDimensions(58, 58)
    w.itemIcon:SetAnchor(CENTER, w.item, CENTER, 0, 0)
    w.name = NWUI.Label(w, "$(STONE_TABLET_FONT)|20|soft-shadow-thick", C.text, "")
    w.name:SetAnchor(TOP, w.item, BOTTOM, 0, 10)
    w.name:SetWidth(200)
    w.name:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    w.name:SetMaxLineCount(2)
    w.info = NWUI.Label(w, NWUI.F.small, C.text, "")
    w.info:SetAnchor(TOP, w.name, BOTTOM, 0, 4)
    w.info:SetWidth(190)
    w.info:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    w.info:SetMaxLineCount(2)
    PAD.wheel = w
end

-- Elige la casilla k (1..8 en el orden en que se ven)
function PAD.WheelSelect(k)
    local w = PAD.wheel
    k = ((k - 1) % 8) + 1
    if w.index == k then return end
    w.index = k
    local x, y = WheelPos(k)
    w.sel:ClearAnchors()
    w.sel:SetAnchor(CENTER, w, CENTER, x, y)
    local slot = QS_MAP[k]
    if IsSlotUsed(slot, QS_CAT) then
        w.info:SetText(zo_strformat(T("pad_wheel_replace"), GetSlotName(slot, QS_CAT)))
        w.info:SetColor(0.85, 0.64, 0.64, 1)
    else
        w.info:SetText(T("pad_wheel_empty"))
        w.info:SetColor(0.64, 0.61, 0.56, 1)
    end
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
end

local function RefreshWheelSlots()
    local w = PAD.wheel
    for k, c in ipairs(w.slots) do
        local slot = QS_MAP[k]
        local used = IsSlotUsed(slot, QS_CAT)
        c.icon:SetHidden(not used)
        if used then c.icon:SetTexture(GetSlotTexture(slot, QS_CAT)) end
        local n = used and GetSlotItemCount(slot, QS_CAT) or 0
        c.count:SetText(n and n > 1 and tostring(n) or "")
    end
end

local function ToWheel(d)
    if IsUnitInCombat("player") then Alert(T("pad_combat")) return end
    if not PAD.wheel then CreateWheel() end
    local w = PAD.wheel
    w.d = d
    w.index = nil
    w.itemIcon:SetTexture(d.icon)
    w.name:SetText(d.name or "")
    -- nombre con el color de su calidad (más claro, para que se lea)
    local q = NWUI.QUALITY[d.quality or 1] or NWUI.QUALITY[1]
    w.name:SetColor(math.min(1, q[1] * 1.9 + 0.12), math.min(1, q[2] * 1.9 + 0.12), math.min(1, q[3] * 1.9 + 0.12), 1)
    RefreshWheelSlots()
    -- empieza en la primera casilla vacía (o en la que está activa)
    local start = 1
    for k, slot in ipairs(QS_MAP) do
        if not IsSlotUsed(slot, QS_CAT) then start = k break end
        if slot == GetCurrentQuickslot() then start = k end
    end
    PAD.WheelSelect(start)
    w:SetHidden(false)
    PAD.wheelOpen = true
    PAD.held = nil
    PAD.wheelState = KEYBIND_STRIP:PushKeybindGroupState()
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.wheelKeys, PAD.wheelState)
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.dpadKeys, PAD.wheelState)
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
end
PAD.ToWheel = ToWheel

function PAD.CloseWheel(place)
    local w = PAD.wheel
    if not (w and PAD.wheelOpen) then return end
    w:SetHidden(true)
    PAD.wheelOpen = false
    PAD.held = nil
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.wheelKeys, PAD.wheelState)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.dpadKeys, PAD.wheelState)
    KEYBIND_STRIP:PopKeybindGroupState()
    PAD.wheelState = nil
    if place and w.d and w.index then
        if IsUnitInCombat("player") then
            Alert(T("pad_combat"))
        elseif NWUI.Inventory then
            NWUI.Inventory.AssignQuickslot(w.d.bagId, w.d.slotIndex, QS_MAP[w.index])
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
        end
    else
        PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
    end
    w.d = nil
    PAD.UpdateKeybinds()
end

-- Stick: la casilla hacia la que apunta (8 sectores, el primero arriba)
local function WheelStick()
    local x, y = GetGamepadLeftStickX(true) or 0, GetGamepadLeftStickY(true) or 0
    if math.sqrt(x * x + y * y) < 0.5 then return end
    local ang = math.deg(math.atan2(x, y)) % 360
    PAD.WheelSelect(math.floor(((ang + 22.5) % 360) / 45) + 1)
end
PAD.WheelStick = WheelStick

-- Vuelve a poner la selección en un objeto concreto (al volver de la rueda)
function PAD.FocusItem(bagId, slotIndex)
    for _, ct in ipairs(Containers()) do
        for _, it in ipairs(Items(ct)) do
            if it.d and it.d.bagId == bagId and it.d.slotIndex == slotIndex and it.d.kind == "item" then
                PAD.SetFocus(it, true)
                return true
            end
        end
    end
    return false
end

-- Objetos rápidos: A coloca el objeto en la casilla elegida y el destino
-- pasa solo a la siguiente casilla vacía, para ir llenando la rueda seguido.
local function Assign(d)
    local p = PAD.cur and PAD.cur.ct.panel
    local INV = NWUI.Inventory
    local target = (p and p.qsTarget) or GetCurrentQuickslot()
    INV.AssignQuickslot(d.bagId, d.slotIndex, target)
    if p then
        p.qsTarget = INV.FirstEmptyWheel(target) or target
        p:Refresh()
    end
end

-- Botón A: texto y acción según el objeto y la escena
function PAD.PrimaryInfo(d)
    if not d then return end
    if d.kind == "funds" then
        local p = d.panel
        if not (p and p.fundsAction) then return end
        return T(p.fundsAction == "deposit" and "funds_deposit" or "funds_withdraw"), function() PAD.OpenFunds(p) end
    end
    if d.kind == "wheel" then return T("pad_target"), SelectWheelTarget end
    if d.kind == "tab" then
        local bp = NWUI.Inventory and NWUI.Inventory.backpack
        if not bp or bp.view == d.view then return end
        return T("pad_select"), function()
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            bp:SetView(d.view)
        end
    end
    if d.kind == "mount" or d.kind == "mundus" or d.kind == "stats" then return end
    if d.kind == "section" then
        local p = d.panel
        if not p or (p.search or "") ~= "" then return end
        return p:IsCollapsed(d.secKey) and T("pad_expand") or T("pad_collapse"), function() p:ToggleGroup(d.secKey) end
    end
    if d.kind == "search" then
        return T("pad_search"), function() PAD.Search(d.panel) end
    end
    if d.kind == "sort" then
        if NWUI.sv.inv.sort == d.sort then return end
        return T("pad_sort_set"), function()
            NWUI.sv.inv.sort = d.sort
            PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
            NWUI.Inventory.RefreshAll()
            PAD.UpdateKeybinds()
        end
    end
    if d.kind == "bagspace" then return T("bag_upgrade_buy"), function() NWUI.Inventory.OpenBagUpgrade() end end
    if not d.hasItem then return end
    if d.assignMode then return T("pad_assign"), Assign end
    if d.kind == "worn" then return T("pad_unequip"), Unequip end
    if d.kind == "quest" then return end
    if d.kind == "craft" or d.kind == "bank" or d.kind == "guild" then return T("pad_withdraw"), Transfer end
    if d.kind == "item" then
        if Mode() ~= "inventory" then return T("pad_deposit"), Transfer end
        if IsPoison(d) then return T("pad_equip"), ChoosePoisonBar end
        if IsWeapon(d) then return T("pad_equip"), ChooseWeaponSlot end
        if d.equippable then return T("pad_equip"), Equip end
        if UsableHere(d) then
            return CONTAINER_TYPES[d.itemType] and T("pad_open") or T("pad_use"), Use
        end
        if CanWheel(d) then return T("pad_to_wheel"), ToWheel end
    end
end

-- Monedas del banco con mando: primero la moneda (si hay varias) y luego la
-- cantidad de una lista. Todas las que admite el banco (oro, puntos de
-- alianza, piedras Tel Var y vales de encargo); el gremio solo guarda oro.
local function AmountEntries(e)
    local F = NWUI.Inventory.Funds
    local out, seen = {}, {}
    local word = T(e.action == "deposit" and "funds_deposit" or "funds_withdraw")
    local function add(n)
        n = math.floor(n)
        if n > 0 and n <= e.max and not seen[n] then
            seen[n] = true
            out[#out + 1] = {
                text = word .. ": " .. ZO_CommaDelimitNumber(n) .. " " .. F.Icon(e.ct, 20),
                fn = function() F.Do(e, n) end,
            }
        end
    end
    add(e.max)
    add(e.max / 2)
    local shown = 0
    for _, n in ipairs({ 100000, 10000, 1000, 100, 10 }) do
        if shown < 3 and n < e.max / 2 then add(n); shown = shown + 1 end
    end
    return out
end

local function FundsEntries(p)
    local out = {}
    if not (p and p.fundsAction) then return out end
    local F = NWUI.Inventory.Funds
    local list = F.Entries(p.fundsAction, p.fundsMode or Mode())
    local word = T(p.fundsAction == "deposit" and "funds_deposit" or "funds_withdraw")
    for _, e in ipairs(list) do
        out[#out + 1] = {
            text = word .. ": " .. F.Label(e, 20),
            fn = function() PAD.OpenMenu(AmountEntries(e), word .. " · " .. F.Name(e.ct)) end,
            funds = e,
        }
    end
    return out
end

-- Enlace del objeto para el chat (cualquier objeto: mochila, banco, gremio,
-- arcón, equipado, de misión, de la rueda y la montura)
local function LinkOf(d)
    if not d then return nil end
    if d.kind == "quest" then
        if d.toolIndex then return GetQuestToolLink(d.questIndex, d.toolIndex, LINK_STYLE_BRACKETS) end
        if d.questIndex then return GetQuestItemLink(d.questIndex, d.stepIndex, d.conditionIndex, LINK_STYLE_BRACKETS) end
        return nil
    end
    if d.kind == "wheel" then
        return d.hasItem and GetSlotItemLink(d.wheelSlot, QS_CAT) or nil
    end
    if d.kind == "mount" then
        local _, _, id = NWUI.Inventory.GetMountInfo()
        return id and GetCollectibleLink(id, LINK_STYLE_BRACKETS) or nil
    end
    if d.hasItem and d.bagId and d.slotIndex then
        return GetItemLink(d.bagId, d.slotIndex, LINK_STYLE_BRACKETS)
    end
end
PAD.LinkOf = LinkOf

-- Escribe el enlace en la caja del chat (se abre sola) para enviarlo desde
-- allí. No se envía directamente: enviar mensajes (SendChatMessage) es una
-- función privada del juego y desde un addon da error.
local function LinkToChat(link)
    ZO_LinkHandler_InsertLink(zo_strformat(SI_TOOLTIP_ITEM_NAME, link))
end

-- Vincular (objetos que se ligan al equiparlos: se ligan a la cuenta y entran
-- en la colección de conjuntos) y Destruir: como el juego
-- (esoui/ingame/inventory/inventoryslot.lua: TryBindItem e
-- ZO_InventorySlot_InitiateDestroyItem). El juego pide confirmación.
local function CanBind(d)
    return d and d.hasItem and d.bagId and d.slotIndex and not d.locked
        and (d.kind == "item" or d.kind == "worn" or d.kind == "bank")
        and ZO_InventorySlot_WillItemBecomeBoundOnEquip(d.bagId, d.slotIndex)
end

local function Bind(d)
    local bag, slot = d.bagId, d.slotIndex
    local quality = GetItemQualityColor(GetItemDisplayQuality(bag, slot))
    ZO_Dialogs_ShowPlatformDialog("CONFIRM_BIND_ITEM", { onAcceptCallback = function() BindItem(bag, slot) end },
        { mainTextParams = { quality:Colorize(GetItemName(bag, slot)) } })
end

local function CanDestroy(d)
    if not (d and d.hasItem and d.bagId and d.slotIndex) or d.locked then return false end
    if d.kind == "item" then return true end
    return d.kind == "worn" and not IsUnitDeadOrReincarnating("player")
end

local function Destroy(d)
    if IsItemPlayerLocked(d.bagId, d.slotIndex) then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString(SI_ERROR_ITEM_LOCKED))
        return
    end
    SetCursorItemSoundsEnabled(false)
    NWUI.Call("PickupInventoryItem", d.bagId, d.slotIndex)
    SetCursorItemSoundsEnabled(true)
    -- abre la confirmación de destruir del propio juego
    NWUI.Call("PlaceInWorldLeftClick")
end
PAD.CanBind, PAD.CanDestroy = CanBind, CanDestroy

-- Dividir montón (mochila, banco y almacén de casa): la misma ventana con
-- deslizador del inventario de mando del juego
-- (esoui/ingame/inventory/stack.lua y gamepadinventory.lua). Se copia su
-- definición y solo cambia el botón de aceptar: el del juego mueve el objeto
-- con funciones protegidas, que desde un addon hay que pedir con NWUI.Call.
local SPLIT_DIALOG = "NWUIC_SPLIT_STACK"

local function CanSplit(d)
    return d and d.hasItem and d.bagId and d.slotIndex and (d.kind == "item" or d.kind == "bank")
        and GetSlotStackSize(d.bagId, d.slotIndex) > 1
end

-- Casilla libre para la parte nueva: en la misma bolsa o, en el banco, en la
-- otra mitad (la de ESO Plus)
local function SplitTarget(bag)
    local slot = FindFirstEmptySlotInBag(bag)
    if slot then return bag, slot end
    if (bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK) and IsESOPlusSubscriber() then
        local other = bag == BAG_BANK and BAG_SUBSCRIBER_BANK or BAG_BANK
        slot = FindFirstEmptySlotInBag(other)
        if slot then return other, slot end
    end
end

-- Separa n unidades a una casilla libre
local function DoSplit(data, n)
    local bag, slot = data.bagId, data.slotIndex
    -- el objeto pudo moverse o gastarse con la ventana abierta
    local stack = GetSlotStackSize(bag, slot)
    if GetItemInstanceId(bag, slot) ~= data.instance or stack <= 1 then return end
    n = zo_clamp(math.floor(n), 1, stack - 1)
    local toBag, toSlot = SplitTarget(bag)
    if not toBag then Alert(T("no_space")) return end
    Protected("RequestMoveItem", bag, slot, toBag, toSlot, n)
end

local function RegisterSplitDialog()
    if PAD.splitDialog then return end
    PAD.splitDialog = true
    local info = ZO_ShallowTableCopy(ESO_Dialogs[ZO_GAMEPAD_SPLIT_STACK_DIALOG])
    info.buttons = {
        { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_CANCEL },
        {
            keybind = "DIALOG_PRIMARY",
            text = SI_GAMEPAD_SELECT_OPTION,
            callback = function(dialog)
                DoSplit(dialog.data, ZO_GenericGamepadItemSliderDialogTemplate_GetSliderValue(dialog))
            end,
        },
    }
    ZO_Dialogs_RegisterCustomDialog(SPLIT_DIALOG, info)
end

local function Split(d)
    if IsUnitInCombat("player") then Alert(T("pad_combat")) return end
    local bag, slot = d.bagId, d.slotIndex
    -- ocupado en otra cosa (correo, intercambio...): como el juego
    if select(5, GetItemInfo(bag, slot)) then Alert(GetString(SI_ERROR_ITEM_LOCKED)) return end
    if not SplitTarget(bag) then Alert(T("no_space")) return end
    local stack = GetSlotStackSize(bag, slot)
    if stack <= 1 then return end
    RegisterSplitDialog()
    ZO_Dialogs_ShowGamepadDialog(SPLIT_DIALOG, {
        sliderMin = 1, sliderMax = stack - 1, sliderStartValue = math.floor(stack / 2),
        bagId = bag, slotIndex = slot, stackSize = stack, instance = GetItemInstanceId(bag, slot),
    })
end

-- Recargar (gemas de alma), reparar (kit) y encantar (glifo): abren las
-- ventanas del propio juego, como en su inventario con mando
-- (esoui/ingame/inventory/inventoryslot.lua: TryChargingItem...).
local function CanImprove(d)
    return d and d.hasItem and d.bagId and d.slotIndex
        and (d.kind == "item" or d.kind == "worn") and Mode() == "inventory"
end

local function ImproveEntries(d, add)
    if not CanImprove(d) then return end
    local bag, slot = d.bagId, d.slotIndex
    if IsItemChargeable(bag, slot) then
        add(GetString(SI_ITEM_ACTION_CHARGE), function()
            local charges, maxCharges = GetChargeInfoForItem(bag, slot)
            if charges == maxCharges then
                ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString("SI_SOULGEMITEMCHARGINGREASON", SOUL_GEM_ITEM_CHARGING_ALREADY_CHARGED))
            else
                SYSTEMS:GetObject("soulgem"):BeginItemImprovement(bag, slot)
            end
        end)
    end
    if DoesItemHaveDurability(bag, slot) then
        add(GetString(SI_ITEM_ACTION_REPAIR), function()
            if GetItemCondition(bag, slot) == 100 then
                ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, GetString("SI_ITEMREPAIRREASON", ITEM_REPAIR_ALREADY_REPAIRED))
            else
                SYSTEMS:GetObject("repair"):BeginItemImprovement(bag, slot)
            end
        end)
    end
    if IsItemEnchantable(bag, slot) then
        add(GetString(SI_ITEM_ACTION_ENCHANT), function()
            local function DoEnchant() SYSTEMS:GetObject("enchant"):BeginItemImprovement(bag, slot) end
            if IsItemBoPAndTradeable(bag, slot) then
                ZO_Dialogs_ShowPlatformDialog("CONFIRM_MODIFY_TRADE_BOP", { onAcceptCallback = DoEnchant }, { mainTextParams = { GetItemName(bag, slot) } })
            else
                DoEnchant()
            end
        end)
    end
end
PAD.ImproveEntries = ImproveEntries

-- Botón Y: lista de acciones (objeto + panel)
function PAD.ActionList()
    local it = PAD.cur
    local d = it and it.d
    local list = {}
    local function add(text, fn) list[#list + 1] = { text = text, fn = fn } end
    if d and d.hasItem then
        local mode = Mode()
        if d.kind == "worn" then
            add(T("pad_unequip"), function() Unequip(d) end)
        elseif d.kind == "item" then
            if mode ~= "inventory" then add(T("pad_deposit"), function() Transfer(d) end) end
            if UsableHere(d) then add(CONTAINER_TYPES[d.itemType] and T("pad_open") or T("pad_use"), function() Use(d) end) end
            if IsPoison(d) then
                add(T("pad_equip"), function() ChoosePoisonBar(d) end)
            elseif IsWeapon(d) then
                add(T("pad_equip"), function() ChooseWeaponSlot(d) end)
            elseif d.equippable then
                add(T("pad_equip"), function() Equip(d) end)
            end
            if mode == "inventory" and CanWheel(d) then add(T("pad_to_wheel"), function() ToWheel(d) end) end
        elseif d.kind == "bank" or d.kind == "guild" or d.kind == "craft" then
            add(T("pad_withdraw"), function() Transfer(d) end)
        elseif d.kind == "wheel" then
            add(T("pad_clear"), function() if NWUI.Inventory then NWUI.Inventory.ClearQuickslot(d.wheelSlot) end end)
        end
        if CanSplit(d) then add(GetString(SI_ITEM_ACTION_SPLIT_STACK), function() Split(d) end) end
        ImproveEntries(d, add)
        if CanPreview(d) then add(T("pad_preview"), function() PAD.TogglePreview() end) end
        if d.bagId and d.slotIndex and d.kind ~= "guild" and d.kind ~= "quest" and d.kind ~= "wheel" then
            if d.kind == "item" and CanItemBeMarkedAsJunk(d.bagId, d.slotIndex) then
                add(d.junk and T("unjunk") or T("junk"), function() SetItemIsJunk(d.bagId, d.slotIndex, not d.junk) end)
            end
            if CanItemBePlayerLocked(d.bagId, d.slotIndex) then
                add(d.locked and T("pad_unlock") or T("pad_lock"), function()
                    SetItemIsPlayerLocked(d.bagId, d.slotIndex, not d.locked)
                end)
            end
        end
    end
    -- cuadro de búsqueda: borrar lo escrito
    if d and d.kind == "search" and d.panel.edit and (d.panel.edit:GetText() or "") ~= "" then
        add(T("pad_search_clear"), function() d.panel.edit:SetText("") end)
    end
    -- enlazar en el chat
    local link = LinkOf(d)
    if link and link ~= "" and IsChatSystemAvailableForCurrentPlatform() then
        add(GetString(SI_ITEM_ACTION_LINK_TO_CHAT), function() LinkToChat(link) end)
    end
    -- vincular y destruir, juntos
    if CanBind(d) then add(GetString(SI_ITEM_ACTION_BIND), function() Bind(d) end) end
    if CanDestroy(d) then add(GetString(SI_ITEM_ACTION_DESTROY), function() Destroy(d) end) end
    -- acciones del panel
    local p = it and it.ct.panel
    if not p and NWUI.Inventory then p = NWUI.Inventory.backpack end
    for _, e in ipairs(FundsEntries(p)) do list[#list + 1] = e end
    if Mode() == "inventory" then
        add(T("pad_stack"), function() StackBag(BAG_BACKPACK) end)
    end
    return list
end

-- ---------------------------------------------------------------------
-- Menú de acciones (lista propia con el estilo del addon)
-- ---------------------------------------------------------------------
local MENU_ROW = 40
local function CreateMenu()
    local tlw = WM:CreateTopLevelWindow("NWUIC_PadMenu")
    tlw:SetHidden(true)
    tlw:SetDrawTier(DT_HIGH)
    tlw:SetDrawLayer(DL_OVERLAY)
    tlw:SetWidth(380)
    NWUI.EdgeBox(tlw, {0.03, 0.04, 0.06, 0.94}, C.headerLine)
    tlw.title = NWUI.Label(tlw, "$(STONE_TABLET_FONT)|22|soft-shadow-thick", C.text, "")
    tlw.title:SetAnchor(TOPLEFT, tlw, TOPLEFT, 16, 12)
    tlw.title:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -16, 12)
    tlw.title:SetMaxLineCount(1)
    local line = NWUI.Tex(tlw, C.headerLine, 2)
    line:SetAnchor(TOPLEFT, tlw, TOPLEFT, 12, 46)
    line:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -12, 46)
    line:SetHeight(1)
    tlw.rows = {}
    tlw.sel = NWUI.Tex(tlw, NWUI.Accent("gold", 0.22), 3)
    tlw.selEdge = NWUI.Tex(tlw, C.gold, 4)
    tlw.selEdge:SetWidth(3)
    PAD.menu = tlw
end

local function MenuRow(i)
    local m = PAD.menu
    local r = m.rows[i]
    if not r then
        r = NWUI.Label(m, NWUI.FB .. "|20|soft-shadow-thick", C.text, "")
        r:SetAnchor(TOPLEFT, m, TOPLEFT, 24, 56 + (i - 1) * MENU_ROW)
        r:SetHeight(MENU_ROW)
        r:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        m.rows[i] = r
    end
    return r
end

function PAD.MenuSelect(i)
    local m = PAD.menu
    m.index = zo_clamp(i, 1, #m.list)
    local y = 56 + (m.index - 1) * MENU_ROW
    m.sel:ClearAnchors()
    m.sel:SetAnchor(TOPLEFT, m, TOPLEFT, 10, y)
    m.sel:SetAnchor(BOTTOMRIGHT, m, TOPRIGHT, -10, y + MENU_ROW)
    m.selEdge:ClearAnchors()
    m.selEdge:SetAnchor(TOPLEFT, m, TOPLEFT, 10, y)
    m.selEdge:SetHeight(MENU_ROW)
    for k, r in ipairs(m.rows) do NWUI.SetColor(r, k == m.index and C.gold or C.text) end
end

function PAD.OpenMenu(list, title)
    if not list then
        list = PAD.ActionList()
        local d = PAD.cur and PAD.cur.d
        title = (d and d.name) or T("pad_actions")
    end
    if #list == 0 then return end
    if not PAD.menu then CreateMenu() end
    local m = PAD.menu
    m.list = list
    m.title:SetText(title or T("pad_actions"))
    for i, e in ipairs(list) do
        local r = MenuRow(i)
        r:SetText(e.text)
        r:SetHidden(false)
    end
    for i = #list + 1, #m.rows do m.rows[i]:SetHidden(true) end
    m:SetHeight(56 + #list * MENU_ROW + 14)
    m:ClearAnchors()
    m:SetAnchor(CENTER, GuiRoot, CENTER, 0, -40)
    m:SetHidden(false)
    PAD.MenuSelect(1)
    PAD.menuOpen = true
    PAD.held = nil
    -- Push devuelve el índice del estado nuevo: hay que pasarlo al añadir y
    -- quitar teclas; sin él, el juego las guarda en el estado anterior (oculto)
    -- y la barra se queda vacía (no funcionaban ni A ni B en el menú).
    PAD.menuState = KEYBIND_STRIP:PushKeybindGroupState()
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.menuKeys, PAD.menuState)
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.dpadKeys, PAD.menuState)
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
end

-- Botón de oro (A) del pie de los paneles: lista de cantidades
function PAD.OpenFunds(p)
    local list = FundsEntries(p)
    if #list == 0 then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, T("funds_none"))
        return
    end
    local word = T(p.fundsAction == "deposit" and "funds_deposit" or "funds_withdraw")
    -- una sola moneda (p. ej. el banco del gremio): directo a las cantidades
    if #list == 1 then
        PAD.OpenMenu(AmountEntries(list[1].funds), word .. " · " .. NWUI.Inventory.Funds.Name(list[1].funds.ct))
        return
    end
    PAD.OpenMenu(list, word)
end

function PAD.CloseMenu(run)
    local m = PAD.menu
    if not (m and PAD.menuOpen) then return end
    local e = run and m.list[m.index]
    m:SetHidden(true)
    PAD.menuOpen = false
    PAD.held = nil
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.menuKeys, PAD.menuState)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.dpadKeys, PAD.menuState)
    KEYBIND_STRIP:PopKeybindGroupState()
    PAD.menuState = nil
    PlaySound(run and SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.GAMEPAD_MENU_BACK)
    if e and e.fn then e.fn() end
    PAD.UpdateKeybinds()
end

-- ---------------------------------------------------------------------
-- Selección y movimiento
-- ---------------------------------------------------------------------
local function EnsureVisible(it)
    local p = it.ct.panel
    if not p then return end
    local top, h = p.scroll or 0, p.area:GetHeight()
    local SEC = (NWUI.Inventory and NWUI.Inventory.SEC_H) or 32
    if it.y - SEC < top then
        p:SetScroll(it.y - SEC - 6)
    elseif it.y + it.h + 20 > top + h then
        p:SetScroll(it.y + it.h + 20 - h)
    end
end

function PAD.SetFocus(it, silent)
    PAD.cur = it
    PAD.want = it and { ct = it.ct.id, ident = Ident(it.d), index = it.index, x = it.x or it.sx, y = it.y or it.sy } or nil
    if not it then
        PAD.ClearTooltip()
        PAD.UpdateMarker()
        PAD.UpdateKeybinds()
        return
    end
    EnsureVisible(it)
    if it.d and it.d.isNew then
        local c = FindCtrl(it) or { data = it.d, panel = it.ct.panel }
        NWUI.Slot.ClearNew(c)
    end
    PAD.ShowTooltip(it)
    if PAD.previewing then
        if CanPreview(it.d) then
            PreviewSystem():PreviewInventoryItem(it.d.bagId, it.d.slotIndex)
        end
    end
    PAD.UpdateMarker()
    PAD.UpdateKeybinds()
    if not silent then PlaySound(SOUNDS.GAMEPAD_MENU_DOWN) end
end

-- Mejor objeto en una dirección, como una cuadrícula:
--  · izquierda / derecha: primero lo que está en la MISMA FILA (el más cercano),
--    luego lo más cercano dentro de un cono de 45°.
--  · arriba / abajo: la fila siguiente (en el panel, dentro de la misma columna
--    de secciones) y en ella la casilla más alineada; luego el cono.
-- Solo si no hay nada así se acepta cualquier cosa en esa dirección.
-- Panel al que pertenece un objeto navegable ("bank:funds" → "bank")
local function Group(it)
    local ct = it.ct
    if ct.panel then return ct.panel.id end
    return (tostring(ct.id):match("^([^:]+):")) or ct.id
end

local function Best(cands, cur, dx, dy)
    local cx, cy = cur.sx + cur.w / 2, cur.sy + cur.h / 2
    local horiz = dx ~= 0
    local band = math.max(cur.h, 20) * 0.6
    local list = {}
    local curId = Ident(cur.d)
    for _, it in ipairs(cands) do
        if it ~= cur and Ident(it.d) ~= curId then
            local vx, vy = it.sx + it.w / 2 - cx, it.sy + it.h / 2 - cy
            local prim = vx * dx + vy * dy
            if prim > 4 then
                local sec = math.abs(vx * dy - vy * dx)
                -- Estadísticas es un bloque alto: a izquierda / derecha cuenta
                -- como "misma fila" toda su altura
                if horiz and it.d and it.d.kind == "stats" then
                    sec = math.max(0, it.sy - cy, cy - (it.sy + it.h))
                end
                list[#list + 1] = { it = it, prim = prim, sec = sec }
            end
        end
    end
    local function nearest(pred, score)
        local best, bestScore
        for _, c in ipairs(list) do
            if pred(c) then
                local sc = score(c)
                if not bestScore or sc < bestScore then best, bestScore = c.it, sc end
            end
        end
        return best
    end
    if horiz then
        -- columna siguiente y en ella la casilla más alineada con la fila actual.
        -- La distancia se mide de borde a borde (no de centro a centro): así un
        -- título de sección, que es ancho, cuenta igual que las casillas de su
        -- columna y se llega al que está a la misma altura.
        for _, c in ipairs(list) do
            local it = c.it
            local gap = (dx > 0) and (it.sx - (cur.sx + cur.w)) or (cur.sx - (it.sx + it.w))
            c.gap = gap
        end
        local function ok(c) return c.gap >= -4 and c.sec <= math.max(c.gap + cur.w, band) end
        -- Cabecera (Buscar, orden) y pie (bolsa, fondos) de los paneles: a la
        -- izquierda / derecha se recorren entre ellos, sin bajar a los objetos
        -- (bolsa → Depositar fondos → Retirar fondos; Calidad → Buscar).
        local zone = cur.ct.zone
        if zone then
            local Z = nearest(function(c) return c.gap >= -4 and c.it.ct.zone == zone end,
                function(c) return c.gap + c.sec * 1.5 end)
            if Z then return Z end
        end
        -- B: lo que está en la MISMA FILA (línea recta), el más cercano
        local B, bGap
        for _, c in ipairs(list) do
            if c.gap >= -4 and c.sec <= band and (not bGap or c.gap < bGap) then B, bGap = c.it, c.gap end
        end
        -- C: la columna más cercana y en ella lo más alineado
        local C, cGap
        local minG
        for _, c in ipairs(list) do
            if ok(c) and (not minG or c.gap < minG) then minG = c.gap end
        end
        if minG then
            local colTol = math.max(cur.w, 20) * 0.6
            C = nearest(function(c) return ok(c) and c.gap <= minG + colTol end, function(c) return c.sec end)
            cGap = minG
        end
        -- Dentro del mismo panel (o de su cabecera / pie) manda la línea recta:
        -- Calidad → Buscar, Depositar fondos → Retirar fondos. Entre bloques
        -- distintos gana el más cercano: desde OBJETOS se llega al inventario
        -- aunque la armadura esté justo a la misma altura.
        if B and C then
            if Group(B) == Group(C) or bGap <= cGap then return B end
            return C
        end
        if B or C then return B or C end
    else
        -- fila siguiente: la distancia vertical más corta; en ella, la más alineada
        local function rowPick(pred)
            local minP
            for _, c in ipairs(list) do
                if pred(c) and (not minP or c.prim < minP) then minP = c.prim end
            end
            if not minP then return nil end
            local rowTol = math.max(cur.h, 20) * 0.5
            return nearest(function(c) return pred(c) and c.prim <= minP + rowTol end, function(c) return c.sec end)
        end
        if cur.col then
            local t = rowPick(function(c) return c.it.ct.id == cur.ct.id and c.it.col == cur.col end)
            if t then return t end
        end
        local t = rowPick(function(c) return c.sec <= c.prim and not (c.it.col and c.it.ct.id == cur.ct.id and cur.col and c.it.col ~= cur.col) end)
        if t then return t end
    end
    local t = nearest(function(c) return c.sec <= c.prim end, function(c) return c.prim + c.sec * 2 end)
    if t then return t end
    return nearest(function() return true end, function(c) return c.prim + c.sec * 2.5 end)
end

PAD.Best = Best

local function Fresh(it)
    -- vuelve a leer la posición del objeto (el panel pudo desplazarse)
    for _, x in ipairs(Items(it.ct)) do
        if Ident(x.d) == Ident(it.d) then return x end
    end
    return it
end

function PAD.FocusFirst(preferId)
    local cts = Containers()
    local order = {}
    for _, ct in ipairs(cts) do if ct.id == preferId then order[#order + 1] = ct end end
    for _, ct in ipairs(cts) do if ct.id == "backpack" and ct.id ~= preferId then order[#order + 1] = ct end end
    for _, ct in ipairs(cts) do if ct.id ~= "backpack" and ct.id ~= preferId then order[#order + 1] = ct end end
    for _, ct in ipairs(order) do
        local items = Items(ct)
        if #items > 0 then PAD.SetFocus(items[1], true) return true end
    end
    PAD.SetFocus(nil)
    return false
end

local function FocusIn(id, pick)
    for _, ct in ipairs(Containers()) do
        if ct.id == id then
            local items = Items(ct)
            local it = pick and pick(items) or items[1]
            if it then PAD.SetFocus(it) return true end
        end
    end
    return false
end

function PAD.Move(dx, dy)
    local cur = PAD.cur
    if not cur then PAD.FocusFirst() return end
    cur = Fresh(cur)
    local EQ = NWUI.Equipment
    local kind = cur.d and cur.d.kind
    -- Estadísticas: ↑ ↓ desplazan la lista; al final, ↓ pasa al Mundus.
    -- ← vuelve a la casilla desde la que se entró.
    if kind == "stats" and EQ then
        if dy ~= 0 then
            if EQ.StatsScroll(dy) then PAD.ShowTooltip(cur) return end
            if dy > 0 then FocusIn("eq:mundus") end
            return
        end
        if dx < 0 and PAD.statsFrom then
            local from = PAD.statsFrom
            if FocusIn(from.ct, function(items)
                for _, x in ipairs(items) do if Ident(x.d) == from.ident then return x end end
            end) then return end
        end
    end
    -- ↑ desde el Mundus: a Estadísticas
    if kind == "mundus" and dy < 0 and dx == 0 and cur.d.mundusIndex == 1 then
        if FocusIn("eq:stats") then return end
    end
    -- Se busca en TODA la pantalla a la vez (inventario, equipo, pestañas,
    -- montura...): el destino es el más cercano en esa dirección, así no se
    -- salta el inventario que queda en medio. Del panel actual cuentan también
    -- los objetos fuera de la vista (al llegar a ellos se desplaza la lista).
    local cands = {}
    for _, ct in ipairs(Containers()) do
        local same = ct.id == cur.ct.id
        for _, it in ipairs(Items(ct)) do
            if same or Visible(it) then cands[#cands + 1] = it end
        end
    end
    local tgt = Best(cands, cur, dx, dy)
    if tgt then
        -- se recuerda de dónde se entró a Estadísticas solo si fue con →
        -- (desde Armadura o Joyería): ← vuelve ahí. Si se entró con ← (desde
        -- el inventario), ← sigue hacia la armadura.
        if tgt.d and tgt.d.kind == "stats" and kind ~= "stats" then
            PAD.statsFrom = (dx > 0) and { ct = cur.ct.id, ident = Ident(cur.d) } or nil
        end
        PAD.SetFocus(tgt)
    end
end

-- LB / RB: primera casilla de la sección anterior / siguiente
function PAD.JumpSection(dir)
    local cur = PAD.cur
    local p = cur and cur.ct.panel
    if not (p and p.navEntries) then return end
    local items = Items(cur.ct)
    local keys, firstOf = {}, {}
    for _, it in ipairs(items) do
        if not firstOf[it.key] then
            firstOf[it.key] = it
            keys[#keys + 1] = it.key
        end
    end
    -- orden de las secciones en pantalla: columna izquierda y luego derecha
    table.sort(keys, function(a, b)
        local A, B = firstOf[a], firstOf[b]
        if math.abs(A.x - B.x) > 4 then return A.x < B.x end
        return A.y < B.y
    end)
    local idx = 1
    for i, k in ipairs(keys) do if k == cur.key then idx = i end end
    local n = idx + dir
    if n < 1 or n > #keys then return end
    PAD.SetFocus(firstOf[keys[n]])
end

-- La casilla más cercana a donde estaba el marco (el objeto ya no está: un
-- cofre abierto, una pila gastada...). Primero la misma fila, luego al lado.
local function Nearest(items, want)
    if not (want and want.x and want.y) then return items[zo_clamp(want and want.index or 1, 1, #items)] end
    local best, bestD
    for _, it in ipairs(items) do
        local dx, dy = (it.x or it.sx) - want.x, (it.y or it.sy) - want.y
        local d = dx * dx + dy * dy * 4
        if not bestD or d < bestD then best, bestD = it, d end
    end
    return best
end

-- Vuelve al objeto guardado en "want" dentro de su contenedor; si ya no
-- está, a la casilla de al lado
local function FocusWanted(want)
    if not want then return false end
    for _, ct in ipairs(Containers()) do
        if ct.id == want.ct then
            local items = Items(ct)
            for _, it in ipairs(items) do
                if Ident(it.d) == want.ident then PAD.SetFocus(it, true) return true end
            end
            if #items > 0 then PAD.SetFocus(Nearest(items, want), true) return true end
        end
    end
    return false
end
PAD.FocusWanted = FocusWanted

-- Tras refrescar un panel, el marco vuelve al mismo objeto (o al más cercano)
function PAD.OnPanelRefreshed(panel)
    if not PAD.active then return end
    local want = PAD.want
    if not want or want.ct ~= panel.id then
        if not PAD.cur then PAD.FocusFirst() end
        return
    end
    local ct
    for _, c in ipairs(Containers()) do if c.id == panel.id then ct = c end end
    if not ct then return end
    local items = Items(ct)
    for _, it in ipairs(items) do
        if Ident(it.d) == want.ident then PAD.SetFocus(it, true) return end
    end
    if #items > 0 then
        PAD.SetFocus(Nearest(items, want), true)
    else
        PAD.FocusFirst()
    end
end

function PAD.OnEquipmentRefreshed()
    if not (PAD.active and PAD.cur and PAD.cur.ct.id == "eq") then return end
    local want = PAD.want
    for _, ct in ipairs(Containers()) do
        if ct.id == "eq" then
            for _, it in ipairs(Items(ct)) do
                if Ident(it.d) == want.ident then PAD.SetFocus(it, true) return end
            end
        end
    end
end

-- ---------------------------------------------------------------------
-- Botones del mando
-- ---------------------------------------------------------------------
function PAD.Primary()
    local d = PAD.cur and PAD.cur.d
    local _, fn = PAD.PrimaryInfo(d)
    if fn then fn(d) end
end

function PAD.Back()
    if PAD.menuOpen then PAD.CloseMenu(false) return end
    NWUI.Scenes.Close()
end

-- Mientras se escribe en "Buscar": A acepta y B cancela (vuelve el texto de
-- antes y deja de escribir). Las teclas van en su propio estado de la barra.
PAD.editKeys = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = function() return T("pad_accept") end,
        keybind = "UI_SHORTCUT_PRIMARY",
        callback = function() if PAD.editing then PAD.editing:LoseFocus() end end,
    },
    {
        name = function() return T("pad_back") end,
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function()
            local e = PAD.editing
            if not e then return end
            e:SetText(PAD.editPrev or "")
            e:LoseFocus()
        end,
    },
}

function PAD.OnEditFocus(edit, gained)
    if gained then
        if not PAD.active or PAD.editing then return end
        PAD.editing, PAD.editPrev, PAD.held = edit, edit:GetText() or "", nil
        PAD.editState = KEYBIND_STRIP:PushKeybindGroupState()
        KEYBIND_STRIP:AddKeybindButtonGroup(PAD.editKeys, PAD.editState)
    elseif PAD.editing == edit then
        KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.editKeys, PAD.editState)
        KEYBIND_STRIP:PopKeybindGroupState()
        PAD.editing, PAD.editState = nil, nil
        PAD.UpdateKeybinds()
    end
end

local function HookEdit(edit)
    if edit.nwuicPadHooked then return end
    edit.nwuicPadHooked = true
    edit:SetHandler("OnFocusGained", function(e) PAD.OnEditFocus(e, true) end, "NWInterfazPCConsolePad")
    edit:SetHandler("OnFocusLost", function(e) PAD.OnEditFocus(e, false) end, "NWInterfazPCConsolePad")
end

function PAD.Search(panel)
    local p = panel or (PAD.cur and (PAD.cur.ct.panel or (PAD.cur.d and PAD.cur.d.panel)))
    p = p or (NWUI.Inventory and NWUI.Inventory.backpack)
    if p and p.edit then HookEdit(p.edit) end
    if p and p.edit then p.edit:TakeFocus() end
end

local SORT_ORDER = { "quality", "name", "value" }
function PAD.CycleSort()
    local cur = NWUI.sv.inv.sort
    local idx = 1
    for i, k in ipairs(SORT_ORDER) do if k == cur then idx = i end end
    NWUI.sv.inv.sort = SORT_ORDER[(idx % #SORT_ORDER) + 1]
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    if NWUI.Inventory then NWUI.Inventory.RefreshAll() end
    PAD.UpdateKeybinds()
end

local function SortName()
    local k = NWUI.sv.inv.sort
    return T("sort_" .. (k or "quality"))
end

-- LT / RT: pestaña del inventario o gremio en el banco del gremio
function PAD.Tab(dir)
    local INV = NWUI.Inventory
    if not INV then return end
    local mode = Mode()
    if mode == "guildbank" then
        if INV.guild then INV.guild:CycleGuild(dir) end
        return
    end
    if mode ~= "inventory" then return end
    local bp = INV.backpack
    local views = {}
    for _, v in ipairs(INV.VIEWS) do
        -- el arcón siempre: sin ESO Plus se puede ver y sacar lo que haya
        views[#views + 1] = v.key
    end
    local idx = 1
    for i, k in ipairs(views) do if k == bp.view then idx = i end end
    idx = ((idx - 1 + dir) % #views) + 1
    PAD.want = nil
    PAD.cur = nil
    bp:SetView(views[idx])
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    PAD.FocusFirst("backpack")
end

function PAD.UpdateKeybinds()
    if not PAD.active or PAD.menuOpen or PAD.editing then return end
    KEYBIND_STRIP:UpdateKeybindButtonGroup(PAD.keys)
    KEYBIND_STRIP:UpdateKeybindButtonGroup(PAD.keysRight)
end

local function CurData() return PAD.cur and PAD.cur.d end

PAD.keys = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = function() return (PAD.PrimaryInfo(CurData())) or "" end,
        keybind = "UI_SHORTCUT_PRIMARY",
        visible = function() return PAD.PrimaryInfo(CurData()) ~= nil end,
        callback = function() PAD.Primary() end,
    },
    {
        -- X: en el título de una sección con un banco abierto, enviarla toda;
        -- en un objeto, vista previa
        name = function()
            local d = CurData()
            if d and d.kind == "section" and d.panel and d.panel:SendTarget() then
                return d.panel:SendTip(d.secKey)
            end
            return (PAD.previewing or IsCurrentlyPreviewing()) and T("pad_endpreview") or T("pad_preview")
        end,
        keybind = "UI_SHORTCUT_SECONDARY",
        visible = function()
            local d = CurData()
            if d and d.kind == "section" then return d.panel ~= nil and d.panel:SendTarget() ~= nil end
            return PAD.previewing or IsCurrentlyPreviewing() or CanPreview(d)
        end,
        callback = function()
            local d = CurData()
            if d and d.kind == "section" and d.panel and d.panel:SendTarget() then
                PlaySound(SOUNDS.DEFAULT_CLICK)
                d.panel:SendSection(d.secKey)
                return
            end
            PAD.TogglePreview()
        end,
    },
    {
        name = function() return T("pad_actions") end,
        keybind = "UI_SHORTCUT_TERTIARY",
        visible = function() return #PAD.ActionList() > 0 end,
        callback = function() PAD.OpenMenu() end,
    },
    {
        name = function() return T("pad_close") end,
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function() PAD.Back() end,
    },
}

-- Barra derecha: todos los botones se ven (LT y LB también), como en el
-- inventario de mando del juego. La barra derecha se dibuja de derecha a
-- izquierda: este orden queda en pantalla como  LT RT · R3 · L3 · LB RB.
local function SectionsVisible() local p = PAD.cur and PAD.cur.ct.panel; return p ~= nil and p.navEntries ~= nil end
local function TabsVisible() local m = Mode(); return m == "inventory" or (m == "guildbank" and GetNumGuilds() > 1) end
PAD.keysRight = {
    alignment = KEYBIND_STRIP_ALIGN_RIGHT,
    {
        name = function() return T("pad_section") end,
        keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
        visible = SectionsVisible,
        callback = function() PAD.JumpSection(1) end,
    },
    {
        name = function() return T("pad_section_prev") end,
        keybind = "UI_SHORTCUT_LEFT_SHOULDER",
        visible = SectionsVisible,
        callback = function() PAD.JumpSection(-1) end,
    },
    {
        -- ver un solo tipo: cada pulsación pasa al siguiente (Todo, Armas...)
        name = function()
            local p = PAD.cur and PAD.cur.ct.panel
            return T("pad_filter", T("filter_" .. ((p and p.filter) or "all")))
        end,
        keybind = "UI_SHORTCUT_QUATERNARY",
        visible = function()
            local p = PAD.cur and PAD.cur.ct.panel
            return p ~= nil and p.filterBtn ~= nil and not p.filterBtn:IsHidden()
        end,
        callback = function()
            local p = PAD.cur and PAD.cur.ct.panel
            if p and p.CycleFilter then p:CycleFilter(1) end
        end,
    },
    {
        name = function() return T("pad_sort", SortName()) end,
        keybind = "UI_SHORTCUT_LEFT_STICK",
        callback = function() PAD.CycleSort() end,
    },
    {
        name = function() return T("pad_search") end,
        keybind = "UI_SHORTCUT_RIGHT_STICK",
        callback = function() PAD.Search() end,
    },
    {
        name = function() return Mode() == "guildbank" and T("pad_guild") or T("pad_tab") end,
        keybind = "UI_SHORTCUT_RIGHT_TRIGGER",
        visible = TabsVisible,
        callback = function() PAD.Tab(1) end,
    },
    {
        name = function() return Mode() == "guildbank" and T("pad_guild_prev") or T("pad_tab_prev") end,
        keybind = "UI_SHORTCUT_LEFT_TRIGGER",
        visible = TabsVisible,
        callback = function() PAD.Tab(-1) end,
    },
}

PAD.wheelKeys = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = function() return T("pad_wheel_place") end,
        keybind = "UI_SHORTCUT_PRIMARY",
        callback = function() PAD.CloseWheel(true) end,
    },
    {
        name = function() return T("pad_back") end,
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function() PAD.CloseWheel(false) end,
    },
}

PAD.menuKeys = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = function() return T("pad_select") end,
        keybind = "UI_SHORTCUT_PRIMARY",
        callback = function() PAD.CloseMenu(true) end,
    },
    {
        name = function() return T("pad_back") end,
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function() PAD.CloseMenu(false) end,
    },
}

-- ---------------------------------------------------------------------
-- Stick izquierdo y cruceta
-- No se usa DIRECTIONAL_INPUT del juego: lee las teclas con IsKeyDown, que es
-- privada, y desde un addon da el error "Attempt to access a private
-- function 'IsKeyDown'". En su lugar:
--  · stick izquierdo: GetGamepadLeftStickX / Y (públicas), leídas cada fotograma
--  · cruceta: las acciones del juego UI_SHORTCUT_INPUT_UP/DOWN/LEFT/RIGHT
-- Al mantener pulsado, el marco se repite (más rápido tras unos pasos).
-- ---------------------------------------------------------------------
local DIRS = { up = { 0, -1 }, down = { 0, 1 }, left = { -1, 0 }, right = { 1, 0 } }
local STICK_ON, STICK_OFF = 0.55, 0.35   -- empujar / soltar el stick
local REPEAT_DELAY, REPEAT_RATE, REPEAT_FAST = 320, 95, 55

local function Step(dir)
    local v = DIRS[dir]
    if PAD.wheelOpen then
        -- cruceta: derecha / abajo = siguiente casilla; izquierda / arriba = anterior
        PAD.WheelSelect(PAD.wheel.index + ((dir == "right" or dir == "down") and 1 or -1))
        return
    end
    if PAD.menuOpen then
        if v[2] ~= 0 then
            PAD.MenuSelect(PAD.menu.index + v[2])
            PlaySound(v[2] > 0 and SOUNDS.GAMEPAD_MENU_DOWN or SOUNDS.GAMEPAD_MENU_UP)
        end
        return
    end
    PAD.Move(v[1], v[2])
end

local function Press(dir, src)
    if HasActiveEditControl() then return end   -- escribiendo en "Buscar"
    Step(dir)
    PAD.held = { dir = dir, src = src, n = 0, next = GetFrameTimeMilliseconds() + REPEAT_DELAY }
end

local function Release(src)
    if PAD.held and PAD.held.src == src then PAD.held = nil end
end
PAD.Press, PAD.Release = Press, Release

-- Dirección del stick izquierdo (Y positivo = arriba)
local function StickDir(current)
    local x, y = GetGamepadLeftStickX(true) or 0, GetGamepadLeftStickY(true) or 0
    local ax, ay = math.abs(x), math.abs(y)
    local limit = current and STICK_OFF or STICK_ON
    if math.max(ax, ay) < limit then return nil end
    -- el eje no cambia por un stick algo torcido: hace falta que el otro eje
    -- sea claramente mayor (así no se mueve en diagonal ni da pasos de más)
    local horiz = ax > ay
    if current == "left" or current == "right" then horiz = not (ay > ax * 1.6)
    elseif current == "up" or current == "down" then horiz = ax > ay * 1.6 end
    if horiz then return x > 0 and "right" or "left" end
    return y > 0 and "up" or "down"
end

function PAD.PollInput()
    if not PAD.active then return end
    -- con una ventana del juego abierta (dividir, vincular, reparar...) el
    -- stick es suyo: el marco del inventario no se mueve por detrás
    if ZO_Dialogs_IsShowingDialog() then PAD.held = nil return end
    if PAD.wheelOpen then
        local h = PAD.held
        if h and h.src == "dpad" and GetFrameTimeMilliseconds() >= h.next then
            Step(h.dir)
            h.n = h.n + 1
            h.next = GetFrameTimeMilliseconds() + REPEAT_DELAY
        end
        WheelStick()
        return
    end
    local h = PAD.held
    if not (h and h.src == "dpad") then
        local dir = StickDir(h and h.dir)
        if h and dir ~= h.dir then
            PAD.held, h = nil, nil
        end
        if dir and not h then
            Press(dir, "stick")
            return
        end
    end
    if h and GetFrameTimeMilliseconds() >= h.next then
        if HasActiveEditControl() then PAD.held = nil return end
        Step(h.dir)
        h.n = h.n + 1
        h.next = GetFrameTimeMilliseconds() + (h.n > 5 and REPEAT_FAST or REPEAT_RATE)
    end
end

-- Cruceta: acciones del juego (invisibles en la barra de teclas)
local function DpadKey(dir, action)
    return {
        name = "NWUIC " .. dir,
        keybind = action,
        ethereal = true,
        handlesKeyUp = true,
        callback = function(up)
            if up then Release("dpad") else Press(dir, "dpad") end
        end,
    }
end
PAD.dpadKeys = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    DpadKey("up", "UI_SHORTCUT_INPUT_UP"),
    DpadKey("down", "UI_SHORTCUT_INPUT_DOWN"),
    DpadKey("left", "UI_SHORTCUT_INPUT_LEFT"),
    DpadKey("right", "UI_SHORTCUT_INPUT_RIGHT"),
}

-- ---------------------------------------------------------------------
-- Activación con la escena (Scenes.lua)
-- ---------------------------------------------------------------------
function PAD.Activate(mode)
    if PAD.active then return end
    PAD.active = true
    PAD.mode = mode
    PAD.held = nil
    PAD.markerTlw:SetHidden(false)
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.keys)
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.keysRight)
    KEYBIND_STRIP:AddKeybindButtonGroup(PAD.dpadKeys)
    GAMEPAD_TOOLTIPS:Reset(TIP)
    PAD.cur, PAD.want = nil, nil
    -- en el banco se empieza por el banco; en el inventario, por la mochila
    local first = (mode == "bank" or mode == "housebank") and "bank" or (mode == "guildbank" and "guild") or "backpack"
    zo_callLater(function()
        if not PAD.active or PAD.cur then return end
        local r = PAD.restore
        PAD.restore = nil
        if r and PAD.FocusItem(r.bagId, r.slotIndex) then return end
        -- se volvió de otra ventana (abrir un cofre, cargar un arma con una
        -- gema...): el marco sigue donde estaba, no salta al principio
        local lf = PAD.lastFocus
        PAD.lastFocus = nil
        if lf and lf.mode == mode and GetFrameTimeMilliseconds() - lf.t < 60000 and FocusWanted(lf) then return end
        PAD.FocusFirst(first)
    end, 50)
end

function PAD.Deactivate()
    if not PAD.active then return end
    if PAD.menuOpen then PAD.CloseMenu(false) end
    if PAD.wheelOpen then PAD.CloseWheel(false) end
    if PAD.editing then PAD.editing:LoseFocus() end
    -- dónde estaba el marco, para volver ahí al regresar
    local w = PAD.want
    PAD.lastFocus = w and { ct = w.ct, ident = w.ident, index = w.index, x = w.x, y = w.y,
        mode = PAD.mode, t = GetFrameTimeMilliseconds() } or nil
    PAD.active = false
    PAD.held = nil
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.keys)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.keysRight)
    KEYBIND_STRIP:RemoveKeybindButtonGroup(PAD.dpadKeys)
    PAD.EndPreview()
    PAD.ClearTooltip()
    PAD.cur, PAD.want = nil, nil
    PAD.UpdateMarker()
    PAD.markerTlw:SetHidden(true)
end

function PAD.Init()
    CreateMarker()
end
