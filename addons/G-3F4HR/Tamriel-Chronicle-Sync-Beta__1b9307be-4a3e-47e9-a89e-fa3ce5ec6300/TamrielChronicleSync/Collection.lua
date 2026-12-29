-- TCO1. The game supplies its own IDs and localized default names.
-- Category numbers are stable wire IDs, independent of ESO menu order.
local T=TamrielChronicleSync
local types={}
for k,v in pairs({
    [1]=COLLECTIBLE_CATEGORY_TYPE_MOUNT,
    [2]=COLLECTIBLE_CATEGORY_TYPE_VANITY_PET,
    [3]=COLLECTIBLE_CATEGORY_TYPE_COSTUME,
    [4]=COLLECTIBLE_CATEGORY_TYPE_MEMENTO,
    [5]=COLLECTIBLE_CATEGORY_TYPE_PERSONALITY,
    [6]=COLLECTIBLE_CATEGORY_TYPE_SKIN,
    [7]=COLLECTIBLE_CATEGORY_TYPE_POLYMORPH,
    [8]=COLLECTIBLE_CATEGORY_TYPE_EMOTE,
    [9]=COLLECTIBLE_CATEGORY_TYPE_HAT,
    [10]=COLLECTIBLE_CATEGORY_TYPE_ABILITY_FX_OVERRIDE,
    [11]=COLLECTIBLE_CATEGORY_TYPE_PLAYER_FX_OVERRIDE,
    [12]=COLLECTIBLE_CATEGORY_TYPE_HAIR,
    [13]=COLLECTIBLE_CATEGORY_TYPE_FACIAL_HAIR_HORNS,
    [14]=COLLECTIBLE_CATEGORY_TYPE_FACIAL_ACCESSORY,
    [15]=COLLECTIBLE_CATEGORY_TYPE_PIERCING_JEWELRY,
    [16]=COLLECTIBLE_CATEGORY_TYPE_BODY_MARKING,
    [17]=COLLECTIBLE_CATEGORY_TYPE_HEAD_MARKING,
    [18]=COLLECTIBLE_CATEGORY_TYPE_COMPANION,
    [19]=COLLECTIBLE_CATEGORY_TYPE_COMBINATION_FRAGMENT,
    [20]=COLLECTIBLE_CATEGORY_TYPE_FURNITURE,
}) do types[v]=k end
-- 5-bit lowercase alphabet. Escape 30 shifts the next letter to uppercase.
-- 31 quotes any byte, so multibyte names also round-trip without truncation.
local function encode(name)
    local data,bits,n={},0,0
    local function put(v,w)
        bits=bits*2^w+v n=n+w
        while n>=8 do
            n=n-8
            data[#data+1]=string.char(math.floor(bits/2^n))
            bits=bits%2^n
        end
    end
    for i=1,#name do
        local c=name:byte(i)
        if c>=97 and c<=122 then put(c-97,5)
        elseif c>=65 and c<=90 then put(30,5) put(c-65,5)
        elseif c==32 then put(26,5)
        elseif c==45 then put(27,5)
        elseif c==39 then put(28,5)
        else put(31,5) put(c,8) end
    end
    put(29,5)
    if n>0 then put(0,8-n) end
    return table.concat(data)
end
local function emit(s)
    local bytes=s.buffer
    local words={}
    for i=1,378,2 do
        words[#words+1]=T.Pack((bytes:byte(i) or 0)*256+(bytes:byte(i+1) or 0))
    end
    local body=T.Pack(#bytes).."-"..table.concat(words).."0"
    s.bodies[#s.bodies+1]=body
    s.checks[#s.checks+1]=T.Check(body)
    s.buffer=""
end
local function add(s,k,id,name)
    name=type(name)=="string" and name:gsub("%^.*$",""):gsub("^%s+",""):gsub("%s+$","") or ""
    if type(id)~="number" or id<1 or id>16777215 or name=="" or #name>160 or name:find("[%c|]") then
        s.skipped=s.skipped+1 return
    end
    local key=(k>=21 and k or 0)*16777216+id
    if s.seen[key] then return end
    s.seen[key]=true
    -- Three bytes for each ESO ID, little endian.
    local entry=string.char(k,id%256,math.floor(id/256)%256,math.floor(id/65536))..encode(name)
    if #s.buffer+#entry>378 then emit(s) end
    s.buffer=s.buffer..entry
    s.count=s.count+1
end
local function finish(s)
    if s.count==0 then s.problem="Keine Freischaltungen lesbar. Bitte erneut prüfen." s.done=true return end
    if #s.buffer>0 then emit(s) end
    local flags=(s.skipped>0 and 1 or 0)+(s.noDyes and 2 or 0)+(s.noAntiques and 4 or 0)+(s.noGuests and 8 or 0)
    local meta=T.Pack(s.count)..T.Digit(flags)
    local prefix="TCO1-"..T.Check(meta..table.concat(s.checks))
    s.codes={}
    for i,body in ipairs(s.bodies) do
        local part=prefix..T.Pack(i)..T.Pack(#s.bodies)..meta..body
        s.codes[i]=part..T.Check(part)
    end
    s.checks,s.seen,s.bodies=nil,nil,nil
    s.done=true
end
function T.NewCollection()
    return {done=false,checked=0,count=0,skipped=0,seen={},bodies={},checks={},buffer="",top=0,sub=0,
        subs=0,index=0,size=0,dye=0,phase=1,
        noGuests=not (GetSpecializedCollectibleType and SPECIALIZED_COLLECTIBLE_TYPE_HOUSEGUEST),
        noDyes=not (GetNumDyes and GetDyeInfo),
        noAntiques=not (GetNextAntiquityId and GetNumAntiquitiesRecovered and GetAntiquityName)}
end
local function owned(id)
    if GetCollectibleUnlockStateById and COLLECTIBLE_UNLOCK_STATE_UNLOCKED_OWNED then
        return GetCollectibleUnlockStateById(id)==COLLECTIBLE_UNLOCK_STATE_UNLOCKED_OWNED
    end
    return IsCollectibleOwnedByDefId(id)
end
local function step(s)
    if s.phase==1 then
        if s.index<s.size then
            s.index=s.index+1
            local id=GetCollectibleId(s.top,s.sub>0 and s.sub or nil,s.index)
            if not id or id<=0 then s.skipped=s.skipped+1 return end
            local k=types[GetCollectibleCategoryType(id)]
            if not k or (k==20 and (s.noGuests or GetSpecializedCollectibleType(id)~=SPECIALIZED_COLLECTIBLE_TYPE_HOUSEGUEST)) then return end
            if owned(id) then
                local getName=GetCollectibleName or GetCollectibleInfo
                add(s,k,id,getName(id))
            end
        elseif s.sub<s.subs then
            s.sub=s.sub+1 s.index=0
            local _,size=GetCollectibleSubCategoryInfo(s.top,s.sub)
            s.size=size
        elseif s.top<GetNumCollectibleCategories() then
            s.top=s.top+1 s.sub=0 s.index=0
            local _,subs,size=GetCollectibleCategoryInfo(s.top)
            s.subs,s.size=subs,size
        else s.phase=2 end
    elseif s.phase==2 then
        if s.noDyes or s.dye>=GetNumDyes() then s.phase=3 return end
        s.dye=s.dye+1
        local name,known,_,_,_,_,_,_,_,id=GetDyeInfo(s.dye)
        if known then add(s,21,id,name) end
    else
        if s.noAntiques then finish(s) return end
        local id=GetNextAntiquityId(s.last)
        if not id or id<=0 then finish(s) return end
        if id==s.last then s.noAntiques=true return end
        s.last=id
        if GetNumAntiquitiesRecovered(id)>0 then add(s,22,id,GetAntiquityName(id)) end
    end
end
function T.StepCollection(s,budget)
    for i=1,budget do
        if s.done then break end
        s.checked=s.checked+1
        local ok=s.checked<=60000
        if ok then
            if type(pcall)=="function" then ok=pcall(step,s) else step(s) end
        end
        if not ok then
            if s.phase==2 then s.noDyes=true s.phase=3
            elseif s.phase==3 and not s.noAntiques and s.checked<=60000 then s.noAntiques=true
            else
                s.codes=nil s.done=true
                s.problem="Sammlungsabfrage fehlgeschlagen. ESO-API prüfen."
            end
        end
    end
    return s.done
end
