-- Isolated adaptation of EldenRingUI's alert hiding.
-- The original disables ZO_AlertTextNotification entirely. Instead, suppress
-- only routine cooldown/busy TEXT through ESO's native alert handler table.
-- Preserve original handler results (including audio) for all other messages.
MyUIMover.Register(function()
    local M=MyUIMover
    -- The gamepad alert container is separate from the keyboard notification
    -- container, center-screen announcements, and the notification list.
    local suppressedControl,originalAlpha
    function M.ApplyGamepadAlertVisibility()
        local control=rawget(_G,"ZO_AlertTextNotificationGamepad")
        local hide=M.Vars.HideGamepadAlerts==true and M.IsGamepad()
        if suppressedControl and (not hide or suppressedControl~=control) then
            suppressedControl:SetAlpha(originalAlpha)
            suppressedControl,originalAlpha=nil,nil
        end
        if not hide or not control or not control.GetAlpha or not control.SetAlpha then return end
        if suppressedControl~=control then
            originalAlpha=control:GetAlpha()
            suppressedControl=control
        end
        if control:GetAlpha()~=0 then control:SetAlpha(0) end
    end
    M.extraOptions[#M.extraOptions+1]={
        type="checkbox", name="Hide Gamepad Alerts",
        tooltip="Hide the base-game text alerts in the upper-right gamepad HUD. Alert sounds, Samurai alerts and center-screen announcements are unaffected.",
        getFunc=function() return M.Vars.HideGamepadAlerts==true end,
        setFunc=function(value)
            M.Vars.HideGamepadAlerts=value==true
            M.ApplyGamepadAlertVisibility()
        end,
        default=false,
    }
    M.ApplyGamepadAlertVisibility()

    if type(ZO_AlertText_GetHandlers)~="function" then return end
    local handlers=ZO_AlertText_GetHandlers()
    if type(handlers)~="table" then return end
    local function filter(event,shouldHide)
        if event==nil or type(handlers[event])~="function" then return end
        local original=handlers[event]
        handlers[event]=function(...)
            if shouldHide(...) then
                local category,_,sound=original(...)
                return category,nil,sound
            end
            return original(...)
        end
    end
    filter(EVENT_ITEM_ON_COOLDOWN,function() return true end)
    filter(EVENT_COMBAT_EVENT,function(result)
        return result~=nil and (result==ACTION_RESULT_ABILITY_ON_COOLDOWN or result==ACTION_RESULT_BUSY)
    end)
    filter(EVENT_COLLECTIBLE_USE_RESULT,function(result)
        return result~=nil and result==COLLECTIBLE_USAGE_BLOCK_REASON_ON_COOLDOWN
    end)
    filter(EVENT_UI_ERROR,function(stringId)
        return stringId~=nil and stringId==SI_ITEM_FORMAT_STR_ON_COOLDOWN
    end)
end)
