-- Quest requirements for catalog pickups, independent of language and NPC aliases.
-- Evidence and scope are recorded in docs/access-coverage.md (development package).
-- IDs verified against LibQuestData 2.79. No library is loaded or bundled.
local TN=TamrielNavigator
local Access={}
TN.Access=Access
local rules={}
local function group(kind,ids,steps)
    local rule={kind=kind,steps=steps}
    for _,id in ipairs(ids) do rules[id]=rule end
end
group("none",{6644,6665,6668,6673,6674,6675}) -- blackwood / Deetum-Jas
group("none",{6645,6649,6650,6651,6652,6653}) -- blackwood / Britta Silanus
group("none",{6076,6077}) -- clockwork / Clockwork Facilitator
group("none",{5603,5604}) -- darkbrotherhood / Bounty Board (anvil)
group("none",{5605,5606}) -- darkbrotherhood / Bounty Board (kvatch)
group("none",{6710,6711,6712,6713,6714,6715}) -- deadlands / Luna Beriel
group("none",{6716,6717,6718,6719,6720,6721}) -- deadlands / Vaveli Indavel
group("none",{6356,6359,6360,6361,6362,6363}) -- elsweyr / Nisuzi
group("none",{6377,6378,6379,6380,6381,6382}) -- elsweyr / Ri'hirr
group("none",{6878,6881,6889,6890,6891,6892}) -- galen / Druid Gastoc
group("none",{6883,6884,6885,6886,6887,6888}) -- galen / Juline Courcelles
group("none",{6899,6901}) -- galen / Druid Aishabeh
group("none",{6556,6581,6582,6583,6584,6585}) -- reach / Gwenyfe
group("none",{6557,6567,6569,6571,6572,6573}) -- reach / Bralthahawn
group("none",{6558,6559}) -- reach / Nelldena
group("advice",{6493,6494,6495,6520,6523,6524},{6492}) -- Skyrim / Tinzen; conflicting introductory quest evidence
group("advice",{6509,6517,6518,6519,6526,6527},{6492}) -- Skyrim / Hidaver
group("advice",{6512,6528},{6492}) -- Skyrim / Swordthane Jylta
group("none",{7261,7262,7263,7267,7268,7269}) -- solstice / Lector Volonaro
group("none",{7264,7265,7266,7270,7271,7272}) -- solstice / Morlia
group("none",{6376,6421,6422,6423,6424,6425}) -- southernelsweyr / Bruccius Baenius
group("none",{6419,6431,6432,6436,6437,6438}) -- southernelsweyr / Guybert Flaubert
group("none",{6082,6083,6084,6085,6086,6087}) -- summerset / Justiciar Farowel
group("none",{6152,6156,6157,6158,6159,6160}) -- summerset / Justiciar Tanorian
group("none",{6803,6807,6808,6809,6816,6822}) -- systres / Parisse Plouff
group("none",{6805,6815,6818,6821,6825,6826}) -- systres / Wayllod
group("none",{6812,6813}) -- systres / Druid Peeska
group("advice",{7033,7034,7035,7036,7037,7038},{7000}) -- Necrom / Tilena; conflicting introductory quest evidence
group("advice",{7039,7040,7041,7042,7043,7044},{7000}) -- Necrom / Nelyn
group("advice",{7056,7057,7058},{7000}) -- Necrom / Tandasea
group("none",{5865,5866,5904,5906,5916,5918}) -- vvardenfell / Beleru Omoril
group("none",{5915,5934,5956,5958,5961,5962}) -- vvardenfell / Traylan Omoril
group("none",{7108,7111,7112,7113,7114,7115}) -- westweald / Commandant Salerius
group("none",{7109,7116,7117,7118,7119,7120}) -- westweald / Lieutenant Agrance
group("none",{7110,7182}) -- westweald / Legionary Jaida
group("none",{5504,5505,5507,5509,5514,5515}) -- wrothgar / Guruzug
group("none",{5518,5519,5521,5522,5523,5524}) -- wrothgar / Arzorag
group("trial",{5087,5102,5171,5352,5894,6090,6192,6353,6503,6654,6783,7031,7212,7306})
group("camp",{7275,7471})
-- Death-Hunts is a documented introduction, with conflicting evidence of a hard gate.
group("advice",{6233,6234,6235,6236,6237,6238,6247,6248,6253,6264,6267,6268},{6295})
group("chain",{6166,6202},{6096,6112,6132,6165})
-- Bethesda Support lists 6348 as required, newer guides explicitly disagree.
-- Do not hard-block current pickups until verified on an eligible fresh character.
group("advice",{6357,6384},{6348})
-- One branch for each selected pool of Holli's delves.
group("branch",{6073,6079,6080},{6049})
group("branch",{6081,6088,6089},{6058})
function Access.Kind(id) return rules[id] and rules[id].kind or "unknown" end

-- Verified prerequisite and advisory IDs, cached in memory for the current character.
-- Never consult historic completion of the daily itself or a weekly coffer.
local cache,owner,stamp={},nil,nil
function Access.Invalidate() cache,owner,stamp={},nil,nil end
local function read(fn, ...)
    if type(fn) ~= "function" then return nil end
    return fn(...)
end
local function identity()
    local who=read(GetCurrentCharacterId)
    local t=read(GetGameTimeMilliseconds)
    if who~=owner or type(t)~="number" or not stamp or t<stamp or t-stamp>=10000 then
        cache,owner,stamp={},who,t
    end
    return who~=nil and tostring(who)~="" and tostring(who)~="0"
end
local function step(id,ready)
    if cache[id] then return cache[id] end
    local name=read(GetQuestName,id)
    local done=ready and read(HasCompletedQuest,id)
    if not ready or type(done)~="boolean" then done=nil end
    if done and (type(name)~="string" or not name:find("%S")) then name=read(GetCompletedQuestInfo,id) end
    if type(name)~="string" or not name:find("%S") then name="#"..id;done=nil end
    local state={id=id,name=TN.DisplayName(name),done=done,active=done==false and read(HasQuest,id)==true}
    cache[id]=state
    return state
end

function Access.Check(ids)
    local list,seen,kind={},{}
    local missing,open,unknown=false,false,false
    local levelRelevant,other=false,false
    local ready
    for _,id in ipairs(ids or {}) do
        local rule=rules[id]
        local k=rule and rule.kind or "unknown"
        if rule and k~="trial" then levelRelevant=true else other=true end
        if kind and kind~=k then unknown=true end
        kind=kind or k
        if not rule then unknown=true
        elseif not seen[rule] then
            seen[rule]=true
            if rule.steps then
                if ready==nil then ready=identity() end
                local last
                for _,qid in ipairs(rule.steps) do
                    last=step(qid,ready)
                    list[#list+1]=last
                end
                -- Completed final quest wins over incomplete historical data.
                -- Any eligible or unverified alternative keeps the visit possible.
                if k=="advice" or last.done==nil then unknown=true
                elseif last.done then open=true
                else missing=true end
            else open=true end
        end
    end
    -- Update 39, official patch notes: delve, world-event and world-boss
    -- daily bestowers appear from level 7. Shared/accepted quests can bypass.
    -- Unknown or trial-only groups never inherit a speculative level gate.
    local levelRequired=levelRelevant and not other
    local levelMet
    if levelRequired then
        local level=read(GetUnitLevel,"player")
        if type(level)=="number" and level>=1 and level<=50 then levelMet=level>=7 end
    end
    return {kind=kind or "unknown",steps=list,levelRequired=levelRequired and 7 or nil,levelMet=levelMet,
        blocked=(missing and not open and not unknown) or (levelRequired and levelMet==false)}
end
function Access.Attach(g)
    if g.dailySource=="giver" then g.access=Access.Check(g.questIds or {g.questId}) end
end
function Access.Blocked(g)
    return g and g.dailySource=="giver" and g.availability~="confirmed" and g.access and g.access.blocked==true
end
-- Visibility only: never change selection, catalog, ledger, or routing state.
function Access.HideBlockedEnabled()
    return TN.saved and TN.saved.hideBlocked==true or false
end

function Access.SetHideBlocked(value)
    if TN.saved then TN.saved.hideBlocked=value==true end
end

function Access.VisiblePreferences(rows,snapshot)
    if not Access.HideBlockedEnabled() then return rows end
    local preserve={}
    for _,r in ipairs(snapshot and snapshot.preferenceJournal or {}) do preserve[r.id]=true end
    for _,g in ipairs(snapshot and snapshot.goals or {}) do
        if g.dailySource=="journal" and g.questId then preserve[g.questId]=true end
        if g.dailySource=="giver" and g.availability=="confirmed" then
            local offered=g.questId or (g.questIds and #g.questIds==1 and g.questIds[1])
            if offered then preserve[offered]=true end
        end
    end
    local result={}
    for _,r in ipairs(rows or {}) do
        if r.completed or preserve[r.id] or read(HasQuest,r.id)==true
            or not Access.Check({r.id}).blocked then
            result[#result+1]=r
        end
    end
    return result
end

function Access.VisiblePickup(goal)
    if not Access.HideBlockedEnabled() or not goal or goal.dailySource~="giver"
        or goal.availability=="confirmed" or goal.complete then return goal end
    if Access.Blocked(goal) then return nil end
    local shown={}
    for _,id in ipairs(goal.questIds or {goal.questId}) do
        if not Access.Check({id}).blocked then shown[#shown+1]=id end
    end
    if #shown==0 then return nil end
    if #shown==#(goal.questIds or {goal.questId}) then return goal end
    -- Copy for presentation; group identity and allQuestIds still preserve
    -- navigation and acceptance identity for the actual giver.
    local copy={}
    for k,v in pairs(goal) do copy[k]=v end
    copy.questIds=shown
    copy.questId=shown[1]
    copy.access=Access.Check(shown)
    local names={}
    for _,id in ipairs(shown) do
        local name=read(GetQuestName,id)
        names[#names+1]=type(name)=="string" and name~="" and TN.DisplayName(name) or ("#"..id)
    end
    copy.detail=(goal.giverName and (goal.giverName.."\n") or "")..table.concat(names," / ")
    return copy
end

function Access.Init()
    local function changed()
        Access.Invalidate()
        if TN.RequestRefresh then TN.RequestRefresh() end
    end
    if type(EVENT_LEVEL_UPDATE)=="number" then
        TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."AccessLevel",EVENT_LEVEL_UPDATE,function(_,unitTag)
            if unitTag=="player" then changed() end
        end,"access.level")
    end
    for _,code in ipairs({EVENT_PLAYER_ACTIVATED,EVENT_QUEST_ADDED,EVENT_QUEST_REMOVED,EVENT_QUEST_COMPLETE}) do
        TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."Access",code,changed,"access.event")
    end
end
