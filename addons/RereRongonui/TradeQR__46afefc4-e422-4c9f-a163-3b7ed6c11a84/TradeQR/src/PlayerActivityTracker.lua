-- Tells whether the character is idle: standing still, on foot, out of combat, not interacting with anything
-- and not in group content. Samples the state every activityCheckIntervalMs and remembers the last time the
-- character was busy, so "idle for N seconds" survives short stops while running around.
local PlayerActivityTracker = ZO_InitializingObject:Subclass()

local UPDATE_NAME = "TradeQR_PlayerActivityTracker"

function PlayerActivityTracker:Initialize()
    self.lastBusyMs = GetFrameTimeMilliseconds()
end

function PlayerActivityTracker:GetIdleSeconds()
    self:Sample()
    return (GetFrameTimeMilliseconds() - self.lastBusyMs) / 1000
end

function PlayerActivityTracker:IsBusy()
    return IsPlayerMoving()
        or IsMounted()
        or IsUnitSwimming("player")
        or IsUnitInCombat("player")
        or IsUnitDeadOrReincarnating("player")
        or IsInteracting()
        or IsLooting()
        or self:IsInGroupContent()
end

-- Dungeons, trials, delves, battlegrounds and Cyrodiil / Imperial City: the screen waits until the player leaves.
function PlayerActivityTracker:IsInGroupContent()
    return IsUnitInDungeon("player") or IsActiveWorldBattleground() or IsPlayerInAvAWorld()
end

function PlayerActivityTracker:Sample()
    if self:IsBusy() then
        self.lastBusyMs = GetFrameTimeMilliseconds()
    end
end

function PlayerActivityTracker:Start()
    self.lastBusyMs = GetFrameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, TradeQR.activityCheckIntervalMs, function()
        self:Sample()
    end)
end

TradeQR.PlayerActivityTracker = PlayerActivityTracker
