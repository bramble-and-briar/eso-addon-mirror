-- BetterCharacterOverviewSlashCommandActions.lua: slash commands.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local DebugLog = I.DebugLog
local GetLeftTooltipScrollTip = I.GetLeftTooltipScrollTip
local Lower = I.Lower
local Msg = I.Msg
local Trim = I.Trim
-- @imports end

local function RegisterCommands()
    SLASH_COMMANDS = SLASH_COMMANDS or {}

    SLASH_COMMANDS["/bco"] = function()
        BCO:Open()
    end

    SLASH_COMMANDS["/bcorescan"] = function()
        BCO:ScanCurrentCharacter()
        Msg("Current character rescanned.")
    end

    SLASH_COMMANDS["/bcoclear"] = function()
        BCO.savedVars.characters = {}
        BCO.savedVars.shared = {
            bank = { items = {}, updated = 0 },
            storage = {},
            houses = {},
            guildListings = {},
            currencies = {
                bank = {},
                updated = 0,
            },
        }
        BCO:ReleaseIndex()
        BCO:StartHeldBuild()
        Msg("Saved inventory snapshots cleared.")
    end

    -- Furnishing headers: "Category - Subcategory" (default) or category only.
    SLASH_COMMANDS["/bcosub"] = function()
        local settings = BCO.savedVars.settings
        settings.furnishingSubcategories =
            settings.furnishingSubcategories == false
        BCO:InvalidateFurnishingSections()
        Msg(
            "Furnishing subcategory headers "
                .. (settings.furnishingSubcategories and "on" or "off")
                .. "."
        )

        if BCO.active and BCO.itemList then
            pcall(function() BCO:RefreshItemList(false) end)
        end
    end


    -- Listing events (scan, listed, sold, expired), the memory lines
    -- (index built, Inventory closed, collection) and the tooltip counts
    -- (what each item tooltip was given and counted, the listings saved)
    -- go to a LibConsoleLogger export while this is on. Off by default.
    -- "/bcolog on" and "/bcolog off" set it whatever it was, since chat
    -- output cannot be relied on to show on console; alone it toggles.
    SLASH_COMMANDS["/bcolog"] = function(argument)
        local settings = BCO.savedVars.settings
        local wanted = Lower(argument):match("^%s*(%a+)")

        if wanted == "on" then
            settings.listingLog = true
        elseif wanted == "off" then
            settings.listingLog = false
        else
            settings.listingLog = settings.listingLog ~= true
        end

        DebugLog("", "debug log on (v%s)", BCO.version)
        BCO:LogHeldState("log turned on")
        Msg(
            "Debug log (guild store listings, memory) "
                .. (settings.listingLog and "on" or "off")
                .. "."
        )
    end

    -- Reports the live scroll state of the left item tooltip. Run it while an
    -- item set piece with a long tooltip is highlighted in All Inventories to
    -- diagnose why the right stick will or will not scroll the description.
    SLASH_COMMANDS["/bcoscroll"] = function()
        local tip = GetLeftTooltipScrollTip()

        if not tip then
            Msg("Left tooltip scroll wrapper not built yet.")
            return
        end

        local verticalExtents = 0

        if tip.scroll
            and type(tip.scroll.GetScrollExtents) == "function"
        then
            local ok, _, extents = pcall(
                tip.scroll.GetScrollExtents,
                tip.scroll
            )

            if ok then
                verticalExtents = extents or 0
            end
        end

        local tipHeight =
            type(tip.GetHeight) == "function"
            and tip:GetHeight()
            or -1
        local childHeight =
            tip.scrollChild
            and type(tip.scrollChild.GetHeight) == "function"
            and tip.scrollChild:GetHeight()
            or -1

        Msg(string.format(
            "scroll: hidden=%s input=%s canScroll=%s active=%s vExtents=%.1f tipH=%.1f childH=%.1f renderedKey=%s",
            tostring(type(tip.IsHidden) == "function" and tip:IsHidden()),
            tostring(tip.inputEnabled),
            tostring(tip.canScroll),
            tostring(tip.directionalInputActivated),
            verticalExtents,
            tipHeight,
            childHeight,
            tostring(BCO.renderedItemTooltipKey)
        ))
    end


    SLASH_COMMANDS["/bcostatus"] = function()
        Msg(string.format(
            "v%s | screen: %s | showing: %s | Inventory button: %s | tab doorway: %s | Jump to Search: %s | tooltip counts: %s | errors: %d%s",
            tostring(BCO.version),
            BCO.screen and "created" or (BCO.screenError or "not opened yet"),
            tostring(BCO:IsScreenShowing()),
            tostring(BCO.entryStatus),
            tostring(BCO.doorwayStatus),
            tostring(BCO.jumpToSearchStatus),
            BCO.heldHookInstalled and "on" or "off",
            BCO.errors.count,
            BCO.errors.last and (" | last: " .. BCO.errors.last) or ""
        ))
    end

    -- BCO's row of counts on every item tooltip is its only code that runs
    -- outside its own screen. Off takes it out from the next UI load, which
    -- tells a fault of the tooltips from a fault of the screen.
    SLASH_COMMANDS["/bcotips"] = function(argument)
        local settings = BCO.savedVars.settings
        local word = Lower(Trim(argument or ""))

        if word == "on" then
            settings.tooltipCounts = true
        elseif word == "off" then
            settings.tooltipCounts = false
        else
            settings.tooltipCounts = settings.tooltipCounts == false
        end

        Msg(
            "Tooltip counts "
                .. (settings.tooltipCounts ~= false and "on" or "off")
                .. " from the next UI reload."
        )
    end

    -- The tab doorway: R1 past the Inventory's last tab opens All
    -- Inventories. Off puts the tab bar's own function back at once.
    SLASH_COMMANDS["/bcotab"] = function(argument)
        local settings = BCO.savedVars.settings
        local word = Lower(Trim(argument or ""))

        if word == "on" then
            settings.tabDoorway = true
        elseif word == "off" then
            settings.tabDoorway = false
        else
            settings.tabDoorway = settings.tabDoorway == false
        end

        if settings.tabDoorway then
            BCO:PlaceTabDoorway()
        else
            BCO:RemoveTabDoorway()
        end

        Msg("Tab doorway " .. tostring(BCO.doorwayStatus) .. ".")
    end

    SLASH_COMMANDS["/bcopreviewstatus"] = function()
        local data = BCO:GetSelectedItemData()
        local item = data and data.bcoItem

        Msg(string.format(
            "preview: active=%s item=%s can=%s mounted=%s type registered=%s",
            tostring(BCO:IsFurnishingPreviewActive()),
            tostring(item and item.name),
            tostring(item ~= nil and BCO:CanPreviewFurnishing(item)),
            tostring(type(IsMounted) == "function" and IsMounted()),
            tostring(BCO.previewTypeRegistered)
        ))
    end


    SLASH_COMMANDS["/bcosnapshots"] = function()
        local rows = {}
        local totalCharacters = 0

        for _, character in pairs(
            BCO.savedVars.characters or {}
        ) do
            totalCharacters = totalCharacters + 1
            rows[#rows + 1] = {
                name = character.name
                    or "Unknown Character",
                backpack = #(character.backpack or {}),
                worn = #(character.worn or {}),
                hasCurrencies =
                    type(character.currencies) == "table",
                updated = character.updated or 0,
            }
        end

        table.sort(rows, function(left, right)
            return Lower(left.name) < Lower(right.name)
        end)

        local storageRows = {}

        for storageKey, storage in pairs(
            BCO.savedVars.shared.storage or {}
        ) do
            storageRows[#storageRows + 1] = {
                name = storage.name
                    or "Housing Storage",
                items = #(storage.items or {}),
                updated = storage.updated or 0,
                key = storageKey,
            }
        end

        table.sort(storageRows, function(left, right)
            return Lower(left.name) < Lower(right.name)
        end)

        local houseRows = {}

        for houseKey, house in pairs(
            BCO.savedVars.shared.houses or {}
        ) do
            houseRows[#houseRows + 1] = {
                name = house.name or "House",
                items = #(house.items or {}),
                updated = house.updated or 0,
                key = houseKey,
            }
        end

        table.sort(houseRows, function(left, right)
            return Lower(left.name) < Lower(right.name)
        end)

        local listingRows = {}

        for listingKey, listing in pairs(
            BCO.savedVars.shared.guildListings or {}
        ) do
            listingRows[#listingRows + 1] = {
                name = listing.name or "Guild",
                items = #(listing.items or {}),
                updated = listing.updated or 0,
                key = listingKey,
            }
        end

        table.sort(listingRows, function(left, right)
            return Lower(left.name) < Lower(right.name)
        end)

        Msg(string.format(
            "Saved characters=%d Bank=%d Storage=%d Houses=%d Listings=%d CurrencyBank=%s",
            totalCharacters,
            #(
                BCO.savedVars.shared.bank.items
                or {}
            ),
            #storageRows,
            #houseRows,
            #listingRows,
            tostring(
                BCO.savedVars.shared.currencies
                    ~= nil
            )
        ))

        for index = 1, #rows do
            local row = rows[index]

            Msg(string.format(
                "%s backpack=%d worn=%d currencies=%s updated=%d",
                row.name,
                row.backpack,
                row.worn,
                tostring(row.hasCurrencies),
                row.updated
            ))
        end

        for index = 1, #storageRows do
            local row = storageRows[index]

            Msg(string.format(
                "%s items=%d updated=%d",
                row.name,
                row.items,
                row.updated
            ))
        end

        for index = 1, #houseRows do
            local row = houseRows[index]

            Msg(string.format(
                "%s furnishings=%d updated=%d",
                row.name,
                row.items,
                row.updated
            ))
        end

        for index = 1, #listingRows do
            local row = listingRows[index]

            Msg(string.format(
                "%s listings=%d updated=%d",
                row.name,
                row.items,
                row.updated
            ))
        end
    end

end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.RegisterCommands = RegisterCommands
