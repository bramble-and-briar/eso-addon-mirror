local runtime=GrilloGamepadRuntime
local names={"Rajdhani Bold","Univers 67","Univers 57","Futura Condensed Bold","Trajan Pro"}
local paths={"$(GRILLO_UI_RAJDHANI)","$(BOLD_FONT)","$(MEDIUM_FONT)","$(GAMEPAD_BOLD_FONT)","$(STONE_TABLET_FONT)"}
local faces={}
for i,name in ipairs(names) do faces[name]={path=paths[i]} end
runtime.NumberFonts=names

-- GuiXml declares the outline-enabled face. Lua clients may leave a custom
-- XML token unresolved, so try the package path first and verify the label.
local rajPath="GrilloGamepad/Rajdhani-Bold-OL.slug"
local warned=false
local function apply(label,spec)
    return label:SetFont(spec)
end
local function tryRaj(label,spec)
    local ok,result=pcall(apply,label,spec)
    if not ok or result==false then return false end
    local actual=label.GetFont and label:GetFont()
    if type(actual)=="string" then
        return actual:lower():find("rajdhani",1,true)~=nil
    end
    return true
end
local barFonts={}
function runtime.BarFont(label,size)
    local spec=barFonts[size]
    if spec and tryRaj(label,spec) then return end
    local suffix="|"..size.."|thick-outline-shadow"
    for _,path in ipairs({rajPath,paths[1]}) do
        if tryRaj(label,path..suffix) then barFonts[size]=path..suffix return end
    end
    runtime.NumberFont(label,names[1],size)
end
function runtime.NumberFont(label,name,size)
    local face=faces[name] or faces[names[1]]
    if face~=faces[names[1]] then
        if not face[size] then face[size]=face.path.."|"..size.."|thick-outline" end
        apply(label,face[size])
        return
    end
    local spec=face[size]
    if spec and tryRaj(label,spec) then return end
    local suffix="|"..size.."|thick-outline"
    local direct,token=rajPath..suffix,face.path..suffix
    if spec~=direct and tryRaj(label,direct) then face[size]=direct return end
    if spec~=token and tryRaj(label,token) then face[size]=token return end
    if not warned and d then
        warned=true
        d("Grillo UI - ESO no pudo aplicar Rajdhani Bold. Revisa Rajdhani-Bold-OL.slug y Numbers.xml.")
    end
    apply(label,paths[2]..suffix)
end

-- Retain the existing account profile, fonts, tints, placement and toggles.
function runtime.MigrateNumbers(profile)
    for _,key in ipairs({"numberEffect","onlyArca","beamSeconds","beamSpeed",
        "beamIntensity","beamWidth","beamLength","fxStrength","expansion",
        "readyMs","flashMs","warnBorder","pressWave","stackGlow"}) do
        if profile[key]~=nil then profile[key]=nil end
    end
end
