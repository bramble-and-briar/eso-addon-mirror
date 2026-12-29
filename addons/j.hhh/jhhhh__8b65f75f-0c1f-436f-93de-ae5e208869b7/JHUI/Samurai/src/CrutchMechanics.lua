-- Compact adaptation of CrutchAlerts 2.30.0 (Kyzeragon): data-based alerts,
-- filters and selected mechanic-specific clocks, using Samurai's own display.
-- No CrutchAlerts installation or drawing/group-broadcast library is required.
local sam=JHUI_Samurai
local data=sam.crutchData
local EM=sam.EM
local colors={"ff6600","64c200","fff1ab","8ef5f5","ff00ff","9447ff","3fe02a","9999ff","ffe736"}
local function playerBuff(id,second)
    if not GetNumBuffs or not GetUnitBuffInfo then return false end
    for i=1,GetNumBuffs("player") do
        local _,_,_,_,_,_,_,_,_,_,ability=GetUnitBuffInfo("player",i)
        if ability==id or ability==second then return true end
    end
    return false
end
local function near(targetType,target)
    if targetType==COMBAT_UNIT_TYPE_PLAYER then return true end
    local tag=sam.LUNITS.GetUnitTagForUnitId(target)
    if not tag or tag=="" or not GetUnitWorldPosition then return false end
    local z1,x1,y1,zp1=GetUnitWorldPosition("player")
    local z2,x2,y2,zp2=GetUnitWorldPosition(tag)
    if z1~=z2 or not x1 or not x2 or not y1 or not y2 or not zp1 or not zp2 then return false end
    return (x1-x2)^2+(y1-y2)^2+(zp1-zp2)^2<=3000^2
end
local checks={
    [73741]=function(ms,t,u) return ms>=1900 and near(t,u) end,
    [74488]=function(ms,t,u) return near(t,u) end,
    [74384]=function(ms,t,u) return near(t,u) end,
    [74385]=function(ms,t,u) return near(t,u) end,
    [103946]=function(ms) return ms>=2500 end,
    [105291]=function(ms) return ms>=1250 end,
    [105380]=function(ms) return ms>=2000 and not playerBuff(108045,104620) end,
    [106405]=function() return not playerBuff(108045,104620) end,
    [121422]=function(ms) return ms>=1800 and playerBuff(121216) end,
    [133936]=function(ms) return ms>1 end,
    [168947]=function(ms) return ms==1300 end,
    [170830]=function(ms) return ms==1000 end,
    [192013]=function(ms) return ms<=5000 end,
    [196251]=function(ms) return ms==3000 end,
    [192024]=function(ms) return ms>2400 end,
    [192641]=function(ms) return ms>1900 end,
    [202374]=function(ms) return ms>1500 end,
    [215107]=function(ms) return ms==1200 end,
    [227461]=function(ms) return ms==1233 end,
    [56857]=function(ms) return ms==4000 end,
    [246168]=function(ms) return ms==500 end,
    [168525]=function(_,t) return t==COMBAT_UNIT_TYPE_PLAYER or (GetSelectedLFGRole and GetSelectedLFGRole()==LFG_ROLE_TANK) end,
    [168526]=function(_,t) return t==COMBAT_UNIT_TYPE_PLAYER or (GetSelectedLFGRole and GetSelectedLFGRole()==LFG_ROLE_TANK) end,
}
function sam.crutchFilter(id,ms,targetType,target)
    local f=checks[id]
    return not f or f(ms,targetType,target)
end
function sam.crutchFormat(id,result,ms,fallback)
    local n=data.format[id] or 0
    local resultFilter=math.floor(n/100000)%10
    local alertType=math.floor(n/10000)%10
    local hide=math.floor(n/1000)%10==1
    local color=colors[math.floor(n/100)%10] or fallback or "FFFFFF"
    local duration=math.floor((n%100)*1000+0.5)
    local valid=resultFilter==0 or (resultFilter==1 and result==ACTION_RESULT_BEGIN)
        or (resultFilter==2 and result==ACTION_RESULT_EFFECT_GAINED)
        or (resultFilter==3 and result==ACTION_RESULT_EFFECT_GAINED_DURATION)
    return duration>0 and duration or ms,color,hide,data.uninterruptible[id],valid,alertType
end
local original={}
local registered={}
local currentZone
local function mark(instance)
    for _,obj in ipairs(instance.alerts) do
        for _,id in ipairs(obj.IDs or {}) do
            original[id]=original[id] or {}
            local r=obj.result or 0
            local prior=original[id][r]
            original[id][r]=((prior=="all" or not obj.targetPlayer) and "all" or "player")
        end
    end
end
local function nameOf(id,abilityName)
    local name=abilityName
    if id==227772 then name=GetAbilityName and GetAbilityName(211987) end
    if not name or name=="" then name=GetAbilityName and GetAbilityName(id) end
    if not name or name=="" then return "Ability "..tostring(id) end
    return zo_strformat("<<C:1>>",name)
end
-- Exclude standardized buff/debuff families only from imported alerts.
local standardIds = { [39100]=true, [61549]=true, [61662]=true, [61665]=true, [61666]=true, [61667]=true, [61685]=true, [61687]=true, [61689]=true, [61691]=true, [61693]=true, [61694]=true, [61697]=true, [61698]=true, [61704]=true, [61705]=true, [61706]=true, [61707]=true, [61708]=true, [61709]=true, [61710]=true, [61711]=true, [61713]=true, [61715]=true, [61716]=true, [61721]=true, [61722]=true, [61723]=true, [61725]=true, [61726]=true, [61727]=true, [61733]=true, [61735]=true, [61736]=true, [61742]=true, [61743]=true, [61744]=true, [61745]=true, [61746]=true, [61747]=true, [61782]=true, [80020]=true, [88490]=true, [93109]=true, [93125]=true, [106754]=true, [109966]=true, [145975]=true, [145977]=true, [147225]=true, [147226]=true, [147417]=true, [147643]=true }
local function isStandardBuffName(name)
    if type(name) ~= "string" then return false end
    name = name:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("Ä", "ä"):gsub("Ö", "ö"):gsub("Ü", "ü"):lower()
    name = name:gsub("^%s+", "")
    return name:match("^major%s") or name:match("^minor%s")
        or name:match("^größere[rsmn]?%s") or name:match("^kleinere[rsmn]?%s")
        or name:match("^größerer%s") or name:match("^kleinerer%s")
        or name:match("%smajeur[e]?%s*$") or name:match("%smineur[e]?%s*$")
        or name:match("%smayor%s*$") or name:match("%smenor%s*$")
end
function sam.isCrutchStandardBuff(id, eventName)
    return not not (standardIds[id] or isStandardBuffName(eventName) or
        (GetAbilityName and isStandardBuffName(GetAbilityName(id))))
end
local function register(key,event,cb,filter,filterValue,filter2,value2)
    if registered[key] or event==nil or (filter and filterValue==nil) or (filter2 and value2==nil) then return end
    EM:RegisterForEvent(sam.name..key,event,cb)
    if filter then EM:AddFilterForEvent(sam.name..key,event,filter,filterValue) end
    if filter2 then EM:AddFilterForEvent(sam.name..key,event,filter2,value2) end
    registered[key]=event
end
local function onAbility(_,result,isError,abilityName,_,_,_,sourceType,_,targetType,ms,_,_,_,source,target,id)
    if not sam.savedVars.crutchAlerts or isError or not id or data.blacklist[id] then return end
    if sam.isCrutchStandardBuff(id, abilityName) then return end
    local zoneData=data.others[currentZone] or {}
    local others=zoneData[id] or data.others["*"][id]
    if result==ACTION_RESULT_EFFECT_FADED then return end
    if result~=ACTION_RESULT_BEGIN and result~=ACTION_RESULT_EFFECT_GAINED and result~=ACTION_RESULT_EFFECT_GAINED_DURATION then return end
    local originalScope=original[id] and original[id][result]
    if originalScope=="all" or (originalScope=="player" and targetType==COMBAT_UNIT_TYPE_PLAYER) then return end
    -- Original custom Translation Apocalypse logic owns all its phases.
    if currentZone==1121 and id==121436 then return end
    if not others then
        if not sam.savedVars.crutchPersonal or targetType~=COMBAT_UNIT_TYPE_PLAYER then return end
        if sourceType~=COMBAT_UNIT_TYPE_NONE then return end
        if result==ACTION_RESULT_EFFECT_GAINED_DURATION and not data.gainedDuration[id] then return end
        if result~=ACTION_RESULT_BEGIN and (not source or source==0) then return end
    end
    if type(ms)~="number" or not sam.crutchFilter(id,ms,targetType,target) then return end
    local duration,color,hide,protect,valid,kind=sam.crutchFormat(id,result,ms)
    if not valid then return end
    -- A 1 or 0 in hitValue is an application marker, not a millisecond
    -- countdown. If Crutch gives no fixed duration, display a short warning.
    if duration<=75 then
        if not others then return end
        duration,hide=1500,true
    end
    if not others and duration<400 then return end
    local key="Crutch"..id
    local isEffect=result~=ACTION_RESULT_BEGIN
    sam.putTimer(key,nameOf(id,abilityName),color,duration,source,target,id,protect,hide,kind==2,isEffect or kind==3,isEffect)
end
-- Explicit effect duration records that have a meaningful fade event.
local function fade(...)
    sam.removeCancelledAttack(...)
end
local function prediction(key,label,ms,color)
    if not sam.savedVars.crutchPredictions then return end
    sam.putTimer("Prediction"..key,label.." (next)",color or "FFFFFF",ms,0,0,nil,true,false,false)
end
local function stop(key) sam.stopTimer("Prediction"..key) end
local function listen(id,result,fn)
    if result==false then return end
    register("Predict"..id..":"..tostring(result),EVENT_COMBAT_EVENT,function(_,r,isError,...)
        if not isError and sam.savedVars.crutchPredictions and (not result or r==result) then fn(_,r,isError,...) end
    end,REGISTER_FILTER_ABILITY_ID,id, result and REGISTER_FILTER_COMBAT_RESULT or nil,result)
end
local portalActive,bombs=false,false
local bahseiPortal,grapeNext,focusedFireLast=1,nil,nil
local grapes,grapeActive={},0
local function resetPredictions()
    portalActive,bombs=false,false
    bahseiPortal,grapeNext,focusedFireLast=1,nil,nil
    grapes,grapeActive={},0
end
local function predictCombatStart()
    if not sam.savedVars.crutchPredictions or not GetUnitPower then return end
    local _,max=GetUnitPower("boss1",COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH)
    if currentZone==1263 and max==123882576 then
        bahseiPortal=1
        prediction("BahseiPortal","Portal 1",20000,"9999ff")
    elseif currentZone==1121 and (max==22721708 or max==116430960 or max==145538704) then
        prediction("FocusedFire","Focused Fire",6900,"ff6600")
    end
end
local function registerPredictions(zone)
    local B,G,D,F=ACTION_RESULT_BEGIN or false,ACTION_RESULT_EFFECT_GAINED or false,ACTION_RESULT_EFFECT_GAINED_DURATION or false,ACTION_RESULT_EFFECT_FADED or false
    if zone==1478 then
        listen(214136,B,function() prediction("FateSealer","Fate Sealer",48000,"ff00ff") end)
    elseif zone==1427 then
        for _,id in ipairs({183768,185392}) do listen(id,B,function() prediction("FrostBomb","Frost Bomb",27800,"66CCFF") end) end
        listen(198759,B,function() prediction("Wrathstorm","Wrathstorm",23900,"CC0000") end)
        listen(183855,B,function() stop("Wrathstorm");prediction("Calamity","Calamity",37000,"8ef5f5") end)
        listen(188760,F,function() if IsUnitInCombat and IsUnitInCombat("player") then prediction("Wrathstorm","Wrathstorm",23600,"CC0000") end end)
        listen(186728,B,function() prediction("Calamity","Calamity",22500,"8ef5f5") end)
    elseif zone==1121 then
        listen(121722,B,function()
            local now=GetGameTimeMilliseconds()
            if not focusedFireLast or now-focusedFireLast>1000 then
                focusedFireLast=now
                prediction("FocusedFire","Focused Fire",32100,"ff6600")
            end
        end)
        listen(125693,G,function() prediction("FocusedFire","Focused Fire",28900,"ff6600") end)
    elseif zone==1051 then
        listen(105890,D,function() prediction("Grapes","Grapes",18000,"9447ff") end)
        listen(105291,B,function()
            local now=GetGameTimeMilliseconds()
            if not grapeNext or now>grapeNext-30000 then
                grapeNext=now+33000
                grapes,grapeActive={},3
                stop("Grapes")
                sam.putTimer("PredictionGrapeExplosion","Grapes explode","9447ff",22000,0,0,nil,true)
                prediction("Grapes","Grapes",33000,"9447ff")
            end
        end)
        local function grapeResolved(_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,target)
            if grapes[target] then
                grapes[target]=nil
                grapeActive=grapeActive-1
                if grapeActive<=0 then stop("GrapeExplosion") end
            end
        end
        listen(105339,G,function(_,_,_,_,_,_,_,_,_,_,_,_,_,_,_,target)
            if grapeActive>0 and target and target~=0 then grapes[target]=true end
        end)
        listen(105363,G,grapeResolved)
        register("GrapesDied",EVENT_COMBAT_EVENT,grapeResolved,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_DIED)
        listen(105373,nil,function() stop("GrapeExplosion") end)
        listen(103946,B,function(_,_,_,_,_,_,_,_,_,_,ms)
            if ms and ms>=2500 and not portalActive then
                portalActive=true
                sam.putTimer("PredictionPortal","Current Portal","88FFFF",75000,0,0,nil,true)
            end
        end)
        for _,id in ipairs({104057,104792}) do listen(id,nil,function()
            if portalActive then portalActive=false;stop("Portal");prediction("Portal","Portal",45800,"88FFFF") end
        end) end
        listen(105890,B,function() portalActive=false;prediction("Portal","Portal",36600,"88FFFF") end)
    elseif zone==1565 then
        local essences={[256159]={"Web Eater","ff0000"},[256413]={"Arid Varlet","ff8000"},[256495]={"Knightshade","cc33ff"}}
        for id,entry in pairs(essences) do
            local label,color=entry[1],entry[2]
            listen(id,B,function() sam.putTimer("PredictionEssence",label,""..color,243000,0,0,nil,true) end)
        end
        for _,id in ipairs({257928,257929,257930}) do listen(id,nil,function() stop("Essence") end) end
        listen(257513,B,function() bombs=true;prediction("Bombs","Bombs",10000,"ff6600") end)
        for _,id in ipairs({256383,256579,256483}) do listen(id,D,function() if bombs then prediction("Bombs","Bombs",70000,"ff6600") end end) end
    elseif zone==1263 then
        for id,direction in pairs({[153517]="Clockwise",[153518]="Counter-clockwise"}) do
            local text=direction
            listen(id,G,function()
                stop("BahseiPortal")
                sam.putTimer("PredictionBahseiDirection","Portal: "..text,"9999ff",5000,0,0,nil,true,true)
            end)
        end
        listen(153662,G,function()
            bahseiPortal=bahseiPortal==1 and 2 or 1
            stop("BahseiDirection")
            prediction("BahseiPortal","Portal "..bahseiPortal,50000,"9999ff")
        end)
        listen(149531,B,function() prediction("Smash","Smash",17800) end)
        listen(149190,B,function() prediction("Sludge","Noxious Sludge",27000,"64c200") end)
        listen(149414,B,function() prediction("Blitz","Savage Blitz",36000) end)
        listen(152475,B,function() prediction("CursedGround","Cursed Ground",27200,"9447ff") end)
        listen(150067,B,function() prediction("Scythe","Scythe",15000) end)
    elseif zone==1344 then
        -- Timings from Crutch; predictions are lower-bound estimates.
        listen(166292,D,function(_,_,_,_,_,_,_,_,_,_,ms)
            if type(ms)=="number" and ms>0 then
                sam.putTimer("PredictionMaelstromActive","Maelstrom","fff1ab",ms,0,0,nil,true)
                prediction("Maelstrom","Maelstrom",ms+31800,"fff1ab")
            end
        end)
        for _,id in ipairs({175447,174866}) do listen(id,G,function() prediction("WinterStorm","Winter Storm",110000,"00CCCC") end) end
        listen(166929,B,function() prediction("Siren","Siren",98000,"9966FF") end)
        listen(166928,B,function()
            local _,max=GetUnitPower("boss1",COMBAT_MECHANIC_FLAGS_HEALTH or POWERTYPE_HEALTH)
            if max==100906840 or max==29538220 then prediction("Behemoth","Behemoth",63000,"66CCFF")
            elseif max==181632304 then prediction("Behemoth","Behemoth",45000,"66CCFF") end
        end)
    end
end
function sam.refreshCrutch()
    for key,event in pairs(registered) do EM:UnregisterForEvent(sam.name..key,event);registered[key]=nil end
    currentZone=GetZoneId(GetUnitZoneIndex("player"))
    original={}
    mark(sam.generalAlerts)
    for _,instance in ipairs(sam.instances) do if instance:getZoneID()==currentZone then mark(instance) end end
    resetPredictions()
    if sam.savedVars.crutchAlerts then
        local ids={}
        for id in pairs(data.others["*"]) do ids[id]=true end
        for id in pairs(data.others[currentZone] or {}) do ids[id]=true end
        for id in pairs(ids) do register("CrutchZone"..id,EVENT_COMBAT_EVENT,onAbility,REGISTER_FILTER_ABILITY_ID,id) end
        if sam.savedVars.crutchPersonal then
            for _,r in ipairs({ACTION_RESULT_BEGIN,ACTION_RESULT_EFFECT_GAINED}) do
                register("CrutchPersonal"..r,EVENT_COMBAT_EVENT,function(...)
                    local id=select(17,...)
                    if not ids[id] then onAbility(...) end
                end,REGISTER_FILTER_COMBAT_RESULT,r,REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_PLAYER)
            end
            for id in pairs(data.gainedDuration) do
                if not ids[id] then
                    register("CrutchDuration"..id,EVENT_COMBAT_EVENT,onAbility,REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_EFFECT_GAINED_DURATION)
                end
            end
        end
        for id in pairs(data.gainedDuration) do
            register("CrutchFade"..id,EVENT_COMBAT_EVENT,fade,REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_EFFECT_FADED)
        end
        -- Effect rows and explicit fading casts are cancelled when their effect fades.
        for id in pairs(data.fadedInterrupt) do
            if not data.gainedDuration[id] then register("CrutchFade"..id,EVENT_COMBAT_EVENT,fade,REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_COMBAT_RESULT,ACTION_RESULT_EFFECT_FADED) end
        end
    end
    if sam.savedVars.crutchPredictions then registerPredictions(currentZone) end
end
function sam.initCrutch()
    EM:RegisterForEvent(sam.name.."CrutchZone",EVENT_PLAYER_ACTIVATED,function()
        local zone=GetZoneId(GetUnitZoneIndex("player"))
        if zone~=currentZone then sam.refreshCrutch() end
    end)
    EM:RegisterForEvent(sam.name.."CrutchCombat",EVENT_PLAYER_COMBAT_STATE,function(_,inCombat) if inCombat then predictCombatStart() else resetPredictions() end end)
    sam.refreshCrutch()
end
