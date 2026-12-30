-- The same selection clock is used by live focus sampling and by offline replay.
-- Only the current ID (0 means none) and its observed selection time are durable.
IntelligentESOQuests = {}
local Focus = IntelligentESOQuests
Focus.__index = Focus
local data = IntelligentESORuleData

function Focus.new(saved)
    return setmetatable({saved = saved or {}}, Focus)
end

local function validId(id)
    return type(id) == "number" and id > 0 and id % 1 == 0 and id <= 9007199254740991
end

function Focus:observe(sample, wall, baseline)
    local old = self.id
    local quest = sample.status == "assisted" and sample.quest or nil
    local id = quest and validId(quest.id) and quest.id or nil
    if sample.status == "none" then id = 0 end
    self.id, self.quest, self.changed = id, quest, false
    if not id then return end -- unresolved slots cannot refresh or license a selection
    local saved = self.saved
    self.changed = not baseline and old ~= nil and old ~= id and id > 0
    if id == 0 then
        saved.selectedAt = nil
    elseif sample.observedAt ~= nil or sample.selectedAt ~= nil then
        -- A stamped sample is authoritative even if its selection age is unknown.
        saved.selectedAt = sample.selectedAt
    elseif self.changed then
        saved.selectedAt = wall
    elseif saved.id ~= id then
        saved.selectedAt = nil
    end
    saved.id = id
end

function Focus:relevance(wall)
    local selected = self.saved.selectedAt
    if not self.id or self.id == 0 or type(selected) ~= "number"
        or selected < 0 or selected > wall then return nil end
    return math.max(0, 1 - (wall - selected) / data.rules.world.questLifetimeSeconds)
end

function Focus:fill(slots, wall)
    local ids = data.ids
    if self.id == 0 then
        for _, key in ipairs({"id", "category", "isZoneStory", "relevance"}) do
            slots[ids["world.focusQuest." .. key]] = {"absent"}
        end
    elseif self.id then
        slots[ids["world.focusQuest.id"]] = {"known", self.id}
        local kind = data.enums.questCategory[self.quest.category]
        if kind and kind > 0 then slots[ids["world.focusQuest.category"]] = {"known", kind} end
        if type(self.quest.isZoneStory) == "boolean" then
            slots[ids["world.focusQuest.isZoneStory"]] = {"known", self.quest.isZoneStory}
        end
        local relevance = self:relevance(wall)
        if relevance then slots[ids["world.focusQuest.relevance"]] = {"known", relevance} end
    end
end

-- Freeze this event's own quest. A crafting update must never borrow the
-- currently assisted guild quest or advance the selection clock.
function Focus.eventFacts(quest, now)
    local facts = {["subject.witness.quest"] = true, ["subject.quest.age"] = now}
    if quest then
        if validId(quest.id) then facts["subject.quest.id"] = quest.id end
        facts["subject.quest.category"] = data.enums.questCategory[quest.category]
        if type(quest.isZoneStory) == "boolean" then
            facts["subject.quest.isZoneStory"] = quest.isZoneStory
        end
    end
    return facts
end
