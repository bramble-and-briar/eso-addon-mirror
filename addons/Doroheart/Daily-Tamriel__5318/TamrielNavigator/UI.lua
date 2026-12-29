local TN = TamrielNavigator
local math, table = math, table
local L, UI = TN.L, {}
TN.UI = UI

local options = { includePossible = false }
-- Ignore old category preferences when running against the 0.2.2 optimizer.
local dailyWeights = {daily=1, quest=0, skyshard=0, treasure=0, other=0}

local possibleButton, hideBlockedButton, window, scroll, content, showTarget, skipButton, selected, manualID
local rows = {}
local mode="route"
local tabRoute,tabDaily,tabWeekly,tabHelp,tabSettings,allButton,noneButton,refreshButton,stopButton,groundButton,colorButton
local width,right = 820,190
local sectionTitle,settingsTip,lockButton,activeNav
local reportButton,reportModeButton,reportBackButton,reportInfo,reportBox,reportEdit
local reportPlain,reportCode,reportPreview
local reportScroll,reportContent,reportRead
local settingsFragment,settingsActive,registeredSettings,popupShown
local function place(control, parent, x, y, w, h)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(w, h)
    return control
end

local function label(parent, font)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    control:SetFont(font)
    return control
end

local function button(name, x, y, w, text, callback)
    local b = WINDOW_MANAGER:CreateControlFromVirtual("TamrielNavigator" .. name, window, "ZO_DefaultButton")
    place(b, window, x, y, w, 30)
    b:SetFont("ZoFontGame")
    b:SetText(text)
    b:SetHandler("OnClicked", callback)
    return b
end

local summaryLabel
local function setSummary(value)
    local h=TN.FitText(summaryLabel,value,585)
    summaryLabel:SetHeight(h)
    if scroll then
        local y=116+h+6
        scroll:ClearAnchors()
        place(scroll,window,right+16,y,588,math.max(160,492-y))
    end
end
local function refresh(keepScroll)
    if mode=="report" then return end
    if mode=="help" then UI.RenderHelp(keepScroll==true);return end
    if mode=="settings" then UI.RenderSettings();return end
    if TN.saved then
        TN.saved.unlimited = true
        TN.saved.budgetMinutes = nil
        TN.saved.includePossible = options.includePossible
    end
    local request = {includePossible = options.includePossible, unlimited = true, weights = dailyWeights}
    local plan, snapshot = TN.Refresh(request)
    if mode=="route" then UI.Render(plan,snapshot,keepScroll==true) else UI.RenderPreferences(snapshot,keepScroll==true) end
end

local function pickup(g)
    return g.dailySource == "giver" and g.dailyStatus == "pickup"
end

local function targetLabel(row)
    return L(row and TN.Access.Blocked(row.goal) and "accessPreview" or "startRoute")
end

local function selectRow(row)
    if selected then selected:SetColor(0.94, 0.94, 0.94, 1) end
    selected = row
    if row then row:SetColor(0.46, 0.92, 0.86, 1) end
    showTarget:SetText(targetLabel(row))
    showTarget:SetEnabled(row ~= nil)
    if skipButton then skipButton:SetEnabled(row ~= nil) end
end

function UI.Close()
    if mode=="report" then UI.ClearReport();mode="settings" end
    if settingsActive then
        UI.ExitSettings()
        if SCENE_MANAGER.ShowBaseScene then SCENE_MANAGER:ShowBaseScene()
        elseif SCENE_MANAGER.Hide then SCENE_MANAGER:Hide("gameMenuInGame") end
    else
        popupShown=false
        SCENE_MANAGER:HideTopLevel(window)
    end
end

function UI.Init()
    if window then return end
    if TN.saved and type(TN.saved.includePossible)=="boolean" then options.includePossible=TN.saved.includePossible end
    window = WINDOW_MANAGER:CreateTopLevelWindow("TamrielNavigatorPanel")
    window:SetHidden(true)
    SCENE_MANAGER:RegisterTopLevel(window, true)
    window:SetDimensions(width, 550)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    window:SetClampedToScreen(true)
    window:SetMouseEnabled(true)
    window:SetMovable(false)
    if TN.WindowDrag then TN.WindowDrag.Restore(window,"menuPosition") end
    local bg = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    bg:SetAnchorFill(window)
    bg:SetCenterColor(0.025, 0.031, 0.036, 0.94)
    bg:SetEdgeColor(0.48, 0.42, 0.31, .9)
    bg:SetEdgeTexture(nil, 1, 1, 1, 0)
    place(label(window,"ZoFontWinH2"),window,18,8,186,38):SetText("Daily Tamriel")
    local versionLabel=place(label(window,"ZoFontGame"),window,19,40,164,22)
    versionLabel:SetText(TN.version);versionLabel:SetColor(.65,.7,.73,1)
    local separator=WINDOW_MANAGER:CreateControl(nil,window,CT_BACKDROP)
    place(separator,window,181,64,1,466);separator:SetCenterColor(.54,.46,.32,.7)
    sectionTitle=place(label(window,"ZoFontWinH2"),window,right+18,11,545,44)
    sectionTitle:SetColor(1,.93,.8,1)
    local dragHeader=WINDOW_MANAGER:CreateControl("DailyTamrielMenuDrag",window,CT_CONTROL or CT_LABEL)
    place(dragHeader,window,8,0,171,61)
    if TN.WindowDrag then TN.WindowDrag.Attach(window,dragHeader,"menuPosition",function()return settingsActive==true end) end
    groundButton=button("GroundToggle",right+13,150,284,L("groundOn"),function()
        if TN.Ground then
            TN.Ground.SetEnabled(not TN.Ground.IsEnabled())
            groundButton:SetText(L(TN.Ground.IsEnabled() and "groundOn" or "groundOff"))
        end
    end)
    colorButton=button("GroundColor",right+313,150,284,L("groundColor"),function()
        if not TN.Ground then return end
        local r,g,b=TN.Ground.GetColor()
        if COLOR_PICKER and type(COLOR_PICKER.Show)=="function" then
            COLOR_PICKER:Show(function(nr,ng,nb) TN.Ground.SetColor(nr,ng,nb) end,r,g,b,1)
        else
            local palette={{1,.77,.25},{.25,1,.6},{.35,.72,1},{1,.35,.7},{1,1,1}}
            local index=1
            for i,c in ipairs(palette) do if math.abs(r-c[1])+math.abs(g-c[2])+math.abs(b-c[3])<.01 then index=i%#palette+1;break end end
            TN.Ground.SetColor(unpack(palette[index]))
        end
    end)
    if TN.Ground then groundButton:SetText(L(TN.Ground.IsEnabled() and "groundOn" or "groundOff")) end
    button("Close", right+569, 8, 48, "X", UI.Close)
    refreshButton=button("Refresh", right+13, 505, 133, L("refresh"), refresh)
    summaryLabel = place(label(window, "ZoFontGame"), window, right+18, 116, 585, 28)
    summaryLabel:SetColor(1, 0.8, 0.48, 1)
    stopButton=button("Stop", right+478, 505, 129, L("stopRoute"), function()
        if TN.Guide then TN.Guide.Stop() end
    end)
    skipButton=button("Skip", right+300, 505, 168, L("skipQuest"), function()
        if selected and TN.Skip and TN.Skip(selected.goal) then
            refresh()
        end
    end)
    possibleButton = button("Possible", right+13, 81, 594, "", function()
        options.includePossible = not options.includePossible
        refresh()
    end)
    tabRoute=button("TabRoute",13,80,163,L("tabRoute"),function() UI.SetTab("route") end)
    tabDaily=button("TabDaily",13,119,163,L("tabDaily"),function() UI.SetTab("daily") end)
    tabWeekly=button("TabWeekly",13,158,163,L("tabWeekly"),function() UI.SetTab("weekly") end)
    tabSettings=button("TabSettings",13,197,163,L("tabSettings"),function() UI.SetTab("settings") end)
    tabHelp=button("TabHelp",13,236,163,L("tabHelp"),function() UI.SetTab("help") end)
    if CT_TEXTURE then
        activeNav=WINDOW_MANAGER:CreateControl(nil,window,CT_TEXTURE)
        activeNav:SetTexture("EsoUI/Art/Miscellaneous/listitem_highlight.dds")
        activeNav:SetColor(.38,.72,.95,.6)
        activeNav:SetDimensions(163,30)
        activeNav:SetMouseEnabled(false)
        if activeNav.SetDrawLayer and DL_BACKGROUND then activeNav:SetDrawLayer(DL_BACKGROUND) end
        if activeNav.SetDrawLevel then activeNav:SetDrawLevel(1) end
    end
    lockButton=button("HudLock",right+13,190,594,L("settingsLock"),function()
        if TN.Guide and TN.Guide.ToggleLock then TN.Guide.ToggleLock();refresh(true) end
    end)
    settingsTip=place(label(window,"ZoFontGame"),window,right+18,236,566,110)
    settingsTip:SetHeight(TN.FitText(settingsTip,L("settingsTip"),566));settingsTip:SetColor(.78,.83,.88,1)
    hideBlockedButton=button("HideBlocked",right+13,305,594,L("hideBlockedOff"),function()
        TN.Access.SetHideBlocked(not TN.Access.HideBlockedEnabled())
        refresh(true)
    end)
    reportButton=button("DiagnosticReport",right+13,345,594,L("reportButton"),function() UI.OpenReport() end)
    reportInfo=place(label(window,"ZoFontGame"),window,right+18,75,566,88)
    reportInfo:SetColor(.85,.89,.93,1);reportInfo:SetHidden(true)
    reportModeButton=button("ReportMode",right+13,184,283,L("reportPlain"),function()
        reportPreview=not reportPreview;UI.RenderReport(not reportPreview)
    end)
    reportBackButton=button("ReportBack",right+313,184,284,L("reportBack"),function() UI.SetTab("settings") end)
    reportBox=WINDOW_MANAGER:CreateControl("DailyTamrielReportBackdrop",window,CT_BACKDROP)
    place(reportBox,window,right+16,220,590,272)
    reportBox:SetCenterColor(.015,.021,.027,.96)
    reportBox:SetEdgeColor(.55,.48,.30,1)
    reportBox:SetEdgeTexture(nil,1,1,1,0)
    reportEdit=WINDOW_MANAGER:CreateControl("DailyTamrielReportText",reportBox,CT_EDITBOX or CT_LABEL)
    reportEdit:SetAnchor(TOPLEFT,reportBox,TOPLEFT,8,7)
    reportEdit:SetAnchor(BOTTOMRIGHT,reportBox,BOTTOMRIGHT,-8,-7)
    reportEdit:SetFont("ZoFontGame")
    reportEdit:SetColor(.94,.94,.94,1)
    reportEdit:SetMouseEnabled(true)
    if reportEdit.SetMultiLine then reportEdit:SetMultiLine(true) end
    if reportEdit.SetMaxInputChars then reportEdit:SetMaxInputChars(16000) end
    if reportEdit.SetCopyEnabled then reportEdit:SetCopyEnabled(true) end
    if reportEdit.SetSelectAllOnFocus then reportEdit:SetSelectAllOnFocus(true) end
    -- Keep native editable code selection separate from read-only scrolling.
    reportScroll=WINDOW_MANAGER:CreateControlFromVirtual("DailyTamrielReportScroll",reportBox,"ZO_ScrollContainer")
    place(reportScroll,reportBox,8,7,574,258)
    reportContent=reportScroll:GetNamedChild("ScrollChild")
    reportRead=WINDOW_MANAGER:CreateControl("DailyTamrielReportPreview",reportContent,CT_LABEL)
    place(reportRead,reportContent,0,0,535,22)
    reportRead:SetFont("ZoFontGame");reportRead:SetColor(.94,.94,.94,1)
    reportRead:SetMouseEnabled(false)
    reportScroll:SetHidden(true)
    reportInfo:SetHidden(true);reportModeButton:SetHidden(true);reportBackButton:SetHidden(true);reportBox:SetHidden(true);reportEdit:SetHidden(true)
    reportButton:SetHidden(true)
    local function setAll(enabled)
        local snapshot=TN.latestSnapshot or {preferenceJournal={}}
        for _,r in ipairs(TN.Access.VisiblePreferences(TN.PreferenceRows(snapshot,mode),snapshot)) do TN.SetSelected(r.id,enabled) end
        if TN.SelectionChanged then TN.SelectionChanged() end
        refresh(true)
    end
    allButton=button("SelectAll",right+13,81,294,L("selectAll"),function() setAll(true) end)
    noneButton=button("SelectNone",right+313,81,294,L("selectNone"),function() setAll(false) end)
    allButton:SetHidden(true);noneButton:SetHidden(true)
    scroll = WINDOW_MANAGER:CreateControlFromVirtual("TamrielNavigatorList", window, "ZO_ScrollContainer")
    place(scroll, window, right+16, 146, 588, 346)
    content = scroll:GetNamedChild("ScrollChild")
    showTarget = button("Target", right+153, 505, 140, L("startRoute"), function()
        if not selected then return end
        if TN.Access.Blocked(selected.goal) then
            local goal=selected.goal
            UI.Close()
            TN.Access.Preview(goal)
            return
        end
        local ok, reason = TN.Navigate(selected.goal)
        local known = reason == "waypointExists" or reason == "questChanged" or reason == "navigationUnavailable"
        showTarget:SetText(ok and targetLabel(selected) or L(known and reason or "failed"))
        if ok then
            if d then d("Daily Tamriel: " .. L("tracking") .. " " .. TN.DisplayText(selected.goal.title)) end
            UI.Close()
        end
    end)
    selectRow(nil)
end

local function hideCheck(row)
    if row.checkbox then row.checkbox:SetHidden(true);row.checkbox:SetMouseEnabled(false) end
end
local function clickRow(row,mouseButton,inside)
    if mouseButton~=MOUSE_BUTTON_INDEX_LEFT or not inside then return end
    if row.prefId then
        TN.SetSelected(row.prefId,not TN.IsSelected(row.prefId))
        if TN.SelectionChanged then TN.SelectionChanged() end
        refresh(true)
    elseif row.goal then manualID=row.goal.id;selectRow(row) end
end

function UI.SetTab(tab)
    if tab~="route" and tab~="daily" and tab~="weekly" and tab~="help" and tab~="settings" then return end
    if mode=="report" then UI.ClearReport() end
    mode=tab
    refresh()
end
local function modeControls()
    local route,settings,report=mode=="route",mode=="settings",mode=="report"
    possibleButton:SetHidden(not (route or settings))
    for _,b in ipairs({showTarget,skipButton,refreshButton,stopButton}) do b:SetHidden(not route) end
    for _,b in ipairs({groundButton,colorButton,lockButton,settingsTip,hideBlockedButton,reportButton}) do b:SetHidden(not settings) end
    for _,b in ipairs({reportInfo,reportModeButton,reportBackButton,reportBox}) do b:SetHidden(not report) end
    reportEdit:SetHidden(not report or reportPreview==true)
    reportScroll:SetHidden(not report or reportPreview~=true)
    local preferences=mode=="daily" or mode=="weekly"
    allButton:SetHidden(not preferences);noneButton:SetHidden(not preferences)
    scroll:SetHidden(settings or report)
    summaryLabel:SetHidden(report)
    local nav={route=tabRoute,daily=tabDaily,weekly=tabWeekly,settings=tabSettings,help=tabHelp}
    local title={route="tabRoute",daily="tabDaily",weekly="tabWeekly",settings="tabSettings",help="tabHelp"}
    local navMode=report and "settings" or mode
    sectionTitle:SetText(L(report and "reportTitle" or title[mode] or "tabRoute"))
    for name,b in pairs(nav) do b:SetEnabled(name~=navMode) end
    if activeNav then activeNav:ClearAnchors();activeNav:SetAnchor(TOPLEFT,nav[navMode],TOPLEFT,0,0) end
end
function UI.RenderSettings()
    UI.Init();modeControls();selectRow(nil)
    setSummary(L("settingsTitle"))
    hideBlockedButton:SetText(L(TN.Access.HideBlockedEnabled() and "hideBlockedOn" or "hideBlockedOff"))
    possibleButton:SetText(L(options.includePossible and "possibleOn" or "possibleOff"))
    if TN.Ground then groundButton:SetText(L(TN.Ground.IsEnabled() and "groundOn" or "groundOff")) end
    lockButton:SetText(L(TN.saved and TN.saved.hudLocked and "guideUnlock" or "guideLock"))
    for _,row in ipairs(rows) do row.prefId=nil;row.goal=nil;hideCheck(row);row:SetHidden(true) end
end

function UI.ClearReport()
    if reportEdit then
        if reportEdit.LoseFocus then reportEdit:LoseFocus() end
        reportEdit:SetText("")
    end
    if reportRead then reportRead:SetText("");reportScroll:SetHidden(true) end
    reportPlain,reportCode,reportPreview=nil,nil,false
end
function UI.OpenReport()
    if not TN.Data.BuildDiagnosticReport then return end
    reportPlain,reportCode=TN.Data.BuildDiagnosticReport()
    if type(reportCode)=="string" then
        local chunks={}
        for i=1,#reportCode,76 do chunks[#chunks+1]=reportCode:sub(i,i+75) end
        reportCode=table.concat(chunks,"\n")
    end
    reportPreview=false;mode="report"
    UI.RenderReport(true)
end
function UI.RenderReport(selectText)
    UI.Init();modeControls();selectRow(nil)
    local h=TN.FitText(reportInfo,L("reportNotice"),566)
    reportInfo:SetHeight(h)
    local y=75+h+8
    for _,b in ipairs({reportModeButton,reportBackButton}) do b:ClearAnchors() end
    place(reportModeButton,window,right+13,y,283,30)
    place(reportBackButton,window,right+313,y,284,30)
    reportModeButton:SetText(L(reportPreview and "reportEncoded" or "reportPlain"))
    local boxHeight=math.max(100,492-y-38)
    reportBox:ClearAnchors();place(reportBox,window,right+16,y+38,590,boxHeight)
    reportScroll:SetDimensions(574,boxHeight-14)
    if reportPreview then
        if reportEdit.LoseFocus then reportEdit:LoseFocus() end
        local textHeight=TN.FitText(reportRead,reportPlain or "",535)
        reportRead:SetHeight(textHeight)
        if reportContent.SetHeight then reportContent:SetHeight(math.max(boxHeight-14,textHeight+8)) end
        if ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(reportScroll) end
    else
        reportEdit:SetText(reportCode or "")
        if selectText then
            if reportEdit.TakeFocus then reportEdit:TakeFocus() end
            if reportEdit.SelectAll then reportEdit:SelectAll() end
        end
    end
end

-- Read-only help: no route recalculation, journal mutation, or automatic mail.
function UI.RenderHelp(keepScroll)
    UI.Init()
    modeControls()
    selectRow(nil)
    setSummary(L("helpTitle").." · "..TN.version)
    local top,count=0,0
    local function line(value,heading)
        count=count+1
        local row=rows[count]
        if not row then row=label(content,"ZoFontGame");row:SetHandler("OnMouseUp",clickRow);rows[count]=row end
        row.prefId=nil;row.goal=nil;hideCheck(row)
        row:SetMouseEnabled(false);row:SetHidden(false)
        row:ClearAnchors();row:SetAnchor(TOPLEFT,content,TOPLEFT,0,top)
        local h=TN.FitText(row,value,550)+4
        row:SetHeight(h);top=top+h+(heading and 3 or 9)
        if heading then row:SetColor(1,.8,.48,1) else row:SetColor(.9,.92,.94,1) end
    end
    line(L("helpIntro"))
    line(L("helpCommands"),true)
    local commands={
        {"/dtam","helpOpen"},
        {"/dailytamriel","helpOpen"},
        {"/tamrielnavigator","helpOpen"},
        {"/tn","helpOpen"},
        {"/dtamskip","helpSkip"},
        {"/dtamstop","helpStop"},
        {"/tnstop","helpStop"},
        {"/dtamdone","helpDone"},
        {"/dtamreset","helpReset"},
        {"/dtamlock","helpLock"},
    }
    for _,item in ipairs(commands) do line(item[1],true);line(L(item[2])) end
    line(L("helpButtons"),true)
    local buttons={
        {"refresh","helpButtonRefresh"},
        {"startRoute","helpButtonStart"},
        {"skipQuest","helpButtonSkip"},
        {"stopRoute","helpButtonStop"},
        {"helpPossibleLabel","helpButtonPossible"},
        {"hideBlockedLabel","helpHideBlocked"},
    }
    for _,item in ipairs(buttons) do line(L(item[1]),true);line(L(item[2])) end
    line(L("reportButton"),true);line(L("helpReport"))
    line(L("helpFeedback"),true)
    line(L("helpContact"))
    line(L("helpMail")..": @Doro.Heart",true)
    line(L("helpDiscord")..": DoroHeart",true)
    for i=count+1,#rows do rows[i].goal=nil;rows[i].prefId=nil;hideCheck(rows[i]);rows[i]:SetHidden(true);rows[i]:ClearAnchors() end
    if content.SetHeight then content:SetHeight(math.max(346,top)) end
    if not keepScroll and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(scroll) end
end

function UI.RenderPreferences(snapshot,keepScroll)
    UI.Init()
    modeControls()
    selectRow(nil)
    local items=TN.Access.VisiblePreferences(TN.PreferenceRows(snapshot,mode),snapshot)
    local selectedCount=0
    for _,r in ipairs(items) do if r.selected then selectedCount=selectedCount+1 end end
    setSummary(L("selectedCount",selectedCount,#items))
    local top,count,lastZone=0,0,nil
    local function rowLine(text,pref,heading)
        count=count+1
        local row=rows[count]
        if not row then
            row=label(content,"ZoFontGame")
            row:SetHandler("OnMouseUp",clickRow)
            rows[count]=row
        end
        row.prefId=pref and pref.id or nil
        row.goal=nil
        row:SetMouseEnabled(pref~=nil)
        row:SetHidden(false)
        row:ClearAnchors();row:SetAnchor(TOPLEFT,content,TOPLEFT,pref and 29 or 0,top)
        local measured=TN.Access.Fit(row,TN.DisplayText(text),pref and 521 or 550)
        if pref and CT_TEXTURE then
            if not row.checkbox then
                local check=WINDOW_MANAGER:CreateControl(nil,content,CT_TEXTURE)
                check:SetDimensions(20,20)
                check:SetHandler("OnMouseUp",function(_,button,inside) clickRow(row,button,inside) end)
                row.checkbox=check
            end
            row.checkbox:ClearAnchors();row.checkbox:SetAnchor(TOPLEFT,row,TOPLEFT,-26,1)
            row.checkbox:SetTexture(pref.selected and "EsoUI/Art/Cadwell/checkboxicon_checked.dds" or "EsoUI/Art/Cadwell/checkboxicon_unchecked.dds")
            row.checkbox:SetColor(.93,.88,.72,1);row.checkbox:SetMouseEnabled(true);row.checkbox:SetHidden(false)
        else hideCheck(row) end
        local height=measured+6
        row:SetHeight(height);top=top+height+5
        if heading then row:SetColor(1,.8,.48,1)
        elseif pref and pref.selected then row:SetColor(.55,.95,.8,1)
        else row:SetColor(.75,.8,.82,1) end
    end
    if #items==0 then rowLine(L("noKnownRepeatables"),nil,true) end
    for _,r in ipairs(items) do
        local zone=r.zone or ""
        if zone~="" and zone~=lastZone then rowLine(zone,nil,true) end
        lastZone=zone
        local title=TN.DisplayText(r.title)
        if r.completed then title=title.."  ·  "..L(mode=="weekly" and "doneWeek" or "doneDay") end
        local access=TN.Access.Check({r.id})
        rowLine(title.."\n"..TN.Access.Text(access),r)
    end
    for i=count+1,#rows do rows[i].goal=nil;rows[i].prefId=nil;hideCheck(rows[i]);rows[i]:SetHidden(true);rows[i]:ClearAnchors() end
    if content.SetHeight then content:SetHeight(math.max(346,top)) end
    if not keepScroll and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(scroll) end
end

local function located(goal)
    return goal.mapId and goal.x and goal.y and goal.confidence ~= "unknown"
end

local function legText(step, origin)
    local shrine = step.travelMode == "wayshrine"
    local mode = L(shrine and "wayshrine" or "walk")
    if shrine and TN.Travel.GetWayshrines then
        local from, to = TN.Travel.GetWayshrines(origin, step.goal)
        if from and to then mode = mode .. " (" .. from .. " > " .. to .. ")" end
    end
    return mode .. " " .. L("time", math.ceil(step.travelMinutes))
        .. " · " .. L("task") .. " " .. L("time", math.ceil(step.taskMinutes))
end

function UI.Render(plan, snapshot, keepScroll)
    UI.Init()
    modeControls()
    possibleButton:SetText(L(options.includePossible and "possibleOn" or "possibleOff"))
    local steps, total, confirmed, possible = {}, 0, {}, {}
    for _, step in ipairs(plan.steps) do
        local visible=TN.Access.VisiblePickup(step.goal)
        if visible and visible.kind == "daily" and not visible.complete then
            if visible~=step.goal then
                local copy={}
                for k,v in pairs(step) do copy[k]=v end
                copy.goal=visible;step=copy
            end
            if pickup(step.goal) and step.goal.availability ~= "confirmed" and not options.includePossible then
                possible[#possible+1] = step.goal
            else
                steps[#steps+1] = step
                total = total + step.travelMinutes + step.taskMinutes
            end
        end
    end
    setSummary(L("completedToday",snapshot.completedToday or 0).." · "..L("skippedToday",snapshot.skippedToday or 0))
    local activeGuide=TN.Guide and TN.Guide.Current and TN.Guide.Current()
    local previous=manualID or (activeGuide and activeGuide.id)
    selectRow(nil)
    local count, top, first, match, bestRank = 0, 0, nil, nil, -1
    local planned={}
    for i,step in ipairs(steps) do planned[step.goal.id]=i end
    local o=snapshot.origin or {}
    local function priority(g)
        local localMap=o.mapId and (g.mapId==o.mapId or g.nextMapId==o.mapId)
        local localZone=o.zoneId and (g.zoneId==o.zoneId or g.destinationZoneId==o.zoneId)
        if g.dailySource=="journal" and (localMap or localZone) then
            return 500+(g.turnIn and 10 or 0)+(localMap and 5 or 0)
        end
        if pickup(g) and (localMap or localZone) then return g.availability=="confirmed" and 450 or 400 end
        if planned[g.id] then return 300 end
        if g.dailySource=="journal" and (g.transition or g.mapId) then return 250 end
        if g.dailySource=="journal" then return 100 end
        return 50
    end
    local function line(text, goal, heading)
        count = count + 1
        local row = rows[count]
        if not row then
            row = label(content, "ZoFontGame")
            row:SetHandler("OnMouseUp", clickRow)
            rows[count] = row
        end
        row.goal = goal
        row.prefId=nil;hideCheck(row)
        row:SetMouseEnabled(goal ~= nil)
        row:SetHidden(false)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, content, TOPLEFT, 0, top)
        local height = TN.Access.Fit(row,TN.DisplayText(text),550)+6
        row:SetHeight(height)
        top = top + height + 5
        if heading then row:SetColor(1, 0.8, 0.48, 1)
        elseif goal then row:SetColor(0.94, 0.94, 0.94, 1)
        else row:SetColor(0.75, 0.8, 0.82, 1) end
        if goal and manualID and goal.id==manualID then match=row end
        if goal and not TN.Access.Blocked(goal) then
            local rank=priority(goal)
            if not first or rank>bestRank then first,bestRank=row,rank end
            if goal.id == previous then match = row end
        end
    end
    local function describe(goal)
        local text = goal.title
        if goal.period=="weekly" then text=L("tabWeekly").." · "..text end
        if pickup(goal) then
            local key=TN.Access.Blocked(goal) and "accessBlocked"
                or goal.availability=="confirmed" and "pickupConfirmed" or "pickupPossible"
            text=L(key).."\n"..text
        end
        if goal.detail and goal.detail ~= "" then text = text .. "\n" .. goal.detail end
        if goal.destinationZoneName and goal.destinationZoneName ~= "" then
            text = text .. "\n" .. L("destination") .. " · " .. goal.destinationZoneName
        end
        -- Never suggest a random unlocked shrine without a trustworthy distance.
        if pickup(goal) and TN.Travel.GetNearestArrival then
            local arrival = TN.Travel.GetNearestArrival(goal)
            if arrival and type(arrival.name) == "string" and arrival.name ~= "" then
                text = text .. "\n" .. L("nearestWayshrine") .. ": " .. TN.DisplayText(arrival.name)
            end
        end
        if goal.transition and goal.nextMapId == snapshot.origin.mapId and goal.nextX and goal.nextY then
            local nextPoint = {mapId=goal.nextMapId,zoneId=snapshot.origin.zoneId,floor=goal.nextFloor,x=goal.nextX,y=goal.nextY,confidence="native"}
            local ok, minutes = pcall(TN.Travel.Estimate,snapshot.origin,nextPoint)
            if not ok then TN.NoteFailure("ui.estimate") end
            if ok and type(minutes)=="number" and minutes>=0 and minutes<math.huge then
                text=text.."\n"..L("nextTransition")..": "..L("time",math.ceil(minutes))
            end
        end
        if goal.offered then
            text = text .. "\n" .. L("offered")
        elseif not pickup(goal) and goal.dailyStatus then
            local ready = goal.turnIn or goal.dailyStatus == "turnIn"
            text = text .. "\n" .. L(ready and "turnIn" or goal.claimable and "claimable" or "activeDaily")
        end
        local positionLabel = goal.transition and "nextTransition" or ((goal.areaRadius or 0)>0 and "searchArea" or (goal.confidence == "observed" and "observed" or (located(goal) and "located" or "unknown")))
        if goal.dailySource == "timed" or goal.dailySource == "login" then return text end
        if goal.access then text=text.."\n"..TN.Access.Text(goal.access) end
        return text .. "\n" .. L(positionLabel)
    end
    line(L("dailyCoverage"))
    -- Keep only the requested status information above the actual route.
    -- Technical data-source diagnostics remain available in the snapshot.
    local origin = snapshot.origin
    local elapsed = 0
    for i, step in ipairs(steps) do
        elapsed = elapsed + step.travelMinutes + step.taskMinutes
        line(i .. ". " .. L("time", math.ceil(elapsed)) .. " · " .. describe(step.goal)
            .. "\n" .. legText(step, origin), step.goal)
        origin = step.goal
    end
    local omitted, unknown, locked = {}, {}, {}
    for _, goal in ipairs(plan.omitted) do
        goal=TN.Access.VisiblePickup(goal)
        if goal and goal.kind == "daily" and not goal.complete then
            local group = located(goal) and omitted or unknown
            if pickup(goal) then
                group = TN.Access.Blocked(goal) and locked or goal.availability == "confirmed" and confirmed or possible
            end
            group[#group + 1] = goal
        end
    end
    table.sort(unknown, function(a,b)
        if not not a.transition ~= not not b.transition then return a.transition == true end
        if not not a.turnIn ~= not not b.turnIn then return a.turnIn == true end
        return tostring(a.id) < tostring(b.id)
    end)
    local function pickupSection(group, key, selectable)
        if #group == 0 then return end
        line(L(key, #group), nil, true)
        for _, g in ipairs(group) do
            local enabled=TN.Access.Blocked(g) or selectable and (located(g) or g.weeklyEntrance)
            line(describe(g),enabled and g or nil)
        end
    end
    pickupSection(confirmed, "confirmedOutside", true)
    pickupSection(possible, "possibleOutside", options.includePossible)
    pickupSection(locked,"accessGroup",false)
    if #omitted > 0 then
        line(L("omitted", #omitted), nil, true)
        for _, goal in ipairs(omitted) do line(describe(goal), goal.journalIndex and goal or nil) end
    end
    if #unknown > 0 then
        line(L("unplanned", #unknown), nil, true)
        for _, goal in ipairs(unknown) do line(describe(goal), goal.journalIndex and goal or nil) end
    end
    if snapshot.sharedOffers and #snapshot.sharedOffers > 0 then
        line(L("sharedDaily") .. " (" .. #snapshot.sharedOffers .. ")", nil, true)
        for _, offer in ipairs(snapshot.sharedOffers) do
            if offer.kind == "daily" and offer.offered and not offer.complete then
                line(offer.title .. "\n" .. L("offered"))
            end
        end
    end
    for i = count + 1, #rows do
        rows[i].goal = nil
        rows[i].prefId=nil;hideCheck(rows[i])
        rows[i]:SetHidden(true)
        rows[i]:ClearAnchors()
    end
    if content.SetHeight then content:SetHeight(math.max(346, top)) end
    selectRow(match or first)
    if not keepScroll and ZO_Scroll_ResetToTop then ZO_Scroll_ResetToTop(scroll) end
end

function UI.Show()
    TN.Access.Invalidate()
    UI.Init()
    if not settingsActive then
        popupShown=true
        SCENE_MANAGER:ShowTopLevel(window)
    end
    refresh()
end
function UI.ExitSettings()
    if not settingsActive then return end
    if mode=="report" then UI.ClearReport();mode="settings" end
    settingsActive=false
    if settingsFragment and SCENE_MANAGER.RemoveFragment then SCENE_MANAGER:RemoveFragment(settingsFragment) end
    if window.SetScale then window:SetScale(1) end
    window:ClearAnchors();window:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    if TN.WindowDrag then TN.WindowDrag.Restore(window,"menuPosition") end
end
local function openEmbedded()
    UI.Init()
    if settingsActive then return end
    if popupShown then SCENE_MANAGER:HideTopLevel(window);popupShown=false end
    settingsActive=true
    local sw=GuiRoot.GetWidth and GuiRoot:GetWidth() or 1280
    local sh=GuiRoot.GetHeight and GuiRoot:GetHeight() or 720
    local left=math.min(245,math.max(0,sw-660))
    local scale=math.min(1,math.max(.55,math.min((sw-left-18)/width,(sh-40)/550)))
    if window.SetScale then window:SetScale(scale) end
    window:ClearAnchors();window:SetAnchor(LEFT,GuiRoot,LEFT,left,0)
    if settingsFragment then SCENE_MANAGER:AddFragment(settingsFragment) end
    refresh()
end
function UI.RegisterSettings()
    if registeredSettings then return registeredSettings end
    UI.Init()
    if KEYBOARD_OPTIONS and type(KEYBOARD_OPTIONS.currentPanelId)=="number"
       and type(KEYBOARD_OPTIONS.panelNames)=="table" and type(ZO_GameMenu_AddSettingPanel)=="function"
       and ZO_FadeSceneFragment and ZO_FadeSceneFragment.New
       and SCENE_MANAGER.AddFragment and SCENE_MANAGER.RemoveFragment then
        local ok=pcall(function()
            settingsFragment=ZO_FadeSceneFragment:New(window,true,100)
            local id=KEYBOARD_OPTIONS.currentPanelId
            KEYBOARD_OPTIONS.currentPanelId=id+1
            KEYBOARD_OPTIONS.panelNames[id]="Daily Tamriel"
            ZO_GameMenu_AddSettingPanel({id=id,name="Daily Tamriel",longname="Daily Tamriel",
                callback=openEmbedded,unselectedCallback=UI.ExitSettings})
        end)
        if ok then registeredSettings="native";return registeredSettings end
        TN.NoteFailure("ui.settings")
        settingsFragment=nil
    end
    -- Slash commands remain available if a client lacks the native settings surface.
end

function UI.RefreshIfVisible()
    if not window or window:IsHidden() then return false end
    refresh(true)
    return true
end