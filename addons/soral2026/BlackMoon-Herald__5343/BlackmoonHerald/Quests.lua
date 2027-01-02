-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- Quest list as a page of a journal: the quest you follow with its tasks, and under it the
-- next ones, which a click follows. The game's own list is hidden, but keeps working: it still
-- decides which quest is followed. The zone guide is a section of the page. Golden pursuits, tomes,
-- a tracked achievement and event quests stand apart at its end, under "Extras".
-- The game's other small lists (activity finder...) hang under it.
local HUD = BlackmoonHerald
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local MEDIA = "BlackmoonHerald/media/"
local NAME = "BlackmoonHeraldQuestList"
local TITLE, BOLD, NARROW = "$(ANTIQUE_FONT)|%d|soft-shadow-thick", "$(BOLD_FONT)|%d|soft-shadow-thick", "$(MEDIUM_FONT)|%d|soft-shadow-thick"
local GOLD, CREAM, DONE, OTHER = { 0.93, 0.74, 0.36 }, { 0.93, 0.9, 0.83 }, { 0.55, 0.52, 0.46 }, { 0.68, 0.58, 0.41 }
local TITLE_COLOUR = { 0.93, 0.79, 0.5 }
local SIDE, HEADER, CAP = 24, 60, 40 -- text margin, height of the title, unstretched ends of the page
local Events -- defined below
local MOST_OTHERS, MOST_EXTRAS = 5, 3
local TALL = 700 -- a list this long shows no further quests

local panel, page, title, quill, key, note, under
local lines, count = {}, 0
local width, dirty = 390, true

local function Paint(name, file, parent, level)
    local t = WM:CreateControl(NAME .. name, parent, CT_TEXTURE)
    t:SetTexture(MEDIA .. file .. ".dds")
    HUD.Tone(t, file)
    t:SetMouseEnabled(false)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level)
    return t
end

-- HDR whitens text as it does pictures.
local function Colour(label, colour, alpha)
    local tone = zo_min(HUD.sv.tone * 1.15, 1)
    label:SetColor(colour[1] * tone, colour[2] * tone, colour[3] * tone, alpha or 1)
end

local function Text(name, parent, font, size, colour)
    local l = WM:CreateControl(NAME .. name, parent, CT_LABEL)
    l:SetFont(string.format(font, size))
    Colour(l, colour)
    l:SetMouseEnabled(false)
    l:SetDrawLayer(DL_TEXT)
    return l
end

-- A page: its ends keep their shape, the middle stretches. Drawn twice it hides bright ground.
local function PageArt(name, page)
    local part = CAP / 512
    local top, middle, low = Paint(name .. "Top", "quest_page", page, 1), Paint(name .. "Middle", "quest_page", page, 1), Paint(name .. "Low", "quest_page", page, 1)
    top:SetTextureCoords(0, 1, 0, part)
    top:SetHeight(CAP)
    top:SetAnchor(TOPLEFT, page, TOPLEFT, 0, 0)
    top:SetAnchor(TOPRIGHT, page, TOPRIGHT, 0, 0)
    low:SetTextureCoords(0, 1, 1 - part, 1)
    low:SetHeight(CAP)
    low:SetAnchor(BOTTOMLEFT, page, BOTTOMLEFT, 0, 0)
    low:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, 0, 0)
    middle:SetTextureCoords(0, 1, part, 1 - part)
    middle:SetAnchor(TOPLEFT, page, TOPLEFT, 0, CAP)
    middle:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, 0, -CAP)
end

-- Bright sky comes through anything that is not nearly solid.
local function Shade(name, page)
    local shade = Paint(name, "fr_flat", page, 0)
    shade:SetColor(0.03, 0.025, 0.019, 0.95)
    shade:SetAnchor(TOPLEFT, page, TOPLEFT, 11, 11)
    shade:SetAnchor(BOTTOMRIGHT, page, BOTTOMRIGHT, -11, -11)
end

local function Follow(index)
    if IsZoneStoryAssisted() then ZO_ZoneStories_Manager.SetTrackedZoneStoryAssisted(false) end
    FOCUSED_QUEST_TRACKER:ForceAssist(index)
    PlaySound(SOUNDS.QUEST_FOCUSED)
    dirty = true
end

local function OpenMenu(owner, index)
    ClearMenu()
    AddMenuItem(GetString(SI_QUEST_TRACKER_MENU_SHOW_IN_JOURNAL), function() SYSTEMS:GetObject("questJournal"):OpenQuestJournalToQuest(index) end)
    AddMenuItem(GetString(SI_QUEST_TRACKER_MENU_SHOW_ON_MAP), function() ZO_WorldMap_ShowQuestOnMap(index) end)
    if GetIsQuestSharable(index) and IsUnitGrouped("player") then
        AddMenuItem(GetString(SI_QUEST_TRACKER_MENU_SHARE), function() QUEST_JOURNAL_MANAGER:ShareQuest(index) end)
    end
    if CanAbandonJournalQuest(index) then
        AddMenuItem(GetString(SI_QUEST_TRACKER_MENU_ABANDON), function() QUEST_JOURNAL_MANAGER:ConfirmAbandonQuest(index) end)
    end
    ShowMenu(owner)
end

-- One line of text with its bullet. Long texts continue on more lines.
local function AddLine(y, text, font, size, colour, indent, bullet, quest)
    count = count + 1
    local line = lines[count]
    if not line then
        line = { label = Text("Line" .. count, page, font, size, colour), bullet = Text("Bullet" .. count, page, BOLD, 16, colour) }
        lines[count] = line
        line.bullet:SetText("•")
        line.label:SetHandler("OnMouseEnter", function(l) if line.quest then l:SetColor(1, 1, 1, 1) end end)
        line.label:SetHandler("OnMouseExit", function(l) Colour(l, line.colour) end)
        line.label:SetHandler("OnMouseUp", function(l, button, inside)
            if not inside or not line.quest then return end
            if button == MOUSE_BUTTON_INDEX_LEFT then Follow(line.quest) elseif button == MOUSE_BUTTON_INDEX_RIGHT then OpenMenu(l, line.quest) end
        end)
    end
    local label, room = line.label, width - SIDE * 2 - indent
    line.quest, line.colour = quest, colour
    label:SetFont(string.format(font, size))
    Colour(label, colour)
    label:SetMouseEnabled(quest ~= nil)
    label:ClearAnchors()
    label:SetAnchor(TOPLEFT, page, TOPLEFT, SIDE + indent, y)
    label:SetWidth(room) -- no height: as many lines as it takes
    label:SetText(text)
    label:SetHidden(false)
    local height = zo_max(label:GetTextHeight() or 0, size + 3)
    line.bullet:SetFont(string.format(BOLD, bullet and size or 16))
    Colour(line.bullet, colour, 0.8)
    line.bullet:ClearAnchors()
    line.bullet:SetAnchor(TOPLEFT, page, TOPLEFT, SIDE + indent - 14, y)
    line.bullet:SetHidden(not bullet)
    return y + height
end

local function AddStep(y, quest, step, wanted, onlyOpen)
    local _, visibility, kind, override, conditions = GetJournalQuestStepInfo(quest, step)
    if wanted and visibility ~= wanted then return y end
    local optional = step > QUEST_MAIN_STEP_INDEX
    if optional and kind == QUEST_STEP_TYPE_END then return y end
    local hint = visibility == QUEST_STEP_VISIBILITY_HINT
    local found = {}
    if override and override ~= "" then
        found[1] = { override }
    else
        local open = 0
        for i = 1, conditions or 0 do
            local text, _, _, fail, complete, _, visible = GetJournalQuestConditionInfo(quest, step, i)
            if text and text ~= "" and visible and not fail and not (onlyOpen and complete) then
                found[#found + 1] = { text, complete }
                if not complete then open = open + 1 end
            end
        end
        if kind == QUEST_STEP_TYPE_OR and open > 1 then
            y = AddLine(y + 3, GetString(SI_QUEST_OR_DESCRIPTION), NARROW, 15, OTHER, 16)
        end
    end
    if #found > 0 and optional and not panel.section then
        panel.section = true
        y = AddLine(y + 6, GetString(hint and SI_QUEST_HINT_STEP_HEADER or SI_QUEST_OPTIONAL_STEPS_DESCRIPTION), NARROW, 15, OTHER, 16)
    end
    for _, item in ipairs(found) do
        y = AddLine(y + 3, item[1], NARROW, 17, item[2] and DONE or CREAM, 30, true)
    end
    return y
end

local function FollowedQuest()
    local data = FOCUSED_QUEST_TRACKER.assistedData
    local index = data and data.GetJournalIndex and data:GetJournalIndex()
    if index and IsValidQuestIndex(index) then return index end
    for i = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(i) and GetTrackedIsAssisted(TRACK_TYPE_QUEST, i) then return i end
    end
end

-- What kind of extra a quest is, or nothing for a quest of the story, a zone, a guild and so on.
-- These are the kinds that the game's journal keeps out of its zones and that come with events and
-- seasons. The quests of an event zone are ordinary ones while you are in that zone.
local APART = { [QUEST_TYPE_HOLIDAY_EVENT or -1] = true, [QUEST_TYPE_FAVOR or -1] = true, [QUEST_TYPE_TAMRIEL_TALE or -1] = true }
local function ExtraKind(index)
    local kind = GetJournalQuestType(index)
    if APART[kind] then return GetString("SI_QUESTTYPE", kind) end
    if GetJournalQuestZoneDisplayType(index) == ZONE_DISPLAY_TYPE_ADVENTURE_ZONE then
        return GetJournalQuestStartingZone(index) ~= GetUnitZoneIndex("player") and "Event zone" or nil
    end
    return GetJournalQuestRepeatType(index) == QUEST_REPEAT_EVENT_RESET and "Event" or nil
end

-- The quests that the game's "next quest" key would go to, and apart from them the extras.
local function NextQuests(followed)
    local list, extras, seen, index = {}, {}, { [followed or 0] = true }, followed
    local function Add(i)
        seen[i] = true
        if ExtraKind(i) then
            if #extras < MOST_EXTRAS then extras[#extras + 1] = i end
        elseif #list < MOST_OTHERS then
            list[#list + 1] = i
        end
    end
    for _ = 1, MAX_JOURNAL_QUESTS do
        if not index then break end
        index = QUEST_JOURNAL_MANAGER:GetNextSortedQuestForQuestIndex(index)
        if not index or seen[index] then break end
        Add(index)
    end
    for i = 1, MAX_JOURNAL_QUESTS do
        if not seen[i] and IsValidQuestIndex(i) then Add(i) end
    end
    return list, extras
end

local function QuestName(index)
    return zo_strformat("<<1>>", (GetJournalQuestInfo(index)))
end

-- The thin line between two sections.
local rules, icons, usedRules, usedIcons = {}, {}, 0, 0
local function Divider(y)
    usedRules = usedRules + 1
    local rule = rules[usedRules]
    if not rule then
        rule = Paint("Divider" .. usedRules, "chat_rule", page, 3)
        rule:SetTextureCoords(0, 1, 0, 9 / 16)
        rule:SetHeight(3)
        rule:SetAlpha(0.6)
        rules[usedRules] = rule
    end
    rule:ClearAnchors()
    rule:SetAnchor(TOPLEFT, page, TOPLEFT, SIDE, y + 13)
    rule:SetAnchor(TOPRIGHT, page, TOPRIGHT, -SIDE, y + 13)
    rule:SetHidden(false)
    return y + 20
end

-- What the game's other small lists would show: zone guide, golden pursuits or endeavours, and
-- a tracked achievement. They still work out themselves what that is; only our page shows it.
local BULLET, HIDDEN_BY_US = "EsoUI/Art/Achievements/achievements_icon_64.dds", "BlackmoonHeraldPage"
local SECTIONS = {
    { tracker = "ZONE_STORY_TRACKER", reasons = { "NoTrackedZoneStory" }, first = true },
    { tracker = "TIMED_ACTIVITY_TRACKER", reasons = { "NotAssisted", "NoTrackedTimedActivity" } },
    { tracker = "ACHIEVEMENT_TRACKER", reasons = { "NotAssisted", "NoTrackedAchievement" }, icon = BULLET, achievement = true },
}
local function Wanted(section)
    local tracker = _G[section.tracker]
    local fragment = tracker and tracker:GetFragment()
    if not fragment or not tracker.headerText or tracker.headerText == "" then return end
    for _, reason in ipairs(section.reasons) do
        if fragment:IsHiddenForReason(reason) then return end
    end
    return tracker
end

local function AddSection(y, section, tracker)
    local size, side = section.first and 20 or 17, section.first and 28 or 24
    local texture = section.icon or tracker.headerIcon and tracker.headerIcon:GetTextureFileName()
    if texture and texture ~= "" then
        usedIcons = usedIcons + 1
        local icon = icons[usedIcons]
        if not icon then
            icon = WM:CreateControl(NAME .. "Icon" .. usedIcons, page, CT_TEXTURE)
            icon:SetMouseEnabled(false)
            icon:SetDrawLayer(DL_BACKGROUND)
            icon:SetDrawLevel(4)
            icons[usedIcons] = icon
        end
        local tone = HUD.sv.tone
        icon:SetDimensions(side, side)
        icon:SetTexture(texture)
        icon:SetColor(GOLD[1] * tone * 1.15, GOLD[2] * tone * 1.15, GOLD[3] * tone * 1.15, 1)
        icon:ClearAnchors()
        icon:SetAnchor(TOPLEFT, page, TOPLEFT, SIDE - 4, y - 2)
        icon:SetHidden(false)
        y = AddLine(y, tracker.headerText, BOLD, size, GOLD, 30) + 2
    else
        y = AddLine(y, tracker.headerText, BOLD, size, GOLD, 14, true) + 2
    end
    local text, bar = tracker.subLabel:GetText(), tracker.progressBar
    if bar and not bar:IsControlHidden() and bar.progressBarLabel then text = string.format("%s: %s", text, bar.progressBarLabel:GetText()) end
    if text and text ~= "" then y = AddLine(y + 3, text, NARROW, 17, CREAM, 30, true) end
    if section.achievement and tracker.achievementId then
        local left = 0
        for i = 1, GetAchievementNumCriteria(tracker.achievementId) do
            local description, done, needed = GetAchievementCriterion(tracker.achievementId, i)
            if done < needed and left < 3 then
                left = left + 1
                description = zo_strformat("<<1>>", description or "")
                if needed > 1 then description = string.format("%s: %d / %d", description, done, needed) end
                y = AddLine(y + 3, description, NARROW, 16, OTHER, 30, true)
            end
        end
    end
    return y
end

-- World bosses and dolmens of this zone --------------------------------------------------
-- The game tells addons which events are running, but never when a boss comes back. So a boss
-- you saw fall is counted from there: about five minutes, as players have measured, until you
-- stayed and saw it return, which is then the time used for that boss.
local BOSS_BACK, KEEP_BOSS, KEEP_EVENT = 306, 900, 1200
local running = {}

local function Here()
    local zone, poi = GetCurrentSubZonePOIIndices()
    if not zone or not poi then return end
    local kind = GetPOIZoneCompletionType(zone, poi)
    kind = kind == ZONE_COMPLETION_TYPE_GROUP_BOSSES and "boss" or kind == ZONE_COMPLETION_TYPE_WORLD_EVENTS and "event" or nil
    if not kind then return end
    return string.format("%d:%d", GetZoneId(zone), poi), kind, zo_strformat("<<C:1>>", (GetPOIInfo(zone, poi))), zone
end

local function Alive()
    local any, alive = false, false
    for i = 1, 6 do
        local unit = "boss" .. i
        if DoesUnitExist(unit) then
            any = true
            if not IsUnitDead(unit) then alive = true end
        end
    end
    return any, alive
end

local function Fallen(key, kind, name, zone)
    HUD.sv.fallen = HUD.sv.fallen or {}
    HUD.sv.fallen[key] = { name = name, kind = kind, zone = GetZoneId(zone), at = GetTimeStamp(), stayed = kind == "boss" or nil }
    dirty = true
end

local function OnDeath(_, unit, dead)
    if not dead or not HUD.sv.events then return end
    local any, alive = Alive()
    if not any or alive then return end
    local key, kind, name, zone = Here()
    if key then Fallen(key, kind, name, zone) end
end

-- Did you wait at the place, and is the boss there again?
local function WatchReturn()
    local now, here = GetTimeStamp(), Here()
    for key, item in pairs(HUD.sv.fallen or {}) do
        local age = now - item.at
        if age < 0 or age > (item.kind == "boss" and KEEP_BOSS or KEEP_EVENT) then
            HUD.sv.fallen[key] = nil
        elseif item.kind == "boss" then
            if key ~= here then
                item.stayed = nil
            elseif age > 60 and select(2, Alive()) then
                if item.stayed then
                    HUD.sv.bossBack = HUD.sv.bossBack or {}
                    HUD.sv.bossBack[key] = age
                end
                HUD.sv.fallen[key] = nil
            end
        end
    end
end

function Events()
    local list, now, zone = {}, GetTimeStamp(), GetUnitZoneIndex("player")
    local before = running
    running = {}
    local instance = GetNextWorldEventInstanceId(nil)
    for _ = 1, 40 do
        if not instance then break end
        local key, name, index
        if GetWorldEventLocationContext(instance) == WORLD_EVENT_LOCATION_CONTEXT_POINT_OF_INTEREST then
            local poi
            index, poi = GetWorldEventPOIInfo(instance)
            if index and poi and index > 0 and poi > 0 then key, name = string.format("%d:%d", GetZoneId(index), poi), zo_strformat("<<C:1>>", (GetPOIInfo(index, poi))) end
        elseif GetNumWorldEventInstanceUnits(instance) > 0 then
            key, name, index = "unit" .. instance, zo_strformat("<<C:1>>", GetUnitName(GetWorldEventInstanceUnitTag(instance, 1))), zone
        end
        if key and name ~= "" and index == zone then
            running[key] = { name = name, zone = index }
            local ends = GetWorldEventCurrentStepExpireTimeS(instance) or 0
            local left = ends - now
            list[#list + 1] = { left > 0 and left < 7200 and string.format("%s: active, %d min left", name, zo_max(zo_ceil(left / 60), 1)) or name .. ": active now", true }
            if HUD.sv.fallen then HUD.sv.fallen[key] = nil end
        end
        instance = GetNextWorldEventInstanceId(instance)
    end
    for key, item in pairs(before) do -- over since the last look, and you are still in the zone
        if not running[key] and item.zone == zone and not key:find("^unit") then Fallen(key, "event", item.name, item.zone) end
    end
    WatchReturn()
    local past = {}
    for key, item in pairs(HUD.sv.fallen or {}) do
        if zone and item.zone == GetZoneId(zone) then past[#past + 1] = { key = key, item = item } end
    end
    table.sort(past, function(a, b) return a.item.at > b.item.at end)
    for i = 1, zo_min(#past, 4) do
        local item = past[i].item
        local age = now - item.at
        local minutes = zo_floor(age / 60)
        local ago = minutes < 1 and "just now" or minutes .. " min ago"
        if item.kind == "boss" then
            local known = HUD.sv.bossBack and HUD.sv.bossBack[past[i].key]
            local left = (known or BOSS_BACK) - age
            list[#list + 1] = { left > 0 and string.format("%s: defeated %s, back in about %d min", item.name, ago, zo_max(zo_round(left / 60), 1)) or item.name .. ": should be back by now", left <= 0 }
        else
            list[#list + 1] = { string.format("%s: ended %s", item.name, ago), false }
        end
    end
    return list
end

-- Which key goes to the next quest, at the right end of a line.
local function ShowKey(y)
    local ok, binding = pcall(ZO_Keybindings_GetHighestPriorityBindingStringFromAction, "ASSIST_NEXT_TRACKED_QUEST")
    key:SetText(ok and binding and binding ~= "" and string.format("%s: next", binding) or "")
    key:ClearAnchors()
    key:SetAnchor(TOPRIGHT, page, TOPRIGHT, -SIDE, y)
    key:SetHidden(false)
end

local function Fill()
    count, usedRules, usedIcons = 0, 0, 0
    local first, later = nil, {}
    for _, section in ipairs(SECTIONS) do
        local tracker = Wanted(section)
        if tracker and section.first then first = { section, tracker } elseif tracker then later[#later + 1] = { section, tracker } end
    end
    local quests = GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_SHOW_QUEST_TRACKER) and GetNumJournalQuests() > 0
    local events = HUD.sv.events and Events() or {}
    local shown = quests or first or #later > 0 or #events > 0
    page:SetHidden(not shown)
    if not shown then
        panel.root:SetHeight(1)
        return
    end
    local y = HEADER + 6
    local filled = false
    Colour(title, TITLE_COLOUR)
    Colour(key, DONE)
    Colour(note, DONE)
    key:SetHidden(true)
    note:SetHidden(true)
    local followed
    if first then
        y, filled = AddSection(y, first[1], first[2]), true
    elseif quests then
        followed = FollowedQuest()
        if followed then
            filled = true
            y = AddLine(y, QuestName(followed), BOLD, 20, GOLD, 14, true, followed) + 2
            local kind = ExtraKind(followed)
            if kind then y = AddLine(y, kind, NARROW, 15, DONE, 14) end
            panel.section = false
            y = AddStep(y, followed, QUEST_MAIN_STEP_INDEX)
            for _, visibility in ipairs({ QUEST_STEP_VISIBILITY_OPTIONAL, QUEST_STEP_VISIBILITY_HINT }) do
                panel.section = false
                for step = QUEST_MAIN_STEP_INDEX + 1, GetJournalQuestNumSteps(followed) do y = AddStep(y, followed, step, visibility) end
            end
        end
    end
    local others, extras = {}, {}
    if quests then others, extras = NextQuests(followed) end
    local objectives = HUD.sv.questObjectives - (followed and 1 or 0)
    local named = 0
    if #others > 0 then
        if filled then
            y = Divider(y)
            ShowKey(y + 2)
        end
        for i, index in ipairs(others) do
            if y > TALL and i > 1 then break end
            local before, open = width, i <= objectives
            if i > zo_max(objectives, 3) then break end
            named = i
            if i == 1 and filled then width = width - 70 end -- room for the key
            y = AddLine(y + (open and i > 1 and 9 or 3), QuestName(index), open and BOLD or NARROW, 17, open and GOLD or OTHER, 14, true, index)
            width = before
            if open then y = AddStep(y, index, QUEST_MAIN_STEP_INDEX, nil, true) end
        end
    end
    if #events > 0 then
        if filled or #others > 0 then y = Divider(y) end
        y = AddLine(y + 2, "In this zone", BOLD, 20, GOLD, 14, true) + 2
        for _, event in ipairs(events) do y = AddLine(y + 3, event[1], NARROW, 17, event[2] and CREAM or OTHER, 30, true) end
        filled = true
    end
    -- What belongs to no story and no zone: more room, a heading of its own and smaller names.
    if #later > 0 or #extras > 0 then
        if filled or #others > 0 then y = Divider(y + 8) + 4 end
        note:ClearAnchors()
        note:SetAnchor(TOPRIGHT, page, TOPRIGHT, -SIDE, y + 6)
        note:SetHidden(false)
        y = AddLine(y, "Extras", TITLE, 21, TITLE_COLOUR, 0) + 3
        for i, item in ipairs(later) do y = AddSection(y + (i > 1 and 9 or 3), item[1], item[2]) end
        if #later > 0 and #extras > 0 then y = y + 6 end
        for i, index in ipairs(extras) do
            if i > 1 and named + i > zo_max(objectives, 3) then break end -- the page stays short
            local before, first = width, i == 1 and followed and #others == 0
            if first then
                ShowKey(y + 3)
                width = width - 70
            end
            y = AddLine(y + 3, QuestName(index), NARROW, 17, OTHER, 14, true, index)
            width = before
        end
    end
    for i = count + 1, #lines do
        lines[i].label:SetHidden(true)
        lines[i].bullet:SetHidden(true)
        lines[i].quest = nil
    end
    for i = usedRules + 1, #rules do rules[i]:SetHidden(true) end
    for i = usedIcons + 1, #icons do icons[i]:SetHidden(true) end
    panel.root:SetHeight(y + 22)
end

local TRACKERS = { "ZO_EndDunHUDTrackerContainer", "ZO_AdvZoneHUDTrackerContainer", "ZO_DynamicEventsTracker_TLContainer",
    "ZO_HouseInformationTrackerTopLevelContainer", "ZO_ActivityTrackerContainer",
    "ZO_ReadyCheckTrackerTopLevelContainer" }

-- The game's other lists follow the page. The game sometimes puts them back.
local function HangTrackers()
    local trackers = ZO_HUDTrackers
    if not trackers then return end
    local _, _, target = trackers:GetAnchor(0)
    if target ~= panel.root then
        trackers:ClearAnchors()
        trackers:SetAnchor(TOPRIGHT, panel.root, BOTTOMRIGHT, -20, 14)
    end
    -- A page as high as what they show right now.
    local base, bottom = panel.root:GetBottom(), 0
    for _, name in ipairs(TRACKERS) do
        local list = _G[name]
        if list and not list:IsHidden() and list:GetHeight() > 20 then
            local right, low = list:GetRight(), list:GetBottom()
            if low > bottom and low > base and zo_abs(right - panel.root:GetRight()) < 60 then bottom = low end
        end
    end
    under:SetHidden(bottom == 0)
    if bottom > 0 then
        under:ClearAnchors()
        under:SetAnchor(TOPLEFT, panel.root, BOTTOMLEFT, 0, 4)
        under:SetAnchor(BOTTOMRIGHT, panel.root, BOTTOMRIGHT, 0, zo_max(bottom - base + 10, CAP * 2 + 6))
    end
end

local function HideGameList()
    FOCUSED_QUEST_TRACKER_FRAGMENT:SetHiddenForReason("BlackmoonHerald", true, 0, 0)
    for _, section in ipairs(SECTIONS) do
        local tracker = _G[section.tracker]
        if tracker then tracker:GetFragment():SetHiddenForReason(HIDDEN_BY_US, true, 0, 0) end
    end
end

local slow = 0
local function Update()
    slow = slow + 1
    if slow >= 10 then
        slow = 0
        dirty = true -- a safety net: the events below cover almost everything
    end
    if dirty and not panel.root:IsHidden() then
        dirty = false
        Fill()
        HangTrackers()
    end
end

function HUD.RefreshQuests() dirty = true end

function HUD.OnQuestsCommand(value)
    if value then
        HUD.sv.questWidth = zo_round(zo_clamp(tonumber(value), 280, 600))
        if panel then
            width, dirty = HUD.sv.questWidth, true
            panel.root:SetWidth(width)
            return
        end
        HUD.sv.quests = true
    else
        HUD.sv.quests = not HUD.sv.quests
    end
    BlackmoonHerald.Reload()
end

function HUD.InitQuests()
    HUD.sv.questError = nil
    if not HUD.sv.quests or not FOCUSED_QUEST_TRACKER then return end
    width = zo_clamp(HUD.sv.questWidth, 280, 600)
    panel = HUD.NewPanel("Quests", width, 1, function(root)
        if HUD.mapPanel then
            root:SetAnchor(TOPRIGHT, HUD.mapPanel.root, BOTTOMRIGHT, 0, 8 + (HUD.mapPanel.below or 0)) -- below: the name of the place
        else
            root:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -10 - (HUD.layout and HUD.layout.inset or 0), 24)
        end
    end)
    HUD.questPanel = panel
    page = WM:CreateControl(NAME .. "Page", panel.root, CT_CONTROL)
    page:SetAnchor(TOPLEFT, panel.root, TOPLEFT, 0, 0)
    page:SetAnchor(BOTTOMRIGHT, panel.root, BOTTOMRIGHT, 0, 0)
    page:SetMouseEnabled(false)
    Shade("Shade", page)
    PageArt("Page", page)
    PageArt("Second", page)
    -- Behind the game's other lists, which hang under the page.
    under = WM:CreateControl(NAME .. "Under", panel.root, CT_CONTROL)
    under:SetMouseEnabled(false)
    under:SetHidden(true)
    Shade("Under1Shade", under)
    PageArt("Under1", under)
    PageArt("Under2", under)
    for i, c in ipairs({ { TOPLEFT, 1, 1 }, { TOPRIGHT, -1, 1 }, { BOTTOMLEFT, 1, -1 }, { BOTTOMRIGHT, -1, -1 } }) do
        local corner = Paint("Corner" .. i, "quest_corner", page, 3)
        corner:SetDimensions(44, 44)
        corner:SetAnchor(c[1], page, c[1], 0, 0)
        corner:SetTextureCoords(c[2] < 0 and 1 or 0, c[2] < 0 and 0 or 1, c[3] < 0 and 1 or 0, c[3] < 0 and 0 or 1)
    end
    title = Text("Title", page, TITLE, 27, TITLE_COLOUR)
    title:SetText("Quests")
    title:SetAnchor(TOPLEFT, page, TOPLEFT, SIDE, 16)
    local rule = Paint("Rule", "chat_rule", page, 3)
    rule:SetTextureCoords(0, 1, 0, 9 / 16)
    rule:SetHeight(4)
    rule:SetAnchor(TOPLEFT, page, TOPLEFT, SIDE - 6, HEADER - 9)
    rule:SetAnchor(TOPRIGHT, page, TOPRIGHT, -SIDE + 6, HEADER - 9)
    quill = Paint("Quill", "quest_quill", page, 4)
    quill:SetDimensions(74, 74)
    quill:SetAnchor(TOPRIGHT, page, TOPRIGHT, -26, -15)
    key = Text("Key", page, NARROW, 14, DONE)
    note = Text("Note", page, NARROW, 14, DONE)
    note:SetText("events, seasons, goals")
    panel.grip:SetAnchor(TOP, panel.root, TOP, 0, -4)
    HUD.PlacePanel(panel)
    HUD.StartGrips()
    HUD.trackersUnderQuests = true

    HideGameList()
    local function Changed() dirty = true end
    for _, event in ipairs({ EVENT_QUEST_CONDITION_COUNTER_CHANGED, EVENT_QUEST_CONDITION_OVERRIDE_TEXT_CHANGED, EVENT_QUEST_ADDED, EVENT_QUEST_REMOVED, EVENT_QUEST_ADVANCED,
        EVENT_QUEST_OPTIONAL_STEP_ADVANCED, EVENT_QUEST_LIST_UPDATED, EVENT_TRACKING_UPDATE, EVENT_ZONE_STORY_ACTIVITY_TRACKED, EVENT_ZONE_STORY_ACTIVITY_UNTRACKED,
        EVENT_ZONE_STORY_ACTIVITY_TRACKING_INIT, EVENT_INTERFACE_SETTING_CHANGED, EVENT_KEYBINDING_SET }) do
        EM:RegisterForEvent(NAME, event, Changed)
    end
    for _, event in ipairs({ EVENT_WORLD_EVENT_ACTIVATED, EVENT_WORLD_EVENT_DEACTIVATED }) do EM:RegisterForEvent(NAME, event, Changed) end
    EM:RegisterForEvent(NAME .. "Boss", EVENT_UNIT_DEATH_STATE_CHANGED, HUD.Guarded("questError", nil, OnDeath))
    EM:AddFilterForEvent(NAME .. "Boss", EVENT_UNIT_DEATH_STATE_CHANGED, REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
    HUD_TRACKER_MANAGER:RegisterCallback("AssistedAspirationChanged", Changed)
    FOCUSED_QUEST_TRACKER:RegisterCallback("QuestTrackerAssistStateChanged", Changed)
    for _, event in ipairs({ EVENT_PLAYER_ACTIVATED, EVENT_SCREEN_RESIZED }) do
        EM:RegisterForEvent(NAME .. "Place", event, HUD.Guarded("questError", nil, function()
            HUD.PlacePanel(panel)
            HideGameList()
            HangTrackers()
            dirty = true
        end))
    end
    HUD.OnSwitch("quests", function()
        HUD.PlacePanel(panel)
        HideGameList()
        HangTrackers()
        dirty = true
    end)
    EM:RegisterForUpdate(NAME, 100, HUD.Guarded("questError", NAME, Update))
end
