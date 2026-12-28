-- White = positive pieces, Black = negative. Row 1 is rank 8.
local C=CZMiniGames
local B=C.Board
local H={}
C.Chess=H
local abs, floor, rand=math.abs, math.floor, math.random
local function sq(x,y) if x>=1 and x<=8 and y>=1 and y<=8 then return (y-1)*8+x end end
local function xy(i) return (i-1)%8+1,floor((i-1)/8)+1 end
local function color(p) return p and (p>0 and 1 or 2) end
H.color=color
local function sign(c) return c==1 and 1 or -1 end
local directions={{1,0},{0,1},{-1,0},{0,-1},{1,1},{1,-1},{-1,1},{-1,-1}}
local leaps={{2,1},{1,2},{-2,1},{-1,2},{2,-1},{1,-2},{-2,-1},{-1,-2}}
local function attacked(b,i,by)
    local x,y=xy(i)
    local d=sign(by)
    if b[sq(x-1,y+d)]==d or b[sq(x+1,y+d)]==d then return true end
    for _,v in ipairs(leaps) do if b[sq(x+v[1],y+v[2])]==2*d then return true end end
    for dir,v in ipairs(directions) do
        local a,z=x+v[1],y+v[2]
        local n=sq(a,z)
        local near=true
        while n do
            if b[n] then
                local p=b[n]*d
                if p==5 or (p==6 and near) or (dir<=4 and p==4) or (dir>4 and p==3) then return true end
                break
            end
            a,z=a+v[1],z+v[2]
            n=sq(a,z)
            near=false
        end
    end
    return false
end
function H.check(s,c)
    local king=sign(c)*6
    for i=1,64 do if s.b[i]==king then return attacked(s.b,i,3-c) end end
    return true
end
local function pseudo(s)
    local b,c,m=s.b,s.turn,{}
    local d=sign(c)
    local function add(i,j,p)
        if j and color(b[j])~=c and abs(b[j] or 0)~=6 then
            m[#m+1]={i,j,p or 0}
            return not b[j]
        end
    end
    local function pawn(i,j)
        if j<=8 or j>=57 then
            for p=5,2,-1 do add(i,j,p) end
        else add(i,j) end
    end
    for i=1,64 do
        if color(b[i])==c then
            local x,y=xy(i)
            local p=abs(b[i])
            if p==1 then
                local j=sq(x,y-d)
                if j and not b[j] then
                    pawn(i,j)
                    if (y==7 and c==1 or y==2 and c==2) and not b[j-8*d] then add(i,j-8*d) end
                end
                for dx=-1,1,2 do
                    j=sq(x+dx,y-d)
                    if j and (color(b[j])==3-c or (j==s.ep and b[j+8*d]==-d)) then pawn(i,j) end
                end
            elseif p==2 then
                for _,v in ipairs(leaps) do add(i,sq(x+v[1],y+v[2])) end
            elseif p==6 then
                for _,v in ipairs(directions) do add(i,sq(x+v[1],y+v[2])) end
                if i==(c==1 and 61 or 5) and not attacked(b,i,3-c) then
                    for z=-1,1,2 do
                        local rook=i+(z==1 and 3 or -4)
                        if s.castle[rook] and b[rook]==4*d and not b[i+z] and not b[i+2*z]
                            and (z==1 or not b[i-3]) and not attacked(b,i+z,3-c) then
                            add(i,i+2*z)
                        end
                    end
                end
            else
                for dir,v in ipairs(directions) do
                    if p==5 or (dir<=4 and p==4) or (dir>4 and p==3) then
                        local a,z=x+v[1],y+v[2]
                        while add(i,sq(a,z)) do a,z=a+v[1],z+v[2] end
                    end
                end
            end
        end
    end
    return m
end
-- Only clone the board and castling rights for hypothetical positions.
function H.step(s,m)
    local i,j,pr=m[1],m[2],m[3]
    local b,r={},{}
    for n,p in pairs(s.b) do b[n]=p end
    for n,v in pairs(s.castle) do r[n]=v end
    local d=sign(s.turn)
    local p=abs(b[i])
    local t={k=2,w=8,h=8,b=b,castle=r,turn=3-s.turn,last=j,from=i,ply=s.ply+1,
             half=(p==1 or b[j]) and 0 or s.half+1}
    r[i],r[j]=nil,nil
    if p==6 then
        local start=d==1 and 57 or 1
        r[start],r[start+7]=nil,nil
        if abs(j-i)==2 then
            local z=j>i and 1 or -1
            local rook=i+(z==1 and 3 or -4)
            b[i+z],b[rook]=b[rook],nil
        end
    elseif p==1 then
        if j==s.ep then b[j+8*d]=nil end
        if abs(j-i)==16 then t.ep=(i+j)/2 end
    end
    b[j],b[i]=pr>0 and pr*d or b[i],nil
    return t
end
function H.moves(s)
    local res={}
    for _,m in ipairs(pseudo(s)) do
        local t=H.step(s,m)
        if not H.check(t,s.turn) then res[#res+1]=m end
    end
    return res
end
local function key(s,legal)
    local a={}
    for i=1,64 do a[i]=string.char((s.b[i] or 0)+71) end
    a[65]=tostring(s.turn)
    for _,i in ipairs({1,8,57,64}) do a[#a+1]=s.castle[i] and "y" or "n" end
    if s.ep then
        for _,m in ipairs(legal) do
            if m[2]==s.ep and abs(s.b[m[1]])==1 then a[#a+1]=string.char(s.ep) break end
        end
    end
    return table.concat(a)
end
function H.new()
    local b={}
    for i,p in ipairs({4,2,3,5,6,3,2,4}) do b[i],b[i+8],b[i+48],b[i+56]=-p,-1,1,p end
    local s={k=2,w=8,h=8,b=b,turn=1,last=0,ply=0,half=0,castle={[1]=true,[8]=true,[57]=true,[64]=true}}
    s.rep={[key(s,{})]=1}
    return s
end
local function bare(s)
    local bishops,knights,square=0,0,nil
    for i,p in pairs(s.b) do
        if abs(p)==2 then knights=knights+1
        elseif abs(p)==3 then
            local x,y=xy(i)
            if square and square~=(x+y)%2 then return false end
            square=(x+y)%2
            bishops=bishops+1
        elseif abs(p)~=6 then return false end
    end
    return bishops+knights<=1 or knights==0
end
function H.play(s,i,j,pr)
    for _,m in ipairs(H.moves(s)) do
        if m[1]==i and m[2]==j and m[3]==pr then
            local t=H.step(s,m)
            local legal=H.moves(t)
            t.check=H.check(t,t.turn)
            t.rep={}
            if t.half>0 then for a,n in pairs(s.rep or {}) do t.rep[a]=n end end
            local k=key(t,legal)
            t.rep[k]=(t.rep[k] or 0)+1
            if #legal==0 then t.result,t.reason=t.check and s.turn or 0,t.check and "mate" or "stalemate"
            elseif bare(t) then t.result,t.reason=0,"material"
            elseif t.rep[k]>=3 then t.result,t.reason=0,"repeat3"
            elseif t.half>=100 then t.result,t.reason=0,"fifty" end
            return t
        end
    end
end
local values={100,315,335,500,920,0}
local function evaluate(s,c)
    local score=0
    for i,p in pairs(s.b) do
        local x,y=xy(i)
        local kind=abs(p)
        local central=kind<=3 and (8-abs(x-4.5)-abs(y-4.5))*3 or 0
        local advance=kind==1 and (p>0 and 7-y or y-2)*6 or 0
        score=score+(values[kind]+central+advance)*(color(p)==c and 1 or -1)
    end
    return score
end
function H.ai(s,level,moves)
    local best,high=nil,-math.huge
    for _,m in ipairs(moves) do
        local t=H.step(s,m)
        local v=evaluate(t,s.turn)
        if level>=3 then
            local replies=H.moves(t)
            if #replies==0 then v=H.check(t,t.turn) and 99999 or 0
            else
                v=math.huge
                for _,r in ipairs(replies) do
                    v=math.min(v,evaluate(H.step(t,r),s.turn))
                    if v+4<high then break end
                end
                if H.check(t,t.turn) then v=v+2 end
            end
        end
        v=v+rand()*1.5
        if v>high then high,best=v,m end
    end
    return best
end
