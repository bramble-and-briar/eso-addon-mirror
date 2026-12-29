-- Original gameplay-independent filter logic. No combat actions or prediction
-- from restricted events. Evidence is limited to the same public ability ID.
CZDangerAlert = {name="CZDangerAlert",version="1.0.6"}
local A=CZDangerAlert
A.ranks={"mob","elite","boss","unknown"}
A.kinds={"light","heavy","skill","unknown"}
A.defaults={enabled=true,onlyDebuff=false,onlyCC=true,learn=true,impact=false,
    size=180,duration=810,cooldown=650,opacity=100,x=0,y=-130,language="auto",
    positionMode="head",headHeight=300,mountExtra=110,headX=0,headY=0,headFallback=true,
    nativeHeavy=false,outside=false,learned={},learnApi=0}
for _,rank in ipairs(A.ranks) do
    for _,kind in ipairs(A.kinds) do A.defaults[rank.."_"..kind]=true end
end
function A.allowed(s,rank,kind,evidence)
    if not s.enabled or not s[rank.."_"..kind] then return false end
    -- CC is a subfilter of the debuff filter, not a separate AND toggle.
    if s.onlyDebuff then
        if s.onlyCC then return evidence==3 end
        return evidence>=2
    end
    return true
end
function A.evidence(s,id)
    return tonumber(s.learned[tostring(id)]) or 0
end
function A.record(s,id,level)
    if not s.learn or type(id)~="number" or id<=0 or level<1 or level>3 then return end
    local key=tostring(id)
    if A.evidence(s,id)>=level then return end
    if s.learned[key]==nil then
        local count=0
        for _ in pairs(s.learned) do count=count+1 end
        if count>=1024 then
            -- Bounded, deterministic policy; keep stronger evidence preferentially.
            local drop,weak
            for k,v in pairs(s.learned) do
                if not weak or v<weak or (v==weak and tonumber(k)<tonumber(drop)) then drop,weak=k,v end
            end
            if weak and weak>level then return end
            if drop then s.learned[drop]=nil end
        end
    end
    s.learned[key]=level
end
local keys={
    {0,1.0,1,0.99,0.94,1.0,0,0.84,0.7},
    {0.037,1.0,1,0.99,0.94,1.0,0,0.84,0.7},
    {0.074,1.03,1,0.99,0.97,1.17,0.53,0.98,0.8},
    {0.15,1.09,1,0.97,1,1.46,0.63,1.23,0.91},
    {0.26,1.15,1,0.96,1,1.94,0.66,1.58,1},
    {0.33,1.18,1,0.88,0.98,2.15,0.57,1.74,0.73},
    {0.44,1.23,1,0.76,0.92,2.43,0.28,1.95,0.31},
    {0.52,1.23,1,0.52,0.86,2.57,0,2.04,0},
    {0.63,1.22,1,0.3,0.72,2.6,0,2.1,0},
    {0.74,1.21,0.94,0.08,0.48,2.6,0,2.2,0},
    {0.85,1.21,0.65,0,0.27,2.6,0,2.2,0},
    {0.92,1.21,0.34,0,0.1,2.6,0,2.2,0},
    {0.975,1.21,0.1,0,0.02,2.6,0,2.2,0},
    {1,1.21,0,0,0,2.6,0,2.2,0},
}
-- Normalize to the user's configured duration, then interpolate continuously
-- rather than stepping at the reference GIF's lower frame rate.
function A.motion(t,duration)
    if t<0 or t>=duration then return nil end
    local p=t/duration
    for i=1,#keys-1 do
        local a,b=keys[i],keys[i+1]
        if p<=b[1] then
            local f=(p-a[1])/(b[1]-a[1])
            local function v(k) return a[k]+(b[k]-a[k])*f end
            local scale,alpha=v(2),v(3)
            return {scale=scale,alpha=alpha,flareAlpha=v(4)*alpha,
                glowScale=scale*1.08,glowAlpha=v(5),echoScale=v(6),echoAlpha=v(7),
                hazeScale=v(8),hazeAlpha=v(9)}
        end
    end
end
