-- Original medieval hare indicators, mapped exclusively to public ESO status.
-- No NPC AI, route, distance, hidden targets, or pursuit prediction.
local A=CZHareAlerts
local J={}
A.Justice=J
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local N=A.name.."Justice"
local ART=A.name.."/Textures/hare_"
local states={
    trespass={"trespass","Restricted area","擅闯区域"},
    suspicious={"suspicious","Nearly detected","即将被发现"},
    detected={"detected","Detected","已被发现"},
    bounty={"bounty","Bounty increased","赏金增加"},
    arrest={"wanted","Guard arrest","守卫逮捕"},
    wanted={"wanted","Kill on sight","格杀勿论"},
    combat={"combat","In combat","战斗中"},
}
local previewOrder={"trespass","suspicious","detected","bounty","wanted","combat"}
local function clamp(x,a,b)return math.max(a,math.min(b,x))end
local function smooth(x)x=clamp(x,0,1);return x*x*(3-2*x)end
local function hud()
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end
local function pvp()
    return IsPlayerInAvAWorld() or IsInAvAZone() or IsInImperialCity()
        or IsActiveWorldBattleground() or GetDuelInfo()~=DUEL_STATE_IDLE
end
function J.choose(s)
    -- A restricted property can temporarily set KOS/arrest predicates even
    -- before any guard actually engages the player. The native infamy HUD
    -- prioritizes IsTrespassing over IsKillOnSight; mirror that behavior.
    local arrestConfirmed=s.arrest and (s.arrestConfirmed or not s.trespass)
    local wantedConfirmed=s.kos and not s.trespass
    if s.combat and (s.allCombat or (s.justice and
        (s.guard or arrestConfirmed or wantedConfirmed))) then return "combat" end
    if not s.justice then return nil end
    if arrestConfirmed then return "arrest" end
    if s.bountyFlash then return "bounty" end
    if s.trespass then
        -- A real stealth transition can still escalate the white warning,
        -- without interpreting a trespass-generated KOS flag as pursuit.
        if s.stealth==STEALTH_STATE_DETECTED and s.stealthEngaged then return "detected" end
        if s.stealth==STEALTH_STATE_HIDDEN_ALMOST_DETECTED or s.stealth==STEALTH_STATE_STEALTH_ALMOST_DETECTED then return "suspicious" end
        return "trespass"
    end
    if wantedConfirmed then return "wanted" end
    if s.stealth==STEALTH_STATE_DETECTED then return "detected" end
    if s.stealth==STEALTH_STATE_HIDDEN_ALMOST_DETECTED or s.stealth==STEALTH_STATE_STEALTH_ALMOST_DETECTED then return "suspicious" end
end
local function collect(now)
    local justice=IsJusticeEnabled() and IsInJusticeEnabledZone()
    local combat=IsUnitInCombat("player")
    local bounty=justice and GetBounty() or 0
    local trespass=justice and IsTrespassing()
    local arrest=justice and IsUnderArrest()
    local kos=justice and IsKillOnSight()
    local stealth=GetUnitStealthState("player")
    -- Raw DETECTED can already be present at the boundary of a restricted
    -- property. Escalate from the white trespass indicator only after an
    -- actual preceding sneak/hidden state, not an unqualified snapshot.
    if not justice or stealth==STEALTH_STATE_NONE then
        J.stealthEngaged=nil
    elseif stealth==STEALTH_STATE_HIDDEN or stealth==STEALTH_STATE_HIDING
        or stealth==STEALTH_STATE_STEALTH or stealth==STEALTH_STATE_HIDDEN_ALMOST_DETECTED
        or stealth==STEALTH_STATE_STEALTH_ALMOST_DETECTED then
        J.stealthEngaged=true
    end
    -- The arrest event confirms an actual arrest, not merely the native
    -- trespass predicate. Handle either ordering of event and state update.
    if not justice then
        J.arrestEventAt=nil;J.arrestConfirmed=nil;J.guardCombat=nil;J.bountyUntil=nil
    elseif arrest then
        if J.arrestEventAt and now-J.arrestEventAt<=2 then
            J.arrestConfirmed=true;J.arrestEventAt=nil
        end
    elseif J.arrestConfirmed then
        J.arrestConfirmed=nil;J.arrestEventAt=nil
    elseif J.arrestEventAt and now-J.arrestEventAt>2 then
        J.arrestEventAt=nil
    end
    -- Latch a directly observed justice guard only during the current
    -- combat, so looking away does not make the crossed-sword icon flicker.
    if not justice or not combat then
        J.guardCombat=nil
    elseif (bounty>0 or trespass or arrest or kos) and DoesUnitExist("reticleover")
        and IsUnitJusticeGuard("reticleover") and IsUnitAttackable("reticleover") then
        J.guardCombat=true
    end
    return {
        justice=justice,combat=combat,allCombat=A.sv.justiceAllCombat,
        arrest=arrest,kos=kos,trespass=trespass,bounty=bounty,
        arrestConfirmed=J.arrestConfirmed==true,
        bountyFlash=justice and J.bountyUntil~=nil and now<J.bountyUntil,
        stealth=stealth,stealthEngaged=J.stealthEngaged==true,guard=J.guardCombat==true,
    }
end
local function sample(now)
    return J.choose(collect(now))
end
function J.status()
    local s=collect(GetFrameTimeSeconds())
    d(string.format("CZ Hare %s shown=%s choice=%s trespass=%s arrest=%s confirmed=%s KOS=%s combat=%s guard=%s bounty=%s stealth=%s sneaking=%s flash=%s",
        A.version,tostring(J.state or "none"),tostring(J.choose(s) or "none"),
        tostring(s.trespass),tostring(s.arrest),tostring(s.arrestConfirmed),tostring(s.kos),
        tostring(s.combat),tostring(s.guard),tostring(s.bounty),tostring(s.stealth),tostring(s.stealthEngaged),tostring(s.bountyFlash)))
end
local function initControls()
    local root=WM:CreateTopLevelWindow(N.."Root")
    root:SetMouseEnabled(false);root:SetDrawTier(DT_HIGH);root:SetDrawLayer(DL_OVERLAY);root:SetDrawLevel(59);root:SetHidden(true)
    local art=WM:CreateControl(N.."Icon",root,CT_TEXTURE)
    art:SetMouseEnabled(false);art:SetDrawTier(DT_HIGH);art:SetDrawLayer(DL_OVERLAY)
    local label=WM:CreateControl(N.."Label",root,CT_LABEL)
    label:SetMouseEnabled(false);label:SetFont("ZoFontGame");label:SetColor(.95,.92,.77,1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER);label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    J.root,J.art,J.label=root,art,label
end
local function layout()
    local _,h=GuiRoot:GetDimensions()
    local factor=clamp(h/1080,.6,1.8)*A.sv.justiceScale/100
    local size=88*factor
    J.root:ClearAnchors();J.root:SetAnchor(TOP,GuiRoot,TOP,0,A.sv.justiceTop*clamp(h/1080,.6,1.8))
    J.root:SetDimensions(320*factor,size+28*factor)
    J.art:ClearAnchors();J.art:SetAnchor(TOP,J.root,TOP,0,0);J.art:SetDimensions(size*2,size)
    J.label:ClearAnchors();J.label:SetAnchor(TOP,J.art,BOTTOM,0,-1)
    J.label:SetDimensions(320*factor,24*factor)
    J.label:SetHidden(not A.sv.justiceText)
end
local function hide()
    J.state=nil;J.lastFrame=nil;J.root:SetHandler("OnUpdate",nil);J.root:SetHidden(true)
end
-- A single bound atlas per state. Frame-time driven UV changes avoid
-- alternating controls, opacity flicker, and file/texture swaps per frame.
function J.frameAt(m,elapsed,cadence)
    local phase=(math.max(0,elapsed)%m.period)/m.period
    -- The official animation uses twelve illustrated poses per second.
    -- Keep that distinctive cadence by default, or independently select
    -- smooth sixty-frame continuous effects where available. Drawn poses retain
    -- their original cadence, avoiding unstable in-between silhouette warps.
    if cadence~="smooth" then
        local key=math.min(m.keys-1,math.floor(phase*m.keys))
        return math.min(m.n-1,math.floor(key*m.n/m.keys))
    end
    return math.min(m.n-1,math.floor(phase*m.n))
end
local function updateFrame(now)
    local state=states[J.state]
    if not state then return end
    local m=CZHareAlertsMetrics[state[1]]
    local frame=J.frameAt(m,now-J.started,A.sv.animationCadence)
    if frame~=J.lastFrame then
        local gutter=m.g or 2
        local x=(frame%m.cols)*m.tw+gutter
        local y=math.floor(frame/m.cols)*m.th+gutter
        J.art:SetTextureCoords((x+.5)/m.aw,(x+m.w-.5)/m.aw,(y+.5)/m.ah,(y+m.h-.5)/m.ah)
        J.lastFrame=frame
    end
end
local function animate(_,now)
    updateFrame(now)
    local alpha=smooth((now-J.started)/.10)
    if J.lastAlpha~=alpha then J.root:SetAlpha(alpha);J.lastAlpha=alpha end
end
local function present(key,now)
    if not key then if J.state then hide() end;return end
    if key==J.state then return end
    local state=states[key]
    J.state=key;J.started=now;J.lastFrame=nil;J.lastAlpha=0
    J.art:SetTexture(ART..state[1]..".dds")
    updateFrame(now)
    J.label:SetText(A.tr(state[2],state[3]))
    J.root:SetAlpha(0);J.root:SetHidden(false);J.root:SetHandler("OnUpdate",animate)
end
function J.tick()
    local now=GetFrameTimeSeconds()
    if J.previewStart then
        local elapsed=now-J.previewStart
        local index=math.floor(elapsed/3)+1
        if index<=#previewOrder then present(previewOrder[index],now);return end
        J.previewStart=nil;hide()
    end
    if not J.active or not A.sv.justiceEnabled or not hud() or pvp() or IsUnitDead("player") then
        hide();return
    end
    present(sample(now),now)
end
function J.refresh()
    if not J.root then return end
    layout()
    -- Settings changes update text/position without leaving stale previews.
    if J.state then J.label:SetText(A.tr(states[J.state][2],states[J.state][3])) end
    J.tick()
end
function J.preview()
    J.previewStart=GetFrameTimeSeconds();hide();J.tick()
end
function J.deactivate()
    J.active=false;J.previewStart=nil;J.bountyUntil=nil;J.arrestEventAt=nil;J.arrestConfirmed=nil;J.guardCombat=nil;J.stealthEngaged=nil;hide()
    EM:UnregisterForUpdate(N)
end
function J.activate()
    J.active=true;J.previewStart=nil;J.bountyUntil=nil;J.arrestEventAt=nil;J.arrestConfirmed=nil;J.guardCombat=nil;J.stealthEngaged=nil
    EM:UnregisterForUpdate(N);EM:RegisterForUpdate(N,150,J.tick)
    J.tick()
end
function J.combatChanged(_,inCombat)
    if not inCombat then J.guardCombat=nil end
    J.tick()
end
function J.arrestStarted()
    if J.active then J.arrestEventAt=GetFrameTimeSeconds() end
    J.tick()
end
function J.bountyChanged(_,old,new,isInitialize)
    if J.active and A.sv.justiceEnabled and not isInitialize and type(old)=="number" and type(new)=="number" and new>old then
        J.bountyUntil=GetFrameTimeSeconds()+2.8
    end
    J.tick()
end
function J.init()
    initControls();layout()
    EM:RegisterForEvent(N,EVENT_PLAYER_ACTIVATED,J.activate)
    EM:RegisterForEvent(N,EVENT_PLAYER_DEACTIVATED,J.deactivate)
    EM:RegisterForEvent(N,EVENT_JUSTICE_BOUNTY_PAYOFF_AMOUNT_UPDATED,J.bountyChanged)
    EM:RegisterForEvent(N,EVENT_JUSTICE_BEING_ARRESTED,J.arrestStarted)
    EM:RegisterForEvent(N,EVENT_PLAYER_COMBAT_STATE,J.combatChanged)
    for _,e in ipairs({EVENT_JUSTICE_NOW_KOS,EVENT_JUSTICE_NO_LONGER_KOS,
        EVENT_JUSTICE_INFAMY_UPDATED,EVENT_RETICLE_TARGET_CHANGED}) do
        EM:RegisterForEvent(N,e,J.tick)
    end
    EM:RegisterForEvent(N,EVENT_STEALTH_STATE_CHANGED,J.tick)
    EM:AddFilterForEvent(N,EVENT_STEALTH_STATE_CHANGED,REGISTER_FILTER_UNIT_TAG,"player")
    -- Native HUD scene transitions hide the overlay immediately, while the
    -- modest poll catches trespassing/under-arrest predicates with no event.
    SCENE_MANAGER:GetScene("hud"):RegisterCallback("StateChange",J.tick)
    SCENE_MANAGER:GetScene("hudui"):RegisterCallback("StateChange",J.tick)
end
