-- A separate settings window. Browsing selection and scroll positions stay intact.
local G=ESODungeonGuide
local U=G.ui
local wm=WINDOW_MANAGER

function G:CreateSettingsWindow()
    if self.settingsWindow then return end
    local win=wm:CreateTopLevelWindow("ESODungeonGuideSettings")
    self.settingsWindow=win
    win:SetDimensions(620,790)
    local pos=self.saved.settingsWindow
    if pos.x and pos.y then win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,pos.x,pos.y)
    else win:SetAnchor(CENTER,GuiRoot,CENTER,0,0) end
    win:SetHandler("OnMoveStop",function() pos.x,pos.y=win:GetLeft(),win:GetTop() end)
    win:SetClampedToScreen(true);win:SetMovable(true);win:SetMouseEnabled(true)
    local bg=wm:CreateControl(nil,win,CT_BACKDROP);bg:SetAnchorFill()
    bg:SetCenterColor(.035,.043,.055,1);bg:SetEdgeTexture("",1,1,2)
    win.bg=bg
    local drag=wm:CreateControl(nil,win,CT_CONTROL)
    drag:SetAnchor(TOPLEFT,win,TOPLEFT,0,0);drag:SetDimensions(560,58)
    drag:SetMouseEnabled(true)
    drag:SetHandler("OnMouseDown",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then win:StartMoving() end end)
    drag:SetHandler("OnMouseUp",function() win:StopMovingOrResizing() end)
    self.settingsLabels={}
    local function caption(text,x,y,w,font)
        local c=U.label(win,text,x,y,w,font or "ZoFontGame")
        c:SetMouseEnabled(false);self.settingsLabels[#self.settingsLabels+1]=c;return c
    end
    caption("SETTINGS",24,18,450,"ZoFontWinH2")
    caption("Choose your guide's appearance and optional features.",24,64,572)
    caption("THEME UI",24,108,572,"ZoFontGameBold")
    self.settingsActions={}
    local function action(key,text,x,y,w,fn)
        local b=U.button(win,text,x,y,w,fn);b:SetHeight(36)
        b.settingKey=key;self.settingsActions[#self.settingsActions+1]=b;return b
    end
    action("close","X",566,14,32,function() self:ToggleSettings() end)
    action("Original","Original",24,140,180,function() self:SetUITheme("Original") end)
    action("Blizz","Blizz",216,140,180,function() self:SetUITheme("Blizz") end)
    action("accent","Accent color",24,188,180,function() self:ChooseTheme() end)
    action("gold","Restore gold",216,188,180,function() self:ApplyTheme(.78,.66,.44);self:RenderSettings() end)
    caption("OPTIONAL FEATURES",24,244,572,"ZoFontGameBold")
    action("cards","",24,278,572,function() self.saved.autoCards=not self.saved.autoCards;self:RenderCard();self:RenderSettings() end)
    action("draft","",24,326,572,function() self.saved.autoGroupDraft=not self.saved.autoGroupDraft;self:RenderSettings() end)
    caption("Drafts include Tank, Healer and DPS jobs. They appear before combat; press Enter to send.",24,374,572)
    action("preview","Preview encounter card",24,436,258,function() self:PreviewCard() end)
    action("smaller","Smaller guide",24,484,180,function() self:SetScale(-.1) end)
    action("larger","Larger guide",216,484,180,function() self:SetScale(.1) end)
    self.settingsSizeNote=caption("Blizz uses a fixed size to preserve its artwork.",24,490,572)
    action("hud","",24,540,572,function()
        self.saved.hudAlerts.enabled=not self.saved.hudAlerts.enabled;self:Scan(false);self:RenderSettings()
    end)
    action("hud-preview","Test HUD alert",24,588,180,function()
        self.hudTestInterrupt=not self.hudTestInterrupt
        self:PreviewHUDAlert(false,self.hudTestInterrupt and "INTERRUPT" or "BLOCK")
    end)
    action("hud-move","Move HUD alert",216,588,180,function() self:PreviewHUDAlert(true) end)
    caption("HUD alerts clear automatically. Verified casts only; coverage is limited. Position and choices persist after reload and relog.",24,638,572,"ZoFontGameSmall")
    action("done","Back to guide",208,732,204,function() self:ToggleSettings() end)
    win:SetHidden(true)
end

function G:RenderSettings()
    self:CreateSettingsWindow()
    local open=self.settingsOpen==true and not self.cardInteraction
    self.settingsWindow:SetHidden(not open)
    if not open then return end
    if self.hudPreview then self.settingsWindow:SetHidden(true);return end
    self.window:SetHidden(true);self.shareButton:SetHidden(true)
    local styled=self.saved.theme.ui=="Blizz"
    local color=styled and {.88,.67,.28} or self.saved.theme.accent
    self.settingsWindow.bg:SetEdgeColor(color[1],color[2],color[3],1)
    self.settingsWindow:SetScale(math.min(1,(GuiRoot:GetWidth()-40)/620,(GuiRoot:GetHeight()-40)/790))
    self.settingsSizeNote:SetHidden(not styled)
    self.settingsFocus={}
    for _,b in ipairs(self.settingsActions) do
        local key=b.settingKey
        b:SetHidden(styled and (key=="smaller" or key=="larger" or key=="accent" or key=="gold"))
        b.selected=key==self.saved.theme.ui
        local text=key=="cards" and ("Encounter cards: "..(self.saved.autoCards and "On" or "Off"))
            or key=="hud" and ("Boss HUD alerts: "..(self.saved.hudAlerts.enabled and "On" or "Off"))
            or key=="draft" and ("Auto-prepare group draft: "..(self.saved.autoGroupDraft and "On" or "Off")) or b.caption:GetText()
        U.fit(b.caption,text,U.width(b)-20)
        b.caption:ClearAnchors();b.caption:SetAnchor(TOPLEFT,b,TOPLEFT,10,(36-U.height(b.caption))/2)
        b.caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        b.art:SetHidden(true)
        b.bg:SetCenterColor(b.selected and .18 or .065,b.selected and .16 or .077,b.selected and .12 or .095,1)
        b.bg:SetEdgeColor(b.selected and color[1] or .22,b.selected and color[2] or .25,b.selected and color[3] or .29,1)
        b.caption:SetColor(.95,.93,.88,1)
        if not b:IsHidden() then self.settingsFocus[#self.settingsFocus+1]=b end
    end
    for _,c in ipairs(self.settingsLabels) do c:SetColor(.93,.91,.86,1) end
    self.settingsIndex=math.max(1,math.min(self.settingsIndex or 1,#self.settingsFocus))
    if self.navigationFocus then self.settingsFocus[self.settingsIndex].bg:SetEdgeColor(1,1,1,1) end
end

function G:ToggleSettings()
    if not self.settingsOpen then
        self.settingsOpen=true;self.settingsIndex=1;self.search:LoseFocus();self:RenderSettings()
    else
        self.hudPreview=nil;self.hudPositioning=false;self:RenderHUDAlert()
        self.settingsOpen=false;self.settingsWindow:SetHidden(true);self.window:SetHidden(false);self:Render(true)
    end
end

local render=G.Render
function G:Render(keepScroll)
    if self.settingsOpen then self:RenderSettings();return end
    if self.settingsWindow then self.settingsWindow:SetHidden(true) end
    render(self,keepScroll)
end
local back=G.Back
function G:Back() if self.settingsOpen then self:ToggleSettings() else back(self) end end
local close=G.Close
function G:Close()
    if self.settingsWindow then self.settingsWindow:SetHidden(true) end
    close(self)
end
local highlight=G.Highlight
function G:Highlight()
    highlight(self)
    if self.RenderHUDAlert then self:RenderHUDAlert() end
    if self.settingsOpen then self:RenderSettings() end
end
local navigate=G.Navigate
function G:Navigate(action)
    if not self.settingsOpen or not self.scene:IsShowing() then return navigate(self,action) end
    if action=="back" then self:ToggleSettings();return end
    self.navigationFocus=true
    if action=="up" or action=="left" then self.settingsIndex=(self.settingsIndex or 1)-1
    elseif action=="down" or action=="right" then self.settingsIndex=(self.settingsIndex or 1)+1
    elseif action=="activate" then
        local b=self.settingsFocus[self.settingsIndex or 1];if b then b.action() end;return
    end
    self:RenderSettings()
end
