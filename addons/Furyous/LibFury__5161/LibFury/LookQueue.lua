-- Putting a saved look back on: collectibles (costume, hat, mount, pet...) and skill styles, one at a time, because
-- the game takes one at a time and refuses all of them in a fight or while you talk to someone.
--   Used by the addons that keep a look with a build. Each has its own queue and its own words.

local L = LibFury

local Look = {}
L.Look = Look

local PLAYER = GAMEPLAY_ACTOR_CATEGORY_PLAYER
local PET, MOUNT = COLLECTIBLE_CATEGORY_TYPE_VANITY_PET, COLLECTIBLE_CATEGORY_TYPE_MOUNT
local WAIT_MS = 3000         -- how long one collectible may take
local GAP_MS = 250           -- pause between two
local BUSY_MS = 1000         -- in a fight, at an interaction or on cooldown: look again
local LATE_MS = 5000         -- a refusal can still come this long after the last one

local function Data(id) return ZO_COLLECTIBLE_DATA_MANAGER:GetCollectibleDataById(id) end

-- The title you wear by name, "" for none.
function Look.Title()
    local index = GetCurrentTitleIndex()
    if index == nil or index == 0 then return "" end
    return GetTitle(index)
end

function Look.PickTitle(title)
    if title == "" then
        SelectTitle(nil)
        return
    end
    for i = 1, GetNumTitles() do
        if GetTitle(i) == title then
            SelectTitle(i)
            return
        end
    end
end

-- In a house (and in Cyrodiil) the game hides your pet, and GetActiveCollectibleByType then answers "none". It still
-- counts as out: each one you own is asked the way the Collections window does. 0 = none.
function Look.ActiveHidden(kindType)
    for _, data in ZO_COLLECTIBLE_DATA_MANAGER:CollectibleIterator({ function(d)
        return d:IsCategoryType(kindType) and d:IsUnlocked() and d:IsActive(PLAYER)
    end }) do
        return data:GetId()
    end
    return 0
end

-- step = { type = kind of collectible, id = 0 for none } or { style = skill progression id, id = 0 for none }
local function IsDone(step)
    if step.style then
        return (GetActiveProgressionSkillAbilityFxOverrideCollectibleId(step.style)) == step.id
    end
    -- A pet the game hides still counts as out: using it again would put it away
    if step.id ~= 0 and IsCollectibleActive(step.id, PLAYER) then return true end
    return (GetActiveCollectibleByType(step.type, PLAYER)) == step.id
end

local Queue = ZO_Object:Subclass()

-- words: functions that say what was asked for last, so a refusal can name it: OffStyle(name), OffPet(name),
--   OffKind(type), Style(id), Item(id). tell: Refused(what), Done(how many went back on), CantUse(id), and if
--   wanted Blocked(step) and RandomBlocked(name).
function Look.Queue(name, words, tell)
    local q = Queue:New()
    q.stepName, q.watchName, q.words, q.tell = name .. "LookStep", name .. "LookWatch", words, tell
    q.list, q.done = {}, 0
    return q
end

function Queue:Add(step) self.list[#self.list + 1] = step end

-- True while something is still going back on.
function Queue:Busy() return self.current ~= nil or #self.list > 0 end

function Queue:StopWatch()
    EVENT_MANAGER:UnregisterForUpdate(self.watchName)
    EVENT_MANAGER:UnregisterForEvent(self.watchName, EVENT_COLLECTIBLE_USE_RESULT)
    self.what = nil
end

-- Drops what is left of an older look (it waits while you are in a fight or at the armory).
function Queue:Stop()
    self.list, self.current, self.random, self.done = {}, nil, nil, 0
    EVENT_MANAGER:UnregisterForUpdate(self.stepName)
    EVENT_MANAGER:UnregisterForEvent(self.stepName, EVENT_COLLECTIBLE_UPDATED)
    self:StopWatch()
end

function Queue:Later(ms)
    EVENT_MANAGER:UnregisterForUpdate(self.stepName)
    EVENT_MANAGER:RegisterForUpdate(self.stepName, ms, function()
        EVENT_MANAGER:UnregisterForUpdate(self.stepName)
        self:Next()
    end)
end

-- The random mount setting, only when the game would take it ("favorites" needs a favorite mount).
function Queue:SetRandom()
    local random = self.random
    if random == nil or GetRandomMountType(PLAYER) == random then return end
    local data = ZO_RandomMountCollectibleData:New(random)
    if random ~= RANDOM_MOUNT_TYPE_NONE and data:IsBlocked(PLAYER) then
        if self.tell.RandomBlocked then self.tell.RandomBlocked(data:GetName()) end
        self.random = nil   -- not tried again at the end
        return
    end
    self.what = GetString(SI_LIBFURY_W_THE_RANDOM_MOUNT_SETTING)
    SetRandomMountType(random, PLAYER)
end

-- Starts on what was added. random = the random mount setting to put back, or nil.
function Queue:Start(random)
    self:StopWatch()
    EVENT_MANAGER:RegisterForEvent(self.watchName, EVENT_COLLECTIBLE_USE_RESULT, function(_, result)
        if result ~= COLLECTIBLE_USAGE_BLOCK_REASON_NOT_BLOCKED then self.tell.Refused(self.what) end
    end)
    if random ~= nil then self.random = random end   -- nil: one that still waits is kept
    self:SetRandom()
    EVENT_MANAGER:RegisterForEvent(self.stepName, EVENT_COLLECTIBLE_UPDATED, function()
        if self.current and IsDone(self.current) then self:Later(GAP_MS) end
    end)
    self.current = nil
    self:Later(GAP_MS)
end

function Queue:Finish()
    EVENT_MANAGER:UnregisterForEvent(self.stepName, EVENT_COLLECTIBLE_UPDATED)
    -- using one mount can switch random mounts off, so that setting goes back last
    self:SetRandom()
    self.random = nil
    local done = self.done
    self.done = 0
    self.tell.Done(done)
    EVENT_MANAGER:UnregisterForUpdate(self.watchName)
    EVENT_MANAGER:RegisterForUpdate(self.watchName, LATE_MS, function() self:StopWatch() end)
end

function Queue:Next()
    if self.current then
        -- the last one went through, or its time ran out
        if IsDone(self.current) then self.done = self.done + 1 end
        self.current = nil
    end
    if IsUnitInCombat("player") or GetInteractionType() ~= INTERACTION_NONE then
        self:Later(BUSY_MS)
        return
    end
    local step = table.remove(self.list, 1)
    while step and IsDone(step) do step = table.remove(self.list, 1) end
    if not step then
        self:Finish()
        return
    end
    local wait = step.id == 0 and self:TakeOff(step) or step.id ~= 0 and self:PutOn(step)
    if wait then
        self:Later(wait)
        return
    end
    self.current = step
    self:Later(WAIT_MS)
end

-- Both answer how long to wait before the next one when nothing was done, or nil when the game was asked.
local function CanUse(data) return data and not data:IsBlocked(PLAYER) and data:IsUsable(PLAYER) end

function Queue:TakeOff(step)
    if step.style then
        -- using the style that is on takes it off, as the game's own window does
        local data = Data(GetActiveProgressionSkillAbilityFxOverrideCollectibleId(step.style))
        if not CanUse(data) then return GAP_MS end
        self.what = self.words.OffStyle(data:GetFormattedName())
        data:Use(PLAYER)
    elseif step.type == MOUNT then
        return GAP_MS   -- a mount stays: there is no "no mount"
    elseif step.type == PET then
        -- a pet is put away by using the one that is out
        local data = Data(GetActiveCollectibleByType(PET, PLAYER))
        if not CanUse(data) then return GAP_MS end
        self.what = self.words.OffPet(data:GetFormattedName())
        data:Use(PLAYER)
    else
        self.what = self.words.OffKind(step.type)
        SetCollectibleCategoryTypeToDefault(step.type, PLAYER)
    end
end

function Queue:PutOn(step)
    local data = Data(step.id)
    if not data or not data:IsUnlocked() then return GAP_MS end   -- no longer owned
    if data:IsBlocked(PLAYER) then
        if self.tell.Blocked then self.tell.Blocked(step) end
        return GAP_MS
    end
    if (data:GetCooldownAndDurationMs()) > 0 then
        table.insert(self.list, 1, step)
        return BUSY_MS
    end
    if not data:IsUsable(PLAYER) then
        self.tell.CantUse(step.id)
        return GAP_MS
    end
    self.what = step.style and self.words.Style(step.id) or self.words.Item(step.id)
    data:Use(PLAYER)
end
