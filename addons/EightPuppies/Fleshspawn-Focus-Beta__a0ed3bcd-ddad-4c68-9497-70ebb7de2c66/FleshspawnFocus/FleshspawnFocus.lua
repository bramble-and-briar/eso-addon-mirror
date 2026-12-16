local NAME, ZONE = "FleshspawnFocus", 1548
local OWNER = "eigh1 puppies"
local EM, WM = EVENT_MANAGER, WINDOW_MANAGER
-- Encounter IDs identified by Asquart's Ossein Cage Helper.
local FLESHIPLASM, ABOMINATION = 231915, 231977
local GAIN = ACTION_RESULT_EFFECT_GAINED or 2240
local DURATION = ACTION_RESULT_EFFECT_GAINED_DURATION or 2245
local saved, active, fight, partial, preview, moving
local seen, count, burst, lastSound = {}, 0, nil, nil
local uncertain = false
local ui = {}
local nameSettings
local function say(text)
    d("|cFFD866Fleshspawn Focus|r  " .. text)
end

-- Approximate lanes, fitted from six stationary Shapers in encounter reports
-- and the arena layout. Each landmark marks a possible spawn area.
local lanes = {
    {217410,32910,73660}, {215770,32910,72130}, {213210,32910,72700},
    {213000,32910,77360}, {214340,32910,77680}, {216560,32910,77360},
}
local function sites()
    return #saved.sites > 0 and saved.sites or lanes
end
local TEXTURE = "OdySupportIcons/icons/arrow.dds"
local arrows, pulseStart = {}, 0
local contacts, bindings, births, casts, learned, bright = {}, {}, {}, {}, {}, {}
local candidates, following = {}, {}
local world, camera
local pool, visible = {}, {}

-- Project locations into the HUD with the same camera convention as OSI.
local function project()
    Set3DRenderSpaceToCurrentCamera(NAME.."Camera")
    local cx,cy,cz = GuiRender3DPositionToWorldPosition(camera:Get3DRenderSpaceOrigin())
    local rx,ry,rz = camera:Get3DRenderSpaceRight()
    local ux,uy,uz = camera:Get3DRenderSpaceUp()
    local fx,fy,fz = camera:Get3DRenderSpaceForward()
    local width,height = GuiRoot:GetDimensions()
    for icon in pairs(visible) do
        local data, ctrl = icon.data, icon.native
        icon.callback(data)
        local x,y,z = icon.x-cx, icon.y+100*data.offset-cy, icon.z-cz
        local depth = x*fx+y*fy+z*fz
        local show = false
        if depth > 1 then
            local w,h = GetWorldDimensionsOfViewFrustumAtDepth(depth)
            if w > 0 and h > 0 then
                local dx = (x*rx+y*ry+z*rz)*width/w
                local dy = -(x*ux+y*uy+z*uz)*height/h
                if math.abs(dx) <= width/2 and math.abs(dy) <= height/2 then
                    ctrl:ClearAnchors()
                    ctrl:SetAnchor(BOTTOM,world,CENTER,dx,dy)
                    ctrl:SetDimensions(data.size,data.size)
                    ctrl:SetColor(data.color[1],data.color[2],data.color[3],1)
                    show = true
                end
            end
        end
        ctrl:SetHidden(not show)
    end
end

local function makeIcon(x,y,z,size,color,offset,callback)
    if OSI and OSI.CreatePositionIcon and OSI.DiscardPositionIcon and OSI.show ~= false then
        local icon = OSI.CreatePositionIcon(x,y,z,TEXTURE,size,color,offset,callback)
        if icon then return icon end
    end
    if not world then
        camera = WM:CreateControl(NAME.."Camera", GuiRoot, CT_CONTROL)
        camera:SetAnchorFill(GuiRoot)
        camera:Create3DRenderSpace()
        camera:SetHidden(true)
        world = WM:CreateTopLevelWindow(NAME.."World")
        world:SetAnchorFill(GuiRoot)
        world:SetMouseEnabled(false)
        local fragment = ZO_SimpleSceneFragment:New(world)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    end
    local ctrl = table.remove(pool)
    if not ctrl then
        ctrl = WM:CreateControl(nil,world,CT_TEXTURE)
        ctrl:SetTexture("EsoUI/Art/Buttons/Gamepad/gp_downArrow.dds")
        ctrl:SetHidden(true)
    end
    local icon = {native=ctrl,x=x,y=y,z=z,callback=callback,
                  data={size=size,color=color,offset=offset}}
    if not next(visible) then world:SetHandler("OnUpdate",project) end
    visible[icon] = true
    return icon
end

local function discardIcon(icon)
    if not icon.native then
        OSI.DiscardPositionIcon(icon)
        return
    end
    visible[icon] = nil
    icon.native:SetHidden(true)
    table.insert(pool,icon.native)
    if not next(visible) then world:SetHandler("OnUpdate",nil) end
end

local function forgetContact(id)
    local c = contacts[id]
    if c and c.icon then discardIcon(c.icon) end
    contacts[id] = nil
end

local function releaseFollow(id)
    local icon = following[id]
    if icon then discardIcon(icon) end
    following[id] = nil
end

local function hideArrows(keepContacts)
    if not keepContacts then
        for id in pairs(contacts) do forgetContact(id) end
        for id in pairs(following) do releaseFollow(id) end
    end
    for _, icon in ipairs(arrows) do
        discardIcon(icon)
    end
    arrows = {}
end

local function animateArrow(data, index)
    local t = (GetFrameTimeMilliseconds() - pulseStart) / 1000
    local wave = (1 + math.sin(t * 8)) / 2
    local loud = t < 2
    data.offset = 2.2 + wave * (loud and 0.85 or 0.25)
    if preview and t >= 2 then
        data.size = 150
        data.color[1],data.color[2],data.color[3] = 0.15,1,1
        return
    end
    local selected = bright[index] and GetFrameTimeMilliseconds() < bright[index].expires
    data.size = selected and 150 or (loud and 88 + 20 * wave or 60)
    data.color[2] = selected and 0.35 or (loud and 0.65 + 0.33 * wave or 0.78)
end

local function showArrows(sample)
    hideArrows(saved.arrows and not sample)
    if not saved.arrows then return end
    local points = sites()
    if sample then
        local zone, x, y, z = GetUnitRawWorldPosition("player")
        if not zone or (x == 0 and z == 0) then return end
        if zone ~= ZONE or math.abs(x-215000)>5200 or math.abs(z-75000)>5200 then
            points = {{x,y,z}}
        end
    end
    if not saved.lanes and not sample then return end
    pulseStart = GetFrameTimeMilliseconds()
    for i, pos in ipairs(points) do
        local icon = makeIcon(pos[1], pos[2], pos[3],
            108, {1, 0.8, 0.15}, 2.2, function(data) animateArrow(data, i) end)
        if icon then table.insert(arrows, icon) end
    end
end

-- Only counters go to disk. Tags and coordinates stay in memory.
local function bump(key)
    local totals = saved.positionChecks
    totals[key] = (totals[key] or 0) + 1
end

-- A Shaper's temporary combat ID is only meaningful during this pull.
-- Bind a spawn only if a single recent Meat Spawner effect fits its timing.
local function spawner(id)
    if not id or id <= 0 then return end
    bump("spawnerEvents")
    local now = GetFrameTimeMilliseconds()
    for k, t in pairs(casts) do if now-t > 2800 then casts[k] = nil end end
    casts[id] = now
end

local function matchSpawn(id)
    local now, key = GetFrameTimeMilliseconds(), nil
    for k, t in pairs(casts) do
        local age = now-t
        if age >= 2000 and age <= 2550 then
            if key then return end
            key = k
        end
    end
    if not key then return end
    casts[key] = nil
    births[id] = {time=now, key=key}
    for _,c in pairs(candidates) do
        if c.role == "shaper" and c.id == key and c.stable and c.x then
            local nearest, best = nil, 550^2
            for i,pos in ipairs(sites()) do
                local d = (pos[1]-c.x)^2+(pos[3]-c.z)^2
                if d < best then nearest,best = i,d end
            end
            if nearest then
                bright[nearest] = {id=id,expires=now+2200}
                bump("shaperHints")
                return
            end
        end
    end
    if learned[key] then bright[learned[key]] = {id=id,expires=now+2200} end
end

local function learn(id, x, z, now)
    local b = births[id]
    if not b or now-b.time > 2350 then return end
    local lane, first, second = nil, math.huge, math.huge
    for i, pos in ipairs(sites()) do
        local d = math.sqrt((pos[1]-x)^2 + (pos[3]-z)^2)
        if d < first then second, first, lane = first, d, i
        elseif d < second then second = d end
    end
    if first > 1000 or second-first < 670 then return end
    births[id] = nil
    if learned[b.key] == nil then learned[b.key] = lane
    elseif learned[b.key] ~= lane then learned[b.key] = false end
end

local function inHall(zone,x,y,z)
    return zone == ZONE and x and y and z and math.abs(y-32930) <= 850
        and (x-215000)^2+(z-75000)^2 <= 4600^2
end

local function roleFor(tag)
    if not tag or tag == "" or tag:find("reticle") or tag:find("target")
        or tag:find("^group") or tag == "player" or not DoesUnitExist(tag)
        or IsUnitPlayer(tag) or IsUnitDead(tag) then return end
    local name = GetUnitName(tag):gsub("%^.*$", "")
    if name == "Fleshspawn" then return "add" end
    if name == "Shaper of Flesh" then return "shaper" end
end

local function dropCandidate(tag)
    if not tag then return end
    local c = candidates[tag]
    if c and c.id and following[c.id] and following[c.id].ownerTag == tag then
        releaseFollow(c.id)
    end
    candidates[tag] = nil
end

local function checkPosition(tag,c)
    if roleFor(tag) ~= c.role then dropCandidate(tag) return end
    local id = c.id
    if c.role == "add" and id and seen[id] == false then dropCandidate(tag) return end
    local zone,x,y,z = GetUnitRawWorldPosition(tag)
    local raw = inHall(zone,x,y,z)
    if raw and not c.raw then bump(c.role.."Raw") c.raw=true end
    if not c.checked or not raw then
        local other,a,b,d = GetUnitWorldPosition(tag)
        if not c.world and inHall(other,a,b,d) then bump(c.role.."World") c.world=true end
        if not c.checked then
            local u,v,_,shown,symbolic = GetMapPlayerPosition(tag)
            if shown and not symbolic and u and v and u>0 and u<1 and v>0 and v<1 then
                bump(c.role.."Map")
            end
            c.checked = true
        end
        if not raw then zone,x,y,z = other,a,b,d end
    end
    if not inHall(zone,x,y,z) then
        if id then releaseFollow(id) end
        c.x,c.moved = nil,nil
        c.misses = (c.misses or 0)+1
        if c.misses >= 5 then dropCandidate(tag) end
        return
    end
    c.misses = 0
    local _,px,py,pz = GetUnitRawWorldPosition("player")
    if x==px and y==py and z==pz then
        if id then releaseFollow(id) end
        c.x,c.moved = nil,nil
        return
    end
    if not c.located then bump(c.role.."Located") c.located = true end
    if c.role == "shaper" then
        c.stable = c.x and (c.x-x)^2+(c.z-z)^2 < 50^2
        c.x,c.z=x,z
        return
    end
    if not c.x or (c.x-x)^2+(c.z-z)^2 > 1200^2 then
        if id then releaseFollow(id) end
        c.x,c.z,c.moved = x,z,false
        return
    end
    if not c.moved and (c.x-x)^2+(c.z-z)^2 >= 40^2 then
        c.moved = true
        bump("moving")
    end
    if not c.moved or not id or not seen[id] or uncertain then return end
    c.x,c.z = x,z
    if not c.matched then bump("matched") c.matched=true end
    if not saved.arrows then return end
    local icon = following[id]
    if not icon then
        forgetContact(id)
        icon = makeIcon(x,y,z,155,{0.3,1,0.15},2.4,function() end)
        icon.ownerTag = tag
        following[id] = icon
    elseif icon.ownerTag == tag then
        icon.x,icon.y,icon.z = x,y,z
    end
end

local function pollPositions()
    for tag,c in pairs(candidates) do checkPosition(tag,c) end
    if not next(candidates) then EM:UnregisterForUpdate(NAME.."Positions") end
end

local function inspectTag(tag,id)
    local role = roleFor(tag)
    if not role then return end
    local c = candidates[tag]
    if c and (role ~= c.role or (id and c.id and id ~= c.id)) then
        dropCandidate(tag)
        c = nil
    end
    if c then
        if id and not c.id then
            c.id,c.x,c.moved = id,nil,nil
            bump(role.."Bound")
        end
        return
    end
    if not next(candidates) then
        EM:RegisterForUpdate(NAME.."Positions",100,pollPositions)
    end
    bump(role.."Tag")
    if id then bump(role.."Bound") end
    c = {role=role,id=id}
    candidates[tag] = c
    checkPosition(tag,c)
end

local function created(tag)
    if tag and candidates[tag] then dropCandidate(tag) end
    inspectTag(tag)
end

local function inspectBosses()
    for i=1,6 do inspectTag("boss"..i) end
end

local function remember(_, _, _, _, tag, _, _, _, _, _, _, _, _, unitName, id, ability)
    if id and id <= 0 then id = nil end
    if tag and tag:match("^group%d+$") then
        if id then bindings[id] = tag end
        return
    end
    if ability == FLESHIPLASM or seen[id] or ability == 235735 or casts[id]
        or unitName == "Fleshspawn" or unitName == "Shaper of Flesh" then
        if ability == FLESHIPLASM or seen[id] then bump("effects") end
        inspectTag(tag,id)
    end
end

local function findVictim(id, name, kind)
    if kind == COMBAT_UNIT_TYPE_PLAYER then return "player" end
    local plain = (name or ""):gsub("%^.*$", "")
    local function matches(tag)
        return DoesUnitExist(tag) and (GetUnitName(tag):gsub("%^.*$", "") == plain
            or GetUnitDisplayName(tag) == plain)
    end
    if bindings[id] and (plain == "" or matches(bindings[id])) then return bindings[id] end
    if plain == "" then return end
    for i=1,GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and matches(tag) then return tag end
    end
end

local hitResults = {
    [ACTION_RESULT_DAMAGE]=true, [ACTION_RESULT_CRITICAL_DAMAGE]=true,
    [ACTION_RESULT_BLOCKED_DAMAGE]=true, [ACTION_RESULT_DAMAGE_SHIELDED]=true,
    [ACTION_RESULT_ABSORBED]=true, [ACTION_RESULT_DOT_TICK]=true,
    [ACTION_RESULT_DOT_TICK_CRITICAL]=true,
}

-- Recent attack area only. Never attach the arrow to a moving victim.
-- Group impacts from the same attack into a single center per Fleshspawn.
local function contact(id, victim, name, kind)
    if not saved.arrows or not seen[id] or following[id] then return end
    local tag = findVictim(victim, name, kind)
    if not tag or not DoesUnitExist(tag) then return end
    local zone,x,y,z = GetUnitRawWorldPosition(tag)
    if not inHall(zone,x,y,z) then return end
    local now = GetFrameTimeMilliseconds()
    local c = contacts[id]
    if not c then
        c = {}
        contacts[id] = c
    end
    if not c.start or now-c.start > 140 then
        c.start, c.members, c.x, c.y, c.z, c.n = now, {}, 0, 0, 0, 0
        zo_callLater(function()
            if contacts[id] == c and c.start == now then forgetContact(id) end
        end, 1350)
    end
    if c.members[tag] then return end
    c.members[tag] = true
    c.x, c.y, c.z, c.n = c.x+x, c.y+y, c.z+z, c.n+1
    x,y,z = c.x/c.n,c.y/c.n,c.z/c.n
    learn(id,x,z,now)
    if c.icon then
        c.icon.x,c.icon.y,c.icon.z = x,y,z
    else
        c.icon = makeIcon(x,y,z,150,{0.15,1,1},2.6,function(data)
            local age = (GetFrameTimeMilliseconds()-c.start)/1350
            data.size = 160 - math.min(1,age)*45
            data.offset = 2.5 + 0.3*math.sin(age*11)
        end)
    end
end

local function editSite(remove)
    local zone, x, y, z = GetUnitRawWorldPosition("player")
    if zone ~= ZONE or (x == 0 and z == 0) then
        say("Stand on a spawn point in Ossein Cage first.")
        return
    end
    local nearest, best = nil, 200 * 200
    for i, pos in ipairs(saved.sites) do
        local distance = (pos[1]-x)^2 + (pos[2]-y)^2 + (pos[3]-z)^2
        if distance <= best then best, nearest = distance, i end
    end
    if remove then
        if not nearest then say("No saved spawn point within two meters.") return end
        table.remove(saved.sites, nearest)
    elseif nearest then
        say("There is already a spawn point here.")
        return
    else
        table.insert(saved.sites, {x, y, z})
    end
    learned, bright, births = {}, {}, {}
    say("Saved spawn points  " .. #saved.sites)
    if count > 0 or preview then showArrows(preview) end
end

local function anchor()
    ui.root:ClearAnchors()
    ui.root:SetAnchor(CENTER, GuiRoot, CENTER, saved.x or 0, saved.y or -180)
end

local function build()
    local root = WM:CreateTopLevelWindow(NAME .. "Window")
    ui.root = root
    root:SetDimensions(404, 100)
    root:SetDrawTier(DT_HIGH)
    root:SetClampedToScreen(true)
    root:SetMouseEnabled(false)
    root:SetHidden(true)
    anchor()
    root:SetHandler("OnMoveStop", function()
        local x, y = root:GetCenter()
        local cx, cy = GuiRoot:GetCenter()
        saved.x, saved.y = x - cx, y - cy
        anchor()
    end)
    local panel = WM:CreateControl(NAME .. "Panel", root, CT_CONTROL)
    ui.panel = panel
    panel:SetAnchorFill(root)
    panel:SetHidden(true)
    local function child(key, kind, x, y, w, h)
        local c = WM:CreateControl(NAME .. key, panel, kind)
        c:SetDimensions(w, h)
        c:SetAnchor(TOPLEFT, panel, TOPLEFT, x, y)
        return c
    end
    local function label(key, font, x, y, w, h, align)
        local c = child(key, CT_LABEL, x, y, w, h)
        c:SetFont(font)
        c:SetHorizontalAlignment(align)
        c:SetVerticalAlignment(CENTER)
        return c
    end
    ui.bg = child("Back", CT_BACKDROP, 0, 0, 404, 100)
    ui.bg:SetDrawLayer(DL_BACKGROUND)
    ui.bg:SetEdgeColor(0, 0, 0, 0)
    ui.edge = child("Accent", CT_BACKDROP, 0, 0, 6, 100)
    ui.edge:SetEdgeColor(0, 0, 0, 0)
    ui.skull = child("Skull", CT_TEXTURE, 12, 6, 88, 88)
    ui.skull:SetTexture(ZO_GetPlatformTargetMarkerIcon(TARGET_MARKER_TYPE_EIGHT))
    ui.title = label("Title", "ZoFontWinH1", 107, 12, 205, 42, LEFT)
    ui.title:SetText("FLESHSPAWN")
    ui.detail = label("Detail", "ZoFontWinH3", 108, 51, 200, 32, LEFT)
    ui.number = label("Count", "ZoFontCenterScreenAnnounceLarge", 306, 3, 92, 61, CENTER)
    ui.caption = label("Caption", "ZoFontWinH4", 306, 59, 92, 28, CENTER)
    local fragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
end

-- ESO controls names and health bars for all hostile NPCs together.
local function names(show)
    local system = SETTING_TYPE_NAMEPLATES
    if show and saved.names then
        if nameSettings then return end
        nameSettings = {}
        local function apply(key, value)
            local old = GetSetting(system, key)
            if tonumber(old) and tonumber(old) ~= value then
                nameSettings[key] = { old, value }
                SetSetting(system, key, tostring(value))
            end
        end
        apply(NAMEPLATE_TYPE_ALL_NAMEPLATES, 1)
        apply(NAMEPLATE_TYPE_ENEMY_NPC_NAMEPLATES, NAMEPLATE_CHOICE_ALWAYS)
        apply(NAMEPLATE_TYPE_ENEMY_NPC_NAMEPLATES_HIGHLIGHT, NAMEPLATE_CHOICE_ALWAYS)
        apply(NAMEPLATE_TYPE_ALL_HEALTHBARS, 1)
        apply(NAMEPLATE_TYPE_ENEMY_NPC_HEALTHBARS, NAMEPLATE_CHOICE_ALWAYS)
        apply(NAMEPLATE_TYPE_ENEMY_NPC_HEALTHBARS_HIGHLIGHT, NAMEPLATE_CHOICE_ALWAYS)
    elseif nameSettings then
        for key, data in pairs(nameSettings) do
            if tonumber(GetSetting(system, key)) == data[2] then
                SetSetting(system, key, data[1])
            end
        end
        nameSettings = nil
    end
end

local function render()
    local sample = preview or moving
    ui.panel:SetHidden(not (sample or fight))
    if not sample and not fight then return end
    local n = sample and 2 or count
    local fresh = preview or (not moving and burst and count > 0)
    local r, g, b = 0.63, 0.77, 0.79
    if n >= 2 then r, g, b = 1, 0.34, 0.21
    elseif n == 1 then r, g, b = 1, 0.76, 0.22 end
    ui.panel:SetAlpha(n > 0 and 1 or 0.72)
    ui.bg:SetCenterColor(fresh and 0.36 or 0.05, 0.045, 0.055, 0.93)
    ui.edge:SetCenterColor(r, g, b, 1)
    ui.skull:SetColor(r, g, b, 1)
    ui.number:SetText(tostring(n))
    ui.caption:SetText(sample and "TEST" or ((partial or uncertain) and "TRACKED" or "ALIVE"))
    ui.detail:SetColor(r, g, b, 1)
    if moving then ui.detail:SetText("DRAG TO MOVE")
    elseif fresh then ui.detail:SetText("NEW SPAWN")
    elseif n >= 2 then ui.detail:SetText("MERGE RISK")
    elseif n == 1 then ui.detail:SetText("ONE ACTIVE")
    else ui.detail:SetText("NONE TRACKED") end
end

local function sound()
    local now = GetFrameTimeMilliseconds()
    if saved.sound and (not lastSound or now - lastSound >= 650) then
        PlaySound(SOUNDS.CHAMPION_POINTS_COMMITTED)
        lastSound = now
    end
end

local function lock()
    if preview then hideArrows() end
    moving, preview = false, false
    ui.root:SetMovable(false)
    ui.root:SetMouseEnabled(false)
end

local function clear()
    hideArrows()
    EM:UnregisterForUpdate(NAME.."Positions")
    candidates = {}
    births, casts, learned, bright = {}, {}, {}, {}
    fight, partial, uncertain = false, false, false
    seen, count, burst, lastSound = {}, 0, nil, nil
    EM:UnregisterForUpdate(NAME .. "End")
    names(false)
    render()
end

local function watchEnd()
    EM:UnregisterForUpdate(NAME .. "End")
    if not fight then return end
    -- Personal death and portal transitions can briefly drop combat.
    EM:RegisterForUpdate(NAME .. "End", 2000, function()
        if IsUnitInCombat("player") then
            EM:UnregisterForUpdate(NAME .. "End")
            return
        end
        for i = 1, GetGroupSize() do
            local tag = GetGroupUnitTagByIndex(i)
            if tag and DoesUnitExist(tag) and not IsUnitDead(tag) and IsUnitInCombat(tag) then return end
        end
        clear()
    end)
end

local function checkBoss()
    inspectBosses()
    if fight or not IsUnitInCombat("player") then return end
    for i = 1, 6 do
        local tag = "boss" .. i
        local name = DoesUnitExist(tag) and GetUnitName(tag) or ""
        if name:find("Shapers? of Flesh") or name:find("Hall of Fleshcraft", 1, true) then
            lock()
            fight = true
            render()
            return
        end
    end
end

local function combat(_, fighting)
    if fighting then
        EM:UnregisterForUpdate(NAME .. "End")
        checkBoss()
    else
        watchEnd()
        if not fight then partial = false end
    end
end

local function spawn(id)
    if not id or id <= 0 or seen[id] ~= nil then return end
    lock()
    fight, seen[id] = true, true
    bump("spawns")
    if count == 0 then
        if inHall(GetUnitRawWorldPosition("player")) then bump("control") end
        inspectBosses()
    end
    count = count + 1
    matchSpawn(id)
    if count == 1 then showArrows(false) else pulseStart = GetFrameTimeMilliseconds() end
    names(true)
    sound()
    local token = {}
    burst = token
    render()
    zo_callLater(function()
        if burst == token then
            burst = nil
            render()
        end
    end, 1800)
    if not IsUnitInCombat("player") then watchEnd() end
end

local function remove(id)
    if count == 0 then return end
    if id then
        if not seen[id] then return end
        seen[id] = false
        releaseFollow(id)
        forgetContact(id)
        births[id] = nil
        for i, prediction in pairs(bright) do
            if prediction.id == id then bright[i] = nil end
        end
    else
        uncertain = true
        for key in pairs(following) do releaseFollow(key) end
    end
    count = count - 1
    if count == 0 then
        for key in pairs(seen) do seen[key] = false end
        burst, uncertain = nil, false
        births, bright = {}, {}
        hideArrows()
        names(false)
    end
    render()
end

local function observe(_, result, errorFlag, _, _, _, _, _, name, kind, _, _, _, _, source, target, ability)
    if not active or errorFlag then return end
    if result == ACTION_RESULT_DIED or result == ACTION_RESULT_DIED_XP then
        if seen[target] then remove(target) end
    elseif ability == FLESHIPLASM and result == GAIN then
        spawn(target)
    elseif ability == 235735 and (result == GAIN or result == DURATION) then
        spawner(target and target > 0 and target or source)
    elseif hitResults[result] and (ability == 236407 or ability == 236408 or ability == 236403 or ability == 236404) then
        contact(source, target, name, kind)
    elseif ability == ABOMINATION and result ~= GAIN and count > 0 then
        -- Each merge normally reports two events, one per consumed add.
        -- Prefer a known ID. Some reports identify only the abomination.
        if seen[target] then remove(target)
        elseif seen[source] then remove(source)
        elseif seen[target] == nil and seen[source] == nil then remove(nil) end
    end
end

local filters = {
    { "Spawn", REGISTER_FILTER_ABILITY_ID, FLESHIPLASM },
    { "Merge", REGISTER_FILTER_ABILITY_ID, ABOMINATION },
    { "Spawner", REGISTER_FILTER_ABILITY_ID, 235735 },
    { "Quills", REGISTER_FILTER_ABILITY_ID, 236408 },
    { "Eviction", REGISTER_FILTER_ABILITY_ID, 236407 },
    { "Collapse", REGISTER_FILTER_ABILITY_ID, 236403 },
    { "Stun", REGISTER_FILTER_ABILITY_ID, 236404 },
    { "Death", REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED },
    { "XP", REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP },
}
local function stop()
    if active then
        active = false
        for _, f in ipairs(filters) do EM:UnregisterForEvent(NAME .. f[1], EVENT_COMBAT_EVENT) end
        EM:UnregisterForEvent(NAME, EVENT_BOSSES_CHANGED)
        EM:UnregisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE)
        EM:UnregisterForEvent(NAME, EVENT_EFFECT_CHANGED)
        EM:UnregisterForEvent(NAME, EVENT_UNIT_CREATED)
        EM:UnregisterForEvent(NAME, EVENT_UNIT_DESTROYED)
        EM:UnregisterForEvent(NAME, EVENT_WORLD_EVENT_UNIT_CREATED)
        EM:UnregisterForEvent(NAME, EVENT_WORLD_EVENT_UNIT_DESTROYED)
        EM:UnregisterForEvent(NAME, EVENT_GROUP_UPDATE)
        bindings = {}
        EM:UnregisterForEvent(NAME, EVENT_RAID_TRIAL_FAILED)
        EM:UnregisterForEvent(NAME, EVENT_RAID_TRIAL_COMPLETE)
    end
    lock()
    clear()
end

local function refresh()
    if not saved.enabled or GetZoneId(GetUnitZoneIndex("player")) ~= ZONE then
        if active then stop() end
        return
    end
    if active then return end
    active, partial = true, IsUnitInCombat("player")
    for _, f in ipairs(filters) do
        local ns = NAME .. f[1]
        EM:RegisterForEvent(ns, EVENT_COMBAT_EVENT, observe)
        EM:AddFilterForEvent(ns, EVENT_COMBAT_EVENT, f[2], f[3])
    end
    EM:RegisterForEvent(NAME, EVENT_PLAYER_COMBAT_STATE, combat)
    EM:RegisterForEvent(NAME, EVENT_EFFECT_CHANGED, remember)
    EM:RegisterForEvent(NAME, EVENT_UNIT_CREATED, function(_,tag) created(tag) end)
    EM:RegisterForEvent(NAME, EVENT_UNIT_DESTROYED, function(_,tag) dropCandidate(tag) end)
    EM:RegisterForEvent(NAME, EVENT_WORLD_EVENT_UNIT_CREATED, function(_,_,tag) created(tag) end)
    EM:RegisterForEvent(NAME, EVENT_WORLD_EVENT_UNIT_DESTROYED, function(_,_,tag) dropCandidate(tag) end)
    EM:RegisterForEvent(NAME, EVENT_GROUP_UPDATE, function() bindings = {} end)
    EM:RegisterForEvent(NAME, EVENT_BOSSES_CHANGED, checkBoss)
    EM:RegisterForEvent(NAME, EVENT_RAID_TRIAL_FAILED, clear)
    EM:RegisterForEvent(NAME, EVENT_RAID_TRIAL_COMPLETE, clear)
    checkBoss()
end

function FleshspawnFocusPreview()
    if not saved then return end
    if fight or IsUnitInCombat("player") then say("Preview is available outside combat.") return end
    lock()
    local token = {}
    preview = token
    showArrows(true)
    sound()
    render()
    if saved.arrows then
        ui.detail:SetText("POSSIBLE AREA")
        zo_callLater(function()
            if preview == token then ui.detail:SetText("RECENT HIT") end
        end, 2000)
    end
    zo_callLater(function()
        if preview == token then
            hideArrows()
            preview = false
            render()
        end
    end, 4000)
end

local function showChecks()
    local t = saved.positionChecks
    if not t.spawns then
        say("No Fleshspawn detected yet. This check runs automatically in Ossein Cage.")
        return
    end
    say(string.format("Spawns %d   Player checks passed %d   Add effects %d   Spawner events %d",
        t.spawns,t.control or 0,t.effects or 0,t.spawnerEvents or 0))
    for _,key in ipairs({"add","shaper"}) do
        say(string.format("%s   Tags %d   IDs %d   Raw %d   World %d   Map %d   Separate from player %d",
            key=="add" and "Fleshspawn" or "Shaper",t[key.."Tag"] or 0,t[key.."Bound"] or 0,
            t[key.."Raw"] or 0,t[key.."World"] or 0,t[key.."Map"] or 0,t[key.."Located"] or 0))
    end
    if not t.control then say("Could not verify the player position in the room.")
    elseif not t.addTag then say("No independent Fleshspawn tag detected.")
    elseif not t.addLocated then say("No separate Fleshspawn world position detected.")
    elseif not t.matched then say("No moving position matched to a live Fleshspawn yet.") end
    say(string.format("Moving tags %d   Matched to live Fleshspawn %d   Shaper hints %d",
        t.moving or 0,t.matched or 0,t.shaperHints or 0))
end

local function command(text)
    local cmd = string.lower(text or ""):match("^%s*(%S*)")
    if cmd == "test" then FleshspawnFocusPreview()
    elseif cmd == "check" then showChecks()
    elseif cmd == "pin" or cmd == "unpin" then editSite(cmd == "unpin")
    elseif cmd == "lanes" then
        saved.lanes = not saved.lanes
        if count > 0 then showArrows(false) end
        say(saved.lanes and "Possible spawn areas visible." or "Only recent attack arrows visible.")
    elseif cmd == "arrows" then
        saved.arrows = not saved.arrows
        if count > 0 or preview then showArrows(preview) end
        say(saved.arrows and "World arrows enabled." or "World arrows disabled.")
    elseif cmd == "on" or cmd == "off" then
        saved.enabled = cmd == "on"
        if saved.enabled then refresh() else stop() end
        say(saved.enabled and "Enabled." or "Disabled.")
    elseif cmd == "sound" then
        saved.sound = not saved.sound
        say(saved.sound and "Sound on." or "Sound off.")
    elseif cmd == "names" then
        saved.names = not saved.names
        names(count > 0)
        say(saved.names and "Bright enemy names and health bars enabled during spawns."
            or "Automatic enemy names and health bars disabled.")
    elseif cmd == "move" and not fight and not IsUnitInCombat("player") then
        lock()
        moving = true
        ui.root:SetMouseEnabled(true)
        ui.root:SetMovable(true)
        render()
        say("Drag the panel, then type /flesh lock.")
    elseif cmd == "lock" or cmd == "reset" then
        lock()
        if cmd == "reset" then saved.x, saved.y = nil, nil anchor() end
        render()
    else
        say((saved.enabled and "On. " or "Off. ") .. "/flesh test, move, lock, reset, sound, names, on, off")
        say("/flesh arrows, lanes, pin, unpin, check. Custom spawn points  " .. #saved.sites)
    end
end

local function initialize()
    FleshspawnFocusSaved = FleshspawnFocusSaved or {}
    saved = FleshspawnFocusSaved
    if saved.enabled == nil then saved.enabled = true end
    if saved.sound == nil then saved.sound = true end
    if saved.names == nil then saved.names = true end
    if saved.arrows == nil then saved.arrows = true end
    if saved.lanes == nil then saved.lanes = true end
    saved.sites = saved.sites or {}
    saved.positionChecks = saved.positionChecks or {}
    build()
    SLASH_COMMANDS["/flesh"] = command
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, refresh)
    EM:RegisterForEvent(NAME, EVENT_ZONE_CHANGED, refresh)
    EM:RegisterForEvent(NAME, EVENT_PLAYER_DEACTIVATED, stop)
    EM:RegisterForEvent(NAME, EVENT_GUI_UNLOADING, stop)
end

local function loaded(event, addon)
    if event == EVENT_ADD_ON_LOADED and addon ~= NAME then return end
    EM:UnregisterForEvent(NAME, event)
    local account = GetDisplayName and GetDisplayName()
    if type(account) ~= "string" or account == "" then
        if event == EVENT_ADD_ON_LOADED then
            EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, loaded)
        end
        return
    end
    if account:lower():gsub("^@", "") ~= OWNER then return end
    initialize()
    if event == EVENT_PLAYER_ACTIVATED then refresh() end
end

ZO_CreateStringId("SI_BINDING_NAME_FLESHSPAWN_FOCUS_PREVIEW", "Preview Fleshspawn alert")
EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, loaded)
