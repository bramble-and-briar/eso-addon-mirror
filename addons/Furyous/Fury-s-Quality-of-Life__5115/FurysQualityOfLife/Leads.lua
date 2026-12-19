-- Fury's Quality of Life: Leads window (2026.12.08.23; reward item tooltip .24; where to find .26 from LeadSources.lua; groups .27)
--   Every antiquity lead on one list: zone, lore entries still missing, times dug, type and when
--   your lead runs out. Filters: what to show, zone, types to show, hide treasure, hide finished
--   lore, hide one-time leads already dug. Click a heading to sort. /qol leads or a key.
--   Everything comes from the game's own antiquity calls; nothing is built until it is opened.
local QOL = FurysQualityOfLife

QOL.LEADS_SCENE = "FurysQualityOfLifeLeads"
local ROW_TYPE, ROW_H = 1, 28
local WIDTH, MIN_H = 1100, 400
local DAY, WEEK = 86400, 604800

local built, open = false, false
local win, list, fragment
local heads = {}
local zoneNames = {}      -- sorted zone names seen in the lead list
local typeNames = {}      -- sorted type names seen in the lead list
local treasureType        -- the game's word for Treasure, in your language

local COLUMNS = {
    { key = "name",    text = "Lead",      x = 6,   w = 240, tip = "The antiquity's name, in its quality color." },
    { key = "zone",    text = "Zone",      x = 252, w = 140, tip = "Where you scry for it." },
    { key = "where",   text = "Where to find the lead", x = 398, w = 300, tip = "Where the lead drops, from the UESP wiki (English). Hover a row for the whole text." },
    { key = "lore",    text = "Lore left", x = 702, w = 50,  tip = "Codex entries you are still missing.", right = true },
    { key = "dug",     text = "Dug",       x = 758, w = 40,  tip = "How many times you have dug it up.", right = true },
    { key = "type",    text = "Type",      x = 814, w = 170, tip = "The set it belongs to, or what it gives you." },
    { key = "expires", text = "Expires",   x = 988, w = 80,  tip = "When the lead you hold runs out.", right = true },
}

local SHOW = {   -- 2026.12.11.01: All first, then A to Z
    { value = "all",   name = "All",             tip = "Every lead." },
    { value = "find",  name = "Can still find",  tip = "Leads you don't hold yet, without one-time leads you already dug." },
    { value = "held",  name = "Leads I hold",    tip = "Leads you hold now, with the time left." },
    { value = "lore",  name = "Missing lore",    tip = "Antiquities with codex entries still missing." },
    { value = "never", name = "Never dug",       tip = "Antiquities you have never dug up." },
}

local function S() return QOL.SV() end

------------------------------------------------------------------------------
-- Reading the game's leads
------------------------------------------------------------------------------
local function Clean(text) return ZO_CachedStrFormat("<<C:1>>", text or "") end

-- 2026.12.08.27: groups at the top of Show types (Albert's list, A to Z). Each lead's group comes
-- from what it gives you; leads that fit none show only under their own type.
local GROUPS = {
    { key = "maps",      name = "Antique maps" },
    { key = "furniture", name = "Furniture" },
    { key = "lighting",  name = "Lighting" },
    { key = "looks",     name = "Looks" },
    { key = "motifs",    name = "Motifs" },
    { key = "mounts",    name = "Mounts" },
    { key = "mythics",   name = "Mythics" },
    { key = "pets",      name = "Pets" },
    { key = "treasure",  name = "Treasure" },
}
local groupOf = {}   -- antiquity id -> group key or false (it never changes, so it is worked out once)

local function GroupFromReward(rewardId, name)
    if not rewardId or rewardId == 0 then return false end
    local kind = GetRewardType(rewardId)
    if kind == REWARD_ENTRY_TYPE_COLLECTIBLE then
        local cat = GetCollectibleCategoryType(GetCollectibleRewardCollectibleId(rewardId))
        if cat == COLLECTIBLE_CATEGORY_TYPE_MOUNT then return "mounts" end
        if cat == COLLECTIBLE_CATEGORY_TYPE_VANITY_PET then return "pets" end
        return "looks"
    elseif kind == REWARD_ENTRY_TYPE_ITEM then
        local link = GetItemRewardItemLink(rewardId, 1, 0, LINK_STYLE_DEFAULT)
        if not link or link == "" then return false end
        if GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE then return "mythics" end
        local itemType, special = GetItemLinkItemType(link)
        if itemType == ITEMTYPE_TREASURE then return "treasure" end
        if itemType == ITEMTYPE_RACIAL_STYLE_MOTIF then return "motifs" end
        if itemType == ITEMTYPE_FURNISHING then
            if special == SPECIALIZED_ITEMTYPE_FURNISHING_LIGHT then return "lighting" end
            -- the merchants' zone maps; English names only, other languages see them under Furniture
            if zo_strlower(name):find("^antique map") then return "maps" end
            return "furniture"
        end
        if itemType == ITEMTYPE_COLLECTIBLE or special == SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE then return "looks" end
    end
    return false
end

local function GroupOf(id, name, typeName)
    if groupOf[id] == nil then
        local setId = GetAntiquitySetId(id)
        local group
        if setId and setId > 0 then
            group = GroupFromReward(GetAntiquitySetRewardId(setId), name)
        else
            group = GroupFromReward(GetAntiquityRewardId(id), name)
        end
        if not group and typeName == treasureType then group = "treasure" end
        groupOf[id] = group
    end
    return groupOf[id]
end

local function TypeOf(id)
    local setId = GetAntiquitySetId(id)
    if setId and setId > 0 then return Clean(GetAntiquitySetName(setId)), true end
    local rewardId = GetAntiquityRewardId(id)
    if rewardId and rewardId > 0 then
        local text = REWARDS_MANAGER:GetRewardContextualTypeString(rewardId)
        if text and text ~= "" then return Clean(text), false end
    end
    return "Other", false
end

local function ReadLeads()
    treasureType = treasureType or Clean(GetString("SI_SPECIALIZEDITEMTYPE", SPECIALIZED_ITEMTYPE_TREASURE))
    local leads, zones, types = {}, {}, {}
    local id = GetNextAntiquityId()
    while id do
        local zoneId = GetAntiquityZoneId(id)
        local zone = zoneId and zoneId > 0 and Clean(GetZoneNameById(zoneId)) or ""
        if zone ~= "" then
            local typeName, isSet = TypeOf(id)
            local have = DoesAntiquityHaveLead(id)
            local lead = {
                id = id,
                name = Clean(GetAntiquityName(id)),
                quality = GetAntiquityQuality(id),
                zone = zone, zoneId = zoneId,
                lore = GetNumAntiquityLoreEntries(id) - GetNumAntiquityLoreEntriesAcquired(id),
                loreTotal = GetNumAntiquityLoreEntries(id),
                dug = GetNumAntiquitiesRecovered(id),
                type = typeName, isSet = isSet,
                group = GroupOf(id, GetAntiquityName(id), typeName),
                where = QOL.LeadSource(id) or "",
                repeatable = IsAntiquityRepeatable(id),
                have = have,
            }
            if have then lead.left = GetAntiquityLeadTimeRemainingSeconds(id) end   -- 2026.12.17.07: plain if (checker)
            leads[#leads + 1] = lead
            zones[zone] = true
            types[typeName] = true
        end
        id = GetNextAntiquityId(id)
    end
    zoneNames, typeNames = {}, {}
    for z in pairs(zones) do zoneNames[#zoneNames + 1] = z end
    for t in pairs(types) do typeNames[#typeNames + 1] = t end
    table.sort(zoneNames)
    table.sort(typeNames)
    return leads
end

------------------------------------------------------------------------------
-- Filters and sorting
------------------------------------------------------------------------------
local function OneTimeDug(lead) return not lead.repeatable and lead.dug > 0 end

local function CurrentZone()
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    local parent = GetParentZoneId(zoneId)
    -- delves and towns sit inside a zone: climb to the zone itself
    while parent and parent > 0 and parent ~= zoneId do
        zoneId, parent = parent, GetParentZoneId(parent)
    end
    return Clean(GetZoneNameById(zoneId))
end

local function Passes(lead, f)
    if f.show == "find" and (lead.have or OneTimeDug(lead)) then return false end
    if f.show == "held" and not lead.have then return false end
    if f.show == "never" and lead.dug > 0 then return false end
    if f.show == "lore" and lead.lore <= 0 then return false end
    if f.zone and lead.zone ~= f.zone then return false end
    if f.picked and not (f.onlyTypes[lead.type] or (lead.group and f.onlyGroups[lead.group])) then return false end
    if f.obvious and lead.type == treasureType then return false end
    if f.lore and lead.loreTotal > 0 and lead.lore <= 0 then return false end
    if f.once and OneTimeDug(lead) then return false end
    return true
end

local function ExpiresText(lead)
    if not lead.have then return "" end
    local left = lead.left or 0
    if left <= 0 then return "not yet" end       -- the game holds the clock for the first days
    if left < 3600 then return zo_strformat("<<1>> min", zo_max(1, zo_floor(left / 60))) end
    if left < DAY then return zo_strformat("<<1>> h", zo_floor(left / 3600)) end
    return zo_strformat("<<1>> d", zo_floor(left / DAY))
end

local function SortValue(lead, key)
    if key == "expires" then return lead.have and (lead.left > 0 and lead.left or 1e9) or 2e9 end
    return lead[key]
end

local function SortRows(rows)
    local key, up = S().leadsSort or "name", S().leadsSortUp ~= false
    table.sort(rows, function(a, b)
        local va, vb = SortValue(a, key), SortValue(b, key)
        if va == vb then return a.name < b.name end
        if up then return va < vb end
        return va > vb
    end)
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local function PaintHeads()
    local T = QOL.Theme
    local key, up = S().leadsSort or "name", S().leadsSortUp ~= false
    for _, col in ipairs(COLUMNS) do
        local b = heads[col.key]
        local text = col.text
        b:SetText(T.HeadText(text, col.key == key, not up))   -- 2026.12.11.01: the arrow every Fury list uses
        b:SetNormalFontColor((col.key == key and T.VIOLET or T.BLUE):UnpackRGBA())
        b:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    end
end

local function Filters()
    local sv = S()
    -- 2026.12.08.25: Show types (Albert): ticked types are shown; none ticked shows every type
    local types, groups, picked = {}, {}, false
    for name in pairs(sv.leadsShowTypes or {}) do types[name] = true; picked = true end
    for key in pairs(sv.leadsShowGroups or {}) do groups[key] = true; picked = true end
    return {
        show = sv.leadsShow or "find",
        zone = sv.leadsZone ~= "" and sv.leadsZone or nil,
        picked = picked, onlyTypes = types, onlyGroups = groups,
        obvious = sv.leadsObvious, lore = sv.leadsLore, once = sv.leadsOnce,
    }
end

local function SetupRow(row, lead)
    local name = row:GetNamedChild("Lead")
    name:SetText(lead.name)
    name:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_ANTIQUITY_QUALITY_COLORS, lead.quality))
    row:GetNamedChild("Zone"):SetText(lead.zone)
    row:GetNamedChild("Where"):SetText(lead.where)
    row:GetNamedChild("Lore"):SetText(lead.loreTotal > 0 and tostring(lead.lore) or "-")
    row:GetNamedChild("Dug"):SetText(tostring(lead.dug))
    row:GetNamedChild("Type"):SetText(lead.type)
    row:GetNamedChild("Expires"):SetText(ExpiresText(lead))
    row.data = lead
end

local FillTypes, FillZones
local search                                -- the search box (2026.12.11.01)
local filledTypes, filledZones = nil, nil   -- what the drop-downs hold now, so they are only refilled on change

function QOL.RefreshLeads()
    if not built or not open then return end
    local leads = ReadLeads()
    local typesKey, zonesKey = table.concat(typeNames, "\n"), table.concat(zoneNames, "\n")
    if typesKey ~= filledTypes then filledTypes = typesKey; FillTypes() end
    if zonesKey ~= filledZones then filledZones = zonesKey; FillZones() end
    local f = Filters()
    if f.zone == "current" then f.zone = CurrentZone() end
    local rows, day, week, missing = {}, 0, 0, 0
    for _, lead in ipairs(leads) do
        missing = missing + zo_max(lead.lore, 0)
        if lead.have and lead.left and lead.left > 0 then
            if lead.left < DAY then day = day + 1 elseif lead.left < WEEK then week = week + 1 end
        end
        if Passes(lead, f) then rows[#rows + 1] = lead end
    end
    -- 2026.12.11.01: the search box looks at the lead, zone, where it drops and type
    if search then
        rows = QOL.Theme.SearchRows(rows, search:GetSearch(), function(lead)
            return table.concat({ lead.name or "", lead.zone or "", lead.where or "", lead.type or "" }, " ")
        end)
    end
    SortRows(rows)
    local data = ZO_ScrollList_GetDataList(list)
    ZO_ScrollList_Clear(list)
    for _, lead in ipairs(rows) do data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, lead) end
    ZO_ScrollList_Commit(list)
    PaintHeads()
    win:GetNamedChild("Footer"):SetText(zo_strformat(
        "<<1>> shown.  Leads running out: <<2>> in less than a day, <<3>> in less than 7 days.  Codex entries missing: <<4>>.",
        #rows, day, week, ZO_CommaDelimitNumber(missing)))
end

-- 2026.12.11.01 (list standard): Show, Zone and Types are Fury drop-downs (LibFury): the button
-- reads "Show: Can still find" with an arrow, and the menu has a ticked box in front of the pick.
local function Drop(name)
    local T = QOL.Theme
    local button = win:GetNamedChild(name)
    if not button.furyDropReady then
        button.furyDropReady = true
        T.SkinButton(button)
        button:SetHandler("OnClicked", function(self)
            local d = self.furyDrop
            if d then
                T.HideTip()
                T.ShowChoices(self, d.choices, d.value, d.onPick, d)
            end
        end)
        T.Tip(button, function()
            local d = button.furyDrop
            if not d then return nil end
            return d.multi and (d.tip .. "\n" .. T.MULTI_HINT) or d.tip
        end)
    end
    return button
end

local function SingleDrop(name, prefix, entries, current, onPick, tip, width)
    local choices = {}
    for i, e in ipairs(entries) do choices[i] = { id = e.value, label = e.name } end
    local button = Drop(name)
    QOL.Theme.SetDrop(button, { prefix = prefix, choices = choices, value = current, onPick = onPick, tip = tip })
    button:SetWidth(width)
    return button
end

local FillShow
local function Pick(field)
    return function(value)
        S()[field] = value
        FillShow()
        FillZones()
        QOL.RefreshLeads()
    end
end

FillShow = function()
    SingleDrop("Show", "Show: ", SHOW, S().leadsShow or "find", Pick("leadsShow"),
        "What to show: Can still find, Leads I hold, Never dug, Missing lore or All.", 220)
end

FillZones = function()
    local entries = { { name = "All zones", value = "" }, { name = "Current zone", value = "current" } }
    for _, z in ipairs(zoneNames) do entries[#entries + 1] = { name = z, value = z } end
    local button = SingleDrop("Zone", "Zone: ", entries, S().leadsZone or "", Pick("leadsZone"),
        "All zones, the zone you are in, or one zone.", 220)
    if button.furyDrop.value == "" then S().leadsZone = "" end   -- a zone that is no longer listed
end

-- Types takes several ticks: groups first (marked "group"), then every single type, A to Z.
FillTypes = function()
    local sv = S()
    local choices, value = { { id = "", label = "All types" } }, {}
    for _, g in ipairs(GROUPS) do
        choices[#choices + 1] = { id = "g:" .. g.key, label = g.name, text = g.name .. " (group)" }
        if (sv.leadsShowGroups or {})[g.key] then value["g:" .. g.key] = true end
    end
    for _, t in ipairs(typeNames) do
        choices[#choices + 1] = { id = t, label = t }
        if (sv.leadsShowTypes or {})[t] then value[t] = true end
    end
    local button = Drop("Types")
    QOL.Theme.SetDrop(button, { prefix = "Types: ", choices = choices, value = next(value) and value or "", multi = true, allId = "",
        tip = "Tick the groups (at the top) or single types you want to see. None ticked shows every lead. The picks are remembered.",
        onPick = function(now)
            local types, groups = {}, {}
            if type(now) == "table" then
                for id in pairs(now) do
                    local group = id:match("^g:(.+)$")
                    if group then groups[group] = true else types[id] = true end
                end
            end
            S().leadsShowTypes, S().leadsShowGroups = types, groups
            FillTypes()
            QOL.RefreshLeads()
        end })
end

local function MakeHeads()
    local T = QOL.Theme
    local parent = win:GetNamedChild("Heads")
    for _, col in ipairs(COLUMNS) do
        local b = WINDOW_MANAGER:CreateControlFromVirtual(parent:GetName() .. col.key, parent, "FurysQualityOfLifeLeadHead")
        b:SetWidth(col.w)
        b:SetAnchor(LEFT, parent, LEFT, col.x, 0)
        b:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        b:SetHandler("OnClicked", function() QOL.SortLeads(col.key) end)
        b:SetHandler("OnMouseEnter", function(self) T.ShowTip(self, col.tip .. " Click to sort; click again to turn the order around.") end)
        heads[col.key] = b
    end
end

function QOL.SortLeads(key)
    local sv = S()
    if sv.leadsSort == key then sv.leadsSortUp = (sv.leadsSortUp == false) else sv.leadsSort, sv.leadsSortUp = key, true end
    QOL.RefreshLeads()
end

local BOXES = { Obvious = "leadsObvious", Lore = "leadsLore", Once = "leadsOnce" }

function QOL.LeadsToggleBox(name)
    local box = win:GetNamedChild(name)
    ZO_CheckButton_SetCheckState(box, not ZO_CheckButton_IsChecked(box))
    S()[BOXES[name]] = ZO_CheckButton_IsChecked(box)
    QOL.RefreshLeads()
end

function QOL.LeadsHideTip() QOL.Theme.HideTip() end

local function LeadTip(lead)
    local lines = {
        lead.zone,
        lead.where ~= "" and ("Where to find the lead: " .. lead.where) or "Where to find the lead: not known yet",
        lead.type,
        lead.loreTotal > 0 and zo_strformat("Codex: <<1>> of <<2>> found", lead.loreTotal - lead.lore, lead.loreTotal) or "No codex entries",
        zo_strformat("Dug up <<1>> <<2>>", lead.dug, lead.dug == 1 and "time" or "times") .. (lead.repeatable and "" or " (one time only)"),
    }
    if lead.have then
        lines[#lines + 1] = (lead.left or 0) > 0 and ("Lead runs out in " .. ZO_FormatTimeLargestTwo(lead.left, TIME_FORMAT_STYLE_DESCRIPTIVE))
                            or "You hold this lead; its clock has not started yet."
    end
    return { title = lead.name, text = table.concat(lines, "\n") }
end

-- 2026.12.08.24: the item the lead gives (a mythic, a furnishing, a motif chapter), so hovering a
-- mythic shows what it does. A set of fragments gives its item through the set's reward.
local function RewardLink(lead)
    if lead.link == nil then
        local setId = GetAntiquitySetId(lead.id)
        local rewardId   -- 2026.12.17.07: plain if (checker)
        if setId > 0 then rewardId = GetAntiquitySetRewardId(setId) else rewardId = GetAntiquityRewardId(lead.id) end
        lead.link = false
        if rewardId and rewardId > 0 and GetRewardType(rewardId) == REWARD_ENTRY_TYPE_ITEM then
            local link = GetItemRewardItemLink(rewardId, 1, 0, LINK_STYLE_DEFAULT)
            if link and link ~= "" then lead.link = link end
        end
    end
    return lead.link or nil
end

function QOL.LeadRowEnter(row)
    ZO_ScrollList_MouseEnter(list, row)
    local lead = row.data
    if not lead then return end
    local link = RewardLink(lead)
    if link then
        -- the game's own item tooltip (mythic powers, set bonuses), with the lead's details under it
        InitializeTooltip(ItemTooltip, row, RIGHT, -12, 0, LEFT)
        ItemTooltip:SetLink(link)
        local tip = LeadTip(lead)
        ItemTooltip:AddVerticalPadding(12)
        ItemTooltip:AddLine("Lead: " .. tip.title, "ZoFontGameBold", 0.63, 0.55, 1, TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
        for line in tip.text:gmatch("[^\n]+") do
            ItemTooltip:AddLine(line, "ZoFontGame", 0.93, 0.92, 0.97, TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
        end
    else
        QOL.Theme.ShowTip(row, LeadTip(lead))
    end
end

function QOL.LeadRowExit(row)
    ZO_ScrollList_MouseExit(list, row)
    ClearTooltip(ItemTooltip)
    QOL.Theme.HideTip()
end

local function Place()
    local spot = S().leadsSpot
    win:ClearAnchors()
    if spot then
        win:SetDimensions(WIDTH, zo_max(spot.h or MIN_H, MIN_H))
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    else
        win:SetDimensions(WIDTH, 640)
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end
end

local function SaveSpot()
    S().leadsSpot = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()), h = zo_round(win:GetHeight()) }
end

function QOL.LeadsMoved()
    if open then SaveSpot() end
end

local function OnLeadsChanged()
    EVENT_MANAGER:UnregisterForUpdate(QOL.name .. "LeadsRefresh")
    EVENT_MANAGER:RegisterForUpdate(QOL.name .. "LeadsRefresh", 500, function()
        EVENT_MANAGER:UnregisterForUpdate(QOL.name .. "LeadsRefresh")
        QOL.RefreshLeads()
    end)
end

local function Listen(on)
    local name = QOL.name .. "Leads"
    if on then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_ANTIQUITIES_UPDATED, OnLeadsChanged)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_ANTIQUITY_UPDATED, OnLeadsChanged)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_ANTIQUITY_LEAD_ACQUIRED, OnLeadsChanged)
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_ANTIQUITIES_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_ANTIQUITY_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_ANTIQUITY_LEAD_ACQUIRED)
        EVENT_MANAGER:UnregisterForUpdate(QOL.name .. "LeadsRefresh")
    end
end

local function Build()
    if built then return end
    built = true
    local T = QOL.Theme
    win = FurysQualityOfLifeLeads
    T.Window(win)
    T.SetTitle(win, "Leads", QOL.version)
    T.CloseTip(win:GetNamedChild("Close"))
    T.Resizable(win, { minW = WIDTH, minH = MIN_H, sides = "height", save = SaveSpot, moved = SaveSpot })

    list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysQualityOfLifeLeadRow", ROW_H, SetupRow)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")

    MakeHeads()
    FillShow()
    search = T.SearchBox("FurysQualityOfLifeLeadsSearch", win, 250, "Search", function() QOL.RefreshLeads() end,
        "Type part of a lead, zone, source or type to show only those leads.")
    search:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 98)
    for name, field in pairs(BOXES) do
        local box = win:GetNamedChild(name)
        ZO_CheckButton_SetCheckState(box, S()[field] == true)
        ZO_CheckButton_SetToggleFunction(box, function(_, checked) S()[field] = checked; QOL.RefreshLeads() end)
    end
    T.Tip(win:GetNamedChild("Obvious"), "Hides every Treasure lead: the ones worth only gold. Furnishings and motif chapters stay.")
    T.Tip(win:GetNamedChild("Lore"), "Hides leads whose codex is complete.")
    T.Tip(win:GetNamedChild("Once"), "Hides leads that can't drop again because you already dug them, such as a mount or a set piece.")
    T.SkinAll(win)

    fragment = ZO_SimpleSceneFragment:New(win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            open = true
            Place()
            Listen(true)
            QOL.RefreshLeads()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            open = false
            Listen(false)
            ClearTooltip(ItemTooltip)
            QOL.Theme.HideTip()
        end
    end)
    local scene = ZO_Scene:New(QOL.LEADS_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

function QOL.ToggleLeads()
    if not S().leads then
        QOL.Msg("The Leads window is turned off: Quality of Life settings > Leads.")
        return
    end
    Build()
    if SCENE_MANAGER:IsShowing(QOL.LEADS_SCENE) then
        SCENE_MANAGER:Hide(QOL.LEADS_SCENE)
    else
        SCENE_MANAGER:Show(QOL.LEADS_SCENE)
    end
end

-- Settings button: back to the middle of the screen at its first size.
function QOL.ResetLeadsSpot()
    S().leadsSpot = nil
    if built and open then Place() end
end
