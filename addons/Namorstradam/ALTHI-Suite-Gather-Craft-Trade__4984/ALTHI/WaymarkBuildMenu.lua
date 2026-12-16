-- Select personal marker artwork; this menu never shares or detects resources.
local A=ALTHarvestItems
function A:CloseWaymarkBuildMenu()
    self.waymarkBuildRequested=nil
    if self.waymarkBuildWindow then self.waymarkBuildWindow:SetHidden(true) end
    self:HideSuiteTip()
end
function A:UpdateWaymarkBuildVisibility()
    if self.waymarkBuildWindow then
        local suppressed=self.db.options.hideInMenus~=false and not self:SuiteBaseScene()
        self.waymarkBuildWindow:SetHidden(not self.waymarkBuildRequested or suppressed)
    end
end
function A:RefreshWaymarkBuildMenu()
    local w=self.waymarkBuildWindow; if not w then return end
    local style=self:WaymarkStyle()
    w.selected:SetText(self:T('WBM_SELECTED')..self:T(self.waymarkStyleKeys[style]))
    for _,card in ipairs(w.cards) do
        card.label:SetText(self:T(self.waymarkStyleKeys[card.style]))
        if card.style==style then card.label:SetColor(1,0.82,0.15,1); card:SetAlpha(1)
        else card.label:SetColor(0.85,0.85,0.8,1); card:SetAlpha(0.8) end
    end
end
function A:OpenWaymarkBuildMenu()
    if not self.waymarkBuildWindow then
        local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsWaymarkBuildMenu')
        local width=math.min(1180,math.max(480,GuiRoot:GetWidth()-40))
        w:SetDimensions(width,360); w:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
        w:SetMouseEnabled(true); w:SetMovable(true); w:SetClampedToScreen(true); self:Backdrop(w)
        local title=self:Label(w,'ZoFontWinH2'); title:SetAnchor(TOPLEFT,w,TOPLEFT,18,14)
        title:SetText(self:GoldText(self:T('WBM_TITLE')))
        local help=self:Label(w,'ZoFontGameSmall'); help:SetAnchor(TOPLEFT,w,TOPLEFT,18,54)
        help:SetDimensions(width-36,48); help:SetMaxLineCount(3); help:SetText(self:T('WBM_HELP'))
        local viewport=WINDOW_MANAGER:CreateControl(nil,w,CT_CONTROL)
        viewport:SetAnchor(TOPLEFT,w,TOPLEFT,18,104); viewport:SetDimensions(width-36,144); viewport:SetAutoRectClipChildren(true)
        local strip=WINDOW_MANAGER:CreateControl(nil,viewport,CT_CONTROL)
        strip:SetDimensions(#self.waymarkStyleOrder*112,144)
        local maxScroll=math.max(0,#self.waymarkStyleOrder*112-(width-36))
        local function scroll(value)
            w.buildScroll=math.max(0,math.min(maxScroll,value))
            strip:ClearAnchors(); strip:SetAnchor(TOPLEFT,viewport,TOPLEFT,-w.buildScroll,0)
        end
        scroll(0)
        w.viewport,w.strip=viewport,strip
        w.cards={}
        for i,style in ipairs(self.waymarkStyleOrder) do
            local card=self:MenuButton(strip,'',104,function() self:SetWaymarkStyle(style) end)
            card.style=style; card:SetHeight(142)
            card:SetAnchor(TOPLEFT,strip,TOPLEFT,(i-1)*112,0)
            local picture=WINDOW_MANAGER:CreateControl(nil,card,CT_TEXTURE)
            picture:SetAnchor(TOPLEFT,card,TOPLEFT,12,6); picture:SetDimensions(80,80)
            picture:SetTexture(self:WaymarkTexture({style=style})); picture:SetMouseEnabled(false)
            card.label=self:Label(card,'ZoFontGameSmall'); card.label:SetAnchor(TOPLEFT,card,TOPLEFT,4,90)
            card.label:SetDimensions(96,44); card.label:SetMaxLineCount(2); card.label:SetMouseEnabled(false)
            card:SetHandler('OnMouseEnter',function(c) self:ShowSuiteTip(c,TOP,self:T(self.waymarkStyleKeys[style])) end)
            card:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
            w.cards[#w.cards+1]=card
        end
        local slider=WINDOW_MANAGER:CreateControl(nil,w,CT_SLIDER)
        slider:SetAnchor(TOPLEFT,w,TOPLEFT,18,252); slider:SetDimensions(width-36,18)
        slider:SetOrientation(ORIENTATION_HORIZONTAL); slider:SetMouseEnabled(true)
        slider:SetMinMax(0,maxScroll); slider:SetValueStep(1)
        slider:SetThumbTexture('EsoUI/Art/Miscellaneous/scrollbox_elevator.dds','EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds',
            'EsoUI/Art/Miscellaneous/scrollbox_elevator.dds',24,14,0,0,1,1)
        slider:SetHandler('OnValueChanged',function(_,value) scroll(value) end)
        slider:SetValue(0); slider:SetHidden(maxScroll==0); w.scrollSlider=slider
        w.selected=self:Label(w,'ZoFontGame'); w.selected:SetAnchor(TOPLEFT,w,TOPLEFT,18,278)
        w.selected:SetDimensions(width-36,30)
        local close=self:MenuButton(w,self:T('DIARY_CLOSE'),140,function() self:CloseWaymarkBuildMenu() end)
        close:SetAnchor(BOTTOMRIGHT,w,BOTTOMRIGHT,-18,-18)
        local visible=self:MenuButton(w,self:T('WAY_VISIBLE'),280,function()
            self:SetWaymarksVisible(not self:WaymarkState().enabled)
        end); visible:SetAnchor(BOTTOMLEFT,w,BOTTOMLEFT,18,-18)
        self:CloseIcon(w):SetHandler('OnClicked',function() self:CloseWaymarkBuildMenu() end)
        if self.db.ui.buildBackgroundAlpha==nil then self.db.ui.buildBackgroundAlpha=self.db.ui.backgroundAlpha or 1 end
        w.opacity=self:OpacityControl(w,'buildBackgroundAlpha'); w.opacity:SetAnchor(TOPRIGHT,w,TOPRIGHT,-62,17)
        self.waymarkBuildWindow=w
    end
    self:RefreshWaymarkBuildMenu(); self:ApplyAppearance()
    self.waymarkBuildRequested=true; self:UpdateWaymarkBuildVisibility(); self:Front(self.waymarkBuildWindow)
    -- This is a HUD, not a scene-manager dialog. Return to camera control;
    -- the player's normal cursor binding remains available for selections.
    if self:SuiteInputAvailable() and self:SuiteBaseScene() and not self:TopDialog() and not ZO_Dialogs_IsShowingDialog() then
        self:StopSuiteMouse(false); SCENE_MANAGER:SetInUIMode(false)
    end
end
local visibility=A.UpdateWindowVisibility
function A:UpdateWindowVisibility()
    visibility(self); self:UpdateWaymarkBuildVisibility()
end
local appearance=A.ApplyAppearance
function A:ApplyAppearance()
    appearance(self)
    local w=self.waymarkBuildWindow
    if w then
        local alpha=math.max(0,math.min(1,tonumber(self.db.ui.buildBackgroundAlpha) or 1))
        w.althiBackdrop:SetCenterColor(.025,.035,.03,alpha); w.opacity:Sync(alpha)
    end
end
local style=A.SetWaymarkStyle
function A:SetWaymarkStyle(value)
    style(self,value); self:RefreshWaymarkBuildMenu()
end
local access=A.RefreshDiaryAccess
function A:RefreshDiaryAccess()
    access(self)
    if self.waymarkBuildButton and self.mainOpacity then
        self.mainOpacity:ClearAnchors(); self.mainOpacity:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-168,16)
        self.titleLabel:SetWidth(self.window:GetWidth()-328); self.subtitleLabel:SetWidth(self.window:GetWidth()-328)
    end
end
local create=A.CreateWindow
function A:CreateWindow()
    create(self)
    local b=self:Button(self.window,'|t24:24:EsoUI/Art/Inventory/inventory_tabIcon_crafting_up.dds|t',30,
        function() self:OpenWaymarkBuildMenu() end)
    b:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-128,12)
    b:SetHandler('OnMouseEnter',function(c) self:ShowSuiteTip(c,TOP,self:T('WBM_TITLE')) end)
    b:SetHandler('OnMouseExit',function() self:HideSuiteTip() end)
    self.waymarkBuildButton=b; self:RefreshDiaryAccess()
end
local command=A.Command
function A:Command(text)
    if text:match('^%s*build%s*$') then self:OpenWaymarkBuildMenu(); return end
    return command(self,text)
end
