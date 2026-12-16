-- Own diary controls use native book-medium artwork; never replace the lore reader.
local A=ALTHarvestItems
function A:FarmSampleText(sample,text,paper)
    local color=paper and (sample.ready and '236B32' or '95410F') or (sample.ready and '44CC66' or 'F0A243')
    return '|c'..color..text..'|r'
end
local function place(c,parent,x,y,width,height)
    c:ClearAnchors(); c:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y); c:SetDimensions(width,height)
end
function A:StyleDiaryBook(w)
    local texture,pages,pw,ph,py,lx,rx
    if GetBookMediumInfo and BOOK_MEDIUM_YELLOWED_PAPER then
        texture,pages,pw,ph,py,lx,rx=GetBookMediumInfo(BOOK_MEDIUM_YELLOWED_PAPER)
    end
    local native=type(texture)=='string' and texture~='' and pages==2
    pw=native and tonumber(pw) or 420; ph=native and tonumber(ph) or 560
    pw=math.max(300,math.min(440,pw or 420)); ph=math.max(480,math.min(650,ph or 560))
    local left=native and tonumber(lx) or 48
    local right=native and (1024+(tonumber(rx) or -48)-pw) or 556
    left=math.max(30,math.min(120,left or 48))+12
    right=math.max(530,math.min(660,right))+12
    local top=(1024-ph)/2+(native and tonumber(py) or 0)+12
    local width,height=pw-24,ph-24
    w:SetDimensions(1024,1024)
    w:SetScale(math.min(0.9,((GuiRoot:GetWidth() or 1920)-48)/1024,((GuiRoot:GetHeight() or 1080)-48)/1024))
    w.book=WINDOW_MANAGER:CreateControl(nil,w,CT_TEXTURE); w.book:SetMouseEnabled(false)
    w.book:SetAnchorFill(w); w.book:SetDrawLevel(-1)
    if native then w.book:SetTexture(texture)
    else
        -- Safe fallback for older API builds: two opaque parchment-colored pages.
        w.book:SetHidden(true)
        for _,x in ipairs({left-12,right-12}) do
            local page=WINDOW_MANAGER:CreateControl(nil,w,CT_BACKDROP)
            place(page,w,x,top-12,pw,ph); page:SetCenterColor(0.79,0.70,0.51,1)
            page:SetEdgeTexture('',1,1,1); page:SetEdgeColor(0.25,0.16,0.08,1); page:SetMouseEnabled(false)
        end
    end
    local dark={0.19,0.13,0.07,1}
    for _,control in ipairs({w.title,w.subtitle,w.searchLabel,w.itemTitle,w.origin,w.bestLabel,w.pending,w.page,w.note}) do
        control:SetColor(unpack(dark))
    end
    w.title:SetFont('ZoFontWinH2'); w.title:SetText(self:T('DIARY_TITLE'))
    place(w.title,w,left,top,width,36)
    place(w.subtitle,w,left,top+38,width,52); w.subtitle:SetMaxLineCount(3)
    place(w.searchLabel,w,left,top+94,width,24)
    place(w.searchBackdrop,w,left,top+120,width,30)
    w.searchBackdrop:SetCenterColor(0.65,0.53,0.34,0.35)
    w.searchBackdrop:SetEdgeColor(0.30,0.20,0.10,0.6)
    w.search:ClearAnchors(); w.search:SetAnchor(TOPLEFT,w.searchBackdrop,TOPLEFT,6,0)
    w.search:SetDimensions(width-12,30); w.search:SetColor(unpack(dark))
    local rowHeight=(height-246)/10
    for i,row in ipairs(w.rows) do
        place(row,w,left,top+158+(i-1)*rowHeight,width,rowHeight)
        row.label:SetDimensions(width-14,rowHeight); row.label:SetColor(unpack(dark))
        for _,line in ipairs(row.menuLines) do line:SetColor(0.35,0.24,0.12,0.20) end
    end
    place(w.previous,w,left,top+height-83,36,28); w.previous:SetText('‹')
    place(w.next,w,left+width-36,top+height-83,36,28); w.next:SetText('›')
    place(w.page,w,left+42,top+height-83,width-84,28)
    place(w.note,w,left,top+height-48,width,48); w.note:SetMaxLineCount(3)
    place(w.itemTitle,w,right,top,width-36,38)
    place(w.origin,w,right,top+42,width,48); w.origin:SetMaxLineCount(3)
    place(w.bestLabel,w,right,top+94,width,28)
    place(w.pending,w,right,top+142,width,160); w.pending:SetMaxLineCount(7)
    local cardHeight=(height-160)/3
    for i,card in ipairs(w.cards) do
        place(card,w,right,top+134+(i-1)*cardHeight,width,cardHeight)
        place(card.area,card,0,0,width,26); card.area:SetColor(unpack(dark))
        place(card.rate,card,0,29,width,26)
        place(card.detail,card,0,58,width,cardHeight-58); card.detail:SetMaxLineCount(3)
        card.detail:SetColor(unpack(dark))
    end
    place(w.update,w,right,top+height-30,width,28)
    w.update:SetNormalFontColor(unpack(dark)); w.previous:SetNormalFontColor(unpack(dark)); w.next:SetNormalFontColor(unpack(dark))
    -- The polish module supplies side bookmarks; keep page geometry together.
    w.diaryPageRight,w.diaryPageTop,w.diaryPageWidth=right,top,width
    place(w.grip,w,left,top,width,36)
    place(w.closeIcon,w,right+width-28,top+4,28,30); w.closeIcon:SetNormalFontColor(unpack(dark))
end

local function enough(entry)
    return entry and entry.seconds>=1800 and entry.gathers>=10 and next(entry.items)~=nil
end
function A:DiaryNotificationState()
    local state=self:CartographyState()
    state.diaryNotified=state.diaryNotified or {}
    return state.diaryNotified
end
function A:CheckDiaryMilestone(world,zone)
    if not self.diaryMilestonesArmed or not world or not zone then return end
    local entry=(self:FarmRateState().worlds[world] or {})[zone]
    if not (enough(entry) or entry and enough(entry.extended)) then return end
    local flags=self:DiaryNotificationState(); flags[world]=flags[world] or {}
    if flags[world][zone] then return end
    flags[world][zone]=true
    self:Say(self:T('DIARY_UPDATED'))
end
local accrue=A.AccrueTime
function A:AccrueTime()
    local cursor=self.farmRateCursor
    accrue(self)
    if cursor then self:CheckDiaryMilestone(cursor.world,cursor.zone) end
end
local loot=A.Loot
function A:Loot(...)
    local result=loot(self,...)
    if self:FarmRateState().enabled then
        local zone,world=self:FarmRateZone(); self:CheckDiaryMilestone(world,zone)
    end
    return result
end
local initialize=A.Initialize
function A:Initialize()
    self.diaryMilestonesArmed=nil
    initialize(self)
    -- Existing qualified history is already known; do not spam on upgrade/login.
    local flags=self:DiaryNotificationState()
    for world,zones in pairs(self:FarmRateState().worlds) do
        flags[world]=flags[world] or {}
        for zone,entry in pairs(zones) do
            if enough(entry) or enough(entry.extended) then flags[world][zone]=true end
        end
    end
    self.diaryMilestonesArmed=true
end
