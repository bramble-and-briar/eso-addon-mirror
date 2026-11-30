local A = AddOnAddOff
local U = { showing = false, menu = nil, history = {} }
A.UI = U
local W, H, VISIBLE = 1800, 870, 10
local LIST_W = 1320
local function label(parent, text, x, y, width, size)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    control:SetFont("$(GAMEPAD_MEDIUM_FONT)|" .. (size or 24) .. "|soft-shadow-thin")
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, (size or 24) + 16)
    control:SetText(text)
    control:SetColor(0.92, 0.90, 0.85, 1)
    return control
end
local function backdrop(parent, x, y, width, height, color)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    control:SetDimensions(width, height)
    control:SetCenterColor(unpack(color))
    control:SetEdgeColor(0.24, 0.26, 0.28, 1)
    control:SetEdgeTexture(nil, 1, 1, 1)
    return control
end
local function action(labelText, run, description) return { text = labelText, run = run, description = description } end
function U.ProfileName() return A.profiles[U.model.column] end
function U.SettingsChanged()
    local config = A.store:Config()
    config.revision = config.revision + 1
    U.model.config = config
    U.model:Rebuild()
    U.Refresh()
end
function U.OpenMenu(title, entries)
    if U.menu then U.history[#U.history + 1] = U.menu end
    U.menu = { title = title, entries = entries, selection = 1, offset = 0 }
    U.Refresh()
end
function U.Back()
    if U.menu then
        U.menu = U.history[#U.history]
        U.history[#U.history] = nil
        U.Refresh()
    else U.Close() end
end
function U.Pick()
    if U.menu then
        local entry = U.menu.entries[U.menu.selection]
        if entry then entry.run() end
    else U.model:Toggle(); U.Refresh() end
end
function U.Move(delta)
    if U.menu then
        local m = U.menu
        m.selection = math.max(1, math.min(m.selection + delta, #m.entries))
        if m.selection <= m.offset then m.offset = m.selection - 1 end
        if m.selection > m.offset + VISIBLE then m.offset = m.selection - VISIBLE end
    else U.model:Move(delta) end
    U.Refresh()
end
function U.Column(delta)
    if U.menu then return end
    U.model:Column(delta)
    U.Refresh()
end
local HOLD_DELAY, HOLD_STEP, HOLD_MAX = 350, 80, 3000
U.held = nil
function U.StopHold()
    U.held = nil
    U.holdToken = (U.holdToken or 0) + 1
end
function U.Hold(key, step, up)
    if up then U.StopHold(); return end
    U.StopHold()
    U.held = key
    local token = U.holdToken
    step()
    local elapsed = HOLD_DELAY
    local function again()
        if U.held ~= key or U.holdToken ~= token or not U.showing or elapsed > HOLD_MAX then return end
        step()
        elapsed = elapsed + HOLD_STEP
        zo_callLater(again, HOLD_STEP)
    end
    zo_callLater(again, HOLD_DELAY)
end
function U.Page(delta)
    if U.menu then return end
    U.Move(delta * VISIBLE)
end
function U.Search()
    U.searchEdit:SetHidden(false)
    U.searchEdit:SetText(U.model.search)
    U.searchEdit:TakeFocus()
end
function U.ApplySearch(text)
    U.model.search = text or ""
    U.model.selection, U.model.offset = 1, 0
    U.model:Rebuild()
    U.Refresh()
end
function U.ProfileMenu(title, callback)
    local entries = {}
    for _, profileName in ipairs(A.profiles) do
        local target = profileName
        entries[#entries + 1] = action(target, function() callback(target) end)
    end
    U.OpenMenu(title, entries)
end
function U.Actions()
    local config = A.store:Config()
    local profile = U.ProfileName()
    local entries = {
        action("All on in " .. profile, function() U.model:Bulk(true); U.Back() end,
            "Turn on every add-on in " .. profile .. "."),
        action("All off in " .. profile, function() U.model:Bulk(false); U.Back() end,
            "Turn off every add-on in " .. profile .. "."),
        action("Copy " .. profile .. " to...", function()
            U.ProfileMenu("Copy " .. profile .. " to", function(target)
                A.Profiles.Duplicate(config, profile, target); U.SettingsChanged(); U.Back(); U.Back()
            end)
        end, "Copy these choices to another profile."),
        action("Reset " .. profile .. " to current", function()
            local inventory = A.engine:Inventory()
            if inventory then A.Profiles.Import(config, profile, inventory); U.model.inventory = inventory; U.SettingsChanged() end
            U.Back()
        end, "Match " .. profile .. " to the add-ons on right now."),
    }
    if U.model.search ~= "" then
        entries[#entries + 1] = action("Clear search", function() U.ApplySearch(""); U.Back() end, "Show every add-on again.")
    end
    local zone = A.Content.Snapshot().zone
    if zone and config.zoneOverrides[zone] then
        entries[#entries + 1] = action("This zone: " .. config.zoneOverrides[zone] .. " (clear)", function()
            config.zoneOverrides[zone] = nil; U.SettingsChanged(); U.Back()
        end, "Let this zone choose its profile again.")
    elseif zone then
        entries[#entries + 1] = action("Always use a profile here", function()
            U.ProfileMenu("This zone uses", function(target)
                config.zoneOverrides[zone] = target; U.SettingsChanged(); U.Back(); U.Back()
            end)
        end, "Pick the profile for the zone you are in.")
    end
    entries[#entries + 1] = action("Settings", U.SettingsMenu)
    U.OpenMenu("Actions", entries)
end
function U.SettingsMenu()
    local config = A.store:Config()
    local entries = {
        action("Same for all characters: " .. (A.store.account.scope == "account" and "Yes" or "No"), function()
            A.store:SetScope(A.store.account.scope == "account" and "character" or "account")
            A.engine:Resume(); U.SettingsChanged(); U.Back(); U.SettingsMenu()
        end, "No: each character keeps its own profiles."),
        action("Restore defaults", function()
            local defaults, previous = A.Profiles.Reset(config, A.inventory)
            defaults.automatic = config.automatic
            local archives = A.store.account.archives
            archives[#archives + 1] = { at = GetTimeStamp(), scope = A.store.account.scope, character = A.store.characterId, config = previous }
            if A.store.account.scope == "character" then A.store.account.characters[A.store.characterId] = defaults else A.store.account.config = defaults end
            A.engine:Resume(); U.SettingsChanged(); U.Back()
        end, "Reset every profile. Can be undone."),
        action("Undo restore", function()
            local archives = A.store.account.archives
            local saved
            for i = #archives, 1, -1 do
                if archives[i].scope == A.store.account.scope and (archives[i].scope ~= "character" or archives[i].character == A.store.characterId) then saved = archives[i]; break end
            end
            if saved then
                local previous = A.Copy(config)
                if A.store.account.scope == "character" then A.store.account.characters[A.store.characterId] = A.Copy(saved.config)
                else A.store.account.config = A.Copy(saved.config) end
                archives[#archives + 1] = { at = GetTimeStamp(), scope = A.store.account.scope, character = A.store.characterId, config = previous }
                A.store:Config().automatic = config.automatic
                A.engine:Resume(); U.SettingsChanged()
            end
            U.Back()
        end, "Bring back the profiles from before the reset."),
    }
    for _, profileName in ipairs(A.profiles) do
        local target = profileName
        entries[#entries + 1] = action(target .. ": " .. (config.profiles[target].enabled and "On" or "Off"), function()
            config.profiles[target].enabled = not config.profiles[target].enabled
            U.SettingsChanged(); U.Back(); U.SettingsMenu()
        end, "Off: never switch to " .. target .. ".")
    end
    if A.store.runtime.phase == "halted" then
        table.insert(entries, 1, action("Resume", function() A.engine:Resume(); U.Back() end,
            "Switching stopped after an error. Start it again."))
    end
    U.OpenMenu("Settings", entries)
end
function U.Refresh()
    if not U.showing or not U.root then return end
    local model = U.model
    local state = A.store.runtime
    local title = "ADD-ON, ADD-OFF"
    if U.menu then title = U.menu.title
    elseif model.search ~= "" then title = "SEARCH: " .. model.search
    elseif state.phase == "halted" then title = title .. "  (PAUSED)" end
    U.title:SetText(title)
    U.nameHeader:SetHidden(U.menu ~= nil)
    for column = 1, #A.profiles do
        U.headers[column]:SetHidden(U.menu ~= nil)
        U.headers[column]:SetColor(column == model.column and 0.94 or 0.65, column == model.column and 0.82 or 0.65, 0.55, 1)
    end
    local offset = U.menu and U.menu.offset or model.offset
    local count = U.menu and #U.menu.entries or #model.rows
    local selection = U.menu and U.menu.selection or model.selection
    for i = 1, VISIBLE do
        local row = U.rows[i]
        local index = offset + i
        row.control:SetHidden(index > count)
        if index <= count then
            row.index = index
            row.highlight:SetHidden(index ~= selection)
            local name = model.rows[index]
            local locked = not U.menu and name == A.name
            row.name:SetText(U.menu and U.menu.entries[index].text or model.inventory.byName[name].title)
            if locked then row.name:SetColor(0.45, 0.45, 0.45, 1) else row.name:SetColor(0.92, 0.90, 0.85, 1) end
            for column = 1, #A.profiles do
                row.cells[column]:SetHidden(U.menu ~= nil)
                if not U.menu then
                    local cell = row.cells[column]
                    cell:SetText(model:Cell(name, column))
                    if locked then cell:SetColor(0.45, 0.45, 0.45, 1)
                    else cell:SetColor(index == selection and column == model.column and 0.97 or 0.70, 0.80, 0.63, 1) end
                end
            end
        end
    end
    if U.keybindsAdded then KEYBIND_STRIP:UpdateKeybindButtonGroup(U.keybinds) end
    local name = model.rows[model.selection]
    U.result:SetText(A.Metrics.Line())
    local entry = U.menu and U.menu.entries[U.menu.selection]
    U.detail:SetText(U.menu and (entry and entry.description or "") or model:Reason(name))
    U.counter:SetText(count == 0 and "0 / 0" or string.format("%d / %d", selection, count))
end
function U.Create()
    local root = WINDOW_MANAGER:CreateTopLevelWindow("AddOnAddOffWindow")
    U.root = root
    root:SetDimensions(W, H)
    local marginTop, buttonBar = 40, 150
    root:SetAnchor(TOP, GuiRoot, TOP, 0, marginTop)
    root:SetScale(math.min(1, (GuiRoot:GetWidth() - 80) / W, (GuiRoot:GetHeight() - marginTop - buttonBar) / H))
    root:SetHidden(true)
    backdrop(root, 0, 0, W, H, {0.07, 0.08, 0.10, 0.98})
    U.title = label(root, "", 40, 24, 1300, 48)
    U.nameHeader = label(root, "ADD-ON", 40, 100, 700, 30)
    U.headers = {}
    for column, profileName in ipairs(A.profiles) do U.headers[column] = label(root, profileName, 580 + (column - 1) * 250, 100, 240, 30) end
    U.rows = {}
    for i = 1, VISIBLE do
        local row = { cells = {} }
        U.rows[i] = row
        row.control = WINDOW_MANAGER:CreateControl(nil, root, CT_CONTROL)
        row.control:SetAnchor(TOPLEFT, root, TOPLEFT, 20, 150 + (i - 1) * 64)
        row.control:SetDimensions(LIST_W, 60)
        row.highlight = backdrop(row.control, 0, 0, LIST_W, 60, {0.23, 0.25, 0.28, 1})
        row.name = label(row.control, "", 20, 8, 520, 34)
        for column = 1, #A.profiles do
            row.cells[column] = label(row.control, "", 560 + (column - 1) * 250, 8, 240, 34)
        end
    end
    U.detail = label(root, "", 40, 810, 1100, 30)
    U.counter = label(root, "", LIST_W - 180, 810, 180, 30)
    backdrop(root, LIST_W + 40, 100, W - LIST_W - 60, 750, {0.11, 0.12, 0.15, 1})
    local x, width, gold = LIST_W + 64, W - LIST_W - 100, { 0.94, 0.82, 0.55, 1 }
    local y = 116
    label(root, "RESULTS", x, y, width, 34):SetColor(unpack(gold))
    y = y + 46
    U.result = label(root, "", x, y, width, 32)
    local help = {
        "", "CONTROLS", "Toggle: change a cell", "Actions: more options", "Search: find an add-on",
        "Previous / Next: profile", "Triggers: page", "Left stick: scroll", "",
        "CELLS", "On: loads here", "Off: does not load", "Libraries are never turned off.", "",
        "Switching reloads the UI.",
    }
    for _, line in ipairs(help) do
        y = y + 38
        local item = label(root, line, x, y, width, 28)
        if line == "CONTROLS" or line == "CELLS" then item:SetColor(unpack(gold)) end
    end
    U.keybinds = {
        alignment = KEYBIND_STRIP_ALIGN_CENTER,
        { name = "Toggle", keybind = "UI_SHORTCUT_PRIMARY", callback = function() U.StopHold(); U.Pick() end },
        { name = "Back", keybind = "UI_SHORTCUT_NEGATIVE", callback = function() U.StopHold(); U.Back() end },
        { name = "Actions", keybind = "UI_SHORTCUT_SECONDARY", callback = function() U.StopHold(); U.Actions() end, visible = function() return not U.menu end },
        { name = "Search", keybind = "UI_SHORTCUT_TERTIARY", callback = function() U.StopHold(); U.Search() end, visible = function() return not U.menu end },
        { name = "Previous", keybind = "UI_SHORTCUT_LEFT_SHOULDER", callback = function() U.StopHold(); U.Column(-1) end, visible = function() return not U.menu end },
        { name = "Next", keybind = "UI_SHORTCUT_RIGHT_SHOULDER", callback = function() U.StopHold(); U.Column(1) end, visible = function() return not U.menu end },
    }
    local function hidden(keybind, step)
        U.keybinds[#U.keybinds + 1] = { name = "", keybind = keybind, ethereal = true, handlesKeyUp = true,
            callback = function(up) U.Hold(keybind, step, up) end }
    end
    hidden("UI_SHORTCUT_INPUT_UP", function() U.Move(-1) end)
    hidden("UI_SHORTCUT_INPUT_DOWN", function() U.Move(1) end)
    hidden("UI_SHORTCUT_INPUT_LEFT", function() U.Column(-1) end)
    hidden("UI_SHORTCUT_INPUT_RIGHT", function() U.Column(1) end)
    hidden("UI_SHORTCUT_LEFT_TRIGGER", function() U.Page(-1) end)
    hidden("UI_SHORTCUT_RIGHT_TRIGGER", function() U.Page(1) end)
    U.scene = ZO_Scene:New("AddOnAddOffScene", SCENE_MANAGER)
    U.scene:AddFragment(ZO_FadeSceneFragment:New(root))
    local group = FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW
    if group then
        U.scene:AddFragmentGroup(group)
    else
        U.scene:AddFragment(UI_SHORTCUTS_ACTION_LAYER_FRAGMENT)
        U.scene:AddFragment(GAMEPAD_UI_MODE_FRAGMENT)
        U.scene:AddFragment(KEYBIND_STRIP_GAMEPAD_FRAGMENT)
        U.scene:AddFragment(KEYBIND_STRIP_GAMEPAD_BACKDROP_FRAGMENT)
    end
    local function addKeybinds()
        if U.keybindsAdded then KEYBIND_STRIP:RemoveKeybindButtonGroup(U.keybinds) end
        KEYBIND_STRIP:AddKeybindButtonGroup(U.keybinds)
        U.keybindsAdded = true
    end
    local function removeKeybinds()
        if U.keybindsAdded then KEYBIND_STRIP:RemoveKeybindButtonGroup(U.keybinds) end
        U.keybindsAdded = false
    end
    U.scene:RegisterCallback("StateChange", function(_, state)
        if state == SCENE_SHOWING then
            U.showing = true
            A.Controller.UpdateListening()
            U.Refresh()
        elseif state == SCENE_SHOWN then
            addKeybinds()
            U.Refresh()
        elseif state == SCENE_HIDING then
            U.StopHold()
            removeKeybinds()
        elseif state == SCENE_HIDDEN then
            U.showing = false
            removeKeybinds()
            A.Controller.UpdateListening()
        end
    end)
    local edit = WINDOW_MANAGER:CreateControl(nil, root, CT_EDITBOX)
    U.searchEdit = edit
    edit:SetAnchor(TOPLEFT, root, TOPLEFT, 40, 24)
    edit:SetDimensions(1700, 64)
    edit:SetFont("$(GAMEPAD_MEDIUM_FONT)|48|soft-shadow-thin")
    edit:SetMaxInputChars(80)
    edit:SetHidden(true)
    local function finish(control)
        control:SetHidden(true)
        U.ApplySearch(control:GetText())
    end
    edit:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    edit:SetHandler("OnFocusLost", finish)
end
function U.Open()
    if not A.engine or not A.engine.active or IsUnitInCombat("player") then return end
    if not KEYBIND_STRIP or not ZO_Scene then
        A.Diagnostics.Notify("Add-on, Add-off UI unavailable")
        return
    end
    local inventory = A.engine:Inventory()
    if not inventory then return end
    A.Profiles.Reconcile(A.store:Config(), inventory)
    U.model = A.MatrixModel.New(inventory, A.store:Config())
    U.model:Rebuild()
    U.menu, U.history = nil, {}
    if not U.root then U.Create() end
    SCENE_MANAGER:Push("AddOnAddOffScene")
end
local ART_W, ART_H = 1680, 1050
local SPIN_PER_MS = -math.pi * 2 * 0.01 * 60 / 1000
local FADE_IN = 200
local MUNGE = "EsoUI/Art/Screens_App/Gamepad/MungeBar_Loading-1024x256.dds"
local function texture(parent, file)
    local control = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
    if file then control:SetTexture(file) end
    return control
end
local function pictureReady()
    return U.coverArt:IsHidden() or not U.coverArt.IsTextureLoaded or U.coverArt:IsTextureLoaded()
end
local function buildCover()
    local cover = WINDOW_MANAGER:CreateTopLevelWindow("AddOnAddOffCover")
    cover:SetAnchorFill(GuiRoot)
    if cover.SetDrawTier and DT_HIGH then cover:SetDrawTier(DT_HIGH) end
    if cover.SetDrawLayer and DL_OVERLAY then cover:SetDrawLayer(DL_OVERLAY) end
    cover:SetHidden(true)
    local fill = WINDOW_MANAGER:CreateControl(nil, cover, CT_BACKDROP)
    fill:SetAnchorFill(cover)
    fill:SetCenterColor(0, 0, 0, 1)
    fill:SetEdgeColor(0, 0, 0, 1)
    local art = texture(cover)
    art:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    art:SetTextureCoords(0, 1, 0, 0.9980988)
    local top = texture(cover, MUNGE)
    top:SetAnchor(TOPLEFT, cover, TOPLEFT, 0, -40)
    top:SetAnchor(TOPRIGHT, cover, TOPRIGHT, 0, -40)
    top:SetHeight(256)
    top:SetTextureCoords(1, 0, 1, 0.01)
    local bottom = texture(cover, MUNGE)
    bottom:SetAnchor(BOTTOMLEFT, cover, BOTTOMLEFT, 0, 40)
    bottom:SetAnchor(BOTTOMRIGHT, cover, BOTTOMRIGHT, 0, 40)
    bottom:SetHeight(256)
    bottom:SetTextureCoords(1, 0, -0.01, 1)
    local line = WINDOW_MANAGER:CreateControl(nil, cover, CT_LABEL)
    line:SetFont("ZoFontGamepad42")
    line:SetColor(1, 1, 1, 1)
    line:SetWidth(1280)
    if line.SetHorizontalAlignment and TEXT_ALIGN_CENTER then line:SetHorizontalAlignment(TEXT_ALIGN_CENTER) end
    line:SetAnchor(BOTTOM, bottom, TOP, 0, 0)
    local band = texture(cover, "EsoUI/Art/Screens_App/Gamepad/gp_Loading_Text_Background-1024x256.dds")
    band:SetAnchor(TOPLEFT, line, TOPLEFT, -300, -100)
    band:SetAnchor(BOTTOMRIGHT, line, BOTTOMRIGHT, 300, 100)
    local sign = WINDOW_MANAGER:CreateControl(nil, cover, CT_LABEL)
    sign:SetFont("ZoFontGamepad61")
    sign:SetColor(0.77, 0.76, 0.62, 1)
    sign:SetAnchor(BOTTOM, line, TOP, 0, -5)
    sign:SetText("ADD-ON, ADD-OFF")
    line:SetDrawLevel(2); sign:SetDrawLevel(2); band:SetDrawLevel(1)
    local spinner = texture(cover, "EsoUI/Art/LoadScreen/Gamepad/load_ouroboros.dds")
    spinner:SetDimensions(128, 128)
    spinner:SetAnchor(BOTTOM, cover, BOTTOM, 0, -60)
    cover:SetHandler("OnUpdate", function()
        local now = GetFrameTimeMilliseconds()
        spinner:SetTextureRotation(((now - U.coverShownAt) * SPIN_PER_MS) % (math.pi * 2))
        local ready = pictureReady()
        local plan = U.coverPlan
        if plan and not U.coverFadeAt then
            local gameScreenGone = (GetGuiHidden and GetGuiHidden("app")) or now >= plan.fallback
            if gameScreenGone then
                plan.goneAt = plan.goneAt or now
                if ready or now >= plan.goneAt + plan.pictureWait then
                    if not ready then art:SetHidden(true) end
                    U.coverFadeAt = now
                    U.HideHud()
                end
            end
        end
        local alpha = math.min(1, (now - U.coverShownAt) / FADE_IN)
        if U.coverFadeAt then
            local out = 1 - (now - U.coverFadeAt) / plan.fade
            alpha = math.min(alpha, out)
            if out <= 0 then
                cover:SetAlpha(0)
                U.Uncover(true)
                if plan.done then plan.done() end
                return
            end
        end
        cover:SetAlpha(math.max(0, alpha))
    end)
    U.cover, U.coverFill, U.coverArt, U.coverLine, U.coverSign = cover, fill, art, line, sign
end
function U.PrepareCover(file)
    if not WINDOW_MANAGER or not GuiRoot or not file then return end
    if not U.cover then buildCover() end
    U.coverArt:SetTexture(file)
end
function U.Cover(file, line, plan)
    if not WINDOW_MANAGER or not GuiRoot then return end
    if not U.cover then buildCover() end
    local w, h = GuiRoot:GetWidth(), GuiRoot:GetHeight()
    if ART_W / ART_H > w / h then U.coverArt:SetDimensions(ART_W * h / ART_H, h)
    else U.coverArt:SetDimensions(w, ART_H * w / ART_W) end
    if file and U.coverArt:GetTextureFileName() ~= file then U.coverArt:SetTexture(file) end
    U.coverArt:SetHidden(not file)
    U.coverFill:SetHidden(true)
    if GetGuiHidden and not GetGuiHidden("app") then U.HideHud() end
    U.coverLine:SetText(line or "")
    local now = GetFrameTimeMilliseconds()
    U.coverShownAt, U.coverFadeAt = now, nil
    U.coverPlan = plan and { fallback = now + plan.fallback, pictureWait = plan.pictureWait, fade = plan.fade, done = plan.done }
    U.cover:SetAlpha(0)
    U.cover:SetHidden(false)
end
function U.HideHud()
    if not SCENE_MANAGER or not ZO_Scene then return end
    if not U.blankScene then U.blankScene = ZO_Scene:New("AddOnAddOffBlank", SCENE_MANAGER) end
    SCENE_MANAGER:Show("AddOnAddOffBlank")
end
function U.Uncover(keepHud)
    if U.cover then U.cover:SetHidden(true) end
    U.coverFadeAt, U.coverPlan = nil, nil
    if not keepHud and U.blankScene and SCENE_MANAGER and SCENE_MANAGER:IsShowing("AddOnAddOffBlank") then
        SCENE_MANAGER:Show("hud")
    end
end
function U.Close()
    U.menu, U.history = nil, {}
    if U.showing then SCENE_MANAGER:Hide("AddOnAddOffScene") end
end
function U.ToGame()
    U.menu, U.history = nil, {}
    if not SCENE_MANAGER then return end
    if SCENE_MANAGER.ClearSceneStack then SCENE_MANAGER:ClearSceneStack() end
    SCENE_MANAGER:Show("hud")
end
function U.Init()
    if LibHarvensAddonSettings then
        local lib = LibHarvensAddonSettings
        U.panel = lib:AddAddon("Add-on, Add-off", { allowDefaults = false })
        U.panel:AddSetting({ type = lib.ST_BUTTON, label = "Profiles", buttonText = "Open", clickHandler = U.Open,
            tooltip = "Choose the add-ons for each activity." })
        U.panel:AddSetting({ type = lib.ST_CHECKBOX, label = "Enabled", default = true,
            tooltip = "Off: never switch add-ons.",
            getFunction = function() return A.store:Config().automatic end,
            setFunction = function(value)
                A.store:Config().automatic = value
                A.store:Config().revision = A.store:Config().revision + 1
                if value then A.engine:Resume() end
            end })
        U.panel:AddSetting({ type = lib.ST_BUTTON, label = "Recovery", buttonText = "Restore",
            clickHandler = A.Controller.Recover, tooltip = "Restore the last working add-ons and turn this off." })
    else
        A.Diagnostics.Notify("Add-on, Add-off: settings library missing")
    end
end
