-- BetterCharacterOverviewTooltipActions.lua: the location and currency tooltips of the All Inventories screen.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local Count = I.Count
local GetCharacterCurrencyDefinitions = I.GetCharacterCurrencyDefinitions
local Lower = I.Lower
local Trim = I.Trim
-- @imports end

local function ForceTooltipControlVisible(tooltipType)
    local tooltips = GAMEPAD_TOOLTIPS
        and GAMEPAD_TOOLTIPS.tooltips

    local tooltipInfo = tooltips
        and tooltips[tooltipType]

    if not tooltipInfo then
        return
    end

    local control = tooltipInfo.control

    if control and control.SetHidden then
        control:SetHidden(false)
    end

    local container = control and control.container
    if container and container.SetHidden then
        container:SetHidden(false)
    end
end

local function SetLocationTooltipInputEnabled(enabled)
    if GAMEPAD_TOOLTIPS
        and type(GAMEPAD_TOOLTIPS.SetInputEnabled) == "function"
    then
        pcall(
            GAMEPAD_TOOLTIPS.SetInputEnabled,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            enabled
        )
    end
end

-- Returns the ZO_ScrollTooltip_Gamepad wrapper that owns the left tooltip's
-- right-stick scroll handler, or nil if the console UI has not built it yet.
-- For the standard gamepad left tooltip this is container.tip itself (the
-- scroll wrapper), whose inner ZO_Tooltip is container.tip.tooltip.
local function GetLeftTooltipScrollTip()
    local tooltipInfo =
        GAMEPAD_TOOLTIPS
        and GAMEPAD_TOOLTIPS.tooltips
        and GAMEPAD_TOOLTIPS.tooltips[
            GAMEPAD_LEFT_TOOLTIP
        ]

    local control = tooltipInfo and tooltipInfo.control
    local container = control and control.container

    return container and container.tip
end


local function FormatCurrencyAmount(amount)
    amount = tonumber(amount) or 0

    if type(ZO_CommaDelimitNumber) == "function" then
        local ok, formatted = pcall(
            ZO_CommaDelimitNumber,
            amount
        )

        if ok and formatted then
            return tostring(formatted)
        end
    end

    return tostring(amount)
end

local function CurrencyDisplayName(definition)
    local name

    if type(GetCurrencyName) == "function" then
        local ok, value = pcall(
            GetCurrencyName,
            definition.currencyType,
            false,
            true
        )

        if ok and type(value) == "string" then
            name = Trim(value)
        end
    end

    if not name or name == "" then
        name = definition.fallbackName
    end

    return name
end

local function CurrencyIconMarkup(currencyType)
    local icon

    if type(GetCurrencyGamepadIcon) == "function" then
        local ok, value = pcall(
            GetCurrencyGamepadIcon,
            currencyType
        )

        if ok and type(value) == "string" then
            icon = value
        end
    end

    if (not icon or icon == "")
        and type(GetCurrencyKeyboardIcon) == "function"
    then
        local ok, value = pcall(
            GetCurrencyKeyboardIcon,
            currencyType
        )

        if ok and type(value) == "string" then
            icon = value
        end
    end

    if not icon or icon == "" then
        return ""
    end

    if type(zo_iconFormat) == "function" then
        local ok, markup = pcall(
            zo_iconFormat,
            icon,
            30,
            30
        )

        if ok and markup then
            return " " .. tostring(markup)
        end
    end

    return string.format(
        " |t30:30:%s|t",
        icon
    )
end

local function CurrencyHeading(text)
    if ZO_SELECTED_TEXT
        and type(ZO_SELECTED_TEXT.Colorize) == "function"
    then
        return ZO_SELECTED_TEXT:Colorize(text)
    end

    return text
end

function BCO:GetCurrencyTooltipData()
    local characters = {}
    local missingSnapshot = false

    for _, character in pairs(
        self.savedVars.characters or {}
    ) do
        if type(character) == "table" then
            characters[#characters + 1] = {
                name = character.name
                    or "Unknown Character",
                currencies = character.currencies,
            }
        end
    end

    table.sort(characters, function(left, right)
        return Lower(left.name) < Lower(right.name)
    end)

    local bankCurrencies =
        self.savedVars.shared
        and self.savedVars.shared.currencies
        and self.savedVars.shared.currencies.bank
        or {}
    local definitions =
        GetCharacterCurrencyDefinitions()
    local totals = {}

    for definitionIndex = 1, #definitions do
        local key = tostring(
            definitions[definitionIndex].currencyType
        )
        totals[key] =
            tonumber(bankCurrencies[key]) or 0
    end

    for characterIndex = 1, #characters do
        local currencies =
            characters[characterIndex].currencies

        if type(currencies) == "table" then
            for definitionIndex = 1, #definitions do
                local key = tostring(
                    definitions[definitionIndex].currencyType
                )
                totals[key] = (totals[key] or 0)
                    + (tonumber(currencies[key]) or 0)
            end
        else
            missingSnapshot = true
        end
    end

    return {
        characters = characters,
        bankCurrencies = bankCurrencies,
        definitions = definitions,
        totals = totals,
        missingSnapshot = missingSnapshot,
    }
end

local function CurrencyDisplayNameUpper(definition)
    local name = CurrencyDisplayName(definition)

    if type(zo_strupper) == "function" then
        local ok, upperName = pcall(
            zo_strupper,
            name
        )

        if ok and type(upperName) == "string" then
            return upperName
        end
    end

    return string.upper(name)
end

local function CurrencyTooltipTitle()
    if type(GetString) == "function"
        and SI_INVENTORY_CURRENCIES
    then
        local ok, title = pcall(
            GetString,
            SI_INVENTORY_CURRENCIES
        )

        if ok and type(title) == "string"
            and title ~= ""
        then
            return title
        end
    end

    return "Currencies"
end

local function NativeCurrencyValue(
    definition,
    amount,
    isScanned
)
    if isScanned == false then
        return "NOT SCANNED"
            .. CurrencyIconMarkup(
                definition.currencyType
            )
    end

    amount = tonumber(amount) or 0

    local whiteAmountIconFormat =
        ZO_CURRENCY_FORMAT_WHITE_AMOUNT_ICON
        or ZO_CURRENCY_FORMAT_AMOUNT_ICON

    if type(ZO_Currency_FormatGamepad) == "function"
        and whiteAmountIconFormat
    then
        local options = {
            showCap = false,
        }
        local ok, value = pcall(
            ZO_Currency_FormatGamepad,
            definition.currencyType,
            amount,
            whiteAmountIconFormat,
            options
        )

        if ok and type(value) == "string"
            and value ~= ""
        then
            return value
        end
    end

    return FormatCurrencyAmount(amount)
        .. CurrencyIconMarkup(
            definition.currencyType
        )
end

local function IsCurrencyTooltipObject(candidate)
    return candidate
        and type(candidate.GetStyle) == "function"
        and type(candidate.AcquireSection) == "function"
        and type(candidate.AddSection) == "function"
end

local function GetCurrencyTooltipTip()
    local tooltipInfo =
        GAMEPAD_TOOLTIPS
        and GAMEPAD_TOOLTIPS.tooltips
        and GAMEPAD_TOOLTIPS.tooltips[
            GAMEPAD_LEFT_TOOLTIP
        ]

    if not tooltipInfo then
        return nil
    end

    local control = tooltipInfo.control
    local container = control and control.container
    local scrollTip = container and container.tip

    -- On console, container.tip is the scroll-tooltip wrapper.
    -- The actual ZO_Tooltip object that owns GetStyle(),
    -- AcquireSection(), and AddSection() is wrapper.tooltip.
    -- Some UI versions expose that object directly, so check
    -- every known location and return only a usable tooltip.
    local candidate = tooltipInfo.tooltip
    if IsCurrencyTooltipObject(candidate) then
        return candidate
    end

    candidate = control and control.tooltip
    if IsCurrencyTooltipObject(candidate) then
        return candidate
    end

    candidate = container and container.tooltip
    if IsCurrencyTooltipObject(candidate) then
        return candidate
    end

    candidate = scrollTip and scrollTip.tooltip
    if IsCurrencyTooltipObject(candidate) then
        return candidate
    end

    if IsCurrencyTooltipObject(scrollTip) then
        return scrollTip
    end

    return nil
end

local function AddNativeCurrencyLocationSection(
    tip,
    mainSection,
    heading,
    currencies,
    isScanned,
    definitions
)
    -- Use the same nested sections and styles as ESO's native
    -- gamepad currency overview. The dedicated currency pair
    -- style supplies the smaller fonts, off-white labels,
    -- white values, fixed row width, and right alignment.
    local locationSection = mainSection:AcquireSection(
        tip:GetStyle("currencyLocationSection")
    )

    locationSection:AddLine(
        heading,
        tip:GetStyle("currencyLocationTitle")
    )

    local currenciesSection = locationSection:AcquireSection(
        tip:GetStyle("currencyLocationCurrenciesSection")
    )

    for definitionIndex = 1, #definitions do
        local definition = definitions[definitionIndex]
        local key = tostring(
            definition.currencyType
        )
        local pair = currenciesSection:AcquireStatValuePair(
            tip:GetStyle("currencyStatValuePair")
        )

        pair:SetStat(
            CurrencyDisplayNameUpper(definition),
            tip:GetStyle("currencyStatValuePairStat")
        )
        pair:SetValue(
            NativeCurrencyValue(
                definition,
                currencies and currencies[key],
                isScanned
            ),
            tip:GetStyle("currencyStatValuePairValue")
        )
        currenciesSection:AddStatValuePair(pair)
    end

    locationSection:AddSection(currenciesSection)
    mainSection:AddSection(locationSection)
end

function BCO:LayoutNativeCurrencyTooltip()
    local data = self:GetCurrencyTooltipData()
    local definitions = data.definitions
    local tip = GetCurrencyTooltipTip()

    if #definitions == 0
        or not tip
        or type(tip.GetStyle) ~= "function"
        or type(tip.AcquireSection) ~= "function"
        or type(tip.AddSection) ~= "function"
    then
        return false
    end

    local ok = pcall(function()
        local mainSection = tip:AcquireSection(
            tip:GetStyle("currencyMainSection")
        )

        AddNativeCurrencyLocationSection(
            tip,
            mainSection,
            "TOTAL",
            data.totals,
            true,
            definitions
        )
        AddNativeCurrencyLocationSection(
            tip,
            mainSection,
            "BANKED",
            data.bankCurrencies,
            true,
            definitions
        )

        for characterIndex = 1, #data.characters do
            local character =
                data.characters[characterIndex]
            local isScanned =
                type(character.currencies) == "table"

            AddNativeCurrencyLocationSection(
                tip,
                mainSection,
                character.name,
                character.currencies,
                isScanned,
                definitions
            )
        end

        tip:AddSection(mainSection)
    end)

    return ok
end

function BCO:BuildCurrencyTooltipText()
    local lines = {}
    local data = self:GetCurrencyTooltipData()
    local definitions = data.definitions

    local function AppendSection(
        heading,
        currencies,
        isScanned
    )
        if #lines > 0 then
            lines[#lines + 1] = " "
        end

        lines[#lines + 1] =
            CurrencyHeading(heading)

        for definitionIndex = 1, #definitions do
            local definition =
                definitions[definitionIndex]
            local key = tostring(
                definition.currencyType
            )
            local value

            if isScanned == false then
                value = "NOT SCANNED"
            else
                value = FormatCurrencyAmount(
                    currencies and currencies[key]
                )
            end

            lines[#lines + 1] = string.format(
                "%s  %s%s",
                CurrencyDisplayNameUpper(definition),
                value,
                CurrencyIconMarkup(
                    definition.currencyType
                )
            )
        end
    end

    if #definitions == 0 then
        lines[#lines + 1] =
            "Character currency data is unavailable."
        return table.concat(lines, "\n")
    end

    AppendSection("TOTAL", data.totals, true)
    AppendSection(
        "BANKED",
        data.bankCurrencies,
        true
    )

    for characterIndex = 1, #data.characters do
        local character =
            data.characters[characterIndex]
        local isScanned =
            type(character.currencies) == "table"

        AppendSection(
            character.name,
            character.currencies,
            isScanned
        )
    end

    return table.concat(lines, "\n")
end

function BCO:RenderCurrencyTooltip()
    if not GAMEPAD_TOOLTIPS then
        return false
    end

    GAMEPAD_TOOLTIPS:ClearTooltip(
        GAMEPAD_LEFT_TOOLTIP
    )
    GAMEPAD_TOOLTIPS:ClearTooltip(
        GAMEPAD_RIGHT_TOOLTIP
    )

    local title = CurrencyTooltipTitle()

    if GAMEPAD_TOOLTIPS.SetStatusLabelText then
        pcall(
            GAMEPAD_TOOLTIPS.SetStatusLabelText,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            "",
            title
        )
    elseif GAMEPAD_TOOLTIPS.ClearStatusLabel then
        pcall(
            GAMEPAD_TOOLTIPS.ClearStatusLabel,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP
        )
    end

    local rendered = self:LayoutNativeCurrencyTooltip()

    if not rendered then
        GAMEPAD_TOOLTIPS:ClearTooltip(
            GAMEPAD_LEFT_TOOLTIP
        )

        local text = self:BuildCurrencyTooltipText()

        if GAMEPAD_TOOLTIPS.LayoutTitleAndDescriptionTooltip then
            rendered = pcall(
                GAMEPAD_TOOLTIPS.LayoutTitleAndDescriptionTooltip,
                GAMEPAD_TOOLTIPS,
                GAMEPAD_LEFT_TOOLTIP,
                "CURRENCIES",
                text
            )
        elseif GAMEPAD_TOOLTIPS.LayoutTextBlockTooltip then
            rendered = pcall(
                GAMEPAD_TOOLTIPS.LayoutTextBlockTooltip,
                GAMEPAD_TOOLTIPS,
                GAMEPAD_LEFT_TOOLTIP,
                "CURRENCIES\n\n" .. text
            )
        end
    end

    -- Direct native section layout bypasses the manager's normal layout
    -- wrapper, so explicitly restore the standard gamepad tooltip backdrop.
    if type(GAMEPAD_TOOLTIPS.SetBgType) == "function" then
        pcall(
            GAMEPAD_TOOLTIPS.SetBgType,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            GAMEPAD_TOOLTIP_NORMAL_BG or 1
        )
    end

    if type(GAMEPAD_TOOLTIPS.SetAutoShowBg) == "function" then
        pcall(
            GAMEPAD_TOOLTIPS.SetAutoShowBg,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP,
            true
        )
    end

    if type(GAMEPAD_TOOLTIPS.ShowBg) == "function" then
        pcall(
            GAMEPAD_TOOLTIPS.ShowBg,
            GAMEPAD_TOOLTIPS,
            GAMEPAD_LEFT_TOOLTIP
        )
    end

    ForceTooltipControlVisible(
        GAMEPAD_LEFT_TOOLTIP
    )
    SetLocationTooltipInputEnabled(true)

    if GAMEPAD_TOOLTIPS.ResetScrollTooltipToTop then
        GAMEPAD_TOOLTIPS:ResetScrollTooltipToTop(
            GAMEPAD_LEFT_TOOLTIP
        )
    end

    return rendered
end

function BCO:ScheduleCurrencyTooltip(selectedData)
    self.currencyTooltipGeneration =
        self.currencyTooltipGeneration + 1

    local generation =
        self.currencyTooltipGeneration
    local pendingData = selectedData
    local rendered = false
    local delays = { 0, 200 }

    for index = 1, #delays do
        zo_callLater(function()
            if rendered
                or generation ~= BCO.currencyTooltipGeneration
                or not BCO.active
                or not BCO.screen
                or BCO.screen:GetCurrentList()
                    ~= BCO.categoryList
            then
                return
            end

            local currentData =
                BCO.categoryList:GetTargetData()
                or pendingData

            if currentData
                and currentData.bcoKey == "currencies"
            then
                rendered = BCO:RenderCurrencyTooltip() == true
            end
        end, delays[index])
    end
end

function BCO:UpdateCategoryTooltip(selectedData)
    Count("category tooltips")
    self.currencyTooltipGeneration =
        self.currencyTooltipGeneration + 1

    SetLocationTooltipInputEnabled(false)

    if GAMEPAD_TOOLTIPS then
        GAMEPAD_TOOLTIPS:ClearTooltip(
            GAMEPAD_LEFT_TOOLTIP
        )
        GAMEPAD_TOOLTIPS:ClearTooltip(
            GAMEPAD_RIGHT_TOOLTIP
        )
    end

    if selectedData
        and selectedData.bcoKey == "currencies"
    then
        self:ScheduleCurrencyTooltip(
            selectedData
        )
    end
end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.ForceTooltipControlVisible = ForceTooltipControlVisible
I.GetLeftTooltipScrollTip = GetLeftTooltipScrollTip
I.SetLocationTooltipInputEnabled = SetLocationTooltipInputEnabled
