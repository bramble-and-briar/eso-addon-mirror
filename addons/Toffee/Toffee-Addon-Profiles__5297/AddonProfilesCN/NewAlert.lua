-- A login hint only. Closing it never consumes pending assignments.
local A=AddonProfilesCN
local T,W=A.T,A.widgets
local C=W.C
local width,lifetime=412,10000
local ns=A.name.."NewAlert"
local shown=false

local function busy()
    return IsUnitInCombat("player") or A.sharingOpen() or not A.canQuickSwitch()
        or (A.panel.win and not A.panel.win:IsControlHidden())
end

function A.dismissNewAlert()
    local b=A.newAlert
    if not b or b:IsHidden() then return end
    b:SetHidden(true)
    if EVENT_PLAYER_DEACTIVATED then EVENT_MANAGER:UnregisterForEvent(ns,EVENT_PLAYER_DEACTIVATED) end
    if EVENT_PLAYER_COMBAT_STATE then EVENT_MANAGER:UnregisterForEvent(ns,EVENT_PLAYER_COMBAT_STATE) end
end

local function review()
    A.dismissNewAlert()
    if not busy() then A.openNew() end
end

local function update(b)
    if busy() then A.dismissNewAlert() return end
    if not b.started then return end
    local left=lifetime-(GetFrameTimeMilliseconds()-b.started)
    if left<=0 then A.dismissNewAlert() return end
    b.timer:SetWidth(math.max(1,math.floor((width-2)*left/lifetime)))
end

function A.showNewAlert(rows)
    if shown or not rows or #rows==0 then return end
    shown=true
    if busy() then return end
    local count=math.min(3,#rows)
    local height=94+count*28
    local x,y=22,68
    local screen=GuiRoot:GetWidth()
    -- On narrow HUDs put this card immediately below the zone reminder.
    if A.zoneBanner and not A.zoneBanner:IsControlHidden()
        and (screen-A.zoneBanner:GetWidth())/2<width+x+12 then
        y=74+A.zoneBanner:GetHeight()+12
    end
    local b=WINDOW_MANAGER:CreateTopLevelWindow("AddonProfilesCNNewAlert")
    A.newAlert=b
    b:SetHidden(true)
    b:SetDimensions(width,height)
    b:SetScale(math.min(1,(screen-2*x)/width,(GuiRoot:GetHeight()-y-12)/height))
    b:SetAnchor(TOPRIGHT,GuiRoot,TOPRIGHT,-x,y)
    b:SetDrawTier(DT_HIGH)
    b:SetMouseEnabled(false)
    W.box(b,0,0,width,height,C.side,C.line)
    W.box(b,1,1,width-2,2,C.gold,nil,4)
    b.title=W.label(b,16,9,width-75,26,T("插件分类  ·  发现 "..#rows.." 个新插件",
        "Addon Profiles  ·  "..#rows..(#rows==1 and " new add-on" or " new add-ons")),C.gold,"ZoFontGameBold")
    b.dismiss=W.btn(b,width-44,8,32,27,"X",A.dismissNewAlert)
    b.dismiss.txt:SetDrawLayer(DL_OVERLAY)
    b.dismiss.txt:SetDrawLevel(10)
    for i=1,count do
        local e=rows[i]
        local group=A.classify(e)
        local rowY=42+(i-1)*28
        W.box(b,10,rowY,width-20,27,i%2==1 and C.row or C.alt)
        W.label(b,18,rowY,268,27,e.title,C.text)
        W.label(b,292,rowY,102,27,A.groups[group],C[group],"ZoFontGame",TEXT_ALIGN_RIGHT)
    end
    b.review=W.btn(b,12,height-44,176,32,"",review)
    W.style(b.review,T("查看并分配配置","Review & assign"),C.dark,C.teal,C.teal)
    if #rows>count then
        W.label(b,196,height-44,70,32,"+"..(#rows-count),C.gold,"ZoFontGameBold",TEXT_ALIGN_CENTER)
    end
    W.label(b,268,height-44,126,32,"/apcn new",C.muted,"ZoFontGame",TEXT_ALIGN_RIGHT)
    b.timer=W.box(b,1,height-3,width-2,2,C.teal,nil,4)
    b.started=GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()
    b:SetHandler("OnUpdate",update)
    if EVENT_PLAYER_DEACTIVATED then EVENT_MANAGER:RegisterForEvent(ns,EVENT_PLAYER_DEACTIVATED,A.dismissNewAlert) end
    if EVENT_PLAYER_COMBAT_STATE then
        EVENT_MANAGER:RegisterForEvent(ns,EVENT_PLAYER_COMBAT_STATE,function(_,fighting)
            if fighting then A.dismissNewAlert() end
        end)
    end
    b:SetHidden(false)
    if not b.started then zo_callLater(A.dismissNewAlert,lifetime) end
end
