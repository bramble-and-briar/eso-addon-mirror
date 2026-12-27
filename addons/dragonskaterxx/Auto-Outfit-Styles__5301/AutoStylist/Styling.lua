-- Auto Stylist • outfit scoring and palette matching
local D=AutoStylistData
local key=D.key
local weights={[VISUAL_ARMORTYPE_HEAVY]="H",[VISUAL_ARMORTYPE_MEDIUM]="M",[VISUAL_ARMORTYPE_LIGHT]="L"}
if VISUAL_ARMORTYPE_CLOTHING then weights[VISUAL_ARMORTYPE_CLOTHING]="L" end
local function has(text,part) return text:find(part,1,true)~=nil end
local function any(text,list)
    for i=1,#list do if has(text,list[i]) then return true end end
    return false
end
local function tokens(s)
    local set={}
    for word in s:gmatch("%S+") do set[word]=true end
    return set
end
local function resolve(name,family,style)
    -- A specific page name is more useful than a generic item style.
    for i=#name,3,-1 do
        local stem=name:sub(1,i)
        local k=D.aliases[stem] or stem
        if D.catalog[k] then return k,D.catalog[k] end
    end
    local k=D.aliases[family] or family
    if not D.catalog[k] then k=D.styleIds[style] or k end
    return k,D.catalog[k]
end
local hood={"hood","cowl","hat","cap","turban","wrap","circlet"}
local emptyTags={}
local function label(item,style)
    local n=key(item.name)
    local family=key(item.family)
    local fam,meta=resolve(n,family,style)
    item.meta=meta
    item.fam=fam
    item.words=n.." "..family.." "..fam
    local w=weights[item.weight]
    if not w then
        if any(n,{"cuirass","pauldron","gauntlet","sabatons","greaves","girdle","helm"}) then w="H"
        elseif any(n,{"jerkin","robe","breeches","epaulet","gloves","shoes","sash","hat"}) then w="L"
        elseif any(n,{"jack","bracers","armcops","guards","helmet","boots","belt"}) then w="M" end
    end
    item.w=w or "?"
    item.robe=has(n,"robe")
    item.hood=any(n,hood)
    if meta and not meta.tagSet then meta.tagSet=tokens(meta.tags) end
    item.tags=meta and meta.tagSet or emptyTags
    item.monster=(meta and meta.kind=="monster") or item.weight==VISUAL_ARMORTYPE_UNDAUNTED and VISUAL_ARMORTYPE_UNDAUNTED~=nil
    item.opal=has(n,"opal")
    item.skin=has(n,"hidehelmet") or has(n,"hideshoulder")
    item.material=w=="H" and "plate" or w=="L" and "cloth" or w=="M" and "leather" or "signature"
end
D.label=label
local function linear(x)
    x=x/255
    return x<=0.04045 and x/12.92 or ((x+0.055)/1.055)^2.4
end
-- OKLab (B. Ottosson). Compare perceptual lightness and colour, not raw RGB.
local function lab(c)
    local r,g,b=linear(c.r),linear(c.g),linear(c.b)
    local l=(.41222147*r+.53633254*g+.05144599*b)^(1/3)
    local m=(.21190350*r+.68069955*g+.10739696*b)^(1/3)
    local s=(.08830246*r+.28171884*g+.62997870*b)^(1/3)
    c.L=.21045426*l+.79361779*m-.00407205*s
    c.A=1.9779985*l-2.4285922*m+.4505937*s
    c.B=.0259040*l+.7827718*m-.8086758*s
    return c
end
D.lab=lab
local function distance(a,b)
    local l,x,y=a.L-b.L,a.A-b.A,a.B-b.B
    return l*l+1.45*(x*x+y*y)
end
local function target(h)
    return lab({r=tonumber(h:sub(1,2),16),g=tonumber(h:sub(3,4),16),b=tonumber(h:sub(5,6),16)})
end
function D.palette(dyes,spec,pins,history)
    local colors={pins[8],pins[9],pins[10]}
    if #dyes==0 then return {} end
    if colors[1] and colors[2] and colors[3] then return colors end
    local goals={}
    for h in spec:gmatch("%x%x%x%x%x%x") do goals[#goals+1]=target(h) end
    local vary=history and #history>0
    for i=1,3 do
        if not colors[i] then
            -- Prefer a nearby unused shade over repeating the exact swatch.
            local recent={}
            if history then
                for h=#history,math.max(1,#history-9),-1 do
                    local color=history[h].colors[i]
                    if color then
                        recent[color.id]=(recent[color.id] or 0)+.006*(1-(#history-h)/11)
                    end
                end
            end
            local gaps={}
            for j=1,3 do
                if colors[j] then gaps[j]=math.min(distance(goals[i],goals[j])*.48,.025) end
            end
            local best,cost=nil,math.huge
            for _,v in ipairs(dyes) do
                local d=distance(v,goals[i])+(recent[v.id] or 0)+(vary and math.random()*.0015 or 0)
                for j=1,3 do
                    local other=colors[j]
                    if other then
                        local diff=distance(v,other)
                        local gap=gaps[j]
                        if diff<gap then d=d+(gap-diff)*1.5 end
                        if other.id==v.id then d=d+(#dyes>=3 and .055 or .012) end
                    end
                end
                if d<cost then best,cost=v,d end
            end
            colors[i]=best
        end
    end
    return colors
end

local culture=tokens("dunmer argonian bosmer khajiit altmer breton imperial orc redguard nord dwemer")
local function affinity(t,v,index)
    local family=v.words
    local body=any(family,t.anchors)
    local detail=any(family,t.accents)
    local main=index<=2
    local s=main and (body and 66 or detail and 32 or 0) or (detail and 56 or body and 41 or 0)
    local match=0
    for _,tag in ipairs(t.tags) do
        if v.tags[tag] then match=match+(culture[tag] and 19 or 7) end
    end
    local pref=t[2]:find(v.w,1,true)
    s=s+math.min(match,37)+(pref==1 and 23 or pref==2 and 10 or pref==3 and -4 or 9)
    local desired=D.recipes[t[1]]
    if desired and desired[index] and has(family,desired[index]) then s=s+85 end
    local tags=t.set
    if index==1 and v.robe then
        s=s+((tags.arcane or tags.scholarly or tags.holy) and 10 or -14)
    elseif index==7 and v.hood then
        s=s+((tags.stealth or tags.scholarly or tags.arcane) and 13 or tags.knight and -10 or 0)
    end
    if not body and not detail then
        if v.tags.dark and tags.holy or v.tags.holy and tags.undead then s=s-18 end
        if v.tags.mechanical and (tags.nature or tags.tribal) then s=s-24 end
        if v.tags.ornate and tags.rugged then s=s-12 end
        if v.tags.daedric and (tags.holy or tags.scholarly or tags.noble) then s=s-20 end
        if v.monster then s=s-47 end
        if v.opal then s=s-35 end
    end
    return s
end
local function pair(a,v,bonus)
    if not a then return 0 end
    local s=0
    if a.fam~="" and a.fam==v.fam then s=bonus end
    if a.w~="?" and a.w==v.w then s=s+9 end
    if (a.w=="L" and v.w=="H") or (a.w=="H" and v.w=="L") then s=s-7 end
    return s
end
local function cache(session,t,slots)
    if session.ranked==t then return end
    session.ranked=t
    local parts=t.parts or {t}
    for _,part in ipairs(parts) do part.set=part.set or tokens(table.concat(part.tags," ")) end
    for i,k in ipairs(slots) do
        for _,v in ipairs(session.pool[k]) do
            if t.parts then
                local lead,other=0,0
                for j,part in ipairs(parts) do
                    local score=affinity(part,v,i)
                    if j==t.lead[i] then lead=score
                    else other=math.max(other,math.min(110,score)) end
                end
                -- A clear role for each slot, with a preference for overlap.
                v.score=lead*.92+other*.31
            else
                v.score=affinity(t,v,i)
            end
        end
    end
end
-- A large collection normally needs just one draw. Bound retries so even
-- a collection of two items can always finish without repeating the last.
local function randomPiece(pool,history,k)
    local size=#pool
    if size<=1 then return pool[1] end
    local recent={}
    for h=#history,math.max(1,#history-math.min(3,size-1)+1),-1 do
        local item=history[h].parts[k]
        if item then recent[item.id]=true end
    end
    for _=1,6 do
        local item=pool[math.random(size)]
        if not recent[item.id] then return item end
    end
    local available={}
    for _,item in ipairs(pool) do
        if not recent[item.id] then available[#available+1]=item end
    end
    if #available==0 then return pool[1] end
    return available[math.random(#available)]
end

local function shuffleSlots(session,slots,last,only)
    local result={}
    for i,k in ipairs(slots) do
        if session.pins[i] then result[k]=session.pins[i]
        elseif only and only~=i then result[k]=last.parts[k]
        else
            local pool=session.filtered and session.filtered[k] or session.pool[k]
            result[k]=randomPiece(pool,session.history,k)
        end
    end
    return result
end

function D.outfit(session,t,slots,last,only)
    if t.randomMode then return shuffleSlots(session,slots,last,only) end
    cache(session,t,slots)
    local p=session.pins
    local result,used={},{}
    local history=session.history
    -- Shift the silhouette together across slots, within the preset's preferences.
    local cut=last and math.random(1,5) or 1
    local weight=t[2]:sub(cut==5 and 3 or 2,cut==5 and 3 or 2)
    for i,k in ipairs(slots) do
        local fixed=p[i] or (only and only~=i and last.parts[k])
        if fixed then
            result[k]=fixed
            if fixed.fam~="" then used[fixed.fam]=(used[fixed.fam] or 0)+1 end
        end
    end
    for i,k in ipairs(slots) do
        if not result[k] and (not only or i==only) then
            local best,score=nil,-math.huge
            local anchor=result[slots[1]]
            local mate=(i==6 and result[slots[5]]) or (i==5 and result[slots[6]]) or
                (i==4 and result[slots[2]]) or (i==7 and result[slots[3]]) or
                (i==1 and (p[2] or p[3]))
            local noise,items,families={},{},{}
            for h=#history,math.max(1,#history-9),-1 do
                local old=history[h].parts[k]
                if old then
                    local age=#history-h
                    local decay=(10-age)/10
                    items[old.id]=(items[old.id] or 0)+decay*(age==0 and 54 or 24)
                    if old.fam~="" then
                        families[old.fam]=(families[old.fam] or 0)+decay*(age==0 and (i==1 and 43 or 24) or 10)
                    end
                end
            end
            local candidates=session.filtered and session.filtered[k] or session.pool[k]
            for _,v in ipairs(candidates) do
                local s=v.score+pair(anchor,v,i==2 and 32 or 7)+pair(mate,v,24)
                if used[v.fam] then s=s+6-math.max(0,used[v.fam]-2)*16
                elseif i==3 then s=s+8 end
                if anchor and i==3 and (anchor.robe or anchor.w=="L") and v.w=="H" then s=s-18 end
                if cut>=3 and v.w==weight then s=s+(cut==5 and 33 or 23) end
                s=s-math.min(items[v.id] or 0,90)-math.min(families[v.fam] or 0,65)
                local id=v.fam~="" and v.fam or v.id
                if not noise[id] then noise[id]=math.random()*(last and 36 or 26) end
                s=s+noise[id]+math.random()*(last and 13 or 7)
                if s>score then best,score=v,s end
            end
            result[k]=best
            if best and best.fam~="" then used[best.fam]=(used[best.fam] or 0)+1 end
        end
    end
    return result
end
