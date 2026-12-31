local L=GrilloGamepadRuntime.L or function(text) return text end
local runtime=GrilloGamepadRuntime
local names={"Rajdhani Bold","Univers 67","Univers 57","Futura Condensed Bold","Trajan Pro"}
local paths={"$(GRILLO_UI_RAJDHANI)","$(BOLD_FONT)","$(MEDIUM_FONT)","$(GAMEPAD_BOLD_FONT)","$(STONE_TABLET_FONT)"}
local faces={}
for i,name in ipairs(names) do faces[name]={path=paths[i]} end
runtime.NumberFonts=names

-- GuiXml declares the outline-enabled face. Lua clients may leave a custom
-- XML token unresolved, so try the package path first and verify the label.
local rajPath="GrilloGamepad/Rajdhani-Bold-OL.slug"

-- GetFont confirms the descriptor, not the pixels rendered by the console.
-- Keep one ring per numeric label, under the foreground, inheriting alpha and
-- visibility. No extra events, timer data or per-frame polling.
local offsets={{-1,0},{1,0},{0,-1},{0,1},{-.71,-.71},{.71,-.71},{-.71,.71},{.71,.71}}
-- One font and one clipping rectangle for every copy of the cast name.
local function castMetrics(label,state)
    label:SetFont(state.path.."|"..state.size)
    label:SetDimensions(state.castWidth,state.castHeight)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
end
function runtime.CastLabel(label,width,height)
    local state=label.grilloOutline
    state.castWidth,state.castHeight=width,height
    castMetrics(label,state)
end
local function configure(label,state)
    local level=label.GetDrawLevel and label:GetDrawLevel() or 2
    local radius=math.max(1.15,math.min(2.1,state.size*.076))
    local spec=state.path.."|"..state.size
    for i,xy in ipairs(offsets) do
        local stroke=state[i]
        if not stroke then
            stroke=WINDOW_MANAGER:CreateControl(nil,label,CT_LABEL)
            stroke:SetMouseEnabled(false)
            stroke:SetDrawLayer(DL_OVERLAY)
            stroke:SetColor(0,0,0,1)
            state[i]=stroke
        end
        stroke:SetDrawLevel(math.max(0,level-1))
        if state.castWidth then castMetrics(stroke,state) else stroke:SetFont(spec) end
        stroke:ClearAnchors()
        stroke:SetAnchor(CENTER,label,CENTER,xy[1]*radius,xy[2]*radius)
    end
end
function runtime.NumberText(label,value)
    label:SetText(value)
    local state=label.grilloOutline
    if not state then return end
    local text=tostring(value or "")
    if not state.keyLabel and not state.castWidth and not text:find("%d") then text="" end
    if state.text==text then return end
    state.text=text
    if text~="" and not state[1] then configure(label,state) end
    for i=1,#state do
        local stroke=state[i]
        if text~="" then stroke:SetText(text) end
        stroke:SetHidden(text=="")
    end
end
local function apply(label,spec)
    return label:SetFont(spec)
end
local function accepts(label,path,size,style,custom)
    local spec=path.."|"..size..style
    local ok,result=pcall(apply,label,spec)
    if not ok or result==false then return false end
    local actual=label.GetFont and label:GetFont()
    if type(actual)=="string" then
        if actual=="" then return false end
        if custom and not actual:lower():find("rajdhani",1,true) then return false end
        if style~="" and actual:find("|",1,true) and not actual:find(style,1,true) then return false end
    end
    return true
end
local styles={"|thick-outline-shadow","|thick-outline",""}
local warned=false
function runtime.NumberFont(label,name,size)
    local face=faces[runtime.font or name] or faces[names[1]]
    local custom=face==faces[names[1]]
    local choice=face[size]
    if not choice or not accepts(label,choice.path,size,choice.style,custom) then
        choice=nil
        for _,style in ipairs(styles) do
            local path
            if custom and accepts(label,rajPath,size,style,true) then path=rajPath
            elseif accepts(label,face.path,size,style,custom) then path=face.path end
            if path then
                choice={path=path,style=style}
                face[size]=choice
                break
            end
        end
    end
    if not choice then
        if not warned and d then
            d(L("Grillo UI - No se pudo cargar la fuente seleccionada. Se usa la de ESO."))
            warned=true
        end
        choice={path=paths[2],style=styles[1]}
        if not accepts(label,choice.path,size,choice.style,false) then
            apply(label,choice.path.."|"..size)
        end
    end
    local state=label.grilloOutline or {}
    label.grilloOutline=state
    if state.size~=size or state.path~=choice.path then
        state.size,state.path=size,choice.path
        if state[1] then configure(label,state) end
    end
end
function runtime.BarFont(label,size)
    runtime.NumberFont(label,runtime.font,size)
end

-- Retain the existing account profile, fonts, tints, placement and toggles.
function runtime.MigrateNumbers(profile)
    for _,key in ipairs({"numberEffect","onlyArca","beamSeconds","beamSpeed",
        "beamIntensity","beamWidth","beamLength","fxStrength","expansion",
        "readyMs","flashMs","warnBorder","pressWave","stackGlow"}) do
        if profile[key]~=nil then profile[key]=nil end
    end
end
