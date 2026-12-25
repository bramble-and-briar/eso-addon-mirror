local function ReadBinding(slot)
    local key, first, second, third, fourth = GetActionBindingInfo(slot.layer, slot.category, slot.action, slot.index)
    local empty = KEY_INVALID or 0
    return {key or empty, first or empty, second or empty, third or empty, fourth or empty}
end

local function SameBinding(left, right)
    for index = 1, 5 do
        if left[index] ~= right[index] then
            return false
        end
    end
    return true
end

local function BindingKind(binding)
    local empty = KEY_INVALID or 0
    local key, first, second, third, fourth = unpack(binding)
    if second ~= empty or third ~= empty or fourth ~= empty then
        return
    end
    if key == KEY_GAMEPAD_DPAD_DOWN and first == empty then
        return "down"
    end
    if (key == KEY_GAMEPAD_LEFT_STICK and first == KEY_GAMEPAD_RIGHT_STICK)
        or (key == KEY_GAMEPAD_RIGHT_STICK and first == KEY_GAMEPAD_LEFT_STICK) then
        return "sticks"
    end
end

local function FindBindings()
    local pet, camera
    local hits = {}
    for layer = 1, GetNumActionLayers() do
        local _, categories = GetActionLayerInfo(layer)
        for category = 1, categories do
            local _, actions = GetActionLayerCategoryInfo(layer, category)
            for action = 1, actions do
                local name, rebindable = GetActionInfo(layer, category, action)
                local actionName = (name or ""):upper()
                local isPet = actionName:find("PET", 1, true) or actionName:find("COMPANION", 1, true)
                local isCamera = actionName:find("CAMERA", 1, true)
                    or actionName:find("FIRST_PERSON", 1, true) or actionName:find("TOGGLE_VIEW", 1, true)
                for index = 1, GetMaxBindingsPerAction() do
                    local slot = {layer = layer, category = category, action = action, index = index}
                    local binding = ReadBinding(slot)
                    local kind = BindingKind(binding)
                    if kind then
                        slot.binding, slot.kind, slot.name, slot.rebindable = binding, kind, name, rebindable
                        hits[#hits + 1] = slot
                        if isPet then
                            if pet then return nil, nil, "multiple possible pet commands" end
                            pet = slot
                        elseif isCamera then
                            if camera then return nil, nil, "multiple possible camera actions" end
                            camera = slot
                        end
                    end
                end
            end
        end
    end
    if not pet or not camera then
        return pet, camera, "ESO did not expose both expected bindings"
    end
    if pet.layer ~= camera.layer or pet.kind == camera.kind then
        return pet, camera, "the two bindings are not a matching gameplay pair"
    end
    for _, slot in ipairs(hits) do
        if slot.layer == pet.layer and slot ~= pet and slot ~= camera then
            return pet, camera, "another action in the same layer shares one of the buttons"
        end
    end
    if not pet.rebindable or not camera.rebindable then
        return pet, camera, "ESO marks one or both actions as fixed"
    end
    return pet, camera
end

local function WriteBinding(apiName, api, slot, ...)
    if type(IsProtectedFunction) == "function" and IsProtectedFunction(apiName) then
        if type(CallSecureProtected) ~= "function" then
            return false
        end
        local ok, result = pcall(CallSecureProtected, apiName, slot.layer, slot.category, slot.action, slot.index, ...)
        return ok and result ~= false
    end
    if type(api) ~= "function" then
        return false
    end
    local ok, result = pcall(api, slot.layer, slot.category, slot.action, slot.index, ...)
    return ok and result ~= false
end

local function ClearBinding(slot)
    local empty = KEY_INVALID or 0
    return ReadBinding(slot)[1] == empty or
        (WriteBinding("UnbindKeyFromAction", UnbindKeyFromAction, slot) and ReadBinding(slot)[1] == empty)
end

local function SetBinding(slot, binding)
    return WriteBinding("BindKeyToAction", BindKeyToAction, slot, unpack(binding))
        and SameBinding(ReadBinding(slot), binding)
end

local function RestoreBindings(first, second)
    if not SameBinding(ReadBinding(first), first.binding) then
        ClearBinding(first)
    end
    if not SameBinding(ReadBinding(second), second.binding) then
        ClearBinding(second)
    end
    if not SameBinding(ReadBinding(first), first.binding) then
        SetBinding(first, first.binding)
    end
    if not SameBinding(ReadBinding(second), second.binding) then
        SetBinding(second, second.binding)
    end
    return SameBinding(ReadBinding(first), first.binding) and SameBinding(ReadBinding(second), second.binding)
end

function CorpseLootEmote_ConfigurePetSwap(input)
    local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
    if arg ~= "" and arg ~= "status" and arg ~= "on" and arg ~= "off" then
        d("Pet swap: use /petswap status, /petswap on, or /petswap off.")
        return
    end
    if type(GetActionBindingInfo) ~= "function" or type(GetNumActionLayers) ~= "function"
        or type(GetActionLayerInfo) ~= "function" or type(GetActionLayerCategoryInfo) ~= "function"
        or type(GetActionInfo) ~= "function" or type(GetMaxBindingsPerAction) ~= "function"
        or not KEY_GAMEPAD_DPAD_DOWN or not KEY_GAMEPAD_LEFT_STICK or not KEY_GAMEPAD_RIGHT_STICK then
        d("Pet swap: ESO did not expose the controller bindings on this client.")
        return
    end

    local pet, camera, problem = FindBindings()
    if problem then
        d("Pet swap: " .. problem .. ".")
        return
    end
    local swapped = pet.kind == "down"
    if arg == "" or arg == "status" or (arg == "on") == swapped then
        d("Pet swap: " .. (swapped and "D-pad Down commands the pet; L3 + R3 switches view."
            or "L3 + R3 commands the pet; D-pad Down switches view."))
        return
    end

    if ClearBinding(pet) and ClearBinding(camera) and SetBinding(pet, camera.binding)
        and SetBinding(camera, pet.binding) and SameBinding(ReadBinding(pet), camera.binding) then
        d("Pet swap: " .. (swapped and "original controls restored." or "D-pad Down commands the pet; L3 + R3 switches view."))
    elseif RestoreBindings(pet, camera) then
        d("Pet swap: ESO rejected the swap; the previous bindings are restored.")
    else
        d("Pet swap: ESO rejected the swap and could not restore both bindings. Check controller controls before continuing.")
    end
end
