local namespace = "AlinayanTinyItemNotes"
local dialogId = "ALINAYAN_TINY_ITEM_NOTES_EDITOR"
local limit = 120
local translations = {
    en = {
        add = "Add note", edit = "Edit note", note = "My note",
        save = "Save", cancel = "Cancel", remove = "Delete", back = "Back",
        confirm = "Delete this note?",
        stackTitle = "Note",
        stackConfirm = "Remove the note from this stack only?",
        conflict = "TIN: No compatible stacks to combine.",
        changed = "TIN: The item has changed. Reopen the menu on the item you want.",
    },
    ru = {
        add = "Добавить заметку", edit = "Изменить заметку", note = "Моя заметка",
        save = "Сохранить", cancel = "Отмена", remove = "Удалить", back = "Назад",
        confirm = "Удалить заметку?",
        stackTitle = "Заметка",
        stackConfirm = "Удалить заметку только у этой стопки?",
        conflict = "TIN: Нет совместимых стопок для объединения.",
        changed = "TIN: Предмет изменился. Открой меню нужной вещи заново.",
    },
    de = {
        add = "Notiz hinzufügen", edit = "Notiz bearbeiten", note = "Meine Notiz",
        save = "Speichern", cancel = "Abbrechen", remove = "Löschen", back = "Zurück",
        confirm = "Diese Notiz löschen?",
        stackTitle = "Notiz",
        stackConfirm = "Die Notiz nur für diesen Stapel löschen?",
        conflict = "TIN: Keine passenden Stapel zum Zusammenführen.",
        changed = "TIN: Der Gegenstand hat sich geändert. Öffne das Menü des gewünschten Gegenstands erneut.",
    },
    fr = {
        add = "Ajouter une note", edit = "Modifier la note", note = "Ma note",
        save = "Enregistrer", cancel = "Annuler", remove = "Supprimer", back = "Retour",
        confirm = "Supprimer cette note ?",
        stackTitle = "Note",
        stackConfirm = "Supprimer la note de cette pile uniquement ?",
        conflict = "TIN : Aucune pile compatible à regrouper.",
        changed = "TIN : L'objet a changé. Rouvrez le menu de l'objet souhaité.",
    },
    es = {
        add = "Añadir nota", edit = "Editar nota", note = "Mi nota",
        save = "Guardar", cancel = "Cancelar", remove = "Eliminar", back = "Volver",
        confirm = "¿Eliminar esta nota?",
        stackTitle = "Nota",
        stackConfirm = "¿Eliminar la nota solo de este montón?",
        conflict = "TIN: No hay montones que se puedan apilar juntos.",
        changed = "TIN: El objeto ha cambiado. Vuelve a abrir el menú del objeto deseado.",
    },
    jp = {
        add = "メモを追加", edit = "メモを編集", note = "自分のメモ",
        save = "保存", cancel = "キャンセル", remove = "削除", back = "戻る",
        confirm = "このメモを削除しますか？",
        stackTitle = "メモ",
        stackConfirm = "この束のメモだけを削除しますか？",
        conflict = "TIN: 束ねられるアイテムがありません。",
        changed = "TIN: アイテムが変わりました。目的のアイテムのメニューを開き直してください。",
    },
    zh = {
        add = "添加备注", edit = "编辑备注", note = "我的备注",
        save = "保存", cancel = "取消", remove = "删除", back = "返回",
        confirm = "删除此备注？",
        stackTitle = "备注",
        stackConfirm = "仅删除这组堆叠物品的备注？",
        conflict = "TIN: 没有可合并的物品堆叠。",
        changed = "TIN: 物品已发生变化。请重新打开目标物品的菜单。",
    },
}

-- ESO advertises jp and zh. Accept common aliases from language packs.
local localeAliases = {ja = "jp", cn = "zh", zhcn = "zh", ["zh-cn"] = "zh", zh_cn = "zh"}
local strings, notes, editor, noteTexture
local rows = setmetatable({}, { __mode = "k" })

-- Texture paths are relative to AddOns, including any parent of the manifest folder.
local function resolveTexture(addOnName)
    local manager = GetAddOnManager()
    for index = 1, manager:GetNumAddOns() do
        if manager:GetAddOnInfo(index) == addOnName then
            local root = manager:GetAddOnRootDirectoryPath(index):gsub("\\", "/"):gsub("/+$", "")
            local _, prefixEnd = root:lower():find("^user:/addons/")
            if prefixEnd and #root > prefixEnd then
                return root:sub(prefixEnd + 1) .. "/art/note.dds"
            end
            break
        end
    end
    return addOnName .. "/art/note.dds"
end

-- The type signature guards against slot reuse. It never stores a note.
local function stackKey(bag, slot)
    local id = GetItemId(bag, slot)
    if not id or id <= 0 then return end
    local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
    if not link or link == "" then return end
    local kind = GetItemLinkItemType(link)
    local effects = 0
    if kind == ITEMTYPE_POTION or kind == ITEMTYPE_POISON then
        -- API 101051: packed alchemy effects occupy item data field 21.
        local packed = select(21, ZO_LinkHandler_ParseLinkData(link))
        effects = tonumber(packed)
        if not effects then return end
    end
    return string.format("stack:%d:%d:%d:%d:%d", id, GetItemLinkRequiredLevel(link),
        GetItemLinkRequiredChampionPoints(link), GetItemLinkDisplayQuality(link), effects)
end

local function itemKey(bag, slot)
    if bag ~= BAG_BACKPACK and bag ~= BAG_BANK and bag ~= BAG_SUBSCRIBER_BANK then return end
    if type(slot) ~= "number" or slot < 0 then return end
    local count, maximum = GetSlotStackSize(bag, slot)
    if not count or not maximum or count < 1 or count > maximum then return end
    local uid = GetItemUniqueId(bag, slot)
    local id = uid and Id64ToString(uid)
    if id == "" or id == "0" then id = nil end
    if maximum == 1 then return id end
    local key = stackKey(bag, slot)
    if key then return key, id and ("single:" .. id .. ":" .. key) end
end

local function noteFor(key, individual)
    if individual then return notes[individual] end
    if key and key:sub(1,6) ~= "stack:" then return notes[key] end
end

-- Keep player text out of ESO's link, texture and color markup.
local function plain(s)
    return (s:gsub("|", "｜"):gsub("[%z\1-\9\11-\31\127]", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function length(s)
    local _, count = s:gsub("[^\128-\191]", "")
    return count
end

local function paint(row, state)
    local hasNote = state.key and noteFor(state.key, state.individual)
    if hasNote then
        local name = row:GetNamedChild("Name")
        local button = row:GetNamedChild("Button")
        -- Hover animates the button edge. Measure the unscaled layout instead.
        if not name or not button or name:GetLeft() - button:GetCenter() - button:GetWidth() * 0.5 < 18 then
            hasNote = false
        elseif not state.mark then
            local mark = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
            mark:SetTexture(noteTexture)
            mark:SetDrawLayer(DL_OVERLAY)
            mark:SetDimensions(16, 20)
            mark:SetAnchor(RIGHT, name, LEFT, -2, 0)
            mark:SetMouseEnabled(false)
            state.mark = mark
        end
    end
    if state.mark then state.mark:SetHidden(not hasNote) end
end

local function bindRow(row, data)
    local state = rows[row]
    local list = data.inventory and data.inventory.listView
    if list ~= ZO_PlayerInventoryList and list ~= ZO_PlayerBankBackpack then
        if state then
            state.key, state.individual = nil, nil
            paint(row, state)
        end
        return
    end
    if not state then
        state = {}
        rows[row] = state
    end
    state.key, state.individual = itemKey(data.bagId, data.slotIndex)
    paint(row, state)
end

-- The context menu can receive the slot button or its list row.
local function resolve(control)
    if not control or IsInGamepadPreferredMode() then return end
    local button, row = ZO_InventorySlot_GetInventorySlotComponents(control)
    local state = rows[row]
    if not state or not state.key or not button then return end
    local bag, slot = ZO_Inventory_GetBagAndIndex(button)
    local key, individual = itemKey(bag, slot)
    if key == state.key and individual == state.individual then
        return key, bag, slot, individual
    end
end

local function appendNote(control)
    if control.isBuildingTooltip or ItemTooltip:IsHidden() then return end
    local key, _, _, individual = resolve(control)
    local note = key and noteFor(key, individual)
    if not note then return end
    -- Limit explicit line breaks in the tooltip while keeping the full note in the editor.
    local _, breaks = note:gsub("\n", "")
    if breaks > 2 then note = note:gsub("%s*\n%s*", " ") end
    ItemTooltip:AddVerticalPadding(8)
    ItemTooltip:AddLine(strings.note, "ZoFontGameBold", 0.83, 0.76, 0.61, CENTER, MODIFY_TEXT_TYPE_UPPERCASE, TEXT_ALIGN_CENTER, true)
    ItemTooltip:AddLine(note, "ZoFontGame", 1, 1, 1, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
end

local function isCurrent(data)
    local key, individual = itemKey(data.bag, data.slot)
    return key == data.key and individual == data.individual and noteFor(key, individual) == data.original
end

-- Never apply a legacy type-wide note to another UID, including new loot.
local tracked, pending = {}, {}
local function put(key, individual, value)
    local index = individual or key
    if individual then
        local delta = (value and 1 or 0) - (notes[index] and 1 or 0)
        local n = (tracked[key] or 0) + delta
        tracked[key] = n > 0 and n or nil
    end
    notes[index] = value
    for row, state in pairs(rows) do
        if state.key == key and state.individual == individual then paint(row, state) end
    end
end

local function loadNotes(saved)
    notes = saved.notes
    for index, value in pairs(notes) do
        local key = index:match("^single:%d+:(stack:.*)$")
        if index:sub(1,6) == "stack:" then
            -- A previous version did not record which stack owned this text.
            saved.retiredDefaults = saved.retiredDefaults or {}
            saved.retiredDefaults[index] = value
            notes[index] = nil
        elseif key then
            if value == "" then notes[index] = nil
            else tracked[key] = (tracked[key] or 0) + 1 end
        end
    end
end

local function commit(dialog, value)
    local data = dialog.data
    if not isCurrent(data) then d(strings.changed) return end
    if data.individual then
        for i = #pending, 1, -1 do
            if pending[i].id == data.individual then table.remove(pending, i) end
        end
    end
    put(data.key, data.individual, value)
end

-- Observe a confirmed split or a whole-stack transfer to an empty slot.
-- Never infer a split from an unrelated pickup of the same item.
local function reconcile(_, bag, slot)
    if #pending == 0 then return end
    local now = GetFrameTimeMilliseconds()
    for i = #pending, 1, -1 do
        local p = pending[i]
        if now > p.expires or notes[p.id] ~= p.text then
            table.remove(pending, i)
        elseif not bag or (bag == p.bag and slot == p.slot) or (bag == p.dest and slot == p.target) then
            local fromKey, fromId = itemKey(p.bag, p.slot)
            local key, id = itemKey(p.dest, p.target)
            local remaining = GetSlotStackSize(p.bag, p.slot)
            local arrived = GetSlotStackSize(p.dest, p.target)
            local sourceOK = (p.left == 0 and not HasItemInSlot(p.bag, p.slot)) or
                (p.left > 0 and fromKey == p.key and fromId and remaining == p.left
                    and (fromId == p.id or id == p.id))
            if sourceOK and key == p.key and id and arrived == p.amount then
                table.remove(pending, i)
                local copy = id
                if p.left > 0 and id == p.id then copy = fromId end
                if copy ~= p.id and not notes[copy] then
                    put(key, copy, p.text)
                    if p.left == 0 then put(key, p.id, nil) end
                end
            elseif (id and (key ~= p.key or arrived ~= p.amount)) or
                   (fromId and fromId ~= p.id and (p.left == 0 or fromKey ~= p.key)) then
                table.remove(pending, i)
            end
        end
    end
end

local function expect(p)
    reconcile()
    p.expires = GetFrameTimeMilliseconds() + 4000
    pending[#pending+1] = p
end

local split
local function startSplit(control)
    split = nil
    if IsInGamepadPreferredMode() or ZO_StackSplit:IsHidden() or ZO_StackSplit.slotControl ~= control then return end
    local bag, slot = ZO_Inventory_GetBagAndIndex(control)
    local key, id = itemKey(bag, slot)
    if not id or not notes[id] then return end
    local dest = bag
    local target = FindFirstEmptySlotInBag(dest)
    if not target and IsESOPlusSubscriber() and (bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK) then
        dest = bag == BAG_BANK and BAG_SUBSCRIBER_BANK or BAG_BANK
        target = FindFirstEmptySlotInBag(dest)
    end
    if target then
        split = {bag=bag,slot=slot,key=key,id=id,text=notes[id],dest=dest,target=target,
                 total=GetSlotStackSize(bag,slot),control=control}
    end
end

local function finishSplit(bag)
    local p = split
    split = nil
    if not p or bag ~= p.bag or ZO_StackSplit.slotControl ~= p.control or notes[p.id] ~= p.text then return end
    p.amount = ZO_StackSplit.spinner:GetValue()
    p.left = p.total - p.amount
    if p.amount > 0 and p.left > 0 then
        expect(p)
        reconcile()
    end
end

local function createEditor()
    local wm = WINDOW_MANAGER
    local dialog = wm:CreateControlFromVirtual(namespace .. "Dialog", GuiRoot, "ZO_CustomDialogBase")
    dialog:SetResizeToFitDescendents(false)
    dialog:SetDimensions(444, 346)

    local function label(y, height)
        local field = wm:CreateControl(nil, dialog, CT_LABEL)
        field:SetFont("ZoFontGame")
        field:SetAnchor(TOPLEFT, dialog, TOPLEFT, 24, y)
        field:SetDimensions(396, height)
        field:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        field:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        return field
    end
    local item = label(57, 48)
    item:SetColor(0.9, 0.81, 0.65, 1)
    local prompt = label(108, 146)
    local counter = label(254, 26)
    counter:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local box = wm:CreateControl(nil, dialog, CT_TEXTURE)
    box:SetAnchor(TOPLEFT, dialog, TOPLEFT, 24, 110)
    box:SetDimensions(396, 142)
    box:SetColor(0.30, 0.30, 0.30, 0.85)
    box:SetMouseEnabled(true)
    local input = wm:CreateControl(nil, dialog, CT_EDITBOX)
    input:SetAnchor(TOPLEFT, box, TOPLEFT, 9, 8)
    input:SetDimensions(378, 126)
    input:SetFont("ZoFontGame")
    input:SetColor(1, 1, 1, 1)
    input:SetAllowMarkupType(ALLOW_MARKUP_TYPE_NONE)
    input:SetMultiLine(true)
    input:SetNewLineEnabled(true)
    input:SetMaxInputChars(limit)
    input:SetSelectAllOnFocus(false)
    input:SetDrawLayer(DL_OVERLAY)
    input:SetMouseEnabled(true)

    -- A raw CT_EDITBOX lacks the focus handler of ZO_DefaultEditMultiLine.
    -- Let ESO place the caret and handle selection after a direct click.
    input:SetHandler("OnMouseDown", function(control, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and not control:HasFocus() then
            control:TakeFocus()
        end
    end)

    -- Only the exposed padding and the Back button restore the last caret.
    local caret
    input:SetHandler("OnFocusLost", function(control)
        caret = control:GetCursorPosition()
    end)
    local function resumeEditing()
        if input:IsHidden() or input:HasFocus() then return end
        input:TakeFocus()
        if caret and input:HasFocus() then
            input:ClearSelection()
            input:SetCursorPosition(caret)
        end
    end
    box:SetHandler("OnMouseUp", function(_, button, inside)
        if inside and button == MOUSE_BUTTON_INDEX_LEFT then resumeEditing() end
    end)

    local save = wm:CreateControlFromVirtual(namespace .. "Save", dialog, "ZO_DialogButton")
    local cancel = wm:CreateControlFromVirtual(namespace .. "Cancel", dialog, "ZO_DialogButton")
    local remove = wm:CreateControlFromVirtual(namespace .. "Remove", dialog, "ZO_DefaultButton")
    save:SetAnchor(BOTTOMRIGHT, dialog, BOTTOMRIGHT, -24, -23)
    cancel:SetAnchor(RIGHT, save, LEFT, -20, 0)
    remove:SetDimensions(112, 30)
    remove:SetAnchor(BOTTOMLEFT, dialog, BOTTOMLEFT, 20, -22)
    remove:SetText(strings.remove)

    local function valid()
        local value = input:GetText()
        return plain(value) ~= "" and length(value) <= limit
    end

    local function update()
        counter:SetText(string.format("%d / %d", length(input:GetText()), limit))
        ZO_Dialogs_UpdateButtonVisibilityAndEnabledState(dialog)
    end

    local function confirm(active)
        dialog.data.confirming = active
        if active then input:LoseFocus() end
        input:SetHidden(active)
        box:SetHidden(active)
        prompt:SetHidden(not active)
        counter:SetHidden(active)
        remove:SetHidden(active or not dialog.data.original)
        if active then
            local question = dialog.data.shared and strings.stackConfirm or strings.confirm
            prompt:SetText(question .. "\n\n" .. dialog.data.original:gsub("%s+", " "))
        end
        ZO_Dialogs_RefreshButtonTexts(dialog)
        update()
    end

    remove:SetHandler("OnClicked", function() confirm(true) end)
    input:SetHandler("OnTextChanged", update)
    input:SetHandler("OnEscape", function() ZO_Dialogs_ReleaseDialog(dialog) end)

    ZO_Dialogs_RegisterCustomDialog(dialogId, {
        customControl = dialog,
        title = { text = function(dlg)
            if dlg.data.shared then return strings.stackTitle end
            return dlg.data.original and strings.edit or strings.add
        end },
        setup = function(_, data)
            caret = nil
            item:SetText(zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(data.bag, data.slot)))
            input:SetText(data.original or "")
            confirm(false)
        end,
        finishedCallback = function()
            input:LoseFocus()
        end,
        buttons = {
            {
                control = save,
                text = function(dlg) return dlg.data.confirming and strings.remove or strings.save end,
                enabled = function(dlg) return dlg.data.confirming or valid() end,
                callback = function(dlg)
                    if dlg.data.confirming then
                        commit(dlg, nil)
                    elseif valid() then
                        commit(dlg, plain(input:GetText()))
                    end
                end,
            },
            {
                control = cancel,
                text = function(dlg) return dlg.data.confirming and strings.back or strings.cancel end,
                noReleaseOnClick = true,
                callback = function(dlg)
                    if dlg.data.confirming then
                        confirm(false)
                        resumeEditing()
                    else
                        ZO_Dialogs_ReleaseDialogOnButtonPress(dlg)
                    end
                end,
            },
        },
    })
    return input
end

local function menu(control, actions)
    local key, bag, slot, individual = resolve(control)
    if not key then return end
    local shared = key:sub(1, 6) == "stack:"
    -- No UID means there is no safe target for a stack note.
    if shared and not individual then return end
    local data = {key = key, bag = bag, slot = slot, original = noteFor(key, individual),
        shared = shared, individual = individual}
    local action = data.original and SI_ALINAYAN_TINY_ITEM_NOTES_EDIT or SI_ALINAYAN_TINY_ITEM_NOTES_ADD
    actions:AddCustomSlotAction(action, function()
        if resolve(control) ~= key or not isCurrent(data) then
            d(strings.changed)
            return
        end
        if not editor then editor = createEditor() end
        if ZO_Dialogs_ShowDialog(dialogId, data) then editor:TakeFocus() end
    end, "")
end

-- The standard keyboard transfer uses PlaceInTransfer, which chooses its own
-- destination. Only handle explicit transfers of stack types tracked by TIN.
local function personalBankOpen()
    return not IsInGamepadPreferredMode() and IsBankOpen() and GetBankingBag() == BAG_BANK
end

local function requestMove(bag, slot, dest, target, count)
    if IsProtectedFunction("RequestMoveItem") then
        return CallSecureProtected("RequestMoveItem", bag, slot, dest, target, count)
    end
    RequestMoveItem(bag, slot, dest, target, count)
    return true
end

-- StackBag cannot skip a conflicting stack. On a conflict use one explicit
-- move per press, preferring a pair in the affected item family.
local guarded = setmetatable({}, {__mode="k"})
local function collectStacks(bag, plan)
    for slot = 0, GetBagSize(bag) - 1 do
        local n, maximum = GetSlotStackSize(bag, slot)
        if n and n > 0 and n < maximum then
            local key, id = itemKey(bag, slot)
            if key then
                local group = key .. (IsItemStolen(bag,slot) and ":stolen" or ":clean")
                    .. (IsItemBound(bag,slot) and ":bound" or ":free")
                local text = id and notes[id] or ""
                local family = plan.groups[group]
                if not family then
                    family = {first=text, matches={}}
                    plan.groups[group] = family
                elseif family.first ~= text or not id and tracked[key] then
                    family.conflict = true
                    plan.conflict = true
                end
                local instance = GetItemInstanceId(bag, slot)
                local _, _, _, _, locked = GetItemInfo(bag, slot)
                if id and instance and not locked then
                    local match = tostring(instance) .. ":" .. maximum .. ":" .. text
                    local pair = family.matches[match]
                    local item = {bag=bag,slot=slot,n=n}
                    if not pair then
                        pair = {family=family,large=item,max=maximum}
                        family.matches[match] = pair
                    else
                        if not pair.small then plan.pairs[#plan.pairs+1] = pair end
                        if n > pair.large.n then
                            pair.small = pair.small or pair.large
                            pair.large = item
                        elseif not pair.small or n < pair.small.n then
                            pair.small = item
                        end
                    end
                end
            end
        end
    end
end

local function stackCompatible(bag)
    if IsInGamepadPreferredMode() or not next(tracked) then return end
    local plan = {groups={},pairs={}}
    collectStacks(bag, plan)
    if bag == BAG_BANK and IsESOPlusSubscriber() then
        collectStacks(BAG_SUBSCRIBER_BANK, plan)
    end
    if not plan.conflict then return end
    if not WINDOW_MANAGER:IsHandlingHardwareEvent() or IsUnitDead("player")
        or GetCursorContentType() ~= MOUSE_CONTENT_EMPTY then return true end
    local best, score
    for _, pair in ipairs(plan.pairs) do
        local rank = (pair.family.conflict and 2 or 0) +
            (pair.small.n + pair.large.n <= pair.max and 1 or 0)
        if not score or score < rank then best, score = pair, rank end
    end
    if best then
        local src, dst = best.small, best.large
        requestMove(src.bag, src.slot, dst.bag, dst.slot, math.min(src.n, best.max - dst.n))
    else
        d(strings.conflict)
    end
    return true
end

local function guardGroup(group, bag)
    if not group or guarded[group] then return end
    for _, action in ipairs(group) do
        if action.keybind == "UI_SHORTCUT_QUINARY" and action.name == GetString(SI_ITEM_ACTION_STACK_ALL)
            and type(action.callback) == "function" and not guarded[action] then
            guarded[action] = true
            ZO_PreHook(action, "callback", function() return stackCompatible(bag) end)
        end
    end
    guarded[group] = true
end

local function guardBackpack()
    if INVENTORY_MENU_BAR and INVENTORY_MENU_BAR.modeBar then
        guardGroup(INVENTORY_MENU_BAR.modeBar:GetActiveKeybind(), BAG_BACKPACK)
    end
end

-- The client may still report a just-requested slot as empty on a second click.
-- Reservations expire without timers and never trigger another transfer.
local reserved = { [BAG_BACKPACK] = {}, [BAG_BANK] = {}, [BAG_SUBSCRIBER_BANK] = {} }
local function emptySlot(bag)
    local first = FindFirstEmptySlotInBag(bag)
    if not first then return end
    local now = GetFrameTimeMilliseconds()
    for slot = first, GetBagSize(bag) - 1 do
        if not HasItemInSlot(bag, slot) and (reserved[bag][slot] or 0) <= now then
            return slot
        end
    end
end

local function freeBankSlot()
    local slot = emptySlot(BAG_BANK)
    if slot ~= nil then return BAG_BANK, slot end
    if IsESOPlusSubscriber() then
        slot = emptySlot(BAG_SUBSCRIBER_BANK)
        if slot ~= nil then return BAG_SUBSCRIBER_BANK, slot end
    end
end

-- Only inspect candidate stacks when the player actually invokes a bank action.
local function matchingSlot(bag, from, source, count, key, text)
    local id = GetItemId(from, source)
    local instance = GetItemInstanceId(from, source)
    if not instance then return end
    for slot = 0, GetBagSize(bag) - 1 do
        if GetItemId(bag, slot) == id and GetItemInstanceId(bag, slot) == instance then
            local used, capacity = GetSlotStackSize(bag, slot)
            if used > 0 and used + count <= capacity and
                IsItemBound(bag, slot) == IsItemBound(from, source) then
                local otherKey, otherId = itemKey(bag, slot)
                if otherKey == key and otherId and noteFor(key, otherId) == text then
                    return slot
                end
            end
        end
    end
end

local function transferAction(actions, actionId, original, actionType, visible, options)
    local deposit = actionId == SI_ITEM_ACTION_BANK_DEPOSIT
    if not deposit and actionId ~= SI_ITEM_ACTION_BANK_WITHDRAW then return end
    if actionType ~= "primary" or not personalBankOpen() then return end
    local control = actions.m_inventorySlot
    if not control then return end
    local bag, slot = ZO_Inventory_GetBagAndIndex(control)
    if deposit and bag ~= BAG_BACKPACK then return end
    if not deposit and bag ~= BAG_BANK and bag ~= BAG_SUBSCRIBER_BANK then return end
    if not slot or IsItemStolen(bag, slot) then return end
    local count, maximum = GetSlotStackSize(bag, slot)
    if not maximum or maximum <= 1 or count < 1 then return end
    local key, individual = itemKey(bag, slot)
    if not individual or not tracked[key] then return end
    local primary = deposit and BAG_BANK or BAG_BACKPACK
    if not FindFirstEmptySlotInBag(primary) and
        not (deposit and IsESOPlusSubscriber() and FindFirstEmptySlotInBag(BAG_SUBSCRIBER_BANK)) then return end

    local function transfer()
        if not personalBankOpen() or not WINDOW_MANAGER:IsHandlingHardwareEvent()
            or GetCursorContentType() ~= MOUSE_CONTENT_EMPTY or IsUnitDead("player") then return end
        local currentKey, currentId = itemKey(bag, slot)
        local currentBag, currentSlot = ZO_Inventory_GetBagAndIndex(control)
        if currentBag ~= bag or currentSlot ~= slot or currentKey ~= key or currentId ~= individual
            or GetSlotStackSize(bag, slot) ~= count or IsItemStolen(bag, slot) then
            d(strings.changed)
            return
        end
        local text = notes[individual]
        local dest = primary
        local target = matchingSlot(dest, bag, slot, count, key, text)
        if not target and deposit and IsESOPlusSubscriber() then
            dest = BAG_SUBSCRIBER_BANK
            target = matchingSlot(dest, bag, slot, count, key, text)
        end
        local request
        if not target then
            if deposit then dest, target = freeBankSlot()
            else dest, target = BAG_BACKPACK, emptySlot(BAG_BACKPACK) end
            if not target then return original() end
            reserved[dest][target] = GetFrameTimeMilliseconds() + 1500
            if text then
                request = {bag=bag,slot=slot,key=key,id=individual,text=text,dest=dest,target=target,
                           left=0,amount=count}
                expect(request)
            end
        end
        local ok = requestMove(bag, slot, dest, target, count)
        if not ok and request then request.expires = 0 end
    end
    local action = deposit and SI_ALINAYAN_TINY_ITEM_NOTES_DEPOSIT or SI_ALINAYAN_TINY_ITEM_NOTES_WITHDRAW
    actions:AddSlotAction(action, transfer, actionType, visible, options)
    return true
end

local function loaded(_, name)
    if name ~= "TIN" then return end
    EVENT_MANAGER:UnregisterForEvent(namespace, EVENT_ADD_ON_LOADED)
    noteTexture = resolveTexture(name)
    local language = GetCVar("language.2"):lower()
    local locale = translations[localeAliases[language] or language] or translations.en
    strings = {}
    for key, value in pairs(translations.en) do
        strings[key] = locale[key] or value
    end
    loadNotes(ZO_SavedVars:NewAccountWide("AlinayanTinyItemNotesSavedVariables", 1, nil, {notes = {}}, GetWorldName()))
    ZO_CreateStringId("SI_ALINAYAN_TINY_ITEM_NOTES_ADD", strings.add .. " (TIN)")
    ZO_CreateStringId("SI_ALINAYAN_TINY_ITEM_NOTES_EDIT", strings.edit .. " (TIN)")
    ZO_CreateStringId("SI_ALINAYAN_TINY_ITEM_NOTES_DEPOSIT", GetString(SI_ITEM_ACTION_BANK_DEPOSIT))
    ZO_CreateStringId("SI_ALINAYAN_TINY_ITEM_NOTES_WITHDRAW", GetString(SI_ITEM_ACTION_BANK_WITHDRAW))
    ZO_PreHook(ZO_InventorySlotActions, "AddSlotAction", transferAction)
    guardGroup(PLAYER_INVENTORY.bankWithdrawTabKeybindButtonGroup, BAG_BANK)
    guardGroup(PLAYER_INVENTORY.bankDepositTabKeybindButtonGroup, BAG_BACKPACK)
    guardBackpack()
    INVENTORY_FRAGMENT:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_FRAGMENT_SHOWING or state == SCENE_FRAGMENT_SHOWN then guardBackpack() end
    end)
    SecurePostHook("ZO_StackSplit_SplitItem", startSplit)
    SecurePostHook("ZO_InventoryLandingArea_DropCursorInBag", finishSplit)
    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        local token = namespace .. "Updates" .. bag
        EVENT_MANAGER:RegisterForEvent(token, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, reconcile)
        EVENT_MANAGER:AddFilterForEvent(token, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bag)
    end
    EVENT_MANAGER:RegisterForEvent(namespace, EVENT_INVENTORY_FULL_UPDATE, function()
        if #pending > 0 then reconcile() end
    end)
    LibCustomMenu:RegisterContextMenu(menu, LibCustomMenu.CATEGORY_LATE)
    SecurePostHook("ZO_UpdateStatusControlIcons", bindRow)
    SecurePostHook("ZO_InventorySlot_OnMouseEnter", appendNote)
end

EVENT_MANAGER:RegisterForEvent(namespace, EVENT_ADD_ON_LOADED, loaded)
