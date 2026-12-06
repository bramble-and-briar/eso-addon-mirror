-- XZRO LLC - XZRO Products Division | https://xzro.cc
-- Presentation adapter for the standard CombatAlerts 2.7.3 cast bars and
-- CrutchAlerts 2.30.0 notification lines. The original detection, timers,
-- interruption handling, sounds, and encounter-specific displays remain owned
-- by their respective addons. Only represented standard lines are suppressed.
local HUD = {}
RearOpportunities.HUD = HUD
local NAME = "XZRO_ROA_HUD"
local running, root, body = false, nil, nil
local rows, suppressed = {}, {}
local ROW_HEIGHT, GAP = 58, 8
local ICON_SIZE, FONT_SIZE = 48, 32

local function Font(size)
    return string.format("$(BOLD_FONT)|%d|thick-outline", size)
end

local function Clean(text)
    return tostring(text or ""):gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", "")
        :gsub("[\r\n]+", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
end

local function Seconds(text)
    return tonumber(Clean(text):match("^(%d+%.?%d*)s?$"))
end

-- Boss rows are a projection of the canonical marker assignments, not a
-- second detection system. A skull stays until its assignment is removed.
local function CollectBosses()
    local bosses = {}
    for i = 1, 6 do
        local tag = "boss" .. i
        local texture = RearOpportunities.GetIconTexture(tag)
        if texture then
            local name = Clean(GetUnitName(tag))
            bosses[#bosses + 1] = {
                displayTitle = name ~= "" and name or ("Boss " .. i),
                icon = texture, action = "", members = {}, boss = true,
            }
        end
    end
    table.sort(bosses, function(a, b) return a.icon < b.icon end)
    return bosses
end

local function Collect()
    local alerts = {}
    local now = GetGameTimeMilliseconds()
    local bars = CombatAlerts.castAlerts and CombatAlerts.castAlerts.bars or {}
    for _, bar in ipairs(bars) do
        if bar.id ~= nil and not bar.delayed and bar.endTime >= now - 100 then
            local title, action = Clean(bar.ui.caption:GetText()), Clean(bar.ui.action:GetText())
            if title ~= "" then
                alerts[#alerts + 1] = { provider = "CCA", title = title,
                    name = title:lower(), action = action,
                    icon = bar.ui.icon:GetTextureFileName(), displayTitle = bar.ui.caption:GetText(),
                    seconds = math.max(0, (bar.endTime - now) / 1000),
                    control = bar.ui.control, bar = bar }
            end
        end
    end
    -- The actual Crutch Core.lua allocates contiguous Line1..LineN controls.
    -- Reading their live state preserves its custom durations and cancellation.
    local index = 1
    if CrutchAlertsContainer then
        while true do
            local line = CrutchAlertsContainer:GetNamedChild("Line" .. index)
            if not line then break end
            if not line:IsHidden() then
                local title = Clean(line:GetNamedChild("Label"):GetText())
                local timer = line:GetNamedChild("Timer")
                if title ~= "" and Clean(line:GetNamedChild("Id"):GetText()) == "" then
                    alerts[#alerts + 1] = { provider = "Crutch", title = title,
                        name = title:lower(), action = "",
                        icon = line:GetNamedChild("Icon"):GetTextureFileName(),
                        displayTitle = line:GetNamedChild("Label"):GetText(),
                        seconds = not timer:IsHidden() and Seconds(timer:GetText()) or nil,
                        control = line }
                end
            end
            index = index + 1
        end
    end
    return alerts
end

local function SameCast(a, b)
    -- Do not merge two independently tracked casts merely because the names
    -- match. CCA's caption may append the caster in parentheses.
    if a.provider == b.provider or not a.seconds or not b.seconds then return false end
    if math.abs(a.seconds - b.seconds) > 0.25 then return false end
    if not a.icon or a.icon == "" or a.icon ~= b.icon then return false end
    local cca, crutch = a, b
    if cca.provider ~= "CCA" then cca, crutch = b, a end
    return cca.name == crutch.name or cca.name:gsub("%s+%b()$", "") == crutch.name
end

local function Group(alerts)
    -- Only unambiguous one-to-one cross-provider matches are merged. If two
    -- enemies cast the same ability, neither distinct cast is discarded.
    local matches, counts, taken, result = {}, {}, {}, {}
    for i, a in ipairs(alerts) do
        if a.provider == "CCA" then
            for j, b in ipairs(alerts) do
                if SameCast(a, b) then
                    counts[i], counts[j] = (counts[i] or 0) + 1, (counts[j] or 0) + 1
                    matches[i] = j
                end
            end
        end
    end
    for i, j in pairs(matches) do
        if counts[i] == 1 and counts[j] == 1 then taken[j] = true end
    end
    for i, alert in ipairs(alerts) do
        if not taken[i] then
            local row = { title = alert.title, displayTitle = alert.displayTitle, icon = alert.icon,
                action = alert.action, seconds = alert.seconds,
                members = { alert }, order = i }
            local j = matches[i]
            if j and taken[j] and counts[i] == 1 then
                row.members[2] = alerts[j]
                row.seconds = math.min(row.seconds, alerts[j].seconds)
            end
            result[#result + 1] = row
        end
    end
    table.sort(result, function(a, b)
        local pa, pb = a.action ~= "" and 0 or (a.seconds or math.huge),
                       b.action ~= "" and 0 or (b.seconds or math.huge)
        if pa == pb then return a.order < b.order end
        return pa < pb
    end)
    return result
end

local function Label(parent, suffix, font)
    local label = WINDOW_MANAGER:CreateControl(parent:GetName() .. suffix, parent, CT_LABEL)
    label:SetFont(font)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function MakeRow(i)
    local control = WINDOW_MANAGER:CreateControl(NAME .. "Row" .. i, body, CT_CONTROL)
    local icon = WINDOW_MANAGER:CreateControl(control:GetName() .. "Icon", control, CT_TEXTURE)
    icon:SetDimensions(ICON_SIZE, ICON_SIZE)
    icon:SetAnchor(LEFT, control, LEFT, 6, 0)
    local title = Label(control, "Title", Font(FONT_SIZE))
    local timer = Label(control, "Timer", Font(FONT_SIZE))
    timer:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    rows[i] = { control = control, icon = icon, title = title, timer = timer }
    return rows[i]
end

local function Restore(control, info)
    if info.bar then
        -- Native CombatAlerts still owns bar lifetime and delayed visibility.
        control:SetAlpha(info.bar.id ~= nil and not info.bar.delayed and 1 or 0)
    else
        control:SetAlpha(info.alpha)
    end
end

local function ApplySuppression(wanted)
    for control, info in pairs(suppressed) do
        if not wanted[control] then Restore(control, info); suppressed[control] = nil end
    end
    for control, alert in pairs(wanted) do
        if not suppressed[control] then
            suppressed[control] = { alpha = control:GetAlpha(), bar = alert.bar }
        end
        if control:GetAlpha() ~= 0 then control:SetAlpha(0) end
    end
end

function HUD.Refresh()
    if not running then return end
    local list = CollectBosses()
    local bossCount = #list
    local alerts = Group(Collect())
    for _, alert in ipairs(alerts) do list[#list + 1] = alert end
    local screenHeight = GuiRoot:GetHeight()
    local scale = math.max(0.35, screenHeight / 1080)
    local width = math.max(1, math.min(math.floor(GuiRoot:GetWidth() * 0.42), math.floor(620 * scale)))
    local gap = math.max(2, math.floor(GAP * scale))
    local available = math.max(1, math.floor(screenHeight * 0.64))
    local rowHeight = math.floor(ROW_HEIGHT * scale)
    if bossCount > 0 then
        rowHeight = math.max(1, math.min(rowHeight, math.floor(available / bossCount) - gap))
    end
    local capacity = math.max(bossCount, 1, math.floor(available / (rowHeight + gap)))
    local iconSize = math.max(1, math.min(math.floor(ICON_SIZE * scale), rowHeight - 4))
    local fontSize = math.max(1, math.min(math.floor(FONT_SIZE * scale), rowHeight - 4))
    local timerWidth = math.floor(100 * scale)
    local pad = math.max(2, math.floor(8 * scale))
    local n = math.min(#list, capacity)
    local wanted = {}
    body:ClearAnchors()
    body:SetAnchor(TOPRIGHT, root, TOPRIGHT, -32, math.floor(GuiRoot:GetHeight() * 0.22))
    body:SetDimensions(width, n * (rowHeight + gap))
    body:SetHidden(n == 0)
    local now = GetGameTimeMilliseconds()
    for i = 1, n do
        local alert = list[i]
        local row = rows[i] or MakeRow(i)
        row.control:ClearAnchors()
        row.control:SetAnchor(TOPLEFT, body, TOPLEFT, 0, (i - 1) * (rowHeight + gap))
        row.control:SetDimensions(width, rowHeight)
        row.title:ClearAnchors()
        row.title:SetAnchor(LEFT, row.control, LEFT, iconSize + 2 * pad, 0)
        row.title:SetDimensions(math.max(1, width - iconSize - 3 * pad - (alert.seconds and timerWidth + pad or 0)), rowHeight)
        row.title:SetFont(Font(fontSize))
        row.timer:SetFont(Font(fontSize))
        row.icon:ClearAnchors()
        row.icon:SetAnchor(LEFT, row.control, LEFT, pad, 0)
        row.icon:SetDimensions(iconSize, iconSize)
        row.icon:SetHidden(not alert.icon or alert.icon == "")
        if alert.icon and alert.icon ~= "" then row.icon:SetTexture(alert.icon) end
        row.timer:ClearAnchors()
        row.timer:SetAnchor(RIGHT, row.control, RIGHT, -pad, 0)
        row.timer:SetDimensions(timerWidth, rowHeight)
        row.timer:SetHidden(alert.seconds == nil)
        row.title:SetText(alert.action ~= "" and (alert.action .. " - " .. alert.displayTitle) or alert.displayTitle)
        row.timer:SetText(alert.seconds and string.format("%.1fs", alert.seconds) or "")
        local urgent = alert.action ~= "" or (alert.seconds and alert.seconds <= 1)
        if urgent and not alert.boss then
            local pulse = 0.65 + 0.35 * (1 + math.sin(now / 105)) / 2
            row.title:SetColor(1, 0.25, 0.25, pulse)
            row.timer:SetColor(1, 0.25, 0.25, pulse)
        else
            row.title:SetColor(1, 1, 1, 1)
            row.timer:SetColor(1, 0.83, 0.30, 1)
        end
        row.control:SetHidden(false)
        for _, member in ipairs(alert.members) do wanted[member.control] = member end
    end
    for i = n + 1, #rows do rows[i].control:SetHidden(true) end
    -- Overflow alerts remain in their original displays rather than be lost.
    ApplySuppression(wanted)
end

function HUD.Initialize()
    root = WINDOW_MANAGER:CreateTopLevelWindow(NAME)
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)
    body = WINDOW_MANAGER:CreateControl(NAME .. "Body", root, CT_CONTROL)
    body:SetAnchor(TOPRIGHT, root, TOPRIGHT, -32, math.floor(GuiRoot:GetHeight() * 0.22))
    body:SetHidden(true)
    LibCombatAlerts.ToggleUIFragment(ZO_SimpleSceneFragment:New(root), true)
    -- Post-hooks leave all provider return values, options, and logic intact.
    ZO_PostHook(CombatAlerts, "CastAlertsStart", HUD.Refresh)
    ZO_PostHook(CombatAlerts, "CastAlertsStop", HUD.Refresh)
    ZO_PostHook(CombatAlerts, "CastAlertsUpdate", HUD.Refresh)
    ZO_PostHook(CrutchAlerts, "DisplayNotification", HUD.Refresh)
    ZO_PostHook(CrutchAlerts, "Interrupted", HUD.Refresh)
    ZO_PostHook(CrutchAlerts, "InterruptAbility", HUD.Refresh)
    ZO_PostHook(CrutchAlerts, "InterruptAbilityOnTarget", HUD.Refresh)
end

function HUD.Start()
    if running then return end
    running = true
    EVENT_MANAGER:RegisterForUpdate(NAME, 100, HUD.Refresh)
    HUD.Refresh()
end

function HUD.Stop()
    if not running then return end
    running = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    ApplySuppression({})
    body:SetHidden(true)
    for _, row in ipairs(rows) do row.control:SetHidden(true) end
end
