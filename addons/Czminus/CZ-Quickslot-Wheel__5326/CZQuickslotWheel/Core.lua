CZQuickslotWheel = {}
local A = CZQuickslotWheel
local WM, EM = WINDOW_MANAGER, EVENT_MANAGER
local NAME, UPDATE = "CZQuickslotWheel", "CZQuickslotWheelVisual"
local DIR = "CZQuickslotWheel/Textures/"
local NATIVE_SELECTED = "EsoUI/Art/HUD/radialMenu_bg.dds"
local NATIVE_UNSELECTED = "EsoUI/Art/HUD/radialMenu_bg_unselected.dds"
A.version = "1.1.0"
A.defaults = { theme = "cinematic", language = "auto", opacity = 95, dim = 8, visualRevision = 0, dynamic = true }
local function themed(folder,en,zh,fxSpeed,fxAlpha,radius)
    local path=DIR..folder.."/"
    return {en=en,zh=zh,ring=path.."Ring.dds",sectorPrefix=path.."Selected",
        dim=DIR.."Dim.dds",radius=radius or 168,fx=fxSpeed and path.."FX.dds",
        fxSpeed=fxSpeed,fxAlpha=fxAlpha}
end
A.themes = {
    classic = {en="ESO Classic (original)",zh="ESO 经典（原版）",native=true},
    cinematic = {en="Cinematic / GTA V inspired",zh="电影轮盘（GTA V 致敬）",
        ring=DIR.."Ring.dds",sectorPrefix=DIR.."Selected",dim=DIR.."Dim.dds",radius=168},
    western=themed("Western","Frontier / RDR2 inspired","西部荒野（荒野大镖客 2 致敬）"),
    neon=themed("Cyber","Neon Grid / Cyberpunk 2077 inspired","霓虹网格（赛博朋克 2077 致敬）",.34,.85,165),
    grimoire=themed("Witcher","Silver Grimoire / Witcher 3 inspired","银色魔典（巫师 3 致敬）"),
    holo=themed("Horizon","Holographic Hunter / Horizon inspired","全息猎人（地平线致敬）",-.17,.85,164.5),
    clockwork=themed("Dwemer","Clockwork Brass / original","锻莫黄铜（原创）",.065,.95),
}
A.themeOrder={"classic","cinematic","western","neon","grimoire","holo","clockwork"}
A.nativeSelected, A.nativeUnselected = NATIVE_SELECTED, NATIVE_UNSELECTED
A.count = 8
A.nativeRadius = 150

function A.tr(en, zh)
    return A.language == "zh" and zh or en
end
function A.theme()
    return A.themes[A.saved.theme] or A.themes.classic
end
local function texturePath(path)
    return (path or ""):gsub("\\", "/"):gsub("^/+", ""):lower()
end
local function isOriginal(c, expected)
    return texturePath(c:GetTextureFileName()) == texturePath(expected)
end
local function makeTexture(parent, layer, level)
    local c = WM:CreateControl(nil, parent, CT_TEXTURE)
    c:SetMouseEnabled(false)
    c:SetDrawTier(DT_LOW)
    c:SetDrawLayer(layer)
    c:SetDrawLevel(level)
    c:SetHidden(true)
    return c
end

-- One texture layer for optional decorative animations; no rotation of
-- the actual slot geometry. Time-based motion is independent of frame rate.
function A.animateFx(g,theme)
    if not g.fx or not theme.fx then return end
    if A.saved.dynamic then
        local t=GetFrameTimeMilliseconds()/1000
        g.fx:SetTextureRotation((t*theme.fxSpeed)%(2*math.pi))
        g.fx:SetAlpha(A.saved.opacity/100*theme.fxAlpha*(.94+.06*math.sin(t*1.15)))
    else
        g.fx:SetTextureRotation(0)
        g.fx:SetAlpha(A.saved.opacity/100*theme.fxAlpha)
    end
end
function A.applyThemeFx(g,parent,size,theme)
    if not theme.fx then if g.fx then g.fx:SetHidden(true) end;return end
    if not g.fx then
        g.fx=makeTexture(parent,DL_BACKGROUND,3)
        g.fx:SetDimensions(size,size)
        g.fx:SetAnchor(CENTER,parent,CENTER)
    end
    if g.fxTheme~=theme then g.fx:SetTexture(theme.fx);g.fxTheme=theme end
    g.fx:SetHidden(false)
    A.animateFx(g,theme)
end

local function createGraphics(parent)
    local g = { sectors = {}, weights = {} }
    g.dim = makeTexture(parent, DL_BACKGROUND, 0)
    g.dim:SetAnchorFill(GuiRoot)
    g.dim:SetInheritScale(false)
    g.ring = makeTexture(parent, DL_BACKGROUND, 1)
    g.ring:SetDimensions(512, 512)
    g.ring:SetAnchor(CENTER, parent, CENTER)
    -- A cosmetic readout for the currently assigned quickslot when the
    -- native menu has not yet selected any entry with directional input.
    g.currentName = WM:CreateControl(nil, parent, CT_LABEL)
    g.currentName:SetMouseEnabled(false)
    g.currentName:SetDrawTier(DT_HIGH)
    g.currentName:SetDrawLayer(DL_TEXT)
    g.currentName:SetFont("ZoFontHeader3")
    g.currentName:SetDimensions(215, 72)
    g.currentName:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    g.currentName:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    g.currentName:SetMaxLineCount(3)
    g.currentName:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    g.currentName:SetAnchor(CENTER, parent, CENTER)
    g.currentName:SetHidden(true)
    for i = 1, A.count do
        local c = makeTexture(parent, DL_BACKGROUND, 2)
        c:SetDimensions(512, 512)
        c:SetAnchor(CENTER, parent, CENTER)
        c:SetAlpha(0)
        g.sectors[i], g.weights[i] = c, 0
    end
    return g
end

local function stopUpdate()
    if A.updating then
        EM:UnregisterForUpdate(UPDATE)
        A.updating = false
    end
end
-- Re-anchor the native visual control itself after native layout. The
-- former SetAnchorOffsets approach was ineffective on the live client.
-- Never alter its entry data, callbacks, directional vectors or input logic.
local function near(a, b) return math.abs(a-b) <= 1.1 end
local function readAnchor(control)
    local valid, point, relative, relativePoint, x, y = control:GetAnchor(0)
    if valid and point == CENTER and relativePoint == CENTER and type(x)=="number" and type(y)=="number" then
        return {point=point,relative=relative,relativePoint=relativePoint,x=x,y=y}
    end
end
local function setPosition(control, relative, x, y)
    control:ClearAnchors()
    control:SetAnchor(CENTER, relative, CENTER, x, y)
end
function A.restoreAnchors(state)
    if not state.entryAnchors then return end
    for control, prior in pairs(state.entryAnchors) do
        local a = readAnchor(control)
        if a and near(a.x,prior.tx) and near(a.y,prior.ty)
            and (not prior.token or control.entry==prior.token) then
            setPosition(control,prior.relative,prior.x,prior.y)
        end
    end
    state.entryAnchors=nil
end
function A.moveVisualSlot(state, control, parent, dx, dy, token)
    local radius = A.theme().radius or A.nativeRadius
    if radius == A.nativeRadius then return false end
    local a=readAnchor(control)
    if not a then
        -- A few clients can report an unresolvable anchor while still
        -- having a visible native entry. Use its real center as a fallback
        -- only if it sits on the expected native radial line.
        if control:IsControlHidden() then return false end
        local x,y=control:GetCenter()
        local px,py=parent:GetCenter()
        local ox,oy=x-px,y-py
        local rr=math.sqrt(ox*ox+oy*oy)
        if rr<100 or rr>200 or (ox*dx+oy*dy)/rr<.97 then return false end
        a={relative=nil,x=A.nativeRadius*dx,y=A.nativeRadius*dy}
    end
    local tx,ty=radius*dx,radius*dy
    state.entryAnchors=state.entryAnchors or {}
    local prior=state.entryAnchors[control]
    if near(a.x,tx) and near(a.y,ty) then
        return true
    end
    -- Layout can run at native opening scale .975 or a different UI scale.
    -- Accept its radial anchor over a sensible range, not a hard-coded
    -- coordinate equality. Preserve clearly unrelated custom anchors.
    local r=math.sqrt(a.x*a.x+a.y*a.y)
    if r < 100 or r > 200 or (a.x*dx+a.y*dy)/r < .97 then
        if prior then state.entryAnchors[control]=nil end
        return false
    end
    if prior and not (near(a.x,prior.x) and near(a.y,prior.y)) then
        if prior.token==token and math.abs(r-A.nativeRadius)>5.5 then
            state.entryAnchors[control]=nil
            return false
        end
    end
    state.entryAnchors[control]={relative=a.relative,x=a.x,y=a.y,tx=tx,ty=ty,token=token}
    setPosition(control,parent,tx,ty)
    local b=readAnchor(control)
    return b and near(b.x,tx) and near(b.y,ty) or false
end
function A.measureSlot(state, control, parent)
    local x,y=control:GetCenter()
    local px,py=parent:GetCenter()
    state.lastMeasured=math.floor(math.sqrt((x-px)^2+(y-py)^2)+.5)
end
local function alignEntries(entries)
    local n=0
    for i,entry in ipairs(entries) do
        local c=entry.control
        if not c and A.menu.entryPool then
            for _,candidate in pairs(A.menu.entryPool:GetActiveObjects()) do
                if candidate.entry==entry then c=candidate;break end
            end
        end
        if c then
            local angle=i*math.pi/4
            local x,y=c.centerX or math.sin(angle),c.centerY or math.cos(angle)
            if A.moveVisualSlot(A,c,A.menu.control,x,y,entry) then n=n+1 end
            if i==4 then A.measureSlot(A,c,A.menu.control) end
        end
    end
    A.lastAligned=n
end

local function restore()
    stopUpdate()
    A.restoreAnchors(A)
    if A.graphics then
        local g = A.graphics
        g.dim:SetHidden(true)
        g.ring:SetHidden(true)
        if g.fx then g.fx:SetHidden(true) end
        g.currentName:SetHidden(true)
        g.currentNameText = nil
        for i = 1, A.count do
            g.sectors[i]:SetHidden(true)
            g.weights[i] = 0
        end
    end
    if A.originalAlpha then
        -- Only restore a value still owned by this skin; preserve another
        -- addon changing either alpha to a different value during the session.
        for control, alpha in pairs(A.originalAlpha) do
            if control:GetAlpha() == 0 then control:SetAlpha(alpha) end
        end
        A.originalAlpha = nil
    end
    A.active, A.lastTime, A.appliedTheme = false, nil, nil
end
A.restore = restore

local function canSkin()
    return A.menu and not A.menu.control:IsControlHidden()
        and not IsInGamepadPreferredMode() and not A.theme().native and not A.blockedThisOpen
end
local function nativeMatches()
    return isOriginal(A.menu.selectedBackground, NATIVE_SELECTED)
        and isOriginal(A.menu.unselectedBackground, NATIVE_UNSELECTED)
end
local function applyTheme()
    local g, theme = A.graphics, A.theme()
    if A.appliedTheme ~= theme then
        A.restoreAnchors(A)
        g.dim:SetTexture(theme.dim)
        g.ring:SetTexture(theme.ring)
        for i = 1, A.count do g.sectors[i]:SetTexture(theme.sectorPrefix .. i .. ".dds") end
        A.appliedTheme = theme
    end
    g.dim:SetAlpha(A.saved.dim / 100)
    g.dim:SetHidden(A.saved.dim == 0)
    g.ring:SetAlpha(A.saved.opacity / 100)
    g.ring:SetHidden(false)
    A.applyThemeFx(g,A.menu.control,512,theme)
end
local function selectedIndex(entries, selected)
    if not selected then return 0 end
    for i = 1, #entries do
        if entries[i] == selected then return i end
    end
    return 0
end

local function visualSelection(entries, selected)
    local idx = selectedIndex(entries, selected)
    local fallbackName
    if idx == 0 and A.wheel:GetHotbarCategory() == HOTBAR_CATEGORY_QUICKSLOT_WHEEL then
        -- Only mirror the already-active quickslot visually; never select it.
        local current = GetCurrentQuickslot()
        for i, entry in ipairs(entries) do
            if entry.data and entry.data.slotNum == current then
                idx = i
                if A.menu.actionLabel:IsControlHidden() or A.menu.actionLabel:GetText() == "" then
                    local name = entry.name
                    if type(name) == "table" then name = name[1] end
                    if type(name) == "string" and name ~= "" then fallbackName = name end
                end
                break
            end
        end
    end
    return idx, fallbackName
end

function A.tick()
    if not canSkin() then restore(); return end
    local entries = A.menu:GetEntries()
    if #entries ~= A.count then
        -- Clear() empties the entry list before the native 100 ms closing
        -- animation finishes. Keep the already-drawn skin until OnHide.
        if #entries == 0 and A.active then return end
        restore()
        A.reason = "unsupported entry count"
        return
    end
    local sb, ub = A.menu.selectedBackground, A.menu.unselectedBackground
    if not nativeMatches() or (A.active and (sb:GetAlpha() ~= 0 or ub:GetAlpha() ~= 0)) then
        A.reason = "another wheel skin changed the native backgrounds"
        A.blockedThisOpen = true
        restore()
        return
    end
    if not A.active then
        if not A.graphics then A.graphics = createGraphics(A.menu.control) end
        A.originalAlpha = {[sb] = sb:GetAlpha(), [ub] = ub:GetAlpha()}
        sb:SetAlpha(0); ub:SetAlpha(0)
        A.active = true
        A.reason = "active"
        applyTheme()
    end
    alignEntries(entries)
    local now = GetFrameTimeMilliseconds()
    local dt = A.lastTime and math.max(0, math.min(80, now - A.lastTime)) or 16
    A.lastTime = now
    local idx, fallbackName = visualSelection(entries, A.menu.selectedEntry)
    local g, opacity = A.graphics, A.saved.opacity / 100
    if fallbackName ~= g.currentNameText then
        g.currentNameText = fallbackName
        if fallbackName then g.currentName:SetText(fallbackName) end
        g.currentName:SetHidden(fallbackName == nil)
    end
    -- Cross-fade the fixed sector overlays in ~80 ms using elapsed time.
    -- No mouse interception, native entry callbacks or slot operations.
    local speed = dt / 80
    for i = 1, A.count do
        local target = i == idx and 1 or 0
        local old = g.weights[i]
        local value
        if target > old then value = math.min(target, old + speed)
        else value = math.max(target, old - speed) end
        if value ~= old or A.opacityChanged then
            g.sectors[i]:SetAlpha(value * opacity)
            g.sectors[i]:SetHidden(value == 0)
            g.weights[i] = value
        end
    end
    A.opacityChanged = false
    A.animateFx(g,A.theme())
end

local function refreshLive()
    if not canSkin() then restore(); return end
    A.tick()
    if A.active and not A.updating then
        A.updating = true
        EM:RegisterForUpdate(UPDATE, 16, A.tick)
    end
end
function A.refresh()
    if A.active then
        if A.theme().native then restore()
        else applyTheme(); A.opacityChanged = true end
    end
    refreshLive()
    if A.refreshAssign then A.refreshAssign() end
    if A.refreshPreview then A.refreshPreview() end
end

local function attach()
    if A.menu then return end
    -- Attach to the native in-game keyboard utility wheel.
    -- These instance fields are verified against the current public UI source.
    local wheel = UTILITY_WHEEL_KEYBOARD
    local menu = wheel and wheel.menu
    if not menu or type(menu.GetEntries) ~= "function" or type(wheel.GetHotbarCategory) ~= "function" or not menu.control or not menu.actionLabel or not menu.selectedBackground or not menu.unselectedBackground then
        A.reason = "native keyboard wheel unavailable"
        return
    end
    A.menu, A.wheel = menu, wheel
    A.reason = "ready"
    ZO_PostHookHandler(menu.control, "OnEffectivelyShown", function()
        A.blockedThisOpen = false
        refreshLive()
    end)
    ZO_PostHookHandler(menu.control, "OnEffectivelyHidden", function()
        restore()
        A.blockedThisOpen = false
        A.reason = "ready"
    end)
    refreshLive()
end

local function loaded(_, addon)
    if addon ~= NAME then return end
    EM:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    A.saved = ZO_SavedVars:NewAccountWide("CZQuickslotWheel_Saved", 1, nil, A.defaults, GetWorldName())
    -- Only migrate the previous untouched-looking default. Preserve all
    -- other dim levels, style choice and language on update.
    if A.saved.visualRevision == 0 then
        if A.saved.dim == 22 then A.saved.dim = A.defaults.dim end
        A.saved.visualRevision = 1
    end
    if not A.themes[A.saved.theme] then A.saved.theme = A.defaults.theme end
    if A.saved.language ~= "auto" and A.saved.language ~= "en" and A.saved.language ~= "zh" then A.saved.language = "auto" end
    A.saved.opacity = math.max(60, math.min(100, tonumber(A.saved.opacity) or A.defaults.opacity))
    A.saved.dim = math.max(0, math.min(50, tonumber(A.saved.dim) or A.defaults.dim))
    local lang = A.saved.language
    if lang == "auto" then lang = GetCVar("language.2"):lower() end
    A.language = lang:sub(1, 2) == "zh" and "zh" or "en"
    A.initSettings()
    attach()
    A.initAssign()
    EM:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, function()
        attach()
        A.initAssign()
        if A.menu then EM:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED) end
    end)
    SLASH_COMMANDS["/czwheel"] = function(arg)
        arg = arg:lower():match("^%s*(.-)%s*$")
        if A.themes[arg] then
            A.saved.theme = arg; A.refresh()
            d("CZ Quickslot Wheel: " .. A.tr(A.theme().en, A.theme().zh))
        elseif arg == "status" then
            d("CZ Quickslot Wheel " .. A.version .. ": theme=" .. A.saved.theme ..
                " attached=" .. tostring(A.menu ~= nil) .. " active=" .. tostring(A.active == true) ..
                " status=" .. A.reason .. " HUD slots=" .. tostring(A.lastAligned or 0) .. "/8 r="..tostring(A.lastMeasured or "-"))
            A.assignStatus()
        else
            A.openSettings()
        end
    end
end
EM:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, loaded)
