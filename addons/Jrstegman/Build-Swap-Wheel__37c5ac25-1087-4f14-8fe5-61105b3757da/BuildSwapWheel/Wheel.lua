-- Build Swap Wheel: adds "Builds" and "Companion Builds" pages to the game's own quickslot wheel.
-- The idea of adding a page to that wheel comes from LibRadialMenu by M0R_Gaming. This is separate
-- code that changes only the one wheel object, so both add-ons can be used together.
local BSW = BuildSwapWheel

local PLAYER_PAGE = { kind = "player", category = HOTBAR_CATEGORY_MAX_VALUE + 217, title = "Builds" }
local COMPANION_PAGE = { kind = "companion", category = HOTBAR_CATEGORY_MAX_VALUE + 218, title = "Companion Builds" }

local function GetPages()
    if BSW.CompanionId() then return { PLAYER_PAGE, COMPANION_PAGE } end
    return { PLAYER_PAGE }
end

local function AddEntries(wheel, page)
    for slot = 1, BSW.MAX_BUILDS do
        local build = BSW.GetBuild(page.kind, slot)
        if build then
            local icon = build.icon or ZO_UTILITY_SLOT_EMPTY_TEXTURE
            wheel.menu:AddEntry(build.name, icon, icon, function() BSW.Equip(page.kind, slot) end,
                { slotNum = slot, name = build.name })
        else
            local text = "Save current build here"
            wheel.menu:AddEntry(text, ZO_UTILITY_SLOT_EMPTY_TEXTURE, ZO_UTILITY_SLOT_EMPTY_TEXTURE,
                function() BSW.Save(page.kind, slot) end, { slotNum = slot, name = "" })
        end
    end
end

-- The game refuses to use a potion, assistant or memento if add-on code was running when that wheel
-- entry was made. So the game's own functions must always build its pages with none of ours on the
-- call stack. We only (1) answer short questions such as "which page is next?", and (2) use
-- SecurePostHook to act after the game's function has finished. Never replace PopulateMenu,
-- ShowMenu or the Cycle functions here.
function BSW.InitWheel()
    ZO_CreateStringId("SI_HOTBARCATEGORY" .. PLAYER_PAGE.category, PLAYER_PAGE.title)
    ZO_CreateStringId("SI_HOTBARCATEGORY" .. COMPANION_PAGE.category, COMPANION_PAGE.title)

    local wheel, base = UTILITY_WHEEL_GAMEPAD, ZO_UtilityWheel_Gamepad
    if not wheel or not base then return end

    -- Runs one of the game's page functions as if the wheel were on the given page.
    local function AskBase(functionName, index)
        local current = wheel.currentHotbarCategoryIndex
        wheel.currentHotbarCategoryIndex = index
        local answer = base[functionName](wheel)
        wheel.currentHotbarCategoryIndex = current
        return answer
    end

    local function LastBaseIndex()
        return AskBase("GetPreviousHotbarCategoryIndex", 1)
    end

    -- Our pages are numbered straight after the game's own.
    local function PageAt(index)
        local last = LastBaseIndex()
        if index <= last then return nil end
        local pages = GetPages()
        return pages[math.min(index - last, #pages)]
    end

    local function Step(step)
        local total = LastBaseIndex() + #GetPages()
        return (math.min(wheel.currentHotbarCategoryIndex, total) - 1 + step) % total + 1
    end

    local function CategoryAt(index)
        local page = PageAt(index)
        return page and page.category or AskBase("GetHotbarCategory", index)
    end

    function wheel:GetNextHotbarCategoryIndex() return Step(1) end
    function wheel:GetPreviousHotbarCategoryIndex() return Step(-1) end
    function wheel:GetNextHotbarCategory() return CategoryAt(Step(1)) end
    function wheel:GetPreviousHotbarCategory() return CategoryAt(Step(-1)) end

    -- The game looks up slots with this answer, so on our pages give it a real wheel. The emote wheel
    -- also shows a name under each entry, which is what we want.
    function wheel:GetHotbarCategory()
        if PageAt(self.currentHotbarCategoryIndex) then return HOTBAR_CATEGORY_EMOTE_WHEEL end
        return AskBase("GetHotbarCategory", self.currentHotbarCategoryIndex)
    end

    SecurePostHook(ZO_UtilityWheel_Shared, "PrepareForInteraction", function(self)
        if self == wheel and BSW.sv.openFirst then
            self.currentHotbarCategoryIndex = LastBaseIndex() + 1
        end
    end)

    SecurePostHook(ZO_UtilityWheel_Shared, "PopulateMenu", function(self)
        local page = self == wheel and PageAt(self.currentHotbarCategoryIndex)
        if not page then return end
        ZO_ClearNumericallyIndexedTable(self.menu.entries)
        AddEntries(self, page)
        self.categoryLabel:SetText(page.title)
    end)
end
