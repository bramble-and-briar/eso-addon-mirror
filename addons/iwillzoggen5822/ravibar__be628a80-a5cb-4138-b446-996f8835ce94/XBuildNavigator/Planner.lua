local X=XBN
X.catalog={}; X.inventory={}; X.inventoryList={}
local function addSet(id,seen)
    if type(id)~="number" or id<=0 or seen[id] then return end
    seen[id]=true
    local yes,name=GetItemSetInfo(id)
    if yes and name and name~="" then X.catalog[#X.catalog+1]={id=id,name=X.Clean(name)} end
end
function X.LoadCatalog()
    X.catalog={}; local seen={}
    if GetNextItemSetCollectionId and GetItemSetInfo then
        local last=nil
        for _=1,3000 do
            local id=GetNextItemSetCollectionId(last)
            if not id or id==0 or id==last then break end
            addSet(id,seen); last=id
        end
    end
    local lib=LibSets
    if lib and GetItemSetInfo then
        local f=lib.GetAllSetIds or lib.getAllSetIds
        local ids=X.Try("LibSets Katalog",f)
        if type(ids)=="table" then
            for k,v in pairs(ids) do
                if type(v)=="number" then addSet(v,seen)
                elseif type(k)=="number" and v==true then addSet(k,seen) end
            end
        end
    end
    table.sort(X.catalog,function(a,b) return X.Normalize(a.name)<X.Normalize(b.name) end)
    X.catalogRevision=(X.catalogRevision or 0)+1
end
function X.SearchSets(query,limit)
    if #X.catalog==0 then X.LoadCatalog() end
    local out={} for _,s in ipairs(X.catalog) do
        if query=="" or X.Contains(s.name,query) then out[#out+1]=s; if #out>=(limit or 80) then break end end
    end
    return out
end
function X.SetName(id)
    if not id or id==0 then return "" end
    if GetItemSetInfo then local yes,name=GetItemSetInfo(id); if yes then return X.Clean(name) end end
    return "Set "..id
end
function X.SetGoal(slot,id,link,name,trait,enchant)
    local b=X.Build()
    if (not id or id==0) and X.Trim(name)=="" and X.Trim(link)=="" then b.slots[slot]=nil
    else b.slots[slot]={id=id or 0,link=link or "",name=name or "",trait=trait or "",enchant=enchant or ""} end
    X.Changed()
end
function X.GoalName(g)
    if not g then return "Nicht geplant" end
    if g.name and g.name~="" then return g.name end
    return X.SetName(g.id)
end
function X.SetSlotsGoalIds()
    local t={} for _,g in pairs(X.Build().slots) do if g.id and g.id>0 then t[g.id]=true end end return t
end
local function slotEnum(slot)
    for _,def in ipairs(X.slotDefs) do if def[1]==slot then return _G[def[3]] end end
end
function X.LinkSetId(link)
    if link and link~="" and GetItemLinkSetInfo then
        local has,_,_,_,_,id=GetItemLinkSetInfo(link,false)
        if has then return id or 0 end
    end
    return 0
end
function X.LinkName(link)
    return link and link~="" and GetItemLinkName and X.Clean(GetItemLinkName(link)) or ""
end
function X.ImportEquipped()
    if not GetItemLink or not BAG_WORN then return end
    local b=X.Build(); b.slots={}
    for _,def in ipairs(X.slotDefs) do
        local idx=_G[def[3]]
        if idx then
            local link=GetItemLink(BAG_WORN,idx,LINK_STYLE_DEFAULT)
            if link and link~="" then
                local trait=GetItemLinkTraitInfo and GetItemLinkTraitInfo(link)
                local traitName=trait and GetString and SI_ITEMTRAITTYPE and GetString(SI_ITEMTRAITTYPE,trait) or ""
                b.slots[def[1]]={id=X.LinkSetId(link),link=link,name=X.LinkName(link),trait=traitName,enchant=""}
            end
        end
    end
    for bar=1,2 do
        local cat=bar==1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
        if cat and GetSlotName then
            for i=3,8 do b["skills"..bar][i-2]=X.Clean(GetSlotName(i,cat)) end
        end
    end
    if GetUnitClass then b.class=GetUnitClass("player") end
    X.Changed(); X.Say("Aktuell angelegte Ausrüstung und Fähigkeiten importiert.")
end
function X.PieceOptions(id,slot)
    local out={}
    if not id or id<=0 or not GetNumItemSetCollectionPieces or not GetItemSetCollectionPieceItemLink then return out end
    local function compatible(link)
        if not GetItemLinkEquipType then return true end
        local target=slotEnum(slot)
        local equip=GetItemLinkEquipType(link)
        if target==nil then return true end
        local map={head="EQUIP_TYPE_HEAD",shoulder="EQUIP_TYPE_SHOULDERS",chest="EQUIP_TYPE_CHEST",
            hand="EQUIP_TYPE_HAND",waist="EQUIP_TYPE_WAIST",legs="EQUIP_TYPE_LEGS",feet="EQUIP_TYPE_FEET",
            neck="EQUIP_TYPE_NECK",ring1="EQUIP_TYPE_RING",ring2="EQUIP_TYPE_RING"}
        if map[slot] and _G[map[slot]] then return equip==_G[map[slot]] end
        return equip==EQUIP_TYPE_ONE_HAND or equip==EQUIP_TYPE_TWO_HAND or equip==EQUIP_TYPE_OFF_HAND or equip==EQUIP_TYPE_MAIN_HAND
    end
    local n=GetNumItemSetCollectionPieces(id) or 0
    for i=1,n do
        local pieceId=GetItemSetCollectionPieceInfo(id,i)
        local link=X.Try("Set-Gegenstand",GetItemSetCollectionPieceItemLink,pieceId,LINK_STYLE_DEFAULT,ITEM_TRAIT_TYPE_NONE)
        if link and link~="" and compatible(link) then
            local name=X.LinkName(link)
            local typ=GetItemLinkItemType and GetItemLinkItemType(link)
            local armor=GetItemLinkArmorType and GetItemLinkArmorType(link)
            local weapon=GetItemLinkWeaponType and GetItemLinkWeaponType(link)
            local detail=""
            if armor and armor>0 and SI_ARMORTYPE then detail=" · "..GetString(SI_ARMORTYPE,armor)
            elseif weapon and weapon>0 and SI_WEAPONTYPE then detail=" · "..GetString(SI_WEAPONTYPE,weapon) end
            out[#out+1]={name=name..detail.." ["..pieceId.."]",link=link,id=pieceId,itemName=name}
        end
    end
    return out
end
local bagNames={"BAG_BACKPACK","BAG_BANK","BAG_SUBSCRIBER_BANK","BAG_WORN"}
function X.BeginInventoryScan()
    X.inventoryScan={index={},list={},variantIndex={},variants={},byId={},bagIndex=1,slot=0,virtual=0,last=nil}
    X.inventory=X.inventory or {};X.inventoryList=X.inventoryList or {}
end
local function readInventory(scan,bag,i,bagName)
    local link=GetItemLink and GetItemLink(bag,i,LINK_STYLE_DEFAULT)
    if not link or link=="" then return end
    local name=X.LinkName(link)
    local k=X.Normalize(name)
    local count=GetSlotStackSize and GetSlotStackSize(bag,i) or 1
    count=tonumber(count) or 1;if count<=0 then count=1 end
    local item=scan.index[k]
    if not item then item={name=name,key=k,count=0,link=link,bags={}};scan.index[k]=item;scan.list[#scan.list+1]=item end
    item.count=item.count+count;item.bags[bagName]=(item.bags[bagName] or 0)+count
    -- Exact item links distinguish different traits, qualities and enchantments.
    local variant=scan.variantIndex[link]
    if not variant then variant={name=name,key=link,link=link,count=0,bags={}};scan.variantIndex[link]=variant;scan.variants[#scan.variants+1]=variant end
    variant.count=variant.count+count;variant.bags[bagName]=(variant.bags[bagName] or 0)+count
    if GetItemLinkItemId then local ok,id=pcall(GetItemLinkItemId,link);if ok and type(id)=="number" and id>0 then scan.byId[id]=scan.byId[id]or link end end
end
function X.InventoryStep(budget)
    local scan=X.inventoryScan
    if not scan then return true end
    budget=budget or 80
    for _=1,budget do
        local name=bagNames[scan.bagIndex]
        if name then
            local bag=_G[name]
            local limit=bag and GetBagSize and GetBagSize(bag) or 0
            if scan.slot<limit then readInventory(scan,bag,scan.slot,name);scan.slot=scan.slot+1
            else scan.bagIndex=scan.bagIndex+1;scan.slot=0 end
        else
            local i=BAG_VIRTUAL and GetNextVirtualBagSlotId and GetNextVirtualBagSlotId(scan.last)
            if not i or i==scan.last or scan.virtual>=12000 then
                table.sort(scan.list,function(a,b)return a.key<b.key end)
                X.inventory=scan.index;X.inventoryList=scan.list;X.inventoryVariants=scan.variants;X.inventoryById=scan.byId;X.inventoryScan=nil
                X.inventoryRevision=(X.inventoryRevision or 0)+1
                return true
            end
            readInventory(scan,BAG_VIRTUAL,i,"BAG_VIRTUAL");scan.last=i;scan.virtual=scan.virtual+1
        end
    end
    return false
end
function X.ScanInventory()
    X.BeginInventoryScan()
    -- Explicit menu requests preserve the original synchronous behavior.
    while X.inventoryScan do X.InventoryStep(500) end
    return X.inventory
end
function X.Count(name)
    local item=(X.inventory or {})[X.Normalize(name)]; return item and item.count or 0
end
function X.AddMaterial(name,quantity,link)
    name=X.Trim(name); if name=="" then return false end
    local k=X.Normalize(name); local b=X.Build()
    b.materials[k]={name=name,quantity=math.floor(X.Clamp(quantity,1,100000)),link=link or ""}
    X.Changed();return true
end
function X.MaterialCount(goal)
    if goal.link and goal.link~="" and GetItemLinkStacks then
        local a,b,c=GetItemLinkStacks(goal.link); return (a or 0)+(b or 0)+(c or 0)
    end
    return X.Count(goal.name)
end
function X.MaterialMissing(goal) return math.max(0,goal.quantity-X.MaterialCount(goal)) end
function X.MatchesSlot(slot,goal)
    local idx=slotEnum(slot)
    if not goal or not idx or not GetItemLink or not BAG_WORN then return false end
    local link=GetItemLink(BAG_WORN,idx,LINK_STYLE_DEFAULT)
    if not link or link=="" then return false end
    if goal.id and goal.id>0 and X.LinkSetId(link)~=goal.id then return false end
    if goal.link and goal.link~="" then
        if GetItemLinkItemId and GetItemLinkItemId(link)~=GetItemLinkItemId(goal.link) then return false end
        if GetItemLinkArmorType and GetItemLinkArmorType(link)~=GetItemLinkArmorType(goal.link) then return false end
        if GetItemLinkWeaponType and GetItemLinkWeaponType(link)~=GetItemLinkWeaponType(goal.link) then return false end
    end
    if goal.name~="" and X.Normalize(X.GoalName(goal))~=X.Normalize(X.SetName(goal.id)) and X.Normalize(X.LinkName(link))~=X.Normalize(goal.name) then return false end
    if goal.trait and goal.trait~="" and GetItemLinkTraitInfo and SI_ITEMTRAITTYPE and GetString then
        local trait=GetItemLinkTraitInfo(link)
        if X.Normalize(GetString(SI_ITEMTRAITTYPE,trait))~=X.Normalize(goal.trait) then return false end
    end
    if goal.enchant and goal.enchant~="" and GetItemLinkEnchantInfo then
        local has,header,desc=GetItemLinkEnchantInfo(link)
        if not (X.Contains(header,goal.enchant) or X.Contains(desc,goal.enchant)) then return false end
    end
    return true
end
function X.Progress()
    local total,done,materials,missing=0,0,0,0
    for key,g in pairs(X.Build().slots) do total=total+1; if X.MatchesSlot(key,g) then done=done+1 end end
    for _,g in pairs(X.Build().materials) do materials=materials+1; if X.MaterialMissing(g)>0 then missing=missing+1 end end
    return done,total,materials,missing
end
function X.BonusText(id)
    if not id or id<=0 or not GetItemSetInfo or not GetItemSetBonusInfo then return "" end
    local has,_,n=GetItemSetInfo(id); if not has then return "" end
    local lines={}
    for i=1,n or 0 do local count,desc,perfect=GetItemSetBonusInfo(id,i); lines[#lines+1]=tostring(count).." Teile: "..tostring(desc or "")..(perfect and " (perfektioniert)" or "") end
    return table.concat(lines,"\n")
end
function X.BuildText()
    local b=X.Build(); local lines={b.name.." · "..(b.class or "")}
    for _,s in ipairs(X.slotDefs) do local g=b.slots[s[1]]
        if g then lines[#lines+1]=(X.MatchesSlot(s[1],g) and "[OK] " or "[ ] ")..s[2]..": "..X.GoalName(g) end
    end
    for _,g in pairs(b.materials) do lines[#lines+1]=g.name..": "..X.MaterialCount(g).."/"..g.quantity end
    return table.concat(lines,"\n")
end
function X.FindRecipes(query,limit)
    local out={}
    if not GetNumRecipeLists or not GetRecipeListInfo or not GetRecipeInfo then return out end
    for i=1,GetNumRecipeLists() do local _,n=GetRecipeListInfo(i)
        for j=1,n or 0 do local known,name=GetRecipeInfo(i,j)
            if known and name and (query=="" or X.Contains(name,query)) then
                out[#out+1]={i=i,j=j,name=X.Clean(name)}
                if #out>=(limit or 60) then return out end
            end
        end
    end
    return out
end
function X.AddRecipe(recipe,iterations)
    if not recipe or not GetRecipeInfo or not GetRecipeIngredientItemInfo then return false end
    local known,_,n=GetRecipeInfo(recipe.i,recipe.j); if not known then return false end
    iterations=math.floor(X.Clamp(iterations,1,100))
    for k=1,n do
        local name,_,quantity=GetRecipeIngredientItemInfo(recipe.i,recipe.j,k)
        local link=GetRecipeIngredientItemLink and GetRecipeIngredientItemLink(recipe.i,recipe.j,k,LINK_STYLE_DEFAULT) or ""
        if name and name~="" and quantity and quantity>0 then
            local old=X.Build().materials[X.Normalize(name)]
            X.AddMaterial(name,(old and old.quantity or 0)+quantity*iterations,link)
        end
    end
    return true
end
