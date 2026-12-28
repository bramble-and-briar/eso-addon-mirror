-- Saved looks. The live settings are edited directly; a look is a full copy of them.
local PGU = PixelGroupUlt
PGU.LOOKS = 4

local function Copy(v)
    if type(v) ~= "table" then return v end
    local r = {}
    for k, x in pairs(v) do r[k] = Copy(x) end
    return r
end

-- Goes through the default keys so values that were never changed are included too.
local function Snapshot(from)
    local look = {}
    for k, default in pairs(PGU.defaults) do
        if k == "c" then
            look.c = {}
            for name in pairs(default) do look.c[name] = Copy(from.c[name]) end
        else
            look[k] = from[k]
        end
    end
    look.theme = from.theme
    return look
end

function PGU.UseLook(n)
    local sv = PGU.sv
    if n == sv.look then return end
    sv.looks[sv.look] = Snapshot(sv)
    local saved = sv.looks[n]
    sv.look = n
    if saved then       -- an unused look starts as a copy of the current one
        for k, default in pairs(PGU.defaults) do
            if k == "c" then
                for name, color in pairs(default) do sv.c[name] = Copy(saved.c[name] or color) end
            else
                local v = saved[k]
                if v == nil then v = default end
                sv[k] = v
            end
        end
        sv.theme = saved.theme
    end
    PGU.Layout()
end

function PGU.AutoLook()
    local sv = PGU.sv
    if not sv.autoLook then return end
    local pvp = IsPlayerInAvAWorld() or IsActiveWorldBattleground()
    local want = pvp and sv.pvpLook or sv.pveLook
    if want ~= sv.look then PGU.UseLook(want) end
end

function PGU.ResetLook()
    local sv = PGU.sv
    for k, default in pairs(PGU.defaults) do
        if k == "c" then
            for name, color in pairs(default) do sv.c[name] = Copy(color) end
        else
            sv[k] = default
        end
    end
    sv.theme = nil
end
