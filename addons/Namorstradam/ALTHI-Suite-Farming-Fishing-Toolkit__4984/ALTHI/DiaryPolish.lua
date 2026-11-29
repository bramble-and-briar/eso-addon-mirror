-- Private presentation/access polish. No measurements or user bindings changed.
local A=ALTHarvestItems
local colors={{0.43,0.37,0.24},{0.32,0.42,0.28},{0.42,0.34,0.28},
    {0.44,0.37,0.27},{0.45,0.29,0.25},{0.28,0.36,0.43},{0.40,0.30,0.43}}
function A:RefreshDiaryBookmarks(w)
    for i,tab in ipairs(w.tabs) do
        if tab.bookmarkIcon then
            local active=self.diaryProfession==tab.diaryProfession
            local color=colors[i]
            tab:SetText('')
            tab:SetWidth(active and 62 or 48)
            tab.paper:SetCenterColor(color[1]+(active and 0.1 or 0),color[2]+(active and 0.1 or 0),color[3]+(active and 0.1 or 0),1)
            tab.bookmarkIcon:SetColor(0.96,0.90,0.74,active and 1 or 0.8)
        end
    end
end
local style=A.StyleDiaryBook
function A:StyleDiaryBook(w)
    style(self,w)
    -- Label style color is independent of the native font face/size.
    for _,label in ipairs({w.title,w.itemTitle,w.bestLabel}) do label:SetStyleColor(0,0,0,0) end
    for _,card in ipairs(w.cards) do card.area:SetStyleColor(0,0,0,0) end
    w.subtitle:SetFont('ZoFontGame')
    for _,row in ipairs(w.rows) do row.label:SetFont('ZoFontGame') end
    local x=w.diaryPageRight+w.diaryPageWidth+8
    local top=w.diaryPageTop+56
    w:SetWidth(math.max(1024,x+84))
    w.book:ClearAnchors(); w.book:SetAnchor(TOPLEFT,w,TOPLEFT,0,0); w.book:SetDimensions(1024,1024)
    w:SetScale(math.min(0.9,((GuiRoot:GetWidth() or 1920)-48)/w:GetWidth(),((GuiRoot:GetHeight() or 1080)-48)/1024))
    for i,tab in ipairs(w.tabs) do
        tab:ClearAnchors(); tab:SetAnchor(TOPLEFT,w,TOPLEFT,x,top+(i-1)*62); tab:SetDimensions(48,54)
        tab.paper=WINDOW_MANAGER:CreateControl(nil,tab,CT_BACKDROP)
        tab.paper:SetAnchorFill(tab); tab.paper:SetEdgeTexture('',1,1,1)
        tab.paper:SetEdgeColor(0.21,0.14,0.07,1); tab.paper:SetDrawLevel(-1); tab.paper:SetMouseEnabled(false)
        tab.bookmarkIcon=WINDOW_MANAGER:CreateControl(nil,tab,CT_TEXTURE)
        tab.bookmarkIcon:SetAnchor(CENTER,tab,CENTER,0,0); tab.bookmarkIcon:SetDimensions(32,32); tab.bookmarkIcon:SetMouseEnabled(false)
        for _,spec in ipairs(self.professionSpecs) do
            if spec[1]==tab.diaryProfession then tab.bookmarkIcon:SetTexture('EsoUI/Art/'..spec[3]); break end
        end
        if tab.diaryProfession=='special' then
            tab.bookmarkIcon:SetTexture('EsoUI/Art/Icons/quest_book_001.dds')
        end
        for _,line in ipairs(tab.menuLines) do line:SetHidden(true) end
        tab:SetHandler('OnMouseEnter',function(control) self:ShowSuiteTip(control,LEFT,self:T(control.diaryName)) end)
        tab:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
    end
    w.search:SetHandler('OnEscape',function(control) control:LoseFocus(); self:CloseDialog(w) end)
    w:SetHandler('OnHide',function()
        w.search:LoseFocus(); w:StopMovingOrResizing(); self:HideSuiteTip(); self:RefreshDialogActionLayer()
    end)
    self:RefreshDiaryBookmarks(w)
end
local open=A.OpenFieldDiary
function A:OpenFieldDiary()
    open(self)
    -- Native scene transitions may have displaced our inherited close-action layer.
    -- Re-arm only while opening; do not assign Escape or poll input.
    if self.dialogActionLayer and RemoveActionLayerByName then
        RemoveActionLayerByName('ALTHarvestItemsDialogs'); self.dialogActionLayer=nil
    end
    self:RefreshDialogActionLayer()
end
function A:RefreshDiaryAccess()
    if not self.diaryButton then return end
    self.diaryButton:ClearAnchors(); self.diaryButton:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-92,12)
    if self.mainOpacity then
        self.mainOpacity:ClearAnchors(); self.mainOpacity:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-132,16)
        self.titleLabel:SetWidth(self.window:GetWidth()-292)
        self.subtitleLabel:SetWidth(self.window:GetWidth()-292)
    end
end
local create=A.CreateWindow
function A:CreateWindow()
    create(self)
    self.diaryButton=self:Button(self.window,'|t24:24:EsoUI/Art/Icons/quest_book_001.dds|t',30,function() self:OpenFieldDiary() end)
    self.diaryButton:SetHandler('OnMouseEnter',function(control) self:ShowSuiteTip(control,TOP,self:T('DIARY_TITLE')) end)
    self.diaryButton:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
    self:RefreshDiaryAccess()
end
local refresh=A.Refresh
function A:Refresh()
    refresh(self); self:RefreshDiaryAccess()
end
