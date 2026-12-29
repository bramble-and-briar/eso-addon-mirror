local ME = AllinOne
local MT = ME.Meter
local Shared = MT.share

--------------------------------------------------
-- Fights
--------------------------------------------------
function MT:StartFight()
    Shared.endToken = Shared.endToken + 1
    Shared.fight.active  = true
    Shared.fight.hit     = false
    Shared.fight.start   = Shared.Now()
    Shared.fight.last    = nil
    Shared.fight.damage  = 0
    Shared.fight.healing = 0
    Shared.fight.raw     = 0
    Shared.fight.group   = 0
    Shared.fight.enemies = {}
    Shared.fight.pending = {}
    self:UpdateVisibility()
end

function MT:Summary(info)
    local parts = {}
    if Shared.fight.damage > 0 then
        local share = Shared.ShareText(info.share)
        parts[#parts + 1] = Shared.Short(info.dps) .. " DPS (" .. Shared.Short(Shared.fight.damage) .. " damage" .. (share ~= "" and (", " .. zo_round(info.share) .. "% of group") or "") .. ")"
    end
    if Shared.fight.raw > 0 then
        parts[#parts + 1] = Shared.Short(info.hps) .. " HPS (" .. Shared.Short(info.raw) .. " raw)"
    end
    if #parts == 0 then return end
    ME:Chat(ME:ChatPrefix(Shared.CHAT_TAG) .. "Fight " .. Shared.Clock(info.seconds) .. " · " .. table.concat(parts, " · "))
end

function MT:EndFight()
    if not Shared.fight.active then return end
    Shared.endToken = Shared.endToken + 1
    Shared.fight.active = false
    if Shared.fight.hit then
        Shared.snapshot = Shared.LiveInfo(true)
        if Shared.SV().meterSummary then self:Summary(Shared.snapshot) end
        self:StartLinger()
    elseif Shared.lingering then
        self:LingerFor(Shared.lingerUntil - Shared.Now())
    end
    self:Render()
    self:UpdateVisibility()
end

local function BossInProgress()
    local total, max = 0, 0
    for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local tag = "boss" .. i
        if DoesUnitExist(tag) and not IsUnitDead(tag) then
            local current, maximum = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
            total = total + (current or 0)
            max = max + (maximum or 0)
        end
    end
    return total > 0 and total < max
end

local function GroupStillFighting()
    if not IsUnitGrouped("player") then return false end
    if IsPlayerInAvAWorld() or IsActiveWorldBattleground() then return false end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") and IsUnitOnline(tag) and IsUnitInCombat(tag) then
            return true
        end
    end
    return false
end

local function ShouldEnd()
    if IsUnitInCombat("player") then return false end
    if GroupStillFighting() then return false end
    if IsUnitDeadOrReincarnating("player") and Shared.fight.last and Shared.Now() - Shared.fight.last < Shared.DEAD_HOLD_MS then return false end
    if BossInProgress() then return false end
    return true
end

function MT:ForgetFight()
    Shared.snapshot = nil
    self:StopLinger()
    self:UpdateVisibility()
end

function MT:CheckPlace()
    local zoneIndex = GetUnitZoneIndex("player")
    local zone = zoneIndex and GetZoneId(zoneIndex) or Shared.zone
    local grouped = IsUnitGrouped("player")
    local newZone = Shared.zone ~= nil and Shared.zone ~= zone
    local joined = Shared.grouped == false and grouped
    local left = Shared.grouped == true and not grouped
    Shared.zone, Shared.grouped = zone, grouped
    if not (newZone or joined or left) or IsUnitInCombat("player") then return end
    if left and not newZone and Shared.lingering then return end
    if newZone or joined then self:EndFight() end
    self:ForgetFight()
end

function MT:WaitAndMaybeEnd()
    Shared.endToken = Shared.endToken + 1
    local token = Shared.endToken
    local function Check()
        if token ~= Shared.endToken or not Shared.fight.active then return end
        if ShouldEnd() then
            MT:EndFight()
        elseif not IsUnitInCombat("player") then
            zo_callLater(Check, Shared.END_RETRY_MS)
        end
    end
    zo_callLater(Check, Shared.END_CHECK_MS)
end

local function MarkEnemy(unitId)
    local fight = Shared.fight
    if not unitId or unitId == 0 or fight.enemies[unitId] then return end
    fight.enemies[unitId] = true
    local waiting = fight.pending[unitId]
    if waiting then
        fight.group = fight.group + waiting
        fight.pending[unitId] = nil
    end
end

local function OnCombatEvent(_, result, isError, _, _, _, _, sourceType, _, targetType, hitValue, _, _, _, _, targetUnitId, _, overflow)
    hitValue = hitValue or 0
    overflow = overflow or 0
    if isError or hitValue + overflow <= 0 then return end
    if not Shared.OWN_UNITS[sourceType] then return end
    local damage = Shared.DAMAGE_RESULTS[result]
    local heal = Shared.HEAL_RESULTS[result]
    if not (damage or heal) then return end
    if damage and Shared.OWN_UNITS[targetType] then return end
    if not Shared.fight.active then
        if not IsUnitInCombat("player") then return end
        MT:StartFight()
    end
    Shared.fight.last = Shared.Now()
    if damage then
        Shared.fight.damage = Shared.fight.damage + hitValue
        MarkEnemy(targetUnitId)
    else
        Shared.fight.healing = Shared.fight.healing + hitValue
        Shared.fight.raw = Shared.fight.raw + hitValue + overflow
    end
    if not Shared.fight.hit then
        Shared.fight.hit = true
        MT:StopLinger()
        MT:Render()
        MT:UpdateVisibility()
    end
end

local function OnGroupCombat(_, result, isError, _, _, _, _, sourceType, _, targetType, hitValue, _, _, _, _, targetUnitId)
    local fight = Shared.fight
    if isError or not fight.active or not Shared.DAMAGE_RESULTS[result] then return end
    hitValue = hitValue or 0
    if hitValue <= 0 or not targetUnitId or targetUnitId == 0 then return end
    if Shared.OWN_UNITS[sourceType] or Shared.OWN_UNITS[targetType] or targetType == COMBAT_UNIT_TYPE_GROUP then return end
    if fight.enemies[targetUnitId] then
        fight.group = fight.group + hitValue
    else
        fight.pending[targetUnitId] = (fight.pending[targetUnitId] or 0) + hitValue
    end
end

local function OnCombatState(_, inCombat)
    if inCombat then
        if Shared.fight.active then
            Shared.endToken = Shared.endToken + 1
        else
            MT:StartFight()
        end
    else
        MT:WaitAndMaybeEnd()
    end
end

function MT:UpdateListening()
    local listen = Shared.SV().meterShow == true
    if listen == Shared.listening then return end
    Shared.listening = listen
    local units = { player = COMBAT_UNIT_TYPE_PLAYER, pet = COMBAT_UNIT_TYPE_PLAYER_PET, companion = COMBAT_UNIT_TYPE_PLAYER_COMPANION }
    if listen then
        for key, unitType in pairs(units) do
            local name = Shared.EVENT_NAME .. "Combat" .. key
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnCombatEvent)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, unitType,
                REGISTER_FILTER_IS_ERROR, false)
        end
        EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "State", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
        if IsUnitInCombat("player") and not Shared.fight.active then self:StartFight() end
        for _, groupEvent in ipairs({ EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_GROUP_UPDATE }) do
            EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "Group" .. groupEvent, groupEvent, function()
                MT:CheckPlace()
                MT:UpdateGroupListening()
            end)
        end
        self:UpdateGroupListening()
    else
        for key in pairs(units) do
            EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "Combat" .. key, EVENT_COMBAT_EVENT)
        end
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "State", EVENT_PLAYER_COMBAT_STATE)
        Shared.fight.active = false
        self:StopLinger()
        for _, groupEvent in ipairs({ EVENT_GROUP_MEMBER_JOINED, EVENT_GROUP_MEMBER_LEFT, EVENT_GROUP_UPDATE }) do
            EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "Group" .. groupEvent, groupEvent)
        end
        self:UpdateGroupListening()
    end
end

function MT:UpdateGroupListening()
    local want = Shared.listening and Shared.SV().meterShare == true and IsUnitGrouped("player") and not Shared.InPvP()
    if want == self.groupListening then return end
    self.groupListening = want
    local index = 0
    for result in pairs(Shared.DAMAGE_RESULTS) do
        index = index + 1
        local name = Shared.EVENT_NAME .. "CombatGroup" .. index
        if want then
            EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, OnGroupCombat)
            EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_IS_ERROR, false)
        else
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_COMBAT_EVENT)
        end
    end
end
