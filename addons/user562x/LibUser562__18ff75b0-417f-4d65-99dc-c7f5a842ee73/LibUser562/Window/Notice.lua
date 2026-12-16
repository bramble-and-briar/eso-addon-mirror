local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local SCENE_PREFIX = P.SCENE_PREFIX
local PANE_CENTER = P.PANE_CENTER
local HEADER_EDGE = P.HEADER_EDGE
local DEFAULT_OPACITY = P.DEFAULT_OPACITY
local FRAME_WIDTH = P.FRAME_WIDTH
local FRAME_TOP = P.FRAME_TOP
local FRAME_SIDE_MARGIN = P.FRAME_SIDE_MARGIN
local FRAME_FOOTER_GAP = P.FRAME_FOOTER_GAP
local PANE_TOP = P.PANE_TOP
local PANE_MIN_HEIGHT = P.PANE_MIN_HEIGHT
local COLOR_DC = P.COLOR_DC
local COLOR_AD = P.COLOR_AD
local COLOR_EP = P.COLOR_EP
local GamepadFont = P.GamepadFont
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local PANE_CORNER = P.PANE_CORNER
local STRIP_CORNER = P.STRIP_CORNER
local LiftContent = P.LiftContent
local SetBoxColors = P.SetBoxColors
local Panel = P.Panel

--------------------------------------------------
-- Notice
--------------------------------------------------
local function SetupNotice()
    local NOTICE_SCENE   = SCENE_PREFIX .. "Notice"
    local NOTICE_UPDATE  = SCENE_PREFIX .. "NoticeWait"
    local NOTICE_WAIT_MS = 1500
    local NOTICE_BACK_MS = 100
    local NOTICE_LOCK    = SCENE_PREFIX .. "NoticeLock"
    local NOTICE_LOCK_MS = 250
    local NOTICE_GAP     = 36
    local NOTICE_MARGIN  = 40
    local NOTICE_SIZES   = { 48, 45, 42, 40, 38, 36, 34, 32, 30, 28, 26 }
    local HEADING_RATIO  = 1.5

    local queue = {}
    local current
    local scene
    local keybinds
    local keybindsAdded = false
    local unlockAt = 0
    local frameColor = { 1, 1, 1 }

    local function NoticeColors(menu)
        local custom = menu and Resolve(menu.frameColor)
        if type(custom) == "table" then
            frameColor[1] = custom.r or custom[1] or 1
            frameColor[2] = custom.g or custom[2] or 1
            frameColor[3] = custom.b or custom[3] or 1
            return frameColor, frameColor, frameColor, frameColor
        end
        return COLOR_DC, COLOR_AD, COLOR_EP, HEADER_EDGE
    end

    local function NoticeAlpha(menu)
        local pct = tonumber(menu and Resolve(menu.windowOpacity)) or DEFAULT_OPACITY
        if pct < 0 then pct = 0 elseif pct > 100 then pct = 100 end
        return pct / 100
    end

    local function NoticePane(control, color, alpha)
        SetBoxColors(control, PANE_CORNER,
            PANE_CENTER[1], PANE_CENTER[2], PANE_CENTER[3], alpha,
            color[1], color[2], color[3], 1)
    end

    local function LayoutNotice()
        local frame = LibUser562_NoticeFrame
        local body = LibUser562_NoticeFrameBody
        local rootW, rootH = GuiRoot:GetDimensions()
        if type(rootW) ~= "number" or rootW <= 0 then rootW = 1920 end
        if type(rootH) ~= "number" or rootH <= 0 then rootH = 1080 end
        local availW = rootW - FRAME_SIDE_MARGIN * 2
        local footer = (tonumber(ZO_KEYBIND_STRIP_GAMEPAD_VISUAL_HEIGHT) or 125) + FRAME_FOOTER_GAP
        local availH = rootH - FRAME_TOP - footer
        local scale = 1
        if availW < FRAME_WIDTH then scale = availW / FRAME_WIDTH end
        if availH < (PANE_TOP + PANE_MIN_HEIGHT) * scale then
            scale = availH / (PANE_TOP + PANE_MIN_HEIGHT)
        end
        local frameH = availH / scale
        local paneH = frameH - PANE_TOP
        frame:SetScale(scale)
        frame:SetDimensions(FRAME_WIDTH, frameH)
        body:SetHeight(paneH)

        local heading = LibUser562_NoticeFrameBodyHeading
        local text = LibUser562_NoticeFrameBodyText
        local hasHeading = heading:GetText() ~= ""
        local room = paneH - NOTICE_MARGIN * 2
        local gap = hasHeading and NOTICE_GAP or 0
        local total
        for i = 1, #NOTICE_SIZES do
            local size = NOTICE_SIZES[i]
            heading:SetFont(GamepadFont(math.floor(size * HEADING_RATIO + 0.5)))
            text:SetFont(GamepadFont(size))
            local headingH = hasHeading and heading:GetTextHeight() or 0
            total = headingH + gap + text:GetTextHeight()
            if total <= room then break end
        end
        local top = (paneH - total) / 2
        if top < NOTICE_MARGIN then top = NOTICE_MARGIN end
        heading:ClearAnchors()
        heading:SetAnchor(TOP, body, TOP, 0, top)
        text:ClearAnchors()
        text:SetAnchor(TOP, heading, BOTTOM, 0, gap)
    end

    local function FillNotice(info)
        local menu = info.menu or {}
        local title = info.title ~= nil and ResolveText(info.title) or ResolveText(menu.title)
        local version = info.version ~= nil and ResolveText(info.version) or ResolveText(menu.version)
        local author = info.author ~= nil and ResolveText(info.author) or ResolveText(menu.author)
        LibUser562_NoticeFrameHeaderTitle:SetText(title)
        LibUser562_NoticeFrameHeaderVersion:SetText(version ~= "" and ("Version " .. version) or "")
        LibUser562_NoticeFrameHeaderAuthor:SetText(author)
        LibUser562_NoticeFrameHeaderAuthorTitle:SetHidden(author == "")
        LibUser562_NoticeFrameBodyHeading:SetText(ResolveText(info.heading))
        LibUser562_NoticeFrameBodyText:SetText(ResolveText(info.text))

        local left, middle, right, header = NoticeColors(menu)
        local alpha = NoticeAlpha(menu)
        NoticePane(LibUser562_NoticeFrameHeader, header, alpha)
        NoticePane(LibUser562_NoticeFrameBody, header, alpha)
        local strips = { LibUser562_NoticeFrameStripDC, LibUser562_NoticeFrameStripAD, LibUser562_NoticeFrameStripEP }
        local colors = { left, middle, right }
        for i = 1, #strips do
            local color = colors[i]
            SetBoxColors(strips[i], STRIP_CORNER, color[1], color[2], color[3], 1, 0, 0, 0, 0)
        end
        local root = LibUser562_Notice
        for i = 1, root:GetNumChildren() do
            LiftContent(root:GetChild(i))
        end
        LayoutNotice()
    end

    local function LockLeft()
        local left = unlockAt - GetFrameTimeMilliseconds()
        if left <= 0 then return 0 end
        return math.ceil(left / 1000)
    end

    local function StopLock()
        EVENT_MANAGER:UnregisterForUpdate(NOTICE_LOCK)
    end

    local function TickLock()
        if keybindsAdded then KEYBIND_STRIP:UpdateKeybindButtonGroup(keybinds) end
        if LockLeft() <= 0 then StopLock() end
    end

    local function StartLock(info)
        StopLock()
        local seconds = tonumber(info and info.delay) or 0
        if seconds <= 0 then
            unlockAt = 0
            return
        end
        unlockAt = GetFrameTimeMilliseconds() + seconds * 1000
        EVENT_MANAGER:RegisterForUpdate(NOTICE_LOCK, NOTICE_LOCK_MS, TickLock)
    end

    local function CloseNotice()
        if LockLeft() > 0 then return end
        if scene and scene:IsShowing() then
            SCENE_MANAGER:Hide(NOTICE_SCENE)
        end
    end

    local function OkText()
        local left = LockLeft()
        if left > 0 then return GetString(SI_OK) .. " (" .. left .. ")" end
        return GetString(SI_OK)
    end

    local function Unlocked()
        return LockLeft() <= 0
    end

    local function CanShowNotice()
        if not SCENE_MANAGER then return false end
        if IsUnitInCombat("player") or IsUnitDead("player") then return false end
        if SCENE_MANAGER:GetNextScene() then return false end
        if SCENE_MANAGER:IsSceneOnStack(NOTICE_SCENE) then return false end
        local active = SCENE_MANAGER:GetCurrentScene()
        if not active then return false end
        local name = active:GetName()
        if name ~= "hud" and name ~= "hudui" then return false end
        return active:GetState() == SCENE_SHOWN
    end

    local function StopWaiting()
        EVENT_MANAGER:UnregisterForUpdate(NOTICE_UPDATE)
    end

    local function TryShowNotice()
        if current or #queue == 0 then
            if #queue == 0 then StopWaiting() end
            return
        end
        if not CanShowNotice() then return end
        current = table.remove(queue, 1)
        if #queue == 0 then StopWaiting() end
        SCENE_MANAGER:Push(NOTICE_SCENE)
    end

    local function StartWaiting(ms)
        EVENT_MANAGER:UnregisterForUpdate(NOTICE_UPDATE)
        EVENT_MANAGER:RegisterForUpdate(NOTICE_UPDATE, ms or NOTICE_WAIT_MS, TryShowNotice)
    end

    local function EnsureNoticeScene()
        if scene then return true end
        if not (LibUser562_Notice and SCENE_MANAGER and ZO_Scene) then return false end
        keybinds = {
            alignment = KEYBIND_STRIP_ALIGN_CENTER,
            {
                name     = OkText,
                keybind  = "UI_SHORTCUT_PRIMARY",
                enabled  = Unlocked,
                callback = CloseNotice,
            },
            {
                name     = GetString(SI_GAMEPAD_BACK_OPTION),
                keybind  = "UI_SHORTCUT_NEGATIVE",
                ethereal = true,
                callback = function()
                    if current and current.onlyConfirm then return end
                    CloseNotice()
                end,
            },
        }
        scene = SCENE_MANAGER:GetScene(NOTICE_SCENE) or ZO_Scene:New(NOTICE_SCENE, SCENE_MANAGER)
        scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
        scene:AddFragmentGroup(FRAGMENT_GROUP.FRAME_TARGET_GAMEPAD_OPTIONS)
        scene:AddFragment(MINIMIZE_CHAT_FRAGMENT)
        scene:AddFragment(GAMEPAD_MENU_SOUND_FRAGMENT)
        scene:AddFragment(ZO_FadeSceneFragment:New(LibUser562_Notice))
        scene:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_SHOWING then
                if not current and #queue > 0 then
                    current = table.remove(queue, 1)
                    if #queue == 0 then StopWaiting() end
                end
                if current then pcall(FillNotice, current) end
                StartLock(current)
                if not keybindsAdded then
                    KEYBIND_STRIP:AddKeybindButtonGroup(keybinds)
                    keybindsAdded = true
                end
            elseif newState == SCENE_SHOWN then
                if not current then SCENE_MANAGER:Hide(NOTICE_SCENE) end
            elseif newState == SCENE_HIDING then
                if keybindsAdded then
                    KEYBIND_STRIP:RemoveKeybindButtonGroup(keybinds)
                    keybindsAdded = false
                end
            elseif newState == SCENE_HIDDEN then
                local done = current
                local early = LockLeft() > 0
                current = nil
                StopLock()
                unlockAt = 0
                if early and done then
                    table.insert(queue, 1, done)
                    StartWaiting(NOTICE_BACK_MS)
                    return
                elseif done and type(done.onClose) == "function" then
                    pcall(done.onClose)
                end
                if #queue > 0 then StartWaiting() end
            end
        end)
        return true
    end

    function L:ShowNotice(info)
        if type(info) ~= "table" then return false end
        if not EnsureNoticeScene() then return false end
        if info.now and not current and SCENE_MANAGER and not SCENE_MANAGER:IsSceneOnStack(NOTICE_SCENE) then
            current = info
            SCENE_MANAGER:Push(NOTICE_SCENE)
            return true
        end
        queue[#queue + 1] = info
        StartWaiting()
        return true
    end

    function Panel:ShowNotice(info)
        if type(info) ~= "table" then return false end
        info.menu = info.menu or self.menu
        return L:ShowNotice(info)
    end
end
SetupNotice()
