-- Draws the rows. The update loop runs only while something is on screen.
local ST = RaidTools.SkillTimers
local UI = {}
ST.UI = UI

local UPDATE = "SkillTimersDraw"
local SLIDE = 0.15 -- appear animation, seconds

local window, fragment
local controls = {} -- row id -> control
local free = {}
local count, running, height, lastFrame = 0, false, 0, 0

local function acquire()
    local control = table.remove(free)
    if not control then
        count = count + 1
        control = CreateControlFromVirtual("dEboshRaidTools_SkillTimersRow", window, "dEboshRaidTools_SkillTimersRow", count)
        control.icon = control:GetNamedChild("Icon")
        control.bar = control:GetNamedChild("Bar")
        control.bg = control:GetNamedChild("Bg")
        control.name = control:GetNamedChild("Name")
        control.time = control:GetNamedChild("Time")
    end
    control.born = GetFrameTimeSeconds()
    control.y = nil
    control:SetHidden(false)
    return control
end

-- space taken by the icon together with the 2px gap next to it
local function iconSpace()
    return ST.sv.showIcon and (ST.sv.rowHeight + 2) or 0
end

local function place(child, control, side, offsetX)
    child:ClearAnchors()
    child:SetAnchor(side, control, side, offsetX, 0)
end

local function setup(control, row)
    local sv = ST.sv
    local rowHeight, mirror = sv.rowHeight, sv.mirror
    -- "near" is the side with the icon, "sign" points away from it
    local near, far, sign = LEFT, RIGHT, 1
    if mirror then near, far, sign = RIGHT, LEFT, -1 end

    local iconOnly = row.skill.kind == "armed" and sv.contingencyIconOnly
    control:SetDimensions(sv.width, rowHeight)
    control.bar:SetHidden(iconOnly)
    control.name:SetHidden(false)
    control.bg:SetHidden(iconOnly or not sv.showBg)
    control.bg:SetCenterColor(0, 0, 0, sv.bgAlpha)
    control.bg:SetEdgeColor(0, 0, 0, 0)

    control.icon:SetHidden(not (sv.showIcon or iconOnly))
    control.icon:SetDimensions(rowHeight, rowHeight)
    control.icon:SetTexture(GetAbilityIcon(row.effectId))
    place(control.icon, control, near, 0)
    place(control.bar, control, near, sign * iconSpace())

    local font = string.format("$(BOLD_FONT)|%d", sv.fontSize)
    if sv.fontStyle ~= "none" then font = font .. "|" .. sv.fontStyle end
    control.name:SetFont(font)
    control.time:SetFont(font)

    local timeWidth = sv.showTime and (sv.fontSize * 3 + 6) or 0
    control.name:SetDimensions(sv.width - iconSpace() - timeWidth - 6, rowHeight)
    control.name:SetHorizontalAlignment(mirror and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT)
    place(control.name, control, near, sign * (iconSpace() + 6))

    local skillName = zo_strformat("<<1>>", GetAbilityName(row.effectId))
    -- without a bar the player name is always shown
    local showAccount = sv.showAccount or iconOnly or sv.barAlpha == 0
    local text = ""
    if iconOnly then
        text = row.account
    elseif showAccount and sv.showName then
        text = string.format("%s  |cCCCCCC%s|r", row.account, skillName)
    elseif showAccount then
        text = row.account
    elseif sv.showName then
        text = skillName
    end
    control.name:SetText(text)

    control.time:SetHidden(not sv.showTime)
    control.time:SetHorizontalAlignment(mirror and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
    place(control.time, control, far, -sign * 6)

    control.effectId = row.effectId
end

local sorted = {}
local function order(a, b)
    local aArmed, bArmed = a.skill.kind == "armed", b.skill.kind == "armed"
    if aArmed ~= bArmed then
        if ST.sv.contingencyOnTop then return aArmed end
        return bArmed
    end
    if a.left ~= b.left then return a.left < b.left end
    return a.id < b.id
end

local function draw()
    local now = GetGameTimeSeconds()
    local frame = GetFrameTimeSeconds()
    local smooth = math.min(1, (frame - lastFrame) * 18)
    lastFrame = frame

    local rows = ST.Tracker.rows
    for i = #sorted, 1, -1 do sorted[i] = nil end
    for id, row in pairs(rows) do
        row.left = ST.Tracker.Remaining(row, now)
        if row.left <= 0 then
            rows[id] = nil
        else
            sorted[#sorted + 1] = row
        end
    end
    table.sort(sorted, order)

    for id, control in pairs(controls) do
        if not rows[id] then
            control:SetHidden(true)
            free[#free + 1] = control
            controls[id] = nil
        end
    end

    local step = ST.sv.rowHeight + ST.sv.gap
    for index, row in ipairs(sorted) do
        local control = controls[row.id]
        if not control then
            control = acquire()
            controls[row.id] = control
            setup(control, row)
        elseif control.effectId ~= row.effectId then
            setup(control, row)
        end

        local target = (index - 1) * step
        control.y = control.y and (control.y + (target - control.y) * smooth) or target
        local appear = math.min(1, (frame - control.born) / SLIDE)
        control:ClearAnchors()
        local slide = (1 - appear) * (ST.sv.mirror and 30 or -30)
        local y = ST.sv.growUp and -control.y or control.y
        control:SetAnchor(TOPLEFT, window, TOPLEFT, slide, y)
        control:SetAlpha(appear)

        local full = ST.sv.width - iconSpace()
        local color = ST.sv.colors[row.skill.key]
        local r, g, b = color[1], color[2], color[3]
        if row.skill.kind == "armed" then
            control.bar:SetDimensions(full, ST.sv.rowHeight - 4)
            control.time:SetText("")
        else
            -- common scale: equal time left means equal length
            local part = math.min(1, row.left / ST.sv.barScale)
            control.bar:SetDimensions(full * part, ST.sv.rowHeight - 4)
            control.time:SetText(string.format("%.1f", row.left))
            if row.left <= ST.sv.warnAt then
                local pulse = 0.5 + 0.5 * math.sin(frame * 20)
                r, g, b = r + (1 - r) * pulse, g + (1 - g) * pulse, b + (1 - b) * pulse
            end
        end
        control.bar:SetColor(r, g, b, ST.sv.barAlpha)
    end

    -- the window grows and shrinks downwards
    local goal = #sorted * step
    height = height + (goal - height) * smooth
    -- when growing upwards the window stays one row high, so the bottom row does not move
    window:SetDimensions(ST.sv.width, ST.sv.growUp and ST.sv.rowHeight or math.max(ST.sv.rowHeight, height))

    if #sorted == 0 then
        running, height = false, 0
        EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    end
end

function UI.Refresh()
    if not running and next(ST.Tracker.rows) then
        running = true
        lastFrame = GetFrameTimeSeconds()
        EVENT_MANAGER:RegisterForUpdate(UPDATE, 0, draw)
    end
    if running then draw() end
end

-- Redo sizes and texts after a settings change
function UI.Restyle()
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ST.sv.left, ST.sv.top)
    window:SetScale(ST.sv.scale)
    window:SetDimensions(ST.sv.width, ST.sv.rowHeight)
    for _, control in pairs(controls) do control.effectId = nil end
    UI.Refresh()
end

function UI.SavePosition()
    ST.sv.left, ST.sv.top = window:GetLeft(), window:GetTop()
end

function UI.SetUnlocked(unlocked)
    if unlocked == (UI.unlocked == true) then return end
    UI.unlocked = unlocked
    window:SetMovable(unlocked)
    window:SetMouseEnabled(unlocked)
    if unlocked then
        HUD_SCENE:RemoveFragment(fragment)
        HUD_UI_SCENE:RemoveFragment(fragment)
        window:SetHidden(false)
        UI.Test()
    else
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
        window:SetHidden(not (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing()))
        ST.Tracker.Rescan()
    end
end

function UI.Test()
    local now = GetGameTimeSeconds()
    local seconds = { 3, 8, 5, 4, 22 }
    for i, skill in ipairs(ST.skills) do
        local id = next(skill.effects)
        ST.Tracker.rows["test" .. i] = { id = "test" .. i, skill = skill, effectId = id, account = "@test" .. i,
            start = now, finish = now + (UI.unlocked and 3600 or seconds[i]) }
    end
    UI.Refresh()
end

function UI.Init()
    window = dEboshRaidTools_SkillTimersWindow
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, ST.sv.left, ST.sv.top)
    window:SetScale(ST.sv.scale)
    fragment = ZO_SimpleSceneFragment:New(window)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    ST.Tracker.onChange = UI.Refresh
    RaidTools.AddMover(UI.SetUnlocked)
end
