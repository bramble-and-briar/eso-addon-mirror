-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0011-flujo-solo-correo-1-a-1-y-eliminacion-codigos-manuales.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalDetailPane = {}
local DetailPane = Addon.JournalDetailPane

local function CreateDetailScrollContainer(tab, pane, panelName)
    local scrollContainer = WINDOW_MANAGER.CreateControlFromVirtual
        and WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_DetailScroll", pane, "ZO_ScrollContainer")
        or nil
    local contentParent = pane
    if scrollContainer then
        scrollContainer:SetDimensions(550, 565)
        scrollContainer:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 0)
        scrollContainer:SetAnchor(BOTTOMRIGHT, pane, BOTTOMRIGHT, 0, -5)
        local scrollChild = scrollContainer.GetNamedChild and scrollContainer:GetNamedChild("ScrollChild")
        if scrollChild then
            scrollChild:SetDimensions(526, 650)
            contentParent = scrollChild
            tab.detailScrollChild = scrollChild
        end
        tab.detailScroll = scrollContainer
    end
    return contentParent
end

local DETAIL_TITLE_WIDTH_NO_ICON = 500
local DETAIL_TITLE_WIDTH_WITH_ICON = 464
local DETAIL_TITLE_MIN_HEIGHT = 34
local DETAIL_ICON_OFFSET_X = 36

local function UpdateDetailTitleAndStatusAnchor(tab, titleText, hasIcon)
    local titleWidth = hasIcon and DETAIL_TITLE_WIDTH_WITH_ICON or DETAIL_TITLE_WIDTH_NO_ICON
    if tab.detailTitle then
        tab.detailTitle:ClearAnchors()
        if hasIcon and tab.detailIcon then
            tab.detailTitle:SetAnchor(TOPLEFT, tab.detailIcon, TOPRIGHT, 8, -2)
        elseif tab.detailTitleParent then
            tab.detailTitle:SetAnchor(TOPLEFT, tab.detailTitleParent, TOPLEFT, 0, 0)
        end
        tab.detailTitle:SetDimensions(titleWidth, 0)
        tab.detailTitle:SetText(titleText)
        local measuredHeight = tab.detailTitle.GetTextHeight and tab.detailTitle:GetTextHeight()
        local titleHeight = math.max(DETAIL_TITLE_MIN_HEIGHT, measuredHeight or DETAIL_TITLE_MIN_HEIGHT)
        tab.detailTitle:SetDimensions(titleWidth, titleHeight)
        if tab.detailStatus then
            tab.detailStatus:ClearAnchors()
            tab.detailStatus:SetAnchor(TOPLEFT, tab.detailTitle, BOTTOMLEFT, hasIcon and -DETAIL_ICON_OFFSET_X or 0, 8)
        end
        return titleHeight
    end
    return DETAIL_TITLE_MIN_HEIGHT
end

local function CreateDetailLabel(parent, name, width, height, font, anchorTo, anchorPoint, offsetX, offsetY)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetDimensions(width, height)
    label:SetAnchor(TOPLEFT, anchorTo, anchorPoint, offsetX, offsetY)
    if label.SetFont then label:SetFont(font) end
    return label
end

local function BuildDetailHeaderAndBody(tab, pane, panelName)
    local contentParent = CreateDetailScrollContainer(tab, pane, panelName)

    local detailIcon = WINDOW_MANAGER:CreateControl(panelName .. "_DetailIcon", contentParent, CT_TEXTURE)
    detailIcon:SetDimensions(28, 28)
    detailIcon:SetAnchor(TOPLEFT, contentParent, TOPLEFT, 0, 2)
    detailIcon:SetHidden(true)
    tab.detailIcon = detailIcon
    tab.detailTitleParent = contentParent

    local titleLabel = CreateDetailLabel(contentParent, panelName .. "_DetailTitle", DETAIL_TITLE_WIDTH_NO_ICON, DETAIL_TITLE_MIN_HEIGHT, "ZoFontWinH2", contentParent, TOPLEFT, 0, 0)
    if titleLabel.SetColor then titleLabel:SetColor(1, 1, 1, 1) end
    if titleLabel.SetModifyTextType then titleLabel:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE) end
    if titleLabel.SetMaxLineCount then titleLabel:SetMaxLineCount(2) end
    if titleLabel.SetWrapMode then titleLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end
    tab.detailTitle = titleLabel

    tab.detailStatus = CreateDetailLabel(contentParent, panelName .. "_DetailStatus", 500, 24, "ZoFontWinH4", titleLabel, BOTTOMLEFT, 0, 8)

    local fromLabel = CreateDetailLabel(contentParent, panelName .. "_DetailFrom", 500, 22, "ZoFontWinH4", tab.detailStatus, BOTTOMLEFT, 0, 6)
    if fromLabel.SetColor then fromLabel:SetColor(0.77, 0.76, 0.62, 1) end
    tab.detailFrom = fromLabel

    local toLabel = CreateDetailLabel(contentParent, panelName .. "_DetailTo", 500, 22, "ZoFontWinH4", fromLabel, BOTTOMLEFT, 0, 6)
    if toLabel.SetColor then toLabel:SetColor(0.77, 0.76, 0.62, 1) end
    tab.detailTo = toLabel

    local locLabel = CreateDetailLabel(contentParent, panelName .. "_DetailLoc", 500, 24, "ZoFontWinH4", toLabel, BOTTOMLEFT, 0, 10)
    if locLabel.SetColor then locLabel:SetColor(0.77, 0.76, 0.62, 1) end
    tab.detailLocation = locLabel

    local descBody = CreateDetailLabel(contentParent, panelName .. "_DetailDescBody", 495, 104, "ZoFontWinH4", locLabel, BOTTOMLEFT, 25, 12)
    if descBody.SetColor then descBody:SetColor(0.77, 0.76, 0.62, 1) end
    tab.detailDescBody = descBody

    local divider = WINDOW_MANAGER:CreateControl(panelName .. "_DetailDivider", contentParent, CT_TEXTURE)
    divider:SetDimensions(512, 4)
    divider:SetAnchor(TOPLEFT, descBody, BOTTOMLEFT, -25, 14)
    divider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    tab.detailDivider = divider

    local missionHeader = CreateDetailLabel(contentParent, panelName .. "_DetailMissionHeader", 500, 24, "ZoFontWinH3", divider, BOTTOMLEFT, 0, 10)
    if missionHeader.SetColor then missionHeader:SetColor(1, 1, 1, 1) end
    if missionHeader.SetModifyTextType then missionHeader:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE) end
    missionHeader:SetText(Addon.Locale:Get("LABEL_MISSION_DETAILS_HEADER"))
    missionHeader:SetHidden(true)
    tab.detailMissionHeader = missionHeader

    local missionText = CreateDetailLabel(contentParent, panelName .. "_DetailMissionText", 495, 24, "ZoFontWinH4", missionHeader, BOTTOMLEFT, 25, 10)
    if missionText.SetColor then missionText:SetColor(1, 1, 1, 1) end
    missionText:SetHidden(true)
    tab.detailMissionText = missionText

    local objHeader = CreateDetailLabel(contentParent, panelName .. "_DetailObjHeader", 500, 24, "ZoFontWinH3", divider, BOTTOMLEFT, 0, 10)
    if objHeader.SetColor then objHeader:SetColor(1, 1, 1, 1) end
    if objHeader.SetModifyTextType then objHeader:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE) end
    objHeader:SetText(Addon.Locale:Get("LABEL_OBJECTIVE_HEADER"))
    tab.detailObjHeader = objHeader

    local objText = CreateDetailLabel(contentParent, panelName .. "_DetailObjText", 495, 48, "ZoFontWinH4", objHeader, BOTTOMLEFT, 25, 10)
    if objText.SetColor then objText:SetColor(1, 1, 1, 1) end
    tab.detailObjText = objText

    local dialoguesHeader = WINDOW_MANAGER:CreateControl(panelName .. "_DetailDialoguesHeader", contentParent, CT_BUTTON)
    dialoguesHeader:SetDimensions(500, 26)
    dialoguesHeader:SetAnchor(TOPLEFT, objText, BOTTOMLEFT, -25, 14)
    if dialoguesHeader.SetFont then dialoguesHeader:SetFont("ZoFontWinH3") end
    if dialoguesHeader.SetHorizontalAlignment then
        dialoguesHeader:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    end
    if dialoguesHeader.SetVerticalAlignment then
        dialoguesHeader:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    end
    dialoguesHeader:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DEFAULT_CLICK)
        tab.detailDialoguesCollapsed = (tab.detailDialoguesCollapsed ~= true)
        DetailPane.Refresh(tab)
    end)
    dialoguesHeader:SetHidden(true)
    tab.detailDialoguesHeader = dialoguesHeader

    local dialoguesText = CreateDetailLabel(contentParent, panelName .. "_DetailDialoguesText", 495, 24, "ZoFontWinH4", dialoguesHeader, BOTTOMLEFT, 25, 8)
    if dialoguesText.SetColor then dialoguesText:SetColor(1, 1, 1, 1) end
    dialoguesText:SetHidden(true)
    tab.detailDialoguesText = dialoguesText

    local completionHeader = CreateDetailLabel(contentParent, panelName .. "_DetailCompletionHeader", 500, 24, "ZoFontWinH3", objText, BOTTOMLEFT, -25, 14)
    if completionHeader.SetColor then completionHeader:SetColor(1, 1, 1, 1) end
    if completionHeader.SetModifyTextType then completionHeader:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE) end
    completionHeader:SetText(Addon.Locale:Get("LABEL_COMPLETION_MESSAGE_HEADER"))
    completionHeader:SetHidden(true)
    tab.detailCompletionHeader = completionHeader

    local completionText = CreateDetailLabel(contentParent, panelName .. "_DetailCompletionText", 495, 24, "ZoFontWinH4", completionHeader, BOTTOMLEFT, 25, 10)
    if completionText.SetColor then completionText:SetColor(0.77, 0.76, 0.62, 1) end
    completionText:SetHidden(true)
    tab.detailCompletionText = completionText

    return contentParent
end

local function CreateMapMarkerRow(tab, contentParent, name, labelText, settingKey)
    local row = WINDOW_MANAGER:CreateControl(name, contentParent, CT_CONTROL)
    row:SetDimensions(495, 24)
    row:SetHidden(true)

    local label = WINDOW_MANAGER:CreateControl(name .. "_Label", row, CT_LABEL)
    label:SetDimensions(150, 22)
    label:SetAnchor(LEFT, row, LEFT, 0, 0)
    if label.SetFont then label:SetFont("ZoFontWinH4") end
    if label.SetColor then label:SetColor(0.77, 0.76, 0.62, 1) end
    label:SetText(labelText)
    row._label = label

    local chk = Addon.JournalWidgets.CreateCheckButton(name .. "_Chk", row, "", function(isChecked)
        if not tab.selectedQuestId then return end
        local q = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        if not q then return end
        Addon.QuestRepository:SetQuestMapVisibility(q.id, settingKey, isChecked)
        ZO_CheckButton_SetLabelText(row._chk, Addon.Locale:Get(isChecked and "MAP_MARKER_STATE_SHOW" or "MAP_MARKER_STATE_OFF"))
        Addon.WorldMapArea:RefreshPins()
    end)
    chk:SetAnchor(LEFT, label, RIGHT, 12, 0)
    row._chk = chk
    return row
end

local function BuildDetailMapControls(tab, contentParent, panelName)
    local objText = tab.detailObjText

    local mapHeader = CreateDetailLabel(contentParent, panelName .. "_DetailMapMarkersHeader", 500, 24, "ZoFontWinH3", objText, BOTTOMLEFT, -25, 14)
    if mapHeader.SetColor then mapHeader:SetColor(1, 1, 1, 1) end
    if mapHeader.SetModifyTextType then mapHeader:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE) end
    mapHeader:SetText(Addon.Locale:Get("LABEL_MAP_MARKERS_HEADER"))
    mapHeader:SetHidden(true)
    tab.detailMapMarkersHeader = mapHeader

    local dlgParchHeader = CreateDetailLabel(contentParent, panelName .. "_DetailDlgParchmentsHeader", 500, 24, "ZoFontWinH3", objText, BOTTOMLEFT, -25, 14)
    if dlgParchHeader.SetColor then dlgParchHeader:SetColor(1, 1, 1, 1) end
    if dlgParchHeader.SetModifyTextType then dlgParchHeader:SetModifyTextType(MODIFY_TEXT_TYPE_UPPERCASE) end
    dlgParchHeader:SetText(Addon.Locale:Get("LABEL_UNLOCKED_PARCHMENTS_HEADER"))
    dlgParchHeader:SetHidden(true)
    tab.detailDlgParchmentsHeader = dlgParchHeader

    tab.detailDlgParchmentButtons = {}
    local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
    local maxDiscoveries = (Addon.Constants and Addon.Constants.DISCOVERY and Addon.Constants.DISCOVERY.MAX_POINTS) or 10
    for i = 1, maxNpcs + maxDiscoveries do
        local btn
        btn = Addon.JournalWidgets.CreateStyledButton(panelName .. "_BtnDlgParchment" .. i, contentParent, 280, 28, "", function()
            if not tab.selectedQuestId then return end
            local q = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
            if not q or not Addon.Announcements then
                return
            end
            if btn._rpqParchmentKind == "discovery" then
                local point = q.discoveries and btn._rpqParchmentIndex and q.discoveries[btn._rpqParchmentIndex]
                if point and point.parchmentEnabled == true and point.parchmentUnlocked == true and Addon.Announcements.ShowDiscoveryParchment then
                    Addon.Announcements:ShowDiscoveryParchment(q, point, { autoOpen = false })
                end
            else
                local dlgIdx = btn._rpqDialogueIndex
                local dlg = q.dialogues and dlgIdx and q.dialogues[dlgIdx]
                if dlg and dlg.parchmentEnabled == true and dlg.parchmentUnlocked == true and Addon.Announcements.ShowDialogueParchment then
                    Addon.Announcements:ShowDialogueParchment(q, dlg, { autoOpen = false })
                end
            end
        end)
        btn:SetHidden(true)
        tab.detailDlgParchmentButtons[i] = btn
    end

    tab.mapMarkerSearchRow = CreateMapMarkerRow(
        tab, contentParent, panelName .. "_MapMarkerSearchRow",
        Addon.Locale:Get("MAP_MARKER_ROW_SEARCH"), "showSearchAreas"
    )
    tab.mapMarkerLocationRow = CreateMapMarkerRow(
        tab, contentParent, panelName .. "_MapMarkerLocationRow",
        Addon.Locale:Get("MAP_MARKER_ROW_LOCATION"), "showLocationAreas"
    )
    tab.mapMarkerDiscoveryRow = CreateMapMarkerRow(
        tab, contentParent, panelName .. "_MapMarkerDiscoveryRow",
        Addon.Locale:Get("MAP_MARKER_ROW_DISCOVERY"), "showDiscoveryAreas"
    )
end

local function BuildDetailActionButtons(tab, contentParent, panelName)
    local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
    local objText = tab.detailObjText

    tab.btnActivate = CreateStyledButton(panelName .. "_BtnActivate", contentParent, 160, 32, "", function()
        tab:OnToggleActiveClicked()
    end)
    tab.btnActivate:SetAnchor(TOPLEFT, objText, BOTTOMLEFT, -25, 16)

    tab.btnComplete = CreateStyledButton(panelName .. "_BtnComplete", contentParent, 160, 32, Addon.Locale:Get("BTN_COMPLETE_QUEST"), function()
        tab:OnCompleteQuestClicked()
    end)
    tab.btnComplete:SetAnchor(TOPLEFT, tab.btnActivate, TOPRIGHT, 12, 0)
    tab.btnComplete:SetHidden(true)

    tab.btnShareCoop = CreateStyledButton(panelName .. "_BtnShareCoop", contentParent, 160, 32, Addon.Locale:Get("BTN_SHARE_COOP"), function()
        tab:ShareSelectedQuestWithGroup()
    end)
    tab.btnShareCoop:SetAnchor(TOPLEFT, tab.btnActivate, TOPRIGHT, 12, 0)
    tab.btnShareCoop:SetHidden(true)

    tab.btnShareCoopAccounts = CreateStyledButton(panelName .. "_BtnShareCoopAccounts", contentParent, 160, 32, Addon.Locale:Get("BTN_SHARE_COOP_ACCOUNTS"), function()
        tab:OpenShareCoopAccountsDialog()
    end)
    tab.btnShareCoopAccounts:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
    tab.btnShareCoopAccounts:SetHidden(true)

    tab.btnEdit = CreateStyledButton(panelName .. "_BtnEdit", contentParent, 160, 32, Addon.Locale:Get("BTN_EDIT"), function()
        tab:OpenEditEditor(tab.selectedQuestId)
    end)
    tab.btnEdit:SetAnchor(TOPLEFT, tab.btnActivate, TOPRIGHT, 12, 0)

    tab.btnReset = CreateStyledButton(panelName .. "_BtnReset", contentParent, 160, 32, Addon.Locale:Get("BTN_RESET"), function()
        if not tab.selectedQuestId then return end
        local q = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        if not q then return end
        local activeQuest = Addon.QuestRepository:GetActiveQuest()
        local isCurrentActive = (activeQuest and activeQuest.id == q.id)
        local resetOptions = (Addon.QuestRepository:IsPreparedQuest(q) and not isCurrentActive)
            and { activate = false }
            or nil
        if Addon.QuestRepository:ResetQuest(tab.selectedQuestId, resetOptions) then
            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_QUEST_RESET"), false)
        end
    end)
    tab.btnReset:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)

    tab.btnSendDirect = CreateStyledButton(panelName .. "_BtnSendDirect", contentParent, 160, 32, Addon.Locale:Get("BTN_SEND_QUEST"), function()
        tab:SendSelectedPreparedQuest()
    end)
    tab.btnSendDirect:SetAnchor(TOPLEFT, tab.btnReset, TOPRIGHT, 12, 0)
    tab.btnSendDirect:SetHidden(true)

    tab.btnCopy = CreateStyledButton(panelName .. "_BtnCopy", contentParent, 160, 32, Addon.Locale:Get("BTN_COPY"), function()
        tab:DuplicateSelectedQuest()
    end)
    tab.btnCopy:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
    tab.btnCopy:SetHidden(true)

    tab.btnMigrate = CreateStyledButton(panelName .. "_BtnMigrate", contentParent, 160, 32, Addon.Locale:Get("BTN_MIGRATE"), function()
        tab:MigrateSelectedQuest()
    end)
    tab.btnMigrate:SetAnchor(TOPLEFT, tab.btnActivate, TOPLEFT, 0, 0)
    tab.btnMigrate:SetHidden(true)

    tab.btnAcceptOffered = CreateStyledButton(panelName .. "_BtnAcceptOffered", contentParent, 160, 32, Addon.Locale:Get("BTN_MAIL_ACCEPT"), function()
        tab:AcceptSelectedOfferedQuest()
    end)
    tab.btnAcceptOffered:SetAnchor(TOPLEFT, objText, BOTTOMLEFT, -25, 16)
    tab.btnAcceptOffered:SetHidden(true)

    tab.btnRejectOffered = CreateStyledButton(panelName .. "_BtnRejectOffered", contentParent, 160, 32, Addon.Locale:Get("BTN_MAIL_REJECT"), function()
        tab:RejectSelectedOfferedQuest()
    end)
    tab.btnRejectOffered:SetAnchor(TOPLEFT, tab.btnAcceptOffered, TOPRIGHT, 12, 0)
    tab.btnRejectOffered:SetHidden(true)

    tab.btnReadParchment = CreateStyledButton(panelName .. "_BtnReadParchment", contentParent, 160, 32, Addon.Locale:Get("BTN_READ_PARCHMENT"), function()
        if not tab.selectedQuestId then return end
        local q = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        if q and Addon.Announcements and Addon.Announcements.ShowQuestParchment then
            Addon.Announcements:ShowQuestParchment(q, { autoOpen = false })
        end
    end)
    tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
    tab.btnReadParchment:SetHidden(true)

    tab.btnResendReport = CreateStyledButton(panelName .. "_BtnResendReport", contentParent, 180, 32, Addon.Locale:Get("BTN_RESEND_REPORT"), function()
        tab:ResendSelectedQuestReport()
    end)
    tab.btnResendReport:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
    tab.btnResendReport:SetHidden(true)
end

local function BuildEditorShowOnMapOptions(tab)
    local activeTab = tab.activeEditorTab
    if activeTab == "flow" then
        return { mode = "editor", flowIndex = tab.selectedFlowIndex }
    end
    if activeTab == "target" or activeTab == "targets" then
        return { mode = "editor", targetIndex = tab.selectedTargetIndex }
    end
    if activeTab == "discovery" or activeTab == "discoveries" then
        return { mode = "editor", discoveryIndex = tab.selectedDiscoveryIndex }
    end
    if activeTab == "dialogue" or activeTab == "dialogues" then
        return { mode = "editor", dialogueIndex = tab.selectedDialogueIndex }
    end
    return { mode = "editor" }
end

local function BuildShowOnMapOptions(tab, detailMode, editorMode)
    if tab.viewMode == editorMode then
        return BuildEditorShowOnMapOptions(tab)
    end
    if tab.viewMode == detailMode then
        return { mode = "player" }
    end
    return nil
end

local function ResolveShowOnMapTarget(tab, detailMode, editorMode)
    local options = BuildShowOnMapOptions(tab, detailMode, editorMode)
    if not options then
        return nil
    end
    if tab.viewMode == editorMode then
        local draft = Addon.QuestRepository:GetDraft()
        if Addon.WorldMapArea:HasMapLocation(draft, options) then
            return draft
        end
        return nil
    end
    if tab.viewMode == detailMode and tab.selectedQuestId ~= nil then
        local q = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        if Addon.WorldMapArea:HasMapLocation(q, options) then
            return q
        end
        return nil
    end
    return nil
end

local function RegisterAbandonDialogAndKeybinds(tab, pane, parent, panelName)
    local DETAIL_MODE = tab.VIEW_MODE.DETAIL
    local EDITOR_MODE = tab.VIEW_MODE.EDITOR

    if not ESO_Dialogs["RPQUEST_ABANDON_QUEST"] then
        ESO_Dialogs["RPQUEST_ABANDON_QUEST"] = {
            title = { text = SI_PROMPT_TITLE_ABANDON_QUEST },
            mainText = { text = SI_CONFIRM_ABANDON_QUEST },
            buttons = {
                {
                    text = SI_ABANDON_QUEST_CONFIRM,
                    callback = function(dialog)
                        local qId = dialog and dialog.data and dialog.data.questId
                        if qId and Addon.QuestRepository:DeleteQuest(qId) then
                            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_QUEST_DELETED"), false)
                        end
                    end,
                },
                { text = SI_DIALOG_CANCEL },
            },
        }
    end

    if not ESO_Dialogs["RPQUEST_SHARE_COOP_ACCOUNTS"] then
        local maxPartners = (Addon.Constants.COOP and Addon.Constants.COOP.MAX_PARTNERS) or 3
        local maxChars = ((Addon.Constants.TEXT_LIMITS and Addon.Constants.TEXT_LIMITS.ACCOUNT_NAME) or 64) * maxPartners + 12
        ESO_Dialogs["RPQUEST_SHARE_COOP_ACCOUNTS"] = {
            title = { text = Addon.Locale:Get("DLG_SHARE_COOP_ACCOUNTS_TITLE") },
            mainText = { text = Addon.Locale:Get("DLG_SHARE_COOP_ACCOUNTS_TEXT") },
            editBox = {
                maxInputCharacters = maxChars,
            },
            buttons = {
                {
                    requiresTextInput = true,
                    text = Addon.Locale:Get("BTN_MAIL_SEND_CONFIRM"),
                    callback = function(dialog)
                        local qId = dialog and dialog.data and dialog.data.questId
                        local rawAccounts = ZO_Dialogs_GetEditBoxText(dialog)
                        if qId and rawAccounts then
                            tab:ShareQuestWithAccounts(qId, rawAccounts)
                        end
                    end,
                },
                { text = SI_DIALOG_CANCEL },
            },
        }
    end

    if not ESO_Dialogs["RPQUEST_SAVE_SHOWCASE_WARNING"] then
        ESO_Dialogs["RPQUEST_SAVE_SHOWCASE_WARNING"] = {
            title = { text = Addon.Locale:Get("DLG_SHOWCASE_SAVE_TITLE") },
            mainText = { text = Addon.Locale:Get("DLG_SHOWCASE_SAVE_TEXT") },
            callback = function()
                ZO_Dialog1Button1:ClearAnchors()
                ZO_Dialog1Button1:SetAnchor(TOPLEFT, ZO_Dialog1Text, BOTTOMLEFT, 0, 23)
                ZO_Dialog1Button2:ClearAnchors()
                ZO_Dialog1Button2:SetAnchor(TOPLEFT, ZO_Dialog1Button1, BOTTOMLEFT, 0, 8)
            end,
            buttons = {
                {
                    text = Addon.Locale:Get("BTN_SHOWCASE_SAVE_COPY"),
                    callback = function(dialog)
                        local data = dialog and dialog.data
                        if data and data.tab then
                            Addon.JournalActions:SaveShowcaseDraftAsCopy(data)
                        end
                    end,
                },
                {
                    text = Addon.Locale:Get("BTN_SHOWCASE_SAVE_OVERWRITE"),
                    callback = function(dialog)
                        local data = dialog and dialog.data
                        if data and data.tab then
                            Addon.JournalActions:CommitSaveDraft(
                                data.tab,
                                data.titleText,
                                data.descText,
                                data.compMsgText,
                                data.recipientText,
                                data.recipientCharText
                            )
                        end
                    end,
                },
            },
        }
    end

    local function CanAbandonSelectedQuest()
        if (tab.viewMode ~= DETAIL_MODE and tab.viewMode ~= EDITOR_MODE) or not tab.selectedQuestId then
            return false
        end
        local quest = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        return quest ~= nil and quest.isTutorial ~= true and (not Addon.QuestRepository:IsOfferedQuest(quest))
    end

    tab.abandonQuestDescriptor = {
        name = GetString(SI_QUEST_JOURNAL_ABANDON),
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function()
            if CanAbandonSelectedQuest() then
                tab:ConfirmAbandonQuest(tab.selectedQuestId)
            end
        end,
        visible = CanAbandonSelectedQuest,
        enabled = CanAbandonSelectedQuest,
    }

    tab.showOnMapDescriptor = {
        name = GetString(SI_QUEST_JOURNAL_SHOW_ON_MAP),
        keybind = "UI_SHORTCUT_SHOW_QUEST_ON_MAP",
        ethereal = true,
        callback = function()
            local options = BuildShowOnMapOptions(tab, DETAIL_MODE, EDITOR_MODE)
            local target = ResolveShowOnMapTarget(tab, DETAIL_MODE, EDITOR_MODE)
            if target then
                Addon.WorldMapArea:ShowQuestOnMap(target, options)
            end
        end,
        visible = function()
            return ResolveShowOnMapTarget(tab, DETAIL_MODE, EDITOR_MODE) ~= nil
        end,
        enabled = function()
            return ResolveShowOnMapTarget(tab, DETAIL_MODE, EDITOR_MODE) ~= nil
        end,
    }
    tab.keybindStripDescriptor = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        tab.abandonQuestDescriptor,
        tab.showOnMapDescriptor,
    }

    local showOnMapParent = parent or pane
    local showOnMapBtn = WINDOW_MANAGER.CreateControlFromVirtual
        and WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_ShowOnMap", showOnMapParent, "ZO_KeybindButton")
        or WINDOW_MANAGER:CreateControl(panelName .. "_ShowOnMap", showOnMapParent, CT_CONTROL)
    ApplyTemplateToControl(showOnMapBtn, "ZO_KeybindButton_Keyboard_Template")
    if showOnMapBtn.SetKeybindButtonDescriptor then
        showOnMapBtn:SetKeybindButtonDescriptor(tab.showOnMapDescriptor)
    end
    showOnMapBtn:SetAnchor(TOPLEFT, showOnMapParent, BOTTOMLEFT, 0, 0)
    tab.showOnMapKeybindButton = showOnMapBtn
end

function DetailPane.Build(tab, parent)
    local panelName = Addon.JournalWidgets.PANEL_NAME
    local pane = WINDOW_MANAGER:CreateControl(panelName .. "_DetailPane", parent, CT_CONTROL)
    pane:SetDimensions(550, 600)
    pane:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    pane:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, 0, 0)
    tab.detailPane = pane

    local contentParent = BuildDetailHeaderAndBody(tab, pane, panelName)
    BuildDetailMapControls(tab, contentParent, panelName)
    BuildDetailActionButtons(tab, contentParent, panelName)
    RegisterAbandonDialogAndKeybinds(tab, pane, parent, panelName)
end

local function UpdateOfferedActionButtons(tab, canCopy)
    tab.btnActivate:SetHidden(true)
    if tab.btnComplete then tab.btnComplete:SetHidden(true) end
    tab.btnEdit:SetHidden(true)
    tab.btnReset:SetHidden(true)
    if tab.btnCopy and canCopy then
        tab.btnCopy:ClearAnchors()
        tab.btnCopy:SetAnchor(TOPLEFT, tab.btnAcceptOffered, BOTTOMLEFT, 0, 10)
    end
end

local function UpdateNeedsMigrationActionButtons(tab)
    tab.btnActivate:SetHidden(true)
    if tab.btnComplete then tab.btnComplete:SetHidden(true) end
    tab.btnEdit:SetHidden(true)
    tab.btnReset:SetHidden(true)
end

local function UpdatePreparedActionButtons(tab, selectedQuest, canCopy, canReadParchment)
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    local isCurrentActive = (activeQuest and activeQuest.id == selectedQuest.id)
    local canManualComplete = isCurrentActive and Addon.QuestRepository:CanManuallyCompleteQuest(selectedQuest)
    tab.btnActivate:SetHidden(false)
    if tab.btnComplete then tab.btnComplete:SetHidden(not canManualComplete) end
    tab.btnEdit:SetHidden(canManualComplete)
    tab.btnReset:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
    tab.btnReset:SetHidden(false)
    if tab.btnCopy then
        tab.btnCopy:ClearAnchors()
        tab.btnCopy:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
    end
    if tab.btnReadParchment and canReadParchment then
        tab.btnReadParchment:ClearAnchors()
        if tab.btnCopy and canCopy then
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnCopy, TOPRIGHT, 12, 0)
        else
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
        end
    end
end

local function UpdatePlayerActionButtons(tab, selectedQuest, canCopy, canReadParchment, isTutorial, anchorControl, offsetX, offsetY)
    local showCompletion = selectedQuest.completed and true or false
    local showFailed = selectedQuest.failed and true or false
    local showReset = showFailed or isTutorial
    local canManualComplete = Addon.QuestRepository:CanManuallyCompleteQuest(selectedQuest)
    local canShareCoop = Addon.QuestRepository:CanShareQuestCoop(selectedQuest)
    local showEdit = isTutorial and not canManualComplete and not showCompletion and not showFailed
    tab.btnActivate:SetHidden(showCompletion or showFailed)
    if tab.btnComplete then tab.btnComplete:SetHidden(not canManualComplete) end
    tab.btnEdit:SetHidden(not showEdit)
    tab.btnReset:SetHidden(not showReset)
    if tab.btnShareCoop and canShareCoop then
        tab.btnShareCoop:ClearAnchors()
        if canManualComplete then
            tab.btnShareCoop:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
        else
            tab.btnShareCoop:SetAnchor(TOPLEFT, tab.btnActivate, TOPRIGHT, 12, 0)
        end
        tab.btnShareCoop:SetHidden(false)
    end
    if tab.btnShareCoopAccounts and canShareCoop then
        tab.btnShareCoopAccounts:ClearAnchors()
        if canManualComplete and tab.btnShareCoop then
            tab.btnShareCoopAccounts:SetAnchor(TOPLEFT, tab.btnShareCoop, TOPRIGHT, 12, 0)
        else
            tab.btnShareCoopAccounts:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
        end
        tab.btnShareCoopAccounts:SetHidden(false)
    end
    if showReset then
        tab.btnReset:ClearAnchors()
        if showCompletion or showFailed then
            tab.btnReset:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, offsetX, offsetY)
        else
            tab.btnReset:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
        end
    end
    if tab.btnCopy and canCopy then
        tab.btnCopy:ClearAnchors()
        if showReset then
            tab.btnCopy:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
        elseif showCompletion then
            tab.btnCopy:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, offsetX, offsetY)
        else
            tab.btnCopy:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
        end
    end
    if tab.btnReadParchment and canReadParchment then
        tab.btnReadParchment:ClearAnchors()
        if showCompletion or showFailed then
            if showReset then
                tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnReset, TOPRIGHT, 12, 0)
            elseif tab.btnCopy and canCopy then
                tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnCopy, TOPRIGHT, 12, 0)
            else
                tab.btnReadParchment:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, offsetX, offsetY)
            end
        elseif tab.btnCopy and canCopy then
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnCopy, TOPRIGHT, 12, 0)
        elseif showReset then
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnReset, TOPRIGHT, 12, 0)
        elseif canShareCoop and canManualComplete and tab.btnShareCoop then
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnShareCoop, BOTTOMLEFT, 0, 10)
        elseif canShareCoop and tab.btnShareCoopAccounts then
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnShareCoopAccounts, TOPRIGHT, 12, 0)
        else
            tab.btnReadParchment:SetAnchor(TOPLEFT, tab.btnActivate, BOTTOMLEFT, 0, 10)
        end
    end
    local showResendReport = Addon.MailTransport ~= nil
        and Addon.MailTransport.CanResendPendingReport ~= nil
        and Addon.MailTransport:CanResendPendingReport(selectedQuest)
    if tab.btnResendReport then
        if showResendReport then
            tab.btnResendReport:ClearAnchors()
            if showReset then
                tab.btnResendReport:SetAnchor(TOPLEFT, tab.btnReset, BOTTOMLEFT, 0, 10)
            elseif tab.btnCopy and canCopy then
                tab.btnResendReport:SetAnchor(TOPLEFT, tab.btnCopy, BOTTOMLEFT, 0, 10)
            elseif tab.btnReadParchment and canReadParchment then
                tab.btnResendReport:SetAnchor(TOPLEFT, tab.btnReadParchment, BOTTOMLEFT, 0, 10)
            else
                tab.btnResendReport:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, offsetX, offsetY)
            end
            tab.btnResendReport:SetHidden(false)
        else
            tab.btnResendReport:SetHidden(true)
        end
    end
    return showResendReport and 42 or 0
end

local function UpdateDetailActionButtons(tab, selectedQuest, isOffered, isPrepared, anchorControl, offsetX, offsetY)
    tab:UpdateShowOnMapVisibility()
    tab.btnActivate:ClearAnchors()
    tab.btnActivate:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, offsetX, offsetY)
    if tab.btnAcceptOffered then
        tab.btnAcceptOffered:ClearAnchors()
        tab.btnAcceptOffered:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, offsetX, offsetY)
    end
    tab.btnReset:ClearAnchors()

    local needsMigration = isPrepared and (selectedQuest.needsMigration == true)
    local isTutorial = (selectedQuest.isTutorial == true)
    local isCompleted = (selectedQuest.completed == true)
        or (selectedQuest.resolution == Addon.Constants.QUEST_RESOLUTION.COMPLETED)
    local canCopy = (isPrepared and not needsMigration) or isTutorial or isCompleted
    local canReadParchment = (not isOffered) and (not needsMigration) and (selectedQuest.parchmentEnabled == true)

    if tab.btnAcceptOffered then tab.btnAcceptOffered:SetHidden(not isOffered) end
    if tab.btnRejectOffered then tab.btnRejectOffered:SetHidden((not isOffered) or isTutorial) end
    if tab.btnSendDirect then tab.btnSendDirect:SetHidden((not isPrepared) or isTutorial or needsMigration) end
    if tab.btnCopy then tab.btnCopy:SetHidden(not canCopy) end
    if tab.btnMigrate then tab.btnMigrate:SetHidden(not needsMigration) end
    if tab.btnShareCoop then tab.btnShareCoop:SetHidden(true) end
    if tab.btnShareCoopAccounts then tab.btnShareCoopAccounts:SetHidden(true) end
    if tab.btnReadParchment then tab.btnReadParchment:SetHidden(not canReadParchment) end
    if tab.btnResendReport then tab.btnResendReport:SetHidden(true) end

    local extraActionHeight = 0
    if isOffered then
        UpdateOfferedActionButtons(tab, canCopy)
    elseif needsMigration then
        UpdateNeedsMigrationActionButtons(tab)
    elseif isPrepared then
        UpdatePreparedActionButtons(tab, selectedQuest, canCopy, canReadParchment)
    else
        extraActionHeight = UpdatePlayerActionButtons(tab, selectedQuest, canCopy, canReadParchment, isTutorial, anchorControl, offsetX, offsetY)
    end

    if tab.keybindStripDescriptor then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(tab.keybindStripDescriptor)
    end
    return extraActionHeight
end

local function RenderEmptyDetailPane(tab)
    if tab.detailIcon then
        tab.detailIcon:SetHidden(true)
    end
    UpdateDetailTitleAndStatusAnchor(tab, Addon.Locale:Get("TAB_TITLE"), false)
    tab.detailStatus:SetText(Addon.Locale:Get("EMPTY_QUEST_LIST"))
    tab.detailFrom:SetText("")
    tab.detailTo:SetText("")
    tab.detailLocation:SetText("")
    tab.detailDescBody:SetText("")
    tab.detailObjHeader:SetHidden(true)
    tab.detailObjText:SetText("")
    if tab.detailMissionHeader then tab.detailMissionHeader:SetHidden(true) end
    if tab.detailMissionText then
        tab.detailMissionText:SetText("")
        tab.detailMissionText:SetHidden(true)
    end
    if tab.detailDialoguesHeader then tab.detailDialoguesHeader:SetHidden(true) end
    if tab.detailDialoguesText then
        tab.detailDialoguesText:SetText("")
        tab.detailDialoguesText:SetHidden(true)
    end
    if tab.detailCompletionHeader then tab.detailCompletionHeader:SetHidden(true) end
    if tab.detailCompletionText then
        tab.detailCompletionText:SetText("")
        tab.detailCompletionText:SetHidden(true)
    end
    if tab.detailMapMarkersHeader then tab.detailMapMarkersHeader:SetHidden(true) end
    if tab.mapMarkerSearchRow then tab.mapMarkerSearchRow:SetHidden(true) end
    if tab.mapMarkerLocationRow then tab.mapMarkerLocationRow:SetHidden(true) end
    if tab.mapMarkerDiscoveryRow then tab.mapMarkerDiscoveryRow:SetHidden(true) end
    tab.btnActivate:SetHidden(true)
    if tab.btnComplete then tab.btnComplete:SetHidden(true) end
    if tab.btnShareCoop then tab.btnShareCoop:SetHidden(true) end
    if tab.btnShareCoopAccounts then tab.btnShareCoopAccounts:SetHidden(true) end
    if tab.btnAcceptOffered then tab.btnAcceptOffered:SetHidden(true) end
    if tab.btnRejectOffered then tab.btnRejectOffered:SetHidden(true) end
    tab.selectedQuestId = nil
    tab:UpdateShowOnMapVisibility()
    tab.btnEdit:SetHidden(true)
    tab.btnReset:SetHidden(true)
    if tab.btnSendDirect then tab.btnSendDirect:SetHidden(true) end
    if tab.btnCopy then tab.btnCopy:SetHidden(true) end
    if tab.btnMigrate then tab.btnMigrate:SetHidden(true) end
    if tab.btnResendReport then tab.btnResendReport:SetHidden(true) end
    if tab.keybindStripDescriptor then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(tab.keybindStripDescriptor)
    end
end

local function RenderMissionDetailsSection(tab, selectedQuest, isPlayerView, bullet)
    local missionHeight = 0
    if isPlayerView and tab.detailMissionHeader and tab.detailMissionText then
        local missionLines = Addon.JournalDetailSections.BuildMissionDetailLines(selectedQuest, bullet)
        if #missionLines > 0 then
            tab.detailMissionHeader:SetHidden(false)
            tab.detailMissionText:SetDimensions(495, 0)
            tab.detailMissionText:SetText(table.concat(missionLines, "\n"))
            local mTextHeight = tab.detailMissionText.GetTextHeight and tab.detailMissionText:GetTextHeight()
            local mBoxHeight = mTextHeight and (mTextHeight + 12) or (#missionLines * 24)
            mBoxHeight = math.max(24, mBoxHeight)
            tab.detailMissionText:SetDimensions(495, mBoxHeight)
            tab.detailMissionText:SetHidden(false)
            tab.detailObjHeader:ClearAnchors()
            tab.detailObjHeader:SetAnchor(TOPLEFT, tab.detailMissionText, BOTTOMLEFT, -25, 14)
            missionHeight = 38 + mBoxHeight
        else
            tab.detailMissionHeader:SetHidden(true)
            tab.detailMissionText:SetText("")
            tab.detailMissionText:SetHidden(true)
            tab.detailObjHeader:ClearAnchors()
            tab.detailObjHeader:SetAnchor(TOPLEFT, tab.detailDivider, BOTTOMLEFT, 0, 10)
        end
    else
        if tab.detailMissionHeader then tab.detailMissionHeader:SetHidden(true) end
        if tab.detailMissionText then
            tab.detailMissionText:SetText("")
            tab.detailMissionText:SetHidden(true)
        end
        if tab.detailDivider then
            tab.detailObjHeader:ClearAnchors()
            tab.detailObjHeader:SetAnchor(TOPLEFT, tab.detailDivider, BOTTOMLEFT, 0, 10)
        end
    end
    return missionHeight
end

local function RenderDetailMetadata(tab, selectedQuest, isPrepared)
    local statusText = tab.detailStatus:GetText() or ""
    tab.detailStatus:SetDimensions(500, 0)
    local statusHeight = tab.detailStatus.GetTextHeight and tab.detailStatus:GetTextHeight()
    if not statusHeight then
        local _, newlines = statusText:gsub("\n", "\n")
        statusHeight = (newlines + 1) * 24
    end
    statusHeight = math.max(24, statusHeight)
    tab.detailStatus:SetDimensions(500, statusHeight)

    local fromName = (type(selectedQuest.senderCharacterName) == "string" and selectedQuest.senderCharacterName ~= "")
        and selectedQuest.senderCharacterName
        or ((type(selectedQuest.senderDisplayName) == "string" and selectedQuest.senderDisplayName ~= "")
            and selectedQuest.senderDisplayName
            or nil)
    if not fromName and isPrepared then
        local playerChar = Addon.QuestRepository:GetPlayerCharacterName()
        if playerChar ~= "" then
            fromName = playerChar
        end
    end
    tab.detailFrom:SetText(Addon.Locale:Get("MAIL_FROM_LABEL", fromName or Addon.Locale:Get("LABEL_NO_RECIPIENT")))

    local toName = (type(selectedQuest.recipientCharacterName) == "string" and selectedQuest.recipientCharacterName ~= "")
        and selectedQuest.recipientCharacterName
        or Addon.Locale:Get("LABEL_NO_RECIPIENT")
    tab.detailTo:SetText(Addon.Locale:Get("MAIL_TO_LABEL", toName))

    local locText = (selectedQuest.mapName and selectedQuest.mapName ~= "" and selectedQuest.mapName)
        or Addon.Locale:Get("LABEL_UNKNOWN_LOCATION")
    local _, _, _, resolvedMap = Addon.WorldMapArea:ResolveQuestMapTarget(selectedQuest, { mode = "player" })
    if resolvedMap and type(resolvedMap.mapName) == "string" and resolvedMap.mapName ~= "" then
        locText = resolvedMap.mapName
    end
    tab.detailLocation:SetText(Addon.Locale:Get("LABEL_LOCATION", locText))

    local descText = (selectedQuest.description and selectedQuest.description ~= "" and selectedQuest.description)
        or Addon.Locale:Get("LABEL_NO_DESCRIPTION")
    tab.detailDescBody:SetDimensions(495, 0)
    tab.detailDescBody:SetText(descText)
    local dTextHeight = tab.detailDescBody.GetTextHeight and tab.detailDescBody:GetTextHeight()
    local descHeight
    if dTextHeight then
        descHeight = math.max(32, dTextHeight + 12)
    else
        local _, newlines = descText:gsub("\n", "\n")
        descHeight = math.max(32, (newlines + 1) * 24)
    end
    tab.detailDescBody:SetDimensions(495, descHeight)

    return statusHeight, descHeight
end

local function RenderObjectivesSection(tab, selectedQuest, isPrepared, isTutorial, isCurrentActive, missionHeight)
    local objLines = Addon.JournalDetailSections.BuildObjectiveLines(selectedQuest, isPrepared and (not isTutorial), isCurrentActive)
    if #objLines > 0 then
        tab.detailObjHeader:SetHidden(false)
        tab.detailObjText:SetDimensions(495, 0)
        tab.detailObjText:SetText(table.concat(objLines, "\n"))
        local textHeight = tab.detailObjText.GetTextHeight and tab.detailObjText:GetTextHeight()
        local objHeight = textHeight and (textHeight + 16) or (#objLines * 24)
        tab.detailObjText:SetDimensions(495, math.max(32, objHeight))
        tab.detailObjText:SetHidden(false)
        return tab.detailObjText, -25, 14, objHeight
    end

    tab.detailObjHeader:SetHidden(true)
    tab.detailObjText:SetText("")
    tab.detailObjText:SetDimensions(495, 0)
    tab.detailObjText:SetHidden(true)
    if missionHeight > 0 and tab.detailMissionText then
        return tab.detailMissionText, -25, 14, 0
    end
    return tab.detailDivider, 0, 14, 0
end

function DetailPane.Refresh(tab, selectedQuest, activeQuest)
    selectedQuest = selectedQuest or (tab.selectedQuestId and Addon.QuestRepository:GetQuestById(tab.selectedQuestId))
    activeQuest = activeQuest or Addon.QuestRepository:GetActiveQuest()

    if not selectedQuest then
        RenderEmptyDetailPane(tab)
        return
    end

    local DetailSections = Addon.JournalDetailSections
    tab.detailObjHeader:SetHidden(false)
    local iconTex = Addon.QuestDraftStore and Addon.QuestDraftStore:GetQuestIconTexture(selectedQuest.icon) or nil
    local hasIcon = (iconTex ~= nil and tab.detailIcon ~= nil)
    if tab.detailIcon then
        if hasIcon then
            tab.detailIcon:SetTexture(iconTex)
            tab.detailIcon:SetHidden(false)
        else
            tab.detailIcon:SetHidden(true)
        end
    end
    local titleHeight = UpdateDetailTitleAndStatusAnchor(tab, (selectedQuest.title or ""):upper(), hasIcon)

    local isPrepared = Addon.QuestRepository:IsPreparedQuest(selectedQuest)
    local isOffered = Addon.QuestRepository:IsOfferedQuest(selectedQuest)
    local isTutorial = (selectedQuest.isTutorial == true)
    local isCurrentActive = (activeQuest and activeQuest.id == selectedQuest.id)
    local isPlayerView = (not isPrepared) or isTutorial or isCurrentActive
    local bullet = "|t16:16:/esoui/art/miscellaneous/bullet.dds|t "

    local missionHeight = RenderMissionDetailsSection(tab, selectedQuest, isPlayerView, bullet)
    tab.detailObjHeader:SetText(Addon.Locale:Get(isPlayerView and "LABEL_OBJECTIVE_HEADER" or "LABEL_MISSION_DETAILS_HEADER"))

    DetailSections.ApplyDetailStatusAndActivateLabel(tab, selectedQuest, isOffered, isPrepared, isCurrentActive)
    local statusHeight, descHeight = RenderDetailMetadata(tab, selectedQuest, isPrepared)
    local objAnchor, objOffsetX, objOffsetY, objHeight = RenderObjectivesSection(tab, selectedQuest, isPrepared, isTutorial, isCurrentActive, missionHeight)

    local isMasterSummary = isPrepared and (not isTutorial) and (not isCurrentActive)
    local dlgAnchor, dlgOffsetX, dlgOffsetY, dialoguesHeight = DetailSections.UpdateSpokenDialoguesSection(
        tab, selectedQuest, isMasterSummary, bullet, objAnchor, objOffsetX, objOffsetY
    )
    local parchAnchor, parchOffsetX, parchOffsetY, parchmentsHeight = DetailSections.UpdateUnlockedParchmentsSection(
        tab, selectedQuest, isMasterSummary, dlgAnchor, dlgOffsetX, dlgOffsetY
    )
    local completionAnchor, completionOffsetX, completionOffsetY, completionHeight = DetailSections.UpdateCompletionMessageSection(
        tab, selectedQuest, parchAnchor, parchOffsetX, parchOffsetY
    )
    local anchorControl, offsetX, offsetY, extraMapHeight = DetailSections.UpdateDetailMapControls(
        tab, selectedQuest, isOffered, isPrepared, isCurrentActive,
        completionAnchor, completionOffsetX, completionOffsetY
    )
    local extraActionHeight = UpdateDetailActionButtons(tab, selectedQuest, isOffered, isPrepared, anchorControl, offsetX, offsetY)

    if tab.detailScrollChild and tab.detailScrollChild.SetDimensions then
        local totalHeight = 715
            + math.max(0, titleHeight - DETAIL_TITLE_MIN_HEIGHT)
            + math.max(0, descHeight - 104)
            + missionHeight
            + objHeight
            + dialoguesHeight
            + parchmentsHeight
            + completionHeight
            + math.max(0, statusHeight - 24)
            + extraMapHeight
            + extraActionHeight
        tab.detailScrollChild:SetDimensions(526, math.max(650, totalHeight))
    end
end
