-- Everything drawn during play. All of it sits in one window that hides with the HUD.
local PW = PullWarning
local TITLE_FONT = "$(GAMEPAD_BOLD_FONT)|$(GP_54)|thick-outline"
local TEXT_FONT  = "$(GAMEPAD_BOLD_FONT)|$(GP_34)|thick-outline"

local controls, state = {}, {}      -- both by element key

PW.preview = false                  -- true while the panel is moving things

function PW.Place(key)
    local c, p = controls[key].window, PW.sv.pos[key]
    c:ClearAnchors()
    c:SetAnchor(CENTER, GuiRoot, CENTER, p.x, p.y)
    c:SetScale(PW.sv.size[key] / 100)
end

function PW.PlaceAll()
    for key in pairs(controls) do PW.Place(key) end
end

local function Paint(key, text, sub, color)
    local r, g, b = PW.Color(color)
    local c = controls[key]
    if c.shownText ~= text then
        c.shownText = text
        c.label:SetText(text)
    end
    if c.sub then
        c.sub:SetText(sub or "")
        c.sub:SetColor(PW.Color("sub"))
    end
    c.label:SetColor(r, g, b, 1)
    c.window:SetHidden(false)
end

-- timer: true adds a countdown. later = { ms, sub } swaps the small text after ms.
function PW.Show(key, text, sub, color, ms, priority, timer, later)
    if not PW.sv.show[key] then return end
    local now = GetFrameTimeMilliseconds()
    local s = state[key]
    priority = priority or 0
    if s and now < s.untilMs and priority < s.priority then return end
    state[key] = { text = text, sub = sub, color = color, untilMs = now + ms, priority = priority, timer = timer,
        swapMs = later and now + later[1], swapSub = later and later[2] }
    if not PW.preview then
        Paint(key, timer and string.format("%s %.1f", text, ms / 1000) or text, sub, color)
    end
end

function PW.Clear(key)
    state[key] = nil
    if not PW.preview then controls[key].window:SetHidden(true) end
end

function PW.IsShowing(key) return state[key] ~= nil end

function PW.Sound(sound)
    if PW.sv.sound and sound then PlaySound(sound) end
end

-- Show samples of everything while moving things around.
function PW.SetPreview(on, selected)
    PW.preview = on
    for _, e in ipairs(PW.ELEMENTS) do
        if on then
            local shown = PW.sv.show[e.key]
            Paint(e.key, e.sample, e.sub, e.color)
            controls[e.key].window:SetAlpha(e.key == selected and 1 or shown and 0.6 or 0.25)
        else
            controls[e.key].window:SetAlpha(1)
            controls[e.key].window:SetHidden(true)
        end
    end
end

local function Tick()
    local now = GetFrameTimeMilliseconds()

    if PW.preview then return end
    for key, s in pairs(state) do
        if now >= s.untilMs then
            PW.Clear(key)       -- setting an existing key to nil is safe inside pairs
        elseif s.timer then
            Paint(key, string.format("%s %.1f", s.text, (s.untilMs - now) / 1000), s.sub, s.color)
        elseif s.swapMs and now >= s.swapMs then
            s.sub, s.swapMs = s.swapSub, nil
            Paint(key, s.text, s.sub, s.color)
        end
    end
end

function PW.InitDisplay()
    local wm = WINDOW_MANAGER
    local root = wm:CreateTopLevelWindow("PullWarningHUD")
    root:SetAnchorFill(GuiRoot)
    root:SetMouseEnabled(false)

    for _, e in ipairs(PW.ELEMENTS) do
        local id = "PullWarning_" .. e.key
        local window = wm:CreateControl(id, root, CT_CONTROL)
        window:SetDimensions(700, e.sub and 120 or 50)
        local label = wm:CreateControl(id .. "Text", window, CT_LABEL)
        label:SetFont(e.sub and TITLE_FONT or TEXT_FONT)
        label:SetAnchor(TOP, window, TOP, 0, 0)
        local sub
        if e.sub then
            sub = wm:CreateControl(id .. "Sub", window, CT_LABEL)
            sub:SetFont(TEXT_FONT)
            sub:SetColor(1, 1, 1, 1)
            sub:SetAnchor(TOP, label, BOTTOM, 0, 0)
        end
        window:SetHidden(true)
        controls[e.key] = { window = window, label = label, sub = sub }
        PW.Place(e.key)
    end

    PW.hudFragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(PW.hudFragment)
    HUD_UI_SCENE:AddFragment(PW.hudFragment)
    if SIEGE_BAR_SCENE then SIEGE_BAR_SCENE:AddFragment(PW.hudFragment) end

    EVENT_MANAGER:RegisterForUpdate(PW.name .. "Display", 100, Tick)
end
