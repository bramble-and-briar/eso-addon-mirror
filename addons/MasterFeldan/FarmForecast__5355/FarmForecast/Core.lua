-- Pure Lua session model. No ESO API dependencies, suitable for offline tests.
FarmForecast = FarmForecast or {}
local F = FarmForecast
F.name, F.version = "FarmForecast", "0.9.21-alpha"
F.POTENT, F.FORTIFIED = 56863, 56862
F.names = { [F.POTENT] = "Potent Nirncrux", [F.FORTIFIED] = "Fortified Nirncrux" }
F.Core = {}
local C = F.Core

-- Always prefer an actual ESO account display name. A character name is
-- shown only when no account identity was recorded; never fabricate an @name.
function C.AccountName(value)
    if type(value)~="string" or not value:match("^@[^%s%c|]+$") then return nil end
    return value
end
function C.CharacterName(value)
    if type(value)~="string" or value:find("[%c|]") then return nil end
    local name=value:match("^%s*(.-)%s*$"):gsub("%^%a+$","")
    local lower=name:lower()
    if name=="" or name:sub(1,1)=="@" or lower=="unknown" or lower=="unknown account"
        or lower=="unknown player" or lower:match("^account:") or lower:match("^character:") then return nil end
    return name
end
function C.OwnAccount(s)
    return C.AccountName(F.accountName) or C.AccountName(s and s.account)
end
function C.MemberDisplayName(s,key,name)
    if key=="self" then return C.OwnAccount(s) or C.CharacterName(s and s.character) or "Unknown Account" end
    local member=s and s.members and s.members[key]
    local saved=member and member.name
    local known,stored=C.AccountName(name),C.AccountName(saved)
    local keyed=type(key)=="string" and C.AccountName(key:match("^account:(.+)$"))
    if keyed then
        if known and known:lower()==keyed:lower() then return known end
        if stored and stored:lower()==keyed:lower() then return stored end
        return keyed
    end
    -- v0.9.15 displayed some names as Unknown Account, but retained their
    -- normalized character identity in the key. Recover it as a last resort.
    return known or stored or C.CharacterName(name) or C.CharacterName(saved)
        or (type(key)=="string" and C.CharacterName(key:match("^character:(.+)$"))) or "Unknown Account"
end
-- Group farming has a single four-position selector, independent of the
-- Solo Farm item filter and the three Group Fishing ranking modes.
local farmModes={
    goldResources={label="By Gold Value (Resources)",resources=true,count=false,next="goldEverything"},
    goldEverything={label="By Gold Value (Everything)",resources=false,count=false,next="countResources"},
    countResources={label="By Total Harvested (Resources)",resources=true,count=true,next="countEverything"},
    countEverything={label="By Total Harvested (Everything)",resources=false,count=true,next="goldResources"},
}
function C.FarmRankPreference(saved,oldResourcesOnly)
    if farmModes[saved] then return saved end
    if saved=="count" then return oldResourcesOnly and "countResources" or "countEverything" end
    return oldResourcesOnly and "goldResources" or "goldEverything"
end
function C.FarmRankMode(preference)
    return farmModes[preference] or farmModes.goldEverything
end
function C.NewSession(timestamp, zone, character, durationSeconds, filter, activity, trackGroup)
    return {
        started = timestamp, zone = zone or "Unknown", character = character or "Unknown",
        duration = math.max(0, tonumber(durationSeconds) or 0), elapsed = 0,
        state = "paused", items = {}, units = 0, events = 0, zones = {}, filter = filter,
        activity = activity == "fishing" and "fishing" or "farming", trackGroup=trackGroup==true, members={},
    }
end
function C.Resume(s, now, wall)
    if not s or s.state ~= "paused" then return false end
    s.state, s.tick = "running", now
    if s.periods and wall then
        s.periods[#s.periods+1]={first=wall,last=wall,seconds=0}; s.lastWall=wall
    end
    return true
end
function C.Tick(s, now, wall)
    if not s or s.state ~= "running" then return false end
    local delta = math.max(0, now - (s.tick or now))
    s.tick = now
    local credited=delta
    if s.duration>0 then credited=math.min(delta,math.max(0,s.duration-s.elapsed)) end
    if s.periods and wall then
        local range=s.periods[#s.periods]
        if not range then range={first=wall,last=wall,seconds=0}; s.periods[1]=range end
        range.last=math.max(range.last,wall); range.seconds=range.seconds+credited; s.lastWall=wall
    end
    s.elapsed = s.elapsed + delta
    if s.duration > 0 and s.elapsed >= s.duration then
        s.elapsed, s.state, s.tick = s.duration, "finished", nil
        return true
    end
    return false
end
function C.Pause(s, now, wall)
    if not s or s.state ~= "running" then return false end
    if C.Tick(s, now, wall) then return true end
    s.state, s.tick = "paused", nil
    return true
end
function C.Recover(s)
    -- Saved game-clock values are invalid after a reload. Never count offline time.
    if s then
        s.tick = nil
        if s.state == "running" then s.state = "paused" end
    end
    return s
end
-- Target entries accept stable IDs, pasted ESO item links, or exact item names.
local function normalizeName(name)
    return (name:match("^%s*(.-)%s*$")):gsub("%^%a+$",""):lower()
end
-- Preserve item-link payloads and original internal capitalization.
function C.TitleName(name)
    if type(name)~="string" then return "" end
    return (name:gsub("%^%a+$",""):gsub("(%S+)",function(word)
        return (word:gsub("^%l",string.upper))
    end))
end
function C.ParseTarget(value)
    if type(value) == "number" then value = tostring(value) end
    if type(value) ~= "string" then return nil end
    local t = value:match("^%s*(.-)%s*$")
    if t == "" then return nil end
    local linkId = t:match("|H%d*:item:(%d+):")
    local id = tonumber(linkId or t)
    if id and id > 0 and id == math.floor(id) and id <= 2147483647 then
        return {id=id, text=F.names[id] or tostring(id)}
    end
    if id or t:find("|H",1,true) then return nil end
    return {name=normalizeName(t), text=t}
end
function C.TargetKey(target)
    if type(target) == "number" then return target end
    if not target then return nil end
    return target.id or ("name:"..target.name)
end
function C.Matches(target,id,name)
    if type(target) == "number" then return target==id end
    if not target then return false end
    if target.id then return target.id==id end
    return type(name)=="string" and normalizeName(name)==target.name
end
function C.TargetText(s,target)
    if not target then return "Choose A Resource" end
    if type(target)=="number" then target=C.ParseTarget(target) end
    local item=target.id and s and s.items[target.id]
    return C.TitleName(item and item.name or target.text)
end
function C.Covered(s,target)
    if not target then return false end
    if not s or not s.filter then return true end
    local key=C.TargetKey(target)
    for _,spec in pairs(s.filter) do
        if C.TargetKey(spec)==key then return true end
    end
    -- A precise ID that was actually recorded was covered by a name filter.
    local id=type(target)=="number" and target or target.id
    if id and s.items[id] then return true end
    return false
end
-- Prices for different gear variants must not silently share an item ID.
-- Store the observed data portion of a real item link, ignoring display style.
local function linkSignature(link)
    return type(link)=="string" and link:match("|H%d*:(item:[^|]+)|h") or nil
end
local function mergeLink(item,link,ambiguous)
    if ambiguous then item.priceAmbiguous=true end
    local sig=linkSignature(link)
    if not sig or tonumber(sig:match("^item:(%d+):"))~=item.id then return end
    if item.priceLink and linkSignature(item.priceLink)~=sig then item.priceAmbiguous=true
    elseif not item.priceLink then item.priceLink=link end
end
local function recordInto(s, bucket, id, name, qty, zone, link, eventDelta, merge, ambiguous, unverified)
    id,qty=tonumber(id),tonumber(qty)
    eventDelta=eventDelta or 1
    if not s or s.state~="running" or not C.ValidInteger(id,2147483647) or id<1
        or not C.ValidInteger(qty,2147483647) or (not merge and qty<1)
        or not C.ValidInteger(eventDelta,2147483647) then return false end
    if s.filter then
        local matched=false
        for _,target in pairs(s.filter) do
            if C.Matches(target,id,name) then matched=true; break end
        end
        if not matched then return false end
    end
    local item=bucket.items[id]
    if not item then
        if qty==0 then return false end
        item={id=id,name=C.TitleName(name and name~="" and name or F.names[id] or ("Item "..id)),quantity=0,events=0}
        bucket.items[id]=item
    end
    if item.name=="Item "..id and type(name)=="string" and name~="" then item.name=C.TitleName(name) end
    mergeLink(item,link,ambiguous)
    if unverified then item.priceUnverified=true end
    item.quantity=item.quantity+qty
    item.events=item.events+eventDelta
    bucket.units,bucket.events=bucket.units+qty,bucket.events+eventDelta
    zone=zone or s.zone
    bucket.zones[zone]=(bucket.zones[zone] or 0)+qty
    return true
end
function C.Record(s,id,name,qty,zone,link,meta)
    if not s then return false end
    local ok=recordInto(s,s,id,name,qty,zone,link)
    if ok and s.timeline and meta then
        s.timeline[#s.timeline+1]={id=tonumber(id),name=s.items[tonumber(id)].name,qty=tonumber(qty),events=1,zone=zone,link=link,
            stamp=meta.stamp,activity=meta.activity,group=meta.group==true}
    end
    return ok
end
-- Old saved sessions retain their aggregate totals; new sessions have timestamped
-- observations and active intervals for rolling filters. No retroactive guesses.
function C.EnableTimeline(s)
    s.timeline={}; s.periods={}; s.observations={}; s.lastWall=s.started; s.unclassified=0
    return s
end
function C.ObserveGroup(s,key,name,id,itemName,qty,events,link,stamp,activity,ambiguous,unverified)
    if not s or not s.observations then return end
    s.observations[#s.observations+1]={key=key,member=name,id=id,name=C.TitleName(itemName),qty=qty,events=events,link=link,
        stamp=stamp,activity=activity,ambiguous=ambiguous,unverified=unverified}
end
local function matchesWindow(e,cutoff,ending)
    return type(e.stamp)=="number" and e.stamp>=cutoff and e.stamp<=ending
end
function C.WindowSeconds(s,minutes,ending)
    if not s then return 0 end
    if not minutes or minutes==0 then return s.elapsed end
    if not s.periods then return nil end
    local cutoff=ending-minutes*60; local seconds=0
    for _,r in ipairs(s.periods) do
        local span=r.last-r.first
        if span>0 then seconds=seconds+r.seconds*math.max(0,math.min(r.last,ending)-math.max(r.first,cutoff))/span
        elseif r.first>=cutoff and r.first<=ending then seconds=seconds+r.seconds end
    end
    return math.min(s.elapsed,seconds)
end
-- All new remote observations come from native game loot events.
-- Retain legacy source-tagged saved journals and reconcile for display.
-- Historical peer reports carry capture time; match by player,
-- item, compatible link variant and nearby capture seconds. Unmatched native
-- quantities remain visible, and a later authoritative report can reclassify
-- them. A small tolerance covers second-boundary delivery differences.
local groupCache=setmetatable({}, {__mode="k"})
local MATCH_SECONDS=3
local function exactLink(e)
    local sig=linkSignature(e.link)
    return sig and tonumber(sig:match("^item:(%d+):"))==e.id and sig or nil
end
function C.GroupObservations(s)
    local journal=s and s.observations
    if not journal then return {} end
    local cached=groupCache[s]
    if cached and cached.journal==journal and cached.count==#journal then return cached.rows end
    local rows,lanes={},{}
    local function copy(e,index,source)
        local row={}
        for k,v in pairs(e) do row[k]=v end
        row.originalIndex=index; row.source=source
        return row
    end
    for i,e in ipairs(journal) do
        if type(e.stamp)=="number" and type(e.qty)=="number" and e.qty>0 and e.key and e.id then
            local member=lanes[e.key]
            if not member then member={}; lanes[e.key]=member end
            local lane=member[e.id]
            if not lane then lane={native={},sync={}}; member[e.id]=lane end
            local source=(e.activity=="unknown" or e.activity==nil) and "native" or "sync"
            local row=copy(e,i,source)
            row.signature=exactLink(e)
            lane[source][#lane[source]+1]=row
        end
    end
    local function byTime(a,b)
        if a.stamp~=b.stamp then return a.stamp<b.stamp end
        return a.originalIndex<b.originalIndex
    end
    for _,member in pairs(lanes) do for _,lane in pairs(member) do
        if #lane.sync>0 and #lane.native>0 then
            table.sort(lane.native,byTime); table.sort(lane.sync,byTime)
        end
        local start=1
        for _,r in ipairs(lane.sync) do
            while lane.native[start] and lane.native[start].stamp<r.stamp-MATCH_SECONDS do start=start+1 end
            local left,verified,matchedLink=r.qty,0,nil
            local candidates={}
            for j=start,#lane.native do
                local n=lane.native[j]
                if n.stamp>r.stamp+MATCH_SECONDS then break end
                if n.qty>0 and (r.ambiguous or not r.signature or not n.signature or r.signature==n.signature) then
                    candidates[#candidates+1]=n
                end
            end
            table.sort(candidates,function(a,b)
                local da,db=math.abs(a.stamp-r.stamp),math.abs(b.stamp-r.stamp)
                if da~=db then return da<db end
                return a.originalIndex<b.originalIndex
            end)
            for _,n in ipairs(candidates) do
                if left==0 then break end
                local used=math.min(left,n.qty)
                n.qty=n.qty-used; left=left-used
                if n.signature and not n.ambiguous and not n.unverified then
                    verified=verified+used
                    if matchedLink and exactLink({link=matchedLink,id=r.id})~=n.signature then r.ambiguous=true end
                    matchedLink=matchedLink or n.link
                end
            end
            -- A complete, consistently linked native match can supply an exact
            -- link when the synchronized report lacked one.
            if not r.signature and verified==r.qty and matchedLink and not r.ambiguous then
                r.link=matchedLink; r.unverified=false
            end
            r.signature=nil; rows[#rows+1]=r
        end
        for _,n in ipairs(lane.native) do
            if n.qty>0 then
                n.activity=F.Activity and F.Activity.InferRemote(n.id,n.link,n.name) or "nonfishing"
                n.events=math.min(n.events or 1,n.qty)
                n.unverified=n.unverified or not n.signature
                n.signature=nil; n.inferred=true; rows[#rows+1]=n
            end
        end
    end end
    table.sort(rows,function(a,b) return a.originalIndex<b.originalIndex end)
    groupCache[s]={journal=journal,count=#journal,rows=rows}
    return rows
end
-- Historical source-tagged observations override native inference. Local non-fishing receipts
-- include bugs, animals, containers and other items without harvest context.
function C.ActivityMatches(e,activity,remote)
    if remote and e.activity=="unknown" then return false end
    if not activity then return true end
    if activity=="fishing" then return e.activity=="fishing" end
    if activity=="farming" then return e.activity=="farming" or e.activity=="nonfishing" or (not remote and (e.activity=="unknown" or e.activity==nil)) end
    return e.activity==activity
end
function C.Window(s,minutes,ending,activity)
    if not s then return nil end
    ending=s.ended or ending or s.lastWall or s.started
    local cutoff=(minutes and minutes>0) and ending-minutes*60 or -math.huge
    if not s.timeline then
        if not activity and (not minutes or minutes==0) then return s end
        return nil
    end
    local elapsed=C.WindowSeconds(s,minutes,ending)
    local v=C.NewSession(s.started,s.zone,s.character,0,nil,activity or "farming",activity~=nil and s.trackGroup)
    v.account=s.account; v.elapsed=elapsed or 0; v.state="running"; v.unclassified=0; v.sourceSession=s
    for _,e in ipairs(s.timeline) do
        if matchesWindow(e,cutoff,ending) and C.ActivityMatches(e,activity,false) then
            recordInto(v,v,e.id,e.name,e.qty,e.zone,e.link,e.events,true)
        end
    end
    if activity and s.trackGroup then
        for key,m in pairs(s.members or {}) do C.NoteMember(v,key,m.name) end
        for _,e in ipairs(C.GroupObservations(s)) do
            if matchesWindow(e,cutoff,ending) then
                if C.ActivityMatches(e,activity,true) then
                    local m=C.NoteMember(v,e.key,e.member)
                    if m then
                        recordInto(v,m,e.id,e.name,e.qty,s.zone,e.link,e.events,true,e.ambiguous,e.unverified)
                        if e.source=="sync" then m.syncSeen=true; v.syncUsed=true end
                        if e.inferred then v.unclassified=v.unclassified+e.qty end
                    end
                end
            end
        end
    end
    v.state=s.state
    return v
end
-- Chronological collection ledger: one row per recorded local receipt or
-- remote collection, including reconciled historical observations.
function C.LatestCollections(s,minutes,ending,activity,accept)
    if not s or not s.timeline then return {} end
    ending=s.ended or ending or s.lastWall or s.started
    local cutoff=(minutes and minutes>0) and ending-minutes*60 or -math.huge
    local rows={}
    local function add(key,member,e,remote,index)
        if not matchesWindow(e,cutoff,ending) or not C.ActivityMatches(e,activity,remote) then return end
        if accept and not accept(e) then return end
        rows[#rows+1]={key=key,member=member,id=e.id,name=C.TitleName(e.name),qty=e.qty,stamp=e.stamp,
            link=e.link,priceLink=e.link,priceAmbiguous=e.ambiguous,priceUnverified=e.unverified,
            remote=remote==true,source=e.source,inferred=e.inferred,index=index,uid=(remote and "r" or "s")..index}
    end
    for i,e in ipairs(s.timeline) do add("self",C.MemberDisplayName(s,"self"),e,false,i) end
    if s.trackGroup then
        for _,e in ipairs(C.GroupObservations(s)) do add(e.key,C.MemberDisplayName(s,e.key,e.member),e,true,e.originalIndex) end
    end
    -- Separate journals use second-resolution timestamps. Same-second
    -- receipts retain append order within their own journal; ties between
    -- journals are deterministic, not invented subsecond timestamps.
    table.sort(rows,function(a,b)
        if a.stamp~=b.stamp then return a.stamp>b.stamp end
        if a.remote~=b.remote then return a.remote end
        return a.index>b.index
    end)
    return rows
end
function C.NoteMember(s,key,name)
    if not s or not s.trackGroup or type(key)~="string" or key=="" or key=="self" then return nil end
    s.members=s.members or {}
    local m=s.members[key]
    if not m then
        m={key=key,name=C.MemberDisplayName(s,key,name),items={},units=0,events=0,zones={}}
        s.members[key]=m
    elseif C.AccountName(name) or (not C.AccountName(m.name) and C.CharacterName(name)) then
        -- Prefer real account data; restore a recorded character name when
        -- a legacy record only retained its normalized character key.
        local display=C.MemberDisplayName(s,key,name)
        if display~=m.name then
            m.name=display; s.memberNameRevision=(s.memberNameRevision or 0)+1
        end
    end
    return m
end
function C.RecordMember(s,key,name,id,itemName,qty,zone,link)
    if not s or s.state~="running" or not s.trackGroup then return false end
    local member=C.NoteMember(s,key,name)
    return member and recordInto(s,member,id,itemName,qty,zone,link) or false
end
-- Record one ordinary native group receipt; retain the raw observation for
-- classification and time-window/calendar views. No peer messaging is used.
function C.RecordNative(s,key,name,id,itemName,qty,zone,link,stamp)
    id,qty=tonumber(id),tonumber(qty)
    if not C.ValidInteger(id,2147483647) or id<1 or not C.ValidInteger(qty,2147483647) or qty<1 then return false end
    local recorded=C.RecordMember(s,key,name,id,itemName,qty,zone,link)
    if recorded then C.ObserveGroup(s,key,name,id,itemName,qty,1,link,stamp,"unknown") end
    return recorded
end
function C.MemberList(s)
    local out={}
    if not s then return out end
    out[1]={key="self",name=C.MemberDisplayName(s,"self"),items=s.items,units=s.units,events=s.events,zones=s.zones}
    if s.trackGroup then
        for key,m in pairs(s.members or {}) do
            local name=C.MemberDisplayName(s,key,m.name)
            if name==m.name then out[#out+1]=m
            else
                local view={}
                for k,v in pairs(m) do view[k]=v end
                view.name=name; out[#out+1]=view
            end
        end
        table.sort(out,function(a,b)
            if a.key=="self" then return b.key~="self" end
            if b.key=="self" then return false end
            if a.name==b.name then return a.key<b.key end
            return a.name<b.name
        end)
    end
    return out
end
-- Analytics uses derived views; inventory retrieval is independent.
function C.AnalysisSession(s,scope)
    if not s or not s.trackGroup or scope=="self" then return s end
    local view={elapsed=s.elapsed,filter=s.filter,items={},units=0,events=0,zones={},activity=s.activity,trackGroup=true}
    for _,m in ipairs(C.MemberList(s)) do
        if scope=="group" or m.key==scope then
            view.units=view.units+m.units; view.events=view.events+m.events
            for id,it in pairs(m.items) do
                local dst=view.items[id]
                if not dst then dst={id=id,name=it.name,quantity=0,events=0}; view.items[id]=dst end
                mergeLink(dst,it.priceLink,it.priceAmbiguous)
                if it.priceUnverified then dst.priceUnverified=true end
                dst.quantity=dst.quantity+it.quantity; dst.events=dst.events+it.events
            end
        end
    end
    return view
end
-- Match the event recipient against the contemporaneous roster; reject strangers
-- and ambiguous names rather than attributing their loot to a group member.
local function identity(value)
    if type(value)~="string" then return nil end
    local v=normalizeName(value)
    return v~="" and v or nil
end
function C.GroupIdentity(row)
    if not row or row.isSelf then return nil end
    local account=identity(row.account)
    local character=identity(row.character)
    return account and ("account:"..account) or character and ("character:"..character)
end
function C.ResolveGroupMember(receivedBy,roster)
    local recipient=identity(receivedBy)
    if not recipient then return nil end
    local match
    for _,row in ipairs(roster or {}) do
        if recipient==identity(row.account) or recipient==identity(row.character) then
            if match then return nil end
            match=row
        end
    end
    local key=C.GroupIdentity(match)
    if key then return key,C.MemberDisplayName(nil,key,C.AccountName(match.account) or match.character) end
end
function C.Finish(s, history, now, timestamp)
    if not s then return false end
    C.Tick(s, now, timestamp)
    s.state, s.tick, s.ended = "finished", nil, timestamp
    table.insert(history, 1, s)
    return true
end
function C.SortedItems(s)
    local out = {}
    if s then
        for _, item in pairs(s.items) do table.insert(out, item) end
    end
    table.sort(out, function(a,b)
        if a.quantity ~= b.quantity then return a.quantity > b.quantity end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return out
end
function C.Count(s, id)
    if type(id)=="table" and id.name then
        local quantity,events=0,0
        if s then for _,item in pairs(s.items) do
            if C.Matches(id,item.id,item.name) then quantity=quantity+item.quantity; events=events+item.events end
        end end
        return quantity,events
    end
    local key=type(id)=="table" and id.id or id
    local item = s and s.items[key]
    return item and item.quantity or 0, item and item.events or 0
end
function C.ValidInteger(value, max)
    local n = tonumber(value)
    if not n or n ~= n or n < 0 or n > max or math.floor(n) ~= n then return nil end
    return n
end
