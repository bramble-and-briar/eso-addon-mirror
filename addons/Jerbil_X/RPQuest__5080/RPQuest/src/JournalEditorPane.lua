-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0016-limites-texto-y-entidades-presupuesto-correo.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalEditorPane = {}
local EditorPane = Addon.JournalEditorPane

local EDITOR_SCROLL_HEIGHT = 382

local function BuildTabBar(tab, pane, panelName)
    local tabBar = WINDOW_MANAGER:CreateControl(panelName .. "_EditorTabBar", pane, CT_CONTROL)
    tabBar:SetDimensions(510, 38)
    tabBar:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 50)
    tab.editorTabBar = tabBar
    tab.editorTabButtons = {}

    local tabDefs = Addon.Constants.UI.EDITOR_TABS or {}
    for i, tabDef in ipairs(tabDefs) do
        local btn = WINDOW_MANAGER:CreateControl(panelName .. "_EdTabBtn_" .. tabDef.key, tabBar, CT_BUTTON)
        btn:SetDimensions(36, 36)
        btn:SetAnchor(TOPLEFT, tabBar, TOPLEFT, (i - 1) * 44, 1)
        btn:SetMouseEnabled(true)
        if btn.SetNormalTexture then btn:SetNormalTexture(tabDef.normal) end
        if btn.SetPressedTexture then btn:SetPressedTexture(tabDef.pressed or tabDef.normal) end
        if btn.SetMouseOverTexture then btn:SetMouseOverTexture(tabDef.over or tabDef.normal) end

        local bg = WINDOW_MANAGER:CreateControl(panelName .. "_EdTabBg_" .. tabDef.key, btn, CT_BACKDROP)
        bg:SetDimensions(36, 36)
        bg:SetAnchor(TOPLEFT, btn, TOPLEFT, 0, 0)
        bg:SetCenterColor(0.06, 0.06, 0.08, 0.65)
        bg:SetEdgeColor(0.45, 0.39, 0.24, 0.45)
        btn._bg = bg
        btn._tabDef = tabDef

        btn:SetHandler("OnMouseEnter", function(ctrl)
            local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft() or {}
            local badge = EditorPane.GetSectionBadge(draft, tabDef.key)
            ZO_Tooltips_ShowTextTooltip(ctrl, TOP, Addon.Locale:Get(tabDef.localeKey) .. badge)
        end)
        btn:SetHandler("OnMouseExit", function()
            ZO_Tooltips_HideTextTooltip()
        end)
        btn:SetHandler("OnClicked", function()
            PlaySound(SOUNDS.DEFAULT_CLICK)
            tab:SelectEditorTab(tabDef.key)
        end)

        tab.editorTabButtons[tabDef.key] = btn
    end

    local activeTabLabel = WINDOW_MANAGER:CreateControl(panelName .. "_EditorActiveTabLabel", pane, CT_LABEL)
    activeTabLabel:SetDimensions(510, 22)
    activeTabLabel:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 92)
    if activeTabLabel.SetFont then activeTabLabel:SetFont("ZoFontGameBold") end
    tab.editorActiveTabLabel = activeTabLabel

    local activeTabDivider = WINDOW_MANAGER:CreateControl(panelName .. "_EditorActiveTabDivider", pane, CT_TEXTURE)
    activeTabDivider:SetDimensions(512, 4)
    activeTabDivider:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 116)
    activeTabDivider:SetTexture(Addon.Constants.UI.DIVIDER_TEXTURE)
    tab.editorActiveTabDivider = activeTabDivider
end

function EditorPane.Build(tab, parent)
    local EditorSections = Addon.JournalEditorSections
    local panelName = Addon.JournalWidgets.PANEL_NAME
    local pane = WINDOW_MANAGER:CreateControl(panelName .. "_EditorPane", parent, CT_CONTROL)
    pane:SetDimensions(550, 580)
    pane:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, 0)
    pane:SetHidden(true)
    tab.editorPane = pane

    local header = WINDOW_MANAGER:CreateControl(panelName .. "_EditorHeader", pane, CT_LABEL)
    header:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 0)
    if header.SetFont then header:SetFont("ZoFontWinH2") end
    if header.SetColor then header:SetColor(0.95, 0.88, 0.65, 1) end
    tab.editorHeader = header

    local worldProfileStatus = WINDOW_MANAGER:CreateControl(panelName .. "_WorldProfileStatus", pane, CT_LABEL)
    worldProfileStatus:SetDimensions(526, 20)
    worldProfileStatus:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 0, 2)
    if worldProfileStatus.SetFont then worldProfileStatus:SetFont("ZoFontGameSmall") end
    worldProfileStatus:SetHidden(true)
    tab.lblWorldProfileStatus = worldProfileStatus

    tab.activeEditorTab = tab.activeEditorTab or "general"
    BuildTabBar(tab, pane, panelName)

    local formParent = pane
    local scrollContainer = WINDOW_MANAGER.CreateControlFromVirtual
        and WINDOW_MANAGER:CreateControlFromVirtual(panelName .. "_EditorScroll", pane, "ZO_ScrollContainer")
    if scrollContainer then
        scrollContainer:SetAnchor(TOPLEFT, pane, TOPLEFT, 0, 124)
        scrollContainer:SetDimensions(550, EDITOR_SCROLL_HEIGHT)
        local scrollChild = scrollContainer.GetNamedChild and scrollContainer:GetNamedChild("ScrollChild")
        if scrollChild then
            scrollChild:SetDimensions(526, EDITOR_SCROLL_HEIGHT)
            formParent = scrollChild
            tab.editorScrollChild = scrollChild
        end
        tab.editorScroll = scrollContainer
    end
    tab.editorFormParent = formParent

    tab.editorSections = {}
    tab.editorSectionsByKey = {}

    local tabDefsByKey = {}
    for _, def in ipairs(Addon.Constants.UI.EDITOR_TABS or {}) do
        tabDefsByKey[def.key] = def
    end

    local generalSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.general, 284)
    EditorSections.BuildBaseFields(tab, generalSec.body, panelName)

    local targetSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.target, 364)
    EditorSections.BuildTargetAreaControls(tab, targetSec.body, panelName)
    EditorSections.BuildTargetConfigControls(tab, targetSec.body, panelName)

    local discoverySec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.discovery, 184)
    EditorSections.BuildDiscoveryControls(tab, discoverySec.body, panelName)
    EditorSections.BuildDiscoveryInputs(tab, discoverySec.body, panelName)

    local dialogueSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.dialogue, 594)
    EditorSections.BuildDialogueControls(tab, dialogueSec.body, panelName)
    EditorSections.BuildDialogueInputs(tab, dialogueSec.body, panelName)

    local rulesSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.rules, 140)
    EditorSections.BuildRulesSection(tab, rulesSec.body, panelName)

    local presSec = EditorSections.CreateTabSection(tab, formParent, panelName, tabDefsByKey.presentation, 170)
    EditorSections.BuildPresentationSection(tab, presSec.body, panelName)

    EditorPane.LayoutSections(tab)
    EditorSections.BuildFooterButtons(tab, pane, panelName)

    Addon.JournalWidgets.RegisterTabChain({
        tab.titleEdit,
        tab.descEdit,
        tab.recipientEdit,
        tab.recipientCharEdit,
        tab.targetCustomEdit,
        tab.discoveryMsgEdit,
        tab.clueEdit,
        tab.dlgResponseEdit,
        tab.dlgAnnouncementEdit,
        tab.dlgParchmentTitleEdit,
        tab.dlgParchmentBodyEdit,
        tab.completionEdit,
    }, tab.editorScroll)
end

function EditorPane.GetSectionBadge(draft, key)
    if key == "target" then
        local count = #(draft.targets or {})
        local maxTargets = (Addon.Constants and Addon.Constants.TARGET and Addon.Constants.TARGET.MAX_TARGETS) or 4
        return count > 0 and string.format("  |c33FF33[%d/%d]|r", count, maxTargets) or ""
    elseif key == "discovery" then
        local count = #(draft.discoveries or {})
        local maxPoints = (Addon.Constants and Addon.Constants.DISCOVERY and Addon.Constants.DISCOVERY.MAX_POINTS) or 10
        if count > 0 then
            if Addon.QuestRepository:HasMissingDiscoveryMessage(draft) then
                return string.format("  |cFF5555[%d/%d !]|r", count, maxPoints)
            end
            return string.format("  |c33FF33[%d/%d]|r", count, maxPoints)
        end
        return ""
    elseif key == "dialogue" then
        local count = #(draft.dialogues or {})
        local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
        if count > 0 then
            return string.format("  |c33FF33[%d/%d]|r", count, maxNpcs)
        elseif (draft.clue or "") ~= "" then
            return "  |c33FF33[*]|r"
        end
        return ""
    elseif key == "rules" then
        local modes = Addon.Constants.STEALTH_MODE
        local stealthMode = draft.stealthMode or modes.DISABLED
        if stealthMode ~= modes.DISABLED or draft.recommendHideMapAreas == false or draft.allowCoop == true then
            return "  |c33FF33[*]|r"
        end
        return ""
    elseif key == "presentation" then
        if (draft.completionMessage or "") ~= "" or draft.parchmentEnabled == true then
            return "  |c33FF33[*]|r"
        end
        return ""
    end
    return ""
end

function EditorPane.LayoutSections(tab)
    if not tab.editorSections or not tab.editorFormParent then return end
    local draft = Addon.QuestRepository and Addon.QuestRepository:GetDraft() or {}
    local activeKey = tab.activeEditorTab or "general"
    local activeSec = tab.editorSectionsByKey and tab.editorSectionsByKey[activeKey]
    if not activeSec then
        activeKey = "general"
        activeSec = tab.editorSectionsByKey and tab.editorSectionsByKey[activeKey]
    end

    for _, sec in ipairs(tab.editorSections) do
        local isActive = (sec.key == activeKey)
        sec.body:SetHidden(not isActive)
        local btn = tab.editorTabButtons and tab.editorTabButtons[sec.key]
        if btn then
            local tabDef = btn._tabDef
            if isActive then
                if btn.SetNormalTexture and tabDef then
                    btn:SetNormalTexture(tabDef.pressed or tabDef.normal)
                end
                if btn.SetAlpha then btn:SetAlpha(1) end
                if btn._bg then
                    btn._bg:SetCenterColor(0.18, 0.14, 0.06, 0.90)
                    btn._bg:SetEdgeColor(0.95, 0.85, 0.50, 1.0)
                end
            else
                if btn.SetNormalTexture and tabDef then
                    btn:SetNormalTexture(tabDef.normal)
                end
                if btn.SetAlpha then btn:SetAlpha(0.75) end
                if btn._bg then
                    btn._bg:SetCenterColor(0.06, 0.06, 0.08, 0.65)
                    btn._bg:SetEdgeColor(0.45, 0.39, 0.24, 0.45)
                end
            end
        end
    end

    if tab.editorActiveTabLabel and activeSec then
        local badge = EditorPane.GetSectionBadge(draft, activeKey)
        tab.editorActiveTabLabel:SetText(string.format("|cFFFFFF%s|r%s", Addon.Locale:Get(activeSec.localeKey), badge))
    end

    if tab.editorScrollChild and activeSec then
        tab.editorScrollChild:SetDimensions(526, math.max(EDITOR_SCROLL_HEIGHT, (activeSec.bodyHeight or 0) + 8))
    end
end

function EditorPane.SelectTab(tab, tabKey)
    if not tabKey or not (tab.editorSectionsByKey and tab.editorSectionsByKey[tabKey]) then
        return
    end
    tab.activeEditorTab = tabKey
    if tab.editorScroll and tab.editorScroll.scroll and tab.editorScroll.scroll.SetVerticalScroll then
        tab.editorScroll.scroll:SetVerticalScroll(0)
    end
    EditorPane.LayoutSections(tab)
end

local function SyncUnfocusedEdit(editCtrl, text)
    if editCtrl and not editCtrl._focused and editCtrl:GetText() ~= text then
        editCtrl:SetText(text)
        if editCtrl._updateScrollbar then
            editCtrl._updateScrollbar()
        end
    end
end

local function RefreshEditorBaseAndArea(tab, draft)
    tab.editorHeader:SetText(Addon.Locale:Get(draft.editingQuestId and "EDITOR_EDIT_TITLE" or "EDITOR_CREATE_TITLE"))
    SyncUnfocusedEdit(tab.titleEdit, draft.title or "")
    SyncUnfocusedEdit(tab.descEdit, draft.description or "")
    SyncUnfocusedEdit(tab.recipientEdit, draft.recipientAccount or "")
    SyncUnfocusedEdit(tab.recipientCharEdit, draft.recipientCharacterName or "")
    SyncUnfocusedEdit(tab.completionEdit, draft.completionMessage or "")
    if tab.senderCharComboBox then
        local targetSender = Addon.QuestRepository:NormalizeCharacterName(draft.senderCharacterName)
        if targetSender == "" then
            targetSender = Addon.QuestRepository:GetPlayerCharacterName()
        end
        local charNames = Addon.QuestRepository:GetAccountCharacterNames()
        local hasTarget = false
        for _, name in ipairs(charNames) do
            if name == targetSender then
                hasTarget = true
                break
            end
        end
        if targetSender ~= "" and not hasTarget then
            table.insert(charNames, 1, targetSender)
        end

        local combo = tab.senderCharComboBox
        combo:ClearItems()
        for _, charName in ipairs(charNames) do
            local entry = combo:CreateItemEntry(charName, function()
                Addon.QuestRepository:UpdateDraftFields({ senderCharacterName = charName })
            end)
            entry.senderCharacterName = charName
            combo:AddItem(entry)
        end
        combo:SetEnabled(#charNames > 0)
        if targetSender ~= "" then
            combo:SetSelectedItemByEval(function(item)
                return item.senderCharacterName == targetSender
            end, true)
        end
    end
    if tab.questIconComboBox then
        local targetIcon = Addon.QuestDraftStore:NormalizeQuestIcon(draft.icon) or ""
        local selected = tab.questIconComboBox:GetSelectedItemData()
        if not selected or selected.questIconId ~= targetIcon then
            tab.questIconComboBox:SetSelectedItemByEval(function(item)
                return item.questIconId == targetIcon
            end, true)
        end
    end
end

local function SetButtonEnabled(btn, enabled)
    if not btn then return end
    if btn.SetEnabled then btn:SetEnabled(enabled) end
    if btn.SetAlpha then btn:SetAlpha(enabled and 1 or 0.45) end
end

local function RefreshTargetDropdown(tab, targets, hasTargets)
    local combo = tab.targetComboBox
    if not combo then return end
    combo:ClearItems()
    if hasTargets then
        for i, t in ipairs(targets) do
            local label = Addon.QuestRepository:FormatTargetEntry(t)
            local entry = combo:CreateItemEntry(label, function()
                tab.selectedTargetIndex = i
                tab:RefreshEditorPane()
            end)
            entry.targetIndex = i
            combo:AddItem(entry)
        end
        combo:SetEnabled(true)
        combo:SetSelectedItemByEval(function(item)
            return item.targetIndex == tab.selectedTargetIndex
        end, true)
    else
        combo:SetEnabled(false)
        combo:SetSelectedItemText(Addon.Locale:Get("TARGET_NOT_CAPTURED"))
    end
end

local function RefreshTargetMessageControls(tab, selTarget, hasTargets)
    Addon.JournalWidgets.SetEditBoxEnabled(tab.targetCustomBg, tab.targetCustomEdit, hasTargets)
    SyncUnfocusedEdit(tab.targetCustomEdit, selTarget and selTarget.customMessage or "")

    Addon.JournalWidgets.SetEditBoxEnabled(tab.targetInLocBg, tab.targetInLocEdit, hasTargets)
    SyncUnfocusedEdit(tab.targetInLocEdit, selTarget and selTarget.customMessageInLocation or "")
end

local function RefreshEditorTargetConfig(tab, draft)
    local targets = draft.targets or {}
    local totalTargets = #targets
    if totalTargets > 0 then
        if not tab.selectedTargetIndex or tab.selectedTargetIndex < 1 or tab.selectedTargetIndex > totalTargets then
            tab.selectedTargetIndex = totalTargets
        end
    else
        tab.selectedTargetIndex = nil
    end

    local hasTargets = totalTargets > 0
    local selTarget = tab.selectedTargetIndex and targets[tab.selectedTargetIndex] or nil
    local hasTargetLoc = selTarget and Addon.QuestRepository:HasTargetLocation(selTarget) or false
    local isLocRequired = hasTargetLoc and (selTarget.locationRequired == true)

    RefreshTargetDropdown(tab, targets, hasTargets)
    SetButtonEnabled(tab.btnRemoveTarget, hasTargets)
    SetButtonEnabled(tab.btnClearTargets, hasTargets)

    if tab.chkTargetOptional then
        ZO_CheckButton_SetCheckState(tab.chkTargetOptional, selTarget and selTarget.optional == true or false)
        ZO_CheckButton_SetEnableState(tab.chkTargetOptional, hasTargets)
    end

    if tab.areaSizeComboBox then
        local radii = Addon.Constants.AREA_RADIUS
        local curRad = (selTarget and selTarget.areaRadius) or draft.areaRadius or radii.MEDIUM
        tab.areaSizeComboBox:SetEnabled(hasTargets)
        tab.areaSizeComboBox:SetSelectedItemByEval(function(item)
            return math.abs(item.areaRadius - curRad) < 0.005
        end, true)
    end

    if tab.chkTargetLocRequired then
        ZO_CheckButton_SetCheckState(tab.chkTargetLocRequired, isLocRequired)
        ZO_CheckButton_SetEnableState(tab.chkTargetLocRequired, hasTargetLoc)
    end

    SetButtonEnabled(tab.btnCaptureTargetLoc, hasTargets)
    SetButtonEnabled(tab.btnClearTargetLoc, hasTargetLoc)

    if tab.targetLocRadComboBox then
        local discRadii = Addon.Constants.DISCOVERY_RADIUS
        local curTargetRad = (selTarget and selTarget.radius) or discRadii.MEDIUM
        tab.targetLocRadComboBox:SetEnabled(hasTargetLoc)
        tab.targetLocRadComboBox:SetSelectedItemByEval(function(item)
            return item.locRadius == curTargetRad
        end, true)
    end

    RefreshTargetMessageControls(tab, selTarget, hasTargets)
end

function EditorPane.RefreshDiscoveryMessageIndicator(tab, draft)
    local discoveries = draft.discoveries or {}
    local totalDisc = #discoveries
    local selectedPoint = tab.selectedDiscoveryIndex and discoveries[tab.selectedDiscoveryIndex] or nil
    local activeMsg = selectedPoint and (selectedPoint.message or "") or ""
    local trimmed = activeMsg:gsub("^%s+", ""):gsub("%s+$", "")
    local isPointMissing = (totalDisc > 0) and (trimmed == "")

    if tab.lblDiscoveryMsg then
        if totalDisc == 0 then
            tab.lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG"))
        elseif isPointMissing then
            tab.lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG_MISSING"))
        else
            tab.lblDiscoveryMsg:SetText(Addon.Locale:Get("LABEL_DISCOVERY_MSG_REQUIRED"))
        end
    end

    if tab.discoveryMsgEdit then
        tab.discoveryMsgEdit._hasWarning = isPointMissing
    end
    if tab.discoveryMsgBg and tab.discoveryMsgBg.SetEdgeColor then
        if isPointMissing then
            tab.discoveryMsgBg:SetEdgeColor(0.95, 0.28, 0.28, 1.0)
        elseif tab.discoveryMsgEdit and tab.discoveryMsgEdit._focused then
            tab.discoveryMsgBg:SetEdgeColor(0.95, 0.85, 0.50, 1.0)
        else
            tab.discoveryMsgBg:SetEdgeColor(0.68, 0.58, 0.36, 0.80)
        end
    end
end

local MAX_DISCOVERY_PREVIEW_CHARS = 42

local function TruncateDiscoveryText(text, maxChars)
    local trimmed = (text or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if trimmed == "" then return "" end
    local count = 0
    for i = 1, #trimmed do
        local b = string.byte(trimmed, i)
        if b < 128 or b >= 192 then
            count = count + 1
            if count > maxChars then
                return string.sub(trimmed, 1, i - 1) .. "..."
            end
        end
    end
    return trimmed
end

local function FormatDiscoveryDropdownEntry(index, point)
    local reqTag = (point and point.required == true) and (Addon.Locale:Get("TAG_REQUIRED_SHORT") .. " ") or ""
    local preview = TruncateDiscoveryText(point and point.message or "", MAX_DISCOVERY_PREVIEW_CHARS)
    if preview == "" then
        return string.format("#%d %s- ...", index, reqTag)
    end
    return string.format("#%d %s- %s", index, reqTag, preview)
end

function EditorPane.RefreshDiscoveryDropdown(tab, draft)
    local combo = tab.discoveryComboBox
    if not combo then return end
    local discoveries = (draft and draft.discoveries) or {}
    local hasDiscoveries = #discoveries > 0
    combo:ClearItems()
    if hasDiscoveries then
        for i, point in ipairs(discoveries) do
            local label = FormatDiscoveryDropdownEntry(i, point)
            local entry = combo:CreateItemEntry(label, function()
                tab.selectedDiscoveryIndex = i
                tab:RefreshEditorPane()
            end)
            entry.discoveryIndex = i
            combo:AddItem(entry)
        end
        combo:SetEnabled(true)
        combo:SetSelectedItemByEval(function(item)
            return item.discoveryIndex == tab.selectedDiscoveryIndex
        end, true)
    else
        combo:SetEnabled(false)
        combo:SetSelectedItemText(Addon.Locale:Get("DISCOVERY_NOT_CAPTURED"))
    end
end

local function RefreshEditorDiscoveries(tab, draft)
    local discoveries = draft.discoveries or {}
    local totalDisc = #discoveries
    if totalDisc > 0 then
        if not tab.selectedDiscoveryIndex or tab.selectedDiscoveryIndex < 1 or tab.selectedDiscoveryIndex > totalDisc then
            tab.selectedDiscoveryIndex = totalDisc
        end
    else
        tab.selectedDiscoveryIndex = nil
    end

    local hasDiscoveries = totalDisc > 0
    local selectedPoint = tab.selectedDiscoveryIndex and discoveries[tab.selectedDiscoveryIndex] or nil
    local activeDiscMsg = selectedPoint and (selectedPoint.message or "") or ""
    Addon.JournalWidgets.SetEditBoxEnabled(tab.discoveryMsgBg, tab.discoveryMsgEdit, hasDiscoveries)
    SyncUnfocusedEdit(tab.discoveryMsgEdit, activeDiscMsg)
    EditorPane.RefreshDiscoveryMessageIndicator(tab, draft)

    if tab.discRadComboBox then
        local discRadii = Addon.Constants.DISCOVERY_RADIUS
        local curDiscRad = (selectedPoint and selectedPoint.radius) or draft.discoveryRadius or discRadii.MEDIUM
        tab.discRadComboBox:SetEnabled(hasDiscoveries)
        tab.discRadComboBox:SetSelectedItemByEval(function(item)
            return item.discRadius == curDiscRad
        end, true)
    end

    EditorPane.RefreshDiscoveryDropdown(tab, draft)
    if tab.chkDiscoveryRequired then
        ZO_CheckButton_SetCheckState(tab.chkDiscoveryRequired, selectedPoint and selectedPoint.required == true or false)
        ZO_CheckButton_SetEnableState(tab.chkDiscoveryRequired, hasDiscoveries)
    end
    if tab.chkDiscoverySequential then
        ZO_CheckButton_SetCheckState(tab.chkDiscoverySequential, draft.sequentialDiscoveries == true)
    end
    SetButtonEnabled(tab.btnMoveDiscoveryUp, hasDiscoveries and tab.selectedDiscoveryIndex and tab.selectedDiscoveryIndex > 1)
    SetButtonEnabled(tab.btnMoveDiscoveryDown, hasDiscoveries and tab.selectedDiscoveryIndex and tab.selectedDiscoveryIndex < totalDisc)
    SetButtonEnabled(tab.btnRemoveDiscovery, hasDiscoveries)
    SetButtonEnabled(tab.btnClearDiscoveries, hasDiscoveries)
end

local function RefreshEditorDialoguesAndOptions(tab, draft)
    if tab.lblLastNpc then
        local lastNpc = Addon.QuestRepository:GetLastInteractedNpc()
        local lastText = (lastNpc and lastNpc.name and lastNpc.name ~= "")
            and Addon.Locale:Get("DIALOGUE_LAST_NPC_FORMAT", lastNpc.name)
            or Addon.Locale:Get("DIALOGUE_NO_LAST_NPC")
        tab.lblLastNpc:SetText(lastText)
    end

    local dialogues = draft.dialogues or {}
    local totalDlg = #dialogues
    local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
    if totalDlg > 0 then
        if not tab.selectedDialogueIndex or tab.selectedDialogueIndex < 1 or tab.selectedDialogueIndex > totalDlg then
            tab.selectedDialogueIndex = totalDlg
        end
    else
        tab.selectedDialogueIndex = nil
    end

    local selectedDlg = tab.selectedDialogueIndex and dialogues[tab.selectedDialogueIndex] or nil
    SyncUnfocusedEdit(tab.clueEdit, selectedDlg and (selectedDlg.clue or "") or "")
    SyncUnfocusedEdit(tab.dlgResponseEdit, selectedDlg and (selectedDlg.response or "") or "")
    if tab.dlgAnnouncementBg and tab.dlgAnnouncementEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgAnnouncementBg, tab.dlgAnnouncementEdit, selectedDlg ~= nil)
    end
    local dlgAnnText = ""
    if selectedDlg then
        if type(selectedDlg.announcementMessage) == "string" then
            dlgAnnText = selectedDlg.announcementMessage
        else
            dlgAnnText = Addon.Locale:Get("CSA_DIALOGUE_PROGRESS", selectedDlg.npcName or "")
        end
    end
    SyncUnfocusedEdit(tab.dlgAnnouncementEdit, dlgAnnText)

    if tab.lblSelectedNpc then
        if selectedDlg then
            local npcDisplay = selectedDlg.npcName or ""
            if selectedDlg.required == true then
                npcDisplay = npcDisplay .. " " .. Addon.Locale:Get("TAG_REQUIRED_SHORT")
            end
            tab.lblSelectedNpc:SetText(Addon.Locale:Get("DIALOGUE_SELECTED_NPC_FORMAT", npcDisplay))
            tab.lblSelectedNpc:SetHidden(false)
        else
            tab.lblSelectedNpc:SetHidden(true)
        end
    end
    if tab.chkDialogueRequired then
        ZO_CheckButton_SetCheckState(tab.chkDialogueRequired, selectedDlg and selectedDlg.required == true or false)
        ZO_CheckButton_SetEnableState(tab.chkDialogueRequired, selectedDlg ~= nil)
    end
    local dlgParchEnabled = (selectedDlg ~= nil and selectedDlg.parchmentEnabled == true)
    if tab.chkDlgParchmentEnabled then
        ZO_CheckButton_SetCheckState(tab.chkDlgParchmentEnabled, dlgParchEnabled)
        ZO_CheckButton_SetEnableState(tab.chkDlgParchmentEnabled, selectedDlg ~= nil)
    end
    if tab.dlgParchmentTitleBg and tab.dlgParchmentTitleEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgParchmentTitleBg, tab.dlgParchmentTitleEdit, dlgParchEnabled)
    end
    SyncUnfocusedEdit(tab.dlgParchmentTitleEdit, selectedDlg and (selectedDlg.parchmentTitle or "") or "")
    if tab.dlgParchmentBodyBg and tab.dlgParchmentBodyEdit then
        Addon.JournalWidgets.SetEditBoxEnabled(tab.dlgParchmentBodyBg, tab.dlgParchmentBodyEdit, dlgParchEnabled)
    end
    SyncUnfocusedEdit(tab.dlgParchmentBodyEdit, selectedDlg and (selectedDlg.parchmentBody or "") or "")
    if tab.dlgParchmentMediumComboBox then
        local targetDlgMedium = Addon.QuestDraftStore:NormalizeParchmentMedium(selectedDlg and selectedDlg.parchmentMedium)
        local selectedItem = tab.dlgParchmentMediumComboBox:GetSelectedItemData()
        if not selectedItem or selectedItem.parchmentMedium ~= targetDlgMedium then
            tab.dlgParchmentMediumComboBox:SetSelectedItemByEval(function(item)
                return item.parchmentMedium == targetDlgMedium
            end, true)
        end
    end
    Addon.JournalWidgets.SetComboBoxEnabled(
        tab.dlgParchmentMediumDropdown,
        tab.dlgParchmentMediumComboBox,
        tab.lblDlgParchmentMedium,
        dlgParchEnabled
    )
    if tab.lblInputClue then
        tab.lblInputClue:SetText(selectedDlg and Addon.Locale:Get("DIALOGUE_OPTION_FOR_NPC_FORMAT", selectedDlg.npcName or "") or Addon.Locale:Get("LABEL_INPUT_CLUE"))
    end
    if tab.lblDlgResponse then
        tab.lblDlgResponse:SetText(selectedDlg and Addon.Locale:Get("DIALOGUE_RESPONSE_FOR_NPC_FORMAT", selectedDlg.npcName or "") or Addon.Locale:Get("LABEL_DIALOGUE_RESPONSE"))
    end
    if tab.lblDlgAnnouncement then
        tab.lblDlgAnnouncement:SetText(selectedDlg and Addon.Locale:Get("DIALOGUE_ANNOUNCEMENT_FOR_NPC_FORMAT", selectedDlg.npcName or "") or Addon.Locale:Get("LABEL_DIALOGUE_ANNOUNCEMENT"))
    end

    local showDlgSel = totalDlg > 0
    if tab.btnDlgPrev then tab.btnDlgPrev:SetHidden(not showDlgSel) end
    if tab.btnDlgNext then tab.btnDlgNext:SetHidden(not showDlgSel) end
    if tab.btnDlgRemove then tab.btnDlgRemove:SetHidden(not showDlgSel) end
    if tab.lblDlgIndex then
        tab.lblDlgIndex:SetHidden(not showDlgSel)
        if showDlgSel then tab.lblDlgIndex:SetText(Addon.Locale:Get("DIALOGUE_INDEX_FORMAT", tab.selectedDialogueIndex, totalDlg)) end
    end
    if tab.btnClearDialogues then tab.btnClearDialogues:SetHidden(totalDlg == 0) end
    if tab.lblCapturedDialogues then
        if totalDlg > 0 then
            local names = {}
            for i, d in ipairs(dialogues) do
                local n = d.npcName or ""
                if d.required == true then
                    n = n .. " " .. Addon.Locale:Get("TAG_REQUIRED_SHORT")
                end
                table.insert(names, (i == tab.selectedDialogueIndex) and ("|cE8D5A0[" .. n .. "]|r") or n)
            end
            tab.lblCapturedDialogues:SetText(Addon.Locale:Get("DIALOGUE_CAPTURED_FORMAT", totalDlg, maxNpcs, table.concat(names, ", ")))
        else
            tab.lblCapturedDialogues:SetText(Addon.Locale:Get("DIALOGUE_NONE_CAPTURED"))
        end
    end

    if tab.stealthComboBox then
        local targetMode = Addon.QuestDraftStore:NormalizeStealthMode(draft.stealthMode, draft.requireUndetected)
        local selected = tab.stealthComboBox:GetSelectedItemData()
        if not selected or selected.stealthMode ~= targetMode then
            tab.stealthComboBox:SetSelectedItemByEval(function(item)
                return item.stealthMode == targetMode
            end, true)
        end
    end

    if tab.chkHideMapArea then
        local recHide = (draft.recommendHideMapAreas ~= nil) and (draft.recommendHideMapAreas == true) or (draft.hideMapArea == true)
        ZO_CheckButton_SetCheckState(tab.chkHideMapArea, recHide)
    end
    if tab.chkAllowCoop then
        ZO_CheckButton_SetCheckState(tab.chkAllowCoop, draft.allowCoop == true)
    end
    local questParchEnabled = (draft.parchmentEnabled == true)
    if tab.chkParchmentEnabled then
        ZO_CheckButton_SetCheckState(tab.chkParchmentEnabled, questParchEnabled)
    end
    if tab.parchmentMediumComboBox then
        local targetMedium = Addon.QuestDraftStore:NormalizeParchmentMedium(draft.parchmentMedium)
        local selected = tab.parchmentMediumComboBox:GetSelectedItemData()
        if not selected or selected.parchmentMedium ~= targetMedium then
            tab.parchmentMediumComboBox:SetSelectedItemByEval(function(item)
                return item.parchmentMedium == targetMedium
            end, true)
        end
    end
    Addon.JournalWidgets.SetComboBoxEnabled(
        tab.parchmentMediumDropdown,
        tab.parchmentMediumComboBox,
        tab.lblParchmentMedium,
        questParchEnabled
    )
end

function EditorPane.RefreshWorldProfileStatus(tab, draft)
    if not tab or not tab.lblWorldProfileStatus then return end
    if not Addon.WorldProfile or not Addon.WorldProfile.ValidateQuestForMaster then
        tab.lblWorldProfileStatus:SetHidden(true)
        return
    end
    draft = draft or (Addon.QuestRepository and Addon.QuestRepository:GetDraft())
    if not draft then
        tab.lblWorldProfileStatus:SetHidden(true)
        return
    end

    local res = Addon.WorldProfile:ValidateQuestForMaster(draft, draft.recipientAccount, draft.recipientCharacterName)
    if not res or res.status == "none" then
        tab.lblWorldProfileStatus:SetText("")
        tab.lblWorldProfileStatus:SetHidden(true)
        return
    end

    local text
    if res.status == "green" then
        text = "|c33FF33" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_GREEN", res.accountName or "") .. "|r"
    elseif res.status == "red" then
        text = "|cFF5555" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_RED_DLC", res.accountName or "") .. "|r"
    elseif res.reason == "phasing_mismatch" then
        text = "|cFFD700" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_YELLOW_PHASING", res.characterName or res.accountName or "") .. "|r"
    elseif res.reason == "no_char_profile" then
        text = "|cFFD700" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_YELLOW_NO_CHAR", res.characterName or "") .. "|r"
    else
        text = "|cFFD700" .. Addon.Locale:Get("WORLD_PROFILE_STATUS_YELLOW_NO_PROFILE", res.accountName or "") .. "|r"
    end

    tab.lblWorldProfileStatus:SetText(text)
    tab.lblWorldProfileStatus:SetHidden(false)
end

function EditorPane.Refresh(tab)
    local draft = Addon.QuestRepository:GetDraft()
    RefreshEditorBaseAndArea(tab, draft)
    EditorPane.RefreshWorldProfileStatus(tab, draft)
    RefreshEditorTargetConfig(tab, draft)
    RefreshEditorDiscoveries(tab, draft)
    RefreshEditorDialoguesAndOptions(tab, draft)
    EditorPane.LayoutSections(tab)
end
