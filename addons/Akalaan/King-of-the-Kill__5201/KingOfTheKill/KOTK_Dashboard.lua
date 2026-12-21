KingOfTheKill = KingOfTheKill or {}
local KOTK = KingOfTheKill
local INTERNAL = (KOTK._TakeInternal and KOTK._TakeInternal()) or {}
local function GetMvpArchetypeTitle(roleOrStats, isFr)
    local role = roleOrStats
    if type(roleOrStats) == "table" then
        local dn = tonumber(roleOrStats.done) or 0
        local hl = tonumber(roleOrStats.heal) or 0
        local tk = tonumber(roleOrStats.taken) or 0
        if hl >= dn and hl >= tk and hl > 0 then role = "ORACLE"
        elseif tk > dn and tk > hl and tk > 0 then role = "GUARDIAN"
        elseif dn > 0 then role = "WARLORD"
        end
    end
    if role == "WARLORD" then return isFr and "SEIGNEUR DE GUERRE" or "WARLORD"
    elseif role == "ORACLE" then return isFr and "ORACLE BIENFAISANT" or "BLESSED ORACLE"
    elseif role == "GUARDIAN" then return isFr and "GARDIEN IMMORTEL" or "IMMORTAL GUARDIAN"
    end
    return isFr and "COMBATTANT PVP" or "PVP COMBATANT"
end
local isFr = (GetCVar("language.2") == "fr")
local function EnsureSharedBackBtn()
  if not KOTKSharedBackBtn and KOTKMainWindow then
    local b = WINDOW_MANAGER:CreateControlFromVirtual("KOTKSharedBackBtn", KOTKMainWindow, "ZO_DefaultButton")
    b:SetDimensions(145, 30); b:SetAnchor(TOPLEFT, KOTKMainWindow, TOPLEFT, 20, 52)
    b:SetHandler("OnClicked", function() KOTK.SharedView = nil; KOTK.SwitchTab(1) end)
    KOTKMainWindow:SetHandler("OnHide", function() statsSubTab = 1; if KOTK.SharedView ~= nil or KOTK.SharedDaily ~= nil then KOTK.SharedView = nil; KOTK.SharedDaily = nil; currentTab = 1 end end)
  end
  return KOTKSharedBackBtn
end

local function EnsureSharedOwnerHeader()
  if not KOTKSharedHeaderLbl and KOTKMainWindow then
    local lbl = WINDOW_MANAGER:CreateControl("KOTKSharedHeaderLbl", KOTKMainWindow, CT_LABEL)
    lbl:SetFont("ZoFontWinH4"); lbl:SetColor(1, 0.84, 0, 1); lbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    lbl:SetWidth(520); lbl:SetMaxLineCount(1); lbl:SetAnchor(TOPRIGHT, KOTKMainWindow, TOPRIGHT, -52, 18)
  end
  return KOTKSharedHeaderLbl
end

local mmrGuidePanel = nil
local function EnsureMmrGuidePanel()
  if mmrGuidePanel then return mmrGuidePanel end
  local p = WINDOW_MANAGER:CreateControl("KOTKMmrGuidePanel", KOTKMainWindowContentArea, CT_CONTROL)
  p:ClearAnchors(); p:SetAnchor(TOPLEFT, KOTKMainWindowContentArea, TOPLEFT, 0, 34); p:SetAnchor(BOTTOMRIGHT, KOTKMainWindowContentArea, BOTTOMRIGHT, 0, 0)
  local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", p, CT_BACKDROP)
  bg:SetAnchorFill(); bg:SetCenterColor(0.07,0.09,0.13,0.92); bg:SetEdgeColor(0.85,0.65,0.2,0.75); bg:SetEdgeTexture("",1,1,1)
  local title = WINDOW_MANAGER:CreateControl("$(parent)Title", p, CT_LABEL)
  title:SetFont("ZoFontWinH2"); title:SetColor(1,0.84,0,1); title:SetAnchor(TOPLEFT, p, TOPLEFT, 18, 10)
  local formula = WINDOW_MANAGER:CreateControl("$(parent)Formula", p, CT_LABEL)
  formula:SetFont("ZoFontGameBold"); formula:SetColor(0.92,0.92,0.92,1); formula:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
  formula:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 6); formula:SetAnchor(TOPRIGHT, p, TOPRIGHT, -18, 52)
  local rolesHdr = WINDOW_MANAGER:CreateControl("$(parent)RolesHdr", p, CT_LABEL)
  rolesHdr:SetFont("ZoFontWinH3"); rolesHdr:SetColor(0,1,0.53,1); rolesHdr:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
  rolesHdr:SetAnchor(TOPLEFT, formula, BOTTOMLEFT, 0, 12)
  local rolesBody = WINDOW_MANAGER:CreateControl("$(parent)RolesBody", p, CT_LABEL)
  rolesBody:SetFont("ZoFontGameBold"); rolesBody:SetColor(0.9,0.9,0.9,1); rolesBody:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
  rolesBody:SetAnchor(TOPLEFT, rolesHdr, BOTTOMLEFT, 0, 6); rolesBody:SetWidth(700)
  p.title = title; p.formula = formula; p.rolesHdr = rolesHdr; p.rolesBody = rolesBody
  mmrGuidePanel = p
  return p
end

local GetSV
local MEDAL_MMR_BONUS = {
  T_FB=60, T_2X=80, T_3X=180, T_4X=350, T_5X=600, T_6X=1000, T_7X=1500, T_8X=2200,
  S_5=100, S_10=250, S_15=800, S_20=1100, S_25=1500, S_30=2000, S_50=3500, S_70=6000
}
local function ComputeSmartMMR(p)
  local base = (p.k or 0) * 100 + (p.a or 0) * 45 - (p.d or 0) * 60
  local rolePts = ((p.dn or 0) / 10000) * 1.0 + ((p.hl or 0) / 10000) * 1.35 + ((p.tk or 0) / 10000) * 1.25
  return math.max(0, math.floor(base + rolePts + (p.imp or 0)))
end

function KOTK.ShowSessionMVP(silent)
  local sv = GetSV()
  local isFr = (sv and sv.language == "fr")
  local sd = KOTK.SessionData or {kills=0,deaths=0,assists=0,done=0,heal=0,taken=0,impactPts=0}
  local pi = ((GetClassIcon and GetClassIcon(GetUnitClassId("player"))) or select(7, GetClassInfo(GetUnitClassId("player"))) or select(8, GetClassInfo(GetUnitClassId("player")))) or "EsoUI/Art/Campaign/campaign_tabIcon_emperor_up.dds"
  local roster = {{ name = GetDisplayName(), char = zo_strformat(SI_UNIT_NAME, GetUnitName("player") or ""), icon = pi, classId = GetUnitClassId("player"), k = sd.kills or 0, d = sd.deaths or 0, a = sd.assists or 0, dn = sd.done or 0, hl = sd.heal or 0, tk = sd.taken or 0, imp = sd.impactPts or 0 }}
  for i = 1, GetGroupSize() do
    local u = GetGroupUnitTagByIndex(i)
    if u and not AreUnitsEqual("player", u) and IsUnitOnline(u) then
      local mn = GetUnitDisplayName(u)
      local gd = KOTK.GroupData and (KOTK.GroupData[mn] or KOTK.GroupData[string.lower(mn)])
      if gd then
        local ci = ((GetClassIcon and GetClassIcon(GetUnitClassId(u))) or select(7, GetClassInfo(GetUnitClassId(u))) or select(8, GetClassInfo(GetUnitClassId(u)))) or "EsoUI/Art/Campaign/campaign_tabIcon_emperor_up.dds"
        table.insert(roster, { name = mn, char = zo_strformat(SI_UNIT_NAME, GetUnitName(u)), icon = ci, classId = GetUnitClassId(u), k = gd.kills or 0, d = gd.deaths or 0, a = gd.assists or 0, dn = gd.done or 0, hl = gd.heal or 0, tk = gd.taken or 0, imp = gd.impactPts or 0 })
      end
    end
  end
  for _, p in ipairs(roster) do p.mmr = ComputeSmartMMR(p) end
  table.sort(roster, function(a, b) return a.mmr > b.mmr end)
  local mvp = roster[1]
  if not mvp then return end
  local dpsScore = (mvp.k * 100) + (mvp.dn / 10000) + mvp.imp
  local healScore = (mvp.hl / 10000) * 1.35 + (mvp.a * 45)
  local tankScore = (mvp.tk / 10000) * 1.25
  local roleTitle = isFr and "SEIGNEUR DE GUERRE (CARNAGE & IMPACT)" or "WARLORD (CARNAGE & IMPACT)"
  if healScore > dpsScore and healScore >= tankScore then roleTitle = isFr and "ORACLE BIENFAISANT (SOUTIEN VITAL)" or "BLESSED ORACLE (VITAL SUPPORT)"
  elseif tankScore > dpsScore and tankScore > healScore then roleTitle = isFr and "GARDIEN IMMORTEL (LIGNE DE FRONT)" or "IMMORTAL GUARDIAN (FRONTLINE)" end
  local fmt = KOTK.FormatNumber or tostring
  local subLine = string.format("%s\n|c00FF88MMR: %d pts|r  |  Kills: %d  |  Assists: %d  |  Dmg: %s  |  Heal: %s  |  Tank: %s", roleTitle, mvp.mmr, mvp.k, mvp.a, fmt(mvp.dn), fmt(mvp.hl), fmt(mvp.tk))
  if not silent and KOTKMvpUI then
    KOTKMvpUIIcon:SetTexture(mvp.icon); KOTKMvpUIHeader:SetText(isFr and "- MVP DE LA SESSION -" or "- SESSION MVP -")
    KOTKMvpUIWinner:SetText(mvp.name .. " (" .. mvp.char .. ")"); KOTKMvpUIDetails:SetText(subLine)
    KOTKMvpUI:SetAlpha(0); KOTKMvpUI:SetScale(0.75); KOTKMvpUI:SetHidden(false); if KOTK.TriggerKillBorderAura then KOTK.TriggerKillBorderAura(0, 70) end
    PlaySound(SOUNDS.EMPEROR_CORONATED_ALDMERI or SOUNDS.LEVEL_UP)
    local st = GetGameTimeMilliseconds()
    EVENT_MANAGER:UnregisterForUpdate("KOTKMvpAnim")
    EVENT_MANAGER:RegisterForUpdate("KOTKMvpAnim", 25, function()
      local el = GetGameTimeMilliseconds() - st
      if el < 350 then local p = el/350; KOTKMvpUI:SetAlpha(p); KOTKMvpUI:SetScale(0.75 + 0.28*p)
      elseif el < 550 then local p = (el-350)/200; KOTKMvpUI:SetAlpha(1); KOTKMvpUI:SetScale(1.03 - 0.03*p)
      elseif el < 6200 then KOTKMvpUI:SetAlpha(1); KOTKMvpUI:SetScale(1.0)
      elseif el < 7000 then KOTKMvpUI:SetAlpha(1 - (el-6200)/800)
      else EVENT_MANAGER:UnregisterForUpdate("KOTKMvpAnim"); KOTKMvpUI:SetHidden(true) end
    end)
  end
  if not silent then d(string.format("|cFFD700[KOTK MVP]|r %s (%s) — MMR: %d pts (%s)", mvp.name, mvp.char, mvp.mmr, roleTitle)) end
  return mvp, roleTitle
end
local sessionStats = { kills = 0, assists = 0, captures = 0, streak = 0 }
local currentTab, currentMedalPage, selectedMedalIndex, groupSortKey = 1, 1, 1, "k"
local rowPool, cardPool, detailPanel = {}, {}, nil
local KOTK_LINK_TYPE = "kotkstats"
local MEDAL_CATALOG = {
  { key="T_FB", tKey="T_FB", svKey="iconFirstBlood", descEn="First killing blow.", descFr="Premier coup de grâce." },
  { key="T_2X", tKey="T_2X", svKey="iconDouble", descEn="2 rapid kills.", descFr="2 kills rapides." },
  { key="T_3X", tKey="T_3X", svKey="iconTriple", descEn="3 rapid kills.", descFr="3 kills rapides." },
  { key="T_4X", tKey="T_4X", svKey="iconQuadra", descEn="4 rapid kills.", descFr="4 kills rapides." },
  { key="T_5X", tKey="T_5X", svKey="iconPenta", descEn="5 rapid kills.", descFr="5 kills rapides." },
  { key="T_6X", tKey="T_6X", svKey="iconSuper", descEn="6 rapid kills.", descFr="6 kills rapides." },
  { key="T_7X", tKey="T_7X", svKey="iconMega", descEn="7 rapid kills.", descFr="7 kills rapides." },
  { key="T_8X", tKey="T_8X", svKey="iconChain", descEn="8+ rapid kills.", descFr="8+ kills rapides." },
  { key="S_5", tKey="S_5", svKey="iconStreak5", descEn="5 kills streak.", descFr="5 kills sans mourir." },
  { key="S_6", tKey="S_6", svKey="iconStreak6", descEn="6 kills streak.", descFr="6 kills sans mourir." },
  { key="S_7", tKey="S_7", svKey="iconStreak7", descEn="7 kills streak.", descFr="7 kills sans mourir." },
  { key="S_8", tKey="S_8", svKey="iconStreak8", descEn="8 kills streak.", descFr="8 kills sans mourir." },
  { key="S_9", tKey="S_9", svKey="iconStreak9", descEn="9 kills streak.", descFr="9 kills sans mourir." },
  { key="S_10", tKey="S_10", svKey="iconStreak10", descEn="10 kills streak.", descFr="10 kills sans mourir." },
  { key="S_11", tKey="S_11", svKey="iconStreak11", descEn="11 kills streak.", descFr="11 kills sans mourir." },
  { key="S_12", tKey="S_12", svKey="iconStreak12", descEn="12 kills streak.", descFr="12 kills sans mourir." },
  { key="S_13", tKey="S_13", svKey="iconStreak13", descEn="13 kills streak.", descFr="13 kills sans mourir." },
  { key="S_14", tKey="S_14", svKey="iconStreak14", descEn="14 kills streak.", descFr="14 kills sans mourir." },
  { key="S_15", tKey="S_15", svKey="iconStreak15", descEn="15 kills (NUKE).", descFr="15 kills (NUKE)." },
  { key="S_16", tKey="S_16", svKey="iconStreak16", descEn="16 kills streak.", descFr="16 kills sans mourir." },
  { key="S_17", tKey="S_17", svKey="iconStreak17", descEn="17 kills streak.", descFr="17 kills sans mourir." },
  { key="S_18", tKey="S_18", svKey="iconStreak18", descEn="18 kills streak.", descFr="18 kills sans mourir." },
  { key="S_19", tKey="S_19", svKey="iconStreak19", descEn="19 kills streak.", descFr="19 kills sans mourir." },
  { key="S_20", tKey="S_20", svKey="iconStreak20", descEn="20 kills streak.", descFr="20 kills sans mourir." },
  { key="S_21", tKey="S_21", svKey="iconStreak21", descEn="21 kills streak.", descFr="21 kills sans mourir." },
  { key="S_22", tKey="S_22", svKey="iconStreak22", descEn="22 kills streak.", descFr="22 kills sans mourir." },
  { key="S_23", tKey="S_23", svKey="iconStreak23", descEn="23 kills streak.", descFr="23 kills sans mourir." },
  { key="S_24", tKey="S_24", svKey="iconStreak24", descEn="24 kills streak.", descFr="24 kills sans mourir." },
  { key="S_25", tKey="S_25", svKey="iconStreak25", descEn="25 kills streak.", descFr="25 kills sans mourir." },
  { key="S_26", tKey="S_26", svKey="iconStreak26", descEn="26 kills streak.", descFr="26 kills sans mourir." },
  { key="S_27", tKey="S_27", svKey="iconStreak27", descEn="27 kills streak.", descFr="27 kills sans mourir." },
  { key="S_28", tKey="S_28", svKey="iconStreak28", descEn="28 kills streak.", descFr="28 kills sans mourir." },
  { key="S_29", tKey="S_29", svKey="iconStreak29", descEn="29 kills streak.", descFr="29 kills sans mourir." },
  { key="S_30", tKey="S_30", svKey="iconStreak30", descEn="Secret Set (1/2).", descFr="Set Secret (1/2)." },
  { key="S_50", tKey="S_50", svKey="iconStreak50", descEn="Secret Set (2/2).", descFr="Set Secret (2/2)." },
  { key="S_70", tKey="S_70", svKey="iconStreak70", descEn="70 kills streak.", descFr="70 kills sans mourir." }
}

GetSV = function() return (INTERNAL.GetActiveSV and INTERNAL.GetActiveSV()) or KingOfTheKillVars or KingOfTheKillDEVVars or KingOfTheKillDevSV or KingOfTheKillPublicSV or { language = (GetCVar("language.2") == "fr" and "fr" or "en") } end
local function RefreshLangFlag() local s = GetSV(); isFr = (s and s.language == "fr") or (not s and GetCVar("language.2") == "fr") end

function KOTK.ResetHudCounters() if KOTK.ResetInternalStreaks then KOTK.ResetInternalStreaks() end; sessionStats = { kills = 0, assists = 0, captures = 0, streak = 0 } end

function KOTK.UpdateHudDisplay(s)
  local sv = GetSV()
  local isFr = (sv and sv.language == "fr")
  if s ~= nil then sessionStats.streak = s end
  if KOTKMainWindowTitle then KOTKMainWindowTitle:SetText(isFr and "KING OF THE KILL — CENTRE DE COMMANDEMENT PVP" or "KING OF THE KILL — PVP COMMAND CENTER") end
  if KOTKMainWindowResetBtn then KOTKMainWindowResetBtn:SetText(isFr and "Réinitialiser" or "Reset") end
  if KOTKMainWindowShareBtn then local hideSh = (currentTab ~= 2) or (statsSubTab == 3) or (KOTK.SharedView ~= nil) or (KOTK.SharedDaily ~= nil); KOTKMainWindowShareBtn:SetHidden(hideSh); KOTKMainWindowShareBtn:SetText((statsSubTab == 2) and (isFr and "Partager stats du jour" or "Share Daily Stats") or (isFr and "Partager mes exploits" or "Share Stats")) end
  if KOTKMainWindowTabMmr then KOTKMainWindowTabMmr:SetText(isFr and "INFO MMR & RÔLES" or "MMR & ROLES") end; if KOTKMainWindowTabDaily then KOTKMainWindowTabDaily:SetText(isFr and "STATS DU JOUR" or "DAILY STATS") end; 
  if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetText(isFr and "Valider MVP" or "Submit MVP") end
  if not KOTKLiveHud then return end
  if sv and sv.hudEnabled == false then KOTKLiveHud:SetHidden(true) return end
  KOTKLiveHud:SetHidden(false)
  KOTKLiveHud:SetScale((sv and sv.hudScale or 100)/100)
  if sv and sv.hudX and sv.hudY then
    KOTKLiveHud:ClearAnchors()
    if sv.hudCentered then KOTKLiveHud:SetAnchor(CENTER, GuiRoot, CENTER, sv.hudX, sv.hudY) else KOTKLiveHud:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.hudX, sv.hudY) end
  end
  KOTKLiveHud:SetAlpha(1)
  local aVal = (sv and sv.hudAlpha ~= nil) and (sv.hudAlpha / 100) or 0.9
  for i = 1, KOTKLiveHud:GetNumChildren() do
    local ch = KOTKLiveHud:GetChild(i)
    if ch and ch:GetType() == CT_BACKDROP then
      ch:SetAlpha(aVal)
      ch:SetCenterColor(0.05, 0.06, 0.09, 0.88 * aVal)
      ch:SetEdgeColor(0.85, 0.68, 0.20, 0.90 * aVal)
    end
  end
  KOTKLiveHud:SetMovable(not (sv and sv.hudLocked == true))
  if KOTKLiveHudKillsLbl then KOTKLiveHudKillsLbl:SetText(isFr and "KILLS LIVE" or "LIVE KILLS") end; if KOTKLiveHudStreakLbl then KOTKLiveHudStreakLbl:SetText(isFr and "SÉRIE LIVE" or "LIVE STREAK") end; if KOTKLiveHudAssistsLbl then KOTKLiveHudAssistsLbl:SetText("ASSISTS (BG)") end
  local sd = KOTK.SessionData or sessionStats
  KOTKLiveHudKillsVal:SetText(tostring(sd.kills or sessionStats.kills))
  KOTKLiveHudStreakVal:SetText(tostring(sessionStats.streak or 0))
  KOTKLiveHudAssistsVal:SetText(tostring(sd.assists or sessionStats.assists))
  if KOTKLiveHudCurrencyVal and KOTKLiveHudCurrencyLbl then
    local fmt = KOTK.FormatNumber or tostring
    if IsInImperialCity() then KOTKLiveHudCurrencyLbl:SetText("TEL VAR"); KOTKLiveHudCurrencyVal:SetColor(0.35, 0.85, 1, 1); KOTKLiveHudCurrencyVal:SetText(fmt(sd.telvarGained or 0))
    else KOTKLiveHudCurrencyLbl:SetText("AP"); KOTKLiveHudCurrencyVal:SetColor(0.27, 1, 0.53, 1); KOTKLiveHudCurrencyVal:SetText(fmt(sd.apGained or 0)) end
  end
end

function KOTK.OnHudMoveStop(c) local sv = GetSV() if sv and c then local cx, cy = c:GetCenter(); local rx, ry = GuiRoot:GetCenter(); sv.hudX = cx - rx; sv.hudY = cy - ry; sv.hudCentered = true end end

function INTERNAL.RecordPersonalKill(mk, cs)
  sessionStats.kills = sessionStats.kills + 1; sessionStats.streak = cs or 0
  if KOTK.SessionData then
    local b = (mk and MEDAL_MMR_BONUS[mk] or 0) + (MEDAL_MMR_BONUS["S_"..tostring(cs or 0)] or 0) + (((cs or 0) >= 5) and ((cs - 4) * 30) or 0)
    KOTK.SessionData.impactPts = (KOTK.SessionData.impactPts or 0) + b; KOTK.SessionData.kills = (KOTK.SessionData.kills or 0) + 1; INTERNAL.AddDailyStat("kills", 1, cs); INTERNAL.AddDailyStat("impactPts", b)
    if KOTK.BroadcastGroupStats then KOTK.BroadcastGroupStats(true) end
  end
  local sv = GetSV()
  if sv then
    sv.allTimeStats = sv.allTimeStats or { totalKills=0, bestStreak=0, mvpCount=0, medals={} }; sv.allTimeStats.medals = sv.allTimeStats.medals or {}
    sv.allTimeStats.totalKills = (sv.allTimeStats.totalKills or 0) + 1
    if (cs or 0) > (sv.allTimeStats.bestStreak or 0) then sv.allTimeStats.bestStreak = cs end
    if mk then sv.allTimeStats.medals[mk] = (sv.allTimeStats.medals[mk] or 0) + 1 end
    if (cs or 0) >= 5 then
      local sk = (cs <= 29 and "S_"..tostring(cs)) or (cs == 30 and "S_30") or (cs == 50 and "S_50") or (cs == 70 and "S_70") or nil
      if sk and sk ~= mk then sv.allTimeStats.medals[sk] = (sv.allTimeStats.medals[sk] or 0) + 1 end
      if cs >= 30 then sv["unlocked_S_30"] = true end; if cs >= 50 then sv["unlocked_S_50"] = true end; if cs >= 70 then sv["unlocked_S_70"] = true end
    end
  end
  KOTK.UpdateHudDisplay(cs)
  if KOTKMainWindow and not KOTKMainWindow:IsHidden() then KOTK.RefreshWindow() end
end

function KOTK.RecordAssist()
  sessionStats.assists = sessionStats.assists + 1
  if KOTK.SessionData then KOTK.SessionData.assists = (KOTK.SessionData.assists or 0) + 1; INTERNAL.AddDailyStat("assists", 1); if KOTK.BroadcastGroupStats then KOTK.BroadcastGroupStats(true) end end
  KOTK.UpdateHudDisplay(); if KOTKMainWindow and not KOTKMainWindow:IsHidden() then KOTK.RefreshWindow() end
end
function KOTK.RecordCapture() sessionStats.captures = sessionStats.captures + 1 end
local statsSubTab = 1
local subTabBackBtn, subTabMedalsBtn, subTabDailyBtn, subTabDuelsBtn, duelsViewMode = nil, nil, nil, nil, 1

local function EnsureStatsSubTabs()
  if not subTabBackBtn then
    subTabBackBtn = WINDOW_MANAGER:CreateControlFromVirtual("KOTKSubTabBack", KOTKMainWindow, "ZO_DefaultButton")
    subTabBackBtn:SetDimensions(92, 30)
    subTabBackBtn:SetAnchor(TOPLEFT, KOTKMainWindow, TOPLEFT, 20, 52)
    subTabBackBtn:SetHandler("OnClicked", function() KOTK.SwitchTab(1) end)

    subTabMedalsBtn = WINDOW_MANAGER:CreateControlFromVirtual("KOTKSubTabMedals", KOTKMainWindow, "ZO_DefaultButton")
    subTabMedalsBtn:SetDimensions(162, 30)
    subTabMedalsBtn:SetAnchor(LEFT, subTabBackBtn, RIGHT, 6, 0)
    subTabMedalsBtn:SetHandler("OnClicked", function() statsSubTab = 1; KOTK.RefreshWindow() end)

    subTabDailyBtn = WINDOW_MANAGER:CreateControlFromVirtual("KOTKSubTabDaily", KOTKMainWindow, "ZO_DefaultButton")
    subTabDailyBtn:SetDimensions(132, 30)
    subTabDailyBtn:SetAnchor(LEFT, subTabMedalsBtn, RIGHT, 6, 0)
    subTabDailyBtn:SetHandler("OnClicked", function() statsSubTab = 2; KOTK.RefreshWindow() end)
    subTabDuelsBtn = WINDOW_MANAGER:CreateControlFromVirtual("KOTKSubTabDuels", KOTKMainWindow, "ZO_DefaultButton")
    subTabDuelsBtn:SetDimensions(86, 30)
    subTabDuelsBtn:SetAnchor(LEFT, subTabDailyBtn, RIGHT, 6, 0)
    subTabDuelsBtn:SetHandler("OnClicked", function() statsSubTab = 3; KOTK.RefreshWindow() end)
  end
  local sv = GetSV(); local isFr = (sv and sv.language == "fr")
  if KOTKMainWindowTabGroup then KOTKMainWindowTabGroup:SetHidden(true) end
  if KOTKMainWindowTabStats then KOTKMainWindowTabStats:SetHidden(true) end
  if KOTKMainWindowTabMmr then KOTKMainWindowTabMmr:SetHidden(true) end
  subTabBackBtn:SetText(isFr and "< Retour" or "< Back")
  subTabMedalsBtn:SetText(isFr and "MÉDAILLES (ALL-TIME)" or "MEDALS (ALL-TIME)")
  subTabDailyBtn:SetText(isFr and "STATS DU JOUR" or "DAILY STATS")
  subTabBackBtn:SetHidden(false)
  subTabMedalsBtn:SetHidden(false)
  subTabDailyBtn:SetHidden(false)
  if subTabDuelsBtn then subTabDuelsBtn:SetText("DUELS"); subTabDuelsBtn:SetHidden(false) end
end
local GetDuelsCharData
local seenOppMeta = {}
local function CaptureOpponentMeta(unitTag, fallbackName)
  local nm = zo_strformat(SI_UNIT_NAME, (unitTag and GetUnitName(unitTag)) or fallbackName or "")
  if nm == "" or nm == zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "") then return end
  local cid = unitTag and GetUnitClassId(unitTag)
  if (not cid or cid == 0) and unitTag == nil then
    for _, tag in ipairs({ "reticleover", "target" }) do
      if DoesUnitExist(tag) and IsUnitPlayer(tag) and zo_strformat(SI_UNIT_NAME, GetUnitName(tag) or "") == nm then
        cid = GetUnitClassId(tag); unitTag = tag; break
      end
    end
  end
  if not cid or cid == 0 then return end
  local cp = (unitTag and GetUnitChampionPoints(unitTag)) or 0
  local lvl = (unitTag and GetUnitLevel(unitTag)) or 0
  local acct = (unitTag and GetUnitDisplayName(unitTag)) or ""
  local cName = zo_strformat(SI_UNIT_NAME, GetClassName(0, cid) or "")
  local cIcon = (GetClassIcon and GetClassIcon(cid)) or select(7, GetClassInfo(cid)) or select(8, GetClassInfo(cid)) or ""
  local prev = seenOppMeta[nm]; if prev and prev.cid == cid and prev.cp == cp and prev.lvl == lvl and (acct == "" or prev.acct == acct) then return end; local info = { cid = cid, cName = cName, cIcon = cIcon, cp = cp, lvl = lvl, acct = acct }
  seenOppMeta[nm] = info
  local data = GetDuelsCharData()
  for _, tbl in ipairs({ data.duels1v1.byOpponent, data.nemesis.byOpponent }) do
    if tbl[nm] then
      tbl[nm].cid, tbl[nm].cName, tbl[nm].cIcon, tbl[nm].cp, tbl[nm].lvl = cid, cName, cIcon, cp, lvl
      if acct ~= "" then tbl[nm].acct = acct end
    end
  end
end

local function AttachOpponentMeta(rec, oppName)
  CaptureOpponentMeta(nil, oppName)
  local m = seenOppMeta[oppName]
  if m then
    rec.cid, rec.cName, rec.cIcon, rec.cp, rec.lvl = m.cid, m.cName, m.cIcon, m.cp, m.lvl; if m.acct and m.acct ~= "" then rec.acct = m.acct end
  end
end

EVENT_MANAGER:RegisterForEvent("KOTK_CaptureRivalDuelStart", EVENT_DUEL_STARTED, function()
  if DoesUnitExist("reticleover") and IsUnitPlayer("reticleover") then
    CaptureOpponentMeta("reticleover")
  end
  if DoesUnitExist("target") and IsUnitPlayer("target") then
    CaptureOpponentMeta("target")
  end
end)
local reticleThrottle = {}
function KOTK.ClearReticleCache()
  reticleThrottle = {}
  seenOppMeta = {}
end
EVENT_MANAGER:RegisterForEvent("KOTK_CaptureRivalReticle", EVENT_RETICLE_TARGET_CHANGED, function()
  if not DoesUnitExist("reticleover") or not IsUnitPlayer("reticleover") then return end
  local raw = GetUnitName("reticleover")
  if not raw or raw == "" then return end
  local now = GetGameTimeMilliseconds()
  if reticleThrottle[raw] and (now - reticleThrottle[raw]) < 60000 then return end
  reticleThrottle[raw] = now
  CaptureOpponentMeta("reticleover")
end)
local duelsPanel = nil
local KOTK_DUELS_CAP = 30

GetDuelsCharData = function()
  local sv = GetSV()
  if not sv then
    return { duels1v1 = { wins = 0, losses = 0, winStreak = 0, bestWinStreak = 0, byOpponent = {} }, nemesis = { byOpponent = {} } }
  end
  sv.duelsByChar = sv.duelsByChar or {}
  local cid = GetCurrentCharacterId() or "default"
  local b = sv.duelsByChar[cid]
  if not b then
    b = { duels1v1 = { wins = 0, losses = 0, winStreak = 0, bestWinStreak = 0, byOpponent = {} }, nemesis = { byOpponent = {} } }
    sv.duelsByChar[cid] = b
  end
  b.duels1v1 = b.duels1v1 or { wins = 0, losses = 0, winStreak = 0, bestWinStreak = 0, byOpponent = {} }
  b.duels1v1.byOpponent = b.duels1v1.byOpponent or {}
  b.nemesis = b.nemesis or { byOpponent = {} }
  b.nemesis.byOpponent = b.nemesis.byOpponent or {}
  return b
end

local function PruneOpponentMap(map, scoreFn)
  local list = {}
  for name, rec in pairs(map) do
    table.insert(list, { name = name, score = scoreFn(rec), last = rec.last or 0 })
  end
  if #list <= KOTK_DUELS_CAP then return end
  table.sort(list, function(a, b) return (a.score ~= b.score) and (a.score > b.score) or (a.last > b.last) end)
  for i = KOTK_DUELS_CAP + 1, #list do map[list[i].name] = nil end
end

function INTERNAL.RecordDuelResult(won, rawOpponent, rawDisplayName)
  local opp = zo_strformat(SI_UNIT_NAME, rawOpponent or "")
  if opp == "" then opp = "Adversaire" end
  local b = GetDuelsCharData().duels1v1
  local rec = b.byOpponent[opp] or { w = 0, l = 0, last = 0 }
  rec.last = GetTimeStamp()
  if won then
    b.wins = (b.wins or 0) + 1; b.winStreak = (b.winStreak or 0) + 1
    if b.winStreak > (b.bestWinStreak or 0) then b.bestWinStreak = b.winStreak end
    rec.w = (rec.w or 0) + 1
  else
    b.losses = (b.losses or 0) + 1; b.winStreak = 0; rec.l = (rec.l or 0) + 1
  end
  if rawDisplayName and rawDisplayName ~= "" then rec.acct = rawDisplayName end; AttachOpponentMeta(rec, opp); b.byOpponent[opp] = rec
  PruneOpponentMap(b.byOpponent, function(r) return (r.w or 0) + (r.l or 0) end)
  if KOTKMainWindow and not KOTKMainWindow:IsHidden() and currentTab == 2 and statsSubTab == 3 then KOTK.RefreshWindow() end
end

function INTERNAL.RecordNemesisKill(rawVictim, zoneTag)
  local opp = zo_strformat(SI_UNIT_NAME, rawVictim or "")
  if opp == "" or opp == zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "") then return end
  local map = GetDuelsCharData().nemesis.byOpponent
  local rec = map[opp] or { k = 0, d = 0, z = zoneTag or "Cyro", last = 0 }
  rec.k = (rec.k or 0) + 1; rec.z = zoneTag or rec.z or "Cyro"; rec.last = GetTimeStamp()
  AttachOpponentMeta(rec, opp); map[opp] = rec
  PruneOpponentMap(map, function(r) return (r.k or 0) + (r.d or 0) end)
end

function INTERNAL.RecordNemesisDeath(rawKiller, zoneTag)
  local opp = zo_strformat(SI_UNIT_NAME, rawKiller or "")
  local knownData = GetDuelsCharData(); if zoneTag ~= "BG" and not seenOppMeta[opp] and not knownData.nemesis.byOpponent[opp] and not knownData.duels1v1.byOpponent[opp] then return end
  if opp == "" or opp == zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "") then return end
  local map = GetDuelsCharData().nemesis.byOpponent
  local rec = map[opp] or { k = 0, d = 0, z = zoneTag or "Cyro", last = 0 }
  rec.d = (rec.d or 0) + 1; rec.z = zoneTag or rec.z or "Cyro"; rec.last = GetTimeStamp()
  AttachOpponentMeta(rec, opp); map[opp] = rec
  PruneOpponentMap(map, function(r) return (r.k or 0) + (r.d or 0) end)
end
ESO_Dialogs["KOTK_CONFIRM_RESET_DUELS"] = {
  title = { text = function() local sv = GetSV(); return (sv and sv.language == "fr") and "Réinitialiser Duels & Némésis" or "Reset Duels & Nemesis" end },
  mainText = { text = function() local sv = GetSV(); return (sv and sv.language == "fr") and "Remettre à zéro les stats 1v1 et Némésis (Top 30) pour ce personnage ?" or "Reset 1v1 duel and Nemesis (Top 30) stats for this character?" end },
  buttons = {
    { text = SI_DIALOG_YES, callback = function()
        local sv = GetSV()
        if sv and sv.duelsByChar then sv.duelsByChar[GetCurrentCharacterId() or "default"] = nil end
        if KOTKMainWindow and not KOTKMainWindow:IsHidden() then KOTK.RefreshWindow() end
      end },
    { text = SI_DIALOG_NO }
  }
}

local function MakeDuelCard(p, name, w, h, r, g, b, anchorTo, pt, relPt, ox, oy)
  local c = WINDOW_MANAGER:CreateControl(name, p, CT_CONTROL)
  c:SetDimensions(w, h)
  local cBg = WINDOW_MANAGER:CreateControl("$(parent)Bg", c, CT_BACKDROP)
  cBg:SetAnchorFill(); cBg:SetCenterColor(0.05, 0.07, 0.11, 0.94); cBg:SetEdgeColor(r, g, b, 0.85); cBg:SetEdgeTexture("", 1, 1, 1)
  c:SetAnchor(pt, anchorTo, relPt, ox, oy)
  c.H = WINDOW_MANAGER:CreateControl("$(parent)H", c, CT_LABEL)
  c.H:SetFont("ZoFontGameSmall"); c.H:SetColor(r, g, b, 1); c.H:SetAnchor(TOP, c, TOP, 0, 6)
  c.V = WINDOW_MANAGER:CreateControl("$(parent)V", c, CT_LABEL)
  c.V:SetFont("ZoFontWinH3"); c.V:SetColor(1, 1, 1, 1); c.V:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c.V:SetWidth(w - 14); c.V:SetMaxLineCount(1); c.V:SetAnchor(CENTER, c, CENTER, 0, 4)
  c.S = WINDOW_MANAGER:CreateControl("$(parent)S", c, CT_LABEL)
  c.S:SetFont("ZoFontGameSmall"); c.S:SetColor(0.82, 0.82, 0.82, 1); c.S:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c.S:SetWidth(w - 14); c.S:SetAnchor(BOTTOM, c, BOTTOM, 0, -6)
  return c
end

local function EnsureDuelsPanel()
  if duelsPanel then return duelsPanel end
  local p = WINDOW_MANAGER:CreateControl("KOTKDuelsPanel", KOTKMainWindowContentArea, CT_CONTROL)
  p:ClearAnchors(); p:SetAnchor(TOPLEFT, KOTKMainWindowContentArea, TOPLEFT, 0, 4); p:SetAnchor(BOTTOMRIGHT, KOTKMainWindowContentArea, BOTTOMRIGHT, 0, 0)
  p.b1 = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)Btn1v1", p, "ZO_DefaultButton")
  p.b1:SetDimensions(180, 28); p.b1:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 0); p.b1:SetHandler("OnClicked", function() duelsViewMode = 1; KOTK.RefreshWindow() end)
  p.b2 = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)BtnNem", p, "ZO_DefaultButton")
  p.b2:SetDimensions(210, 28); p.b2:SetAnchor(LEFT, p.b1, RIGHT, 8, 0); p.b2:SetHandler("OnClicked", function() duelsViewMode = 2; KOTK.RefreshWindow() end)
  p.br = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)BtnReset", p, "ZO_DefaultButton")
  p.br:SetDimensions(125, 28); p.br:SetAnchor(TOPRIGHT, p, TOPRIGHT, 0, 0); p.br:SetHandler("OnClicked", function() ZO_Dialogs_ShowDialog("KOTK_CONFIRM_RESET_DUELS") end)
  local c1 = MakeDuelCard(p, "$(parent)C1", 240, 88, 0.85, 0.68, 0.20, p, TOPLEFT, TOPLEFT, 0, 38)
  local c2 = MakeDuelCard(p, "$(parent)C2", 240, 88, 0.20, 0.85, 0.55, c1, LEFT, RIGHT, 10, 0)
  local c3 = MakeDuelCard(p, "$(parent)C3", 240, 88, 0.85, 0.25, 0.25, c2, LEFT, RIGHT, 10, 0)
  p.c1H, p.c1V, p.c1S = c1.H, c1.V, c1.S
  p.c2H, p.c2V, p.c2S = c2.H, c2.V, c2.S
  p.c3H, p.c3V, p.c3S = c3.H, c3.V, c3.S
  local lc = WINDOW_MANAGER:CreateControl("$(parent)List", p, CT_CONTROL); lc:SetDimensions(740, 315); local lcBg = WINDOW_MANAGER:CreateControl("$(parent)Bg", lc, CT_BACKDROP); lcBg:SetAnchorFill(); lcBg:SetCenterColor(0.05, 0.07, 0.11, 0.94); lcBg:SetEdgeColor(0.45, 0.60, 0.85, 0.85); lcBg:SetEdgeTexture("", 1, 1, 1); lc:SetAnchor(TOPLEFT, c1, BOTTOMLEFT, 0, 10)
  p.listHdr = WINDOW_MANAGER:CreateControl("$(parent)Hdr", lc, CT_LABEL)
  p.listHdr:SetFont("ZoFontWinH4"); p.listHdr:SetColor(1, 0.84, 0, 1); p.listHdr:SetAnchor(TOPLEFT, lc, TOPLEFT, 12, 8)
  p.listBody = WINDOW_MANAGER:CreateControl("$(parent)Body", lc, CT_LABEL)
  p.listBody:SetFont("ZoFontGameBold"); p.listBody:SetColor(0.92, 0.92, 0.92, 1); p.listBody:SetAnchor(TOPLEFT, p.listHdr, BOTTOMLEFT, 0, 6); p.listBody:SetAnchor(BOTTOMRIGHT, lc, BOTTOMRIGHT, -12, -8)
  p.listCard = lc
  duelsPanel = p
  return p
end
local function EnsureDuelRows(p, lc, lh)
  lc = lc or p
  if p.rows then return p.rows end
  p.rows = {}
  p.listBody:SetHidden(true)
  for i = 1, 30 do
    local col = (i > 15) and 1 or 0
    local row = (i - 1) % 15
    local r = WINDOW_MANAGER:CreateControl("KOTKDuelsRow" .. i, lc, CT_LABEL)
    r:SetFont("ZoFontGameSmall")
    r:SetColor(0.92, 0.92, 0.92, 1)
    r:SetDimensions(348, 17)
    r:SetMaxLineCount(1)
    r:SetMouseEnabled(true)
    r:SetAnchor(TOPLEFT, lh, BOTTOMLEFT, col * 362, 5 + row * 17)
    r:SetHandler("OnMouseEnter", function(self)
      if self.tipText then
        ClearTooltip(InformationTooltip)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, self.tipText)
      end
    end)
    r:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    r:SetHidden(true)
    p.rows[i] = r
  end
  return p.rows
end

local function FormatRivalLabel(name, rec)
  local acct = (rec and rec.acct and rec.acct ~= "") and (rec.acct .. " | ") or ""
  local tex = (rec and rec.cIcon and rec.cIcon ~= "") and rec.cIcon or "EsoUI/Art/Icons/icon_missing.dds"
  return acct .. name .. " |t16:16:" .. tex .. "|t"
end

local function FormatRivalTooltip(name, rec, isFr)
  local rank
  if (rec.cp or 0) > 0 then
    rank = "|t18:18:EsoUI/Art/Champion/champion_icon.dds|t |cFFD700CP " .. tostring(rec.cp) .. "|r"
  elseif (rec.lvl or 0) > 0 then
    rank = "|cCCCCCCLvl " .. tostring(rec.lvl) .. "|r"
  else
    rank = isFr and "|c888888PC non capturés|r" or "|c888888CP not captured yet|r"
  end
  return "|cFFD700" .. name .. "|r\n" .. rank
end
local dailyPanel = nil
local cachedDailyData, cachedDailyReset = nil, 0
local function GetDailyCharData()
  local now = GetTimeStamp()
  if cachedDailyData and now < cachedDailyReset then return cachedDailyData end
  local sv = GetSV()
  if not sv then return { kills=0, deaths=0, assists=0, done=0, heal=0, taken=0, apGained=0, telvarGained=0, bestStreak=0, impactPts=0 } end
  sv.dailyByChar = sv.dailyByChar or {}
  local cid = GetCurrentCharacterId() or "default"
  local rem = (GetTimeUntilNextDailyLoginRewardClaimS and GetTimeUntilNextDailyLoginRewardClaimS()) or 0
  local resetEpoch = (rem > 0) and (now + rem) or (math.floor(now / 86400) * 86400 + 86400)
  local d = sv.dailyByChar[cid]
  if not d or (d.nextReset and now >= d.nextReset) then
    d = { nextReset = resetEpoch, kills=0, deaths=0, assists=0, done=0, heal=0, taken=0, apGained=0, telvarGained=0, bestStreak=0, impactPts=0 }
    sv.dailyByChar[cid] = d
  end
  cachedDailyData = d
  cachedDailyReset = d.nextReset or resetEpoch
  return d
end

function INTERNAL.AddDailyStat(key, val, streak)
  local d = GetDailyCharData()
  if key and val then d[key] = (d[key] or 0) + val end
  if streak and streak > (d.bestStreak or 0) then d.bestStreak = streak end
end

ESO_Dialogs["KOTK_CONFIRM_RESET_DAY"] = {
  title = { text = function() local sv = GetSV(); return (sv and sv.language == "fr") and "Réinitialiser les stats du jour" or "Reset Daily Stats" end },
  mainText = { text = function() local sv = GetSV(); return (sv and sv.language == "fr") and "Voulez-vous vraiment remettre à zéro toutes les statistiques PvP du jour pour ce personnage ?" or "Are you sure you want to reset all daily PvP stats for this character?" end },
  buttons = {
    { text = SI_DIALOG_YES, callback = function()
        local sv = GetSV()
        if sv and sv.dailyByChar then
          local cid = GetCurrentCharacterId() or "default"
          local oldReset = sv.dailyByChar[cid] and sv.dailyByChar[cid].nextReset
          cachedDailyData = nil; sv.dailyByChar[cid] = { nextReset = oldReset, kills=0, deaths=0, assists=0, done=0, heal=0, taken=0, apGained=0, telvarGained=0, bestStreak=0, impactPts=0 }
        end
        if KOTKMainWindow and not KOTKMainWindow:IsHidden() then KOTK.RefreshWindow() end
      end },
    { text = SI_DIALOG_NO }
  }
}

function KOTK.ResetDailyStats()
  ZO_Dialogs_ShowDialog("KOTK_CONFIRM_RESET_DAY")
end

local function MakeCard(parent, name, w, h, borderR, borderG, borderB)
  local c = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
  c:SetDimensions(w, h)
  local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", c, CT_BACKDROP)
  bg:SetAnchorFill(); bg:SetCenterColor(0.05, 0.07, 0.11, 0.94); bg:SetEdgeColor(borderR, borderG, borderB, 0.85); bg:SetEdgeTexture("", 1, 1, 1)
  return c
end

local function EnsureDailyPanel()
  if dailyPanel then return dailyPanel end
  local p = WINDOW_MANAGER:CreateControl("KOTKDailyStatsPanel", KOTKMainWindowContentArea, CT_CONTROL)
  p:ClearAnchors(); p:SetAnchor(TOPLEFT, KOTKMainWindowContentArea, TOPLEFT, 0, 4); p:SetAnchor(BOTTOMRIGHT, KOTKMainWindowContentArea, BOTTOMRIGHT, 0, 0)

  local hdr = MakeCard(p, "$(parent)Hdr", 740, 64, 0.85, 0.68, 0.20)
  hdr:SetAnchor(TOPLEFT, p, TOPLEFT, 0, 0)
  local crest = WINDOW_MANAGER:CreateControl("$(parent)Crest", hdr, CT_TEXTURE)
  crest:SetDimensions(48, 48); crest:SetTexture("EsoUI/Art/AvA/AvA_rankIcon_50.dds"); crest:SetAnchor(LEFT, hdr, LEFT, 12, 0)
  local title = WINDOW_MANAGER:CreateControl("$(parent)Title", hdr, CT_LABEL)
  title:SetFont("ZoFontWinH2"); title:SetColor(1, 0.84, 0, 1); title:SetAnchor(TOPLEFT, crest, TOPRIGHT, 12, 2)
  local sub = WINDOW_MANAGER:CreateControl("$(parent)Sub", hdr, CT_LABEL)
  sub:SetFont("ZoFontGameBold"); sub:SetColor(0.75, 0.88, 1, 1); sub:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 2)

  local c1 = MakeCard(p, "$(parent)CardKD", 240, 128, 0.85, 0.68, 0.20)
  c1:SetAnchor(TOPLEFT, hdr, BOTTOMLEFT, 0, 10)
  local c1H = WINDOW_MANAGER:CreateControl("$(parent)H", c1, CT_LABEL); c1H:SetFont("ZoFontGameSmall"); c1H:SetColor(1,0.84,0,1); c1H:SetAnchor(TOP, c1, TOP, 0, 8)
  local c1V = WINDOW_MANAGER:CreateControl("$(parent)V", c1, CT_LABEL); c1V:SetFont("ZoFontWinH1"); c1V:SetColor(1,1,1,1); c1V:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c1V:SetWidth(220); c1V:SetAnchor(CENTER, c1, CENTER, 0, -2)
  local c1S = WINDOW_MANAGER:CreateControl("$(parent)S", c1, CT_LABEL); c1S:SetFont("ZoFontGameBold"); c1S:SetColor(0.35,1,0.55,1); c1S:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c1S:SetWidth(220); c1S:SetAnchor(BOTTOM, c1, BOTTOM, 0, -10)

  local c2 = MakeCard(p, "$(parent)CardStr", 240, 128, 0.85, 0.25, 0.25)
  c2:SetAnchor(LEFT, c1, RIGHT, 10, 0)
  local c2H = WINDOW_MANAGER:CreateControl("$(parent)H", c2, CT_LABEL); c2H:SetFont("ZoFontGameSmall"); c2H:SetColor(1,0.45,0.45,1); c2H:SetAnchor(TOP, c2, TOP, 0, 8)
  local c2V = WINDOW_MANAGER:CreateControl("$(parent)V", c2, CT_LABEL); c2V:SetFont("ZoFontCallout3"); c2V:SetColor(1,0.84,0,1); c2V:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c2V:SetWidth(220); c2V:SetAnchor(CENTER, c2, CENTER, 0, -2)
  local c2S = WINDOW_MANAGER:CreateControl("$(parent)S", c2, CT_LABEL); c2S:SetFont("ZoFontGameBold"); c2S:SetColor(0.8,0.8,0.8,1); c2S:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c2S:SetWidth(220); c2S:SetAnchor(BOTTOM, c2, BOTTOM, 0, -10)

  local c3 = MakeCard(p, "$(parent)CardMmr", 240, 128, 0.20, 0.85, 0.55)
  c3:SetAnchor(LEFT, c2, RIGHT, 10, 0)
  local c3H = WINDOW_MANAGER:CreateControl("$(parent)H", c3, CT_LABEL); c3H:SetFont("ZoFontGameSmall"); c3H:SetColor(0.3,1,0.65,1); c3H:SetAnchor(TOP, c3, TOP, 0, 8)
  local c3V = WINDOW_MANAGER:CreateControl("$(parent)V", c3, CT_LABEL); c3V:SetFont("ZoFontCallout3"); c3V:SetColor(0.3,1,0.65,1); c3V:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c3V:SetWidth(220); c3V:SetAnchor(CENTER, c3, CENTER, 0, -2)
  local c3S = WINDOW_MANAGER:CreateControl("$(parent)S", c3, CT_LABEL); c3S:SetFont("ZoFontGameBold"); c3S:SetColor(1,0.84,0,1); c3S:SetHorizontalAlignment(TEXT_ALIGN_CENTER); c3S:SetWidth(220); c3S:SetAnchor(BOTTOM, c3, BOTTOM, 0, -10)

  local b1 = MakeCard(p, "$(parent)BoxCombat", 365, 195, 0.45, 0.60, 0.85)
  b1:SetAnchor(TOPLEFT, c1, BOTTOMLEFT, 0, 10)
  local b1H = WINDOW_MANAGER:CreateControl("$(parent)H", b1, CT_LABEL); b1H:SetFont("ZoFontWinH4"); b1H:SetColor(0.55,0.8,1,1); b1H:SetAnchor(TOPLEFT, b1, TOPLEFT, 16, 12)
  local b1B = WINDOW_MANAGER:CreateControl("$(parent)B", b1, CT_LABEL); b1B:SetFont("ZoFontWinH3"); b1B:SetColor(0.95,0.95,0.95,1); b1B:SetWidth(335); b1B:SetAnchor(TOPLEFT, b1H, BOTTOMLEFT, 0, 12)

  local b2 = MakeCard(p, "$(parent)BoxLoot", 365, 195, 0.85, 0.68, 0.20)
  b2:SetAnchor(LEFT, b1, RIGHT, 10, 0)
  local b2H = WINDOW_MANAGER:CreateControl("$(parent)H", b2, CT_LABEL); b2H:SetFont("ZoFontWinH4"); b2H:SetColor(1,0.84,0,1); b2H:SetAnchor(TOPLEFT, b2, TOPLEFT, 16, 12)
  local b2B = WINDOW_MANAGER:CreateControl("$(parent)B", b2, CT_LABEL); b2B:SetFont("ZoFontWinH3"); b2B:SetColor(0.95,0.95,0.95,1); b2B:SetWidth(335); b2B:SetAnchor(TOPLEFT, b2H, BOTTOMLEFT, 0, 12)

  p.title=title; p.sub=sub; p.c1H=c1H; p.c1V=c1V; p.c1S=c1S; p.c2H=c2H; p.c2V=c2V; p.c2S=c2S; p.c3H=c3H; p.c3V=c3V; p.c3S=c3S; p.b1H=b1H; p.b1B=b1B; p.b2H=b2H; p.b2B=b2B
  dailyPanel = p
  return p
end
local function HideAllElements()
  local grp = IsUnitGrouped("player"); local sv = GetSV(); local fr = (sv and sv.language == "fr")
  if KOTKMainWindowTabGroup then KOTKMainWindowTabGroup:SetText(fr and (grp and "SESSION GROUPE" or "SESSION SOLO") or (grp and "GROUP SESSION" or "SOLO SESSION")); KOTKMainWindowTabGroup:SetHidden(false) end
  if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetText(fr and "Partager mes exploits" or "Share Stats") end
  for _, r in ipairs(rowPool) do r:SetHidden(true); r.col2:SetText(""); r.col1.cpText = nil; if r.cols then for k=1,6 do r.cols[k]:SetText("") end end end
  for _, c in ipairs(cardPool) do c:SetHidden(true) end
  if detailPanel then detailPanel:SetHidden(true) end; if KOTKSharedHeaderLbl then KOTKSharedHeaderLbl:SetHidden(true) end; if KOTKSharedBackBtn then KOTKSharedBackBtn:SetHidden(true) end
  if KOTKMainWindowTabGroup then KOTKMainWindowTabGroup:SetHidden(false) end; if KOTKMainWindowTabStats then KOTKMainWindowTabStats:SetHidden(false) end; if KOTKMainWindowTabMmr then KOTKMainWindowTabMmr:SetHidden(false) end; if KOTKMainWindowTabDaily then KOTKMainWindowTabDaily:SetHidden(false) end; if dailyPanel then dailyPanel:SetHidden(true) end; if subTabBackBtn then subTabBackBtn:SetHidden(true) end; if subTabMedalsBtn then subTabMedalsBtn:SetHidden(true) end; if subTabDailyBtn then subTabDailyBtn:SetHidden(true) end; if subTabDuelsBtn then subTabDuelsBtn:SetHidden(true) end; if duelsPanel then duelsPanel:SetHidden(true) end; if KOTKMainWindowTabStats then KOTKMainWindowTabStats:SetText("STATS") end
  if KOTKMainWindowTabStats then KOTKMainWindowTabStats:ClearAnchors(); KOTKMainWindowTabStats:SetAnchor(LEFT, KOTKMainWindowTabGroup, RIGHT, 10, 0); KOTKMainWindowTabStats:SetHidden(false) end
  if KOTKMainWindowTitle then KOTKMainWindowTitle:SetText(fr and "KING OF THE KILL — CENTRE DE COMMANDEMENT PVP" or "KING OF THE KILL — PVP COMMAND CENTER") end
  if mmrGuidePanel then mmrGuidePanel:SetHidden(true) end; if KOTKLegendLabel then KOTKLegendLabel:SetHidden(true) end
end

local function GetOrCreateRow(i)
  if not rowPool[i] then
    local r = WINDOW_MANAGER:CreateControl("KOTKRow"..i, KOTKMainWindowContentArea, CT_CONTROL)
    r:SetDimensions(735, 34); r:SetAnchor(TOPLEFT, KOTKMainWindowContentArea, TOPLEFT, 0, (i-1)*36)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg", r, CT_BACKDROP)
    bg:SetAnchorFill(); bg:SetCenterColor(0.1,0.12,0.16,0.75); bg:SetEdgeColor(0.3,0.3,0.35,0.4); bg:SetEdgeTexture("",1,1,1)
    local ic = WINDOW_MANAGER:CreateControl("$(parent)Icon", r, CT_TEXTURE)
    ic:SetDimensions(26,26); ic:SetAnchor(LEFT,r,LEFT,10,0)
    local c1 = WINDOW_MANAGER:CreateControl("$(parent)Col1", r, CT_LABEL)
    c1:SetFont("ZoFontWinH4"); c1:SetWidth(272); c1:SetMaxLineCount(1); c1:SetAnchor(LEFT,r,LEFT,46,0)
    c1:SetMouseEnabled(true)
    c1:SetHandler("OnMouseEnter", function(self)
      if self.cpText then
        ClearTooltip(InformationTooltip); InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, self.cpText)
      end
    end)
    c1:SetHandler("OnMouseExit", function()
      ClearTooltip(InformationTooltip)
    end)
    local c2 = WINDOW_MANAGER:CreateControl("$(parent)Col2", r, CT_LABEL)
    c2:SetFont("ZoFontWinH4"); c2:SetAnchor(RIGHT,r,RIGHT,-16,0)
    local xs = {325, 390, 460, 535, 605, 675}; r.cols = {}; local sortKeys = {"k", "d", "a", "dn", "hl", "tk"}
    for idx=1,6 do
      local lb = WINDOW_MANAGER:CreateControl("$(parent)C"..idx, r, CT_LABEL)
      lb:SetFont("ZoFontWinH4"); lb:SetHorizontalAlignment(TEXT_ALIGN_CENTER); lb:SetDimensions(82, 28); lb:SetAnchor(LEFT, r, LEFT, xs[idx] - 7, 0)
      if i == 1 then
        lb:SetMouseEnabled(true); local sk = sortKeys[idx]
        lb:SetHandler("OnMouseUp", function(_, btn) if btn == MOUSE_BUTTON_INDEX_LEFT then groupSortKey = sk; KOTK.RefreshWindow() end end)
      end
      r.cols[idx] = lb
    end
    r.icon=ic; r.col1=c1; r.col2=c2; rowPool[i]=r
  end
  rowPool[i]:SetHidden(false)
  return rowPool[i]
end
local function UpdateDetailPanel(_, st, isFr)
  local sv = GetSV()
  local isSh = (KOTK.SharedView ~= nil)

  -- 1. TOP MULTI-KILL : Exclut First Blood (index 1), cherche le palier le plus prestigieux débloqué (8 -> 2)
  local bestM, cntM = 2, 0
  for i = 8, 2, -1 do
    local c = (st.medals and st.medals[MEDAL_CATALOG[i].key]) or 0
    if c > 0 then
      bestM = i
      cntM = c
      break
    end
  end
  local bm = MEDAL_CATALOG[bestM]
  detailPanel.mHdr:SetText(isFr and "- RECORD MULTI-KILL -" or "- TOP MULTI-KILL -")
  detailPanel.mIc:SetTexture(INTERNAL.GetTierIcon and INTERNAL.GetTierIcon(bm.svKey) or "EsoUI/Art/AvA/AvA_rankIcon_50.dds")
  detailPanel.mTi:SetText(INTERNAL.GetTierTitle and INTERNAL.GetTierTitle(bm.tKey or bm.key) or "")
  detailPanel.mCn:SetText("|c00FF88x" .. math.max(0, cntM) .. "|r")

  -- 2. TOP STREAK : Cherche le palier de série le plus prestigieux débloqué (#MEDAL_CATALOG -> 9)
  local bestS, cntS = 9, 0
  for i = #MEDAL_CATALOG, 9, -1 do
    local key = MEDAL_CATALOG[i].key
    local c = (st.medals and st.medals[key]) or 0
    local isSecret = (key == "S_30" or key == "S_50" or key == "S_70")
    local unlocked = (c > 0) or (isSecret and not isSh and sv and sv["unlocked_" .. key])
    if unlocked then
      bestS = i
      cntS = math.max(1, c)
      break
    end
  end
  local bs = MEDAL_CATALOG[bestS]
  detailPanel.sHdr:SetText(isFr and "- RECORD SÉRIE -" or "- TOP STREAK -")
  detailPanel.sIc:SetTexture(INTERNAL.GetTierIcon and INTERNAL.GetTierIcon(bs.svKey) or "EsoUI/Art/AvA/AvA_rankIcon_50.dds")
  detailPanel.sTi:SetText(INTERNAL.GetTierTitle and INTERNAL.GetTierTitle(bs.tKey or bs.key) or "")
  detailPanel.sCn:SetText("|c00FF88x" .. math.max(0, cntS) .. "|r")
end

local function EnsureShowcaseControls()
  if not detailPanel then
    detailPanel = WINDOW_MANAGER:CreateControl("KOTKMedalDetailPanel", KOTKMainWindowContentArea, CT_CONTROL)
    detailPanel:SetDimensions(185,408); detailPanel:SetAnchor(TOPLEFT,KOTKMainWindowContentArea,TOPLEFT,0,4)
    local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg",detailPanel,CT_BACKDROP); bg:SetAnchorFill(); bg:SetCenterColor(0.08,0.1,0.14,0.9); bg:SetEdgeColor(0.85,0.65,0.2,0.8); bg:SetEdgeTexture("",1,1,1)
    local mHdr = WINDOW_MANAGER:CreateControl("$(parent)MHdr",detailPanel,CT_LABEL); mHdr:SetFont("ZoFontGameSmall"); mHdr:SetColor(1,0.84,0,1); mHdr:SetHorizontalAlignment(TEXT_ALIGN_CENTER); mHdr:SetWidth(175); mHdr:SetAnchor(TOP,detailPanel,TOP,0,10)
    local mBox = WINDOW_MANAGER:CreateControl("$(parent)MBox",detailPanel,CT_BACKDROP); mBox:SetDimensions(54,54); mBox:SetCenterColor(0.05,0.06,0.09,0.85); mBox:SetEdgeColor(0.45,0.38,0.18,0.65); mBox:SetEdgeTexture("",1,1,1); mBox:SetAnchor(TOP,mHdr,BOTTOM,0,5)
    local mIc = WINDOW_MANAGER:CreateControl("$(parent)MIc",mBox,CT_TEXTURE); mIc:SetDimensions(48,48); mIc:SetAnchor(CENTER,mBox,CENTER,0,0)
    local mTi = WINDOW_MANAGER:CreateControl("$(parent)MTi",detailPanel,CT_LABEL); mTi:SetFont("ZoFontGameSmall"); mTi:SetColor(1,1,1,1); mTi:SetHorizontalAlignment(TEXT_ALIGN_CENTER); mTi:SetWidth(172); mTi:SetMaxLineCount(2); mTi:SetAnchor(TOP,mBox,BOTTOM,0,5)
    local mCn = WINDOW_MANAGER:CreateControl("$(parent)MCn",detailPanel,CT_LABEL); mCn:SetFont("ZoFontWinH4"); mCn:SetHorizontalAlignment(TEXT_ALIGN_CENTER); mCn:SetWidth(170); mCn:SetAnchor(TOP,mTi,BOTTOM,0,2)
    local sep = WINDOW_MANAGER:CreateControl("$(parent)Sep",detailPanel,CT_TEXTURE); sep:SetDimensions(165,1); sep:SetColor(0.85,0.65,0.2,0.7); sep:SetAnchor(TOP,detailPanel,TOP,0,136)
    local sHdr = WINDOW_MANAGER:CreateControl("$(parent)SHdr",detailPanel,CT_LABEL); sHdr:SetFont("ZoFontGameSmall"); sHdr:SetColor(1,0.84,0,1); sHdr:SetHorizontalAlignment(TEXT_ALIGN_CENTER); sHdr:SetWidth(175); sHdr:SetAnchor(TOP,sep,BOTTOM,0,5)
    local sBox = WINDOW_MANAGER:CreateControl("$(parent)SBox",detailPanel,CT_BACKDROP); sBox:SetDimensions(54,54); sBox:SetCenterColor(0.05,0.06,0.09,0.85); sBox:SetEdgeColor(0.45,0.38,0.18,0.65); sBox:SetEdgeTexture("",1,1,1); sBox:SetAnchor(TOP,sHdr,BOTTOM,0,3)
    local sIc = WINDOW_MANAGER:CreateControl("$(parent)SIc",sBox,CT_TEXTURE); sIc:SetDimensions(48,48); sIc:SetAnchor(CENTER,sBox,CENTER,0,0)
    local sTi = WINDOW_MANAGER:CreateControl("$(parent)STi",detailPanel,CT_LABEL); sTi:SetFont("ZoFontGameSmall"); sTi:SetColor(1,1,1,1); sTi:SetHorizontalAlignment(TEXT_ALIGN_CENTER); sTi:SetWidth(172); sTi:SetMaxLineCount(2); sTi:SetAnchor(TOP,sBox,BOTTOM,0,3)
    local sCn = WINDOW_MANAGER:CreateControl("$(parent)SCn",detailPanel,CT_LABEL); sCn:SetFont("ZoFontWinH4"); sCn:SetHorizontalAlignment(TEXT_ALIGN_CENTER); sCn:SetWidth(170); sCn:SetAnchor(TOP,sTi,BOTTOM,0,1)
    local su = WINDOW_MANAGER:CreateControl("$(parent)Summary",detailPanel,CT_LABEL); su:SetFont("ZoFontGameSmall"); su:SetColor(1,0.84,0,1); su:SetHorizontalAlignment(TEXT_ALIGN_CENTER); su:SetWidth(175); su:SetAnchor(BOTTOM,detailPanel,BOTTOM,0,-34)
    local pb = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)PrevBtn",detailPanel,"ZO_DefaultButton"); pb:SetDimensions(50,26); pb:SetText("<"); pb:SetAnchor(BOTTOMLEFT,detailPanel,BOTTOMLEFT,10,-8)
    pb:SetHandler("OnClicked", function() if currentMedalPage > 1 then currentMedalPage = currentMedalPage - 1; KOTK.RefreshWindow() end end)
    local pl = WINDOW_MANAGER:CreateControl("$(parent)PageLbl",detailPanel,CT_LABEL); pl:SetFont("ZoFontGameBold"); pl:SetAnchor(BOTTOM,detailPanel,BOTTOM,0,-12)
    local nb = WINDOW_MANAGER:CreateControlFromVirtual("$(parent)NextBtn",detailPanel,"ZO_DefaultButton"); nb:SetDimensions(50,26); nb:SetText(">"); nb:SetAnchor(BOTTOMRIGHT,detailPanel,BOTTOMRIGHT,-10,-8)
    nb:SetHandler("OnClicked", function() local mp = math.ceil(#MEDAL_CATALOG/12); if currentMedalPage < mp then currentMedalPage = currentMedalPage + 1; KOTK.RefreshWindow() end end)
    detailPanel.mHdr=mHdr; detailPanel.mIc=mIc; detailPanel.mTi=mTi; detailPanel.mCn=mCn; detailPanel.sHdr=sHdr; detailPanel.sIc=sIc; detailPanel.sTi=sTi; detailPanel.sCn=sCn; detailPanel.summary=su; detailPanel.pageLbl=pl
  end
  for s = 1, 12 do
    if not cardPool[s] then
      local col, rIdx = (s-1)%4, math.floor((s-1)/4)
      local cd = WINDOW_MANAGER:CreateControl("KOTKMedalCard"..s, KOTKMainWindowContentArea, CT_CONTROL)
      cd:SetDimensions(125,126); cd:SetMouseEnabled(true); cd:SetAnchor(TOPLEFT,KOTKMainWindowContentArea,TOPLEFT,196+col*132,4+rIdx*133)
      local bg = WINDOW_MANAGER:CreateControl("$(parent)Bg",cd,CT_BACKDROP); bg:SetAnchorFill(); bg:SetCenterColor(0.09,0.11,0.15,0.88); bg:SetEdgeColor(0.35,0.35,0.4,0.6); bg:SetEdgeTexture("",1,1,1)
      local tx = WINDOW_MANAGER:CreateControl("$(parent)Tex",cd,CT_TEXTURE); tx:SetDimensions(38,38); tx:SetAnchor(TOP,cd,TOP,0,5)
      local nl = WINDOW_MANAGER:CreateControl("$(parent)Name",cd,CT_LABEL); nl:SetFont("ZoFontGameSmall"); nl:SetColor(1,0.84,0,1); nl:SetHorizontalAlignment(TEXT_ALIGN_CENTER); nl:SetWidth(122); nl:SetMaxLineCount(2); nl:SetAnchor(TOP,tx,BOTTOM,0,2)
      local dl = WINDOW_MANAGER:CreateControl("$(parent)Desc",cd,CT_LABEL); dl:SetFont("ZoFontGameSmall"); dl:SetColor(0.75,0.75,0.75,1); dl:SetHorizontalAlignment(TEXT_ALIGN_CENTER); dl:SetWidth(118); dl:SetMaxLineCount(2); dl:SetAnchor(TOP,nl,BOTTOM,0,1)
      local cl = WINDOW_MANAGER:CreateControl("$(parent)Cnt",cd,CT_LABEL); cl:SetFont("ZoFontGameBold"); cl:SetHorizontalAlignment(TEXT_ALIGN_CENTER); cl:SetWidth(110); cl:SetAnchor(BOTTOM,cd,BOTTOM,0,-3)
      cd:SetHandler("OnMouseEnter", function() bg:SetEdgeColor(1,0.82,0.15,1) end); cd:SetHandler("OnMouseExit", function() bg:SetEdgeColor(0.35,0.35,0.4,0.6) end)
      cd.bg=bg; cd.tex=tx; cd.nameLbl=nl; cd.descLbl=dl; cd.cntLbl=cl; cardPool[s]=cd
    end
  end
end

function KOTK.RefreshWindow() RefreshLangFlag(); if KOTK.SyncBGAssistsNow then KOTK.SyncBGAssistsNow() end;
  HideAllElements()
  local sv = GetSV(); local isFr = (sv and sv.language == "fr")
  if currentTab == 1 then
    local sd = KOTK.SessionData or {kills=0,deaths=0,assists=0,done=0,heal=0,taken=0}; local fmt = KOTK.FormatNumber or tostring
    local hdr = GetOrCreateRow(1); hdr.icon:SetTexture("EsoUI/Art/Campaign/campaign_tabIcon_leaderboard_up.dds")
    hdr.col1:SetText(isFr and "|cFFD700@COMPTE || PERSONNAGE|r" or "|cFFD700@ACCOUNT || CHARACTER|r")
    local hCols = {{key="k",col="|cFFD700",lbl="KILLS"},{key="d",col="|cFF5555",lbl="DEATHS"},{key="a",col="|c55CCFF",lbl="ASSISTS"},{key="dn",col="|cFFAA33",lbl="DONE"},{key="hl",col="|c00FF88",lbl="HEAL"},{key="tk",col="|cCCCCCC",lbl="TAKEN"}}
    for k=1,6 do local cInfo = hCols[k]; hdr.cols[k]:SetText(cInfo.col .. cInfo.lbl .. ((groupSortKey == cInfo.key) and "*" or "") .. "|r") end
    local m = {}; local pi = ((GetClassIcon and GetClassIcon(GetUnitClassId("player"))) or select(7, GetClassInfo(GetUnitClassId("player"))) or select(8, GetClassInfo(GetUnitClassId("player")))) or "EsoUI/Art/Campaign/campaign_tabIcon_leaderboard_up.dds"
    local pCp = GetUnitChampionPoints("player"); local pRank = (pCp and pCp > 0) and ("|t20:20:EsoUI/Art/Champion/champion_icon.dds|t |cFFD700CP " .. pCp .. "|r") or ("|cCCCCCCLvl " .. GetUnitLevel("player") .. "|r"); table.insert(m, { name="|cFFD700"..GetDisplayName().."|r |cCCCCCC|| "..zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "").."|r", cpInfo=pRank, icon=pi, hasAddon=true, k=sd.kills, d=sd.deaths, a=sd.assists, dn=sd.done, hl=sd.heal, tk=sd.taken })
    for i=1,GetGroupSize() do
      local u=GetGroupUnitTagByIndex(i)
      if u and not AreUnitsEqual("player",u) and IsUnitOnline(u) then
        local mn=GetUnitDisplayName(u); local charRaw = zo_strformat(SI_UNIT_NAME, GetUnitName(u) or ""); local rawGd = KOTK.GroupData and (KOTK.GroupData[mn] or KOTK.GroupData[string.lower(mn)] or KOTK.GroupData[charRaw] or KOTK.GroupData[string.lower(charRaw)])
      local gd = rawGd or { kills = 0, deaths = 0, assists = 0, done = 0, heal = 0, taken = 0, impactPts = 0 }
        local uCp = GetUnitChampionPoints(u); local uRank = (uCp and uCp > 0) and ("|t20:20:EsoUI/Art/Champion/champion_icon.dds|t |cFFD700CP " .. uCp .. "|r") or ("|cCCCCCCLvl " .. GetUnitLevel(u) .. "|r"); table.insert(m,{name=mn.." |cAAAAAA|| "..zo_strformat(SI_UNIT_NAME, GetUnitName(u)).."|r",cpInfo=uRank,icon=(GetClassIcon and GetClassIcon(GetUnitClassId(u))) or select(7,GetClassInfo(GetUnitClassId(u))) or select(8,GetClassInfo(GetUnitClassId(u))) or "EsoUI/Art/Icons/icon_missing.dds",hasAddon=(rawGd ~= nil),k=gd.kills,d=gd.deaths,a=gd.assists,dn=gd.done,hl=gd.heal,tk=gd.taken})
      end
    end
    table.sort(m, function(a, b) if a.hasAddon ~= b.hasAddon then return a.hasAddon end; local va, vb = a[groupSortKey] or 0, b[groupSortKey] or 0; if va ~= vb then return va > vb end; return (a.k ~= b.k) and (a.k > b.k) or (a.a > b.a) end)
    for idx,x in ipairs(m) do
      if idx<=11 then
        local r=GetOrCreateRow(idx+1); r.icon:SetTexture(x.icon); r.col1:SetText(x.name); r.col1.cpText = x.name .. "\n" .. (x.cpInfo or "")
        if x.hasAddon == false then
          for cIdx=1,6 do r.cols[cIdx]:SetText("|c888888NE|r") end
        else
          r.cols[1]:SetText("|cFFD700"..tostring(x.k).."|r")
          r.cols[2]:SetText("|cFF5555"..tostring(x.d).."|r")
          r.cols[3]:SetText("|c55CCFF"..tostring(x.a).."|r")
          r.cols[4]:SetText("|cFFAA33"..tostring(fmt(x.dn)).."|r")
          r.cols[5]:SetText("|c00FF88"..tostring(fmt(x.hl)).."|r")
          r.cols[6]:SetText("|cCCCCCC"..tostring(fmt(x.tk)).."|r")
        end
      end
    end
if not KOTKLegendLabel then local leg = WINDOW_MANAGER:CreateControl("KOTKLegendLabel", KOTKMainWindowContentArea, CT_LABEL); leg:SetFont("ZoFontGameBold"); leg:SetHorizontalAlignment(TEXT_ALIGN_LEFT); leg:SetAnchor(BOTTOMLEFT, KOTKMainWindowContentArea, BOTTOMLEFT, 6, -4) end
    KOTKLegendLabel:SetText(isFr and "|cFFD700NE|r = |cCCCCCCNon éligible (ce joueur ne possède pas l'addon \"King of the Kill\")|r" or "|cFFD700NE|r = |cCCCCCCNot Eligible (this player does not have the \"King of the Kill\" addon)|r"); KOTKLegendLabel:SetHidden(false)
  elseif currentTab == 3 then
    local gp = EnsureMmrGuidePanel(); gp:SetHidden(false)
    local tTxt = isFr and "COMMENT FONCTIONNE LE MMR INTELLIGENT (MVP) ?" or "HOW DOES THE SMART MVP MMR WORK?"; gp.title:SetText(tTxt)
    local fTxt = isFr and "|cFFD7001. Impact de base :|r Kill = +100 pts | Assist = +45 pts | Mort = -60 pts\n|cFFD7002. Contribution de rôle :|r Dégâts = +1 pt / 10k | Soins = +1.35 pt / 10k | Tank = +1.25 pt / 10k\n|cFFD7003. Bonus d'Exploits Explosifs :|r Multi-Kills rapides (+80 à +2200 pts) et séries sans mourir (+30 pts/kill dès 5, jusqu'à +6000 pts au 70e)." or "|cFFD7001. Core Impact:|r Kill = +100 pts | Assist = +45 pts | Death = -60 pts\n|cFFD7002. Role Contribution:|r Damage = +1 pt / 10k | Healing = +1.35 pt / 10k | Tanked = +1.25 pt / 10k\n|cFFD7003. Explosive Exploit Bonuses:|r Rapid Multi-Kills (+80 to +2200 pts) and unbroken streaks (+30 pts/kill from 5+, up to +6000 pts at 70)."
    gp.formula:SetText(fTxt)
    local hTxt = isFr and "LES 3 TITRES DE RÔLE MVP AUTOMATIQUES" or "THE 3 AUTOMATIC MVP ROLE TITLES"; gp.rolesHdr:SetText(hTxt)
    local rTxt = isFr and "|cFF5555• SEIGNEUR DE GUERRE :|r Exécutions, dégâts infligés et Multi-Kills.\n|c00FF88• ORACLE BIENFAISANT :|r Soins prodigués et assists.\n|c55CCFF• GARDIEN IMMORTEL :|r Dégâts encaissés en première ligne.\n|cFFD700• Compteur Carrière MVP :|r +1 validé uniquement en groupe de 6 joueurs minimum en Cyrodiil / Cité Impériale.\n|c55CCFF• Pourquoi les Assists sont uniquement en BG ?|r L'addon ne compte que vos coups de grâce (Kills). En Champ de Bataille, le jeu ESO fournit un compteur officiel d'Assists, alors qu'en Cyrodiil et Cité Impériale le jeu n'envoie pas d'événement d'assist aux addons." or "|cFF5555• WARLORD:|r Executions, raw damage dealt, and Multi-Kills.\n|c00FF88• BLESSED ORACLE:|r Healing output and assists.\n|c55CCFF• IMMORTAL GUARDIAN:|r Frontline damage tanked.\n|cFFD700• Career MVP Counter:|r +1 awarded only when validated in a group of 6+ players in Cyrodiil / Imperial City.\n|c55CCFF• Why are Assists tracked in BG only?|r The add-on strictly counts your own killing blows (Kills). In Battlegrounds, ESO provides an official Assist event, whereas in Cyrodiil and Imperial City the game does not send assist events to add-ons."
    gp.rolesBody:SetText(rTxt)
  else
    EnsureStatsSubTabs()
    if statsSubTab == 3 then
      if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(true) end; if KOTKMainWindowResetBtn then KOTKMainWindowResetBtn:SetHidden(true) end
      if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(true) end
      local dp = EnsureDuelsPanel(); dp:SetHidden(false)
      local data = GetDuelsCharData()
      dp.b1:SetText((duelsViewMode == 1 and "|cFFD700" or "") .. "1v1 DUELS" .. (duelsViewMode == 1 and "|r" or ""))
      dp.b2:SetText((duelsViewMode == 2 and "|cFFD700" or "") .. (isFr and "NÉMÉSIS CYRO / BG" or "NEMESIS CYRO / BG") .. (duelsViewMode == 2 and "|r" or ""))
      dp.br:SetText(isFr and "Réinitialiser" or "Reset")
      if duelsViewMode == 1 then
        local d1 = data.duels1v1
        local w, l = d1.wins or 0, d1.losses or 0
        local tot = w + l
        local wr = (tot > 0) and string.format("%.0f%%", (w / tot) * 100) or "0%"
        local rows = {}
        for name, r in pairs(d1.byOpponent) do
          table.insert(rows, { name = name, w = r.w or 0, l = r.l or 0, tot = (r.w or 0) + (r.l or 0), raw = r })
        end
        table.sort(rows, function(a, b) return (a.tot ~= b.tot) and (a.tot > b.tot) or (a.w > b.w) end)
        local top = rows[1]
        dp.c1H:SetText(isFr and "- BILAN DUELS 1v1 -" or "- 1v1 DUEL RECORD -")
        dp.c1V:SetText(isFr and string.format("|c00FF88%dV|r / |cFF5555%dD|r", w, l) or string.format("|c00FF88%dW|r / |cFF5555%dL|r", w, l))
        dp.c1S:SetText(string.format("Winrate : %s (%d)", wr, tot))
        dp.c2H:SetText(isFr and "- SÉRIE 1v1 -" or "- 1v1 STREAK -")
        dp.c2V:SetText(tostring(d1.winStreak or 0))
        dp.c2S:SetText(isFr and string.format("Record : %d", d1.bestWinStreak or 0) or string.format("Best: %d", d1.bestWinStreak or 0))
        dp.c3H:SetText(isFr and "- RIVAL 1v1 PRINCIPAL -" or "- TOP 1v1 RIVAL -")
        dp.c3V:SetText(top and top.name or "-")
        dp.c3S:SetText(top and (isFr and string.format("%dV - %dD", top.w, top.l) or string.format("%dW - %dL", top.w, top.l)) or (isFr and "Aucun duel" or "No duels yet"))
        dp.listHdr:SetText(isFr and "TOP 30 ADVERSAIRES 1v1 (CE PERSONNAGE)" or "TOP 30 1v1 OPPONENTS (THIS CHARACTER)")
        local out = {}
        for i = 1, math.min(30, #rows) do
          local r = rows[i]
          table.insert(out, isFr and string.format("%2d. %s  —  |c00FF88%dV|r / |cFF5555%dD|r", i, FormatRivalLabel(r.name, r.raw), r.w, r.l) or string.format("%2d. %s  —  |c00FF88%dW|r / |cFF5555%dL|r", i, FormatRivalLabel(r.name, r.raw), r.w, r.l))
        end
        local rCtrls = EnsureDuelRows(dp, dp.listCard, dp.listHdr); for i = 1, 30 do local rc = rCtrls[i]; if out[i] then rc:SetText(out[i]); rc.tipText = FormatRivalTooltip(rows[i].name, rows[i].raw, isFr); rc:SetHidden(false) else rc.tipText = nil; rc:SetHidden(true) end end; dp.listBody:SetHidden(#out > 0); if #out == 0 then dp.listBody:SetText(isFr and "Aucun duel 1v1 enregistré pour ce personnage." or "No 1v1 duels recorded for this character yet.") end
      else
        local rows, prey, bane = {}, nil, nil
        for name, r in pairs(data.nemesis.byOpponent) do
          local item = { name = name, k = r.k or 0, d = r.d or 0, z = r.z or "Cyro", tot = (r.k or 0) + (r.d or 0), raw = r }
          table.insert(rows, item)
          if item.k > 0 and (not prey or item.k > prey.k) then prey = item end
          if item.d > 0 and (not bane or item.d > bane.d) then bane = item end
        end
        table.sort(rows, function(a, b) return (a.tot ~= b.tot) and (a.tot > b.tot) or (a.k > b.k) end)
        dp.c1H:SetText(isFr and "- PROIE FAVORITE -" or "- FAVORITE PREY -")
        dp.c1V:SetText(prey and prey.name or "-")
        dp.c1S:SetText(prey and string.format("%d Kills (%s)", prey.k, prey.z) or "-")
        dp.c2H:SetText(isFr and "- BÊTE NOIRE (NÉMÉSIS) -" or "- NEMESIS -")
        dp.c2V:SetText(bane and bane.name or "-")
        dp.c2S:SetText(bane and string.format("%d Morts (%s)", bane.d, bane.z) or "-")
        dp.c3H:SetText(isFr and "- RIVAUX SUIVIS -" or "- TRACKED RIVALS -")
        dp.c3V:SetText(string.format("%d / 30", #rows))
        dp.c3S:SetText("Cyrodiil / IC / BG")
        dp.listHdr:SetText(isFr and "TOP 30 NÉMÉSIS CYRO / IC / BG (CE PERSONNAGE)" or "TOP 30 NEMESIS CYRO / IC / BG (THIS CHARACTER)")
        local out = {}
        for i = 1, math.min(30, #rows) do
          local r = rows[i]
          table.insert(out, string.format("%2d. [%s] %s  —  |cFFD700%dK|r / |cFF5555%dD|r", i, r.z, FormatRivalLabel(r.name, r.raw), r.k, r.d))
        end
        local rCtrls = EnsureDuelRows(dp, dp.listCard, dp.listHdr); for i = 1, 30 do local rc = rCtrls[i]; if out[i] then rc:SetText(out[i]); rc.tipText = FormatRivalTooltip(rows[i].name, rows[i].raw, isFr); rc:SetHidden(false) else rc.tipText = nil; rc:SetHidden(true) end end; dp.listBody:SetHidden(#out > 0); if #out == 0 then dp.listBody:SetText(isFr and "Aucun affrontement PvP enregistré pour ce personnage." or "No PvP encounters recorded for this character yet.") end
      end
    elseif statsSubTab == 2 then
      if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(KOTK.SharedDaily ~= nil); KOTKMainWindowShareBtn:SetText(isFr and "Partager stats du jour" or "Share Daily Stats") end; if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(true) end
      
      local dp = EnsureDailyPanel(); dp:SetHidden(false)
      local ds = KOTK.SharedDaily and KOTK.SharedDaily.stats or GetDailyCharData(); if KOTK.SharedDaily then if subTabBackBtn then subTabBackBtn:SetHidden(true) end; if subTabMedalsBtn then subTabMedalsBtn:SetHidden(true) end; if subTabDailyBtn then subTabDailyBtn:SetHidden(true) end; if subTabDuelsBtn then subTabDuelsBtn:SetHidden(true) end; if duelsPanel then duelsPanel:SetHidden(true) end; local sb = EnsureSharedBackBtn(); if sb then sb:SetText(isFr and "< Mon Profil" or "< My Profile"); sb:SetHidden(false) end; local shLbl = EnsureSharedOwnerHeader(); if KOTKMainWindowTitle then KOTKMainWindowTitle:SetText("KING OF THE KILL") end; if shLbl then shLbl:SetText((isFr and "|cFFAA00STATS DU JOUR :|r |cFFFFFF" or "|cFFAA00DAILY REPORT:|r |cFFFFFF") .. KOTK.SharedDaily.owner .. "|r"); shLbl:SetHidden(false) end end; local fmt = KOTK.FormatNumber or tostring
      if KOTK.SharedDaily and KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(true) end
      local charName = KOTK.SharedDaily and KOTK.SharedDaily.owner or zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "")
      local k, dth = ds.kills or 0, ds.deaths or 0
      local kd = (dth > 0) and string.format("%.2f", k / dth) or tostring(k)
      local mData = { k=k, d=dth, a=ds.assists or 0, dn=ds.done or 0, hl=ds.heal or 0, tk=ds.taken or 0, imp=ds.impactPts or 0 }
      local mmrDay = ComputeSmartMMR(mData)
      local roleTxt = GetMvpArchetypeTitle and GetMvpArchetypeTitle(mData, isFr) or (isFr and "Combattant PvP" or "PvP Fighter")
      local remS = (GetTimeUntilNextDailyLoginRewardClaimS and GetTimeUntilNextDailyLoginRewardClaimS()) or 0
      local hRem, mRem = math.floor(remS / 3600), math.floor((remS % 3600) / 60)

      dp.title:SetText(isFr and ("TABLEAU DE CHASSE DU JOUR — " .. charName) or ("DAILY WAR REPORT — " .. charName))
      dp.sub:SetText(isFr and string.format("Cumul multi-zones persistant  |  Reset serveur ESO dans %dh %02dm", hRem, mRem)
                         or string.format("Persistent multi-zone tracking  |  ESO server daily reset in %dh %02dm", hRem, mRem))

      dp.c1H:SetText(isFr and "- LÉTHALITÉ (K / D) -" or "- LETHALITY (K / D) -")
      dp.c1V:SetText(string.format("|cFFD700%d|r  /  |cFF5555%d|r", k, dth))
      dp.c1S:SetText(isFr and ("Ratio K/D : " .. kd) or ("K/D Ratio: " .. kd))

      dp.c2H:SetText(isFr and "- SÉRIE MAX DU JOUR -" or "- BEST STREAK TODAY -")
      dp.c2V:SetText(tostring(ds.bestStreak or 0))
      dp.c2S:SetText(isFr and "Kills sans mourir" or "Unbroken Kills")

      dp.c3H:SetText(isFr and "- SCORE MMR DU JOUR -" or "- DAILY MMR RATING -")
      dp.c3V:SetText(fmt(mmrDay))
      dp.c3S:SetText(roleTxt)

      dp.b1H:SetText(isFr and "IMPACT AU COMBAT" or "COMBAT IMPACT")
      dp.b1B:SetText(isFr and string.format(
        "|cFFAA33• Dégâts infligés :|r  %s\n|c00FF88• Soins prodigués :|r  %s\n|cCCCCCC• Dégâts encaissés :|r  %s\n|c55CCFF• Soutiens (Assists) :|r  %d",
        fmt(ds.done or 0), fmt(ds.heal or 0), fmt(ds.taken or 0), ds.assists or 0
      ) or string.format(
        "|cFFAA33• Damage Done:|r  %s\n|c00FF88• Healing Done:|r  %s\n|cCCCCCC• Damage Tanked:|r  %s\n|c55CCFF• Assists:|r  %d",
        fmt(ds.done or 0), fmt(ds.heal or 0), fmt(ds.taken or 0), ds.assists or 0
      ))

      dp.b2H:SetText(isFr and "BUTIN & RÉCOMPENSES PVP" or "PVP SPOILS & CURRENCY")
      dp.b2B:SetText(isFr and string.format(
        "|c44FF88• Points d'Alliance (AP) :|r  %s\n\n|c55CCFF• Pierres de Tel Var :|r  %s\n\n|c888888• Personnage :|r  %s",
        fmt(ds.apGained or 0), fmt(ds.telvarGained or 0), charName
      ) or string.format(
        "|c44FF88• Alliance Points (AP):|r  %s\n\n|c55CCFF• Tel Var Stones:|r  %s\n\n|c888888• Character:|r  %s",
        fmt(ds.apGained or 0), fmt(ds.telvarGained or 0), charName
      ))
    else
      if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(isSh or KOTK.SharedDaily ~= nil); KOTKMainWindowShareBtn:SetText(isFr and "Partager mes exploits" or "Share Stats") end
      
      EnsureShowcaseControls(); detailPanel:SetHidden(false)
    local isSh = (KOTK.SharedView ~= nil); local st = isSh and KOTK.SharedView.stats or ((sv and sv.allTimeStats) or {totalKills=0,bestStreak=0,mvpCount=0,medals={}})
    local mp = math.ceil(#MEDAL_CATALOG/12); if currentMedalPage > mp then currentMedalPage = mp end; detailPanel.pageLbl:SetText(currentMedalPage.." / "..mp)
    local secCount = 0; for _, sk in ipairs({"S_30","S_50"}) do if ((st.medals and st.medals[sk]) or 0) > 0 or (not isSh and sv and sv["unlocked_"..sk]) then secCount = secCount + 1 end end
    local hasUlt = ((st.totalKills or 0) >= (st.bestStreak or 0)) and (((st.medals and st.medals["S_70"]) or 0) > 0 or (not isSh and sv and sv["unlocked_S_70"]))
    local shLbl = EnsureSharedOwnerHeader()
    if isSh then
      if KOTKMainWindowTitle then KOTKMainWindowTitle:SetText("KING OF THE KILL") end; if subTabBackBtn then subTabBackBtn:SetHidden(true) end; if subTabMedalsBtn then subTabMedalsBtn:SetHidden(true) end; if subTabDailyBtn then subTabDailyBtn:SetHidden(true) end
      if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(true) end; if KOTKMainWindowResetBtn then KOTKMainWindowResetBtn:SetHidden(true) end;
      if KOTKMainWindowTabGroup then KOTKMainWindowTabGroup:SetHidden(true) end; if KOTKMainWindowTabMmr then KOTKMainWindowTabMmr:SetHidden(true) end; if KOTKMainWindowTabDaily then KOTKMainWindowTabDaily:SetHidden(true) end; if KOTKMainWindowTabStats then KOTKMainWindowTabStats:SetHidden(true) end; if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(KOTK.SharedDaily ~= nil); KOTKMainWindowShareBtn:SetText(isFr and "Partager stats du jour" or "Share Daily Stats") end; if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(true) end; if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(true) end
      local sb = EnsureSharedBackBtn(); if sb then sb:SetText(isFr and "< Mon Profil" or "< My Profile"); sb:SetHidden(false) end
      if shLbl then shLbl:SetText((hasUlt and "|cFF4444[HÉRAUT] |r" or "") .. "|cFFAA00HALL OF FAME :|r |cFFFFFF" .. KOTK.SharedView.owner .. "|r"); shLbl:SetHidden(false) end
    else if shLbl then shLbl:SetHidden(true) end end
    local ultTxt = hasUlt and (isFr and "\n|cFF4444Ultime : Débloqué !|r" or "\n|cFF4444Ultimate: Unlocked!|r") or ""
    detailPanel.summary:SetText(string.format(isFr and "|cFFD700MVP : %d|r\nTotal Kills (All-Time) : %d\nSérie Max (All-Time) : %d\n|cFFAA00%s : %d / 2|r%s" or "|cFFD700MVP: %d|r\nTotal Kills (All-Time): %d\nBest Streak (All-Time): %d\n|cFFAA00%s: %d / 2|r%s", st.mvpCount or 0, st.totalKills or 0, st.bestStreak or 0, isFr and "Reliques Secrètes" or "Secret Relics", secCount, ultTxt))
    UpdateDetailPanel(selectedMedalIndex, st, isFr)
    local sIdx = (currentMedalPage-1)*12+1
    for s=1,12 do
      local mi = sIdx+s-1; local med = MEDAL_CATALOG[mi]
      if med then
        local cd = cardPool[s]; cd:SetHidden(false); local cnt=(st.medals and st.medals[med.key]) or 0
        local isSecretPiece = (med.key == "S_30" or med.key == "S_50" or med.key == "S_70")
        if isSecretPiece and cnt > 0 and not isSh and sv then sv["unlocked_"..med.key] = true end
        local isSecretLocked = (isSecretPiece and cnt <= 0 and (isSh or not (sv and sv["unlocked_"..med.key])))
        if not cd.lockTex then local lk = WINDOW_MANAGER:CreateControl("$(parent)Lock", cd, CT_TEXTURE); lk:SetDimensions(24, 24); lk:SetAnchor(BOTTOMRIGHT, cd.tex, BOTTOMRIGHT, 4, 4); lk:SetDrawLevel(2); lk:SetTexture("EsoUI/Art/Miscellaneous/locked_icon.dds"); cd.lockTex = lk end
        if isSecretLocked then
          cd.tex:SetTexture("EsoUI/Art/Icons/icon_missing.dds"); cd.tex:SetColor(0.75, 0.75, 0.85, 1); cd.tex:SetAlpha(0.85); cd.lockTex:SetHidden(false)
          cd.bg:SetEdgeColor(0.65, 0.52, 0.2, 0.75); cd.bg:SetCenterColor(0.08, 0.09, 0.13, 0.92)
          cd.nameLbl:SetText("|cCCA43B" .. ((med.key == "S_30") and (isFr and "SECRÈTE (1/2)" or "SECRET (1/2)") or ((med.key == "S_50") and (isFr and "SECRÈTE (2/2)" or "SECRET (2/2)") or (isFr and "ULTIME" or "ULTIMATE"))) .. "|r")
          if cd.descLbl then cd.descLbl:SetText(type(isFr and "Verrouillé" or "Locked") == "function" and (isFr and "Verrouillé" or "Locked")(isFr) or isFr and "Verrouillé" or "Locked") end; cd.cntLbl:SetText("|c666666x0|r")
        else
          cd.tex:SetColor(1, 1, 1, 1); cd.tex:SetTexture(INTERNAL.GetTierIcon and INTERNAL.GetTierIcon(med.svKey) or "EsoUI/Art/AvA/AvA_rankIcon_50.dds"); cd.tex:SetAlpha(cnt>0 and 1 or 0.45); cd.lockTex:SetHidden(true)
          if med.key == "S_70" then cd.bg:SetEdgeColor(1, 0.75, 0.1, 1); cd.bg:SetCenterColor(0.18, 0.08, 0.08, 0.95) else cd.bg:SetEdgeColor(0.35, 0.35, 0.4, 0.6); cd.bg:SetCenterColor(0.09, 0.11, 0.15, 0.88) end
          cd.nameLbl:SetText(INTERNAL.GetTierTitle and INTERNAL.GetTierTitle(med.tKey or med.key) or ""); if cd.descLbl then cd.descLbl:SetText(type(isFr and med.descFr or med.descEn) == "function" and (isFr and med.descFr or med.descEn)(isFr) or isFr and med.descFr or med.descEn) end
          local dispCnt = (isSecretPiece and not isSecretLocked) and math.max(1, cnt) or cnt; cd.cntLbl:SetText(dispCnt>0 and ("|c00FF88x"..dispCnt.."|r") or "|c777777x0|r")
        end
      end
    end
  if (KOTK.SharedView ~= nil or KOTK.SharedDaily ~= nil) and KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(true) end
  end
  end
end

function KOTK.SwitchTab(t)
  if t == 2 and currentTab ~= 2 then statsSubTab = 1 end
  KOTK.SharedView = nil; KOTK.SharedDaily = nil; currentTab = t
  if KOTKMainWindowShareBtn then KOTKMainWindowShareBtn:SetHidden(t ~= 2) end
  if KOTKMainWindowResetBtn then KOTKMainWindowResetBtn:SetHidden(t ~= 1) end
  if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(t ~= 1) end; 
  KOTK.RefreshWindow()
end

local B36 = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ"
local function ToB36Pair(n) n = math.max(0, math.min(1295, math.floor(n or 0))); local hi = math.floor(n / 36); local lo = n % 36; return string.sub(B36, hi+1, hi+1) .. string.sub(B36, lo+1, lo+1) end
local function FromB36Pair(s) local c1, c2 = string.sub(s or "00", 1, 1), string.sub(s or "00", 2, 2); local i1, i2 = string.find(B36, c1, 1, true), string.find(B36, c2, 1, true); return ((i1 and (i1-1) or 0) * 36) + (i2 and (i2-1) or 0) end
local function FromB36Char(c) local i = string.find(B36, c or "0", 1, true) return i and (i-1) or 0 end
local CLASS_SHORT = { [1]="DK", [2]="SORC", [3]="NB", [4]="WARDEN", [5]="NECRO", [6]="TEMPLAR", [117]="ARCANIST" }

function KOTK.ShareDailyStatsToChat()
  local ds = GetDailyCharData()
  local charN = zo_strformat(SI_UNIT_NAME, GetUnitName("player") or ""):gsub("[:%-_|]", " ")
  local accN = (GetDisplayName() or ""):gsub("[:%-_|]", "")
  local clsShort = CLASS_SHORT[GetUnitClassId("player")] or "PVP"
  local cleanOwner = (accN ~= "") and (charN .. " (" .. accN .. ") / " .. clsShort) or (charN .. " / " .. clsShort)
  local payload = table.concat({
    "DAY", cleanOwner,
    tostring(math.floor(ds.kills or 0)),
    tostring(math.floor(ds.deaths or 0)),
    tostring(math.floor(ds.assists or 0)),
    tostring(math.floor(ds.bestStreak or 0)),
    tostring(math.floor(ds.done or 0)),
    tostring(math.floor(ds.heal or 0)),
    tostring(math.floor(ds.taken or 0)),
    tostring(math.floor(ds.apGained or 0)),
    tostring(math.floor(ds.telvarGained or 0)),
    tostring(math.floor(ds.impactPts or 0))
  }, "-")
  local sv = GetSV(); local isFr = (sv and sv.language == "fr")
  local tag = isFr and "K-O-K Jour : " or "K-O-K Daily : "
  local lk = ZO_LinkHandler_CreateLink(tag .. cleanOwner, nil, KOTK_LINK_TYPE, payload)
  if CHAT_SYSTEM then CHAT_SYSTEM:Maximize() end
  zo_callLater(function() if StartChatInput then StartChatInput(lk) end end, 60)
end
SLASH_COMMANDS["/kotkdailyshare"] = KOTK.ShareDailyStatsToChat
function KOTK.ShareStatsToChat()
  local sv = GetSV(); local st = (sv and sv.allTimeStats) or {totalKills=0,bestStreak=0,mvpCount=0,medals={}}; local m = st.medals or {}
  local charN = zo_strformat(SI_UNIT_NAME, GetUnitName("player") or ""):gsub("[:%-_|]", " "); local accN = (GetDisplayName() or ""):gsub("[:%-_|]", ""); local clsShort = CLASS_SHORT[GetUnitClassId("player")] or "PVP"
  local cleanOwner = (accN ~= "") and (charN .. " (" .. accN .. ") / " .. clsShort) or (charN .. " / " .. clsShort)
  local packed = {}; for i, med in ipairs(MEDAL_CATALOG) do local v = m[med.key] or 0; if v <= 0 and sv and sv["unlocked_"..med.key] then v = 1 end; packed[i] = ToB36Pair(v) end
  local payload = cleanOwner .. "-" .. tostring(st.totalKills or 0) .. "-" .. tostring(st.bestStreak or 0) .. "-" .. table.concat(packed) .. "-" .. tostring(st.mvpCount or 0)
  local lk = ZO_LinkHandler_CreateLink("K-O-K : "..cleanOwner, nil, KOTK_LINK_TYPE, payload)
  if CHAT_SYSTEM then CHAT_SYSTEM:Maximize() end; zo_callLater(function() if StartChatInput then StartChatInput(lk) end end, 60)
end
SLASH_COMMANDS["/kotkshare"] = KOTK.ShareStatsToChat

local function OpenSharedKOTKData(data)
  if not data or data == "" then return false end
  local sep = string.find(data, "%-") and "%-" or "_"; local v = { zo_strsplit(sep, data) }
  if v[1] == "DAY" and #v >= 12 then
    KOTK.SharedView = nil
    KOTK.SharedDaily = {
      owner = v[2] or "Player",
      stats = {
        kills = tonumber(v[3]) or 0, deaths = tonumber(v[4]) or 0, assists = tonumber(v[5]) or 0,
        bestStreak = tonumber(v[6]) or 0, done = tonumber(v[7]) or 0, heal = tonumber(v[8]) or 0,
        taken = tonumber(v[9]) or 0, apGained = tonumber(v[10]) or 0, telvarGained = tonumber(v[11]) or 0,
        impactPts = tonumber(v[12]) or 0
      }
    }
    currentTab = 2; statsSubTab = 2
    if KOTKMainWindowResetBtn then KOTKMainWindowResetBtn:SetHidden(true) end; if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(true) end
    KOTKMainWindow:SetHidden(false); KOTK.RefreshWindow(); return true
  end
  KOTK.SharedDaily = nil
  if #v >= 4 then
    local sm = {}
    if #v[4] >= (#MEDAL_CATALOG * 2) then for i, med in ipairs(MEDAL_CATALOG) do sm[med.key] = FromB36Pair(string.sub(v[4], (i*2)-1, i*2)) end
    elseif #v[4] >= #MEDAL_CATALOG then for i, med in ipairs(MEDAL_CATALOG) do sm[med.key] = FromB36Char(string.sub(v[4], i, i)) end
    else for i, med in ipairs(MEDAL_CATALOG) do sm[med.key] = tonumber(v[3+i]) or 0 end end
    KOTK.SharedDaily = nil; statsSubTab = 1; currentTab = 2;
  KOTK.SharedView = { owner=v[1] or "Player", stats={ totalKills=tonumber(v[2]) or 0, bestStreak=tonumber(v[3]) or 0, mvpCount=tonumber(v[5]) or 0, medals=sm } }
    currentTab = 2; currentMedalPage = 1
    if KOTKMainWindowResetBtn then KOTKMainWindowResetBtn:SetHidden(true) end; if KOTKMainWindowMvpBtn then KOTKMainWindowMvpBtn:SetHidden(true) end
    KOTKMainWindow:SetHidden(false); KOTK.RefreshWindow(); return true
  end
  return false
end

local function OnKOTKLinkEvent(link, button, _, _, linkType, ...) if linkType == KOTK_LINK_TYPE then if button == MOUSE_BUTTON_INDEX_LEFT then OpenSharedKOTKData(table.concat({...}, ":")) end return true end end
if LibChatMessage then LibChatMessage:RegisterCustomChatLink(KOTK_LINK_TYPE, function(_, _, data, displayText) return "|cFFD700" .. ZO_LinkHandler_CreateLinkWithoutBrackets(displayText, nil, KOTK_LINK_TYPE, data) .. "|r" end) end
if LINK_HANDLER then LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_CLICKED_EVENT, OnKOTKLinkEvent); LINK_HANDLER:RegisterCallback(LINK_HANDLER.LINK_MOUSE_UP_EVENT, OnKOTKLinkEvent) end
ZO_PreHook("ZO_AlertEvent", function(eventId) if eventId == EVENT_LINK_HANDLER_UNSUPPORTED_LINK_TYPE then return true end end)

local KOTKTopBarBtn, KOTK_MENU_CAT, KOTK_MvpClaimedThisSession = false, nil, false
local function CreateTopRightButton()
  if KOTKTopBarBtn then return end; local LMM = LibMainMenu2; if LMM then KOTKTopBarBtn = true;
    ZO_CreateStringId("SI_KOTK_MENU_TITLE", "King of the Kill")
    local closer = WINDOW_MANAGER:CreateControl("KOTKOutsideCloser", GuiRoot, CT_CONTROL); closer:SetAnchorFill(); closer:SetMouseEnabled(true); closer:SetDrawLevel(0); closer:SetDrawLayer(DL_BACKGROUND)
    closer:SetHandler("OnMouseUp", function(_, btn) if btn == MOUSE_BUTTON_INDEX_LEFT then SCENE_MANAGER:ShowBaseScene() end end)
    local sc = ZO_Scene:New("KOTKDashboardScene", SCENE_MANAGER); sc:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    if FRAME_PLAYER_FRAGMENT then sc:AddFragment(FRAME_PLAYER_FRAGMENT) end; if FRAME_TARGET_STANDARD_RIGHT_PANEL_FRAGMENT then sc:AddFragment(FRAME_TARGET_STANDARD_RIGHT_PANEL_FRAGMENT) end
    if CHAT_WINDOW_FRAGMENT then sc:AddFragment(CHAT_WINDOW_FRAGMENT) end; if MINIMIZED_CHAT_FRAGMENT then sc:AddFragment(MINIMIZED_CHAT_FRAGMENT) end
    sc:AddFragment(ZO_SimpleSceneFragment:New(closer)); sc:AddFragment(ZO_SimpleSceneFragment:New(KOTKMainWindow))
    sc:RegisterCallback("StateChange", function(_,s) if s==SCENE_SHOWING then KOTK.RefreshWindow() elseif s==SCENE_HIDDEN and KOTK.SharedView ~= nil then KOTK.SharedView = nil; KOTK.SharedDaily = nil; currentTab = 1 end end)
    local cat = { categoryName=SI_KOTK_MENU_TITLE, normal="EsoUI/Art/Campaign/campaign_tabIcon_leaderboard_up.dds", pressed="EsoUI/Art/Campaign/campaign_tabIcon_leaderboard_down.dds", highlight="EsoUI/Art/Campaign/campaign_tabIcon_leaderboard_over.dds", callback=function() if SCENE_MANAGER:IsShowing("KOTKDashboardScene") then SCENE_MANAGER:ShowBaseScene() else LMM:ToggleCategory(KOTK_MENU_CAT) end end }
    local ico = {{ categoryName=SI_KOTK_MENU_TITLE, descriptor="KOTKDashboardScene", normal=cat.normal, pressed=cat.pressed, highlight=cat.highlight }}
    SCENE_MANAGER:AddSceneGroup("KOTKSceneGroup", ZO_SceneGroup:New("KOTKDashboardScene"))
    KOTK_MENU_CAT = LMM:AddCategory(cat); LMM:AddSceneGroup(KOTK_MENU_CAT, "KOTKSceneGroup", ico); LMM:AddMenuItem("KOTKSceneGroup", cat)
  end
end

SLASH_COMMANDS["/kotk"] = function()
  if KOTKMainWindow:IsHidden() and KOTK.SharedView ~= nil then KOTK.SharedView = nil; KOTK.SharedDaily = nil; currentTab = 1 end
  if LibMainMenu2 and KOTK_MENU_CAT then LibMainMenu2:ToggleCategory(KOTK_MENU_CAT) else KOTKMainWindow:SetHidden(not KOTKMainWindow:IsHidden()); if not KOTKMainWindow:IsHidden() then KOTK.RefreshWindow() end end
end

EVENT_MANAGER:RegisterForEvent("KOTKDashboardInit", EVENT_PLAYER_ACTIVATED, function()
  CreateTopRightButton()
  if KOTKLiveHud and not KOTKLiveHud._sceneAdded then
    KOTKLiveHud._sceneAdded = true; local f = ZO_SimpleSceneFragment:New(KOTKLiveHud)
    f:RegisterCallback("StateChange", function(_, s) if s == SCENE_SHOWN then zo_callLater(function() KOTK.UpdateHudDisplay() end, 200) end end)
    HUD_SCENE:AddFragment(f); HUD_UI_SCENE:AddFragment(f)
  end
  local sv = GetSV()
  if sv and sv.hudX and sv.hudY and KOTKLiveHud then KOTKLiveHud:ClearAnchors(); if sv.hudCentered then KOTKLiveHud:SetAnchor(CENTER, GuiRoot, CENTER, sv.hudX, sv.hudY) else KOTKLiveHud:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.hudX, sv.hudY) end end
  zo_callLater(function() KOTK.UpdateHudDisplay() end, 250)
end)

EVENT_MANAGER:RegisterForEvent("KOTKSessionCapture", EVENT_CAPTURE_AREA_STATUS, function(_,_,_,_,_,ins) if ins then KOTK.RecordCapture() end end)
EVENT_MANAGER:RegisterForEvent("KOTKSessionBGAssist", EVENT_BATTLEGROUND_KILL, function(_,_,_,_,kn,_,_,kt) if kt==BATTLEGROUND_KILL_TYPE_ASSIST and zo_strformat(SI_UNIT_NAME,kn)==zo_strformat(SI_UNIT_NAME, GetUnitName("player") or "") then KOTK.RecordAssist() end end)
local voteState = { active = false, initiator = "", yesVoters = {}, expectedVoters = {}, totalExpected = 0 }
ESO_Dialogs["KOTK_MVP_READY_CHECK"] = {
  gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC }, title = { text = "KING OF THE KILL — MVP" }, mainText = { text = "<<1>>" },
  buttons = {
    { text = SI_DIALOG_ACCEPT, callback = function() if KOTK.SendMvpVoteResponse then KOTK.SendMvpVoteResponse(true) end end },
    { text = SI_DIALOG_DECLINE, callback = function() if KOTK.SendMvpVoteResponse then KOTK.SendMvpVoteResponse(false) end end },
  },
}

local function RevealMvpForEveryone()
  local mvp, roleTitle = KOTK.ShowSessionMVP(false); if not mvp then return end
  local sv = GetSV(); local isFr = (sv and sv.language == "fr")
  if sv and not KOTK_MvpClaimedThisSession and IsPlayerInAvAWorld() and GetGroupSize() >= 6 and mvp.name == GetDisplayName() and (mvp.mmr or 0) > 0 then
    KOTK_MvpClaimedThisSession = true; sv.allTimeStats = sv.allTimeStats or { totalKills=0, bestStreak=0, mvpCount=0, medals={} }; sv.allTimeStats.mvpCount = (sv.allTimeStats.mvpCount or 0) + 1
  end
  local shortRole = zo_strtrim(roleTitle:match("^([^%(]+)") or roleTitle)
  d(isFr and string.format("|cFFD700[King of the Kill — MVP Validé]|r %s (%s) — |c00FF88%s|r | MMR : %d pts (%dK / %dA)", mvp.name, mvp.char, shortRole, mvp.mmr, mvp.k, mvp.a)
         or string.format("|cFFD700[King of the Kill — MVP Confirmed]|r %s (%s) — |c00FF88%s|r | MMR: %d pts (%dK / %dA)", mvp.name, mvp.char, shortRole, mvp.mmr, mvp.k, mvp.a))
end

local function GetAddonSquadList()
  local me = GetDisplayName(); local list = { [me] = true }; local count = 1
  for i = 1, GetGroupSize() do local u = GetGroupUnitTagByIndex(i); if u and DoesUnitExist(u) and IsUnitOnline(u) then local acc = GetUnitDisplayName(u); if acc and acc ~= "" and acc ~= me and KOTK.GroupData and (KOTK.GroupData[acc] or KOTK.GroupData[string.lower(acc)]) then list[acc] = true; count = count + 1 end end end
  return list, count
end

local function CheckVoteCompletion(lastVoter)
  if not voteState.active then return end
  local yesCount = 0; for acc, _ in pairs(voteState.expectedVoters) do if voteState.yesVoters[acc] then yesCount = yesCount + 1 end end
  local sv = GetSV(); local isFr = (sv and sv.language == "fr")
  if lastVoter and yesCount < voteState.totalExpected then
    d(isFr and string.format("|c55CCFF[K-O-K] Vote MVP : %d/%d validés (%s est prêt)|r", yesCount, voteState.totalExpected, lastVoter) or string.format("|c55CCFF[K-O-K] MVP Vote: %d/%d confirmed (%s is ready)|r", yesCount, voteState.totalExpected, lastVoter))
  end
  if yesCount >= voteState.totalExpected then voteState.active = false; EVENT_MANAGER:UnregisterForUpdate("KOTKMvpVoteTimeout"); ZO_Dialogs_ReleaseDialog("KOTK_MVP_READY_CHECK"); RevealMvpForEveryone() end
end

function KOTK.SendMvpVoteResponse(accepted)
  local me = GetDisplayName()
  if not IsUnitGrouped("player") or GetGroupSize() <= 1 then if accepted then RevealMvpForEveryone() end return end
  if accepted then voteState.yesVoters[me] = true; if PingMap then if WORLD_MAP_SCENE and not WORLD_MAP_SCENE:IsShowing() and SetMapToPlayerLocation and (not GetMapType or GetMapType() ~= MAPTYPE_ZONE) then SetMapToPlayerLocation() end; KOTK.LastPriorityPingMs = GetGameTimeMilliseconds(); if LibMapPing and LibMapPing.PingMap then pcall(function() LibMapPing:PingMap(MAP_PING_TYPE_PLAYER, MAP_TYPE_LOCATION_CHANGED, 0.1950, 0.0011) end) else pcall(PingMap, MAP_PING_TYPE_PLAYER, MAP_DISPLAY_TYPE_MAP, 0.1950, 0.0011) end end; CheckVoteCompletion(me)
  else voteState.active = false; EVENT_MANAGER:UnregisterForUpdate("KOTKMvpVoteTimeout"); if PingMap then if WORLD_MAP_SCENE and not WORLD_MAP_SCENE:IsShowing() and SetMapToPlayerLocation and (not GetMapType or GetMapType() ~= MAPTYPE_ZONE) then SetMapToPlayerLocation() end; KOTK.LastPriorityPingMs = GetGameTimeMilliseconds(); if LibMapPing and LibMapPing.PingMap then pcall(function() LibMapPing:PingMap(MAP_PING_TYPE_PLAYER, MAP_TYPE_LOCATION_CHANGED, 0.1950, 0.0022) end) else pcall(PingMap, MAP_PING_TYPE_PLAYER, MAP_DISPLAY_TYPE_MAP, 0.1950, 0.0022) end end; local sv = GetSV(); d((sv and sv.language == "fr") and "|cFF5555[K-O-K] Vote MVP refusé.|r" or "|cFF5555[K-O-K] MVP vote declined.|r") end
end

function KOTK.StartMvpVote()
  local sv = GetSV(); local isFr = (sv and sv.language == "fr"); local me = GetDisplayName()
  if not IsUnitGrouped("player") or GetGroupSize() <= 1 then RevealMvpForEveryone() return end
  local expected, count = GetAddonSquadList(); if count <= 1 then RevealMvpForEveryone() return end
  voteState = { active = true, initiator = me, yesVoters = { [me] = true }, expectedVoters = expected, totalExpected = count }
  if PingMap then if WORLD_MAP_SCENE and not WORLD_MAP_SCENE:IsShowing() and SetMapToPlayerLocation and (not GetMapType or GetMapType() ~= MAPTYPE_ZONE) then SetMapToPlayerLocation() end; KOTK.LastPriorityPingMs = GetGameTimeMilliseconds(); if LibMapPing and LibMapPing.PingMap then pcall(function() LibMapPing:PingMap(MAP_PING_TYPE_PLAYER, MAP_TYPE_LOCATION_CHANGED, 0.1950, 0.0033) end) else pcall(PingMap, MAP_PING_TYPE_PLAYER, MAP_DISPLAY_TYPE_MAP, 0.1950, 0.0033) end end
  d(isFr and string.format("|cFFD700[K-O-K]|r Vote MVP lancé (1/%d validé — en attente des %d équipiers équipés de l'addon)...", count, count - 1) or string.format("|cFFD700[K-O-K]|r MVP vote started (1/%d confirmed — waiting for %d add-on squad members)...", count, count - 1))
  EVENT_MANAGER:UnregisterForUpdate("KOTKMvpVoteTimeout")
  EVENT_MANAGER:RegisterForUpdate("KOTKMvpVoteTimeout", 20000, function()
    EVENT_MANAGER:UnregisterForUpdate("KOTKMvpVoteTimeout")
    if voteState.active then voteState.active = false; ZO_Dialogs_ReleaseDialog("KOTK_MVP_READY_CHECK"); d(isFr and "|cFFAA00[K-O-K] Temps écoulé : vote MVP annulé.|r" or "|cFFAA00[K-O-K] Timed out: MVP vote canceled.|r") end
  end)
end
SLASH_COMMANDS["/kotkmvp"] = KOTK.StartMvpVote
SLASH_COMMANDS["/kotkmvpshare"] = KOTK.StartMvpVote

EVENT_MANAGER:RegisterForEvent("KOTKMvpVotePing", EVENT_MAP_PING, function(_, _, pingType, pingTag, x, y)
  if (not IsPlayerInAvAWorld() and not IsActiveWorldBattleground()) or pingType ~= MAP_PING_TYPE_PLAYER or not pingTag or AreUnitsEqual("player", pingTag) then return end
  if x >= 0.1945 and x <= 0.1955 then
    local sender = GetUnitDisplayName(pingTag); if not sender or sender == "" then return end
    local sv = GetSV(); local isFr = (sv and sv.language == "fr")
    if y >= 0.0030 and y <= 0.0036 then
      local expected, count = GetAddonSquadList(); expected[sender] = true; count = 0; for _ in pairs(expected) do count = count + 1 end
      voteState = { active = true, initiator = sender, yesVoters = { [sender] = true }, expectedVoters = expected, totalExpected = count }
      local prompt = isFr and string.format("%s demande la validation du MVP de la session.\n\nAcceptez-vous de révéler le MVP du groupe ?", sender) or string.format("%s requested a Session MVP Ready Check.\n\nConfirm to reveal the group MVP?", sender)
      if KOTKMainWindow and not KOTKMainWindow:IsHidden() then KOTKMainWindow:SetHidden(true) end; ZO_Dialogs_ShowDialog("KOTK_MVP_READY_CHECK", nil, { mainTextParams = { prompt } })
    elseif y >= 0.0009 and y <= 0.0014 and voteState.active then voteState.expectedVoters[sender] = true; voteState.yesVoters[sender] = true; CheckVoteCompletion(sender)
    elseif y >= 0.0020 and y <= 0.0025 and voteState.active then voteState.active = false; EVENT_MANAGER:UnregisterForUpdate("KOTKMvpVoteTimeout"); ZO_Dialogs_ReleaseDialog("KOTK_MVP_READY_CHECK"); d(isFr and string.format("|cFF5555[K-O-K] %s a refusé le vote MVP.|r", sender) or string.format("|cFF5555[K-O-K] %s declined the MVP vote.|r", sender)) end
  end
end)

local SQUAD_MILESTONE_IDS = { T_5X=1, T_6X=2, T_7X=3, T_8X=4, S_5=5, S_15=6, S_20=7, S_25=8, S_30=9, S_50=10, S_70=11 }
local SQUAD_MILESTONE_REV = { "T_5X", "T_6X", "T_7X", "T_8X", "S_5", "S_15", "S_20", "S_25", "S_30", "S_50", "S_70" }

local function PrintSquadMilestone(sender, code, isSelf)
  local sv = GetSV(); local isFr = (sv and sv.language == "fr")
  local who = isSelf and (isFr and "Vous avez" or "You") or ("|cFFD700" .. sender .. "|r " .. (isFr and "a" or "has"))
  local msgsFr = {
    T_5X = string.format("|cFF5555[K-O-K Escouade]|r %s réalisé un |cFFD700PENTA KILL (5x — FRÉNÉSIE DE MOLAG BAL !)|r !", who),
    T_6X = string.format("|cFF5555[K-O-K Escouade]|r %s enchaîné un |cFFD700HEXA KILL (6x — COLÈRE D'OBLIVION !)|r !", who),
    T_7X = string.format("|cFF5555[K-O-K Escouade]|r %s déclenché un |cFFD700HEPTA KILL (7x — FLÉAU DE NIRN !)|r !", who),
    T_8X = string.format("|cFF5555[K-O-K Escouade]|r %s déchaîné une |cFF4444CHAÎNE D'APOCALYPSE (8x+)|r !", who),
    S_5  = string.format("|cFF8844[K-O-K Escouade]|r %s atteint |cFFD7005 KILLS SANS MOURIR (SANGUINAIRE !)|r !", who),
    S_15 = string.format("|cFF4444[K-O-K Escouade]|r %s déclenché la |cFFD700NUKE — 15 KILLS SANS MOURIR (CHAMPION DE TAMRIEL !)|r !", who),
    S_20 = string.format("|cFF4444[K-O-K Escouade]|r %s atteint |cFFD70020 KILLS SANS MOURIR (IMPITOYABLE I !)|r !", who),
    S_25 = string.format("|cFF4444[K-O-K Escouade]|r %s atteint |cFFD70025 KILLS SANS MOURIR (LÉGENDE VIVANTE I !)|r !", who),
    S_30 = string.format("|cFF4444[K-O-K Escouade]|r %s débloqué la |cFFD700RELIQUE SECRÈTE — 30 KILLS (L'ÉLU SANS COURONNE !)|r !", who),
    S_50 = string.format("|cFF4444[K-O-K Escouade]|r %s accompli |cFFD700LE SACRE IMPÉRIAL — 50 KILLS SANS MOURIR|r !", who),
    S_70 = string.format("|cFF4444[K-O-K Escouade]|r %s atteint l'immortalité : |cFFD70070 KILLS — HÉRAUT D'ELDER SCROLLS !|r", who),
  }
  local msgsEn = {
    T_5X = string.format("|cFF5555[K-O-K Squad]|r %s scored a |cFFD700PENTA KILL (5x — OBLIVION FRENZY!)|r!", who),
    T_6X = string.format("|cFF5555[K-O-K Squad]|r %s scored a |cFFD700HEXA KILL (6x — SAVAGE ONSLAUGHT!)|r!", who),
    T_7X = string.format("|cFF5555[K-O-K Squad]|r %s scored a |cFFD700HEPTA KILL (7x — SCOURGE OF NIRN!)|r!", who),
    T_8X = string.format("|cFF5555[K-O-K Squad]|r %s unleashed an |cFF44448x+ KILL CHAIN!|r", who),
    S_5  = string.format("|cFF8844[K-O-K Squad]|r %s reached |cFFD7005 UNBROKEN KILLS (BLOODTHIRSTY!)|r!", who),
    S_15 = string.format("|cFF4444[K-O-K Squad]|r %s triggered the |cFFD700NUKE — 15 UNBROKEN KILLS (CHAMPION OF TAMRIEL!)|r!", who),
    S_20 = string.format("|cFF4444[K-O-K Squad]|r %s reached |cFFD70020 UNBROKEN KILLS (RUTHLESS I!)|r!", who),
    S_25 = string.format("|cFF4444[K-O-K Squad]|r %s reached |cFFD70025 UNBROKEN KILLS (LIVING LEGEND I!)|r!", who),
    S_30 = string.format("|cFF4444[K-O-K Squad]|r %s unlocked a |cFFD700SECRET RELIC — 30 KILLS (THE UNCROWNED CHOSEN!)|r!", who),
    S_50 = string.format("|cFF4444[K-O-K Squad]|r %s achieved |cFFD700THE IMPERIAL CORONATION — 50 UNBROKEN KILLS!|r", who),
    S_70 = string.format("|cFF4444[K-O-K Squad]|r %s ascended to immortality: |cFFD70070 KILLS — HERALD OF THE ELDER SCROLLS!|r", who),
  }
  local txt = isFr and msgsFr[code] or msgsEn[code]
  if txt then d(txt) end
end

function KOTK.BroadcastSquadMilestone(mk, cs)
  if not IsPlayerInAvAWorld() and not IsActiveWorldBattleground() then return end
  local sCode = (cs == 5 and "S_5") or (cs == 15 and "S_15") or (cs == 20 and "S_20") or (cs == 25 and "S_25") or (cs == 30 and "S_30") or (cs == 50 and "S_50") or (cs == 70 and "S_70") or nil
  local mCode = (type(mk) == "number") and ((mk >= 8 and "T_8X") or (mk >= 5 and ("T_" .. mk .. "X")) or nil) or mk; local code = sCode or (mCode and SQUAD_MILESTONE_IDS[mCode] and mCode) or nil
  local idx = code and SQUAD_MILESTONE_IDS[code]
  if not idx then return end
  PrintSquadMilestone(GetDisplayName(), code, true)
  if IsUnitGrouped("player") and GetGroupSize() > 1 and IsPlayerInAvAWorld() then
    if WORLD_MAP_SCENE and not WORLD_MAP_SCENE:IsShowing() and SetMapToPlayerLocation and (not GetMapType or GetMapType() ~= MAPTYPE_ZONE) then pcall(SetMapToPlayerLocation) end
    KOTK.LastPriorityPingMs = GetGameTimeMilliseconds()
    if LibMapPing and LibMapPing.PingMap then
      pcall(function() LibMapPing:PingMap(MAP_PING_TYPE_PLAYER, MAP_TYPE_LOCATION_CHANGED, 0.2150, idx * 0.0001) end)
    elseif PingMap then
      pcall(PingMap, MAP_PING_TYPE_PLAYER, MAP_DISPLAY_TYPE_MAP, 0.2150, idx * 0.0001)
    end
  end
end

EVENT_MANAGER:RegisterForEvent("KOTKSquadMilestonePing", EVENT_MAP_PING, function(_, _, pingType, pingTag, x, y)
  if (not IsPlayerInAvAWorld() and not IsActiveWorldBattleground()) or pingType ~= MAP_PING_TYPE_PLAYER or not pingTag or AreUnitsEqual("player", pingTag) then return end
  if x >= 0.2145 and x <= 0.2155 then
    local idx = math.floor(y * 10000 + 0.5)
    local code = SQUAD_MILESTONE_REV[idx]
    local sender = GetUnitDisplayName(pingTag)
    if code and sender and sender ~= "" then PrintSquadMilestone(sender, code, false) end
  end
end)

-- Raccourci clic sur l'icône du trophée du Live HUD pour ouvrir /kotk
EVENT_MANAGER:RegisterForEvent("KOTK_HudTrophyClick", EVENT_PLAYER_ACTIVATED, function()
    if KOTKLiveHud and not KOTKLiveHud._trophyBtnBound then
        KOTKLiveHud._trophyBtnBound = true
        local btn = WINDOW_MANAGER:CreateControl("KOTKLiveHudTrophyBtn", KOTKLiveHud, CT_BUTTON)
        btn:SetDimensions(48, 48)
        btn:SetAnchor(LEFT, KOTKLiveHud, LEFT, 4, 0)
        btn:SetMouseEnabled(true)
        btn:SetDrawLayer(DL_OVERLAY)
        btn:SetDrawLevel(50)
        btn:SetHandler("OnClicked", function()
            if SLASH_COMMANDS and SLASH_COMMANDS["/kotk"] then
                SLASH_COMMANDS["/kotk"]()
            elseif KOTKMainWindow then
                KOTKMainWindow:SetHidden(not KOTKMainWindow:IsHidden())
            end
        end)
        btn:SetHandler("OnMouseEnter", function(self)
            local sv = GetSV and GetSV()
            local isFr = (sv and sv.language == "fr")
            ClearTooltip(InformationTooltip); InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -4)
            SetTooltipText(InformationTooltip, isFr and "|cFFD700King of the Kill|r\nCliquer pour ouvrir (/kotk)" or "|cFFD700King of the Kill|r\nClick to open (/kotk)")
        end)
        btn:SetHandler("OnMouseExit", function()
            ClearTooltip(InformationTooltip)
        end)
    end
end)

function KOTK.OnShareBtnClick() if currentTab == 2 and statsSubTab == 2 and KOTK.ShareDailyStatsToChat then KOTK.ShareDailyStatsToChat() elseif KOTK.ShareStatsToChat then KOTK.ShareStatsToChat() end end
-- KOTK_ClearSharedOnHide
if KOTKMainWindow then KOTKMainWindow:SetHandler("OnHide", function() statsSubTab = 1; if KOTK.SharedView ~= nil or KOTK.SharedDaily ~= nil then KOTK.SharedView = nil; KOTK.SharedDaily = nil; currentTab = 1 end end) end
