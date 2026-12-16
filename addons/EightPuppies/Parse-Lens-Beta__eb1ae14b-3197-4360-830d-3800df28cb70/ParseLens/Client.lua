-- Scene and keybind conventions from the ESO interface
-- https://github.com/esoui/esoui/blob/f819c808d57e237707c76e7b52518e2589c9e191/esoui/ingame/scenes/ingamefragmentgroups.lua
-- https://github.com/esoui/esoui/blob/f819c808d57e237707c76e7b52518e2589c9e191/esoui/libraries/zo_keybindstrip/zo_keybindstrip.lua
local P,W,E=ParseLens,WINDOW_MANAGER,EVENT_MANAGER
local OWNER = "eigh1 puppies"
-- Expose only an inert key binding until the signed in account matches.
ParseLens = {open=function() end}
ZO_CreateStringId("SI_BINDING_NAME_PARSELENS_TOGGLE","Toggle fight report")
local root,hud,meter,installed
local pools={box={},label={},icon={}}
local counts,colors={},{}
local alignments={left=TEXT_ALIGN_LEFT,right=TEXT_ALIGN_RIGHT,center=TEXT_ALIGN_CENTER}
P.icons=true
local function tint(c,hex)
    local v=colors[hex]
    if not v then
        v={tonumber(hex:sub(1,2),16)/255,tonumber(hex:sub(3,4),16)/255,tonumber(hex:sub(5,6),16)/255}
        colors[hex]=v
    end
    c:SetColor(v[1],v[2],v[3],1)
end
local function wheel(_,delta)
    P.move(delta>0 and -1 or 1)
end
function P.begin()
    counts={box=0,label=0,icon=0}
    local w,h=GuiRoot:GetDimensions()
    root:SetScale(math.min(w/1570,h/960))
end
function P.paint(kind,x,y,w,h,color,value,size,align,click)
    local pool=pools[kind]
    local i=counts[kind]+1
    counts[kind]=i
    local c=pool[i]
    if not c then
        c=W:CreateControl(nil,root,kind=="label" and CT_LABEL or CT_TEXTURE)
        pool[i]=c
        c:SetDrawLayer(kind=="box" and DL_BACKGROUND or DL_CONTROLS)
        if kind=="label" then
            c:SetVerticalAlignment(TEXT_ALIGN_CENTER)
            c:SetMaxLineCount(1)
            c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        c:SetHandler("OnMouseWheel",wheel)
        c:SetHandler("OnMouseUp",function(self,button,inside)
            if inside and button==MOUSE_BUTTON_INDEX_LEFT and self.plClick then self.plClick() end
        end)
    end
    c:SetHidden(false)
    c:ClearAnchors()
    c:SetAnchor(TOPLEFT,root,TOPLEFT,x,y)
    c:SetDimensions(w,h)
    c:SetDrawLevel(i)
    c.plClick=click
    c:SetMouseEnabled(click~=nil)
    if kind=="label" then
        c:SetFont("ZoFontGamepad"..size)
        c:SetHorizontalAlignment(alignments[align])
        c:SetText(value)
        tint(c,color)
    elseif kind=="icon" then
        c:SetTexture(GetAbilityIcon(value))
    else tint(c,color) end
end
function P.done()
    for kind,pool in pairs(pools) do
        for i=counts[kind]+1,#pool do pool[i]:SetHidden(true) end
    end
end
function P.live(f)
    local show=f and f.out.hits>0 and ParseLensSettings.meter
    meter:SetHidden(not show)
    if show then
        local secs=P.span(f.out.first,f.out.last)
        meter:SetText(string.format("|cFFBB64%s DPS|r    %.1fs",P.num(f.out.sum/secs),secs))
    end
end
function P.meterText()
    return ParseLensSettings.meter and "Live meter    On" or "Live meter    Off"
end
function P.toggleMeter()
    ParseLensSettings.meter=not ParseLensSettings.meter
    P.live(P.active)
    if P.visible then P.draw() end
end
function P.close()
    SCENE_MANAGER:ShowBaseScene()
end
local input={}
function input:UpdateDirectionalInput()
    local move=self.vertical:CheckMovement()
    if move==MOVEMENT_CONTROLLER_MOVE_NEXT then P.move(1)
    elseif move==MOVEMENT_CONTROLLER_MOVE_PREVIOUS then P.move(-1) end
end
local keys={alignment=KEYBIND_STRIP_ALIGN_LEFT}
local function bind(key,fn)
    table.insert(keys,{keybind="UI_SHORTCUT_"..key,ethereal=true,callback=fn})
end
bind("LEFT_SHOULDER",function() P.tab(P.view.tab-1) end)
bind("RIGHT_SHOULDER",function() P.tab(P.view.tab+1) end)
bind("LEFT_TRIGGER",function() P.fight(1) end)
bind("RIGHT_TRIGGER",function() P.fight(-1) end)
bind("PRIMARY",function() P.choose(P.view.row) end)
bind("SECONDARY",P.clear)
bind("TERTIARY",P.toggleMeter)
bind("NEGATIVE",P.close)

local function makeScene(name,pad)
    local scene=ZO_Scene:New(name,SCENE_MANAGER)
    scene:AddFragmentGroup(pad and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW or FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW_NO_KEYBIND_STRIP)
    scene:AddFragment(ZO_SimpleSceneFragment:New(root))
    scene:RegisterCallback("StateChange",function(_,state)
        if state==SCENE_SHOWING then
            P.pad,P.visible=pad,true
            P.view.index,P.view.target=1,nil
            P.tab(1)
        elseif state==SCENE_SHOWN and pad then
            input.vertical=ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL)
            DIRECTIONAL_INPUT:Activate(input,root)
            KEYBIND_STRIP:AddKeybindButtonGroup(keys)
        elseif state==SCENE_HIDING then
            P.visible=false
            if pad and input.vertical then
                DIRECTIONAL_INPUT:Deactivate(input)
                KEYBIND_STRIP:RemoveKeybindButtonGroup(keys)
                input.vertical=nil
            end
        end
    end)
end
function P.open()
    if P.visible then P.close() return end
    SCENE_MANAGER:Show((IsInGamepadPreferredMode() or not IsKeyboardUISupported()) and "parseLensPad" or "parseLensMouse")
end
function P.menu()
    if installed or not ZO_MENU_ENTRIES or not ZO_MENU_MAIN_ENTRIES or not ZO_GamepadEntryData then return end
    local menu=ZO_MENU_ENTRIES
    for _,item in ipairs(menu) do
        if item.id==ZO_MENU_MAIN_ENTRIES.JOURNAL and item.subMenu then menu=item.subMenu break end
    end
    local data={name="Parse Lens",icon="EsoUI/Art/TreeIcons/Gamepad/gp_tutorial_idexIcon_combat.dds",scene="parseLensPad"}
    local entry=ZO_GamepadEntryData:New(data.name,data.icon)
    entry:SetIconTintOnSelection(true)
    entry:SetIconDisabledTintOnSelection(true)
    entry.data,entry.id=data,873164
    table.insert(menu,entry)
    installed=true
    if MAIN_MENU_GAMEPAD then
        MAIN_MENU_GAMEPAD:RefreshLists()
        MAIN_MENU_GAMEPAD:UpdateEntryEnabledStates()
    end
end
local function initialize()
    ParseLens=P
    ParseLensSettings=ParseLensSettings or {meter=true}
    root=W:CreateTopLevelWindow("ParseLensReport")
    root:SetHidden(true)
    root:SetDimensions(1500,880)
    root:SetAnchor(CENTER,GuiRoot,CENTER,0,0)
    root:SetDrawTier(DT_HIGH)
    root:SetMouseEnabled(true)
    root:SetHandler("OnMouseWheel",wheel)
    makeScene("parseLensPad",true)
    if IsKeyboardUISupported() then makeScene("parseLensMouse",false) end
    hud=W:CreateTopLevelWindow("ParseLensHUD")
    hud:SetHidden(true)
    hud:SetDimensions(340,48)
    hud:SetAnchor(RIGHT,GuiRoot,RIGHT,-45,75)
    meter=W:CreateControl(nil,hud,CT_LABEL)
    meter:SetHidden(true)
    meter:SetAnchor(RIGHT,hud,RIGHT,0,0)
    meter:SetFont("ZoFontGamepad25")
    local frag=ZO_SimpleSceneFragment:New(hud)
    HUD_SCENE:AddFragment(frag)
    HUD_UI_SCENE:AddFragment(frag)
    if SLASH_COMMANDS then
        SLASH_COMMANDS["/plens"]=function(arg)
            if arg=="meter" then P.toggleMeter() else P.open() end
        end
    end
    P.listen()
end
local function loaded(event,name)
    if event==EVENT_ADD_ON_LOADED and name~=P.name then return end
    E:UnregisterForEvent(P.name,event)
    local account=GetDisplayName and GetDisplayName()
    if type(account)~="string" or account=="" then
        if event==EVENT_ADD_ON_LOADED then
            E:RegisterForEvent(P.name,EVENT_PLAYER_ACTIVATED,loaded)
        end
        return
    end
    if account:lower():gsub("^@", "")~=OWNER then return end
    initialize()
    if event==EVENT_PLAYER_ACTIVATED then
        P.menu()
        P.resumeCombat()
    end
end
E:RegisterForEvent(P.name,EVENT_ADD_ON_LOADED,loaded)


