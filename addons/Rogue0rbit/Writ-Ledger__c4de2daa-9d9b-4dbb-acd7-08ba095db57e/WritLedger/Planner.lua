-- Writ Ledger. Pure Alchemy recipe and inventory allocation logic.
WritLedger = { name = "WritLedger", version = "1.4.1" }
local W = WritLedger
local ceil, min, max = math.ceil, math.min, math.max
W.solvent = { [199] = 64501, [239] = 75365 }
-- Update 51. Keys are reagent item IDs. Values are the four effect IDs
-- in the master writ format, not positions in a localised effects list.
W.traits = {
    [30148]={1,4,22,34}, [30149]={2,6,10,35}, [30151]={2,4,6,20},
    [30152]={2,4,8,11}, [30153]={19,22,23,36}, [30154]={4,7,21,36},
    [30155]={1,6,12,24}, [30156]={6,9,12,36}, [30157]={5,11,23,34},
    [30158]={3,8,15,35}, [30159]={15,19,21,24}, [30160]={1,3,7,37},
    [30161]={2,3,11,21}, [30162]={5,10,11,15}, [30163]={1,5,9,12},
    [30164]={1,3,5,19}, [30165]={2,16,22,34}, [30166]={1,15,20,33},
    [77581]={10,16,21,37}, [77583]={8,9,25,29}, [77584]={22,24,30,33},
    [77585]={1,27,29,33}, [77587]={6,26,28,29}, [77589]={23,26,27,38},
    [77590]={2,25,28,30}, [77591]={7,9,25,30},
    [139019]={23,25,29,37}, [139020]={7,24,26,30},
    [150669]={4,21,32,38}, [150670]={2,3,25,32}, [150671]={3,16,23,31},
    [150672]={1,28,32,35}, [150731]={5,27,30,31}, [150789]={22,26,29,31},
    [224357]={11,31,33,37}, [224358]={12,20,30,34},
    [224359]={5,21,31,35}, [224360]={8,30,34,38}
}
local aliases = { [13]=11, [14]=12, [17]=15, [18]=36 }
local function normal(n)
    if n and n >= 1 and n <= 38 and n == math.floor(n) then return aliases[n] or n end
end
function W.effectKey(a,b,c)
    a,b,c = normal(a),normal(b),normal(c)
    if not a or not b or not c or a==b or b==c or a==c then return nil end
    if a>b then a,b=b,a end
    if b>c then b,c=c,b end
    if a>b then a,b=b,a end
    return a*65536 + b*256 + c
end
function W.decode(n)
    if n and n>0 then
        return W.effectKey(math.floor(n/65536)%64, math.floor(n/256)%64, n%64)
    end
end
function W.key(kind, effects)
    if W.solvent[kind] and effects then return kind.."/"..effects end
end
function W.readWrit(link)
    local data = link and link:match("|H%d+:item:([^|]+)|h")
    if not data then return end
    local field, v = 0, {}
    for x in (data..":"):gmatch("([^:]*):") do
        field=field+1
        if field>=7 then v[field]=tonumber(x) end
        if field==10 then break end
    end
    local fx=W.effectKey(v[8],v[9],v[10])
    local key=W.key(v[7],fx)
    if key then return key,v[7],fx end
end

-- Index only triples that produce exactly three effects. Opposites are
-- consecutive odd/even IDs. A single opposing trait cancels two matches.
local ids, index, cursor = {}, {}, 1
for id in pairs(W.traits) do ids[#ids+1]=id end
table.sort(ids)
local counts = {}
local function change(id,delta)
    local t=W.traits[id]
    for i=1,4 do
        local effect=t[i]
        counts[effect]=(counts[effect] or 0)+delta
    end
end
local function indexTriple(a,b,c)
    local x,y,z
    for odd=1,37,2 do
        local diff=(counts[odd] or 0)-(counts[odd+1] or 0)
        if diff>=2 or diff<=-2 then
            local t=diff>0 and odd or odd+1
            if not x then x=t elseif not y then y=t elseif not z then z=t else return end
        end
    end
    if not z then return end
    local key=W.effectKey(x,y,z)
    if not index[key] then index[key]={} end
    local list=index[key]
    list[#list+1]={a,b,c}
end
-- Spread the one-time combination search over frames on console.
function W.buildSlice(size)
    for i=cursor,min(#ids-2,cursor+size-1) do
        change(ids[i],1)
        for j=i+1,#ids-1 do
            change(ids[j],1)
            for k=j+1,#ids do
                change(ids[k],1)
                indexTriple(ids[i],ids[j],ids[k])
                change(ids[k],-1)
            end
            change(ids[j],-1)
        end
        change(ids[i],-1)
        cursor=i+1
    end
    W.indexed=cursor>#ids-2
    return W.indexed
end
function W.recipes(key) return index[key] end

-- Prioritise stock already owned. Break ties by consolidating purchases,
-- avoiding scarce reagents, then falling back to stable ascending item IDs.
local scarce = {[30164]=2,[139019]=3,[139020]=2,[150671]=3,[150731]=3,[150789]=2}
local function choose(group,stock,used)
    local best,score
    for _,r in ipairs(group.options) do
        local cost=0
        for j=1,3 do
            local id=r[j]
            local need=used[id] or 0
            local have=stock[id] or 0
            if need>=have then
                cost=cost+10000
                if need==have then cost=cost+500 end
            else
                cost=cost-min(15,have-need)
            end
            cost=cost+(scarce[id] or 0)*60
        end
        if not score or cost<score then best,score=r,cost end
    end
    return best
end
-- Reserve each finished product once. The trader uses its own subset of
-- the combined shopping list, so a disabled craft cannot spend gold.
function W.plan(writs,stock,products,yields)
    local plan={groups={},jobs={},need={},shopNeed={},ready={},pending=0,blocked=0,
        total=#writs,stock=stock,missing=0,protected=0,counts={},todo={},warnings={},writs=writs}
    local groups={}
    for _,w in ipairs(writs) do
        local options=index[w.fx]
        local k=w.craft
        plan.counts[k]=(plan.counts[k] or 0)+1
        if w.protected then
            plan.protected=plan.protected+1
        elseif not w.key or (not options and not w.spec) then
            plan.blocked=plan.blocked+1
            plan.warnings[#plan.warnings+1]=w.reason or "Check writ details"
        else
            local g=groups[w.key]
            if not g then
                g={key=w.key,kind=w.kind,fx=w.fx,options=options,writs={},spec=w.spec,craft=k,
                   units=w.units,solvent=W.solvent[w.kind],yield=w.spec and w.spec.yield or yields[w.kind]}
                groups[w.key]=g
                plan.groups[#plan.groups+1]=g
            end
            g.writs[#g.writs+1]=w
        end
    end
    table.sort(plan.groups,function(a,b)
        local n,m=a.options and #a.options or 0,b.options and #b.options or 0
        if n~=m then return n<m end
        return a.key<b.key
    end)
    local function reserve(g,id,n,upgrade)
        plan.need[id]=(plan.need[id] or 0)+n
        if W.sv[g.craft.."Shop"] and (upgrade or not g.spec or g.spec.known) then
            plan.shopNeed[id]=(plan.shopNeed[id] or 0)+n
        end
    end
    for _,g in ipairs(plan.groups) do
        if g.spec and g.spec.gear then
            table.sort(g.writs,function(a,b)
                if (a.piece~=nil)~=(b.piece~=nil) then return not a.piece end
                return a.slot<b.slot
            end)
        end
        local made=products[g.key] or 0
        local filled=min(#g.writs,math.floor(made/g.units))
        for i=1,filled do plan.ready[#plan.ready+1]=g.writs[i] end
        local pending=#g.writs-filled
        plan.pending=plan.pending+pending
        if pending>0 then plan.todo[g.craft]=(plan.todo[g.craft] or 0)+pending end
        local times=max(0,ceil((#g.writs*g.units-made)/g.yield))
        if times>0 and g.spec and g.spec.gear then
            -- Assign a partially upgraded piece only to its original seal.
            -- Finished pieces cover the remaining seals first.
            for i=filled+1,#g.writs do
                W.planGear(plan,g,g.writs[i],reserve)
            end
        elseif times>0 and g.spec then
            if g.spec.warning then plan.warnings[#plan.warnings+1]=g.spec.warning end
            for _,part in ipairs(g.spec.parts) do reserve(g,part.id,part.n*times) end
            if g.spec.known then plan.jobs[#plan.jobs+1]={group=g,count=times} end
        elseif times>0 then
            local byRecipe={}
            for i=1,times do
                local r=choose(g,stock,plan.need)
                local job=byRecipe[r]
                if not job then
                    job={group=g,ingredients={g.solvent,r[1],r[2],r[3]},count=0}
                    byRecipe[r]=job
                    plan.jobs[#plan.jobs+1]=job
                end
                job.count=job.count+1
                for _,id in ipairs(job.ingredients) do reserve(g,id,1) end
            end
        end
    end
    for id,n in pairs(plan.need) do plan.missing=plan.missing+max(0,n-(stock[id] or 0)) end
    return plan
end
function W.shopPlan(p)
    if not p.shopNeed then return p end
    return {stock=p.stock,need=p.shopNeed}
end
