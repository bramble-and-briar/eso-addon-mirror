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
            showActiveQuestMarkers = true,
            showOtherQuestMarkers = true,
            showQuestGiverMarkers = true,
            showRepeatableQuestMarkers = true,
            showZoneStoryMarkers = true,
            showDoorMarkers = true,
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
        markers = {
            available = false,
            hidden = false,
            primary = {},
            secondary = {},
            settings = {},
        },
        chat = {
            available = false,
            failed = false,
            shown = false,
        },
        hiddenByUs = false,
        promptKept = false,
        lastCombatMs = nil,
        ticking = false,
        failed = false,
    }
end

ZenMode.State = ZenModeState
