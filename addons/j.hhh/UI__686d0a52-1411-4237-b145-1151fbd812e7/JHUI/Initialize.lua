local M=MyUIMover
M.DefaultFrames={
		ZO_PlayerAttributeHealth	="Player Health",
		ZO_PlayerAttributeSiegeHealth="Siege Health",
		ZO_PlayerAttributeMagicka	="Player Magicka",
		ZO_PlayerAttributeStamina	="Player Stamina",
		ZO_PlayerProgress			="Player Progress",
		ZO_HUDEquipmentStatus		="Equipment Status",
		ZO_SynergyTopLevelContainer	="Synergy",
		JHUI_CompassAnchor			="Compass Frame",
		-- Target follows the compass/boss stack.
		ZO_ActionBar1			="Action Bar",
		ZO_FocusedQuestTrackerPanel	="Quest Tracker",
		ZO_PlayerToPlayerAreaPromptContainer	="Player to Player prompt",
		ZO_CenterScreenAnnounce		="Center Screen Announce",
		ZO_HUDInfamyMeter			="Infamy Meter",
		ZO_HUDTelvarMeter			="Telvar Meter",
		ZO_ObjectiveCaptureMeter	="Objective Capture Meter",
		ZO_LootHistoryControl_Keyboard="Loot history",
		ZO_RamTopLevel			="AvA Ram",
		ZO_Subtitles			="Subtitles",
		ZO_BuffDebuffTopLevelSelfContainerContainer1="Buff / Debuff",
		ZO_EndDunHUDTrackerContainer="Endless Archive",
		ZO_BattlegroundHUDFragmentTopLevelBattlegroundScoreHud="Battleground Score HUD",
		}
-- Boss bar follows the compass; no independent saved anchor.
M.DefaultFrames.JHUI_PenetrationTracker="Penetration"
M.DefaultFrames.JHUI_CriticalDamageTracker="Critical Damage"
M.DefaultFrames.ZO_LootHistoryControl_Gamepad="Loot History"
M.DefaultFrames.JHUI_Samurai_NOTI_1="Samurai Notifications"
M.DefaultFrames.JHUI_Samurai_TIMED_ALERT="Samurai Timers"
local trackerNames={"ZO_FocusedQuestTrackerPanel","ZO_BattlegroundHUDFragmentTopLevelBattlegroundScoreHud","ZO_EndDunHUDTrackerContainer"}
local function applyPosition(c,a)
    if not c or type(a)~="table" or not a[3] or not a[4] then return end
    local valid,point,relative,relativePoint,x,y=c:GetAnchor(0)
    if valid and point==a[1] and relative==GuiRoot and relativePoint==a[2] and math.abs((x or 0)-a[3])<0.1 and math.abs((y or 0)-a[4])<0.1 and c:GetNumAnchors()==1 then return end
    c:ClearAnchors(); c:SetAnchor(a[1],GuiRoot,a[2],a[3],a[4])
end
local function scale(c,s) if c and c.SetScale and c:GetScale()~=s then c:SetScale(s) end end
local function safe(fn,...) if fn then local ok,err=pcall(fn,...); if not ok and not M.lastError then M.lastError=err; if d then d("JH UI: "..tostring(err)) end end end end
function M.ApplyLayout()
    if not M.Vars or (M.FrameEditor and M.FrameEditor.active) then return end
    if not M.Vars.MyUI_AlternativeActive then safe(M.AttributeWidth and M.AttributeWidth.Apply) end
    safe(M.HideNativeAttributes)
    if JHUI_JoGroup and JHUI_JoGroup.savedVars then safe(JHUI_JoGroup.ApplyNativeFrames) end
    safe(M.ApplyTargetWidth)
    safe(M.ApplyCompassWidth)
    for _,name in ipairs(trackerNames) do scale(_G[name],0.8) end
    scale(ZO_PlayerToPlayerAreaPromptContainer,0.8)
    safe(M.NPCInteraction and M.NPCInteraction.Apply)
    safe(M.MyUIChatLayout and M.MyUIChatLayout.Apply)
    for name in pairs(M.DefaultFrames) do
        if not (M.Vars.MyUI_AlternativeActive and (name=="ZO_PlayerAttributeHealth" or name=="ZO_PlayerAttributeMagicka" or name=="ZO_PlayerAttributeStamina")) and name~="ZO_FocusedQuestTrackerPanel" and name~="ZO_BattlegroundHUDFragmentTopLevelBattlegroundScoreHud" and name~="ZO_EndDunHUDTrackerContainer" then safe(applyPosition,_G[name],M.Vars[name]) end
    end
    safe(applyPosition,ZO_ActiveCombatTips,M.Vars.ZO_ActiveCombatTips)
    local shared=ZO_HUDTrackers
    if shared then safe(applyPosition,shared,M.Vars.MyUI_TrackerCombined)
    else for _,name in ipairs(trackerNames) do safe(applyPosition,_G[name],M.Vars.MyUI_TrackerCombined) end end
    safe(M.InstallValues)
    safe(M.ApplyBossStackLayout)
end
local function initialize()
    local account=type(GetDisplayName)=="function" and tostring(GetDisplayName() or ""):lower():gsub("^@","") or ""
    if account~="jh20405270" then return end
    EVENT_MANAGER:UnregisterForEvent("MyUIMoverInit",EVENT_PLAYER_ACTIVATED)
    M.Vars=ZO_SavedVars:NewAccountWide("MyUIMoverVars",1,nil,{})
    M.Vars.MyUI_AlternativeActive=false -- runtime flag; never trust the previous session
    M.GamepadMode=M.IsGamepad()
    for _,fn in ipairs(M.modules) do safe(fn) end
    safe(M.AttributeWidth and M.AttributeWidth.StartGuard)
    M.modulesReady=true
    safe(M.OnModulesReady)
    if SLASH_COMMANDS then SLASH_COMMANDS["/myuimover"]=function() M.StartMoveFramesFromChat() end end
    M.ApplyLayout()
    if zo_callLater then zo_callLater(M.ApplyLayout, 1000) end
    EVENT_MANAGER:RegisterForUpdate("MyUIMoverLayout",250,M.ApplyLayout)
end
EVENT_MANAGER:RegisterForEvent("MyUIMoverInit",EVENT_PLAYER_ACTIVATED,initialize)
