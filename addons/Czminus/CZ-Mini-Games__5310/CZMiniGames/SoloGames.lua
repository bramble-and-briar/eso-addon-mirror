-- Three lightweight deterministic puzzles, playable while waiting in a group.
-- Actions are validated by each engine and use compact integers only.
local C=CZMiniGames
C.PartyGames=C.PartyGames or {}
local floor,max,min=math.floor,math.max,math.min
local function rng(seed) return {v=max(1,(tonumber(seed) or 1)%2147483647)} end
local function random(r,n) r.v=(r.v*48271)%2147483647;return r.v%n+1 end
local function shuffle(a,r)
    for i=#a,2,-1 do local j=random(r,i);a[i],a[j]=a[j],a[i] end
end
local function integer(n,a,b) return type(n)=="number" and n==floor(n) and n>=a and n<=b end
local function nextTurn(s) s.turn=s.turn%s.n+1 end
local function names(t,p,L) return t.names[p] or L("玩家","Player").." "..p end
local gold,ivory,mint,muted,red="E8C98B","F6F2E8","8EE2CB","B6C3CC","F3A58F"
local h3,small="ZoFontWinH3","ZoFontGameSmall"
local function panel(o,u,game,x,y,w,h)
    u.rect(x+2,y+4,w,h,"05090C",.8,1)
    u.bevel(x,y,w,h,"796046",.9,2)
    if C.CollectionSkin and C.CollectionSkin.item(o,game,"table") and u.image then
        u.image(x+3,y+3,w-6,h-6,C.CollectionSkin.texture(o,game,"table","genericboard"),nil,1,3)
    else u.rect(x+3,y+3,w-6,h-6,"15252E",1,3) end
end
local function info(u,L,t,s,title,lines)
    u.card(470,82,166,485,"243C47")
    u.label(477,91,152,44,title,gold,h3)
    for p=1,s.n do
        local y=143+(p-1)*74
        u.rect(479,y,148,66,s.turn==p and not s.done and "435A4A" or "293E4B",.78,3)
        u.label(482,y+3,141,29,names(t,p,L),ivory)
        u.label(482,y+32,141,30,lines[p] or "",s.turn==p and mint or muted)
    end
end

-- 2048. One board in solo, independent identical-seed boards in a two-seat duel.
local P={title={"2048","2048"},min=1,max=2,ai=false}
C.PartyGames.puzzle2048=P
P.rules={
    "点击箭头向四个方向滑动。相邻同数字方块每次滑动最多合并一次，合并的新方块计入分数。每次有效移动随机生成2或4。单人直到无路可走；双人使用同种子独立棋盘轮流移动，最多每人120步或各自无路可走，分高者胜，相同则和。2048达成仍可继续。每局刷新，积分不是ESO金币。",
    "Use the four direction buttons to slide. Equal tiles merge once per move; the merged value adds to score. A successful move spawns 2 or 4. Solo continues until no moves remain. In a two-player duel, players alternate on separate boards with the same seed, up to 120 successful moves each or until blocked. Highest score wins; equal scores draw. Keep playing after reaching 2048. Scores are not ESO currency."
}
local function spawn(p)
    local a={}
    for i=1,16 do if p.b[i]==0 then a[#a+1]=i end end
    if #a>0 then local i=a[random(p.r,#a)];p.b[i]=random(p.r,10)==1 and 4 or 2;p.spawn=i end
end
local function shifted(b,dir)
    local out={};local points=0;local origins={}
    for line=0,3 do
        local ix={}
        for j=0,3 do
            ix[#ix+1]=dir==1 and (j*4+line+1) or dir==2 and (line*4+j+1) or dir==3 and ((3-j)*4+line+1) or (line*4+4-j)
        end
        local q,src={},{}
        for _,i in ipairs(ix) do if b[i]~=0 then q[#q+1]=b[i];src[#src+1]=i end end
        local a,orig={},{};local i=1
        while i<=#q do
            if q[i]==q[i+1] then a[#a+1]=q[i]*2;orig[#a]={src[i],src[i+1]};points=points+q[i]*2;i=i+2
            else a[#a+1]=q[i];orig[#a]={src[i]};i=i+1 end
        end
        for z=1,4 do out[ix[z]]=a[z] or 0;origins[ix[z]]=orig[z] end
    end
    local changed=false
    for i=1,16 do if b[i]~=out[i] then changed=true;break end end
    return out,points,changed,origins
end
P.shifted=shifted
local function alive(p)
    for k=1,4 do local _,_,ok=shifted(p.b,k);if ok then return true end end
    return false
end
function P.new(n,seed)
    assert(n==1 or n==2)
    local s={n=n,turn=1,done=false,players={}}
    for i=1,n do
        local p={b={},score=0,steps=0,r=rng(seed)}
        for j=1,16 do p.b[j]=0 end
        spawn(p);spawn(p);s.players[i]=p
    end
    return s
end
function P.act(s,seat,action,a)
    if s.done or seat~=s.turn or action~=1 or not integer(a,1,4) then return false end
    local p=s.players[seat];local b,delta,changed,origins=shifted(p.b,a)
    if not changed then return false end
    p.b=b;p.origins=origins;p.score=p.score+delta;p.steps=p.steps+1;spawn(p)
    p.done=not alive(p) or (s.n==2 and p.steps>=120)
    if p.done and (s.n==1 or s.players[3-seat].done) then
        s.done=true
        if s.n==1 then s.winner=seat
        else local x,y=s.players[1].score,s.players[2].score;s.winner=x==y and 0 or (x>y and 1 or 2) end
    elseif s.n==2 and not s.players[3-seat].done then nextTurn(s) end
    return true
end
local tileColors={[0]="34434C",[2]="E2D0AA",[4]="DABE83",[8]="D69453",[16]="C77745",[32]="BB6044",[64]="A9443C",[128]="B99B4D",[256]="B7A039",[512]="A8962E",[1024]="A88727",[2048]="8D7F25"}
function P.draw(o,t,u)
    local s,L=t.s,u.L
    local view=t.p2048View or t.mySeat or s.turn
    if not s.players[view] then view=1 end
    local p=s.players[view]
    panel(o,u,"puzzle2048",26,82,426,426)
    local function pos(i) return 39+(i-1)%4*103,95+floor((i-1)/4)*103 end
    local key=p.steps..":"..view
    if t.p2048State~=s or t.p2048Key~=key then
        t.p2048State=s;t.p2048Key=key;t.p2048Motion=u.frameTime and u.frameTime() or 0
    end
    for i=1,16 do local x,y=pos(i);u.bevel(x,y,96,96,tileColors[0],.94,4) end
    for i=1,16 do
        local x,y=pos(i);local v=p.b[i]
        if v>0 then
            local skinned=C.CollectionSkin and C.CollectionSkin.item(o,"puzzle2048","piece") and u.image
            local art=skinned and u.image(x,y,96,96,C.CollectionSkin.texture(o,"puzzle2048","piece","genericpiece"),tileColors[v] or "54798A",.94,5)
                or u.bevel(x,y,96,96,tileColors[v] or "54798A",.94,5)
            local glyph=u.label(x,y,96,96,tostring(v),not skinned and v<=4 and "594A38" or ivory,"ZoFontWinH1")
            if p.steps>0 and u.frameTime and art and u.frameTime()-t.p2048Motion<.3 then
                local orig=p.origins and p.origins[i]
                if orig and u.motion and u.position then
                    local a,b=pos(orig[1])
                    u.motion(t.p2048Motion,.28,function(z)
                        local z1=1-(1-z)^3;local px,py=a+(x-a)*z1,b+(y-b)*z1
                        local bump=#orig==2 and math.sin(math.pi*z)*5 or 0
                        u.position(art,px-bump,py-bump,96+bump*2,96+bump*2)
                        u.position(glyph,px-bump,py-bump,96+bump*2,96+bump*2)
                    end)
                elseif p.spawn==i and u.arrive then u.arrive(art,x,y,96,96,t.p2048Motion,.28,.65) end
            end
        end
    end
    local scores={}
    for i=1,s.n do scores[i]=L("分数 ","Score ")..s.players[i].score end
    info(u,L,t,s,"2048",scores)
    local can=t.canAct and not s.done and view==t.mySeat and s.turn==view
    for i,txt in ipairs({L("↑ 上","↑ Up"),L("← 左","← Left"),L("↓ 下","↓ Down"),L("→ 右","→ Right")}) do
        local _,_,valid=shifted(p.b,i)
        u.button(26+(i-1)*107,520,101,42,txt,can and valid and function() t.act(1,i,0) end or nil,true)
    end
    if s.n==2 then
        for i=1,2 do u.button(479+(i-1)*76,300,70,34,L("棋盘 ","Board ")..i,function() t.p2048View=i;o.dirty=true end,i==view) end
        u.label(480,343,146,56,L("步数 ","Moves ")..p.steps.." / 120",muted)
    else u.label(482,230,145,56,L("步数 ","Moves ")..p.steps,muted) end
    u.label(480,410,146,95,s.done and (s.winner==0 and L("平局","Draw") or L("结束","Finished")) or (p.done and L("棋盘已结束","Board finished") or L("滑动合并\n相同数字。","Slide and\nmerge equal tiles.")),gold,h3)
end

-- Minesweeper, shared board. Safe opening generated on first actual reveal.
local M={title={"扫雷","Minesweeper"},min=1,max=2,ai=false,variants={{"入门","Easy"},{"标准","Normal"},{"进阶","Hard"}}}
C.PartyGames.minesweeper=M
M.rules={
    "点击方格翻开；标旗模式下点击可插拔旗帜。首次翻开保证安全，数字是周围8格的地雷数。零格自动展开。双人合作轮流翻格/插旗，目标翻开全部安全格，踩雷则全队失败。若已翻开的数字周围旗数等于其数字，可点击数字快速翻开其他相邻格（标错旗可能踩雷）。分数是个人翻开安全格数量。",
    "Reveal tiles; Flag mode places or removes flags. First reveal and its neighbors are safe. Numbers count the eight adjacent mines; zero tiles expand automatically. Two players cooperate and alternate every reveal or flag. Reveal all safe tiles to win; hitting a mine loses. Click an open number when its adjacent flags match to chord-reveal the remaining neighbors (wrong flags can cause defeat). Personal score is safe cells revealed."
}
local function adj(s,i)
    local x,y=(i-1)%s.w+1,floor((i-1)/s.w)+1
    local a={}
    for dy=-1,1 do for dx=-1,1 do
        if (dx~=0 or dy~=0) and x+dx>=1 and x+dx<=s.w and y+dy>=1 and y+dy<=s.h then a[#a+1]=(y+dy-1)*s.w+x+dx end
    end end
    return a
end
function M.new(n,seed,variant)
    assert(n==1 or n==2)
    return {n=n,turn=1,done=false,w=12,h=10,count=({12,20,28})[variant or 1] or 20,r=rng(seed),mine={},open={},flag={},value={},scores={0,0},revealed=0}
end
local function lay(s,i)
    local safe={[i]=true};for _,j in ipairs(adj(s,i)) do safe[j]=true end
    local a={};for j=1,s.w*s.h do if not safe[j] then a[#a+1]=j end end
    shuffle(a,s.r)
    for j=1,s.count do s.mine[a[j]]=true end
    for j=1,s.w*s.h do
        local c=0;for _,k in ipairs(adj(s,j)) do if s.mine[k] then c=c+1 end end;s.value[j]=c
    end
    s.laid=true
end
local function reveal(s,seat,starts)
    local q={};for _,i in ipairs(starts) do q[#q+1]=i end
    local at=1;local any=false
    while at<=#q do
        local i=q[at];at=at+1
        if not s.open[i] and not s.flag[i] then
            s.open[i]=true;any=true;s.last=i
            if s.mine[i] then s.done=true;s.winner=0;s.exploded=i;return true end
            s.revealed=s.revealed+1;s.scores[seat]=s.scores[seat]+1
            if s.value[i]==0 then for _,j in ipairs(adj(s,i)) do if not s.open[j] then q[#q+1]=j end end end
        end
    end
    if s.revealed==s.w*s.h-s.count then s.done=true;s.winner=1;s.cleared=true end
    return any
end
function M.act(s,seat,action,i)
    if s.done or seat~=s.turn or not integer(i,1,s.w*s.h) then return false end
    if action==2 and not s.open[i] then s.flag[i]=not s.flag[i] or nil;s.last=i
    elseif action==1 then
        if s.flag[i] then return false end
        local a={i}
        if s.open[i] then
            if s.value[i]==0 then return false end
            local c=0;a={}
            for _,j in ipairs(adj(s,i)) do if s.flag[j] then c=c+1 elseif not s.open[j] then a[#a+1]=j end end
            if c~=s.value[i] or #a==0 then return false end
        end
        if not s.laid then lay(s,i) end
        if not reveal(s,seat,a) then return false end
    else return false end
    if not s.done then nextTurn(s) end
    return true
end
local numColors={[1]="76B7F8",[2]="76DEA1",[3]="F38884",[4]="BAA2EC",[5]="F3C77E",[6]="7DD9D8",[7]="F2E7D8",[8]="D2A7BD"}
function M.draw(o,t,u)
    local s,L=t.s,u.L
    panel(o,u,"minesweeper",26,84,425,403)
    local can=t.canAct and not s.done and t.mySeat==s.turn
    local flags=0
    for i=1,s.w*s.h do
        local x,y=35+(i-1)%s.w*34,94+floor((i-1)/s.w)*38
        local opened=s.open[i];local flagged=s.flag[i];if flagged then flags=flags+1 end
        local boom=s.mine[i] and s.done
        local col=opened and "172731" or "405D6D"
        if i==s.exploded then col="912E28" elseif flagged then col="514431" end
        if opened then u.rect(x,y,32,36,col,1,4)
        elseif C.CollectionSkin then C.CollectionSkin.procedural(o,u,"minesweeper","piece",x,y,32,36,col,.98,4,u.bevel)
        else u.bevel(x,y,32,36,col,.98,4) end
        if i==s.last then u.rect(x+1,y+1,30,2,gold,.9,6) end
        if boom then u.label(x,y,32,36,"✹",red,h3)
        elseif flagged then u.label(x,y,32,36,L("旗","F"),gold,h3)
        elseif opened and s.value[i] and s.value[i]>0 then u.label(x,y,32,36,tostring(s.value[i]),numColors[s.value[i]],h3) end
        if can then u.area(x,y,32,36,function() t.act(t.mineFlag and 2 or 1,i,0) end) end
    end
    local scores={}
    for p=1,s.n do scores[p]=L("翻开 ","Opened ")..s.scores[p] end
    info(u,L,t,s,L("合作扫雷","MINE FIELD"),scores)
    u.label(480,299,145,60,L("地雷 ","Mines ")..s.count.."\n"..L("已标旗 ","Flags ")..flags,ivory,h3)
    u.label(480,366,145,60,L("安全格 ","Safe ")..s.revealed.." / "..(s.w*s.h-s.count),mint)
    u.label(479,441,147,91,s.done and (s.cleared and L("全部清除！","FIELD CLEAR!") or L("踩雷！","MINE HIT!")) or L("先翻开，再标旗。","Reveal safely;\nflag suspect tiles."),s.done and (s.cleared and mint or red) or muted,h3)
    u.button(26,502,205,49,L("翻开 / 快速翻格","Reveal / Chord"),can and function() t.mineFlag=false;o.dirty=true end or nil,not t.mineFlag)
    u.button(242,502,209,49,L("标旗模式","Flag mode"),can and function() t.mineFlag=true;o.dirty=true end or nil,t.mineFlag)
end

-- Link matching: 8x8 pairs with a free border, <=2 right-angle turns.
local J={title={"连连看","Link Match"},min=1,max=2,ai=false}
C.PartyGames.linkmatch=J
J.rules={
    "选择两个相同图案；可用最多两次90度转弯的路径连通且路径不穿过其他方块，即可消除。棋盘外围也可通过。无合法配对时自动重排剩余方块，提示会标出一个可消除的配对（提示不扣分）。双人合作轮流消除，记录个人配对数；清空棋盘共同胜利。",
    "Choose two matching symbols with a path of at most two 90-degree turns through empty cells; the outside border is allowed. If no move remains, the remaining tiles are automatically shuffled. Hint highlights a valid pair for free. Two-player co-op alternates successful matches and tracks individual pairs. Clear the board together."
}
local function coords(i) return (i-1)%8+1,floor((i-1)/8)+1 end
local function inside(x,y) return x>=1 and x<=8 and y>=1 and y<=8 end
local function cell(x,y) return (y-1)*8+x end
local dx={1,0,-1,0};local dy={0,1,0,-1}
local function path(s,i,j,ignoreType)
    if not integer(i,1,64) or not integer(j,1,64) or i==j or not s.b[i] or not s.b[j] or not ignoreType and s.b[i]~=s.b[j] then return end
    local x,y=coords(i);local X,Y=coords(j)
    local q={{x=x,y=y,d=0,k=0}};local seen={};local at=1
    while at<=#q do
        local p=q[at];at=at+1
        if p.x==X and p.y==Y then
            local r={};while p do table.insert(r,1,{p.x,p.y});p=p.prev end;return r
        end
        for d=1,4 do
            local a,b=p.x+dx[d],p.y+dy[d]
            local k=p.k+(p.d~=0 and p.d~=d and 1 or 0)
            if a>=0 and a<=9 and b>=0 and b<=9 and k<=2 and
                (a==X and b==Y or not inside(a,b) or not s.b[cell(a,b)]) then
                local id=(b*10+a)*5+d
                if seen[id]==nil or seen[id]>k then
                    seen[id]=k;q[#q+1]={x=a,y=b,d=d,k=k,prev=p}
                end
            end
        end
    end
end
J.path=path
local function hint(s)
    for i=1,64 do if s.b[i] then for j=i+1,64 do
        if s.b[j]==s.b[i] and path(s,i,j) then return i,j end
    end end end
end
J.hint=hint
local function ensure(s)
    if s.left==0 or hint(s) then return end
    local a,b={},{}
    for i=1,64 do if s.b[i] then a[#a+1]=i;b[#b+1]=s.b[i] end end
    for k=1,16 do
        shuffle(b,s.r);for j,i in ipairs(a) do s.b[i]=b[j] end
        if hint(s) then s.shuffles=s.shuffles+1;return end
    end
    -- Guaranteed visible pair: choose any two cells with a geometrically legal
    -- path, then swap a matching mate into the second cell.
    for k,i in ipairs(a) do for h=k+1,#a do
        local j=a[h]
        if path(s,i,j,true) then
            for _,z in ipairs(a) do if z~=i and s.b[z]==s.b[i] then
                s.b[j],s.b[z]=s.b[z],s.b[j];s.shuffles=s.shuffles+1;return
            end end
        end
    end end
    -- In a connected rectangular border at least a boundary pair should exist.
    -- Never silently award victory on invalid state.
    s.stuck=true;s.done=true;s.winner=0
end
function J.new(n,seed)
    assert(n==1 or n==2)
    local s={n=n,turn=1,done=false,b={},r=rng(seed),left=64,scores={0,0},shuffles=0,ply=0}
    for i=1,32 do local k=(i-1)%16+1;s.b[#s.b+1]=k;s.b[#s.b+1]=k end
    shuffle(s.b,s.r);ensure(s);return s
end
function J.act(s,seat,action,i,j)
    if s.done or seat~=s.turn or action~=1 then return false end
    local p=path(s,i,j);if not p then return false end
    s.b[i],s.b[j]=nil,nil;s.left=s.left-2;s.scores[seat]=s.scores[seat]+1
    s.last=p;s.ply=s.ply+1
    if s.left==0 then s.done=true;s.winner=1;s.cleared=true else nextTurn(s);ensure(s) end
    return true
end
local symbols={"I","II","III","IV","V","VI","VII","VIII","IX","X","XI","XII","XIII","XIV","XV","XVI"}
local shades={"DA8470","DCC17A","7DB5CB","85C99F","9B91D6","DBA1CF","9CC6BA","B7B686"}
function J.draw(o,t,u)
    local s,L=t.s,u.L
    if t.linkState~=s or t.linkPly~=s.ply then t.linkState=s;t.linkPly=s.ply;t.linkSelect=nil;t.linkHint=nil;t.linkMotion=u.frameTime and u.frameTime() or 0 end
    local can=t.canAct and not s.done and t.mySeat==s.turn
    panel(o,u,"linkmatch",26,83,424,416)
    local bx,by,step=54,110,46
    local function point(x,y) return bx+(x-1)*step+22,by+(y-1)*step+22 end
    if s.last then
        for k=2,#s.last do
            local a,b=s.last[k-1],s.last[k];local x,y=point(a[1],a[2]);local X,Y=point(b[1],b[2])
            u.rect(min(x,X)-2,min(y,Y)-2,max(4,math.abs(x-X)+4),max(4,math.abs(y-Y)+4),"86E9C4",.5,3)
        end
    end
    for i=1,64 do
        local ix,iy=coords(i);local x,y=bx+(ix-1)*step,by+(iy-1)*step
        local k=s.b[i]
        if k then
            local selected=t.linkSelect==i or (t.linkHint and (i==t.linkHint[1] or i==t.linkHint[2]))
            u.rect(x+1,y+3,43,43,"05090C",.65,4)
            if C.CollectionSkin then C.CollectionSkin.procedural(o,u,"linkmatch","piece",x,y,43,43,selected and "E6C66C" or "E4D0A7",1,5,u.bevel)
            else u.bevel(x,y,43,43,selected and "E6C66C" or "E4D0A7",1,5) end
            u.rect(x+4,y+4,35,35,shades[(k-1)%8+1],.96,6)
            u.rect(x+7,y+7,29,29,"17313C",.88,7)
            u.label(x+2,y,39,43,symbols[k],ivory,k>8 and small or h3)
            if can then u.area(x,y,43,43,function()
                if not t.linkSelect then t.linkSelect=i
                elseif t.linkSelect==i then t.linkSelect=nil
                elseif path(s,t.linkSelect,i) then t.act(1,t.linkSelect,i);t.linkSelect=nil;t.linkHint=nil
                else t.linkSelect=i end;o.dirty=true
            end) end
        end
    end
    local scores={}
    for p=1,s.n do scores[p]=L("配对 ","Pairs ")..s.scores[p] end
    info(u,L,t,s,L("连连看","LINK MATCH"),scores)
    u.label(479,302,148,55,L("剩余 ","Tiles ")..s.left,mint,h3)
    u.label(479,365,148,46,L("重排 ","Shuffles ")..s.shuffles,muted)
    u.label(479,435,148,95,s.done and (s.cleared and L("全部消除！","BOARD CLEAR!") or L("无解","No route")) or L("相同图案\n最多两次转弯","Match symbols\nat most 2 turns."),gold,h3)
    u.button(26,516,205,43,L("提示配对","Hint"),can and function() local i,j=hint(s);t.linkHint={i,j};o.dirty=true end or nil,true)
    u.button(242,516,208,43,L("取消选中","Clear selection"),can and function() t.linkSelect=nil;t.linkHint=nil;o.dirty=true end or nil)
end
