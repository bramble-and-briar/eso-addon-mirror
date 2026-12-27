-- Keep one account-wide history of internal add-on names. A name is either
-- pending ("new") or already handled (true), even across uninstalls.
local A=AddonProfilesCN
local T=A.T
local function ready(g)
    return g and g.enabled and not g.error and g.by and g.by[A.key] and g.by[A.key].on
        and g.all and g.plugins and #g.all==GetAddOnManager():GetNumAddOns()
end

function A.scanNew(g)
    local found={}
    if not A.settings or not ready(g) then return found end
    local history=A.settings.discovery or {}
    local ids=history.ids or {}
    for _,e in ipairs(g.plugins) do
        if ids[e.id]==nil then
            if history.initialized then
                ids[e.id]="new"
                found[#found+1]=e
            else
                ids[e.id]=true
            end
        end
    end
    -- ESO may drop an empty table on logout. A valid first scan with only
    -- Addon Profiles installed must still count as an established baseline.
    history.ids,history.initialized=ids,true
    A.settings.discovery=history
    return found
end

local function pending(id)
    local history=A.settings and A.settings.discovery
    return history and history.ids and history.ids[id]=="new"
end

function A.pendingNew(g)
    local rows={}
    if not ready(g) then return rows end
    -- A.read already sorts the non-library, non-self list by title and ID.
    for _,e in ipairs(g.plugins) do
        if pending(e.id) then rows[#rows+1]=e end
    end
    return rows
end

function A.dismissNewItem(id)
    if not pending(id) then return false end
    A.settings.discovery.ids[id]=true
    return true
end

-- A blank cell leaves this profile alone. Index by stable UID, never by the
-- profile's visual position. A draft cannot cross personal/shared scopes.
local scopes=setmetatable({},{__mode="k"})
function A.newChoices(g,rows)
    local choices={}
    scopes[choices]=A.db
    for _,e in ipairs(rows or A.pendingNew(g)) do
        local cells={}
        choices[e.id]=cells
        local group=A.classify(e)
        if group=="pve" or group=="pvp" or group=="life" then
            for _,p in ipairs(A.db.profiles) do
                if A.pinned(p,e.id) or (p.enables and p.enables[e.id]) then
                    cells[p.uid]=true
                elseif p.picks[e.id] or (p.pinExceptions and p.pinExceptions[e.id]) then
                    cells[p.uid]=false
                elseif p.states[e.id]~=nil then
                    cells[p.uid]=p.states[e.id]
                else
                    cells[p.uid]=p.scene==group
                end
            end
        end
    end
    return choices
end

-- Stage only fields edited by A.edit. Keep the live profile objects and the
-- original backup intact until all selected items pass dependency checks.
local fields={"states","picks","enables","libEdits","pinExceptions"}
local function stage(g,p,edits,check)
    local draft={}
    for _,k in ipairs(fields) do
        if p[k] then
            draft[k]={}
            for id,v in pairs(p[k]) do draft[k][id]=v end
        end
    end
    for id,on in pairs(edits) do
        if not on and not A.pinned(p,id) then A.edit(draft,g.by[id],false) end
    end
    -- Do the enables last so a selected add-on's requirements always win.
    for id,on in pairs(edits) do
        if on then A.edit(draft,g.by[id],true) end
    end
    local plan=A.plan(g,draft)
    local needed={}
    local function visit(e)
        if not e or needed[e.id] then return end
        needed[e.id]=true
        for _,dep in ipairs(e.req) do visit(g.by[dep.id]) end
    end
    for _,e in ipairs(g.all) do
        if plan.want[e.id] then visit(e) end
    end
    local kept=0
    for id,on in pairs(edits) do
        if on or needed[id] then
            check[id]=true
            if not on then
                kept=kept+1
                if not A.pinned(p,id) then A.edit(draft,g.by[id],true) end
            end
        end
    end
    return draft,kept
end

function A.saveNewChoices(g,choices)
    local changed=T("插件或配置已改变，请重新打开新插件列表。","Add-ons or profiles changed. Reopen the new add-ons list.")
    if not ready(g) or type(choices)~="table" or (scopes[choices] and scopes[choices]~=A.db) then
        return false,changed
    end
    local current=A.read()
    if not ready(current) then return false,current.error or changed end
    for _,e in ipairs(g.all) do
        local now=current.by[e.id]
        if not now or now.lib~=e.lib or now.on~=e.on or now.version~=e.version then return false,changed end
    end
    local profiles,edits,done={},{},{}
    for _,p in ipairs(A.db.profiles) do profiles[p.uid]=p end
    for id,cells in pairs(choices) do
        if type(cells)~="table" then return false,changed end
        if next(cells) then
            local e=current.by[id]
            if not e or e.lib or id==A.key or not pending(id) then return false,changed end
            for uid,on in pairs(cells) do
                local p=profiles[uid]
                if not p or type(on)~="boolean" then return false,changed end
                edits[p]=edits[p] or {}
                edits[p][id]=on
            end
            done[#done+1]=id
        end
    end
    if #done==0 then return true,0,0 end

    -- Resolve the union of all selected roots through Core's full dependency
    -- validator. Ignore unrelated broken add-ons already in a user's profile.
    local check,staged,kept={},{},0
    for _,e in ipairs(current.all) do check[e.id]=false end
    local previous=A.g
    A.g=current
    for p,cells in pairs(edits) do
        local draft,n=stage(current,p,cells,check)
        staged[p],kept=draft,kept+n
    end
    A.g=previous
    local plan=A.plan(current,{current=true,states=check})
    if #plan.issues>0 then return false,plan.issues[1] end
    for p,draft in pairs(staged) do
        for _,k in ipairs(fields) do p[k]=draft[k] end
    end
    for _,id in ipairs(done) do A.dismissNewItem(id) end
    return true,#done,kept
end
