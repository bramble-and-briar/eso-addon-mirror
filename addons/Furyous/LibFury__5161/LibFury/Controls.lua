-- The handlers of LibFury's own control templates (Gear.xml): grips, buttons and rows. They come with the
-- template, so a control in a long list needs no SetHandler call of its own.

local L = LibFury

-- Called by the grip template (Gear.xml, LibFuryGrip) for the strips a resizable window is dragged by
-- (T.Resizable). What a grip resizes is kept on the grip itself.
L.Grip = {}

function L.Grip.Enter(grip)
    WINDOW_MANAGER:SetMouseCursor(_G[grip.furyCursor])
end

function L.Grip.Exit(grip)
    if not grip.furyHandle.grip then WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
end

function L.Grip.Down(grip, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    grip.furyHandle.gripStart(grip.furySx, grip.furySy, grip.furyCursor)
end

function L.Grip.Up(grip, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    grip.furyHandle.gripStop()
end

-- Called by the button template (Gear.xml, LibFuryButton), so a T.Button needs no SetHandler call.
-- What the button does is kept on it: furyEnter/furyExit/furyShown from the skin, and in furyOwn
-- the handlers its owner set.
L.Btn = {}
local BTN_OWN = { OnClicked = true, OnMouseEnter = true, OnMouseExit = true }

function L.Btn.Enter(button)
    if button.furyEnter then button.furyEnter(button) end
    local own = button.furyOwn.OnMouseEnter
    if own then own(button) end
end

function L.Btn.Exit(button)
    if button.furyExit then button.furyExit(button) end
    local own = button.furyOwn.OnMouseExit
    if own then own(button) end
end

function L.Btn.Click(button, mouseButton)
    local own = button.furyOwn.OnClicked
    if own then own(button, mouseButton) end
end

function L.Btn.Shown(button)
    if button.furyShown then button.furyShown(button) end
end

-- A template button's own SetHandler and GetHandler: the three handlers above are kept in furyOwn
-- (no game call); every other handler, and any named one, goes to the game as before.
function L.Btn.SetHandler(button, event, fn, name, ...)
    if name == nil and BTN_OWN[event] then
        button.furyOwn[event] = fn
        return
    end
    return button.furyGameSet(button, event, fn, name, ...)
end

function L.Btn.GetHandler(button, event, name)
    if name == nil and BTN_OWN[event] then return button.furyOwn[event] end
    return button.furyGameGet(button, event, name)
end

-- Controls made from the LibFuryOn templates (L.Make): their mouse handlers come with the template and call
-- the functions in control.furyOn, so giving a control in a list its handlers is no game call.
L.OWN_EVENTS = { OnClicked = true, OnMouseEnter = true, OnMouseExit = true, OnMouseUp = true, OnMouseWheel = true, OnMouseDown = true,
    OnEffectivelyShown = true, OnEffectivelyHidden = true }

function L.Own(control, event, ...)
    local fn = control.furyOn[event]
    if fn then return fn(control, ...) end
end

function L.OwnSetHandler(control, event, fn, name, ...)
    if name == nil and L.OWN_EVENTS[event] then
        control.furyOn[event] = fn
        return
    end
    return control.furyGameSet(control, event, fn, name, ...)
end

function L.OwnGetHandler(control, event, name)
    if name == nil and L.OWN_EVENTS[event] then return control.furyOn[event] end
    return control.furyGameGet(control, event, name)
end

-- A new control from a LibFuryOn template. kind: "Button", "DefaultButton" (the game's button), "Label",
-- "Texture" or "Control", "Wheel" before Label or Control for the mouse wheel too, "DragControl" for mouse down
-- and hidden. own: its handlers, { OnClicked = fn, ... }.
function L.Make(name, parent, kind, own)
    local control = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, "LibFuryOn" .. kind)
    control.furyOn = own or {}
    control.furyGameSet, control.furyGameGet = control.SetHandler, control.GetHandler
    control.SetHandler, control.GetHandler = L.OwnSetHandler, L.OwnGetHandler
    return control
end
