-- Chat UI Mover
-- Moves and resizes the game's own controller chat window.
-- Nothing runs in the background: the add-on only works while its editor is open.

local NAME = "ChatUIMover"
local SCENE = "ChatUIMoverEditor"

-- The game's own position and size, measured from the bottom right of the screen.
-- text = 0 means "use the text size picked in the game's settings".
local GAME_DEFAULT = { x = 0, y = -215, w = 490, h = 280, text = 0, scale = 100, bg = 100 }

local MIN_W, MAX_W = 260, 1400
local MIN_H, MAX_H = 130, 900
local MIN_TEXT, MAX_TEXT = 12, 48
local MIN_SCALE, MAX_SCALE = 50, 200

-- The chat background sticks out past the window by this much.
local EDGE_LEFT, EDGE_TOP = 10, 25

local sv
local chat          -- the game's controller chat system
local hudElement
local ready = false

local function Msg(text)
    if CHAT_ROUTER then
        CHAT_ROUTER:AddSystemMessage("|c8FD3FFChat UI Mover:|r " .. text)
    end
end

-----------------------------------------------------------------------
-- Keeping the window on screen
-----------------------------------------------------------------------

-- Converts saved numbers to a box (left, top, w, h) that always fits the screen.
local function ToBox(s)
    local rootW, rootH = GuiRoot:GetDimensions()
    local scale = s.scale / 100
    local w = zo_clamp(s.w * scale, MIN_W, zo_min(MAX_W, rootW - EDGE_LEFT))
    local h = zo_clamp(s.h * scale, MIN_H, zo_min(MAX_H, rootH - EDGE_TOP))
    local left = zo_clamp(rootW + s.x - w, EDGE_LEFT, rootW - w)
    local top = zo_clamp(rootH + s.y - h, EDGE_TOP, rootH - h)
    return left, top, w, h
end

-- Text size after scaling. 0 means "leave it to the game".
local function ToText(s)
    if s.text == 0 and s.scale == 100 then return 0 end
    local base = s.text > 0 and s.text or GetGamepadChatFontSize()
    return zo_clamp(zo_round(base * s.scale / 100), MIN_TEXT, MAX_TEXT)
end

local function FromBox(left, top, w, h)
    local rootW, rootH = GuiRoot:GetDimensions()
    w, h = zo_round(w), zo_round(h)
    return zo_round(left + w - rootW), zo_round(top + h - rootH), w, h
end

-----------------------------------------------------------------------
-- Applying to the real chat window
-----------------------------------------------------------------------

local function ApplyBox()
    if not ready or not sv.enabled then return end
    local left, top, w, h = ToBox(sv)
    local x, y
    x, y, w, h = FromBox(left, top, w, h)
    local control = chat.control
    control:SetDimensionConstraints(MIN_W, MIN_H, MAX_W, MAX_H)
    control:ClearAnchors()
    control:SetAnchor(BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, x, y)
    control:SetDimensions(w, h)
end

local function ApplyBackground()
    if not ready then return end
    local alpha = sv.enabled and sv.bg / 100 or 1
    local backdrop = chat.control:GetNamedChild("Bg")
    local red, green, blue = backdrop:GetCenterColor()
    backdrop:SetCenterColor(red, green, blue, alpha)
    backdrop:SetEdgeColor(1, 1, 1, alpha)
end

local function ApplyText()
    if not ready or not chat.containers then return end
    -- The game skips the update if it thinks the size is unchanged, so clear it first.
    for _, container in pairs(chat.containers) do
        for _, window in ipairs(container.windows or {}) do
            window.fontSize = nil
        end
    end
    chat:SetFontSize(chat:GetFontSizeFromSetting())
end

local function Apply()
    if not ready then return end
    if sv.enabled then
        -- The game caps the window at 550 x 380. This lifts the cap.
        chat:SetContainerExtents(MIN_W, MAX_W, MIN_H, MAX_H)
        ApplyBox()
    else
        chat:SetContainerExtents(300, 550, 170, 380)
        -- Hand the window back to the game.
        hudElement:RevertOffsetModifications()
        chat.control:SetDimensions(GAME_DEFAULT.w, GAME_DEFAULT.h)
    end
    if chat.loaded and chat.primaryContainer then
        chat.primaryContainer:PerformLayout()
    end
    ApplyText()
    ApplyBackground()
end

local function HookChat()
    chat = GAMEPAD_CHAT_SYSTEM
    -- With no controller chat, this name points at the keyboard chat instead.
    if not chat or chat == KEYBOARD_CHAT_SYSTEM or not chat.GetHUDElement then return false end
    hudElement = chat:GetHUDElement()
    if not hudElement or not GamepadChatContainer then return false end

    -- The game puts the window back at these moments, so ours goes on after.
    ZO_PostHook(hudElement, "RevertOffsetModifications", ApplyBox)
    ZO_PostHook(GamepadChatContainer, "LoadSettings", function(container)
        if container.control == chat.control then ApplyBox() end
    end)

    ZO_PostHook(GamepadChatContainer, "SetBackgroundColor", function(container)
        if container.control == chat.control then ApplyBackground() end
    end)

    -- The game can squeeze the window again whenever it lays out its tabs.
    ZO_PostHook(GamepadChatContainer, "CalculateConstraints", function(container)
        if container.control == chat.control then ApplyBox() end
    end)

    local gameFontString = chat.GetFontSizeString
    chat.GetFontSizeString = function(self, fontSize)
        local size = sv.enabled and ToText(sv) or 0
        if size > 0 then
            return tostring(size)
        end
        return gameFontString(self, fontSize)
    end
    return true
end

-----------------------------------------------------------------------
-- Editor
-----------------------------------------------------------------------

local editor = {}

local SAMPLE = table.concat({
    "|cC3F0C2[Guild 1] Ember: anyone up for a dungeon?|r",
    "|cFFFFFFZone: Fox: siege at Bruma, need help on the wall|r",
    "|c9FD8FFLuna whispers: on my way!|r",
    "|cFFE08AGroup: Moss: stack on crown and wait for the push|r",
    "|cFFFFFFSay: this is how big your chat text will be|r",
}, "\n")

local function Backdrop(parent, name, r, g, b, a, er, eg, eb, edge)
    local c = WINDOW_MANAGER:CreateControl(parent:GetName() .. name, parent, CT_BACKDROP)
    c:SetCenterColor(r, g, b, a)
    c:SetEdgeColor(er, eg, eb, 1)
    c:SetEdgeTexture("", 1, 1, edge)
    return c
end

local function Label(parent, name, font)
    local c = WINDOW_MANAGER:CreateControl(parent:GetName() .. name, parent, CT_LABEL)
    c:SetFont(font)
    return c
end

function editor:TextSize()
    return self.text > 0 and self.text or GetGamepadChatFontSize()
end

function editor:Refresh()
    local left, top = zo_round(self.left), zo_round(self.top)
    local w, h = zo_round(self.w), zo_round(self.h)
    self.box:ClearAnchors()
    self.box:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left - EDGE_LEFT, top - EDGE_TOP)
    self.box:SetDimensions(w + EDGE_LEFT, h + EDGE_TOP)

    self.box:SetCenterColor(0.05, 0.06, 0.1, 0.85 * sv.bg / 100)

    local size = self:TextSize()
    if size ~= self.shownSize then
        self.shownSize = size
        local font = string.format("$(GAMEPAD_MEDIUM_FONT)|%d|soft-shadow-thick", size)
        self.sample:SetFont(font)
        self.entryText:SetFont(font)
        self.entry:SetHeight(size + 18)
    end

    -- Keep the help panel on the opposite half of the screen from the chat.
    local _, rootH = GuiRoot:GetDimensions()
    local helpOnTop = top + h / 2 > rootH / 2
    if helpOnTop ~= self.helpOnTop then
        self.helpOnTop = helpOnTop
        self.help:ClearAnchors()
        if helpOnTop then
            self.help:SetAnchor(TOP, GuiRoot, TOP, 0, 60)
        else
            self.help:SetAnchor(BOTTOM, GuiRoot, BOTTOM, 0, -130)
        end
    end

    self.info:SetText(string.format("Width %d    Height %d    Text %d%s", w, h, size,
        self.text == 0 and " (game setting)" or ""))
end

function editor:Load(s)
    self.left, self.top, self.w, self.h = ToBox(s)
    self.text = ToText(s)
    self.baseText = s.text      -- before scaling
    self.scale = s.scale
    self.dpadHeld = 0
    self:Refresh()
end

function editor:Move(dx, dy)
    local rootW, rootH = GuiRoot:GetDimensions()
    self.left = zo_clamp(self.left + dx, EDGE_LEFT, rootW - self.w)
    self.top = zo_clamp(self.top + dy, EDGE_TOP, rootH - self.h)
end

-- Grows to the right and upwards. At a screen edge it grows the other way instead.
function editor:Resize(dw, dh)
    local rootW, rootH = GuiRoot:GetDimensions()
    local bottom = self.top + self.h
    self.w = zo_clamp(self.w + dw, MIN_W, zo_min(MAX_W, rootW - EDGE_LEFT))
    self.h = zo_clamp(self.h + dh, MIN_H, zo_min(MAX_H, rootH - EDGE_TOP))
    self.top = bottom - self.h
    self:Move(0, 0)
end

-- Gentle near the middle of the stick, quick at the edge.
local function Curve(v)
    return v * zo_abs(v)
end

local MOVE_SPEED, SIZE_SPEED, DPAD_SPEED = 900, 500, 60

function editor:UpdateDirectionalInput(deltaS)
    local dt = zo_min(deltaS or 0, 0.1)
    local mx, my = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    local sx, sy = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
    local px, py = DIRECTIONAL_INPUT:GetXY(ZO_DI_DPAD)
    local changed = false

    if mx ~= 0 or my ~= 0 then
        self:Move(Curve(mx) * MOVE_SPEED * dt, -Curve(my) * MOVE_SPEED * dt)
        changed = true
    end
    if sx ~= 0 or sy ~= 0 then
        self:Resize(Curve(sx) * SIZE_SPEED * dt, Curve(sy) * SIZE_SPEED * dt)
        changed = true
    end
    if px ~= 0 or py ~= 0 then
        -- One tap is one small step. Holding keeps it going.
        local step = 0
        if self.dpadHeld == 0 then
            step = 1
        elseif self.dpadHeld > 0.35 then
            step = DPAD_SPEED * dt
        end
        self.dpadHeld = self.dpadHeld + zo_max(dt, 0.001)
        if step > 0 then
            self:Move(px * step, -py * step)
            changed = true
        end
    else
        self.dpadHeld = 0
    end

    if changed then self:Refresh() end
end

function editor:ChangeText(step)
    self.text = zo_clamp(self:TextSize() + step, MIN_TEXT, MAX_TEXT)
    self.baseText = self.text * 100 / self.scale
    self:Refresh()
end

function editor:NextCorner()
    local rootW, rootH = GuiRoot:GetDimensions()
    local right, bottom = rootW - self.w, rootH - self.h
    local corners = {
        { EDGE_LEFT, EDGE_TOP }, { right, EDGE_TOP }, { right, bottom }, { EDGE_LEFT, bottom },
    }
    self.corner = (self.corner or 0) % #corners + 1
    self.left, self.top = corners[self.corner][1], corners[self.corner][2]
    self:Refresh()
end

function editor:Save()
    local w, h
    sv.x, sv.y, w, h = FromBox(self.left, self.top, self.w, self.h)
    -- Saved before scaling, so the scale slider still works afterwards.
    sv.scale = self.scale
    sv.w, sv.h = w * 100 / self.scale, h * 100 / self.scale
    sv.text = self.baseText
    sv.enabled = true
    Apply()
    PlaySound(SOUNDS.DIALOG_ACCEPT)
    SCENE_MANAGER:Hide(SCENE)
    chat:Maximize()
end

function editor:Build()
    if self.window then return end

    local window = WINDOW_MANAGER:CreateTopLevelWindow("ChatUIMoverWindow")
    window:SetAnchorFill(GuiRoot)
    window:SetHidden(true)
    window:SetDrawTier(DT_HIGH)
    self.window = window

    self.box = Backdrop(window, "Box", 0.05, 0.06, 0.1, 0.75, 0.56, 0.83, 1, 3)

    self.entry = Backdrop(self.box, "Entry", 0, 0, 0, 0.6, 0.4, 0.45, 0.55, 1)
    self.entry:SetAnchor(BOTTOMLEFT, self.box, BOTTOMLEFT, EDGE_LEFT, -13)
    self.entry:SetAnchor(BOTTOMRIGHT, self.box, BOTTOMRIGHT, -37, -13)

    self.entryText = Label(self.entry, "Text", "ZoFontGamepad22")
    self.entryText:SetAnchor(LEFT, self.entry, LEFT, 8, 0)
    self.entryText:SetText("Say:")

    self.sample = Label(self.box, "Sample", "ZoFontGamepad22")
    self.sample:SetAnchor(TOPLEFT, self.box, TOPLEFT, EDGE_LEFT + 4, 10)
    self.sample:SetAnchor(BOTTOMRIGHT, self.entry, TOPRIGHT, 0, -3)
    self.sample:SetVerticalAlignment(TEXT_ALIGN_BOTTOM)
    self.sample:SetText(SAMPLE)

    local help = Backdrop(window, "Help", 0.05, 0.06, 0.1, 0.85, 0.56, 0.83, 1, 3)
    self.help = help
    help:SetDimensions(760, 170)

    local title = Label(help, "Title", "ZoFontGamepadBold27")
    title:SetAnchor(TOP, help, TOP, 0, 14)
    title:SetColor(0.56, 0.83, 1, 1)
    title:SetText("CHAT UI MOVER")

    local how = Label(help, "How", "ZoFontGamepad22")
    how:SetAnchor(TOP, title, BOTTOM, 0, 8)
    how:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    how:SetText("Left stick: move     Right stick: size     D-pad: tiny moves")

    self.info = Label(help, "Info", "ZoFontGamepad27")
    self.info:SetAnchor(TOP, how, BOTTOM, 0, 10)

    self.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        { name = "Save", keybind = "UI_SHORTCUT_PRIMARY", callback = function() self:Save() end },
        { name = "Cancel", keybind = "UI_SHORTCUT_NEGATIVE", callback = function()
            PlaySound(SOUNDS.DIALOG_DECLINE)
            SCENE_MANAGER:Hide(SCENE)
        end },
        { name = "Next Corner", keybind = "UI_SHORTCUT_SECONDARY", callback = function() self:NextCorner() end },
        { name = "Game Default", keybind = "UI_SHORTCUT_TERTIARY", callback = function() self:Load(GAME_DEFAULT) end },
        { name = "Text Smaller", keybind = "UI_SHORTCUT_LEFT_SHOULDER", callback = function() self:ChangeText(-1) end },
        { name = "Text Bigger", keybind = "UI_SHORTCUT_RIGHT_SHOULDER", callback = function() self:ChangeText(1) end },
    }

    local scene = ZO_Scene:New(SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(window))
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            EVENT_MANAGER:UnregisterForUpdate(NAME .. "Preview")
            self.help:SetHidden(false)
            self.corner = nil
            self:Load(sv.enabled and sv or GAME_DEFAULT)
            KEYBIND_STRIP:RemoveDefaultExit()
            KEYBIND_STRIP:AddKeybindButtonGroup(self.keybinds)
            DIRECTIONAL_INPUT:Activate(self, window)
        elseif newState == SCENE_HIDING then
            DIRECTIONAL_INPUT:Deactivate(self)
            KEYBIND_STRIP:RemoveKeybindButtonGroup(self.keybinds)
            KEYBIND_STRIP:RestoreDefaultExit()
        end
    end)
end

local PREVIEW_TIMER = NAME .. "Preview"

local function StopPreviewTimer()
    EVENT_MANAGER:UnregisterForUpdate(PREVIEW_TIMER)
end

-- Shows the sample chat box over the settings menu, then hides it 3 seconds after the last change.
function editor:Preview()
    if not ready or not sv.enabled or not IsInGamepadPreferredMode() then return end
    self:Build()
    if SCENE_MANAGER:IsShowing(SCENE) then return end
    self:Load(sv)
    self.help:SetHidden(true)
    self.window:SetHidden(false)
    StopPreviewTimer()
    EVENT_MANAGER:RegisterForUpdate(PREVIEW_TIMER, 3000, function()
        StopPreviewTimer()
        if not SCENE_MANAGER:IsShowing(SCENE) then
            self.window:SetHidden(true)
        end
    end)
end

local function OpenEditor()
    if not ready then
        Msg("the controller chat window was not found, so there is nothing to move.")
        return
    end
    if not IsInGamepadPreferredMode() then
        Msg("this works on the controller chat window. Turn on gamepad mode first. In keyboard mode, drag the chat window with the mouse.")
        return
    end
    editor:Build()
    if not SCENE_MANAGER:IsShowing(SCENE) then
        SCENE_MANAGER:Push(SCENE)
    end
end

local function ResetAll()
    for key, value in pairs(GAME_DEFAULT) do
        sv[key] = value
    end
    Apply()
end

-----------------------------------------------------------------------
-- Settings page (only if a settings library is installed)
-----------------------------------------------------------------------

local function BuildSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end
    local page = LHAS:AddAddon("Chat UI Mover", { allowDefaults = true, allowRefresh = true })
    if not page then return end

    local function Off() return not sv.enabled end

    page:AddSetting({
        type = LHAS.ST_BUTTON,
        label = "Move and resize chat",
        tooltip = "Opens the editor. Left stick moves the chat, right stick changes its size.",
        buttonText = "Open",
        clickHandler = OpenEditor,
    })
    page:AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Use my chat layout",
        tooltip = "Off puts the chat back where the game has it. Your layout is kept.",
        default = IsConsoleUI(),
        getFunction = function() return sv.enabled end,
        setFunction = function(value) sv.enabled = value; Apply() end,
    })
    page:AddSetting({
        type = LHAS.ST_CHECKBOX,
        label = "Show chat on screen",
        tooltip = "This is the game's own setting. If it is off, no chat window shows while you play.",
        default = true,
        getFunction = function()
            return GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_GAMEPAD_CHAT_HUD_ENABLED)
        end,
        setFunction = function(value)
            SetSetting(SETTING_TYPE_UI, UI_SETTING_GAMEPAD_CHAT_HUD_ENABLED, value and "true" or "false")
        end,
    })

    local function Changed()
        Apply()
        editor:Preview()
    end

    local function Slider(label, tooltip, key, min, max, step, unit)
        page:AddSetting({
            type = LHAS.ST_SLIDER,
            label = label,
            tooltip = tooltip,
            min = min, max = max, step = step, format = "%d", unit = unit,
            default = GAME_DEFAULT[key],
            disable = Off,
            getFunction = function() return zo_round(sv[key]) end,
            setFunction = function(value) sv[key] = zo_round(value); Changed() end,
        })
    end

    page:AddSetting({ type = LHAS.ST_SECTION, label = "Scale and size" })
    Slider("Overall scale", "Makes the window and its text bigger or smaller together.", "scale", MIN_SCALE, MAX_SCALE, 5, "%")
    Slider("Width", "How wide the chat window is, before scaling.", "w", MIN_W, MAX_W, 10)
    Slider("Height", "How tall the chat window is, before scaling.", "h", MIN_H, MAX_H, 10)

    page:AddSetting({
        type = LHAS.ST_SLIDER,
        label = "Text size",
        tooltip = "Before scaling. The lowest setting uses the game's own chat text size.",
        min = MIN_TEXT - 1, max = MAX_TEXT, step = 1, format = "%d",
        default = MIN_TEXT - 1,
        disable = Off,
        getFunction = function() return sv.text > 0 and zo_round(sv.text) or MIN_TEXT - 1 end,
        setFunction = function(value)
            value = zo_round(value)
            sv.text = value >= MIN_TEXT and value or 0
            Changed()
        end,
    })

    page:AddSetting({ type = LHAS.ST_SECTION, label = "Position and look" })

    -- 0% is the left or top edge, 100% is the right or bottom edge.
    local function GetPercent(s, vertical)
        local left, top, w, h = ToBox(s)
        local rootW, rootH = GuiRoot:GetDimensions()
        if vertical then
            return zo_round((top - EDGE_TOP) * 100 / zo_max(rootH - h - EDGE_TOP, 1))
        end
        return zo_round((left - EDGE_LEFT) * 100 / zo_max(rootW - w - EDGE_LEFT, 1))
    end

    local function PositionSlider(label, tooltip, vertical)
        page:AddSetting({
            type = LHAS.ST_SLIDER,
            label = label,
            tooltip = tooltip,
            min = 0, max = 100, step = 1, format = "%d", unit = "%",
            default = GetPercent(GAME_DEFAULT, vertical),
            disable = Off,
            getFunction = function() return GetPercent(sv, vertical) end,
            setFunction = function(value)
                local left, top, w, h = ToBox(sv)
                local rootW, rootH = GuiRoot:GetDimensions()
                if vertical then
                    top = EDGE_TOP + (rootH - h - EDGE_TOP) * value / 100
                else
                    left = EDGE_LEFT + (rootW - w - EDGE_LEFT) * value / 100
                end
                sv.x, sv.y = FromBox(left, top, w, h)
                Changed()
            end,
        })
    end
    PositionSlider("Left / right", "0 is the left side of the screen, 100 is the right side.", false)
    PositionSlider("Up / down", "0 is the top of the screen, 100 is the bottom.", true)
    Slider("Background strength", "How dark the box behind the text is. 0 is fully see-through.", "bg", 0, 100, 5, "%")

    page:AddSetting({
        type = LHAS.ST_BUTTON,
        label = "Reset chat",
        tooltip = "Puts the position, scale, size, text and background back to the game's default.",
        buttonText = "Reset",
        clickHandler = function()
            ResetAll()
            if page.UpdateControls then page:UpdateControls() end
        end,
    })
end

-----------------------------------------------------------------------
-- Start
-----------------------------------------------------------------------

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    -- On PC the game has its own HUD editor, so leave chat alone there until a layout is saved.
    local defaults = { enabled = IsConsoleUI() }
    for key, value in pairs(GAME_DEFAULT) do
        defaults[key] = value
    end
    sv = ZO_SavedVars:NewAccountWide("ChatUIMoverSV", 1, nil, defaults)

    ready = HookChat()
    BuildSettings()

    SLASH_COMMANDS["/chatmove"] = function()
        -- Let the typing box close before the editor opens.
        zo_callLater(OpenEditor, 200)
    end
    SLASH_COMMANDS["/chatscale"] = function(text)
        local value = tonumber(text)
        if not value then
            Msg("type a number from 50 to 200, like /chatscale 120.")
            return
        end
        sv.scale = zo_clamp(zo_round(value), MIN_SCALE, MAX_SCALE)
        sv.enabled = true
        Apply()
        Msg("scale is now " .. sv.scale .. "%.")
    end
    SLASH_COMMANDS["/chatreset"] = function()
        ResetAll()
        Msg("chat is back to the game's default.")
    end

    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
        Apply()
    end)
end)
