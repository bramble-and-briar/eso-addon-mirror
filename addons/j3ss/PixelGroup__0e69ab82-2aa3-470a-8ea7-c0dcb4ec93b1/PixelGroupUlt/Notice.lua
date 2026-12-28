-- On-screen status, in the game's own font so it works even if something else here fails.
local PGU = PixelGroupUlt
local problems, order = {}, {}
local window, label
local hideAt

function PGU.Problem(text)
    if problems[text] then return end
    problems[text] = true
    order[#order + 1] = text
    PGU.ShowNotice()
end

-- Runs one step. A failure is reported instead of silently stopping everything after it.
function PGU.Try(what, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        PGU.Problem(what .. " failed: " .. zo_strsub(tostring(err), 1, 160))
    end
    return ok
end

function PGU.CheckLibraries()
    local missing = {}
    if not LibGroupCombatStats then missing[#missing + 1] = "LibGroupCombatStats (ults)" end
    if not PGU.resources then missing[#missing + 1] = "LibGroupResources (stamina and magicka)" end
    if not LibHarvensAddonSettings then missing[#missing + 1] = "LibHarvensAddonSettings (settings menu)" end
    if #missing > 0 then PGU.Problem("Missing or turned off: " .. table.concat(missing, ", ")) end
end

function PGU.ShowNotice()
    if not PGU.playerReady then return end
    if #order == 0 and PGU.sv and not PGU.sv.loginMessage then return end
    if not window then
        window = WINDOW_MANAGER:CreateTopLevelWindow("PixelGroupUlt_Notice")
        window:SetDimensions(1100, 220)
        window:SetAnchor(TOP, GuiRoot, TOP, 0, 130)
        window:SetMouseEnabled(false)
        label = WINDOW_MANAGER:CreateControl(nil, window, CT_LABEL)
        label:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
        label:SetDimensions(1100, 220)
        label:SetFont("$(GAMEPAD_MEDIUM_FONT)|27|soft-shadow-thick")
        label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        PGU.noticeWindow, PGU.noticeLabel = window, label
    end
    local text = "|cC77DFFPixel Group Ult " .. PGU.version .. "|r is running"
    if PGU.menuReady then text = text .. "\nSettings: Options > Add-ons > Pixel Group Ult" end
    for _, line in ipairs(order) do text = text .. "\n|cFF8A5C" .. line .. "|r" end
    label:SetText(text)
    window:SetHidden(false)
    hideAt = GetGameTimeMilliseconds() + (#order > 0 and 25000 or 8000)
end

function PGU.UpdateNotice()
    if hideAt and GetGameTimeMilliseconds() > hideAt then
        hideAt = nil
        window:SetHidden(true)
    end
end
