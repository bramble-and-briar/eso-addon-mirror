local F=FrameSpikeHUD
local LAYER="FrameSpikeHUD_Move"
function F.StopMove(save)
    local move=F.moving
    if not move then return end
    F.moving=nil
    EVENT_MANAGER:UnregisterForUpdate(F.name.."Move")
    if IsActionLayerActiveByName(LAYER) then RemoveActionLayerByName(LAYER) end
    if SetGamepadRightStickConsumedByUI then SetGamepadRightStickConsumedByUI(false) end
    if not save then F.saved.x,F.saved.y=move.x,move.y end
    F.saved.enabled=move.enabled
    F.Pause();F.ApplyPosition();F.Render(GetFrameTimeMilliseconds())
end
function F.MoveTick()
    local move=F.moving
    if not move then return end
    local now=GetFrameTimeMilliseconds()
    if IsUnitInCombat("player") then F.StopMove(false);return end
    local dt=math.min(.05,math.max(0,now-move.last)/1000);move.last=now
    -- Same console helpers and per-frame consumption as LibCombatAlerts' mover.
    local x=ZO_Gamepad_GetRightStickEasedX and ZO_Gamepad_GetRightStickEasedX()
        or (GetGamepadRightStickX and GetGamepadRightStickX(GAMEPAD_INCLUDE_DEADZONE)) or 0
    local y=ZO_Gamepad_GetRightStickEasedY and ZO_Gamepad_GetRightStickEasedY()
        or (GetGamepadRightStickY and GetGamepadRightStickY(GAMEPAD_INCLUDE_DEADZONE)) or 0
    if SetGamepadRightStickConsumedByUI then SetGamepadRightStickConsumedByUI(true) end
    if math.abs(x)>.02 or math.abs(y)>.02 then
        local width,height=GuiRoot:GetWidth(),GuiRoot:GetHeight()
        local maxX=math.max(0,(width-560*F.saved.scale/100)/width)
        local maxY=math.max(0,(height-322*F.saved.scale/100)/height)
        F.saved.x=math.max(0,math.min(maxX,F.saved.x+x*500*dt/width))
        F.saved.y=math.max(0,math.min(maxY,F.saved.y-y*500*dt/height))
        move.input=now;F.ApplyPosition()
    end
    F.Render(now)
    if now-move.input>=3000 then F.StopMove(true) end
end
function F.StartMove()
    if IsUnitInCombat("player") then d("Frame Spike HUD: Move UI bitte ausserhalb des Kampfes starten.");return end
    if not ((ZO_Gamepad_GetRightStickEasedX and ZO_Gamepad_GetRightStickEasedY)
        or (GetGamepadRightStickX and GetGamepadRightStickY)) then
        d("Frame Spike HUD: Rechter Stick ist auf diesem Client nicht verfuegbar.");return
    end
    if F.moving then F.StopMove(true) end
    local now=GetFrameTimeMilliseconds()
    F.moving={x=F.saved.x,y=F.saved.y,enabled=F.saved.enabled,last=now,input=now}
    F.saved.enabled=true;F.Pause()
    -- Remain in the current settings/HUD scene. No transition race or camera change.
    PushActionLayerByName(LAYER)
    EVENT_MANAGER:RegisterForUpdate(F.name.."Move",0,F.MoveTick)
    F.Render(now)
end
