HuntsmanBashGuard = {}
local HBG = HuntsmanBashGuard

HBG.name = "HuntsmanBashGuard"
HBG.version = "1.7.1"

local LAYER = "HuntsmanBashGuardLayer"  -- defined in Bindings.xml
local SET_ID = 845                      -- Huntsman's Warmask
local MARK_ID = 252048                  -- Mark of Hircine, the debuff on the enemy
local PROC_ID = 252050                  -- Warmask effect on the player, even when the marked enemy has no tag
local GOLIATH_ID = 118664               -- Pummeling Goliath, the buff on the player
local GOLIATH_BASH_ID = 118720          -- its bash, which hits every enemy in front of the player
local IMPACT_GROUP_MS = 100
local TARGET = "reticleover"

local WARNING_MS = 1500
local WARNING_THROTTLE_MS = 250  -- one press can reach both the bash and the attack handler
local MARK_WINDOW_MS = 1000      -- a mark this soon after a bash came from that bash
local MARK_COOLDOWN_MS = 9500     -- really 10 seconds; guard again a little early to cover lag
local HIDE_TIMER = HBG.name .. "Hide"

-- A reticle sweep is weaker evidence than the first damage event of a cone.
local cone = {}
local SAME_BASH_MS = 500
local STEADY_AIM_MS = 350
local GOLIATH_TIMER = HBG.name .. "GoliathHint"

local HIT_RESULTS = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED] = true,
}

local BOSS_TAGS = {}
for i = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
    BOSS_TAGS[#BOSS_TAGS + 1] = "boss" .. i
end

-- Instanced content without a normal/veteran difficulty (zone ids from LibCombatAlerts).
local INSTANCES_WITHOUT_DIFFICULTY = {
    [1562] = true,  -- Gossamer Crypt
    [1563] = true,  -- Mournful Catacomb
    [1564] = true,  -- Timeless Wallow
    [1565] = true,  -- Opulent Ordeal
}

HBG.defaults = {
    enabled = true,
    onlyInstances = false,   -- only guard in trials, dungeons and arenas
    bossBarOnly = false,     -- while a boss bar is up, ignore health and only accept enemies that have one
    bossHealthM = 10,        -- enemies with at least this many million max health count as a boss; 0 = off
    blockLowHealth = false,
    healthCutoff = 10,       -- remaining health percent, exclusive
    spareLargestBoss = false,
    onlyBossFights = false,  -- leave bash alone while no boss is present
    mainBossOnly = false,    -- with several bosses, only allow the one(s) with the most health
    blockNoTarget = true,    -- block in combat when no enemy is under the reticle
    guardGoliath = true,     -- check recent cone hits and allow time to settle aim
    goliathSensitivity = 90,
    guardAttackKey = false,  -- attack pressed while holding block is also a bash
    showWarning = true,
    playSound = true,
    chatLog = false,
    reportMarks = true,      -- tell the player when the mark lands on something that is not the boss
    offsetX = 0,
    offsetY = -180,
    allowed = {},            -- [enemy name] = true
}

local sv
local bypass = false
local unlocked = false
local layerWarned = false
local ateBash, ateAttack = false, false
local lastWarningTime = 0
local lastPassTime, lastPassName, lastPassReason = -MARK_WINDOW_MS, "", nil
local lastMarkTime, lastMarkUnit = 0, nil
local markReadyTime = 0
local inGoliath = false
local lastGoliathHitTime = -SAME_BASH_MS
local firstHit, aimedAdd, recentAdd
local impact, splash
local batches = {}
local aimSince
local seenHealth = {}   -- [enemy name] = max health, for enemies without a unit tag
local stats = { blocked = 0, markBoss = 0, markOther = 0 }
local window, label

ZO_CreateStringId("SI_BINDING_NAME_HBG_BYPASS", "Hold: allow any bash")
ZO_CreateStringId("SI_BINDING_NAME_HBG_TOGGLE", "Toggle Huntsman Bash Guard")
ZO_CreateStringId("SI_BINDING_NAME_HBG_ALLOW_TARGET", "Always allow / block this enemy")

local function Chat(text)
    CHAT_ROUTER:AddSystemMessage("|cE0A040[Bash Guard]|r " .. text)
end

---------------------------------------------------------------------------------------------------
-- Target check
---------------------------------------------------------------------------------------------------

local function GetName(tag)
    return zo_strformat("<<1>>", GetUnitName(tag))
end

local function GetMaxHealth(tag)
    local _, maxHealth = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    return maxHealth or 0
end

local function Describe(tag)
    return string.format("%s (%.1fM)", GetName(tag), GetMaxHealth(tag) / 1000000)
end

local function IsLivingBoss(bossTag)
    return DoesUnitExist(bossTag) and not IsUnitDead(bossTag)
end

local function IsBossPresent()
    for _, bossTag in ipairs(BOSS_TAGS) do
        if IsLivingBoss(bossTag) then return true end
    end
    return false
end

-- Some hard mode adds have more health than most bosses, hence the option to ignore health.
local function HasBossHealth(maxHealth)
    return sv.bossHealthM > 0 and maxHealth >= sv.bossHealthM * 1000000
        and not (sv.bossBarOnly and IsBossPresent())
end

-- Check live health only for eligible NPCs. Never cache a percentage by enemy name.
local function CheckHealth(tag, largest)
    if not sv.blockLowHealth or (largest and sv.spareLargestBoss) then return true end
    local current, maximum = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
    if current and maximum and maximum > 0 and current * 100 < maximum * sv.healthCutoff then
        return false, "BELOW " .. sv.healthCutoff .. "% HP"
    end
    return true
end

-- Post-hit reports classify the target, not its health after the bash dealt damage.
local function IsGoodTarget(tag, reporting)
    local isBoss, highest = false, 0
    local compareBosses = sv.mainBossOnly or (not reporting and sv.blockLowHealth and sv.spareLargestBoss)
    for _, bossTag in ipairs(BOSS_TAGS) do
        if IsLivingBoss(bossTag) then
            if not isBoss and AreUnitsEqual(tag, bossTag) then
                if not compareBosses then
                    if reporting then return true end
                    return CheckHealth(tag, false)
                end
                isBoss = true
            end
            if compareBosses then highest = zo_max(highest, GetMaxHealth(bossTag)) end
        end
    end

    if isBoss then
        -- Twin bosses have (nearly) equal health, so both count as the main boss.
        local maximum = GetMaxHealth(tag)
        if sv.mainBossOnly and maximum < highest * 0.9 then return false, "NOT THE MAIN BOSS" end
        if reporting then return true end
        return CheckHealth(tag, maximum == highest)
    end

    if IsUnitPlayer(tag) then
        return IsUnitAttackable(tag), "NOT THE BOSS"  -- attackable players are duel opponents
    end
    if sv.allowed[GetName(tag)] or HasBossHealth(GetMaxHealth(tag)) then
        if reporting then return true end
        return CheckHealth(tag, false)
    end
    return false, "NOT THE BOSS"
end

-- The same for an enemy that is only known by name, because most events carry no unit tag.
local function IsGoodName(name, reporting)
    for _, bossTag in ipairs(BOSS_TAGS) do
        if DoesUnitExist(bossTag) and GetName(bossTag) == name then
            return IsUnitDead(bossTag) or (IsGoodTarget(bossTag, reporting))
        end
    end
    if DoesUnitExist(TARGET) and GetName(TARGET) == name then return (IsGoodTarget(TARGET, reporting)) end
    return sv.allowed[name] == true or HasBossHealth(seenHealth[name] or 0)
end

---------------------------------------------------------------------------------------------------
-- Cone risk. ESO does not expose the next hit list. A previous first hit is useful only while
-- the player is still in roughly the same place and facing the same way.
---------------------------------------------------------------------------------------------------

local function Snapshot(name, now, id, lateralOnly)
    local zone, x, _, z = GetUnitRawWorldPosition("player")
    local sample = { name = name, time = now, id = id, zone = zone, x = x, z = z, heading = GetPlayerCameraHeading() }
    if cone.strict or lateralOnly then
        sample.lateralOnly = true
        -- Keep the original horizontal direction. Closing the gap can leave both enemies in the cone.
        local fx, _, fz = GetCameraForward(SPACE_WORLD)
        local length = math.sqrt(fx * fx + fz * fz)
        if length > 0.01 then sample.fx, sample.fz = fx / length, fz / length end
    end
    return sample
end

local function SameCone(sample)
    local zone, x, _, z = GetUnitRawWorldPosition("player")
    if zone ~= sample.zone or math.cos(GetPlayerCameraHeading() - sample.heading) <= cone.turnCos then return false end
    local dx, dz = x - sample.x, z - sample.z
    if sample.lateralOnly then
        if not sample.fx then return true end -- looking straight down: rely on turn or timeout
        local lateral = dx * sample.fz - dz * sample.fx
        return lateral * lateral < cone.moveSquared
    end
    return dx * dx + dz * dz < cone.moveSquared
end

local function TrackingCone()
    return inGoliath and sv.guardGoliath and cone.level > 0 and IsActionLayerActiveByName(LAYER)
end

local function OnReticleChanged()
    aimSince = nil
    if not TrackingCone() then return end
    local now = GetGameTimeMilliseconds()
    if aimedAdd and (aimedAdd.denied or now - aimedAdd.time >= cone.glanceMs) then
        recentAdd = Snapshot(aimedAdd.name, now)
    end
    aimedAdd = nil
    if not DoesUnitExist(TARGET) or IsUnitDead(TARGET) or IsUnitPlayer(TARGET) then return end
    local name = GetName(TARGET)
    seenHealth[name] = GetMaxHealth(TARGET)
    if IsUnitAttackable(TARGET) and not IsGoodTarget(TARGET) then
        aimedAdd = { name = name, time = now }
    else
        aimSince = now
    end
end

local SyncListeners
local function ResetTracking(keepOpener)
    if not keepOpener then impact, batches = nil, {} end
    splash = nil
    firstHit, aimedAdd, recentAdd = nil, nil, nil
    lastGoliathHitTime = -SAME_BASH_MS
    SyncListeners()
    OnReticleChanged()
end

function HBG.ResetGoliath()
    ResetTracking(false)
end

-- Compute thresholds once when loaded or adjusted. Keep the ordinary target rules independent.
function HBG.SetSensitivity(value)
    local level = math.max(0, math.min(100, math.floor((tonumber(value) or HBG.defaults.goliathSensitivity) + 0.5)))
    sv.goliathSensitivity = level
    cone.level = level
    cone.strict = level == 100
    cone.glanceMs = 300 - 3 * level
    cone.memoryMs = 44 * level
    cone.settleMs = cone.strict and cone.memoryMs or 7 * level
    cone.moveSquared = (2 * level) ^ 2
    cone.turnCos = math.cos(math.rad(0.6 * level))
    HBG.ResetGoliath()
end

function HBG.SensitivityText()
    if not sv.guardGoliath or cone.level == 0 then
        return "Extra Goliath checks are off. Your usual bash rules still apply."
    end
    if cone.strict then
        return "Hold aim for 0.35s before a mark. A glimpse of an add, a Goliath hit on one or a mixed direct hit can trigger a warning. Sidestep 2m, turn 60 degrees or wait 4.4s. Unseen adds can still get the mark."
    end
    if cone.level >= 90 then
        return string.format("Before the first Goliath bash, a direct attack hitting both a valid target and a possible add can trigger a warning. Sidestep %.1fm, turn %d degrees or wait %.2fs.", cone.level / 50, math.floor(cone.level * 0.6 + 0.5), cone.memoryMs / 1000)
    end
    return string.format("After switching off an add, steady your aim for %.2fs. If an add was hit first, move %.1fm, turn %d degrees or wait up to %.2fs.",
        cone.settleMs / 1000, math.sqrt(cone.moveSquared) / 100, math.floor(cone.level * 0.6 + 0.5), cone.memoryMs / 1000)
end

local function SetInGoliath(value)
    inGoliath = value
    ResetTracking(value)
end

-- Collect only the player's direct hits. Group by ability so interleaved skills
-- cannot create a false pair. Keep pre-transform evidence for the opener.
local function OnDirectHit(_, result, _, _, _, _, _, _, targetName, _, _, _, _, _, _, targetId, abilityId)
    if not HIT_RESULTS[result] or not abilityId or abilityId == 0 or abilityId == GOLIATH_BASH_ID then return end
    if not targetName or targetName == "" then return end
    local now = GetGameTimeMilliseconds()
    local batch = batches[abilityId]
    if not batch or now - batch.time > IMPACT_GROUP_MS then
        batch = batch or {}
        batch.time, batch.first, batch.id = now, targetName, targetId
        batch.adds, batch.good, batch.matched = nil, nil, nil
        batches[abilityId] = batch
        return
    end
    local key = targetId and targetId ~= 0 and targetId or targetName
    if not batch.adds then
        local firstKey = batch.id and batch.id ~= 0 and batch.id or batch.first
        if firstKey == key then return end
        batch.adds = {}
        local first = zo_strformat("<<1>>", batch.first)
        if IsGoodName(first) then batch.good = true else batch.adds[firstKey] = first end
    end
    local name = zo_strformat("<<1>>", targetName)
    if IsGoodName(name) then batch.good = true else batch.adds[key] = name end
    if batch.good and next(batch.adds) and not batch.matched then
        batch.matched = true
        impact = Snapshot(name, now, nil, true)
        impact.adds = batch.adds
    end
end

-- The first hit usually gets the mark. At 100 keep other possible adds from
-- that same bash too, keyed by unit ID so one death cannot clear a whole pack.
local function RecordConeHit(result, targetName, targetId)
    if not TrackingCone() or not HIT_RESULTS[result] then return end
    local now = GetGameTimeMilliseconds()
    if now - lastGoliathHitTime < SAME_BASH_MS then
        if cone.strict and splash then
            local name = zo_strformat("<<1>>", targetName or "")
            if name ~= "" and not IsGoodName(name) then
                splash.adds = splash.adds or {}
                splash.adds[targetId and targetId ~= 0 and targetId or name] = name
                return true
            end
        end
        return false
    end
    local opener = lastGoliathHitTime == -SAME_BASH_MS
    lastGoliathHitTime = now
    if opener and not cone.strict and cone.level >= 90 then SyncListeners() end
    impact = nil
    recentAdd = nil
    local name = zo_strformat("<<1>>", targetName or "")
    firstHit = nil
    if name ~= "" then firstHit = Snapshot(name, now, targetId) end
    splash = nil
    if cone.strict then
        splash = firstHit or Snapshot("", now)
    end
    return true
end

local function OnEnemyDied(_, _, _, _, _, _, _, _, targetName, _, _, _, _, _, _, targetId)
    if impact or (splash and splash.adds) then
        local key = targetId and targetId ~= 0 and targetId or zo_strformat("<<1>>", targetName or "")
        if impact then impact.adds[key] = nil end
        if splash and splash.adds then splash.adds[key] = nil end
    end
    if recentAdd or aimedAdd then
        local name = zo_strformat("<<1>>", targetName or "")
        if recentAdd and recentAdd.name == name then recentAdd = nil end
        if aimedAdd and aimedAdd.name == name then aimedAdd = nil end
    end
    if not firstHit then return end
    if firstHit.id and firstHit.id ~= 0 and targetId and targetId ~= 0 then
        if firstHit.id == targetId then firstHit = nil end
    elseif firstHit.name == zo_strformat("<<1>>", targetName or "") then
        firstHit = nil
    end
end

local function Risk(now)
    if impact and (now - impact.time >= cone.memoryMs or not SameCone(impact)) then impact = nil end
    if impact then
        for _, name in pairs(impact.adds) do
            if not IsGoodName(name) then
                impact.name = name
                return impact, impact.time + cone.memoryMs - now
            end
        end
    end
    if firstHit and (now - firstHit.time >= cone.memoryMs or not SameCone(firstHit)) then firstHit = nil end
    if firstHit and not IsGoodName(firstHit.name) then
        return firstHit, firstHit.time + cone.memoryMs - now
    end
    if splash and splash ~= firstHit and (now - splash.time >= cone.memoryMs or not SameCone(splash)) then splash = nil end
    if splash and splash.adds then
        for _, name in pairs(splash.adds) do
            if not IsGoodName(name) then
                return { name = name }, splash.time + cone.memoryMs - now
            end
        end
    end
    if recentAdd and (now - recentAdd.time >= cone.settleMs or not SameCone(recentAdd)) then recentAdd = nil end
    -- A fresh sighting at maximum sensitivity supersedes a previous boss-first bash.
    if recentAdd and (cone.strict or not firstHit) and not sv.allowed[recentAdd.name] then
        return recentAdd, recentAdd.time + cone.settleMs - now
    end
end

local function OnGoliathChanged(_, changeType)
    local active = changeType ~= EFFECT_RESULT_FADED
    if active ~= inGoliath then SetInGoliath(active) end
end

-- Effect timestamps use frame time. Convert the remaining cooldown to the input clock.
local function TrackCooldown(beginTime)
    local age = beginTime and beginTime > 0 and math.max(0, (GetFrameTimeSeconds() - beginTime) * 1000) or 0
    if age < MARK_COOLDOWN_MS then
        markReadyTime = math.max(markReadyTime, GetGameTimeMilliseconds() + MARK_COOLDOWN_MS - age)
    end
end

local function OnPlayerProc(_, changeType, _, _, _, beginTime)
    if changeType == EFFECT_RESULT_GAINED then TrackCooldown(beginTime) end
end

local function RestoreEffects()
    local active = false
    for i = 1, GetNumBuffs("player") do
        local _, start, _, _, _, _, _, _, _, _, abilityId = GetUnitBuffInfo("player", i)
        if abilityId == GOLIATH_ID then active = true end
        if abilityId == PROC_ID then TrackCooldown(start) end
    end
    inGoliath = active
    HBG.ResetGoliath()
end

local function CheckCone(hasTarget)
    if not TrackingCone() then return true end
    local now = GetGameTimeMilliseconds()
    local risk, ms = Risk(now)
    if risk and risk == impact then
        return false, string.format("MIXED HIT - sidestep or turn (%.1fs)", math.ceil(ms / 100) / 10)
    end
    if risk and cone.strict then
        return false, string.format("ADD RISK - sidestep or turn (%.1fs)", math.ceil(ms / 100) / 10)
    end
    if risk and risk == firstHit then
        return false, string.format("ADD HIT FIRST - step or turn (%.1fs)", math.ceil(ms / 100) / 10)
    end
    if risk then return false, "HOLD AIM ON THE BOSS" end
    if not hasTarget then return true end
    -- A clean reticle is not a list of enemies in the cone. Allow time to
    -- notice a fresh spawn, even on the first bash with no damage history.
    if not aimSince then aimSince = now end
    if cone.strict and now - aimSince < STEADY_AIM_MS then
        return false, "HOLD AIM ON THE BOSS"
    end
    return true
end

---------------------------------------------------------------------------------------------------
-- The decision
---------------------------------------------------------------------------------------------------

-- After a mark lands, no other mark can be placed for a while, so any bash is harmless.
local function IsMarkReady()
    return GetGameTimeMilliseconds() >= markReadyTime
end

-- Returns true when a bash is fine right now, otherwise false and the text to show.
local function CheckTarget(pressed)
    if not IsMarkReady() then return true end
    if sv.onlyBossFights and not IsBossPresent() then return true end

    if DoesUnitExist(TARGET) and not IsUnitDead(TARGET) then
        local good, reason = IsGoodTarget(TARGET)
        if good then
            if inGoliath and (IsUnitPlayer(TARGET) or sv.allowed[GetName(TARGET)]) then return true end
            return CheckCone(true)
        end
        if IsUnitAttackable(TARGET) then
            if pressed and aimedAdd then aimedAdd.denied = true end
            return false, reason .. " - " .. Describe(TARGET)
        end
    end

    if sv.blockNoTarget and (IsUnitInCombat("player") or (cone.strict and TrackingCone())) then
        return false, "NO TARGET - aim at the boss"
    end
    return CheckCone()
end

---------------------------------------------------------------------------------------------------
-- Warning
---------------------------------------------------------------------------------------------------

local function ApplyPosition()
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, sv.offsetX, sv.offsetY)
end

local function CreateWarning()
    window = WINDOW_MANAGER:CreateTopLevelWindow("HuntsmanBashGuardWarning")
    window:SetDimensions(800, 50)
    window:SetClampedToScreen(true)
    window:SetDrawTier(DT_HIGH)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", function()
        local x, y = window:GetCenter()
        local rootX, rootY = GuiRoot:GetCenter()
        sv.offsetX, sv.offsetY = x - rootX, y - rootY
        ApplyPosition()
    end)

    label = WINDOW_MANAGER:CreateControl("HuntsmanBashGuardWarningLabel", window, CT_LABEL)
    label:SetAnchorFill(window)
    label:SetFont("$(BOLD_FONT)|34|soft-shadow-thick")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1, 0.25, 0.2, 1)
    ApplyPosition()
end

local hintVisible = false
local function HideWarning()
    hintVisible = false
    EVENT_MANAGER:UnregisterForUpdate(HIDE_TIMER)
    EVENT_MANAGER:UnregisterForUpdate(GOLIATH_TIMER)
    window:SetHidden(not unlocked)
end

-- Give the player a chance to reposition before the next mark. This hint is silent
-- and never consumes input. A new first hit replaces the previous evidence.
local function RefreshHint()
    if not TrackingCone() or bypass or IsReticleHidden() or unlocked or not sv.showWarning
        or (sv.onlyBossFights and not IsBossPresent()) or IsMarkReady()
        or not Risk(GetGameTimeMilliseconds()) then
        if hintVisible then HideWarning() end
        return
    end
    if hintVisible then return end
    hintVisible = true
    EVENT_MANAGER:UnregisterForUpdate(HIDE_TIMER)
    EVENT_MANAGER:UnregisterForUpdate(GOLIATH_TIMER)
    EVENT_MANAGER:RegisterForUpdate(GOLIATH_TIMER, 100, RefreshHint)
    label:SetText("|cFFD078NEXT MARK - step or turn|r")
    window:SetHidden(false)
end

local function OnGoliathHit(_, result, _, _, _, _, _, _, targetName, _, _, _, _, _, _, targetId)
    if not RecordConeHit(result, targetName, targetId) then return end
    local remaining = markReadyTime - GetGameTimeMilliseconds()
    if not hintVisible and remaining > 0 and remaining <= 1400 and remaining < cone.memoryMs and sv.showWarning then
        RefreshHint()
    end
end

-- Refresh a blocked press only while its warning is visible. Never queue or repeat a bash.
local function RefreshWarning()
    if not TrackingCone() or bypass or IsReticleHidden() or unlocked then return HideWarning() end
    local allowed, text = CheckTarget()
    if allowed then return HideWarning() end
    label:SetText(text)
end

local function ShowWarning(text, live)
    if sv.showWarning and not unlocked then
        hintVisible = false
        label:SetText(text)
        window:SetHidden(false)
        EVENT_MANAGER:UnregisterForUpdate(HIDE_TIMER)
        EVENT_MANAGER:UnregisterForUpdate(GOLIATH_TIMER)
        if live then EVENT_MANAGER:RegisterForUpdate(GOLIATH_TIMER, 80, RefreshWarning) end
        EVENT_MANAGER:RegisterForUpdate(HIDE_TIMER, live and math.max(WARNING_MS, cone.memoryMs) or WARNING_MS, HideWarning)
    end
    if sv.playSound then PlaySound(SOUNDS.GENERAL_ALERT_ERROR) end
    if sv.chatLog then Chat(text) end
end

function HBG.IsUnlocked()
    return unlocked
end

function HBG.SetUnlocked(value)
    HideWarning()
    unlocked = value
    window:SetMouseEnabled(value)
    window:SetMovable(value)
    window:SetHidden(not value)
    if value then label:SetText("NOT THE BOSS - drag me") end
end

---------------------------------------------------------------------------------------------------
-- Key handlers, called from Bindings.xml while the key layer is on.
-- true = swallow the key, false = pass it to the game.
---------------------------------------------------------------------------------------------------

local function RecordPass(reason)
    lastPassTime = GetGameTimeMilliseconds()
    lastPassName = DoesUnitExist(TARGET) and GetName(TARGET) or "nothing"
    lastPassReason = reason
    if not reason and inGoliath then
        if bypass then lastPassReason = "bypass held"
        elseif not IsMarkReady() then lastPassReason = "estimated cooldown"
        elseif not TrackingCone() then lastPassReason = "cone guard off"
        elseif sv.onlyBossFights and not IsBossPresent() then lastPassReason = "outside boss fight"
        elseif sv.allowed[lastPassName] then lastPassReason = "always allowed"
        elseif aimSince then
            lastPassReason = string.format("aim %.2fs, cone unverified", (lastPassTime - aimSince) / 1000)
        else lastPassReason = "cone unverified" end
    end
end

local function TryBlock()
    local allowed, text = true, nil
    if not (bypass or IsReticleHidden() or IsUnitDead("player")) then
        allowed, text = CheckTarget(true)
    end
    if allowed then
        RecordPass()
        return false
    end

    local now = GetGameTimeMilliseconds()
    if now - lastWarningTime >= WARNING_THROTTLE_MS then
        lastWarningTime = now
        stats.blocked = stats.blocked + 1
        ShowWarning(text, TrackingCone())
    end
    return true
end

function HBG.OnBashKeyDown()
    ateBash = TryBlock()
    return ateBash
end

function HBG.OnBashKeyUp()
    local ate = ateBash
    ateBash = false
    return ate
end

-- Plain light and heavy attacks always pass: only an attack pressed during block is a bash.
function HBG.OnAttackKeyDown()
    if IsBlockActive() then
        if sv.guardAttackKey then
            ateAttack = TryBlock()
            return ateAttack
        else
            RecordPass("block + attack guard off")
        end
    end
    ateAttack = false
    return false
end

function HBG.OnAttackKeyUp()
    local ate = ateAttack
    ateAttack = false
    return ate
end

function HBG.SetBypass(value)
    bypass = value
end

---------------------------------------------------------------------------------------------------
-- Switching the key layer on only where and while it is needed
---------------------------------------------------------------------------------------------------

local function IsWearingWarmask()
    local link = GetItemLink(BAG_WORN, EQUIP_SLOT_HEAD, LINK_STYLE_DEFAULT)
    if link == "" then return false end
    local _, _, _, _, _, setId = GetItemLinkSetInfo(link, true)
    return setId == SET_ID
end

-- Overland, delves and houses have no difficulty.
local function IsInInstance()
    return GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE
        or IsInstanceEndlessDungeon()
        or INSTANCES_WITHOUT_DIFFICULTY[GetZoneId(GetUnitZoneIndex("player"))] == true
end

local function ShouldGuard()
    return sv.enabled
        and not IsPlayerInAvAWorld()
        and not IsActiveWorldBattleground()
        and (not sv.onlyInstances or IsInInstance())
        and IsWearingWarmask()
end

function HBG.Refresh()
    local want = ShouldGuard()
    if want == IsActionLayerActiveByName(LAYER) then return end

    if want then
        InsertNamedActionLayerAbove(LAYER, GetString(SI_KEYBINDINGS_LAYER_GENERAL))
        if not layerWarned and not IsActionLayerActiveByName(LAYER) then
            layerWarned = true
            Chat("|cFF5040the key layer did not switch on, bashes are NOT being blocked|r")
        end
    else
        RemoveActionLayerByName(LAYER)
        HideWarning()
        ateBash, ateAttack = false, false
    end
    HBG.ResetGoliath()
end

function HBG.Toggle()
    sv.enabled = not sv.enabled
    HBG.Refresh()
    Chat(sv.enabled and "guard ON" or "guard OFF")
end

function HBG.ToggleAllowTarget()
    if not DoesUnitExist(TARGET) or IsUnitPlayer(TARGET) then
        Chat("aim at an enemy first")
        return
    end
    local name = GetName(TARGET)
    if sv.allowed[name] then
        sv.allowed[name] = nil
        Chat(name .. ": removed from the always allowed list")
    else
        sv.allowed[name] = true
        Chat(name .. (sv.blockLowHealth and ": allowed above the health cutoff" or ": bash is always allowed"))
    end
end

---------------------------------------------------------------------------------------------------
-- Where the mark really landed (also catches fully-charged heavy attacks, which cannot be blocked)
---------------------------------------------------------------------------------------------------

-- The event only has a unit tag for targeted enemies and bosses, so fall back to the name.
local function WasGoodMark(unitTag, name, afterBash)
    if unitTag ~= "" and DoesUnitExist(unitTag) then return (IsGoodTarget(unitTag, true)) end
    return afterBash and name == lastPassName or IsGoodName(name, true)
end

local function OnMark(_, changeType, _, _, unitTag, beginTime, _, _, _, _, _, _, _, unitName, unitId)
    if changeType ~= EFFECT_RESULT_GAINED then return end
    local now = GetGameTimeMilliseconds()
    -- Count from when the mark landed: looking at a marked enemy again can repeat this event.
    TrackCooldown(beginTime)
    if bypass or not IsActionLayerActiveByName(LAYER) then return end
    if sv.onlyBossFights and not IsBossPresent() then return end

    -- The same mark is reported once per unit tag the enemy has.
    if unitId == lastMarkUnit and now - lastMarkTime < MARK_WINDOW_MS then return end
    lastMarkUnit, lastMarkTime = unitId, now

    local name = zo_strformat("<<1>>", unitName)
    local afterBash = now - lastPassTime < MARK_WINDOW_MS
    if WasGoodMark(unitTag, name, afterBash) then
        stats.markBoss = stats.markBoss + 1
        return
    end

    stats.markOther = stats.markOther + 1
    if sv.reportMarks then
        local cause = afterBash and ("bash while aiming at " .. lastPassName) or "no recent bash input detected"
        if afterBash and lastPassReason then cause = cause .. ", " .. lastPassReason end
        Chat("mark landed on |cFF5040" .. name .. "|r, not the boss (" .. cause .. ")")
    end
end

---------------------------------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------------------------------

local function YesNo(value)
    return value and "|c60D060yes|r" or "|cFF5040no|r"
end

local function PrintStatus()
    Chat("v" .. HBG.version .. "  enabled: " .. YesNo(sv.enabled) .. "  Warmask worn: " .. YesNo(IsWearingWarmask())
        .. "  guarding keys: " .. YesNo(IsActionLayerActiveByName(LAYER)))
    Chat("this session: " .. stats.blocked .. " blocked, marks on boss " .. stats.markBoss
        .. ", marks on others " .. stats.markOther)
    if sv.onlyInstances and not IsInInstance() then
        Chat("off here: set to trials, dungeons and arenas only")
    end
    if not IsMarkReady() then Chat("mark on cooldown: any bash is allowed") end
    Chat("Goliath sensitivity: " .. (sv.guardGoliath and tostring(cone.level) or "off")
        .. "  guard block + attack: " .. YesNo(sv.guardAttackKey))
    if inGoliath then
        local now = GetGameTimeMilliseconds()
        local risk, ms = Risk(now)
        Chat("Goliath first hit: " .. (firstHit and firstHit.name or "unknown")
            .. (risk and string.format(" / risk: %s (%.2fs)", risk.name, ms / 1000) or " / no recent risk"))
    end
    for _, bossTag in ipairs(BOSS_TAGS) do
        if IsLivingBoss(bossTag) then Chat(bossTag .. " = " .. Describe(bossTag)) end
    end
    if DoesUnitExist(TARGET) then
        local allowed, text = CheckTarget()
        Chat("target " .. Describe(TARGET) .. ": " .. (allowed and "bash allowed" or text))
    end
end

local function PrintAllowed()
    if next(sv.allowed) == nil then Chat("no enemies on the always allowed list") end
    for name in pairs(sv.allowed) do
        Chat("always allowed: " .. name)
    end
end

local COMMANDS = {
    [""] = PrintStatus,
    status = PrintStatus,
    toggle = HBG.Toggle,
    allow = HBG.ToggleAllowTarget,
    list = PrintAllowed,
    test = function() ShowWarning("NOT THE BOSS - test") end,
}

local function OnSlash(args)
    local command = COMMANDS[zo_strlower(args)]
    if command then
        command()
    else
        Chat("/bashguard [status | toggle | allow | list | test]")
    end
end

---------------------------------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------------------------------

local function OnPlayerActivated()
    seenHealth = {}
    RestoreEffects()
    HBG.Refresh()
end

local function OnWornItemChanged(_, _, slotIndex)
    if slotIndex == EQUIP_SLOT_HEAD then HBG.Refresh() end
end

-- A menu opening can swallow the key-up of the bypass key.
local function OnReticleHidden(_, hidden)
    if hidden then
        bypass, ateBash, ateAttack = false, false, false
        aimSince = nil
    end
end

-- Only listen for combat events while the corresponding check can use them.
-- At 90-95 the opener needs pre-transform damage until the first Goliath hit.
local listening = {}
local function Listen(key, event, enabled, handler, ...)
    local id = HBG.name .. key
    if enabled then
        if listening[key] then return end
        EVENT_MANAGER:RegisterForEvent(id, event, handler)
        if ... then EVENT_MANAGER:AddFilterForEvent(id, event, ...) end
        listening[key] = true
    elseif listening[key] then
        EVENT_MANAGER:UnregisterForEvent(id, event)
        listening[key] = nil
    end
end

SyncListeners = function()
    local active = sv.guardGoliath and cone.level > 0 and IsActionLayerActiveByName(LAYER)
    local tracking = active and inGoliath
    local direct = active and cone.level >= 90 and (cone.strict or lastGoliathHitTime == -SAME_BASH_MS)
    Listen("", EVENT_RETICLE_TARGET_CHANGED, tracking, OnReticleChanged)
    Listen("Hit", EVENT_COMBAT_EVENT, tracking, OnGoliathHit, REGISTER_FILTER_ABILITY_ID, GOLIATH_BASH_ID,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    Listen("Direct", EVENT_COMBAT_EVENT, direct, OnDirectHit,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    for _, result in ipairs({ ACTION_RESULT_DIED, ACTION_RESULT_DIED_XP }) do
        Listen("Died" .. result, EVENT_COMBAT_EVENT, tracking or direct, OnEnemyDied,
            REGISTER_FILTER_COMBAT_RESULT, result)
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= HBG.name then return end
    local EM = EVENT_MANAGER
    EM:UnregisterForEvent(HBG.name, EVENT_ADD_ON_LOADED)

    sv = ZO_SavedVars:NewAccountWide("HuntsmanBashGuardSV", 1, nil, HBG.defaults)
    HBG.sv = sv
    HBG.SetSensitivity(sv.goliathSensitivity)
    CreateWarning()
    HBG.CreateSettings()
    SLASH_COMMANDS["/bashguard"] = OnSlash

    EM:RegisterForEvent(HBG.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EM:RegisterForEvent(HBG.name, EVENT_INVENTORY_FULL_UPDATE, HBG.Refresh)
    EM:RegisterForEvent(HBG.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnWornItemChanged)
    EM:AddFilterForEvent(HBG.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EM:RegisterForEvent(HBG.name, EVENT_RETICLE_HIDDEN_UPDATE, OnReticleHidden)
    EM:RegisterForEvent(HBG.name, EVENT_EFFECT_CHANGED, OnMark)
    EM:AddFilterForEvent(HBG.name, EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, MARK_ID,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)

    -- An event takes one filter set per name, hence the separate names.
    EM:RegisterForEvent(HBG.name .. "Proc", EVENT_EFFECT_CHANGED, OnPlayerProc)
    EM:AddFilterForEvent(HBG.name .. "Proc", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, PROC_ID,
        REGISTER_FILTER_UNIT_TAG, "player")
    EM:RegisterForEvent(HBG.name .. "Form", EVENT_EFFECT_CHANGED, OnGoliathChanged)
    EM:AddFilterForEvent(HBG.name .. "Form", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, GOLIATH_ID,
        REGISTER_FILTER_UNIT_TAG, "player")
end

EVENT_MANAGER:RegisterForEvent(HBG.name, EVENT_ADD_ON_LOADED, OnLoaded)
