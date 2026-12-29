-- Gamepad scene and a separate local text mode. All work is on demand.
local T = TamrielChronicleSync
local EM, NAME = EVENT_MANAGER, T.name
local TICK, SCENE = NAME .. "Tick", "tamrielChronicleSync"
local pane, scene, keys, scan, selected
local PAINT, useLarge = NAME .. "Paint", false
local sticker=false
local hero
local mode, page, quiet, registered, command = 1, 1, false, false, "/tcsync"
local views = { "Stichprobe", "Bestätigte Abschlüsse", "Prüffälle", "Alle regulären IDs", "Bestätigte IDs", "QR-Export" }
local gold = {0.95, 0.79, 0.47}
local white = {0.96, 0.95, 0.90}
local muted = {0.73, 0.81, 0.86}
local green = {0.56, 0.91, 0.72}
local amber = {1, 0.69, 0.44}
local function chat(msg)
    local prefix = "|cEBC378Chronik|r  "
    if CHAT_SYSTEM and CHAT_SYSTEM.AddMessage then
        CHAT_SYSTEM:AddMessage(prefix .. msg)
    elseif d then d(prefix .. msg) end
end

local function buildPanel()
    local window = WINDOW_MANAGER:CreateTopLevelWindow(NAME .. "Window")
    window:SetHidden(true)
    window:SetDimensions(1080, 616)
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, -28)
    window:SetMouseEnabled(false)
    local parent = window
    local function group()
        local g=WINDOW_MANAGER:CreateControl(nil,window,CT_CONTROL)
        g:SetAnchor(TOPLEFT,window,TOPLEFT,0,0)
        g:SetDimensions(1080,616)
        return g
    end
    local function rect(x,y,w,h,r,g,b,a)
        local box = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
        box:SetDimensions(w,h)
        box:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
        box:SetDrawLayer(DL_BACKGROUND)
        box:SetCenterColor(r,g,b,a or 1)
        box:SetEdgeColor(0,0,0,0)
        return box
    end
    local function label(x,y,w,h,font,c,align)
        local l = WINDOW_MANAGER:CreateControl(nil,parent,CT_LABEL)
        l:SetDimensions(w,h)
        l:SetAnchor(TOPLEFT,parent,TOPLEFT,x,y)
        l:SetFont("ZoFontGamepad" .. font)
        l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
        l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        l:SetMaxLineCount(1)
        l:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        l:SetColor(c[1],c[2],c[3],1)
        return l
    end
    local p = { window = window, rows = {}, headers = {} }
    rect(0,0,1080,616,0.041,0.066,0.097,0.985):SetDrawLevel(0)
    rect(0,0,1080,3,0.84,0.67,0.34):SetDrawLevel(1)
    rect(0,614,1080,2,0.53,0.43,0.27):SetDrawLevel(1)
    local normal=group()
    parent=normal
    p.normal=normal
    label(32,13,708,46,36,gold):SetText("TAMRIEL  /  CHRONICLE SYNC")
    label(690,16,358,37,22,muted,TEXT_ALIGN_RIGHT):SetText(
        "BETA  " .. T.version .. "     ·     API " .. tostring(GetAPIVersion()))
    p.total = label(32,61,1016,46,34,white)
    p.stats = label(32,109,1016,35,25,muted)
    rect(32,158,1016,2,0.24,0.30,0.35):SetDrawLevel(1)
    p.view = label(32,167,750,39,27,gold)
    p.page = label(783,167,265,39,25,muted,TEXT_ALIGN_RIGHT)
    local cols = { {44,86,"ID"}, {130,450,"Quest"}, {583,112,"Einzeln"},
                   {695,103,"Liste"}, {804,245,"Ergebnis"} }
    for i, col in ipairs(cols) do
        p.headers[i] = label(col[1],210,col[2],32,22,muted)
        p.headers[i]:SetText(col[3])
    end
    for i=1,6 do
        local y = 247 + (i-1)*45
        if i%2 == 1 then rect(32,y,1016,44,0.082,0.125,0.165):SetDrawLevel(1) end
        local row = {}
        for j, col in ipairs(cols) do
            row[j] = label(col[1],y,col[2]-10,44,25,j==1 and gold or white)
        end
        row.long = label(44,y,990,44,25,white)
        p.rows[i] = row
    end
    rect(32,526,1016,1,0.24,0.30,0.35):SetDrawLevel(1)
    p.hint = label(32,534,1016,36,25,white)
    p.note = label(32,571,1016,33,22,muted)
    p.qr=group()
    parent=p.qr
    p.qr:SetHidden(true)
    p.qtext0=label(36,38,494,55,36,gold)
    p.qcount=label(36,103,494,44,34,white)
    label(36,180,492,40,27,gold):SetText("1   Chronik auf dem Handy öffnen")
    p.qtext1=label(70,219,450,38,25,muted)
    label(36,287,493,38,27,gold):SetText("2   PS5-Import öffnen")
    p.qtext2=label(70,325,450,38,25,muted)
    p.qtext3=label(36,394,493,38,27,gold)
    p.qtext4=label(70,432,450,38,25,muted)
    p.qtext5=label(36,512,490,34,22,muted)
    p.qtext6=label(36,550,492,30,22,muted)
    p.warning=label(540,232,530,48,25,amber,TEXT_ALIGN_CENTER)
    p.reason=label(540,290,530,44,22,white,TEXT_ALIGN_CENTER)
    p.sheet=WINDOW_MANAGER:CreateControl(nil,p.qr,CT_TEXTURE)
    p.sheet:SetAnchor(TOPLEFT,p.qr,TOPLEFT,538,53)
    p.sheet:SetDimensions(510,510)
    p.sheet:SetColor(1,1,1,1)
    p.sheet:SetHidden(true)
    p.tiles={}
    p.large=group()
    p.large:SetHidden(true)
    parent=p.large
    p.shade=rect(0,0,1080,616,0.035,0.055,0.075,1)
    p.shade:ClearAnchors()
    p.shade:SetAnchor(CENTER,p.large,CENTER,0,0)
    p.shade:SetDrawLevel(2)
    p.largeSheet=WINDOW_MANAGER:CreateControl(nil,p.large,CT_TEXTURE)
    p.largeSheet:SetColor(1,1,1,1)
    p.largeSheet:SetDrawLayer(DL_CONTROLS)
    p.largeSheet:SetAnchor(CENTER,p.large,CENTER,0,0)
    p.caption=label(0,0,960,38,25,white,TEXT_ALIGN_CENTER)
    p.caption:ClearAnchors()
    p.caption:SetAnchor(BOTTOM,p.largeSheet,TOP,0,-8)
    return p
end

local function stopDrawing()
    EM:UnregisterForUpdate(PAINT)
    if pane then
        pane.job=nil
        pane.sheet:SetHidden(true)
        pane.large:SetHidden(true)
        pane.window:SetScale(pane.scale or 1)
    end
end

local function renderFail()
    stopDrawing()
    pane.qr:SetHidden(false)
    pane.warning:SetText("Darstellung nicht verfügbar")
    pane.reason:SetText((sticker or hero) and "Mit Ansicht die Größe wechseln." or "R2 wechselt die Ansicht. Ersatzweise „Bestätigte IDs“ nutzen.")
end

local function safePaint(fn)
    if type(pcall)=="function" then
        if not pcall(fn) then renderFail() end
    else fn() end
end

local function showQR()
    local payload,err,caption
    if hero and hero.dummy then
        local position="Code "..page.." von "..#hero.codes
        pane.qtext0:SetText("PUPPENTEST ÜBERTRAGEN")
        pane.qcount:SetText(position)
        pane.qtext1:SetText("PS5-Import   ·   Kampf")
        pane.qtext2:SetText(hero.damage.." Schaden   ·   "..math.floor(hero.ms/1000).." s")
        pane.qtext3:SetText(hero.dps>0 and (hero.dps.." DPS") or "Unter 1 s · keine DPS")
        pane.qtext4:SetText(hero.reason==1 and "Zielende erkannt" or "Zielende nicht bestätigt")
        pane.qtext5:SetText("R2 weiter   ·   L2 zurück")
        pane.qtext6:SetText("TCS "..T.version.."   ·   Erneut mit /tcsync battle qr")
        caption=position.."    ·    Kampf    ·    R2 weiter    ·    Ansicht für A"
        payload=hero.codes[page]
    elseif hero then
        local position="Code "..page.." von "..#hero.codes
        pane.qtext0:SetText("CHARAKTER ÜBERTRAGEN")
        pane.qcount:SetText(position)
        local p=hero.passives
        local counts=p.status==0 and "Passivabfrage nicht verfügbar" or
            ("Passiv "..p.learned.."   ·   Meisterschaften "..p.chosen..(p.status==1 and "  (Teil)" or ""))
        pane.qtext1:SetText(counts)
        pane.qtext2:SetText("PS5-Import   ·   Charakter")
        pane.qtext3:SetText("3   Alle Codes mit R2 durchblättern")
        pane.qtext4:SetText("L2 zurück   ·   Ansicht wechselt Größe")
        pane.qtext5:SetText(hero.both and "Beide Waffenleisten gemessen" or "Nur die aktive Leiste gemessen")
        local effects=hero.effects
        local countFood=effects.flags%2==1 and tostring(#effects.food) or "?"
        local countStones=effects.flags>=2 and tostring(#effects.stones) or "?"
        pane.qtext6:SetText("TCS "..T.version.."   ·   Bufffood "..countFood.."   ·   Mundus "..countStones)
        caption=position.."    ·    Charakter    ·    R2 weiter    ·    Ansicht für A"
        payload=hero.codes[page]
    elseif sticker=="collect" then
        local count=scan.codes and #scan.codes or 0
        local position=count>0 and ("Code "..page.." von "..count) or "Kein Code"
        pane.qtext0:SetText("SAMMLUNGEN ÜBERTRAGEN")
        pane.qcount:SetText(position.."   ·   "..scan.count.." Objekte")
        pane.qtext1:SetText("Sammlungen  ·  Accountweit")
        pane.qtext2:SetText("PS5-Import in der Chronik öffnen")
        pane.qtext3:SetText("3   "..(count>1 and "Mit R2 zum nächsten Code" or "Vorschau prüfen und übernehmen"))
        pane.qtext4:SetText("L2 zurück   ·   Ansicht wechselt Größe")
        pane.qtext5:SetText("ESO-IDs und Objektnamen   ·   "..scan.skipped.." ungeklärt")
        pane.qtext6:SetText((scan.noDyes or scan.noAntiques or scan.noGuests) and "Einzelne Kategorien nicht verfügbar" or "TCS  "..T.version.."   ·   Keine Spielernamen")
        caption=position.."    ·    Sammlung    ·    R2 weiter    ·    Ansicht für A"
        payload,err=scan.codes and scan.codes[page],scan.problem
    elseif sticker then
        local count=scan.codes and #scan.codes or 0
        local position=count>0 and ("Code "..page.." von "..count) or "Kein Code"
        pane.qtext0:SetText("SETTEILE ÜBERTRAGEN")
        pane.qcount:SetText(position.."   ·   "..scan.count.." Teile")
        pane.qtext1:SetText("Stickerbuch  ·  Accountweit")
        pane.qtext2:SetText("Alle Codes desselben Stands scannen")
        pane.qtext3:SetText("3   "..(count>1 and "Mit R2 zum nächsten Code" or "Anzahl prüfen und übernehmen"))
        pane.qtext4:SetText("L2 zurück   ·   Ansicht wechselt Größe")
        pane.qtext5:SetText(#scan.rows.." Sets mit Teilen   ·   "..scan.skipped.." ungeklärt")
        pane.qtext6:SetText(scan.firstError or ("TCS  "..T.version.."    /    Keine Namen im Code"))
        caption=position.."    ·    "..scan.count.." Teile    ·    R2 weiter    ·    Ansicht für A"
        payload,err=scan.codes and scan.codes[page],scan.problem
    else
        pane.qtext0:SetText("QUESTS ÜBERTRAGEN")
        pane.qcount:SetText(#scan.confirmed .. " bestätigte Abschlüsse")
        pane.qtext1:SetText("Passenden Charakter auswählen")
        pane.qtext2:SetText("QR-Code scannen oder Foto wählen")
        pane.qtext3:SetText("3   Anzahl prüfen und übernehmen")
        pane.qtext4:SetText("Bestehende Häkchen bleiben erhalten.")
        pane.qtext5:SetText("Nur doppelt bestätigte IDs. Kein Name im Code.")
        pane.qtext6:SetText("TCS  " .. T.version .. "    /    A    ·    R2 für große Ansicht")
        caption=#scan.confirmed.." Abschlüsse    ·    R2 für Ansicht A"
        payload,err=T.Export(scan)
    end
    if not payload then
        pane.warning:SetText("Kein Export")
        pane.reason:SetText(err)
        return
    end
    if pane.lastCode~=payload then
        pane.lastCode=nil
        pane.tileCode=nil
        local ok,mat=T.MakeMatrix(payload,2)
        if not ok or #mat~=77 then error("QR") end
        pane.rects=T.Rectangles(mat)
        pane.lastCode=payload
    end
    pane.warning:SetText("")
    pane.reason:SetText("")
    if useLarge then
        -- Never pass offsets from the scaled menu to a texture composite.
        pane.window:SetScale(1)
        local w,h=GuiRoot:GetDimensions()
        local step=math.floor(math.min(h-200,w-110)/85)
        if step<3 then error("QR size") end
        local side=85*step
        pane.shade:SetDimensions(w,h+80)
        pane.largeSheet:SetDimensions(side,side)
        if not pane.ink then
            local surface=WINDOW_MANAGER:CreateControl(nil,pane.largeSheet,CT_TEXTURECOMPOSITE)
            surface:SetAnchor(TOPLEFT,pane.largeSheet,TOPLEFT,0,0)
            surface:SetDrawLayer(DL_OVERLAY)
            surface:SetPixelRoundingEnabled(false)
            pane.ink=surface
        end
        pane.ink:SetDimensions(side,side)
        T.PaintLarge(pane.ink,pane.rects,step)
        pane.caption:SetText("TCS " .. T.version .. "    /    B    ·    " .. caption)
        pane.qr:SetHidden(true)
        pane.large:SetHidden(false)
        return
    end
    if pane.tileCode==payload then
        pane.sheet:SetHidden(false)
        return
    end
    pane.warning:SetText("QR-Code wird aufgebaut …")
    pane.reason:SetText("Bitte kurz warten.")
    local job={next=1}
    pane.job=job
    local function advance()
        if pane.job~=job then return end
        local done
        done,job.next=T.PaintTiles(pane.tiles,pane.sheet,pane.rects,job.next,72)
        if done then
            EM:UnregisterForUpdate(PAINT)
            pane.job=nil
            pane.tileCode=payload
            pane.warning:SetText("")
            pane.reason:SetText("")
            pane.sheet:SetHidden(false)
        end
    end
    EM:RegisterForUpdate(PAINT,16,function()
        if pane.job==job then safePaint(advance) end
    end)
end

local function list()
    if mode == 1 then return selected end
    if mode == 3 then return scan.review end
    if mode == 4 then return T.catalog end
    return scan.confirmed
end
local function stride() return mode == 5 and 72 or 6 end
local function pages() return math.max(1, math.ceil(#list() / stride())) end
local function summary()
    return #scan.confirmed .. " von " .. #T.catalog .. " IDs doppelt bestätigt"
end
local function details()
    local a = scan.complete and ("Liste " .. scan.count .. "  ·  davon außerhalb " .. scan.other)
              or (scan.problem or "Liste unvollständig")
    return "Einzeln ja " .. scan.positive .. "  ·  " .. a .. "  ·  Prüffälle " .. #scan.review
end
local function message()
    if not scan.complete then return "Abschlussliste unvollständig. Fragezeichen zeigen fehlende Angaben." end
    if scan.errors > 0 then return scan.errors .. " Einzelabfragen ohne Antwort. Diese IDs bleiben unklar." end
    if #scan.review > 0 then return "Widersprüche findest du unter Prüffälle. Nur ein doppeltes Ja zählt." end
    if #scan.confirmed == 0 then return "Kein Treffer. Prüfe Charakter, Server und eine sicher erledigte Quest." end
    return "Beide Abfragen stimmen überein. Kein Nachweis bedeutet nicht zwingend offen."
end
local function clearRows(headers)
    for _, h in ipairs(pane.headers) do h:SetHidden(not headers) end
    for _, row in ipairs(pane.rows) do
        for j=1,5 do row[j]:SetText("") end
        row.long:SetText("")
    end
end
local function draw()
    if not pane or not scan or quiet then return end
    stopDrawing()
    local qr=mode==6 and scan.done
    pane.normal:SetHidden(qr)
    pane.qr:SetHidden(not qr)
    if qr then safePaint(showQR) return end
    if not scan.done then
        clearRows(false)
        if sticker then
            local collect=sticker=="collect"
            pane.total:SetText(collect and "Sammlungen werden gelesen …" or "Stickerbuch wird gelesen …")
            pane.stats:SetText("Accountweit auf diesem Server  ·  Nur Freischaltungen")
            pane.view:SetText(collect and "Sammlungen" or "Setgegenstände")
            pane.page:SetText("")
            pane.rows[1].long:SetText(scan.checked..(collect and " geprüft   ·   " or " Sets geprüft   ·   ")..scan.count.." gefunden")
            pane.hint:SetText("Bitte kurz warten. Zurück bricht die Prüfung ab.")
            pane.note:SetText("Kein automatischer Upload. Du bestätigst den Import in der Chronik.")
            return
        end
        pane.total:SetText("Questverlauf wird geprüft …")
        pane.stats:SetText("Aktueller Charakter  ·  Keine Datenübertragung")
        pane.view:SetText("Abgleich mit der Chronik")
        pane.page:SetText("")
        pane.rows[1].long:SetText("Abschlussliste   ·   " .. scan.count .. " Einträge gelesen")
        pane.rows[2].long:SetText("Einzelabfragen   ·   " .. scan.checked .. " / " .. #T.catalog)
        pane.hint:SetText("Zurück beendet die Prüfung.")
        pane.note:SetText("Archivierte Aufgaben sind ausgenommen.")
        return
    end
    local ids = list()
    page = math.max(1,math.min(page,pages()))
    local start = (page-1)*stride()+1
    clearRows(mode ~= 5)
    pane.total:SetText(summary())
    pane.stats:SetText(details())
    pane.view:SetText(views[mode] .. "   ·   " .. #ids)
    pane.page:SetText("Seite " .. page .. " / " .. pages())
    pane.hint:SetText(message())
    pane.note:SetText("QR-Export   " .. command .. " quests     ·     Eigene Stichprobe   " .. command .. " 1799 4887")
    if mode == 5 then
        pane.hint:SetText("Jede Seite ist eine eigene JSON-Liste. Nur doppelt bestätigte Quest-IDs.")
        pane.note:SetText("Lokale Anzeige  ·  Es wird nichts gespeichert oder verschickt.")
    end
    if #ids == 0 then
        pane.rows[1].long:SetText(mode == 3 and "Keine Abweichungen oder fehlenden Antworten." or "Keine bestätigten Abschlüsse.")
        return
    end
    if mode == 5 then
        local last = math.min(start+stride()-1,#ids)
        for i=start,last,12 do
            local finish = math.min(i+11,last)
            local nums = {}
            for j=i,finish do nums[#nums+1] = tostring(ids[j]) end
            pane.rows[1+math.floor((i-start)/12)].long:SetText((i==start and "[ " or "  ") ..
                table.concat(nums,", ") .. (finish==last and " ]" or ","))
        end
        return
    end
    for i=1,6 do
        local id = ids[start+i-1]
        if id then
            local r, ui = T.Row(scan,id), pane.rows[i]
            ui[1]:SetText(tostring(id))
            ui[2]:SetText(r.title)
            ui[3]:SetText(r.direct)
            ui[4]:SetText(r.list)
            local color = r.code == "confirmed" and green or (r.code=="absent" and muted or amber)
            ui[5]:SetColor(color[1],color[2],color[3],1)
            ui[5]:SetText(r.label)
        end
    end
end

local function report()
    chat(summary())
    chat(details())
    for _,id in ipairs(selected) do
        local r = T.Row(scan,id)
        chat(id .. "  " .. r.title .. "  ·  " .. r.direct .. " / " .. r.list .. "  ·  " .. r.label)
    end
    chat(message())
end

local function cancel()
    EM:UnregisterForUpdate(TICK)
    EM:UnregisterForUpdate(NAME .. "Open")
    scan = nil
    stopDrawing()
    if pane then
        pane.lastCode=nil
        pane.tileCode=nil
        pane.rects=nil
        if pane.ink then pane.ink:ClearAllSurfaces() end
    end
end
local function close()
    T.CancelCapture()
    cancel()
    hero=nil
    if scene and scene:IsShowing() then SCENE_MANAGER:HideCurrentScene() end
end
local function blocked()
    return IsUnitInCombat and IsUnitInCombat("player")
end
local function start()
    if blocked() then close() return end
    cancel()
    if hero then scan=hero page=1 draw() return end
    scan = sticker=="collect" and T.NewCollection() or sticker and T.NewBook() or T.NewScan()
    local advance = sticker=="collect" and T.StepCollection or sticker and T.StepBook or T.Step
    if sticker then page=1 end
    local current = scan
    local ticks = 0
    draw()
    EM:RegisterForUpdate(TICK, 16, function()
        if scan ~= current then return end
        ticks = ticks + 1
        if advance(scan,72) then
            EM:UnregisterForUpdate(TICK)
            if quiet then
                report()
                scan = nil
            else
                draw()
            end
        elseif not quiet and ticks % 8 == 0 then
            draw()
        end
    end)
end
local function move(delta)
    if not scan or not scan.done then return end
    if sticker or hero then
        if scan.codes and #scan.codes>1 then
            page=(page-1+delta)%#scan.codes+1
            draw()
        end
        return
    end
    if mode==6 then
        useLarge=not useLarge
        draw()
        return
    end
    page = (page - 1 + delta) % pages() + 1
    draw()
end
local function cycle()
    if not scan or not scan.done then return end
    if sticker or hero then
        useLarge=not useLarge
        draw()
        return
    end
    mode, page = (mode % #views) + 1, 1
    draw()
end
local function initScene()
    pane = buildPanel()
    scene = ZO_Scene:New(SCENE,SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    if MINIMIZE_CHAT_FRAGMENT then scene:AddFragment(MINIMIZE_CHAT_FRAGMENT) end
    scene:AddFragment(ZO_SimpleSceneFragment:New(pane.window))
    keys = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        KEYBIND_STRIP:GetDefaultGamepadBackButtonDescriptor(),
        { name = "Ansicht", keybind = "UI_SHORTCUT_PRIMARY", callback = cycle },
        { name = "Zurückblättern", keybind = "UI_SHORTCUT_LEFT_TRIGGER", callback = function() move(-1) end },
        { name = "Weiter", keybind = "UI_SHORTCUT_RIGHT_TRIGGER", callback = function() move(1) end },
        { name = function() return hero and "Erster Code" or "Neu prüfen" end, keybind = "UI_SHORTCUT_SECONDARY", callback = start },
    }
    scene:RegisterCallback("StateChange", function(_,state)
        if state == SCENE_SHOWING then
            local w,h = GuiRoot:GetDimensions()
            pane.scale=math.min(1.35, w/1180, h/780)
            pane.window:SetScale(pane.scale)
            if not registered then
                KEYBIND_STRIP:AddKeybindButtonGroup(keys)
                registered = true
            end
            start()
        elseif state == SCENE_HIDING or state == SCENE_HIDDEN then
            if registered then
                KEYBIND_STRIP:RemoveKeybindButtonGroup(keys)
                registered = false
            end
            if not quiet then cancel() end
        end
    end)
end
local function available()
    return IsInGamepadPreferredMode and IsInGamepadPreferredMode() and
        ZO_Scene and SCENE_MANAGER and ZO_SimpleSceneFragment and
        FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW and
        KEYBIND_STRIP and KEYBIND_STRIP.GetDefaultGamepadBackButtonDescriptor and
        GuiRoot and WINDOW_MANAGER
end
local function run(text)
    T.CancelCapture()
    text = (text or ""):lower():match("^%s*(.-)%s*$")
    if text=="quests" then text="qr"
    elseif text=="battle" or text:match("^battle%s") then text="dps"..text:sub(7) end
    if text=="dps" or text:match("^dps%s") then
        local action=text:sub(4):match("^%s*(.-)%s*$")
        if action=="qr" and not available() then chat("QR-Export benötigt den Gamepad-Modus.") return end
        close()
        local data=T.DummyCommand(action,chat)
        if data then
            hero,sticker,useLarge,quiet,mode,page=data,false,false,false,6,1
            EM:RegisterForUpdate(NAME .. "Open",300,function()
                EM:UnregisterForUpdate(NAME .. "Open")
                if blocked() then return end
                if not scene then initScene() end
                SCENE_MANAGER:Show(SCENE)
            end)
        end
        return
    end
    if text == "aus" then T.AbortDummy() close() return end
    if text == "help" or text == "hilfe" or text == "?" then
        chat(command .. "  ·  Stichprobe und Abgleich mit der Chronik")
        chat(command .. " quests  ·  Questabschlüsse, auch qr oder qr2")
        chat(command .. " char  ·  Charakter, einmal Waffen wechseln. char1 für nur eine Leiste")
        chat(command .. " battle  ·  Puppentest. Danach battle qr, battle stop oder battle aus")
        chat(command .. " sets  ·  Stickerbuch, R2 weiter, L2 zurück")
        chat(command .. " collect  ·  Sammlungen, R2 weiter, L2 zurück")
        chat(command .. " 1799 4887  ·  Bis zu sechs reguläre IDs")
        chat(command .. " kurz 1799  ·  Textausgabe im lokalen Chat")
        chat(command .. " aus  ·  Abbrechen")
        return
    end
    if blocked() then chat("Bitte erst nach dem Kampf prüfen.") return end
    if text=="char" or text=="char1" then
        if not available() then chat("QR-Export benötigt den Gamepad-Modus.") return end
        close()
        T.StartCapture(text=="char1",function(data)
            if blocked() then return end
            hero,sticker,useLarge,quiet,mode,page=data,false,false,false,6,1
            if not scene then initScene() end
            SCENE_MANAGER:Show(SCENE)
        end,chat)
        return
    end
    local book=text=="collect" and "collect" or text=="sets" or text=="sets2"
    local big=text=="qr2" or text=="sets2"
    local wantQR=text=="qr" or big or book
    if wantQR then text="" end
    local isText = text == "kurz" or text:match("^kurz%s") ~= nil
    if isText then text = text:sub(5) end
    local ids,err = T.Select(text)
    if not ids then chat(err) return end
    quiet = isText or not available()
    if wantQR and quiet then chat("QR-Export benötigt den Gamepad-Modus.") return end
    hero=nil
    sticker=book
    useLarge=big
    selected,mode,page = ids,wantQR and 6 or 1,1
    if quiet then
        close()
        start()
        return
    end
    if scene and scene:IsShowing() then start() return end
    cancel()
    -- Give the on-screen keyboard and gamepad chat time to close first.
    EM:RegisterForUpdate(NAME .. "Open",300,function()
        EM:UnregisterForUpdate(NAME .. "Open")
        if blocked() then return end
        if not scene then initScene() end
        SCENE_MANAGER:Show(SCENE)
    end)
end
local function load(_,addon)
    if addon ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    if SLASH_COMMANDS[command] then command = "/tamrielchroniclesync" end
    if not SLASH_COMMANDS[command] then SLASH_COMMANDS[command] = run end
    if not SLASH_COMMANDS["/chronik"] then SLASH_COMMANDS["/chronik"] = run end
    EM:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, function(_,combat)
        if combat then close() end
    end)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function() T.AbortDummy() close() end)
end
EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, load)
