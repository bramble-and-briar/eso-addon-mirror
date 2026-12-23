-- Fury's Armory Toolset: a "please wait" pop-up (2026.12.15.14, Albert: "people won't notice the chat and
-- try and do stuff"). It shows what the load is waiting on and why, counts down, and closes itself
-- just before the wait is over.
local A = FurysArmory
local UPDATE = A.name .. "Wait"
local win, endsAt

local doneMode

local function Tick()
    if not win then return end
    if doneMode then
        if GetGameTimeMilliseconds() >= endsAt then A.WaitHide() end
        return
    end
    local left = endsAt - GetGameTimeMilliseconds()
    if left <= 300 then A.WaitHide() return end
    win:GetNamedChild("Count"):SetText(zo_strformat(GetString(SI_FURYSARMORY_S_2), math.ceil(left / 1000)))
end

-- title, why (one or two short sentences), ms until the wait is over
function A.WaitShow(title, why, ms)
    win = win or FurysArmoryWait
    if A.Theme.Window then
        if not win.furyDone then A.Theme.Window(win) win.furyDone = true end
    end
    win:GetNamedChild("Title"):SetText(title)
    win:GetNamedChild("Text"):SetText(why)
    win:GetNamedChild("Count"):SetHidden(false)
    win:SetHeight(170)
    endsAt = GetGameTimeMilliseconds() + ms
    doneMode = false
    win:SetHidden(false)
    Tick()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    EVENT_MANAGER:RegisterForUpdate(UPDATE, 200, Tick)
end

function A.WaitHide()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    if win then win:SetHidden(true) end
end

-- The last pop-up of a load (2026.12.15.15, Albert: "one last popup when the job is done"): what
-- was loaded and anything that couldn't be. Closes by itself after a few seconds, or on a click.
function A.DoneShow(title, text)
    A.WaitShow(title, text, 1000)
    doneMode = true
    win:GetNamedChild("Count"):SetHidden(true)
    local label = win:GetNamedChild("Text")
    win:SetHeight(zo_max(120, 70 + label:GetTextHeight()))
    endsAt = GetGameTimeMilliseconds() + 3000   -- Albert: "auto close after 3 seconds or so"
    if not win.furyClick then
        win.furyClick = true
        win:SetHandler("OnMouseUp", function() A.WaitHide() end)
    end
end
