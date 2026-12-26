-- Active effects only. IDs are ESO ability IDs, not inventory item IDs.
-- Several recipes can grant the same effect. Keep the localized effect name.
local T=TamrielChronicleSync
local provisioning={}
for _,id in ipairs({
    17407,61218,61255,61257,61259,61260,61261,61294,61322,61325,61328,61335,61340,61345,61350,
    66128,66130,66132,66137,66141,66551,66568,66576,66586,66590,66594,68411,68416,
    72816,72819,72822,72824,72956,72959,72961,72965,72968,72971,84678,84681,84700,84704,84709,
    84720,84725,84731,84732,84733,84735,84736,85484,85497,86559,86560,86673,86674,86677,
    86678,86746,86747,86749,86787,86789,86791,89955,89957,89971,92435,92437,92474,92477,
    100488,100498,100502,107748,107789,127531,127572,127596
}) do provisioning[id]=true end

local function describe(slot)
    if type(GetAbilityEffectDescription)~="function" or not slot then return "" end
    local ok,desc
    if type(pcall)=="function" then ok,desc=pcall(GetAbilityEffectDescription,slot)
    else ok,desc=true,GetAbilityEffectDescription(slot) end
    if not ok or type(desc)~="string" or #desc>1024 then return "" end
    return (desc:gsub("|[tT][^|]-|[tT]"," "))
end

local function byId(a,b) return a.id<b.id end
local function read()
    local food,stones,seen={},{},{}
    if type(GetUnitBuffInfo)~="function" or type(GetNumBuffs)~="function" then
        return {flags=0,food=food,stones=stones,key="0"}
    end
    local count=GetNumBuffs("player")
    if type(count)~="number" or count<0 then return {flags=0,food=food,stones=stones,key="0"} end
    local marked={}
    local listAvailable=type(GetUnitActiveMundusStoneBuffIndices)=="function"
    local typeAvailable=type(GetAbilityMundusStoneType)=="function"
    if listAvailable then
        for _,index in ipairs({GetUnitActiveMundusStoneBuffIndices("player")}) do
            if index>0 and index<=count then marked[index]=true end
        end
    end
    local now=type(GetFrameTimeSeconds)=="function" and GetFrameTimeSeconds() or nil
    local flags=(listAvailable or typeAvailable) and 3 or 1
    for i=1,count do
        local name,_,ends,slot,_,_,_,_,_,_,id=GetUnitBuffInfo("player",i)
        if id and id>0 and not seen[id] then
            local stoneType=0
            if typeAvailable and (marked[i] or not listAvailable) then
                local value=GetAbilityMundusStoneType(id)
                if value and value~=MUNDUS_STONE_INVALID and value>0 then stoneType=value end
            end
            if marked[i] or stoneType>0 then
                stones[#stones+1]={id=id,kind=stoneType,name=name,description=describe(slot)}
                seen[id]=true
            elseif provisioning[id] then
                local remaining=0
                if now and ends and ends>now then remaining=math.min(604800,math.max(1,math.floor(ends-now))) end
                food[#food+1]={id=id,remaining=remaining,name=name,description=describe(slot)}
                seen[id]=true
            end
        end
    end
    table.sort(food,byId)
    table.sort(stones,byId)
    local key=tostring(flags)
    for _,row in ipairs(food) do key=key.."f"..row.id end
    for _,row in ipairs(stones) do key=key.."m"..row.id end
    return {flags=flags,food=food,stones=stones,key=key}
end
function T.ReadBuildEffects()
    if type(pcall)~="function" then return read() end
    local ok,info=pcall(read)
    if ok then return info end
    -- Allow an otherwise valid scan, but never claim that a failed read
    -- is proof that no boon or food was active.
    return {flags=0,food={},stones={},key="0"}
end
