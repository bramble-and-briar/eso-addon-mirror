-- ImperialBossTimer (deo Imperial UI Suite)
if ImperialUI.Use("ImperialBossTimer") then
-- Imperial Boss Timer
-- Odbrojava respawn world bossova u svakoj zoni i prikazuje ih zlatnim kruzicima na mapi.
-- Bossovi i njihove pozicije se citaju iz igre (POI oznake), pa radi u svim zonama.

ImperialBossTimer = ImperialBossTimer or {}
local IBT = ImperialBossTimer
IBT.name = "ImperialBossTimer"

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local GOLD       = { 0.79, 0.65, 0.35 }
local GOLD_LIGHT = { 0.95, 0.87, 0.65 }
local CRIMSON    = { 0.33, 0.06, 0.06 }
local BG         = { 0.10, 0.06, 0.055 }
-- boje stanja: zuto = ziv, zeleno = u borbi, crveno = mrtav
local C_ALIVE    = { 1.00, 0.84, 0.20 }
local C_FIGHT    = { 0.35, 0.85, 0.38 }
local C_DEAD     = { 0.92, 0.26, 0.22 }

local TITLE_FONT = "$(ANTIQUE_FONT)|18|soft-shadow-thick"
local ZONE_FONT  = "$(ANTIQUE_FONT)|14|soft-shadow-thin"
local ROW_FONT   = "$(MEDIUM_FONT)|15|soft-shadow-thin"
local BTN_FONT   = "$(BOLD_FONT)|20|soft-shadow-thick"

local HEADER_H = 52
local ROW_H    = 24
local MAX_ROWS = 30

local PIN_ALIVE = "ImperialBossTimer_PinAlive"
local PIN_FIGHT = "ImperialBossTimer_PinFight"
local PIN_DEAD  = "ImperialBossTimer_PinDead"
local TEX_ALIVE = "ImperialUISuite/textures/boss/pin_alive.dds"
local TEX_FIGHT = "ImperialUISuite/textures/boss/pin_fight.dds"
local TEX_DEAD  = "ImperialUISuite/textures/boss/pin_dead.dds"

local defaults = {
    timers      = {},   -- ["zoneId:poiIndex"] = vreme smrti (GetTimeStamp)
    respawn     = 306,  -- podrazumevano vreme respawna u sekundama (~5 min)
    zoneRespawn = {},   -- ["zoneId"] = posebno vreme za zonu
    point       = TOPRIGHT,
    relPoint    = TOPRIGHT,
    x           = -40,
    y           = 260,
    width       = 300,
    height      = 260,
    collapsed   = false,
    locked      = false,
    hidden      = false,
    bgAlpha     = 0.9,
    alerts      = true,
    mapPins     = true,
}

IBT.bosses   = {}
IBT.rows     = {}
IBT.alerted  = {}
IBT.wasDead  = {}
IBT.blink    = false
IBT.fightKey  = nil   -- boss sa kojim se neko trenutno bori
IBT.fightPct  = nil   -- preostali health tog bossa (0-1)
IBT.fightLast = 0

------------------------------------------------------------
-- Pomocne funkcije
------------------------------------------------------------
local function Print(msg)
    d("|cC9A55A[Boss Timer]|r " .. msg)
end

local function FormatTime(sec)
    sec = math.max(0, math.ceil(sec))
    return string.format("%d:%02d", math.floor(sec / 60), sec % 60)
end

local function Texture(parent, layer, level, c, a)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetDrawLayer(layer)
    t:SetDrawLevel(level)
    t:SetColor(c[1], c[2], c[3], a or 1)
    return t
end

local function Label(parent, font, c, align)
    local l = WM:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font)
    l:SetColor(c[1], c[2], c[3], 1)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    l:SetDrawLayer(DL_OVERLAY)
    return l
end

-- okvir od cetiri tanke linije
local function Frame(parent, inset, thick, c, a, level)
    local function edge()
        return Texture(parent, DL_BACKGROUND, level, c, a)
    end
    local top = edge()
    top:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, inset)
    top:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -inset, inset)
    top:SetHeight(thick)
    local bottom = edge()
    bottom:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, inset, -inset)
    bottom:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -inset, -inset)
    bottom:SetHeight(thick)
    local left = edge()
    left:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, inset)
    left:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, inset, -inset)
    left:SetWidth(thick)
    local right = edge()
    right:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -inset, inset)
    right:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -inset, -inset)
    right:SetWidth(thick)
end

local function IsGroupBossIcon(icon)
    return icon ~= nil and string.find(icon, "groupboss", 1, true) ~= nil
end

------------------------------------------------------------
-- Tajmeri
------------------------------------------------------------
function IBT.GetRespawn(zoneId)
    local custom = IBT.sv.zoneRespawn[tostring(zoneId)]
    return custom or IBT.sv.respawn
end

-- vraca preostale sekunde ili nil ako je boss ziv
function IBT.GetRemainingByKey(key, zoneId)
    local died = IBT.sv.timers[key]
    if not died then return nil end
    local left = died + IBT.GetRespawn(zoneId) - GetTimeStamp()
    if left <= 0 then
        IBT.sv.timers[key] = nil
        return nil
    end
    return left
end

function IBT.GetRemaining(boss)
    return IBT.GetRemainingByKey(boss.key, IBT.zoneId)
end

-- "dead", "fight" ili "alive"
function IBT.GetStateByKey(key, zoneId)
    if IBT.GetRemainingByKey(key, zoneId) then return "dead" end
    if IBT.fightKey == key then return "fight" end
    return "alive"
end

function IBT.MarkKilled(boss, force)
    if not boss then return false end
    local zoneId = boss.zoneId or IBT.zoneId
    local now = GetTimeStamp()
    local prev = IBT.sv.timers[boss.key]
    if prev and now - prev < 60 and not force then return true end -- vec zabelezeno
    IBT.sv.timers[boss.key] = now
    IBT.alerted[boss.key] = nil
    if IBT.fightKey == boss.key then
        IBT.fightKey, IBT.fightPct = nil, nil
    end
    IBT.wasDead[boss.key] = true
    Print(boss.name .. " was killed. Respawn in " .. FormatTime(IBT.GetRespawn(zoneId)) .. ".")
    IBT.RefreshPanel()
    IBT.RefreshPins()
    return true
end

------------------------------------------------------------
-- Citanje bossova iz trenutne zone
------------------------------------------------------------
local function CleanName(name)
    return zo_strformat("<<C:1>>", name or "")
end

function IBT.ScanZone()
    local zoneIndex = GetUnitZoneIndex("player")
    IBT.zoneIndex = zoneIndex
    IBT.zoneId = GetZoneId(zoneIndex)
    IBT.zoneName = CleanName(GetZoneNameByIndex(zoneIndex))
    ZO_ClearNumericallyIndexedTable(IBT.bosses)

    for poi = 1, GetNumPOIs(zoneIndex) do
        local x, y, _, icon = GetPOIMapInfo(zoneIndex, poi)
        if IsGroupBossIcon(icon) then
            table.insert(IBT.bosses, {
                key      = IBT.zoneId .. ":" .. poi,
                poiIndex = poi,
                name     = CleanName(GetPOIInfo(zoneIndex, poi)),
                x        = x,
                y        = y,
            })
        end
    end
    IBT.RefreshPanel()
end

-- trazi boss koji je najblizi igracu
function IBT.FindNearbyBoss()
    if #IBT.bosses == 0 then return nil end

    for _, boss in ipairs(IBT.bosses) do
        local _, _, _, _, _, _, _, isNearby = GetPOIMapInfo(IBT.zoneIndex, boss.poiIndex)
        if isNearby then return boss end
    end

    -- rezerva: udaljenost na mapi zone
    if not ZO_WorldMap_IsWorldMapShowing() then
        SetMapToPlayerLocation()
    end
    if GetMapType() ~= MAPTYPE_ZONE or GetCurrentMapZoneIndex() ~= IBT.zoneIndex then
        return nil
    end
    local px, py = GetMapPlayerPosition("player")
    local best, bestDist
    for _, boss in ipairs(IBT.bosses) do
        local dist = (boss.x - px) ^ 2 + (boss.y - py) ^ 2
        if not bestDist or dist < bestDist then
            best, bestDist = boss, dist
        end
    end
    if bestDist and bestDist < 0.0025 then -- oko 5% sirine mape
        return best
    end
    return nil
end

------------------------------------------------------------
-- Prepoznavanje smrti bossa (boss health bar u igri)
------------------------------------------------------------
local function AllBossesDead(deadTag)
    for i = 1, (MAX_BOSSES or 12) do
        local tag = "boss" .. i
        if tag ~= deadTag and DoesUnitExist(tag) then
            local hp = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
            if hp and hp > 0 and not IsUnitDead(tag) then
                return false
            end
        end
    end
    return true
end

local function OnBossDied(unitTag)
    if IsUnitInDungeon("player") then return end
    if #IBT.bosses == 0 then return end
    if not AllBossesDead(unitTag) then return end -- za bossove koji dolaze u grupi
    IBT.MarkKilled(IBT.FindNearbyBoss())
end

-- ukupan preostali health svih bossova u blizini (0-1), ili nil ako nema zivih
local function GetBossFightHealth()
    local cur, max, anyAlive = 0, 0, false
    for i = 1, (MAX_BOSSES or 12) do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then
            local hp, _, effMax = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
            if effMax and effMax > 0 then
                cur = cur + hp
                max = max + effMax
                if hp > 0 then anyAlive = true end
            end
        end
    end
    if max == 0 or not anyAlive then return nil end
    return cur / max
end

-- proverava da li se neko bori sa world bossom u tvojoj blizini
function IBT.UpdateFight()
    local now = GetFrameTimeSeconds()
    local pct = nil
    if not IsUnitInDungeon("player") and #IBT.bosses > 0 then
        pct = GetBossFightHealth()
    end

    if pct and pct < 0.999 then
        if not IBT.fightKey then
            local boss = IBT.FindNearbyBoss()
            if boss and not IBT.GetRemaining(boss) then
                IBT.fightKey = boss.key
                IBT.RefreshPins()
            end
        end
        if IBT.fightKey then
            IBT.fightPct = pct
            IBT.fightLast = now
        end
    elseif IBT.fightKey and now - IBT.fightLast > 5 then
        -- boss se resetovao ili su svi otisli
        IBT.fightKey, IBT.fightPct = nil, nil
        IBT.RefreshPins()
    end
end

local function OnBossHealth(_, unitTag, _, _, value, max)
    if value == 0 and max and max > 0 then
        OnBossDied(unitTag)
    end
end

local function OnDeathState(_, unitTag, isDead)
    if isDead then
        OnBossDied(unitTag)
    end
end

------------------------------------------------------------
-- Prozor (ram)
------------------------------------------------------------
local function SavePosition(self)
    local _, point, _, relPoint, x, y = self:GetAnchor(0)
    local sv = IBT.sv
    sv.point, sv.relPoint, sv.x, sv.y = point, relPoint, x, y
end

function IBT.Layout()
    if not IBT.panel then return end
    local h = IBT.panel:GetHeight()
    local fit = IBT.sv.collapsed and 0 or math.floor((h - HEADER_H - 10) / ROW_H)
    IBT.visibleRows = zo_clamp(fit, 0, MAX_ROWS)
    IBT.RefreshPanel()
end

function IBT.ApplyCollapse()
    local sv = IBT.sv
    if sv.collapsed then
        IBT.panel:SetHeight(HEADER_H)
        IBT.collapseBtn:SetText("+")
        IBT.divider:SetHidden(true)
    else
        IBT.panel:SetHeight(sv.height)
        IBT.collapseBtn:SetText("-")
        IBT.divider:SetHidden(false)
    end
    IBT.ApplyLock()
    IBT.Layout()
end

function IBT.ApplyLock()
    local sv = IBT.sv
    local canResize = not sv.locked and not sv.collapsed
    IBT.panel:SetMovable(not sv.locked)
    IBT.panel:SetMouseEnabled(not sv.locked)
    IBT.panel:SetResizeHandleSize(canResize and 8 or 0)
    IBT.grip:SetHidden(not canResize)
end

function IBT.SetShown(show)
    IBT.sv.hidden = not show
    if show then
        HUD_SCENE:AddFragment(IBT.fragment)
        HUD_UI_SCENE:AddFragment(IBT.fragment)
    else
        HUD_SCENE:RemoveFragment(IBT.fragment)
        HUD_UI_SCENE:RemoveFragment(IBT.fragment)
        IBT.panel:SetHidden(true)
    end
end

function IBT.CreatePanel()
    local sv = IBT.sv
    local tlw = WM:CreateTopLevelWindow("ImperialBossTimerPanel")
    IBT.panel = tlw
    tlw:SetClampedToScreen(true)
    tlw:SetDimensionConstraints(220, HEADER_H, 700, 900)
    tlw:SetDimensions(sv.width, sv.height)
    tlw:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x, sv.y)
    tlw:SetHidden(true)

    tlw:SetHandler("OnMoveStop", SavePosition)
    tlw:SetHandler("OnResizeStop", function(self)
        if not IBT.sv.collapsed then
            IBT.sv.width, IBT.sv.height = self:GetDimensions()
        end
        SavePosition(self)
        IBT.Layout()
    end)
    tlw:SetHandler("OnRectChanged", function() IBT.Layout() end)

    -- pozadina i imperijalni okvir
    IBT.bg = Texture(tlw, DL_BACKGROUND, 0, BG, sv.bgAlpha)
    IBT.bg:SetAnchorFill(tlw)
    Frame(tlw, 0, 1, { 0.07, 0.04, 0.02 }, 1, 1)
    Frame(tlw, 1, 2, GOLD, 1, 2)
    Frame(tlw, 5, 1, CRIMSON, 1, 2)

    -- naslov i zona
    local title = Label(tlw, TITLE_FONT, GOLD_LIGHT)
    title:SetAnchor(TOPLEFT, tlw, TOPLEFT, 12, 7)
    title:SetText("World Boss Timers")

    IBT.zoneLabel = Label(tlw, ZONE_FONT, GOLD)
    IBT.zoneLabel:SetAnchor(TOPLEFT, tlw, TOPLEFT, 12, 28)
    IBT.zoneLabel:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -40, 28)
    IBT.zoneLabel:SetMaxLineCount(1)
    IBT.zoneLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    -- dugme za skupljanje / otvaranje
    local btn = Label(tlw, BTN_FONT, GOLD_LIGHT, TEXT_ALIGN_CENTER)
    btn:SetDimensions(26, 26)
    btn:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -9, 8)
    btn:SetMouseEnabled(true)
    btn:SetHandler("OnMouseUp", function(_, _, upInside)
        if upInside then
            IBT.sv.collapsed = not IBT.sv.collapsed
            IBT.ApplyCollapse()
        end
    end)
    btn:SetHandler("OnMouseEnter", function(self) self:SetColor(1, 1, 1, 1) end)
    btn:SetHandler("OnMouseExit", function(self) self:SetColor(GOLD_LIGHT[1], GOLD_LIGHT[2], GOLD_LIGHT[3], 1) end)
    IBT.collapseBtn = btn

    -- zlatna linija ispod naslova
    IBT.divider = Texture(tlw, DL_CONTROLS, 0, GOLD, 0.8)
    IBT.divider:SetAnchor(TOPLEFT, tlw, TOPLEFT, 10, HEADER_H - 4)
    IBT.divider:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -10, HEADER_H - 4)
    IBT.divider:SetHeight(1)

    -- oznaka za promenu velicine u donjem desnom uglu
    IBT.grip = Texture(tlw, DL_OVERLAY, 1, GOLD, 0.9)
    IBT.grip:SetDimensions(9, 9)
    IBT.grip:SetTextureRotation(math.pi / 4)
    IBT.grip:SetAnchor(BOTTOMRIGHT, tlw, BOTTOMRIGHT, -6, -6)

    -- redovi sa bossovima
    for i = 1, MAX_ROWS do
        local y = HEADER_H + 2 + (i - 1) * ROW_H
        local row = WM:CreateControl(nil, tlw, CT_CONTROL)
        row:SetHeight(ROW_H)
        row:SetAnchor(TOPLEFT, tlw, TOPLEFT, 12, y)
        row:SetAnchor(TOPRIGHT, tlw, TOPRIGHT, -12, y)

        row.dot = Texture(row, DL_CONTROLS, 1, GOLD, 1)
        row.dot:SetDimensions(7, 7)
        row.dot:SetTextureRotation(math.pi / 4)
        row.dot:SetAnchor(LEFT, row, LEFT, 2, 0)

        row.time = Label(row, ROW_FONT, C_ALIVE, TEXT_ALIGN_RIGHT)
        row.time:SetDimensions(86, ROW_H)
        row.time:SetAnchor(RIGHT, row, RIGHT, 0, 0)

        row.label = Label(row, ROW_FONT, GOLD_LIGHT)
        row.label:SetHeight(ROW_H)
        row.label:SetAnchor(LEFT, row, LEFT, 16, 0)
        row.label:SetAnchor(RIGHT, row.time, LEFT, -6, 0)
        row.label:SetMaxLineCount(1)
        row.label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

        row.line = Texture(row, DL_CONTROLS, 0, GOLD, 0.18)
        row.line:SetAnchor(BOTTOMLEFT, row, BOTTOMLEFT, 0, 0)
        row.line:SetAnchor(BOTTOMRIGHT, row, BOTTOMRIGHT, 0, 0)
        row.line:SetHeight(1)

        row:SetHidden(true)
        IBT.rows[i] = row
    end

    IBT.fragment = ZO_HUDFadeSceneFragment:New(tlw)
    IBT.ApplyCollapse()
    IBT.SetShown(not sv.hidden)
end

local function SetRowText(row, name, time, timeColor, dotColor, isHeader)
    row.label:SetText(name)
    if isHeader then
        row.label:SetFont(ZONE_FONT)
        row.label:SetColor(GOLD[1], GOLD[2], GOLD[3], 1)
    else
        row.label:SetFont(ROW_FONT)
        row.label:SetColor(GOLD_LIGHT[1], GOLD_LIGHT[2], GOLD_LIGHT[3], 1)
    end
    row.time:SetText(time or "")
    if timeColor then
        row.time:SetColor(timeColor[1], timeColor[2], timeColor[3], 1)
    end
    row.dot:SetHidden(dotColor == nil)
    if dotColor then
        row.dot:SetColor(dotColor[1], dotColor[2], dotColor[3], 1)
    end
    row.time:SetAlpha(1)
end

-- stanje jednog bossa za prikaz: tekst, boja, da li trepce
local function BossDisplay(key, zoneId)
    local left = IBT.GetRemainingByKey(key, zoneId)
    if left then
        -- crveno: mrtav, odbrojavanje do respawna
        return FormatTime(left), C_DEAD, left <= 30
    end
    local pct = (IBT.fightKey == key) and IBT.fightPct or nil
    if pct then
        -- zeleno: neko se bori, prikazan preostali health
        return "Fight " .. zo_round(pct * 100) .. "%", C_FIGHT, false
    end
    -- zuto: ziv, niko ga ne napada
    return "Alive", C_ALIVE, false
end

-- pravi listu redova za prozor
local function BuildEntries()
    local e = {}
    if #IBT.bosses == 0 then
        table.insert(e, { name = "No world bosses in this zone" })
    end
    for _, b in ipairs(IBT.bosses) do
        local t, c, blink = BossDisplay(b.key, IBT.zoneId)
        table.insert(e, { name = b.name, time = t, color = c, blink = blink })
    end
    return e
end

function IBT.RefreshPanel()
    if not IBT.panel then return end
    IBT.zoneLabel:SetText(IBT.zoneName or "")

    local entries = BuildEntries()
    local count = #entries
    local visible = IBT.visibleRows or 0

    for i, row in ipairs(IBT.rows) do
        if i > visible or i > count then
            row:SetHidden(true)
        elseif i == visible and count > visible then
            row:SetHidden(false)
            SetRowText(row, string.format("+ %d more (enlarge the window)", count - visible + 1), "", nil, nil)
        else
            row:SetHidden(false)
            local en = entries[i]
            if en.header then
                SetRowText(row, en.name, "", nil, nil, true)
            else
                SetRowText(row, en.name, en.time, en.color, en.time and en.color or nil)
                if en.blink and IBT.blink then
                    row.time:SetAlpha(0.35)
                end
            end
        end
    end
end

------------------------------------------------------------
-- Obavestenja i tajmer koji kuca svake sekunde
------------------------------------------------------------
local function Alert(msg)
    if not IBT.sv.alerts then return end
    Print(msg)
    local sound = SOUNDS and (SOUNDS.DUEL_START or SOUNDS.DEFAULT_CLICK)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, sound, msg)
end

function IBT.Tick()
    if not IBT.panel then return end
    IBT.UpdateFight()
    local changed = false
    for _, boss in ipairs(IBT.bosses) do
        local left = IBT.GetRemaining(boss)
        if left then
            IBT.wasDead[boss.key] = true
            if left <= 30 and not IBT.alerted[boss.key] then
                IBT.alerted[boss.key] = true
                Alert(boss.name .. " respawns in 30 seconds!")
            end
        elseif IBT.wasDead[boss.key] then
            IBT.wasDead[boss.key] = nil
            IBT.alerted[boss.key] = nil
            changed = true
            Alert(boss.name .. " has respawned!")
        end
    end
    if changed then IBT.RefreshPins() end
    IBT.blink = not IBT.blink
    IBT.RefreshPanel()
end

------------------------------------------------------------
-- Zlatni kruzici na mapi sveta
------------------------------------------------------------
local PIN_FOR_STATE = { alive = PIN_ALIVE, fight = PIN_FIGHT, dead = PIN_DEAD }

local function MakePinLayout(wantState)
    return function(pinManager)
        if not IBT.sv or not IBT.sv.mapPins then return end
        if GetMapType() ~= MAPTYPE_ZONE then return end
        local zoneIndex = GetCurrentMapZoneIndex()
        if not zoneIndex then return end
        local zoneId = GetZoneId(zoneIndex)
        local pinType = _G[PIN_FOR_STATE[wantState]]

        for poi = 1, GetNumPOIs(zoneIndex) do
            local x, y, _, icon = GetPOIMapInfo(zoneIndex, poi)
            if IsGroupBossIcon(icon) then
                local key = zoneId .. ":" .. poi
                if IBT.GetStateByKey(key, zoneId) == wantState then
                    local tag = { key = key, zoneId = zoneId, name = zo_strformat("<<1>>", GetPOIInfo(zoneIndex, poi)) }
                    pinManager:CreatePin(pinType, tag, x, y)
                end
            end
        end
    end
end

local pinTooltip = {
    creator = function(pin)
        local _, tag = pin:GetPinTypeAndTag()
        if not tag then return end
        local left = IBT.GetRemainingByKey(tag.key, tag.zoneId)
        InformationTooltip:AddLine(tag.name, "ZoFontGameBold", GOLD_LIGHT[1], GOLD_LIGHT[2], GOLD_LIGHT[3])
        if left then
            InformationTooltip:AddLine("Dead - respawn in " .. FormatTime(left), "ZoFontGame", C_DEAD[1], C_DEAD[2], C_DEAD[3])
        elseif IBT.fightKey == tag.key then
            local pct = IBT.fightPct and zo_round(IBT.fightPct * 100) or 0
            InformationTooltip:AddLine("In combat - " .. pct .. "% health", "ZoFontGame", C_FIGHT[1], C_FIGHT[2], C_FIGHT[3])
        else
            InformationTooltip:AddLine("Alive", "ZoFontGame", C_ALIVE[1], C_ALIVE[2], C_ALIVE[3])
        end
    end,
    tooltip = ZO_MAP_TOOLTIP_MODE and ZO_MAP_TOOLTIP_MODE.INFORMATION or 1,
}

function IBT.RegisterPins()
    ZO_WorldMap_AddCustomPin(PIN_ALIVE, MakePinLayout("alive"), nil, { level = 45, texture = TEX_ALIVE, size = 44 }, pinTooltip)
    ZO_WorldMap_AddCustomPin(PIN_FIGHT, MakePinLayout("fight"), nil, { level = 47, texture = TEX_FIGHT, size = 48 }, pinTooltip)
    ZO_WorldMap_AddCustomPin(PIN_DEAD, MakePinLayout("dead"), nil, { level = 46, texture = TEX_DEAD, size = 44 }, pinTooltip)
    ZO_WorldMap_SetCustomPinEnabled(_G[PIN_ALIVE], true)
    ZO_WorldMap_SetCustomPinEnabled(_G[PIN_FIGHT], true)
    ZO_WorldMap_SetCustomPinEnabled(_G[PIN_DEAD], true)
end

function IBT.RefreshPins()
    for _, name in pairs(PIN_FOR_STATE) do
        if _G[name] then ZO_WorldMap_RefreshCustomPinsOfType(_G[name]) end
    end
end

------------------------------------------------------------
-- Komande: /wbt
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /wbt             - show / hide the window")
    d("  /wbt kill        - manually start the timer for the nearest boss")
    d("  /wbt clear       - clear the timers in this zone")
    d("  /wbt lock | unlock  - lock / unlock moving and resizing")
    d("  /wbt time 306    - default respawn time (seconds)")
    d("  /wbt zonetime 420  - custom time for this zone only (0 = clear)")
    d("  /wbt alerts on | off  - alerts before a respawn")
    d("  /wbt pins on | off    - gold circles on the map")
    d("  /wbt bg 90       - background opacity (0-100)")
    d("  /wbt reset       - reset the window position")
end

local function HandleSlash(args)
    local cmd, val = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IBT.sv

    if cmd == "" then
        IBT.SetShown(sv.hidden)
    elseif cmd == "kill" then
        if not IBT.MarkKilled(IBT.FindNearbyBoss(), true) then
            Print("No world boss found near you.")
        end
    elseif cmd == "clear" then
        local prefix = tostring(IBT.zoneId) .. ":"
        for key in pairs(sv.timers) do
            if string.sub(key, 1, #prefix) == prefix then sv.timers[key] = nil end
        end
        ZO_ClearTable(IBT.wasDead)
        ZO_ClearTable(IBT.alerted)
        IBT.RefreshPanel()
        IBT.RefreshPins()
        Print("Timers in this zone cleared.")
    elseif cmd == "lock" or cmd == "unlock" then
        sv.locked = (cmd == "lock")
        IBT.ApplyLock()
        Print(sv.locked and "Locked." or "Unlocked. Press . (period) for the cursor, then move the window or drag its edge.")
    elseif cmd == "time" and num then
        sv.respawn = zo_clamp(math.floor(num), 30, 3600)
        Print("Default respawn: " .. FormatTime(sv.respawn))
    elseif cmd == "zonetime" and num then
        if num <= 0 then
            sv.zoneRespawn[tostring(IBT.zoneId)] = nil
            Print("This zone now uses the default time.")
        else
            sv.zoneRespawn[tostring(IBT.zoneId)] = zo_clamp(math.floor(num), 30, 3600)
            Print("Respawn for " .. (IBT.zoneName or "this zone") .. ": " .. FormatTime(num))
        end
    elseif cmd == "alerts" and (val == "on" or val == "off") then
        sv.alerts = (val == "on")
        Print("Alerts: " .. val)
    elseif cmd == "pins" and (val == "on" or val == "off") then
        sv.mapPins = (val == "on")
        IBT.RefreshPins()
        Print("Map circles: " .. val)
    elseif cmd == "bg" and num then
        sv.bgAlpha = zo_clamp(num, 0, 100) / 100
        IBT.bg:SetAlpha(sv.bgAlpha)
    elseif cmd == "reset" then
        sv.point, sv.relPoint, sv.x, sv.y = defaults.point, defaults.relPoint, defaults.x, defaults.y
        sv.width, sv.height, sv.collapsed = defaults.width, defaults.height, false
        IBT.panel:ClearAnchors()
        IBT.panel:SetAnchor(sv.point, GuiRoot, sv.relPoint, sv.x, sv.y)
        IBT.panel:SetWidth(sv.width)
        IBT.ApplyCollapse()
        Print("Window reset to its default position.")
    else
        PrintHelp()
    end
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
local function OnPlayerActivated()
    IBT.fightKey, IBT.fightPct = nil, nil
    IBT.ScanZone()
    IBT.RefreshPins()
end

local function Initialize()
    -- komanda se registruje prva, da radi i ako nesto drugo pukne
    SLASH_COMMANDS["/wbt"] = HandleSlash

    -- posebna podesavanja za svaki server (EU / NA); stara se jednom kopiraju
    local world = GetWorldName()
    if ImperialBossTimer_SV and ImperialBossTimer_SV.Default and not ImperialBossTimer_SV[world] then
        ImperialBossTimer_SV[world] = ZO_DeepTableCopy(ImperialBossTimer_SV.Default)
    end
    IBT.sv = ZO_SavedVars:NewAccountWide("ImperialBossTimer_SV", 1, nil, defaults, world)
    IBT.sv.timers = IBT.sv.timers or {}
    IBT.sv.zoneRespawn = IBT.sv.zoneRespawn or {}

    EM:RegisterForUpdate(IBT.name .. "_Tick", 1000, IBT.Tick)
    IBT.CreatePanel()
    IBT.RegisterPins()
    EM:RegisterForEvent(IBT.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)

    EM:RegisterForEvent(IBT.name .. "_BossHP", EVENT_POWER_UPDATE, OnBossHealth)
    EM:AddFilterForEvent(IBT.name .. "_BossHP", EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "boss",
        REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_HEALTH)
    EM:RegisterForEvent(IBT.name .. "_BossDeath", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeathState)
    EM:AddFilterForEvent(IBT.name .. "_BossDeath", EVENT_UNIT_DEATH_STATE_CHANGED,
        REGISTER_FILTER_UNIT_TAG_PREFIX, "boss")
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialBossTimer") then return end
    EM:UnregisterForEvent(IBT.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EM:RegisterForEvent(IBT.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
