-- ImperialSkillTimer (deo Imperial UI Suite)
if ImperialUI.Use("ImperialSkillTimer") then
-- Imperial Skill Timer
-- Kad aktiviras skill, iznad njegovog slota na action baru odbrojava koliko jos traje.
-- Zlatni podebljani broj, zlatna traka koja se prazni, poslednje 3 sekunde narandzasto i trepce.
-- Mali broj iznad pokazuje koliko jos traje skill sa drugog bara (posle zamene bara).
-- U sklopu je i DPS meter: meri tvoju stetu u borbi.

ImperialSkillTimer = ImperialSkillTimer or {}
local IST = ImperialSkillTimer
IST.name = "ImperialSkillTimer"

local WM = WINDOW_MANAGER
local EM = EVENT_MANAGER

local SLOTS = { 3, 4, 5, 6, 7, 8 }   -- 5 skillova + ultimate
local GOLD  = { 0.97, 0.89, 0.66 }
local SOON  = { 0.90, 0.60, 0.32 }   -- prigusena narandzasta (pred istek)
local SOON_BAR = { 0.80, 0.52, 0.26 }
local BACKC = { 0.83, 0.73, 0.51 }
local BAR_GOLD = { 0.84, 0.71, 0.38 }

local defaults = {
    fontSize = 22,
    pos      = "inside", -- glavni broj: "inside" = na ikonici, "above" = iznad slota
    backBar  = true,   -- mali broj za skillove sa drugog bara
    dim      = true,   -- slot malo potamni dok skill traje
    progress = true,   -- zlatna traka koja se prazni
    offsetY  = 0,      -- pomeranje brojeva gore/dole
    soonSec  = 3,      -- od kada broj postaje narandzast i trepce
    decimals = 10,     -- ispod ovoliko sekundi prikazuje desetinke
    -- DPS meter
    dps        = true,
    dpsLocked  = true,
    dpsPoint   = LEFT,
    dpsRel     = LEFT,
    dpsX       = 30,
    dpsY       = 120,
    dpsScale   = 1,
}

IST.timers = {}      -- [hotbar][slot] = { endTime, duration, abilityId }
IST.byName = {}      -- [ime skilla] = { { bar, slot }, ... }
IST.ui = {}          -- [slot] = kontrole
IST.blink = false

------------------------------------------------------------
-- Pomocne funkcije
------------------------------------------------------------
local function Print(msg)
    d("|cC9A55A[Skill Timer]|r " .. msg)
end

local function Now()
    return GetFrameTimeSeconds()
end

local function CleanName(name)
    return zo_strformat("<<1>>", name or "")
end

local function Bars()
    return HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP
end

local function ActiveBar()
    return GetActiveHotbarCategory and GetActiveHotbarCategory() or HOTBAR_CATEGORY_PRIMARY
end

local function OtherBar()
    local primary, backup = Bars()
    return ActiveBar() == primary and backup or primary
end

local function BarTimers(bar)
    IST.timers[bar] = IST.timers[bar] or {}
    return IST.timers[bar]
end

local function SetTimer(bar, slot, abilityId, endTime)
    local now = Now()
    if not endTime or endTime <= now then return end
    local t = BarTimers(bar)[slot]
    if t and t.abilityId == abilityId and math.abs(t.endTime - endTime) < 0.05 then return end
    BarTimers(bar)[slot] = { endTime = endTime, duration = endTime - now, abilityId = abilityId }
end

------------------------------------------------------------
-- Koji skill je u kom slotu (oba bara)
------------------------------------------------------------
function IST.RebuildSlots()
    ZO_ClearTable(IST.byName)
    for _, bar in ipairs({ Bars() }) do
        for _, slot in ipairs(SLOTS) do
            local id = GetSlotBoundId(slot, bar)
            local t = BarTimers(bar)[slot]
            if t and t.abilityId ~= id then
                BarTimers(bar)[slot] = nil   -- skill u slotu je promenjen
            end
            if id and id ~= 0 then
                local name = CleanName(GetAbilityName(id))
                if name ~= "" then
                    IST.byName[name] = IST.byName[name] or {}
                    table.insert(IST.byName[name], { bar = bar, slot = slot, id = id })
                end
            end
        end
    end
end

------------------------------------------------------------
-- Dogadjaji
------------------------------------------------------------
-- skill aktiviran: trajanje iz igre
local CAST_WINDOW = 0.8   -- efekti koji se pojave ovoliko sekundi posle bacanja pripadaju skillu

-- najduze vreme navedeno u opisu skilla ("... for 20 seconds"), za skillove bez trajanja u API-ju
local descCache = {}
local DescSeconds

-- trajanje samog skilla: iz igre, a ako ga igra ne javlja, iz opisa skilla
function IST.OwnDuration(id)
    local ms = GetAbilityDuration(id) or 0
    if ms > 0 then return ms / 1000 end
    return DescSeconds(id)
end

DescSeconds = function(id)
    if descCache[id] ~= nil then return descCache[id] or nil end
    local text = GetAbilityDescription and GetAbilityDescription(id) or ""
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    local best
    for num in text:gmatch("(%d+%.?%d*)%s*[Ss]econd") do
        local v = tonumber(num)
        if v and v > 0 and v <= 120 and (not best or v > best) then best = v end
    end
    descCache[id] = best or false
    return best
end

local function OnSlotUsed(_, slot)
    if slot < 3 or slot > 8 then return end
    local bar = ActiveBar()
    local id = GetSlotBoundId(slot, bar)
    if not id or id == 0 then return end
    IST.lastCast = { bar = bar, slot = slot, id = id, time = Now() }
    local sec = IST.OwnDuration(id)
    if sec then
        BarTimers(bar)[slot] = nil   -- novo bacanje: kreni ispocetka sa trajanjem tog skilla
        SetTimer(bar, slot, id, Now() + sec)
    end
end

-- efekat koji si ti stavio (na sebe ili na metu): tacno vreme isteka
local function OnEffectChanged(_, changeType, _, effectName, unitTag, beginTime, endTime)
    if changeType == EFFECT_RESULT_FADED then return end
    if not endTime or not beginTime or endTime <= beginTime then return end
    local left = endTime - Now()
    if left <= 0 or left > 300 then return end
    local list = IST.byName[CleanName(effectName)]
    if list then
        for _, e in ipairs(list) do
            if IST.OwnDuration(e.id) then break end   -- skill ima svoje trajanje, efekti ga ne menjaju
            local t = BarTimers(e.bar)[e.slot]
            -- uzmi duze vreme (npr. ako je efekat na vise meta)
            if not t or t.endTime < endTime - 0.05 or t.abilityId ~= e.id then
                SetTimer(e.bar, e.slot, e.id, endTime)
            end
        end
        return
    end

    -- efekat sa drugim imenom (npr. Cephaliarch's Flail -> Abyssal Ink):
    -- ako se pojavio odmah posle bacanja skilla, pripada tom skillu (uzima se najduzi)
    -- samo efekti na protivniku (ne buffovi na tebi od setova i pasiva),
    -- i ne duzi od vremena iz opisa skilla
    local c = IST.lastCast
    if c and IST.OwnDuration(c.id) then return end   -- skill ima svoje trajanje
    local limit = 61
    if c and unitTag ~= "player" and (Now() - c.time) <= CAST_WINDOW and left >= 1.5 and left <= limit then
        local t = BarTimers(c.bar)[c.slot]
        if not t or t.abilityId ~= c.id or t.endTime < endTime - 0.05 then
            SetTimer(c.bar, c.slot, c.id, endTime)
        end
    end
end

------------------------------------------------------------
-- Prikaz iznad slotova
------------------------------------------------------------
local function GetSlotControl(slot)
    return _G["ActionButton" .. slot] or (GetControl and GetControl("ActionButton" .. slot))
end

local function CreateSlotUI(slot)
    local btn = GetSlotControl(slot)
    if not btn then return nil end
    local ui = { btn = btn }

    ui.dim = WM:CreateControl(nil, btn, CT_TEXTURE)
    ui.dim:SetColor(0, 0, 0, 0.55)
    ui.dim:SetDrawLayer(DL_OVERLAY)
    ui.dim:SetDrawTier(DT_HIGH)
    ui.dim:SetAnchor(TOPLEFT, btn, TOPLEFT, 2, 2)
    ui.dim:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, -2, -2)
    ui.dim:SetHidden(true)

    -- zlatna traka uz donju ivicu slota
    ui.barBg = WM:CreateControl(nil, btn, CT_TEXTURE)
    ui.barBg:SetColor(0.10, 0.06, 0.03, 0.9)
    ui.barBg:SetDrawLayer(DL_OVERLAY)
    ui.barBg:SetDrawTier(DT_HIGH)
    ui.barBg:SetAnchor(BOTTOMLEFT, btn, BOTTOMLEFT, 2, -2)
    ui.barBg:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, -2, -2)
    ui.barBg:SetHeight(5)
    ui.barBg:SetHidden(true)

    ui.bar = WM:CreateControl(nil, btn, CT_TEXTURE)
    ui.bar:SetColor(BAR_GOLD[1], BAR_GOLD[2], BAR_GOLD[3], 1)
    ui.bar:SetDrawLayer(DL_OVERLAY)
    ui.bar:SetDrawTier(DT_HIGH)
    ui.bar:SetDrawLevel(2)
    ui.bar:SetAnchor(LEFT, ui.barBg, LEFT, 1, 0)
    ui.bar:SetHeight(3)
    ui.bar:SetHidden(true)

    -- glavni broj
    ui.label = WM:CreateControl(nil, btn, CT_LABEL)
    ui.label:SetDrawLayer(DL_OVERLAY)
    ui.label:SetDrawTier(DT_HIGH)
    ui.label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    ui.label:SetColor(GOLD[1], GOLD[2], GOLD[3], 1)
    ui.label:SetDrawLevel(5)

    -- mali broj za drugi bar
    ui.back = WM:CreateControl(nil, btn, CT_LABEL)
    ui.back:SetDrawLayer(DL_OVERLAY)
    ui.back:SetDrawTier(DT_HIGH)
    ui.back:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    ui.back:SetColor(BACKC[1], BACKC[2], BACKC[3], 1)
    ui.back:SetDrawLevel(5)
    return ui
end

function IST.Layout()
    local sv = IST.sv
    for _, ui in pairs(IST.ui) do
        ui.label:SetFont(string.format("$(BOLD_FONT)|%d|thick-outline", sv.fontSize))
        ui.back:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", math.max(10, math.floor(sv.fontSize * 0.65))))
        ui.label:ClearAnchors()
        ui.back:ClearAnchors()
        if sv.pos == "above" then
            -- stari nacin: oba broja iznad slota
            ui.label:SetAnchor(BOTTOM, ui.btn, TOP, 0, -2 + sv.offsetY)
            ui.back:SetAnchor(BOTTOM, ui.label, TOP, 0, 2)
        else
            -- glavni broj na sredini ikonice, broj drugog bara mali iznad slota
            ui.label:SetAnchor(CENTER, ui.btn, CENTER, 0, sv.offsetY)
            ui.back:SetAnchor(BOTTOM, ui.btn, TOP, 0, -1)
        end
    end
end

local function FormatLeft(left)
    if left < IST.sv.decimals then
        return string.format("%.1f", left)
    end
    return tostring(math.ceil(left))
end

function IST.Update()
    local sv = IST.sv
    local now = Now()
    local active, other = ActiveBar(), OtherBar()
    -- blago pulsiranje (bez naglog gasenja): providnost ide od 0.55 do 1, oko 1.2 puta u sekundi
    local pulse = 0.775 + 0.225 * math.cos(now * 2 * math.pi * 1.2)

    for slot, ui in pairs(IST.ui) do
        local t = BarTimers(active)[slot]
        local left = t and (t.endTime - now) or 0
        if t and left <= 0 then
            BarTimers(active)[slot] = nil
            t = nil
        end

        if t then
            ui.label:SetText(FormatLeft(left))
            if left <= sv.soonSec then
                ui.label:SetColor(SOON[1], SOON[2], SOON[3], 1)
                ui.label:SetAlpha(pulse)
                ui.bar:SetColor(SOON_BAR[1], SOON_BAR[2], SOON_BAR[3], pulse)
            else
                ui.label:SetColor(GOLD[1], GOLD[2], GOLD[3], 1)
                ui.label:SetAlpha(1)
                ui.bar:SetColor(BAR_GOLD[1], BAR_GOLD[2], BAR_GOLD[3], 1)
            end
            ui.label:SetHidden(false)
            ui.dim:SetHidden(not sv.dim)
            if sv.progress then
                local w = math.max(0, (ui.barBg:GetWidth() - 2) * zo_clamp(left / t.duration, 0, 1))
                ui.barBg:SetHidden(false)
                ui.bar:SetHidden(w < 1)
                ui.bar:SetWidth(w)
            else
                ui.barBg:SetHidden(true)
                ui.bar:SetHidden(true)
            end
        else
            ui.label:SetHidden(true)
            ui.dim:SetHidden(true)
            ui.barBg:SetHidden(true)
            ui.bar:SetHidden(true)
        end

        local b = BarTimers(other)[slot]
        local bl = b and (b.endTime - now) or 0
        if b and bl <= 0 then
            BarTimers(other)[slot] = nil
            b = nil
        end
        if sv.backBar and b then
            ui.back:SetText(math.ceil(bl) .. "s")
            ui.back:SetHidden(false)
        else
            ui.back:SetHidden(true)
        end
    end
end

------------------------------------------------------------
-- DPS meter
------------------------------------------------------------
local DMG_RESULTS, CRIT_RESULTS = {}, {}
local function InitResults()
    for _, r in ipairs({ ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK,
                         ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_BLOCKED_DAMAGE, ACTION_RESULT_DAMAGE_SHIELDED,
                         ACTION_RESULT_PRECISE_DAMAGE, ACTION_RESULT_WRECKING_DAMAGE }) do
        if r then DMG_RESULTS[r] = true end
    end
    for _, r in ipairs({ ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK_CRITICAL }) do
        if r then CRIT_RESULTS[r] = true end
    end
end

local fight = { active = false, total = 0, hits = 0, crits = 0, start = 0, last = 0, best = 0, bestName = "" }
local skillDamage = {}

local function NewFight(now)
    fight.active, fight.total, fight.hits, fight.crits = true, 0, 0, 0
    fight.start, fight.last = now, now
    ZO_ClearTable(skillDamage)
end

local function FightTime()
    return math.max(1, fight.last - fight.start)
end

local function ShortNumber(n)
    if n >= 1000000 then return string.format("%.2fM", n / 1000000) end
    if n >= 10000 then return string.format("%.1fK", n / 1000) end
    return ZO_CommaDelimitNumber(math.floor(n))
end

local function OnCombatEvent(_, result, isError, abilityName, _, _, _, _, _, targetType, hitValue)
    if isError or not DMG_RESULTS[result] or not hitValue or hitValue <= 0 then return end
    if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_PLAYER_PET then return end
    local now = Now()
    if not fight.active then NewFight(now) end
    fight.total = fight.total + hitValue
    fight.hits = fight.hits + 1
    if CRIT_RESULTS[result] then fight.crits = fight.crits + 1 end
    fight.last = now
    local name = CleanName(abilityName)
    if name ~= "" then skillDamage[name] = (skillDamage[name] or 0) + hitValue end
end

local function TopSkill()
    local bestName, best = nil, 0
    for name, dmg in pairs(skillDamage) do
        if dmg > best then bestName, best = name, dmg end
    end
    return bestName, best
end

local function EndFight()
    if not fight.active then return end
    fight.active = false
    if fight.total <= 0 then return end
    -- rezultat ostaje u DPS prozoru; u chatu se nista ne ispisuje
end

local function OnCombatState(_, inCombat)
    if not inCombat then EndFight() end
end

local function DpsLabel(parent, font, c, align)
    local l = WM:CreateControl(nil, parent, CT_LABEL)
    l:SetFont(font)
    l:SetColor(c[1], c[2], c[3], 1)
    l:SetHorizontalAlignment(align or TEXT_ALIGN_LEFT)
    l:SetDrawLayer(DL_OVERLAY)
    return l
end

local function DpsTex(parent, level, c, a)
    local t = WM:CreateControl(nil, parent, CT_TEXTURE)
    t:SetColor(c[1], c[2], c[3], a or 1)
    t:SetDrawLayer(DL_BACKGROUND)
    t:SetDrawLevel(level)
    return t
end

local function DpsFrame(parent, inset, thick, c, level)
    local e = {}
    for i = 1, 4 do e[i] = DpsTex(parent, level, c, 1) end
    e[1]:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, inset); e[1]:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -inset, inset); e[1]:SetHeight(thick)
    e[2]:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, inset, -inset); e[2]:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -inset, -inset); e[2]:SetHeight(thick)
    e[3]:SetAnchor(TOPLEFT, parent, TOPLEFT, inset, inset); e[3]:SetAnchor(BOTTOMLEFT, parent, BOTTOMLEFT, inset, -inset); e[3]:SetWidth(thick)
    e[4]:SetAnchor(TOPRIGHT, parent, TOPRIGHT, -inset, inset); e[4]:SetAnchor(BOTTOMRIGHT, parent, BOTTOMRIGHT, -inset, -inset); e[4]:SetWidth(thick)
end

function IST.CreateDpsPanel()
    local sv = IST.sv
    local w = WM:CreateTopLevelWindow("ImperialSkillTimerDps")
    IST.dpsWin = w
    w:SetDimensions(200, 92)
    w:SetClampedToScreen(true)
    w:SetHidden(true)
    w:SetHandler("OnMoveStop", function(self)
        local _, point, _, rel, x, y = self:GetAnchor(0)
        sv.dpsPoint, sv.dpsRel, sv.dpsX, sv.dpsY = point, rel, x, y
    end)

    local bg = DpsTex(w, 0, { 0.10, 0.06, 0.055 }, 0.9)
    bg:SetAnchorFill(w)
    DpsFrame(w, 0, 1, { 0.07, 0.04, 0.02 }, 1)
    DpsFrame(w, 1, 2, { 0.79, 0.65, 0.35 }, 2)
    DpsFrame(w, 5, 1, { 0.33, 0.06, 0.06 }, 2)

    local title = DpsLabel(w, "$(ANTIQUE_FONT)|15|soft-shadow-thin", { 0.79, 0.65, 0.35 })
    title:SetAnchor(TOPLEFT, w, TOPLEFT, 12, 8)
    title:SetText("DPS")
    IST.dpsState = DpsLabel(w, "$(MEDIUM_FONT)|13|soft-shadow-thin", { 0.66, 0.54, 0.33 }, TEXT_ALIGN_RIGHT)
    IST.dpsState:SetAnchor(TOPRIGHT, w, TOPRIGHT, -12, 9)

    IST.dpsValue = DpsLabel(w, "$(BOLD_FONT)|28|thick-outline", { 0.97, 0.89, 0.66 })
    IST.dpsValue:SetAnchor(TOPLEFT, w, TOPLEFT, 12, 26)

    local line = DpsTex(w, 3, { 0.79, 0.65, 0.35 }, 0.6)
    line:SetAnchor(TOPLEFT, w, TOPLEFT, 10, 62)
    line:SetAnchor(TOPRIGHT, w, TOPRIGHT, -10, 62)
    line:SetHeight(1)

    IST.dpsInfo = DpsLabel(w, "$(MEDIUM_FONT)|14|soft-shadow-thin", { 0.95, 0.87, 0.65 })
    IST.dpsInfo:SetAnchor(TOPLEFT, w, TOPLEFT, 12, 66)

    -- zeleni okvir dok je prozor otkljucan
    IST.dpsUnlockHint = WM:CreateControl(nil, w, CT_BACKDROP)
    IST.dpsUnlockHint:SetAnchorFill(w)
    IST.dpsUnlockHint:SetCenterColor(0, 0, 0, 0)
    IST.dpsUnlockHint:SetEdgeColor(0.45, 0.85, 0.40, 1)
    IST.dpsUnlockHint:SetEdgeTexture("", 2, 2, 2)
    IST.dpsUnlockHint:SetHidden(true)

    local fragment = ZO_HUDFadeSceneFragment:New(w)
    IST.dpsFragment = fragment
    IST.ApplyDps()
end

function IST.ApplyDps()
    local sv, w = IST.sv, IST.dpsWin
    if not w then return end
    w:ClearAnchors()
    w:SetAnchor(sv.dpsPoint, GuiRoot, sv.dpsRel, sv.dpsX, sv.dpsY)
    w:SetScale(sv.dpsScale)
    w:SetMovable(not sv.dpsLocked)
    w:SetMouseEnabled(not sv.dpsLocked)
    -- kad je otkljucan, prozor ide iznad ostalih da bi mogao da se uhvati misem
    w:SetDrawTier(sv.dpsLocked and DT_LOW or DT_HIGH)
    if IST.dpsUnlockHint then IST.dpsUnlockHint:SetHidden(sv.dpsLocked) end
    if sv.dps then
        HUD_SCENE:AddFragment(IST.dpsFragment)
        HUD_UI_SCENE:AddFragment(IST.dpsFragment)
        -- ako je HUD vec prikazan, pokazi prozor odmah
        if SCENE_MANAGER and (SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")) then
            w:SetHidden(false)
        end
    else
        HUD_SCENE:RemoveFragment(IST.dpsFragment)
        HUD_UI_SCENE:RemoveFragment(IST.dpsFragment)
        w:SetHidden(true)
    end
end

function IST.UpdateDps()
    if not IST.dpsWin or IST.dpsWin:IsHidden() then return end
    local t = FightTime()
    if fight.total > 0 then
        IST.dpsValue:SetText(ZO_CommaDelimitNumber(math.floor(fight.total / t)))
        local crit = fight.hits > 0 and math.floor(fight.crits / fight.hits * 100 + 0.5) or 0
        IST.dpsInfo:SetText(string.format("%s  |  %d:%02d  |  crit %d%%", ShortNumber(fight.total),
            math.floor(t / 60), math.floor(t) % 60, crit))
    else
        IST.dpsValue:SetText("0")
        IST.dpsInfo:SetText("Waiting for combat")
    end
    if fight.active then
        IST.dpsState:SetText("in combat")
        IST.dpsState:SetColor(0.45, 0.85, 0.45, 1)
    else
        IST.dpsState:SetText(fight.total > 0 and "last fight" or "")
        IST.dpsState:SetColor(0.66, 0.54, 0.33, 1)
    end
end

function IST.InitDps()
    InitResults()
    IST.CreateDpsPanel()
    EM:RegisterForEvent(IST.name .. "_Dmg", EVENT_COMBAT_EVENT, OnCombatEvent)
    EM:AddFilterForEvent(IST.name .. "_Dmg", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    EM:RegisterForEvent(IST.name .. "_DmgPet", EVENT_COMBAT_EVENT, OnCombatEvent)
    EM:AddFilterForEvent(IST.name .. "_DmgPet", EVENT_COMBAT_EVENT, REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
    EM:RegisterForEvent(IST.name .. "_Combat", EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EM:RegisterForUpdate(IST.name .. "_Dps", 250, IST.UpdateDps)
end

------------------------------------------------------------
-- Komande: /ist
------------------------------------------------------------
local function PrintHelp()
    Print("Commands:")
    d("  /ist size 20          - number size")
    d("  /ist pos inside | above - number on the skill icon or above the slot")
    d("  /ist offset 0         - move the numbers up (+) or down (-)")
    d("  /ist back on | off    - small number for back bar skills")
    d("  /ist dim on | off     - dim the slot while the skill is active")
    d("  /ist bar on | off     - draining gold bar")
    d("  /ist soon 3           - seconds left when the number turns orange")
    d("  /ist test             - test timers on all slots (to see the look)")
    d("  /ist dps on | off     - DPS meter")
    d("  /ist dps unlock | lock - move the DPS window")
    d("  /ist dps 1.2          - DPS window size")
    d("  /ist dps reset        - clear the result")
    d("  /ist dps center       - move the DPS window to the screen center")
    d("  /ist dps              - show DPS meter status")
    d("  /ist reset            - reset all settings")
end

local function HandleSlash(args)
    local cmd, val = zo_strsplit(" ", args or "")
    cmd = cmd and string.lower(cmd) or ""
    local num = tonumber(val)
    local sv = IST.sv

    if cmd == "size" and num then
        sv.fontSize = zo_clamp(math.floor(num), 10, 48)
        IST.Layout()
    elseif cmd == "offset" and num then
        sv.offsetY = zo_clamp(math.floor(num), -100, 100) * -1
        IST.Layout()
    elseif cmd == "back" and (val == "on" or val == "off") then
        sv.backBar = (val == "on")
    elseif cmd == "dim" and (val == "on" or val == "off") then
        sv.dim = (val == "on")
    elseif cmd == "bar" and (val == "on" or val == "off") then
        sv.progress = (val == "on")
    elseif cmd == "pos" and (val == "inside" or val == "above") then
        sv.pos = val
        IST.Layout()
        Print(val == "inside" and "Number is on the skill icon, back bar above the slot." or "Numbers are above the slot.")
    elseif cmd == "soon" and num then
        sv.soonSec = zo_clamp(num, 0, 30)
    elseif cmd == "dps" then
        local sub = val and string.lower(val) or ""
        if sub == "on" or sub == "off" then
            sv.dps = (sub == "on")
        elseif sub == "unlock" or sub == "lock" then
            sv.dpsLocked = (sub == "lock")
            Print(sv.dpsLocked and "DPS window locked." or "DPS window unlocked. Press . (period) for the cursor and drag it.")
        elseif sub == "reset" then
            fight.total, fight.hits, fight.crits, fight.active = 0, 0, 0, false
            Print("DPS reset.")
        elseif sub == "center" then
            sv.dpsPoint, sv.dpsRel, sv.dpsX, sv.dpsY = CENTER, CENTER, 0, -200
            Print("DPS window moved to the screen center.")
        elseif sub == "" then
            local w = IST.dpsWin
            Print("Version 1.3.0 | DPS meter: " .. (sv.dps and "on" or "off")
                .. " | window: " .. (w and (w:IsHidden() and "hidden" or "visible") or "NOT CREATED"))
            d("  hits this fight: " .. fight.hits .. " | total: " .. math.floor(fight.total)
                .. " | in combat: " .. tostring(fight.active))
        else
            local scale = tonumber(sub)
            if scale then sv.dpsScale = zo_clamp(scale, 0.5, 3) end
        end
        IST.ApplyDps()
    elseif cmd == "test" then
        local now = Now()
        local active, other = ActiveBar(), OtherBar()
        for i, slot in ipairs(SLOTS) do
            BarTimers(active)[slot] = { endTime = now + 4 + i * 3, duration = 4 + i * 3, abilityId = GetSlotBoundId(slot, active) }
            BarTimers(other)[slot] = { endTime = now + 10 + i * 2, duration = 10 + i * 2, abilityId = GetSlotBoundId(slot, other) }
        end
        Print("Test timers started.")
    elseif cmd == "reset" then
        for k, v in pairs(defaults) do sv[k] = v end
        IST.Layout()
        IST.ApplyDps()
        Print("Settings restored.")
    else
        PrintHelp()
    end
end

------------------------------------------------------------
-- Pokretanje
------------------------------------------------------------
local function Initialize()
    SLASH_COMMANDS["/ist"] = HandleSlash
    IST.sv = ZO_SavedVars:NewAccountWide("ImperialSkillTimer_SV", 1, nil, defaults)

    local missing = 0
    for _, slot in ipairs(SLOTS) do
        local ui = CreateSlotUI(slot)
        if ui then IST.ui[slot] = ui else missing = missing + 1 end
    end
    if missing > 0 then
        Print("Could not find " .. missing .. " action bar slot(s). If you use an add-on that changes the action bar, please report it.")
    end
    IST.Layout()
    IST.RebuildSlots()

    EM:RegisterForEvent(IST.name, EVENT_ACTION_SLOT_ABILITY_USED, OnSlotUsed)
    EM:RegisterForEvent(IST.name .. "_Eff", EVENT_EFFECT_CHANGED, OnEffectChanged)
    if REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE and COMBAT_UNIT_TYPE_PLAYER then
        EM:AddFilterForEvent(IST.name .. "_Eff", EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    end

    local function rebuild() IST.RebuildSlots() end
    for i, ev in ipairs({ EVENT_ACTION_SLOTS_FULL_UPDATE, EVENT_ACTION_SLOT_UPDATED,
                          EVENT_ACTIVE_WEAPON_PAIR_CHANGED, EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,
                          EVENT_PLAYER_ACTIVATED }) do
        if ev then EM:RegisterForEvent(IST.name .. "_Slots" .. i, ev, rebuild) end
    end

    EM:RegisterForUpdate(IST.name .. "_Update", 100, IST.Update)

    IST.InitDps()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= "ImperialUISuite" or not ImperialUI.IsOn("ImperialSkillTimer") then return end
    EM:UnregisterForEvent(IST.name, EVENT_ADD_ON_LOADED)
    Initialize()
end

EM:RegisterForEvent(IST.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

end
