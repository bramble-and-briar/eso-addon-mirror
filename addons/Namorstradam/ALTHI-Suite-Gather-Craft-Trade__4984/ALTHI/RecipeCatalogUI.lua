-- Catalogue HUD: independent movement, responsive own controls and no inventory hooks.
local A=ALTHarvestItems
local filters={'all','learned','unknown'}
local filterKeys={all='RC_ALL',learned='RC_LEARNED',unknown='RC_NOT_KNOWN'}
local function label(parent,text,font)
    local c=A:Label(parent,font or 'ZoFontGame');c:SetText(text or '');return c
end
local function place(c,parent,x,y,width,height)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);c:SetDimensions(width,height)
end
local function tip(control,link)
    if link then InitializeTooltip(ItemTooltip,control,RIGHT,8,0,LEFT);ItemTooltip:SetLink(link) end
end
function A:RecipeQualityName(row) return GetItemQualityColor(row.quality):Colorize(row.name) end
function A:RecipeDetailLines(row)
    local e=self:RecipeEstimate(row);local k=self:RecipeKnowledge(row);local lines={}
    local function add(text,small,height) lines[#lines+1]={text=text,font=small and 'ZoFontGameSmall' or 'ZoFontGame',height=height or (small and 22 or 26)} end
    add(self:RecipeQualityName(row),false,30);add(self:RecipeKnowledgeText(row),true)
    if k.state=='current' and #k.names>0 then add(string.format(self:T('RC_KNOWN_OTHER'),table.concat(k.names,', ')),true) end
    if k.unscanned>0 then add(string.format(self:T('RC_UNSCANNED'),k.unscanned),true) end
    add(string.format(self:T('RC_STATION'),self:RecipeDisplayName(GetCraftingSkillName(GetItemLinkRecipeCraftingSkillType(k.plan)))))
    if row.mode=='cooking' then
        add(self:T('RF_EFFECT')..': '..self:RecipeEffectText(row),true);lines[#lines].autoHeight=true
        local level=self:RecipeFoodLevelText(row);if level~='' then add(level,true) end
        add(self:T('RF_BATCH_COUNT')..': '..(e.quantity and tostring(e.quantity) or '—'),true)
    end
    add(string.format(self:T('RC_MATERIAL_CAPACITY'),e.materialCapacity and self.Integer(e.materialCapacity) or '—'),true)
    add(row.parentName and row.parentName~='' and row.parentName..' / '..row.categoryName or row.categoryName,true)
    add(self:T('RC_PLAN')..': '..self:RecipeDisplayName(GetItemLinkName(k.plan)),true,28)
    if row.mode=='housing' then
        for part in self:RecipePlanOrigin(row):gmatch('[^\n]+') do add(part,true);lines[#lines].autoHeight=true end
    end
    local requirements={}
    for _,r in ipairs(self:RecipeRequirementRows(row)) do requirements[#requirements+1]=(r.met and '|c8CE68C' or '|c999999')..r.text..'|r' end
    if #requirements>0 then add(table.concat(requirements,' · '),true);lines[#lines].fitLine=true end
    add('',true,10)
    for _,line in ipairs(self:RecipeCostLines(row,e)) do lines[#lines+1]=line end
    return lines
end
function A:RecipeDetailText(row)
    local text={};for _,line in ipairs(self:RecipeDetailLines(row)) do text[#text+1]=line.text or table.concat(line.cells,' · ') end
    return table.concat(text,'\n')
end
-- SetValue(0) need not emit OnValueChanged on a native slider already at zero.
function A:PositionRecipeDetail(offset)
    local w=self.recipeCatalogWindow
    w.detailOffset=math.max(0,math.min(offset or 0,w.detailMax or 0))
    w.detail:ClearAnchors();w.detail:SetAnchor(TOPLEFT,w.detailViewport,TOPLEFT,0,-w.detailOffset)
end
function A:RefreshRecipeDetail(row,reset)
    local w=self.recipeCatalogWindow;if not w then return end
    w.selected=row;if reset then w.detailOffset=0 end
    local lines=row and self:RecipeDetailLines(row) or {{text=self:T('RC_SELECT'),height=30}}
    local width=w.detailWidth;local y=0
    for i,line in ipairs(lines) do
        local r=w.detailRows[i]
        if not r then
            r=WINDOW_MANAGER:CreateControl(nil,w.detail,CT_CONTROL);r.labels={}
            for col=1,6 do r.labels[col]=label(r,'','ZoFontGameSmall');r.labels[col]:SetMouseEnabled(false) end
            r.separator=WINDOW_MANAGER:CreateControl(nil,r,CT_TEXTURE);r.separator:SetColor(.65,.65,.6,.35);r.separator:SetMouseEnabled(false)
            r:SetMouseEnabled(true)
            r:SetHandler('OnMouseWheel',function(_,d) w.detailSlider:SetValue(math.max(0,math.min((w.detailOffset or 0)-d*52,w.detailMax or 0))) end)
            w.detailRows[i]=r
        end
        local height=line.heading and 28 or line.height or 26
        place(r,w.detail,0,y,width,height);r:SetHidden(false);r.material=line.material
        r.separator:SetHidden(not line.material);place(r.separator,r,0,height-3,width,1)
        if line.cells then
            local widths=line.summary and {width*.65-4,width*.35} or {width-190,74,108}
            local x=0
            for col,c in ipairs(r.labels) do
                local text=line.cells[col];c:SetHidden(not text);c:SetScale(1)
                if text then
                    place(c,r,x,0,widths[col],23);c:SetFont('ZoFontGameSmall')
                    c:SetMaxLineCount(line.summary and col==1 and 2 or 1)
                    c:SetText(line.header and self:GoldText(text) or text)
                    c:SetHorizontalAlignment(col>1 and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
                    if line.summary and col==1 then height=math.max(height,math.min(44,c:GetTextHeight())) end
                    x=x+widths[col]+4
                else place(c,r,0,0,0,23) end
            end
            r:SetHeight(height)
            for _,c in ipairs(r.labels) do if not c:IsHidden() then c:SetHeight(height) end end
        else
            local c=r.labels[1];c:SetScale(1);place(c,r,0,0,width,height)
            c:SetMaxLineCount(line.autoHeight and 4 or line.wrap and 2 or 1)
            c:SetFont(line.heading and 'ZoFontWinH4' or line.font or 'ZoFontGameSmall')
            c:SetText(line.heading and self:GoldText(line.text) or line.text)
            if line.autoHeight or line.wrap then height=math.max(height,c:GetTextHeight());r:SetHeight(height);c:SetHeight(height) end
            if line.fitLine then
                local plain=line.text:gsub('|c%x%x%x%x%x%x',''):gsub('|r','')
                local scale=math.min(1,width/math.max(1,c:GetStringWidth(plain)))
                c:SetScale(scale);c:SetDimensions(width/scale,height/scale)
            end
            c:SetHorizontalAlignment(TEXT_ALIGN_LEFT);c:SetHidden(false)
            for col=2,6 do r.labels[col]:SetHidden(true) end
        end
        y=y+height
    end
    for i=#lines+1,#w.detailRows do w.detailRows[i]:SetHidden(true) end
    w.detailContentHeight=y
    w.detail:SetHeight(math.max(y,w.detailViewHeight));w.detailMax=math.max(0,y-w.detailViewHeight)
    w.detailSlider:SetMinMax(0,math.max(1,w.detailMax));w.detailSlider:SetHidden(w.detailMax==0)
    self:PositionRecipeDetail(math.min(w.detailOffset or 0,w.detailMax))
    w.detailSlider:SetValue(w.detailOffset)
    w.planButton:SetEnabled(row~=nil);w.resultButton:SetEnabled(row~=nil)
    self:UpdateRecipeSelectionFrame()
end
-- Decorative only: one selected-row underline joins a responsive detail frame.
function A:UpdateRecipeSelectionFrame()
    local w=self.recipeCatalogWindow;if not w or not w.detailX then return end
    if not w.selectionEdges then
        w.selectionEdges={}
        for i=1,6 do
            local edge=WINDOW_MANAGER:CreateControl(nil,w.body,CT_TEXTURE)
            edge:SetColor(.8,.82,.8,.65);edge:SetMouseEnabled(false)
            w.selectionEdges[i]=edge
        end
    end
    local edges=w.selectionEdges
    for _,edge in ipairs(edges) do edge:SetHidden(not w.selected) end
    if not w.selected then return end
    local left,top=w.detailX-10,w.detailTop-8
    local right= w.detailX+w.detailWidth+8
    local bottom=w.detailTop+math.min(w.detailViewHeight,w.detailContentHeight or 0)+8
    place(edges[1],w,left,top,right-left,1)
    place(edges[2],w,right,top,1,bottom-top)
    place(edges[3],w,left,bottom,right-left+1,1)
    place(edges[4],w,left,top,1,bottom-top)
    local selectedIndex
    for i,b in ipairs(w.rows) do
        if not b:IsHidden() and b.entry and b.entry.id==w.selected.id then selectedIndex=i;break end
    end
    edges[5]:SetHidden(not selectedIndex);edges[6]:SetHidden(true)
    if selectedIndex then
        local y=w.detailTop+(selectedIndex-1)*(w.rowStride or 58)+(w.rowHeight or 54)
        place(edges[5],w,w.itemX,y,left-w.itemX+1,1)
        -- A low selected row may be below a short detail panel: join its edge
        -- through the column gutter without drawing across any detail text.
        if y>bottom then edges[6]:SetHidden(false);place(edges[6],w,left,bottom,1,y-bottom+1) end
    end
end
function A:ScrollRecipeCatalog(category,delta)
    local key=category and 'recipeCategoryOffset' or 'recipeOffset'
    self[key]=math.max(0,(self[key] or 0)+delta);ClearTooltip(ItemTooltip);self:HideSuiteTip();self:RefreshRecipeCatalog()
end
function A:CopyRecipeName(row)
    if not row then return end
    if not self.recipeCopyWindow then
        local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsCopyRecipeName');self.recipeCopyWindow=w
        w:SetDimensions(660,170);w:SetAnchor(CENTER,GuiRoot,CENTER,0,0);w:SetMouseEnabled(true);self:Backdrop(w)
        local title=label(w,self:T('RC_COPY_NAME'),'ZoFontWinH3');place(title,w,20,12,580,32)
        local help=label(w,self:T('RC_COPY_HELP'),'ZoFontGameSmall');place(help,w,20,54,620,26)
        w.edit=WINDOW_MANAGER:CreateControl(nil,w,CT_EDITBOX);place(w.edit,w,20,92,620,32)
        w.edit:SetFont('ZoFontGame');w.edit:SetMaxInputChars(512);self:EnableEdit(w.edit);w.edit:SetSelectAllOnFocus(true)
        w.edit:SetHandler('OnEscape',function() self:CloseDialog(w) end)
        w:SetHandler('OnHide',function() w.edit:LoseFocus() end);self:CloseIcon(w)
    end
    local w=self.recipeCopyWindow;w.edit:SetText(self:RecipeDisplayName(row.name));self:ShowDialog(w);w.edit:TakeFocus();w.edit:SelectAll()
end
function A:CreateRecipeCatalogRow(index)
    local w=self.recipeCatalogWindow
    local b=self:MenuButton(w.body,'',180,function(c) self:RecipeCatalogOptions().category=c.key;self.recipeOffset=0;self:RefreshRecipeCatalog() end)
    b:SetFont('ZoFontGameSmall')
    b:SetHandler('OnMouseWheel',function(_,d) self:ScrollRecipeCatalog(true,-d) end);w.categories[index]=b
    local r=self:Button(w.body,'',350,function(c,button)
        if (not button or button==MOUSE_BUTTON_INDEX_LEFT) and c.entry then self:RecipeCatalogOptions().selected=c.entry.id;self:RefreshRecipeCatalog() end
    end)
    r:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT,true)
    r:SetHandler('OnMouseUp',function(c,button,inside)
        if inside and button==MOUSE_BUTTON_INDEX_RIGHT and c.entry then
            local row=c.entry;ClearMenu();AddCustomMenuItem(self:T('RC_COPY_NAME'),function() self:CopyRecipeName(row) end);ShowMenu(c)
        end
    end)
    r.icon=WINDOW_MANAGER:CreateControl(nil,r,CT_TEXTURE);r.icon:SetDimensions(38,38);r.icon:SetAnchor(LEFT,r,LEFT,0,0);r.icon:SetMouseEnabled(false)
    r.name=label(r);r.name:SetMouseEnabled(false);r.status=label(r,'','ZoFontGameSmall');r.status:SetMouseEnabled(false)
    r.knowledge=label(r,'','ZoFontGameSmall');r.knowledge:SetMouseEnabled(false)
    r:SetHandler('OnMouseWheel',function(_,d) self:ScrollRecipeCatalog(false,-d) end);w.rows[index]=r
end
function A:LayoutRecipeCatalog()
    local w=self.recipeCatalogWindow;if not w or w.layouting then return end
    if self:RecipeCatalogOptions().minimized then return end
    w.layouting=true
    local width,height=w:GetWidth(),w:GetHeight()
    local widths=self:RecipeColumnWidths(width)
    local cat,list=widths[1],widths[2]
    local itemX=cat+32;local detailX=itemX+list+22;local detailWidth=widths[3]
    w.columnWidths=widths
    local cooking=self:RecipeCatalogOptions().mode=='cooking'
    local stride,rowHeight=cooking and 74 or 58,cooking and 70 or 54
    local top,bottom=cooking and 222 or 182,height-102;local count=math.max(3,math.min(20,math.floor((bottom-top)/stride)))
    w.rowStride,w.rowHeight=stride,rowHeight
    w.itemX=itemX;w.detailX=detailX;w.detailTop=top
    w.rowCount=count;w.categoryCount=count;w.detailWidth=detailWidth;w.detailViewHeight=bottom-top-40
    while #w.rows<count do self:CreateRecipeCatalogRow(#w.rows+1) end
    place(w.title,w,20,12,width-270,34);place(w.housing,w,20,56,170,30);place(w.cooking,w,200,56,180,30)
    place(w.filter,w,390,56,math.max(200,width-570),30);place(w.refresh,w,width-160,56,140,30)
    place(w.priceMode,w,20,98,math.min(440,width*.45),30);place(w.searchLabel,w,20,140,100,30);place(w.searchBG,w,125,140,width-145,30)
    w.effect:SetHidden(not cooking);w.effectReset:SetHidden(not cooking);w.effectSort:SetHidden(not cooking)
    if not cooking then self:CloseRecipeEffectPanel() end
    place(w.effect,w,20,182,width-396,30);place(w.effectReset,w,width-368,182,100,30);place(w.effectSort,w,width-260,182,240,30)
    for i,b in ipairs(w.categories) do b:SetHidden(i>count);place(b,w,20,top+(i-1)*58,cat,50) end
    for i,r in ipairs(w.rows) do
        r:SetHidden(i>count);place(r,w,itemX,top+(i-1)*stride,list,rowHeight)
        place(r.name,r,46,0,list-48,27);place(r.status,r,46,cooking and 27 or 28,list-48,cooking and 20 or 23)
        place(r.knowledge,r,46,47,list-48,20);r.knowledge:SetHidden(not cooking)
    end
    place(w.categoryPrev,w,20,bottom+2,28,30);place(w.categoryPage,w,50,bottom+2,cat-60,30);place(w.categoryNext,w,20+cat-28,bottom+2,28,30)
    place(w.prev,w,itemX,bottom+2,28,30);place(w.page,w,itemX+30,bottom+2,list-60,30);place(w.next,w,itemX+list-28,bottom+2,28,30)
    place(w.detailViewport,w,detailX,top,detailWidth,w.detailViewHeight);w.detail:SetWidth(detailWidth);place(w.detailSlider,w,width-26,top,14,w.detailViewHeight)
    local half=(detailWidth-8)/2
    place(w.planButton,w,detailX,bottom-32,half,30);place(w.resultButton,w,detailX+half+8,bottom-32,half,30)
    place(w.status,w,20,height-60,width-40,48)
    for i,divider in ipairs(w.columnDividers) do
        place(divider,w,i==1 and itemX-15 or detailX-21,top,18,bottom-top)
        divider.line:SetHeight(bottom-top)
    end
    w.layouting=nil
end
function A:RefreshRecipeCatalog()
    local w=self.recipeCatalogWindow;if not w or not w.ready then return end
    local o=self:RecipeCatalogOptions();local minimized=o.minimized
    if not w.detailWidth then o.minimized=false end
    self:LayoutRecipeCatalog();o.minimized=minimized
    local state=self:RecipeCatalogState();local o=self:RecipeCatalogOptions()
    w.housing:SetText(self:T('RC_HOUSING'));w.cooking:SetText(self:T('RC_COOKING'))
    w.housing:SetNormalFontColor(o.mode=='housing' and .55 or .85,o.mode=='housing' and 1 or .85,.55,1)
    w.cooking:SetNormalFontColor(o.mode=='cooking' and .55 or .85,o.mode=='cooking' and 1 or .85,.55,1)
    w.filter:SetText(self:T('RC_FILTER')..': '..self:T(filterKeys[o.filter]));w.priceMode:SetText(self:T(o.priceMode=='own' and 'RC_PRICE_OWN' or 'RC_PRICE_MARKET'))
    w.effect:SetText(self:RecipeEffectTitle())
    w.effectReset:SetText(self:T('RF_RESET_SHORT'))
    w.effectSort:SetText(self:T(o.foodSort=='maximum' and 'RF_SORT_MAXIMUM' or 'RF_SORT_NAME'))
    local groups={{key='all',name=self:T('RC_ALL')}};for _,g in ipairs(state.categories) do groups[#groups+1]=g end
    local n=w.categoryCount;self.recipeCategoryOffset=math.max(0,math.min(self.recipeCategoryOffset or 0,math.max(0,#groups-n)))
    for i,b in ipairs(w.categories) do
        local g=i<=n and groups[self.recipeCategoryOffset+i];b:SetHidden(not g)
        if g then b:SetText(g.name);b.key=g.key;b.fullName=g.parent and g.parent~='' and g.parent..' / '..g.name or g.name
            local selected=o.category==g.key
            b:SetNormalFontColor(1,1,1,1);b:SetText(selected and self:GoldText(g.name) or g.name)
            local red,green,blue=1,1,1
            if selected then red,green,blue=GetItemQualityColor(ITEM_DISPLAY_QUALITY_LEGENDARY or ITEM_QUALITY_LEGENDARY or 5):UnpackRGB() end
            for _,line in ipairs(b.menuLines) do line:SetColor(red,green,blue,.65) end
        end
    end
    w.categoryPage:SetText((self.recipeCategoryOffset+1)..'–'..math.min(#groups,self.recipeCategoryOffset+n)..' / '..#groups)
    w.categoryPrev:SetEnabled(self.recipeCategoryOffset>0);w.categoryNext:SetEnabled(self.recipeCategoryOffset+n<#groups)
    local rows=self:RecipeCatalogRows();n=w.rowCount;self.recipeOffset=math.max(0,math.min(self.recipeOffset or 0,math.max(0,#rows-n)))
    local selected;for _,row in ipairs(rows) do if row.id==o.selected then selected=row;break end end
    if not selected then selected=rows[self.recipeOffset+1];o.selected=selected and selected.id end
    for i,b in ipairs(w.rows) do
        local row=i<=n and rows[self.recipeOffset+i];b.entry=row;b:SetHidden(not row)
        if row then b.icon:SetTexture(row.icon);b.name:SetText(self:RecipeQualityName(row));b.name:SetFont(row.id==o.selected and 'ZoFontGameBold' or 'ZoFontGame')
            if row.mode=='cooking' then
                local level=self:RecipeFoodLevelText(row)
                b.status:SetText((level~='' and level..' · ' or '')..self:RecipeEffectText(row))
                b.knowledge:SetText(self:RecipeKnowledgeText(row))
            else b.status:SetText(self:RecipeKnowledgeText(row)) end
        end
    end
    w.page:SetText(string.format(self:T('RC_RANGE'),#rows>0 and self.recipeOffset+1 or 0,math.min(#rows,self.recipeOffset+n),#rows))
    w.prev:SetEnabled(self.recipeOffset>0);w.next:SetEnabled(self.recipeOffset+n<#rows)
    w.status:SetText(state.loading and self:T('RC_LOADING') or state.error and self:T(state.error) or #rows==0 and self:T('RC_EMPTY') or self:T('RC_COMPACT_HELP'))
    self:RefreshRecipeDetail(selected,w.selected~=selected)
    self:RefreshRecipeEffectPanel()
end
function A:SetRecipeCatalogMinimized(minimized)
    local w=self.recipeCatalogWindow;if not w then return end
    local o=self:RecipeCatalogOptions()
    self:EndRecipeColumnDrag();self:CloseRecipeEffectPanel()
    if minimized and not w.collapsed then self:SaveRecipeCatalogGeometry() end
    local x,y=w:GetLeft(),w:GetTop();w.layouting=true
    o.minimized=minimized;w.collapsed=minimized
    w.search:LoseFocus();ClearTooltip(ItemTooltip)
    w.body:SetHidden(minimized);w.minimize:SetText(minimized and 'v' or '^')
    local maxW,maxH=GuiRoot:GetWidth()-24,GuiRoot:GetHeight()-24
    w:SetDimensionConstraints(minimized and 400 or math.min(980,maxW),minimized and 56 or math.min(560,maxH),maxW,maxH)
    w:SetResizeHandleSize(minimized and 0 or 10)
    local width=minimized and math.min(640,maxW) or math.max(math.min(980,maxW),math.min(o.width or 1440,maxW))
    w:ClearAnchors();w:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    w:SetDimensions(width,minimized and 56 or math.max(math.min(560,maxH),math.min(o.height or 820,maxH)))
    place(w.title,w,20,12,width-270,34);w.layouting=nil
    if not minimized then self:RefreshRecipeCatalog() end
end
local appearance=A.ApplyAppearance
function A:ApplyAppearance()
    appearance(self)
    local w=self.recipeCatalogWindow
    if w and w.althiBackdrop and w.opacity then
        local alpha=math.max(0,math.min(1,tonumber(self.db.ui.recipeBackgroundAlpha) or 1))
        w.althiBackdrop:SetCenterColor(.025,.035,.03,alpha);w.opacity:Sync(alpha)
    end
end
function A:SaveRecipeCatalogGeometry()
    local w=self.recipeCatalogWindow;if not w then return end
    local o=self:RecipeCatalogOptions();if not o.minimized then o.width,o.height=w:GetWidth(),w:GetHeight() end;o.x,o.y=w:GetLeft(),w:GetTop()
end
function A:CloseRecipeCatalog()
    self.recipeCatalogRequested=nil;self:CloseRecipeEffectPanel();self:EndRecipeColumnDrag();self:StopSuiteMouse(false);local w=self.recipeCatalogWindow;if w then w.search:LoseFocus();w:SetHidden(true) end
    ClearTooltip(ItemTooltip);self:HideSuiteTip()
end
function A:SuspendRecipeCatalogInput()
    self.recipeCatalogCursorPending=nil
    self:CloseRecipeEffectPanel();self:EndRecipeColumnDrag()
    local w=self.recipeCatalogWindow
    if w then
        w:StopMovingOrResizing();w.search:LoseFocus();w:SetHidden(true)
    end
    ClearTooltip(ItemTooltip);self:HideSuiteTip()
end
function A:UpdateRecipeCatalogVisibility()
    local w=self.recipeCatalogWindow;if not w then return end
    local allowed=not self.suiteInputSuspended and (self:SuiteBaseScene() or GetCraftingInteractionType()~=CRAFTING_TYPE_INVALID)
    w:SetHidden(not self.recipeCatalogRequested or not allowed)
end
function A:OpenRecipeCatalog()
    if not self.recipeCatalogWindow then
        local o=self:RecipeCatalogOptions();local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsRecipeCatalog');self.recipeCatalogWindow=w
        local maxW,maxH=GuiRoot:GetWidth()-24,GuiRoot:GetHeight()-24
        w:SetDimensions(math.max(math.min(980,maxW),math.min(o.width or 1440,maxW)),math.max(math.min(560,maxH),math.min(o.height or 820,maxH)))
        if o.x and o.y then w:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,o.x,o.y) else w:SetAnchor(CENTER,GuiRoot,CENTER,0,0) end
        w:SetMouseEnabled(true);w:SetMovable(true);w:SetClampedToScreen(true)
        w:SetDimensionConstraints(math.min(980,maxW),math.min(560,maxH),maxW,maxH);w:SetResizeHandleSize(10);self:Backdrop(w,true)
        w.title=label(w,self:GoldText(self:T('RC_TITLE')),'ZoFontWinH2');self:CloseIcon(w):SetHandler('OnClicked',function() self:CloseRecipeCatalog() end)
        w.body=WINDOW_MANAGER:CreateControl(nil,w,CT_CONTROL);w.body:SetAnchorFill(w)
        w.columnDividers={}
        for i=1,2 do
            local index=i
            local d=WINDOW_MANAGER:CreateControl(nil,w.body,CT_CONTROL);d:SetMouseEnabled(true)
            d.line=WINDOW_MANAGER:CreateControl(nil,d,CT_TEXTURE);d.line:SetColor(.65,.65,.6,.35)
            d.line:SetAnchor(TOPLEFT,d,TOPLEFT,8,0);d.line:SetWidth(1);d.line:SetMouseEnabled(false)
            d.arrow=label(d,'↔','ZoFontGameSmall');d.arrow:SetDimensions(18,24);d.arrow:SetAnchor(TOPLEFT,d,TOPLEFT,0,0);d.arrow:SetMouseEnabled(false)
            d:SetHandler('OnMouseDown',function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then self:StartRecipeColumnDrag(index) end end)
            d:SetHandler('OnMouseUp',function() self:EndRecipeColumnDrag() end)
            d:SetHandler('OnMouseEnter',function() self:SetRecipeColumnCursor(true) end)
            d:SetHandler('OnMouseExit',function() if not self.recipeColumnDrag then self:SetRecipeColumnCursor(false) end end)
            d:SetHandler('OnHide',function() self:EndRecipeColumnDrag() end)
            w.columnDividers[i]=d
        end
        w.minimize=self:Button(w,'^',30,function() self:SetRecipeCatalogMinimized(not self:RecipeCatalogOptions().minimized) end)
        w.minimize:SetAnchor(TOPRIGHT,w,TOPRIGHT,-56,12)
        if self.db.ui.recipeBackgroundAlpha==nil then self.db.ui.recipeBackgroundAlpha=self.db.ui.backgroundAlpha or 1 end
        w.opacity=self:OpacityControl(w,'recipeBackgroundAlpha');w.opacity:SetAnchor(TOPRIGHT,w,TOPRIGHT,-94,17)
        w.opacity.slider:SetHandler('OnMouseEnter',nil);w.opacity.slider:SetHandler('OnMouseExit',nil)

        w.housing=self:MenuButton(w.body,self:T('RC_HOUSING'),170,function() self:SetRecipeCatalogMode('housing') end);w.cooking=self:MenuButton(w.body,self:T('RC_COOKING'),180,function() self:SetRecipeCatalogMode('cooking') end)
        w.filter=self:MenuButton(w.body,'',240,function()
            local opts=self:RecipeCatalogOptions();local i=1;for n,f in ipairs(filters) do if f==opts.filter then i=n;break end end
            opts.filter=filters[i%#filters+1];self.recipeOffset=0;self:RefreshRecipeCatalog()
        end)
        w.priceMode=self:MenuButton(w.body,'',400,function()
            local opts=self:RecipeCatalogOptions();opts.priceMode=opts.priceMode=='own' and 'market' or 'own';self:RefreshRecipeCatalog()
        end)
        w.effect=self:MenuButton(w.body,'',400,function(control) self:ShowRecipeEffectMenu(control) end)
        w.effectSort=self:MenuButton(w.body,'',240,function() self:ToggleRecipeMaximumSort() end)
        w.effectReset=self:MenuButton(w.body,'',100,function() self:CloseRecipeEffectPanel();self:ResetRecipeEffects(true) end)
        w.refresh=self:MenuButton(w.body,self:T('RC_REFRESH'),140,function() self:RefreshPrices();self:InvalidateRecipeCatalog();self:BuildRecipeCatalog(true);self:RefreshRecipeCatalog() end)
        w.searchLabel=label(w.body,self:T('SEARCH'));w.searchBG=WINDOW_MANAGER:CreateControl(nil,w.body,CT_BACKDROP)
        w.searchBG:SetCenterColor(.08,.11,.08,1);w.searchBG:SetEdgeTexture('',1,1,1);w.searchBG:SetEdgeColor(.8,.82,.8,.65)
        w.search=WINDOW_MANAGER:CreateControlFromVirtual('ALTHarvestItemsRecipeCatalogSearch',w.searchBG,'ZO_DefaultEdit');w.search:SetAnchor(TOPLEFT,w.searchBG,TOPLEFT,8,2);w.search:SetAnchor(BOTTOMRIGHT,w.searchBG,BOTTOMRIGHT,-8,-2)
        w.search:SetFont('ZoFontGame');w.search:SetMaxInputChars(80);w.search:SetText(o.query or '')
        w.search:SetHandler('OnTextChanged',function(c) self:RecipeCatalogOptions().query=c:GetText();self.recipeOffset=0;self:RefreshRecipeCatalog() end)
        w.search:SetHandler('OnFocusGained',function() self:CloseRecipeEffectPanel();self:StopSuiteMouse(false) end)
        -- Cursor visibility belongs to ESO and the player's normal cursor key.
        w.search:SetHandler('OnEscape',function(c) c:LoseFocus() end)
        w.categories={};w.rows={};w.detailRows={}
        w.categoryPrev=self:Button(w.body,'<',28,function() self:ScrollRecipeCatalog(true,-w.categoryCount) end);w.categoryNext=self:Button(w.body,'>',28,function() self:ScrollRecipeCatalog(true,w.categoryCount) end);w.categoryPage=label(w.body,'','ZoFontGameSmall')
        w.prev=self:Button(w.body,'<',28,function() self:ScrollRecipeCatalog(false,-w.rowCount) end);w.next=self:Button(w.body,'>',28,function() self:ScrollRecipeCatalog(false,w.rowCount) end);w.page=label(w.body,'','ZoFontGameSmall')
        w.detailViewport=WINDOW_MANAGER:CreateControl(nil,w.body,CT_CONTROL);w.detailViewport:SetAutoRectClipChildren(true);w.detailViewport:SetMouseEnabled(true);w.detail=WINDOW_MANAGER:CreateControl(nil,w.detailViewport,CT_CONTROL)
        w.detailSlider=WINDOW_MANAGER:CreateControl(nil,w.body,CT_SLIDER);w.detailSlider:SetOrientation(ORIENTATION_VERTICAL);w.detailSlider:SetMouseEnabled(true);w.detailSlider:SetValueStep(12)
        w.detailSlider:SetThumbTexture('EsoUI/Art/Miscellaneous/scrollbox_elevator.dds','EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds','EsoUI/Art/Miscellaneous/scrollbox_elevator.dds',14,30,0,0,1,1)
        w.detailSlider:SetHandler('OnValueChanged',function(_,v) self:PositionRecipeDetail(v) end)
        w.detailViewport:SetHandler('OnMouseWheel',function(_,d) w.detailSlider:SetValue(math.max(0,math.min((w.detailOffset or 0)-d*52,w.detailMax or 0))) end)
        w.planButton=self:MenuButton(w.body,self:T('RC_PLAN'),150,function(c) tip(c,w.selected and self:RecipeKnowledge(w.selected).plan) end)
        w.resultButton=self:MenuButton(w.body,self:T('RC_RESULT'),150,function(c) tip(c,w.selected and w.selected.link) end)
        for _,b in ipairs({w.planButton,w.resultButton}) do b:SetHandler('OnMouseExit',function() ClearTooltip(ItemTooltip) end) end
        w.status=label(w.body,'','ZoFontGameSmall');w.status:SetMaxLineCount(2);w.status:SetMouseEnabled(false)
        w:SetHandler('OnHide',function() self.recipeCatalogHiding=true;self:StopSuiteMouse(false);self:CloseRecipeEffectPanel();self:EndRecipeColumnDrag();w.search:LoseFocus();ClearTooltip(ItemTooltip);self:HideSuiteTip();self.recipeCatalogHiding=nil end)
        w:SetHandler('OnMoveStop',function() self:SaveRecipeCatalogGeometry() end)
        w:SetHandler('OnResizeStop',function() self:SaveRecipeCatalogGeometry();self:RefreshRecipeCatalog() end)
        local resized=function() if w.ready and not w.layouting then self:RefreshRecipeCatalog() end end
        w:SetHandler('OnRectWidthChanged',resized);w:SetHandler('OnRectHeightChanged',resized);w.ready=true
    end
    self:CloseAllDialogs()
    if not self:SuiteBaseScene() and GetCraftingInteractionType()==CRAFTING_TYPE_INVALID then SCENE_MANAGER:ShowBaseScene() end
    self:SetRecipeCatalogMinimized(self:RecipeCatalogOptions().minimized==true)
    self:ApplyAppearance()
    self.recipeCatalogRequested=true;self:BuildRecipeCatalog();self:RefreshRecipeCatalog();self:UpdateRecipeCatalogVisibility()
    if not self.recipeCatalogWindow:IsHidden() then self:Front(self.recipeCatalogWindow) end
    self.recipeCatalogWindow.search:LoseFocus()
    -- Do not enter HUDUI or arm movement polling just to show a read-only HUD.
    self:StopSuiteMouse(false)
end
local close=A.CloseDialog
function A:CloseDialog(w) if w==self.recipeCatalogWindow then self:CloseRecipeCatalog();return true end;return close(self,w) end
local visibility=A.UpdateWindowVisibility
function A:UpdateWindowVisibility() visibility(self);self:UpdateRecipeCatalogVisibility() end
local groups=A.SettingsGroups
function A:SettingsGroups()
    local list=groups(self);for _,g in ipairs(list) do if g.id=='general' then table.insert(g.controls,6,{type='button',name=self:T('RC_TITLE'),width='full',tooltip=self:T('RC_ACCESS'),func=function() self:OpenRecipeCatalog() end}) end end;return list
end
local access=A.RefreshDiaryAccess
function A:RefreshDiaryAccess()
    access(self);if self.recipeCatalogButton then
        self.mainOpacity:ClearAnchors();self.mainOpacity:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-204,16)
        self.titleLabel:SetWidth(math.max(80,self.window:GetWidth()-364));self.subtitleLabel:SetWidth(math.max(80,self.window:GetWidth()-364)) end
end
local create=A.CreateWindow
function A:CreateWindow()
    create(self);self.recipeCatalogButton=self:Button(self.window,'|t24:24:EsoUI/Art/Crafting/provisioner_indexIcon_furnishings_up.dds|t',30,function() self:OpenRecipeCatalog() end)
    self.recipeCatalogButton:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-164,12)
    self:RefreshDiaryAccess()
end
local command=A.Command
function A:Command(text)
    if text:match('^%s*recipes%s*$') or text:match('^%s*furniture%s*$') then self:OpenRecipeCatalog();return end
    return command(self,text)
end

