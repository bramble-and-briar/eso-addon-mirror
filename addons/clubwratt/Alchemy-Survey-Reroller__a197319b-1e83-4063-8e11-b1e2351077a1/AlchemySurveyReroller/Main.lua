local A = AlchemySurveyReroller

local function Initialize()
    A.state = A.State.Create()
    A.state.savedVars = ZO_SavedVars:NewAccountWide(A.savedVarsName, 1, nil, A.State.CreateSavedVarsDefaults())
    local sv = A.state.savedVars
    local s = sv.settings
    if type(sv.zoneGold) ~= "table" then sv.zoneGold = {} end   -- 0.6.0
    -- Colours added after 0.1.0. Filled here too, in case the saved settings table is taken as it was saved.
    local defaults = A.State.CreateSavedVarsDefaults().settings
    for _, key in ipairs({ "unreadColor", "otherColor", "emptyColor", "rerollColor" }) do
        if type(s[key]) ~= "table" then s[key] = defaults[key] end
    end
    -- Defaults that changed. Saved settings still at an earlier default follow; a size or colour the player chose
    -- stays. (`settingsVersion` is absent from the defaults, so it reads nil until set here.)
    --   2 (0.2.0)  larger dots
    --   3 (0.3.1)  wanted colour as bright a purple as there is (0.1.0 green, 0.2.0 a pale violet)
    --   4 (0.5.0)  other plants' dots a vivid green (grey, which read as white in game)
    local version = sv.settingsVersion or 1
    if version < 4 then
        -- within a hundredth: a saved number may come back rounded
        local function Is(c, r, g, b) return math.abs(c.r - r) < 0.01 and math.abs(c.g - g) < 0.01 and math.abs(c.b - b) < 0.01 end
        local wanted, other = s.wantedColor, s.otherColor
        if version < 2 and s.dotSizeCm == 40 then s.dotSizeCm = 55 end
        if Is(wanted, 0.2, 1.0, 0.3) or Is(wanted, 0.6, 0.4, 1.0) then wanted.r, wanted.g, wanted.b, wanted.a = 0.9, 0.0, 1.0, 1.0 end
        if Is(other, 0.6, 0.6, 0.6) then other.r, other.g, other.b, other.a = 0.1, 1.0, 0.2, 1.0 end
        sv.settingsVersion = 4
    end
    --   5 (0.8.0)  the places of the dots are taken anew (0.7.0 kept moving them, and saved where they ended up);
    --              a site that only ever showed one survey node is forgotten (one alone is no site any more)
    if version < 5 then
        for _, sites in pairs(sv.sites) do
            for i = #sites, 1, -1 do
                local site = sites[i]
                site.anchors = nil
                if not site.cluster and not site.manual and (site.n or 0) < 2 then table.remove(sites, i) end
            end
        end
        sv.settingsVersion = 5
    end
    A.Detection.Initialize()
    A.Bag.Initialize()
    A.Survey.Initialize()
    A.Markers.Initialize()
    A.Settings.Initialize()
    SLASH_COMMANDS["/asr"] = A.Slash.Handle
end

EVENT_MANAGER:RegisterForEvent(A.name, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName == A.name then
        EVENT_MANAGER:UnregisterForEvent(A.name, EVENT_ADD_ON_LOADED)
        Initialize()
    end
end)
