-- Havoc BigPack: safe bulk selection at the keyboard universal deconstructor.
-- Never calls any deconstruction API or dismisses ESO confirmation dialogs.
local A, EM, WM = "HavocBigPack", EVENT_MANAGER, WINDOW_MANAGER
local cfg, panel, scene, window, status, activeBatch
local quality = {
    {"grau", ITEM_DISPLAY_QUALITY_TRASH, "Grau", "Gray", "A0A0A0"},
    {"weiss", ITEM_DISPLAY_QUALITY_NORMAL, "Weiß", "White", "FFFFFF"},
    {"gruen", ITEM_DISPLAY_QUALITY_MAGIC, "Grün", "Green", "2DC54D"},
    {"blau", ITEM_DISPLAY_QUALITY_ARCANE, "Blau", "Blue", "529CFF"},
    {"lila", ITEM_DISPLAY_QUALITY_ARTIFACT, "Lila", "Purple", "BA6AFF"},
}
local buttons, researchButton = {}
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function say(de,en)
    local msg=tr(de,en)
    if status then status:SetText(msg) end
    d("|cE8BF62Havoc|r: "..msg)
end
local function available()
    return scene and scene:GetState()==SCENE_SHOWN and not IsInGamepadPreferredMode()
        and panel and not ZO_CraftingUtils_IsPerformingCraftProcess()
end
local function allowed(q)
    -- Explicit whitelist excludes legendary, mythic and future unknown qualities.
    if q==nil or q==ITEM_DISPLAY_QUALITY_LEGENDARY or q==ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE then return false end
    for _,v in ipairs(quality) do
        if q==v[2] then return cfg[v[1]]==true end
    end
    return false
end
local function snapshot(bag,slot)
    if bag~=BAG_BACKPACK or type(slot)~="number" or slot<0 then return end
    if not HavocBigPack.InventoryIsProtected or HavocBigPack.InventoryIsProtected(bag,slot)
        or IsItemPlayerLocked(bag,slot) or IsItemInArmory(bag,slot) then return nil,"schutz" end
    local q=GetItemDisplayQuality(bag,slot)
    if not allowed(q) or GetItemFunctionalQuality(bag,slot)==ITEM_FUNCTIONAL_QUALITY_LEGENDARY then return nil,"farbe" end
    if cfg.research~=false and GetItemTraitInformation(bag,slot)==ITEM_TRAIT_INFORMATION_CAN_BE_RESEARCHED then return nil,"analyse" end
    if not ZO_UniversalDeconstructionPanel_Shared.IsDeconstructableBagItem(bag,slot,panel:GetSavedCraftingTypeFilters())
        or not ZO_UniversalDeconstructionPanel_Shared.DoesItemPassFilter(bag,slot,panel:GetFilterType()) then return nil,"eso" end
    local link=GetItemLink(bag,slot,LINK_STYLE_DEFAULT)
    local id=GetItemUniqueId(bag,slot)
    local uid=id and Id64ToString(id)
    local count=GetSlotStackSize(bag,slot)
    if not link or link=="" or not uid or uid=="" or uid=="0" then return nil,"id" end
    if type(count)~="number" or count<1 then return nil,"stapel" end
    -- Native ESO reports 0 for individually slotted, non-virtual items; they count as one.
    -- Do not normalize multi-item stacks because that would hide a real quantity mismatch.
    local nativeCount=panel.inventory:GetStackCount(bag,slot)
    if type(nativeCount)~="number" or (nativeCount~=count and not (nativeCount==0 and count==1)) then return nil,"stapel" end
    return {bag=bag,slot=slot,uid=uid,link=link,count=count,q=q}
end
local function safeSnapshot(bag,slot)
    local ok,result,reason=pcall(snapshot,bag,slot)
    if ok then return result,reason end
    return nil,"api"
end
local function same(a,b)
    return a and b and a.uid==b.uid and a.link==b.link and a.count==b.count and a.q==b.q
end
local function clearBatch()
    if activeBatch then
        activeBatch=nil
        panel:ClearSelections()
    end
end
local function abort()
    clearBatch()
    say("Sicherheitsstopp: Auswahl geändert. Bitte neu auswählen.","Safety stop: selection changed. Please select again.")
end
local function verifyBatch()
    if not activeBatch or not available() then return false end
    local n=panel.extractionSlot:GetNumItems()
    if n<1 or n>MAX_ITEM_SLOTS_PER_DECONSTRUCTION then return false end
    local seen,total={},0
    for i=1,n do
        local bag,slot=panel.extractionSlot:GetItemBagAndSlot(i)
        local old=activeBatch[slot]
        local fresh=snapshot(bag,slot)
        if seen[slot] or not same(old,fresh) then return false end
        seen[slot]=true
        total=total+fresh.count
    end
    return total<=MAX_ITERATIONS_PER_DECONSTRUCTION
end
local function guard()
    if not activeBatch then return false end
    local ok,valid=pcall(verifyBatch)
    if not ok or not valid then abort();return true end
    return false
end
local function selectSafe()
    if not available() then
        say("Öffne die Lumpensammlerin und warte, bis sie bereit ist.","Open the universal deconstructor and wait until ready.")
        return
    end
    if panel:HasSelections() then
        say("Bitte zuerst die vorhandene Auswahl zurücksetzen.","Please clear the existing selection first.")
        return
    end
    local enabled=false
    for _,v in ipairs(quality) do if cfg[v[1]]==true then enabled=true;break end end
    if not enabled then
        say("Bitte zuerst mindestens eine Farbe anklicken: [x] = zerlegen.","Choose at least one quality: [x] = deconstruct.")
        return
    end
    -- Copy candidates before slotting: native slot changes refresh the visible list.
    panel.inventory:PerformFullRefresh()
    local candidates,seen={},{}
    local examined,apiErrors=0,0
    local reasons={}
    for _,entry in ipairs(ZO_ScrollList_GetDataList(panel.inventory.list)) do
        local v=entry.data
        if v and v.bagId==BAG_BACKPACK and not seen[v.slotIndex] then
            examined=examined+1
            local item,reason=safeSnapshot(v.bagId,v.slotIndex)
            if reason=="api" then apiErrors=apiErrors+1 end
            if reason then reasons[reason]=(reasons[reason] or 0)+1 end
            if item then candidates[#candidates+1]=item;seen[item.slot]=true end
        end
    end
    local batch,n,total={},0,0
    activeBatch=batch
    for _,item in ipairs(candidates) do
        if n>=MAX_ITEM_SLOTS_PER_DECONSTRUCTION or total>=MAX_ITERATIONS_PER_DECONSTRUCTION then break end
        if total+item.count<=MAX_ITERATIONS_PER_DECONSTRUCTION and same(item,safeSnapshot(item.bag,item.slot)) then
            batch[item.slot]=item
            panel:AddItemToCraft(item.bag,item.slot)
            if panel:IsSlotted(item.bag,item.slot) then n=n+1;total=total+item.count
            else batch[item.slot]=nil end
        end
    end
    if n==0 then
        activeBatch=nil
        if apiErrors>0 then
            say(string.format("Sicherheitsstopp: %d von %d Gegenständen konnten nicht geprüft werden.",apiErrors,examined),string.format("Safety stop: %d of %d items could not be checked.",apiErrors,examined))
        else
            local detail={}
            for _,key in ipairs({"schutz","farbe","analyse","eso","id","stapel"}) do
                if reasons[key] then detail[#detail+1]=key..": "..reasons[key] end
            end
            say(string.format("%d geprüft; keine passend (%s).",examined,table.concat(detail,", ")),
                string.format("%d checked; none match (%s).",examined,table.concat(detail,", ")))
        end
        return
    end
    if guard() then return end
    say(string.format("%d Gegenstände ausgewählt. Jetzt ESO-Zerlegen bestätigen.",total),
        string.format("%d items selected. Now confirm ESO Deconstruct.",total))
end
local function refreshButtons()
    for i,v in ipairs(quality) do
        if buttons[i] then buttons[i]:SetText((cfg[v[1]] and "[x] " or "[ ] ").."|c"..v[5]..tr(v[3],v[4]).."|r") end
    end
    if researchButton then researchButton:SetText((cfg.research~=false and "[x] " or "[ ] ")..tr("Analyse schützen","Protect research")) end
end
local function toggle(key)
    if not available() then return end
    clearBatch()
    if key=="research" then cfg.research=cfg.research==false else cfg[key]=not cfg[key] end
    refreshButtons()
end
local function makeControl(kind,parent,x,y,w,h)
    local c=WM:CreateControl(nil,parent,kind)
    c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    return c
end
local function label(x,y,w,h,str)
    local c=makeControl(CT_LABEL,window,x,y,w,h)
    c:SetFont("ZoFontGameSmall");c:SetColor(.91,.73,.36,1)
    c:SetHorizontalAlignment(TEXT_ALIGN_CENTER);c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    c:SetText(str)
    return c
end
local function button(x,y,w,h,str,fn)
    local c=WM:CreateControlFromVirtual("HavocBigPackDeconstructButton"..x.."_"..y,window,"ZO_DefaultButton")
    c:SetAnchor(TOPLEFT,window,TOPLEFT,x,y)
    c:SetDimensions(w,h);c:SetText(str);c:SetHandler("OnClicked",fn)
    return c
end
local function setup()
    if panel then return end
    local root=UNIVERSAL_DECONSTRUCTION
    scene=UNIVERSAL_DECONSTRUCTION_KEYBOARD_SCENE
    if not root or not root.deconstructionPanel or not scene then return end
    panel=root.deconstructionPanel
    if not panel.ExtractAll or not panel.ExtractPartialStack or not panel.extractionSlot or not panel.inventory then panel=nil;return end
    -- Per-instance pre-hooks only while our batch is active. Manual ESO actions are untouched.
    -- The final native extract methods are called after the native confirmation dialog.
    ZO_PreHook(panel,"ExtractAll",guard)
    ZO_PreHook(panel,"ExtractPartialStack",guard)
    panel.extractionSlot:RegisterCallback("ItemsChanged",function()
        if activeBatch and not panel:HasSelections() then activeBatch=nil end
    end)
    window=WM:CreateControl(nil,panel.control,CT_BACKDROP)
    window:SetDimensions(520,151)
    window:SetAnchor(BOTTOM,panel.slotContainer,TOP,0,-12)
    window:SetCenterColor(.095,.018,.024,.95)
    window:SetEdgeTexture("",1,1,1,0);window:SetEdgeColor(.91,.73,.36,1)
    label(5,3,510,22,tr("HAVOC – Sicheres Zerlegen","HAVOC – Safe deconstruction"))
    for i,v in ipairs(quality) do
        local key=v[1]
        buttons[i]=button(5+(i-1)*102,29,100,28,"",function()toggle(key)end)
    end
    researchButton=button(5,62,220,28,"",function()toggle("research")end)
    label(228,62,286,28,tr("Gold / mythisch / gesperrt: geschützt","Gold / mythic / locked: protected"))
    button(5,95,250,28,tr("Passende auswählen","Select matching"),selectSafe)
    button(260,95,254,28,tr("Auswahl zurücksetzen","Clear selection"),function()
        if available() then activeBatch=nil;panel:ClearSelections() end
    end)
    status=label(5,124,510,22,tr("Qualitäten wählen. Nur Rucksack.","Choose qualities. Backpack only."))
    refreshButtons()
    scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_HIDING or state==SCENE_HIDDEN then clearBatch() end
    end)
end
EM:RegisterForEvent(A.."Deconstruct",EVENT_ADD_ON_LOADED,function(_,name)
    if name~=A then return end
    EM:UnregisterForEvent(A.."Deconstruct",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Deconstruct",
        {grau=false,weiss=false,gruen=false,blau=false,lila=false,research=true})
    setup()
    SLASH_COMMANDS["/havoczerlegen"]=function(arg)
        setup()
        if arg=="auswahl" then selectSafe();return end
        if arg=="analyse" then toggle("research");return end
        for _,v in ipairs(quality) do
            if arg==v[1] then toggle(v[1]);return end
        end
        say("Bei der Lumpensammlerin: Qualitäten wählen und Passende auswählen.","At the universal deconstructor: choose qualities and select matching.")
    end
end)

