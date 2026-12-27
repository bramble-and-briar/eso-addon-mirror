-- Bulk edits use the filtered model, never the recycled on-screen row controls.
local A=AddonProfilesCN
local U,T=A.panel,A.T
local fields={"states","picks","enables","libEdits","pinExceptions"}
local function copy(t)
    if not t then return end
    local c={}
    for k,v in pairs(t) do c[k]=v end
    return c
end
local function snapshot(p)
    if p.original then return copy(U.pending) end
    local draft=copy(p)
    for _,key in ipairs(fields) do draft[key]=copy(p[key]) end
    return draft
end
local function install(p,draft)
    if p.original then U.pending=draft return end
    for _,key in ipairs(fields) do p[key]=draft[key] end
end

function A.checked(p,e)
    if U.tab==1 then return p.picks[e.id] and not U.plan.want[e.id] or false end
    if U.tab==5 then return p.enables and p.enables[e.id] or false end
    return U.plan.want[e.id]
end
function A.rangeBounds(e)
    if not U.anchor or e.id==U.anchor.id or not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    local first,last
    for i,item in ipairs(U.list) do
        if item.id==U.anchor.id then first=i end
        if item.id==e.id then last=i end
    end
    if first and last then return math.min(first,last),math.max(first,last) end
end

-- Defer all writes to the profile until the requested changes have been
-- resolved together. Enabling a consumer always wins over disabling its provider.
function A.stageBatch(mode,first,last)
    local p,g=A.profile(),A.g
    local off,on,blocked={},{},{}
    local n=0
    for i=first or 1,last or #U.list do
        local e=U.list[i]
        local old=A.checked(p,e)
        local nextCheck=mode=="all"
        if mode=="invert" then nextCheck=not old
        elseif mode=="range" then nextCheck=U.anchor.checked end
        if old~=nextCheck then
            n=n+1
            local enable=nextCheck
            if U.tab==1 then enable=not enable end
            if enable then on[#on+1]=e
            elseif A.pinned(p,e.id) then blocked[e.id]=true
            else off[#off+1]=e end
        end
    end
    local function stage()
        local d=snapshot(p)
        local function edit(e,value)
            if U.tab==5 then A.pickEnable(d,e,value)
            elseif p.original then
                if value then A.enableCurrent(g,d,e) else d[e.id]=false end
            elseif U.tab==1 and value then
                d.states[e.id],d.picks[e.id]=true,nil
            else A.edit(d,e,value,U.tab==1) end
        end
        for _,e in ipairs(off) do if not blocked[e.id] then edit(e,false) end end
        for _,e in ipairs(on) do edit(e,true) end
        return d,p.original and A.planCurrent(g,d) or A.plan(g,d)
    end
    local draft,result=stage()
    if #off>0 and U.tab~=5 then
        -- Include known optional libraries still in use, and their own
        -- requirements. They should only be disconnected by a single explicit click.
        local keep={}
        local function visit(e)
            if not e or keep[e.id] then return end
            keep[e.id]=true
            for _,d in ipairs(e.req) do visit(g.by[d.id]) end
            for _,id in ipairs((A.optional or {})[e.id] or {}) do
                local dep=g.by[id]
                if dep and dep.lib and U.plan.want[id] then visit(dep) end
            end
        end
        for _,e in ipairs(g.all) do if result.want[e.id] then visit(e) end end
        local retry=false
        for _,e in ipairs(off) do
            if keep[e.id] then blocked[e.id]=true retry=true end
        end
        if retry then draft,result=stage() end
    end
    local held,closing=0,{}
    for _ in pairs(blocked) do held=held+1 end
    if U.tab==4 and result.stale then
        for _,e in ipairs(off) do
            if not result.want[e.id] then closing[#closing+1]=e end
        end
    end
    return {profile=p,draft=draft,count=n-held,held=held,closing=closing}
end

function A.acceptBatch(batch)
    local p=batch.profile
    if batch.count>0 then
        if not p.original then U.batchUndo={p=p,before=snapshot(p)} end
        install(p,batch.draft)
    end
    local s=T("已调整 "..batch.count.." 项","Changed "..batch.count)
    if batch.held>0 then
        s=s..T("，已保留 "..batch.held.." 个常开或仍被引用的项目。","  ·  Kept "..batch.held.." pinned or needed items.")
    else
        s=s..T("。游戏开关尚未改变。","  ·  Game switches unchanged.")
    end
    return s
end
function A.undoBatch()
    local u=U.batchUndo
    U.batchUndo=nil
    if u and u.p==A.profile() then install(u.p,u.before) end
end
