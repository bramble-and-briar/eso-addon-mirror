local A=CZEncounterGuide
local EM=EVENT_MANAGER
A.defaults={language="auto",bookOpacity=.81,art=true,diagrams=true, enabled=true,dungeon=true,trial=true,arena=true,nonHM=true,hm=true,unknown=true,
    fontSize=19,width=500,background=true,opacity=.86, duration=0, x=.76,y=.28,
    textColor={1,1,1},skillColor={.91,.855,.665},hmColor={.93,.62,.49},
    maps={},calibration={},notes={},watch={}}
function A:Print(msg) d("|cD5B56C[CZ]|r "..msg) end
function A:Clean(s)
    if type(s)~="string" then return "" end
    return (s:gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("%^.*$",""):gsub("’","'"):gsub("‘","'"):gsub("^%s+",""):gsub("%s+$",""))
end
function A:Norm(s)
    s=self:Clean(s):lower()
    s=s:gsub("^the%s+",""):gsub(" ii$"," 2"):gsub(" i$"," 1")
    -- Ignore typography differences without fuzzy matching/translating NPC names.
    -- Lua patterns treat UTF-8 byte-wise, so strip each full-width glyph separately.
    for _,punct in ipairs({"·","・","•","’","‘","＇","－","—","–","，","。","：","　","（","）"}) do
        s=s:gsub(punct,"")
    end
    return (s:gsub("[%s%p]",""))
end
function A:CurrentZone()
    local index=GetUnitZoneIndex("player")
    if index and index>0 then return tonumber(GetZoneId(index)) or 0 end
    return 0
end
function A:ZoneName(v)
    if not v then return "" end
    if v.zoneId and v.zoneId>0 and GetZoneNameById then
        local n=self:Clean(GetZoneNameById(v.zoneId))
        if n~="" and n~="NAME IS MISSING" then
            -- Preserve selected language even if game differs; search still includes actual localized name.
            local game=GetCVar("language.2"):lower()
            local gameZH=game:sub(1,2)=="zh" or game=="cn"
            if (self.language=="zh" and gameZH) or (self.language=="en" and game:sub(1,2)=="en") or v.dynamic then return n end
        end
    end
    return self:T(v.name)
end
function A:Names(v)
    local n={self:Norm(v.name[1]),self:Norm(v.name[2])}
    if v.key:sub(1,2)=="nm" then n[#n+1]=self:Norm((v.name[2]:gsub(" · 夜市",""))) end
    if v.zoneId and GetZoneNameById then n[#n+1]=self:Norm(GetZoneNameById(v.zoneId)) end
    return n
end
function A:MatchesName(v,name,allowBase)
    local n=self:Norm(name)
    if n=="" then return false end
    for _,x in ipairs(self:Names(v)) do
        if x~="" and (n==x or (allowBase and (n==x:gsub("[12]$","") or (x:sub(-1)=="2" and n==x:sub(1,-2).."1")))) then return true end
    end
    return false
end
-- Alternate instance IDs (e.g. new versions) must not create empty cards
-- for an already documented activity. Only a unique exact localized name,
-- within the matching activity type when known, is sufficient to alias it.
function A:FindGuideName(name,kind)
    local found
    if self:Norm(name)=="" then return end
    for _,v in ipairs(self.catalog) do
        if not v.dynamic and #v.bosses>0 and (not kind or v.kind==kind) and self:MatchesName(v,name,false) then
            if found then return end
            found=v
        end
    end
    return found
end
function A:BuildCatalog()
    self.byZone={}
    for _,v in ipairs(self.catalog) do if v.zoneId then self.byZone[v.zoneId]=v end end
    if GetNumActivitiesByType and GetActivityIdByTypeAndIndex and GetActivityZoneId then
        local types={{LFG_ACTIVITY_DUNGEON,"dungeon"},{LFG_ACTIVITY_MASTER_DUNGEON,"dungeon"},{LFG_ACTIVITY_TRIAL,"trial"},{LFG_ACTIVITY_ARENA,"arena"},{LFG_ACTIVITY_ENDLESS_DUNGEON,"arena"}}
        for _,spec in ipairs(types) do
            if spec[1] then
                for i=1,GetNumActivitiesByType(spec[1]) do
                    local id=GetActivityIdByTypeAndIndex(spec[1],i)
                    local zone=GetActivityZoneId(id)
                    if self.byZone[zone] then
                        local v=self.byZone[zone]
                        v.activityId=v.activityId or id
                    elseif type(zone)=="number" and zone>0 then
                        local name=self:Clean(GetZoneNameById(zone))
                        if (name=="" or name=="NAME IS MISSING") and GetActivityName then name=self:Clean(GetActivityName(id)) end
                        if name~="" and name~="NAME IS MISSING" then
                            local found=self:FindGuideName(name,spec[2])
                            if found then found.zoneId=found.zoneId or zone
                            else
                                local key="zone"..zone
                                found={key=key,kind=spec[2],zoneId=zone,name={name,name},dynamic=true,bosses={},sets={},motifs={}}
                                self.catalog[#self.catalog+1]=found;self.byKey[key]=found
                            end
                            found.activityId=found.activityId or id
                            self.byZone[zone]=found
                        end
                    end
                end
            end
        end
    end
end
function A:Current()
    if not self.byZone then return end
    local z=self:CurrentZone()
    local known=self.byZone[z]
    if known and not known.dynamic then return known end
    if z>0 and GetZoneNameById then
        local instanced=IsUnitInDungeon and IsUnitInDungeon("player")
        -- Some scripted rooms report a child zone rather than the activity's
        -- canonical ID. Respect the game's reported direct parent only for
        -- an instanced room and an already documented activity.
        if instanced and GetParentZoneId then
            local parent=GetParentZoneId(z)
            local guide=self.byZone[parent]
            if guide and not guide.dynamic and #guide.bosses>0 then
                self.byZone[z]=guide;return guide
            end
        end
        local name=self:Clean(GetZoneNameById(z))
        if name=="" or name=="NAME IS MISSING" then return known end
        -- Never freeze a cache on transient metadata: retry when the instance
        -- flag or actual name changes, even if the unit zone ID stays the same.
        if z==self.lastUnidentified and instanced==self.lastUnidentifiedInstance and name==self.lastUnidentifiedName then return known end
        if instanced or known then
            local guide=self:FindGuideName(name,known and known.kind or nil)
            if guide then
                guide.zoneId=guide.zoneId or z;self.byZone[z]=guide;return guide
            end
        end
        for _,k in ipairs({"nmg","nmm","nmw"}) do
            local v=self.byKey[k]
            if v and self:MatchesName(v,name) then v.zoneId=v.zoneId or z;self.byZone[z]=v;return v end
        end
        self.lastUnidentified=z;self.lastUnidentifiedInstance=instanced;self.lastUnidentifiedName=name
    end
    return known
end
function A:ActiveBosses()
    local out={}
    for slot=1,tonumber(MAX_BOSSES) or 6 do
        local tag="boss"..slot
        if DoesUnitExist(tag) and not IsUnitDead(tag) then
            local name=self:Clean(GetUnitName(tag))
            if name~="" then
                local _,max=GetUnitPower(tag,COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH)
                if name~="NAME IS MISSING" then
                    out[#out+1]={tag=tag,slot=slot,name=name,hp=tonumber(max) or 0}
                end
            end
        end
    end
    return out
end
function A:MatchBoss(v,active)
    local key=self:Norm(active.name)
    if key=="" then return nil end
    if v.key=="lom" and key=="maarselok" then
        if self.transientMap and self.transientMap.key==v.key then return self.transientMap.index end
        return nil
    end
    local map=self.sv.maps[v.key]
    if map and v.bosses[map[key]] then return map[key] end
    local found
    for i,b in ipairs(v.bosses) do
        local match=self:Norm(b.name[1])==key or self:Norm(b.name[2])==key
        for _,alias in ipairs(b.aliases or {}) do if self:Norm(alias)==key then match=true end end
        if match then if found then return nil end; found=i end
    end
    return found
end
function A:IsVeteran()
    return GetCurrentZoneDungeonDifficulty()==DUNGEON_DIFFICULTY_VETERAN
end
function A:CalKey(v,active,index)
    return table.concat({tostring(GetAPIVersion()),v.key,tostring(index),self:Norm(active.name)},":")
end
function A:ResolveMode(v,active,index)
    if v.noHardMode then return self:IsVeteran() and "vet" or "normal" end
    if GetCurrentZoneDungeonDifficulty()==DUNGEON_DIFFICULTY_NORMAL then return "normal" end
    if self.override and self.override.key==v.key and self.override.index==index then return self.override.mode end
    if not self:IsVeteran() then return "unknown" end
    local c=self.sv.calibration[self:CalKey(v,active,index)]
    if c and c.hm and c.vet and c.hm~=c.vet then
        if active.hp==c.hm then return "hm" end
        if active.hp==c.vet then return "vet" end
    end
    return "unknown"
end
function A:CanShow(v,mode)
    if not self.sv.enabled or not self.sv[v.kind] then return false end
    if mode=="hm" then return self.sv.hm end
    if mode=="unknown" then return self.sv.unknown and self.sv.hm and self.sv.nonHM end
    return self.sv.nonHM
end
function A:BossMatch(v,list)
    list=list or self:ActiveBosses()
    local priority=({cr=4,["as"]=3,mgf=4,lc=3})[v.key]
    if priority then
        for _,active in ipairs(list) do if self:MatchBoss(v,active)==priority then return priority,active end end
    end
    for _,active in ipairs(list) do
        local i=self:MatchBoss(v,active)
        if i then return i,active end
    end
end
-- Encounter detection is deliberately independent of combat-event and zone-name timing.
-- Only the existing, local boss unit tags are examined; no combat log listener,
-- remote data, or polling of arbitrary players/NPCs is required.
local function nowMs()
    return GetFrameTimeMilliseconds()
end
function A:ResetEncounter()
    self.lastStamp=nil;self.missed=0;self.override=nil;self.transientMap=nil
    if not self.dragging then self:HideCard() end
end
function A:SyncZone()
    local zone=self:CurrentZone()
    -- A zero zone can be returned briefly during activation. Never retain a
    -- previous-zone card in the meantime; refresh as soon as an ID arrives.
    if self.lastZone~=zone then
        self.lastZone=zone
        self.lastUnidentified=nil
        self.lastCard=nil
        self:ResetEncounter()
    end
    return self:Current()
end
function A:SyncCombat(now)
    now=not not now
    if now~=self.inCombat then
        self.inCombat=now
        self.lastStamp=nil;self.missed=0
        if not now then
            self.override=nil;self.transientMap=nil
            if not self.dragging then self:HideCard() end
        end
    end
end
function A:UpdateMonitor(v)
    local name=self.name.."Encounter"
    -- Poll only inside a documented activity, in combat, or for five seconds
    -- after activation/zone changes. Outside an activity this polls only
    -- zone/combat state, never a combat log or all units.
    local warm=(self.zoneRefreshUntil or 0)>nowMs()
    local needed=self.worldActive and self.sv.enabled and
        (self.inCombat or warm or (v and #v.bosses>0 and self.sv[v.kind]))
    if needed and not self.monitoring then
        self.monitoring=true
        EM:RegisterForUpdate(name,700,function() self:Monitor() end)
    elseif not needed and self.monitoring then
        self.monitoring=false
        EM:UnregisterForUpdate(name)
    end
end
function A:Monitor()
    if not self.worldActive then return end
    local v=self:SyncZone()
    -- The event's boolean can arrive before IsUnitInCombat updates, and
    -- polling can repair a missed event once its brief grace time has passed.
    if nowMs()>=(self.combatGraceUntil or 0) then
        self:SyncCombat(IsUnitInCombat("player"))
    end
    self:Scan(v)
    self:UpdateMonitor(v)
end
function A:Scan(v)
    if not self.worldActive or not self.inCombat or self.dragging then return end
    v=v or self:SyncZone()
    if not v or #v.bosses==0 or not self.sv.enabled or not self.sv[v.kind] then return end
    local list=self:ActiveBosses()
    local index,active=self:BossMatch(v,list)
    if not index then
        if #list>0 then
            -- Known zone + real boss unit, but no exact unique guide match.
            -- Show the actual client name and mapping instructions, not a guess.
            self.missed=0
            self.lastCard=nil
            active=list[1]
            local mode=self:IsVeteran() and (v.noHardMode and "vet" or "unknown") or
                (GetCurrentZoneDungeonDifficulty()==DUNGEON_DIFFICULTY_NORMAL and "normal" or "unknown")
            local stamp=v.key..":unmatched:"..self:Norm(active.name)..":"..mode
            if self.lastStamp~=stamp then
                if self:CanShow(v,mode) then
                    if self:ShowUnmatchedCard(v,active,mode) then self.lastStamp=stamp end
                else self.lastStamp=stamp;self:HideCard() end
            end
        else
            self.missed=(self.missed or 0)+1
            if self.missed>=4 and self.lastStamp then self.lastStamp=nil;self:HideCard() end
        end
        return
    end
    self.missed=0
    local mode=self:ResolveMode(v,active,index)
    local stamp=v.key..":"..index..":"..mode
    if self.lastStamp==stamp then return end
    if self:CanShow(v,mode) then
        -- Stamp only after successful layout: a temporary hidden/loading card
        -- must not suppress the next attempt.
        if self:ShowCard(v,index,mode,false) then
            self.lastStamp=stamp
            self.lastCard={v=v,index=index,mode=mode}
        end
    else
        self.lastStamp=stamp
        self:HideCard()
    end
end
function A:StartCombat(eventState)
    if not self.worldActive then return end
    if type(eventState)=="boolean" then
        self.combatGraceUntil=nowMs()+1400
        self:SyncCombat(eventState)
    else
        self:SyncCombat(IsUnitInCombat("player"))
    end
    local v=self:SyncZone()
    self:Scan(v)
    self:UpdateMonitor(v)
end
function A:ZoneChange(activated)
    if activated then
        self.worldActive=true
        self.combatGraceUntil=nil
    end
    if not self.worldActive then return end
    self.zoneRefreshUntil=nowMs()+5000
    -- A zone event may precede the new player zone/difficulty. Monitor()
    -- handles the late data, and will stop when the warm-up expires.
    self:Monitor()
end
function A:EncounterSettingChanged()
    self:HideCard();self.lastStamp=nil
    if self.worldActive then self:Monitor() end
end
function A:SetOverride(mode)
    local v=self:Current()
    local i=v and self:BossMatch(v)
    if not i or not self:IsVeteran() or v.noHardMode then self:Print(self:L("hmUnavailable"));return end
    if mode=="auto" then self.override=nil
    else self.override={key=v.key,index=i,mode=mode} end
    self:Print(self:L("modeSaved"))
    self.lastStamp=nil
    self:Scan()
end
function A:Record(mode)
    local v=self:Current()
    local i,active
    if v then i,active=self:BossMatch(v) end
    if not i or not self:IsVeteran() or v.noHardMode or active.hp<=0 then self:Print(self:L("hmUnavailable"));return end
    local key=self:CalKey(v,active,i)
    self.sv.calibration[key]=self.sv.calibration[key] or {}
    self.sv.calibration[key][mode]=active.hp
    self:Print(self:L("hpSaved").." "..active.hp)
    self.lastStamp=nil;self:Scan()
end
function A:MapBoss(v,index,slot)
    if not v or not v.bosses[index] then self:Print(self:L("chooseBoss"));return end
    if self:Current()~=v then self:Print(self:L("wrongZone"));return end
    local active=self:ActiveBosses()
    local target
    if slot then
        for _,x in ipairs(active) do if x.slot==slot then target=x end end
    elseif #active==1 then target=active[1]
    elseif #active>1 then self:Print(self:L("ambiguous"));return end
    if not target then self:Print(self:L("noBoss"));return end
    self.sv.maps[v.key]=self.sv.maps[v.key] or {}
    if v.key=="lom" and self:Norm(target.name)=="maarselok" then
        self.transientMap={key=v.key,index=index}
    else
        self.sv.maps[v.key][self:Norm(target.name)]=index
    end
    self:Print(self:L("learned").." "..target.name)
    self.lastStamp=nil;self:Scan()
end
function A:Diagnostic()
    local v=self:Current()
    self:Print(self:L("diag").." "..tostring(self:CurrentZone()).." • "..(v and self:ZoneName(v) or "?"))
    for _,b in ipairs(self:ActiveBosses()) do
        local index=v and self:MatchBoss(v,b)
        local detail=index and (self:T(v.bosses[index].name).." / "..self:L(self:ResolveMode(v,b,index))) or self:L("unmatchedBoss")
        if index and not self:CanShow(v,self:ResolveMode(v,b,index)) then detail=detail.." / "..self:L("cardFilter") end
        self:Print("boss"..b.slot.." | "..b.name.." | "..b.hp.." | "..detail)
    end
end
function A:Replay()
    if not self.lastCard then self:Print(self:L("noBoss"));return end
    local c=self.lastCard
    self:ShowCard(c.v,c.index,c.mode,true)
end
function A:HandleCommand(s)
    s=(s or ""):gsub("^%s+",""):gsub("%s+$","")
    local cmd=s:match("^(%S+)") or ""
    if cmd=="" then self:OpenCurrent()
    elseif cmd=="replay" then self:Replay()
    elseif cmd=="boss" then self:Diagnostic()
    elseif cmd=="hm" or cmd=="vet" or cmd=="auto" then self:SetOverride(cmd)
    elseif cmd=="watch" then
        local v=self:Current()
        if not v then self:Print(self:L("notIn"));return end
        if self:AddWatch(v,s:sub(7)) then self:Print(self:L("saved")) end
    elseif cmd=="recordhm" then self:Record("hm")
    elseif cmd=="recordvet" then self:Record("vet")
    elseif cmd=="map" then
        local i,j=s:match("^map%s+(%d+)%s+(%d+)$")
        if i then self:MapBoss(self:Current(),tonumber(i),tonumber(j)) else self:Print(self:L("help")) end
    else self:Print(self:L("help")) end
end
-- Read the actual set collection catalogue on demand; no item ID guessing.
function A:GetSets(v)
    local names={}
    if GetNextItemSetCollectionId and GetItemSetCollectionCategoryId and GetItemSetCollectionCategoryName then
        local id=GetNextItemSetCollectionId(nil)
        local visited={}
        while id and id>0 and not visited[id] do
            visited[id]=true
            local category=GetItemSetCollectionCategoryName(GetItemSetCollectionCategoryId(id))
            if self:MatchesName(v,category,true) then
                local name=self:Clean(GetItemSetName(id))
                if name~="" then names[#names+1]={name=name,unlocked=GetNumItemSetCollectionSlotsUnlocked(id),total=GetNumItemSetCollectionPieces(id)} end
            end
            id=GetNextItemSetCollectionId(id)
        end
    end
    table.sort(names,function(a,b)return a.name<b.name end)
    return names
end
function A:DescriptionMatches(v,desc)
    local hay=self:Clean(desc):lower():gsub("’","'")
    local candidates={v.name[1],v.name[2]}
    if v.zoneId then candidates[#candidates+1]=GetZoneNameById(v.zoneId) end
    for _,candidate in ipairs(candidates) do
        local needle=self:Clean(candidate):lower():gsub("’","'")
        if #needle>=5 then
            local from,to=hay:find(needle,1,true)
            if from then
                local last=needle:sub(-2)
                if last~=" i" or hay:sub(to+1,to+1)~="i" then return true end
            end
        end
    end
    return false
end
function A:GetAchievements(v)
    local result={}
    local function parse(top,sub,count,matched)
        for i=1,count do
            local id=GetAchievementId(top,sub,i)
            if id and id>0 then
                local name,desc,_,icon,complete=GetAchievementInfo(id)
                local related=matched or self:DescriptionMatches(v,desc)
                if related then
                    local has,idCollect=GetAchievementRewardCollectible(id)
                    local hasTitle,title=GetAchievementRewardTitle(id)
                    local hasDye,dye=GetAchievementRewardDye(id)
                    local reward=has and idCollect or nil
                    local matchTri=v.trifecta and self:Norm(name)==self:Norm(v.trifecta)
                    -- Include exact matching subcategory or named-zone description; show all, no guessed trifecta label.
                    result[#result+1]={id=id,icon=icon,name=self:Clean(name),desc=self:Clean(desc),complete=complete,collectible=reward,title=hasTitle and title or nil,dye=hasDye and dye or nil,tri=matchTri}
                end
            end
        end
    end
    if not GetNumAchievementCategories then return result end
    for c=1,GetNumAchievementCategories() do
        local cat,nSubs,nAch=GetAchievementCategoryInfo(c)
        local catMatched=self:MatchesName(v,cat)
        if nAch>0 then parse(c,nil,nAch,catMatched) end
        for sub=1,nSubs do
            local subName,count=GetAchievementSubCategoryInfo(c,sub)
            local match=catMatched or self:MatchesName(v,subName)
            -- Avoid looking at unrelated subcategory descriptions unless exact category or named match.
            local broad=self:Norm(cat)
            local groupMatches=(v.kind=="dungeon" and (broad:find("dungeon",1,true) or broad:find("地下城",1,true) or broad:find("地牢",1,true))) or
                (v.kind=="trial" and (broad:find("trial",1,true) or broad:find("试炼",1,true))) or
                (v.kind=="arena" and (broad:find("arena",1,true) or broad:find("竞技场",1,true)))
            if match or groupMatches then parse(c,sub,count,match) end
        end
    end
    table.sort(result,function(a,b)
        if not not a.tri~=not not b.tri then return a.tri end
        if not not a.collectible~=not not b.collectible then return a.collectible~=nil end
        return a.name<b.name
    end)
    return result
end
function A:OpenCollectible(id)
    if not id or id<=0 then return end
    if COLLECTIONS_BOOK and COLLECTIONS_BOOK.BrowseToCollectible then
        COLLECTIONS_BOOK:BrowseToCollectible(id)
    else self:Print(self:L("navFail").." "..GetCollectibleName(id)) end
end
function A:TTCPrice(link)
    if not TamrielTradeCentrePrice or type(TamrielTradeCentrePrice.GetPriceInfo)~="function" then return nil,"missing" end
    -- Optional third-party API only: incompatible/missing-price-table errors
    -- must not prevent opening the guide. No native API calls under pcall.
    local ok,info=pcall(TamrielTradeCentrePrice.GetPriceInfo,TamrielTradeCentrePrice,link)
    if ok and type(info)=="table" and type(info.Avg)=="number" and info.Avg>0 then
        return info.Avg,info.EntryCount
    end
    return nil,"unpriced"
end
function A:AddWatch(v,text)
    local link=(text or ""):match("(|H%d*:item:[^|]+|h.-|h)")
    if not link or not GetItemLinkItemId or GetItemLinkItemId(link)<=0 or GetItemLinkName(link)=="" then self:Print(self:L("badLink"));return false end
    local list=self.sv.watch[v.key] or {};self.sv.watch[v.key]=list
    for _,old in ipairs(list) do if GetItemLinkItemId(old)==GetItemLinkItemId(link) then return true end end
    if #list>=100 then return false end
    list[#list+1]=link
    return true
end
function A:Init()
    self.sv=ZO_SavedVars:NewAccountWide("CZEncounterGuide_SavedVariables",1,nil,self.defaults,GetWorldName())
    self:ResolveLanguage()
    self:BuildCatalog()
    ZO_CreateStringId("SI_BINDING_NAME_CZEG_OPEN",self:L("title"))
    ZO_CreateStringId("SI_BINDING_NAME_CZEG_CURRENT",self:L("current"))
    ZO_CreateStringId("SI_BINDING_NAME_CZEG_REPLAY",self:L("replay"))
    self:BuildUI()
    self:BuildSettings()
    SLASH_COMMANDS["/czguide"]=function(s) self:HandleCommand(s) end
    SLASH_COMMANDS["/czguides"]=function() self:Open() end
    SLASH_COMMANDS["/czwatch"]=function(link)
        local v=self.ui.selected or self:Current()
        if not v then self:Print(self:L("notIn"));return end
        if self:AddWatch(v,link) then self:Print(self:L("saved")) end
    end
    EM:RegisterForEvent(self.name,EVENT_PLAYER_ACTIVATED,function() self:ZoneChange(true) end)
    EM:RegisterForEvent(self.name,EVENT_PLAYER_DEACTIVATED,function()
        self.worldActive=false;self.zoneRefreshUntil=nil;self.combatGraceUntil=nil
        EM:UnregisterForUpdate(self.name.."Encounter");self.monitoring=false;self.inCombat=false
        self.lastZone=nil;self.lastCard=nil
        self:ResetEncounter()
    end)
    EM:RegisterForEvent(self.name,EVENT_PLAYER_COMBAT_STATE,function(_,inCombat) self:StartCombat(inCombat) end)
    EM:RegisterForEvent(self.name,EVENT_BOSSES_CHANGED,function() self:Monitor() end)
    EM:RegisterForEvent(self.name,EVENT_ZONE_CHANGED,function() self:ZoneChange(false) end)
    self:ZoneChange(true)
end
EM:RegisterForEvent(A.name,EVENT_ADD_ON_LOADED,function(_,addon)
    if addon~=A.name then return end
    EM:UnregisterForEvent(A.name,EVENT_ADD_ON_LOADED)
    A:Init()
end)
