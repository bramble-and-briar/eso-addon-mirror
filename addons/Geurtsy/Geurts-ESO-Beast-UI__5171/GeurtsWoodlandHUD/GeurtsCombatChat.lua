local hud = GeurtsESOBeast.hud
hud.combatChat = {}

local combatChat = hud.combatChat
local INSET_X, INSET_Y = 12, 7

function combatChat:Initialize(root, settings, style)
    self.root, self.settings, self.style = root, settings, style
    self.cards, self.free, self.hooked = {}, {}, {}
    self.receiveStandalone = function(...)
        if not hud.chatBox:IsEditing() then self:AddMessage(...) end
    end
    self.clearStandalone = function() self:ClearCards() end
    local lane = style.Control(root, CT_CONTROL, 1, 1, 0, 0)
    self.lane = lane
    lane:SetMouseEnabled(false)
    lane:SetHidden(true)
    lane:SetHandler("OnUpdate", function(_, now) self:Update(now) end)
end

function combatChat:CreateCard()
    local style = self.style
    local backdrop = style.Backdrop(self.lane, 1, 1, 0, 0, style.colors.panel, style.colors.border)
    style.RoundPanel(backdrop)
    backdrop:SetMouseEnabled(false)
    local label = style.Label(backdrop, 1, 0, INSET_X, INSET_Y, self.fontSize, style.colors.text, nil, false, true)
    label:SetMouseEnabled(false)
    return {control = backdrop, label = label, fontSize = self.fontSize}
end

function combatChat:ReleaseCard(index)
    local card = table.remove(self.cards, index)
    card.control:SetHidden(true)
    card.label:SetText("")
    self.free[#self.free + 1] = card
end

function combatChat:ClearCards()
    self.lane:SetHidden(true)
    while #self.cards > 0 do self:ReleaseCard(#self.cards) end
end

function combatChat:Layout()
    while #self.cards > self.maxCards do self:ReleaseCard(1) end
    local usedHeight = 0
    for index = #self.cards, 1, -1 do
        local card = self.cards[index]
        if card.fontSize ~= self.fontSize then
            self.style.SetLabelSize(card.label, self.fontSize)
            card.fontSize, card.width = self.fontSize, nil
        end
        if card.width ~= self.width or card.maxHeight ~= self.height or card.maxLines ~= self.maxLines then
            card.width, card.maxHeight, card.maxLines = self.width, self.height, self.maxLines
            card.control:SetWidth(self.width)
            card.label:SetWidth(math.max(1, self.width - 2 * INSET_X))
            card.label:SetHeight(0)
            local lineHeight = math.max(1, card.label:GetFontHeight())
            local lines = math.max(1, math.floor((self.height - 2 * INSET_Y - 2) / lineHeight))
            card.label:SetMaxLineCount(self.maxLines > 0 and math.min(lines, self.maxLines) or lines)
            local height = math.max(card.label:GetTextHeight(), card.label:GetNumLines() * lineHeight)
            card.label:SetHeight(math.ceil(height) + 2)
            card.height = card.label:GetHeight() + 2 * INSET_Y
            card.control:SetHeight(card.height)
        end
        if index < #self.cards and usedHeight + card.height > self.height then
            while index > 0 do
                self:ReleaseCard(index)
                index = index - 1
            end
            break
        end
        self.style.Anchor(card.control, BOTTOMLEFT, self.lane, 0, -usedHeight)
        usedHeight = usedHeight + card.height + self.gap
    end
end

function combatChat:AddMessage(message, r, g, b)
    if not self.width or not self.receiving or not (self.hiddenControl or self.standalone)
        or type(message) ~= "string" or not message:find("%S") then return end
    if #self.cards >= self.maxCards then self:ReleaseCard(1) end
    local card = table.remove(self.free) or self:CreateCard()
    card.start, card.width = GetFrameTimeSeconds(), nil
    card.label:SetText(message)
    card.label:SetColor(r or 1, g or 1, b or 1, 1)
    card.control:SetAlpha(self.settings.combatChatFadeInMs == 0 and 1 or 0)
    self.cards[#self.cards + 1] = card
    self:Layout()
    card.control:SetHidden(false)
    self.lane:SetHidden(false)
end

function combatChat:Update(now)
    local fadeIn = self.settings.combatChatFadeInMs / 1000
    local fadeOut = self.settings.combatChatFadeOutMs / 1000
    local duration = fadeIn + self.settings.combatChatReadSeconds + fadeOut
    local changed = false
    for index = #self.cards, 1, -1 do
        local card = self.cards[index]
        local elapsed = now - card.start
        if elapsed >= duration then
            self:ReleaseCard(index)
            changed = true
        else
            local enter = fadeIn > 0 and elapsed / fadeIn or 1
            local leave = fadeOut > 0 and (duration - elapsed) / fadeOut or 1
            local alpha = math.min(1, enter, leave)
            card.control:SetAlpha(self.style.Ease(math.max(0, alpha)))
        end
    end
    if changed then self:Layout() end
    if #self.cards == 0 then self.lane:SetHidden(true) end
end

function combatChat:IsHiding(system)
    return system and self.hiddenControl == system.control
end

function combatChat:RestoreNativeChat()
    if not self.hiddenControl then return end
    self.hiddenControl:SetHidden(self.wasHidden)
    self.hiddenControl, self.wasHidden = nil, nil
end

function combatChat:SyncNativeChat()
    local system = self.system
    if not system or not self.width or system:IsTextEntryOpen() then
        self:RestoreNativeChat()
        self.lane:SetHidden(true)
        return
    end
    if system:IsMinimized() and not self.settings.combatChatShowWhileMinimized then
        self:RestoreNativeChat()
        self:ClearCards()
        return
    end
    if not self.hiddenControl then
        self.hiddenControl = system.control
        self.wasHidden = system.control:IsHidden()
    end
    if not system.control:IsHidden() then system.control:SetHidden(true) end
    self.lane:SetHidden(#self.cards == 0)
end

function combatChat:HookChat(system, container)
    if not self.hooked[container] then
        SecurePostHook(container, "AddMessageToWindow", function(source, window, message, r, g, b)
            if source == self.container and window.buffer and window.buffer == source.currentBuffer then
                self:AddMessage(message, r, g, b)
            end
        end)
        self.hooked[container] = true
    end
    if self.hooked[system] then return end
    -- ESO takes focus from the native edit box on Open, so reveal it first.
    ZO_PreHook(system.textEntry, "Open", function()
        if self.system ~= system then return end
        self:RestoreNativeChat()
        self:ClearCards()
    end)
    for _, method in ipairs({"Open", "Close"}) do
        SecurePostHook(system.textEntry, method, function()
            if self.system == system then self:SyncNativeChat() end
        end)
    end
    ZO_PreHook(system, "RefreshVisibility", function()
        if self.system == system then self:RestoreNativeChat() end
    end)
    SecurePostHook(system, "RefreshVisibility", function()
        if self.system == system then self:SyncNativeChat() end
    end)
    self.hooked[system] = true
end

function combatChat:SetState(system, frame, receiving, alpha, gap, insetX, insetY)
    if self.system ~= system or self.standalone then
        self:RestoreNativeChat()
        self:ClearCards()
        self.width = nil
    end
    self.standalone = false
    self.system, self.receiving = system, receiving
    self.container = system and system.primaryContainer
    if not system then return end

    self:HookChat(system, self.container)
    local move = not system:IsMinimized() and not self.container:IsMinimizingOrMaximizing()
    self:LayoutAtFrame(frame, move, alpha, gap, insetX, insetY)
    self:SyncNativeChat()
end

function combatChat:SetStandaloneFrame(frame, receiving, alpha, gap, dock)
    if self.system or self.standalone ~= (frame ~= nil) then
        self:RestoreNativeChat()
        self:ClearCards()
        self.width = nil
    end
    self.system, self.container = nil, nil
    self.standalone, self.receiving = frame ~= nil, receiving
    if frame then self:LayoutAtFrame(frame, true, alpha, gap, nil, nil, dock) end
end

function combatChat:LayoutAtFrame(frame, move, alpha, gap, insetX, insetY, dock)
    local settings = self.settings
    local left, top, right, bottom = frame:GetLeft(), frame:GetTop(), frame:GetRight(), frame:GetBottom()
    local width, height = right - left, bottom - top
    if width > 0 and height > 0 then
        width = width * settings.combatChatWidthPercent / 100
        height = height * settings.combatChatHeightPercent / 100
        gap = settings.combatChatUseHudGap and gap or settings.combatChatGap
        local anchor = move and dock or self.root
        local x, y = insetX or 0, -(insetY or 0)
        if move then
            x, y = left - anchor:GetLeft(), bottom - anchor:GetBottom()
        end
        if x ~= self.x or y ~= self.y or anchor ~= self.anchor then
            self.style.Anchor(self.lane, BOTTOMLEFT, anchor, x, y)
            self.x, self.y, self.anchor = x, y, anchor
        end
        if width ~= self.width or height ~= self.height or gap ~= self.gap or self.fontSize ~= settings.combatChatFontSize
            or self.maxCards ~= settings.combatChatMaxCards or self.maxLines ~= settings.combatChatMaxLines then
            self.width, self.height, self.gap = width, height, gap
            self.fontSize, self.maxCards, self.maxLines = settings.combatChatFontSize, settings.combatChatMaxCards, settings.combatChatMaxLines
            self:Layout()
        end
    elseif self.width then
        self.width = nil
        self:ClearCards()
    end
    self.lane:SetAlpha(alpha * settings.combatChatOpacity / 100)
end
