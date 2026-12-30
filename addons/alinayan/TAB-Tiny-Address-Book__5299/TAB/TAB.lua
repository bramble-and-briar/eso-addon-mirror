-- TAB - Tiny Address Book | alinayan | 1.0.1
local NS = "AlinayanTinyAddressBook"
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local en = {
    search="Search @UserID or note",
    none="No results",
    saved="Saved note",
    draft="New note",
    keep="Keep original",
    changes="Save changes",
    tooLong="Maximum 160 characters",
    title="Address Book", add="+ Add contact", edit="Edit contact", remove="Delete contact",
    user="@UserID", note="Note (optional)", save="Save", cancel="Cancel", close="Close",
    delete="Delete", replace="Replace", change="Replace recipient?", empty="No contacts yet",
    invalid="Enter an @UserID, not a character name.", duplicate="This @UserID is already in the book.",
    exists="Existing contact — edit the saved note.", badNote="Remove | from the note.",
}
local locales = {
    ru = {
        search="Поиск по @UserID или заметке",
        none="Ничего не найдено",
        saved="Сохранённая заметка",
        draft="Новая заметка",
        keep="Оставить старую",
        changes="Сохранить изменения",
        tooLong="Максимум 160 символов",
        title="Адресная книга", add="+ Добавить контакт", edit="Изменить контакт", remove="Удалить контакт",
        user="@UserID", note="Заметка (необязательно)", save="Сохранить", cancel="Отмена", close="Закрыть",
        delete="Удалить", replace="Заменить", change="Заменить получателя?", empty="Пока нет контактов",
        invalid="Введите @UserID вместо имени персонажа.", duplicate="Этот @UserID уже есть в книге.",
        exists="Контакт уже есть. Можно изменить заметку.", badNote="Уберите знак | из заметки.",
    },
    de = {
        search="@UserID oder Notiz suchen",
        none="Keine Treffer",
        saved="Gespeicherte Notiz",
        draft="Neue Notiz",
        keep="Alte behalten",
        changes="Änderungen sichern",
        tooLong="Maximal 160 Zeichen",
        title="Adressbuch",
        add="+ Kontakt hinzufügen",
        edit="Kontakt bearbeiten",
        remove="Kontakt löschen",
        user="@UserID",
        note="Notiz (optional)",
        save="Speichern",
        cancel="Abbrechen",
        close="Schließen",
        delete="Löschen",
        replace="Ersetzen",
        change="Empfänger ersetzen?",
        empty="Noch keine Kontakte",
        invalid="Gib eine @UserID statt eines Charakternamens ein.",
        duplicate="Diese @UserID ist bereits im Adressbuch.",
        exists="Kontakt vorhanden. Notiz bearbeiten.",
        badNote="Entferne das Zeichen | aus der Notiz.",
    },
    fr = {
        search="Rechercher un @UserID ou une note",
        none="Aucun résultat",
        saved="Note enregistrée",
        draft="Nouvelle note",
        keep="Garder l’ancienne",
        changes="Enregistrer",
        tooLong="160 caractères maximum",
        title="Carnet d’adresses",
        add="+ Ajouter un contact",
        edit="Modifier le contact",
        remove="Supprimer le contact",
        user="@UserID",
        note="Note (facultative)",
        save="Enregistrer",
        cancel="Annuler",
        close="Fermer",
        delete="Supprimer",
        replace="Remplacer",
        change="Remplacer le destinataire ?",
        empty="Aucun contact pour le moment",
        invalid="Saisissez un @UserID, pas un nom de personnage.",
        duplicate="Cet @UserID est déjà dans le carnet.",
        exists="Contact existant. Modifier la note.",
        badNote="Retirez le caractère | de la note.",
    },
    es = {
        search="Buscar por @UserID o nota",
        none="Sin resultados",
        saved="Nota guardada",
        draft="Nueva nota",
        keep="Conservar anterior",
        changes="Guardar cambios",
        tooLong="Máximo 160 caracteres",
        title="Libreta de direcciones",
        add="+ Añadir contacto",
        edit="Editar contacto",
        remove="Eliminar contacto",
        user="@UserID",
        note="Nota (opcional)",
        save="Guardar",
        cancel="Cancelar",
        close="Cerrar",
        delete="Eliminar",
        replace="Sustituir",
        change="¿Sustituir destinatario?",
        empty="Aún no hay contactos",
        invalid="Introduce un @UserID, no un nombre de personaje.",
        duplicate="Este @UserID ya está en la libreta.",
        exists="El contacto ya existe. Edita la nota.",
        badNote="Elimina el carácter | de la nota.",
    },
    jp = {
        search="@UserIDまたはメモを検索",
        none="該当なし",
        saved="保存済みのメモ",
        draft="新しいメモ",
        keep="元のメモを保持",
        changes="変更を保存",
        tooLong="160文字以内で入力してください",
        title="アドレス帳",
        add="+ 連絡先を追加",
        edit="連絡先を編集",
        remove="連絡先を削除",
        user="@UserID",
        note="メモ（任意）",
        save="保存",
        cancel="キャンセル",
        close="閉じる",
        delete="削除",
        replace="変更",
        change="宛先を変更しますか？",
        empty="連絡先がありません",
        invalid="キャラクター名ではなく@UserIDを入力してください。",
        duplicate="この@UserIDはすでに登録されています。",
        exists="登録済みの連絡先です。メモを編集できます。",
        badNote="メモから | を削除してください。",
    },
    zh = {
        search="搜索 @UserID 或备注",
        none="无匹配结果",
        saved="已保存的备注",
        draft="新备注",
        keep="保留原备注",
        changes="保存更改",
        tooLong="最多输入160个字符",
        title="通讯录",
        add="+ 添加联系人",
        edit="编辑联系人",
        remove="删除联系人",
        user="@UserID",
        note="备注（可选）",
        save="保存",
        cancel="取消",
        close="关闭",
        delete="删除",
        replace="替换",
        change="替换收件人？",
        empty="暂无联系人",
        invalid="请输入 @UserID，而不是角色名。",
        duplicate="此 @UserID 已在通讯录中。",
        exists="联系人已存在，可编辑备注。",
        badNote="请从备注中移除 | 符号。",
    },
}
-- ESO uses jp and zh; common language-pack aliases are accepted.
local localeAliases = {ja="jp", cn="zh", zhcn="zh", ["zh-cn"]="zh", zh_cn="zh"}
local T, sv, field, toggle, panel, list, dialog, user, note, message, heading, confirm, empty, count
local details, cancel, savedNote, noteCaption, meter
local search, searchToggle, searchClear, notice
local searching = false
local rows, first, pending = {}, 1, nil
local WIDTH, VISIBLE = 424, 7

local function active()
    return MAIL_SEND_SCENE:GetState() == SCENE_SHOWN and not IsInGamepadPreferredMode()
        and MAIL_SEND.to == field
end

local function control(parent, name, kind, x, y, w, h)
    local c = WM:CreateControl(name and NS .. name or nil, parent, kind)
    c:SetDimensions(w, h)
    c:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    return c
end

local function backdrop(parent, r, g, b, alpha, border)
    local c = WM:CreateControl(nil, parent, CT_BACKDROP)
    c:SetAnchorFill(parent)
    c:SetCenterColor(r, g, b, alpha)
    c:SetEdgeTexture(nil, 1, 1, 1, 0)
    c:SetEdgeColor(.78, .69, .49, border)
    c:SetDrawLayer(DL_BACKGROUND)
end

local function label(parent, text, x, y, w, h)
    local c = control(parent, nil, CT_LABEL, x, y, w, h)
    c:SetFont("ZoFontGame")
    c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetText(text)
    return c
end

local tooltipOwner
local function clearHint()
    if tooltipOwner and InformationTooltip:GetOwner() == tooltipOwner then
        ClearTooltip(InformationTooltip)
    end
    tooltipOwner = nil
end

local function hint(c, value)
    c:SetHandler("OnMouseEnter", function(self)
        local text = value
        if type(value) == "function" then text = value() end
        if type(text) == "string" and text ~= "" then
            tooltipOwner = self
            InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4, TOP)
            SetTooltipText(InformationTooltip, text)
        end
    end)
    c:SetHandler("OnMouseExit", function(self)
        if tooltipOwner == self then clearHint() end
    end)
end

local function button(parent, name, x, y, w, h, text, fn)
    local c = control(parent, name, CT_BUTTON, x, y, w, h)
    c:SetMouseEnabled(true)
    if text then
        c:SetFont("ZoFontGameBold")
        c:SetNormalFontColor(.94, .81, .55, 1)
        c:SetMouseOverFontColor(1, 1, 1, 1)
        c:SetPressedFontColor(.78, .68, .47, 1)
        c:SetText(text)
    end
    c:SetHandler("OnClicked", function()
        if active() then fn() end
    end)
    return c
end

local function icon(c, texture, title)
    c:SetNormalTexture("EsoUI/Art/" .. texture .. "_up.dds")
    c:SetMouseOverTexture("EsoUI/Art/" .. texture .. "_over.dds")
    hint(c, title)
end

local function find(id)
    for i, contact in ipairs(sv.contacts) do
        if zo_strlower(contact.id) == zo_strlower(id) then return contact, i end
    end
end

local function refresh()
    clearHint()
    local query = searching and zo_strlower(zo_strtrim(search:GetText())) or ""
    local matches = sv.contacts
    if query ~= "" then
        matches = {}
        for _, entry in ipairs(sv.contacts) do
            if zo_strlower(entry.id):find(query, 1, true) or zo_strlower(entry.note):find(query, 1, true) then
                matches[#matches + 1] = entry
            end
        end
    end
    local n = #matches
    local offsetY = searching and 38 or 0
    search:GetParent():SetHidden(not searching)
    searchClear:SetHidden(search:GetText() == "")
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, panel, TOPLEFT, 0, 38 + offsetY)
    list:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)
    empty:SetText(query ~= "" and T.none or T.empty)
    first = math.max(1, math.min(first, n - VISIBLE + 1))
    local visible = math.min(n, VISIBLE)
    panel:SetDimensions(WIDTH, 92 + offsetY + (notice:IsHidden() and 0 or 26) + math.max(1, visible) * 34)
    empty:SetHidden(n > 0)
    count:SetText(n > VISIBLE and string.format("%d–%d / %d", first, first + visible - 1, n) or "")
    for i, row in ipairs(rows) do
        local entry = matches[first + i - 1]
        row.entry = entry
        row.root:SetHidden(not entry)
        if entry then
            row.id:SetText(entry.id)
            local offset = math.min(324, math.ceil(row.id:GetTextWidth()) + 10)
            row.note:ClearAnchors()
            row.note:SetAnchor(LEFT, row.root, LEFT, offset, 0)
            row.note:SetWidth(330 - offset)
            row.note:SetText(entry.note ~= "" and "– " .. entry.note or "")
        end
    end
end

local function dismiss()
    pending = nil
    if user:HasFocus() then user:LoseFocus() end
    if note:HasFocus() then note:LoseFocus() end
    if savedNote:HasFocus() then savedNote:LoseFocus() end
    searchToggle:SetHidden(false)
    dialog:SetHidden(true)
    list:SetHidden(false)
    refresh()
end

local function collapseSearch()
    searching = false
    if search:HasFocus() then search:LoseFocus() end
    search:SetText("")
    first = 1
    notice:SetHidden(true)
    refresh()
end

local function close()
    clearHint()
    if panel:IsHidden() then return end
    if pending then dismiss() end
    collapseSearch()
    panel:SetHidden(true)
end

local function show(action)
    clearHint()
    notice:SetHidden(true)
    if search:HasFocus() then search:LoseFocus() end
    search:GetParent():SetHidden(true)
    searchToggle:SetHidden(true)
    pending = action
    local editing = action.kind == "edit"
    list:SetHidden(true)
    panel:SetDimensions(WIDTH, 284)
    local conflict = action.draft ~= nil
    savedNote:GetParent():SetHidden(not conflict)
    noteCaption:SetText(conflict and T.draft or T.note)
    cancel:SetText(conflict and T.keep or T.cancel)
    dialog:SetHidden(false)
    heading:SetText(editing and (action.entry and T.edit or T.add)
        or (action.kind == "remove" and T.remove or T.change))
    user:GetParent():SetHidden(not editing or conflict)
    note:GetParent():SetHidden(not editing)
    confirm:SetText(conflict and T.changes or editing and T.save or (action.kind == "remove" and T.delete or T.replace))
    details:SetHidden(editing)
    message:SetText("")
    if not editing then
        local from = action.before and action.before:gsub("|", "||") .. "\n   ↓\n" or ""
        details:SetText(from .. (action.id or action.entry.id))
    end
    if editing then
        user:SetText(action.entry and action.entry.id or action.initial or "")
        if conflict then
            if user:HasFocus() then user:LoseFocus() end
            heading:SetText(action.entry.id)
            savedNote:SetText(action.entry.note)
            savedNote:SetCursorPosition(0)
        end
        note:SetText(action.draft or (action.entry and action.entry.note) or "")
        message:SetText(action.exists and T.exists or "")
        if user:GetText() == "" then user:TakeFocus() else note:TakeFocus() end
    end
end

local function length(text)
    local _, n = text:gsub("[^\128-\191]", "")
    return n
end

local function edit(entry)
    local initial = zo_strtrim(field:GetText())
    local query = zo_strtrim(search:GetText())
    if not entry and searching and query:match("^@[^@%s,;|%c]+$") and length(query) <= 32 and not find(query) then
        initial = query
    end
    if not initial:match("^@[^@%s,;|]+$") then initial = "" end
    local existing = not entry and find(initial)
    show({kind="edit", entry=entry or existing, initial=initial, exists=existing})
end

local function writeRecipient(action)
    if field:HasFocus() then field:LoseFocus() end
    if active() and not panel:IsHidden() and field:GetText() == action.before
        and action.entry.id == action.id and find(action.id) == action.entry then
        field:SetText(action.id)
    end
end

local function choose(entry)
    if not entry or pending then return end
    local before = field:GetText()
    if before == entry.id then return end
    local action = {kind="replace", entry=entry, id=entry.id, before=before}
    if before == "" then writeRecipient(action) else show(action) end
end

local function accept()
    local action = pending
    if not action or panel:IsHidden() then return end
    if action.kind == "replace" then
        dismiss()
        writeRecipient(action)
        return
    end
    local entry = action.entry
    if entry and find(entry.id) ~= entry then dismiss() return end
    if action.kind == "remove" then
        local _, index = find(entry.id)
        table.remove(sv.contacts, index)
    else
        local id, memo = zo_strtrim(user:GetText()), zo_strtrim(note:GetText())
        if action.draft then id = entry.id end
        if length(note:GetText()) > 160 then message:SetText(T.tooLong) return end
        if not id:match("^@[^@%s,;|%c]+$") then message:SetText(T.invalid) return end
        if memo:find("|", 1, true) then message:SetText(T.badNote) return end
        local old = find(id)
        if old and not entry then
            if old.note == memo then
                notice:SetHidden(false)
                dismiss()
            elseif old.note == "" then
                old.note = memo
                dismiss()
            elseif memo == "" then
                show({kind="edit", entry=old, exists=true})
            else
                show({kind="edit", entry=old, draft=note:GetText()})
            end
            return
        end
        if old and old ~= entry then message:SetText(T.duplicate) return end
        if not entry then
            entry = {}
            table.insert(sv.contacts, entry)
        end
        entry.id, entry.note = id, memo
        table.sort(sv.contacts, function(a,b) return zo_strlower(a.id) < zo_strlower(b.id) end)
        if not searching or zo_strtrim(search:GetText()) == "" then
            local _, index = find(id)
            first = math.min(index, math.max(first, index - VISIBLE + 1))
        end
    end
    dismiss()
end

local function makeInput(name, y, caption, limit, isSearch)
    local wrap = control(isSearch and panel or dialog, nil, CT_CONTROL, 15, y, WIDTH-30, 60)
    local captionLabel = label(wrap, caption, 0, 0, WIDTH-30, 23)
    local bg = control(wrap, name.."Pad", CT_CONTROL, 0, 24, WIDTH-30, 34)
    backdrop(bg, .055, .05, .045, 1, .85)
    bg:SetMouseEnabled(true)
    local c = control(wrap, name, CT_EDITBOX, 6, 25, isSearch and WIDTH-80 or WIDTH-42, 32)
    c:SetFont("ZoFontGame")
    c:SetColor(1, 1, 1, 1)
    c:SetMouseEnabled(true)
    c:SetEditEnabled(true)
    c:SetTextType(TEXT_TYPE_ALL)
    c:SetPasteEnabled(true)
    c:SetMultiLine(false)
    c:SetMaxInputChars(limit)
    c:SetAllowMarkupType(ALLOW_MARKUP_TYPE_NONE)
    c:SetSelectAllOnFocus(false)
    c:SetDrawLayer(DL_OVERLAY)
    -- Direct clicks leave caret placement and drag selection to ESO.
    c:SetHandler("OnMouseDown", function(self, key)
        if key == MOUSE_BUTTON_INDEX_LEFT and not self:HasFocus() then self:TakeFocus() end
    end)
    -- Padding has no text hit position. Restore only this edit session's caret.
    local session, caret
    c:SetHandler("OnFocusLost", function(self)
        session, caret = pending, self:GetCursorPosition()
    end)
    bg:SetHandler("OnMouseUp", function(_, key, inside)
        if not inside or key ~= MOUSE_BUTTON_INDEX_LEFT or c:HasFocus() then return end
        if not active() then return end
        if isSearch then c:TakeFocus() return end
        if not pending or pending.kind ~= "edit" then return end
        c:TakeFocus()
        if session == pending and caret and c:HasFocus() then
            c:ClearSelection()
            c:SetCursorPosition(caret)
        end
    end)
    c:SetHandler("OnEscape", isSearch and collapseSearch or dismiss)
    c:SetHandler("OnEnter", function(self) self:LoseFocus() end)
    return c, captionLabel
end

local function buildDialog()
    dialog = control(panel, "Dialog", CT_CONTROL, 0, 38, WIDTH, 246)
    dialog:SetHidden(true)
    heading = label(dialog, "", 15, 0, WIDTH-30, 27)
    heading:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    heading:SetColor(1, .84, .5, 1)
    details = label(dialog, "", 15, 28, WIDTH-30, 160)
    details:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    user = makeInput("User", 27, T.user, 32)
    savedNote = makeInput("SavedNote", 27, T.saved, 160)
    savedNote:SetEditEnabled(false)
    savedNote:SetCopyEnabled(true)
    savedNote:SetPasteEnabled(false)
    note, noteCaption = makeInput("Note", 92, T.note, 2048)
    meter = label(note:GetParent(), "", WIDTH-115, 0, 84, 23)
    meter:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    note:SetHandler("OnTextChanged", function()
        local n = length(note:GetText())
        meter:SetText(n .. "/160")
        message:SetText(n > 160 and T.tooLong or "")
    end)
    message = label(dialog, "", 15, 153, WIDTH-30, 50)
    message:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    message:SetColor(1, .76, .46, 1)
    cancel = button(dialog, "Cancel", 8, 205, 196, 34, T.cancel, dismiss)
    confirm = button(dialog, "Confirm", 216, 205, 196, 34, T.save, accept)
end

local function wheel(_, delta)
    if not pending and delta ~= 0 then
        first = first + (delta > 0 and -1 or 1)
        refresh()
    end
end

local function makeRow(i)
    local row = {}
    local root = control(list, nil, CT_CONTROL, 10, 4 + (i-1)*34, WIDTH-20, 34)
    row.root = root
    backdrop(root, .045, .052, .055, .24, 0)
    local pick = button(root, "Row"..i, 0, 0, 332, 33, nil, function() choose(row.entry) end)
    row.id = label(pick, "", 0, 0, 328, 33)
    row.id:SetMaxLineCount(1)
    row.note = label(pick, "", 0, 0, 160, 33)
    row.note:SetColor(.68, .66, .61, 1)
    row.note:SetMaxLineCount(1)
    row.note:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    hint(pick, function() return row.entry and row.entry.note end)
    local editBtn = button(root, "Edit"..i, 336, 2, 29, 29, nil, function() edit(row.entry) end)
    icon(editBtn, "Buttons/edit", T.edit)
    local delBtn = button(root, "Delete"..i, 371, 1, 31, 31, nil, function()
        show({kind="remove", entry=row.entry})
    end)
    icon(delBtn, "Inventory/inventory_tabIcon_trash", T.remove)
    for _, c in ipairs({pick, editBtn, delBtn}) do c:SetHandler("OnMouseWheel", wheel) end
    rows[i] = row
end

local function position()
    local w, h = GuiRoot:GetDimensions()
    local x = zo_clamp(sv.x or (w * .5 - WIDTH - 20), 0, math.max(0, w-WIDTH))
    local y = zo_clamp(sv.y or h * .22, 0, math.max(0, h-panel:GetHeight()))
    panel:ClearAnchors()
    panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function buildPanel()
    panel = WM:CreateTopLevelWindow(NS.."Panel")
    panel:SetHidden(true)
    panel:SetDimensions(WIDTH, 126)
    panel:SetClampedToScreen(true)
    panel:SetMouseEnabled(true)
    panel:SetMovable(true)
    panel:SetDrawTier(DT_HIGH)
    panel:SetHandler("OnMouseWheel", wheel)
    panel:SetHandler("OnMoveStop", function()
        sv.x, sv.y = panel:GetLeft(), panel:GetTop()
    end)
    backdrop(panel, .035, .045, .05, .50, .46)
    local header = control(panel, nil, CT_CONTROL, 1, 1, WIDTH-2, 36)
    backdrop(header, .07, .075, .075, .24, .18)
    local title = label(panel, T.title, 40, 1, WIDTH-80, 36)
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetFont("ZoFontWinH3")
    title:SetMouseEnabled(true)
    title:SetHandler("OnMouseDown", function(_, key)
        if key == MOUSE_BUTTON_INDEX_LEFT then panel:StartMoving() end
    end)
    title:SetHandler("OnMouseUp", function() panel:StopMovingOrResizing() end)
    hint(button(panel, "Close", WIDTH-37, 2, 32, 32, "×", close), T.close)
    searchToggle = button(panel, "SearchToggle", 6, 4, 28, 28, nil, function()
        if searching then collapseSearch() return end
        searching = true
        notice:SetHidden(true)
        first = 1
        refresh()
        search:TakeFocus()
    end)
    searchToggle:SetNormalTexture("TAB/art/lens.dds")
    searchToggle:SetMouseOverTexture("TAB/art/lens_over.dds")
    hint(searchToggle, T.search)
    search = makeInput("Search", 16, "", 160, true)
    search:SetDefaultText(T.search)
    searchClear = button(search:GetParent(), "SearchClear", WIDTH-64, 24, 32, 34, "×", function()
        search:SetText("")
        search:TakeFocus()
    end)
    search:SetHandler("OnTextChanged", function()
        if searching and not pending then
            first = 1
            notice:SetHidden(true)
            refresh()
        end
    end)
    list = control(panel, "List", CT_CONTROL, 0, 38, WIDTH, 1)
    list:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)
    empty = label(list, T.empty, 10, 4, WIDTH-20, 34)
    empty:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    empty:SetColor(.7, .68, .63, 1)
    for i = 1, VISIBLE do makeRow(i) end
    local add = button(list, "Add", 0, 0, 240, 36, T.add, function() edit(nil) end)
    add:ClearAnchors()
    add:SetAnchor(BOTTOM, list, BOTTOM, 0, -6)
    count = label(list, "", 0, 0, 108, 32)
    count:ClearAnchors()
    count:SetAnchor(BOTTOMRIGHT, list, BOTTOMRIGHT, -10, -8)
    count:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    count:SetFont("ZoFontGameSmall")
    notice = label(list, T.duplicate, 0, 0, WIDTH-20, 26)
    notice:ClearAnchors()
    notice:SetAnchor(BOTTOM, list, BOTTOM, 0, -44)
    notice:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    notice:SetHidden(true)
    buildDialog()
    refresh()
    position()
end

local function sync()
    local available = active()
    toggle:SetHidden(not available)
    if not available then close() end
end

local function loaded(_, name)
    if name ~= "TAB" then return end
    EM:UnregisterForEvent(NS, EVENT_ADD_ON_LOADED)
    if not (MAIL_SEND_SCENE and MAIL_SEND and MAIL_SEND.to and ZO_MailSend and ZO_MailSendToLabel) then return end
    field = MAIL_SEND.to
    local language = string.lower(GetCVar("language.2"))
    T = setmetatable(locales[localeAliases[language] or language] or {}, {__index=en})
    sv = ZO_SavedVars:NewAccountWide(NS.."SavedVariables", 1, nil, {contacts={}}, GetWorldName())
    buildPanel()
    toggle = button(ZO_MailSend, "Toggle", 0, 0, 24, 24, nil, function()
        if panel:IsHidden() then
            refresh()
            position()
            panel:SetHidden(false)
        else close() end
    end)
    toggle:ClearAnchors()
    toggle:SetAnchor(LEFT, ZO_MailSendToLabel, RIGHT, 8, 0)
    toggle:SetNormalTexture("TAB/art/book.dds")
    toggle:SetMouseOverTexture("TAB/art/book_over.dds")
    hint(toggle, T.title)
    -- Named handler preserves the game's own auto-complete handler.
    field:SetHandler("OnTextChanged", function()
        if pending and pending.kind == "replace" and field:GetText() ~= pending.before then dismiss() end
    end, NS)
    MAIL_SEND_SCENE:RegisterCallback("StateChange", sync)
    EM:RegisterForEvent(NS, EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, sync)
    EM:RegisterForEvent(NS, EVENT_SCREEN_RESIZED, position)
    sync()
end
EM:RegisterForEvent(NS, EVENT_ADD_ON_LOADED, loaded)
