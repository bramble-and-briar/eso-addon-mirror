-- TCH3. One build per transfer. No names of characters, crafters or accounts.
-- Query both skill and equipment bars directly. Sample stats only on the active bar.
local T=TamrielChronicleSync
local clock=T.name.."Character"
local EM=EVENT_MANAGER
local floor=math.floor
local function clean(s)
    if type(s)~="string" then return "" end
    -- Normalize whole UTF-8 spaces before ASCII-only cleanup. ESO's %s
    -- can otherwise match just the last byte of a non-breaking space.
    s=s:gsub("\194\160"," "):gsub("\226\128\175"," ")
    return (s:gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("%^[a-zA-Z]+",""):gsub("[ \t\n\r\f\v]+"," "):gsub("^ ",""):gsub(" $",""))
end
local function label(prefix,id)
    if not id or id==0 then return "" end
    return clean(GetString(prefix,id))
end
local function writer()
    local data,dict,entries={},{},0
    local function num(v)
        while v>=128 do
            data[#data+1]=string.char(128+v%128)
            v=floor(v/128)
        end
        data[#data+1]=string.char(v)
    end
    -- Even length for new UTF-8 bytes, odd index for repeated labels.
    local function text(s)
        s=clean(s)
        local ref=dict[s]
        if ref then num(2*ref-1) return end
        num(#s*2)
        if #s>0 then
            entries=entries+1
            dict[s]=entries
            data[#data+1]=s
        end
    end
    return num,text,function() return table.concat(data) end
end
local function gear(num,text)
    local places={EQUIP_SLOT_HEAD,EQUIP_SLOT_SHOULDERS,EQUIP_SLOT_CHEST,EQUIP_SLOT_HAND,
        EQUIP_SLOT_WAIST,EQUIP_SLOT_LEGS,EQUIP_SLOT_FEET,EQUIP_SLOT_NECK,EQUIP_SLOT_RING1,
        EQUIP_SLOT_RING2,EQUIP_SLOT_MAIN_HAND,EQUIP_SLOT_OFF_HAND,EQUIP_SLOT_BACKUP_MAIN,
        EQUIP_SLOT_BACKUP_OFF,EQUIP_SLOT_POISON,EQUIP_SLOT_BACKUP_POISON}
    for i=1,16 do
        local slot=places[i]
        local link=slot and GetItemLink(BAG_WORN,slot,LINK_STYLE_DEFAULT)
        if not link or link=="" then num(0)
        else
            local item=GetItemId(BAG_WORN,slot)
            if not item or item<=0 then return "Gegenstand noch nicht bereit." end
            local hasSet,setName,_,_,_,setId=GetItemLinkSetInfo(link,true)
            local trait=GetItemLinkTraitType(link)
            local _,header=GetItemLinkEnchantInfo(link)
            local armor=GetItemLinkArmorType(link)
            local weapon=GetItemLinkWeaponType(link)
            num(item)
            num(hasSet and setId or 0)
            num(GetItemLinkDisplayQuality(link))
            num(GetItemLinkRequiredLevel(link))
            num(GetItemLinkRequiredChampionPoints(link))
            num(trait)
            num(GetItemLinkFinalEnchantId(link) or 0)
            num(armor)
            num(weapon)
            text(GetItemLinkName(link))
            text(hasSet and setName or "")
            text(label("SI_ITEMTRAITTYPE",trait))
            text(header)
            text(armor~=ARMORTYPE_NONE and label("SI_ARMORTYPE",armor) or label("SI_WEAPONTYPE",weapon))
        end
    end
end
local function champion(num,text)
    local assigned={}
    for i=1,12 do
        local id=GetSlotBoundId(i,HOTBAR_CATEGORY_CHAMPION)
        if id and id>0 then assigned[id]=i end
    end
    local count=GetNumChampionDisciplines()
    if count==0 and GetPlayerChampionPointsEarned()>0 then return "Bitte öffne zuerst das CP-Menü." end
    num(count)
    for d=1,count do
        local discipline=GetChampionDisciplineId(d)
        num(discipline)
        text(GetChampionDisciplineName(discipline))
        for j=1,GetNumChampionDisciplineSkills(d) do
            local id=GetChampionSkillId(d,j)
            local spent=GetNumPointsSpentOnChampionSkill(id)
            if spent>0 or assigned[id] then
                num(id)
                num(spent)
                num(GetChampionSkillMaxPoints(id))
                num(assigned[id] or 0)
                num(CanChampionSkillTypeBeSlotted(GetChampionSkillType(id)) and 1 or 0)
                text(GetChampionSkillName(id))
                assigned[id]=nil
            end
        end
        num(0)
    end
    if next(assigned) then return "Unbekannter CP-Platz. Öffne das CP-Menü und prüfe erneut." end
end
local function build()
    local num,text,finish=writer()
    num(GetAPIVersion())
    num(GetUnitLevel("player"))
    num(GetPlayerChampionPointsEarned())
    text(GetUnitClass("player"))
    text(GetUnitRace("player"))
    for _,attribute in ipairs({ATTRIBUTE_HEALTH,ATTRIBUTE_MAGICKA,ATTRIBUTE_STAMINA}) do
        num(GetAttributeSpentPoints(attribute))
    end
    local err=gear(num,text)
    if err then return nil,err end
    for _,bar in ipairs({HOTBAR_CATEGORY_PRIMARY,HOTBAR_CATEGORY_BACKUP}) do
        for slot=3,8 do
            local id=GetSlotBoundId(slot,bar) or 0
            num(id)
            if id>0 then
                num(GetSlotType(slot,bar))
                text(GetSlotName(slot,bar))
            end
        end
    end
    err=champion(num,text)
    if err then return nil,err end
    return finish()
end
local function active()
    local bar=GetActiveHotbarCategory()
    if bar==HOTBAR_CATEGORY_PRIMARY then return 1 end
    if bar==HOTBAR_CATEGORY_BACKUP then return 2 end
end
local function stats()
    local kinds={STAT_POWER,STAT_SPELL_POWER,STAT_CRITICAL_STRIKE,STAT_SPELL_CRITICAL,
        STAT_PHYSICAL_PENETRATION,STAT_SPELL_PENETRATION,STAT_HEALTH_MAX,STAT_MAGICKA_MAX,
        STAT_STAMINA_MAX,STAT_HEALTH_REGEN_COMBAT,STAT_MAGICKA_REGEN_COMBAT,STAT_STAMINA_REGEN_COMBAT,
        STAT_PHYSICAL_RESIST,STAT_SPELL_RESIST,STAT_CRITICAL_RESISTANCE}
    local num,_,finish=writer()
    for i=1,15 do
        local k=kinds[i]
        local v=k and GetPlayerStat(k,STAT_BONUS_OPTION_APPLY_BONUS)
        -- 0 reserved for unsupported stats. Preserve signed values.
        num(v and (v<0 and -2*v or 2*v+1) or 0)
    end
    return finish()
end
-- The extension follows both stat arrays and has its own string dictionary.
-- Descriptions come directly from the active effect slots. The 15 stats
-- already use STAT_BONUS_OPTION_APPLY_BONUS, exactly as the gamepad UI does.
local function effectData(effects)
    local num,text,finish=writer()
    num(effects.flags)
    for _,group in ipairs({effects.food,effects.stones}) do
        num(#group)
        for _,row in ipairs(group) do
            num(row.id)
            num(row.remaining or row.kind or 0)
            text(row.name)
            text(row.description)
        end
    end
    return finish()
end
local function capturePassives()
    local data=T.ReadPassives()
    local num,text,finish=writer()
    T.WritePassives(data,num,text)
    return data,finish()
end
local function encode(core,bars,effects,passives,choices)
    local num,_,finish=writer()
    num(GetTimeStamp())
    num((bars[1] and 1 or 0)+(bars[2] and 2 or 0))
    local bytes=finish()..core..(bars[1] or "")..(bars[2] or "")..effectData(effects)
    local _,text,done=writer()
    T.WriteMasteryText(passives,text)
    bytes=bytes..choices..done()
    local pages=math.ceil(#bytes/384)
    if pages>40 then return nil,"Zu viele Charakterdaten." end
    local total=T.Pack(#bytes)
    local words={}
    for i=1,pages*384,2 do
        words[#words+1]=T.Pack((bytes:byte(i) or 0)*256+(bytes:byte(i+1) or 0))
    end
    local raw=table.concat(words)
    local stamp=T.Check(total..raw)
    local codes={}
    for i=1,pages do
        local part="TCH3-"..stamp..T.Digit(i)..T.Digit(pages)..total.."-"..raw:sub((i-1)*576+1,i*576)
        codes[i]=part..T.Check(part)
    end
    return {codes=codes,done=true,passives=passives,effects=effects,both=bars[1] and bars[2] and true or false}
end
function T.CancelCapture() EM:UnregisterForUpdate(clock) end
function T.StartCapture(single,show,chat)
    T.CancelCapture()
    local elapsed,last,stable,core,bars=0,nil,0,nil,{}
    local effectKey,choiceKey
    local function step()
        elapsed=elapsed+1
        if IsUnitInCombat("player") then return nil,"Messung im Kampf abgebrochen." end
        if elapsed>300 then return nil,"Zeit abgelaufen. Für nur eine Leiste /tcsync char1 verwenden." end
        local side=active()
        if not side then return nil,"Bitte nutze eine normale Waffenleiste." end
        if side~=last then last,stable=side,0 end
        stable=stable+1
        if bars[side] or stable<6 then return end
        local state,err=build()
        if not state then return nil,err end
        if core and core~=state then return nil,"Build während der Messung verändert. Bitte neu starten." end
        local effects=T.ReadBuildEffects()
        if effectKey and effectKey~=effects.key then
            return nil,"Bufffood oder Mundus hat sich geändert. Bitte erneut messen."
        end
        local passives,choices=capturePassives()
        if choiceKey and choiceKey~=choices then
            return nil,"Passive Fähigkeiten oder Meisterschaften geändert. Bitte erneut messen."
        end
        choiceKey=choices
        effectKey=effects.key
        if active()~=side then stable=0 return end
        core=state
        bars[side]=stats()
        if single or (bars[1] and bars[2]) then return encode(core,bars,effects,passives,choices) end
        chat((side==1 and "Vorne" or "Hinten").." gemessen. Jetzt einmal die Waffen wechseln und kurz warten.")
    end
    chat("Messung gestartet. Bis zur ersten Meldung auf dieser Leiste bleiben.")
    EM:RegisterForUpdate(clock,200,function()
        local ok,result,err
        if type(pcall)=="function" then ok,result,err=pcall(step) else ok,result,err=true,step() end
        if not ok then
            local line=tostring(result):match(":(%d+):")
            err="Charakterabfrage fehlgeschlagen ("..T.version.." / "..(line or "?").."). Bitte melden."
        end
        if err or result then
            T.CancelCapture()
            if err then chat(err) else show(result) end
        end
    end)
end
