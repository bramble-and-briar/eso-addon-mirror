-- Replacement ownership: no custom duplicate becomes visible until its
-- corresponding native UI setting/control has been successfully suppressed.
local X=XBN
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d=pcall(fn,...);if ok then return a,b,c,d end
end
local function method(c,name,...)
    if not c then return nil end
    return read(c[name],c,...)
end
local function validControl(c)
    return c and type(c.GetAlpha)=="function" and type(c.SetAlpha)=="function"
end
local function same(a,b)
    if a==nil or b==nil then return false end
    if tostring(a)==tostring(b) then return true end
    return (tostring(a)=="false" and tostring(b)=="0") or (tostring(b)=="false" and tostring(a)=="0")
        or (tostring(a)=="true" and tostring(b)=="1") or (tostring(b)=="true" and tostring(a)=="1")
end
X.replacementKeys={
    player="resources",front="action",back="action",quickslot="action",target="target",group="group",
    boss="boss",quest="quest",buffs="buffs",debuffs="debuffs",xp="xp",damage="damage",loot="loot",
    npc="npc",dialog="dialog",sceneinfo="sceneinfo",notice="notice",cooldowns="cooldowns"
}
X.replacementLabels={
    {"resources","Ressourcenbalken"},{"action","Aktionsleiste / Schnellslot"},{"target","Zielanzeige"},{"group","Gruppenanzeige"},
    {"boss","Bossanzeige"},{"quest","Questtracker"},{"buffs","Spieler-Buffs und Debuffs"},{"debuffs","Ziel-Effekte"},
    {"damage","Kampfzahlen"},{"xp","Erfahrung"}
}
X.nativeSkinLabels={
    {"compass","Kompass"},{"mainmenu","Original-Hauptmenü"},{"inventory","Original-Inventar"},
    {"dungeon","Gruppen-/Dungeon-Suche"},{"dialog","NPC-Dialog"},{"npc","Interaktionshinweis"},
    {"questmarkers","NPC-Questzeichen"},{"character","Charakter"},{"skills","Fähigkeiten"},{"journal","Journal"},{"bank","Bank"},{"store","Händler"},{"collections","Sammlungen"},{"map","Weltkarte"},{"craft","Handwerk"},{"mail","Nachrichten"},{"achievements","Errungenschaften"},{"social","Sozial"},{"guild","Gilde"},{"help","Hilfe"}
}
X.retiredLayout={npc=true,dialog=true,sceneinfo=true,notice=true,loot=true,cooldowns=true}
function X.IsLayoutEditable(id) return not X.retiredLayout[id] end
X.nativeGroups={}
X.nativeStatus={}
X.replacementReady={}
X.nativeEligible={};X.nativeProof={};X.rendering={};X.faultBackoff={}
function X.NativeEnabled()
    return X.db and X.db.hud and X.db.uiMode~="ESO" and X.db.theme~="ESO"
end
function X.WantsReplacement(key)
    if not X.NativeEnabled() or not X.db.replaceNative then return false end
    return X.db.uiMode~="Hybrid" or X.db.uiChoices[key]~=false
end
function X.WantsNativeSkin(key)
    return X.NativeEnabled() and (X.db.uiMode~="Hybrid" or X.db.nativeSkins[key]~=false)
end
function X.ReplacementReady(id)
    local key=X.replacementKeys[id]
    -- For non-duplicating add-on features, normal visibility rules suffice.
    return not key or X.replacementReady[key]==true or X.rendering[key]==true and X.nativeEligible[key]~=nil
end
local function setReady(key,ready,status)
    X.replacementReady[key]=ready==true
    X.nativeStatus[key]=status or (ready and "Ersatz aktiv" or "ESO-Original")
    if not ready then
        for id,k in pairs(X.replacementKeys) do
            if k==key and X.frames[id] and method(X.frames[id].root,"IsHidden")~=true then method(X.frames[id].root,"SetHidden",true) end
        end
    end
end
local function setting(system,id,off)
    return {system=system,id=id,off=off}
end
local function journalKey(system,id)return tostring(system)..":"..tostring(id)end
local function restoreSettings(g)
    if not g.settings then return true end
    local all=true
    for i,rec in ipairs(g.settings) do
        if not rec.restored then
            local current=read(GetSetting,rec.system,rec.id)
            -- Respect external changes since ownership was acquired.
            if current~=nil and not same(current,rec.off) then rec.restored=true
            else
                if type(SetSetting)=="function" and SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA~=nil then
                    pcall(SetSetting,rec.system,rec.id,tostring(rec.original),SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
                end
                rec.restored=same(read(GetSetting,rec.system,rec.id),rec.original)
            end
        end
        if not rec.restored then all=false elseif X.db and X.db.nativeRecoverySettings then X.db.nativeRecoverySettings[journalKey(rec.system,rec.id)]=nil end
    end
    if all then g.settings=nil end
    return all
end
local function restoreControls(g)
    if not g.controls then return true end
    local all=true
    for _,rec in ipairs(g.controls)do
        if not rec.restored then
            local a=method(rec.c,"GetAlpha")
            if a~=nil and a~=0 then rec.restored=true
            else
                method(rec.c,"SetAlpha",rec.original)
                rec.restored=method(rec.c,"GetAlpha")==rec.original
            end
        end
        if not rec.restored then all=false end
    end
    if all then g.controls=nil end
    return all
end
local function gstate(key)
    local g=X.nativeGroups[key] or {};X.nativeGroups[key]=g;return g
end
local function applySettings(key,wanted,specs)
    local g=gstate(key)
    if not wanted then X.nativeEligible[key]=nil;X.nativeProof[key]=nil;restoreSettings(g);setReady(key,false);return end
    if not GetSetting or not SetSetting or SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA==nil then
        X.nativeEligible[key]=nil;X.nativeProof[key]=nil;restoreSettings(g);setReady(key,false,"ESO: API fehlt");return
    end
    -- Resolve every required setting before changing anything.
    local resolved={}
    for _,spec in ipairs(specs)do
        if spec.system==nil or spec.id==nil or spec.off==nil then
            X.nativeEligible[key]=nil;X.nativeProof[key]=nil;restoreSettings(g);setReady(key,false,"ESO: API fehlt");return
        end
        local current=read(GetSetting,spec.system,spec.id)
        if current==nil then X.nativeEligible[key]=nil;X.nativeProof[key]=nil;restoreSettings(g);setReady(key,false,"ESO: Einstellung nicht verfügbar");return end
        resolved[#resolved+1]={system=spec.system,id=spec.id,off=tostring(spec.off),original=current}
    end
    X.nativeEligible[key]={kind="settings",specs=specs}
    if not X.NativeProofValid(key) then
        restoreSettings(g);setReady(key,false,"ESO: Ersatz noch nicht sichtbar");return
    end
    if not g.settings then g.settings=resolved end
    local all=true
    for _,rec in ipairs(g.settings)do
        rec.restored=false
        if not same(read(GetSetting,rec.system,rec.id),rec.off) then
            local journal=X.db.nativeRecoverySettings
            if journal then local k=journalKey(rec.system,rec.id);if not journal[k] then journal[k]={original=tostring(rec.original),off=rec.off}end end
            local ok,ret=pcall(SetSetting,rec.system,rec.id,rec.off,SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA)
            if not ok or ret==false then all=false end
        end
        if not same(read(GetSetting,rec.system,rec.id),rec.off) then all=false end
    end
    if not all then restoreSettings(g);setReady(key,false,"ESO: Umschaltung verweigert");return end
    setReady(key,true)
end
local function applyControls(key,wanted,controls)
    local g=gstate(key)
    if not wanted or #controls==0 then X.nativeEligible[key]=nil;X.nativeProof[key]=nil;restoreControls(g);setReady(key,false,wanted and "ESO: Steuerelement nicht verfügbar" or nil);return end
    for _,c in ipairs(controls) do if not validControl(c) or method(c,"GetAlpha")==nil then X.nativeEligible[key]=nil;X.nativeProof[key]=nil;restoreControls(g);setReady(key,false,"ESO: Steuerelement nicht verfügbar");return end end
    X.nativeEligible[key]={kind="controls",controls=controls}
    if not X.NativeProofValid(key) then
        restoreControls(g);setReady(key,false,"ESO: Ersatz noch nicht sichtbar");return
    end
    local sameList=g.controls and #g.controls==#controls
    if sameList then for i,c in ipairs(controls)do if g.controls[i].c~=c then sameList=false;break end end end
    if not sameList then
        if not restoreControls(g) then setReady(key,false,"ESO: Original konnte nicht zurückgesetzt werden");return end
        g.controls={};for _,c in ipairs(controls)do g.controls[#g.controls+1]={c=c,original=method(c,"GetAlpha")}end
    end
    local ok=true
    for _,rec in ipairs(g.controls)do
        rec.restored=false
        if method(rec.c,"GetAlpha")~=0 then method(rec.c,"SetAlpha",0)end
        if method(rec.c,"GetAlpha")~=0 then ok=false end
    end
    if not ok then restoreControls(g);setReady(key,false,"ESO: Ausblenden fehlgeschlagen");return end
    setReady(key,true)
end
local function wanted(key,id)
    return X.hudReady and not X.layoutPreview and not X.recoveryPause and X.HudShowing() and X.WantsReplacement(key) and X.FrameWanted(id)
end
-- A native component is only owned after its replacement completed a
-- rendering pass in the current gameplay scene. A hidden or stale root
-- invalidates that proof (including missed update callbacks).
local groupFrames={resources={"player"},action={"front"},target={"target"},group={"group"},boss={"boss"},quest={"quest"},buffs={"buffs"},debuffs={"debuffs"},xp={"xp"},damage={"damage"}}
local function visibleRoot(id)
    local f=X.frames[id];local c=f and f.root
    if not c or method(c,"IsHidden")~=false then return false end
    local a=method(c,"GetAlpha")
    if type(a)~="number" or a<=.05 then return false end
    local effective=method(c,"GetEffectiveAlpha")
    if type(effective)=="number" and effective<=.05 then return false end
    local scale=method(c,"GetScale")
    if type(scale)~="number" or scale<=0 then return false end
    local w,h=method(c,"GetDimensions")
    return type(w)=="number" and w>0 and type(h)=="number" and h>0
end
local function validData(key)
    if key=="resources" then
        local f=X.frames.player
        for _,id in ipairs({"hp","mp","sp"})do
            local b=f and f[id];if not b or type(b.max)~="number" or b.max<=0 then return false end
        end
    elseif key=="target" then
        local b=X.frames.target and X.frames.target.hp
        if not b or type(b.max)~="number" or b.max<=0 then return false end
    elseif key=="action" then
        local f=X.frames.front
        if not f or not f.cells or #f.cells~=6 or f.renderedGood~=true then return false end
        local active=read(GetActiveHotbarCategory)
        if X.db.hotbarMode=="Aktiv" and f.renderedCategory~=active then return false end
        if X.db.hotbarMode=="Beide" and (not X.frames.back or X.frames.back.renderedGood~=true or f.renderedCategory~=HOTBAR_CATEGORY_PRIMARY or X.frames.back.renderedCategory~=HOTBAR_CATEGORY_BACKUP)then return false end
        if X.db.hotbarMode=="Beide" and not visibleRoot("back") then return false end
        -- A configured quickslot must itself have rendered, too.
        local slot=read(GetCurrentQuickslot);local cat=HOTBAR_CATEGORY_QUICKSLOT_WHEEL
        local icon=slot and cat and read(GetSlotTexture,slot,cat)
        if type(icon)=="string" and icon~="" and not visibleRoot("quickslot")then return false end
    elseif key=="group" then
        local f=X.frames.group;local n=tonumber(read(GetGroupSize)) or 0
        if not f or not f.members or n<1 then return false end
        for i=1,n do local r=f.members[i];if not r or method(r.name,"IsHidden")~=false or not r.hp or type(r.hp.max)~="number" or r.hp.max<=0 then return false end end
    elseif key=="boss" then
        local f=X.frames.boss
        if not f or not f.rows or not f.rows[1] or method(f.rows[1].name,"IsHidden")~=false then return false end
    elseif key=="buffs" or key=="debuffs" then
        local f=X.frames[key]
        local n=read(GetNumBuffs,key=="buffs" and "player" or "reticleover")
        if type(n)~="number" or n<=0 or not f or f.renderedBuffs~=n then return false end
    elseif key=="xp" then
        local b=X.frames.xp and X.frames.xp.progress
        if not b or type(b.max)~="number" or b.max<=0 then return false end
    elseif key=="damage" then
        local f=X.frames.damage
        return X.combatEventRegistered and f and f.pool and #f.pool>0 and type(X.CombatNumber)=="function"
    end
    return true
end
function X.NativeProofValid(key)
    local proof=X.nativeProof[key]
    if not proof or X.faultBackoff[key] and X.Now()<X.faultBackoff[key] or X.Now()-proof>3.5 or not X.hudReady or X.layoutPreview or X.recoveryPause or not X.HudShowing() or not X.WantsReplacement(key) then return false end
    if key~="damage" then
        for _,id in ipairs(groupFrames[key] or {})do if not visibleRoot(id) then return false end end
    end
    return validData(key)
end
local function release(key,status)
    local g=gstate(key)
    restoreSettings(g);restoreControls(g);X.nativeProof[key]=nil
    setReady(key,false,status)
end
function X.RestoreNativeHUD(reason)
    for key in pairs(X.nativeGroups)do release(key,reason or "ESO: Sicherheitswiederherstellung")end
    X.nativeEligible={};X.nativeProof={};X.rendering={};X.lastNativeSettings=nil;X.lastSync=nil
end
local function commit(key)
    local e=X.nativeEligible[key]
    if not e then return end
    if X.replacementReady[key] and X.NativeProofValid(key) then return end
    if e.kind=="settings"then applySettings(key,true,e.specs)else applyControls(key,true,e.controls)end
end
function X.RenderPart(key,fn)
    local now=X.Now()
    if X.faultBackoff[key] and now<X.faultBackoff[key]then
        X.renderFailures=X.renderFailures or {};X.renderFailures[key]=true
        if key=="plan" and X.frames.plan then method(X.frames.plan.root,"SetHidden",true)end
        if X.nativeEligible[key] or X.replacementReady[key]then release(key,"ESO: Renderfehler · erneuter Versuch folgt")end
        return false
    end
    local ok,err=pcall(fn)
    if not ok then
        X.faultBackoff[key]=now+1;X.Report("HUD · "..key,err);X.renderFailures=X.renderFailures or {};X.renderFailures[key]=true
        if key=="plan" then local f=X.frames.plan;if f then method(f.root,"SetHidden",true)end end
        if X.nativeEligible[key] or X.replacementReady[key] then release(key,"ESO: Renderfehler")end
    else X.faultBackoff[key]=nil end
    return ok
end
local function wrapped(name,keys,fn,also)
    return function(...)
        if not X.hudReady then return end
        if X.layoutPreview or X.recoveryPause or not X.HudShowing() then
            for _,key in ipairs(keys)do release(key)end
            return
        end
        X.SyncNativeHUD(false)
        X.renderFailures=X.renderFailures or {}
        for _,key in ipairs(keys)do X.rendering[key]=true;X.renderFailures[key]=nil end
        local ok,a,b,c=pcall(fn,...)
        if ok and also then X.RenderPart("action",also)end
        for _,key in ipairs(keys)do X.rendering[key]=nil end
        if not ok then
            X.Report(name,a)
            for _,key in ipairs(keys)do release(key,"ESO: HUD-Fehler abgefangen")end
            X.lastNativeSettings=nil
            return
        end
        for _,key in ipairs(keys)do
            if X.nativeEligible[key] and not X.renderFailures[key] then
                X.nativeProof[key]=X.Now()
                local success,err=pcall(commit,key)
                if not success then X.Report(name.." · Umschaltung",err);release(key,"ESO: Umschaltfehler")end
            else release(key)end
        end
        return a,b,c
    end
end
function X.InstallHUDGuards()
    if X.hudGuardsInstalled then return end;X.hudGuardsInstalled=true
    local rawQuick=X.UpdateQuickslot
    -- Action and its quickslot are one atomic replacement, never separate.
    X.UpdateCombat=wrapped("Kampf-HUD",{"resources","action","target","buffs","debuffs"},X.UpdateCombat,rawQuick)
    X.UpdateQuickslot=function()
        if not X.replacementReady.action then return end
        local ok,err=pcall(rawQuick)
        if not ok then X.Report("Schnellslot",err);release("action","ESO: Schnellslot-Fehler")end
    end
    X.UpdateSlowHUD=wrapped("Gruppen-/Build-HUD",{"group"},X.UpdateSlowHUD)
    X.UpdateQuestTracker=wrapped("Questtracker",{"quest"},X.UpdateQuestTracker)
    X.UpdateBoss=wrapped("Boss-HUD",{"boss"},X.UpdateBoss)
    X.UpdateXP=wrapped("Erfahrung",{"xp"},X.UpdateXP)
    local animateDamage=wrapped("Kampfzahlen-Anzeige",{"damage"},X.UpdateDamage)
    X.UpdateDamage=function()
        -- Idle: heartbeat every 0.8 seconds instead of rechecking all
        -- native settings at the 30 Hz damage animation frequency.
        local now=X.Now()
        if X.damageIdleAt and now<X.damageIdleAt+.8 and not X.damageMotionActive and X.replacementReady.damage and X.NativeProofValid("damage") then return end
        animateDamage();X.damageIdleAt=now
    end
    local rawNumber=X.CombatNumber
    X.CombatNumber=function(...)
        local ok,err=pcall(rawNumber,...)
        if not ok then X.faultBackoff.damage=X.Now()+2;X.Report("Kampfzahlen-Ereignis",err);release("damage","ESO: Kampfzahlen-Fehler")end
    end
end
function X.HUDWatchdog()
    if not X.db then return end
    -- Also runs while the editor is open or a different scheduled update failed.
    if not X.hudReady or X.layoutPreview or X.recoveryPause or not X.HudShowing() then
        local owned=false
        for _,g in pairs(X.nativeGroups)do if g.settings or g.controls then owned=true;break end end
        if owned or next(X.nativeEligible) or next(X.nativeProof)then X.RestoreNativeHUD()end
        if not X.hudSuspended then
            X.hudSuspended=true
            for _,f in pairs(X.frames)do method(f.root,"SetHidden",true)end
        end
        return
    end
    X.hudSuspended=false
    for key,ready in pairs(X.replacementReady)do
        if ready and not X.rendering[key] and not X.NativeProofValid(key)then
            release(key,"ESO: Ersatz nicht sichtbar")
            X.lastNativeSettings=nil
        end
    end
end
local function buffCount(unit)
    return tonumber(read(GetNumBuffs,unit)) or 0
end
local function collectNamed(name)
    local c=_G[name];return validControl(c) and {c} or {}
end
local function groupControls(n)
    if n<=0 then return {} end
    local c=_G.ZO_GroupUnitFrames
    if validControl(c) then return {c} end
    -- Unit frame controls are only replaced if all displayed group members
    -- have a readable native counterpart.
    local out={}
    for i=1,n do
        local frame=_G["ZO_GroupUnitFramegroup"..i]
        if not validControl(frame) then return {} end
        out[#out+1]=frame
    end
    return out
end
local function activeBossCount()
    local n=0
    if DoesUnitExist then for i=1,6 do if read(DoesUnitExist,"boss"..i)==true then n=n+1 end end end
    return n
end
local function syncSettings()
    local ui=SETTING_TYPE_UI
    local current=read(GetActiveHotbarCategory)
    local standard=current~=nil and (current==HOTBAR_CATEGORY_PRIMARY or current==HOTBAR_CATEGORY_BACKUP)
    applySettings("action",wanted("action","front") and standard and GetSlotTexture and GetSlotCooldownInfo and GetSlotName and IsSlotUsed and X.FrameWanted("quickslot") and (X.db.hotbarMode=="Aktiv" or X.FrameWanted("back")),
        {setting(ui,UI_SETTING_SHOW_ACTION_BAR,ACTION_BAR_SETTING_CHOICE_OFF)})
    applySettings("resources",wanted("resources","player") and GetUnitPower,{setting(ui,UI_SETTING_SHOW_RESOURCE_BARS,RESOURCE_BARS_SETTING_CHOICE_DONT_SHOW)})
    local questCount=0;local timedQuest=false
    if GetJournalQuestInfo then
        for i=1,MAX_JOURNAL_QUESTS or 25 do
            if not IsValidQuestIndex or read(IsValidQuestIndex,i)~=false then
                local ok,name,_,_,_,_,_,tracked=pcall(GetJournalQuestInfo,i)
                if ok and name and name~="" and tracked then
                    questCount=questCount+1
                    local _,_,visible=read(GetJournalQuestTimerInfo,i)
                    if visible==true then timedQuest=true end
                end
            end
        end
    end
    applySettings("quest",wanted("quest","quest") and GetJournalQuestInfo and questCount<=X.Clamp(X.db.questLimit,1,3) and not timedQuest and not (X.db.combatFocus and X.InCombat()),{setting(ui,UI_SETTING_SHOW_QUEST_TRACKER,"0")})
    local bs=SETTING_TYPE_BUFFS
    applySettings("buffs",wanted("buffs","buffs") and GetNumBuffs and GetUnitBuffInfo and buffCount("player")<=8,
        {setting(bs,BUFFS_SETTING_BUFFS_ENABLED_FOR_SELF,"0"),setting(bs,BUFFS_SETTING_DEBUFFS_ENABLED_FOR_SELF,"0")})
    applySettings("debuffs",wanted("debuffs","debuffs") and GetNumBuffs and GetUnitBuffInfo and buffCount("reticleover")<=8,
        {setting(bs,BUFFS_SETTING_BUFFS_ENABLED_FOR_TARGET,"0"),setting(bs,BUFFS_SETTING_DEBUFFS_ENABLED_FOR_TARGET,"0")})
    -- The numerical categories only: native status-effect, resource and pet-incoming text stays intact.
    local combat=SETTING_TYPE_COMBAT
    local specs={}
    for _,name in ipairs({"INCOMING_DAMAGE","INCOMING_DOT","INCOMING_HEALING","INCOMING_HOT","OUTGOING_DAMAGE","OUTGOING_DOT","OUTGOING_HEALING","OUTGOING_HOT","OUTGOING_PET_DAMAGE","OUTGOING_PET_DOT","OUTGOING_PET_HEALING","OUTGOING_PET_HOT"})do
        specs[#specs+1]=setting(combat,_G["COMBAT_SETTING_SCT_"..name.."_ENABLED"],"0")
    end
    applySettings("damage",wanted("damage","damage") and X.db.combatNumbers and X.db.combatFilter=="Alle",specs)
    -- Native indicator also reports broken gear; do not hide that information.
    setReady("weapon",false,"ESO: Original-Warnung erhalten")
    -- Native loot includes stolen/pickpocketed items which the observer intentionally excludes.
    setReady("loot",false,"ESO: vollständiger Beuteverlauf erhalten")
end
-- Direct visual restyling of existing native controls. No new menu controls,
-- no replacing handlers, scenes, camera, tooltips or controller navigation.
local function safeRoot(global,manager)
    local c=_G[global]
    if c and (type(c)=="userdata" or type(c)=="table") and type(c.GetNamedChild)=="function" then return c end
    local m=_G[manager or ""]
    if type(m)=="table" then
        local ctrl=m.control or method(m,"GetControl")
        if ctrl and type(ctrl.GetNamedChild)=="function" then return ctrl end
    end
end
local rootDefs={
    compass={{"ZO_Compass","COMPASS"}},
    mainmenu={{"ZO_GamepadMainMenu","GAMEPAD_MAIN_MENU"},{"ZO_MainMenu_Gamepad","MAIN_MENU_GAMEPAD"},{"ZO_MainMenu","MAIN_MENU_KEYBOARD"},{"ZO_GameMenu_InGame"}},
    inventory={{"ZO_GamepadInventoryTopLevel","GAMEPAD_INVENTORY"},{"ZO_GamepadInventory"},{"ZO_PlayerInventory","PLAYER_INVENTORY"}},
    dungeon={{"ZO_GroupFinder_Gamepad_TopLevel","GROUP_FINDER_GAMEPAD"},{"ZO_GroupFinder_Keyboard_TopLevel","GROUP_FINDER_KEYBOARD"},{"ZO_GamepadLFG","GAMEPAD_GROUP_FINDER"},{"ZO_GamepadGroupFinder"},{"ZO_GroupFinder_Gamepad"},{"ZO_GroupList_Gamepad","GAMEPAD_GROUP_LIST"},{"ZO_GroupMenu_Gamepad","GAMEPAD_GROUP_MENU"},{"ZO_ActivityFinderRoot_Gamepad","GAMEPAD_ACTIVITY_FINDER_ROOT"},{"ZO_GroupFinder","GROUP_FINDER"}},
    dialog={{"ZO_GamepadInteract","GAMEPAD_INTERACT_WINDOW"},{"ZO_InteractWindow","INTERACT_WINDOW"},{"ZO_InteractWindow_Gamepad"}},
    npc={{"ZO_ReticleContainerInteract"}},
    character={{"ZO_GamepadCharacter","GAMEPAD_CHARACTER"},{"ZO_Character","CHARACTER_WINDOW"}},
    skills={{"ZO_GamepadSkills","GAMEPAD_SKILLS"},{"ZO_Skills","SKILLS_WINDOW"}},
    journal={{"ZO_QuestJournal_Gamepad","GAMEPAD_QUEST_JOURNAL"},{"ZO_QuestJournal","QUEST_JOURNAL"}},
    bank={{"ZO_GamepadBankingTopLevel","GAMEPAD_BANKING"},{"ZO_PlayerBank"}},
    store={{"ZO_GamepadStore","GAMEPAD_STORE_MANAGER"},{"ZO_StoreWindow","STORE_WINDOW"}},
    collections={{"ZO_GamepadCollections","GAMEPAD_COLLECTIONS_BOOK"},{"ZO_CollectionsBook","COLLECTIONS_BOOK"}},
    map={{"ZO_WorldMap","WORLD_MAP_MANAGER"}},
    craft={{"ZO_GamepadSmithing","GAMEPAD_SMITHING"},{"ZO_SmithingTopLevel","SMITHING"},{"ZO_GamepadEnchanting","GAMEPAD_ENCHANTING"},{"ZO_GamepadAlchemy","GAMEPAD_ALCHEMY"},{"ZO_GamepadProvisioner","GAMEPAD_PROVISIONER"}},
    mail={{"ZO_GamepadMailInbox","GAMEPAD_MAIL_INBOX"},{"ZO_MailInbox","MAIL_INBOX"}},
    achievements={{"ZO_Gamepad_Achievements","GAMEPAD_ACHIEVEMENTS"},{"ZO_Achievements","ACHIEVEMENTS"}},
    social={{"ZO_GamepadSocialMenu","GAMEPAD_SOCIAL_MENU"},{"ZO_FriendsList","FRIENDS_LIST"},{"ZO_ChatMenu_Gamepad","GAMEPAD_CHAT_MENU"}},
    guild={{"ZO_GamepadGuildHome","GAMEPAD_GUILD_HOME"},{"ZO_GuildHome","GUILD_HOME"}},
    help={{"ZO_Help_Root_Gamepad","HELP_ROOT_GAMEPAD"},{"ZO_Help","HELP"}},
}
X.nativeStyled={}
local function listEqual(a,b)
    if not a or not b or #a~=#b then return false end
    for i=1,#a do
        if type(a[i])=="number" and type(b[i])=="number" then if math.abs(a[i]-b[i])>.002 then return false end
        elseif a[i]~=b[i] then return false end
    end
    return true
end
local function values(c,getter)
    if type(c[getter])~="function" then return nil end
    local ok,a,b,d,e=pcall(c[getter],c)
    if not ok or a==nil then return nil end
    if b~=nil and d~=nil then return {a,b,d,e or 1}end
    return {a}
end
-- Per-property snapshots; restore only what the addon still owns. Never
-- overwrite a control's later externally changed values on rollback.
local function patch(c,key,getter,setter,target,requireReadback)
    if type(c[setter])~="function"then return false end
    local current=values(c,getter);if not current then return false end
    local rec=X.nativeStyled[c] or {key=key,props={}}
    if rec.key~=key then return false end
    local old=rec.props[setter]
    if old and not listEqual(current,old.applied) then
        -- A native scene changed the property since our last pass.
        rec.props[setter]=nil;old=nil
    end
    if old and listEqual(current,old.applied) and listEqual(target,old.target)then return true end
    if listEqual(current,target) then return old~=nil end
    local orig=old and old.original or current
    local ok,result=pcall(c[setter],c,unpack(target))
    if not ok or result==false then return false end
    local changed=values(c,getter)
    if not changed then pcall(c[setter],c,unpack(orig));return false end
    if listEqual(changed,current) then return old~=nil end
    if requireReadback and not listEqual(changed,target) then
        pcall(c[setter],c,unpack(current));return false
    end
    rec.props[setter]={getter=getter,original=orig,applied=changed,target=target}
    X.nativeStyled[c]=rec
    return true
end
local function original(c,setter,getter)
    local rec=X.nativeStyled[c];local p=rec and rec.props[setter]
    local cur=values(c,getter)
    if p and listEqual(cur,p.applied)then return p.original end
    return cur
end
local function restoreProp(c,rec,setter)
    local p=rec.props[setter];if not p then return end
    if listEqual(values(c,p.getter),p.applied) then pcall(c[setter],c,unpack(p.original))end
    rec.props[setter]=nil
end
local decor={BG="background",Bg="background",Background="background",Backdrop="background",PanelBackground="background",WindowBackground="background",
    Border="border",Frame="border",Edge="border",Divider="border",Separator="border",HeaderDivider="border",Header="title",Title="title",TitleLabel="title",TitleText="title",TopMungeOverlay="wash",BottomMungeOverlay="wash"}
local containers={"Center","Container","Header","Mask","Panel","Content","ListContainer","HeaderContainer","TopLevel","Inner","Main","NavigationContainer","ContentContainer"}
local function nativeArtSafe(c,role)
    if role~="background" or not X.db.nativePanelArt or X.db.theme~="Chronik" then return false end
    if type(c.GetTextureFileName)~="function" or type(c.SetTexture)~="function" then return false end
    local path=original(c,"SetTexture","GetTextureFileName")
    path=path and path[1]
    if type(path)~="string" or path==""then return false end
    local low=path:lower()
    if not low:find("esoui",1,true) or not (low:find("background",1,true) or low:find("panel",1,true) or low:find("window",1,true)) then return false end
    for _,bad in ipairs({"gradient","mask","fade","munge","alpha","icon","tab","selection","highlight","atlas","tooltip"})do if low:find(bad,1,true)then return false end end
    local w,h=method(c,"GetDimensions");if not w or not h or w<140 or h<100 then return false end
    if method(c,"GetResizeToFitFile")==true then return false end
    local l,r,t,b=method(c,"GetTextureCoords");if type(l)~="number" or type(r)~="number" or type(t)~="number" or type(b)~="number" or math.abs(l)>0.001 or math.abs(r-1)>.001 or math.abs(t)>.001 or math.abs(b-1)>.001 then return false end
    return true
end
local function styleControl(c,key,role)
    if not c then return false end
    local strength=X.Clamp(X.db.nativeSkinIntensity,0,100)/100
    local rec=X.nativeStyled[c]
    if strength<=0 then if rec then for setter in pairs(rec.props)do restoreProp(c,rec,setter)end;X.nativeStyled[c]=nil end;return false end
    local changed=false
    local getter,setter="GetColor","SetColor"
    if role=="background" and method(c,"GetType")~=CT_TEXTURE and type(c.GetCenterColor)=="function" and type(c.SetCenterColor)=="function" then getter,setter="GetCenterColor","SetCenterColor"end
    local col=original(c,setter,getter)
    if col and #col==4 then
        local tr,tg,tb=1,.84,.59
        if role=="background" then
            if setter=="SetCenterColor" then tr,tg,tb=.075,.046,.026 else tr,tg,tb=.68,.47,.29 end
        elseif role=="wash" then tr,tg,tb=.74,.53,.35
        elseif role=="border" then tr,tg,tb=.91,.67,.31 end
        local art=nativeArtSafe(c,role)
        if art then tr,tg,tb=1,1,1 end
        changed=patch(c,key,getter,setter,{col[1]+(tr-col[1])*strength,col[2]+(tg-col[2])*strength,col[3]+(tb-col[3])*strength,col[4]},true) or changed
        if role=="background" and setter=="SetCenterColor" then
            local edge=original(c,"SetEdgeColor","GetEdgeColor")
            if edge and #edge==4 then changed=patch(c,key,"GetEdgeColor","SetEdgeColor",{edge[1]+(.70-edge[1])*strength,edge[2]+(.48-edge[2])*strength,edge[3]+(.22-edge[3])*strength,edge[4]},true)or changed end
        end
        if art then
            changed=patch(c,key,"GetTextureFileName","SetTexture",{X.art.."chronik_native_panel.dds"},false)or changed
        elseif rec and rec.props.SetTexture then restoreProp(c,rec,"SetTexture")end
    end
    -- Use the original font size and retain its exact descriptor for restoration.
    -- No item labels, selected list rows or input fields are touched.
    if role=="title" and X.db.theme=="Chronik" and strength>=.5 and CT_LABEL~=nil and method(c,"GetType")==CT_LABEL then
        local f=original(c,"SetFont","GetFont");local size=method(c,"GetFontSize")
        if f and type(f[1])=="string" and f[1]~="" and type(size)=="number" and size>=12 and size<=72 then
            local font="$(ANTIQUE_FONT)|"..math.floor(size+.5).."|soft-shadow-thick"
            changed=patch(c,key,"GetFont","SetFont",{font},false)or changed
        end
    elseif rec and rec.props.SetFont then restoreProp(c,rec,"SetFont")end
    return changed
end
local function skinRoot(root,key,seen,shared)
    if not root then return 0 end
    local count,visited=0,{}
    local function walk(c,depth)
        if not c or visited[c] or depth>3 then return end
        visited[c]=true
        for n,role in pairs(decor)do
            local child=method(c,"GetNamedChild",n)
            if child and not seen[child] then seen[child]=true;if styleControl(child,key,role)then count=count+1;if shared then X.nativeStyled[child].shared=true end end end
        end
        for _,n in ipairs(containers)do walk(method(c,"GetNamedChild",n),depth+1)end
    end
    walk(root,0);return count
end
-- Native gamepad background fragments are shared across scenes. Assign them
-- to the current known scene, never leave inventory styling active in a
-- different native-only scene.
local function currentSkinKey()
    local scene=SCENE_MANAGER and method(SCENE_MANAGER,"GetCurrentScene")
    local name=scene and method(scene,"GetName")
    if type(name)~="string" then return nil end
    name=name:lower()
    local patterns={
        {"inventory","inventory"},{"mainmenugamepad","mainmenu"},{"gamemenuingame","mainmenu"},
        {"groupfinder","dungeon"},{"activityfinder","dungeon"},{"grouplist","dungeon"},{"groupmenu","dungeon"},
        {"interact","dialog"},{"character","character"},{"skills","skills"},{"questjournal","journal"},{"journal","journal"},
        {"bank","bank"},{"store","store"},{"collections","collections"},{"worldmap","map"},{"smith","craft"},{"enchant","craft"},{"alchemy","craft"},{"provision","craft"},
        {"mail","mail"},{"achievement","achievements"},{"guild","guild"},{"social","social"},{"friends","social"},{"help","help"}}
    for _,v in ipairs(patterns)do if name:find(v[1],1,true)then return v[2]end end
end
local function sharedPanels(key,seen)
    if not key or not X.WantsNativeSkin(key) then return 0 end
    local count=0
    for _,name in ipairs({"GAMEPAD_NAV_QUADRANT_1_BACKGROUND_FRAGMENT","GAMEPAD_NAV_QUADRANT_2_BACKGROUND_FRAGMENT","GAMEPAD_NAV_QUADRANT_3_BACKGROUND_FRAGMENT","GAMEPAD_NAV_QUADRANT_4_BACKGROUND_FRAGMENT"})do
        local fragment=_G[name]
        local c=type(fragment)=="table" and (fragment.control or method(fragment,"GetControl"))
        if c and not seen[c] then
            local kind=method(c,"GetType")
            if kind~=nil and (kind==CT_TEXTURE or kind==CT_BACKDROP) then
                seen[c]=true;if styleControl(c,key,"background")then count=count+1;X.nativeStyled[c].shared=true end
            else
                -- Only named static decorations below the shared native root.
                count=count+skinRoot(c,key,seen,true)
            end
        end
    end
    return count
end
function X.SyncNativeSkins()
    local activeKey=currentSkinKey()
    for c,rec in pairs(X.nativeStyled)do
        if X.db.nativeSkinIntensity<=0 or not X.WantsNativeSkin(rec.key) or rec.shared and rec.key~=activeKey then
            local setters={};for setter in pairs(rec.props)do setters[#setters+1]=setter end
            for _,setter in ipairs(setters)do restoreProp(c,rec,setter)end
            X.nativeStyled[c]=nil
        elseif not X.db.nativePanelArt and rec.props.SetTexture then restoreProp(c,rec,"SetTexture")end
    end
    local seen={}
    local sharedCount=sharedPanels(activeKey,seen)
    for key,defs in pairs(rootDefs)do
        local count=key==activeKey and sharedCount or 0
        if X.WantsNativeSkin(key)then
            local roots={}
            for _,def in ipairs(defs)do local root=safeRoot(def[1],def[2]);if root and not roots[root] then roots[root]=true;count=count+skinRoot(root,key,seen)end end
        end
        X.nativeStatus["skin_"..key]=count>0 and ("Original umgestaltet · "..count) or "Original unverändert"
    end
end
local function syncNativeHUD(force)
    if not X.db then return end
    if not X.hudReady or X.layoutPreview or X.recoveryPause or not X.HudShowing() then
        X.RestoreNativeHUD()
        -- Menu skins are independent of replacement ownership.
        if X.hudReady and not X.recoveryPause and (force~=false or not X.lastNativeSkin or X.Now()-X.lastNativeSkin>=1.5)then X.lastNativeSkin=X.Now();X.Try("Native Menügestaltung",X.SyncNativeSkins)end
        return
    end
    if next(X.rendering) then return end
    local now=X.Now()
    if force==false and X.lastSync and now-X.lastSync<.12 then return end
    X.lastSync=now
    -- Settings change only when needed. Forced on mode/layout changes.
    if force~=false or not X.lastNativeSettings or now-X.lastNativeSettings>=.75 then
        X.lastNativeSettings=now;syncSettings()
    end
    local n=tonumber(read(GetGroupSize)) or 0
    applyControls("target",wanted("target","target") and GetUnitPower and DoesUnitExist and read(DoesUnitExist,"reticleover")==true,collectNamed("ZO_TargetUnitFramereticleover"))
    applyControls("group",wanted("group","group") and GetGroupUnitTagByIndex and GetUnitPower and n>0 and n<=X.Clamp(X.db.groupLimit,1,6),groupControls(n))
    local bosses=activeBossCount()
    applyControls("boss",wanted("boss","boss") and X.db.bossHUD and bosses>0 and bosses<=2,collectNamed("ZO_BossBar"))
    local champion=read(IsUnitChampion,"player")
    local xpData=(champion and GetPlayerChampionXP and GetNumChampionXPInChampionPoint) or (not champion and GetUnitXP and GetUnitXPMax)
    applyControls("xp",wanted("xp","xp") and xpData~=nil,collectNamed("ZO_ExperienceBar"))
    -- These are interactive native UI or native notifications; never duplicate.
    setReady("npc",false,"ESO: Interaktionshinweis direkt gestaltet")
    setReady("dialog",false,"ESO: Dialogsteuerung bleibt nativ")
    setReady("sceneinfo",false,"ESO: Menüstatus bleibt nativ")
    setReady("notice",false,"ESO: Originalmeldungen bleiben nativ")
    setReady("cooldowns",false,"Cooldowns direkt in der Aktionsleiste")
    local scene=SCENE_MANAGER and method(SCENE_MANAGER,"GetCurrentScene");local name=scene and method(scene,"GetName")
    if force~=false or name~=X.lastNativeScene or not X.lastNativeSkin or now-X.lastNativeSkin>=1.5 then
        X.lastNativeScene=name;X.lastNativeSkin=now;X.Try("Native Menügestaltung",X.SyncNativeSkins)
    end
end
function X.SyncNativeHUD(force)
    local ok,err=pcall(syncNativeHUD,force)
    if not ok then X.Report("Native HUD",err);X.RestoreNativeHUD("ESO: Synchronisierungsfehler")end
end
-- 8.1 migration: recover settings that may already be OFF from an older
-- release. Only the exact settings previously owned by XBuild are touched.
function X.RecoverHUDSettings(explicit)
    if not X.db then return false end
    local migration=explicit or X.db.hudRecoveryRevision~=1
    if not explicit then X.RestoreNativeHUD("ESO: Sitzungswechsel")end
    local journal=X.db.nativeRecoverySettings
    if not migration and not next(journal or {}) then return true end
    X.RestoreNativeHUD("ESO: HUD-Reparatur")
    local specs={
        {SETTING_TYPE_UI,UI_SETTING_SHOW_ACTION_BAR,ACTION_BAR_SETTING_CHOICE_OFF,ACTION_BAR_SETTING_CHOICE_ON},
        {SETTING_TYPE_UI,UI_SETTING_SHOW_RESOURCE_BARS,RESOURCE_BARS_SETTING_CHOICE_DONT_SHOW,RESOURCE_BARS_SETTING_CHOICE_ALWAYS_SHOW},
        {SETTING_TYPE_UI,UI_SETTING_SHOW_QUEST_TRACKER,"0","1"},
        {SETTING_TYPE_UI,UI_SETTING_SHOW_QUEST_BESTOWER_INDICATORS,"0","1"},
        {SETTING_TYPE_BUFFS,BUFFS_SETTING_BUFFS_ENABLED_FOR_SELF,"0","1"},
        {SETTING_TYPE_BUFFS,BUFFS_SETTING_DEBUFFS_ENABLED_FOR_SELF,"0","1"},
        {SETTING_TYPE_BUFFS,BUFFS_SETTING_BUFFS_ENABLED_FOR_TARGET,"0","1"},
        {SETTING_TYPE_BUFFS,BUFFS_SETTING_DEBUFFS_ENABLED_FOR_TARGET,"0","1"},
    }
    for _,name in ipairs({"INCOMING_DAMAGE","INCOMING_DOT","INCOMING_HEALING","INCOMING_HOT","OUTGOING_DAMAGE","OUTGOING_DOT","OUTGOING_HEALING","OUTGOING_HOT","OUTGOING_PET_DAMAGE","OUTGOING_PET_DOT","OUTGOING_PET_HEALING","OUTGOING_PET_HOT"})do
        specs[#specs+1]={SETTING_TYPE_COMBAT,_G["COMBAT_SETTING_SCT_"..name.."_ENABLED"],"0","1"}
    end
    local retry=false
    for _,v in ipairs(specs)do
        if v[1]~=nil and v[2]~=nil and v[3]~=nil and v[4]~=nil then
            local k=journalKey(v[1],v[2]);local entry=journal and journal[k]
            if migration or entry then
                local current=read(GetSetting,v[1],v[2])
                local restore=migration and v[4] or type(entry)=="table" and entry.original
                if restore==nil or same(restore,v[3])then restore=v[4]end
                if current==nil then retry=true
                elseif same(current,v[3]) then
                    local option=SETTINGS_SET_OPTION_SAVE_TO_PERSISTED_DATA
                    if option==nil then option=SETTINGS_SET_OPTION_DO_NOT_SAVE_TO_PERSISTED_DATA end
                    if option~=nil and type(SetSetting)=="function" then pcall(SetSetting,v[1],v[2],tostring(restore),option)end
                    if not same(read(GetSetting,v[1],v[2]),restore)then retry=true elseif journal then journal[k]=nil end
                elseif journal then journal[k]=nil end
            end
        end
    end
    if not retry then X.db.hudRecoveryRevision=1 end
    return not retry
end
function X.RecoverHUDLayout(explicit)
    if not X.db or not explicit and X.db.hudLayoutRecovery==1 then return end
    local d=X.db
    d.hud=true;d.preview=false;d.uiMode="Chronik";d.replaceNative=true;d.combatFocus=false
    if d.theme=="ESO" or not d.layouts[d.theme] then d.theme="Chronik" end
    d.clockEnabled=true;d.targetResources=true;d.weaponFX=true;d.bossHUD=true
    d.combatNumbers=true
    d.miniPointer=true;d.miniCompass=true;d.miniQuests=true;d.questIcons=true;d.questCustom=true
    local essentials={"player","target","front","back","buffs","debuffs","quest","group","boss","xp","weapon","mini","quickslot","damage","alert"}
    local function layout(l,theme)
        if type(l)~="table"then return end
        local defaults=X.DefaultLayout(theme)
        for _,id in ipairs(essentials)do
            if type(l[id])~="table"then l[id]=X.Copy(defaults[id])end
            local p=l[id];p.show=true;p.visibility="Immer"
            p.opacity=X.Clamp(p.opacity or 100,15,100);p.scale=X.Clamp(p.scale or .70,.40,2.4)
            p.x=X.Clamp(p.x or defaults[id].x,0,1);p.y=X.Clamp(p.y or defaults[id].y,0,1)
        end
    end
    for theme,l in pairs(d.layouts)do layout(l,theme)end
    for theme,bucket in pairs(d.layoutProfiles)do if type(bucket)=="table"then for _,l in pairs(bucket)do layout(l,theme)end end end
    d.hudLayoutRecovery=1
end
function X.RefreshHUDNow()
    if not X.hudReady or X.layoutPreview or not X.HudShowing()then return end
    X.Try("Sofort-HUD",X.UpdateCombat);X.Try("Sofort-Gruppe",X.UpdateSlowHUD);X.Try("Sofort-Boss",X.UpdateBoss)
    X.Try("Sofort-XP",X.UpdateXP);X.Try("Sofort-Kampfzahlen",X.UpdateDamage);X.Try("Sofort-Minimap",X.UpdateMini)
end
function X.RecoverHUD()
    if not X.db then return end
    X.recoveryPause=true;X.faultBackoff={}
    if X.EndLayoutPreview then X.EndLayoutPreview(true)end
    X.RecoverHUDLayout(true);local ok=X.RecoverHUDSettings(true)
    X.recoveryPause=false;X.Try("HUD-Layout",X.ApplyLayout);X.Try("HUD-Design",X.PaintTheme)
    X.SyncNativeHUD();X.RefreshHUDNow()
    X.Say(ok and "HUD wieder aktiviert. Nur bestätigte Ersatzanzeigen übernehmen." or "HUD wieder aktiviert; einzelne Original-Einstellungen konnten nicht bestätigt werden. Bitte ESO-Kampfoptionen prüfen.")
end
function X.SetUIMode(mode)
    if mode~="ESO" and mode~="Chronik" and mode~="Hybrid" then return end
    X.db.uiMode=mode
    if mode=="ESO" then
        if X.RestoreQuestWindow then X.RestoreQuestWindow()end
        if X.db.theme~="ESO" then X.db.lastCustomTheme=X.db.theme end
        X.SetTheme("ESO")
        if X.EndLayoutPreview then X.EndLayoutPreview(true)end
        for _,f in pairs(X.frames)do f.root:SetHidden(true)end
    else
        X.db.replaceNative=true
        X.SetTheme(mode=="Chronik" and "Chronik" or (X.db.theme=="ESO" and (X.db.lastCustomTheme or "Chronik") or X.db.theme))
    end
    X.SyncNativeHUD()
    if mode~="ESO" then X.RefreshHUDNow()end
    if X.UpdateGraphics then X.UpdateGraphics(true)end
end
function X.SetHybridChoice(key,value)
    X.db.uiChoices[key]=value==true;X.db.replaceNative=true
    if X.db.uiMode~="Hybrid" then X.SetUIMode("Hybrid")else X.SyncNativeHUD()end
end

function X.SetNativeSkinChoice(key,value)
    X.db.nativeSkins[key]=value==true
    if X.db.uiMode~="Hybrid" then X.SetUIMode("Hybrid")else X.SyncNativeHUD()end
    if key=="questmarkers" and X.QueueFloatingMarkers then X.QueueFloatingMarkers()end
end
