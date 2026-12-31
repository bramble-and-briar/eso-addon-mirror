local RMS=RobusMatrixschrank
local WM=WINDOW_MANAGER
local window,menu,scale
local ready=false
local cards={}
local raidLabel,pageLabel,characterLabel,characterCover
local automationButton,automationTexture
local WIDTH,HEIGHT=1557,1010
local Refresh
RMS.hdPreviewControlId=0
local placedControls,scaledLabels={},{}
local interaction
local setupOffset=0
local lastRaidKey,lastPageId
local scrollBar,scrollThumb
local scrollDragging=false
local scrollDragStartY,scrollDragStartValue=0,0

local UPDATE_NAME="RMSHDWindowInteraction"
local SCROLL_UPDATE="RMSHDScrollDragUpdate"
local RESET_UPDATE="RMSHDResetRefresh"

-- SCHRITT 22.8.10d: HD-Farbstile
local themeTiles={}
local themeCover
local resizeArt
local activeStyle="original"
local closeStandard, closeBlue
local pageStripBackground
local blueSymbols = {}
local mainCategoryCover, mainClickHint, mainMouse27
local mainCategoryArt={}
local function RefreshMainSymbolStrip()
    local blue=false
    if pageStripBackground then pageStripBackground:SetHidden(blue) end
    for _, art in ipairs(blueSymbols) do art:SetHidden(not blue) end
    if mainCategoryCover then mainCategoryCover:SetHidden(true) end
    if mainClickHint then
        mainClickHint:SetHidden(blue)
        mainClickHint:SetTexture("RobusMatrixschrank/Textures/ClickHint_"..activeStyle..".dds")
    end
    if mainMouse27 then
        mainMouse27:SetHidden(blue)
        mainMouse27:SetTexture("RobusMatrixschrank/Textures/Mouse27_"..activeStyle..".dds")
    end
    for _,art in ipairs(mainCategoryArt) do art:SetHidden(blue) end
end
local validStyles={original=true,parchment=true,blue=true,brown=true,muted=true,mono=true}
local themedBackdrops, themedCategories = {}, {}
local interiorColors = {
    mono={0,0,0},
    original={0.19,0.12,0.29},
    bronze={0.2706,0.1922,0.1255},
    rainbow={0.1686,0.2549,0.2941},
    parchment={0.35,0.27,0.19},
    muted={0.07,0.17,0.14},
    brown={0.34,0.12,0.08},
    blue={0.12,0.22,0.35},
}
local function ColorInterior(control)
    local c=interiorColors[activeStyle] or interiorColors.original
    control:SetCenterColor(c[1],c[2],c[3],0)
end
local function RegisterInterior(control)
    themedBackdrops[#themedBackdrops+1]=control
    ColorInterior(control)
end
local function RegisterCategory(control,index)
    themedCategories[#themedCategories+1]={control=control,index=index}
    control:SetTexture("RobusMatrixschrank/Textures/RMS_"..activeStyle.."_Category"..index..".dds")
end
local function RefreshInteriors()
    for _,control in ipairs(themedBackdrops) do ColorInterior(control) end
    for _,entry in ipairs(themedCategories) do
        entry.control:SetTexture("RobusMatrixschrank/Textures/RMS_"..activeStyle.."_Category"..entry.index..".dds")
    end
end
local function ThemePath(name)
    local prefix=activeStyle=="original" and "" or ("Theme_"..activeStyle.."_")
    return "RobusMatrixschrank/Textures/"..prefix..name..".dds"
end
local function ReadStyle()
    local saved=RMS.savedVariables and RMS.savedVariables.hdPreferences
    local style=type(saved)=="table" and saved.style
    return validStyles[style] and style or "original"
end
-- 22.8.10c: HD interface localization (display only)
local localizedLabels={}
local translations={
    ["Fensteraufbau fehlgeschlagen. Bitte UI neu laden."]="Window creation failed. Please reload UI.",
    ["Auswahl nicht möglich."]="Selection unavailable.",
    ["Gesamtanwendung fehlt."]="Complete setup application unavailable.",
    ["Sicherheitsabfrage konnte nicht geöffnet werden."]="Could not open confirmation dialog.",
    ["Neue Seitenauswahl konnte nicht bestätigt werden."]="Could not verify new page selection.",
    ["Setup-Anzahl konnte nicht bestätigt werden."]="Could not verify setup count.",
    ["Automatik konnte nicht umgeschaltet werden."]="Could not toggle automation.",
    ["Einstellungen"]="Settings",
    ["Warnton"]="Warning sound",
    ["Warnfenster"]="Warning window",
    ["Tonauswahl"]="Sound selection",
    ["Vorhören"]="Preview",
    ["Sprache"]="Language",
    ["Stil (Farbthema)"]="Style (Color theme)",
    ["Anwenden"]="Apply",
    ["Deutsch"]="German",
    ["Englisch"]="English",
    ["Violett"]="Original (Purple / Gold)",
    ["Schwarz / Bronze"]="Black / Bronze",
    ["Bunt"]="Colorful",
    ["Orange"]="Light / Parchment",
    ["Grün"]="Colorful (muted)",
    ["Rot"]="Dark brown",
    ["Cyan"]="Blue / Silver",
    ["Schwarz / Weiß"]="Black / White",
    ["SEITE LÖSCHEN"]="DELETE PAGE",
    ["Abbrechen"]="Cancel",
    ["Löschen"]="Delete",
    ["Nach oben"]="Scroll up",
    ["Nach unten"]="Scroll down",
    ["Neue Seite hinzufügen"]="Add new page",
    ["Gesamtes Setup anwenden"]="Apply complete setup",
    ["Automatik AN/AUS\nLinksklick: Umschalten\nManuelles Anwenden bleibt möglich."]="Automation ON/OFF\nLeft click: Toggle\nManual application remains available.",
    ["Einstellungen gespeichert."]="Settings saved.",
    ["Championpunkte"]="Champion points",
    ["Waffenleisten"]="Skill bars",
    ["Bufffood"]="Buff food",
    ["Ausrüstung"]="Equipment",
    ["Keine weitere Seite."]="No further page.",
    ["Raid-Verwaltung nicht bereit."]="Raid management not ready.",
    ["Keine Seite vorhanden."]="No page available.",
    ["Setup-Funktion fehlt."]="Setup function unavailable.",
    ["Seiten-Funktion fehlt."]="Page function unavailable.",
    ["Dieses Setup ist bereits leer."]="This setup is already empty.",
    ["Reset-Funktion fehlt."]="Reset function unavailable.",
    ["Bitte laufenden Vorgang abwarten."]="Please wait for the current operation.",
    ["Kein Setup vorhanden."]="No setup available.",
    ["Im Kampf nicht verfügbar."]="Unavailable in combat.",
    ["Während des Todes nicht verfügbar."]="Unavailable while dead.",
    ["Speicherfunktion fehlt."]="Save function unavailable.",
    ["Anwenden-Funktion fehlt."]="Apply function unavailable.",
    ["Keine Einträge verfügbar."]="No entries available.",
    ["Raid-Datenbank nicht verfügbar."]="Raid database unavailable.",
    ["Standardseite geschuetzt oder Loeschung momentan nicht moeglich."]="Default page protected or deletion currently unavailable.",
    ["Loeschung abgebrochen: Auswahl oder Spielzustand geaendert."]="Deletion cancelled: selection or game state changed.",
    ["Seitenloeschung fehlgeschlagen."]="Page deletion failed.",
    [" wirklich löschen?\nAlle gespeicherten Setups dieser Seite\nwerden dauerhaft entfernt."]=" — delete this page?\nAll saved setups on this page\nwill be permanently removed.",
}
local function English()
    local p=RMS.savedVariables and RMS.savedVariables.hdPreferences
    return type(p)=="table" and p.language=="en"
end
local function Tr(value)
    return English() and (translations[value] or value) or value
end
local function LocalText(label,value)
    localizedLabels[label]=value
    label:SetText(Tr(value))
end
local function RefreshLanguage()
    for label,value in pairs(localizedLabels) do label:SetText(Tr(value)) end
end
local function DisplayPage(name)
    if not English() then return name end
    local n=name:match("^Seite (%d+)$")
    if n then return "Page "..n end
    return (name:gsub("^Bisherige Setups", "Previous setups"))
end

local function PageDisplayName(page)
    local base=DisplayPage(page.name or "Seite 1")
    if type(page.rmsCustomName)=="string" and page.rmsCustomName~="" then
        return base.." – "..page.rmsCustomName
    end
    return base
end

local function Report(text)
    d("|cDDBB66RMS:|r "..tostring(Tr(text)))
end

local function Clamp(value,minimum,maximum)
    return math.max(minimum,math.min(maximum,value))
end

local function ValidNumber(value)
    return type(value)=="number"
        and value==value
        and value>-math.huge
        and value<math.huge
end

local function GetMaximumScale()
    return math.min(GuiRoot:GetWidth()/WIDTH,
        GuiRoot:GetHeight()/HEIGHT)
end

local function GetDefaultScale()
    return math.min(GuiRoot:GetWidth()*.90/WIDTH,
        GuiRoot:GetHeight()*.90/HEIGHT,1)*.64
end

local function GetMinimumScale()
    return math.min(GetDefaultScale()*.60,GetMaximumScale())
end

local function GetLayoutStorage()
    if type(RMS.savedVariables)~="table" then return nil end
    if type(RMS.savedVariables.hdPreviewLayout)~="table" then
        RMS.savedVariables.hdPreviewLayout={}
    end
    return RMS.savedVariables.hdPreviewLayout
end

local function CreateControl(parent,controlType)
    RMS.hdPreviewControlId=(tonumber(RMS.hdPreviewControlId) or 0)+1
    return WM:CreateControl("RMSHDControl"..RMS.hdPreviewControlId,parent,controlType)
end

-- Clean, fixed-width auxiliary window borders matching the five HD themes.
local auxiliaryColors={mono={1,1,1},original={.94,.45,1},muted={.58,1,.28},brown={1,.30,.32},parchment={1,.65,.22},blue={.30,.85,1}}
local function StyleAuxiliary(frame)
    local c=auxiliaryColors[activeStyle] or auxiliaryColors.original
    if activeStyle=="mono" then frame:SetCenterColor(0,0,0,1) else frame:SetCenterColor(.075,.085,.12,1) end
    frame:SetEdgeTexture(nil,1,1,2)
    frame:SetEdgeColor(c[1],c[2],c[3],1)
end

local function ApplyPlacement(data)
    local control=data.control
    local x,w=data.x,data.w
    local y,h=data.y,data.h
    if data.gridRect then
        local r=data.gridRect
        x,y,w,h=r[1],r[2],r[3],r[4]
    end
    if data.parent==window and not data.gridRect then
        local function rect(a,b,c,d) x,y,w,h=a*WIDTH/900,b*HEIGHT/515,c*WIDTH/900,d*HEIGHT/515 end
        local ox,oy,ow,oh=x,y,w,h
        if ox==0 and oy==0 then -- full-window layers
        elseif oy==326 or oy==556 or (oy>=327 and oy<=335) or (oy>=557 and oy<=565) then
            local right=ox>=800; local lower=oy>=550
            local cx=right and 455 or 18; local cy=lower and 262 or 137
            local dx=ox-(right and 815 or 42)
            if ow==425 then rect(cx+5,cy+3,230,30)
            elseif dx==8 then rect(cx+12,cy+3,155,30)
            elseif dx==235 then rect(cx+168,cy+3,30,27)
            elseif dx==290 then rect(cx+198,cy+3,26,27)
            elseif dx==339 then rect(cx+225,cy+3,22,27)
            elseif dx==379 then rect(cx+247,cy+3,25,27)
            elseif ow==57 then
                local first=right and 1247 or 474
                local col=math.floor((ox-first)/70+.5)
                rect(cx+286+col*33,cy+4,28,25)
            end
        elseif ox==1170 and oy==155 then rect(779,65,98,43)
        elseif ox==630 and oy==190 then rect(350,82,57,27)
        elseif ox==600 and oy==185 then rect(350,82,57,27)
        elseif ox==585 and oy==190 then rect(325,82,23,25)
        elseif ox==858 and oy==190 then rect(410,85,25,24)
        elseif ox==904 and oy==190 then rect(443,85,25,24)
        elseif ox==660 and oy==256 then rect(492,84,105,25)
        elseif ox==638 and oy==247 then rect(488,84,115,25)
        elseif ox==40 and oy==240 then rect(20,112,28,20)
        elseif ox==1450 and oy==240 then rect(850,112,28,20)
        elseif ox==238 and oy==895 then rect(30,452,48,35)
        elseif ox==715 and oy==795 then rect(415,379,71,34)
        elseif ox==1480 and oy==20 then rect(857,12,30,28)
        elseif oy==117 and ow==76 then rect(26+math.floor((ox-548)/128+.5)*51,78,35,31)
        elseif oy==115 and ox==1010 then rect(240,80,85,32)
        elseif ox==1069 and oy==106 then rect(282,74,40,44)
        elseif ox>1100 and oy>850 and ow>200 then rect(680,452,185,35)
        end
    elseif data.parent==automationButton then
        x,y,w,h=0,0,98*WIDTH/900,43*HEIGHT/515
    end
    if control==scrollBar then x,w=1520,3; y,h=137*HEIGHT/515,240*HEIGHT/515 end
    control:SetDimensions(w*scale,h*scale)
    control:ClearAnchors()
    control:SetAnchor(TOPLEFT,data.parent,TOPLEFT,
        x*scale,y*scale)
end

local function Place(control,parent,x,y,w,h)
    local data={control=control,parent=parent,x=x,y=y,w=w,h=h}
    placedControls[#placedControls+1]=data
    ApplyPlacement(data)
end

local function Background(parent,x,y,w,h)
    local control=CreateControl(parent,CT_BACKDROP)
    Place(control,parent,x,y,w,h)
    control:SetCenterColor(.025,.035,.065,1)
    if parent==window then RegisterInterior(control) end
    control:SetEdgeColor(0,0,0,0)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDrawLevel(110)
    control:SetMouseEnabled(false)
    return control
end

local function ApplyLabelFont(label,size)
    label:SetFont("$(BOLD_FONT)|"..
        math.max(9,math.floor(size*scale))..
        "|soft-shadow")
end

local function Label(parent,x,y,w,h,size,centered)
    local label=CreateControl(parent,CT_LABEL)
    Place(label,parent,x,y,w,h)
    scaledLabels[#scaledLabels+1]={label=label,size=size}
    ApplyLabelFont(label,size)
    label:SetColor(1,.96,.85,1)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetHorizontalAlignment(centered
        and TEXT_ALIGN_CENTER or TEXT_ALIGN_LEFT)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(112)
    label:SetMouseEnabled(false)
    return label
end

local function Button(parent,x,y,w,h,callback)
    local button=CreateControl(parent,CT_BUTTON)
    Place(button,parent,x,y,w,h)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetDrawLevel(120)
    button:SetMouseEnabled(true)
    button:SetEnabled(true)
    button:SetHandler("OnClicked",function()
        local ok,err=pcall(callback)
        if not ok then
            Report("|cFF3333"..tostring(err).."|r")
        end
    end)
    return button
end

-- 22.8.17a: independent HD action hints, above the HD window.
local actionTip, actionText, actionArt, actionOwner
local function HideActionTip(owner)
    if owner and owner~=actionOwner then return end
    actionOwner=nil
    if actionTip then actionTip:SetHidden(true) end
end
local function ShowActionTip(control,text)
    HideActionTip()
    if not actionTip then
        actionTip=WM:CreateTopLevelWindow("RMSHDActionHover")
        actionTip:SetDrawTier(DT_HIGH)
        actionTip:SetDrawLayer(DL_OVERLAY)
        actionTip:SetDrawLevel(300)
        actionTip:SetMouseEnabled(false)
        actionTip:SetClampedToScreen(true)
        local bg=CreateControl(actionTip,CT_BACKDROP)
        bg:SetAnchorFill(actionTip); bg:SetCenterColor(.025,.035,.055,1)
        bg:SetEdgeColor(0,0,0,0); bg:SetMouseEnabled(false)
        actionArt=CreateControl(actionTip,CT_BACKDROP)
        actionArt:SetAnchorFill(actionTip)
        StyleAuxiliary(actionArt)
        actionArt:SetDrawLayer(DL_OVERLAY); actionArt:SetDrawLevel(1)
        actionArt:SetMouseEnabled(false)
        actionText=CreateControl(actionTip,CT_LABEL)
        actionText:SetAnchor(TOPLEFT,actionTip,TOPLEFT,18,14)
        actionText:SetDrawLayer(DL_OVERLAY); actionText:SetDrawLevel(2)
        actionText:SetFont("$(BOLD_FONT)|17|soft-shadow-thick")
        actionText:SetColor(1,.96,.85,1); actionText:SetMouseEnabled(false)
    end
    StyleAuxiliary(actionArt)
    actionText:SetDimensions(0,0); actionText:SetText(text)
    local w=math.min(420,math.max(140,actionText:GetTextWidth()+36))
    actionText:SetDimensions(w-36,0)
    actionTip:SetDimensions(w,actionText:GetTextHeight()+28)
    actionTip:ClearAnchors()
    actionTip:SetAnchor(BOTTOM,control,TOP,0,-8)
    actionOwner=control
    actionTip:SetHidden(false)
end

-- 22.8.17: localized hints for previously unlabeled controls.
local function Hint(control,de,en)
    control:SetHandler("OnMouseEnter",function()
        ShowActionTip(control,English() and en or de)
    end)
    control:SetHandler("OnMouseExit",function() HideActionTip() end)
    control:SetHandler("OnEffectivelyHidden",function() HideActionTip() end)
    return control
end

local function CleanName(text)
    text=tostring(text or "")
    text=text:gsub("%^.*$","")
    text=text:gsub(",%s*in%s*$","")
    text=text:gsub(",%s*an%s*$","")
    text=text:gsub(",%s*auf%s*$","")
    text=text:gsub(",%s*im%s*$","")
    text=text:gsub(",%s*am%s*$","")
    text=text:gsub("^%s+","")
    text=text:gsub("%s+$","")
    if text:sub(1,2)=="ä" then
        text="Ä"..text:sub(3)
    elseif text:sub(1,2)=="ö" then
        text="Ö"..text:sub(3)
    elseif text:sub(1,2)=="ü" then
        text="Ü"..text:sub(3)
    else
        text=text:gsub("^%l",string.upper)
    end
    return text
end

local function RaidKey()
    local raid=RMS.GetSelectedRaid()
    if type(raid)=="table" then
        return raid.storageKey or raid.name
    end
    return raid
end

local function Busy()
    return RMS.isApplyingComplete
        or RMS.isApplyingSkills
        or RMS.isApplyingEquipment
        or RMS.isApplyingChampion
        or (RMS.FoodConsumeRuntime
        and RMS.FoodConsumeRuntime.busy)
end

-- SETUP-ANZEIGE

local function GetSetupCount()
    local page=RMS.GetCurrentRaidPage()
    if not page or type(page.setups)~="table" then
        return 0
    end
    return #page.setups
end

local function GetRowCount()
    return math.ceil(GetSetupCount()/2)
end

local function GetMaximumOffset()
    return math.max(0,GetRowCount()-2)
end

local function StopScrollDrag()
    scrollDragging=false
    EVENT_MANAGER:UnregisterForUpdate(SCROLL_UPDATE)
end

local function UpdateSetupOffset()
    local raidKey=RaidKey()
    local page=RMS.GetCurrentRaidPage()
    local pageId=page and page.id
    if lastRaidKey~=raidKey or lastPageId~=pageId then
        StopScrollDrag()
        setupOffset=0
        lastRaidKey=raidKey
        lastPageId=pageId
    end
    setupOffset=Clamp(setupOffset,0,GetMaximumOffset())
end

local function CanScroll()
    if not ready or interaction then return false end
    if not window or window:IsHidden() then return false end
    if Busy() or RMS.isSavingCompleteSetup then return false end
    if menu and not menu:IsHidden() then return false end
    return true
end

local function UpdateScrollThumb()
    if not scrollBar or not scrollThumb then return end
    local maximum=GetMaximumOffset()
    if maximum<=0 then
        StopScrollDrag()
        scrollBar:SetHidden(true)
        scrollThumb:SetHidden(true)
        return
    end
    scrollBar:SetHidden(false)
    for _,data in ipairs(placedControls) do
        if data.control==scrollBar then ApplyPlacement(data); break end
    end
    local trackHeight=scrollBar:GetHeight()
    local thumbHeight=math.min(trackHeight,
        math.max(24*scale,trackHeight*2/GetRowCount()))
    local travel=math.max(0,trackHeight-thumbHeight)
    local position=travel*setupOffset/maximum
    if activeStyle=="blue" then
        scrollBar:SetCenterColor(.05,.13,.22,.85)
        scrollBar:SetEdgeColor(.48,.65,.82,.9)
        scrollThumb:SetCenterColor(.32,.65,.91,1)
        scrollThumb:SetEdgeColor(.82,.92,1,1)
    else
        scrollBar:SetCenterColor(.08,.08,.08,.75)
        local c=interiorColors[activeStyle] or interiorColors.original
        scrollBar:SetEdgeColor(c[1]+.3,c[2]+.3,c[3]+.3,.9)
        scrollThumb:SetCenterColor(c[1]+.25,c[2]+.25,c[3]+.25,1)
        scrollThumb:SetEdgeColor(c[1]+.5,c[2]+.5,c[3]+.5,1)
    end
    scrollThumb:SetDimensions(6*scale,thumbHeight)
    scrollThumb:ClearAnchors()
    scrollThumb:SetAnchor(TOP,scrollBar,TOP,0,position)
    scrollThumb:SetHidden(false)
end

local function SetSetupOffset(value)
    if not CanScroll() then return end
    UpdateSetupOffset()
    local newOffset=Clamp(math.floor(value+.5),
        0,GetMaximumOffset())
    if newOffset~=setupOffset then
        setupOffset=newOffset
        Refresh()
    else
        UpdateScrollThumb()
    end
end

local function ScrollSetups(delta)
    SetSetupOffset(setupOffset-delta)
end

-- SCROLLBALKEN

local function UpdateScrollDrag()
    if not scrollDragging then return end
    if not CanScroll() then
        StopScrollDrag()
        return
    end
    if type(IsMouseButtonDown)=="function" then
        if not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            StopScrollDrag()
            return
        end
    end
    local _,mouseY=GetUIMousePosition()
    local travel=scrollBar:GetHeight()-scrollThumb:GetHeight()
    if travel<=0 then
        StopScrollDrag()
        return
    end
    local delta=mouseY-scrollDragStartY
    SetSetupOffset(scrollDragStartValue+
        delta/travel*GetMaximumOffset())
end

local function CreateScrollBar()
    scrollBar=CreateControl(window,CT_BACKDROP)
    Place(scrollBar,window,1519,326,5,424)
    scrollBar:SetCenterColor(.08,.08,.08,.75)
    scrollBar:SetEdgeColor(.65,.55,.35,.8)
    scrollBar:SetEdgeTexture(nil,1,1,1)
    scrollBar:SetDrawLayer(DL_OVERLAY)
    scrollBar:SetDrawLevel(140)
    scrollBar:SetMouseEnabled(true)
    scrollBar:SetHidden(true)

    scrollThumb=CreateControl(scrollBar,CT_BACKDROP)
    scrollThumb:SetCenterColor(.18,.55,.18,1)
    scrollThumb:SetEdgeColor(.75,.9,.75,1)
    scrollThumb:SetEdgeTexture(nil,1,1,1)
    scrollThumb:SetDrawLayer(DL_OVERLAY)
    scrollThumb:SetDrawLevel(141)
    scrollThumb:SetMouseEnabled(true)
    scrollThumb:SetHidden(true)

    scrollThumb:SetHandler("OnMouseEnter",function()
        if activeStyle=="blue" then scrollThumb:SetCenterColor(.65,.85,1,1) else local c=interiorColors[activeStyle] or interiorColors.original; scrollThumb:SetCenterColor(c[1]+.5,c[2]+.5,c[3]+.5,1) end
    end)

    scrollThumb:SetHandler("OnMouseExit",function()
        if activeStyle=="blue" then scrollThumb:SetCenterColor(.32,.65,.91,1) else local c=interiorColors[activeStyle] or interiorColors.original; scrollThumb:SetCenterColor(c[1]+.25,c[2]+.25,c[3]+.25,1) end
    end)

    scrollThumb:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT then return end
        if not CanScroll() then return end
        StopScrollDrag()
        local _,mouseY=GetUIMousePosition()
        scrollDragStartY=mouseY
        scrollDragStartValue=setupOffset
        scrollDragging=true
        EVENT_MANAGER:RegisterForUpdate(SCROLL_UPDATE,16,function()
            local success,err=pcall(UpdateScrollDrag)
            if not success then
                StopScrollDrag()
                Report("|cFF3333Scrollfehler: "..tostring(err).."|r")
            end
        end)
    end)

    scrollThumb:SetHandler("OnMouseUp",function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then
            StopScrollDrag()
        end
    end)

    scrollBar:SetHandler("OnMouseDown",function(_,button)
        if button~=MOUSE_BUTTON_INDEX_LEFT then return end
        if not CanScroll() then return end
        StopScrollDrag()
        local _,mouseY=GetUIMousePosition()
        local travel=scrollBar:GetHeight()-scrollThumb:GetHeight()
        if travel<=0 then return end
        local position=mouseY-scrollBar:GetTop()
            -scrollThumb:GetHeight()/2
        SetSetupOffset(position/travel*GetMaximumOffset())
    end)

    local function ScrollWheel(_,delta)
        StopScrollDrag()
        ScrollSetups(delta)
    end

    scrollBar:SetHandler("OnMouseWheel",ScrollWheel)
    scrollThumb:SetHandler("OnMouseWheel",ScrollWheel)
end

-- UNTERES PLUS

local function AddSetup()
    if not CanScroll() or scrollDragging then return end
    if not RMS.IsRaidIntegrationReady() then
        Report("Raid-Verwaltung nicht bereit.")
        return
    end
    if not RMS.GetCurrentRaidPage() then
        Report("Keine Seite vorhanden.")
        return
    end
    if type(RMS.AddCurrentRaidSetup)~="function" then
        Report("Setup-Funktion fehlt.")
        return
    end

    local oldCount=GetSetupCount()
    local success,result=RMS.AddCurrentRaidSetup()

    if success~=true then
        Report("|cFF5555"..tostring(result
            or "Setup konnte nicht erstellt werden.").."|r")
        return
    end

    if GetSetupCount()~=oldCount+1 then
        Refresh()
        Report("Setup-Anzahl konnte nicht bestätigt werden.")
        return
    end

    StopScrollDrag()
    UpdateSetupOffset()
    setupOffset=GetMaximumOffset()
    Refresh()
end

-- OBERES PLUS

local function AddPage()
    if not CanScroll() or scrollDragging then return end
    if not RMS.IsRaidIntegrationReady() then
        Report("Raid-Verwaltung nicht bereit.")
        return
    end
    if type(RMS.AddCurrentRaidPage)~="function" then
        Report("Seiten-Funktion fehlt.")
        return
    end

    local oldPage=RMS.GetCurrentRaidPage()
    if not oldPage then
        Report("Keine Seite vorhanden.")
        return
    end

    local oldPageId=oldPage.id
    local raidKey=RaidKey()
    local success,result=RMS.AddCurrentRaidPage()

    if success~=true then
        Report("|cFF5555"..tostring(result
            or "Seite konnte nicht erstellt werden.").."|r")
        return
    end

    local newPage=RMS.GetCurrentRaidPage()

    if RaidKey()~=raidKey
        or not newPage
        or newPage.id==oldPageId then
        Refresh()
        Report("Neue Seitenauswahl konnte nicht bestätigt werden.")
        return
    end

    StopScrollDrag()
    setupOffset=0
    Refresh()
end

-- SCHRITT 22.8.8: GRUENES SEITENPLUS
local pageDeletePanel, pageDeleteText, pendingPageDelete
local function CanDeletePage(key, page)
    if not ready or Busy() or RMS.isSavingCompleteSetup then return false end
    if IsUnitInCombat("player") or IsUnitDead("player") then return false end
    if type(key) ~= "string" or RaidKey() ~= key or not page or RMS.GetCurrentRaidPage() ~= page then return false end
    return type(RMS.CanDeleteRaidPage)=="function" and RMS.CanDeleteRaidPage(key,page.id)
end

local function ClosePageDelete()
    pendingPageDelete=nil
    if pageDeletePanel then pageDeletePanel:SetHidden(true) end
end

local function ConfirmPageDelete()
    local data=pendingPageDelete
    ClosePageDelete()
    if not data or not CanDeletePage(data.key,data.page) then
        Report("Loeschung abgebrochen: Auswahl oder Spielzustand geaendert.") return
    end
    local ok, reason=RMS.DeleteRaidPage(data.key,data.page.id,data.page)
    if not ok then Report(reason or "Seitenloeschung fehlgeschlagen.") return end
    StopScrollDrag()
    setupOffset=0
    Refresh()
    Report((English() and "Page deleted: " or "Seite geloescht: ") .. PageDisplayName(data.page))
end

local function RequestPageDeletion()
    local key,page=RaidKey(),RMS.GetCurrentRaidPage()
    if not CanScroll() or scrollDragging or not CanDeletePage(key,page) then
        Report("Standardseite geschuetzt oder Loeschung momentan nicht moeglich.") return
    end
    if not pageDeletePanel then
        pageDeletePanel=CreateControl(window,CT_BACKDROP)
        Place(pageDeletePanel,window,0,0,WIDTH,HEIGHT)
        pageDeletePanel:SetCenterColor(0,0,0,.65)
        pageDeletePanel:SetDrawTier(DT_HIGH)
        pageDeletePanel:SetDrawLayer(DL_OVERLAY)
        pageDeletePanel:SetDrawLevel(230)
        pageDeletePanel:SetMouseEnabled(true)
        local box=CreateControl(pageDeletePanel,CT_BACKDROP)
        Place(box,pageDeletePanel,428,330,701,350)
        box:SetCenterColor(.035,.025,.055,1)
        box:SetEdgeTexture(nil,1,1,2)
        box:SetEdgeColor(.85,.68,.30,1)
        box:SetDrawLayer(DL_OVERLAY)
        box:SetDrawLevel(231)
        local title=Label(box,20,15,661,55,36,true)
        title:SetDrawLevel(232)
        LocalText(title,"SEITE LÖSCHEN")
        pageDeleteText=Label(box,30,85,641,155,27,true)
        pageDeleteText:SetDrawLevel(232)
        local function Action(x,text,callback)
            local button=Button(box,x,260,280,65,callback)
            button:SetDrawLevel(233)
            local frame=CreateControl(button,CT_BACKDROP)
            Place(frame,button,0,0,280,65)
            frame:SetCenterColor(.10,.07,.12,1)
            frame:SetEdgeTexture(nil,1,1,2)
            frame:SetEdgeColor(.85,.68,.30,1)
            frame:SetDrawLayer(DL_OVERLAY)
            frame:SetDrawLevel(234)
            frame:SetMouseEnabled(false)
            local label=Label(button,0,0,280,65,28,true)
            label:SetDrawLevel(235)
            LocalText(label,text)
        end
        Action(45,"Abbrechen",ClosePageDelete)
        Action(376,"Löschen",ConfirmPageDelete)
        pageDeletePanel:SetHandler("OnEffectivelyHidden",ClosePageDelete)
    end
    pendingPageDelete={key=key,page=page}
    pageDeleteText:SetText(PageDisplayName(page)..Tr(" wirklich löschen?\nAlle gespeicherten Setups dieser Seite\nwerden dauerhaft entfernt."))
    pageDeletePanel:SetHidden(false)
end

local function CreatePagePlus()
    -- Altes Symbol mit benachbartem Ausschnitt der Designkachel abdecken.
    local tw,th=WIDTH/4,HEIGHT/2
    local cover=CreateControl(window,CT_TEXTURE)
    Place(cover,window,970,190,43,43)
    themeCover=cover
    cover:SetTexture(ThemePath("DesignTile3"))
    cover:SetHidden(true)
    cover:SetDrawLayer(DL_OVERLAY)
    cover:SetDrawLevel(110)
    cover:SetMouseEnabled(false)

    local minus=CreateControl(window,CT_CONTROL)
    Place(minus,window,858,190,39,39)
    minus:SetDrawTier(DT_HIGH)
    minus:SetDrawLayer(DL_OVERLAY)
    minus:SetDrawLevel(140)
    minus:SetMouseEnabled(true)
    minus:SetHandler("OnMouseUp",function(_,mouseButton,upInside)
        if mouseButton~=MOUSE_BUTTON_INDEX_LEFT or upInside==false then return end
        local ok,err=pcall(RequestPageDeletion)
        if not ok then Report(tostring(err)) end
    end)
    Hint(minus,"Aktuelle Seite löschen","Delete current page")
    local minusIcon=CreateControl(minus,CT_TEXTURE)
    Place(minusIcon,minus,0,0,39,39)
    minusIcon:SetTexture("RobusMatrixschrank/Textures/HDPageMinus.dds")
    minusIcon:SetDrawLayer(DL_OVERLAY)
    minusIcon:SetDrawLevel(141)
    minusIcon:SetMouseEnabled(false)
    local button=Button(window,904,190,39,39,AddPage)
    button:SetDrawLevel(126)
    local icon=CreateControl(button,CT_TEXTURE)
    Place(icon,button,0,0,39,39)
    icon:SetTexture("RobusMatrixschrank/Textures/HDPagePlus.dds")
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(127)
    icon:SetMouseEnabled(false)
    button:SetHandler("OnMouseEnter",function()
        icon:SetColor(.8,1,.65,1)
        ShowActionTip(button,Tr("Neue Seite hinzufügen"))
    end)
    button:SetHandler("OnMouseExit",function()
        icon:SetColor(1,1,1,1)
        HideActionTip()
    end)
end

-- SCHRITT 22.8.9: REIN OPTISCHER LINKSKLICK-HINWEIS
local function CreateHDClickHint()
    local icon=CreateControl(window,CT_TEXTURE)
    mainClickHint=icon
    Place(icon,window,1010,115,126,63)
    icon:SetTexture("RobusMatrixschrank/Textures/ClickHint_"..activeStyle..".dds")
    icon:SetDrawLayer(DL_OVERLAY)
    icon:SetDrawLevel(112)
    icon:SetMouseEnabled(false)
    mainMouse27=CreateControl(window,CT_TEXTURE)
    Place(mainMouse27,window,1069,106,82,82)
    mainMouse27:SetTexture("RobusMatrixschrank/Textures/Mouse27_"..activeStyle..".dds")
    mainMouse27:SetDrawLayer(DL_OVERLAY)
    mainMouse27:SetDrawLevel(113)
    mainMouse27:SetMouseEnabled(false)
end

-- SCHRITT 22.8.6
-- ROTER PAPIERKORB

local function HasResetData(setup)
    if type(setup)~="table" then return false end

    if setup.occupied
        or setup.skillsSaved
        or setup.equipmentSaved
        or setup.championSaved
        or setup.foodSaved then
        return true
    end

    if type(setup.notes)=="string"
        and setup.notes~="" then
        return true
    end

    local fields={
        "equipment","champion","food",
        "frontBarData","backBarData","additional"
    }

    for _,field in ipairs(fields) do
        if type(setup[field])=="table"
            and next(setup[field])~=nil then
            return true
        end
    end

    for i=1,6 do
        if (tonumber(setup.frontBar
            and setup.frontBar[i]) or 0)>0 then
            return true
        end
        if (tonumber(setup.backBar
            and setup.backBar[i]) or 0)>0 then
            return true
        end
    end

    return false
end

local function UpdateTrashColor(card)
    if not card or not card.resetButton then return end

    local button=card.resetButton
    local r,g,b=.9,.15,.15

    if not HasResetData(card.setupReference) then
        r,g,b=.35,.07,.07
    elseif button.isHovered then
        r,g,b=1,.35,.35
    end

    for _,part in ipairs(button.graphicParts) do
        part:SetCenterColor(r,g,b,1)
    end
end

-- SCHRITT 22.8.6: HD-KATEGORIESTATUS
-- Originale HD-Symbole aus den Designkacheln ueberlagern.
local STATUS_KEYS={"food","equipment","skills","champion"}
-- Shared grid measured against the common five-theme background tile atlas.
-- Coordinates are in the same design space as the window, not screen pixels.
local function SharedGridRect(right,lower,row,column)
    local x=(right and 455 or 18)
    local y=(lower and 262 or 137)+43+(row-1)*32
    local xx=column<=6 and (x+70+(column-1)*36) or (x+286+(column-7)*33)
    return xx*WIDTH/900,y*HEIGHT/515,28*WIDTH/900,28*HEIGHT/515
end
local function CreateStatusIcons(card,right,rows)
    card.statusIcons={}
    local tw,th=WIDTH/4,HEIGHT/2
    for row=1,2 do
        for column,key in ipairs(STATUS_KEYS) do
            local x=524+(column-1)*59+(right and 774 or 0)
            local y=rows[row][1]
            local w,h=55,rows[row][2]-y
            local entry={key=key,parts={}}
            -- Independent blue-theme frame: no dependency on baked tile borders.
            local bx,by,bw,bh=SharedGridRect(right,rows[1][1]>500,row,column+6)
            local padX,padY=0,0
            local frame=CreateControl(window,CT_BACKDROP)
            Place(frame,window,bx-padX,by-padY,bw+2*padX,bh+2*padY)
            frame:SetCenterColor(.045,.13,.19,1)
            frame:SetEdgeTexture(nil,1,1,1)
            frame:SetEdgeColor(.68,.82,.92,1)
            frame:SetDrawLayer(DL_OVERLAY)
            frame:SetDrawLevel(111)
            frame:SetMouseEnabled(false)
            frame:SetHidden(false)
            entry.blueFrame=frame
            local border=CreateControl(window,CT_BACKDROP)
            Place(border,window,bx,by,bw,bh)
            border:SetCenterColor(0,0,0,0)
            border:SetEdgeTexture(nil,1,1,1)
            border:SetEdgeColor(1,.15,.15,1)
            border:SetDrawLayer(DL_OVERLAY)
            border:SetDrawLevel(113)
            border:SetMouseEnabled(false)
            border:SetHidden(false)
            entry.blueBorder=border
            local icon=CreateControl(window,CT_TEXTURE)
            Place(icon,window,bx+bw*.10,by+bh*.10,bw*.80,bh*.80)
            placedControls[#placedControls].gridRect={bx+bw*.10,by+bh*.10,bw*.80,bh*.80}
            ApplyPlacement(placedControls[#placedControls])
            icon:SetTexture("RobusMatrixschrank/Textures/RMSCleanStatus_"..key..".dds")
            icon:SetDrawLayer(DL_OVERLAY)
            icon:SetDrawLevel(112)
            icon:SetMouseEnabled(false)
            entry.parts[1]=icon
            card.statusIcons[#card.statusIcons+1]=entry
        end
    end
end

local function RefreshHDStatus()
    local snapshot
    if type(RMS.CaptureCategoryStatus)=="function" then
        local ok,result=pcall(RMS.CaptureCategoryStatus)
        if ok then snapshot=result end
    end
    for _,card in ipairs(cards) do
        local matches={}
        for _,entry in ipairs(card.statusIcons or {}) do
            local key=entry.key
            if matches[key]==nil then
                local ok,result=false,false
                if card.setupReference and snapshot
                    and type(RMS.IsSetupCategoryMatching)=="function" then
                    ok,result=pcall(RMS.IsSetupCategoryMatching,
                        card.setupReference,key,snapshot)
                end
                matches[key]=ok and result==true
            end
            local color=matches[key] and { .10,1,.10 } or {1,.15,.15}
            if entry.blueFrame then
                entry.blueFrame:SetHidden(false)
                if activeStyle=="blue" then
                    entry.blueFrame:SetCenterColor(.045,.13,.19,1)
                    entry.blueFrame:SetEdgeColor(0,0,0,0)
                else
                    local c=interiorColors[activeStyle] or interiorColors.original
                    entry.blueFrame:SetCenterColor(c[1]*.45,c[2]*.45,c[3]*.45,1)
                    entry.blueFrame:SetEdgeColor(0,0,0,0)
                end
            end
            if entry.blueBorder then
                entry.blueBorder:SetHidden(false)
                entry.blueBorder:SetEdgeColor(color[1],color[2],color[3],1)
            end
            for _,icon in ipairs(entry.parts) do
                icon:SetColor(color[1],color[2],color[3],1)
            end
        end
    end
end

-- SCHRITT 22.8.7b: HD-KRISTALLSCHALTER
local function RefreshHDAutomation()
    if not automationButton then return end
    local available=type(RMS.IsAutomationEnabled)=="function"
        and type(RMS.ToggleAutomation)=="function"
    local ok,enabled=false,false
    if available then ok,enabled=pcall(RMS.IsAutomationEnabled) end
    automationButton:SetEnabled(available and ok)
    local path=ThemePath("CrystalAutomation"..
        ((ok and enabled==true) and "On" or "Off")..(English() and "EN" or ""))
    if automationTexture.currentPath~=path then
        automationTexture:SetTexture(path)
        automationTexture.currentPath=path
    end
    automationTexture:SetAlpha((available and ok) and 1 or .45)
end

local function CreateHDAutomationButton()
    automationButton=Button(window,1170,155,265,99,function()
        if type(RMS.ToggleAutomation)~="function" then return end
        if not RMS.ToggleAutomation() then
            Report("Automatik konnte nicht umgeschaltet werden.")
        end
        RefreshHDAutomation()
    end)
    automationButton:SetDrawLevel(126)
    automationTexture=CreateControl(automationButton,CT_TEXTURE)
    Place(automationTexture,automationButton,0,0,265,99)
    automationTexture:SetDrawLayer(DL_OVERLAY)
    automationTexture:SetDrawLevel(127)
    automationTexture:SetMouseEnabled(false)
    automationButton:SetHandler("OnMouseEnter",function(self)
        ShowActionTip(self,Tr("Automatik AN/AUS\nLinksklick: Umschalten\nManuelles Anwenden bleibt möglich."))
    end)
    automationButton:SetHandler("OnMouseExit",function()
        HideActionTip()
    end)
    RefreshHDAutomation()
end

local function StopResetRefresh()
    EVENT_MANAGER:UnregisterForUpdate(RESET_UPDATE)
end

local function StartResetRefresh()
    StopResetRefresh()
    local lastStatus=0

    EVENT_MANAGER:RegisterForUpdate(
        RESET_UPDATE,200,function()

        if not ready or not window or window:IsHidden() then
            StopResetRefresh()
            return
        end

        local page=RMS.GetCurrentRaidPage()
        local raidKey=RaidKey()
        local pageId=page and page.id

        for _,card in ipairs(cards) do
            if card.setupIndex then
                if card.raidKey~=raidKey
                    or card.pageId~=pageId
                    or RMS.GetSetup(card.setupIndex)
                        ~=card.setupReference then
                    Refresh()
                    return
                end
            end
        end
        local now=GetFrameTimeMilliseconds()
        if now-lastStatus>=500 then
            lastStatus=now
            RefreshHDStatus()
            RefreshHDAutomation()
        end
    end)
end

local function CreateTrashPart(button,x,y,w,h)
    local part=CreateControl(button,CT_BACKDROP)
    Place(part,button,x,y,w,h)
    part:SetDrawLayer(DL_OVERLAY)
    part:SetDrawLevel(127)
    part:SetMouseEnabled(false)
    part:SetEdgeColor(0,0,0,0)
    part:SetCenterColor(.9,.15,.15,1)

    button.graphicParts[#button.graphicParts+1]=part
end

local function CreateResetButton(card,x,y)
    local button=Button(window,x+379,y+5,38,38,function()

        if not CanScroll() or scrollDragging then return end
        if not card.setupIndex then return end

        local page=RMS.GetCurrentRaidPage()

        if not page
            or card.raidKey~=RaidKey()
            or card.pageId~=page.id
            or RMS.GetSetup(card.setupIndex)
                ~=card.setupReference then
            Refresh()
            return
        end

        if not HasResetData(card.setupReference) then
            Report("Dieses Setup ist bereits leer.")
            return
        end

        if type(RMS.ResetSetup)~="function" then
            Report("Reset-Funktion fehlt.")
            return
        end

        StopScrollDrag()

        local success,result=pcall(
            RMS.ResetSetup,card.setupIndex)

        if not success then
            Report("|cFF5555"..tostring(result).."|r")
            return
        end

        if result==false then
            Report("Sicherheitsabfrage konnte nicht geöffnet werden.")
        end
    end)

    button:SetDrawLevel(126)
    button.graphicParts={}
    button.isHovered=false

    -- Deckel
    CreateTrashPart(button,7,9,24,3)

    -- Griff
    CreateTrashPart(button,15,4,8,3)

    -- Linke und rechte Seite
    CreateTrashPart(button,9,13,3,20)
    CreateTrashPart(button,26,13,3,20)

    -- Boden
    CreateTrashPart(button,9,30,20,3)

    -- Innere Linien
    CreateTrashPart(button,15,15,2,12)
    CreateTrashPart(button,21,15,2,12)

    card.resetButton=button

    button:SetHandler("OnMouseEnter",function()
        button.isHovered=true
        UpdateTrashColor(card)
        ShowActionTip(button,English() and "Reset setup" or "Setup zurücksetzen")
    end)

    button:SetHandler("OnMouseExit",function()
        button.isHovered=false
        UpdateTrashColor(card)
        HideActionTip()
    end)

    button:SetHandler("OnMouseWheel",function(_,delta)
        ScrollSetups(delta)
    end)

    button:SetHidden(true)
end
local function CanDeleteHDSetup(card)
    if not card.setupIndex or not card.setupReference then
        return false
    end

    if type(RMS.CanDeleteRaidPageSetup)~="function"
        or type(RMS.OpenSetupDeleteDialog)~="function" then
        return false
    end

    return RMS.CanDeleteRaidPageSetup(
        card.raidKey,
        card.pageId,
        card.setupIndex)==true
end

local function CreateHDDeleteButton(card,x,y)
    local button=Button(window,x+339,y+5,38,38,function()
        if not CanScroll() or scrollDragging then return end
        if not CanDeleteHDSetup(card) then return end

        local page=RMS.GetCurrentRaidPage()

        if not page
            or card.raidKey~=RaidKey()
            or card.pageId~=page.id
            or RMS.GetSetup(card.setupIndex)
                ~=card.setupReference then
            Refresh()
            return
        end

        StopScrollDrag()
        RMS.OpenSetupDeleteDialog(card.setupIndex)
    end)

    button:SetDrawLevel(126)

    local icon=Label(button,0,0,38,38,30,true)
    icon:SetText("X")
    icon:SetColor(.9,.15,.15,1)
    icon:SetDrawLevel(127)

    button:SetHandler("OnMouseEnter",function()
        icon:SetColor(1,.35,.35,1)
        ShowActionTip(button,English() and "Delete setup" or "Setup löschen")
    end)

    button:SetHandler("OnMouseExit",function()
        icon:SetColor(.9,.15,.15,1)
        HideActionTip()
    end)

    button:SetHandler("OnMouseWheel",function(_,delta)
        ScrollSetups(delta)
    end)

    card.deleteButton=button
    button:SetHidden(true)
end
-- SCHRITT 22.8.4.2
-- GRUENER ANWENDEN-BUTTON

local function CreateHDApplyButton(card,x,y)

local button=Button(window,x+235,y+1,53,46,function()
        if not CanScroll() or scrollDragging then return end
        if not card.setupIndex then return end

        local page=RMS.GetCurrentRaidPage()

        if not page
            or card.raidKey~=RaidKey()
            or card.pageId~=page.id
            or RMS.GetSetup(card.setupIndex)
                ~=card.setupReference then
            Refresh()
            return
        end

        if type(RMS.ApplyCompleteSetup)~="function" then
            Report("Gesamtanwendung fehlt.")
            return
        end

        RMS.ApplyCompleteSetup(card.setupIndex)

    end)

    button:SetDrawLevel(126)

    local frame=CreateControl(button,CT_BACKDROP)

    Place(frame,button,0,0,57,46)

    RegisterInterior(frame)
    frame:SetEdgeTexture(nil,1,1,2)
    frame:SetEdgeColor(0,0,0,0)
    frame:SetDrawLayer(DL_OVERLAY)
    frame:SetDrawLevel(127)
    frame:SetMouseEnabled(false)

 local icon=CreateControl(button,CT_TEXTURE)
Place(icon,button,9,5,39,36)
icon:SetTexture("EsoUI/Art/Buttons/accept_up.dds")
icon:SetColor(.2,1,.1,1)
icon:SetDrawLayer(DL_OVERLAY)
icon:SetDrawLevel(128)
icon:SetMouseEnabled(false)

    button:SetHandler("OnMouseEnter",function()

        icon:SetColor(.6,1,.4,1)
        frame:SetEdgeColor(0,0,0,0)

        ShowActionTip(
            button,
            Tr("Gesamtes Setup anwenden")
        )

    end)

    button:SetHandler("OnMouseExit",function()

        icon:SetColor(.2,1,.1,1)
        frame:SetEdgeColor(0,0,0,0)

        HideActionTip()

    end)

    button:SetHandler("OnMouseWheel",function(_,delta)
        ScrollSetups(delta)
    end)

    card.applyButton=button
    button:SetHidden(true)

end

-- KATEGORIEN

local categoryActions={
    {key="champion",name="Championpunkte",
        callback="SaveSetupChampion",apply="ApplySetupChampion"},
    {key="skills",name="Waffenleisten",
        callback="SaveSetupAbilities",apply="ApplySetupSkills"},
    {key="food",name="Bufffood",
        callback="SaveSetupFood",apply="SelectAppliedFoodTarget"},
    {key="equipment",name="Ausrüstung",
        callback="SaveSetupEquipment",apply="ApplySetupEquipment"}
}

local function ExecuteCategoryAction(index,category)
    if not ready or interaction then return end
    if menu and not menu:IsHidden() then return end
    if Busy() or RMS.isSavingCompleteSetup then
        Report("Bitte laufenden Vorgang abwarten.")
        return
    end

    local setup=RMS.GetSetup(index)

    if not setup then
        Report("Kein Setup vorhanden.")
        return
    end

    if IsUnitInCombat("player") then
        Report("Im Kampf nicht verfügbar.")
        return
    end

    if IsUnitDead("player") then
        Report("Während des Todes nicht verfügbar.")
        return
    end

    if IsShiftKeyDown() then
        if type(RMS.SaveCategoryProtected)~="function" then
            Report("Speicherfunktion fehlt.")
            return
        end

        local success,result,reason=pcall(
            RMS.SaveCategoryProtected,index,category)

        if success and result==true then
            Report("|c33FF33"..setup.name.." - "..
                category.name.." gespeichert.|r")
            Refresh()
        else
            Report("|cFF5555Speichern fehlgeschlagen: "..
                tostring(success and reason or result).."|r")
        end
        return
    end

    local callback=RMS[category.apply]

    if type(callback)~="function" then
        Report("Anwenden-Funktion fehlt.")
        return
    end

    local success,result,reason=pcall(callback,index)

    if not success then
        Report("|cFF5555"..tostring(result).."|r")
        return
    end

    if result==false then
        Report("|cFF5555"..tostring(reason
            or "Anwenden nicht möglich.").."|r")
        return
    end

    Refresh()
end

-- 22.8.11a: read-only champion comparison tooltip
local cpTip, cpText, cpBorder, cpArt
local equipmentPages, equipmentPage, equipmentFooter
local function RenderEquipmentPage()
    if not equipmentPages then return end
    cpText:SetText(equipmentPages[equipmentPage])
    equipmentFooter:SetText((English() and "Mouse wheel: " or "Mausrad: ")..equipmentPage.." / "..#equipmentPages)
end
local function HideCPTip()
    HideActionTip()
    equipmentPages=nil
    if cpTip then cpTip:SetHidden(true) end
end
local function CPWord(de,en) return English() and en or de end
local function ShowCPTip(cardIndex, equipmentMode, foodMode, skillsMode, skillRow, skillColumn)
    HideCPTip()
    if not CanScroll() or scrollDragging then return end
    local currentOnly=cardIndex==nil
    local setup, card
    if currentOnly then
        setup={name=CPWord("Aktuell","Current")}
    else
        card=cards[cardIndex]
        local page=RMS.GetCurrentRaidPage()
        if not card or not card.setupIndex or not page or card.pageId~=page.id
            or card.raidKey~=RaidKey() then return end
        setup=RMS.GetSetup(card.setupIndex)
        if not setup or setup~=card.setupReference then return end
    end
    local lines={}
    if skillRow then
        local function api(fn,...)
            if type(fn)~="function" then return nil end
            local ok,a,b,c=pcall(fn,...)
            if ok then return a,b,c end
        end
        local data=api(RMS.GetSetupAbilityData,card.setupIndex,skillRow,skillColumn)
        local id=type(data)=="table" and tonumber(data.id)
        if not id or id<=0 then return end
        local function add(v) lines[#lines+1]=v end
        local name=api(GetAbilityName,id) or data.name or tostring(id)
        local icon=api(GetAbilityIcon,id) or data.texture
        add("|cE8C77A"..(type(icon)=="string" and icon~="" and "|t40:40:"..icon.."|t " or "")..CleanName(name).."|r")
        add(CPWord("Waffenleiste ","Weapon bar ")..skillRow.." / "..CPWord("Platz ","Slot ")..skillColumn)
        local cost,power=api(GetAbilityCost,id)
        if type(cost)=="number" and cost>0 then
            local resource=""
            if power~=nil then
                if power==POWERTYPE_MAGICKA then resource=CPWord(" Magicka"," Magicka")
                elseif power==POWERTYPE_STAMINA then resource=CPWord(" Ausdauer"," Stamina")
                elseif power==POWERTYPE_ULTIMATE then resource=CPWord(" Ultimativkraft"," Ultimate") end
            end
            add(CPWord("Kosten: ","Cost: ")..cost..resource)
        end
        local minRange,maxRange=api(GetAbilityRange,id)
        if type(maxRange)=="number" and maxRange>0 then
            add(CPWord("Reichweite: ","Range: ")..(maxRange/100).." m")
        end
        local radius=api(GetAbilityRadius,id)
        if type(radius)=="number" and radius>0 then add(CPWord("Radius: ","Radius: ")..(radius/100).." m") end
        local duration=api(GetAbilityDuration,id)
        if type(duration)=="number" and duration>0 then add(CPWord("Dauer: ","Duration: ")..string.format("%.1f",duration/1000).." s") end
        local desc=api(GetAbilityDescription,id)
        add("")
        add(type(desc)=="string" and desc~="" and desc or CPWord("Keine Fertigkeitsbeschreibung verfügbar.","Ability description unavailable."))
    elseif skillsMode then
        local function add(v) lines[#lines+1]=v end
        local function api(fn,...)
            if type(fn)~="function" then return nil end
            local ok,v=pcall(fn,...)
            if ok then return v end
        end
        local function clean(v) return tostring(v or ""):gsub("%^[%a]+", "") end
        local function describe(id)
            if id==nil then return CPWord("Nicht verfügbar","Unavailable") end
            if id==0 then return CPWord("Leer","Empty") end
            local name=api(GetAbilityName,id)
            if type(name)~="string" or name=="" then name=CPWord("Fähigkeit ","Ability ")..id end
            local icon=api(GetAbilityIcon,id)
            return (type(icon)=="string" and icon~="" and ("|t24:24:"..icon.."|t ") or "")..clean(name)
        end
        add("|cE8C77A"..CPWord("Fertigkeiten","Skills").." – "..clean(setup.name).."|r")
        add(currentOnly and CPWord("Aktuell","Current") or CPWord("Aktuell / Gespeichert","Current / Saved"))
        for row=1,2 do
            local category=row==1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
            local bar,data
            if row==1 then bar,data=setup.frontBar,setup.frontBarData
            else bar,data=setup.backBar,setup.backBarData end
            add("\n|cE8C77A"..CPWord("Waffenleiste ","Weapon bar ")..row.."|r")
            for i=1,6 do
                local x=category~=nil and tonumber(api(GetSlotBoundId,i+2,category)) or nil
                local y=setup.skillsSaved and type(bar)=="table" and tonumber(bar[i]) or nil
                local savedData=type(data)=="table" and data[i] or nil
                local actionType=category~=nil and api(GetSlotType,i+2,category) or nil
                local match=x~=nil and y~=nil and x==y
                if match and x>0 and type(savedData)=="table" and savedData.actionType~=nil then
                    match=actionType==savedData.actionType
                end
                local color=(x==nil or y==nil) and "BBBBBB" or (match and "66FF88" or "FF7777")
                add("|c"..color..i..". "..describe(x).."|r")
                if not currentOnly and not match then add("    "..CPWord("Gespeichert: ","Saved: ")..describe(y)) end
            end
        end
    elseif foodMode then
        local function add(v) lines[#lines+1]=v end
        local function api(fn,...)
            if type(fn)~="function" then return nil end
            local ok,v=pcall(fn,...)
            if ok then return v end
        end
        local function clean(v) return tostring(v or ""):gsub("%^[%a]+", "") end
        local current=api(RMS.CaptureFood)
        local saved=setup.foodSaved and setup.food or nil
        if type(current)~="table" then current=nil end
        if type(saved)~="table" then saved=nil end
        if current and type(RMS.GetObservedActiveFoodItem)=="function" then
            local active=api(RMS.GetActiveFoodBuff)
            local resolved=api(RMS.GetObservedActiveFoodItem,active)
            if type(resolved)=="table" then
                current.itemId=resolved.itemId
                current.itemLink=resolved.itemLink
                current.itemName=resolved.name
            end
        end
        local match=current and saved and current.abilityId==saved.abilityId
            and current.itemId and saved.itemId and current.itemId==saved.itemId
        local function duration(v)
            if type(v)~="number" then return "?" end
            return string.format("%02d:%02d:%02d",math.floor(v/3600),math.floor(v/60)%60,math.floor(v)%60)
        end
        local function details(food,title,active)
            add("")
            add("|cE8C77A"..title.."|r")
            if not food then add("|cFF7777"..CPWord(active and "Kein erkanntes Bufffood aktiv" or "Nicht gespeichert",active and "No recognized food active" or "Not saved").."|r"); return end
            local link=food.itemLink
            local name, texture, desc
            if type(link)=="string" and link~="" then
                name=api(GetItemLinkName,link)
                texture=api(GetItemLinkIcon,link)
                -- ESO returns hasAbility, abilityHeader, abilityDescription, ...
                if type(GetItemLinkOnUseAbilityInfo)=="function" then
                    local ok, hasAbility, _, description=pcall(GetItemLinkOnUseAbilityInfo,link)
                    if ok and hasAbility and type(description)=="string" and description:match("%S") then
                        desc=description
                    end
                end
            end
            if not name or name=="" then name=food.itemName end
            if not name or name=="" then name=CPWord("Bufffood nicht eindeutig zugeordnet","Food item not identified") end
            if not texture or texture=="" then texture=food.icon end
            local icon=type(texture)=="string" and texture~="" and ("|t28:28:"..texture.."|t ") or ""
            add(icon.."|c"..(match and "66FF88" or "FF7777")..clean(name).."|r")
            if type(desc)=="string" and desc~="" then
                add(clean(desc))
            elseif type(link)=="string" and link~="" then
                add(CPWord("Attributbeschreibung nicht verf\195\188gbar","Attribute description unavailable"))
            end
            add(CPWord("Gesamtdauer: ","Duration: ")..duration(food.duration))
            if active then add(CPWord("Restlaufzeit: ","Remaining: ")..duration(food.remaining)) end
            local id=tonumber(food.itemId)
            if id and id>0 and type(GetBagSize)=="function" and type(GetItemLink)=="function" and type(GetItemLinkItemId)=="function" and type(GetSlotStackSize)=="function" then
                local count=0
                for slot=0,GetBagSize(BAG_BACKPACK)-1 do
                    local link=GetItemLink(BAG_BACKPACK,slot)
                    if link and link~="" and GetItemLinkItemId(link)==id then count=count+(GetSlotStackSize(BAG_BACKPACK,slot)) end
                end
                add(CPWord("Im Rucksack: ","In backpack: ")..count)
            else
                add(CPWord("Inventarmenge: nicht eindeutig zugeordnet","Inventory count: item not identified"))
            end
        end
        add("|cE8C77A"..CPWord("Bufffood","Food buff").." – "..tostring(setup.name or "").."|r")
        details(current,CPWord("Aktuell aktiv","Currently active"),true)
        if not currentOnly then details(saved,CPWord("Gespeichert","Saved"),false) end
    elseif equipmentMode then
        local ok,current=pcall(RMS.CaptureEquipment)
        if not ok or type(current)~="table" then current=nil end
        local saved=setup.equipmentSaved and setup.equipment or nil
        local function add(v) lines[#lines+1]=v end
        local function clean(v) return tostring(v or ""):gsub("%^[%a]+", "") end
        local function api(fn,...)
            if type(fn)~="function" then return nil end
            local ok,a,b=pcall(fn,...)
            if ok then return a,b end
        end
        local function itemName(v)
            if not v then return CPWord("Nicht verfügbar","Unavailable") end
            if v.empty then return CPWord("Leer","Empty") end
            local n=api(GetItemLinkName,v.itemLink) or v.name
            local q=api(GetString,"SI_ITEMQUALITY",v.quality or 0) or ""
            local t=api(GetString,"SI_ITEMTRAITTYPE",v.trait or 0) or ""
            local e=v.enchantData or {}
            return clean(n).." ["..clean(q).." / "..clean(t).."]"..(e.hasEnchant and (" – "..clean(e.header)) or "")
        end
        local function sets(data,title,showBonuses)
            add("")
            add("|cE8C77A"..title.."|r")
            if not data then add(CPWord("Nicht verfügbar","Unavailable")); return end
            local groups,order=RMS.SummarizeEquipmentSets(data)
            local shown=0
            for _,key in ipairs(order) do
                local g=groups[key]
                local count=math.max(g.front,g.back)
                local required=tonumber(g.maxEquipped) or 0
                if required>0 and count>0 then
                    shown=shown+1
                    local complete=count>=required
                    local color=complete and "66FF88" or "E8C77A"
                    local status=complete and CPWord("Komplett","Complete") or CPWord("Teilweise","Partial")
                    local displayName=g.name
                    -- Weapon-only two-piece sets: show the actual equipped weapon name.
                    if required==2 and g.armorAndJewelry==0 and g.link then
                        local weaponName=api(GetItemLinkName,g.link)
                        if type(weaponName)=="string" and weaponName~="" then
                            displayName=weaponName
                        end
                    end
                    add("|c"..color..clean(displayName).." ("..math.min(count,required).."/"..required..") – "..status.."|r")
                end
            end
            if shown==0 then add(CPWord("Keine Sets","No sets")) end
        end
        add("|cE8C77A"..CPWord("Ausrüstung","Equipment").." – "..clean(setup.name).."|r")
        sets(current,CPWord("Aktuelle Sets","Current sets"))
        if not currentOnly then sets(saved,CPWord("Gespeicherte Sets","Saved sets")) end
        add("")
        add("|cE8C77A"..CPWord("Ausrüstungsteile – Vergleich","Equipment pieces – comparison").."|r")
        local names={"Head","Shoulders","Chest","Hands","Waist","Legs","Feet","Neck","Ring 1","Ring 2","Main hand","Off hand","Backup main","Backup off"}
        for i,slot in ipairs(RMS.equipmentSlots or {}) do
            local x,y=current and current[slot.key],saved and saved[slot.key]
            local match=x and y and ((x.empty and y.empty) or (not x.empty and not y.empty and x.uniqueId and x.uniqueId~="" and x.uniqueId==y.uniqueId))
            local color=match and "66FF88" or "FF7777"
            if not current or not saved then color="BBBBBB" end
            add("|c"..color..CPWord(slot.name,names[i] or slot.name)..": "..itemName(x).."|r")
            if not currentOnly and not match then add("  "..CPWord("Gespeichert: ","Saved: ")..itemName(y)) end
        end
    else
    local ok,current=pcall(RMS.CaptureChampion)
    if not ok or type(current)~="table" then current=nil end
    local saved=setup.championSaved and setup.champion or nil
    local function add(s) lines[#lines+1]=s end
    local function num(v) return type(v)=="number" and tostring(v) or "?" end
    local function totals(c)
        if not c then return CPWord("Nicht verfügbar","Unavailable") end
        return CPWord("Verteilt: ","Spent: ")..num(c.totalSpentPoints)..
            CPWord("  Frei: ","  Unspent: ")..num(c.totalUnspentPoints)
    end
    local function slot(c,i)
        return c and c.slots and c.slots[i] or nil
    end
    local function name(s)
        if not s then return CPWord("Leer","Empty") end
        local n=s.name or tostring(s.abilityId or "?")
        if type(GetChampionSkillName)=="function" and s.abilityId then
            local success,value=pcall(GetChampionSkillName,s.abilityId)
            if success and type(value)=="string" and value~="" then n=value end
        end
        n=n:gsub("%^[%a]+", "")
        return n.." ("..num(s.points).." CP)"
    end
    add("|cE8C77A"..Tr("Championpunkte").." – "..tostring(setup.name or "").."|r")
    add(CPWord("Aktuell: ","Current: ")..totals(current))
    if not currentOnly then add(CPWord("Gespeichert: ","Saved: ")..totals(saved)) end
    for g,group in ipairs(RMS.ChampionGroups or {}) do
        local titles=English() and {"Craft","Warfare","Fitness"} or {"Geschick","Macht","Kraft"}
        local a=RMS.GetSavedChampionDiscipline(current,group.disciplineType)
        local b=RMS.GetSavedChampionDiscipline(saved,group.disciplineType)
        add("|c"..group.color..titles[g].."|r  "..num(a and a.spentPoints)..(currentOnly and "" or " / "..num(b and b.spentPoints)).." CP")
        for i=group.firstSlot,group.lastSlot do
            local x,y=slot(current,i),slot(saved,i)
            local match=current and saved and ((not x and not y) or (x and y and x.abilityId==y.abilityId and x.points~=nil and x.points==y.points))
            local color=match and "66FF88" or "FF7777"
            if not current or not saved then color="BBBBBB" end
            add("|c"..color..name(x).."|r"..((currentOnly or match) and "" or "\n  "..CPWord("Gespeichert: ","Saved: ")..name(y)))
        end
    end
    end
    if not cpTip then
        cpTip=WM:CreateTopLevelWindow("RMSHDChampionHover")
        cpTip:SetDrawTier(DT_HIGH)
        cpTip:SetDrawLayer(DL_OVERLAY)
        cpTip:SetDrawLevel(250)
        cpTip:SetMouseEnabled(false)
        cpTip:SetClampedToScreen(true)
        cpBorder=CreateControl(cpTip,CT_BACKDROP)
        cpBorder:SetAnchorFill(cpTip)
        cpBorder:SetCenterColor(.025,.035,.055,1)
        cpBorder:SetMouseEnabled(false)
        cpArt=CreateControl(cpTip,CT_BACKDROP)
        cpArt:SetAnchorFill(cpTip)
        StyleAuxiliary(cpArt)
        cpArt:SetDrawLayer(DL_OVERLAY)
        cpArt:SetDrawLevel(1)
        cpArt:SetMouseEnabled(false)
        cpText=CreateControl(cpTip,CT_LABEL)
        cpText:SetDrawLayer(DL_OVERLAY)
        cpText:SetDrawLevel(2)
        cpText:SetAnchor(TOPLEFT,cpTip,TOPLEFT,18,18)
        cpText:SetVerticalAlignment(TEXT_ALIGN_TOP)
        cpText:SetMouseEnabled(false)
        cpText:SetColor(1,.96,.85,1)
        equipmentFooter=CreateControl(cpTip,CT_LABEL)
        equipmentFooter:SetAnchor(BOTTOM,cpTip,BOTTOM,0,-12)
        equipmentFooter:SetDrawLayer(DL_OVERLAY)
        equipmentFooter:SetDrawLevel(3)
        equipmentFooter:SetFont("$(BOLD_FONT)|15|soft-shadow-thick")
        equipmentFooter:SetColor(1,.85,.55,1)
        equipmentFooter:SetMouseEnabled(false)
    end
    StyleAuxiliary(cpArt)
    cpBorder:SetEdgeColor(0,0,0,0)
    cpBorder:SetEdgeTexture(nil,1,1,2)
    local w=math.min((equipmentMode or skillsMode) and 620 or 440,GuiRoot:GetWidth()*.40)
    local font=math.max(12,math.min(17,math.floor(GuiRoot:GetHeight()/58)))
    if equipmentMode or skillsMode then font=17 end
    cpText:SetFont("$(BOLD_FONT)|"..font.."|soft-shadow-thick")
    cpText:SetDimensions(w-36,0)
    local h
    equipmentFooter:SetHidden(not (equipmentMode or skillsMode))
    if equipmentMode or skillsMode then
        local maxText=math.max(100,GuiRoot:GetHeight()-100)
        equipmentPages={}
        equipmentPage=1
        local title=lines[1]
        local page=title
        for i=2,#lines do
            local candidate=page.."\n"..lines[i]
            cpText:SetText(candidate)
            if cpText:GetTextHeight()>maxText and page~=title then
                equipmentPages[#equipmentPages+1]=page
                page=title.."\n"..lines[i]
            else
                page=candidate
            end
        end
        equipmentPages[#equipmentPages+1]=page
        h=0
        for _,content in ipairs(equipmentPages) do
            cpText:SetText(content)
            h=math.max(h,cpText:GetTextHeight()+62)
        end
        RenderEquipmentPage()
    else
        cpText:SetText(table.concat(lines,"\n"))
        h=cpText:GetTextHeight()+36
        if h>GuiRoot:GetHeight()-12 then
            font=math.max(9,math.floor(font*(GuiRoot:GetHeight()-34)/h))
            cpText:SetFont("$(BOLD_FONT)|"..font.."|soft-shadow-thick")
            h=cpText:GetTextHeight()+36
        end
    end
    cpTip:SetDimensions(w,h)
    cpTip:ClearAnchors()
    if GuiRoot:GetRight()-window:GetRight()>=w+8 then
        cpTip:SetAnchor(TOPLEFT,window,TOPRIGHT,8,0)
    else
        cpTip:SetAnchor(TOPRIGHT,window,TOPLEFT,-8,0)
    end
    cpTip:SetHidden(false)
end

local function CreateCategoryButtons(index,right,lower)
    local positions=right
        and {1247,1317,1387,1459}
        or {474,544,615,686}
    local y=lower and 560 or 330
    local buttons={}

    for c=1,4 do
        local category=categoryActions[({3,4,2,1})[c]]
        local isEquipment=category.key=="equipment" or category.key=="skills"
        local cardIndex=index

        local button=Button(window,positions[c],y,57,53,function()
            local card=cards[cardIndex]

            if not card or not card.setupIndex then return end

            if card.raidKey~=RaidKey() then
                Refresh()
                return
            end

            local page=RMS.GetCurrentRaidPage()

            if not page or page.id~=card.pageId then
                Refresh()
                return
            end

            if RMS.GetSetup(card.setupIndex)~=card.setupReference then
                Refresh()
                return
            end

            HideCPTip()
            ExecuteCategoryAction(card.setupIndex,category)
        end)

        local goldIcon=CreateControl(window,CT_TEXTURE)
        Place(goldIcon,window,positions[c],y,57,53)
        RegisterCategory(goldIcon,c)
        goldIcon:SetDrawLayer(DL_OVERLAY)
        goldIcon:SetDrawLevel(124)
        goldIcon:SetMouseEnabled(false)
        button:SetDrawLevel(125)

        button:SetHandler("OnMouseWheel",function(_,delta)
            if isEquipment and equipmentPages and cpTip and not cpTip:IsHidden() then
                equipmentPage=math.max(1,math.min(#equipmentPages,equipmentPage+(delta<0 and 1 or -1)))
                RenderEquipmentPage()
            else
                ScrollSetups(delta)
            end
        end)

        if c>=1 and c<=4 then
            local equipmentMode=category.key=="equipment"
            local foodMode=category.key=="food"
            local skillsMode=category.key=="skills"
            button:SetHandler("OnMouseEnter",function()
                local ok=pcall(ShowCPTip,cardIndex,equipmentMode,foodMode,skillsMode)
                if not ok then HideCPTip() end
            end)
            button:SetHandler("OnMouseExit",HideCPTip)
            button:SetHandler("OnEffectivelyHidden",HideCPTip)
        end
        buttons[c]=button
    end

    return buttons
end

-- AUSWAHLMENUE

local function CloseMenu()
    if menu then menu:SetHidden(true) end
end

local function SelectEntry(callback)
    if Busy() then
        Report("Bitte laufenden Vorgang abwarten.")
        return
    end

    local ok,result,reason=pcall(callback)

    if not ok then Report(result) return end

    if result==false then
        Report(reason or "Auswahl nicht möglich.")
        return
    end

    CloseMenu()
    if ready and Refresh then Refresh() end
end

local entries,menuButtons={},{}
local menuOffset=0
local MENU_WIDTH,MENU_ROWS,ROW_HEIGHT=460,20,31

local function RefreshMenu()
    if not menu then return end

    local count=math.min(#entries,MENU_ROWS)
    local showNavigation=#entries>MENU_ROWS
    local topSpace=showNavigation and 28 or 8
    local bottomSpace=showNavigation and 28 or 8

    menu:SetWidth(MENU_WIDTH*scale)
    menu:SetHeight((count*ROW_HEIGHT+topSpace+bottomSpace)*scale)

    for i=1,MENU_ROWS do
        local button=menuButtons[i]
        local entry=entries[menuOffset+i]

        button.entry=entry
        button:SetHidden(entry==nil)
        button:ClearAnchors()
        button:SetAnchor(TOPLEFT,menu,TOPLEFT,5*scale,
            (topSpace+(i-1)*ROW_HEIGHT)*scale)

        if entry then
            button.label:SetText(entry.name)

            if entry.selected then
                button.label:SetColor(.3,1,.4,1)
            else
                button.label:SetColor(1,.96,.85,1)
            end
        end
    end

    menu.up:SetHidden(not showNavigation or menuOffset==0)
    menu.down:SetHidden(not showNavigation
        or menuOffset+MENU_ROWS>=#entries)
    menu.down:ClearAnchors()
    menu.down:SetAnchor(BOTTOM,menu,BOTTOM,0,-3*scale)
end

local function CreateMenu()
    menu=WM:CreateTopLevelWindow("RMSHDSelectionMenu")
    menu:SetWidth(MENU_WIDTH*scale)
    menu:SetDrawTier(DT_HIGH)
    menu:SetDrawLayer(DL_OVERLAY)
    menu:SetDrawLevel(200)
    menu:SetClampedToScreen(true)
    menu:SetMouseEnabled(true)
    menu:SetHidden(true)

    local background=CreateControl(menu,CT_BACKDROP)
    background:SetAnchorFill(menu)
    background:SetCenterColor(.025,.035,.065,1)
    background:SetEdgeTexture(nil,1,1,2)
    background:SetEdgeColor(.85,.68,.30,1)
    background:SetDrawLayer(DL_BACKGROUND)
    background:SetMouseEnabled(false)

    menu.up=Button(menu,0,0,MENU_WIDTH,24,function()
        menuOffset=math.max(0,menuOffset-1)
        RefreshMenu()
    end)

    local upLabel=Label(menu.up,0,0,MENU_WIDTH,24,20,true)
    LocalText(upLabel,"Nach oben")
    upLabel:SetDrawLevel(121)

    for i=1,MENU_ROWS do
        local rowIndex=i

        local button=Button(menu,5,8+(i-1)*ROW_HEIGHT,
            MENU_WIDTH-10,ROW_HEIGHT,function()
                local entry=menuButtons[rowIndex].entry
                if entry then SelectEntry(entry.callback) end
            end)

        button.label=Label(button,5,0,MENU_WIDTH-20,
            ROW_HEIGHT,22,true)
        button.label:SetDrawLevel(121)
        menuButtons[i]=button
    end

    menu.down=Button(menu,0,0,MENU_WIDTH,24,function()
        menuOffset=math.min(math.max(0,#entries-MENU_ROWS),
            menuOffset+1)
        RefreshMenu()
    end)

    local downLabel=Label(menu.down,0,0,MENU_WIDTH,24,20,true)
    LocalText(downLabel,"Nach unten")
    downLabel:SetDrawLevel(121)
end

local function OpenMenu(newEntries,anchor)
    if interaction then return end

    StopScrollDrag()

    if #newEntries==0 then
        Report("Keine Einträge verfügbar.")
        return
    end

    if not menu then CreateMenu() end

    entries=newEntries
    menuOffset=0
    menu:ClearAnchors()
    menu:SetAnchor(TOP,anchor,BOTTOM,0,3)
    RefreshMenu()
    menu:SetHidden(false)
end

local function OpenRaids(anchor)
    local list={}
    local database=RMS.GetRaidDatabase()

    if type(database)~="table" then
        Report("Raid-Datenbank nicht verfügbar.")
        return
    end

    local raids=database.entries or database
    local current=RaidKey()

    for _,raid in ipairs(raids) do
        local zoneId=raid.zoneId

        list[#list+1]={
            name=English() and (raid.name or raid.storageKey)=="Allgemein" and "General" or CleanName(RMS.LocalizeRaidName(raid.name or raid.storageKey)),
            selected=current==(raid.storageKey or raid.name),
            callback=function()
                return RMS.SelectRaidByZoneId(zoneId)
            end
        }
    end

    OpenMenu(list,anchor)
end

local function OpenPages(anchor)
    local list={}
    local current=RMS.GetCurrentRaidPage()
    local pages=RMS.GetRaidPages(RaidKey()) or {}

    for _,page in ipairs(pages) do
        local pageId=page.id

        list[#list+1]={
            name=PageDisplayName(page),
            selected=current and current.id==pageId,
            callback=function()
                return RMS.ChangeCurrentRaidPage(pageId)
            end
        }
    end

    OpenMenu(list,anchor)
end

local function ChangePage(direction)
    CloseMenu()
    StopScrollDrag()

    local current=RMS.GetCurrentRaidPage()
    local pages=RMS.GetRaidPages(RaidKey()) or {}

    if not current then return end

    for i,page in ipairs(pages) do
        if page.id==current.id then
            local target=pages[i+direction]

            if target then
                SelectEntry(function()
                    return RMS.ChangeCurrentRaidPage(target.id)
                end)
            else
                Report("Keine weitere Seite.")
            end

            return
        end
    end
end

-- FENSTERSTEUERUNG

local function SetWindowPosition(x,y)
    if not window then return end

    x=Clamp(x,0,math.max(0,GuiRoot:GetWidth()-WIDTH*scale))
    y=Clamp(y,0,math.max(0,GuiRoot:GetHeight()-HEIGHT*scale))

    window:ClearAnchors()
    window:SetAnchor(TOPLEFT,GuiRoot,TOPLEFT,x,y)
end

local function SaveWindowLayout()
    if not window then return end

    local storage=GetLayoutStorage()
    if not storage then return end

    local x=window:GetLeft()-GuiRoot:GetLeft()
    local y=window:GetTop()-GuiRoot:GetTop()

    if not ValidNumber(x) or not ValidNumber(y)
        or not ValidNumber(scale) then return end

    storage.x=x
    storage.y=y
    storage.scale=scale
end

local function RestoreWindowPosition()
    local storage=GetLayoutStorage()
    local x=(GuiRoot:GetWidth()-WIDTH*scale)/2
    local y=(GuiRoot:GetHeight()-HEIGHT*scale)/2

    if storage then
        if ValidNumber(storage.x) then x=storage.x end
        if ValidNumber(storage.y) then y=storage.y end
    end

    SetWindowPosition(x,y)
end

local function ApplyWindowScale(newScale,x,y)
    scale=Clamp(newScale,GetMinimumScale(),GetMaximumScale())
    window:SetDimensions(WIDTH*scale,HEIGHT*scale)

    for _,data in ipairs(placedControls) do
        ApplyPlacement(data)
    end

    for _,data in ipairs(scaledLabels) do
        ApplyLabelFont(data.label,data.size)
    end

    if menu then RefreshMenu() end

    UpdateScrollThumb()
    SetWindowPosition(x,y)
end

local function StopWindowInteraction()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
    if not interaction then return end
    interaction=nil
    SaveWindowLayout()
end

local function UpdateWindowInteraction()
    if not interaction or not window or window:IsHidden() then
        StopWindowInteraction()
        return
    end

    if type(IsMouseButtonDown)=="function" then
        if not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then
            StopWindowInteraction()
            return
        end
    end

    local mouseX,mouseY=GetUIMousePosition()
    local dx=mouseX-interaction.mouseX
    local dy=mouseY-interaction.mouseY

    if interaction.mode=="move" then
        SetWindowPosition(interaction.x+dx,interaction.y+dy)

    elseif interaction.mode=="resize" then

        local deltaScale=(dx*WIDTH+dy*HEIGHT)/
            (WIDTH*WIDTH+HEIGHT*HEIGHT)

        local maximumScale=math.min(
            GetMaximumScale(),
            (GuiRoot:GetWidth()-interaction.x)/WIDTH,
            (GuiRoot:GetHeight()-interaction.y)/HEIGHT)

        maximumScale=math.max(GetMinimumScale(),maximumScale)

        local newScale=Clamp(interaction.scale+deltaScale,
            GetMinimumScale(),maximumScale)

        if math.abs(newScale-scale)>.0001 then
            ApplyWindowScale(newScale,interaction.x,interaction.y)
        end
    end
end

local function StartWindowInteraction(mode)
    if not ready or not window or window:IsHidden() then return end

    StopScrollDrag()
    StopWindowInteraction()
    CloseMenu()

    local mouseX,mouseY=GetUIMousePosition()

    interaction={
        mode=mode,mouseX=mouseX,mouseY=mouseY,
        x=window:GetLeft()-GuiRoot:GetLeft(),
        y=window:GetTop()-GuiRoot:GetTop(),
        scale=scale
    }

    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME,16,function()
        local success,err=pcall(UpdateWindowInteraction)

        if not success then
            StopWindowInteraction()
            Report("|cFF3333Fenstersteuerung: "..tostring(err).."|r")
        end
    end)
end

local function CreateInteractionArea(x,y,w,h,mode)
    local control=CreateControl(window,CT_CONTROL)

    Place(control,window,x,y,w,h)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDrawLevel(130)
    control:SetMouseEnabled(true)

    control:SetHandler("OnMouseDown",function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then
            StartWindowInteraction(mode)
        end
    end)

    control:SetHandler("OnMouseUp",function(_,button)
        if button==MOUSE_BUTTON_INDEX_LEFT then
            StopWindowInteraction()
        end
    end)

    return control
end

local function CreateWindowInteraction()
    local moveArea=CreateInteractionArea(766,15,26,27,"move")
    local moveArt=CreateControl(window,CT_TEXTURE)
    Place(moveArt,window,766,15,26,27)
    moveArt:SetHidden(false)
    moveArt:SetTexture("RobusMatrixschrank/Textures/CleanHandleMove.dds")
    moveArt:SetDrawLayer(DL_OVERLAY)
    moveArt:SetDrawLevel(131)
    moveArt:SetMouseEnabled(false)
    moveArea:SetHandler("OnMouseEnter",function()
        ShowActionTip(moveArea,CPWord("Fenster durch Ziehen verschieben","Drag to move the window"))
    end)
    moveArea:SetHandler("OnMouseExit",function() HideActionTip(moveArea) end)
    moveArea:SetHandler("OnEffectivelyHidden",function() HideActionTip(moveArea) end)
    local resizeArea=CreateInteractionArea(WIDTH-94,HEIGHT-105,40,40,"resize")
    resizeArt=CreateControl(window,CT_TEXTURE)
    Place(resizeArt,window,WIDTH-90,HEIGHT-101,32,32)
    resizeArt:SetTexture("RobusMatrixschrank/Textures/CleanHandleResize.dds")
    resizeArt:SetDrawLayer(DL_OVERLAY)
    resizeArt:SetDrawLevel(131)
    resizeArt:SetMouseEnabled(false)
    resizeArt:SetHidden(false)
    resizeArea:SetHandler("OnMouseEnter",function()
        ShowActionTip(resizeArea,CPWord("Fenstergröße durch Ziehen ändern","Drag to resize the window"))
    end)
    resizeArea:SetHandler("OnMouseExit",function() HideActionTip(resizeArea) end)
    resizeArea:SetHandler("OnEffectivelyHidden",function() HideActionTip(resizeArea) end)
end

-- MATRIX AKTUALISIEREN

local function CreateHDMainCategories()
    local cover=Background(window,548,116,460,64)
    mainCategoryCover=cover
    ColorInterior(cover)
    for i=1,4 do
        local art=CreateControl(window,CT_TEXTURE)
        Place(art,window,({548,676,804,932})[i],117,76,61)
        RegisterCategory(art,i)
        mainCategoryArt[i]=art
        art:SetDrawLayer(DL_OVERLAY)
        art:SetDrawLevel(126)
        art:SetMouseEnabled(false)
    end
    local symbolBoxes = {
        {32,14,156,120},
        {237,14,361,120},
        {442,14,565,120},
        {642,14,766,120},
        {785,17,875,115},
        {896,12,975,112}
    }
    for i, box in ipairs(symbolBoxes) do
        local art=CreateControl(window,CT_TEXTURE)
        Place(art,window,540+box[1]*602/1024,112+box[2]*70/128,(box[3]-box[1])*602/1024,(box[4]-box[2])*70/128)
        art:SetTexture("RobusMatrixschrank/Textures/Theme_blue_MainSymbol"..i..".dds")
        art:SetColor(.82,.82,.82,1)
        art:SetDrawLayer(DL_OVERLAY)
        art:SetDrawLevel(126)
        art:SetMouseEnabled(false)
        blueSymbols[i]=art
    end
    RefreshMainSymbolStrip()
end

local renamePanel,renameEdit,renameData,renameTitle,renameSave,renameCancel,renameError,renameFrame
local function CloseHDRename()
    if renameEdit then renameEdit:LoseFocus() end
    if renamePanel then renamePanel:SetHidden(true) end
    renameData=nil
end
local function OpenHDRename(card)
    if not CanScroll() or scrollDragging or (card and not card.setupIndex) then return end
    local page=RMS.GetCurrentRaidPage()
    if not page or (card and (card.raidKey~=RaidKey() or card.pageId~=page.id
        or RMS.GetSetup(card.setupIndex)~=card.setupReference)) then return end
    HideCPTip()
    if not renamePanel then
        renamePanel=CreateControl(window,CT_BACKDROP)
        Place(renamePanel,window,0,0,WIDTH,HEIGHT)
        renamePanel:SetCenterColor(0,0,0,.72)
        renamePanel:SetDrawLayer(DL_OVERLAY)
        renamePanel:SetDrawLevel(200)
        renamePanel:SetMouseEnabled(true)
        local panel=CreateControl(renamePanel,CT_BACKDROP)
        renameFrame=panel
        Place(panel,renamePanel,478,355,600,300)
        StyleAuxiliary(panel)
        panel:SetDrawLayer(DL_OVERLAY); panel:SetDrawLevel(201); panel:SetMouseEnabled(false)
        renameTitle=Label(renamePanel,500,370,556,50,30,true); renameTitle:SetDrawLevel(202)
        local bg=Background(renamePanel,520,438,516,55); bg:SetDrawLevel(202)
        renameEdit=CreateControl(renamePanel,CT_EDITBOX)
        Place(renameEdit,renamePanel,530,442,496,47)
        renameEdit:SetFont("ZoFontGame"); renameEdit:SetColor(1,1,1,1)
        renameEdit:SetMaxInputChars(RMS.RaidPageSettings.maxSetupNameLength or 100)
        renameEdit:SetDrawLayer(DL_OVERLAY); renameEdit:SetDrawLevel(203); renameEdit:SetMouseEnabled(true)
        renameError=Label(renamePanel,510,500,536,42,20,true); renameError:SetDrawLevel(203); renameError:SetColor(1,.3,.3,1)
        local function confirm()
            local d=renameData
            if not d or Busy() or RaidKey()~=d.raidKey or RMS.GetCurrentRaidPage()~=d.page
                or (not d.isPage and RMS.GetSetup(d.index)~=d.setup) then CloseHDRename(); return end
            local name=renameEdit:GetText():match("^%s*(.-)%s*$")
            if d.isPage then
                if not RMS.RaidPageRuntime.ready or RMS.isSavingCompleteSetup then CloseHDRename(); return end
                if #name>60 or name:find("%c") or name:find("|",1,true) then
                    renameError:SetText(CPWord("Ungültiger Seitenname.","Invalid page name.")); return
                end
                d.page.rmsCustomName=name~="" and name or nil
                CloseHDRename(); Refresh(); return
            end
            if name=="" then renameError:SetText(CPWord("Bitte Namen eingeben.","Enter a name.")); return end
            -- HD rename is allowed for default and user-added setups alike.
            -- Keep the original protected names and deletion metadata intact.
            if #name>(RMS.RaidPageSettings.maxSetupNameLength or 100)
                or name:find("%c") or name:find("|",1,true) then
                renameError:SetText(CPWord("Ungültiger Setup-Name.","Invalid setup name.")); return
            end
            if not RMS.RaidPageRuntime.ready or type(d.page.setups)~="table"
                or d.page.setups[d.index]~=d.setup or RMS.isSavingCompleteSetup then
                renameError:SetText(CPWord("Setup nicht verfügbar.","Setup unavailable.")); return
            end
            d.setup.name=name
            CloseHDRename(); Refresh()
        end
        local function action(x,callback)
            local b=Button(renamePanel,x,560,230,60,callback); b:SetDrawLevel(204)
            local art=CreateControl(b,CT_TEXTURE); Place(art,b,0,0,230,60)
            art:SetTexture("RobusMatrixschrank/Textures/HDSettingsButtonB5.dds")
            art:SetDrawLayer(DL_OVERLAY); art:SetDrawLevel(205); art:SetMouseEnabled(false)
            local l=Label(b,0,0,230,60,24,true); l:SetDrawLevel(206); return l
        end
        renameSave=action(530,confirm); renameCancel=action(795,CloseHDRename)
        renameEdit:SetHandler("OnEnter",confirm)
        renameEdit:SetHandler("OnEscape",CloseHDRename)
    end
    StyleAuxiliary(renameFrame)
    renameData={raidKey=RaidKey(),page=page,isPage=not card,index=card and card.setupIndex,setup=card and card.setupReference}
    renameEdit:SetMaxInputChars(card and (RMS.RaidPageSettings.maxSetupNameLength or 100) or 60)
    renameTitle:SetText(card and CPWord("Setup umbenennen","Rename setup") or CPWord("Seite umbenennen","Rename page"))
    renameSave:SetText(CPWord("Speichern","Save")); renameCancel:SetText(CPWord("Abbrechen","Cancel"))
    renameError:SetText(""); renameEdit:SetText(card and (card.setupReference.name or "") or (page.rmsCustomName or ""))
    renamePanel:SetHidden(false); renameEdit:TakeFocus()
end
local function CreateHDRenameButton(card,x,y)
    local b=Button(window,x+290,y+4,44,40,function() OpenHDRename(card) end)
    b:SetDrawLevel(126)
    local art=CreateControl(b,CT_TEXTURE); Place(art,b,2,0,40,40)
    art:SetTexture("RobusMatrixschrank/Textures/HDRenameFeather.dds")
    art:SetDrawLayer(DL_OVERLAY); art:SetDrawLevel(127); art:SetMouseEnabled(false)
    b:SetHandler("OnMouseEnter",function() ShowActionTip(b,CPWord("Setup umbenennen","Rename setup")) end)
    b:SetHandler("OnMouseExit",function() HideActionTip(b) end)
    b:SetHandler("OnEffectivelyHidden",function() HideActionTip(b) end)
    b:SetHandler("OnMouseWheel",function(_,delta) ScrollSetups(delta) end)
    card.renameButton=b; b:SetHidden(true)
end

Refresh=function()
    HideCPTip()
    if not ready then return end

    UpdateSetupOffset()
    if characterLabel then characterLabel:SetText(GetUnitName("player")) end

    local raidName=CleanName(RMS.GetCurrentRaidDisplayName())
    local page=RMS.GetCurrentRaidPage()
    local pageName=page and page.name or "Seite 1"

    raidLabel:SetText(page and PageDisplayName(page) or DisplayPage(pageName))
    pageLabel:SetText(English() and raidName=="Allgemein" and "General" or RMS.LocalizeRaidName(raidName))

    local raidKey=RaidKey()
    local pageId=page and page.id
    local setupCount=GetSetupCount()

    for i=1,4 do
        local setupIndex=setupOffset*2+i
        local setup

        if setupIndex<=setupCount then
            setup=RMS.GetSetup(setupIndex)
        end

        local card=cards[i]

        card.setupIndex=setup and setupIndex or nil
        card.setupReference=setup
        card.raidKey=raidKey
        card.pageId=pageId

        card.name:SetText(setup and
            (setupIndex.." "..CleanName(RMS.LocalizeRaidName(setup.name))) or "")

        if card.renameButton then card.renameButton:SetHidden(setup==nil); card.renameButton:SetEnabled(setup~=nil) end
        if card.resetButton then
            card.resetButton:SetHidden(setup==nil)
            card.resetButton:SetEnabled(setup~=nil)
            UpdateTrashColor(card)
        end
        local canDelete=CanDeleteHDSetup(card)

        if card.deleteButton then
            card.deleteButton:SetHidden(not canDelete)
            card.deleteButton:SetEnabled(canDelete)
        end

 if card.applyButton then
    card.applyButton:SetHidden(setup==nil)
    card.applyButton:SetEnabled(
        setup~=nil and HasResetData(setup))
end

if card.namePlacement then
    card.namePlacement.w=220
    ApplyPlacement(card.namePlacement)
end

        if card.categoryButtons then
            for _,button in ipairs(card.categoryButtons) do
                button:SetEnabled(setup~=nil)
            end
        end

        for row=1,2 do
            for column=1,6 do
                local icon=card.skills[row][column]
                icon:SetHidden(true)

                if setup then
                    local texture=RMS.GetSetupAbilityTexture(
                        setupIndex,row,column)

                    if type(texture)=="string" and texture~="" then
                        icon:SetTexture(texture)
                        icon:SetColor(1,1,1,1)
                        icon:SetHidden(false)
                    end
                end
            end
        end
    end

    UpdateScrollThumb()
    RefreshHDStatus()
    RefreshHDAutomation()
end

-- SCHRITT 22.8.10b: Einstellungsdialog (Auswahl und Speicherung)
local settingsPanel, settingsList, settingsLanguage, settingsStyle
local pendingLanguage, pendingStyle
local pendingFoodRenewal, foodRenewalChoice
local foodRenewalOptions={0,1,3,5,10}
local pendingSound, pendingSoundEnabled, pendingWarningEnabled
local soundToggle, soundChoice, releaseInfo, apiInfo, warningToggle
local warningSounds={"GENERAL_ALERT_ERROR","DUEL_START","INSTANCE_SHUTDOWN","ANTIQUITIES_FANFARE_FAILURE","AVA_GATE_CLOSED"}
local function ValidWarningSound(value)
    return type(value)=="number" and warningSounds[value] and value or 1
end
local function PlayWarningSound(index)
    local id=SOUNDS and SOUNDS[warningSounds[ValidWarningSound(index)]]
    if id and type(PlaySound)=="function" then return pcall(PlaySound,id) end
    return false
end
local settingsMarks = {}
local languages={{"de","Deutsch"},{"en","English"}}
local styles={{"blue","Cyan"},{"parchment","Orange"},{"brown","Rot"},{"original","Violett"},{"muted","Grün"},{"mono","Schwarz / Weiß"}}
local function SettingName(options,key)
    for _,entry in ipairs(options) do
        if entry[1]==key then return entry[2] end
    end
    return options[1][2]
end
local function CloseSettings()
    pendingLanguage,pendingStyle=nil,nil
    pendingFoodRenewal=nil
    pendingSound,pendingSoundEnabled,pendingWarningEnabled=nil,nil,nil
    if settingsList then settingsList:SetHidden(true) end
    if settingsPanel then settingsPanel:SetHidden(true) end
end
local function OpenSettings()
    if not CanScroll() or scrollDragging then return end
    if type(RMS.savedVariables)~="table" then return end
    StopScrollDrag()
    CloseMenu()
    local function Art(parent,x,y,w,h,level,name)
        local t=CreateControl(parent,CT_TEXTURE)
        Place(t,parent,x,y,w,h)
        local asset = name
        if name == "Frame" or name == "Button" then asset = name.."B5" end
        t:SetTexture("RobusMatrixschrank/Textures/HDSettings"..asset..".dds")
        t:SetTextureCoords(0,1,0,1)
        t:SetColor(1,1,1,1)
        t:SetDrawLayer(DL_OVERLAY)
        t:SetDrawLevel(level)
        t:SetMouseEnabled(false)
        return t
    end
    local function Frame(parent,x,y,w,h,level,r,g,b,a)
        local c=CreateControl(parent,CT_BACKDROP)
        Place(c,parent,x,y,w,h)
        c:SetCenterColor(r,g,b,a)
        c:SetEdgeTexture(nil,1,1,2)
        c:SetEdgeColor(.20,.48,.68,1)
        c:SetDrawLayer(DL_OVERLAY)
        c:SetDrawLevel(level)
        c:SetMouseEnabled(false)
        return c
    end
    local function Text(parent,x,y,w,h,size,level,value,center)
        local c=Label(parent,x,y,w,h,size,center)
        c:SetDrawLevel(level)
        LocalText(c,value)
        return c
    end
    local function Action(parent,x,y,w,h,value,callback,level)
        local b=Button(parent,x,y,w,h,callback)
        b:SetDrawLevel(level)
        Art(b,0,0,w,h,level+1,"Button")
        local l=Text(b,8,0,w-16,h,22,level+2,value,true)
        return l
    end
    local function UpdateSelection()
        settingsLanguage:SetText(Tr(SettingName(languages,pendingLanguage)))
        settingsStyle:SetText(Tr(SettingName(styles,pendingStyle)))
        soundToggle:SetText(pendingSoundEnabled and (English() and "ON" or "AN") or (English() and "OFF" or "AUS"))
        warningToggle:SetText(pendingWarningEnabled and (English() and "ON" or "AN") or (English() and "OFF" or "AUS"))
        soundChoice:SetText(Tr("Warnton").." "..tostring(pendingSound))
        foodRenewalChoice:SetText(pendingFoodRenewal==0 and CPWord("Bei Ablauf","On expiry") or tostring(pendingFoodRenewal).." min")
        for _, mark in ipairs(settingsMarks) do
            local selected = mark.which == "language" and pendingLanguage or pendingStyle
            mark.control:SetHidden(mark.key ~= selected)
        end
    end
    if not settingsPanel then
        settingsPanel=CreateControl(window,CT_BACKDROP)
        Place(settingsPanel,window,0,0,WIDTH,HEIGHT)
        settingsPanel:SetCenterColor(0,0,0,.65)
        settingsPanel:SetDrawTier(DT_HIGH)
        settingsPanel:SetDrawLayer(DL_OVERLAY)
        settingsPanel:SetDrawLevel(230)
        settingsPanel:SetMouseEnabled(true)
        local box=Frame(settingsPanel,503,176,551,668,231,.02,.055,.09,1)
        box:SetMouseEnabled(true)
        Art(box,0,0,551,668,232,"Frame")
        Art(box,143,19,35,35,233,"Gear")
        Text(box,180,12,230,50,30,234,"Einstellungen",true)
        Action(box,490,17,40,40,"X",CloseSettings,233)
        Art(box,34,91,32,32,233,"Globe")
        Text(box,76,86,180,42,23,234,"Sprache",false)
        Art(box,34,155,32,32,233,"Palette")
        Text(box,76,150,180,42,23,234,"Stil (Farbthema)",false)
        local lists={}
        local function ToggleList(which)
            local target=lists[which]
            local wasOpen=not target:IsHidden()
            for _,list in pairs(lists) do list:SetHidden(true) end
            settingsList=nil
            if not wasOpen then target:SetHidden(false); settingsList=target end
        end
        settingsLanguage=Action(box,260,87,255,42,"",function() ToggleList("language") end,233)
        settingsStyle=Action(box,260,151,255,42,"",function() ToggleList("style") end,233)
        Art(box,485,98,20,20,236,"Arrow")
        Art(box,485,162,20,20,236,"Arrow")
        Text(box,76,289,180,42,23,234,"Warnton",false)
        soundToggle=Action(box,260,289,255,42,"",function()
            pendingSoundEnabled=not pendingSoundEnabled
            UpdateSelection()
        end,233)
        Text(box,76,225,180,42,23,234,"Warnfenster",false)
        warningToggle=Action(box,260,225,255,42,"",function()
            pendingWarningEnabled=not pendingWarningEnabled
            UpdateSelection()
        end,233)
        Text(box,76,353,180,42,23,234,"Tonauswahl",false)
        Action(box,260,353,45,42,"<",function()
            pendingSound=(pendingSound+3)%5+1
            UpdateSelection()
        end,233)
        soundChoice=Text(box,310,353,155,42,22,234,"",true)
        Action(box,470,353,45,42,">",function()
            pendingSound=pendingSound%5+1
            UpdateSelection()
        end,233)
        Action(box,260,417,255,45,"Vorhören",function()
            if not PlayWarningSound(pendingSound) then
                Report(English() and "Sound unavailable." or "Warnton nicht verfügbar.")
            end
        end,233)
        Action(box,24,417,220,45,"HUD Fenster",function() if RMS.ActiveHUD then CloseSettings(); RMS.ActiveHUD.OpenSettings() end end,233)
        Text(box,34,469,220,42,19,234,CPWord("Bufffood erneuern bei\nRestlaufzeit:","Renew buff food at\nremaining time:"),false)
        foodRenewalChoice=Action(box,260,469,255,42,"",function()
            for i,value in ipairs(foodRenewalOptions) do
                if value==pendingFoodRenewal then
                    pendingFoodRenewal=foodRenewalOptions[i%#foodRenewalOptions+1]
                    break
                end
            end
            UpdateSelection()
        end,233)
        releaseInfo=Text(box,24,533,503,28,18,234,"",true)
        apiInfo=Text(box,24,561,503,30,17,234,"",true)
        Action(box,150,602,251,45,"Anwenden",function()
            if not pendingLanguage or not pendingStyle then return end
            local prefs=RMS.savedVariables.hdPreferences
            if type(prefs)~="table" then prefs={} end
            prefs.language,prefs.style=pendingLanguage,pendingStyle
            prefs.warningSound,prefs.warningSoundEnabled=pendingSound,pendingSoundEnabled
            prefs.warningWindowEnabled=pendingWarningEnabled
            prefs.warningVolume=nil
            prefs.foodRenewalMinutes=pendingFoodRenewal
            RMS.savedVariables.hdPreferences=prefs
            activeStyle=ReadStyle()
            if closeStandard then closeStandard:SetHidden(false) end
            if closeBlue then closeBlue:SetHidden(true) end
            RefreshInteriors()
            for _,data in ipairs(placedControls) do ApplyPlacement(data) end
            RefreshMainSymbolStrip()
            if characterCover then characterCover:SetTexture(ThemePath("DesignTile8")) end
            if resizeArt then resizeArt:SetTexture("RobusMatrixschrank/Textures/CleanHandleResize.dds") end
            for i,texture in ipairs(themeTiles) do
                texture:SetTexture("RobusMatrixschrank/Textures/Clean_"..activeStyle..".dds")
            end
            if themeCover then themeCover:SetTexture(ThemePath("DesignTile3")) end
            RefreshHDAutomation()
            RefreshLanguage()
            CloseSettings()
            Refresh()
            Report("Einstellungen gespeichert.")
        end,233)
        Art(box,170,613,23,23,236,"Check")
        local function MakeList(which,options,y)
            local list=Frame(box,180,y,335,#options*37,240,.02,.035,.05,1)
            list:SetMouseEnabled(true)
            for i,entry in ipairs(options) do
                local key=entry[1]
                local rowButton=Button(list,0,(i-1)*37,335,37,function()
                    if which=="language" then pendingLanguage=key else pendingStyle=key end
                    UpdateSelection()
                    list:SetHidden(true)
                    settingsList=nil
                end)
                rowButton:SetDrawLevel(241)
                local bg=Frame(rowButton,0,0,335,37,242,.035,.055,.075,1)
                bg:SetEdgeColor(.16,.23,.29,1)
                local row=Text(rowButton,12,0,285,37,21,243,entry[2],which=="language")
                local check=Art(list,307,(i-1)*37+8,20,20,246,"Check")
                check:SetColor(.35,1,.12,1)
                settingsMarks[#settingsMarks+1]={which=which,key=key,control=check}
                if which=="style" then
                    row:ClearAnchors()
                    Place(row,row:GetParent(),82,0,220,37)
                    row:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                    Art(list,12,(i-1)*37+8,62,20,245,"Swatch"..i)
                end
            end
            list:SetHidden(true)
            lists[which]=list
        end
        MakeList("language",languages,130)
        MakeList("style",styles,195)
        settingsPanel:SetHandler("OnEffectivelyHidden",CloseSettings)
    end
    local saved=RMS.savedVariables.hdPreferences
    if type(saved)~="table" then saved={} end
    pendingLanguage=saved.language=="en" and "en" or "de"
    pendingStyle=saved.style or "original"
    pendingFoodRenewal=RMS.GetFoodRenewalMinutes()
    pendingSound=ValidWarningSound(saved.warningSound)
    pendingSoundEnabled=saved.warningSoundEnabled~=false
    pendingWarningEnabled=saved.warningWindowEnabled~=false
    local api,status=RMS.GetAPICompatibility()
    releaseInfo:SetText("Version "..RMS.version.."  |  API "..tostring(api or "?"))
    if status=="listed" then
        apiInfo:SetText(CPWord("API im Manifest eingetragen","API listed in manifest"))
        apiInfo:SetColor(.55,.9,.55,1)
    else
        apiInfo:SetText(CPWord("API-Kompatibilität noch ungeprüft","API compatibility not verified"))
        apiInfo:SetColor(1,.75,.3,1)
    end
    UpdateSelection()
    settingsPanel:SetHidden(false)
end

local function ClosePreview()
    HideActionTip()
    CloseHDRename()
    HideCPTip()
    CloseSettings()
    StopResetRefresh()
    StopScrollDrag()
    StopWindowInteraction()
    CloseMenu()

    if window then
        if ready then SaveWindowLayout() end
        window:SetHidden(true)
    end

    RMS.ReleaseSetupInput()
end

-- HD-FENSTER

local function CreatePreview()
    activeStyle=ReadStyle()
    scale=GetDefaultScale()
    local storage=GetLayoutStorage()

    if storage and ValidNumber(storage.scale) and storage.scale>0 then
        scale=Clamp(storage.scale,GetMinimumScale(),GetMaximumScale())
    end

    window=WM:CreateTopLevelWindow("RMSDesignPreviewWindow")
    window:SetDimensions(WIDTH*scale,HEIGHT*scale)
    window:SetDrawTier(DT_HIGH)
    window:SetDrawLayer(DL_OVERLAY)
    window:SetDrawLevel(100)
    window:SetClampedToScreen(true)
    window:SetMovable(false)
    window:SetMouseEnabled(true)
    window:SetHidden(true)

    RestoreWindowPosition()

    local backing=CreateControl(window,CT_BACKDROP)
    backing:SetAnchor(TOPLEFT,window,TOPLEFT,12,12)
    backing:SetAnchor(BOTTOMRIGHT,window,BOTTOMRIGHT,-12,-12)
    backing:SetCenterColor(0,0,0,1)
    backing:SetEdgeColor(0,0,0,0)
    backing:SetDrawLayer(DL_OVERLAY)
    backing:SetDrawLevel(100)
    backing:SetMouseEnabled(false)

    local texture=CreateControl(window,CT_TEXTURE)
    Place(texture,window,0,0,WIDTH,HEIGHT)
    themeTiles[1]=texture
    texture:SetTextureCoords(0,1,0,1)
    texture:SetColor(1,1,1,1)
    texture:SetTexture("RobusMatrixschrank/Textures/Clean_"..activeStyle..".dds")
    texture:SetDrawLayer(DL_OVERLAY)
    texture:SetDrawLevel(101)
    texture:SetMouseEnabled(false)

    -- The old name and arrow are baked into tile 8. Cover only its
    -- interior using a clean strip from the same themed texture.
    characterCover=CreateControl(window,CT_TEXTURE)
    Place(characterCover,window,WIDTH*3/4+125*WIDTH/4096,
        HEIGHT/2+825*HEIGHT/2048,720*WIDTH/4096,66*HEIGHT/2048)
    characterCover:SetTexture(ThemePath("DesignTile8"))
    characterCover:SetHidden(true)
    characterCover:SetDrawLayer(DL_OVERLAY)
    characterCover:SetDrawLevel(110)
    characterCover:SetMouseEnabled(false)
    characterLabel=Label(window,0.850*WIDTH,0.894*HEIGHT,0.093*WIDTH,0.061*HEIGHT,20,true)
    characterLabel:SetText(GetUnitName("player"))
    characterLabel:SetColor(1,1,1,1)
    characterLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    CreateHDAutomationButton()

    pageStripBackground=Background(window,630,190,297,43)
    pageStripBackground:SetHidden(true)
    raidLabel=Label(window,630,190,224,43,24,true)
    raidLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    local raidButton
    raidButton=Button(window,600,185,250,53,function()
        OpenPages(raidButton)
    end)
    Hint(raidButton,"Seite auswählen","Select page")

    local pageRename=Button(window,585,190,40,40,function() OpenHDRename(nil) end)
    pageRename:SetDrawLevel(126)
    local feather=CreateControl(pageRename,CT_TEXTURE)
    Place(feather,pageRename,0,0,40,40)
    feather:SetTexture("RobusMatrixschrank/Textures/HDRenameFeather.dds")
    feather:SetDrawLayer(DL_OVERLAY); feather:SetDrawLevel(127); feather:SetMouseEnabled(false)
    Hint(pageRename,"Seite umbenennen","Rename page")
    CreatePagePlus()
    CreateHDClickHint()
    CreateHDMainCategories()

    Background(window,650,256,218,34)
    pageLabel=Label(window,660,256,208,34,24,false)

    local pageButton
    pageButton=Button(window,638,247,282,54,function()
        OpenRaids(pageButton)
    end)
    Hint(pageButton,"Raid auswählen","Select trial")

    Hint(Button(window,40,240,65,65,function()
        ChangePage(-1)
    end),"Vorherige Seite","Previous page")

    Hint(Button(window,1450,240,65,65,function()
        ChangePage(1)
    end),"Nächste Seite","Next page")

    local scrollArea=CreateControl(window,CT_CONTROL)

    Place(scrollArea,window,30,310,1490,460)
    scrollArea:SetDrawLayer(DL_OVERLAY)
    scrollArea:SetDrawLevel(115)
    scrollArea:SetMouseEnabled(true)

    scrollArea:SetHandler("OnMouseWheel",function(_,delta)
        ScrollSetups(delta)
    end)

    local leftSlots={
        {124,183},{190,248},{255,314},
        {320,379},{385,445},{452,511}
    }

    local rightSlots={
        {888,948},{954,1013},{1020,1080},
        {1086,1146},{1152,1212},{1219,1279}
    }

    local slotRows={
        {{397,455},{462,519}},
        {{627,685},{692,750}}
    }

    for i=1,4 do
        local right=i%2==0
        local lower=i>2
        local x=right and 815 or 42
        local y=lower and 556 or 326
        local columns=right and rightSlots or leftSlots
        local rows=slotRows[lower and 2 or 1]

        local card={
            skills={},setupIndex=nil,setupReference=nil
        }

        cards[i]=card

        Background(window,x,y,425,48)
        -- 22.8.24p: mask the exposed baked-in number fragment on right cards.
        if right then Background(window,x-9,y+13,10,28) end

        -- Platz fuer Papierkorb reservieren.
                card.name=Label(window,x+8,y,365,48,28,false)
        card.namePlacement=placedControls[#placedControls]

        CreateResetButton(card,x,y)
        CreateHDDeleteButton(card,x,y)
CreateHDApplyButton(card,x,y)
        CreateHDRenameButton(card,x,y)
        card.categoryButtons=CreateCategoryButtons(i,right,lower)
        CreateStatusIcons(card,right,rows)

        for row=1,2 do
            card.skills[row]={}
            local y1,y2=rows[row][1],rows[row][2]

            for column=1,6 do
                local x1,x2=columns[column][1],columns[column][2]

                local background=Background(
                    window,x1,y1,x2-x1,y2-y1)
                local placement=placedControls[#placedControls]
                placement.gridRect={SharedGridRect(right,lower,row,column)}
                ApplyPlacement(placement)

                local icon=CreateControl(background,CT_TEXTURE)

                icon:SetAnchorFill(background)
                icon:SetTextureCoords(0,1,0,1)
                icon:SetColor(1,1,1,1)
                icon:SetDrawLayer(DL_OVERLAY)
                icon:SetDrawLevel(111)
                icon:SetMouseEnabled(false)
                icon:SetHidden(true)

                local cardIndex, skillRow, skillColumn=i,row,column
                icon:SetDrawLevel(126)
                background:SetMouseEnabled(true)
                background:SetHandler("OnMouseEnter",function()
                    local ok=pcall(ShowCPTip,cardIndex,false,false,false,skillRow,skillColumn)
                    if not ok then HideCPTip() end
                end)
                background:SetHandler("OnMouseExit",HideCPTip)
                background:SetHandler("OnMouseWheel",function(_,delta) HideCPTip(); ScrollSetups(delta) end)
                local function valid()
                    local c=cards[cardIndex]
                    return c and c.setupIndex and c.setupReference==RMS.GetSetup(c.setupIndex) and c.raidKey==RaidKey()
                end
                local function receive()
                    if valid() and RMS.ReceiveTemporarySkill(cards[cardIndex].setupIndex,skillRow,skillColumn) then HideCPTip(); Refresh() end
                end
                background:SetHandler("OnReceiveDrag",receive)
                background:SetHandler("OnMouseDown",function(_,button)
                    if button==MOUSE_BUTTON_INDEX_LEFT and type(GetCursorAbilityId)=="function" and (GetCursorAbilityId() or 0)>0 then receive() end
                end)
                background:SetHandler("OnMouseUp",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then receive() end end)
                background:SetHandler("OnDragStart",function(_,button)
                    if button~=MOUSE_BUTTON_INDEX_LEFT or not valid() then return end
                    local c=cards[cardIndex]
                    local index,original=c.setupIndex,c.setupReference
                    if RMS.GetSetupAbility(index,skillRow,skillColumn)<=0 then return end
                    HideCPTip()
                    EVENT_MANAGER:UnregisterForUpdate("RMSSkillDrag")
                    EVENT_MANAGER:RegisterForUpdate("RMSSkillDrag",50,function()
                        if IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then return end
                        EVENT_MANAGER:UnregisterForUpdate("RMSSkillDrag")
                        if not valid() or c.setupIndex~=index or c.setupReference~=original or window:IsHidden() then return end
                        if MouseIsOver(window) then return end
                        if RMS.SetTemporarySkill(index,skillRow,skillColumn,{id=0,name="",texture="",actionType=0,crafted=false}) then Refresh() end
                    end)
                end)
                card.skills[row][column]=icon
            end
        end
    end

    CreateScrollBar()
    Hint(Button(window,52,902,84,62,OpenSettings),"Einstellungen","Settings")
    Hint(Button(window,715,799,130,70,AddSetup),"Neues Setup hinzufügen","Add new setup")
    closeStandard=Hint(Button(window,1480,20,55,55,ClosePreview),"Fenster schließen","Close window")
    closeBlue=Hint(Button(window,1443,61,65,66,ClosePreview),"Fenster schließen","Close window")
    closeStandard:SetHidden(false)
    closeBlue:SetHidden(true)
    local function static(x,y,w,h,text,size)
        local l=Label(window,x*WIDTH/900,y*HEIGHT/515,w*WIDTH/900,h*HEIGHT/515,size,true)
        l:SetText(text); l:SetColor(1,1,1,1); l:SetDrawLevel(119)
        return l
    end
    static(857,12,30,28,"X",30)
    static(20,112,28,20,"<",24); static(850,112,28,20,">",24)
    static(415,381,71,34,"+",42)
    local gear=CreateControl(window,CT_TEXTURE)
    Place(gear,window,0.043*WIDTH,0.906*HEIGHT,0.034*WIDTH,0.038*HEIGHT)
    gear:SetTexture("RobusMatrixschrank/Textures/HDSettingsGear.dds")
    gear:SetDrawLayer(DL_OVERLAY); gear:SetDrawLevel(119); gear:SetMouseEnabled(false)
    for _,x in ipairs({18,455}) do for _,y in ipairs({137,262}) do
        static(x+12,y+43,46,26,"Bar 1",20)
        static(x+12,y+75,46,26,"Bar 2",20)
    end end
    CreateWindowInteraction()

    ready=true
end

-- FENSTER OEFFNEN UND SCHLIESSEN

function RMS.ToggleDesignPreview()
    local success,err=pcall(function()

        if not ready then
            if window then
                Report("Fensteraufbau fehlgeschlagen. Bitte UI neu laden.")
                return
            end
            CreatePreview()
        end

        if window:IsHidden() then

            local x=window:GetLeft()-GuiRoot:GetLeft()
            local y=window:GetTop()-GuiRoot:GetTop()

            local newScale=Clamp(scale,
                GetMinimumScale(),GetMaximumScale())

            if newScale~=scale then
                ApplyWindowScale(newScale,x,y)
            else
                SetWindowPosition(x,y)
            end

            Refresh()
            window:SetHidden(false)
            RMS.OpenSetupInput()
            StartResetRefresh()

        else
            ClosePreview()
        end
    end)

    if not success then
        ClosePreview()
        Report("|cFF3333Vorschaufehler: "..tostring(err).."|r")
    end
end

EVENT_MANAGER:RegisterForEvent("RMS_DesignPreview_AddonLoaded_1", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_DesignPreview_AddonLoaded_1", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent(
        "RMSHDPreviewDeactivate",
        EVENT_PLAYER_DEACTIVATED,
        function()
            StopResetRefresh()
            StopScrollDrag()
            StopWindowInteraction()

            if window and not window:IsHidden() then
                ClosePreview()
            end
        end
    )
end)

-- DATEIENDE
-- SCHRITT 22.8.7
-- SCHRITT 22.8.10a2: Optische Seitenbuttons und bereinigte Fussleiste

-- 22.8.18: independent HUD warning, also visible with matrix closed.
local warningWindow, warningLabel
local warningSerial=0
local function HideSetupWarning()
    warningSerial=warningSerial+1
    if warningWindow then warningWindow:SetHidden(true) end
end
local function DisplaySetupLoadWarning()
    local prefs=RMS.savedVariables and RMS.savedVariables.hdPreferences
    if type(prefs)~="table" then prefs={} end
    if prefs.warningWindowEnabled==false then
        HideSetupWarning()
        if prefs.warningSoundEnabled~=false then PlayWarningSound(prefs.warningSound) end
        return
    end
    if not warningWindow then
        warningWindow=WM:CreateTopLevelWindow("RMSHDSetupLoadWarning")
        warningWindow:SetDrawTier(DT_HIGH)
        warningWindow:SetDrawLayer(DL_OVERLAY)
        warningWindow:SetDrawLevel(500)
        warningWindow:SetMouseEnabled(false)
        local art=CreateControl(warningWindow,CT_TEXTURE)
        art:SetDrawLayer(DL_OVERLAY)
        art:SetDrawLevel(1)
        art:SetAnchorFill(warningWindow)
        art:SetTexture("RobusMatrixschrank/Textures/HDSetupWarning.dds")
        art:SetMouseEnabled(false)
        warningLabel=CreateControl(warningWindow,CT_LABEL)
        warningLabel:SetDrawLayer(DL_OVERLAY)
        warningLabel:SetDrawLevel(2)
        warningLabel:SetColor(1,.94,.9,1)
        warningLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        warningLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        warningLabel:SetMouseEnabled(false)
    end
    local w=math.min(850,GuiRoot:GetWidth()*.86)
    local h=w/4
    warningWindow:SetDimensions(w,h)
    warningWindow:ClearAnchors()
    warningWindow:SetAnchor(TOP,GuiRoot,TOP,0,GuiRoot:GetHeight()*.19)
    warningLabel:ClearAnchors()
    warningLabel:SetAnchor(TOPLEFT,warningWindow,TOPLEFT,w*.19,h*.15)
    warningLabel:SetAnchor(BOTTOMRIGHT,warningWindow,BOTTOMRIGHT,-w*.06,-h*.15)
    warningLabel:SetFont("$(BOLD_FONT)|"..math.max(18,math.floor(w/29)).."|soft-shadow-thick")
    warningLabel:SetText(English() and "Failed to load setup" or "Setup konnte nicht geladen werden")
    warningSerial=warningSerial+1
    local serial=warningSerial
    warningWindow:SetHidden(false)
    if prefs.warningSoundEnabled~=false then PlayWarningSound(prefs.warningSound) end
    zo_callLater(function() if serial==warningSerial then HideSetupWarning() end end,5000)
end
-- 22.8.19a: defer notification until the gameplay HUD is visible after travel.
local warningRequest=0
function RMS.ShowSetupLoadWarning()
    warningRequest=warningRequest+1
    local request=warningRequest
    local function TryDisplay(attempt)
        if request~=warningRequest then return end
        local hudVisible=true
        if SCENE_MANAGER and type(SCENE_MANAGER.IsShowing)=="function" then
            hudVisible=SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
        end
        -- An open matrix is also a valid place for the manual warning.
        if hudVisible or (window and not window:IsHidden()) then
            local ok,err=pcall(DisplaySetupLoadWarning)
            if not ok then Report("HD-Warnanzeige: "..tostring(err)) end
        elseif attempt<120 then
            zo_callLater(function() TryDisplay(attempt+1) end,250)
        end
    end
    TryDisplay(0)
end
EVENT_MANAGER:RegisterForEvent("RMS_DesignPreview_AddonLoaded_2", EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= RMS.name then return end
    EVENT_MANAGER:UnregisterForEvent("RMS_DesignPreview_AddonLoaded_2", EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:RegisterForEvent("RMSHDWarningDeactivate",EVENT_PLAYER_DEACTIVATED,function()
        warningRequest=warningRequest+1
        HideSetupWarning()
    end)
end)

-- Inventory extension: isolated keyboard backpack row marker.
;(function()
    local R = RobusMatrixschrank
    local markers = setmetatable({}, {__mode="k"})
    local index, worn = {}, {}
    local stats = {}
    local tip, tipArt, tipText, owner, track, thumb, up, down, header
    local rows, offset, visible, maxOffset = {}, 0, 1, 0
    local dragY, dragOffset, outsideSince
    local function over(control)
        if not control or control:IsHidden() then return false end
        local x,y=GetUIMousePosition()
        return x>=control:GetLeft() and x<=control:GetRight() and y>=control:GetTop() and y<=control:GetBottom()
    end
    local function render()
        offset=math.max(0,math.min(maxOffset,math.floor(offset+.5)))
        local out={}
        for i=offset+1,math.min(#rows,offset+visible) do out[#out+1]=rows[i] end
        tipText:SetText(table.concat(out,"\n"))
        if maxOffset>0 then
            local h=math.max(18,track:GetHeight()*visible/#rows)
            thumb:SetDimensions(12,h)
            thumb:ClearAnchors()
            thumb:SetAnchor(TOP,track,TOP,0,(track:GetHeight()-h)*offset/maxOffset)
        end
    end
    local function wheel(_,delta) offset=offset-delta*3; render() end
    local function scrollBy(n) offset=offset+n; render() end
    local function hideTip()
        owner=nil
        dragY=nil; outsideSince=nil
        EVENT_MANAGER:UnregisterForUpdate("RMSRoboTipHover")
        if tip then tip:SetHidden(true) end
    end
    local function checked(row,data)
        stats.rows=(stats.rows or 0)+1
    end
    local function en()
        local p=R.savedVariables and R.savedVariables.hdPreferences
        return p and p.language=="en"
    end
    local function uid(bag,slot)
        if bag==nil or slot==nil then return nil end
        local id=GetItemUniqueId(bag,slot)
        if id then local s=Id64ToString(id); if s~="0" and s~="" then return s end end
    end
    local function rebuild()
        local nextIndex,nextWorn={},{}
        for _,raid in ipairs(R.GetRaidDatabase() or {}) do
            for _,page in ipairs(R.GetRaidPages(raid.storageKey) or {}) do
                local name=page.name or ""
                if en() then name=name:gsub("^Seite (%d+)$","Page %1") end
                if page.rmsCustomName and page.rmsCustomName~="" then name=name.." – "..page.rmsCustomName end
                for setupIndex,setup in ipairs(page.setups or {}) do
                    local setupName=setup.name or ""
                    local bossName=page.protectedSetupNames and page.protectedSetupNames[setupIndex]
                    if bossName and bossName~="Trash" then
                        local bossNumber
                        for n,boss in ipairs(raid.bosses or {}) do if boss==bossName then bossNumber=n; break end end
                        if bossNumber then setupName="Boss "..bossNumber.." – "..bossName..(setupName~=bossName and (" / "..setupName) or "") end
                    end
                    local seen={}
                    for _,item in pairs(setup.equipment or {}) do
                        local id=type(item)=="table" and not item.empty and item.uniqueId
                        if type(id)=="string" and id~="" and id~="0" and not seen[id] then
                            seen[id]=true
                            nextIndex[id]=nextIndex[id] or {}
                            table.insert(nextIndex[id],{raid=(raid.name or raid.storageKey):gsub("[,^]in$", ""), page=name, setup=setupName})
                        end
                    end
                end
            end
        end
        for _,s in ipairs(R.equipmentSlots or {}) do local id=uid(BAG_WORN,s.slot); if id then nextWorn[id]=true end end
        index,worn=nextIndex,nextWorn
        stats.saved=0
        for _ in pairs(index) do stats.saved=stats.saved+1 end
    end
    local function update(row,data)
        checked(row,data)
        if type(data)=="table" and type(data.data)=="table" then data=data.data end
        if type(data)~="table" or type(data.slotIndex)~="number" then
            if markers[row] then markers[row]:SetHidden(true) end
            return
        end
        local marker=markers[row]
        if not marker then
            marker=WINDOW_MANAGER:CreateControl(nil,row,CT_LABEL)
            marker:SetFont("ZoFontGameSmall")
            marker:SetColor(1,.78,.28,1)
            marker:SetText("Robo")
            marker:SetDimensions(30,18)
            marker:SetFont("$(BOLD_FONT)|12|soft-shadow-thick")
            marker:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            marker:SetAnchor(LEFT,row,LEFT,27,0)
            marker:SetDrawTier(DT_HIGH)
            marker:SetDrawLayer(DL_OVERLAY)
            marker:SetDrawLevel(150)
            marker:SetMouseEnabled(true)
            marker:SetHandler("OnMouseEnter",function(self)
                local ok=pcall(function()
                    if owner==self and tip and not tip:IsHidden() then return end
                    rebuild()
                    local id=self.roboId
                    if not id or not index[id] then return end
                    if not tip then
                        tip=WM:CreateTopLevelWindow("RMSRoboInventoryTooltip")
                        tip:SetDrawTier(DT_HIGH)
                        tip:SetDrawLayer(DL_OVERLAY)
                        tip:SetDrawLevel(260)
                        tip:SetClampedToScreen(true)
                        tip:SetMouseEnabled(true)
                        tip:SetHandler("OnMouseWheel",wheel)
                        local bg=CreateControl(tip,CT_BACKDROP)
                        bg:SetAnchor(TOPLEFT,tip,TOPLEFT,8,8)
                        bg:SetAnchor(BOTTOMRIGHT,tip,BOTTOMRIGHT,-8,-8)
                        bg:SetCenterColor(.067,.075,.11,1)
                        bg:SetEdgeColor(0,0,0,0)
                        bg:SetMouseEnabled(false)
                        local function framePart(name)
                            local part=CreateControl(tip,CT_TEXTURE)
                            part:SetTexture("RobusMatrixschrank/Textures/Robo24"..name..".dds")
                            part:SetDrawLayer(DL_OVERLAY); part:SetDrawLevel(1); part:SetMouseEnabled(false)
                            return part
                        end
                        local function corner(name, anchor)
                            local part=framePart(name); part:SetDimensions(24,24); part:SetAnchor(anchor,tip,anchor,0,0)
                        end
                        local function edge(name,a,b,x1,y1,x2,y2)
                            local part=framePart(name); if name=="Top" or name=="Bottom" then part:SetHeight(8) else part:SetWidth(8) end; part:SetAnchor(a,tip,a,x1,y1); part:SetAnchor(b,tip,b,x2,y2)
                        end
                        edge("Top",TOPLEFT,TOPRIGHT,24,0,-24,0)
                        edge("Bottom",BOTTOMLEFT,BOTTOMRIGHT,24,0,-24,0)
                        edge("Left",TOPLEFT,BOTTOMLEFT,0,24,0,-24)
                        edge("Right",TOPRIGHT,BOTTOMRIGHT,0,24,0,-24)
                        corner("TL",TOPLEFT); corner("TR",TOPRIGHT); corner("BL",BOTTOMLEFT); corner("BR",BOTTOMRIGHT)
                        tipText=CreateControl(tip,CT_LABEL)
                        tipText:SetAnchor(TOPLEFT,tip,TOPLEFT,18,70)
                        tipText:SetDrawLayer(DL_OVERLAY)
                        tipText:SetDrawLevel(2)
                        tipText:SetMouseEnabled(false)
                        tipText:SetVerticalAlignment(TEXT_ALIGN_TOP)
                        header=CreateControl(tip,CT_LABEL)
                        header:SetAnchor(TOPLEFT,tip,TOPLEFT,18,14)
                        header:SetFont("$(BOLD_FONT)|16|soft-shadow-thick")
                        header:SetDrawLayer(DL_OVERLAY); header:SetDrawLevel(2)
                        header:SetMouseEnabled(false)
                        track=CreateControl(tip,CT_BACKDROP)
                        track:SetCenterColor(.10,.08,.04,1)
                        track:SetEdgeTexture(nil,1,1,1); track:SetEdgeColor(.65,.48,.18,1)
                        track:SetDrawLayer(DL_OVERLAY); track:SetDrawLevel(3); track:SetMouseEnabled(true)
                        thumb=CreateControl(track,CT_BACKDROP)
                        thumb:SetCenterColor(.78,.53,.18,1); thumb:SetEdgeTexture(nil,1,1,1); thumb:SetEdgeColor(1,.83,.4,1)
                        local thumbArt=CreateControl(thumb,CT_TEXTURE)
                        thumbArt:SetAnchorFill(thumb); thumbArt:SetTexture("RobusMatrixschrank/Textures/RoboGoldThumb.dds"); thumbArt:SetDrawLayer(DL_OVERLAY); thumbArt:SetDrawLevel(5); thumbArt:SetMouseEnabled(false)
                        thumb:SetDrawLayer(DL_OVERLAY); thumb:SetDrawLevel(4); thumb:SetMouseEnabled(true)
                        thumb:SetHandler("OnMouseDown",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then local _,y=GetUIMousePosition(); dragY=y; dragOffset=offset end end)
                        thumb:SetHandler("OnMouseUp",function() dragY=nil end)
                        track:SetHandler("OnMouseDown",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then local _,y=GetUIMousePosition(); local travel=track:GetHeight()-thumb:GetHeight(); if travel>0 then offset=(y-track:GetTop()-thumb:GetHeight()/2)/travel*maxOffset; render() end end end)
                        track:SetHandler("OnMouseWheel",wheel); thumb:SetHandler("OnMouseWheel",wheel)
                        local function arrow(text,step)
                            local b=CreateControl(tip,CT_TEXTURE)
                            b:SetTexture("RobusMatrixschrank/Textures/RoboArrow"..text..".dds")
                            b:SetDimensions(20,22)
                            b:SetDrawLayer(DL_OVERLAY); b:SetDrawLevel(5); b:SetMouseEnabled(true)
                            b:SetHandler("OnMouseDown",function(_,button) if button==MOUSE_BUTTON_INDEX_LEFT then scrollBy(step) end end)
                            b:SetHandler("OnMouseWheel",wheel)
                            return b
                        end
                        up=arrow("Up",-1); down=arrow("Down",1)

                    end
                    local colors={mono={1,1,1},original={.72,.47,.86},bronze={.65,.43,.24},rainbow={.65,.48,.85},parchment={.82,.74,.53},muted={.35,.65,.55},brown={.65,.39,.22},blue={.35,.68,.95}}
                    local p=R.savedVariables and R.savedVariables.hdPreferences
                    local c=colors[(p and p.style) or activeStyle] or colors.original
                    local status=worn[id] and (en() and "|c55FF88Currently equipped|r" or "|c55FF88Aktuell ausgerüstet|r") or (en() and "|cFF5555Not equipped|r" or "|cFF5555Nicht ausgerüstet|r")
                    local w=math.min(520,GuiRoot:GetWidth()*.42)
                    header:SetDimensions(w-36,48)
                    header:SetText("|cFFD166Robus´Matrixschrank|r  ("..#index[id]..")\n"..status)
                    tipText:SetFont("$(BOLD_FONT)|16|soft-shadow-thick")
                    tipText:SetDimensions(w-60,0)
                    rows={}
                    local lastRaid,lastPage
                    -- Split long entries into measured visual lines so scrolling never clips text.
                    local function addLine(text, color)
                        local line=""
                        local function styled(v) return color and ("|c"..color..v.."|r") or v end
                        for word in text:gmatch("%S+") do
                            local candidate=line=="" and word or line.." "..word
                            tipText:SetText(styled(candidate))
                            if line~="" and tipText:GetTextHeight()>24 then rows[#rows+1]=styled(line); line=word else line=candidate end
                        end
                        if line~="" then rows[#rows+1]=styled(line) end
                    end
                    for _,entry in ipairs(index[id]) do
                        if entry.raid~=lastRaid then addLine(entry.raid,"FFD166"); lastRaid=entry.raid; lastPage=nil end
                        if entry.page~=lastPage then addLine(entry.page,"D5C6A0"); lastPage=entry.page end
                        addLine("• "..entry.setup)
                    end
                    tipText:SetText("Ag\nAg")
                    local lineHeight=math.max(20,math.ceil(tipText:GetTextHeight()/2)+2)
                    visible=math.max(1,math.floor((GuiRoot:GetHeight()*.75-92)/lineHeight))
                    visible=math.min(visible,#rows)
                    maxOffset=math.max(0,#rows-visible); offset=0
                    local h=92+visible*lineHeight
                    tip:SetDimensions(w,h)
                    tip:ClearAnchors()
                    tip:SetAnchor(RIGHT,self,LEFT,-8,0)
                    up:ClearAnchors(); up:SetAnchor(TOPRIGHT,tip,TOPRIGHT,-12,65)
                    down:ClearAnchors(); down:SetAnchor(BOTTOMRIGHT,tip,BOTTOMRIGHT,-12,-12)
                    track:ClearAnchors(); track:SetAnchor(TOP,up,BOTTOM,0,0); track:SetAnchor(BOTTOM,down,TOP,0,0); track:SetWidth(14)
                    for _,control in ipairs({up,down,track,thumb}) do control:SetHidden(maxOffset==0) end
                    owner=self; outsideSince=nil; dragY=nil
                    tip:SetHidden(false); render()
                    EVENT_MANAGER:UnregisterForUpdate("RMSRoboTipHover")
                    EVENT_MANAGER:RegisterForUpdate("RMSRoboTipHover",30,function()
                        if not owner or owner:IsHidden() then hideTip(); return end
                        if dragY then
                            if type(IsMouseButtonDown)=="function" and not IsMouseButtonDown(MOUSE_BUTTON_INDEX_LEFT) then dragY=nil else
                                local _,y=GetUIMousePosition(); local travel=track:GetHeight()-thumb:GetHeight()
                                if travel>0 then offset=dragOffset+(y-dragY)*maxOffset/travel; render() end
                            end
                        end
                        if dragY or over(owner) or over(tip) then outsideSince=nil else
                            outsideSince=outsideSince or GetFrameTimeMilliseconds()
                            if GetFrameTimeMilliseconds()-outsideSince>450 then hideTip() end
                        end
                    end)
                end)
                if not ok then hideTip() end
            end)
            marker:SetHandler("OnMouseExit",function() end)
            markers[row]=marker
        end
        local id=data and uid(data.bagId or BAG_BACKPACK,data.slotIndex)
        if id then stats.ids=(stats.ids or 0)+1 end
        if id and index[id] then stats.matches=(stats.matches or 0)+1 end
        if owner==marker and marker.roboId~=id then hideTip() end
        marker.roboId=id
        marker:SetHidden(not (id and index[id]))
    end
    -- Hook the actual scroll-list row setup, preserving existing callbacks.
    local hooked=setmetatable({}, {__mode="k"})
    local active=setmetatable({}, {__mode="k"})
    local function refresh()
        local inv=PLAYER_INVENTORY and PLAYER_INVENTORY.inventories and PLAYER_INVENTORY.inventories[INVENTORY_BACKPACK]
        local list=(inv and inv.listView) or ZO_PlayerInventoryList
        if not list then stats.list="fehlt"; return end
        stats.list="OK"
        if not list:IsHidden() then rebuild() end
        for _,dt in pairs(list.dataTypes or {}) do
            if type(dt)=="table" and type(dt.setupCallback)=="function" and dt.setupCallback~=hooked[dt] then
                local original=dt.setupCallback
                local wrapper=function(row,data,...)
                    original(row,data,...)
                    active[row]=data
                    local ok,err=pcall(update,row,data); if not ok then stats.err=tostring(err) end
                end
                dt.setupCallback=wrapper
                hooked[dt]=wrapper
            end
        end
        if list:IsHidden() then hideTip(); return end
        for row,data in pairs(active) do
            if not row:IsHidden() then local ok,err=pcall(update,row,data); if not ok then stats.err=tostring(err) end end
        end
        for _,entry in pairs(list.data or {}) do
            if type(entry)=="table" and entry.control and not entry.control:IsHidden() then
                local ok,err=pcall(update,entry.control,entry.data); if not ok then stats.err=tostring(err) end
            end
        end
    end
    EVENT_MANAGER:RegisterForEvent("RMS_DesignPreview_AddonLoaded_3", EVENT_ADD_ON_LOADED, function(_, addonName)
        if addonName ~= RMS.name then return end
        EVENT_MANAGER:UnregisterForEvent("RMS_DesignPreview_AddonLoaded_3", EVENT_ADD_ON_LOADED)
        EVENT_MANAGER:RegisterForUpdate("RoboInventoryRefresh",1500,function()
            stats={}
            local ok,err=pcall(refresh)
            if not ok then stats.err=tostring(err) end
        end)
    end)
end)()
