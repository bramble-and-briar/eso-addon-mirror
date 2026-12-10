-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0011-flujo-solo-correo-1-a-1-y-eliminacion-codigos-manuales.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md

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

local function IsQuestMapOptionEnabled(quest, key)
    if not quest then return false end
    if quest[key] ~= nil then
        return quest[key] == true
    end
    return Addon.QuestRepository and Addon.QuestRepository:GetSetting(key) == true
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
end

local function ResolveShowOnMapTarget(tab, detailMode, editorMode)
    if tab.viewMode == editorMode then
        local draft = Addon.QuestRepository:GetDraft()
        if Addon.WorldMapArea:HasMapLocation(draft) then
            return draft
        end
        return nil
    end
    if tab.viewMode == detailMode and tab.selectedQuestId ~= nil then
        local q = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        if Addon.WorldMapArea:HasMapLocation(q) then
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
            local target = ResolveShowOnMapTarget(tab, DETAIL_MODE, EDITOR_MODE)
            if target then
                local targetIndex = (tab.viewMode == EDITOR_MODE) and tab.selectedTargetIndex or nil
                Addon.WorldMapArea:ShowQuestOnMap(target, targetIndex)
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

local function FormatPreparedStatusText(quest)
    local lifecycle = Addon.QuestRepository:GetQuestLifecycle(quest)
    local resolution, pInfo = Addon.QuestRepository:GetQuestResolution(quest)
    local recLabel = (type(quest.recipientAccount) == "string" and quest.recipientAccount ~= "")
        and quest.recipientAccount
        or Addon.Locale:Get("LABEL_NO_RECIPIENT")

    if lifecycle == Addon.Constants.QUEST_LIFECYCLE.DRAFT then
        return Addon.Locale:Get("PREPARED_STATUS_DRAFT", recLabel)
    elseif resolution == "completed" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        local actorLabel = who .. charPart
        if type(pInfo.coopPartnerNames) == "table" and #pInfo.coopPartnerNames > 0 then
            actorLabel = Addon.Locale:Get("COOP_ATTRIBUTION_FORMAT", actorLabel, table.concat(pInfo.coopPartnerNames, ", "))
        end
        local stealthPart = ""
        if pInfo.wasDetected == false then
            stealthPart = " " .. Addon.Locale:Get("VALIDATE_STEALTH_UNDETECTED")
        elseif pInfo.wasDetected == true then
            stealthPart = " " .. Addon.Locale:Get("VALIDATE_STEALTH_DETECTED")
        end
        local optionalPart = ""
        if type(pInfo.optionalTargets) == "table" and #pInfo.optionalTargets > 0 then
            local optNames = {}
            for _, t in ipairs(quest.targets or {}) do
                if t.optional == true then
                    table.insert(optNames, t.name or "")
                end
            end
            local doneNames = {}
            local totalOpt = #pInfo.optionalTargets
            for i = 1, totalOpt do
                if pInfo.optionalTargets[i] == true then
                    table.insert(doneNames, optNames[i] or tostring(i))
                end
            end
            if #doneNames > 0 then
                optionalPart = Addon.Locale:Get("VALIDATE_OPTIONAL_COMPLETED", #doneNames, totalOpt, table.concat(doneNames, ", "))
            else
                optionalPart = Addon.Locale:Get("VALIDATE_OPTIONAL_NONE", totalOpt)
            end
        end
        return Addon.Locale:Get("PREPARED_STATUS_COMPLETED", actorLabel .. stealthPart .. optionalPart)
    elseif resolution == "failed" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        local actorLabel = who .. charPart
        if type(pInfo.coopPartnerNames) == "table" and #pInfo.coopPartnerNames > 0 then
            actorLabel = Addon.Locale:Get("COOP_ATTRIBUTION_FORMAT", actorLabel, table.concat(pInfo.coopPartnerNames, ", "))
        end
        local stealthPart = (pInfo.wasDetected == true) and (" " .. Addon.Locale:Get("VALIDATE_STEALTH_DETECTED")) or ""
        return Addon.Locale:Get("PREPARED_STATUS_FAILED", actorLabel .. stealthPart)
    elseif resolution == "accepted" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        return Addon.Locale:Get("PREPARED_STATUS_ACCEPTED", who .. charPart)
    elseif resolution == "rejected" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        return Addon.Locale:Get("PREPARED_STATUS_REJECTED", who .. charPart)
    end
    return Addon.Locale:Get("PREPARED_STATUS_SENT", (pInfo and pInfo.recipient) or recLabel)
end

local function ApplyDetailStatusAndActivateLabel(tab, selectedQuest, isOffered, isPrepared, isCurrentActive)
    local isShowcase = (selectedQuest.isTutorial == true)
    local activateLabel = (isPrepared and not isShowcase) and Addon.Locale:Get("BTN_TEST_QUEST") or Addon.Locale:Get("BTN_ACTIVATE")
    local deactivateLabel = (isPrepared and not isShowcase) and Addon.Locale:Get("BTN_STOP_TEST") or Addon.Locale:Get("BTN_DEACTIVATE")

    if isOffered then
        tab.detailStatus:SetText(Addon.Locale:Get("STATUS_PENDING"))
    elseif isPrepared and selectedQuest.needsMigration then
        local statusText = Addon.Locale:Get("STATUS_NEEDS_MIGRATION")
        if type(selectedQuest.migrationReason) == "string" and selectedQuest.migrationReason ~= "" then
            statusText = statusText .. "\n|cC5C29E" .. selectedQuest.migrationReason .. "|r"
        end
        tab.detailStatus:SetText(statusText)
    elseif isPrepared and not isShowcase then
        tab.detailStatus:SetText(FormatPreparedStatusText(selectedQuest))
        tab.btnActivate:SetText(isCurrentActive and deactivateLabel or activateLabel)
    else
        local resolution = Addon.QuestRepository:GetQuestResolution(selectedQuest)
        if not isShowcase and resolution == nil then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_PENDING"))
        elseif resolution == "failed" or selectedQuest.failed then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_FAILED"))
            tab.btnActivate:SetText(activateLabel)
        elseif isCurrentActive then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_ACTIVE"))
            tab.btnActivate:SetText(deactivateLabel)
        elseif resolution == "completed" or selectedQuest.completed then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_COMPLETED"))
            tab.btnActivate:SetText(activateLabel)
        else
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_AVAILABLE"))
            tab.btnActivate:SetText(activateLabel)
        end
    end

    if not isPrepared and not isShowcase and Addon.WorldProfile and Addon.WorldProfile.ValidateQuestForLocalPlayer then
        local resolution = Addon.QuestRepository:GetQuestResolution(selectedQuest)
        local isPendingOrActive = isOffered or isCurrentActive or (not selectedQuest.completed and not selectedQuest.failed and resolution ~= "completed" and resolution ~= "failed")
        if isPendingOrActive then
            local preflight = Addon.WorldProfile:ValidateQuestForLocalPlayer(selectedQuest)
            if preflight and preflight.status == "red" then
                tab.detailStatus:SetText((tab.detailStatus:GetText() or "") .. "\n|cFF5555" .. Addon.Locale:Get("PREFLIGHT_WARN_MISSING_DLC") .. "|r")
            elseif preflight and preflight.status == "yellow" and preflight.reason == "phasing_mismatch" then
                tab.detailStatus:SetText((tab.detailStatus:GetText() or "") .. "\n|cFFD700" .. Addon.Locale:Get("PREFLIGHT_WARN_PHASING_MISMATCH") .. "|r")
            end
        end
    end
end

local function AppendTargetObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted)
    local targets = selectedQuest.targets or {}
    local maxVisibleObjLines = 4
    local totalTargets = #targets
    local limit = (totalTargets > maxVisibleObjLines) and (maxVisibleObjLines - 1) or totalTargets
    local optIdx = 0

    for i = 1, limit do
        local t = targets[i]
        local currentCount = t.currentCount or 0
        local requiredCount = t.requiredCount or 1
        local isTargetCompleted = (currentCount >= requiredCount)
        if isSentCompleted then
            if t.optional == true then
                optIdx = optIdx + 1
                isTargetCompleted = (type(pInfo.optionalTargets) == "table" and pInfo.optionalTargets[optIdx] == true)
            else
                isTargetCompleted = true
                currentCount = requiredCount
            end
        elseif t.optional == true then
            optIdx = optIdx + 1
        end
        if isTargetCompleted and currentCount < requiredCount then
            currentCount = requiredCount
        end

        local prefix = isTargetCompleted and "[X] " or "[ ] "
        local formatKey = (t.isPlayer == true) and "OBJECTIVE_DUEL_FORMAT" or "OBJECTIVE_KILL_FORMAT"
        local line = Addon.Locale:Get(
            formatKey,
            t.name or "",
            currentCount,
            requiredCount
        ):gsub("^•%s*", prefix)
        if t.optional == true then
            line = line .. Addon.Locale:Get("OBJECTIVE_OPTIONAL_SUFFIX")
        end
        if (not isTargetCompleted) and isMasterSummary and Addon.QuestRepository:HasTargetLocation(t) then
            local locKey = t.locationRequired and "TARGET_DETAIL_LOC_REQUIRED" or "TARGET_DETAIL_LOC_OPTIONAL"
            line = line .. Addon.Locale:Get(locKey)
        end
        objLines[i] = line
    end
    if totalTargets > maxVisibleObjLines then
        objLines[maxVisibleObjLines] = string.format("... (+%d)", totalTargets - limit)
    end
end

local function ResolveStealthStatusKey(selectedQuest, isSentCompleted, isSentFailed, pInfo)
    local modes = Addon.Constants.STEALTH_MODE
    local stealthMode = Addon.QuestDraftStore:NormalizeStealthMode(selectedQuest.stealthMode, selectedQuest.requireUndetected)
    if stealthMode == modes.DISABLED then
        return nil
    end
    local wasDetected = selectedQuest.wasDetected
    if (isSentCompleted or isSentFailed) and pInfo and pInfo.wasDetected ~= nil then
        wasDetected = pInfo.wasDetected
    end
    if stealthMode == modes.REQUIRED then
        if (selectedQuest.failed or isSentFailed) and wasDetected then
            return "STEALTH_STATUS_REQUIRED_FAILED"
        elseif wasDetected then
            return "STEALTH_STATUS_REQUIRED_DETECTED"
        end
        return "STEALTH_STATUS_REQUIRED_UNDETECTED"
    end
    return wasDetected and "STEALTH_STATUS_OPTIONAL_DETECTED" or "STEALTH_STATUS_OPTIONAL_UNDETECTED"
end

local function BuildMissionDetailLines(selectedQuest, bullet)
    local lines = {}
    local hideRecommended = (selectedQuest.recommendHideMapAreas == true) or (selectedQuest.hideMapArea == true)
    if hideRecommended then
        table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_MAP_MARKERS_NOT_RECOMMENDED"))
    end
    local stealthKey = ResolveStealthStatusKey(selectedQuest, false, false, nil)
    if stealthKey then
        table.insert(lines, bullet .. Addon.Locale:Get(stealthKey))
    end
    if type(selectedQuest.coopPartners) == "table" and #selectedQuest.coopPartners > 0 then
        local activeNames = {}
        local anyEncountered = false
        for _, p in ipairs(selectedQuest.coopPartners) do
            if type(p) == "table" and p.detached ~= true then
                local pName = (type(p.characterName) == "string" and p.characterName ~= "") and p.characterName or p.accountName
                if type(pName) == "string" and pName ~= "" then
                    table.insert(activeNames, pName)
                    if p.encountered ~= false then
                        anyEncountered = true
                    end
                end
            end
        end
        if #activeNames > 0 then
            local key = anyEncountered and "DETAIL_COOP_PARTNERS" or "DETAIL_COOP_PARTNERS_WAITING"
            table.insert(lines, bullet .. Addon.Locale:Get(key, table.concat(activeNames, ", ")))
        else
            table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_COOP_INDIVIDUAL"))
        end
    elseif selectedQuest.isCoopCopy == true then
        if selectedQuest.coopDetached == true then
            table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_COOP_INDIVIDUAL"))
        else
            local hostLabel = (type(selectedQuest.sharedByCharacterName) == "string" and selectedQuest.sharedByCharacterName ~= "")
                and selectedQuest.sharedByCharacterName
                or (selectedQuest.sharedByAccount or "?")
            local key = (selectedQuest.coopEncountered == true) and "DETAIL_COOP_SHARED_BY" or "DETAIL_COOP_SHARED_BY_WAITING"
            table.insert(lines, bullet .. Addon.Locale:Get(key, hostLabel))
        end
    elseif selectedQuest.allowCoop == true and not Addon.QuestRepository:IsPreparedQuest(selectedQuest) then
        table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_COOP_ALLOWED"))
    end
    return lines
end

local function AppendExtraObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted, isSentFailed, bullet)
    local discoveries = selectedQuest.discoveries or {}
    if #discoveries > 0 then
        if isMasterSummary then
            local sumLine = Addon.Locale:Get("DISCOVERY_PREPARED_SUMMARY", #discoveries):gsub("^•%s*", bullet)
            if selectedQuest.sequentialDiscoveries == true then
                sumLine = sumLine .. Addon.Locale:Get("DISCOVERY_SEQUENTIAL_SUFFIX")
            end
            table.insert(objLines, sumLine)
        else
            for i, d in ipairs(discoveries) do
                if d.discovered then
                    local clueLine = Addon.Locale:Get("DISCOVERY_CLUE_FORMAT", d.message or ""):gsub("^•%s*", "[X] ")
                    table.insert(objLines, clueLine)
                elseif d.required == true then
                    table.insert(objLines, "[ ] " .. Addon.Locale:Get("MAP_TOOLTIP_DISCOVERY_PLAYER", i))
                end
            end
        end
    end

    local dialogues = selectedQuest.dialogues or {}
    if not isMasterSummary then
        for _, dlg in ipairs(dialogues) do
            if type(dlg) == "table" and dlg.required == true then
                local isSpoken = (dlg.executed == true or dlg.spoken == true)
                local prefix = isSpoken and "[X] " or "[ ] "
                local npcName = type(dlg.npcName) == "string" and dlg.npcName or ""
                table.insert(objLines, prefix .. Addon.Locale:Get("OBJECTIVE_DIALOGUE_FORMAT", npcName))
            end
        end
    end
    if isMasterSummary then
        local modes = Addon.Constants.STEALTH_MODE
        local stealthMode = Addon.QuestDraftStore:NormalizeStealthMode(selectedQuest.stealthMode, selectedQuest.requireUndetected)
        if stealthMode == modes.DISABLED then
            table.insert(objLines, bullet .. Addon.Locale:Get("MASTER_STEALTH_DISABLED"))
        elseif isSentCompleted or isSentFailed or (selectedQuest.failed == true) then
            local stealthKey = ResolveStealthStatusKey(selectedQuest, isSentCompleted, isSentFailed, pInfo)
            if stealthKey then
                table.insert(objLines, bullet .. Addon.Locale:Get(stealthKey))
            end
        else
            local masterStealthKey = (stealthMode == modes.REQUIRED) and "MASTER_STEALTH_REQUIRED" or "MASTER_STEALTH_OPTIONAL"
            table.insert(objLines, bullet .. Addon.Locale:Get(masterStealthKey))
        end

        if selectedQuest.clue and selectedQuest.clue ~= "" then
            local clueLine = Addon.Locale:Get("DIALOGUE_DETAIL_CLUE_FORMAT", selectedQuest.clue):gsub("^•%s*", bullet)
            table.insert(objLines, clueLine)
        end
        if #dialogues > 0 then
            local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
            local dlgLine = Addon.Locale:Get("DIALOGUE_DETAIL_NPCS_FORMAT", #dialogues, maxNpcs):gsub("^•%s*", bullet)
            table.insert(objLines, dlgLine)
        end
        local hideRecommended = (selectedQuest.recommendHideMapAreas == true) or (selectedQuest.hideMapArea == true)
        local mapRecKey = hideRecommended and "MASTER_MAP_MARKERS_HIDE" or "MASTER_MAP_MARKERS_SHOW"
        local mapRecLine = Addon.Locale:Get(mapRecKey):gsub("^•%s*", bullet)
        table.insert(objLines, mapRecLine)
        if selectedQuest.allowCoop == true then
            table.insert(objLines, bullet .. Addon.Locale:Get("MASTER_COOP_ALLOWED"))
        end
    end
end

local function BuildObjectiveLines(selectedQuest, isPrepared, isCurrentActive)
    local objLines = {}
    local bullet = "|t16:16:/esoui/art/miscellaneous/bullet.dds|t "
    local lifecycle = Addon.QuestRepository:GetQuestLifecycle(selectedQuest)
    local resolution, pInfo
    if isPrepared then
        resolution, pInfo = Addon.QuestRepository:GetQuestResolution(selectedQuest)
    end
    local isMasterSummary = isPrepared and not isCurrentActive
    local isSentCompleted = isPrepared and lifecycle == Addon.Constants.QUEST_LIFECYCLE.SENT and resolution == "completed" and type(pInfo) == "table"
    local isSentFailed = isPrepared and lifecycle == Addon.Constants.QUEST_LIFECYCLE.SENT and resolution == "failed" and type(pInfo) == "table"

    AppendTargetObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted)
    AppendExtraObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted, isSentFailed, bullet)

    local hasTargets = type(selectedQuest.targets) == "table" and #selectedQuest.targets > 0
    local hasDiscoveries = type(selectedQuest.discoveries) == "table" and #selectedQuest.discoveries > 0
    local hasDialogues = type(selectedQuest.dialogues) == "table" and #selectedQuest.dialogues > 0
    if not hasTargets and not hasDiscoveries and not hasDialogues then
        local freeformLine = Addon.Locale:Get("OBJECTIVE_FREEFORM"):gsub("^•%s*", bullet)
        table.insert(objLines, 1, freeformLine)
    end

    return objLines
end

local function EstimateWrappedTextHeight(text)
    local totalLines = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local len = #line
        totalLines = totalLines + math.max(1, math.ceil(len / 55))
    end
    return math.max(24, totalLines * 24)
end

local function UpdateSpokenDialoguesSection(tab, selectedQuest, isMasterSummary, bullet, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14

    if not tab.detailDialoguesHeader or not tab.detailDialoguesText then
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    local function GetDialogueSourceLabel(dlg)
        local localeKey = Addon.QuestRuntime:GetDialogueSourceLocaleKey(dlg)
        return Addon.Locale:Get(localeKey)
    end

    local spokenLines = {}
    if not isMasterSummary then
        for _, dlg in ipairs(selectedQuest.dialogues or {}) do
            if dlg.executed == true then
                local npcName = dlg.npcName or ""
                local rawLine = (dlg.vampireAltUnlocked == true and type(dlg.vampireAltText) == "string" and dlg.vampireAltText ~= "")
                    and dlg.vampireAltText
                    or dlg.response
                local response = type(rawLine) == "string"
                    and rawLine:gsub("^%s+", ""):gsub("%s+$", "")
                    or ""
                local sourceLabel = GetDialogueSourceLabel(dlg)
                if response ~= "" then
                    table.insert(spokenLines, bullet .. "|cAAAAAA[" .. sourceLabel .. "]|r |cE8D5A0" .. npcName .. ":|r " .. response)
                else
                    local spokenLine = Addon.Locale:Get("DIALOGUE_SPOKEN_FORMAT", npcName):gsub("^•%s*", "")
                    table.insert(spokenLines, bullet .. "|cAAAAAA[" .. sourceLabel .. "]|r " .. spokenLine)
                end
            end
        end
    end

    if #spokenLines == 0 then
        tab.detailDialoguesHeader:SetHidden(true)
        tab.detailDialoguesText:SetText("")
        tab.detailDialoguesText:SetHidden(true)
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    local isCollapsed = (tab.detailDialoguesCollapsed == true)
    local arrowTex = isCollapsed and "/esoui/art/buttons/tree_closed_up.dds" or "/esoui/art/buttons/tree_open_up.dds"
    local titleColor = isCollapsed and "|cC5C29E" or "|cFFFFFF"
    local headerText = string.format("|t22:22:%s|t %s%s|r", arrowTex, titleColor, Addon.Locale:Get("LABEL_SPOKEN_DIALOGUES_HEADER"))

    tab.detailDialoguesHeader:ClearAnchors()
    tab.detailDialoguesHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
    tab.detailDialoguesHeader:SetText(headerText)
    tab.detailDialoguesHeader:SetHidden(false)

    if isCollapsed then
        tab.detailDialoguesText:SetText("")
        tab.detailDialoguesText:SetHidden(true)
        return tab.detailDialoguesHeader, 0, 14, 38
    end

    local bodyText = table.concat(spokenLines, "\n\n")
    tab.detailDialoguesText:SetDimensions(495, 0)
    tab.detailDialoguesText:SetText(bodyText)
    local textHeight = tab.detailDialoguesText.GetTextHeight and tab.detailDialoguesText:GetTextHeight()
    local boxHeight = textHeight and (textHeight + 12) or EstimateWrappedTextHeight(bodyText)
    boxHeight = math.max(24, boxHeight)
    tab.detailDialoguesText:SetDimensions(495, boxHeight)
    tab.detailDialoguesText:SetHidden(false)

    return tab.detailDialoguesText, -25, 14, 38 + boxHeight
end

local function UpdateUnlockedParchmentsSection(tab, selectedQuest, isMasterSummary, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14

    if not tab.detailDlgParchmentsHeader or type(tab.detailDlgParchmentButtons) ~= "table" then
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    local unlocked = {}
    if not isMasterSummary then
        for idx, point in ipairs(selectedQuest.discoveries or {}) do
            if point.parchmentEnabled == true and point.parchmentUnlocked == true then
                table.insert(unlocked, { kind = "discovery", index = idx, entity = point })
            end
        end
        for idx, dlg in ipairs(selectedQuest.dialogues or {}) do
            if dlg.parchmentEnabled == true and dlg.parchmentUnlocked == true then
                table.insert(unlocked, { kind = "dialogue", index = idx, entity = dlg })
            end
        end
    end

    for _, btn in ipairs(tab.detailDlgParchmentButtons) do
        btn._rpqDialogueIndex = nil
        btn._rpqParchmentIndex = nil
        btn._rpqParchmentKind = nil
        btn:SetHidden(true)
    end

    if #unlocked == 0 then
        tab.detailDlgParchmentsHeader:SetHidden(true)
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    tab.detailDlgParchmentsHeader:ClearAnchors()
    tab.detailDlgParchmentsHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
    tab.detailDlgParchmentsHeader:SetHidden(false)

    local prevControl = tab.detailDlgParchmentsHeader
    for i, entry in ipairs(unlocked) do
        local btn = tab.detailDlgParchmentButtons[i]
        if not btn then break end
        local entity = entry.entity
        local fallbackName = (entry.kind == "discovery") and entity.message or entity.npcName
        local label = (type(entity.parchmentTitle) == "string" and entity.parchmentTitle ~= "")
            and entity.parchmentTitle
            or ((type(fallbackName) == "string" and fallbackName ~= "") and fallbackName or Addon.Locale:Get("BTN_READ_PARCHMENT"))
        btn._rpqParchmentKind = entry.kind
        btn._rpqParchmentIndex = entry.index
        btn._rpqDialogueIndex = (entry.kind == "dialogue") and entry.index or nil
        btn:SetText(label)
        btn:ClearAnchors()
        if i == 1 then
            btn:SetAnchor(TOPLEFT, tab.detailDlgParchmentsHeader, BOTTOMLEFT, 25, 8)
        else
            btn:SetAnchor(TOPLEFT, prevControl, BOTTOMLEFT, 0, 6)
        end
        btn:SetHidden(false)
        prevControl = btn
    end

    return prevControl, -25, 14, 38 + (#unlocked * 34)
end

local function UpdateCompletionMessageSection(tab, selectedQuest, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14

    if not tab.detailCompletionHeader or not tab.detailCompletionText then
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end
    local resolution = Addon.QuestRepository:GetQuestResolution(selectedQuest)
    local isCompleted = (resolution == "completed")
        or (selectedQuest.completed == true and resolution ~= "failed" and resolution ~= "rejected" and not selectedQuest.failed)
    local trimmedMsg = type(selectedQuest.completionMessage) == "string"
        and selectedQuest.completionMessage:gsub("^%s+", ""):gsub("%s+$", "")
        or ""

    if not (isCompleted and trimmedMsg ~= "") then
        tab.detailCompletionHeader:SetHidden(true)
        tab.detailCompletionText:SetText("")
        tab.detailCompletionText:SetHidden(true)
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    tab.detailCompletionHeader:ClearAnchors()
    tab.detailCompletionHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
    tab.detailCompletionHeader:SetHidden(false)

    tab.detailCompletionText:SetDimensions(495, 0)
    tab.detailCompletionText:SetText(trimmedMsg)
    local textHeight = tab.detailCompletionText.GetTextHeight and tab.detailCompletionText:GetTextHeight()
    local boxHeight = textHeight and (textHeight + 12) or EstimateWrappedTextHeight(trimmedMsg)
    boxHeight = math.max(24, boxHeight)
    tab.detailCompletionText:SetDimensions(495, boxHeight)
    tab.detailCompletionText:SetHidden(false)

    return tab.detailCompletionText, -25, 14, 38 + boxHeight
end

local function UpdateDetailMapControls(tab, selectedQuest, isOffered, isPrepared, isCurrentActive, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14
    local needsMigration = isPrepared and (selectedQuest.needsMigration == true)
    local showToggles = (not isOffered) and (not needsMigration) and ((not isPrepared) or isCurrentActive)

    local rows = {
        {
            row = tab.mapMarkerSearchRow,
            visible = showToggles and Addon.QuestRepository:HasQuestSearchAreas(selectedQuest),
            key = "showSearchAreas",
        },
        {
            row = tab.mapMarkerLocationRow,
            visible = showToggles and Addon.QuestRepository:HasQuestTargetLocation(selectedQuest),
            key = "showLocationAreas",
        },
        {
            row = tab.mapMarkerDiscoveryRow,
            visible = showToggles and Addon.QuestRepository:HasQuestDiscoveryPoints(selectedQuest),
            key = "showDiscoveryAreas",
        },
    }

    local prevControl = tab.detailMapMarkersHeader
    local visibleCount = 0
    for _, entry in ipairs(rows) do
        local row = entry.row
        if row then
            if entry.visible then
                local isOn = IsQuestMapOptionEnabled(selectedQuest, entry.key)
                row:ClearAnchors()
                if prevControl == tab.detailMapMarkersHeader then
                    row:SetAnchor(TOPLEFT, tab.detailMapMarkersHeader, BOTTOMLEFT, 25, 8)
                else
                    row:SetAnchor(TOPLEFT, prevControl, BOTTOMLEFT, 0, 6)
                end
                ZO_CheckButton_SetCheckState(row._chk, isOn)
                ZO_CheckButton_SetLabelText(row._chk, Addon.Locale:Get(isOn and "MAP_MARKER_STATE_SHOW" or "MAP_MARKER_STATE_OFF"))
                row:SetHidden(false)
                prevControl = row
                visibleCount = visibleCount + 1
            else
                row:SetHidden(true)
            end
        end
    end

    if visibleCount > 0 and tab.detailMapMarkersHeader then
        tab.detailMapMarkersHeader:ClearAnchors()
        tab.detailMapMarkersHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
        tab.detailMapMarkersHeader:SetHidden(false)
        return prevControl, -25, 14, 38 + (visibleCount * 30)
    end

    if tab.detailMapMarkersHeader then
        tab.detailMapMarkersHeader:SetHidden(true)
    end
    return baseAnchor, baseOffsetX, (baseAnchor == tab.detailObjText) and 16 or baseOffsetY, 0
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
    local canCopy = (isPrepared and not needsMigration) or isTutorial
    local canReadParchment = (not isOffered) and (not needsMigration) and (selectedQuest.parchmentEnabled == true)
    if tab.btnAcceptOffered then tab.btnAcceptOffered:SetHidden(not isOffered) end
    if tab.btnRejectOffered then tab.btnRejectOffered:SetHidden((not isOffered) or isTutorial) end
    if tab.btnSendDirect then tab.btnSendDirect:SetHidden((not isPrepared) or isTutorial or needsMigration) end
    if tab.btnCopy then tab.btnCopy:SetHidden(not canCopy) end
    if tab.btnMigrate then tab.btnMigrate:SetHidden(not needsMigration) end
    if tab.btnShareCoop then tab.btnShareCoop:SetHidden(true) end
    if tab.btnShareCoopAccounts then tab.btnShareCoopAccounts:SetHidden(true) end
    if tab.btnReadParchment then tab.btnReadParchment:SetHidden(not canReadParchment) end

    if isOffered then
        tab.btnActivate:SetHidden(true)
        if tab.btnComplete then tab.btnComplete:SetHidden(true) end
        tab.btnEdit:SetHidden(true)
        tab.btnReset:SetHidden(true)
        if tab.btnCopy and canCopy then
            tab.btnCopy:ClearAnchors()
            tab.btnCopy:SetAnchor(TOPLEFT, tab.btnAcceptOffered, BOTTOMLEFT, 0, 10)
        end
    elseif needsMigration then
        tab.btnActivate:SetHidden(true)
        if tab.btnComplete then tab.btnComplete:SetHidden(true) end
        tab.btnEdit:SetHidden(true)
        tab.btnReset:SetHidden(true)
    elseif isPrepared then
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
    else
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
    end

    if tab.keybindStripDescriptor then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(tab.keybindStripDescriptor)
    end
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
    if tab.keybindStripDescriptor then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(tab.keybindStripDescriptor)
    end
end

function DetailPane.Refresh(tab, selectedQuest, activeQuest)
    selectedQuest = selectedQuest or (tab.selectedQuestId and Addon.QuestRepository:GetQuestById(tab.selectedQuestId))
    activeQuest = activeQuest or Addon.QuestRepository:GetActiveQuest()

    if not selectedQuest then
        RenderEmptyDetailPane(tab)
        return
    end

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
    local missionHeight = 0
    if isPlayerView and tab.detailMissionHeader and tab.detailMissionText then
        local missionLines = BuildMissionDetailLines(selectedQuest, bullet)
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

    tab.detailObjHeader:SetText(Addon.Locale:Get(isPlayerView and "LABEL_OBJECTIVE_HEADER" or "LABEL_MISSION_DETAILS_HEADER"))

    ApplyDetailStatusAndActivateLabel(tab, selectedQuest, isOffered, isPrepared, isCurrentActive)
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

    local objLines = BuildObjectiveLines(selectedQuest, isPrepared and (not isTutorial), isCurrentActive)
    local objAnchor, objOffsetX, objOffsetY, objHeight
    if #objLines > 0 then
        tab.detailObjHeader:SetHidden(false)
        tab.detailObjText:SetDimensions(495, 0)
        tab.detailObjText:SetText(table.concat(objLines, "\n"))
        local textHeight = tab.detailObjText.GetTextHeight and tab.detailObjText:GetTextHeight()
        objHeight = textHeight and (textHeight + 16) or (#objLines * 24)
        tab.detailObjText:SetDimensions(495, math.max(32, objHeight))
        tab.detailObjText:SetHidden(false)
        objAnchor, objOffsetX, objOffsetY = tab.detailObjText, -25, 14
    else
        tab.detailObjHeader:SetHidden(true)
        tab.detailObjText:SetText("")
        tab.detailObjText:SetDimensions(495, 0)
        tab.detailObjText:SetHidden(true)
        objHeight = 0
        if missionHeight > 0 and tab.detailMissionText then
            objAnchor, objOffsetX, objOffsetY = tab.detailMissionText, -25, 14
        else
            objAnchor, objOffsetX, objOffsetY = tab.detailDivider, 0, 14
        end
    end

    local isMasterSummary = isPrepared and (not isTutorial) and (not isCurrentActive)
    local dlgAnchor, dlgOffsetX, dlgOffsetY, dialoguesHeight = UpdateSpokenDialoguesSection(
        tab, selectedQuest, isMasterSummary, bullet, objAnchor, objOffsetX, objOffsetY
    )
    local parchAnchor, parchOffsetX, parchOffsetY, parchmentsHeight = UpdateUnlockedParchmentsSection(
        tab, selectedQuest, isMasterSummary, dlgAnchor, dlgOffsetX, dlgOffsetY
    )
    local completionAnchor, completionOffsetX, completionOffsetY, completionHeight = UpdateCompletionMessageSection(
        tab, selectedQuest, parchAnchor, parchOffsetX, parchOffsetY
    )
    local anchorControl, offsetX, offsetY, extraMapHeight = UpdateDetailMapControls(
        tab, selectedQuest, isOffered, isPrepared, isCurrentActive,
        completionAnchor, completionOffsetX, completionOffsetY
    )
    UpdateDetailActionButtons(tab, selectedQuest, isOffered, isPrepared, anchorControl, offsetX, offsetY)
    if tab.detailScrollChild and tab.detailScrollChild.SetDimensions then
        tab.detailScrollChild:SetDimensions(526, math.max(650, 715 + math.max(0, titleHeight - DETAIL_TITLE_MIN_HEIGHT) + math.max(0, descHeight - 104) + missionHeight + objHeight + dialoguesHeight + parchmentsHeight + completionHeight + math.max(0, statusHeight - 24) + extraMapHeight))
    end
end
