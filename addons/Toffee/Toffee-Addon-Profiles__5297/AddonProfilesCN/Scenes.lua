-- Non-modal prompt: no cursor grab, no writes. Open the ordinary review
-- screen so that the player still decides whether to reload.
local A=AddonProfilesCN
local T=A.T
local W=A.widgets
local C=W.C
local banner
local function location()
    local zone=GetZoneId and GetUnitZoneIndex and GetZoneId(GetUnitZoneIndex("player")) or 0
    if IsActiveWorldBattleground and IsActiveWorldBattleground() then
        return "pvp","bg",T("战场","Battleground")
    end
    if zone==584 or zone==643 or (IsInImperialCity and IsInImperialCity()) then
        return "pvp","ic",T("帝都","Imperial City")
    end
    if zone==181 or (IsInCyrodiil and IsInCyrodiil()) or (IsPlayerInAvAWorld and IsPlayerInAvAWorld()) then
        return "pvp","ava",T("西罗帝尔","Cyrodiil")
    end
    if IsPlayerInRaid and IsPlayerInRaid() then
        return "pve","trial"..zone,T("试炼","Trial")
    end
    if IsUnitInDungeon("player") and (not GetCurrentZoneDungeonDifficulty or not DUNGEON_DIFFICULTY_NONE
        or GetCurrentZoneDungeonDifficulty()~=DUNGEON_DIFFICULTY_NONE) then
        return "pve","dungeon"..zone,T("副本","Dungeon")
    end
end
A.location=location

function A.dismissZone()
    if banner then banner:SetHidden(true) end
end
local function match(scene)
    local selected
    for i,p in ipairs(A.db.profiles) do
        if p.scene==scene then
            if p.uid==A.db.applied then return i end
            if not selected or A.db.selected==i then selected=i end
        end
    end
    return selected
end
local function busy()
    return IsUnitInCombat("player") or A.sharingOpen() or not A.canQuickSwitch()
end
function A.reviewZone()
    if busy() then
        A.message(T("请先脱战并完成当前修改。","Leave combat and finish your current edits first."))
        return
    end
    local scene=location()
    A.dismissZone()
    if not scene then return end
    local index=match(scene)
    if not index then A.open(0) return end
    A.open(index)
    if #A.panel.plan.changes>0 then A.previewSelected() end
end
local function build()
    banner=WINDOW_MANAGER:CreateTopLevelWindow("AddonProfilesCNZoneAlert")
    banner:SetHidden(true)
    banner:SetDimensions(418,106)
    banner:SetScale(math.min(1,(GuiRoot:GetWidth()-24)/418))
    banner:SetAnchor(TOP,GuiRoot,TOP,0,74)
    banner:SetDrawTier(DT_HIGH)
    banner:SetMouseEnabled(false)
    W.box(banner,0,0,418,106,C.side,C.line)
    banner.accent=W.box(banner,0,0,4,106,C.gold)
    banner.title=W.label(banner,17,7,356,27,"",C.text,"ZoFontGameBold")
    banner.description=W.label(banner,17,33,386,26,"",C.muted)
    banner.review=W.btn(banner,16,65,183,30,T("查看建议","Review"),A.reviewZone)
    W.style(banner.review,T("查看建议","Review"),C.dark,C.teal,C.teal)
    W.label(banner,208,65,151,30,"/apcn scene",C.muted)
    banner.dismiss=W.btn(banner,374,8,33,28,"X",A.dismissZone)
    banner:SetHandler("OnUpdate",function(self)
        if A.db.remind==false or A.sharingOpen() or (A.panel.win and not A.panel.win:IsControlHidden()) then
            A.dismissZone()
        elseif IsUnitInCombat("player") then
            self:SetHidden(true)
        elseif GetFrameTimeMilliseconds and GetFrameTimeMilliseconds()-self.started>=10000 then
            A.dismissZone()
        end
    end)
    A.zoneBanner=banner
end
local function offer()
    if A.db.remind==false then return end
    local scene,key,name=location()
    if not scene then return end
    if busy() then return end
    if A.panel.win and not A.panel.win:IsControlHidden() then return end
    local idx=match(scene)
    local profile=idx and A.db.profiles[idx]
    local count,changes=0,0
    if profile then
        local g=A.read()
        local plan=A.plan(g,profile)
        changes=#plan.changes
        if changes==0 then
            for _,e in ipairs(g.plugins) do
                if plan.want[e.id] and A.isSuggestion(profile,e,plan) then count=count+1 end
            end
            if count==0 then A.dismissZone() return end
        end
    end
    if not banner then build() end
    banner.accent:SetCenterColor(W.rgb(C[scene]))
    banner.accent:SetEdgeColor(W.rgb(C[scene]))
    W.write(banner.title,name.."   ·   "..scene:upper().."   /   "..(profile and A.profileName(profile)
        or T("新建配置","Create a profile")),C[scene])
    local text=T("还没有匹配配置，打开面板选择玩法。","Open Addon Profiles to set up this activity.")
    if profile then
        if changes>0 then text=T("有 "..changes.." 项变更，确认后才切换。","Review "..changes.." changes before switching.")
        else text=T("有 "..count.." 项可考虑关闭。","Review "..count.." suggested add-on changes.") end
    end
    W.write(banner.description,text,C.muted)
    banner.started=GetFrameTimeMilliseconds and GetFrameTimeMilliseconds() or 0
    banner:SetHidden(false)
end
function A.zoneActivated()
    local _,key=location()
    if A.db.lastLocation==key then return end
    A.dismissZone()
    A.db.lastLocation=key
    if key and not IsUnitInCombat("player") then offer() end
end
function A.registerZones()
    local ns=A.name.."Zones"
    if EVENT_PLAYER_DEACTIVATED then
        EVENT_MANAGER:RegisterForEvent(ns,EVENT_PLAYER_DEACTIVATED,A.dismissZone)
    end
    if EVENT_PLAYER_COMBAT_STATE then
        EVENT_MANAGER:RegisterForEvent(ns,EVENT_PLAYER_COMBAT_STATE,function(_,fighting)
            if fighting then A.dismissZone() end
        end)
    end
end
