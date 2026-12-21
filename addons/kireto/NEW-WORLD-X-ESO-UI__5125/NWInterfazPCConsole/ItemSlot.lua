-- Casilla de objeto plana, usada por el inventario, los bancos y el equipo.
local NWUI = NWInterfazPCConsole
local Slot = {}
NWUI.Slot = Slot

local WM = WINDOW_MANAGER
local C, F = NWUI.C, NWUI.F
local LOCK_ICON = "EsoUI/Art/Miscellaneous/status_locked.dds"
local WHEEL_CAT = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
Slot.all = {}   -- todas las casillas creadas (para la navegación con mando)

local function Brighten(q, f)
    return math.min(1, q[1] * f), math.min(1, q[2] * f), math.min(1, q[3] * f)
end

-- ---------------------------------------------------------------------
-- Información emergente
-- ---------------------------------------------------------------------
function Slot.ShowTooltip(c)
    local d = c.data
    if not d then return end
    local left = d.tooltipSide ~= "right"
    if d.kind == "wheel" and d.hasItem then
        local link = GetSlotItemLink(d.wheelSlot, HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
        if link ~= "" then
            InitializeTooltip(ItemTooltip, c, RIGHT, -6, 0, LEFT)
            ItemTooltip:SetLink(link)
            return
        end
    elseif d.kind == "quest" then
        InitializeTooltip(ItemTooltip, c, RIGHT, -6, 0, LEFT)
        if d.toolIndex then
            ItemTooltip:SetQuestTool(d.questIndex, d.toolIndex)
        else
            ItemTooltip:SetQuestItem(d.questIndex, d.stepIndex, d.conditionIndex)
        end
        return
    end
    if not d.hasItem then
        if d.emptyName then
            if left then
                InitializeTooltip(InformationTooltip, c, RIGHT, -6, 0, LEFT)
            else
                InitializeTooltip(InformationTooltip, c, LEFT, 6, 0, RIGHT)
            end
            SetTooltipText(InformationTooltip, d.emptyName)
        end
        return
    end
    if left then
        InitializeTooltip(ItemTooltip, c, RIGHT, -6, 0, LEFT)
    else
        InitializeTooltip(ItemTooltip, c, LEFT, 6, 0, RIGHT)
    end
    if d.kind == "worn" then
        ItemTooltip:SetWornItem(d.slotIndex)
    else
        ItemTooltip:SetBagItem(d.bagId, d.slotIndex)
        if d.equippable then
            ItemTooltip:ShowComparativeTooltips()
            ZO_PlayShowAnimationOnComparisonTooltip(ComparativeTooltip1)
            ZO_PlayShowAnimationOnComparisonTooltip(ComparativeTooltip2)
        end
    end
end

function Slot.HideTooltip()
    ClearTooltip(ItemTooltip)
    ClearTooltip(InformationTooltip)
    ItemTooltip:HideComparativeTooltips()
end

-- ---------------------------------------------------------------------
-- Acciones
-- ---------------------------------------------------------------------
function Slot.Transfer(d)
    if d.kind == "craft" then
        NWUI.MoveItem(d.bagId, d.slotIndex, "backpack")
        return
    end
    if d.kind == "item" then
        local mode = NWUI.Scenes and NWUI.Scenes.CurrentMode() or "inventory"
        if mode == "guildbank" then
            NWUI.MoveItem(d.bagId, d.slotIndex, "guild")
        elseif mode == "bank" or mode == "housebank" then
            NWUI.MoveItem(d.bagId, d.slotIndex, "bank")
        end
    elseif d.kind == "bank" or d.kind == "guild" then
        NWUI.MoveItem(d.bagId, d.slotIndex, "backpack")
    end
end

-- Doble clic
function Slot.PrimaryAction(c)
    local d = c.data
    if not d or not d.hasItem then return end
    if d.kind == "worn" then
        NWUI.Unequip(d.slotIndex)
        return
    end
    if d.kind == "quest" or d.kind == "wheel" then return end
    if d.assignMode then
        Slot.AssignToTarget(c)
        return
    end
    if d.kind == "craft" then
        Slot.Transfer(d)
        return
    end
    local mode = NWUI.Scenes and NWUI.Scenes.CurrentMode() or "inventory"
    if mode ~= "inventory" or d.kind ~= "item" then
        Slot.Transfer(d)
        return
    end
    if d.equippable then
        NWUI.Equip(d.bagId, d.slotIndex)
    elseif d.usable then
        NWUI.Call("UseItem", d.bagId, d.slotIndex)
    end
end

local function LinkInChat(d)
    local link = GetItemLink(d.bagId, d.slotIndex)
    if link and link ~= "" then ZO_LinkHandler_InsertLink(link) end
end

-- Menú propio (se usa si el menú del juego no está disponible)
function Slot.OwnMenu(c)
    local d = c.data
    ClearMenu()
    local mode = NWUI.Scenes and NWUI.Scenes.CurrentMode() or "inventory"
    if d.kind == "worn" then
        AddMenuItem("Desequipar", function() NWUI.Unequip(d.slotIndex) end)
    else
        if mode ~= "inventory" then
            if d.kind == "item" then
                AddMenuItem("Depositar", function() Slot.Transfer(d) end)
            else
                AddMenuItem("Retirar", function() Slot.Transfer(d) end)
            end
        end
        if d.kind == "item" then
            if d.equippable then AddMenuItem("Equipar", function() NWUI.Equip(d.bagId, d.slotIndex) end) end
            if d.usable then AddMenuItem("Usar", function() NWUI.Call("UseItem", d.bagId, d.slotIndex) end) end
            if not CanItemBeMarkedAsJunk or CanItemBeMarkedAsJunk(d.bagId, d.slotIndex) then
                AddMenuItem(d.junk and NWUI.T("unjunk") or NWUI.T("junk"), function()
                    SetItemIsJunk(d.bagId, d.slotIndex, not d.junk)
                end)
            end
            AddMenuItem(d.locked and "Desbloquear" or "Bloquear", function()
                SetItemIsPlayerLocked(d.bagId, d.slotIndex, not d.locked)
            end)
        end
    end
    AddMenuItem(NWUI.T("link_chat"), function() LinkInChat(d) end)
    ShowMenu(c)
end

function Slot.ShowMenu(c)
    if NWUI.sv.inv.useGameMenu then
        ZO_InventorySlot_ShowContextMenu(c)
        return
    end
    Slot.OwnMenu(c)
end

function Slot.AssignToTarget(c)
    local d = c.data
    local panel = c.panel
    local target = panel and panel.qsTarget
    if not target and GetCurrentQuickslot then target = GetCurrentQuickslot() end
    if NWUI.Inventory and NWUI.Inventory.AssignQuickslot then
        NWUI.Inventory.AssignQuickslot(d.bagId, d.slotIndex, target)
    end
end

function Slot.Drop(c)
    if GetCursorContentType() == MOUSE_CONTENT_EMPTY then return end
    local d = c.data
    if d and d.kind == "wheel" then
        -- primero lo que hace el juego: colocar lo del cursor en la casilla
        if NWUI.Call("PlaceInActionBar", d.wheelSlot, WHEEL_CAT) then return end
        local bag, slot = GetCursorBagId(), GetCursorSlotIndex()
        ClearCursor()
        if NWUI.Inventory and NWUI.Inventory.AssignQuickslot then
            NWUI.Inventory.AssignQuickslot(bag, slot, d.wheelSlot)
        end
        return
    end
    if d and d.kind == "worn" then
        NWUI.DropOnto("worn", d.slotIndex)
    elseif c.panel then
        c.panel:ReceiveDrop()
    end
end

-- ---------------------------------------------------------------------
-- Manejadores compartidos (casilla propia y botón seguro)
-- ---------------------------------------------------------------------
local NEW_ICON = "NWInterfazPCConsole/textures/nuevo.dds"

-- Quita la marca de "nuevo" (como el juego original: al pasar el ratón)
function Slot.ClearNew(c)
    local d = c and c.data
    if not (d and d.isNew) then return end
    d.isNew = false
    if c.newBadge then c.newBadge:SetHidden(true); NWUI.Pulse(c.newBadge, false) end
    NWUI.Inventory.ForgetNew(d.bagId, d.slotIndex)
    NWUI.Inventory.QueueTabNew()
    if c.panel then c.panel:QueueSecNew() end
    SHARED_INVENTORY:ClearNewStatus(d.bagId, d.slotIndex)
end

-- ---------------------------------------------------------------------
-- Marcas "se puede aprender" y "pieza de conjunto sin vincular"
-- Las mismas texturas y textos que usa el inventario del juego
-- (esoui/ingame/inventory/inventory.lua e inventoryslot.lua). La casilla
-- lleva además un filete interior y un destello que la cruza.
-- ---------------------------------------------------------------------
local SHINE_TEX = "NWInterfazPCConsole/textures/nw_inv_brillo.dds"
local MARK = {
    learn = {
        kb = "EsoUI/Art/Inventory/inventory_can_learn_icon.dds",
        gp = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_can_learn.dds",
        str = SI_INVENTORY_ITEM_NOT_LEARNED_ITEM_TOOLTIP,
        edge = { 0.95, 0.93, 0.85, 0.55 },
        text = { 0.93, 0.90, 0.84, 1 },
        tint = { 1, 1, 1, 1 },
    },
    set = {
        kb = "EsoUI/Art/Inventory/inventory_locked_set_piece_icon.dds",
        gp = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_locked_set_piece.dds",
        str = SI_INVENTORY_LOCKED_SET_PIECE_ITEM_TOOLTIP,
        edge = { 0.37, 0.86, 0.43, 0.60 },
        text = { 0.48, 0.88, 0.50, 1 },
        -- la textura del juego es blanca: el juego la pinta de verde
        tint = { 0.37, 0.86, 0.43, 1 },
    },
}
local MARK_SIZE = 24 / 54     -- tamaño del icono respecto a la casilla (24 px en 54)
local TIP_ICON = 30
local TIP_FONT = NWUI.FM .. "|19|soft-shadow-thin"
local TIP_PAD = 12

-- ¿Qué marca lleva el objeto? (nil si ninguna o si está desactivada)
function Slot.MarkOf(d)
    if not (d and d.hasItem) then return nil end
    local s = NWUI.sv and NWUI.sv.inv
    if d.canLearn and not (s and s.markLearn == false) then return "learn" end
    if d.setLocked and not (s and s.markSet == false) then return "set" end
    return nil
end

local function MarkTexture(kind)
    local m = MARK[kind]
    return IsInGamepadPreferredMode() and m.gp or m.kb
end

-- casilla a la que pertenece el recuadro de la marca (ver Slot.ShowMarkTip)
-- y casilla que tiene el ratón encima
local markTipOwner, hoverSlot

-- Texto del juego para cada marca (sale en el idioma del juego)
function Slot.MarkText(kind)
    return GetString(MARK[kind].str)
end

function Slot.SetMark(c, kind)
    if not c.mark then return end
    c.markKind = kind
    -- la casilla del recuadro cambió (aprendido, vinculado...): se quita ya;
    -- el mando lo vuelve a poner con el texto nuevo si sigue teniendo marca
    if Slot.padMarkCtrl == c and markTipOwner == c then
        Slot.padMarkCtrl = false
        Slot.HideMarkTip()
    end
    local on = kind ~= nil
    for i = 1, 4 do c.edge[i]:SetHidden(not on) end
    c.shine:SetHidden(not on)
    c.mark:SetHidden(not on)
    if not on then
        NWUI.Sweep(c.shine, false)
        return
    end
    local m = MARK[kind]
    local r, g, b, a = m.edge[1], m.edge[2], m.edge[3], m.edge[4]
    for i = 1, 4 do c.edge[i]:SetColor(r, g, b, a) end
    c.shine:SetColor(r, g, b, a)
    c.mark:SetTexture(MarkTexture(kind))
    c.mark:SetColor(m.tint[1], m.tint[2], m.tint[3], m.tint[4])
    local s = NWUI.PixelSnap(c:GetWidth() * MARK_SIZE)
    c.mark:SetDimensions(s, s)
    NWUI.Sweep(c.shine, true)
end

-- Recuadro pequeño con el significado del icono: con ratón al ponerlo
-- encima del icono; con mando, debajo de la casilla seleccionada.
local markTip
local function MarkTip()
    if markTip then return markTip end
    local t = WM:CreateTopLevelWindow("NWUIC_MarkTip")
    t:SetDrawTier(DT_HIGH)
    t:SetDrawLayer(DL_OVERLAY)
    t:SetMouseEnabled(false)
    t:SetClampedToScreen(true)
    t:SetHidden(true)
    NWUI.FlatBox(t, { 0.055, 0.06, 0.07, 0.95 }, { 0.29, 0.29, 0.32, 1 }, 1)
    t.icon = NWUI.Tex(t, nil, 3)
    t.icon:SetDimensions(TIP_ICON, TIP_ICON)
    t.icon:SetAnchor(LEFT, t, LEFT, TIP_PAD, 0)
    t.label = NWUI.Label(t, TIP_FONT, C.text, "")
    t.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    t.label:SetAnchor(LEFT, t.icon, RIGHT, 10, 0)
    -- etiqueta oculta solo para medir: nunca se le pone tamaño, así la
    -- medida no sale recortada por el tamaño de la vez anterior
    t.measure = NWUI.Label(t, TIP_FONT, C.text, "")
    t.measure:SetHidden(true)
    markTip = t
    return t
end

-- Deja un solo espacio normal entre palabras: algunos textos del juego
-- traen saltos de línea o espacios especiales, que juntaban palabras o
-- impedían partir la frase
function Slot.CleanText(text)
    text = text:gsub("\194\160", " ")
    text = text:gsub("%s+", " ")
    return (text:gsub("^ ", ""):gsub(" $", ""))
end

-- Parte el texto en dos líneas por el espacio más cercano a la mitad
function Slot.TwoLines(text)
    text = Slot.CleanText(text)
    local half = #text / 2
    local best
    for i in text:gmatch("() ") do
        if not best or math.abs(i - half) < math.abs(best - half) then best = i end
    end
    if not best then return text, text, nil end
    local a, b = text:sub(1, best - 1), text:sub(best + 1)
    return a .. "\n" .. b, a, b
end

-- ¿Se ve de verdad? (la casilla y todo lo que la contiene: al cerrar el
-- inventario se oculta la ventana, no cada casilla)
local function Shown(c)
    return c ~= nil and c ~= false and not c:IsControlHidden()
end

-- Vigilancia mientras el recuadro está a la vista (no cuesta nada el resto
-- del tiempo): se quita solo si su casilla deja de verse, cambia o pierde
-- la marca, o ya no es la elegida con el mando ni la que tiene el ratón.
-- Así no puede quedarse fijo en pantalla.
local function TipWatch()
    local c = markTipOwner
    local keep = Shown(c) and c.markKind ~= nil and c.markKind == markTip.kind
        and (Slot.padMarkCtrl == c or hoverSlot == c)
    if not keep then Slot.HideMarkTip() end
end

function Slot.ShowMarkTip(kind, target, point, relPoint, ox, oy, owner)
    local t = MarkTip()
    t.kind = kind
    markTipOwner = owner or target
    local m = MARK[kind]
    t.icon:SetTexture(MarkTexture(kind))
    t.icon:SetColor(m.tint[1], m.tint[2], m.tint[3], m.tint[4])
    local full, a, b = Slot.TwoLines(Slot.MarkText(kind))
    local L, M = t.label, t.measure
    -- ancho de la línea más larga
    M:SetText(a)
    local w = M:GetTextWidth()
    if b then
        M:SetText(b)
        w = math.max(w, M:GetTextWidth())
    end
    L:SetText(full)
    L:SetColor(m.text[1], m.text[2], m.text[3], m.text[4])
    -- margen de sobra para que el juego no corte la última letra ni
    -- vuelva a partir la línea por su cuenta
    w = math.ceil(w) + 8
    local h = math.ceil(M:GetFontHeight()) * (b and 2 or 1) + 4
    L:SetDimensions(w, h)
    t:SetDimensions(TIP_PAD + TIP_ICON + 10 + w + TIP_PAD, math.max(TIP_ICON, h) + 2 * TIP_PAD)
    t:ClearAnchors()
    t:SetAnchor(point, target, relPoint, ox, oy)
    t:SetHidden(false)
    EVENT_MANAGER:RegisterForUpdate("NWUIC_MarkTipWatch", 100, TipWatch)
end

function Slot.HideMarkTip()
    EVENT_MANAGER:UnregisterForUpdate("NWUIC_MarkTipWatch")
    markTipOwner = nil
    if markTip then markTip:SetHidden(true) end
end

-- Con ratón: mientras el cursor está sobre la casilla se mira si está
-- encima del icono. Allí se oculta la información del objeto y sale solo el
-- recuadro pequeño; fuera del icono vuelve la información de siempre.
local function SetItemTipsAlpha(a)
    ItemTooltip:SetAlpha(a)
    ComparativeTooltip1:SetAlpha(a)
    ComparativeTooltip2:SetAlpha(a)
end

local function StopHover()
    local c = hoverSlot
    hoverSlot = nil
    EVENT_MANAGER:UnregisterForUpdate("NWUIC_MarkHover")
    if c and c.tipShown then
        c.tipShown = false
        SetItemTipsAlpha(1)
        Slot.HideMarkTip()
    end
end

-- Zona del icono: su recuadro (la textura del juego no trae margen visible
-- en estos iconos, así que el recuadro es el dibujo)
local function OverMark(c)
    local x, y = GetUIMousePosition()
    local m = c.mark
    return x >= m:GetLeft() and x <= m:GetRight() and y >= m:GetTop() and y <= m:GetBottom()
end

local function HoverStep()
    local c = hoverSlot
    -- el ratón ya no está de verdad sobre la casilla (inventario cerrado,
    -- casilla oculta): se deja de vigilar (antes se quedaba "colgado" y el
    -- recuadro del mando ya no se quitaba)
    if not c or not Shown(c) or not c.markKind or not MouseIsOver(c) then
        StopHover()
        return
    end
    if OverMark(c) then
        -- encima del icono solo se ve el recuadro: las fichas del objeto (y
        -- la de comparación, que el juego muestra un momento después) se
        -- mantienen ocultas mientras el cursor siga ahí
        SetItemTipsAlpha(0)
        if not c.tipShown then
            c.tipShown = true
            Slot.ShowMarkTip(c.markKind, c.mark, RIGHT, LEFT, -8, 0, c)
        end
    elseif c.tipShown then
        c.tipShown = false
        SetItemTipsAlpha(1)
        Slot.HideMarkTip()
    end
end

local function StartHover(c)
    StopHover()
    if not c.markKind then return end
    hoverSlot = c
    -- cada fotograma: responde en cuanto el cursor entra o sale del icono
    EVENT_MANAGER:RegisterForUpdate("NWUIC_MarkHover", 0, HoverStep)
    HoverStep()
end

-- Con mando: etiqueta debajo de la casilla seleccionada (la llama
-- NWUI.Pad cada fotograma; solo cambia algo si cambió la selección).
Slot.padMarkCtrl = false
function Slot.PadMark(c)
    local kind = Shown(c) and c.markKind or nil
    if not kind then c = false end
    if c == Slot.padMarkCtrl and (not c or markTipOwner == c) then return end
    Slot.padMarkCtrl = c
    if c then
        Slot.ShowMarkTip(kind, c, TOP, BOTTOM, 0, 6, c)
    elseif not (hoverSlot and hoverSlot.tipShown) then
        -- sin casilla con marca: fuera (salvo que el ratón esté de verdad
        -- encima de un icono)
        Slot.HideMarkTip()
    end
end

-- nativeTooltip: el juego ya muestra su información emergente (botón seguro)
-- Objeto mirado: el cuadro de estadísticas lo compara con lo que llevas
local function Compare(c)
    if not NWUI.Equipment then return end
    local d = c and c.data
    if d and d.hasItem and d.bagId and d.slotIndex then
        NWUI.Equipment.CompareItem(d.bagId, d.slotIndex)
    else
        NWUI.Equipment.CompareItem(nil)
    end
end
Slot.Compare = Compare

function Slot.OnEnter(c, nativeTooltip)
    c.hl:SetHidden(false)
    Compare(c)
    if not nativeTooltip then Slot.ShowTooltip(c) end
    Slot.ClearNew(c)
    if not (NWUI.Pad and NWUI.Pad.active) then StartHover(c) end
end

-- nativeTooltip: la información emergente la quita el propio juego
function Slot.OnExit(c, nativeTooltip)
    c.hl:SetHidden(true)
    Compare(nil)
    if hoverSlot == c then StopHover() end
    if not nativeTooltip then Slot.HideTooltip() end
end

-- Clic izquierdo. 'handleDrop' = false cuando el juego ya se encarga de
-- soltar lo que lleva el cursor (botón seguro).
function Slot.LeftClick(c, handleDrop)
    local d = c.data
    if not d then return end
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
        if handleDrop then Slot.Drop(c) end
    elseif d.kind == "wheel" then
        if c.panel then
            c.panel.qsTarget = d.wheelSlot
            c.panel:Refresh()
        end
    elseif d.assignMode and not IsShiftKeyDown() then
        -- con la rueda del juego abierta: el clic levanta el objeto y luego se
        -- hace clic en la casilla de la rueda donde se quiere poner
        local INV = NWUI.Inventory
        if INV and INV.NativeWheelShowing and INV.NativeWheelShowing()
            and NWUI.Call("PickupInventoryItem", d.bagId, d.slotIndex)
            and GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then
            Slot.HideTooltip()
            return
        end
        Slot.AssignToTarget(c)
    elseif IsShiftKeyDown() and d.hasItem and d.kind ~= "quest" then
        LinkInChat(d)
    end
end

function Slot.DragStart(c, button)
    local d = c.data
    if not d or not d.hasItem or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    if GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then return end
    Slot.HideTooltip()
    if d.kind == "worn" then
        -- Levantar piezas equipadas es una función privada de ESO:
        -- se desequipa con doble clic o clic derecho > Desequipar.
        return
    elseif d.kind == "item" or d.kind == "bank" then
        NWUI.Call("PickupInventoryItem", d.bagId, d.slotIndex)
    end
end

function Slot.Wheel(c, delta)
    if c.panel and c.panel.ScrollBy then c.panel:ScrollBy(-delta * 90) end
end

-- ---------------------------------------------------------------------
-- Con teclado y ratón (PC) cada casilla lleva los botones de las plantillas
-- del juego, igual que NEW WORLD x ESO UI para PC. En consola esas plantillas no
-- existen: allí todo se hace con el mando (NWUI.Pad).
-- ---------------------------------------------------------------------
local KEYBOARD_TEMPLATES = not IsConsoleUI()

-- Botón seguro
-- Funciones como UseItem (abrir geodas, cofres, contenedores...) son
-- privadas: solo el código del propio juego puede llamarlas. Por eso cada
-- casilla de objeto lleva encima un botón creado con la plantilla nativa
-- del inventario: el clic derecho (menú) y el doble clic los ejecuta el
-- juego, igual que en su inventario, y "Usar" funciona.
-- ---------------------------------------------------------------------
local SECURE_KINDS = { item = true, bank = true, guild = true, craft = true }
-- Plantilla del juego solo con el comportamiento (sin gráficos):
-- esoui/ingame/inventory/inventoryslot.xml
local SECURE_TEMPLATE = "ZO_InventorySlotBehavior_Keyboard"

local function CreateSecureButton(c)
    local b = WM:CreateControlFromVirtual(NWUI.UID("NWUIC_SlotBtn"), c, SECURE_TEMPLATE)
    b:SetMouseOverTexture("")
    b:SetPressedMouseOverTexture("")

    b:ClearAnchors()
    b:SetAnchorFill(c)
    if b.SetDrawLevel then b:SetDrawLevel(20) end
    if b.EnableMouseButton then b:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true) end
    b:SetMouseEnabled(false)
    b:SetHidden(true)

    -- Lo visual y el arrastre siguen siendo nuestros. OnClicked y
    -- OnMouseDoubleClick se dejan con los manejadores del juego.
    -- Al pasar el ratón se llama también al manejador del juego
    -- (esoui/ingame/inventory/inventoryslot.lua): muestra su información
    -- emergente y pone en la barra de teclas de abajo las acciones del objeto
    -- (Usar / Abrir, Vista previa, Equipar, Depositar...), igual que en el
    -- inventario original.
    -- IMPORTANTE: no se reemplazan los manejadores de la plantilla; se añade
    -- uno con nombre propio. Si el addon llamara él mismo a
    -- ZO_InventorySlot_OnMouseEnter, las acciones de la barra de teclas se
    -- crearían desde código de addon y el juego bloquearía UseItem al pulsar E
    -- ("Attempt to access a private function 'UseItem'").
    b:SetHandler("OnMouseEnter", function() Slot.OnEnter(c, true) end, "NWInterfazPCConsole")
    b:SetHandler("OnMouseExit", function() Slot.OnExit(c, true) end, "NWInterfazPCConsole")
    b:SetHandler("OnMouseUp", function(_, button, upInside)
        if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
        -- En el arcón de artesanía el juego no gestiona soltar; lo hacemos nosotros.
        local d = c.data
        Slot.LeftClick(c, d and d.kind == "craft")
    end)
    -- Arrastrar: lo hace el propio juego (plantilla nativa), así el objeto se
    -- puede soltar en la rueda de objetos rápidos o en cualquier ventana del juego.
    b:SetHandler("OnReceiveDrag", function() Slot.Drop(c) end)
    b:SetHandler("OnMouseWheel", function(_, delta) Slot.Wheel(c, delta) end)
    return b
end

-- ---------------------------------------------------------------------
-- Casillas de la rueda: botón con la plantilla nativa de la rueda del juego
-- (ZO_AbilitySlot). Al soltar un objeto, el propio juego lo coloca
-- (PlaceInActionBar) y reemplaza el anterior; arrastrar desde la rueda
-- también funciona para mover objetos entre casillas.
-- ---------------------------------------------------------------------
-- Objeto con GetHotbarCategory() que esperan los manejadores nativos.
-- QUICKSLOT_KEYBOARD.wheel lo crea el juego la primera vez que se abre la
-- ventana de objetos rápidos (inicialización diferida en
-- esoui/ingame/quickslot/keyboard/quickslot_keyboard.lua); hasta entonces
-- basta un objeto equivalente.
local pendingWheel = { GetHotbarCategory = function() return WHEEL_CAT end }
local function WheelObject()
    return QUICKSLOT_KEYBOARD.wheel or pendingWheel
end

local function CreateWheelButton(c)
    -- plantilla del juego: esoui/ingame/actionbar/abilityslot.xml (hijo "Button")
    local ctl = WM:CreateControlFromVirtual(NWUI.UID("NWUIC_WheelSlot"), c, "ZO_AbilitySlot")
    local b = ctl:GetNamedChild("Button")
    ctl:ClearAnchors()
    ctl:SetAnchorFill(c)
    ctl:SetDrawLevel(20)
    b:SetMouseOverTexture("")
    -- lo visual y el clic izquierdo (elegir destino) siguen siendo nuestros;
    -- OnClicked / OnReceiveDrag / OnDragStart / menú: los del juego
    b:SetHandler("OnMouseEnter", function() Slot.OnEnter(c) end)
    b:SetHandler("OnMouseExit", function() Slot.OnExit(c) end)
    b:SetHandler("OnMouseUp", function(_, upInside, button)
        if upInside and button == MOUSE_BUTTON_INDEX_LEFT and GetCursorContentType() == MOUSE_CONTENT_EMPTY then
            local d = c.data
            if d and c.panel then
                c.panel.qsTarget = d.wheelSlot
                c.panel:Refresh()
            end
        end
    end)
    b:SetHandler("OnMouseDoubleClick", function() end)   -- sin vaciar por accidente
    b:SetHandler("OnMouseWheel", function(_, delta) Slot.Wheel(c, delta) end)
    ctl.button = b
    ctl:SetHidden(true)
    return ctl
end

local function SetupWheelButton(c, d)
    if not KEYBOARD_TEMPLATES then return end
    local isWheel = d.kind == "wheel" and d.wheelSlot ~= nil and WHEEL_CAT ~= nil
    local w = c.wheelBtn
    if not w then
        if not isWheel then return end
        w = CreateWheelButton(c)
        c.wheelBtn = w
    end
    w:SetHidden(not isWheel)
    w.button:SetMouseEnabled(isWheel)
    if isWheel then
        local b = w.button
        b.slotType = ABILITY_SLOT_TYPE_UTILITY or 2
        b.slotNum = d.wheelSlot
        b.hotbarCategory = WHEEL_CAT
        b.object = WheelObject()
    end
end

local function SetupSecureButton(c, d)
    local b = c.secure
    if not b then return end
    local on = (d.hasItem and SECURE_KINDS[d.kind] and d.slotType ~= nil and d.bagId ~= nil) and true or false
    b:SetMouseEnabled(on)
    b:SetHidden(not on)
    if not on then
        b.slotType, b.bagId, b.slotIndex, b.dataEntry, b.stackCount = nil, nil, nil, nil, 0
        return
    end
    b.slotType = d.slotType
    b.bagId = d.bagId
    b.slotIndex = d.slotIndex
    b.stackCount = d.stack or 0
    b.dataEntry = c.dataEntry
    ZO_Inventory_BindSlot(b, d.slotType, d.slotIndex, d.bagId)
end


-- ---------------------------------------------------------------------
-- Creación
-- ---------------------------------------------------------------------
function Slot.Create(parent)
    local c = WM:CreateControl(NWUI.UID("NWUIC_Slot"), parent, CT_CONTROL)
    c:SetMouseEnabled(true)
    local lw = NWUI.LinePx(1)
    c.border, c.bg = NWUI.FlatBox(c, C.slotEmpty, C.slotBorder, lw)
    -- Base oscura bajo el color de calidad: así el color puede ser translúcido
    -- sin que se vea el borde (que es un relleno) a través de él.
    c.base = NWUI.Tex(c, C.slotEmpty, 1)
    c.base:SetAnchor(TOPLEFT, c, TOPLEFT, lw, lw)
    c.base:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -lw, -lw)
    c.bg:SetDrawLevel(2)

    c.icon = NWUI.Tex(c, nil, 3)
    c.icon:SetAnchor(TOPLEFT, c, TOPLEFT, 3, 3)
    c.icon:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -3, -3)

    -- Barra de durabilidad (línea blanca plana, como en New World)
    c.dura = NWUI.Tex(c, {0.93, 0.93, 0.93, 0.95}, 4)
    c.dura:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, 3, -3)
    c.dura:SetHeight(2)
    c.dura:SetHidden(true)

    c.count = NWUI.Label(c, F.count, C.text, "")
    c.count:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -4, 0)

    c.lock = NWUI.Tex(c, nil, 5)
    c.lock:SetTexture(LOCK_ICON)
    c.lock:SetDimensions(16, 16)
    c.lock:SetAnchor(TOPRIGHT, c, TOPRIGHT, -2, 2)
    c.lock:SetHidden(true)

    -- marca de objeto nuevo: círculo blanco con "!" arriba a la izquierda
    c.newBadge = NWUI.Tex(c, nil, 7)
    c.newBadge:SetTexture(NEW_ICON)
    c.newBadge:SetDimensions(17, 17)
    c.newBadge:SetAnchor(TOPLEFT, c, TOPLEFT, 1, 1)
    c.newBadge:SetHidden(true)

    -- marca de "se puede aprender" / pieza sin vincular: filete interior,
    -- destello y el icono del juego abajo a la izquierda
    c.edge = {}
    for i = 1, 4 do
        c.edge[i] = NWUI.Tex(c, nil, 4)
        c.edge[i]:SetHidden(true)
    end
    local e = c.edge
    e[1]:SetAnchor(TOPLEFT, c, TOPLEFT, lw, lw)
    e[1]:SetAnchor(TOPRIGHT, c, TOPRIGHT, -lw, lw)
    e[1]:SetHeight(lw)
    e[2]:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, lw, -lw)
    e[2]:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -lw, -lw)
    e[2]:SetHeight(lw)
    e[3]:SetAnchor(TOPLEFT, c, TOPLEFT, lw, lw)
    e[3]:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, lw, -lw)
    e[3]:SetWidth(lw)
    e[4]:SetAnchor(TOPRIGHT, c, TOPRIGHT, -lw, lw)
    e[4]:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -lw, -lw)
    e[4]:SetWidth(lw)
    c.shine = NWUI.Tex(c, nil, 5)
    c.shine:SetTexture(SHINE_TEX)
    c.shine:SetBlendMode(TEX_BLEND_MODE_ADD)
    c.shine:SetAnchor(TOPLEFT, c, TOPLEFT, lw, lw)
    c.shine:SetAnchor(BOTTOMRIGHT, c, BOTTOMRIGHT, -lw, -lw)
    c.shine:SetHidden(true)
    c.mark = NWUI.Tex(c, nil, 7)
    c.mark:SetAnchor(BOTTOMLEFT, c, BOTTOMLEFT, 1, -5)
    c.mark:SetHidden(true)

    c.price = NWUI.Label(c, F.price, C.text, "")
    c.price:SetHidden(true)

    c.hl = NWUI.Tex(c, {1, 1, 1, 0.10}, 6)
    c.hl:SetAnchorFill(c)
    c.hl:SetHidden(true)

    c:SetHandler("OnMouseEnter", function(self) Slot.OnEnter(self) end)
    c:SetHandler("OnMouseExit", function(self) Slot.OnExit(self) end)
    c:SetHandler("OnMouseUp", function(self, button, upInside)
        if not upInside then return end
        local d = self.data
        if not d then return end
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            if d.kind == "wheel" then
                if d.hasItem and NWUI.Inventory then NWUI.Inventory.ClearQuickslot(d.wheelSlot) end
            elseif d.kind ~= "quest" and d.hasItem then
                Slot.ShowMenu(self)
            end
        elseif button == MOUSE_BUTTON_INDEX_LEFT then
            Slot.LeftClick(self, true)
        end
    end)
    c:SetHandler("OnMouseDoubleClick", function(self, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then Slot.PrimaryAction(self) end
    end)
    c:SetHandler("OnDragStart", function(self, button) Slot.DragStart(self, button) end)
    c:SetHandler("OnReceiveDrag", function(self) Slot.Drop(self) end)
    c:SetHandler("OnMouseWheel", function(self, delta) Slot.Wheel(self, delta) end)

    Slot.all[#Slot.all + 1] = c
    if KEYBOARD_TEMPLATES then c.secure = CreateSecureButton(c) end
    return c
end

-- ---------------------------------------------------------------------
-- Rellenar una casilla con datos
-- ---------------------------------------------------------------------
function Slot.Setup(c, d)
    c.data = d
    local w = c:GetWidth()
    if d.hasItem then
        local q = NWUI.QUALITY[d.quality or 1] or NWUI.QUALITY[1]
        -- Fondo de calidad translúcido (mismo color, menos sólido)
        local a = ((NWUI.sv and NWUI.sv.inv and NWUI.sv.inv.slotBgAlpha) or 35) / 100
        c.bg:SetColor(q[1], q[2], q[3], a)
        local r, g, b = Brighten(q, 1.5)
        c.border:SetColor(r, g, b, math.min(1, a + 0.45))
        c.icon:SetTexture(d.icon)
        c.icon:SetHidden(false)
        if d.meets == false then c.icon:SetColor(1, 0.45, 0.45, 1) else c.icon:SetColor(1, 1, 1, 1) end
        c.icon:SetAlpha(d.junk and 0.5 or 1)
        c.count:SetText((d.stack and d.stack > 1) and tostring(d.stack) or "")
        if d.condition then
            local pct = zo_clamp(d.condition / 100, 0, 1)
            c.dura:SetHidden(false)
            c.dura:SetWidth(math.max(1, (w - 6) * pct))
            if d.condition < 25 then NWUI.SetColor(c.dura, C.danger) else c.dura:SetColor(0.93, 0.93, 0.93, 0.95) end
        else
            c.dura:SetHidden(true)
        end
        c.lock:SetHidden(not d.locked)
        c.newBadge:SetHidden(not d.isNew)
        NWUI.Pulse(c.newBadge, d.isNew == true)
    else
        c.newBadge:SetHidden(true)
        NWUI.Pulse(c.newBadge, false)
        NWUI.SetColor(c.bg, C.slotEmpty)
        NWUI.SetColor(c.border, C.slotBorder)
        if d.emptyIcon then
            c.icon:SetTexture(d.emptyIcon)
            c.icon:SetHidden(false)
            c.icon:SetColor(1, 1, 1, 1)
            c.icon:SetAlpha(0.28)
        else
            c.icon:SetHidden(true)
        end
        c.count:SetText("")
        c.dura:SetHidden(true)
        c.lock:SetHidden(true)
    end

    -- Datos que usa el menú contextual nativo del juego
    c.stackCount = d.stack or 0
    c.dataEntry = { data = {
        bagId = d.bagId, slotIndex = d.slotIndex, stackCount = d.stack or 0,
        isJunk = d.junk, locked = d.locked, meetsUsageRequirement = d.meets ~= false,
        itemType = d.itemType, equipType = d.equipType, quality = d.quality,
        displayQuality = d.quality, name = d.name, iconFile = d.icon,
    } }
    Slot.SetMark(c, Slot.MarkOf(d))
    if d.slotType then ZO_Inventory_BindSlot(c, d.slotType, d.slotIndex, d.bagId) end
    SetupSecureButton(c, d)
    SetupWheelButton(c, d)

    NWUI.Price.Apply(c, d)
end
