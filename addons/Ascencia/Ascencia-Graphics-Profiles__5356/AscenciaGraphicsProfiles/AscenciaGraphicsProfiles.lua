local ADDON, PREFIX = "AscenciaGraphicsProfiles", "[AGFX] "
local MAX_PROFILES = 30
-- Quality/performance settings from the stock PC Video panel; no preset or display mode.
local OPTIONS = {
    {"VSYNC", "VSync"}, {"USE_BACKGROUND_FPS_LIMIT", "Background FPS limiter"},
    {"BACKGROUND_FPS_LIMIT", "Background FPS limit"},
    {"MIP_LOAD_SKIP_LEVELS", "Texture quality"}, {"SUB_SAMPLING", "Subsampling"},
    {"SHADOWS", "Shadows"}, {"SCREENSPACE_WATER_REFLECTION_QUALITY", "Screen-space reflections"},
    {"PLANAR_WATER_REFLECTION_QUALITY", "Planar water reflections"},
    {"PFX_GLOBAL_MAXIMUM", "Maximum particles"}, {"PFX_SUPPRESS_DISTANCE", "Particle distance"},
    {"VIEW_DISTANCE", "View distance"}, {"AMBIENT_OCCLUSION_TYPE", "Ambient occlusion"},
    {"OCCLUSION_CULLING_ENABLED", "Occlusion culling (Windows)"},
    {"CLUTTER_2D_QUALITY", "Grass/clutter"}, {"DEPTH_OF_FIELD_MODE", "Depth of field"},
    {"CHARACTER_RESOLUTION", "Character resolution"}, {"BLOOM", "Bloom"},
    {"DISTORTION", "Distortion"}, {"GOD_RAYS", "God rays"},
    {"SHOW_ADDITIONAL_ALLY_EFFECTS", "Additional ally effects"},
    {"VFX_SELF_INTENSITY", "Own effect intensity"},
    {"VFX_FRIENDLY_INTENSITY", "Friendly effect intensity"},
    {"VFX_ENEMY_INTENSITY", "Enemy effect intensity"},
    {"GAMMA_ADJUSTMENT", "SDR gamma"},
    {"ANTIALIASING_TYPE", "Basic antialiasing"},
}
local db, busy, supported = nil, false, {}

local function say(s) d(PREFIX .. s) end

local function clean(s)
    return (s or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("%s+", " ")
end

local function nameKey(s)
    -- Byte cap supports spaces and UTF-8 accents, without accepting ESO chat markup.
    if s == "" or #s > 64 or s:find("[%c|]") then return nil end
    return s:lower()
end

local function value(raw)
    if type(raw) ~= "string" and type(raw) ~= "number" then return nil end
    local n = tonumber(raw)
    if not n or n ~= n or n < -1000000000 or n > 1000000000 then return nil end
    return tostring(raw)
end

local function getGraphics(id)
    if type(id) ~= "number" then return nil end
    local ok, raw = pcall(GetSetting, SETTING_TYPE_GRAPHICS, id)
    if ok then return value(raw) end
end

local function basicAA(raw)
    local n = tonumber(raw)
    if not n then return false end
    return n == ANTIALIASING_TYPE_NONE or n == ANTIALIASING_TYPE_FXAA or n == ANTIALIASING_TYPE_TAA
end

local function safeValue(o, raw)
    local v = value(raw)
    if not v then return nil end
    if o.key == "GAMMA_ADJUSTMENT" then
        local n = tonumber(v)
        if n < 75 or n > 150 then return nil end
    elseif o.key == "ANTIALIASING_TYPE" and not basicAA(v) then
        return nil
    end
    return v
end

local function read(o)
    if o.key == "GAMMA_ADJUSTMENT" then
        if not db.extra or type(IsSystemUsingHDR) ~= "function" then return nil end
        local ok, hdr = pcall(IsSystemUsingHDR)
        if not ok or hdr ~= false then return nil end
    elseif o.key == "ANTIALIASING_TYPE" then
        if not db.extra or type(FSR_MODE_OFF) ~= "number" then return nil end
        local fsr = getGraphics(GRAPHICS_SETTING_FSR_MODE)
        if not fsr or tonumber(fsr) ~= FSR_MODE_OFF then return nil end
    end
    -- For AA, this also prevents switchover out of DLSS, DLAA/NVAA or unknown modes.
    return safeValue(o, getGraphics(o.id))
end

local function inCombat()
    if type(IsUnitInCombat) ~= "function" then return true end
    local ok, fighting = pcall(IsUnitInCombat, "player")
    return not ok or fighting ~= false
end

local function isAvailable(o)
    if o.key ~= "OCCLUSION_CULLING_ENABLED" then return true end
    return type(ZO_IsWindowsUI) ~= "function" or ZO_IsWindowsUI()
end

local function snapshot()
    local t, count = {}, 0
    for _, o in ipairs(supported) do
        local v = read(o)
        if v then t[o.key], count = v, count + 1 end
    end
    return t, count
end

local function save(name, key, replace)
    local prior = db.profiles[key]
    if prior and not replace then say("A profile with that name exists. Use /agfx replace " .. name .. " to overwrite it."); return end
    if not prior and replace then say("Profile not found."); return end
    if not prior then
        local n = 0
        for _ in pairs(db.profiles) do n = n + 1 end
        if n >= MAX_PROFILES then say("Profile limit reached (30). Delete one first."); return end
    end
    local values, count = snapshot()
    if count == 0 then say("No supported settings were readable; nothing saved."); return end
    db.profiles[key] = {name = name, values = values}
    say(("Saved '%s' (%d settings)."):format(name, count))
end

local function sortedProfiles()
    local entries = {}
    for key, entry in pairs(db.profiles) do
        if type(entry) == "table" and type(entry.values) == "table" and type(entry.name) == "string" and nameKey(entry.name) == key then
            entries[#entries + 1] = entry.name
        end
    end
    table.sort(entries, function(a, b) return a:lower() < b:lower() end)
    return entries
end

local function finish(job)
    local yes, out = job.same, {}
    for _, row in ipairs(job.rows) do
        local actual = read(row.o)
        if not row.error and actual and tonumber(actual) == tonumber(row.target) then
            yes = yes + 1
        else
            out[#out + 1] = row.o.label
        end
    end
    busy = false
    say(("%s: %d / %d settings match the saved values; %d unsupported or unreadable."):format(job.title, yes, job.total, job.skipped))
    if job.applyFailed then say("ESO did not confirm ApplySettings. Check Settings > Video; use /agfx undo if needed.") end
    if #out > 0 then say("Not confirmed: " .. table.concat(out, ", ") .. ". Check Settings > Video; use /agfx undo if needed.") end
    if yes == job.total and #out == 0 and not job.applyFailed then
        say("Profile values verified in the client. No automatic UI reload.")
    end
end

local function apply(values, title, undoing)
    if inCombat() then say("Get out of combat before changing graphics. No settings changed."); return end
    local job = {title = title, rows = {}, skipped = 0, same = 0, total = 0}
    local before = {}
    local seen = {}
    for _, o in ipairs(supported) do
        local raw = values[o.key]
        if raw ~= nil then
            seen[o.key] = true
            job.total = job.total + 1
            local target, current = safeValue(o, raw), read(o)
            if not target or not current then
                job.skipped = job.skipped + 1
            elseif tonumber(target) == tonumber(current) then
                job.same = job.same + 1
            else
                before[o.key] = current
                job.rows[#job.rows + 1] = {o = o, target = target}
            end
        end
    end
    for key in pairs(values) do
        if not seen[key] then job.total, job.skipped = job.total + 1, job.skipped + 1 end
    end
    if #job.rows == 0 then finish(job); return end
    -- Mirror the stock Video panel Apply button once for the whole batch. In
    -- ESO, IsSettingDeferred refers to lazy loading, not whether Apply is needed.
    if type(ApplySettings) ~= "function" then say("ApplySettings is not available; no settings changed."); return end
    if KEYBOARD_OPTIONS and type(KEYBOARD_OPTIONS.IsShowing) == "function" then
        local ok, showing = pcall(KEYBOARD_OPTIONS.IsShowing, KEYBOARD_OPTIONS)
        if ok and showing then say("Close Settings and finish or cancel its pending changes before loading a profile."); return end
    end
    if GAMEPAD_OPTIONS and type(GAMEPAD_OPTIONS.IsShowing) == "function" then
        local ok, showing = pcall(GAMEPAD_OPTIONS.IsShowing, GAMEPAD_OPTIONS)
        if ok and showing then say("Close Settings before loading a profile."); return end
    end
    if not undoing then db.undo = before end
    busy = true
    local saveOption = SETTINGS_SET_OPTION_SAVE_TO_PERSISTED_DATA
    local accepted = 0
    for _, row in ipairs(job.rows) do
        local ok, result
        if type(saveOption) == "number" then
            ok, result = pcall(SetSetting, SETTING_TYPE_GRAPHICS, row.o.id, row.target, saveOption)
        else
            ok, result = pcall(SetSetting, SETTING_TYPE_GRAPHICS, row.o.id, row.target)
        end
        row.error = not ok or result == false
        if not row.error then accepted = accepted + 1 end
    end
    if accepted > 0 then
        local ok, result = pcall(ApplySettings)
        job.applyFailed = not ok or result == false
    end
    if type(zo_callLater) == "function" then
        local ok = pcall(zo_callLater, function() finish(job) end, 1200)
        if not ok then finish(job) end
    else
        finish(job)
    end
end

local function diff(values, name)
    local same, total, skipped, seen, changed = 0, 0, 0, {}, {}
    for _, o in ipairs(supported) do
        if values[o.key] ~= nil then
            seen[o.key], total = true, total + 1
            local a, b = read(o), safeValue(o, values[o.key])
            if not a or not b then
                skipped = skipped + 1
            elseif tonumber(a) == tonumber(b) then
                same = same + 1
            else
                changed[#changed + 1] = o.label
            end
        end
    end
    for k in pairs(values) do if not seen[k] then skipped, total = skipped + 1, total + 1 end end
    say(("'%s': %d / %d match, %d differ, %d unavailable. No settings changed."):format(name, same, total, #changed, skipped))
    for start = 1, #changed, 6 do
        say(table.concat(changed, ", ", start, math.min(start + 5, #changed)))
    end
end

local function help()
    say("/agfx save <name>  |  /agfx list  |  /agfx load <name>")
    say("/agfx replace <name>  |  /agfx delete <name>  |  /agfx undo")
    say("/agfx diff <name>  |  /agfx rename <name> -> <new name>")
    say("/agfx extra on|off|status  |  /agfx status")
    say("/agfx reloadui (optional, outside combat)")
end

local function slash(raw)
    local cmd, name = clean(raw):match("^(%S+)%s*(.-)$")
    cmd, name = (cmd or "help"):lower(), clean(name)
    if busy then say("Wait for the current profile check to finish."); return end
    if cmd == "help" then help(); return end
    if cmd == "extra" then
        local opt = name:lower()
        if opt == "on" or opt == "off" then db.extra = opt == "on" end
        say("Optional video settings: " .. (db.extra and "on" or "off") .. " (SDR gamma and basic AA where supported). /agfx extra on|off|status")
        return
    end
    if cmd == "rename" then
        local old, new = name:match("^(.-)%s+%-%>%s+(.+)$")
        old, new = clean(old), clean(new)
        local oldKey, newKey = nameKey(old), nameKey(new)
        if not oldKey or not newKey then say("Use /agfx rename <old name> -> <new name>."); return end
        local entry = db.profiles[oldKey]
        if type(entry) ~= "table" or type(entry.values) ~= "table" then say("Profile not found."); return end
        if oldKey ~= newKey and db.profiles[newKey] then say("That profile name is already in use."); return end
        db.profiles[oldKey] = nil
        entry.name = new
        db.profiles[newKey] = entry
        say(("Renamed '%s' to '%s'. No settings changed."):format(old, new))
        return
    end
    if cmd == "list" then
        local names = sortedProfiles()
        if #names == 0 then say("No profiles saved yet. Try /agfx save Vateshran."); return end
        for start = 1, #names, 4 do
            say(table.concat(names, "  |  ", start, math.min(start + 3, #names)))
        end
        return
    end
    if cmd == "status" then
        local _, n = snapshot()
        say(("%d/%d whitelisted settings currently readable. No automatic switching or reload."):format(n, #OPTIONS))
        return
    end
    if cmd == "undo" then
        if type(db.undo) ~= "table" or next(db.undo) == nil then say("No previous load to undo."); return end
        apply(db.undo, "Undo", true)
        return
    end
    if cmd == "reloadui" then
        if inCombat() then say("Get out of combat before reloading the UI."); return end
        if type(ReloadUI) == "function" then
            local ok, result = pcall(ReloadUI)
            if not ok or result == false then say("Use the base game /reloadui command instead.") end
        else
            say("Use the base game /reloadui command instead.")
        end
        return
    end
    if cmd ~= "save" and cmd ~= "load" and cmd ~= "replace" and cmd ~= "delete" and cmd ~= "diff" then help(); return end
    local key = nameKey(name)
    if not key then say("Give a profile name (1 to 64 bytes, without chat markup)."); return end
    if cmd == "save" or cmd == "replace" then save(name, key, cmd == "replace"); return end
    local entry = db.profiles[key]
    if type(entry) ~= "table" or type(entry.values) ~= "table" then say("Profile not found. Try /agfx list."); return end
    if cmd == "diff" then diff(entry.values, name); return end
    if cmd == "delete" then
        db.profiles[key] = nil
        say("Deleted '" .. name .. "'. No graphics settings changed.")
    else
        apply(entry.values, "Loaded '" .. name .. "'", false)
    end
end

local function loadAddon(_, addonName)
    if addonName ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    if type(IsConsoleUI) == "function" and IsConsoleUI() then return end
    if type(GetSetting) ~= "function" or type(SetSetting) ~= "function" or type(SETTING_TYPE_GRAPHICS) ~= "number" then
        return
    end
    for _, item in ipairs(OPTIONS) do
        local o = {key = item[1], label = item[2], id = _G["GRAPHICS_SETTING_" .. item[1]]}
        if type(o.id) == "number" and isAvailable(o) then supported[#supported + 1] = o end
    end
    db = ZO_SavedVars:NewAccountWide("AscenciaGraphicsProfilesSaved", 1, nil, {profiles = {}})
    if type(db.profiles) ~= "table" then db.profiles = {} end
    db.extra = db.extra == true
    if SLASH_COMMANDS["/agfx"] == nil then SLASH_COMMANDS["/agfx"] = slash end
    SLASH_COMMANDS["/ascenciagfx"] = slash
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, loadAddon)
