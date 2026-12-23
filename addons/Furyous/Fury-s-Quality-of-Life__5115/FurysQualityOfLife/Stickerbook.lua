-- Fury's Quality of Life - Stickerbook queue (2026.12.08.18)
-- Idea from Dungeon Queue 4 Stickerbook by tim99, votan and Antisenil (credited in the
-- README and ESOUI page). Our own code.
--
-- A drop-down next to the filter of the Dungeon Finder's dungeon list. Tick one or more lists
-- (the game's own multi-pick drop-down) and the dungeons they cover get ticked; you press Join
-- yourself (Albert: "make the user press join").
-- Everything comes from the game itself, so new dungeons need no update:
--   sets      the Set Collection: each dungeon has its own category, named like the dungeon
--   quests    completed quests of the dungeon type, by the zone they were done in
--   pledges   today's Undaunted pledges, from the pledge calendar in Pledges.lua
-- Off means off: nothing is made or hooked until the switch is first turned on.

local QOL = FurysQualityOfLife

local NORMAL = LFG_ACTIVITY_DUNGEON
local VETERAN = LFG_ACTIVITY_MASTER_DUNGEON
local LABEL = GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE)

local box             -- the drop-down control, made the first time it is needed
local hooked = false  -- the Dungeon Finder's filter hook is in place

-- Names to compare: lower case, without a "Dungeon: " style label (finished quests name their
-- place "Dungeon: Fungal Grotto I") and without a leading "the" ("The Banished Cells I" and
-- "Banished Cells I" are the same dungeon). 2026.12.08.16, from Albert's stickerdebug output.
local function Key(text)
    local key = zo_strlower(zo_strformat("<<1>>", text or ""))
    key = string.gsub(key, "^[^:]+: ", "")
    key = string.gsub(key, "^the ", "")
    return key
end

local function DungeonName(location)
    return Key(GetZoneNameById(location:GetZoneId()))
end

-- The Set Collection files both halves of a two-part dungeon under one name: "Fungal Grotto",
-- not "Fungal Grotto I" / "Fungal Grotto II".
local function SetsFor(location, data)
    local name = DungeonName(location)
    return data.sets[name] or data.sets[(string.gsub(name, " i+$", ""))]
end

------------------------------------------------------------------------------
-- What each dungeon still has to give
------------------------------------------------------------------------------

-- Set Collection category name -> { normal = missing pieces of the dungeon's sets,
-- helms = missing monster helms }. Read fresh each time a list is picked, so newly
-- collected pieces count at once.
local function SetsByCategory()
    local byName = {}
    local setId = GetNextItemSetCollectionId()
    while setId do
        local categoryId = GetItemSetCollectionCategoryId(setId)
        if categoryId and categoryId ~= 0 then
            local name = Key(GetItemSetCollectionCategoryName(categoryId))
            local entry = byName[name]
            if not entry then
                entry = { sets = 0, normal = 0, helms = 0 }
                byName[name] = entry
            end
            entry.sets = entry.sets + 1
            local monster = GetItemSetType(setId) == ITEM_SET_TYPE_MONSTER
            for index = 1, GetNumItemSetCollectionPieces(setId) do
                local pieceId = GetItemSetCollectionPieceInfo(setId, index)
                if not IsItemSetCollectionPieceUnlocked(pieceId) then
                    if monster then
                        local link = GetItemSetCollectionPieceItemLink(pieceId, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE)
                        if GetItemLinkEquipType(link) == EQUIP_TYPE_HEAD then
                            entry.helms = entry.helms + 1
                        end
                    else
                        entry.normal = entry.normal + 1
                    end
                end
            end
        end
        setId = GetNextItemSetCollectionId(setId)
    end
    return byName
end

-- Dungeons with a completed dungeon quest (the quest that gives the skill point). A finished
-- quest reports the zone it was given in, which for most dungeons is the outside zone, plus a
-- point of interest: the dungeon itself. So a dungeon counts as done when its own zone id, or
-- its name, matches either one. 2026.12.08.13: 2026.12.08.11 matched by zone only, and that
-- ticked every dungeon (Albert's screenshot).
-- Dungeon quests the game files with no place, or under the wrong dungeon (English quest name
-- -> dungeon). Found from Albert's /qol stickerdebug output and the zones in his skill point
-- list. The two Solstice quests are matched by name only (foundry -> Black Gem Foundry).
-- A new dungeon whose quest shows "(Zone /)" in /qol stickerdebug goes here.
local QUEST_PLACE = {
    ["what was lost"] = "darkshade caverns ii",            -- filed under Darkshade Caverns I
    ["victory through strife"] = "oathsworn pit",          -- The Reach
    ["the forgotten vault"] = "bedlam veil",               -- Wrothgar
    ["undying requiem"] = "exiled redoubt",                -- West Weald
    ["upstart emperor"] = "lep seclusa",                   -- Hew's Bane
    ["deadly armaments"] = "black gem foundry",            -- Solstice
    ["unearthed and unexplored"] = "naj-caldeesh",         -- Solstice
}

local function QuestsDone()
    local done = { zones = {}, names = {}, list = {} }
    local questId = GetNextCompletedQuestId()
    while questId do
        local questName, questType = GetCompletedQuestInfo(questId)
        if questType == QUEST_TYPE_DUNGEON then
            local zoneName, objectiveName, zoneIndex, poiIndex = GetCompletedQuestLocationInfo(questId)
            local poiName = ""
            if zoneIndex then
                done.zones[GetZoneId(zoneIndex)] = true
                if poiIndex then poiName = GetPOIInfo(zoneIndex, poiIndex) end
            end
            if objectiveName and objectiveName ~= "" then done.names[Key(objectiveName)] = true end
            if poiName ~= "" then done.names[Key(poiName)] = true end
            local fixed = QUEST_PLACE[zo_strlower(zo_strformat("<<1>>", questName or ""))]
            if fixed then done.names[fixed] = true end
            done.list[#done.list + 1] = zo_strformat("<<1>> (<<2>> / <<3>>)", questName, zoneName or "", objectiveName ~= "" and objectiveName or poiName)
        end
        questId = GetNextCompletedQuestId(questId)
    end
    function done.Has(location)
        return done.zones[location:GetZoneId()] or done.names[DungeonName(location)] or done.names[Key(location:GetRawName())] or false
    end
    return done
end

-- 2026.12.20.01: for the Group finder window's Stickerbook mark. Sets(): every Set Collection
-- category by name with its missing pieces; Missing(place, sets): the entry for a dungeon by its
-- name as the group finder shows it ("Fungal Grotto II" files under "Fungal Grotto").
function QOL.StickerbookSets()
    return SetsByCategory()
end

function QOL.StickerbookMissing(place, sets)
    local name = Key(place)
    return sets[name] or sets[(string.gsub(name, " i+$", ""))]
end

------------------------------------------------------------------------------
-- The lists in the drop-down
------------------------------------------------------------------------------
local LISTS = {
    { name = GetString(SI_FURYSQUALITYOFLIFE_MISSING_SET_PIECES_NORMAL), activity = NORMAL,
      wants = function(location, data)
          local entry = SetsFor(location, data)
          return entry and entry.normal > 0
      end },
    { name = GetString(SI_FURYSQUALITYOFLIFE_MISSING_MONSTER_HELMS_VETERAN), activity = VETERAN,
      wants = function(location, data)
          local entry = SetsFor(location, data)
          return entry and entry.helms > 0
      end },
    { name = GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_QUESTS_NOT_DONE_NORMAL), activity = NORMAL,
      wants = function(location, data) return not data.quests.Has(location) end },
    -- 2026.12.08.18: per character, like the normal list. Veteran "Conqueror" achievements were
    -- tried in .14-.17, but achievements are shared by the whole account (Albert's pick).
    { name = GetString(SI_FURYSQUALITYOFLIFE_DUNGEON_QUESTS_NOT_DONE_VETERAN), activity = VETERAN,
      wants = function(location, data) return not data.quests.Has(location) end },
    { name = GetString(SI_FURYSQUALITYOFLIFE_TODAY_S_PLEDGES_NORMAL), activity = NORMAL,
      wants = function(location, data) return data.HasPledge(location) end },
    { name = GetString(SI_FURYSQUALITYOFLIFE_TODAY_S_PLEDGES_VETERAN), activity = VETERAN,
      wants = function(location, data) return data.HasPledge(location) end },
}

local function GatherData()
    local data = { sets = SetsByCategory(), quests = QuestsDone() }
    -- Today's pledges come from the pledge calendar (Pledges.lua), not your quest journal,
    -- so they show before you pick them up (2026.12.08.15).
    data.HasPledge = QOL.IsTodaysPledge
    return data
end

-- The dungeons of one list (normal or veteran) that can be ticked: open, not locked.
local function Dungeons(activity)
    local out = {}
    for _, location in ipairs(ZO_ACTIVITY_FINDER_ROOT_MANAGER:GetLocationsData(activity) or {}) do
        if location:IsSpecificEntryType() and location:IsActive() and not location:IsLocked() then
            out[#out + 1] = location
        end
    end
    return out
end

-- Ticks every dungeon that any of the picked lists covers (normal and veteran lists can be
-- mixed). No list picked = nothing ticked.
local function Tick(lists)
    local manager = ZO_ACTIVITY_FINDER_ROOT_MANAGER
    if IsCurrentlySearchingForGroup() then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_YOU_ARE_ALREADY_IN))
        return
    end
    if manager:IsLockedByNotLeader() then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_ONLY_THE_GROUP_LEADER))
        return
    end
    manager:ClearSelections()
    local count = 0
    if #lists > 0 then
        local data = GatherData()
        for _, activity in ipairs({ NORMAL, VETERAN }) do
            for _, location in ipairs(Dungeons(activity)) do
                for _, list in ipairs(lists) do
                    if list.activity == activity and list.wants(location, data) then
                        manager:SetLocationSelected(location, true)
                        count = count + 1
                        break
                    end
                end
            end
        end
    end
    DUNGEON_FINDER_KEYBOARD:RefreshView()
    if #lists == 0 then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_NO_LIST_PICKED_SO))
    elseif count == 0 then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_NO_DUNGEON_YOU_CAN))
    else
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_TICKED_FROM_PRESS_JOIN), count, #lists))
    end
end

------------------------------------------------------------------------------
-- The drop-down in the Dungeon Finder
------------------------------------------------------------------------------

-- Only beside the list of dungeons ("Specific Dungeon"), not beside a single dungeon or a random.
local function ShowsList()
    local finder = DUNGEON_FINDER_KEYBOARD
    if not finder.fragment:IsShowing() then return false end
    local selected = finder.filterComboBox:GetSelectedItemData()
    return selected ~= nil and selected.data ~= nil and not selected.data.singular
end

local function RefreshBox()
    if box then box:SetHidden(not (QOL.SV().stickerQueue and ShowsList())) end
end

local function MakeBox()
    if box then return end
    local finder = DUNGEON_FINDER_KEYBOARD
    box = CreateControlFromVirtual("FurysQualityOfLife_StickerbookQueue", finder.control, "ZO_ComboBox")
    box:SetDimensions(280, finder.filterControl:GetHeight())
    box:SetAnchor(TOPRIGHT, finder.filterControl, TOPLEFT, -10, 0)
    box:SetHidden(true)
    local combo = ZO_ComboBox_ObjectFromContainer(box)
    combo:SetSortsItems(false)
    combo:SetFont("ZoFontWinT1")
    combo:SetSpacing(4)
    -- The game's multi-pick drop-down: stays open, each click ticks or unticks one list.
    combo:EnableMultiSelect(GetString(SI_FURYSQUALITYOFLIFE_STICKERBOOK_QUEUE_N_LISTS), LABEL)
    local function Picked()
        local lists = {}
        for _, item in ipairs(combo:GetSelectedItemData()) do lists[#lists + 1] = item.list end
        return lists
    end
    for _, list in ipairs(LISTS) do
        local entry = combo:CreateItemEntry(list.name, function() Tick(Picked()) end)
        entry.list = list
        combo:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    box:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -5)
        SetTooltipText(InformationTooltip, GetString(SI_FURYSQUALITYOFLIFE_PICK_ONE_OR_MORE_LISTS_AND))
    end)
    box:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
end

local function Hook()
    if hooked then return end
    hooked = true
    MakeBox()
    DUNGEON_FINDER_KEYBOARD.fragment:RegisterCallback("StateChange", RefreshBox)
    ZO_PostHook(DUNGEON_FINDER_KEYBOARD, "OnFilterChanged", RefreshBox)
end

function QOL.RefreshStickerbook()
    if QOL.SV().stickerQueue then Hook() end
    RefreshBox()
end

function QOL.InitStickerbook()
    if QOL.SV().stickerQueue then Hook() end
end

-- /qol stickerdebug: what each dungeon would be ticked for, so a dungeon the game names
-- differently in the Set Collection shows up as "no sets found".
function QOL.StickerbookDebug()
    local data = GatherData()
    QOL.Msg("Stickerbook queue: normal dungeons you can enter (sets missing / monster helms missing, quest, pledge):")
    for _, location in ipairs(Dungeons(NORMAL)) do
        local entry = SetsFor(location, data)
        local sets = entry and (entry.normal .. " / " .. entry.helms) or "no sets found"
        QOL.Msg(zo_strformat("<<1>>: <<2>>, quest <<3>>, pledge <<4>>", location:GetRawName(), sets,
            data.quests.Has(location) and "done" or "not done", data.HasPledge(location) and "yes" or "no"))
    end
    QOL.Msg(zo_strformat("Stickerbook queue: <<1>> finished dungeon <<1[quest/quests]>> (quest (zone / place)):", #data.quests.list))
    for _, line in ipairs(data.quests.list) do QOL.Msg(line) end
end
