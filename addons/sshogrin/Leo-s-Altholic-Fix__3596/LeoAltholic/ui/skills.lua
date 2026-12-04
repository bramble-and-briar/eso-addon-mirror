local LeoAltholic = LeoAltholic
local CLASS_LINE_INFO = {
    -- Dragonknight (classId = 1)
    ["ardent flame"]         = { classId = 1, slot = 1 },
    ["draconic power"]       = { classId = 1, slot = 2 },
    ["earthen heart"]        = { classId = 1, slot = 3 },
    -- Sorcerer (classId = 2)
    ["dark magic"]           = { classId = 2, slot = 1 },
    ["daedric summoning"]    = { classId = 2, slot = 2 },
    ["storm calling"]        = { classId = 2, slot = 3 },
    -- Nightblade (classId = 3)
    ["assassination"]        = { classId = 3, slot = 1 },
    ["shadow"]               = { classId = 3, slot = 2 },
    ["siphoning"]            = { classId = 3, slot = 3 },
    -- Templar (classId = 4)
    ["aedric spear"]         = { classId = 4, slot = 1 },
    ["dawn's wrath"]         = { classId = 4, slot = 2 },
    ["restoring light"]      = { classId = 4, slot = 3 },
    -- Warden (classId = 5)
    ["animal companions"]    = { classId = 5, slot = 1 },
    ["green balance"]        = { classId = 5, slot = 2 },
    ["winter's embrace"]     = { classId = 5, slot = 3 },
    -- Necromancer (classId = 6)
    ["grave lord"]           = { classId = 6, slot = 1 },
    ["bone tyrant"]          = { classId = 6, slot = 2 },
    ["living death"]         = { classId = 6, slot = 3 },
    -- Arcanist (classId = 117)
    ["herald of the tome"]   = { classId = 117, slot = 1 },
    ["soldier of apocrypha"] = { classId = 117, slot = 2 },
    ["curative runeforms"]   = { classId = 117, slot = 3 },
}

local function BuildOrderedClassSlots(classSkills, nativeClassId)
    local slots = { [1] = nil, [2] = nil, [3] = nil }
    local overflow = {}

    if not classSkills then return slots end

    -- Collect all non-Mastery class lines sorted by table index
    local entries = {}
    for k, skillLine in pairs(classSkills) do
        if type(skillLine) == "table" and skillLine.name then
            local low = string.lower(skillLine.name)
            if not string.find(low, "mastery") then
                local info = CLASS_LINE_INFO[low]
                local isSub = false
                if info and nativeClassId and info.classId ~= nativeClassId then
                    isSub = true
                elseif type(k) == "number" and k > 3 then
                    isSub = true
                end
                table.insert(entries, {
                    key = tonumber(k) or 999,
                    data = skillLine,
                    slot = info and info.slot or nil,
                    isSubclassed = isSub,
                })
            end
        end
    end

    table.sort(entries, function(a, b)
        -- Place native class lines into their preferred slots first
        if a.isSubclassed ~= b.isSubclassed then
            return not a.isSubclassed
        end
        return a.key < b.key
    end)

    -- 1. Place each line into its preferred column (1, 2, or 3) if available
    for _, entry in ipairs(entries) do
        if entry.slot and not slots[entry.slot] then
            slots[entry.slot] = entry
        else
            table.insert(overflow, entry)
        end
    end

    -- 2. Fill any remaining open columns (1..3) with overflow/subclassed lines
    for _, entry in ipairs(overflow) do
        for s = 1, 3 do
            if not slots[s] then
                slots[s] = entry
                break
            end
        end
    end

    return slots
end

LeoAltholic.SkillsList = ZO_SortFilterList:Subclass()
function LeoAltholic.SkillsList:New(control)

    ZO_SortFilterList.InitializeSortFilterList(self, control)

    local sorterKeys =
    {
        ["queueIndex"] = { tiebreaker = "name" },
        ["name"] = {},
    }

    self.masterList = {}
    self.currentSortKey = "queueIndex"
    self.currentSortOrder = ZO_SORT_ORDER_UP
    ZO_ScrollList_AddDataType(self.list, 1, "LeoAltholicSkillsListTemplate", 32, function(control, data) self:SetupEntry(control, data) end)

    self.sortFunction = function(listEntry1, listEntry2)
        return ZO_TableOrderingFunction(listEntry1.data, listEntry2.data, self.currentSortKey, sorterKeys, self.currentSortOrder)
    end

    return self
end

function LeoAltholic.SkillsList:SetupEntry(control, data)

    control.data = data

    control.name = GetControl(control, "Name")
    control.name:SetText(data.name)

    control.craft = {}
    for i = 1, 7 do
        control.craft[i] = GetControl(control, "Craft"..i)
        control.craft[i].max = tonumber(50)
        if data.skills.craft[i] then
            control.craft[i]:SetText(data.skills.craft[i].rank)
            control.craft[i].number = tonumber(data.skills.craft[i].rank)
            control.craft[i].tooltip = {
                name = data.skills.craft[i].name,
                rank = data.skills.craft[i].rank,
                max = control.craft[i].max,
                id = data.skills.craft[i].id,
                list = {}
            }
            for k, skill in ipairs(data.skills.craft[i].list) do
                if data.skills.craft[i].list[k].level == nil or data.skills.craft[i].list[k].level > 0 then
                    table.insert(control.craft[i].tooltip.list, data.skills.craft[i].list[k].name)
                end
            end
        else
            control.craft[i]:SetText("-")
            control.craft[i].number = tonumber(0)
        end
    end

    control.armor = {}
    for i = 1, 3 do
        control.armor[i] = GetControl(control, "Armor"..i)
        control.armor[i].max = tonumber(50)
        if data.skills.armor[i] then
            control.armor[i]:SetText(data.skills.armor[i].rank)
            control.armor[i].number = tonumber(data.skills.armor[i].rank)
            control.armor[i].tooltip = {
                name = data.skills.armor[i].name,
                rank = data.skills.armor[i].rank,
                max = control.armor[i].max,
                id = data.skills.armor[i].id,
                list = {}
            }
            for k, skill in ipairs(data.skills.armor[i].list) do
                if data.skills.armor[i].list[k].level == nil or data.skills.armor[i].list[k].level > 0 then
                    table.insert(control.armor[i].tooltip.list, data.skills.armor[i].list[k].name)
                end
            end
        else
            control.armor[i]:SetText("-")
            control.armor[i].number = tonumber(0)
        end
    end

    control.weapon = {}
    for i = 1, 6 do
        control.weapon[i] = GetControl(control, "Weapon"..i)
        control.weapon[i].max = tonumber(50)
        if data.skills.weapon[i] then
            control.weapon[i]:SetText(data.skills.weapon[i].rank)
            control.weapon[i].number = tonumber(data.skills.weapon[i].rank)
            control.weapon[i].tooltip = {
                name = data.skills.weapon[i].name,
                rank = data.skills.weapon[i].rank,
                max = control.weapon[i].max,
                id = data.skills.weapon[i].id,
                list = {}
            }
            for k, skill in ipairs(data.skills.weapon[i].list) do
                if data.skills.weapon[i].list[k].level == nil or data.skills.weapon[i].list[k].level > 0 then
                    table.insert(control.weapon[i].tooltip.list, data.skills.weapon[i].list[k].name)
                end
            end
        else
            control.weapon[i]:SetText("-")
            control.weapon[i].number = tonumber(0)
        end
    end

    control.class = {}
    local orderedClassSlots = BuildOrderedClassSlots(data.skills.class, data.classId)
    for i = 1, 3 do
        control.class[i] = GetControl(control, "Class"..i)
        control.class[i].max = tonumber(50)
        local slotEntry = orderedClassSlots[i]
        if slotEntry and slotEntry.data then
            local lineData = slotEntry.data
            control.class[i]:SetText(lineData.rank)
            control.class[i].number = tonumber(lineData.rank)
            control.class[i].isSubclassed = slotEntry.isSubclassed

            if slotEntry.isSubclassed then
                control.class[i].nonRecolorable = true
                control.class[i]:SetColor(1, 1, 1, 1) -- Pure White for subclassed skill lines
            else
                control.class[i].nonRecolorable = false
            end

            local displayName = slotEntry.isSubclassed and (lineData.name .. " (Subclassed)") or lineData.name
            control.class[i].tooltip = {
                name = displayName,
                rank = lineData.rank,
                max = control.class[i].max,
                id = lineData.id,
                list = {}
            }
            if lineData.list then
                for k, skill in ipairs(lineData.list) do
                    if lineData.list[k].level == nil or lineData.list[k].level > 0 then
                        table.insert(control.class[i].tooltip.list, lineData.list[k].name)
                    end
                end
            end
        else
            control.class[i]:SetText("-")
            control.class[i].number = tonumber(0)
            control.class[i].isSubclassed = false
            control.class[i].nonRecolorable = false
        end
    end

    control.classMastery = GetControl(control, "ClassMastery")
    if control.classMastery then
        control.classMastery.max = tonumber(1)
        control.classMastery.nonRecolorable = true

        local masteryLine = nil
        local hasSubclassed = false
        if data.skills.class then
            for k, skillLine in pairs(data.skills.class) do
                if type(skillLine) == "table" and skillLine.name then
                    local low = string.lower(skillLine.name)
                    if string.find(low, "mastery") then
                        masteryLine = skillLine
                    else
                        local info = CLASS_LINE_INFO[low]
                        if (info and data.classId and info.classId ~= data.classId) or (type(k) == "number" and k > 3) then
                            hasSubclassed = true
                        end
                    end
                end
            end
        end

        local nativeCount = 0
        local native50Count = 0
        if data.skills.class then
            for _, skillLine in pairs(data.skills.class) do
                if type(skillLine) == "table" and skillLine.name and not string.find(string.lower(skillLine.name), "mastery") then
                    nativeCount = nativeCount + 1
                    if tonumber(skillLine.rank or 0) >= 50 then
                        native50Count = native50Count + 1
                    end
                end
            end
        end

        local isMasteryUnlocked = false
        if masteryLine then
            if hasSubclassed then
                -- Subclassed characters already proved eligibility (or use saved flag)
                isMasteryUnlocked = (masteryLine.unlocked == true)
            else
                -- Pure-class characters must have all 3 native class lines at Rank 50
                isMasteryUnlocked = (nativeCount >= 3 and native50Count >= 3)
            end
        end

        local statusText = "Locked"
        if isMasteryUnlocked then
            control.classMastery:SetText("1")
            control.classMastery.number = 1
            if hasSubclassed then
                control.classMastery:SetColor(1, 1, 1, 1) -- White: Unlocked, Subclassed
                statusText = "Unlocked (Subclassed)"
            else
                control.classMastery:SetColor(0, 1, 0, 1) -- Green: Unlocked & Active
                statusText = "Active"
            end
        else
            control.classMastery:SetText("-")
            control.classMastery.number = 0
            control.classMastery:SetColor(1, 0, 0, 1) -- Red: Not Unlocked
        end

        control.classMastery.tooltip = {
            name = "Class Mastery (" .. statusText .. ")",
            rank = isMasteryUnlocked and 1 or 0,
            max = 1,
            list = {}
        }
        if masteryLine and masteryLine.list then
            for _, skill in ipairs(masteryLine.list) do
                local isPurchased = (skill.purchased == true) or (skill.level ~= nil and skill.level > 0)
                if isPurchased then
                    local cleanSkillName = ZO_CachedStrFormat(SI_ABILITY_NAME, skill.plainName or skill.name)
                    if not string.find(cleanSkillName, "%(%d+%s*/%s*%d+%)") then
                        local lvl = tonumber(skill.level) or 1
                        local maxLvl = tonumber(skill.maxLevel) or 1
                        if maxLvl < 1 then maxLvl = 1 end
                        if lvl < 1 then lvl = 1 end
                        cleanSkillName = string.format("%s (%d / %d)", cleanSkillName, lvl, maxLvl)
                    end
                    table.insert(control.classMastery.tooltip.list, cleanSkillName)
                end
            end
        end
    end

    control.racial = GetControl(control, "Racial")
    control.racial.max = tonumber(50)
    if data.skills.racial[1] then
        control.racial:SetText(data.skills.racial[1].rank)
        control.racial.number = tonumber(data.skills.racial[1].rank)
        control.racial.tooltip = {
            name = data.skills.racial[1].name,
            rank = data.skills.racial[1].rank,
            max = control.racial.max,
            list = {}
        }
        if data.skills.racial[1].list then
            for k, skill in ipairs(data.skills.racial[1].list) do
                if data.skills.racial[1].list[k].level == nil or data.skills.racial[1].list[k].level > 0 then
                    table.insert(control.racial.tooltip.list, data.skills.racial[1].list[k].name)
                end
            end
        end
    else
        control.racial:SetText("-")
        control.racial.number = tonumber(0)
    end


    ZO_SortFilterList.SetupRow(self, control, data)
end

function LeoAltholic.SkillsList:ColorRow(control, data, mouseIsOver)

    local color = ZO_SECOND_CONTRAST_TEXT
    local r, g, b = GetInterfaceColor(INTERFACE_COLOR_TYPE_ITEM_QUALITY_COLORS, ITEM_QUALITY_MAGIC)

    for i = 1, control:GetNumChildren() do
        local child = control:GetChild(i)
        if child then
            if child:GetType() == CT_LABEL and child:GetName() and string.find(child:GetName(), 'Name$') then
                if data.name == LeoAltholic.CharName then
                    child:SetColor(r, g, b)
                else
                    child:SetColor(color:UnpackRGBA())
                end
            end
            if not child.nonRecolorable and child.number ~= nil then
                if child.number == child.max then
                    child:SetColor(0, 1, 0, 1)
                elseif child.number > child.max * 0.8 then
                    child:SetColor(1, 1, 0, 1)
                elseif child.number > child.max * 0.1 then
                    child:SetColor(color:UnpackRGBA())
                else
                    child:SetColor(1, 0, 0, 1)
                end
            elseif child.isSubclassed then
                child:SetColor(1, 1, 1, 1)
            end
        end
    end
end

function LeoAltholic.SkillsList:BuildMasterList()
    self.masterList = {}
    local list = LeoAltholic.ExportCharacters(true)
    for k, v in ipairs(list) do
        local data = {
            name = v.bio.name,
            classId = v.bio.class and v.bio.class.id or nil,
            skills = v.skills
        }
        data.queueIndex = k
        table.insert(self.masterList, data)
    end
end

function LeoAltholic.SkillsList:SortScrollList()
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    if self.currentSortKey == "queueIndex" then
        table.sort(scrollData, function(listEntry1, listEntry2)
            return (listEntry1.data.queueIndex or 999) < (listEntry2.data.queueIndex or 999)
        end)
    else
        table.sort(scrollData, self.sortFunction)
    end
end

function LeoAltholic.SkillsList:FilterScrollList()
    local scrollData = ZO_ScrollList_GetDataList(self.list)
    ZO_ClearNumericallyIndexedTable(scrollData)
    for i = 1, #self.masterList do
        local data = self.masterList[i]
        table.insert(scrollData, ZO_ScrollList_CreateDataEntry(1, data))
    end
end

local function addLine(tooltip, text, color)
    if not color then color = ZO_SELECTED_TEXT end
    local r, g, b = color:UnpackRGB()
    tooltip:AddLine(text, "", r, g, b, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_LEFT, true)
end

local function addLineTitle(tooltip, text, color)
    if not color then color = ZO_TOOLTIP_DEFAULT_COLOR end
    local r, g, b = color:UnpackRGB()
    tooltip:AddLine(text, "ZoFontHeader3", r, g, b, CENTER, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
end

function LeoAltholic.UI.TooltipSkill(control, visible)

    if visible and control.tooltip and control.tooltip.name then
        if not parent then parent = control end

        InitializeTooltip(InformationTooltip, control, LEFT, 5, 0)

        local title = ZO_CachedStrFormat(SI_ABILITY_NAME, control.tooltip.name)
        if control.tooltip.rank then
            title = title  .." - ".. control.tooltip.rank
        end
        if control.tooltip.max then
            title = title  .." / ".. control.tooltip.max
        end
        addLineTitle(InformationTooltip, title)

        for _, skill in pairs(control.tooltip.list) do
            addLine(InformationTooltip, ZO_CachedStrFormat(SI_ABILITY_NAME, skill))
        end
        InformationTooltip:SetHidden(false)
        InformationTooltipTopLevel:BringWindowToTop()
    else
        ClearTooltip(InformationTooltip)
        InformationTooltip:SetHidden(true)
    end
end
