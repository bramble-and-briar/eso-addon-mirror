-- Original console-first HUD modules. All actual combat input stays in ESO.
local X=XBN
local function changed(c,s) s=tostring(s or "");if c.lastText~=s then c:SetText(s);c.lastText=s end end
local function visible(id,show)
    local f=X.frames[id];if not f then return false end
    local on=X.db.hud and X.db.theme~="ESO" and X.FrameAllowed(id) and show
    f.root:SetHidden(not on);return on
end
-- Use reversible session-only native settings. Avoid hiding special transformation hotbars.
function X.SyncNativeHUD()
    if not X.db or not X.hudReady or not SETTING_TYPE_UI or not GetSetting or not SetSetting then return end
    local current=GetActiveHotbarCategory and GetActiveHotbarCategory()
    local standard=current~=nil and (current==HOTBAR_CATEGORY_PRIMARY or current==HOTBAR_CATEGORY_BACKUP)
    local enabled=X.db.hud and X.db.theme~="ESO" and X.db.replaceNative
    local layout=X.Layout()
    X.nativeOriginal=X.nativeOriginal or {}
    local function sync(id,desired,hide)
        if id==nil or desired==nil then return end
        local orig=X.nativeOriginal[id]
        if hide and orig==nil then
            local ok,value=pcall(GetSetting,SETTING_TYPE_UI,id)
            if not ok or value==nil then return end
            local args={SETTING_TYPE_UI,id,tostring(desired)}
            if SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA~=nil then args[4]=SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA end
            local success,ret=pcall(SetSetting,unpack(args))
            if success and ret~=false then X.nativeOriginal[id]=value else X.Report("Native HUD",ret) end
        elseif not hide and orig~=nil then
            local ok,result=pcall(SetSetting,SETTING_TYPE_UI,id,tostring(orig),SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
            if ok and result~=false then X.nativeOriginal[id]=nil end
        end
    end
    -- Without session-only options, keep the game's saved settings untouched.
    if SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA==nil then return end
    sync(UI_SETTING_SHOW_ACTION_BAR,ACTION_BAR_SETTING_CHOICE_OFF,enabled and standard and X.FrameAllowed("front") and (X.db.hotbarMode=="Aktiv" or X.FrameAllowed("back")) and X.FrameAllowed("quickslot"))
    sync(UI_SETTING_SHOW_RESOURCE_BARS,RESOURCE_BARS_SETTING_CHOICE_DONT_SHOW,enabled and X.FrameAllowed("player"))
end
-- Apply after the native floating marker setup, once per zone load.
local questMarkers={
    {"MAP_PIN_TYPE_QUEST_OFFER","quest_offer.dds"},
    {"MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE","quest_daily.dds"},
    {"MAP_PIN_TYPE_QUEST_OFFER_ZONE_STORY","quest_offer.dds"},
    {"MAP_PIN_TYPE_QUEST_ENDING","quest_turnin.dds"},
    {"MAP_PIN_TYPE_ASSISTED_QUEST_ENDING","quest_turnin.dds","quest_icon_door_assisted.dds"},
    {"MAP_PIN_TYPE_TRACKED_QUEST_ENDING","quest_turnin.dds","quest_icon_door.dds"},
    {"MAP_PIN_TYPE_QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds"},
    {"MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds","quest_icon_door_assisted.dds"},
    {"MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_ENDING","quest_turnin_daily.dds","quest_icon_door.dds"},
    {"MAP_PIN_TYPE_QUEST_ZONE_STORY_ENDING","quest_turnin.dds"},
    {"MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_ENDING","quest_turnin.dds","quest_icon_door_assisted.dds"},
    {"MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_ENDING","quest_turnin.dds","quest_icon_door.dds"},
}
function X.ApplyFloatingMarkers()
    if not X.db.questCustom or not X.db.questIcons or X.db.theme=="ESO" then X.markerStatus="Original (nach UI-Neuladen)";return end
    if type(SetFloatingMarkerInfo)~="function" then X.markerStatus="API nicht verfügbar";return end
    local n=0
    for _,m in ipairs(questMarkers) do
        if _G[m[1]]~=nil then
            local ok,r=pcall(SetFloatingMarkerInfo,_G[m[1]],X.Clamp(X.db.questSize,32,80),X.art..m[2],m[3] and ("EsoUI/Art/FloatingMarkers/"..m[3]) or "",false,false)
            if ok and r~=false then n=n+1 else X.Report("Questzeichen",r) end
        end
    end
    X.markerStatus=n.." Markerdefinitionen gesetzt (Darstellung im Spiel prüfen)"
end
function X.QueueFloatingMarkers()
    -- Activating the player is when ESO initializes its marker definitions.
    if zo_callLater then zo_callLater(function()X.Try("Quest-Marker",X.ApplyFloatingMarkers)end,250)
    else X.ApplyFloatingMarkers() end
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
    if slots[X.rotationIndex or 1]==slot then X.RotationNext() end
end
function X.UpdateRotation()
    local f=X.frames.rotation
    if not f or not visible("rotation",X.HudShowing() and X.db.rotationEnabled) then return end
    local slots=X.RotationSlots()
    local index=math.floor(X.Clamp(X.rotationIndex or 1,1,#slots));X.rotationIndex=index
    local slot=slots[index];local cat=GetActiveHotbarCategory and GetActiveHotbarCategory()
    local name=GetSlotName and GetSlotName(slot,cat) or ""
    local icon=GetSlotTexture and GetSlotTexture(slot,cat)
    X.SetTextureCached(f.icon,icon and icon~="" and icon or X.PinTexture("Ausrüstung"))
    local remain=GetSlotCooldownInfo and GetSlotCooldownInfo(slot,cat) or 0
    local keys=(not IsInGamepadPreferredMode or IsInGamepadPreferredMode()) and {"X","Y","B","LB","RB","LB+RB"} or {"1","2","3","4","5","R"}
    changed(f.title,"Rotation · "..index.."/"..#slots.." · "..keys[slot-2])
    changed(f.body,(name~="" and X.Clean(name) or "Leerer Slot").." "..((remain or 0)>0 and math.ceil(remain/1000).."s" or ""))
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
    local backup=GetActiveHotbarCategory and GetActiveHotbarCategory()==HOTBAR_CATEGORY_BACKUP
    local slot=backup and EQUIP_SLOT_BACKUP_MAIN or EQUIP_SLOT_MAIN_HAND
    local link=slot and BAG_WORN and GetItemLink and GetItemLink(BAG_WORN,slot,LINK_STYLE_DEFAULT)
    local header,current,maximum="Keine Verzauberung",0,0
    local enchanted=false
    if link and link~="" and GetItemLinkEnchantInfo then
        local hasCharges,h=GetItemLinkEnchantInfo(link)
        if h and h~="" then header=X.Clean(h);enchanted=true end
        local id=GetItemLinkFinalEnchantId and GetItemLinkFinalEnchantId(link)
        if not enchanted and (hasCharges or type(id)=="number" and id>0) then header="Verzauberung";enchanted=true end
        current=GetItemLinkNumEnchantCharges and GetItemLinkNumEnchantCharges(link) or 0
        maximum=GetItemLinkMaxEnchantCharges and GetItemLinkMaxEnchantCharges(link) or 0
    end
    changed(f.title,"Waffe · "..(backup and "Leiste 2" or "Leiste 1"))
    changed(f.enchantLabel,"✦ "..header)
    X.refreshProgress(f.charge,current,maximum)
    local poison="Gift: nicht ausgerüstet"
    local poisoned=false
    if slot and GetItemPairedPoisonInfo then
        local has,count,name,plink=GetItemPairedPoisonInfo(slot)
        if has then
            poisoned=(tonumber(count) or 0)>0
            count=tonumber(count) or 0
            local max=plink and GetItemLinkMaxStackSize and GetItemLinkMaxStackSize(plink)
            poison="Gift: "..X.Number(count)..(max and max>0 and (" / "..X.Number(max).." · "..math.floor(100*count/max+.5).."%") or " Stück")
            if name and name~="" then poison=poison.." · "..X.Clean(name) end
        end
    end
    changed(f.poison,poison)
    if f.enchantIcon then
        f.enchantIcon:SetHidden(not X.db.weaponFX or not enchanted)
        f.poisonIcon:SetHidden(not X.db.weaponFX or not poisoned)
        f.enchantIcon:SetColor(1,1,1,maximum>0 and current==0 and .45 or 1)
        f.poisonIcon:SetColor(1,1,1,1)
        changed(f.effectStatus,poisoned and "Gift ausgerüstet" or enchanted and "Glyphe ausgerüstet" or "")
    end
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
    if not X.db or not X.db.combatNumbers or not X.hudReady or isError or not hit or hit<=0 or not X.HudShowing() or not X.db.hud or X.db.theme=="ESO" then return end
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
    selected.start=now;selected.untilAt=now+1.4
    selected.x=(incoming and 8 or 335)+((X.damageSerial%3)-1)*12
    selected.y=125+(X.damageSerial%4)*27
    local c=selected.label;local font=X.db.damageStyle=="Runisch" and "$(ANTIQUE_FONT)" or "$(GAMEPAD_BOLD_FONT)"
    local size=X.Clamp(X.db.damageSize,24,64)+(crit and 8 or 0)
    local ok,result=pcall(c.SetFont,c,font.."|"..math.floor(size).."|soft-shadow-thick")
    if not ok or result==false then c:SetFont("ZoFontGamepadBold34") end
    if healing then c:SetColor(.32,1,.46,1) elseif incoming then c:SetColor(1,.34,.27,1) elseif crit then c:SetColor(1,.82,.22,1) else c:SetColor(1,1,.92,1) end
    changed(c,(healing and "+" or incoming and "-" or "")..X.Number(hit)..(crit and "!" or ""))
    c:SetAlpha(1);c:SetHidden(false)
end
function X.UpdateDamage()
    local f=X.frames.damage;if not f or not f.pool then return end
    local now=timeNow();local any=false
    local show=X.db.combatNumbers and X.HudShowing() and X.db.hud and X.db.theme~="ESO"
    for _,d in ipairs(f.pool) do
        if show and d.untilAt>now then
            local progress=X.Clamp((now-d.start)/1.4,0,1)
            X.anchorExtra(d.label,f.root,d.x,d.y-progress*100)
            d.label:SetAlpha(math.min(1,(1-progress)*3));d.label:SetHidden(false);any=true
        else d.label:SetHidden(true) end
    end
    visible("damage",any)
end
if ZO_CreateStringId then
    ZO_CreateStringId("SI_BINDING_NAME_XBN_ROTATION_NEXT","XBuild: Nächste Rotationsempfehlung")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_INVENTORY_TOGGLE","XBuild: Inventar-Übersicht")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_INVENTORY_NEXT","XBuild: Inventar nächste Seite")
end
function X.ToggleInventory()
    if X.db then if X.CloseVanguardWindows then X.CloseVanguardWindows()end;X.db.inventoryOpen=not X.db.inventoryOpen;X.db.menuOpen=false;X.db.dungeonOpen=false;X.UpdateInventory();if X.UpdateMenu then X.UpdateMenu()end;if X.UpdateDungeon then X.UpdateDungeon()end end
end
