local rows,list,page,title,summary,busy
local ticket=0
local function say(s) d("Scout: "..s) end
local function clean(s) return (tostring(s or ""):gsub("%^.*",""):gsub("|",""):gsub("[%c]"," ")) end
local function norm(s) return (s:lower():gsub("[^%w]","")) end
local terms={"river","scoop","cupped","drinkwater","water","thirst","stream","wash","splash","sip","drink","guzzle","gulp","swig","quench","kneel","crouch"}
local function score(s)
    for i,w in ipairs(terms) do if s:find(w,1,true) then return i end end
end
local function availability(i)
    local ok,id=pcall(GetEmoteCollectibleId,i)
    if not ok then return "unknown" end
    if not id or id==0 then return "base" end
    local good,owned=pcall(IsCollectibleUnlocked,id)
    if not good or owned==nil then return "unknown" end
    return owned and "owned" or "locked"
end
local function show(n)
    if not list then return say("Start with /escan") end
    local pages=math.max(1,math.ceil(#list/5))
    page=math.min(pages,math.max(1,n))
    say(title.." "..#list.." results, page "..page.."/"..pages)
    for pos=(page-1)*5+1,math.min(#list,page*5) do
        local r=list[pos]
        d("#"..r.i.." ["..r.vis..", "..availability(r.i).."] "..r.name.." "..r.cmd)
    end
    if page<pages then say("/escan next") end
end
local function filter(arg)
    list,title={},arg
    local search=norm(arg:match("^find%s+(.+)") or "")
    for _,r in pairs(rows) do
        if arg=="all" or arg==r.vis or (arg=="water" and r.rank)
            or (search~="" and r.text:find(search,1,true)) then list[#list+1]=r end
    end
    table.sort(list,function(a,b)
        if arg=="water" then
            if a.vis~=b.vis then return a.vis<b.vis end
            if a.rank~=b.rank then return a.rank<b.rank end
        end
        return a.i<b.i
    end)
    say(summary)
    show(1)
end
local function scan(arg)
    local ok,total=pcall(GetNumEmotes)
    if not ok or not total or total<1 then return say("Emote list unavailable.") end
    rows,list,busy={},nil,true
    local i,h,u,fail,water=1,0,0,0,0
    local function batch()
        for index=i,math.min(total,i+39) do
            local good,cmd,_,id,name,flag=pcall(GetEmoteInfo,index)
            if good then
                local vis=flag==false and "hidden" or flag==true and "shown" or "unknown"
                if vis=="hidden" then h=h+1 elseif vis=="unknown" then u=u+1 end
                cmd,name=clean(cmd),clean(name)
                local text=norm(cmd.." "..name)
                local rank=score(text)
                if rank and vis=="hidden" then water=water+1 end
                if cmd=="" and name=="" then name="Unnamed ID "..tostring(id or "?") end
                rows[index]={i=index,id=id,cmd=cmd,name=name,vis=vis,text=text,rank=rank}
            else fail=fail+1 end
        end
        i=i+40
        if i<=total then return zo_callLater(batch,40) end
        busy=false
        summary=total.." total, "..h.." hidden, "..water.." hidden water/pose matches, "..u.." unknown, "..fail.." errors."
        filter(arg)
    end
    batch()
end
local function preview(index)
    local row=rows and rows[index]
    if not row then return say("Use a number after # from /escan.") end
    local state=availability(index)
    if state~="owned" and state~="base" then return say("Skipped: "..state) end
    local request=ticket
    say("Close chat. Trying #"..index.." in 3 seconds.")
    zo_callLater(function()
        if ticket~=request then return end
        local scene=SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
        if not scene or scene:GetName()~="hud" or scene:GetState()~=SCENE_SHOWN
            or IsUnitInCombat("player") or IsUnitDead("player") or IsMounted() or IsPlayerMoving()
            or IsLooting() or (IsPlayerInAvAWorld and IsPlayerInAvAWorld())
            or (IsActiveWorldBattleground and IsActiveWorldBattleground()) then
            return say("Skipped. Stand still in PvE with menus closed.")
        end
        local ok,cmd,_,id=pcall(GetEmoteInfo,index)
        local now=availability(index)
        if not ok or id~=row.id or clean(cmd)~=row.cmd or (now~="base" and now~="owned") then
            return say("Entry changed. Use /escan rescan.")
        end
        local good,result=pcall(PlayEmoteByIndex,index)
        if not good or result==false then say("ESO rejected #"..index) end
    end,3000)
end
SLASH_COMMANDS["/escan"]=function(input)
    local arg=(input or ""):lower():match("^%s*(.-)%s*$")
    ticket=ticket+1
    if busy then return say("Scan in progress.") end
    if arg=="cancel" then return say("Pending preview cancelled.") end
    if arg=="rescan" then return scan("hidden") end
    if arg=="next" then return show((page or 0)+1) end
    if arg=="prev" then return show((page or 1)-1) end
    if arg:match("^%d+$") then return show(tonumber(arg)) end
    local i=arg:match("^play%s+#?(%d+)$")
    if i then return preview(tonumber(i)) end
    if arg=="" then arg="hidden" end
    if arg=="hidden" or arg=="unknown" or arg=="water" or arg=="all" or arg:match("^find%s+.+") then
        if not rows then return scan(arg) end
        return filter(arg)
    end
    say("/escan hidden, water, unknown, all, find <word>, next, prev, <page>, play <number>, cancel, rescan")
end
