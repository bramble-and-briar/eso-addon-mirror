-- Only the diary clock idles. Session collection and stored history stay intact.
local A=ALTHarvestItems
local timeout=60
local accrue=A.AccrueTime
function A:AccrueTime()
    if self.db and self:FarmRateState().enabled then
        local now=self.Now()
        self.diaryIdleLastFind=self.diaryIdleLastFind or now
        local deadline=self.diaryIdleLastFind+timeout
        self.diaryIdlePaused=now>=deadline
        local cursor=self.farmRateCursor
        if cursor and now>deadline then
            -- Advance only the cursor, never subtract already credited time.
            cursor.at=math.max(cursor.at,now-math.max(0,deadline-cursor.at))
        end
    else self.diaryIdlePaused=nil end
    return accrue(self)
end
function A:DiaryRecordingFind()
    if not self:FarmRateState().enabled then return end
    self.diaryIdleLastFind=self.Now(); self.diaryIdlePaused=nil
    self:ResetFarmRateCursor(); self:RefreshDiaryRecording()
end
local mode=A.SetNormalFarmMode
function A:SetNormalFarmMode(enabled)
    local was=self:FarmRateState().enabled
    mode(self,enabled)
    if enabled and not was then self.diaryIdleLastFind=self.Now(); self.diaryIdlePaused=nil end
    if not enabled then self.diaryIdleLastFind=nil; self.diaryIdlePaused=nil end
    self:RefreshDiaryRecording()
end
