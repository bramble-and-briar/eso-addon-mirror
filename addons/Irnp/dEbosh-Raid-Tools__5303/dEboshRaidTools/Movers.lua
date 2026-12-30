-- One switch that unlocks every window of the addon and locks them again. Not saved:
-- after /reloadui everything is locked.
local RT = RaidTools
local movers, handles = {}, 0
RT.unlocked = false

-- set(value) unlocks or locks one window; when() tells if the window is in use (optional).
-- Modules that are switched off never get here.
function RT.AddMover(set, when) movers[#movers + 1] = { set = set, when = when } end

function RT.SetUnlocked(value)
    if value == RT.unlocked then return end
    RT.unlocked = value
    for _, mover in ipairs(movers) do
        if value then
            mover.active = not mover.when or mover.when()
            if mover.active then mover.set(true) end
        elseif mover.active then
            mover.active = false
            mover.set(false)
        end
    end
end

-- a window taken off its scenes stays visible over the settings menu
function RT.Detach(window, fragment, value, scenes)
    scenes = scenes or { HUD_SCENE, HUD_UI_SCENE }
    local showing = false
    for _, scene in ipairs(scenes) do
        if value then scene:RemoveFragment(fragment) else scene:AddFragment(fragment) end
        showing = showing or scene:IsShowing()
    end
    window:SetHidden(not value and not showing)
end

-- For things without a window of their own: a frame that is dragged instead.
-- read() returns the offset from the screen centre and the size, write(x, y) saves the new offset.
function RT.AddHandle(title, read, write, when)
    handles = handles + 1
    local name, handle = RT.name .. "_Handle" .. handles, nil
    local function create()
        handle = WINDOW_MANAGER:CreateTopLevelWindow(name)
        handle:SetClampedToScreen(true)
        handle:SetDrawTier(DT_HIGH)
        handle:SetMouseEnabled(true)
        handle:SetMovable(true)
        local back = WINDOW_MANAGER:CreateControl(name .. "Back", handle, CT_BACKDROP)
        back:SetAnchorFill(handle)
        back:SetCenterColor(0, 0, 0, 0.35)
        back:SetEdgeColor(1, 0.82, 0.38, 0.9)
        back:SetEdgeTexture("", 1, 1, 2)
        local label = WINDOW_MANAGER:CreateControl(name .. "Text", handle, CT_LABEL)
        label:SetAnchor(CENTER, handle, CENTER, 0, 0)
        label:SetFont("$(BOLD_FONT)|20|soft-shadow-thick")
        label:SetColor(1, 0.82, 0.38, 1)
        label:SetText(RT.L(title))
        handle:SetHandler("OnMoveStop", function()
            local x, y = handle:GetCenter()
            local rootX, rootY = GuiRoot:GetCenter()
            write(zo_round(x - rootX), zo_round(y - rootY))
        end)
    end
    RT.AddMover(function(value)
        if value then
            if not handle then create() end
            local x, y, width, height = read()
            handle:SetDimensions(width, height)
            handle:ClearAnchors()
            handle:SetAnchor(CENTER, GuiRoot, CENTER, x, y)
        end
        handle:SetHidden(not value)
    end, when)
end
