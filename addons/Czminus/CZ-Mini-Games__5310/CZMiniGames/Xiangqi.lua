-- Chinese chess, deterministic compact-seat game. All assets drawn by native UI.
local C=CZMiniGames
C.PartyGames=C.PartyGames or {}
local G={title={"中国象棋","Xiangqi"},min=2,max=2,ai=true}
C.PartyGames.xiangqi=G
local abs,floor=math.abs,math.floor
local names={{"帅","将","K"},{"仕","士","A"},{"相","象","E"},{"马","马","H"},{"车","车","R"},{"炮","炮","C"},{"兵","卒","P"}}
G.rules={
    "红先黑后。帅（将）在九宫内横直走一格，士斜走一格；象斜走两格，不得过河或塞象眼；马走日字，蹩马腿不能走；车直走且不能越子；炮不吃子时如车，吃子须恰隔一子；兵过河前只前进，过河后可左右平移，不得后退。双将不能照面，禁止自陷被将军。将死或困毙均为负。休闲规则：同一局面（含轮到谁走）三次重复、连续120半步无吃子且无兵移动或300半步上限判和，不作正式比赛长将长捉裁定。",
    "Red moves first. General: one orthogonal step inside the palace; adviser: one diagonal step inside palace. Elephant moves two diagonally, cannot cross river or jump a blocked eye. Horse moves one orthogonal then one diagonal; its leg must be clear. Chariot slides orthogonally. Cannon slides, captures over exactly one screen. Soldier advances; after crossing it may also move sideways, never backward. Generals must not face along an empty file; exposing your own general is illegal. Checkmate or stalemate loses. Casual draw at threefold same-position/side repetition, 120 half-moves without capture or soldier move, or 300 total half-moves; tournament perpetual check/chase adjudication not implemented."
}
local function xy(i) return (i-1)%9+1,floor((i-1)/9)+1 end
local function idx(x,y) if x>=1 and x<=9 and y>=1 and y<=10 then return (y-1)*9+x end end
local function side(v) return v>0 and 1 or 2 end
local function palace(x,y,p) return x>=4 and x<=6 and (p==1 and y>=8 or p==2 and y<=3) end
local function home(y,p) return p==1 and y>=6 or p==2 and y<=5 end
local function occupiedBetween(b,x,y,X,Y)
    if x~=X and y~=Y then return -1 end
    local dx,dy=X==x and 0 or (X>x and 1 or -1),Y==y and 0 or (Y>y and 1 or -1)
    local n=0;x,y=x+dx,y+dy
    while x~=X or y~=Y do if b[idx(x,y)] then n=n+1 end;x,y=x+dx,y+dy end
    return n
end
local function pseudo(b,i,j,p)
    if type(i)~="number" or type(j)~="number" or i==j or i<1 or j<1 or i>90 or j>90 or i~=floor(i) or j~=floor(j) then return false end
    local v,w=b[i],b[j]
    if not v or side(v)~=p or w and side(w)==p then return false end
    local x,y=xy(i);local X,Y=xy(j)
    local dx,dy=X-x,Y-y;local d,e=abs(dx),abs(dy);local k=abs(v)
    if k==1 then
        if w and abs(w)==1 and x==X and occupiedBetween(b,x,y,X,Y)==0 then return true end
        return d+e==1 and palace(X,Y,p)
    elseif k==2 then return d==1 and e==1 and palace(X,Y,p)
    elseif k==3 then return d==2 and e==2 and home(Y,p) and not b[idx(x+dx/2,y+dy/2)]
    elseif k==4 then
        if d==2 and e==1 then return not b[idx(x+dx/2,y)] end
        if d==1 and e==2 then return not b[idx(x,y+dy/2)] end
        return false
    elseif k==5 then return occupiedBetween(b,x,y,X,Y)==0
    elseif k==6 then return occupiedBetween(b,x,y,X,Y)==(w and 1 or 0)
    elseif k==7 then return dx==0 and dy==(p==1 and -1 or 1) or (not home(y,p) and d==1 and dy==0)
    end
    return false
end
local function checked(b,p)
    local king
    for i=1,90 do if b[i]==(p==1 and 1 or -1) then king=i;break end end
    if not king then return true end
    for i=1,90 do if b[i] and side(b[i])~=p and pseudo(b,i,king,3-p) then return true end end
    return false
end
local function legal(b,i,j,p)
    if not pseudo(b,i,j,p) then return false end
    local v,w=b[i],b[j];b[i],b[j]=nil,v
    local ok=not checked(b,p)
    b[i],b[j]=v,w
    return ok
end
local function moves(b,p,one)
    local r={}
    for i=1,90 do if b[i] and side(b[i])==p then
        for j=1,90 do if legal(b,i,j,p) then
            r[#r+1]={i,j};if one then return r end
        end end
    end end
    return r
end
local function key(b,p)
    local r={tostring(p)}
    for i=1,90 do r[#r+1]=string.char((b[i] or 0)+65) end
    return table.concat(r)
end
function G.new(n,seed)
    assert(n==2,"xiangqi needs 2 seats")
    local b={};local row={5,4,3,2,1,2,3,4,5}
    for x=1,9 do b[x]=-row[x];b[idx(x,10)]=row[x] end
    b[idx(2,3)],b[idx(8,3)]=-6,-6;b[idx(2,8)],b[idx(8,8)]=6,6
    for x=1,9,2 do b[idx(x,4)]=-7;b[idx(x,7)]=7 end
    return {b=b,turn=1,done=false,ply=0,quiet=0,seen={[key(b,1)]=1},seed=seed or 1}
end
function G.act(s,p,action,i,j)
    if s.done or s.turn~=p or action~=1 or not legal(s.b,i,j,p) then return false end
    local v,w=s.b[i],s.b[j]
    s.b[i],s.b[j]=nil,v;s.last={i,j};s.ply=s.ply+1
    s.quiet=(w or abs(v)==7) and 0 or s.quiet+1
    s.turn=3-p;s.check=checked(s.b,s.turn)
    if #moves(s.b,s.turn,true)==0 then s.done=true;s.winner=p;s.reason=s.check and "mate" or "stalemate"
    else
        local k=key(s.b,s.turn);s.seen[k]=(s.seen[k] or 0)+1
        if s.seen[k]>=3 or s.quiet>=120 or s.ply>=300 then s.done=true;s.winner=0;s.reason="draw" end
    end
    return true
end
G.legal,G.checked,G.moves=legal,checked,moves
local values={100000,120,120,300,620,345,95}
local function eval(b,p)
    local score=0
    for i=1,90 do local v=b[i]
        if v then
            local _,y=xy(i)
            local z=values[abs(v)]
            if abs(v)==7 then z=z+(side(v)==1 and (10-y) or (y-1))*11 end
            score=score+(side(v)==p and z or -z)
        end
    end
    return score
end
function G.aiMove(s,p,level)
    if s.done or s.turn~=p then return end
    local b=s.b
    local ms=moves(b,p)
    if #ms==0 then return end
    if (level or 2)==1 then local m=ms[(s.seed+s.ply*97)%#ms+1];return 1,m[1],m[2] end
    local rank={}
    for _,m in ipairs(ms) do
        local i,j=m[1],m[2];local v,w=b[i],b[j];b[i],b[j]=nil,v
        local x,y=xy(j)
        local score=eval(b,p)+((5-abs(5-x))*.8)+(checked(b,3-p) and 25 or 0)
        if w and abs(w)==1 then score=score+100000 end
        b[i],b[j]=v,w
        rank[#rank+1]={i=i,j=j,score=score}
    end
    table.sort(rank,function(a,b) if a.score==b.score then if a.i==b.i then return a.j<b.j end return a.i<b.i end return a.score>b.score end)
    local best,bv=nil,-math.huge
    -- Limit search cost for low-end clients; medium and advanced both look at replies.
    for k=1,math.min(#rank,(level==3 and 14 or 6)) do
        local m=rank[k];local i,j=m.i,m.j;local v,w=b[i],b[j];b[i],b[j]=nil,v
        local opp=moves(b,3-p);local val=math.huge
        if #opp==0 then val=1000000
        else
            for _,r in ipairs(opp) do
                local a,z=r[1],r[2];local q,h=b[a],b[z];b[a],b[z]=nil,q
                val=math.min(val,eval(b,p)+(checked(b,p) and -35 or 0))
                b[a],b[z]=q,h
            end
        end
        b[i],b[j]=v,w
        val=val+m.score*.05
        if val>bv then best,bv=m,val end
    end
    return 1,best.i,best.j
end
function G.draw(o,t,u)
    local s=t.s;local L=u.L;local label,rect,bevel,area=u.label,u.rect,u.bevel,u.area
    local gold,ivory,red,blue="E8C98B","F6F2E8","C75443","293944"
    local seat=t.mySeat
    if t.xqState~=s then t.xqState=s;t.xqSelect=nil end
    if t.xqPly~=s.ply then t.xqPly=s.ply;t.xqSelect=nil;t.xqMotion=s.last and (u.frameTime and u.frameTime() or 0) end
    local can=t.canAct and seat==s.turn and not s.done
    local x0,y0,step=53,114,44
    rect(25,78,444,493,"0B141A",.92)
    bevel(31,85,432,480,"694F32",.98,2)
    if C.CollectionSkin then C.CollectionSkin.procedural(o,u,"xiangqi","table",38,92,418,466,"D2AF79",1,3,rect,"v_wood")
    else rect(38,92,418,466,"D2AF79",1,3) end
    for row=1,10 do rect(x0,y0+(row-1)*step,step*8,2,"5B3D25",.82,4) end
    for col=1,9 do
        local x=x0+(col-1)*step
        if col==1 or col==9 then rect(x,y0,2,step*9,"5B3D25",.82,4)
        else
            rect(x,y0,2,step*4,"5B3D25",.82,4)
            rect(x,y0+step*5,2,step*4,"5B3D25",.82,4)
        end
    end
    for k=0,1 do
        local yy=y0+step*(k==0 and 0 or 7)
        for p=0,40 do
            local f=p/40
            rect(x0+step*(3+2*f),yy+step*2*f,3,3,"775039",.8,4)
            rect(x0+step*(5-2*f),yy+step*2*f,3,3,"775039",.8,4)
        end
    end
    label(55,y0+step*4+4,180,35,L("楚河","CHU"),"634222","ZoFontWinH2")
    label(225,y0+step*4+4,177,35,L("汉界","HAN"),"634222","ZoFontWinH2")
    local sel=t.xqSelect
    for i=1,90 do
        local x,y=xy(i);local xx,yy=x0+(x-1)*step,y0+(y-1)*step
        local v=s.b[i]
        local selected=sel==i
        if selected or (s.last and (s.last[1]==i or s.last[2]==i)) then rect(xx-19,yy-19,38,38,selected and "FFE16A" or "FFE3AA",selected and .85 or .25,5) end
        if sel and can and legal(s.b,sel,i,seat) then rect(xx-5,yy-5,10,10,"61C48B",.9,6) end
        if v then
            local n=names[abs(v)]
            local shadow=rect(xx-19,yy-16,39,39,"4B3019",.58,5)
            local art
            if u.image then art=u.image(xx-19,yy-19,38,38,"v_wstone",nil,1,6)
            else art=bevel(xx-19,yy-19,38,38,"F3D8A5",1,6) end
            local stripe=rect(xx-15,yy+14,30,2,v>0 and red or blue,.8,7)
            local text=L(v>0 and n[1] or n[2],n[3])
            local glyph=label(xx-19,yy-20,38,39,text,v>0 and "A12724" or "25323A","ZoFontWinH2")
            if s.last and s.last[2]==i and t.xqMotion and art and u.frameTime then
                if u.motion and u.position and u.frameTime()-t.xqMotion<.30 then
                    local ax,ay=xy(s.last[1]);local fx,fy=x0+(ax-1)*step,y0+(ay-1)*step
                    u.motion(t.xqMotion,.30,function(z)
                        local k=1-(1-z)^3;local px,py=fx+(xx-fx)*k,fy+(yy-fy)*k-math.sin(z*math.pi)*8
                        u.position(shadow,px-19,py-16,39,39)
                        u.position(art,px-19,py-19,38,38)
                        u.position(stripe,px-15,py+14,30,2)
                        u.position(glyph,px-19,py-20,38,39)
                    end)
                elseif u.arrive and u.frameTime()-t.xqMotion<.25 then u.arrive(art,xx-19,yy-19,38,38,t.xqMotion,.25,.85) end
            end
        end
        if can then
            area(xx-21,yy-21,42,42,function()
                if s.b[i] and side(s.b[i])==seat then t.xqSelect=t.xqSelect==i and nil or i;o.dirty=true
                elseif t.xqSelect and legal(s.b,t.xqSelect,i,seat) then t.act(1,t.xqSelect,i);t.xqSelect=nil;o.dirty=true end
            end)
        end
    end
    u.card(479,86,157,135,"30424D")
    label(484,94,147,30,L("红方","RED"),"F39A8B","ZoFontWinH3")
    label(484,126,147,43,t.names[1] or L("红方","Red"),ivory)
    label(484,174,147,28,s.turn==1 and not s.done and L("行棋","TO MOVE") or "",gold)
    u.card(479,231,157,135,"30424D")
    label(484,239,147,30,L("黑方","BLACK"),"BDCFDB","ZoFontWinH3")
    label(484,271,147,43,t.names[2] or L("黑方","Black"),ivory)
    label(484,319,147,28,s.turn==2 and not s.done and L("行棋","TO MOVE") or "",gold)
    u.card(479,377,157,190,"20333F")
    label(484,386,147,55,s.done and (s.winner==0 and L("和棋","Draw") or (s.winner==1 and L("红方胜","Red wins") or L("黑方胜","Black wins"))) or (s.check and L("将军！","CHECK!") or L("选择棋子","Select a piece")),s.check and "FFA281" or gold,"ZoFontWinH3")
    label(486,446,143,48,L("步数 ","Moves ")..s.ply,ivory)
    label(486,493,143,62,L("点棋子，再点绿色可走位置。","Click a piece,\nthen a green destination."),"B6C3CC","ZoFontGameSmall")
end
