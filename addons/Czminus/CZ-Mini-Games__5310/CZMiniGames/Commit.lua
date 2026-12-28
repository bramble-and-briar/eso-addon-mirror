-- One-block SHA-256 for short, fixed-width RPS commitments. Only the first 96 bits
-- travel on the wire. Native ESO PRNG and modifiable clients are not trusted server authority.
local C=CZMiniGames
local K={
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2}
local mod=4294967296
local band,bxor,floor=BitAnd,BitXor,math.floor
local function r(x,n) return floor(x/2^n)+(x%2^n)*2^(32-n) end
local function mix(x,y,z) return bxor(bxor(x,y),z) end
local function hash(msg)
    local n=#msg
    if n>55 then return end
    msg=msg..string.char(128)..string.rep(string.char(0),61-n)..string.char(floor(n/32),n*8%256)
    local w={}
    for i=1,16 do
        local j=i*4-3
        w[i]=msg:byte(j)*16777216+msg:byte(j+1)*65536+msg:byte(j+2)*256+msg:byte(j+3)
    end
    for i=17,64 do
        local x,y=w[i-15],w[i-2]
        w[i]=(w[i-16]+mix(r(x,7),r(x,18),floor(x/8))+w[i-7]+mix(r(y,17),r(y,19),floor(y/1024)))%mod
    end
    local a,b,c,d,e,f,g,h=0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19
    for i=1,64 do
        local t=h+mix(r(e,6),r(e,11),r(e,25))+bxor(band(e,f),band(4294967295-e,g))+K[i]+w[i]
        local u=mix(r(a,2),r(a,13),r(a,22))+mix(band(a,b),band(a,c),band(b,c))
        h,g,f,e,d,c,b,a=g,f,e,(d+t)%mod,c,b,a,(t+u)%mod
    end
    local x,y,z=(a+0x6a09e667)%mod,(b+0xbb67ae85)%mod,(c+0x3c6ef372)%mod
    return {floor(x/256),x%256*65536+floor(y/65536),y%65536*256+floor(z/16777216),z%16777216}
end
C.hash96=hash
function C.random24() return math.random(0,4095)*4096+math.random(0,4095) end
function C.seal(hand)
    local v=C.random24()
    return {C.random24(),C.random24(),C.random24(),v%5592405*3+hand-1}
end
function C.commit(sid,rev,round,seat,t)
    return hash(string.format("CZ1%06x%04x%04x%d%06x%06x%06x%06x",sid,rev,round,seat,t[1],t[2],t[3],t[4]))
end
function C.verify(sid,rev,round,seat,t,digest)
    if not t or #t~=4 or not digest or #digest~=4 then return end
    local got=C.commit(sid,rev,round,seat,t)
    for i=1,4 do if got[i]~=digest[i] then return end end
    return t[4]%3+1
end
