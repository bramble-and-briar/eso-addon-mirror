local L=GrilloGamepadRuntime.L or function(text) return text end
GrilloGamepadHUD = {hasSecond=false}
local runtime=GrilloGamepadRuntime
local hudFonts=runtime.NumberFonts
local hudFont=hudFonts[1]
local function SetHudFont(label,size)
    runtime.NumberFont(label,hudFont,size)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetDrawLevel(2)
end

local function SetHudText(label, value)
    if label.grilloText == value then return end
    runtime.NumberText(label,value)
    label.grilloText = value
end

-- Linked arc offsets are stored relative to the original coordinate system.
local arcOrigin = { x = -6, y = -87 }
local skillDefaults = { x = 0, y = -68, scale = 1.70, barDX=0, barDY=0, arcDX=0, arcDY=0, palette = "fuego", font = "Rajdhani Bold" }
local arcDefaults = { x = -6, y = 8, scale = 125, gap = 79, showDps = true, showGroupDps = false, resourcePalette = "Grillo",
    mountY = 174, mountPercent = true, mountHideFull = false }
local InitializeResourceArcs

do
local NAME = "GrilloGamepadResourceArcs"
local WM = WINDOW_MANAGER
local function barTexture(parent, file, layer)
    local control = WM:CreateControl(nil, parent, CT_TEXTURE, 4)
    control:SetTexture("GrilloGamepad/textures/" .. file .. ".dds")
    control:SetDrawLayer(layer)
    return control
end

local function label(parent, x, y, size)
    local control = WM:CreateControl(nil, parent, CT_LABEL)
    SetHudFont(control, size)
    control:SetColor(1, 1, 1, 1)
    control:SetAnchor(CENTER, parent, CENTER, x, y)
    return control
end

local resourceColors = {
    Grillo = { health={193.8,11.475,17.85}, stamina={33.15,173.4,12.75}, magicka={22.95,48.45,209.1} },
    Aurora = { health={218,52,53}, stamina={32,186,118}, magicka={50,145,246} },
}
local function compactResource(amount)
    if amount<1000 then return tostring(math.floor(amount)) end
    local tenths=math.floor(amount/100+0.5)
    local whole=math.floor(tenths/10)
    if tenths%10==0 then return whole.."k" end
    return whole.."."..(tenths%10).."k"
end
local function bar(parent, power, side, x, top, height, down, suffix, textY)
    local group = WM:CreateControl(nil, parent, CT_CONTROL)
    group:SetDimensions(1, 1)
    group:SetAnchor(CENTER, parent, CENTER, 0, 0)
    group:SetHidden(true)
    local health = power == COMBAT_MECHANIC_FLAGS_HEALTH
    local artwork = WM:CreateControl(nil, group, CT_CONTROL)
    artwork:SetDimensions(1, 1)
    artwork:SetAnchor(CENTER, group, CENTER, 0, 0)
    artwork:SetAlpha(0.8)
    local width = height * 64 / (health and 512 or 256)
    local outline = barTexture(artwork, "outlineBar" .. suffix, DL_OVERLAY)
    outline:SetDimensions(width, height)
    outline:SetAnchor(TOPLEFT, artwork, CENTER, x, top)
    outline:SetColor(0.04, 0.04, 0.04, 1)

    local fillFile = "fillBar" .. suffix
    local background = barTexture(artwork, fillFile, DL_BACKGROUND)
    background:SetAnchorFill(outline)
    background:SetColor(0.06, 0.06, 0.06, 0.8)

    local edge = down and TOPLEFT or BOTTOMLEFT
    local fill = barTexture(artwork, fillFile, DL_ARTWORK)
    fill:SetAnchor(edge, outline, edge, 0, 0)
    local function tint(colors)
        fill:SetColor(colors[1] / 255, colors[2] / 255, colors[3] / 255, 1)
    end

    local shieldFill
    if health then
        shieldFill = barTexture(artwork, fillFile, DL_ARTWORK)
        shieldFill:SetDrawLevel(1)
        shieldFill:SetAnchor(edge, outline, edge, 0, 0)
        shieldFill:SetColor(0.78, 0.53, 0.57, 1)
    end

    local function reveal(texture, ratio)
        texture:SetHidden(ratio == 0)
        if ratio > 0 then
            texture:SetDimensions(width, height * ratio)
            if down then
                texture:SetTextureCoords(0, 1, 0, ratio)
            else
                texture:SetTextureCoords(0, 1, 1 - ratio, 1)
            end
        end
    end

    local percent, value, shieldText
    if textY then
        percent = label(group, side * 97, textY, 18)
        value = label(group, side * 97, textY + 17, 15)
        if health then
            shieldText=label(group,0,0,15)
            shieldText:ClearAnchors()
            shieldText:SetAnchor(LEFT,value,RIGHT,4,0)
            shieldText:SetColor(0.26,0.72,1,1)
            shieldText:SetHidden(true)
        end
    end
    local last, lastMax, lastShield
    local lastPercentage, lastBand, lastText
    return function()
        local current, maximum = GetUnitPower("player", power)
        local valid = current ~= nil and maximum ~= nil and maximum > 0
        group:SetHidden(not valid)
        if not valid then return end
        local shield = 0
        if health then
            shield = GetUnitAttributeVisualizerEffectInfo("player", ATTRIBUTE_VISUAL_POWER_SHIELDING,
                STAT_MITIGATION, ATTRIBUTE_HEALTH, COMBAT_MECHANIC_FLAGS_HEALTH) or 0
        end
        if current == last and maximum == lastMax and shield == lastShield then return end
        last, lastMax, lastShield = current, maximum, shield
        local ratio = math.max(0, math.min(1, current / maximum))
        reveal(fill, ratio)
        if shieldFill then
            reveal(shieldFill, math.max(0, math.min(1, shield / maximum)))
        end
        if percent then
            local percentage = math.floor(ratio * 100)
            if percentage ~= lastPercentage then
                SetHudText(percent, percentage .. "%")
                lastPercentage = percentage
                local band = math.floor(percentage / 25)
                band = math.min(3, band)
                if band ~= lastBand then
                    lastBand = band
                    if band == 3 then
                        percent:SetColor(1, 1, 1, 1)
                    elseif band == 2 then
                        percent:SetColor(1, 0.88, 0.30, 1)
                    elseif band == 1 then
                        percent:SetColor(1, 0.57, 0.20, 1)
                    else
                        percent:SetColor(1, 0.45, 0.90, 1)
                    end
                end
            end
            local display = compactResource(current)
            if shieldText then
                shieldText:SetHidden(shield<=0)
                if shield>0 then SetHudText(shieldText,"("..compactResource(shield)..")") end
            end
            if display ~= lastText then
                SetHudText(value, display)
                lastText = display
            end
        end
    end, tint
end

local function InitializeDps(canvas, saved)
    local text = label(canvas, 0, 154, 18)
    local damage, started, finished = 0, nil, nil
    local groupDamage=0
    local active = false

    local function beginFight(now)
        damage, started, finished, groupDamage = 0, now, nil, 0
        active = true
    end

    EVENT_MANAGER:RegisterForEvent(NAME .. "DpsState", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        local now = GetFrameTimeMilliseconds()
        if inCombat then
            if not active then beginFight(now) end
        elseif active then
            finished = now
            active = false
        end
    end)

    local function onDamage(_, _, isError, _, _, _, _, _, _, targetType, hitValue)
        if isError or not hitValue or hitValue <= 0 then return end
        if targetType == COMBAT_UNIT_TYPE_PLAYER or targetType == COMBAT_UNIT_TYPE_PLAYER_PET
            or targetType == COMBAT_UNIT_TYPE_GROUP then return end
        local now = GetFrameTimeMilliseconds()
        if not active then beginFight(now) end
        damage = damage + hitValue
    end

    local results = {
        ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_DOT_TICK,
        ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_BLOCKED_DAMAGE,
    }
    for _, source in ipairs({COMBAT_UNIT_TYPE_PLAYER, COMBAT_UNIT_TYPE_PLAYER_PET}) do
        for _, result in ipairs(results) do
            local event = NAME .. "DpsDamage" .. source .. "_" .. result
            EVENT_MANAGER:RegisterForEvent(event, EVENT_COMBAT_EVENT, onDamage)
            EVENT_MANAGER:AddFilterForEvent(event, EVENT_COMBAT_EVENT,
                REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, source,
                REGISTER_FILTER_COMBAT_RESULT, result,
                REGISTER_FILTER_IS_ERROR, false)
        end
    end
    EVENT_MANAGER:RegisterForEvent(NAME .. "DpsZone", EVENT_PLAYER_DEACTIVATED, function()
        damage, started, finished, groupDamage = 0, nil, nil, 0
        active = false
    end)

    -- Keep the personal calculation unchanged. Only count teammate events
    -- while the player is in that fight, never add personal events twice.
    local function onGroupDamage(_,_,err,_,_,_,_,source,_,target,amount)
        if err or source~=COMBAT_UNIT_TYPE_GROUP or not amount or amount<=0 then return end
        if target==COMBAT_UNIT_TYPE_PLAYER or target==COMBAT_UNIT_TYPE_PLAYER_PET
            or target==COMBAT_UNIT_TYPE_GROUP then return end
        if active and saved.showGroupDps then groupDamage=groupDamage+amount end
    end
    local function groupEvents(enabled)
        for _,result in ipairs(results) do
            local key=NAME.."TeamDps"..result
            if enabled then
                EVENT_MANAGER:RegisterForEvent(key,EVENT_COMBAT_EVENT,onGroupDamage)
                EVENT_MANAGER:AddFilterForEvent(key,EVENT_COMBAT_EVENT,
                    REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE,COMBAT_UNIT_TYPE_GROUP,
                    REGISTER_FILTER_COMBAT_RESULT,result,REGISTER_FILTER_IS_ERROR,false)
            else
                EVENT_MANAGER:UnregisterForEvent(key,EVENT_COMBAT_EVENT)
            end
        end
    end
    if saved.showGroupDps then groupEvents(true) end
    local function setGroupDps(enabled)
        if saved.showGroupDps==enabled then return end
        saved.showGroupDps=enabled
        groupDamage=0
        groupEvents(enabled)
        runtime.Request("resources")
    end
    local lastDps,lastGroup
    return function(now)
        local visible = saved.showDps and not IsMounted()
        text:SetHidden(not visible)
        if not visible then return end
        local elapsed = started and math.max(1, ((finished or now) - started) / 1000) or 1
        local dps = math.floor(damage / elapsed + 0.5)
        local group=saved.showGroupDps and GetGroupSize()>0 and math.floor((damage+groupDamage)/elapsed+.5) or nil
        if dps==lastDps and group==lastGroup then return end
        lastDps,lastGroup=dps,group
        if dps < 40000 then
            text:SetColor(1, 1, 1, 1)
        elseif dps < 70000 then
            text:SetColor(1, 0.9, 0.2, 1)
        elseif dps < 100000 then
            text:SetColor(1, 0.3, 0.05, 1)
        else
            text:SetColor(0, 0.86, 1, 1)
        end
        local value=string.format("%s DPS", ZO_CommaDelimitNumber(dps))
        if group then value=value.."  ·  "..L("Grupo").." "..ZO_CommaDelimitNumber(group) end
        SetHudText(text,value)
    end,setGroupDps
end

InitializeResourceArcs = function(position, anchorSkillPanel, followArcs)
    local accounts = GGResourceArcsSV and GGResourceArcsSV.Default
    local account = accounts and accounts[GetDisplayName()]
    local existing = account and account["$AccountWide"]
    local saved = ZO_SavedVars:NewAccountWide("GGResourceArcsSV", 1, nil, arcDefaults)
    if not saved.classicLayout072 then
        saved.x,saved.y=arcDefaults.x,arcDefaults.y
        saved.scale,saved.gap,saved.mountY=arcDefaults.scale,arcDefaults.gap,arcDefaults.mountY
        saved.classicLayout072=true
    elseif existing and not saved.linkedPosition then
        saved.x = saved.x - (position.x - arcOrigin.x)
        saved.y = saved.y - (position.y - arcOrigin.y)
    end
    saved.linkedPosition = true
    saved.dpsTargetHealth=nil
    local root = WM:CreateTopLevelWindow(NAME .. "SolidHUD")
    root:SetHidden(true)
    local canvas = WM:CreateControl(nil, root, CT_CONTROL)
    canvas:SetDimensions(1, 1)
    canvas:SetAnchor(CENTER, root, CENTER, 0, 0)
    local left = WM:CreateControl(nil, canvas, CT_CONTROL)
    local right = WM:CreateControl(nil, canvas, CT_CONTROL)
    left:SetDimensions(1, 1)
    right:SetDimensions(1, 1)
    local function syncBars()
        runtime.barDX,runtime.barDY=position.barDX,position.barDY
        runtime.moveBars(position.x-skillDefaults.x+position.barDX,position.y-skillDefaults.y+position.barDY)
    end
    local function place()
        syncBars()
        root:ClearAnchors()
        root:SetAnchor(CENTER, GuiRoot, CENTER,
            saved.x + position.x - arcOrigin.x,
            saved.y + position.y - arcOrigin.y)
    end
    local function layout()
        local scale = saved.scale / 100
        canvas:SetScale(scale)
        left:ClearAnchors()
        left:SetAnchor(CENTER, canvas, CENTER, position.arcDX/scale-saved.gap, position.arcDY/scale)
        right:ClearAnchors()
        right:SetAnchor(CENTER, canvas, CENTER, position.arcDX/scale+saved.gap, position.arcDY/scale)
        root:SetDimensions((320 + 2 * math.max(0, saved.gap)) * scale, 404 * scale)
    end
    layout()
    place()

    local health, tintHealth = bar(left, COMBAT_MECHANIC_FLAGS_HEALTH, -1, -143, -170, 340, false, "", -8)
    local stamina, tintStamina = bar(right, COMBAT_MECHANIC_FLAGS_STAMINA, 1, 100, -170, 166, false, "Top", -22)
    local magicka, tintMagicka = bar(right, COMBAT_MECHANIC_FLAGS_MAGICKA, 1, 100, 2, 168, true, "Bottom", 21)
    local function applyPalette(value)
        saved.resourcePalette = resourceColors[value] and value or arcDefaults.resourcePalette
        local colors = runtime.ResourceColors(runtime.skillColors,resourceColors[saved.resourcePalette])
        tintHealth(colors.health)
        tintStamina(colors.stamina)
        tintMagicka(colors.magicka)
    end
    if saved.resourcePalette and not resourceColors[saved.resourcePalette] then saved.resourcePalette="Aurora" end
    applyPalette(saved.resourcePalette)
    function runtime.RefreshResources() applyPalette(saved.resourcePalette) end
    if saved.resourceText~=nil then saved.resourceText=nil end
    local mountBar = WM:CreateControl(nil, canvas, CT_CONTROL)
    local trackWidth = 156
    mountBar:SetDimensions(trackWidth, 6)
    local function placeMount()
        mountBar:ClearAnchors()
        mountBar:SetAnchor(CENTER, canvas, CENTER, 0, saved.mountY)
    end
    placeMount()
    mountBar:SetHidden(true)

    local function strip(x,y,w,h,level,r,g,b,a)
        local t=WM:CreateControl(nil,mountBar,CT_TEXTURE)
        t:SetAnchor(LEFT,mountBar,LEFT,x,y)
        t:SetDimensions(w,h)
        t:SetDrawLayer(DL_ARTWORK)
        t:SetDrawLevel(level)
        t:SetColor(r,g,b,a)
        return t
    end
    strip(-3,0,trackWidth+6,12,0,0.02,0.02,0.01,0.92)
    strip(-2,0,trackWidth+4,10,1,0.74,0.63,0.39,1)
    strip(-1,0,trackWidth+2,8,2,0.045,0.065,0.055,1)
    local fill=strip(0,0,trackWidth,6,3,0.2,0.84,0.45,1)
    local shine=strip(0,-2,trackWidth,1,4,1,1,1,0.32)
    for i=1,3 do
        strip(trackWidth*i/4-0.5,0,1,6,5,0.03,0.04,0.02,0.65)
    end
    local percent=label(mountBar,0,-15,15)

    local lastMountRatio
    local function updateMount(mounted)
        mountBar:SetHidden(not mounted)
        if not mounted then return end
        local current, maximum = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA)
        local ratio = maximum and maximum > 0 and current and math.max(0, math.min(1, current / maximum))
        if not ratio or (saved.mountHideFull and ratio>=1) then
            mountBar:SetHidden(true)
            return
        end
        percent:SetHidden(not saved.mountPercent)
        if ratio ~= lastMountRatio then
            fill:SetHidden(ratio == 0)
            shine:SetHidden(ratio == 0)
            if ratio > 0 then
                fill:SetWidth(trackWidth*ratio)
                shine:SetWidth(trackWidth*ratio)
            end
            if ratio<=0.20 then
                fill:SetColor(0.96,0.22,0.14,1)
            elseif ratio<=0.40 then
                fill:SetColor(1,0.66,0.12,1)
            else
                fill:SetColor(0.2,0.84,0.45,1)
            end
            SetHudText(percent,math.floor(ratio*100).."%")
            lastMountRatio = ratio
        end
    end

    local channelBar = WM:CreateControl(nil, canvas, CT_CONTROL)
    local trackLength=246
    channelBar:SetDimensions(274, 26)
    channelBar:SetAnchor(TOP, canvas, CENTER, 0, 168)
    local anchorSlot
    function runtime.AnchorChannel(slot)
        if slot==anchorSlot then return end
        anchorSlot=slot
        channelBar:ClearAnchors()
        if slot then channelBar:SetAnchor(BOTTOM,slot,TOP,0,-10)
        else channelBar:SetAnchor(TOP,canvas,CENTER,0,145) end
    end
    channelBar:SetAlpha(1)
    channelBar:SetHidden(true)

    local channelBackground = WM:CreateControl(nil, channelBar, CT_TEXTURE, 4)
    channelBackground:SetAnchorFill(channelBar)
    channelBackground:SetDrawLayer(DL_BACKGROUND)
    channelBackground:SetColor(0, 0, 0, 1)

    local channelFill = WM:CreateControl(nil, channelBar, CT_TEXTURE, 4)
    channelFill:SetDimensions(trackLength, 22)
    channelFill:SetAnchor(LEFT, channelBar, LEFT, 26, 0)
    channelFill:SetDrawLayer(DL_ARTWORK)
    function runtime.ThemeChannel(c)
        if c then channelFill:SetColor(c.r,c.g,c.b,1)
        else channelFill:SetColor(0.95,0.73,0.29,1) end
    end
    runtime.ThemeChannel(runtime.skillColors.themeCast)
    local shine=WM:CreateControl(nil,channelFill,CT_TEXTURE)
    shine:SetAnchor(TOPLEFT,channelFill,TOPLEFT)
    shine:SetAnchor(TOPRIGHT,channelFill,TOPRIGHT)
    shine:SetHeight(10)
    shine:SetDrawLayer(DL_CONTROLS)
    shine:SetColor(1,1,1,.17)

    local channelIcon = WM:CreateControl(nil, channelBar, CT_TEXTURE, 4)
    channelIcon:SetDimensions(22, 22)
    channelIcon:SetAnchor(LEFT, channelBar, LEFT, 2, 0)
    channelIcon:SetDrawLayer(DL_CONTROLS)

    local channelName = WM:CreateControl(nil, channelBar, CT_LABEL)
    SetHudFont(channelName, 17)
    channelName:SetAnchor(LEFT, channelBar, LEFT, 31, 0)
    runtime.CastLabel(channelName,199,25)

    local channelTime = WM:CreateControl(nil, channelBar, CT_LABEL)
    SetHudFont(channelTime, 16)
    channelTime:SetAnchor(RIGHT, channelBar, RIGHT, -6, 0)

    local channelEnd, channelDuration = 0, 0
    local function showAbility(abilityId, name, icon, allowInstant)
        if not abilityId or abilityId == 0 then return end
        local isChanneled, castTime, channelTime = GetAbilityCastInfo(abilityId, nil, "player")
        local duration = isChanneled and channelTime and channelTime > 0 and channelTime or castTime
        if not duration or duration <= 0 then
            if not allowInstant then return end
            duration = 1000
        end
        channelDuration = duration
        channelEnd = GetFrameTimeMilliseconds() + duration
        local abilityName = name or GetAbilityName(abilityId, "player")
        SetHudText(channelName, (abilityName:gsub("%^%a+$", "")))
        channelIcon:SetTexture(icon or GetAbilityIcon(abilityId))
    end

    EVENT_MANAGER:RegisterForEvent(NAME .. "ChannelSlot", EVENT_ACTION_SLOT_ABILITY_USED, function(_, slot)
        if slot < 3 or slot > 8 then return end
        showAbility(GetSlotBoundId(slot), GetSlotName(slot), GetSlotTexture(slot), true)
    end)

    local beginEvent = NAME .. "ChannelBegin"
    EVENT_MANAGER:RegisterForEvent(beginEvent, EVENT_COMBAT_EVENT,
        function(_, _, _, abilityName, _, _, _, _, _, _, _, _, _, _, _, _, abilityId)
            showAbility(abilityId, abilityName, nil, false)
        end)
    EVENT_MANAGER:AddFilterForEvent(beginEvent, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_BEGIN)

    local interruptEvent = NAME .. "ChannelInterrupt"
    EVENT_MANAGER:RegisterForEvent(interruptEvent, EVENT_COMBAT_EVENT, function()
        channelEnd = 0
    end)
    EVENT_MANAGER:AddFilterForEvent(interruptEvent, EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER,
        REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_INTERRUPT)

    EVENT_MANAGER:RegisterForEvent(NAME .. "ChannelReset", EVENT_PLAYER_DEACTIVATED, function()
        channelEnd = 0
    end)

    local updateDps, setGroupDps = InitializeDps(canvas, saved)
    local hint = label(canvas, 0, -188, 16)
    SetHudText(hint, L("Arrastra el HUD completo"))
    hint:SetHidden(true)
    root:SetHandler("OnMoveStop", function(self)
        local x, y = self:GetCenter()
        local sx, sy = GuiRoot:GetCenter()
        position.x = x - sx - saved.x + arcOrigin.x
        position.y = y - sy - saved.y + arcOrigin.y
        place()
    end)

    local moving = false
    function runtime.ResourceStance()
        return moving or not ArePlayerWeaponsSheathed()
    end
    local function setMoving(enabled)
        moving = enabled
        root:SetMouseEnabled(enabled)
        root:SetMovable(enabled)
        hint:SetHidden(not enabled)
        if enabled then
            followArcs(root, saved.x, saved.y)
        else
            anchorSkillPanel()
        end
        d(enabled and L("Activa el cursor y arrastra. Escribe /ggarcos bloquear al terminar.") or L("Posicion bloqueada y guardada."))
    end

    SLASH_COMMANDS["/ggarcos"] = function(input)
        local command, argument = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
        if command == "" then
            setMoving(not moving)
        elseif (command == "mover" or command == "move") then
            setMoving(true)
        elseif (command == "bloquear" or command == "lock") then
            setMoving(false)
        elseif command == "reset" then
            saved.x, saved.y = arcDefaults.x, arcDefaults.y
            saved.scale, saved.gap = arcDefaults.scale, arcDefaults.gap
            position.x, position.y = skillDefaults.x, skillDefaults.y
            position.barDX,position.barDY,position.arcDX,position.arcDY=0,0,0,0
            layout()
            place()
            if moving then
                followArcs(root, saved.x, saved.y)
            else
                anchorSkillPanel()
            end
            d(L("Posición del HUD y ajustes de arcos restaurados."))
        else
            local number = tonumber(argument)
            if (command == "tamano" or command == "size") and number and number >= 65 and number <= 150 then
                saved.scale = number
            elseif (command == "separacion" or command == "spacing") and number and number >= -60 and number <= 100 then
                saved.gap = number
            else
                d(L("/ggarcos mover | /ggarcos bloquear | /ggarcos tamano 65-150 | /ggarcos separacion -60 a 100 | /ggarcos reset"))
                return
            end
            layout()
            d(L("Tamano: ") .. saved.scale .. L("% | Separacion: ") .. saved.gap)
        end
    end
    SLASH_COMMANDS["/ggarcs"]=SLASH_COMMANDS["/ggarcos"]
    local movement={}
    local function group(title,x,y,bx,by)
        movement[#movement+1]={type="header",name=title}
        local function axis(label,key,base,limit)
            movement[#movement+1]={type="slider",name=label,min=-limit,max=limit,step=1,default=0,
                getFunc=function() return position[key]-base end,
                setFunc=function(value)
                    position[key]=base+value
                    if x=="arcDX" then layout() return end
                    place()
                    if moving then followArcs(root,saved.x,saved.y) else anchorSkillPanel() end
                end}
        end
        axis(L("Horizontal (X)"),x,bx,1200)
        axis(L("Vertical (Y)"),y,by,1000)
    end
    group(L("Todo el HUD"),"x","y",skillDefaults.x,skillDefaults.y)
    group(L("Barras, poción y máximas"),"barDX","barDY",0,0)
    group(L("Arcos de recursos"),"arcDX","arcDY",0,0)
    local spacing={
        type="slider",name=L("Separación entre arcos"),min=-60,max=100,step=1,default=arcDefaults.gap,
        getFunc=function() return saved.gap end,
        setFunc=function(value) saved.gap=value layout() end,
    }
    movement[#movement+1]=spacing
    local options = {
        {
            type = "dropdown", name = L("Paleta de recursos"),
            tooltip = L("Para usar la paleta de recursos sin cambios, elige Original en General."),
            choices = { "Grillo", "Aurora" }, default = arcDefaults.resourcePalette,
            getFunc = function() return saved.resourcePalette end,
            setFunc = applyPalette,
        },
        {
            type = "checkbox", name = L("Mostrar contador de DPS"),
            tooltip = L("Daño del jugador y sus mascotas dividido entre el tiempo del combate, sumado sobre todos los enemigos. Conserva el resultado al terminar y se reinicia en el siguiente combate. Se oculta mientras cabalgas. Colores: blanco por debajo de 40.000, amarillo desde 40.000, naranja fuego desde 70.000 y cian desde 100.000."),
            default = true,
            getFunc = function() return saved.showDps end,
            setFunc = function(value) saved.showDps = value end,
        },
        {
            type="checkbox",name=L("Mostrar DPS del grupo"),
            tooltip=L("Junto al DPS personal, suma tu daño y el daño de grupo registrado por ESO durante tu combate. Solo aparece en grupo."),
            default=false,disabled=function() return not saved.showDps end,
            getFunc=function() return saved.showGroupDps end,
            setFunc=setGroupDps,
        },
        {
            type = "slider", name = L("Tamaño (%)"), min = 65, max = 150, step = 1, default = arcDefaults.scale,
            getFunc = function() return saved.scale end,
            setFunc = function(value)
                saved.scale = value
                layout()
            end,
        },
        {
            type = "button", name = L("Restaurar ajustes"),
            func = function()
                saved.scale,saved.gap=arcDefaults.scale,arcDefaults.gap
                position.arcDX,position.arcDY=0,0
                layout()
            end,
        },
    }

    if IsKeyboardUISupported() then
        table.insert(options,{type="button",name=L("Desbloquear posición del HUD"),func=function() setMoving(true) end})
        table.insert(options,{type="button",name=L("Bloquear posición del HUD"),func=function() setMoving(false) end})
    end
    table.insert(options,{type="header",name=L("Aguante de la montura")})
    table.insert(options,{type="checkbox",name=L("Mostrar porcentaje"),default=true,
        getFunc=function() return saved.mountPercent end,
        setFunc=function(v) saved.mountPercent=v end})
    table.insert(options,{type="checkbox",name=L("Ocultar al llegar al 100 %"),default=false,
        getFunc=function() return saved.mountHideFull end,
        setFunc=function(v) saved.mountHideFull=v end})
    table.insert(options,{type="slider",name=L("Posición vertical de la barra de montura"),
        min=0,max=300,step=1,default=arcDefaults.mountY,
        getFunc=function() return saved.mountY end,
        setFunc=function(v) saved.mountY=v placeMount() end})
    local previousVisible, previousMounted, previousRoot, previousCasting
    local dirty, nextSync = {},0
    local function onPower(_,unit,_,power)
        if unit~="player" then return end
        if power==COMBAT_MECHANIC_FLAGS_HEALTH or power==COMBAT_MECHANIC_FLAGS_MAGICKA or
           power==COMBAT_MECHANIC_FLAGS_STAMINA or power==COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA then
            dirty[power]=true
        end
    end
    local function onShield()
        dirty[COMBAT_MECHANIC_FLAGS_HEALTH]=true
    end
    local signals={
        [EVENT_POWER_UPDATE]=onPower,
        [EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED]=onShield,
        [EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED]=onShield,
        [EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED]=onShield,
    }
    local function resumeResources()
        nextSync=0
        for event,callback in pairs(signals) do
            EVENT_MANAGER:RegisterForEvent(NAME,event,callback)
            EVENT_MANAGER:AddFilterForEvent(NAME,event,REGISTER_FILTER_UNIT_TAG,"player")
        end
    end
    -- ESO may fade its bars back in on damage, mount changes or scene changes.
    local nativeNames={"ZO_PlayerAttributeHealth","ZO_PlayerAttributeMagicka",
        "ZO_PlayerAttributeStamina","ZO_PlayerAttributeMountStamina"}
    local hiddenByGrillo={}
    local function suppressResources()
        for _,key in ipairs(nativeNames) do
            local control=_G[key]
            if control and not control:IsHidden() then
                hiddenByGrillo[control]=true
                control:SetHidden(true)
            end
        end
    end
    local function pauseResources()
        for control in pairs(hiddenByGrillo) do
            control:SetHidden(false)
            hiddenByGrillo[control]=nil
        end
        for event in pairs(signals) do EVENT_MANAGER:UnregisterForEvent(NAME,event) end
        root:SetHidden(true)
        previousRoot=false
    end
    runtime.Add("resources",100,function(now)
        suppressResources()
        local alive=not IsUnitDead("player")
        local visible = alive and runtime.ResourceStance()
        local mounted = alive and IsMounted()
        updateDps(now)
        local remaining = channelEnd - now
        local casting = visible and not mounted and remaining > 0
        if casting ~= previousCasting then
            channelBar:SetHidden(not casting)
            previousCasting = casting
        end
        if casting then
            channelFill:SetWidth(trackLength * math.min(1, remaining / channelDuration))
            SetHudText(channelTime, string.format("%.1f", remaining / 1000))
        end
        local showRoot = visible or mounted
        if showRoot ~= previousRoot then
            root:SetHidden(not showRoot)
            previousRoot = showRoot
        end
        local changed = visible ~= previousVisible or mounted ~= previousMounted
        if visible ~= previousVisible then
            left:SetHidden(not visible)
            right:SetHidden(not visible)
            previousVisible = visible
        end
        if previousMounted and not mounted then updateMount(false) end
        previousMounted = mounted
        if not showRoot then return end

        local full=changed or now>=nextSync
        if full then nextSync=now+1000 end
        if visible then
            if full or dirty[COMBAT_MECHANIC_FLAGS_HEALTH] then health() end
            if full or dirty[COMBAT_MECHANIC_FLAGS_MAGICKA] then magicka() end
            if full or dirty[COMBAT_MECHANIC_FLAGS_STAMINA] then stamina() end
        end
        if mounted and (full or dirty[COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA]) then updateMount(true) end
        for power in pairs(dirty) do dirty[power]=nil end
    end,pauseResources,function()
        suppressResources()
        resumeResources()
    end)
    return options, movement
end
end

local name = "GrilloGamepadCircles"
local defaultPalette = skillDefaults.palette
local palettes = {
    { "mistico", "Místico Legendario", { 255 / 255, 189 / 255, 64 / 255 } },
    { "azul", "Azul Élite", { 57 / 255, 230 / 255, 0 / 255 } },
    { "aqua", "Aqua Fuego", { 255 / 255, 133 / 255, 0 / 255 } },
    { "glacial", "Glacial", { 22 / 255, 132 / 255, 255 / 255 } },
    { "bosque", "Bosque", { 22 / 255, 155 / 255, 36 / 255 } },
    { "dorado", "Dorado Real", { 255 / 255, 255 / 255, 255 / 255 } },
    { "rosa", "Rosa Épico", { 255 / 255, 0 / 255, 255 / 255 } },
    { "fuego", "Fuego Infernal", { 1, 36 / 255, 77 / 255 } },
    { "neon", "Neón Oscuro", { 166 / 255, 86 / 255, 255 / 255 } },
    { "clase", "Colores por clase" },
}
local classColors = {
    [1] = { 240 / 255, 90 / 255, 36 / 255 },
    [4] = { 32 / 255, 197 / 255, 213 / 255 },
    [2] = { 40 / 255, 120 / 255, 232 / 255 },
    [6] = { 229 / 255, 181 / 255, 43 / 255 },
    [3] = { 197 / 255, 30 / 255, 53 / 255 },
    [5] = { 101 / 255, 33 / 255, 139 / 255 },
    [117] = { 23 / 255, 107 / 255, 53 / 255 },
}
local wm = WINDOW_MANAGER
local categories = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local rows = {}
local panel
local settings
local quickslot, companionUltimate
local ultimateOnBackup = false
local keyLabels = {}

local function CreateSlot(parent, x, size, round, iconInset)
    local frame = wm:CreateControl(nil, parent, CT_BACKDROP)
    frame:SetDimensions(size, size)
    frame:SetAnchor(LEFT, parent, LEFT, x, 0)
    frame:SetCenterColor(0.05, 0.05, 0.05, 0.9)
    frame:SetEdgeTexture("", 1, 1, 2)
    frame:SetEdgeColor(0.13, 0.13, 0.13, 1)
    local icon = wm:CreateControl(nil, frame, CT_CONTROL)
    iconInset = iconInset or 3
    icon:SetAnchor(TOPLEFT, frame, TOPLEFT, iconInset, iconInset)
    icon:SetAnchor(BOTTOMRIGHT, frame, BOTTOMRIGHT, -iconInset, -iconInset)
    local textures = {}
    if round then
        frame:SetCenterColor(0, 0, 0, 0)
        frame:SetEdgeColor(0, 0, 0, 0)
        -- Preserve the full texture and let ESO clip the potion and both ultimates in screen space.
        local whole
        if size==54 or (size==56 and x==5) then
            local candidate=wm:CreateControl(nil,icon,CT_TEXTURE)
            if candidate.SetCircularClip then
                whole=candidate
                local function crop(c)
                    local x,y=c:GetCenter()
                    local radius=math.min(c:GetRight()-c:GetLeft(),c:GetBottom()-c:GetTop())/2
                    if radius>0 then c:SetCircularClip(x,y,radius) end
                end
                whole:SetHandler("OnRectChanged",crop)
                whole:SetHandler("OnEffectivelyShown",crop)
                whole:SetAnchorFill(icon)
                whole:SetTextureCoords(0,1,0,1)
                textures[1]=whole
            else candidate:SetHidden(true) end
        end
        if not whole then
        local diameter = size - 2 * iconInset
        local radius = diameter / 2
        for y = 0, diameter - 1 do
            local offset = y + 0.5 - radius
            local halfWidth = math.sqrt(radius * radius - offset * offset)
            local left = radius - halfWidth
            local strip = wm:CreateControl(nil, icon, CT_TEXTURE)
            strip:SetDimensions(2 * halfWidth, 1.45)
            strip:SetAnchor(TOPLEFT, icon, TOPLEFT, left, y - 0.225)
            strip:SetTextureCoords(left / diameter, 1 - left / diameter,
                y / diameter, (y + 1) / diameter)
            textures[#textures + 1] = strip
        end
        end
    else
        local texture = wm:CreateControl(nil, icon, CT_TEXTURE)
        texture:SetAnchorFill(icon)
        textures[1] = texture
    end

    local label = wm:CreateControl(nil, frame, CT_LABEL)
    label:SetAnchorFill(frame)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    SetHudFont(label, size == 54 and 15 or 23)
    return { frame = frame, icon = icon, label = label, textures = textures }
end

local function SetIcon(slot, texture)
    if slot.texture == texture then return end
    for _, strip in ipairs(slot.textures) do
        strip:SetTexture(texture)
    end
    slot.texture = texture
end

local function AddRing(slot, size, red, green, blue)
    local ring = wm:CreateControl(nil, slot.frame, CT_CONTROL)
    ring:SetDimensions(size, size)
    ring:SetAnchor(CENTER, slot.frame, CENTER)
    slot.ring = ring
    slot.arcColor = { red, green, blue }
    slot.arcSize = size
end

local ringSteps = 120
local movingRings = {}

-- One shared 11x11 atlas. Each 88px frame has a two-pixel transparent gutter.
local function RingFrame(texture, index)
    local x,y = (index%11)*92+2, math.floor(index/11)*92+2
    texture:SetTextureCoords(x/1024,(x+88)/1024,y/1024,(y+88)/1024)
end

local function RingLayer(slot, level)
    local layer = wm:CreateControl(nil,slot.ring,CT_TEXTURE)
    layer:SetAnchorFill(slot.ring)
    layer:SetTexture("GrilloGamepad/textures/ringProgress.dds")
    layer:SetDrawLayer(DL_OVERLAY)
    layer:SetDrawLevel(level)
    layer:SetColor(slot.arcColor[1],slot.arcColor[2],slot.arcColor[3],1)
    layer:SetHidden(true)
    return layer
end

local function AddPotionBackground(slot)
    slot.hasDarkRingBackground = true
    -- The dark disc is created later, on the first cooldown refresh.
    -- Keep the bottle above it regardless of texture creation order.
    for _, strip in ipairs(slot.textures) do
        strip:SetDrawLayer(DL_CONTROLS)
    end
end

local function CreateRingLayers(slot)
    local base = RingLayer(slot,0)
    slot.baseLayer=base
    if slot.hasDarkRingBackground then
        base:SetDrawLayer(DL_BACKGROUND)
        base:SetColor(1,1,1,1)
        RingFrame(base,0)
    else
        local r,g,b=unpack(slot.arcColor)
        base:SetColor(r*0.28,g*0.28,b*0.28,1)
        RingFrame(base,ringSteps)
    end
    base:SetHidden(false)
    slot.progressLayer = RingLayer(slot,1)
    slot.edgeLayer = RingLayer(slot,2)
    slot.arcStep = 0
end

local function DrawRing(slot, progress)
    local step = math.max(0, math.min(1, progress)) * ringSteps
    if step == slot.arcStep then return end
    local index = math.floor(step)
    local fraction = step-index
    if index~=slot.frameIndex then
        if index>0 then RingFrame(slot.progressLayer,index) end
        slot.progressLayer:SetHidden(index==0)
        if index<ringSteps then RingFrame(slot.edgeLayer,index+1) end
        slot.frameIndex=index
    end
    slot.edgeLayer:SetHidden(fraction==0)
    if fraction>0 then slot.edgeLayer:SetAlpha(fraction) end
    slot.arcStep = step
end

local function SetRing(slot, progress, duration)
    if not slot.progressLayer then CreateRingLayers(slot) end
    progress = math.max(0, math.min(1, progress))
    if duration then
        slot.ringTime = GetFrameTimeMilliseconds()
        slot.ringDuration = duration
        slot.ringTarget = progress
        DrawRing(slot, progress)
        movingRings[slot] = true
    elseif slot.ringTarget ~= progress or slot.ringDuration then
        slot.ringDuration = nil
        local initial = slot.ringTarget == nil
        slot.ringTarget = progress
        if initial or progress == 1 or progress <= slot.arcStep / ringSteps then
            movingRings[slot] = nil
            DrawRing(slot, progress)
        else
            slot.ringTime = GetFrameTimeMilliseconds()
            slot.ringFrom = slot.arcStep / ringSteps
            movingRings[slot] = true
        end
    end
end

local animating=false
local function stopRings()
    if animating then panel:SetHandler("OnUpdate",nil) animating=false end
end
local function AnimateRings()
    if not runtime.visible or not next(movingRings) or panel:IsHidden() then stopRings() return end
    local now = GetFrameTimeMilliseconds()
    for slot in pairs(movingRings) do
        local elapsed = math.max(0, now - slot.ringTime)
        if slot.ringDuration then
            -- Advance between cooldown readings. Only ESO confirms completion.
            local progress = slot.ringTarget + elapsed / slot.ringDuration
            DrawRing(slot, math.min(0.9999, progress))
            if progress >= 1 then movingRings[slot] = nil end
        else
            local t = math.min(1, elapsed / 350)
            local smooth = t * t * (3 - 2 * t)
            DrawRing(slot, slot.ringFrom + (slot.ringTarget - slot.ringFrom) * smooth)
            if t == 1 then movingRings[slot] = nil end
        end
    end
end

local function FormatTime(seconds)
    if seconds >= 1 then return tostring(math.ceil(seconds)) end
    return string.format("%.1f", seconds)
end

local function SetHidden(control, hidden)
    if control.grilloHidden == hidden then return end
    control:SetHidden(hidden)
    control.grilloHidden = hidden
end

local function CreateUltimateGlow(slot)
    local glow = wm:CreateControl(nil, slot.frame, CT_CONTROL)
    glow:SetAnchor(CENTER, slot.frame, CENTER)
    glow:SetDimensions(40, 40)
    glow:SetHidden(true)

    -- Run the native animation on hidden textures and draw only its circular crop.
    local drivers = wm:CreateControl(nil, glow, CT_CONTROL)
    drivers:SetAnchorFill(glow)
    drivers:SetAlpha(0)
    local function CreateEffect(texture, template)
        local control = wm:CreateControl(nil, drivers, CT_TEXTURE)
        control:SetAnchorFill(drivers)
        control:SetTexture(texture)
        control:SetHidden(true)
        return control, ANIMATION_MANAGER:CreateTimelineFromVirtual(template, control)
    end

    local strips = {}
    for y = 0, 19 do
        local dy = y * 2 + 1 - 20
        local halfWidth = math.sqrt(400 - dy * dy)
        local left = 20 - halfWidth
        local strip = wm:CreateControl(nil, glow, CT_TEXTURE)
        strip:SetAnchor(TOPLEFT, glow, TOPLEFT, left, y * 2)
        strip:SetDimensions(2 * halfWidth, 2)
        strip:SetBlendMode(TEX_BLEND_MODE_ADD)
        strip:SetDrawLayer(DL_BACKGROUND)
        strips[#strips + 1] = { control = strip, left = left / 40, top = y / 20 }
    end

    slot.readyBurst, slot.readyBurstTimeline = CreateEffect(
        "EsoUI/Art/ActionBar/coolDown_completeEFX.dds", "UltimateReadyBurst")
    slot.readyLoop, slot.readyLoopTimeline = CreateEffect(
        "EsoUI/Art/ActionBar/abilityHighlight_mage_med.dds", "UltimateReadyLoop")
    slot.readyBurstTimeline:SetHandler("OnStop", function()
        slot.readyBurst:SetHidden(true)
        if slot.readyGlowActive then
            slot.readyLoop:SetHidden(false)
            slot.readyLoopTimeline:PlayFromStart()
        end
    end)
    local previous, oldLeft, oldRight, oldTop, oldBottom
    glow:SetHandler("OnUpdate", function()
        if not runtime.visible or not slot.readyGlowActive or panel:IsHidden() then return end
        local driver = slot.readyBurst:IsHidden() and slot.readyLoop or slot.readyBurst
        local left, right, top, bottom = driver:GetTextureCoords()
        if previous == driver and oldLeft == left and oldRight == right
            and oldTop == top and oldBottom == bottom then return end
        local changedTexture = previous ~= driver
        previous, oldLeft, oldRight, oldTop, oldBottom = driver, left, right, top, bottom
        local width, height = right - left, bottom - top
        for _, strip in ipairs(strips) do
            if changedTexture then
                strip.control:SetTexture(driver == slot.readyBurst
                    and "EsoUI/Art/ActionBar/coolDown_completeEFX.dds"
                    or "EsoUI/Art/ActionBar/abilityHighlight_mage_med.dds")
            end
            strip.control:SetTextureCoords(left + width * strip.left, right - width * strip.left,
                top + height * strip.top, top + height * (strip.top + 0.05))
        end
    end)
    return glow
end

local function RefreshUltimateGlow(slot, ready)
    if not slot.readyGlow or slot.readyGlowActive == ready then return end
    slot.readyGlowActive = ready
    slot.readyGlow:SetHidden(not ready)
    for _, texture in ipairs(slot.textures) do
        texture:SetAlpha(ready and 0.78 or 1)
    end
    if ready then
        slot.readyBurst:SetHidden(false)
        slot.readyBurstTimeline:PlayFromStart()
    else
        slot.readyBurstTimeline:Stop()
        slot.readyLoopTimeline:Stop()
        slot.readyBurst:SetHidden(true)
        slot.readyLoop:SetHidden(true)
    end
end

-- Read-only observations of the standard rings. Never infer readiness from a swap.
local potionState={}
local ultimateStates={}
local function resetCircle(slot)
    runtime.CircleLoop(slot,nil)
end
local function resetNotices(keepPotion)
    if not keepPotion then
        if potionState.index then potionState={} end
        resetCircle(quickslot)
    end
    if next(ultimateStates) then ultimateStates={} end
    for _,row in ipairs(rows) do resetCircle(row.slots[6]) end
end
local function potionNotice(index,category,remaining,cooling,quantity,texture)
    local s=potionState
    local now=GetFrameTimeMilliseconds()
    if index~=s.index or texture~=s.texture or not quantity or quantity<=0 then
        resetCircle(quickslot)
        s={index=index,texture=texture}
        potionState=s
    end
    if not quantity or quantity<=0 then return end
    if cooling then
        if s.start then resetCircle(quickslot) s.start=nil end
        s.deadline=now+remaining
    elseif s.deadline and now>=s.deadline then
        s.deadline=nil
        local link=GetSlotItemLink(index,category)
        if link and link~="" and GetItemLinkItemType(link)==ITEMTYPE_POTION then
            s.start=now
            runtime.CircleLoop(quickslot,now)
        end
    end
    if s.start and now-s.start>=runtime.CircleLifetime then s.start=nil end
end
local function ultimateNotice(slot,category,actionSlot,power,cost)
    local id=GetSlotBoundId(actionSlot,category)
    local s=ultimateStates[category]
    local now=GetFrameTimeMilliseconds()
    if not id or id<=0 or not cost or cost<=0 or slot.frame:IsHidden() then
        ultimateStates[category]=nil
        resetCircle(slot)
        return
    end
    if not s or s.id~=id then
        s={id=id}
        ultimateStates[category]=s
    end
    local ready=power>=cost
    if not ready or (s.power and power<s.power) then
        s.start=nil
    elseif s.ready==false and s.power<cost and power>s.power then
        s.start=now
    end
    s.power,s.ready,s.slot=power,ready,slot
    if s.start and now-s.start>=runtime.CircleLifetime then s.start=nil end
    runtime.CircleLoop(slot,s.start)
end

local function RefreshQuickslot()
    local index = GetCurrentQuickslot()
    local category = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
    local used = index and index > 0 and IsSlotUsed(index, category)
    SetHidden(quickslot.frame, not used)
    if not used then if potionState.index then potionState={} resetCircle(quickslot) end return end

    local texture = GetSlotTexture(index, category)
    SetIcon(quickslot, texture)
    local remaining, duration, global = GetSlotCooldownInfo(index, category)
    local cooling = remaining > 0 and duration > 0 and not global
    SetRing(quickslot, cooling and 1 - remaining / duration or 1, cooling and duration or nil)
    SetHudText(quickslot.label, cooling and FormatTime(remaining / 1000) or "")
    local quantity = GetSlotItemCount(index, category)
    potionNotice(index,category,remaining,cooling,quantity,texture)
    SetHudText(quickslot.quantity, quantity and tostring(quantity) or "")
end

local function RefreshCompanionUltimate()
    local category = HOTBAR_CATEGORY_COMPANION
    local index = (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1
    local icon
    if HasActiveCompanion() and DoesUnitExist("companion") and IsSlotUsed(index, category) then
        icon = GetSlotTexture(index, category)
    end
    local visible = icon ~= nil and icon ~= ""
    SetHidden(companionUltimate.frame, not visible)
    if not visible then return end

    SetIcon(companionUltimate, icon)
    local power = GetUnitPower("companion", COMBAT_MECHANIC_FLAGS_ULTIMATE) or 0
    local cost = GetSlotAbilityCost(index, COMBAT_MECHANIC_FLAGS_ULTIMATE, category) or 0
    SetRing(companionUltimate, cost > 0 and power / cost or 0)
    SetHudText(companionUltimate.label, tostring(power))
end

local function IsWeaponBar(active)
    return active == categories[1] or active == categories[2]
end

local function HasTemporarySlots(active)
    if active == nil then return false end
    for index = 1, 6 do
        if IsSlotUsed((ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2) + index, active) then
            return true
        end
    end
    return false
end

local function UpdateHotbarVisibility(visible)
    local showWeaponBars = visible
    if panel.grilloWeaponBars ~= showWeaponBars then
        panel.grilloWeaponBars = showWeaponBars
        panel:SetAlpha(showWeaponBars and 1 or 0)
        if not showWeaponBars then
            for _, row in ipairs(rows) do
                for _, slot in ipairs(row.slots) do
                    if slot.readyGlow then RefreshUltimateGlow(slot, false) end
                end
            end
        end
    end
    return showWeaponBars
end

local function HideControl(control)
    if control then
        control:SetAlpha(0)
        control:SetMouseEnabled(false)
    end
end

local function RefreshBarMode()
    local ultimate = (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1
    for _, category in ipairs({HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP, HOTBAR_CATEGORY_COMPANION}) do
        local button = ZO_ActionBar_GetButton(ultimate, category)
        if button then HideControl(button.slot) end
    end
    local potion = ZO_ActionBar_GetButton(GetCurrentQuickslot(), HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
    if potion then HideControl(potion.slot) end
    HideControl(QuickslotButton)
    HideControl(ActionButton8)
    HideControl(CompanionUltimateButton)
end

local function Refresh()
    if panel:IsHidden() then return end
    RefreshBarMode()
    local active = GetActiveHotbarCategory()
    local weaponBar = IsWeaponBar(active)
    if not UpdateHotbarVisibility(not IsUnitDead("player") and (weaponBar or HasTemporarySlots(active))) then resetNotices() return end

    RefreshQuickslot()
    RefreshCompanionUltimate()
    local power = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
    local onBackup = active == categories[2]
    if ultimateOnBackup ~= onBackup then
        rows[1].slots[6], rows[2].slots[6] = rows[2].slots[6], rows[1].slots[6]
        ultimateOnBackup = onBackup
    end
    local ultimateReady = false
    local hasUltimate = IsSlotUsed((ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2) + 6, active)
    SetHidden(rows[2].control, not weaponBar)
    local single = not weaponBar or not GrilloGamepadHUD.hasSecond
    SetHidden(rows[2].slots[6].frame, single and not onBackup)
    SetHidden(rows[1].slots[6].frame, (single and onBackup) or (not weaponBar and not hasUltimate))
    SetHidden(keyLabels[8], not weaponBar and not hasUltimate)
    if not weaponBar then
        RefreshUltimateGlow(rows[2].slots[6], false)
    end

    if not weaponBar then resetNotices(true) end
    local rowCount = weaponBar and #categories or 1
    for rowIndex = 1, rowCount do
        local category = weaponBar and categories[rowIndex] or active
        local row = rows[rowIndex]
        local selected = category == active
        local bottom = not selected
        if row.bottom ~= bottom then
            row.control:ClearAnchors()
            row.control:SetScale(bottom and 0.96 or 1.07)
            row.control:SetAnchor(TOPLEFT, panel, TOPLEFT, bottom and 91 or 78, bottom and 61 or 4)
            row.bottom = bottom
        end
        if row.selected ~= selected then
            row.control:SetAlpha(selected and 1 or 0.68)
            row.selected = selected
        end
        do local index = 6
            local slot = row.slots[index]
            local actionSlot = (ACTION_BAR_FIRST_NORMAL_SLOT_INDEX or 2) + index
            local texture, _, activationTexture = GetSlotTexture(actionSlot, category)
            local used = IsSlotUsed(actionSlot, category) and texture and texture ~= ""
            SetHidden(slot.icon, not used)
            SetHidden(slot.label, not used or (slot.ring ~= nil and bottom))
            if slot.ring then
                SetHidden(slot.ring, not used)
            end

            if not used then ultimateStates[category]=nil resetCircle(slot) end
            if not used and slot.readyGlow then RefreshUltimateGlow(slot,false) end
            if used then
                SetIcon(slot, texture)
                if index == 6 then
                    local cost = GetSlotAbilityCost(actionSlot, COMBAT_MECHANIC_FLAGS_ULTIMATE, category)
                    SetHudText(slot.label, tostring(power))
                    local ready = selected and cost > 0 and power >= cost
                        and IsSlotUsable(actionSlot, category)
                    RefreshUltimateGlow(slot, ready)
                    if ready then ultimateReady = true end
                    if slot.ultimateReady ~= ready then
                        local brightness = ready and 1 or 0.48
                        for _, texture in ipairs(slot.textures) do
                            texture:SetColor(brightness, brightness, brightness, 1)
                            texture:SetDesaturation(ready and 0 or 0.42)
                        end
                        if ready then
                            slot.label:SetColor(1, 0.77, 0.22, 1)
                        else
                            slot.label:SetColor(1, 0.95, 0.82, 1)
                        end
                        slot.ultimateReady = ready
                    end
                    SetRing(slot, cost > 0 and power / cost or 0)
                    if weaponBar then ultimateNotice(slot,category,actionSlot,power,cost) end
                end
            end
        end
    end
    local key = keyLabels[8]
    if key.grilloReady ~= ultimateReady then
        if ultimateReady then
            key:SetColor(1, 0.77, 0.22, 1)
        else
            key:SetColor(1, 1, 1, 1)
        end
        key.grilloReady = ultimateReady
    end
end

local lastPadMode
local function RefreshKeys()
    local size=math.floor((GrilloGamepadHUD.padSize or 32)/(settings.scale or 1)+0.5)
    local gamepad = runtime.GamepadKeys()
    lastPadMode=gamepad
    for actionSlot, label in pairs(keyLabels) do
        local key, mod1, mod2, mod3, mod4 = GetHighestPriorityActionBindingInfoFromName(
            "ACTION_BUTTON_" .. actionSlot, gamepad)
        local codes = {}
        for _, code in ipairs({ mod1 or KEY_INVALID, mod2 or KEY_INVALID,
                mod3 or KEY_INVALID, mod4 or KEY_INVALID, key or KEY_INVALID }) do
            if code ~= KEY_INVALID then codes[#codes + 1] = code end
        end
        if gamepad and #codes == 0 then
            local defaultSkillButtons = {
                [3] = KEY_GAMEPAD_BUTTON_3, -- Xbox X
                [4] = KEY_GAMEPAD_BUTTON_4, -- Xbox Y
                [5] = KEY_GAMEPAD_BUTTON_2, -- Xbox B
                [6] = KEY_GAMEPAD_LEFT_SHOULDER,
                [7] = KEY_GAMEPAD_RIGHT_SHOULDER,
            }
            if defaultSkillButtons[actionSlot] then
                codes = { defaultSkillButtons[actionSlot] }
            end
        end
        -- ESO's native ultimate uses two shoulder-key textures instead of a single action binding.
        if gamepad and actionSlot == (ACTION_BAR_ULTIMATE_SLOT_INDEX or 7) + 1 then
            codes = { KEY_GAMEPAD_LEFT_SHOULDER, KEY_GAMEPAD_RIGHT_SHOULDER }
        end
        if not label.grilloKeys then label.grilloKeys = {} end
        for _, glyph in ipairs(label.grilloKeys) do glyph:SetHidden(true) end
        if gamepad then
            SetHudText(label, "")
            for index, code in ipairs(codes) do
                local glyph = label.grilloKeys[index]
                if not glyph then
                    glyph = wm:CreateControlFromVirtual(nil, label, "ZO_KeyTexture")
                    
                    label.grilloKeys[index] = glyph
                end
                glyph:ClearAnchors()
                glyph:SetAnchor(TOP, label, TOP, (index - (#codes + 1) / 2) * (size+1), 0)
                glyph:SetKeyCode(code)
                glyph:SetDimensions(size,size)
                glyph:SetHidden(false)
            end
        else
            local parts = {}
            for _, code in ipairs(codes) do parts[#parts + 1] = GetKeyName(code) end
            SetHudText(label, table.concat(parts, "+"))
        end
    end
end

GrilloGamepadHUD.RefreshKeys=RefreshKeys
GrilloGamepadHUD.SyncKeys=function(pad)
    if lastPadMode~=pad then RefreshKeys() end
end

local function AddKeyLabel(actionSlot, x, y)
    local label = wm:CreateControl(nil, panel, CT_LABEL)
    SetHudFont(label, 14)
    label.grilloOutline.keyLabel=true
    label:SetColor(1, 1, 1, 1)
    label:SetAnchor(TOP, panel, TOPLEFT, x, y)
    keyLabels[actionSlot] = label
end

local function AnchorPanel()
    panel:ClearAnchors()
    panel:SetAnchor(BOTTOM, GuiRoot, BOTTOM, settings.x+settings.barDX, settings.y+settings.barDY)
end

local function FollowArcs(root, arcX, arcY)
    local _, centerY = GuiRoot:GetCenter()
    panel:ClearAnchors()
    panel:SetAnchor(BOTTOM, root, CENTER,
        arcOrigin.x - arcX + settings.barDX, GuiRoot:GetBottom() - centerY + arcOrigin.y - arcY + settings.barDY)
end

local function RegisterSettings(arcOptions, movement)
    local choices, values = {}, {}
    for index, palette in ipairs(palettes) do
        values[index], choices[index] = palette[1], L(palette[2])
    end
    choices[#choices+1],values[#values+1]=L("Aros del tema"),"theme"
    local skillOptions = {
        {
            type = "dropdown",
            name = L("Colores de los aros"),
            tooltip = L("El color elegido se aplica a la poción y a todas las máximas."),
            choices = choices,
            choicesValues = values,
            getFunc = function() return settings.palette end,
            setFunc = function(value) settings.palette=value runtime.ApplyHudTheme(false) end,
            default = defaultPalette,
        },
    }
    return {
        { type = "submenu", name = L("Posición del HUD"), controls = movement },
        { type = "submenu", name = L("Arcos de recursos"), controls = arcOptions },
    }, skillOptions[1]
end

function GrilloGamepadHUD.Initialize()
    settings = ZO_SavedVars:NewAccountWide("GGCirclesSV", 1, nil,
        skillDefaults)
    if not settings.layout086 then
        settings.x,settings.y=skillDefaults.x,skillDefaults.y
        settings.layout086=true
    end
    settings.scale=skillDefaults.scale
    settings.font = settings.font or hudFonts[1]
    hudFont=runtime.font or settings.font
    local initialRing=palettes[8][3]
    panel = wm:CreateTopLevelWindow(name .. "Panel")
    panel:SetDimensions(410, 122)
    panel:SetScale(settings.scale or 1)
    AnchorPanel()
    quickslot = CreateSlot(panel, 5, 56, true, 8)
    quickslot.quantity = wm:CreateControl(nil, quickslot.frame, CT_LABEL)
    SetHudFont(quickslot.quantity, 14)
    quickslot.quantity:SetAnchor(BOTTOM, quickslot.frame, BOTTOM, 0, -7)
    AddRing(quickslot, 58, unpack(initialRing))
    AddPotionBackground(quickslot)

    companionUltimate = CreateSlot(panel, -62, 56, true, 8)
    AddRing(companionUltimate, 58, unpack(initialRing))
    AddPotionBackground(companionUltimate)
    companionUltimate.frame:SetHidden(true)

    for rowIndex = 1, #categories do
        local row = { control = wm:CreateControl(nil, panel, CT_CONTROL), slots = {} }
        row.control:SetDimensions(302, 47)
        row.slots[6] = CreateSlot(panel, 326, 54, true, 7)
        local ultimateLabel = row.slots[6].label
        ultimateLabel:ClearAnchors()
        ultimateLabel:SetAnchor(CENTER, row.slots[6].icon, CENTER, 0, 1)
        ultimateLabel:SetDimensions(40, 40)
        local ultimate = row.slots[6]
        local small = rowIndex == 2
        ultimate.frame:ClearAnchors()
        ultimate.frame:SetScale(small and 0.53 or 1)
        ultimate.frame:SetDrawTier(small and DT_HIGH or DT_MEDIUM)
        ultimate.frame:SetAnchor(TOPLEFT, panel, TOPLEFT, small and 373 or 340, small and 66 or 32)
        ultimate.icon:ClearAnchors()
        ultimate.icon:SetDimensions(40, 40)
        ultimate.icon:SetAnchor(CENTER, ultimate.frame, CENTER)
        ultimate.icon:SetScale(small and 1 or 1.01)
        if not small then ultimate.readyGlow = CreateUltimateGlow(ultimate) end
        AddRing(row.slots[6], 56, unpack(initialRing))
        rows[rowIndex] = row
    end

    local function recolor(slot,r,g,b)
        slot.arcColor={r,g,b}
        if slot.progressLayer then
            slot.progressLayer:SetColor(r,g,b,1)
            slot.edgeLayer:SetColor(r,g,b,1)
            if not slot.hasDarkRingBackground then slot.baseLayer:SetColor(r*.28,g*.28,b*.28,1) end
        end
    end
    function runtime.ApplyHudTheme(reset)
        local cfg=runtime.skillColors
        local potion=cfg.themePotion
        if reset then settings.palette=potion and "theme" or defaultPalette end
        local color
        if settings.palette=="theme" and potion then
            color={potion.r,potion.g,potion.b}
        else
            for _,v in ipairs(palettes) do
                if v[1]==settings.palette then
                    color=v[3] or classColors[GetUnitClassId("player")] or palettes[2][3]
                    break
                end
            end
        end
        if not color then settings.palette=defaultPalette color=palettes[8][3] end
        recolor(quickslot,unpack(color))
        recolor(companionUltimate,unpack(color))
        for _,row in ipairs(rows) do recolor(row.slots[6],unpack(color)) end
        if runtime.ThemeChannel then runtime.ThemeChannel(cfg.themeCast) end
    end
    runtime.ApplyHudTheme(false)
    AddKeyLabel(8, 367, 91)
    AddKeyLabel(9, 33, 91)
    RefreshKeys()
    local fragment = ZO_SimpleSceneFragment:New(panel)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    local function cancelUsed(_,index)
        if index==(ACTION_BAR_ULTIMATE_SLOT_INDEX or 7)+1 then
            local cat=GetActiveHotbarCategory()
            local s=ultimateStates[cat]
            if s then s.start=nil end
            if s and s.slot then resetCircle(s.slot) end
        end
    end
    EVENT_MANAGER:RegisterForEvent(name.."CircleCast",EVENT_ACTION_SLOT_ABILITY_USED,cancelUsed)
    EVENT_MANAGER:RegisterForEvent(name.."CircleCooldown",EVENT_ACTION_UPDATE_COOLDOWNS,function()
        local s=potionState
        if not s.start then return end
        local left,duration,global=GetSlotCooldownInfo(s.index,HOTBAR_CATEGORY_QUICKSLOT_WHEEL)
        if left and left>0 and duration>0 and not global then
            resetCircle(quickslot)
            s.start=nil
            s.deadline=GetFrameTimeMilliseconds()+left
        end
    end)
    local function requestRings() runtime.Request("rings") end
    panel:SetHandler("OnEffectivelyShown",requestRings)
    EVENT_MANAGER:RegisterForEvent(name,EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED,requestRings)
    runtime.Add("rings",250,function()
        Refresh()
        if next(movingRings) and not animating and not panel:IsHidden() then
            panel:SetHandler("OnUpdate",AnimateRings)
            animating=true
        end
    end,function()
        resetNotices()
        stopRings()
        for slot in pairs(movingRings) do movingRings[slot]=nil slot.ringTarget=nil end
        for _,row in ipairs(rows) do
            local slot=row.slots[6]
            if slot.readyGlowActive then RefreshUltimateGlow(slot,false) end
        end
    end)

    local arcOptions, movement = InitializeResourceArcs(settings, AnchorPanel, FollowArcs)
    return RegisterSettings(arcOptions, movement)
end
