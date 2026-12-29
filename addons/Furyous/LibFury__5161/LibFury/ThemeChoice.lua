-- Which theme each Fury addon uses, and whether opening one window closes the others. Saved once per PC.

local L = LibFury

-- The theme. "fury" = Fury's theme (Fury Night, as before), "eso" = ESO theme (the game's own look).
local function LookSaved()
    local sv = L.sv or LibFury_Saved
    if sv == nil then return nil end
    if sv.look == nil then sv.look = {} end
    if sv.look.per == nil then sv.look.per = {} end
    return sv.look
end

-- The theme for every Fury addon: "fury" (also when nothing is saved) or "eso".
function L:GetAllTheme()
    local look = LookSaved()
    if look and look.all == "eso" then return "eso" end
    return "fury"
end

function L:SetAllTheme(theme)
    local look = LookSaved()
    if look then look.all = (theme == "eso") and "eso" or nil end
end

-- One addon's own theme ("fury" or "eso"), or nil when it follows the theme for all.
function L:GetOwnTheme(name)
    local look = LookSaved()
    if look == nil then return nil end
    local own = look.per[name]
    if own == "fury" or own == "eso" then return own end
    return nil
end

function L:SetOwnTheme(name, theme)
    local look = LookSaved()
    if look == nil then return end
    if theme == "fury" or theme == "eso" then look.per[name] = theme else look.per[name] = nil end
end

-- The theme an addon uses: its own, or else the one for all.
function L:ThemeFor(name)
    return L:GetOwnTheme(name) or L:GetAllTheme()
end

-- One window at a time. Saved once per PC in LibFury_Saved.windows: `all` = "close" for every Fury
-- addon (nothing saved = keep the others open, as before), `per[name]` = "close" or "keep" for one
-- addon (none = the same as all).
local function WindowsSaved()
    local sv = L.sv or LibFury_Saved
    if sv == nil then return nil end
    if sv.windows == nil then sv.windows = {} end
    if sv.windows.per == nil then sv.windows.per = {} end
    return sv.windows
end

function L:GetAllWindows()
    local saved = WindowsSaved()
    if saved and saved.all == "close" then return "close" end
    return "keep"
end

function L:SetAllWindows(value)
    local saved = WindowsSaved()
    if saved == nil then return end
    saved.all = (value == "close") and "close" or nil
    L:WindowHooks()
end

-- One addon's own choice ("close" or "keep"), or nil when it follows the choice for all.
function L:GetOwnWindows(name)
    local saved = WindowsSaved()
    if saved == nil then return nil end
    local own = saved.per[name]
    if own == "close" or own == "keep" then return own end
    return nil
end

function L:SetOwnWindows(name, value)
    local saved = WindowsSaved()
    if saved == nil then return end
    if value == "close" or value == "keep" then saved.per[name] = value else saved.per[name] = nil end
    L:WindowHooks()
end

function L:ClosesOthers(name)
    return (L:GetOwnWindows(name) or L:GetAllWindows()) == "close"
end

L.mains = {}

-- Only a Fury scene is left: back to the base scene. A Fury window over a game screen (the bank) stays.
local function LeaveFuryScene()
    local scene = SCENE_MANAGER:GetCurrentScene()
    local sceneName = scene and scene:GetName() or ""
    if string.sub(sceneName, 1, 4) == "Fury" then SCENE_MANAGER:ShowBaseScene() end
end

-- Closes the main windows of the other Fury addons. `win` is the main window that just opened.
-- A window in its own Fury scene (Inventory Toolset, Account Sync, Armory Toolset...) closes by
-- going back to the game; one the game shows as a free window closes with HideTopLevel.
function L:CloseOthers(win)
    local owner = win.furyMainOf
    if owner == nil or not L:ClosesOthers(owner) then return end
    local winIsTop = SCENE_MANAGER.topLevelWindows[win] == true
    for i = 1, #L.mains do
        local other = L.mains[i]
        if other ~= win and other.furyMainOf ~= owner and not other:IsHidden() then
            if SCENE_MANAGER.topLevelWindows[other] == true then
                SCENE_MANAGER:HideTopLevel(other)
            elseif winIsTop then
                LeaveFuryScene()
            end
        end
    end
end

-- The two places a Fury main window opens: the game shows a free window (ShowTopLevel), or a
-- Fury scene is shown. Set up once, the first time any addon is set to close the others.
local windowHooks = false
function L:WindowHooks()
    if windowHooks then return end
    local saved = WindowsSaved()
    if saved == nil then return end
    local on = saved.all == "close"
    for _, value in pairs(saved.per) do
        if value == "close" then on = true end
    end
    if not on then return end
    windowHooks = true
    ZO_PostHook(SCENE_MANAGER, "ShowTopLevel", function(_, top)
        if top.furyMainOf then L:CloseOthers(top) end
    end)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", function(scene, _, newState)
        if newState ~= SCENE_SHOWN then return end
        if string.sub(scene:GetName(), 1, 4) ~= "Fury" then return end
        for i = 1, #L.mains do
            local main = L.mains[i]
            if not main:IsHidden() and SCENE_MANAGER.topLevelWindows[main] ~= true then
                L:CloseOthers(main)
                return
            end
        end
    end)
end

-- A helper window (Start here, a guide, a settings window, a side window of an addon) is not a main
-- window: opening it closes nothing and nothing closes it. T.NotMain(win) from an addon; the library's
-- own helper windows call this.
function L:NotMain(win)
    win.furyHelper = true
    if not win.furyMainOf then return end
    win.furyMainOf = nil
    for i = #L.mains, 1, -1 do
        if L.mains[i] == win then table.remove(L.mains, i) end
    end
end

-- T.TitleIcons marks the window as its addon's main window.
function L:MarkMain(name, win)
    if win.furyHelper or win.furyMainOf then return end   -- helper windows never count
    win.furyMainOf = name
    L.mains[#L.mains + 1] = win
    L:WindowHooks()
end
