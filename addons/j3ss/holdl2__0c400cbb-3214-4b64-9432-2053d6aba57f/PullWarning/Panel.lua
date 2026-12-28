-- The controller panel, opened with /pull.
-- The D-pad arrives through the game's button prompts: add-ons may not read it directly on console.
local PW = PullWarning

local STICK_SPEED = 700         -- units per second at full tilt
local NUDGE = 5                 -- one D-pad press
local SIZE_MIN, SIZE_MAX, SIZE_STEP = 50, 250, 5
local FONT = "$(GAMEPAD_MEDIUM_FONT)|$(GP_27)|soft-shadow-thick"
local HEAD_FONT = "$(GAMEPAD_BOLD_FONT)|$(GP_42)|soft-shadow-thick"

local scene, panel, hint, rows, items
local selected, element, moving = 1, 1, false
local listKeys, moveKeys, activeKeys
local lastStep = -1000
local fx, fy, fsize             -- unrounded values while a stick is held
local input = {}

-- Colour presets for the move screen. Exact colours are in the Add-Ons settings.
local PALETTE = {
    { 255, 51, 38 }, { 255, 130, 30 }, { 255, 217, 51 }, { 77, 255, 102 }, { 60, 230, 230 },
    { 90, 150, 255 }, { 204, 90, 255 }, { 255, 105, 180 }, { 255, 255, 255 },
}

local function Round(v) return math.floor(v + 0.5) end
local function Current() return PW.ELEMENTS[element] end

---------------------------------------------------------------- settings list

local function Toggle(key) return {
    get = function() return PW.sv[key] and "On" or "Off" end,
    use = function() PW.sv[key] = not PW.sv[key] end } end

local function ShowToggle(key) return {
    get = function() return PW.sv.show[key] and "On" or "Off" end,
    use = function()
        PW.sv.show[key] = not PW.sv.show[key]
        if not PW.sv.show[key] then PW.Clear(key) end
    end } end

local function Row(name, item) item.name = name return item end

local function BuildItems(startMoving)
    items = {
        Row("Move and resize", { get = function() return ">" end, use = startMoving }),
        Row("Test the warnings", { get = function() return ">" end, use = function()
            PW.ResetWarnings()
            PW.Warn("roa", "early")
            PW.TestMarker("roa")
            zo_callLater(function() PW.Warn("dc", "early") end, 2600)
            zo_callLater(function() PW.WarnCharm(false) end, 7000)
        end }),
        Row("Sounds", Toggle("sound")),
        Row("Warn for nearby group members", Toggle("group")),
        Row("Charm warning", Toggle("charm")),
        Row("Ground danger ring", Toggle("marker")),
        Row("Enemy AOE colour", {
            get = function() return ({ off = "Standard", pull = "Pulse in pulls", always = "Pulse in PvP" })[PW.sv.aoeMode] end,
            use = function()
                PW.sv.aoeMode = ({ off = "pull", pull = "always", always = "off" })[PW.sv.aoeMode]
                PW.RefreshRainbow()
            end }),
        Row("Instant Dark Convergence", Toggle("instantDC")),
        Row("Leap warning", Toggle("leap")),
        Row("Early warning on gap closers", Toggle("gap")),
        Row("Gap closers near you (group)", Toggle("gapGroup")),
        Row("Blocking indicator", ShowToggle("blocking")),
        Row("Crowd control on you", ShowToggle("cc")),
        Row("CC immunity timer", ShowToggle("immune")),
        Row("Immovable timer", ShowToggle("potion")),
        Row("Your set cooldowns", ShowToggle("ready")),
        Row("Heal over time count", ShowToggle("hots")),
        Row("Enemy Negate warning", Toggle("negate")),
        Row("Vigor ended reminder", Toggle("vigor")),
        Row("Mount up reminder in Cyrodiil", Toggle("mount")),
        Row("Extras in PvP only", Toggle("pvpOnly")),
        Row("Record pulls to chat", Toggle("log")),
    }
end

local function Refresh()
    for i, item in ipairs(items) do
        local on = i == selected
        rows[i].name:SetText(item.name)
        rows[i].value:SetText(item.get())
        local r, g, b = 0.7, 0.7, 0.7
        if on then r, g, b = 1, 0.8, 0.2 end
        rows[i].name:SetColor(r, g, b, 1)
        rows[i].value:SetColor(r, g, b, 1)
    end
end

local function RefreshHint()
    local e = Current()
    hint:SetText(string.format("%s   |   size %d%%   |   %s", e.name, PW.sv.size[e.key], PW.sv.show[e.key] and "shown" or "hidden"))
end

-- The stick and D-pad can both report one push, so steps are spaced out.
local function Step(dir)
    local now = GetFrameTimeMilliseconds()
    if now - lastStep < 170 then return end
    lastStep = now
    selected = (selected - 1 + dir) % #items + 1
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
    Refresh()
end

local function Change(dir)
    local item = items[selected]
    if item.change then item.change(dir) elseif item.use and selected > 2 then item.use() end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    Refresh()
end

---------------------------------------------------------------- moving

local function Load()
    local key = Current().key
    fx, fy, fsize = PW.sv.pos[key].x, PW.sv.pos[key].y, PW.sv.size[key]
end

local function Store()
    local key = Current().key
    local halfW, halfH = GuiRoot:GetWidth() / 2 - 40, GuiRoot:GetHeight() / 2 - 40
    fx = zo_clamp(fx, -halfW, halfW)
    fy = zo_clamp(fy, -halfH, halfH)
    fsize = zo_clamp(fsize, SIZE_MIN, SIZE_MAX)
    PW.sv.pos[key].x, PW.sv.pos[key].y, PW.sv.size[key] = Round(fx), Round(fy), Round(fsize)
    PW.Place(key)
    RefreshHint()
end

local function Nudge(dx, dy)
    fx, fy = fx + dx * NUDGE, fy + dy * NUDGE
    Store()
end

local function Resize(dir)
    fsize = fsize + dir * SIZE_STEP
    Store()
end

local function Choose(dir)
    element = (element - 1 + dir) % #PW.ELEMENTS + 1
    Load()
    PW.SetPreview(true, Current().key)
    RefreshHint()
    PlaySound(SOUNDS.GAMEPAD_MENU_DOWN)
end

local function NextColor()
    local c = PW.sv.color[Current().color]
    local at = 0
    for i, p in ipairs(PALETTE) do
        if p[1] == c[1] and p[2] == c[2] and p[3] == c[3] then at = i end
    end
    local p = PALETTE[at % #PALETTE + 1]
    c[1], c[2], c[3] = p[1], p[2], p[3]
    PW.SetPreview(true, Current().key)
end

local function SwapKeys(keys)
    if activeKeys then KEYBIND_STRIP:RemoveKeybindButtonGroup(activeKeys) end
    activeKeys = keys
    if keys then KEYBIND_STRIP:AddKeybindButtonGroup(keys) end
end

local function SetMoving(on)
    moving = on
    panel:SetHidden(on)
    hint:SetHidden(not on)
    if on then Load() RefreshHint() else Refresh() end
    PW.SetPreview(on, Current().key)
end

---------------------------------------------------------------- controller

local function ReadSticks(deltaS)
    local x, y = DIRECTIONAL_INPUT:GetXY(ZO_DI_LEFT_STICK)
    local _, ry = DIRECTIONAL_INPUT:GetXY(ZO_DI_RIGHT_STICK)
    if moving then
        deltaS = math.min(deltaS, 0.1)
        if x ~= 0 or y ~= 0 or ry ~= 0 then
            -- Squaring the tilt gives fine control near the middle.
            fx = fx + x * math.abs(x) * STICK_SPEED * deltaS
            fy = fy - y * math.abs(y) * STICK_SPEED * deltaS
            fsize = fsize + ry * 80 * deltaS
            Store()
        end
    elseif math.abs(y) > 0.5 then
        Step(y > 0 and -1 or 1)
    end
end

-- An error in here would jam the game's controller input, so it must never escape.
function input:UpdateDirectionalInput(deltaS)
    local ok, err = pcall(ReadSticks, deltaS)
    if not ok then
        DIRECTIONAL_INPUT:Deactivate(input)
        PW.Print("Stick input stopped: " .. tostring(err))
    end
end

local function Key(keybind, name, callback, hidden)
    return { keybind = keybind, name = name, callback = callback, ethereal = hidden }
end

local function BuildKeys()
    listKeys = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        Key("UI_SHORTCUT_PRIMARY", "Select", function()
            local item = items[selected]
            if item.use then
                PlaySound(SOUNDS.DEFAULT_CLICK)
                item.use()
                if not moving then Refresh() end
            else
                Change(1)
            end
        end),
        Key("UI_SHORTCUT_NEGATIVE", "Close", function() SCENE_MANAGER:HideCurrentScene() end),
        Key("UI_SHORTCUT_INPUT_UP", "Up", function() Step(-1) end, true),
        Key("UI_SHORTCUT_INPUT_DOWN", "Down", function() Step(1) end, true),
        Key("UI_SHORTCUT_LEFT_SHOULDER", "Lower", function() Change(-1) end),
        Key("UI_SHORTCUT_RIGHT_SHOULDER", "Higher", function() Change(1) end),
        Key("UI_SHORTCUT_INPUT_LEFT", "Lower", function() Change(-1) end, true),
        Key("UI_SHORTCUT_INPUT_RIGHT", "Higher", function() Change(1) end, true),
    }
    moveKeys = {
        alignment = KEYBIND_STRIP_ALIGN_LEFT,
        Key("UI_SHORTCUT_NEGATIVE", "Done", function()
            SetMoving(false)
            SwapKeys(listKeys)
        end),
        Key("UI_SHORTCUT_PRIMARY", "Colour", NextColor),
        Key("UI_SHORTCUT_LEFT_SHOULDER", "Previous", function() Choose(-1) end),
        Key("UI_SHORTCUT_RIGHT_SHOULDER", "Next", function() Choose(1) end),
        Key("UI_SHORTCUT_LEFT_TRIGGER", "Smaller", function() Resize(-1) end),
        Key("UI_SHORTCUT_RIGHT_TRIGGER", "Bigger", function() Resize(1) end),
        Key("UI_SHORTCUT_SECONDARY", "Show/Hide", function()
            local key = Current().key
            PW.sv.show[key] = not PW.sv.show[key]
            PW.SetPreview(true, key)
            RefreshHint()
        end),
        Key("UI_SHORTCUT_TERTIARY", "Reset", function()
            local e = Current()
            fx, fy, fsize = e.x, e.y, 100
            Store()
        end),
        Key("UI_SHORTCUT_INPUT_UP", "Up", function() Nudge(0, -1) end, true),
        Key("UI_SHORTCUT_INPUT_DOWN", "Down", function() Nudge(0, 1) end, true),
        Key("UI_SHORTCUT_INPUT_LEFT", "Left", function() Nudge(-1, 0) end, true),
        Key("UI_SHORTCUT_INPUT_RIGHT", "Right", function() Nudge(1, 0) end, true),
    }
end

---------------------------------------------------------------- window and commands

local function BuildWindow()
    local wm = WINDOW_MANAGER
    local root = wm:CreateTopLevelWindow("PullWarningPanel")
    root:SetAnchorFill(GuiRoot)
    root:SetHidden(true)

    panel = wm:CreateControl("PullWarningPanelList", root, CT_CONTROL)
    panel:SetDimensions(640, 78 + #items * 32)
    panel:SetAnchor(LEFT, root, LEFT, 90, -40)
    local bg = wm:CreateControl("PullWarningPanelBg", panel, CT_BACKDROP)
    bg:SetAnchorFill(panel)
    bg:SetCenterColor(0, 0, 0, 0.85)
    bg:SetEdgeColor(0.5, 0.45, 0.35, 1)
    bg:SetEdgeTexture("", 1, 1, 2)
    local head = wm:CreateControl("PullWarningPanelHead", panel, CT_LABEL)
    head:SetFont(HEAD_FONT)
    head:SetText("Pull Warning")
    head:SetAnchor(TOPLEFT, panel, TOPLEFT, 24, 14)

    rows = {}
    for i = 1, #items do
        local name = wm:CreateControl("PullWarningRowName" .. i, panel, CT_LABEL)
        name:SetFont(FONT)
        name:SetAnchor(TOPLEFT, panel, TOPLEFT, 24, 44 + i * 32)
        local value = wm:CreateControl("PullWarningRowValue" .. i, panel, CT_LABEL)
        value:SetFont(FONT)
        value:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -24, 44 + i * 32)
        rows[i] = { name = name, value = value }
    end

    hint = wm:CreateControl("PullWarningPanelHint", root, CT_LABEL)
    hint:SetFont(HEAD_FONT)
    hint:SetAnchor(BOTTOM, root, BOTTOM, 0, -170)
    hint:SetHidden(true)
    return root
end

local HELP = {
    "/pull - open the panel",
    "/pull test - preview both warnings",
    "/pull log - record every event from these sets on/off",
    "/pull add roa 12345 (or dc) - also warn on this ability ID",
    "/pull add gap 12345 - treat this ability ID as a gap closer",
    "/pull ignore 12345 - never warn on this ability ID (repeat to undo)",
}

local function OnCommand(text)
    local sv, args = PW.sv, {}
    for word in string.gmatch(string.lower(text or ""), "%S+") do args[#args + 1] = word end
    local cmd = args[1]
    local id = tonumber(args[#args] or "")
    id = id and id > 0 and math.floor(id) or nil

    if not cmd then
        -- Wait for the chat screen to finish with the text entry first.
        zo_callLater(function() SCENE_MANAGER:Show("PullWarningPanel") end, 200)
    elseif cmd == "test" then
        items[2].use()
    elseif cmd == "log" then
        if not sv.log then sv.history = {} end
        PW.ResetLog()
        sv.log = not sv.log
        PW.Print("Recording " .. (sv.log and "on" or "off"))
    elseif cmd == "add" and PW.SET_INFO[args[2]] and id then
        sv.extra[id], sv.ignore[id] = args[2], nil
        PW.Print("Now warning on " .. id)
    elseif cmd == "add" and args[2] == "gap" and id then
        sv.extraGap[id], sv.ignore[id] = true, nil
        PW.Print("Now a gap closer: " .. id)
    elseif cmd == "ignore" and id then
        sv.ignore[id] = not sv.ignore[id] or nil
        PW.Print(id .. (sv.ignore[id] and " ignored" or " no longer ignored"))
    else
        for _, line in ipairs(HELP) do PW.Print(line) end
    end
end

function PW.InitPanel()
    BuildItems(function()
        SetMoving(true)
        SwapKeys(moveKeys)
    end)
    local root = BuildWindow()
    BuildKeys()

    scene = ZO_Scene:New("PullWarningPanel", SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    scene:AddFragment(ZO_SimpleSceneFragment:New(root))
    scene:AddFragment(PW.hudFragment)
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            SetMoving(false)
        elseif newState == SCENE_SHOWN then
            SwapKeys(listKeys)
            DIRECTIONAL_INPUT:Activate(input, root)
        elseif newState == SCENE_HIDING then
            DIRECTIONAL_INPUT:Deactivate(input)
            SwapKeys(nil)
            SetMoving(false)
        end
    end)
    SLASH_COMMANDS["/pull"] = OnCommand
end
