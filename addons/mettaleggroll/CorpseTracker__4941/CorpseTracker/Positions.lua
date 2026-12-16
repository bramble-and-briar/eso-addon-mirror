-- Keep a short-lived position cache for own corpses. Only /crpst test
-- enables the independent diagnostic samples and slot transitions.
local CT = CorpseTracker
local P = {live={},recent={},fixed={}}
CT.Positions = P
local Now, GetSlotBoundId = GetFrameTimeSeconds, GetSlotBoundId
local TargetFailed, RangeFailed = ActionSlotHasTargetFailure, ActionSlotHasRangeFailure
local CostFailed, Usable = ActionSlotHasCostFailure, IsSlotUsable
local GetAbilityRadius, GetAbilityRange = GetAbilityRadius, GetAbilityRange
local DoesUnitExist, GetUnitWorldPosition = DoesUnitExist, GetUnitWorldPosition
local math, type, pairs, ipairs = math, type, pairs, ipairs
local function Finite(n)
    return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

-- A group effect can identify its target without reading that unit's position.
local function ReadPoint(tag)
    if not DoesUnitExist(tag) then return nil end
    local zone, x, y, z = GetUnitWorldPosition(tag)
    if not Finite(zone) or zone == 0 or not Finite(x) or not Finite(y) or not Finite(z) or
            (x == 0 and y == 0 and z == 0) then return nil end
    return {zone=zone, x=x, y=y, z=z}
end
-- One immutable player sample per timer callback, including unavailable results.
-- Event callbacks outside that update must always get a fresh point. Never reuse
-- the table on the next tick: samples and death records may still reference it.
local updateAt, sampled, playerPoint
function P:BeginUpdate()
    updateAt, sampled, playerPoint = Now(), false, nil
end
function P:EndUpdate()
    updateAt, sampled, playerPoint = nil, false, nil
end
function CT.ReadWorldPosition(tag)
    if tag == "player" then
        if updateAt == nil or updateAt ~= Now() then return ReadPoint(tag) end
        if not sampled then
            playerPoint, sampled = ReadPoint(tag), true
        end
        return playerPoint
    end
    if type(tag)=="string" and tag:match("^playerpet%d+$") then return ReadPoint(tag) end
end
local Position = CT.ReadWorldPosition
local function Distance(a,b)
    if not a or not b or a.zone ~= b.zone then return nil end
    local x,y,z = a.x-b.x, a.y-b.y, a.z-b.z
    return math.sqrt(x*x+y*y+z*z)/100
end

local function Append(data, key, row)
    local list = data[key]
    if #list >= data.limit then data[key.."Full"] = true; return end
    row.t = Now()
    list[#list+1] = row
end

function P:Reset()
    self.live, self.recent, self.fixed = {}, {}, {}
    self.lastSlots, self.nextRange = nil, 0
    if self.data then self.data.segment,self.logged = self.data.segment + 1,{} end
end
function P:Start(research)
    self.data = {format=1, segment=0, limit=4600, samples={}, slots={}, events={}}
    research.rangeTest = self.data
    self.map = { [115238]="harvest", [118623]="harvest", [118639]="harvest",
        [115926]="tether", [118070]="tether", [118122]="tether" }
    for _,v in ipairs(research.variants or {}) do
        if v.family=="harvest" or v.family=="tether" or v.family=="siphon" then
            self.map[v.ability] = v.family
        end
    end
    -- Starting a recording must preserve existing positions and active pets.
    self.data.segment,self.lastSlots,self.nextRange = 1,nil,0
    self.logged={}
end
function P:Stop()
    self.data, self.logged, self.lastSlots, self.map = nil,nil,nil,nil
end

-- Sample short-lived effect tags inside the callback, before the next 200 ms
-- update. A recently observed live pet is only a possible position at death.
local markers = { [143945]=true, [220102]=true, [227114]=true }
function P:Pet(tag, unit, ability, phase)
    if not Finite(unit) or unit <= 0 or type(tag)~="string" or
        not tag:match("^playerpet%d+$") then return end
    if phase == "faded" and self.live[tag] and self.live[tag] ~= unit then return end
    local p, now = Position(tag), Now()
    local marker = markers[ability] and phase == "gained"
    if p then
        local old = self.recent[unit]
        if marker or not old or not old.marker or now-old.at > 0.5 then
            self.recent[unit] = {point=p, at=now, marker=marker, phase=phase}
        end
    end
    if phase=="faded" or phase=="death" or marker then
        self.live[tag]=nil
    else self.live[tag]=unit end
    if self.data and phase ~= "updated" then
        local player = Position("player")
        Append(self.data,"events",{segment=self.data.segment,kind="pet",tag=tag,unit=unit,
            ability=ability,phase=phase,point=p,player=player,metres=Distance(p,player)})
    end
end
function P:Forget(tag)
    self.live[tag] = nil
end

-- Key by body identity rather than a reusable tag, and never move a frozen
-- estimate with a later summon. Keep the sample age for the offline review.
function P:Locate(body,now,readOnly)
    if not body or body.source=="enemy" then return nil end
    local found = self.fixed[body]
    if found then return found end
    local unit = body.unitId
    if not unit then return nil end
    local point = self.recent[unit]
    if not (point and point.marker) and math.abs(now-body.created) <= 0.5 then
        for tag,id in pairs(self.live) do
            if id == unit then
                local p = Position(tag)
                if p then point = {point=p, at=now, phase="bound"} end
                break
            end
        end
    end
    if point and math.abs(point.at-body.created) <= 0.5 then
        if readOnly then return point end
        if not body.position then body.position = point.point end
        self.fixed[body] = point
        return point
    end
end
function P:Spend(kind,unit,amount,sourceOverride)
    if not self.data then return end
    local body = unit and CT.ledger.units[unit]
    local point = self:Locate(body,Now(),true)
    local player = Position("player")
    Append(self.data,"events",{segment=self.data.segment,kind="spend",consumer=kind,
        unit=unit,amount=amount,source=sourceOverride or (body and body.source),player=player,
        point=point and point.point,metres=Distance(player,point and point.point)})
end

local function Metres(n)
    if Finite(n) and n > 0 then return n/100 end
end
-- Store slot transitions separately. Usability can change with cost or GCD
-- even when the target and range checks do not change.
function P:Slots(now)
    if not self.data or not self.map then return {} end
    local previous, active, changed = self.lastSlots, {}, false
    local refresh = now >= self.nextRange
    for slot=3,7 do
        local id = GetSlotBoundId(slot)
        local family = self.map[id] or (CT.IsSiphonApplication(id) and "siphon")
        local old = previous and previous[slot]
        if family then
            local row = {ability=id, family=family, targetFailure=TargetFailed(slot),
                rangeFailure=RangeFailed(slot),costFailure=CostFailed(slot),usable=Usable(slot)}
            if refresh or not old or old.ability ~= id then
                if GetAbilityRadius then row.radius = Metres(GetAbilityRadius(id,nil,"player")) end
                if GetAbilityRange then
                    local _,max = GetAbilityRange(id,nil,"player")
                    row.range = Metres(max)
                end
            else row.range,row.radius = old.range,old.radius end
            active[slot] = row
            if not old or old.ability~=id or old.targetFailure~=row.targetFailure or
                old.rangeFailure~=row.rangeFailure or old.costFailure~=row.costFailure or
                old.usable~=row.usable or old.range~=row.range or old.radius~=row.radius then
                changed=true
            end
        elseif old then changed=true end
    end
    if refresh then
        self.siphon,self.siphonId = CT.ReadSkillRange("siphon")
        self.nextRange = now + 2
    end
    if not previous or changed then
        Append(self.data,"slots",{segment=self.data.segment,active=active})
        self.lastSlots=active
    end
    return active
end

-- Refresh pet positions even when diagnostics are off. Do not retain player
-- movement or write any samples to SavedVariables outside a recording.
function P:Update(now)
    for tag,id in pairs(self.live) do
        if not DoesUnitExist(tag) then self.live[tag]=nil
        elseif not CT.ledger.units[id] then
            local p=Position(tag)
            if p then self.recent[id]={point=p,at=now,phase="lastLive"} end
        end
    end
    for id,sample in pairs(self.recent) do
        if now-sample.at>0.5 then self.recent[id]=nil end
    end
    for body in pairs(self.fixed) do
        if now>=body.expires or body.exactConsumed then
            self.fixed[body]=nil
            if self.logged then self.logged[body]=nil end
        end
    end
    for _,body in pairs(CT.ledger.entries) do
        if not body.exactConsumed and body.unitId and not body.position and now-body.created <= 0.5 then
            self:Locate(body,now)
        end
    end
end

function P:Sample(count)
    if not self.data then return end
    local now = Now()
    local active = self:Slots(now)
    local player = Position("player")
    local selected = CT.GetSourceSelection()
    local radius
    for _,slot in pairs(active) do
        if slot.family=="harvest" then radius=slot.radius; break end
    end
    local sample={segment=self.data.segment,player=player,total=count.total,enemyCandidates=0,
        slotState=#self.data.slots,siphonRange=self.siphon,siphonAbility=self.siphonId,
        nearbyRadius=radius or 12,referenceRadius=not radius,
        armor=count.virtual or 0,promise=count.promise or 0,bodies={},
        nearby=0,unknown=0}
    CT.CaptureHud(sample, count)
    if self.siphon then sample.inRange=0 end
    for _,body in ipairs(CT.ledger.bodies) do
        local found=self:Locate(body,now,true)
        local distance=Distance(player,found and found.point)
        local included=CT.SourceSelected(body,selected)
        -- Mob IDs already have their own death log. Do not copy entire packs
        -- into every 200 ms sample, or assume a missing position is nearby.
        if body.source=="enemy" then
            if included then sample.enemyCandidates=sample.enemyCandidates+1 end
        elseif #sample.bodies<16 then
            sample.bodies[#sample.bodies+1]={id=body.id,source=body.source,unit=body.unitId,
                selected=included,metres=distance}
        else sample.bodyDetailsLimited=true end
        if found and not self.logged[body] then
            Append(self.data,"events",{segment=self.data.segment,kind="position",id=body.id,
                unit=body.unitId,source=body.source,point=found.point,measuredAt=found.at,
                created=body.created,phase=found.phase})
            self.logged[body]=true
        end
        if included then
            if distance then
                if distance<=sample.nearbyRadius then sample.nearby=sample.nearby+1 end
                if self.siphon and distance<=self.siphon then sample.inRange=sample.inRange+1 end
            else sample.unknown=sample.unknown+1 end
        end
    end
    Append(self.data,"samples",sample)
end
