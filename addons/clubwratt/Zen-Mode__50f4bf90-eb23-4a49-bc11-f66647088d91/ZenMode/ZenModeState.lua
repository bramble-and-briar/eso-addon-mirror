-- ZenModeState.lua: Pure data initialization

local ZenModeState = {}

---@return ZenModeState
function ZenModeState.Create()
    return {
        savedVars = {
            enabled = true,
            hideMethod = "fade",
            showInCombat = true,
            combatLingerSeconds = 3,
            showInPvp = true,
            showInteractPrompt = true,
            showChat = true,
            chatFade = true,
            chatLineSeconds = 20,
            hideNameplates = true,
            hideHealthBars = true,
        },
        world = {
            activated = false,
            onHud = false,
            dead = false,
            dialog = false,
            request = false,
            wheel = false,
            layer = nil,
            inPvpArea = false,
            inCombat = false,
            msSinceCombat = nil,
        },
        nameplates = {
            available = false,
            failed = false,
            busy = false,
            known = false,
            nameplates = false,
            healthBars = false,
            groupIndicators = false,
        },
        chat = {
            available = false,
            failed = false,
            shown = false,
            lines = 0,
        },
        hiddenByUs = false,
        promptKept = false,
        hiddenSinceMs = 0,
        reticleFlips = 0,
        aimExists = nil,
        aimPromptHidden = nil,
        lastCombatMs = nil,
        ticking = false,
        failed = false,
    }
end

ZenMode.State = ZenModeState
