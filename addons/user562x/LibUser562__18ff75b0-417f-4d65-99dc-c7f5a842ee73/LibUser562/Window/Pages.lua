local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local S = P.S
local REFRESH_THROTTLE_MS = P.REFRESH_THROTTLE_MS
local REFRESH_UPDATE_NAME = P.REFRESH_UPDATE_NAME
local SUPPORTED = P.SUPPORTED
local Resolve = P.Resolve
local ResolveText = P.ResolveText
local IsDisabled = P.IsDisabled
local GetValue = P.GetValue
local GetChoices = P.GetChoices
local ChoiceValue = P.ChoiceValue
local FindChoiceIndex = P.FindChoiceIndex
local IsChooseToggle = P.IsChooseToggle
local SliderStep = P.SliderStep

--------------------------------------------------
-- Pages
--------------------------------------------------
function S.CurrentPage()
    return S.stack[#S.stack]
end

local NO_OPTIONS = {}

function S.PageOptions(page)
    if not page then return NO_OPTIONS end
    local options = Resolve(page.option.options)
    if type(options) ~= "table" then return NO_OPTIONS end
    return options
end

function S.PageTitle()
    local title = ""
    for i = 1, #S.stack do
        local name = ResolveText(S.stack[i].option.name)
        if i == 1 then title = name else title = title .. "  >  " .. name end
    end
    return title
end

function S.PageEntries(page)
    if not page then return NO_OPTIONS end
    local entries = S.pageEntries[page.option]
    if entries then return entries end
    entries = {}
    local options = S.PageOptions(page)
    for i = 1, #options do
        local opt = options[i]
        if type(opt) == "table" and SUPPORTED[opt.type] then
            entries[#entries + 1] = { libOption = opt }
        end
    end
    S.pageEntries[page.option] = entries
    return entries
end

local MAX_PAGE_DEPTH = 8

local function CanReset(opt)
    return type(opt) == "table" and opt.default ~= nil and type(opt.setFunc) == "function"
        and opt.type ~= "submenu" and opt.type ~= "button"
end

local function InsideOptions(opt)
    if type(opt) ~= "table" or opt.type ~= "submenu" or type(opt.options) ~= "table" then return nil end
    return opt.options
end

local function AnyInside(options, depth)
    if depth > MAX_PAGE_DEPTH then return false end
    for i = 1, #options do
        local inside = InsideOptions(options[i])
        if inside then
            for j = 1, #inside do
                if CanReset(inside[j]) then return true end
            end
            if AnyInside(inside, depth + 1) then return true end
        end
    end
    return false
end

function S.PageHasDefaults()
    local options = S.PageOptions(S.CurrentPage())
    for i = 1, #options do
        if CanReset(options[i]) then return true end
    end
    return false
end

function S.InsideHasDefaults()
    local page = S.CurrentPage()
    if not page then return false end
    local has = S.pageInside[page.option]
    if has == nil then
        has = AnyInside(S.PageOptions(page), 1)
        S.pageInside[page.option] = has
    end
    return has
end

function S.CanResetPage()
    return S.PageHasDefaults() or S.InsideHasDefaults()
end

function S.SelectedOption()
    if not S.settingsList then return nil end
    local data = S.settingsList:GetSelectedData()
    return data and data.libOption
end

function S.BuildSettings()
    local list = S.settingsList
    if not list then return end
    local page = S.CurrentPage()
    list:Clear()
    local entries = S.PageEntries(page)
    for i = 1, #entries do
        list:AddEntry(entries[i])
    end
    list:Commit()
    local count = list:GetNumItems()
    if page and count > 0 then
        local index = page.index or 1
        if index < 1 then index = 1 end
        if index > count then index = count end
        list:SetSelectedIndexWithoutAnimation(index)
    end
    S.RefreshPageTitle()
end

function S.ResetToCategory(index)
    local category = S.categories[index]
    S.categoryIndex = index
    for i = #S.stack, 1, -1 do S.stack[i] = nil end
    if category then
        local page = S.rootPages[index]
        if not page or page.option ~= category then
            page = { option = category, index = 1 }
            S.rootPages[index] = page
        end
        page.index = 1
        S.stack[1] = page
    end
    S.BuildSettings()
end

function S.PushPage(opt)
    local top = S.CurrentPage()
    if top then top.index = S.settingsList:GetSelectedIndex() end
    S.stack[#S.stack + 1] = { option = opt, index = 1 }
    S.BuildSettings()
    PlaySound(SOUNDS.GAMEPAD_MENU_FORWARD)
    S.RefreshAll()
end

function S.PopPage()
    if #S.stack <= 1 then return end
    S.stack[#S.stack] = nil
    S.BuildSettings()
    PlaySound(SOUNDS.GAMEPAD_MENU_BACK)
    S.RefreshAll()
end

--------------------------------------------------
-- Values
--------------------------------------------------
function S.InvalidateOption(opt)
    local entries = S.PageEntries(S.CurrentPage())
    for i = 1, #entries do
        if entries[i].libOption == opt then
            entries[i].libVersion = nil
        end
    end
end

function S.InvalidateAll()
    S.valueVersion = S.valueVersion + 1
    S.detailsOption = nil
end

function S.RefreshValues()
    S.lastRefreshMs = GetFrameTimeMilliseconds()
    if not S.IsShowing() then return end
    if S.settingsList then S.settingsList:RefreshVisible() end
    S.detailsOption = nil
    S.RefreshDetails()
    S.RefreshKeybinds()
end

local function OnDeferredRefresh()
    EVENT_MANAGER:UnregisterForUpdate(REFRESH_UPDATE_NAME)
    S.refreshPending = false
    S.RefreshValues()
end

function S.RequestRefresh(throttled)
    if not throttled then
        if S.refreshPending then
            EVENT_MANAGER:UnregisterForUpdate(REFRESH_UPDATE_NAME)
            S.refreshPending = false
        end
        S.RefreshValues()
        return
    end
    local elapsed = GetFrameTimeMilliseconds() - S.lastRefreshMs
    if elapsed >= REFRESH_THROTTLE_MS and not S.refreshPending then
        S.RefreshValues()
        return
    end
    if not S.refreshPending then
        S.refreshPending = true
        local delay = REFRESH_THROTTLE_MS - elapsed
        if delay < 1 then delay = 1 end
        EVENT_MANAGER:RegisterForUpdate(REFRESH_UPDATE_NAME, delay, OnDeferredRefresh)
    end
end

function S.SetOption(opt, ...)
    if opt and type(opt.setFunc) == "function" then
        opt.setFunc(...)
    end
    S.InvalidateOption(opt)
    S.RequestRefresh(false)
end

function S.SetColorThrottled(opt, r, g, b)
    if opt and type(opt.setColor) == "function" then
        opt.setColor(r, g, b, 1)
    end
    S.InvalidateOption(opt)
    S.RequestRefresh(true)
end

function S.SetOptionThrottled(opt, ...)
    if opt and type(opt.setFunc) == "function" then
        opt.setFunc(...)
    end
    S.InvalidateOption(opt)
    S.RequestRefresh(true)
end

function S.Adjust(delta, steps)
    local opt = S.SelectedOption()
    if not opt or IsDisabled(opt) then return end
    local kind = opt.type

    if kind == "slider" then
        local current = tonumber(GetValue(opt)) or opt.min or 0
        local value = SliderStep(opt, current, delta * (steps or 1))
        if value ~= current then S.SetOptionThrottled(opt, value) end

    elseif kind == "toggle" then
        if IsChooseToggle(opt) then return end
        local want = delta > 0
        if (GetValue(opt) == true) ~= want then
            S.SetOption(opt, want)
            PlaySound(SOUNDS.HOR_LIST_ITEM_SELECTED)
        end

    elseif kind == "selector" or kind == "stylecolor" then
        local choices = GetChoices(opt)
        local count = #choices
        if count == 0 then return end
        local index = FindChoiceIndex(opt, GetValue(opt)) or 1
        index = ((index - 1 + delta) % count) + 1
        S.SetOption(opt, ChoiceValue(choices[index]))
        PlaySound(SOUNDS.HOR_LIST_ITEM_SELECTED)

    elseif kind == "iconpicker" then
        local count = #GetChoices(opt)
        if count == 0 then return end
        local index = tonumber(GetValue(opt)) or 1
        index = ((index - 1 + delta) % count) + 1
        S.SetOption(opt, index)
        PlaySound(SOUNDS.HOR_LIST_ITEM_SELECTED)
    end
end

local function ResetOptions(options)
    for i = 1, #options do
        local opt = options[i]
        if CanReset(opt) then
            local kind = opt.type
            local d = opt.default
            if kind == "checklist" then
                local copy = {}
                if type(d) == "table" then
                    for j = 1, #d do copy[j] = d[j] end
                end
                pcall(opt.setFunc, copy)
            elseif kind == "colorpicker" then
                if type(d) == "table" then
                    pcall(opt.setFunc, d.r or d[1] or 1, d.g or d[2] or 1, d.b or d[3] or 1, d.a or d[4] or 1)
                end
            elseif kind == "stylecolor" then
                pcall(opt.setFunc, d)
                local c = opt.colorDefault
                if type(c) == "table" and type(opt.setColor) == "function" then
                    pcall(opt.setColor, c.r or c[1] or 1, c.g or c[2] or 1, c.b or c[3] or 1, 1)
                end
            else
                pcall(opt.setFunc, d)
            end
        end
    end
end

local function ResetInside(options, depth)
    if depth > MAX_PAGE_DEPTH then return end
    for i = 1, #options do
        local inside = InsideOptions(options[i])
        if inside then
            ResetOptions(inside)
            ResetInside(inside, depth + 1)
        end
    end
end

function S.ResetPage(everything)
    local options = S.PageOptions(S.CurrentPage())
    ResetOptions(options)
    if everything then ResetInside(options, 1) end
    PlaySound(SOUNDS.DEFAULT_CLICK)
    S.InvalidateAll()
    S.RefreshAll()
end
