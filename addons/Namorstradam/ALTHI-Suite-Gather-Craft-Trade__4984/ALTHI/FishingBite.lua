-- Indirect bite cue: one selected bait disappears during an active cast.
-- Observation only; never casts, reels, injects input or changes ESO settings.
local A=ALTHarvestItems
function A:StopBiteNotice()
    EVENT_MANAGER:UnregisterForUpdate('ALTHarvestItemsBiteDelay')
    EVENT_MANAGER:UnregisterForUpdate('ALTHarvestItemsBiteFade')
    self.biteDue=nil; self.biteShown=nil
    if self.biteWindow then self.biteWindow:SetHidden(true) end
end
function A:BiteNoticeAllowed()
    return self.db.options.fishingBiteNotice~=false and GetInteractionType()==INTERACTION_FISH
        and self:FilletViewAllowed(false) and not self.menuSuppressed
        and not (IsUnitInCombat and IsUnitInCombat('player'))
        and not (self.transferUntil and self.Now()<self.transferUntil)
end
function A:ShowBiteNotice()
    if not self:BiteNoticeAllowed() then return end
    if not self.biteWindow then
        local w=WINDOW_MANAGER:CreateTopLevelWindow('ALTHarvestItemsBiteNotice')
        local width=math.min(760,(GuiRoot:GetWidth() or 1920)-40)
        w:SetDimensions(width,150); w:SetAnchor(CENTER,GuiRoot,TOPLEFT,(GuiRoot:GetWidth() or 1920)/2,(GuiRoot:GetHeight() or 1080)/3)
        w:SetMouseEnabled(false); w:SetKeyboardEnabled(false); w:SetDrawTier(DT_HIGH)
        w.icon=WINDOW_MANAGER:CreateControl(nil,w,CT_TEXTURE)
        w.icon:SetDimensions(84,84); w.icon:SetAnchor(TOP,w,TOP,0,0)
        w.icon:SetTexture('ALTHI/art/fishing_hook.dds'); w.icon:SetMouseEnabled(false)
        w.text=self:Label(w,'ZoFontWinH1'); w.text:SetAnchor(TOPLEFT,w,TOPLEFT,0,90)
        w.text:SetDimensions(width,60); w.text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        w.text:SetMaxLineCount(2); w.text:SetMouseEnabled(false)
        self.biteWindow=w
    end
    local w=self.biteWindow
    w.text:SetText(self:GoldText(self:T('FISH_BITE_NOW')))
    w:SetHidden(false); w:SetAlpha(1); self.biteShown=true
    if self.db.options.fishingBiteSound~=false and PlaySound and SOUNDS and SOUNDS.MENU_BAR_CLICK then PlaySound(SOUNDS.MENU_BAR_CLICK) end
    local started=self.Now()
    EVENT_MANAGER:RegisterForUpdate('ALTHarvestItemsBiteFade',40,function()
        local age=self.Now()-started
        if age>=3 or not self:BiteNoticeAllowed() then self:StopBiteNotice(); return end
        w:SetAlpha(math.min(1,(3-age)/0.5))
    end)
end
function A:SetBiteOption(key,value)
    self.db.options[key]=value==true
    if key=='fishingBiteNotice' and not value then self:StopBiteNotice() end
    if self.mainSettings then self:RefreshMainSettings() end
end
local sample=A.SampleBait
function A:SampleBait(active)
    local before=self.baitSnapshot
    sample(self,active)
    local after=self.baitSnapshot
    if not active or self.biteNotified or not self:BiteNoticeAllowed() or not before or not after
        or before.index~=after.index or before.stock-after.stock~=1 then return end
    self.biteNotified=true; self.biteDue=true
    EVENT_MANAGER:RegisterForUpdate('ALTHarvestItemsBiteDelay',250,function()
        EVENT_MANAGER:UnregisterForUpdate('ALTHarvestItemsBiteDelay'); self.biteDue=nil
        self:ShowBiteNotice()
    end)
end
local poll=A.PollInteraction
function A:PollInteraction()
    local active=GetInteractionType()==INTERACTION_FISH
    if active and not self.fishingActive then self.biteNotified=nil end
    if not active and (self.biteDue or self.biteShown) then self:StopBiteNotice() end
    poll(self)
end
local initialize=A.Initialize
function A:Initialize()
    initialize(self)
    EVENT_MANAGER:RegisterForEvent('ALTHarvestItemsBiteLifecycle',EVENT_PLAYER_DEACTIVATED,function() self:StopBiteNotice(); self.biteNotified=nil end)
end
local refresh=A.RefreshMainSettings
function A:RefreshMainSettings()
    refresh(self)
    local w=self.mainSettings
    if w.biteNotice then
        w.biteNotice:SetText(self:T('FISH_BITE_SETTING')..': '..self:T(self.db.options.fishingBiteNotice~=false and 'ON' or 'OFF'))
        w.biteSound:SetText(self:T('FISH_BITE_SOUND')..': '..self:T(self.db.options.fishingBiteSound~=false and 'ON' or 'OFF'))
    end
end
