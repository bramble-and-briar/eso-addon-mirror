-- Fury's Armory Toolset: its settings page (Settings > Addons > Fury's Armory Toolset).
--   Intro and Start here on top, the main switch, then More from Fury at the bottom.
--   Fury's Armory Toolset starts turned off: nothing runs until you turn it on here.
local A = FurysArmory
local panel
local window   -- the settings window (LibFury, T.BoxDoor)

function A.IsOn() return A.SV().on == true end

function A.SetOn(on)
    A.SV().on = on
    A.Listen(on)
    if on then
        A.Msg(GetString(SI_FURYSARMORY_FURY_S_ARMORY_TOOLSET_IS_ON))
        -- the one-time notes, right away
        if IsPlayerActivated() then
            if not A.StyleGone() and not A.MoveLooks() then A.AutoImportAs() end
        end
        return
    end
    A.CloseOver()
    if SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    end
end

-- Start here opens the first-time guide; its first step turns Fury's Armory Toolset on.
function A.StartHere()
    A.ShowWalkthrough()
end

local function AddAll(list, more)
    for _, each in ipairs(more) do list[#list + 1] = each end
end

local function MainBox()
    return {
        { type = "description",
          text = GetString(SI_FURYSARMORY_MORE_BUILDS_THAN_THE_ARMORY_HAS) },
        { type = "button", name = GetString(SI_LIBFURY_START_HERE), width = "half",
          func = function() A.StartHere() end,
          tooltip = GetString(SI_FURYSARMORY_A_SHORT_GUIDE_TO_GET_YOU) },
        { type = "header", name = "Fury's Armory Toolset", fixed = true },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_TURN_ON_FURY_S_ARMORY_TOOLSET), furyOn = true,
          getFunc = function() return A.IsOn() end,
          setFunc = function(v) A.SetOn(v) end,
          default = false,
          tooltip = GetString(SI_FURYSARMORY_TURNS_FURY_S_ARMORY_TOOLSET_ON) },
        { type = "button", name = GetString(SI_FURYSARMORY_OPEN_WINDOW), width = "half",
          func = function() A.ToggleWindow() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET) },
        { type = "button", name = GetString(SI_FURYSARMORY_BACK_UP_ARMORY), width = "half",
          func = function() A.BackupArmory() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_SAVES_A_WRITTEN_COPY_OF_EVERY_2) },
        { type = "button", name = GetString(SI_FURYSARMORY_ARMORY_BUILDS_TO_VARIATIONS), width = "half",
          func = function() A.ConfirmArmoryToVariations() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_MAKES_ONE_VARIATION_FROM_EACH_ARMORY_2) },
        { type = "button", name = GetString(SI_FURYSARMORY_COPY_LATEST_BACKUP), width = "half",
          func = function() A.ShowCopy("latest") end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_SHOWS_YOUR_LATEST_ARMORY_BACKUP_IN_2) },
        { type = "button", name = GetString(SI_FURYSARMORY_COPY_FIRST_BACKUP), width = "half",
          func = function() A.ShowCopy("first") end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_THE_SAME_FOR_YOUR_VERY_FIRST) },
    }
end

-- Gear from the bank, and the side windows.
local function StorageBox()
    return {
        -- Gear from the bank, off until you turn it on
        { type = "header", name = GetString(SI_FURYSARMORY_GEAR_STORAGE), state = function() return A.Storage().on == true end },
        { type = "description",
          text = GetString(SI_FURYSARMORY_WHEN_YOU_LOAD_A_VARIATION_AT) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_USE_THE_BANK_AND_STORAGE_CHESTS),
          getFunc = function() return A.Storage().on == true end,
          setFunc = function(v) A.SetStorage(v) end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_LOADING_A_VARIATION_TAKES_ITS_GEAR) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_PUT_BACK_GEAR_THE_NEW_VARIATION),
          getFunc = function() return A.Storage().putBack ~= false end,
          setFunc = function(v) A.Storage().putBack = v end,
          default = true, disabled = function() return not A.StorageOn() end,
          tooltip = GetString(SI_FURYSARMORY_AFTER_THE_NEW_GEAR_IS_ON) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_KEEP_GEAR_OTHER_VARIATIONS_OF_THIS),
          getFunc = function() return A.Storage().keepShared == true end,
          setFunc = function(v) A.Storage().keepShared = v end,
          default = false, disabled = function() return not A.StorageOn() or A.Storage().putBack == false end,
          tooltip = GetString(SI_FURYSARMORY_ON_A_PIECE_ANOTHER_VARIATION_OF) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_BANK_NO_ASK),
          getFunc = function() return not A.AskAtBank() end,
          setFunc = function(v) A.SetAskAtBank(not v) end,
          default = true, disabled = function() return not A.StorageOn() end,
          tooltip = GetString(SI_FURYSARMORY_BANK_NO_ASK_TIP) },
        -- The side windows are LibFury's now (shared with Fury's Quality of Life), so these switches
        -- are the same ones Quality of Life shows
        { type = "checkbox", name = GetString(SI_FURYSARMORY_SIDE_WINDOW_AT_THE_BANK),
          getFunc = function() return LibFury.Gear.Opts().side == true end,
          setFunc = function(v) LibFury.Gear.SetOpt("side", v) end,
          default = true, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_LIBFURY_GEAR_OPT_SIDE_TIP) },
        -- The same window next to the inventory, off until you turn it on; works without Gear storage
        { type = "checkbox", name = GetString(SI_FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY),
          getFunc = function() return LibFury.Gear.Opts().bagSide == true end,
          setFunc = function(v) LibFury.Gear.SetOpt("bagSide", v) end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_LIBFURY_GEAR_OPT_BAG_TIP) },
        -- Right-click a piece to add it to a gear set or carry kit
        { type = "checkbox", name = GetString(SI_LIBFURY_GEAR_OPT_MENU),
          getFunc = function() return LibFury.Gear.Opts().menu == true end,
          setFunc = function(v) LibFury.Gear.SetOpt("menu", v) end,
          default = false, disabled = function() return not A.IsOn() or not LibFury.Gear.MenuReady() end,
          tooltip = LibFury.Gear.MenuReady() and GetString(SI_LIBFURY_GEAR_OPT_MENU_TIP)
              or GetString(SI_LIBFURY_GEAR_OPT_MENU_TIP) .. "\n\n" .. GetString(SI_LIBFURY_GEAR_OPT_MENU_NEEDS) },
        { type = "description", text = GetString(SI_LIBFURY_GEAR_OPT_KEYS) },
        { type = "description",
          text = GetString(SI_FURYSARMORY_DUPLICATE_SETS_KEEP_AS_MANY_COPIES) },
    }
end

local function LookBox()
    return {
        -- The look with each variation, off until you turn it on
        { type = "header", name = GetString(SI_LIBFURY_W_LOOK), state = function() return A.SV().look == true end },
        { type = "description",
          text = GetString(SI_FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_SAVE_AND_PUT_BACK_MY_LOOK),
          getFunc = function() return A.SV().look == true end,
          setFunc = function(v) A.SV().look = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_VARIATIONS_SAVED_BEFORE_YOU_TURN_THIS) },
    }
end

local function QuickBox()
    return {
        -- The quickslot wheel with each variation, off until you turn it on
        { type = "header", name = GetString(SI_FURYSARMORY_QUICKSLOTS_2), state = function() return A.SV().quick == true end },
        { type = "description",
          text = GetString(SI_FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_2) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_SAVE_AND_PUT_BACK_MY_QUICKSLOTS),
          getFunc = function() return A.SV().quick == true end,
          setFunc = function(v) A.SV().quick = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_AN_ITEM_IS_TAKEN_FROM_YOUR) },
    }
end

local function SavedGearBox()
    return {
        -- Locks and marks on saved gear, both off until you turn them on
        { type = "header", name = GetString(SI_FURYSARMORY_SAVED_GEAR),
            state = function() return A.SV().lockSaved == true or A.SV().markSaved == true end },
        { type = "description",
          text = GetString(SI_FURYSARMORY_FOR_THE_PIECES_SAVED_IN_THIS) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_LOCK_SAVED_GEAR),
          getFunc = function() return A.SV().lockSaved == true end,
          setFunc = function(v)
              A.SV().lockSaved = v
              if v then A.LockSaved() end
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_MARK_SAVED_GEAR_IN_MY_BAG),
          getFunc = function() return A.SV().markSaved == true end,
          setFunc = function(v)
              A.SV().markSaved = v
              A.MarksListen()
              A.RefreshMarks()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_SAVED_PIECES_SHOW_A_SMALL_VIOLET) },
    }
end

local function BaseBox()
    return {
        -- The armory loads the base a waiting load needs, off until turned on
        { type = "header", name = GetString(SI_FURYSARMORY_AUTO_LOAD_THE_BASE), state = function() return A.SV().autoBase == true end },
        { type = "description",
          text = GetString(SI_FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_AUTO_LOAD_THE_BASE_AT_THE),
          getFunc = function() return A.SV().autoBase == true end,
          setFunc = function(v)
              A.SV().autoBase = v
              A.AutoBaseListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_LOADS_ONLY_THE_ARMORY_BUILD_THE) },
        -- Call the armory assistant when a load waits on the armory
        { type = "checkbox", name = GetString(SI_FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT),
          getFunc = function() return A.SV().autoHelper == true end,
          setFunc = function(v) A.SV().autoHelper = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_AN) },
        -- Call the banker assistant when gear waits on the bank
        { type = "checkbox", name = GetString(SI_FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT),
          getFunc = function() return A.SV().autoBanker == true end,
          setFunc = function(v) A.SV().autoBanker = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_WHEN_THE_LOAD_CHECKLIST_S_GEAR) },
    }
end

local function StationBox()
    return {
        -- Help at a transmute station, off until ticked
        { type = "header", name = GetString(SI_FURYSARMORY_TM_SETTING_HEAD), state = function() return A.SV().transmute == true end },
        { type = "description", text = GetString(SI_FURYSARMORY_TM_SETTING_DESC) },
        { type = "checkbox", name = GetString(SI_FURYSARMORY_TM_SETTING_BOX),
          getFunc = function() return A.SV().transmute == true end,
          setFunc = function(v)
              A.SV().transmute = v
              A.TransmuteListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_TM_SETTING_TIP) },
    }
end

local function SyncBox()
    return {
        -- Account Sync's character builds move here, the same way as Armory style
        { type = "header", name = GetString(SI_FURYSARMORY_ACCOUNT_SYNC_BUILDS) },
        { type = "description",
          text = GetString(SI_FURYSARMORY_FURY_S_ACCOUNT_SYNC_USED_TO) },
        { type = "button", name = GetString(SI_FURYSARMORY_IMPORT_FROM_ACCOUNT_SYNC), width = "half",
          func = function() A.ImportAs() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(SI_FURYSARMORY_BRINGS_ACCOUNT_SYNC_S_SAVED_BUILDS) },
        { type = "description", text = function() return A.AsImportedText() end },
    }
end

function A.InitSettings()
    local LAM = LibAddonMenu2
    panel = LAM:RegisterAddonPanel("FurysArmory_Settings", {
        type = "panel",
        name = "Fury's Armory Toolset",
        displayName = GetString(SI_FURYSARMORY_FURY_S_ARMORY_TOOLSET),
        author = "Furyous",
        version = A.version,
        registerForRefresh = true,
    })
    local options = {}
    AddAll(options, MainBox())
    AddAll(options, StorageBox())
    AddAll(options, LookBox())
    AddAll(options, QuickBox())
    AddAll(options, SavedGearBox())
    AddAll(options, BaseBox())
    AddAll(options, StationBox())
    AddAll(options, SyncBox())
    for _, o in ipairs(A.Theme.ChatOptions()) do options[#options + 1] = o end   -- Chat messages, like every Fury addon
    for _, o in ipairs(A.Theme.ThemeOptions()) do options[#options + 1] = o end   -- Theme (Fury's theme / ESO theme)
    options = A.Theme.Boxes(options, true)
    A.Theme.MoreOptions(options)
    -- The settings window: the same boxes as short rows (LibFury). The big button that opens it comes first.
    window = A.Theme.BoxDoor(options, { panel = panel, title = "Fury's Armory Toolset", version = A.version,
        start = function() A.ShowWalkthrough() end })
    LAM:RegisterOptionControls("FurysArmory_Settings", options)
    A.Theme.StylePanel(panel)
end

-- Redraws the settings page (after an import from Quality of Life)
function A.RefreshSettings()
    if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
end

function A.OpenSettings()
    window:Show()
end
