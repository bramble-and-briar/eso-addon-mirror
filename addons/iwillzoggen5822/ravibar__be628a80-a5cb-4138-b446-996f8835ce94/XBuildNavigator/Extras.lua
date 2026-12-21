-- Original console-first HUD modules. All actual combat input stays in ESO.
local X=XBN
local function changed(c,s) s=tostring(s or "");if c.lastText~=s then c:SetText(s);c.lastText=s end end
local function visible(id,show)
    local f=X.frames[id];if not f then return false end
    local on=X.db.hud and X.db.theme~="ESO" and X.FrameAllowed(id) and show
    f.root:SetHidden(not on);return on
end
-- Apply after the native floating marker setup, once per zone load.
local questMarkers={
    {"MAP_PIN_TYPE_QUEST_OFFER","quest_offer.dds"},
    {"MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE","quest_daily.dds"},
    {"MAP_PIN_TYPE_QUEST_OFFER_ZONE_STORY","quest_offer.dds"},
    {"MAP_PIN_TYPE_QUEST_ENDING","quest_turnin.dds"},
    {"MAP_PIN_TYPE_QUEST_COMPLETE","quest_turnin.dds"},
    {"MAP_PIN_TYPE_ASSISTED_QUEST_ENDING","quest_turnin.dds","quest_icon_door_assisted.dds"},
    {"MAP_PIN_TYPE_TRACKED_QUEST_ENDING","quest_turnin.dds","quest_icon_door.dds"},
    {"MAP_PIN_TYPE_QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds"},
    {"MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds","quest_icon_door_assisted.dds"},
    {"MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds","quest_icon_door.dds"},
    {"MAP_PIN_TYPE_QUEST_ZONE_STORY_ENDING","quest_turnin.dds"},
    {"MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_ENDING","quest_turnin.dds","quest_icon_door_assisted.dds"},
    {"MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_ENDING","quest_turnin.dds","quest_icon_door.dds"},
}
-- Record original native definitions when the client initializes them. The
-- fallback is a UI reload, never guessed textures for unobserved marker types.
local originals,applied={},{}
local writing=false
function X.ObserveFloatingMarkers()
    if X.markerHooked or not ZO_PostHook or type(SetFloatingMarkerInfo)~="function" then return end
    local ok=pcall(ZO_PostHook,"SetFloatingMarkerInfo",function(pin,...)
        if not writing then originals[pin]={...};applied[pin]=nil end
    end)
    X.markerHooked=ok
end
local function markerSet(pin,...)
    writing=true
    local ok,result=pcall(SetFloatingMarkerInfo,pin,...)
    writing=false
    return ok and result~=false
end
function X.ApplyFloatingMarkers()
    if type(SetFloatingMarkerInfo)~="function" then X.markerStatus="API nicht verfügbar";return end
    local active=X.db.questCustom and X.db.questIcons and X.db.hud and X.db.theme~="ESO" and (not X.WantsNativeSkin or X.WantsNativeSkin("questmarkers"))
    if not active then
        local missing=0
        for pin in pairs(applied)do
            if originals[pin] and markerSet(pin,unpack(originals[pin])) then applied[pin]=nil else missing=missing+1 end
        end
        local status=missing>0 and "Original nach UI-Neuladen" or "ESO-Original"
        if X.markerStatus~=status and missing>0 then X.Say("Für "..missing.." Questzeichen bitte UI neu laden, um die Originale wiederherzustellen.")end
        X.markerStatus=status;return
    end
    local n=0;local size=X.Clamp(X.db.questSize,32,80)
    for _,m in ipairs(questMarkers)do
        local pin=_G[m[1]]
        if pin~=nil then
            local sig=size..":"..m[2]
            if applied[pin]==sig or markerSet(pin,size,X.art..m[2],m[3] and ("EsoUI/Art/FloatingMarkers/"..m[3])or "",false,false) then
                applied[pin]=sig;n=n+1
            end
        end
    end
    X.markerStatus=n.." Markerdefinitionen gesetzt (Darstellung im Spiel prüfen)"
end
function X.QueueFloatingMarkers()
    X.markerGeneration=(X.markerGeneration or 0)+1;local generation=X.markerGeneration
    X.ApplyFloatingMarkers()
    if zo_callLater then zo_callLater(function()if X.markerGeneration==generation then X.Try("Quest-Marker",X.ApplyFloatingMarkers)end end,250)end
end
function X.PlayerActivatedMarkers()
    -- ESO reinitializes marker definitions during activation; the observer
    -- captures their exact values when the native hook is supported.
    if not X.markerHooked then applied={} end
    X.QueueFloatingMarkers()
end
function X.CreateExtras(label,texture,rect,anch,bar,updateBar)
    local r=X.frames.rotation
    r.icon=texture(r.root,15,38,44,44)
    r.body=label(r.root,66,34,310,47,24)
    local damage=X.frames.damage
    damage.skin:SetHidden(true);damage.bg:SetHidden(true);damage.title:SetHidden(true)
    damage.pool={}
    for i=1,18 do
        local c=label(damage.root,0,0,240,64,40);c:SetHorizontalAlignment(TEXT_ALIGN_CENTER);c:SetHidden(true)
        damage.pool[i]={label=c,untilAt=0}
    end
    X.anchorExtra=anch
    local xp=X.frames.xp
    xp.title:SetDimensions(500,24)
    xp.title.baseFont=21
    xp.progress=bar(xp.root,14,30,502,29,.48,.26,.81)
    X.refreshProgress=updateBar
    local weapon=X.frames.weapon
    weapon.enchantLabel=label(weapon.root,68,42,345,29,23)
    weapon.enchantIcon=texture(weapon.root,14,40,44,44,X.art.."enchant_glow.dds")
    weapon.charge=bar(weapon.root,68,73,345,28,.26,.61,.90)
    weapon.poison=label(weapon.root,68,108,345,32,23)
    weapon.poisonIcon=texture(weapon.root,14,112,44,44,X.art.."poison_glow.dds")
    weapon.effectStatus=label(weapon.root,68,144,345,22,18)
    for _,id in ipairs({"front","back"}) do
        local a=X.frames[id];a.title:SetDimensions(310,30)
        a.ultimateValue=label(a.root,316,5,238,28,20);a.ultimateValue:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    end
end
function X.RotationSlots()
    local slots={}
    for v in tostring(X.db.rotationOrder):gmatch("%d+") do
        local i=tonumber(v)
        if i>=1 and i<=6 then slots[#slots+1]=i+2 end
        if #slots>=20 then break end
    end
    if #slots==0 then return {3,4,5,6,7,8} end
    return slots
end
function X.RotationNext()
    if not X.db then return end
    if not X.db.rotationEnabled then X.db.rotationEnabled=true;X.rotationIndex=1 else X.rotationIndex=(X.rotationIndex or 1)%#X.RotationSlots()+1 end
    X.UpdateRotation()
end
function X.RotationUsed(_,slot)
    if not X.db.rotationEnabled or not X.db.rotationAuto then return end
    local slots=X.RotationSlots()
    local rec=X.rotationRecommendation
    if X.db.rotationMode=="Intelligent" and rec and rec.slot==slot then X.rotationIndex=rec.index%#slots+1;X.UpdateRotation()
    elseif slots[X.rotationIndex or 1]==slot then X.RotationNext() end
end
function X.UpdateRotation()
    local f=X.frames.rotation
    if not f or not visible("rotation",X.HudShowing() and X.db.rotationEnabled) then X.rotationRecommendation=nil;return end
    local slots=X.RotationSlots()
    local index=math.floor(X.Clamp(X.rotationIndex or 1,1,#slots));X.rotationIndex=index
    local cat=GetActiveHotbarCategory and GetActiveHotbarCategory()
    if cat~=HOTBAR_CATEGORY_PRIMARY and cat~=HOTBAR_CATEGORY_BACKUP then f.root:SetHidden(true);X.rotationRecommendation=nil;return end
    local signature=table.concat({tostring(cat),index,X.db.rotationOrder,X.db.rotationMode,X.db.rotationRefresh},":")
    local now=X.Now();local rec
    if X.rotationCache and X.rotationCache.key==signature and now-X.rotationCache.at<.3 then rec=X.rotationCache.rec
    else rec=X.RecommendRotation and X.RecommendRotation(slots,index,cat);X.rotationCache={key=signature,at=now,rec=rec}end
    X.rotationRecommendation=rec;X.rotationCategory=cat
    if not rec then changed(f.title,"Rotation · kein belegter Slot");changed(f.body,"Fähigkeiten prüfen");f.icon:SetHidden(true);return end
    local icon=GetSlotTexture and GetSlotTexture(rec.slot,cat)
    f.icon:SetHidden(not icon or icon=="")
    if icon and icon~="" then X.SetTextureCached(f.icon,icon)end
    local keys=(not IsInGamepadPreferredMode or IsInGamepadPreferredMode()) and {"X","Y","B","LB","RB","LB+RB"} or {"1","2","3","4","5","R"}
    changed(f.title,"Rotation · "..rec.index.."/"..#slots.." · "..keys[rec.slot-2])
    changed(f.body,rec.name.." · "..rec.reason)
    f.body:SetColor(rec.ready and .72 or 1,rec.ready and 1 or .69,rec.ready and .76 or .43,1)
end
function X.UpdateActionBadges()
    local a=X.frames.front;if not a or not a.quick then return end
    local slot=GetCurrentQuickslot and GetCurrentQuickslot()
    local cat=HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local icon=slot and cat and GetSlotTexture and GetSlotTexture(slot,cat)
    a.quick:SetHidden(not icon or icon=="")
    if icon and icon~="" then a.quick:SetTexture(icon) end
    local remain=slot and cat and GetSlotCooldownInfo and GetSlotCooldownInfo(slot,cat) or 0
    local count=slot and cat and GetSlotItemCount and GetSlotItemCount(slot,cat)
    changed(a.quickTimer,remain>0 and math.ceil(remain/1000).."s" or count and tostring(count) or "")
end
function X.UpdateEnchantBadges()
    local f=X.frames.weapon
    if not f or not f.charge then return end
    if not visible("weapon",X.HudShowing()) then return end
    local v=X.ReadWeaponStatus(X.db.weaponHand)
    local title=v and ("Waffe "..v.bar.." · "..(X.db.weaponHand=="Nebenhand" and "Nebenhand" or "Hauptwaffe")) or "Waffe · Sonderleiste"
    changed(f.title,title)
    local header=v and v.header and v.header~="" and X.Clean(v.header) or v and v.enchanted and "Verzauberung" or "Keine Verzauberung"
    changed(f.enchantLabel,"✦ "..header)
    local current,maximum=v and v.current,v and v.maximum
    X.refreshProgress(f.charge,current,maximum)
    local poison="Gift: "..(v and v.poisonKnown and "nicht ausgerüstet" or "—")
    if v and v.poisoned then
        poison="Gift: "..X.Number(v.poisonCount)..(v.maxStack and (" / "..X.Number(v.maxStack).." · "..math.floor(100*v.poisonCount/v.maxStack+.5).."%") or " Stück")
    end
    changed(f.poison,poison)
    f.enchantIcon:SetHidden(not X.db.weaponFX or not (v and v.enchanted))
    f.poisonIcon:SetHidden(not X.db.weaponFX or not (v and v.poisoned))
    f.enchantIcon:SetColor(1,1,1,current and current==0 and maximum and .45 or 1)
    f.poisonIcon:SetColor(1,1,1,1)
    local status,alert=X.WeaponStatusMessage(v)
    local observation=X.ObserveWeaponStatus(v);if observation and not alert then status=observation end
    local notice,success;if v then notice,success=X.MaintenanceStatus(v.slot)end
    if notice and (success or not alert)then status=notice;alert=not success end
    changed(f.effectStatus,status)
    f.effectStatus:SetColor(alert and 1 or .78,alert and .45 or .91,alert and .27 or .73,1)
end
function X.UpdateXP()
    local f=X.frames.xp
    if not f or not f.progress or not visible("xp",X.HudShowing()) then return end
    local champion=IsUnitChampion and IsUnitChampion("player")
    local cp=GetPlayerChampionPointsEarned and GetPlayerChampionPointsEarned() or 0
    local a,b
    if champion and GetPlayerChampionXP and GetNumChampionXPInChampionPoint then
        a=GetPlayerChampionXP();b=GetNumChampionXPInChampionPoint(cp);changed(f.title,"Champion "..cp.." → "..(cp+1))
    else
        a=GetUnitXP and GetUnitXP("player");b=GetUnitXPMax and GetUnitXPMax("player");changed(f.title,"Erfahrung · Stufe "..(GetUnitLevel and GetUnitLevel("player") or 0))
    end
    X.refreshProgress(f.progress,a,b)
end
-- Damage events are real combat results; numbers float in a screen-space lane.
local function has(v,...)
    if v==nil then return false end
    for i=1,select("#",...) do if v==select(i,...) then return true end end
    return false
end
local function timeNow() return GetFrameTimeSeconds and GetFrameTimeSeconds() or 0 end
function X.CombatNumber(_,result,isError,ability,_,_,_,sourceType,_,targetType,hit)
    if not X.db or not X.db.combatNumbers or not X.hudReady or isError or not hit or hit<=0 or not X.HudShowing() or not X.db.hud or X.db.theme=="ESO" or not X.FrameAllowed("damage") then return end
    local damage=has(result,ACTION_RESULT_DAMAGE,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK,ACTION_RESULT_DOT_TICK_CRITICAL)
    local healing=has(result,ACTION_RESULT_HEAL,ACTION_RESULT_CRITICAL_HEAL,ACTION_RESULT_HOT_TICK,ACTION_RESULT_HOT_TICK_CRITICAL)
    local crit=has(result,ACTION_RESULT_CRITICAL_DAMAGE,ACTION_RESULT_DOT_TICK_CRITICAL,ACTION_RESULT_CRITICAL_HEAL,ACTION_RESULT_HOT_TICK_CRITICAL)
    local incoming=COMBAT_UNIT_TYPE_PLAYER~=nil and targetType==COMBAT_UNIT_TYPE_PLAYER
    local outgoing=COMBAT_UNIT_TYPE_PLAYER~=nil and sourceType==COMBAT_UNIT_TYPE_PLAYER or (COMBAT_UNIT_TYPE_PLAYER_PET~=nil and sourceType==COMBAT_UNIT_TYPE_PLAYER_PET)
    if not (damage or healing) or not (incoming or outgoing) then return end
    if X.db.combatFilter=="Nur ausgehend" and not outgoing then return end
    if X.db.combatFilter=="Nur erlitten" and not incoming then return end
    local p=X.frames.damage.pool;local now=timeNow();local selected=p[1]
    for _,v in ipairs(p) do if v.untilAt<=now then selected=v;break elseif v.untilAt<selected.untilAt then selected=v end end
    X.damageSerial=(X.damageSerial or 0)+1
    X.damageMotionActive=true;selected.start=now;selected.untilAt=now+1.4;selected.crit=crit
    selected.x=(incoming and 8 or 335)+((X.damageSerial%3)-1)*12
    selected.y=125+(X.damageSerial%4)*27
    local c=selected.label;local font=X.db.damageStyle=="Runisch" and "$(ANTIQUE_FONT)" or "$(GAMEPAD_BOLD_FONT)"
    local size=X.Clamp(X.db.damageSize,24,64)+(crit and 8 or 0)
    local ok,result=pcall(c.SetFont,c,font.."|"..math.floor(size).."|soft-shadow-thick")
    if not ok or result==false then c:SetFont("ZoFontGamepadBold34") end
    if healing then c:SetColor(.32,1,.46,1) elseif incoming then c:SetColor(1,.34,.27,1) elseif crit then c:SetColor(1,.82,.22,1) else c:SetColor(1,1,.92,1) end
    changed(c,(healing and "+" or incoming and "-" or "")..X.Number(hit)..(crit and "!" or ""))
    c:SetScale(1);c:SetAlpha(1);c:SetHidden(false)
end
function X.UpdateDamage()
    local f=X.frames.damage;if not f or not f.pool then return end
    local now=timeNow();local any=false
    local show=X.db.combatNumbers and X.HudShowing() and X.db.hud and X.db.theme~="ESO"
    for _,d in ipairs(f.pool) do
        if show and d.untilAt>now then
            local progress=X.Clamp((now-d.start)/1.4,0,1)
            local motion=X.db.uiMotion
            local travel=motion and (1-(1-progress)^1.55) or progress
            X.anchorExtra(d.label,f.root,d.x,d.y-travel*100)
            local fade=motion and math.min(1,(1-progress)^2*5) or math.min(1,(1-progress)*3)
            d.label:SetAlpha(fade)
            d.label:SetScale(motion and d.crit and (1+.16*(1-math.min(1,progress*5))^2) or 1)
            d.label:SetHidden(false);any=true
        else d.label:SetHidden(true) end
    end
    X.damageMotionActive=any;visible("damage",any)
end
if ZO_CreateStringId then
    ZO_CreateStringId("SI_BINDING_NAME_XBN_ROTATION_NEXT","XBuild: Nächste Rotationsempfehlung")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_INVENTORY_TOGGLE","XBuild: Inventar-Übersicht")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_INVENTORY_NEXT","XBuild: Inventar nächste Seite")
end
function X.ToggleInventory()
    if X.db then if X.CloseVanguardWindows then X.CloseVanguardWindows()end;X.db.inventoryOpen=not X.db.inventoryOpen;X.db.menuOpen=false;X.db.dungeonOpen=false;X.UpdateInventory();if X.UpdateMenu then X.UpdateMenu()end;if X.UpdateDungeon then X.UpdateDungeon()end end
end
