local PS = PixelSquad
local EM = EVENT_MANAGER

PS.preview = false
PS.previewCount = 4
PS.layoutId, PS.paintId = 1, 1
local rows, list, shownCount = {}, {}, 0
local window, content, header
local stale = 0         -- 1 while a changed setting still has to reach some rows
local nextRow = 1       -- next row waiting for its texts, colours and icons
local Tick              -- set further down
local fade = 1          -- fades back in after a menu closes

function PS.Snap(value)
    local scale = GetUIGlobalScale()
    return zo_round(value * scale) / scale
end

-- One art pixel in UI units.
local function PixelSize()
    local scale = GetUIGlobalScale()
    if not PS.sv.snapSize then return PS.sv.size, scale end
    return zo_max(1, zo_round(PS.sv.size * scale)) / scale, scale
end

-- "x ULTS READY!" above the first row.
local function HeaderHeight(sv)
    return (sv.showReady or PS.Mover.active) and zo_ceil(10 * sv.readyScale) + 5 or 0
end

local function RefreshHeader(sv)
    if PS.Mover.active then
        header:SetHidden(false)
        header:SetText(PS.Mover:Status())
        return
    end
    local ready = PS.readyCount or 0
    local show = sv.showReady and ready >= sv.readyFrom
    header:SetHidden(not show)
    if not show then return end
    -- Nothing to rebuild while the number and the words stay the same.
    if PS.headerCount == ready and PS.headerWords == sv.readyText and header.str ~= nil and not PS.headerDirty then return end
    PS.headerCount, PS.headerWords, PS.headerDirty = ready, sv.readyText, nil
    local text = sv.readyText
    if ready == 1 then text = text:gsub("ULTS", "ULT"):gsub("Ults", "Ult"):gsub("ults", "ult") end
    -- Only an x standing on its own is the number, so words like "max" are safe.
    text = (" " .. text .. " "):gsub("(%A)[xX](%A)", "%1" .. ready .. "%2", 1):sub(2, -2)
    header:SetText(text)
end

-- Puts one row in place. A whole group is never done in one frame: see Animate.
local metrics, metricsFor
local function LayRow(i)
    local sv, row = PS.sv, rows[i]
    local px = PixelSize()
    if metricsFor ~= PS.layoutId then metrics, metricsFor = PS.Row.Metrics(sv, px), PS.layoutId end
    row.layout, row.paint = PS.layoutId, PS.paintId
    local column = zo_floor((i - 1) / sv.perColumn)
    row:Layout(sv, px, column * (metrics.width + sv.columnGap), HeaderHeight(sv) + ((i - 1) % sv.perColumn) * metrics.height, metrics)
    row:Paint(sv)
end

local function Arrange(count)
    local sv = PS.sv
    local px = PixelSize()
    if metricsFor ~= PS.layoutId then metrics, metricsFor = PS.Row.Metrics(sv, px), PS.layoutId end
    local width, height = metrics.width, metrics.height
    PS.headerDirty = true
    local top = HeaderHeight(sv)
    for i = 1, count do
        local row = rows[i]
        if not row then
            row = PS.Row:New(content)
            rows[i] = row
        end
        -- Someone new is laid out before they are shown. Rows already on screen take their turn, one per frame.
        if not row.layout or i > shownCount and row.layout ~= PS.layoutId then LayRow(i) end
        row:SetHidden(false)
    end
    for i = count + 1, #rows do rows[i]:SetHidden(true) end
    local columns = zo_ceil(zo_max(count, 1) / sv.perColumn)
    local total = columns * (width + sv.columnGap) - sv.columnGap
    window:SetDimensions(total * px, (top + zo_max(1, zo_min(count, sv.perColumn)) * height) * px)
    window:SetAlpha(sv.opacity / 100)
    header:SetColors(sv.colors.readyCount, sv.colors.textOutline)
    local align = sv.readyAlign
    header:UseFont(sv.readyFont)
    header:Place(px, sv.readyScale * 10 / PS.FONTS[sv.readyFont].capHeight, align == "left" and 4 or align == "right" and total - 4 or zo_floor(total / 2), 2,
        align == "left" and LEFT or align == "right" and RIGHT or CENTER, total - 8)
end

function PS.PlaceWindow()
    local _, scale = PixelSize()
    window:ClearAnchors()
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, zo_round(PS.sv.x * scale) / scale, zo_round(PS.sv.y * scale) / scale)
    window:SetMovable(not PS.sv.locked)
    window:SetMouseEnabled(not PS.sv.locked)
end

-- One player's bars going wrong must never take the rest down, or fill the screen with errors.
-- The first time something goes wrong it is said once in chat, and /squadcheck repeats it.
local told = {}
local function Say(text)
    if CHAT_ROUTER then CHAT_ROUTER:AddSystemMessage("|cB04FD0Pixel Squad|r " .. text) end
end
local function Try(func, ...)
    local ok, message = pcall(func, ...)
    if not ok then
        PS.lastError = tostring(message)
        if not told[PS.lastError] and NonContiguousCount(told) < 5 then
            told[PS.lastError] = true
            Say(PS.version .. " hit a problem: " .. PS.lastError)
        end
    end
    return ok
end

-- The same protection for anything the game calls directly.
function PS.Safe(func)
    return function(...) Try(func, ...) end
end

-- The game swaps its two play screens (cursor on and off) without always saying so, so both count as playing.
local function Playing()
    return SCENE_MANAGER:IsShowingBaseScene() or SCENE_MANAGER:IsShowingBaseSceneNext()
        or SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

-- The full map covers everything and is the heaviest screen in the game, so the frames always stand still behind it.
local function MapOpen()
    return SCENE_MANAGER:IsShowing("gamepad_worldMap") or SCENE_MANAGER:IsShowing("worldMap")
end

-- Hides at the very start of opening a map, inventory or any other menu, and comes back as it closes.
-- While hidden nothing at all is read, laid out or drawn, so menus open at full speed.
-- During a fight they stay up no matter what else is open or what the game reports.
local onScreen = false
local hides = {}            -- the last few times they went away, for /squadcheck
local function SceneName()
    local scene = SCENE_MANAGER:GetCurrentScene()
    return scene and scene:GetName() or "none"
end
local function UpdateVisibility()
    local fighting = IsUnitInCombat("player")
    local show = PS.preview or not MapOpen() and (fighting or not PS.sv.hideInMenus or Playing())
    if show == onScreen then return end
    onScreen = show
    if not show then
        table.insert(hides, 1, { at = GetGameTimeMilliseconds(), scene = SceneName() })
        hides[6] = nil
    end
    if show then
        -- What happened behind the menu is old news: no late callouts.
        PS.quietUntil = zo_max(PS.quietUntil or 0, GetGameTimeMilliseconds() + 500)
        fade = fighting and 1 or 0
        content:SetAlpha(fade)
        -- Changed settings are laid out before the first frame. Otherwise the players are caught up on over the next
        -- few frames, while the bars fade in, so closing a menu is as light as opening one.
        Tick()
    end
    window:SetHidden(not show or shownCount == 0)
end

local function Update(force)
    if not onScreen then return end
    local now = GetGameTimeMilliseconds()
    ZO_ClearNumericallyIndexedTable(list)
    local count = 0
    if PS.preview then
        count = PS.ReadPreview(list, now)
    else
        count = PS.ReadGroup(list, now)
    end
    -- The game can lose track of a group for a moment while it changes. Mid-fight the bars wait for it to come back.
    if count > 0 or shownCount == 0 or not IsUnitInCombat("player") then
        PS.emptySince = nil
    else
        PS.emptySince = PS.emptySince or now
        if now - PS.emptySince < 3000 then
            nextRow = shownCount + 1
            return
        end
    end
    if ZO_UnitFramesGroups then
        local hide = PS.sv.hideGameFrames and count > 0 and (PS.preview or GetGroupSize() > 0)
        if hide and not ZO_UnitFramesGroups:IsHidden() then PS.gameFramesHidden = nil end
        if hide ~= PS.gameFramesHidden and (hide or PS.gameFramesHidden) then
            PS.gameFramesHidden = hide
            ZO_UnitFramesGroups:SetHidden(hide)
        end
    end
    -- When several people join at once, or after a reload, they appear one after the other, a tenth of a second apart,
    -- so no frame has to build them all.
    if PS.preview or force == true then
        count = zo_min(count, zo_max(shownCount, #rows) + 1)
    else
        count = zo_min(count, shownCount + 1)
    end
    local settled, before = PS.arrangedId == PS.layoutId, shownCount
    if count ~= shownCount or not settled then
        Arrange(count)
        shownCount, PS.arrangedId = count, PS.layoutId
    end
    window:SetHidden(count == 0 or not onScreen)
    window:SetAlpha(PS.sv.opacity / 100)
    if fade >= 1 then content:SetAlpha(1) end
    content:SetHidden(false)
    -- Quiet moments are used to build ahead, one small piece at a time, so a fight never has to.
    -- Two spares are enough; a whole unused group would only fill up memory.
    local spares = count > 1 and zo_min(PS.MAX_MEMBERS, count + 2) or 1
    if count > 0 and not PS.idle and not IsUnitInCombat("player") then
        local busy = false
        for i = 1, #rows do
            busy = rows[i]:Prepare(PS.sv)
            if busy then break end
        end
        if not busy then
            if #rows < spares then
                local spare = PS.Row:New(content)
                spare:SetHidden(true)
                rows[#rows + 1] = spare
            else
                PS.idle = spares
            end
        end
    elseif PS.idle and PS.idle < spares then
        PS.idle = nil
    end
    if count > 0 and onScreen then
        RefreshHeader(PS.sv)
        if force == true and settled then
            for i = 1, count do Try(rows[i].Refresh, rows[i], PS.sv, list[i], now) end
            nextRow = count + 1
        else
            -- Someone new is filled in before their first frame.
            for i = before + 1, count do Try(rows[i].Refresh, rows[i], PS.sv, list[i], now) end
            nextRow = 1     -- the frames that follow each refresh a few rows
        end
    end
end

local function Animate()
    local now, delta = GetGameTimeMilliseconds(), GetFrameDeltaTimeMilliseconds()
    if fade < 1 then
        fade = zo_min(1, fade + delta / 140)
        content:SetAlpha(fade)
    end
    if nextRow <= shownCount then
        -- Sharing the work out over the next few frames keeps every frame equally light.
        local last = zo_min(shownCount, nextRow + zo_max(1, zo_ceil(shownCount * delta / 80)) - 1)
        for i = nextRow, last do Try(rows[i].Refresh, rows[i], PS.sv, list[i], now) end
        nextRow = last + 1
    end
    -- Changed settings reach one row per frame, so even twelve players are never a heavy moment.
    if stale > 0 then
        local done = 0
        for i = 1, shownCount do
            local row = rows[i]
            if row.layout ~= PS.layoutId or row.paint ~= PS.paintId then
                if done == 1 then done = 2 break end
                done = 1
                if row.layout ~= PS.layoutId then
                    Try(LayRow, i)
                else
                    row.paint = PS.paintId
                    Try(row.Paint, row, PS.sv)
                end
                if list[i] then Try(row.Refresh, row, PS.sv, list[i], now) end
            end
        end
        if done < 2 then stale = 0 end
    end
    for i = 1, shownCount do Try(rows[i].Animate, rows[i], PS.sv, now, delta) end
end

function Tick(force)
    -- Looked at again every time, so a missed scene change can never leave the bars hidden.
    if force ~= true then Try(UpdateVisibility) end
    -- A new change waits until the last one has reached everybody, so holding a slider never piles work up.
    if PS.changed and (stale == 0 or not onScreen) then
        local what = PS.changed
        PS.changed = nil
        if what == "layout" then PS.layoutId = PS.layoutId + 1 elseif what == "paint" then PS.paintId = PS.paintId + 1 end
        if what ~= "paint" then Try(PS.PlaceWindow) end
        stale = what == "place" and 0 or 1
        PS.headerDirty = true
        header:SetColors(PS.sv.colors.readyCount, PS.sv.colors.textOutline)
    end
    Try(Update, force)
end

local function Check()
    Say(string.format("%s: screen %s, fighting %s, playing %s, on screen %s, hidden %s, players %d, preview %s, place %d, %d, size %d%%, opacity %d%%",
        PS.version, SceneName(), tostring(IsUnitInCombat("player")), tostring(Playing()), tostring(onScreen), tostring(window:IsHidden()), shownCount, tostring(PS.preview),
        PS.sv.x, PS.sv.y, zo_round(PS.sv.size * 50), PS.sv.opacity))
    local now = GetGameTimeMilliseconds()
    for _, hide in ipairs(hides) do Say(string.format("hid %d seconds ago for: %s", (now - hide.at) / 1000, hide.scene)) end
    Say(PS.MemoryReport())
    Say(#PS.sv.errors == 0 and "no error messages seen" or #PS.sv.errors .. " different error messages seen, the last from " .. PS.sv.errors[1].who .. ". /squaderrors shows them")
    Say("last problem: " .. (PS.lastError or "none"))
end

function PS.Rebuild()
    PS.changed = "layout"
    Tick(true)
end

-- For the settings menu: only notes that something changed. The next tick draws it once, however many steps a slider took,
-- and never from inside the menu.
function PS.Changed(what)
    what = what or "layout"
    if PS.changed ~= "layout" then
        -- Two different kinds at once: the bigger one covers both.
        PS.changed = (PS.changed and PS.changed ~= what) and "layout" or what
    end
end

function PS.SetPreview(on)
    PS.preview = on
    UpdateVisibility()
    window:SetDrawTier(on and DT_HIGH or DT_LOW)
    if on then PS.Rebuild() else Tick(true) end     -- the layout is the same, so a fight starting has nothing to rebuild
end

EM:RegisterForEvent(PS.name, EVENT_ADD_ON_LOADED, function(_, addon)
    if addon ~= PS.name then return end
    EM:UnregisterForEvent(PS.name, EVENT_ADD_ON_LOADED)

    PS.sv = ZO_SavedVars:NewAccountWide("PixelSquadSV", 1, nil, PS.defaults)
    -- Saved before the compact layout existed: move the old default spacing to the new one, once.
    if PS.sv.ultBurst == false then PS.sv.burstStyle, PS.sv.ultBurst = "none", nil end
    if PS.sv.barShine == false then PS.sv.gloss, PS.sv.barShine = "off", nil end
    if not PS.sv.compactMoved then
        PS.sv.compactMoved = true
        if PS.sv.rowGap == 6 then PS.sv.rowGap = PS.defaults.rowGap end
    end
    -- The game's own group list used to stay visible unless it was switched off by hand.
    if not PS.sv.gameFramesMoved then
        PS.sv.gameFramesMoved = true
        PS.sv.hideGameFrames = true
        if PS.sv.gradient > 1 then PS.sv.gradientCount = PS.sv.gradient end
    end
    -- The ults ready message used to share the callout font.
    if not PS.sv.readyFontMoved then
        PS.sv.readyFontMoved = true
        PS.sv.readyFont = PS.sv.calloutFont
    end
    PS.Say = Say
    PS.StartErrors()
    PS.StartMemory()
    PS.ConnectLibraries()

    window = WINDOW_MANAGER:CreateTopLevelWindow("PixelSquadWindow")
    window:SetClampedToScreen(true)
    window:SetDrawTier(DT_LOW)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", PS.Safe(function()
        PS.sv.x, PS.sv.y = zo_round(window:GetLeft()), zo_round(window:GetTop())
        PS.PlaceWindow()
    end))
    window:SetHandler("OnUpdate", PS.Safe(Animate))
    content = WINDOW_MANAGER:CreateControl(nil, window, CT_CONTROL)
    content:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    header = PS.Text:New(content, 24)
    PS.window = window

    PS.BuildSettings()
    UpdateVisibility()
    PS.Rebuild()
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", PS.Safe(UpdateVisibility))
    SLASH_COMMANDS["/squadcheck"] = PS.Safe(Check)
    SLASH_COMMANDS["/squaderrors"] = PS.Safe(PS.ShowErrors)
    SLASH_COMMANDS["/squadclear"] = PS.Safe(PS.ClearErrors)
    SLASH_COMMANDS["/squadreset"] = function()
        for key, value in pairs(PS.defaults) do
            if key ~= "colors" then PS.sv[key] = value end
        end
        for key, c in pairs(PS.defaults.colors) do PS.sv.colors[key] = { c[1], c[2], c[3], c[4] } end
        PS.Changed()
        Say("every setting is back to how it came.")
    end
    SLASH_COMMANDS["/squadmove"] = PS.Safe(function() PS.Mover:Start() end)

    EM:RegisterForUpdate(PS.name .. "Tick", 100, Tick)
    EM:RegisterForEvent(PS.name, EVENT_ALL_GUI_SCREENS_RESIZED, PS.Safe(PS.Rebuild))
    -- Loading screens can reset values, which must not read as a cast.
    EM:RegisterForEvent(PS.name, EVENT_PLAYER_ACTIVATED, PS.Safe(function()
        PS.quietUntil = GetGameTimeMilliseconds() + 4000
        UpdateVisibility()
    end))
    EM:RegisterForEvent(PS.name, EVENT_PLAYER_COMBAT_STATE, PS.Safe(function(_, inCombat)
        if inCombat and PS.preview and not PS.Mover.active then PS.SetPreview(false) end
        UpdateVisibility()
    end))
end)
