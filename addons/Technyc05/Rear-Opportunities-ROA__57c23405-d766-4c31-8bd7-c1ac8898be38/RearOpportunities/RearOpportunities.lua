-- XZRO LLC - XZRO Products Division | https://xzro.cc
local NAME = "RearOpportunities"
local ROOT = NAME .. "/textures/"
local ROA = {}
RearOpportunities = ROA
local roleTextures = {
    [LFG_ROLE_TANK] = ROOT .. "tank.dds",
    [LFG_ROLE_HEAL] = ROOT .. "healer.dds",
    [LFG_ROLE_DPS] = ROOT .. "dps.dds",
}
local bossTextures = {}
for i = 1, 6 do bossTextures[i] = ROOT .. "boss" .. i .. ".dds" end
local canvas, playerActive, active = nil, false, false
local markers, assigned, overrides = {}, {}, {}
local PLAYER_ICON_SIZE, PLAYER_ICON_ELEVATION = 80, 272
local cameraControl
local cameraTime, cameraRightX, cameraRightZ

-- Native nameplate bounds are not exposed. Estimate the left edge using
-- the character name length, in the existing world-space marker units.
-- The camera-relative offset follows the viewer, not the character facing.
local function PlayerIconPosition(tag)
    if not DoesUnitExist(tag) then return nil end
    local _, x, y, z = GetUnitRawWorldPosition(tag)
    if type(x) ~= "number" or type(y) ~= "number" or type(z) ~= "number"
        or (x == 0 and y == 0 and z == 0) then return nil end
    local now = GetFrameTimeMilliseconds()
    if cameraTime ~= now then
        cameraTime = now
        Set3DRenderSpaceToCurrentCamera(cameraControl:GetName())
        local rx, ry, rz = cameraControl:Get3DRenderSpaceRight()
        local ox, oy, oz = cameraControl:Get3DRenderSpaceOrigin()
        local wx, _, wz = GuiRender3DPositionToWorldPosition(ox, oy, oz)
        local tx, _, tz = GuiRender3DPositionToWorldPosition(ox + rx, oy + ry, oz + rz)
        local dx, dz = tx - wx, tz - wz
        local length = math.sqrt(dx * dx + dz * dz)
        cameraRightX, cameraRightZ = nil, nil
        if length > 0 then cameraRightX, cameraRightZ = dx / length, dz / length end
    end
    if not cameraRightX then return nil end
    local name = GetUnitName(tag) or ""
    local _, characters = name:gsub("[^\128-\191]", "")
    local offset = PLAYER_ICON_SIZE / 2 + 45 + math.max(50, characters * 6)
    return { x - cameraRightX * offset, y, z - cameraRightZ * offset }
end

local function PlacePlayerIcon(tag, texture)
    local position = PlayerIconPosition(tag)
    local visible = position ~= nil
    return canvas:PlaceTexture({
        pos = position or {0, 0, 0}, texture = texture,
        size = PLAYER_ICON_SIZE, elevation = PLAYER_ICON_ELEVATION,
        playerFacing = true, disableDepthBuffers = true,
        color = visible and 0xFFFFFFFF or 0xFFFFFF00,
        update = function(id)
            local nextPosition = PlayerIconPosition(tag)
            if nextPosition then
                canvas:UpdateTexture(id, "pos", nextPosition, "color", 0xFFFFFFFF)
                visible = true
            elseif visible then
                canvas:UpdateTexture(id, "color", 0xFFFFFF00)
                visible = false
            end
            return true -- the offset position, not the raw unit tag, owns placement
        end,
    })
end
local specialTextures = {
    ["Off-Tank"] = ROOT .. "offtank.dds",
    ["Kite Healer"] = ROOT .. "kitehealer.dds",
    ["Main Tank"] = roleTextures[LFG_ROLE_TANK],
    ["Main Healer"] = roleTextures[LFG_ROLE_HEAL],
    ["DPS"] = roleTextures[LFG_ROLE_DPS],
}
local function MemberKey(tag)
    local name = GetUnitDisplayName(tag)
    return name and name ~= "" and name or nil
end
local function RoleTexture(tag, role)
    local key = MemberKey(tag)
    return (key and specialTextures[overrides[key]]) or roleTextures[role]
end
local function CurrentMembers()
    local members = {}
    if not IsUnitGrouped("player") then return members end
    local key = MemberKey("player")
    if key then members[key] = "player" end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and IsUnitPlayer(tag) and not AreUnitsEqual(tag, "player") then
            key = MemberKey(tag)
            if key then members[key] = tag end
        end
    end
    return members
end
local function PruneOverrides()
    local members = CurrentMembers()
    for key in pairs(overrides) do
        if not members[key] then overrides[key] = nil end
    end
end

-- Texture selection only. Every tag is detected by AddUnit below.
local function PlayerTexture()
    return RoleTexture("player", GetSelectedLFGRole())
end

local function GroupTexture(tag)
    if not AreUnitsEqual(tag, "player") and IsUnitPlayer(tag) then
        return RoleTexture(tag, GetGroupMemberSelectedRole(tag))
    end
end

local function BossTexture(tag)
    -- A dead boss has no icon; detection itself is unchanged.
    if not IsUnitDead(tag) then return bossTextures end
end

function ROA.GetIconTexture(tag)
    return assigned[tag]
end

local function Refresh()
    if not active then return end
    local units, desired, reserved = {}, {}, {}
    local function AddUnit(tag, selectTexture, worldMarker)
        if type(tag) ~= "string" or tag == "" or not DoesUnitExist(tag) then return end
        local choices = selectTexture(tag)
        if choices then units[#units + 1] = { tag = tag, choices = choices, worldMarker = worldMarker } end
    end

    AddUnit("player", PlayerTexture, true)
    for i = 1, GetGroupSize() do
        AddUnit(GetGroupUnitTagByIndex(i), GroupTexture, true)
    end
    for i = 1, 6 do AddUnit("boss" .. i, BossTexture, false) end

    -- Fixed textures can be shared; ordered palettes reserve their colors.
    -- Retain valid assignments before allocating any new colors.
    for _, unit in ipairs(units) do
        local tag, choices = unit.tag, unit.choices
        if type(choices) == "string" then
            desired[tag] = choices
        else
            for _, texture in ipairs(choices) do
                if assigned[tag] == texture and not reserved[texture] then
                    desired[tag], reserved[texture] = texture, true
                    break
                end
            end
        end
    end
    for _, unit in ipairs(units) do
        if not desired[unit.tag] then
            for _, texture in ipairs(unit.choices) do
                if not reserved[texture] then
                    desired[unit.tag], reserved[texture] = texture, true
                    break
                end
            end
        end
    end
    assigned = desired
    local playerMarkers = {}
    for _, unit in ipairs(units) do
        if unit.worldMarker then playerMarkers[unit.tag] = desired[unit.tag] end
    end
    for tag, marker in pairs(markers) do
        if playerMarkers[tag] ~= marker.texture then
            canvas:RemoveElement(marker.id)
            markers[tag] = nil
        end
    end
    for tag, texture in pairs(playerMarkers) do
        if not markers[tag] then
            local id = PlacePlayerIcon(tag, texture)
            if id then markers[tag] = { id = id, texture = texture } end
        end
    end
    ROA.HUD.Refresh()
end

local function InstallCrutchRoleSuppression()
    for role in pairs(roleTextures) do
        local settings = CrutchAlerts.Drawing.ROLE_SETTINGS[role]
        local originalShow = settings.show
        settings.show = function() return not active and originalShow() end
    end
end

local function Deactivate()
    if not active then return end
    active = false
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_BOSSES_CHANGED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED)
    ROA.HUD.Stop()
    canvas:Clear()
    markers, assigned = {}, {}
    if playerActive then CrutchAlerts.Drawing.CreateGroupRoleIcons() end
end

local function SyncActivationState()
    PruneOverrides()
    if not playerActive or not (IsUnitGrouped("player") or IsUnitInCombat("player")) then
        Deactivate()
        return
    end
    if not active then
        active = true
        CrutchAlerts.RemoveAllAttachedIcons("CrutchAlertsGroupRole")
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_ROLE_CHANGED, Refresh)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_BOSSES_CHANGED, Refresh)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_UNIT_DEATH_STATE_CHANGED, function(_, tag)
            if type(tag) == "string" and tag:match("^boss[1-6]$") then Refresh() end
        end)
        ROA.HUD.Start()
    end
    Refresh()
end

local function OnCombatStateChanged()
    -- No periodic marker refresh or extra group role refresh.
    if playerActive and not IsUnitGrouped("player") then SyncActivationState() end
    ROA.HUD.Refresh()
end

local function InitializeRoleSettings()
    if not ZO_IsConsoleOrGameCoreUI() then return end
    local lib = LibHarvensAddonSettings
    local settings = lib:AddAddon("XZRO ROA - Group Roles", { allowRefresh = true })
    if not settings then return end
    local roles = {}
    for _, role in ipairs({ "Automatic", "Main Tank", "Off-Tank", "Main Healer", "Kite Healer", "DPS" }) do
        roles[#roles + 1] = { name = role, data = role }
    end
    local ShowMembers
    local function ShowRole(key)
        settings:RemoveAllSettings()
        settings:AddSettings({
            { type = lib.ST_LABEL, label = key },
            {
                type = lib.ST_DROPDOWN, label = "Trial role", items = roles,
                getFunction = function() return overrides[key] or "Automatic" end,
                disable = function() return not CurrentMembers()[key] end,
                setFunction = function(_, name)
                    if not CurrentMembers()[key] then return end
                    if name ~= "Automatic" and not specialTextures[name] then return end
                    local value = name ~= "Automatic" and name or nil
                    if overrides[key] == value then return end
                    overrides[key] = value
                    Refresh()
                end,
            },
            { type = lib.ST_BUTTON, label = "Back to group members", clickHandler = function() ShowMembers() end },
        })
    end
    ShowMembers = function()
        settings:RemoveAllSettings()
        local members, names = CurrentMembers(), {}
        for key in pairs(members) do names[#names + 1] = key end
        table.sort(names)
        settings:AddSetting({ type = lib.ST_BUTTON, label = "Refresh group members", clickHandler = ShowMembers })
        if #names == 0 then
            settings:AddSetting({ type = lib.ST_LABEL, label = "Join a group to assign trial roles." })
        end
        for _, key in ipairs(names) do
            local member = key
            settings:AddSetting({ type = lib.ST_BUTTON, label = member,
                clickHandler = function() ShowRole(member) end })
        end
    end
    settings:AddSetting({ type = lib.ST_BUTTON, label = "Select group member", clickHandler = ShowMembers })
end

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    canvas = LibCombatAlerts.WorldDrawing:New()
    cameraControl = WINDOW_MANAGER:CreateControl("XZRO_ROA_PlayerMarkerCamera", GuiRoot, CT_TEXTURE)
    cameraControl:SetHidden(true)
    cameraControl:Create3DRenderSpace()
    InstallCrutchRoleSuppression()
    ROA.HUD.Initialize()
    InitializeRoleSettings()
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        playerActive = true
        SyncActivationState()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, function()
        playerActive = false
        SyncActivationState()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatStateChanged)
    ZO_PostHook("UpdateSelectedLFGRole", function()
        if active and not IsUnitGrouped("player") then Refresh() end
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, SyncActivationState)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_JOINED, SyncActivationState)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_MEMBER_LEFT, SyncActivationState)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_GROUP_TYPE_CHANGED, SyncActivationState)
end
EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
