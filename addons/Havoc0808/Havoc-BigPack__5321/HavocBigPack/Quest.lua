local HavocBigPack, HasCompletedQuest, type = HavocBigPack, HasCompletedQuest, type
-- Havoc BigPack: native quest information and an optional map filter.
local ADDON="HavocBigPack"
local EM,WM=EVENT_MANAGER,WINDOW_MANAGER
local cfg,button,caption,manager
local refresh
local function tr(de,en) return HavocBigPack.Locale.IsGerman() and de or en end
local function text(s) return type(s)=="string" and s~="" and zo_strformat("<<1>>",s) or "" end
local function updateButton()
    if caption then caption:SetText(cfg.questMarkers~=false and tr("Offene Quests: AN","Open quests: ON") or tr("Offene Quests: AUS","Open quests: OFF")) end
end
local function addDetails(pin)
    if not cfg or not pin or not pin.GetQuestIndex then return end
    if SCENE_MANAGER:IsCurrentSceneGamepad() then return end
    local q=pin:GetQuestIndex()
    if not q or not IsValidQuestIndex(q) then return end
    local tip=ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
    if not tip or not tip.AddLine then return end
    local _,background,step=GetJournalQuestInfo(q)
    local zone,objective=GetJournalQuestLocationInfo(q)
    if text(zone)~="" then tip:AddLine(tr("Gebiet: ","Zone: ")..text(zone),"",.94,.76,.39) end
    if text(objective)~="" then tip:AddLine(tr("Ort: ","Location: ")..text(objective),"",.94,.76,.39) end
    local _,s,c=pin:GetQuestData()
    local condition
    if s and s>0 and c and c>0 then condition=GetJournalQuestConditionInfo(q,s,c,false) end
    local goal=text(condition)
    if goal=="" then goal=text(step) end
    if goal~="" then tip:AddLine(tr("Aufgabe: ","Objective: ")..goal,"",.94,.90,.80) end
    if text(background)~="" and text(background)~=goal then tip:AddLine(text(background),"",.78,.74,.65) end
end
local function questLibrary()
    local lib=LibQuestData
    if lib and lib.get_quest_list and lib.get_quest_data and lib.quest_map_pin_index and lib.quest_data_index then return lib end
end

local PIN="HavocBigPackQuestOffer"
local ICON_STORY="EsoUI/Art/Compass/zoneStoryQuest_available_icon.dds"
local ICON_SIDE="EsoUI/Art/Compass/quest_available_icon.dds"
local ICON_REPEAT="EsoUI/Art/Compass/repeatableQuest_available_icon.dds"
local function mapKey()
    local t=GetMapTileTexture(1)
    if type(t)=="string" then return t:lower():gsub("\\","/"):gsub("^.*/maps/",""):gsub("%.dds$","") end
end
local function availableOffer(id)
    -- Other known quest prerequisites are checked by LibQuestData:get_quest_list().
    if id==4998 then return HasCompletedQuest(4847) end
    if id==5000 then return HasCompletedQuest(4998) end
    return true
end
local function layoutOffers(pm)
    local lib=questLibrary();if not cfg.questMarkers or not lib or not ZO_WorldMap_IsWorldMapShowing() then return end
    local key=mapKey()
    local ok,rows=pcall(lib.get_quest_list,lib,key)
    if not key or not ok or type(rows)~="table" then return end
    local idx,metaIdx=lib.quest_map_pin_index,lib.quest_data_index
    local seen={}
    for _,r in pairs(rows) do
        local x,y,id=r[idx.local_x],r[idx.local_y],r[idx.quest_id]
        if type(id)=="number" and id>0 and type(x)=="number" and type(y)=="number" and x>0 and x<1 and y>0 and y<1 and not HasQuest(id) and not HasCompletedQuest(id) and availableOffer(id) then
            local unique=string.format("%d:%.5f:%.5f",id,x,y)
            if not seen[unique] then
                seen[unique]=true
                local meta=lib:get_quest_data(id) or {}
                local story=GetQuestType(id)==QUEST_TYPE_MAIN_STORY or meta[metaIdx.quest_type]==QUEST_TYPE_MAIN_STORY or meta[metaIdx.quest_display_type]==ZONE_DISPLAY_TYPE_ZONE_STORY
                local repeatable=(GetQuestRepeatableType(id) or 0)>QUEST_REPEAT_NOT_REPEATABLE
                local kind=story and "story" or repeatable and "repeat" or "side"
                local icon=story and ICON_STORY or repeatable and ICON_REPEAT or ICON_SIDE
                local name=text(GetQuestName(id))
                if name~="" then
                    local giver
                    if lib.get_quest_giver and idx.quest_giver then local good,value=pcall(lib.get_quest_giver,lib,r[idx.quest_giver],HavocBigPack.Locale.IsGerman() and "de" or "en");if good then giver=value end end
                    pm:CreatePin(_G[PIN],{id=id,name=name,giver=giver,kind=kind,icon=icon},x,y)
                end
            end
        end
    end
end
local function setupOffers()

    manager:AddCustomPin(PIN,layoutOffers,nil,{level=120,size=24,texture=function(pin)
        local _,tag=pin:GetPinTypeAndTag();return tag.icon
    end},{
        tooltip=ZO_MAP_TOOLTIP_MODE.INFORMATION,categoryId=ZO_MapPin.PIN_ORDERS.QUESTS+1,
        entryName=function(pin)local _,tag=pin:GetPinTypeAndTag();return tag.name end,
        hasTooltip=function()return not SCENE_MANAGER:IsCurrentSceneGamepad()end,
        creator=function(pin)
            local _,tag=pin:GetPinTypeAndTag()
            local tip=ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
            if not tip or not tip.AddLine then return end
            tip:AddLine(tag.name,"",.94,.76,.39)
            local category=tag.kind=="story" and tr("Haupt-/Gebietsgeschichte","Main / zone story") or tag.kind=="repeat" and tr("Wiederholbare Quest","Repeatable quest") or tr("Nebenquest","Side quest")
            tip:AddLine(category,"",.94,.9,.8)
            local zoneId=GetQuestZoneId(tag.id)
            if zoneId and zoneId>0 then
                local zone=text(GetZoneNameById(zoneId))
                if zone~="" then tip:AddLine(tr("Gebiet: ","Zone: ")..zone,"",.94,.76,.39) end
            end
            if text(tag.giver)~="" then tip:AddLine(tr("Questgeber: ","Quest giver: ")..text(tag.giver),"",.94,.90,.80) end
            tip:AddLine(tr("Noch nicht angenommen. Unbekannte Voraussetzungen sind moeglich.","Not accepted. Unknown requirements may apply."),"",.75,.72,.65)
        end
    })
    local queued=false
    local function queue()
        if queued then return end
        queued=true
        zo_callLater(function()queued=false;if ZO_WorldMap_IsWorldMapShowing() then manager:RefreshCustomPins(_G[PIN]) end end,120)
    end
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged",queue)
    if WORLD_MAP_SCENE then WORLD_MAP_SCENE:RegisterCallback("StateChange",function(_,state)if state==SCENE_SHOWN then queue() end end) end
    EM:RegisterForEvent(ADDON.."QuestOffer",EVENT_QUEST_ADDED,queue)
    EM:RegisterForEvent(ADDON.."QuestOffer",EVENT_QUEST_REMOVED,queue)
    EM:RegisterForEvent(ADDON.."QuestOffer",EVENT_QUEST_COMPLETE,queue)
    manager:SetCustomPinEnabled(_G[PIN],cfg.questMarkers~=false)
end

refresh=function()
    updateButton()
    if manager and _G[PIN] then
        manager:SetCustomPinEnabled(_G[PIN],cfg.questMarkers~=false)
        manager:RefreshCustomPins(_G[PIN])
    end
end
local function initialize()
    if manager or not ZO_WorldMap_GetPinManager then return end
    manager=ZO_WorldMap_GetPinManager()
    if not manager then return end
    setupOffers()
    local seen={}
    for pinType,entry in pairs(ZO_MapPin.TOOLTIP_CREATORS or {}) do
        if ZO_MapPin.QUEST_PIN_TYPES[pinType] and entry.creator and not seen[entry] then
            seen[entry]=true
            ZO_PostHook(entry,"creator",addDetails)
        end
    end
    button=WM:CreateControl(ADDON.."QuestToggle",ZO_WorldMap,CT_BUTTON)
    button:SetDimensions(184,28);button:SetAnchor(TOPLEFT,ZO_WorldMap,TOPLEFT,12,8)
    button:SetDrawTier(DT_HIGH);button:SetDrawLayer(DL_OVERLAY);button:SetMouseEnabled(true)
    local bg=WM:CreateControl(nil,button,CT_BACKDROP);bg:SetAnchorFill(button);bg:SetCenterColor(.14,.025,.035,.97);bg:SetEdgeTexture("",1,1,1,0);bg:SetEdgeColor(.94,.76,.39,1)
    caption=WM:CreateControl(nil,button,CT_LABEL);caption:SetAnchorFill(button);caption:SetFont("ZoFontGameBold");caption:SetColor(.94,.76,.39,1);caption:SetHorizontalAlignment(TEXT_ALIGN_CENTER);caption:SetVerticalAlignment(TEXT_ALIGN_CENTER);caption:SetMouseEnabled(false)
    button:SetHandler("OnClicked",function() if not questLibrary() then d(tr("Offene Questmarker benoetigen optional LibQuestData.","Unaccepted quest markers require optional LibQuestData."));return end;cfg.questMarkers=cfg.questMarkers==false;refresh() end)
    updateButton()
    if cfg.questMarkers==false then refresh() end
end
local function loaded(_,name)
    if name~=ADDON then return end
    EM:UnregisterForEvent(ADDON.."Quest",EVENT_ADD_ON_LOADED)
    cfg=HavocBigPack.NewWorldSavedVars("HavocBigPackSettings",1,"Map",{questMarkers=true,questFocusOnly=true})
    SLASH_COMMANDS["/havocbigpackquest"]=function(arg)
        if arg=="focus" then cfg.questFocusOnly=not cfg.questFocusOnly
        elseif arg=="an" then cfg.questMarkers=true;refresh()
        elseif arg=="aus" then cfg.questMarkers=false;refresh()
        else cfg.questMarkers=cfg.questMarkers==false;refresh() end
    end
    EM:RegisterForEvent(ADDON.."Quest",EVENT_PLAYER_ACTIVATED,initialize)
end
EM:RegisterForEvent(ADDON.."Quest",EVENT_ADD_ON_LOADED,loaded)
