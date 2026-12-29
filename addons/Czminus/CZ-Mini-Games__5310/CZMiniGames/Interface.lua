-- Independent top-level window. Menu scenes never own the game or the timer.
local C=CZMiniGames
local B=C.Board
local U={}
C.UI=U
local floor,ceil,max,min=math.floor,math.ceil,math.max,math.min
local W,H=664,664
-- Requested size remains saved even when the current screen cannot fit it.
-- Preserve a visible close button and the whole game surface.
function C.scaleValue(value)
    if type(value)~="number" or value~=value then return 100 end
    return max(70,min(300,value))
end
function C.windowScale(value,screenW,screenH)
    local requested=C.scaleValue(value)/100
    return max(.20,min(requested,(screenW-16)/W,(screenH-18)/H))
end
local ivory,gold,muted,mint,red="F6F2E8","E8C98B","B6C3CC","8EE2CB","F3A58F"
local sm,body,bold,head,big="ZoFontGameSmall","ZoFontGame","ZoFontWinH3","ZoFontWinH2","ZoFontWinH1"
local left,center,right=TEXT_ALIGN_LEFT,TEXT_ALIGN_CENTER,TEXT_ALIGN_RIGHT
local base="CZMiniGames/art/"
local colors={}
local function paint(c,col,a)
    local t=colors[col]
    if not t then
        t={tonumber(col:sub(1,2),16)/255,tonumber(col:sub(3,4),16)/255,tonumber(col:sub(5,6),16)/255}
        colors[col]=t
    end
    c:SetColor(t[1],t[2],t[3],a or 1)
end
local o,win,pool,live,lang
local skinFX
-- Visual-only motion state. Use render-frame time rather than the network's 100 ms
-- game tick. Never write to a board, a timer, or the synchronized room state.
local frames,boardSeen,boardMotion,fleetSeen,fleetMotion,rpsSeen,rpsMotion,resultMotion
local function frameTime()
    return GetFrameTimeSeconds and GetFrameTimeSeconds() or o.now
end
local function smooth(t) return t*t*(3-2*t) end
local function easeOut(t) return 1-(1-t)^3 end
local function position(c,x,y,w,h)
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,win,TOPLEFT,x,y)
    if w then c:SetDimensions(w,h) end
end
local function motion(start,duration,fn)
    local function tick(now)
        local t=max(0,min(1,(now-start)/duration))
        fn(t)
        return t<1
    end
    if tick(frameTime()) then frames[#frames+1]=tick end
end
local function tickFrames()
    local hidden=not o.open or o.mini or U.suspended
    if hidden then
        if C.SkinEffects then C.SkinEffects.hide(skinFX) end
        frames={} return
    end
    local now=frameTime()
    if C.SkinEffects then C.SkinEffects.tick(skinFX,o,now,false) end
    for i=#frames,1,-1 do
        if not frames[i](now) then table.remove(frames,i) end
    end
end
local function resetVisual()
    boardSeen,boardMotion,fleetSeen,fleetMotion,rpsSeen,rpsMotion=nil,nil,nil,nil,nil,nil
end
local function L(zh,en) return lang==1 and zh or en end
local function tr(pair) return pair and pair[lang] or "" end
function C.language(sv)
    if sv.language==2 then return 1 end
    if sv.language==3 then return 2 end
    local code=string.lower(GetCVar("language.2"))
    return (code:sub(1,2)=="zh" or code=="cn") and 1 or 2
end
local messages={
    busy={"请先退出当前房间。","Leave your current room first."},
    needLib={"联机需要兼容的 LibGroupBroadcast（95+）。仍可单人练习。","Multiplayer needs compatible LibGroupBroadcast (95+). Practice is available."},
    invalid={"暂时无法邀请这名玩家。请检查队伍及战斗状态。","Player unavailable. Check the group and combat status."},
    cooldown={"请求过于频繁，请稍后再试。","Please wait before asking again."},
    unconfirmed={"对手未确认结果，本局不计战绩。","Match not confirmed; no statistics recorded."},
    disputed={"双方赛果不一致，本局不计战绩。","Conflicting results; no statistics recorded."},
    version={"对方使用了不兼容的插件版本。","The other player uses an incompatible version."},
    cancelled={"开局已取消，请双方重新准备。","Start cancelled. Both players must ready up again."},
    network={"同步中断，未能确认赛果。","Connection lost. Result unconfirmed."},
    invalidMove={"棋盘不一致，未能确认赛果。","Boards disagree. Result unconfirmed."},
    unverified={"猜拳校验失败，未能确认赛果。","Could not verify the reveal."},
    gone={"对方已离开房间。","The other player left the room."},
    noReply={"邀请超时。请确认双方已组队并启用相同版本和依赖库。","Invite timed out. Check group, add-on versions and libraries."},
    groupFail={"组队未完成，可重新邀请。","Group invite timed out. Try again."},
    declined={"对方拒绝了请求。","Request declined."},
    mate={"将死","Checkmate"},stalemate={"逼和","Stalemate"},material={"子力不足","Insufficient material"},
    repeat3={"三次重复局面","Threefold repetition"},fifty={"五十回合规则","Fifty-move rule"},
    count={"终局计子","Final count"},full={"棋盘已满","Full board"},line={"连线获胜","Line completed"},
    fleet={"敌舰全部沉没，布阵已核对","Fleet sunk. Placements verified."},
    agreed={"双方同意和棋","Draw agreed"},series={"达到目标胜局","Series complete"},
    closed={"关窗判负","Closed the table"},left={"主动离队判负","Left the group"},
    offline={"连续离线 30 秒判负","Offline for 30 seconds"},reload={"重载后待核对","Reloaded"},
    time={"回合超时","Time expired"},resign={"投降","Resignation"}
}
local function msg(k) return tr(messages[k]) end
local function aiName() return L("电脑","Computer") end
local function gameName(k) return tr(C.names[k or o.game]) end
local function person(i)
    if o.viewer then return o.watchNames and o.watchNames[i] or "" end
    if i==o.seat then return o.me end
    return o.ai and aiName() or o.peer
end
local function firstChoice(i)
    return ({o.ai and L("玩家先手","Player first") or L("房主先手","Host first"),o.ai and L("电脑先手","Computer first") or L("对手先手","Guest first"),L("随机先手","Random"),L("轮换先手","Alternate")})[i]
end
local function limit(i)
    return ({L("不限时","Untimed"),L("30 秒","30 sec"),L("1 分钟","1 min"),L("5 分钟","5 min")})[i]
end
local function series(i)
    return ({L("一局定胜负","Best of 1"),L("三局两胜","Best of 3"),L("五局三胜","Best of 5")})[i]
end
local function clock(secs)
    secs=max(0,ceil(secs))
    return string.format("%d:%02d",floor(secs/60),secs%60)
end
local function node(kind,x,y,w,h,z)
    local list=pool[kind]
    list.used=list.used+1
    local c=list[list.used]
    if not c then
        c=WINDOW_MANAGER:CreateControl(nil,win,kind)
        c:SetMouseEnabled(kind==CT_CONTROL)
        list[list.used]=c
        c:SetDrawLayer(DL_CONTROLS)
    end
    c:SetHidden(false)
    if kind==CT_CONTROL then
        c:SetHandler("OnMouseDown",nil);c:SetHandler("OnMouseUp",nil)
        c:SetHandler("OnUpdate",nil);c:SetHandler("OnMouseEnter",nil);c:SetHandler("OnMouseExit",nil)
        c.czDrawing=nil
    end
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,win,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    c:SetDrawLevel(z)
    return c
end
local refined={bstone=true,wstone=true,cross=true,circle=true,hand1=true,hand2=true,hand3=true}
for i=1,6 do refined["w"..i]=true refined["b"..i]=true end
local function texture(c,name)
    name=refined[name] and "v_"..name or name
    if C.CollectionSkin then name=C.CollectionSkin.resolve(o,name) end
    if c.czArt~=name then c.czArt=name c:SetTexture(base..name..".dds") end
    if C.SkinEffects then C.SkinEffects.attach(skinFX,o,c,name,c.czFxCol,c.czFxAlpha,c.czFxZ) end
end
local function image(x,y,w,h,name,col,a,z)
    local c=node(CT_TEXTURE,x,y,w,h,z or 5)
    c:SetAlpha(1)
    c.czFxCol,c.czFxAlpha,c.czFxZ=col or "FFFFFF",a,z or 5
    texture(c,name)
    paint(c,col or "FFFFFF",a)
    return c
end
local function rect(x,y,w,h,col,a,z) return image(x,y,w,h,"solid",col,a,z or 1) end
local function bevel(x,y,w,h,col,a,z) return image(x,y,w,h,"v_button",col,a,z or 2) end
local function tile(x,y,w,h,col,a,z) return image(x,y,w,h,"v_tile",col,a,z or 3) end
local function boardFrame(x,y,w,h)
    rect(x-8,y-3,w+16,h+14,"05090C",.8,1)
    bevel(x-6,y-6,w+12,h+12,"B79A63",1,2)
    rect(x-3,y-3,w+6,h+6,"18242A",1,3)
    rect(x-6,y-6,w+12,1,"F4DC9C",.95,4)
    rect(x-6,y+h+5,w+12,1,"5B4830",.92,4)
end
local function card(x,y,w,h,col)
    rect(x+1,y+3,w,h,"05090D",.46,1)
    bevel(x,y,w,h,col or "233643",.70,2)
end
local function arrive(c,x,y,w,h,start,duration,initial)
    motion(start,duration,function(t)
        local k=easeOut(t)
        local f=initial+(1-initial)*k+math.sin(t*math.pi)*.07
        local a,b=w*f,h*f
        position(c,x+(w-a)/2,y+(h-b)/2,a,b)
        c:SetAlpha(.18+.82*k)
    end)
end
local function label(x,y,w,h,str,col,font,align)
    local c=node(CT_LABEL,x,y,w,h,9)
    c:SetFont(font or body)
    c:SetHorizontalAlignment(align or center)
    c:SetVerticalAlignment(center)
    paint(c,col or ivory)
    if type(str)=="function" then
        local f=function()
            local t=str()
            if c.czText~=t then c.czText=t c:SetText(t) end
        end
        live[#live+1]=f
        f()
    else c.czText=str or "" c:SetText(c.czText) end
    return c
end
local function area(x,y,w,h,fn,hover,alpha)
    local c=node(CT_CONTROL,x,y,w,h,12)
    c:SetHandler("OnMouseUp",function(_,button,up)
        if button==MOUSE_BUTTON_INDEX_LEFT and up~=false and fn then fn() end
    end)
    if hover then paint(hover,"F5DFB3",1) hover:SetAlpha(0) end
    c:SetHandler("OnMouseEnter",hover and function() hover:SetAlpha(alpha or 0.17) end or nil)
    c:SetHandler("OnMouseExit",hover and function() hover:SetAlpha(0) end or nil)
    return c
end
local function button(x,y,w,h,text,fn,selected,tint)
    local col=tint or (selected and gold or ivory)
    rect(x+1,y+3,w,h,"05080B",.55,1)
    bevel(x,y,w,h,selected and "7C6038" or "304656",fn and .96 or .45,2)
    rect(x+1,y+h-1,w-2,1,selected and "D8B476" or "7695A5",fn and .8 or .32,3)
    if selected then
        rect(x+1,y+1,w-2,1,gold,.72,3)
        rect(x+1,y+4,2,h-8,gold,.82,3)
    end
    label(x+3,y,w-6,h,text,fn and col or (selected and gold or "84847C"),body)
    if fn then
        local light=rect(x,y,w,h,"F2D99F",0,4)
        area(x,y,w,h,fn,light)
    end
end
local function rule(y)
    rect(22,y,300,1,"7393A2",.45,3)
    rect(342,y,300,1,"7393A2",.45,3)
    image(324,y-8,16,16,"star",gold)
end
local function back()
    o.view=nil o.page=1 o.modal=nil o.dirty=true
end
local function sub(name)
    o.view=name o.page=1 o.dirty=true
end
local function confirm(which)
    o.modal={key=which}
    o.dirty=true
end
local function minimize()
    o.mini,o.autoMini,o.dirty=true,nil,true
end
local function close()
    if o.phase=="ddz" then C.DDZTables.leave(o,true);return end
    if o.phase=="party" then C.PartyTable.leave(o,true);return end
    if o.phase=="play" and not o.viewer then confirm("close")
    elseif o.phase=="lobby" or o.phase=="out" then confirm("leave")
    else o:leave(true) end
end
local function footer()
    if o.notice~="" then label(22,604,620,45,msg(o.notice),red) end
end
local function ask()
    local m=o.modal
    local k=m.key
    if k=="promote" then
        label(22,158,620,45,L("兵的升变","Promote your pawn"),gold,big)
        for i=1,4 do
            local p=6-i
            local x=54+(i-1)*142
            image(x+18,245,94,94,(o.seat==1 and "w" or "b")..p)
            local text=({[5]=L("后","Queen"),[4]=L("车","Rook"),[3]=L("象","Bishop"),[2]=L("马","Knight")})[p]
            local function promote() o.modal=nil o:play({m.from,m.to,p}) o.dirty=true end
            button(x,356,128,40,text,promote)
            area(x,236,128,108,promote)
        end
        button(236,473,192,36,L("取消","Cancel"),back)
        return
    end
    local title,detail,action,fn
    if k=="group" then
        title=L("先邀请组队","Group up first")
        detail=m.name.."\n\n"..L("需要双方在同一队伍中。点击后将发出 ESO 组队邀请，对方加入后再发送小游戏邀请。","A group is required. Send an ESO group invite now. The game invite will follow when the player joins.")
        action=L("邀请组队","Invite to group")
        fn=function()
            o.modal=nil
            o.pendingGroup={name=m.name,untilTime=o.now+40}
            o:notify()
            if TryGroupInviteByName then TryGroupInviteByName(m.name,false,true) else GroupInviteByName(m.name) end
        end
    elseif k=="pass" then
        title=L("转让房主","Transfer host")
        detail=o.peer.."\n\n"..L("对方将接管房间设置，双方需要重新准备。","Your opponent will control the settings. Both players must ready up again.")
        action=L("确认转让","Transfer")
        fn=function() o.modal=nil o:pass() end
    elseif k=="leave" then
        title=L("退出房间？","Leave this room?")
        detail=L("本局还没有开始。退出不会计入战绩。","No match has started. Leaving will not affect your record.")
        action=L("退出房间","Leave room")
        fn=function() o:leave(true) end
    else
        title=k=="close" and L("关闭并投降？","Close and resign?") or L("确认投降？","Resign the match?")
        detail=L("这将判你本场负。若只是想暂时隐藏棋盘，请使用最小化按钮。\n计时仍会继续。","You will lose the match. Use Minimize to put away the board without resigning.\nThe clock keeps running.")
        action=k=="close" and L("关闭并认输","Close and forfeit") or L("确认投降","Resign")
        fn=function() if k=="close" then o:leave(true) else o:resign() end end
    end
    image(302,101,60,60,"crest")
    label(20,178,624,44,title,gold,head)
    rule(241)
    label(65,252,534,220,detail,ivory,body)
    button(82,502,233,43,L("取消","Cancel"),back)
    button(349,502,233,43,action,fn,true,(k=="close" or k=="resign") and red or gold)
end
local function home()
    if C.CollectionTrade and C.CollectionTrade.blocksGame and C.CollectionTrade.blocksGame(o) then
        local t=C.CollectionTrade.state(o)
        card(19,70,626,466,"203846")
        label(27,86,610,42,L("收藏品交换处理中","Collectible exchange in progress"),gold,head)
        image(258,153,148,148,"crest","E8C98B",1,5)
        label(35,319,594,43,t and t.peer or "",ivory,bold)
        label(39,374,586,95,L("请继续交换或在允许时取消。待双方核对结果后即可开始新的对局。","Resume or cancel the exchange when permitted. Start a new match after the trade is resolved."),muted,body)
        button(26,553,612,50,L("查看当前交换","Resume current exchange"),function() sub("collectionTrade") end,true)
        return
    end
    card(19,70,626,174,"203846")
    card(19,262,626,267,"1D303C")
    label(27,78,380,32,L("选择玩法","Play"),gold,head,left)
    label(390,78,238,32,L("十六款桌游","16 CLASSIC GAMES"),mint,sm,right)
    button(26,132,295,45,L("单人 / 双人游戏","Solo / Two-player games"),function() sub("soloCatalog") end,true)
    button(335,132,301,45,L("观战队伍对局","Watch a match"),function() o:watch() end)
    button(26,188,612,42,L("多人桌游 · 独立房间","Multiplayer party rooms"),function() sub("partyCatalog") end,true)
    label(26,232,612,20,L("经典棋盘 · 益智游戏 · 扑克牌 · 麻将 · 派对游戏",
        "Board games • Puzzles • Cards • Mahjong • Party games"),muted,sm)
    rule(252)
    label(27,269,440,32,L("邀请一名队友","Invite a group member")..(o.prefGame and (" · "..gameName(o.prefGame)) or ""),gold,bold,left)
    local active={}
    for _,u in ipairs(o.group) do if not C.same(u.name,o.me) and not u.block then active[#active+1]=u end end
    if o.pendingGroup then
        label(26,347,612,65,L("等待加入队伍","Waiting for group member").."\n"..o.pendingGroup.name,ivory,head)
        button(212,447,240,40,L("取消邀请流程","Stop waiting"),function() o.pendingGroup=nil o:notify() end)
    elseif not o.wire or #active==0 then
        local what=not o.wire and msg("needLib") or L("尚无可邀请的队友。","No other eligible players in your group.")
        label(44,324,575,62,what,ivory)
        label(44,404,575,78,L("长按 F 选择「游玩小游戏」，或在聊天框输入\n/czgame @玩家账号",
            "Hold F and select Play Mini Games, or type\n/czgame @account"),muted)
    else
        local page=min(o.page or 1,math.ceil(#active/10))
        local start=(page-1)*10
        if #active>10 then
            button(476,267,70,33,"<",page>1 and function() o.page=page-1 o.dirty=true end or nil)
            button(552,267,70,33,">",start+10<#active and function() o.page=page+1 o.dirty=true end or nil)
        end
        for n=0,9 do
            local u=active[start+n+1]
            if u then
                local state=o.wire:presence(u.name)
                local suffix=state==C.wireVersion and "  [OK]" or state and "  !" or "  ?"
                button(26+n%2*309,315+floor(n/2)*41,301,35,u.name..suffix,u.online and (not state or state==C.wireVersion) and function() o:invite(u.name) end or nil)
            end
        end
    end
    if C.CollectionUI and C.Collection then
        local tickets=C.Collection.tickets(o)
        button(26,533,295,38,L("收藏图鉴","Collection book").."  ·  "..tickets..L(" 券"," tickets"),function() sub("collection") end,true)
        button(335,533,301,38,L("收藏品交换","Collectible exchange"),function() sub("collectionTrade") end,true)
        button(26,579,196,35,L("战绩与历史","Match history"),function() sub("history") end)
        button(230,579,196,35,L("游戏规则","Rules guide"),function() o.guidePage=0; sub("guide") end)
        button(434,579,202,35,L("插件设置","Preferences"),function() sub("settings") end)
        label(18,620,628,28,o.notice~="" and msg(o.notice) or L("OK 兼容 · ! 旧版 · ? 未确认。联机需 LibGroupBroadcast。","OK Compatible / ! Old / ? Unknown. Multiplayer needs LibGroupBroadcast."),o.notice~="" and red or muted,sm)
    else
        button(26,543,196,40,L("战绩与历史","Match history"),function() sub("history") end)
        button(230,543,196,40,L("游戏规则","Rules guide"),function() o.guidePage=0; sub("guide") end)
        button(434,543,202,40,L("插件设置","Preferences"),function() sub("settings") end)
        if o.notice=="" then
            label(18,602,628,40,L("OK 兼容  ·  ! 旧版  ·  ? 未确认。双方需启用 LibGroupBroadcast。",
                "OK Compatible  /  ! Old  /  ? Unknown. Both need LibGroupBroadcast."),muted)
        else footer() end
    end
end
-- Read-only guide uses a separate page cursor, never touches game state.
local function guide()
    local pages=C.RulesGuide
    local page=max(0,min(#pages,tonumber(o.guidePage) or 0))
    local function go(n) o.guidePage=n; o.dirty=true end
    if page==0 then
        label(27,78,610,36,L("掌握玩法","Learn to play"),gold,head,left)
        label(27,118,610,30,L("点击条目查看详细规则及操作说明。","Select a topic to read the rules and controls."),muted,body,left)
        local per=10
        local pg=max(1,min(o.guideIndex or 1,ceil(#pages/per)))
        for j=1,per do
            local i=(pg-1)*per+j
            local p=pages[i]
            if p then
                local x=j%2==1 and 26 or 335
                local y=156+floor((j-1)/2)*71
                local n=i
                button(x,y,301,56,string.format("%02d   %s",i,tr(p.short)),function() go(n) end)
            end
        end
        button(26,520,124,36,"<",pg>1 and function() o.guideIndex=pg-1;o.dirty=true end or nil)
        label(156,520,352,36,pg.." / "..ceil(#pages/per),muted)
        button(514,520,124,36,">",pg<ceil(#pages/per) and function() o.guideIndex=pg+1;o.dirty=true end or nil)
    else
        local p=pages[page]
        label(28,73,608,41,tr(p.title),gold,head,left)
        rule(122)
        for i,row in ipairs(p.sections) do
            local y=137+(i-1)*109
            rect(26,y,612,101,"32413D",.25,2)
            rect(26,y,3,101,i%2==1 and gold or mint,.6,3)
            label(40,y+3,584,25,tr(row.title),gold,bold,left)
            label(40,y+29,584,69,tr(row.text),ivory,body,left)
        end
    end
    button(26,604,126,36,L("目录","Contents"),page>0 and function() go(0) end or nil,page==0)
    button(165,604,86,36,"<",page>1 and function() go(page-1) end or page==1 and function() go(0) end or nil)
    label(260,604,140,36,tostring(page).." / "..#pages,muted)
    button(410,604,86,36,">",page<#pages and function() go(page+1) end or nil)
    button(509,604,127,36,L("返回大厅","Back to hall"),back)
end
local function history()
    card(20,78,624,100,"243846")
    local function stat(k)
        local s=(o.records or o.sv).stats[k] or {w=0,d=0,l=0}
        local n=s.w+s.l+s.d
        return string.format(L("%d 胜  ·  %d 和  ·  %d 负     胜率 %d%%","%d W   /   %d D   /   %d L      %d%% wins"),s.w,s.d,s.l,n==0 and 0 or floor(s.w*100/n+0.5))
    end
    for i,k in ipairs({"total","practice"}) do
        label(27,69+i*33,184,30,i==1 and L("联机战绩","Multiplayer") or L("单人练习","Practice"),gold,bold,left)
        label(210,69+i*33,426,30,stat(k),ivory,body,right)
    end
    rule(182)
    local all=(o.records or o.sv).history
    local list={}
    if o.view=="history" then list=all else
        for k,v in pairs((o.records or o.sv).stats) do
            if k~="practice" and k~="total" then list[#list+1]=k end
        end
        table.sort(list)
    end
    button(26,199,296,35,L("最近 60 场","Last 60 matches"),function() sub("history") end,o.view=="history")
    button(335,199,301,35,L("对手交战记录","Head-to-head"),function() sub("players") end,o.view=="players")
    local page=o.page or 1
    local pages=max(1,ceil(#list/8))
    if #list==0 then label(27,340,610,46,L("暂无记录","No matches yet"),muted) end
    for i=1,8 do
        local n=(page-1)*8+i
        local entry=list[n]
        if entry then
            local y=210+i*41
            if i%2==1 then rect(24,y,616,38,"ADB39F",.045,1) end
            if type(entry)=="string" then
                label(35,y,250,38,entry,gold,body,left)
                label(278,y,348,38,stat(entry),ivory,body,right)
            else
                local r=entry.outcome
                label(35,y,238,38,entry.vs=="CPU" and aiName() or entry.vs,ivory,body,left)
                label(266,y,231,38,gameName(entry.game),muted,body,left)
                label(488,y,65,38,r=="w" and L("胜","Win") or r=="d" and L("和","Draw") or L("负","Loss"),
                    r=="w" and mint or r=="d" and gold or red,body,right)
                if entry.final or entry.rounds or entry.fleetLog then button(558,y+2,72,32,L("回放","Replay"),function() o.replay=entry; o.replayIndex=1; sub("replay") end) end
            end
        end
    end
    button(27,604,80,34,"<",page>1 and function() o.page=page-1 o.dirty=true end or nil)
    label(112,604,95,34,page.." / "..pages,muted)
    button(214,604,80,34,">",page<pages and function() o.page=page+1 o.dirty=true end or nil)
    button(445,604,190,34,L("返回","Back"),back)
end
function C.support(l)
    if l==1 then return "建议或错误反馈可在游戏内写信给 @CZminus（PC/NA）。" end
    return "Feedback and bug reports: @CZminus (PC/NA)."
end
-- Passive, voluntary information only; never opens or sends mail, and no game benefits.
function C.donation(l)
    if l==1 then return "自愿支持：可手动邮寄游戏金币给 @CZminus（PC/NA）。\n所有功能免费，捐赠不提供任何额外权益。" end
    return "Optional gold gifts: mail @CZminus manually (PC/NA).\nAll features are free; donations grant no benefits."
end
function C.settingRows(l)
    local zh=l==1
    return {
        {"language",zh and "语言" or "Language",{zh and "跟随游戏" or "Automatic","中文","English"}},
        {"invites",zh and "允许邀请" or "Invitations",zh and {"所有队友","仅好友","全部拒绝"} or {"Group","Friends","Off"}},
        {"level",zh and "电脑难度" or "Computer level",zh and {"入门","标准","进阶"} or {"Easy","Normal","Advanced"}},
        {"scale",zh and "窗口大小" or "Window size",70,300,5},
        {"opacity",zh and "背景不透明度" or "Background opacity",45,100,5},
        {"minimize",zh and "战斗时自动最小化" or "Minimize in combat"},
        {"spectators",zh and "允许队友观战" or "Allow spectators"},
        {"radial",zh and "长按 F 显示入口" or "Show on F wheel"},
        {"theme",zh and "棋盘主题" or "Board theme",zh and {"经典","古典","夜光"} or {"Classic","Parchment","Night"}},
        {"sound",zh and "提示音效" or "Game sounds"},
        {"hudShortcut",zh and "显示屏幕快捷按钮" or "Show screen shortcut"},
        {"skinEffects",zh and "传说皮肤动态特效" or "Legendary skin effects"},
    }
end
local function settings()
    local sv=o.sv
    label(26,70,608,52,C.support(lang),gold,body,left)
    rule(126)
    for i,row in ipairs(C.settingRows(lang)) do
        local y=134+(i-1)*34
        if i%2==1 then bevel(22,y-1,620,33,"22343F",.54,1) end
        local k=row[1]
        label(29,y,235,32,row[2],ivory,body,left)
        local function change(v)
            if k=="scale" then v=C.scaleValue(v);o.recenter=true end
            sv[k]=v
            o.dirty=true
        end
        if type(row[3])=="table" then
            for j=1,3 do
                local idx=j
                button(273+(j-1)*122,y,116,32,row[3][idx],function() change(idx) end,sv[k]==idx)
            end
        elseif row[3] then
            if k=="scale" then
                local value=C.scaleValue(sv[k])
                local fit=floor((U.effectiveScale or value/100)*100+.5)
                local desc=tostring(value).."%"
                if fit<value then desc=tostring(value).."/"..fit.."%" end
                button(273,y,58,32,"−25",value>70 and function() change(value-25) end or nil)
                button(336,y,43,32,"−",value>70 and function() change(value-5) end or nil)
                -- Click the percentage to restore the 100% default.
                button(384,y,142,32,desc,function() change(100) end,true)
                button(531,y,43,32,"+",value<300 and function() change(value+5) end or nil)
                button(579,y,54,32,"+25",value<300 and function() change(value+25) end or nil)
            else
                button(273,y,89,32,"−",function() change(max(row[3],sv[k]-row[5])) end)
                label(374,y,158,32,tostring(sv[k]).."%",gold,bold)
                button(544,y,89,32,"+",function() change(min(row[4],sv[k]+row[5])) end)
            end
        else
            button(273,y,176,32,L("开","On"),function() change(true) end,sv[k]==true)
            button(455,y,178,32,L("关","Off"),function() change(false) end,sv[k]==false)
        end
    end
    label(29,552,606,43,C.donation(lang),muted,sm,left)
    button(28,605,234,37,L("重置位置","Reset position"),function() sv.x=nil sv.y=nil if C.HUD then C.HUD.reset(o) end o.recenter=true o.dirty=true end)
    button(445,605,188,37,L("返回","Back"),back,true)
end
local function waiting()
    local incoming=o.phase=="incoming"
    local watch=o.phase=="watch" or o.phase=="catchup"
    card(35,83,594,471,"1C303D")
    image(276,97,112,112,"v_ripple",gold,.33,3)
    image(286,107,92,92,"crest")
    label(26,217,612,50,watch and (o.phase=="catchup" and L("同步棋盘","Loading board") or L("等待观战","Waiting to spectate")) or o.peer,gold,big)
    local desc=watch and L("双方允许时可加入当前公开棋盘；猜拳、海战棋请等待下一局。\n观战者不能落子。",
        "Join an ongoing public board game with permission from both players. For RPS or Sea Battle, wait for the next match.")
        or (incoming and L("邀请你进入小游戏准备房间。","invites you to a game room.")
            or L("正在等待对方接受小游戏邀请…","Waiting for the other player to accept…"))
    if o.phase=="catchup" then desc=L("正在重建当前棋盘…","Rebuilding the current board…").."  "..tostring(#(o.watchLoad.path or {})).." / "..tostring(o.watchLoad.meta and o.watchLoad.meta[3] or "?") end
    label(60,288,544,115,desc,ivory,bold)
    if not watch then label(32,405,600,42,function() return clock((o.waitEnd or o.now)-o.now) end,muted,bold) end
    if incoming then
        button(74,495,243,44,L("拒绝","Decline"),function() o:answerInvite(false) end)
        button(348,495,243,44,L("接受邀请","Accept invite"),function() o:answerInvite(true) end,true)
    else button(216,495,232,44,L("取消","Cancel"),function() o:leave(false) end) end
end
local function lobby()
    local host=o.host and not o.starting
    for seat=1,2 do
        local x=seat==1 and 25 or 345
        card(x,70,294,88,o.ready[seat] and "34574F" or "263F4D")
        label(x,71,294,27,seat==1 and (o.game==5 and L("房主","Host") or L("房主","Host")) or L("对手","Opponent"),gold,body)
        label(x,101,294,31,person(seat),ivory,head)
        label(x,133,294,24,o.ready[seat] and L("已准备","Ready") or L("未准备","Not ready"),o.ready[seat] and mint or muted)
    end
    rule(168)
    label(26,181,610,32,host and L("选择游戏","Choose a game") or L("房主选择游戏","Host selects the game"),gold,bold,left)
    for i=1,#C.names do
        local n=i
        local row=i<=4 and 0 or 1
        local spacing=154
        button(26+(i-1-row*4)*spacing,220+row*45,spacing-6,39,gameName(i),
            host and function() o:change("game",n) end or nil,o.game==i)
    end
    button(488,265,148,39,L("斗地主","Fight the King"),host and function() C.DDZTables.open(o) end or nil,true)
    local rps=o.game==5
    label(26,320,612,28,rps and L("胜负规则  ·  平局重赛","Match format  /  Ties replay") or L("每回合限时","Time per turn"),gold,bold,left)
    for i=1,(rps and 3 or 4) do
        local n=i
        local w=rps and 206 or 154
        button(26+(i-1)*w,355,w-6,36,rps and series(i) or limit(i),
            host and function() o:change(rps and "series" or "clock",n) end or nil,(rps and o.series or o.clock)==i)
    end
    label(26,400,610,28,rps and L("双方同时出招","Simultaneous choices") or L("先手顺序","First player"),gold,bold,left)
    if not rps then
        for i=1,4 do
            local n=i
            button(26+(i-1)*154,430,148,32,firstChoice(i),host and function() o:change("first",n) end or nil,o.first==i)
        end
    end
    if o.ai and not rps then
        label(26,465,610,25,L("电脑难度","Computer level"),gold,bold,left)
        for j,n in ipairs(C.settingRows(lang)[3][3]) do local v=j; button(26+(j-1)*206,490,200,32,n,function() o.sv.level=v;o:clearReady() end,o.sv.level==j) end
    end
    local hint=o.game==5 and L("每轮 5 秒选招，超时随机出招。","5 seconds per throw. Timeout picks randomly.")
        or L("邀请者为初始房主。更改规则后需要重新准备。","The inviter hosts first. Changes reset readiness.")
    if o.ai then hint=L("选择游戏后点击开始。难度可在设置里调整。","Choose a game and start. Set difficulty in Preferences.") end
    if o.starting then hint=L("等待双方确认开局…","Synchronizing start…") end
    if o.paused then hint=L("战斗或连接暂停","Paused for combat or connection") end
    if o.notice~="" then hint=msg(o.notice) end
    label(22,o.ai and not rps and 522 or 493,620,o.ai and not rps and 28 or 46,hint,o.notice~="" and red or muted)
    rule(550)
    if o.ai then
        button(26,580,220,44,L("返回","Back"),function() o:leave(false) end)
        button(323,580,311,44,L("开始练习","Start practice"),function() o.ready[1]=true o:start() end,true)
    else
        local txt=o.ready[o.seat] and L("取消准备","Unready") or L("准备","Ready")
        button(26,580,177,44,L("转让房主","Pass host"),host and function() confirm("pass") end or nil)
        button(211,580,229,44,txt,not o.starting and function() o:toggleReady() end or nil,true)
        button(448,580,184,44,L("开始游戏","Start match"),host and o:canStart() and function() o:start() end or nil,host and o:canStart())
    end
end
local function chooseCell(i)
    if o.phase~="play" or o.viewer or not o.board or o.board.turn~=o.seat or o.paused or
        o.ask or o.now<o.began or o.modal then return end
    local s=o.board
    if s.k==2 then
        if C.Chess.color(s.b[i])==o.seat then
            if o.selected==i then o.selected=nil else o.selected=i end
            o.dirty=true
        elseif o.selected then
            for _,m in ipairs(B.moves(s)) do
                if m[1]==o.selected and m[2]==i then
                    if m[3]>0 then
                        o.modal={key="promote",from=o.selected,to=i}
                        o.dirty=true
                    else o:play(m) end
                    return
                end
            end
        end
    else
        local dest=B.drop(s,i)
        if dest then o:play({dest}) end
    end
end
local function fleetBoard()
    local f=o.fleet
    local first=o.seat or 1
    local current=f.log and f.log[#f.log]
    if o.phase=="play" then
        local ply=o.board.ply
        if fleetSeen and fleetSeen.f==f and ply==fleetSeen.ply+1 and current then
            fleetMotion={start=frameTime(),shot=current}
        elseif not fleetSeen or fleetSeen.f~=f or ply~=fleetSeen.ply then fleetMotion=nil end
        fleetSeen={f=f,ply=ply}
    end
    for side=1,2 do
        local owner=side==1 and first or 3-first
        local x0=side==1 and 26 or 350
        local name=o.viewer and person(owner) or side==1 and L("己方舰队","Your fleet") or L("敌方海域","Enemy waters")
        local reveal=o.phase=="result" and o.reason=="fleet"
        local show=reveal or o.seat==owner
        card(x0,142,286,42,side==1 and "27514F" or "364653")
        label(x0,145,288,38,name.."   ·   "..(7-f.hits[3-owner]).." / 7",side==1 and mint or gold,bold)
        boardFrame(x0,198,286,286)
        for i=1,36 do
            local cell=i
            local x=x0+(i-1)%6*48
            local y=198+floor((i-1)/6)*48
            local visible=show and f.fleet[owner] and f.fleet[owner][i]
            local state=f.shots[3-owner][i]
            local col=state==2 and "9A5142" or visible and "527E72" or ((i+floor((i-1)/6))%2==0 and "2C5269" or "23465D")
            tile(x,y,46,46,col,1,4)
            if visible then image(x+2,y+2,42,42,"v_ship",nil,state and .60 or 1,5) end
            if state then
                local marker=image(x+4,y+4,38,38,state==2 and "cross" or "dot",state==2 and "FFD0AD" or "9FD9ED",1,6)
                local a=fleetMotion
                if o.phase=="play" and a and a.shot.seat==3-owner and a.shot.cell==i and frameTime()-a.start<.46 then
                    arrive(marker,x+4,y+4,38,38,a.start,.38,.4)
                    local ripple=image(x+5,y+5,36,36,"v_ripple",state==2 and "F6AA76" or "A9E7FF",1,7)
                    motion(a.start,.46,function(t)
                        local size=16+33*easeOut(t)
                        position(ripple,x+(46-size)/2,y+(46-size)/2,size,size)
                        ripple:SetAlpha((1-t)*.95)
                    end)
                end
            end
            if f.pending==i and o.board.turn==3-owner then image(x,y,46,46,"ring",nil,1,7) end
            if side==2 and not state and not o.viewer and o.phase=="play" and o.board.turn==o.seat then
                area(x,y,46,46,function() o:shoot(cell) end,rect(x,y,46,46,ivory,0,4))
            end
        end
    end
    label(23,503,618,66,L("每方随机放置 3 艘舰船，占 3、2、2 格。轮流点击敌方海域。\n叉号表示击中，圆点表示落空。先命中全部 7 格者获胜。",
        "Three ships per side (3, 2, 2). Fire once per turn on enemy waters.\nCross = hit. Dot = miss. Hit all seven sections to win."),muted)
end
local function board()
    if o.game==7 then return fleetBoard() end
    local s=o.board
    local sizes={[1]=30,[2]=56,[3]=138,[4]=56,[6]=64}
    local sz=sizes[s.k]
    local w,h=sz*s.w,sz*s.h
    local ox,oy=(W-w)/2,342-h/2
    local theme=o.sv.theme or 1
    local flip=s.k==2 and o.seat==2
    local legal={}
    if o.phase=="play" and (s.k==4 or (s.k==2 and o.selected)) then
        for _,m in ipairs(B.moves(s)) do
            if s.k==4 then legal[m[1]]=true elseif m[1]==o.selected then legal[m[2]]=true end
        end
    end
    -- Keep a read-only snapshot of the previous rendered position. Moves can arrive
    -- over the network or from AI; detect by accepted ply, not by mouse input.
    if o.phase=="play" then
        if boardSeen and boardSeen.k==s.k and boardSeen.state~=s and s.ply==boardSeen.state.ply+1 then
            boardMotion={state=s,previous=boardSeen.state,start=frameTime()}
        elseif not boardSeen or boardSeen.state~=s then boardMotion=nil end
        boardSeen={k=s.k,state=s}
    end
    local action=o.phase=="play" and boardMotion and boardMotion.state==s and boardMotion
    boardFrame(ox,oy,w,h)
    if s.k==1 then
        image(ox,oy,w,h,"v_wood",({"CDA36C","E2C89B","526E7A"})[theme],1,3)
        for n=0,14 do
            rect(ox+15,oy+15+n*sz,w-30,1,"675233",1,4)
            rect(ox+15+n*sz,oy+15,1,h-30,"675233",1,4)
        end
        for _,n in ipairs({3,7,11}) do for _,j in ipairs({3,7,11}) do
            if n~=7 and j~=7 or n==7 and j==7 then rect(ox+13+n*sz,oy+13+j*sz,5,5,"574022",1,4) end
        end end
    end
    for vis=1,s.w*s.h do
        local i=flip and 65-vis or vis
        local x,y=B.xy(s,vis)
        local a,b=ox+(x-1)*sz,oy+(y-1)*sz
        local p=s.b[i]
        if s.k==2 then
            local col=(x+y)%2==0 and ({"D5BD94","E8D5AE","91BCCB"})[theme] or ({"637674","95653D","29445F"})[theme]
            if i==o.selected then col="F7C35E" elseif s.last==i or s.from==i then col="B1AC6B" end
            if s.check and p==(s.turn==1 and 6 or -6) then col="BA5948" end
            tile(a,b,sz,sz,col,1,4)
            if y==8 then label(a,oy+h+4,sz,17,string.char(flip and 105-x or 96+x),muted,sm) end
            if x==1 then label(ox-25,b,20,sz,tostring(flip and y or 9-y),muted,sm) end
        elseif s.k~=1 then
            local col=theme==2 and "876745" or theme==3 and "2D496A" or (s.k==4 and "366853" or s.k==6 and "38647B" or "2B434F")
            tile(a+1,b+1,sz-2,sz-2,col,1,4)
            if s.k==6 then image(a+3,b+3,sz-6,sz-6,"v_well","85A6C2",1,5) end
        end
        if s.win and s.win[i] then
            rect(a+1,b+1,sz-2,sz-2,"F6C364",.38,5)
            image(a+2,b+2,sz-4,sz-4,"ring",gold,.92,7)
        end
        if p then
            local art
            if s.k==2 then art=(p>0 and "w" or "b")..math.abs(p)
            elseif s.k==3 then art=p==1 and "cross" or "circle"
            else art=p==1 and "bstone" or "wstone" end
            local margin=s.k==3 and 14 or (s.k==1 and 0 or 2)
            local tx,ty,tw=a+margin,b+margin,sz-margin*2
            local origin=nil
            if action and s.k==2 then
                if i==s.last then
                    origin=s.from
                elseif math.abs((action.previous.b[s.from] or 0))==6 and math.abs(s.last-s.from)==2 then
                    -- Animate the rook at the same time as the king when castling.
                    local direction=s.last>s.from and 1 or -1
                    if i==s.from+direction then origin=s.from+(direction==1 and 3 or -4) end
                end
            end
            local moving=origin or (action and i==s.last and s.k~=2)
            local piece=image(tx,ty,tw,tw,art,nil,1,moving and 8 or 6)
            if action and frameTime()-action.start<.5 then
                if origin then
                    local source=flip and 65-origin or origin
                    local ax,ay=B.xy(s,source)
                    local sx,sy=ox+(ax-1)*sz+margin,oy+(ay-1)*sz+margin
                    local dur=min(.39,.19+.035*(math.abs(ax-x)+math.abs(ay-y)))
                    motion(action.start,dur,function(t)
                        local k=smooth(t)
                        local lift=math.sin(math.pi*t)*3.5
                        position(piece,sx+(tx-sx)*k-lift*.18,sy+(ty-sy)*k-lift,tw,tw)
                    end)
                elseif s.k==6 and i==s.last then
                    -- Drop the chip from the first visible row into the selected slot.
                    local sy=oy+margin
                    motion(action.start,.40,function(t)
                        local k=t*t
                        local bounce=math.sin(t*math.pi*3)*math.max(0,t-.71)*5
                        position(piece,tx,sy+(ty-sy)*k-bounce,tw,tw)
                    end)
                elseif s.k==4 and i~=s.last and action.previous.b[i] and action.previous.b[i]~=p then
                    local oldArt=action.previous.b[i]==1 and "bstone" or "wstone"
                    motion(action.start,.34,function(t)
                        local sw=max(2,tw*math.abs(math.cos(math.pi*t)))
                        texture(piece,t<.5 and oldArt or art)
                        position(piece,tx+(tw-sw)/2,ty,sw,tw)
                    end)
                elseif i==s.last and s.k~=2 then
                    arrive(piece,tx,ty,tw,tw,action.start,.29,.42)
                end
            end
        end
        if i==s.last and s.k~=2 then
            image(a,b,sz,sz,"ring",nil,1,7)
            if s.k==1 then image(a+6,b+6,sz-12,sz-12,"dot","BB4C28",1,8) end
        end
        if legal[i] then
            if p then image(a,b,sz,sz,"ring",nil,1,7)
            else image(a,b,sz,sz,"dot",s.k==2 and "344A38" or "C3D596",.88,6) end
        end
        if not o.viewer and o.phase=="play" and s.turn==o.seat then
            area(a,b,sz,sz,function() chooseCell(i) end,rect(a,b,sz,sz,"FFFFFF",0,8),.2)
        end
    end
    local function role(n)
        if s.k==2 then return n==1 and L("白","White") or L("黑","Black") end
        if s.k==3 then return n==1 and "X" or "O" end
        return n==1 and L("黑","Black") or L("白","White")
    end
    for n=1,2 do
        local x=n==1 and 8 or 566
        local col=s.turn==n and gold or muted
        card(x+2,218,86,182,s.turn==n and "405F5F" or "233542")
        image(x+30,230,30,30,s.k==2 and (n==1 and "w6" or "b6") or s.k==3 and (n==1 and "cross" or "circle") or (n==1 and "bstone" or "wstone"))
        label(x,264,90,28,role(n),col,bold)
        if s.k==4 then local a,b=B.score(s) label(x,297,90,28,tostring(n==1 and a or b),col,head) end
        if not o.viewer and n==o.seat then label(x,334,90,25,L("你","You"),mint) end
        if s.turn==n and o.phase=="play" then image(x+35,374,20,20,"star") end
    end
end
local function replay()
    local row=o.replay
    if not row or not (row.final or row.rounds or row.fleetLog) then back();return end
    local total=row.rounds and max(1,#row.rounds) or row.fleetLog and (#row.fleetLog+1) or (#(row.moves or {})+1)
    local n=max(1,min(o.replayIndex or 1,total))
    local oldBoard,oldGame,oldSeat,oldViewer,oldPhase,oldFleet,oldWatch,oldReason=o.board,o.game,o.seat,o.viewer,o.phase,o.fleet,o.watchNames,o.reason
    o.game,o.seat,o.viewer,o.phase=row.game,row.seat,true,"replay"
    o.watchNames=row.seat==1 and {o.me,row.vs} or {row.vs,o.me}
    if row.rounds then
        local r=row.rounds[n]
        local hand={L("石头","Rock"),L("剪刀","Scissors"),L("布","Paper")}
        if r then
            for i,h in ipairs({r.a,r.b}) do local x=i==1 and 78 or 386;image(x+22,221,156,156,"hand"..h);label(x,392,200,34,hand[h],ivory,bold) end
            label(32,131,600,37,r.score[1].." — "..r.score[2],gold,head)
            label(24,470,616,55,r.winner==0 and L("平局","Tie") or person(r.winner)..L(" 赢得本轮"," wins round"),mint,head)
        else label(24,275,616,80,L("没有完成出招的回合","No completed rounds"),muted,head) end
    elseif row.fleetLog then
        o.board=B.new(7);o.fleet={shots={{},{}},hits={0,0},fleet={}}
        for i=1,n-1 do local x=row.fleetLog[i];o.fleet.shots[x.seat][x.cell]=x.status;if x.status==2 then o.fleet.hits[x.seat]=o.fleet.hits[x.seat]+1 end;o.board.turn=3-x.seat end
        if n==total and row.fleetFinal then o.fleet.fleet=row.fleetFinal;o.phase,o.reason="result","fleet" end
        fleetBoard()
    else
        o.board=(row.moves or {})[n] or row.final
        board()
    end
    o.board,o.game,o.seat,o.viewer,o.phase,o.fleet,o.watchNames,o.reason=oldBoard,oldGame,oldSeat,oldViewer,oldPhase,oldFleet,oldWatch,oldReason
    label(26,65,612,38,gameName(row.game).."  ·  "..row.vs.."  ·  "..n.." / "..total,gold,bold)
    button(26,600,148,36,L("上一步","Previous"),n>1 and function() o.replayIndex=n-1;o.dirty=true end or nil)
    button(185,600,148,36,L("下一步","Next"),n<total and function() o.replayIndex=n+1;o.dirty=true end or nil)
    button(344,600,148,36,L("最后一步","Last"),function() o.replayIndex=total;o.dirty=true end)
    button(503,600,135,36,L("返回","Back"),function() sub("history") end)
end
local function status()
    if o.absence then return L("等待重连 ","Reconnecting ")..clock(o.absence.remaining) end
    if o.paused then return L("战斗暂停","Combat pause") end
    if o.ask then return L("请求中  ·  暂停计时","Request  /  Clock paused") end
    if o.now<o.began then return L("即将开始  ","Starts in  ")..ceil(o.began-o.now) end
    if o.fleet and o.fleet.waiting then return L("同步中…","Syncing…") end
    if o.game==5 then
        local r=o.rps
        if r.stage=="show" then return L("本轮结束","Round over") end
        if r.stage=="count" then return L("即将揭晓","Revealing") end
        if r.stage=="locked" then return L("等待校验","Verifying") end
        if o.now>=r.untilTime then return L("同步中…","Syncing…") end
        return L("第 ","Round ")..r.n..L(" 轮   ·   ","   /   ")..clock(r.untilTime-o.now)
    end
    local t=o.viewer and (o.board.turn==1 and L("先手回合","First side") or L("后手回合","Second side"))
        or (o.board.turn==o.seat and L("你的回合","Your turn") or L("对方回合","Their turn"))
    return t.."  ·  "..(o.clockEnd and clock(o.clockEnd-o.now) or limit(1))
end
local function hands()
    local r=o.rps
    if C.CollectionSkin and C.CollectionSkin.item(o,"rps","table") then
        image(20,192,624,307,C.CollectionSkin.texture(o,"rps","table","genericboard"),nil,.84,1)
    end
    if not rpsSeen or rpsSeen.r~=r or rpsSeen.n~=r.n or rpsSeen.stage~=r.stage then
        rpsMotion={start=frameTime()}
        rpsSeen={r=r,n=r.n,stage=r.stage}
    end
    local a=rpsMotion
    local names={L("石头","Rock"),L("剪刀","Scissors"),L("布","Paper")}
    label(32,131,600,37,series(o.series).."    ·    "..o.scores[1].."   —   "..o.scores[2],gold,head)
    rule(183)
    if r.stage=="show" then
        for i=1,2 do
            local x=i==1 and 78 or 386
            local v=r.hands[i]
            if v then
                card(x,205,200,233,r.win==i and "45685B" or "29414F")
                local hand=image(x+22,221,156,156,"hand"..v,nil,1,6)
                if a and frameTime()-a.start<.4 then arrive(hand,x+22,221,156,156,a.start,.38,.48) end
                label(x,392,200,34,names[v],ivory,bold)
            end
        end
        local result=r.win==0 and L("平局 · 重赛","Tie  /  Play again") or (person(r.win)..L(" 赢得本轮"," takes the round"))
        label(22,470,620,62,result,mint,head)
    elseif r.stage=="locked" then
        image(296,228,72,72,"crest")
        label(36,320,592,100,L("双方已锁定出招，等待校验…","Both choices locked. Verifying…"),gold,head)
    elseif r.stage=="count" then
        local pulse=image(288,220,88,88,"v_ripple",gold,.5,3)
        local crest=image(296,228,72,72,"crest")
        local stamp=a and a.start or frameTime()
        motion(stamp,3.2,function(t)
            local wave=.5+.5*math.sin(t*3.2*math.pi*2)
            local d=72+wave*10
            position(crest,332-d/2,264-d/2,d,d)
            local size=88+wave*20
            position(pulse,332-size/2,264-size/2,size,size)
            pulse:SetAlpha(.19+.38*wave)
        end)
        label(50,312,564,105,function()
            local n=ceil(r.showAt-o.now)
            if n>0 and n~=r.lastBeep then r.lastBeep=n; if not o.viewer and o.sv.sound and PlaySound and SOUNDS and SOUNDS.DEFAULT_CLICK then PlaySound(SOUNDS.DEFAULT_CLICK) end end
            return n>0 and tostring(n) or "…"
        end,ivory,"ZoFontCallout3")
        label(36,455,592,50,L("双方已锁定出招","Both choices locked"),gold,bold)
    else
        for i=1,3 do
            local n=i
            local x=37+(i-1)*201
            local on=not o.viewer and not r.mine
            local function pick() o:choose(n) end
            card(x,231,187,218,r.mine==n and "665736" or "2B4252")
            if r.mine==n then rect(x+2,233,183,2,gold,.95,4) end
            local hand=image(x+24,248,139,139,"hand"..i,nil,(r.mine and r.mine~=i) and .36 or 1,6)
            if a and frameTime()-a.start<.32 and not r.mine then arrive(hand,x+24,248,139,139,a.start,.30,.72) end
            button(x,402,187,42,names[i],on and pick or nil,r.mine==i)
            if on then area(x,232,187,165,pick,rect(x,232,187,165,gold,0,3)) end
        end
        label(34,485,596,59,function()
            if o.viewer then return L("等待双方出招","Waiting for both players") end
            if r.mine then return r.auto and L("已随机出招，等待对方。","Random pick locked. Waiting…") or L("已锁定，等待对方。","Locked. Waiting for opponent…") end
            return L("在 5 秒内出招，超时自动随机选择。","Choose within 5 seconds. No choice means a random throw.")
        end,muted,body)
    end
end
local function match()
    local turn=o.game~=5 and o.board and o.board.turn or nil
    card(17,64,205,45,turn==1 and "675438" or "263D49")
    card(222,64,220,45,turn and turn==o.seat and "61543A" or "40574D")
    card(442,64,205,45,turn==2 and "675438" or "263D49")
    if turn then
        local x=turn==1 and 17 or 442
        rect(x,64,205,2,gold,1,4);rect(x,107,205,2,gold,.8,4)
    end
    label(18,68,208,39,person(1),o.seat==1 and mint or ivory,body,left)
    label(217,68,230,39,status,gold,bold)
    label(438,68,208,39,person(2),o.seat==2 and mint or ivory,body,right)
    if o.game==5 then hands() else board() end
    if o.viewer then
        label(20,599,385,39,L("观战模式  ·  只读","Spectator  /  Read only"),muted,body,left)
        button(460,599,178,39,L("退出观战","Stop watching"),function() o:leave(false) end)
    elseif o.ask then
        local t=o.ask.kind==2 and L("悔棋","Undo") or L("和棋","Draw")
        if o.ask.mine then label(20,600,620,39,L("等待对方回应  ·  ","Waiting for response  /  ")..t,muted)
        else
            label(22,598,290,42,L("对方请求","Request  /  ")..t,gold,bold,left)
            button(325,599,148,39,L("拒绝","Decline"),function() o:answer(false) end)
            button(489,599,148,39,L("同意","Accept"),function() o:answer(true) end,true)
        end
    else
        if o.game~=5 then
            button(22,599,128,39,L("悔棋","Undo"),#o.stack>0 and function() o:offer(2) end or nil)
            button(159,599,128,39,L("和棋","Draw"),function() o:offer(1) end)
        end
        local hint=gameName()
        if o.board.check then hint=L("将军！","Check!")
        elseif o.board.passed then hint=L("无棋可下，跳过","Pass")
        elseif o.notice~="" then hint=msg(o.notice) end
        label(294,597,200,43,hint,gold,body)
        button(504,599,136,39,L("投降","Resign"),function() confirm("resign") end,false,red)
    end
end
local function results()
    if o.view=="final" then
        board()
        button(222,600,220,36,L("返回结算","Back to result"),back,true)
        return
    end
    local draw=o.result==0
    local won=o.result and o.seat==o.result
    local title=not o.result and L("赛果未确认","Unconfirmed") or draw and L("平局","Draw") or
        o.viewer and (person(o.result)..L(" 获胜"," wins")) or won and L("胜利","Victory") or L("落败","Defeat")
    label(28,91,608,54,title,won and mint or (draw or o.viewer) and gold or red,big)
    local detail=msg(o.reason)
    if not o.result and o.reason=="gone" then detail=L("队伍中断，无法确认离开原因。","Group interrupted. Departure reason unknown.") end
    label(33,145,598,54,detail,ivory,body)
    if o.game==5 then
        local r=o.rps
        if r and r.stage=="show" then
            image(128,202,102,102,"hand"..r.hands[1])
            image(434,202,102,102,"hand"..r.hands[2])
        end
        label(233,228,198,49,o.scores[1].."   —   "..o.scores[2],gold,big)
    else
        local crest=image(292,201,80,80,"crest")
        if not resultMotion then resultMotion=frameTime() end
        if frameTime()-resultMotion<.42 then
            arrive(crest,292,201,80,80,resultMotion,.42,.50)
        end
        button(230,296,204,34,L("查看终局","Final board"),function() sub("final") end)
    end
    if o.game==5 then
        label(30,300,298,35,person(1),muted)
        label(336,300,298,35,person(2),muted)
    end
    rule(353)
    if o.settlement=="pending" then
        label(28,378,608,70,L("正在核对双方赛果…","Waiting for both players to confirm the result…"),gold,bold)
    elseif o.result==nil then
        label(28,378,608,70,L("本局不计入战绩。","This match will not be recorded."),muted,bold)
    else
        label(32,382,600,54,gameName().."    ·    "..L("对局结束","Match completed"),muted)
    end
    if o.againWanted then label(30,502,604,34,L("对方希望再来一局","Opponent requested a rematch"),mint) end
    if o.disconnected and o.result then label(30,505,604,32,L("已离开房间","Room closed"),muted) end
    button(26,565,276,45,L("返回大厅","Return to hall"),o.settlement~="pending" and function() o:leave(false) end or nil)
    if not o.viewer and not o.disconnected and o.settlement~="pending" then
        button(321,565,314,45,o.rematch and L("等待房主","Waiting for host") or L("再来一局","Rematch"),
               not o.rematch and function() o:rematchNow() end or nil,true)
    end
end
-- Standalone DDZ panel, separate from the original two-seat lobby.
local ddzMotion,ddzSeen,ddzRoom
local function ddzGuidePage()
    for i,p in ipairs(C.RulesGuide) do if p.short and p.short[1]=="斗地主" then return i end end
    return 1
end
local function ddzName(t,i)
    if t.seats[i]==0 then return L("电脑","Computer").." "..i end
    return C.DDZTables.nameFor(o,t.seats[i]) or L("队友","Teammate")
end
local function ddzKind(p)
    if not p then return "" end
    local n={single={"单张","Single"},pair={"对子","Pair"},triple={"三张","Triple"},triple1={"三带一","Triple + single"},triple2={"三带二","Triple + pair"},
        straight={"顺子","Straight"},pairs={"连对","Pair run"},plane={"飞机","Airplane"},plane1={"飞机带单","Airplane + singles"},plane2={"飞机带对","Airplane + pairs"},
        four1={"四带二","Four + singles"},four2={"四带两对","Four + pairs"},bomb={"炸弹","Bomb"},rocket={"王炸","Rocket"}}
    return tr(n[p.kind])
end
local function ddzFace(id,x,y,w,h,z,tint)
    return image(x,y,w,h,id and "ddz_card"..id or "ddz_back",tint,1,z or 5)
end
local function ddzSpread(cards,x,y,w,h,maxW,selected,fn,animate,dx,dy)
    local n=#cards;if n==0 then return end
    local step=n>1 and min(w-5,(maxW-w)/(n-1)) or 0
    local width=w+(n-1)*step
    x=x+(maxW-width)/2
    for i,id in ipairs(cards) do
        local ix=x+(i-1)*step
        local up=selected and selected[id] and 12 or 0
        local iy=y-up
        local c=ddzFace(id,ix,iy,w,h,5+i,up>0 and "FFF0B0" or nil)
        if animate then
            motion(animate,.38,function(t)
                local f=easeOut(t);position(c,ix+(dx or 0)*(1-f),iy+(dy or -21)*(1-f),w,h);c:SetAlpha(.22+.78*f)
            end)
        end
        if fn then
            local cardId=id
            -- Only the visible strip of overlapping cards receives clicks.
            local hit=i<n and step+1 or w
            area(ix,iy,hit,h,function() fn(cardId) end)
        end
    end
end
-- Display-only relative coordinates: logical seat IDs, hands and turns remain
-- unchanged. Clockwise from the local bottom seat is the upper-left opponent.
-- A spectator uses the host as the bottom reference, never a private hand.
local function ddzRelative(t,my)
    local anchor=my or C.DDZTables.seatOf(t,t.host) or 1
    return anchor%3+1,(anchor+1)%3+1,anchor
end
local function ddzBackFan(count,x,y,w,h,maxW)
    local n=min(7,max(0,count or 0))
    if n==0 then return end
    local step=n>1 and min(23,(maxW-w)/(n-1)) or 0
    local offset=(maxW-(w+(n-1)*step))/2
    for j=1,n do ddzFace(nil,x+offset+(j-1)*step,y,w,h,5+j) end
end
local function ddzSeat(t,i,x,y,w,h,own,anchor)
    local s=t.s;local on=s.turn==i and (s.stage=="play" or s.stage=="bid")
    local col=on and "856F3C" or t.seats[i]==0 and "244D49" or "213B3E"
    card(x,y,w,h,col)
    if on then
        rect(x+1,y+1,w-2,3,gold,1,4);rect(x+1,y+h-4,w-2,3,gold,1,4)
        rect(x+1,y+4,3,h-8,gold,1,4);rect(x+w-4,y+4,3,h-8,gold,1,4)
        image(x+8,y+7,10,10,"star",gold,.95,6)
        image(x+w-18,y+7,10,10,"star",gold,.95,6)
    end
    local role=s.landlord==i and L("地主","King") or ((s.landlord or 0)>0 and L("农民","Farmer") or L("席位","Seat").." "..i)
    if t.host==t.seats[i] and t.seats[i]~=0 then role=role.." · "..L("房主","Host") end
    if own then role=role.." · "..L("你","You")
    elseif anchor then role=role.." · "..L("参考位","View") end
    local compact=h<=72
    label(x+3,y+(compact and 1 or 2),w-6,compact and 16 or 18,role,on and gold or muted,sm)
    label(x+4,y+(compact and 17 or 20),w-8,compact and 20 or 23,ddzName(t,i),ivory,body)
    local pts=s.points[i]
    local score=string.format(L("%.0f 分","%.0f pts"),pts)
    if s.stage=="done" then score=score..string.format(" (%+.0f)",C.DDZ.roundChanges(s)[i]) end
    label(x+3,y+(compact and 36 or 43),w-6,compact and 17 or 19,score,pts<0 and red or gold,sm)
    local line
    if s.stage=="lobby" then
        line=t.seats[i]==0 and L("电脑补位","AI ready") or L("玩家已就座","Player seated")
    elseif s.stage=="done" then
        line=C.DDZTables.isReady(t,i) and L("已准备下一局","Ready again") or L("等待准备","Not ready")
    else
        line=string.format(L("%d 张牌","%d cards"),#s.hands[i])..(on and L(" · 行动中"," · Turn") or "")
    end
    label(x+3,y+(compact and 52 or 62),w-6,h-(compact and 54 or 64),line,on and gold or mint,sm)
end
local function ddzNotice(t)
    if t.notice=="sync" or t.syncing and not t.closed then return L("正在同步牌桌，请稍等…","Synchronizing table…") end
    if t.notice=="closed" or t.closed then return L("牌桌已关闭，返回大厅后可重新加入。","Table unavailable. Return to the hall to rejoin.") end
    if t.notice=="leaving" or t.leaving then return L("正在交接席位…","Handing off seat…") end
    if t.notice=="busy" then return L("通信繁忙，稍后重试。","Group channel busy.") end
    if t.pending then return L("等待房主确认操作…","Waiting for host…") end
    if t.combat then return L("战斗中，牌桌已暂停。","Paused for combat.") end
    return ""
end
local function ddz()
    local T,D=C.DDZTables,C.DDZ
    local t=o.ddz;if not t then return end
    local s=t.s;local my=T.mySeat(o);local host=T.isHost(o)
    local localRules=L("斗地主 · 休闲牌桌","Fight the King · Casual")
    local note=ddzNotice(t)
    local canAct=not t.syncing and not t.pending and not t.combat and not t.closed and not t.leaving and my and s.turn==my
    local blocked=t.leaving or t.closed or t.syncing
    local seatLeft,seatRight,seatBottom=ddzRelative(t,my)
    if ddzRoom~=t then ddzRoom=t;ddzSeen=nil;ddzMotion=nil end
    if s.stage=="lobby" then
        label(25,72,614,36,localRules,gold,head,left)
        label(25,111,614,28,L("每席500初始分 · 房间内累计 · 空位电脑补位","500 starting pts per seat · Room score · AI fills vacancies"),muted,sm,left)
        -- Lobby preview uses the same triangular perspective as the match.
        image(26,144,612,202,"ddz_felt",nil,1,1)
        -- The perspective table texture supplies its own bevel and gold rails.
        ddzSeat(t,seatLeft,38,154,194,82,false,false)
        ddzSeat(t,seatRight,432,154,194,82,false,false)
        ddzSeat(t,seatBottom,230,259,204,78,my~=nil,not my)
        label(234,153,196,24,L("三人牌桌","Three-seat table"),gold,bold)
        ddzBackFan(3,244,184,39,62,176)
        label(30,356,604,27,L("同队牌桌 · 点击加入或观战","Group tables · Join or spectate"),gold,bold,left)
        button(515,350,121,34,L("刷新","Refresh"),not blocked and function() T.refreshTables(o) end or nil)
        local rows={};for tag,a in pairs(t.discovered) do
            if tag~=t.host then rows[#rows+1]={tag=tag,a=a} end
        end
        table.sort(rows,function(a,b) return a.a.name<b.a.name end)
        local page=max(1,min(o.ddzPage or 1,ceil(#rows/3)))
        if #rows==0 then
            label(26,396,612,57,o.wire and L("暂无发现的其他牌桌。队友打开斗地主即可搜索本桌。","No other tables found. Group members can open DDZ to find yours.")
                or L("未安装 LibGroupBroadcast；仍可单人对战。","LibGroupBroadcast missing; solo play remains available."),muted,body)
        else
            for i=1,3 do
                local row=rows[(page-1)*3+i]
                if row then
                    local a,tag=row.a,row.tag;local y=390+(i-1)*40
                    rect(26,y,612,37,"31444C",.45,2)
                    label(31,y,310,37,a.name.." · "..a.count.."/3 "..(a.playing and L("对局中","Playing") or L("准备中","Lobby")),ivory,sm,left)
                    button(351,y+2,134,33,L("加入","Join"),a.count<3 and T.canSwitch(o,t) and function() T.join(o,tag,a.sid,false) end or nil,true)
                    button(493,y+2,141,33,L("观战","Watch"),a.watch and T.canSwitch(o,t) and function() T.join(o,tag,a.sid,true) end or nil)
                end
            end
        end
        if #rows>3 then
            button(28,514,66,31,"<",page>1 and function() o.ddzPage=page-1;o.dirty=true end or nil)
            label(98,514,103,31,page.."/"..ceil(#rows/3),muted,sm)
            button(205,514,66,31,">",page<ceil(#rows/3) and function() o.ddzPage=page+1;o.dirty=true end or nil)
        end
        label(27,551,610,27,note~="" and note or (host and L("空席将由 AI 自动补位，可直接发牌。","Empty seats use AI; host can deal anytime.") or L("等待房主发牌。","Waiting for host to deal.")),note~="" and red or muted,sm)
        button(26,601,185,40,L("离开牌桌","Leave table"),not t.leaving and function() T.leave(o,false) end or nil)
        if not my and t.role=="watch" and (t.seats[1]==0 or t.seats[2]==0 or t.seats[3]==0) then
            button(219,601,178,40,L("就座","Take seat"),not blocked and function() T.takeSeat(o) end or nil,true)
        else button(219,601,178,40,L("规则","Rules"),function() o.guidePage=ddzGuidePage();o.view="guide";o.dirty=true end) end
        button(405,601,232,40,L("开始发牌","Deal cards"),host and not blocked and not t.combat and #t.out<=3 and function() T.start(o) end or nil,true)
        return
    end
    -- Three-sided table from each participant's perspective. The latest
    -- public trick is placed on the side of its logical owner. Hidden hands
    -- never become card-face textures, even for a spectator or round end.
    image(20,70,624,510,"ddz_felt",nil,1,1)
    -- Hardwood/gold rails and the front apron are baked into the DDS.
    ddzSeat(t,seatLeft,30,80,194,82,false,false)
    ddzSeat(t,seatRight,440,80,194,82,false,false)
    ddzBackFan(#s.hands[seatLeft],98,169,29,43,126)
    ddzBackFan(#s.hands[seatRight],440,169,29,43,126)
    -- Center pot: kitty always stays in the middle, and stays face-down
    -- until the bidding phase has ended.
    label(226,77,212,23,L("底牌","Kitty"),gold,bold)
    if s.stage=="bid" or s.stage=="play" or s.stage=="done" then
        for i=1,3 do ddzFace(s.stage~="bid" and s.kitty[i] or nil,275+(i-1)*39,102,36,53,7+i) end
    end
    label(226,157,212,20,string.format(L("基础 50  ·  倍率 ×%.0f","Base 50  ·  ×%.0f"),2^(s.bombs or 0)),mint,sm)
    label(226,179,212,20,string.format(L("每农民 %.0f 分","%.0f pts / farmer"),D.roundValue(s)),gold,sm)
    -- Subtle table markings distinguish the three play zones.
    rect(92,216,480,1,gold,.23,3)
    local title
    if s.stage=="bid" then title=L("叫地主","Bid for King").." · "..L("当前最高","Highest").." "..(s.high or 0)
    elseif s.stage=="done" then title=s.winner==s.landlord and L("地主胜利","King wins") or L("农民胜利","Farmers win")
    elseif s.stage=="redeal" then title=L("无人叫地主 · 重新发牌","All passed · Redeal")
    else title=s.lastSeat==0 and L("自由出牌","Lead any valid hand") or ddzName(t,s.lastSeat).." · "..ddzKind(D.classify(s.lastCards)) end
    label(28,218,608,28,title,gold,head)
    if #s.lastCards>0 and (s.stage=="play" or s.stage=="done") then
        local key=table.concat(s.lastCards,",")..":"..s.lastSeat..":"..seatBottom
        if key~=ddzSeen then ddzSeen=key;ddzMotion=frameTime() end
        local stamp=ddzMotion and frameTime()-ddzMotion<.38 and ddzMotion or nil
        -- Left and right opponents play toward their side of the center;
        -- our latest play goes straight up from the bottom seating area.
        local x,y,mw,dx,dy=54,257,556,0,17
        if s.lastSeat==seatLeft then x,y,mw,dx,dy=76,249,340,-13,-17
        elseif s.lastSeat==seatRight then x,y,mw,dx,dy=248,249,340,13,-17 end
        ddzSpread(s.lastCards,x,y,45,67,mw,nil,nil,stamp,dx,dy)
    else
        ddzSeen=nil
        if s.stage=="bid" then label(50,252,564,60,L("叫分仅用于选择地主，基础50分不变。全部积分仅供房间统计。","Bids select the King; base 50 stays fixed. Points are room statistics only."),ivory)
        elseif s.stage=="redeal" then label(50,254,564,58,L("正在等候重新发牌。","Waiting for the next deal."),ivory)
        else label(60,256,544,54,L("请等待当前席位出牌。","Waiting for the current player."),muted) end
    end
    local status
    if note~="" then status=note
    elseif s.turn and s.turn>=1 and s.turn<=3 and (s.stage=="bid" or s.stage=="play") then
        if my==s.turn then
            status=s.stage=="bid" and L("▶ 轮到你叫分","▶ YOUR TURN · BID") or L("▶ 轮到你出牌","▶ YOUR TURN · PLAY")
        else
            status=L("当前回合：","Current turn: ")..ddzName(t,s.turn)
        end
    else status=my and L("等待下一步","Waiting") or L("观战中 · 手牌隐藏","Spectating · Hands hidden") end
    if s.stage=="done" and note=="" then
        if my then
            local win=(my==s.landlord)==(s.winner==s.landlord)
            status=(win and L("本局获胜","You win") or L("本局落败","You lose"))..string.format(L("  ·  本局 %+.0f 分","  ·  Round %+.0f pts"),D.roundChanges(s)[my])
        else status=L("本局结束","Round complete") end
    end
    if note=="" and canAct then rect(26,323,612,24,"856F3C",.60,3) end
    label(26,324,612,22,status,note~="" and red or gold,bold)
    ddzSeat(t,seatBottom,220,347,224,72,my~=nil,not my)
    if my then
        ddzSpread(s.hands[my],28,430,64,100,608,t.selected,canAct and s.stage=="play" and function(id) T.choose(o,id) end or nil)
        if s.stage=="play" then
            local p=D.classify(T.selected(o))
            rect(148,531,368,22,"0B2422",.94,4)
            label(26,532,612,21,p and (L("已选：","Selected: ")..ddzKind(p)) or L("点选手牌，再点出牌。","Select cards, then Play."),muted,sm)
        end
    else
        ddzBackFan(#s.hands[seatBottom],190,435,57,85,284)
        rect(180,522,304,25,"0B2422",.94,4)
        label(26,523,612,25,L("观战视角 · 手牌均隐藏","Spectator view · All hands hidden"),muted,sm)
    end
    if s.stage=="bid" then
        for i=0,3 do local v=i
            button(26+i*154,545,148,34,i==0 and L("不叫","Pass") or tostring(i)..L(" 分"," point(s)"),
                canAct and (i==0 or i>s.high) and function() T.act(o,v,false) end or nil,i>0 and i>s.high)
        end
    elseif s.stage=="play" then
        if my then
            button(26,554,132,30,L("提示","Hint"),canAct and function() T.hint(o) end or nil)
            button(166,554,132,30,L("取消选择","Clear"),canAct and function() T.clear(o) end or nil)
            button(306,554,150,30,L("不出","Pass"),canAct and s.lastSeat~=0 and function() T.act(o,nil,true) end or nil)
            button(464,554,172,30,L("出牌","Play"),canAct and T.validSelected(o) and function() T.act(o,nil,false) end or nil,true)
        end
    elseif s.stage=="done" then
        label(20,531,624,21,string.format(L("%d/3 已准备 · 全员同意后保留积分再开局","%d/3 ready · Unanimous rematch keeps room points"),T.readyCount(t)),muted,sm)
        local ready=my and T.isReady(t,my)
        button(217,554,230,32,ready and L("取消准备","Cancel ready") or L("再来一局","Play again"),
            my and not blocked and not t.combat and not t.pending and function() T.rematchReady(o) end or nil,not ready)
    elseif s.stage=="redeal" then
        label(26,547,612,37,L("无人叫分自动重发，保留积分。","All passed; automatic redeal keeps scores."),muted,body)
    end
    button(26,601,191,40,L("离开牌桌","Leave table"),not t.leaving and function() T.leave(o,false) end or nil)
    if not my and t.role=="watch" and (t.seats[1]==0 or t.seats[2]==0 or t.seats[3]==0) then
        button(227,601,196,40,L("加入空位","Take vacant seat"),not blocked and function() T.takeSeat(o) end or nil,true)
    else label(227,601,196,40,L("房间积分 · 无金币","Room points · No gold"),muted,sm) end
    button(433,601,203,40,L("规则","Rules"),function() o.guidePage=ddzGuidePage();o.view="guide";o.dirty=true end)
end


-- New single/two-player catalog and independent multi-seat lobbies.
local function catalog()
    local multi=o.view=="partyCatalog"
    local P=C.PartyTable
    label(26,76,612,39,multi and L("多人桌游房间","Multiplayer rooms") or L("选择单人或双人游戏","Solo & two-player games"),gold,head,left)
    local keys=multi and {"ddz","uno","mahjong","werewolf","drawguess"} or {1,2,3,4,5,6,7,"xiangqi","linkmatch","minesweeper","puzzle2048"}
    if multi then
        label(26,118,612,34,L("同队伍玩家 · 先观战，再自行就座","Same group • Enter as spectator, then choose your seat"),muted,sm,left)
    else
        label(26,118,612,34,L("先选择游戏，再选择单人练习或邀请队友。","Choose a game, then practice or invite a group member."),muted,sm,left)
    end
    for j,key in ipairs(keys) do
        local k=key
        local x=26+(j-1)%2*309
        local y=160+floor((j-1)/2)*64
        local g=C.PartyGames[key]
        local title=key=="ddz" and L("斗地主","Fight the King") or type(key)=="number" and gameName(key) or g and tr(g.title) or tostring(key)
        local detail
        if key=="ddz" then detail=L("3人 · 电脑补位","3 seats • AI")
        elseif g then
            detail=(g.min==g.max and tostring(g.min) or g.min.."–"..g.max)..L("人"," players").."  ·  "..(g.ai and "AI" or L("真人","Human"))
            if key=="werewolf" or key=="drawguess" then detail=detail.."  ·  "..L("无电脑","No AI") end
        else detail=L("1–2人 · 电脑或队友","1–2 • AI or friend") end
        card(x,y,301,58,"263E4B")
        label(x+12,y+2,277,27,title,ivory,bold,left)
        label(x+12,y+29,277,23,detail,muted,sm,left)
        local fn
        if key=="ddz" then fn=function() C.DDZTables.open(o) end
        elseif g then fn=function() P.open(o,k) end
        else fn=function() o.catalogSelected=k;o.dirty=true end end
        if not multi and o.catalogSelected==k then rect(x,y,3,58,gold,1,5) end
        local light=rect(x,y,301,58,"FFFFFF",0,5);area(x,y,301,58,fn,light,.13)
    end
    if not multi then
        local select=o.catalogSelected
        local chosen=type(select)=="number" and C.names[select]~=nil
        button(26,558,297,42,L("单人练习","Practice vs AI"),chosen and function() o:practice();o:change("game",select) end or nil,true)
        button(335,558,301,42,L("邀请队友双人游玩","Invite teammate"),chosen and function() o.prefGame=select;back() end or nil)
    else
        label(28,393,608,95,L("多人游戏使用同一已登记的通信协议。进入牌桌后可查看房间、选择席位或观战。模拟积分不属于 ESO 金币。","Party games use the registered group protocol. Discover rooms, choose seats or watch. Points are fictional, never ESO gold."),muted,body)
    end
    button(26,607,160,32,L("返回大厅","Back to hall"),back)
end
local function coords(c,x,y,w,h)
    if not GetUIMousePosition then return end
    local mx,my=GetUIMousePosition()
    if type(mx)~="number" or type(my)~="number" then return end
    local scale=win.GetScale and win:GetScale() or 1
    if type(scale)~="number" or scale<=0 then scale=1 end
    local wx,wy=win:GetLeft(),win:GetTop()
    return max(0,min(1,(mx-(wx+x*scale))/(w*scale))),max(0,min(1,(my-(wy+y*scale))/(h*scale)))
end
local function rawArea(x,y,w,h,onDown,onUp,onMove)
    local c=node(CT_CONTROL,x,y,w,h,12)
    c:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT then return end
        local a,b=coords(c,x,y,w,h)
        if a then c.czDrawing=true;if onDown then onDown(a,b) end end
    end)
    c:SetHandler("OnMouseUp",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT or not c.czDrawing then return end
        c.czDrawing=false
        local a,b=coords(c,x,y,w,h)
        if a and onUp then onUp(a,b) end
    end)
    c:SetHandler("OnUpdate",function()
        if c.czDrawing and onMove then local a,b=coords(c,x,y,w,h);if a then onMove(a,b) end end
    end)
    return c
end
local function edit(x,y,w,h,initial,onSubmit)
    if not CT_EDITBOX then return end
    bevel(x,y,w,h,"344A58",1,2)
    local c=node(CT_EDITBOX,x+7,y+3,w-14,h-6,12)
    c:SetMouseEnabled(true)
    c:SetFont(body)
    if c.SetMaxInputChars then c:SetMaxInputChars(100) end
    local room=o.party
    if c.czRoom~=room or c.czInitial~=initial then
        c.czRoom,c.czInitial=room,initial
        c:SetText(initial or "")
    end
    c:SetHandler("OnEnter",function(self)
        local text=self:GetText()
        if self.LoseFocus then self:LoseFocus() end
        self:SetText("");self.czInitial=""
        if onSubmit then onSubmit(text) end
    end)
    c:SetHandler("OnEscape",function(self) if self.LoseFocus then self:LoseFocus() end end)
    return c
end
local partyUI={L=L,tr=tr,label=label,button=button,rect=rect,bevel=bevel,card=card,tile=tile,image=image,area=area,
    arrive=arrive,motion=motion,position=position,frameTime=frameTime,rawArea=rawArea,edit=edit,
    colors={ivory=ivory,gold=gold,muted=muted,mint=mint,red=red},fonts={sm=sm,body=body,bold=bold,head=head,big=big}}
local function partySeats()
    local P,t=C.PartyTable,o.party
    if not t then return end
    local host=P.isHost(o)
    local enabled,human,ai=0,0,0
    for i=1,#t.slots do
        if t.enabled[i] then enabled=enabled+1;if t.slots[i]~=0 then human=human+1 elseif t.G.ai then ai=ai+1 end end
    end
    label(26,68,612,33,tr(t.G.title).."  ·  "..L("席位","Seats"),gold,head,left)
    label(26,104,612,29,L("真人 ","Humans ")..human.."  /  "..enabled.."   ·   "..L("电脑 ","AI ")..ai.."   ·   "..L("房主 ","Host ")..(P.slotName(o,t,1) or "?"),mint,sm,left)
    local cols=#t.slots<=4 and 2 or 3
    local bw=cols==2 and 301 or 200
    local rh=#t.slots>6 and 70 or 80
    for i=1,#t.slots do
        local n=i
        local x=26+(i-1)%cols*(bw+7)
        local y=140+floor((i-1)/cols)*rh
        local name=P.slotName(o,t,i)
        local open=t.enabled[i]
        local desc=name or (open and (t.G.ai and L("电脑补位","Computer") or L("等待真人","Empty")) or L("席位关闭","Closed"))
        if t.s and t.s.done and name then desc=desc..(t.ready[i] and " ✓" or "") end
        card(x,y,bw,rh-6,open and (name and "34584B" or "2B4556") or "202B32")
        label(x+6,y+1,bw-12,22,L("席位 ","Seat ")..i..(i==t.mySlot and L("（你）"," (you)") or ""),open and gold or muted,sm,left)
        label(x+6,y+22,bw-12,23,desc,name and ivory or muted,sm,left)
        if not t.closed and not t.leaving and not t.syncing and not t.pending and not t.busy then
            if host and not t.s and not name and t.G.min~=t.G.max then
                button(x+bw-102,y+rh-31,95,24,open and L("关闭","Close") or L("开启","Open"),
                    function() P.toggle(o,n) end,open)
            elseif not host and not t.mySlot and open and not name then
                button(x+bw-102,y+rh-31,95,24,L("就座","Sit here"),function() P.take(o,n) end,true)
            elseif not host and t.mySlot==i and (not t.s or t.s.done or t.G.ai) then
                button(x+bw-102,y+rh-31,95,24,L("离座","Stand"),function() P.stand(o) end)
            end
        end
    end
    local bottom=140+ceil(#t.slots/cols)*rh
    if not t.s and t.G.variants then
        label(27,bottom+1,612,25,L("规则版本","Rules variant"),gold,bold,left)
        local count=#t.G.variants
        local w=floor(612/min(4,count))
        for j,v in ipairs(t.G.variants) do
            local n=j
            button(26+(j-1)%4*w,bottom+31+floor((j-1)/4)*36,w-6,31,tr(v),host and function() P.variant(o,n) end or nil,t.variant==j)
        end
        bottom=bottom+34+ceil(count/4)*36
    end
    if not t.s and host then
        label(26,bottom,612,24,L("队伍中的房间（点击刷新）","Group rooms (refresh to discover)"),gold,sm,left)
        local rows={}
        for id,a in pairs(t.discovered) do rows[#rows+1]={id=id,a=a} end
        table.sort(rows,function(x,y) return x.a.name<y.a.name end)
        local per=max(1,min(3,floor((540-(bottom+28))/35)))
        local pages=max(1,ceil(#rows/per));local pg=max(1,min(t.roomPage or 1,pages))
        if #rows==0 then label(26,bottom+26,612,52,o.wire and L("没有找到其他同类房间。请队友打开相同游戏。","No other rooms. Ask group members to open the same game.") or (t.G.ai or t.G.min==1) and L("LibGroupBroadcast 未安装或不兼容；可离线练习。","LibGroupBroadcast is missing or incompatible; practice is available.") or L("联机需要安装 LibGroupBroadcast。","Multiplayer requires LibGroupBroadcast."),muted,sm)
        else
            for j=1,per do local r=rows[(pg-1)*per+j];if r then
                local id,sid=r.id,r.a.sid;local y=bottom+24+(j-1)*35
                label(32,y,366,32,r.a.name.." · "..r.a.humans.."/"..r.a.open..(r.a.playing and L("（进行中）"," (playing)") or ""),ivory,sm,left)
                button(407,y+1,229,30,L("加入观战席","Join as spectator"),P.canSwitch(o) and function() P.join(o,id,sid) end or nil,true)
            end end
            if pages>1 then
                button(26,543,72,28,"<",pg>1 and function() t.roomPage=pg-1;o.dirty=true end or nil)
                label(104,543,118,28,pg.." / "..pages,muted,sm)
                button(229,543,72,28,">",pg<pages and function() t.roomPage=pg+1;o.dirty=true end or nil)
            end
        end
        button(504,543,132,28,L("刷新房间","Refresh"),function() P.refresh(o) end)
    else
        label(26,min(bottom,520),612,44,t.s and L("空位可由观战者选择。无电脑游戏会等待真人补位。","Spectators may take an open seat. Human-only games wait for a replacement.") or L("观战者可以选空位；房主负责开启游戏。","Take an available seat; the host starts the game."),muted,sm)
    end
end
local function party()
    local P,t=C.PartyTable,o.party
    if not t then return end
    local host=P.isHost(o)
    if t.closed then
        label(30,170,604,80,L("房间已结束","Room closed"),gold,big)
        label(40,270,584,100,L("房主离开或连接中断。退出房间并重新开局。","The host left or the connection ended. Leave and create a new room."),muted,body)
    elseif not t.s or o.view=="partySeats" then partySeats()
    else
        for i,id in ipairs(t.seats) do if id==0 and t.G.ai then t.names[i]=L("电脑 ","CPU ")..i end end
        local ok,err=pcall(t.G.draw,o,t,partyUI)
        if not ok then
            label(26,166,612,100,L("游戏界面发生错误，请返回或联系作者。","Game UI error. Return or report the issue."),red,bold)
            t.uiError=tostring(err)
        end
    end
    rule(588)
    local info
    if t.leaving then info=L("正在退出…","Leaving…")
    elseif t.syncing then info=L("正在同步，请耐心等待。","Synchronizing; please wait.")
    elseif t.pending then info=L("等待房主确认…","Waiting for host…")
    elseif t.busy or t.remoteBusy then info=L("战斗暂停","Combat pause")
    elseif t.notice=="rejected" then info=L("行动未同步或不合法，请重试。","Action rejected; try again.")
    elseif t.notice=="engine" then info=L("规则状态异常","Game state error")
    elseif t.notice=="network" then info=L("房间同步达到上限，请重开。","Room sync limit; reopen room.")
    elseif t.s and t.s.done then
        local yes,n=0,0
        for i,id in ipairs(t.slots) do if id~=0 then n=n+1;if t.ready[i] then yes=yes+1 end end end
        info=L("再来一局：真人准备 ","Rematch: ready humans ")..yes.." / "..n
    elseif t.s and not t.G.ai then
        local missing=false;for i,id in ipairs(t.slots) do if t.enabled[i] and id==0 then missing=true end end
        info=missing and L("等待真人补位，请打开席位界面。","Waiting for a human seat; open Seats.") or (not t.mySlot and L("观战席","Spectating") or L("仅供娱乐 · 无金币交易","Casual game • No gold transfers"))
    elseif not t.mySlot then info=L("观战席","Spectating")
    else info=L("本桌积分仅供娱乐 · 无金币交易","Game-only points • No gold transfers") end
    if t.s and not t.s.done and not t.syncing and not t.pending and not t.busy and not t.remoteBusy and not t.closed and not t.leaving and not t.notice and t.s.turn and t.s.turn>0 then
        local actor=t.s.turn
        if t.key=="drawguess" then
            info=actor==t.mySeat and L("当前画家：你","Current artist: you") or (L("当前画家：","Current artist: ")..(t.names[actor] or tostring(actor)))
        elseif t.G.ai or t.canAct or t.mySeat then
            local missing=false
            if not t.G.ai then for i,id in ipairs(t.slots) do if t.enabled[i] and id==0 then missing=true end end end
            if not missing then info=actor==t.mySeat and L("轮到你了！","Your turn!") or (L("当前回合：","Current turn: ")..(t.names[actor] or tostring(actor))) end
        end
    end
    label(26,568,612,19,info,t.canAct and gold or muted,sm)
    button(26,604,133,38,L("退出房间","Leave"),not t.leaving and function() P.leave(o,false) end or nil)
    button(167,604,133,38,L("游戏规则","Rules"),function()
        local page=C.PartyGuidePages and C.PartyGuidePages[t.key]
        if page then o.guidePage=page;o.view="guide";o.dirty=true end
    end)
    if t.s and not t.closed then
        button(308,604,143,38,o.view=="partySeats" and L("返回游戏","Game") or L("席位","Seats"),function() o.view=o.view=="partySeats" and nil or "partySeats";o.dirty=true end)
        if t.s.done and t.mySlot then
            button(459,604,177,38,t.ready[t.mySlot] and L("取消准备 ✓","Cancel ready ✓") or L("再来一局","Play again"),not t.syncing and not t.pending and function() P.ready(o) end or nil,true)
        else label(459,604,177,38,L("第 ","Round ")..t.round,gold,sm) end
    elseif not t.closed then
        button(355,604,281,38,L("开始游戏","Start game"),host and P.canStart(o) and function() P.start(o) end or nil,true)
    end
end

local function draw()
    lang=C.language(o.sv)
    if C.SkinEffects then C.SkinEffects.begin(skinFX) end
    for _,p in pairs(pool) do p.used=0 end
    live={}
    frames={}
    local mini=o.mini and o.open
    if mini or o.phase~="play" or o.view or o.modal then resetVisual() end
    if o.phase~="result" then resultMotion=nil end
    local w,h=mini and 338 or W,mini and 55 or H
    o.sv.scale=C.scaleValue(o.sv.scale)
    local scale=C.windowScale(o.sv.scale,GuiRoot:GetWidth(),GuiRoot:GetHeight())
    U.effectiveScale=scale
    win:SetScale(scale)
    win:SetDimensions(w,h)
    if o.recenter then
        win:ClearAnchors()
        if o.sv.x and o.sv.y then win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,o.sv.x,o.sv.y)
        else win:SetAnchor(CENTER,GuiRoot,CENTER,0,0) end
        o.recenter=false
    end
    local alpha=o.sv.opacity/100
    image(0,0,w,h,"v_panel",nil,alpha,0)
    rect(1,0,w-2,2,"D3B77B",.95,1)
    rect(1,h-2,w-2,2,"8D7957",.85,1)
    rect(0,0,2,h,"957B4D",.75,1)
    rect(w-2,0,2,h,"957B4D",.75,1)
    image(2,2,w-4,52,"v_header",nil,.95,1)
    rect(5,5,4,44,"D7BB78",.92,3)
    rect(w-9,5,4,44,"D7BB78",.92,3)
    if not mini then
        for _,xy in ipairs({{5,58},{w-19,58},{5,h-19},{w-19,h-19}}) do
            rect(xy[1],xy[2],14,1,"C6AD75",.71,3)
            rect(xy[1]+(xy[1]==5 and 0 or 13),xy[2],1,14,"C6AD75",.71,3)
        end
    end
    image(12,6,43,43,"crest",nil,1,5)
    if mini then
        label(61,7,199,41,function()
            if o.phase=="play" then return status() end
            if o.phase=="ddz" then return L("斗地主 · 牌桌","King · Table") end
            if o.phase=="party" and o.party then return tr(o.party.G.title) end
            return o.phase=="result" and L("查看结果","Match result") or L("桌游厅","CZ Mini Games")
        end,gold,body,left)
        button(257,10,70,35,L("展开","Open"),function()
            o.mini,o.autoMini,o.dirty=false,nil,true
            if o.focus then o.focus() end
        end,true)
    else
        local title=L("CZ 桌游厅","CZ Mini Games")
        if o.view=="settings" then title=L("桌游设置","Preferences")
        elseif o.view=="guide" then title=L("游戏规则手册","Rules guide")
        elseif o.view=="replay" then title=L("对局回放","Replay")
        elseif o.view=="history" or o.view=="players" then title=L("对局记录","Match history")
        elseif o.view=="collection" or o.view=="collectionDraw" or o.view=="collectionInspect" then title=L("收藏图鉴","Collection book")
        elseif o.view=="collectionTrade" then title=L("收藏品交换","Collectible exchange")
        elseif o.phase=="ddz" then title=L("斗地主 · 三人牌桌","Fight the King")
        elseif o.phase=="party" and o.party then title=tr(o.party.G.title)
        elseif o.view=="soloCatalog" or o.view=="partyCatalog" then title=L("选择游戏","Choose game")
        elseif o.phase=="lobby" then title=L("准备房间","Game room")
        elseif o.phase=="play" or o.phase=="result" then title=gameName()..(o.viewer and L("  ·  观战","  /  Spectating") or "") end
        label(65,8,355,40,title,ivory,head,left)
        if not o.modal then
            if o.view then button(425,11,110,32,L("返回","Back"),back)
            else button(425,11,110,32,L("设置","Settings"),function() sub("settings") end) end
            button(546,11,44,32,"−",minimize)
        end
        button(601,11,44,32,"×",o.modal and back or close)
        rect(16,54,w-32,1,"A4926A",.5,3)
        if o.modal then ask()
        elseif o.view=="settings" then settings()
        elseif o.view=="guide" then guide()
        elseif o.view=="replay" then replay()
        elseif o.view=="history" or o.view=="players" then history()
        elseif C.CollectionUI and (o.view=="collection" or o.view=="collectionDraw" or o.view=="collectionInspect" or o.view=="collectionTrade") then C.CollectionUI.draw(o,partyUI,lang)
        elseif o.view=="soloCatalog" or o.view=="partyCatalog" then catalog()
        elseif o.phase=="party" then party()
        elseif o.phase=="ddz" then ddz()
        elseif o.phase=="home" then home()
        elseif o.phase=="lobby" then lobby()
        elseif o.phase=="play" then match()
        elseif o.phase=="result" then results()
        else waiting() end
    end
    for _,p in pairs(pool) do
        for i=p.used+1,#p do
            if p[i].czDrawing then p[i].czDrawing=false;p[i]:SetHandler("OnUpdate",nil) end
            if p[i].czRoom and p[i].LoseFocus then p[i]:LoseFocus() end
            p[i]:SetHidden(true)
        end
    end
end
function U.refresh()
    if C.HUD then C.HUD.sync(o) end
    -- Our window is a gameplay HUD control, never a Crown Store, Tribute,
    -- character selection, loading, or other native-scene overlay.
    local allowed=not (IsInGamepadPreferredMode and IsInGamepadPreferredMode())
    if IsPlayerActivated and not IsPlayerActivated() then allowed=false end
    allowed=allowed and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui"))
    if not allowed then
        if not U.suspended then win:SetHidden(true);U.suspended=true;frames={};if C.SkinEffects then C.SkinEffects.hide(skinFX) end end
        o.dirty=true
        return
    end
    if U.suspended then U.suspended=false;o.dirty=true end
    if o.dirty then
        o.dirty=false
        win:SetHidden(not o.open)
        if o.open then draw() elseif C.SkinEffects then C.SkinEffects.hide(skinFX) end
    elseif o.open then for _,cb in ipairs(live) do cb() end end
end
function U.init(room)
    o,lang=room,C.language(room.sv)
    skinFX=C.SkinEffects and C.SkinEffects.new() or nil
    U.suspended=false
    pool={[CT_TEXTURE]={used=0},[CT_LABEL]={used=0},[CT_CONTROL]={used=0}}
    if CT_EDITBOX then pool[CT_EDITBOX]={used=0} end
    live={}
    frames={}
    resetVisual()
    resultMotion=nil
    win=WINDOW_MANAGER:CreateTopLevelWindow("CZMiniGamesTable")
    win:SetHidden(true)
    win:SetMouseEnabled(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:SetDrawTier(DT_HIGH)
    win:SetHandler("OnMoveStop",function()
        o.sv.x,o.sv.y=win:GetLeft(),win:GetTop()
        o.recenter=true
        o.dirty=true
    end)
    o.recenter=true
    o.focus=function()
        if C.HUD then C.HUD.focus(o)
        elseif not o.inCombat and not IsGameCameraUIModeActive() then SetGameCameraUIMode(true) end
        win:BringWindowToTop()
    end
    win:SetHandler("OnUpdate",tickFrames)
    U.window=win
end
