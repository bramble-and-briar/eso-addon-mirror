-- Windows you can resize: T.Resizable puts grips on a window's edges and corners, T.KeepSize also remembers the
-- size.

local L = LibFury
local Inner = L.inner

local GRIP_OUT, GRIP_IN = Inner.SOFT_OUT, 0
local GRIP_DEFS = {   -- name, x side (-1 left, 1 right), y side (-1 top, 1 bottom), pointer
    { "L", -1, 0, "MOUSE_CURSOR_RESIZE_EW" }, { "R", 1, 0, "MOUSE_CURSOR_RESIZE_EW" },
    { "T", 0, -1, "MOUSE_CURSOR_RESIZE_NS" }, { "B", 0, 1, "MOUSE_CURSOR_RESIZE_NS" },
    { "TL", -1, -1, "MOUSE_CURSOR_RESIZE_NWSE" }, { "BR", 1, 1, "MOUSE_CURSOR_RESIZE_NWSE" },
    { "TR", 1, -1, "MOUSE_CURSOR_RESIZE_NESW" }, { "BL", -1, 1, "MOUSE_CURSOR_RESIZE_NESW" },
}

-- A window's handle holds win, opts, minW, minH, useX and useY (which ways the window may grow), updateName,
-- and grip while one is held.
local function Max(handle)
    return zo_max(handle.minW, zo_floor(GuiRoot:GetWidth())), zo_max(handle.minH, zo_floor(GuiRoot:GetHeight()))
end

local function AddFit(handle)
    local win, opts = handle.win, handle.opts
    function handle:Fit()
        local maxW, maxH = Max(self)
        local size = opts.get and opts.get()
        local w = (self.useX and size and size.w) or self.minW
        local h = (self.useY and size and size.h) or self.minH
        win:SetDimensions(zo_clamp(w, self.minW, maxW), zo_clamp(h, self.minH, maxH))
        if opts.onSize then opts.onSize() end
    end

    function handle:SetMinHeight(h)
        self.minH = h
        if win:GetHeight() < h then win:SetHeight(h) end
    end
end

local function Move(handle)
    local win, g = handle.win, handle.grip
    if not g then return end
    local mx, my = GetUIMousePosition()
    local maxW, maxH = Max(handle)
    local left, top, right, bottom = g.left, g.top, g.right, g.bottom
    if g.sx == -1 then
        left = zo_clamp(g.left + mx - g.mx, zo_max(0, right - maxW), right - handle.minW)
    end
    if g.sx == 1 then
        right = zo_clamp(g.right + mx - g.mx, left + handle.minW, zo_min(GuiRoot:GetWidth(), left + maxW))
    end
    if g.sy == -1 then
        top = zo_clamp(g.top + my - g.my, zo_max(0, bottom - maxH), bottom - handle.minH)
    end
    if g.sy == 1 then
        bottom = zo_clamp(g.bottom + my - g.my, top + handle.minH, zo_min(GuiRoot:GetHeight(), top + maxH))
    end
    win:ClearAnchors()
    win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
    win:SetDimensions(right - left, bottom - top)
end

local function Start(handle, sx, sy, cursor)
    local win, opts = handle.win, handle.opts
    local mx, my = GetUIMousePosition()
    handle.grip = { sx = sx, sy = sy, mx = mx, my = my,
        left = win:GetLeft(), top = win:GetTop(), right = win:GetRight(), bottom = win:GetBottom() }
    WINDOW_MANAGER:SetMouseCursor(_G[cursor])
    local nextLayout = 0
    -- check-ok timer-every-frame: follows the mouse only while a window edge is dragged
    EVENT_MANAGER:RegisterForUpdate(handle.updateName, 0, function(now)
        Move(handle)
        if opts.onSize and now >= nextLayout then
            nextLayout = now + 250
            opts.onSize()
        end
    end)
end

local function Stop(handle)
    if not handle.grip then return end
    local win, opts = handle.win, handle.opts
    EVENT_MANAGER:UnregisterForUpdate(handle.updateName)
    Move(handle)
    handle.grip = nil
    WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    if opts.save then opts.save(zo_round(win:GetWidth()), zo_round(win:GetHeight())) end
    if opts.moved then opts.moved() end
    if opts.onSize then opts.onSize() end
end

local function MakeGrip(handle, frame, def)
    local win, useX, useY = handle.win, handle.useX, handle.useY
    local name, sx, sy, cursor = def[1], def[2], def[3], def[4]
    if (sx ~= 0 and not useX) or (sy ~= 0 and not useY) then return end
    -- The template (Gear.xml) carries the four mouse handlers, so a grip needs no SetHandler.
    local grip = WINDOW_MANAGER:CreateControlFromVirtual(win:GetName() .. "FuryGrip" .. name, frame, "LibFuryGrip")
    grip.furyHandle, grip.furySx, grip.furySy, grip.furyCursor = handle, sx, sy, cursor
    -- Corners are squares; sides run between the corners.
    local x1 = sx == -1 and -GRIP_OUT or (sx == 1 and -GRIP_IN or GRIP_IN)
    local x2 = sx == -1 and GRIP_IN or (sx == 1 and GRIP_OUT or -GRIP_IN)
    local y1 = sy == -1 and -GRIP_OUT or (sy == 1 and -GRIP_IN or GRIP_IN)
    local y2 = sy == -1 and GRIP_IN or (sy == 1 and GRIP_OUT or -GRIP_IN)
    local a1 = (sy == 1 and "BOTTOM" or "TOP") .. (sx == 1 and "RIGHT" or "LEFT")
    local a2 = (sy == -1 and "TOP" or "BOTTOM") .. (sx == -1 and "LEFT" or "RIGHT")
    grip:SetAnchor(TOPLEFT, win, _G[a1], x1, y1)
    grip:SetAnchor(BOTTOMRIGHT, win, _G[a2], x2, y2)
end

-- The frame the grips live in. It follows the window: shown and hidden with it, and T.OnTop
-- gives it the window's place in the order.
local function GripFrame(handle)
    local win = handle.win
local frame = WINDOW_MANAGER:CreateTopLevelWindow(win:GetName() .. "FuryGripFrame")
frame:SetMouseEnabled(false)
frame:SetDrawTier(win:GetDrawTier())
frame:SetDrawLevel(win:GetDrawLevel())
frame:SetAnchor(TOPLEFT, win, TOPLEFT, -GRIP_OUT, -GRIP_OUT)
frame:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, GRIP_OUT, GRIP_OUT)
frame:SetHidden(win:IsHidden())
win.furyGripFrame = frame
win:SetHandler("OnEffectivelyHidden", function()
    if handle.grip then Stop(handle) end
    frame:SetHidden(true)
end, "FuryGrip")
    return frame
end

Inner.AddPart(function(T)
    -- T.Resizable(win, opts) lets a window be resized by dragging its edges and corners. opts (all optional): sides
    -- ("both", "width", "height"), minW, minH, get() -> { w, h }, save(w, h), moved(), onSize().
    function T.Resizable(win, opts)
        local handle = { win = win, opts = opts }
        handle.minW = opts.minW or zo_round(win:GetWidth())
        handle.minH = opts.minH or zo_round(win:GetHeight())
        local sides = opts.sides or "both"
        handle.useX, handle.useY = sides ~= "height", sides ~= "width"
        handle.updateName = win:GetName() .. "FuryResize"
        AddFit(handle)
        local frame = GripFrame(handle)
        handle.gripStart = function(...) Start(handle, ...) end
        handle.gripStop = function() Stop(handle) end

        -- The grips are made the first time the window shows.
        local made = false
        local function Shown()
            if not made then
                made = true
                for _, def in ipairs(GRIP_DEFS) do MakeGrip(handle, frame, def) end
            end
            frame:SetHidden(false)
        end
        win:SetHandler("OnEffectivelyShown", Shown, "FuryGrip")
        if not win:IsHidden() then Shown() end
        return handle
    end

    -- T.KeepSize(win, opts) is T.Resizable for a window with no size setting of its own: the size is
    -- remembered per window name in LibFury's saved data. Never smaller than the window was built.
    -- opts (all optional): sides, minW, minH, onSize, moved.
    function T.KeepSize(win, opts)
        opts = opts or {}
        local name = win:GetName()
        local function Sizes()
            local sv = L.sv or LibFury_Saved
            if not sv then return {} end
            if sv.sizes == nil then sv.sizes = {} end
            return sv.sizes
        end
        local handle = T.Resizable(win, {
            sides = opts.sides, minW = opts.minW, minH = opts.minH, onSize = opts.onSize, moved = opts.moved,
            get = function() return Sizes()[name] end,
            save = function(w, h) Sizes()[name] = { w = w, h = h } end,
        })
        handle:Fit()
        return handle
    end
end)
