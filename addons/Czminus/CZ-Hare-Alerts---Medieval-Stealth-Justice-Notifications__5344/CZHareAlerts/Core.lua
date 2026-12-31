CZHareAlerts={name="CZHareAlerts",version="1.0.8"}
local A=CZHareAlerts
local EM=EVENT_MANAGER
local N=A.name
local function clamp(v,lo,hi)return math.max(lo,math.min(hi,v))end
function A.language()
    local l=A.sv and A.sv.language or "auto"
    if l=="auto" then l=GetCVar("language.2"):lower():match("^zh") and "zh" or "en" end
    return l=="zh" and "zh" or "en"
end
function A.tr(en,zh)return A.language()=="zh" and zh or en end
local defaults={language="auto",justiceEnabled=true,justiceAllCombat=false,justiceScale=80,justiceTop=100,justiceText=false,animationCadence="original"}
local function loaded(_,name)
    if name~=N then return end
    EM:UnregisterForEvent(N,EVENT_ADD_ON_LOADED)
    A.sv=ZO_SavedVars:NewAccountWide("CZHareAlerts_Saved",1,nil,defaults)
    A.sv.justiceScale=clamp(tonumber(A.sv.justiceScale) or 80,60,160)
    A.sv.justiceTop=clamp(tonumber(A.sv.justiceTop) or 100,0,600)
    if A.sv.animationCadence~="smooth" then A.sv.animationCadence="original" end
    A.Justice.init()
    A.initSettings(defaults)
    SLASH_COMMANDS["/czhare"]=function(arg)
        arg=string.lower(arg or "")
        if arg=="status" then A.Justice.status()
        elseif arg=="off" then A.sv.justiceEnabled=false;A.Justice.previewStart=nil;A.Justice.refresh()
        elseif arg=="on" then A.sv.justiceEnabled=true;A.Justice.refresh()
        else A.Justice.preview() end
    end
end
EM:RegisterForEvent(N,EVENT_ADD_ON_LOADED,loaded)
