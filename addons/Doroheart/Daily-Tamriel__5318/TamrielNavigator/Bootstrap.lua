TamrielNavigator = TamrielNavigator or {}
local TN = TamrielNavigator
TN.name = "TamrielNavigator"
TN.version = "0.6.7"
TN.displayName = "Daily Tamriel"
TN.defaults = { unlimited = true, includePossible = false, weights = { quest = 0, daily = 1, skyshard = 0, treasure = 0, other = 0 } }

-- ESO strings may carry language-specific inflection metadata, e.g. ^fn{1}x{2}.
-- Strip only the caret-prefixed grammar suffixes from displayed game text.
-- Do not modify IDs or raw data used to match native quest state.
function TN.DisplayText(value)
    if type(value)~="string" then return "" end
    return (value:gsub("%^%a[%a%d{}]*",""))
end
function TN.DisplayName(value)
    if type(value)~="string" then return "" end
    if type(zo_strformat)=="function" then
        local ok,formatted=pcall(zo_strformat,"<<1>>",value)
        if ok and type(formatted)=="string" then value=formatted end
    end
    return TN.DisplayText(value)
end

-- Only for visible location labels. Let ESO resolve its grammatical metadata
-- before drawing. Never normalize or replace arbitrary letters in game IDs.
local locationCache,locationCount={},0
function TN.DisplayLocation(value)
    if type(value)~="string" or value=="" then return "" end
    if locationCache[value]~=nil then return locationCache[value] end
    if type(zo_strformat)=="function" then
        local ok,formatted=pcall(zo_strformat,SI_ZONE_NAME or "<<1>>",value)
        if ok and type(formatted)=="string" and formatted~="" then
            local result=TN.DisplayText(formatted)
            if locationCount>=64 then locationCache,locationCount={},0 end
            locationCache[value]=result
            locationCount=locationCount+1
            return result
        end
    end
    return TN.DisplayText(value)
end

-- Persistent per-character options; numeric IDs are independent of game locale.
-- Weekly trial quest IDs are explicit: the native game API reports these as
-- repeatable because only their reward coffer is weekly. LibQuestStatus 1.0.4,
-- https://www.esoui.com/downloads/info4573-LibQuestStatus.html .
TN.WeeklyQuestIds = { [5087]=true,[5102]=true,[5171]=true,[5352]=true,[5894]=true,[6090]=true,[6192]=true,
    [6353]=true,[6503]=true,[6654]=true,[6783]=true,[7031]=true,[7212]=true,[7306]=true }
local fallbackPreferences = {}
local fallbackKnown = {}
local function savedTable(key, fallback)
    if type(TN.saved)~="table" then return fallback end
    if type(TN.saved[key])~="table" then TN.saved[key]={} end
    return TN.saved[key]
end
function TN.RepeatPeriod(id, repeatType)
    if TN.WeeklyQuestIds and TN.WeeklyQuestIds[id] then return "weekly" end
    if QUEST_REPEAT_WEEKLY~=nil and repeatType==QUEST_REPEAT_WEEKLY then return "weekly" end
    if QUEST_REPEAT_DAILY~=nil and repeatType==QUEST_REPEAT_DAILY then return "daily" end
end
function TN.IsSelected(id)
    local excluded=savedTable("excludedRepeatable",fallbackPreferences)
    return not (excluded[id] or excluded[tostring(id)])
end
function TN.SetSelected(id, enabled)
    if type(id)~="number" or id<=0 or id%1~=0 then return end
    local excluded=savedTable("excludedRepeatable",fallbackPreferences)
    if enabled then excluded[id]=nil else excluded[id]=true end
    excluded[tostring(id)]=nil
end
function TN.GoalSelected(g)
    if type(g)~="table" or g.kind~="daily" then return false end
    if g.dailySource=="giver" then
        for _,id in ipairs(g.questIds or {}) do if TN.IsSelected(id) then return true end end
        return false
    end
    return g.questId and TN.IsSelected(g.questId)==true
end
function TN.RememberRepeatable(id,period)
    if type(id)=="number" and id>0 and (period=="daily" or period=="weekly") then
        savedTable("knownRepeatable",fallbackKnown)[id]=period
    end
end
function TN.PreferenceRows(snapshot,period)
    local byId={}
    for _,r in ipairs(TN.Catalog and TN.Catalog.List and TN.Catalog.List() or {}) do byId[r.id]=r end
    for id in pairs(TN.WeeklyQuestIds or {}) do
        if not byId[id] then
            local title
            if type(GetQuestName)=="function" then local ok,v=pcall(GetQuestName,id);if ok then title=v end end
            byId[id]={id=id,title=title or ("#"..id),period="weekly"}
        end
    end
    for _,r in ipairs(snapshot and snapshot.preferenceJournal or {}) do
        TN.RememberRepeatable(r.id,r.period)
        if not byId[r.id] then byId[r.id]=r end
    end
    for raw,p in pairs(savedTable("knownRepeatable",fallbackKnown)) do
        local id=tonumber(raw)
        if id and not byId[id] then
            local title
            if type(GetQuestName)=="function" then local ok,v=pcall(GetQuestName,id);if ok then title=v end end
            byId[id]={id=id,period=p,title=title or ("#"..id)}
        end
    end
    local rows={}
    for _,r in pairs(byId) do
        if r.period==period then
            r.selected=TN.IsSelected(r.id)
            local ledger=period=="weekly" and snapshot and snapshot.completedWeekly or snapshot and snapshot.completedDaily
            r.completed=ledger and (ledger[r.id] or ledger[tostring(r.id)])==true
            rows[#rows+1]=r
        end
    end
    table.sort(rows,function(a,b)
        local az,bz=a.zone or "",b.zone or ""
        if az~=bz then return az<bz end
        local at,bt=TN.DisplayText(a.title),TN.DisplayText(b.title)
        if at~=bt then return at<bt end
        return a.id<b.id
    end)
    return rows
end

-- Move by a dedicated header, not by making the whole window movable:
-- other controls (buttons, preferences and scroll rows) retain their clicks.
-- Per-session counters only. Do not log error text, player data or per-frame chat.
local failures={}
function TN.NoteFailure(tag)
    failures[tag]=math.min(999,(failures[tag] or 0)+1)
end
function TN.Diagnostics()
    local items={}
    for tag,count in pairs(failures) do items[#items+1]=tag.."="..count end
    table.sort(items)
    return #items>0 and table.concat(items,", ") or "OK"
end
function TN.TryRegister(method,name,code,callback,tag)
    local ok,registered=pcall(method,EVENT_MANAGER,name,code,callback)
    if ok and registered==true then return true end
    TN.NoteFailure(tag)
    return false
end

TN.WindowDrag={}
local WD=TN.WindowDrag
local function number(v) return type(v)=="number" and v==v and math.abs(v)<math.huge end
local function get(control,method)
    local fn=control and control[method]
    if type(fn)=="function" then local ok,v=pcall(fn,control);if ok and number(v) then return v end end
end
local function clampPosition(win,x,y)
    local sw,sh=get(GuiRoot,"GetWidth"),get(GuiRoot,"GetHeight")
    local w,h=get(win,"GetWidth") or 0,get(win,"GetHeight") or 0
    if sw and sw>0 then x=math.max(0,math.min(math.max(0,sw-w),x)) end
    if sh and sh>0 then y=math.max(0,math.min(math.max(0,sh-h),y)) end
    return x,y
end
local function placeWindow(win,x,y)
    if not number(x) or not number(y) then return end
    x,y=clampPosition(win,x,y)
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
    return x,y
end
function WD.Restore(win,key)
    local p=TN.saved and TN.saved[key]
    if type(p)=="table" and number(p.x) and number(p.y) then return placeWindow(win,p.x,p.y) end
end
function WD.Attach(win,handle,key,locked)
    if not handle or not win or not handle.SetHandler then return end
    local dragging,dx,dy,x,y=false,nil,nil,nil,nil
    local function endDrag()
        if not dragging then return end
        dragging=false
        handle:SetHandler("OnUpdate",nil)
        if TN.saved and number(x) and number(y) then TN.saved[key]={x=x,y=y} end
    end
    local function move()
        if not dragging then return end
        if locked and locked() then endDrag();return end
        local mx,my=GetUIMousePosition()
        if number(mx) and number(my) then x,y=placeWindow(win,mx+dx,my+dy) end
    end
    handle:SetMouseEnabled(true)
    handle:SetHandler("OnMouseDown",function(_,button)
        if button~=(MOUSE_BUTTON_INDEX_LEFT or 1) or (locked and locked()) or type(GetUIMousePosition)~="function" then return end
        local mx,my=GetUIMousePosition()
        local wx,wy=get(win,"GetLeft"),get(win,"GetTop")
        local gx,gy=get(GuiRoot,"GetLeft") or 0,get(GuiRoot,"GetTop") or 0
        if not (number(mx) and number(my) and number(wx) and number(wy)) then return end
        x,y=wx-gx,wy-gy
        dx,dy=x-mx,y-my
        dragging=true
        handle:SetHandler("OnUpdate",move)
    end)
    local function release(_,button)
        if button==(MOUSE_BUTTON_INDEX_LEFT or 1) then
            if dragging and type(GetUIMousePosition)=="function" then
                local mx,my=GetUIMousePosition()
                if number(mx) and number(my) then x,y=placeWindow(win,mx+dx,my+dy) end
            end
            endDrag()
        end
    end
    handle:SetHandler("OnMouseUp",release)
    -- Also catch a release outside the header. A second delivery is harmless.
    TN.TryRegister(EVENT_MANAGER.RegisterForEvent,TN.name.."Drag"..key,EVENT_GLOBAL_MOUSE_UP,release,"drag.release")
    handle:SetHandler("OnHide",endDrag)
    return endDrag
end

-- Layout labels using explicit, UTF-8-safe line breaks. ESO can retain the
-- previous label height when pooled rows are reused (and clip the last word).
-- Measure unconstrained text, leave a small horizontal safety margin, then
-- reserve at least one full font line for every explicit line.
local function glyphs(value)
    local i=1
    return function()
        if i>#value then return end
        local first=value:byte(i)
        local n=first>=240 and 4 or first>=224 and 3 or first>=192 and 2 or 1
        local part=value:sub(i,i+n-1);i=i+n
        return part,first
    end
end
local function estimateWidth(value)
    local width=0
    for ch,first in glyphs(value) do
        width=width+(first<128 and (ch==" " and 5 or 10) or first<224 and 13 or 19)
    end
    return width
end
function TN.FitText(row,value,width,withParagraphs)
    value=type(value)=="string" and value or ""
    width=math.max(40,width or 550)
    local limit=math.max(20,width-12)
    if row.SetMaxLineCount then row:SetMaxLineCount(1000) end
    if row.SetWrapMode and TEXT_WRAP_MODE_TRUNCATE then row:SetWrapMode(TEXT_WRAP_MODE_TRUNCATE) end
    local function measure(s)
        local fallback=estimateWidth(s)
        if not row.GetTextWidth then return fallback end
        row:SetDimensions(0,0);row:SetText(s)
        local ok,w=pcall(row.GetTextWidth,row)
        if ok and type(w)=="number" and w>0 and w<math.huge then return math.max(w,fallback) end
        return fallback
    end
    local lines,paragraphs={},{}
    local paragraphId=0
    for paragraph in (value.."\n"):gmatch("(.-)\n") do
        paragraphId=paragraphId+1
        local firstLine=#lines+1
        if paragraph=="" or measure(paragraph)<=limit then
            lines[#lines+1]=paragraph
        else
            local line=""
            -- Lua byte-oriented locale classes can classify UTF-8 continuation
            -- byte A0 as whitespace, corrupting Cyrillic Р (D0 A0). Split on
            -- ASCII whitespace explicitly; glyphs() keeps codepoints intact.
            for word in paragraph:gmatch("[^ \t\r\n\v\f]+") do
                local combined=line=="" and word or line.." "..word
                if measure(combined)<=limit then
                    line=combined
                else
                    if line~="" then lines[#lines+1]=line end
                    line=""
                    if measure(word)<=limit then line=word
                    else
                        for ch in glyphs(word) do
                            if line~="" and measure(line..ch)>limit then lines[#lines+1]=line;line="" end
                            line=line..ch
                        end
                    end
                end
            end
            if line~="" then lines[#lines+1]=line end
        end
        for i=firstLine,#lines do paragraphs[i]=paragraphId end
    end
    if #lines==0 then lines[1]="";paragraphs[1]=1 end
    row:SetDimensions(width,0)
    if row.SetMaxLineCount then row:SetMaxLineCount(#lines+1) end
    row:SetText(table.concat(lines,"\n"))
    local h=row.GetTextHeight and row:GetTextHeight() or 0
    local fontHeight=row.GetFontHeight and row:GetFontHeight() or 0
    if type(fontHeight)~="number" or fontHeight~=fontHeight then fontHeight=0 end
    if type(h)~="number" or h~=h then h=0 end
    local height=math.max(math.ceil(h),math.ceil(math.max(22,fontHeight+2)*#lines))
    if withParagraphs then return height,paragraphs end
    return height
end


-- ESOUI permits world-space UI guidance in overland maps, not dungeons.
-- A stale or unknown map must not authorize 3D drawing.
function TN.CanDrawWorldMarkers()
    if type(IsUnitInDungeon)~="function" or type(GetMapContentType)~="function"
        or type(DoesCurrentMapMatchMapForPlayerLocation)~="function"
        or MAP_CONTENT_NONE==nil then return false end
    local ok,allowed=pcall(function()
        if IsUnitInDungeon("player")~=false or DoesCurrentMapMatchMapForPlayerLocation()~=true
            or GetMapContentType()~=MAP_CONTENT_NONE then return false end
        if type(IsInAvAZone)=="function" and IsInAvAZone() then return false end
        if type(GetCurrentSubZonePOIIndices)=="function" and type(GetPOIZoneCompletionType)=="function" then
            local zone,poi=GetCurrentSubZonePOIIndices()
            if type(zone)=="number" and type(poi)=="number" and zone>0 and poi>0 then
                local kind=GetPOIZoneCompletionType(zone,poi)
                if (ZONE_COMPLETION_TYPE_DELVES~=nil and kind==ZONE_COMPLETION_TYPE_DELVES)
                    or (ZONE_COMPLETION_TYPE_GROUP_DELVES~=nil and kind==ZONE_COMPLETION_TYPE_GROUP_DELVES)
                    or (ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS~=nil and kind==ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS) then return false end
            end
        end
        return true
    end)
    return ok and allowed==true
end
