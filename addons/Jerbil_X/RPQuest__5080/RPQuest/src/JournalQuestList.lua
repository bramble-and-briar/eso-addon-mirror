-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0005-separacion-misiones-preparacion-y-juego.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0019-protocolo-world-profile-rpqw1-y-sincronizacion-correo.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalQuestList = {}
local JournalQuestList = Addon.JournalQuestList

local PANEL_NAME = Addon.JournalWidgets.PANEL_NAME
local CreateStyledButton = Addon.JournalWidgets.CreateStyledButton
local Accordion = Addon.JournalAccordion
local QUEST_SECTIONS = Accordion.QUEST_SECTIONS
local SECTION_DEFINITIONS = Accordion.SECTION_DEFINITIONS
local ROW_STEP = Accordion.ROW_STEP
local LIST_WIDTH = Accordion.LIST_WIDTH

function JournalQuestList:IsValidSectionKey(sectionKey)
    if not sectionKey then return false end
    for _, key in ipairs(QUEST_SECTIONS) do
        if key == sectionKey then
            return true
        end
    end
    return false
end

function JournalQuestList:SetSelectedQuestId(tab, questId)
    if tab.selectedQuestId ~= questId then
        tab._manualSectionKey = nil
    end
    tab.selectedQuestId = questId
    if Addon.QuestRepository and Addon.QuestRepository.SetLastSelectedQuestId then
        Addon.QuestRepository:SetLastSelectedQuestId(questId)
    end
end

function JournalQuestList:GetExpandedSectionKey(tab)
    if not tab.collapsedSections then return nil end
    for _, key in ipairs(QUEST_SECTIONS) do
        if tab.collapsedSections[key] == false then
            return key
        end
    end
    return nil
end

function JournalQuestList:ExpandOnlySection(tab, sectionKey)
    if not sectionKey or not tab.collapsedSections then return end
    for _, key in ipairs(QUEST_SECTIONS) do
        tab.collapsedSections[key] = (key ~= sectionKey)
    end
    if Addon.QuestRepository and Addon.QuestRepository.SetLastSectionKey then
        Addon.QuestRepository:SetLastSectionKey(sectionKey)
    end
end

function JournalQuestList:GetQuestSectionKey(quest)
    if not quest then return nil end
    if quest.isTutorial == true then
        return "showcase"
    elseif Addon.QuestRepository:IsPreparedQuest(quest) then
        local lifecycle = Addon.QuestRepository:GetQuestLifecycle(quest)
        return (lifecycle == Addon.Constants.QUEST_LIFECYCLE.DRAFT) and "preparing" or "sent"
    elseif Addon.QuestRepository:IsOfferedQuest(quest) then
        return "pending"
    elseif quest.completed then
        return "completed"
    end
    return "missions"
end

function JournalQuestList:PartitionQuestsBySection(allQuests)
    local lifecycles = Addon.Constants.QUEST_LIFECYCLE
    local buckets = {
        showcase = {},
        pending = {},
        missions = {},
        completed = {},
        preparing = {},
        sent = {},
    }
    for _, q in ipairs(allQuests) do
        if q.isTutorial == true then
            table.insert(buckets.showcase, q)
        elseif Addon.QuestRepository:IsPreparedQuest(q) then
            local lifecycle = Addon.QuestRepository:GetQuestLifecycle(q)
            if lifecycle == lifecycles.DRAFT then
                table.insert(buckets.preparing, q)
            else
                table.insert(buckets.sent, q)
            end
        elseif Addon.QuestRepository:IsOfferedQuest(q) then
            table.insert(buckets.pending, q)
        elseif q.completed then
            table.insert(buckets.completed, q)
        else
            table.insert(buckets.missions, q)
        end
    end
    return buckets
end

function JournalQuestList:EnsureExpandedSectionWithQuests(tab, buckets, activeQuest)
    if not tab.collapsedSections then return end
    local manualKey = tab._manualSectionKey
    tab._userToggledSection = nil
    if manualKey and self:IsValidSectionKey(manualKey) and tab.collapsedSections[manualKey] == false then
        return
    end

    if tab.selectedQuestId then
        local selected = Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
        local selectedKey = self:GetQuestSectionKey(selected)
        if selectedKey and buckets[selectedKey] and #buckets[selectedKey] > 0 then
            if tab.collapsedSections[selectedKey] ~= false then
                self:ExpandOnlySection(tab, selectedKey)
            end
            return
        end
    end

    for _, key in ipairs(QUEST_SECTIONS) do
        if #buckets[key] > 0 and tab.collapsedSections[key] == false then
            return
        end
    end

    local targetKey = nil
    if activeQuest then
        local activeKey = self:GetQuestSectionKey(activeQuest)
        if activeKey and buckets[activeKey] and #buckets[activeKey] > 0 then
            targetKey = activeKey
        end
    end

    if not targetKey then
        for _, key in ipairs(QUEST_SECTIONS) do
            if key ~= "showcase" and #buckets[key] > 0 then
                targetKey = key
                break
            end
        end
    end

    if not targetKey then
        targetKey = "showcase"
    end

    self:ExpandOnlySection(tab, targetKey)
end

function JournalQuestList:RestoreUiState(tab)
    tab._manualSectionKey = nil
    local uiState = Addon.QuestRepository and Addon.QuestRepository.GetJournalUiState and Addon.QuestRepository:GetJournalUiState() or {}
    local savedQuestId = uiState.lastSelectedQuestId
    local savedQuest = (savedQuestId and Addon.QuestRepository and Addon.QuestRepository.GetQuestById)
        and Addon.QuestRepository:GetQuestById(savedQuestId)
        or nil
    local targetSection = (savedQuest and self:GetQuestSectionKey(savedQuest))
        or (self:IsValidSectionKey(uiState.lastSectionKey) and uiState.lastSectionKey)
        or nil
    tab.collapsedSections = {}
    for _, key in ipairs(QUEST_SECTIONS) do
        tab.collapsedSections[key] = (key ~= targetSection)
    end
    tab.selectedQuestId = savedQuest and savedQuest.id or nil
end

local function EnsureShareWorldProfileDialog()
    if ESO_Dialogs["RPQUEST_SHARE_WORLD_PROFILE"] then
        return
    end
    ESO_Dialogs["RPQUEST_SHARE_WORLD_PROFILE"] = {
        title = { text = Addon.Locale:Get("DLG_SHARE_WORLD_PROFILE_TITLE") },
        mainText = { text = Addon.Locale:Get("DLG_SHARE_WORLD_PROFILE_TEXT") },
        editBox = {
            maxInputCharacters = Addon.Constants.TEXT_LIMITS.ACCOUNT_NAME,
        },
        buttons = {
            {
                requiresTextInput = true,
                text = Addon.Locale:Get("BTN_MAIL_SEND_CONFIRM"),
                callback = function(dialog)
                    local target = ZO_Dialogs_GetEditBoxText(dialog)
                    if target and Addon.MailTransport and Addon.MailTransport.SendWorldProfile then
                        local ok, errKey = Addon.MailTransport:SendWorldProfile(target)
                        if not ok and errKey and Addon.Announcements and Addon.Announcements.ShowAlert then
                            Addon.Announcements:ShowAlert(Addon.Locale:Get(errKey), true)
                        end
                    end
                end,
            },
            { text = SI_DIALOG_CANCEL },
        },
    }
end

function JournalQuestList:BuildLeftColumn(tab, panel)
    local leftCol = WINDOW_MANAGER:CreateControl(PANEL_NAME .. "_LeftCol", panel, CT_CONTROL)
    leftCol:SetDimensions(340, 620)
    leftCol:SetAnchor(TOPLEFT, panel, TOPLEFT, 5, 7)
    leftCol:SetAnchor(BOTTOMLEFT, panel, BOTTOMLEFT, 5, -25)
    tab.leftCol = leftCol

    tab.newBtn = CreateStyledButton(
        PANEL_NAME .. "_NewBtn",
        leftCol,
        130,
        28,
        Addon.Locale:Get("BTN_NEW_QUEST"),
        function()
            tab:OpenCreateEditor()
        end
    )
    tab.newBtn:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 4, 4)

    tab.shareProfileBtn = CreateStyledButton(
        PANEL_NAME .. "_ShareProfileBtn",
        leftCol,
        182,
        28,
        Addon.Locale:Get("BTN_SHARE_WORLD_PROFILE"),
        function()
            local defaultMaster = ""
            local selected = tab.selectedQuestId and Addon.QuestRepository and Addon.QuestRepository:GetQuestById(tab.selectedQuestId)
            if selected and type(selected.senderDisplayName) == "string" and selected.senderDisplayName ~= "" then
                defaultMaster = selected.senderDisplayName
            end
            ZO_Dialogs_ShowDialog("RPQUEST_SHARE_WORLD_PROFILE", nil, { initialEditText = defaultMaster })
        end
    )
    tab.shareProfileBtn:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 142, 4)

    tab.rowBindings = {}

    local listScroll = WINDOW_MANAGER:CreateControlFromVirtual(PANEL_NAME .. "_ListScroll", leftCol, "ZO_ScrollContainer")
    listScroll:SetDimensions(328, 560)
    listScroll:SetAnchor(TOPLEFT, leftCol, TOPLEFT, 0, 42)
    listScroll:SetAnchor(BOTTOMRIGHT, leftCol, BOTTOMRIGHT, -12, -44)
    listScroll:SetHidden(true)
    tab.listScroll = listScroll

    local listScrollChild = (listScroll.GetNamedChild and listScroll:GetNamedChild("ScrollChild")) or listScroll
    listScrollChild:SetDimensions(LIST_WIDTH, 1)
    tab.listScrollChild = listScrollChild

    Accordion:CreateSections(tab, listScrollChild)

    local chkAutoOpen = Addon.JournalWidgets.CreateCheckButton(
        PANEL_NAME .. "_ChkAutoOpenOnReceive",
        leftCol,
        Addon.Locale:Get("CHK_AUTO_OPEN_ON_RECEIVE"),
        function(isChecked)
            if Addon.QuestRepository then
                Addon.QuestRepository:SetSetting("autoOpenJournalOnReceive", isChecked)
            end
        end
    )
    chkAutoOpen:SetAnchor(BOTTOMLEFT, leftCol, BOTTOMLEFT, 4, -10)
    local chkLabel = chkAutoOpen.GetNamedChild and chkAutoOpen:GetNamedChild("Label")
    if chkLabel and chkLabel.SetWidth then
        chkLabel:SetWidth(280)
    end
    ZO_CheckButton_SetCheckState(
        chkAutoOpen,
        Addon.QuestRepository and Addon.QuestRepository:GetSetting("autoOpenJournalOnReceive") == true
    )
    tab.chkAutoOpenJournalOnReceive = chkAutoOpen

    EnsureShareWorldProfileDialog()
end

function JournalQuestList:ToggleSection(tab, sectionKey)
    if not sectionKey or not tab.collapsedSections then return end
    if tab.collapsedSections[sectionKey] == false then
        return
    end
    tab._userToggledSection = sectionKey
    tab._manualSectionKey = sectionKey
    self:ExpandOnlySection(tab, sectionKey)
    tab:RefreshQuestList()
end

function JournalQuestList:RefreshQuestList(tab, allQuests, activeQuest)
    if not tab.panel then return end

    allQuests = allQuests or Addon.QuestRepository:GetAllQuests()
    activeQuest = activeQuest or Addon.QuestRepository:GetActiveQuest()
    tab.rowBindings = {}

    if tab.listScroll then
        tab.listScroll:SetHidden(false)
    end

    local buckets = self:PartitionQuestsBySection(allQuests)
    self:EnsureExpandedSectionWithQuests(tab, buckets, activeQuest)
    local displayRows = {}

    for _, def in ipairs(SECTION_DEFINITIONS) do
        local sectionKey = def.key
        local quests = buckets[sectionKey]
        local section = tab.accordionSections and tab.accordionSections[sectionKey]
        local hasQuests = (#quests > 0)
        local isVisible = hasQuests or (def.alwaysVisible == true)
        local targetOpen = isVisible and (tab.collapsedSections[sectionKey] == false)

        if isVisible then
            local headerText = Accordion:FormatSectionHeaderText(tab, sectionKey, def.localeKey, #quests)
            table.insert(displayRows, {
                isHeader = true,
                sectionKey = sectionKey,
                text = headerText,
            })

            if section then
                section.isVisible = true
                section.headerBtn:SetText(headerText)
                section.headerBtn:SetMouseEnabled(true)
            end

            if hasQuests then
                if section then
                    section.fullHeight = #quests * ROW_STEP
                    if section.emptyLabel then
                        section.emptyLabel:SetHidden(true)
                    end
                end

                for idx, q in ipairs(quests) do
                    local titleText, suffixText = Accordion:FormatQuestRowText(tab, q, sectionKey, def.isCompleted, activeQuest)
                    local rowText = titleText .. (suffixText or "")
                    if not tab.collapsedSections[sectionKey] then
                        table.insert(displayRows, {
                            isHeader = false,
                            questId = q.id,
                            text = rowText,
                        })
                    end
                    if section then
                        local rowBtn = tab:EnsureAccordionRow(sectionKey, section, idx)
                        rowBtn._questId = q.id
                        rowBtn._titleLabel:SetText(titleText)
                        local trimmedSuffix = suffixText and suffixText:gsub("^%s+", "") or ""
                        rowBtn._titleLabel:ClearAnchors()
                        rowBtn._titleLabel:SetAnchor(TOPLEFT, rowBtn, TOPLEFT, 0, 0)
                        if trimmedSuffix ~= "" then
                            rowBtn._statusLabel:SetText(trimmedSuffix)
                            rowBtn._statusLabel:SetHidden(false)
                            rowBtn._titleLabel:SetAnchor(BOTTOMRIGHT, rowBtn._statusLabel, BOTTOMLEFT, -6, 0)
                        else
                            rowBtn._statusLabel:SetText("")
                            rowBtn._statusLabel:SetHidden(true)
                            rowBtn._titleLabel:SetAnchor(BOTTOMRIGHT, rowBtn, BOTTOMRIGHT, 0, 0)
                        end
                        rowBtn:SetMouseEnabled(true)
                        rowBtn:SetHidden(false)
                    end
                end

                if section then
                    for idx = #quests + 1, #section.rowPool do
                        section.rowPool[idx]._questId = nil
                        section.rowPool[idx]:SetHidden(true)
                    end
                end
            else
                local emptyText = Addon.Locale:Get("EMPTY_ACTIVE_QUESTS")
                if not tab.collapsedSections[sectionKey] then
                    table.insert(displayRows, {
                        isHeader = false,
                        isEmptyMessage = true,
                        sectionKey = sectionKey,
                        text = emptyText,
                    })
                end
                if section then
                    section.fullHeight = ROW_STEP * 2
                    local emptyLabel = Accordion:EnsureSectionEmptyLabel(sectionKey, section)
                    emptyLabel:SetText(emptyText)
                    emptyLabel:SetHidden(false)
                    for idx = 1, #section.rowPool do
                        section.rowPool[idx]._questId = nil
                        section.rowPool[idx]:SetHidden(true)
                    end
                end
            end
        elseif section then
            section.isVisible = false
            section.fullHeight = 0
            if section.emptyLabel then
                section.emptyLabel:SetHidden(true)
            end
            for idx = 1, #section.rowPool do
                section.rowPool[idx]._questId = nil
                section.rowPool[idx]:SetHidden(true)
            end
        end

        if section then
            if targetOpen ~= section.isOpen then
                tab:AnimateSection(sectionKey, section, targetOpen)
            elseif not (section.timeline and section.timeline:IsPlaying()) then
                section.openPercentage = targetOpen and 1 or 0
                section.childContainer:SetAlpha(section.openPercentage)
            end
        end
    end

    tab.rowBindings = displayRows
    tab:UpdateAccordionLayout()
end
