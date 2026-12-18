-- Read-only catalog integration. No game actions or external network requests.
ESOCharacterAudit = ESOCharacterAudit or {}
local ECA = ESOCharacterAudit
ECA.Guide = {}
local G=ECA.Guide
local function clean(s) return type(s)=='string' and s:gsub('%^%a+','') or '' end
local function status(l,v)
    if l.KNOWLEDGE_KNOWN~=nil and v==l.KNOWLEDGE_KNOWN then return true end
    if l.KNOWLEDGE_UNKNOWN~=nil and v==l.KNOWLEDGE_UNKNOWN then return false end
end
function G.Motifs(tick,libCall,apiCall)
    local l=LibCharacterKnowledge
    local out={styles={},known=0,missing=0,unknown=0,status='LibCharacterKnowledge unavailable; enable it and scan again'}
    if type(l)~='table' then return out end
    local ids=libCall("GetMotifStyles"); if type(ids)~='table' or #ids==0 then out.status='Motif catalog unavailable or not initialized'; return out end
    local names={}; for _,x in ipairs(libCall("GetMotifChapterNames") or {}) do if x.id then names[x.id]=x.name end end
    local seen={}; local errors=0
    for _,id in ipairs(ids) do if not seen[id] then
        seen[id]=true; local items=libCall("GetMotifItemsFromStyle",id)
        if type(items)=='table' then
            local s={id=id,name=clean(apiCall("GetItemStyleName",id)),number=items.number,crown=items.crown,books={},chapters={},known=0,missing=0,unknown=0}
            if s.name=='' then s.name='Style '..tostring(id) end
            for _,book in ipairs(items.books or {}) do s.books[#s.books+1]=book end
            local function chapter(ch,item,full)
                local p={id=item,chapterId=ch,name=full and 'Complete motif book' or (names[ch] or ('Chapter '..tostring(ch))),itemName=(libCall("GetItemName",item) or ("Item ID "..tostring(item))),known=status(l,libCall("GetMotifKnowledgeForCharacter",id,ch))}
                s.chapters[#s.chapters+1]=p
                local key=p.known==true and 'known' or p.known==false and 'missing' or 'unknown'; s[key]=s[key]+1; out[key]=out[key]+1
                if tick then tick() end
            end
            for ch,item in pairs(items.chapters or {}) do if type(item)=='number' then chapter(ch,item,false) end end
            if #s.chapters==0 then if #s.books>0 then chapter(ITEM_STYLE_CHAPTER_ALL,s.books[1],true) else errors=errors+1 end end
            table.sort(s.chapters,function(a,b) return a.name<b.name end)
            if #s.chapters>0 then out.styles[#out.styles+1]=s end
        else errors=errors+1 end
        if tick then tick() end
    end end
    out.status='Library-reported catalog; knowledge at scan'; out.catalogStyles=#ids; out.omittedStyles=errors
    return out
end
-- Offline guide. No game API calls, library calls or network access.
local categories={}
local function group(kind,list) for name in list:gmatch('[^|]+') do categories[name:lower()]=kind end end
group('Dungeon',"Arx Corinium|Bal Sunnar|Bedlam Veil|Black Drake Villa|Black Gem Foundry|Blackheart Haven|Blessed Crucible|Bloodroot Forge|Castle Thorn|City of Ash|Coral Aerie|Cradle of Shadows|Crypt of Hearts|Darkshade Caverns|Depths of Malatar|Direfrost Keep|Earthen Root Enclave|Elden Hollow|Exiled Redoubt|Falkreath Hold|Fang Lair|Frostvault|Fungal Grotto|Graven Deep|Icereach|Imperial City Prison|Lair of Maarselok|Lep Seclusa|March of Sacrifices|Moon Hunter Keep|Moongrave Fane|Naj-Caldeesh|Oathsworn Pit|Red Petal Bastion|Ruins of Mazzatun|Scalecaller Peak|Scrivener's Hall|Selene's Web|Shipwright's Regret|Spindleclutch|Stone Garden|Tempest Island|The Banished Cells|The Cauldron|The Dread Cellar|Unhallowed Grave|Vaults of Madness|Volenfell|Wayrest Sewers|White-Gold Tower")
group('Trial',"Aetherian Archive|Asylum Sanctorium|Cloudrest|Dreadsail Reef|Hel Ra Citadel|Kyne's Aegis|Lucent Citadel|Maw of Lorkhaj|Ossein Cage|Rockgrove|Sanctum Ophidia|Sanity's Edge|Sunspire|The Halls of Fabrication")
group('Overland',"Alik'r Desert|Apocrypha|Auridon|Bangkorai|Blackwood|Clockwork City|Coldharbour|Craglorn|Deshaan|Eastmarch|Galen|Glenumbra|Gold Coast|Grahtwood|Greenshade|Hew's Bane|High Isle|Malabal Tor|Murkmire|Northern Elsweyr|Reaper's March|Rivenspire|Shadowfen|Solstice|Southern Elsweyr|Stonefalls|Stormhaven|Summerset|The Deadlands|The Reach|The Rift|Vvardenfell|West Weald|Western Skyrim|Wrothgar")
group('Arena','Blackrose Prison|Dragonstar Arena|Maelstrom Arena|Vateshran Hollows')
group('PvP','Battlegrounds|Cyrodiil|Imperial City')
group('Class','Arcanist|Dragonknight|Necromancer|Nightblade|Sorcerer|Templar|Warden')
group('Mythic','Mythics')
group('Special','Starter Zones|Solo Dungeons|The Night Market')
local exact={['slimecraw']='Wayrest Sewers I',['pillar of nirn']='Falkreath Hold',['whorl of the depths']='Dreadsail Reef',["kinras's wrath"]='Black Drake Villa'}
local function isSlot(p,slot) return type(slot)=='number' and p.equipType==slot end
local function monster(s)
    if #(s.pieces or {})~=6 then return false end
    local heads,shoulders=0,0
    for _,p in ipairs(s.pieces) do if isSlot(p,EQUIP_TYPE_HEAD) then heads=heads+1 elseif isSlot(p,EQUIP_TYPE_SHOULDERS) then shoulders=shoulders+1 else return false end end
    return heads==3 and shoulders==3
end
function G.SetSource(s)
    local cat=clean(s.category); local kind=categories[cat:lower()]; local zone=exact[clean(s.name):lower()] or cat
    if not kind and exact[clean(s.name):lower()] then kind=categories[zone:lower()] or 'Dungeon' end
    if kind=='Dungeon' and monster(s) then kind='Monster' end
    if kind=='Class' then zone='Infinite Archive' end
    if kind=='Mythic' then zone='Antiquities' end
    local quality=kind and 'Offline category guide; exact drop may vary' or 'Category only; exact source unverified'
    if kind=='Special' or kind=='PvP' or kind=='Mythic' or kind=='Class' then quality='Acquisition family; specific drop unverified' end
    if kind=='Dungeon' or kind=='Monster' then
        if zone==cat and (cat=='Wayrest Sewers' or cat=='City of Ash' or cat=='Crypt of Hearts' or cat=='Darkshade Caverns' or cat=='Elden Hollow' or cat=='Fungal Grotto' or cat=='Spindleclutch' or cat=='The Banished Cells') then quality='Dungeon family; I/II variant unverified' end
    end
    if s.libSource and #(s.libSource.zones or {})>0 then return {kind=kind or 'Unknown',zones=s.libSource.zones,category=cat,status='LibSets set-level zone data'} end
    return {kind=kind or 'Unknown',zones=zone~='' and {zone} or {},category=cat,status=quality}
end
function G.PieceHint(s,p)
    local a=G.SetSource(s); local zone=table.concat(a.zones,', '); if zone=='' then zone='Source unknown' end
    local weapon=type(p.weaponType)=='number' and p.weaponType>0 or isSlot(p,EQUIP_TYPE_OFF_HAND)
    local jewelry=isSlot(p,EQUIP_TYPE_RING) or isSlot(p,EQUIP_TYPE_NECK)
    local small=isSlot(p,EQUIP_TYPE_HAND) or isSlot(p,EQUIP_TYPE_WAIST) or isSlot(p,EQUIP_TYPE_FEET)
    if a.kind=='Monster' then
        if isSlot(p,EQUIP_TYPE_HEAD) then return zone..' | Veteran final boss (usual monster-set rule)' end
        return zone..' | Undaunted pledge vendor coffer (shoulders)'
    elseif a.kind=='Dungeon' then
        if weapon or jewelry then return zone..' | Usual: final boss / chests' end
        return zone..(small and ' | Usual: minor bosses / chests' or ' | Usual: main bosses / chests')
    elseif a.kind=='Trial' then return zone..' | Trial rewards; specific boss unverified'
    elseif a.kind=='Arena' then return zone..' | Arena rewards; specific round unverified'
    elseif a.kind=='Overland' then
        local route='Zone loot / chests / guild traders'
        if jewelry then route='World-event rewards / chests / traders' elseif weapon then route='World or public-dungeon bosses / traders' elseif isSlot(p,EQUIP_TYPE_WAIST) or isSlot(p,EQUIP_TYPE_FEET) then route='Delve bosses / traders' elseif isSlot(p,EQUIP_TYPE_HAND) or isSlot(p,EQUIP_TYPE_SHOULDERS) then route='Public-dungeon bosses / traders' elseif isSlot(p,EQUIP_TYPE_HEAD) or isSlot(p,EQUIP_TYPE_CHEST) or isSlot(p,EQUIP_TYPE_LEGS) then route='World bosses / traders' end
        return zone..' | Usual: '..route..'; exceptions apply'
    elseif a.kind=='Class' then return zone..' | Class-set rewards / Archive vendor; availability varies'
    elseif a.kind=='Mythic' then return zone..' | Check Progress > Mythics for lead status and drop hints'
    elseif a.kind=='PvP' then return zone..' | PvP rewards or vendors; specific source unverified'
    elseif a.kind=='Special' then return zone..' | Category only; specific acquisition unverified'
    end
    return zone..' | Specific acquisition unverified'
end
-- Motif source hints keyed by actual style number, from public reference guides.
local motif={}
local function ms(ids,source) for id in ids:gmatch('%d+') do motif[tonumber(id)]=source end end
ms('1 2 3 4 5 6 7 8 9 10 11 12 13 14','Lootable containers; guild traders')
ms('15','Dwemer ruins'); ms('16 37','Rolis Hlaalu / writ vouchers'); ms('17','Imperial City caches'); ms('18','Cyrodiil siege merchants'); ms('19','Undaunted rewards'); ms('20','Craglorn repeatable quests'); ms('21','Wrothgar dungeons'); ms('22','Wrothgar delve dailies'); ms('23','Wrothgar world boss dailies'); ms('24','Hew\'s Bane bosses'); ms('25 26 27','Faction chest loot in PvP zones'); ms('28','Craglorn loot'); ms('29','Cadwell\'s Silver'); ms('30','Vvardenfell justice quests'); ms('31','New Life Festival'); ms('32','Thieves Guild Tip Board'); ms('33','Thieves Guild heists'); ms('34','Gold Coast bosses'); ms('35','Maw of Lorkhaj'); ms('36','Black Sacraments'); ms('38','Guild daily quests'); ms('39','Tribune\'s Folly daily'); ms('40','Kvatch Arena daily'); ms('41','Craglorn trial quests'); ms('42 63','Witches Festival'); ms('43 46 53 129','Crown Store; rotation dependent'); ms('44','Cradle of Shadows'); ms('45','Ruins of Mazzatun'); ms('47','Vvardenfell treasure chests'); ms('48','Ashlander dailies'); ms('49','Battlegrounds merchant'); ms('50 51 52','Vvardenfell pickpocketing / stolen loot'); ms('54','Bloodroot Forge'); ms('55','Falkreath Hold'); ms('56 57','Clockwork City dailies'); ms('58','Fang Lair'); ms('59','Scalecaller Peak'); ms('60','Anniversary Jubilee'); ms('61','Summerset bosses / chests'); ms('62','Divine Prosecution dailies'); ms('64','Summerset fishing'); ms('65','March of Sacrifices'); ms('66','Moon Hunter Keep'); ms('67','Cloudrest fragments'); ms('68','Blackrose Prison'); ms('69 70','Murkmire dailies'); ms('71','Frostvault'); ms('72','Depths of Malatar'); ms('73','Northern Elsweyr dailies'); ms('74','Northern Elsweyr dragon dailies'); ms('75','Sunspire'); ms('76','Dragonguard dailies'); ms('77','Lair of Maarselok'); ms('78','Moongrave Fane'); ms('79','Halls of Fabrication'); ms('80','Southern Elsweyr dailies'); ms('81','Dragonguard supply chest'); ms('82','Icereach'); ms('83','Unhallowed Grave'); ms('84','Western Skyrim dailies'); ms('85','Western Skyrim Harrowstorm daily'); ms('86','Kyne\'s Aegis'); ms('87 88 89','Alliance treasure maps / Antiquities'); ms('90','Castle Thorn'); ms('91','Stone Garden'); ms('92','Blackwood treasure maps / Antiquities'); ms('93','High Isle treasure maps / Antiquities'); ms('94','Reach / Western Skyrim treasure maps / Antiquities'); ms('95','Reach Harrowstorm daily'); ms('96 97','Reach dailies'); ms('98 108','Fargrave dailies'); ms('99','The Cauldron'); ms('100','Black Drake Villa'); ms('101','Blackwood world boss dailies'); ms('102','Rockgrove'); ms('103','Blackwood delve dailies'); ms('104','Deadlands treasure maps / Antiquities'); ms('105','The Dread Cellar'); ms('106','Red Petal Bastion'); ms('107','Atoll of Immolation'); ms('110','Shipwright\'s Regret'); ms('111','Coral Aerie'); ms('112','Dreadsail Reef'); ms('113','High Isle world boss dailies'); ms('114','High Isle delve dailies'); ms('115','Earthen Root Enclave'); ms('116','Graven Deep'); ms('117','Galen volcanic vents'); ms('118','Galen dailies'); ms('119','Bal Sunnar'); ms('120','Scrivener\'s Hall'); ms('121','Sanity\'s Edge'); ms('122','Necrom dailies'); ms('123','Bastion Nymics'); ms('124','Oathsworn Pit'); ms('125','Bedlam Veil'); ms('126','West Weald dailies'); ms('127','Mirrormoor dailies'); ms('128','Lucent Citadel'); ms('130','Exiled Redoubt'); ms('131','Lep Seclusa'); ms('132','Writhing Wall dailies; availability may vary'); ms('133','Ossein Cage'); ms('134','Sunport dailies'); ms('135','Black Gem Foundry'); ms('136','Naj-Caldeesh'); ms('137','Daggerfall Reacquisition Board')
function G.MotifSource(s)
    local source=motif[tonumber(s.number)]
    if source then return source end
    if s.crown then return 'Crown Store; availability varies' end
    return 'Specific motif source not indexed; check motif guide / traders'
end
