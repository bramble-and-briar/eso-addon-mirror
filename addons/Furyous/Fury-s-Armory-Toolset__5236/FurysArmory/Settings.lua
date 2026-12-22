-- Fury's Armory Toolset: its settings page (Settings > Addons > Fury's Armory Toolset).
--   Intro and Start here on top, the main switch, then More from Fury at the bottom.
--   Fury's Armory Toolset starts turned off: nothing runs until you turn it on here.
local A = FurysArmory
local panel

function A.IsOn() return A.SV().on == true end

function A.SetOn(on)
    A.SV().on = on
    A.Listen(on)
    if on then
        A.Msg(GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET_IS_ON))
        -- the first time on: bring over Quality of Life's Armory style now (2026.12.16.13)
        if IsPlayerActivated() then
            if not A.AutoImportStyle() and not A.MoveLooks() then A.AutoImportAs() end
        end
        return
    end
    A.CloseOver()
    if SCENE_MANAGER:IsShowing(A.SCENE) then
        SCENE_MANAGER:Hide(A.SCENE)
    end
end

-- Start here opens the first-time guide (2026.12.15.27); its first step turns Fury's Armory Toolset on.
function A.StartHere()
    A.ShowWalkthrough()
end

-- 2026.12.16.10: one Armory style switch (kept in FurysArmory_SV.style, the names Quality of Life used)
local function StyleSwitch(field, name, tooltip)
    return { type = "checkbox", name = name, tooltip = tooltip, default = false,
        getFunc = function() return A.StyleSV()[field] == true end,
        setFunc = function(v)
            A.StyleSV()[field] = v
            A.RefreshStyle()
        end,
        disabled = function() return not A.IsOn() end }
end

function A.InitSettings()
    local LAM = LibAddonMenu2
    panel = LAM:RegisterAddonPanel("FurysArmory_Settings", {
        type = "panel",
        name = "Fury's Armory Toolset",
        displayName = GetString(FURYSARMORY_FURY_S_ARMORY_TOOLSET),
        author = "Furyous",
        version = A.version,
        registerForRefresh = true,
    })
    local options = {
        { type = "description",
          text = GetString(FURYSARMORY_MORE_BUILDS_THAN_THE_ARMORY_HAS) },
        { type = "button", name = GetString(LIBFURY_START_HERE), width = "half",
          func = function() A.StartHere() end,
          tooltip = GetString(FURYSARMORY_A_SHORT_GUIDE_TO_GET_YOU) },
        { type = "header", name = "Fury's Armory Toolset", fixed = true },
        { type = "checkbox", name = GetString(FURYSARMORY_TURN_ON_FURY_S_ARMORY_TOOLSET),
          getFunc = function() return A.IsOn() end,
          setFunc = function(v) A.SetOn(v) end,
          default = false,
          tooltip = GetString(FURYSARMORY_TURNS_FURY_S_ARMORY_TOOLSET_ON) },
        { type = "button", name = GetString(FURYSARMORY_OPEN_WINDOW), width = "half",
          func = function() A.ToggleWindow() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_OPENS_THE_FURY_S_ARMORY_TOOLSET) },
        { type = "button", name = GetString(FURYSARMORY_BACK_UP_ARMORY), width = "half",
          func = function() A.BackupArmory() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_SAVES_A_WRITTEN_COPY_OF_EVERY_2) },
        { type = "button", name = GetString(FURYSARMORY_ARMORY_BUILDS_TO_VARIATIONS), width = "half",
          func = function() A.ConfirmArmoryToVariations() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_MAKES_ONE_VARIATION_FROM_EACH_ARMORY_2) },
        { type = "button", name = GetString(FURYSARMORY_COPY_LATEST_BACKUP), width = "half",
          func = function() A.ShowCopy("latest") end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_SHOWS_YOUR_LATEST_ARMORY_BACKUP_IN_2) },
        { type = "button", name = GetString(FURYSARMORY_COPY_FIRST_BACKUP), width = "half",
          func = function() A.ShowCopy("first") end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_THE_SAME_FOR_YOUR_VERY_FIRST) },
        -- 2026.12.15.35: gear from the bank, off until you turn it on
        { type = "header", name = GetString(FURYSARMORY_GEAR_STORAGE), state = function() return A.Storage().on == true end },
        { type = "description",
          text = GetString(FURYSARMORY_WHEN_YOU_LOAD_A_VARIATION_AT) },
        { type = "checkbox", name = GetString(FURYSARMORY_USE_THE_BANK_AND_STORAGE_CHESTS),
          getFunc = function() return A.Storage().on == true end,
          setFunc = function(v) A.SetStorage(v) end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_LOADING_A_VARIATION_TAKES_ITS_GEAR) },
        { type = "checkbox", name = GetString(FURYSARMORY_PUT_BACK_GEAR_THE_NEW_VARIATION),
          getFunc = function() return A.Storage().putBack ~= false end,
          setFunc = function(v) A.Storage().putBack = v end,
          default = true, disabled = function() return not A.StorageOn() end,
          tooltip = GetString(FURYSARMORY_AFTER_THE_NEW_GEAR_IS_ON) },
        { type = "checkbox", name = GetString(FURYSARMORY_KEEP_GEAR_OTHER_VARIATIONS_OF_THIS),
          getFunc = function() return A.Storage().keepShared == true end,
          setFunc = function(v) A.Storage().keepShared = v end,
          default = false, disabled = function() return not A.StorageOn() or A.Storage().putBack == false end,
          tooltip = GetString(FURYSARMORY_ON_A_PIECE_ANOTHER_VARIATION_OF) },
        { type = "checkbox", name = GetString(FURYSARMORY_SIDE_WINDOW_AT_THE_BANK),
          getFunc = function() return A.Storage().side ~= false end,
          setFunc = function(v)
              A.Storage().side = v
              if v then A.ShowBankSide() else A.HideBankSide("bank") end
          end,
          default = true, disabled = function() return not A.StorageOn() end,
          tooltip = GetString(FURYSARMORY_A_SMALL_FURY_S_ARMORY_TOOLSET) },
        -- 2026.12.15.50/.51: the same window next to the inventory, off until you turn it on; works without Gear storage
        { type = "checkbox", name = GetString(FURYSARMORY_SIDE_WINDOW_AT_THE_INVENTORY),
          getFunc = function() return A.SV().sideBag == true end,
          setFunc = function(v)
              A.SV().sideBag = v
              A.BagSideListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_THE_SAME_SMALL_WINDOW_OPENS_NEXT) },
        { type = "description",
          text = GetString(FURYSARMORY_DUPLICATE_SETS_KEEP_AS_MANY_COPIES) },
        -- 2026.12.15.59: the look with each variation, off until you turn it on
        { type = "header", name = GetString(LIBFURY_W_LOOK), state = function() return A.SV().look == true end },
        { type = "description",
          text = GetString(FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP) },
        { type = "checkbox", name = GetString(FURYSARMORY_SAVE_AND_PUT_BACK_MY_LOOK),
          getFunc = function() return A.SV().look == true end,
          setFunc = function(v) A.SV().look = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_VARIATIONS_SAVED_BEFORE_YOU_TURN_THIS) },
        -- 2026.12.15.59: the quickslot wheel with each variation, off until you turn it on
        { type = "header", name = GetString(FURYSARMORY_QUICKSLOTS_2), state = function() return A.SV().quick == true end },
        { type = "description",
          text = GetString(FURYSARMORY_SAVE_NEW_AND_UPDATE_ALSO_KEEP_2) },
        { type = "checkbox", name = GetString(FURYSARMORY_SAVE_AND_PUT_BACK_MY_QUICKSLOTS),
          getFunc = function() return A.SV().quick == true end,
          setFunc = function(v) A.SV().quick = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_AN_ITEM_IS_TAKEN_FROM_YOUR) },
        -- 2026.12.15.55: locks and marks on saved gear, both off until you turn them on
        { type = "header", name = GetString(FURYSARMORY_SAVED_GEAR), state = function() return A.SV().lockSaved == true or A.SV().markSaved == true end },
        { type = "description",
          text = GetString(FURYSARMORY_FOR_THE_PIECES_SAVED_IN_THIS) },
        { type = "checkbox", name = GetString(FURYSARMORY_LOCK_SAVED_GEAR),
          getFunc = function() return A.SV().lockSaved == true end,
          setFunc = function(v)
              A.SV().lockSaved = v
              if v then A.LockSaved() end
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_EVERY_PIECE_YOU_SAVE_IN_A) },
        { type = "checkbox", name = GetString(FURYSARMORY_MARK_SAVED_GEAR_IN_MY_BAG),
          getFunc = function() return A.SV().markSaved == true end,
          setFunc = function(v)
              A.SV().markSaved = v
              A.MarksListen()
              A.RefreshMarks()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_SAVED_PIECES_SHOW_A_SMALL_VIOLET) },
        -- 2026.12.17.02 (Albert): the armory loads the base a waiting load needs, off until turned on
        { type = "header", name = GetString(FURYSARMORY_AUTO_LOAD_THE_BASE), state = function() return A.SV().autoBase == true end },
        { type = "description",
          text = GetString(FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_ITS) },
        { type = "checkbox", name = GetString(FURYSARMORY_AUTO_LOAD_THE_BASE_AT_THE),
          getFunc = function() return A.SV().autoBase == true end,
          setFunc = function(v)
              A.SV().autoBase = v
              A.AutoBaseListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_LOADS_ONLY_THE_ARMORY_BUILD_THE) },
        -- 2026.12.17.08 (Albert): call the armory assistant when a load waits on the armory
        { type = "checkbox", name = GetString(FURYSARMORY_SUMMON_MY_ARMORY_ASSISTANT),
          getFunc = function() return A.SV().autoHelper == true end,
          setFunc = function(v) A.SV().autoHelper = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_WHEN_A_LOAD_WAITS_FOR_AN) },
        -- 2026.12.19.03 (Albert): call the banker assistant when gear waits on the bank
        { type = "checkbox", name = GetString(FURYSARMORY_SUMMON_MY_BANKER_ASSISTANT),
          getFunc = function() return A.SV().autoBanker == true end,
          setFunc = function(v) A.SV().autoBanker = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_WHEN_THE_LOAD_CHECKLIST_S_GEAR) },
        -- 2026.12.21.10 (Albert): help at a transmute station, off until ticked
        { type = "header", name = GetString(FURYSARMORY_TM_SETTING_HEAD), state = function() return A.SV().transmute == true end },
        { type = "description", text = GetString(FURYSARMORY_TM_SETTING_DESC) },
        { type = "checkbox", name = GetString(FURYSARMORY_TM_SETTING_BOX),
          getFunc = function() return A.SV().transmute == true end,
          setFunc = function(v)
              A.SV().transmute = v
              A.TransmuteListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_TM_SETTING_TIP) },
        -- 2026.12.16.10: Armory style, moved here from Quality of Life with the same switches
        { type = "header", name = GetString(LIBFURY_W_ARMORY_STYLE), state = function()
              local st = A.StyleSV()
              return st.armoryLoaded or st.armoryLock or st.armorySort or st.armoryNames or false
          end },
        { type = "description",
          text = GetString(FURYSARMORY_EXTRAS_FOR_THE_GAME_S_OWN) },
        StyleSwitch("armoryLoaded", GetString(FURYSARMORY_CURRENT_BUILD_ON_THE_ARMORY_SCREEN),
            GetString(FURYSARMORY_SHOWS_CURRENT_BUILD_WITH_THE_ICON)),
        StyleSwitch("armoryLock", GetString(FURYSARMORY_LOCK_BUTTON_FOR_ARMORY_BUILDS),
            GetString(FURYSARMORY_ADDS_A_LOCK_NEXT_TO_THE)),
        StyleSwitch("armorySort", GetString(FURYSARMORY_SORT_THE_ARMORY_BUILDS),
            GetString(FURYSARMORY_ADDS_SORT_AT_THE_TOP_RIGHT)),
        StyleSwitch("armoryNames", GetString(LIBFURY_W_SUGGEST_BUILD_NAMES),
            GetString(FURYSARMORY_ADDS_SUGGEST_A_NAME_TO_THE)),
        { type = "button", name = GetString(FURYSARMORY_IMPORT_FROM_QUALITY_OF_LIFE), width = "half",
          func = function() A.ImportStyle() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_COPIES_QUALITY_OF_LIFE_S_ARMORY) },
        { type = "description", text = function() return A.StyleImportedText() end },
        A.Theme.ChatLines("style"),
        -- 2026.12.17.22: Account Sync's character builds move here, the same way as Armory style
        { type = "header", name = GetString(FURYSARMORY_ACCOUNT_SYNC_BUILDS) },
        { type = "description",
          text = GetString(FURYSARMORY_FURY_S_ACCOUNT_SYNC_USED_TO) },
        { type = "button", name = GetString(FURYSARMORY_IMPORT_FROM_ACCOUNT_SYNC), width = "half",
          func = function() A.ImportAs() end, disabled = function() return not A.IsOn() end,
          tooltip = GetString(FURYSARMORY_BRINGS_ACCOUNT_SYNC_S_SAVED_BUILDS) },
        { type = "description", text = function() return A.AsImportedText() end },
    }
    for _, o in ipairs(A.Theme.ChatOptions()) do options[#options + 1] = o end   -- 2026.12.21.40 (one-product review, B4): Chat messages, like every Fury addon
    for _, o in ipairs(A.Theme.ThemeOptions()) do options[#options + 1] = o end   -- 2026.12.19: Theme (Fury's theme / ESO theme)
    options = A.Theme.Boxes(options, true)
    A.Theme.MoreOptions(options)
    LAM:RegisterOptionControls("FurysArmory_Settings", options)
    A.Theme.StylePanel(panel)
end

-- 2026.12.16.10: redraws the settings page (after an import from Quality of Life)
function A.RefreshSettings()
    if panel then CALLBACK_MANAGER:FireCallbacks("LAM-RefreshPanel", panel) end
end

function A.OpenSettings()
    LibAddonMenu2:OpenToPanel(panel)
end
