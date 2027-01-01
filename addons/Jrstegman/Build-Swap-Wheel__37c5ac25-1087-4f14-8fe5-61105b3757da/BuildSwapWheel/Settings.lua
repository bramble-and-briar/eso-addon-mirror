-- Build Swap Wheel: the page under Settings > Add-Ons.
local BSW = BuildSwapWheel

local CONFIRM_MS = 5000
local NO_FOOD = "None"

function BSW.InitSettings()
    local LHAS = LibHarvensAddonSettings
    if not LHAS then return end
    local panel = LHAS:AddAddon("Build Swap Wheel", { allowDefaults = false, allowRefresh = false })
    local selected = { player = 1, companion = 1 }
    local armed -- { id, untilMs }: a button waiting for its second press

    local function Refresh() panel:UpdateControls() end

    local function SlotLabel(kind, slot)
        local build = BSW.GetBuild(kind, slot)
        return slot .. ": " .. (build and build.name or "(empty)")
    end

    local function SlotItems(kind)
        local items = {}
        for slot = 1, BSW.MAX_BUILDS do
            items[slot] = { name = SlotLabel(kind, slot), data = slot }
        end
        return items
    end

    -- A button that must be pressed twice, for anything that loses a saved build.
    local function AddConfirmButton(id, label, needsConfirm, disable, action, tooltip)
        local function IsArmed()
            return armed and armed.id == id and GetFrameTimeMilliseconds() < armed.untilMs
        end
        panel:AddSetting({
            type = LHAS.ST_BUTTON,
            label = function() return IsArmed() and "Press again to confirm" or label end,
            tooltip = tooltip,
            disable = disable,
            clickHandler = function()
                if needsConfirm() and not IsArmed() then
                    armed = { id = id, untilMs = GetFrameTimeMilliseconds() + CONFIRM_MS }
                else
                    armed = nil
                    action()
                end
                Refresh()
            end,
        })
    end

    local function AddBuildSection(kind, title, hint)
        local function Current() return BSW.GetBuild(kind, selected[kind]) end
        local function IsEmpty() return Current() == nil end
        local function Unavailable() return BSW.GetList(kind, kind == "companion") == nil end

        panel:AddSetting({ type = LHAS.ST_SECTION, label = title })
        panel:AddSetting({ type = LHAS.ST_LABEL, label = hint })
        panel:AddSetting({
            type = LHAS.ST_DROPDOWN,
            label = "Build",
            items = function() return SlotItems(kind) end,
            getFunction = function() return SlotLabel(kind, selected[kind]) end,
            setFunction = function(_, _, item)
                selected[kind] = item.data
                armed = nil
                Refresh()
            end,
            disable = Unavailable,
        })
        AddConfirmButton(kind .. "save", "Save what is equipped now", function() return not IsEmpty() end,
            Unavailable, function() BSW.Save(kind, selected[kind]) end,
            "Saves into the build chosen above. If it already holds a build, press twice to replace it.")
        panel:AddSetting({
            type = LHAS.ST_BUTTON,
            label = "Equip this build",
            disable = IsEmpty,
            clickHandler = function() BSW.Equip(kind, selected[kind]) end,
        })
        panel:AddSetting({
            type = LHAS.ST_EDIT,
            label = "Name",
            maxChars = BSW.MAX_NAME,
            disable = IsEmpty,
            getFunction = function() return Current() and Current().name or "" end,
            setFunction = function(text)
                local build = Current()
                if build and text and text ~= "" and text ~= build.name then
                    build.name = text
                    Refresh()
                end
            end,
        })
        if kind == "player" then
            panel:AddSetting({
                type = LHAS.ST_DROPDOWN,
                label = "Food or drink",
                tooltip = "Eaten when you swap to this build, unless its effect is already running. Lists what is in your backpack.",
                disable = IsEmpty,
                items = function()
                    local items, seen = { { name = NO_FOOD } }, {}
                    local build = Current()
                    if build and build.food then
                        items[2] = { name = build.food.name, data = build.food }
                        seen[build.food.name] = true
                    end
                    for bagSlot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                        local itemType = GetItemType(BAG_BACKPACK, bagSlot)
                        if itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK then
                            local name = zo_strformat("<<t:1>>", GetItemName(BAG_BACKPACK, bagSlot))
                            if not seen[name] then
                                seen[name] = true
                                items[#items + 1] = { name = name, data = {
                                    id = GetItemId(BAG_BACKPACK, bagSlot),
                                    key = BSW.LinkKey(GetItemLink(BAG_BACKPACK, bagSlot)),
                                    name = name,
                                } }
                            end
                        end
                    end
                    return items
                end,
                getFunction = function()
                    local build = Current()
                    return build and build.food and build.food.name or NO_FOOD
                end,
                setFunction = function(_, _, item)
                    local build = Current()
                    if build then build.food = item.data end
                end,
            })
        end
        AddConfirmButton(kind .. "delete", "Delete this build", function() return true end, IsEmpty,
            function() BSW.Delete(kind, selected[kind]) end, "Press twice. Your items are not affected.")
    end

    local function AddToggle(key, label, tooltip)
        panel:AddSetting({
            type = LHAS.ST_CHECKBOX,
            label = label,
            tooltip = tooltip,
            getFunction = function() return BSW.sv[key] end,
            setFunction = function(value) BSW.sv[key] = value end,
        })
    end

    panel:AddSetting({ type = LHAS.ST_LABEL, label = "Version " .. BSW.version })
    AddBuildSection("player", "My builds", "Builds are saved for each character.")
    AddBuildSection("companion", "Companion builds",
        "For the companion that is out now. A swap happens when you talk to them.")

    panel:AddSetting({ type = LHAS.ST_SECTION, label = "Options" })
    AddToggle("openFirst", "Open the wheel on Builds",
        "On: holding the quickslot button shows your builds first. Off: it shows your quickslots first.")
    AddToggle("gear", "Swap gear", "Armor, jewelry, weapons and poisons.")
    AddToggle("skills", "Swap skills", "Both skill bars.")
    AddToggle("lines", "Switch subclass skill lines",
        "Uses the game's free respec when a build has different class skill lines. Stand still for the short cast. Off: skills from lines that are not active are left out.")
    AddToggle("champion", "Swap champion stars", "The slotted stars. Points you have spent are never changed.")
    AddToggle("quickslots", "Swap quickslots", "Potions and anything else on the quickslot wheel.")
    AddToggle("food", "Eat food", "Uses the food chosen for the build.")
end
