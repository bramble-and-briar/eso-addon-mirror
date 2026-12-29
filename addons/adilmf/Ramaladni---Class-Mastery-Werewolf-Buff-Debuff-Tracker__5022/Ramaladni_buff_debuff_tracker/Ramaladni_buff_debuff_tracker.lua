-- Ramaladni Buff & Debuff Tracker
-- No external libraries. Player buffs do not depend on reticle target.
-- Debuffs are tracked from effect events even if reticle moves away.
-- Effect duration comes from observed ESO start/end. User cooldown is editable only for manual IDs.

local ADDON = 'Ramaladni_buff_debuff_tracker'
local DL_CONTROLS = DL_CONTROLS
local DL_OVERLAY = DL_OVERLAY
local DT_HIGH = DT_HIGH
local DT_LOW = DT_LOW
local MOUSE_BUTTON_INDEX_LEFT = MOUSE_BUTTON_INDEX_LEFT
local TEXT_ALIGN_BOTTOM = TEXT_ALIGN_BOTTOM
local TEXT_ALIGN_CENTER = TEXT_ALIGN_CENTER
local TEXT_ALIGN_RIGHT = TEXT_ALIGN_RIGHT
local d = d
local ipairs = ipairs
local math = math
local next = next
local pairs = pairs
local string = string
local table = table
local tonumber = tonumber
local tostring = tostring
local type = type
local AreUnitsEqual = AreUnitsEqual
local BOTTOMRIGHT = BOTTOMRIGHT
local BUFF_EFFECT_TYPE_BUFF = BUFF_EFFECT_TYPE_BUFF
local BUFF_EFFECT_TYPE_DEBUFF = BUFF_EFFECT_TYPE_DEBUFF
local CT_BACKDROP = CT_BACKDROP
local CT_BUTTON = CT_BUTTON
local CT_CONTROL = CT_CONTROL
local CT_LABEL = CT_LABEL
local CT_TEXTURE = CT_TEXTURE
local DoesUnitExist = DoesUnitExist
local EFFECT_RESULT_FADED = EFFECT_RESULT_FADED
local EFFECT_RESULT_GAINED = EFFECT_RESULT_GAINED
local EFFECT_RESULT_UPDATED = EFFECT_RESULT_UPDATED
local EVENT_ADD_ON_LOADED = EVENT_ADD_ON_LOADED
local EVENT_ARMORY_BUILD_RESTORE_RESPONSE = EVENT_ARMORY_BUILD_RESTORE_RESPONSE
local EVENT_EFFECTS_FULL_UPDATE = EVENT_EFFECTS_FULL_UPDATE
local EVENT_EFFECT_CHANGED = EVENT_EFFECT_CHANGED
local EVENT_MANAGER = EVENT_MANAGER
local REGISTER_FILTER_ABILITY_ID = REGISTER_FILTER_ABILITY_ID
local REGISTER_FILTER_UNIT_TAG = REGISTER_FILTER_UNIT_TAG
local REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE = REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE
local COMBAT_UNIT_TYPE_PLAYER = COMBAT_UNIT_TYPE_PLAYER
local EVENT_PLAYER_ACTIVATED = EVENT_PLAYER_ACTIVATED
local EVENT_PLAYER_COMBAT_STATE = EVENT_PLAYER_COMBAT_STATE
local EVENT_RETICLE_TARGET_CHANGED = EVENT_RETICLE_TARGET_CHANGED
local EVENT_SKILL_POINTS_CHANGED = EVENT_SKILL_POINTS_CHANGED
local GetAbilityIcon = GetAbilityIcon
local GetAbilityName = GetAbilityName
local GetFrameTimeSeconds = GetFrameTimeSeconds
local GetNumBuffs = GetNumBuffs
local GetUnitBuffInfo = GetUnitBuffInfo
local GetUnitName = GetUnitName
local GuiRoot = GuiRoot
local IsUnitInCombat = IsUnitInCombat
local RequestOpenUnsafeURL = RequestOpenUnsafeURL
local SCENE_MANAGER = SCENE_MANAGER
local SKILLS_DATA_MANAGER = SKILLS_DATA_MANAGER
local SKILL_TYPE_CLASS = SKILL_TYPE_CLASS
local GetUnitClassId = GetUnitClassId
local SLASH_COMMANDS = SLASH_COMMANDS
local TOP = TOP
local TOPLEFT = TOPLEFT
local TOPRIGHT = TOPRIGHT
local WINDOW_MANAGER = WINDOW_MANAGER
local ZO_CreateStringId = ZO_CreateStringId
local MASTERY=RamaladniMastery
local EVENT_BOSSES_CHANGED=EVENT_BOSSES_CHANGED
local OB=MASTERY.OffBalance
local GROUPS=MASTERY.EffectGroups
local SEARCH=MASTERY.EffectSearch
local WEREWOLF=MASTERY.Werewolf
local FOOD=MASTERY.Food
local GROUPFRENZY=MASTERY.GroupFrenzy
local ZO_CheckButton_SetCheckState=ZO_CheckButton_SetCheckState
local ZO_CheckButton_SetToggleFunction=ZO_CheckButton_SetToggleFunction
local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER
local R = {sv=nil, entries={}, autoMastery={}, autoWerewolf={}, masteryDirty=true, ui={}, widgets={}, states={}, selected={},
           widgetsFree={}, widgetsMade=0, index={byId={},byName={},hasNames=false,off={},ownObservers={},ownEffects={}},
           combat=false, cleanupPending=false, debug=false, hudVisible=true, hudSceneVisible=false,
           debugWindow=0, debugPrinted=0, debugSuppressed=0}
local MAX_TARGETS_PER_EFFECT=64
local DEBUG_MESSAGES_PER_SECOND=6
local MAX = 12
local DEFAULTS = {nextId=1,entries={},masteryPositions={},werewolfPositions={},healerSynergies=false,allSynergies=false,synergyPosition={x=50,y=280},foodEnabled=false,foodCache={},foodPosition={x=430,y=390},groupFrenzyPosition={x=680,y=350},window={x=240,y=120}}
local PRESETS = {
    buff = {
        { name='Малая свирепость / Minor Savagery', id=61898 },
        { name='Великая ярость / Major Berserk', id=61745 },
        { name='Великий эгид / Major Aegis', id=93123 },
        -- U52 SkillData34: Quick Cloak 38901 -> 2 distinct buff effects.
        -- Additional variant 260255 uses the aliases below; it is not a third buff.
        { name='Ускоряющий покров: Великое уклонение / Quick Cloak: Major Evasion', id=123652, aliases={260259} },
        { name='Ускоряющий покров: Великое ускорение / Quick Cloak: Major Expedition', id=62531, aliases={260258} },
    },
    debuff = {
        { name='Насмешка головореза / Cutthroat\'s Mockery', id=268259 },
        -- Historical ability IDs documented in prior research;
        -- valid per source, but some sources/skill ranks have other IDs.
        { name='Крушитель / Crusher', id=17906 },
        { name='Великий прорыв / Major Breach', id=62787 },
        -- ID 62588 does not exist in the imported U52 database.
        -- No safe universal Minor Breach effect ID; keep it in the manual/catalog path.
        -- U52 Major Brittle: 145977 is the generic status record (duration 0).
        -- Effect variants 263825 (Chilled) and 167681 (Nunatak, 4s)
        -- have the same major_minor_id=12. Track all by exact ID, use ESO expiry.
        { name='Великая хрупкость / Major Brittle', id=145977, aliases={263825,167681} },
        { name='Великая уязвимость / Major Vulnerability', id=122389 },
        { name='Малая уязвимость / Minor Vulnerability', id=81519 },
        { name='Малое похищение здоровья / Minor Lifesteal', id=80020 },
        { name='Малое похищение магии / Minor Magickasteal', id=39100 },
        { name='Потеря равновесия / Off Balance', id=45902, aliases={1347,2727,29598,39077,62988,131562} },
        { name='Ослабление / Weakening', id=17945 },
    },
}
-- Only positively matched (kind, ID, name) U52 builtin entries are locked.
-- Source-specific IDs and morph variants must not be guessed by status name.
local U52_PRESETS={buff={},debuff={}}
local U52_ALIASES={buff={},debuff={}}
for kind,presets in pairs(PRESETS) do
  for _,preset in ipairs(presets) do
    U52_PRESETS[kind][preset.id]=preset
    U52_ALIASES[kind][preset.id]=preset.aliases or {}
  end
end
local function IsKnownU52Effect(kind,id)
  return U52_PRESETS[kind] and U52_PRESETS[kind][id]~=nil
end
-- Names from the named-buffs overview on ESO-Hub. No fabricated IDs or cooldowns:
-- a named status can be applied by multiple skills with different durations.
local CATALOG = {
 buff={
  'Major Aegis','Minor Aegis','Major Berserk','Minor Berserk','Major Brutality','Minor Brutality',
  'Major Courage','Minor Courage','Major Evasion','Minor Evasion','Major Expedition','Minor Expedition',
  'Major Force','Minor Force','Major Fortitude','Minor Fortitude','Gallop','Major Heroism',
  'Minor Heroism','Major Intellect','Minor Intellect','Major Mending','Minor Mending',
  'Major Protection','Minor Protection','Major Resolve','Minor Resolve','Major Savagery',
  'Minor Savagery','Major Sorcery','Minor Sorcery','Major Prophecy','Minor Prophecy',
  'Major Endurance','Minor Endurance','Major Vitality','Minor Vitality',
  'Empower','Major Slayer','Minor Slayer',
 },
 debuff={
  'Major Breach','Minor Breach','Major Vulnerability','Minor Vulnerability',
  'Major Maim','Minor Maim','Major Defile','Minor Defile','Major Cowardice',
  'Minor Cowardice','Major Enervation','Minor Enervation','Major Uncertainty',
  'Minor Uncertainty','Major Lifesteal','Minor Lifesteal','Minor Magickasteal',
  'Major Timidity','Minor Timidity','Major Brittle','Minor Brittle','Off Balance',
  'Chilled','Concussed','Burning','Poisoned','Diseased','Hemorrhaging','Sundered',
  'Overcharged','Stagger','Heat Shock','Crusher','Weakening','Cutthroat\'s Mockery',
  "Touch of Z'en",'Line-Breaker',
 }
}

local RU=MASTERY.Locale.effects
local L=MASTERY.Locale.pick
local displayTitle=MASTERY.Locale.title
local function BiName(en)
  return (RU[en] or en)..' / '..en
end
-- These are example effect IDs, NOT a universal ID for every source.
local VERIFIED = {buff={['Minor Savagery']=61898,['Major Berserk']=61745,['Major Aegis']=93123},
                  debuff={["Cutthroat's Mockery"]=268259,['Crusher']=17906,
                      ['Major Breach']=62787,
                      ['Major Vulnerability']=122389,['Minor Vulnerability']=81519,
                      ['Minor Lifesteal']=80020,['Minor Magickasteal']=39100,
                      ['Off Balance']=45902,['Weakening']=17945}}
local function NormalizeTitle(value)
  return tostring(value or ''):lower():gsub('%s+',' '):gsub('^%s+',''):gsub('%s+$','')
end

-- Off Balance has source-specific effect IDs. These aliases are verified
-- as 'Off Balance' in the imported ESO Logs ability catalog; older addons
-- independently document 39077, 62988 and other source-specific IDs.
-- Do NOT add Off Balance Immunity IDs here (134599 is a distinct effect).
-- 62998 and 63003 were present in the older ESO Logs list, but are
-- absent in U52; do not register unverified aliases for all players.
local OFF_BALANCE_IDS={45902,1347,2727,29598,39077,62988,131562}
local OFF_BALANCE_SET={}
for _,id in ipairs(OFF_BALANCE_IDS) do OFF_BALANCE_SET[id]=true end
local function IsOffBalanceEntry(entry)
  if entry.kind~='debuff' then return false end
  if entry.abilityId==OB.immunityId then return false end
  if OFF_BALANCE_SET[entry.abilityId] then return true end
  local name=NormalizeTitle(entry.name or '')
  return name=='off balance' or name=='off-balance' or
         name=='потеря равновесия' or
         name=='потеря равновесия / off balance'
end
local function StatusFromObserved(name)
  local normalized=NormalizeTitle(name)
  for _,kind in ipairs({'buff','debuff'}) do
    for _,english in ipairs(CATALOG[kind]) do
      if normalized==NormalizeTitle(english) or normalized==NormalizeTitle(RU[english]) then
        return english
      end
    end
  end
  return nil
end

local FALLBACK = { mastery='/esoui/art/icons/ability_nightblade_020.dds',buff='/esoui/art/icons/ability_nightblade_020.dds',debuff='/esoui/art/icons/ability_nightblade_011.dds'}

local function Now() return GetFrameTimeSeconds() end
local function Say(t) d('|cDBAC65[Ramaladni]|r '..tostring(t)) end
-- Limit chat output even when the ESO effect bus is flooded with events.
local function DebugSay(message)
  if not R.debug then return end
  local now=Now()
  if now-R.debugWindow>=1 then
    if R.debugSuppressed>0 then Say(L('Диагностика: пропущено ','Debug: skipped ')..R.debugSuppressed..L(' повторных сообщений',' repeated messages')) end
    R.debugWindow=now;R.debugPrinted=0;R.debugSuppressed=0
  end
  if R.debugPrinted<DEBUG_MESSAGES_PER_SECOND then
    R.debugPrinted=R.debugPrinted+1
    Say(message)
  else
    R.debugSuppressed=R.debugSuppressed+1
  end
end
local function ValidId(value)
  local n=tonumber(value)
  if n and n>=1 and n<=2147483647 and n==math.floor(n) then return n end
  return nil
end
local function TextureFor(id,kind)
  if ValidId(id) then
    local texture=GetAbilityIcon(id)
    if type(texture)=='string' and texture~='' and not string.find(texture,'icon_missing',1,true) then return texture end
  end
  return FALLBACK[kind]
end
-- Pick the actual texture from the selected group, not a manually chosen
-- icon. Try source variants if the representative ID has no ESO icon.
local function AutoTexture(id,kind,ids)
  local tex=TextureFor(id,kind)
  if tex~=FALLBACK[kind] then return tex,id end
  for _,candidate in ipairs(ids or {}) do
    local icon=TextureFor(candidate,kind)
    if icon~=FALLBACK[kind] then return icon,candidate end
  end
  return FALLBACK[kind],id
end
local function Background(name,parent)
  local control=WM:CreateControl(name,parent,CT_BACKDROP)
  control:SetAnchorFill(parent)
  control:SetCenterTexture('/esoui/art/tooltips/UI-TooltipCenter.dds')
  control:SetEdgeTexture('/esoui/art/tooltips/UI-Border.dds',128,16,16)
  control:SetCenterColor(.07,.075,.11,.94)
  control:SetEdgeColor(.45,.45,.55,1)
  control:SetMouseEnabled(false)
  return control
end
local function Label(parent,text,x,y,w,h,font)
  local ctrl=WM:CreateControl(nil,parent,CT_LABEL)
  ctrl:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
  ctrl:SetDimensions(w,h)
  ctrl:SetFont(font or 'ZoFontGame')
  ctrl:SetText(text)
  ctrl:SetColor(.93,.92,.88,1)
  ctrl:SetMouseEnabled(false)
  return ctrl
end
-- Use a centered child label instead of the native button caption: ESO's
-- button textures/fonts can shift the native caption toward the upper edge.
-- The child label never captures mouse clicks; button handlers stay unchanged.
local function Button(name,parent,text,x,y,w,h,handler)
  local ctrl=WM:CreateControl(name,parent,CT_BUTTON)
  ctrl:SetDimensions(w,h)
  ctrl:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
  ctrl:SetNormalTexture(ADDON..'/textures/button_trim.dds')
  ctrl:SetPressedTexture(ADDON..'/textures/button_trim.dds')
  ctrl:SetMouseOverTexture(ADDON..'/textures/button_trim.dds')
  local rim=WM:CreateControl(nil,ctrl,CT_BACKDROP)
  rim:SetAnchorFill(ctrl)
  rim:SetCenterColor(0,0,0,0)
  rim:SetEdgeTexture('/esoui/art/tooltips/UI-Border.dds',128,16,1)
  rim:SetEdgeColor(.58,.48,.28,.82)
  rim:SetMouseEnabled(false)
  ctrl:SetText('')
  local caption=WM:CreateControl(nil,ctrl,CT_LABEL)
  caption:SetAnchorFill(ctrl)
  caption:SetFont((h<=24) and '$(BOLD_FONT)|13|soft-shadow-thin'
                or '$(BOLD_FONT)|17|soft-shadow-thin')
  caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  caption:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  caption:SetMouseEnabled(false)
  caption:SetColor(.85,.81,.70,1)
  caption:SetText(text or '')
  ctrl.ramaladniCaption=caption
  ctrl:SetHandler('OnMouseEnter',function() caption:SetColor(.98,.94,.81,1) end)
  ctrl:SetHandler('OnMouseExit',function() caption:SetColor(.85,.81,.70,1) end)
  ctrl:SetHandler('OnClicked',handler)
  return ctrl
end

local function Edit(name,parent,x,y,w,initial)
  local bg=WM:CreateControlFromVirtual(name..'Bg',parent,'ZO_EditBackdrop')
  bg:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
  bg:SetDimensions(w,30)
  local e=WM:CreateControlFromVirtual(name,bg,'ZO_DefaultEditForBackdrop')
  e:ClearAnchors()
  e:SetAnchor(TOPLEFT,bg,TOPLEFT,10,2)
  e:SetDimensions(w-20,26)
  e:SetMaxInputChars(12)
  e:SetText(initial or '')
  return e
end
local function SavePos(entry,control)
  if not R.sv then return end
  local x,y=control:GetLeft(),control:GetTop()
  if x and y then
    entry.x,entry.y=math.floor(x+.5),math.floor(y+.5)
    if entry.kind=='mastery' then
      R.sv.masteryPositions[entry.masteryKey]={x=entry.x,y=entry.y}
    elseif entry.kind=='werewolf' then
      R.sv.werewolfPositions[entry.werewolfKey]={x=entry.x,y=entry.y}
    end
  end
end
local function DisplayName(entry)
  local catalog=R.searchCatalog and R.searchCatalog[entry.kind]
  local match=catalog and catalog.byId[entry.abilityId]
  if match then return match.title end
  if type(entry.name)=='string' and entry.name~='' then return displayTitle(entry.name) end
  local name=GetAbilityName(entry.abilityId)
  if type(name)=='string' and name~='' then return name end
  return L('Неизвестный эффект','Unknown effect')
end
-- HUD deliberately shows ONLY the texture and countdown, never effect names.
-- Names remain in the settings dropdown/list and SavedVariables.
local HUD_SIZE=56  -- +5% from 53, rounded to nearest pixel
local HUD_ICON=50  -- +5% from 48, rounded to nearest pixel
local function FormatRemaining(seconds)
  -- ProcSetTimer-style integer countdown; color comes from the effect state.
  return tostring(math.max(1,math.ceil(seconds)))
end
-- Render UI only on changes of visible time or state. No frame-by-frame SetText.
local function SetHudTime(widget,seconds,estimated)
  local remaining=math.max(0,seconds)
  local text=(estimated and '~' or '')..FormatRemaining(remaining)
  local font=(remaining>=100) and '$(BOLD_FONT)|21|soft-shadow-thick'
                                   or '$(BOLD_FONT)|29|soft-shadow-thick'
  if widget.font~=font then widget.timer:SetFont(font);widget.font=font end
  if widget.lastText~=text then widget.timer:SetText(text);widget.lastText=text end
end
local function SetHudMode(w,mode)
  if w.mode==mode then return end
  w.mode=mode
  if mode=='active' then
    w.timer:SetColor(.29,1,.45,1)
    w.tex:SetAlpha(1)
    w.bg:SetCenterColor(.20,.84,.34,1)
    w.bg:SetEdgeColor(.20,.84,.34,1)
  elseif mode=='cooldown' then
    w.timer:SetColor(1,.25,.25,1)
    w.tex:SetAlpha(.8)
    w.bg:SetCenterColor(.93,.22,.22,1)
    w.bg:SetEdgeColor(.93,.22,.22,1)
  else
    w.timer:SetColor(.73,.73,.73,1)
    w.tex:SetAlpha(.38)
    w.bg:SetCenterColor(.42,.42,.48,.7)
    w.bg:SetEdgeColor(.42,.42,.48,.7)
  end
end
-- UI pool: ESO top-level controls cannot be destroyed. Rebind instead of
-- hiding and leaking another set of control references on each Add/Remove.
-- ESO's HUD and HUD_UI are the only scenes where combat indicators belong.
-- Draw tiers alone cannot guarantee that standalone HUD windows stay behind
-- inventory/skills; hide them while game menus own the active scene instead.
local function IsGameplayHudScene()
  return SCENE_MANAGER:IsShowing('hud') or SCENE_MANAGER:IsShowing('hudui')
end
local function UpdateHudSceneVisibility()
  local visible=IsGameplayHudScene()
  if R.hudSceneVisible==visible then return end
  R.hudSceneVisible=visible
  if visible then R.masteryDirty=true end
  local show=R.hudVisible and visible
  MASTERY.Warmask.Visible(show)
  FOOD.SetVisible(show)
  MASTERY.Synergies.SetVisible(R.hudVisible and R.hudSceneVisible)
  GROUPFRENZY.SetVisible(show)
  for _,widget in pairs(R.widgets) do
    widget.win:SetHidden(not show)
  end
end
local function RegisterHudSceneCallbacks()
  if R.hudSceneCallbacks then return end
  R.hudSceneCallbacks=true
  local function OnGameplaySceneStateChanged()
    UpdateHudSceneVisibility()
  end
  for _,sceneName in ipairs({'hud','hudui'}) do
    local scene=SCENE_MANAGER:GetScene(sceneName)
    if scene then
      scene:RegisterCallback('StateChange',OnGameplaySceneStateChanged)
    end
  end
  -- Scene changes are uncommon; this does not touch the combat effect pipeline.
  UpdateHudSceneVisibility()
end

local function MakeWidget(entry)
  local w=table.remove(R.widgetsFree)
  if not w then
    R.widgetsMade=R.widgetsMade+1
    local name='RamaladniTrackerV2_'..tostring(R.widgetsMade)
    local win=WM:CreateTopLevelWindow(name)
    win:SetDimensions(HUD_SIZE,HUD_SIZE)
    win:SetClampedToScreen(true)
    -- HUD icons must stay below inventory, skills and other native panels.
    -- In particular, never put persistent tracker windows in DL_OVERLAY.
    win:SetDrawTier(DT_LOW)
    win:SetDrawLayer(DL_CONTROLS)
    win:SetDrawLevel(0)
    win:SetMovable(true)
    local bg=Background(nil,win)
    local tex=WM:CreateControl(nil,win,CT_TEXTURE)
    tex:SetAnchor(TOPLEFT,win,TOPLEFT,3,3)
    tex:SetDimensions(HUD_ICON,HUD_ICON)
    tex:SetMouseEnabled(false)
    local timer=WM:CreateControl(nil,win,CT_LABEL)
    timer:SetAnchor(BOTTOMRIGHT,win,BOTTOMRIGHT,-3,-3)
    timer:SetDimensions(HUD_ICON,34)
    timer:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    timer:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
    timer:SetMouseEnabled(false)
    local amount=WM:CreateControl(nil,win,CT_LABEL)
    amount:SetAnchor(TOPRIGHT,win,TOPRIGHT,-2,2)
    amount:SetDimensions(HUD_ICON,21)
    amount:SetFont('$(BOLD_FONT)|19|soft-shadow-thick')
    amount:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    amount:SetColor(1,1,.67,1)
    amount:SetMouseEnabled(false)
    local drag=WM:CreateControl(nil,win,CT_CONTROL)
    drag:SetAnchorFill(win)
    drag:SetMouseEnabled(true)
    w={win=win,tex=tex,timer=timer,amount=amount,bg=bg,drag=drag,entry=nil}
    local function StartDrag(self,button)
      if button==MOUSE_BUTTON_INDEX_LEFT and w.entry then self:GetParent():StartMoving() end
    end
    local function FinishDrag(self,button)
      if button==MOUSE_BUTTON_INDEX_LEFT and w.entry then
        local parent=self:GetParent()
        parent:StopMovingOrResizing()
        SavePos(w.entry,parent)
      end
    end
    drag:SetHandler('OnMouseDown',StartDrag)
    drag:SetHandler('OnMouseUp',FinishDrag)
    win:SetHandler('OnMoveStop',function(self) if w.entry then SavePos(w.entry,self) end end)
    win:SetHandler('OnMouseDown',function(self,b) if b==MOUSE_BUTTON_INDEX_LEFT and w.entry then self:StartMoving() end end)
    win:SetHandler('OnMouseUp',function(self,b)
      if b==MOUSE_BUTTON_INDEX_LEFT and w.entry then self:StopMovingOrResizing();SavePos(w.entry,self) end
    end)
  end
  w.entry=entry   -- all mouse handlers use current entry, NOT removed entries
  -- Reset pooled label styling; Eye uses a compact top percentage.
  local eye=entry.kind=='mastery' and entry.masteryKey=='Nightblade:An Eye for Exploitation'
  w.amount:SetFont(eye and '$(BOLD_FONT)|12|soft-shadow-thick' or '$(BOLD_FONT)|19|soft-shadow-thick')
  w.sphereSmallFont=false
  w.amount:SetHidden(entry.kind~='mastery' and not entry.showStacks)
  w.amount:SetText('')
  w.lastAmount=nil
  w.werewolfIconId=nil
  w.mode=nil;w.font=nil;w.lastText=nil
  w.win:ClearAnchors()
  w.win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,entry.x,entry.y)
  w.win:SetMouseEnabled(true)
  w.win:SetHidden(not (R.hudVisible and R.hudSceneVisible))
  w.tex:SetTexture(entry.kind=='mastery' and
    (entry.iconId and TextureFor(entry.iconId,entry.kind) or entry.iconPath or TextureFor(entry.abilityId,entry.kind))
    or TextureFor(entry.autoIconId or entry.abilityId,entry.kind=='werewolf' and 'buff' or entry.kind))
  R.widgets[entry.uid]=w
  R.states[entry.uid]={untilTime=0,cooldownUntil=0,lastBegin=nil,stacks=0,activeFlag=false,observedId=nil,
                       testUntil=0,testCD=0,targets={},targetCount=0}
  SetHudMode(w,'idle')
  w.font='$(BOLD_FONT)|29|soft-shadow-thick'; w.timer:SetFont(w.font)
  w.timer:SetText('--');w.lastText='--'
end
local function RemoveWidget(entry)
  local w=R.widgets[entry.uid]
  if w then
    w.win:StopMovingOrResizing()
    w.win:SetHidden(true)
    w.win:SetMouseEnabled(false)
    w.entry=nil
    R.widgetsFree[#R.widgetsFree+1]=w
  end
  R.widgets[entry.uid]=nil;R.states[entry.uid]=nil
end
-- Fast ability/name indices; avoid checking all indicators for each irrelevant event.
local function AddIndexedName(byName,normalized,entry)
  if normalized=='' then return end
  local entries=byName[normalized]
  if not entries then entries={};byName[normalized]=entries end
  for _,present in ipairs(entries) do
    if present.uid==entry.uid then return end
  end
  table.insert(entries,entry)
end
-- Each selected effect owns its private array of observed candidate IDs in
-- SavedVariables. UI never displays this array; the tracker needs it only.
local function CopyIds(ids,first)
  local copy,used={},{}
  local function Take(value)
    local n=ValidId(value)
    if n and not used[n] then used[n]=true;copy[#copy+1]=n end
  end
  if first then Take(first) end
  if type(ids)=='table' then
    for _,id in ipairs(ids) do Take(id) end
  end
  return copy
end
local function ResolvedGroup(entry)
  if entry.kind=='mastery' then return nil end
  if entry.groupKey and GROUPS.Contains(entry.groupKey,entry.abilityId) then
    return entry.groupKey
  end
  return GROUPS.Find(entry.kind,entry.abilityId)
end
local function Grouped(entry)
  return entry.kind~='mastery' and type(entry.effectIds)=='table' and #entry.effectIds>1
end
local function SyncEffectIds(entry)
  if entry.kind=='mastery' then return end
  local key=ResolvedGroup(entry)
  entry.groupKey=key
  if key then
    entry.effectIds=CopyIds(GROUPS.Members(key),entry.abilityId)
    local en=GROUPS.Name(key)
    entry.name=BiName(en)
  elseif IsOffBalanceEntry(entry) then
    entry.effectIds=CopyIds(OFF_BALANCE_IDS,entry.abilityId)
    entry.name=BiName('Off Balance')
  else
    local aliases=U52_ALIASES[entry.kind] and U52_ALIASES[entry.kind][entry.abilityId]
    -- An ungrouped effect from a previous version retains its own IDs.
    entry.effectIds=CopyIds(aliases or entry.effectIds,entry.abilityId)
  end
  if not ValidId(entry.autoIconId) or (key and not GROUPS.Contains(key,entry.autoIconId)) then
    local _,iconId=AutoTexture(entry.abilityId,entry.kind,entry.effectIds)
    entry.autoIconId=iconId
  end
end
local SyncEffectEvents
local function RebuildTrackingIndex()
  local entries={}
  for _,entry in ipairs(R.sv.entries) do entries[#entries+1]=entry end
  for _,meta in ipairs(MASTERY.all) do
    local entry=R.autoMastery[meta.key]
    if entry then entries[#entries+1]=entry end
  end
  for _,meta in ipairs(WEREWOLF.effects) do
    local entry=R.autoWerewolf[meta.key]
    if entry then entries[#entries+1]=entry end
  end
  R.entries=entries
  local byId,byName={},{}
  local reticleEntry,reticleIds=nil,{}
  local off,ownObservers,ownEffects={},{},{}
  local ownMark,vulnerability,resetCount
  local buffAura,debuffAura,statusFocus
  for _,entry in ipairs(R.entries) do
    local meta=entry.kind=='mastery' and MASTERY.byKey[entry.masteryKey]
    if meta and meta.timedAura then
      if meta.target then debuffAura=meta.timedAura else buffAura=meta.timedAura end
    elseif meta and meta.classEvents then
      if meta.statusFocus then statusFocus=meta.statusFocus end
      if meta.trackVulnerability then vulnerability=entry.uid end
      if meta.resetCount then resetCount=meta.resetCount end
    elseif meta and meta.ownUnit then
      local effect={uid=entry.uid,unit=meta.ownUnit,observe=meta.observeOwn,
                    source=meta.sourceType or COMBAT_UNIT_TYPE_PLAYER}
      -- Pet buffs cannot be recovered from castByPlayer. Restore an existing
      -- personal aura once on load, then use only source-filtered events.
      if meta.sourceType then effect.restore=not R.states[entry.uid].initialAuraChecked end
      ownEffects[meta.candidateIDs[1]]=effect
      if meta.target then
        effect.clear=meta.clearMark
        ownMark=effect
      end
    elseif meta and meta.ownAuraObserver then
      -- The class module owns its filtered events. Reuse the player scan on reload.
      for _,id in ipairs(meta.candidateIDs) do ownObservers[id]=meta.ownAuraObserver end
    elseif meta and meta.reticleOnly then
      -- Wildfire Embers uses only the live scan, never the global event index.
      reticleEntry=entry
      for _,id in ipairs(meta.candidateIDs) do reticleIds[id]=true end
    elseif entry.kind~="werewolf" then
    local id=entry.abilityId
    SyncEffectIds(entry)
    local assigned=entry.groupKey
    local added={}
    local function Register(candidateId)
      if candidateId and not added[candidateId] then
        added[candidateId]=true
        if not byId[candidateId] then byId[candidateId]={} end
        table.insert(byId[candidateId],entry)
      end
    end
    Register(id)
    if entry.kind~='mastery' then
      for _,candidateId in ipairs(entry.effectIds or {}) do Register(candidateId) end
    end
    if entry.kind=='mastery' then
      local mastery=MASTERY.byKey[entry.masteryKey]
      if mastery then
        for _,candidateId in ipairs(mastery.candidateIDs) do Register(candidateId) end
      end
    end
    if IsOffBalanceEntry(entry) then
      -- Keep immunity out of the saved green effect IDs and the search catalog.
      off[entry.uid]=entry
      Register(OB.immunityId)
      for _,label in ipairs({'off balance','off-balance','потеря равновесия','Потеря равновесия'}) do
        AddIndexedName(byName,label,entry)
      end
      for _,aliasId in ipairs(OFF_BALANCE_IDS) do Register(aliasId) end
      for _,aliasId in ipairs({45902,39077,62988}) do
        local localized=NormalizeTitle(GetAbilityName(aliasId))
        if localized~='' and localized~='off balance immunity' then
          AddIndexedName(byName,localized,entry)
        end
      end
    end
    local left,right=(entry.name or ''):match('^(.-)%s+/%s+(.+)$')
    -- A grouped effect is identified by real event IDs, not an ambiguous
    -- localized-name match (which may refer to a different source).
    if left and entry.kind~='mastery' and not assigned and not IsKnownU52Effect(entry.kind,id) then
      for _,part in ipairs({left,right}) do
        local normalized=NormalizeTitle(part)
        if normalized~='' then AddIndexedName(byName,normalized,entry) end
      end
    end
    end -- ordinary/mastery index; werewolf has native player+ID filters
  end
  -- Ordinary indicators use filtered events. Reconcile only on a boundary.
  local need={buff=false,debuff=false}
  local continuous={buff=buffAura~=nil,debuff=not not (debuffAura or statusFocus or vulnerability or ownMark or reticleEntry or next(off))}
  for _,e in ipairs(entries) do
    local meta=e.kind=='mastery' and MASTERY.byKey[e.masteryKey]
    if e.kind=='buff' or e.kind=='debuff' then
      need[e.kind]=true
    elseif meta and not meta.classEvents then
      local side=meta.target and 'debuff' or 'buff'
      if meta.model~='passive_percent' and meta.model~='target_missing_health' then need[side]=true end
    end
  end
  R.index={need=need,continuous=continuous,restore={buff=true,debuff=true},statusFocus=statusFocus,buff=buffAura,debuff=debuffAura,vulnerability=vulnerability,resetCount=resetCount,ownMark=ownMark,ownEffects=ownEffects,ownObservers=ownObservers,off=off,reticleEntry=reticleEntry,reticleIds=reticleIds,byId=byId,byName=byName,hasNames=(next(byName)~=nil),
           nameMemo={},nameMemoRing={},memoNext=1}
  if R.effectEventsReady then SyncEffectEvents() end
end
local EMPTY_MATCHES={}
local NAME_MEMO_CAP=256
-- Name aliases are restricted to existing player and reticle scans.
local function ScanMatches(id,name)
  local idx=R.index
  local byId=idx.byId[id]
  -- Most tracked IDs do not require localized-name fallback. Skip all string
  -- conversions when there are no name-based entries at all.
  if not idx.hasNames or type(name)~='string' or name=='' then return byId or EMPTY_MATCHES end
  local normalized=idx.nameMemo[name]
  if not normalized then
    normalized=NormalizeTitle(name)
    local slot=idx.memoNext
    local previous=idx.nameMemoRing[slot]
    if previous then idx.nameMemo[previous]=nil end
    idx.nameMemoRing[slot]=name
    idx.nameMemo[name]=normalized
    idx.memoNext=(slot%NAME_MEMO_CAP)+1
  end
  local byName=idx.byName[normalized]
  if not byId then return byName or EMPTY_MATCHES end
  if not byName or byId==byName or (#byId==1 and #byName==1 and byId[1]==byName[1]) then return byId end
  -- Merge distinct manual aliases only for scans with multiple matches.
  local candidates={}
  local found={}
  for _,entry in ipairs(byId) do found[entry.uid]=true; candidates[#candidates+1]=entry end
  for _,entry in ipairs(byName) do
    if not found[entry.uid] then found[entry.uid]=true; candidates[#candidates+1]=entry end
  end
  return candidates
end
local function RefreshGroupBuff(state,now)
  local maxEnd=0
  for id,finish in pairs(state.buffSources or {}) do
    if finish<=now then state.buffSources[id]=nil
    elseif finish>maxEnd then maxEnd=finish end
  end
  state.untilTime=maxEnd
end
local function ApplyEffect(entry,beginTime,endTime,source,actualId)
  local state=R.states[entry.uid]
  if not state then return end
  local now=Now()
  if type(endTime)~='number' or endTime<=now then return end
  local begin=(type(beginTime)=='number' and beginTime>0) and beginTime or now
  if Grouped(entry) then
    local id=ValidId(actualId) or entry.abilityId
    if not state.buffSources then state.buffSources={} end
    local oldEnd=state.buffSources[id]
    if oldEnd==endTime then return end
    if entry.cooldown and entry.cooldown>0 and (not oldEnd or oldEnd<=now) then
      state.cooldownUntil=math.max(state.cooldownUntil,begin+entry.cooldown)
    end
    state.buffSources[id]=endTime
    RefreshGroupBuff(state,now)
    return
  end
  local newlyApplied=not state.lastBegin or math.abs(begin-state.lastBegin)>.15
  if newlyApplied then
    state.lastBegin=begin
    if entry.cooldown and entry.cooldown>0 then state.cooldownUntil=math.max(state.cooldownUntil,begin+entry.cooldown) end
    if R.debug then DebugSay(string.format(L('НАЧАЛО %s ID=%d начало=%.1f конец=%.1f откат=%.1f источник=%s','START %s id=%d begin=%.1f end=%.1f cooldown=%.1f via=%s'),entry.kind,entry.abilityId,begin,endTime,entry.cooldown or 0,source)) end
  end
  state.untilTime=endTime
end
local function IsPlayerUnit(unitTag,unitName)
  if unitTag=='player' then return true end
  if unitTag and unitTag~='' and AreUnitsEqual(unitTag,'player') then return true end
  -- Some events have no unit tag. Compare the player name rather than
  -- requiring a current reticle or a focus target.
  if (unitTag==nil or unitTag=='') and type(unitName)=='string' and unitName~='' then
    local myName=GetUnitName('player')
    return type(myName)=='string' and myName~='' and NormalizeTitle(myName)==NormalizeTitle(unitName)
  end
  return false
end
local function IsEnemyDebuff(unitTag,unitName,effectType)
  if IsPlayerUnit(unitTag,unitName) then return false end
  if type(effectType)=='number' then
    -- BuffEffectType: 1 = buff, 2 = debuff. Do not mistake a group
    -- member's benefit for a debuff when the same ability ID is reused.
    local debuffType=BUFF_EFFECT_TYPE_DEBUFF or 2
    if effectType~=debuffType then return false end
  end
  return true
end
local function TargetKey(unitId,unitName,unitTag)
  local id=tonumber(unitId)
  if id and id>0 then return 'id:'..tostring(id) end
  if type(unitName)=='string' and unitName~='' then return 'name:'..NormalizeTitle(unitName) end
  if unitTag=='reticleover' then
    local name=GetUnitName('reticleover')
    if type(name)=='string' and name~='' then return 'name:'..NormalizeTitle(name) end
  end
  return 'unknown'
end
local function RefreshDebuffState(state,now)
  local maxEnd=0
  local estimated=false
  local count=0
  for key,target in pairs(state.targets) do
    if type(target.untilTime)~='number' or target.untilTime<=now then
      state.targets[key]=nil
    else
      count=count+1
      if target.untilTime>maxEnd then
        maxEnd=target.untilTime
        estimated=(target.estimated==true)
      end
    end
  end
  state.targetCount=count
  state.untilTime=maxEnd
  state.timerEstimated=estimated
end
-- Prevent unusual mass target effects from growing state.targets unbounded.
local function CapTargets(state)
  local n=0
  local earliestKey,earliestEnd=nil,math.huge
  for key,info in pairs(state.targets) do
    n=n+1
    if (info.untilTime or 0)<earliestEnd then earliestEnd=info.untilTime or 0;earliestKey=key end
  end
  if n>MAX_TARGETS_PER_EFFECT and earliestKey then state.targets[earliestKey]=nil end
end
-- Map an untagged EVENT_EFFECT_CHANGED and a reticle scan to the same enemy
-- where possible. The reticle scan has only a name (not a reliable unitId).
-- Do NOT merge two enemies with identical names: the source has to be unique.
local function ExistingTargetKey(state,unitId,unitName,unitTag)
  local key=TargetKey(unitId,unitName,unitTag)
  local name=(type(unitName)=='string' and unitName~='') and NormalizeTitle(unitName) or nil
  local named=name and ('name:'..name) or nil
  if key:sub(1,3)=='id:' then
    -- A prior reticle scan may have recorded the same boss under its name.
    if named and state.targets[named] then
      local stale=state.targets[named]
      local byId=state.targets[key]
      if not byId or stale.untilTime>(byId.untilTime or 0) then
        state.targets[key]=stale
      end
      state.targets[named]=nil
    end
    return key
  end
  if named then
    local found=nil
    for otherKey,info in pairs(state.targets) do
      if otherKey:sub(1,3)=='id:' and info.unitName==name then
        if found then return key end -- ambiguous: different enemies, same name
        found=otherKey
      end
    end
    if found then return found end
  end
  return key
end

-- The endTime is SERVER-REPORTED absolute expiry, not a guessed spell duration.
-- Nazaray increases this expiry on Major/Minor debuffs, without reapplying them.
-- EFFECT_RESULT_UPDATED and target snapshots both refresh the same timer.
local function ApplyDebuff(entry,beginTime,endTime,unitId,unitName,unitTag,source,change,actualId)
  local state=R.states[entry.uid]
  if not state then return end
  local now=Now()
  local grouped=Grouped(entry)
  local observedId=ValidId(actualId) or entry.abilityId
  local key
  if grouped then
    local base=TargetKey(unitId,unitName,unitTag)
    local suffix='|effect:'..tostring(observedId)
    key=base..suffix
    -- A restored snapshot must not duplicate an existing identified timer.
    if source=='reticle-scan' and base:sub(1,5)=='name:' then
      for k,t in pairs(state.targets) do
        if k:sub(1,3)=='id:' and k:sub(-#suffix)==suffix and t.unitName==base:sub(6)
           and t.untilTime==endTime then return end
      end
    end
    -- A reticle name-only scan can precede the identified target event.
    -- Migrate its one specific source entry; never merge other group IDs.
    if base:sub(1,3)=='id:' and type(unitName)=='string' and unitName~='' then
      local nameKey='name:'..NormalizeTitle(unitName)..suffix
      local scanned=state.targets[nameKey]
      if scanned then
        local previous=state.targets[key]
        if not previous or scanned.untilTime>(previous.untilTime or 0) then
          state.targets[key]=scanned
        end
        state.targets[nameKey]=nil
      end
    end
  else
    key=ExistingTargetKey(state,unitId,unitName,unitTag)
  end
  local old=state.targets[key]
  local begin=(type(beginTime)=='number' and beginTime>0) and beginTime or now
  if type(endTime)~='number' or endTime<=now then return end
  if old and old.untilTime==endTime and old.beginTime==begin and change==EFFECT_RESULT_UPDATED then return end
  local prevEnd=old and old.untilTime or nil
  -- The reticle scan can lag behind a Nazaray extension event. Never let
  -- an older scan shorten an authoritative, still-active expiry. Fades and
  -- genuine new event applications remain authoritative.
  if old and source=='reticle-scan' and endTime<old.untilTime-.20 and old.untilTime>now then return end
  -- An increase of absolute expiry can be Nazaray, a refresh, or another
  -- extender. We do not assume Nazaray unless the game reports the change.
  local extended=prevEnd and endTime>prevEnd+.20
  local changedBegin=old and math.abs(begin-(old.beginTime or 0))>.15
  local gained=(change==EFFECT_RESULT_GAINED)
  local newCast=not old or (changedBegin and not extended and (gained or source=='reticle-scan'))
  -- Preserve original application time for a true prolongation: no cooldown
  -- restart and no artificial timer reset. For a new cast use its new begin.
  local effectiveBegin=(old and extended) and old.beginTime or begin
  state.targets[key]={beginTime=effectiveBegin,untilTime=endTime,estimated=false,
                      unitName=(type(unitName)=='string' and NormalizeTitle(unitName)) or (old and old.unitName)}
  if not old then CapTargets(state) end
  if newCast and entry.cooldown and entry.cooldown>0 then
    state.cooldownUntil=math.max(state.cooldownUntil,begin+entry.cooldown)
  end
  RefreshDebuffState(state,now)
  if R.debug then
    if extended and old then
      DebugSay(string.format(L('ПРОДЛЕНИЕ %s цель=%s +%.1f с осталось=%.1f с источник=%s','EXTEND %s target=%s +%.1fs remaining=%.1fs via=%s'),
        DisplayName(entry),key,endTime-prevEnd,endTime-now,source))
    elseif newCast then
      DebugSay(string.format(L('НАЧАЛО дебаффа %s цель=%s конец=%.1f источник=%s','START debuff %s target=%s end=%.1f via=%s'),
        DisplayName(entry),key,endTime,source))
    elseif prevEnd and math.abs(endTime-prevEnd)>.20 then
      DebugSay(string.format(L('ОБНОВЛЕНИЕ дебаффа %s цель=%s осталось=%.1f источник=%s','REFRESH debuff %s target=%s remaining=%.1f via=%s'),
        DisplayName(entry),key,endTime-now,source))
    end
  end
end
local function FadeDebuff(entry,unitId,unitName,unitTag,actualId)
  local state=R.states[entry.uid]
  if not state then return end
  if Grouped(entry) then
    local suffix='|effect:'..tostring(ValidId(actualId) or entry.abilityId)
    local key=TargetKey(unitId,unitName,unitTag)..suffix
    state.targets[key]=nil
    if type(unitName)=='string' and unitName~='' then
      local normalized=NormalizeTitle(unitName)
      state.targets['name:'..normalized..suffix]=nil
      if not tonumber(unitId) or tonumber(unitId)<=0 then
        for otherKey,info in pairs(state.targets) do
          if otherKey:sub(-#suffix)==suffix and info.unitName==normalized then
            state.targets[otherKey]=nil
          end
        end
      end
    end
    RefreshDebuffState(state,Now())
    return
  end
  local key=TargetKey(unitId,unitName,unitTag)
  state.targets[key]=nil
  -- The ID-based state may have been updated via a name-only reticle scan;
  -- remove its corresponding state when a named (ID-less) fade is reported.
  if (not tonumber(unitId) or tonumber(unitId)<=0) and type(unitName)=='string' and unitName~='' then
    local normalized=NormalizeTitle(unitName)
    for otherKey,info in pairs(state.targets) do
      if info.unitName==normalized then state.targets[otherKey]=nil end
    end
  end
  -- Reticle scans have names but no numeric unit ID. Remove their shadow
  -- entry too when the corresponding target's event explicitly fades.
  if type(unitName)=='string' and unitName~='' then
    state.targets['name:'..NormalizeTitle(unitName)]=nil
  end
  RefreshDebuffState(state,Now())
end
-- Mastery values are derived ONLY from genuine observed state.
-- Unsupported context-dependent models remain unknown instead of inventing a percentage.
local function MasteryAmount(entry,state,now)
  local meta=MASTERY.byKey[entry.masteryKey]
  if not meta then return nil end
  if MASTERY.DisplayAmount then
    local handled,amount=MASTERY.DisplayAmount(entry,state,now)
    if handled then return amount end
  end
  local n=tonumber(state.stacks) or 0
  if meta.model=='stacks_percent' and n>0 and (state.activeFlag or state.untilTime>now) then
    if meta.cap>0 then n=math.min(n,meta.cap) end
    return tostring(math.floor(n*(meta.value or 0)+.5))..'%'
  elseif meta.model=='timed_percent' and state.untilTime>now then
    return tostring(meta.value)..'%'
  elseif meta.model=='timed_number' and state.untilTime>now then
    return '+'..tostring(meta.value)
  elseif n>0 and (state.activeFlag or state.untilTime>now) then
    return 'x'..tostring(n)
  end
  return nil
end
-- A regular tick or an immediate UI action also satisfies a pending redraw.
local redrawKey=ADDON..'MasteryRedraw'
local function UpdateWidgets()
  if R.widgetsDirty then
    R.widgetsDirty=false
    EM:UnregisterForUpdate(redrawKey)
  end
  local now=Now()
  for _,entry in ipairs(R.entries) do
    local w,s=R.widgets[entry.uid],R.states[entry.uid]
    if w and s then
      local meta=entry.kind=='mastery' and MASTERY.byKey[entry.masteryKey]
      local custom=meta and meta.customPrimary and MASTERY.UpdateWidgetExtras
      if entry.kind=='debuff' or (entry.kind=='mastery' and MASTERY.byKey[entry.masteryKey] and MASTERY.byKey[entry.masteryKey].target) then
        RefreshDebuffState(s,now)
      end
      if entry.kind=='buff' and Grouped(entry) then RefreshGroupBuff(s,now) end
      if entry.kind=='mastery' or entry.showStacks then
        local amount
        if entry.showStacks then
          amount=(s.untilTime>now and s.stacks>0) and ('x'..tostring(s.stacks)) or ''
        else amount=MasteryAmount(entry,s,now) or '' end
        if w.lastAmount~=amount then w.amount:SetText(amount);w.lastAmount=amount end
      end
      local untilTime=(s.testUntil>now) and s.testUntil or s.untilTime
      local cooldownUntil=(s.testCD>now) and s.testCD or s.cooldownUntil
      if custom then
        -- The class module owns text and font. Only the border mode is shared.
        SetHudMode(w,(untilTime>now or s.primaryText or s.activeFlag) and 'active'
          or (cooldownUntil>now and 'cooldown' or 'idle'))
      elseif untilTime>now then
        SetHudMode(w,'active')
        SetHudTime(w,untilTime-now,s.timerEstimated and (entry.kind=='mastery' or IsOffBalanceEntry(entry)))
      elseif s.primaryText then
        SetHudMode(w,'active')
        if w.lastText~=s.primaryText then w.timer:SetText(s.primaryText);w.lastText=s.primaryText end
      elseif entry.kind=='werewolf' and entry.werewolfKey=='rampage' and WEREWOLF.IsTransformed() then
        -- Native werewolf resource only; do not estimate if the API differs.
        local power=WEREWOLF.GetFury()
        local text=power~=nil and tostring(power) or '--'
        local mode=power==1000 and 'furyReady' or (power~=nil and 'furyCharging' or 'idle')
        if mode=='furyReady' then
          if w.mode~=mode then
            w.mode=mode;w.timer:SetColor(1,.78,.25,1);w.tex:SetAlpha(1)
            w.bg:SetCenterColor(.83,.62,.18,1);w.bg:SetEdgeColor(.83,.62,.18,1)
          end
        elseif mode=='furyCharging' then
          if w.mode~=mode then
            w.mode=mode;w.timer:SetColor(1,1,1,1);w.tex:SetAlpha(.8)
            w.bg:SetCenterColor(.42,.42,.48,.7);w.bg:SetEdgeColor(.42,.42,.48,.7)
          end
        else SetHudMode(w,'idle') end
        if w.font~='$(BOLD_FONT)|20|soft-shadow-thick' then w.font='$(BOLD_FONT)|20|soft-shadow-thick';w.timer:SetFont(w.font) end
        if w.lastText~=text then w.timer:SetText(text);w.lastText=text end
      elseif entry.kind=='mastery' and s.activeFlag then
        SetHudMode(w,'active')
        if w.lastText~='--' then w.timer:SetText('--');w.lastText='--' end
      elseif cooldownUntil>now then
        SetHudMode(w,'cooldown')
        SetHudTime(w,cooldownUntil-now,s.cooldownEstimated and s.testCD<=now)
      else
        SetHudMode(w,'idle')
        if w.font~='$(BOLD_FONT)|29|soft-shadow-thick' then
          w.timer:SetFont('$(BOLD_FONT)|29|soft-shadow-thick');w.font='$(BOLD_FONT)|29|soft-shadow-thick'
        end
        if w.lastText~='--' then w.timer:SetText('--');w.lastText='--' end
      end
      -- Optional module-specific HUD extras; currently used only by
      -- Sorcerer's Sphere of Influence dual timer.
      if MASTERY.UpdateWidgetExtras then MASTERY.UpdateWidgetExtras(entry,w,now) end
    end
  end
end
local ApplyMastery
-- Reused only for player buff scans; no temporary table allocation per tick.
local buffSeen={}
local function ScanUnit(kind,focusChanged,scheduled)
  local idx=R.index
  local player=kind=='buff'
  local food=player and FOOD.IsEnabled()
  local wolf=player and WEREWOLF.IsTransformed()
  local initial=not scheduled or focusChanged or idx.restore[kind]
  local recover=initial or R.filtersOK==false
  local reconcile=recover and idx.need[kind]
  if scheduled and not (reconcile or idx.continuous[kind] or food or (wolf and initial)) then return end
  idx.restore[kind]=false
  local matchAll=recover
  local matchSelected=matchAll or (not player and next(idx.off))
  local unitTag=(kind=='buff') and 'player' or 'reticleover'
  local aura=R.index[kind]
  if aura then
    local proc=aura.proc
    proc.untilTime,proc.observedId,proc.active=0,nil,false
  end
  local missing=kind=='debuff' and not DoesUnitExist(unitTag)
  local focus=kind=='debuff' and R.index.statusFocus
  if focus then focus.begin(focusChanged,missing) end
  local veil=kind=='debuff' and R.index.vulnerability and R.states[R.index.vulnerability]
  if veil then veil.vulnerabilityEnd=0 end
  local mark=kind=='debuff' and R.index.ownMark
  if mark and (focusChanged or missing) then
    mark.clear(R.states[mark.uid])
  end
  local entry=kind=='debuff' and R.index.reticleEntry
  local current=entry and R.states[entry.uid]
  if current then
    -- Rebuild from this unit alone, even when two targets share a name.
    current.targets.reticleover=nil
    current.untilTime,current.stacks,current.targetCount=0,0,0
    current.activeFlag,current.timerEstimated=false,false
    current.observedId,current.lastBegin=nil,nil
  end
  if missing then
    for uid in pairs(R.index.off) do
      local state=R.states[uid]
      if state and state.ob then OB.Reset(state) end
    end
    return
  end
  local now=Now()
  local count=GetNumBuffs(unitTag)
  local seen=nil
  if kind=='buff' then
    for uid in pairs(buffSeen) do buffSeen[uid]=nil end
    seen=buffSeen
    if food then FOOD.BeginScan() end
  end
  local unitName=(kind=='debuff' and GetUnitName(unitTag)) or ''
  if focus then focus.name=unitName end
  for i=1,count do
    local name,start,finish,buffSlot,stacks,icon,_,effectType,_,_,id,removable,own=GetUnitBuffInfo(unitTag,i)
    if focus and focus.ids[id] and finish>now then
      focus.visible[id]=math.max(focus.visible[id] or 0,finish)
    end
    -- Only Harvest checks duration. Brittle uses the observed deadline.
    if aura and own and aura.ids[id] and finish>now and finish>aura.proc.untilTime
       and effectType==(kind=='buff' and BUFF_EFFECT_TYPE_BUFF or BUFF_EFFECT_TYPE_DEBUFF)
       and (not aura.tenths or math.floor((finish-start)*10+0.5)==aura.tenths) then
      local proc=aura.proc
      proc.untilTime,proc.observedId,proc.active=finish,id,true
    end
    if veil and own and effectType==BUFF_EFFECT_TYPE_DEBUFF and finish>now
       and GROUPS.Find('debuff',id)=='debuff:Major Vulnerability' then
      veil.vulnerabilityEnd=math.max(veil.vulnerabilityEnd,finish)
    end
    if current and R.index.reticleIds[id] and own and effectType==BUFF_EFFECT_TYPE_DEBUFF
       and type(finish)=='number' and finish>now then
      local n=tonumber(stacks) or 0
      -- Keep a single coherent observation if the client lists both IDs.
      if n>current.stacks or (n==current.stacks and finish>current.untilTime) then
        local target=current.reticleTarget or {}
        current.reticleTarget=target
        target.beginTime,target.untilTime=start,finish
        current.targets.reticleover=target
        current.untilTime,current.stacks,current.targetCount=finish,n,1
        current.observedId,current.lastBegin=id,start
      end
    end
    if ValidId(id) then
      local effect=(matchAll or not player) and R.index.ownEffects[id]
      if effect and effect.unit==unitTag and (effect.restore or
          (effect.source==COMBAT_UNIT_TYPE_PLAYER and own)) then
        if seen then seen[effect.uid]=true end
        effect.observe(R.states[effect.uid],nil,start,finish,stacks,now,nil,buffSlot)
      end
      if kind=='buff' then
        local observer=matchAll and own and R.index.ownObservers[id]
        if observer then observer(id,start,finish,nil,now) end
        if wolf and initial then WEREWOLF.ObserveScan(id,start,finish,stacks) end
        if food then FOOD.Observe(id,name,start,finish,icon,removable) end
      end
      for _,entry in ipairs(matchSelected and ScanMatches(id,name) or EMPTY_MATCHES) do
        if R.index.off[entry.uid] then
          if kind=='debuff' and (id==OB.immunityId or effectType==BUFF_EFFECT_TYPE_DEBUFF) then
            OB.Scan(R.states[entry.uid],id,start,finish,now)
          end
        elseif entry.kind=='mastery' and matchAll then
          local meta=MASTERY.byKey[entry.masteryKey]
          if meta and ((meta.target and kind=='debuff') or (not meta.target and kind=='buff')) then
            local state=R.states[entry.uid]
            if state then
              local countStacks=stacks
              if kind=='buff' then seen[entry.uid]=true end
              ApplyMastery(entry,EFFECT_RESULT_UPDATED,start,finish,countStacks,unitTag,unitName,nil,'unit-scan',id)
            end
          end
        elseif entry.kind==kind and matchAll then
          if kind=='buff' then
            seen[entry.uid]=true
            ApplyEffect(entry,start,finish,'player-scan',id)
          else
            -- Scanning the current target is only a fallback; it does not
            -- constrain the tracking to that target after the reticle moves.
            ApplyDebuff(entry,start,finish,nil,unitName,unitTag,'reticle-scan',nil,id)
          end
        end
      end
    end
  end
  if kind=='buff' then
    if food then FOOD.EndScan(now) end
    if not matchAll then return end
    for _,effect in pairs(R.index.ownEffects) do
      if effect.restore then
        effect.restore=false
        R.states[effect.uid].initialAuraChecked=true
      elseif effect.unit=='player' and not seen[effect.uid] then
        R.states[effect.uid].ignoreFadedScan=nil
      end
    end
    for _,entry in ipairs(R.entries) do
      if entry.kind=='buff' and not seen[entry.uid] then
        local state=R.states[entry.uid]
        if state and state.untilTime>now then
          state.untilTime=0
          state.lastBegin=nil
          if Grouped(entry) then state.buffSources={} end
          if R.debug then DebugSay(L('КОНЕЦ баффа ','END buff ')..DisplayName(entry)..' via=player-scan') end
        end
      end
    end
  end
end
local SyncAutoMastery
local SyncAutoWerewolf
local function Tick()
  if not R.sv then return end
  -- Recheck as a safety net after load screens and scene transitions where
  -- the HUD scene callback order varies between ESO client versions.
  UpdateHudSceneVisibility()
  if R.masteryDirty and R.hudSceneVisible and Now()>=(R.masteryRefreshAt or 0) then
    SyncAutoMastery()
  end
  -- Transformation detection stays active even with no selected effects.
  WEREWOLF.RefreshForm()
  local wolf=WEREWOLF.IsTransformed()
  if wolf~=R.lastWolf then
    R.lastWolf=wolf
    if wolf then R.index.restore.buff=true elseif next(R.autoWerewolf) then SyncAutoWerewolf() end
  end
  ScanUnit('buff',false,true)
  if wolf and WEREWOLF.ConsumeChanges(Now()) then SyncAutoWerewolf() end
  MASTERY.Warmask.Tick(Now())
  local members=MASTERY.Synergies.Tick(Now(),R.hudVisible and R.hudSceneVisible)
  GROUPFRENZY.Tick(Now(),R.hudVisible and R.hudSceneVisible,WEREWOLF.IsTransformed(),members)
  -- The live reticle selects Wildfire Embers, Malevolent Promise and Off Balance. Other debuffs
  -- continue to track event targets after the reticle moves.
  ScanUnit('debuff',false,true)
  UpdateWidgets()
end
ApplyMastery=function(entry,change,start,finish,stacks,unitTag,unitName,unitId,source,actualId,effectType)
  local state=R.states[entry.uid]
  local meta=MASTERY.byKey[entry.masteryKey]
  if not state or not meta then return false end
  local isTarget=meta.target
  if isTarget then
    if not IsEnemyDebuff(unitTag,unitName,effectType) then return false end
  elseif not IsPlayerUnit(unitTag,unitName) then
    return false
  end
  local ended=(change==EFFECT_RESULT_FADED)
  if isTarget then
    if ended then FadeDebuff(entry,unitId,unitName,unitTag)
      if state.untilTime<=Now() then state.stacks=0;state.activeFlag=false end
    elseif type(finish)=='number' and finish>Now() then
      ApplyDebuff(entry,start,finish,unitId,unitName,unitTag,source,change,actualId)
      state.stacks=tonumber(stacks) or 0
      state.observedId=actualId
    end
  elseif ended then
    state.untilTime=0;state.activeFlag=false;state.stacks=0;state.lastBegin=nil
  else
    state.activeFlag=true
    state.stacks=tonumber(stacks) or 0
    state.observedId=actualId
    if type(finish)=='number' and finish>Now() then
      ApplyEffect(entry,start,finish,source)
    else state.untilTime=0 end
  end
  if MASTERY.OnObservedEffect then
    MASTERY.OnObservedEffect(entry,meta,state,change,start,finish,stacks,source,actualId,Now())
  end
  if R.debug then DebugSay(string.format(L('МАСТЕРСТВО %s ID=%s заряды=%s конец=%s источник=%s','MASTERY %s observedID=%s stacks=%s end=%s source=%s'),
    meta.title,tostring(state.observedId),tostring(state.stacks),tostring(finish),source)) end
  return true
end
local function RequestWidgets()
  if R.widgetsDirty then return end
  R.widgetsDirty=true
  EM:RegisterForUpdate(redrawKey,0,UpdateWidgets)
end
local function OnEffectChanged(_,change,slot,effectName,unitTag,start,finish,stacks,iconName,buffType,effectType,abilityType,statusEffectType,unitName,unitId,abilityId,sourceType)
  local entries=R.index.byId[abilityId]
  if not entries then return end
  local immediate=false
  for _,entry in ipairs(entries) do
    if R.index.off[entry.uid] then
      if OB.Event(R.states[entry.uid],abilityId,start,finish,change,unitTag,unitId,Now()) then immediate=true end
    elseif entry.kind=='mastery' then
      if ApplyMastery(entry,change,start,finish,stacks,unitTag,unitName,unitId,'effect-event',abilityId,effectType) then immediate=true end
    else
    local relevant
    if entry.kind=='buff' then
      relevant=IsPlayerUnit(unitTag,unitName)
    else
      relevant=IsEnemyDebuff(unitTag,unitName,effectType)
    end
    if R.debug then
      DebugSay(string.format(L('СОБЫТИЕ %s тип=%s юнит=%s изменение=%s до=%s учтено=%s','EVENT %s kind=%s unit=%s change=%s until=%s relevant=%s'),
        DisplayName(entry),entry.kind,tostring(unitTag),tostring(change),tostring(finish),tostring(relevant)))
    end
    if relevant then
      if entry.kind=='buff' then
        local state=R.states[entry.uid]
        if state then
          if change==EFFECT_RESULT_FADED then
            if Grouped(entry) then
              if state.buffSources then state.buffSources[abilityId]=nil end
              RefreshGroupBuff(state,Now())
            else
              state.untilTime=0;state.lastBegin=nil
            end
          else ApplyEffect(entry,start,finish,'effect-event',abilityId) end
        end
      else
        if change==EFFECT_RESULT_FADED then FadeDebuff(entry,unitId,unitName,unitTag,abilityId)
        else ApplyDebuff(entry,start,finish,unitId,unitName,unitTag,'effect-event',change,abilityId) end
      end
    end
    end -- regular buff/debuff
  end
  -- Ordinary timers redraw on Tick so an immediate FADE + GAIN never flashes idle.
  if immediate then RequestWidgets() end
end
local function OnBossRosterChanged()
  for uid in pairs(R.index.off) do
    local state=R.states[uid]
    if state and state.bossRecords then
      state.bossRecords=nil
      OB.Reset(state)
    end
  end
  UpdateWidgets()
end
-- A rejected filter is unregistered by NewEventSet. Other IDs remain filtered.
local function OnOwnMastery(_,change,slot,_,_,start,finish,stacks,_,_,_,_,_,_,unitId,id)
  local effect=R.index.ownEffects[id]
  local state=R.states[effect.uid]
  if effect.restore then
    state.initialAuraChecked=true
    effect.restore=false
  end
  effect.observe(state,change,start,finish,stacks,Now(),unitId,slot)
  RequestWidgets()
end
local syncEffectSet=MASTERY.NewEventSet()
SyncEffectEvents=function()
  R.filtersOK=syncEffectSet(function(Add)
    if next(R.index.off) then
      Add(ADDON..'BossRoster',EVENT_BOSSES_CHANGED,OnBossRosterChanged)
    end
    for id,effect in pairs(R.index.ownEffects) do
      Add(ADDON..'OwnMastery_'..id,EVENT_EFFECT_CHANGED,OnOwnMastery,
          REGISTER_FILTER_ABILITY_ID,id,REGISTER_FILTER_UNIT_TAG,effect.unit,
          REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,effect.source)
    end
    for id in pairs(R.index.byId) do
      Add(ADDON..'Effect_'..id,EVENT_EFFECT_CHANGED,OnEffectChanged,REGISTER_FILTER_ABILITY_ID,id)
    end
  end)
end
-- Combat exit is delayed and cancellable. Retain still-valid debuffs and
-- cooldowns: a tank can leave combat while the raid is still fighting.
local function CombatCleanup()
  EM:UnregisterForUpdate(ADDON..'CombatCleanup')
  R.cleanupPending=false
  if R.combat or (IsUnitInCombat('player')) then return end
  local now=Now()
  for _,entry in ipairs(R.entries) do
    local state=R.states[entry.uid]
    if state then
      local meta=entry.kind=='mastery' and MASTERY.byKey[entry.masteryKey]
      local targeted=entry.kind=='debuff' or (meta and meta.target)
      if targeted then
        RefreshDebuffState(state,now)
      elseif entry.kind=='buff' and Grouped(entry) then
        RefreshGroupBuff(state,now)
      end
      -- Zero can mean a live, untimed passive. Its class module owns that state.
      if state.untilTime<=now and (state.untilTime>0 or targeted or not meta) then
        state.untilTime=0
        state.lastBegin=nil
        state.activeFlag=false
        state.stacks=0
        state.timerEstimated=false
      end
      if state.cooldownUntil<=now then state.cooldownUntil=0 end
      if state.testUntil<=now then state.testUntil=0 end
      if state.testCD<=now then state.testCD=0 end
    end
  end
  UpdateWidgets()
end
local function OnCombatStateChanged(_,inCombat)
  if inCombat and not R.combat and R.index.resetCount then R.index.resetCount() end
  R.combat=(inCombat==true)
  if R.cleanupPending then EM:UnregisterForUpdate(ADDON..'CombatCleanup');R.cleanupPending=false end
  if not inCombat then
    R.cleanupPending=true
    EM:RegisterForUpdate(ADDON..'CombatCleanup',2000,CombatCleanup)
  end
end
local function RestoreEffects()
  R.index.restore.buff=true
  R.index.restore.debuff=true
  Tick()
end
local function OnTargetChange()
  MASTERY.Warmask.Target()
  if not (R.index.need.debuff or R.index.continuous.debuff) then return end
  -- Discard the previous reticle binding before reading the next unit.
  for uid in pairs(R.index.off) do
    local state=R.states[uid]
    if state then OB.Focus(state,Now()) end
  end
  ScanUnit('debuff',true,true)
  UpdateWidgets()
end
-- Search uses only the explicitly classified dictionary and verified presets.
-- Saved and runtime discoveries are retained for compatibility, not search.
local function BuildCatalog(kind)
  local cat=SEARCH.Build(kind,GROUPS,RU,VERIFIED[kind],PRESETS[kind])
  R.searchCatalog=R.searchCatalog or {}
  R.searchCatalog[kind]=cat
  return cat
end
local function Refill(kind)
  BuildCatalog(kind)
  local ui=R.ui.lines[kind]
  if ui and ui.preview then
    local sel=R.selected[kind]
    if sel and sel.id then
      ui.preview:SetTexture(AutoTexture(sel.id,kind,sel.effectIds))
      ui.preview:SetHidden(false)
    else
      -- No active selection: do not leave a stale or fallback icon in the UI.
      ui.preview:SetHidden(true)
    end
  end
end
local function SelectedEffectName(kind)
  local selected=R.selected[kind]
  return (selected and selected.name) or L('Эффект не выбран','No effect selected')
end
local function HideResults()
  if R.ui.searchPopup then R.ui.searchPopup.window:SetHidden(true) end
end
-- Keep the search panel consistent with the list of actual indicators.
-- Selecting an effect is UI-only state; removing its indicator must clear
-- the preview, selected title and success message as a single operation.
local function ClearSearchSelection(kind)
  if kind~='buff' and kind~='debuff' then return end
  R.selected[kind]={}
  local line=R.ui.lines and R.ui.lines[kind]
  if not line then return end
  if line.search and line.search:GetText()~='' then line.search:SetText('') end
  if line.preview then line.preview:SetHidden(true) end
  if line.selected then line.selected:SetText(L('Эффект не выбран','No effect selected')) end
  if line.status then line.status:SetText('') end
  HideResults()
end
local AddEffect -- forward declaration: result click immediately adds a tracked indicator
local function SelectSearchResult(kind,entry)
  if not entry or (kind~='buff' and kind~='debuff') then return end
  local cat=R.searchCatalog and R.searchCatalog[kind] or BuildCatalog(kind)
  entry=cat.byId[entry.id]
  if not entry then return end
  local sel=R.selected[kind]
  sel.id=entry.id;sel.name=entry.title;sel.groupKey=entry.groupKey
  sel.effectIds=CopyIds(entry.ids,entry.id)
  local ui=R.ui.lines[kind]
  ui.selected:SetText(SelectedEffectName(kind))
  local icon,iconId=AutoTexture(entry.id,kind,entry.ids)
  sel.autoIconId=iconId
  ui.preview:SetTexture(icon)
  ui.preview:SetHidden(false)
  -- The result itself is the Add action. No secondary selection or button.
  -- Duplicate and MAX checks remain centralized in AddEffect.
  local added=AddEffect(kind)
  HideResults()
  if added then
    ui.search:SetText('')
    ui.selected:SetText(L('Добавлен: ','Added: ')..entry.title)
    ui.status:SetText(L('Индикатор добавлен. Удалить его можно через X в списке ниже.','Indicator added. Click X in the list below to remove it.'))
    if ui.search.LoseFocus then ui.search:LoseFocus() end
  else
    ui.status:SetText(L('Эффект не добавлен: возможно, он уже есть или достигнут лимит.','Effect already added or indicator limit reached.'))
  end
end
local function ShowResults(kind)
  local ui=R.ui.lines[kind]
  local popup=R.ui.searchPopup
  if not ui or not popup then return end
  local typed=ui.search:GetText()
  if not typed or typed=='' then HideResults();return end
  local cat=R.searchCatalog and R.searchCatalog[kind] or BuildCatalog(kind)
  local matches=SEARCH.Match(cat,typed,#popup.rows)
  if #matches==0 then HideResults();ui.status:SetText(L('Ничего не найдено','No matches'));return end
  ui.status:SetText(L('Выбери эффект из найденных','Choose a matching effect'))
  popup.kind=kind
  -- Never render a detached popover while the settings panel is closed.
  local parent=R.ui.window
  if not parent or parent:IsHidden() then HideResults();return end
  popup.window:ClearAnchors()
  popup.window:SetAnchor(TOPLEFT,parent,TOPLEFT,138,ui.searchY+33)
  popup.window:SetDimensions(574,8+#matches*35)
  for i,row in ipairs(popup.rows) do
    local match=matches[i]
    row.item=match
    if match then
      row.button.ramaladniCaption:SetText(match.title)
      row.button:SetHidden(false)
      row.icon:SetTexture(AutoTexture(match.id,kind,match.ids))
      row.icon:SetHidden(false)
    else
      row.button:SetHidden(true)
      row.icon:SetHidden(true)
    end
  end
  popup.window:SetHidden(false)
end
local function CreateSearchPopup()
  -- Popup is a CHILD of settings, not an independent top-level window.
  -- Closing the settings by Escape/another scene can never leave text behind.
  -- A separate TOP LEVEL popover is necessary here: as a child control it
  -- was visually visible but lay below sibling settings rows, blocking clicks.
  -- Config.OnHide always closes this popover, including Escape/scene switches.
  local pane=WM:CreateTopLevelWindow('RamaladniSearchResultsV104')
  pane:SetDimensions(574,225)
  pane:SetDrawTier(DT_HIGH)
  pane:SetDrawLayer(DL_OVERLAY)
  pane:SetDrawLevel(100)
  pane:SetClampedToScreen(true)
  pane:SetMouseEnabled(true)
  pane:SetHidden(true)
  local bg=Background(nil,pane)
  bg:SetCenterColor(.035,.045,.064,.99)
  bg:SetEdgeColor(.60,.46,.25,.96)
  local popup={window=pane,kind=nil,rows={}}
  R.ui.searchPopup=popup
  for i=1,6 do
    local rowIndex=i
    local button=Button('RamaladniResultV104_'..i,pane,'',40,4+(i-1)*35,526,31,function()
      local result=popup.rows[rowIndex].item
      if result then SelectSearchResult(popup.kind,result) end
    end)
    button.ramaladniCaption:SetFont('$(MEDIUM_FONT)|15|soft-shadow-thin')
    local tex=WM:CreateControl(nil,pane,CT_TEXTURE)
    tex:SetAnchor(TOPLEFT,pane,TOPLEFT,9,6+(i-1)*35)
    tex:SetDimensions(27,27)
    tex:SetMouseEnabled(false)
    button:SetHidden(true)
    tex:SetHidden(true)
    popup.rows[i]={button=button,icon=tex}
  end
end
local function RefreshList()
  if not R.ui.rows then return end
  for i,row in ipairs(R.ui.rows) do
    local e=R.sv.entries[i]
    if e then
      local cd=(e.cooldown and e.cooldown>0) and string.format(L(' | откат %.1f с',' | cooldown %.1f s'),e.cooldown) or ''
      local kindLabel=e.kind=='buff' and '+' or (e.kind=='debuff' and '-' or '*')
      row.text:SetText(kindLabel..'  '..DisplayName(e)..cd)
      row.icon:SetTexture(e.kind=='mastery' and
        (e.iconId and TextureFor(e.iconId,e.kind) or e.iconPath or TextureFor(e.abilityId,e.kind))
        or TextureFor(e.autoIconId or e.abilityId,e.kind))
      row.icon:SetHidden(false)
      row.delete:SetHidden(false);row.delete.uid=e.uid
    else row.text:SetText('');row.icon:SetHidden(true);row.delete:SetHidden(true);row.delete.uid=nil end
  end
  R.ui.count:SetText(string.format(L('Индикаторов: %d / %d','Indicators: %d / %d'),#R.sv.entries,MAX))
end
local DeleteEffect
-- A selection, not an individual ability ID, is the unit of configuration.
AddEffect=function(kind)
  if kind~='buff' and kind~='debuff' then return false end
  if #R.sv.entries>=MAX then Say(L('Максимум ','Maximum of ')..MAX..L(' индикаторов',' indicators'));return false end
  local sel=R.selected[kind]
  local id=sel and ValidId(sel.id)
  if not id then Say(L('Найди и выбери эффект.','Search for an effect and select it.'));return false end
  local cat=R.searchCatalog and R.searchCatalog[kind] or BuildCatalog(kind)
  local classified=cat.byId[id]
  if not classified then Say(L('Эффект не входит в выбранную категорию.','This effect does not belong to the selected category.'));return false end
  id=classified.id
  local group=classified.groupKey
  for _,e in ipairs(R.sv.entries) do
    if e.kind==kind and ((group and ResolvedGroup(e)==group) or cat.byId[e.abilityId]==classified or e.abilityId==id) then
      Say(L('Этот эффект уже добавлен.','This effect is already tracked.'));return false
    end
  end
  local slot=#R.sv.entries
  local entry={uid=R.sv.nextId,kind=kind,abilityId=id,name=classified.ru..' / '..classified.en,
    groupKey=group,effectIds=CopyIds(classified.ids,id),autoIconId=sel.autoIconId,
    cooldown=0,x=260+(slot%7)*83,y=220+math.floor(slot/7)*73}
  R.sv.nextId=R.sv.nextId+1
  R.sv.entries[#R.sv.entries+1]=entry
  RebuildTrackingIndex();MakeWidget(entry);RefreshList();Tick()
  Say((kind=='buff' and L('Бафф: ','Buff: ') or L('Дебафф: ','Debuff: '))..DisplayName(entry)..L(' добавлен; перетащи иконку ЛКМ.',' added. Drag the icon with the left mouse button.'))
  return true
end
DeleteEffect=function(uid)
  for i,e in ipairs(R.sv.entries) do
    if e.uid==uid then
      -- Clear only the selected effect that is actually being deleted.
      -- Deleting a different indicator must not erase the current search UI.
      local sel=R.selected[e.kind]
      local selectedGroup=sel and sel.groupKey
      local isSelected=sel and (sel.id==e.abilityId or
        (selectedGroup and selectedGroup==ResolvedGroup(e)))
      RemoveWidget(e)
      table.remove(R.sv.entries,i)
      RebuildTrackingIndex()
      if isSelected then ClearSearchSelection(e.kind) end
      RefreshList()
      Say(L('Индикатор удалён','Indicator removed'))
      return
    end
  end
end
local function DeleteAllEffects()
  if not R.sv then return end
  local count=#R.sv.entries
  for _,entry in ipairs(R.sv.entries) do RemoveWidget(entry) end
  -- No new SavedVariables schema: clearing this list persists after /reloadui.
  R.sv.entries={}
  RebuildTrackingIndex()
  ClearSearchSelection('buff')
  ClearSearchSelection('debuff')
  RefreshList()
  Say(L('Удалено обычных индикаторов: ','Regular indicators removed: ')..count..L('. Активные мастерства остаются.','. Active masteries retained.'))
end
local function Test()
  if #R.entries==0 then Say(L('Сначала добавь эффект.','Add an effect first.'));return end
  for _,e in ipairs(R.entries) do
    local s=R.states[e.uid]
    if s then
      s.testUntil=Now()+5
      s.testCD=Now()+12
    end
  end
  UpdateWidgets()
  Say(L('Тест: 5 сек. зелёным, затем 7 сек. красным (только тест интерфейса).','HUD test: green for 5 seconds, then red for 7 seconds.'))
end
local function BuildLine(win,kind,y)
  local human=kind=='buff' and L('БАФФ','BUFF') or L('ДЕБАФФ','DEBUFF')
  Label(win,human,17,y+5,122,28,'ZoFontGameBold')
  local search=Edit('RamaladniSearchV104_'..kind,win,139,y,553,'')
  search:SetMaxInputChars(96)
  local preview=WM:CreateControl(nil,win,CT_TEXTURE)
  preview:SetAnchor(TOPLEFT,win,TOPLEFT,704,y-3)
  preview:SetDimensions(38,38)
  preview:SetTexture(FALLBACK[kind])
  preview:SetMouseEnabled(false)
  preview:SetHidden(true)
  local selected=Label(win,L('Эффект не выбран','No effect selected'),139,y+37,558,23,'ZoFontGameSmall')
  local status=Label(win,L('Выбери результат поиска — он добавится автоматически.','Select a search result to add it automatically.'),139,y+64,608,21,'ZoFontGameSmall')
  -- White placeholder is a NON-INTERACTIVE label over the empty search box.
  -- It is never inserted into the actual search text, and cannot capture input.
  local hint=WM:CreateControl(nil,search:GetParent(),CT_LABEL)
  hint:SetAnchor(TOPLEFT,search,TOPLEFT,2,2)
  hint:SetDimensions(480,23)
  hint:SetFont('ZoFontGame')
  hint:SetText(L('Введите','Type here'))
  hint:SetColor(1,1,1,1)
  hint:SetVerticalAlignment(TEXT_ALIGN_CENTER)
  hint:SetMouseEnabled(false)
  local ui={search=search,preview=preview,selected=selected,status=status,searchY=y,hint=hint}
  R.ui.lines[kind]=ui
  local function RefreshHint()
    hint:SetHidden(search:GetText()~='' or search:HasFocus())
  end
  search:SetHandler('OnTextChanged',function() RefreshHint();ShowResults(kind) end)
  search:SetHandler('OnFocusGained',function() RefreshHint();ShowResults(kind) end)
  search:SetHandler('OnFocusLost',RefreshHint)
  RefreshHint()
  Refill(kind)
end

-- Auto Mastery is a runtime-only set; regular effect entries remain saved.
-- Existing manual mastery entries are retired once, not silently re-added.
local function RetireManualMasteries()
  local regular={}
  for _,entry in ipairs(R.sv.entries) do
    if type(entry)=='table' and entry.kind~='mastery' then regular[#regular+1]=entry end
  end
  R.sv.entries=regular
  if type(R.sv.masteryPositions)~='table' then R.sv.masteryPositions={} end
end
local function RefreshMasteryLabel()
  if not R.ui.masterySummary then return end
  local names={}
  for _,meta in ipairs(MASTERY.all) do
    if R.autoMastery[meta.key] then names[#names+1]=displayTitle(meta.title) end
  end
  local text=R.masteryKnown and (#names>0 and table.concat(names,'\n') or L('Нет активных пассивок','No active masteries'))
    or L('Ожидание данных навыков','Waiting for skills')
  if R.masteryUnknown and #R.masteryUnknown>0 then
    text=text..L('\nНеизвестные ID: ','\nUnknown IDs: ')..table.concat(R.masteryUnknown,', ')
  end
  R.ui.masterySummary:SetText(text)
end
local function MarkMasteryDirty()
  R.masteryDirty=true
  R.masteryRefreshAt=Now()+0.25 -- coalesce skill/armory events
end
local function DefaultMasteryPosition(slot,total)
  local spacing=HUD_SIZE+8
  local width,height=GuiRoot:GetWidth(),GuiRoot:GetHeight()
  local x=(width-(total*HUD_SIZE+(total-1)*8))/2+(slot-1)*spacing
  local y=(height-HUD_SIZE)/2
  -- Do not move existing HUD controls; find a free nearby position instead.
  local function Free(px,py)
    if px<0 or py<0 or px+HUD_SIZE>width or py+HUD_SIZE>height then return false end
    for _,entry in ipairs(R.sv.entries) do
      if math.abs(px-entry.x)<HUD_SIZE and math.abs(py-entry.y)<HUD_SIZE then return false end
    end
    for _,entry in pairs(R.autoMastery) do
      if math.abs(px-entry.x)<HUD_SIZE and math.abs(py-entry.y)<HUD_SIZE then return false end
    end
    for _,entry in pairs(R.autoWerewolf) do
      if math.abs(px-entry.x)<HUD_SIZE and math.abs(py-entry.y)<HUD_SIZE then return false end
    end
    return true
  end
  for row=0,4 do
    for offset=0,4 do
      if Free(x+offset*spacing,y+row*spacing) then return math.floor(x+offset*spacing+.5),math.floor(y+row*spacing+.5) end
      if offset>0 and Free(x-offset*spacing,y+row*spacing) then return math.floor(x-offset*spacing+.5),math.floor(y+row*spacing+.5) end
    end
  end
  return math.floor(x+.5),math.floor(y+.5)
end
SyncAutoMastery=function()
  local selected,unknown=MASTERY.RefreshActiveMasteries()
  if not selected then
    R.masteryRefreshAt=Now()+0.5 -- wait for initialized data, not an empty build
    return
  end
  R.masteryDirty=false
  R.masteryKnown=true
  R.masteryUnknown=unknown
  local changed=false
  for key,entry in pairs(R.autoMastery) do
    if not selected[key] then
      RemoveWidget(entry)
      R.autoMastery[key]=nil
      changed=true
    end
  end
  local total=0
  for _ in pairs(selected) do total=total+1 end
  local slot=0
  for _,meta in ipairs(MASTERY.all) do
    if selected[meta.key] then
      slot=slot+1
      if not R.autoMastery[meta.key] then
        local pos=R.sv.masteryPositions[meta.key]
        local x,y
        if type(pos)=='table' and type(pos.x)=='number' and type(pos.y)=='number' then
          x,y=pos.x,pos.y
        else
          x,y=DefaultMasteryPosition(slot,total)
        end
        local entry={uid='mastery:'..meta.key,kind='mastery',masteryKey=meta.key,
          abilityId=meta.passiveId,name=displayTitle(meta.title),cooldown=0,x=x,y=y}
        R.autoMastery[meta.key]=entry
        MakeWidget(entry)
        changed=true
      end
    end
  end
  if changed then RebuildTrackingIndex() end
  MASTERY.SyncActiveEvents()
  RefreshMasteryLabel()
end
-- Independent auto HUD: no saved manual entries, no mastery eligibility requirement.
SyncAutoWerewolf=function()
  local changed=false
  local now=Now()
  for slot,meta in ipairs(WEREWOLF.effects) do
    local record=WEREWOLF.GetActive(meta,now)
    local wanted=WEREWOLF.IsTransformed()
    local entry=R.autoWerewolf[meta.key]
    if wanted then
      if not entry then
        local pos=R.sv.werewolfPositions[meta.key]
        local x,y
        if type(pos)=='table' and type(pos.x)=='number' and type(pos.y)=='number' then
          x,y=pos.x,pos.y
        else x,y=DefaultMasteryPosition(slot,#WEREWOLF.effects) end
        entry={uid='werewolf:'..meta.key,kind='werewolf',werewolfKey=meta.key,
          abilityId=meta.ids[1],name=meta.name,showStacks=meta.stacks,cooldown=0,x=x,y=y}
        R.autoWerewolf[meta.key]=entry
        MakeWidget(entry)
        changed=true
      end
      local state=R.states[entry.uid]
      state.untilTime=record and record.finish or 0
      state.stacks=record and record.stacks or 0
      state.activeFlag=record~=nil
      local iconId=record and record.id or entry.abilityId
      local widget=R.widgets[entry.uid]
      if widget.werewolfIconId~=iconId then
        local texture=AutoTexture(iconId,'buff',meta.ids)
        widget.tex:SetTexture(texture)
        widget.werewolfIconId=iconId
      end
    elseif entry then
      RemoveWidget(entry)
      R.autoWerewolf[meta.key]=nil
      changed=true
    end
  end
  if changed then RebuildTrackingIndex() end
end
local function BuildMasteryLine(win)
  Label(win,L('МАСТЕРСТВО КЛАССА — АВТО','CLASS MASTERY — AUTO'),20,362,720,25,'ZoFontGameBold')
  R.ui.masterySummary=Label(win,'',20,391,465,60,'ZoFontGameSmall')
  Label(win,L('Активные пассивки добавляются автоматически. Иконки можно перемещать.','Active passives are added automatically. Drag their icons to move them.'),20,452,720,20,'ZoFontGameSmall')
  RefreshMasteryLabel()
end
local function RegisterAutoMasteryEvents()
  local manager=SKILLS_DATA_MANAGER
  manager:RegisterCallback('FullSystemUpdated',MarkMasteryDirty)
  local function OnClassLineChanged(line)
    local skillType=line:GetIndices()
    if skillType==SKILL_TYPE_CLASS then MarkMasteryDirty() end
  end
  manager:RegisterCallback('SkillLineAdded',OnClassLineChanged)
  manager:RegisterCallback('SkillLineRankUpdated',OnClassLineChanged)
  manager:RegisterCallback('SkillProgressionUpdated',function(skill)
    if skill:GetSkillLineData():IsClassMastery() then MarkMasteryDirty() end
  end)
  EM:RegisterForEvent(ADDON..'MasteryPoints',EVENT_SKILL_POINTS_CHANGED,MarkMasteryDirty)
  EM:RegisterForEvent(ADDON..'MasteryArmory',EVENT_ARMORY_BUILD_RESTORE_RESPONSE,MarkMasteryDirty)
  EM:RegisterForEvent(ADDON..'MasteryActivated',EVENT_PLAYER_ACTIVATED,MarkMasteryDirty)
end

-- presentation-only layout, identical handlers and SavedVariables.
local function Config()
  local win=WM:CreateTopLevelWindow('RamaladniConfigV3')
  win:SetDimensions(775,936)
  win:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,R.sv.window.x,R.sv.window.y)
  win:SetClampedToScreen(true)
  win:SetMouseEnabled(true)
  win:SetMovable(true)
  win:SetDrawLayer(DL_OVERLAY)
  win:SetHidden(true)
  local backdrop=Background(nil,win)
  backdrop:SetCenterColor(.017,.021,.033,.93)
  backdrop:SetEdgeColor(.35,.29,.17,.38)
  local frame=WM:CreateControl(nil,win,CT_TEXTURE)
  frame:SetAnchorFill(win)
  frame:SetTexture(ADDON..'/textures/panel_frame.dds')
  frame:SetMouseEnabled(false)
  R.ui.window=win;R.ui.lines={}
  win:SetHandler('OnHide',function()
    -- Also covers closing settings via Escape / scene changes, not only X.
    MASTERY.SelfReport.Hide()
    HideResults()
    for _,line in pairs(R.ui.lines or {}) do
      if line.search and line.search.LoseFocus then line.search:LoseFocus() end
    end
  end)
  SCENE_MANAGER:RegisterTopLevel(win,false)

  local copyright=Label(win,'Copyright © 2026 Northknightwest (Ramaladni).',110,14,555,26,'$(MEDIUM_FONT)|16|soft-shadow-thin')
  copyright:SetColor(.83,.77,.59,1)
  copyright:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  local heading=Label(win,L('RAMALADNI — БАФФЫ И ДЕБАФФЫ v1.0.9 Stable','RAMALADNI BUFF & DEBUFF TRACKER v1.0.9 Stable'),80,48,615,36,'$(BOLD_FONT)|25|soft-shadow-thick')
  heading:SetColor(1,1,1,1)
  heading:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
  Button('RamaladniCloseV3',win,'X',723,15,30,30,function()
    HideResults()
    SCENE_MANAGER:HideTopLevel(win)
  end)

  Label(win,L('Поиск эффекта','Effect search'),139,98,415,23,'ZoFontGameSmall')
  Label(win,L('Иконка','Icon'),700,98,70,23,'ZoFontGameSmall')
  BuildLine(win,'buff',120)
  BuildLine(win,'debuff',240)
  BuildMasteryLine(win)
  MASTERY.SelfReport.Attach(win,Label,Button,Background,HideResults,function() return R.autoMastery end)
  Label(win,L('Зелёный = длительность ESO; красный = откат или особый игровой эффект.','Green shows effect duration. Red shows a cooldown or a special mechanic.'),22,473,728,22,'ZoFontGameSmall')
  Label(win,L('Названия и иконки — для игрока; служебные идентификаторы скрыты.','Only names and icons are shown. Internal IDs are hidden.'),22,493,728,22,'ZoFontGameSmall')
  Button('RamaladniTestV3',win,L('Тест: зелёный → красный','Test: green to red'),20,520,245,33,Test)
  Button('RamaladniRefreshV3',win,L('Обновить поиск','Refresh search'),278,520,210,33,function()
    Refill('buff');Refill('debuff');HideResults();Say(L('Поисковая база обновлена.','Search index refreshed.'))
  end)
  Button('RamaladniDeleteAllV4',win,L('Удалить баффы/дебаффы','Remove buffs/debuffs'),503,520,239,33,DeleteAllEffects)
  Label(win,L('Добавленные индикаторы (ЛКМ — перемещение):','Tracked indicators (left-click and drag to move)'),22,562,510,26,'ZoFontGameBold')
  R.ui.count=Label(win,'',22,591,285,20,'ZoFontGameSmall')
  local foodCheck=WM:CreateControlFromVirtual('RamaladniFoodCheck',win,'ZO_CheckButton')
  foodCheck:SetAnchor(TOPLEFT,win,TOPLEFT,555,559)
  ZO_CheckButton_SetCheckState(foodCheck,FOOD.IsEnabled())
  ZO_CheckButton_SetToggleFunction(foodCheck,function(_,checked) FOOD.SetEnabled(checked);Tick() end)
  Label(win,L('Еда и питьё','Food & Drink'),585,563,165,20,'ZoFontGameSmall')
  MASTERY.Synergies.Options(win,Label)
  Button('RamaladniResetPanels',win,L('Сброс панелей','Reset panels'),425,878,128,32,function() MASTERY.Panels.Reset() end)
  R.ui.rows={}
  for i=1,MAX do
    local y=615+(i-1)*20
    local icon=WM:CreateControl(nil,win,CT_TEXTURE)
    icon:SetAnchor(TOPLEFT,win,TOPLEFT,28,y)
    icon:SetDimensions(18,18)
    icon:SetHidden(true)
    icon:SetMouseEnabled(false)
    local label=Label(win,'',58,y,625,20,'ZoFontGameSmall')
    local del=Button('RamaladniRemoveV3_'..i,win,'X',693,y-2,54,23,function(button)
      if button.uid then DeleteEffect(button.uid) end
    end)
    del:SetHidden(true)
    R.ui.rows[i]={text=label,icon=icon,delete=del}
  end

  -- Footer: branding and outgoing links use ESO's opt-in browser confirmation.
  local function OpenExternal(url)
    RequestOpenUnsafeURL(url)
  end
  -- Three-zone footer: effect base LEFT, clickable MD emblem CENTER,
  -- Discord RIGHT. No external URL text is rendered in the interface.
  local effectBaseURL='https://md-eso.ru/topic/8229-active-buffs-and-debuffs/'
  Button('RamaladniBuffDebuffBaseLinkV104c',win,L('База эффектов','Buff/Debuff Base'),26,878,199,35,function()
    OpenExternal(effectBaseURL)
  end)

  local mdLogo=WM:CreateControl(nil,win,CT_TEXTURE)
  mdLogo:SetAnchor(TOP,win,TOP,0,850)
  mdLogo:SetDimensions(72,63)
  mdLogo:SetTexture(ADDON..'/textures/md_logo.dds')
  mdLogo:SetMouseEnabled(true)
  mdLogo:SetHandler('OnMouseUp',function(_,button)
    if button==MOUSE_BUTTON_INDEX_LEFT then OpenExternal('https://md-eso.ru/') end
  end)

  local discordIcon=WM:CreateControl(nil,win,CT_TEXTURE)
  discordIcon:SetAnchor(TOPLEFT,win,TOPLEFT,555,882)
  discordIcon:SetDimensions(27,27)
  discordIcon:SetTexture(ADDON..'/textures/discord_icon.dds')
  discordIcon:SetMouseEnabled(false)
  Button('RamaladniDiscordLinkV024',win,'Discord',589,878,164,35,function()
    OpenExternal('https://discord.gg/azr8QDYhyJ')
  end)

  local handle=WM:CreateControl(nil,win,CT_CONTROL)
  handle:SetDimensions(690,39)
  handle:SetAnchor(TOPLEFT,win,TOPLEFT,12,4)
  handle:SetMouseEnabled(true)
  handle:SetHandler('OnMouseDown',function(self,button)
    if button==MOUSE_BUTTON_INDEX_LEFT then self:GetParent():StartMoving() end
  end)
  handle:SetHandler('OnMouseUp',function(self,button)
    if button==MOUSE_BUTTON_INDEX_LEFT then
      local parent=self:GetParent()
      parent:StopMovingOrResizing()
      R.sv.window.x=math.floor(parent:GetLeft()+.5)
      R.sv.window.y=math.floor(parent:GetTop()+.5)
      HideResults()
    end
  end)
  RefreshList()
  -- Dedicated search-result surface, separate from the static settings panel.
  CreateSearchPopup()
end
local function ToggleConfig()
  local win=R.ui.window
  if not win then return end
  if win:IsHidden() then
    Refill('buff');Refill('debuff');RefreshList()
    SCENE_MANAGER:ShowTopLevel(win)
  else
    HideResults()
    SCENE_MANAGER:HideTopLevel(win)
  end
end
-- Public handlers called by Bindings.xml.  These affect presentation only.
-- The existing event pipeline, cooldowns, timers and SavedVariables are unchanged.
MASTERY.Keybinds = MASTERY.Keybinds or {}
local Keybinds = MASTERY.Keybinds
function Keybinds.ToggleSettings()
  if not R.ui.window then return end
  ToggleConfig()
end
function Keybinds.ToggleHud()
  if not R.sv then return end
  R.hudVisible=not R.hudVisible
  MASTERY.Warmask.Visible(R.hudVisible and R.hudSceneVisible)
  FOOD.SetVisible(R.hudVisible and R.hudSceneVisible)
  MASTERY.Synergies.SetVisible(R.hudVisible and R.hudSceneVisible)
  GROUPFRENZY.SetVisible(R.hudVisible and R.hudSceneVisible)
  for _,widget in pairs(R.widgets) do
    widget.win:SetHidden(not (R.hudVisible and R.hudSceneVisible))
  end
end

local function Inspect(kind)
  local tag=kind=='buff' and 'player' or 'reticleover'
  if kind=='debuff' and not DoesUnitExist(tag) then Say(L('Нет цели под прицелом.','No reticle target.'));return end
  local n=GetNumBuffs(tag)
  Say(L('Скан ','Scanning ')..tag..': '..n..L(' эффектов; печатаем первые 30',' effects. Showing the first 30.'))
  for i=1,math.min(n,30) do
    local name,start,finish,_,_,icon,_,_,_,_,id=GetUnitBuffInfo(tag,i)
    Say(string.format(L('%s осталось=%.1f','%s remaining=%.1f'),tostring(name),math.max(0,finish-Now())))
  end
end
local function InspectOffBalance()
  local tag='reticleover'
  local count=0
  for _ in pairs(R.index.byId) do count=count+1 end
  for _ in pairs(R.index.ownEffects) do count=count+1 end
  Say(string.format(L('Фильтров запрошено: %d, состояние: %s','Tracker filters: requested=%d status=%s'),count,R.filtersOK and 'OK' or 'CHECK'))
  local uid=next(R.index.off)
  Say(OB.Describe(uid and R.states[uid],Now()))
  if not DoesUnitExist(tag) then Say(L('Нет цели под прицелом.','No reticle target.'));return end
  local n=GetNumBuffs(tag)
  local found=0
  for i=1,n do
    local name,start,finish,_,_,_,_,effectType,_,_,id=GetUnitBuffInfo(tag,i)
    local normalized=NormalizeTitle(name)
    local localized=NormalizeTitle(GetAbilityName(45902))
    if id==OB.immunityId or OFF_BALANCE_SET[id] or normalized=='off balance' or
       normalized=='off-balance' or normalized=='потеря равновесия' or
       (localized~='' and localized==normalized) then
      found=found+1
      local remaining=type(finish)=='number' and (finish-Now()) or -1
      Say(string.format(L('Потеря равновесия: ID=%s имя=%s тип=%s начало=%s конец=%s осталось=%.1f с','Off Balance scan: id=%s name=%s type=%s start=%s end=%s left=%.1fs'),
        tostring(id),tostring(name),tostring(effectType),tostring(start),
        tostring(finish),remaining))
    end
  end
  if found==0 then Say(L('На цели нет подходящего эффекта.','No matching aura in the current target scan.')) end
end
local function HasEffectName(name)
  return type(name)=='string' and name:find('%S')
end
local function NormalizeEntries()
  local valid={}
  local usedUid={}
  local maxId=0
  for _,e in ipairs(R.sv.entries) do
    if type(e)=='table' and
       (e.kind=='buff' or e.kind=='debuff') and
       ValidId(e.abilityId) and #valid<MAX then
      -- One-time compatibility fix for the old default preset. Keep the
      -- existing entry UID/icon/position intact; confirmed builtins lose manual cooldown.
      if e.kind=='debuff' and e.abilityId==62988 and IsOffBalanceEntry(e) then
        e.abilityId=45902
      end
      local uid=ValidId(e.uid)
      if not uid or usedUid[uid] then uid=maxId+1 end
      while usedUid[uid] do uid=uid+1 end
      e.uid=uid
      usedUid[uid]=true
      e.abilityId=ValidId(e.abilityId)
      e.iconId=nil;e.iconPath=nil -- icons are automatic for regular effects
      if type(e.name)=='string' then
        e.name=e.name:gsub('%s*%[U52 ID %d+%]',''):gsub('%s*%[ID %d+%]','')
      end
      if not HasEffectName(e.name) or e.name:match('^ID%s+%d+$') then
        e.name=GetAbilityName(e.abilityId)
        if not e.name:find('%S') then
          e.name=L('Неизвестный эффект','Unknown effect')
        end
      end
      e.cooldown=tonumber(e.cooldown) or 0
      e.cooldown=math.max(0,math.min(e.cooldown,3600))
      if e.kind~='mastery' and IsKnownU52Effect(e.kind,e.abilityId) then
        -- U52 builtin: do not use a manually guessed cooldown. A special
        -- game-driven timer (Off Balance immunity) is handled separately.
        e.cooldown=0
      end
      e.x=tonumber(e.x) or 340
      e.y=tonumber(e.y) or 310
      maxId=math.max(maxId,e.uid)
      valid[#valid+1]=e
    end
  end
  R.sv.entries=valid
  R.sv.nextId=math.max(maxId+1,tonumber(R.sv.nextId) or 1)
end
-- Names shown in ESO Settings > Controls.  ESO adds the SI_BINDING_NAME_ prefix.
do
  local russian=MASTERY.Locale.language=='ru'
  ZO_CreateStringId('SI_BINDING_NAME_RAMALADNI_TOGGLE_SETTINGS',
    russian and 'Ramaladni: открыть / закрыть настройки' or 'Ramaladni: Toggle settings')
  ZO_CreateStringId('SI_BINDING_NAME_RAMALADNI_TOGGLE_HUD',
    russian and 'Ramaladni: показать / скрыть индикаторы' or 'Ramaladni: Show / hide HUD')
end
local function OnLoaded(_,name)
  if name~=ADDON then return end
  EM:UnregisterForEvent(ADDON..'Load',EVENT_ADD_ON_LOADED)
  R.sv=MASTERY.SelectCharacterProfile(MASTERY.LoadWorldAccount(DEFAULTS),DEFAULTS)
  if type(R.sv.entries)~='table' then R.sv.entries={} end
  if type(R.sv.window)~='table' then R.sv.window={x=240,y=120} end
  if type(R.sv.werewolfPositions)~='table' then R.sv.werewolfPositions={} end
  RetireManualMasteries()
  NormalizeEntries()
  RebuildTrackingIndex()
  R.selected={buff={},debuff={}}
  -- All command registrations happen during addon load. If class data is
  -- late, guard the invocation instead of registering again on activation.
  local classId=GetUnitClassId('player')
  local pending=classId==0
  local modules=MASTERY.modules
  local function ClassCommand(id,handler)
    if not pending then return handler end
    return function(input)
      if GetUnitClassId('player')==id then return handler(input) end
      Say(L('Команда недоступна для текущего класса.','Command unavailable for this class.'))
    end
  end
  SLASH_COMMANDS['/rmlead']=MASTERY.LeadDebugCommand
  if pending or classId==1 then SLASH_COMMANDS['/rmlandslide']=ClassCommand(1,modules.Dragonknight.DebugCommand) end
  if pending or classId==2 then SLASH_COMMANDS['/rmsorc']=ClassCommand(2,modules.Sorcerer.DebugCommand) end
  if pending or classId==3 then SLASH_COMMANDS['/rmnb']=ClassCommand(3,modules.Nightblade.DebugCommand) end
  if pending or classId==4 then SLASH_COMMANDS['/rmwarden']=ClassCommand(4,modules.Warden.DebugCommand) end
  if pending or classId==6 then
    local templar=ClassCommand(6,modules.Templar.DebugCommand)
    SLASH_COMMANDS['/rmtemplar']=templar
    SLASH_COMMANDS['/rmtemp']=templar
  end
  if pending or classId==117 then
    SLASH_COMMANDS['/rmarc']=ClassCommand(117,modules.Arcanist.DebugCommand)
    SLASH_COMMANDS['/rmrigor']=ClassCommand(117,modules.Arcanist.RigorDebug)
    SLASH_COMMANDS['/rmink']=ClassCommand(117,modules.Arcanist.InkDebug)
  end
  SLASH_COMMANDS['/ramaladni']=function(argument)
    if not R.ui.window then Say(L('Настройки доступны после входа в мир.','Settings are available after entering the world.'));return end
    local arg=(argument or ''):lower():match('^%s*(.-)%s*$')
    if arg=='' then ToggleConfig()
    elseif arg=='debug' then R.debug=not R.debug;R.debugWindow=Now();R.debugPrinted=0;R.debugSuppressed=0;Say(L('Режим диагностики: ','Debug mode: ')..(R.debug and L('ВКЛ','ON') or L('ВЫКЛ','OFF')))
    elseif arg=='inspect' then Inspect('debuff')
    elseif arg=='inspect self' then Inspect('buff')
    elseif arg=='embers' then
      local tag='reticleover'
      if not DoesUnitExist(tag) then Say(L('Нет цели под прицелом.','No reticle target.'));return end
      Say(L('Угли пожара: цель=','Wildfire Embers: target=')..GetUnitName(tag)..L(' отслеживается=',' tracked=')..tostring(R.index.reticleEntry~=nil))
      for i=1,GetNumBuffs(tag) do
        local name,_,finish,_,n,_,_,kind,_,_,id,_,own=GetUnitBuffInfo(tag,i)
        if R.index.reticleIds[id] or own then
          Say(string.format(L('%s ID=%s свой=%s тип=%s заряды=%s осталось=%.1f с','%s id=%s own=%s type=%s stacks=%s remaining=%.1fs'),
            name,tostring(id),tostring(own),tostring(kind),tostring(n),finish-Now()))
        end
      end
    elseif arg=='offbalance' then InspectOffBalance()
    elseif arg=='syn-test' then MASTERY.Panels.Toggle(Say)
    elseif arg=='syn-reset' then MASTERY.Panels.Reset()
    elseif arg=='syn-reset healer' or arg=='syn-reset raid' or arg=='syn-reset wolf' then MASTERY.Panels.Reset(arg:match('%S+$'))
    elseif arg=='syn' then MASTERY.Synergies.Diagnose(Say)
    elseif arg=='food' then FOOD.Debug()
    elseif arg=='fury' then
      WEREWOLF.DebugFury()
      local entry=R.autoWerewolf.rampage
      local w=entry and R.widgets[entry.uid]
      Say(L('Индикатор вспышки ярости: ','Rampage HUD: ')..tostring(w~=nil)..L(' текст=',' text=')..tostring(w and w.lastText)..L(' скрыто=',' hidden=')..tostring(w and w.win:IsHidden()))
    elseif arg=='test' then Test()
    else Say(L('Команды: /ramaladni, debug, inspect, inspect self, embers, offbalance, food, fury, syn, syn-test, syn-reset, test.','Commands: /ramaladni, debug, inspect, inspect self, embers, offbalance, food, fury, syn, syn-test, syn-reset, test.')) end
  end
  EM:RegisterForEvent(ADDON..'Ready',EVENT_PLAYER_ACTIVATED,function()
    EM:UnregisterForEvent(ADDON..'Ready',EVENT_PLAYER_ACTIVATED)
    FOOD.Init(R.sv)
    MASTERY.Warmask.Init(R.sv)
    MASTERY.Warmask.Visible(R.hudVisible and R.hudSceneVisible)
    GROUPFRENZY.Init(R.sv)
    MASTERY.Synergies.Init(R.sv)
    RegisterHudSceneCallbacks()
    for _,e in ipairs(R.sv.entries) do MakeWidget(e) end
    RegisterAutoMasteryEvents()
    SyncAutoMastery()
    WEREWOLF.Start()
    Config()
    R.effectEventsReady=true
    SyncEffectEvents()
    EM:RegisterForEvent(ADDON..'Target',EVENT_RETICLE_TARGET_CHANGED,OnTargetChange)
    EM:RegisterForEvent(ADDON..'Full',EVENT_EFFECTS_FULL_UPDATE,RestoreEffects)
    EM:RegisterForEvent(ADDON..'Restore',EVENT_PLAYER_ACTIVATED,RestoreEffects)
    EM:RegisterForEvent(ADDON..'Combat',EVENT_PLAYER_COMBAT_STATE,OnCombatStateChanged)
    R.combat=IsUnitInCombat('player')
    EM:RegisterForUpdate(ADDON..'Tick',200,Tick)
    Tick()
    -- Silent startup: user-facing messages are only shown for requested actions.
  end)
end
EM:RegisterForEvent(ADDON..'Load',EVENT_ADD_ON_LOADED,OnLoaded)
