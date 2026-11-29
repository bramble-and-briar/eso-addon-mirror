-- Reticle target tracking, combat target lock, rescans and PvE/PvP layout selection.
--
-- Out of combat the window follows the reticle: look at something to see its
-- effects, look away and it fades after the hold time.
--
-- In combat (with "Lock Target in Combat" on) the first enemy you hit while it
-- is under your reticle becomes the locked target. Looking away no longer hides
-- it; the window only switches when you hit a different enemy under your
-- reticle. The lock ends when you leave combat or the locked target dies.
local BEV = BetterEffectViewer

local function formatName(name)
    return zo_strformat(SI_UNIT_NAME, name or "")
end

function BEV:ResolveReticleUnitTag()
    if DoesUnitExist("reticleover") then
        return "reticleover"
    end
    if DoesUnitExist("reticleoverplayer") then
        return "reticleoverplayer"
    end
    return nil
end

---------------------------------------------------------------------------
-- Combat lock
---------------------------------------------------------------------------

function BEV:IsTargetLocked()
    return self.lockedUnitId ~= nil
end

-- True when the unit under the reticle is confirmed to be the locked one. The
-- reticle's unit id is learned from its effect events or from hitting it; names
-- alone aren't trusted because trash packs often share them.
function BEV:ReticleIsLockedUnit(unitTag)
    if not unitTag or not self.lockedUnitId then
        return false
    end
    return self.reticleUnitId == self.lockedUnitId
end

-- The unit tag effects may be read from right now, or nil.
function BEV:GetScanUnitTag()
    local unitTag = self:ResolveReticleUnitTag()
    if self.lockedUnitId and not self:ReticleIsLockedUnit(unitTag) then
        return nil
    end
    return unitTag
end

-- Called for every direct hit the player lands.
function BEV:OnPlayerDealtDamage(targetUnitId, targetName)
    if not self.sv.combatLock or not targetUnitId or targetUnitId == 0 then
        return
    end

    -- Only react to hits on what you are actually looking at, so AoE and cleave
    -- hits on other enemies don't yank the window around.
    local unitTag = self:ResolveReticleUnitTag()
    if not unitTag or not IsUnitAttackable(unitTag) then
        return
    end
    if formatName(GetUnitName(unitTag)) ~= formatName(targetName) then
        return
    end
    if self.reticleUnitId and self.reticleUnitId ~= targetUnitId then
        return
    end

    if targetUnitId == self.lockedUnitId then
        -- Back on the locked target: now we know the reticle is it, so resync.
        if self.reticleUnitId ~= targetUnitId then
            self.reticleUnitId = targetUnitId
            self:RequestRescan(0)
        end
        return
    end

    self:LockTarget(targetUnitId, unitTag)
end

function BEV:LockTarget(unitId, unitTag)
    self.lockedUnitId = unitId
    self.lockedName = formatName(GetUnitName(unitTag))
    self.reticleUnitId = unitId
    self.hasTarget = true
    self.targetLostAt = nil
    self:SetLockedEffectListener(true)
    self:UpdateTargetHeader(unitTag)
    self:RescanTarget(GetFrameTimeSeconds(), true)
    self:Redraw()
end

-- Drops the lock and goes back to following the reticle.
function BEV:ReleaseLock()
    if not self.lockedUnitId then
        return
    end
    self.lockedUnitId = nil
    self.lockedName = nil
    self:SetLockedEffectListener(false)

    if self:ResolveReticleUnitTag() then
        self:OnReticleTargetChanged()
    elseif self.hasTarget then
        self.headerLocked = false
        self.headerLock:SetHidden(true)
        self.targetLostAt = GetFrameTimeSeconds()
        self:SetHeaderStale(true)
    end
end

function BEV:OnCombatStateChanged(inCombat)
    if not inCombat then
        self:ReleaseLock()
    end
end

function BEV:OnUnitDied(unitId)
    if unitId and unitId == self.lockedUnitId then
        self:ReleaseLock()
    end
end

---------------------------------------------------------------------------
-- Rescans
---------------------------------------------------------------------------

-- Schedules a rescan no later than `delay` seconds from now.
function BEV:RequestRescan(delay)
    local at = GetFrameTimeSeconds() + (delay or 0)
    if at < (self.nextRescanAt or math.huge) then
        self.nextRescanAt = at
    end
end

-- Reads every effect on the current target and drops anything no longer present.
-- While locked and looking elsewhere there is nothing to read, so the stored
-- effects are left alone and kept current by events and their own timers.
function BEV:RescanTarget(now, reset)
    now = now or GetFrameTimeSeconds()
    self.nextRescanAt = now + self:GetRescanInterval()

    if reset then
        self:ResetEffects()
    end

    local unitTag = self:GetScanUnitTag()
    if not unitTag then
        return
    end

    self.scanId = (self.scanId or 0) + 1
    local scanId = self.scanId
    local changed = reset == true

    for index = 1, GetNumBuffs(unitTag) do
        local name, startTime, endTime, _, stackCount, iconName, _, effectType, _, _, abilityId, _, castByPlayer =
            GetUnitBuffInfo(unitTag, index)

        if name and name ~= "" then
            if self:UpsertEffect(name, abilityId, iconName, effectType, startTime, endTime, stackCount, castByPlayer, now, scanId) then
                changed = true
            end
        end
    end

    for key, effect in pairs(self.effects) do
        if effect.scanId ~= scanId then
            self:RemoveEffect(key)
            changed = true
        end
    end

    if changed then
        self.needsRedraw = true
    end
end

---------------------------------------------------------------------------
-- Reticle
---------------------------------------------------------------------------

function BEV:OnReticleTargetChanged()
    local unitTag = self:ResolveReticleUnitTag()
    self.reticleUnitId = nil

    if self.lockedUnitId then
        -- Locked: ignore whatever else we look at; refresh when back on the target.
        if unitTag and self:ReticleIsLockedUnit(unitTag) then
            self:RequestRescan(0)
        end
        return
    end

    if unitTag then
        self.hasTarget = true
        self.targetLostAt = nil
        self:UpdateTargetHeader(unitTag)
        self:RescanTarget(GetFrameTimeSeconds(), true)
        self:Redraw()
    elseif self.hasTarget and not self.targetLostAt then
        -- Keep the last target on screen briefly so flicking the camera doesn't blank it.
        self.targetLostAt = GetFrameTimeSeconds()
        self:SetHeaderStale(true)
    end
end

function BEV:ClearTarget()
    self.hasTarget = false
    self.targetLostAt = nil
    self:ResetEffects()
    self:UpdateTargetHeader(nil)
    self:Redraw()
end

---------------------------------------------------------------------------
-- Layout selection
---------------------------------------------------------------------------

function BEV:IsPvPZone()
    if IsActiveWorldBattleground ~= nil and IsActiveWorldBattleground() then
        return true
    end
    return IsPlayerInAvAWorld ~= nil and IsPlayerInAvAWorld() == true
end

function BEV:GetActiveLayoutKey()
    return self:IsPvPZone() and "pvpLayout" or "pveLayout"
end

function BEV:ApplyCurrentLayout()
    self.activeLayoutKey = self:GetActiveLayoutKey()
    local layout = self.sv[self.activeLayoutKey]

    self.iconSize = layout.iconSize
    self.fontSize = layout.fontSize

    local cols = layout.maxCols
    if self.runtime.maxColsCap then
        cols = math.min(cols, self.runtime.maxColsCap)
    end
    self.maxCols = math.max(1, cols)

    self:RefreshAppearance()
end
