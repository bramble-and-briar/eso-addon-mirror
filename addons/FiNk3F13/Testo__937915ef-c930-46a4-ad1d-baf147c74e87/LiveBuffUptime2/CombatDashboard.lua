-- CMX-inspired report presentation. Reads existing reports; never records combat data.
local D = {fight=1, tab=1, offset=0, rows={}, fights={}}
LiveBuffUptime2Dashboard = D
local saved, window, scene, previousScene, active, keybinds, bound
local NAME = "LiveBuffUptime2Dashboard"
local tabs = {"Skills", "Buffs", "Debuffs"}
local keys = {"skills", "buffs", "debuffs"}
local ROWS, FIGHTS = 11, 8
local W, H = 1360, 800
local gold = {0.83,0.73,0.47,1}
local white = {0.90,0.92,0.95,1}
local muted = {0.57,0.62,0.68,1}
local colors = {{0.30,0.64,0.85,0.40},{0.40,0.70,0.50,0.40},{0.70,0.45,0.75,0.40}}
local function number(value)
    local n = math.floor((tonumber(value) or 0)+0.5)
    local text = tostring(n)
    while true do local count; text,count=text:gsub("^(-?%d+)(%d%d%d)","%1.%2"); if count==0 then break end end
    return text
end
local function percent(n) return (string.format("%.1f",n or 0):gsub("%.",",")).." %" end
local function clock(seconds)
    local n=math.max(0,tonumber(seconds) or 0)
    return string.format("%02d:%04.1f",math.floor(n/60),n%60):gsub("%.",",")
end
local function title(report)
    return report and (report.encounterLabel or report.enemyName or report.title or report.zone or "Kampf") or "Kein abgeschlossener Kampf"
end
local function history() return saved and saved.uptimeHistory or {} end
local function report() return history()[D.fight] end
local function text(x,y,w,h,font,color,parent)
    local c=WINDOW_MANAGER:CreateControl(nil,parent or window,CT_LABEL)
    c:SetAnchor(TOPLEFT,parent or window,TOPLEFT,x,y);c:SetDimensions(w,h)
    c:SetFont(font or "ZoFontGamepad27");c:SetColor(unpack(color or white));c:SetMaxLineCount(1)
    return c
end
local function box(x,y,w,h,color,parent)
    local c=WINDOW_MANAGER:CreateControl(nil,parent or window,CT_BACKDROP)
    c:SetAnchor(TOPLEFT,parent or window,TOPLEFT,x,y);c:SetDimensions(w,h)
    c:SetCenterColor(unpack(color));c:SetEdgeColor(0,0,0,0)
    return c
end
local function button(x,y,w,h,callback)
    local b=WINDOW_MANAGER:CreateControl(nil,window,CT_BUTTON)
    b:SetAnchor(TOPLEFT,window,TOPLEFT,x,y);b:SetDimensions(w,h)
    b:SetMouseEnabled(true);b:SetHandler("OnClicked",callback)
    return b
end
function D.Init(settings) saved=settings end
function D.SelectFight(index)
    D.fight=math.max(1,math.min(index,math.max(1,#history())));D.offset=0;D.Refresh()
end
function D.ChangeTab(delta)
    D.tab=(D.tab-1+delta)%3+1;D.offset=0;D.Refresh()
end
function D.Scroll(delta)
    D.offset=math.max(0,math.min(D.offset+delta,math.max(0,(D.rowCount or 0)-ROWS)));D.Refresh()
end
function D.Refresh()
    if not window then return end
    local r=report()
    local elapsed=r and math.max(0,(r.ended or 0)-(r.started or 0)) or 0
    local duration=r and (r.skillDamageDuration or elapsed) or 0
    local damage=r and r.ownDamage or 0
    D.title:SetText(title(r))
    D.subtitle:SetText(r and ((r.zone or "").."   |   "..(r.clock or "").."   |   "..tostring(r.date or "")) or "Kaempfe werden weiterhin von LiveBuffUptime2 erfasst.")
    D.metrics[1]:SetText(r and number(duration>0 and damage/duration or 0) or "--")
    D.metrics[2]:SetText(r and number(damage) or "--")
    D.metrics[3]:SetText(r and clock(duration) or "--")
    D.metrics[4]:SetText(r and clock(elapsed) or "--")
    local first=math.floor((D.fight-1)/FIGHTS)*FIGHTS+1
    for i,c in ipairs(D.fights) do
        local index=first+i-1
        local item=history()[index]
        c.index=index;c.hit:SetHidden(not item);c.background:SetHidden(not item)
        c.selected:SetHidden(not item or index~=D.fight)
        c.name:SetText(item and title(item) or "")
        c.sub:SetText(item and ((item.clock or "").."  |  "..clock(math.max(0,(item.ended or 0)-(item.started or 0)))) or "")
    end
    D.fightCount:SetText(#history()>0 and string.format("%d / %d Kaempfe",D.fight,#history()) or "Keine Kaempfe gespeichert")
    for i,c in ipairs(D.tabs) do c.label:SetColor(unpack(i==D.tab and gold or muted));c.line:SetHidden(i~=D.tab) end
    local rows
    if D.tab==1 then rows=LiveBuffUptime2Reports.SkillRows(r,"all")
    else rows=r and r[keys[D.tab]] or {} end
    D.rowCount=#rows;D.offset=math.min(D.offset,math.max(0,#rows-ROWS))
    local heading=D.tab==1 and {"Fertigkeit", "Schaden", "DPS", "Treffer", "Kritisch", "Anteil"}
        or {D.tab==2 and "Buff" or "Debuff", "Aktiv", "Bezugszeit", "Spieler/Ziele", "", "Uptime"}
    for i,c in ipairs(D.headings) do c:SetText(heading[i]) end
    for i,c in ipairs(D.rows) do
        local item=rows[D.offset+i]
        c.background:SetHidden(not item);c.bar:SetHidden(not item);c.icon:SetHidden(not item)
        c.name:SetText(item and (item.name or tostring(item.id or "")) or "")
        if item then
            local icon=item.id and GetAbilityIcon and GetAbilityIcon(item.id)
            c.icon:SetHidden(not icon);if icon then c.icon:SetTexture(icon) end
            local share
            if D.tab==1 then
                share=damage>0 and (item.damage or 0)/damage*100 or 0
                c.values[1]:SetText(number(item.damage))
                c.values[2]:SetText(number(duration>0 and (item.damage or 0)/duration or 0))
                c.values[3]:SetText(number(item.hits))
                c.values[4]:SetText(item.criticalHits~=nil and (item.hits or 0)>0 and percent(item.criticalHits/item.hits*100) or "--")
            else
                share=(item.duration or 0)>0 and (item.covered or 0)/item.duration*100 or 0
                c.values[1]:SetText(clock(item.covered))
                c.values[2]:SetText(clock(item.duration))
                c.values[3]:SetText(tostring(#(item.members or {})))
                c.values[4]:SetText("")
            end
            c.values[5]:SetText(percent(share))
            c.bar:SetWidth(math.max(1,890*math.min(100,math.max(0,share))/100))
            c.bar:SetCenterColor(unpack(colors[D.tab]))
        else for _,value in ipairs(c.values) do value:SetText("") end end
    end
    local warning=r and (r.skillTargetsTruncated and "Einzelwerte unvollstaendig" or "") or "Noch kein abgeschlossener Kampf."
    if r and D.tab==1 and not r.skillDamageRecorded then warning="Dieser Kampf enthaelt keine aufgezeichneten Skill-Schadensdaten." end
    if r and D.tab~=1 and #rows==0 then warning="Keine Effekte in diesem Bereich aufgezeichnet." end
    if r and D.tab==1 and r.skillBossesOnly then warning="Schadensauswertung: nur Bosse" end
    D.warning:SetText(warning)
    D.page:SetText(#rows>0 and string.format("%d-%d / %d",D.offset+1,math.min(#rows,D.offset+ROWS),#rows) or "0 Eintraege")
    D.scope:SetText(D.tab==1 and (r and r.skillBossesOnly and "BOSS-SCHADEN" or "EIGENER SCHADEN + BEGLEITER") or "Effekte gemaess gespeicherter Bezugszeit")
    if bound and KEYBIND_STRIP.UpdateKeybindButtonGroup then KEYBIND_STRIP:UpdateKeybindButtonGroup(keybinds) end
end
local function release()
    active=false
    EVENT_MANAGER:UnregisterForUpdate(NAME.."Input")
    if bound then KEYBIND_STRIP:RemoveKeybindButtonGroup(keybinds);bound=false end
    if window then window:SetHidden(true) end
    -- Keep controls reusable but release derived rows; reports stay in their original store.
    D.rowCount=0
end
function D.Close()
    if not active then return end
    release()
    SCENE_MANAGER:Show(previousScene or "hud")
end
local function create()
    window=WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    window:SetDimensions(W,H);window:SetAnchor(CENTER,GuiRoot,CENTER,0,-12)
    window:SetClampedToScreen(true);window:SetDrawLayer(DL_OVERLAY);window:SetDrawTier(DT_HIGH)
    window:SetMouseEnabled(true);window:SetHidden(true)
    box(0,0,W,H,{0.025,0.032,0.043,0.98})
    box(0,0,W,3,gold)
    text(24,18,400,38,"ZoFontGamepad34",gold):SetText("LIVE BUFF UPTIME 2")
    text(25,57,400,25,"ZoFontGamepad22",muted):SetText("KAMPFAUSWERTUNG")
    text(W-54,18,35,38,"ZoFontGamepad34",muted):SetText("x")
    button(W-65,8,60,55,D.Close)
    box(0,100,320,H-100,{0.045,0.053,0.068,1})
    text(24,119,280,30,"ZoFontGamepad27",gold):SetText("GESPEICHERTE KAEMPFE")
    for i=1,FIGHTS do
        local y=163+(i-1)*65
        local c={}
        c.background=box(14,y,292,59,{0.065,0.077,0.094,1})
        c.selected=box(14,y,4,59,gold)
        c.name=text(28,y+3,265,30,"ZoFontGamepad27")
        c.sub=text(28,y+32,265,24,"ZoFontGamepad22",muted)
        c.hit=button(14,y,292,59,function() D.SelectFight(c.index) end)
        D.fights[i]=c
    end
    D.fightCount=text(24,712,280,28,"ZoFontGamepad22",muted)
    text(24,746,280,24,"ZoFontGamepad22",muted):SetText("L2 / R2: vorheriger / naechster")
    D.title=text(344,108,980,42,"ZoFontGamepad34")
    D.subtitle=text(344,152,980,30,"ZoFontGamepad22",muted)
    D.metrics={}
    for i,name in ipairs({"DPS", "GESAMTSCHADEN", "SCHADENSZEIT", "KAMPFDAUER"}) do
        local x=344+(i-1)*247
        box(x,199,231,96,{0.065,0.077,0.094,1})
        text(x+14,208,210,25,"ZoFontGamepad22",muted):SetText(name)
        D.metrics[i]=text(x+14,241,210,40,"ZoFontGamepad34",i==1 and gold or white)
    end
    D.tabs={}
    for i,name in ipairs(tabs) do
        local x=344+(i-1)*170
        local c={label=text(x,318,160,36,"ZoFontGamepad27",gold),line=box(x,354,145,2,gold)}
        c.label:SetText(name)
        button(x,310,160,48,function() D.tab=i;D.offset=0;D.Refresh() end)
        D.tabs[i]=c
    end
    D.scope=text(344,366,970,24,"ZoFontGamepad22",muted)
    local positions={344,762,882,982,1088,1223}
    local widths={405,116,94,100,124,102}
    D.headings={}
    for i,x in ipairs(positions) do
        D.headings[i]=text(x,402,widths[i],26,"ZoFontGamepad22",gold)
        if i>1 then D.headings[i]:SetHorizontalAlignment(TEXT_ALIGN_RIGHT) end
    end
    for i=1,ROWS do
        local y=435+(i-1)*27
        local c={background=box(344,y,980,26,{0.07,0.08,0.10,i%2==0 and 0.9 or 0.5}),values={}}
        c.bar=box(344,y,1,26,colors[1])
        c.icon=WINDOW_MANAGER:CreateControl(nil,window,CT_TEXTURE)
        c.icon:SetAnchor(TOPLEFT,window,TOPLEFT,348,y+2);c.icon:SetDimensions(22,22)
        c.name=text(378,y,370,26,"ZoFontGamepad22")
        for column=2,6 do
            local value=text(positions[column],y,widths[column],26,"ZoFontGamepad22",column==6 and gold or white)
            value:SetHorizontalAlignment(TEXT_ALIGN_RIGHT);c.values[column-1]=value
        end
        D.rows[i]=c
    end
    D.warning=text(344,743,780,27,"ZoFontGamepad22",{1,0.70,0.40,1})
    D.page=text(1132,743,192,27,"ZoFontGamepad22",muted);D.page:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    window:SetHandler("OnMouseWheel",function(_,delta) D.Scroll(-delta) end)
    keybinds={alignment=KEYBIND_STRIP_ALIGN_LEFT,
        {name="Schliessen",keybind="UI_SHORTCUT_NEGATIVE",callback=D.Close},
        {name="Voriger Bereich",keybind="UI_SHORTCUT_LEFT_SHOULDER",callback=function() D.ChangeTab(-1) end},
        {name="Naechster Bereich",keybind="UI_SHORTCUT_RIGHT_SHOULDER",callback=function() D.ChangeTab(1) end},
        {name="Voriger Kampf",keybind="UI_SHORTCUT_LEFT_TRIGGER",callback=function() D.SelectFight(D.fight-1) end},
        {name="Naechster Kampf",keybind="UI_SHORTCUT_RIGHT_TRIGGER",callback=function() D.SelectFight(D.fight+1) end},
        {name="Detailauswertung",keybind="UI_SHORTCUT_PRIMARY",callback=function()
            local selected=report()
            D.Close();LiveBuffUptime2Reports.OpenReport(selected, keys[D.tab])
        end},
    }
    scene=ZO_Scene:New(NAME.."Scene",SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_FadeSceneFragment:New(window))
    scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_HIDING or state==SCENE_HIDDEN then release() end
    end)
end
function D.Open()
    if IsUnitInCombat("player") then d("LiveBuffUptime2: Auswertung bitte ausserhalb des Kampfes oeffnen.");return end
    if not window then create() end
    local current=SCENE_MANAGER:GetCurrentScene()
    previousScene=current and current:GetName() or "hud"
    D.fight=math.max(1,math.min(D.fight,math.max(1,#history())))
    active=true
    window:SetScale(math.min(1,GuiRoot:GetWidth()*.96/W,(GuiRoot:GetHeight()-100)/H))
    SCENE_MANAGER:Show(NAME.."Scene")
    D.Refresh()
    if not bound then KEYBIND_STRIP:AddKeybindButtonGroup(keybinds);bound=true end
    local nextScroll=0
    EVENT_MANAGER:RegisterForUpdate(NAME.."Input",50,function()
        if IsUnitInCombat("player") then D.Close();return end
        local y=GetGamepadRightStickY and GetGamepadRightStickY(GAMEPAD_INCLUDE_DEADZONE) or 0
        local now=GetFrameTimeMilliseconds()
        if math.abs(y)<0.35 then nextScroll=0
        elseif now>=nextScroll then D.Scroll(y>0 and -1 or 1);nextScroll=now+150 end
    end)
end
function D.Toggle() if active then D.Close() else D.Open() end end
