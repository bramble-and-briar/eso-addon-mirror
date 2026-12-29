-- CZ Mini Games: Draw & Guess. Deterministic, bounded party-game engine.
-- No AI, chat access, money, audio assets or external network services.
-- The public group protocol is not secret: ordinary UI hides answers,
-- but modified clients may reconstruct words. Play with trusted friends.
local C = CZMiniGames
C.PartyGames = C.PartyGames or {}
local G = {min=3,max=12,ai=false,anyTurn=true,title={"你画我猜","Draw & Guess"},
    variants={{"每人画一次","One turn each"},{"每人画两次","Two turns each"}}}
C.PartyGames.drawguess = G
local floor,abs,min,max = math.floor,math.abs,math.min,math.max
local DRAW,GUESS,FINISH,CLEAR,UNDO,NEXT,POLY=1,2,3,4,5,6,7
G.actions={DRAW=DRAW,GUESS=GUESS,FINISH=FINISH,CLEAR=CLEAR,UNDO=UNDO,NEXT=NEXT,POLY=POLY}
local GW,GH,MAX_STROKES,MAX_ATTEMPTS=28,16,70,8
local palette={"222E37","D94C4C","FF9C46","F2CF49","4AA760","3C91DD","8659CA","B67B51","F8F6EC"}
-- Answers accept either language, plus common aliases. No raw text is sent.
local words={
    {"苹果","apple"},{"香蕉","banana"},{"西瓜","watermelon"},{"葡萄","grapes","grape"},{"草莓","strawberry"},{"柠檬","lemon"},
    {"梨","pear"},{"菠萝","pineapple"},{"桃子","peach"},{"樱桃","cherry","cherries"},{"玉米","corn"},{"胡萝卜","carrot"},
    {"蘑菇","mushroom"},{"蛋糕","cake"},{"面包","bread"},{"冰淇淋","ice cream","icecream","雪糕"},{"披萨","pizza","比萨"},
    {"汉堡","burger","hamburger","汉堡包"},{"寿司","sushi"},{"鸡蛋","egg"},{"甜甜圈","donut","doughnut"},
    {"咖啡","coffee"},{"茶杯","tea cup","teacup","杯子","cup"},{"鱼","fish"},{"猫","cat","小猫"},
    {"狗","dog","小狗"},{"兔子","rabbit","bunny"},{"熊猫","panda"},{"蝴蝶","butterfly"},{"企鹅","penguin"},
    {"大象","elephant"},{"长颈鹿","giraffe"},{"乌龟","turtle"},{"蛇","snake"},{"狮子","lion"},{"猴子","monkey"},
    {"猫头鹰","owl"},{"蜗牛","snail"},{"螃蟹","crab"},{"鲸鱼","whale"},{"章鱼","octopus"},{"蜜蜂","bee"},
    {"鲨鱼","shark"},{"刺猬","hedgehog"},{"鳄鱼","crocodile","alligator"},{"马","horse"},{"羊","sheep"},{"鸡","chicken"},
    {"太阳","sun"},{"月亮","moon"},{"星星","star"},{"彩虹","rainbow"},{"雪人","snowman"},{"火山","volcano"},
    {"云","cloud"},{"雨伞","umbrella"},{"雪花","snowflake"},{"花","flower"},{"树","tree"},{"仙人掌","cactus"},
    {"叶子","leaf"},{"山","mountain"},{"火","fire"},{"海浪","wave"},{"闪电","lightning"},{"瀑布","waterfall"},
    {"钥匙","key"},{"眼镜","glasses","spectacles"},{"时钟","clock"},{"手表","watch"},{"火箭","rocket"},{"飞机","airplane","plane","aeroplane"},
    {"汽车","car"},{"自行车","bicycle","bike"},{"火车","train"},{"轮船","ship","boat"},{"热气球","hot air balloon","balloon"},
    {"潜水艇","submarine"},{"直升机","helicopter"},{"相机","camera"},{"望远镜","telescope"},{"灯","lamp","light"},
    {"蜡烛","candle"},{"灯泡","light bulb","lightbulb"},{"手机","phone","mobile phone","smartphone"},{"电脑","computer","pc"},
    {"书","book"},{"铅笔","pencil"},{"剪刀","scissors"},{"牙刷","toothbrush"},{"锤子","hammer"},{"梯子","ladder"},
    {"椅子","chair"},{"床","bed"},{"沙发","sofa","couch"},{"房子","house","home"},{"城堡","castle"},{"桥","bridge"},
    {"帐篷","tent"},{"金字塔","pyramid"},{"风车","windmill"},{"吉他","guitar"},{"钢琴","piano"},{"鼓","drum"},
    {"小提琴","violin"},{"足球","soccer ball","football","soccer"},{"篮球","basketball"},{"网球","tennis ball","tennis"},
    {"羽毛球","badminton","shuttlecock"},{"风筝","kite"},{"礼物","gift","present"},{"皇冠","crown"},{"钻石","diamond"},
    {"心形","heart","爱心"},{"王冠","royal crown"},{"铃铛","bell"},{"剑","sword"},{"盾牌","shield"},{"魔法杖","wand","staff"},
    {"药水","potion"},{"宝箱","treasure chest","chest"},{"龙","dragon"},{"幽灵","ghost"},{"骷髅","skull","skeleton"},
    {"魔法帽","wizard hat"},{"南瓜","pumpkin"},{"蜘蛛","spider"},{"机器人","robot"},{"海盗","pirate"},{"宇航员","astronaut"},
    {"牙齿","tooth","teeth"},{"手","hand"},{"脚","foot"},{"耳朵","ear"},{"眼睛","eye"},{"鼻子","nose"}
}
G.wordCount=#words
local function integer(v,lo,hi) return type(v)=="number" and v==floor(v) and v>=lo and v<=hi end
local function rand(s,n)
    -- Park-Miller arithmetic stays below 2^53 in Lua doubles.
    s.rng=(s.rng*16807)%2147483647
    return 1+(s.rng%n)
end
local function shuffle(s)
    local bag={}
    for i=1,#words do bag[i]=i end
    for i=#bag,2,-1 do local j=rand(s,i);bag[i],bag[j]=bag[j],bag[i] end
    return bag
end
local function norm(str)
    if type(str)~="string" then return "" end
    -- Strip whitespace and punctuation, including common Chinese marks.
    str=str:lower():gsub("[%s%p]","")
    for _,ch in ipairs({"，","。","！","？","、","；","：","（","）","　","－","·","‘","’","“","”"}) do str=str:gsub(ch,"") end
    return str
end
function G.hash(str)
    str=norm(str)
    if #str==0 or #str>100 then return nil end
    local a,b=9187,45721
    for i=1,#str do local x=str:byte(i);a=(a*131+x)%16777213;b=(b*137+x+i)%16777199 end
    return a,b
end
local hashes={}
for k,w in ipairs(words) do
    hashes[k]={}
    for _,v in ipairs(w) do local a,b=G.hash(v);hashes[k][#hashes[k]+1]={a,b} end
end
local function match(word,a,b)
    if not integer(a,0,16777215) or not integer(b,0,16777215) then return false end
    for _,h in ipairs(hashes[word]) do if h[1]==a and h[2]==b then return true end end
    return false
end
local function addRound(s)
    s.round=s.round+1;s.turn=(s.round-1)%s.n+1;s.word=s.bag[s.round]
    s.stage="drawing";s.strokes={};s.ink={};s.budget=0;s.correct={};s.attempts={};s.lastGuess={};s.guessed=0
end
function G.new(n,seed,variant)
    assert(integer(n,G.min,G.max),"Draw & Guess seat count")
    seed=tonumber(seed) or 1
    local s={n=n,rng=(floor(seed)%2147483646)+1,round=0,limit=n*((variant==2 and 2) or 1),
        scores={},done=false,history={}}
    for i=1,n do s.scores[i]=0 end
    s.bag=shuffle(s);addRound(s)
    return s
end
local function decode(v)
    if not integer(v,0,16777215) then return end
    local x,y,c=v%256,floor(v/256)%256,floor(v/65536)
    if x>=GW or y>=GH then return end
    return x,y,c
end
function G.pack(x,y,c)
    return floor(x)+256*floor(y)+65536*floor(c)
end
local function ink(s,x,y,col,width)
    local r=width-1
    for dy=-r,r do for dx=-r,r do
        local xx,yy=x+dx,y+dy
        if abs(dx)+abs(dy)<=r and xx>=0 and xx<GW and yy>=0 and yy<GH then
            local i=yy*GW+xx+1
            s.ink[i]=col==#palette and nil or col
            if col==#palette then s.ink[i]=nil end
        end
    end end
end
local function segment(s,p)
    local x,y,x2,y2,c,w=p[1],p[2],p[3],p[4],p[5],p[6]
    local dx,dy=abs(x2-x),-abs(y2-y)
    local sx,sy=x<x2 and 1 or -1,y<y2 and 1 or -1
    local err=dx+dy
    while true do
        ink(s,x,y,c,w)
        if x==x2 and y==y2 then break end
        local e2=2*err
        if e2>=dy then err=err+dy;x=x+sx end
        if e2<=dx then err=err+dx;y=y+sy end
    end
end
local function line(s,p)
    if p.poly then
        local path=p.poly
        for i=2,#path do
            segment(s,{path[i-1][1],path[i-1][2],path[i][1],path[i][2],p.color,p.width})
        end
        if #path==1 then segment(s,{path[1][1],path[1][2],path[1][1],path[1][2],p.color,p.width}) end
    else segment(s,p) end
end
-- One packet supports up to four points, making curved lines possible
-- without streaming mouse-move events to ESO's shared group channel.
function G.packPolyline(points,c,w)
    local count=#points
    if count<1 or count>4 then return end
    local v={}
    for i=1,4 do
        local q=points[math.min(i,count)]
        v[i]=q[1]+32*q[2]
    end
    return v[1]+512*v[2]+262144*(c-1),v[3]+512*v[4]+262144*(w-1)+1048576*(count-1)
end
local function unpackPolyline(a,b)
    if not integer(a,0,16777215) or not integer(b,0,16777215) then return end
    local color=floor(a/262144)+1
    local width=floor(b/262144)%4+1
    local count=floor(b/1048576)+1
    if color>#palette or width>3 or count>4 then return end
    local vals={a%512,floor(a/512)%512,b%512,floor(b/512)%512}
    local pts={}
    for i=1,count do
        local x,y=vals[i]%32,floor(vals[i]/32)
        if x>=GW or y>=GH then return end
        pts[i]={x,y}
    end
    return {poly=pts,color=color,width=width}
end
local function rebuild(s)
    s.ink={}
    for _,p in ipairs(s.strokes) do line(s,p) end
end
local function reveal(s)
    s.history[#s.history+1]={round=s.round,artist=s.turn,word=s.word,correct=s.guessed}
    s.stage="reveal"
    if s.round>=s.limit then
        s.done=true;s.stage="done";s.winners={}
        local best=-1
        for i,v in ipairs(s.scores) do if v>best then best=v;s.winners={i} elseif v==best then s.winners[#s.winners+1]=i end end
    end
end
function G.act(s,seat,action,a,b)
    if not s or s.done or not integer(seat,1,s.n) or not integer(action,1,7) then return false end
    if action==NEXT then
        if s.stage~="reveal" or seat~=s.turn then return false end
        addRound(s);return true
    end
    if s.stage~="drawing" then return false end
    if action==GUESS then
        if seat==s.turn or s.correct[seat] or (s.attempts[seat] or 0)>=MAX_ATTEMPTS or
            not integer(a,0,16777215) or not integer(b,0,16777215) then return false end
        -- Duplicate guesses do not consume a try or network revision.
        local prev=s.lastGuess[seat]
        if prev and prev[1]==a and prev[2]==b then return false end
        s.lastGuess[seat]={a,b};s.attempts[seat]=(s.attempts[seat] or 0)+1
        if match(s.word,a,b) then
            s.guessed=s.guessed+1;s.correct[seat]=true
            s.scores[seat]=s.scores[seat]+max(20,110-s.guessed*10)
            s.scores[s.turn]=s.scores[s.turn]+25
            if s.guessed==s.n-1 then reveal(s) end
        end
        return true
    end
    if seat~=s.turn then return false end
    if action==FINISH then reveal(s);return true end
    if action==POLY then
        if s.budget>=MAX_STROKES then return false end
        local p=unpackPolyline(a,b);if not p then return false end
        s.strokes[#s.strokes+1]=p;s.budget=s.budget+1;line(s,p);return true
    elseif action==DRAW then
        if s.budget>=MAX_STROKES then return false end
        local x,y,c=decode(a);local x2,y2,w=decode(b)
        if x==nil or x2==nil or not integer(c,1,#palette) or not integer(w,1,3) then return false end
        local p={x,y,x2,y2,c,w}
        s.strokes[#s.strokes+1]=p;s.budget=s.budget+1;line(s,p);return true
    elseif action==CLEAR then
        if #s.strokes==0 or s.budget>=MAX_STROKES then return false end
        s.budget=s.budget+1;s.strokes={};s.ink={};return true
    elseif action==UNDO then
        if #s.strokes==0 or s.budget>=MAX_STROKES then return false end
        s.budget=s.budget+1;table.remove(s.strokes);rebuild(s);return true
    end
    return false
end
function G.word(s,lang) return words[s.word][lang==1 and 1 or 2] end
G.rules={
    {"目标与房间","Goal and room","3–12 真人玩家。每轮一名画家，其余玩家猜词；每人轮流画一次或两次。观战者不能猜词。","3–12 human players. One artist draws per turn; the remaining players guess. Everyone draws once or twice. Spectators cannot guess."},
    {"画图","Drawing","画家看到中英词语。选颜色和粗细，在画布按住拖动绘线；网络每笔确认后再画下一笔。可橡皮擦、撤销或清空。每轮最多70次画图操作。","The artist sees a bilingual word. Select color and width, then drag to draw a line; wait for each stroke to sync. Erase, undo or clear. Up to 70 drawing actions per turn."},
    {"猜词与计分","Guessing and scores","输入中文或英文词语；正确的第1名得100分，之后递减10分（至少20分）。画家每有一人猜中得25分。每人每轮最多8次猜测。全部猜中或画家结束后揭晓答案。","Enter a Chinese or English word. First correct guess earns 100, later correct guesses earn 10 fewer (minimum 20); artist earns 25 per correct guess. Eight guesses per player. Reveal when everyone guesses or the artist ends the turn."},
    {"公平与同步","Fair play and sync","画家点击下一轮，最终按积分排名。积分只是游戏内虚拟分数。网络同步有延迟；插件普通界面隐藏答案，但修改客户端可以查看，请与信任的朋友游玩。","The artist starts the next turn; final ranking uses game-only points. Network latency is expected. The normal UI hides the answer, but modified clients can inspect it. Play with trusted friends."}
}
local function seatName(t,i)
    return t.names and t.names[i] or tostring(i)
end
local function px(v,limit)
    if type(v)~="number" then return 0 end
    return max(0,min(limit-1,floor(v*limit)))
end
-- Rotate the logical seat ring so the local player is always at the
-- bottom. A spectator uses seat 1 as the positional anchor only.
local function perimeter(n,anchor)
    local seats={}
    seats[anchor]={x=232,y=397,w=200,h=39,side="bottom"}
    local side=n<=6 and 1 or n<=9 and 2 or 3
    local top=n-1-side*2
    local function seat(k) return (anchor+k-1)%n+1 end
    local function sideY(j)
        if side==1 then return 251 end
        return 177+(j-1)*math.floor(169/(side-1))
    end
    -- Counterclockwise from bottom up the right edge, across top,
    -- down left edge. No dependence on which player is currently drawing.
    for j=1,side do seats[seat(j)]={x=540,y=sideY(side+1-j),w=102,h=43,side="right"} end
    if top>0 then
        local w=math.min(154,math.floor((588-8*(top-1))/top))
        local x=math.floor((664-(top*w+(top-1)*8))/2)
        for j=1,top do seats[seat(side+j)]={x=x+(top-j)*(w+8),y=105,w=w,h=42,side="top"} end
    end
    for j=1,side do seats[seat(side+top+j)]={x=22,y=sideY(j),w=102,h=43,side="left"} end
    return seats,top
end
G.perimeter=perimeter -- UI geometry testing; does not affect game state.
local function shortName(name,width)
    -- Truncate on a UTF-8 boundary, roughly weighting non-ASCII glyphs.
    local out,used={},0
    local limit=math.max(3,math.floor((width-10)/6.7))
    local i=1
    while i<=#name do
        local b=name:byte(i)
        local len=b<128 and 1 or b<224 and 2 or b<240 and 3 or 4
        local weight=len==1 and 1 or 2
        if used+weight>limit then out[#out+1]="…"; break end
        out[#out+1]=name:sub(i,i+len-1);used=used+weight;i=i+len
    end
    return table.concat(out)
end
function G.draw(o,t,u)
    local s=t.s;if not s then return end
    local L,label,button,rect,bevel,area=u.L,u.label,u.button,u.rect,u.bevel,u.area
    local gold,mint,white,muted,dark="E8C98B","8EE2CB","F6F2E8","B6C3CC","202F39"
    local fontS,fontB="ZoFontGameSmall","ZoFontWinH3"
    local mine=t.mySeat
    local artist=mine==s.turn
    local paintable=artist and t.canAct and s.stage=="drawing" and s.budget<MAX_STROKES
    local ui=t.dgUI
    if not ui or ui.round~=s.round then ui={round=s.round,color=1,width=1};t.dgUI=ui end
    local function act(a,b,c)
        ui.start=nil;if t.canAct then t.act(a,b or 0,c or 0) end
    end
    local function redraw() o.dirty=true end
    local seats,top=perimeter(s.n,mine or 1)
    local X,Y,CW,CH=130,153,404,232
    if top==0 then Y,CH=120,265 end
    local cellw,cellh=CW/GW,CH/GH

    -- A shared tabletop wraps the canvas and the surrounding seat ring.
    rect(20,100,624,338,"0D171E",.96,1)
    if u.image then u.image(25,105,614,330,"ddz_felt",nil,.72,2)
    else bevel(25,105,614,330,"203B3B",.95,2) end
    rect(20,100,624,2,"B79A63",.64,3)
    rect(20,436,624,2,"B79A63",.64,3)
    bevel(22,70,620,28,"263A47",1,2)
    label(27,70,103,28,L("第 ","Turn ")..s.round.." / "..s.limit,gold,fontS)
    local hint
    if s.stage~="drawing" or artist then
        hint=L("词语：","Word: ")..G.word(s,1).." / "..G.word(s,2)
    elseif mine and s.correct[mine] then hint=L("猜对了！","Correct!")
    elseif not mine then hint=L("观战 · 轮末揭晓答案","Spectating · reveal at turn end")
    else hint=L("看画猜词！","Guess the drawing!") end
    label(137,70,389,28,hint,(artist or s.stage~="drawing") and gold or white,fontB)
    label(534,70,103,28,L("答对 ","Solved ")..s.guessed.."/"..(s.n-1),mint,fontS)

    -- Small animated accent on a seat newly becoming correct, or the
    -- beginning of a drawing turn. The stable frame remains fully visible.
    local now=u.frameTime and u.frameTime() or nil
    if ui.animRound~=s.round then ui.animRound=s.round;ui.actorAt=now;ui.correctSeen={};ui.correctAt={} end
    for i=1,s.n do
        if s.correct[i] and not ui.correctSeen[i] then ui.correctAt[i]=now;ui.correctSeen[i]=true end
        local p=seats[i]
        local active=i==s.turn
        local correct=s.correct[i]
        local self=i==mine
        local accent=active and gold or correct and mint or self and "AFC9DD" or "657D85"
        local bg=active and "755737" or correct and "27574D" or self and "34576B" or dark
        rect(p.x-2,p.y-2,p.w+4,p.h+4,"0A1117",.9,3)
        if C.CollectionSkin then C.CollectionSkin.procedural(o,u,"drawguess","piece",p.x,p.y,p.w,p.h,bg,1,4,bevel)
        else bevel(p.x,p.y,p.w,p.h,bg,1,4) end
        rect(p.x,p.y,p.w,2,accent,1,5)
        rect(p.x,p.y+p.h-2,p.w,2,accent,.68,5)
        rect(p.x,p.y+2,2,p.h-4,accent,.8,5)
        rect(p.x+p.w-2,p.y+2,2,p.h-4,accent,.8,5)
        local status=active and L("画家","ARTIST") or correct and L("答对","SOLVED") or self and L("你","YOU") or L("猜词","GUESS")
        if self and (active or correct) then status=status..L("·你","·YOU") end
        if not mine and i==1 then status=active and status or correct and status or L("1号席","Seat 1") end
        label(p.x+5,p.y+2,p.w-10,19,shortName(seatName(t,i),p.w),white,fontS)
        label(p.x+3,p.y+20,p.w-6,19,status.."  ·  "..s.scores[i],accent,fontS)
        local stamp=correct and ui.correctAt[i] or active and ui.actorAt
        if now and stamp and now-stamp<.48 and u.motion then
            local glow=rect(p.x+2,p.y+2,p.w-4,p.h-4,accent,0,6)
            if glow and glow.SetAlpha then u.motion(stamp,.48,function(f) glow:SetAlpha(.35*math.sin(math.pi*f)) end) end
        end
    end
    -- Raised framed paper centered on the game table. Its control is created
    -- last, but the exact bounds never overlap any seat or toolbar.
    rect(X-5,Y-6,CW+10,CH+12,"080D12",.98,3)
    bevel(X-4,Y-4,CW+8,CH+8,"8A7251",1,4)
    rect(X,Y,CW,CH,palette[#palette],1,5)
    -- Draw horizontal runs rather than a control for each painted pixel.
    for y=0,GH-1 do
        local x=0
        while x<GW do
            local c=s.ink[y*GW+x+1]
            if c then
                local k=x+1
                while k<GW and s.ink[y*GW+k+1]==c do k=k+1 end
                rect(X+x*cellw,Y+y*cellh,(k-x)*cellw+.2,cellh+.2,palette[c],1,6)
                x=k
            else x=x+1 end
        end
    end
    if paintable then
        if u.rawArea then
            u.rawArea(X,Y,CW,CH,function(x,y)
                ui.start={px(x,GW),px(y,GH)};ui.path={ui.start}
            end,function(x,y)
                local p=ui.start
                if not p then return end
                local last={px(x,GW),px(y,GH)}
                local path=ui.path or {p}
                path[#path+1]=last
                if #path<=2 then act(DRAW,G.pack(p[1],p[2],ui.color),G.pack(last[1],last[2],ui.width))
                else
                    local sampled={}
                    local k=math.min(4,#path)
                    for i=1,k do sampled[i]=path[1+floor((i-1)*(#path-1)/(k-1))] end
                    local a,b=G.packPolyline(sampled,ui.color,ui.width);act(POLY,a,b)
                end
                ui.path=nil
            end,function(x,y)
                local path=ui.path
                if not ui.start or not path then return end
                local xx,yy=px(x,GW),px(y,GH)
                local q=path[#path]
                if (q[1]~=xx or q[2]~=yy) and #path<96 then path[#path+1]={xx,yy} end
            end)
        else
            -- Compatible fallback: select start and endpoint cells. One event per line.
            if ui.start then rect(X+ui.start[1]*cellw,Y+ui.start[2]*cellh,cellw,cellh,"31AEC4",.5,7) end
            for yy=0,GH-1 do for xx=0,GW-1 do
                local x,y=xx,yy
                area(X+x*cellw,Y+y*cellh,cellw,cellh,function()
                    if not ui.start then ui.start={x,y};redraw()
                    else local p=ui.start;act(DRAW,G.pack(p[1],p[2],ui.color),G.pack(x,y,ui.width)) end
                end)
            end end
        end
    end
    -- Tool strip lives below the self seat; the canvas remains unobstructed.
    bevel(23,442,618,119,"263A47",.95,2)
    if s.stage=="drawing" and artist then
        label(29,443,605,20,L("笔刷 · ","Brush · ")..s.budget.." / "..MAX_STROKES,muted,fontS)
        for i=1,#palette do
            local k=i;local x=32+(i-1)*45
            bevel(x,465,40,29,ui.color==i and gold or dark,1,3)
            rect(x+3,468,34,23,palette[i],1,5)
            if i==#palette then label(x,465,40,29,"E","303B43",fontS) end
            if paintable then area(x,465,40,29,function() ui.color=k;ui.start=nil;redraw() end) end
        end
        for i=1,3 do local k=i;button(452+(i-1)*55,465,50,29,tostring(i),paintable and function() ui.width=k;redraw() end or nil,ui.width==i) end
        button(32,501,175,31,L("撤销","Undo"),paintable and #s.strokes>0 and function() act(UNDO) end or nil)
        button(215,501,174,31,L("清空画布","Clear"),paintable and #s.strokes>0 and function() act(CLEAR) end or nil)
        button(397,501,235,31,L("结束并揭晓","Reveal"),t.canAct and function() act(FINISH) end or nil,true)
        label(29,535,606,23,u.rawArea and L("拖动鼠标画线，每笔确认后再绘制。请勿直接写出答案。","Drag to draw. Wait for each stroke to sync. Do not write the answer.") or
            L("点选起点，再点终点画线。请勿直接写出答案。","Click start, then end. Do not write the answer."),muted,fontS)
    elseif s.stage=="drawing" and mine and not s.correct[mine] then
        local left=MAX_ATTEMPTS-(s.attempts[mine] or 0)
        label(29,446,606,27,L("剩余猜测：","Guesses left: ")..left..L("  ·  中文 / English","  ·  English / 中文"),gold,fontB)
        if left>0 and t.canAct and u.edit then
            local initial=ui.guess or ""
            local function submit(txt)
                if type(txt)~="string" then return end
                ui.guess=txt
                local a,b=G.hash(txt)
                if a and not (s.lastGuess[mine] and s.lastGuess[mine][1]==a and s.lastGuess[mine][2]==b) then ui.guess="";act(GUESS,a,b) end
            end
            u.edit(32,478,454,40,initial,submit)
            label(495,478,136,40,L("回车提交","Enter to submit"),mint,fontS)
        elseif left>0 and t.canAct then
            label(32,478,600,40,L("当前版本缺少文字输入控件，请更新插件。","Text entry missing in this build; update the add-on."),muted,fontS)
        end
        label(29,525,606,27,left>0 and L("猜错不会公布答案，游戏仅发送猜词校验值。","Wrong guesses do not reveal the answer; only a hash is sent.") or L("本轮机会用完，等待揭晓。","No guesses left; wait for reveal."),muted,fontS)
    elseif s.stage=="drawing" then
        label(29,455,606,78,mine and L("答对啦！欣赏画作，等待其他玩家。","Correct! Enjoy the drawing and wait for others.") or L("观战席 · 不能猜词，轮末揭晓答案。","Spectator seat · Guessing is disabled; answer revealed at turn end."),mint,fontB)
    else
        label(29,447,606,34,L("答案：","Answer: ")..G.word(s,1).." / "..G.word(s,2),gold,fontB)
        if s.done then
            local names={}
            for _,i in ipairs(s.winners or {}) do names[#names+1]=seatName(t,i) end
            label(29,488,606,60,L("最高分：","Winner(s): ")..table.concat(names,", "),mint,fontB)
        else
            button(211,488,242,39,L("下一位画家","Next artist"),artist and t.canAct and function() act(NEXT) end or nil,true)
            if not artist then label(29,531,606,24,L("等待画家确认下一轮","Waiting for artist to continue"),muted,fontS) end
        end
    end
end
