-- TCS1. One 599-character QR, alphanumeric, error correction M.
-- Two 16-bit integrity sums detect copy mistakes. No name or platform IDs.
local T = TamrielChronicleSync
local alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ*+-./"
local function digit(n) return alphabet:sub(n+1,n+1) end
local function pack(n)
    return digit(math.floor(n/1681)) .. digit(math.floor(n/41)%41) .. digit(n%41)
end
local function check(data)
    local a,b=1,0
    for i=1,#data do
        a=(a+string.byte(data,i))%65521
        b=(b+a)%65521
    end
    return pack(a)..pack(b)
end
T.Pack,T.Check,T.Digit=pack,check,digit
local function stamp()
    local ids={}
    for i,id in ipairs(T.catalog) do ids[i]=tostring(id) end
    return check(table.concat(ids,","))
end
local catalogStamp=stamp()
function T.Export(s)
    if not s or not s.done or not s.complete then
        return nil,"Abschlussliste unvollständig. Bitte neu prüfen."
    end
    if #s.confirmed==0 then return nil,"Keine doppelt bestätigten Abschlüsse." end
    local words,n,count={},0,0
    for i=1,3072 do
        local id=T.catalog[i]
        n=n*2
        if id and s.status[id]=="confirmed" then
            n=n+1
            count=count+1
        end
        if i%16==0 then words[#words+1]=pack(n) n=0 end
    end
    if count~=#s.confirmed or #T.catalog~=3068 then return nil,"Katalogfehler. Bitte neu prüfen." end
    local payload="TCS1-"..catalogStamp.."-"..string.format("%04d",count).."-"..table.concat(words)
    return payload..check(payload)
end

-- Dark rectangles in MODULE coordinates. A run can extend down through
-- adjacent rows. Every dark module belongs to exactly one rectangle.
function T.Rectangles(matrix)
    assert(#matrix==77)
    local rects,previous={},{}
    for y=1,77 do
        local x,row=1,{}
        while x<=77 do
            if matrix[x][y]>0 then
                local first=x
                repeat x=x+1 until x>77 or matrix[x][y]<=0
                local r=previous[first]
                if r and r.w==x-first then
                    r.h=r.h+1
                else
                    r={x=first-1,y=y-1,w=x-first,h=1}
                    rects[#rects+1]=r
                end
                row[first]=r
            else
                x=x+1
            end
        end
        previous=row
    end
    return rects
end

-- Renderer A. Anchor and dimensions use the same parent space. No surface
-- insets, no negative margins and no dependency on the current window size.
-- Reuse opaque, solid textures across exports. Work in small batches.
function T.PaintTiles(pool, sheet, rects, first, limit)
    local last=math.min(first+limit-1,math.max(#rects,#pool))
    for i=first,last do
        local r,t=rects[i],pool[i]
        if r then
            if not t then
                t=WINDOW_MANAGER:CreateControl(nil,sheet,CT_TEXTURE)
                t:SetDrawLayer(DL_OVERLAY)
                t:SetMouseEnabled(false)
                t:SetPixelRoundingEnabled(true)
                t:SetColor(0,0,0,1)
                pool[i]=t
            else
                t:ClearAnchors()
            end
            t:SetAnchor(TOPLEFT,sheet,TOPLEFT,24+r.x*6,24+r.y*6)
            t:SetDimensions(r.w*6,r.h*6)
            t:SetHidden(false)
        elseif t then
            t:SetHidden(true)
        end
    end
    return last>=math.max(#rects,#pool),last+1
end

-- Renderer B runs only on an unscaled window. Derive the surface offsets
-- from the same integer edge length used for the white texture and composite.
function T.PaintLarge(board,rects,step)
    local side=85*step
    board:ClearAllSurfaces()
    for i,r in ipairs(rects) do
        local l,t=(r.x+4)*step,(r.y+4)*step
        local right,bottom=l+r.w*step-side,t+r.h*step-side
        board:AddSurface(l,right,t,bottom)
        board:SetInsets(i,l,right,t,bottom)
        board:SetColor(i,0,0,0,1)
    end
end
