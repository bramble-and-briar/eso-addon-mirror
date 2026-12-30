-- An original, local road graph. A link means the player's successive grounded
-- samples supported that short segment. Roads cannot be discovered remotely
-- and are not a collision map. Graphs are isolated by zone, actual map and floor.
local TN = TamrielNavigator
local math, table = math, table
local Roads = {}
TN.RoadGraph=Roads

local MAPS, NODES, DEGREE, TOTAL_NODES = 32, 4200, 6, 24000
local CELL, SNAP, STEP, EDGE = 160, 20, 100, 185 -- raw world centimeters
local JOIN, TARGET_RADIUS = 30, 250
Roads.Limits={maps=MAPS,nodes=NODES,totalNodes=TOTAL_NODES,degree=DEGREE,edgeCm=EDGE}
local VERSION=1
local memoryStore={version=VERSION,clock=0,maps={}}
local activeRoot, activeKey, graph
local last,anchor,trace=nil,nil,{}

local function finite(n)
    return type(n)=="number" and n==n and math.abs(n)<math.huge
end
local function int(n)
    n=tonumber(n)
    if finite(n) and n>=0 and n%1==0 then return n end
end
local function coordinates(p)
    return type(p)=="table" and finite(p.x) and finite(p.y) and finite(p.z)
        and math.abs(p.x)<100000000 and math.abs(p.y)<100000000
        and math.abs(p.z)<100000000
end
local function key(p)
    if not coordinates(p) or not finite(p.zone) or not int(p.zone) or p.zone<=0
        or not finite(p.map) or not int(p.map) or p.map<=0
        or (p.floor~=nil and (not finite(p.floor) or not int(p.floor))) then return end
    return tostring(p.zone)..":"..tostring(p.map)..":"..tostring(p.floor or 0)
end
local function len(a,b)
    local x,y,z=a.x-b.x,a.y-b.y,a.z-b.z
    return math.sqrt(x*x+y*y+z*z)
end
local function horizontal(a,x,z)
    return math.sqrt((a.x-x)^2+(a.z-z)^2)
end
local function copy(p)
    return {x=p.x,y=p.y,z=p.z}
end
local function project(p,a,b)
    local x,y,z=b.x-a.x,b.y-a.y,b.z-a.z
    local sq=x*x+y*y+z*z
    local u=sq>0 and ((p.x-a.x)*x+(p.y-a.y)*y+(p.z-a.z)*z)/sq or 0
    u=math.max(0,math.min(1,u))
    return {x=a.x+x*u,y=a.y+y*u,z=a.z+z*u},u
end
function Roads.Break()
    last,anchor,trace=nil,nil,{}
end

-- Keep saved values plain tables and local runtime indexing separate.
local function rootStore()
    -- Roads are geographical observations, not character progress.
    -- Store by account/server when available; retain the old local fallback.
    local holder=type(TN.roadSaved)=="table" and TN.roadSaved or TN.saved
    if type(holder)=="table" then
        local r=holder.groundRoads
        if type(r)~="table" or r.version~=VERSION or type(r.maps)~="table" then
            r={version=VERSION,clock=0,maps={}}
            holder.groundRoads=r
        end
        return r
    end
    return memoryStore
end
local function cellKey(x,z)
    return math.floor(x/CELL)..":"..math.floor(z/CELL)
end
local function insertGrid(g,id,p)
    local k=cellKey(p.x,p.z)
    g.grid[k]=g.grid[k] or {}
    g.grid[k][id]=true
end
local function removeGrid(g,id,p)
    local k=cellKey(p.x,p.z)
    local b=g.grid[k]
    if b then b[id]=nil;if not next(b) then g.grid[k]=nil end end
end
local function nearNodes(g,p,r)
    local found={}
    local minX,maxX=math.floor((p.x-r)/CELL),math.floor((p.x+r)/CELL)
    local minZ,maxZ=math.floor((p.z-r)/CELL),math.floor((p.z+r)/CELL)
    for x=minX,maxX do
        for z=minZ,maxZ do
            local bucket=g.grid[x..":"..z]
            if bucket then
                for id in pairs(bucket) do
                    local n=g.nodes[id]
                    if n and horizontal(n,p.x,p.z)<=r and math.abs(n.y-p.y)<=r then
                        found[#found+1]=id
                    end
                end
            end
        end
    end
    return found
end
local function degree(g,id)
    local n=0
    for _ in pairs(g.links[id] or {}) do n=n+1 end
    return n
end
local function edgeAllowed(a,b)
    if not a or not b then return false end
    local d=len(a,b)
    return d>=8 and d<=EDGE and math.abs(a.y-b.y)<=80
end
local function connect(g,a,b)
    if a==b or not edgeAllowed(g.nodes[a],g.nodes[b]) then return end
    if g.links[a] and g.links[a][b] then return true end
    if degree(g,a)>=DEGREE or degree(g,b)>=DEGREE then return end
    g.links[a]=g.links[a] or {}
    g.links[b]=g.links[b] or {}
    g.links[a][b],g.links[b][a]=true,true
    return true
end
local function erase(g,id)
    local n=g.nodes[id]
    if not n then return end
    for other in pairs(g.links[id] or {}) do
        if g.links[other] then g.links[other][id]=nil end
    end
    g.links[id]=nil
    removeGrid(g,id,n)
    g.nodes[id]=nil
    g.count=g.count-1
end
local function load(store)
    if type(store)~="table" then store={} end
    local g={nodes={},links={},grid={},count=0,serial=0,nextId=1,store=store}
    local list={}
    for k,n in pairs(type(store.nodes)=="table" and store.nodes or {}) do
        local id=int(k)
        if id and id>0 and id<1e9 and coordinates(n) then list[#list+1]={id=id,n=n} end
    end
    table.sort(list,function(a,b)
        local at,bt=int(a.n.at) or a.id,int(b.n.at) or b.id
        if at==bt then return a.id>b.id end
        return at>bt
    end)
    for i=1,math.min(#list,NODES) do
        local item=list[i]
        if not g.nodes[item.id] then
            local n=copy(item.n);n.at=int(item.n.at) or item.id
            g.nodes[item.id]=n;g.count=g.count+1
            g.serial=math.max(g.serial,n.at)
            g.nextId=math.max(g.nextId,item.id+1)
            insertGrid(g,item.id,n)
        end
    end
    local oldLinks=type(store.links)=="table" and store.links or {}
    -- Restore only bilateral recorded edges; malformed or oversized edges
    -- cannot silently become connections on a future login.
    for a in pairs(g.nodes) do
        local row=oldLinks[a] or oldLinks[tostring(a)]
        if type(row)=="table" then
            for other,yes in pairs(row) do
                local b=int(other)
                local back=b and (oldLinks[b] or oldLinks[tostring(b)])
                if yes==true and b and b>a and g.nodes[b] and type(back)=="table"
                    and (back[a]==true or back[tostring(a)]==true) then
                    connect(g,a,b)
                end
            end
        end
    end
    store.nodes,store.links=g.nodes,g.links
    return g
end
local function selectGraph(p)
    local k=key(p)
    if not k then Roads.Break();return end
    local store=rootStore()
    if store==activeRoot and k==activeKey and graph then return graph end
    Roads.Break()
    activeRoot,activeKey=store,k
    store.clock=(int(store.clock) or 0)+1
    local selected=store.maps[k]
    if type(selected)~="table" then selected={} end
    selected.touched=store.clock
    store.maps[k]=selected
    local ranked={}
    for name,value in pairs(store.maps) do
        if type(name)=="string" and name:match("^%d+:%d+:%d+$") and type(value)=="table" then
            ranked[#ranked+1]={key=name,touched=int(value.touched) or 0}
        else store.maps[name]=nil end
    end
    table.sort(ranked,function(a,b)
        if a.touched==b.touched then return a.key<b.key end
        return a.touched>b.touched
    end)
    -- Current graph has just been touched. Prefer it even with stale invalid
    -- timestamps in older maps.
    -- Reserve a full current-map budget before accepting older maps.
    -- This also bounds growth without scanning every saved map each frame.
    local kept,used=1,NODES
    for _,m in ipairs(ranked) do
        if m.key~=k then
            local old=store.maps[m.key]
            local count=0
            for _ in pairs(type(old.nodes)=="table" and old.nodes or {}) do
                count=count+1
                if count>NODES then break end
            end
            if kept>=MAPS or count>NODES or used+count>TOTAL_NODES then store.maps[m.key]=nil
            else kept=kept+1;used=used+count end
        end
    end
    graph=load(selected)
    return graph
end
local function nodeAt(g,p)
    local best,d
    for _,id in ipairs(nearNodes(g,p,SNAP)) do
        local n=g.nodes[id]
        local d0=len(n,p)
        if d0<=SNAP and math.abs(n.y-p.y)<=15 and (not d or d0<d) then
            best,d=id,d0
        end
    end
    if not best then
        if g.count>=NODES then
            local old,at
            for id,n in pairs(g.nodes) do
                if id~=(anchor and anchor.id) and (not at or n.at<at) then old,at=id,n.at end
            end
            if old then erase(g,old) end
        end
        if g.count>=NODES then return end
        if not int(g.nextId) or g.nextId>=1e9 then return end
        best=g.nextId;g.nextId=g.nextId+1
        g.nodes[best]=copy(p)
        insertGrid(g,best,g.nodes[best]);g.count=g.count+1
    end
    g.serial=g.serial+1
    g.nodes[best].at=g.serial
    return best
end
local function commit(g,p,linked)
    local old=anchor and anchor.id
    local id=nodeAt(g,p)
    if not id then Roads.Break();return end
    if linked and old and old~=id then connect(g,old,id) end
    anchor={id=id,point=copy(p)}
    trace={copy(p)}
end
-- Import only our own original, bilateral recorded edges; never connect
-- disjoint paths just because they are nearby. Retain the old character
-- data as a rollback source; migrate it once into the account/server store.
function Roads.ImportLocal()
    if type(TN.roadSaved)~="table" or type(TN.saved)~="table" or TN.saved.roadMigrationV1 then return false end
    local old=TN.saved.groundRoads
    if type(old)=="table" and old.version==VERSION and type(old.maps)=="table" then
        local ranked={}
        for k,m in pairs(old.maps) do
            if type(k)=="string" and k:match("^%d+:%d+:%d+$") and type(m)=="table" then
                ranked[#ranked+1]={key=k,map=m,touched=int(m.touched) or 0}
            end
        end
        table.sort(ranked,function(a,b)return a.touched==b.touched and a.key<b.key or a.touched<b.touched end)
        for _,entry in ipairs(ranked) do
            local z,m,f=entry.key:match("^(%d+):(%d+):(%d+)$")
            -- load() sanitizes a detached view, preserving the original table.
            local oldGraph=load({nodes=entry.map.nodes,links=entry.map.links})
            local _,sample=next(oldGraph.nodes)
            if sample then
                local g=selectGraph({zone=tonumber(z),map=tonumber(m),floor=tonumber(f),x=sample.x,y=sample.y,z=sample.z})
                if g then
                    local ids,mapping={},{}
                    for id in pairs(oldGraph.nodes) do ids[#ids+1]=id end
                    table.sort(ids)
                    for _,id in ipairs(ids) do
                        if g.count<NODES then mapping[id]=nodeAt(g,oldGraph.nodes[id]) end
                    end
                    for a,row in pairs(oldGraph.links) do
                        for b in pairs(row) do
                            if a<b and mapping[a] and mapping[b] then connect(g,mapping[a],mapping[b]) end
                        end
                    end
                end
            end
        end
    end
    Roads.Break()
    TN.saved.roadMigrationV1=true
    return true
end
-- Consecutive samples, not geometric proximity alone, create edges. Tiny
-- node reuse is limited to 20cm / 15cm elevation; it doesn't create edges.
function Roads.Record(p,t)
    if not finite(t) then Roads.Break();return false end
    local g=selectGraph(p)
    if not g then return false end
    if last then
        local dt=t-last.t
        local moved=len(last.p,p)
        -- Timer gaps, large instant displacements and abrupt height changes
        -- form separate graph components. Ground.Draw calls Break on air,
        -- falling, swimming, map scenes and route/zone changes.
        if dt<0 or dt>240 or moved>math.min(175,35+dt*1.6)
            or math.abs(last.p.y-p.y)>math.min(65,18+moved*.72) then
            Roads.Break()
        end
    end
    if not anchor then commit(g,p,false) end
    if not anchor then return false end
    local movement=last and len(last.p,p) or 0
    if movement>=2 then
        local bend=false
        if #trace>=2 and len(anchor.point,p)>12 then
            for i=2,#trace do
                local projected=project(trace[i],anchor.point,p)
                if len(trace[i],projected)>12 then bend=true;break end
            end
        end
        -- A turn is a real intermediate vertex. Never "fast-forward" from
        -- the previous committed node across the inside of a corner.
        if last and ((bend and len(anchor.point,last.p)>20)
            or len(anchor.point,p)>145 or #trace>=18) then
            if len(anchor.point,last.p)>=8 then commit(g,last.p,true) end
        end
        if anchor and len(anchor.point,p)>=STEP then
            commit(g,p,true)
        elseif anchor then
            trace[#trace+1]=copy(p)
        end
    end
    last={p=copy(p),t=t}
    return true
end

-- A bounded min-heap for A*, seeded at a recorded node or an almost
-- coincident point on a recorded edge. No "nearby" arbitrary graph links.
local function push(heap,id,cost,priority)
    local i=#heap+1
    while i>1 do
        local parent=math.floor(i/2)
        if heap[parent].priority<=priority then break end
        heap[i]=heap[parent];i=parent
    end
    heap[i]={id=id,cost=cost,priority=priority}
end
local function pop(heap)
    local top=heap[1];local tail=heap[#heap]
    heap[#heap]=nil
    if #heap>0 then
        local i=1
        while 2*i<=#heap do
            local child=2*i
            if child+1<=#heap and heap[child+1].priority<heap[child].priority then child=child+1 end
            if heap[child].priority>=tail.priority then break end
            heap[i]=heap[child];i=child
        end
        heap[i]=tail
    end
    return top
end
local function seeds(g,p)
    local options={}
    local function add(id,c,projection)
        if not options[id] or options[id].cost>c then options[id]={cost=c,projection=projection} end
    end
    for _,id in ipairs(nearNodes(g,p,EDGE+JOIN)) do
        local n=g.nodes[id]
        local d=len(n,p)
        if d<=JOIN and math.abs(n.y-p.y)<=20 then add(id,d,nil) end
        for other in pairs(g.links[id] or {}) do
            if other>id and g.nodes[other] then
                local q=project(p,n,g.nodes[other])
                local offset=len(q,p)
                if offset<=JOIN and math.abs(q.y-p.y)<=20 then
                    add(id,offset+len(q,n),q)
                    add(other,offset+len(q,g.nodes[other]),q)
                end
            end
        end
    end
    return options
end
function Roads.Route(p,tx,tz)
    if not finite(tx) or not finite(tz) or not coordinates(p) then return end
    -- Callers use the same validated live map/floor that Record uses.
    if activeRoot~=rootStore() or activeKey~=key(p) or not graph then return end
    local g=graph
    local initial=seeds(g,p)
    if not next(initial) then return end
    local heap,dist,previous,start,settled={},{},{},{},{}
    -- Admissible lower bound for reaching a known vertex inside TARGET_RADIUS.
    -- The exact score includes a final proximity penalty, so the bound is
    -- also safe for stopping once the best exact route cannot be improved.
    local function priority(id,cost)
        return cost+math.max(0,horizontal(g.nodes[id],tx,tz)-TARGET_RADIUS)
    end
    for id,s in pairs(initial) do
        dist[id],start[id]=s.cost,id
        push(heap,id,s.cost,priority(id,s.cost))
    end
    local base=horizontal(p,tx,tz)
    local exact,exactScore,partial,partialScore
    local expanded=0
    while #heap>0 and expanded<NODES do
        local top=pop(heap);local id=top.id
        if exactScore and top.priority>exactScore then break end
        if dist[id] and top.cost==dist[id] and not settled[id] then
            settled[id]=true;expanded=expanded+1
            local n=g.nodes[id]
            local h=horizontal(n,tx,tz)
            local progress=base-h
            if h<=TARGET_RADIUS and top.cost>=110 then
                -- Reaches a measured road vertex near the objective, not
                -- a guaranteed valid final interaction point.
                local score=top.cost+h*1.8
                if not exactScore or score<exactScore then exact,exactScore=id,score end
            end
            if progress>240 and top.cost<=progress*2.4+650 then
                local score=progress-top.cost*.10
                if not partialScore or score>partialScore then partial,partialScore=id,score end
            end
            for other in pairs(g.links[id] or {}) do
                if g.nodes[other] and not settled[other] then
                    local cost=top.cost+len(n,g.nodes[other])
                    if not dist[other] or cost<dist[other] then
                        dist[other],previous[other],start[other]=cost,id,start[id]
                        push(heap,other,cost,priority(other,cost))
                    end
                end
            end
        end
    end
    local chosen=exact or partial
    if not chosen then return end
    local reversed={};local id=chosen
    for _=1,NODES do
        if not id or not g.nodes[id] then break end
        reversed[#reversed+1]=g.nodes[id]
        id=previous[id]
    end
    local points={copy(p)}
    local seed=initial[start[chosen]]
    if seed and seed.projection and len(points[#points],seed.projection)>2 then
        points[#points+1]=copy(seed.projection)
    end
    local length=0
    for i=#reversed,1,-1 do
        local n=reversed[i];local d=len(points[#points],n)
        if d>2 then points[#points+1]=copy(n);length=length+d end
    end
    if #points<2 or length<120 then return end
    return points,exact and "learned" or "partial"
end
function Roads.Stats()
    local store=rootStore()
    local maps,total=0,0
    for _,m in pairs(store.maps) do
        maps=maps+1
        for _ in pairs(type(m)=="table" and type(m.nodes)=="table" and m.nodes or {}) do total=total+1 end
    end
    local links=0
    if graph then for _,row in pairs(graph.links) do for _ in pairs(row) do links=links+1 end end end
    return {maps=maps,nodes=graph and graph.count or 0,links=links/2,totalNodes=total}
end
