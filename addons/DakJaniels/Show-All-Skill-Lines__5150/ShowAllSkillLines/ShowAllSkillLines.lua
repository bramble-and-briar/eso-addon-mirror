local function SkillLineHasDisplayName(skillLineData)
    local skillLineName = skillLineData:GetName()
    return skillLineName ~= nil and skillLineName ~= ""
end

local function IsLockedNonClassPlayerSkillLine(skillLineData)
    if not skillLineData or not skillLineData.IsPlayerSkillLine or not skillLineData:IsPlayerSkillLine() then
        return false
    end

    return not skillLineData:IsAvailable()
        and not skillLineData:IsProgressionAccountWide()
        and not skillLineData:IsClassSkillLine()
        and not skillLineData:IsAdvised()
end

local function ApplyLockedSkillLineProgress(skillLineData, xpBar, nameLabel, formattedName, noWrap, animateInstantly)
    local currentRank = skillLineData:GetCurrentRank() or 0
    local EMPTY_LAST_RANK_XP = 0
    local EMPTY_NEXT_RANK_XP = 1
    local EMPTY_CURRENT_XP = 0
    ZO_SkillInfoXPBar_SetValue(
        xpBar,
        currentRank,
        EMPTY_LAST_RANK_XP,
        EMPTY_NEXT_RANK_XP,
        EMPTY_CURRENT_XP,
        noWrap,
        animateInstantly
    )

    if nameLabel then
        local unlockText = skillLineData:GetUnlockText()
        if unlockText and unlockText ~= "" then
            nameLabel:SetText(zo_strformat("<<1>> - <<2>>", formattedName, unlockText))
        end
    end
end

-- Keyboard tree. Same body as ZO_Skills.lua RebuildSkillLineList, without the availability filter.
-- SKILL_TYPE_CHAMPION has no header icons in ZO_SkillTypeData:BuildStaticData.
function ZO_SkillsManager:RebuildSkillLineList()
    self.skillLinesTree:Reset()
    ZO_ClearTable(self.skillLineIdToNode)
    local nodeToSelect = nil
    for _, skillTypeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        if skillTypeData:GetSkillType() ~= SKILL_TYPE_CHAMPION then
            local parent
            for _, skillLineData in skillTypeData:SkillLineIterator() do
                if SkillLineHasDisplayName(skillLineData) then
                    if not parent then
                        parent = self.skillLinesTree:AddNode("ZO_SkillIconHeader", skillTypeData)
                    end
                    local node = self.skillLinesTree:AddNode("ZO_SkillsNavigationEntry", skillLineData, parent)
                    self.skillLineIdToNode[skillLineData:GetId()] = node
                end
            end
            if skillTypeData.skillType == SKILL_TYPE_CLASS and not IsCurrentCampaignVengeanceRuleset() then
                local subclassingData = {
                    isSubclassingNode = true,
                }
                local node = self.skillLinesTree:AddNode("ZO_SkillsNavigationEntry", subclassingData, parent)
                if self.selectSubclassing then
                    nodeToSelect = node
                    self.selectSubclassing = false
                end
            end
        end
    end

    self.skillLinesTree:Commit(nodeToSelect)

    local selectedData = self.skillLinesTree:GetSelectedData()
    local FORCE_INIT = true
    self:RefreshSkillLineInfo(FORCE_INIT)
    self:RefreshSkillPointInfo()
    if selectedData.isSubclassingNode then
        self.skillListRefreshGroup:MarkDirty("Visible")
    else
        self.skillListRefreshGroup:MarkDirty("List")
    end
    self.skillListRefreshGroup:TryClean()

    if self.selectSkillDataOnRefresh ~= nil then
        local skillLineData = self.selectSkillDataOnRefresh:GetSkillLineData()
        self.skillLinesTree:SelectNode(self.skillLineIdToNode[skillLineData:GetId()])
        self:ScrollToSkillData(self.selectSkillDataOnRefresh)
        self.selectSkillDataOnRefresh = nil
    end
end

-- Gamepad category list. Same body as GamepadSkills.lua RefreshCategoryList, without the availability filter.
function ZO_GamepadSkills:RefreshCategoryList()
    self.categoryList:Clear()

    local function SkillLineGamepadEntryProgressBarNarrationText(entryData)
        local barMax = entryData.nextRankXP
        if barMax then
            local barMin = entryData.lastRankXP or 0
            local barValue = entryData.currentXP or 0
            return ZO_GetProgressBarNarrationText(barMin, barMax, barValue)
        end
    end

    local skillLineNarrationText = function(entryData, entryControl)
        local narrations = {}
        local skillLineData = entryData.skillLineData
        if not skillLineData.isClassMastery then
            ZO_AppendNarration(
                narrations,
                SCREEN_NARRATION_MANAGER:CreateNarratableObject(GetString(SI_SKILLS_GAMEPAD_RANK_NARRATION))
            )
            ZO_AppendNarration(narrations, SCREEN_NARRATION_MANAGER:CreateNarratableObject(skillLineData.currentRank))
        end
        ZO_AppendNarration(narrations, SCREEN_NARRATION_MANAGER:CreateNarratableObject(entryData.text))
        ZO_AppendNarration(narrations, ZO_GetSharedGamepadEntrySubLabelNarrationText(entryData, entryControl))
        ZO_AppendNarration(narrations, SkillLineGamepadEntryProgressBarNarrationText(skillLineData))
        ZO_AppendNarration(narrations, ZO_GetSharedGamepadEntryStackCountNarrationText(entryData, entryControl))
        ZO_AppendNarration(narrations, ZO_GetSharedGamepadEntryStatusIndicatorNarrationText(entryData, entryControl))
        return narrations
    end

    local scribeLibraryEntryData =
        ZO_GamepadEntryData:New(zo_strformat(SI_SKILLS_ENTRY_NAME_FORMAT, GetString(SI_SCRIBING_TITLE)))
    scribeLibraryEntryData.isScribeLibrary = true
    self.categoryList:AddEntry("ZO_GamepadMenuEntryTemplate", scribeLibraryEntryData)

    if ZO_SKILLS_ADVISOR_SINGLETON:CanUseSkillsAdvisor() then
        local skillsAdvisorEntryData =
            ZO_GamepadEntryData:New(zo_strformat(SI_SKILLS_ENTRY_NAME_FORMAT, GetString(SI_SKILLS_ADVISOR_TITLE)))
        skillsAdvisorEntryData.isSkillsAdvisor = true
        self.categoryList:AddEntry("ZO_GamepadMenuEntryTemplate", skillsAdvisorEntryData)
    end

    for _, skillTypeData in SKILLS_DATA_MANAGER:SkillTypeIterator() do
        if skillTypeData:GetSkillType() ~= SKILL_TYPE_CHAMPION then
            local isHeader = true
            for _, skillLineData in skillTypeData:SkillLineIterator() do
                if SkillLineHasDisplayName(skillLineData) then
                    local function IsSkillLineNew()
                        return skillLineData:IsSkillLineOrAbilitiesNew()
                    end

                    local data = ZO_GamepadEntryData:New()
                    data:SetNew(IsSkillLineNew)
                    data.skillLineData = skillLineData
                    data.narrationText = skillLineNarrationText

                    if skillLineData:IsClassMastery() then
                        self.categoryList:AddEntry("ZO_GamepadMenuEntryTemplate", data)
                    elseif isHeader then
                        data:SetHeader(skillTypeData:GetName())
                        self.categoryList:AddEntry("ZO_GamepadSkillLineEntryTemplateWithHeader", data)
                    else
                        self.categoryList:AddEntry("ZO_GamepadSkillLineEntryTemplate", data)
                    end

                    isHeader = false
                end
            end
            if skillTypeData.skillType == SKILL_TYPE_CLASS and not IsCurrentCampaignVengeanceRuleset() then
                local data = ZO_GamepadEntryData:New(
                    zo_strformat(SI_SKILLS_ENTRY_NAME_FORMAT, GetString(SI_SKILLS_SUBCLASSING_ENTRY_NAME))
                )
                data.isSubclassing = true
                self.categoryList:AddEntry("ZO_GamepadMenuEntryTemplate", data)
            end
        end
    end
    self.categoryList:Commit()

    local selectSkillData = ZO_GAMEPAD_SKILLS_ADVISOR_SUGGESTIONS_WINDOW:GetSelectSkillData()
    if selectSkillData then
        local categoryEntryIndex = self:GetSkillLineEntryIndex(selectSkillData:GetSkillLineData())
        if categoryEntryIndex then
            self.categoryList:SetSelectedIndexWithoutAnimation(categoryEntryIndex)
        end
        ZO_GAMEPAD_SKILLS_ADVISOR_SUGGESTIONS_WINDOW:SetSelectSkillData(nil)
    elseif self.initialCategoryListIndex then
        self.categoryList:SetSelectedIndexWithoutAnimation(self.initialCategoryListIndex)
        self.initialCategoryListIndex = nil
    end

    self:RefreshPointsDisplay()
end

local originalSkillLineInfoKeyboardRefresh = ZO_SkillLineInfo_Keyboard_Refresh
function ZO_SkillLineInfo_Keyboard_Refresh(
    skillLineInfo,
    skillLineData,
    forceInit,
    animateInstantly,
    isDisabled,
    isSubclassing
)
    originalSkillLineInfoKeyboardRefresh(
        skillLineInfo,
        skillLineData,
        forceInit,
        animateInstantly,
        isDisabled,
        isSubclassing
    )
    if IsLockedNonClassPlayerSkillLine(skillLineData) then
        local withTraining = true
        local DONT_WRAP = true
        ApplyLockedSkillLineProgress(
            skillLineData,
            skillLineInfo.xpBar,
            skillLineInfo.name,
            skillLineData:GetFormattedName(withTraining),
            DONT_WRAP,
            animateInstantly
        )
    end
end

local originalGamepadSkillLineXpBarSetup = ZO_GamepadSkillLineXpBar_Setup
function ZO_GamepadSkillLineXpBar_Setup(skillLineData, xpBar, nameControl, noWrap)
    originalGamepadSkillLineXpBarSetup(skillLineData, xpBar, nameControl, noWrap)
    if IsLockedNonClassPlayerSkillLine(skillLineData) then
        ApplyLockedSkillLineProgress(skillLineData, xpBar, nameControl, skillLineData:GetFormattedName(), noWrap)
    end
end
