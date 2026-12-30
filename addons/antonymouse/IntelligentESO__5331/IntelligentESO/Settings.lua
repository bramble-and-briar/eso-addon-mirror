-- Per-character choices. The generated data defers allocation until initialize().
IntelligentESOSettings = {}
local settings = IntelligentESOSettings
local preferences, say, voices, loaded
local byName, resolved = {}, {}
local hint = "For this character. Reload the UI to apply vocabulary changes."

-- ESO definition IDs are speaker identities. Pack numbers are editorial IDs.
function settings.resolve(id)
    if not id or id == 0 or not GetCompanionName then return 0 end
    if resolved[id] then return resolved[id] end
    local name = GetCompanionName(id)
    if not name or name == "" then return 0 end
    name = zo_strformat(SI_UNIT_NAME, name):lower()
    resolved[id] = byName[name]
    return resolved[id] or 0
end

local function options()
    local rows = {{
        type="checkbox", name="Enable companion dialogue",
        getFunc=function() return preferences.enabled end,
        setFunc=function(on) IntelligentESOLive.command(on and "dialogue on" or "dialogue off") end,
    }, {
        type="checkbox", name="Collect diagnostics",
        tooltip="Save dialogue counters, timings and the last 256 decisions for this character.",
        getFunc=function() return preferences.diagnostics end,
        setFunc=function(on) IntelligentESOLive.command(on and "diagnostics on" or "diagnostics off") end,
    }}
    for _, voice in ipairs(voices) do
        local id = voice.id
        rows[#rows+1] = {
            type="checkbox", name=voice.name, requiresReload=true,
            getFunc=function() return preferences.voices[id] == true end,
            setFunc=function(on) preferences.voices[id] = on end,
        }
    end
    return rows
end

local function registerPanel()
    local rows = options()
    if LibAddonMenu2 then
        local panel = "IntelligentESOOptions"
        LibAddonMenu2:RegisterAddonPanel(panel, {
            type="panel", name="IntelligentESO", registerForRefresh=true,
        })
        table.insert(rows, 3, {type="header", name="Companion vocabularies"})
        table.insert(rows, 4, {type="description", text=hint})
        LibAddonMenu2:RegisterOptionControls(panel, rows)
        return
    end
    -- Standalone keyboard Settings entry, using the same controls and fragment
    -- lifetime as the built-in game menu. No required library installation.
    if not ZO_GameMenu_AddSettingPanel then return end
    local key = "IntelligentESOSettingsPanel"
    local window = WINDOW_MANAGER:CreateTopLevelWindow(key)
    window:SetDimensions(610, 590)
    window:SetHidden(true)
    local fragment = ZO_FadeSceneFragment:New(window)
    local function label(text, y, font)
        local control = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
        control:SetAnchor(TOPLEFT, window, TOPLEFT, 10, y)
        control:SetFont(font or "ZoFontWinH4")
        control:SetText(text)
    end
    local function button(suffix, x, y, width, callback)
        local control = WINDOW_MANAGER:CreateControlFromVirtual(key .. suffix, window, "ZO_DefaultButton")
        control:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
        control:SetWidth(width)
        control:SetHandler("OnClicked", callback)
        return control
    end
    label("IntelligentESO", 0, "ZoFontWinH1")
    label("Companion vocabularies", 144, "ZoFontWinH2")
    label(hint, 181, "ZoFontGame")
    local buttons = {}
    local function refresh()
        for i, row in ipairs(rows) do
            local on = row.getFunc()
            local pending = row.requiresReload and loaded[voices[i-2].id] ~= on
            buttons[i]:SetText((on and "On" or "Off") .. (pending and " *" or ""))
        end
    end
    for i, row in ipairs(rows) do
        local y = row.requiresReload and 215 + (i-3)*38 or 52 + (i-1)*41
        label(row.name, y)
        buttons[i] = button(i, 355, y, 155, function()
            row.setFunc(not row.getFunc())
            refresh()
        end)
    end
    button("Apply", 350, 528, 165, function() ReloadUI() end):SetText("Reload UI")
    label("* Pending reload", 530, "ZoFontGame")
    ZO_GameMenu_AddSettingPanel({
        name="IntelligentESO",
        callback=function(_, anchor)
            if anchor then anchor(window) else ZO_ReanchorControlForLeftSidePanel(window) end
            refresh()
            SCENE_MANAGER:AddFragment(fragment)
        end,
        unselectedCallback=function() SCENE_MANAGER:RemoveFragment(fragment) end,
    })
end

function settings.initialize(saved, log)
    local pack = IntelligentESODialogueData
    saved.preferences = saved.preferences or {}
    preferences, say, voices, loaded = saved.preferences, log, pack.voices, {}
    preferences.enabled = preferences.enabled == true
    preferences.diagnostics = preferences.diagnostics == true
    preferences.voices = preferences.voices or {[1]=true}
    for _, voice in ipairs(voices) do
        byName[voice.name:lower()] = voice.id
        for _, alias in ipairs(voice.aliases) do byName[alias:lower()] = voice.id end
        loaded[voice.id] = preferences.voices[voice.id] == true
    end
    pack.load(loaded)
    registerPanel()
end

function settings.activeStatus()
    local id = GetActiveCompanionDefId() or 0
    if id == 0 then return "No active companion." end
    local current = settings.resolve(id)
    for _, voice in ipairs(voices) do
        if voice.id == current then
            if loaded[current] then return voice.name .. " vocabulary loaded." end
            if preferences.voices[current] then return voice.name .. " pending /reloadui." end
            return voice.name .. " vocabulary off. Use /ieso packs " .. voice.key .. " on and /reloadui."
        end
    end
    return "No matching English vocabulary for companion " .. id .. "."
end

function settings.command(arg)
    if arg == "packs" then
        for _, voice in ipairs(voices) do
            local id = voice.id
            local pending = loaded[id] ~= (preferences.voices[id] == true)
            say(voice.key .. " " .. (loaded[id] and "on" or "off")
                .. (pending and (loaded[id] and " -> off" or " -> on") or ""))
        end
        return say("/ieso packs <name|all> on|off. Apply changes with /reloadui.")
    end
    local key, choice = arg:match("^packs%s+(%a+)%s+(%a+)$")
    if choice == "on" or choice == "off" then
        local matched = false
        for _, voice in ipairs(voices) do
            if voice.key == key or key == "all" then
                preferences.voices[voice.id], matched = choice == "on", true
            end
        end
        if matched then return say(key .. " " .. choice .. " saved. Apply with /reloadui.") end
    end
    say("Use /ieso packs to list vocabulary names and settings.")
end
