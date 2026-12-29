-- Menu.lua (Helix Rotations - Block 1/6)
-- Ingame-Einstellungsmenü (LibAddonMenu-2.0), Tooltips & Live-Menü-Aktualisierung

Rotations = Rotations or {}
local HelixLang = Rotations.Lang
local HelixSkillDB = Rotations.SkillDB
local HelixStackDB = Rotations.StackDB

-- Kurz-Referenzen auf die von Rotations.lua bereitgestellten Konstanten & Helfer
local BAR_PRIMARY = Rotations.BAR_PRIMARY
local BAR_BACKUP = Rotations.BAR_BACKUP
local BAR_WEREWOLF = Rotations.BAR_WEREWOLF
local MAX_SLOT = Rotations.MAX_SLOT
local MAX_MENU_SKILLS = Rotations.MAX_MENU_SKILLS

local Trim = Rotations.Trim
local CleanAbilityName = Rotations.CleanAbilityName
local LowerText = Rotations.LowerText
local ChatMsg = Rotations.ChatMsg
local GetCraftedId = Rotations.GetCraftedId
local IsWeaponSkill = Rotations.IsWeaponSkill
local IsFocusStackSkill = Rotations.IsFocusStackSkill
local IsMoltenWhipSkill = Rotations.IsMoltenWhipSkill
local IsStoneGiantSkill = Rotations.IsStoneGiantSkill
local IsBoundArmamentsSkill = Rotations.IsBoundArmamentsSkill
local IsBuiltinStackSkill = Rotations.IsBuiltinStackSkill
local GetEffectiveSkillCost = Rotations.GetEffectiveSkillCost
local GetPowerTypeShortName = Rotations.GetPowerTypeShortName
local GetFallbackDurationSeconds = Rotations.GetFallbackDurationSeconds
local GetLinkedStackRule = Rotations.GetLinkedStackRule
local GetEffectiveStackThreshold = Rotations.GetEffectiveStackThreshold
local FormatStackRuleKey = Rotations.FormatStackRuleKey
local ParseSkillIdCsv = Rotations.ParseSkillIdCsv

-- Gemeinsame Formatierungs- & Sortier-Helfer (auch von /hr diag & /hr opener genutzt)
function Rotations.FormatBarAndSlot(abilityId)
    local bars = Rotations.AbilityBars[abilityId] or {}
    local slots = Rotations.AbilitySlots[abilityId] or {}
    local meta = Rotations.AbilityMeta[abilityId]
    local isUlt = (slots[BAR_PRIMARY] == MAX_SLOT or slots[BAR_BACKUP] == MAX_SLOT or slots[BAR_WEREWOLF] == MAX_SLOT)
    local suffix = isUlt and " [Ult]" or ""

    if bars[BAR_PRIMARY] and bars[BAR_BACKUP] then
        return HelixLang.L("SKILL_LOC_BOTH", slots[BAR_PRIMARY], slots[BAR_BACKUP], suffix)
    elseif bars[BAR_PRIMARY] then
        return HelixLang.L("SKILL_LOC_FRONT", slots[BAR_PRIMARY], suffix)
    elseif bars[BAR_BACKUP] then
        return HelixLang.L("SKILL_LOC_BACK", slots[BAR_BACKUP], suffix)
    elseif bars[BAR_WEREWOLF] then
        local wwSuffix = (meta and meta.isKnownWW) and HelixLang.L("SKILL_LOC_WW_SAVED") or ""
        return HelixLang.L("SKILL_LOC_WW", slots[BAR_WEREWOLF], suffix, wwSuffix)
    end
    return HelixLang.L("SKILL_LOC_UNKNOWN")
end

function Rotations.GetSortedSlottedAbilityIds()
    local sortedIds = {}
    for abilityId in pairs(Rotations.SlottedAbilities) do
        table.insert(sortedIds, abilityId)
    end
    table.sort(sortedIds, function(a, b)
        local barsA, barsB = Rotations.AbilityBars[a] or {}, Rotations.AbilityBars[b] or {}
        local slotsA, slotsB = Rotations.AbilitySlots[a] or {}, Rotations.AbilitySlots[b] or {}
        local function BarGroup(bars)
            if bars[BAR_PRIMARY] and not bars[BAR_BACKUP] then return 1 end
            if bars[BAR_BACKUP] and not bars[BAR_PRIMARY] then return 2 end
            if bars[BAR_PRIMARY] and bars[BAR_BACKUP] then return 3 end
            if bars[BAR_WEREWOLF] then return 4 end
            return 5
        end
        local groupA, groupB = BarGroup(barsA), BarGroup(barsB)
        if groupA ~= groupB then
            return groupA < groupB
        end
        local slotA = slotsA[BAR_PRIMARY] or slotsA[BAR_BACKUP] or slotsA[BAR_WEREWOLF] or 99
        local slotB = slotsB[BAR_PRIMARY] or slotsB[BAR_BACKUP] or slotsB[BAR_WEREWOLF] or 99
        if slotA ~= slotB then
            return slotA < slotB
        end
        return a < b
    end)
    if #sortedIds > MAX_MENU_SKILLS then
        local trimmed = {}
        for i = 1, MAX_MENU_SKILLS do
            trimmed[i] = sortedIds[i]
        end
        return trimmed
    end
    return sortedIds
end
-- Menu.lua (Helix Rotations - Block 2/6)

function Rotations.FormatSkillStackTags(abilityId, cfg, settings, compact)
    if not cfg then
        return ""
    end
    local isDe = (HelixLang and HelixLang.ActiveLanguage == "de")
    local reqWord = compact and "!" or (isDe and ", Pflicht" or ", Required")
    local parts = {}

    local cMode = cfg.cruxMode or "OFF"
    if cMode == "AT_LEAST" or cMode == "BELOW" then
        local cReq = math.max(1, math.floor((cfg.cruxStacks or 3) + 0.5))
        local op = (cMode == "AT_LEAST") and ">=" or "<"
        local cruxWord = isDe and "Krux" or "Crux"
        local suffix = (cfg.cruxOnly == true) and reqWord or ""
        table.insert(parts, string.format(compact and (cruxWord .. "%s%d%s") or (cruxWord .. " %s %d%s"), op, cReq, suffix))
    end

    local sMode = cfg.stackMode or "AUTO"
    local lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    if sMode == "DISABLED" then
        table.insert(parts, compact and (isDe and "St:Aus" or "St:Off") or (isDe and "Stacks: Aus" or "Stacks: Off"))
    elseif sMode ~= "AUTO" then
        local sReq = GetEffectiveStackThreshold(abilityId, lName, cfg, settings)
        local isTarget = (sMode == "TARGET_AT_LEAST" or sMode == "TARGET_BELOW")
        local op = (sMode == "AT_LEAST" or sMode == "TARGET_AT_LEAST") and ">=" or "<"
        local suffix = (cfg.stackOnly == true) and reqWord or ""
        local buffQ = Trim(cfg.stackBuffName or "")
        local bInfo = (not compact and buffQ ~= "") and (" (" .. buffQ .. ")") or ""
        if isTarget then
            table.insert(parts, string.format(compact and (isDe and "ZSt%s%d%s" or "TSt%s%d%s") or (isDe and "Ziel-Stacks %s %d%s%s" or "Target Stacks %s %d%s%s"), op, sReq, suffix, bInfo))
        else
            table.insert(parts, string.format(compact and "St%s%d%s" or "Stacks %s %d%s%s", op, sReq, suffix, bInfo))
        end
    else
        local linkedRule = GetLinkedStackRule(abilityId, lName, cfg)
        if cfg.stackThreshold and cfg.stackThreshold > 0 and (IsBuiltinStackSkill(abilityId, lName) or linkedRule) then
            local thr = math.floor(cfg.stackThreshold + 0.5)
            table.insert(parts, string.format(compact and "StAuto:%d" or "Stacks Auto: %d", thr))
        elseif linkedRule and linkedRule.kind ~= "CRUX" then
            local src = Rotations.StackRuleSources[linkedRule.key] or "default"
            local srcTag = (src == "default") and "DB" or "OV"
            local excl = (linkedRule.only == true) and reqWord or ""
            table.insert(parts, string.format(compact and "%s:%s%d%s" or "StackDB(%s): %s %d%s", srcTag, linkedRule.operator, linkedRule.threshold, excl))
        end
    end

    if #parts == 0 then
        return ""
    end
    if compact then
        return ",[" .. table.concat(parts, ";") .. "]"
    end
    return " [" .. table.concat(parts, " | ") .. "]"
end

-- Tooltips für Skill-Submenüs
local function GetTooltipAnchor(anchorControl)
    local left = anchorControl and anchorControl.GetLeft and anchorControl:GetLeft()
    if type(left) == "number" and left < 420 then
        return LEFT, 20, RIGHT
    end
    return RIGHT, -20, LEFT
end

function Rotations.HideSkillTooltip()
    if ClearTooltip then
        if AbilityTooltip then
            ClearTooltip(AbilityTooltip)
        end
        if InformationTooltip then
            ClearTooltip(InformationTooltip)
        end
    end
end

local UpdateSlotInfoText

local function ShowSkillTooltip(anchorControl, abilityId)
    if not anchorControl or not abilityId or not InitializeTooltip or not ClearTooltip then
        return
    end

    local meta = Rotations.AbilityMeta and Rotations.AbilityMeta[abilityId]
    local isUnresolvedCrafted = (meta and meta.unresolvedCrafted == true)
    local abilityName = isUnresolvedCrafted and "" or CleanAbilityName(GetAbilityName(abilityId))
    local abilityExists = (not DoesAbilityExist) or DoesAbilityExist(abilityId)
    local anchorPoint, offsetX, relPoint = GetTooltipAnchor(anchorControl)

    if AbilityTooltip and AbilityTooltip.SetAbilityId and not isUnresolvedCrafted and abilityExists and abilityName ~= "" then
        ClearTooltip(AbilityTooltip)
        InitializeTooltip(AbilityTooltip, anchorControl, anchorPoint, offsetX, 0, relPoint)
        AbilityTooltip:SetAbilityId(abilityId)
        if Rotations.skillDebugMode then
            local idLine = (meta and meta.isCrafted and meta.craftedId)
                and HelixLang.L("SKILL_INFO_CRAFTED", abilityId, meta.craftedId)
                or HelixLang.L("SKILL_INFO_ID", abilityId)
            AbilityTooltip:AddLine(idLine, "", 1, 0.84, 0)
            if HelixSkillDB and HelixSkillDB.ResolveGroup then
                local grp = HelixSkillDB.ResolveGroup(abilityId, LowerText(abilityName), GetCraftedId(abilityId))
                if grp and grp.key then
                    AbilityTooltip:AddLine("SkillDB Group: " .. tostring(grp.key), "", 0.65, 0.9, 1)
                end
            end
        end
        return
    end
-- Menu.lua (Helix Rotations - Block 3/6)

    if InformationTooltip then
        ClearTooltip(InformationTooltip)
        InitializeTooltip(InformationTooltip, anchorControl, anchorPoint, offsetX, 0, relPoint)
        InformationTooltip:AddLine(Rotations.GetAbilityDisplayName(abilityId), "ZoFontHeader3", 1, 0.84, 0)
        local desc = Rotations.GetAbilityDescriptionText(abilityId)
        local r, g, b, a = 1, 1, 1, 1
        if ZO_NORMAL_TEXT and ZO_NORMAL_TEXT.UnpackRGBA then
            r, g, b, a = ZO_NORMAL_TEXT:UnpackRGBA()
        end
        if desc ~= "" then
            InformationTooltip:AddLine(desc, "", r, g, b, a)
        else
            InformationTooltip:AddLine(HelixLang.L("SKILL_NO_DESC"), "", r, g, b, a)
        end
        if Rotations.skillDebugMode then
            local idLine = (meta and meta.isCrafted and meta.craftedId)
                and (meta.unresolvedCrafted
                    and HelixLang.L("SKILL_INFO_CRAFTED_UNRES", meta.craftedId)
                    or HelixLang.L("SKILL_INFO_CRAFTED", abilityId, meta.craftedId))
                or HelixLang.L("SKILL_INFO_ID", abilityId)
            InformationTooltip:AddLine(idLine, "", 1, 0.84, 0)
        end
    end
end

local function HookControlForSlotTooltip(ctrl, slotIdx, onlyHeaderBounds)
    if not ctrl or ctrl._hrTooltipHooked or not ZO_PostHookHandler then
        return
    end
    ctrl._hrTooltipHooked = true
    ZO_PostHookHandler(ctrl, "OnMouseEnter", function(self)
        local abilityId = Rotations.skillSlotIds and Rotations.skillSlotIds[slotIdx]
        if not abilityId then
            return
        end
        if onlyHeaderBounds and GetUIMousePosition and self.GetTop then
            local _, mouseY = GetUIMousePosition()
            local top = self:GetTop()
            if type(mouseY) == "number" and type(top) == "number" and mouseY > (top + 42) then
                return
            end
        end
        ShowSkillTooltip(self, abilityId)
    end)
    ZO_PostHookHandler(ctrl, "OnMouseExit", function()
        Rotations.HideSkillTooltip()
    end)
end

function Rotations.AttachSkillTooltips()
    if not Rotations.skillSubmenuRefs then
        return
    end
    for refName, slotIdx in pairs(Rotations.skillSubmenuRefs) do
        local submenu = _G[refName]
        if submenu then
            local hookedAny = false
            if submenu.label and (not submenu.label.IsMouseEnabled or submenu.label:IsMouseEnabled()) then
                HookControlForSlotTooltip(submenu.label, slotIdx, false)
                hookedAny = true
            end
            if submenu.icon and submenu.icon.IsMouseEnabled and submenu.icon:IsMouseEnabled() then
                HookControlForSlotTooltip(submenu.icon, slotIdx, false)
                hookedAny = true
            end
            if submenu.arrow and submenu.arrow.IsMouseEnabled and submenu.arrow:IsMouseEnabled() then
                HookControlForSlotTooltip(submenu.arrow, slotIdx, false)
                hookedAny = true
            end
            if not hookedAny then
                if submenu.bg then
                    HookControlForSlotTooltip(submenu.bg, slotIdx, true)
                elseif submenu.label then
                    HookControlForSlotTooltip(submenu.label, slotIdx, false)
                end
            end
            if not submenu._hrLazyInfoHooked and ZO_PostHookHandler then
                submenu._hrLazyInfoHooked = true
                local targetClickCtrl = submenu.bg or submenu.label or submenu
                ZO_PostHookHandler(targetClickCtrl, "OnMouseUp", function()
                    zo_callLater(function()
                        if submenu.open then
                            UpdateSlotInfoText(slotIdx)
                        end
                    end, 10)
                end)
            end
        end
    end
end

-- Menü-Text- & Control-Helfer
local function BuildSkillHeaderText(abilityId)
    local name = Rotations.GetAbilityDisplayName(abilityId)
    local iconPath = Rotations.GetAbilityDisplayIcon(abilityId)
    local locText = Rotations.FormatBarAndSlot(abilityId)
    return string.format("|t24:24:%s|t %s (%s)", iconPath, name, locText)
end

-- Menu.lua (Helix Rotations - Block 4/6)

local function BuildSkillCombinedDescription(abilityId)
    local name = Rotations.GetAbilityDisplayName(abilityId)
    local lName = LowerText(name)
    local apiDurationSec = Rotations.GetAbilityApiDurationMs(abilityId) / 1000
    local locText = Rotations.FormatBarAndSlot(abilityId)
    local meta = Rotations.AbilityMeta[abilityId]
    local idText
    if meta and meta.isCrafted and meta.craftedId then
        if meta.unresolvedCrafted then
            idText = HelixLang.L("SKILL_INFO_CRAFTED_UNRES", meta.craftedId)
        else
            idText = HelixLang.L("SKILL_INFO_CRAFTED", abilityId, meta.craftedId)
        end
    else
        idText = HelixLang.L("SKILL_INFO_ID", abilityId)
    end

    local descDur = Rotations.GetAutoDurationSeconds(abilityId)
    local fallbackDur = GetFallbackDurationSeconds(abilityId, lName)
    local durText = HelixLang.L("SKILL_INFO_API_DUR", apiDurationSec)
    if apiDurationSec < 2 or (apiDurationSec <= 3 and ((descDur and descDur >= 5) or fallbackDur >= 5)) then
        if descDur and descDur > 0 then
            durText = HelixLang.L("SKILL_INFO_API_DESC_DUR", apiDurationSec, descDur)
        elseif fallbackDur > 0 then
            durText = HelixLang.L("SKILL_INFO_API_FB_DUR", apiDurationSec, fallbackDur)
        end
    end

    local slotsForCost = Rotations.AbilitySlots[abilityId] or {}
    local costBarIdx = slotsForCost[BAR_PRIMARY] and BAR_PRIMARY or (slotsForCost[BAR_BACKUP] and BAR_BACKUP or BAR_WEREWOLF)
    local costSlotIdx = costBarIdx and slotsForCost[costBarIdx] or nil
    local sCost, sPower = GetEffectiveSkillCost(abilityId, costBarIdx, costSlotIdx)
    local wTag = IsWeaponSkill(abilityId, lName) and HelixLang.L("SKILL_INFO_WEAPON_TAG") or ""
    local costText = (sCost > 0 and sPower) and HelixLang.L("SKILL_INFO_COST", sCost, GetPowerTypeShortName(sPower)) or ""

    local profile = Rotations.GetCurrentProfile()
    local cfgForInfo = profile and profile.skills and profile.skills[abilityId] or nil
    local stackTag = Rotations.FormatSkillStackTags(abilityId, cfgForInfo, profile and profile.settings, false)

    local dbTag = ""
    if Rotations.skillDebugMode and HelixSkillDB and HelixSkillDB.ResolveGroup then
        local grp = HelixSkillDB.ResolveGroup(abilityId, lName, GetCraftedId(abilityId))
        if grp and grp.key then
            dbTag = " [DB:" .. tostring(grp.key) .. "]"
        end
    end

    local infoText = string.format("%s - %s%s%s - %s%s%s", idText, locText, wTag, dbTag, durText, costText, stackTag)
    local skillDesc = Rotations.GetAbilityDescriptionText(abilityId)
    if skillDesc ~= "" then
        return infoText .. "\n\n" .. skillDesc
    end
    return infoText
end

local function BuildStackThresholdTooltip(abilityId)
    local lName = LowerText(Rotations.GetAbilityDisplayName(abilityId))
    local profile = Rotations.GetCurrentProfile()
    local settings = profile and profile.settings
    local cfg = profile and profile.skills and profile.skills[abilityId] or nil
    local linkedRule = GetLinkedStackRule(abilityId, lName, cfg)
    if linkedRule and linkedRule.kind ~= "CRUX" then
        local src = Rotations.StackRuleSources[linkedRule.key] or "default"
        local srcText = (src == "override")
            and HelixLang.L("STACK_SRC_OVERRIDE")
            or ((src == "new") and HelixLang.L("STACK_SRC_NEW") or "StackData.lua")
        return HelixLang.L("OPT_SKILL_STACK_THR_DB_TT", srcText, linkedRule.operator, linkedRule.threshold, linkedRule.name)
    end
    if IsFocusStackSkill(abilityId, lName) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.mercilessStacks or 4)
    elseif IsMoltenWhipSkill(abilityId, lName) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.whipStacks or 3)
    elseif IsStoneGiantSkill(lName, abilityId) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.stoneGiantTargetStacks or 3)
    elseif IsBoundArmamentsSkill(lName, abilityId) then
        return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", 4)
    end
    return HelixLang.L("OPT_SKILL_STACK_THR_DEF_TT", settings and settings.mercilessStacks or 4)
end

local function BuildExecSliderTooltip(abilityId)
    local autoExecPct = Rotations.GetAutoExecuteThresholdPct(abilityId)
    if autoExecPct then
        return HelixLang.L("OPT_SKILL_EXEC_AUTO_TT", autoExecPct)
    end
    return HelixLang.L("OPT_SKILL_EXEC_DEF_TT")
end

local function SetDescriptionControlText(ctrl, txt)
    if not ctrl then
        return
    end
    if ctrl.data then
        ctrl.data.text = txt
    end
    if ctrl.desc and ctrl.desc.SetText then
        ctrl.desc:SetText(txt)
    end
    if ctrl.UpdateValue then
        ctrl:UpdateValue()
    end
end

local function GetSlotSkillConfig(slotIdx)
    local id = Rotations.skillSlotIds and Rotations.skillSlotIds[slotIdx]
    if id then
        return Rotations.EnsureSkillConfig(id), id
    end
    return nil, nil
end

UpdateSlotInfoText = function(slotIdx)
    local id = Rotations.skillSlotIds and Rotations.skillSlotIds[slotIdx]
    if not id then
        return
    end
    local infoCtrl = _G["HelixRotations_SkillInfoSlot_" .. tostring(slotIdx)]
    if infoCtrl then
        SetDescriptionControlText(infoCtrl, BuildSkillCombinedDescription(id))
    end
end

-- Menu.lua (Helix Rotations - Block 5/6)

function Rotations.RefreshSkillMenu()
    if not Rotations.menuBuilt then
        return
    end
    local sortedIds = Rotations.GetSortedSlottedAbilityIds()
    local poolSize = Rotations.skillPoolSize or 0
    local defaultExecPct = math.floor((Rotations.GetCurrentProfile().settings.execThreshold or 0.25) * 100 + 0.5)
    local defaultHealPct = math.floor((Rotations.GetCurrentProfile().settings.healThreshold or 0.50) * 100 + 0.5)

    for slotIdx = 1, poolSize do
        local id = sortedIds[slotIdx]
        Rotations.skillSlotIds[slotIdx] = id
        local submenu = _G["HelixRotations_SkillSubmenuSlot_" .. tostring(slotIdx)]
        if id then
            if submenu then
                local headerText = BuildSkillHeaderText(id)
                if submenu.data then
                    submenu.data.name = headerText
                end
                if submenu.label and submenu.label.SetText then
                    submenu.label:SetText(headerText)
                end
                if submenu.SetMouseEnabled then
                    submenu:SetMouseEnabled(true)
                end
                submenu:SetHidden(false)
            end

            local infoCtrl = _G["HelixRotations_SkillInfoSlot_" .. tostring(slotIdx)]
            if infoCtrl then
                SetDescriptionControlText(infoCtrl, BuildSkillCombinedDescription(id))
            end

            local execCtrl = _G["HelixRotations_SkillExecSlot_" .. tostring(slotIdx)]
            if execCtrl and execCtrl.data then
                execCtrl.data.tooltip = BuildExecSliderTooltip(id)
                local autoExecPct = Rotations.GetAutoExecuteThresholdPct(id)
                execCtrl.data.default = autoExecPct or defaultExecPct
            end

            local healCtrl = _G["HelixRotations_SkillHealSlot_" .. tostring(slotIdx)]
            if healCtrl and healCtrl.data then
                healCtrl.data.default = defaultHealPct
            end

            local stackThrCtrl = _G["HelixRotations_SkillStackThrSlot_" .. tostring(slotIdx)]
            if stackThrCtrl and stackThrCtrl.data then
                stackThrCtrl.data.tooltip = BuildStackThresholdTooltip(id)
                stackThrCtrl.data.default = 0
            end
        else
            if submenu then
                if submenu.animation and submenu.animation.Stop then
                    submenu.animation:Stop()
                end
                if submenu.open then
                    submenu.open = false
                    if submenu.scroll then
                        submenu.scroll:SetHidden(true)
                    end
                    if submenu.arrow and submenu.arrow.SetTextureRotation then
                        submenu.arrow:SetTextureRotation(0)
                    end
                end
                if submenu.data then
                    submenu.data.name = ""
                end
                if submenu.label and submenu.label.SetText then
                    submenu.label:SetText("")
                end
                if submenu.SetMouseEnabled then
                    submenu:SetMouseEnabled(false)
                end
                submenu:SetHidden(true)
            end
        end
    end

    if #sortedIds > poolSize then
        if Rotations._lastOverflowCount ~= #sortedIds then
            Rotations._lastOverflowCount = #sortedIds
            ChatMsg(HelixLang.L("MSG_POOL_OVERFLOW", #sortedIds, poolSize, #sortedIds))
        end
    else
        Rotations._lastOverflowCount = nil
    end
end

-- Menu.lua (Helix Rotations - Block 6/10)

function Rotations.RefreshStackExportMenu()
    if not Rotations.menuBuilt then
        return
    end
    local statusCtrl = _G["HelixRotations_StackDBStatus"]
    if statusCtrl then
        SetDescriptionControlText(statusCtrl, Rotations.BuildStackDBStatusText())
    end
    local isDe = (HelixLang and HelixLang.ActiveLanguage == "de")
    local keys = Rotations.GetStackOverrideAndNewKeys()
    local poolSize = Rotations.StackExportPoolSize or 20
    for i = 1, poolSize do
        local key = keys[i]
        Rotations.StackExportSlotKeys[i] = key
        local cb = _G["HelixRotations_StackExportSlot_" .. tostring(i)]
        if cb then
            if key then
                local rule = Rotations.EffectiveStackRules[key]
                local src = Rotations.StackRuleSources[key] or "new"
                local srcLabel = (src == "override")
                    and string.upper(HelixLang.L("STACK_SRC_OVERRIDE"))
                    or string.upper(HelixLang.L("STACK_SRC_NEW"))
                local isPend = Rotations.sv and Rotations.sv.pendingStackExport
                    and Rotations.sv.pendingStackExport.rules
                    and (Rotations.sv.pendingStackExport.rules[key] ~= nil)
                local pendLabel = isPend and (isDe and " [vorgemerkt]" or " [queued]") or ""
                local label = string.format("[%s] %s – %s (%s %d, %s)%s",
                    srcLabel, FormatStackRuleKey(key), rule and rule.name or tostring(key),
                    rule and rule.operator or ">=", rule and rule.threshold or 1,
                    rule and rule.target or "player", pendLabel)
                if cb.data then
                    cb.data.name = label
                end
                if cb.label and cb.label.SetText then
                    cb.label:SetText(label)
                end
                cb:SetHidden(false)
            else
                if cb.data then
                    cb.data.name = ""
                end
                if cb.label and cb.label.SetText then
                    cb.label:SetText("")
                end
                cb:SetHidden(true)
            end
        end
    end
end

function Rotations.RefreshMenu(updateSkillList)
    if not Rotations.menuBuilt or Rotations._refreshingMenu then
        return
    end
    Rotations._refreshingMenu = true
    local ok, err = pcall(function()
        Rotations.RefreshStackExportMenu()
        local dd = _G["HelixRotations_ProfileDropdown"]
        if dd then
            local names = Rotations.GetProfileNames()
            if dd.data then
                dd.data.choices = names
            end
            if dd.UpdateChoices then
                dd:UpdateChoices(names)
            end
            if dd.UpdateValue then
                dd:UpdateValue()
            end
        end
        if updateSkillList then
            Rotations.RefreshSkillMenu()
        end
        if Rotations.menuControlsCreated and CALLBACK_MANAGER and CALLBACK_MANAGER.FireCallbacks and Rotations.panel then
            CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", Rotations.panel)
        end
    end)
    Rotations._refreshingMenu = false
    if not ok and err then
        ChatMsg(HelixLang.L("MSG_MENU_REFRESH_ERR", tostring(err)))
    end
end

-- Menu.lua (Helix Rotations - Block 7/10)

function Rotations.BuildMenu()
    if Rotations.menuBuilt then
        return
    end
    local LAM = LibAddonMenu2
    if not LAM then
        return
    end

    Rotations.menuBuilt = true
    local charName = GetUnitName("player") or "Charakter"

    local panelData = {
        type = "panel",
        name = Rotations.displayName,
        displayName = "|cFFD700Helix Rotations|r Remaster (Multiclass)",
        author = "@magikyr Remaster Orginal:@helixanon v0.6.1 (Updated v" .. Rotations.addonVersionStr .. ")",
        version = Rotations.addonVersionStr,
        registerForRefresh = true,
    }
    Rotations.panel = LAM:RegisterAddonPanel("HelixRotationsPanel", panelData)
    Rotations.skillSubmenuRefs = {}

    if CALLBACK_MANAGER and CALLBACK_MANAGER.RegisterCallback then
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelControlsCreated", function(panel)
            if panel == Rotations.panel then
                Rotations.menuControlsCreated = true
                Rotations._justCreatedControls = true
                Rotations.AttachSkillTooltips()
                Rotations.RefreshMenu(true)
            end
        end)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelOpened", function(panel)
            if panel == Rotations.panel then
                Rotations.menuIsOpen = true
                if Rotations._justCreatedControls then
                    Rotations._justCreatedControls = false
                    return
                end
                if not next(Rotations.SlottedAbilities) then
                    Rotations.ScanHotbars(true)
                end
                if Rotations.menuControlsCreated then
                    Rotations.RefreshMenu(true)
                end
            end
        end)
        CALLBACK_MANAGER:RegisterCallback("LAM-PanelClosed", function(panel)
            if panel == Rotations.panel then
                Rotations.menuIsOpen = false
                Rotations.HideSkillTooltip()
            end
        end)
    end

    local newProfileNameInput = ""

    local options = {
        -- Addon pro Charakter aktivieren / deaktivieren
        {
            type = "checkbox",
            name = HelixLang.L("OPT_CHAR_ENABLE", charName),
            tooltip = HelixLang.L("OPT_CHAR_ENABLE_TT"),
            getFunc = function() return Rotations.IsCharacterEnabled() end,
            setFunc = function(val) Rotations.SetCharacterEnabled(val, false) end,
            default = true,
        },

        -- Sprach-Umschalter (Localization.lua)
        {
            type = "dropdown",
            name = HelixLang.L("OPT_LANG_NAME"),
            tooltip = HelixLang.L("OPT_LANG_TOOLTIP"),
            choices = {
                HelixLang.L("OPT_LANG_AUTO"),
                HelixLang.L("OPT_LANG_DE"),
                HelixLang.L("OPT_LANG_EN"),
                HelixLang.L("OPT_LANG_FR"),
                HelixLang.L("OPT_LANG_IT"),
            },
            choicesValues = { "auto", "de", "en", "fr", "it" },
            getFunc = function()
                return (Rotations.sv and Rotations.sv.ui and Rotations.sv.ui.language) or "auto"
            end,
            setFunc = function(val)
                Rotations.sv.ui.language = val or "auto"
                HelixLang.SetLanguage(Rotations.sv.ui.language)
                Rotations.RefreshMenu(true)
                Rotations.ApplyUI()
            end,
            default = "auto",
            requiresReload = true,
        },

-- Menu.lua (Helix Rotations - Block 8/10)

        -- Profile
        {
            type = "header",
            name = HelixLang.L("HDR_PROFILES", charName),
        },
        {
            type = "description",
            text = HelixLang.L("DESC_PROFILES"),
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_PROFILE_ACTIVE"),
            tooltip = HelixLang.L("OPT_PROFILE_ACTIVE_TT"),
            reference = "HelixRotations_ProfileDropdown",
            choices = Rotations.GetProfileNames(),
            getFunc = function() return Rotations.GetActiveProfileName() end,
            setFunc = function(val)
                if Rotations.SetActiveProfile(val, true) then
                    zo_callLater(function()
                        Rotations.RefreshMenu(true)
                        Rotations.ApplyUI()
                    end, 10)
                end
            end,
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_PROFILE_NAME"),
            tooltip = HelixLang.L("OPT_PROFILE_NAME_TT"),
            getFunc = function() return newProfileNameInput end,
            setFunc = function(val) newProfileNameInput = val end,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_CREATE"),
            tooltip = HelixLang.L("BTN_PROFILE_CREATE_TT"),
            func = function()
                if Rotations.CreateProfile(newProfileNameInput, nil, true) then
                    newProfileNameInput = ""
                    Rotations.RefreshMenu(true)
                    Rotations.ApplyUI()
                end
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_CLONE"),
            tooltip = HelixLang.L("BTN_PROFILE_CLONE_TT"),
            func = function()
                local current = Rotations.GetActiveProfileName()
                if Rotations.CreateProfile(newProfileNameInput, current, true) then
                    newProfileNameInput = ""
                    Rotations.RefreshMenu(true)
                    Rotations.ApplyUI()
                end
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_RENAME"),
            tooltip = HelixLang.L("BTN_PROFILE_RENAME_TT"),
            func = function()
                local current = Rotations.GetActiveProfileName()
                if Rotations.RenameProfile(current, newProfileNameInput, true) then
                    newProfileNameInput = ""
                    Rotations.RefreshMenu(false)
                end
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_PROFILE_DELETE"),
            tooltip = HelixLang.L("BTN_PROFILE_DELETE_TT"),
            warning = HelixLang.L("WARN_PROFILE_DELETE"),
            func = function()
                if Rotations.DeleteProfile(Rotations.GetActiveProfileName(), true) then
                    Rotations.RefreshMenu(true)
                    Rotations.ApplyUI()
                end
            end,
            width = "half",
        },

        -- Anzeige & Performance
        {
            type = "header",
            name = HelixLang.L("HDR_DISPLAY"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_UNLOCK_POS"),
            tooltip = HelixLang.L("OPT_UNLOCK_POS_TT"),
            getFunc = function() return Rotations.sv.ui.unlocked end,
            setFunc = function(val)
                Rotations.sv.ui.unlocked = val
                Rotations.ApplyUI()
            end,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_TEST_MODE"),
            tooltip = HelixLang.L("OPT_TEST_MODE_TT"),
            getFunc = function() return Rotations.testMode end,
            setFunc = function(val)
                Rotations.testMode = val
                Rotations.ApplyUI()
            end,
        },

-- Menu.lua (Helix Rotations - Block 9/14)

        {
            type = "slider",
            name = HelixLang.L("OPT_ICON_SIZE"),
            min = 40, max = 128, step = 1,
            getFunc = function() return Rotations.sv.ui.iconSize end,
            setFunc = function(val)
                Rotations.sv.ui.iconSize = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 75,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_UPDATE_INTERVAL"),
            tooltip = HelixLang.L("OPT_UPDATE_INTERVAL_TT"),
            min = 50, max = 300, step = 10,
            getFunc = function() return Rotations.sv.ui.updateIntervalMs or 100 end,
            setFunc = function(val)
                Rotations.sv.ui.updateIntervalMs = val
                Rotations._activeUpdateIntervalMs = nil
                Rotations.RegisterUpdateLoop()
            end,
            width = "half",
            default = 100,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_UPDATE_INTERVAL_GRP"),
            tooltip = HelixLang.L("OPT_UPDATE_INTERVAL_GRP_TT"),
            min = 50, max = 400, step = 10,
            getFunc = function() return Rotations.sv.ui.updateIntervalGroupMs or 180 end,
            setFunc = function(val)
                Rotations.sv.ui.updateIntervalGroupMs = val
                Rotations._activeUpdateIntervalMs = nil
                Rotations.RegisterUpdateLoop()
            end,
            width = "half",
            default = 180,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_UPDATE_INTERVAL_OOC"),
            tooltip = HelixLang.L("OPT_UPDATE_INTERVAL_OOC_TT"),
            min = 100, max = 1000, step = 50,
            getFunc = function() return Rotations.sv.ui.updateIntervalOocMs or 500 end,
            setFunc = function(val)
                Rotations.sv.ui.updateIntervalOocMs = val
                Rotations._activeUpdateIntervalMs = nil
                Rotations.RegisterUpdateLoop()
            end,
            width = "half",
            default = 500,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_KEYBIND"),
            getFunc = function() return Rotations.sv.ui.showKeybind end,
            setFunc = function(val)
                Rotations.sv.ui.showKeybind = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_BARSWAP"),
            getFunc = function() return Rotations.sv.ui.showBarSwap end,
            setFunc = function(val)
                Rotations.sv.ui.showBarSwap = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_PROC_GLOW"),
            getFunc = function() return Rotations.sv.ui.showProcGlow end,
            setFunc = function(val)
                Rotations.sv.ui.showProcGlow = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_SHOW_BADGE"),
            getFunc = function() return Rotations.sv.ui.showBadge end,
            setFunc = function(val)
                Rotations.sv.ui.showBadge = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_RESET_POS"),
            func = function()
                Rotations.sv.ui.point = CENTER
                Rotations.sv.ui.relPoint = CENTER
                Rotations.sv.ui.offsetX = 0
                Rotations.sv.ui.offsetY = 150
                Rotations.ApplyUI()
            end,
        },


-- Menu.lua (Helix Rotations - Block 10/14)

        -- Light-Attack-Erinnerung
        {
            type = "header",
            name = HelixLang.L("HDR_LA"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_LA_ENABLE"),
            tooltip = HelixLang.L("OPT_LA_ENABLE_TT"),
            getFunc = function() return Rotations.sv.ui.laReminderEnabled ~= false end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderEnabled = val
                Rotations.ApplyUI()
            end,
            default = true,
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_LA_SIDE"),
            tooltip = HelixLang.L("OPT_LA_SIDE_TT"),
            choices = { HelixLang.L("OPT_LA_SIDE_LEFT"), HelixLang.L("OPT_LA_SIDE_RIGHT") },
            choicesValues = { "left", "right" },
            getFunc = function() return Rotations.sv.ui.laReminderSide or "left" end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderSide = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = "left",
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_LA_OFFSET"),
            min = 0, max = 40, step = 1,
            getFunc = function() return Rotations.sv.ui.laReminderOffset or 8 end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderOffset = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = 8,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_LA_SIZE"),
            min = 28, max = 75, step = 1,
            getFunc = function() return Rotations.sv.ui.laReminderSize or 46 end,
            setFunc = function(val)
                Rotations.sv.ui.laReminderSize = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            default = 46,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_LA_HIDE_CHANNEL"),
            tooltip = HelixLang.L("OPT_LA_HIDE_CHANNEL_TT"),
            getFunc = function() return Rotations.sv.ui.laHideDuringChannel ~= false end,
            setFunc = function(val)
                Rotations.sv.ui.laHideDuringChannel = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_LA_WEAPON_ICON"),
            tooltip = HelixLang.L("OPT_LA_WEAPON_ICON_TT"),
            getFunc = function() return Rotations.sv.ui.laUseWeaponIcon == true end,
            setFunc = function(val)
                Rotations.sv.ui.laUseWeaponIcon = val
                Rotations.ApplyUI()
            end,
            disabled = function() return not Rotations.sv.ui.laReminderEnabled end,
            width = "half",
            default = false,
        },

        -- Ultimate-Anzeige
        {
            type = "header",
            name = HelixLang.L("HDR_ULTI"),
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_ULTI_MODE"),
            tooltip = HelixLang.L("OPT_ULTI_MODE_TT"),
            choices = {
                HelixLang.L("OPT_ULTI_MODE_OFF"),
                HelixLang.L("OPT_ULTI_MODE_OVERLAY"),
                HelixLang.L("OPT_ULTI_MODE_INLINE"),
                HelixLang.L("OPT_ULTI_MODE_BOTH"),
            },
            choicesValues = { "OFF", "OVERLAY", "INLINE", "BOTH" },
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiDisplayMode or "OVERLAY" end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.ultiDisplayMode = val
                Rotations.ApplyUI()
            end,
            default = "OVERLAY",
        },


-- Menu.lua (Helix Rotations - Block 11/16)

        {
            type = "dropdown",
            name = HelixLang.L("OPT_ULTI_BAR"),
            tooltip = HelixLang.L("OPT_ULTI_BAR_TT"),
            choices = {
                HelixLang.L("OPT_ULTI_BAR_BOTH"),
                HelixLang.L("OPT_ULTI_BAR_AUTO_BACK"),
                HelixLang.L("OPT_ULTI_BAR_AUTO_FRONT"),
                HelixLang.L("OPT_ULTI_BAR_FRONT"),
                HelixLang.L("OPT_ULTI_BAR_BACK"),
                HelixLang.L("OPT_ULTI_BAR_ACTIVE"),
            },
            choicesValues = { "BOTH_SIDE_BY_SIDE", "AUTO_BACK", "AUTO_FRONT", "FRONT", "BACK", "ACTIVE" },
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiBarMode or "BOTH_SIDE_BY_SIDE" end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.ultiBarMode = val
                Rotations.ApplyUI()
            end,
            default = "BOTH_SIDE_BY_SIDE",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_ULTI_VIS"),
            choices = {
                HelixLang.L("OPT_ULTI_VIS_COMBAT_TARGET"),
                HelixLang.L("OPT_ULTI_VIS_TARGET"),
                HelixLang.L("OPT_ULTI_VIS_ALWAYS"),
            },
            choicesValues = { "COMBAT_OR_TARGET", "TARGET_ONLY", "ALWAYS" },
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiVisibility or "COMBAT_OR_TARGET" end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.ultiVisibility = val end,
            default = "COMBAT_OR_TARGET",
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_MIN_OVERRIDE"),
            tooltip = HelixLang.L("OPT_ULTI_MIN_OVERRIDE_TT"),
            min = 0, max = 500, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiMinOverride or 0 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.ultiMinOverride = val end,
            default = 0,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_SIZE"),
            min = 36, max = 110, step = 1,
            getFunc = function() return Rotations.sv.ui.ultiSize or 58 end,
            setFunc = function(val)
                Rotations.sv.ui.ultiSize = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 58,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_GAP"),
            min = 2, max = 60, step = 1,
            getFunc = function() return Rotations.sv.ui.ultiGap or 10 end,
            setFunc = function(val)
                Rotations.sv.ui.ultiGap = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 10,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_GLOW"),
            getFunc = function() return Rotations.sv.ui.ultiGlow end,
            setFunc = function(val)
                Rotations.sv.ui.ultiGlow = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_SHOW_COST"),
            getFunc = function() return Rotations.sv.ui.ultiShowCost end,
            setFunc = function(val)
                Rotations.sv.ui.ultiShowCost = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_ULTI_SIDE_GAP"),
            min = 0, max = 30, step = 1,
            getFunc = function() return Rotations.sv.ui.ultiSideGap or 8 end,
            setFunc = function(val)
                Rotations.sv.ui.ultiSideGap = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = 8,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_SHOW_BARLABEL"),
            getFunc = function() return Rotations.sv.ui.ultiShowBarLabel ~= false end,
            setFunc = function(val)
                Rotations.sv.ui.ultiShowBarLabel = val
                Rotations.ApplyUI()
            end,
            width = "half",
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_ULTI_WW_REVERT"),
            tooltip = HelixLang.L("OPT_ULTI_WW_REVERT_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.ultiAllowWerewolfRevert == true end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.ultiAllowWerewolfRevert = val end,
            default = false,
        },
-- Menu.lua (Helix Rotations - Block 12/16)

        -- Rotations-Logik, Opener & Procs
        {
            type = "header",
            name = HelixLang.L("HDR_LOGIC"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_OAKENSOUL"),
            tooltip = HelixLang.L("OPT_OAKENSOUL_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.detectOakensoul ~= false end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.detectOakensoul = val
                Rotations.UpdateOakensoulState()
                Rotations.ApplyUI()
            end,
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_HA_BUILD"),
            tooltip = HelixLang.L("OPT_HA_BUILD_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.haBuildMode == true end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.haBuildMode = (val == true)
                Rotations.ApplyUI()
            end,
            default = false,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_WEAPON_FIRST"),
            tooltip = HelixLang.L("OPT_WEAPON_FIRST_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.weaponPriorityFirst ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.weaponPriorityFirst = val end,
            default = true,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_USE_OPENER"),
            tooltip = HelixLang.L("OPT_USE_OPENER_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useOpener ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useOpener = val end,
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_EXEC_THRESHOLD"),
            tooltip = HelixLang.L("OPT_EXEC_THRESHOLD_TT"),
            min = 5, max = 50, step = 1,
            getFunc = function()
                return math.floor((Rotations.GetCurrentProfile().settings.execThreshold or 0.25) * 100 + 0.5)
            end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.execThreshold = val / 100
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 25,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_HEAL_THRESHOLD"),
            tooltip = HelixLang.L("OPT_HEAL_THRESHOLD_TT"),
            min = 10, max = 95, step = 5,
            getFunc = function()
                return math.floor((Rotations.GetCurrentProfile().settings.healThreshold or 0.50) * 100 + 0.5)
            end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.healThreshold = val / 100
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 50,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_REFRESH_BUFFER"),
            tooltip = HelixLang.L("OPT_REFRESH_BUFFER_TT"),
            min = 0, max = 30, step = 1,
            getFunc = function()
                return math.floor((Rotations.GetCurrentProfile().settings.refreshBuffer or 0.0) * 10 + 0.5)
            end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.refreshBuffer = val / 10
            end,
            default = 0,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_BUILTIN_PROCS"),
            tooltip = HelixLang.L("OPT_BUILTIN_PROCS_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useBuiltinProcs ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useBuiltinProcs = val end,
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_MERCILESS_STACKS"),
            tooltip = HelixLang.L("OPT_MERCILESS_STACKS_TT"),
            min = 1, max = 10, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.mercilessStacks or 4 end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.mercilessStacks = val
                Rotations.RefreshSkillMenu()
            end,
            default = 4,
        },
-- Menu.lua (Helix Rotations - Block 13/18)

        {
            type = "checkbox",
            name = HelixLang.L("OPT_WHIP_ONLY_FULL"),
            tooltip = HelixLang.L("OPT_WHIP_ONLY_FULL_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.whipOnlyAtFullStacks ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.whipOnlyAtFullStacks = val end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_WHIP_STACKS"),
            min = 1, max = 5, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.whipStacks or 3 end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.whipStacks = val
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 3,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_STONE_HELPER"),
            tooltip = HelixLang.L("OPT_STONE_HELPER_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useStoneGiantHelper ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useStoneGiantHelper = val end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_STONE_STACKS"),
            min = 1, max = 3, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.stoneGiantTargetStacks or 3 end,
            setFunc = function(val)
                Rotations.GetCurrentProfile().settings.stoneGiantTargetStacks = val
                Rotations.RefreshSkillMenu()
            end,
            width = "half",
            default = 3,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_SUGGEST_OPENER"),
            tooltip = HelixLang.L("BTN_SUGGEST_OPENER_TT"),
            warning = HelixLang.L("WARN_SUGGEST_OPENER"),
            func = function()
                Rotations.ApplySuggestedOpener()
                Rotations.RefreshMenu(true)
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_REAPPLY_SMART"),
            tooltip = HelixLang.L("BTN_REAPPLY_SMART_TT", Rotations.addonVersionStr),
            warning = HelixLang.L("WARN_REAPPLY_SMART"),
            func = function()
                Rotations.ReapplySmartDefaultsToProfile()
                Rotations.RefreshMenu(true)
            end,
            width = "half",
        },

        -- Ressourcen- & Sustain-Schutz
        {
            type = "header",
            name = HelixLang.L("HDR_SUSTAIN"),
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_RES_CHECK"),
            tooltip = HelixLang.L("OPT_RES_CHECK_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.useResourceCheck ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.useResourceCheck = val end,
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_LOW_RES_PCT"),
            tooltip = HelixLang.L("OPT_LOW_RES_PCT_TT"),
            min = 0, max = 60, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.lowResourcePct or 20 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.lowResourcePct = val end,
            width = "half",
            default = 20,
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_HA_HINT"),
            tooltip = HelixLang.L("OPT_HA_HINT_TT"),
            getFunc = function() return Rotations.GetCurrentProfile().settings.showHeavyAttackHint ~= false end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.showHeavyAttackHint = val end,
            width = "half",
            default = true,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_HA_RES_PCT"),
            tooltip = HelixLang.L("OPT_HA_RES_PCT_TT"),
            min = 0, max = 50, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.haResourcePct or 15 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.haResourcePct = val end,
            disabled = function() return not Rotations.GetCurrentProfile().settings.showHeavyAttackHint end,
            width = "half",
            default = 15,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_TALONS_MIN_PCT"),
            tooltip = HelixLang.L("OPT_TALONS_MIN_PCT_TT"),
            min = 0, max = 90, step = 5,
            getFunc = function() return Rotations.GetCurrentProfile().settings.talonsMinResourcePct or 45 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.talonsMinResourcePct = val end,
            width = "half",
            default = 45,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_TALONS_MIN_INT"),
            tooltip = HelixLang.L("OPT_TALONS_MIN_INT_TT"),
            min = 0, max = 15, step = 1,
            getFunc = function() return Rotations.GetCurrentProfile().settings.talonsMinIntervalSec or 0 end,
            setFunc = function(val) Rotations.GetCurrentProfile().settings.talonsMinIntervalSec = val end,
            width = "half",
            default = 0,
        },
    }
-- Menu.lua (Helix Rotations - Block 14/18)

    -- StackData.lua Submenu (Overrides & Sync-Export)
    local stackControls = {
        {
            type = "description",
            reference = "HelixRotations_StackDBStatus",
            text = Rotations.BuildStackDBStatusText(),
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_QUERY"),
            tooltip = HelixLang.L("OPT_STACK_QUERY_TT"),
            getFunc = function() return Rotations.StackEditorState.query or "" end,
            setFunc = function(val) Rotations.StackEditorState.query = val or "" end,
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_LOAD"),
            tooltip = HelixLang.L("BTN_STACK_LOAD_TT"),
            func = function()
                Rotations.LoadStackRuleIntoEditor(Rotations.StackEditorState.query)
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_LIVE"),
            tooltip = HelixLang.L("BTN_STACK_LIVE_TT"),
            func = function()
                ChatMsg(Rotations.GetStackRuleLiveStatusText(Rotations.StackEditorState.query))
            end,
            width = "half",
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_NAME"),
            tooltip = HelixLang.L("OPT_STACK_NAME_TT"),
            getFunc = function() return Rotations.StackEditorState.name or "" end,
            setFunc = function(val) Rotations.StackEditorState.name = val or "" end,
        },
        {
            type = "slider",
            name = HelixLang.L("OPT_STACK_THR"),
            min = 1, max = 10, step = 1,
            getFunc = function() return Rotations.StackEditorState.threshold or 5 end,
            setFunc = function(val) Rotations.StackEditorState.threshold = val end,
            width = "half",
            default = 5,
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_STACK_OP"),
            choices = { HelixLang.L("OPT_STACK_OP_GE"), HelixLang.L("OPT_STACK_OP_LT") },
            choicesValues = { ">=", "<" },
            getFunc = function() return Rotations.StackEditorState.operator or ">=" end,
            setFunc = function(val) Rotations.StackEditorState.operator = val end,
            width = "half",
            default = ">=",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_STACK_TARGET"),
            choices = { HelixLang.L("OPT_STACK_TARGET_PLAYER"), HelixLang.L("OPT_STACK_TARGET_RETICLE") },
            choicesValues = { "player", "reticleover" },
            getFunc = function() return Rotations.StackEditorState.target or "player" end,
            setFunc = function(val) Rotations.StackEditorState.target = val end,
            width = "half",
            default = "player",
        },
        {
            type = "dropdown",
            name = HelixLang.L("OPT_STACK_KIND"),
            choices = { HelixLang.L("OPT_STACK_KIND_BUFF"), HelixLang.L("OPT_STACK_KIND_CRUX") },
            choicesValues = { "BUFF", "CRUX" },
            getFunc = function() return Rotations.StackEditorState.kind or "BUFF" end,
            setFunc = function(val) Rotations.StackEditorState.kind = val end,
            width = "half",
            default = "BUFF",
        },
        {
            type = "checkbox",
            name = HelixLang.L("OPT_STACK_ONLY"),
            tooltip = HelixLang.L("OPT_STACK_ONLY_TT"),
            getFunc = function() return Rotations.StackEditorState.only == true end,
            setFunc = function(val) Rotations.StackEditorState.only = (val == true) end,
            default = false,
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_SKILLIDS"),
            tooltip = HelixLang.L("OPT_STACK_SKILLIDS_TT"),
            getFunc = function() return Rotations.StackEditorState.skillIdStr or "" end,
            setFunc = function(val) Rotations.StackEditorState.skillIdStr = val or "" end,
        },
        {
            type = "editbox",
            name = HelixLang.L("OPT_STACK_NOTE"),
            getFunc = function() return Rotations.StackEditorState.note or "" end,
            setFunc = function(val) Rotations.StackEditorState.note = val or "" end,
        },
-- Menu.lua (Helix Rotations - Block 15/18)

        {
            type = "button",
            name = HelixLang.L("BTN_STACK_SAVE"),
            tooltip = HelixLang.L("BTN_STACK_SAVE_TT"),
            func = function()
                local st = Rotations.StackEditorState
                Rotations.SaveCustomStackRule(st.query, {
                    name = st.name,
                    threshold = st.threshold,
                    operator = st.operator,
                    target = st.target,
                    kind = st.kind,
                    only = st.only,
                    skillIds = ParseSkillIdCsv(st.skillIdStr),
                    note = st.note,
                })
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_DELETE"),
            tooltip = HelixLang.L("BTN_STACK_DELETE_TT"),
            func = function()
                Rotations.DeleteCustomStackRule(Rotations.StackEditorState.query)
            end,
            width = "half",
        },
        {
            type = "description",
            text = HelixLang.L("DESC_STACK_EXPORT"),
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_SEL_ALL"),
            func = function()
                for _, key in ipairs(Rotations.GetStackOverrideAndNewKeys()) do
                    Rotations.StackExportSelection[key] = true
                end
                Rotations.RefreshMenu(false)
            end,
            width = "half",
        },
        {
            type = "button",
            name = HelixLang.L("BTN_STACK_SEL_CLEAR"),
            func = function()
                Rotations.StackExportSelection = {}
                Rotations.RefreshMenu(false)
            end,
            width = "half",
        },
    }

    local exportPoolSize = Rotations.StackExportPoolSize or 20
    for i = 1, exportPoolSize do
        local expIdx = i
        table.insert(stackControls, {
            type = "checkbox",
            reference = "HelixRotations_StackExportSlot_" .. tostring(expIdx),
            name = "",
            getFunc = function()
                local key = Rotations.StackExportSlotKeys and Rotations.StackExportSlotKeys[expIdx]
                return key ~= nil and (Rotations.StackExportSelection[key] == true) or false
            end,
            setFunc = function(val)
                local key = Rotations.StackExportSlotKeys and Rotations.StackExportSlotKeys[expIdx]
                if key ~= nil then
                    Rotations.StackExportSelection[key] = (val == true)
                end
            end,
        })
    end

    table.insert(stackControls, {
        type = "button",
        name = HelixLang.L("BTN_STACK_EXPORT"),
        tooltip = HelixLang.L("BTN_STACK_EXPORT_TT"),
        func = function()
            Rotations.ExportSelectedStackRules()
        end,
        width = "half",
    })
    table.insert(stackControls, {
        type = "button",
        name = HelixLang.L("BTN_STACK_EXPORT_CLEAR"),
        func = function()
            Rotations.ClearPendingStackExport()
        end,
        width = "half",
    })

    table.insert(options, {
        type = "submenu",
        name = HelixLang.L("SUB_STACKDB"),
        controls = stackControls,
    })

-- Menu.lua (Helix Rotations - Block 16/18)

    -- Ausgerüstete Skills (Front-, Back- & Werwolf-Leiste)
    table.insert(options, {
        type = "header",
        name = HelixLang.L("HDR_SKILLS"),
    })
    table.insert(options, {
        type = "description",
        text = HelixLang.L("DESC_SKILLS"),
    })
    table.insert(options, {
        type = "button",
        name = HelixLang.L("BTN_REFRESH_BARS"),
        tooltip = HelixLang.L("BTN_REFRESH_BARS_TT"),
        width = "half",
        func = function()
            Rotations.RefreshHotbarsWithoutWipe()
        end,
    })
    table.insert(options, {
        type = "button",
        name = HelixLang.L("BTN_OVERWRITE_DB"),
        tooltip = HelixLang.L("BTN_OVERWRITE_DB_TT"),
        warning = HelixLang.L("WARN_OVERWRITE_DB"),
        isDangerous = true,
        width = "half",
        func = function()
            Rotations.OverwriteProfileFromDatabase()
        end,
    })

    local poolSize = MAX_MENU_SKILLS
    Rotations.skillPoolSize = poolSize
    Rotations.skillSlotIds = {}

    for slotIdx = 1, poolSize do
        local idx = slotIdx
        local refName = "HelixRotations_SkillSubmenuSlot_" .. tostring(idx)
        Rotations.skillSubmenuRefs[refName] = idx

        table.insert(options, {
            type = "submenu",
            name = "",
            reference = refName,
            controls = {
                {
                    type = "description",
                    reference = "HelixRotations_SkillInfoSlot_" .. tostring(idx),
                    text = "",
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_TYPE"),
                    tooltip = HelixLang.L("OPT_SKILL_TYPE_TT"),
                    choices = { "DOT", "SPAM", "EXEC", "HEALING", "PROC", "IGNORE" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.type) or "SPAM"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.type = val end
                    end,
                    width = "half",
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_OPENER"),
                    tooltip = HelixLang.L("OPT_SKILL_OPENER_TT"),
                    min = 0, max = 12, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.openerOrder) or 0
                    end,
                    setFunc = function(val)
                        local cfg, id = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.openerOrder = val
                            if id then Rotations.OpenerDone[id] = nil end
                        end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_PRIO"),
                    min = 1, max = 99, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.priority) or 60
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.priority = val end
                    end,
                    width = "half",
                    default = 60,
                },

-- Menu.lua (Helix Rotations - Block 17/20)

                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_DROP"),
                    tooltip = HelixLang.L("OPT_SKILL_DROP_TT"),
                    min = 0, max = 95, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return math.floor(((cfg and cfg.dropHp) or 0) * 100 + 0.5)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.dropHp = val / 100 end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    reference = "HelixRotations_SkillExecSlot_" .. tostring(idx),
                    name = HelixLang.L("OPT_SKILL_EXEC"),
                    tooltip = "",
                    min = 0, max = 95, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.execHpPct) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.execHpPct = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    reference = "HelixRotations_SkillHealSlot_" .. tostring(idx),
                    name = HelixLang.L("OPT_SKILL_HEAL"),
                    tooltip = HelixLang.L("OPT_SKILL_HEAL_TT"),
                    min = 0, max = 95, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.healHpPct) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.healHpPct = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_MIN_RES"),
                    tooltip = HelixLang.L("OPT_SKILL_MIN_RES_TT"),
                    min = 0, max = 95, step = 5,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.minResourcePct) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.minResourcePct = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_DURATION"),
                    tooltip = HelixLang.L("OPT_SKILL_DURATION_TT"),
                    min = 0, max = 60, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.customDuration) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.customDuration = val end
                    end,
                    width = "half",
                    default = 0,
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_CRUX_MODE"),
                    tooltip = HelixLang.L("OPT_SKILL_CRUX_MODE_TT"),
                    choices = {
                        HelixLang.L("OPT_SKILL_CRUX_OFF"),
                        HelixLang.L("OPT_SKILL_CRUX_GE"),
                        HelixLang.L("OPT_SKILL_CRUX_LT"),
                    },
                    choicesValues = { "OFF", "AT_LEAST", "BELOW" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.cruxMode) or "OFF"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.cruxMode = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    default = "OFF",
                },

-- Menu.lua (Helix Rotations - Block 18/20)

                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_CRUX_STACKS"),
                    tooltip = HelixLang.L("OPT_SKILL_CRUX_STACKS_TT"),
                    min = 1, max = 5, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.cruxStacks) or 3
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.cruxStacks = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.cruxMode or "OFF") == "OFF"
                    end,
                    width = "half",
                    default = 3,
                },
                {
                    type = "checkbox",
                    name = HelixLang.L("OPT_SKILL_CRUX_ONLY"),
                    tooltip = HelixLang.L("OPT_SKILL_CRUX_ONLY_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return cfg ~= nil and (cfg.cruxOnly == true)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.cruxOnly = (val == true)
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.cruxMode or "OFF") == "OFF"
                    end,
                    width = "half",
                    default = false,
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_STACK_MODE"),
                    tooltip = HelixLang.L("OPT_SKILL_STACK_MODE_TT"),
                    choices = {
                        HelixLang.L("OPT_SKILL_STACK_AUTO"),
                        HelixLang.L("OPT_SKILL_STACK_DIS"),
                        HelixLang.L("OPT_SKILL_STACK_P_GE"),
                        HelixLang.L("OPT_SKILL_STACK_P_LT"),
                        HelixLang.L("OPT_SKILL_STACK_T_GE"),
                        HelixLang.L("OPT_SKILL_STACK_T_LT"),
                    },
                    choicesValues = { "AUTO", "DISABLED", "AT_LEAST", "BELOW", "TARGET_AT_LEAST", "TARGET_BELOW" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.stackMode) or "AUTO"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackMode = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    default = "AUTO",
                },
                {
                    type = "slider",
                    reference = "HelixRotations_SkillStackThrSlot_" .. tostring(idx),
                    name = HelixLang.L("OPT_SKILL_STACK_THR"),
                    tooltip = "",
                    min = 0, max = 10, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.stackThreshold) or 0
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackThreshold = val
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.stackMode or "AUTO") == "DISABLED"
                    end,
                    width = "half",
                    default = 0,
                },

-- Menu.lua (Helix Rotations - Block 19/20)

                {
                    type = "checkbox",
                    name = HelixLang.L("OPT_SKILL_STACK_ONLY"),
                    tooltip = HelixLang.L("OPT_SKILL_STACK_ONLY_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return cfg ~= nil and (cfg.stackOnly == true)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackOnly = (val == true)
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.stackMode or "AUTO") == "DISABLED"
                    end,
                    width = "half",
                    default = false,
                },
                {
                    type = "editbox",
                    name = HelixLang.L("OPT_SKILL_STACK_BUFF"),
                    tooltip = HelixLang.L("OPT_SKILL_STACK_BUFF_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.stackBuffName) or ""
                    end,
                    setFunc = function(val)
                        local cfg, id = GetSlotSkillConfig(idx)
                        if cfg then
                            cfg.stackBuffName = val or ""
                            Rotations.UpdateLinkedStackRule(id, cfg)
                            UpdateSlotInfoText(idx)
                        end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.stackMode or "AUTO") == "DISABLED"
                    end,
                },
                {
                    type = "dropdown",
                    name = HelixLang.L("OPT_SKILL_PROC_MODE"),
                    tooltip = HelixLang.L("OPT_SKILL_PROC_MODE_TT"),
                    choices = {
                        HelixLang.L("OPT_SKILL_PROC_OFF"),
                        HelixLang.L("OPT_SKILL_PROC_P_GE"),
                        HelixLang.L("OPT_SKILL_PROC_P_MISS"),
                        HelixLang.L("OPT_SKILL_PROC_T_MISS"),
                    },
                    choicesValues = { "NONE", "PLAYER_BUFF_AT_LEAST", "PLAYER_BUFF_MISSING", "TARGET_DEBUFF_MISSING" },
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.procMode) or "NONE"
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procMode = val end
                    end,
                    default = "NONE",
                },

-- Menu.lua (Helix Rotations - Block 20/20 - ENDE)

                {
                    type = "editbox",
                    name = HelixLang.L("OPT_SKILL_PROC_NAME"),
                    tooltip = HelixLang.L("OPT_SKILL_PROC_NAME_TT"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.procBuffName) or ""
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procBuffName = val or "" end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.procMode or "NONE") == "NONE"
                    end,
                },
                {
                    type = "slider",
                    name = HelixLang.L("OPT_SKILL_PROC_STACKS"),
                    min = 1, max = 10, step = 1,
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return (cfg and cfg.procStacks) or 1
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procStacks = val end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.procMode or "NONE") == "NONE"
                    end,
                    width = "half",
                    default = 1,
                },
                {
                    type = "checkbox",
                    name = HelixLang.L("OPT_SKILL_PROC_ONLY"),
                    getFunc = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return cfg ~= nil and (cfg.procOnly == true)
                    end,
                    setFunc = function(val)
                        local cfg = GetSlotSkillConfig(idx)
                        if cfg then cfg.procOnly = (val == true) end
                    end,
                    disabled = function()
                        local cfg = GetSlotSkillConfig(idx)
                        return not cfg or (cfg.procMode or "NONE") == "NONE"
                    end,
                    width = "half",
                    default = false,
                },
            },
        })
    end

    LAM:RegisterOptionControls("HelixRotationsPanel", options)
end
