-- Calendar history: aggregate by the actual local date of each personal
-- loot event, not its login/session date. No storage transfers are done here.
local F,C=FarmForecast,FarmForecast.Core
local H={}
F.History=H
H.months={"January","February","March","April","May","June","July","August","September","October","November","December"}
function H.Leap(y) return y%4==0 and (y%100~=0 or y%400==0) end
function H.Days(y,m)
    if m==2 then return H.Leap(y) and 29 or 28 end
    return (m==4 or m==6 or m==9 or m==11) and 30 or 31
end
function H.Shift(y,m,delta)
    local n=y*12+m-1+delta
    return math.floor(n/12),n%12+1
end
local function beforeYear(y)
    local n=y-1
    return n*365+math.floor(n/4)-math.floor(n/100)+math.floor(n/400)
end
local function epochDay(y,m,d)
    local n=beforeYear(y)-beforeYear(1970)+d-1
    for i=1,m-1 do n=n+H.Days(y,i) end
    return n
end
function H.Weekday(y,m,d) return (epochDay(y,m,d)+4)%7 end -- Sunday=0
function H.Key(y,m,d) return string.format("%04d-%02d-%02d",y,m,d) end
function H.Start(y,m,d)
    if GetTimestampForStartOfDate then
        local ok,t=pcall(GetTimestampForStartOfDate,y,m,d,true)
        if ok and type(t)=="number" then return t end
    end
    if os and os.time then
        local ok,t=pcall(os.time,{year=y,month=m,day=d,hour=0,min=0,sec=0})
        if ok and type(t)=="number" then return t end
    end
    return epochDay(y,m,d)*86400
end
function H.Today(now)
    if GetDate then
        local ok,n=pcall(GetDate)
        n=tonumber(n)
        if ok and n and n>=19700101 and n<=99991231 then
            local y,m,d=math.floor(n/10000),math.floor(n/100)%100,n%100
            if m>=1 and m<=12 and d>=1 and d<=H.Days(y,m) then return y,m,d end
        end
    end
    if os and os.date then
        local ok,t=pcall(os.date,"*t",now)
        if ok and t and t.year then return t.year,t.month,t.day end
    end
    if GetDateElementsFromTimestamp then
        local ok,y,m,d=pcall(GetDateElementsFromTimestamp,now)
        if ok and type(y)=="number" and type(m)=="number" and type(d)=="number" then return y,m,d end
    end
    local days=math.floor(now/86400); local y=1970+math.floor(days/365.2425)
    while epochDay(y,1,1)>days do y=y-1 end
    while epochDay(y+1,1,1)<=days do y=y+1 end
    local m=1
    while m<12 and epochDay(y,m+1,1)<=days do m=m+1 end
    return y,m,days-epochDay(y,m,1)+1
end
function H.TimeText(stamp)
    if type(stamp)~="number" then return "--" end
    if os and os.date then
        local ok,t=pcall(os.date,"%I:%M:%S %p",stamp)
        if ok and type(t)=="string" then return t:gsub("^0","") end
    end
    local offset=GetSecondsSinceMidnight and GetTimeStamp and (GetSecondsSinceMidnight()-GetTimeStamp()%86400) or 0
    local seconds=(stamp+offset)%86400
    local h=math.floor(seconds/3600)
    return string.format("%d:%02d:%02d %s",h%12==0 and 12 or h%12,math.floor(seconds/60)%60,seconds%60,h<12 and "AM" or "PM")
end
local function add(bucket,id,name,qty,link,ambiguous,unverified,events)
    if not C.ValidInteger(id,2147483647) or id==0 or not C.ValidInteger(qty,2147483647) or (qty==0 and not bucket.items[id]) then return end
    local item=bucket.items[id]
    if not item then item={id=id,name=C.TitleName(name or F.names[id] or ("Item "..id)),quantity=0,events=0}; bucket.items[id]=item end
    item.quantity=item.quantity+qty; item.events=item.events+(events or 1)
    if type(link)=="string" and tonumber(link:match("|H%d*:item:(%d+):"))==id then
        if item.priceLink and item.priceLink:match("|H%d*:item:([^|]+)|h")~=link:match("|H%d*:item:([^|]+)|h") then item.priceAmbiguous=true
        elseif not item.priceLink then item.priceLink=link end
    end
    if ambiguous then item.priceAmbiguous=true end
    if unverified then item.priceUnverified=true end
    bucket.units=bucket.units+qty
end
function H.Month(y,m,current,history,opts)
    opts=opts or {}
    local n=H.Days(y,m); local dates,bounds={},{}
    for d=1,n do
        dates[d]={items={},players={},units=0,legacy=false,key=H.Key(y,m,d)}
        bounds[d]=H.Start(y,m,d)
    end
    local ny,nm=H.Shift(y,m,1); bounds[n+1]=H.Start(ny,nm,1)
    local function dayOf(stamp)
        if type(stamp)~="number" or stamp<bounds[1] or stamp>=bounds[n+1] then return nil end
        local lo,hi=1,n
        while lo<hi do local mid=math.floor((lo+hi+1)/2); if bounds[mid]<=stamp then lo=mid else hi=mid-1 end end
        return dates[lo]
    end
    local seen={}
    local function note(date,key,name,id,itemName,qty,link,ambiguous,unverified,events)
        add(date,id,itemName,qty,link,ambiguous,unverified,events)
        local player=date.players[key]
        if not player then player={key=key,name=name,items={},units=0}; date.players[key]=player
        elseif C.AccountName(name) and not C.AccountName(player.name) then player.name=name
        elseif player.name=="Unknown Account" and C.CharacterName(name) then player.name=name end
        add(player,id,itemName,qty,link,ambiguous,unverified,events)
    end
    local function visit(s)
        if not s or seen[s] then return end
        seen[s]=true
        local ownName=C.MemberDisplayName(s,"self")
        local ownKey="self:"..(s.character or "You")
        if s.timeline then
            for _,e in ipairs(s.timeline) do
                local date=dayOf(e.stamp)
                if date and C.ActivityMatches(e,opts.activity,false) and (not opts.accept or opts.accept(e)) then
                    note(date,ownKey,ownName,e.id,e.name,e.qty,e.link,e.ambiguous,e.unverified,e.events)
                end
            end
            if opts.group and s.trackGroup then
                for _,e in ipairs(C.GroupObservations(s)) do
                    local date=dayOf(e.stamp)
                    if date and C.ActivityMatches(e,opts.activity,true) and (not opts.accept or opts.accept(e)) then
                        note(date,e.key,C.MemberDisplayName(s,e.key,e.member),e.id,e.name,e.qty,e.link,e.ambiguous,e.unverified,e.events)
                    end
                end
            end
        elseif not opts.activity then
            -- Legacy aggregate sessions have no exact timestamps.
            local date=dayOf(s.started)
            if date then
                for id,it in pairs(s.items or {}) do
                    if not opts.accept or opts.accept({id=id,link=it.priceLink}) then
                        note(date,ownKey,ownName,id,it.name,it.quantity,it.priceLink,it.priceAmbiguous,it.priceUnverified,it.events)
                        date.legacy=true
                    end
                end
            end
        end
    end
    visit(current); for _,s in ipairs(history or {}) do visit(s) end
    return dates
end
-- New rows are explicitly tagged by date; reopening the same date cannot
-- double an existing request. Other dates and manual requests are preserved.
function H.Import(requests,date,eligible)
    local out,have,count,units={}, {},0,0
    for _,req in ipairs(requests or {}) do
        if req.id or (req.query and req.query~="") or (req.qty or 0)>0 then
            out[#out+1]=req
            if req.id and req.historyDate==date.key then have[req.id]=true end
        end
    end
    for _,it in ipairs(C.SortedItems(date)) do
        if not have[it.id] and eligible(it) then
            local qty=math.min(2147483647,it.quantity)
            out[#out+1]={id=it.id,query=C.TitleName(it.name),qty=qty,historyDate=date.key}
            have[it.id]=true; count=count+1; units=units+qty
        end
    end
    if #out==0 then out={{query="",qty=0}} end
    return out,count,units
end
