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
        A.Msg("Fury's Armory Toolset is on. Type /farmory to open it.")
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
        displayName = "|cA08CFFFury's Armory Toolset|r",
        author = "Furyous",
        version = A.version,
        registerForRefresh = true,
    })
    local options = {
        { type = "description",
          text = "More builds than the armory has slots. Your armory keeps your curse and mundus (your base); Fury's Armory Toolset keeps everything else as variations: skills and morphs, both bars, attributes, gear and champion bar. Load one with one click, using the game's free respec." },
        { type = "button", name = "Start here", width = "half",
          func = function() A.StartHere() end,
          tooltip = "A short guide to get you started. Its first step turns Fury's Armory Toolset on." },
        { type = "header", name = "Fury's Armory Toolset", fixed = true },
        { type = "checkbox", name = "Turn on Fury's Armory Toolset",
          getFunc = function() return A.IsOn() end,
          setFunc = function(v) A.SetOn(v) end,
          default = false,
          tooltip = "Turns Fury's Armory Toolset on. Off, it does nothing at all: no window, no chat lines." },
        { type = "button", name = "Open window", width = "half",
          func = function() A.ToggleWindow() end, disabled = function() return not A.IsOn() end,
          tooltip = "Opens the Fury's Armory Toolset window (also /farmory)." },
        { type = "button", name = "Back up armory", width = "half",
          func = function() A.BackupArmory() end, disabled = function() return not A.IsOn() end,
          tooltip = "Saves a written copy of every armory build and shows it in the window. Your first copy is always kept (/farmory first)." },
        { type = "button", name = "Armory builds to variations", width = "half",
          func = function() A.ConfirmArmoryToVariations() end, disabled = function() return not A.IsOn() end,
          tooltip = "Makes one variation from each armory build: both bars with morphs, attributes, champion bar, gear and base. The armory doesn't tell which passives a build bought, so those stay as you have them when you load one. For a full copy, load the slot at the armory and press Save new in the window." },
        { type = "button", name = "Copy latest backup", width = "half",
          func = function() A.ShowCopy("latest") end, disabled = function() return not A.IsOn() end,
          tooltip = "Shows your latest armory backup in a window you can copy from (Select all, then Ctrl+C). One line per detail with tabs between the columns, so it pastes into a spreadsheet." },
        { type = "button", name = "Copy first backup", width = "half",
          func = function() A.ShowCopy("first") end, disabled = function() return not A.IsOn() end,
          tooltip = "The same for your very first backup, kept for good even after later backups." },
        -- 2026.12.15.35: gear from the bank, off until you turn it on
        { type = "header", name = "Gear storage", state = function() return A.Storage().on == true end },
        { type = "description",
          text = "When you load a variation at your bank or a storage chest in your house, its gear comes out and the last variation's gear goes back in. Away from the bank, gear in your bag goes on and the checklist tells you what is waiting; the next time you open your bank or the chest, a small pop-up asks whether to finish it." },
        { type = "checkbox", name = "Use the bank and storage chests",
          getFunc = function() return A.Storage().on == true end,
          setFunc = function(v) A.SetStorage(v) end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "Loading a variation takes its gear out of your open bank or storage chest. Items only move while the bank or chest is open." },
        { type = "checkbox", name = "Put back gear the new variation doesn't use",
          getFunc = function() return A.Storage().putBack ~= false end,
          setFunc = function(v) A.Storage().putBack = v end,
          default = true, disabled = function() return not A.StorageOn() end,
          tooltip = "After the new gear is on, the gear of the variation you just left goes into the open bank or chest. Nothing else in your bag is ever touched. What doesn't fit stays in your bag and is named." },
        { type = "checkbox", name = "Keep gear other variations of this character use in my bag",
          getFunc = function() return A.Storage().keepShared == true end,
          setFunc = function(v) A.Storage().keepShared = v end,
          default = false, disabled = function() return not A.StorageOn() or A.Storage().putBack == false end,
          tooltip = "On: a piece another variation of this character also uses stays in your bag when you switch. Off: it goes back to the bank like the rest." },
        { type = "checkbox", name = "Side window at the bank",
          getFunc = function() return A.Storage().side ~= false end,
          setFunc = function(v)
              A.Storage().side = v
              if v then A.ShowBankSide() else A.HideBankSide("bank") end
          end,
          default = true, disabled = function() return not A.StorageOn() end,
          tooltip = "A small Fury's Armory Toolset window opens next to your bank or a storage chest and closes with it. Pick a gear set, a group or a variation there and it goes on without leaving the bank. Store puts a set's pieces from your bag into the bank." },
        -- 2026.12.15.50/.51: the same window next to the inventory, off until you turn it on; works without Gear storage
        { type = "checkbox", name = "Side window at the inventory",
          getFunc = function() return A.SV().sideBag == true end,
          setFunc = function(v)
              A.SV().sideBag = v
              A.BagSideListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "The same small window opens next to your inventory and closes with it, so you can look at your gear sets, groups and variations while you go through your bag. Wear puts on what is in your bag. It does not need Gear storage." },
        { type = "description",
          text = "Duplicate sets: keep as many copies in the bank as you like, so several characters can use the same build. Fury's Armory Toolset takes the copy it saved if it is there, otherwise any copy that matches (same item, trait, quality, enchant and level) and is still in the bank. Two identical rings take two copies." },
        -- 2026.12.15.59: the look with each variation, off until you turn it on
        { type = "header", name = "Look", state = function() return A.SV().look == true end },
        { type = "description",
          text = "Save new and Update also keep your look: the skill style on every skill the variation has, your outfit, title, costume, hat, hair, skin, polymorph, markings, adornments, personality, mount and pet. Loading the variation puts them back at the end, one at a time. If you have an addon that puts your look back when you load an armory build, it still works for the base; this covers each variation." },
        { type = "checkbox", name = "Save and put back my look",
          getFunc = function() return A.SV().look == true end,
          setFunc = function(v) A.SV().look = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "Variations saved before you turn this on have no look yet: load one, put on its look, and press Update. Nothing changes in a fight or while you talk to someone; it carries on once you step away." },
        -- 2026.12.15.59: the quickslot wheel with each variation, off until you turn it on
        { type = "header", name = "Quickslots", state = function() return A.SV().quick == true end },
        { type = "description",
          text = "Save new and Update also keep your quickslot wheel: potions, food, mementos and the rest. Loading the variation puts the same things back in the same slots, so a tank and a damage variation on the same base each get their own." },
        { type = "checkbox", name = "Save and put back my quickslots",
          getFunc = function() return A.SV().quick == true end,
          setFunc = function(v) A.SV().quick = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "An item is taken from your bag: the exact one you saved first, otherwise another of the same kind. One you have none of is named in chat and its slot is left as it is. Variations saved before you turn this on have no quickslots yet: load one, set its quickslots, and press Update." },
        -- 2026.12.15.55: locks and marks on saved gear, both off until you turn them on
        { type = "header", name = "Saved gear", state = function() return A.SV().lockSaved == true or A.SV().markSaved == true end },
        { type = "description",
          text = "For the pieces saved in this character's gear sets and variations. If you have an addon that locks or marks your gear, pick one of the two so they don't get in each other's way." },
        { type = "checkbox", name = "Lock saved gear",
          getFunc = function() return A.SV().lockSaved == true end,
          setFunc = function(v)
              A.SV().lockSaved = v
              if v then A.LockSaved() end
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "Every piece you save in a gear set or a variation gets the game's own lock, so it can't be sold, taken apart or traded by mistake. Pieces on you, in your bag and in your bank are locked when you save, when you log in and when you turn this on. Fury's Armory Toolset never unlocks a piece: right-click it and choose Unlock when you want it free again." },
        { type = "checkbox", name = "Mark saved gear in my bag and bank",
          getFunc = function() return A.SV().markSaved == true end,
          setFunc = function(v)
              A.SV().markSaved = v
              A.MarksListen()
              A.RefreshMarks()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "Saved pieces show a small violet armory icon on the corner of their picture in your bag, bank and storage chest lists." },
        -- 2026.12.17.02 (Albert): the armory loads the base a waiting load needs, off until turned on
        { type = "header", name = "Auto load the base", state = function() return A.SV().autoBase == true end },
        { type = "description",
          text = "When a load waits for its base and you open an armory station or your armory assistant, Fury's Armory Toolset loads the armory build that holds that base and closes the game's \"Build Equipped\" pop-up. The load then carries on by itself. With no load waiting, the armory works as usual." },
        { type = "checkbox", name = "Auto load the base at the armory",
          getFunc = function() return A.SV().autoBase == true end,
          setFunc = function(v)
              A.SV().autoBase = v
              A.AutoBaseListen()
          end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "Loads only the armory build the load checklist names. For champion points waiting on a free armory load, only a build saved with no points spent. Nothing happens in a fight." },
        -- 2026.12.17.08 (Albert): call the armory assistant when a load waits on the armory
        { type = "checkbox", name = "Summon my armory assistant",
          getFunc = function() return A.SV().autoHelper == true end,
          setFunc = function(v) A.SV().autoHelper = v end,
          default = false, disabled = function() return not A.IsOn() end,
          tooltip = "When a load waits for an armory build and you own an armory assistant, it is called once, so you only have to talk to it. The load checklist always has a Summon armory assistant button for this step." },
        -- 2026.12.16.10: Armory style, moved here from Quality of Life with the same switches
        { type = "header", name = "Armory style", state = function()
              local st = A.StyleSV()
              return st.armoryLoaded or st.armoryLock or st.armorySort or st.armoryNames or false
          end },
        { type = "description",
          text = "Extras for the game's own armory screen. Your look (outfit, title, costume, mount, pet, skill styles and the rest) now goes with each variation instead: see Look above. Loading an armory build no longer changes your look.\n\nThis used to be in Quality of Life. Your settings from there are brought over by themselves the first time Fury's Armory Toolset is on." },
        StyleSwitch("armoryLoaded", "Current build on the armory screen",
            "Shows \"Current build:\" with the icon and name of the build you have on now, at the top of the armory screen. It compares your skills on both bars and your gear (the very same items) with each build; champion points are not compared. If none matches, for example after you changed a skill or a piece of gear by hand, it says UNK (/farmory armorycheck says why). Keyboard mode only."),
        StyleSwitch("armoryLock", "Lock button for armory builds",
            "Adds a lock next to the open build's arrow on the armory screen. Click it to lock that build: Save is greyed out for it so you can't overwrite it by accident; loading still works. Locks are per character. Turning this switch off lifts every lock (they come back if you turn it on again)."),
        StyleSwitch("armorySort", "Sort the armory builds",
            "Adds \"Sort:\" at the top right of the armory screen. Click it to list your builds in the game's order, by name, by first saved, last saved, last loaded or group role. Only the order of the list changes: build numbers and what each build holds stay the same. The game keeps no dates for builds, so the times start counting from the first save or load with this on. Keyboard mode only."),
        StyleSwitch("armoryNames", "Suggest build names",
            "Adds \"Suggest a name\" to the armory's build settings window (where you rename a build and pick its icon). Click it to fill in the base's name: B and a number, the curse (Clean, Vamp or WW), then the mundus without \"The\". Example: B1 WW Thief. A build already named B1, B2 and so on keeps its number; otherwise it gets the lowest number not used yet. You can edit the name before closing. Keyboard mode only."),
        { type = "button", name = "Import from Quality of Life", width = "half",
          func = function() A.ImportStyle() end, disabled = function() return not A.IsOn() end,
          tooltip = "Copies Quality of Life's Armory style settings and saved looks (every character) into Fury's Armory Toolset, replacing what is here, and gives the looks to your variations that have none. Quality of Life has to be on in your AddOns list. Its own copy is never changed." },
        { type = "description", text = function() return A.StyleImportedText() end },
        A.Theme.ChatLines("style"),
        -- 2026.12.17.22: Account Sync's character builds move here, the same way as Armory style
        { type = "header", name = "Account Sync builds" },
        { type = "description",
          text = "Fury's Account Sync used to save character builds too. The first time Fury's Armory Toolset is on, those builds are brought over by themselves as shared builds, so every character on every account on this PC sees them. Account Sync only kept the skill bars, champion bar, quickslots and gear: loading one buys and slots its bar skills and leaves your other skills and attributes as they are.\n\nAccount Sync's builds section steps aside while Fury's Armory Toolset is on." },
        { type = "button", name = "Import from Account Sync", width = "half",
          func = function() A.ImportAs() end, disabled = function() return not A.IsOn() end,
          tooltip = "Brings Account Sync's saved builds over again as shared builds, replacing the ones brought over before. Account Sync has to be on in your AddOns list. Its own copy is never changed." },
        { type = "description", text = function() return A.AsImportedText() end },
    }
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
