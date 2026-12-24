-- TSS1: read the live item-set collection for this account and server.
-- Independent of language, list order, inventory and the quest catalogue.
local T=TamrielChronicleSync
local floor=math.floor

-- Stable positions 1..21 armour (7 slots per weight), 22..34 weapon/shield,
-- 35 ring, 36 neck. Keep in sync with app/sticker.mjs.
local function position(link,slot)
    local eq=GetItemLinkEquipType(link)
    if eq==nil then return end
    if eq==EQUIP_TYPE_RING then return 35 end
    if eq==EQUIP_TYPE_NECK then return 36 end
    local pos
    if eq==EQUIP_TYPE_HEAD then pos=1
    elseif eq==EQUIP_TYPE_SHOULDERS then pos=2
    elseif eq==EQUIP_TYPE_CHEST then pos=3
    elseif eq==EQUIP_TYPE_HAND then pos=4
    elseif eq==EQUIP_TYPE_WAIST then pos=5
    elseif eq==EQUIP_TYPE_LEGS then pos=6
    elseif eq==EQUIP_TYPE_FEET then pos=7 end
    if pos then
        local weight=GetItemLinkArmorType(link)
        if weight==nil then return end
        if weight==ARMORTYPE_LIGHT then return pos end
        if weight==ARMORTYPE_MEDIUM then return pos+7 end
        if weight==ARMORTYPE_HEAVY then return pos+14 end
        return
    end
    -- The collection's own equipment filter also identifies shields on
    -- clients that report no weapon type on the generated off-hand link.
    if eq==EQUIP_TYPE_OFF_HAND and EQUIPMENT_FILTER_TYPE_SHIELD~=nil and
        type(GetEquipmentFilterTypeForItemSetCollectionSlot)=="function" and
        GetEquipmentFilterTypeForItemSetCollectionSlot(slot)==EQUIPMENT_FILTER_TYPE_SHIELD then
        return 30
    end
    local w=GetItemLinkWeaponType(link)
    if not w then return end
    if w==WEAPONTYPE_DAGGER then return 22
    elseif w==WEAPONTYPE_SWORD then return 23
    elseif w==WEAPONTYPE_AXE then return 24
    elseif w==WEAPONTYPE_HAMMER then return 25
    elseif w==WEAPONTYPE_TWO_HANDED_SWORD then return 26
    elseif w==WEAPONTYPE_TWO_HANDED_AXE then return 27
    elseif w==WEAPONTYPE_TWO_HANDED_HAMMER then return 28
    elseif w==WEAPONTYPE_BOW then return 29
    elseif w==WEAPONTYPE_SHIELD then return 30
    elseif w==WEAPONTYPE_FIRE_STAFF then return 31
    elseif w==WEAPONTYPE_FROST_STAFF then return 32
    elseif w==WEAPONTYPE_LIGHTNING_STAFF then return 33
    elseif w==WEAPONTYPE_HEALING_STAFF then return 34 end
end

local function readSet(id,count)
    local n=GetNumItemSetCollectionPieces(id)
    if not n or n<count or n>36 then return nil,"Teilezahl" end
    local row={id=id,slots={},total=n,count=count}
    local seen=0
    for i=1,n do
        local piece,slot=GetItemSetCollectionPieceInfo(id,i)
        if not piece or piece==0 or slot==nil then return nil,"Teil fehlt" end
        local found=IsItemSetCollectionSlotUnlocked(id,slot)
        if type(found)~="boolean" then return nil,"Status fehlt" end
        if type(IsItemSetCollectionPieceUnlocked)=="function" and
            IsItemSetCollectionPieceUnlocked(piece)~=found then return nil,"Status weicht ab" end
        local link=GetItemSetCollectionPieceItemLink(piece,LINK_STYLE_DEFAULT,ITEM_TRAIT_TYPE_NONE)
        local pos=link and link~="" and position(link,slot)
        if not pos or row.slots[pos]~=nil then return nil,"Unklarer Platz" end
        row.slots[pos]=found
        if found then seen=seen+1 end
    end
    if seen~=count then return nil,"Summe weicht ab" end
    return row
end

-- Common slot layouts take four bits. Special sets supply a full 36-bit
-- description. Every record includes the actual numeric ESO set ID (delta).
local shapes={}
local function shape(list)
    local map={}
    for _,i in ipairs(list) do map[i]=true end
    shapes[#shapes+1]=map
end
for base=0,14,7 do
    local a={}
    for i=1,7 do a[i]=base+i end
    for i=22,36 do a[#a+1]=i end
    shape(a)
end
local all={}
for i=1,36 do all[i]=i end
shape(all)
shape({1,2,8,9,15,16})
shape({22,23,24,25,30})
shape({22,23,24,25})
shape({26,27,28})
shape({29})
shape({31,32,33})
shape({34})
shape({35})
shape({36})
shape({35,36})
local function formatOf(row)
    for code,mask in ipairs(shapes) do
        local same=true
        for i=1,36 do
            if (row.slots[i]~=nil)~=(mask[i]==true) then same=false break end
        end
        if same then return code end
    end
    return 0
end
local function encode(s)
    table.sort(s.rows,function(a,b) return a.id<b.id end)
    local words,word,bits={},0,0
    local function bit(value)
        word=word*2+(value and 1 or 0)
        bits=bits+1
        if bits==16 then
            words[#words+1]=T.Pack(word)
            word,bits=0,0
        end
    end
    local function number(value,n)
        for k=n-1,0,-1 do bit(floor(value/2^k)%2==1) end
    end
    number(#s.rows,12)
    local previous=0
    for _,row in ipairs(s.rows) do
        local delta=row.id-previous
        if delta<16 then number(delta,4) else number(0,4) number(row.id,12) end
        previous=row.id
        local fmt=formatOf(row)
        number(fmt,4)
        if fmt==0 then for i=1,36 do bit(row.slots[i]~=nil) end end
        if row.count==row.total then number(0,2)
        elseif row.total>6 and (row.count==1 or row.count==row.total-1) then
            local single=row.count==1
            number(single and 1 or 2,2)
            for i=1,36 do if row.slots[i]==single then number(i-1,6) break end end
        else
            number(3,2)
            for i=1,36 do if row.slots[i]~=nil then bit(row.slots[i]) end end
        end
    end
    while bits>0 do bit(false) end
    while #words%192~=0 do words[#words+1]="000" end
    local raw=table.concat(words)
    local pages=#words/192
    if pages>40 or s.count>65535 then return "Zu viele Daten" end
    local total=T.Pack(s.count)
    local stamp=T.Check(total..raw)
    s.codes={}
    for i=1,pages do
        local part="TSS1-"..stamp..T.Digit(i)..T.Digit(pages)..total.."-"..raw:sub((i-1)*576+1,i*576)
        s.codes[i]=part..T.Check(part)
    end
end

function T.NewBook()
    return {book=true,done=false,rows={},seen={},checked=0,count=0,skipped=0}
end
local function step(s)
    if type(GetNextItemSetCollectionId)~="function" or type(GetNumItemSetCollectionSlotsUnlocked)~="function"
        or type(GetNumItemSetCollectionPieces)~="function" or type(GetItemSetCollectionPieceInfo)~="function"
        or type(IsItemSetCollectionSlotUnlocked)~="function" or type(GetItemSetCollectionPieceItemLink)~="function"
        or type(GetItemLinkEquipType)~="function" or type(GetItemLinkArmorType)~="function" or type(GetItemLinkWeaponType)~="function"
        then return "Stickerbuch-API fehlt" end
    local reads=0
    for j=1,20 do
        local id=GetNextItemSetCollectionId(s.last)
        if not id or id==0 then
            if s.checked==0 then return "Stickerbuch noch nicht bereit" end
            if s.count==0 then return s.firstError or "Keine freigeschalteten Teile" end
            s.problem=encode(s)
            s.done=true
            return
        end
        if type(id)~="number" or id<1 or id>4095 or id~=floor(id) or s.seen[id] then return "Ungültige Setliste" end
        s.seen[id]=true
        s.last=id
        s.checked=s.checked+1
        local count=GetNumItemSetCollectionSlotsUnlocked(id)
        if type(count)~="number" or count<0 then return "Fehlende Summe bei Set "..id end
        if count>0 then
            local row,reason=readSet(id,count)
            if row then
                s.rows[#s.rows+1]=row
                s.count=s.count+count
            else
                s.skipped=s.skipped+1
                s.firstError=s.firstError or ("Set "..id.." / "..reason)
            end
            reads=reads+1
            if reads>=4 then return end
        end
    end
end
function T.StepBook(s)
    if s.done then return true end
    local ok,err
    if type(pcall)=="function" then ok,err=pcall(step,s) else ok,err=true,step(s) end
    if not ok then err="Lesefehler bei Set "..tostring(s.last or "?") end
    if err then s.problem=err s.done=true s.codes=nil end
    return s.done
end
