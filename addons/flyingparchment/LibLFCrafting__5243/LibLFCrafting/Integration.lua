-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local lib, ui = LibLFCrafting, LibLFCrafting.UI
local dialogName = "LIB_LF_CRAFTING_INTEGRATION_ERROR"
local registered = false

-- Collect numeric manifest revisions only when someone needs a report.
local function Report(failure)
    local manager = GetAddOnManager()
    local lines = { "ESO API " .. GetAPIVersion() }

    for i = 1, manager:GetNumAddOns() do
        local name = manager:GetAddOnInfo(i)

        if name == failure.owner or name == "LibLFCrafting" or name == failure.id then
            lines[#lines + 1] = name .. " (AddOnVersion " .. manager:GetAddOnVersion(i) .. ")"
        end
    end

    lines[#lines + 1] = failure.operation
    lines[#lines + 1] = failure.detail

    return table.concat(lines, "\n")
end

-- Use the same scrollable, selectable edit control as ESO's Lua error window.
-- Esc only dismisses the dialog. Ignoring an integration takes a mouse click.
local function RegisterDialog()
    local wm = WINDOW_MANAGER
    local dialog = wm:CreateControlFromVirtual("LibLFCraftingIntegrationError", GuiRoot, "ZO_CustomDialogBase")
    local title = dialog:GetNamedChild("Title")
    title:SetWidth(740)

    local message = wm:CreateControl(nil, dialog, CT_LABEL)
    message:SetFont("ZoFontGame")
    message:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 26)
    message:SetAnchor(TOPRIGHT, title, BOTTOMRIGHT, 0, 26)

    local box = wm:CreateControlFromVirtual("$(parent)Report", dialog, "ZO_MultiLineEditBackdrop_Keyboard")
    box:SetAnchor(TOPLEFT, message, BOTTOMLEFT, 0, 10)
    box:SetAnchor(TOPRIGHT, message, BOTTOMRIGHT, 0, 10)
    box:SetHeight(190)

    local edit = wm:CreateControlFromVirtual("$(parent)Edit", box, "ZO_ErrorFrameTextEdit_Keyboard_Template")
    edit:SetSelectAllOnFocus(true)

    -- ZO_CustomDialogButton scans every sibling during initialization.
    -- GetChild can return nil there on PTS. Place the standard buttons
    -- directly in the footer reserved by ZO_CustomDialogBase.
    local dismiss = wm:CreateControlFromVirtual("$(parent)Keep", dialog, "ZO_DialogButton")
    local disable = wm:CreateControlFromVirtual("$(parent)Disable", dialog, "ZO_DialogButton")
    dismiss:SetExcludeFromResizeToFitExtents(true)
    disable:SetExcludeFromResizeToFitExtents(true)
    dismiss:SetAnchor(BOTTOMRIGHT, dialog, BOTTOMRIGHT, -25, -15)
    disable:SetAnchor(TOPRIGHT, dismiss, TOPLEFT, -20, 0)

    ZO_Dialogs_RegisterCustomDialog(dialogName, {
        customControl = dialog, canQueue = true,
        title = { text = function(control) return control.data.addon .. " integration error" end },
        setup = function(_, failure)
            message:SetText(failure.message .. "\n\nClick the error report below and press Ctrl+A, then Ctrl+C to copy it. "
                .. "Please paste it into a bug report on " .. failure.addon .. "’s ESOUI page.")
            edit:SetText(Report(failure))
            edit:SetCursorPosition(0)
            edit:SetTopLineIndex(1)
        end,
        buttons = {
            { control = dismiss, text = "Dismiss", keybind = "DIALOG_NEGATIVE" },
            {
                control = disable, keybind = false,
                visible = function(control) return control.data.disable ~= nil end,
                text = function(control) return "Ignore " .. control.data.addon .. " until reload" end,
                callback = function(control)
                    if control.data.disable then control.data.disable() end
                end,
            },
        },
    })
    registered = true
end

-- Show a queued integration failure with a copyable report and an optional bypass.
function ui.ShowIntegrationError(failure)
    if not registered then RegisterDialog() end

    ZO_Dialogs_ShowDialog(dialogName, failure)
end

-- Keep the call frames but omit local variable dumps, like ESO's simple
-- error view. The same compact text goes to the clipboard.
local function Trace(err)
    local trace = tostring(err)

    if not trace:find("stack traceback:", 1, true) then
        trace = trace .. "\n" .. debug.traceback()
    end

    return (trace:gsub("[ \t]*<Locals>.-</Locals>\r?\n?", ""))
end

local Integration = {}
Integration.__index = Integration

-- Create a private integration for one addon. By default the display name,
-- manifest ID and global API table have the same name. Pass method = true
-- for colon calls. A required integration cannot be ignored.
function lib.Integration(owner, addon, options)
    options.owner, options.addon = owner, addon
    options.api, options.id = options.api or addon, options.id or addon
    options.listeners, options.reported = {}, {}

    return setmetatable(options, Integration)
end

function Integration:IsDisabled()
    return self.disabled == true
end

-- Gear and enchanting can have two independent reports in the same header.
local notices = {}

local function UpdateNotice(self)
    if not self.root or not self.failure then return end

    if not self.notice then
        local first = notices[self.root]
        local y = 26

        if first then
            first:ClearAnchors()
            first:SetAnchor(TOPLEFT, self.root, TOPLEFT, 468, 5)
            y = 41
        end

        self.notice = ui.Button(self.root, 468, y, 342, 32, "", function()
            if self.disabled then
                self:SetDisabled(false)
            else
                ui.ShowIntegrationError(self.failure)
            end
        end)
        self.notice.label:SetColor(ui.warning:UnpackRGBA())
        notices[self.root] = first or self.notice
    end

    self.notice:SetHidden(false)
    self.notice.label:SetText(self.disabled and "Ignoring " .. self.addon .. " · Re-enable"
        or self.addon .. " error · View report")
end

-- Refresh any affected station panels when the user toggles the integration.
function Integration:Watch(root, changed, automates)
    self.root = root or self.root
    self.automates = self.automates or automates
    if changed then self.listeners[#self.listeners + 1] = changed end

    UpdateNotice(self)
end

function Integration:SetDisabled(disabled)
    if self.required or self.disabled == disabled then return end

    self.disabled = disabled

    if disabled then
        UpdateNotice(self)
    else
        self.failure, self.queued, self.reported = nil, nil, {}

        if self.notice then self.notice:SetHidden(true) end
    end

    for _, changed in ipairs(self.listeners) do changed() end
end

-- Defer UI work until the scan finishes. Several failed checks in one
-- inventory pass need only one dialog. A later scan still tests every slot.
local function Failed(self, key, detail)
    if self.reported[key] then return end

    self.reported[key] = true

    local operation = self.api .. (self.method and ":" or ".") .. key

    if self.queued then
        self.failure.detail = self.failure.detail .. "\n\n" .. operation .. "\n" .. detail
        return
    end

    local failure = {
        owner = self.owner, addon = self.addon, id = self.id, operation = operation, detail = detail,
        message = type(self.message) == "function" and self:message() or self.message,
    }

    if not self.required then
        failure.disable = function() self:SetDisabled(true) end
    end

    self.failure, self.queued = failure, true
    zo_callLater(function()
        if self.failure ~= failure then return end

        self.queued = nil

        if self.disabled then return end

        UpdateNotice(self)
        ui.ShowIntegrationError(failure)
    end, 0)
end

-- Keep all successful return values, including false and nil. A validator
-- can supply an error description for a malformed result.
local function Result(self, key, ok, ...)
    if ok then
        local problem = self.validate and self.validate(...)
        if not problem then return ... end

        if not self.reported[key] then Failed(self, key, Trace(problem)) end
    elseif not self.reported[key] then
        local err = ...
        Failed(self, key, xpcall and err or Trace(err))
    end

    return nil
end

local unpack = unpack or table.unpack

-- Lua 5.1 xpcall takes no arguments for the callee. Capture the stack before
-- unwinding, then use pcall for subsequent calls to a reported function.
local function Invoke(self, key, fn, ...)
    if self.reported[key] or not xpcall then
        return Result(self, key, pcall(fn, ...))
    end

    local args, n = { ... }, select("#", ...)
    return Result(self, key, xpcall(function() return fn(unpack(args, 1, n)) end, Trace))
end

-- Return nil on failure or bypass. The caller decides what is safe to do
-- without this result, and whether an absent optional addon is normal.
function Integration:Call(key, ...)
    if self.disabled then return nil end

    local api = _G[self.api]
    local fn = type(api) == "table" and api[key]

    if type(fn) ~= "function" then
        if not self.reported[key] then Failed(self, key, Trace(self.missing or "Missing API function")) end

        return nil
    end

    if self.method then return Invoke(self, key, fn, api, ...) end

    return Invoke(self, key, fn, ...)
end
