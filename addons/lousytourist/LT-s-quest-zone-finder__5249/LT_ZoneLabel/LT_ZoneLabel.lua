--[[
    LT_ZoneLabel — Parent Zone Reference

    Supported Parent Zones:
      - Alik'r Desert
      - Apocrypha
      - Auridon
      - Bal Foyen
      - Bangkorai
      - Betnikh
      - Blackwood
      - Bleakrock Isle
      - Clockwork City
      - Craglorn
      - Cyrodiil
      - Deshaan
      - Eastmarch
      - Glenumbra
      - Gold Coast
      - Grahtwood
      - Greenshade
      - Hew's Bane
      - High Isle
      - Khenarthi's Roost
      - Malabal Tor
      - Murkmire
      - Northern Elsweyr
      - Reaper's March
      - Rivenspire
      - Shadowfen
      - Southern Elsweyr
      - Stonefalls
      - Stormhaven
      - Stros M'kai
      - Summerset
      - Telvanni Peninsula
      - The Reach
      - The Rift
      - Vvardenfell
      - West Weald
      - Western Skyrim
      - Wrothgar
]]

LT_ZoneLabel = LT_ZoneLabel or { name = "LT_ZoneLabel" }
local LT_ZoneLabel = LT_ZoneLabel

local EVENT_MANAGER = EVENT_MANAGER
local WINDOW_MANAGER = WINDOW_MANAGER
local ZO_PreHook = ZO_PreHook
local ZO_PostHook = ZO_PostHook
local GetNumJournalQuests = GetNumJournalQuests
local GetJournalQuestInfo = GetJournalQuestInfo
local GetJournalQuestNumSteps = GetJournalQuestNumSteps
local GetJournalQuestStepInfo = GetJournalQuestStepInfo
local GetJournalQuestNumConditions = GetJournalQuestNumConditions
local GetJournalQuestConditionInfo = GetJournalQuestConditionInfo
local zo_strformat = zo_strformat
local string_lower = string.lower
local string_upper = string.upper
local string_find = string.find
local string_gsub = string.gsub
local table_concat = table.concat
local table_sort = table.sort
local pairs = pairs


local PLACE_TO_PARENT_ZONE = {
    ["sentinel"] = "Alik'r Desert",
    ["alik'r desert"] = "Alik'r Desert",
    ["bergama"] = "Alik'r Desert",
    ["kozanset"] = "Alik'r Desert",

    ["skywatch"] = "Auridon",
    ["auridon"] = "Auridon",
    ["vulkhel guard"] = "Auridon",

    ["riverhold"] = "Northern Elsweyr",
    ["rimmen"] = "Northern Elsweyr",
    ["northern elsweyr"] = "Northern Elsweyr",

    ["senchal"] = "Southern Elsweyr",
    ["southern elsweyr"] = "Southern Elsweyr",

    ["betnikh"] = "Betnikh",
    ["stros m'kai"] = "Stros M'kai",
    ["glenumbra"] = "Glenumbra",
    ["daggerfall"] = "Glenumbra",
    ["stormhaven"] = "Stormhaven",
    ["wayrest"] = "Stormhaven",
    ["rivenspire"] = "Rivenspire",
    ["shornhelm"] = "Rivenspire",
    ["bangkorai"] = "Bangkorai",
    ["evermore"] = "Bangkorai",

    ["bleakrock"] = "Bleakrock Isle",
    ["bleakrock village"] = "Bleakrock Isle",
    ["bal foyen"] = "Bal Foyen",
    ["stonefalls"] = "Stonefalls",
    ["davon's watch"] = "Stonefalls",
    ["deshaan"] = "Deshaan",
    ["mournhold"] = "Deshaan",
    ["shadowfen"] = "Shadowfen",
    ["stormhold"] = "Shadowfen",
    ["eastmarch"] = "Eastmarch",
    ["windhelm"] = "Eastmarch",
    ["the rift"] = "The Rift",
    ["riften"] = "The Rift",

    ["khenarthi's roost"] = "Khenarthi's Roost",
    ["grahtwood"] = "Grahtwood",
    ["elden root"] = "Grahtwood",
    ["greenshade"] = "Greenshade",
    ["marbruk"] = "Greenshade",
    ["malabal tor"] = "Malabal Tor",
    ["velyn harbor"] = "Malabal Tor",
    ["reaper's march"] = "Reaper's March",
    ["raw'kha"] = "Reaper's March",
    ["rawl'kha"] = "Reaper's March",

    ["cyrodiil"] = "Cyrodiil",
    ["craglorn"] = "Craglorn",
    ["belkarth"] = "Craglorn",
    ["wrothgar"] = "Wrothgar",
    ["orsinium"] = "Wrothgar",
    ["hew's bane"] = "Hew's Bane",
    ["abahs landing"] = "Hew's Bane",
    ["gold coast"] = "Gold Coast",
    ["anvil"] = "Gold Coast",
    ["kvatch"] = "Gold Coast",
    ["vvardenfell"] = "Vvardenfell",
    ["vivec city"] = "Vvardenfell",
    ["clockwork city"] = "Clockwork City",
    ["summerset"] = "Summerset",
    ["alinor"] = "Summerset",
    ["murkmire"] = "Murkmire",
    ["lilmot"] = "Murkmire",
    ["western skyrim"] = "Western Skyrim",
    ["solitude"] = "Western Skyrim",
    ["the reach"] = "The Reach",
    ["markarth"] = "The Reach",
    ["blackwood"] = "Blackwood",
    ["leyawiin"] = "Blackwood",
    ["high isle"] = "High Isle",
    ["gonfalon bay"] = "High Isle",
    ["telvanni peninsula"] = "Telvanni Peninsula",
    ["necrom"] = "Telvanni Peninsula",
    ["apocrypha"] = "Apocrypha",
    ["west weald"] = "West Weald",
    ["skingrad"] = "West Weald",
}

local sortedKeys
local labelControl

local function GetSortedKeys()
    if sortedKeys then return sortedKeys end
    sortedKeys = {}
    for key in pairs(PLACE_TO_PARENT_ZONE) do
        sortedKeys[#sortedKeys + 1] = key
    end
    table_sort(sortedKeys, function(a, b) return #a > #b end)
    return sortedKeys
end

local function CleanText(raw)
    if not raw or raw == "" then return "" end
    local text = zo_strformat("<<1>>", raw)
    text = string_gsub(text, "|c%x%x%x%x%x%x", "")
    text = string_gsub(text, "|r", "")
    return text
end

local function MatchPlace(lowerText)
    if lowerText == "" then return nil end
    local keys = GetSortedKeys()
    for i = 1, #keys do
        local key = keys[i]
        if string_find(lowerText, key, 1, true) then
            return PLACE_TO_PARENT_ZONE[key]
        end
    end
    return nil
end

local function FindQuestIndexByTitle(rawTitle)
    local target = string_lower(CleanText(rawTitle))
    if target == "" then return nil end

    for i = 1, GetNumJournalQuests() do
        local qName = GetJournalQuestInfo(i)
        if qName and qName ~= "" then
            if string_lower(CleanText(qName)) == target
                or string_lower(CleanText(zo_strformat("<<C:1>>", qName))) == target then
                return i
            end
        end
    end
    return nil
end

local function CollectQuestLowerText(questIndex)
    local parts = {}
    local questName, bgText = GetJournalQuestInfo(questIndex)
    if questName and questName ~= "" then parts[#parts + 1] = CleanText(questName) end
    if bgText and bgText ~= "" then parts[#parts + 1] = CleanText(bgText) end

    for step = 1, GetJournalQuestNumSteps(questIndex) do
        local stepText = GetJournalQuestStepInfo(questIndex, step)
        if stepText and stepText ~= "" then parts[#parts + 1] = CleanText(stepText) end

        for cond = 1, GetJournalQuestNumConditions(questIndex, step) do
            local condText, _, _, _, isComplete = GetJournalQuestConditionInfo(questIndex, step, cond)
            if not isComplete and condText and condText ~= "" then
                parts[#parts + 1] = CleanText(condText)
            end
        end
    end

    return string_lower(table_concat(parts, " "))
end

local function CollectVisibleLabelsWithTop(parent, out)
    if not parent or not parent.GetNumChildren or not parent.GetChild then return end
    for i = 1, parent:GetNumChildren() do
        local child = parent:GetChild(i)
        if child then
            if not (child.IsHidden and child:IsHidden())
                and child.GetType and child:GetType() == CT_LABEL and child.GetText then
                local raw = child:GetText()
                local txt = string_lower(CleanText(raw))
                if txt ~= "" then
                    out[#out + 1] = {
                        raw = raw,
                        text = txt,
                        top = child:GetTop() or 0,
                    }
                end
            end
            CollectVisibleLabelsWithTop(child, out)
        end
    end
end

local function HasZoneCategoryInJournal(zoneName)
    if not zoneName or zoneName == "" then return false end
    local titleCtrl = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChildTitleText
    local navScroll = ZO_QuestJournalQuestsPanelNavigationContainerScrollChild
    if not titleCtrl or not navScroll then return false end

    local questTitleLower = string_lower(CleanText(titleCtrl:GetText()))
    local zoneLower = string_lower(zoneName)
    if questTitleLower == "" then return false end

    local rows = {}
    CollectVisibleLabelsWithTop(navScroll, rows)
    table_sort(rows, function(a, b) return a.top < b.top end)

    local questIdx
    for i = 1, #rows do
        if rows[i].text == questTitleLower then
            questIdx = i
            break
        end
    end
    if not questIdx then return false end

    for i = questIdx - 1, 1, -1 do
        local r = rows[i]
        if r.raw == string_upper(r.raw) and #r.text > 2 then
            return r.text == zoneLower or string_find(r.text, zoneLower, 1, true) ~= nil
        end
    end

    return false
end

local function EnsureLabel()
    local scrollChild = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChild
    local titleCtrl = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChildTitleText
    if not scrollChild or not titleCtrl then return nil end

    if not labelControl then
        labelControl = WINDOW_MANAGER:CreateControl("LT_ZoneLabelEmbeddedText", scrollChild, CT_LABEL)
        labelControl:SetFont("ZoFontWinH4")
        labelControl:SetDimensions(560, 22)
    end

    local repCtrl = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChildRepeatableText
    local lvlCtrl = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChildLevelText
    local hasMeta = (repCtrl and not repCtrl:IsHidden()) or (lvlCtrl and not lvlCtrl:IsHidden())

    labelControl:ClearAnchors()
    labelControl:SetAnchor(TOPLEFT, titleCtrl, TOPLEFT, 0, hasMeta and 56 or 32)
    return labelControl
end

local function SetLabelState(lbl, zoneText)
    if zoneText and zoneText ~= "" then
        lbl:SetText("|cFFD700" .. string_upper(zoneText) .. "|r")
        lbl:SetHidden(false)
    else
        lbl:SetText("")
        lbl:SetHidden(true)
    end
end

local function RefreshLabel()
    local titleCtrl = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChildTitleText
    local lbl = EnsureLabel()
    if not titleCtrl or not lbl then return end

    local questIndex = FindQuestIndexByTitle(titleCtrl:GetText())
    if not questIndex then
        SetLabelState(lbl, nil)
        return
    end

    local questLower = CollectQuestLowerText(questIndex)
    local resolvedZone = MatchPlace(questLower)

    if resolvedZone
        and not string_find(questLower, string_lower(resolvedZone), 1, true)
        and not HasZoneCategoryInJournal(resolvedZone) then
        SetLabelState(lbl, resolvedZone)
    else
        SetLabelState(lbl, nil)
    end
end

local function Initialize()
    EnsureLabel()

    local titleCtrl = ZO_QuestJournalQuestsPanelQuestInfoContainerScrollChildTitleText
    if titleCtrl and titleCtrl.SetText then
        ZO_PostHook(titleCtrl, "SetText", RefreshLabel)
    end

    if ZO_QuestJournal and ZO_QuestJournal.SetHidden then
    ZO_PreHook(ZO_QuestJournal, "SetHidden", function(_, hidden)
        if hidden and labelControl then
            labelControl:SetHidden(true)
        elseif not hidden then
            RefreshLabel()
        end
    end)
    end

    RefreshLabel()
end

EVENT_MANAGER:RegisterForEvent(LT_ZoneLabel.name, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= LT_ZoneLabel.name then return end
    EVENT_MANAGER:UnregisterForEvent(LT_ZoneLabel.name, EVENT_ADD_ON_LOADED)
    Initialize()
end)