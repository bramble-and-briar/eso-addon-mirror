local G = ESODungeonGuide
function G:Notify(message)
    if d then d("ESO Guide: " .. message) end
    if self.status then self.status:SetText(message) end
end

function G:AutoDraftKey()
    local v = self.live or {}
    return table.concat({tostring(v.zone),tostring(v.encounter),tostring(v.attempt),tostring(v.difficulty)}, ":")
end

function G:CanAutoDraft()
    local v = self.live or {}
    return self.saved.autoGroupDraft and IsUnitGrouped("player") and v.encounter
        and not v.ended and not v.completed and not self:GroupInCombat()
        and not self.cardPreview and not self.scene:IsShowing() and not IsGameCameraUIModeActive()
end

function G:ReleaseAutoDraftForCombat()
    local own = self.autoDraftEntry
    self.autoDraftEntry = nil
    if own and own.chat.textEntry:GetText() == own.message then
        own.chat:CloseTextEntry(true) -- Preserve unsent text while releasing combat keys.
    end
end

function G:MaybeAutoDraft(hasLivingBoss)
    self.autoDraftCandidate = hasLivingBoss and self:AutoDraftKey() or nil
    if not hasLivingBoss or not self:CanAutoDraft() then return end
    local key = self:AutoDraftKey()
    if self.autoDraftKey == key or self.autoDraftPending then return end
    self:Share(self.live, true)
end

function G:Share(view, automatic)
    local function notice(message) if not automatic then self:Notify(message) end end
    if automatic and not self:CanAutoDraft() then return false end
    local encounter = self:GetEncounter(view.instance, view.encounter)
    if not IsUnitGrouped("player") then notice("Join a group before preparing group chat."); return false end
    local chat = ZO_GetChatSystem()
    local entry = chat and chat.textEntry
    local edit = entry and entry:GetEditControl()
    if not edit or not edit.GetMaxInputChars then notice("Native chat input is unavailable."); return false end
    -- Check BOTH native chat systems: input-mode changes can leave a draft in the other one.
    for _, system in pairs({ keyboard = KEYBOARD_CHAT_SYSTEM, gamepad = GAMEPAD_CHAT_SYSTEM, active = chat }) do
        if system.textEntry and (system.textEntry:GetText() ~= "" or (automatic and system.textEntry:GetEditControl():HasFocus())) then
            notice("Chat draft preserved. Send or clear it, then choose Explain to Group again.")
            return false
        end
    end
    local limit = edit:GetMaxInputChars()
    if MAX_TEXT_CHAT_INPUT_CHARACTERS and MAX_TEXT_CHAT_INPUT_CHARACTERS > 0 then
        limit = math.min(limit, MAX_TEXT_CHAT_INPUT_CHARACTERS)
    end
    -- Party channel is supplied separately (no /p prefix). Header is counted by BuildSummary.
    -- Byte counting is deliberately conservative for non-ASCII names.
    local message = self.BuildGroupSummary(encounter, view.difficulty, limit)
    if not message then notice("No verified role summary fits this difficulty and the client's chat limit."); return false end
    if chat.ShouldTextEntryBeBlocked and chat:ShouldTextEntryBeBlocked() then
        notice("Chat is blocked by the current screen. Return to gameplay and try again."); return false
    end
    local key = self:AutoDraftKey()
    if automatic then self.autoDraftPending = key else self:Close() end
    zo_callLater(function()
        if automatic then
            G.autoDraftPending = nil
            if not G:CanAutoDraft() or key ~= G:AutoDraftKey() or G.autoDraftCandidate ~= key then return end
        end
        -- Recheck after the scene transition rather than replacing a newly entered draft.
        local current = ZO_GetChatSystem()
        for _, system in pairs({ keyboard = KEYBOARD_CHAT_SYSTEM, gamepad = GAMEPAD_CHAT_SYSTEM, active = current }) do
            if system.textEntry and (system.textEntry:GetText() ~= "" or (automatic and system.textEntry:GetEditControl():HasFocus())) then notice("Chat draft preserved."); return end
        end
        if not IsUnitGrouped("player") then notice("Group left; no message prepared."); return end
        local currentEdit = current and current.textEntry and current.textEntry:GetEditControl()
        if not currentEdit or #message > currentEdit:GetMaxInputChars() then notice("Chat input changed; try again."); return end
        if current.ShouldTextEntryBeBlocked and current:ShouldTextEntryBeBlocked() then notice("Chat is currently blocked."); return end
        current:StartTextEntry(message, CHAT_CHANNEL_PARTY, nil, false)
        if automatic then G.autoDraftEntry = {chat=current,message=message} end
        if view.encounter == G.live.encounter and key == G:AutoDraftKey() then G.autoDraftKey = key end
    end, 150)
    return true
end
