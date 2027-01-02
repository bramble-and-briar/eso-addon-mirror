-- The game remains the authority for installed add-ons, hard dependencies and versions.
AddonProfilesCN = { name = "AddonProfilesCN", key = "addonprofilescn" }
local A = AddonProfilesCN
A.lang="zh"
local function T(zh,en)
    if A.lang=="en" then return en end
    return zh
end
A.T=T
A.groups={}
function A.defaultName(serial)
    return T("配置","Profile ")..serial
end
function A.profileName(p)
    if p.original then return T("原始配置","Original") end
    if p.defaultName or (p.defaultName==nil and p.uid and p.name=="配置"..p.uid) then
        return A.defaultName(p.uid)
    end
    return p.name
end
A.scenes = {"life", "pve", "pvp"}
local function clean(s)
    return (tostring(s or ""):gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]","")
        :gsub("|[tT].-|[tT]",""):gsub("|",""):gsub("%s+"," "):gsub("^ ",""):gsub(" $",""))
end
A.clean = clean
local function snapshot(g)
    local t = {}
    for _,e in ipairs(g.all) do t[e.id] = e.on end
    return t
end
A.snapshot = snapshot
local function graphStamp(e)
    local t={tostring(e.version or 0)}
    for _,d in ipairs(e.req) do t[#t+1]=d.id..">="..d.min end
    for _,k in ipairs((A.optional or {})[e.id] or {}) do t[#t+1]="?"..k end
    return table.concat(t,"|")
end
function A.backup(g)
    local copy={states=snapshot(g),graph={}}
    for _,e in ipairs(g.all) do copy.graph[e.id]=graphStamp(e) end
    return copy
end
function A.saveOriginal(g,flags)
    local base=A.backup(g)
    if flags then
        for id,value in pairs(flags) do base.states[id]=value end
    end
    base.name,base.scene,base.original,base.picks="原始配置","original",true,{}
    A.db.original=base
end

function A.read()
    local am = GetAddOnManager()
    local g = {all={}, by={}, plugins={}, libs={}, forced={}, enabled=true}
    if am.AreAddOnsEnabled then g.enabled = am:AreAddOnsEnabled() end
    if am.GetNumForceDisabledAddOns and am.GetForceDisabledAddOnInfo then
        for i=1,am:GetNumForceDisabledAddOns() do
            local n = am:GetForceDisabledAddOnInfo(i)
            if type(n)=="string" then g.forced[n:lower()]=true end
        end
    end
    for i=1,am:GetNumAddOns() do
        local n,t,author,desc,on,state,old,lib = am:GetAddOnInfo(i)
        if n and n~="" then
            local id = n:lower()
            if g.by[id] then g.error=T("游戏返回重复的插件标识，已暂停切换：","Duplicate add-on ID. Cannot apply changes to ")..n end
            local e={id=id,name=n,title=clean(t),author=clean(author),description=clean(desc),old=old==true,
                on=on==true,state=state,lib=lib==true,index=i,req={},
                version=am.GetAddOnVersion and am:GetAddOnVersion(i) or nil}
            if id==A.key then e.title=T("插件分类","Addon Profiles")
            elseif e.title=="" then e.title=n end
            g.all[#g.all+1]=e
            g.by[id]=e
            if id~=A.key then
                local list=lib and g.libs or g.plugins
                list[#list+1]=e
            end
            for j=1,am:GetAddOnNumDependencies(i) do
                local dn,exists,_,min,version = am:GetAddOnDependencyInfo(i,j)
                dn=dn or "?"
                e.req[#e.req+1]={id=dn:lower(),name=dn,missing=exists==false,
                    min=tonumber(min) or 0,version=tonumber(version) or 0}
            end
        end
    end
    local function sortNames(a,b)
        if a.title:lower()==b.title:lower() then return a.id<b.id end
        return a.title:lower()<b.title:lower()
    end
    table.sort(g.plugins,sortNames)
    table.sort(g.libs,sortNames)
    return g
end

function A.autoCategory(e)
    local known=A.catalog[e.id] or (A.online or {})[e.id]
    if known and known.group~="unknown" then
        if A.lang=="en" then
            return known.group,(A.reasonEnglish or {})[known.reason] or A.groups[known.group] or "Catalog match"
        end
        return known.group,known.reason
    end
    return "unknown",T("待你确认用途","Needs a category")
end

function A.classify(e)
    local override=A.db.tags[e.id]
    if not override then return A.autoCategory(e) end
    local group,why=A.autoCategory(e)
    if group=="unknown" then why=T("手动分类","Custom category") end
    return override,why
end

function A.newProfile(g,scene,name)
    local db=A.db
    db.serial=db.serial+1
    local p={uid=db.serial, name=name or A.defaultName(db.serial), scene=scene,
        defaultName=name==nil or name==A.defaultName(db.serial),
        states=snapshot(g), picks={}}
    db.profiles[#db.profiles+1]=p
    return p
end

-- Up to 1.4.0 the Default profile held every server. Read it without
-- opening it for writes. Each server gets its own copy of shared settings
-- and only its own characters. Leave Default intact for other servers.
local function migrateDefault(data,world)
    if data.migratedFromDefault then return end
    local saved=AddonProfilesCNSV
    local accounts=saved and saved.Default
    local account=accounts and accounts[GetDisplayName()]
    local old=account and account["$AccountWide"]
    if not old then return end

    for _,key in ipairs({"language","accountProfiles","searchHistory","discovery"}) do
        local value=old[key]
        if data[key]==nil and value~=nil then
            data[key]=type(value)=="table" and ZO_DeepTableCopy(value) or value
        end
    end
    local prefix=world.."/"
    for who,db in pairs(old.characters or {}) do
        if type(who)=="string" and who:sub(1,#prefix)==prefix
            and type(db)=="table" and data.characters[who]==nil then
            data.characters[who]=ZO_DeepTableCopy(db)
        end
    end
    -- An intentionally cleared history can be absent after serialization.
    data.migratedFromDefault=true
end

function A.init()
    local world=GetWorldName()
    local data=ZO_SavedVars:NewAccountWide("AddonProfilesCNSV",1,nil,{characters={}},world)
    migrateDefault(data,world)
    A.settings=data
    if data.language~="en" and data.language~="zh" then
        local gameLanguage=GetCVar and GetCVar("language.2") or ""
        data.language=gameLanguage:lower():sub(1,2)=="en" and "en" or "zh"
    end
    A.lang=data.language
    A.groups={life=T("采集制造","Crafting"),pve="PVE",pvp="PVP",common=T("通用","General"),
        unknown=T("未分类","Untagged"),original=T("当前开关与备份","Live & backup")}
    local who=world.."/"..tostring(GetCurrentCharacterId())
    if not data.characters[who] then
        data.characters[who]={profiles={},tags={},pins={},serial=0,selected=0}
    end
    A.db=data.characters[who]
    A.db.tags=A.db.tags or {}
    A.db.pins=A.db.pins or {}
    A.db.profiles=A.db.profiles or {}
    A.db.serial=A.db.serial or 0
    A.db.selected=A.db.selected or 0
    A.g=A.read()
    if not A.db.original then
        A.saveOriginal(A.g)
    end
    if #A.db.profiles==0 then
        for _,s in ipairs({"pve","pvp","life"}) do A.newProfile(A.g,s) end
    end
    A.db.selected=math.min(A.db.selected,#A.db.profiles)
    if A.initScopes then A.initScopes(A.db) end
end

function A.profile() return A.db.profiles[A.db.selected] or A.db.original end

function A.pinned(p,id,scope)
    return not p.original and (scope or A.db).pins[id] and not (p.pinExceptions and p.pinExceptions[id])
end

-- Walk the declared required edges in reverse. The display also lists optional
-- integrations, which must never cause a working add-on to be switched off.
function A.affected(g,flags,root)
    local linked,optional,seen={root},{},{[root.id]=true}
    local parents={}
    for _,e in ipairs(g.all) do
        if flags[e.id] and e.id~=A.key then
            for _,d in ipairs(e.req) do
                parents[d.id]=parents[d.id] or {}
                table.insert(parents[d.id],e)
            end
        end
    end
    local i=1
    while i<=#linked do
        for _,e in ipairs(parents[linked[i].id] or {}) do
            if not seen[e.id] then
                seen[e.id]=true
                linked[#linked+1]=e
            end
        end
        i=i+1
    end
    for _,e in ipairs(g.all) do
        if flags[e.id] and not seen[e.id] then
            for _,id in ipairs((A.optional or {})[e.id] or {}) do
                if seen[id] then optional[#optional+1]=e break end
            end
        end
    end
    return linked,optional
end

-- Rechecking an item clears earlier manual shutdowns along its required
-- dependency chain. Do not wake other consumers of a shared library.
function A.enableCurrent(g,changes,root)
    local seen={}
    local function visit(e)
        if not e or seen[e.id] then return end
        seen[e.id]=true
        if changes[e.id]==false then changes[e.id]=nil end
        for _,d in ipairs(e.req) do visit(g.by[d.id]) end
    end
    visit(root)
    changes[root.id]=true
end

-- Reading the original card is independent of the saved restore target. Never
-- project a profile or resolve disabled dependencies onto the current flags.
function A.currentView(g)
    local r={live=true,want=snapshot(g),why={},used={},issues={},changes={},
        up=0,down=0,libsOff=0,kept=0,pluginsOn=0,libsOn=0,different=0}
    if not g.enabled then r.issues[1]=T("游戏插件总开关已关闭，列表显示各项的勾选。","Add-ons are off globally. Individual choices are shown.") end
    if g.error then r.issues[#r.issues+1]=g.error end
    local saved=A.db.original.states
    for _,e in ipairs(g.all) do
        if e.id~=A.key and saved[e.id]~=nil and saved[e.id]~=e.on then
            r.different=r.different+1
        end
        if e.on then
            if e.lib then r.libsOn=r.libsOn+1
            elseif e.id~=A.key then r.pluginsOn=r.pluginsOn+1 end
            local seen={}
            local function record(id)
                if not seen[id] and g.by[id] then
                    seen[id]=true
                    local list=r.used[id] or {}
                    list[#list+1]=e
                    r.used[id]=list
                end
            end
            for _,d in ipairs(e.req) do record(d.id) end
            for _,id in ipairs((A.optional or {})[e.id] or {}) do
                if r.want[id] and g.by[id].lib then record(id) end
            end
        end
    end
    for _,e in ipairs(g.libs) do
        local users=r.used[e.id]
        r.why[e.id]=users and T(#users.." 项引用 · "..users[1].title,
            #users==1 and ("Used by "..users[1].title) or ("Used by "..#users.." add-ons")) or T("未发现引用","No references")
    end
    return r
end

-- Only the visible original list polls for changes. Rebuild dependency data
-- on demand and leave draft profiles and confirmation screens alone.
function A.switchesChanged(g)
    local am=GetAddOnManager()
    if am:GetNumAddOns()~=#g.all or (am.AreAddOnsEnabled and am:AreAddOnsEnabled()~=g.enabled) then return true end
    for _,e in ipairs(g.all) do
        local name,_,_,_,on=am:GetAddOnInfo(e.index)
        if name~=e.name or (on==true)~=e.on then return true end
    end
    return false
end

-- Walk only the ancestry of a removed root. An unrelated enabled library is never
-- a cleanup candidate. Optional edges preserve a previously enabled library only.
local function candidates(g,desired,manual)
    local marked,visited={},{}
    local function visit(e)
        if not e or visited[e.id] then return end
        visited[e.id]=true
        if e.lib then marked[e.id]=true end
        for _,d in ipairs(e.req) do visit(g.by[d.id]) end
        for _,id in ipairs((A.optional or {})[e.id] or {}) do
            local dep=g.by[id]
            if dep and dep.lib and dep.on then visit(dep) end
        end
    end
    for _,e in ipairs(g.plugins) do
        if e.on and not desired[e.id] then visit(e) end
    end
    if manual then
        for _,e in ipairs(g.libs) do
            if e.on and manual[e.id]==false then visit(e) end
        end
    end
    return marked
end

local function diff(g,r)
    r.up,r.down,r.libsOff,r.kept=0,0,0,0
    r.changes={}
    for _,e in ipairs(g.all) do
        local id=e.id
        if e.lib and r.candidate[id] and e.on and r.want[id] then r.kept=r.kept+1 end
        if r.want[id]~=e.on then
            if r.want[id] then r.up=r.up+1 else
                r.down=r.down+1
                if e.lib then r.libsOff=r.libsOff+1 end
            end
            r.changes[#r.changes+1]=e
        end
    end
    table.sort(r.changes,function(a,b)
        if a.lib~=b.lib then return b.lib end
        return a.id<b.id
    end)
    return r
end

function A.plan(g,p,restore,scope)
    restore=restore or p.original
    local r={want={},why={},used={},candidate={},issues={},restore=restore,original=p.original,base=snapshot(g)}
    local want,used=r.want,r.used
    local manual=p.current and p.states or p.libEdits or {}
    local function issue(s) r.issues[#r.issues+1]=s end
    if not g.enabled then issue(T("请先在游戏设置中启用插件总开关","Turn on add-ons in the game settings first.")) end
    if g.error then issue(g.error) end
    if not g.by[A.key] then issue(T("未找到插件分类，已阻止切换","Cannot find Addon Profiles. No changes made.")) end
    for _,e in ipairs(g.all) do want[e.id]=false end
    local function target(e)
        local id=e.id
        if id==A.key or (not restore and not p.current and (A.pinned(p,id,scope) or (p.enables and p.enables[id]))) then return true end
        local on=p.states[id]
        if on==nil then return e.on end -- never silently drop newly installed entries
        return on
    end
    if restore then
        -- Exact pre-apply flags, including intentionally inactive / broken items.
        for _,e in ipairs(g.all) do
            want[e.id]=target(e)
            if want[e.id] and not e.on and g.forced[e.id] then issue(e.name..T(" 已被游戏禁用"," is disabled by the game")) end
            r.why[e.id]=p.original and T("已保存的原始备份","Original backup") or T("上次切换前的原始状态","Before last switch")
        end
        -- A newly installed or updated consumer must not lose an enabled
        -- dependency to an older snapshot. Preserve such dependencies.
        local seen={}
        local function protect(e)
            if seen[e.id] then return end
            seen[e.id]=true
            local function keep(dep)
                if dep and dep.on and not want[dep.id] then
                    want[dep.id]=true
                    r.why[dep.id]=T("保留给 ","Kept for ")..e.title
                end
                if dep and want[dep.id] then protect(dep) end
            end
            for _,d in ipairs(e.req) do keep(g.by[d.id]) end
            for _,id in ipairs((A.optional or {})[e.id] or {}) do keep(g.by[id]) end
        end
        for _,e in ipairs(g.all) do
            if want[e.id] and (p.states[e.id]==nil or (p.graph and p.graph[e.id]~=graphStamp(e))) then
                protect(e)
            end
        end
        return diff(g,r)
    end

    local done,visiting,usedSets={},{},{}
    local function need(e,parent,optional,unchanged)
        local id=e.id
        if parent then
            used[id]=used[id] or {}
            usedSets[id]=usedSets[id] or {}
            if not usedSets[id][parent.id] then
                local list=used[id]
                list[#list+1]=parent
                usedSets[id][parent.id]=true
                r.why[id]=(optional and T("可选 · ","Optional · ") or T("需要 · ","Required by "))..list[1].title
                if #list>1 then r.why[id]=T(#list.." 项共用 · "..list[1].title,"Used by "..#list.." add-ons") end
            end
        end
        if visiting[id] then issue(e.name..T(" 存在循环依赖"," has a dependency cycle")) return end
        -- A root which is already checked may have disabled requirements. Do
        -- not wake that unrelated tree on a no-op. A new consumer always wins.
        if done[id]=="full" or (done[id] and unchanged) then return end
        visiting[id],want[id]=true,true
        if g.forced[id] then issue(e.name..T(" 已被游戏禁用"," is disabled by the game")) end
        for _,d in ipairs(e.req) do
            local dep=g.by[d.id]
            if not dep or d.missing then
                issue(e.name..T(" 缺少 "," needs ")..d.name)
            else
                if d.min>d.version then issue(e.name..T(" 需要 "," requires ")..d.name.." ≥ "..d.min) end
                if not unchanged or dep.on or p.states[dep.id] then need(dep,e,false,unchanged and dep.on) end
            end
        end
        done[id],visiting[id]=unchanged and "baseline" or "full",nil
    end
    if g.by[A.key] then need(g.by[A.key]) end
    for _,e in ipairs(g.plugins) do
        if target(e) then
            local suggested=p.enables and p.enables[e.id]
            need(e,nil,false,e.on and not (p.current and p.states[e.id]) and not suggested)
            if suggested and A.classify(e)==p.scene then r.why[e.id]=T("已选开启建议","Selected suggestion") end
        end
    end
    r.candidate=candidates(g,want,manual)
    for _,e in ipairs(g.libs) do
        if manual[e.id] then need(e,nil,false,false)
        elseif e.on and not r.candidate[e.id] then need(e,nil,false,true) end
    end
    -- A work queue avoids treating optional A <-> B associations as a hard cycle.
    local optionalSeen={}
    local function keepOptional()
        local changed=true
        while changed do
            changed=false
            for _,e in ipairs(g.all) do
                if want[e.id] and not optionalSeen[e.id] then
                    optionalSeen[e.id]=true
                    changed=true
                    for _,id in ipairs((A.optional or {})[e.id] or {}) do
                        local dep=g.by[id]
                        if dep and dep.lib and manual[id]~=false and (dep.on or (not e.on and p.states[id])) then
                            need(dep,e,true,dep.on)
                        end
                    end
                end
            end
        end
    end
    keepOptional()
    -- The in-game API omits optional edges. After an unindexed install/update
    -- keep candidates if an active add-on's optional manifest is no longer known.
    for _,e in ipairs(g.all) do
        if want[e.id] and e.id~=A.key then
            local v=(A.scannedVersions or {})[e.id]
            if v==nil or (e.version and e.version~=v and (v>0 or e.version>0)) then r.stale=e.name break end
        end
    end
    if r.stale then
        for _,e in ipairs(g.libs) do
            if e.on and manual[e.id]~=false and r.candidate[e.id] and not want[e.id] then
                need(e,nil,false,true)
                r.why[e.id]=T("可选依赖待核实","May be shared")
                r.held=(r.held or 0)+1
            end
        end
        keepOptional()
    end
    for _,e in ipairs(g.libs) do
        if manual[e.id]~=nil and want[e.id]==manual[e.id] then
            r.why[e.id]=want[e.id] and T("手动勾选","Enabled manually") or T("已取消勾选","Unchecked")
        elseif not want[e.id] and e.on then r.why[e.id]=T("已无保留项使用","No longer needed")
        elseif not r.why[e.id] then r.why[e.id]=e.on and T("独立启用，保持原状","Kept as enabled") or T("未使用","Unused") end
    end
    return diff(g,r)
end

-- Original-view edits are sparse, character-local, and never stored in the
-- backup or custom profiles. A fresh scan supplies every untouched switch.
function A.planCurrent(g,edits)
    local states={}
    for id,value in pairs(edits) do
        if g.by[id] and id~=A.key then states[id]=value end
    end
    local r=A.plan(g,{current=true,states=states})
    r.current=states
    for _,e in ipairs(r.changes) do
        if states[e.id]==r.want[e.id] then
            r.why[e.id]=r.want[e.id] and T("手动勾选","Enabled manually") or T("手动取消勾选","Disabled manually")
        end
    end
    return r
end

function A.isSuggestion(p,e,r)
    if p.original then return false end
    local group=A.classify(e)
    return not A.db.pins[e.id] and group~="common" and group~="unknown" and group~=p.scene
        and (r.want[e.id] or p.picks[e.id])
end

function A.isEnableSuggestion(p,e,r)
    return not p.original and not A.pinned(p,e.id) and A.classify(e)==p.scene
        and (not r.want[e.id] or (p.enables and p.enables[e.id]))
end

-- A recommendation is a reversible addition to the edited profile. Resolving
-- the graph from these roots also handles multiple recommendations sharing a library.
function A.pickEnable(p,e,selected)
    if p.original or e.lib or e.id==A.key then return end
    p.enables=p.enables or {}
    p.enables[e.id]=selected or nil
    if selected then p.picks[e.id]=nil end
end

-- Editing itself never writes game switches.
function A.edit(p,e,on,suggestion,confirmed)
    if p.original or e.id==A.key then return end
    local todo,seen={e},{}
    while #todo>0 do
        local item=table.remove(todo)
        local k=item.id
        if not seen[k] then
            seen[k]=true
            if item.lib then
                if item==e then
                    p.libEdits=p.libEdits or {}
                    p.libEdits[k]=on
                elseif on and p.libEdits and p.libEdits[k]==false then
                    p.libEdits[k]=nil
                end
                p.states[k]=on
            else
                if p.enables then p.enables[k]=nil end
                if confirmed and not on and A.db.pins[k] then
                    p.pinExceptions=p.pinExceptions or {}
                    p.pinExceptions[k]=true
                elseif on and p.pinExceptions then p.pinExceptions[k]=nil end
                p.states[k]=on
                p.picks[k]=(not on and suggestion) or nil
            end
            if on then
                for _,d in ipairs(item.req) do
                    if A.g.by[d.id] then todo[#todo+1]=A.g.by[d.id] end
                end
            end
        end
    end
end

function A.resetTag(e,group)
    if not e or e.lib or e.id==A.key or (group~=nil and (not A.groups[group] or group=="original")) then return false end
    local before=A.classify(e)
    A.db.tags[e.id]=group
    if A.classify(e)==before then return false end
    -- A disable choice is already in states. Accepted enables are dependency
    -- roots, so retain them even when this item leaves the suggestion list.
    for _,p in ipairs(A.db.profiles) do p.picks[e.id]=nil end
    return true
end

local function same(g,a,b)
    for _,e in ipairs(g.all) do if a[e.id]~=b[e.id] then return false end end
    for id in pairs(a) do if b[id]==nil then return false end end
    return true
end

-- Derive a dependency-first order from the freshly scanned game indices. Disable
-- consumers before providers; enable providers before consumers. Verify each pass.
local function writeFlags(g,flags,expected,progress)
    g=g or A.read()
    if g.error or (expected and not same(g,expected,snapshot(g))) then return false end
    local am=GetAddOnManager()
    local order,seen={},{}
    local function visit(e)
        if not e or seen[e.id] then return end
        seen[e.id]=true
        for _,d in ipairs(e.req) do visit(g.by[d.id]) end
        order[#order+1]=e
    end
    for _,e in ipairs(g.all) do
        if flags[e.id]==nil then return false end
        visit(e)
    end
    local function set(e)
        local name,_,_,_,actual=am:GetAddOnInfo(e.index)
        if not name or name:lower()~=e.id then return false end
        if actual~=flags[e.id] then
            if progress then progress.pending=e.id end
            am:SetAddOnEnabled(e.index,flags[e.id])
            if progress then
                progress.flags[e.id]=flags[e.id]
                progress.pending=nil
            end
        end
        return true
    end
    for _,e in ipairs(order) do if flags[e.id] and not set(e) then return false end end
    for i=#order,1,-1 do
        local e=order[i]
        if not flags[e.id] and not set(e) then return false end
    end
    local after=A.read()
    return not after.error and same(after,flags,snapshot(after))
end

-- A cancelled logout must undo just our writes. If the user or another
-- add-on changed the list in the meantime, leave the undo snapshot intact.
function A.revertLogout(after,before)
    return writeFlags(nil,before,after)
end

-- If a game API interrupts the write, check the partial result on the next
-- frame. A later edit or a new inventory must never be overwritten.
local recoveryId=A.name.."RecoverSwitch"
local function applyFlags(g,flags,scope)
    local previous,backup=scope.previous,A.backup(g)
    local progress={flags=snapshot(g)}
    local function recover()
        if scope.previous~=backup or IsUnitInCombat("player") then return end
        local now=A.read()
        if not now.enabled or now.error then return end
        -- The call that stopped the switch may have written its own flag.
        local pending=progress.pending
        if pending and now.by[pending] then progress.flags[pending]=now.by[pending].on end
        if writeFlags(now,backup.states,progress.flags) then scope.previous=previous end
    end
    if not EVENT_MANAGER:RegisterForUpdate(recoveryId,0,recover,true) then
        return false,T("请稍后重试切换。","Please try switching again in a moment.")
    end
    scope.previous=backup
    local applied=writeFlags(g,flags,nil,progress)
    EVENT_MANAGER:UnregisterForUpdate(recoveryId)
    if applied then return true end
    if not writeFlags(nil,backup.states) then
        return false,T("回退未完成，请检查游戏插件列表或使用还原","Rollback incomplete. Check the add-on list or use Undo.")
    end
    scope.previous=previous
    return false,T("游戏未接受切换，已恢复原来的开关","The game rejected the switch. Previous settings restored.")
end

function A.commit(review,leaving,scope,index)
    if IsUnitInCombat("player") then return false,T("战斗中不能切换，脱战后再试","Wait until combat ends to switch profiles.") end
    scope=scope or A.db
    local g=A.read()
    local p=scope.profiles[index or scope.selected]
    if not index and not p then p=scope.original end
    if review.restore then p=review.original and scope.original or scope.previous end
    if not p then return false,T("没有可还原的记录","No previous state to restore.") end
    local r=review.current and A.planCurrent(g,review.current) or A.plan(g,p,review.restore,scope)
    if #r.issues>0 then return false,r.issues[1] end
    if not same(g,review.base,r.base) or not same(g,review.want,r.want) then
        return false,T("插件状态已改变，请重新预览","Add-ons changed. Preview again before applying.")
    end
    if #r.changes==0 then return false,T("已经是这套配置","This profile is already active.") end
    local ok,reason=applyFlags(g,r.want,scope)
    if not ok then return false,reason end
    if index then scope.selected=index end
    scope.applied=not review.restore and p.uid or nil
    if not leaving then ReloadUI("ingame") end
    return true
end
