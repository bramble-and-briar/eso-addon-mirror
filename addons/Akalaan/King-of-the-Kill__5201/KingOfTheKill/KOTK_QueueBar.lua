KingOfTheKill = KingOfTheKill or {}
local KOTK = KingOfTheKill
local INTERNAL = (KOTK._TakeInternal and KOTK._TakeInternal()) or {}
local EM = EVENT_MANAGER

local barCtrl = nil
local cyroLabels, cyroIds = {}, {}
local icLabels, icIds = {}, {}
local bgLabels, bgKeys = {}, {}
local bgEntryByKey = {}
local campLiveStatus, campIgnoreUntil = {}, {}
local bgQueuedSince = 0
local kotkBarDragged = false

local BAR_STYLE_NAMES_FR = {
    "1 - Verre fum\195\169 (discret)",
    "2 - Carr\195\169 compact",
    "3 - M\195\169daillons ronds",
    "4 - Fant\195\180me (texte pur)",
    "5 - Boussole (4 quartiers)",
    "6 - Boussole cadran (luxe)",
    "7 - M\195\169daillon obsidienne et or",
}
local BAR_STYLE_NAMES_EN = {
    "1 - Smoked Glass (Minimal)",
    "2 - Compact Tiles",
    "3 - Round Medallions",
    "4 - Ghost (Text Only)",
    "5 - Compass (4 Quarters)",
    "6 - Luxury Dial Compass",
    "7 - Obsidian & Gold Medallion",
}
local BAR_STYLE_NAMES = {}
local BAR_STYLE_IDS = { 1, 2, 3, 4, 5, 6, 7 }

local DIAL_PALETTES = {
    [5] = { rim = { 0.42, 0.72, 0.96 }, sec = { 0.06, 0.11, 0.18 }, core = { 0.07, 0.13, 0.22 }, divA = 0.72 },
    [6] = { rim = { 0.90, 0.62, 0.42 }, sec = { 0.13, 0.05, 0.08 }, core = { 0.18, 0.06, 0.09 }, divA = 0.72 },
    [7] = { rim = { 0.84, 0.70, 0.36 }, sec = { 0.06, 0.07, 0.11 }, core = { 0.08, 0.09, 0.14 }, divA = 0.60 },
}

local function ActiveSV()
    return (INTERNAL.GetActiveSV and INTERNAL.GetActiveSV()) or KingOfTheKillPublicSV
end

local function UseFrench()
    local sv = ActiveSV()
    return (sv and sv.language == "fr") or (not sv and GetCVar("language.2") == "fr")
end

local function CharQueueCfg()
    local sv = ActiveSV()
    if not sv then return { bg = 0, bgMulti = {}, cyro = 0, ic = 0, auto = false } end
    sv.queuePrefsByChar = sv.queuePrefsByChar or {}
    local cid = GetCurrentCharacterId()
    local cfg = sv.queuePrefsByChar[cid]
    if not cfg then
        cfg = { bg = 0, bgMulti = {}, cyro = 0, ic = 0, auto = false }
        sv.queuePrefsByChar[cid] = cfg
    end
    cfg.bgMulti = cfg.bgMulti or {}
    return cfg
end

local function RefillArray(arr, headItem)
    for i = #arr, 1, -1 do arr[i] = nil end
    if headItem ~= nil then arr[1] = headItem end
end

local function IsImperialCampaign(campId, campName)
    if campId and campId > 0 then
        local flag = IsImperialCityCampaign(campId); local ok = true
        if ok and flag ~= nil then return flag == true end
    end
    local lower = string.lower(tostring(campName or ""))
    return string.find(lower, "imperial city", 1, true) ~= nil
        or string.find(lower, "cit\195\169 imp\195\169riale", 1, true) ~= nil
end

local function ReloadBgQueues()
    RefillArray(bgLabels, nil); RefillArray(bgKeys, nil); bgEntryByKey = {}
    local mgr = ZO_ACTIVITY_FINDER_ROOT_MANAGER
    if not mgr or not ZO_ActivityFinderFilterModeData then return end
    local filter = ZO_ActivityFinderFilterModeData:New(
        LFG_ACTIVITY_BATTLE_GROUND_LOW_LEVEL,
        LFG_ACTIVITY_BATTLE_GROUND_CHAMPION,
        LFG_ACTIVITY_BATTLE_GROUND_NON_CHAMPION
    )
    filter:SetSubmenuFilterNames(GetString(SI_BATTLEGROUND_FINDER_SPECIFIC_FILTER_TEXT), GetString(SI_BATTLEGROUND_FINDER_RANDOM_FILTER_TEXT))
    filter:SetVisibleEntryTypes(ZO_ACTIVITY_FINDER_LOCATION_ENTRY_TYPE.SET)
    local seen, seq = {}, 0
    for _, actType in ipairs(filter:GetActivityTypes()) do
        if mgr:GetNumLocationsByActivity(actType, filter:GetVisibleEntryTypes()) > 0 then
            local locked = ZO_ActivityFinderTemplate_Shared and ZO_ActivityFinderTemplate_Shared:GetLevelLockInfoByActivity(actType)
            if not locked then
                for _, entry in ipairs(mgr:GetLocationsData(actType)) do
                    if filter:IsEntryTypeVisible(entry:GetEntryType()) and entry:IsActive() then
                        local key = (entry.GetId and entry:GetId()) or (seq + 1)
                        if not seen[key] then
                            seen[key] = true; seq = seq + 1
                            table.insert(bgLabels, zo_strformat("<<1>>", entry.rawName or ("BG " .. tostring(key))))
                            table.insert(bgKeys, key)
                            bgEntryByKey[key] = entry
                        end
                    end
                end
            end
        end
    end
    if #bgKeys > 0 then
        local cfg = CharQueueCfg()
        for oldKey in pairs(cfg.bgMulti) do
            if not bgEntryByKey[oldKey] then cfg.bgMulti[oldKey] = nil end
        end
    end
end

local function ReloadAllChoices()
    local fr = UseFrench()
    local srcStyles = fr and BAR_STYLE_NAMES_FR or BAR_STYLE_NAMES_EN
    RefillArray(BAR_STYLE_NAMES, nil)
    for i = 1, #srcStyles do BAR_STYLE_NAMES[i] = srcStyles[i] end
    RefillArray(cyroLabels, fr and "Campagne principale (Home)" or "Home Campaign"); RefillArray(cyroIds, 0)
    RefillArray(icLabels, fr and "Campagne IC par d\195\169faut" or "Default IC Campaign"); RefillArray(icIds, 0)
    local seen = {}
    for i = 1, GetNumSelectionCampaigns() do
        local id = GetSelectionCampaignId(i)
        if id and id > 0 and not seen[id] then
            seen[id] = true
            local label = zo_strformat("<<1>>", GetCampaignName(id) or tostring(id))
            if IsImperialCampaign(id, label) then table.insert(icLabels, label); table.insert(icIds, id)
            else table.insert(cyroLabels, label); table.insert(cyroIds, id) end
        end
    end
    ReloadBgQueues()
end

local function SelectedCampaignId(theater)
    local cfg = CharQueueCfg()
    local home = GetAssignedCampaignId()
    local homeName = (home > 0) and GetCampaignName(home) or ""
    if theater == "cyro" then
        if (cfg.cyro or 0) > 0 then return cfg.cyro end
        if home > 0 and not IsImperialCampaign(home, homeName) then return home end
        return cyroIds[2] or 0
    end
    if (cfg.ic or 0) > 0 then return cfg.ic end
    if home > 0 and IsImperialCampaign(home, homeName) then return home end
    return icIds[2] or 0
end

local function SelectedBgEntries()
    local cfg = CharQueueCfg()
    local list = {}
    for _, key in ipairs(bgKeys) do
        if cfg.bgMulti[key] == true and bgEntryByKey[key] then
            table.insert(list, { key = key, entry = bgEntryByKey[key] })
        end
    end
    if #list == 0 and next(cfg.bgMulti) == nil then
        local k = cfg.bg or 0
        if k > 0 and bgEntryByKey[k] then table.insert(list, { key = k, entry = bgEntryByKey[k] })
        elseif bgKeys[1] and bgEntryByKey[bgKeys[1]] then table.insert(list, { key = bgKeys[1], entry = bgEntryByKey[bgKeys[1]] }) end
    end
    return list
end

local function SelectedBgNamesText(sep)
    local list = SelectedBgEntries()
    if #list == 0 then return "-" end
    local out = {}
    for _, item in ipairs(list) do
        table.insert(out, (item.entry and item.entry.rawName and zo_strformat("<<1>>", item.entry.rawName)) or tostring(item.key))
    end
    return table.concat(out, sep or "\n")
end

local function ReadCampStatus(campId)
    if not campId or campId <= 0 then return false, 0, false, nil end
    if campIgnoreUntil[campId] and GetGameTimeMilliseconds() < campIgnoreUntil[campId] then return false, 0, false, nil end
    do
        for _, grouped in ipairs({ false, true }) do
            local st = GetCampaignQueueState(campId, grouped)
            if st ~= nil and st ~= 0 and st ~= CAMPAIGN_QUEUE_REQUEST_STATE_FINISHED then
                local pos = GetCampaignQueuePosition(campId, grouped) or 0
                local live = campLiveStatus[campId]
                if pos <= 0 and live and (live.pos or 0) > 0 then pos = live.pos end
                return true, pos, grouped, st
            end
        end
    end
    local live = campLiveStatus[campId]
    if live and live.queued then return true, live.pos or 0, live.grouped == true, live.state or 1 end
    return false, 0, false, nil
end

local function ReadBgStatus()
    local st = GetActivityFinderStatus()
    local queued = IsCurrentlySearchingForGroup()
        or st == ACTIVITY_FINDER_STATUS_QUEUED
        or st == ACTIVITY_FINDER_STATUS_READY_CHECK
        or st == ACTIVITY_FINDER_STATUS_FORMING_GROUP
    if queued and bgQueuedSince == 0 then bgQueuedSince = GetTimeStamp() elseif not queued then bgQueuedSince = 0 end
    return queued, st == ACTIVITY_FINDER_STATUS_READY_CHECK
end

local function IsCurrentActivityBg()
    local actId = GetCurrentLFGActivityId()
    if actId <= 0 then return false end
    local actType = GetActivityType(actId)
    return actType == LFG_ACTIVITY_BATTLE_GROUND_LOW_LEVEL
        or actType == LFG_ACTIVITY_BATTLE_GROUND_CHAMPION
        or actType == LFG_ACTIVITY_BATTLE_GROUND_NON_CHAMPION
end

local function AcceptPendingPvpPrompt()
    local _, bgReady = ReadBgStatus()
    if bgReady and IsCurrentActivityBg() then
        AcceptLFGReadyCheckNotification(); return true
    end
    for _, theater in ipairs({ "cyro", "ic" }) do
        local id = SelectedCampaignId(theater)
        local queued, _, grouped, st = ReadCampStatus(id)
        if queued and (st == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING or st == 2) then
            ConfirmCampaignEntry(id, grouped, true); return true
        end
    end
    return false
end

local function BuildSmoothDisc(parent, name, diameter, level)
    local box = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    box:SetDimensions(diameter, diameter); box:SetAnchor(CENTER, parent, CENTER, 0, 0)
    box:SetDrawLayer(DL_BACKGROUND); box:SetDrawLevel(level); box._bands = {}
    local radius, count = diameter * 0.5, 0
    for y = -radius + 0.5, radius - 0.5, 1 do
        local rem = radius * radius - y * y
        if rem > 0 then
            local coreHalf = math.floor(math.sqrt(rem))
            if coreHalf > 0 then
                count = count + 1
                local band = WINDOW_MANAGER:CreateControl(name .. "H" .. count, box, CT_TEXTURE)
                band:SetDimensions(coreHalf * 2, 1)
                band:SetAnchor(CENTER, box, CENTER, 0, math.floor(y + 0.5))
                band:SetDrawLayer(DL_BACKGROUND); band:SetDrawLevel(level)
                box._bands[count] = band
            end
        end
    end
    function box:SetColor(r, g, b, a)
        for i = 1, #self._bands do self._bands[i]:SetColor(r, g, b, a) end
    end
    box:SetHidden(true)
    return box
end

local function BuildRingSector(parent, name, rIn, rOut, dir, level)
    local box = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    box:SetDimensions(148, 148); box:SetAnchor(CENTER, parent, CENTER, 0, 0)
    box:SetDrawLayer(DL_BACKGROUND); box:SetDrawLevel(level); box._bands = {}
    local rIn2, rOut2, gap, count = rIn * rIn, rOut * rOut, 1.6, 0
    local function AddSpan(x1, x2, y)
        local w = math.floor(x2 - x1 + 0.5)
        if w >= 1 then
            count = count + 1
            local tex = WINDOW_MANAGER:CreateControl(name .. "S" .. count, box, CT_TEXTURE)
            tex:SetDimensions(w, 1)
            tex:SetAnchor(CENTER, box, CENTER, (x1 + x2) * 0.5, math.floor(y + 0.5))
            tex:SetDrawLayer(DL_BACKGROUND); tex:SetDrawLevel(level)
            box._bands[count] = tex
        end
    end
    for y = -rOut + 0.5, rOut - 0.5, 1 do
        local remOut = rOut2 - y * y
        if remOut > 0 then
            local xo = math.sqrt(remOut)
            local xi = (y * y < rIn2) and math.sqrt(rIn2 - y * y) or nil
            local ay = math.abs(y)
            if dir == "top" and y < 0 then
                local lo, hi = math.max(-xo, -ay + gap), math.min(xo, ay - gap)
                if hi > lo then AddSpan(lo, hi, y) end
            elseif dir == "bottom" and y > 0 then
                local lo, hi = math.max(-xo, -ay + gap), math.min(xo, ay - gap)
                if hi > lo then AddSpan(lo, hi, y) end
            elseif dir == "right" then
                local lo = math.max(ay + gap, xi or 0)
                if xo > lo then AddSpan(lo, xo, y) end
            elseif dir == "left" then
                local hi = math.min(-ay - gap, xi and -xi or 0)
                if hi > -xo then AddSpan(-xo, hi, y) end
            end
        end
    end
    function box:SetColor(r, g, b, a)
        for i = 1, #self._bands do self._bands[i]:SetColor(r, g, b, a) end
    end
    box:SetHidden(true)
    return box
end

local function EnsureDialLayers()
    if not barCtrl or barCtrl._dialRim then return end
    barCtrl._dialRim = BuildSmoothDisc(barCtrl, "KOTKQueueDialRimV12", 146, 0)
    barCtrl._sectors = {
        bg = BuildRingSector(barCtrl, "KOTKQueueSecBgV12", 26, 69, "top", 2),
        cyro = BuildRingSector(barCtrl, "KOTKQueueSecCyV12", 26, 69, "right", 2),
        ic = BuildRingSector(barCtrl, "KOTKQueueSecIcV12", 26, 69, "left", 2),
        auto = BuildRingSector(barCtrl, "KOTKQueueSecAuV12", 26, 69, "bottom", 2),
    }
    barCtrl._dialDivs = {}
    local angles = { 0.785398, 2.356194, 3.926991, 5.497787 }
    for i = 1, 4 do
        local sp = WINDOW_MANAGER:CreateControl("KOTKQueueDialSpokeV12" .. i, barCtrl, CT_TEXTURE)
        sp:SetDimensions(43, 2)
        sp:SetAnchor(CENTER, barCtrl, CENTER, math.cos(angles[i]) * 47.5, math.sin(angles[i]) * 47.5)
        sp:SetTextureRotation(-angles[i], 0.5, 0.5)
        sp:SetDrawLayer(DL_BACKGROUND); sp:SetDrawLevel(4); sp:SetHidden(true)
        barCtrl._dialDivs[i] = sp
    end
    barCtrl._dialRing = BuildSmoothDisc(barCtrl, "KOTKQueueDialRingV12", 52, 5)
    barCtrl._dialCore = BuildSmoothDisc(barCtrl, "KOTKQueueDialCoreV12", 48, 6)
end

local function EnsurePillMedallions()
    if not barCtrl or barCtrl._pillDiscs then return end
    barCtrl._pillDiscs = {}
    for _, info in ipairs({
        { key = "bg", btn = barCtrl.btnBg, size = 34 },
        { key = "cyro", btn = barCtrl.btnCyro, size = 38 },
        { key = "ic", btn = barCtrl.btnIc, size = 34 },
        { key = "auto", btn = barCtrl.btnAuto, size = 40 },
    }) do
        local d = BuildSmoothDisc(barCtrl, "KOTKQueuePillV12_" .. info.key, info.size, 2)
        d:ClearAnchors(); d:SetAnchor(CENTER, info.btn, CENTER, 0, 0); d:SetHidden(true)
        barCtrl._pillDiscs[info.key] = d
    end
end

local function StartBarDrag()
    kotkBarDragged = false
    local sv = ActiveSV()
    if not barCtrl or (sv and sv.queueBarLocked == true) then return end
    local sc = GetUIGlobalScale(); if not sc or sc <= 0 then sc = 1 end
    local mx, my = GetUIMousePosition()
    local cx, cy = barCtrl:GetCenter()
    local sx, sy = mx / sc, my / sc
    local ox, oy = cx - sx, cy - sy
    EM:RegisterForUpdate("KOTKQueueBarDrag", 16, function()
        local s = GetUIGlobalScale(); if not s or s <= 0 then s = 1 end
        local nx, ny = GetUIMousePosition()
        if math.abs((nx / s) - sx) > 4 or math.abs((ny / s) - sy) > 4 then kotkBarDragged = true end
        local rx, ry = GuiRoot:GetCenter()
        barCtrl:ClearAnchors(); barCtrl:SetAnchor(CENTER, GuiRoot, CENTER, (nx / s + ox) - rx, (ny / s + oy) - ry)
    end)
end

local function StopBarDrag()
    EM:UnregisterForUpdate("KOTKQueueBarDrag")
    local sv = ActiveSV()
    if kotkBarDragged and barCtrl and sv then
        local cx, cy = barCtrl:GetCenter(); local rx, ry = GuiRoot:GetCenter()
        sv.queueBarX = cx - rx; sv.queueBarY = cy - ry
        return true
    end
    return false
end

local function ApplyHudScale(s)
    if not barCtrl then return end
    barCtrl:SetScale(1)
    for _, c in ipairs({ barCtrl._dialRim, barCtrl._dialRing, barCtrl._dialCore, barCtrl._centerIcon }) do
        if c and c.SetScale then c:SetScale(s) end
    end
    if barCtrl._sectors then
        for _, sec in pairs(barCtrl._sectors) do if sec and sec.SetScale then sec:SetScale(s) end end
    end
    if barCtrl._dialDivs then
        local angles = { 0.785398, 2.356194, 3.926991, 5.497787 }
        for i, sp in ipairs(barCtrl._dialDivs) do
            sp:SetDimensions(43 * s, math.max(1, 2 * s))
            sp:ClearAnchors(); sp:SetAnchor(CENTER, barCtrl, CENTER, math.cos(angles[i]) * 47.5 * s, math.sin(angles[i]) * 47.5 * s)
        end
    end
    if barCtrl._pillDiscs then
        for _, d in pairs(barCtrl._pillDiscs) do if d and d.SetScale then d:SetScale(s) end end
    end
    for _, btn in ipairs({ barCtrl.btnBg, barCtrl.btnCyro, barCtrl.btnIc, barCtrl.btnAuto }) do
        if btn then btn:SetScale(s) end
    end
    if KOTKQueueBarGrip then KOTKQueueBarGrip:SetScale(s) end
end

local function RenderQueueBar()
    local sv = ActiveSV()
    if not barCtrl then return end
    if sv and sv.queueBarEnabled == false then barCtrl:SetHidden(true); return end
    barCtrl:SetHidden(false); barCtrl:SetMovable(false); barCtrl:SetAlpha(1)

    local gA = math.min(1, math.max(0.2, ((sv and tonumber(sv.queueBarAlpha)) or 100) / 100))
    local bA = math.min(1, math.max(0.1, ((sv and tonumber(sv.queueBarBgOpacity)) or 100) / 100))
    local dialBgA = bA * gA
    local barScale = math.min(1.6, math.max(0.5, ((sv and tonumber(sv.queueBarScale)) or 100) / 100))

    if sv and sv.queueBarX ~= nil and sv.queueBarY ~= nil then
        barCtrl:ClearAnchors(); barCtrl:SetAnchor(CENTER, GuiRoot, CENTER, sv.queueBarX, sv.queueBarY)
    end

    EnsureDialLayers()
    EnsurePillMedallions()
    local styleId = (sv and sv.queueBarStyle) or 6
    local pal = DIAL_PALETTES[styleId]
    local circular = (pal ~= nil)
    if not circular then
        barScale = barScale * 0.85
    end
    local showBorder = (sv and sv.queueBarOuterBorder == true) or false

    local handle = KOTKQueueBarGrip
    if circular then
        barCtrl:SetDimensions(148 * barScale, 148 * barScale)
        if handle then
            handle:ClearAnchors(); handle:SetHidden(false); handle:SetDimensions(42, 42); handle:SetAnchor(CENTER, barCtrl, CENTER, 0, 0); handle:SetText("")
            if not barCtrl._centerIcon then
                local emb = WINDOW_MANAGER:CreateControl("KOTKQueueCenterEmblem", barCtrl, CT_CONTROL)
                emb:SetDimensions(28, 28); emb:SetAnchor(CENTER, barCtrl, CENTER, 0, 0)
                emb:SetDrawLayer(DL_OVERLAY); emb:SetDrawLevel(45); emb._parts = {}
                for i, sp in ipairs({
                    { w = 22, h = 2, x = 0, y = 0, a = 0.785398 },
                    { w = 22, h = 2, x = 0, y = 0, a = -0.785398 },
                    { w = 8, h = 2, x = -5, y = 5, a = -0.785398 },
                    { w = 8, h = 2, x = 5, y = 5, a = 0.785398 },
                }) do
                    local t = WINDOW_MANAGER:CreateControl("KOTKQueueEmblemP" .. i, emb, CT_TEXTURE)
                    t:SetDimensions(sp.w, sp.h); t:SetAnchor(CENTER, emb, CENTER, sp.x, sp.y)
                    t:SetTextureRotation(sp.a, 0.5, 0.5); t:SetDrawLayer(DL_OVERLAY); t:SetDrawLevel(45)
                    emb._parts[i] = t
                end
                function emb:SetColor(r, g, b, a)
                    for i = 1, #self._parts do self._parts[i]:SetColor(r, g, b, a) end
                end
                barCtrl._centerIcon = emb
            end
            barCtrl._centerIcon:SetHidden(false); barCtrl._centerIcon:SetColor(0.96, 0.86, 0.60, gA)
        end
        barCtrl.btnBg:ClearAnchors(); barCtrl.btnBg:SetDimensions(52, 24); barCtrl.btnBg:SetAnchor(CENTER, barCtrl, CENTER, 0, -49 * barScale)
        barCtrl.btnCyro:ClearAnchors(); barCtrl.btnCyro:SetDimensions(44, 24); barCtrl.btnCyro:SetAnchor(CENTER, barCtrl, CENTER, 49 * barScale, 0)
        barCtrl.btnIc:ClearAnchors(); barCtrl.btnIc:SetDimensions(48, 24); barCtrl.btnIc:SetAnchor(CENTER, barCtrl, CENTER, -49 * barScale, 0)
        barCtrl.btnAuto:ClearAnchors(); barCtrl.btnAuto:SetDimensions(44, 34); barCtrl.btnAuto:SetAnchor(CENTER, barCtrl, CENTER, 0, 49 * barScale)
    else
        barCtrl:SetDimensions((styleId == 3 and 246 or 284) * barScale, (styleId == 3 and 44 or 32) * barScale)
        if handle then
            handle:ClearAnchors(); handle:SetDimensions(1, 1); handle:SetAnchor(TOPLEFT, barCtrl, TOPLEFT, 0, 0)
            handle:SetText(""); handle:SetHidden(true)
        end
        if barCtrl._centerIcon then barCtrl._centerIcon:SetHidden(true) end
        if styleId == 3 then
            barCtrl.btnBg:ClearAnchors(); barCtrl.btnBg:SetDimensions(48, 34); barCtrl.btnBg:SetAnchor(LEFT, barCtrl, LEFT, 6 * barScale, 0)
            barCtrl.btnCyro:ClearAnchors(); barCtrl.btnCyro:SetDimensions(54, 38); barCtrl.btnCyro:SetAnchor(LEFT, barCtrl, LEFT, 60 * barScale, 0)
            barCtrl.btnIc:ClearAnchors(); barCtrl.btnIc:SetDimensions(48, 34); barCtrl.btnIc:SetAnchor(LEFT, barCtrl, LEFT, 120 * barScale, 0)
            barCtrl.btnAuto:ClearAnchors(); barCtrl.btnAuto:SetDimensions(68, 40); barCtrl.btnAuto:SetAnchor(LEFT, barCtrl, LEFT, 172 * barScale, 0)
        else
            barCtrl.btnBg:ClearAnchors(); barCtrl.btnBg:SetDimensions(56, 24); barCtrl.btnBg:SetAnchor(LEFT, barCtrl, LEFT, 6 * barScale, 0)
            barCtrl.btnCyro:ClearAnchors(); barCtrl.btnCyro:SetDimensions(64, 24); barCtrl.btnCyro:SetAnchor(LEFT, barCtrl, LEFT, 66 * barScale, 0)
            barCtrl.btnIc:ClearAnchors(); barCtrl.btnIc:SetDimensions(52, 24); barCtrl.btnIc:SetAnchor(LEFT, barCtrl, LEFT, 134 * barScale, 0)
            barCtrl.btnAuto:ClearAnchors(); barCtrl.btnAuto:SetDimensions(88, 24); barCtrl.btnAuto:SetAnchor(LEFT, barCtrl, LEFT, 190 * barScale, 0)
        end
    end

local cfg = CharQueueCfg()
    local bgQueued, bgReady = ReadBgStatus()
    local cyQueued, cyPos = ReadCampStatus(SelectedCampaignId("cyro"))
    local icQueued, icPos = ReadCampStatus(SelectedCampaignId("ic"))
    local elapsed = (bgQueuedSince > 0) and math.max(0, GetTimeStamp() - bgQueuedSince) or 0
    local timerText = string.format("%d:%02d", math.floor(elapsed / 60), elapsed % 60)

    barCtrl.btnBg:SetText(bgReady and "BG !" or (bgQueued and timerText or "BG"))
    barCtrl.btnCyro:SetText(cyQueued and ((cyPos > 0) and ("#" .. tostring(cyPos)) or "CYRO...") or "CYRO")
    barCtrl.btnIc:SetText(icQueued and ((icPos > 0) and ("#" .. tostring(icPos)) or "IC...") or "IC")
    barCtrl.btnAuto:SetText(circular and (cfg.auto and "AUTO\nON" or "AUTO\nOFF") or (cfg.auto and "AUTO ON" or "AUTO OFF"))

    barCtrl._dialRim:SetHidden(not (circular and showBorder))
    barCtrl._dialRing:SetHidden(not circular)
    barCtrl._dialCore:SetHidden(not circular)
    for i = 1, 4 do barCtrl._dialDivs[i]:SetHidden(not circular) end
    for _, sec in pairs(barCtrl._sectors) do sec:SetHidden(not circular) end

    if circular then
        local rR, rG, rB = pal.rim[1], pal.rim[2], pal.rim[3]
        barCtrl._dialRim:SetColor(rR, rG, rB, 0.78 * gA)
        barCtrl._dialRing:SetColor(rR, rG, rB, 0.88 * gA * math.max(0.25, bA))
        barCtrl._dialCore:SetColor(pal.core[1], pal.core[2], pal.core[3], 0.94 * dialBgA)
        for i = 1, 4 do barCtrl._dialDivs[i]:SetColor(rR, rG, rB, pal.divA * gA) end
        local states = { bg = bgQueued, cyro = cyQueued, ic = icQueued }
        for key, sec in pairs(barCtrl._sectors) do
            if states[key] then sec:SetColor(0.88, 0.70, 0.24, 0.88 * gA)
            elseif key == "auto" and cfg.auto then sec:SetColor(0.24, 0.68, 0.44, 0.72 * gA)
            else sec:SetColor(pal.sec[1], pal.sec[2], pal.sec[3], 0.75 * dialBgA) end
        end
    end

    if KOTKQueueBarBg then
        if circular or styleId == 3 or styleId == 4 then
            KOTKQueueBarBg:SetCenterColor(0, 0, 0, 0); KOTKQueueBarBg:SetEdgeColor(0, 0, 0, 0)
        elseif styleId == 2 then
            KOTKQueueBarBg:SetCenterColor(0.04, 0.05, 0.07, 0.74 * dialBgA)
            KOTKQueueBarBg:SetEdgeColor(0.60, 0.65, 0.75, showBorder and (0.38 * gA) or 0)
        else
            KOTKQueueBarBg:SetCenterColor(0.03, 0.04, 0.06, 0.34 * dialBgA)
            KOTKQueueBarBg:SetEdgeColor(1, 1, 1, showBorder and (0.12 * gA) or 0)
        end
    end

    for _, e in ipairs({
        { key = "bg", btn = barCtrl.btnBg, on = bgQueued, isAuto = false },
        { key = "cyro", btn = barCtrl.btnCyro, on = cyQueued, isAuto = false },
        { key = "ic", btn = barCtrl.btnIc, on = icQueued, isAuto = false },
        { key = "auto", btn = barCtrl.btnAuto, on = cfg.auto, isAuto = true },
    }) do
        local b = e.btn
        b:SetHidden(false); b:SetAlpha(gA); b:SetDrawLayer(DL_CONTROLS); b:SetDrawLevel(25)
        local lbl = b.GetLabelControl and b:GetLabelControl()
        if lbl then lbl:SetHidden(false); lbl:SetAlpha(1); lbl:SetDrawLayer(DL_OVERLAY); lbl:SetDrawLevel(40) end
        local pill = barCtrl._pillDiscs[e.key]
        pill:SetHidden(styleId ~= 3)
        if styleId == 3 then
            b._bg:SetCenterColor(0, 0, 0, 0); b._bg:SetEdgeColor(0, 0, 0, 0)
            if e.on and not e.isAuto then pill:SetColor(0.88, 0.70, 0.24, 0.90 * gA); b:SetNormalFontColor(0.07, 0.05, 0.02, 1)
            elseif e.on and e.isAuto then pill:SetColor(0.24, 0.68, 0.44, 0.88 * gA); b:SetNormalFontColor(0.04, 0.10, 0.06, 1)
            else pill:SetColor(0.06, 0.08, 0.13, 0.88 * dialBgA); b:SetNormalFontColor(0.92, 0.90, 0.84, 1) end
        elseif circular or styleId == 4 then
            b._bg:SetCenterColor(0, 0, 0, 0); b._bg:SetEdgeColor(0, 0, 0, 0)
            if e.on and not e.isAuto then b:SetNormalFontColor(circular and 0.07 or 1.0, circular and 0.05 or 0.84, circular and 0.02 or 0.25, 1)
            elseif e.on and e.isAuto then b:SetNormalFontColor(circular and 0.04 or 0.35, circular and 0.10 or 0.95, circular and 0.06 or 0.58, 1)
            else b:SetNormalFontColor(0.92, 0.89, 0.80, circular and 0.94 or 0.86) end
        elseif styleId == 2 then
            if e.on and not e.isAuto then
                b._bg:SetCenterColor(0.88, 0.70, 0.24, 0.90 * gA); b._bg:SetEdgeColor(0.84, 0.70, 0.36, 0.95 * gA); b:SetNormalFontColor(0.07, 0.05, 0.02, 1)
            elseif e.on and e.isAuto then
                b._bg:SetCenterColor(0.24, 0.68, 0.44, 0.90 * gA); b._bg:SetEdgeColor(0.42, 0.92, 0.62, 0.55 * gA); b:SetNormalFontColor(0.04, 0.10, 0.06, 1)
            else
                b._bg:SetCenterColor(0.07, 0.08, 0.12, 0.90 * dialBgA); b._bg:SetEdgeColor(0.84, 0.70, 0.36, 0.45 * gA); b:SetNormalFontColor(0.94, 0.92, 0.86, 1)
            end
        else
            b._bg:SetEdgeColor(0, 0, 0, 0)
            if e.on and not e.isAuto then b._bg:SetCenterColor(0.88, 0.70, 0.24, 0.82 * gA); b:SetNormalFontColor(0.07, 0.05, 0.02, 1)
            elseif e.on and e.isAuto then b._bg:SetCenterColor(0.24, 0.68, 0.44, 0.72 * gA); b:SetNormalFontColor(0.04, 0.10, 0.06, 1)
            else b._bg:SetCenterColor(0.09, 0.10, 0.11, 0.16 * dialBgA); b:SetNormalFontColor(0.78, 0.82, 0.88, 0.86) end
        end
    end
    ApplyHudScale(barScale)
end

local function CreateBarButton(parent, name, x, width, label, onClick)
    local b = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    b:SetDimensions(width, 22); b:SetAnchor(LEFT, parent, LEFT, x, 0)
    b:SetFont("$(BOLD_FONT)|12|soft-shadow-thin")
    b:SetVerticalAlignment(TEXT_ALIGN_CENTER); b:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    b:SetMouseOverFontColor(1, 0.94, 0.78, 1); b:SetText(label)
    local bg = WINDOW_MANAGER:CreateControl(name .. "Bg", b, CT_BACKDROP)
    bg:SetAnchorFill(); bg:SetEdgeTexture("", 1, 1, 1); b._bg = bg
    b:SetDrawLayer(DL_CONTROLS); b:SetDrawLevel(10)
    b:SetHandler("OnMouseDown", function(_, mb) if mb == MOUSE_BUTTON_INDEX_LEFT then StartBarDrag() end end)
    b:SetHandler("OnMouseUp", function(_, mb) if mb == MOUSE_BUTTON_INDEX_LEFT then StopBarDrag() end end)
    b:SetHandler("OnClicked", function(self, mb)
        if kotkBarDragged then kotkBarDragged = false; return end
        if onClick then onClick(self, mb) end
    end)
    return b
end

local function SwitchCampaignQueue(theater, title, mouseBtn)
    QueryCampaignSelectionData()
    ReloadAllChoices()
    local campId = SelectedCampaignId(theater)
    if not campId or campId <= 0 then
        d(UseFrench() and ("|cFF5555[KOTK File]|r Aucune campagne " .. title .. " configur\195\169e.") or ("|cFF5555[KOTK Queue]|r No " .. title .. " campaign configured.")); return
    end
    local grouped = IsUnitGrouped("player")
    local queued, _, qGrouped = ReadCampStatus(campId)
    local live = campLiveStatus[campId]
    if mouseBtn == MOUSE_BUTTON_INDEX_RIGHT or queued or (live and live.queued) then
        do
            LeaveCampaignQueue(campId, qGrouped == true)
            LeaveCampaignQueue(campId, grouped == true)
            LeaveCampaignQueue(campId, false)
            LeaveCampaignQueue(campId, true)
        end
        campLiveStatus[campId] = nil
        campIgnoreUntil[campId] = GetGameTimeMilliseconds() + 6000
        d(UseFrench() and ("|cFFAA00[KOTK File]|r File " .. title .. " quitt\195\169e (ID " .. tostring(campId) .. ").") or ("|cFFAA00[KOTK Queue]|r Left " .. title .. " queue (ID " .. tostring(campId) .. ")."))
    else
        campIgnoreUntil[campId] = nil
        QueueForCampaign(campId, grouped == true)
        campLiveStatus[campId] = { queued = true, pos = 0, grouped = grouped == true, state = 1 }
        d(UseFrench() and ("|c00FF88[KOTK File]|r File " .. title .. " lanc\195\169e (ID " .. tostring(campId) .. ").") or ("|c00FF88[KOTK Queue]|r Joined " .. title .. " queue (ID " .. tostring(campId) .. ")."))
    end
    RenderQueueBar(); zo_callLater(RenderQueueBar, 350); zo_callLater(RenderQueueBar, 1200)
end

local function CreateQueueBar()
    if barCtrl then return end
    barCtrl = WINDOW_MANAGER:CreateControl("KOTKQueueBar", GuiRoot, CT_TOPLEVELCONTROL)
    barCtrl:SetDimensions(148, 148); barCtrl:SetAnchor(CENTER, GuiRoot, CENTER, 0, 300)
    barCtrl:SetClampedToScreen(true); barCtrl:SetMouseEnabled(true); barCtrl:SetMovable(false)
    barCtrl:SetHandler("OnMouseDown", function(_, mb) if mb == MOUSE_BUTTON_INDEX_LEFT then StartBarDrag() end end)
    barCtrl:SetHandler("OnMouseUp", function(_, mb) if mb == MOUSE_BUTTON_INDEX_LEFT then StopBarDrag() end end)
    local bg = WINDOW_MANAGER:CreateControl("KOTKQueueBarBg", barCtrl, CT_BACKDROP)
    bg:SetAnchorFill(); bg:SetEdgeTexture("", 1, 1, 1)
    local handle = WINDOW_MANAGER:CreateControl("KOTKQueueBarGrip", barCtrl, CT_LABEL)
    handle:SetDimensions(42, 42); handle:SetAnchor(CENTER, barCtrl, CENTER, 0, 0)
    handle:SetMouseEnabled(true); handle:SetDrawLayer(DL_OVERLAY); handle:SetDrawLevel(50)
    handle:SetHandler("OnMouseDown", function(_, mb) if mb == MOUSE_BUTTON_INDEX_LEFT then StartBarDrag() end end)
    handle:SetHandler("OnMouseUp", function(_, mb)
        if not StopBarDrag() and mb == MOUSE_BUTTON_INDEX_LEFT then AcceptPendingPvpPrompt(); RenderQueueBar() end
    end)
    barCtrl.btnBg = CreateBarButton(barCtrl, "KOTKQueueBtnBG", 6, 56, "BG", function(_, mb)
        if mb == MOUSE_BUTTON_INDEX_RIGHT or ReadBgStatus() then
            CancelGroupSearches()
            bgQueuedSince = 0
            d(UseFrench() and "|cFFAA00[KOTK File]|r File BG annul\195\169e." or "|cFFAA00[KOTK Queue]|r BG queue canceled.")
        else
            ReloadBgQueues()
            local picks = SelectedBgEntries()
            local mgr = ZO_ACTIVITY_FINDER_ROOT_MANAGER
            if #picks > 0 and mgr and mgr.StartSearch then
                mgr:ClearSelections()
                local names = {}
                for _, item in ipairs(picks) do
                    item.entry:SetSelected(true)
                    table.insert(names, zo_strformat("<<1>>", item.entry.rawName or tostring(item.key)))
                end
                if not (IsCurrentlySearchingForGroup and IsCurrentlySearchingForGroup()) then mgr:StartSearch() end
                bgQueuedSince = GetTimeStamp()
                d((UseFrench() and "|c00FF88[KOTK File]|r File BG lanc\195\169e (" or "|c00FF88[KOTK Queue]|r BG queue started (") .. tostring(#names) .. ") : " .. table.concat(names, ", "))
            else
                d(UseFrench() and "|cFF5555[KOTK File]|r Aucune file BG coch\195\169e ou active pour ce personnage." or "|cFF5555[KOTK Queue]|r No active Battleground queue selected for this character.")
            end
        end
        zo_callLater(RenderQueueBar, 250); zo_callLater(RenderQueueBar, 900)
    end)
    barCtrl.btnCyro = CreateBarButton(barCtrl, "KOTKQueueBtnCyro", 66, 64, "CYRO", function(_, mb) SwitchCampaignQueue("cyro", "Cyrodiil", mb) end)
    barCtrl.btnIc = CreateBarButton(barCtrl, "KOTKQueueBtnIC", 134, 52, "IC", function(_, mb) SwitchCampaignQueue("ic", UseFrench() and "Cit\195\169 Imp\195\169riale" or "Imperial City", mb) end)
    barCtrl.btnAuto = CreateBarButton(barCtrl, "KOTKQueueBtnAuto", 190, 88, "AUTO OFF", function()
        local cfg = CharQueueCfg(); cfg.auto = not cfg.auto; RenderQueueBar()
    end)
    local function AttachTip(ctrl, getText)
        ctrl:SetHandler("OnMouseEnter", function(self)
            ClearTooltip(InformationTooltip); InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -6)
            SetTooltipText(InformationTooltip, getText())
        end)
        ctrl:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
    end
    AttachTip(barCtrl.btnBg, function()
        local q = ReadBgStatus()
        return (UseFrench() and "|cFFD700Champ de bataille|r\n" or "|cFFD700Battleground|r\n") .. SelectedBgNamesText("\n") .. "\n"
            .. (q and (UseFrench() and "|c00FF88En file d'attente|r (clic pour annuler)" or "|c00FF88Queued|r (click to cancel)")
                or (UseFrench() and "Clic gauche : rejoindre la file" or "Left-click: join queue"))
    end)
    AttachTip(barCtrl.btnCyro, function()
        local id = SelectedCampaignId("cyro")
        local nm = (id and id > 0) and zo_strformat("<<1>>", GetCampaignName(id)) or "-"
        local q, pos = ReadCampStatus(id)
        return "|cFFD700Cyrodiil|r\n" .. nm .. "\n" .. (q and ((pos > 0) and ("#" .. tostring(pos)) or (UseFrench() and "En file" or "Queued"))
            or (UseFrench() and "Clic gauche : rejoindre la file" or "Left-click: join queue"))
    end)
    AttachTip(barCtrl.btnIc, function()
        local id = SelectedCampaignId("ic")
        local nm = (id and id > 0) and zo_strformat("<<1>>", GetCampaignName(id)) or "-"
        local q, pos = ReadCampStatus(id)
        return (UseFrench() and "|cFFD700Cit\195\169 Imp\195\169riale|r\n" or "|cFFD700Imperial City|r\n") .. nm .. "\n"
            .. (q and ((pos > 0) and ("#" .. tostring(pos)) or (UseFrench() and "En file" or "Queued"))
                or (UseFrench() and "Clic gauche : rejoindre la file" or "Left-click: join queue"))
    end)
    AttachTip(barCtrl.btnAuto, function()
        return UseFrench() and "|cFFD700Auto-Accept PvP|r\nConfirme uniquement BG, Cyrodiil et Cit\195\169 Imp\195\169riale (jamais PvE)."
            or "|cFFD700PvP Auto-Accept|r\nConfirms only BG, Cyrodiil, and Imperial City queues (never PvE)."
    end)
    AttachTip(handle, function()
        return UseFrench() and "|cFFD700King of the Kill — HUD PvP|r\nClic : accepter une entr\195\169e PvP en attente\nGlisser : d\195\169placer"
            or "|cFFD700King of the Kill — PvP HUD|r\nClick: accept pending PvP prompt\nDrag: move"
    end)
    do
        local frag = ZO_SimpleSceneFragment:New(barCtrl)
        HUD_SCENE:AddFragment(frag); HUD_UI_SCENE:AddFragment(frag)
    end
end

function KOTK.AppendQueueMenuOptions(controls)
    ReloadAllChoices()
    local function MakeBgSlot(idx)
        return {
            type = "checkbox",
            name = function() return bgLabels[idx] and ("BG : " .. bgLabels[idx]) or ("BG #" .. idx) end,
            disabled = function() return bgKeys[idx] == nil end,
            getFunc = function()
                local k = bgKeys[idx]; if not k then return false end
                local c = CharQueueCfg()
                if next(c.bgMulti) == nil then return (c.bg or k) == k end
                return c.bgMulti[k] == true
            end,
            setFunc = function(v)
                local k = bgKeys[idx]; if not k then return end
                local c = CharQueueCfg()
                if next(c.bgMulti) == nil then
                    local defKey = (c.bg and bgEntryByKey[c.bg]) and c.bg or bgKeys[1]
                    if defKey then c.bgMulti[defKey] = true end
                end
                c.bgMulti[k] = v; RenderQueueBar()
            end,
        }
    end
    local items = {
        { type = "header", name = "|c55CCFFHUD PVP (BG / CYRO / IC)|r" },
        { type = "checkbox", name = function() return UseFrench() and "Afficher le HUD PvP" or "Show PvP HUD" end,
          getFunc = function() local sv = ActiveSV(); return not sv or sv.queueBarEnabled ~= false end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarEnabled = v end; RenderQueueBar() end, default = true },
        { type = "checkbox", name = function() return UseFrench() and "Verrouiller la position" or "Lock Position" end,
          getFunc = function() local sv = ActiveSV(); return sv and sv.queueBarLocked == true or false end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarLocked = v end; RenderQueueBar() end, default = false },
        { type = "dropdown", name = function() return UseFrench() and "Style visuel" or "Visual Style" end,
          choices = BAR_STYLE_NAMES, choicesValues = BAR_STYLE_IDS,
          getFunc = function() local sv = ActiveSV(); return (sv and sv.queueBarStyle) or 6 end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarStyle = v end; RenderQueueBar() end, default = 6 },
        { type = "checkbox", name = function() return UseFrench() and "Bordure externe" or "Outer Border" end,
          getFunc = function() local sv = ActiveSV(); return (sv and sv.queueBarOuterBorder == true) or false end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarOuterBorder = v end; RenderQueueBar() end, default = false },
        { type = "slider", name = function() return UseFrench() and "Taille / \195\137chelle (%)" or "Size / Scale (%)" end,
          min = 50, max = 160, step = 5,
          getFunc = function() local sv = ActiveSV(); return (sv and tonumber(sv.queueBarScale)) or 100 end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarScale = v end; RenderQueueBar() end, default = 100 },
        { type = "slider", name = function() return UseFrench() and "Opacit\195\169 globale (%)" or "Overall Opacity (%)" end,
          min = 20, max = 100, step = 5,
          getFunc = function() local sv = ActiveSV(); return (sv and tonumber(sv.queueBarAlpha)) or 100 end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarAlpha = v end; RenderQueueBar() end, default = 100 },
        { type = "slider", name = function() return UseFrench() and "Opacit\195\169 du fond (%)" or "Background Opacity (%)" end,
          min = 10, max = 100, step = 5,
          getFunc = function() local sv = ActiveSV(); return (sv and tonumber(sv.queueBarBgOpacity)) or 100 end,
          setFunc = function(v) local sv = ActiveSV(); if sv then sv.queueBarBgOpacity = v end; RenderQueueBar() end, default = 100 },
    }
    for idx = 1, math.max(#bgKeys, 4) do table.insert(items, MakeBgSlot(idx)) end
    table.insert(items, { type = "dropdown", name = function() return UseFrench() and "Campagne Cyrodiil" or "Cyrodiil Campaign" end,
        choices = cyroLabels, choicesValues = cyroIds,
        getFunc = function() return CharQueueCfg().cyro or 0 end, setFunc = function(v) CharQueueCfg().cyro = v; RenderQueueBar() end })
    table.insert(items, { type = "dropdown", name = function() return UseFrench() and "Campagne Cit\195\169 Imp\195\169riale" or "Imperial City Campaign" end,
        choices = icLabels, choicesValues = icIds,
        getFunc = function() return CharQueueCfg().ic or 0 end, setFunc = function(v) CharQueueCfg().ic = v; RenderQueueBar() end })
    table.insert(items, { type = "checkbox", name = function() return UseFrench() and "Auto-Accept PvP (BG / Cyro / IC)" or "PvP Auto-Accept (BG / Cyro / IC)" end,
        getFunc = function() return CharQueueCfg().auto == true end,
        setFunc = function(v) CharQueueCfg().auto = v; RenderQueueBar() end, default = false })
    for _, item in ipairs(items) do table.insert(controls, item) end
end

function KOTK.InitQueueBar()
EM:RegisterForEvent("KOTK_QueueCampData", EVENT_CAMPAIGN_SELECTION_DATA_CHANGED, function() ReloadAllChoices(); RenderQueueBar() end)
EM:RegisterForEvent("KOTK_QueueCampJoined", EVENT_CAMPAIGN_QUEUE_JOINED, function(_, campId, grouped)
    if campId and campId > 0 then campIgnoreUntil[campId] = nil; campLiveStatus[campId] = { queued = true, pos = 0, grouped = grouped == true, state = 1 } end
    RenderQueueBar()
end)
EM:RegisterForEvent("KOTK_QueueCampLeft", EVENT_CAMPAIGN_QUEUE_LEFT, function(_, campId)
    if campId and campId > 0 then campLiveStatus[campId] = nil; campIgnoreUntil[campId] = GetGameTimeMilliseconds() + 6000 end
    RenderQueueBar()
end)
EM:RegisterForEvent("KOTK_QueueCampPos", EVENT_CAMPAIGN_QUEUE_POSITION_CHANGED, function(_, campId, grouped, position)
    if campId and campId > 0 and not (campIgnoreUntil[campId] and GetGameTimeMilliseconds() < campIgnoreUntil[campId]) then
        local cur = campLiveStatus[campId] or { queued = true, pos = 0, grouped = grouped == true, state = 1 }
        cur.queued = true; cur.grouped = grouped == true; cur.pos = tonumber(position) or 0
        campLiveStatus[campId] = cur
    end
    RenderQueueBar()
end)
EM:RegisterForEvent("KOTK_QueueCampState", EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, function(_, campId, grouped, state)
    if campId and campId > 0 and campLiveStatus[campId] then campLiveStatus[campId].state = state end
    RenderQueueBar()
    if (state == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING or state == 2) and CharQueueCfg().auto then
        zo_callLater(function() if CharQueueCfg().auto then ConfirmCampaignEntry(campId, grouped, true) end end, 250)
    end
end)
EM:RegisterForEvent("KOTK_QueueActState", EVENT_ACTIVITY_FINDER_STATUS_UPDATE, function(_, status)
    RenderQueueBar()
    if status == ACTIVITY_FINDER_STATUS_READY_CHECK and CharQueueCfg().auto and IsCurrentActivityBg() then
        zo_callLater(function() if CharQueueCfg().auto and IsCurrentActivityBg() then AcceptLFGReadyCheckNotification() end end, 250)
    end
end)
do
    ZO_ACTIVITY_FINDER_ROOT_MANAGER:RegisterCallback("OnUpdateLocationData", function() ReloadBgQueues(); RenderQueueBar() end)
end
local lastPollSig = ""
EM:RegisterForUpdate("KOTKQueuePoll", 1000, function()
    if not barCtrl or barCtrl:IsHidden() then return end
    local bgQ, bgReady = ReadBgStatus()
    local cyQ, cyPos = ReadCampStatus(SelectedCampaignId("cyro"))
    local icQ, icPos = ReadCampStatus(SelectedCampaignId("ic"))
    if not (bgQ or cyQ or icQ) then
        if lastPollSig ~= "" then
            lastPollSig = ""
            RenderQueueBar()
        end
        return
    end
    local sig = tostring(bgQ) .. ":" .. tostring(bgReady) .. ":" .. tostring(cyQ) .. ":" .. tostring(icQ)
    if sig ~= lastPollSig then
        lastPollSig = sig
        RenderQueueBar()
        return
    end
    local elapsed = (bgQueuedSince > 0) and math.max(0, GetTimeStamp() - bgQueuedSince) or 0
    local timerText = string.format("%d:%02d", math.floor(elapsed / 60), elapsed % 60)
    barCtrl.btnBg:SetText(bgReady and "BG !" or (bgQ and timerText or "BG"))
    barCtrl.btnCyro:SetText(cyQ and ((cyPos > 0) and ("#" .. tostring(cyPos)) or "CYRO...") or "CYRO")
    barCtrl.btnIc:SetText(icQ and ((icPos > 0) and ("#" .. tostring(icPos)) or "IC...") or "IC")
end)
EM:RegisterForEvent("KOTK_QueueInit", EVENT_PLAYER_ACTIVATED, function()
    local sv = ActiveSV()
    if sv then
        if sv.queueBarLocked == nil then sv.queueBarLocked = false end
        if not sv.queueBarPreset6 then sv.queueBarPreset6 = true; sv.queueBarStyle = 6; sv.queueBarOuterBorder = false; sv.queueBarScale = 100; sv.queueBarAlpha = 100; sv.queueBarBgOpacity = 100 end
        if sv.queueBarOuterBorder == nil then sv.queueBarOuterBorder = false end
        if sv.queueBarScale == nil then sv.queueBarScale = 100 end
        if sv.queueBarAlpha == nil then sv.queueBarAlpha = 100 end
        if sv.queueBarBgOpacity == nil then sv.queueBarBgOpacity = 100 end
    end
    CreateQueueBar(); ReloadAllChoices()
    QueryCampaignSelectionData()
    RenderQueueBar()
end)
end
