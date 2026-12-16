-- ZenModeAlphaActions.lua: What still draws while the UI is faded.
--
-- The fade sets the root control's alpha to 0. A control draws with its own alpha times its parents', unless it is
-- told not to take theirs (inheritAlpha). So each exception to "nothing is drawn" is that one flag on one control:
--   - kept: the reticle's interact prompt (the thing's name, the action and its button) is taken out of the root
--     control's alpha while its row of the settings page says so, the way the game's own XML keeps a control drawn
--     inside a dimmed one (inheritAlpha="false", e.g. ingame/achievements/keyboard/achievements.xml:126).
--   - taken: the controls the game itself draws outside their parents' alpha would stay on an empty screen, so
--     they are put under it while the UI is faded and given back when it shows. On the gamepad HUD those are:
--       - the chat bubble beside the chat (ingame/chatsystem/gamepad/gamepadchatsystem.xml:37; field, 2026-12-16:
--         it was all that was left on a PlayStation's screen);
--       - the quest tracker's quest name and the arrow of the quest being followed
--         (ingame/zo_quest/questtracker.lua:80 HEADER_INHERIT_ALPHA = false, applied at :135 and :184).
--
-- The engine's own way of hiding stops all drawing, so there nothing is touched.

local ZenModeAlphaActions = {}

-- Found once, at load. A control is userdata: nil is the only thing it is compared with.
local chatBubble = nil
---@type table|nil The game's FOCUSED_QUEST_TRACKER
local questTracker = nil
-- The controls put under their parents' alpha, to give back: each is a key.
local taken = {}

---@param control userdata
local function Take(control)
    control:SetInheritAlpha(true)
    taken[control] = true
end

---The quest tracker draws these outside their parents' alpha in gamepad mode only (GetPlatformConstants,
---questtracker.lua:118): in keyboard mode they are left as they are, since giving back sets the flag off.
local function TakeQuestTracker()
    if not IsInGamepadPreferredMode() then
        return
    end
    Take(questTracker.assistedTexture)
    for _, header in pairs(questTracker.headerPool:GetActiveObjects()) do
        Take(header)
    end
end

---Every tick while faded, each one told again: the game tells a quest header not to inherit each time it hands
---one out (questtracker.lua:278), so one taken a moment ago may be the game's again.
local function TakeAll()
    if chatBubble ~= nil then
        Take(chatBubble)
    end
    if questTracker then
        -- Known from the game's source alone, not yet from a console: where it is not as read there, the quest
        -- name is left on the screen and the hiding goes on.
        local ok, err = pcall(TakeQuestTracker)
        if not ok then
            questTracker = nil
            ZenMode.Log("the quest tracker's header is left alone: " .. string.sub(tostring(err), 1, 300))
        end
    end
end

local function GiveBack()
    for control in pairs(taken) do
        control:SetInheritAlpha(false)
        taken[control] = nil
    end
end

---Bring every control's flag in line with whether this add-on has the UI faded. Called every tick and after
---every change.
---@param faded boolean This add-on has the UI hidden, by the fade
function ZenModeAlphaActions.Follow(faded)
    local state = ZenMode.state
    local keepPrompt = faded and state.savedVars.showInteractPrompt == true
    if keepPrompt ~= state.promptKept then
        state.promptKept = keepPrompt
        RETICLE.interact:SetInheritAlpha(not keepPrompt)
    end
    if faded then
        TakeAll()
    elseif next(taken) ~= nil then
        GiveBack()
    end
end

function ZenModeAlphaActions.Initialize()
    local found = {}
    local chat = rawget(_G, "GAMEPAD_CHAT_SYSTEM")
    if type(chat) == "table" and chat.chatBubble ~= nil then
        chatBubble = chat.chatBubble
        found[#found + 1] = "the chat bubble"
    end
    local tracker = rawget(_G, "FOCUSED_QUEST_TRACKER")
    if type(tracker) == "table" and tracker.assistedTexture ~= nil and type(tracker.headerPool) == "table"
        and type(tracker.headerPool.GetActiveObjects) == "function"
        and not IsPrivateFunction("IsInGamepadPreferredMode") and not IsProtectedFunction("IsInGamepadPreferredMode") then
        questTracker = tracker
        found[#found + 1] = "the quest tracker's header"
    end
    ZenMode.Log("faded, put under the root control's alpha: " .. (#found > 0 and table.concat(found, ", ") or "nothing found"))
end

ZenMode.AlphaActions = ZenModeAlphaActions
