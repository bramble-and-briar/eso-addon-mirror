-- Eclipse: independent, non-modal scene overlays and actual quest progress.
local X=XBN
local function set(c,v)
    v=tostring(v or "")
    if c.lastText~=v then c:SetText(v);c.lastText=v end
end
local function shown(c,v) c:SetHidden(not v) end
local function read(fn,...)
    if type(fn)~="function" then return nil end
    local ok,a,b,c,d,e,f,g=pcall(fn,...)
    if ok then return a,b,c,d,e,f,g end
end
local function clean(s)
    return tostring(s or ""):gsub("|[cC]%x%x%x%x%x%x",""):gsub("|[rR]",""):gsub("|[tT][^|]*|[tT]","")
end
local function visible(id,valid)
    local f=X.frames[id]
    if not f then return false end
    local show=X.db.hud and X.db.theme~="ESO" and X.FrameAllowed(id) and valid
    shown(f.root,show);return show
end
-- UTF-8-aware word wrapping. Native dialog always retains the full original text.
local function chars(s) local _,n=s:gsub("[\128-\191]","");return #s-n end
local function chunks(s,limit)
    local out,line={}, ""
    for paragraph in (s.."\n"):gmatch("(.-)\n") do
        for word in paragraph:gmatch("%S+") do
            if line~="" and chars(line)+chars(word)+1>limit then out[#out+1]=line;line="" end
            if chars(word)>limit then
                for c in word:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
                    if chars(line)>=limit then out[#out+1]=line;line="" end
                    line=line..c
                end
            else line=line=="" and word or line.." "..word end
        end
        if line~="" then out[#out+1]=line;line="" end
    end
    return out
end
local function oneLine(s,limit)
    local a=chunks(clean(s),limit)
    return (a[1] or "")..(#a>1 and "…" or "")
end
function X.CreateScenes(label,texture,rect,anch)
    local f=X.frames.dialog
    f.kicker=label(f.root,20,45,780,27,22);f.kicker:SetColor(.38,.93,.84,1)
    f.body=label(f.root,20,77,780,130,25)
    f.body:SetVerticalAlignment(TEXT_ALIGN_TOP or 0)
    f.footer=label(f.root,20,211,780,32,21);f.footer:SetColor(1,.85,.58,1)
    local m=X.frames.sceneinfo
    m.title:SetDimensions(670,33)
    m.build=label(m.root,16,42,225,34,22)
    m.bag=label(m.root,249,42,201,34,22)
    m.money=label(m.root,460,42,224,34,22);m.money:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    local n=X.frames.notice
    n.body=label(n.root,18,42,504,39,26)
    local q=X.frames.quest
    q.body:SetHidden(true)
    q.rows={}
    for i=1,3 do
        local y=42+(i-1)*76
        local accent=rect(q.root,14,y+3,4,65,.27,.85,.75,1)
        local title=label(q.root,25,y,377,27,24)
        local step=label(q.root,25,y+27,377,25,20)
        local progress=label(q.root,25,y+51,377,22,18)
        progress:SetColor(.52,.94,.85,1)
        q.rows[i]={title=title,step=step,progress=progress,accent=accent}
    end
    q.detailName=label(q.root,18,42,384,31,25)
    q.detailStep=label(q.root,18,76,384,47,21)
    q.detailRows={}
    for i=1,3 do
        local y=127+(i-1)*44
        local d=label(q.root,18,y,384,22,18)
        local value=label(q.root,18,y+22,384,21,18)
        value:SetColor(.52,.94,.85,1)
        q.detailRows[i]={name=d,value=value}
    end
    q.detailFooter=label(q.root,18,254,384,21,17)
end

-- Journal conditions are per-objective; alternative and hidden steps are never
-- added into a misleading overall quest completion percentage.
function X.QuestRows()
    local rows={}
    if not GetJournalQuestInfo then return rows,0 end
    for i=1,MAX_JOURNAL_QUESTS or 25 do
        if read(IsValidQuestIndex,i)~=false then
            local name,_,step,_,override,completed,tracked=read(GetJournalQuestInfo,i)
            if (tracked or not X.db.questTrackedOnly) and name and name~="" then
                rows[#rows+1]={name=clean(name),step=clean(override and override~="" and override or step),complete=completed,counters={},index=i,assisted=TRACK_TYPE_QUEST~=nil and read(GetTrackedIsAssisted,TRACK_TYPE_QUEST,i,0)==true}
            end
        end
    end
    table.sort(rows,function(a,b) if a.assisted~=b.assisted then return a.assisted==true end;return a.index<b.index end)
    local count=#rows
    if X.db.questMode=="Details" then
        X.questFocus=X.Clamp(X.questFocus or 1,1,math.max(1,count))
        local selected=rows[X.questFocus];rows=selected and {selected} or {}
    else
        while #rows>X.Clamp(X.db.questLimit,1,3) do table.remove(rows) end
    end
    -- Query conditions only for displayed quests.
    for _,row in ipairs(rows) do
        if X.db.questCounters and not row.complete and GetJournalQuestStepInfo and GetJournalQuestConditionInfo then
            local steps=tonumber(read(GetJournalQuestNumSteps,row.index)) or 1
            for step=1,math.min(steps,12)do
                local _,visibility,_,_,n=read(GetJournalQuestStepInfo,row.index,step)
                if QUEST_STEP_VISIBILITY_HIDDEN==nil or visibility~=QUEST_STEP_VISIBILITY_HIDDEN then
                    for c=1,math.min(tonumber(n) or 0,24) do
                        local desc,cur,max,fail,done,_,isVisible=read(GetJournalQuestConditionInfo,row.index,step,c,true)
                        if isVisible and not fail and desc and desc~="" and tonumber(max) and max>0 and tonumber(cur) then
                            if #row.counters<48 then row.counters[#row.counters+1]={text=clean(desc),current=cur,max=max,complete=done,step=step,condition=c}end
                        end
                    end
                end
            end
        end
    end
    return rows,count
end
function X.QuestFocus(delta)
    X.db.questMode="Details"
    X.questFocus=(X.questFocus or 1)+(tonumber(delta) or 1);X.db.questDetailPage=1
    X.UpdateQuestTracker(X.HudShowing(),X.db.preview and not X.HudShowing())
end
local function counterText(v)
    return X.Number(v.current).."/"..X.Number(v.max).." ("..math.floor(X.Clamp(v.current/v.max,0,1)*100+.5).."%)"
end
function X.QuestDetailStep(delta)
    X.db.questMode="Details"
    local rows=X.QuestRows();local row=rows[1]
    X.db.questDetailPage=math.floor(X.Clamp((X.db.questDetailPage or 1)+delta,1,math.max(1,math.ceil(#(row and row.counters or {})/3))))
    X.UpdateQuestTracker(X.HudShowing(),false)
end
function X.UpdateQuestTracker(hud,preview)
    local f=X.frames.quest
    if not f or not f.rows then return end
    local rows,count=X.QuestRows()
    local detail=X.db.questMode=="Details"
    X.ResizeFrame("quest",X.db.compactLists and not preview and not detail and (48+76*math.max(1,#rows)) or f.h)
    local active=visible("quest",(hud and #rows>0 and not (X.db.combatFocus and X.InCombat())) or preview)
    if not active then return end
    set(f.title,"Quests · "..#rows.."/"..count..(X.db.questTrackedOnly and " verfolgt" or " aktiv"))
    local focus=detail and rows[1]
    shown(f.detailName,focus~=nil and focus~=false);shown(f.detailStep,focus~=nil and focus~=false);shown(f.detailFooter,focus~=nil and focus~=false)
    for i,c in ipairs(f.detailRows) do
        local page=focus and math.floor(X.Clamp(X.db.questDetailPage,1,math.max(1,math.ceil(#focus.counters/3)))) or 1
        local v=focus and focus.counters[(page-1)*3+i]
        shown(c.name,v~=nil and v~=false);shown(c.value,v~=nil and v~=false)
        if v then set(c.name,oneLine(v.text,37));set(c.value,(v.complete and "✓  " or "")..counterText(v)) end
    end
    if focus then
        set(f.title,"Quest-Details · "..X.questFocus.."/"..count)
        set(f.detailName,oneLine(focus.name,28));set(f.detailStep,focus.complete and "Abgabebereit" or focus.step)
        local pages=math.max(1,math.ceil(#focus.counters/3));local page=math.floor(X.Clamp(X.db.questDetailPage,1,pages));X.db.questDetailPage=page
        set(f.detailFooter,#focus.counters>0 and ("Ziele · Seite "..page.."/"..pages.." · "..#focus.counters) or "")
    end
    for i,c in ipairs(f.rows) do
        local row=not detail and rows[i] or nil
        shown(c.title,row~=nil);shown(c.step,row~=nil);shown(c.progress,row~=nil);shown(c.accent,row~=nil)
        if row then
            set(c.title,(row.complete and "✓  " or row.assisted and "★  " or "◆  ")..oneLine(row.name,29))
            set(c.step,oneLine(row.step,37))
            local v=row.counters[1]
            local progress=""
            if v then
                progress=counterText(v).." · "..oneLine(v.text,19)
                if #row.counters>1 then progress=progress.." +"..(#row.counters-1) end
            end
            set(c.progress,row.complete and "Abgabebereit" or progress)
            c.title:SetColor(row.complete and .48 or 1,row.complete and 1 or .88,row.complete and .68 or .64,1)
        end
    end
end

local function interaction()
    local kind=read(GetInteractionType)
    if read(IsInteracting)==false then return nil end
    if kind~=nil and ((INTERACTION_CONVERSATION~=nil and kind==INTERACTION_CONVERSATION) or (INTERACTION_QUEST~=nil and kind==INTERACTION_QUEST)) then return kind end
end
-- A native conversation remains in ESO's own scene, with its own dialogue
-- list, text, keybinds, quest rewards, and voice lifecycle. Only transform
-- the verified native panel; never create a second quest window or change
-- interaction state/camera as part of this visual enhancement.
local function nativeCall(c,key,...)
    if not c then return nil end
    return read(c[key],c,...)
end
local function closeEnough(a,b)
    return type(a)=="number" and type(b)=="number" and math.abs(a-b)<.005
end
local function nativeDialogPanel()
    local scene=nativeCall(SCENE_MANAGER,"GetCurrentScene")
    local name=nativeCall(scene,"GetName")
    if type(name)~="string" then return end
    name=name:lower()
    local gamepad=name=="gamepad_interact" or name=="gamepadinteract" or name=="interactgamepad"
    if not gamepad and name~="interact" then return end
    local root
    if gamepad then root=_G.ZO_InteractWindow_Gamepad or (GAMEPAD_INTERACTION and GAMEPAD_INTERACTION.control) else root=_G.ZO_InteractWindow end
    if not root or nativeCall(root,"IsHidden")~=false then return end
    local panel=nativeCall(root,"GetNamedChild","Container")
    if not panel or nativeCall(panel,"GetParent")~=root or nativeCall(panel,"IsHidden")~=false then return end
    return panel,root
end
function X.RestoreQuestWindow()
    local old=X.nativeQuestWindow
    if not old then return end
    -- Do not overwrite another add-on or ESO if it has changed the scale.
    if closeEnough(nativeCall(old.panel,"GetScale"),old.applied) then
        nativeCall(old.panel,"SetScale",old.original)
    end
    for _,bg in ipairs(old.backgrounds)do
        if closeEnough(nativeCall(bg.control,"GetAlpha"),bg.applied) then nativeCall(bg.control,"SetAlpha",bg.original)end
    end
    X.nativeQuestWindow=nil
end
function X.UpdateNativeQuestWindow(kind)
    if not X.db or not X.db.compactQuestDialog or not X.NativeEnabled() or not X.WantsNativeSkin("dialog") or X.layoutPreview or not kind then
        X.RestoreQuestWindow();X.nativeQuestBlocked=nil;return false
    end
    local panel,root=nativeDialogPanel()
    if not panel then X.RestoreQuestWindow();return false end
    local factor=X.Clamp(X.db.questWindowScale,75,100)/100
    local old=X.nativeQuestWindow
    if old and old.panel==panel and old.factor==factor then
        if closeEnough(nativeCall(panel,"GetScale"),old.applied) then return true end
        -- Native layout or another add-on changed the control. Yield rather
        -- than fighting the new scale every 200 ms.
        X.RestoreQuestWindow();X.nativeQuestBlocked=panel;return false
    end
    X.RestoreQuestWindow()
    if X.nativeQuestBlocked==panel then return false end
    local scale=nativeCall(panel,"GetScale")
    local w,h=nativeCall(panel,"GetDimensions");local sw,sh=nativeCall(GuiRoot,"GetDimensions")
    if type(scale)~="number" or scale<=0 or type(w)~="number" or type(h)~="number" or type(sw)~="number" or type(sh)~="number" or w<=0 or h<=0 or w*scale>sw*.85 or h*scale>sh*1.25 then return false end
    if type(panel.SetScale)~="function" then return false end
    local target=scale*factor
    local ok=pcall(panel.SetScale,panel,target)
    if not ok or not closeEnough(nativeCall(panel,"GetScale"),target) then
        nativeCall(panel,"SetScale",scale);X.nativeQuestBlocked=panel;return false
    end
    -- Preserve all native anchors: their screen-relative placement and
    -- controller list navigation remain owned by the game.
    local state={panel=panel,original=scale,applied=target,factor=factor,backgrounds={}}
    X.nativeQuestWindow=state
    -- Only leaf texture siblings that belong to this interaction scene.
    -- Keep the conversation's own text/list at full opacity.
    for _,spec in ipairs({{"LeftBG",.72},{"RightBG",.22}})do
        local c=nativeCall(root,"GetNamedChild",spec[1])
        if c and c~=panel and nativeCall(c,"GetParent")==root and nativeCall(c,"GetType")==CT_TEXTURE and nativeCall(c,"GetNumChildren")==0 then
            local alpha=nativeCall(c,"GetAlpha")
            if type(alpha)=="number" and alpha>0 and type(c.SetAlpha)=="function" then
                local value=alpha*spec[2]
                if pcall(c.SetAlpha,c,value) and closeEnough(nativeCall(c,"GetAlpha"),value) then
                    state.backgrounds[#state.backgrounds+1]={control=c,original=alpha,applied=value}
                else nativeCall(c,"SetAlpha",alpha) end
            end
        end
    end
    return true
end
local function speaker() return clean(read(GetUnitName,"interact")) end
local function sameSpeaker(name) local now=speaker();return not name or name=="" or now=="" or now==name end
local function resetDialog()
    X.RestoreQuestWindow();X.nativeQuestBlocked=nil
    X.dialogOffer=nil; X.closeQuest=nil; X.dialogPage=1;X.dialogKey=nil;X.dialogCompletion=nil
    if X.frames.dialog then shown(X.frames.dialog.root,false) end
end
function X.QuestOffered()
    if not interaction() then return end
    local body,response=read(GetOfferedQuestInfo)
    if not body or body=="" then return end
    X.dialogOffer={body=clean(body),response=clean(response),when=X.Now(),speaker=speaker()}
    X.dialogPage=1;X.dialogKey=nil;X.closeQuest=nil;X.dialogCompletion=nil
end
function X.AcceptQuestOffer()
    -- Explicit player input only, and only for the current NPC offer.
    if X.db and X.db.hud and X.db.theme~="ESO" and X.dialogOffer and interaction() and sameSpeaker(X.dialogOffer.speaker) then
        local body=read(GetOfferedQuestInfo)
        if body and clean(body)==X.dialogOffer.body then read(AcceptOfferedQuest) end
    end
end
function X.DialogPage(delta)
    if not interaction() then return end
    local body=X.dialogOffer and X.dialogOffer.body or clean(read(GetChatterData))
    local lines=chunks(body,95);local pages=math.max(1,math.ceil(#lines/4))
    X.dialogPage=X.Clamp((X.dialogPage or 1)+(tonumber(delta) or 0),1,pages)
    X.Say("Dialogtext "..X.dialogPage.."/"..pages)
    for i=(X.dialogPage-1)*4+1,math.min(X.dialogPage*4,#lines)do X.Say(lines[i])end
end
function X.Notify(title,body,kind)
    if not X.db.notices or not title or not body or body=="" then return end
    X.noticeQueue=X.noticeQueue or {}
    local q=X.noticeQueue;local last=q[#q]
    if last and last.title==title and last.body==body then return end
    q[#q+1]={title=title,body=clean(body),kind=kind}
    if #q>6 then table.remove(q,1) end
end
function X.QuestAdded(_,index,name)
    if X.db.questNotices then X.Notify("QUEST ANGENOMMEN",name,"quest") end
    -- Only a real NPC quest-offer event followed by native acceptance arms
    -- closing. No automatic quest acceptance or choice selection.
    if X.db.closeQuestDialog and X.dialogOffer and interaction() and sameSpeaker(X.dialogOffer.speaker) then
        X.closeQuest={at=X.Now()+.12,offer=X.dialogOffer,kind=interaction()}
    end
    X.dialogOffer=nil;X.dialogPage=1;X.dialogKey=nil
end
function X.QuestComplete(_,name)
    if X.db.questNotices then X.Notify("QUEST ABGESCHLOSSEN",name,"quest") end
    X.dialogCompletion=nil
end
function X.QuestAdvanced(_,_,name,_,complete,mainChanged,hide)
    if X.db.questNotices and mainChanged and not hide then X.Notify(complete and "ZIEL ERREICHT" or "QUEST AKTUALISIERT",name,"quest") end
end
function X.QuestCompletionDialog(_,index)
    if not interaction() then return end
    local name=read(GetJournalQuestInfo,index)
    if name and name~="" then X.dialogCompletion=clean(name);X.dialogOffer=nil;X.closeQuest=nil end
end
local scenes={
    gamepad_inventory_root="Inventar",inventory="Inventar",
    gamepad_banking="Bank",bank="Bank",
    gamepad_store="Händler",store="Händler",
    gamepad_worldMap="Weltkarte",worldMap="Weltkarte",
}
local function nativeScene()
    if not SCENE_MANAGER then return nil end
    for name,title in pairs(scenes) do if read(SCENE_MANAGER.IsShowing,SCENE_MANAGER,name) then return title end end
end
function X.UpdateSceneHUD()
    if not X.hudReady then return end
    local f=X.frames.dialog
    local kind=interaction()
    local preview=X.db.preview and not X.HudShowing()
    if not kind then resetDialog()
    elseif X.closeQuest and X.Now()>=X.closeQuest.at then
        -- EndInteraction is the native UI exit API. Never call it in another
        -- interaction, during a new offer or repeatedly after refusal.
        local pending=X.closeQuest;X.closeQuest=nil
        if (kind==pending.kind or kind==INTERACTION_CONVERSATION) and sameSpeaker(pending.offer.speaker) and X.db.closeQuestDialog and X.db.hud and X.db.theme~="ESO" and not X.dialogOffer and not X.dialogCompletion then
            read(EndInteraction,kind)
            kind=interaction()
            resetDialog()
        end
    end
    X.UpdateNativeQuestWindow(kind)
    if visible("dialog",(kind~=nil and X.db.dialogMode~="Aus" and (X.db.dialogMode~="Nur Quests" or X.dialogOffer or X.dialogCompletion)) or (preview and X.editor and X.editor.layout=="dialog")) then
        local body,count=read(GetChatterData)
        local offer=X.dialogOffer
        local title="GESPRÄCH";local npc=kind and speaker() or "";local kicker=npc~="" and npc or "NPC-DIALOG"
        if offer then title="NEUE QUEST";kicker=npc~="" and npc or "QUESTANGEBOT";body=offer.body
        elseif X.dialogCompletion then title="QUEST ABGEBEN";kicker=X.dialogCompletion
        elseif not kind then body="Vorschau des Dialog-Lesefensters. Gespräche und Antworten bleiben in ESO.";count=0 end
        body=clean(body)
        if body=="" and kind then body=clean(read(GetChatterGreeting)) end
        set(f.title,title);set(f.kicker,oneLine(kicker,48))
        if offer and X.db.dialogOptions and offer.response~="" then body=body.."\nAntwort: "..offer.response
        elseif X.db.dialogOptions and kind and type(count)=="number" and GetChatterOption then
            for i=1,math.min(count,6) do local answer=read(GetChatterOption,i);if answer and answer~="" then body=body.."\n"..i..". "..clean(answer) end end
        end
        if body~=X.dialogKey then X.dialogKey=body;X.dialogPage=1 end
        local font=X.Clamp(X.db.fontScale,80,150)*X.Clamp(X.Layout().dialog.font,80,150)/10000
        local lines=chunks(body,math.max(24,math.floor(46/font)))
        local perPage=math.max(2,math.floor(4/font))
        X.dialogPages=math.max(1,math.ceil(#lines/perPage));X.dialogPage=X.Clamp(X.dialogPage or 1,1,X.dialogPages)
        local out={}
        for i=(X.dialogPage-1)*perPage+1,math.min(X.dialogPage*perPage,#lines) do out[#out+1]=lines[i] end
        set(f.body,table.concat(out,"\n"))
        local footer=offer and (X.db.closeQuestDialog and "Nativ annehmen → Gespräch endet" or "Quest in ESO annehmen") or "Antworten und Zurück über ESO"
        if X.dialogPages>1 then footer="Seite "..X.dialogPage.."/"..X.dialogPages.." · "..footer end
        set(f.footer,oneLine(footer,65))
    end
    local scene=not kind and nativeScene()
    if visible("sceneinfo",(scene~=nil and X.db.sceneHUD) or (preview and X.editor and X.editor.layout=="sceneinfo")) then
        local used=BAG_BACKPACK and read(GetNumBagUsedSlots,BAG_BACKPACK)
        local cap=BAG_BACKPACK and read(GetBagSize,BAG_BACKPACK)
        local money=CURT_MONEY and CURRENCY_LOCATION_CHARACTER and read(GetCurrencyAmount,CURT_MONEY,CURRENCY_LOCATION_CHARACTER)
        set(X.frames.sceneinfo.title,(scene or "Menü").."  ·  "..(X.ClockText and X.ClockText() or ""))
        set(X.frames.sceneinfo.build,"Build: "..oneLine(X.db.active,13))
        set(X.frames.sceneinfo.bag,"Tasche "..(used and cap and used.."/"..cap or "—"))
        set(X.frames.sceneinfo.money,money and X.Number(money).." Gold" or "—")
    end
end
function X.UpdateNotices()
    if not X.hudReady then return end
    if X.HudShowing() then
        local zone=clean(read(GetPlayerActiveZoneName))
        if zone~="" then
            if X.noticeZone and X.noticeZone~=zone and X.db.zoneNotices then X.Notify("GEBIET BETRETEN",zone,"zone") end
            X.noticeZone=zone
        end
    end
    if not X.db.notices then X.noticeQueue={};X.activeNotice=nil end
    local preview=X.db.preview and not X.HudShowing() and X.editor and X.editor.layout=="notice"
    if not X.HudShowing() and not preview then visible("notice",false);return end
    local now=X.Now()
    if X.activeNotice and now>=X.activeNotice.untilTime then X.activeNotice=nil end
    if not X.activeNotice and X.noticeQueue and #X.noticeQueue>0 then
        local n=table.remove(X.noticeQueue,1);n.untilTime=now+X.Clamp(X.db.noticeSeconds,2,12);X.activeNotice=n
    end
    local n=X.activeNotice
    if visible("notice",(n~=nil and X.db.notices) or preview) then
        set(X.frames.notice.title,n and n.title or "QUEST ANGENOMMEN")
        set(X.frames.notice.body,n and oneLine(n.body,37) or "Vorschau der Meldung")
    end
end
function X.RegisterSceneEvents()
    local function reg(s,event,fn)
        if event then EVENT_MANAGER:RegisterForEvent(X.name..s,event,function(...)X.Try(s,fn,...)end) end
    end
    reg("SceneStart",EVENT_CHATTER_BEGIN,resetDialog)
    reg("SceneEnd",EVENT_CHATTER_END,resetDialog)
    reg("SceneActivated",EVENT_PLAYER_ACTIVATED,resetDialog)
    reg("QuestOffer",EVENT_QUEST_OFFERED,X.QuestOffered)
    reg("QuestAdd",EVENT_QUEST_ADDED,X.QuestAdded)
    reg("QuestAdvance",EVENT_QUEST_ADVANCED,X.QuestAdvanced)
    reg("QuestComplete",EVENT_QUEST_COMPLETE,X.QuestComplete)
    reg("QuestCompletionDialog",EVENT_QUEST_COMPLETE_DIALOG,X.QuestCompletionDialog)
end

if ZO_CreateStringId then
    ZO_CreateStringId("SI_BINDING_NAME_XBN_QUEST_NEXT","XBuild: Nächste Quest-Details")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_QUEST_PREV","XBuild: Vorige Quest-Details")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_DIALOG_NEXT","XBuild: Dialog nächste Seite")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_DIALOG_PREV","XBuild: Dialog vorige Seite")
    ZO_CreateStringId("SI_BINDING_NAME_XBN_QUEST_ACCEPT","XBuild: Aktuelles Questangebot annehmen")
end
