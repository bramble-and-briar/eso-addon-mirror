--[[
    Tech - GroupSync.lua
    ------------------------------------------------------------------
    Optional: shares your own burst casts with group members who also run
    Tech, through LibGroupBroadcast (LGB). LGB is an OptionalDependsOn in
    Tech.addon: without it this file does nothing and Tech works normally.

    Why: the game does not send your client most of a group member's casts
    or buffs, so their bars can be missing. With sharing on, every Tech
    user broadcasts "I cast X, it goes off at time T", and every other Tech
    user in the group gets an exact bar.

    Message (about 6 bytes, sent through ZOS's group add-on data channel):
      skill      enum, position in Data.BURST_ORDER (3 bits, room for 8)
      active     flag, false = the aura ended early (caster died, purged)
      endMs      optional, wall-clock time of the detonation, ms mod 65536
      remaining  tenths of a second left when the message was queued,
                 capped at 12.7 s (127 = "12.7 s or more", e.g. Incinerate)

    Timing
      GetTimeStamp() is whole seconds of the system clock. After each load
      Tech watches for the second to tick over and maps it to frame time,
      which gives a millisecond wall clock (error about half a frame).
      Console clocks are network-synced, so endMs lines up between players.
      If the result is impossible (for example a PC with a wrong clock),
      the receiver uses `remaining` minus LGB's 0.5 s send delay instead.

    IDs
      Protocol 377 "TechBurstCast". LibGroupBroadcast asks every add-on to
      reserve its IDs on https://wiki.esoui.com/LibGroupBroadcast_IDs
      before a public release. If another add-on already uses 377, sharing
      turns itself off with a chat message and the rest of Tech keeps working.
]]

local Tech = Tech
Tech.Sync = Tech.Sync or {}
local Sync = Tech.Sync

local EM = EVENT_MANAGER

local PROTOCOL_ID    = 377
local PROTOCOL_NAME  = "TechBurstCast"
local LGB_SEND_DELAY = 0.5     -- LibGroupBroadcast waits this long before a first send
local SEND_SETTLE_MS = 150     -- let one cast's events merge before reading its end time
local MS_WRAP        = 65536   -- endMs is sent modulo this (a 65 s window)
local MAX_TENTHS     = 127     -- 12.7 s; 127 means "at least 12.7 s" (Incinerate is 15 s).
                               -- Kept at 7 bits so 1.0.0 and 1.1.0 can still decode each other.
local CLOCK_NAME     = Tech.name .. "ClockSync"
local CLOCK_TIMEOUT  = 5       -- give up calibrating after this many seconds

local protocol               -- LGB protocol object, nil when sharing is unavailable
local statusText = "LibGroupBroadcast not installed (optional)"
local pendingSend = {}       -- [skillKey] = true while a send is scheduled

----------------------------------------------------------------------
-- Wall clock: frame time + offset = system clock seconds with ms precision
----------------------------------------------------------------------
local wallOffset
local calibrating, calStart, lastStamp, lastFrame = false, 0, nil, nil

local function StopCalibration()
    if calibrating then
        calibrating = false
        EM:UnregisterForUpdate(CLOCK_NAME)
    end
end

local function OnClockFrame()
    local frame = GetFrameTimeSeconds()
    local stamp = GetTimeStamp()
    -- The second ticked over between the previous frame and this one. Skip
    -- it if that frame took long (a hitch), and wait for the next second.
    if lastStamp and stamp == lastStamp + 1 and (frame - lastFrame) < 0.1 then
        wallOffset = stamp - (lastFrame + frame) / 2
        StopCalibration()
        return
    end
    lastStamp, lastFrame = stamp, frame
    if frame - calStart > CLOCK_TIMEOUT then
        StopCalibration()
    end
end

local function StartCalibration()
    if wallOffset or calibrating then
        return
    end
    calibrating = true
    calStart = GetFrameTimeSeconds()
    lastStamp, lastFrame = nil, nil
    EM:RegisterForUpdate(CLOCK_NAME, 0, Tech.Guard("Tech group sync", OnClockFrame)) -- every frame, for about 1 s
end

local function WallMs(frameTime)
    return math.floor((frameTime + wallOffset) * 1000) % MS_WRAP
end

----------------------------------------------------------------------
-- Sending
----------------------------------------------------------------------
local function CanSend()
    return protocol ~= nil and Tech.sv.sync.send and IsUnitGrouped("player") and protocol:IsEnabled()
end

local function SendNow(skillKey, active)
    if not CanSend() then
        return
    end
    local values = { skill = skillKey, active = active, remaining = 0 }
    if active then
        local entry = Tech.FindBurst(skillKey, Tech.playerName)
        if not entry then
            return -- the bar is already gone
        end
        local remaining = entry.endAt - GetFrameTimeSeconds()
        if remaining <= 0.05 then
            return
        end
        values.remaining = math.min(MAX_TENTHS, zo_round(remaining * 10))
        if wallOffset then
            values.endMs = WallMs(entry.endAt)
        end
    end
    protocol:Send(values)
end

-- Called by Core.StartBurst for each new bar of your own real cast.
function Sync.QueueOwnCast(skillKey)
    if pendingSend[skillKey] or not CanSend() then
        return
    end
    pendingSend[skillKey] = true
    zo_callLater(function()
        pendingSend[skillKey] = nil
        Tech.RunGuarded("Tech group sync", SendNow, skillKey, true)
    end, SEND_SETTLE_MS)
end

-- Called when your own aura (Incinerate, Proximity Detonation) ends early.
function Sync.SendOwnStop(skillKey)
    SendNow(skillKey, false)
end

----------------------------------------------------------------------
-- Receiving
----------------------------------------------------------------------
local function OnData(unitTag, data)
    if not Tech.sv or not Tech.sv.sync.receive then
        return
    end
    if not unitTag or AreUnitsEqual(unitTag, "player") then
        return
    end
    local skillKey = data.skill
    if not skillKey or not Tech.Data.BURST[skillKey] then
        return
    end
    local caster = Tech.FormatName(GetUnitName(unitTag))

    if not data.active then
        Tech.StopSharedBurst(skillKey, caster)
        return
    end

    local sentRemaining = (data.remaining or 0) / 10
    if (data.remaining or 0) >= MAX_TENTHS then
        -- Capped: the sender queued it SEND_SETTLE_MS after the cast.
        sentRemaining = Tech.Data.BURST[skillKey].duration - SEND_SETTLE_MS / 1000
    end
    local remaining
    if data.endMs and wallOffset then
        local diff = (data.endMs - WallMs(GetFrameTimeSeconds())) % MS_WRAP
        if diff >= MS_WRAP / 2 then
            diff = diff - MS_WRAP
        end
        remaining = diff / 1000
        -- Time only moves forward, so more time left than when it was sent
        -- means the two clocks disagree. Use the fallback then.
        if remaining < -0.5 or remaining > sentRemaining + 0.5 then
            remaining = nil
        end
    end
    Tech.ApplySharedBurst(skillKey, caster, remaining or (sentRemaining - LGB_SEND_DELAY))
end

----------------------------------------------------------------------
-- Setup, status and cleanup
----------------------------------------------------------------------
local function DeclareProtocol(LGB)
    local handler = LGB:RegisterHandler(Tech.name)
    if not handler then
        error("could not register a LibGroupBroadcast handler")
    end
    handler:SetDisplayName("Tech")
    handler:SetDescription("Shares Deep Fissure, Proximity Detonation, Incinerate, Soul of Flame and Heart of Flame timers with group members who run Tech.")

    -- The wire order of skills is Data.BURST_ORDER. Copy it so later edits
    -- to the table at runtime cannot change what is sent.
    local skills = {}
    for i = 1, #Tech.Data.BURST_ORDER do
        skills[i] = Tech.Data.BURST_ORDER[i]
    end

    local p = handler:DeclareProtocol(PROTOCOL_ID, PROTOCOL_NAME)
    p:SetDisplayName("Tech burst timers")
    p:SetDescription("Exact detonation time of your own tracked skills.")
    p:AddField(LGB.CreateEnumField("skill", skills, { numBits = 3 }))
    p:AddField(LGB.CreateFlagField("active"))
    p:AddField(LGB.CreateOptionalField(LGB.CreateNumericField("endMs", { minValue = 0, maxValue = MS_WRAP - 1 })))
    p:AddField(LGB.CreateNumericField("remaining", { minValue = 0, maxValue = MAX_TENTHS, trimValues = true }))
    p:OnData(Tech.Guard("Tech group sync", OnData))
    -- In combat is exactly when these matter. Never replace queued messages:
    -- two different casts can be waiting to send at the same time.
    if not p:Finalize({ isRelevantInCombat = true, replaceQueuedMessages = false }) then
        error("protocol could not be finalized")
    end
    return p
end

function Sync.Initialize()
    local LGB = LibGroupBroadcast
    if not LGB or not LGB.RegisterHandler then
        statusText = "LibGroupBroadcast not installed (optional)"
        return
    end
    local ok, result = pcall(DeclareProtocol, LGB)
    if ok then
        protocol = result
        statusText = "active"
    else
        protocol = nil
        statusText = "off: setup failed (see chat)"
        Tech.Print("Group sync is off: " .. tostring(result))
    end
end

function Sync.OnPlayerActivated()
    if protocol then
        StartCalibration()
    end
end

-- Zone change: forget scheduled sends (their bars were cleared too).
function Sync.Reset()
    ZO_ClearTable(pendingSend)
end

function Sync.IsAvailable()
    return protocol ~= nil
end

function Sync.GetStatusText()
    if not protocol then
        return "Group sync: " .. statusText
    end
    local clock
    if wallOffset then
        clock = "clock synced"
    elseif calibrating then
        clock = "syncing clock..."
    else
        clock = "clock not synced, using fallback timing"
    end
    local enabled = protocol:IsEnabled() and "" or ", disabled in LibGroupBroadcast settings"
    return "Group sync: " .. statusText .. ", " .. clock .. enabled
end
