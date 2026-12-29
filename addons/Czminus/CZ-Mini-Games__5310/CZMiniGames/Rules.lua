-- CZ Mini Games • @CZminus.  Coordinates are row-major, starting at 1.
CZMiniGames = { name="CZMiniGames", version="1.2.4",
    names={{"五子棋","Gomoku"},{"国际象棋","Chess"},{"井字棋","Tic-tac-toe"},
           {"黑白棋","Reversi"},{"石头剪刀布","Rock Paper Scissors"},{"四子棋","Connect Four"},{"海战棋","Sea Battle"}},
    times={0,30,60,300}, firstChoices={1,2,3,4}, best={1,3,5} }
local C=CZMiniGames
function C.deepCopy(v)
    if type(v)~="table" then return v end
    local t={} for k,x in pairs(v) do t[k]=C.deepCopy(x) end return t
end
local B={}
C.Board=B
local floor,abs,rand=math.floor,math.abs,math.random
local dirs={{0,1},{1,0},{1,1},{1,-1},{0,-1},{-1,0},{-1,-1},{-1,1}}
local function at(s,x,y)
    if x>=1 and x<=s.w and y>=1 and y<=s.h then return (y-1)*s.w+x end
end
local function xy(s,i) return 1+(i-1)%s.w,1+floor((i-1)/s.w) end
B.at,B.xy=at,xy
function B.new(k)
    if k==2 then return C.Chess.new() end
    local w=({15,8,3,8,0,7,6})[k]
    local s={k=k,w=w,h=k==6 and 6 or w,b={},turn=1,ply=0,last=0}
    if k==4 then s.b[28],s.b[37],s.b[29],s.b[36]=2,2,1,1 end
    return s
end
function B.copy(s)
    local t={}
    for k,v in pairs(s) do
        if type(v)=="table" then
            t[k]={}
            for a,b in pairs(v) do t[k][a]=b end
        else t[k]=v end
    end
    return t
end
local function flips(s,i,p)
    if s.b[i] then return {} end
    local x,y=xy(s,i)
    local all={}
    for _,d in ipairs(dirs) do
        local a,b=x+d[1],y+d[2]
        local j=at(s,a,b)
        local path={}
        while j and s.b[j]==3-p do
            path[#path+1]=j
            a,b=a+d[1],b+d[2]
            j=at(s,a,b)
        end
        if j and s.b[j]==p then
            for _,n in ipairs(path) do all[#all+1]=n end
        end
    end
    return all
end
local function line(s,i,p,n)
    local dx,dy=dirs[n][1],dirs[n][2]
    local x,y=xy(s,i)
    local count,open=1,0
    for side=-1,1,2 do
        local j=at(s,x+side*dx,y+side*dy)
        local k=1
        while j and s.b[j]==p do
            count=count+1
            k=k+1
            j=at(s,x+side*dx*k,y+side*dy*k)
        end
        if j and not s.b[j] then open=open+1 end
    end
    return count,open
end
function B.score(s)
    local a,b=0,0
    for _,v in pairs(s.b) do
        if v==1 then a=a+1 elseif v==2 then b=b+1 end
    end
    return a,b
end
function B.moves(s)
    if s.result or s.k==5 then return {} end
    if s.k==2 then return C.Chess.moves(s) end
    local r={}
    for i=1,s.w*s.h do
        if not s.b[i] and (s.k~=4 or #flips(s,i,s.turn)>0)
            and (s.k~=6 or i>s.w*(s.h-1) or s.b[i+s.w]) then
            r[#r+1]={i,0,0}
        end
    end
    return r
end
function B.drop(s,i)
    if i<1 or i>s.w*s.h then return end
    if s.k~=6 then return i end
    local x=1+(i-1)%s.w
    for y=s.h,1,-1 do local j=at(s,x,y) if not s.b[j] then return j end end
end
-- Each accepted move produces a new position. Previous positions remain immutable for undo.
function B.play(s,i,j,prom)
    if s.result or s.k==5 then return end
    if s.k==2 then return C.Chess.play(s,i,j,prom or 0) end
    if not i or i<1 or i>s.w*s.h or i~=floor(i) or s.b[i] or B.drop(s,i)~=i then return end
    local p=s.turn
    local t=B.copy(s)
    t.b[i],t.turn,t.ply,t.last,t.passed=p,3-p,s.ply+1,i,nil
    if s.k==4 then
        local f=flips(s,i,p)
        if #f==0 then return end
        for _,n in ipairs(f) do t.b[n]=p end
        if #B.moves(t)==0 then
            t.passed=t.turn
            t.turn=p
            if #B.moves(t)==0 then
                local a,b=B.score(t)
                t.result=a==b and 0 or (a>b and 1 or 2)
                t.reason="count"
            end
        end
    else
        local goal=s.k==1 and 5 or (s.k==3 and 3 or 4)
        for d=1,4 do
            if line(t,i,p,d)>=goal then
                t.result,t.reason=p,"line"
                local dx,dy=dirs[d][1],dirs[d][2]
                t.win={}
                local x,y=xy(t,i)
                for side=-1,1,2 do
                    local k=0
                    while true do
                        local j2=at(t,x+dx*k*side,y+dy*k*side)
                        if not j2 or t.b[j2]~=p then break end
                        t.win[j2]=true
                        k=k+1
                    end
                end
                break
            end
        end
        if not t.result and t.ply==s.w*s.h then t.result,t.reason=0,"full" end
    end
    return t
end
local function ttt(s,memo)
    if s.result then return s.result==0 and 0 or -(10-s.ply) end
    local key=0
    for i=1,9 do key=key*3+(s.b[i] or 0) end
    if memo[key] then return memo[key] end
    local best=-99
    for _,m in ipairs(B.moves(s)) do best=math.max(best,-ttt(B.play(s,m[1]),memo)) end
    memo[key]=best
    return best
end
local function lineEval(s,i,p)
    local val=0
    local goal=s.k==1 and 5 or (s.k==3 and 3 or 4)
    for d=1,4 do
        local n,open=line(s,i,p,d)
        if n>=goal then return 1000000 end
        if open>0 then val=val+(open==2 and 3 or 1)*12^(n-1) end
    end
    return val
end
function B.ai(s,level)
    local moves=B.moves(s)
    if #moves==0 then return end
    if level==1 then return moves[rand(#moves)] end
    if s.k==2 then return C.Chess.ai(s,level,moves) end
    local best,value=nil,-math.huge
    local memo={}
    for _,m in ipairs(moves) do
        local i=m[1]
        local x,y=xy(s,i)
        local v=0
        if s.k==3 and level==3 then v=-ttt(B.play(s,i),memo)
        elseif s.k==4 then
            v=#flips(s,i,s.turn)
            if level==3 then
                if (x==1 or x==8) and (y==1 or y==8) then v=v+80
                elseif x==1 or x==8 or y==1 or y==8 then v=v+6
                elseif (x==2 or x==7) and (y==2 or y==7) then v=v-22 end
                local ns=B.play(s,i)
                if ns.result then v=ns.result==s.turn and 150 or (ns.result==0 and 0 or -150)
                elseif ns.turn==s.turn then v=v+15 else v=v-#B.moves(ns)*1.2 end
            end
        else
            v=lineEval(s,i,s.turn)+lineEval(s,i,3-s.turn)*(level==3 and 0.96 or 0.55)
            v=v-0.5*(abs(x-(s.w+1)/2)+abs(y-(s.h+1)/2))
            if level==3 and s.k==6 and i>s.w and v<900000 then
                local t=B.play(s,i)
                if lineEval(t,i-s.w,t.turn)>=1000000 then v=v-20000 end
            end
        end
        v=v+rand()*0.06
        if v>value then value,best=v,m end
    end
    return best
end
-- Rock beats scissors, scissors beat paper, paper beats rock.
function C.duel(a,b)
    if a==b then return 0 end
    return (a-b)%3==2 and 1 or 2
end
