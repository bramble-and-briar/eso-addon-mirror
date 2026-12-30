-- Fury's Quality of Life: Leads window (reward item tooltip .24, where to find .26 from LeadSources.lua, groups .27)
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
    { key = "name",    text = GetString(SI_FURYSQUALITYOFLIFE_LEAD),      x = 6,   w = 240,
        tip = GetString(SI_FURYSQUALITYOFLIFE_THE_ANTIQUITY_S_NAME_IN_ITS) },
    { key = "zone",    text = GetString(SI_LIBFURY_W_ZONE),      x = 252, w = 140,
        tip = GetString(SI_FURYSQUALITYOFLIFE_WHERE_YOU_SCRY_FOR_IT) },
    { key = "where",   text = GetString(SI_FURYSQUALITYOFLIFE_WHERE_TO_FIND_THE_LEAD), x = 398, w = 300,
        tip = GetString(SI_FURYSQUALITYOFLIFE_WHERE_THE_LEAD_DROPS_FROM_THE) },
    { key = "lore",    text = GetString(SI_FURYSQUALITYOFLIFE_LORE_LEFT), x = 702, w = 50,
        tip = GetString(SI_FURYSQUALITYOFLIFE_CODEX_ENTRIES_YOU_ARE_STILL_MISSING), right = true },
    { key = "dug",     text = GetString(SI_FURYSQUALITYOFLIFE_DUG),       x = 758, w = 40,
        tip = GetString(SI_FURYSQUALITYOFLIFE_HOW_MANY_TIMES_YOU_HAVE_DUG), right = true },
    { key = "type",    text = GetString(SI_FURYSQUALITYOFLIFE_TYPE),      x = 814, w = 170,
        tip = GetString(SI_FURYSQUALITYOFLIFE_THE_SET_IT_BELONGS_TO_OR) },
    { key = "expires", text = GetString(SI_FURYSQUALITYOFLIFE_EXPIRES),   x = 988, w = 80,
        tip = GetString(SI_FURYSQUALITYOFLIFE_WHEN_THE_LEAD_YOU_HOLD_RUNS), right = true },
}

local SHOW = {   -- All first, then A to Z
    { value = "all",   name = GetString(SI_FURYSQUALITYOFLIFE_ALL),             tip = GetString(SI_FURYSQUALITYOFLIFE_EVERY_LEAD) },
    { value = "find",  name = GetString(SI_FURYSQUALITYOFLIFE_CAN_STILL_FIND),
        tip = GetString(SI_FURYSQUALITYOFLIFE_LEADS_YOU_DON_T_HOLD_YET) },
    { value = "held",  name = GetString(SI_FURYSQUALITYOFLIFE_LEADS_I_HOLD),
        tip = GetString(SI_FURYSQUALITYOFLIFE_LEADS_YOU_HOLD_NOW_WITH_THE) },
    { value = "lore",  name = GetString(SI_FURYSQUALITYOFLIFE_MISSING_LORE),
        tip = GetString(SI_FURYSQUALITYOFLIFE_ANTIQUITIES_WITH_CODEX_ENTRIES_STILL_MISSING) },
    { value = "never", name = GetString(SI_FURYSQUALITYOFLIFE_NEVER_DUG),
        tip = GetString(SI_FURYSQUALITYOFLIFE_ANTIQUITIES_YOU_HAVE_NEVER_DUG_UP) },
}

local function S() return QOL.SV() end

-- Reading the game's leads
local function Clean(text) return ZO_CachedStrFormat("<<C:1>>", text or "") end

-- Groups at the top of Show types. Each lead's group comes from what it gives you; leads that fit none
-- show only under their own type.
local GROUPS = {
    { key = "maps",      name = GetString(SI_FURYSQUALITYOFLIFE_ANTIQUE_MAPS) },
    { key = "furniture", name = GetString(SI_FURYSQUALITYOFLIFE_FURNITURE) },
    { key = "lighting",  name = GetString(SI_FURYSQUALITYOFLIFE_LIGHTING) },
    { key = "looks",     name = GetString(SI_FURYSQUALITYOFLIFE_LOOKS) },
    { key = "motifs",    name = GetString(SI_FURYSQUALITYOFLIFE_MOTIFS) },
    { key = "mounts",    name = GetString(SI_FURYSQUALITYOFLIFE_MOUNTS) },
    { key = "mythics",   name = GetString(SI_FURYSQUALITYOFLIFE_MYTHICS) },
    { key = "pets",      name = GetString(SI_FURYSQUALITYOFLIFE_PETS) },
    { key = "treasure",  name = GetString(SI_FURYSQUALITYOFLIFE_TREASURE) },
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
        if itemType == ITEMTYPE_COLLECTIBLE or special == SPECIALIZED_ITEMTYPE_CONTAINER_STYLE_PAGE then
            return "looks"
        end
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
    return GetString(SI_FURYSQUALITYOFLIFE_LEAD_TYPE_OTHER), false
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
            if have then lead.left = GetAntiquityLeadTimeRemainingSeconds(id) end   -- plain if (checker)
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

-- Filters and sorting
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
    if f.picked and not (f.onlyTypes[lead.type] or (lead.group and f.onlyGroups[lead.group])) then
        return false
    end
    if f.obvious and lead.type == treasureType then return false end
    if f.lore and lead.loreTotal > 0 and lead.lore <= 0 then return false end
    if f.once and OneTimeDug(lead) then return false end
    return true
end

local function ExpiresText(lead)
    if not lead.have then return "" end
    local left = lead.left or 0
    -- the game holds the clock for the first days
    if left <= 0 then
        return GetString(SI_FURYSQUALITYOFLIFE_NOT_YET)
    end
    if left < 3600 then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_MIN), zo_max(1, zo_floor(left / 60)))
    end
    if left < DAY then return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_H), zo_floor(left / 3600)) end
    return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_D), zo_floor(left / DAY))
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

-- The window
local function PaintHeads()
    local T = QOL.Theme
    local key, up = S().leadsSort or "name", S().leadsSortUp ~= false
    for _, col in ipairs(COLUMNS) do
        local b = heads[col.key]
        local text = col.text
        b:SetText(T.HeadText(text, col.key == key, not up))   -- the arrow every Fury list uses
        b:SetNormalFontColor((col.key == key and T.VIOLET or T.BLUE):UnpackRGBA())
        b:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    end
end

local function Filters()
    local sv = S()
    -- Show types: ticked types are shown; none ticked shows every type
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

-- The ESO theme's fonts and colors for the parts written in Leads.xml
local ROW_STYLES = { Lead = { "FONT_BODY", false }, Zone = { "FONT_BODY", "SUB" }, Where = { "FONT_BODY", "TEXT" },
    Lore = { "FONT_BODY", "TEXT" }, Dug = { "FONT_BODY", "TEXT" }, Type = { "FONT_BODY", "SUB" }, Expires = { "FONT_BODY", "TEXT" } }
local WINDOW_STYLES = { ObviousLabel = { "FONT_BODY", "SUB" }, LoreLabel = { "FONT_BODY", "SUB" },
    OnceLabel = { "FONT_BODY", "SUB" }, Footer = { "FONT_SMALL", "MUTED" } }

local CELLS = { name = "Lead", zone = "Zone", where = "Where", lore = "Lore", dug = "Dug", type = "Type", expires = "Expires" }

-- A new row gets the theme's fonts and stands under the headings (FitColumns).
local function StyleRow(row)
    row.furyStyled = true
    QOL.Theme.Restyle(row, ROW_STYLES)
    for _, col in ipairs(COLUMNS) do
        local cell = row:GetNamedChild(CELLS[col.key])
        cell:SetWidth(col.w)
        cell:ClearAnchors()
        cell:SetAnchor(LEFT, row, LEFT, col.x, 0)
    end
end

local function SetupRow(row, lead)
    if not row.furyStyled then StyleRow(row) end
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
local search                                -- the search box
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
            if lead.left < DAY then
                day = day + 1
            elseif lead.left < WEEK then
                week = week + 1
            end
        end
        if Passes(lead, f) then rows[#rows + 1] = lead end
    end
    -- The search box looks at the lead, zone, where it drops and type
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
        GetString(SI_FURYSQUALITYOFLIFE_SHOWN_LEADS_RUNNING_OUT_IN_LESS),
        #rows, day, week, LibFury.Num(missing)))
end

-- Show, Zone and Types are Fury drop-downs (LibFury): the button reads "Show: Can still find" with an
-- arrow, and the menu has a ticked box in front of the pick.
local function Drop(name) return QOL.Theme.DropButton(win:GetNamedChild(name)) end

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
    SingleDrop("Show", GetString(SI_LIBFURY_W_SHOW), SHOW, S().leadsShow or "find", Pick("leadsShow"),
        GetString(SI_FURYSQUALITYOFLIFE_WHAT_TO_SHOW_CAN_STILL_FIND), 220)
end

FillZones = function()
    local entries = { { name = GetString(SI_FURYSQUALITYOFLIFE_ALL_ZONES), value = "" },
        { name = GetString(SI_FURYSQUALITYOFLIFE_CURRENT_ZONE), value = "current" } }
    for _, z in ipairs(zoneNames) do entries[#entries + 1] = { name = z, value = z } end
    local button = SingleDrop("Zone", GetString(SI_FURYSQUALITYOFLIFE_ZONE), entries, S().leadsZone or "", Pick("leadsZone"),
        GetString(SI_FURYSQUALITYOFLIFE_ALL_ZONES_THE_ZONE_YOU_ARE), 220)
    if button.furyDrop.value == "" then S().leadsZone = "" end   -- a zone that is no longer listed
end

-- Types takes several ticks: groups first (marked "group"), then every single type, A to Z.
FillTypes = function()
    local sv = S()
    local choices, value = { { id = "", label = GetString(SI_LIBFURY_W_ALL_TYPES) } }, {}
    for _, g in ipairs(GROUPS) do
        choices[#choices + 1] = { id = "g:" .. g.key, label = g.name,
            text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_GROUP_NAME_GROUP), g.name) }
        if (sv.leadsShowGroups or {})[g.key] then value["g:" .. g.key] = true end
    end
    for _, t in ipairs(typeNames) do
        choices[#choices + 1] = { id = t, label = t }
        if (sv.leadsShowTypes or {})[t] then value[t] = true end
    end
    local button = Drop("Types")
    QOL.Theme.SetDrop(button,
        { prefix = GetString(SI_FURYSQUALITYOFLIFE_TYPES), choices = choices, value = next(value) and value or "", multi = true, allId = "",
        tip = GetString(SI_FURYSQUALITYOFLIFE_TICK_THE_GROUPS_AT_THE_TOP),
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

function QOL.LeadHeadEnter(head)
    QOL.Theme.ShowTip(head, head.furyTip)
end

-- A number column is as wide as its heading with the sort arrow. The room comes from the text column on its left,
-- whose cut texts show on hover.
local ARROW_W, COLUMN_GAP = 18, 6
local function FitColumns()
    local after   -- the number column on the right of this one
    for i = #COLUMNS, 1, -1 do
        local col = COLUMNS[i]
        if col.right then
            heads[col.key]:SetText(col.text)
            local label = heads[col.key]:GetLabelControl()
            local right = after and after.x - COLUMN_GAP or col.x + col.w
            col.w = zo_max(col.w, zo_ceil(QOL.Theme.TextWidth(label, col.text)) + ARROW_W)
            col.x = right - col.w
            after = col
        elseif after then
            col.w = zo_min(col.w, after.x - COLUMN_GAP - col.x)
            after = nil
        end
    end
    for _, col in ipairs(COLUMNS) do
        heads[col.key]:SetWidth(col.w)
        heads[col.key]:SetAnchor(LEFT, win:GetNamedChild("Heads"), LEFT, col.x, 0)
    end
end

local function MakeHeads()
    local T = QOL.Theme
    local parent = win:GetNamedChild("Heads")
    for _, col in ipairs(COLUMNS) do
        local b = WINDOW_MANAGER:CreateControlFromVirtual(parent:GetName() .. col.key, parent, "FurysQualityOfLifeLeadHead")
        if T.ESO then b:SetFont(T.FONT_BOLD) end
        b:SetHorizontalAlignment(col.right and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
        b.furyKey = col.key
        b.furyTip = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_COLUMN_TIP_CLICK_TO_SORT), col.tip)
        heads[col.key] = b
    end
    FitColumns()
end

function QOL.SortLeads(key)
    local sv = S()
    if sv.leadsSort == key then
        sv.leadsSortUp = (sv.leadsSortUp == false)
    else
        sv.leadsSort, sv.leadsSortUp = key, true
    end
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
        lead.where ~= "" and (GetString(SI_FURYSQUALITYOFLIFE_WHERE_TO_FIND_THE_LEAD_2) .. lead.where)
            or GetString(SI_FURYSQUALITYOFLIFE_WHERE_TO_FIND_THE_LEAD_NOT),
        lead.type,
        lead.loreTotal > 0 and zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CODEX_OF_FOUND), lead.loreTotal - lead.lore, lead.loreTotal)
            or GetString(SI_FURYSQUALITYOFLIFE_NO_CODEX_ENTRIES),
        zo_strformat(GetString(lead.dug == 1
            and (lead.repeatable and SI_FURYSQUALITYOFLIFE_DUG_UP_1_TIME or SI_FURYSQUALITYOFLIFE_DUG_UP_1_TIME_ONE_TIME_ONLY)
            or (lead.repeatable and SI_FURYSQUALITYOFLIFE_DUG_UP_N_TIMES or SI_FURYSQUALITYOFLIFE_DUG_UP_N_TIMES_ONE_TIME_ONLY)),
                tostring(lead.dug)),
    }
    if lead.have then
        lines[#lines + 1] = (lead.left or 0) > 0
            and (GetString(SI_FURYSQUALITYOFLIFE_LEAD_RUNS_OUT_IN) .. ZO_FormatTimeLargestTwo(lead.left, TIME_FORMAT_STYLE_DESCRIPTIVE))
                            or GetString(SI_FURYSQUALITYOFLIFE_YOU_HOLD_THIS_LEAD_ITS_CLOCK)
    end
    return { title = lead.name, text = table.concat(lines, "\n") }
end

-- The item the lead gives (a mythic, a furnishing, a motif chapter), so hovering a mythic shows what
-- it does. A set of fragments gives its item through the set's reward.
local function RewardLink(lead)
    if lead.link == nil then
        local setId = GetAntiquitySetId(lead.id)
        local rewardId   -- plain if (checker)
        if setId > 0 then
            rewardId = GetAntiquitySetRewardId(setId)
        else
            rewardId = GetAntiquityRewardId(lead.id)
        end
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
        local vr, vg, vb = QOL.Theme.VIOLET:UnpackRGB()   -- the theme's accent
        ItemTooltip:AddLine(GetString(SI_FURYSQUALITYOFLIFE_LEAD_2) .. tip.title, "ZoFontGameBold", vr, vg, vb, TOPLEFT,
            MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_CENTER, true)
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
    T.SetTitle(win, GetString(SI_FURYSQUALITYOFLIFE_LEADS), QOL.version)
    T.CloseTip(win:GetNamedChild("Close"))
    T.NotMain(win)   -- a side window, not a main window (One window at a time)
    T.TitleIcons(win, win:GetNamedChild("Close"))   -- the other Fury addons' icons in the title bar, like every Fury window
    T.Resizable(win, { minW = WIDTH, minH = MIN_H, sides = "height", save = SaveSpot, moved = SaveSpot })

    list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysQualityOfLifeLeadRow", ROW_H, SetupRow)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")

    MakeHeads()
    FillShow()
    search = T.SearchBox("FurysQualityOfLifeLeadsSearch", win, 250, GetString(SI_LIBFURY_W_SEARCH), function() QOL.RefreshLeads() end,
        GetString(SI_FURYSQUALITYOFLIFE_TYPE_PART_OF_A_LEAD_ZONE))
    search:SetAnchor(TOPRIGHT, win, TOPRIGHT, -16, 98)
    for name, field in pairs(BOXES) do
        local box = win:GetNamedChild(name)
        ZO_CheckButton_SetCheckState(box, S()[field] == true)
        ZO_CheckButton_SetToggleFunction(box, function(_, checked) S()[field] = checked; QOL.RefreshLeads() end)
    end
    T.Tip(win:GetNamedChild("Obvious"), GetString(SI_FURYSQUALITYOFLIFE_HIDES_EVERY_TREASURE_LEAD_THE_ONES))
    T.Tip(win:GetNamedChild("Lore"), GetString(SI_FURYSQUALITYOFLIFE_HIDES_LEADS_WHOSE_CODEX_IS_COMPLETE))
    T.Tip(win:GetNamedChild("Once"), GetString(SI_FURYSQUALITYOFLIFE_HIDES_LEADS_THAT_CAN_T_DROP))
    T.SkinAll(win)
    T.Restyle(win, WINDOW_STYLES)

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
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_THE_LEADS_WINDOW_IS_TURNED_OFF))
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
