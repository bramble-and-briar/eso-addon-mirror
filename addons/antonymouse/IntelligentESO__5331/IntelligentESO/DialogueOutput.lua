-- Local text output only. The panel is created once, on the first display.
IntelligentESOOutput = {}
local output = IntelligentESOOutput
local namespace = "IntelligentESO.Output"
local window, speaker, body
local active, nativeAt, report
local sequence, shown, last = 0, 0, "none"

local function elapsed(now, thenMs)
    return (now - thenMs) % 4294967296
end

local function createPanel()
    window = WINDOW_MANAGER:CreateTopLevelWindow("IntelligentESOSubtitle")
    window:SetHidden(true)
    window:SetMouseEnabled(false)
    local panel = WINDOW_MANAGER:CreateControl("IntelligentESOSubtitleBackdrop", window, CT_BACKDROP)
    panel:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    panel:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, 0, 0)
    panel:SetCenterColor(0.045, 0.038, 0.030, 0.88)
    panel:SetEdgeColor(0.65, 0.53, 0.32, 0.55)
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetMouseEnabled(false)

    speaker = WINDOW_MANAGER:CreateControl("IntelligentESOSubtitleSpeaker", window, CT_LABEL)
    speaker:SetFont("ZoFontGameBold")
    speaker:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    speaker:SetColor(0.95, 0.79, 0.51, 1)
    speaker:SetAnchor(TOP, window, TOP, 0, 10)
    body = WINDOW_MANAGER:CreateControl("IntelligentESOSubtitleText", window, CT_LABEL)
    body:SetFont("ZoFontGameLarge")
    body:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    body:SetColor(1, 0.97, 0.90, 1)
    body:SetAnchor(TOP, speaker, BOTTOM, 0, 3)
end

-- Measure with the actual font in UI units. The label is hidden during layout.
-- Give it room to grow again after a previous, shorter subtitle.
local function layout(label, text, width, availableHeight)
    if width <= 4 or availableHeight <= 0 then return false end
    label:SetDimensions(width * 2, availableHeight)
    label:SetMaxLineCount(1)
    local function fits(line)
        label:SetText(line)
        return label:GetTextWidth() <= width - 4 and not label:WasTruncated()
    end

    local lines = {}
    for paragraph in (text .. "\n"):gmatch("([^\n]*)\n") do
        local line = ""
        for word in paragraph:gmatch("%S+") do
            local candidate = line == "" and word or line .. " " .. word
            if fits(candidate) then
                line = candidate
            else
                if line ~= "" then lines[#lines+1] = line end
                line = word
                if not fits(word) then
                    -- Split a long token only at UTF-8 character boundaries.
                    line = ""
                    for char in word:gmatch("[^\128-\191][\128-\191]*") do
                        if line ~= "" and not fits(line .. char) then
                            lines[#lines+1] = line
                            line = ""
                        end
                        line = line .. char
                    end
                end
            end
        end
        lines[#lines+1] = line
    end

    label:SetDimensions(width, availableHeight)
    label:SetMaxLineCount(#lines)
    label:SetText(table.concat(lines, "\n"))
    local height = math.ceil(label:GetTextHeight())
    if height <= 0 or height > availableHeight then return false end
    label:SetHeight(height)
    return not label:WasTruncated()
end

local function show(ticket)
    if not window then createPanel() end
    local width = math.min(680, math.floor(GuiRoot:GetWidth() * 0.72))
    local offset = math.max(150, math.floor(GuiRoot:GetHeight() * 0.23))
    local name = GetCompanionName(ticket.companionId)
    if not name or name == "" then return false end
    local available = GuiRoot:GetHeight() - offset - 27
    if not layout(speaker, zo_strformat(SI_UNIT_NAME, name), width - 48, available) then return false end
    if not layout(body, ticket.text, width - 48, available - speaker:GetHeight()) then return false end
    local height = speaker:GetHeight() + body:GetHeight() + 27
    window:ClearAnchors()
    window:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -offset)
    window:SetDimensions(width, height)
    window:SetHidden(false)
    return not window:IsHidden() and not body:IsHidden()
end

local policy = IntelligentESORuleData.rules.delivery

local function showing(name)
    return (not SCENE_MANAGER.GetScene or SCENE_MANAGER:GetScene(name)) and SCENE_MANAGER:IsShowing(name)
end

-- Only remarks already on screen can cross into combat. Do not let advice
-- about waiting, passing by or deciding what to do survive the decision.
local combatIntents = {ready=true, calm=true, magic=true, endurance=true, reserves=true}
local function enteringCombat(ticket, now)
    if not ticket or not ticket.segmentAt or ticket.subject ~= "target"
        or not combatIntents[ticket.intent] then return false end
    ticket.combatAt = ticket.combatAt or now
    ticket.display.combatGrace = true
    return elapsed(now, ticket.combatAt) < policy.combatGraceMs
end

local function blocked(companionId, ticket)
    if not IsPlayerActivated() then return "loading" end
    if IsUnitDead("player") then return "player dead" end
    local now = GetGameTimeMilliseconds()
    if nativeAt and elapsed(now, nativeAt) < 5000 then return "recent game subtitle" end
    local id = GetActiveCompanionDefId() or 0
    if id == 0 then return "summon a companion first" end
    if companionId and companionId ~= id then return "companion changed" end
    if IsUnitInCombat("player") or (ticket and ticket.combatAt) then
        if not enteringCombat(ticket, now) then return "in combat" end
    end

    local interaction = GetInteractionType()
    local started = ticket and ticket.subject and ticket.shownAt
    local hud = showing("hud") or showing("hudui")
    if interaction ~= INTERACTION_NONE then
        if ticket then ticket.display.interactionType = interaction end
        if started and interaction == INTERACTION_CRAFT then return "crafting" end
        if started and ticket.segmentAt and interaction == INTERACTION_LOOT
            and (hud or showing("loot") or showing("lootGamepad") or showing("lootInventoryGamepad")) then
            ticket.display.loot = true
            return
        end
        return "interaction active"
    end
    if not hud then
        if started and (showing("inventory") or showing("gamepad_inventory_root")) then
            return "inventory"
        end
        return "HUD unavailable"
    end
end

function output.canPresent()
    if active then return false, "subtitle busy" end
    local reason = blocked()
    return not reason, reason
end

function output.isPresenting()
    return active ~= nil and active.segmentAt ~= nil
end

local function notify(ticket, phase, reason)
    last = string.format("#%d %s", ticket.id, phase)
    if reason then last = last .. " (" .. reason .. ")" end
    report(phase, ticket.id, reason or "", ticket.display)
end

-- Account at every transition, including a direct cancellation between
-- timer ticks. A pause stops this clock without releasing the ticket.
local function account(ticket, now)
    local display = ticket.display
    if ticket.segmentAt then
        display.visibleMs = display.visibleMs + elapsed(now, ticket.segmentAt)
        ticket.segmentAt = now
        if not display.delivered and display.visibleMs >= policy.readMs then
            display.delivered = true
            if ticket.onDelivered then ticket.onDelivered(ticket.id) end
            notify(ticket, "delivered")
        end
    elseif ticket.pausedAt then
        display.pausedMs = ticket.previousPauseMs + elapsed(now, ticket.pausedAt)
    end
end

local function finish(phase, reason)
    local ticket = active
    if not ticket then return false end
    account(ticket, GetGameTimeMilliseconds())
    active = nil
    EVENT_MANAGER:UnregisterForUpdate(namespace)
    if window then window:SetHidden(true) end
    notify(ticket, phase, reason)
    if ticket.onFinish then ticket.onFinish(ticket.id, phase, reason, ticket.display) end
    return true
end

function output.cancel(reason)
    local phase = active and active.shownAt and "interrupted" or "cancelled"
    return finish(phase, reason or "manual")
end

local function update(ticket)
    if ticket ~= active then return end
    local now = GetGameTimeMilliseconds()
    account(ticket, now)
    if ticket.segmentAt and (window:IsHidden() or body:IsHidden()) then return output.cancel("hidden") end
    if ticket.shownAt and ticket.display.visibleMs >= ticket.durationMs then return finish("completed") end
    local reason = blocked(ticket.companionId, ticket)
    if ticket.pausedAt and ticket.display.pausedMs >= policy.pauseMs then
        return output.cancel("pause expired")
    end
    if reason == "inventory" or reason == "crafting" then
        if not ticket.pausedAt then
            window:SetHidden(true)
            ticket.pausedAt, ticket.segmentAt = now, nil
            ticket.previousPauseMs = ticket.display.pausedMs
            ticket.display.pauseReason = reason
            notify(ticket, "paused", reason)
        end
        return
    end
    if reason then return output.cancel(reason) end
    if ticket.segmentAt or elapsed(now, ticket.createdAt) < ticket.delayMs then return end

    local resuming = ticket.pausedAt ~= nil
    if ticket.isValid and not ticket.isValid(resuming) then return output.cancel("stale subject") end
    if not show(ticket) then return output.cancel("display unavailable") end
    ticket.segmentAt, ticket.pausedAt = GetGameTimeMilliseconds(), nil
    if resuming then return notify(ticket, "resumed") end
    ticket.shownAt = ticket.segmentAt
    shown = shown + 1
    if ticket.onVisible then ticket.onVisible(ticket.id) end
    notify(ticket, "visible")
end

function output.present(utterance)
    if active then return nil, "subtitle busy" end
    if type(utterance.text) ~= "string" or not utterance.text:find("%S") then
        return nil, "empty text"
    end
    local companionId = utterance.companionId or GetActiveCompanionDefId()
    local reason = blocked(companionId)
    if reason then return nil, reason end
    sequence = sequence + 1
    local ticket = {
        id = sequence, companionId = companionId, text = utterance.text,
        createdAt = GetGameTimeMilliseconds(), delayMs = utterance.delayMs or 0,
        durationMs = utterance.durationMs or 6000, isValid = utterance.isValid,
        subject = utterance.subject, intent = utterance.intent,
        display = {visibleMs=0, pausedMs=0, delivered=false},
        onVisible = utterance.onVisible, onDelivered = utterance.onDelivered, onFinish = utterance.onFinish,
    }
    active = ticket
    notify(ticket, "pending")
    EVENT_MANAGER:RegisterForUpdate(namespace, 100, function() update(ticket) end)
    return ticket.id
end

function output.status()
    return string.format("Output: %s - visible acknowledgments this session: %d", last, shown)
end

function output.initialize(onTransition)
    report = onTransition
    local function listen(code, callback)
        if code then EVENT_MANAGER:RegisterForEvent(namespace, code, callback) end
    end
    local function nativeSubtitle(text)
        if text and text ~= "" then
            nativeAt = GetGameTimeMilliseconds()
            output.cancel("game subtitle")
        end
    end
    listen(EVENT_SET_SUBTITLE, function(_, text) nativeSubtitle(text) end)
    listen(EVENT_SHOW_SUBTITLE, function(_, _, _, text) nativeSubtitle(text) end)
    listen(EVENT_PLAYER_DEACTIVATED, function() output.cancel("loading") end)
    listen(EVENT_PLAYER_DEAD, function() output.cancel("player dead") end)
    listen(EVENT_COMPANION_DEACTIVATED, function() output.cancel("companion dismissed") end)
    listen(EVENT_CHATTER_BEGIN, function() output.cancel("conversation") end)
    listen(EVENT_CONVERSATION_UPDATED, function() output.cancel("conversation") end)
    listen(EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if inCombat and not enteringCombat(active, GetGameTimeMilliseconds()) then
            output.cancel("in combat")
        end
    end)
end
