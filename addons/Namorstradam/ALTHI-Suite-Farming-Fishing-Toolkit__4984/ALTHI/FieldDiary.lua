-- Read-only field diary over existing prospective area samples. No timer.
local A=ALTHarvestItems
local tabs={{'wood','WOODWORKING_47A0D9'},{'alchemy','ALCHEMY'},{'metal','BLACKSMITHING'},
    {'jewelry','JEWELRY'},{'cloth','CLOTHING'},{'runes','ENCHANTING'},{'special','DIARY_SPECIAL'}}
local pageSize=10
function A:DiaryMaterialMatches(item,id,profession)
    if profession=='special' then
        -- Roe remains in fishing; no processing-derived regional recommendation.
        if id==64222 then return false end
        return item.category=='style' or item.category=='traits' or item.category=='rare'
            or ITEMTYPE_JEWELRY_RAW_TRAIT and item.itemType==ITEMTYPE_JEWELRY_RAW_TRAIT or false
    end
    if profession=='alchemy' and item.itemType==ITEMTYPE_LURE then return true end
    return self:FilterCategoryMatches(item,id,profession)
end
local rawTypes={wood='WOODWORKING_RAW_MATERIAL',metal='BLACKSMITHING_RAW_MATERIAL',
    cloth='CLOTHIER_RAW_MATERIAL',jewelry='JEWELRYCRAFTING_RAW_MATERIAL'}
local groupLabels={wood='DIARY_RAW_WOOD',metal='DIARY_RAW_ORE',jewelry='DIARY_RAW_JEWELRY',
    fibres='DIARY_RAW_FIBRES',leather='DIARY_RAW_LEATHER'}
function A:DiaryRawGroup(item,id,profession)
    local suffix=rawTypes[profession]
    if not suffix or not _G['ITEMTYPE_'..suffix] or item.itemType~=_G['ITEMTYPE_'..suffix] then return end
    if profession~='cloth' then return profession end
    -- Use reviewed numeric source identities; raw fibre and hide share one native type.
    for _,source in ipairs(self.SourceData.items[id] or {}) do
        if source.kind=='fibre' then return 'fibres' end
        if source.kind=='creature' then return 'leather' end
    end
end
function A:DiaryMaterials(profession,query)
    self:AccrueTime()
    local ids,seen,groups={}, {}, {}
    for _,entry in pairs(self:FarmRateState().worlds[GetWorldName()] or {}) do
        if entry.seconds>0 then for id,count in pairs(entry.items) do if count>0 then seen[id]=true end end end
        if entry.extended and entry.extended.seconds>0 then
            for id,count in pairs(entry.extended.items) do if count>0 then seen[id]=true end end
        end
    end
    query=zo_strlower(query or '')
    for id in pairs(seen) do
        local item=self.db.catalog[id]
        if not item then
            local kind=GetItemLinkItemType(self.Link(id))
            item={name=zo_strformat('<<C:1>>',GetItemLinkName(self.Link(id))),itemType=kind,category=self:CategoryFor(id,kind)}
        end
        if item.name and item.name~='' and self:DiaryMaterialMatches(item,id,profession) then
            local suffix=rawTypes[profession]
            local raw=suffix and _G['ITEMTYPE_'..suffix] and item.itemType==_G['ITEMTYPE_'..suffix]
            local housing=self.housingProfession[id]==profession
            if not suffix or raw or housing then
                local group=self:DiaryRawGroup(item,id,profession)
                if group then
                    local row=groups[group]
                    if not row then
                        row={id='raw:'..group,name=self:T(groupLabels[group]),group=group,priority=0,ids={},searchNames={}}
                        groups[group]=row; ids[#ids+1]=row
                    end
                    row.ids[#row.ids+1]=id; row.searchNames[#row.searchNames+1]=zo_strlower(item.name)
                else ids[#ids+1]={id=id,name=item.name,priority=housing and 1 or item.itemType==ITEMTYPE_LURE and 2 or 0} end
            end
        end
    end
    local result={}
    for _,row in ipairs(ids) do
        local matches=query=='' or zo_strlower(row.name):find(query,1,true)
        if row.ids then
            table.sort(row.ids)
            for _,name in ipairs(row.searchNames) do if name:find(query,1,true) then matches=true; break end end
        end
        if matches and #self:FarmAreaSamples(row.ids or row.id,true)>0 then result[#result+1]=row end
    end
    table.sort(result,function(a,b)
        if a.priority~=b.priority then return a.priority<b.priority end
        return a.name==b.name and tostring(a.id)<tostring(b.id) or a.name<b.name
    end)
    return result
end
function A:DiarySelectProfession(profession)
    self.diaryProfession=profession; self.diaryPage=1; self.diarySelected=nil
    self:RefreshFieldDiary(true)
end
function A:RefreshFieldDiary(rebuild)
    local w=self.diaryWindow; if not w then return end
    self.diaryProfession=self.diaryProfession or 'wood'
    if rebuild or not w.materials then
        w.materials=self:DiaryMaterials(self.diaryProfession,w.search:GetText())
    end
    local maxPage=math.max(1,math.ceil(#w.materials/pageSize))
    self.diaryPage=math.max(1,math.min(self.diaryPage or 1,maxPage))
    local selected
    for _,item in ipairs(w.materials) do if item.id==self.diarySelected then selected=item; break end end
    if not selected then selected=w.materials[(self.diaryPage-1)*pageSize+1]; self.diarySelected=selected and selected.id end
    for index,row in ipairs(w.rows) do
        local item=w.materials[(self.diaryPage-1)*pageSize+index]
        row.item=item; row:SetHidden(not item)
        if item then row.label:SetText((item.id==self.diarySelected and '> ' or '')..item.name) end
    end
    if self.RefreshDiaryBookmarks then self:RefreshDiaryBookmarks(w) end
    w.page:SetText(string.format(self:T('DIARY_PAGE'),self.diaryPage,maxPage,#w.materials))
    w.previous:SetEnabled(self.diaryPage>1); w.next:SetEnabled(self.diaryPage<maxPage)
    w.itemTitle:SetText(selected and selected.name or self:T('DIARY_EMPTY'))
    w.origin:SetText(selected and (selected.ids and self:T('DIARY_GROUP_ORIGIN') or self:T('INFO_ORIGIN')..': '..self:CompactMaterialOrigin(selected.id)) or '')
    local samples=selected and self:FarmAreaSamples(selected.ids or selected.id,true) or {}
    w.pending:SetHidden(#samples>0)
    w.pending:SetText(selected and self:T('DIARY_PENDING') or self:T('DIARY_EMPTY'))
    for i,card in ipairs(w.cards) do
        local sample=samples[i]
        card:SetHidden(not sample)
        if sample then
            card.area:SetText(i..'. '..sample.name)
            card.rate:SetText(self:FarmSampleText(sample,string.format(self:T('DIARY_RATE'),sample.rate),true))
            card.detail:SetText(string.format(self:T('DIARY_SAMPLE'),sample.count,self.Time(sample.seconds),sample.gathers)..'\n'..self:FarmSampleText(sample,self:T(sample.ready and 'DIARY_READY' or 'DIARY_PROVISIONAL'),true))
        end
    end
end
function A:OpenFieldDiary()
    if not self.diaryWindow then
        local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsFieldDiary')
        w:SetDimensions(940,650); w:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
        w:SetMovable(true); w:SetMouseEnabled(true); w:SetClampedToScreen(true)
        self:CloseIcon(w)
        local grip=WINDOW_MANAGER:CreateControl(nil,w,CT_CONTROL)
        w.grip=grip
        grip:SetAnchor(TOPLEFT,w,TOPLEFT,12,8); grip:SetDimensions(850,40); grip:SetMouseEnabled(true)
        grip:SetHandler('OnMouseDown',function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then w:StartMoving() end end)
        grip:SetHandler('OnMouseUp',function() w:StopMovingOrResizing() end)
        local function label(parent,x,y,width,height,font)
            local c=self:Label(parent,font); c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y); c:SetDimensions(width,height); return c
        end
        local title=label(w,22,12,830,32,'ZoFontWinH2'); title:SetText(self:T('DIARY_TITLE')); w.title=title
        local subtitle=label(w,22,50,890,30,'ZoFontGameSmall'); subtitle:SetText(self:T('DIARY_SUBTITLE')); w.subtitle=subtitle
        w.tabs={}
        for i,spec in ipairs(tabs) do
            local tabKey=spec[1]
            local b=self:MenuButton(w,self:T(spec[2]),144,function() self:DiarySelectProfession(tabKey) end)
            b.diaryProfession=tabKey; b.diaryName=spec[2]
            b:SetAnchor(TOPLEFT,w,TOPLEFT,22+(i-1)*149,90); b:SetFont('ZoFontGameSmall'); w.tabs[i]=b
        end
        local searchLabel=label(w,22,133,278,24,'ZoFontGameSmall'); w.searchLabel=searchLabel; searchLabel:SetText(self:T('DIARY_MATERIAL_SEARCH'))
        local bg=WINDOW_MANAGER:CreateControl(nil,w,CT_BACKDROP)
        bg:SetAnchor(TOPLEFT,w,TOPLEFT,22,162); bg:SetDimensions(280,30)
        bg:SetCenterColor(0.08,0.11,0.08,1); bg:SetEdgeTexture('',1,1,1); bg:SetEdgeColor(0.5,0.4,0.2,1)
        w.searchBackdrop=bg
        w.search=WINDOW_MANAGER:CreateControl('ALTHarvestItemsDiarySearch',bg,CT_EDITBOX)
        w.search:SetAnchor(TOPLEFT,bg,TOPLEFT,6,0); w.search:SetDimensions(268,30)
        w.search:SetFont('ZoFontGame'); w.search:SetMaxInputChars(80); self:EnableEdit(w.search)
        w.search:SetHandler('OnTextChanged',function() self.diaryPage=1; self.diarySelected=nil; self:RefreshFieldDiary(true) end)
        w.search:SetHandler('OnEscape',function() self:CloseDialog(w) end)
        w.rows={}
        for i=1,pageSize do
            local row
            row=self:MenuButton(w,'',280,function() if row.item then self.diarySelected=row.item.id; self:RefreshFieldDiary(false) end end)
            row:SetAnchor(TOPLEFT,w,TOPLEFT,22,200+(i-1)*33)
            row.label=label(row,8,0,264,30,'ZoFontGameSmall'); row.label:SetMouseEnabled(false); w.rows[i]=row
        end
        w.previous=self:Button(w,'<',40,function() self.diaryPage=(self.diaryPage or 1)-1; self.diarySelected=nil; self:RefreshFieldDiary(false) end)
        w.previous:SetAnchor(TOPLEFT,w,TOPLEFT,22,542)
        w.next=self:Button(w,'>',40,function() self.diaryPage=(self.diaryPage or 1)+1; self.diarySelected=nil; self:RefreshFieldDiary(false) end)
        w.next:SetAnchor(TOPLEFT,w,TOPLEFT,262,542)
        w.page=label(w,68,542,188,30,'ZoFontGameSmall')
        w.itemTitle=label(w,330,136,580,34,'ZoFontWinH3')
        w.origin=label(w,330,174,580,24,'ZoFontGameSmall')
        local best=label(w,330,207,580,26,'ZoFontGameBold'); best:SetText(self:T('DIARY_BEST')); w.bestLabel=best
        w.pending=label(w,330,248,580,112,'ZoFontGame')
        w.pending:SetMaxLineCount(5); w.pending:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
        w.cards={}
        for i=1,3 do
            local card=WINDOW_MANAGER:CreateControl(nil,w,CT_CONTROL)
            card:SetAnchor(TOPLEFT,w,TOPLEFT,330,244+(i-1)*102); card:SetDimensions(580,94)
            card.area=label(card,0,0,580,28,'ZoFontGameBold')
            card.rate=label(card,0,30,580,27,'ZoFontGame')
            card.detail=label(card,0,61,580,26,'ZoFontGameSmall'); w.cards[i]=card
        end
        local update=self:MenuButton(w,self:T('DIARY_REFRESH'),200,function() self:RefreshFieldDiary(true) end)
        update:SetAnchor(BOTTOMRIGHT,w,BOTTOMRIGHT,-22,-18); w.update=update
        local note=label(w,22,585,665,46,'ZoFontGameSmall'); note:SetMaxLineCount(2); note:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE)
        note:SetText(self:T('DIARY_NOTE')); w.note=note
        self:StyleDiaryBook(w)
        self.diaryWindow=w
    end
    self:RefreshFieldDiary(true); self:ShowDialog(self.diaryWindow)
end
local command=A.Command
function A:Command(text)
    if text:match('^%s*diary%s*$') then self:OpenFieldDiary(); return end
    return command(self,text)
end
