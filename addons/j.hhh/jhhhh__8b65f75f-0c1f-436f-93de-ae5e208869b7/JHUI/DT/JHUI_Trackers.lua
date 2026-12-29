-- JH UI integration of two original DebuffTracker exports (SkullElf, 5.21.24).
local DT = JHUI_DebuffTracker
local M = MyUIMover
local profileSettings = { smoothTimers = false, snapToGrid = false, penTargetResist = 0 }
DT.Profiles.Settings = function() return profileSettings end
DT.Engine.byId = {}
DT.Engine.UpdateMs = function() return 100 end
DT.Engine.RequestUpdate = function() end
-- Only bar displays are loaded. Above-head rendering is not needed.
DT.World.SetActive = function() end
local trackers = {}
local function trackerState(t, now)
    local stat = t.trigger.stat
    local value, max, unit = DT.Stats.Value(stat, now, "reticleover")
    value, max = tonumber(value) or 0, tonumber(max) or 0
    return { key="stat", active=true, name=t.name, icon=t.iconOverride,
        stat=stat, value=value, max=max > 0 and max or nil,
        pct=max > 0 and math.min(100, math.max(0, value / max * 100)) or 100,
        text=tostring(math.floor(value+0.5)),
        detail=unit and table.concat(unit.list, ", ") or "" }
end
local errors = {}
local function report(err)
    local message=tostring(err)
    if not errors[message] then errors[message]=true; if d then d("JH UI stat trackers: "..message) end end
end
local function Update()
    if M.Vars.StatTrackersEnabled == false then return end
    local now = DT.Util.Now()
    -- Refresh the original DT target scan on every 100-ms update, including camera/target changes.
    DT.Effects.MarkDirty("reticleover")
    for _, t in ipairs(trackers) do
        local ok, err=pcall(function()
            local display=DT.Displays.Get(t.id)
            if display then display:Render(t, {trackerState(t,now)}, now, {}, {}, false) end
        end)
        if not ok then report(err) end
    end
end
local function Init()
    for _, text in ipairs(DT.Exports) do
        local kind, t=DT.Serializer.Import(text)
        if kind~="T" or type(t)~="table" then error("Invalid DebuffTracker export: "..tostring(t)) end
        t=DT.Schema.Normalize(t)
        -- The original texture is stored at a new path only; the bytes are identical.
        t.display.texture=t.display.texture:gsub("^DebuffTracker/", "JHUI/DT/")
        trackers[#trackers+1]=t
        DT.Engine.byId[t.id]=t
    end
    assert(#trackers==2 and DT.Engine.byId["t6afa03c82"] and DT.Engine.byId["t6afa03c85"], "Unexpected tracker IDs")
    local ok, err=pcall(DT.Load.ClassifyZone)
    if not ok then report(err) end
    DT.Load.InitializeSlots()
    DT.Displays.Sync(trackers)
    -- Show in the JH controller-editor scene as well as native HUD scenes.
    local editor=M.FrameEditor
    if editor and editor.scene then DT.Displays.AddScene(editor.scene) end
    M.AddStatTrackerEditorScene = function(scene)
        if scene and M.StatTrackerEditorScene~=scene then
            M.StatTrackerEditorScene=scene
            DT.Displays.AddScene(scene)
        end
    end
    local function applyEnabled()
        EVENT_MANAGER:UnregisterForUpdate("JHUI_StatTrackers")
        if M.Vars.StatTrackersEnabled == false then
            DT.Displays.HideAll()
        else
            Update()
            EVENT_MANAGER:RegisterForUpdate("JHUI_StatTrackers",100,Update)
        end
    end
    M.extraOptions[#M.extraOptions+1] = {
        type="checkbox", name="Crit & Pen Trackers",
        tooltip="Show or hide both stat trackers.",
        getFunc=function() return M.Vars.StatTrackersEnabled ~= false end,
        setFunc=function(value) M.Vars.StatTrackersEnabled=value; applyEnabled() end,
        default=true,
    }
    applyEnabled()
    if EVENT_PLAYER_ACTIVATED then
        EVENT_MANAGER:RegisterForEvent("JHUI_StatTrackerZone",EVENT_PLAYER_ACTIVATED,function()
            local success,e=pcall(DT.Load.ClassifyZone); if not success then report(e) end
            DT.Effects.MarkAllDirty(); DT.Stats.ResetShadowCache()
        end)
    end
    if EVENT_RETICLE_TARGET_CHANGED then
        EVENT_MANAGER:RegisterForEvent("JHUI_StatTrackerTarget",EVENT_RETICLE_TARGET_CHANGED,Update)
    end
end
M.Register(Init)
