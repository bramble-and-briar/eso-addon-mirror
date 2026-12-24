local ME = AllinOne
local AB = ME.ActionBar
local Shared = AB.share

--------------------------------------------------
-- Updates
--------------------------------------------------
local function PreviewRemaining(duration, offset, now)
    if duration <= 0 then return 0 end
    local cycle = duration * 1000
    return cycle - ((now - Shared.previewStart + offset) % cycle)
end

local function UpdateCooldown(slot, nowMs)
    local remain, duration = GetSlotCooldownInfo(slot.slotIndex, slot.hotbar)
    if duration > Shared.GLOBAL_CD_MS and remain > 0 then
        local expire = nowMs + remain
        if not slot.cdExpire or math.abs(expire - slot.cdExpire) > 200 then
            slot.cdExpire = expire
            slot.cd:StartCooldown(remain, duration, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_UNTIL, false)
            slot.cd:SetHidden(false)
        end
    elseif slot.cdExpire then
        slot.cdExpire = nil
        slot.cd:ResetCooldown()
        slot.cd:SetHidden(true)
    end
end

local function UpdateSlot(slot, isFront, index, nowMs)
    if not slot.used then return end

    local slotIndex, hotbar = slot.slotIndex, slot.hotbar
    local remain, stacks
    if AB.preview then
        local durations = isFront and Shared.PREVIEW_FRONT or Shared.PREVIEW_BACK
        remain = PreviewRemaining(durations[index], index * 700, nowMs)
        stacks = isFront and Shared.PREVIEW_STACKS[index] or 0
    else
        remain = GetActionSlotEffectTimeRemaining(slotIndex, hotbar)
        stacks = GetActionSlotEffectStackCount(slotIndex, hotbar) or 0
        if stacks <= 0 then stacks = Shared.StackCount(slot.stackSkill) end
    end

    if remain > 0 then
        Shared.SetLabel(slot.timer, Shared.TimerText(remain))
        Shared.SetLabelColor(slot.timer, Shared.TimerColor(remain))
        slot.timer:SetHidden(false)
    elseif stacks > 0 then
        local color = Shared.STACK_COLOR
        Shared.SetLabel(slot.timer, Shared.NumberText(stacks))
        Shared.SetLabelColor(slot.timer, color[1], color[2], color[3])
        slot.timer:SetHidden(false)
    else
        slot.timer:SetHidden(true)
    end

    if stacks > 0 and remain > 0 then
        Shared.SetLabel(slot.stacks, Shared.NumberText(stacks))
        slot.stacks:SetHidden(false)
    else
        slot.stacks:SetHidden(true)
    end

    local glow = ActionSlotHasActivationHighlight(slotIndex, hotbar)
    if glow ~= slot.glow then
        slot.glow = glow
        Shared.ApplyEdge(slot)
    end

    if isFront then
        local unusable = ActionSlotHasCostFailure(slotIndex, hotbar) or ActionSlotHasNonCostStateFailure(slotIndex, hotbar)
        if unusable ~= slot.unusable then
            slot.unusable = unusable
            if unusable then
                slot.icon:SetColor(0.45, 0.45, 0.45, 1)
            else
                slot.icon:SetColor(1, 1, 1, 1)
            end
        end
        UpdateCooldown(slot, nowMs)
    end
end

local function PulseEase(progress)
    return math.sin(progress * math.pi / 2)
end

local function PulseDuration()
    local speed = Shared.SV().actionBarPulseSpeed or 5
    return zo_floor(1000 / (speed * 2))
end

local function EnsureGlow(round)
    if round.glow then return end
    local name = round:GetName()
    round.glowOuter = Shared.NewTexture(name .. "GlowOuter", round, Shared.TEX_DISC, 0)
    round.glow = Shared.NewTexture(name .. "Glow", round, Shared.TEX_DISC, 0)
    round.glowOuter:SetAnchor(CENTER, round, CENTER, 0, 0)
    round.glow:SetAnchor(CENTER, round, CENTER, 0, 0)
    round.glow:SetHidden(true)
    round.glowOuter:SetHidden(true)
    Shared.SizeGlow(round, round:GetWidth())
end

function Shared.SetPulse(round, on)
    on = on == true
    local state = Shared.pulses[round]
    if not state then
        state = { on = false }
        Shared.pulses[round] = state
    end
    if state.on == on then return end
    state.on = on
    if on then
        if not state.timeline then
            EnsureGlow(round)
            state.timeline = ANIMATION_MANAGER:CreateTimeline()
            state.fades = {}
            local targets = { round.fill, round.glow, round.glowOuter }
            for i = 1, #targets do
                local fade = state.timeline:InsertAnimation(ANIMATION_ALPHA, targets[i], 0)
                fade:SetAlphaValues(Shared.PULSE_LOW, 1)
                fade:SetEasingFunction(PulseEase)
                state.fades[i] = fade
            end
            state.timeline:SetPlaybackType(ANIMATION_PLAYBACK_PING_PONG, LOOP_INDEFINITELY)
        end
        local duration = PulseDuration()
        for i = 1, #state.fades do
            state.fades[i]:SetDuration(duration)
        end
        state.timeline:PlayFromStart()
    else
        if state.timeline then state.timeline:Stop() end
        round.fill:SetAlpha(1)
        if round.glow then
            round.glow:SetAlpha(1)
            round.glowOuter:SetAlpha(1)
        end
    end
end

function Shared.IsPulsing(round)
    local state = Shared.pulses[round]
    return state ~= nil and state.on
end

function Shared.ReadyOn(choice)
    return Shared.SV()[Shared.READY_KEYS[choice]] == true
end

function Shared.ReadyFor(kind)
    return Shared.SV()[Shared.READY_ON_KEYS[kind]] == true
end

function Shared.AnyReady()
    return Shared.ReadyOn("Pulsate") or Shared.ReadyOn("Glow") or Shared.ReadyOn("Color")
end

local function CanPulse()
    if not Shared.AnyReady() then return false end
    return Shared.inCombat or AB.preview
end

local function SetFillTexture(ring, rainbow)
    local texture = rainbow and Shared.TEX_RING_RAINBOW or Shared.TEX_RING
    if ring.fillTexture ~= texture then
        ring.fillTexture = texture
        ring.fill:SetTexture(texture)
    end
end

local function ShowGlow(round, on)
    if on then EnsureGlow(round) end
    if not round.glow then return end
    local texture = Shared.glowRainbow and Shared.TEX_DISC_RAINBOW or Shared.TEX_DISC
    if round.glowTexture ~= texture then
        round.glowTexture = texture
        round.glow:SetTexture(texture)
        round.glowOuter:SetTexture(texture)
    end
    round.glow:SetColor(Shared.glowR, Shared.glowG, Shared.glowB, Shared.GLOW_INNER_A)
    round.glowOuter:SetColor(Shared.glowR, Shared.glowG, Shared.glowB, Shared.GLOW_OUTER_A)
    round.glow:SetHidden(not on)
    round.glowOuter:SetHidden(not on)
end

function Shared.SetReady(round, on)
    on = on == true
    local pulsate = on and Shared.ReadyOn("Pulsate")
    local glow    = on and Shared.ReadyOn("Glow")
    local tint    = on and Shared.ReadyOn("Color")
    local key = (pulsate and "P" or "") .. (glow and "G" or "") .. (tint and "C" or "")
    round.readyOn = on
    if round.readyKey == key then return end
    round.readyKey = key
    round.readyTint = tint
    Shared.SetPulse(round, pulsate)
    ShowGlow(round, glow)
    SetFillTexture(round, tint and Shared.readyRainbow)
    if tint then
        round.fill:SetFillColor(Shared.readyR, Shared.readyG, Shared.readyB, 1)
    else
        round.fill:SetFillColor(Shared.ringR, Shared.ringG, Shared.ringB, 1)
    end
end

function Shared.SetRingFill(ring, pct, r, g, b)
    SetFillTexture(ring, ring.readyTint and Shared.readyRainbow)
    if ring.readyTint then
        r, g, b = Shared.readyR, Shared.readyG, Shared.readyB
    end
    pct = zo_floor(pct * 200 + 0.5) / 200
    if ring.pct ~= pct then
        ring.pct = pct
        ring.fill:StartFixedCooldown(pct, CD_TYPE_RADIAL, CD_TIME_TYPE_TIME_REMAINING, false)
    end
    ring.fill:SetFillColor(r, g, b, 1)
end

function AB:UpdatePotion(nowMs)
    local ring = self.potion
    if not ring.used then
        Shared.SetRingFill(ring, 0, Shared.ringR, Shared.ringG, Shared.ringB)
        Shared.SetReady(ring, false)
        ring.value:SetHidden(true)
        ring.sub:SetHidden(true)
        return
    end

    local remain, duration
    if self.preview then
        local cycle = (nowMs - Shared.previewStart) % 45000
        duration = 30000
        remain = cycle < duration and (duration - cycle) or 0
    else
        remain, duration = GetSlotCooldownInfo(ring.slotIndex, Shared.QUICKSLOT_BAR)
    end

    local count = GetSlotItemCount(ring.slotIndex, Shared.QUICKSLOT_BAR)
    if count then
        Shared.SetLabel(ring.sub, Shared.NumberText(count))
        ring.sub:SetHidden(false)
    else
        ring.sub:SetHidden(true)
    end

    local onCooldown = duration > Shared.POTION_CD_MS and remain > 0
    Shared.SetReady(ring, not onCooldown and count ~= nil and count > 0 and CanPulse() and Shared.ReadyFor("Potion"))

    if onCooldown then
        Shared.SetRingFill(ring, 1 - remain / duration, Shared.ringR, Shared.ringG, Shared.ringB)
        if remain >= 60000 then
            Shared.SetLabel(ring.value, Shared.TimerText(remain))
        else
            Shared.SetLabel(ring.value, Shared.NumberText(zo_ceil(remain / 1000)))
        end
        ring.value:SetHidden(false)
        ring.icon:SetDesaturation(1)
        ring.icon:SetColor(0.35, 0.35, 0.35, 1)
    else
        Shared.SetRingFill(ring, 1, Shared.ringR, Shared.ringG, Shared.ringB)
        ring.value:SetHidden(true)
        ring.icon:SetDesaturation(0)
        if count and count <= 0 then
            ring.icon:SetColor(0.45, 0.45, 0.45, 1)
        else
            ring.icon:SetColor(1, 1, 1, 1)
        end
    end
end

local function UltimatePercent(current, cost)
    if cost and cost > 0 then return math.min(current / cost, 1) end
    return 1
end

local function SetUltimateFill(round, pct, isBack)
    local shade
    if pct >= 1 then
        Shared.SetRingFill(round, 1, Shared.ringR, Shared.ringG, Shared.ringB)
        shade = isBack and 0.7 or 1
    else
        Shared.SetRingFill(round, pct, Shared.ringR, Shared.ringG, Shared.ringB)
        shade = isBack and 0.45 or 0.3
    end
    round.icon:SetColor(shade, shade, shade, 1)
    Shared.SetReady(round, pct >= 1 and CanPulse() and Shared.ReadyFor("Ultimate"))
end

function AB:UpdateUltimate(nowMs)
    local ring = self.ultimate
    ring.sub:SetHidden(true)

    local current, cost, backCost
    if self.preview then
        cost, backCost = 150, 100
        local cycle = (nowMs - Shared.previewStart) % 12000
        current = zo_floor(math.min(cycle / 9000, 1) * cost)
    else
        current = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0
        cost = GetSlotAbilityCost(Shared.ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, Shared.activeBar) or 0
        if ring.mini.used then
            backCost = GetSlotAbilityCost(Shared.ULT_SLOT, COMBAT_MECHANIC_FLAGS_ULTIMATE, Shared.backBar) or 0
        end
    end

    local showPercent = Shared.SV().actionBarUltNumber == "Percent"
    if ring.mini.used then
        SetUltimateFill(ring.mini, UltimatePercent(current, backCost), true)
        if showPercent then
            local over = (backCost and backCost > 0) and (current / backCost) or 1
            Shared.SetLabel(ring.mini.value, Shared.PercentText(zo_floor(over * 100)))
        end
        ring.mini.value:SetHidden(not showPercent)
    else
        Shared.SetReady(ring.mini, false)
        ring.mini.value:SetHidden(true)
    end

    if not ring.used then
        Shared.SetRingFill(ring, 0, Shared.ringR, Shared.ringG, Shared.ringB)
        Shared.SetReady(ring, false)
        ring.value:SetHidden(true)
        return
    end

    local pct = UltimatePercent(current, cost)
    SetUltimateFill(ring, pct)

    if showPercent then
        local over = pct
        if cost and cost > 0 then over = current / cost end
        Shared.SetLabel(ring.value, Shared.PercentText(zo_floor(over * 100)))
    else
        Shared.SetLabel(ring.value, Shared.NumberText(current))
    end
    ring.value:SetHidden(false)
end

function AB:Update()
    local nowMs = GetFrameTimeMilliseconds()
    for i = 1, Shared.SLOT_COUNT do
        UpdateSlot(Shared.front[i], true, i, nowMs)
        if Shared.backBar then UpdateSlot(Shared.back[i], false, i, nowMs) end
    end
    self:UpdatePotion(nowMs)
    self:UpdateUltimate(nowMs)
    self:UpdateFood()
end
