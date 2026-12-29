-- Classic 108-card color matching game; original art through standard CZ UI
-- primitives. No money, gold, external connections, or automatic chat.
-- Rules reference: https://service.mattel.com/instruction_sheets/g7942-0720.pdf
local C=CZMiniGames
C.PartyGames=C.PartyGames or {}
local G={min=2,max=6,ai=true,title={"UNO · 彩色接龙牌","UNO-style · Color match"}}
C.PartyGames.uno=G
local floor=math.floor
local PLAY,DRAW,PASS,CALL,CATCH,ACCEPT,CHALLENGE,COLOR=1,2,3,4,5,6,7,8
G.PLAY,G.DRAW,G.PASS,G.CALL,G.CATCH,G.ACCEPT,G.CHALLENGE,G.COLOR=PLAY,DRAW,PASS,CALL,CATCH,ACCEPT,CHALLENGE,COLOR
local SKIP,REVERSE,TWO,WILD,FOUR=10,11,12,13,14
G.SKIP,G.REVERSE,G.TWO,G.WILD,G.FOUR=SKIP,REVERSE,TWO,WILD,FOUR
local colors,ranks={},{}
local function makeDeck()
    local deck={}
    local function add(c,r)
        local id=#deck+1
        deck[id]=id;colors[id],ranks[id]=c,r
    end
    for c=1,4 do
        add(c,0)
        for r=1,12 do add(c,r);add(c,r) end
    end
    for _=1,4 do add(0,WILD) end
    for _=1,4 do add(0,FOUR) end
    return deck
end
local fullDeck=makeDeck()
G.colors,G.ranks=colors,ranks
local function integer(v,lo,hi)
    return type(v)=="number" and v==floor(v) and v>=lo and v<=hi
end
local function random(s,n)
    -- Park-Miller, multiplication fits exactly in double precision (Lua 5.1).
    s.rng=(s.rng*16807)%2147483647
    return s.rng%n+1
end
local function shuffle(s,a)
    for i=#a,2,-1 do
        local j=random(s,i);a[i],a[j]=a[j],a[i]
    end
end
local function step(s,p,count)
    return ((p-1+s.dir*(count or 1))%s.n)+1
end
G.step=step
local function pop(s)
    if #s.deck==0 and #s.discard>1 then
        local top=s.discard[#s.discard]
        for i=1,#s.discard-1 do s.deck[#s.deck+1]=s.discard[i] end
        s.discard={top};shuffle(s,s.deck)
    end
    return table.remove(s.deck)
end
local function drawCards(s,seat,count)
    local got=0
    for _=1,count do
        local id=pop(s)
        if not id then break end
        s.hands[seat][#s.hands[seat]+1]=id;got=got+1
    end
    s.called[seat]=nil
    if s.vulnerable==seat and #s.hands[seat]~=1 then s.vulnerable=nil end
    return got
end
local function indexOf(a,id)
    for i,v in ipairs(a) do if v==id then return i end end
end
local function matchingColor(s,p)
    for _,id in ipairs(s.hands[p]) do
        if colors[id]~=0 and colors[id]==s.color then return true end
    end
    return false
end
local function top(s)
    return s.discard[#s.discard]
end
function G.matches(s,id)
    if not ranks[id] then return false end
    return colors[id]==0 or colors[id]==s.color or ranks[id]==ranks[top(s)]
end
function G.canPlay(s,p,id)
    return not s.done and s.stage=="play" and s.turn==p
        and integer(id,1,108) and indexOf(s.hands[p],id)~=nil
        and (not s.drawn or s.drawn==id) and G.matches(s,id)
end
local function points(id)
    local r=ranks[id]
    if r<=9 then return r elseif r<=TWO then return 20 else return 50 end
end
local function finish(s,winner)
    s.done=true;s.stage="done";s.turn=winner;s.winner=winner
    s.points=0;s.drawn=nil;s.challenge=nil;s.vulnerable=nil;s.finisher=nil
    for i,h in ipairs(s.hands) do
        if i~=winner then for _,id in ipairs(h) do s.points=s.points+points(id) end end
    end
    s.totals[winner]=s.totals[winner]+s.points
    if s.totals[winner]>=500 then s.seriesWinner=winner end
end
local function notice(s,kind,seat,a,b)
    s.seq=s.seq+1;s.last={kind=kind,seat=seat,a=a or 0,b=b or 0}
end
local function nextTurn(s,p,skip)
    s.stage="play";s.turn=step(s,p,skip or 1);s.drawn=nil
    -- A declaration applies only to the next attempted play from two cards.
    s.called[p]=nil
end
function G.new(n,seed,variant,previousState)
    assert(integer(n,G.min,G.max),"invalid UNO seat count")
    local r=tonumber(seed) or 1
    if not integer(r,1,2147483646) then r=1 end
    local s={n=n,rng=r,deck={},discard={},hands={},called={},dir=1,stage="play",turn=1,
        color=1,done=false,seq=0,variant=1,points=0,totals={}}
    for i=1,n do
        s.totals[i]=previousState and previousState.done and previousState.n==n and not previousState.seriesWinner and previousState.totals and previousState.totals[i] or 0
    end
    for i,id in ipairs(fullDeck) do s.deck[i]=id end
    shuffle(s,s.deck)
    -- Equal-chance dealer, then deal clockwise starting to dealer's left.
    s.dealer=random(s,n)
    for i=1,n do s.hands[i]={} end
    for _=1,7 do
        for j=1,n do
            local p=step(s,s.dealer,j)
            s.hands[p][#s.hands[p]+1]=pop(s)
        end
    end
    s.turn=step(s,s.dealer)
    local id=pop(s)
    -- A starting Wild Draw Four is shuffled back and another card revealed.
    while ranks[id]==FOUR do s.deck[#s.deck+1]=id;shuffle(s,s.deck);id=pop(s) end
    s.discard[1]=id;s.color=colors[id]
    local rank=ranks[id]
    if rank==SKIP then s.turn=step(s,s.turn)
    elseif rank==REVERSE then s.dir=-1;s.turn=s.dealer
    elseif rank==TWO then drawCards(s,s.turn,2);s.turn=step(s,s.turn)
    elseif rank==WILD then s.stage="color";s.color=0 end
    notice(s,"deal",s.turn)
    return s
end
function G.canAct(s,seat,action)
    if not s or s.done or not integer(seat,1,s.n) then return false end
    if action==CALL then return (s.turn==seat and s.stage=="play" and #s.hands[seat]==2 and not s.called[seat])
            or (s.vulnerable==seat and #s.hands[seat]==1)
    elseif action==CATCH then return s.vulnerable~=nil and s.vulnerable~=seat and #s.hands[s.vulnerable]==1 end
    return s.turn==seat
end
function G.act(s,p,action,a,b)
    a,b=a or 0,b or 0
    if not s or not integer(action,PLAY,COLOR) or not integer(a,0,16777215) or not integer(b,0,16777215)
        or not G.canAct(s,p,action) then return false end
    if action==CALL then
        if a~=0 or b~=0 then return false end
        s.called[p]=true
        if s.vulnerable==p then s.vulnerable=nil end
        notice(s,"call",p)
        return true
    elseif action==CATCH then
        if a~=0 or b~=0 then return false end
        local victim=s.vulnerable
        s.vulnerable=nil;local got=drawCards(s,victim,2)
        notice(s,"catch",p,victim,got)
        return true
    elseif s.stage=="color" then
        if action~=COLOR or not integer(a,1,4) or b~=0 then return false end
        s.stage="play";s.color=a;notice(s,"color",p,a)
        return true
    elseif s.stage=="challenge" then
        if (action~=ACCEPT and action~=CHALLENGE) or a~=0 or b~=0 then return false end
        local q=s.challenge
        if not q or q.target~=p then return false end
        s.challenge=nil;s.vulnerable=nil;s.drawn=nil
        if action==CHALLENGE and q.illegal then
            local got=drawCards(s,q.from,4)
            s.stage="play";s.turn=p;s.finisher=nil
            notice(s,"success",p,q.from,got)
        else
            local count=action==CHALLENGE and 6 or 4
            local got=drawCards(s,p,count)
            nextTurn(s,p,1)
            notice(s,action==CHALLENGE and "failed" or "four",p,q.from,got)
            if s.finisher then finish(s,s.finisher) end
        end
        return true
    end
    if s.stage~="play" then return false end
    if action==DRAW then
        if a~=0 or b~=0 or s.drawn then return false end
        s.vulnerable=nil;s.called[p]=nil
        local id=pop(s)
        if id then s.hands[p][#s.hands[p]+1]=id end
        if id and G.matches(s,id) then s.drawn=id else nextTurn(s,p,1) end
        notice(s,"draw",p,id and 1 or 0)
        return true
    elseif action==PASS then
        if a~=0 or b~=0 or not s.drawn then return false end
        s.vulnerable=nil;nextTurn(s,p,1);notice(s,"pass",p)
        return true
    elseif action~=PLAY or not G.canPlay(s,p,a) then return false end
    local rank,color=ranks[a],colors[a]
    if color==0 then if not integer(b,1,4) then return false end
    elseif b~=0 then return false end
    local illegal=rank==FOUR and matchingColor(s,p) or false
    s.vulnerable=nil
    table.remove(s.hands[p],indexOf(s.hands[p],a));s.discard[#s.discard+1]=a
    s.color=color==0 and b or color;s.drawn=nil
    if #s.hands[p]==1 and not s.called[p] then s.vulnerable=p end
    s.called[p]=nil
    local next=step(s,p)
    if rank==FOUR then
        s.stage="challenge";s.turn=next;s.challenge={from=p,target=next,illegal=illegal}
        if #s.hands[p]==0 then s.finisher=p end
    elseif rank==TWO then
        drawCards(s,next,2);nextTurn(s,p,2)
    elseif rank==REVERSE then
        s.dir=-s.dir;nextTurn(s,p,s.n==2 and 2 or 1)
    elseif rank==SKIP then nextTurn(s,p,2)
    else nextTurn(s,p,1) end
    notice(s,"play",p,a,s.color)
    if #s.hands[p]==0 and rank~=FOUR then finish(s,p) end
    return true
end
local function preferredColor(s,p)
    local count={0,0,0,0}
    for _,id in ipairs(s.hands[p]) do local c=colors[id];if c>0 then count[c]=count[c]+1 end end
    local best=1
    for i=2,4 do if count[i]>count[best] then best=i end end
    return best
end
function G.aiMove(s,p,level)
    if s.done or s.turn~=p then return end
    if s.vulnerable and s.vulnerable~=p and (level or 2)>=2 then return CATCH,0,0 end
    if s.stage=="color" then return COLOR,preferredColor(s,p),0 end
    if s.stage=="challenge" then
        -- Use only public information. Do not inspect opponents' hidden hands.
        -- A nearly empty opponent is a poor challenge target; longer hands
        -- make a bluff more plausible. Deterministic risk preference.
        local count=#s.hands[s.challenge.from]
        if (level or 2)>=3 and count>=6 then return CHALLENGE,0,0 end
        return ACCEPT,0,0
    end
    if #s.hands[p]==2 and not s.called[p] then
        -- Only call on a turn with a legal playable card.
        for _,id in ipairs(s.hands[p]) do
            if G.canPlay(s,p,id) and (ranks[id]~=FOUR or not matchingColor(s,p)) then return CALL,0,0 end
        end
    end
    local best,value
    local c=preferredColor(s,p)
    for _,id in ipairs(s.hands[p]) do
        local rank,color=ranks[id],colors[id]
        if G.canPlay(s,p,id) and (rank~=FOUR or not matchingColor(s,p)) then
            local score=rank<=9 and rank or rank<=TWO and 28 or 15
            if color==c then score=score+5 end
            if rank==FOUR then score=score+3 end
            if #s.hands[step(s,p)]<=2 and (rank==FOUR or rank==TWO or rank==SKIP) then score=score+20 end
            if #s.hands[p]==1 then score=100 end
            if (level or 2)==1 then score=-id end
            if not value or score>value then best,value=id,score end
        end
    end
    if best then return PLAY,best,colors[best]==0 and c or 0 end
    if s.drawn then return PASS,0,0 end
    return DRAW,0,0
end

-- Bilingual, original art card layout. No competitor logos or card images.
local palette={"CE4D59","D5A840","459D70","478BD2"}
local rim={"F5A6AC","FFE2A3","9EE7B5","ACD7FF"}
local gold,mint,muted,ivory="E8C98B","8EE2CB","B6C3CC","F6F2E8"
local function cardWord(L,r)
    if r<=9 then return tostring(r),L("数字牌","Number") end
    if r==SKIP then return L("跳过","SKIP"),L("下家跳过","Skip turn") end
    if r==REVERSE then return L("反转","REV"),L("反转方向","Reverse") end
    if r==TWO then return "+2",L("摸两张","Draw two") end
    if r==WILD then return L("变色","WILD"),L("任选颜色","Any color") end
    return "+4",L("变色摸四","Wild draw 4")
end
local function colorName(L,c)
    return ({L("红色","Red"),L("黄色","Yellow"),L("绿色","Green"),L("蓝色","Blue")})[c] or L("待选择","Choose")
end
local function cardAsset(id)
    if id==nil then return "uno_back" end
    local r,c=ranks[id],colors[id]
    if not r then return "uno_back" end
    if c==0 then return r==FOUR and "uno_wild4" or "uno_wild" end
    return string.format("uno_face_c%d_r%02d",c,r)
end
G.cardAsset=cardAsset -- visual-only: identical physical cards share a face.
local function paintCard(u,id,x,y,w,h,opts)
    local L=u.L
    opts=opts or {}
    local color=id and colors[id] or 0
    local rank=id and ranks[id]
    local border=opts.active and "FFE8A6" or color>0 and rim[color] or "A5B5C7"
    local layers={}
    local function layer(fn,a,b,c,d,...)
        local control=fn(a,b,c,d,...)
        if control then layers[#layers+1]={control,a,b,c,d} end
    end
    if u.image then
        local asset=cardAsset(id)
        -- BC3 rounded alpha corners, original classic color artwork. Tint the
        -- offset silhouette into a shadow, rather than placing square blocks
        -- under the cards. Playable cards receive a separate soft gold halo.
        layer(u.image,x+2,y+3,w,h,asset,"151D23",.82,4)
        if opts.active then layer(u.image,x-2,y-2,w+4,h+4,"uno_glow",nil,.98,5) end
        layer(u.image,x,y,w,h,asset,nil,1,7)
    else
    -- Primitive fallback for non-rendering/older offline test environments.
    layer(u.rect,x+2,y+3,w,h,"05080B",.82,2)
    layer(u.bevel or u.rect,x,y,w,h,border,1,3)
    layer(u.rect,x+2,y+2,w-4,h-4,color>0 and palette[color] or "1D2938",1,4)
    layer(u.rect,x+5,y+5,w-10,h-10,"071019",.17,5)
    layer(u.rect,x+6,y+6,w-12,1,"FFFFFF",.4,6)
    if not id then
        layer(u.bevel or u.rect,x+10,y+12,w-20,h-24,"865C36",.8,6)
        layer(u.label,x+8,y+12,w-16,h-24,L("接龙","CZ"),gold,"ZoFontWinH2")
    else
        if color==0 then
            local q=(w-14)/2
            for i=1,4 do
                layer(u.rect,x+7+(i-1)%2*q,y+7+floor((i-1)/2)*14,q,14,palette[i],.88,6)
            end
        end
        local face,description=cardWord(L,rank)
        layer(u.label,x+6,y+6,w-12,17,rank<=9 and tostring(rank) or face,ivory,"ZoFontGameSmall",TEXT_ALIGN_LEFT)
        layer(u.label,x+3,y+h*.26,w-6,h*.43,face,ivory,(rank<=9 or rank==TWO or rank==FOUR) and "ZoFontWinH1" or "ZoFontWinH3")
        layer(u.label,x+2,y+h-22,w-4,18,(w>=80 or rank>=TWO) and description or "",ivory,"ZoFontGameSmall")
    end
    end
    if opts.stamp and opts.from and u.motion and u.position then
        local dx,dy=opts.from[1]-(x+w/2),opts.from[2]-(y+h/2)
        u.motion(opts.stamp,.36,function(v)
            local k=1-(1-v)^3
            for _,item in ipairs(layers) do
                local c,a,b,cw,ch=item[1],item[2],item[3],item[4],item[5]
                u.position(c,a+dx*(1-k),b+dy*(1-k),cw,ch)
                if c.SetAlpha then c:SetAlpha(.45+.55*k) end
            end
        end)
    elseif opts.stamp and u.arrive then
        for _,item in ipairs(layers) do
            u.arrive(item[1],item[2],item[3],item[4],item[5],opts.stamp,.32,.83)
        end
    end
    if opts.fn and u.area then u.area(x,y,w,h,opts.fn) end
end
local function who(t,i)
    return (t.names and t.names[i]) or ("P"..tostring(i))
end
local function lastText(s,t,L)
    local e=s.last
    if not e then return "" end
    local name=who(t,e.seat)
    if e.kind=="deal" then return L("发牌完成，手牌已准备。","Cards dealt. Match the discard.")
    elseif e.kind=="play" then
        local word=cardWord(L,ranks[e.a] or 0)
        return name..L(" 打出 "," played ")..word
    elseif e.kind=="draw" then return name..L(" 摸牌"," drew a card")
    elseif e.kind=="call" then return name..L(" 宣告 UNO!"," called UNO!")
    elseif e.kind=="catch" then return name..L(" 举报成功，"," caught ")..who(t,e.a)..L(" 摸两张。"," (+2 cards)")
    elseif e.kind=="pass" then return name..L(" 结束回合"," passed")
    elseif e.kind=="four" then return name..L(" 接受 +4 处罚。"," accepted +4.")
    elseif e.kind=="success" then return name..L(" 挑战成功！"," won the challenge! ")..who(t,e.a)..L(" 摸四张。"," drew 4.")
    elseif e.kind=="failed" then return name..L(" 挑战失败，摸六张。"," lost the challenge and drew 6.")
    elseif e.kind=="color" then return name..L(" 指定颜色："," chose ")..colorName(L,e.a) end
    return ""
end
-- All seats are positioned relative to the viewer, never to the host:
-- the local seat occupies the bottom rail, and clockwise order runs left,
-- around the top, then right. A spectator anchors seat 1 at the bottom.
local UW,UH=137,82
local sideL={x=33,y=202,w=UW,h=UH}
local sideR={x=494,y=202,w=UW,h=UH}
local topMid={x=263,y=84,w=UW,h=UH}
local topL={x=183,y=84,w=UW,h=UH}
local topR={x=343,y=84,w=UW,h=UH}
local topFarL={x=108,y=84,w=UW,h=UH}
local topFarR={x=418,y=84,w=UW,h=UH}
local layouts={
    [2]={topMid},
    [3]={{x=158,y=84,w=UW,h=UH},{x=368,y=84,w=UW,h=UH}},
    [4]={sideL,topMid,sideR},
    [5]={sideL,topL,topR,sideR},
    [6]={sideL,topFarL,topMid,topFarR,sideR}
}
local function positions(n,my)
    local anchor=my or 1
    local out={}
    for j,r in ipairs(layouts[n] or {}) do
        local i=(anchor+j-1)%n+1
        out[i]={x=r.x,y=r.y,w=r.w,h=r.h}
    end
    out[anchor]=my and {x=25,y=418,w=614,h=144} or {x=214,y=447,w=236,h=101}
    return out
end
G.seatPositions=positions -- view-only geometry; useful for layout verification.
local function shortName(v)
    v=tostring(v or "")
    -- Preserve complete UTF-8 codepoints when truncating a narrow seat label.
    local out,chars="",0
    for ch in string.gmatch(v,"[%z\1-\127\194-\244][\128-\191]*") do
        chars=chars+1
        if chars>15 then return out.."…" end
        out=out..ch
    end
    return out
end
local function frame(u,x,y,w,h,active,winner,rail)
    local r,b=u.rect,u.bevel or u.rect
    local glow=winner and mint or gold
    -- Bottom player rail is deliberately below the playable card controls.
    if rail then
        if active or winner then r(x-3,y-3,w+6,h+6,glow,.34,1) end
        r(x+2,y+2,w-4,h-4,active and "26372F" or "162B31",.85,1)
        r(x,y,w,2,(active or winner) and glow or "617D7D",.95,4)
        r(x,y+h-1,w,1,(active or winner) and glow or "617D7D",.82,4)
        r(x,y,1,h,(active or winner) and glow or "617D7D",.8,4)
        r(x+w-1,y,1,h,(active or winner) and glow or "617D7D",.8,4)
        return
    end
    if active or winner then
        r(x-3,y-3,w+6,h+6,glow,.34,2)
        r(x-1,y-1,w+2,h+2,glow,.95,3)
    end
    b(x,y,w,h,active and "73613F" or winner and "326D65" or "354F4F",1,4)
    r(x+2,y+2,w-4,h-4,active and "2D3B2F" or "182D31",.98,5)
    r(x+5,y+5,w-10,1,active and "FFE9B4" or "9AB4B2",.75,6)
end
local function seatRack(u,t,s,i,r)
    local L=u.L
    local x,y,w,h=r.x,r.y,r.w,r.h
    local turn=not s.done and s.turn==i
    local won=s.done and i==s.winner
    local handCount=#s.hands[i]
    frame(u,x,y,w,h,turn,won)
    local title=shortName(who(t,i))
    u.label(x+6,y+6,w-12,20,title,turn and gold or won and mint or ivory,"ZoFontGameSmall")
    -- Draw miniature original card backs only, not concealed card IDs.
    local n=math.min(6,handCount)
    local stackW=n>0 and (21+(n-1)*12) or 0
    local sx=x+8+math.max(0,(w-65-stackW)/2)
    for j=1,n do
        local bx=sx+(j-1)*12
        local by=y+28
        if u.image then
            u.image(bx+1,by+2,21,29,"uno_back","172329",.72,6)
            u.image(bx,by,21,29,"uno_back",nil,1,7)
        else
            u.rect(bx+1,by+2,21,29,"05080B",.72,5)
            u.rect(bx,by,21,29,"BD9963",.97,6)
            u.rect(bx+2,by+2,17,25,"25333E",1,7)
            u.rect(bx+4,by+4,13,21,"976A36",.8,7)
            u.rect(bx+7,by+7,7,15,"1D3440",.92,8)
            u.rect(bx+10,by+11,1,7,"F3CE84",.95,8)
        end
    end
    u.label(x+w-47,y+27,43,30,tostring(handCount),handCount==1 and gold or ivory,"ZoFontWinH2")
    local state=won and L("赢家","WINNER") or turn and L("当前回合","TURN") or handCount==1 and "UNO!" or ""
    local score=tostring(s.totals[i] or 0)..L(" 分"," pts")
    u.label(x+4,y+h-22,w-8,20,(state~="" and state.." · " or "")..score,turn and gold or won and mint or handCount==1 and gold or muted,"ZoFontGameSmall")
end
local function tableFelt(u)
    -- A single original perspective texture covers the entire playing surface,
    -- including the bottom player's rail. It remains below native controls.
    if u.image then
        u.image(20,70,624,495,"uno_table",nil,1,1)
        return
    end
    local r,b=u.rect,u.bevel or u.rect
    -- Felt uses the same low layer as the other game backgrounds. Native
    -- button bevels render at level 2 and must remain above it.
    r(22,78,620,339,"05090B",.9,1)
    b(24,73,616,344,"82623C",1,1)
    if u.image then u.image(35,85,594,326,"ddz_felt","83B5A5",1,1)
    else r(35,85,594,326,"20443D",1,1) end
    r(29,79,606,2,"D1A96D",.76,3)
    r(29,413,606,2,"D1A96D",.76,3)
    r(29,79,2,336,"D1A96D",.76,3)
    r(633,79,2,336,"D1A96D",.76,3)
    -- Inner table rail, center cloth line, and corner rivets.
    r(40,90,584,1,"94C0A9",.27,1)
    r(40,410,584,1,"94C0A9",.27,1)
    for _,xy in ipairs({{40,90},{621,90},{40,408},{621,408}}) do r(xy[1]-2,xy[2]-2,5,5,"D5B37B",.68,4) end
end
local function dirty(o) o.dirty=true end
function G.draw(o,t,u)
    local s=t.s;if not s then return end
    local L,label,button,rect=u.L,u.label,u.button,u.rect
    local my=t.mySeat
    local can=t.canAct and not s.done and my==s.turn
    local own=my and s.hands[my]
    if t.unoWild and (not own or t.unoWild.seq~=s.seq or not G.canPlay(s,my,t.unoWild.id)) then t.unoWild=nil end
    local now=u.frameTime and u.frameTime() or (GetFrameTimeSeconds and GetFrameTimeSeconds())
    local layout=positions(s.n,my)
    local anchor=my or 1
    -- Animate only when the visible discard changes. Calling UNO or drawing a
    -- card should not cause the top discard to jump.
    local cardId=top(s)
    if t._unoState~=s or t._unoTop~=cardId then
        t._unoTop=cardId;t._unoDiscardStamp=now
        local e=s.last
        local r=e and e.kind=="play" and layout[e.seat]
        t._unoDiscardFrom=r and {r.x+r.w/2,r.y+r.h/2} or nil
    end
    t._unoState=s
    local stamp=t._unoDiscardStamp and now and now-t._unoDiscardStamp<.36 and t._unoDiscardStamp or nil
    tableFelt(u)
    for i=1,s.n do
        if i~=anchor then seatRack(u,t,s,i,layout[i]) end
    end

    -- Central piles occupy the free space between the side racks. The title
    -- remains prominent irrespective of which seat is highlighted.
    local activeText=s.done and who(t,s.winner)..L(" 获胜！"," wins!") or
        my==s.turn and L("轮到你了！","YOUR TURN") or
        who(t,s.turn)..L(" 的回合","'s turn")
    frame(u,179,171,306,34,not s.done,s.done)
    label(185,173,294,29,activeText,s.done and mint or gold,"ZoFontWinH3")
    label(182,205,83,20,L("摸牌堆","DRAW"),ivory,"ZoFontGameSmall")
    label(272,205,91,20,L("弃牌堆","DISCARD"),ivory,"ZoFontGameSmall")
    local drawfn=can and s.stage=="play" and not s.drawn and function() t.act(DRAW,0,0) end or nil
    -- A stepped stack edge conveys the extra cards under the concealed top.
    local deckLayers=math.min(3,math.max(0,#s.deck-1))
    local discardLayers=math.min(3,math.max(0,#s.discard-1))
    for i=math.max(deckLayers,discardLayers),1,-1 do
        if u.image then
            if i<=deckLayers then u.image(197+2*i,224-2*i,62,93,"uno_back","B3B6B2",.93,3) end
            if i<=discardLayers then u.image(281+i*2,222-i*2,65,97,"uno_back","C1BDAE",.88,3) end
        else
            if i<=deckLayers then rect(197+2*i,224-2*i,62,93,"A58A61",.9,3) end
            if i<=discardLayers then rect(281+i*2,222-i*2,65,97,"D7B87C",.58,3) end
        end
    end
    paintCard(u,nil,197,224,62,93,{active=drawfn~=nil,fn=drawfn})
    paintCard(u,cardId,281,222,65,97,{active=true,stamp=stamp,from=t._unoDiscardFrom})
    label(186,318,80,15,tostring(#s.deck),gold,"ZoFontGameSmall")
    label(275,319,81,14,tostring(#s.discard),muted,"ZoFontGameSmall")
    label(370,209,112,22,L("出牌方向","Direction"),muted,"ZoFontGameSmall")
    label(370,229,112,29,s.dir==1 and L("顺时针","Clockwise") or L("逆时针","Counter-CW"),mint,"ZoFontGameSmall")
    label(370,260,112,20,L("当前颜色","Active color"),ivory,"ZoFontGameSmall")
    rect(379,282,93,34,"141F25",1,4)
    rect(381,284,89,30,palette[s.color] or "566373",.95,5)
    rect(384,287,83,1,"FFFFFF",.4,6)
    label(381,284,89,30,colorName(L,s.color),s.color==2 and "242731" or ivory,"ZoFontGame")
    label(28,333,608,23,lastText(s,t,L),ivory,"ZoFontGameSmall")

    -- Action strip fits entirely on the felt table; the local hand/observer
    -- rail below it never moves, regardless of the number of players.
    if s.done then
        label(30,357,604,31,L("本局得分：","Round points: ")..tostring(s.points)..L("（游戏分数）"," (game points)"),mint,"ZoFontWinH3")
        label(30,389,604,22,s.seriesWinner and who(t,s.seriesWinner)..L(" 达到500分，系列获胜！"," reached 500 and wins the series!") or L("本桌累计分数 · 先到500分赢得系列。","Table totals carry over · first to 500 wins the series."),gold,"ZoFontGameSmall")
    elseif s.stage=="challenge" then
        button(35,359,183,36,L("接受 +4","Accept +4"),can and function() t.act(ACCEPT,0,0) end or nil,false)
        button(228,359,218,36,L("挑战 · 失败 +6","Challenge · failure +6"),can and function() t.act(CHALLENGE,0,0) end or nil,true)
        button(455,359,174,36,L("举报漏喊","Catch UNO"),can and G.canAct(s,my,CATCH) and function() t.act(CATCH,0,0) end or nil,false,"EF937C")
        label(29,395,606,17,L("接受罚牌或挑战出牌者是否持有原颜色。","Accept the penalty or challenge the previous color."),gold,"ZoFontGameSmall")
    elseif s.stage=="color" or t.unoWild then
        for i=1,4 do
            local ci=i
            local x=35+(ci-1)*150
            button(x,359,144,36,colorName(L,ci),can and function()
                if s.stage=="color" then t.act(COLOR,ci,0) else local v=t.unoWild;t.unoWild=nil;dirty(o);if v then t.act(PLAY,v.id,ci) end end
            end or nil,true,palette[ci])
            rect(x+6,362,132,3,palette[ci],.92,5)
        end
        label(30,395,t.unoWild and 484 or 604,17,L("指定下一张牌的颜色","Choose the new active color"),gold,"ZoFontGameSmall")
        if t.unoWild then button(529,395,100,17,L("取消","Cancel"),function() t.unoWild=nil;dirty(o) end) end
    else
        local callOK=can and G.canAct(s,my,CALL)
        local catchOK=can and G.canAct(s,my,CATCH)
        button(35,359,144,36,L("摸牌","Draw"),drawfn)
        button(185,359,144,36,L("结束回合","Pass"),can and s.drawn and function() t.act(PASS,0,0) end or nil)
        button(335,359,144,36,"UNO!",callOK and function() t.act(CALL,0,0) end or nil,true)
        button(485,359,144,36,L("举报漏喊","Catch UNO"),catchOK and function() t.act(CATCH,0,0) end or nil,false,"EF937C")
        local hint
        if s.vulnerable and s.vulnerable~=my then hint=who(t,s.vulnerable)..L(" 未宣告 UNO，可在下一行动前举报。"," forgot UNO; catch before the next action.")
        elseif s.drawn and can then hint=L("只能打刚摸到的牌，或选择结束回合。","Play the card just drawn, or pass.")
        elseif own and #own==2 and not s.called[my] then hint=L("打出倒数第二张前先点击 UNO!","Call UNO! before your next-to-last card.")
        else hint=L("匹配颜色、数字或符号；变色牌可任选颜色。","Match the active color or value; wild cards change the color.") end
        label(27,395,610,17,hint,muted,"ZoFontGameSmall")
    end
    if not own then
        label(29,420,606,25,L("观战席 · 所有手牌均朝下","SPECTATING · All hands face down"),muted,"ZoFontGame")
        seatRack(u,t,s,anchor,layout[anchor])
        return
    end
    local rail=layout[anchor]
    local ownTurn=not s.done and my==s.turn
    local ownWin=s.done and my==s.winner
    frame(u,rail.x,rail.y,rail.w,rail.h,ownTurn,ownWin,true)
    local hand={}
    for _,id in ipairs(own) do hand[#hand+1]=id end
    table.sort(hand,function(a,b)
        local ac,bc=colors[a],colors[b]
        if ac~=bc then return (ac==0 and 5 or ac)<(bc==0 and 5 or bc) end
        if ranks[a]~=ranks[b] then return ranks[a]<ranks[b] end
        return a<b
    end)
    local per=8
    local pages=math.max(1,math.ceil(#hand/per))
    local page=math.max(1,math.min(t.unoPage or 1,pages))
    if s.drawn and can and t._unoDrawn~=s.drawn then
        for j,id in ipairs(hand) do if id==s.drawn then page=math.floor((j-1)/per)+1;break end end
        t._unoDrawn=s.drawn
    elseif not s.drawn then t._unoDrawn=nil end
    t.unoPage=page
    local ownLabel=ownWin and L("你获胜！","YOU WIN!") or ownTurn and L("你的回合","YOUR TURN") or L("你的手牌","Your hand")
    label(32,422,184,27,ownLabel.." · "..#hand..L(" 张"," cards"),ownTurn and gold or ownWin and mint or ivory,"ZoFontGameSmall",TEXT_ALIGN_LEFT)
    label(218,424,219,24,tostring(s.totals[my] or 0)..L(" 分"," pts").." · "..shortName(who(t,my)),muted,"ZoFontGameSmall")
    button(454,422,40,27,"<",page>1 and function() t.unoPage=page-1;dirty(o) end or nil)
    label(499,424,82,23,page.." / "..pages,ivory,"ZoFontGameSmall")
    button(587,422,40,27,">",page<pages and function() t.unoPage=page+1;dirty(o) end or nil)
    if #hand==0 then label(30,457,604,89,L("已出完手牌！","Hand is empty!"),mint,"ZoFontWinH2") end
    -- Centre shorter hands; the eight-card page retains generous spacing and
    -- face sizes. Playable cards rise and get a luminous mint underline.
    local visible=math.min(per,math.max(0,#hand-(page-1)*per))
    local origin=math.floor((664-(visible*75-7))/2)
    for i=1,visible do
        local id=hand[(page-1)*per+i]
        if id then
            local play=can and G.canPlay(s,my,id) and not t.unoWild
            local function pick()
                if colors[id]==0 then t.unoWild={id=id,seq=s.seq};dirty(o)
                else t.act(PLAY,id,0) end
            end
            local x=origin+(i-1)*75
            paintCard(u,id,x,452+(play and 0 or 4),68,103,{active=play or s.drawn==id,fn=play and pick or nil})
            if play then rect(x+2,559,64,3,mint,.9,5) end
        end
    end
end

G.rules={
    {"目标","Goal","轮流匹配颜色、数字或功能牌，最先出完手牌获胜。胜者得其余玩家手牌分值之和（数字按牌面，功能20，变色50）；先到500分赢得系列。",
        "Match color or value and empty your hand first. The winner receives opposing remaining card values (numbers as shown, action 20, wild 50). First to 500 wins the series."},
    {"功能牌","Action cards","跳过使下家停一轮，反转改变顺序（双人时等于跳过），+2 使下家摸两张并跳过。禁止叠加罚摸牌。",
        "Skip skips the next player; Reverse changes direction (skip in two-player games); +2 makes the next player draw two and skip. No stacking."},
    {"变色与挑战","Wild and challenges","普通变色牌任选下一颜色。+4 只可在无当前颜色时合法打出；下家可挑战。挑战成功：前家摸4且下家正常行动；失败：下家摸6并跳过，接受则摸4并跳过。",
        "Wild changes color. +4 is legal only when you have no active-color card. The target may challenge: a correct challenge penalizes the offender 4, otherwise the challenger draws 6 and skips; accept draws 4 and skips."},
    {"摸牌与 UNO","Drawing and UNO","可选择摸一张，仅刚摸到的牌可立刻打出，否则过牌。剩两张时可先喊 UNO，再出倒数第二张；下一行动开始前未喊可被举报罚摸两张。",
        "Draw one card; only that card may be played immediately, otherwise pass. Call UNO before your next-to-last card. If missed, a catch before the next action draws two."}
}
