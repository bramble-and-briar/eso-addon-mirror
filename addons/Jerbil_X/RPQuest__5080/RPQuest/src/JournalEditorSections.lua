-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalEditorSections = {}
local EditorSections = Addon.JournalEditorSections

local RADIUS_TIERS = {
    { key = "TINY", labelKey = "BTN_RADIUS_TINY" },
    { key = "SMALL", labelKey = "BTN_RADIUS_SMALL" },
    { key = "MEDIUM", labelKey = "BTN_RADIUS_MEDIUM" },
    { key = "LARGE", labelKey = "BTN_RADIUS_LARGE" },
    { key = "HUGE", labelKey = "BTN_RADIUS_HUGE" },
}

local function PopulateRadiusComboBox(dropdownControl, radiiTable, entryField, onSelect)
    local combo = ZO_ComboBox_ObjectFromContainer(dropdownControl)
    if not combo then
        return nil
    end
    combo:SetSortsItems(false)
    for _, tier in ipairs(RADIUS_TIERS) do
        local radiusVal = radiiTable[tier.key]
        local entry = combo:CreateItemEntry(Addon.Locale:Get(tier.labelKey), function()
            onSelect(radiusVal)
        end)
        entry[entryField] = radiusVal
        combo:AddItem(entry)
    end
    return combo
end

function EditorSections.CreateTabSection(tab, formParent, panelName, tabDef, bodyHeight)
    local key = tabDef.key
    local body = WINDOW_MANAGER:CreateControl(panelName .. "_EdBody_" .. key, formParent, CT_CONTROL)
    body:SetDimensions(510, bodyHeight)
    body:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 0)
    body:SetHidden(tab.activeEditorTab ~= key)

    local sec = {
        key = key,
        localeKey = tabDef.localeKey,
        body = body,
        bodyHeight = bodyHeight,
    }
    table.insert(tab.editorSections, sec)
    tab.editorSectionsByKey[key] = sec
    return sec
end

function EditorSections.BuildBaseFields(tab, formParent, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop
    local limits = Addon.Constants.TEXT_LIMITS

    local lblTitle = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputTitle", formParent, CT_LABEL)
    lblTitle:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 0)
    if lblTitle.SetFont then lblTitle:SetFont("ZoFontGameBold") end
    lblTitle:SetText(Addon.Locale:Get("LABEL_INPUT_TITLE"))
    tab.lblInputTitle = lblTitle

    local titleBg, titleEdit = CreateEditBox(
        panelName .. "_TitleEdit", formParent, 510, 30, limits.TITLE, false,
        function(val) Addon.QuestRepository:UpdateDraftFields({ title = val }, true) end
    )
    titleBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 22)
    tab.titleBg = titleBg
    tab.titleEdit = titleEdit

    local lblDesc = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputDesc", formParent, CT_LABEL)
    lblDesc:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 64)
    if lblDesc.SetFont then lblDesc:SetFont("ZoFontGameBold") end
    lblDesc:SetText(Addon.Locale:Get("LABEL_INPUT_DESCRIPTION"))
    tab.lblInputDesc = lblDesc

    local descBg, descEdit = CreateEditBox(
        panelName .. "_DescEdit", formParent, 510, 148, limits.DESCRIPTION, true,
        function(val) Addon.QuestRepository:UpdateDraftFields({ description = val }, true) end
    )
    descBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 86)
    tab.descBg = descBg
    tab.descEdit = descEdit

    local lblRecipient = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputRecipient", formParent, CT_LABEL)
    lblRecipient:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 242)
    if lblRecipient.SetFont then lblRecipient:SetFont("ZoFontGameBold") end
    lblRecipient:SetText(Addon.Locale:Get("LABEL_INPUT_RECIPIENT"))
    tab.lblInputRecipient = lblRecipient

    local recipientBg, recipientEdit = CreateEditBox(
        panelName .. "_RecipientEdit", formParent, 250, 30, limits.ACCOUNT_NAME, false,
        function(val)
            Addon.QuestRepository:UpdateDraftFields({ recipientAccount = val }, true)
            if Addon.JournalEditorPane and Addon.JournalEditorPane.RefreshWorldProfileStatus then
                Addon.JournalEditorPane.RefreshWorldProfileStatus(tab)
            end
        end
    )
    recipientBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 264)
    tab.recipientBg = recipientBg
    tab.recipientEdit = recipientEdit

    local lblRecipientChar = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputRecipientChar", formParent, CT_LABEL)
    lblRecipientChar:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 242)
    if lblRecipientChar.SetFont then lblRecipientChar:SetFont("ZoFontGameBold") end
    lblRecipientChar:SetText(Addon.Locale:Get("LABEL_INPUT_RECIPIENT_CHAR"))
    tab.lblInputRecipientChar = lblRecipientChar

    local recipientCharBg, recipientCharEdit = CreateEditBox(
        panelName .. "_RecipientCharEdit", formParent, 250, 30, limits.CHARACTER_NAME, false,
        function(val)
            Addon.QuestRepository:UpdateDraftFields({ recipientCharacterName = val }, true)
            if Addon.JournalEditorPane and Addon.JournalEditorPane.RefreshWorldProfileStatus then
                Addon.JournalEditorPane.RefreshWorldProfileStatus(tab)
            end
        end
    )
    recipientCharBg:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 264)
    tab.recipientCharBg = recipientCharBg
    tab.recipientCharEdit = recipientCharEdit

    local lblSenderChar = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputSenderChar", formParent, CT_LABEL)
    lblSenderChar:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 304)
    if lblSenderChar.SetFont then lblSenderChar:SetFont("ZoFontGameBold") end
    lblSenderChar:SetText(Addon.Locale:Get("LABEL_INPUT_SENDER_CHAR"))
    tab.lblInputSenderChar = lblSenderChar

    local senderCharDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_SenderCharDropdown", formParent, "ZO_ComboBox")
    senderCharDropdown:SetDimensions(250, 28)
    senderCharDropdown:SetAnchor(TOPLEFT, formParent, TOPLEFT, 0, 326)
    tab.senderCharDropdown = senderCharDropdown

    local senderCharCombo = ZO_ComboBox_ObjectFromContainer(senderCharDropdown)
    if senderCharCombo then
        senderCharCombo:SetSortsItems(false)
        tab.senderCharComboBox = senderCharCombo
    end

    local lblQuestIcon = WINDOW_MANAGER:CreateControl(panelName .. "_LblQuestIcon", formParent, CT_LABEL)
    lblQuestIcon:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 304)
    if lblQuestIcon.SetFont then lblQuestIcon:SetFont("ZoFontGameBold") end
    lblQuestIcon:SetText(Addon.Locale:Get("LABEL_QUEST_ICON"))
    tab.lblQuestIcon = lblQuestIcon

    local iconDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_QuestIconDropdown", formParent, "ZO_ComboBox")
    iconDropdown:SetDimensions(250, 28)
    iconDropdown:SetAnchor(TOPLEFT, formParent, TOPLEFT, 260, 326)
    tab.questIconDropdown = iconDropdown

    local iconCombo = ZO_ComboBox_ObjectFromContainer(iconDropdown)
    if iconCombo then
        iconCombo:SetSortsItems(false)
        local noneEntry = iconCombo:CreateItemEntry(Addon.Locale:Get("OPT_QUEST_ICON_NONE"), function()
            Addon.QuestRepository:UpdateDraftFields({ icon = "none" })
        end)
        noneEntry.questIconId = ""
        iconCombo:AddItem(noneEntry)

        for _, iconEntry in ipairs(Addon.Constants.QUEST_ICONS or {}) do
            local label = string.format("|t18:18:%s|t %s", iconEntry.texture, Addon.Locale:Get(iconEntry.localeKey))
            local entry = iconCombo:CreateItemEntry(label, function()
                Addon.QuestRepository:UpdateDraftFields({ icon = iconEntry.id })
            end)
            entry.questIconId = iconEntry.id
            iconCombo:AddItem(entry)
        end
        tab.questIconComboBox = iconCombo
    end
end

function EditorSections.BuildTargetAreaControls(tab, targetBody, panelName)
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton
    local CreateCheckButton = Addon.JournalWidgets.CreateCheckButton

    local targetDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_TargetDropdown", targetBody, "ZO_ComboBox")
    targetDropdown:SetDimensions(436, 28)
    targetDropdown:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 0)
    tab.targetDropdown = targetDropdown

    local targetCombo = ZO_ComboBox_ObjectFromContainer(targetDropdown)
    if targetCombo then
        targetCombo:SetSortsItems(false)
        tab.targetComboBox = targetCombo
    end

    tab.btnRemoveTarget = CreateIconButton(
        panelName .. "_BtnRemoveTarget", targetBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_REMOVE_TARGET"),
        function()
            local idx = tab.selectedTargetIndex
            if not idx then return end
            local draft = Addon.QuestRepository:RemoveDraftTarget(idx)
            local total = draft and #(draft.targets or {}) or 0
            tab.selectedTargetIndex = (total > 0) and math.min(idx, total) or nil
            tab:RefreshEditorPane()
        end
    )
    tab.btnRemoveTarget:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 444, 0)

    tab.btnClearTargets = CreateIconButton(
        panelName .. "_BtnClearTargets", targetBody, 28,
        "/esoui/art/inventory/inventory_tabicon_trash_up.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_down.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_over.dds",
        nil,
        Addon.Locale:Get("TOOLTIP_CLEAR_TARGETS"),
        function()
            tab.selectedTargetIndex = nil
            Addon.QuestRepository:ClearDraftTargets()
        end
    )
    tab.btnClearTargets:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 478, 0)

    tab.chkTargetOptional = CreateCheckButton(
        panelName .. "_ChkTargetOptional", targetBody,
        Addon.Locale:Get("CHK_TARGET_OPTIONAL"),
        function(isChecked)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { optional = isChecked })
            end
        end
    )
    tab.chkTargetOptional:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 2, 36)

    local lblAreaSize = WINDOW_MANAGER:CreateControl(panelName .. "_LblAreaSize", targetBody, CT_LABEL)
    lblAreaSize:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 66)
    if lblAreaSize.SetFont then lblAreaSize:SetFont("ZoFontGameBold") end
    lblAreaSize:SetText(Addon.Locale:Get("LABEL_AREA_SIZE"))
    tab.lblAreaSize = lblAreaSize

    local areaSizeDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_AreaSizeDropdown", targetBody, "ZO_ComboBox")
    areaSizeDropdown:SetDimensions(220, 28)
    areaSizeDropdown:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 88)
    tab.areaSizeDropdown = areaSizeDropdown

    tab.areaSizeComboBox = PopulateRadiusComboBox(areaSizeDropdown, Addon.Constants.AREA_RADIUS, "areaRadius", function(radiusVal)
        local idx = tab.selectedTargetIndex
        if idx then
            Addon.QuestRepository:UpdateDraftTarget(idx, { areaRadius = radiusVal })
        end
    end)
end

local function BuildTargetLocationControls(tab, targetBody, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton
    local CreateCheckButton = Addon.JournalWidgets.CreateCheckButton
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop

    local locDivider = WINDOW_MANAGER:CreateControl(panelName .. "_TargetLocDivider", targetBody, CT_TEXTURE)
    locDivider:SetDimensions(510, 4)
    locDivider:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 128)
    locDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    tab.targetLocDivider = locDivider

    local lblLocHeader = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetLocHeader", targetBody, CT_LABEL)
    lblLocHeader:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 140)
    if lblLocHeader.SetFont then lblLocHeader:SetFont("ZoFontGameBold") end
    lblLocHeader:SetText(Addon.Locale:Get("LABEL_TARGET_LOC_SECTION"))
    tab.lblTargetLocHeader = lblLocHeader

    tab.chkTargetLocRequired = CreateCheckButton(
        panelName .. "_ChkTargetLocRequired", targetBody,
        Addon.Locale:Get("CHK_TARGET_LOC_REQUIRED"),
        function(isChecked)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { locationRequired = isChecked })
            end
        end
    )
    tab.chkTargetLocRequired:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 110, 141)

    local lblLocNote = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetLocNote", targetBody, CT_LABEL)
    lblLocNote:SetDimensions(510, 34)
    lblLocNote:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 166)
    if lblLocNote.SetFont then lblLocNote:SetFont("ZoFontGameSmall") end
    if lblLocNote.SetColor then lblLocNote:SetColor(0.76, 0.76, 0.76, 1) end
    lblLocNote:SetText(Addon.Locale:Get("NOTE_TARGET_LOC_REQUIRED"))
    tab.lblTargetLocNote = lblLocNote

    tab.btnCaptureTargetLoc = CreateStyledButton(panelName .. "_BtnCaptureTargetLoc", targetBody, 140, 28, Addon.Locale:Get("BTN_CAPTURE_TARGET_LOC"), function()
        local idx = tab.selectedTargetIndex
        local draft = Addon.QuestRepository:GetDraft()
        if not (idx and draft.targets and draft.targets[idx]) then return end
        local zoneId, worldX, _, worldZ = GetUnitWorldPosition("player")
        if not zoneId or zoneId == 0 or not worldX or not worldZ then
            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_DISCOVERY_INVALID_POS"), true)
            return
        end
        local updated = Addon.QuestRepository:CaptureDraftTargetLocation(idx, zoneId, worldX, worldZ)
        if updated then
            local meters = math.floor((updated.radius or Addon.Constants.DISCOVERY_RADIUS.MEDIUM) / 100)
            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_TARGET_LOC_CAPTURED", updated.name or "", meters), false)
        end
    end)
    tab.btnCaptureTargetLoc:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 206)

    tab.btnClearTargetLoc = CreateIconButton(
        panelName .. "_BtnClearTargetLoc", targetBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_CLEAR_TARGET_LOC"),
        function()
            if tab.selectedTargetIndex then
                Addon.QuestRepository:ClearDraftTargetLocation(tab.selectedTargetIndex)
            end
        end
    )
    tab.btnClearTargetLoc:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 148, 206)

    local locRadDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_TargetLocRadDropdown", targetBody, "ZO_ComboBox")
    locRadDropdown:SetDimensions(180, 28)
    locRadDropdown:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 184, 206)
    tab.targetLocRadDropdown = locRadDropdown

    tab.targetLocRadComboBox = PopulateRadiusComboBox(locRadDropdown, Addon.Constants.DISCOVERY_RADIUS, "locRadius", function(radiusVal)
        if tab.selectedTargetIndex then
            Addon.QuestRepository:UpdateDraftTarget(tab.selectedTargetIndex, { radius = radiusVal })
        end
    end)

    local lblTargetCustomMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetCustomMsg", targetBody, CT_LABEL)
    lblTargetCustomMsg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 246)
    if lblTargetCustomMsg.SetFont then lblTargetCustomMsg:SetFont("ZoFontGameBold") end
    lblTargetCustomMsg:SetText(Addon.Locale:Get("OPT_TARGET_MSG_ELIMINATION"))
    tab.lblTargetCustomMsg = lblTargetCustomMsg

    local targetCustomBg, targetCustomEdit = CreateEditBox(
        panelName .. "_TargetCustomMsgEdit", targetBody, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { customMessage = val }, true)
            end
        end
    )
    targetCustomBg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 266)
    tab.targetCustomBg = targetCustomBg
    tab.targetCustomEdit = targetCustomEdit

    local lblTargetInLocMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblTargetInLocMsg", targetBody, CT_LABEL)
    lblTargetInLocMsg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 304)
    if lblTargetInLocMsg.SetFont then lblTargetInLocMsg:SetFont("ZoFontGameBold") end
    lblTargetInLocMsg:SetText(Addon.Locale:Get("OPT_TARGET_MSG_IN_LOCATION"))
    tab.lblTargetInLocMsg = lblTargetInLocMsg

    local targetInLocBg, targetInLocEdit = CreateEditBox(
        panelName .. "_TargetInLocMsgEdit", targetBody, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local idx = tab.selectedTargetIndex
            if idx then
                Addon.QuestRepository:UpdateDraftTarget(idx, { customMessageInLocation = val }, true)
            end
        end
    )
    targetInLocBg:SetAnchor(TOPLEFT, targetBody, TOPLEFT, 0, 324)
    tab.targetInLocBg = targetInLocBg
    tab.targetInLocEdit = targetInLocEdit
end

function EditorSections.BuildTargetConfigControls(tab, targetBody, panelName)
    BuildTargetLocationControls(tab, targetBody, panelName)
end

function EditorSections.BuildDiscoveryControls(tab, discBody, panelName)
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton

    local function MoveSelectedDiscovery(delta)
        local idx = tab.selectedDiscoveryIndex
        if not idx then return end
        local _, newIdx = Addon.QuestRepository:MoveDraftDiscoveryPoint(idx, delta)
        if newIdx then
            tab.selectedDiscoveryIndex = newIdx
            tab:RefreshEditorPane()
        end
    end

    tab.btnCaptureDiscovery = CreateIconButton(
        panelName .. "_BtnCaptureDiscovery", discBody, 28,
        "/esoui/art/buttons/plus_up.dds",
        "/esoui/art/buttons/plus_down.dds",
        "/esoui/art/buttons/plus_over.dds",
        "/esoui/art/buttons/plus_disabled.dds",
        Addon.Locale:Get("TOOLTIP_ADD_DISCOVERY"),
        function()
            local draft = Addon.QuestRepository:GetDraft()
            local hasExisting = #(draft.discoveries or {}) > 0
            local msgText = (not hasExisting and tab.discoveryMsgEdit) and tab.discoveryMsgEdit:GetText() or nil
            local updatedDraft, countOrErr = Addon.TargetCapture:CaptureDiscoveryPoint(msgText)
            if updatedDraft and type(countOrErr) == "number" and countOrErr > 0 then
                tab.selectedDiscoveryIndex = countOrErr
                Addon.QuestRepository:UpdateDraftFields({ discoveryMessage = "" }, true)
                tab:RefreshEditorPane()
            end
        end
    )
    tab.btnCaptureDiscovery:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 0)

    local discoveryDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DiscoveryDropdown", discBody, "ZO_ComboBox")
    discoveryDropdown:SetDimensions(404, 28)
    discoveryDropdown:SetAnchor(TOPLEFT, discBody, TOPLEFT, 34, 0)
    tab.discoveryDropdown = discoveryDropdown

    local discCombo = ZO_ComboBox_ObjectFromContainer(discoveryDropdown)
    if discCombo then
        discCombo:SetSortsItems(false)
        tab.discoveryComboBox = discCombo
    end

    tab.btnRemoveDiscovery = CreateIconButton(
        panelName .. "_BtnRemoveDiscovery", discBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_REMOVE_DISCOVERY"),
        function()
            local idx = tab.selectedDiscoveryIndex
            if not idx then return end
            local draft = Addon.QuestRepository:RemoveDraftDiscoveryPoint(idx)
            local total = draft and #(draft.discoveries or {}) or 0
            tab.selectedDiscoveryIndex = (total == 0) and nil or math.min(idx, total)
            tab:RefreshEditorPane()
        end
    )
    tab.btnRemoveDiscovery:SetAnchor(TOPLEFT, discBody, TOPLEFT, 444, 0)

    tab.btnClearDiscoveries = CreateIconButton(
        panelName .. "_BtnClearDiscoveries", discBody, 28,
        "/esoui/art/inventory/inventory_tabicon_trash_up.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_down.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_over.dds",
        nil,
        Addon.Locale:Get("TOOLTIP_CLEAR_DISCOVERIES"),
        function()
            tab.selectedDiscoveryIndex = nil
            Addon.QuestRepository:ClearDraftDiscoveries()
        end
    )
    tab.btnClearDiscoveries:SetAnchor(TOPLEFT, discBody, TOPLEFT, 478, 0)

    tab.btnMoveDiscoveryUp = CreateIconButton(
        panelName .. "_BtnMoveDiscoveryUp", discBody, 28,
        "/esoui/art/buttons/large_uparrow_up.dds",
        "/esoui/art/buttons/large_uparrow_down.dds",
        "/esoui/art/buttons/large_uparrow_over.dds",
        "/esoui/art/buttons/large_uparrow_disabled.dds",
        Addon.Locale:Get("TOOLTIP_MOVE_DISCOVERY_UP"),
        function()
            MoveSelectedDiscovery(-1)
        end
    )
    tab.btnMoveDiscoveryUp:SetAnchor(TOPLEFT, discBody, TOPLEFT, 444, 36)

    tab.btnMoveDiscoveryDown = CreateIconButton(
        panelName .. "_BtnMoveDiscoveryDown", discBody, 28,
        "/esoui/art/buttons/large_downarrow_up.dds",
        "/esoui/art/buttons/large_downarrow_down.dds",
        "/esoui/art/buttons/large_downarrow_over.dds",
        "/esoui/art/buttons/large_downarrow_disabled.dds",
        Addon.Locale:Get("TOOLTIP_MOVE_DISCOVERY_DOWN"),
        function()
            MoveSelectedDiscovery(1)
        end
    )
    tab.btnMoveDiscoveryDown:SetAnchor(TOPLEFT, discBody, TOPLEFT, 478, 36)
end

function EditorSections.BuildDiscoveryInputs(tab, discBody, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop
    local CreateCheckButton = Addon.JournalWidgets.CreateCheckButton

    local function SetDiscRad(radius)
        local draft = Addon.QuestRepository:GetDraft()
        local idx = tab.selectedDiscoveryIndex
        if idx and draft.discoveries and draft.discoveries[idx] then
            Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { radius = radius })
        else
            Addon.QuestRepository:UpdateDraftFields({ discoveryRadius = radius })
        end
    end

    local discRadDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DiscRadDropdown", discBody, "ZO_ComboBox")
    discRadDropdown:SetDimensions(220, 28)
    discRadDropdown:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 36)
    tab.discRadDropdown = discRadDropdown

    tab.discRadComboBox = PopulateRadiusComboBox(discRadDropdown, Addon.Constants.DISCOVERY_RADIUS, "discRadius", function(radiusVal)
        SetDiscRad(radiusVal)
    end)

    tab.chkDiscoveryRequired = CreateCheckButton(
        panelName .. "_ChkDiscoveryRequired", discBody,
        Addon.Locale:Get("CHK_OBJECTIVE_REQUIRED"),
        function(isChecked)
            local idx = tab.selectedDiscoveryIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { required = isChecked })
            end
        end
    )
    tab.chkDiscoveryRequired:SetAnchor(TOPLEFT, discBody, TOPLEFT, 232, 40)

    tab.chkDiscoverySequential = CreateCheckButton(
        panelName .. "_ChkDiscoverySequential", discBody,
        Addon.Locale:Get("CHK_DISCOVERY_SEQUENTIAL"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ sequentialDiscoveries = isChecked })
        end
    )
    tab.chkDiscoverySequential:SetAnchor(TOPLEFT, discBody, TOPLEFT, 2, 72)

    local lblDiscoveryMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscoveryMsg", discBody, CT_LABEL)
    lblDiscoveryMsg:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 100)
    if lblDiscoveryMsg.SetFont then lblDiscoveryMsg:SetFont("ZoFontGameBold") end
    lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG"))
    tab.lblDiscoveryMsg = lblDiscoveryMsg

    local discMsgBg, discMsgEdit = CreateEditBox(
        panelName .. "_DiscoveryMsgEdit", discBody, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDiscoveryIndex
            if idx and draft.discoveries and draft.discoveries[idx] then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { message = val }, true)
                Addon.JournalEditorPane.RefreshDiscoveryDropdown(tab, draft)
                Addon.JournalEditorPane.RefreshDiscoveryMessageIndicator(tab, draft)
                Addon.JournalEditorPane.LayoutSections(tab)
            else
                Addon.QuestRepository:UpdateDraftFields({ discoveryMessage = val }, true)
            end
        end
    )
    discMsgBg:SetAnchor(TOPLEFT, discBody, TOPLEFT, 0, 122)
    tab.discoveryMsgBg = discMsgBg
    tab.discoveryMsgEdit = discMsgEdit

    local limits = Addon.Constants.TEXT_LIMITS
    local neutralCenter = { 0.08, 0.08, 0.11, 0.78 }
    local neutralEdge = { 0.42, 0.36, 0.22, 0.65 }

    local discParchHeaderBg = WINDOW_MANAGER:CreateControl(panelName .. "_DiscParchmentHeaderBg", discBody, CT_BACKDROP)
    discParchHeaderBg:SetDimensions(510, 30)
    discParchHeaderBg:SetAnchor(TOPLEFT, discMsgBg, BOTTOMLEFT, 0, 8)
    discParchHeaderBg:SetCenterColor(neutralCenter[1], neutralCenter[2], neutralCenter[3], neutralCenter[4])
    discParchHeaderBg:SetEdgeColor(neutralEdge[1], neutralEdge[2], neutralEdge[3], neutralEdge[4])

    local discParchHeaderBtn = WINDOW_MANAGER:CreateControl(panelName .. "_BtnDiscParchmentAccordion", discParchHeaderBg, CT_BUTTON)
    discParchHeaderBtn:SetDimensions(510, 30)
    discParchHeaderBtn:SetAnchor(TOPLEFT, discParchHeaderBg, TOPLEFT, 8, 0)
    if discParchHeaderBtn.SetFont then discParchHeaderBtn:SetFont("ZoFontGameBold") end
    if discParchHeaderBtn.SetHorizontalAlignment then discParchHeaderBtn:SetHorizontalAlignment(TEXT_ALIGN_LEFT) end
    if discParchHeaderBtn.SetVerticalAlignment then discParchHeaderBtn:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
    discParchHeaderBtn:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DEFAULT_CLICK)
        if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDiscoveryAccordion then
            Addon.JournalEditorPane.ToggleDiscoveryAccordion(tab, "parchment")
        end
    end)

    local discParchContainer = WINDOW_MANAGER:CreateControl(panelName .. "_DiscParchmentBodyContainer", discBody, CT_SCROLL)
    discParchContainer:SetDimensions(510, 0)
    discParchContainer:SetAnchor(TOPLEFT, discParchHeaderBg, BOTTOMLEFT, 0, 2)
    discParchContainer:SetAlpha(0)
    discParchContainer:SetHidden(true)
    local discParchTimeline = ANIMATION_MANAGER:CreateTimelineFromVirtual("ZO_TreeOpenAnimation", discParchContainer)

    tab.discParchmentHeaderBg = discParchHeaderBg
    tab.btnDiscParchmentAccordion = discParchHeaderBtn
    tab.discParchmentBodyContainer = discParchContainer
    tab.discParchmentTimeline = discParchTimeline
    tab.discParchmentOpenPercentage = 0
    tab.discParchmentIsOpen = false

    tab.chkDiscParchmentEnabled = CreateCheckButton(
        panelName .. "_ChkDiscParchmentEnabled", discParchContainer,
        Addon.Locale:Get("OPT_DISCOVERY_PARCHMENT_ENABLED"),
        function(isChecked)
            local idx = tab.selectedDiscoveryIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentEnabled = isChecked })
            end
        end
    )
    tab.chkDiscParchmentEnabled:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 2, 6)

    local lblDiscParchmentMedium = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentMedium", discParchContainer, CT_LABEL)
    lblDiscParchmentMedium:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 0, 34)
    if lblDiscParchmentMedium.SetFont then lblDiscParchmentMedium:SetFont("ZoFontGameBold") end
    lblDiscParchmentMedium:SetText(Addon.Locale:Get("LABEL_PARCHMENT_MEDIUM"))
    tab.lblDiscParchmentMedium = lblDiscParchmentMedium

    local discParchmentDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DiscParchmentMediumDropdown", discParchContainer, "ZO_ComboBox")
    discParchmentDropdown:SetDimensions(510, 28)
    discParchmentDropdown:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 0, 56)
    tab.discParchmentMediumDropdown = discParchmentDropdown

    local discParchmentCombo = ZO_ComboBox_ObjectFromContainer(discParchmentDropdown)
    if discParchmentCombo then
        discParchmentCombo:SetSortsItems(false)
        for _, opt in ipairs(Addon.Constants.PARCHMENT_MEDIUMS or {}) do
            local entry = discParchmentCombo:CreateItemEntry(Addon.Locale:Get(opt.localeKey), function()
                local idx = tab.selectedDiscoveryIndex
                if idx then
                    Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentMedium = opt.id })
                end
            end)
            entry.parchmentMedium = opt.id
            discParchmentCombo:AddItem(entry)
        end
        tab.discParchmentMediumComboBox = discParchmentCombo
    end

    local lblDiscParchmentTitle = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentTitle", discParchContainer, CT_LABEL)
    lblDiscParchmentTitle:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 0, 92)
    if lblDiscParchmentTitle.SetFont then lblDiscParchmentTitle:SetFont("ZoFontGameBold") end
    lblDiscParchmentTitle:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_TITLE"))
    tab.lblDiscParchmentTitle = lblDiscParchmentTitle

    local discParchmentTitleBg, discParchmentTitleEdit = CreateEditBox(
        panelName .. "_DiscParchmentTitleEdit", discParchContainer, 510, 30, limits.DIALOGUE_PARCHMENT_TITLE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDiscoveryIndex
            if idx and draft.discoveries and draft.discoveries[idx] then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentTitle = val }, true)
            end
        end
    )
    discParchmentTitleBg:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 0, 114)
    tab.discParchmentTitleBg = discParchmentTitleBg
    tab.discParchmentTitleEdit = discParchmentTitleEdit

    local lblDiscParchmentBody = WINDOW_MANAGER:CreateControl(panelName .. "_LblDiscParchmentBody", discParchContainer, CT_LABEL)
    lblDiscParchmentBody:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 0, 152)
    if lblDiscParchmentBody.SetFont then lblDiscParchmentBody:SetFont("ZoFontGameBold") end
    lblDiscParchmentBody:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_BODY"))
    tab.lblDiscParchmentBody = lblDiscParchmentBody

    local discParchmentBodyBg, discParchmentBodyEdit = CreateEditBox(
        panelName .. "_DiscParchmentBodyEdit", discParchContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, limits.DIALOGUE_PARCHMENT_BODY, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDiscoveryIndex
            if idx and draft.discoveries and draft.discoveries[idx] then
                Addon.QuestRepository:UpdateDraftDiscoveryPoint(idx, { parchmentBody = val }, true)
            end
        end
    )
    discParchmentBodyBg:SetAnchor(TOPLEFT, discParchContainer, TOPLEFT, 0, 174)
    tab.discParchmentBodyBg = discParchmentBodyBg
    tab.discParchmentBodyEdit = discParchmentBodyEdit
end

function EditorSections.BuildDialogueControls(tab, dlgBody, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton

    local lblLastNpc = WINDOW_MANAGER:CreateControl(panelName .. "_LblLastNpc", dlgBody, CT_LABEL)
    lblLastNpc:SetDimensions(506, 22)
    lblLastNpc:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 4, 0)
    if lblLastNpc.SetFont then lblLastNpc:SetFont("ZoFontGame") end
    tab.lblLastNpc = lblLastNpc

    tab.btnAddLastNpc = CreateStyledButton(panelName .. "_BtnAddLastNpc", dlgBody, 115, 28, Addon.Locale:Get("BTN_ADD_LAST_NPC"), function()
        local preDraft = Addon.QuestRepository:GetDraft()
        local isFirst = #(preDraft.dialogues or {}) == 0
        local initResp = (isFirst and tab.dlgResponseEdit and tab.dlgResponseEdit:GetText()) or ""
        local initClue = (isFirst and tab.clueEdit and tab.clueEdit:GetText()) or ""
        local _, resultOrErr = Addon.QuestRepository:AddDraftDialogueFromLastNpc(initResp, initClue)
        if type(resultOrErr) == "number" then
            tab.selectedDialogueIndex = resultOrErr
            local entry = (Addon.QuestRepository:GetDraft().dialogues or {})[resultOrErr]
            if entry then
                Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_DIALOGUE_ADDED", entry.npcName), false)
                if Addon.TargetCapture and Addon.TargetCapture.NotifyCaptureValidationWarning then
                    Addon.TargetCapture:NotifyCaptureValidationWarning(Addon.QuestRepository:GetDraft())
                end
            end
            tab:RefreshEditorPane()
        elseif type(resultOrErr) == "string" then
            Addon.Announcements:ShowAlert(resultOrErr, true)
        end
    end)
    tab.btnAddLastNpc:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 0, 24)

    local dialogueDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DialogueDropdown", dlgBody, "ZO_ComboBox")
    dialogueDropdown:SetDimensions(318, 28)
    dialogueDropdown:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 120, 24)
    tab.dialogueDropdown = dialogueDropdown

    local dialogueCombo = ZO_ComboBox_ObjectFromContainer(dialogueDropdown)
    if dialogueCombo then
        dialogueCombo:SetSortsItems(false)
        tab.dialogueComboBox = dialogueCombo
    end

    tab.btnRemoveDialogue = CreateIconButton(
        panelName .. "_BtnRemoveDialogue", dlgBody, 28,
        "/esoui/art/buttons/decline_up.dds",
        "/esoui/art/buttons/decline_down.dds",
        "/esoui/art/buttons/decline_over.dds",
        "/esoui/art/buttons/decline_disabled.dds",
        Addon.Locale:Get("TOOLTIP_REMOVE_DIALOGUE"),
        function()
            local idx = tab.selectedDialogueIndex
            if not idx then return end
            Addon.QuestRepository:RemoveDraftDialogue(idx)
            local count = #(Addon.QuestRepository:GetDraft().dialogues or {})
            tab.selectedDialogueIndex = (count > 0) and math.min(idx, count) or nil
            tab:RefreshEditorPane()
        end
    )
    tab.btnRemoveDialogue:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 444, 24)

    tab.btnClearDialogues = CreateIconButton(
        panelName .. "_BtnClearDialogues", dlgBody, 28,
        "/esoui/art/inventory/inventory_tabicon_trash_up.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_down.dds",
        "/esoui/art/inventory/inventory_tabicon_trash_over.dds",
        nil,
        Addon.Locale:Get("TOOLTIP_CLEAR_DIALOGUES"),
        function()
            tab.selectedDialogueIndex = nil
            Addon.QuestRepository:ClearDraftDialogues()
        end
    )
    tab.btnClearDialogues:SetAnchor(TOPLEFT, dlgBody, TOPLEFT, 478, 24)
end

local function CreateDialogueAccordion(dlgBody, panelName, suffix, anchorTarget, anchorPoint, anchorOffsetY, centerColor, edgeColor, onToggle)
    local headerBg = WINDOW_MANAGER:CreateControl(panelName .. "_Dlg" .. suffix .. "HeaderBg", dlgBody, CT_BACKDROP)
    headerBg:SetDimensions(510, 30)
    headerBg:SetAnchor(TOPLEFT, anchorTarget, anchorPoint, 0, anchorOffsetY)
    headerBg:SetCenterColor(centerColor[1], centerColor[2], centerColor[3], centerColor[4])
    headerBg:SetEdgeColor(edgeColor[1], edgeColor[2], edgeColor[3], edgeColor[4])

    local headerBtn = WINDOW_MANAGER:CreateControl(panelName .. "_BtnDlg" .. suffix .. "Accordion", headerBg, CT_BUTTON)
    headerBtn:SetDimensions(510, 30)
    headerBtn:SetAnchor(TOPLEFT, headerBg, TOPLEFT, 8, 0)
    if headerBtn.SetFont then headerBtn:SetFont("ZoFontGameBold") end
    if headerBtn.SetHorizontalAlignment then headerBtn:SetHorizontalAlignment(TEXT_ALIGN_LEFT) end
    if headerBtn.SetVerticalAlignment then headerBtn:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
    headerBtn:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DEFAULT_CLICK)
        onToggle()
    end)

    local container = WINDOW_MANAGER:CreateControl(panelName .. "_Dlg" .. suffix .. "BodyContainer", dlgBody, CT_SCROLL)
    container:SetDimensions(510, 0)
    container:SetAnchor(TOPLEFT, headerBg, BOTTOMLEFT, 0, 2)
    container:SetAlpha(0)
    container:SetHidden(true)
    local timeline = ANIMATION_MANAGER:CreateTimelineFromVirtual("ZO_TreeOpenAnimation", container)

    return headerBg, headerBtn, container, timeline
end

function EditorSections.BuildDialogueInputs(tab, dlgBody, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop
    local CreateCheckButton = Addon.JournalWidgets.CreateCheckButton
    local limits = Addon.Constants.TEXT_LIMITS
    local neutralCenter = { 0.08, 0.08, 0.11, 0.78 }
    local neutralEdge = { 0.42, 0.36, 0.22, 0.65 }
    local vampireCenter = { 0.10, 0.06, 0.08, 0.78 }
    local vampireEdge = { 0.48, 0.24, 0.28, 0.65 }

    local mainHeaderBg, mainHeaderBtn, mainContainer, mainTimeline = CreateDialogueAccordion(
        dlgBody, panelName, "Main", dlgBody, TOPLEFT, 60, neutralCenter, neutralEdge,
        function()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDialogueAccordion then
                Addon.JournalEditorPane.ToggleDialogueAccordion(tab, "main")
            end
        end
    )
    mainContainer:SetAlpha(1)
    mainContainer:SetHidden(false)
    tab.dlgMainHeaderBg = mainHeaderBg
    tab.btnDlgMainAccordion = mainHeaderBtn
    tab.dlgMainBodyContainer = mainContainer
    tab.dlgMainTimeline = mainTimeline
    tab.dlgMainOpenPercentage = 1
    tab.dlgMainIsOpen = true

    tab.chkDialogueRequired = CreateCheckButton(
        panelName .. "_ChkDialogueRequired", mainContainer,
        Addon.Locale:Get("CHK_OBJECTIVE_REQUIRED"),
        function(isChecked)
            local idx = tab.selectedDialogueIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { required = isChecked })
            end
        end
    )
    tab.chkDialogueRequired:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 2, 6)

    local lblClue = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputClue", mainContainer, CT_LABEL)
    lblClue:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 34)
    if lblClue.SetFont then lblClue:SetFont("ZoFontGameBold") end
    lblClue:SetText(Addon.Locale:Get("LABEL_INPUT_CLUE"))
    tab.lblInputClue = lblClue

    local clueBg, clueEdit = CreateEditBox(
        panelName .. "_ClueEdit", mainContainer, 510, 30, Addon.Constants.TEXT_LIMITS.DIALOGUE_OPTION, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { clue = val }, true)
            end
        end
    )
    clueBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 56)
    tab.clueBg = clueBg
    tab.clueEdit = clueEdit

    local lblDlgResponse = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgResponse", mainContainer, CT_LABEL)
    lblDlgResponse:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 96)
    if lblDlgResponse.SetFont then lblDlgResponse:SetFont("ZoFontGameBold") end
    lblDlgResponse:SetText(Addon.Locale:Get("LABEL_DIALOGUE_RESPONSE"))
    tab.lblDlgResponse = lblDlgResponse

    local dlgResponseBg, dlgResponseEdit = CreateEditBox(
        panelName .. "_DlgResponseEdit", mainContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, Addon.Constants.TEXT_LIMITS.DIALOGUE_RESPONSE, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { response = val }, true)
            end
        end
    )
    dlgResponseBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 118)
    tab.dlgResponseBg = dlgResponseBg
    tab.dlgResponseEdit = dlgResponseEdit

    local lblDlgAnnouncement = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgAnnouncement", mainContainer, CT_LABEL)
    lblDlgAnnouncement:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 268)
    if lblDlgAnnouncement.SetFont then lblDlgAnnouncement:SetFont("ZoFontGameBold") end
    lblDlgAnnouncement:SetText(Addon.Locale:Get("LABEL_DIALOGUE_ANNOUNCEMENT"))
    tab.lblDlgAnnouncement = lblDlgAnnouncement

    local dlgAnnouncementBg, dlgAnnouncementEdit = CreateEditBox(
        panelName .. "_DlgAnnouncementEdit", mainContainer, 510, 30, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                local resolved = Addon.QuestDraftStore:ResolveDialogueAnnouncementInput(draft.dialogues[idx].npcName, val)
                Addon.QuestRepository:UpdateDraftDialogue(idx, { announcementMessage = resolved }, true)
            end
        end
    )
    dlgAnnouncementBg:SetAnchor(TOPLEFT, mainContainer, TOPLEFT, 0, 290)
    tab.dlgAnnouncementBg = dlgAnnouncementBg
    tab.dlgAnnouncementEdit = dlgAnnouncementEdit

    local vampireHeaderBg, vampireHeaderBtn, vampireContainer, vampireTimeline = CreateDialogueAccordion(
        dlgBody, panelName, "Vampire", mainContainer, BOTTOMLEFT, 8, vampireCenter, vampireEdge,
        function()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDialogueAccordion then
                Addon.JournalEditorPane.ToggleDialogueAccordion(tab, "vampire")
            end
        end
    )
    tab.dlgVampireHeaderBg = vampireHeaderBg
    tab.btnDlgVampireAccordion = vampireHeaderBtn
    tab.dlgVampireBodyContainer = vampireContainer
    tab.dlgVampireTimeline = vampireTimeline
    tab.dlgVampireOpenPercentage = 0
    tab.dlgVampireIsOpen = false

    tab.chkDlgVampireAltEnabled = CreateCheckButton(
        panelName .. "_ChkDlgVampireAltEnabled", vampireContainer,
        Addon.Locale:Get("OPT_DIALOGUE_VAMPIRE_ALT_ENABLED"),
        function(isChecked)
            local idx = tab.selectedDialogueIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { vampireAltEnabled = isChecked })
            end
        end
    )
    tab.chkDlgVampireAltEnabled:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 2, 6)

    local lblDlgVampireAltText = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgVampireAltText", vampireContainer, CT_LABEL)
    lblDlgVampireAltText:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 34)
    if lblDlgVampireAltText.SetFont then lblDlgVampireAltText:SetFont("ZoFontGameBold") end
    lblDlgVampireAltText:SetText(Addon.Locale:Get("LABEL_DIALOGUE_VAMPIRE_ALT_TEXT"))
    tab.lblDlgVampireAltText = lblDlgVampireAltText

    local dlgVampireAltTextBg, dlgVampireAltTextEdit = CreateEditBox(
        panelName .. "_DlgVampireAltTextEdit", vampireContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, limits.DIALOGUE_VAMPIRE_ALT_TEXT, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { vampireAltText = val }, true)
            end
        end
    )
    dlgVampireAltTextBg:SetAnchor(TOPLEFT, vampireContainer, TOPLEFT, 0, 56)
    dlgVampireAltTextBg:SetCenterColor(0.10, 0.06, 0.08, 0.78)
    dlgVampireAltTextBg:SetEdgeColor(0.48, 0.24, 0.28, 0.65)
    tab.dlgVampireAltTextBg = dlgVampireAltTextBg
    tab.dlgVampireAltTextEdit = dlgVampireAltTextEdit

    local parchmentHeaderBg, parchmentHeaderBtn, parchmentContainer, parchmentTimeline = CreateDialogueAccordion(
        dlgBody, panelName, "Parchment", vampireContainer, BOTTOMLEFT, 8, neutralCenter, neutralEdge,
        function()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.ToggleDialogueAccordion then
                Addon.JournalEditorPane.ToggleDialogueAccordion(tab, "parchment")
            end
        end
    )
    tab.dlgParchmentHeaderBg = parchmentHeaderBg
    tab.btnDlgParchmentAccordion = parchmentHeaderBtn
    tab.dlgParchmentBodyContainer = parchmentContainer
    tab.dlgParchmentTimeline = parchmentTimeline
    tab.dlgParchmentOpenPercentage = 0
    tab.dlgParchmentIsOpen = false

    tab.chkDlgParchmentEnabled = CreateCheckButton(
        panelName .. "_ChkDlgParchmentEnabled", parchmentContainer,
        Addon.Locale:Get("OPT_DIALOGUE_PARCHMENT_ENABLED"),
        function(isChecked)
            local idx = tab.selectedDialogueIndex
            if idx then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentEnabled = isChecked })
            end
        end
    )
    tab.chkDlgParchmentEnabled:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 2, 6)

    local lblDlgParchmentMedium = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentMedium", parchmentContainer, CT_LABEL)
    lblDlgParchmentMedium:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 34)
    if lblDlgParchmentMedium.SetFont then lblDlgParchmentMedium:SetFont("ZoFontGameBold") end
    lblDlgParchmentMedium:SetText(Addon.Locale:Get("LABEL_PARCHMENT_MEDIUM"))
    tab.lblDlgParchmentMedium = lblDlgParchmentMedium

    local dlgParchmentDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DlgParchmentMediumDropdown", parchmentContainer, "ZO_ComboBox")
    dlgParchmentDropdown:SetDimensions(510, 28)
    dlgParchmentDropdown:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 56)
    tab.dlgParchmentMediumDropdown = dlgParchmentDropdown

    local dlgParchmentCombo = ZO_ComboBox_ObjectFromContainer(dlgParchmentDropdown)
    if dlgParchmentCombo then
        dlgParchmentCombo:SetSortsItems(false)
        for _, opt in ipairs(Addon.Constants.PARCHMENT_MEDIUMS or {}) do
            local entry = dlgParchmentCombo:CreateItemEntry(Addon.Locale:Get(opt.localeKey), function()
                local idx = tab.selectedDialogueIndex
                if idx then
                    Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentMedium = opt.id })
                end
            end)
            entry.parchmentMedium = opt.id
            dlgParchmentCombo:AddItem(entry)
        end
        tab.dlgParchmentMediumComboBox = dlgParchmentCombo
    end

    local lblDlgParchmentTitle = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentTitle", parchmentContainer, CT_LABEL)
    lblDlgParchmentTitle:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 92)
    if lblDlgParchmentTitle.SetFont then lblDlgParchmentTitle:SetFont("ZoFontGameBold") end
    lblDlgParchmentTitle:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_TITLE"))
    tab.lblDlgParchmentTitle = lblDlgParchmentTitle

    local dlgParchmentTitleBg, dlgParchmentTitleEdit = CreateEditBox(
        panelName .. "_DlgParchmentTitleEdit", parchmentContainer, 510, 30, limits.DIALOGUE_PARCHMENT_TITLE, false,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentTitle = val }, true)
            end
        end
    )
    dlgParchmentTitleBg:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 114)
    tab.dlgParchmentTitleBg = dlgParchmentTitleBg
    tab.dlgParchmentTitleEdit = dlgParchmentTitleEdit

    local lblDlgParchmentBody = WINDOW_MANAGER:CreateControl(panelName .. "_LblDlgParchmentBody", parchmentContainer, CT_LABEL)
    lblDlgParchmentBody:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 152)
    if lblDlgParchmentBody.SetFont then lblDlgParchmentBody:SetFont("ZoFontGameBold") end
    lblDlgParchmentBody:SetText(Addon.Locale:Get("LABEL_DIALOGUE_PARCHMENT_BODY"))
    tab.lblDlgParchmentBody = lblDlgParchmentBody

    local dlgParchmentBodyBg, dlgParchmentBodyEdit = CreateEditBox(
        panelName .. "_DlgParchmentBodyEdit", parchmentContainer, 510, Addon.JournalWidgets.MULTILINE_EDIT_HEIGHT, limits.DIALOGUE_PARCHMENT_BODY, true,
        function(val)
            local draft = Addon.QuestRepository:GetDraft()
            local idx = tab.selectedDialogueIndex
            if idx and draft.dialogues and draft.dialogues[idx] then
                Addon.QuestRepository:UpdateDraftDialogue(idx, { parchmentBody = val }, true)
            end
        end
    )
    dlgParchmentBodyBg:SetAnchor(TOPLEFT, parchmentContainer, TOPLEFT, 0, 174)
    tab.dlgParchmentBodyBg = dlgParchmentBodyBg
    tab.dlgParchmentBodyEdit = dlgParchmentBodyEdit
end

function EditorSections.BuildFlowSection(tab, flowBody, panelName)
    local CreateIconButton = Addon.JournalWidgets.CreateIconButton
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton

    local lblFlowHeader = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowHeader", flowBody, CT_LABEL)
    lblFlowHeader:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 0)
    if lblFlowHeader.SetFont then lblFlowHeader:SetFont("ZoFontGameBold") end
    lblFlowHeader:SetText(Addon.Locale:Get("LABEL_FLOW_SECTION"))
    tab.lblFlowHeader = lblFlowHeader

    local lblFlowColumns = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowColumns", flowBody, CT_LABEL)
    lblFlowColumns:SetDimensions(510, 16)
    lblFlowColumns:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 20)
    if lblFlowColumns.SetFont then lblFlowColumns:SetFont("ZoFontGameSmall") end
    if lblFlowColumns.SetColor then lblFlowColumns:SetColor(0.76, 0.76, 0.76, 1) end
    lblFlowColumns:SetText(string.format(
        Addon.Locale:Get("FLOW_COLUMNS_FORMAT"),
        Addon.Locale:Get("LABEL_FLOW_COL_POSITION"),
        Addon.Locale:Get("LABEL_FLOW_COL_TYPE"),
        Addon.Locale:Get("LABEL_FLOW_COL_LOCATION"),
        Addon.Locale:Get("LABEL_FLOW_COL_SUMMARY")
    ))
    tab.lblFlowColumns = lblFlowColumns

    local lblFlowEmpty = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowEmpty", flowBody, CT_LABEL)
    lblFlowEmpty:SetDimensions(510, 40)
    lblFlowEmpty:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 40)
    if lblFlowEmpty.SetFont then lblFlowEmpty:SetFont("ZoFontGameSmall") end
    lblFlowEmpty:SetText(Addon.Locale:Get("LABEL_FLOW_EMPTY"))
    tab.lblFlowEmpty = lblFlowEmpty

    local lblFlowDetail = WINDOW_MANAGER:CreateControl(panelName .. "_LblFlowDetail", flowBody, CT_LABEL)
    lblFlowDetail:SetDimensions(510, 22)
    lblFlowDetail:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 40)
    if lblFlowDetail.SetFont then lblFlowDetail:SetFont("ZoFontGameSmall") end
    if lblFlowDetail.SetMaxLineCount then lblFlowDetail:SetMaxLineCount(1) end
    if lblFlowDetail.SetWrapMode then lblFlowDetail:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    tab.lblFlowDetail = lblFlowDetail

    local function MoveSelectedFlow(delta)
        local idx = tab.selectedFlowIndex
        if not idx then return end
        local _, newIdx = Addon.QuestRepository:MoveDraftFlowStep(idx, delta, true)
        if newIdx then
            tab.selectedFlowIndex = newIdx
            tab:RefreshEditorPane()
        end
    end

    tab.btnMoveFlowUp = CreateIconButton(
        panelName .. "_BtnMoveFlowUp", flowBody, 28,
        "/esoui/art/buttons/large_uparrow_up.dds",
        "/esoui/art/buttons/large_uparrow_down.dds",
        "/esoui/art/buttons/large_uparrow_over.dds",
        "/esoui/art/buttons/large_uparrow_disabled.dds",
        string.format(Addon.Locale:Get("TOOLTIP_MOVE_FLOW_UP"), Addon.Locale:Get("BTN_FLOW_MOVE_UP")),
        function() MoveSelectedFlow(-1) end
    )
    tab.btnMoveFlowUp:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 0, 40)

    tab.btnMoveFlowDown = CreateIconButton(
        panelName .. "_BtnMoveFlowDown", flowBody, 28,
        "/esoui/art/buttons/large_downarrow_up.dds",
        "/esoui/art/buttons/large_downarrow_down.dds",
        "/esoui/art/buttons/large_downarrow_over.dds",
        "/esoui/art/buttons/large_downarrow_disabled.dds",
        string.format(Addon.Locale:Get("TOOLTIP_MOVE_FLOW_DOWN"), Addon.Locale:Get("BTN_FLOW_MOVE_DOWN")),
        function() MoveSelectedFlow(1) end
    )
    tab.btnMoveFlowDown:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 34, 40)

    tab.btnFlowPreviewMap = CreateStyledButton(
        panelName .. "_BtnFlowPreviewMap", flowBody, 190, 28,
        Addon.Locale:Get("BTN_FLOW_PREVIEW_MAP"),
        function()
            local idx = tab.selectedFlowIndex
            if not idx then return end
            local draft = Addon.QuestRepository:GetDraft()
            if Addon.JournalEditorPane and Addon.JournalEditorPane.CanPreviewFlowStep
                and not Addon.JournalEditorPane.CanPreviewFlowStep(tab, draft, idx) then
                return
            end
            Addon.WorldMapArea:ShowQuestOnMap(draft, { mode = "editor", flowIndex = idx })
        end
    )
    tab.btnFlowPreviewMap:SetAnchor(TOPLEFT, flowBody, TOPLEFT, 68, 40)
    tab.btnFlowPreviewMap:SetHandler("OnMouseEnter", function(ctrl)
        ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get("TOOLTIP_FLOW_PREVIEW_MAP"))
    end)
    tab.btnFlowPreviewMap:SetHandler("OnMouseExit", function()
        ZO_Tooltips_HideTextTooltip()
    end)
end

function EditorSections.BuildRulesSection(tab, rulesBody, panelName)
    local lblStealth = WINDOW_MANAGER:CreateControl(panelName .. "_LblStealthMode", rulesBody, CT_LABEL)
    lblStealth:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 0)
    if lblStealth.SetFont then lblStealth:SetFont("ZoFontGameBold") end
    lblStealth:SetText(Addon.Locale:Get("LABEL_STEALTH_MODE"))
    tab.lblStealthMode = lblStealth

    local stealthDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_StealthDropdown", rulesBody, "ZO_ComboBox")
    stealthDropdown:SetDimensions(510, 28)
    stealthDropdown:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 22)
    tab.stealthDropdown = stealthDropdown

    local combo = ZO_ComboBox_ObjectFromContainer(stealthDropdown)
    if combo then
        combo:SetSortsItems(false)
        local modes = Addon.Constants.STEALTH_MODE
        local options = {
            { mode = modes.DISABLED, label = Addon.Locale:Get("OPT_STEALTH_DISABLED") },
            { mode = modes.OPTIONAL, label = Addon.Locale:Get("OPT_STEALTH_OPTIONAL") },
            { mode = modes.REQUIRED, label = Addon.Locale:Get("OPT_STEALTH_REQUIRED") },
        }
        for _, opt in ipairs(options) do
            local entry = combo:CreateItemEntry(opt.label, function()
                Addon.QuestRepository:UpdateDraftFields({ stealthMode = opt.mode })
            end)
            entry.stealthMode = opt.mode
            combo:AddItem(entry)
        end
        tab.stealthComboBox = combo
    end

    local rulesDivider1 = WINDOW_MANAGER:CreateControl(panelName .. "_OptionsDivider1", rulesBody, CT_TEXTURE)
    rulesDivider1:SetDimensions(510, 4)
    rulesDivider1:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 0, 62)
    rulesDivider1:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    if rulesDivider1.SetAlpha then rulesDivider1:SetAlpha(0.5) end
    tab.optionsDivider1 = rulesDivider1

    tab.chkHideMapArea = Addon.JournalWidgets.CreateCheckButton(
        panelName .. "_ChkHideMapArea", rulesBody,
        Addon.Locale:Get("OPT_HIDE_MAP_AREA"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ recommendHideMapAreas = isChecked })
        end
    )
    tab.chkHideMapArea:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 2, 76)

    tab.chkAllowCoop = Addon.JournalWidgets.CreateCheckButton(
        panelName .. "_ChkAllowCoop", rulesBody,
        Addon.Locale:Get("OPT_ALLOW_COOP"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ allowCoop = isChecked })
        end
    )
    tab.chkAllowCoop:SetAnchor(TOPLEFT, rulesBody, TOPLEFT, 2, 106)
end

function EditorSections.BuildPresentationSection(tab, presBody, panelName)
    local CreateEditBox = Addon.JournalWidgets.CreateEditBoxWithBackdrop

    local lblCompletionMsg = WINDOW_MANAGER:CreateControl(panelName .. "_LblInputCompletionMsg", presBody, CT_LABEL)
    lblCompletionMsg:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 0)
    if lblCompletionMsg.SetFont then lblCompletionMsg:SetFont("ZoFontGameBold") end
    lblCompletionMsg:SetText(Addon.Locale:Get("LABEL_INPUT_COMPLETION_MSG"))
    tab.lblInputCompletionMsg = lblCompletionMsg

    local compBg, compEdit = CreateEditBox(
        panelName .. "_CompletionEdit", presBody, 510, 64, Addon.Constants.TEXT_LIMITS.SHORT_MESSAGE, true,
        function(val) Addon.QuestRepository:UpdateDraftFields({ completionMessage = val }, true) end
    )
    compBg:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 22)
    tab.completionBg = compBg
    tab.completionEdit = compEdit

    local presDivider = WINDOW_MANAGER:CreateControl(panelName .. "_OptionsDivider2", presBody, CT_TEXTURE)
    presDivider:SetDimensions(510, 4)
    presDivider:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 98)
    presDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    if presDivider.SetAlpha then presDivider:SetAlpha(0.5) end
    tab.optionsDivider2 = presDivider

    tab.chkParchmentEnabled = Addon.JournalWidgets.CreateCheckButton(
        panelName .. "_ChkParchmentEnabled", presBody,
        Addon.Locale:Get("OPT_PARCHMENT_ENABLED"),
        function(isChecked)
            Addon.QuestRepository:UpdateDraftFields({ parchmentEnabled = isChecked })
        end
    )
    tab.chkParchmentEnabled:SetAnchor(TOPLEFT, presBody, TOPLEFT, 2, 112)

    local lblParchment = WINDOW_MANAGER:CreateControl(panelName .. "_LblParchmentMedium", presBody, CT_LABEL)
    lblParchment:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 142)
    if lblParchment.SetFont then lblParchment:SetFont("ZoFontGameBold") end
    lblParchment:SetText(Addon.Locale:Get("LABEL_PARCHMENT_MEDIUM"))
    tab.lblParchmentMedium = lblParchment

    local parchmentDropdown = WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_ParchmentMediumDropdown", presBody, "ZO_ComboBox")
    parchmentDropdown:SetDimensions(510, 28)
    parchmentDropdown:SetAnchor(TOPLEFT, presBody, TOPLEFT, 0, 164)
    tab.parchmentMediumDropdown = parchmentDropdown

    local parchmentCombo = ZO_ComboBox_ObjectFromContainer(parchmentDropdown)
    if parchmentCombo then
        parchmentCombo:SetSortsItems(false)
        for _, opt in ipairs(Addon.Constants.PARCHMENT_MEDIUMS or {}) do
            local entry = parchmentCombo:CreateItemEntry(Addon.Locale:Get(opt.localeKey), function()
                Addon.QuestRepository:UpdateDraftFields({ parchmentMedium = opt.id })
            end)
            entry.parchmentMedium = opt.id
            parchmentCombo:AddItem(entry)
        end
        tab.parchmentMediumComboBox = parchmentCombo
    end
end

function EditorSections.BuildFooterButtons(tab, pane, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton

    tab.btnSaveEditor = CreateStyledButton(panelName .. "_BtnSaveEditor", pane, 180, 34, Addon.Locale:Get("BTN_SAVE"), function()
        tab:OnSaveDraftClicked()
    end)
    tab.btnSaveEditor:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 514)

    local sizeLbl = WINDOW_MANAGER:CreateControl(panelName .. "_EditorSizeLbl", pane, CT_LABEL)
    sizeLbl:SetDimensions(346, 34)
    sizeLbl:SetAnchor(TOPLEFT, pane, TOPLEFT, 192, 514)
    if sizeLbl.SetFont then sizeLbl:SetFont("ZoFontGameBold") end
    if sizeLbl.SetColor then sizeLbl:SetColor(0.91, 0.83, 0.63, 1) end
    if sizeLbl.SetHorizontalAlignment then sizeLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    if sizeLbl.SetVerticalAlignment then sizeLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER) end
    if sizeLbl.SetMaxLineCount then sizeLbl:SetMaxLineCount(1) end
    tab.editorSizeLabel = sizeLbl
end
