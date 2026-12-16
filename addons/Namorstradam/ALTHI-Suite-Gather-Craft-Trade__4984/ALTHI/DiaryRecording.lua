-- Presentation only: derive round duration from actual credited zone-time deltas.
local A=ALTHarvestItems
local function duration(seconds)
    seconds=math.floor(seconds or 0)
    return string.format('%02d:%02d:%02d',math.floor(seconds/3600),math.floor(seconds/60)%60,seconds%60)
end
function A:DiaryRecordingText(compact)
    local key=compact and 'DIARY_RECORD_COMPACT' or 'FARM_HEADER'
    if self.diaryIdlePaused then key=compact and 'DIARY_RECORD_AUTO_SHORT' or 'DIARY_RECORD_AUTO_PAUSED'
    elseif not self.farmRateCursor then key=compact and 'PAUSE' or 'DIARY_RECORD_PAUSED' end
    return self:T(key)..' · '..duration(self.diaryRecordingSeconds)
end
local clockText=A.SessionClockText
function A:SessionClockText()
    if self.window and self.window:GetWidth()<620 and self:FarmRateState().enabled then
        return string.format(self:T('SESSION_TWO_CLOCKS_NARROW'),self.Time(self:SessionTotalSeconds()),self.Time(self.db.session.elapsed))
    end
    return clockText(self)
end
function A:RefreshDiaryRecording()
    if not self.db or not self.window or not self.sessionClocks then return end
    if self.diaryRecordingHud then self.diaryRecordingHud:SetHidden(true) end
    if not self.diaryRecordingLabel then
        self.diaryRecordingLabel=self:Label(self.window,'ZoFontGameSmall')
        self.diaryRecordingLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    end
    local label=self.diaryRecordingLabel
    local activity=self.db.ui.activity
    local visible=self:FarmRateState().enabled and (activity=='resources' or activity=='fishing')
    label:SetHidden(not visible)
    local available=self.window:GetWidth()-36
    local right=visible and math.min(290,math.floor(available*0.46)) or 0
    self.sessionClocks:SetWidth(available-(visible and right+8 or 0))
    if visible then self.sessionClocks:SetText(self:SessionClockText()) end
    label:ClearAnchors(); label:SetAnchor(TOPRIGHT,self.window,TOPRIGHT,-18,110)
    label:SetDimensions(math.max(1,right),27)
    if visible then
        local running=self.farmRateCursor and not self.diaryIdlePaused
        label:SetText(self:DiaryRecordingText(self.window:GetWidth()<620))
        label:SetColor(running and 0.65 or 0.9,running and 0.85 or 0.65,0.4,1)
    end
end
local accrue=A.AccrueTime
function A:AccrueTime()
    local cursor=self.farmRateCursor
    local entry=cursor and ((self:FarmRateState().worlds[cursor.world] or {})[cursor.zone])
    local before=entry and entry.seconds or 0
    accrue(self)
    if cursor then
        entry=(self:FarmRateState().worlds[cursor.world] or {})[cursor.zone]
        self.diaryRecordingSeconds=(self.diaryRecordingSeconds or 0)+math.max(0,(entry and entry.seconds or 0)-before)
    end
    self:RefreshDiaryRecording()
end
local mode=A.SetNormalFarmMode
function A:SetNormalFarmMode(enabled)
    local was=self:FarmRateState().enabled
    mode(self,enabled)
    if enabled and not was then self.diaryRecordingSeconds=0 end
    self:RefreshDiaryRecording()
end
local bookmarks=A.RefreshDiaryBookmarks
function A:RefreshDiaryBookmarks(w)
    bookmarks(self,w)
    for _,tab in ipairs(w.tabs) do
        if tab.caption then
            local expanded=self.diaryProfession==tab.diaryProfession or tab.hovered
            tab:SetWidth(expanded and 190 or 48); tab.caption:SetHidden(not expanded)
        end
    end
end
local style=A.StyleDiaryBook
function A:StyleDiaryBook(w)
    style(self,w)
    w.itemTitle:SetWidth(w.diaryPageWidth-170)
    w.closeWord:ClearAnchors(); w.closeWord:SetWidth(110)
    w.closeWord:SetAnchor(RIGHT,w.closeIcon,LEFT,-6,0)
    w.closeWord:SetNormalFontColor(0.19,0.13,0.07,1)
    local x=w.diaryPageRight+w.diaryPageWidth+8
    w:SetWidth(math.max(1024,x+200))
    w:SetScale(math.min(0.9,((GuiRoot:GetWidth() or 1920)-48)/w:GetWidth(),((GuiRoot:GetHeight() or 1080)-48)/1024))
    for _,tab in ipairs(w.tabs) do
        tab.bookmarkIcon:ClearAnchors(); tab.bookmarkIcon:SetAnchor(LEFT,tab,LEFT,8,0)
        tab.caption=self:Label(tab,'ZoFontGameSmall'); tab.caption:SetAnchor(LEFT,tab,LEFT,46,0)
        tab.caption:SetDimensions(140,48); tab.caption:SetText(self:T(tab.diaryName)); tab.caption:SetMouseEnabled(false)
        tab.caption:SetDrawLayer(DL_OVERLAY); tab.caption:SetDrawLevel(12)
        tab:SetHandler('OnMouseEnter',function() tab.hovered=true; self:RefreshDiaryBookmarks(w) end)
        tab:SetHandler('OnMouseExit',function() tab.hovered=nil; self:RefreshDiaryBookmarks(w) end)
    end
    self:RefreshDiaryBookmarks(w)
end

local refresh=A.Refresh
function A:Refresh()
    refresh(self); self:RefreshDiaryRecording()
end
