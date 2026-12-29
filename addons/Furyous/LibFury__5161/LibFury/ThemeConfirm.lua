-- Confirm pop-up: a title, a text, a button that does it and Cancel. Nothing that reloads the UI, logs out or
-- can't be undone runs without one.

local L = LibFury
local Inner = L.inner

local CONFIRM_W, CONFIRM_PAD = 460, 20

local function ConfirmYes(dialog)
    dialog.data.onYes()
end
local function ConfirmNo(dialog)
    if dialog.data.onNo then dialog.data.onNo() end
end

-- The game's own pop-up, for gamepad mode.
Inner.AddPart(function(_, K)
    local confirmNames, confirmCount = {}, 0
    local CONFIRM_PREFIX = "FURY_" .. string.upper((string.gsub(K.CHAT, " ", ""))) .. "_CONFIRM"

    local function GameConfirm(title, text, yes, onYes, onNo)
        local name = confirmNames[yes]
        if not name then
            -- one dialog per button text, made the first time it is needed
            confirmCount = confirmCount + 1
            name = CONFIRM_PREFIX .. confirmCount
            confirmNames[yes] = name
            ZO_Dialogs_RegisterCustomDialog(name, {
                gamepadInfo = { dialogType = GAMEPAD_DIALOGS.BASIC },
                title = { text = "<<1>>" },
                mainText = { text = "<<1>>" },
                buttons = {
                    { text = yes, callback = ConfirmYes },
                    { text = SI_DIALOG_CANCEL, callback = ConfirmNo },
                },
            })
        end
        ZO_Dialogs_ShowDialog(name, { onYes = onYes, onNo = onNo }, {
            titleParams = { title },
            mainTextParams = { text },
        })
    end
    K.GameConfirm = GameConfirm
end)

-- The title and the text.
local function DrawConfirm(T, win, name)
    local title = WINDOW_MANAGER:CreateControl(name .. "Title", win, CT_LABEL)
    title:SetFont(T.FONT_SECTION)
    title:SetWidth(CONFIRM_W - 2 * CONFIRM_PAD)
    T.Paint(title, T.TEXT)
    title:SetAnchor(TOPLEFT, win, TOPLEFT, CONFIRM_PAD, 16)
    local text = WINDOW_MANAGER:CreateControl(name .. "Text", win, CT_LABEL)
    text:SetFont(T.FONT_BODY)
    text:SetWidth(CONFIRM_W - 2 * CONFIRM_PAD)
    T.Paint(text, T.SUB)
    text:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 10)
    return title, text
end

Inner.AddPart(function(T, K)
    local ADDON_NAME = K.ADDON_NAME
    local confirm   -- the window, made the first time it is needed

    -- While a pop-up is open, the pointer is put back whenever something else turned it off.
    local CONFIRM_CURSOR = ADDON_NAME .. "ConfirmCursor"
    local function ConfirmCursorOn()
        if not IsGameCameraUIModeActive() then SetGameCameraUIMode(true) end
    end
    local function ConfirmKeepCursor(on)
        EVENT_MANAGER:UnregisterForUpdate(CONFIRM_CURSOR)
        if not on then return end
        ConfirmCursorOn()
        EVENT_MANAGER:RegisterForUpdate(CONFIRM_CURSOR, 250, ConfirmCursorOn)
    end

    local function ConfirmAnswer(isYes)
        local job = confirm.job
        confirm.job = nil
        ConfirmKeepCursor(false)
        confirm.win:SetHidden(true)
        T.HideTip()
        if not job then return end
        if isYes then
            job.onYes()
        elseif job.onNo then
            job.onNo()
        end
        -- T.Confirm turns the cursor on itself, so it puts it away again, unless a window or a menu
        -- screen is open.
        T.BackToGame()
    end

    local function ConfirmWindow()
        if confirm then return confirm end
        local name = ADDON_NAME .. "FuryConfirm"
        local win = T.PopupWindow(name, CONFIRM_W, -80)
        local title, text = DrawConfirm(T, win, name)

        local yes = T.Button(name .. "Yes", win, "", function() ConfirmAnswer(true) end, GetString(SI_LIBFURY_DO_IT_ENTER), "main")
        yes:SetDimensions(150, 30)
        yes:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -CONFIRM_PAD, -16)
        local no = T.Button(name .. "No", win, GetString(SI_DIALOG_CANCEL), function() ConfirmAnswer(false) end,
            GetString(SI_LIBFURY_CANCEL_AND_CHANGE_NOTHING_ESC))
        no:SetDimensions(120, 30)
        no:SetAnchor(RIGHT, yes, LEFT, -10, 0)

        -- Enter and Esc: an invisible text box holds the keyboard while the pop-up is open.
        local keys = T.KeyCatcher(name .. "Keys", win, function() ConfirmAnswer(true) end, function() ConfirmAnswer(false) end)

        confirm = { win = win, title = title, text = text, yes = yes, no = no, keys = keys }
        T.FadeIn(win)
        return confirm
    end

    -- True while a Fury pop-up waits for an answer. Only added.
    function T.ConfirmOpen()
        return confirm ~= nil and confirm.job ~= nil
    end
    K.ConfirmWindow, K.ConfirmKeepCursor = ConfirmWindow, ConfirmKeepCursor
end)

Inner.AddPart(function(T, K)
    local GameConfirm, ConfirmWindow, ConfirmKeepCursor = K.GameConfirm, K.ConfirmWindow, K.ConfirmKeepCursor

    -- A question that comes up by itself in a fight (you are not in cursor mode) waits for the end of
    -- the fight, so it never takes the mouse and keyboard away mid-fight. One that you asked for with
    -- a click shows at once, as before. A newer waiting question replaces an older one.
    local CONFIRM_WAIT = K.ADDON_NAME .. "ConfirmWait"
    local confirmWaiting = nil
    local function ConfirmAfterFight(_, inCombat)
        if inCombat or not confirmWaiting then return end
        EVENT_MANAGER:UnregisterForEvent(CONFIRM_WAIT, EVENT_PLAYER_COMBAT_STATE)
        local w = confirmWaiting
        confirmWaiting = nil
        T.Confirm(w.title, w.text, w.yes, w.onYes, w.onNo, w.kind)
    end

    -- `yes` is the text on the first button (default "Confirm"); onNo is optional and runs on Cancel.
    function T.Confirm(title, text, yes, onYes, onNo, kind)
        yes = yes or GetString(SI_DIALOG_CONFIRM)
        if IsUnitInCombat("player") and not IsGameCameraUIModeActive() then
            if confirmWaiting then
                if confirmWaiting.onNo then confirmWaiting.onNo() end
            else
                EVENT_MANAGER:RegisterForEvent(CONFIRM_WAIT, EVENT_PLAYER_COMBAT_STATE, ConfirmAfterFight)
            end
            confirmWaiting = { title = title, text = text, yes = yes, onYes = onYes, onNo = onNo, kind = kind }
            return
        end
        if IsInGamepadPreferredMode() then
            GameConfirm(title, text, yes, onYes, onNo)
            return
        end
        local c = ConfirmWindow()
        if c.job and c.job.onNo then c.job.onNo() end   -- a newer question replaces an open one
        c.job = { onYes = onYes, onNo = onNo }
        c.title:SetText(title)
        c.text:SetText(L:Scrub(text))
        c.yes:SetText(yes)
        T.SkinButton(c.yes, kind == "danger" and "danger" or "main")
        -- Kind "info" is a message with one button; Esc closes it too. Only added: every other kind is
        -- as before.
        c.no:SetHidden(kind == "info")
        c.win:SetHeight(16 + c.title:GetTextHeight() + 10 + c.text:GetTextHeight() + 22 + 30 + 16)
        c.win:SetHidden(false)
        ConfirmKeepCursor(true)
        -- The keyboard only for a pop-up the player just asked for (L.AskedFor).
        if L.AskedFor() then c.keys:TakeFocus() end
    end
end)
