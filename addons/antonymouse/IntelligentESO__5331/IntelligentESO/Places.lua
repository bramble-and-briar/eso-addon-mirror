-- Per-character, per-speaker combat locations. Only the companion records
-- below are durable. A pending reaction is bound to a transient visit token.
IntelligentESOPlaces = {}
local Places = IntelligentESOPlaces
Places.__index = Places
local data = IntelligentESORuleData
local cfg = data.rules.places
local attitudes = data.enums.placeAttitude

function Places.new(companions)
    return setmetatable({companions=companions or {}}, Places)
end

local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end

local function valid(loc)
    return type(loc)=="table" and finite(loc.zoneId) and loc.zoneId>0
        and type(loc.wholeZone)=="boolean" and (loc.wholeZone or
        (finite(loc.x) and finite(loc.y) and finite(loc.z) and
         (loc.x~=0 or loc.y~=0 or loc.z~=0)))
end

-- All three raw axes use the same units. Never compare coordinates across
-- zone IDs. A dungeon or distinct child zone has one record for the zone.
local function distance(p, loc)
    if p.zoneId~=loc.zoneId or p.wholeZone~=loc.wholeZone then return math.huge end
    if loc.wholeZone then return 0 end
    local dx,dy,dz = p.x-loc.x, p.y-loc.y, p.z-loc.z
    return math.sqrt(dx*dx+dy*dy+dz*dz)/cfg.unitsPerMeter
end

local function nearest(records, loc, wall)
    local best, meters
    for _, p in ipairs(records) do
        local d = distance(p, loc)
        -- Only a location observation may start the outside clock. A reload,
        -- missing fix or companion change is never itself an exit or entry.
        if wall then
            if p.outsideSince and wall-p.outsideSince>=cfg.outsideSeconds then p.ready=true end
            if d>cfg.nearMeters then
                p.outsideSince=math.min(p.outsideSince or wall, wall)
            else
                p.outsideSince=nil
            end
        end
        if d<=cfg.nearMeters and (not best or d<meters or (d==meters and p.id<best.id)) then
            best, meters = p, d
        end
    end
    return best, meters
end

function Places.attitude(p)
    local familiar = p.visits>=cfg.familiarVisits
    if p.averageDifficulty>=cfg.difficultAverage then
        return familiar and attitudes.respectful or attitudes.apprehensive
    elseif p.maximumDifficulty>=cfg.difficultMaximum then
        return familiar and attitudes.watchful or attitudes.cautious
    end
    return familiar and attitudes.familiar or attitudes.relaxed
end

local function enter(p, wall)
    if not p.ready then return false end
    p.visits, p.lastVisit, p.ready = p.visits+1, wall, nil
    return true
end

-- Observe only the nearest record. Crossing the near ring can prompt a
-- remark about a previous visit, but only the inner boundary adds a visit.
function Places:observe(id, loc, wall)
    local previous = self.current
    self.current = nil
    local owner = self.companions[id]
    if not owner or not owner.places or not valid(loc) then return end
    local p, meters = nearest(owner.places, loc, wall)
    if not p then return end
    local inside = meters<=cfg.insideMeters
    local entered = inside and enter(p,wall)
    local visit = p.visits + (p.ready and 1 or 0)
    if previous and previous.place==p and previous.visit==visit and previous.inside==inside then
        self.current = previous
        return
    end
    local token = {records=owner.places, place=p, visit=visit, inside=inside, distance=meters}
    self.current = token
    if p.mentionedVisit==visit or (not entered and not (p.ready and not inside)) then return end
    return token, {
        ["subject.place.inside"]=inside,
        ["subject.place.visits"]=p.visits,
        ["subject.place.fights"]=p.fights,
        ["subject.place.averageDifficulty"]=p.averageDifficulty,
        ["subject.place.maximumDifficulty"]=p.maximumDifficulty,
        ["subject.place.wholeZone"]=p.wholeZone,
        ["subject.place.attitude"]=Places.attitude(p),
    }
end

function Places:valid(token, position, delivered)
    if not token or token~=self.current or (not delivered and token.place.mentionedVisit==token.visit) then return false end
    if position then
        local loc = position()
        if not valid(loc) then return false end
        local p, meters = nearest(token.records,loc)
        return p==token.place and (meters<=cfg.insideMeters)==token.inside
    end
    return true
end

-- A read-only inspection for the current companion. Never advance a visit
-- from a diagnostic command.
function Places.describe(owner, loc)
    local records = owner and owner.places or {}
    local prefix = string.format("%d remembered places", #records)
    if not valid(loc) then return prefix .. ". Position unavailable." end
    local p, meters = nearest(records,loc)
    local kind = loc.wholeZone and "whole zone" or "outdoors"
    prefix = string.format("%s. Zone %d (%s)",prefix,loc.zoneId,kind)
    if not p then return prefix .. ". No match nearby." end
    local attitude = Places.attitude(p)
    for name, value in pairs(attitudes) do
        if value==attitude then attitude=name; break end
    end
    local where = loc.wholeZone and "inside" or string.format("%.1f m",meters)
    return string.format("%s. #%d %s, %d visits, %d fights, avg %.3f, max %.3f, %s.",
        prefix,p.id,where,p.visits,p.fights,p.averageDifficulty,p.maximumDifficulty,attitude)
end

function Places:mention(token, wall)
    token.place.mentionedVisit, token.place.lastMention = token.visit, wall
end

-- The caller supplies the final exit sample, even if the player moved
-- during the late-death grace period. Only finalized, witnessed fights count.
function Places:fight(id, loc, wall, score)
    if not id or id<=0 or not valid(loc) or not finite(score) or score<0 or score>1 then return end
    local owner = self.companions[id] or {}
    self.companions[id] = owner
    local records = owner.places or {}
    owner.places = records
    local p, meters = nearest(records,loc)
    if not p or meters>cfg.insideMeters then
        if #records>=cfg.capacity then
            local oldest = 1
            for i=2,#records do
                if records[i].lastVisit<records[oldest].lastVisit then oldest=i end
            end
            table.remove(records,oldest)
        end
        owner.nextPlaceId = (owner.nextPlaceId or 0)+1
        p = {id=owner.nextPlaceId, zoneId=loc.zoneId, wholeZone=loc.wholeZone,
            x=loc.x, y=loc.y, z=loc.z, firstVisit=wall, lastVisit=wall, visits=1,
            fights=0, averageDifficulty=0, maximumDifficulty=0}
        records[#records+1] = p
    end
    p.fights = p.fights+1
    p.averageDifficulty = p.averageDifficulty+(score-p.averageDifficulty)/p.fights
    p.maximumDifficulty = math.max(p.maximumDifficulty,score)
    return p
end
