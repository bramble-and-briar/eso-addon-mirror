-- Sealed master writs only. A craft can be listed without enabling any
-- action at a bench, at the trader, or at Rolis.
local W=WritLedger
W.crafts={
    alchemy={name="Alchemy",station=CRAFTING_TYPE_ALCHEMY,units=16,auto="brew",
        title="a masterful concoction",word="alchem",job="concoction",seal="sealed alchemy writ"},
    provisioning={name="Provisioning",station=CRAFTING_TYPE_PROVISIONING,units=8,auto="cook",
        title="a masterful feast",word="provision",job="feast",seal="sealed provisioning writ"},
    enchanting={name="Enchanting",station=CRAFTING_TYPE_ENCHANTING,units=1,auto="enchant",
        title="a masterful glyph",word="enchant",job="glyph",seal="sealed enchanting writ"},
    blacksmithing={name="Blacksmithing",station=CRAFTING_TYPE_BLACKSMITHING,units=1,auto="forge",gear=true,
        title="a masterful plate",word="blacksmith",job="plate",seal="sealed blacksmithing writ"},
    clothier={name="Clothing",station=CRAFTING_TYPE_CLOTHIER,units=1,auto="sew",gear=true,
        title="masterful tailoring",word="cloth",job="tailor",seal="sealed clothing writ"},
    woodworking={name="Woodworking",station=CRAFTING_TYPE_WOODWORKING,units=1,auto="woodcraft",gear=true,
        title="a masterful shield",word="woodwork",job="shield",seal="sealed woodworking writ"},
    jewelry={name="Jewelry Crafting",station=CRAFTING_TYPE_JEWELRYCRAFTING,units=1,auto="jewelcraft",gear=true,
        title="masterful jewelry",word="jewelry",job="jewelry",seal="sealed jewelry writ"}
}
W.craftOrder={"alchemy","provisioning","enchanting","blacksmithing","clothier","woodworking","jewelry"}
W.stations={}
for key,c in pairs(W.crafts) do W.stations[c.station]=key end
function W.tracks(k) return W.crafts[k] and W.sv[k] end
function W.handles(k) return W.tracks(k) and W.sv[k.."Rolis"] end
function W.auto(k) return W.tracks(k) and W.sv[W.crafts[k].auto] end
function W.nextReady(p)
    if not p then return end
    for _,w in ipairs(p.ready) do
        if W.handles(w.craft) then return w end
    end
end
local function clean(s)
    return string.lower((s or ""):gsub("%^.*",""):gsub("|c%x%x%x%x%x%x",""):gsub("|r",""))
end
-- Both weapon quests use the same English title. Remember the verified
-- station by quest ID when the craft condition disappears at hand-in.
function W.titleMatch(name,idx,id)
    local title=clean(name)
    if title=="masterful leatherwear" then return "clothier" end
    if title=="a masterful weapon" then
        if idx then
            id=GetJournalQuestId(idx)
            local _,_,station=GetQuestConditionMasterWritInfo(idx,1,1)
            local k=W.stations[station]
            if k=="blacksmithing" or k=="woodworking" then
                if id and id>0 then W.sv.weaponQuests[id]=k end
                return k
            end
        end
        return W.sv.weaponQuests[id]
    end
    for k,c in pairs(W.crafts) do if title==c.title then return k end end
end
-- A supported active quest takes precedence over opening a new seal.
-- When several are active the reward callback still verifies its own slot.
function W.writQuest(includeDisabled,desired)
    for idx=1,MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(idx) then
            local k=W.titleMatch(GetJournalQuestName(idx),idx)
            if not k and GetJournalQuestType(idx)==QUEST_TYPE_CRAFTING then
                local item,_,station=GetQuestConditionMasterWritInfo(idx,1,1)
                if item and item>0 then k=W.stations[station] end
            end
            if k and (not desired or desired==k) and (includeDisabled or W.tracks(k)) then return idx,k end
        end
    end
end
local example="|H1:item:119705:5:1:0:0:0:199:19:3:15:0:0:0:0:0:0:0:0:0:0:50000|h|h"
local alchemyName
function W.sealType(link)
    if not link or link=="" then return end
    local icon=GetItemLinkInfo(link)
    local key=clean(icon):match("master_writ_(%a+)%.dds$")
    if key=="clothing" then return "clothier" end
    if key=="jewelrycrafting" then return "jewelry" end
    if W.crafts[key] then return key end
    local name=GetItemLinkName(link)
    alchemyName=alchemyName or GetItemLinkName(example)
    if alchemyName~="" and alchemyName and name==alchemyName then return "alchemy" end
    name=clean(name)
    if name=="sealed jewelry crafting writ" then return "jewelry" end
    if name=="sealed clothier writ" then return "clothier" end
    for k,c in pairs(W.crafts) do if name==c.seal then return k end end
end
local function idOf(link)
    return link and link~="" and GetItemLinkItemId(link) or 0
end
local function food(t) return t==ITEMTYPE_FOOD or t==ITEMTYPE_DRINK end
local function glyph(t)
    return t==ITEMTYPE_GLYPH_ARMOR or t==ITEMTYPE_GLYPH_WEAPON or t==ITEMTYPE_GLYPH_JEWELRY
end
-- Some seal formats contain template numbers instead of usable item IDs.
-- The English fallback requires an exact, unambiguous glyph name and tier.
-- For each essence the first name uses additive potency and the second
-- subtractive. The station still has to return the exact target preview.
local essenceNames={
    [45831]={"health","absorb health"},[45832]={"magicka","absorb magicka"},
    [45833]={"stamina","absorb stamina"},[45834]={"health recovery","decrease health"},
    [45835]={"magicka recovery","reduce spell cost"},[45836]={"stamina recovery","reduce feat cost"},
    [45837]={"poison","poison resist"},[45838]={"flame","flame resist"},
    [45839]={"frost","frost resist"},[45840]={"shock","shock resist"},
    [45841]={"foulness","disease resist"},[45842]={"hardening","crushing"},
    [45843]={"weapon damage","weakening"},[45846]={"potion boost","potion speed"},
    [45847]={"increase physical harm","decrease physical harm"},
    [45848]={"increase magical harm","decrease spell harm"},[45849]={"bashing","bracing"},
    [68342]={"prismatic defense","prismatic onslaught"},[166045]={"prismatic recovery","reduce skill cost"}
}
local byGlyph={}
for id,pair in pairs(essenceNames) do
    for i,name in ipairs(pair) do byGlyph[name]={essence=id,positive=i==1} end
end
local function glyphName(text)
    local tail=text:match("glyph of ([%a ]+)") or ""
    tail=tail:gsub("%s+$","")
    if byGlyph[tail] then return tail end
end
local function glyphToken(link)
    local id=idOf(link)
    if GetCVar("language.2")=="en" then
        return glyphName(clean(GetItemLinkName(link))) or id
    end
    return id
end
local function glyphKey(id,cp,quality)
    if (cp==150 or cp==160) and (quality==4 or quality==5) then
        return "glyph/"..id.."/"..cp.."/"..quality
    end
end
function W.otherProduct(link,t)
    if food(t) then return "food/"..idOf(link) end
    if glyph(t) then
        return glyphKey(glyphToken(link),GetItemLinkRequiredChampionPoints(link),GetItemLinkFunctionalQuality(link))
    end
end
function W.isProduct(t) return food(t) or glyph(t) end

-- Some client builds resolve only recipe scroll IDs in the direct lookup.
-- Index the result IDs as well, once and only on demand, in small slices.
local P=CRAFTING_TYPE_PROVISIONING
local recipes,searching,finished={}
function W.readingRecipes() return searching end
local function indexRecipes()
    if finished or searching then return end
    searching=true
    local list,idx,limit=1,1,0
    local lists=GetNumRecipeLists()
    local function slice()
        for i=1,60 do
            if list>lists then
                searching=false
                finished=lists>0
                if finished then W.changed() end
                return
            end
            if idx==1 then
                local _,n=GetRecipeListInfo(list)
                limit=n or 0
            end
            if idx>limit then list,idx=list+1,1
            else
                local known,name,_,_,_,_,station,id=GetRecipeInfo(list,idx)
                if station==P and id and id>0 and (known or not recipes[id]) then
                    recipes[id]={list,idx,clean(name)}
                end
                idx=idx+1
            end
        end
        zo_callLater(slice,20)
    end
    zo_callLater(slice,1)
end
function W.recipeLearned(_,li,ri)
    if li and ri then
        local _,name,_,_,_,_,station,id=GetRecipeInfo(li,ri)
        if station==P and id and id>0 then recipes[id]={li,ri,clean(name)} end
    end
    W.changed()
end
local function dish(id,link)
    local target=W.material(id).link
    local source=id
    if GetItemLinkItemType(target)==ITEMTYPE_RECIPE then
        target=GetItemLinkRecipeResultItemLink(target,LINK_STYLE_DEFAULT)
        id=idOf(target)
    end
    if not id or id<=0 or not food(GetItemLinkItemType(target)) then
        indexRecipes()
        if searching then return nil,"Reading recipes" end
        local text=clean(GenerateMasterWritBaseText(link))
        local match
        for candidate,entry in pairs(recipes) do
            local name=entry[3]
            if #name>4 and text:find(name,1,true) then
                if match and match~=candidate then return nil,"Ambiguous recipe" end
                match=candidate
            end
        end
        if not match or not food(GetItemLinkItemType(W.material(match).link)) then return nil,"Check food target" end
        id=match
    end
    local station,li,ri=GetRecipeInfoFromItemId(source)
    if source~=id and station~=P then station,li,ri=GetRecipeInfoFromItemId(id) end
    if station~=P or not li or not ri or li<1 or ri<1 then
        local entry=recipes[id]
        if not entry then
            indexRecipes()
            return nil,searching and "Reading recipes" or ("Learn "..W.material(id).name)
        end
        li,ri=entry[1],entry[2]
    end
    local known,name,n,_,_,_,skill,result=GetRecipeInfo(li,ri)
    if skill~=P or result~=id or not n or n<=0 then return nil,"Check recipe result" end
    local spec={key="food/"..id,result=id,list=li,recipe=ri,parts={},known=known,
        title=W.material(id).name,yield=GetRecipeResultQuantity(li,ri,1)}
    if not spec.yield or spec.yield<1 then return nil,"Check recipe yield" end
    for i=1,n do
        local mat=idOf(GetRecipeIngredientItemLink(li,ri,i,LINK_STYLE_DEFAULT))
        local qty=GetRecipeIngredientRequiredQuantity(li,ri,i)
        if mat<=0 or not qty or qty<=0 then return nil,"Check recipe ingredients" end
        spec.parts[i]={id=mat,n=qty}
    end
    if not known then spec.warning="Learn "..spec.title end
    return spec
end

-- Resolve the actual rune triplet through ESO. A preview and the final
-- output must both match glyph ID, champion tier and functional quality.
local tiers={[68341]=160,[68340]=160,[64509]=150,[64508]=150}
local function runes(id,mat,quality,link)
    local item=W.material(id)
    local valid=glyph(GetItemLinkItemType(item.link))
    local text=clean(GenerateMasterWritBaseText(link))
    local english=GetCVar("language.2")=="en"
    local cp,grade,target
    if english then
        target=glyphName(text)
        if text:find("truly superb",1,true) then cp=160
        elseif text:find("superb",1,true) then cp=150 end
        if text:find("legendary",1,true) then grade=5
        elseif text:find("epic",1,true) then grade=4 end
    end
    if quality~=4 and quality~=5 then quality=grade end
    if not quality or (grade and grade~=quality) then return nil,"Check glyph quality" end
    local token=valid and glyphToken(item.link) or target
    if not token then return nil,"Check glyph target" end
    if target and type(token)=="string" and target~=token then return nil,"Conflicting glyph names" end
    local function solved(tier,pot,ess,asp)
        if GetItemLinkItemType(W.material(ess).link)~=ITEMTYPE_ENCHANTING_RUNE_ESSENCE then return end
        local spec={key=glyphKey(token,tier,quality),result=valid and id or nil,quality=quality,cp=tier,
            title=target or item.name,yield=1,known=true,parts={{id=pot,n=1},{id=ess,n=1},{id=asp,n=1}}}
        for _,part in ipairs(spec.parts) do
            if not IsRuneKnown(part.id) then
                spec.known=false
                spec.warning="Translate "..W.material(part.id).name.." first"
                break
            end
        end
        return spec
    end
    local function solve(material)
        if not valid or not material or material<1 then return end
        local pot,ess,asp=GetRunesForItemIdIfKnown(id,material,quality)
        local tier=tiers[pot]
        if not tier or not ess or ess<=0 or asp~=(quality==5 and 45854 or 45853)
            or (cp and tier~=cp) or (tiers[mat] and tier~=tiers[mat]) then return end
        local common=byGlyph[token]
        if common and (ess~=common.essence or common.positive~=(pot==68341 or pot==64509)) then return end
        return solved(tier,pot,ess,asp)
    end
    local spec=solve(mat)
    if not spec and cp then
        -- A client can encode the tier rather than a potency item. Only
        -- consider the tier explicitly named in the game's own writ text.
        local pos,neg=cp==160 and 68341 or 64509,cp==160 and 68340 or 64508
        spec=solve(pos) or solve(neg)
    end
    if not spec and target and cp and (not tiers[mat] or cp==tiers[mat]) then
        local rune=byGlyph[target]
        local pot=cp==160 and (rune.positive and 68341 or 68340) or (rune.positive and 64509 or 64508)
        if not tiers[mat] or pot==mat then
            spec=solved(cp,pot,rune.essence,quality==5 and 45854 or 45853)
        end
    end
    if not spec then return nil,"Check rune translations or glyph" end
    return spec
end

function W.resolveSeal(w,cache)
    if w.craft=="alchemy" then
        w.key,w.kind,w.fx=W.readWrit(w.link)
        return
    end
    local data=w.link:match("|H%d+:item:([^|]+)|h")
    local fields={}
    if data then
        local i=0
        for x in (data..":"):gmatch("([^:]*):") do
            i=i+1
            fields[i]=tonumber(x)
            if i==12 then break end
        end
    end
    local id=fields[7]
    if not id or id<=0 or not fields[9] then w.reason="Check writ format" return end
    local found=cache[w.link]
    if not found then
        local spec,reason
        if W.crafts[w.craft].gear then spec,reason=W.equipmentSpec(w.craft,fields)
        elseif w.craft=="provisioning" then spec,reason=dish(id,w.link)
        else spec,reason=runes(id,fields[8],fields[9],w.link) end
        found={spec=spec,reason=reason}
        cache[w.link]=found
    end
    w.spec,w.reason=found.spec,found.reason
    w.key=w.spec and w.spec.key
end
