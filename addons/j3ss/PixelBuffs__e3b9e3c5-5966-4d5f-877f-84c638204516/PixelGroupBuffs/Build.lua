-- Knows which sets and skills you have on, so panels can follow your build.
-- Works for any change of gear: by hand, with the Armory, or another add-on.
local PGB = PixelGroupBuffs
local Build = { sets = {}, names = {}, texts = {} }
PGB.Build = Build

local EVENT_NAME = "PixelGroupBuffs_Build"
local SETTLE_SECONDS = 0.5 -- the Armory changes many slots; wait until it is done
local BODY = { EQUIP_SLOT_HEAD, EQUIP_SLOT_NECK, EQUIP_SLOT_CHEST, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_HAND, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 }
local FRONT = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
local BACK = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF }

-- Plain lower case text without colour codes.
local function Plain(text)
    text = (text or ""):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^.*$", "")
    return zo_strlower(text)
end

-- Counts both weapon bars, so swapping bars never hides a panel.
function Build:ScanSets()
    local found = {}
    local function Count(slots, part)
        for _, slot in ipairs(slots) do
            local link = GetItemLink(BAG_WORN, slot)
            if link and link ~= "" then
                local hasSet, name, bonuses, _, _, id = GetItemLinkSetInfo(link, true)
                if hasSet then
                    local plainId = GetItemSetUnperfectedSetId(id)
                    if plainId and plainId > 0 then id = plainId end -- perfected pieces count together
                    local set = found[id] or { name = name, link = link, bonuses = bonuses, body = 0, front = 0, back = 0 }
                    found[id] = set
                    set[part] = set[part] + (GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1)
                end
            end
        end
    end
    Count(BODY, "body")
    Count(FRONT, "front")
    Count(BACK, "back")

    for id, set in pairs(found) do
        local pieces, most, text = set.body + math.max(set.front, set.back), 0, {}
        for i = 1, set.bonuses do
            local required, description = GetItemLinkSetBonusInfo(set.link, true, i)
            most = math.max(most, required)
            if pieces >= required then text[#text + 1] = description end
        end
        if most > 0 and pieces >= most then
            self.sets[id] = set.name
            self.names[#self.names + 1] = { label = set.name, text = Plain(set.name) }
        end
        if #text > 0 then
            self.texts[#self.texts + 1] = { label = set.name, text = Plain(table.concat(text, " ")) }
        end
    end
end

function Build:ScanSkills()
    local first, last = GetAssignableAbilityBarStartAndEndSlots()
    for _, bar in ipairs({ HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }) do
        for slot = first, last do
            local kind, id = GetSlotType(slot, bar), GetSlotBoundId(slot, bar)
            if kind == ACTION_TYPE_CRAFTED_ABILITY then id = GetAbilityIdForCraftedAbilityId(id)
            elseif kind ~= ACTION_TYPE_ABILITY then id = 0 end
            if id and id > 0 then
                local name = zo_strformat("<<1>>", GetAbilityName(id))
                self.names[#self.names + 1] = { label = name, text = Plain(name) }
                self.texts[#self.texts + 1] = { label = name, text = Plain(GetAbilityDescription(id)) }
            end
        end
    end
end

function Build:Scan()
    self.sets, self.names, self.texts = {}, {}, {}
    self:ScanSets()
    self:ScanSkills()
end

local function Find(list, wanted)
    for _, item in ipairs(list) do
        if item.text:find(wanted, 1, true) then return item.label end
    end
end

-- The set or skill in your build that gives this buff, or nil.
function Build:SourceOf(buff)
    local inText = buff.key:find("^maj_") or buff.key:find("^min_") or buff.key:find("^id") or buff.key == "empower"
    for _, id in ipairs(buff.ids) do
        local wanted = Plain(GetAbilityName(id))
        if wanted ~= "" then
            local source = Find(self.names, wanted) or (inText and Find(self.texts, wanted))
            if source then return source end
        end
    end
end

function Build:Allows(cfg, buff)
    if cfg.build == "auto" then return self:SourceOf(buff) ~= nil end
    if cfg.build == "gear" then
        for _, id in ipairs(cfg.gear) do
            if not self.sets[id] then return false end
        end
    end
    return true
end

-- The full sets worn right now, to remember for a panel.
function Build:CurrentGear()
    local ids = {}
    for id in pairs(self.sets) do ids[#ids + 1] = id end
    table.sort(ids)
    return ids
end

-- Looks again shortly after the last change.
function Build:Update(now)
    if self.changed then self.changed, self.scanAt = false, now + SETTLE_SECONDS end
    if self.scanAt and now >= self.scanAt then
        self.scanAt = nil
        self:Scan()
        PGB.Panels:Refresh()
    end
end

function Build:Start()
    local function Changed() self.changed = true end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, Changed)
    EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    for _, event in ipairs({ EVENT_ARMORY_BUILD_RESTORE_RESPONSE, EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED,
        EVENT_HOTBAR_SLOT_UPDATED, EVENT_PLAYER_ACTIVATED }) do
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, event, Changed)
    end
    self:Scan()
end
