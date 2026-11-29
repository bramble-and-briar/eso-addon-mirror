-- Read-only dashboard: presentation of the last completed character snapshot.
ESOCharacterAudit_UI = {}
local U=ESOCharacterAudit_UI
local VERSION=ESOCharacterAudit_Live.VERSION
local C={gold={.91,.75,.39,1},green={.39,.81,.64,1},amber={.98,.66,.34,1},blue={.43,.73,.94,1},muted={.59,.65,.73,1},white={.91,.94,.97,1},bg={.035,.052,.078,.98},card={.075,.105,.145,1},edge={.19,.24,.32,1}}
local tabs={'Goals','Overview','Character','Sets','Traits','Recipes','Motifs','Collectibles','Progress','Quests','Inventory','Shopping','Zones'}
local function n(v) return type(v)=='number' and v or 0 end
local function str(v) return v==nil and '?' or tostring(v) end
local P=ESOCharacterAudit_Presentation
local function title(v) return tostring(v or 'Unnamed'):gsub('%^%a+','') end
local function sum(k,m,u) return {known=n(k),missing=n(m),unknown=n(u)} end
local function add(t,name,detail,known,action,k,m,u)
    t[#t+1]={name=title(name),detail=detail or '',known=known,action=action,counts=k~=nil and sum(k,m,u) or nil}
end
local function counts(items,field)
    local a,b,c=0,0,0
    for _,v in pairs(items or {}) do if v[field]==true then a=a+1 elseif v[field]==false then b=b+1 else c=c+1 end end
    return a,b,c
end
local function combine(a,k,m,u) a.known=a.known+n(k); a.missing=a.missing+n(m); a.unknown=a.unknown+n(u) end
local function badge(a,tab)
    if a.known+a.missing+a.unknown==0 then return 'No data' end
    if a.missing==0 and a.unknown==0 then return 'Complete' end
    local missing=tab=='Collectibles' and ' locked' or ' missing'
    if a.missing==0 then return a.unknown..' unknown' end
    return a.missing..missing..(a.unknown>0 and (' / '..a.unknown..' unknown') or '')
end
-- Aggregate counts take precedence over their tri-state summary. A nil summary can mean no data.
local function filterMatch(a,mode,hasStatus)
    if mode==0 then return true end
    if a.counts then return mode==1 and a.counts.missing>0 or mode==2 and a.counts.unknown>0 end
    if not hasStatus then return false end
    return mode==1 and a.known==false or mode==2 and a.known==nil
end
local function hasCollectionStatus(tab,detail,a)
    if a.counts or a.goalStatus or a.known~=nil or a.statusField==true then return true end
    if not detail then return false end
    local key=detail.key
    if tab=='Sets' then return key~='piece' end
    if tab=='Traits' or tab=='Recipes' then return true end
    if tab=='Motifs' then return key~='motifhelp' end
    if tab=='Collectibles' then return key~='combinations' end
    if tab=='Progress' then
        return key=='achievements' or key=='quests' or key=='skillQuestList' or (type(key)=='string' and key:match('^lore%d+$')~=nil) or (key=='scribeGrimoires' and a.action~=nil) or (key=='scribeScripts' and a.action~=nil) or (key=='mythics' and a.action~=nil) or a.statusField==true
    end
    return false
end
local function state(a) if a.missing>0 then return false elseif a.unknown>0 or a.known==0 then return nil else return true end end
local function fmt(a) return a.known..' collected / '..(a.known+a.missing+a.unknown)..' reported' end
local function metrics(r)
    local s=r.stickerBook or {}; local v={Sets=sum(s.unlocked,s.missing,s.unknown),Traits=sum(0,0,0),Recipes=sum(0,0,0),Collectibles=sum(0,0,0),Progress=sum(0,0,0)}
    for _,x in pairs(r.crafting or {}) do combine(v.Traits,x.known,x.unknown,x.unavailable) end
    local m=r.motifs or {}; v.Motifs=sum(m.known,m.missing,m.unknown)
    local p=r.recipes or {}; v.Recipes=sum(p.known,p.unknown,p.unavailable)
    local c=r.collectibles or {}; v.Collectibles=sum(c.unlocked,c.locked,c.unknown)
    for _,c1 in pairs((r.lore or {}).categories or {}) do for _,b in pairs(c1.collections or {}) do if not b.hidden then combine(v.Progress,counts(b.books,'known')) end end end
    return v
end
local Storage=ESOCharacterAudit_Storage
local function owned(r,id) return Storage.AllLabels(r,id) end
local function rows(r,tab,detail,now,query)
    local t={}
    local guide=ESOCharacterAudit_Guide
    local I=ESOCharacterAudit_Integrations
    local function price(p) return p and (' | '..I.PriceText(p)) or '' end
    if tab=='Zones' then
        local Z=ESOCharacterAudit_Zones; local Q=ESOCharacterAudit_Quests; local G=ESOCharacterAudit_Goals; local b=Z.Build(r)
        local function region(a,label) if a then add(t,label or a.name,Z.Summary(a),nil,{key='zoneRegion',name=a.name,zoneKey=a.key,parent=detail}) end end
        if not detail then
            add(t,'Smart Farming Planner','Plan one visit using recorded quests, exploration and collection targets.',nil,{key='farmHome',name='Smart Farming Planner'})
            add(t,'Refresh exploration progress','Read ESO Zone Guide for all supported regions; no map switching.',nil,{key='zoneScan',name='Refresh exploration progress'})
            region(b.current,b.current and ('Current zone: '..b.current.name) or nil)
            add(t,'All regions and locations',#b.zones..' named regions / acquisition locations in saved data',nil,{key='zoneList',name='All regions and locations'})
            local scan=r.zoneExplorer or {}; local attempt=r.zoneExplorerAttempt or {}; add(t,'Data coverage & limitations',(scan.reason or 'Exploration not scanned. Quest and set sources use existing saved data.')..' | Zone Guide counts are game-reported; indexed quests are incomplete. DLC access and special sources not verified.'); if attempt.status=='unavailable' and scan.status~='unavailable' then add(t,'Last refresh unavailable',attempt.reason or 'Previous saved progress retained.') end
        elseif detail.key:sub(1,4)=='farm' then
            local F=ESOCharacterAudit_Farming; local S=ESOCharacterAudit_Shopping; local plan=F.Filter(r);local st=F.Settings(r.farming)
            local function view(k,name,zoneKey,parent) return {key=k,name=name,zoneKey=zoneKey,parent=parent} end
            local function pick(p,label) if p then add(t,label or p.zone.name,F.Summary(p),nil,view('farmRegion',p.zone.name,p.zone.key,detail)) end end
            local function change(field,value) return {key='farmSetting',field=field,value=value} end
            if detail.key=='farmHome' then
                local enabled=0;for _,v in ipairs(F.Categories) do if st.categories[v[1]] then enabled=enabled+1 end end
                add(t,'Farming scope',F.ModeLabel(st)..' | '..plan.scopeCount..' locations in scope | '..enabled..' / 5 target categories enabled',nil,view('farmScope','Farming scope',nil,detail))
                pick(plan.current,plan.current and 'Current recorded zone: '..plan.current.zone.name)
                add(t,'Farming priorities',plan.rankedCount..' locations | sorted by saved quests, active quests, then target variety.',nil,view('farmList','Farming priorities',nil,detail))
                add(t,'Storage / shopping / source checks',plan.checkCount..' locations without recorded farming targets.',nil,view('farmChecks','Storage / shopping / source checks',nil,detail))
                if st.mode=='all' and st.categories.maps then add(t,'Unresolved maps / surveys',#plan.unassigned..' location records | check coverage.',nil,view('farmUnmatched','Unresolved maps / surveys',nil,detail));add(t,'Shared / uncertain maps & surveys',#plan.verifyMaps..' location records | check access.',nil,view('farmMapVerify','Shared / uncertain maps & surveys',nil,detail)) end
                if #plan.locked>0 then add(t,'Excluded: DLC locked',#plan.locked..' locations | no farming recommendations',nil,view('farmLocked','DLC locked locations',nil,detail)) end
                if plan.unknownCount>0 then add(t,'Access unknown',plan.unknownCount..' locations in scope | verify access before travel.') end
                add(t,'How to read this plan','Saved snapshot only. Counts are separate, not additive; zone story is a separate exploration category and may overlap quests. No drop, time, travel or profit estimates. DLC lock is checked live; other requirements remain unverified. Check storage and price candidates before farming.')
                if not plan.hasMapLibrary then add(t,'LibTreasure unavailable','Install and enable LibTreasure for coordinate lookup.') end
                add(t,'Data freshness','Refresh Zones, Quests and full character scan when needed. Map/survey locations use LibTreasure item IDs and the unified storage index. Stored items are not ready-to-farm; verify cached stock. Missing library entries remain unresolved.')
            elseif detail.key=='farmScope' then
                for _,v in ipairs(F.Modes) do add(t,v[2],(st.mode==v[1] and 'ACTIVE | ' or '')..(v[1]=='accessible' and 'No DLC lock reported by ESO, or manual confirmation when API status is unknown.' or v[1]=='current' and 'Uses last recorded zone, not live GPS.' or 'Use this zone filter.'),nil,change('mode',v[1])) end
                add(t,'Manage selected zones','Choose any combination of recorded locations.',nil,view('farmSelected','Selected zones',nil,detail))
                add(t,'Manage access confirmations','Mark or remove zones you can enter. Recheck after DLC or ESO Plus changes.',nil,view('farmAccessible','Access confirmations',nil,detail))
                add(t,'Include farming targets','Enable or disable quest, collection, exploration and map categories.',nil,view('farmCategories','Include farming targets',nil,detail))
                add(t,'Reset filters','All zones and all categories; keeps saved zone selections and access confirmations.',nil,change('reset',true))
            elseif detail.key=='farmCategories' then
                for _,v in ipairs(F.Categories) do add(t,v[2],st.categories[v[1]] and 'INCLUDED' or 'EXCLUDED',nil,change('categories',v[1])) end
            elseif detail.key=='farmSelected' or detail.key=='farmAccessible' then
                local field=detail.key=='farmSelected' and 'selected' or 'accessible'
                for _,a in ipairs(b.zones) do add(t,a.name,field=='selected' and (st.selected[a.key] and 'SELECTED' or 'NOT SELECTED') or Z.AccessLabel(plan.access[a.key] or 'unknown',st.accessible[a.key]),nil,change(field,a.key)) end
                if #t==0 then add(t,'No recorded zones','Scan character, quests and exploration first.') end
            elseif detail.key=='farmList' then local rank=0; for _,p in ipairs(plan.zones) do if p.breadth>0 then rank=rank+1; local reason=#p.saved>0 and 'Saved quest priority' or #p.active>0 and 'Active quest priority' or 'Target variety'; add(t,'#'..rank..'  '..p.zone.name,reason..' | '..p.breadth..' target types | '..F.Summary(p),nil,view('farmRegion',p.zone.name,p.zone.key,detail)) end end
                if #t==0 then add(t,'No matching farming priorities','No matching targets. Check Farming scope, enabled categories and scan coverage.') end
            elseif detail.key=='farmChecks' then
                for _,p in ipairs(plan.zones) do if p.breadth==0 then add(t,p.zone.name,#p.storage..' storage | '..#p.buy..' buy/compare | '..#p.verify..' verify source | '..#p.storedMaps..' stored map/survey records',nil,view('farmRegion',p.zone.name,p.zone.key,detail)) end end
                if #t==0 then add(t,'No separate checks','See ranked locations for other storage and shopping targets.') end
            elseif detail.key=='farmLocked' then
                for _,a in ipairs(plan.locked) do add(t,a.name,'DLC LOCKED | ESO reports collectible restriction') end
            elseif detail.key=='farmUnmatched' or detail.key=='farmMapVerify' then
                local items=detail.key=='farmUnmatched' and plan.unassigned or plan.verifyMaps
                for _,x in ipairs(items) do add(t,x.name,F.MapSummary(x),nil,x.waypoint and {key='farmWaypoint',location=x.waypoint} or nil) end
                if #t==0 then add(t,'No recorded matching entries','No evidence in current snapshots; not proof of absence.') end
            else
                local p=plan.by[detail.zoneKey]; if not p then add(t,'Location outside farming scope','Change Farming scope or select a matching location.');return t end
                local sections={{'storage','Check storage first'},{'active','Resume active quests'},{'saved','Saved unfinished quests'},{'quests','Other indexed unfinished quests'},{'activities','Explore unfinished activities'},{'farm','Farm / compare sources'},{'maps','Use carried maps and surveys'},{'storedMaps','Retrieve stored maps and surveys'},{'buy','Compare purchase candidates'},{'verify','Verify acquisition source'}}
                if detail.key=='farmRegion' then
                    for _,v in ipairs(sections) do if #p[v[1]]>0 then add(t,v[2],#p[v[1]]..' recorded '..((v[1]=='maps' or v[1]=='storedMaps') and 'location records' or v[1]=='activities' and 'categories' or 'targets'),nil,view('farm:'..v[1],v[2],p.zone.key,detail)) end end
                    if #t==0 then add(t,'No confirmed targets','No actionable targets in saved data; not proof of completion.') end
                    add(t,'Coverage',p.unknown..' indexed quests with unknown status | '..Z.AccessLabel(p.access,p.manualAccess)..' | Other prerequisites unverified. Buy candidates are not a budget plan; no quote means unknown price.')
                else
                    local k=detail.key:sub(6)
                    for _,x in ipairs(p[k] or {}) do
                        if k=='active' or k=='saved' or k=='quests' then
                            add(t,x.name,Q.Summary(x),nil,{key='questCard',name=x.name,quest=x,parent=detail});t[#t].quest=x;t[#t].goalStatus=Q.Status(x);t[#t].goalColor=Q.Color(x)
                        elseif k=='activities' then
                            add(t,x.name,(x.total-x.done)..' remaining | '..x.done..' / '..x.total..' completed',nil,p.zone.id and {key='zoneTrack',zoneId=p.zone.id,completionType=x.type} or nil)
                        elseif k=='maps' or k=='storedMaps' then add(t,x.name,F.MapSummary(x),nil,x.waypoint and {key='farmWaypoint',location=x.waypoint} or nil)
                        else
                            local st=S.Settings({ceiling=(r.shopping or {}).ceiling,tolerance=(r.shopping or {}).tolerance});local status,color=S.Recommend(x,st)
                            add(t,x.name,S.Summary(x,st),nil,{key='goalCard',name=x.name,goal=x,parent=detail});t[#t].goalStatus=k=='verify' and 'VERIFY SOURCE' or status;t[#t].goalColor=k=='verify' and 'amber' or color
                            if S.Eligibility(x) then t[#t].shopGoal=x end
                        end
                    end
                end
            end
        elseif detail.key=='zoneList' then for _,a in ipairs(b.zones) do region(a) end
        elseif detail.key=='questCard' or detail.key=='questLocations' then return rows(r,'Quests',detail)
        elseif detail.key=='goalCard' or detail.key=='goalGroup' then return rows(r,'Goals',detail)
        else
            local a=b.by[detail.zoneKey]; if not a then add(t,'Region unavailable','Refresh data and select a region again.'); return t end
            if detail.key=='zoneRegion' then
                add(t,'Plan this visit','Combine recorded targets in this location.',nil,{key='farmRegion',name=a.name,zoneKey=a.key,parent=detail})
                add(t,'Exploration checklist',#a.activities>0 and (#a.activities..' reported activity categories') or 'No reported Zone Guide progress. Refresh exploration.',nil,{key='zoneActivities',name=a.name..' - exploration',zoneKey=a.key,parent=detail})
                add(t,'Unfinished quests',a.missing..' indexed | '..a.unknown..' unknown',nil,{key='zoneQuests',name=a.name..' - unfinished quests',zoneKey=a.key,parent=detail})
                add(t,'Active quests',a.active..' in saved journal / index',nil,{key='zoneActive',name=a.name..' - active quests',zoneKey=a.key,parent=detail})
                add(t,'Missing set pieces',#a.sets..' sets with a source matching this location',nil,{key='zoneSets',name=a.name..' - sets',zoneKey=a.key,parent=detail})
                add(t,'Missing motifs',#a.motifs..' styles with a matching indexed source',nil,{key='zoneMotifs',name=a.name..' - motifs',zoneKey=a.key,parent=detail})
                add(t,'Other exploration','Map/survey backpack hints are in Plan this visit. Fishing is not indexed; see Progress > Mythics for Antiquities.')
            elseif detail.key=='zoneActivities' then
                for _,v in ipairs(a.activities) do add(t,v.name,v.done..' / '..v.total..' completed | '..(v.total-v.done)..' remaining | Map: next Zone Guide activity',nil,a.id and v.done<v.total and {key='zoneTrack',zoneId=a.id,completionType=v.type} or nil,v.done,v.total-v.done,0); t[#t].goalStatus=v.done..' / '..v.total;t[#t].goalColor=v.done==v.total and 'green' or 'gold';t[#t].progress=v.done/v.total end
                if #a.activities==0 then add(t,'No exploration data','This location may not have a Zone Guide or the reader was unavailable.') end
            elseif detail.key=='zoneQuests' or detail.key=='zoneActive' then
                for _,q in ipairs(a.quests) do local st=Q.Status(q); if detail.key=='zoneQuests' and st=='NOT COMPLETED' or detail.key=='zoneActive' and Q.IsActive(q) then add(t,q.name,Q.Summary(q),nil,{key='questCard',name=q.name,quest=q,parent=detail});t[#t].quest=q;t[#t].goalStatus=st;t[#t].goalColor=Q.Color(q) end end
            elseif detail.key=='zoneSets' or detail.key=='zoneMotifs' then
                for _,g in ipairs(detail.key=='zoneSets' and a.sets or a.motifs) do add(t,g.name,G.Summary(g),nil,{key='goalGroup',name=g.name,goal=g,parent=detail});t[#t].goalStatus=g.missing..' missing';t[#t].goalColor='gold' end
            end
        end
        return t
    elseif tab=='Goals' then
        local G=ESOCharacterAudit_Goals
        if detail and detail.key=='questCard' or detail and detail.key=='questLocations' then return rows(r,'Quests',detail,now,query) end
        if detail and detail.key:sub(1,4)=='farm' then return rows(r,'Zones',detail,now,query) end
        if detail and ({mythics=true,mythicCard=true,skillPoints=true,skillSources=true,skillZones=true,skillSourceGroup=true,skillQuestList=true,skillQuestCard=true,scribing=true,scribeScript=true,scribeGrimoire=true,scribeScripts=true,scribeGrimoires=true})[detail.key] then return rows(r,'Progress',detail,now,query) end
        if detail and (detail.key=='combinations' or detail.key=='combination') then return rows(r,'Collectibles',detail,now,query) end
        if not detail then
            add(t,'What should I do today?','Prioritized actions from existing storage, quest, shopping and farming engines. No automatic game actions.',nil,{key='goalToday',name='What should I do today?'})
            for _,g in ipairs(G.Root(r)) do add(t,g.name,g.detail,nil,{key='goalCategory',name=g.name,category=g.key}); t[#t].goalStatus=tostring(g.count); t[#t].goalColor=g.color end
        elseif detail.key=='goalToday' then
            for _,g in ipairs(G.Today(r)) do
                local action=g.target and {key=g.target.key,name=g.target.name,zoneKey=g.target.zoneKey,category=g.target.category,parent=detail} or {key='goalTodayItems',name=g.name,category=g.key,parent=detail}
                local count=g.target and g.target.count or not g.target and #g.items or nil
                add(t,g.name,g.detail,nil,action);t[#t].goalStatus=count and tostring(count) or 'GUIDE';t[#t].goalColor=g.color
            end
        elseif detail.key=='goalTodayItems' then
            local S=ESOCharacterAudit_Shopping;local Q=ESOCharacterAudit_Quests
            for _,g in ipairs(G.Today(r,detail.category)) do if g.key==detail.category then
                for _,x in ipairs(g.items) do
                    if g.key=='turnin' or g.key=='active' or g.key=='saved' then
                        add(t,x.name,Q.Summary(x),nil,{key='questCard',name=x.name,quest=x,parent=detail});t[#t].quest=x;t[#t].goalStatus=Q.Status(x);t[#t].goalColor=Q.Color(x)
                    else
                        add(t,x.name,G.Summary(x),nil,{key='goalCard',name=x.name,goal=x,parent=detail});t[#t].goalStatus,t[#t].goalColor=S.Recommend(x,r.shopping or {})
                    end
                end
            end end
        elseif detail.key=='todayProgress' then
            for _,g in ipairs(G.ProgressSummary(r)) do add(t,g.name,g.detail,nil,{key=g.key,name=g.name,parent=detail}) end
        elseif detail.key=='goalCategory' and detail.category=='storage' then
            local groups={};local items=G.Category(r,'storage');local coverage=G.StorageCoverage(r)
            if not query or query=='' then
                for _,g in ipairs(items) do for _,key in ipairs(G.StorageGroups(g,r)) do groups[key]=(groups[key] or 0)+1 end end
                for _,key in ipairs(G.StorageGroupNames) do local a=coverage[key];local count=groups[key] or 0;add(t,key,count..' candidates | '..a.locations..' recorded locations | '..a.slots..' recorded slots'..(a.locations==0 and ' | Not observed' or ' | Verify availability'),nil,{key='goalStorageGroup',name=key,category='storage',storageGroup=key,parent=detail});t[#t].goalStatus=tostring(count);t[#t].goalColor=count>0 and 'green' or 'muted';t[#t].summary=true end
                if #items==0 then add(t,'No recorded missing items in storage','0 candidates in the recorded snapshot. This does not prove that unobserved or stale storage has no missing items. Inventory shows coverage.');t[#t].summary=true end
            else
                for _,g in ipairs(items) do add(t,g.name,G.Summary(g),false,{key='goalCard',name=g.name,goal=g,parent=detail});local S=ESOCharacterAudit_Shopping;t[#t].goalStatus,t[#t].goalColor=S.Recommend(g,r.shopping or {}) end
            end
        elseif detail.key=='goalCategory' or detail.key=='goalGroup' or detail.key=='goalStorageGroup' then
            local items=detail.key=='goalGroup' and detail.goal.items or G.Category(r,detail.category);if detail.key=='goalStorageGroup' then local selected={};for _,g in ipairs(items or {}) do for _,key in ipairs(G.StorageGroups(g,r)) do if key==detail.storageGroup then selected[#selected+1]=g;break end end end;items=selected end
            for _,g in ipairs(items or {}) do
                local S=ESOCharacterAudit_Shopping;local Q=ESOCharacterAudit_Quests
                if g.kind=='quest' then local q=g.piece;add(t,q.name,Q.Summary(q),nil,{key='questCard',name=q.name,quest=q,parent=detail});t[#t].quest=q;t[#t].goalStatus=Q.Status(q);t[#t].goalColor=Q.Color(q)
                else add(t,g.name,G.Summary(g),false,{key=g.items and 'goalGroup' or 'goalCard',name=g.name,goal=g,parent=detail});if g.items then t[#t].goalStatus=g.missing..' missing';t[#t].goalColor='gold' else t[#t].goalStatus,t[#t].goalColor=S.Recommend(g,r.shopping or {}) end end
            end
        elseif detail.key=='goalCard' then
            local current=ESOCharacterAudit_Shopping.Current(r,detail.goal) or detail.goal
            for _,g in ipairs(G.Card(current)) do
                add(t,g.name,g.detail)
            end
        end
        return t
    elseif tab=='Shopping' then
        local S=ESOCharacterAudit_Shopping; local st=S.Settings(r.shopping); local b=S.Build(r,st)
        local function entry(x,parent)
            local status,color=S.Recommend(x,st); local q=S.Price(x)
            add(t,x.name,S.Summary(x,st),false,{key='shopCard',name=x.name,goal=x,parent=parent}); t[#t].goalStatus=status; t[#t].goalColor=color; if S.Eligibility(x) then t[#t].shopGoal=x end
        end
        local function category(key,name,desc,count,color)
            add(t,name,desc,nil,{key=key,name=name});t[#t].goalStatus=tostring(count);t[#t].goalColor=color
        end
        if not detail then
            category('shopSaved','My shopping list',b.quoted..' priced | '..b.total..'g est. | '..b.noQuote..' no quote | '..b.owned..' personal | '..b.sharedPending..' verify access | '..#b.unresolved..' verify',#b.saved+#b.unresolved,'gold')
            category('shopPlan','Budget plan',b.planTotal..' / '..st.budget..'g | cheapest saved candidates first',#b.plan,'green')
            category('shopStorage','Check storage first','Cached matches; confirm item ownership before spending.',#b.storage,'green')
            category('shopBuy','Buy candidates','Positive TTC estimate up to '..st.ceiling..'g per item; verify tradeability.',#b.buy,'gold')
            category('shopNear','Near price limit','Within '..st.tolerance..'% above your limit; compare, not included in budget plan.',#b.nearLimit,'amber')
            category('shopFarm','Farm / compare','Above price ceiling or no supported trader route; source guidance varies.',#b.farm,'blue')
            category('shopUnpriced','No TTC quote','Price unknown, not zero. Check traders or source manually.',#b.unpriced,'muted')
            add(t,'Budget settings','Total '..st.budget..'g | Item ceiling '..st.ceiling..'g | Comparison band '..st.tolerance..'% | Recorded wallet: '..str(b.availableGold)..'g',nil,{key='shopSettings',name='Budget settings'})
            add(t,'About prices','TTC cache, not live listings. Suggested/listing/sale averages may differ; no automatic purchase.')
        elseif detail.key=='shopSettings' then
            add(t,'Total budget','Current: '..st.budget..'g. Select one of the presets below.')
            for _,v in ipairs({10000,50000,100000,250000,500000,1000000}) do add(t,'Total budget: '..v..'g',st.budget==v and 'Selected' or 'Set spending limit',nil,{key='shopSetting',field='budget',value=v}) end
            add(t,'Per-item ceiling','Current: '..st.ceiling..'g. Select a maximum estimate per item.')
            for _,v in ipairs({1000,2500,5000,10000,25000,50000,100000}) do add(t,'Per-item ceiling: '..v..'g',st.ceiling==v and 'Selected' or 'Set buy / compare threshold',nil,{key='shopSetting',field='ceiling',value=v}) end
            add(t,'Comparison band','Current: '..st.tolerance..'%. Does not increase the purchase budget.')
            for _,v in ipairs({0,2,5,10,20}) do add(t,'Comparison band: '..v..'%',st.tolerance==v and 'Selected' or 'Set near-limit range',nil,{key='shopSetting',field='tolerance',value=v}) end
        elseif detail.key=='shopCard' then
            local current=S.Current(r,detail.goal); if not current then add(t,'Verify current status','No confirmed missing match in the latest snapshot. Review My shopping list.'); return t end
            for _,a in ipairs(S.Card(current,st)) do
                add(t,a.name,a.detail)
            end
        else
            local lists={shopSaved=b.saved,shopPlan=b.plan,shopStorage=b.storage,shopBuy=b.buy,shopNear=b.nearLimit,shopFarm=b.farm,shopUnpriced=b.unpriced}
            if detail.key=='shopPlan' then
                add(t,'Estimated spend',b.planTotal..'g of '..st.budget..'g | Recorded wallet '..str(b.availableGold)..'g')
                add(t,'Excluded',b.owned..' personal | '..b.sharedPending..' verify access | '..b.noQuote..' unpriced | '..b.aboveCeiling..' above ceiling | '..b.overBudget..' over budget')
                if type(b.availableGold)=='number' and b.planTotal>b.availableGold then add(t,'Wallet warning','Plan exceeds last recorded carried gold. Bank gold is not included.') end
            end
            for _,x in ipairs(lists[detail.key] or {}) do entry(x,detail) end
            if detail.key=='shopSaved' then for _,x in ipairs(b.unresolved) do add(t,x.name or x.key,'No current confirmed missing match; may be learned, collected or unavailable.',nil,{key='shopRemove',savedKey=x.key});t[#t].goalStatus='VERIFY';t[#t].goalColor='muted' end end
        end
        return t
    elseif tab=='Quests' then
        local Q=ESOCharacterAudit_Quests; local c=r.questNavigator or {}; local latest=c.latest or {}; local journal=c.journal or r.quests or {}
        local function questRow(q,parent)
            add(t,q.name,Q.Summary(q),nil,{key='questCard',name=q.name,quest=q,parent=parent}); t[#t].goalStatus=Q.Status(q); t[#t].goalColor=Q.Color(q); t[#t].quest=q
        end
        if not detail then
            local g=c.global or {}; local cv=g.coverage or {}
            add(t,'Scan All Zones','Read installed quest catalog; no map switching. /eca quests',nil,{key='questScan',name='Scan All Zones'})
            add(t,'All indexed quests',tostring(cv.uniqueQuests or '?')..' at last global scan | '..tostring(g.status or 'Not scanned'),nil,{key='questAll',name='All indexed quests'})
            add(t,'Active journal',#journal..' active quests | last journal snapshot',nil,{key='questJournal',name='Active journal'})
            add(t,'My Goals',#Q.Saved(c)..' saved quests | manual bookmarks',nil,{key='questSaved',name='My Goals'})
            add(t,'Current zone',c.currentZone or 'Unknown; /eca quests refresh',nil,{key='questZone',name=c.currentZone or 'Current zone',zone=c.currentZone})
            add(t,'Zones / maps','Browse all indexed maps; search by name.',nil,{key='questMaps',name='Saved maps'})
            add(t,'Missing quest pins','Read current map starting pins from LibQuestData (quest availability not guaranteed).',nil,{key='questPins',name='Missing quest pins'})
            add(t,'Scan selected map','Optional fallback: /eca quests map',nil,{key='questLocal',name='Scan selected map'})
            add(t,'Auto refresh',c.auto and 'ON | journal and current-zone status' or 'OFF | /eca quests auto on')
            if g.reason then add(t,'Global coverage',g.reason) end
            add(t,'Last map index',tostring(latest.mapName or 'No map scanned')..' | '..tostring(latest.status or 'Not scanned')..' | '..#(latest.items or {})..' quests',nil,{key='questMapList',name=latest.mapName or 'Last map',map=latest})
            if latest.reason then add(t,'Data coverage',latest.reason) end
            add(t,'Coverage note','Only indexed map pins; uncompleted does not mean available. Repeatable quests can return.')
        elseif detail.key=='questSaved' then
            for _,q in ipairs(Q.Saved(c)) do questRow(q,detail) end
        elseif detail.key=='questJournal' then
            local loc={}; for _,m in pairs(c.maps or {}) do for _,q in ipairs(m.items or {}) do if q.id then loc[q.id]=loc[q.id] or {}; for _,p in ipairs(q.locations or {}) do loc[q.id][#loc[q.id]+1]=p end end end end
            for _,q in ipairs(journal) do local v={}; for k,x in pairs(q) do v[k]=x end; v.locations=loc[q.id] or {}; questRow(v,detail) end
        elseif detail.key=='questAll' or detail.key=='questZone' then
            if detail.key=='questZone' and not detail.zone then add(t,'Current zone unknown','Run /eca quests refresh to update.'); return t end
            local m={items=Q.All(c,detail.zone),time=c.time,mapName=detail.name}; local defs={{'NOT COMPLETED','Not completed'},{'ACTIVE','Active'},{'TURN IN','Ready to turn in'},{'COMPLETED BEFORE','Completed before'},{'UNKNOWN','Unknown'}}
            add(t,'All indexed quests',#m.items..' unique quests',nil,{key='questFiltered',name='All indexed quests',map=m,parent=detail})
            for _,d in ipairs(defs) do local count=0; for _,q in ipairs(m.items) do if Q.Status(Q.Resolve(q,c))==d[1] then count=count+1 end end; add(t,d[2],count..' quests',nil,{key='questFiltered',name=d[2],map=m,status=d[1],parent=detail}) end
        elseif detail.key=='questMaps' then
            local maps={}; for _,m in pairs(c.maps or {}) do maps[#maps+1]=m end; table.sort(maps,function(a,b) return (a.mapName or '')<(b.mapName or '') end)
            for _,m in ipairs(maps) do add(t,m.mapName,#(m.items or {})..' indexed | '..(m.mapId and ('Map ID '..m.mapId) or 'Ambiguous map; choose variant in quest')..' | scan timestamp '..tostring(m.time or '?'),nil,{key='questMapList',name=m.mapName,map=m,parent=detail}) end
        elseif detail.key=='questMapList' then
            local m=detail.map or {}; local defs={{'NOT COMPLETED','Not completed'},{'ACTIVE','Active'},{'TURN IN','Ready to turn in'},{'COMPLETED BEFORE','Completed before'},{'UNKNOWN','Unknown'}}
            add(t,'All indexed quests',#(m.items or {})..' | snapshot timestamp '..tostring(m.time or '?'),nil,{key='questFiltered',name='All indexed quests',map=m,parent=detail})
            for _,d in ipairs(defs) do local count=0; for _,q in ipairs(m.items or {}) do if Q.Status(Q.Resolve(q,c))==d[1] then count=count+1 end end; add(t,d[2],count..' quests at scan',nil,{key='questFiltered',name=d[2],map=m,status=d[1],parent=detail}) end
            if m.mapId then add(t,'Show missing quest pins','Open this exact map and show current catalog not-completed quest starts.',nil,{key='questPins',name='Show missing quest pins',mapId=m.mapId,mapKey=m.mapKey})
            else
                local resolution=((c.global or {}).coverage or {}).mapResolution or {}
                local v=resolution[m.mapKey] or {}
                for _,option in ipairs(v.verifiedOptions or {}) do
                    add(t,'Show pins: '..option.name,'Map ID '..option.id..' | Same texture; verify the variant in game.',nil,{key='questPins',name='Show missing quest pins',mapId=option.id,mapKey=m.mapKey})
                end
            end
            if m.reason then add(t,'Coverage',m.reason) end
        elseif detail.key=='questFiltered' then
            for _,q in ipairs((detail.map or {}).items or {}) do local v=Q.Resolve(q,c); if not detail.status or Q.Status(v)==detail.status then questRow(v,detail) end end
        elseif detail.key=='questLocations' then
            for _,p in ipairs(Q.NavigationChoices(detail.quest)) do add(t,p.giver or 'Quest giver', (p.mapName or 'Map')..' | ID '..p.mapId..(p.ambiguous and ' | Unverified variant' or '')..string.format(' | X %.1f%% / Y %.1f%%',p.x*100,p.y*100),nil,{key='questWaypoint',name='Mark giver',location=p}) end
        elseif detail.key=='questCard' then
            for _,a in ipairs(Q.Card(Q.Resolve(detail.quest,c))) do
                if a.location then add(t,a.name,a.detail,nil,{key='questWaypoint',name=a.name,location=a.location})
                else add(t,a.name,a.detail) end
            end
        end
        return t
    elseif tab=='Character' then
        local p=r.profile or {}
        if not detail then
            add(t,'Profile',str(p.class)..' / '..str(p.race)..' / Level '..str(p.level)..' / CP '..str(p.champion),nil,{key='profile',name='Profile'})
            add(t,'Combat stats','Stats and resources at scan',nil,{key='stats',name='Combat stats'})
            add(t,'Equipped gear','Current gear at scan',nil,{key='gear',name='Equipped gear'})
            add(t,'Action bars','Abilities and slotted CP',nil,{key='bars',name='Action bars'})
            add(t,'Champion points','Discipline and invested points',nil,{key='cp',name='Champion points'})
            add(t,'Currencies','Last recorded balances; may refresh separately',nil,{key='currency',name='Currencies'})
            add(t,'Active buffs','Effects at scan',nil,{key='buffs',name='Active buffs'})
            add(t,'Mount training','Riding statistics at scan',nil,{key='riding',name='Mount training'})
        elseif detail.key=='profile' then
            for _,k in ipairs({'name','class','race','level','champion','zone','gold','bankGold','availableSkillPoints','attributePoints','skyshards','played'}) do if p[k]~=nil then add(t,k,str(p[k])) end end
            for k,v in pairs(p.attributes or {}) do add(t,k,str(v)) end
        elseif detail.key=='currency' then
            add(t,'Currency observation','Recorded values; see Data status for observation age.');for k,v in pairs(p.currencies or {}) do add(t,v.name or k,str(v.amount)) end
        elseif detail.key=='buffs' then
            for _,v in ipairs(p.buffs or {}) do add(t,v[1],'Active at scan') end
        elseif detail.key=='riding' then
            for i,v in ipairs(p.riding or {}) do add(t,'Riding value '..i,str(v)) end
        elseif detail.key=='stats' then
            for k,v in pairs(p.stats or {}) do add(t,k:gsub('STAT_',''):gsub('_',' '),str(v)) end
            for k,v in pairs(p.powers or {}) do add(t,k:gsub('COMBAT_MECHANIC_FLAGS_',''),'Current '..str(v[1])..' / Max '..str(v[2])) end
            for _,c in ipairs(p.advancedStats or {}) do for _,a in ipairs(c.stats or {}) do add(t,a.name or ('Stat '..str(a.id)),str((a.value or {})[2])..((a.value or {})[3]~=nil and (" / percent: "..str(a.value[3])) or "")) end end
        elseif detail.key=='gear' then
            for _,x in ipairs(((r.bags or {}).BAG_WORN or {}).items or {}) do add(t,x.name,'Slot '..str(x.slot)..' | Quality '..str(x.quality)..' | Trait '..str(x.trait)..' | '..(x.set and title(x.set.name) or 'No set reported')) end
        elseif detail.key=='bars' then
            for k,b in pairs(r.bars or {}) do for i,a in pairs(b) do if a.id and a.id>0 then add(t,a.abilityName or a.championName or a.name or ('ID '..a.id),k:gsub('HOTBAR_CATEGORY_','')..' / Slot '..i) end end end
        elseif detail.key=='cp' then
            for _,c in ipairs(r.champion or {}) do add(t,c.name,'Spent '..str(c.spent)..' | Unspent '..str(c.unspent)); for _,a in ipairs(c.skills or {}) do if n(a.points)>0 then add(t,a.name,title(c.name)..' | '..str(a.points)..' / '..str(a.max)) end end end
        end
    elseif tab=='Sets' then
        if detail and detail.key=='piece' then
            local s,p=detail.set,detail.piece; local a=guide.SetSource(s)
            add(t,'01. Set',s.name); add(t,'02. Location',table.concat(a.zones,', ')); add(t,'03. Acquisition',guide.PieceHint(s,p)); add(t,'04. Inventory',detail.loc~='' and detail.loc or 'No match in scanned storage or cache'); add(t,'05. Collection',p.unlocked==true and 'Collected' or p.unlocked==false and 'Missing' or 'Unknown'); add(t,'06. Source quality',a.status); if (s.libSource or {}).dlcName and s.libSource.dlcName~='' then add(t,'Set release / DLC (LibSets)',s.libSource.dlcName..' | Not proof of access') end; for _,ref in ipairs((s.libSource or {}).zoneRefs or {}) do add(t,'Source access: '..ref.name,ESOCharacterAudit_Zones.AccessLabel(ESOCharacterAudit_Zones.Access(ref))) end; if p.ttc then add(t,'07. Market estimate',I.PriceText(p.ttc)..' | Representative link, not a guaranteed sale') end; for i,v in ipairs((s.libSource or {}).details or {}) do add(t,'LibSets source '..i,v) end
            return t
        end
        for _,s in ipairs((r.stickerBook or {}).sets or {}) do
            if detail and detail.key==s.id then
                for _,p in ipairs(s.pieces or {}) do local loc=Storage.AllLabels(r,nil,s,p);local hint=guide.PieceHint(s,p)..price(p.ttc);add(t,p.name or ('Piece '..str(p.id)),hint..(loc~='' and (' | Storage match: '..loc) or ''),p.unlocked,{key='piece',name=p.name or 'Piece',set=s,piece=p,loc=loc,parent=detail}) end
                break
            elseif not detail then local a=sum(s.unlocked,s.missing,s.unknown); local src=guide.SetSource(s); add(t,s.name or ('Set '..str(s.id)),table.concat(src.zones,', ')..' | '..src.kind..(s.libSource and ' | LibSets' or '')..' | '..fmt(a)..(s.reconstructionCost and (' | Cost: '..s.reconstructionCost) or ''),state(a),{key=s.id,name=s.name},a.known,a.missing,a.unknown) end
        end
        if not detail then table.sort(t,function(a,b) local x,y=a.counts,b.counts; local am=x.known>0 and x.missing>0 and x.unknown==0; local bm=y.known>0 and y.missing>0 and y.unknown==0; if am~=bm then return am end; if am and x.missing~=y.missing then return x.missing<y.missing end; return a.name<b.name end) end
    elseif tab=='Traits' then
        for key,c in pairs(r.crafting or {}) do for i,l in ipairs(c.research or {}) do
            local k,m,u=counts(l.traits,'known'); local id=key..i
            if detail and detail.key==id then for ti,p in ipairs(l.traits or {}) do local a=ESOCharacterAudit_Progress.ResearchMatches(r,c.id,i,ti);local hint=n(p.remaining)>0 and ('Research in progress: '..math.ceil(p.remaining/60)..' min at scan') or title(l.name);if p.known==false and n(p.remaining)<=0 then if #a.items>0 then hint=hint..' | Candidate: '..table.concat(a.items,'; ') elseif not r.researchLinks then hint=hint..' | Research matches not refreshed' end end;add(t,p.name or ('Trait '..str(p.type)),hint,p.known);if p.known==false and n(p.remaining)>0 then t[#t].goalStatus='RESEARCHING';t[#t].goalColor='blue' end end
            elseif not detail then add(t,l.name,key:gsub('CRAFTING_TYPE_','')..'  |  '..k..' / '..(k+m+u)..' known',state(sum(k,m,u)),{key=id,name=l.name},k,m,u) end
        end end
    elseif tab=='Recipes' then
        for i,l in ipairs((r.recipes or {}).lists or {}) do local k,m,u=counts(l.recipes,'known'); if detail and detail.key==i then for _,p in ipairs(l.recipes or {}) do local loc=Storage.AllLabels(r,p.sourceItemId);add(t,p.name,(loc~='' and ('Storage recipe ID match: '..loc) or 'Recipe source unverified; check traders')..price(p.ttc),p.known) end elseif not detail then add(t,l.name,k..' / '..(k+m+u)..' known',state(sum(k,m,u)),{key=i,name=l.name},k,m,u) end end
        if not detail then local k,m,u=counts(r.cachedLearnables,'known'); add(t,'Learnables in storage','Recipes, motifs, style pages and collectible items in recorded storage',state(sum(k,m,u)),{key='cache',name='Learnables in storage'},k,m,u) elseif detail.key=='cache' then for _,p in ipairs(r.cachedLearnables or {}) do local places=Storage.AllLabels(r,Storage.ItemId(p.link));if places~='' then add(t,p.name,places,p.known) end end end
    elseif tab=='Motifs' then
        local m=r.motifs or {}; if #(m.styles or {})==0 then add(t,'Motif catalog unavailable',m.status or 'Enable LibCharacterKnowledge and run a full character scan.') end
        for _,s in ipairs(m.styles or {}) do
            local a=sum(s.known,s.missing,s.unknown); local nm=(s.number and ('Motif '..s.number..': ') or '')..s.name
            if detail and detail.key==s.id then
                local full={}; for _,id in ipairs(s.books or {}) do local loc=owned(r,id); if loc~='' then full[#full+1]=loc end end
                for _,p in ipairs(s.chapters or {}) do local loc=owned(r,p.id); local hint=guide.MotifSource(s)..price(p.ttc)..(loc~='' and (' | Storage match: '..loc) or '')
                    if #full>0 then hint=hint..' | Full book: '..table.concat(full,', ') end
                    add(t,p.name,hint,p.known)
                end
            elseif not detail then add(t,nm,guide.MotifSource(s)..' | '..fmt(a),state(a),{key=s.id,name=nm},a.known,a.missing,a.unknown) end
        end
    elseif tab=='Collectibles' then
        local combos=(r.collectibles or {}).combinations or {items={},status='not refreshed'}
        if not detail then add(t,'Collectible combinations',#combos.items..' combinations | '..combos.status,nil,{key='combinations',name='Collectible combinations'})
        elseif detail.key=='combinations' then for _,b in ipairs(combos.items) do
            local names={};for _,p in ipairs(b.rewards) do names[#names+1]=p.name end
            local k,m,u=counts(b.components,'unlocked');add(t,table.concat(names,', '),fmt(sum(k,m,u))..(b.complete and '' or ' | Incomplete API data'),nil,{key='combination',name=table.concat(names,', '),combinationId=b.id,parent=detail})
        end
        elseif detail.key=='combination' then for _,b in ipairs(combos.items) do if b.id==detail.combinationId then
            for _,p in ipairs(b.rewards) do add(t,p.name,'Reward | '..(p.unlocked==true and 'Unlocked' or p.unlocked==false and 'Locked' or 'Unknown'),p.unlocked) end
            for _,p in ipairs(b.components) do add(t,p.name,'Required component | '..(p.unlocked==true and 'Unlocked' or p.unlocked==false and 'Missing' or 'Unknown'),p.unlocked);t[#t].goalStatus=p.unlocked==true and 'UNLOCKED' or p.unlocked==false and 'MISSING' or 'UNKNOWN' end
        end end end
        for i,c in ipairs((r.collectibles or {}).categories or {}) do local items={}; for _,p in ipairs(c.items or {}) do items[#items+1]=p end; for _,s in ipairs(c.subcategories or {}) do for _,p in ipairs(s.items or {}) do items[#items+1]=p end end
            local k,m,u=counts(items,'unlocked'); if detail and detail.key==i then for _,p in ipairs(items) do add(t,p.name,(type(p.hint)=='string' and p.hint~='' and p.hint or 'No acquisition hint supplied by game'),p.unlocked) end elseif not detail then add(t,c.name,fmt(sum(k,m,u)),state(sum(k,m,u)),{key=i,name=c.name},k,m,u) end
        end
    elseif tab=='Progress' then
        if detail and detail.key=='dataStatus' then
            for _,v in ipairs(ESOCharacterAudit_State.Coverage(r,now)) do add(t,v.name,v.detail) end
        elseif not detail then
            add(t,'Skill points','Unspent points, skyshards and USPF reward sources',nil,{key='skillPoints',name='Skill points'})
            add(t,'Mythics','Sticker Book, live Antiquities and LibLeadDrop hints',nil,{key='mythics',name='Mythics'})
            add(t,'Scribing','Grimoires and scripts',nil,{key='scribing',name='Scribing'})
            add(t,'Skill lines','Purchased abilities and ranks',nil,{key='skills',name='Skill lines'})
            local items={}; for _,c in ipairs((r.achievements or {}).categories or {}) do for _,a in ipairs(c.items or {}) do items[#items+1]=a end; for _,s in ipairs(c.subcategories or {}) do for _,a in ipairs(s.items or {}) do items[#items+1]=a end end end
            local k,m,u=counts(items,'complete'); add(t,'Achievements','Completed achievements (reported)',state(sum(k,m,u)),{key='achievements',name='Achievements'},k,m,u)
            local lk,lm,lu=0,0,0; for _,c in ipairs((r.lore or {}).categories or {}) do for _,l in ipairs(c.collections or {}) do if not l.hidden then local a,b,c=counts(l.books,'known');lk=lk+a;lm=lm+b;lu=lu+c end end end
            add(t,'Lore books','All recorded lore categories',state(sum(lk,lm,lu)),{key='loreRoot',name='Lore books'},lk,lm,lu)
            add(t,'Priority actions','Open the unified daily plan in Goals.',nil,{key='openToday',name='What should I do today?'})
            add(t,'Collection budget','Partial TTC suggested-price estimate; unknown quotes excluded',nil,{key='budget',name='Collection budget'})
        elseif detail.key=='loreRoot' then
            for i,c in ipairs((r.lore or {}).categories or {}) do local items={}; for _,l in ipairs(c.collections or {}) do if not l.hidden then for _,b in ipairs(l.books or {}) do items[#items+1]=b end end end; local k,m,u=counts(items,'known'); add(t,c.name,'Lore books',state(sum(k,m,u)),{key='lore'..i,name=c.name,parent=detail},k,m,u) end
            if #t==0 then add(t,'No lore data','Run a full character scan.') end
        elseif detail.key=='goals' then
            add(t,'What should I do today?','Open the unified daily plan in Goals.',nil,{key='openToday',name='What should I do today?'})
        elseif detail.key=='budget' then
            local g=r.integrations or {};local pp=g.prices or {};local budget=ESOCharacterAudit_Shopping.CollectionBudget(r)
            for _,k in ipairs({'missingSets','missingMotifs','missingRecipes'}) do local b=budget[k];add(t,k,(b.suggestedCount>0 and string.format('%.0fg suggested subtotal',b.totalSuggested) or 'No suggested quotes')..string.format(' | %d suggested / %d quoted / %d unpriced',b.suggestedCount,b.priced,b.unpriced)) end
            add(t,'Data coverage & limitations','Personal and shared storage matches excluded pending verification; guild matches are not owned. TTC quotes from last full scan; unknown quotes excluded from totals. Overland pieces, non-Crown motif chapters, mapped recipes only.')
            if pp.recipeMappingAvailable==false then add(t,'Recipe mapping','LCK recipe mapping unavailable; subtotal incomplete') end
            local a=g.sources or {};add(t,'LibSets',a.available and (str(a.sets)..' sets with library data / '..str(a.dropDetails)..' with location details') or 'LibSets unavailable or scan required')
        elseif detail.key=='achievements' then for _,c in ipairs((r.achievements or {}).categories or {}) do for _,a in ipairs(c.items or {}) do add(t,P.AchievementName(a.name),c.name,a.complete) end; for _,s in ipairs(c.subcategories or {}) do for _,a in ipairs(s.items or {}) do add(t,P.AchievementName(a.name),s.name,a.complete) end end end
        elseif detail.key=='mythics' or detail.key=='mythicCard' or detail.key=='skillPoints' or detail.key=='skillZones' or detail.key=='skillSources' or detail.key=='skillSourceGroup' or detail.key=='skillQuestList' or detail.key=='skillQuestCard' or detail.key=='scribing' or detail.key=='scribeGrimoires' or detail.key=='scribeGrimoire' or detail.key=='scribeScripts' or detail.key=='scribeScript' then
            local D=ESOCharacterAudit_Progress; local key=detail.key
            local function view(k,name,id,slot) return {key=k,name=name,id=id,slot=slot,parent=detail} end
            local function summary(c) return c.known..' known / '..c.missing..' missing / '..c.unknown..' unknown' end
            local function entry(name,description,c,action) add(t,name,description,state(c),action,c.known,c.missing,c.unknown) end
            local function info(name,description) add(t,name,description) end
            if key=='mythics' or key=='mythicCard' then
                local m=D.Mythics(r)
                if key=='mythics' then
                    info('Data coverage & limitations',m.guideCount..' / '..#m.items..' mapped to native Antiquity sets via reward. Open a set for live leads. Drop hints require LibLeadDrop.')
                    for _,x in ipairs(m.items) do add(t,x.name,(x.antiquitySetId and 'Antiquity set mapped' or 'Antiquity mapping unavailable')..' | '..summary(x.counts),x.unlocked,view('mythicCard',x.name,x.id)) end
                    if #m.items==0 then info('No mythics reported','Run full scan; check catalog language and scan errors.') end
                else
                    for _,x in ipairs(m.items) do if x.id==detail.id then
                        info('Collection status',x.unlocked==true and 'Collected in Sticker Book; no need to reacquire for collection.' or x.unlocked==false and 'Missing from Sticker Book; check storage and Antiquities before farming.' or 'Collection status unknown.')
                        for _,p in ipairs(x.set.pieces or {}) do local loc=Storage.AllLabels(r,nil,x.set,p);info(p.name or x.name,loc~='' and ('Recorded storage: '..loc) or 'No matching item in recorded storage.') end
                        local leads=D.MythicLeads(x.id)
                        info('Antiquities',leads.status..' | '..#leads.items..' members | '..leads.hintCount..' drop hints')
                        for _,lead in ipairs(leads.items) do
                            local expiry=lead.remaining and lead.remaining>0 and (' | Expires in '..math.floor(lead.remaining/3600)..' h '..math.floor((lead.remaining%3600)/60)..' min') or ''
                            info(lead.name,lead.state..expiry..' | Ever recovered: '..str(lead.recovered))
                            info('Scry / dig zone',lead.zone..' | Not necessarily the drop zone')
                            info('Drop source',lead.hint or 'No verified library hint')
                            if lead.source then info('Source reference',lead.source) end
                        end
                        if #leads.items>0 then info('Important','Recovery count is historical, not proof of fragments currently available. No active lead does not necessarily mean farming is needed.') end
                        break
                    end end
                end
            elseif key=='skillPoints' or key=='skillZones' or key=='skillSources' or key=='skillSourceGroup' or key=='skillQuestList' or key=='skillQuestCard' then
                local sp=D.SkillPoints(r)
                if key=='skillPoints' then
                    local live=D.ReadSkill and D.ReadSkill('GetAvailableSkillPoints');info('Unspent skill points',live~=nil and (str(live)..' | Live ESO API') or (str(sp.available)..' | Saved character data'))
                    local us=D.SkillSources(r);add(t,'All skill point sources',us.total and (us.earned..' / '..us.total..' reported by USPF | '..us.remaining..' remaining') or us.status,nil,view('skillSources','All skill point sources'))
                    info('Remaining reported skyshards',sp.reported>0 and (sp.remaining..' across '..sp.reported..' reported zones | '..sp.wholeGroups..' full groups of three + '..sp.extra..' shards') or 'Unknown; refresh exploration progress')
                    info('Skill point potential','Every 3 skyshards yield 1 skill point. Existing partial progress is not included; not an account-wide total. Quest and dungeon rewards are listed separately in All skill point sources.')
                    add(t,'Skyshards by zone','Remaining shards, sorted by quantity before UI search; use Map for next native activity.',nil,view('skillZones','Skyshards by zone'))
                    add(t,'Refresh exploration progress','Refresh ESO Zone Guide counts.',nil,{key='zoneScan',name='Refresh exploration progress'})
                    info('Data coverage & limitations','DLC access, route efficiency and unreported zones unknown. Invalid / duplicate category records excluded: '..sp.unverified)
                elseif key=='skillZones' then
                    for _,z in ipairs(sp.zones) do add(t,z.name,z.remaining..' remaining | '..z.done..' / '..z.total..' collected',z.remaining==0,z.remaining>0 and type(z.type)=='number' and {key='zoneTrack',zoneId=z.id,completionType=z.type} or nil,z.done,z.remaining,0) end
                    if #sp.zones==0 then info('No skyshard data','Refresh exploration progress in Zones.') end
                else
                    local us=D.SkillSources(r)
                    if not us.total then info('Skill point sources unavailable',us.status..' | Install or enable USPF and its required libraries. Skyshards remain available.');return t end
                    if key=='skillSources' then
                        info('USPF reported total',us.earned..' / '..us.total..' | '..us.remaining..' remaining | No independent confirmation of reward or DLC access.')
                        for _,c in ipairs(us.categories) do add(t,c.name,c.earned..' / '..c.total..' | '..c.remaining..' remaining'..(c.caution and (' | '..c.caution) or ''),nil,#c.groups>0 and view('skillSourceGroup',c.name,c.key) or nil) end
                        info('Data source','USPF 7.5.4 runtime character data; updates controlled by USPF. No catalog copy or extra scan.')
                    elseif key=='skillSourceGroup' then
                        local c=us.by[detail.id];if not c then return t end
                        if c.detailStatus then info('Coverage',c.detailStatus) end
                        for _,g in ipairs(c.groups) do local name=D.SkillGroupName(g);local a=type(g.questIds)=='table' and #g.questIds>0 and {key='skillQuestList',name=name,id=c.key,groupKey=g.key,parent=detail} or nil;add(t,name,g.earned..' / '..g.total..' | '..g.remaining..' remaining'..(g.achievement and (' | Achievement ID '..g.achievement..' | Verify reward') or ''),nil,a) end
                    elseif key=='skillQuestList' then
                        local c=us.by[detail.id];if not c then return t end
                        for _,g in ipairs(c.groups) do if g.key==detail.groupKey then for _,q in ipairs(D.SkillQuests(r,g)) do add(t,q.name,q.known==true and 'Completed before' or q.known==false and 'Not completed | Access and prerequisites unverified' or 'Completion unknown',q.known,q.quest and q.known==false and {key='skillQuestCard',name=q.name,quest=q.quest,parent=detail} or nil) end end end
                    elseif key=='skillQuestCard' then
                        local Q=ESOCharacterAudit_Quests;local q=Q.Resolve(detail.quest,r.questNavigator or {});local completed=D.ReadSkill and D.ReadSkill('GetCompletedQuestInfo',q.id)
                        if type(completed)~='string' or completed~='' then info('Quest reward status',type(completed)=='string' and 'Already completed' or 'Unknown; reopen when scan / combat ends');return t end
                        if not Q.IsActive(q) then q.status='NOT COMPLETED' end
                        for _,a in ipairs(Q.Card(q)) do add(t,a.name,a.detail,nil,a.location and {key='questWaypoint',name=a.name,location=a.location} or nil) end
                    end
                end
            else
                local sc=D.Scribing(r)
                if key=='scribing' then
                    info('Scribing availability',sc.enabled==true and 'Enabled at scan' or sc.enabled==false and 'Not enabled at scan; check in-game requirements' or 'Unknown; scan required')
                    entry('Grimoires',summary(sc.grimoireCounts),sc.grimoireCounts,view('scribeGrimoires','Grimoires'))
                    entry('All unique scripts',summary(sc.scriptCounts),sc.scriptCounts,view('scribeScripts','All unique scripts'))
                    for _,sl in ipairs(D.Slots) do local c=D.Count(sc.bySlot[sl[1]]);entry(sl[2]..' scripts',summary(c),c,view('scribeScripts',sl[2]..' scripts',nil,sl[1])) end
                    info('Acquisition','Check Scholarium quest unlocks, Chronicler Firandil and Infinite Archive vendor rotation. No live vendor stock or guarantee. Script IDs deduplicated across grimoires.')
                elseif key=='scribeGrimoires' then
                    for _,a in ipairs(sc.abilities) do add(t,a.name,'Scribed: '..(a.scribed==true and 'yes' or a.scribed==false and 'no' or 'unknown'),a.unlocked,view('scribeGrimoire',a.name,a.id)) end
                    if #sc.abilities==0 then info('No grimoires reported','Check Scribing access and run a full scan.') end
                elseif key=='scribeGrimoire' then
                    for _,a in ipairs(sc.abilities) do if a.id==detail.id then
                        info('Grimoire status',a.unlocked==true and 'Unlocked' or a.unlocked==false and 'Not unlocked' or 'Unknown')
                        info('Learning item ID',a.itemId and tostring(a.itemId) or 'Not mapped; refresh learnables with LibCharacterKnowledge')
                        if a.unlocked==false then for _,loc in ipairs(a.loc) do info('Check storage',loc) end;for _,loc in ipairs(a.shared) do info('Verify shared storage',loc) end end
                        for _,sl in ipairs(D.Slots) do for _,v in ipairs((a.raw.scripts or {})[sl[1]] or {}) do add(t,v.name or ('Script '..str(v.id)),sl[2],v.unlocked,view('scribeScript',v.name or 'Script',v.id,sl[1])) end end;break
                    end end
                elseif key=='scribeScripts' then
                    local items=detail.slot and sc.bySlot[detail.slot] or sc.scripts
                    for _,v in ipairs(items or {}) do local names={};for _,sl in ipairs(D.Slots) do if v.slots[sl[1]] then names[#names+1]=sl[2] end end;add(t,v.name,table.concat(names,', ')..' | '..#v.abilities..' reported compatible grimoires',v.unlocked,view('scribeScript',v.name,v.id,detail.slot)) end
                    if #(items or {})==0 then info('No scripts reported','Run full scan and inspect Scribing access.') end
                else
                    for _,v in ipairs(sc.scripts) do if v.id==detail.id then
                        info('Script status',v.unlocked==true and 'Unlocked' or v.unlocked==false and 'Missing' or 'Unknown / conflicting reads')
                        info('Learning item ID',v.itemId and tostring(v.itemId) or 'Not mapped; refresh learnables with LibCharacterKnowledge')
                        if v.unlocked==false then for _,loc in ipairs(v.loc) do info('Check storage',loc) end;for _,loc in ipairs(v.shared) do info('Verify shared storage',loc) end end
                        for _,sl in ipairs(D.Slots) do if v.slots[sl[1]] then info(sl[2]..' acquisition',D.ScriptHint(sl[1])) end end
                        info('Vendor checks','Scholarium and Infinite Archive: stock and requirements vary. Sources are category hints, not verified per-script drops.')
                        for _,a in ipairs(v.abilities) do info('Compatible grimoire',a) end;break
                    end end
                end
            end
            return t
        elseif detail.key=='skills' then for _,g in pairs(r.skills or {}) do for _,l in ipairs(g) do add(t,l.name,'Rank: '..str(l.rank),nil); for _,a in ipairs(l.abilities or {}) do add(t,a.name,title(l.name)..' | Rank '..str(a.rank),a.purchased);t[#t].statusField=true end end end
        elseif detail.key=='quests' then for _,q in ipairs(r.quests or {}) do add(t,q.name,q.step,q.completed) end
        else for i,c in ipairs((r.lore or {}).categories or {}) do if detail.key=='lore'..i then for _,l in ipairs(c.collections or {}) do if not l.hidden then for _,b in ipairs(l.books or {}) do add(t,b.title,l.name,b.known) end end end end end end
    elseif tab=='Inventory' then
        local ix=Storage.Build(r)
        local function view(key,name,extra) local v={key=key,name=name,parent=detail};for k,x in pairs(extra or {}) do v[k]=x end;return v end
        local function age(p)
            if type(p.time)~='number' or p.time<=0 or type(now)~='number' then return p.direct and 'Direct scan; age unknown' or 'Cached; observation time unknown' end
            local min=math.max(0,math.floor((now-p.time)/60));return (p.direct and 'Observed ' or 'Cache imported ')..min..' min ago'..(p.direct and '' or '; observation unknown')..(p.changedAt and (' | cache change detected '..math.max(0,math.floor((now-p.changedAt)/60))..' min ago') or '')..(p.previousObservation and ' | older direct snapshot retained separately' or '')
        end
        local function itemRow(x) add(t,x.name,'x'..x.qty..' | '..Storage.Label(x.location)..' | '..x.slots..' recorded slots',nil) end
        if not detail then
            add(t,'All storage items','Search by item name or location across all recorded storage',nil,view('allStorage','All storage items'))
            add(t,'Storage overview','Personal, guild, housing, craft and characters; deduplicated per location',nil,view('cache','Storage overview'))
            add(t,'Refresh storage data','Import latest available cache; no bank visit required',nil,view('storageRefresh','Refresh storage data'))
            for key,b in pairs(r.bags or {}) do if key=='BAG_BACKPACK' or key=='BAG_WORN' then add(t,P.Bag(key),str(b.occupied)..' slots / '..str(b.capacity)..' capacity | '..str(b.status),nil,view(key,P.Bag(key))) end end
        elseif detail.key=='cache' then
            for _,c in ipairs(Storage.Categories) do local list=ix.groups[c[1]];local total=0;for _,p in ipairs(list) do total=total+p.count end;add(t,c[2],#list>0 and (#list..' locations | '..total..' recorded slots') or 'No recorded data',nil,view('storageGroup',c[2],{category=c[1]})) end
            add(t,'Coverage','Cached observation dates unknown | '..ix.conflicts..' conflicting slot records excluded. Guild permissions unverified.')
        elseif detail.key=='storageGroup' then
            for _,p in ipairs(ix.groups[detail.category] or {}) do add(t,p.name,(p.count==0 and not p.direct and 'No cached slots; verify contents' or p.count..' recorded slots')..' | '..age(p),nil,view('cacheLocation',p.name,{placeKey=p.key})) end
            if #t==0 then add(t,'No recorded data','Refresh cache or visit this storage if exact current contents are needed.') end
        elseif detail.key=='cacheLocation' then
            local p=ix.places[detail.placeKey];if p then for _,x in ipairs(p.items) do itemRow(x) end end
        elseif detail.key=='allStorage' then for _,x in ipairs(ix.all) do itemRow(x) end
        else local b=(r.bags or {})[detail.key];if b then for _,p in ipairs(b.items or {}) do local flags={};if p.locked then flags[#flags+1]='LOCKED' end;if p.bound then flags[#flags+1]='BOUND' end;if p.canTrade==true then flags[#flags+1]='TRADEABLE' end;if p.collectionPiece then flags[#flags+1]=p.collectionUnlocked==true and 'COLLECTED' or p.collectionUnlocked==false and 'MISSING' or 'COLLECTION UNKNOWN' end;add(t,p.name,'x'..str(p.stack)..' | '..table.concat(flags,' / ')..price(p.ttc),p.collectionUnlocked);t[#t].statusField=p.collectionPiece==true end end
        end
    end
    if tab=='Motifs' and not detail then table.sort(t,function(a,b) local x,y=a.counts,b.counts; local am=x and x.known>0 and x.missing>0 and x.unknown==0; local bm=y and y.known>0 and y.missing>0 and y.unknown==0; if not not am~=not not bm then return not not am end; if am and x.missing~=y.missing then return x.missing<y.missing end; return a.name<b.name end) elseif tab~='Sets' and not (tab=='Progress' and not detail) then table.sort(t,function(a,b) return a.name<b.name end) end
    return t
end
local W,ui,serial=WINDOW_MANAGER,{},0
local function trace(kind,message)
    if U.logger then pcall(U.logger,kind,tostring(message)) end
end
function U.SetLogger(fn) U.logger=fn end
local function guarded(fn,...) local ok,err=pcall(fn,...); if not ok then trace('error',err); d('[ECA V'..VERSION..'] UI error: '..tostring(err)) end; return ok end
local function control(parent,typ) serial=serial+1; return W:CreateControl('ECADashControl'..serial,parent,typ) end
local function pos(c,p,x,y,w,h) c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y); c:SetDimensions(w,h); return c end
local function rect(p,x,y,w,h,col,border) local c=pos(control(p,CT_BACKDROP),p,x,y,w,h); c:SetMouseEnabled(false); c:SetCenterColor(unpack(col)); c:SetEdgeColor(unpack(border or col)); return c end
local function label(p,x,y,w,h,txt,font,col) local c=pos(control(p,CT_LABEL),p,x,y,w,h); c:SetMouseEnabled(false); c:SetFont(font or 'ZoFontGame'); c:SetColor(unpack(col or C.white)); c:SetText(txt or ''); c:SetVerticalAlignment(TEXT_ALIGN_CENTER); if TEXT_WRAP_MODE_ELLIPSIS and c.SetWrapMode then c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS) end; return c end
-- Real ESO template, not an invisible CT_BUTTON parented to a disabled backdrop.
local function button(p,x,y,w,h,txt,fn)
    serial=serial+1
    local b=pos(W:CreateControlFromVirtual('ECADashButton'..serial,p,'ZO_DefaultButton'),p,x,y,w,h)
    b:SetText(txt); b:SetMouseEnabled(true); b:SetEnabled(true)
    b:SetHandler('OnClicked',function()
        trace('click',txt); guarded(fn)
    end)
    return b,b
end
local function setcol(c,col) c:SetColor(unpack(col)) end
local function close() if ui.search then ui.search:LoseFocus() end; if ui.window then if ui.registered then SCENE_MANAGER:HideTopLevel(ui.window) else ui.window:SetHidden(true); if ui.ownsCursor and type(SetGameCameraUIMode)=='function' then SetGameCameraUIMode(false) end end; ui.ownsCursor=false end end
local function clearQuery()
    ui.query='';ui.page=1
    if ui.search then ui.clearingSearch=true;ui.search:SetText('');ui.clearingSearch=false end
end
local function selectTab(tab) if ui.search then ui.search:LoseFocus() end; trace('tab',tab); ui.tab=tab; ui.detail=nil; ui.filterMode=0; clearQuery(); U.Render() end
local function statusText(a,tab)
    if a==nil then return 'UNKNOWN' end
    if tab=='Collectibles' then return a and 'UNLOCKED' or 'LOCKED' end
    if tab=='Sets' then return a and 'COLLECTED' or 'MISSING' end
    if tab=='Traits' or tab=='Recipes' or tab=='Motifs' then return a and 'KNOWN' or 'NOT LEARNED' end
    return a and 'COMPLETE' or 'MISSING'
end
local function goGiver(q,parent)
    local loc=ESOCharacterAudit_Quests.NavigationChoices(q)
    if #loc==1 and not loc[1].ambiguous then if U.questMap then U.questMap(loc[1]) end
    elseif #loc>0 then ui.detail={key='questLocations',name='Choose quest giver',quest=q,parent=parent}; clearQuery(); U.Render() end
end
local function goMap(q,parent)
    if ESOCharacterAudit_Quests.IsActive(q) and U.questObjective then U.questObjective(q) else goGiver(q,parent) end
end
local function fullScanAge(r,now)
    local t=r.finished or r.time
    if type(now)~='number' or type(t)~='number' or t<=0 or t>now then return 'unknown' end
    return tostring(math.floor((now-t)/60))..' min'
end
local function build()
    if ui.built then return end
    if ui.window then ui.window:SetHidden(true); error('UI initialization previously failed; /reloadui before retry') end
    local w,h=1000,682; local p=W:CreateTopLevelWindow('ECADashboardWindow'); ui.window=p; p:SetDimensions(w,h); p:SetAnchor(CENTER,GuiRoot,CENTER,0,0); p:SetMovable(false); p:SetMouseEnabled(true); p:SetClampedToScreen(true); p:SetHidden(true); if DT_HIGH then p:SetDrawTier(DT_HIGH) end
    if p.SetScale then p:SetScale(math.max(.3,math.min(1,(GuiRoot:GetWidth()-30)/w,(GuiRoot:GetHeight()-30)/h))) end
    rect(p,0,0,w,h,C.bg,C.edge); rect(p,0,0,w,3,C.gold); ui.header=label(p,24,14,660,36,'CHARACTER AUDIT','ZoFontWinH1',C.gold); ui.sub=label(p,25,52,760,25,'','ZoFontGame',C.muted)
    button(p,704,20,100,32,'Stop',function() if U.stop then U.stop() end end); button(p,814,20,105,32,'Scan',function() if U.scan then U.scan() end end); button(p,931,20,45,32,'X',close)
    ui.tabMarkers={}; local tx=24; local widths={60,74,84,55,59,65,65,96,76,65,79,77,64}
    for i,t in ipairs(tabs) do
        local tabName=t; local tw=widths[i]
        button(p,tx,88,tw,37,t,function() selectTab(tabName) end)
        -- Independent top accent: no text changes, no movement, no input interception.
        local marker=rect(p,tx+4,84,tw-8,3,C.gold)
        marker:SetHidden(true); ui.tabMarkers[t]=marker
        tx=tx+tw+2
    end
    ui.over=pos(control(p,CT_CONTROL),p,24,142,952,462); ui.list=pos(control(p,CT_CONTROL),p,24,142,952,462)
    ui.cards={}; for i,t in ipairs({'Sets','Traits','Recipes','Motifs','Collectibles','Progress','Inventory','Data status'}) do local x=((i-1)%2)*482; local y=math.floor((i-1)/2)*113; local c=pos(control(ui.over,CT_CONTROL),ui.over,x,y,470,106); rect(c,0,0,470,106,C.card,C.edge); local a={}; a.label=label(c,16,5,430,20,t,'ZoFontGameBold',C.gold); a.value=label(c,16,25,430,32,'','ZoFontWinH1',C.white); a.note=label(c,16,59,430,24,'','ZoFontGame',C.muted); rect(c,16,91,438,7,C.edge); a.bar=rect(c,16,91,1,7,C.green); local tabName=t; button(c,352,8,105,28,'Open',function() if tabName=='Data status' then selectTab('Progress');ui.detail={key='dataStatus',name='Data status'};U.Render() else selectTab(tabName) end end); ui.cards[t]=a end
    ui.listTitle=label(ui.list,0,0,380,30,'','ZoFontGameBold',C.white); ui.back=button(ui.list,0,35,80,32,'Back',function() ui.search:LoseFocus(); ui.detail=ui.detail and ui.detail.parent or nil; clearQuery(); U.Render() end)
    ui.giver=button(ui.list,392,0,175,30,'Show giver on map',function() if ui.detail and ui.detail.quest then goGiver(ui.detail.quest,ui.detail) end end)
    ui.objective=button(ui.list,573,0,185,30,'Show objective',function() if ui.detail and ui.detail.quest and U.questObjective then U.questObjective(ui.detail.quest) end end)
    ui.saveGoal=button(ui.list,764,0,188,30,'Add to My Goals',function() if ui.detail and ui.detail.quest and U.questGoal then U.questGoal(ui.detail.quest); U.Render() end end)
    ui.shopSave=button(ui.list,764,0,188,30,'Add to shopping',function() local r=U.snapshot and U.snapshot(); if r and r.shopping and ui.detail and ui.detail.goal then local S=ESOCharacterAudit_Shopping; local x=S.Current(r,ui.detail.goal); if x then S.Toggle(r.shopping,x) end; U.Render() end end)
    local fb,fl=button(ui.list,90,35,130,32,'Missing',function() ui.filterMode=(ui.filterMode+1)%3; ui.page=1; U.Render() end); ui.filter=fl; ui.filterButton=fb
    -- Native keyboard edit template: explicit focus, descriptive hint, live filter, clear.
    ui.searchBG=rect(ui.list,230,35,630,32,C.card,C.edge)
    serial=serial+1
    ui.search=pos(W:CreateControlFromVirtual('ECADashSearch'..serial,ui.list,'ZO_DefaultEditForBackdrop'),ui.list,240,36,610,30)
    ui.search:SetFont('ZoFontGame'); ui.search:SetColor(unpack(C.white)); ui.search:SetMouseEnabled(true); ui.search:SetEditEnabled(true); ui.search:SetMaxInputChars(100)
    ui.search:SetDefaultText('Search names and details...')
    ui.search:SetHandler('OnMouseDown',function(self,buttonCode) if buttonCode==MOUSE_BUTTON_INDEX_LEFT or buttonCode==nil then self:TakeFocus() end end)
    ui.search:SetHandler('OnTextChanged',function(self) ui.query=self:GetText():lower(); ui.page=1; if not ui.refreshing and not ui.clearingSearch then guarded(U.Render) end end)
    ui.search:SetHandler('OnEscape',function(self) self:LoseFocus() end)
    ui.search:SetHandler('OnEnter',function(self) self:LoseFocus() end)
    ui.clearSearch=button(ui.list,866,35,86,32,'Clear',function() clearQuery();ui.search:LoseFocus();U.Render() end)
    ui.rows={}; for i=1,8 do local row=pos(control(ui.list,CT_CONTROL),ui.list,0,75+(i-1)*44,952,40); local bg=rect(row,0,0,952,40,C.card,C.edge); local a={row=row,bg=bg}; a.name=label(row,12,0,680,22,'','ZoFontGameBold'); a.detail=label(row,12,20,680,18,'','ZoFontGameSmall',C.muted); a.status=label(row,690,0,160,40,'','ZoFontGameBold',C.muted); a.status:SetHorizontalAlignment(TEXT_ALIGN_RIGHT); a.progressBG=rect(row,710,32,140,4,C.edge);a.progressBar=rect(row,710,32,1,4,C.green); a.open=button(row,859,5,85,30,'Open',function() if a.data and a.data.action then local act=a.data.action; if act.key=='openToday' then selectTab('Goals'); ui.detail={key='goalToday',name='What should I do today?'}; U.Render(); return elseif act.key=='farmSetting' then local r=U.snapshot and U.snapshot(); if r then ESOCharacterAudit_Farming.Change(r,act); U.Render() end; return elseif act.key=='shopSetting' or act.key=='shopRemove' then local r=U.snapshot and U.snapshot(); if r and r.shopping then if act.key=='shopRemove' then ESOCharacterAudit_Shopping.Remove(r.shopping,act.savedKey) elseif act.field=='budget' or act.field=='ceiling' or act.field=='tolerance' then r.shopping[act.field]=act.value end; U.Render() end; return elseif act.key=='zoneTrack' then if U.zoneTrack then U.zoneTrack(act.zoneId,act.completionType) end; return elseif act.key=='storageRefresh' then if U.storageScan then U.storageScan() end; return elseif act.key=='zoneScan' then if U.zoneScan then U.zoneScan() end; return elseif act.key=='questScan' then if U.questScan then U.questScan() end; return elseif act.key=='questLocal' then if U.questLocal then U.questLocal() end; return elseif act.key=='questPins' then if U.questPins then U.questPins(act.mapId,nil,act.mapKey) end; return elseif act.key=='farmWaypoint' then if U.farmMap then U.farmMap(act.location) end; return elseif act.key=='questWaypoint' then if U.questMap then U.questMap(act.location) end; return end; ui.search:LoseFocus(); ui.detail=act; clearQuery(); U.Render() end end); a.map=button(row,785,5,69,30,'Map',function() if a.data and a.data.quest then goMap(a.data.quest,a.data.action) elseif a.data and a.data.shopGoal then local r=U.snapshot and U.snapshot(); if r and r.shopping then local S=ESOCharacterAudit_Shopping; local x=S.Current(r,a.data.shopGoal); if x then S.Toggle(r.shopping,x) end; U.Render() end end end); ui.rows[i]=a end
    ui.prev=button(ui.list,0,435,85,28,'Prev',function() ui.page=math.max(1,ui.page-1); U.Render() end); ui.pages=label(ui.list,100,435,750,28,'','ZoFontGameSmall',C.muted); ui.next=button(ui.list,867,435,85,28,'Next',function() ui.page=math.min(ui.maxPage or 1,ui.page+1); U.Render() end)
    ui.foot=label(p,24,615,952,20,'','ZoFontGameSmall',C.muted); ui.support=label(p,24,638,952,18,'ECA is free. Voluntary Crown Store DLC gifts help expand testing.','ZoFontGameSmall',C.muted); ui.wishlist=label(p,24,658,824,18,'DLC wishlist: Summerset, Elsweyr, Dragonhold, Clockwork City, Necrom, Gold Road.','ZoFontGameSmall',C.muted); ui.version=label(p,860,658,116,18,'v'..VERSION,'ZoFontGameSmall',C.muted); ui.version:SetHorizontalAlignment(TEXT_ALIGN_RIGHT); ui.support:SetHidden(true); ui.wishlist:SetHidden(true); ui.tab='Goals'; ui.page=1; ui.filterMode=0; ui.query=''
    if SCENE_MANAGER and SCENE_MANAGER.RegisterTopLevel and SCENE_MANAGER.ShowTopLevel and SCENE_MANAGER.HideTopLevel then SCENE_MANAGER:RegisterTopLevel(p,true); ui.registered=true end
    ui.built=true
end
local function render()
    local r=U.snapshot and U.snapshot() or nil
    ui.over:SetHidden(ui.tab~='Overview'); ui.support:SetHidden(ui.tab~='Overview'); ui.wishlist:SetHidden(ui.tab~='Overview'); ui.list:SetHidden(ui.tab=='Overview'); for t,marker in pairs(ui.tabMarkers) do marker:SetHidden(t~=ui.tab) end
    ui.header:SetText(r and title((r.profile or {}).name or r.character) or 'CHARACTER AUDIT')
    local p=r and r.profile or {}; ui.sub:SetText(r and (str(p.class)..'  /  '..str(p.race)..'  /  Level '..str(p.level)..'  /  CP '..str(p.champion)) or 'No character snapshot yet. Select Scan.')
    ui.foot:SetText((U.busy and 'SCAN RUNNING | showing last saved snapshot' or r and ESOCharacterAudit_State.Valid(r) and ((r.fullAttempt and r.fullAttempt.retainedPrevious and 'PREVIOUS SNAPSHOT | ' or r.status~='finished' and 'PARTIAL | ' or '')..'Full scan age: '..fullScanAge(r,type(GetTimeStamp)=='function' and GetTimeStamp() or nil)..'  |  API warnings: '..str(r.apiErrorFunctions)..'  |  Section errors: '..str(r.sectionErrorCount)..'  |  /eca errors') or 'No full character scan | Individual sections may contain data')..'  |  Read-only')
    r=r or {}; if ui.tab=='Overview' then local v=metrics(r); for t,a in pairs(ui.cards) do local x=v[t]; if t=='Data status' then a.value:SetText(r.fullAttempt and r.fullAttempt.retainedPrevious and 'Retained' or ESOCharacterAudit_State.Valid(r) and (r.status=='finished' and 'Scan finished' or 'Partial scan') or 'No full scan'); a.note:SetText('Open for data freshness & coverage');a.bar:SetHidden(true) elseif x then local total=x.known+x.missing+x.unknown; a.value:SetText(total>0 and (x.known..' / '..total) or 'No data'); a.note:SetText((t=='Collectibles' and (x.missing..' locked (availability varies)'..(x.unknown>0 and (' / '..x.unknown..' unknown') or '')) or badge(x))..(t=='Progress' and ' (lore books)' or '')); a.bar:SetWidth(math.max(1,total>0 and 438*x.known/total or 1)); a.bar:SetHidden(total==0 or x.known==0); else local b=(r.bags or {}).BAG_BACKPACK or {}; a.value:SetText(b.occupied and (b.occupied..' / '..str(b.capacity)) or 'No data'); a.note:SetText('Backpack slots | open Inventory for details'); a.bar:SetWidth(math.max(1,n(b.capacity)>0 and math.min(438,438*n(b.occupied)/b.capacity) or 1)); a.bar:SetHidden(not b.occupied or b.occupied==0) end end
    else
        local q=(ui.tab=='Quests' or ui.tab=='Zones' or ui.tab=='Goals') and ui.detail and ui.detail.key=='questCard' and ui.detail.quest or nil
        local Q=ESOCharacterAudit_Quests; local c=r.questNavigator or {}; if q then q=Q.Resolve(q,c); ui.detail.quest=q end
        ui.giver:SetHidden(not q); ui.objective:SetHidden(not q); ui.saveGoal:SetHidden(not q); if q then ui.giver:SetEnabled(#Q.NavigationChoices(q)>0);ui.giver:SetHidden(#Q.NavigationChoices(q)==0); ui.objective:SetEnabled(Q.IsActive(q));ui.objective:SetHidden(not Q.IsActive(q)); ui.saveGoal:SetEnabled(type(q.id)=='number' and q.id>0); ui.saveGoal:SetText(Q.IsSaved(c,q) and 'Remove from Goals' or 'Add to My Goals') end
        local sx=(ui.tab=='Shopping' and ui.detail and ui.detail.key=='shopCard' or (ui.tab=='Goals' or ui.tab=='Zones') and ui.detail and ui.detail.key=='goalCard') and ui.detail.goal or nil; local S=ESOCharacterAudit_Shopping; sx=sx and S.Current(r,sx); local canSave=sx and r.shopping and S.Key(sx) and S.Eligibility(sx); ui.shopSave:SetHidden(not canSave); if canSave then ui.shopSave:SetText(S.IsSaved(r.shopping,sx) and 'Remove from shopping' or 'Add to shopping') end
        ui.listTitle:SetWidth(q and 380 or canSave and 750 or 952); ui.listTitle:SetText(ui.detail and (ui.tab..' / '..P.Text(title(ui.detail.name),p.name or r.character)) or ui.tab); ui.back:SetHidden(not ui.detail); ui.filter:SetText(({[0]='All items',[1]=ui.tab=='Collectibles' and 'Locked only' or 'Missing only',[2]='Unknown only'})[ui.filterMode]); local list={}; local forceAll=ui.tab=='Zones' or ui.tab=='Shopping' or ui.tab=='Quests' or ui.tab=='Goals' or ui.tab=='Inventory' or ui.tab=='Character' or ui.tab=='Progress' and (not ui.detail or ui.detail.key=='dataStatus' or ui.detail.key=='loreRoot' or ui.detail.key=='goals' or ui.detail.key=='budget' or ui.detail.key=='skillPoints' or ui.detail.key=='skillSources' or ui.detail.key=='skillSourceGroup' or ui.detail.key=='skillQuestCard' or ui.detail.key=='mythicCard' or ui.detail.key=='scribing' or ui.detail.key=='scribeScript' or ui.detail.key=='scribeGrimoire') or ui.tab=='Sets' and ui.detail and ui.detail.key=='piece' or ui.tab=='Collectibles' and ui.detail and (ui.detail.key=='combinations' or ui.detail.key=='combination'); ui.filterButton:SetHidden(not not forceAll)
        for _,a in ipairs(rows(r,ui.tab,ui.detail,type(GetTimeStamp)=='function' and GetTimeStamp() or nil,ui.query)) do a.name=P.Text(a.name,p.name or r.character):gsub('^%d+%.%s+',''); a.detail=P.Text(a.detail,p.name or r.character); if (forceAll or filterMatch(a,ui.filterMode,hasCollectionStatus(ui.tab,ui.detail,a))) and ((ui.query or '')=='' or (a.name..' '..a.detail):lower():find(ui.query,1,true)) then list[#list+1]=a end end
        local matchingCount=0;for _,a in ipairs(list) do if not a.summary then matchingCount=matchingCount+1 end end
        if ui.tab=='Goals' and ui.detail and ui.detail.key=='goalCategory' and ui.detail.category=='storage' and (ui.query or '')=='' then matchingCount=#ESOCharacterAudit_Goals.Category(r,'storage') end
        local pages,pg,used={}, {},0
        local function push(d,h) if #pg>0 and (#pg>=8 or used+h+4>352) then pages[#pages+1]=pg;pg={};used=0 end;d.height=h;pg[#pg+1]=d;used=used+h+4 end
        local function wrap(txt,width)
            local lines,line={},'';local measure=ui.rows[1].detail
            local function fits(v) local w=measure.GetStringWidth and measure:GetStringWidth(v);return type(w)=='number' and w>0 and w<=width or (not w or w==0) and #v<=math.floor(width/8) end
            if not txt:find('\n',1,true) and fits(txt) then return {txt} end
            for para in (txt..'\n'):gmatch('(.-)\n') do
                line='';for word in para:gmatch('%S+') do local nextLine=line=='' and word or line..' '..word;if line~='' and not fits(nextLine) then lines[#lines+1]=line;line=word else line=nextLine end end;lines[#lines+1]=line
            end;return lines
        end
        local cards=ui.detail and (ui.detail.key=='goalCard' or ui.detail.key=='shopCard' or ui.detail.key=='questCard' or ui.detail.key=='piece')
        local farm=ui.tab=='Zones' and ui.detail and type(ui.detail.key)=='string' and ui.detail.key:sub(1,4)=='farm'
        for _,d in ipairs(list) do
            local informative=not hasCollectionStatus(ui.tab,ui.detail,d)
            local secondary=d.quest or d.shopGoal
            -- Preserve full detail text on detail cards, farm views and informational rows without a drill-down.
            if farm or cards or not d.action then
                local width=secondary and 550 or informative and (d.action and 810 or 906) or 660
                local lines=wrap(d.detail,width);local i=1
                repeat
                    local item={};for k,v in pairs(d) do item[k]=v end
                    if i>1 then item.name='';item.action=nil;item.quest=nil;item.shopGoal=nil;item.progress=nil;item.counts=nil;item.known=nil;item.goalStatus=nil;item.goalColor=nil;item.continuation=true end
                    local last=math.min(#lines,i+11);item.detail=table.concat(lines,'\n',i,last)
                    push(item,math.max(40,(item.name~='' and 24 or 6)+(last-i+1)*18+4));i=last+1
                until i>#lines
            else push(d,40) end
        end
        if #pg>0 or #pages==0 then pages[#pages+1]=pg end
        ui.maxPage=#pages;ui.page=math.min(ui.maxPage,math.max(1,ui.page));local y=75;for i,a in ipairs(ui.rows) do local d=pages[ui.page][i]; a.data=d; a.row:SetHidden(not d); a.open:SetHidden(not (d and d.action)); a.map:SetHidden(not (d and (d.quest or d.shopGoal)));a.progressBG:SetHidden(not (d and d.progress));a.progressBar:SetHidden(not (d and d.progress and d.progress>0));if d then if d.progress then a.progressBar:SetWidth(math.max(1,140*d.progress)) end; local h=d.height or 40; a.row:ClearAnchors();a.row:SetAnchor(TOPLEFT,ui.list,TOPLEFT,0,y);a.row:SetHeight(h);a.bg:SetHeight(h);y=y+h+4; local qr=d.quest; local secondary=qr or d.shopGoal; local informative=d.continuation or not hasCollectionStatus(ui.tab,ui.detail,d); local wide=informative and not d.shopGoal; local width=secondary and 570 or wide and (d.action and 830 or 926) or 680; a.name:SetWidth(width); a.detail:SetWidth(width); a.detail:ClearAnchors();a.detail:SetAnchor(TOPLEFT,a.row,TOPLEFT,12,d.name=='' and 4 or 20);a.detail:SetHeight(h-(d.name=='' and 8 or 22)); a.name:SetHidden(d.name==''); a.status:ClearAnchors(); a.status:SetAnchor(TOPLEFT,a.row,TOPLEFT,secondary and 590 or 690,0); a.status:SetWidth(secondary and 185 or 160);a.status:SetHeight(d.progress and 30 or 40); if qr then local canMap=Q.IsActive(qr) or #Q.NavigationChoices(qr)>0; a.map:SetEnabled(canMap); a.map:SetHidden(not canMap);a.map:SetText('Map') elseif d.shopGoal then a.map:SetEnabled(r.shopping~=nil); a.map:SetText(S.IsSaved(r.shopping,d.shopGoal) and 'Saved' or 'Add') end; a.open:SetText(d.action and d.action.key=='farmSetting' and (d.action.field=='mode' and 'Set' or d.action.field=='reset' and 'Reset' or 'Toggle') or d.action and (d.action.key=='zoneTrack' or d.action.key=='questPins') and 'Map' or d.action and d.action.key=='shopRemove' and 'Remove' or d.action and d.action.key=='shopSetting' and 'Set' or d.action and (d.action.key=='questWaypoint' or d.action.key=='farmWaypoint') and 'Mark' or d.action and d.action.key=='storageRefresh' and 'Refresh' or d.action and (d.action.key=='questScan' or d.action.key=='questLocal' or d.action.key=='zoneScan') and 'Scan' or 'Open'); a.name:SetText(d.name); a.detail:SetText(d.detail); a.status:SetText(d.goalStatus or (d.counts and badge(d.counts,ui.tab) or (informative and '' or statusText(d.known,ui.tab))));a.status:SetHidden(informative); setcol(a.status,C[d.goalColor] or (d.counts and (d.counts.missing>0 and C.amber or d.counts.unknown>0 and C.muted or d.counts.known>0 and C.green or C.muted)) or (d.known==true and C.green or d.known==false and C.amber or C.muted)) end end
        ui.prev:SetEnabled(ui.page>1);ui.next:SetEnabled(ui.page<ui.maxPage);ui.clearSearch:SetEnabled((ui.query or '')~='');ui.pages:SetText('Page '..ui.page..' / '..ui.maxPage..'  |  '..matchingCount..((ui.tab=='Goals' and ui.detail and (ui.detail.key=='goalStorageGroup' or ui.detail.key=='goalCategory' and ui.detail.category=='storage')) and ' matching items' or ' matching rows')..'  |  '..(matchingCount==0 and ((ui.query or '')~='' and 'No search results; clear search' or 'No recorded matches; check coverage if needed') or 'Search by name or details'))
    end
end
function U.Render()
    if not ui.built or ui.refreshing then return end
    ui.refreshing=true
    local ok,err=pcall(render)
    ui.refreshing=false
    if not ok then error(err,0) end
end
function U.Show(snapshot,scan,force,stop)
    U.snapshot=snapshot; U.scan=scan; U.stop=stop; build()
    if not ui.window:IsHidden() and not force then close(); return end
    if ui.registered then SCENE_MANAGER:ShowTopLevel(ui.window) else
        ui.window:SetHidden(false)
        if type(SetGameCameraUIMode)=='function' then SetGameCameraUIMode(true); ui.ownsCursor=true end
    end
    trace('show','dashboard shown via '..(ui.registered and 'scene manager' or 'fallback'))
    -- Slash commands run while chat still owns the cursor; restore UI mode if necessary.
    if type(zo_callLater)=='function' then zo_callLater(function()
        if not ui.window:IsHidden() and ui.registered and SCENE_MANAGER and SCENE_MANAGER.IsInUIMode and not SCENE_MANAGER:IsInUIMode() then guarded(function() SCENE_MANAGER:SetInUIMode(true) end) end
    end,100) end
    guarded(U.Render)
end
function U.Select(tab) for _,t in ipairs(tabs) do if t:lower()==tab:lower() then selectTab(t); return true end end; return false end
function U.Close() close() end
function U.InvalidateDetails() while ui.detail and (ui.detail.goal or ui.detail.key=='piece' or ui.detail.key=='goalStorageGroup') do ui.detail=ui.detail.parent;ui.page=1 end end
function U.SetBusy(v) U.busy=v; if ui.built and not ui.window:IsHidden() then guarded(U.Render) end end

-- UI-only shortcuts into existing Quest Navigator views.
function U.OpenQuestView(key)
    if not ui.built then return false end
    if key~='questSaved' and key~='questZone' then return false end
    selectTab('Quests')
    local r=U.snapshot and U.snapshot() or {};local zone=(r.questNavigator or {}).currentZone
    ui.detail={key=key,name=key=='questSaved' and 'My Goals' or (zone or 'Current zone'),zone=key=='questZone' and zone or nil}
    U.Render();return true
end
