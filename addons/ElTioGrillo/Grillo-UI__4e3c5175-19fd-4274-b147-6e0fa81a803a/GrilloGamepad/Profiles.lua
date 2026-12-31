local runtime=GrilloGamepadRuntime
local L=runtime.L
local profiles,account
local stores={"GrilloGamepadSV","GGCirclesSV","GGResourceArcsSV"}

-- Only copy persistent account settings, never live controls or other profiles.
local function copy(v)
    if type(v)~="table" then return v end
    local result={}
    for key,value in pairs(v) do result[key]=copy(value) end
    return result
end

function runtime.InitProfiles()
    account=GetDisplayName()
    GrilloProfilesSV=GrilloProfilesSV or {}
    profiles=GrilloProfilesSV[account] or {}
    GrilloProfilesSV[account]=profiles
    -- Restore before ESO builds the three settings objects.
    local snapshot=profiles[profiles.pending]
    profiles.pending=nil
    if not snapshot or not snapshot.GrilloGamepadSV then return end
    for _,name in ipairs(stores) do
        local data=snapshot[name]
        if data then
            local root=_G[name] or {}
            _G[name]=root
            root.Default=root.Default or {}
            root.Default[account]=root.Default[account] or {}
            root.Default[account]["$AccountWide"]=copy(data)
        end
    end
end

local function save(index)
    local snapshot={}
    for _,name in ipairs(stores) do
        local root=_G[name]
        local owner=root and root.Default and root.Default[account]
        if owner then snapshot[name]=copy(owner["$AccountWide"]) end
    end
    if not snapshot.GrilloGamepadSV then return end
    profiles[index]=snapshot
end

function runtime.ProfileMenu()
    local choices={}
    for i=1,3 do choices[i]=L("Perfil").." "..i end
    local index=profiles.last or 1
    local function status()
        return choices[index].." · "..(profiles[index] and L("Perfil guardado") or L("Perfil vacío"))
    end
    return {type="submenu",name=L("Perfiles"),controls={
        {type="dropdown",name=L("Perfil"),choices=choices,default=choices[1],
            getFunc=function() return choices[index] end,
            setFunc=function(v)
                for i,label in ipairs(choices) do
                    if label==v then index=i profiles.last=i break end
                end
            end},
        {type="description",text=status},
        {type="description",text=L("Guardar reemplaza el perfil seleccionado. Cargar aplica sus ajustes y recarga la interfaz.")},
        {type="button",name=L("Guardar configuración"),func=function()
            save(index)
            d(status())
        end},
        {type="button",name=L("Cargar y recargar interfaz"),func=function()
            if not profiles[index] then d(status()) return end
            profiles.pending=index
            ReloadUI()
        end},
    }}
end
