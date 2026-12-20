-- Ranked API - "Upload to the ladder?", after a duel, battleground or Cyrodiil session.
--
-- Questions wait their turn: one at a time, and never during a fight, a battleground or
-- while another dialog (like ESO's own question about opening the browser) is up.

RankedApi = RankedApi or {}
local R = RankedApi

local DIALOG = "RANKED_API_UPLOAD"
local NS = "RankedApi_Prompt"
local CHECK_MS = 1000

local waiting = {} -- questions not asked yet, oldest first: { text, onYes }
local registered = false
local Start

local function Busy()
    return IsUnitInCombat("player") or IsActiveWorldBattleground() or ZO_Dialogs_IsShowingDialog()
end

local function Stop() EVENT_MANAGER:UnregisterForUpdate(NS) end

local function OnYes(dialog)
    local question = dialog.data
    Stop()
    -- a moment later: this dialog has to close before ESO's can open
    zo_callLater(function()
        question.onYes()
        Start()
    end, 200)
end

local function Register()
    if registered then return end
    registered = true
    ZO_Dialogs_RegisterCustomDialog(DIALOG, {
        gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
        canQueue = true,
        title = { text = "Upload to the ladder?" },
        mainText = { text = "<<1>>" },
        buttons = {
            { keybind = "DIALOG_PRIMARY", text = SI_DIALOG_YES, callback = OnYes },
            { keybind = "DIALOG_NEGATIVE", text = SI_DIALOG_NO },
        },
    })
end

local function Check()
    if #waiting == 0 then return Stop() end
    if Busy() then return end
    local question = table.remove(waiting, 1)
    Register()
    ZO_Dialogs_ShowPlatformDialog(DIALOG, question, { mainTextParams = { question.text } })
end

Start = function()
    Stop()
    if #waiting > 0 then EVENT_MANAGER:RegisterForUpdate(NS, CHECK_MS, Check) end
end

-- text: what would be uploaded. onYes: uploads it; not called when the answer is no.
function R.AskUpload(text, onYes)
    waiting[#waiting + 1] = { text = text, onYes = onYes }
    Start()
end
