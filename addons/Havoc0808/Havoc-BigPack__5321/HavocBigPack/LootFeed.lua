local HavocBigPack, BAG_VIRTUAL, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, ipairs, math, table, tonumber = HavocBigPack, BAG_VIRTUAL, MOUSE_BUTTON_INDEX_LEFT, TOPLEFT, ipairs, math, table, tonumber
local tostring, type, unpack = tostring, type, unpack
-- Havoc BigPack: local, event-driven loot and experience feed.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,root,grip,drag,rows
local entries={}
local W,H,N=330,48,8
local gold={.94,.76,.39,1}
local xpIcon="EsoUI/Art/Icons/Icon_Experience.dds"
local defaults={enabled=true,items=true,playerXP=true,skillXP=false,companionXP=true,currency=true,scale=100,duration=7}
local function tr(de,en)return HavocBigPack.Locale.IsGerman() and de or en end
local function rect(c,p,x,y,w,h)c:ClearAnchors();if p==GuiRoot then HavocBigPack.StableUI.Anchor(c,TOPLEFT,p,TOPLEFT,x,y) else c:SetAnchor(TOPLEFT,p,TOPLEFT,x,y) end;c:SetDimensions(w,h)end
local function box(p,x,y,w,h,color,edge)
    local c=WM:CreateControl(nil,p,CT_BACKDROP);rect(c,p,x,y,w,h);c:SetEdgeTexture("",1,1,1,0);c:SetCenterColor(unpack(color));c:SetEdgeColor(unpack(edge or gold));c:SetMouseEnabled(false);return c
end
local function label(p,x,y,w,h,font,color,align)
    local c=WM:CreateControl(nil,p,CT_LABEL);rect(c,p,x,y,w,h);c:SetFont(font);c:SetColor(unpack(color or gold));c:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT);c:SetVerticalAlignment(TEXT_ALIGN_CENTER);c:SetMouseEnabled(false);return c
end
local function texture(p,x,y,w,h)
    local c=WM:CreateControl(nil,p,CT_TEXTURE);rect(c,p,x,y,w,h);c:SetMouseEnabled(false);return c
end
local function position()
    if not root then return end
    local sc=math.max(.6,math.min(2.5,(tonumber(cfg.scale) or 100)/100))
    local sw,sh=HavocBigPack.StableUI.Width(),HavocBigPack.StableUI.Height()
    cfg.x=math.max(0,math.min(cfg.x or sw-W*sc-45,math.max(0,sw-W*sc)))
    cfg.y=math.max(26,math.min(cfg.y or sh*.36,math.max(26,sh-(H+3)*N*sc)))
    root:ClearAnchors();HavocBigPack.StableUI.Anchor(root,TOPLEFT,GuiRoot,TOPLEFT,cfg.x,cfg.y);HavocBigPack.StableUI.SetScale(root,sc)
end
local function stop()drag=nil;if grip then grip:SetHandler("OnUpdate",nil)end end
local function push(key,title,icon,n,detail,color,suffix,filter)
    if not cfg or not cfg.enabled or (filter and not cfg[filter]) or not n or n==0 then return end
    local now=GetFrameTimeMilliseconds()
    for i,e in ipairs(entries) do
        if e.key==key and now-e.updated<1600 then
            n=n+e.amount;table.remove(entries,i);break
        end
    end
    table.insert(entries,1,{key=key,title=title,icon=icon or xpIcon,amount=n,detail=detail or "",color=color or gold,suffix=suffix or "",updated=now,filter=filter})
    while #entries>N do table.remove(entries) end
end
local function render()
    if not root then return end
    local now=GetFrameTimeMilliseconds()
    local editing=cfg.enabled and HavocBigPack.Locale.CanEditHUD() and SCENE_MANAGER:IsShowing("hudui") and not IsInGamepadPreferredMode()
    local hud=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui") or SCENE_MANAGER:IsShowing("loot")
    for i=#entries,1,-1 do
        if now-entries[i].updated>(cfg.duration or 7)*1000 or (entries[i].filter and not cfg[entries[i].filter]) then table.remove(entries,i) end
    end
    if not editing and drag then stop() end
    root:SetHidden(not (cfg.enabled and hud and (#entries>0 or editing)))
    grip:SetHidden(not editing);grip:SetMouseEnabled(editing and true or false)
    local preview=editing and #entries==0
    for i,r in ipairs(rows) do
        local e=entries[i]
        if preview and i==1 then e={title=tr("Beute - Vorschau","Loot - preview"),icon="EsoUI/Art/HUD/lootHistory_icon_craftBag.dds",amount=3,detail=tr("Handwerksbeutel | Bestand: 125","Craft bag | Total: 125"),color=gold,suffix=""} end
        if preview and i==2 then e={title=tr("Charakter-Erfahrung","Character XP"),icon=xpIcon,amount=800,detail="",color=gold,suffix=" XP"} end
        r.frame:SetHidden(not e)
        if e then
            r.icon:SetTexture(e.icon);r.title:SetText(e.title);r.title:SetColor(unpack(e.color));r.amount:SetText((e.amount>0 and "+" or "")..tostring(e.amount)..e.suffix);r.detail:SetText(e.detail)
        end
    end
end
local function inventory(_,bag,slot,isNew,_,_,delta)
    if not cfg.enabled or not cfg.items or not isNew or type(delta)~="number" or delta<=0 or (bag~=BAG_BACKPACK and bag~=BAG_VIRTUAL) then return end
    local link=GetItemLink(bag,slot);if not link or link=="" then return end
    local backpack,_,craft=GetItemLinkStacks(link)
    local dest=bag==BAG_VIRTUAL and tr("Handwerksbeutel","Craft bag") or tr("Inventar","Backpack")
    local count=bag==BAG_VIRTUAL and craft or backpack
    local quality=GetItemQualityColor(GetItemLinkDisplayQuality(link))
    local r,g,b=quality:UnpackRGB()
    push("item:"..link..":"..tostring(bag),zo_strformat("<<C:1>>",GetItemLinkName(link)),GetItemLinkIcon(link),delta,dest.."  |  "..tr("Bestand: ","Total: ")..tostring(count or 0),{r,g,b,1},"","items")
end
local function experience(_,reason,level,old,new)
    local delta=(new or 0)-(old or 0)
    if delta>0 then push("xp",tr("Charakter-Erfahrung","Character experience"),xpIcon,delta,"",gold," XP","playerXP") end
end
local function skillExperience(_,skillType,line,reason,rank,old,new)
    if not cfg.skillXP or skillType==SKILL_TYPE_RACIAL then return end
    local delta=(new or 0)-(old or 0)
    if delta<=0 then return end
    local data=SKILLS_DATA_MANAGER:GetSkillLineDataByIndices(skillType,line)
    if not data or not data:IsActive() or not data:IsDiscovered() then return end
    local function usable(icon)
        if type(icon)~="string" or icon=="" then return false end
        local low=icon:lower()
        return not(low:find("missing",1,true) or low:find("unknown",1,true) or low:find("placeholder",1,true) or low:find("question",1,true))
    end
    local icon=data:GetAnnounceIcon()
    if not usable(icon) and skillType==SKILL_TYPE_CLASS and data.GetClassId then
        local classId=data:GetClassId();if classId and classId>0 then icon=ZO_GetClassIcon(classId) end
    end
    if not usable(icon) then
        icon=data:GetDetailedIcon()
    end
    if not usable(icon) and (skillType==SKILL_TYPE_ARMOR or skillType==SKILL_TYPE_WEAPON) then
        local typeData=SKILLS_DATA_MANAGER:GetSkillTypeData(skillType)
        if typeData then icon=typeData:GetAnnounceIcon() end
    end
    if not usable(icon) then return end
    push("skill:"..skillType..":"..line,zo_strformat("<<C:1>>",data:GetName()),icon,delta,tr("Fertigkeitslinie","Skill line"),gold," XP","skillXP")
end
local function companionExperience(_,id,level,old,new)
    local delta=(new or 0)-(old or 0)
    if delta>0 then push("companion:"..id,zo_strformat("<<C:1>>",GetCompanionName(id)),GetCollectibleIcon(GetCompanionCollectibleId(id)),delta,tr("Begleiter-Erfahrung","Companion experience"),gold," XP","companionXP")end
end
local function currency(_,kind,location,new,old,reason)
    if (location~=CURRENCY_LOCATION_CHARACTER and location~=CURRENCY_LOCATION_ACCOUNT) or reason==CURRENCY_CHANGE_REASON_PLAYER_INIT or new<=old then return end
    push("cur:"..kind,GetCurrencyName(kind,false,false),GetCurrencyLootKeyboardIcon(kind),new-old,tr("Bestand: ","Total: ")..new,gold,"","currency")
end
local function questTool(_,index,quest,delta,icon,id,name)
    if delta>0 then push("quest:"..id,name,icon,delta,tr("Questgegenstand","Quest item"),gold,"","items")end
end
local function installNativeFilter()
    local history=LOOT_HISTORY_KEYBOARD
    if not history then return end
    -- Suppress only the original rows which this feed replaces; unrelated native notices remain.
    for _,method in ipairs({"OnNewItemReceived","OnExperienceGainUpdate","OnSkillExperienceUpdated","OnCompanionExperienceGainUpdate","OnCurrencyUpdate"}) do
        if history[method] then ZO_PreHook(history,method,function() return cfg.enabled and not IsInGamepadPreferredMode() end) end
    end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Loot",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Loot",defaults)
    if not cfg.simpleFeedV1 then cfg.skillXP=false;cfg.simpleFeedV1=true end
    root=HavocBigPack.StableUI.Create(WM,ADDON.."LootFeed");root:SetDimensions(W,(H+3)*N);root:SetDrawLayer(DL_OVERLAY);root:SetMouseEnabled(false);root:SetHidden(true)
    rows={}
    for i=1,N do
        local frame=box(root,0,(i-1)*(H+3),W,H,{.13,.025,.035,.76},{.68,.46,.24,.8})
        local icon=texture(frame,4,4,H-8,H-8)
        local title=label(frame,H,2,W-H-96,24,"ZoFontGameBold",gold)
        local detail=label(frame,H,24,W-H-5,21,"ZoFontGameSmall",{.92,.86,.75,1})
        local amount=label(frame,W-101,2,95,24,"ZoFontGameBold",gold,TEXT_ALIGN_RIGHT)
        title:SetMaxLineCount(1)
        rows[i]={frame=frame,icon=icon,title=title,detail=detail,amount=amount}
    end
    grip=box(root,0,-24,W,22,{.14,.026,.032,.97})
    local tip=label(grip,0,0,W,22,"ZoFontGameSmall",gold,TEXT_ALIGN_CENTER)
    tip:SetText(tr("Beuteanzeige - Ziehen / Mausrad","Loot feed - Drag / Mouse wheel"))
    grip:SetHandler("OnMouseDown",function(_,key)
        if key~=MOUSE_BUTTON_INDEX_LEFT then return end
        local x,y=HavocBigPack.StableUI.Mouse();drag={dx=x-HavocBigPack.StableUI.Left(root),dy=y-HavocBigPack.StableUI.Top(root)}
        grip:SetHandler("OnUpdate",function()if drag and not IsInGamepadPreferredMode() then local mx,my=HavocBigPack.StableUI.Mouse();cfg.x=mx-drag.dx;cfg.y=my-drag.dy;position()end end)
    end)
    grip:SetHandler("OnMouseUp",function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stop()end end)
    grip:SetHandler("OnMouseWheel",function(_,delta)cfg.scale=math.max(60,math.min(250,cfg.scale+(delta>0 and 5 or -5)));position()end)
    EM:RegisterForEvent(ADDON.."LootDrag",EVENT_GLOBAL_MOUSE_UP,function(_,key)if key==MOUSE_BUTTON_INDEX_LEFT then stop()end end)
    -- Separate registrations implement OR between the two bags; filters within each registration are ANDed.
    for _,bag in ipairs({BAG_BACKPACK,BAG_VIRTUAL}) do
        local ns=ADDON.."LootItem"..bag
        EM:RegisterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,inventory)
        EM:AddFilterForEvent(ns,EVENT_INVENTORY_SINGLE_SLOT_UPDATE,REGISTER_FILTER_BAG_ID,bag,REGISTER_FILTER_IS_NEW_ITEM,true)
    end
    EM:RegisterForEvent(ADDON.."LootXp",EVENT_EXPERIENCE_GAIN,experience)
    EM:RegisterForEvent(ADDON.."LootSkill",EVENT_SKILL_XP_UPDATE,skillExperience)
    EM:RegisterForEvent(ADDON.."LootCompanion",EVENT_COMPANION_EXPERIENCE_GAIN,companionExperience)
    EM:RegisterForEvent(ADDON.."LootCurrency",EVENT_CURRENCY_UPDATE,currency)
    EM:RegisterForEvent(ADDON.."LootQuest",EVENT_QUEST_TOOL_UPDATED,questTool)
    EM:RegisterForUpdate(ADDON.."LootRender",120,render)
    SLASH_COMMANDS["/havocbigpackbeute"]=function(arg)
        local key,val=arg:match("^(%S+)%s+(%S+)$")
        if key and defaults[key]~=nil and type(defaults[key])=="boolean" then cfg[key]=val=="an"
        elseif arg=="an" then cfg.enabled=true
        elseif arg=="aus" then cfg.enabled=false;entries={}
        elseif arg=="reset" then cfg.x=nil;cfg.y=nil;cfg.scale=100;position()
        elseif tonumber(arg) then cfg.scale=math.max(60,math.min(250,tonumber(arg)));position()
        elseif key=="duration" and tonumber(val) then cfg.duration=math.max(2,math.min(15,tonumber(val))) end
        render()
    end
    position();installNativeFilter()
end
EM:RegisterForEvent(ADDON.."Loot",EVENT_ADD_ON_LOADED,loaded)
