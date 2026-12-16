-- Independent mouse-only filter window, deliberately not a modal ESO TopLevel.
-- No edit focus, action layers or keyboard capture.
local A=ALTHarvestItems
local maximum={'health','magicka','stamina'}
local recovery={'healthRegen','magickaRegen','staminaRegen'}
local special={'fishing','experience','alliance','vampire','werewolf','unknown'}
local function place(c,parent,x,y,width,height)
    c:ClearAnchors();c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y);c:SetDimensions(width,height)
end
function A:RefreshRecipeEffectPanel()
    local w=self.recipeCatalogWindow;if not w or not w.body then return end
    local options=self:RecipeCatalogOptions()
    local open=self.recipeEffectPanelOpen and options.mode=='cooking' and not options.minimized and not w:IsHidden()
    if not open then self:CloseRecipeEffectPanel();return end
    local p=w.effectPanel
    if not p then
        p=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsRecipeEffects');w.effectPanel=p
        p:SetHidden(true);p:SetMouseEnabled(true);p:SetMovable(true);p:SetClampedToScreen(true)
        p:SetDrawTier(DT_HIGH)
        self:Backdrop(p):SetCenterColor(.025,.035,.03,1)
        p.title=self:Label(p,'ZoFontWinH3');p.title:SetMouseEnabled(false)
        p.drag=WINDOW_MANAGER:CreateControl(nil,p,CT_CONTROL);p.drag:SetMouseEnabled(true)
        p.drag:SetHandler('OnMouseDown',function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then p:StartMoving() end end)
        p.drag:SetHandler('OnMouseUp',function() p:StopMovingOrResizing();self:SaveRecipeEffectPosition() end)
        p:SetHandler('OnMoveStop',function() self:SaveRecipeEffectPosition() end)
        p.close=self:Button(p,'X',30,function() self:CloseRecipeEffectPanel() end)
        p.close:SetFont('ZoFontWinH3')
        p:SetHandler('OnHide',function() p:StopMovingOrResizing() end)
        p.headings={};p.checks={}
        for i=1,3 do p.headings[i]=self:Label(p,'ZoFontGameSmall');p.headings[i]:SetMouseEnabled(false) end
        for _,group in ipairs({maximum,recovery,special}) do for _,id in ipairs(group) do
            local key=id;local b=self:Button(p,'',220,function() self:ToggleRecipeEffect(key) end)
            b.mark=WINDOW_MANAGER:CreateControl(nil,b,CT_TEXTURE);b.mark:SetMouseEnabled(false)
            b.mark:SetDimensions(18,18);b.mark:SetAnchor(LEFT,b,LEFT,0,0)
            b.caption=self:Label(b,'ZoFontGameSmall');b.caption:SetMouseEnabled(false)
            b.caption:SetAnchor(LEFT,b,LEFT,25,0);b.caption:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
            p.checks[key]=b
        end end
        p.note=self:Label(p,'ZoFontGameSmall');p.note:SetMouseEnabled(false)
        p.reset=self:Button(p,'',160,function() self:ResetRecipeEffects() end)
        p.done=self:Button(p,'',160,function() self:CloseRecipeEffectPanel() end)
    end
    local width=math.min(520,GuiRoot:GetWidth()-32)
    local height=350
    p:SetDimensions(width,height)
    if p:IsHidden() then
        local x,y=options.effectWindowX,options.effectWindowY
        if type(x)~='number' or x~=x or math.abs(x)==math.huge then x=(GuiRoot:GetWidth()-width)/2 end
        if type(y)~='number' or y~=y or math.abs(y)==math.huge then y=(GuiRoot:GetHeight()-height)/2 end
        x=math.max(0,math.min(x,GuiRoot:GetWidth()-width));y=math.max(0,math.min(y,GuiRoot:GetHeight()-height))
        p:ClearAnchors();p:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    end
    place(p.title,p,16,8,width-72,30);p.title:SetText(self:GoldText(self:T('RF_WINDOW_TITLE')))
    place(p.drag,p,12,4,width-60,36);place(p.close,p,width-44,8,30,28)
    local selected=self:RecipeSelectedEffects()
    p.headings[1]:SetText(self:GoldText(self:T('RF_MAX_GROUP')))
    p.headings[2]:SetText(self:GoldText(self:T('RF_RECOVERY_GROUP')))
    p.headings[3]:SetText(self:GoldText(self:T('RF_SPECIAL_GROUP')))
    place(p.headings[1],p,16,70,width/2-32,24);place(p.headings[2],p,width/2+8,70,width/2-24,24)
    place(p.headings[3],p,16,180,width-32,24)
    local function layout(key,x,y,size,resource)
        local b=p.checks[key];place(b,p,x,y,size,24)
        b.mark:SetTexture(selected[key] and 'EsoUI/Art/Buttons/checkbox_checked.dds' or 'EsoUI/Art/Buttons/checkbox_unchecked.dds')
        local text=resource and self:T('RF_RESOURCE_'..resource:upper()) or self:RecipeEffectChoiceLabel(key)
        b.caption:SetText(selected[key] and self:GoldText(text) or text);b.caption:SetDimensions(size-30,24)
    end
    for i,key in ipairs(maximum) do layout(key,16,96+(i-1)*26,width/2-32,key) end
    for i,key in ipairs(recovery) do layout(key,width/2+8,96+(i-1)*26,width/2-24,maximum[i]) end
    for i,key in ipairs(special) do layout(key,16+((i-1)%2)*((width-32)/2),206+math.floor((i-1)/2)*26,(width-32)/2-8) end
    p.note:SetText(self:T('RF_ALL_REQUIRED'));p.note:SetMaxLineCount(2);place(p.note,p,16,40,width-32,28)
    p.reset:SetText(self:T('RF_RESET'));place(p.reset,p,16,304,170,30)
    p.done:SetText(self:T('RF_DONE'));place(p.done,p,194,304,100,30)
    self:Front(p)
end
function A:CloseRecipeEffectPanel()
    self.recipeEffectPanelOpen=false
    local w=self.recipeCatalogWindow
    if w and w.effectPanel then w.effectPanel:SetHidden(true) end
end
function A:SaveRecipeEffectPosition()
    local w=self.recipeCatalogWindow;local p=w and w.effectPanel;if not p then return end
    local x,y=p:GetLeft(),p:GetTop()
    local options=self:RecipeCatalogOptions();options.effectWindowX=x;options.effectWindowY=y
    -- Store and anchor against the screen, never the movable catalogue.
    p:ClearAnchors();p:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
end
