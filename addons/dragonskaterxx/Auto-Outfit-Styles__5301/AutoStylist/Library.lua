-- Keep the original numeric preset IDs stable. Library-only choices and
-- immutable blends live outside the preset array, including in Back history.
local D=AutoStylistData
local entries={}
D.entries=entries
-- Standalone mode, outside the numbered list and blend checkboxes.
D.randomId=0
entries[D.randomId]={"Random",randomMode=true}
for i,t in ipairs(D.themes) do entries[i]=t end
function D.choice(id)
    if type(id)=="table" then return id end
    return entries[id]
end

local function union(parts,key)
    local out,seen={},{}
    for _,t in ipairs(parts) do
        for _,v in ipairs(t[key]) do
            if not seen[v] then seen[v]=true; out[#out+1]=v end
        end
    end
    return out
end
local function family(group,name,prefix)
    local parts,names={},{}
    for _,t in ipairs(D.themes) do
        if t.group==group and t[1]:match("^%S+")==prefix then
            parts[#parts+1]=t
            names[#names+1]=t[1]
        end
    end
    local a=parts[1]
    local t={name,a[2],a[3],group=group=="Cultures" and "Races" or "Classes",
        anchors=union(parts,"anchors"),accents=union(parts,"accents"),tags=union(parts,"tags"),
        cue=table.concat(names,"  /  "),search=D.key(name.." "..prefix.." "..table.concat(names," "))}
    for i=4,6 do t[i]=parts[1+(i-4)%#parts][i] end
    entries[#entries+1]=t
end
for _,race in ipairs({"Altmer","Argonian","Bosmer","Breton","Dunmer","Imperial","Khajiit","Nord","Orc","Redguard"}) do
    local english={Altmer="High Elf",Bosmer="Wood Elf",Dunmer="Dark Elf"}
    family("Cultures",english[race] or race,race)
end
for _,class in ipairs({"Arcanist","Dragonknight","Necromancer","Nightblade","Sorcerer","Templar","Warden"}) do
    family("Classes",class,class)
end

function D.blend(ids)
    if #ids<1 or #ids>3 then return end
    local parts,names,copy,seen={},{},{},{}
    for i,id in ipairs(ids) do
        if seen[id] or not entries[id] then return end
        seen[id]=true
        parts[i],names[i],copy[i]=entries[id],entries[id][1],id
    end
    if #ids==1 then return ids[1] end
    local a,b,c=parts[1],parts[2],parts[3]
    local t={table.concat(names," + "),a[2],a[3],ids=copy,parts=parts,
        lead=c and {1,1,2,2,3,3,3} or {1,1,2,2,2,1,2}}
    -- Borrow actual swatches instead of averaging opposing colors to gray.
    for i=4,6 do
        local secondary=c and b or (i==5 and a or b)
        local accent=c or (i==5 and b or a)
        t[i]=a[i]:sub(1,6).." "..secondary[i]:sub(8,13).." "..accent[i]:sub(15,20)
    end
    return t
end
